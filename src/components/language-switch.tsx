"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";

import { localeCookie, localeNames, locales, type Locale } from "@/lib/i18n/config";

const ONE_YEAR = 60 * 60 * 24 * 365;

/** Remember the choice, so an address without a language opens in it next time. */
function remember(locale: Locale) {
  const secure = window.location.protocol === "https:" ? "; secure" : "";
  document.cookie = `${localeCookie}=${locale}; path=/; max-age=${ONE_YEAR}; samesite=lax${secure}`;
}

/** English | हिंदी. Opens the same page in the other language. */
export function LanguageSwitch({ current, label }: { current: Locale; label: string }) {
  const pathname = usePathname();
  const rest = pathname.split("/").slice(2).join("/");

  return (
    <div
      role="group"
      aria-label={label}
      className="flex h-10 flex-none items-center gap-0.5 rounded-lg border border-control bg-field p-[3px] text-[13px]"
    >
      {locales.map((locale) => {
        const active = locale === current;
        return (
          <Link
            key={locale}
            href={rest ? `/${locale}/${rest}` : `/${locale}`}
            lang={locale}
            hrefLang={locale}
            aria-current={active ? "true" : undefined}
            onClick={() => remember(locale)}
            className={
              "flex h-full items-center rounded-md px-2.5 no-underline " +
              (active
                ? "bg-surface font-semibold text-ink shadow-card"
                : "font-medium text-muted hover:text-ink")
            }
          >
            {localeNames[locale]}
          </Link>
        );
      })}
    </div>
  );
}
