import type { Metadata } from "next";
import { SITE, whatsappLink } from "@/lib/config";

export const metadata: Metadata = { title: "Contact, warranty and returns" };

export default function ContactPage() {
  return (
    <div className="mx-auto max-w-3xl px-4 py-10">
      <h1 className="text-2xl font-semibold">Contact us</h1>
      <div className="mt-4 space-y-1 text-sm">
        <p>{SITE.address}</p>
        <p><a className="text-brand" href={`tel:${SITE.phoneTel}`}>{SITE.phoneDisplay}</a></p>
        <p><a className="text-brand" href={`mailto:${SITE.email}`}>{SITE.email}</a></p>
      </div>
      <a
        href={whatsappLink("Hi, I have a question.")}
        target="_blank"
        rel="noopener noreferrer"
        className="mt-5 inline-block rounded-lg bg-wa px-5 py-3 text-sm font-medium text-white"
      >
        Chat on WhatsApp
      </a>

      <h2 className="mt-10 text-lg font-semibold">Delivery</h2>
      <p className="mt-2 text-sm text-muted">
        Island-wide delivery. Rs. {SITE.deliveryFee} per order, free over Rs.{" "}
        {SITE.freeDeliveryOver.toLocaleString("en-LK")}. Cash on delivery available.
      </p>
      <h2 className="mt-6 text-lg font-semibold">Warranty and returns</h2>
      <p className="mt-2 text-sm text-muted">
        Return unused items within 30 days. Warranty covers manufacturing faults; contact us with your order details and we&apos;ll arrange a replacement.
      </p>
    </div>
  );
}
