# Dialoo web: SEO, AEO, GEO and local SEO

Official domain: **https://dialoo.in**. This document covers what was built, how to configure it, the crawler policy, test results, and the steps that must be done after deployment.

## 1. How it works

The Dialoo web app is a React single-page app with hash routes (`/#/browse`, `/#/provider/3`, …). Search engines and AI answer engines cannot index hash routes, and they read little of a page that only renders with JavaScript. So the public, indexable part of the site is generated at build time as plain static HTML (static site generation), next to the unchanged app:

```
npm run build  =  vite build  &&  node seo/build.mjs
```

`seo/build.mjs` runs after Vite and:

1. reads the public catalogue (categories, cities, approved partners, their services and reviews) from the read-only public API (`GET` requests only), or from a JSON file;
2. writes one static HTML page per public URL into `dist/<path>/index.html`, in English and Hindi;
3. adds head tags (title, description, canonical, hreflang, Open Graph, JSON-LD) and crawlable home-page content to the app shell `dist/index.html`. That content sits inside `#root`, so React replaces it as soon as the app starts. The app's UI and routes are unchanged;
4. writes `robots.txt`, the sitemaps, `llms.txt`, `404.html` and, if configured, the IndexNow key file.

The static pages need no JavaScript (0 KB JS). Their "Book", "See partners" and "Become a Partner" buttons open the app at the matching hash route.

Nothing in `apps/Dialoo_App` (the native app) was changed.

## 2. Public URLs

All canonical URLs end with `/`, so any static host serves `dir/index.html` with no redirect. Hindi pages use the same paths under `/hi/`.

| URL | Content | Indexable when |
|---|---|---|
| `/` | App shell + home content (English) | always (production) |
| `/hi/` | Hindi home page | always |
| `/services/` | All categories: bookable ones first, the rest as "partners joining" | always |
| `/services/{slug}/` | Description, real partner list, lowest real price, ETA, cities, services offered, booking steps, FAQ | ≥ `SEO_SERVICE_MIN_PARTNERS` approved partners (default 1) |
| `/cities/` | Cities with partners; other active cities listed as coverage text (no pages for them) | always |
| `/city/{city}/` | Categories and partners in that city | ≥ `SEO_CITY_MIN_PARTNERS` (default 1). Cities with no partners get no page |
| `/city/{city}/{service}/` | Partners of that service in that city, prices, ETA, FAQ | ≥ `SEO_CITY_SERVICE_MIN_PARTNERS` (default 1). Combinations with no partner get no page, so there are no doorway pages |
| `/professionals/{name}-{public-id}/` | Public partner profile: services and prices, rating, reviews, experience, languages | partner has at least one bookable service and is not excluded |
| `/about/`, `/how-it-works/`, `/become-a-partner/`, `/contact/`, `/help/`, `/faq/` | Trust pages | always |
| `/privacy-policy/`, `/terms/`, `/partner-terms/`, `/cancellation-refund-policy/` | Legal pages: the same text as the in-app Terms screen (`src/features/legal/termsContent.js`). The Hindi versions show the Hindi summary plus the full English text marked `lang="en"` | always |

Pages that fail the threshold (for example the 42 categories with no partner yet) are still generated for visitors, but they carry `noindex, follow` and are left out of the sitemap. This keeps thin content out of the index without breaking internal links.

With today's live data a production build makes **141 pages: 57 indexable plus the home page = 58 sitemap URLs, and 84 noindex**.

## 3. What is never published

- **Partner privacy:** `seo/data.mjs › sanitize()` keeps a whitelist of public fields. Street address, latitude/longitude, the partner's personal name (`provider_name`), user id, phone and every other field are dropped before any page is rendered. The tests check this.
- **No fabricated facts:** every price, rating, review, ETA, partner count, city and policy comes from the catalogue or from `termsContent.js`. A sentence or schema property whose value is missing is left out. Company details are only what the Terms already state: NarayaniX, Sahaswan (District Budaun, Uttar Pradesh) and info@narayanixconnect.in. No phone number, street address or registration number was invented.
- **Ratings:** `AggregateRating` is added only when `review_count > 0`, and the same rating is shown on the page. Individual `Review` markup is not used, because the API does not give a review author.
- **Not indexed:** login/OTP, accounts, bookings, partner dashboards, earnings, KYC, documents, checkout, admin, APIs and internal search all live in the app behind hash routes or under `/admin` and `/api/`. They are not in any sitemap. The app shell sets `noindex, nofollow` (and removes the canonical) on any path other than `/`, which covers `/admin` and unknown URLs (`src/shared/seoShell.js`). robots.txt also disallows `/admin` and `/api/`, but robots.txt is not security: those areas stay protected by sign-in.

