/* Post-build step (runs after `vite build`): writes the static SEO pages into dist/, adds crawlable content and head tags to the
   app shell (dist/index.html), and generates robots.txt, sitemaps, llms.txt, 404.html and the optional IndexNow key file.
   Usage: node seo/build.mjs   (env: see SEO_IMPLEMENTATION.md) */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { loadConfig, PRIVATE_PATHS, SEARCH_CRAWLERS, TRAINING_CRAWLERS } from './config.mjs';
import { loadCatalogue } from './data.mjs';
import { T } from './i18n.mjs';
import { buildModel, buildPages, homeBody, notFoundPage } from './pages.mjs';
import { abs, chrome, headTags, organizationLd, SCOPED_CSS, webPageLd, websiteLd } from './render.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');

export function robotsTxt(cfg) {
  if (!cfg.indexable) {
    return `# ${cfg.env} build: not for search engines\nUser-agent: *\nDisallow: /\n`;
  }
  const rules = [...PRIVATE_PATHS.map((p) => `Disallow: ${p}`), 'Allow: /'].join('\n');
  return [
    '# Dialoo robots.txt (generated at build time by seo/build.mjs).',
    '# robots.txt is not access control: private areas also require sign-in and send noindex.',
    '',
    'User-agent: *', rules, '',
    '# Search engines and AI search / answer engines',
    ...SEARCH_CRAWLERS.map((ua) => `User-agent: ${ua}`), rules, '',
    `# AI model-training crawlers (SEO_AI_TRAINING=${cfg.aiTraining})`,
    ...TRAINING_CRAWLERS.map((ua) => `User-agent: ${ua}`),
    cfg.aiTraining === 'allow' ? rules : 'Disallow: /', '',
    `Sitemap: ${cfg.site}/sitemap.xml`, '',
  ].join('\n');
}

const xmlEsc = (v) => String(v).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
function legalDate(effective) {
  const d = new Date(`${effective} UTC`);
  return Number.isNaN(d.getTime()) ? null : d.toISOString().slice(0, 10);
}

