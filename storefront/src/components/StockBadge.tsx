import { SITE } from "@/lib/config";

/** A status LED: green in stock, amber running low, hollow when sold out. */
export default function StockBadge({ stock }: { stock: number }) {
  const [dot, text] =
    stock <= 0
      ? ["border border-muted", "Sold out"]
      : stock <= SITE.lowStockAt
        ? ["bg-[#e08a00]", `${stock} left`]
        : ["bg-[#159a64]", "In stock"];
  return (
    <span className="inline-flex items-center gap-1.5 whitespace-nowrap text-sm text-muted">
      <span aria-hidden="true" className={`size-2 rounded-full ${dot}`} />
      {text}
    </span>
  );
}
