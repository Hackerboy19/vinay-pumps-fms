# Hosting

Decided on 30 December 2026: **the web app runs on Vercel and the database is
Amazon Aurora PostgreSQL, created through Vercel.** This replaces the plan of
26 December (one Hostinger server running self-hosted Supabase), which was
never built.

## Where things stand

| Part | State on 30 December 2026 |
| --- | --- |
| Web app | Vercel project `vinay-pumps-fms`, team `hackerboy19's projects`. It deploys the `main` branch as production and every other branch as a preview |
| Database | **Not created yet.** Vercel refused a third free Supabase database (the account already holds the two that Supabase allows), and the owner chose Amazon AWS instead. Creating it needs the owner: an AWS account and AWS's terms |
| Loading the tables | Automatic during a production build (`scripts/migrate.mjs`). Tested end to end on a local PostgreSQL server, **not yet on Aurora** |
| Health check | `/api/health` says whether a database is connected and loaded |
| Sign-in | Not built. Aurora is a database only, so sign-in is built in the app (see below) |

## What runs where

| Item | Choice | Why |
| --- | --- | --- |
| Web app | Vercel, project `vinay-pumps-fms` | Already where the owner deploys. A push to `main` goes live; a failed build leaves the previous version live |
| Database | Amazon Aurora PostgreSQL, from Vercel's Storage page (provider "AWS") | It is real PostgreSQL, so every table, rule and function runs unchanged. It must be **Aurora PostgreSQL**. The other two AWS choices on that page, Aurora DSQL and DynamoDB, are different databases and cannot hold this schema |
| Region | Mumbai (`ap-south-1`) if the list offers it, otherwise the nearest | Closest to the users |
| Password | None. Vercel gives the project an identity; each connection signs a short-lived token with it | Nothing to leak, nothing to rotate |
| Sign-in, files | Built with the app | See "What choosing AWS changes" |

One database belongs to one app. The existing Supabase database named
`vinay-pumps-fms` on the same Vercel team belongs to another app
(`forge-erp-cloud`) and is never connected to this project.

## How the app reaches the database

`src/lib/db/connection.mjs` reads the environment and picks one of three cases.

| Case | Variables | Set by |
| --- | --- | --- |
| Amazon Aurora | `PGHOST`, `PGPORT`, `PGUSER`, `PGDATABASE`, `AWS_REGION`, `AWS_ROLE_ARN` | Vercel, when the AWS database is connected to the project |
| An address | `POSTGRES_URL_NON_POOLING` or `DATABASE_URL`, and optionally `DATABASE_CA_CERT` | Vercel for a Supabase or Neon database; by hand for a server of our own |
| No database | none of them | The app runs and `/api/health` says `not_connected` |

For Aurora the server's certificate is checked against Amazon's certificates
(package `aws-ssl-profiles`). For an address, the `sslmode` in it is read the
way PostgreSQL's own tools read it; put the provider's certificate in
`DATABASE_CA_CERT` to have the server verified as well.

## How the database is loaded

`vercel.json` makes Vercel run `scripts/migrate.mjs` before `next build`.

1. No database connected: it says so and the build goes on.
2. A preview build: it leaves the database alone. **Only a production build
   changes the database.**
3. It takes a lock, so two builds cannot run it at once.
4. It refuses a database that already holds tables these files did not create,
   and writes nothing to it.
5. On a plain PostgreSQL server it applies `supabase/platform/plain_postgres.sql`
   first: the three roles and the `auth` schema that Supabase would bring.
6. It refuses if a migration that was already applied has been edited, or if
   the database is ahead of the code.
7. It applies each new file in its own transaction and records it in
   `supabase_migrations.schema_migrations`.

A build whose migration fails does not go live, so the app is never ahead of
its tables. `tests/local/deploy.sh` runs this script against a local server in
CI: it builds an empty database, runs the smoke and separation tests on the
result, and checks points 4 and 6.

