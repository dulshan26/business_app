"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { useCart } from "@/lib/cart";
import { whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";
import type { Product } from "@/lib/types";
import StockBadge from "./StockBadge";
import WhatsAppIcon from "./WhatsAppIcon";

export default function BuyBox({ product }: { product: Product }) {
  const { add } = useCart();
  const [selectedKey, setSelectedKey] = useState<string | null>(null);
  const [qty, setQty] = useState(1);
  const [added, setAdded] = useState(false);

  const hasChoices = product.groups.length > 0;
  const choice = useMemo(
    () =>
      product.groups.flatMap((g) => g.choices).find((c) => c.key === selectedKey && c.stock > 0) ??
      null,
    [product, selectedKey],
  );

  const price = choice ? choice.price : hasChoices ? product.fromPrice : product.price;
  const stock = choice ? choice.stock : product.stock;
  const soldOut = hasChoices
    ? !product.groups.some((g) => g.choices.some((c) => c.stock > 0))
    : product.stock <= 0;
  const noPrice = price <= 0;
  const canBuy = !soldOut && !noPrice && (!hasChoices || choice !== null) && stock > 0;
  const showFrom = hasChoices && !choice;

  function pick(key: string) {
    setSelectedKey(key);
    setQty(1);
  }

  function addToCart() {
    if (!canBuy) return;
    add(
      {
        key: `${product.id}::${choice?.key ?? "default"}`,
        productId: product.id,
        name: product.name,
        image: product.images[0] ?? "",
        price,
        max: stock,
        attributes: choice?.attributes ?? {},
      },
      qty,
    );
    setAdded(true);
    setTimeout(() => setAdded(false), 2000);
  }

  const summary = choice
    ? Object.entries(choice.attributes)
        .map(([k, v]) => `${k}: ${v}`)
        .join(", ")
    : "";
  const chatMessage = soldOut
    ? `Hi, please let me know when "${product.name}" is back in stock.`
    : noPrice
      ? `Hi, what is the price of "${product.name}"?`
    : hasChoices && !choice
      ? `Hi, I'm interested in "${product.name}". Which option would you recommend?`
      : `Hi, I'd like to order: ${product.name}${summary ? ` (${summary})` : ""} x${qty} - ${formatLKR(price * qty)}`;

  return (
    <div>
      <div className="flex items-baseline gap-2">
        {showFrom && <span className="text-sm text-muted">From</span>}
        <span className="text-3xl font-semibold tabular-nums">{noPrice ? "Ask for price" : formatLKR(price)}</span>
      </div>
      <div className="mt-2 flex flex-wrap items-center gap-x-3 gap-y-1 text-sm">
        <StockBadge stock={soldOut ? 0 : stock} />
        {soldOut && <span className="text-muted">Message us and we&apos;ll tell you when it&apos;s back.</span>}
      </div>

      {hasChoices && (
        <div className="mt-5">
          <div className="font-semibold">
            {product.groups[0].title === null ? "Choose one variant" : "Choose one option"}
          </div>
          {product.groups.map((group, gi) => (
            <div key={group.title ?? gi} className="mt-3">
              {group.title && <div className="mb-2 text-[15px] text-muted">{group.title}</div>}
              <div className="flex flex-wrap gap-2">
                {group.choices.map((c) => {
                  const active = selectedKey === c.key;
                  const available = c.stock > 0;
                  return (
                    <button
                      key={c.key}
                      type="button"
                      disabled={!available}
                      aria-pressed={active}
                      onClick={() => pick(c.key)}
                      className={`min-h-12 rounded-xl border-2 px-4 py-1.5 text-left text-[15px] font-medium transition-colors ${
                        active ? "border-brand bg-brand-soft" : "border-line"
                      } ${available ? "hover:border-brand" : "cursor-not-allowed text-muted line-through opacity-60"}`}
                    >
                      {c.label}
                      <span className="block text-sm font-normal tabular-nums text-muted">{formatLKR(c.price)}</span>
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
          {!choice && !soldOut && (
            <p className="mt-3 text-sm text-muted">Select one option to see its price.</p>
          )}
        </div>
      )}

      {!soldOut && !noPrice && (
        <div className="mt-6 flex items-center gap-3">
          <div className="stepper flex items-center rounded-full border border-line">
            <button
              type="button"
              aria-label="Decrease quantity"
              onClick={() => setQty((q) => Math.max(1, q - 1))}
            >
              −
            </button>
            <span className="w-7 text-center font-semibold tabular-nums">{qty}</span>
            <button
              type="button"
              aria-label="Increase quantity"
              onClick={() => setQty((q) => Math.min(Math.max(stock, 1), q + 1))}
            >
              +
            </button>
          </div>
          <button
            type="button"
            onClick={addToCart}
            disabled={!canBuy}
            className="btn btn-primary flex-1"
          >
            {added ? "Added to cart" : hasChoices && !choice ? "Select an option" : "Add to cart"}
          </button>
        </div>
      )}

      <a
        href={whatsappLink(chatMessage)}
        target="_blank"
        rel="noopener noreferrer"
        className="btn btn-quiet mt-3 w-full"
      >
        <WhatsAppIcon className="size-5 text-wa" />
        {noPrice ? "Ask on WhatsApp" : soldOut ? "Notify me on WhatsApp" : "Order on WhatsApp"}
      </a>
      {added && (
        <Link href="/cart" className="link mt-4 block text-center">
          View cart
        </Link>
      )}
    </div>
  );
}
