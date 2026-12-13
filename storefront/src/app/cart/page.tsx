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
      <div className="mx-auto max-w-3xl px-4 py-16 text-center">
        <h1 className="text-xl font-semibold">Your cart is empty</h1>
        <p className="mt-2 text-muted">Add a product and it will show up here.</p>
        <Link href="/shop" className="mt-5 inline-block rounded-lg bg-brand px-5 py-3 text-sm font-medium text-white">
          Browse products
        </Link>
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      <h1 className="text-2xl font-semibold">Your cart</h1>
      <ul className="mt-4 divide-y divide-line rounded-xl border border-line">
        {lines.map((line) => {
          const attrs = Object.entries(line.attributes)
            .map(([k, v]) => `${k}: ${v}`)
            .join(", ");
          return (
            <li key={line.key} className="flex gap-3 p-3">
              <div className="relative h-20 w-20 shrink-0 overflow-hidden rounded-lg bg-surface">
                {line.image && (
                  <Image src={line.image} alt="" fill sizes="80px" className="object-contain p-1" />
                )}
              </div>
              <div className="min-w-0 flex-1">
                <Link href={`/product/${line.productId}`} className="line-clamp-2 text-sm hover:text-brand">
                  {line.name}
                </Link>
                {attrs && <div className="mt-0.5 text-xs text-muted">{attrs}</div>}
                <div className="mt-2 flex items-center justify-between">
                  <div className="flex items-center rounded-lg border border-line text-sm">
                    <button aria-label="Decrease" className="px-3 py-1" onClick={() => setQty(line.key, line.qty - 1)}>−</button>
                    <span className="w-6 text-center">{line.qty}</span>
                    <button aria-label="Increase" className="px-3 py-1" onClick={() => setQty(line.key, line.qty + 1)}>+</button>
                  </div>
                  <div className="text-sm font-medium">{formatLKR(line.price * line.qty)}</div>
                </div>
              </div>
              <button onClick={() => remove(line.key)} className="self-start text-xs text-muted hover:text-brand">
                Remove
              </button>
            </li>
          );
        })}
      </ul>

      <div className="mt-6 rounded-xl bg-surface p-4 text-sm">
        <div className="flex justify-between"><span>Subtotal</span><span>{formatLKR(subtotal)}</span></div>
        <div className="mt-1 flex justify-between">
          <span>Delivery</span>
          <span>{delivery === 0 ? "Free" : formatLKR(delivery)}</span>
        </div>
        <div className="mt-3 flex justify-between border-t border-line pt-3 text-base font-semibold">
          <span>Total</span><span>{formatLKR(subtotal + delivery)}</span>
        </div>
      </div>
      <Link href="/checkout" className="mt-4 block rounded-lg bg-brand px-4 py-3 text-center text-sm font-medium text-white hover:bg-brand-dark">
        Checkout
      </Link>
    </div>
  );
}
