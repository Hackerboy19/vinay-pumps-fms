/**
 * The eleven entries of the left menu, in order.
 *
 * `path` is the part of the address after the language.
 * `module` is the name used in `role_permissions`; the menu will hide an entry
 * the signed-in person cannot view once sign-in is built.
 * `phase` is the phase in docs/04-phases.md that builds the screen.
 */
export const sections = [
  { key: "dashboard", path: "", group: null, module: null, phase: 4 },
  { key: "sales", path: "sales", group: "trade", module: "sales", phase: 1 },
  { key: "purchases", path: "purchases", group: "trade", module: "purchases", phase: 1 },
  { key: "stock", path: "stock", group: "factory", module: "stock", phase: 2 },
  { key: "production", path: "production", group: "factory", module: "production", phase: 2 },
  { key: "maintenance", path: "maintenance", group: "factory", module: "maintenance", phase: 3 },
  { key: "people", path: "people", group: "people_money", module: "attendance", phase: 3 },
  { key: "expenses", path: "expenses", group: "people_money", module: "expenses", phase: 1 },
  { key: "cash_bank", path: "cash-bank", group: "people_money", module: "cash_bank", phase: 1 },
  { key: "reports", path: "reports", group: "control", module: "reports", phase: 4 },
  { key: "settings", path: "settings", group: "control", module: "admin", phase: 0 },
] as const;

export type Section = (typeof sections)[number];
export type SectionKey = Section["key"];
export type GroupKey = NonNullable<Section["group"]>;

/** Menu headings, in order. `null` is the Dashboard, which sits above them. */
export const groups: readonly (GroupKey | null)[] = [
  null,
  "trade",
  "factory",
  "people_money",
  "control",
];

export function sectionHref(locale: string, section: Section): string {
  return section.path ? `/${locale}/${section.path}` : `/${locale}`;
}

export function findSection(path: string): Section | undefined {
  return sections.find((section) => section.path === path);
}
