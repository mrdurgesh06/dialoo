/* Loads the public catalogue used to build SEO pages: categories, services, active cities and approved partners.
   Only public, read-only endpoints are called. Private partner fields (street address, coordinates, personal name, user id)
   are dropped here so they can never reach a generated page, sitemap or llms.txt. */
import fs from 'node:fs';

const PROVIDER_FIELDS = ['id', 'public_id', 'business_name', 'description', 'city', 'city_id', 'category_id', 'category', 'category_hi', 'category_slug',
  'eta_minutes', 'price_from', 'years_experience', 'verified', 'available_now', 'average_rating', 'review_count', 'completed_jobs_count',
  'emergency_available', 'languages'];
const pick = (row, fields) => Object.fromEntries(fields.filter((f) => row[f] !== undefined).map((f) => [f, row[f]]));

async function getJson(base, path, { attempts = 3, timeoutMs = 45000 } = {}) {
  let last;
  for (let i = 0; i < attempts; i += 1) {
    try {
      const res = await fetch(`${base}${path}`, { headers: { Accept: 'application/json', 'Accept-Language': 'en' }, signal: AbortSignal.timeout(timeoutMs) });
      if (!res.ok) throw new Error(`${path}: HTTP ${res.status}`);
      return await res.json();
    } catch (error) {
      last = error;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 3000 * (i + 1)));
    }
  }
  throw last;
}

async function mapLimit(items, limit, fn) {
  const out = new Array(items.length); let next = 0;
  await Promise.all(Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (next < items.length) { const i = next++; out[i] = await fn(items[i], i); }
  }));
  return out;
}

export async function fetchCatalogue(base) {
  // the API can be asleep on a free plan: the first call gets a long timeout
  const categories = await getJson(base, '/categories', { attempts: 4, timeoutMs: 90000 });
  const cities = await getJson(base, '/cities');
  const providers = [];
  for (let page = 0; page < 40; page += 1) {
    const rows = await getJson(base, `/providers?size=50&page=${page}&sort=best`);
    providers.push(...rows);
    if (rows.length < 50) break;
  }
  const services = {};
  await mapLimit(categories, 4, async (c) => { services[c.slug] = await getJson(base, `/categories/${encodeURIComponent(c.slug)}/services`).catch(() => []); });
  const details = await mapLimit(providers, 4, (p) => getJson(base, `/providers/${p.id}`).catch(() => null));
  return { categories, cities, providers, services, details };
}

/** Normalised, privacy-safe catalogue. */
export function sanitize(raw) {
  const details = new Map((raw.details || []).filter(Boolean).map((d) => [Number(d.id), d]));
  const providers = (raw.providers || []).map((p) => {
    const d = details.get(Number(p.id)) || {};
    return {
      ...pick({ ...p, ...d }, PROVIDER_FIELDS),
      id: Number(p.id),
      services: (d.services || []).map((s) => pick(s, ['id', 'name', 'name_hi', 'price', 'duration_minutes', 'pricing_type', 'unit_label'])),
      // published reviews only (the API returns PUBLISHED ones); no reviewer identity is exposed by the API
      reviews: (d.reviews || []).map((r) => pick(r, ['id', 'rating', 'comment', 'provider_response', 'created_at'])),
    };
  });
  return {
    categories: (raw.categories || []).map((c) => pick(c, ['id', 'name', 'name_hi', 'slug', 'description', 'description_hi', 'eta_minutes', 'display_order'])),
    cities: (raw.cities || []).map((c) => pick(c, ['id', 'name', 'district', 'state'])),
    services: Object.fromEntries(Object.entries(raw.services || {}).map(([slug, rows]) =>
      [slug, (rows || []).map((s) => pick(s, ['id', 'name', 'name_hi', 'slug', 'description', 'description_hi', 'duration_minutes']))])),
    providers,
  };
}

/** Returns { source, data } where data is null when no catalogue is available. */
export async function loadCatalogue(cfg, log = console) {
  if (cfg.dataFile) {
    return { source: `file ${cfg.dataFile}`, data: sanitize(JSON.parse(fs.readFileSync(cfg.dataFile, 'utf8'))) };
  }
  if (!cfg.apiBase || /localhost|127\.0\.0\.1/.test(cfg.apiBase)) {
    log.warn('[seo] no public API configured (SEO_API_BASE_URL / VITE_API_BASE_URL); building static pages only');
    return { source: 'none', data: null };
  }
  try {
    return { source: cfg.apiBase, data: sanitize(await fetchCatalogue(cfg.apiBase)) };
  } catch (error) {
    if (cfg.requireData) throw error;
    log.warn(`[seo] catalogue unavailable (${error.message}); building static pages only`);
    return { source: 'none', data: null };
  }
}
