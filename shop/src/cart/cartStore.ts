/** Cart lines live in localStorage only; the server re-prices everything at checkout. */
export interface CartLine {
  key: string
  productId: string
  optionName: string | null
  variantName: string | null
  name: string
  image: string
  /** Price shown when added. Display only — the server uses current Firestore prices. */
  unitPrice: number
  quantity: number
  /** Stock seen when added, used to cap the quantity buttons. */
  maxQuantity: number
}

const STORAGE_KEY = 'techtonic-shop-cart-v1'

export const lineKey = (productId: string, optionName: string | null, variantName: string | null) =>
  `${productId}::${optionName ?? ''}::${variantName ?? ''}`

export function loadCart(): CartLine[] {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY)
    if (!raw) return []
    const parsed: unknown = JSON.parse(raw)
    return Array.isArray(parsed) ? (parsed as CartLine[]).filter((l) => l && l.productId) : []
  } catch {
    return []
  }
}

export function saveCart(lines: CartLine[]): void {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(lines))
  } catch {
    /* storage unavailable (private mode): cart still works for this visit */
  }
}
