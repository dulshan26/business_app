import { useMemo } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { ProductCard } from '../components/ProductCard'
import { ErrorMessage, Loading } from '../components/Status'
import { categoriesOf, fetchHeroBanner, fetchProducts } from '../data/catalog'
import type { HeroBanner, Product } from '../data/types'
import { useAsync } from '../useAsync'

async function loadHome(): Promise<{ banner: HeroBanner | null; products: Product[] }> {
  const [banner, products] = await Promise.all([
    fetchHeroBanner().catch(() => null),
    fetchProducts(),
  ])
  return { banner, products }
}

const newestFirst = (a: Product, b: Product) => {
  const at = a.createdAt?.getTime() ?? 0
  const bt = b.createdAt?.getTime() ?? 0
  return bt - at || a.name.localeCompare(b.name)
}

export function HomePage() {
  const { data, error, loading } = useAsync(loadHome, [])
  const [params, setParams] = useSearchParams()
  const category = params.get('category') ?? ''
  const query = (params.get('q') ?? '').trim().toLowerCase()

  const categories = useMemo(() => categoriesOf(data?.products ?? []), [data])
  const visible = useMemo(() => {
    const list = (data?.products ?? []).filter(
      (p) =>
        (!category || p.category.trim() === category) &&
        (!query || p.name.toLowerCase().includes(query)),
    )
    return [...list].sort(newestFirst)
  }, [data, category, query])

  const setFilter = (key: 'category' | 'q', value: string) => {
    const next = new URLSearchParams(params)
    if (value) next.set(key, value)
    else next.delete(key)
    setParams(next, { replace: true })
  }

  if (loading) return <Loading />
  if (error || !data) return <ErrorMessage message={error ?? "Couldn't load products."} />

  const { banner } = data
  return (
    <>
      {banner && (
        <section className="hero">
          <div
            className="hero-main"
            style={banner.bannerImage ? { backgroundImage: `url("${banner.bannerImage}")` } : undefined}
          >
            <div className="hero-text">
              <h1>{banner.bannerTitle}</h1>
              <p>{banner.bannerSubtitle}</p>
            </div>
          </div>
          <div className="hero-side">
            {[
              [banner.product1Id, banner.product1Image],
              [banner.product2Id, banner.product2Image],
            ].map(([id, image], i) =>
              image ? (
                <Link
                  key={i}
                  to={id ? `/product/${encodeURIComponent(id)}` : '/'}
                  className="hero-tile"
                  style={{ backgroundImage: `url("${image}")` }}
                  aria-label="Featured product"
                />
              ) : (
                <div key={i} className="hero-tile empty" />
              ),
            )}
          </div>
        </section>
      )}

      <section className="section">
        <div className="filters">
          <input
            type="search"
            placeholder="Search products"
            value={params.get('q') ?? ''}
            onChange={(e) => setFilter('q', e.target.value)}
            aria-label="Search products"
          />
        </div>
        <h2>Categories</h2>
        <div className="chips">
          <button
            className={`chip ${category === '' ? 'selected' : ''}`}
            onClick={() => setFilter('category', '')}
          >
            All
          </button>
          {categories.map((c) => (
            <button
              key={c}
              className={`chip ${category === c ? 'selected' : ''}`}
              onClick={() => setFilter('category', c)}
            >
              {c}
            </button>
          ))}
        </div>
      </section>

      <section className="section">
        <h2>{category || 'Latest products'}</h2>
        {visible.length === 0 ? (
          <p className="muted">No products match.</p>
        ) : (
          <div className="grid">
            {visible.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        )}
      </section>
    </>
  )
}
