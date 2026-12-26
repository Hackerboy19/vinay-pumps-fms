"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import type { ReactNode } from "react";

/** A left-menu entry. It marks itself as the current page from the address. */
export function NavLink({
  href,
  exact = false,
  children,
}: {
  href: string;
  /** The Dashboard matches only its own address; a section also matches the pages under it. */
  exact?: boolean;
  children: ReactNode;
}) {
  const pathname = usePathname();
  const current = pathname === href || (!exact && pathname.startsWith(`${href}/`));

  return (
    <Link
      href={href}
      aria-current={current ? "page" : undefined}
      className={
        "flex min-h-10 items-center gap-2.5 rounded-lg px-2.5 py-2 no-underline transition-colors " +
        (current
          ? "bg-brand font-semibold text-white"
          : "font-medium text-menu-ink hover:bg-menu-hover hover:text-white")
      }
    >
      {children}
    </Link>
  );
}
