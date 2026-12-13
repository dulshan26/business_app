"use client";

import Link from "next/link";
import { useState } from "react";
import { useCart } from "@/lib/cart";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";

export default function CheckoutPage() {
  const { lines, ready, subtotal, clear } = useCart();
  const [form, setForm] = useState({ name: "", phone: "", address: "", city: "", note: "" });
  const [error, setError] = useState("");
  const [sent, setSent] = useState(false);
  const delivery = subtotal >= SITE.freeDeliveryOver ? 0 : SITE.deliveryFee;

  const set = (key: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  function submit(e: React.FormEvent) {
    e.preventDefault();
    const phone = form.phone.replace(/\s+/g, "");
    if (!form.name.trim() || !form.address.trim() || !form.city.trim()) {
      setError("Enter your name, address and city.");
      return;
    }
    if (!/^(\+94|0)?\d{9,10}$/.test(phone)) {
      setError("Enter a valid phone number, like 0771234567.");
      return;
    }
    setError("");

    const items = lines
      .map((l) => {
        const attrs = Object.entries(l.attributes).map(([k, v]) => `${k}: ${v}`).join(", ");
        return `- ${l.name}${attrs ? ` (${attrs})` : ""} x${l.qty} - ${formatLKR(l.price * l.qty)}`;
      })
      .join("\n");
    const message = [
      "NEW ORDER",
      "",
      `Name: ${form.name.trim()}`,
      `Phone: ${phone}`,
      `Address: ${form.address.trim()}, ${form.city.trim()}`,
      form.note.trim() ? `Note: ${form.note.trim()}` : "",
      "",
      "Items:",
      items,
      "",
      `Subtotal: ${formatLKR(subtotal)}`,
      `Delivery: ${delivery === 0 ? "Free" : formatLKR(delivery)}`,
      `Total: ${formatLKR(subtotal + delivery)}`,
      "Payment: Cash on delivery",
    ]
      .filter((line, i, all) => line !== "" || all[i - 1] !== "")
      .join("\n");

    window.open(whatsappLink(message), "_blank", "noopener,noreferrer");
    clear();
    setSent(true);
  }

  if (!ready) return <div className="mx-auto h-64 max-w-3xl px-4 py-8" />;

  if (sent) {
    return (
      <div className="mx-auto max-w-xl px-4 py-16 text-center">
        <h1 className="text-xl font-semibold">Almost done</h1>
        <p className="mt-2 text-muted">
          WhatsApp opened with your order. Press send there and we&apos;ll confirm it shortly.
        </p>
        <Link href="/shop" className="mt-5 inline-block text-sm text-brand underline">Continue shopping</Link>
      </div>
    );
  }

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
        <label className="block text-sm">Address
          <input className={input} value={form.address} onChange={set("address")} autoComplete="street-address" />
        </label>
        <label className="block text-sm">City
          <input className={input} value={form.city} onChange={set("city")} autoComplete="address-level2" />
        </label>
        <label className="block text-sm">Note (optional)
          <textarea className={input} rows={2} value={form.note} onChange={set("note")} />
        </label>
        {error && <p className="text-sm text-red-700">{error}</p>}
        <button className="w-full rounded-lg bg-wa px-4 py-3 text-sm font-medium text-white">
          Send order on WhatsApp
        </button>
        <p className="text-xs text-muted">Payment is cash on delivery. We confirm your order on WhatsApp before dispatch.</p>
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
