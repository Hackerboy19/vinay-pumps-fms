import { notFound } from "next/navigation";
import { lang } from "next/root-params";

import { hasLocale, type Locale } from "./config";
import { en, type Dictionary } from "./en";
import { hi } from "./hi";

const dictionaries: Record<Locale, Dictionary> = { en, hi };

/** The language of the page being rendered, from the first part of its address. */
export async function getLocale(): Promise<Locale> {
  const value = await lang();
  if (!hasLocale(value)) notFound();
  return value;
}

/** The wording for the page being rendered. Server components only. */
export async function getDictionary(): Promise<Dictionary> {
  return dictionaries[await getLocale()];
}
