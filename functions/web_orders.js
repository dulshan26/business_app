/**
 * Storefront orders and PayHere card payments.
 *
 * Security model:
 * - The browser sends only product IDs, choices and quantities. Prices, stock,
 *   delivery and the total are worked out here from Firestore.
 * - The PayHere merchant secret never leaves the server. The checkout hash is
 *   made here, and a payment counts only when PayHere's server notice
 *   (payhereNotify) carries a valid md5sig for the exact amount we asked for.
 *   The customer's return to the shop proves nothing and changes nothing.
 * - Customers see their order through a random key known only to them.
 * - Orders are rate limited by IP address and phone number.
 *
 * Setup:
 *   firebase functions:secrets:set PAYHERE_MERCHANT_SECRET
 *   PAYHERE_MERCHANT_ID and PAYHERE_MODE (sandbox or live) are asked for on
 *   the first deploy and saved in functions/.env.<project>.
 */
const crypto = require("node:crypto");
const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret, defineString } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

const PAYHERE_MERCHANT_SECRET = defineSecret("PAYHERE_MERCHANT_SECRET");
const PAYHERE_MERCHANT_ID = defineString("PAYHERE_MERCHANT_ID", {
  description: "PayHere Merchant ID (Side Menu > Integrations)",
});
const PAYHERE_MODE = defineString("PAYHERE_MODE", {
  default: "sandbox",
  description: "sandbox for test payments, live for real ones",
});

const REGION = "asia-south1";
// Keep in step with SITE in storefront/src/lib/config.ts.
const DELIVERY_FEE = 400;
const FREE_DELIVERY_OVER = 200000;
const SHOP_ORIGINS = [
  "https://retail-e879d.web.app",
  "https://retail-e879d.firebaseapp.com",
  "https://techtonic.lk",
  "https://www.techtonic.lk",
];
const DEV_ORIGINS = ["http://localhost:3000"];
const DEFAULT_SITE = SHOP_ORIGINS[0];
const MAX_LINES = 20;
const MAX_QTY = 20;
// Orders allowed per window, per IP address and per phone number.
const LIMITS = { ip: 10, phone: 5 };
const LIMIT_WINDOW_MS = 60 * 60 * 1000;

const { FieldValue, Timestamp } = admin.firestore;
const db = () => admin.firestore();

// ---------- input checks ----------

function clean(value, max, label, required = true) {
  // Drop control characters and angle brackets; Flutter shows text, but
  // PayHere asks for no script tags, and this keeps the data plain.
  const text = String(value ?? "")
      .replace(/[\u0000-\u001f\u007f<>]/g, " ")
      .replace(/\s+/g, " ")
      .trim();
  if (required && !text) throw new HttpsError("invalid-argument", `Enter your ${label}.`);
  if (text.length > max) throw new HttpsError("invalid-argument", `${label} is too long.`);
  return text;
}

function normalizePhone(value) {
  let phone = String(value ?? "").replace(/[\s()-]/g, "");
  if (phone.startsWith("+94")) phone = "0" + phone.slice(3);
  else if (/^94\d{9}$/.test(phone)) phone = "0" + phone.slice(2);
  else if (/^7\d{8}$/.test(phone)) phone = "0" + phone;
  if (!/^0\d{9}$/.test(phone)) {
    throw new HttpsError("invalid-argument", "Enter a valid phone number, like 0771234567.");
  }
  return phone;
}

function readCustomer(raw, needsEmail) {
  const c = raw && typeof raw === "object" ? raw : {};
  const email = clean(c.email, 100, "email", needsEmail).toLowerCase();
  if (email && !/^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(email)) {
    throw new HttpsError("invalid-argument", "Enter a valid email address.");
  }
  return {
    name: clean(c.name, 80, "name"),
    phone: normalizePhone(c.phone),
    email,
    address: clean(c.address, 200, "address"),
    city: clean(c.city, 60, "city"),
    note: clean(c.note, 300, "note", false),
  };
}

