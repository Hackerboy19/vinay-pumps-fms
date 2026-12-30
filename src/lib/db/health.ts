import { Client } from "pg";

import { clientConfig, databaseKind } from "./connection.mjs";

/**
 * What /api/health reports. Nothing here is secret: no address, no name, no
 * error text. The detail of a failure goes to the server log only.
 */
export type HealthReport = {
  /** The web app answered. */
  app: "ok";
  /** not_connected: no database is connected to this deployment. */
  database: "connected" | "not_connected" | "unreachable";
  /** aws: Amazon Aurora through Vercel. url: a connection address. */
  kind: "aws" | "url" | null;
  /** ready: our tables are there. empty: connected, but the tables are not loaded. */
  schema: "ready" | "empty" | "unknown";
  tables: number | null;
  migrations: number | null;
  checked_at: string;
};

const keepFor = 30_000; // one real check per 30 seconds per server, however often it is asked
let last: { at: number; report: HealthReport } | undefined;

export async function checkDatabase(now: number = Date.now()): Promise<HealthReport> {
  if (last && now - last.at < keepFor) return last.report;

  const kind = databaseKind();
  const report: HealthReport = {
    app: "ok",
    database: "not_connected",
    kind,
    schema: "unknown",
    tables: null,
    migrations: null,
    checked_at: new Date(now).toISOString(),
  };

  if (kind) {
    const config = await clientConfig();
    const client = new Client({
      ...config,
      connectionTimeoutMillis: 5_000,
      statement_timeout: 5_000,
      query_timeout: 6_000,
    });
    try {
      await client.connect();
      const { rows } = await client.query(`
        select (select count(*) from pg_tables where schemaname = 'public')::int as tables,
               to_regclass('public.companies') is not null                      as has_companies,
               to_regclass('supabase_migrations.schema_migrations') is not null as has_log`);
      report.database = "connected";
      report.tables = rows[0].tables;
      report.schema = rows[0].has_companies ? "ready" : "empty";
      if (rows[0].has_log) {
        const log = await client.query("select count(*)::int as n from supabase_migrations.schema_migrations");
        report.migrations = log.rows[0].n;
      }
    } catch (error) {
      report.database = "unreachable";
      console.error("[health] database check failed:", error);
    } finally {
      await client.end().catch(() => {});
    }
  }

  last = { at: now, report };
  return report;
}

/** For tests: forget the remembered answer. */
export function forgetHealth(): void {
  last = undefined;
}
