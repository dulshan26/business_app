/**
 * Curfox (Royal Express) courier API. The merchant hash stays on the server.
 * Hash: firebase functions:secrets:set CURFOX_HASH
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");
const axios = require("axios");

const CURFOX_HASH = defineSecret("CURFOX_HASH");
const REGION = "asia-south1";
// v1 on purpose: the documented v2-int-operations host answers 500 when booking
// or tracking real orders. Tokens only work on the host that issued them.
const BASE_URL = "https://v1.api.curfox.com/api";
const TRACKING_URL = `${BASE_URL}/public/order/tracking-info`;
const TENANT = "royalexpress";
const ORIGIN = { origin_city_name: "Kotte", origin_state_name: "Colombo" };
const COURIER_COST = 425;
const BOOKING_LOCK_MS = 2 * 60 * 1000;

// The statuses a merchant may set. Curfox accepts CANCELLED only before
// pickup, and RECEIVED FAILED ORDER only after the parcel is returned.
const MERCHANT_STATUSES = {
  "CANCELLED": "key_3",
  "RECEIVED FAILED ORDER": "key_21",
};
// Nothing changes on Curfox after these.
const FINAL_STATUSES = new Set(["DELIVERED", "CANCELLED", "RECEIVED FAILED ORDER"]);

const { FieldValue } = admin.firestore;
const sales = () => admin.firestore().collection("sales_new");

let session = null; // { token, businessId }, reused while this instance lives
let cachedCities = null;

async function requireStaff(request) {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const staff = await admin.firestore().collection("staff").doc(uid).get();
  if (!staff.exists) throw new HttpsError("permission-denied", "This account is not staff.");
}

/** One readable message from an axios error. */
function errorMessage(error) {
  const data = error.response?.data;
  if (data?.errors && Object.keys(data.errors).length) {
    return Object.values(data.errors).flat().join("\n");
  }
  if (data?.message) return String(data.message);
  return error.response ? `Curfox error ${error.response.status}` : "Could not reach Curfox.";
}

async function login() {
  const { data } = await axios.get(
    // "intergration" is Curfox's own spelling; the correct spelling is a 404.
    `${BASE_URL}/staff/merchant/business/test-intergration`,
    {
      params: { hash: CURFOX_HASH.value().trim() },
      headers: { "Accept": "application/json", "X-Tenant": TENANT },
      timeout: 30000,
    }
  );
  if (!data?.token || !data?.merchant_business_id) {
    throw new Error("Curfox login returned no token.");
  }
  session = { token: data.token, businessId: Number(data.merchant_business_id) };
}

/** Authenticated request, logging in again once if the token expired. */
async function curfox(method, path, data) {
  if (!session) await login();
  const send = () => axios({
    method,
    url: BASE_URL + path,
    data,
    headers: {
      "Accept": "application/json",
      "Content-Type": "application/json",
      "X-Tenant": TENANT,
      "Authorization": `Bearer ${session.token}`,
    },
    timeout: 30000,
  });
  try {
    return (await send()).data;
  } catch (error) {
    if (error.response?.status !== 401) throw error;
    await login();
    return (await send()).data;
  }
}

/** Latest courier status name, or null when there is none yet. */
async function trackingStatus(waybill) {
  const { data } = await axios.post(
    TRACKING_URL,
    { waybill_number: waybill },
    {
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "X-Tenant": TENANT,
      },
      timeout: 30000,
    }
  );
  return data?.data?.timeline?.[0]?.status?.name || null;
}

/** Curfox does not document the create reply, so look for the waybill anywhere. */
function findWaybill(node) {
  if (!node || typeof node !== "object") return null;
  for (const key of ["waybill_number", "waybill_no", "waybill"]) {
    const value = node[key];
    if ((typeof value === "string" || typeof value === "number") && String(value).trim()) {
      return String(value).trim();
    }
  }
  for (const child of Object.values(node)) {
    const found = findWaybill(child);
    if (found) return found;
  }
  return null;
}

