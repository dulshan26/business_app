"use client";

import { useEffect } from "react";
import { usePathname } from "next/navigation";
import { FUNCTIONS_URL } from "@/lib/config";

const LAST_VISIT = "techtonic-last-visit";

/** Where visitors come from. functions/visits.js knows the same names. */
const SOURCES: [name: string, signs: RegExp][] = [
  ["instagram", /instagram|\big\b/],
  ["tiktok", /tiktok|ttclid|musical_ly|bytedance/],
  ["whatsapp", /whatsapp|wa\.me/],
  ["facebook", /facebook|messenger|\bfb/],
  ["google", /google|gclid/],
];

function visitSource() {
  const params = new URLSearchParams(location.search);
  const referrer = document.referrer ? new URL(document.referrer).host : "";
  const signs = [
    params.get("utm_source"),
    // Added to links in adverts by each of them.
    ...["fbclid", "ttclid", "gclid"].filter((name) => params.has(name)),
    referrer,
    navigator.userAgent, // Apps open links in a browser of their own.
  ]
    .join(" ")
    .toLowerCase();
  const known = SOURCES.find(([, pattern]) => pattern.test(signs));
  if (known) return known[0];
  return referrer && referrer !== location.host ? "other" : "direct";
}

/** Whether this is the browser's first page today. Keeps only the date. */
function isFirstToday() {
  const today = new Date().toDateString();
  try {
    if (localStorage.getItem(LAST_VISIT) === today) return false;
    localStorage.setItem(LAST_VISIT, today);
    return true;
  } catch {
    return false; // Storage is blocked: count the page, not a new visitor.
  }
}

/**
 * Tells the visitor counter that a page was opened. Sends nothing about the
 * person, and never slows the page down.
 */
export default function VisitCounter() {
  const pathname = usePathname();

  useEffect(() => {
    if (process.env.NODE_ENV !== "production" || navigator.webdriver) return;
    const visit = isFirstToday() ? { first: true, source: visitSource() } : { first: false };
    navigator.sendBeacon(`${FUNCTIONS_URL}/recordVisit`, JSON.stringify(visit));
  }, [pathname]);

  return null;
}
