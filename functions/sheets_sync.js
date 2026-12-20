/**
 * Pushes Firestore data to the "TV transaction" Google Sheet.
 *
 *   sales_new/{id}                 -> "Web sales" tab      (one row per order, updated in place)
 *   stock/{id}                     -> "Web stock" tab      (one row per item or variant)
 *   stock/{id}/transactions/{tid}  -> "Web stock log" tab  (append only)
 *
 * Auth uses the function's own runtime service account (no key file).
 * Share the sheet with that service account's email as Editor.
 */
const {
  onDocumentWritten,
  onDocumentCreated,
} = require("firebase-functions/v2/firestore");

const SPREADSHEET_ID =
  process.env.SALES_SHEET_ID || "1qZ1-Wr5VaZeV9kdmp8rL9KY7F__8GvB-Vb6ADxGssAk";
const REGION = "asia-south1";
const TZ = "Asia/Colombo";

let sheetsClient;
async function sheets() {
  if (!sheetsClient) {
    // Loaded here, not at the top: it is slow, and every function reads this
    // file when it wakes up.
    const { google } = require("googleapis");
    const auth = new google.auth.GoogleAuth({
      scopes: ["https://www.googleapis.com/auth/spreadsheets"],
    });
    sheetsClient = google.sheets({ version: "v4", auth });
  }
  return sheetsClient;
}

function fmtDate(value) {
  if (!value) return "";
  const d = typeof value.toDate === "function" ? value.toDate() : new Date(value);
  if (isNaN(d.getTime())) return "";
  // yyyy-MM-dd HH:mm in Sri Lanka time, parsed as a date by Sheets
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: TZ,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).formatToParts(d);
  const p = Object.fromEntries(parts.map((x) => [x.type, x.value]));
  return `${p.year}-${p.month}-${p.day} ${p.hour}:${p.minute}`;
}

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

/** Find the 1-based row of `key` in column A of `tab`, or 0 if absent. */
async function findRow(api, tab, key) {
  const res = await api.spreadsheets.values.get({
    spreadsheetId: SPREADSHEET_ID,
    range: `'${tab}'!A:A`,
  });
  const rows = res.data.values || [];
  for (let i = 1; i < rows.length; i++) {
    if (rows[i][0] === key) return i + 1;
  }
  return 0;
}

/** Update the row with this key (columns A..lastCol only), or append it. */
async function upsertRow(tab, key, values, lastCol) {
  const api = await sheets();
  const row = await findRow(api, tab, key);
  if (row) {
    await api.spreadsheets.values.update({
      spreadsheetId: SPREADSHEET_ID,
      range: `'${tab}'!A${row}:${lastCol}${row}`,
      valueInputOption: "USER_ENTERED",
      requestBody: { values: [values] },
    });
  } else {
    await api.spreadsheets.values.append({
      spreadsheetId: SPREADSHEET_ID,
      range: `'${tab}'!A:A`,
      valueInputOption: "USER_ENTERED",
      insertDataOption: "INSERT_ROWS",
      requestBody: { values: [values] },
    });
  }
}

/* ---------------------------- Sales ---------------------------- */
// A Order ID | B Date | C Customer | D Phone | E Address | F Items | G Total |
// H Status | I Courier status | J Courier | K Tracking | L Courier cost |
// M Payment received (typed by hand, never overwritten)
function saleRow(id, d) {
  const items = (d.items || [])
    .map((it) => {
      const variant = [it.optionName, it.variantName].filter(Boolean).join(" ");
      return `${it.name || ""}${variant ? " (" + variant + ")" : ""} x${num(it.quantity)}`;
    })
    .join(", ");
  return [
    id,
    fmtDate(d.createdAt),
    d.customerName || "",
    d.customerPhone ? `'${d.customerPhone}` : "",
    d.customerAddress || "",
    items,
    num(d.totalAmount),
    d.status || "",
    d.courierStatus || "",
    d.courierPartner || "",
    d.trackingNumber || "",
    num(d.courierCost),
  ];
}