/** Merges repeated lines and checks the shape of each one. */
function readCart(raw) {
  if (!Array.isArray(raw) || raw.length === 0) {
    throw new HttpsError("invalid-argument", "Your cart is empty.");
  }
  if (raw.length > MAX_LINES) {
    throw new HttpsError("invalid-argument", `Order at most ${MAX_LINES} different items.`);
  }
  const lines = new Map();
  for (const item of raw) {
    const productId = String(item?.productId ?? "");
    const qty = Number(item?.qty);
    if (!/^[A-Za-z0-9_-]{1,100}$/.test(productId) || !Number.isInteger(qty) || qty < 1) {
      throw new HttpsError("invalid-argument", "Your cart has an invalid item. Remove it and try again.");
    }
    const attributes = item.attributes && typeof item.attributes === "object" ? item.attributes : {};
    const entries = Object.entries(attributes).map(([k, v]) => [String(k), String(v)]);
    if (entries.length > 1) {
      throw new HttpsError("invalid-argument", "Your cart has an invalid item. Remove it and try again.");
    }
    const choice = entries[0] ? { option: entries[0][0], variant: entries[0][1] } : null;
    const key = `${productId}|${choice?.option ?? ""}|${choice?.variant ?? ""}`;
    const line = lines.get(key) ?? { productId, choice, qty: 0 };
    line.qty += qty;
    if (line.qty > MAX_QTY) {
      throw new HttpsError("invalid-argument", `Order at most ${MAX_QTY} of each item.`);
    }
    lines.set(key, line);
  }
  return [...lines.values()];
}

// ---------- prices and stock ----------

const num = (v) => (Number.isFinite(Number(v)) ? Number(v) : 0);
const options = (data) => (Array.isArray(data.options) ? data.options : [])
    .filter((o) => o && Array.isArray(o.variants));

/**
 * Prices the cart from the stock documents (same rules as the storefront's
 * catalog.ts). With checkStock, refuses lines there is not enough stock for.
 */
function priceCart(lines, products, { checkStock }) {
  const wanted = new Map(); // stock key -> quantity across lines
  const items = lines.map((line) => {
    const data = products.get(line.productId);
    const name = String(data?.item_name ?? data?.name ?? "");
    if (!data || data.isActive === false || !name) {
      throw new HttpsError("failed-precondition", "An item in your cart is no longer sold. Remove it and try again.");
    }
    const groups = options(data);
    let price = num(data.price);
    let stock = num(data.balance ?? data.stock);
    let stockKey = line.productId;
    if (groups.length) {
      const variant = line.choice && groups
          .find((o) => String(o.name) === line.choice.option)?.variants
          .find((v) => String(v?.name ?? v?.value) === line.choice.variant);
      if (!variant) {
        throw new HttpsError("failed-precondition", `Choose an option for ${name} again.`);
      }
      if (variant.price != null) price = num(variant.price);
      stock = num(variant.stock);
      stockKey += `|${line.choice.option}|${line.choice.variant}`;
    } else if (line.choice) {
      throw new HttpsError("failed-precondition", `${name} changed. Remove it and add it again.`);
    }
    if (!(price > 0)) {
      throw new HttpsError("failed-precondition", `${name} has no price. Contact us to order it.`);
    }
    const total = (wanted.get(stockKey) ?? 0) + line.qty;
    wanted.set(stockKey, total);
    if (checkStock && total > stock) {
      throw new HttpsError("failed-precondition",
          stock > 0 ? `Only ${stock} of ${name} left.` : `${name} is out of stock.`);
    }
    return {
      id: line.productId,
      name,
      quantity: line.qty,
      price,
      optionName: line.choice?.option ?? null,
      variantName: line.choice?.variant ?? null,
    };
  });
  const subtotal = round2(items.reduce((sum, i) => sum + i.price * i.quantity, 0));
  const deliveryFee = subtotal >= FREE_DELIVERY_OVER ? 0 : DELIVERY_FEE;
  return { items, subtotal, deliveryFee, total: round2(subtotal + deliveryFee) };
}

const round2 = (n) => Math.round(n * 100) / 100;

async function readProducts(tx, productIds) {
  const products = new Map();
  for (const id of new Set(productIds)) {
    const snap = await tx.get(db().collection("stock").doc(id));
    if (snap.exists) products.set(id, snap.data());
  }
  return products;
}

/**
 * Takes the items out of stock and logs each move, like the admin app's
 * saveSalesTransaction. Write-only: the products were read already.
 * Returns the names of items that could not be matched.
 */
