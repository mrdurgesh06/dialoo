/* Central SEO configuration for the Dialoo web build. Every environment-specific value comes from environment variables;
   nothing here is a placeholder ID. Only SEO_ENV=production produces indexable output. */
import { CONTACT, EFFECTIVE } from '../src/features/legal/termsContent.js';

const list = (value) => String(value || '').split(',').map((s) => s.trim()).filter(Boolean);
const int = (value, fallback) => { const n = Number.parseInt(value, 10); return Number.isFinite(n) && n >= 0 ? n : fallback; };
const match = (value, pattern) => (value && pattern.test(value) ? value : '');

export function loadConfig(env = process.env) {
  const site = String(env.SEO_SITE_URL || 'https://dialoo.in').replace(/\/+$/, '');
  const requested = String(env.SEO_ENV || 'development').toLowerCase();
  // Pull-request builds (for example Azure Static Web Apps preview sites) are never indexable, whatever SEO_ENV says.
  const seoEnv = requested === 'production' && env.GITHUB_EVENT_NAME === 'pull_request' ? 'preview' : requested;
  return {
    site,
    host: new URL(site).host,
    env: seoEnv,
    indexable: seoEnv === 'production',
    buildTime: env.SEO_BUILD_TIME || new Date().toISOString(),
    brand: {
      name: 'Dialoo',
      owner: CONTACT.owner,
      email: CONTACT.email,
      place: CONTACT.place,
      locality: 'Sahaswan',
      region: 'Uttar Pradesh',
      country: 'IN',
      logo: `${site}/icon-512.png`,
      ogImage: env.SEO_OG_IMAGE ? new URL(env.SEO_OG_IMAGE, site).href : `${site}/icon-512.png`,
      // official profiles only (comma separated URLs); empty means no sameAs is emitted
      sameAs: list(env.SEO_SAME_AS).filter((url) => /^https:\/\//.test(url)),
    },
    legalEffective: EFFECTIVE,
    // where catalogue data comes from at build time (read-only public endpoints)
    apiBase: String(env.SEO_API_BASE_URL || env.VITE_API_BASE_URL || '').replace(/\/+$/, ''),
    dataFile: env.SEO_DATA_FILE || '',
    // strict mode fails the build when live data cannot be loaded (use on the production build if you prefer a failed deploy to a smaller sitemap)
    requireData: env.SEO_REQUIRE_DATA === 'true',
    // thin-content / doorway protection: a page is indexable only with this many real approved partners behind it
    thresholds: {
      service: int(env.SEO_SERVICE_MIN_PARTNERS, 1),
      city: int(env.SEO_CITY_MIN_PARTNERS, 1),
      cityService: int(env.SEO_CITY_SERVICE_MIN_PARTNERS, 1),
    },
    excludeProviderIds: new Set(list(env.SEO_EXCLUDE_PROVIDER_IDS).map(Number).filter(Number.isFinite)),
    // AI search crawlers are always allowed in production; AI model-training crawlers follow this switch
    aiTraining: env.SEO_AI_TRAINING === 'allow' ? 'allow' : 'disallow',
    verification: {
      google: match(env.SEO_GOOGLE_SITE_VERIFICATION, /^[\w-]{10,100}$/),
      bing: match(env.SEO_BING_SITE_VERIFICATION, /^[A-F0-9]{32}$/i),
    },
    ga4: match(env.SEO_GA4_ID, /^G-[A-Z0-9]{4,20}$/),
    indexNowKey: match(env.INDEXNOW_KEY, /^[a-zA-Z0-9-]{8,128}$/),
    langs: ['en', 'hi'],
  };
}

/* Search and answer engines: allowed to crawl public pages in production. */
export const SEARCH_CRAWLERS = [
  'Googlebot', 'Bingbot', 'DuckDuckBot', 'Applebot', 'YandexBot',
  'OAI-SearchBot', 'ChatGPT-User', 'PerplexityBot', 'Perplexity-User', 'Claude-SearchBot', 'Claude-User',
];
/* Crawlers that collect content for AI model training; governed separately by SEO_AI_TRAINING. */
export const TRAINING_CRAWLERS = [
  'GPTBot', 'Google-Extended', 'Applebot-Extended', 'ClaudeBot', 'anthropic-ai', 'CCBot', 'Bytespider', 'meta-externalagent', 'cohere-ai',
];
/* Paths that must never be crawled (also protected by authentication; robots.txt is not a security control). */
export const PRIVATE_PATHS = ['/admin', '/api/'];
