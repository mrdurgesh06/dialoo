/* HTML rendering for static SEO pages: one layout, semantic markup, all head tags (title, description, canonical, hreflang,
   robots, Open Graph, Twitter, verification, JSON-LD) generated from the page model. No client JavaScript is needed to read a page. */
import { T } from './i18n.mjs';

export const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
/** JSON for a <script type="application/ld+json"> block: "<" escaped so content can never close the script tag. */
export const ldJson = (data) => JSON.stringify(data).replace(/</g, '\\u003c');

/** Site path for a language: '/services/' -> '/hi/services/'. All page paths end with '/'. */
export const langPath = (lang, path) => (lang === 'hi' ? `/hi${path}` : path);
export const abs = (cfg, path) => `${cfg.site}${path}`;
/** Links into the single-page app (hash routes). Hindi pages open the app in Hindi. */
export const appLink = (lang, hashRoute = '/') => `/${lang === 'hi' ? '?lang=hi' : ''}#${hashRoute}`;

export const CSS = `
:root{--blue:#155DFC;--blue2:#0F4FD6;--soft:#EAF1FF;--ink:#101828;--muted:#5B6678;--line:#E2E8F0;--bg:#F5F7FB;--green:#15803D;--r:14px}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}body{margin:0;font:15px/1.6 system-ui,-apple-system,"Segoe UI",Roboto,"Noto Sans Devanagari","Noto Sans",sans-serif;color:var(--ink);background:var(--bg)}
a{color:var(--blue2)}a:focus-visible,button:focus-visible{outline:3px solid #9DBBFF;outline-offset:2px}
.skip{position:absolute;left:-999px;top:8px;background:#fff;padding:8px 12px;border-radius:8px;z-index:9}.skip:focus{left:8px}
.wrap{max-width:1200px;margin:0 auto;padding:0 20px}
header.site{background:#fff;border-bottom:1px solid var(--line);position:sticky;top:0;z-index:5}
header.site .wrap{display:flex;align-items:center;gap:16px;min-height:60px;flex-wrap:wrap}
.logo{display:flex;align-items:center}.logo img{height:32px;width:auto;display:block}
nav.main{display:flex;gap:4px;flex-wrap:wrap;margin-left:auto;align-items:center}
nav.main a{padding:8px 10px;border-radius:10px;text-decoration:none;color:#334155;font-weight:600;font-size:14px}
nav.main a:hover{background:var(--soft);color:var(--blue)}nav.main a[aria-current=page]{color:var(--blue);background:var(--soft)}
nav.main a.btn{background:var(--blue);color:#fff}nav.main a.btn:hover{background:var(--blue2)}
main{padding:20px 0 40px}
.crumbs ol{list-style:none;display:flex;flex-wrap:wrap;gap:6px;padding:0;margin:0 0 12px;font-size:13px;color:var(--muted)}
.crumbs li+li::before{content:"›";margin-right:6px;color:#94A3B8}.crumbs a{color:var(--muted)}
h1{font-size:clamp(24px,4vw,34px);line-height:1.2;margin:4px 0 10px;letter-spacing:-.01em}
h2{font-size:20px;margin:28px 0 10px}h3{font-size:16px;margin:0 0 4px}
.lead{font-size:16.5px;color:#334155;max-width:760px}
.card{background:#fff;border:1px solid var(--line);border-radius:var(--r);padding:16px 18px}
.grid{display:grid;gap:12px;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));padding:0;margin:0;list-style:none}
.tiles{display:grid;gap:10px;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));padding:0;margin:0;list-style:none}
.tile{display:flex;flex-direction:column;align-items:center;gap:6px;text-align:center;background:#fff;border:1px solid var(--line);border-radius:var(--r);padding:14px 8px;text-decoration:none;color:var(--ink);height:100%}
.tile:hover{border-color:#C9DAFF;box-shadow:0 8px 20px rgba(21,93,252,.10)}.tile img{width:56px;height:56px}
.tile b{font-size:14px;line-height:1.3}.tile small{color:var(--green);font-weight:600}.tile small.soon{color:var(--muted);font-weight:500}
.pro{display:flex;flex-direction:column;gap:4px;height:100%}.pro h3 a{text-decoration:none;color:var(--ink)}.pro h3 a:hover{color:var(--blue)}
.meta{color:var(--muted);font-size:13.5px;margin:0}.badge{display:inline-block;background:#EAF8EF;color:var(--green);font-size:12px;font-weight:700;border-radius:999px;padding:2px 9px}
.price{font-weight:700}.facts{display:flex;flex-wrap:wrap;gap:8px;padding:0;margin:10px 0;list-style:none}.facts li{background:#fff;border:1px solid var(--line);border-radius:999px;padding:5px 12px;font-size:13.5px}
.cta{display:inline-flex;align-items:center;gap:8px;background:var(--blue);color:#fff;text-decoration:none;font-weight:700;border-radius:12px;padding:11px 18px;margin:8px 0}
.cta:hover{background:var(--blue2)}.cta.ghost{background:#fff;color:var(--blue);border:1.5px solid #C9DAFF}
table{width:100%;border-collapse:collapse;background:#fff;border:1px solid var(--line);border-radius:var(--r);overflow:hidden}
th,td{text-align:left;padding:10px 12px;border-bottom:1px solid var(--line);font-size:14px}th{background:#F8FAFF;font-weight:700}tr:last-child td{border-bottom:0}
.steps{counter-reset:s;list-style:none;padding:0;margin:0;display:grid;gap:10px}
.steps li{counter-increment:s;background:#fff;border:1px solid var(--line);border-radius:var(--r);padding:12px 14px 12px 56px;position:relative}
.steps li::before{content:counter(s);position:absolute;left:14px;top:12px;width:28px;height:28px;border-radius:50%;background:var(--soft);color:var(--blue);font-weight:800;display:grid;place-items:center}
details{background:#fff;border:1px solid var(--line);border-radius:12px;padding:12px 14px;margin:8px 0}summary{font-weight:700;cursor:pointer}details p{margin:8px 0 0}
.note{font-size:13.5px;color:var(--muted)}.split{display:grid;gap:16px}@media(min-width:900px){.split{grid-template-columns:2fr 1fr}}
.review{border-top:1px solid var(--line);padding:10px 0}.review:first-child{border-top:0}
.legal h2{font-size:18px}.legal li{margin:4px 0}
footer.site{background:#0F1A4A;color:#DCE4FF;padding:28px 0;font-size:14px}footer.site a{color:#fff;text-decoration:none}footer.site a:hover{text-decoration:underline}
footer.site .cols{display:grid;gap:18px;grid-template-columns:repeat(auto-fit,minmax(180px,1fr))}footer.site ul{list-style:none;padding:0;margin:6px 0 0;display:grid;gap:6px}
footer.site h2{font-size:14px;margin:0;color:#fff;text-transform:uppercase;letter-spacing:.06em}footer.site p{color:#AFC0F5;font-size:13px}
@media(max-width:640px){nav.main{margin-left:0;width:100%}nav.main a{padding:6px 8px;font-size:13.5px}}
`.replace(/\n/g, '');


