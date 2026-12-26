import type { ReactNode } from "react";

import type { SectionKey } from "@/lib/nav";

/** 16 px line icons, the same drawings as in design/preview/Sidebar.dc.html. */
function Icon({ children, size = 16 }: { children: ReactNode; size?: number }) {
  return (
    <svg
      aria-hidden="true"
      width={size}
      height={size}
      viewBox="0 0 16 16"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.5"
      strokeLinecap="round"
      strokeLinejoin="round"
      className="flex-none"
    >
      {children}
    </svg>
  );
}

const sectionDrawings: Record<SectionKey, ReactNode> = {
  dashboard: (
    <>
      <rect x="2" y="2" width="5" height="5" rx="1" />
      <rect x="9" y="2" width="5" height="5" rx="1" />
      <rect x="2" y="9" width="5" height="5" rx="1" />
      <rect x="9" y="9" width="5" height="5" rx="1" />
    </>
  ),
  sales: (
    <>
      <path d="M4 1.5h5.5l3 3v10H4z" />
      <path d="M6.5 8h4M6.5 11h4" />
    </>
  ),
  purchases: (
    <>
      <path d="M3 5.5h10l-.8 8.5H3.8z" />
      <path d="M6 5.5v-1a2 2 0 0 1 4 0v1" />
    </>
  ),
  stock: (
    <>
      <path d="M2 5l6-3 6 3v6l-6 3-6-3z" />
      <path d="M2 5l6 3 6-3M8 8v6" />
    </>
  ),
  production: <path d="M2 14V7.5l4 2.5V7.5l4 2.5V3h3.5v11z" />,
  maintenance: (
    <path d="M13.5 4.5a3 3 0 0 1-4 2.8L4 12.8A1.3 1.3 0 0 1 2.2 11l5.5-5.5a3 3 0 0 1 3.8-3.7L9.5 3.8l.5 2.2 2.2.5z" />
  ),
  people: (
    <>
      <circle cx="8" cy="5" r="2.5" />
      <path d="M3 14c0-2.8 2.2-4.5 5-4.5s5 1.7 5 4.5" />
    </>
  ),
  expenses: (
    <>
      <path d="M4 1.5h8v13l-2-1.2-2 1.2-2-1.2-2 1.2z" />
      <path d="M6.5 5.5h3M6.5 8.5h3" />
    </>
  ),
  cash_bank: (
    <>
      <path d="M2 6l6-4 6 4z" />
      <path d="M3.5 6v6M6.5 6v6M9.5 6v6M12.5 6v6M2 14h12" />
    </>
  ),
  reports: <path d="M2 14h12M4.5 14V8M8 14V3M11.5 14v-4" />,
  settings: (
    <>
      <path d="M2 4.5h6M12 4.5h2M2 11.5h2M8 11.5h6" />
      <circle cx="10" cy="4.5" r="1.8" />
      <circle cx="6" cy="11.5" r="1.8" />
    </>
  ),
};

export function SectionIcon({ section }: { section: SectionKey }) {
  return <Icon>{sectionDrawings[section]}</Icon>;
}

export function MenuIcon() {
  return (
    <Icon size={18}>
      <path d="M2 4h12M2 8h12M2 12h12" />
    </Icon>
  );
}

export function CloseIcon() {
  return (
    <Icon size={18}>
      <path d="M3.5 3.5l9 9M12.5 3.5l-9 9" />
    </Icon>
  );
}
