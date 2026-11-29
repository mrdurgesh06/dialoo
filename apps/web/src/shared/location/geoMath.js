/** Small pure helpers shared by the location store and UI (no React, no browser APIs: unit tested in Node). */
export const LOW_ACCURACY_M = 200;        // GPS fix worse than this is shown as "approximate"
export const SUGGEST_DISTANCE_M = 2000;   // "you are somewhere else" prompt only when this far from the selected location

export const validLatLng = (lat, lng) => Number.isFinite(lat) && Number.isFinite(lng) && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;

export function distanceMeters(a, b) {
  const R = 6371000, rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad, dLng = (b.lng - a.lng) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.min(1, Math.sqrt(h)));
}

export const roundTo = (n, dp) => { const f = 10 ** dp; return Math.round(n * f) / f; };
/** Grid key used to de-duplicate repeated lookups (4 dp ~ 11 m, 3 dp ~ 110 m, 2 dp ~ 1 km). */
export const cellKey = (p, dp = 4) => `${Number(p.lat).toFixed(dp)},${Number(p.lng).toFixed(dp)}`;

/** "Civil Lines, Bareilly" style short line for the header (never invents missing parts). */
export function shortAddress(s) {
  if (!s) return '';
  const parts = [s.locality, s.city].filter((x, i, a) => x && a.indexOf(x) === i);
  if (parts.length) return parts.join(', ');
  if (s.formattedAddress) return String(s.formattedAddress).split(',').slice(0, 2).join(',').trim();
  return s.state || '';
}

/** 'Home' | 'Office' | custom label | 'Current location' | 'Selected location' (text supplied by the caller's t()). */
export function titleFor(s, t) {
  if (!s) return '';
  if (s.label) return s.label;
  if (s.source === 'GPS') return t('Current location', 'मौजूदा लोकेशन');
  if (s.source === 'CITY') return t('City', 'शहर');
  return t('Selected location', 'चुनी हुई लोकेशन');
}

/** Indian mobile -> 10 digits, or null. Same rule as the server (AddressRules.normalizeMobile). */
export function normalizeMobile(raw) {
  if (raw == null) return null;
  let d = String(raw).replace(/\D/g, '');
  if (d.length === 12 && d.startsWith('91')) d = d.slice(2);
  else if (d.length === 11 && d.startsWith('0')) d = d.slice(1);
  return /^[6-9]\d{9}$/.test(d) ? d : null;
}
