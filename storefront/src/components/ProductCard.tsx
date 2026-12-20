import Image from "next/image";
import Link from "next/link";
import { formatLKR, splitName } from "@/lib/format";
import type { Product } from "@/lib/types";
import StockBadge from "./StockBadge";

export default function ProductCard({ product }: { product: Product }) {
  const { title, detail } = splitName(product.name);
  return (
    <Link href={`/product/${product.id}`} className="group flex flex-col rounded-2xl">
      <div className="relative aspect-square overflow-hidden rounded-2xl bg-surface transition-colors group-hover:bg-wall">
        {product.images[0] ? (
          <Image
            src={product.images[0]}
            alt=""
            fill
            sizes="(min-width: 1024px) 270px, (min-width: 768px) 33vw, 50vw"
            className={`photo object-contain ${product.stock <= 0 ? "opacity-50" : ""}`}
          />
        ) : (
          <div className="grid h-full place-items-center text-sm text-muted">Photo coming soon</div>
        )}
      </div>
      <h3 className="mt-3 line-clamp-2 text-[15px] font-semibold leading-snug group-hover:text-brand">{title}</h3>
      {detail && <p className="mt-0.5 line-clamp-1 text-sm text-muted">{detail}</p>}
      <div className="mt-auto flex flex-wrap items-baseline justify-between gap-x-3 pt-2">
        <span className="text-[17px] font-semibold tabular-nums">
          {product.fromPrice > 0 ? (
            <>
              {product.hasDifferentPrices && <span className="mr-1 text-sm font-normal text-muted">from</span>}
              {formatLKR(product.fromPrice)}
            </>
          ) : (
            "Ask for price"
          )}
        </span>
        <StockBadge stock={product.stock} />
      </div>
    </Link>
  );
}
