import type { Metadata } from "next";
import WhatsAppIcon from "@/components/WhatsAppIcon";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";

export const metadata: Metadata = { title: "Contact, warranty and returns" };

export default function ContactPage() {
  const heading = "text-2xl font-bold tracking-tight";
  const body = "mt-3 max-w-[60ch] leading-relaxed text-muted";
  return (
    <div className="shell grid gap-12 py-12 lg:grid-cols-[1fr_1.3fr] lg:gap-20">
      <div>
        <h1 className="text-4xl font-extrabold tracking-tight">Talk to us</h1>
        <p className="mt-4 text-lg text-muted">WhatsApp is the easiest way to send photos of your wall box.</p>
        <a
          href={whatsappLink("Hi, I have a question.")}
          target="_blank"
          rel="noopener noreferrer"
          className="btn btn-wa mt-6"
        >
          <WhatsAppIcon /> Chat on WhatsApp
        </a>
        <address className="mt-8 space-y-3 not-italic">
          <p><a className="link" href={`tel:${SITE.phoneTel}`}>{SITE.phoneDisplay}</a></p>
          <p><a className="link break-all" href={`mailto:${SITE.email}`}>{SITE.email}</a></p>
          <p className="text-muted">{SITE.address}</p>
        </address>
      </div>
      <div className="space-y-10">
        <section id="delivery">
          <h2 className={heading}>Delivery</h2>
          <p className={body}>
            We deliver island-wide for {formatLKR(SITE.deliveryFee)} per order, and free over{" "}
            {formatLKR(SITE.freeDeliveryOver)}. Cash on delivery is available.
          </p>
        </section>
        <section id="warranty">
          <h2 className={heading}>Warranty and returns</h2>
          <p className={body}>
            Return unused items within 30 days. Warranty covers manufacturing faults; contact us with your order details and we&apos;ll arrange a replacement.
          </p>
        </section>
      </div>
    </div>
  );
}
