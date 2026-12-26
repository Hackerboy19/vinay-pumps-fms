import "@fontsource-variable/inter";
import "@fontsource-variable/noto-sans-devanagari";
import "../globals.css";

import type { Metadata, Viewport } from "next";
import type { ReactNode } from "react";

import { locales } from "@/lib/i18n/config";
import { getDictionary, getLocale } from "@/lib/i18n/dictionaries";

/** One copy of every page per language: /en/... and /hi/... */
export function generateStaticParams() {
  return locales.map((lang) => ({ lang }));
}

export async function generateMetadata(): Promise<Metadata> {
  const t = await getDictionary();
  return {
    title: { default: t.app.title, template: `%s · ${t.app.company}` },
    description: t.app.description,
    // A private business system: keep it out of search engines.
    robots: { index: false, follow: false },
  };
}

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: "#121C2A",
};

export default async function RootLayout({ children }: { children: ReactNode }) {
  const locale = await getLocale();

  return (
    <html lang={locale} className="h-full antialiased">
      <body className="min-h-full bg-ground font-sans text-[15px] text-ink">{children}</body>
    </html>
  );
}
