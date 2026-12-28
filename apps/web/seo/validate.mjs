/* Checks a built dist/ folder: every static page parses, has one h1, a self-referencing canonical, reciprocal hreflang,
   parseable JSON-LD, title/description lengths, no broken internal links, and sitemap URLs that exist and are indexable.
   Usage: node seo/validate.mjs [distDir]   exits 1 on errors. */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';

const dist = path.resolve(process.argv[2] || path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'dist'));
const errors = []; const warnings = [];
const walk = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(dir, e.name)) : [path.join(dir, e.name)]));
const files = walk(dist).filter((f) => f.endsWith('index.html') && f !== path.join(dist, 'index.html') && !f.includes(`${path.sep}assets${path.sep}`));
const urlPath = (f) => `/${path.relative(dist, path.dirname(f)).split(path.sep).join('/')}/`;
const exists = (p) => {
  const clean = decodeURIComponent(p.split(/[?#]/)[0]);
  if (clean === '/' || clean === '') return true;
  const target = path.join(dist, ...clean.split('/').filter(Boolean));
  return fs.existsSync(clean.endsWith('/') ? path.join(target, 'index.html') : target);
};

const pages = new Map();
for (const file of files) {
  const p = urlPath(file);
  const doc = new JSDOM(fs.readFileSync(file, 'utf8')).window.document;
  const canonical = doc.querySelector('link[rel=canonical]')?.href || '';
  const robots = doc.querySelector('meta[name=robots]')?.content || '';
  const title = doc.title; const desc = doc.querySelector('meta[name=description]')?.content || '';
  const alts = Object.fromEntries([...doc.querySelectorAll('link[rel=alternate][hreflang]')].map((l) => [l.getAttribute('hreflang'), new URL(l.href).pathname]));
  pages.set(p, { robots, alts });
  if (doc.querySelectorAll('h1').length !== 1) errors.push(`${p}: ${doc.querySelectorAll('h1').length} h1 elements`);
  if (!canonical.endsWith(p)) errors.push(`${p}: canonical ${canonical}`);
  if (!title || title.length > 70) (title ? warnings : errors).push(`${p}: title length ${title.length}`);
  if (!desc || desc.length < 50 || desc.length > 170) (desc ? warnings : errors).push(`${p}: description length ${desc.length}`);
  if (!doc.documentElement.lang) errors.push(`${p}: missing html lang`);
  for (const s of doc.querySelectorAll('script[type="application/ld+json"]')) {
    try { const j = JSON.parse(s.textContent); if (j['@context'] !== 'https://schema.org') errors.push(`${p}: JSON-LD without schema.org context`); } catch (e) { errors.push(`${p}: invalid JSON-LD (${e.message})`); }
  }
  for (const img of doc.querySelectorAll('img')) {
    if (!img.hasAttribute('alt')) errors.push(`${p}: img without alt`);
    if (!img.getAttribute('width') || !img.getAttribute('height')) errors.push(`${p}: img without size (CLS)`);
  }
  for (const a of doc.querySelectorAll('a[href^="/"]')) {
    const href = a.getAttribute('href');
    if (!href.startsWith('/#') && !href.startsWith('/?') && !exists(href)) errors.push(`${p}: broken link ${href}`);
  }
}
// hreflang must be reciprocal
for (const [p, { alts }] of pages) {
  for (const [lang, target] of Object.entries(alts)) {
    if (lang === 'x-default' || target === p || target === '/') continue;
    const other = pages.get(target);
    if (!other) errors.push(`${p}: hreflang ${lang} -> missing ${target}`);
    else if (!Object.values(other.alts).includes(p)) errors.push(`${p}: hreflang ${lang} -> ${target} is not reciprocal`);
  }
}
// sitemap URLs exist and are indexable
const locs = (xml) => [...xml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]);
let sitemapUrls = 0;
if (fs.existsSync(path.join(dist, 'sitemap.xml'))) {
  for (const sm of locs(fs.readFileSync(path.join(dist, 'sitemap.xml'), 'utf8'))) {
    const file = path.join(dist, new URL(sm).pathname);
    if (!fs.existsSync(file)) { errors.push(`sitemap index -> missing ${sm}`); continue; }
    for (const u of locs(fs.readFileSync(file, 'utf8'))) {
      sitemapUrls += 1;
      const p = new URL(u).pathname;
      if (p === '/') continue;
      const page = pages.get(p);
      if (!page) errors.push(`sitemap: ${p} has no page`);
      else if (page.robots.includes('noindex')) errors.push(`sitemap: ${p} is noindex`);
    }
  }
}
const indexable = [...pages.values()].filter((x) => !x.robots.includes('noindex')).length;
console.log(`[seo:validate] ${pages.size} pages (${indexable} indexable), ${sitemapUrls} sitemap URLs, ${errors.length} errors, ${warnings.length} warnings`);
for (const w of warnings) console.log(`  warn  ${w}`);
for (const e of errors) console.log(`  ERROR ${e}`);
process.exit(errors.length ? 1 : 0);
