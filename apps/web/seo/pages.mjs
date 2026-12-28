/* Builds every static SEO page from the catalogue. Eligibility rules (config.thresholds, excluded partners) decide which pages are
   indexable; the rest are still generated for visitors but marked noindex and left out of the sitemap. Nothing is invented: when a
   value is missing from the catalogue, the sentence or schema property that would show it is omitted. */
import fs from 'node:fs';
import { TABS } from '../src/features/legal/termsContent.js';
import { T } from './i18n.mjs';
import { abs, appLink, breadcrumbs, esc, faqHtml, faqLd, langPath, organizationLd, orgId, page, webPageLd, websiteLd } from './render.mjs';

export function slugify(value) {
  return String(value || '').normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
    .replace(/&/g, ' and ').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 80);
}
const num = (v) => (v == null || v === '' || !Number.isFinite(Number(v)) ? null : Number(v));
const rupees = (v) => (num(v) == null ? null : Number(v).toLocaleString('en-IN', { maximumFractionDigits: 2 }));
const iconAlias = { 'barber-mens-salon': 'barber' };
const SCHEMA_TYPE = {
  electrician: 'Electrician', plumber: 'Plumber', painter: 'HousePainter', locksmith: 'Locksmith', 'car-repair': 'AutoRepair',
  'bike-repair': 'MotorcycleRepair', 'ac-appliance-repair': 'HVACBusiness', 'beauty-parlour': 'BeautySalon', 'barber-mens-salon': 'HairSalon',
  laundry: 'DryCleaningOrLaundry', 'packers-movers': 'MovingCompany', 'tyre-shop': 'TireShop', 'car-wash': 'AutoWash',
};

/** Turns the sanitised catalogue into page models with slugs and eligibility. */
export function buildModel(cfg, data, publicDir) {
  const empty = { categories: [], cities: [], providers: [], services: {} };
  const d = data || empty;
  const iconFor = (slug) => {
    const name = iconAlias[slug] || slug;
    return publicDir && fs.existsSync(`${publicDir}/service-icons/${name}.webp`) ? `/service-icons/${name}.webp` : null;
  };
  const cityById = new Map();
  const usedCity = new Set();
  for (const c of d.cities) {
    let slug = slugify(c.name);
    if (usedCity.has(slug)) slug = slugify(`${c.name} ${c.district}`);
    usedCity.add(slug);
    cityById.set(Number(c.id), { ...c, slug, providers: [] });
  }
  const providers = d.providers
    .filter((p) => !cfg.excludeProviderIds.has(p.id) && p.business_name && p.category_slug)
    .map((p) => ({
      ...p,
      slug: `${slugify(p.business_name) || 'partner'}-${slugify(p.public_id || String(p.id))}`,
      city: cityById.get(Number(p.city_id)) || null,
      cityName: cityById.get(Number(p.city_id))?.name || p.city || '',
      minPrice: [num(p.price_from), ...p.services.map((s) => num(s.price))].filter((v) => v != null && v > 0).reduce((a, b) => Math.min(a, b), Infinity),
    }))
    .map((p) => ({ ...p, minPrice: Number.isFinite(p.minPrice) ? p.minPrice : null, indexable: p.services.length > 0 }));
  for (const p of providers) p.city?.providers.push(p);
  const categories = d.categories.map((c) => {
    const ps = providers.filter((p) => p.category_slug === c.slug);
    const prices = ps.map((p) => p.minPrice).filter((v) => v != null);
    return {
      ...c, icon: iconFor(c.slug), providers: ps, services: d.services[c.slug] || [],
      minPrice: prices.length ? Math.min(...prices) : null,
      cities: [...new Map(ps.filter((p) => p.city).map((p) => [p.city.slug, p.city])).values()],
      indexable: ps.length >= Math.max(1, cfg.thresholds.service) || (cfg.thresholds.service === 0 && (d.services[c.slug] || []).length > 0),
    };
  });
  const catBySlug = new Map(categories.map((c) => [c.slug, c]));
  const cities = [...cityById.values()].filter((c) => c.providers.length > 0).map((c) => ({
    ...c,
    indexable: c.providers.length >= Math.max(1, cfg.thresholds.city),
    categories: [...new Set(c.providers.map((p) => p.category_slug))].map((s) => catBySlug.get(s)).filter(Boolean),
  }));
  const combos = cities.flatMap((city) => city.categories.map((cat) => {
    const ps = city.providers.filter((p) => p.category_slug === cat.slug);
    const prices = ps.map((p) => p.minPrice).filter((v) => v != null);
    return { city, cat, providers: ps, minPrice: prices.length ? Math.min(...prices) : null, indexable: ps.length >= Math.max(1, cfg.thresholds.cityService) };
  }));
  const coverage = [...cityById.values()].filter((c) => c.providers.length === 0);
  return { categories, catBySlug, cities, combos, providers, coverage, hasData: !!data };
}

