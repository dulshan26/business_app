import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import BuyBox from "@/components/BuyBox";
import Gallery from "@/components/Gallery";
import ProductCard from "@/components/ProductCard";
import { getProduct, getProducts, isInStock } from "@/lib/catalog";
import { SITE, whatsappLink } from "@/lib/config";
import { formatLKR, splitName } from "@/lib/format";

type Params = Promise<{ id: string }>;

export async function generateStaticParams() {
  const products = await getProducts();
  return products.map((p) => ({ id: p.id }));
}

export async function generateMetadata({ params }: { params: Params }): Promise<Metadata> {
  const { id } = await params;
  const product = await getProduct(id);
  if (!product) return { title: "Product not found" };
  const description = product.description.replace(/\s+/g, " ").slice(0, 155);
  return {
    title: product.name,
    description,
    openGraph: { title: product.name, description, images: product.images.slice(0, 1) },
    alternates: { canonical: `/product/${product.id}` },
  };
}

async function ProductDetail({ params }: { params: Params }) {
  const { id } = await params;
  const [product, all] = await Promise.all([getProduct(id), getProducts()]);
  if (!product) notFound();

  const related = all
    .filter((p) => p.id !== product.id && p.category === product.category)
    .slice(0, 4);

  const { title, detail } = splitName(product.name);

  const jsonLd = {
    "@context": "https://schema.org",
    "@type": "Product",
    name: product.name,
    image: product.images,
    description: product.description,
    category: product.category,
    offers: {
      "@type": "Offer",
      priceCurrency: "LKR",
      price: product.fromPrice,
      availability: isInStock(product)
        ? "https://schema.org/InStock"
        : "https://schema.org/OutOfStock",
      url: `${SITE.url}/product/${product.id}`,
    },
  };

  return (
    <div className="shell py-6">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd).replace(/</g, "\\u003c") }}
      />
      <nav aria-label="Breadcrumb" className="text-sm text-muted">
        <Link href="/" className="hover:text-brand">Home</Link> /{" "}
        <Link href="/shop" className="hover:text-brand">Shop</Link> /{" "}
        <Link href={`/shop?category=${encodeURIComponent(product.category)}`} className="hover:text-brand">
          {product.category}
        </Link>
      </nav>

      <div className="mt-5 grid gap-8 md:grid-cols-2 lg:gap-14">
        <Gallery images={product.images} name={product.name} />
        <div>
          <h1 className="text-3xl font-bold leading-tight tracking-tight">{title}</h1>
          {detail && <p className="mt-2 text-muted">{detail}</p>}
          <div className="mt-5">
            <BuyBox product={product} />
          </div>
          <dl className="mt-8 divide-y divide-line border-y border-line text-[15px]">
            {[
              ["Delivery", `${formatLKR(SITE.deliveryFee)} flat, anywhere in Sri Lanka`],
              ["Payment", SITE.cardPayments ? "Card, or cash on delivery" : "Cash on delivery"],
              ["Returns", "30 days, unused"],
              ["Warranty", "Covers manufacturing faults"],
            ].map(([term, text]) => (
              <div key={term} className="flex gap-4 py-3">
                <dt className="w-24 shrink-0 font-semibold">{term}</dt>
                <dd className="text-muted">{text}</dd>
              </div>
            ))}
          </dl>
          {/switch|socket|dimmer/i.test(product.name) && (
            <p className="mt-5 text-[15px]">
              Not sure it fits your wall box?{" "}
              <a
                href={whatsappLink(`Hi, will "${product.name}" fit my wall box? Photo attached.`)}
                target="_blank"
                rel="noopener noreferrer"
                className="link"
              >
                Send us a photo
              </a>{" "}
              and we&apos;ll check before you pay.
            </p>
          )}
        </div>
      </div>

      {product.description && (
        <section className="mt-14 border-t border-line pt-10">
          <h2 className="text-2xl font-bold tracking-tight">About this product</h2>
          <p className="prose-desc mt-3 max-w-[68ch] text-ink/85">{product.description}</p>
        </section>
      )}

      {product.descriptionImages.length > 0 && (
        <section className="mx-auto mt-6 flex max-w-3xl flex-col gap-3">
          {product.descriptionImages.map((src) => (
            // eslint-disable-next-line @next/next/no-img-element
            <img key={src} src={src} alt={product.name} loading="lazy" className="w-full rounded-lg" />
          ))}
        </section>
      )}

      {related.length > 0 && (
        <section className="mt-14 border-t border-line pt-10">
          <h2 className="text-2xl font-bold tracking-tight">You may also like</h2>
          <div className="mt-6 grid grid-cols-2 gap-x-4 gap-y-9 md:grid-cols-4 md:gap-x-6">
            {related.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        </section>
      )}
    </div>
  );
}

export default function ProductPage(props: { params: Params }) {
  return (
    <Suspense fallback={<div className="mx-auto h-96 max-w-6xl animate-pulse px-4 py-6" />}>
      <ProductDetail params={props.params} />
    </Suspense>
  );
}