## 4. Structured data (JSON-LD)

Each page has one `@graph` with:

- `Organization` (Dialoo, logo, email, contact point in English and Hindi, locality Sahaswan, parent organisation NarayaniX, plus `sameAs` if configured) and `WebSite`;
- `WebPage`, or `CollectionPage`, `ProfilePage`, `AboutPage`, `ContactPage` or `FAQPage` as appropriate;
- `BreadcrumbList`, matching the visible breadcrumbs;
- service pages: `Service` with `areaServed` (real partner cities), an `OfferCatalog` of catalogue services, and an `AggregateOffer` with the lowest real price; `ItemList` of partners; `FAQPage` with the visible FAQ;
- partner pages: `Electrician`, `Plumber`, `HousePainter` and other specific types (otherwise `LocalBusiness`) with a city-level address only, `makesOffer` with the real prices, and `aggregateRating` only with genuine reviews;
- how-it-works: `HowTo`.

All JSON-LD is escaped so that it cannot close its `<script>` tag.

## 5. Languages

- English (`en-IN`) at `/…`, Hindi (`hi-IN`) at `/hi/…`. Every page has reciprocal `hreflang` links plus `x-default` (English), and the sitemaps carry the same alternates.
- The Hindi copy is hand-written (`seo/i18n.mjs`), and category and service names use the Hindi names stored in the catalogue. There is no machine translation.
- The existing in-app language switch is kept. Links from Hindi pages open the app with `?lang=hi`; the app saves that to its normal `dialoo-lang` setting and removes it from the address.

## 6. Crawler policy (robots.txt)

In production (`SEO_ENV=production`):

| Group | Crawlers | Rule |
|---|---|---|
| Everyone | `*` | Allow `/`, disallow `/admin` and `/api/` |
| Search engines and AI search / answer engines | Googlebot, Bingbot, DuckDuckBot, Applebot, YandexBot, OAI-SearchBot, ChatGPT-User, PerplexityBot, Perplexity-User, Claude-SearchBot, Claude-User | Allow `/`, disallow `/admin` and `/api/` |
| AI model-training crawlers | GPTBot, Google-Extended, Applebot-Extended, ClaudeBot, anthropic-ai, CCBot, Bytespider, meta-externalagent, cohere-ai | **Disallow `/`** by default; same as search with `SEO_AI_TRAINING=allow` |

Blocking training crawlers does not affect Google Search, Bing, ChatGPT search, Perplexity or Claude search visibility; those use the search-group agents above. It is a business choice, so it is a setting.

`llms.txt` gives AI tools a short factual summary of Dialoo with links to the key pages. It complements SEO and does not replace it.

Outside production (any other `SEO_ENV`): robots.txt is `Disallow: /` for everyone, every page is `noindex`, and no sitemap is written. Preview, staging and local builds therefore never get indexed.

## 7. Configuration (environment variables)

All configuration lives in `seo/config.mjs`. Values are read at build time. Invalid or missing IDs are simply not output; there are no placeholder IDs anywhere.

| Variable | Default | Purpose |
|---|---|---|
| `SEO_ENV` | `development` | **Set to `production` only on the live dialoo.in service.** Anything else makes the build non-indexable |
| `SEO_SITE_URL` | `https://dialoo.in` | Canonical origin for all URLs |
| `SEO_API_BASE_URL` | falls back to `VITE_API_BASE_URL` | Public API used at build time (read-only GETs) |
| `SEO_REQUIRE_DATA` | `false` | `true` fails the build if the catalogue cannot be fetched, instead of publishing only the static pages |
| `SEO_DATA_FILE` | none | Read the catalogue from a JSON file instead (for tests and offline builds) |
| `SEO_EXCLUDE_PROVIDER_IDS` | none | Comma-separated partner ids to keep off the site (for example test accounts) |
| `SEO_SERVICE_MIN_PARTNERS`, `SEO_CITY_MIN_PARTNERS`, `SEO_CITY_SERVICE_MIN_PARTNERS` | `1` | Minimum approved partners before a page is indexable |
| `SEO_AI_TRAINING` | `disallow` | `allow` lets AI training crawlers in |
| `SEO_GOOGLE_SITE_VERIFICATION` | none | Google Search Console HTML-tag token (only the `content` value) |
| `SEO_BING_SITE_VERIFICATION` | none | Bing Webmaster `msvalidate.01` value |
| `SEO_GA4_ID` | none | GA4 measurement id `G-…`. Production only |
| `INDEXNOW_KEY` | none | IndexNow key (8–128 letters, digits, dashes); the build writes `/<key>.txt` |
| `SEO_OG_IMAGE` | `/icon-512.png` | Social share image. A 1200×630 image would allow a large card; none exists yet |
| `SEO_SAME_AS` | none | Comma-separated official profile URLs (https only) for `Organization.sameAs` |

