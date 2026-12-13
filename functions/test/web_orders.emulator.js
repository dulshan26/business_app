/*
 * Tests web_orders.js (storefront orders, PayHere) with the Firestore emulator.
 * No real payment is made: PayHere notices are built here and signed with a
 * test secret.
 *
 *   firebase emulators:exec --only firestore --project demo-retail \
 *     "node functions/test/web_orders.emulator.js"
 */
if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Run with the Firestore emulator.");
process.env.GCLOUD_PROJECT = "demo-retail";
process.env.PAYHERE_MERCHANT_ID = "1211149";
process.env.PAYHERE_MERCHANT_SECRET = "test-secret";
process.env.PAYHERE_MODE = "sandbox";
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const admin = require("firebase-admin");
admin.initializeApp({ projectId: "demo-retail" });
const web = require("../web_orders");
const db = admin.firestore();

const md5 = (t) => crypto.createHash("md5").update(t).digest("hex").toUpperCase();
let ipCounter = 0;
const call = (fn, data, ip) => fn.run({
  data, rawRequest: { ip: ip ?? `10.0.0.${++ipCounter}`, headers: { origin: "https://techtonic.lk" } },
});
const customer = (phone = "0771234567") => ({
  name: "Nimal Perera", phone, email: "nimal@example.com", address: "1 Main St", city: "Kandy", note: "",
});
const cart = [
  { productId: "plug", qty: 2, price: 1 }, // price from the browser must be ignored
  { productId: "switch", attributes: { Colour: "White" }, qty: 1 },
];
const get = (path) => db.doc(path).get().then((s) => s.data());
async function notify(fields) {
  const body = { merchant_id: "1211149", payment_id: "320025", method: "VISA", status_message: "ok", ...fields };
  body.md5sig ??= md5(body.merchant_id + body.order_id + body.payhere_amount + body.payhere_currency +
    body.status_code + md5("test-secret"));
  const res = { code: 0, status(c) { this.code = c; return this; }, send() { return this; } };
  await web.payhereNotify({ method: "POST", body, headers: {} }, res);
  return res.code;
}