function takeStock(tx, saleId, items, products) {
  const problems = [];
  const changed = new Map();
  for (const item of items) {
    const data = products.get(item.id);
    if (!data) {
      problems.push(item.name);
      continue;
    }
    const state = changed.get(item.id) ?? {
      balance: num(data.balance ?? data.stock),
      options: options(data).length ? JSON.parse(JSON.stringify(options(data))) : null,
    };
    changed.set(item.id, state);
    let variantBalanceAfter = 0;
    if (item.optionName != null && state.options) {
      const variant = state.options.find((o) => String(o.name) === item.optionName)?.variants
          .find((v) => String(v?.name ?? v?.value) === item.variantName);
      if (!variant) {
        problems.push(item.name);
        continue;
      }
      variant.stock = num(variant.stock) - item.quantity;
      variantBalanceAfter = variant.stock;
      state.balance = state.options.reduce((sum, o) =>
        sum + o.variants.reduce((s, v) => s + num(v?.stock), 0), 0);
    } else {
      state.balance -= item.quantity;
    }
    const ref = db().collection("stock").doc(item.id);
    tx.set(ref.collection("transactions").doc(), {
      quantity: item.quantity,
      type: "out",
      note: `Web Order (Order: ${saleId})`,
      timestamp: FieldValue.serverTimestamp(),
      item_name: item.name,
      balance_after: state.balance,
      option_name: item.optionName,
      variant_name: item.variantName,
      variant_balance_after: variantBalanceAfter,
    });
  }
  for (const [id, state] of changed) {
    tx.update(db().collection("stock").doc(id), {
      balance: state.balance,
      ...(state.options ? { options: state.options } : {}),
      updated_at: FieldValue.serverTimestamp(),
    });
  }
  return problems;
}

/** The order as the admin app reads it (SalesModel), plus web details. */
function saleDoc(order, payment) {
  const c = order.customer;
  return {
    customerPhone: c.phone,
    customerPhone2: "",
    customerName: c.name,
    customerAddress: `${c.address}, ${c.city}`,
    customerEmail: c.email || null,
    destinationCity: null,
    destinationState: null,
    items: order.items,
    totalAmount: order.total,
    deliveryFee: order.deliveryFee,
    createdAt: Timestamp.now(),
    status: "Web Sales",
    note: c.note || null,
    smsSent: false,
    courierStatus: "Pending",
    courierPartner: null,
    courierCost: null,
    trackingNumber: null,
    courierUpdatedAt: null,
    source: "web",
    ...payment,
  };
}

function addToSummary(tx, total) {
  tx.set(db().collection("sales_summary").doc("overall"), {
    total_revenue: FieldValue.increment(total),
    total_orders: FieldValue.increment(1),
    last_updated: FieldValue.serverTimestamp(),
  }, { merge: true });
}

// ---------- abuse limits ----------

const sha256 = (text) => crypto.createHash("sha256").update(text).digest("hex");

async function takeQuota(ip, phone) {
  const now = Date.now();
  const refs = [
    ["ip", ip || "unknown"],
    ["phone", phone],
  ].map(([kind, value]) => ({ kind, ref: db().collection("web_order_limits").doc(`${kind}_${sha256(value)}`) }));
  await db().runTransaction(async (tx) => {
    const snaps = await Promise.all(refs.map(({ ref }) => tx.get(ref)));
    snaps.forEach((snap, i) => {
      const fresh = !snap.exists || now - snap.get("windowStart") > LIMIT_WINDOW_MS;
      const count = fresh ? 0 : snap.get("count");
      if (count >= LIMITS[refs[i].kind]) {
        throw new HttpsError("resource-exhausted",
            "Too many orders in a short time. Please try again later or contact us on WhatsApp.");
      }
      tx.set(refs[i].ref, {
        count: count + 1,
        windowStart: fresh ? now : snap.get("windowStart"),
        expiresAt: Timestamp.fromMillis(now + LIMIT_WINDOW_MS),
      });
    });
  });
}

// ---------- PayHere ----------

const md5 = (text) => crypto.createHash("md5").update(text).digest("hex").toUpperCase();
const amountText = (n) => n.toFixed(2);
const payhereBase = () => PAYHERE_MODE.value() === "live" ?
  "https://www.payhere.lk" : "https://sandbox.payhere.lk";
const notifyUrl = () =>
  `https://${REGION}-${process.env.GCLOUD_PROJECT}.cloudfunctions.net/payhereNotify`;

