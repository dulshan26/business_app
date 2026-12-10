import { Link, useLocation, useParams } from 'react-router-dom'
import { formatLkr } from '../data/product'

export function OrderPlacedPage() {
  const { id = '' } = useParams()
  const { state } = useLocation() as { state: { totalAmount?: number } | null }
  return (
    <div className="status">
      <h1>Order placed</h1>
      <p>
        Order ID: <code>{id}</code>
      </p>
      {typeof state?.totalAmount === 'number' && <p>Total to pay on delivery: {formatLkr(state.totalAmount)}</p>}
      <p className="muted">We'll call you to confirm delivery.</p>
      <Link to="/" className="button primary">
        Continue shopping
      </Link>
    </div>
  )
}

export function NotFoundPage() {
  return (
    <div className="status">
      <h1>Page not found</h1>
      <Link to="/">Back to shop</Link>
    </div>
  )
}