## What choosing AWS changes

Supabase would have given three things: the database, sign-in, and an API in
front of the database. Aurora gives the database.

| Part | On Aurora |
| --- | --- |
| Tables, row rules, posting functions | Unchanged. The tests have always run on plain PostgreSQL, and now run in the mode where the server grants nothing by default, which is Aurora's |
| API | None is needed. The web app talks to the database from the server only: it opens a transaction, becomes the `authenticated` role, and sets two settings, the signed-in user and the company. One module will do this for every request |
| Sign-in | To be built in the app: accounts, passwords, one-time codes, sessions. This is the next piece of work and it is larger than it would have been on Supabase |
| Files (bill PDFs, attachments) | A file store chosen when they are built: Amazon S3 or Vercel Blob |

Nothing ties the schema to AWS. The same files load on Supabase, with either of
its default-grant settings; CI proves both.

## Costs, as published

Check these before relying on them; they are the providers' figures, not ours.

- AWS through Vercel: a free plan for new AWS customers with 100 US dollars of
  credit, valid for six months. After that, AWS bills its usual rates, directly.
  [Vercel's announcement](https://vercel.com/changelog/aws-databases-now-available-on-the-vercel-marketplace),
  [Aurora PostgreSQL on the Vercel Marketplace](https://vercel.com/marketplace/aws/aws-apg).
- Vercel: the team is on the Hobby plan, which Vercel allows for personal,
  non-commercial use only. A paid plan is needed before a paying client uses
  the system.

## Rules

- No password, key or connection address is ever committed or pasted into chat.
- Only a production build changes the database. Nobody edits it by hand.
- An applied migration is never edited. The deploy script refuses if one was.
- The database user the app connects as is used for nothing else.

## Backups

To settle when the database exists, and before any real figures are entered:

1. How long Aurora keeps its automatic backups, and set it on purpose.
2. A copy outside AWS, on a schedule.
3. A restore tried once.

A backup that has never been restored is not counted as a backup.

## An AWS Amplify app also exists (seen 31 December 2026)

The owner created an AWS Amplify app for this repository on 30 December 2026.
What it is, read from AWS on 31 December 2026:

| | |
| --- | --- |
| App | `vinay-pumps-fms`, region `ap-south-1` (Mumbai) |
| Source | This repository. `main` deploys to `production` on every push; every other branch deploys to `preview` on a push or a pull request |
| Web build | `npm ci`, then `npx @aws-amplifygen3/adapter-nextjs` |
| Backend | Managed PostgreSQL with sign-in and an API at `https://vinay-pumps-fms.backend.amplify.app`. Status ready |
| Database files | Amplify reads SQL from a `migrations/` folder at the top of the repository. There is none, so it has loaded nothing |
| Deployments | One, of `main` at `12a9003`, succeeded |

So every push now builds the web app twice, on Vercel and on Amplify. Neither
has the 66 tables. Using the Amplify backend as the database needs three
things first, none of them done:

1. User ids there are `text` in `auth."user"`; ours are `uuid` in `auth.users`.
2. The files must be in `migrations/`, which Amplify applies itself;
   `scripts/migrate.mjs` does not run in an Amplify build.
3. A test that the `x-company-id` request header reaches SQL through
   Amplify's API. The separation of companies depends on it.

Which of the two hosts and which database to keep is the owner's decision and
is not made yet.

## Still open

| Question | Needed by |
| --- | --- |
| Aurora through Vercel, or the Amplify backend that already exists: which one is the database (the owner) | Now |
| Vercel, Amplify or both for the web app: today every push builds on both | Now |
| Whether the database user Vercel provides may create roles and schemas, which the first load needs | The first production build after the database is connected |
| How sign-in is built on AWS: the library, and how one-time codes are sent | Sign-in screen |
| A paid Vercel plan | Before a paying client uses it |
| The domain for the app | Before go-live |
| Backups, as above | Before real data |
