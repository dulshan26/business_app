import { Link, Outlet } from 'react-router-dom'
import { useCart } from '../cart/useCart'

export function Layout() {
  const { count } = useCart()
  return (
    <div className="app">
      <header className="topbar">
        <div className="container topbar-inner">
          <Link to="/" className="brand">
            techtonic<span>.lk</span>
          </Link>
          <nav>
            <Link to="/cart" className="cart-link">
              Cart{count > 0 && <span className="badge">{count}</span>}
            </Link>
          </nav>
        </div>
      </header>
      <main className="container main">
        <Outlet />
      </main>
      <footer className="footer">
        <div className="container">
          <p>techtonic.lk · Islandwide delivery · Cash on delivery</p>
        </div>
      </footer>
    </div>
  )
}
