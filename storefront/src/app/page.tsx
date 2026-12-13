import Image from "next/image";
import Link from "next/link";
import ProductCard from "@/components/ProductCard";
import { getHeroBanner, getProducts } from "@/lib/catalog";
import { SITE, whatsappLink } from "@/lib/config";

const TRUST = [
  { title: "Island-wide delivery", text: `Free over Rs. ${SITE.freeDeliveryOver.toLocaleString("en-LK")}` },
  { title: "Easy returns", text: "Return within 30 days" },
  { title: "Warranty included", text: "Backed by us, not a middleman" },
  { title: "Setup help", text: "Call or WhatsApp us anytime" },
];

export default async function HomePage() {
  const [products, banner] = await Promise.all([getProducts(), getHeroBanner()]);
  const categories = [...new Set(products.map((p) => p.category))];
  const featured = products.slice(0, 8);

  return (
    <>
      <section className="relative overflow-hidden bg-ink">
        {banner?.image && (
          <Image
            src={banner.image}
            alt=""
            fill
            priority
            sizes="100vw"
            className="object-cover object-right"
          />
        )}
        <div className="absolute inset-0 bg-gradient-to-r from-black/95 via-black/90 via-55% to-black/25" />
        <div className="relative mx-auto grid max-w-6xl items-center gap-4 px-4 py-6 md:grid-cols-[1.1fr_1fr] md:py-8">
          <div className="text-white">
            <p className="text-xs text-white/80">{SITE.tagline}</p>
            <h1 className="mt-1 text-2xl font-semibold leading-tight md:text-3xl">
              {banner?.title || "Tech gadgets and smart home essentials"}
            </h1>
            <p className="mt-1 text-sm text-white/85">
              {banner?.subtitle || "Control your lights and appliances from your phone."}
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              <Link href="/shop" className="rounded-lg bg-brand px-4 py-2.5 text-sm font-medium text-white hover:bg-brand-dark">
                Shop now
              </Link>
              <a
                href={whatsappLink("Hi, I need help choosing a smart switch.")}
                target="_blank"
                rel="noopener noreferrer"
                className="rounded-lg border border-white/70 px-4 py-2.5 text-sm font-medium text-white hover:bg-white/10"
              >
                Order on WhatsApp
              </a>
            </div>
          </div>
          {[banner?.product1, banner?.product2].some((p) => p?.image) && (
            <div className="grid grid-cols-2 gap-3">
              {[banner?.product1, banner?.product2].map(
                (p, i) =>
                  p?.image && (
                    <Link
                      key={i}
                      href={p.id ? `/product/${p.id}` : "/shop"}
                      className="relative aspect-[16/10] overflow-hidden rounded-xl bg-white shadow-lg ring-1 ring-white/30 transition hover:scale-[1.02]"
                    >
                      <Image src={p.image} alt="Featured product" fill sizes="(min-width: 768px) 280px, 45vw" className="object-cover" />
                    </Link>
                  ),
              )}
            </div>
          )}
        </div>
      </section>

      <section id="why" className="border-b border-line">
        <div className="mx-auto grid max-w-6xl grid-cols-2 gap-4 px-4 py-6 md:grid-cols-4">
          {TRUST.map((t) => (
            <div key={t.title}>
              <div className="text-sm font-medium">{t.title}</div>
              <div className="text-xs text-muted">{t.text}</div>
            </div>
          ))}
        </div>
      </section>

      {categories.length > 1 && (
        <section className="mx-auto max-w-6xl px-4 pt-10">
          <h2 className="text-lg font-semibold">Shop by category</h2>
          <div className="mt-3 flex flex-wrap gap-2">
            {categories.map((c) => (
              <Link
                key={c}
                href={`/shop?category=${encodeURIComponent(c)}`}
                className="rounded-full border border-line px-4 py-2 text-sm hover:border-brand hover:text-brand"
              >
                {c}
              </Link>
            ))}
          </div>
        </section>
      )}

      <section className="mx-auto max-w-6xl px-4 pt-10">
        <div className="flex items-baseline justify-between">
          <h2 className="text-lg font-semibold">New and popular</h2>
          <Link href="/shop" className="text-sm text-brand">View all</Link>
        </div>
        {featured.length === 0 ? (
          <p className="mt-6 text-muted">Products are on their way. Message us on WhatsApp for stock.</p>
        ) : (
          <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
            {featured.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        )}
      </section>

      <section className="mx-auto mt-12 max-w-6xl px-4">
        <div className="rounded-2xl bg-teal-50 p-6 text-teal-900">
          <div className="font-medium">Not sure which switch fits your wall box?</div>
          <p className="mt-1 text-sm">Send us a photo and we&apos;ll confirm the right one before you pay.</p>
          <a
            href={whatsappLink("Hi, here is a photo of my wall box. Which switch fits?")}
            target="_blank"
            rel="noopener noreferrer"
            className="mt-3 inline-block text-sm font-medium underline"
          >
            Chat on WhatsApp
          </a>
        </div>
      </section>
    </>
  );
}
