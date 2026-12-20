import type { Metadata } from "next";
import { Suspense } from "react";
import ShopClient from "@/components/ShopClient";
import { getProducts } from "@/lib/catalog";

export const metadata: Metadata = { title: "Shop" };

export default async function ShopPage() {
  const products = await getProducts();
  return (
    <div className="shell py-10">
      <h1 className="text-4xl font-extrabold tracking-tight">Shop</h1>
      <Suspense fallback={<div className="mt-6 h-64 animate-pulse rounded-xl bg-surface" />}>
        <ShopClient products={products} />
      </Suspense>
    </div>
  );
}
