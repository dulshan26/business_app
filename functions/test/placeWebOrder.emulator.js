/*
 * End-to-end test of placeWebOrder against the local emulators. Wipes and seeds
 * test data in the EMULATOR only (project demo-retail, never live data).
 *
 *   firebase emulators:start --only firestore,functions --project demo-retail
 *   node functions/test/placeWebOrder.emulator.js
 */
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";
const admin = require("firebase-admin");
admin.initializeApp({ projectId: "demo-retail" });
const db = admin.firestore();
if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Emulator only");
const URL = "http://127.0.0.1:5001/demo-retail/asia-south1/placeWebOrder";

let pass = 0;
let fail = 0;
const check = (name, cond, extra) => {
  if (cond) { pass++; console.log("  ok   " + name); } else { fail++; console.log("  FAIL " + name, extra ?? ""); }
};

async function call(data) {
  const res = await fetch(URL, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ data }) });
  const body = await res.json();
  return body.error ? { error: body.error } : { result: body.result };
}

const customer = (over = {}) => ({ name: "Test Buyer", phone: "0771234567", phone2: "", address: "12 Main St, Colombo", ...over });
const get = async (path) => (await db.doc(path).get()).data();

async function seed() {
  await db.recursiveDelete(db.collection("stock"));
  for (const c of ["sales_new", "sales_summary", "customers"]) await db.recursiveDelete(db.collection(c));
  await db.doc("stock/plain").set({ item_name: "Plain Plug", price: 1000, balance: 10, isActive: true });
  await db.doc("stock/switch").set({
    item_name: "Touch Switch", price: 2500, balance: 5, isActive: true,
    options: [
      { name: "White", variants: [{ name: "1 Gang", price: 2900, stock: 3 }, { name: "2 Gang", price: null, stock: 2 }] },
      { name: "Black", variants: [{ name: "1 Gang", price: 3000, stock: 0 }] },
    ],
  });
  await db.doc("stock/legacy").set({
    item_name: "Legacy Bulb", price: 800, balance: 4, isActive: true,
    options: [{ name: "Color", values: ["Red", "Blue"] }],
    variants: [
      { id: "r", attributes: { Color: "Red" }, price: 900, stock: 1, isActive: true },
      { id: "b", attributes: { Color: "Blue" }, price: 950, stock: 3, isActive: true },
    ],
  });
  await db.doc("stock/hidden").set({ item_name: "Hidden", price: 500, balance: 5, isActive: false });
  await db.doc("stock/last").set({ item_name: "Last One", price: 700, balance: 1, isActive: true });
  await db.doc("customers/existing").set({ name: "Old Name", phone: "0711111111", phone2: "", address: "Old" });
}