/* ---------- shared fragments ---------- */
const catName = (lang, c) => (lang === 'hi' && c.name_hi ? c.name_hi : c.name);
const catDesc = (lang, c) => (lang === 'hi' && c.description_hi ? c.description_hi : c.description);
const svcName = (lang, s) => (lang === 'hi' && s.name_hi ? s.name_hi : s.name);
const P = {
  services: '/services/', service: (s) => `/services/${s}/`, cities: '/cities/', city: (c) => `/city/${c}/`,
  cityService: (c, s) => `/city/${c}/${s}/`, pro: (p) => `/professionals/${p}/`,
};
const alts = (path) => ({ en: langPath('en', path), hi: langPath('hi', path) });

function proCard(lang, p) {
  const t = T[lang].pro; const href = langPath(lang, P.pro(p.slug));
  const facts = [
    p.verified ? `<span class="badge">${esc(t.verified)}</span>` : '',
    num(p.review_count) > 0 ? `★ ${esc(Number(p.average_rating).toFixed(1))} (${esc(p.review_count)})` : '',
    num(p.years_experience) > 0 ? esc(t.experience(Number(p.years_experience))) : '',
  ].filter(Boolean).join(' · ');
  return `<li class="card pro"><h3><a href="${href}">${esc(p.business_name)}</a></h3><p class="meta">${esc(catName(lang, { name: p.category, name_hi: p.category_hi }))}${p.cityName ? ` · ${esc(p.cityName)}` : ''}</p>`
    + (facts ? `<p class="meta">${facts}</p>` : '')
    + (p.minPrice != null ? `<p class="price">₹${esc(rupees(p.minPrice))}+</p>` : '')
    + `<p><a data-cta="book_partner" href="${appLink(lang, `/provider/${p.id}`)}">${esc(T[lang].cta.book)}</a> · <a href="${href}">${esc(T[lang].cta.profile)}</a></p></li>`;
}
function itemListLd(cfg, path, name, items) {
  return { '@type': 'ItemList', '@id': `${abs(cfg, path)}#list`, name, numberOfItems: items.length,
    itemListElement: items.map((it, i) => ({ '@type': 'ListItem', position: i + 1, url: abs(cfg, it.path), name: it.name })) };
}
function catTile(lang, c, link = true) {
  const t = T[lang].services;
  const inner = `${c.icon ? `<img src="${c.icon}" width="56" height="56" alt="" loading="lazy" decoding="async"/>` : ''}<b>${esc(catName(lang, c))}</b>`
    + (c.providers.length ? `<small>${esc(t.partners(c.providers.length))}</small>` : `<small class="soon">${esc(t.noPartners)}</small>`);
  return `<li>${link ? `<a class="tile" href="${langPath(lang, P.service(c.slug))}">${inner}</a>` : `<span class="tile">${inner}</span>`}</li>`;
}
function bookingSteps(lang) {
  return `<ol class="steps">${T[lang].how.steps.map(([h, p]) => `<li><h3>${esc(h)}</h3><p>${esc(p)}</p></li>`).join('')}</ol>`;
}
function serviceTable(lang, services, priced) {
  const u = T[lang].pro.unit;
  const unit = (s) => (s.pricing_type === 'UNIT_BASED' ? u.UNIT_BASED(s.unit_label) : u[s.pricing_type] || '');
  return `<table><tbody>${services.map((s) => `<tr><td>${esc(svcName(lang, s))}</td>${priced ? `<td class="price">${num(s.price) != null ? `₹${esc(rupees(s.price))}${unit(s) ? ` <span class="note">${esc(unit(s))}</span>` : ''}` : ''}</td>` : ''}</tr>`).join('')}</tbody></table>`;
}

/* ---------- page builders: each returns { path, lang, html, indexable, group } ---------- */
function make(cfg, lang, path, { title, description, nav, body, jsonld = [], robots, ogType, group, crumbs, alternates, pageType, pageExtra }) {
  const bc = crumbs ? breadcrumbs(cfg, lang, crumbs) : null;
  const indexable = robots !== 'noindex';
  const html = page(cfg, {
    lang, path, title, description, nav, alternates, robots, ogType,
    body: (bc ? bc.html : '') + body,
    jsonld: [organizationLd(cfg), websiteLd(cfg), webPageLd(cfg, { lang, path, title, description, type: pageType, extra: { ...(bc ? { breadcrumb: { '@id': `${abs(cfg, path)}#breadcrumb` } } : {}), ...pageExtra } }),
      ...(bc ? [{ ...bc.ld, '@id': `${abs(cfg, path)}#breadcrumb` }] : []), ...jsonld],
  });
  return { path, lang, html, indexable, group, alternates };
}
const home = (lang) => ({ name: T[lang].home, path: lang === 'hi' ? '/hi/' : '/' });