function checkoutHash(orderId, amount) {
  const secret = md5(PAYHERE_MERCHANT_SECRET.value());
  return md5(PAYHERE_MERCHANT_ID.value() + orderId + amount + "LKR" + secret);
}

function validSignature(body) {
  const secret = md5(PAYHERE_MERCHANT_SECRET.value());
  const expected = md5(String(body.merchant_id) + body.order_id + body.payhere_amount +
    body.payhere_currency + body.status_code + secret);
  const given = Buffer.from(String(body.md5sig ?? "").toUpperCase());
  return given.length === expected.length && crypto.timingSafeEqual(given, Buffer.from(expected));
}

function shopSite(request) {
  const origin = request.rawRequest?.headers?.origin;
  const allowed = process.env.FUNCTIONS_EMULATOR === "true" ? [...SHOP_ORIGINS, ...DEV_ORIGINS] : SHOP_ORIGINS;
  return allowed.includes(origin) ? origin : DEFAULT_SITE;
}

function payhereForm(orderId, key, order, site) {
  const amount = amountText(order.total);
  const [firstName, ...rest] = order.customer.name.split(" ");
  const back = `${site}/checkout/result?order=${orderId}&key=${key}`;
  return {
    action: `${payhereBase()}/pay/checkout`,
    fields: {
      merchant_id: PAYHERE_MERCHANT_ID.value(),
      return_url: back,
      cancel_url: `${back}&cancelled=1`,
      notify_url: notifyUrl(),
      order_id: orderId,
      items: `Techtonic order ${orderId}`,
      currency: "LKR",
      amount,
      first_name: firstName,
      last_name: rest.join(" ") || firstName,
      email: order.customer.email,
      phone: order.customer.phone,
      address: order.customer.address,
      city: order.customer.city,
      country: "Sri Lanka",
      hash: checkoutHash(orderId, amount),
    },
  };
}

// ---------- functions ----------

const callOptions = {
  region: REGION,
  cors: [...SHOP_ORIGINS, ...DEV_ORIGINS],
  secrets: [PAYHERE_MERCHANT_SECRET],
};

/**
 * Places a storefront order.
 * data: { customer: {name, phone, email, address, city, note},
 *         items: [{productId, attributes, qty}], payment: "cod" | "card",
 *         website: "" (left empty by people; bots fill it) }
 * Cash on delivery goes straight to the admin app. Card returns the PayHere
 * form to post; the order reaches the admin app once PayHere confirms payment.
 */
exports.placeWebOrder = onCall(callOptions, async (request) => {
  const data = request.data ?? {};
  const payment = data.payment === "card" ? "card" : data.payment === "cod" ? "cod" : null;
  if (!payment) throw new HttpsError("invalid-argument", "Choose a payment method.");
  if (data.website) throw new HttpsError("invalid-argument", "Could not place the order.");
  const customer = readCustomer(data.customer, payment === "card");
  const lines = readCart(data.items);
  await takeQuota(request.rawRequest?.ip, customer.phone);

  const orderRef = db().collection("web_orders").doc();
  const key = crypto.randomBytes(18).toString("base64url");
  const base = {
    customer,
    payment,
    keyHash: sha256(key),
    createdAt: FieldValue.serverTimestamp(),
  };

  if (payment === "cod") {
    const order = await db().runTransaction(async (tx) => {
      const products = await readProducts(tx, lines.map((l) => l.productId));
      const priced = priceCart(lines, products, { checkStock: true });
      const order = { ...base, ...priced, status: "placed" };
      takeStock(tx, orderRef.id, priced.items, products);
      tx.set(db().collection("sales_new").doc(orderRef.id),
          saleDoc(order, { paymentMethod: "COD", paymentStatus: "Unpaid" }));
      addToSummary(tx, priced.total);
      tx.set(orderRef, order);
      return order;
    });
    return { orderId: orderRef.id, key, status: order.status, total: order.total };
  }

  const products = await db().runTransaction((tx) => readProducts(tx, lines.map((l) => l.productId)));
  const priced = priceCart(lines, products, { checkStock: true });
  const order = { ...base, ...priced, status: "awaiting_payment", amount: amountText(priced.total) };
  await orderRef.set(order);
  return {
    orderId: orderRef.id,
    key,
    status: order.status,
    total: order.total,
    payhere: payhereForm(orderRef.id, key, order, shopSite(request)),
  };
});

