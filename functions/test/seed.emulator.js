/*
 * Fills the emulators with a made-up shop, to try the admin app without
 * touching the real one. See "Try it on made-up data" in README.md.
 */
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
const admin = require("firebase-admin");
admin.initializeApp({ projectId: "demo-retail" });
const db = admin.firestore();
const { Timestamp } = admin.firestore;

// Exists only inside the emulator.
const STAFF = { email: "staff@example.com", password: "made-up-shop" };

const DAY = 24 * 60 * 60 * 1000;
const now = Date.now();
const pick = (list, i) => list[i % list.length];

const PRODUCTS = [
  ["Wi-Fi Smart Plug", 2450, 24], ["4G Pocket Router", 11900, 9], ["Smart Switch 2 Gang", 4200, 0],
  ["Door Sensor", 1850, 41], ["USB-C Charger 20W", 1650, 63], ["Motion Sensor", 2100, 3],
  ["Smart LED Bulb", 1950, 58], ["Power Bank 10000mAh", 5400, 17], ["Mini UPS for Routers", 6900, 12],
  ["HDMI Cable 2m", 950, 80], ["Bluetooth Speaker", 7800, 6], ["Router 300Mbps", 8900, 14],
];
const NAMES = ["නිමල් පෙරේරා", "Kamala Silva", "Ruwan Fernando", "Fathima Nazeer", "Tharindu Jayasinghe",
  "பிரியா ராஜன்", "Sanduni Wijesekara", "Mohamed Rizwan", "Dilshan Bandara", "Ishara Gunasekara"];
const TOWNS = ["Kandy", "Galle", "Jaffna", "Negombo", "Matara", "Kurunegala"];

async function main() {
  for (const name of ["sales_new", "stock", "customers", "site_stats", "banners", "staff"]) {
    await db.recursiveDelete(db.collection(name));
  }
  const user = await admin.auth().getUserByEmail(STAFF.email).catch(() => admin.auth().createUser(STAFF));
  await db.doc(`staff/${user.uid}`).set({ email: STAFF.email });

  const batch = db.batch();
  PRODUCTS.forEach(([item_name, price, balance], i) => {
    batch.set(db.doc(`stock/item-${i + 1}`), {
      item_name, price, balance, isActive: true, category: "Smart Things", description: "", images: [],
    });
    batch.set(db.doc(`stock/item-${i + 1}/transactions/initial`), {
      item_name, type: "in", quantity: balance, balance_after: balance,
      note: "Initial stock registration", timestamp: Timestamp.fromMillis(now - 90 * DAY),
    });
  });
  batch.set(db.doc("stock/item-cable"), {
    item_name: "Charging Cable", price: 750, balance: 45, isActive: true, category: "Accessories",
    description: "", images: [], options: [
      { name: "Plug", variants: [
        { name: "USB-C", price: 750, stock: 25 }, { name: "Lightning", price: 1100, stock: 20 },
      ] },
    ],
  });

  for (let i = 0; i < 60; i++) {
    batch.set(db.doc(`customers/customer-${i + 1}`), {
      name: `${pick(NAMES, i)}${i < NAMES.length ? "" : ` ${i + 1}`}`, phone: `07100000${String(i).padStart(2, "0")}`,
      phone2: i % 4 === 0 ? `07200000${String(i).padStart(2, "0")}` : "",
      address: `${i + 1} Main Street, ${pick(TOWNS, i)}`, hasReturn: i % 11 === 0,
    });
  }

  for (let i = 0; i < 150; i++) {
    const [name, price] = pick(PRODUCTS, i);
    const quantity = 1 + i % 3;
    const status = i < 8 ? "Pending" : i < 14 ? "Sent" : pick(["Cash Collect", "Cash Collect", "Cash Collect", "Return"], i);
    batch.set(db.doc(`sales_new/order-${String(i + 1).padStart(3, "0")}`), {
      customerName: `${pick(NAMES, i)}${i % 60 < NAMES.length ? "" : ` ${i % 60 + 1}`}`,
      customerPhone: `07100000${String(i % 60).padStart(2, "0")}`,
      customerPhone2: i % 60 % 4 === 0 ? `07200000${String(i % 60).padStart(2, "0")}` : "",
      customerAddress: `${i % 60 + 1} Main Street, ${pick(TOWNS, i)}`,
      items: [{ id: `item-${i % PRODUCTS.length + 1}`, name, quantity, price, optionName: null, variantName: null }],
      totalAmount: price * quantity + 400, createdAt: Timestamp.fromMillis(now - i * 0.6 * DAY), status,
      smsSent: true, courierStatus: status === "Cash Collect" ? "DELIVERED" : "Pending",
      // Sent orders have none, as the courier cannot be asked about them here.
      trackingNumber: status === "Cash Collect" || status === "Return" ? `CA${20000000 + i}` : null,
      destinationCity: null, destinationState: null,
      note: i % 9 === 3 ? pick(["Call before delivery", "Deliver after 5 pm", "Gift wrap, no price inside"], i) : null,
    });
  }
  batch.set(db.doc("sales_new/web-order"), {
    customerName: "Anusha Dias", customerPhone: "0719999999", customerPhone2: "", customerAddress: "4 Lake Road, Colombo",
    items: [{ id: "item-cable", name: "Charging Cable", quantity: 2, price: 1100, optionName: "Plug", variantName: "Lightning" }],
    totalAmount: 2600, createdAt: Timestamp.fromMillis(now), status: "Web Sales", paymentMethod: "Card",
    paymentStatus: "Paid", smsSent: true, courierStatus: "Pending", trackingNumber: null,
  });

  for (let ago = 0; ago < 22; ago++) {
    const day = new Date(now + 5.5 * 60 * 60 * 1000 - ago * DAY).toISOString().slice(0, 10);
    const visitors = 18 + (ago * 37) % 45;
    const facebook = Math.round(visitors * 0.45);
    const google = Math.round(visitors * 0.2);
    batch.set(db.doc(`site_stats/${day}`), {
      visitors, views: visitors * 3 + ago, sources: { facebook, google, direct: visitors - facebook - google },
    });
  }
  batch.set(db.doc("banners/hero_banner"), {
    banner_title: "Smart homes start here", banner_subtitle: "Delivered island-wide",
    banner_image: "", product1_id: "item-1", product2_id: "item-2", product1_image: "", product2_image: "",
  });
  await batch.commit();
  console.log(`The made-up shop is ready. Sign in as ${STAFF.email}; the password is in ${__filename}.`);
}

main().then(() => process.exit(0), (error) => {
  console.error(error);
  process.exit(1);
});
