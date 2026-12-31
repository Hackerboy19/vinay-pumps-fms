# Screen designs, version 2

The design of the product as a system for many companies, as it stood on
31 December 2026. It carries the eleven factory screens from `design/preview/`
forward, with the company switcher and the new top bar, and adds the screens
the many-company build needs. Use this folder as the reference for layout,
colours and wording when building a screen. `design/preview/` stays as the
copy that was shown to the first owner.

Live design, private to the owner of the project:
https://claude.ai/artifact/EqPQbfiW9y7Y9SiWpnTEZG

## New in version 2

| File | Screen | Task in `docs/04-phases.md` |
| --- | --- | --- |
| `SignIn.dc.html` | Sign in: password, then a one-time code for Owner and Accountant. English and Hindi | Sign-in |
| `ChooseCompany.dc.html` | Choose a company, with the person's role and the company's status | After sign-in, choose the company |
| `Team.dc.html` | Members and roles: invite, change a role, switch a person off, and what each of the seven roles can do | Setup screens |
| `Company.dc.html` | Company profile, status, and the seventeen modules | Setup screens |
| `Payroll.dc.html` | Payroll run for a month, with approval | Mock-ups for the Owner |
| `Console.dc.html` | Seller console: every company, its status, modules and members | Step 3 of the product plan |
| `NewCompany.dc.html` | Seller console: create a company and see what `public.create_company` adds | Step 3 of the product plan |
| `ConsoleMenu.dc.html` | The side menu shared by the two seller console screens | |

## Changed since the preview

| File | Change |
| --- | --- |
| `Sidebar.dc.html` | The company name at the top is now the company switcher, showing the person's role and the company's status. The product name sits at the foot |
| `Topbar.dc.html` | Adds the language button. The account menu now has Members and roles, Company and modules, Switch company and Sign out |
| `Attendance.dc.html` | Tabs for Attendance and Payroll run |
| `Settings.dc.html` | Tabs for Rules and numbering, Company and modules, Members and roles |

The other nine screens are unchanged apart from the shared side menu and top bar.

## What the figures and rules are taken from

- The seven roles, the seventeen modules and the table of what each role can
  do are read from `app.seed_company` in migration `…000012`.
- The five company statuses are the ones in the `companies` table.
- The counts on the new company screen (7 roles, 81 permissions, 34 number
  series and so on) are what `public.create_company` writes.
- The payroll columns follow `payroll_runs` and `payroll_lines`. The sample
  figures add up: basic pay plus overtime less advances is the net pay on
  every line and in the totals row.

## Assumptions to confirm

- "Factory Management System" stands in for the product's name, which is not
  decided.
- A company on "Payment due" keeps working and the Owner sees a reminder.
- Modules are switched by the seller's staff, not by the Owner.
- The seller creates a company with the Owner's phone number or email and the
  Owner then sets a password. `public.create_company` today takes the id of a
  user who already exists.

They are design files, not app code: they open in Claude's design canvas, not
in a browser on their own. All names and figures in them are invented sample
data, except the name of the first company.