/** What the customer may see about their order: { orderId, key }. */
exports.webOrderStatus = onCall({ region: REGION, cors: callOptions.cors }, async (request) => {
  const orderId = String(request.data?.orderId ?? "");
  const key = String(request.data?.key ?? "");
  const snap = /^[A-Za-z0-9]{1,40}$/.test(orderId) ?
    await db().collection("web_orders").doc(orderId).get() : null;
  const stored = Buffer.from(snap?.get("keyHash") ?? "");
  const given = Buffer.from(sha256(key));
  if (!snap?.exists || stored.length !== given.length || !crypto.timingSafeEqual(stored, given)) {
    throw new HttpsError("not-found", "Order not found.");
  }
  const order = snap.data();
  return {
    status: order.status,
    payment: order.payment,
    total: order.total,
    items: order.items.map((i) => ({
      name: i.name, quantity: i.quantity, price: i.price,
      option: i.variantName ? `${i.optionName}: ${i.variantName}` : null,
    })),
  };
});

const NOTIFY_STATUS = { "0": "pending", "-1": "cancelled", "-2": "failed", "-3": "chargedback" };

/**
 * PayHere's server notice (application/x-www-form-urlencoded). The only place
 * a card order becomes paid.
 */
exports.payhereNotify = onRequest({
  region: REGION,
  secrets: [PAYHERE_MERCHANT_SECRET],
  maxInstances: 5,
}, async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method not allowed");
    return;
  }
  const body = req.body ?? {};
  const orderId = String(body.order_id ?? "");
  if (String(body.merchant_id) !== PAYHERE_MERCHANT_ID.value() || !validSignature(body)) {
    logger.warn("PayHere notice rejected: bad merchant or signature", { orderId });
    res.status(400).send("Invalid signature");
    return;
  }
  const orderRef = /^[A-Za-z0-9]{1,40}$/.test(orderId) ? db().collection("web_orders").doc(orderId) : null;
  const statusCode = String(body.status_code);

  await orderRef?.collection("payhere_notices").add({
    statusCode,
    paymentId: String(body.payment_id ?? ""),
    method: String(body.method ?? ""),
    message: String(body.status_message ?? "").slice(0, 200),
    amount: String(body.payhere_amount ?? ""),
    currency: String(body.payhere_currency ?? ""),
    receivedAt: FieldValue.serverTimestamp(),
  });

  const outcome = await db().runTransaction(async (tx) => {
    const snap = orderRef && await tx.get(orderRef);
    if (!snap?.exists) return "unknown order";
    const order = snap.data();
    if (order.payment !== "card") return "not a card order";
    if (body.payhere_currency !== "LKR" || Number(body.payhere_amount).toFixed(2) !== order.amount) {
      tx.update(orderRef, { status: "needs_review", reviewReason: "amount or currency mismatch" });
      return "amount mismatch";
    }

    if (statusCode === "2") {
      if (order.status === "paid" || order.status === "chargedback") return "already paid";
      const products = await readProducts(tx, order.items.map((i) => i.id));
      const problems = takeStock(tx, orderId, order.items, products);
      tx.set(db().collection("sales_new").doc(orderId), saleDoc(order, {
        paymentMethod: "Card",
        paymentStatus: "Paid",
        payherePaymentId: String(body.payment_id ?? ""),
        ...(problems.length ? { stockIssue: `Not in stock records: ${problems.join(", ")}` } : {}),
      }));
      addToSummary(tx, order.total);
      tx.update(orderRef, {
        status: "paid",
        paymentId: String(body.payment_id ?? ""),
        method: String(body.method ?? ""),
        paidAt: FieldValue.serverTimestamp(),
      });
      return "paid";
    }

    const status = NOTIFY_STATUS[statusCode];
    if (!status) return "unknown status";
    if (status === "chargedback") {
      tx.update(orderRef, { status });
      if (order.status === "paid") {
        tx.update(db().collection("sales_new").doc(orderId), { paymentStatus: "Chargeback" });
      }
      return status;
    }
    if (order.status === "paid") return "already paid";
    tx.update(orderRef, { status });
    return status;
  });

  logger.info("PayHere notice", { orderId, statusCode, outcome });
  res.status(200).send("OK");
});
