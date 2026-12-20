"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useState } from "react";
import type { Product } from "@/lib/types";
import ProductCard from "./ProductCard";

const SORTS = {
  new: { label: "Newest", compare: () => 0 },
  low: { label: "Price: low to high", compare: (a: Product, b: Product) => a.fromPrice - b.fromPrice },
  high: { label: "Price: high to low", compare: (a: Product, b: Product) => b.fromPrice - a.fromPrice },
};

export default function ShopClient({ products: all }: { products: Product[] }) {
  const params = useSearchParams();
  const [sort, setSort] = useState<keyof typeof SORTS>("new");
  const q = params.get("q") ?? "";
  const category = params.get("category") ?? "";
  const categories = [...new Set(all.map((p) => p.category))];
  const term = q.trim().toLowerCase();
  const products = all
    .filter(
      (p) =>
        (!category || p.category === category) &&
        (!term || `${p.name} ${p.category}`.toLowerCase().includes(term)),
    )
    // Sold-out items stay visible, but after everything you can buy.
    .sort((a, b) => Number(a.stock <= 0) - Number(b.stock <= 0) || SORTS[sort].compare(a, b));

  const chip = (active: boolean) =>
    `inline-flex min-h-11 items-center rounded-full px-5 text-[15px] font-medium transition-colors ${
      active ? "bg-ink text-white" : "bg-surface hover:bg-wall"
    }`;

  return (
    <>
      <div className="mt-6 flex flex-wrap items-center justify-between gap-4">
        <nav aria-label="Categories" className="flex flex-wrap gap-2">
          <Link href="/shop" aria-current={!category && !term ? "page" : undefined} className={chip(!category && !term)}>
            All
          </Link>
          {categories.map((c) => (
            <Link
              key={c}
              href={`/shop?category=${encodeURIComponent(c)}`}
              aria-current={category === c ? "page" : undefined}
              className={chip(category === c)}
            >
              {c}
            </Link>
          ))}
        </nav>
        <label className="flex items-center gap-2 text-[15px] text-muted">
          Sort
          <select
            value={sort}
            onChange={(e) => setSort(e.target.value as keyof typeof SORTS)}
            className="min-h-11 rounded-full border border-line bg-white px-4 font-medium text-ink"
          >
            {Object.entries(SORTS).map(([key, s]) => (
              <option key={key} value={key}>{s.label}</option>
            ))}
          </select>
        </label>
      </div>
      <p className="mt-6 text-[15px] text-muted" aria-live="polite">
        {products.length} product{products.length === 1 ? "" : "s"}
        {term && <> for &ldquo;{q}&rdquo;</>}
      </p>
      {products.length === 0 ? (
        <p className="py-16 text-center text-lg text-muted">
          Nothing matches that. Try a shorter word, or <Link href="/shop" className="link">see everything</Link>.
        </p>
      ) : (
        <div className="mt-5 grid grid-cols-2 gap-x-4 gap-y-9 md:grid-cols-3 md:gap-x-6 lg:grid-cols-4">
          {products.map((p) => (
            <ProductCard key={p.id} product={p} />
          ))}
        </div>
      )}
    </>
  );
}
