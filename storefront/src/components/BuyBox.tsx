"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { useCart } from "@/lib/cart";
import { whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";
import type { Product } from "@/lib/types";
import StockBadge from "./StockBadge";

export default function BuyBox({ product }: { product: Product }) {
  const { add } = useCart();
  const [selected, setSelected] = useState<Record<string, string>>({});
  const [qty, setQty] = useState(1);
  const [added, setAdded] = useState(false);

  const hasOptions = product.options.length > 0;
  const allChosen = product.options.every((o) => selected[o.name]);

  const variant = useMemo(() => {
    if (!hasOptions || !allChosen) return null;
    return (
      product.variants.find((v) =>
        product.options.every((o) => v.attributes[o.name] === selected[o.name]),
      ) ?? null
    );
  }, [hasOptions, allChosen, product, selected]);

  const price = variant ? variant.price : hasOptions ? product.fromPrice : product.price;
  const stock = hasOptions ? (variant ? variant.stock : product.stock) : product.stock;
  const soldOut = hasOptions ? !product.variants.some((v) => v.stock > 0) : product.stock <= 0;
  const canBuy = !soldOut && stock > 0 && (!hasOptions || variant !== null);

  function optionHasStock(name: string, value: string) {
    return product.variants.some(
      (v) =>
        v.stock > 0 &&
        v.attributes[name] === value &&
        Object.entries(selected).every(([k, val]) => k === name || v.attributes[k] === val),
    );
  }

  const attributes = variant ? variant.attributes : {};
  const summary = Object.entries(attributes)
    .map(([k, v]) => `${k}: ${v}`)
    .join(", ");

  function addToCart() {
    if (!canBuy) return;
    add(
      {
        key: `${product.id}|${variant?.key ?? ""}`,
        productId: product.id,
        name: product.name,
        image: product.images[0] ?? "",
        price,
        max: stock,
        attributes,
      },
      qty,
    );
    setAdded(true);
    setTimeout(() => setAdded(false), 2000);
  }

  const chatMessage = soldOut
    ? `Hi, please let me know when "${product.name}" is back in stock.`
    : `Hi, I'd like to order: ${product.name}${summary ? ` (${summary})` : ""} x${qty} - ${formatLKR(price * qty)}`;

  return (
    <div>
      <div className="flex items-baseline gap-2">
        <span className="text-2xl font-semibold">{formatLKR(price)}</span>
        {hasOptions && !variant && <span className="text-sm text-muted">starting price</span>}
      </div>
      <div className="mt-2 flex items-center gap-2 text-sm">
        <StockBadge stock={soldOut ? 0 : stock} />
        {soldOut && <span className="text-muted">Message us and we&apos;ll tell you when it&apos;s back.</span>}
      </div>

      {product.options.map((option) => (
        <div key={option.name} className="mt-5">
          <div className="mb-2 text-sm text-muted">{option.name}</div>
          <div className="flex flex-wrap gap-2">
            {option.values.map((value) => {
              const active = selected[option.name] === value;
              const available = optionHasStock(option.name, value);
              return (
                <button
                  key={value}
                  onClick={() => {
                    setSelected((s) => ({ ...s, [option.name]: value }));
                    setQty(1);
                  }}
                  className={`rounded-lg border px-4 py-2 text-sm ${
                    active ? "border-brand bg-brand-soft text-brand-dark" : "border-line"
                  } ${available ? "" : "text-muted line-through"}`}
                >
                  {value}
                </button>
              );
            })}
          </div>
        </div>
      ))}
      {hasOptions && !allChosen && !soldOut && (
        <p className="mt-3 text-sm text-muted">Choose an option to continue.</p>
      )}

      {!soldOut && (
        <div className="mt-5 flex items-center gap-3">
          <div className="flex items-center rounded-lg border border-line">
            <button
              aria-label="Decrease quantity"
              className="px-3 py-2"
              onClick={() => setQty((q) => Math.max(1, q - 1))}
            >
              −
            </button>
            <span className="w-8 text-center text-sm">{qty}</span>
            <button
              aria-label="Increase quantity"
              className="px-3 py-2"
              onClick={() => setQty((q) => Math.min(Math.max(stock, 1), q + 1))}
            >
              +
            </button>
          </div>
          <button
            onClick={addToCart}
            disabled={!canBuy}
            className="flex-1 rounded-lg bg-brand px-4 py-3 text-sm font-medium text-white transition hover:bg-brand-dark disabled:opacity-50"
          >
            {added ? "Added to cart" : "Add to cart"}
          </button>
        </div>
      )}

      <a
        href={whatsappLink(chatMessage)}
        target="_blank"
        rel="noopener noreferrer"
        className="mt-3 block rounded-lg bg-wa px-4 py-3 text-center text-sm font-medium text-white"
      >
        {soldOut ? "Notify me on WhatsApp" : "Order on WhatsApp"}
      </a>
      {added && (
        <Link href="/cart" className="mt-3 block text-center text-sm text-brand underline">
          View cart
        </Link>
      )}
    </div>
  );
}
