"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { useCart } from "@/lib/cart";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";
import { getOrderStatus, type OrderStatus } from "@/lib/orders";

// PayHere's notice usually arrives within seconds of payment.
const POLL_MS = 3000;
const POLL_FOR_MS = 2 * 60 * 1000;
const WAITING = new Set(["awaiting_payment", "pending"]);

const COPY: Record<OrderStatus["status"], { title: string; body: string }> = {
  placed: { title: "Order placed", body: "Thank you! We'll call or message you to confirm before dispatch. Pay the courier on delivery." },
  paid: { title: "Payment received", body: "Thank you! Your order is confirmed and we'll prepare it for delivery." },
  awaiting_payment: { title: "Confirming your payment", body: "Waiting for PayHere to confirm. This usually takes a few seconds." },
  pending: { title: "Payment pending", body: "PayHere is still processing your payment. We'll confirm your order once it completes." },
  cancelled: { title: "Payment cancelled", body: "No money was taken. Your cart is still saved if you want to try again." },
  failed: { title: "Payment failed", body: "Your payment did not go through. Your cart is still saved if you want to try again." },
  chargedback: { title: "Payment reversed", body: "This payment was reversed. Please contact us." },
  needs_review: { title: "We're checking your payment", body: "Something didn't match. We'll contact you shortly." },
};

export function OrderResult() {
  const params = useSearchParams();
  const orderId = params.get("order") ?? "";
  const key = params.get("key") ?? "";
  const cancelled = params.get("cancelled") === "1";
  const { clear } = useCart();
  const [order, setOrder] = useState<OrderStatus | null>(null);
  const [error, setError] = useState("");
  const [timedOut, setTimedOut] = useState(false);

  useEffect(() => {
    if (!orderId || !key) return;
    let stop = false;
    let timer: ReturnType<typeof setTimeout>;
    const started = Date.now();
    async function load() {
      try {
        const next = await getOrderStatus(orderId, key);
        if (stop) return;
        setOrder(next);
        if (next.status === "paid" || next.status === "placed" || next.status === "pending") clear();
        const keepWaiting = WAITING.has(next.status) && !(cancelled && next.status === "awaiting_payment");
        if (keepWaiting && Date.now() - started < POLL_FOR_MS) timer = setTimeout(load, POLL_MS);
        else if (keepWaiting) setTimedOut(true);
      } catch (err) {
        if (!stop) setError(err instanceof Error ? err.message : "Could not load your order.");
      }
    }
    load();
    return () => {
      stop = true;
      clearTimeout(timer);
    };
  }, [orderId, key, cancelled, clear]);

  if (!orderId || !key || error) {
    return (
      <div className="text-center">
        <h1 className="text-xl font-semibold">Order not found</h1>
        <p className="mt-2 text-muted">{error || "This link is incomplete."}</p>
        <Link href="/shop" className="mt-5 inline-block text-sm text-brand underline">Continue shopping</Link>
      </div>
    );
  }
  if (!order) return <p className="text-center text-muted">Loading your order...</p>;

  const status = cancelled && order.status === "awaiting_payment" ? "cancelled" : order.status;
  const copy = COPY[status];
  const retry = status === "cancelled" || status === "failed";

  return (
    <div>
      <div className="text-center">
        <h1 className="text-xl font-semibold">{copy.title}</h1>
        <p className="mt-2 text-muted">
          {timedOut ? "This is taking longer than usual. Refresh this page in a minute, or contact us." : copy.body}
        </p>
        <p className="mt-1 text-xs text-muted">Order number: {orderId}</p>
      </div>

      <div className="mt-6 rounded-xl bg-surface p-4 text-sm">
        <ul className="space-y-2">
          {order.items.map((item, i) => (
            <li key={i} className="flex justify-between gap-3">
              <span>
                {item.name}
                {item.option && <span className="text-muted"> ({item.option})</span>} x{item.quantity}
              </span>
              <span className="shrink-0">{formatLKR(item.price * item.quantity)}</span>
            </li>
          ))}
        </ul>
        <div className="mt-3 flex justify-between border-t border-line pt-3 text-base font-semibold">
          <span>Total {order.payment === "cod" ? "(cash on delivery)" : ""}</span>
          <span>{formatLKR(order.total)}</span>
        </div>
      </div>

      <div className="mt-6 flex flex-wrap justify-center gap-4 text-sm">
        {retry && <Link href="/checkout" className="text-brand underline">Try again</Link>}
        <Link href="/shop" className="text-brand underline">Continue shopping</Link>
        <a href={whatsappLink(`Hi, about my order ${orderId}.`)} target="_blank" rel="noopener noreferrer" className="text-brand underline">
          Questions? WhatsApp {SITE.phoneDisplay}
        </a>
      </div>
    </div>
  );
}
