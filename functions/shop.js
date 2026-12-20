/** What the functions called by the online shop have in common. */

exports.REGION = "asia-south1";

exports.SHOP_ORIGINS = [
  "https://retail-e879d.web.app",
  "https://retail-e879d.firebaseapp.com",
  "https://techtonic.lk",
  "https://www.techtonic.lk",
];
exports.DEV_ORIGINS = ["http://localhost:3000"];

/**
 * The caller's internet address. Google adds it at the end of the list; what
 * comes before it was sent by the caller and can be made up.
 */
exports.callerAddress = (req) =>
  String(req.headers["x-forwarded-for"] ?? "").split(",").pop().trim() || req.ip || "unknown";