**Analytics and privacy:** GA4 loads only in production and only when `SEO_GA4_ID` is set. It starts with Google Consent Mode v2 set to *denied* (no analytics or ad cookies; cookieless pings only). The site has no cookie banner yet; when one is added it should call `window.dialooGrantAnalytics()` after the visitor accepts. Buttons that open the app send a `cta_click` event (`data-cta` attribute) with no personal data.

## 8. Files

| File | Role |
|---|---|
| `seo/config.mjs` | Central SEO configuration and crawler lists |
| `seo/data.mjs` | Fetches the public catalogue (retries for Render cold starts) and strips private fields |
| `seo/i18n.mjs` | English and Hindi page copy (facts taken from the Terms) |
| `seo/render.mjs` | HTML layout, head tags, inline CSS (scoped to `.sp`, so it cannot style the React app), JSON-LD helpers, GA4 snippet |
| `seo/pages.mjs` | Builds every page and decides indexability |
| `seo/build.mjs` | Writes pages, shell head and content, robots.txt, sitemaps, llms.txt, 404.html and the IndexNow key. Re-running it is safe |
| `seo/validate.mjs` | `npm run seo:validate`: checks a built `dist/` |
| `seo/indexnow.mjs` | `npm run seo:indexnow`: submits sitemap URLs to IndexNow after a deploy |
| `src/shared/seoShell.js` | In the app: noindex for non-home paths, trailing-slash redirect, `?lang` hand-off |
| `src/main.jsx` | Calls `applyShellSeo()` before React starts |
| `src/features/customer/CustomerApp.jsx` | Links to `#/browse` and `#/provider/…` from the public pages open as a guest instead of showing the sign-in wall (booking still needs sign-in) |
| `src/features/auth/LoginPage.jsx` | `#/become-provider` opens on the Partner login |
| `test/seo.test.mjs` | 11 tests (part of `npm test`) |

No new dependencies. `jsdom` was already a dev dependency and is used only by the tests and the validator.

## 9. Test results (28 December 2026, worktree build)

- `npm test`: **71/71 passed** (includes the 11 new SEO tests).
- `npm run test:ui`: **76/76 passed**.
- `npm run build` with `SEO_ENV=production` against the live public API: Vite build plus 141 pages; `[seo] {"env":"production","indexable":true,"pages":141,"sitemapUrls":58,"noindexPages":84}`.
- `npm run seo:validate` on that output: **141 pages, 57 indexable, 58 sitemap URLs, 0 errors, 0 warnings**. It checks for exactly one h1, a self-referencing canonical, `html lang`, title ≤ 70 and description 50–170 characters, parseable schema.org JSON-LD, images with alt and size, no broken internal links, reciprocal hreflang, and that every sitemap URL exists and is indexable.
- A default build (no `SEO_ENV`) gives robots.txt `Disallow: /`, `noindex` on every page and no sitemap.
- In-browser checks (`vite preview`): the app shell still opens the normal React app; `/#/provider/3` opens the profile as a guest; `/services/plumber` redirects to `/services/plumber/`; `/?lang=hi#/browse…` switches the app to Hindi; `/admin` and unknown paths get `noindex, nofollow` with no canonical; English and Hindi pages render correctly at desktop and mobile widths with no horizontal scroll.

**Performance:** measured in headless Chrome 412×823 mobile emulation, about Slow 4G (150 ms RTT, 1.6 Mbps), 4× CPU slow-down, cache disabled, served by `vite preview` on this machine. The first page of each run is Chrome warm-up and is excluded.