/** Prefixes every selector with a scope class so the static-page CSS can never style the React app that replaces it. */
export function scopeCss(css, scope) {
  let out = ""; let i = 0;
  while (i < css.length) {
    const open = css.indexOf("{", i); if (open < 0) break;
    const head = css.slice(i, open).trim();
    if (head.startsWith("@media")) {
      let depth = 1; let j = open + 1;
      while (j < css.length && depth) { if (css[j] === "{") depth += 1; else if (css[j] === "}") depth -= 1; j += 1; }
      out += `${head}{${scopeCss(css.slice(open + 1, j - 1), scope)}}`; i = j; continue;
    }
    const close = css.indexOf("}", open);
    const sel = head.split(",").map((x) => x.trim()).map((x) => (x === "body" || x === ":root" || x === "html" ? scope : x === "*" ? `${scope} *` : `${scope} ${x}`)).join(",");
    out += `${sel}{${css.slice(open + 1, close)}}`; i = close + 1;
  }
  return out;
}
export const SCOPED_CSS = scopeCss(CSS, ".sp");

function analytics(cfg) {
  if (!cfg.ga4 || !cfg.indexable) return '';
  // Consent Mode v2: storage denied by default (cookieless pings only) until a consent UI calls window.dialooGrantAnalytics().
  return `<script async src="https://www.googletagmanager.com/gtag/js?id=${cfg.ga4}"></script><script>window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments)}gtag('consent','default',{ad_storage:'denied',ad_user_data:'denied',ad_personalization:'denied',analytics_storage:'denied'});gtag('js',new Date());gtag('config','${cfg.ga4}',{anonymize_ip:true});window.dialooGrantAnalytics=function(){gtag('consent','update',{analytics_storage:'granted'})};document.addEventListener('click',function(e){var a=e.target.closest&&e.target.closest('a[data-cta]');if(a)gtag('event',a.getAttribute('data-cta'),{page_location:location.pathname})});</script>`;
}

