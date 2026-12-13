/**
 * Shapes mirror the Flutter models:
 *  - ProductModel  (lib/ecommerce/models/product_model.dart)
 *  - ItemModel / StockOptionModel / ProductOptionVariantModel
 *    (lib/getxpac/sales_item/...)
 * Read-only: the shop never writes these documents.
 */

/** One choosable value of an option, e.g. Color → "Blue". */
export interface OptionVariant {
  name: string
  /** null means "use the product's base price" (same as Flutter `choice.price ?? product.price`). */
  price: number | null
  stock: number
}

/** A product option in the nested format the order code reads (`options[].variants[]`). */
export interface ProductOption {
  name: string
  variants: OptionVariant[]
}

/** Combination variant from the newer `variants[]` field (ProductVariantModel). */
export interface CombinationVariant {
  id: string
  attributes: Record<string, string>
  sku: string
  price: number
  stock: number
  isActive: boolean
}

export interface Product {
  id: string
  name: string
  description: string
  /** Base / legacy item-level price. */
  price: number
  /** Item-level stock (`stock` ?? `balance`). */
  stock: number
  images: string[]
  descriptionImages: string[]
  category: string
  isActive: boolean
  options: ProductOption[]
  variants: CombinationVariant[]
  createdAt: Date | null
  updatedAt: Date | null
}

/** banners/hero_banner (see hero_banner.dart and banner_manager.dart). */
export interface HeroBanner {
  bannerImage: string
  bannerTitle: string
  bannerSubtitle: string
  product1Image: string
  product1Id: string
  product2Image: string
  product2Id: string
}