exports.syncSaleToSheet = onDocumentWritten(
  { document: "sales_new/{saleId}", region: REGION },
  async (event) => {
    const id = event.params.saleId;
    const after = event.data.after;
    if (!after.exists) {
      // Order deleted in the app: keep the row, mark it.
      const api = await sheets();
      const row = await findRow(api, "Web sales", id);
      if (row) {
        await api.spreadsheets.values.update({
          spreadsheetId: SPREADSHEET_ID,
          range: `'Web sales'!H${row}`,
          valueInputOption: "USER_ENTERED",
          requestBody: { values: [["Deleted"]] },
        });
      }
      return;
    }
    await upsertRow("Web sales", id, saleRow(id, after.data()), "L");
  }
);

/* ---------------------------- Stock ---------------------------- */
// A Key | B Item ID | C Item | D Category | E Option | F Variant | G Price |
// H Stock | I Updated | J Cost price (typed by hand, never overwritten)
function stockRows(id, d) {
  const name = d.item_name || d.name || "";
  const category = d.category || "";
  const updated = fmtDate(d.updated_at || d.updatedAt);
  const rows = [];
  for (const option of d.options || []) {
    for (const v of option.variants || []) {
      rows.push([
        `${id}|${option.name || ""}|${v.name || ""}`,
        id,
        name,
        category,
        option.name || "",
        v.name || "",
        num(v.price != null ? v.price : d.price),
        num(v.stock),
        updated,
      ]);
    }
  }
  if (rows.length === 0) {
    rows.push([
      `${id}||`,
      id,
      name,
      category,
      "",
      "",
      num(d.price),
      num(d.balance != null ? d.balance : d.stock),
      updated,
    ]);
  }
  return rows;
}

exports.syncStockToSheet = onDocumentWritten(
  { document: "stock/{itemId}", region: REGION },
  async (event) => {
    const id = event.params.itemId;
    const after = event.data.after;
    if (!after.exists) {
      // Item deleted: set stock to 0 on its rows.
      const api = await sheets();
      const res = await api.spreadsheets.values.get({
        spreadsheetId: SPREADSHEET_ID,
        range: "'Web stock'!A:B",
      });
      const rows = res.data.values || [];
      const data = [];
      for (let i = 1; i < rows.length; i++) {
        if (rows[i][1] === id) {
          data.push({ range: `'Web stock'!H${i + 1}`, values: [[0]] });
        }
      }
      if (data.length) {
        await api.spreadsheets.values.batchUpdate({
          spreadsheetId: SPREADSHEET_ID,
          requestBody: { valueInputOption: "USER_ENTERED", data },
        });
      }
      return;
    }
    // Rows are written one at a time so a retry never creates duplicates.
    for (const row of stockRows(id, after.data())) {
      await upsertRow("Web stock", row[0], row, "I");
    }
  }
);

/* -------------------------- Stock log -------------------------- */
// A Date | B Item | C Option | D Variant | E Type | F Quantity |
// G Balance after | H Note
exports.logStockMovement = onDocumentCreated(
  {
    document: "stock/{itemId}/transactions/{transId}",
    region: REGION,
  },
  async (event) => {
    const d = event.data.data();
    const api = await sheets();
    const type = d.type || "";
    // Web orders store the quantity as negative, shop sales as positive.
    // Show out-movements as negative and in-movements as positive.
    const qty = Math.abs(num(d.quantity)) * (type === "out" ? -1 : 1);
    await api.spreadsheets.values.append({
      spreadsheetId: SPREADSHEET_ID,
      range: "'Web stock log'!A:A",
      valueInputOption: "USER_ENTERED",
      insertDataOption: "INSERT_ROWS",
      requestBody: {
        values: [
          [
            fmtDate(d.timestamp),
            d.item_name || "",
            d.option_name || "",
            d.variant_name || "",
            type,
            qty,
            d.balance_after != null ? num(d.balance_after) : "",
            d.note || "",
          ],
        ],
      },
    });
  }
);
