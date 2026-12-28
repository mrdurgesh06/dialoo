import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';
import { loadConfig } from '../seo/config.mjs';
import { sanitize } from '../seo/data.mjs';
import { buildModel, buildPages, slugify } from '../seo/pages.mjs';
import { build, llmsTxt, robotsTxt, sitemaps } from '../seo/build.mjs';
import { ldJson } from '../seo/render.mjs';
import { applyShellSeo } from '../src/shared/seoShell.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const publicDir = path.join(here, '..', 'public');

// Test-only catalogue shaped like the public API responses, including private fields that must never be published.
const raw = {
  categories: [
    { id: 1, name: 'Electrician', name_hi: 'इलेक्ट्रीशियन', slug: 'electrician', description: 'Wiring and repairs', eta_minutes: 30 },
    { id: 2, name: 'Carpenter', name_hi: 'बढ़ई', slug: 'carpenter', description: 'Furniture work', eta_minutes: 60 },
  ],
  cities: [
    { id: 7, name: 'Townpur', district: 'Townpur', state: 'Uttar Pradesh' },
    { id: 8, name: 'Emptyganj', district: 'Emptyganj', state: 'Uttar Pradesh' },
  ],
  providers: [
    { id: 11, public_id: 'DL-AAA111', business_name: 'Bright Wires', city: 'Townpur', city_id: 7, category_slug: 'electrician', category: 'Electrician', category_hi: 'इलेक्ट्रीशियन',
      price_from: 199, years_experience: 6, verified: true, average_rating: 4.5, review_count: 2, address: '12 Secret Lane', latitude: 28.1, longitude: 78.2, provider_name: 'Private Person', user_id: 99, phone: '9999999999' },
    { id: 12, public_id: 'DL-BBB222', business_name: 'Hidden Test Co', city: 'Townpur', city_id: 7, category_slug: 'electrician', category: 'Electrician', price_from: 99, review_count: 0, average_rating: 0 },
  ],
  services: { electrician: [{ id: 1, name: 'Fan repair', name_hi: 'पंखा मरम्मत', base_price: 150 }], carpenter: [{ id: 2, name: 'Door fixing' }] },
  details: [
    { id: 11, services: [{ id: 1, name: 'Fan repair', price: 149, pricing_type: 'FIXED_PRICE' }], reviews: [{ id: 1, rating: 5, comment: 'Quick work', created_at: '2026-12-01T00:00:00Z' }, { id: 2, rating: 4, comment: '', created_at: '2026-11-01T00:00:00Z' }] },
    { id: 12, services: [{ id: 1, name: 'Fan repair', price: 99 }], reviews: [] },
  ],
};
const prodCfg = () => loadConfig({ SEO_ENV: 'production', SEO_EXCLUDE_PROVIDER_IDS: '12' });
const site = (cfg = prodCfg()) => { const model = buildModel(cfg, sanitize(raw), publicDir); return { cfg, model, pages: buildPages(cfg, model) }; };
const byPath = (pages, p) => pages.find((x) => x.path === p);
const ld = (html) => [...html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)].map((m) => JSON.parse(m[1]));

test('only production builds are indexable; other environments block crawlers', () => {
  assert.equal(loadConfig({}).indexable, false);
  assert.match(robotsTxt(loadConfig({ SEO_ENV: 'staging' })), /User-agent: \*\nDisallow: \/\n/);
  const { pages } = site(loadConfig({ SEO_ENV: 'staging' }));
  assert.ok(pages.every((p) => p.html.includes('content="noindex, follow"')));
});

