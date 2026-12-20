import Image from "next/image";
import Link from "next/link";
import ProductCard from "@/components/ProductCard";
import SwitchPanel, { type Gang } from "@/components/SwitchPanel";
import WhatsAppIcon from "@/components/WhatsAppIcon";
import { getHeroBanner, getProducts, isInStock } from "@/lib/catalog";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR } from "@/lib/format";

// Each ring on the hero switch is a search, so "See all" opens the same list.
const RANGES = [
  { label: "Switches", term: "switch" },
  { label: "Cameras", term: "camera" },
  { label: "Sensors", term: "sensor" },
  { label: "Alarms", term: "alarm" },
];

const PROMISES = [
  { title: "Pay when it arrives", text: "Cash on delivery, anywhere in Sri Lanka." },
  { title: `${formatLKR(SITE.deliveryFee)} delivery`, text: "One flat fee per order, island-wide." },
  { title: "30-day returns", text: "Send back anything you haven't used." },
  { title: "Warranty from us", text: "If it's faulty, we arrange the replacement." },
];

export default async function HomePage() {
  const [products, banner] = await Promise.all([getProducts(), getHeroBanner()]);
  const available = products.filter((p) => isInStock(p) && p.fromPrice > 0);
  // Take turns between categories so one range doesn't fill the whole shelf.
  const turn = new Map<string, number>();
  const featured = (available.length ? available : products)
    .map((product) => {
      const order = turn.get(product.category) ?? 0;
      turn.set(product.category, order + 1);
      return { product, order };
    })
    .sort((a, b) => a.order - b.order)
    .slice(0, 8)
    .map((f) => f.product);

  const gangs: Gang[] = RANGES.map(({ label, term }) => {
    const matches = (p: (typeof products)[number]) => `${p.name} ${p.category}`.toLowerCase().includes(term);
    return {
      label,
      term,
      count: products.filter(matches).length,
      products: available
        .filter(matches)
        .slice(0, 3)
        .map((p) => ({ id: p.id, name: p.name, image: p.images[0] ?? "", price: p.fromPrice, from: p.hasDifferentPrices })),
    };
  }).filter((g) => g.products.length > 0);

  const promos = [
    { image: banner?.image, href: "/shop" },
    { image: banner?.product1.image, href: banner?.product1.id ? `/product/${banner.product1.id}` : "/shop" },
    { image: banner?.product2.image, href: banner?.product2.id ? `/product/${banner.product2.id}` : "/shop" },
  ].filter((p): p is { image: string; href: string } => Boolean(p.image));

  return (
    <>
      <section className="wall">
        <div className="shell grid items-center gap-10 py-10 lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)] lg:gap-14 lg:py-20">
          <div>
            <h1 className="text-[2.6rem] font-extrabold leading-[1.05] tracking-tight sm:text-6xl">
              Run your home from one touch
            </h1>
            <p className="mt-5 max-w-md text-lg leading-relaxed">
              Wi-Fi switches, cameras and sensors you control by hand, by phone or by voice. Tap a ring to see what fits.
            </p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Link href="/shop" className="btn btn-primary">Shop all products</Link>
              <a
                href={whatsappLink("Hi, I need help choosing a smart switch.")}
                target="_blank"
                rel="noopener noreferrer"
                className="btn btn-quiet"
              >
                <WhatsAppIcon /> Ask us first
              </a>
            </div>
          </div>
          <SwitchPanel gangs={gangs} />
        </div>
      </section>

      <section aria-label="Why buy from us" className="border-b border-line">
        <dl className="shell grid grid-cols-2 gap-x-6 gap-y-7 py-9 lg:grid-cols-4">
          {PROMISES.map((p) => (
            <div key={p.title}>
              <dt className="font-semibold">{p.title}</dt>
              <dd className="mt-1 text-[15px] text-muted">{p.text}</dd>
            </div>
          ))}
        </dl>
      </section>

      <section className="shell pt-16">
        <div className="flex items-baseline justify-between gap-4">
          <h2 className="text-3xl font-bold tracking-tight">In stock now</h2>
          <Link href="/shop" className="link shrink-0">View all</Link>
        </div>
        {featured.length === 0 ? (
          <p className="mt-6 text-muted">Products are on their way. Message us on WhatsApp for stock.</p>
        ) : (
          <div className="mt-7 grid grid-cols-2 gap-x-4 gap-y-9 md:grid-cols-4 md:gap-x-6">
            {featured.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        )}
      </section>

      {promos.length > 0 && (
        <section className="shell pt-20">
          {banner?.title && (
            <h2 className="text-3xl font-bold tracking-tight first-letter:uppercase">{banner.title}</h2>
          )}
          {banner?.subtitle && <p className="mt-2 text-lg text-muted">{banner.subtitle}</p>}
          {/* Banner art carries its own text, so it is shown whole, never cropped. */}
          <div className="-mx-4 mt-7 flex snap-x gap-4 overflow-x-auto px-4 pb-3 [scrollbar-width:thin] sm:mx-0 sm:px-0">
            {promos.map((p) => (
              <Link key={p.image} href={p.href} className="shrink-0 snap-center overflow-hidden rounded-2xl">
                <Image
                  src={p.image}
                  alt={banner?.title ? `Promotion: ${banner.title}` : "Promotion"}
                  width={900}
                  height={560}
                  sizes="(min-width: 640px) 560px, 85vw"
                  className="h-52 w-auto max-w-none sm:h-72"
                />
              </Link>
            ))}
          </div>
        </section>
      )}

      <section className="shell pt-20">
        <div className="grid items-center gap-8 rounded-3xl bg-ink p-7 text-white sm:p-12 md:grid-cols-[1fr_auto]">
          <div>
            <h2 className="text-3xl font-bold tracking-tight">Will it fit your wall box?</h2>
            <p className="mt-3 max-w-lg text-lg text-white/80">
              Send us a photo of it. We&apos;ll tell you which switch fits before you pay for anything.
            </p>
          </div>
          <a
            href={whatsappLink("Hi, here is a photo of my wall box. Which switch fits?")}
            target="_blank"
            rel="noopener noreferrer"
            className="btn bg-white text-ink hover:bg-wall"
          >
            <WhatsAppIcon /> Send a photo
          </a>
        </div>
      </section>
    </>
  );
}
