import { getDictionary, getLocale } from "@/lib/i18n/dictionaries";
import { groups, sectionHref, sections } from "@/lib/nav";

import { SectionIcon } from "./icons";
import { NavLink } from "./nav-link";

/**
 * The left menu: the company mark, then eleven entries under four headings.
 * `id` keeps heading ids apart, because the menu is on the page twice: once
 * beside the content on a wide screen, once in the slide-in menu on a phone.
 */
export async function Sidebar({ id }: { id: string }) {
  const [t, locale] = await Promise.all([getDictionary(), getLocale()]);

  return (
    <nav
      aria-label={t.shell.mainMenu}
      className="on-menu flex flex-col px-3 pt-[18px] pb-5 text-sm leading-[1.4] text-menu-ink"
    >
      <div className="flex items-center gap-2.5 px-2 pt-0.5 pb-4">
        <div
          aria-hidden="true"
          className="flex size-[34px] flex-none items-center justify-center rounded-lg bg-brand text-[13px] font-bold tracking-[0.02em] text-white"
        >
          VP
        </div>
        <div className="flex min-w-0 flex-col gap-px">
          <span className="text-[15px] font-semibold text-white">{t.app.company}</span>
          <span className="text-xs text-menu-soft">{t.app.tagline}</span>
        </div>
      </div>

      {groups.map((group) => {
        const entries = sections.filter((section) => section.group === group);
        const headingId = group ? `${id}-${group}` : undefined;
        return (
          <div key={group ?? "top"}>
            {group && (
              <div
                id={headingId}
                className={
                  "px-2.5 pt-3.5 pb-1.5 font-semibold text-menu-heading " +
                  // Small spaced capitals suit Latin. Devanagari needs a larger size and no spacing.
                  (locale === "en" ? "text-[11px] tracking-[0.08em] uppercase" : "text-xs")
                }
              >
                {t.groups[group]}
              </div>
            )}
            <ul aria-labelledby={headingId} className="flex flex-col gap-0.5">
              {entries.map((section) => (
                <li key={section.key}>
                  <NavLink href={sectionHref(locale, section)} exact={section.path === ""}>
                    <SectionIcon section={section.key} />
                    <span>{t.sections[section.key].title}</span>
                  </NavLink>
                </li>
              ))}
            </ul>
          </div>
        );
      })}
    </nav>
  );
}
