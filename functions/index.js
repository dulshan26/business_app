const { onDocumentUpdated, onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { setGlobalOptions } = require("firebase-functions/v2");
const functions = require('firebase-functions');
const admin = require("firebase-admin");
const axios = require("axios"); // SINGLE axios import

admin.initializeApp();
setGlobalOptions({ maxInstances: 10 });

/* -----------------------------------------------------
   1️⃣ CREATE COURIER ORDER WHEN COURIER SELECTED
----------------------------------------------------- */
exports.createCourierOrder = onDocumentUpdated(
  "sales/{saleId}",
  async (event) => {
    const newData = event.data.after.data();
    const oldData = event.data.before.data();

    // Only trigger when courier changes to Royal Courier AND no tracking number exists
    if (newData.curier === oldData.curier || 
        newData.curier !== "Royal Courier" || 
        newData.trackingNumber) {
      return null;
    }

    try {
      const response = await axios.post(
        "https://v1.api.curfox.com/api/public/merchant/order/single",
        {
          general_data: {
            merchant_business_id: "2",
            origin_city_name: "Aggona",
            origin_state_name: "Colombo Suburbs",
          },
          order_data: [{
            order_no: event.params.saleId,
            customer_name: newData.customerName,
            customer_address: newData.address,
            customer_phone: newData.phone,
            destination_city_name: "Colombo",
            destination_state_name: "Colombo",
            cod: newData.amount,
            weight: 1,
            description: "Online order",
          }],
        },
        {
          headers: {
            "Accept": "application/json",
            "Content-Type": "application/json",
            "Authorization": "Bearer eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9...", // Replace with your token
            "X-tenant": "royalexpress",
          },
        }
      );

      const waybill = response.data.data[0].waybill_number;
      
      await event.data.after.ref.update({
        trackingNumber: waybill,
        courierPartner: "Royal Courier",
      });

      console.log("Courier order created:", waybill);
    } catch (error) {
      console.error("Courier API error:", error.response?.data || error.message);
    }
    return null;
  }
);

/* -----------------------------------------------------
   2️⃣a SMS ON ORDER CREATION
----------------------------------------------------- */
exports.sendSmsOnCreation = onDocumentCreated(
  "sales/{saleId}",
  async (event) => {
    const data = event.data.data();
    const ref = event.data.ref;

    let phone = data.phone || "";
    if (phone.startsWith("0")) {
      phone = "94" + phone.substring(1);
    } else if (phone.startsWith("+94")) {
      phone = phone.replace("+", "");
    }

    const items = data.items || [];
    const itemNames = items.map(i => `${i.name} (x${i.quantity})`).join(", ");

    const message =
`Hi ${data.customerName || "Customer"},

Your order has been placed!

Items: ${itemNames}
Amount: Rs.${data.amount || 0}
Status: Pending

- techtonic.lk`;

    try {
      await axios.post(
        "https://app.text.lk/api/v3/sms/send",
        {
          recipient: phone,
          sender_id: "Techtonic",
          message: message,
        },
        {
          headers: {
            "Authorization": "Bearer 3588|9uKNaobXPQaxNOq8lZglzpOug9ESWDx6HAL96lowbfcf50f6",
            "Content-Type": "application/json",
          },
        }
      );

      await ref.update({
        smsSent: "yes",
        smsSentAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log("Creation SMS sent for Sale ID:", event.params.saleId);

    } catch (error) {
      console.error("Creation SMS Error:", error.response?.data || error.message);
    }

    return null;
  }
);

/* -----------------------------------------------------
   2️⃣b SMS ON EVERY STATUS CHANGE
----------------------------------------------------- */
exports.sendSmsOnStatusChange = onDocumentUpdated(
  "sales/{saleId}",
  async (event) => {
    const newData = event.data.after.data();
    const oldData = event.data.before.data();

    // Only fire when courierStatus actually changes
    if (newData.courierStatus === oldData.courierStatus) {
      return null;
    }

    const db = admin.firestore();
    const ref = event.data.after.ref;

    // Atomic lock to prevent duplicate sends
    try {
      await db.runTransaction(async (t) => {
        const doc = await t.get(ref);
        if (doc.data().smsSent === "processing") {
          throw new Error("Already processing");
        }
        t.update(ref, { smsSent: "processing" });
      });
    } catch (e) {
      console.log("Lock failed:", e.message);
      return null;
    }

    let phone = newData.phone || "";
    if (phone.startsWith("0")) {
      phone = "94" + phone.substring(1);
    } else if (phone.startsWith("+94")) {
      phone = phone.replace("+", "");
    }

    const items = newData.items || [];
    const itemNames = items.map(i => `${i.name} (x${i.quantity})`).join(", ");

    const message =
`Hi ${newData.customerName || "Customer"},

Your order status has been updated!

Items: ${itemNames}
Amount: Rs.${newData.amount || 0}
Status: ${newData.courierStatus || "Pending"}
Tracking: ${newData.trackingNumber || "-"}

- techtonic.lk`;

    try {
      await axios.post(
        "https://app.text.lk/api/v3/sms/send",
        {
          recipient: phone,
          sender_id: "Techtonic",
          message: message,
        },
        {
          headers: {
            "Authorization": "Bearer 3588|9uKNaobXPQaxNOq8lZglzpOug9ESWDx6HAL96lowbfcf50f6",
            "Content-Type": "application/json",
          },
        }
      );

      await ref.update({
        smsSent: "yes",
        smsSentAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log("Status change SMS sent for Sale ID:", event.params.saleId);

    } catch (error) {
      await ref.update({ smsSent: "no" });
      console.error("Status SMS Error:", error.response?.data || error.message);
    }

    return null;
  }
);
/* -----------------------------------------------------
   3️⃣ DAILY COURIER STATUS SYNC (12 PM)
----------------------------------------------------- */
exports.dailyCourierSync = onSchedule(
  {
    schedule: "0 12 * * *",
    timeZone: "Asia/Colombo",
  },
  async () => {
    const db = admin.firestore();
    const snapshot = await db.collection("sales")
      .where("curier", "==", "Royal Courier")
      .where("trackingNumber", "!=", null)
      .get();

    for (const doc of snapshot.docs) {
      const data = doc.data();
      
      try {
        const response = await axios.post(
          "https://v1.api.curfox.com/api/public/order/tracking-info",
          { waybill_number: data.trackingNumber },
          {
            headers: {
              "Accept": "application/json",
              "Content-Type": "application/json",
              "X-tenant": "royalexpress",
              "Authorization": "Bearer eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9...", // Replace with your token
            },
          }
        );

        const timeline = response.data.data.timeline;
        if (timeline && timeline.length > 0) {
          const latestStatus = timeline[0].status.name;
          
          await doc.ref.update({
            courierStatus: latestStatus,
            courierUpdated: admin.firestore.FieldValue.serverTimestamp(),
          });
          console.log(`Updated ${doc.id} → ${latestStatus}`);
        }
      } catch (error) {
        console.error(`Tracking failed for ${doc.id}:`, error.message);
      }
    }
    return null;


    
  }
);
/* -----------------------------------------------------
   2️⃣b SMS ON EVERY STATUS CHANGE (Updated for sales_new)
----------------------------------------------------- */
exports.sendSmsOnStatusChange = onDocumentUpdated(
  "sales_new/{saleId}", // මෙතැන පාර වෙනස් කළා
  async (event) => {
    const newData = event.data.after.data();
    const oldData = event.data.before.data();

    // 1. status එක හෝ courierStatus එක වෙනස් වෙලා නම් විතරක් වැඩේ කරන්න
    if (newData.courierStatus === oldData.courierStatus) {
      return null;
    }

    // 2. phone number එක format කරගන්න
    let phone = newData.customerPhone || "";
    if (phone.startsWith("0")) {
      phone = "94" + phone.substring(1);
    } else if (phone.startsWith("+94")) {
      phone = phone.replace("+", "");
    }

    const items = newData.items || [];
    const itemNames = items.map(i => `${i.name} (x${i.quantity})`).join(", ");

    const message =
`Hi ${newData.customerName || "Customer"},

Your order status has been updated to: ${newData.courierStatus || "Pending"}

Items: ${itemNames}
Tracking: ${newData.trackingNumber || "N/A"}

- techtonic.lk`;

    try {
      // 3. SMS API එකට request එක යවන්න
      await axios.post(
        "https://app.text.lk/api/v3/sms/send",
        {
          recipient: phone,
          sender_id: "Techtonic",
          message: message,
        },
        {
          headers: {
            "Authorization": "Bearer 3588|9uKNaobXPQaxNOq8lZglzpOug9ESWDx6HAL96lowbfcf50f6",
            "Content-Type": "application/json",
          },
        }
      );

      // 4. status එක update වෙච්ච වෙලාව record කරන්න
      await event.data.after.ref.update({
        courierUpdated: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log("Status change SMS sent for Sale ID (sales_new):", event.params.saleId);

    } catch (error) {
      console.error("Status SMS Error:", error.response?.data || error.message);
    }

    return null;
  }
);


/* -----------------------------------------------------
   4️⃣ PLACE WEB ORDER (React shop checkout)
   Callable from the shop. Prices and stock are read here,
   inside a transaction, never trusted from the browser.
   Writes the same shape as SalesController.saveSalesTransaction
   (lib/getxpac/sales/sales_model.dart) with status "Web Sales".
----------------------------------------------------- */
const { onCall, HttpsError } = require("firebase-functions/v2/https");

const WEB_DELIVERY_FEE = 400; // same flat fee as the Flutter shop (cart_controller.dart)
const MAX_LINES = 50;
const MAX_QTY_PER_LINE = 100;
const PHONE_RE = /^(?:\+94|94|0)\d{9}$/;

const asInt = (v) => {
  if (typeof v === "number" && Number.isFinite(v)) return Math.trunc(v);
  const n = parseInt(String(v ?? ""), 10);
  return Number.isFinite(n) ? n : 0;
};
const asNumberOrNull = (v) => {
  if (typeof v === "number" && Number.isFinite(v)) return v;
  const n = parseFloat(String(v ?? ""));
  return Number.isFinite(n) ? n : null;
};
const cleanText = (v, max) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const cleanPhone = (v) => (typeof v === "string" ? v.replace(/[\s-]/g, "") : "");
const isRecord = (v) => typeof v === "object" && v !== null && !Array.isArray(v);

/**
 * Same normalisation as ItemModel.fromMap(...).options.map(toMap) in Flutter:
 * nested options[].variants[] win; legacy options[].values are priced and
 * stocked from the legacy variants[] combinations.
 * @param {object} data stock document data
 * @return {Array<{name: string, variants: Array<{name: string, price: (number|null), stock: number}>}>}
 */
function normalizeOptions(data) {
  const legacy = Array.isArray(data.variants) ? data.variants.filter(isRecord) : [];
  const options = Array.isArray(data.options) ? data.options.filter(isRecord) : [];
  return options.map((option) => {
    const name = String(option.name ?? "");
    if (Array.isArray(option.variants)) {
      return {
        name,
        variants: option.variants.filter(isRecord).map((v) => ({
          name: String(v.name ?? v.value ?? ""),
          price: asNumberOrNull(v.price),
          stock: asInt(v.stock),
        })),
      };
    }
    const values = Array.isArray(option.values) ? option.values.filter((x) => x != null).map(String) : [];
    return {
      name,
      variants: values.map((value) => {
        const matching = legacy.filter((combo) =>
          combo.isActive !== false &&
          isRecord(combo.attributes) &&
          String(combo.attributes[name] ?? "") === value);
        const price = matching.map((c) => asNumberOrNull(c.price)).find((p) => p !== null);
        return {
          name: value,
          price: price === undefined ? null : price,
          stock: matching.reduce((t, c) => t + asInt(c.stock), 0),
        };
      }),
    };
  });
}

/**
 * Validate and clean the callable payload.
 * @param {*} data request.data
 * @return {{customer: object, lines: Array<object>}}
 */
function parseWebOrderInput(data) {
  if (!isRecord(data) || !isRecord(data.customer) || !Array.isArray(data.lines)) {
    throw new HttpsError("invalid-argument", "Order details are missing.");
  }
  const customer = {
    name: cleanText(data.customer.name, 100),
    phone: cleanPhone(data.customer.phone),
    phone2: cleanPhone(data.customer.phone2),
    address: cleanText(data.customer.address, 500),
  };
  if (customer.name.length < 2) throw new HttpsError("invalid-argument", "Enter your name.");
  if (!PHONE_RE.test(customer.phone)) throw new HttpsError("invalid-argument", "Enter a valid phone number.");
  if (customer.phone2 && !PHONE_RE.test(customer.phone2)) {
    throw new HttpsError("invalid-argument", "Enter a valid second phone number, or leave it empty.");
  }
  if (customer.address.length < 5) throw new HttpsError("invalid-argument", "Enter your delivery address.");

  if (data.lines.length === 0) throw new HttpsError("invalid-argument", "Your cart is empty.");
  if (data.lines.length > MAX_LINES) throw new HttpsError("invalid-argument", "Too many items in one order.");

  const lines = data.lines.map((line) => {
    if (!isRecord(line)) throw new HttpsError("invalid-argument", "Invalid cart item.");
    const productId = cleanText(line.productId, 200);
    const optionName = line.optionName == null || line.optionName === "" ? null : cleanText(line.optionName, 200);
    const variantName = line.variantName == null || line.variantName === "" ? null : cleanText(line.variantName, 200);
    const quantity = line.quantity;
    if (!productId || productId.includes("/")) throw new HttpsError("invalid-argument", "Invalid product.");
    if ((optionName === null) !== (variantName === null)) {
      throw new HttpsError("invalid-argument", "Choose an option for every item.");
    }
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > MAX_QTY_PER_LINE) {
      throw new HttpsError("invalid-argument", "Invalid quantity.");
    }
    return { productId, optionName, variantName, quantity };
  });
  return { customer, lines };
}

exports.placeWebOrder = onCall({ region: "asia-south1" }, async (request) => {
  const { customer, lines } = parseWebOrderInput(request.data);
  const db = admin.firestore();
  const { FieldValue } = admin.firestore;

  const saleRef = db.collection("sales_new").doc();
  const summaryRef = db.collection("sales_summary").doc("overall");
  const productIds = [...new Set(lines.map((l) => l.productId))];
  const productRefs = new Map(productIds.map((id) => [id, db.collection("stock").doc(id)]));

  try {
    const totalAmount = await db.runTransaction(async (t) => {
      // ---- reads (all before any write) ----
      const snaps = new Map();
      for (const [id, ref] of productRefs) snaps.set(id, await t.get(ref));
      const customerSnap = await t.get(
        db.collection("customers").where("phone", "==", customer.phone).limit(1),
      );

      // ---- price + stock check ----
      const optionsByProduct = new Map(); // productId -> normalised options (mutated as we go)
      const balances = new Map(); // productId -> balance after
      const saleItems = [];
      const stockMoves = [];
      let subtotal = 0;

      for (const line of lines) {
        const snap = snaps.get(line.productId);
        const data = snap.exists ? snap.data() : null;
        if (!data || data.isActive === false) {
          throw new HttpsError("failed-precondition", "An item in your cart is no longer available.");
        }
        const itemName = String(data.item_name ?? data.name ?? "Item");
        const basePrice = asNumberOrNull(data.price) ?? 0;
        let unitPrice;
        let balanceAfter;
        let variantBalanceAfter = 0;

        if (line.optionName !== null) {
          if (!optionsByProduct.has(line.productId)) {
            optionsByProduct.set(line.productId, normalizeOptions(data));
          }
          const options = optionsByProduct.get(line.productId);
          const option = options.find((o) => o.name === line.optionName);
          const variant = option && option.variants.find((v) => v.name === line.variantName);
          if (!variant) {
            throw new HttpsError("failed-precondition", `The option you chose for ${itemName} is no longer available.`);
          }
          if (variant.stock < line.quantity) {
            throw new HttpsError("failed-precondition",
              `Only ${Math.max(0, variant.stock)} left of ${itemName} (${line.variantName}).`);
          }
          variant.stock -= line.quantity;
          variantBalanceAfter = variant.stock;
          unitPrice = variant.price ?? basePrice;
          balanceAfter = options.reduce(
            (total, o) => total + o.variants.reduce((s, v) => s + v.stock, 0), 0);
        } else {
          if (normalizeOptions(data).some((o) => o.variants.length > 0)) {
            throw new HttpsError("failed-precondition", `Choose an option for ${itemName}.`);
          }
          const current = balances.has(line.productId) ?
            balances.get(line.productId) :
            asInt(data.balance ?? data.stock);
          if (current < line.quantity) {
            throw new HttpsError("failed-precondition", `Only ${Math.max(0, current)} left of ${itemName}.`);
          }
          balanceAfter = current - line.quantity;
          unitPrice = basePrice;
        }
        balances.set(line.productId, balanceAfter);

        if (!(unitPrice > 0)) {
          throw new HttpsError("failed-precondition", `${itemName} can't be ordered online right now.`);
        }
        subtotal += unitPrice * line.quantity;
        saleItems.push({
          id: line.productId,
          name: itemName,
          quantity: line.quantity,
          price: unitPrice,
          optionName: line.optionName,
          variantName: line.variantName,
        });
        stockMoves.push({ line, itemName, balanceAfter, variantBalanceAfter });
      }

      const total = Math.round((subtotal + WEB_DELIVERY_FEE) * 100) / 100;

      // ---- writes ----
      t.set(saleRef, {
        customerPhone: customer.phone,
        customerName: customer.name,
        customerAddress: customer.address,
        customerPhone2: customer.phone2,
        destinationCity: null,
        destinationState: null,
        items: saleItems,
        totalAmount: total,
        deliveryFee: WEB_DELIVERY_FEE,
        createdAt: FieldValue.serverTimestamp(),
        status: "Web Sales",
        note: null,
        smsSent: false,
        courierStatus: "Pending",
        courierPartner: null,
        courierCost: null,
        trackingNumber: null,
        courierUpdatedAt: null,
        source: "web-shop",
      });

      t.set(summaryRef, {
        total_revenue: FieldValue.increment(total),
        total_orders: FieldValue.increment(1),
        last_updated: FieldValue.serverTimestamp(),
      }, { merge: true });

      for (const move of stockMoves) {
        t.set(productRefs.get(move.line.productId).collection("transactions").doc(), {
          quantity: move.line.quantity,
          type: "out",
          note: `Web Sales Transaction (Order: ${saleRef.id})`,
          timestamp: FieldValue.serverTimestamp(),
          item_name: move.itemName,
          balance_after: move.balanceAfter,
          option_name: move.line.optionName,
          variant_name: move.line.variantName,
          variant_balance_after: move.variantBalanceAfter,
        });
      }

      for (const [id, balance] of balances) {
        const update = { balance, updated_at: FieldValue.serverTimestamp() };
        if (optionsByProduct.has(id)) update.options = optionsByProduct.get(id);
        t.update(productRefs.get(id), update);
      }

      // Same fields the Flutter checkout writes (web_customer_data.dart).
      const customerDoc = { name: customer.name, phone: customer.phone, phone2: customer.phone2, address: customer.address };
      if (customerSnap.empty) t.set(db.collection("customers").doc(), customerDoc);
      else t.update(customerSnap.docs[0].ref, customerDoc);

      return total;
    });

    return { orderId: saleRef.id, totalAmount };
  } catch (error) {
    if (error instanceof HttpsError) throw error;
    console.error("placeWebOrder failed:", error);
    throw new HttpsError("internal", "Couldn't place your order. Try again.");
  }
});
