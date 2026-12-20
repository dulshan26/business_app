const { setGlobalOptions } = require("firebase-functions/v2");
const admin = require("firebase-admin");

admin.initializeApp();
setGlobalOptions({ maxInstances: 10 });

// Loads the database connection now, while Google gives a starting function
// extra CPU. Otherwise its first caller waits for that.
void require("@google-cloud/firestore").v1;

/* Customer SMS (text.lk) */
Object.assign(exports, require("./sms"));

/* Courier orders and statuses (Curfox / Royal Express) */
Object.assign(exports, require("./curfox"));

/* Storefront orders and PayHere payments */
Object.assign(exports, require("./web_orders"));

/* Website visitor counter */
Object.assign(exports, require("./visits"));

/* Google Sheet sync (sales, stock, stock log) */
Object.assign(exports, require("./sheets_sync"));