function waybillFrom(reply) {
  const found = findWaybill(reply);
  if (found) return found;
  const first = Array.isArray(reply?.data) ? reply.data[0] : reply?.data;
  return typeof first === "string" && first.trim() ? first.trim() : null;
}

const text = (value) => (typeof value === "string" ? value.trim() : "");

function saleIdFrom(data) {
  const saleId = text(data?.saleId);
  if (!saleId || saleId.includes("/")) throw new HttpsError("invalid-argument", "Invalid order.");
  return saleId;
}

const callOptions = { region: REGION, secrets: [CURFOX_HASH] };

/** Books the sale with the courier. Returns { waybill, courierStatus, reply }. */
exports.curfoxCreateOrder = onCall(callOptions, async (request) => {
  await requireStaff(request);
  const ref = sales().doc(saleIdFrom(request.data));
  const city = text(request.data.destinationCity);
  const state = text(request.data.destinationState);
  if (!city || !state) throw new HttpsError("invalid-argument", "Select a destination city and state.");

  // Each request books a real delivery, so only one may run per sale.
  const sale = await admin.firestore().runTransaction(async (t) => {
    const data = (await t.get(ref)).data();
    if (!data) throw new HttpsError("not-found", "Order not found.");
    if (text(data.trackingNumber)) {
      throw new HttpsError("already-exists", `Already booked. Tracking number: ${data.trackingNumber}`);
    }
    if (data.courierOrderCreated === true) {
      throw new HttpsError("already-exists",
        "Already booked. Copy its waybill from the Curfox portal into Edit > Tracking Number.");
    }
    const lockedAt = data.courierBookingAt?.toMillis?.() || 0;
    if (Date.now() - lockedAt < BOOKING_LOCK_MS) {
      throw new HttpsError("aborted", "This order is already being booked. Wait 2 minutes, then check it.");
    }
    t.update(ref, { courierBookingAt: FieldValue.serverTimestamp() });
    return data;
  });

  let reply;
  try {
    if (!session) await login();
    const phone2 = text(sale.customerPhone2);
    reply = await curfox("post", "/public/merchant/order/single", {
      general_data: { merchant_business_id: session.businessId, ...ORIGIN },
      order_data: [{
        order_no: ref.id,
        customer_name: text(sale.customerName) || "Customer",
        customer_address: text(sale.customerAddress) || "No Address Provided",
        customer_phone: text(sale.customerPhone),
        ...(phone2 ? { customer_secondary_phone: phone2 } : {}),
        destination_city_name: city,
        destination_state_name: state,
        // Card orders are paid already: the courier must not collect again.
        cod: sale.paymentStatus === "Paid" ? 0 : Math.round(Number(sale.totalAmount) || 0),
        weight: 1,
        description: "if not Contact customer call me 0779833106",
        remark: "Please handle with care",
      }],
    });
  } catch (error) {
    console.error("Booking failed:", ref.id, error.response?.status || error.code, errorMessage(error));
    const isOrderRequest = String(error.config?.url || "").endsWith("/order/single");
    if (isOrderRequest && (!error.response || error.response.status >= 500)) {
      // The order may exist. Keep the lock so it is not booked twice at once.
      throw new HttpsError("unavailable",
        "Curfox did not confirm the order. Check the Curfox portal before trying again.");
    }
    await ref.update({ courierBookingAt: FieldValue.delete() });
    throw new HttpsError("failed-precondition", errorMessage(error));
  }

  const waybill = waybillFrom(reply);
  try {
    await ref.update({
      trackingNumber: waybill || "",
      courierOrderCreated: true,
      courierBookingAt: FieldValue.delete(),
      courierStatus: "Pending",
      courierPartner: "Royal Courier",
      courierCost: COURIER_COST,
      destinationCity: city,
      destinationState: state,
      status: "Sent",
      courierUpdatedAt: FieldValue.serverTimestamp(),
    });
  } catch (error) {
    console.error("Booked but not saved:", ref.id, waybill, error);
    throw new HttpsError("internal",
      `Booked, but not saved. Do NOT create it again. Waybill: ${waybill || "see Curfox portal"}`);
  }

  let courierStatus = null;
  if (waybill) {
    try {
      courierStatus = await trackingStatus(waybill);
      if (courierStatus) await ref.update({ courierStatus });
    } catch (error) {
      console.warn("First status check failed:", ref.id, errorMessage(error));
    }
  } else {
    console.error("No waybill in Curfox reply:", ref.id, JSON.stringify(reply));
  }
  return {
    waybill,
    courierStatus,
    reply: waybill ? null : String(JSON.stringify(reply)).slice(0, 300),
  };
});

