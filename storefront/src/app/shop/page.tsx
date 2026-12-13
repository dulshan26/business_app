import type { Metadata } from "next";
import { Suspense } from "react";
import ShopClient from "@/components/ShopClient";
import { getProducts } from "@/lib/catalog";

export const metadata: Metadata = { title: "Shop" };

export default async function ShopPage() {
  const products = await getProducts();
  return (
    <div className="mx-auto max-w-6xl px-4 py-8">
      <h1 className="text-2xl font-semibold">Shop</h1>
      <Suspense fallback={<div className="mt-6 h-64 animate-pulse rounded-xl bg-surface" />}>
        <ShopClient products={products} />
      </Suspense>
    </div>
  );
}
