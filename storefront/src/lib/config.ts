export const SITE = {
  name: "Techtonic",
  tagline: "Tech gadgets, delivered island-wide",
  url: process.env.NEXT_PUBLIC_SITE_URL ?? "https://techtonic.lk",
  phoneDisplay: "+94 77 98 33106",
  phoneTel: "+94779833106",
  whatsapp: "94779833106",
  email: "infor.smartfinance@gmail.com",
  address: "No 95/B, Dharmashoka mawatha, Aruppola, Kandy, Sri Lanka",
  social: {
    facebook: "https://facebook.com/SHSLHome",
    instagram: "https://www.instagram.com/shslhome/",
    youtube: "https://www.youtube.com/channel/UCT8PnqSYLSlIGf1772coX-g",
  },
  deliveryFee: 400,
  freeDeliveryOver: 200000,
  lowStockAt: 5,
  // false: the shop does not offer card payment. Before turning it on, set
  // PayHere's Merchant ID and secret, and deploy placeWebOrder, webOrderStatus
  // and payhereNotify.
  cardPayments: false as boolean,
  // false: checkout sends cash on delivery orders to WhatsApp instead.
  cashOnDeliveryOnline: false as boolean,
} as const;

export const FIREBASE = {
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID ?? "retail-e879d",
  apiKey:
    process.env.NEXT_PUBLIC_FIREBASE_API_KEY ??
    "AIzaSyCobSWt64hSBtYAVLPtdo_cf9mMZg-XUI4",
} as const;

// Override with NEXT_PUBLIC_FUNCTIONS_URL to use the Functions emulator.
export const FUNCTIONS_URL =
  process.env.NEXT_PUBLIC_FUNCTIONS_URL ??
  `https://asia-south1-${FIREBASE.projectId}.cloudfunctions.net`;

export function whatsappLink(message: string) {
  return `https://wa.me/${SITE.whatsapp}?text=${encodeURIComponent(message)}`;
}
