/*
 * Tests curfox.js, sms.js and firestore.rules against the Firestore emulator.
 * Curfox and text.lk are faked, so nothing real is booked or sent.
 *
 *   firebase emulators:exec --only firestore --project demo-retail \
 *     "node functions/test/backend.emulator.js"
 */
if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Run with the Firestore emulator.");
process.env.GCLOUD_PROJECT = "demo-retail";
process.env.CURFOX_HASH = "test-hash";
process.env.TEXTLK_API_KEY = "test-key";
const assert = require("node:assert/strict");

// ---- fake Curfox / text.lk ----
let calls = [];
let handlers = {};
const fail = (status, data, url) =>
  Object.assign(new Error("http"), { config: { url }, response: status ? { status, data } : undefined });
async function fake(config) {
  calls.push(config);
  const key = Object.keys(handlers).find((k) => config.url.includes(k));
  if (!key) throw new Error("Unexpected request: " + config.url);
  return { data: await handlers[key](config) };
}
fake.get = (url, o) => fake({ method: "get", url, ...o });
fake.post = (url, data, o) => fake({ method: "post", url, data, ...o });
const axiosPath = require.resolve("axios");
require.cache[axiosPath] = { id: axiosPath, filename: axiosPath, loaded: true, exports: fake };

const admin = require("firebase-admin");
admin.initializeApp({ projectId: "demo-retail" });
const curfox = require("../curfox");
const sms = require("../sms");
const db = admin.firestore();
const staff = { uid: "staff1", token: {} };
const run = (fn, data, auth = staff) => fn.run({ data, auth });
const sale = (id) => db.doc(`sales_new/${id}`).get().then((s) => s.data());
const count = (part) => calls.filter((c) => c.url.includes(part)).length;
const order = { customerPhone: "0771234567", customerName: "Test", customerAddress: "1 Main St",
  customerPhone2: "", items: [{ name: "Plug", quantity: 2 }], totalAmount: 1500.4, status: "Pending", smsSent: false };
const dest = { destinationCity: "Galle", destinationState: "Galle" };

