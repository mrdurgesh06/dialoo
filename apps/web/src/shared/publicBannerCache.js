const TTL = 5 * 60_000;
const MAX_BYTES = 820_000;
const fields = ['id', 'title', 'subtitle', 'emoji', 'gradient', 'cta_label', 'target_category_slug', 'coupon_code', 'expires_at_utc'];
const artworkOkay = (row) => /^[a-f0-9-]{36}\.(png|webp|jpe?g)$/.test(row?.offline_artwork_version || '') &&
  typeof row.offline_artwork === 'string' && row.offline_artwork.length <= 350_000 &&
  /^data:image\/(png|webp|jpeg);base64,[A-Za-z0-9+/]+=*$/.test(row.offline_artwork);
const presentationFields = ['titleHi', 'subtitleHi', 'ctaHi', 'background', 'textColor', 'buttonColor', 'mode', 'action'];
const key = (language) => `dialoo.public.banners.web.v1.${language === 'hi' ? 'hi' : 'en'}`;

function project(source, keys) {
  return Object.fromEntries(keys.filter((name) => typeof source?.[name] === 'string' ||
    typeof source?.[name] === 'number').map((name) => [name, source[name]]));
}

export function publicBannerText(rows, now = Date.now()) {
  if (!Array.isArray(rows)) return [];
  return rows.filter((row) => row?.id != null && typeof row.title === 'string' &&
    (row.presentation?.mode !== 'IMAGE_ONLY' || artworkOkay(row)) &&
    (row.expires_at_utc == null || Date.parse(row.expires_at_utc) > now))
    .slice(0, 30).map((row) => ({
      ...project(row, fields),
      ...(artworkOkay(row) ? project(row, ['offline_artwork', 'offline_artwork_version']) : {}),
      presentation: { ...project(row.presentation, presentationFields), action: 'NONE' },
    }));
}

export function readPublicBanners(storage, language, now = Date.now()) {
  try {
    const raw = storage.getItem(key(language));
    if (!raw) return [];
    if (raw.length > MAX_BYTES) throw new Error('Oversized cache');
    const data = JSON.parse(raw);
    if (!Number.isFinite(data?.savedAt) || !Array.isArray(data?.rows) ||
        now < data.savedAt || now - data.savedAt > TTL) throw new Error('Expired cache');
    return publicBannerText(data.rows, now);
  } catch {
    try { storage.removeItem(key(language)); } catch { /* optional cache */ }
    return [];
  }
}

export function writePublicBanners(storage, language, rows, now = Date.now()) {
  try {
    const raw = JSON.stringify({ savedAt: now, rows: publicBannerText(rows, now) });
    if (raw.length <= MAX_BYTES) storage.setItem(key(language), raw);
    else storage.removeItem(key(language));
  } catch { /* optional cache */ }
}

export async function collectPublicArtwork(rows, previous, fetchArtwork) {
  const candidates = rows.filter((row) => row.presentation?.publicArtwork === true &&
    (row.desktop_artwork_version || row.mobile_artwork_version)).slice(0, 2);
  const prepared = await Promise.all(candidates.map(async (row) => {
    const variant = row.desktop_artwork_version ? 'desktop' : 'mobile';
    const version = row[`${variant}_artwork_version`];
    const cached = previous.find((item) => item.id === row.id && item.offline_artwork_version === version);
    if (cached && artworkOkay(cached)) return { ...row, offline_artwork: cached.offline_artwork, offline_artwork_version: version };
    try {
      const item = await fetchArtwork(row.id, variant);
      if (item.version === version) return { ...row, offline_artwork: item.data, offline_artwork_version: version };
    } catch { /* Text fallback remains available. */ }
    return row;
  }));
  return rows.map((row) => prepared.find((item) => item.id === row.id) ?? row);
}
