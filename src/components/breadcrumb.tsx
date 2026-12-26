"use client";

import { usePathname } from "next/navigation";

/** "Vinay Pumps India / Sales". `titles` maps the address part after the language to a section title. */
export function Breadcrumb({
  company,
  titles,
}: {
  company: string;
  titles: Record<string, string>;
}) {
  const pathname = usePathname();
  const part = pathname.split("/")[2] ?? "";
  const title = titles[part];

  return (
    <div className="flex min-w-0 flex-1 basis-0 items-center gap-2 text-[13px] whitespace-nowrap text-muted sm:basis-36">
      <span className="hidden sm:inline">{company}</span>
      {title && (
        <>
          <span aria-hidden="true" className="hidden sm:inline">
            /
          </span>
          <span className="truncate font-semibold text-ink">{title}</span>
        </>
      )}
    </div>
  );
}
