import { connection } from "next/server";

import { checkDatabase } from "@/lib/db/health";

/**
 * GET /api/health
 * Says whether the web app is up and whether its database is connected and
 * loaded. Used after a deploy, and by uptime monitoring later.
 */
export async function GET() {
  // Answer from the running server, never from the build.
  await connection();

  const report = await checkDatabase();
  return Response.json(report, {
    status: report.database === "unreachable" ? 503 : 200,
    headers: { "cache-control": "no-store" },
  });
}
