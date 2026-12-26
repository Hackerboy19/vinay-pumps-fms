# Hosting

Decided on 26 December 2026. **Nothing on this page is built yet**: the server
has not been bought.

## What runs where

One Hostinger VPS runs everything.

| Item | Choice | Why |
| --- | --- | --- |
| Plan | KVM 2: 2 CPU cores, 8 GB RAM, 100 GB disk | Self-hosted Supabase needs at least 2 cores and 4 GB RAM; 8 GB is its recommended size |
| Location | Mumbai | Closest to the users. It cannot be changed later without wiping the server |
| System | Ubuntu 24.04 with Docker | Long-term support release, Docker already installed |
| Database, sign-in, API | Self-hosted Supabase, run with Docker Compose | Keeps the tested PostgreSQL schema, row-level security and sign-in as built |
| Web app | The Next.js app, as a container on the same server | One place to run and back up |
| HTTPS | A reverse proxy in front of both, with automatic certificates | No plain HTTP |

Not used: Hostinger's Business web hosting (it offers only MySQL) and Supabase's
cloud (a monthly charge in US dollars; the owner prefers everything at Hostinger).

## Rules for the server

- The Hostinger firewall allows SSH, HTTP and HTTPS only.
- SSH by key only.
- The database port and the Supabase dashboard are never open to the internet.
- Secrets (database password, JWT secret, API keys, mail password) live in a
  `.env` file on the server. They are never committed and never pasted into chat.
- Migrations are applied in order from `supabase/migrations/`. An applied
  migration is never edited.

## Backups

Self-hosted Supabase has no managed backups, so these are ours to run.

1. Hostinger's weekly VPS backup, switched on at setup.
2. A nightly `pg_dump` of the database, kept for 14 days on the server.
3. The same dump copied off the server each night.
4. A restore tried once in Phase 0 and again before go-live.

A backup that has never been restored is not counted as a backup.

## What self-hosting costs us

We keep the server healthy ourselves: system and image updates, disk space,
certificate renewal, and the backups above. Budget about an hour a month.

## Still open

| Question | Needed by |
| --- | --- |
| The domain or subdomain for the app | Server setup |
| Where the off-server copy of the nightly dump goes | Server setup |
| How sign-in codes and password resets are sent (email service or SMS) | Sign-in screen |
| Whose Hostinger account holds the server at go-live. A VPS cannot be moved between accounts | Before buying |
