import Image from "next/image";

export default function Logo({ light = false }: { light?: boolean }) {
  const tone = light ? "brightness-0 invert" : "";
  return (
    <span className="flex items-center gap-2.5">
      <Image src="/logo-mark.png" alt="" width={212} height={208} loading="eager" className={`h-9 w-auto ${tone}`} />
      <Image src="/logo-word.png" alt="Techtonic" width={464} height={64} loading="eager" className={`h-[18px] w-auto ${tone}`} />
    </span>
  );
}
