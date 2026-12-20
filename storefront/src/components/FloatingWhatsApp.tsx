import { whatsappLink } from "@/lib/config";
import WhatsAppIcon from "./WhatsAppIcon";

export default function FloatingWhatsApp() {
  return (
    <a
      href={whatsappLink("Hi, I have a question about your products.")}
      target="_blank"
      rel="noopener noreferrer"
      aria-label="Chat on WhatsApp"
      className="fixed bottom-4 right-4 z-30 grid size-14 place-items-center rounded-full bg-wa text-white shadow-lg shadow-ink/25 hover:bg-[#0b6546]"
    >
      <WhatsAppIcon className="size-7" />
    </a>
  );
}
