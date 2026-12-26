import { describe, expect, it } from "vitest";

import { formatDate, formatMoney, formatQty, formatRate, groupIndian } from "./format";

describe("groupIndian", () => {
  it("groups the last three digits, then pairs", () => {
    expect(groupIndian("0")).toBe("0");
    expect(groupIndian("999")).toBe("999");
    expect(groupIndian("1000")).toBe("1,000");
    expect(groupIndian("12345")).toBe("12,345");
    expect(groupIndian("100000")).toBe("1,00,000");
    expect(groupIndian("1234567")).toBe("12,34,567");
    expect(groupIndian("123456789012")).toBe("1,23,45,67,89,012");
  });

  it("refuses anything that is not digits", () => {
    expect(() => groupIndian("12.5")).toThrow(TypeError);
    expect(() => groupIndian("")).toThrow(TypeError);
  });
});

describe("formatMoney", () => {
  it("prints the rupee sign, Indian grouping and two decimals", () => {
    expect(formatMoney("1234567")).toBe("₹12,34,567.00");
    expect(formatMoney("1234567.5")).toBe("₹12,34,567.50");
    expect(formatMoney("108750.00")).toBe("₹1,08,750.00");
    expect(formatMoney("0")).toBe("₹0.00");
    expect(formatMoney("0.05")).toBe("₹0.05");
  });

  it("keeps every digit of the largest amount the database can hold", () => {
    expect(formatMoney("999999999999.99")).toBe("₹9,99,99,99,99,999.99");
  });

  it("is exact where floating point is not", () => {
    // 0.1 + 0.2 is 0.30000000000000004 as a number. As text it never drifts.
    expect(formatMoney("0.30")).toBe("₹0.30");
    expect(formatMoney("9007199254740993.01")).toBe("₹9,00,71,99,25,47,40,993.01");
  });

  it("puts the minus sign before the rupee sign, and never prints minus zero", () => {
    expect(formatMoney("-6500")).toBe("-₹6,500.00");
    expect(formatMoney("-0.00")).toBe("₹0.00");
  });

  it("drops leading zeros", () => {
    expect(formatMoney("000120.5")).toBe("₹120.50");
  });

  it("throws instead of rounding", () => {
    expect(() => formatMoney("10.005")).toThrow(RangeError);
    expect(formatMoney("10.5000")).toBe("₹10.50");
  });

  it("refuses anything that is not a plain decimal", () => {
    for (const bad of ["", "abc", "1,000", "1e3", "12.", ".5", "₹10", "NaN"]) {
      expect(() => formatMoney(bad)).toThrow(TypeError);
    }
  });
});

describe("formatQty", () => {
  it("prints the decimals the unit allows", () => {
    expect(formatQty("12", 0)).toBe("12");
    expect(formatQty("12.000", 0)).toBe("12");
    expect(formatQty("1250.5", 3)).toBe("1,250.500");
    expect(formatQty("-2.25", 2)).toBe("-2.25");
  });

  it("throws when the figure has more decimals than the unit allows", () => {
    expect(() => formatQty("12.5", 0)).toThrow(RangeError);
  });

  it("refuses a unit with more than three decimals", () => {
    expect(() => formatQty("1", 4)).toThrow(RangeError);
  });
});

describe("formatRate", () => {
  it("prints two to four decimals", () => {
    expect(formatRate("125")).toBe("₹125.00");
    expect(formatRate("125.5")).toBe("₹125.50");
    expect(formatRate("125.1250")).toBe("₹125.125");
    expect(formatRate("1250.1234")).toBe("₹1,250.1234");
  });

  it("throws past four decimals", () => {
    expect(() => formatRate("1.00001")).toThrow(RangeError);
  });
});

describe("formatDate", () => {
  it("prints day, month, year", () => {
    expect(formatDate("2026-12-26")).toBe("26-12-2026");
    expect(formatDate("2027-04-01")).toBe("01-04-2027");
    expect(formatDate("2028-02-29")).toBe("29-02-2028");
  });

  it("refuses dates that do not exist or are not plain dates", () => {
    expect(() => formatDate("2027-02-29")).toThrow(RangeError);
    expect(() => formatDate("2026-13-01")).toThrow(RangeError);
    expect(() => formatDate("26-12-2026")).toThrow(TypeError);
    expect(() => formatDate("2026-12-26T10:00:00Z")).toThrow(TypeError);
  });
});
