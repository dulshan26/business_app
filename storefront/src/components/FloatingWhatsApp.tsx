import { whatsappLink } from "@/lib/config";

export default function FloatingWhatsApp() {
  return (
    <a
      href={whatsappLink("Hi, I have a question about your products.")}
      target="_blank"
      rel="noopener noreferrer"
      aria-label="Chat on WhatsApp"
      className="fixed bottom-4 right-4 z-30 rounded-full bg-wa px-4 py-3 text-sm font-medium text-white shadow-lg"
    >
      Chat with us
    </a>
  );
}
