// Dates, spans and names behind the start page's statistics: plain functions, checked by tools/zen-stats-check.mjs.

// real page visits: no frames, no downloads, no pages that only passed you on
export const AT_VISITS = `FROM moz_historyvisits v JOIN moz_places h ON h.id = v.place_id JOIN moz_origins o ON o.id = h.origin_id
  WHERE h.hidden = 0 AND v.visit_type NOT IN (4, 7, 8) AND o.prefix IN ('https://', 'http://')`;

export const PERIODS = { Today: 1, Week: 7, Month: 30 };

// midnight of `days` days ago, by the calendar (a day can have 23 or 25 hours)
export function daysBack(days, now = Date.now()) {
  const d = new Date(now);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() - days).getTime();
}
export function dayKey(time) {
  const d = new Date(time);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

// a period and the one before it, cut off at the same time of day: half a Thursday is compared with half a Wednesday
export function spanOf(period, now = Date.now()) {
  const days = PERIODS[period] ?? 7, from = daysBack(days - 1, now), beforeFrom = daysBack(2 * days - 1, now);
  const d = new Date(now);
  const beforeTo = new Date(d.getFullYear(), d.getMonth(), d.getDate() - days, d.getHours(), d.getMinutes(), d.getSeconds()).getTime();
  return { from, to: now + 1000, beforeFrom, beforeTo };
}

// www.youtube.com -> youtube.com; an address without a public domain (localhost, 192.168.1.2) stays as it is
export function domainOf(host, base) {
  const name = String(host || "").replace(/^\./, "").toLowerCase();
  if (!name) return "";
  try { return base(name); } catch { return name.replace(/^www\./, ""); }
}
