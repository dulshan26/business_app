import Image from "next/image";
import Link from "next/link";
import { SITE } from "@/lib/config";

export default function Footer() {
  return (
    <footer className="mt-16 border-t border-line bg-surface">
      <div className="mx-auto grid max-w-6xl gap-8 px-4 py-10 text-sm sm:grid-cols-3">
        <div>
          <Image src="/logo.png" alt="Techtonic Tech Gadgets" width={480} height={372} className="h-16 w-auto" />
          <p className="mt-2 text-muted">
            Tech gadgets, smart switches and home automation, delivered island-wide.
          </p>
        </div>
        <div>
          <div className="font-medium">Shop</div>
          <ul className="mt-2 space-y-1 text-muted">
            <li><Link href="/shop" className="hover:text-brand">All products</Link></li>
            <li><Link href="/cart" className="hover:text-brand">Cart</Link></li>
            <li><Link href="/contact" className="hover:text-brand">Warranty and returns</Link></li>
          </ul>
        </div>
        <div>
          <div className="font-medium">Contact</div>
          <ul className="mt-2 space-y-1 text-muted">
            <li>{SITE.address}</li>
            <li><a href={`tel:${SITE.phoneTel}`}>{SITE.phoneDisplay}</a></li>
            <li><a href={`mailto:${SITE.email}`}>{SITE.email}</a></li>
            <li className="flex gap-3 pt-1">
              <a href={SITE.social.facebook} className="hover:text-brand">Facebook</a>
              <a href={SITE.social.instagram} className="hover:text-brand">Instagram</a>
              <a href={SITE.social.youtube} className="hover:text-brand">YouTube</a>
            </li>
          </ul>
        </div>
      </div>
      <div className="border-t border-line py-4 text-center text-xs text-muted">
        © {SITE.name}
      </div>
    </footer>
  );
}