/** Head tags shared by static pages and the SPA shell. */
export function headTags(cfg, { lang, title, description, path, alternates, robots, ogType = 'website', jsonld = [], image }) {
  const t = T[lang];
  const canonical = abs(cfg, path);
  const indexable = cfg.indexable && robots !== 'noindex';
  const robotsValue = indexable ? 'index, follow, max-image-preview:large, max-snippet:-1' : 'noindex, follow';
  const alt = alternates ? Object.entries(alternates).map(([l, p]) => `<link rel="alternate" hreflang="${T[l].hreflang}" href="${esc(abs(cfg, p))}"/>`).join('')
    + (alternates.en ? `<link rel="alternate" hreflang="x-default" href="${esc(abs(cfg, alternates.en))}"/>` : '') : '';
  const img = image || cfg.brand.ogImage;
  return [
    `<title>${esc(title)}</title>`,
    `<meta name="description" content="${esc(description)}"/>`,
    `<meta name="robots" content="${robotsValue}"/>`,
    `<link rel="canonical" href="${esc(canonical)}"/>`,
    alt,
    `<meta property="og:site_name" content="Dialoo"/><meta property="og:type" content="${ogType}"/><meta property="og:locale" content="${t.locale}"/>`,
    alternates ? Object.keys(alternates).filter((l) => l !== lang).map((l) => `<meta property="og:locale:alternate" content="${T[l].locale}"/>`).join('') : '',
    `<meta property="og:title" content="${esc(title)}"/><meta property="og:description" content="${esc(description)}"/><meta property="og:url" content="${esc(canonical)}"/><meta property="og:image" content="${esc(img)}"/><meta property="og:image:alt" content="Dialoo"/>`,
    `<meta name="twitter:card" content="summary"/><meta name="twitter:title" content="${esc(title)}"/><meta name="twitter:description" content="${esc(description)}"/><meta name="twitter:image" content="${esc(img)}"/>`,
    cfg.verification.google ? `<meta name="google-site-verification" content="${esc(cfg.verification.google)}"/>` : '',
    cfg.verification.bing ? `<meta name="msvalidate.01" content="${esc(cfg.verification.bing)}"/>` : '',
    jsonld.length ? `<script type="application/ld+json">${ldJson({ '@context': 'https://schema.org', '@graph': jsonld })}</script>` : '',
    analytics(cfg),
  ].filter(Boolean).join('');
}

function header(lang, current) {
  const t = T[lang]; const p = (x) => langPath(lang, x);
  const link = (href, label, key) => `<a href="${href}"${current === key ? ' aria-current="page"' : ''}>${esc(label)}</a>`;
  return `<header class="site"><div class="wrap"><a class="logo" href="${lang === 'hi' ? '/hi/' : '/'}" aria-label="Dialoo ${esc(t.home)}"><img src="/dialoo-logo-wide.webp" width="117" height="32" alt="Dialoo"/></a>`
    + `<nav class="main" aria-label="Dialoo">${link(p('/services/'), t.nav.services, 'services')}${link(p('/cities/'), t.nav.cities, 'cities')}${link(p('/how-it-works/'), t.nav.how, 'how')}${link(p('/become-a-partner/'), t.nav.partner, 'partner')}`
    + `<a class="btn" data-cta="open_app" href="${appLink(lang)}">${esc(t.nav.open)}</a></nav></div></header>`;
}

function footer(cfg, lang, switchHref) {
  const t = T[lang].footer; const p = (x) => langPath(lang, x);
  const li = (href, label) => `<li><a href="${href}">${esc(label)}</a></li>`;
  return `<footer class="site"><div class="wrap"><div class="cols">`
    + `<section><h2>${esc(t.company)}</h2><ul>${li(p('/about/'), t.about)}${li(p('/how-it-works/'), t.how)}${li(p('/contact/'), t.contact)}${li(p('/become-a-partner/'), t.partner)}</ul></section>`
    + `<section><h2>${esc(t.customers)}</h2><ul>${li(p('/services/'), t.services)}${li(p('/cities/'), t.cities)}${li(p('/faq/'), t.faq)}${li(p('/help/'), t.help)}</ul></section>`
    + `<section><h2>${esc(t.legal)}</h2><ul>${li(p('/privacy-policy/'), t.privacy)}${li(p('/terms/'), t.terms)}${li(p('/cancellation-refund-policy/'), t.refund)}${li(p('/partner-terms/'), t.partnerTerms)}</ul></section>`
    + `</div><p>${esc(t.owned(cfg.brand.owner, cfg.brand.place))} <a href="mailto:${esc(cfg.brand.email)}">${esc(cfg.brand.email)}</a></p>`
    + (switchHref ? `<p><a href="${switchHref}" hreflang="${lang === 'hi' ? 'en' : 'hi'}" lang="${lang === 'hi' ? 'en' : 'hi'}">${esc(T[lang].other)}</a></p>` : '')
    + `</div></footer>`;
}

