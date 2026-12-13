"use client";

import Image from "next/image";
import { useState } from "react";

export default function Gallery({ images, name }: { images: string[]; name: string }) {
  const [active, setActive] = useState(0);
  if (images.length === 0) {
    return (
      <div className="grid aspect-square place-items-center rounded-xl bg-surface text-sm text-muted">
        No image
      </div>
    );
  }
  return (
    <div>
      <div className="relative aspect-square overflow-hidden rounded-xl bg-surface">
        <Image
          src={images[active]}
          alt={name}
          fill
          priority
          sizes="(min-width: 1024px) 560px, 100vw"
          className="object-contain p-4"
        />
      </div>
      {images.length > 1 && (
        <div className="mt-3 grid grid-cols-5 gap-2">
          {images.map((src, i) => (
            <button
              key={src}
              onClick={() => setActive(i)}
              aria-label={`Show image ${i + 1}`}
              className={`relative aspect-square overflow-hidden rounded-lg bg-surface ${
                i === active ? "ring-2 ring-brand" : "ring-1 ring-line"
              }`}
            >
              <Image src={src} alt="" fill sizes="100px" className="object-contain p-1" />
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
