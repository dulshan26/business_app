import { cacheLife } from "next/cache";
import { getDoc, listDocs, type RawDoc } from "./firestore";
import type { ChoiceGroup, HeroBanner, Product } from "./types";

const str = (v: unknown) => (typeof v === "string" ? v : "");
const num = (v: unknown) => {
  if (typeof v === "number" && Number.isFinite(v)) return v;
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
};
const rec = (v: unknown): Record<string, unknown> =>
  v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : {};
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);

function nestedGroups(rawOptions: unknown[], basePrice: number): ChoiceGroup[] {
  return rawOptions
    .map((o) => rec(o))
    .filter((opt) => Array.isArray(opt.variants))
    .map((opt) => {
      const group = str(opt.name);
      return {
        title: group,
        choices: list(opt.variants).map((v) => {
          const choice = rec(v);
          const name = str(choice.name ?? choice.value);
          return {
            key: `${group}::${name}`,
            label: name,
            attributes: { [group]: name },
            price: choice.price == null ? basePrice : num(choice.price),
            stock: num(choice.stock),
          };
        }),
      };
    })
    .filter((g) => g.choices.length > 0);
}

function flatGroups(rawVariants: unknown[]): ChoiceGroup[] {
  const choices = rawVariants
    .map((v) => rec(v))
    .filter((v) => v.isActive !== false)
    .map((v, i) => {
      const attributes: Record<string, string> = {};
      for (const [k, val] of Object.entries(rec(v.attributes))) attributes[k] = String(val);
      const label = Object.entries(attributes)
        .map(([k, val]) => `${k}: ${val}`)
        .join(", ");
      return {
        key: str(v.id) || `variant-${i}`,
        label: label || `Option ${i + 1}`,
        attributes,
        price: num(v.price),
        stock: num(v.stock),
      };
    });
  return choices.length ? [{ title: null, choices }] : [];
}

function toProduct({ id, data }: RawDoc): Product | null {
  if (data.isActive === false) return null;
  const name = str(data.item_name ?? data.name);
  if (!name) return null;

  const basePrice = num(data.price);
  const rawOptions = list(data.options);
  const isNested = rawOptions.some((o) => Array.isArray(rec(o).variants));
  const groups = isNested
    ? nestedGroups(rawOptions, basePrice)
    : flatGroups(list(data.variants));

  const images: string[] = [];
  const main = str(data.main_image);
  if (main) images.push(main);
  for (const img of list(data.images)) {
    const url = str(img);
    if (url && !images.includes(url)) images.push(url);
  }

  const choices = groups.flatMap((g) => g.choices);
  const hasChoices = choices.length > 0;
  const inStock = choices.filter((c) => c.stock > 0);
  const priced = inStock.length ? inStock : choices;
  const prices = priced.map((c) => c.price);
  const fromPrice = hasChoices ? Math.min(...prices) : basePrice;

  return {
    id,
    name,
    description: str(data.description),
    descriptionImages: list(data.description_images).map(str).filter(Boolean),
    category: str(data.category) || "General",
    images,
    price: basePrice,
    fromPrice,
    hasDifferentPrices: hasChoices && Math.max(...prices) !== Math.min(...prices),
    // Same as Flutter: nested options use the item's own balance, flat variants add up.
    stock: !hasChoices
      ? num(data.balance ?? data.stock)
      : isNested
        ? num(data.balance ?? data.stock)
        : inStock.reduce((total, c) => total + c.stock, 0),
    groups,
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
  return p.groups.length
    ? p.groups.some((g) => g.choices.some((c) => c.stock > 0))
    : p.stock > 0;
}
