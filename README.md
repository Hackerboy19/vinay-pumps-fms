# Vinay Pumps Factory Management System

A web system that replaces an 18-sheet Excel workbook for a pump factory:
sales, purchases, stock, production, attendance and payroll, daily expenses,
maintenance, cash and bank. In English and Hindi, on desktop and phone.

It is built to be sold to many factories: every client is a company, all
companies share one database, and none can see another's data
(`docs/07-companies.md`). Vinay Pumps is the first company.

## Status on 30 December 2026

| Part | State |
| --- | --- |
| Database schema (66 tables, guards, audit trail, access rules) | Written and tested on PostgreSQL 16 |
| Many companies in one database | Built and tested with two companies: neither can read, change or post the other's data |
| Posting functions | 2 written and tested: post and cancel a sales invoice. The rest are specified in `docs/01-posting-rules.md`, not written |
| Web app | The frame is built: left menu, top bar, phone menu, English and Hindi. It shows no data yet |
| Screens | Eleven designed as a clickable preview for the owner. None built in the real app yet |
| Server | Not bought yet. See `docs/06-hosting.md` |

The clickable preview runs on sample data:
https://claude.ai/artifact/8yGwh5azpEsG3h1x4Txcor#play-Main

## What is here

| Path | Purpose |
| --- | --- |
| `CLAUDE.md` | The rules read at the start of every working session |
| `supabase/migrations/` | The schema as SQL, in 12 files |
| `supabase/seed.sql` | Empty: a company's starter data is written when the company is created |
| `docs/01-posting-rules.md` | How every document posts to the ledgers, including first-in-first-out stock |
| `docs/02-gst-rules.md` | GST and non-GST bills, tax arithmetic with worked examples, registers |
| `docs/03-acceptance-tests.md` | 60 edge cases and 24 worked scenarios with expected figures |
| `docs/04-phases.md` | The task list, phase by phase |
| `docs/05-decisions.md` | What is settled and what is still open |
| `docs/06-hosting.md` | Where it will run, and how it is backed up |
| `docs/07-companies.md` | How many companies share one database and are kept apart |
| `docs/schema-reference.md` | Every table and column, generated from the database |
| `design/preview/` | The screen designs behind the clickable preview, as reference |
| `src/app/[lang]/` | The web app's pages, one copy per language |
| `src/components/` | The left menu, top bar and other shared parts |
| `src/lib/i18n/` | All wording, in English (`en.ts`) and Hindi (`hi.ts`) |
| `src/lib/format.ts` | How money, quantities and dates print |
| `src/lib/errors.ts` | Turns each database error code into words in both languages |
| `tests/local/` | Scripts that build the database from scratch and test it |

## Branches

- `develop`: work in progress. Every push runs the database checks and the
  web app checks.
- `main`: what has been reviewed and released.

## Running the web app

With Node.js 22 installed:

```bash
npm ci          # install the exact versions in package-lock.json
npm run dev     # http://localhost:3000, which opens /en or /hi
```

Before a push:

```bash
npm run lint && npm run typecheck && npm test && npm run build
```

## Running the database checks

With PostgreSQL 15 or later installed:

```bash
PGUSER=postgres ./tests/local/run.sh
PGUSER=postgres ./tests/local/concurrency.sh
PGUSER=postgres ./tests/local/faults.sh
```

The first builds a fresh database from the migrations, creates two companies
and runs the smoke test and the separation tests. The second posts twenty
invoices in each company at the same moment and checks that each company's
numbers run without a gap. The third breaks the separation of companies on
purpose, eight ways, and checks that the tests fail every time.

## Compliance note

The GST, labour and payment rules in this system are design guardrails. They
are not legal or tax advice. The company's chartered accountant confirms rates,
HSN codes and how each rule applies before go-live.
