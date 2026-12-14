import type { Metadata } from "next";
import { Suspense } from "react";
import { OrderResult } from "./OrderResult";

export const metadata: Metadata = {
  title: "Your order",
  robots: { index: false, follow: false },
};

export default function OrderResultPage() {
  return (
    <div className="mx-auto max-w-xl px-4 py-12">
      <Suspense fallback={<p className="text-center text-muted">Loading your order...</p>}>
        <OrderResult />
      </Suspense>
    </div>
  );
}
