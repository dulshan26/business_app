import { cacheLife } from "next/cache";
import { getDoc, listDocs, type RawDoc } from "./firestore";
import type { HeroBanner, Product, ProductOption, Variant } from "./types";

const str = (v: unknown) => (typeof v === "string" ? v : "");
const num = (v: unknown) => {
  if (typeof v === "number" && Number.isFinite(v)) return v;
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
};
const rec = (v: unknown): Record<string, unknown> =>
  v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : {};
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);

function variantKey(attributes: Record<string, string>) {
  return Object.entries(attributes)
    .map(([k, v]) => `${k}=${v}`)
    .join("::");
}

function nestedVariants(rawOptions: unknown[], basePrice: number) {
  const options = rawOptions.map((o) => {
    const opt = rec(o);
    return {
      name: str(opt.name),
      values: list(opt.variants).map((v) => {
        const variant = rec(v);
        return {
          name: str(variant.name ?? variant.value),
          price: variant.price == null ? null : num(variant.price),
          stock: num(variant.stock),
        };
      }),
    };
  });
  if (options.length === 0 || options.some((o) => o.values.length === 0)) {
    return { options: [] as ProductOption[], variants: [] as Variant[] };
  }
  const variants: Variant[] = [];
  const walk = (i: number, attrs: Record<string, string>, price: number, stock: number) => {
    if (i === options.length) {
      variants.push({ key: variantKey(attrs), attributes: attrs, price, stock });
      return;
    }
    for (const value of options[i].values) {
      walk(
        i + 1,
        { ...attrs, [options[i].name]: value.name },
        price + (value.price ?? basePrice),
        Math.min(stock, value.stock),
      );
    }
  };
  walk(0, {}, 0, Number.MAX_SAFE_INTEGER);
  return {
    options: options.map((o) => ({ name: o.name, values: o.values.map((v) => v.name) })),
    variants,
  };
}

function flatVariants(rawOptions: unknown[], rawVariants: unknown[]) {
  const options = rawOptions
    .map((o) => {
      const opt = rec(o);
      return { name: str(opt.name), values: list(opt.values).map(str).filter(Boolean) };
    })
    .filter((o) => o.name && o.values.length);
  const variants = rawVariants
    .map((v) => rec(v))
    .filter((v) => v.isActive !== false)
    .map((v) => {
      const attributes: Record<string, string> = {};
      for (const [k, val] of Object.entries(rec(v.attributes))) attributes[k] = String(val);
      return { key: variantKey(attributes), attributes, price: num(v.price), stock: num(v.stock) };
    });
  return { options, variants };
}

function toProduct({ id, data }: RawDoc): Product | null {
  if (data.isActive === false) return null;
  const name = str(data.item_name ?? data.name);
  if (!name) return null;

  const basePrice = num(data.price);
  const rawOptions = list(data.options);
  const isNested = rawOptions.some((o) => Array.isArray(rec(o).variants));
  const { options, variants } = isNested
    ? nestedVariants(rawOptions, basePrice)
    : flatVariants(rawOptions, list(data.variants));

  const images: string[] = [];
  const main = str(data.main_image);
  if (main) images.push(main);
  for (const img of list(data.images)) {
    const url = str(img);
    if (url && !images.includes(url)) images.push(url);
  }

  const hasVariants = options.length > 0 && variants.length > 0;
  const inStockPrices = variants.filter((v) => v.stock > 0).map((v) => v.price);
  const allPrices = variants.map((v) => v.price);
  const fromPrice = hasVariants
    ? Math.min(...(inStockPrices.length ? inStockPrices : allPrices))
    : basePrice;

  return {
    id,
    name,
    description: str(data.description),
    category: str(data.category) || "General",
    images,
    price: basePrice,
    fromPrice,
    stock: hasVariants
      ? variants.reduce((total, v) => total + Math.max(v.stock, 0), 0)
      : num(data.balance ?? data.stock),
    options: hasVariants ? options : [],
    variants: hasVariants ? variants : [],
    updatedAt: num(data.updated_at ?? data.created_at),
  };
}

export async function getProducts(): Promise<Product[]> {
  "use cache";
  cacheLife("minutes");
  const docs = await listDocs("stock");
  return docs
    .map(toProduct)
    .filter((p): p is Product => p !== null)
    .sort((a, b) => b.updatedAt - a.updatedAt);
}

export async function getProduct(id: string): Promise<Product | null> {
  "use cache";
  cacheLife("minutes");
  const doc = await getDoc("stock", id);
  return doc ? toProduct(doc) : null;
}

export async function getHeroBanner(): Promise<HeroBanner | null> {
  "use cache";
  cacheLife("minutes");
  const doc = await getDoc("banners", "hero_banner");
  if (!doc) return null;
  const d = doc.data;
  return {
    image: str(d.banner_image),
    title: str(d.banner_title),
    subtitle: str(d.banner_subtitle),
    product1: { id: str(d.product1_id), image: str(d.product1_image) },
    product2: { id: str(d.product2_id), image: str(d.product2_image) },
  };
}

export function isInStock(p: Product) {
  return p.variants.length ? p.variants.some((v) => v.stock > 0) : p.stock > 0;
}