const tests = {
  async "cash on delivery: server prices, takes stock, reaches the admin app"() {
    const r = await call(web.placeWebOrder, { customer: customer(), items: cart, payment: "cod" });
    assert.equal(r.total, 2 * 1500 + 3000 + 400);
    const sale = await get(`sales_new/${r.orderId}`);
    assert.equal(sale.status, "Web Sales");
    assert.equal(sale.paymentMethod, "COD");
    assert.equal(sale.paymentStatus, "Unpaid");
    assert.equal(sale.smsSent, false);
    assert.equal(sale.customerAddress, "1 Main St, Kandy");
    assert.deepEqual(sale.items.map((i) => [i.id, i.price, i.optionName, i.variantName]),
        [["plug", 1500, null, null], ["switch", 3000, "Colour", "White"]]);
    assert.equal((await get("stock/plug")).balance, 8);
    const sw = await get("stock/switch");
    assert.deepEqual(sw.options[0].variants.map((v) => v.stock), [2, 2]);
    assert.equal(sw.balance, 4);
    assert.equal((await db.collection("stock/plug/transactions").get()).size, 1);
    assert.equal((await get("sales_summary/overall")).total_orders, 1);
    const status = await call(web.webOrderStatus, { orderId: r.orderId, key: r.key });
    assert.equal(status.status, "placed");
    assert.equal(JSON.stringify(status).includes("0771234567"), false);
  },
  async "refuses bad orders without writing anything"() {
    const reject = (items, code, extra = {}) => assert.rejects(
        call(web.placeWebOrder, { customer: customer(), items, payment: "cod", ...extra }), { code });
    await reject([{ productId: "plug", qty: 11 }], "failed-precondition"); // only 10 in stock
    await reject([{ productId: "switch", qty: 1 }], "failed-precondition"); // option required
    await reject([{ productId: "switch", attributes: { Colour: "Pink" }, qty: 1 }], "failed-precondition");
    await reject([{ productId: "hidden", qty: 1 }], "failed-precondition");
    await reject([{ productId: "nope", qty: 1 }], "failed-precondition");
    await reject([{ productId: "plug", qty: 0 }], "invalid-argument");
    await reject([{ productId: "../x", qty: 1 }], "invalid-argument");
    await reject([{ productId: "plug", qty: 1 }], "invalid-argument", { website: "spam" });
    await assert.rejects(call(web.placeWebOrder,
        { customer: { ...customer(), phone: "123" }, items: cart, payment: "cod" }), { code: "invalid-argument" });
    await assert.rejects(call(web.placeWebOrder,
        { customer: { ...customer(), email: "" }, items: cart, payment: "card" }), { code: "invalid-argument" });
    assert.equal((await db.collection("sales_new").get()).size, 0);
    assert.equal((await get("stock/plug")).balance, 10);
  },
  async "card: signed PayHere form, nothing sold until paid"() {
    const r = await call(web.placeWebOrder, { customer: customer(), items: cart, payment: "card" });
    const f = r.payhere.fields;
    assert.equal(r.payhere.action, "https://sandbox.payhere.lk/pay/checkout");
    assert.equal(f.amount, "6400.00");
    assert.equal(f.hash, md5("1211149" + r.orderId + "6400.00" + "LKR" + md5("test-secret")));
    assert.equal(f.notify_url, "https://asia-south1-demo-retail.cloudfunctions.net/payhereNotify");
    assert.ok(f.return_url.startsWith(`https://techtonic.lk/checkout/result?order=${r.orderId}&key=`));
    assert.equal(f.first_name, "Nimal");
    assert.equal(f.last_name, "Perera");
    assert.equal(JSON.stringify(f).includes("test-secret"), false);
    assert.equal((await db.collection("sales_new").get()).size, 0);
    assert.equal((await get("stock/plug")).balance, 10);
  },
  async "a forged or wrong-amount notice changes nothing"() {
    const r = await call(web.placeWebOrder, { customer: customer(), items: cart, payment: "card" });
    const base = { order_id: r.orderId, payhere_amount: "6400.00", payhere_currency: "LKR", status_code: "2" };
    assert.equal(await notify({ ...base, md5sig: "0".repeat(32) }), 400);
    assert.equal(await notify({ ...base, merchant_id: "999" }), 400);
    assert.equal(await notify({ ...base, payhere_amount: "1.00" }), 200);
    assert.equal((await get(`web_orders/${r.orderId}`)).status, "needs_review");
    assert.equal((await db.collection("sales_new").get()).size, 0);
    assert.equal((await get("stock/plug")).balance, 10);
  },
  async "a valid paid notice sells once, even if sent twice"() {
    const r = await call(web.placeWebOrder, { customer: customer(), items: cart, payment: "card" });
    const base = { order_id: r.orderId, payhere_amount: "6400.00", payhere_currency: "LKR" };
    assert.equal(await notify({ ...base, status_code: "0" }), 200);
    assert.equal((await get(`web_orders/${r.orderId}`)).status, "pending");
    assert.equal(await notify({ ...base, status_code: "2" }), 200);
    assert.equal(await notify({ ...base, status_code: "2" }), 200);
    assert.equal(await notify({ ...base, status_code: "-2" }), 200); // late failure must not undo
    const sale = await get(`sales_new/${r.orderId}`);
    assert.equal(sale.paymentStatus, "Paid");
    assert.equal(sale.paymentMethod, "Card");
    assert.equal(sale.payherePaymentId, "320025");
    assert.equal((await get(`web_orders/${r.orderId}`)).status, "paid");
    assert.equal((await get("stock/plug")).balance, 8);
    assert.equal((await get("sales_summary/overall")).total_orders, 1);
    assert.equal((await call(web.webOrderStatus, { orderId: r.orderId, key: r.key })).status, "paid");
    await assert.rejects(call(web.webOrderStatus, { orderId: r.orderId, key: "guess" }), { code: "not-found" });
    assert.equal(await notify({ ...base, status_code: "-3" }), 200);
    assert.equal((await get(`sales_new/${r.orderId}`)).paymentStatus, "Chargeback");
  },
  async "cancelled card payment"() {
    const r = await call(web.placeWebOrder, { customer: customer(), items: cart, payment: "card" });
    assert.equal(await notify({ order_id: r.orderId, payhere_amount: "6400.00", payhere_currency: "LKR", status_code: "-1" }), 200);
    assert.equal((await get(`web_orders/${r.orderId}`)).status, "cancelled");
    assert.equal((await db.collection("sales_new").get()).size, 0);
  },
  async "too many orders from one phone or address are refused"() {
    for (let i = 0; i < 5; i++) {
      await call(web.placeWebOrder, { customer: customer("0711111111"), items: [{ productId: "plug", qty: 1 }], payment: "card" });
    }
    await assert.rejects(call(web.placeWebOrder,
        { customer: customer("0711111111"), items: [{ productId: "plug", qty: 1 }], payment: "card" }), { code: "resource-exhausted" });
    for (let i = 0; i < 10; i++) {
      await call(web.placeWebOrder, { customer: customer(`07000000${10 + i}`), items: [{ productId: "plug", qty: 1 }], payment: "card" }, "9.9.9.9");
    }
    await assert.rejects(call(web.placeWebOrder,
        { customer: customer("0722222222"), items: [{ productId: "plug", qty: 1 }], payment: "card" }, "9.9.9.9"), { code: "resource-exhausted" });
  },
};

(async () => {
  let failed = 0;
  for (const [name, test] of Object.entries(tests)) {
    for (const c of ["sales_new", "web_orders", "web_order_limits", "stock", "sales_summary"]) {
      await db.recursiveDelete(db.collection(c));
    }
    await db.doc("stock/plug").set({ item_name: "Plug", price: 1500, balance: 10 });
    await db.doc("stock/hidden").set({ item_name: "Old", price: 100, balance: 5, isActive: false });
    await db.doc("stock/switch").set({ item_name: "Switch", price: 2500, balance: 5, options: [
      { name: "Colour", variants: [{ name: "White", price: 3000, stock: 3 }, { name: "Black", stock: 2 }] },
    ] });
    try { await test(); console.log("ok   " + name); } catch (e) { failed++; console.log("FAIL " + name + "\n", e); }
  }
  console.log(failed ? `${failed} failed` : "All passed");
  process.exit(failed ? 1 : 0);
})();