export function sitemaps(cfg, entries) {
  const groups = {};
  for (const e of entries) (groups[e.group] ||= []).push(e);
  const files = {};
  for (const [group, list] of Object.entries(groups)) {
    const urls = list.map((e) => `<url><loc>${xmlEsc(abs(cfg, e.path))}</loc>${e.lastmod ? `<lastmod>${e.lastmod}</lastmod>` : ''}`
      + (e.alternates ? Object.entries(e.alternates).map(([l, p]) => `<xhtml:link rel="alternate" hreflang="${T[l].hreflang}" href="${xmlEsc(abs(cfg, p))}"/>`).join('')
        + (e.alternates.en ? `<xhtml:link rel="alternate" hreflang="x-default" href="${xmlEsc(abs(cfg, e.alternates.en))}"/>` : '') : '')
      + '</url>').join('\n');
    files[`sitemap-${group}.xml`] = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n${urls}\n</urlset>\n`;
  }
  files['sitemap.xml'] = `<?xml version="1.0" encoding="UTF-8"?>\n<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${Object.keys(files).map((f) => `<sitemap><loc>${xmlEsc(`${cfg.site}/${f}`)}</loc></sitemap>`).join('\n')}\n</sitemapindex>\n`;
  return files;
}

export function llmsTxt(cfg, model) {
  const u = (p) => `${cfg.site}${p}`;
  const bookable = model.categories.filter((c) => c.providers.length);
  const lines = [
    '# Dialoo', '',
    `> ${T.en.siteDescription}`, '',
    `Dialoo is a local services marketplace for Tier-2 and Tier-3 cities of India, owned and operated by ${cfg.brand.owner} (${cfg.brand.place}). Customers find, compare and book independent local partners; the partner provides the service and is paid directly by the customer (for example cash or UPI) after the work. Dialoo does not currently collect payment for services. Partners join free during the launch period. The site and app are available in English and Hindi.`,
    '',
    'Booking process: choose a service and location, compare partners (price, rating, reviews, experience), send a booking request, the partner accepts, follow the partner live while they travel, share the Start Code when they arrive, pay the partner the agreed final amount and leave a review.',
    '',
    'This file summarises public information. Prices, partners and availability change; the linked pages are the source of truth.', '',
    '## Key pages',
    `- [Services](${u('/services/')}): all service categories`,
    `- [Cities](${u('/cities/')}): cities with approved partners`,
    `- [How Dialoo works](${u('/how-it-works/')}): the booking process`,
    `- [FAQs](${u('/faq/')}): payments, cancellation, tracking, partners`,
    `- [Become a Dialoo Partner](${u('/become-a-partner/')}): free partner registration`,
    `- [About Dialoo](${u('/about/')})`,
    `- [Contact](${u('/contact/')}): ${cfg.brand.email}`,
    `- [Hindi site](${u('/hi/')})`,
    '',
  ];
  if (bookable.length) {
    lines.push('## Services with approved partners', ...bookable.map((c) => `- [${c.name}](${u(`/services/${c.slug}/`)}): ${c.providers.length} partner(s)${c.minPrice != null ? `, prices from INR ${c.minPrice}` : ''}${c.cities.length ? ` in ${c.cities.map((x) => x.name).join(', ')}` : ''}`), '');
  }
  if (model.cities.length) {
    lines.push('## Cities with approved partners', ...model.cities.map((c) => `- [${c.name}, ${c.state}](${u(`/city/${c.slug}/`)}): ${c.categories.map((x) => x.name).join(', ')}`), '');
  }
  const others = model.categories.filter((c) => !c.providers.length);
  if (others.length) lines.push('## Other service categories (partners joining)', others.map((c) => c.name).join(', '), '');
  lines.push('## Policies',
    `- [Terms of Use](${u('/terms/')})`, `- [Privacy Policy](${u('/privacy-policy/')})`,
    `- [Cancellation and refund policy](${u('/cancellation-refund-policy/')})`, `- [Partner Terms](${u('/partner-terms/')})`, '');
  return lines.join('\n');
}

/** Adds head tags and crawlable content to the app shell. The content sits inside #root, so React replaces it on start. */
export function patchShell(cfg, model, html) {
  const lang = 'en'; const t = T[lang];
  const alternates = { en: '/', hi: '/hi/' };
  const title = `Dialoo: ${t.tagline}`; const description = t.siteDescription;
  const head = headTags(cfg, { lang, path: '/', title, description, alternates,
    jsonld: [organizationLd(cfg), websiteLd(cfg), webPageLd(cfg, { lang, path: '/', title, description })] });
  const content = `<div class="sp">${chrome(cfg, { lang, nav: 'home', alternates, body: homeBody(cfg, model, lang) })}</div>`;
  let out = html
    // idempotent: drop what an earlier run injected
    .replace(/<!--seo:head-->[\s\S]*?<!--\/seo:head-->/, '')
    .replace(/<div id="root"><!--seo:root-->[\s\S]*?<!--\/seo:root--><\/div>/, '<div id="root"></div>')
    .replace(/<title>[\s\S]*?<\/title>/, '')
    .replace(/<meta name="description"[^>]*>/, '')
    .replace('<html lang="en">', '<html lang="en-IN">');
  if (!out.includes('</head>') || !out.includes('<div id="root"></div>')) throw new Error('dist/index.html has an unexpected shape');
  out = out.replace('</head>', `<!--seo:head-->${head}<style>${SCOPED_CSS}</style><!--/seo:head--></head>`).replace('<div id="root"></div>', `<div id="root"><!--seo:root-->${content}<!--/seo:root--></div>`);
  return out;
}

export async function build({ env = process.env, dist = path.join(root, 'dist'), log = console } = {}) {
  const cfg = loadConfig(env);
  if (!fs.existsSync(path.join(dist, 'index.html'))) throw new Error(`run vite build first (${dist}/index.html not found)`);
  const { source, data } = await loadCatalogue(cfg, log);
  const model = buildModel(cfg, data, path.join(root, 'public'));
  const pages = buildPages(cfg, model);

  const seen = new Set();
  for (const p of pages) {
    if (seen.has(p.path)) throw new Error(`duplicate page path ${p.path}`);
    seen.add(p.path);
    if (!p.path.endsWith('/') || p.path === '/') throw new Error(`bad page path ${p.path}`);
    const file = path.join(dist, ...p.path.split('/').filter(Boolean), 'index.html');
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, p.html);
  }
  const shellFile = path.join(dist, 'index.html');
  fs.writeFileSync(shellFile, patchShell(cfg, model, fs.readFileSync(shellFile, 'utf8')));
  fs.writeFileSync(path.join(dist, '404.html'), notFoundPage(cfg));
  fs.writeFileSync(path.join(dist, 'robots.txt'), robotsTxt(cfg));
  fs.writeFileSync(path.join(dist, 'llms.txt'), llmsTxt(cfg, model));

  const legalLastmod = legalDate(cfg.legalEffective);
  // Outside production nothing is indexable, so no sitemap is published.
  for (const f of fs.readdirSync(dist)) if (/^sitemap.*\.xml$/.test(f)) fs.rmSync(path.join(dist, f));
  const entries = !cfg.indexable ? [] : [{ path: '/', group: 'pages', alternates: { en: '/', hi: '/hi/' } },
    ...pages.filter((p) => p.indexable).map((p) => ({ path: p.path, group: p.group, alternates: p.alternates,
      lastmod: /(privacy-policy|terms|partner-terms|cancellation-refund-policy)\/$/.test(p.path) ? legalLastmod : null }))];
  if (entries.length) for (const [name, xml] of Object.entries(sitemaps(cfg, entries))) fs.writeFileSync(path.join(dist, name), xml);
  // Azure Static Web Apps reads its routing config from the root of the built output.
  const swaConfig = path.join(root, 'staticwebapp.config.json');
  if (fs.existsSync(swaConfig)) fs.copyFileSync(swaConfig, path.join(dist, 'staticwebapp.config.json'));
  if (cfg.indexNowKey) fs.writeFileSync(path.join(dist, `${cfg.indexNowKey}.txt`), cfg.indexNowKey);

  const summary = { env: cfg.env, indexable: cfg.indexable, site: cfg.site, source, pages: pages.length, sitemapUrls: entries.length,
    noindexPages: pages.filter((p) => !p.indexable).length };
  log.log(`[seo] ${JSON.stringify(summary)}`);
  return { cfg, model, pages, entries, summary };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  build().catch((error) => { console.error(`[seo] ${error.stack || error.message}`); process.exit(1); });
}
