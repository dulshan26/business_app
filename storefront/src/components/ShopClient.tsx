"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import type { Product } from "@/lib/types";
import ProductCard from "./ProductCard";

export default function ShopClient({ products: all }: { products: Product[] }) {
  const params = useSearchParams();
  const q = params.get("q") ?? "";
  const category = params.get("category") ?? "";
  const categories = [...new Set(all.map((p) => p.category))];
  const term = q.trim().toLowerCase();
  const products = all.filter(
    (p) =>
      (!category || p.category === category) &&
      (!term || `${p.name} ${p.category}`.toLowerCase().includes(term)),
  );

  return (
    <>
      <div className="mt-4 flex flex-wrap gap-2">
        <Link
          href="/shop"
          className={`rounded-full border px-4 py-1.5 text-sm ${!category ? "border-brand bg-brand-soft text-brand-dark" : "border-line"}`}
        >
          All
        </Link>
        {categories.map((c) => (
          <Link
            key={c}
            href={`/shop?category=${encodeURIComponent(c)}`}
            className={`rounded-full border px-4 py-1.5 text-sm ${category === c ? "border-brand bg-brand-soft text-brand-dark" : "border-line"}`}
          >
            {c}
          </Link>
        ))}
      </div>
      {term && (
        <p className="mt-4 text-sm text-muted">
          {products.length} result{products.length === 1 ? "" : "s"} for &ldquo;{q}&rdquo;
        </p>
      )}
      {products.length === 0 ? (
        <p className="mt-10 text-center text-muted">No products found. Try another search.</p>
      ) : (
        <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-4">
          {products.map((p) => (
            <ProductCard key={p.id} product={p} />
          ))}
        </div>
      )}
    </>
  );
}