(async () => {
  await seed();

  console.log("1. plain + option order");
  let r = await call({ customer: customer(), lines: [
    { productId: "plain", optionName: null, variantName: null, quantity: 2, price: 1 },
    { productId: "switch", optionName: "White", variantName: "1 Gang", quantity: 2 },
  ] });
  check("succeeds", r.result && r.result.orderId, r.error);
  check("total = 2*1000 + 2*2900 + 400 (client price ignored)", r.result?.totalAmount === 8200, r.result);
  const orderId = r.result?.orderId;
  const sale = orderId ? await get(`sales_new/${orderId}`) : {};
  check("sale status Web Sales", sale.status === "Web Sales");
  check("courierStatus Pending, smsSent false", sale.courierStatus === "Pending" && sale.smsSent === false);
  check("createdAt is a server timestamp", sale.createdAt instanceof admin.firestore.Timestamp);
  check("sale items carry option + price", sale.items?.[1]?.optionName === "White" && sale.items?.[1]?.price === 2900, sale.items);
  check("plain balance 10 -> 8", (await get("stock/plain")).balance === 8);
  const sw = await get("stock/switch");
  check("switch White/1 Gang stock 3 -> 1", sw.options[0].variants[0].stock === 1, sw.options);
  check("switch balance = sum of option stock (1+2+0=3)", sw.balance === 3, sw.balance);
  const tx = await db.collection("stock/plain/transactions").get();
  check("stock transaction written", tx.size === 1 && tx.docs[0].data().type === "out" && tx.docs[0].data().balance_after === 8);
  const sum = await get("sales_summary/overall");
  check("summary incremented", sum.total_orders === 1 && sum.total_revenue === 8200, sum);
  let cust = await db.collection("customers").where("phone", "==", "0771234567").get();
  check("customer created", cust.size === 1);

  console.log("2. same phone again, option price falls back to base");
  r = await call({ customer: customer({ name: "New Name", address: "New address 1" }), lines: [
    { productId: "switch", optionName: "White", variantName: "2 Gang", quantity: 1 },
  ] });
  check("succeeds", !!r.result, r.error);
  check("null option price uses base 2500 (+400)", r.result?.totalAmount === 2900, r.result);
  cust = await db.collection("customers").where("phone", "==", "0771234567").get();
  check("customer updated, not duplicated", cust.size === 1 && cust.docs[0].data().name === "New Name");

  console.log("3. oversell is rejected with no writes");
  const before = await get("stock/plain");
  r = await call({ customer: customer(), lines: [
    { productId: "plain", optionName: null, variantName: null, quantity: 1 },
    { productId: "switch", optionName: "White", variantName: "1 Gang", quantity: 2 },
  ] });
  check("failed-precondition", r.error?.status === "FAILED_PRECONDITION", r);
  check("plain stock untouched", (await get("stock/plain")).balance === before.balance);
  check("sold-out option rejected", (await call({ customer: customer(), lines: [{ productId: "switch", optionName: "Black", variantName: "1 Gang", quantity: 1 }] })).error?.status === "FAILED_PRECONDITION");

  console.log("4. bad input");
  check("bad phone", (await call({ customer: customer({ phone: "12345" }), lines: [{ productId: "plain", optionName: null, variantName: null, quantity: 1 }] })).error?.status === "INVALID_ARGUMENT");
  check("empty cart", (await call({ customer: customer(), lines: [] })).error?.status === "INVALID_ARGUMENT");
  check("quantity 0", (await call({ customer: customer(), lines: [{ productId: "plain", optionName: null, variantName: null, quantity: 0 }] })).error?.status === "INVALID_ARGUMENT");
  check("fractional quantity", (await call({ customer: customer(), lines: [{ productId: "plain", optionName: null, variantName: null, quantity: 1.5 }] })).error?.status === "INVALID_ARGUMENT");
  check("path in productId", (await call({ customer: customer(), lines: [{ productId: "plain/transactions/x", optionName: null, variantName: null, quantity: 1 }] })).error?.status === "INVALID_ARGUMENT");
  check("missing payload", (await call(null)).error?.status === "INVALID_ARGUMENT");

  console.log("5. unavailable items");
  check("inactive product", (await call({ customer: customer(), lines: [{ productId: "hidden", optionName: null, variantName: null, quantity: 1 }] })).error?.status === "FAILED_PRECONDITION");
  check("unknown product", (await call({ customer: customer(), lines: [{ productId: "nope", optionName: null, variantName: null, quantity: 1 }] })).error?.status === "FAILED_PRECONDITION");
  check("option product without option", (await call({ customer: customer(), lines: [{ productId: "switch", optionName: null, variantName: null, quantity: 1 }] })).error?.status === "FAILED_PRECONDITION");
  check("unknown option value", (await call({ customer: customer(), lines: [{ productId: "switch", optionName: "White", variantName: "9 Gang", quantity: 1 }] })).error?.status === "FAILED_PRECONDITION");

  console.log("6. legacy options format, two lines of one product");
  r = await call({ customer: customer({ phone: "+94711111111" }), lines: [
    { productId: "legacy", optionName: "Color", variantName: "Red", quantity: 1 },
    { productId: "legacy", optionName: "Color", variantName: "Blue", quantity: 2 },
  ] });
  check("succeeds", !!r.result, r.error);
  check("total 900 + 2*950 + 400", r.result?.totalAmount === 3200, r.result);
  const lg = await get("stock/legacy");
  check("options rewritten nested: Red 0, Blue 1", lg.options?.[0]?.variants?.[0]?.stock === 0 && lg.options?.[0]?.variants?.[1]?.stock === 1, lg.options);
  check("legacy balance = 1", lg.balance === 1, lg.balance);
  check("2 legacy transactions", (await db.collection("stock/legacy/transactions").get()).size === 2);

  console.log("7. two buyers race for the last unit");
  const line = [{ productId: "last", optionName: null, variantName: null, quantity: 1 }];
  const [a, b] = await Promise.all([call({ customer: customer({ phone: "0751111111" }), lines: line }), call({ customer: customer({ phone: "0752222222" }), lines: line })]);
  check("exactly one succeeds", [a, b].filter((x) => x.result).length === 1, [a, b]);
  check("stock ends at 0, never negative", (await get("stock/last")).balance === 0);

  const orders = await db.collection("sales_new").get();
  check("4 orders total in sales_new", orders.size === 4, orders.size);

  console.log(`\n${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
