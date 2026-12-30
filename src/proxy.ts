import { NextResponse, type NextRequest } from "next/server";

import { defaultLocale, hasLocale, localeCookie, type Locale } from "@/lib/i18n/config";

/**
 * Every page lives under its language: /en/... or /hi/...
 * An address without a language is sent to the one the person last chose,
 * then to the browser's language, then to English.
 */
function preferredLocale(request: NextRequest): Locale {
  const saved = request.cookies.get(localeCookie)?.value;
  if (saved && hasLocale(saved)) return saved;

  const accepted = request.headers.get("accept-language") ?? "";
  for (const part of accepted.split(",")) {
    const language = part.split(";")[0].trim().toLowerCase().split("-")[0];
    if (hasLocale(language)) return language;
  }
  return defaultLocale;
}

export function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;
  const first = pathname.split("/")[1] ?? "";
  if (hasLocale(first)) return;

  const url = request.nextUrl.clone();
  url.pathname = `/${preferredLocale(request)}${pathname === "/" ? "" : pathname}`;
  return NextResponse.redirect(url);
}

export const config = {
  // Pages only: skip the framework's own files, the /api addresses (they have
  // no language) and anything with a file extension.
  matcher: ["/((?!_next/|api/|.*\\.[^/]+$).*)"],
};
