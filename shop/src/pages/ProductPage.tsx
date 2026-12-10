import { useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { useCart } from '../cart/useCart'
import { ErrorMessage, Loading } from '../components/Status'
import { fetchProduct } from '../data/catalog'
import { formatLkr, hasOptions, startingPrice, totalStock, variantPrice } from '../data/product'
import type { OptionVariant, Product } from '../data/types'
import { useAsync } from '../useAsync'

export function ProductPage() {
  const { id = '' } = useParams()
  const { data: product, error, loading } = useAsync(() => fetchProduct(id), [id])

  if (loading) return <Loading />
  if (error) return <ErrorMessage message={error} />
  if (!product) {
    return (
      <div className="status">
        <p>This product isn't available.</p>
        <Link to="/">Back to shop</Link>
      </div>
    )
  }
  return <ProductDetail key={product.id} product={product} />
}

interface Selection {
  optionName: string
  variant: OptionVariant
}

function ProductDetail({ product }: { product: Product }) {
  const cart = useCart()
  const [imageIndex, setImageIndex] = useState(0)
  const [selection, setSelection] = useState<Selection | null>(null)
  const [quantity, setQuantity] = useState(1)
  const [added, setAdded] = useState(false)

  const withOptions = hasOptions(product)
  // Flutter shop: one option + one value is chosen; that value carries its own price and stock.
  const price = selection ? variantPrice(product, selection.variant) : startingPrice(product)
  const available = withOptions ? (selection ? selection.variant.stock : 0) : product.stock
  const soldOut = totalStock(product) <= 0
  const canAdd = !soldOut && price > 0 && available > 0 && (!withOptions || selection !== null)

  const choose = (optionName: string, variant: OptionVariant) => {
    setSelection({ optionName, variant })
    setQuantity(1)
    setAdded(false)
  }

  const addToCart = () => {
    if (!canAdd) return
    cart.add({
      productId: product.id,
      optionName: selection?.optionName ?? null,
      variantName: selection?.variant.name ?? null,
      name: product.name,
      image: product.images[0] ?? '',
      unitPrice: price,
      quantity,
      maxQuantity: available,
    })
    setAdded(true)
  }

  const mainImage = product.images[imageIndex] ?? product.images[0]

  return (
    <div className="product">
      <div className="gallery">
        <div className="gallery-main">
          {mainImage ? <img src={mainImage} alt={product.name} /> : <span className="muted">No image</span>}
        </div>
        {product.images.length > 1 && (
          <div className="thumbs">
            {product.images.map((url, i) => (
              <button
                key={url}
                className={`thumb ${i === imageIndex ? 'selected' : ''}`}
                onClick={() => setImageIndex(i)}
                aria-label={`Image ${i + 1}`}
              >
                <img src={url} alt="" loading="lazy" />
              </button>
            ))}
          </div>
        )}
      </div>

      <div className="info">
        {product.category && <p className="muted">{product.category}</p>}
        <h1>{product.name}</h1>
        <p className="price">
          {withOptions && !selection ? 'From ' : ''}
          {formatLkr(price)}
        </p>

        {withOptions &&
          product.options
            .filter((o) => o.variants.length > 0)
            .map((option) => (
              <div key={option.name} className="option">
                <p className="option-name">{option.name}</p>
                <div className="chips">
                  {option.variants.map((v) => {
                    const selected =
                      selection?.optionName === option.name && selection.variant.name === v.name
                    return (
                      <button
                        key={v.name}
                        className={`chip ${selected ? 'selected' : ''}`}
                        disabled={v.stock <= 0}
                        onClick={() => choose(option.name, v)}
                      >
                        {v.name} · {v.stock > 0 ? formatLkr(variantPrice(product, v)) : 'sold out'}
                      </button>
                    )
                  })}
                </div>
              </div>
            ))}

        {withOptions && !selection && !soldOut && <p className="muted">Choose an option to see its price.</p>}

        <p className={soldOut || (selection && available <= 0) ? 'error' : 'muted'}>
          {soldOut ? 'Out of stock' : withOptions && !selection ? '' : `In stock: ${available}`}
        </p>

        <div className="buy-row">
          <div className="qty">
            <button onClick={() => setQuantity((q) => Math.max(1, q - 1))} aria-label="Less">
              −
            </button>
            <span>{quantity}</span>
            <button
              onClick={() => setQuantity((q) => Math.min(Math.max(1, available), q + 1))}
              aria-label="More"
            >
              +
            </button>
          </div>
          <button className="primary" disabled={!canAdd} onClick={addToCart}>
            Add to cart
          </button>
        </div>
        {added && (
          <p className="success">
            Added to cart · <Link to="/cart">View cart</Link>
          </p>
        )}

        {product.description && <p className="description">{product.description}</p>}
        {product.descriptionImages.map((url) => (
          <img key={url} src={url} alt="" className="description-img" loading="lazy" />
        ))}
      </div>
    </div>
  )
}
