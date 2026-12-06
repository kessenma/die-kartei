// Post dates. The research posts' yml files hold `published` and `updated` as quoted
// strings: "YYYY-MM-DD", or "YYYY-MM" when only the month is known.

const MONTHS = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

function parts(value: string | Date): [number, number, number | undefined] {
  if (value instanceof Date) {
    // YAML turns an unquoted 2026-12-04 into a UTC midnight Date.
    return [value.getUTCFullYear(), value.getUTCMonth() + 1, value.getUTCDate()];
  }
  const m = /^(\d{4})-(\d{2})(?:-(\d{2}))?$/.exec(String(value).trim());
  if (!m) throw new Error(`Post date must be YYYY-MM-DD or YYYY-MM, got "${value}"`);
  return [Number(m[1]), Number(m[2]), m[3] ? Number(m[3]) : undefined];
}

/** "2026-12-04" -> "December 4, 2026"; "2026-07" -> "July 2026". */
export function formatDate(value: string | Date): string {
  const [y, mo, d] = parts(value);
  return d ? `${MONTHS[mo - 1]} ${d}, ${y}` : `${MONTHS[mo - 1]} ${y}`;
}

/** Value for <time datetime> and article:*_time meta: "2026-12-04" or "2026-07". */
export function isoDate(value: string | Date): string {
  const [y, mo, d] = parts(value);
  const mm = String(mo).padStart(2, '0');
  return d ? `${y}-${mm}-${String(d).padStart(2, '0')}` : `${y}-${mm}`;
}
