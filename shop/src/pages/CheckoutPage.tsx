import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { useCart } from '../cart/useCart'
import { placeWebOrder } from '../data/orders'
import { Totals } from './CartPage'

interface Form {
  name: string
  phone: string
  phone2: string
  address: string
}

type Errors = Partial<Record<keyof Form, string>>

/** Sri Lankan numbers: 0XXXXXXXXX, 94XXXXXXXXX or +94XXXXXXXXX (same rule the server uses). */
const PHONE_RE = /^(?:\+94|94|0)\d{9}$/
const cleanPhone = (value: string) => value.replace(/[\s-]/g, '')

function validate(form: Form): Errors {
  const errors: Errors = {}
  if (form.name.trim().length < 2) errors.name = 'Enter your name.'
  if (!PHONE_RE.test(cleanPhone(form.phone))) errors.phone = 'Enter a phone number like 0771234567.'
  if (form.phone2.trim() && !PHONE_RE.test(cleanPhone(form.phone2)))
    errors.phone2 = 'Enter a phone number like 0771234567, or leave it empty.'
  if (form.address.trim().length < 5) errors.address = 'Enter your delivery address.'
  return errors
}

export function CheckoutPage() {
  const cart = useCart()
  const navigate = useNavigate()
  const [form, setForm] = useState<Form>({ name: '', phone: '', phone2: '', address: '' })
  const [errors, setErrors] = useState<Errors>({})
  const [submitError, setSubmitError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  if (cart.lines.length === 0) {
    return (
      <div className="status">
        <p>Your cart is empty.</p>
        <Link to="/">Browse products</Link>
      </div>
    )
  }

  const update = (key: keyof Form, value: string) => {
    setForm((f) => ({ ...f, [key]: value }))
    setErrors((e) => ({ ...e, [key]: undefined }))
  }

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (submitting) return
    const found = validate(form)
    setErrors(found)
    if (Object.keys(found).length > 0) return

    setSubmitting(true)
    setSubmitError(null)
    try {
      const result = await placeWebOrder({
        customer: {
          name: form.name.trim(),
          phone: cleanPhone(form.phone),
          phone2: cleanPhone(form.phone2),
          address: form.address.trim(),
        },
        lines: cart.lines.map((l) => ({
          productId: l.productId,
          optionName: l.optionName,
          variantName: l.variantName,
          quantity: l.quantity,
        })),
      })
      cart.clear()
      navigate(`/order/${encodeURIComponent(result.orderId)}`, {
        replace: true,
        state: { totalAmount: result.totalAmount },
      })
    } catch (error) {
      setSubmitError(error instanceof Error ? error.message : "Couldn't place your order.")
    } finally {
      setSubmitting(false)
    }
  }

  const field = (key: keyof Form, label: string, props: Record<string, unknown> = {}) => (
    <label className="field">
      <span>{label}</span>
      {key === 'address' ? (
        <textarea
          rows={3}
          value={form[key]}
          onChange={(e) => update(key, e.target.value)}
          aria-invalid={!!errors[key]}
        />
      ) : (
        <input value={form[key]} onChange={(e) => update(key, e.target.value)} aria-invalid={!!errors[key]} {...props} />
      )}
      {errors[key] && <small className="error">{errors[key]}</small>}
    </label>
  )

  return (
    <div className="checkout">
      <form onSubmit={submit} noValidate>
        <h1>Delivery details</h1>
        {field('name', 'Full name *', { autoComplete: 'name' })}
        {field('phone', 'Phone *', { type: 'tel', autoComplete: 'tel', placeholder: '0771234567' })}
        {field('phone2', 'Second phone', { type: 'tel', placeholder: '0711234567' })}
        {field('address', 'Delivery address *')}
        {submitError && <p className="error">{submitError}</p>}
        <button className="primary wide" type="submit" disabled={submitting}>
          {submitting ? 'Placing order…' : 'Place order'}
        </button>
      </form>
      <aside className="summary">
        <h2>Order summary</h2>
        <ul className="summary-lines">
          {cart.lines.map((l) => (
            <li key={l.key}>
              <span>
                {l.name}
                {l.variantName ? ` · ${l.optionName}: ${l.variantName}` : ''} × {l.quantity}
              </span>
            </li>
          ))}
        </ul>
        <Totals subtotal={cart.subtotal} />
        <p className="muted small">Cash on delivery. Prices and stock are checked again when you place the order.</p>
      </aside>
    </div>
  )
}
