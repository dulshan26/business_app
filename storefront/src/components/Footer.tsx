import Link from "next/link";
import { SITE } from "@/lib/config";
import Logo from "./Logo";

export default function Footer() {
  const item = "inline-block py-1.5 text-white/75 hover:text-white";
  return (
    <footer className="mt-20 bg-ink text-[15px] text-white">
      <div className="shell grid gap-10 py-14 sm:grid-cols-2 lg:grid-cols-[1.6fr_1fr_1.4fr]">
        <div>
          <Logo light />
          <p className="mt-5 max-w-xs text-white/75">
            Smart switches, cameras, sensors and everyday gadgets, sent from Kandy to anywhere in Sri Lanka.
          </p>
        </div>
        <div>
          <h2 className="font-semibold">Shop</h2>
          <ul className="mt-2">
            <li><Link href="/shop" className={item}>All products</Link></li>
            <li><Link href="/cart" className={item}>Cart</Link></li>
            <li><Link href="/contact#delivery" className={item}>Delivery</Link></li>
            <li><Link href="/contact#warranty" className={item}>Warranty and returns</Link></li>
          </ul>
        </div>
        <div>
          <h2 className="font-semibold">Contact</h2>
          <ul className="mt-2">
            <li><a href={`tel:${SITE.phoneTel}`} className={item}>{SITE.phoneDisplay}</a></li>
            <li><a href={`mailto:${SITE.email}`} className={`${item} break-all`}>{SITE.email}</a></li>
            <li className="py-1.5 text-white/75">{SITE.address}</li>
            <li className="flex gap-5">
              <a href={SITE.social.facebook} className={item}>Facebook</a>
              <a href={SITE.social.instagram} className={item}>Instagram</a>
              <a href={SITE.social.youtube} className={item}>YouTube</a>
            </li>
          </ul>
        </div>
      </div>
    </footer>
  );
}
