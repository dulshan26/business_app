"use client";

import Image from "next/image";
import Link from "next/link";
import { useState } from "react";
import { formatLKR, splitName } from "@/lib/format";

export type Gang = {
  label: string;
  term: string;
  count: number;
  products: { id: string; name: string; image: string; price: number; from: boolean }[];
};

/** A four-gang touch switch: each ring turns on one range of products. */
export default function SwitchPanel({ gangs }: { gangs: Gang[] }) {
  const [on, setOn] = useState(0);
  const gang = gangs[on];
  if (!gang) return null;

  return (
    <div className="grid items-center gap-6 sm:grid-cols-[minmax(0,17rem)_minmax(0,1fr)] sm:gap-8">
      <div
        role="group"
        aria-label="Choose a product range"
        className="glass grid grid-cols-4 rounded-2xl p-2 sm:aspect-square sm:grid-cols-2 sm:rounded-3xl"
      >
        {gangs.map((g, i) => (
          <button
            key={g.term}
            type="button"
            aria-pressed={i === on}
            onClick={() => setOn(i)}
            className="gang flex flex-col items-center justify-center gap-3 rounded-2xl py-5 text-white"
          >
            <span className="ring size-9 rounded-full sm:size-12" />
            <span className="text-[13px] font-medium sm:text-[15px]">{g.label}</span>
          </button>
        ))}
      </div>

      <div key={gang.term} className="lit" aria-live="polite">
        <ul>
          {gang.products.map((p) => (
            <li key={p.id} className="border-b border-ink/15">
              <Link href={`/product/${p.id}`} className="group flex items-center gap-4 py-3">
                <span className="relative size-16 shrink-0 overflow-hidden rounded-xl bg-white">
                  {p.image && <Image src={p.image} alt="" fill sizes="64px" loading="eager" className="object-contain" />}
                </span>
                <span className="min-w-0">
                  <span className="line-clamp-2 text-[15px] font-medium leading-snug group-hover:underline">
                    {splitName(p.name).title}
                  </span>
                  <span className="mt-0.5 block font-semibold tabular-nums">
                    {p.from && <span className="font-normal">from </span>}
                    {formatLKR(p.price)}
                  </span>
                </span>
              </Link>
            </li>
          ))}
        </ul>
        <Link href={`/shop?q=${gang.term}`} className="mt-3 inline-block py-2 font-semibold underline underline-offset-4">
          See all {gang.count} {gang.label.toLowerCase()}
        </Link>
      </div>
    </div>
  );
}
