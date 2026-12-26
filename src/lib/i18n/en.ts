/**
 * English wording. This file also defines the shape every other language
 * must follow: a key missing from `hi.ts` is a type error.
 */
export const en = {
  app: {
    company: "Vinay Pumps India",
    tagline: "Factory Management",
    title: "Vinay Pumps Factory Management System",
    description:
      "Sales, purchases, stock, production, attendance and payroll, daily expenses, maintenance, cash and bank.",
  },
  shell: {
    mainMenu: "Main menu",
    openMenu: "Open menu",
    closeMenu: "Close menu",
    language: "Language",
    noData: "No data yet",
    noDataHint: "This build is not connected to the database yet.",
    notBuilt: "This screen is not built yet.",
    plannedIn: "It is planned for",
    notFoundTitle: "Page not found",
    notFoundBody: "This page does not exist. Use the menu to go to a section.",
    backToDashboard: "Go to the Dashboard",
  },
  groups: {
    trade: "Trade",
    factory: "Factory",
    people_money: "People and money",
    control: "Control",
  },
  sections: {
    dashboard: {
      title: "Dashboard",
      summary:
        "Cards for sales, money owed, stock alerts and approvals waiting, each opening its list.",
    },
    sales: {
      title: "Sales",
      summary: "Invoices, with or without GST, customer receipts and dispatch.",
    },
    purchases: {
      title: "Purchases",
      summary: "Supplier bills and payments.",
    },
    stock: {
      title: "Stock",
      summary: "Stock on hand and first-in-first-out lots.",
    },
    production: {
      title: "Production",
      summary: "Production batches: material used and pumps made.",
    },
    maintenance: {
      title: "Maintenance",
      summary: "Machines, the service schedule and repair jobs.",
    },
    people: {
      title: "People",
      summary: "Attendance with shifts, and the monthly payroll run.",
    },
    expenses: {
      title: "Daily Expenses",
      summary: "Day-to-day expenses with quick add, approval and close of day.",
    },
    cash_bank: {
      title: "Cash and Bank",
      summary: "Balances, the book for each account and transfers.",
    },
    reports: {
      title: "Reports",
      summary: "Monthly profit and loss, GST registers, ageing and stock value.",
    },
    settings: {
      title: "Settings",
      summary:
        "Company profile, users and roles, number series, financial years and month locks.",
    },
  },
  phases: {
    0: "Phase 0: Setup",
    1: "Phase 1: Money core",
    2: "Phase 2: Stock and production",
    3: "Phase 3: People and maintenance",
    4: "Phase 4: Reports and hardening",
  },
};

type Shape<T> = { [K in keyof T]: T[K] extends string ? string : Shape<T[K]> };

export type Dictionary = Shape<typeof en>;
