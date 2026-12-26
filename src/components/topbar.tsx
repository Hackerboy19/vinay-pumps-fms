import { getDictionary, getLocale } from "@/lib/i18n/dictionaries";
import { sections } from "@/lib/nav";

import { Breadcrumb } from "./breadcrumb";
import { LanguageSwitch } from "./language-switch";
import { MobileMenu } from "./mobile-menu";
import { Sidebar } from "./sidebar";

/**
 * The bar across the top of every screen. Search, the financial-year chip,
 * the alerts bell and the account menu from the design join it when there is
 * a database and a signed-in person behind them.
 */
export async function Topbar() {
  const [t, locale] = await Promise.all([getDictionary(), getLocale()]);
  const titles = Object.fromEntries(
    sections.map((section) => [section.path, t.sections[section.key].title]),
  );

  return (
    <header className="sticky top-0 z-10 flex flex-wrap items-center gap-x-3 gap-y-2.5 border-b border-line bg-surface px-4 py-2.5 text-sm leading-[1.4] sm:px-7">
      <MobileMenu openLabel={t.shell.openMenu} closeLabel={t.shell.closeMenu}>
        <Sidebar id="menu-phone" />
      </MobileMenu>
      <Breadcrumb company={t.app.company} titles={titles} />
      <span
        title={t.shell.noDataHint}
        className="hidden rounded-xl bg-note px-2.5 py-1 text-xs font-semibold whitespace-nowrap text-note-ink sm:inline"
      >
        {t.shell.noData}
      </span>
      <LanguageSwitch current={locale} label={t.shell.language} />
    </header>
  );
}