test('robots.txt allows search and AI search crawlers, keeps training crawlers separate, and points to the sitemap', () => {
  const txt = robotsTxt(prodCfg());
  for (const ua of ['Googlebot', 'Bingbot', 'OAI-SearchBot', 'PerplexityBot']) assert.match(txt, new RegExp(`User-agent: ${ua}\\n`));
  const training = txt.split('# AI model-training crawlers')[1];
  assert.match(training, /User-agent: GPTBot[\s\S]*Disallow: \/\n/);
  assert.match(robotsTxt(loadConfig({ SEO_ENV: 'production', SEO_AI_TRAINING: 'allow' })).split('# AI model-training')[1], /Allow: \//);
  assert.match(txt, /Disallow: \/admin/);
  assert.match(txt, /Sitemap: https:\/\/dialoo\.in\/sitemap\.xml/);
});

test('private partner fields and excluded partners never reach any page', () => {
  const { pages, model } = site();
  const all = pages.map((p) => p.html).join('\n');
  for (const secret of ['12 Secret Lane', 'Private Person', '9999999999', '28.1', 'Hidden Test Co']) assert.ok(!all.includes(secret), secret);
  assert.equal(model.providers.length, 1);
});

test('thin pages are generated but noindex: categories, cities and city services need real partners', () => {
  const { pages } = site();
  assert.equal(byPath(pages, '/services/electrician/').indexable, true);
  assert.equal(byPath(pages, '/services/carpenter/').indexable, false);
  assert.match(byPath(pages, '/services/carpenter/').html, /noindex, follow/);
  assert.ok(byPath(pages, '/city/townpur/electrician/'));
  assert.equal(byPath(pages, '/city/emptyganj/'), undefined);
  assert.equal(byPath(pages, '/city/townpur/carpenter/'), undefined);
});

test('every page has one h1, a self canonical, hreflang pairs and valid JSON-LD that matches visible content', () => {
  const { pages } = site();
  for (const p of pages) {
    assert.equal((p.html.match(/<h1[\s>]/g) || []).length, 1, p.path);
    assert.ok(p.html.includes(`<link rel="canonical" href="https://dialoo.in${p.path}"/>`), p.path);
    assert.ok(p.html.includes('hreflang="x-default"'), p.path);
    for (const block of ld(p.html)) assert.equal(block['@context'], 'https://schema.org');
  }
  const pro = byPath(pages, '/professionals/bright-wires-dl-aaa111/');
  const business = ld(pro.html)[0]['@graph'].find((n) => n['@type'] === 'Electrician');
  assert.deepEqual(business.aggregateRating, { '@type': 'AggregateRating', ratingValue: 4.5, reviewCount: 2, bestRating: 5, worstRating: 1 });
  assert.equal(business.address.streetAddress, undefined);
  assert.match(pro.html, /Rated 4\.5 out of 5 from 2 reviews/);
  assert.match(pro.html, /₹149/);
  const hi = byPath(pages, '/hi/services/electrician/');
  assert.match(hi.html, /<html lang="hi-IN">/);
  assert.match(hi.html, /इलेक्ट्रीशियन सर्विस/);
});

test('no rating markup without genuine reviews', () => {
  const cfg = prodCfg();
  const data = sanitize({ ...raw, details: [{ ...raw.details[0], reviews: [] }] });
  data.providers[0].review_count = 0; data.providers[0].average_rating = 0;
  const pages = buildPages(cfg, buildModel(cfg, data, publicDir));
  assert.ok(pages.every((p) => !p.html.includes('AggregateRating')));
});

test('sitemaps list only indexable pages with absolute URLs and alternates', () => {
  const { cfg, pages } = site();
  const files = sitemaps(cfg, pages.filter((p) => p.indexable).map((p) => ({ path: p.path, group: p.group, alternates: p.alternates })));
  const xml = Object.values(files).join('\n');
  assert.ok(!xml.includes('/services/carpenter/'));
  assert.ok(xml.includes('<loc>https://dialoo.in/services/electrician/</loc>'));
  assert.ok(xml.includes('hreflang="hi-IN" href="https://dialoo.in/hi/services/electrician/"'));
  assert.match(files['sitemap.xml'], /<sitemapindex[\s\S]*sitemap-services\.xml/);
  for (const loc of xml.matchAll(/<loc>([^<]+)<\/loc>/g)) assert.match(loc[1], /^https:\/\/dialoo\.in\//);
});

test('llms.txt describes the business with real links only', () => {
  const { cfg, model } = site();
  const txt = llmsTxt(cfg, model);
  assert.match(txt, /^# Dialoo\n\n> /);
  assert.match(txt, /\[Electrician\]\(https:\/\/dialoo\.in\/services\/electrician\/\): 1 partner\(s\), prices from INR 149 in Townpur/);
});

test('JSON-LD cannot break out of its script tag', () => {
  assert.ok(!ldJson({ x: '</script><script>alert(1)</script>' }).includes('</script>'));
  assert.equal(slugify('Akbarpur (Kanpur Dehat)'), 'akbarpur-kanpur-dehat');
});

test('the build writes pages, patches the app shell and keeps working without catalogue data', async () => {
  const dist = fs.mkdtempSync(path.join(os.tmpdir(), 'dialoo-seo-'));
  fs.writeFileSync(path.join(dist, 'index.html'), '<!doctype html><html lang="en"><head><meta charset="UTF-8"/><meta name="description" content="x"/><title>x</title></head><body><div id="root"></div></body></html>');
  const quiet = { log() {}, warn() {} };
  const { summary } = await build({ env: { SEO_ENV: 'production' }, dist, log: quiet });
  assert.equal(summary.source, 'none');
  const shell = fs.readFileSync(path.join(dist, 'index.html'), 'utf8');
  assert.match(shell, /<link rel="canonical" href="https:\/\/dialoo\.in\/"\/>/);
  assert.match(shell, /<div id="root"><!--seo:root--><div class="sp">[\s\S]*<h1>/);
  assert.equal((shell.match(/<title>/g) || []).length, 1);
  for (const f of ['robots.txt', 'llms.txt', 'sitemap.xml', '404.html', 'staticwebapp.config.json', 'about/index.html', 'hi/index.html', 'privacy-policy/index.html']) assert.ok(fs.existsSync(path.join(dist, f)), f);
  assert.match(fs.readFileSync(path.join(dist, '404.html'), 'utf8'), /noindex/);
  fs.rmSync(dist, { recursive: true, force: true });
});

test('the app shell marks non-home paths noindex, fixes missing trailing slashes and hands over ?lang', () => {
  const run = (url) => {
    const dom = new JSDOM('<!doctype html><head><meta name="robots" content="index, follow"/><link rel="canonical" href="https://dialoo.in/"/><link rel="alternate" hreflang="hi-IN" href="https://dialoo.in/hi/"/></head>', { url });
    const replaced = []; const store = {};
    const loc = { pathname: dom.window.location.pathname, search: dom.window.location.search, hash: dom.window.location.hash, replace: (u) => replaced.push(u) };
    const result = applyShellSeo(loc, dom.window.document, { setItem: (k, v) => { store[k] = v; } }, dom.window.history);
    return { result, replaced, store, doc: dom.window.document, href: dom.window.location.href };
  };
  assert.equal(run('https://dialoo.in/').result, 'home');
  const admin = run('https://dialoo.in/admin');
  assert.equal(admin.result, 'noindex');
  assert.equal(admin.doc.querySelector('meta[name=robots]').content, 'noindex, nofollow');
  assert.equal(admin.doc.querySelector('link[rel=canonical]'), null);
  assert.deepEqual(run('https://dialoo.in/services/electrician?x=1#a').replaced, ['/services/electrician/?x=1#a']);
  const hi = run('https://dialoo.in/?lang=hi#/browse');
  assert.equal(hi.store['dialoo-lang'], 'hi');
  assert.equal(hi.href, 'https://dialoo.in/#/browse');
});

test('pull-request builds are never indexable, even with SEO_ENV=production', () => {
  const cfg = loadConfig({ SEO_ENV: 'production', GITHUB_EVENT_NAME: 'pull_request' });
  assert.equal(cfg.indexable, false);
  assert.equal(cfg.env, 'preview');
  assert.equal(loadConfig({ SEO_ENV: 'production', GITHUB_EVENT_NAME: 'push' }).indexable, true);
});

test('Azure Static Web Apps config: real 404s, /admin served by the app, valid keys only', () => {
  const swa = JSON.parse(fs.readFileSync(path.join(here, '..', 'staticwebapp.config.json'), 'utf8'));
  const allowed = ['$schema', 'routes', 'navigationFallback', 'responseOverrides', 'globalHeaders', 'mimeTypes', 'trailingSlash', 'platform', 'networking', 'forwardingGateway', 'auth'];
  assert.deepEqual(Object.keys(swa).filter((k) => !allowed.includes(k)), []);
  // no catch-all fallback: unknown paths must return 404, not the app shell (soft 404)
  assert.equal(swa.navigationFallback, undefined);
  assert.deepEqual(swa.responseOverrides['404'], { rewrite: '/404.html', statusCode: 404 });
  const rewrites = Object.fromEntries(swa.routes.filter((r) => r.rewrite).map((r) => [r.route, r.rewrite]));
  assert.deepEqual(rewrites, { '/admin': '/index.html', '/admin/*': '/index.html' });
  assert.equal(swa.trailingSlash, 'auto');
  assert.equal(swa.globalHeaders['X-Frame-Options'], 'DENY');
});
