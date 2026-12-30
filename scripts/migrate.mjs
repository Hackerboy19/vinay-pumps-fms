// Brings the database up to date with supabase/migrations/.
//
// Runs before `next build` on Vercel (see vercel.json), so the app never goes
// live ahead of its tables. It changes the database only for a production
// build; a preview build leaves it alone. Outside Vercel, set MIGRATE=1.
//
//   node scripts/migrate.mjs
//
// What it does, in order:
//   1. No database connected: says so and ends without error.
//   2. Takes a lock, so two builds cannot run it at the same time.
//   3. Refuses a database that already holds tables these files did not
//      make, before writing anything to it.
//   4. On a plain PostgreSQL server (Amazon Aurora), applies
//      supabase/platform/plain_postgres.sql, which provides what Supabase
//      would. On Supabase it skips this.
//   5. Refuses if a file that was already applied has been edited since, or if
//      the database has a migration this code does not have.
//   6. Applies each new file in its own transaction, in name order, and
//      records it. A file either applies whole or not at all.
//
// It never prints a connection address, a password or a token.

import { createHash } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

import pg from "pg";

import { clientConfig, databaseKind } from "../src/lib/db/connection.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const migrationsDir = process.env.MIGRATIONS_DIR || join(root, "supabase", "migrations");
const platformFile = join(root, "supabase", "platform", "plain_postgres.sql");

const say = (text) => console.log(`[database] ${text}`);
const fail = (text) => {
  console.error(`[database] STOPPED: ${text}`);
  process.exit(1);
};
const normal = (sql) => sql.replace(/\r\n/g, "\n");
const short = (sql) => createHash("sha256").update(normal(sql)).digest("hex").slice(0, 12);

function localFiles() {
  return readdirSync(migrationsDir)
    .filter((name) => /^\d+_.+\.sql$/.test(name))
    .sort()
    .map((file) => {
      const [, version, name] = /^(\d+)_(.+)\.sql$/.exec(file);
      return { file, version, name, sql: normal(readFileSync(join(migrationsDir, file), "utf8")) };
    });
}

async function main() {
  const kind = databaseKind();
  if (!kind) {
    say("no database is connected to this project; nothing to do");
    return;
  }
  const onVercel = Boolean(process.env.VERCEL);
  if (process.env.MIGRATE !== "1" && !(onVercel && process.env.VERCEL_ENV === "production")) {
    say(
      onVercel
        ? `this is a ${process.env.VERCEL_ENV} build; only a production build changes the database`
        : "not a production build on Vercel; set MIGRATE=1 to run here",
    );
    return;
  }

  const files = localFiles();
  if (files.length === 0) fail(`no migration files found in ${migrationsDir}`);

  const client = new pg.Client({ ...(await clientConfig()), connectionTimeoutMillis: 20_000 });
  try {
    await client.connect();
  } catch (error) {
    fail(`could not connect (${kind}): ${error.code || error.name}: ${error.message}`);
  }

  try {
    // One run at a time. The lock ends with the connection.
    await client.query("select pg_advisory_lock(hashtext('factory-erp:migrate'))");

    // 3. A database that is not ours. Checked before anything is written.
    const known = new Set(files.map((f) => f.version));
    const hasLog = (
      await client.query("select to_regclass('supabase_migrations.schema_migrations') is not null as yes")
    ).rows[0].yes;
    const recorded = hasLog
      ? (await client.query("select version, name, statements from supabase_migrations.schema_migrations")).rows
      : [];
    const done = new Map(recorded.map((row) => [row.version, row]));
    const ours = [...done.keys()].filter((version) => known.has(version));
    const tables = Number(
      (await client.query("select count(*) from pg_tables where schemaname = 'public'")).rows[0].count,
    );
    if (ours.length === 0 && tables > 0) {
      fail(
        `this database already holds ${tables} tables that these migrations did not create. ` +
          "It belongs to something else and is left untouched. Connect an empty database.",
      );
    }

    // 4. Platform.
    const platform = await client.query(`
      select exists (select from pg_namespace where nspname = 'auth') as has_auth,
             coalesce((select obj_description(oid, 'pg_namespace')
                       from pg_namespace where nspname = 'auth'), '') as note`);
    const { has_auth: hasAuth, note } = platform.rows[0];
    const plain = !hasAuth || note.startsWith("plain-postgres platform");
    if (plain) {
      await client.query("begin");
      await client.query(normal(readFileSync(platformFile, "utf8")));
      await client.query("commit");
      say("plain PostgreSQL server: platform file applied");
    } else {
      say("Supabase server: its own roles and auth schema are used");
    }

    // Bookkeeping, in the table the Supabase tools use, so they agree with us.
    await client.query(`
      create schema if not exists supabase_migrations;
      create table if not exists supabase_migrations.schema_migrations (
        version    text primary key,
        statements text[],
        name       text
      )`);

    // 5. History must match.
    const ahead = [...done.keys()].filter((version) => !known.has(version));
    if (ahead.length > 0) {
      fail(`the database has migrations this code does not have: ${ahead.join(", ")}`);
    }
    for (const f of files) {
      const row = done.get(f.version);
      const applied = row?.statements?.[0];
      if (applied && normal(applied) !== f.sql) {
        fail(
          `${f.file} was changed after it was applied (applied ${short(applied)}, now ${short(f.sql)}). ` +
            "An applied migration is never edited: put the change in a new file.",
        );
      }
    }
    const pending = files.filter((f) => !done.has(f.version));
    const gap = files.find((f) => !done.has(f.version) && files.some((g) => g.version > f.version && done.has(g.version)));
    if (gap) fail(`${gap.file} is older than migrations already applied; rename it to come last`);

    // 6. Apply.
    for (const f of pending) {
      const started = Date.now();
      try {
        await client.query("begin");
        await client.query(f.sql);
        await client.query(
          "insert into supabase_migrations.schema_migrations (version, name, statements) values ($1, $2, $3)",
          [f.version, f.name, [f.sql]],
        );
        await client.query("commit");
      } catch (error) {
        await client.query("rollback").catch(() => {});
        const where = error.where ? `\n${String(error.where).split("\n").slice(0, 3).join("\n")}` : "";
        fail(`${f.file} failed and was rolled back: ${error.message}${where}`);
      }
      say(`applied ${f.file} (${((Date.now() - started) / 1000).toFixed(1)}s)`);
    }

    // Tell Supabase's API to read the new shape. Harmless anywhere else.
    await client.query("notify pgrst, 'reload schema'");

    const count = (await client.query("select count(*) from pg_tables where schemaname = 'public'")).rows[0].count;
    say(
      pending.length === 0
        ? `already up to date: ${files.length} migrations, ${count} tables`
        : `up to date: ${pending.length} applied now, ${files.length} in all, ${count} tables`,
    );
  } finally {
    await client.end().catch(() => {});
  }
}

main().catch((error) => fail(`${error.code || error.name}: ${error.message}`));
