import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { describe, expect, it } from "vitest";

import { errorCode, errorMessages, explainError } from "./errors";
import { locales } from "./i18n/config";

const migrations = join(process.cwd(), "supabase", "migrations");

/** Every code a migration can raise, read from the SQL itself. */
function codesInDatabase(): string[] {
  const codes = new Set<string>();
  for (const file of readdirSync(migrations)) {
    if (!file.endsWith(".sql")) continue;
    const sql = readFileSync(join(migrations, file), "utf8");
    for (const match of sql.matchAll(/raise exception '([A-Z][A-Z0-9_]*):/g)) {
      codes.add(match[1]);
    }
  }
  return [...codes].sort();
}

// SELF_CHECK is raised only while a migration is being applied, never to a person.
const neverShown = new Set(["SELF_CHECK"]);

describe("error messages", () => {
  it("finds the codes in the migrations", () => {
    expect(codesInDatabase().length).toBeGreaterThan(20);
  });

  it("has words for every code the database can raise", () => {
    const missing = codesInDatabase().filter(
      (code) => !neverShown.has(code) && !Object.hasOwn(errorMessages, code),
    );
    expect(missing).toEqual([]);
  });

  it("has no words for a code the database never raises", () => {
    const raised = new Set(codesInDatabase());
    const unused = Object.keys(errorMessages).filter((code) => !raised.has(code));
    expect(unused).toEqual([]);
  });

  it("has every message in every language", () => {
    for (const [code, message] of Object.entries(errorMessages)) {
      for (const locale of locales) {
        expect(message[locale], `${code} in ${locale}`).toMatch(/\S/);
      }
    }
  });

  it("writes Hindi in Devanagari", () => {
    for (const [code, message] of Object.entries(errorMessages)) {
      expect(message.hi, code).toMatch(/[\u0900-\u097F]/);
    }
  });
});

describe("errorCode", () => {
  it("reads the code from the start of the message", () => {
    expect(errorCode("PERIOD_LOCKED: 2026-11-30 is in a locked month")).toBe("PERIOD_LOCKED");
    expect(errorCode({ message: "NOT_ALLOWED: post on sales" })).toBe("NOT_ALLOWED");
    expect(errorCode(new Error("CREDIT_LIMIT: balance 1 plus this bill 2 exceeds the limit 3"))).toBe(
      "CREDIT_LIMIT",
    );
  });

  it("returns null when there is no code", () => {
    expect(errorCode("duplicate key value violates unique constraint")).toBeNull();
    expect(errorCode("error: PERIOD_LOCKED: later in the text")).toBeNull();
    expect(errorCode(undefined)).toBeNull();
    expect(errorCode({ message: 42 })).toBeNull();
  });
});

describe("explainError", () => {
  it("gives the message for a known code in the asked language", () => {
    const raw = "PERIOD_LOCKED: 2026-11-30 is in a locked month";
    expect(explainError(raw, "en")).toEqual({
      code: "PERIOD_LOCKED",
      message: errorMessages.PERIOD_LOCKED.en,
    });
    expect(explainError(raw, "hi").message).toBe(errorMessages.PERIOD_LOCKED.hi);
  });

  it("never passes the database's own words through", () => {
    const leaks = [
      'duplicate key value violates unique constraint "sales_invoices_pkey"',
      "NEW_UNKNOWN_CODE: relation public.secret_table does not exist",
      "CREDIT_LIMIT: balance 950000.00 plus this bill 80000.00 exceeds the limit 1000000.00",
    ];
    for (const raw of leaks) {
      for (const locale of locales) {
        const { message } = explainError(raw, locale);
        expect(message).not.toContain("constraint");
        expect(message).not.toContain("secret_table");
        expect(message).not.toContain("950000");
      }
    }
  });

  it("gives the general message for an unknown code, and still reports the code", () => {
    const result = explainError("NEW_UNKNOWN_CODE: something", "en");
    expect(result.code).toBe("NEW_UNKNOWN_CODE");
    expect(result.message).toMatch(/nothing was saved/);
  });

  it("is not fooled by names that every object has", () => {
    expect(explainError("TO_STRING: x", "en").message).toMatch(/nothing was saved/);
    expect(explainError("constructor: x", "en").code).toBeNull();
  });
});
