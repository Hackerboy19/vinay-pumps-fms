import type { ReactNode } from "react";

import { Sidebar } from "@/components/sidebar";
import { Topbar } from "@/components/topbar";

/**
 * The frame around every screen after sign-in: the left menu and the top bar.
 * From 1024 px wide the menu sits beside the page. Below that it is behind
 * the menu button in the top bar.
 */
export default function AppLayout({ children }: { children: ReactNode }) {
  return (
    <div className="flex min-h-dvh">
      <aside className="sticky top-0 hidden h-dvh w-[232px] flex-none overflow-y-auto bg-menu lg:block">
        <Sidebar id="menu-side" />
      </aside>
      <div className="flex min-w-0 flex-1 flex-col">
        <Topbar />
        <main className="flex-1 px-4 py-5 sm:px-7 sm:py-6">{children}</main>
      </div>
    </div>
  );
}
