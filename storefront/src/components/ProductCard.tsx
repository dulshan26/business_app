import Image from "next/image";
import Link from "next/link";
import { formatLKR } from "@/lib/format";
import type { Product } from "@/lib/types";
import StockBadge from "./StockBadge";

export default function ProductCard({ product }: { product: Product }) {
  const hasRange = product.variants.length > 1;
  return (
    <Link
      href={`/product/${product.id}`}
      className="group flex flex-col rounded-xl border border-line bg-white p-3 transition hover:border-brand"
    >
      <div className="relative aspect-square overflow-hidden rounded-lg bg-surface">
        {product.images[0] ? (
          <Image
            src={product.images[0]}
            alt={product.name}
            fill
            sizes="(min-width: 1024px) 22vw, (min-width: 640px) 30vw, 46vw"
            className="object-contain p-2 transition group-hover:scale-105"
          />
        ) : (
          <div className="grid h-full place-items-center text-xs text-muted">No image</div>
        )}
      </div>
      <div className="mt-3 line-clamp-2 min-h-10 text-sm">{product.name}</div>
      <div className="mt-1 text-xs text-muted">{product.category}</div>
      <div className="mt-2 flex items-center justify-between gap-2">
        <span className="text-base font-medium">
          {hasRange && <span className="mr-1 text-xs font-normal text-muted">from</span>}
          {formatLKR(product.fromPrice)}
        </span>
        <StockBadge stock={product.stock} />
      </div>
    </Link>
  );
}
