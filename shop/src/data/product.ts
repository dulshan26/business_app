import { Timestamp, type DocumentData } from 'firebase/firestore'
import type { CombinationVariant, OptionVariant, Product, ProductOption } from './types'

const asNumber = (value: unknown, fallback = 0): number => {
  if (typeof value === 'number' && Number.isFinite(value)) return value
  const parsed = Number.parseFloat(String(value ?? ''))
  return Number.isFinite(parsed) ? parsed : fallback
}

const asInt = (value: unknown): number => Math.trunc(asNumber(value, 0))

const asNullableNumber = (value: unknown): number | null => {
  if (typeof value === 'number' && Number.isFinite(value)) return value
  const parsed = Number.parseFloat(String(value ?? ''))
  return Number.isFinite(parsed) ? parsed : null
}

const asString = (value: unknown): string => (value == null ? '' : String(value))

const asDate = (value: unknown): Date | null => {
  if (value instanceof Timestamp) return value.toDate()
  if (value instanceof Date) return value
  return null
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value)

const records = (value: unknown): Record<string, unknown>[] =>
  Array.isArray(value) ? value.filter(isRecord) : []

const strings = (value: unknown): string[] =>
  Array.isArray(value) ? value.filter((v) => v != null && String(v) !== '').map(String) : []

function readCombinationVariants(value: unknown): CombinationVariant[] {
  return records(value).map((v) => {
    const attributes: Record<string, string> = {}
    if (isRecord(v.attributes)) {
      for (const [key, attr] of Object.entries(v.attributes)) {
        if (attr != null) attributes[key] = String(attr)
      }
    }
    return {
      id: asString(v.id),
      attributes,
      sku: asString(v.sku),
      price: asNumber(v.price),
      stock: asInt(v.stock),
      isActive: typeof v.isActive === 'boolean' ? v.isActive : true,
    }
  })
}

/**
 * Same rules as StockOptionModel.fromMap: nested `variants` win; otherwise a legacy
 * `values` list is expanded and priced/stocked from the legacy `variants[]` combinations.
 */
function readOptions(value: unknown, legacy: CombinationVariant[]): ProductOption[] {
  return records(value).map((option) => {
    const name = asString(option.name)
    if (Array.isArray(option.variants)) {
      return {
        name,
        variants: records(option.variants).map<OptionVariant>((v) => ({
          name: asString(v.name ?? v.value),
          price: asNullableNumber(v.price),
          stock: asInt(v.stock),
        })),
      }
    }
    const values = strings(option.values)
    return {
      name,
      variants: values.map<OptionVariant>((valueName) => {
        const matching = legacy.filter(
          (combo) => combo.isActive && combo.attributes[name] === valueName,
        )
        return {
          name: valueName,
          price: matching.length > 0 ? matching[0].price : null,
          stock: matching.reduce((total, combo) => total + combo.stock, 0),
        }
      }),
    }
  })
}

function readImages(images: unknown, mainImage: unknown): string[] {
  const result = strings(images)
  if (typeof mainImage === 'string' && mainImage !== '') {
    const rest = result.filter((url) => url !== mainImage)
    return [mainImage, ...rest]
  }
  return result
}

/** Parse a `stock` or `products` document (both shapes are accepted, like ProductModel.fromMap). */
export function parseProduct(id: string, data: DocumentData): Product {
  const variants = readCombinationVariants(data.variants)
  return {
    id,
    name: asString(data.name ?? data.item_name),
    description: asString(data.description),
    price: asNumber(data.price),
    stock: asInt(data.stock ?? data.balance),
    images: readImages(data.images, data.main_image),
    descriptionImages: strings(data.description_images),
    category: asString(data.category),
    isActive: typeof data.isActive === 'boolean' ? data.isActive : true,
    options: readOptions(data.options, variants),
    variants,
    createdAt: asDate(data.createdAt ?? data.created_at),
    updatedAt: asDate(data.updatedAt ?? data.updated_at),
  }
}

/* ---------- helpers used by the pages ---------- */

export const hasOptions = (p: Product): boolean =>
  p.options.some((option) => option.variants.length > 0)

/** Price shown for one chosen option value (Flutter: `choice.price ?? product.price`). */
export const variantPrice = (p: Product, v: OptionVariant): number => v.price ?? p.price

/** Lowest price a customer can pay, used for "From LKR …" on cards. */
export function startingPrice(p: Product): number {
  if (!hasOptions(p)) return p.price
  const prices = p.options.flatMap((o) => o.variants.map((v) => variantPrice(p, v)))
  return prices.length > 0 ? Math.min(...prices) : p.price
}

export function totalStock(p: Product): number {
  if (!hasOptions(p)) return p.stock
  return p.options.reduce(
    (total, option) => total + option.variants.reduce((sum, v) => sum + Math.max(0, v.stock), 0),
    0,
  )
}

export const isInStock = (p: Product): boolean => totalStock(p) > 0

export const formatLkr = (amount: number): string =>
  `LKR ${amount.toLocaleString('en-LK', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
