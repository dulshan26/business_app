import { Link } from 'react-router-dom'
import { formatLkr, hasOptions, isInStock, startingPrice } from '../data/product'
import type { Product } from '../data/types'

export function ProductCard({ product }: { product: Product }) {
  const inStock = isInStock(product)
  return (
    <Link to={`/product/${encodeURIComponent(product.id)}`} className="card">
      <div className="card-img">
        {product.images[0] ? (
          <img src={product.images[0]} alt={product.name} loading="lazy" />
        ) : (
          <span className="muted">No image</span>
        )}
      </div>
      <div className="card-body">
        <p className="card-title">{product.name}</p>
        {inStock ? (
          <p className="card-price">
            {hasOptions(product) ? 'From ' : ''}
            {formatLkr(startingPrice(product))}
          </p>
        ) : (
          <p className="card-price out">Out of stock</p>
        )}
      </div>
    </Link>
  )
}