/** Sets CANCELLED or RECEIVED FAILED ORDER on Curfox, then on the sale. */
exports.curfoxSetStatus = onCall(callOptions, async (request) => {
  await requireStaff(request);
  const ref = sales().doc(saleIdFrom(request.data));
  const status = text(request.data.status);
  const statusKey = Object.hasOwn(MERCHANT_STATUSES, status) ? MERCHANT_STATUSES[status] : null;
  if (!statusKey) throw new HttpsError("invalid-argument", "Invalid courier status.");
  const waybill = text((await ref.get()).data()?.trackingNumber);
  if (!waybill) throw new HttpsError("failed-precondition", "This order has no tracking number.");

  try {
    await curfox("post", "/merchant/order/status-update", {
      waybill_numbers: [waybill],
      status_key: statusKey,
      other_details: {},
    });
  } catch (error) {
    throw new HttpsError("failed-precondition", errorMessage(error));
  }
  await ref.update({ courierStatus: status, courierUpdatedAt: FieldValue.serverTimestamp() });
  return { courierStatus: status };
});

/** Every active city with its state. */
exports.curfoxCities = onCall(callOptions, async (request) => {
  await requireStaff(request);
  if (cachedCities) return { cities: cachedCities };

  const cities = [];
  try {
    // States embed their cities: 2 requests instead of ~195 city pages.
    let lastPage = 1;
    for (let page = 1; page <= lastPage; page++) {
      const reply = await curfox("get", `/public/merchant/state?page=${page}`);
      for (const state of reply.data) {
        for (const city of state.cities || []) {
          if (city.is_active === false) continue;
          cities.push({ id: city.id, name: city.name, state_name: state.name });
        }
      }
      lastPage = Number(reply.meta?.last_page) || lastPage;
    }
  } catch (error) {
    throw new HttpsError("unavailable", errorMessage(error));
  }
  cities.sort((a, b) => a.name.localeCompare(b.name));
  if (cities.length) cachedCities = cities;
  return { cities };
});

/** Hourly 8am-8pm (no SMS at night): copies courier statuses onto Sent orders. */
exports.dailyCourierSync = onSchedule(
  { schedule: "0 8-20 * * *", timeZone: "Asia/Colombo", timeoutSeconds: 540 },
  async () => {
    const snapshot = await sales().where("status", "==", "Sent").get();
    const orders = snapshot.docs.filter((doc) =>
      text(doc.data().trackingNumber) &&
      !FINAL_STATUSES.has(String(doc.data().courierStatus || "").toUpperCase()));

    let changed = 0;
    for (let i = 0; i < orders.length; i += 5) {
      await Promise.all(orders.slice(i, i + 5).map(async (doc) => {
        try {
          const status = await trackingStatus(text(doc.data().trackingNumber));
          // Write only real changes: every write also runs the sheet sync.
          if (!status || status === doc.data().courierStatus) return;
          await doc.ref.update({
            courierStatus: status,
            courierUpdatedAt: FieldValue.serverTimestamp(),
          });
          changed++;
        } catch (error) {
          console.error("Courier sync failed:", doc.id, errorMessage(error));
        }
      }));
    }
    console.log(`Courier sync: ${orders.length} checked, ${changed} changed.`);
  }
);
