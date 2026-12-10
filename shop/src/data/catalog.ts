import { collection, doc, getDoc, getDocs } from 'firebase/firestore'
import { CATALOG_COLLECTION, db } from './firebase'
import { parseProduct } from './product'
import type { HeroBanner, Product } from './types'

/** All products the shop shows (Flutter home only lists `isActive == true`). */
export async function fetchProducts(): Promise<Product[]> {
  const snap = await getDocs(collection(db, CATALOG_COLLECTION))
  return snap.docs
    .map((d) => parseProduct(d.id, d.data()))
    .filter((p) => p.isActive)
}

export async function fetchProduct(id: string): Promise<Product | null> {
  const snap = await getDoc(doc(db, CATALOG_COLLECTION, id))
  if (!snap.exists()) return null
  const product = parseProduct(snap.id, snap.data())
  return product.isActive ? product : null
}

export async function fetchHeroBanner(): Promise<HeroBanner | null> {
  const snap = await getDoc(doc(db, 'banners', 'hero_banner'))
  if (!snap.exists()) return null
  const d = snap.data()
  const s = (value: unknown) => (typeof value === 'string' ? value : '')
  return {
    bannerImage: s(d.banner_image),
    bannerTitle: s(d.banner_title) || 'Latest Products',
    bannerSubtitle: s(d.banner_subtitle) || 'Best Deals Available',
    product1Image: s(d.product1_image),
    product1Id: s(d.product1_id),
    product2Image: s(d.product2_image),
    product2Id: s(d.product2_id),
  }
}

/** Unique, sorted categories from a product list. */
export function categoriesOf(products: Product[]): string[] {
  const set = new Set(products.map((p) => p.category.trim()).filter(Boolean))
  return [...set].sort((a, b) => a.localeCompare(b))
}