export function homeBody(cfg, model, lang) {
  const t = T[lang]; const bookable = model.categories.filter((c) => c.providers.length);
  return `<section><h1>${esc(lang === 'hi' ? t.tagline : `Dialoo: ${t.tagline.toLowerCase()}`)}</h1><p class="lead">${esc(t.rootIntro)}</p>`
    + `<a class="cta" data-cta="open_app" href="${appLink(lang)}">${esc(t.cta.openApp)}</a> <a class="cta ghost" href="${langPath(lang, '/become-a-partner/')}">${esc(t.nav.partner)}</a></section>`
    + (bookable.length ? `<section><h2>${esc(t.services.bookable)}</h2><ul class="tiles">${bookable.map((c) => catTile(lang, c)).join('')}</ul><p><a href="${langPath(lang, P.services)}">${esc(t.footer.services)} →</a></p></section>` : `<p><a href="${langPath(lang, P.services)}">${esc(t.footer.services)} →</a></p>`)
    + (model.cities.length ? `<section><h2>${esc(t.footer.cities)}</h2><ul class="facts">${model.cities.map((c) => `<li><a href="${langPath(lang, P.city(c.slug))}">${esc(c.name)}</a></li>`).join('')}</ul></section>` : '')
    + `<section><h2>${esc(t.how.title)}</h2>${bookingSteps(lang)}</section>`;
}

