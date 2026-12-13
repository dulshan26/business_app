import type { MetadataRoute } from "next";
import { getProducts } from "@/lib/catalog";
import { SITE } from "@/lib/config";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const products = await getProducts();
  return [
    { url: SITE.url },
    { url: `${SITE.url}/shop` },
    { url: `${SITE.url}/contact` },
    ...products.map((p) => ({
      url: `${SITE.url}/product/${p.id}`,
      lastModified: p.updatedAt ? new Date(p.updatedAt) : undefined,
    })),
  ];
}
