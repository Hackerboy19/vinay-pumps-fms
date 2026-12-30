# Many companies in one database

The system is sold to more than one factory. Every client is a **company**, all
companies share one database, and no company can read, change or even detect
another's data. This document is the contract for that separation. Vinay Pumps
is the first company.

Built on 30 December 2026 (step 1 of the product roadmap).

## 1. The model

| Table | What it holds | Belongs to a company |
| --- | --- | --- |
| `companies` | One row per client: legal name, address, GSTIN, bank details, `status` | It is the company |
| `users` | One row per person who can sign in. No role here | No, shared |
| `company_members` | A person's place in a company: `role_id`, `employee_id`, `is_active` | Yes |
| `company_modules` | Which of the 17 modules are switched on for the company | Yes |
| `platform_staff` | Our own team. A member of no company | No, shared |
| every other table | Business data | Yes: `company_id`, required |

A person can belong to several companies with a different role in each. Roles,
permissions, settings, units, number series, financial years and locked months
are each company's own; nothing is shared.

`companies.status` is `trial`, `active`, `past_due`, `read_only` or `closed`.
The first three work fully. `read_only` allows viewing and export only. `closed`
allows nothing. A company's data is never deleted for non-payment.

## 2. How a request names its company

Every request names its company in the transaction setting `request.headers`,
under the key `x-company-id`. The web app's database module sets it at the
start of each transaction, together with the signed-in user. (Supabase's API
would set the same setting from an HTTP header of that name, which is where
the name comes from.) The database reads it in `app.current_company_id()`,
which returns the company **only if** the signed-in user is an active member
of it, the user is active, and the company is not closed. Otherwise it returns
null, and then every row rule and every permission check fails closed: no
rows, no writes.

So the header is a choice among the companies a person already belongs to. It
is never proof of anything: naming another company, no company, or a value that
is not an id gives nothing.

The company chooser reads `companies` and `company_members` without a header:
their own row rules show a person the companies they belong to.

Stored files are not rows, so no row rule guards them. A file's path starts
with its company id, and the code that serves a file checks that id against
`app.my_company_ids()` first.

## 3. Four layers, each enough to stop a leak by itself

| Layer | What it does | Where |
| --- | --- | --- |
| Row rules | Every rule on a company table requires `company_id = (select app.current_company_id())` before it looks at the role | Migration 0009, section 3 |
| Links | A link between two company tables carries the company: `foreign key (company_id, item_id) references items (company_id, id)`. A row can point only at a row of its own company, whoever writes it | Migration 0009, section 0 |
| Uniqueness | Every uniqueness rule starts with `company_id`. Two companies can both have party `P0001` and bill `INV/26-27/0001` | Migration 0009, section 0 |
| Posting functions | They run with the owner's rights and pass every row rule, so they test the company themselves (section 5) | Each function |

Migration 0009 ends with a self-check. It fails the migration if any table
lacks `company_id`, any link between company tables does not carry it, any
uniqueness rule is not per company, or any row rule does not test it.

## 4. Permissions

`app.can(module, action)` is true only when all four hold:

1. the user is an active member of the request's company;
2. the company's status allows the action (`read_only` allows `view` alone);
3. the module is switched on for the company;
4. the member's role holds the permission.

`app.require(module, action)`, called first in every posting function, raises
the real reason: `NO_ACTIVE_COMPANY`, `COMPANY_READ_ONLY`, `MODULE_OFF` or
`NOT_ALLOWED`.

A company's Owner (admin rights) may edit the company profile and manage its
members. Nobody inside a company can change its `status`, create a company, or
read `platform_staff`.

## 5. Rules for new code

**A new table**

- Call `app.add_stamps('public.new_table')`. It adds `company_id` (filled from
  the request, required) and the unique pair `(company_id, id)`.
- Write links and uniqueness with the company in them:
  `foreign key (company_id, x_id) references x (company_id, id)`,
  `unique (company_id, code)`. If they were written the plain way,
  `select app.company_pass();` converts them.
- Add its row rules with the company test, and the audit trigger.
- End the migration with `select app.self_check();`. It raises if the table
  misses any of the four tests in section 3.

**A posting or cancelling function**

- Read the header with the company test:
  `select … from <documents> where id = p_id and app.in_company(company_id) for update`.
  A document of another company is `NOT_FOUND`.
