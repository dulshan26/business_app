import { createContext, useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import { lineKey, loadCart, saveCart, type CartLine } from './cartStore'

export interface CartApi {
  lines: CartLine[]
  count: number
  subtotal: number
  add: (line: Omit<CartLine, 'key'>) => void
  setQuantity: (key: string, quantity: number) => void
  remove: (key: string) => void
  clear: () => void
}

// eslint-disable-next-line react-refresh/only-export-components
export const CartContext = createContext<CartApi | null>(null)

export function CartProvider({ children }: { children: ReactNode }) {
  const [lines, setLines] = useState<CartLine[]>(() => loadCart())

  useEffect(() => saveCart(lines), [lines])

  const add = useCallback((line: Omit<CartLine, 'key'>) => {
    const key = lineKey(line.productId, line.optionName, line.variantName)
    setLines((current) => {
      const existing = current.find((l) => l.key === key)
      if (!existing) return [...current, { ...line, key }]
      return current.map((l) =>
        l.key === key
          ? {
              ...l,
              unitPrice: line.unitPrice,
              maxQuantity: line.maxQuantity,
              quantity: Math.min(l.quantity + line.quantity, line.maxQuantity),
            }
          : l,
      )
    })
  }, [])

  const setQuantity = useCallback((key: string, quantity: number) => {
    setLines((current) =>
      quantity <= 0
        ? current.filter((l) => l.key !== key)
        : current.map((l) =>
            l.key === key ? { ...l, quantity: Math.min(quantity, Math.max(1, l.maxQuantity)) } : l,
          ),
    )
  }, [])

  const remove = useCallback((key: string) => {
    setLines((current) => current.filter((l) => l.key !== key))
  }, [])

  const clear = useCallback(() => setLines([]), [])

  const value = useMemo<CartApi>(
    () => ({
      lines,
      count: lines.reduce((n, l) => n + l.quantity, 0),
      subtotal: lines.reduce((sum, l) => sum + l.unitPrice * l.quantity, 0),
      add,
      setQuantity,
      remove,
      clear,
    }),
    [lines, add, setQuantity, remove, clear],
  )

  return <CartContext.Provider value={value}>{children}</CartContext.Provider>
}
