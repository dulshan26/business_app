"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useCart } from "@/lib/cart";
import { SITE } from "@/lib/config";
import Logo from "./Logo";

const NAV = [
  { href: "/shop", label: "Shop" },
  { href: "/contact#delivery", label: "Delivery and returns" },
  { href: "/contact", label: "Contact" },
];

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

  const searchBox = (className: string) => (
    <form onSubmit={search} role="search" className={`relative ${className}`}>
      <svg viewBox="0 0 24 24" aria-hidden="true" className="pointer-events-none absolute left-4 top-1/2 size-4.5 -translate-y-1/2 text-muted" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
        <circle cx="11" cy="11" r="7" />
        <path d="m20 20-4-4" />
      </svg>
      <input
        type="search"
        value={query}
        onChange={(e) => setQuery(e.target.value)}
        aria-label="Search products"
        placeholder="Search switches, cameras, sensors"
        className="min-h-11 w-full rounded-full bg-surface pl-11 pr-4 text-base focus:outline-2 focus:outline-brand md:text-sm"
      />
    </form>
  );

  return (
    <header className="sticky top-0 z-40 border-b border-line bg-white">
      <div className="shell flex min-h-16 items-center gap-2 lg:gap-8">
        <button
          type="button"
          className="-ml-2 grid size-11 place-items-center rounded-full hover:bg-surface lg:hidden"
          aria-label={open ? "Close menu" : "Open menu"}
          aria-expanded={open}
          onClick={() => setOpen((v) => !v)}
        >
          <svg viewBox="0 0 24 24" aria-hidden="true" className="size-6" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
            <path d={open ? "M6 6l12 12M18 6 6 18" : "M4 8h16M4 16h16"} />
          </svg>
        </button>
        <Link href="/" aria-label="Techtonic home" className="shrink-0" onClick={() => setOpen(false)}>
          <Logo />
        </Link>
        <nav aria-label="Main" className="hidden items-center gap-6 text-[15px] font-medium lg:flex">
          {NAV.map((n) => (
            <Link key={n.href} href={n.href} className="py-2 hover:text-brand">
              {n.label}
            </Link>
          ))}
        </nav>
        {searchBox("ml-auto hidden w-full max-w-xs md:block")}
        <Link
          href="/cart"
          aria-label={`Cart, ${count} item${count === 1 ? "" : "s"}`}
          className="relative ml-auto grid size-11 shrink-0 place-items-center rounded-full hover:bg-surface md:ml-0"
        >
          <svg viewBox="0 0 24 24" aria-hidden="true" className="size-6" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
            <path d="M5 8h14l-1 12H6L5 8ZM9 10V7a3 3 0 0 1 6 0v3" />
          </svg>
          {count > 0 && (
            <span className="absolute right-0 top-0 grid h-5 min-w-5 place-items-center rounded-full bg-brand px-1 text-xs font-semibold tabular-nums text-white">
              {count}
            </span>
          )}
        </Link>
      </div>
      {open && (
        <div className="shell border-t border-line py-4 lg:hidden">
          {searchBox("md:hidden")}
          <nav aria-label="Menu" className="mt-2 flex flex-col text-lg font-medium">
            {NAV.map((n) => (
              <Link key={n.href} href={n.href} onClick={() => setOpen(false)} className="py-2.5">
                {n.label}
              </Link>
            ))}
            <a href={`tel:${SITE.phoneTel}`} className="py-2.5 text-muted">
              Call {SITE.phoneDisplay}
            </a>
          </nav>
        </div>
      )}
    </header>
  );
}
