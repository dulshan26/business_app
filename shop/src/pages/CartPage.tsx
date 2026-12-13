import { Link, useNavigate } from 'react-router-dom'
import { useCart } from '../cart/useCart'
import { formatLkr } from '../data/product'
import { DELIVERY_FEE } from '../data/orders'

export function CartPage() {
  const cart = useCart()
  const navigate = useNavigate()

  if (cart.lines.length === 0) {
    return (
      <div className="status">
        <h1>Your cart is empty</h1>
        <p className="muted">Add something from the shop to get started.</p>
        <Link to="/">Browse products</Link>
      </div>
    )
  }

  return (
    <div className="narrow">
      <h1>Cart</h1>
      <ul className="lines">
        {cart.lines.map((line) => (
          <li key={line.key} className="line">
            <div className="line-img">{line.image && <img src={line.image} alt="" />}</div>
            <div className="line-info">
              <Link to={`/product/${encodeURIComponent(line.productId)}`}>{line.name}</Link>
              {line.optionName && (
                <p className="muted">
                  {line.optionName}: {line.variantName}
                </p>
              )}
              <p className="muted">{formatLkr(line.unitPrice)} each</p>
            </div>
            <div className="qty">
              <button onClick={() => cart.setQuantity(line.key, line.quantity - 1)} aria-label="Less">
                −
              </button>
              <span>{line.quantity}</span>
              <button
                onClick={() => cart.setQuantity(line.key, line.quantity + 1)}
                disabled={line.quantity >= line.maxQuantity}
                aria-label="More"
              >
                +
              </button>
            </div>
            <p className="line-total">{formatLkr(line.unitPrice * line.quantity)}</p>
            <button className="link" onClick={() => cart.remove(line.key)}>
              Remove
            </button>
          </li>
        ))}
      </ul>
      <Totals subtotal={cart.subtotal} />
      <button className="primary wide" onClick={() => navigate('/checkout')}>
        Checkout
      </button>
    </div>
  )
}

export function Totals({ subtotal }: { subtotal: number }) {
  return (
    <dl className="totals">
      <div>
        <dt>Subtotal</dt>
        <dd>{formatLkr(subtotal)}</dd>
      </div>
      <div>
        <dt>Delivery fee</dt>
        <dd>{formatLkr(DELIVERY_FEE)}</dd>
      </div>
      <div className="grand">
        <dt>Total</dt>
        <dd>{formatLkr(subtotal + DELIVERY_FEE)}</dd>
      </div>
    </dl>
  )
}