- From then on take the company from the document, never from the request:
  pass `doc.company_id` to `app.assert_doc_date`, `app.assert_period_open`,
  `app.next_doc_no`, `app.setting_num`, `app.setting_bool` and `app.log_action`,
  and write it on every ledger row.
- A lookup by anything other than an id (a code, a date, a month) names the
  company in its `where`.

**A view**

- `with (security_invoker = true)`, and `company_id` as a column. A signed-in
  user then sees one company; a job running as the service role sees all and
  filters on the column.

**The web app**

- Every request goes through the one database module, which sets the user and
  the company the person chose. No other code opens a connection.
- Never send a company id as a parameter or in a row to say which company to
  act in. `company_id` is filled by the database.
- The browser never reaches the database. If an API is ever put in front of
  it, it exposes `public` only, never the `app` schema.

## 6. Creating a company

`public.create_company(…)` makes the company, its starter data and, if named,
its Owner. Only a platform admin or the service role can call it.

Starter data, written by `app.seed_company`: the seven roles and their
permission matrix, all 17 modules on, 8 units and the MT to KG conversion, 6
payment modes, 10 expense categories, 4 locations, 3 shifts, 16 settings, two
financial years and their 34 number series. All of it can be edited in Settings
afterwards. `supabase/seed.sql` is now empty: the database needs no rows before
the first company.

The caller may pass the new company's id, so a repeated call cannot make a
second company.

## 7. What proves it

| Test | What it shows |
| --- | --- |
| `tests/local/smoke.sql` | Two companies with the same party code, name, GSTIN and item code. Each posts its first bill as `INV/26-27/0001`. The same customer pays CGST + SGST to the Rajasthan company and IGST to the Gujarat one |
| `tests/local/separation.sql` S2 | Company B's Owner sees none of A's rows in any table or any view |
| S3 | B cannot insert into A, point its rows at A's, update, delete, post or cancel A's documents, change its own status, or read the platform team |
| S4 | Naming a company you do not belong to, no company, or a malformed id gives nothing. Platform staff read nothing through the client app |
| S5 | With row rules bypassed (superuser), the links alone still refuse a cross-company row, and the ledger guard refuses a row for another company |
| S6, S7 | A view-only company reads but cannot write; a closed one cannot be entered; a module switched off hides its data for that company only |
| S8 | A switched-off member is locked out. One person is Owner in A and Viewer in B, with the right powers in each |
| S9 | A's locked month, approved payroll and settings do not bind B |
| `tests/local/concurrency.sh` | Twenty bills in each company posted at the same moment: each company's numbers run without a gap or a duplicate |

`tests/local/faults.sh` then breaks the separation on purpose, eight ways, one
at a time: a row rule without the company test, membership not checked, a link
without the company, a code unique across all companies, the company test
removed from posting functions and ledger guards, a view-only company that can
write, a payroll lock that reaches other companies, and a switched-off module
that still works. The tests must fail each time, and they do. It runs in CI,
so the tests cannot quietly stop detecting a leak.

## 8. Left for step 3 (console and onboarding)

Purely additive; nothing built now has to change for them.

- More than one GST registration per company. Today `gstin` and `state_code`
  are on `companies`, one registration each.
- Invitations by email. Today a member is added by a company admin for a user
  that already exists; creating the sign-in is a server-side action.
- Support access for our team: consented, logged, limited to 72 hours.
- Editions (which modules a plan includes) and role templates by industry.
  Today every company gets every module and the same seven roles.
- The seller console screens.

## 9. Where this differs from the system design document

| Design document | As built | Why |
| --- | --- | --- |
| The active company is a claim in the sign-in token | It is a setting of each request, checked against membership every time | Switching company needs no new sign-in token, two tabs can hold two companies, and a stale token cannot outlive a removed membership |
| The database, sign-in and API are Supabase's | The database is Amazon Aurora PostgreSQL; the app has its own sign-in and talks to the database directly from the server | The owner's choice on 30 December 2026 (`06-hosting.md`). The rules in the database are the same on both |
| Rewrite each of the eleven files by hand | Helpers add the company to each table; one pass in migration 0009 converts every link and uniqueness rule and then checks all of them | The same schema, and nothing can be missed: the pass and the self-check read the catalogue, not a list |
| Eleven foundation tables in step 1 | Four: `companies`, `company_members`, `company_modules`, `platform_staff` | The other seven serve the console, which is step 3 |

The twelve migration files were edited in place for this step. That was safe
only because no database had yet been built from them. From the first real
database onwards, the rule holds without exception: never edit an applied
migration, add a new one.