const tests = {
  async "only staff may call"() {
    await assert.rejects(run(curfox.curfoxCreateOrder, {}, null), { code: "unauthenticated" });
    await assert.rejects(run(curfox.curfoxCities, {}, { uid: "stranger" }), { code: "permission-denied" });
    assert.equal(calls.length, 0);
  },
  async "books, saves the waybill and the first status"() {
    await db.doc("sales_new/a").set(order);
    const result = await run(curfox.curfoxCreateOrder, { saleId: "a", ...dest });
    assert.deepEqual(result, { waybill: "CA1", courierStatus: "CONFIRMED", reply: null });
    const body = calls.find((c) => c.url.includes("/order/single")).data;
    assert.equal(body.general_data.merchant_business_id, 42);
    assert.equal(body.order_data[0].cod, 1500);
    assert.equal("customer_secondary_phone" in body.order_data[0], false);
    const saved = await sale("a");
    assert.equal(saved.trackingNumber, "CA1");
    assert.equal(saved.courierStatus, "CONFIRMED");
    assert.equal(saved.status, "Sent");
    assert.equal("courierBookingAt" in saved, false);
    await assert.rejects(run(curfox.curfoxCreateOrder, { saleId: "a", ...dest }), { code: "already-exists" });
  },
  async "a card-paid order is booked with nothing to collect"() {
    await db.doc("sales_new/paid").set({ ...order, paymentStatus: "Paid" });
    await run(curfox.curfoxCreateOrder, { saleId: "paid", ...dest });
    assert.equal(calls.find((c) => c.url.includes("/order/single")).data.order_data[0].cod, 0);
  },
  async "two taps at once book one delivery"() {
    await db.doc("sales_new/b").set(order);
    const results = await Promise.allSettled([1, 2].map(() => run(curfox.curfoxCreateOrder, { saleId: "b", ...dest })));
    assert.equal(results.filter((r) => r.status === "fulfilled").length, 1);
    assert.equal(count("/order/single"), 1);
  },
  async "a rejected order can be retried, a timeout cannot"() {
    await db.doc("sales_new/c").set(order);
    handlers["/order/single"] = (c) => { throw fail(422, { errors: { x: ["Bad phone"] } }, c.url); };
    await assert.rejects(run(curfox.curfoxCreateOrder, { saleId: "c", ...dest }), { message: "Bad phone" });
    assert.equal("courierBookingAt" in (await sale("c")), false);
    handlers["/order/single"] = (c) => { throw fail(0, null, c.url); };
    await assert.rejects(run(curfox.curfoxCreateOrder, { saleId: "c", ...dest }), { code: "unavailable" });
    await assert.rejects(run(curfox.curfoxCreateOrder, { saleId: "c", ...dest }), { code: "aborted" });
  },
  async "a reply without a waybill is still recorded as booked"() {
    await db.doc("sales_new/d").set(order);
    handlers["/order/single"] = () => ({ message: "ok" });
    const result = await run(curfox.curfoxCreateOrder, { saleId: "d", ...dest });
    assert.equal(result.waybill, null);
    assert.match(result.reply, /ok/);
    await assert.rejects(run(curfox.curfoxCreateOrder, { saleId: "d", ...dest }), { code: "already-exists" });
  },
  async "an expired token is renewed and the status is set"() {
    await db.doc("sales_new/e").set({ ...order, trackingNumber: "CA9" });
    let tries = 0;
    handlers["status-update"] = (c) => { if (++tries === 1) throw fail(401, {}, c.url); return {}; };
    await run(curfox.curfoxSetStatus, { saleId: "e", status: "CANCELLED" });
    assert.equal(tries, 2);
    assert.deepEqual(calls.at(-1).data, { waybill_numbers: ["CA9"], status_key: "key_3", other_details: {} });
    assert.equal((await sale("e")).courierStatus, "CANCELLED");
    await assert.rejects(run(curfox.curfoxSetStatus, { saleId: "e", status: "toString" }), { code: "invalid-argument" });
  },
  async "cities come from every state page"() {
    const { cities } = await run(curfox.curfoxCities, {});
    assert.deepEqual(cities.map((c) => c.name), ["City 1", "City 2"]);
  },
  async "scheduled sync writes only changes and skips finished orders"() {
    await db.recursiveDelete(db.collection("sales_new"));
    await db.doc("sales_new/new").set({ ...order, status: "Sent", trackingNumber: "CA1", courierStatus: "Pending" });
    await db.doc("sales_new/same").set({ ...order, status: "Sent", trackingNumber: "CA2", courierStatus: "CONFIRMED" });
    await db.doc("sales_new/done").set({ ...order, status: "Sent", trackingNumber: "CA3", courierStatus: "DELIVERED" });
    await db.doc("sales_new/blank").set({ ...order, status: "Sent", trackingNumber: "" });
    const before = (await db.doc("sales_new/same").get()).updateTime;
    await curfox.dailyCourierSync.run({});
    assert.equal(count("tracking-info"), 2);
    assert.equal((await sale("new")).courierStatus, "CONFIRMED");
    assert.ok((await db.doc("sales_new/same").get()).updateTime.isEqual(before));
  },
  async "new order SMS is sent once and keeps smsSent a boolean"() {
    const ref = db.doc("sales_new/sms");
    await ref.set(order);
    const event = { params: { saleId: "sms" }, data: await ref.get() };
    await sms.sendSmsOnNewOrder.run(event);
    await sms.sendSmsOnNewOrder.run(event);
    assert.equal(count("text.lk"), 1);
    assert.equal(calls[0].data.recipient, "94771234567");
    assert.equal(calls[0].headers.Authorization, "Bearer test-key");
    assert.equal((await sale("sms")).smsSent, true);
  },
  async "status SMS only on a real change"() {
    const change = (a, b) => sms.sendSmsOnStatusChange.run({ params: { saleId: "x" }, data: {
      before: { data: () => ({ ...order, courierStatus: a }) }, after: { data: () => ({ ...order, courierStatus: b }) } } });
    await change(null, "Pending");
    await change("CONFIRMED", "CONFIRMED");
    assert.equal(count("text.lk"), 0);
    await change("CONFIRMED", "DELIVERED");
    assert.equal(count("text.lk"), 1);
  },
  async "rules: staff only, public catalogue"() {
    await db.doc("stock/p").set({ price: 1 });
    await db.doc("stock/p/transactions/t").set({ quantity: 1 });
    await db.doc("sales_new/r").set(order);
    const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
    const token = (uid) => `${b64({ alg: "none", typ: "JWT" })}.${b64({ sub: uid, user_id: uid, iat: 0,
      aud: "demo-retail", iss: "https://securetoken.google.com/demo-retail", firebase: { sign_in_provider: "password", identities: {} } })}.`;
    const req = async (uid, path, method = "GET") => (await fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/demo-retail/databases/(default)/documents/${path}`,
      { method, headers: { "Content-Type": "application/json", ...(uid ? { Authorization: `Bearer ${token(uid)}` } : {}) },
        body: method === "PATCH" ? JSON.stringify({ fields: { x: { integerValue: 1 } } }) : undefined })).status;
    assert.equal(await req(null, "stock/p"), 200);
    assert.equal(await req(null, "stock/p", "PATCH"), 403);
    assert.equal(await req(null, "stock/p/transactions/t"), 403);
    assert.equal(await req(null, "sales_new/r"), 403);
    assert.equal(await req("stranger", "sales_new/r"), 403);
    assert.equal(await req("stranger", "staff/stranger", "PATCH"), 403);
    assert.equal(await req("staff1", "sales_new/r"), 200);
    assert.equal(await req("staff1", "sales_new/r", "PATCH"), 200);
    assert.equal(await req("staff1", "stock/p/transactions/t", "PATCH"), 200);
    assert.equal(await req("staff1", "staff/friend", "PATCH"), 403);
  },
};

(async () => {
  await db.doc("staff/staff1").set({ name: "Test" });
  let failed = 0;
  for (const [name, test] of Object.entries(tests)) {
    calls = [];
    handlers = {
      "test-intergration": () => ({ token: "t", merchant_business_id: "42" }),
      "/order/single": () => ({ data: [{ waybill_number: "CA1" }] }),
      "tracking-info": () => ({ data: { timeline: [{ status: { name: "CONFIRMED" } }] } }),
      "status-update": () => ({}),
      "page=1": () => ({ data: [{ name: "S1", cities: [{ id: 1, name: "City 1" }, { id: 3, name: "Closed", is_active: false }] }], meta: { last_page: 2 } }),
      "page=2": () => ({ data: [{ name: "S2", cities: [{ id: 2, name: "City 2" }] }], meta: { last_page: 2 } }),
      "text.lk": () => ({}),
    };
    try { await test(); console.log("ok   " + name); } catch (e) { failed++; console.log("FAIL " + name + "\n", e); }
  }
  console.log(failed ? `${failed} failed` : "All passed");
  process.exit(failed ? 1 : 0);
})();
