// How to reach the database, read from the environment.
//
// Plain JavaScript on purpose: the web app imports this file, and so does
// scripts/migrate.mjs, which runs during a build before anything is compiled.
//
// Three cases, tried in this order.
//
//   "aws"   Amazon Aurora PostgreSQL connected to the project through Vercel.
//           Vercel sets PGHOST, PGPORT, PGUSER, PGDATABASE, AWS_REGION and
//           AWS_ROLE_ARN. No password is stored anywhere: every new connection
//           signs a short-lived token with the project's own identity. The
//           server's certificate is checked against Amazon's certificates.
//
//   "url"   A connection address in POSTGRES_URL_NON_POOLING (what Vercel sets
//           for a Supabase or Neon database) or DATABASE_URL. Any PostgreSQL.
//
//   null    Nothing is set: there is no database, and the app says so.

/** @typedef {"aws" | "url" | null} DatabaseKind */

/**
 * @param {Record<string, string | undefined>} [env]
 * @returns {DatabaseKind}
 */
export function databaseKind(env = process.env) {
  if (env.PGHOST && env.PGUSER && env.AWS_ROLE_ARN) return "aws";
  if (connectionAddress(env)) return "url";
  return null;
}

/**
 * @param {Record<string, string | undefined>} env
 * @returns {string | undefined}
 */
function connectionAddress(env) {
  return env.POSTGRES_URL_NON_POOLING || env.DATABASE_URL || undefined;
}

/**
 * The address with its "sslmode" read the way PostgreSQL's own tools read it.
 * The driver would otherwise treat "require" as "verify the certificate against
 * the public authorities", which fails for a provider that signs its own.
 * To verify such a provider properly, put its certificate in DATABASE_CA_CERT.
 *
 * @param {string} address
 * @param {boolean} hasOwnCertificate
 * @returns {string}
 */
export function normaliseAddress(address, hasOwnCertificate) {
  const url = new URL(address);
  if (hasOwnCertificate) {
    // The certificate decides; the address must not weaken it.
    url.searchParams.delete("sslmode");
    url.searchParams.delete("uselibpqcompat");
  } else if (url.searchParams.has("sslmode") && !url.searchParams.has("uselibpqcompat")) {
    url.searchParams.set("uselibpqcompat", "true");
  }
  return url.toString();
}

/**
 * Options for a `pg` Client or Pool, or null when no database is connected.
 *
 * @param {Record<string, string | undefined>} [env]
 * @returns {Promise<import("pg").ClientConfig | null>}
 */
export async function clientConfig(env = process.env) {
  const kind = databaseKind(env);

  if (kind === "aws") {
    const { Signer } = await import("@aws-sdk/rds-signer");
    const { awsCredentialsProvider } = await import("@vercel/oidc-aws-credentials-provider");
    const { default: amazonCertificates } = await import("aws-ssl-profiles");

    const host = /** @type {string} */ (env.PGHOST);
    const port = Number(env.PGPORT || 5432);
    const user = /** @type {string} */ (env.PGUSER);
    const region = /** @type {string} */ (env.AWS_REGION);
    const signer = new Signer({
      hostname: host,
      port,
      username: user,
      region,
      credentials: awsCredentialsProvider({
        roleArn: /** @type {string} */ (env.AWS_ROLE_ARN),
        clientConfig: { region },
      }),
    });
    return {
      host,
      port,
      user,
      database: env.PGDATABASE || "postgres",
      password: () => signer.getAuthToken(),
      ssl: { ca: amazonCertificates.ca },
    };
  }

  if (kind === "url") {
    const certificate = env.DATABASE_CA_CERT;
    const address = normaliseAddress(/** @type {string} */ (connectionAddress(env)), Boolean(certificate));
    return certificate
      ? { connectionString: address, ssl: { ca: certificate } }
      : { connectionString: address };
  }

  return null;
}
