import { SITE } from "@/lib/config";

export default function StockBadge({ stock }: { stock: number }) {
  if (stock <= 0) {
    return (
      <span className="inline-block rounded-md bg-red-50 px-2 py-0.5 text-xs text-red-800">
        Sold out
      </span>
    );
  }
  if (stock <= SITE.lowStockAt) {
    return (
      <span className="inline-block rounded-md bg-amber-50 px-2 py-0.5 text-xs text-amber-800">
        Only {stock} left
      </span>
    );
  }
  return (
    <span className="inline-block rounded-md bg-green-50 px-2 py-0.5 text-xs text-green-800">
      In stock
    </span>
  );
}
