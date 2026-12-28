# Hosting the Dialoo web frontend on Azure Static Web Apps

The web frontend (`apps/web`: the React app plus the static SEO pages) is a static site, so it goes on **Azure Static Web Apps**. The API stays where it is (Render). This guide covers the one-time setup in the Azure portal, the build settings, and the switch-over from Render.

## What is already in the repository

| File | Purpose |
|---|---|
| `apps/web/staticwebapp.config.json` | Azure routing and headers (copied into `dist/` by the build) |
| `apps/web/seo/build.mjs` | Runs after `vite build`; generates the SEO pages, `404.html`, robots.txt and sitemaps |

What `staticwebapp.config.json` does:

- `/admin` and `/admin/*` serve the app (`index.html`). Every other app screen uses `#/…` hash routes, so no other rewrites are needed.
- There is **no catch-all fallback**: unknown paths return a real **HTTP 404** with the generated `404.html`. On Render they returned 200 with the app shell (a "soft 404").
- `trailingSlash: auto`: `/services/electrician` redirects to `/services/electrician/`, the canonical URL.
- The same security headers as on Render (`nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`), year-long caching for `/assets/*`, and `no-cache` for `sw.js` and the web manifest.

## 1. Create the Static Web App (Azure portal)

1. Azure portal → **Create a resource** → **Static Web App**.
2. **Plan:** Free (enough: the built site is about 6 MB and 236 files). **Region:** one close to India, for example Central India or East Asia.
3. **Deployment source:** GitHub → sign in → organisation `mrdurgesh06`, repository `dialoo`, branch `main`.
4. **Build presets:** `Custom`, with:
   - App location: `apps/web`
   - Api location: *(empty)*
   - Output location: `dist`
5. Create. Azure commits a workflow file to the repository (`.github/workflows/azure-static-web-apps-<name>.yml`) and adds a deployment-token secret (`AZURE_STATIC_WEB_APPS_API_TOKEN_…`) to the GitHub repo. Every push to `main` then builds and deploys; every pull request gets its own preview site.

## 2. Build settings (edit the workflow Azure created)

`VITE_*` values are baked into the JavaScript at **build time**. Build time happens inside the GitHub Action, so these values must be set in the workflow's `env:`. The "Environment variables" page of the Static Web App in the portal does **not** reach the build.

1. In GitHub → repository → **Settings → Secrets and variables → Actions**, add the secret `VITE_GOOGLE_MAPS_API_KEY` (the restricted browser key). Optionally add `SEO_GOOGLE_SITE_VERIFICATION`, `SEO_BING_SITE_VERIFICATION`, `SEO_GA4_ID` and `INDEXNOW_KEY`.
2. In the workflow file, add an `env:` block to the `Azure/static-web-apps-deploy` step (the one with `action: "upload"`):

```yaml
      - name: Build And Deploy
        id: builddeploy
        uses: Azure/static-web-apps-deploy@v1
        env:
          VITE_API_BASE_URL: https://dialoo.onrender.com/api/v1
          VITE_GOOGLE_MAPS_API_KEY: ${{ secrets.VITE_GOOGLE_MAPS_API_KEY }}
          VITE_GOOGLE_MAP_ID: <map id, if used>
          # indexable only for the live site; pull-request previews stay noindex
          SEO_ENV: ${{ github.event_name == 'push' && 'production' || 'preview' }}
          SEO_SITE_URL: https://dialoo.in
          SEO_EXCLUDE_PROVIDER_IDS: ""        # for example "1,4" to hide test partners
          # SEO_GOOGLE_SITE_VERIFICATION: ${{ secrets.SEO_GOOGLE_SITE_VERIFICATION }}
          # SEO_GA4_ID: ${{ secrets.SEO_GA4_ID }}
          # INDEXNOW_KEY: ${{ secrets.INDEXNOW_KEY }}
        with:
          azure_static_web_apps_api_token: ${{ secrets.AZURE_STATIC_WEB_APPS_API_TOKEN_... }}   # keep what Azure generated
          repo_token: ${{ secrets.GITHUB_TOKEN }}
          action: "upload"
          app_location: "apps/web"
          api_location: ""
          output_location: "dist"
```

The build runs `npm install` and `npm run build` (`vite build && node seo/build.mjs`) with Node from `package.json` (`engines: >=20`). During the build, `seo/build.mjs` reads the public catalogue from `VITE_API_BASE_URL`, using read-only GET requests. It retries when the free Render API is waking up.

**Preview safety:** even if `SEO_ENV=production` reaches a pull-request build, `seo/config.mjs` sees `GITHUB_EVENT_NAME=pull_request` and builds it as non-indexable (noindex, `Disallow: /`, no sitemap).

**Note on the push rule:** the workflow file lives in `.github/`, outside `apps/web`. Azure commits it itself; the `env:` edit above is done by you on GitHub (or by Claude once you allow it).

## 3. Things outside Azure that must know the new address

The Static Web App gets an address like `https://<random-name>.azurestaticapps.net`, and later `https://dialoo.in`.

1. **API CORS:** on the API service (Render → `dialoo-api` → Environment), add both addresses to `FRONTEND_ORIGIN`, comma-separated and with no trailing slash. Without this, the app on Azure cannot call the API.
2. **Google Maps browser key:** in Google Cloud Console → Credentials → the browser key → *Website restrictions*, add `https://<name>.azurestaticapps.net/*` and `https://dialoo.in/*` (and `https://www.dialoo.in/*`), otherwise maps stay blank.
3. **MSG91 OTP widget:** if the MSG91 widget has a domain whitelist, add the new domains there too.

## 4. Custom domain dialoo.in

Static Web App → **Custom domains** → Add:

- `www.dialoo.in`: CNAME to the `azurestaticapps.net` address.
- `dialoo.in` (apex): TXT record for validation, then an ALIAS/ANAME (or CNAME flattening) record at your DNS provider; with Azure DNS use an alias record.

The SSL certificates are free and renew automatically. Make `dialoo.in` the default domain. The SEO canonical URLs already use `https://dialoo.in`.

## 5. Check the first deploy

Open the `azurestaticapps.net` address and check:

- `/` shows the login page, and `/#/browse` opens the listings as a guest with the top navbar;
- `/services/electrician` redirects to `/services/electrician/` and shows the partner list;
- `/admin` shows the admin sign-in;
- `/no-such-page` returns **404** with the Dialoo "page not found" page;
- `/robots.txt` lists the crawler groups and the `Sitemap:` line (production), and `/sitemap.xml` is XML;
- maps load, and login (OTP) works.

`cd apps/web && npm run seo:validate` checks the generated pages locally.

## 6. Switch over from Render

1. Keep the Render static site running until Azure works on `dialoo.in`.
2. Point the DNS for `dialoo.in` to Azure (step 4).
3. Then suspend the `dialoo-web` static site on Render, or leave it: its pages also point their canonical at dialoo.in. `render.yaml` still describes it; remove that block later if Render web hosting is no longer wanted. The API service there is unaffected.
4. In Google Search Console and Bing Webmaster Tools, submit `https://dialoo.in/sitemap.xml` (see `SEO_IMPLEMENTATION.md`).