export function breadcrumbs(cfg, lang, items) {
  const html = `<nav class="crumbs" aria-label="Breadcrumb"><ol>${items.map((it, i) => (i === items.length - 1
    ? `<li aria-current="page">${esc(it.name)}</li>` : `<li><a href="${it.path}">${esc(it.name)}</a></li>`)).join('')}</ol></nav>`;
  const ld = { '@type': 'BreadcrumbList', itemListElement: items.map((it, i) => ({ '@type': 'ListItem', position: i + 1, name: it.name, item: abs(cfg, it.path) })) };
  return { html, ld };
}

/** Visible page markup (header, main, footer); also embedded as crawlable content in the app shell. */
export function chrome(cfg, { lang, nav, body, alternates }) {
  const switchTo = alternates && Object.entries(alternates).find(([l]) => l !== lang)?.[1];
  return `<a class="skip" href="#main">${esc(T[lang].skip)}</a>${header(lang, nav)}<main id="main"><div class="wrap">${body}</div></main>${footer(cfg, lang, switchTo)}`;
}

/** Full static page document. */
export function page(cfg, model) {
  const { lang } = model;
  return `<!doctype html><html lang="${lang === 'hi' ? 'hi-IN' : 'en-IN'}"><head><meta charset="utf-8"/><meta name="viewport" content="width=device-width,initial-scale=1"/>`
    + `<meta name="theme-color" content="#1455d9"/><link rel="icon" href="/icon-192.png"/><link rel="apple-touch-icon" href="/icon-192.png"/><link rel="manifest" href="/manifest.webmanifest"/>`
    + headTags(cfg, model)
    + `<style>${SCOPED_CSS}</style></head><body class="sp">${chrome(cfg, model)}</body></html>`;
}

/* ---------- schema.org entities (values come only from the catalogue or verified config) ---------- */
export const orgId = (cfg) => `${cfg.site}/#organization`;
export const siteId = (cfg) => `${cfg.site}/#website`;

export function organizationLd(cfg) {
  return {
    '@type': 'Organization', '@id': orgId(cfg), name: 'Dialoo', url: `${cfg.site}/`, logo: { '@type': 'ImageObject', url: cfg.brand.logo, width: 512, height: 512 },
    email: cfg.brand.email,
    description: T.en.siteDescription,
    address: { '@type': 'PostalAddress', addressLocality: cfg.brand.locality, addressRegion: cfg.brand.region, addressCountry: cfg.brand.country },
    parentOrganization: { '@type': 'Organization', name: cfg.brand.owner },
    contactPoint: { '@type': 'ContactPoint', contactType: 'customer support', email: cfg.brand.email, availableLanguage: ['English', 'Hindi'], areaServed: 'IN' },
    ...(cfg.brand.sameAs.length ? { sameAs: cfg.brand.sameAs } : {}),
  };
}
export function websiteLd(cfg) {
  return { '@type': 'WebSite', '@id': siteId(cfg), name: 'Dialoo', url: `${cfg.site}/`, inLanguage: ['en-IN', 'hi-IN'], publisher: { '@id': orgId(cfg) } };
}
export function webPageLd(cfg, { lang, path, title, description, type = 'WebPage', extra = {} }) {
  return { '@type': type, '@id': `${abs(cfg, path)}#webpage`, url: abs(cfg, path), name: title, description, inLanguage: T[lang].hreflang, isPartOf: { '@id': siteId(cfg) }, publisher: { '@id': orgId(cfg) }, ...extra };
}
export function faqLd(cfg, path, qa) {
  return { '@type': 'FAQPage', '@id': `${abs(cfg, path)}#faq`, mainEntity: qa.map(([q, a]) => ({ '@type': 'Question', name: q, acceptedAnswer: { '@type': 'Answer', text: a } })) };
}
export const faqHtml = (title, qa) => `<section aria-labelledby="faq"><h2 id="faq">${esc(title)}</h2>${qa.map(([q, a]) => `<details><summary>${esc(q)}</summary><p>${esc(a)}</p></details>`).join('')}</section>`;
