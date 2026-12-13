"use client";

import Image from "next/image";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useCart } from "@/lib/cart";
import { SITE } from "@/lib/config";

export default function Header() {
  const { count } = useCart();
  const router = useRouter();
  const [query, setQuery] = useState("");
  const [open, setOpen] = useState(false);

  function search(e: React.FormEvent) {
    e.preventDefault();
    const q = query.trim();
    router.push(q ? `/shop?q=${encodeURIComponent(q)}` : "/shop");
    setOpen(false);
  }

  return (
    <header className="sticky top-0 z-40 border-b border-line bg-white">
      <div className="bg-ink px-4 py-1.5 text-center text-xs text-white">
        Call {SITE.phoneDisplay} · Free island-wide delivery over Rs.{" "}
        {SITE.freeDeliveryOver.toLocaleString("en-LK")}
      </div>
      <div className="mx-auto flex max-w-6xl items-center gap-3 px-4 py-3">
        <button
          className="rounded-lg p-2 md:hidden"
          aria-label="Menu"
          onClick={() => setOpen((v) => !v)}
        >
          <span className="block h-0.5 w-5 bg-ink" />
          <span className="mt-1 block h-0.5 w-5 bg-ink" />
          <span className="mt-1 block h-0.5 w-5 bg-ink" />
        </button>
        <Link href="/" aria-label="Techtonic home" className="shrink-0">
          <Image src="/logo.png" alt="Techtonic Tech Gadgets" width={480} height={372} priority className="h-12 w-auto" />
        </Link>
        <form onSubmit={search} className="hidden flex-1 md:block">
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search switches, sensors, cameras"
            className="w-full rounded-lg border border-line bg-surface px-4 py-2 text-sm outline-none focus:border-brand"
          />
        </form>
        <nav className="ml-auto hidden items-center gap-5 text-sm md:flex">
          <Link href="/shop" className="hover:text-brand">Shop</Link>
          <Link href="/#why" className="hover:text-brand">Why us</Link>
          <Link href="/contact" className="hover:text-brand">Contact</Link>
        </nav>
        <Link
          href="/cart"
          className="relative ml-auto rounded-lg border border-line px-3 py-2 text-sm md:ml-0"
        >
          Cart
          {count > 0 && (
            <span className="absolute -right-2 -top-2 grid h-5 min-w-5 place-items-center rounded-full bg-brand px-1 text-xs text-white">
              {count}
            </span>
          )}
        </Link>
      </div>
      {open && (
        <div className="border-t border-line px-4 py-3 md:hidden">
          <form onSubmit={search} className="mb-3">
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search products"
              className="w-full rounded-lg border border-line bg-surface px-4 py-2 text-sm outline-none focus:border-brand"
            />
          </form>
          <div className="flex flex-col gap-2 text-sm">
            <Link href="/shop" onClick={() => setOpen(false)}>Shop</Link>
            <Link href="/contact" onClick={() => setOpen(false)}>Contact</Link>
          </div>
        </div>
      )}
    </header>
  );
}
