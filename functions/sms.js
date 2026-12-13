/**
 * Customer SMS through text.lk.
 * Key: firebase functions:secrets:set TEXTLK_API_KEY
 */
const {
  onDocumentCreated,
  onDocumentUpdated,
} = require("firebase-functions/v2/firestore");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");
const axios = require("axios");

const TEXTLK_API_KEY = defineSecret("TEXTLK_API_KEY");

/** 0771234567 / +94771234567 -> 94771234567 */
function smsPhone(value) {
  const phone = String(value || "").replace(/[\s-]/g, "");
  if (phone.startsWith("0")) return "94" + phone.substring(1);
  return phone.replace(/^\+/, "");
}

function itemNames(items) {
  return (items || [])
    .map((i) => {
      const option = [i.optionName, i.variantName].filter(Boolean).join(" ");
      return `${i.name}${option ? ` (${option})` : ""} x${i.quantity}`;
    })
    .join(", ");
}

async function sendSms(phone, message) {
  await axios.post(
    "https://app.text.lk/api/v3/sms/send",
    { recipient: smsPhone(phone), sender_id: "Techtonic", message },
    {
      headers: {
        "Authorization": `Bearer ${TEXTLK_API_KEY.value()}`,
        "Content-Type": "application/json",
      },
      timeout: 20000,
    }
  );
}

exports.sendSmsOnNewOrder = onDocumentCreated(
  { document: "sales_new/{saleId}", region: "asia-south1", secrets: [TEXTLK_API_KEY] },
  async (event) => {
    const ref = event.data.ref;

    // Events can be delivered twice, so claim the order before sending.
    // smsSent must stay a boolean: the Flutter app reads it as one.
    const order = await admin.firestore().runTransaction(async (t) => {
      const data = (await t.get(ref)).data();
      if (!data || data.smsSent === true || !data.customerPhone) return null;
      t.update(ref, { smsSent: true });
      return data;
    });
    if (!order) return;

    try {
      await sendSms(
        order.customerPhone,
`Hi ${order.customerName || "Customer"},

Your order has been placed!

Items: ${itemNames(order.items)}
Amount: Rs.${order.totalAmount || 0}

- techtonic.lk`
      );
      await ref.update({ smsSentAt: admin.firestore.FieldValue.serverTimestamp() });
    } catch (error) {
      console.error("New order SMS failed:", event.params.saleId, error.response?.data || error.message);
      await ref.update({ smsSent: false });
    }
  }
);

exports.sendSmsOnStatusChange = onDocumentUpdated(
  { document: "sales_new/{saleId}", secrets: [TEXTLK_API_KEY] },
  async (event) => {
    const before = event.data.before.data();
    const order = event.data.after.data();
    // A missing status means Pending, so filling it in is not a change.
    const status = order.courierStatus || "Pending";
    if (status === (before.courierStatus || "Pending") || !order.customerPhone) return;

    try {
      await sendSms(
        order.customerPhone,
`Hi ${order.customerName || "Customer"},

Your order status has been updated to: ${status}

Items: ${itemNames(order.items)}
Tracking: ${order.trackingNumber || "N/A"}

- techtonic.lk`
      );
    } catch (error) {
      console.error("Status SMS failed:", event.params.saleId, error.response?.data || error.message);
    }
  }
);
