import Link from "next/link";

import { getDictionary, getLocale } from "@/lib/i18n/dictionaries";

export default async function NotFound() {
  const [t, locale] = await Promise.all([getDictionary(), getLocale()]);

  return (
    <div className="mx-auto flex w-full max-w-3xl flex-col gap-4">
      <div className="flex flex-col gap-1">
        <h1 className="text-[22px] leading-tight font-semibold tracking-[-0.01em]">
          {t.shell.notFoundTitle}
        </h1>
        <p className="text-muted">{t.shell.notFoundBody}</p>
      </div>
      <div>
        <Link
          href={`/${locale}`}
          className="inline-flex h-10 items-center rounded-lg bg-brand px-4 font-semibold text-white no-underline"
        >
          {t.shell.backToDashboard}
        </Link>
      </div>
    </div>
  );
}
