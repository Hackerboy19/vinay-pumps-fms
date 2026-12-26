export const locales = ["en", "hi"] as const;

export type Locale = (typeof locales)[number];

export const defaultLocale: Locale = "en";

/** Cookie that remembers the language a person last chose. */
export const localeCookie = "lang";

/** Each language's name, written in that language. */
export const localeNames: Record<Locale, string> = {
  en: "English",
  hi: "हिंदी",
};

export function hasLocale(value: string): value is Locale {
  return (locales as readonly string[]).includes(value);
}