| Page | FCP | LCP | CLS | Long-task time | Transfer |
|---|---|---|---|---|---|
| `/services/electrician/` | 0.79 s | 1.12 s (hero icon) | 0 | 0 ms | 43 KB |
| `/services/` | 0.50 s | 0.50 s | 0 | 0 ms | 326 KB (45 lazy icons) |
| `/city/sahaswan/` | 0.42 s | 0.42 s | 0 | 0 ms | 71 KB |
| `/city/sahaswan/electrician/` | 0.27 s | 0.27 s | 0 | 0 ms | 27 KB |
| `/hi/professionals/abc-electricals-dl-24bb343e/` | 0.94 s | 0.94 s | 0 | 0 ms | 28 KB |
| `/hi/` | 1.04 s | 1.04 s | 0 | 3 ms | 72 KB |
| `/privacy-policy/` | 0.37 s | 0.37 s | 0 | 0 ms | 28 KB |
| `/` (app shell) | 0.67 s | 0.67 s (static content) | 0.006 | 134 ms | 1.2 MB |

All measured LCP values are within the 2.5 s target and CLS is within 0.1. Limitations: this is a lab test on a local server, not field data. Render's CDN, the real network and real devices will differ. INP needs real interactions and was not measured; the static pages ship no JavaScript, and the app shell's JavaScript is unchanged by this work. Check field data in Search Console (Core Web Vitals report) and PageSpeed Insights after launch.

## 10. After deployment (manual steps)

`render.yaml` is at the repository root and was **not** changed, so the steps below are done in the Render dashboard.

1. **Domain.** Point `dialoo.in` (and `www.dialoo.in`) at the `dialoo-web` static site in Render → Settings → Custom Domains, and make `https://dialoo.in` primary with `www` redirecting to it. The canonical URLs already use `https://dialoo.in`. Ideally make `dialoo-web.onrender.com` redirect too; if it can't, its pages still point their canonical at dialoo.in.
2. **API CORS.** Add `https://dialoo.in` (and `https://www.dialoo.in` if used) to the API service's `FRONTEND_ORIGIN`, otherwise the app on the new domain cannot call the API.
3. **Environment on `dialoo-web`.** Set `SEO_ENV=production`. Optionally set the verification ids, `SEO_GA4_ID`, `INDEXNOW_KEY`, `SEO_SAME_AS` and `SEO_EXCLUDE_PROVIDER_IDS`. `VITE_API_BASE_URL` is already set and is also used for the catalogue. Never set `SEO_ENV=production` on a preview or staging service.
4. **Test data.** The live catalogue contains profiles that look like test accounts (for example "Test Electricals", id 1, and "Naman Plumber" with the description "Testing", id 4). Either clean them up in the admin panel or list their ids in `SEO_EXCLUDE_PROVIDER_IDS` before going live. Excluding a partner also removes city pages that only it supported.
5. **Rewrite rule (recommended).** The current rule rewrites every path (`/*`) to `/index.html`, so unknown URLs return HTTP 200 (soft 404s; the app marks them noindex, which limits the damage). The app only needs real paths for `/admin`. In Render → Redirects/Rewrites, consider replacing `/*` with rewrites for `/admin` and `/admin/*` only, so other missing paths return a real 404 (`404.html` is generated). Check after deploy that `/services/electrician/` serves its own page, not the app shell (Render serves existing files before rewrites).
6. **Search engines.** Verify the domain in Google Search Console (ideally a Domain property via DNS) and Bing Webmaster Tools, submit `https://dialoo.in/sitemap.xml` to both, and use URL Inspection on a few pages. Check them with the Rich Results Test and the Schema Markup Validator.
7. **IndexNow.** After each deploy that changes partners or services, run `SEO_ENV=production INDEXNOW_KEY=… npm run seo:indexnow` (add `--dry-run` first).
8. **Freshness.** Pages are rebuilt on every deploy. New partners, prices and reviews appear on the static pages after the next build, so schedule a regular redeploy (for example a daily Render deploy hook) once partners join regularly.
9. **Social image.** Add a 1200×630 share image to `public/` and set `SEO_OG_IMAGE`; the Twitter card can then be switched to `summary_large_image`.

## 11. Known limitations

- Content is only as fresh as the last build (see step 8). If the API is down during a build, the catalogue pages are skipped unless `SEO_REQUIRE_DATA=true`, which makes the build fail instead. Turn it on once deploys are routine, so a cold API never silently removes pages from the sitemap.
- Individual partner pages exist only for approved partners returned by the public `/providers` endpoint. Partners can't hide their page themselves yet; use `SEO_EXCLUDE_PROVIDER_IDS`.
- The Hindi legal pages carry the official English text with a Hindi summary, like the app; there is no full Hindi translation of the legal terms.
