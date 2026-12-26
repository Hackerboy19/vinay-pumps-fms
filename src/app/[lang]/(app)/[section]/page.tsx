import type { Metadata } from "next";
import { notFound } from "next/navigation";

import { SectionPlaceholder } from "@/components/section-placeholder";
import { locales } from "@/lib/i18n/config";
import { getDictionary } from "@/lib/i18n/dictionaries";
import { findSection, sections } from "@/lib/nav";

type Props = { params: Promise<{ lang: string; section: string }> };

/**
 * The ten sections other than the Dashboard, until each has its own screens.
 * A section gets its own folder beside this one when its phase builds it.
 */
export function generateStaticParams() {
  return locales.flatMap((lang) =>
    sections.filter((section) => section.path).map((section) => ({ lang, section: section.path })),
  );
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { section } = await params;
  const entry = findSection(section);
  if (!entry) return {};
  const t = await getDictionary();
  return { title: t.sections[entry.key].title };
}

export default async function SectionPage({ params }: Props) {
  const { section } = await params;
  const entry = findSection(section);
  if (!entry || entry.path === "") notFound();

  return <SectionPlaceholder section={entry.key} />;
}
