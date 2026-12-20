import { Suspense } from "react";
import type { Metadata } from "next";
import { Red_Hat_Display, Red_Hat_Text } from "next/font/google";
import "./globals.css";
import { CartProvider } from "@/lib/cart";
import { SITE } from "@/lib/config";
import Header from "@/components/Header";
import Footer from "@/components/Footer";
import FloatingWhatsApp from "@/components/FloatingWhatsApp";
import VisitCounter from "@/components/VisitCounter";

const heading = Red_Hat_Display({ variable: "--font-heading", subsets: ["latin"] });
const text = Red_Hat_Text({ variable: "--font-text", subsets: ["latin"] });

export const metadata: Metadata = {
  metadataBase: new URL(SITE.url),
  title: {
    default: `${SITE.name} | Tech gadgets and smart home in Sri Lanka`,
    template: `%s | ${SITE.name}`,
  },
  description:
    "Techtonic: tech gadgets, Wi-Fi smart switches, sockets and home automation with island-wide delivery in Sri Lanka.",
  openGraph: { siteName: SITE.name, type: "website" },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" className={`${heading.variable} ${text.variable} h-full antialiased`}>
      <body className="flex min-h-full flex-col">
        <CartProvider>
          <Header />
          <main className="flex-1">{children}</main>
          <Footer />
          <FloatingWhatsApp />
        </CartProvider>
        <Suspense fallback={null}>
          <VisitCounter />
        </Suspense>
      </body>
    </html>
  );
}
