"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useCart } from "@/lib/cart";
import WhatsAppIcon from "@/components/WhatsAppIcon";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";
import { goToPayHere, placeOrder, type PaymentChoice } from "@/lib/orders";

const CHOICES = (
  [
    ["card", "Pay now by card", "Visa, Mastercard, Amex, eZ Cash, mCash and more, through PayHere."],
    ["cod", "Cash on delivery", "Pay the courier when your order arrives."],
  ] as const
).filter(([value]) => value !== "card" || SITE.cardPayments);

export default function CheckoutPage() {
  const { lines, ready, subtotal, clear } = useCart();
  const router = useRouter();
  const [form, setForm] = useState({ name: "", phone: "", email: "", address: "", city: "", note: "" });
  const [payment, setPayment] = useState<PaymentChoice>(CHOICES[0][0]);
  const [website, setWebsite] = useState(""); // hidden; only bots fill it
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [sentTo, setSentTo] = useState(""); // WhatsApp link of the order just opened
  const viaWhatsApp = payment === "cod" && !SITE.cashOnDeliveryOnline;
  const delivery = subtotal >= SITE.freeDeliveryOver ? 0 : SITE.deliveryFee;

  const set = (key: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) =>
    setForm((f) => ({ ...f, [key]: e.target.value }));

  function orderMessage(phone: string) {
    const items = lines.map((l) => {
      const option = Object.entries(l.attributes).map(([k, v]) => `${k}: ${v}`).join(", ");
      return `- ${l.name}${option ? ` (${option})` : ""} x${l.qty} = ${formatLKR(l.price * l.qty)}`;
    });
    return [
      "Hi, I'd like to order with cash on delivery:",
      ...items,
      `Delivery: ${delivery === 0 ? "Free" : formatLKR(delivery)}`,
      `Total: ${formatLKR(subtotal + delivery)}`,
      "",
      `Name: ${form.name.trim()}`,
      `Phone: ${phone}`,
      `Address: ${form.address.trim()}, ${form.city.trim()}`,
      ...(form.note.trim() ? [`Note: ${form.note.trim()}`] : []),
    ].join("\n");
  }

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (busy) return;
    const phone = form.phone.replace(/[\s-]+/g, "");
    if (!form.name.trim() || !form.address.trim() || !form.city.trim()) {
      setError("Enter your name, address and city.");
      return;
    }
    if (!/^(?:\+?94|0)?[1-9]\d{8}$/.test(phone)) {
      setError("Enter a valid phone number, like 0771234567.");
      return;
    }
    if (payment === "card" && !/^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(form.email.trim())) {
      setError("Enter your email address for the card receipt.");
      return;
    }
    setError("");
    if (viaWhatsApp) {
      const link = whatsappLink(orderMessage(phone));
      window.open(link, "_blank", "noopener,noreferrer");
      setSentTo(link);
      return;
    }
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
      <div className="shell py-24 text-center">
        <h1 className="text-3xl font-bold tracking-tight">Your cart is empty</h1>
        <Link href="/shop" className="btn btn-primary mt-6">Browse products</Link>
      </div>
    );
  }

  const input = "field";

  return (
    <div className="shell grid items-start gap-8 py-10 lg:grid-cols-[1fr_22rem] lg:gap-14">
      <form onSubmit={submit} className="space-y-5" noValidate>
        <h1 className="text-4xl font-extrabold tracking-tight">Delivery details</h1>
        <label className="block text-[15px] font-medium">Full name
          <input className={input} value={form.name} onChange={set("name")} autoComplete="name" />
        </label>
        <label className="block text-[15px] font-medium">Phone
          <input className={input} value={form.phone} onChange={set("phone")} autoComplete="tel" inputMode="tel" placeholder="0771234567" />
        </label>
        {SITE.cardPayments && (
          <label className="block text-[15px] font-medium">Email {payment === "cod" && <span className="font-normal text-muted">(optional)</span>}
            <input className={input} value={form.email} onChange={set("email")} autoComplete="email" inputMode="email" type="email" />
          </label>
        )}
        <label className="block text-[15px] font-medium">Address
          <input className={input} value={form.address} onChange={set("address")} autoComplete="street-address" />
        </label>
        <label className="block text-[15px] font-medium">City
          <input className={input} value={form.city} onChange={set("city")} autoComplete="address-level2" />
        </label>
        <label className="block text-[15px] font-medium">Note (optional)
          <textarea className={input} rows={2} value={form.note} onChange={set("note")} />
        </label>
        <fieldset className="space-y-2">
          <legend className="mb-2 text-xl font-bold">Payment</legend>
          {CHOICES.map(([value, title, hint]) => (
            <label
              key={value}
              className={`flex gap-3 rounded-2xl border-2 p-4 ${payment === value ? "border-brand bg-brand-soft" : "cursor-pointer border-line"}`}
            >
              {CHOICES.length > 1 && (
                <input type="radio" name="payment" value={value} checked={payment === value} onChange={() => setPayment(value)} className="mt-1 size-4 accent-brand" />
              )}
              <span>
                <span className="block font-semibold">{title}</span>
                <span className="block text-sm text-muted">{hint}</span>
              </span>
            </label>
          ))}
        </fieldset>
        {viaWhatsApp && SITE.cardPayments && (
          <div role="status" className="rounded-2xl bg-[#fff3dc] p-4 text-[15px]">
            <p className="font-semibold">Cash on delivery is temporarily out of service here</p>
            <p className="mt-1">Please send us your order on WhatsApp instead.</p>
          </div>
        )}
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
        {error && <p className="font-medium text-red-700" role="alert">{error}</p>}
        <button disabled={busy} className={`btn w-full ${viaWhatsApp ? "btn-wa" : "btn-primary"}`}>
          {viaWhatsApp ? <><WhatsAppIcon /> Send order on WhatsApp</> : busy ? "Please wait..." : payment === "card" ? "Continue to secure payment" : "Place order"}
        </button>
        <p className="text-sm text-muted">
          {payment === "card"
            ? "You will pay on PayHere's secure page. We never see your card details."
            : viaWhatsApp
              ? "We write the message for you; you just press send. Your order is placed once we reply."
              : "We call or message you to confirm before dispatch."}
        </p>
        {viaWhatsApp && sentTo && (
          <p role="status" className="text-[15px]">
            WhatsApp didn&apos;t open? <a href={sentTo} target="_blank" rel="noopener noreferrer" className="link">Open your message</a>
          </p>
        )}
      </form>

      <aside className="order-first rounded-3xl bg-surface p-6 text-[15px] tabular-nums lg:sticky lg:top-24 lg:order-last">
        <h2 className="text-lg font-bold">Order summary</h2>
        <ul className="mt-3 space-y-2">
          {lines.map((l) => (
            <li key={l.key} className="flex justify-between gap-3">
              <span className="line-clamp-2">{l.name} x{l.qty}</span>
              <span className="shrink-0">{formatLKR(l.price * l.qty)}</span>
            </li>
          ))}
        </ul>
        <div className="mt-3 flex justify-between border-t border-line pt-3"><span>Delivery</span><span>{delivery === 0 ? "Free" : formatLKR(delivery)}</span></div>
        <div className="mt-2 flex justify-between text-xl font-semibold"><span>Total</span><span>{formatLKR(subtotal + delivery)}</span></div>
      </aside>
    </div>
  );
}
