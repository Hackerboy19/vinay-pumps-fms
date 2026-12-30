import { afterEach, describe, expect, it, vi } from "vitest";

import { clientConfig, databaseKind, normaliseAddress } from "./connection.mjs";
import { checkDatabase, forgetHealth } from "./health";

const aws = {
  PGHOST: "cluster.example.ap-south-1.rds.amazonaws.com",
  PGPORT: "5432",
  PGUSER: "app",
  PGDATABASE: "erp",
  AWS_REGION: "ap-south-1",
  AWS_ROLE_ARN: "arn:aws:iam::000000000000:role/example",
};

describe("which database is connected", () => {
  it("is none when nothing is set", () => {
    expect(databaseKind({})).toBeNull();
  });

  it("is Amazon Aurora when Vercel's AWS variables are set", () => {
    expect(databaseKind(aws)).toBe("aws");
  });

  it("is not Aurora on a host name alone", () => {
    // A test runner or a laptop often has PGHOST and PGUSER set for psql.
    expect(databaseKind({ PGHOST: "localhost", PGUSER: "postgres" })).toBeNull();
  });

  it("is a connection address when one is given", () => {
    expect(databaseKind({ DATABASE_URL: "postgres://u@h/d" })).toBe("url");
    expect(databaseKind({ POSTGRES_URL_NON_POOLING: "postgres://u@h/d" })).toBe("url");
  });

  it("prefers Aurora when both are set", () => {
    expect(databaseKind({ ...aws, DATABASE_URL: "postgres://u@h/d" })).toBe("aws");
  });
});

describe("a connection address", () => {
  it("reads sslmode the way PostgreSQL's own tools do", () => {
    const address = normaliseAddress("postgres://u:p@h:5432/d?sslmode=require", false);
    expect(new URL(address).searchParams.get("uselibpqcompat")).toBe("true");
    expect(new URL(address).searchParams.get("sslmode")).toBe("require");
  });

  it("is left alone when it says nothing about SSL", () => {
    expect(normaliseAddress("postgres://u:p@localhost:5432/d", false)).toBe("postgres://u:p@localhost:5432/d");
  });

  it("cannot weaken a certificate that was supplied", () => {
    const address = normaliseAddress("postgres://u:p@h/d?sslmode=require", true);
    expect(new URL(address).searchParams.has("sslmode")).toBe(false);
  });
});

describe("connection options", () => {
  it("are null with no database", async () => {
    expect(await clientConfig({})).toBeNull();
  });

  it("carry the address, and the certificate when one is supplied", async () => {
    expect(await clientConfig({ DATABASE_URL: "postgres://u@h/d" })).toEqual({
      connectionString: "postgres://u@h/d",
    });
    const verified = await clientConfig({ DATABASE_URL: "postgres://u@h/d?sslmode=require", DATABASE_CA_CERT: "PEM" });
    expect(verified).toEqual({ connectionString: "postgres://u@h/d", ssl: { ca: "PEM" } });
  });

  it("for Aurora hold no password, only a way to sign one, and Amazon's certificates", async () => {
    const config = await clientConfig(aws);
    expect(config).toMatchObject({ host: aws.PGHOST, port: 5432, user: "app", database: "erp" });
    expect(typeof config?.password).toBe("function");
    const ssl = config?.ssl as { ca: string[]; rejectUnauthorized?: boolean };
    expect(ssl.ca.length).toBeGreaterThan(10);
    expect(ssl.rejectUnauthorized).not.toBe(false); // the server's certificate is checked
  });
});

describe("health report", () => {
  afterEach(() => {
    vi.unstubAllEnvs();
    forgetHealth();
  });

  it("says not connected, without error, when there is no database", async () => {
    for (const name of ["PGHOST", "PGUSER", "AWS_ROLE_ARN", "POSTGRES_URL_NON_POOLING", "DATABASE_URL"]) {
      vi.stubEnv(name, "");
    }
    const report = await checkDatabase();
    expect(report).toMatchObject({ app: "ok", database: "not_connected", kind: null, schema: "unknown" });
  });

  it("remembers its answer for half a minute", async () => {
    for (const name of ["PGHOST", "PGUSER", "AWS_ROLE_ARN", "POSTGRES_URL_NON_POOLING", "DATABASE_URL"]) {
      vi.stubEnv(name, "");
    }
    const first = await checkDatabase(1_000_000);
    const second = await checkDatabase(1_000_000 + 29_000);
    const third = await checkDatabase(1_000_000 + 31_000);
    expect(second).toBe(first);
    expect(third).not.toBe(first);
  });
});
