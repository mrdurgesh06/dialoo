/* Post-deploy: tell IndexNow engines (Bing, Yandex, Seznam, Naver...) about the URLs in the live sitemap.
   Run only after the production site is deployed and https://<site>/<INDEXNOW_KEY>.txt is reachable:
     SEO_ENV=production INDEXNOW_KEY=... npm run seo:indexnow            (all sitemap URLs)
     SEO_ENV=production INDEXNOW_KEY=... npm run seo:indexnow -- <url> ... (only these URLs)
   Add --dry-run to print what would be sent. */
import { loadConfig } from './config.mjs';

const cfg = loadConfig();
const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
if (!cfg.indexable) { console.error('[indexnow] refusing to run: SEO_ENV is not production'); process.exit(1); }
if (!cfg.indexNowKey) { console.error('[indexnow] INDEXNOW_KEY is not set (8-128 letters, digits or dashes)'); process.exit(1); }

async function text(url) {
  const res = await fetch(url, { signal: AbortSignal.timeout(30000) });
  if (!res.ok) throw new Error(`${url}: HTTP ${res.status}`);
  return res.text();
}
const locs = (xml) => [...xml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1].replace(/&amp;/g, '&'));

let urls = args.filter((a) => /^https:\/\//.test(a));
if (!urls.length) {
  for (const sitemap of locs(await text(`${cfg.site}/sitemap.xml`))) urls.push(...locs(await text(sitemap)));
}
urls = [...new Set(urls)].filter((u) => new URL(u).host === cfg.host);
const key = (await text(`${cfg.site}/${cfg.indexNowKey}.txt`)).trim();
if (key !== cfg.indexNowKey) throw new Error('the key file on the site does not match INDEXNOW_KEY');

const body = { host: cfg.host, key: cfg.indexNowKey, keyLocation: `${cfg.site}/${cfg.indexNowKey}.txt`, urlList: urls.slice(0, 10000) };
if (dryRun) { console.log(JSON.stringify({ ...body, key: '(set)' }, null, 2)); process.exit(0); }
const res = await fetch('https://api.indexnow.org/indexnow', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=utf-8' }, body: JSON.stringify(body) });
console.log(`[indexnow] submitted ${body.urlList.length} URLs: HTTP ${res.status}`);
if (res.status >= 400) process.exit(1);
