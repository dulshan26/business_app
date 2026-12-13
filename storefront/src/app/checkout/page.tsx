"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useCart } from "@/lib/cart";
import { SITE } from "@/lib/config";
import { formatLKR } from "@/lib/format";
import { goToPayHere, placeOrder, type PaymentChoice } from "@/lib/orders";

export default function CheckoutPage() {
  const { lines, ready, subtotal, clear } = useCart();
  const router = useRouter();
  const [form, setForm] = useState({ name: "", phone: "", email: "", address: "", city: "", note: "" });
  const [payment, setPayment] = useState<PaymentChoice>("card");
  const [website, setWebsite] = useState(""); // hidden; only bots fill it
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const delivery = subtotal >= SITE.freeDeliveryOver ? 0 : SITE.deliveryFee;

  const set = (key: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (busy) return;
    const phone = form.phone.replace(/\s+/g, "");
    if (!form.name.trim() || !form.address.trim() || !form.city.trim()) {
      setError("Enter your name, address and city.");
      return;
    }
    if (!/^(\+94|0)?\d{9,10}$/.test(phone)) {
      setError("Enter a valid phone number, like 0771234567.");
      return;
    }
    if (payment === "card" && !/^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(form.email.trim())) {
      setError("Enter your email address for the card receipt.");
      return;
    }
    setError("");
    setBusy(true);
    try {
      const order = await placeOrder({
        customer: { ...form, phone, email: form.email.trim() },
        lines,
        payment,
        website,
      });
      if (order.payhere) {
        // The cart is cleared on the result page once PayHere confirms payment.
        goToPayHere(order.payhere);
        return;
      }
      clear();
      router.push(`/checkout/result?order=${order.orderId}&key=${encodeURIComponent(order.key)}`);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not place the order.");
      setBusy(false);
    }
  }

  if (!ready) return <div className="mx-auto h-64 max-w-3xl px-4 py-8" />;

  if (lines.length === 0) {
    return (
      <div className="mx-auto max-w-xl px-4 py-16 text-center">
        <h1 className="text-xl font-semibold">Your cart is empty</h1>
        <Link href="/shop" className="mt-5 inline-block text-sm text-brand underline">Browse products</Link>
      </div>
    );
  }

  const input = "mt-1 w-full rounded-lg border border-line px-3 py-2 text-sm outline-none focus:border-brand";

  return (
    <div className="mx-auto grid max-w-4xl gap-8 px-4 py-8 md:grid-cols-[1fr_320px]">
      <form onSubmit={submit} className="space-y-4" noValidate>
        <h1 className="text-2xl font-semibold">Delivery details</h1>
        <label className="block text-sm">Full name
          <input className={input} value={form.name} onChange={set("name")} autoComplete="name" />
        </label>
        <label className="block text-sm">Phone
          <input className={input} value={form.phone} onChange={set("phone")} autoComplete="tel" inputMode="tel" placeholder="0771234567" />
        </label>
        <label className="block text-sm">Email {payment === "cod" && <span className="text-muted">(optional)</span>}
          <input className={input} value={form.email} onChange={set("email")} autoComplete="email" inputMode="email" type="email" />
        </label>
        <label className="block text-sm">Address
          <input className={input} value={form.address} onChange={set("address")} autoComplete="street-address" />
        </label>
        <label className="block text-sm">City
          <input className={input} value={form.city} onChange={set("city")} autoComplete="address-level2" />
        </label>
        <label className="block text-sm">Note (optional)
          <textarea className={input} rows={2} value={form.note} onChange={set("note")} />
        </label>
        <fieldset className="space-y-2">
          <legend className="text-sm font-medium">Payment</legend>
          {([
            ["card", "Pay now by card", "Visa, Mastercard, Amex, eZ Cash, mCash and more, through PayHere."],
            ["cod", "Cash on delivery", "Pay the courier when your order arrives."],
          ] as const).map(([value, title, hint]) => (
            <label
              key={value}
              className={`flex cursor-pointer gap-3 rounded-lg border p-3 text-sm ${payment === value ? "border-brand bg-surface" : "border-line"}`}
            >
              <input type="radio" name="payment" value={value} checked={payment === value} onChange={() => setPayment(value)} className="mt-1" />
              <span>
                <span className="block font-medium">{title}</span>
                <span className="block text-xs text-muted">{hint}</span>
              </span>
            </label>
          ))}
        </fieldset>
        <input
          type="text"
          name="website"
          value={website}
          onChange={(e) => setWebsite(e.target.value)}
          tabIndex={-1}
          autoComplete="off"
          aria-hidden="true"
          className="absolute -left-[9999px] h-px w-px opacity-0"
        />
        {error && <p className="text-sm text-red-700" role="alert">{error}</p>}
        <button disabled={busy} className="w-full rounded-lg bg-brand px-4 py-3 text-sm font-medium text-white hover:bg-brand-dark disabled:opacity-60">
          {busy ? "Please wait..." : payment === "card" ? "Continue to secure payment" : "Place order"}
        </button>
        <p className="text-xs text-muted">
          {payment === "card"
            ? "You will pay on PayHere's secure page. We never see your card details."
            : "We call or message you to confirm before dispatch."}
        </p>
      </form>

      <aside className="h-fit rounded-xl bg-surface p-4 text-sm">
        <div className="font-medium">Order summary</div>
        <ul className="mt-3 space-y-2">
          {lines.map((l) => (
            <li key={l.key} className="flex justify-between gap-3">
              <span className="line-clamp-2">{l.name} x{l.qty}</span>
              <span className="shrink-0">{formatLKR(l.price * l.qty)}</span>
            </li>
          ))}
        </ul>
        <div className="mt-3 flex justify-between border-t border-line pt-3"><span>Delivery</span><span>{delivery === 0 ? "Free" : formatLKR(delivery)}</span></div>
        <div className="mt-2 flex justify-between text-base font-semibold"><span>Total</span><span>{formatLKR(subtotal + delivery)}</span></div>
      </aside>
    </div>
  );
}
