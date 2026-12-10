// Same rules as the app's StayCore engine: entry and exit days both count,
// max 90 days in any rolling 180-day window.
const DAY = 86400000;
function toDay(iso) { const [y, m, d] = iso.split("-").map(Number); return Date.UTC(y, m - 1, d) / DAY; }
function toISO(day) { return new Date(day * DAY).toISOString().slice(0, 10); }

function presence(trips) {
  const s = new Set();
  for (const t of trips) for (let d = t.entry; d <= t.exit; d++) s.add(d);
  return s;
}
function used(set, day) { let n = 0; for (let d = day - 179; d <= day; d++) if (set.has(d)) n++; return n; }

function status(trips, ref) {
  const set = presence(trips);
  const u = used(set, ref);
  // Longest continuous stay starting on `ref`.
  const sim = new Set(set);
  let stay = 0;
  while (stay < 730) { sim.add(ref + stay); if (used(sim, ref + stay) > 90) break; stay++; }
  let violation = null;
  for (const d of [...set].sort((a, b) => a - b)) if (used(set, d) > 90) { violation = d; break; }
  return { used: u, left: Math.max(0, 90 - u), maxStay: stay, violation };
}

if (typeof module !== "undefined") module.exports = { toDay, toISO, status };
