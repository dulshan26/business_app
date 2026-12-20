"use client";

import Image from "next/image";
import { useState } from "react";

export default function Gallery({ images, name }: { images: string[]; name: string }) {
  const [active, setActive] = useState(0);
  if (images.length === 0) {
    return (
      <div className="grid aspect-square place-items-center rounded-3xl bg-surface text-sm text-muted">
        Photo coming soon
      </div>
    );
  }
  return (
    <div>
      <div className="relative aspect-square overflow-hidden rounded-3xl bg-surface">
        <Image
          src={images[active]}
          alt={name}
          fill
          preload
          sizes="(min-width: 1024px) 560px, 100vw"
          className="photo object-contain"
        />
      </div>
      {images.length > 1 && (
        <div className="mt-3 grid grid-cols-5 gap-2">
          {images.map((src, i) => (
            <button
              type="button"
              key={src}
              onClick={() => setActive(i)}
              aria-label={`Show image ${i + 1}`}
              aria-pressed={i === active}
              className={`relative aspect-square overflow-hidden rounded-xl bg-surface ${
                i === active ? "ring-2 ring-brand" : "hover:bg-wall"
              }`}
            >
              <Image src={src} alt="" fill sizes="100px" className="photo object-contain" />
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
