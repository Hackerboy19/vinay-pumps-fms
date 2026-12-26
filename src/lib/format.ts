/**
 * How figures and dates print on every screen.
 *
 * Figures arrive from the database as decimal strings and are formatted as
 * text, digit by digit. They never pass through a JavaScript number, so no
 * amount can pick up a floating-point error on its way to the screen.
 * Nothing here rounds: a figure with more decimals than its kind allows is a
 * bug upstream, and it throws.
 */

const DECIMAL = /^(-?)(\d+)(?:\.(\d+))?$/;
const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;

/** Decimal places stored for each kind of figure (`app.amount`, `app.qty`, `app.rate`). */
export const MONEY_DECIMALS = 2;
export const QTY_DECIMALS = 3;
export const RATE_DECIMALS = 4;

type Parts = { negative: boolean; whole: string; fraction: string };

function parseDecimal(value: string, maxDecimals: number): Parts {
  const match = DECIMAL.exec(value.trim());
  if (!match) {
    throw new TypeError(`Not a decimal string: "${value}"`);
  }
  const whole = match[2].replace(/^0+(?=\d)/, "");
  const fraction = match[3] ?? "";
  const kept = fraction.slice(0, maxDecimals);
  if (/[1-9]/.test(fraction.slice(maxDecimals))) {
    throw new RangeError(`"${value}" has more than ${maxDecimals} decimal places`);
  }
  const isZero = !/[1-9]/.test(whole + kept);
  return { negative: match[1] === "-" && !isZero, whole, fraction: kept };
}

/** Indian digit grouping: the last three digits, then pairs. 1234567 → 12,34,567 */
export function groupIndian(digits: string): string {
  if (!/^\d+$/.test(digits)) {
    throw new TypeError(`Not a string of digits: "${digits}"`);
  }
  if (digits.length <= 3) return digits;
  const head = digits.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ",");
  return `${head},${digits.slice(-3)}`;
}

/** "1234567" → "₹12,34,567.00". Always two decimals. */
export function formatMoney(value: string): string {
  const { negative, whole, fraction } = parseDecimal(value, MONEY_DECIMALS);
  const sign = negative ? "-" : "";
  return `${sign}₹${groupIndian(whole)}.${fraction.padEnd(MONEY_DECIMALS, "0")}`;
}

/**
 * A quantity with the number of decimals its unit allows:
 * ("12", 0) → "12", ("1250.5", 3) → "1,250.500".
 */
export function formatQty(value: string, unitDecimals: number): string {
  if (!Number.isInteger(unitDecimals) || unitDecimals < 0 || unitDecimals > QTY_DECIMALS) {
    throw new RangeError(`A unit allows 0 to ${QTY_DECIMALS} decimals, not ${unitDecimals}`);
  }
  const { negative, whole, fraction } = parseDecimal(value, unitDecimals);
  const sign = negative ? "-" : "";
  const tail = unitDecimals > 0 ? `.${fraction.padEnd(unitDecimals, "0")}` : "";
  return `${sign}${groupIndian(whole)}${tail}`;
}

/** A rate per unit: at least two decimals, up to four. "125.5" → "₹125.50" */
export function formatRate(value: string): string {
  const { negative, whole, fraction } = parseDecimal(value, RATE_DECIMALS);
  const sign = negative ? "-" : "";
  const trimmed = fraction.replace(/0+$/, "").padEnd(MONEY_DECIMALS, "0");
  return `${sign}₹${groupIndian(whole)}.${trimmed}`;
}

/** A business date from the database, "2026-12-26" → "26-12-2026". */
export function formatDate(isoDate: string): string {
  const match = ISO_DATE.exec(isoDate);
  if (!match) {
    throw new TypeError(`Not a date in YYYY-MM-DD form: "${isoDate}"`);
  }
  const [, year, month, day] = match;
  const check = new Date(Date.UTC(Number(year), Number(month) - 1, Number(day)));
  const real =
    check.getUTCFullYear() === Number(year) &&
    check.getUTCMonth() === Number(month) - 1 &&
    check.getUTCDate() === Number(day);
  if (!real) {
    throw new RangeError(`No such date: "${isoDate}"`);
  }
  return `${day}-${month}-${year}`;
}
