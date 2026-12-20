/*
 * Tests visits.js (website visitor counter) with the Firestore emulator.
 *
 *   firebase emulators:exec --only firestore --project demo-retail \
 *     "node functions/test/visits.emulator.js"
 */
if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Run with the Firestore emulator.");
process.env.GCLOUD_PROJECT = "demo-retail";
const assert = require("node:assert/strict");
const admin = require("firebase-admin");
admin.initializeApp({ projectId: "demo-retail" });
const { recordVisit } = require("../visits");
const db = admin.firestore();

const PHONE = "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 Chrome/143.0 Mobile Safari/537.36";
let callerCount = 0;

async function visit(body, { origin = "https://techtonic.lk", agent = PHONE, address, method = "POST" } = {}) {
  const req = {
    method,
    body: typeof body === "string" ? body : JSON.stringify(body),
    headers: {
      origin,
      "user-agent": agent,
      "x-forwarded-for": `1.1.1.1, ${address ?? `10.0.0.${++callerCount}`}`,
    },
  };
  const res = { code: 0, status(c) { this.code = c; return this; }, end() { return this; } };
  await recordVisit(req, res);
  return res.code;
}

const today = () => new Date().toLocaleDateString("sv-SE", { timeZone: "Asia/Colombo" });
const counted = async () => (await db.doc(`site_stats/${today()}`).get()).data();

const tests = {
  async "counts a visitor once and every page they open"() {
    assert.equal(await visit({ first: true, source: "facebook" }), 204);
    assert.equal(await visit({ first: false }), 204);
    assert.equal(await visit({ first: true, source: "direct" }), 204);
    assert.deepEqual(await counted(), { views: 3, visitors: 2, sources: { facebook: 1, direct: 1 } });
  },
  async "visits at the same moment are all counted"() {
    await Promise.all(Array.from({ length: 20 }, () => visit({ first: true, source: "google" })));
    assert.deepEqual(await counted(), { views: 20, visitors: 20, sources: { google: 20 } });
  },
  async "an unknown source is stored as other, never as a new field"() {
    await visit({ first: true, source: "evil.name" });
    await visit({ first: true, source: { a: 1 } });
    assert.deepEqual(await counted(), { views: 2, visitors: 2, sources: { other: 2 } });
  },
  async "other websites, robots and broken calls count nothing"() {
    assert.equal(await visit({ first: true }, { origin: "https://example.com" }), 403);
    assert.equal(await visit({ first: true }, { method: "GET" }), 403);
    assert.equal(await visit("{oops"), 400);
    assert.equal(await visit({ first: true }, { agent: "Mozilla/5.0 (compatible; Googlebot/2.1)" }), 204);
    assert.equal(await counted(), undefined);
    assert.equal(await visit("null"), 204);
    assert.equal(await visit({ first: true, source: "direct" }, { agent: "Android 10; CUBOT X30" }), 204);
    assert.deepEqual(await counted(), { views: 2, visitors: 1, sources: { direct: 1 } });
  },
  async "one caller cannot flood the counter, even with a made-up address"() {
    const codes = [];
    for (let i = 0; i < 80; i++) codes.push(await visit({ first: true }, { address: "9.9.9.9" }));
    const refused = codes.filter((code) => code === 429).length;
    assert.ok(refused >= 10 && refused <= 20, `refused ${refused}`);
    assert.equal(await visit({ first: true }), 204); // others still count
  },
};

(async () => {
  let failed = 0;
  for (const [name, test] of Object.entries(tests)) {
    await db.recursiveDelete(db.collection("site_stats"));
    try { await test(); console.log("ok   " + name); } catch (e) { failed++; console.log("FAIL " + name + "\n", e); }
  }
  console.log(failed ? `${failed} failed` : "All passed");
  process.exit(failed ? 1 : 0);
})();
