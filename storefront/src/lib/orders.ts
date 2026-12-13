import { FIREBASE } from "./config";
import type { CartLine } from "./cart";

// Override with NEXT_PUBLIC_FUNCTIONS_URL to use the Functions emulator.
const FUNCTIONS_URL =
  process.env.NEXT_PUBLIC_FUNCTIONS_URL ??
  `https://asia-south1-${FIREBASE.projectId}.cloudfunctions.net`;

export type PaymentChoice = "card" | "cod";

export type Customer = {
  name: string;
  phone: string;
  email: string;
  address: string;
  city: string;
  note: string;
};

export type PlacedOrder = {
  orderId: string;
  key: string;
  status: string;
  total: number;
  payhere?: { action: string; fields: Record<string, string> };
};

export type OrderStatus = {
  status:
    | "placed"
    | "awaiting_payment"
    | "pending"
    | "paid"
    | "cancelled"
    | "failed"
    | "chargedback"
    | "needs_review";
  payment: PaymentChoice;
  total: number;
  items: { name: string; quantity: number; price: number; option: string | null }[];
};

/** Calls a Firebase callable function over plain HTTPS. */
async function callFunction<T>(name: string, data: unknown): Promise<T> {
  let res: Response;
  try {
    res = await fetch(`${FUNCTIONS_URL}/${name}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ data }),
    });
  } catch {
    throw new Error("Could not reach the shop. Check your connection and try again.");
  }
  const json = (await res.json().catch(() => ({}))) as {
    result?: T;
    error?: { message?: string };
  };
  if (!res.ok || json.error || json.result === undefined) {
    throw new Error(json.error?.message || "Something went wrong. Please try again.");
  }
  return json.result;
}

/** Prices are worked out on the server; only IDs, choices and quantities go up. */
export function placeOrder(input: {
  customer: Customer;
  lines: CartLine[];
  payment: PaymentChoice;
  website: string;
}) {
  return callFunction<PlacedOrder>("placeWebOrder", {
    customer: input.customer,
    payment: input.payment,
    website: input.website,
    items: input.lines.map((l) => ({
      productId: l.productId,
      attributes: l.attributes,
      qty: l.qty,
    })),
  });
}

export function getOrderStatus(orderId: string, key: string) {
  return callFunction<OrderStatus>("webOrderStatus", { orderId, key });
}

/** Sends the browser to PayHere's checkout page with the server-signed form. */
export function goToPayHere(payhere: NonNullable<PlacedOrder["payhere"]>) {
  const form = document.createElement("form");
  form.method = "POST";
  form.action = payhere.action;
  for (const [name, value] of Object.entries(payhere.fields)) {
    const input = document.createElement("input");
    input.type = "hidden";
    input.name = name;
    input.value = value;
    form.appendChild(input);
  }
  document.body.appendChild(form);
  form.submit();
}
