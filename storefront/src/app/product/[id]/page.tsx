import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import BuyBox from "@/components/BuyBox";
import Gallery from "@/components/Gallery";
import ProductCard from "@/components/ProductCard";
import { getProduct, getProducts, isInStock } from "@/lib/catalog";
import { SITE, whatsappLink } from "@/lib/config";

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
    <div className="mx-auto max-w-6xl px-4 py-6">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd).replace(/</g, "\\u003c") }}
      />
      <nav className="text-xs text-muted">
        <Link href="/" className="hover:text-brand">Home</Link> /{" "}
        <Link href="/shop" className="hover:text-brand">Shop</Link> /{" "}
        <Link href={`/shop?category=${encodeURIComponent(product.category)}`} className="hover:text-brand">
          {product.category}
        </Link>
      </nav>

      <div className="mt-4 grid gap-8 md:grid-cols-2">
        <Gallery images={product.images} name={product.name} />
        <div>
          <h1 className="text-xl font-semibold leading-snug">{product.name}</h1>
          <div className="mt-4">
            <BuyBox product={product} />
          </div>
          <ul className="mt-6 grid grid-cols-2 gap-2 text-xs text-muted">
            <li>Island-wide delivery</li>
            <li>Warranty included</li>
            <li>30-day returns</li>
            <li>Cash on delivery available</li>
          </ul>
          <div className="mt-5 rounded-xl bg-teal-50 p-4 text-sm text-teal-900">
            <div className="font-medium">Will it fit your wall box?</div>
            <p className="mt-1">Send us a photo and we&apos;ll confirm before you pay.</p>
            <a
              href={whatsappLink(`Hi, will "${product.name}" fit my wall box? Photo attached.`)}
              target="_blank"
              rel="noopener noreferrer"
              className="mt-2 inline-block font-medium underline"
            >
              Check fit on WhatsApp
            </a>
          </div>
        </div>
      </div>

      {product.description && (
        <section className="mt-10 border-t border-line pt-6">
          <h2 className="text-lg font-semibold">About this product</h2>
          <p className="prose-desc mt-3 max-w-3xl text-sm text-ink/80">{product.description}</p>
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
        <section className="mt-10 border-t border-line pt-6">
          <h2 className="text-lg font-semibold">You may also like</h2>
          <div className="mt-4 grid grid-cols-2 gap-3 md:grid-cols-4">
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
