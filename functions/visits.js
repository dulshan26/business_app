/**
 * Counts visits to the online shop, for "Website visitors" in the admin app.
 *
 * The shop (storefront/src/components/VisitCounter.tsx) reports each page
 * that is opened, and whether it is that browser's first one today. Only
 * totals per day are stored, in site_stats/{yyyy-mm-dd}. Nothing about a
 * person is stored.
 *
 * Anyone on the internet can call this, so the limits below keep a flood of
 * calls from costing money or drowning the real visitors. They live in memory,
 * which works because there is never more than one instance.
 */
const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const { REGION, SHOP_ORIGINS, callerAddress } = require("./shop");

const SOURCES = ["google", "facebook", "instagram", "tiktok", "whatsapp", "direct", "other"];
// Search engines and tools, but not people with a Cubot phone.
const ROBOTS = /(?<!cu)bot|crawl|spider|headless|lighthouse/i;

/** Allows `burst` calls at once, and `perSecond` more each second after. */
class Limit {
  constructor(burst, perSecond) {
    Object.assign(this, { burst, perSecond, left: burst, checkedAt: Date.now() });
  }
  allows() {
    const now = Date.now();
    this.left = Math.min(this.burst, this.left + (now - this.checkedAt) / 1000 * this.perSecond);
    this.checkedAt = now;
    if (this.left < 1) return false;
    this.left--;
    return true;
  }
}

const everyone = new Limit(200, 3);
const callers = new Map();

function isFlood(address) {
  if (callers.size > 5000) callers.clear();
  // Generous, because many phones can share one address.
  if (!callers.has(address)) callers.set(address, new Limit(60, 0.5));
  return !callers.get(address).allows() || !everyone.allows();
}

/** Today in Sri Lanka, as 2026-12-20. */
const today = () => new Date(Date.now() + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);

/** Body: {"first": true, "source": "google"}, or {"first": false}. */
exports.recordVisit = onRequest({
  region: REGION,
  maxInstances: 1,
  concurrency: 1,
  cpu: "gcf_gen1",
  timeoutSeconds: 10,
}, async (req, res) => {
  if (req.method !== "POST" || !SHOP_ORIGINS.includes(req.headers.origin)) {
    res.status(403).end();
    return;
  }
  if (isFlood(callerAddress(req))) {
    res.status(429).end();
    return;
  }
  let visit;
  try {
    visit = JSON.parse(req.body);
  } catch {
    res.status(400).end();
    return;
  }
  if (!ROBOTS.test(req.headers["user-agent"] ?? "bot")) {
    const one = admin.firestore.FieldValue.increment(1);
    const source = SOURCES.includes(visit?.source) ? visit.source : "other";
    await admin.firestore().collection("site_stats").doc(today()).set({
      views: one,
      ...(visit?.first === true ? { visitors: one, sources: { [source]: one } } : {}),
    }, { merge: true });
  }
  res.status(204).end();
});