export function buildPages(cfg, model) {
  const out = [];
  for (const lang of cfg.langs) {
    const t = T[lang]; const L = (p) => langPath(lang, p);
    const owner = cfg.brand.owner;

    /* Hindi landing page (the English home page is the app shell at "/", see build.mjs) */
    if (lang === 'hi') {
      const qa = t.faq.general(owner);
      out.push(make(cfg, lang, '/hi/', {
        title: t.hiHome.title, description: t.hiHome.metaDesc, nav: 'home', group: 'pages', alternates: { en: '/', hi: '/hi/' },
        body: homeBody(cfg, model, lang) + faqHtml(t.faq.title, qa), jsonld: [faqLd(cfg, '/hi/', qa)],
      }));
    }

    /* services hub */
    {
      const path = L(P.services); const bookable = model.categories.filter((c) => c.providers.length); const rest = model.categories.filter((c) => !c.providers.length);
      out.push(make(cfg, lang, path, {
        title: t.services.metaTitle, description: t.services.metaDesc(model.categories.length || ''), nav: 'services', group: 'pages', alternates: alts(P.services),
        crumbs: [home(lang), { name: t.nav.services, path }], pageType: 'CollectionPage',
        body: `<h1>${esc(t.services.title)}</h1>${model.categories.length ? `<p class="lead">${esc(t.services.intro(model.categories.length))}</p>` : ''}`
          + (bookable.length ? `<h2>${esc(t.services.bookable)}</h2><ul class="tiles">${bookable.map((c) => catTile(lang, c)).join('')}</ul>` : '')
          + (rest.length ? `<h2>${esc(t.services.upcoming)}</h2><ul class="tiles">${rest.map((c) => catTile(lang, c)).join('')}</ul>` : '')
          + `<p><a class="cta" data-cta="open_app" href="${appLink(lang, '/browse')}">${esc(t.cta.book)}</a></p>`,
        jsonld: model.categories.length ? [itemListLd(cfg, path, t.services.title, model.categories.map((c) => ({ path: L(P.service(c.slug)), name: catName(lang, c) })))] : [],
      }));
    }

    /* one page per service category */
    for (const c of model.categories) {
      const path = L(P.service(c.slug)); const name = catName(lang, c); const s = t.service;
      const qa = t.faq.service(name, num(c.eta_minutes), c.minPrice != null ? rupees(c.minPrice) : null);
      const has = c.providers.length > 0;
      const facts = [has && c.minPrice != null ? s.priceFrom(rupees(c.minPrice)) : '', has && num(c.eta_minutes) ? s.eta(c.eta_minutes) : ''].filter(Boolean);
      const serviceLd = {
        '@type': 'Service', '@id': `${abs(cfg, path)}#service`, name: s.h1(name), serviceType: c.name, provider: { '@id': orgId(cfg) },
        ...(catDesc(lang, c) ? { description: catDesc(lang, c) } : {}),
        ...(c.cities.length ? { areaServed: c.cities.map((city) => ({ '@type': 'City', name: city.name, containedInPlace: { '@type': 'State', name: city.state } })) } : { areaServed: { '@type': 'Country', name: 'India' } }),
        ...(c.services.length ? { hasOfferCatalog: { '@type': 'OfferCatalog', name: s.offered, itemListElement: c.services.map((x) => ({ '@type': 'Offer', itemOffered: { '@type': 'Service', name: svcName(lang, x) } })) } } : {}),
        ...(has && c.minPrice != null ? { offers: { '@type': 'AggregateOffer', priceCurrency: 'INR', lowPrice: c.minPrice, offerCount: c.providers.length } } : {}),
      };
      out.push(make(cfg, lang, path, {
        title: has ? s.metaTitle(name) : s.metaTitleSoon(name),
        description: has ? s.metaDesc(name, c.providers.length, c.minPrice != null ? rupees(c.minPrice) : null) : s.metaDescSoon(name),
        nav: 'services', group: 'services', alternates: alts(P.service(c.slug)), robots: c.indexable ? undefined : 'noindex',
        crumbs: [home(lang), { name: t.nav.services, path: L(P.services) }, { name, path }],
        body: `<div class="split"><div><h1>${esc(s.h1(name))}</h1>${catDesc(lang, c) ? `<p class="lead">${esc(catDesc(lang, c))}</p>` : ''}`
          + (facts.length ? `<ul class="facts">${facts.map((f) => `<li>${esc(f)}</li>`).join('')}</ul>` : '')
          + `<a class="cta" data-cta="book_category" href="${appLink(lang, `/browse?cat=${encodeURIComponent(c.slug)}`)}">${esc(t.cta.see(name))}</a></div>`
          + (c.icon ? `<div><img src="${c.icon}" width="160" height="160" alt="${esc(name)}" fetchpriority="high"/></div>` : '') + `</div>`
          + `<h2>${esc(s.partners(name))}</h2>` + (has ? `<ul class="grid">${c.providers.map((p) => proCard(lang, p)).join('')}</ul><p class="note">${esc(s.priceNote)}</p>` : `<p>${esc(s.noPartners)}</p>`)
          + (c.cities.length ? `<h2>${esc(s.cities)}</h2><ul class="facts">${c.cities.map((city) => `<li><a href="${L(P.cityService(city.slug, c.slug))}">${esc(t.cityService.h1(name, city.name))}</a></li>`).join('')}</ul>` : '')
          + (c.services.length ? `<h2>${esc(s.offered)}</h2>${serviceTable(lang, c.services, false)}` : '')
          + `<h2>${esc(t.how.bookTitle)}</h2>${bookingSteps(lang)}`
          + faqHtml(s.faqTitle(name), qa)
          + `<p><a href="${L(P.services)}">← ${esc(t.footer.services)}</a></p>`,
        jsonld: [serviceLd, faqLd(cfg, path, qa), ...(has ? [itemListLd(cfg, path, s.partners(name), c.providers.map((p) => ({ path: L(P.pro(p.slug)), name: p.business_name })))] : [])],
      }));
    }

    /* cities hub */
    {
      const path = L(P.cities);
      const byState = model.coverage.reduce((m, c) => { (m[c.state] ||= []).push(c); return m; }, {});
      out.push(make(cfg, lang, path, {
        title: t.cities.metaTitle, description: t.cities.metaDesc(model.cities.length), nav: 'cities', group: 'pages', alternates: alts(P.cities),
        crumbs: [home(lang), { name: t.nav.cities, path }], pageType: 'CollectionPage',
        body: `<h1>${esc(t.cities.title)}</h1><p class="lead">${esc(t.cities.intro)}</p>`
          + (model.cities.length ? `<ul class="grid">${model.cities.map((c) => `<li class="card"><h2 style="margin:0 0 4px;font-size:18px"><a href="${L(P.city(c.slug))}">${esc(c.name)}</a></h2><p class="meta">${esc([c.district !== c.name ? c.district : '', c.state].filter(Boolean).join(', '))}</p><p class="meta">${c.categories.map((x) => esc(catName(lang, x))).join(', ')}</p></li>`).join('')}</ul>` : `<p>${esc(t.cities.none)}</p>`)
          + (model.coverage.length ? `<h2>${esc(t.cities.coverage)}</h2><p class="note">${esc(t.cities.coverageNote)}</p>${Object.entries(byState).map(([state, list]) => `<h3>${esc(state)}</h3><p class="meta">${list.map((c) => esc(c.name)).join(', ')}</p>`).join('')}` : ''),
        jsonld: model.cities.length ? [itemListLd(cfg, path, t.cities.title, model.cities.map((c) => ({ path: L(P.city(c.slug)), name: c.name })))] : [],
      }));
    }

    /* one page per city with partners */
    for (const city of model.cities) {
      const path = L(P.city(city.slug)); const cats = city.categories.map((c) => catName(lang, c)).join(', ');
      out.push(make(cfg, lang, path, {
        title: t.city.metaTitle(city.name), description: t.city.metaDesc(city.name, city.providers.length, cats), nav: 'cities', group: 'locations',
        alternates: alts(P.city(city.slug)), robots: city.indexable ? undefined : 'noindex', pageType: 'CollectionPage',
        pageExtra: { about: { '@type': 'City', name: city.name, containedInPlace: { '@type': 'State', name: city.state } } },
        crumbs: [home(lang), { name: t.nav.cities, path: L(P.cities) }, { name: city.name, path }],
        body: `<h1>${esc(t.city.h1(city.name))}</h1><p class="lead">${esc(t.city.intro(city.name, city.district, city.state))}</p>`
          + `<h2>${esc(t.city.servicesHere(city.name))}</h2><ul class="tiles">${city.categories.map((c) => `<li><a class="tile" href="${L(P.cityService(city.slug, c.slug))}">${c.icon ? `<img src="${c.icon}" width="56" height="56" alt="" loading="lazy" decoding="async"/>` : ''}<b>${esc(catName(lang, c))}</b><small>${esc(t.services.partners(city.providers.filter((p) => p.category_slug === c.slug).length))}</small></a></li>`).join('')}</ul>`
          + `<h2>${esc(t.nav.services)}: ${esc(city.name)}</h2><ul class="grid">${city.providers.map((p) => proCard(lang, p)).join('')}</ul>`
          + `<h2>${esc(t.how.bookTitle)}</h2>${bookingSteps(lang)}<p><a href="${L(P.cities)}">← ${esc(t.footer.cities)}</a></p>`,
        jsonld: [itemListLd(cfg, path, t.city.servicesHere(city.name), city.categories.map((c) => ({ path: L(P.cityService(city.slug, c.slug)), name: catName(lang, c) })))],
      }));
    }

    /* city × service pages, only where real partners exist */
    for (const combo of model.combos) {
      const { city, cat } = combo; const name = catName(lang, cat); const path = L(P.cityService(city.slug, cat.slug));
      const price = combo.minPrice != null ? rupees(combo.minPrice) : null;
      const qa = t.faq.service(name, num(cat.eta_minutes), price);
      out.push(make(cfg, lang, path, {
        title: t.cityService.metaTitle(name, city.name), description: t.cityService.metaDesc(name, city.name, combo.providers.length, price),
        nav: 'cities', group: 'locations', alternates: alts(P.cityService(city.slug, cat.slug)), robots: combo.indexable ? undefined : 'noindex',
        crumbs: [home(lang), { name: t.nav.cities, path: L(P.cities) }, { name: city.name, path: L(P.city(city.slug)) }, { name, path }],
        body: `<h1>${esc(t.cityService.h1(name, city.name))}</h1><p class="lead">${esc(t.cityService.intro(name, city.name, combo.providers.length))}${catDesc(lang, cat) ? ` ${esc(catDesc(lang, cat))}` : ''}</p>`
          + `<ul class="facts">${[price ? t.service.priceFrom(price) : '', num(cat.eta_minutes) ? t.service.eta(cat.eta_minutes) : ''].filter(Boolean).map((f) => `<li>${esc(f)}</li>`).join('')}</ul>`
          + `<a class="cta" data-cta="book_city_service" href="${appLink(lang, `/browse?cat=${encodeURIComponent(cat.slug)}`)}">${esc(t.cta.see(name))}</a>`
          + `<h2>${esc(t.service.partners(name))}</h2><ul class="grid">${combo.providers.map((p) => proCard(lang, p)).join('')}</ul><p class="note">${esc(t.service.priceNote)}</p>`
          + `<h2>${esc(t.how.bookTitle)}</h2>${bookingSteps(lang)}` + faqHtml(t.cityService.faqTitle(name, city.name), qa)
          + `<p><a href="${L(P.service(cat.slug))}">${esc(t.service.h1(name))}</a> · <a href="${L(P.city(city.slug))}">${esc(t.city.h1(city.name))}</a></p>`,
        jsonld: [
          { '@type': 'Service', '@id': `${abs(cfg, path)}#service`, name: t.cityService.h1(name, city.name), serviceType: cat.name, provider: { '@id': orgId(cfg) },
            areaServed: { '@type': 'City', name: city.name, containedInPlace: { '@type': 'State', name: city.state } },
            ...(combo.minPrice != null ? { offers: { '@type': 'AggregateOffer', priceCurrency: 'INR', lowPrice: combo.minPrice, offerCount: combo.providers.length } } : {}) },
          itemListLd(cfg, path, t.service.partners(name), combo.providers.map((p) => ({ path: L(P.pro(p.slug)), name: p.business_name }))),
          faqLd(cfg, path, qa),
        ],
      }));
    }

    /* public partner profiles */
    for (const p of model.providers) {
      const path = L(P.pro(p.slug)); const tp = t.pro; const cat = model.catBySlug.get(p.category_slug);
      const catLabel = cat ? catName(lang, cat) : p.category; const years = num(p.years_experience) || 0;
      const rated = num(p.review_count) > 0 && num(p.average_rating) > 0;
      const reviews = p.reviews.filter((r) => num(r.rating));
      const ld = {
        '@type': SCHEMA_TYPE[p.category_slug] || 'LocalBusiness', '@id': `${abs(cfg, path)}#business`, name: p.business_name, url: abs(cfg, path),
        ...(p.description ? { description: p.description } : {}),
        address: { '@type': 'PostalAddress', ...(p.cityName ? { addressLocality: p.cityName } : {}), ...(p.city?.state ? { addressRegion: p.city.state } : {}), addressCountry: 'IN' },
        ...(p.cityName ? { areaServed: { '@type': 'City', name: p.cityName } } : {}),
        ...(p.services.length ? { makesOffer: p.services.filter((s) => num(s.price) != null).map((s) => ({ '@type': 'Offer', priceCurrency: 'INR', price: Number(s.price), itemOffered: { '@type': 'Service', name: svcName(lang, s) } })) } : {}),
        ...(rated ? { aggregateRating: { '@type': 'AggregateRating', ratingValue: Number(Number(p.average_rating).toFixed(2)), reviewCount: Number(p.review_count), bestRating: 5, worstRating: 1 } } : {}),
      };
      out.push(make(cfg, lang, path, {
        title: tp.metaTitle(p.business_name, catLabel, p.cityName || 'India'),
        description: tp.metaDesc(p.business_name, catLabel, p.cityName || 'India', years, p.minPrice != null ? rupees(p.minPrice) : null),
        nav: 'services', group: 'professionals', alternates: alts(P.pro(p.slug)), robots: p.indexable ? undefined : 'noindex', ogType: 'profile', pageType: 'ProfilePage',
        pageExtra: { mainEntity: { '@id': `${abs(cfg, path)}#business` } },
        crumbs: [home(lang), { name: t.nav.services, path: L(P.services) }, ...(cat ? [{ name: catLabel, path: L(P.service(cat.slug)) }] : []), { name: p.business_name, path }],
        body: `<div class="split"><div><h1>${esc(p.business_name)}</h1><p class="meta">${esc(catLabel)}${p.cityName ? ` · ${p.city ? `<a href="${L(P.city(p.city.slug))}">${esc(p.cityName)}</a>` : esc(p.cityName)}` : ''}</p>`
          + `<ul class="facts">${[
            p.verified ? `<li title="${esc(tp.verifiedNote)}">✔ ${esc(tp.verified)}</li>` : '',
            rated ? `<li>★ ${esc(tp.rating(Number(p.average_rating).toFixed(1), p.review_count))}</li>` : '',
            years ? `<li>${esc(tp.experience(years))}</li>` : '',
            num(p.completed_jobs_count) > 0 ? `<li>${esc(tp.jobs(p.completed_jobs_count))}</li>` : '',
            p.emergency_available ? `<li>${esc(tp.emergency)}</li>` : '',
            p.languages ? `<li>${esc(tp.languages)}: ${esc(p.languages)}</li>` : '',
          ].join('')}</ul>`
          + (p.description ? `<h2>${esc(tp.about)}</h2><p>${esc(p.description)}</p>` : '')
          + `<a class="cta" data-cta="book_partner" href="${appLink(lang, `/provider/${p.id}`)}">${esc(t.cta.book)}</a>`
          + (p.verified ? `<p class="note">${esc(tp.verifiedNote)}</p>` : '') + `</div></div>`
          + (p.services.length ? `<h2>${esc(tp.services)}</h2>${serviceTable(lang, p.services, true)}<p class="note">${esc(t.service.priceNote)}</p>` : '')
          + `<h2>${esc(tp.reviews)}</h2>` + (reviews.length ? `<div class="card">${reviews.map((r) => `<div class="review"><p><b>★ ${esc(r.rating)}/5</b>${r.created_at ? ` · <time datetime="${esc(String(r.created_at).slice(0, 10))}">${esc(String(r.created_at).slice(0, 10))}</time>` : ''}</p>${r.comment ? `<p>${esc(r.comment)}</p>` : ''}${r.provider_response ? `<p class="note">${esc(tp.response)}: ${esc(r.provider_response)}</p>` : ''}</div>`).join('')}</div>` : `<p>${esc(tp.noReviews)}</p>`)
          + (cat ? `<p><a href="${L(P.service(cat.slug))}">${esc(t.service.partners(catLabel))}</a>${p.city ? ` · <a href="${L(P.cityService(p.city.slug, cat.slug))}">${esc(t.cityService.h1(catLabel, p.cityName))}</a>` : ''}</p>` : ''),
        jsonld: [ld],
      }));
    }

    /* brand and trust pages */
    out.push(make(cfg, lang, L('/about/'), {
      title: t.about.metaTitle, description: t.about.metaDesc, nav: 'about', group: 'pages', alternates: alts('/about/'), pageType: 'AboutPage',
      crumbs: [home(lang), { name: t.about.title, path: L('/about/') }],
      body: `<h1>${esc(t.about.title)}</h1>${t.about.body(owner, cfg.brand.place).map((x) => `<p>${esc(x)}</p>`).join('')}`
        + (model.hasData ? `<h2>${esc(t.about.numbers)}</h2><ul class="facts"><li>${esc(t.about.cats(model.categories.length))}</li><li>${esc(t.about.pros(model.providers.length))}</li><li>${esc(t.about.cities(model.cities.length))}</li></ul>` : '')
        + `<p><a href="${L('/how-it-works/')}">${esc(t.footer.how)}</a> · <a href="${L('/contact/')}">${esc(t.footer.contact)}</a></p>`,
    }));
    out.push(make(cfg, lang, L('/how-it-works/'), {
      title: t.how.metaTitle, description: t.how.metaDesc, nav: 'how', group: 'pages', alternates: alts('/how-it-works/'),
      crumbs: [home(lang), { name: t.how.title, path: L('/how-it-works/') }],
      body: `<h1>${esc(t.how.title)}</h1><p class="lead">${esc(t.how.intro)}</p><h2>${esc(t.how.bookTitle)}</h2>${bookingSteps(lang)}`
        + `<p><a class="cta" data-cta="open_app" href="${appLink(lang, '/browse')}">${esc(t.cta.book)}</a></p><h2>${esc(t.how.partnerTitle)}</h2><p>${esc(t.how.partnerText)}</p><p><a href="${L('/become-a-partner/')}">${esc(t.nav.partner)} →</a></p>`,
      jsonld: [{ '@type': 'HowTo', name: t.how.bookTitle, step: t.how.steps.map(([name, text], i) => ({ '@type': 'HowToStep', position: i + 1, name, text })) }],
    }));
    out.push(make(cfg, lang, L('/become-a-partner/'), {
      title: t.partner.metaTitle, description: t.partner.metaDesc, nav: 'partner', group: 'pages', alternates: alts('/become-a-partner/'),
      crumbs: [home(lang), { name: t.partner.title, path: L('/become-a-partner/') }],
      body: `<h1>${esc(t.partner.title)}</h1><p class="lead">${esc(t.partner.intro)}</p><a class="cta" data-cta="partner_apply" href="${appLink(lang, '/become-provider')}">${esc(t.cta.apply)}</a>`
        + `<h2>${esc(t.partner.free)}</h2><p>${esc(t.partner.freeText)}</p>`
        + `<h2>${esc(t.partner.why)}</h2><ul>${t.partner.whyList.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>`
        + `<h2>${esc(t.partner.who)}</h2><ul>${t.partner.whoList.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>`
        + `<h2>${esc(t.partner.steps)}</h2><ol class="steps">${t.partner.stepList.map((x) => `<li>${esc(x)}</li>`).join('')}</ol>`
        + `<p><a class="cta" data-cta="partner_apply" href="${appLink(lang, '/become-provider')}">${esc(t.cta.apply)}</a></p><p><a href="${L('/partner-terms/')}">${esc(t.partner.terms)}</a></p>`,
    }));
    out.push(make(cfg, lang, L('/contact/'), {
      title: t.contact.metaTitle, description: t.contact.metaDesc, nav: 'contact', group: 'pages', alternates: alts('/contact/'), pageType: 'ContactPage',
      crumbs: [home(lang), { name: t.contact.title, path: L('/contact/') }],
      body: `<h1>${esc(t.contact.title)}</h1><p class="lead">${esc(t.contact.body)}</p><div class="card"><p><b>${esc(t.contact.email)}:</b> <a href="mailto:${esc(cfg.brand.email)}">${esc(cfg.brand.email)}</a></p><p><b>${esc(t.contact.address)}:</b> ${esc(cfg.brand.owner)}, ${esc(cfg.brand.place)}</p><p class="note">${esc(t.contact.response)}</p></div><p><a href="${L('/help/')}">${esc(t.footer.help)}</a> · <a href="${L('/faq/')}">${esc(t.footer.faq)}</a></p>`,
    }));
    out.push(make(cfg, lang, L('/help/'), {
      title: t.help.metaTitle, description: t.help.metaDesc, nav: 'help', group: 'pages', alternates: alts('/help/'),
      crumbs: [home(lang), { name: t.help.title, path: L('/help/') }],
      body: `<h1>${esc(t.help.title)}</h1>${t.help.topics.map(([h, p]) => `<section class="card" style="margin:10px 0"><h2 style="margin:0 0 4px;font-size:17px">${esc(h)}</h2><p>${esc(p)}</p></section>`).join('')}`
        + `<p><a href="${L('/contact/')}">${esc(t.footer.contact)}</a> · <a href="${L('/faq/')}">${esc(t.footer.faq)}</a> · <a href="${L('/cancellation-refund-policy/')}">${esc(t.footer.refund)}</a></p>`,
    }));
    {
      const qa = t.faq.general(owner);
      out.push(make(cfg, lang, L('/faq/'), {
        title: t.faq.metaTitle, description: t.faq.metaDesc, nav: 'faq', group: 'pages', alternates: alts('/faq/'), pageType: 'FAQPage',
        crumbs: [home(lang), { name: t.faq.title, path: L('/faq/') }],
        // the FAQ page's WebPage node is itself the FAQPage, so the questions are attached to it
        pageExtra: { mainEntity: qa.map(([q, a]) => ({ '@type': 'Question', name: q, acceptedAnswer: { '@type': 'Answer', text: a } })) },
        body: `<h1>${esc(t.faq.title)}</h1>${qa.map(([q, a]) => `<section><h2>${esc(q)}</h2><p>${esc(a)}</p></section>`).join('')}`,
      }));
    }
    const legal = (slug, key, title, desc, sections, hindi) => out.push(make(cfg, lang, L(slug), {
      title: `${title} | Dialoo`, description: desc, nav: 'legal', group: 'pages', alternates: alts(slug),
      crumbs: [home(lang), { name: title, path: L(slug) }],
      body: `<article class="legal"><h1>${esc(title)}</h1><p class="note">${esc(t.legal.effective(cfg.legalEffective))} · <a href="${appLink(lang, `/terms${key === 'terms' ? '' : `?tab=${key}`}`)}">${esc(t.legal.appView)}</a></p>`
        + (lang === 'hi' && hindi?.length ? `<h2>${esc(t.legal.summary)}</h2><ul>${hindi.map((x) => `<li>${esc(x)}</li>`).join('')}</ul><h2>${esc(t.legal.full)}</h2>` : '')
        + `<div${lang === 'hi' ? ' lang="en"' : ''}>${sections.map((s) => `<section id="${esc(s.id)}"><h2>${esc(s.title)}</h2>${s.body.map((b) => (Array.isArray(b) ? `<ul>${b.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>` : `<p>${esc(b)}</p>`)).join('')}</section>`).join('')}</div></article>`,
    }));
    const sec = (tab, ids) => TABS[tab].sections.filter((s) => ids.includes(s.id));
    legal('/privacy-policy/', 'privacy', lang === 'hi' ? t.footer.privacy : TABS.privacy.title, t.privacyMeta, TABS.privacy.sections, TABS.privacy.hindi);
    legal('/terms/', 'terms', lang === 'hi' ? t.footer.terms : TABS.terms.title, t.termsMeta, TABS.terms.sections, TABS.terms.hindi);
    legal('/partner-terms/', 'partner', lang === 'hi' ? t.footer.partnerTerms : TABS.partner.title, t.partnerTermsMeta, TABS.partner.sections, TABS.partner.hindi);
    legal('/cancellation-refund-policy/', 'terms', t.refund.title, t.refund.metaDesc, [...sec('terms', ['cancel', 'pricing']), ...sec('partner', ['p-fees'])], [t.refund.intro]);
  }
  return out;
}

/** 404 page: never indexed. */
export function notFoundPage(cfg) {
  const t = T.en.notFound;
  return page(cfg, { lang: 'en', path: '/404/', title: `${t.title} | Dialoo`, description: t.text, robots: 'noindex', nav: '',
    body: `<h1>${esc(t.title)}</h1><p>${esc(t.text)}</p><p><a class="cta" href="/">${esc(t.back)}</a> <a href="/services/">${esc(T.en.footer.services)}</a></p>` });
}
