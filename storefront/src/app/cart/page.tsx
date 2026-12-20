"use client";

import Image from "next/image";
import Link from "next/link";
import { useCart } from "@/lib/cart";
import { SITE } from "@/lib/config";
import { formatLKR } from "@/lib/format";

export default function CartPage() {
  const { lines, ready, subtotal, setQty, remove } = useCart();
  const delivery = subtotal >= SITE.freeDeliveryOver || lines.length === 0 ? 0 : SITE.deliveryFee;

  if (!ready) return <div className="mx-auto h-64 max-w-3xl animate-pulse px-4 py-8" />;

  if (lines.length === 0) {
    return (
      <div className="shell py-24 text-center">
        <h1 className="text-3xl font-bold tracking-tight">Your cart is empty</h1>
        <p className="mt-2 text-muted">Add a product and it will show up here.</p>
        <Link href="/shop" className="btn btn-primary mt-6">
          Browse products
        </Link>
      </div>
    );
  }

  return (
    <div className="shell py-10">
      <h1 className="text-4xl font-extrabold tracking-tight">Your cart</h1>
      <div className="mt-6 grid items-start gap-8 lg:grid-cols-[1fr_22rem] lg:gap-14">
      <ul className="divide-y divide-line border-y border-line">
        {lines.map((line) => {
          const attrs = Object.entries(line.attributes)
            .map(([k, v]) => `${k}: ${v}`)
            .join(", ");
          return (
            <li key={line.key} className="flex gap-4 py-5">
              <div className="relative size-24 shrink-0 overflow-hidden rounded-xl bg-surface">
                {line.image && (
                  <Image src={line.image} alt="" fill sizes="96px" className="photo object-contain" />
                )}
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-start justify-between gap-4">
                  <Link href={`/product/${line.productId}`} className="line-clamp-2 font-semibold leading-snug hover:text-brand">
                    {line.name}
                  </Link>
                  <button onClick={() => remove(line.key)} className="-my-2 py-2 text-sm text-muted underline underline-offset-4 hover:text-ink">
                    Remove
                  </button>
                </div>
                {attrs && <div className="mt-1 text-sm text-muted">{attrs}</div>}
                <div className="mt-2 flex items-center justify-between">
                  <div className="stepper flex items-center rounded-full border border-line">
                    <button aria-label="Decrease" onClick={() => setQty(line.key, line.qty - 1)}>−</button>
                    <span className="w-6 text-center font-semibold tabular-nums">{line.qty}</span>
                    <button aria-label="Increase" onClick={() => setQty(line.key, line.qty + 1)}>+</button>
                  </div>
                  <div className="font-semibold tabular-nums">{formatLKR(line.price * line.qty)}</div>
                </div>
              </div>
            </li>
          );
        })}
      </ul>

      <div className="rounded-3xl bg-surface p-6 tabular-nums lg:sticky lg:top-24">
        <div className="flex justify-between"><span>Subtotal</span><span>{formatLKR(subtotal)}</span></div>
        <div className="mt-1 flex justify-between">
          <span>Delivery</span>
          <span>{delivery === 0 ? "Free" : formatLKR(delivery)}</span>
        </div>
        <div className="mt-4 flex justify-between border-t border-line pt-4 text-xl font-semibold">
          <span>Total</span><span>{formatLKR(subtotal + delivery)}</span>
        </div>
        <Link href="/checkout" className="btn btn-primary mt-5 w-full">Checkout</Link>
        <p className="mt-3 text-center text-sm text-muted">{SITE.cardPayments ? "Pay by card or cash on delivery" : "Cash on delivery"}</p>
      </div>
      </div>
    </div>
  );
}
