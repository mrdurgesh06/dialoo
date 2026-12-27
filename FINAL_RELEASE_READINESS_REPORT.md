# Dialoo V2.3 — Final Release Readiness Report

Date: 2026-12-13 (local Windows verification session)
Baseline: `Dialoo_V2_3_INCOMPLETE_Checkpoint_V53_Revision13_Functional_Source_Open.zip`
SHA-256 `43747bd0827316cc82b63b040900664223b2d4cadace9d674a1c9ef777c58b0a` (verified, 612 entries)
Latest migration: **V54** (`V54__catalogue_hindi_names.sql` plus repeatable `R__reporting_views.sql`, which depends on V54 columns). The V53 baseline notes below are historical.
Revenue mode: **FREE** (unchanged)

## V54 final local source closure (latest session, 2026-12-13)

**Classification: NOT RELEASE READY.** Source, security and local integration gates pass on the disposable stack. The release still needs:

* physical-device acceptance (no Android device is attached)
* external services: Azure Blob, Firebase, MSG91 and the Dialoo release key

Latest migration: **V54** (`V54__catalogue_hindi_names.sql`, unchanged). V1–V54 are byte-for-byte as delivered, and no V55 was needed. Revenue mode remains **FREE**.

### What was done

| Area | Result |
|---|---|
| Worktree → main sync | 55 files (47 changed, 8 new) applied with backup `G:\Narayanix\Backups\dialoo_pre_v54_sync_20261213_153205` and normalized SHA-256 verification. 0 mismatches and 0 conflicts. `.env*`, credentials, `.git`, caches and build outputs were not copied. The worktree was kept. |
| Flutter production-API guard | `AppConfig` no longer defaults to production. Debug and test builds use `http://127.0.0.1:8080/api/v1` unless `API_BASE_URL`/`APP_ENV` are given. Release builds refuse to start without an explicit configuration and show a configuration error instead of calling an API. An unknown `APP_ENV` or a non-https release URL is rejected. Gradle refuses `*Release*` tasks with a non-https or missing configuration (reviewed, not executed: see below). Tests: `test/app_config_test.dart` (4/4). |
| React / backend defaults | Web defaults to `http://localhost:8080/api/v1`. The backend has no production defaults (`DB_URL` and `JWT_SECRET` are required). Note: a local, untracked `apps/web/.env.production` exists, so `npm run build` embeds its API URL. Check it before any build that is meant to be local. |
| Dev servers | Vite dev and preview bind to `127.0.0.1` (`npm run dev:lan` opts into LAN). Verified: local 200, LAN address refused. The local API was run with `SERVER_ADDRESS=127.0.0.1`. |
| Dependencies | Vite 5.4.21 → 6.4.6 and esbuild 0.21.5 → 0.25.12 (exact pins, no `--force`). `npm audit`: 0 vulnerabilities. Spring Boot 3.4.3 → 3.5.16, azure-identity 1.15.4 → 1.19.1, azure-storage-blob 12.30.0 → 12.37.3, firebase-admin 9.4.3 → 9.12.0, plus patch-level pins (Tomcat 10.1.63, Jackson 2.21.7, Netty 4.1.137, Log4j API 2.25.5, HttpClient 5.6.3/Core 5.4.3, OpenTelemetry 1.67.0, Guava 33.7.2). OSV advisories: 182 → 3 (see SECURITY_AUDIT_REPORT.md). |
| Defect: Partner rate save (500) | `PUT /provider/service-pricing/{id}` failed on MySQL 8.0 with `Column 'price' in field list is ambiguous` (unqualified column next to the `requested` row alias), so no Partner could publish or change a rate. It was found by the local end-to-end run. The fix qualifies the columns and uses null-safe comparisons, and the version still moves only on a real change. Regression test against MySQL is in `MigrationUpgradeMySqlTest`. |
| Defect: stale Hindi after a rename | Renaming a category or service in English kept the old Hindi name. The server now drops an omitted Hindi value when its English source changes (`AdminController.hindiFollowing`, placed before the English assignment because MySQL assigns left to right). The Admin editors show a notice and clear an untouched Hindi value on rename unless "still matches" is ticked (`shared/hindiText.js`). Tests: MySQL (rename/keep/replace/blank), node (3), jsdom editor (4). |
| Defect: XML on the API classpath | firebase-admin 9.12 → google-cloud-storage pulled `jackson-dataformat-xml`, making Spring MVC accept and produce XML. It is excluded in `pom.xml`, and `JsonOnlyApiTest` guards it. This was caught by `LocalizedErrorAdviceTest`. |
| Local end-to-end | 59/59 lifecycle checks against the real API and the disposable MySQL schema `dialoo_e2e`, covering all four pricing types: FIXED_PRICE with approved additional work, HOURLY with rounding and rejected extra time, UNIT_BASED with an approved extra unit and the minimum enforced, and INSPECTION_QUOTE with arrival, quotation, approval and credit. Also covered: Start Code, payment, review, complaint, rebooking, and the negative cases (rejected, cancelled, manual expiry, wrong start code, wrong final amount, duplicate accept, duplicate review, intruder access, tampered quote token, unauthenticated). Invoices reconcile: labour + material + travel + tax − discount = total = booking total for every booking. Rejected and cancelled bookings produce no invoice. Scripts are in `tools/local-e2e/`. |
| Admin Hindi catalogue (API used by the editors) | 12/12 on the live stack. Create trims the text. An omitted value keeps it. An update replaces it. The public catalogue returns `name_hi`. Hindi search finds the service. A rename with the Hindi omitted falls back to English. A blank value clears it. Prices, visit fee and plan Hindi are unchanged. No historical translation was invented. |

### Final consolidated regression (executed once, on the final source)

| Suite | Result |
|---|---|
| `mvn -B clean verify` (MySQL 8.0.46 disposable instance + FFmpeg 9.1 on) | **137/137, BUILD SUCCESS, 0 skipped.** Includes fresh V1→V54 and the V52→V54 upgrade rehearsal. |
| `npm test` | 60/60 |
| `npm run test:ui` (jsdom) | 76/76 |
| `npm run build` | OK (existing chunk-size warning) |
| `npm audit` | 0 vulnerabilities |
| `flutter test` (debug mode) | **221/221** |
| `flutter analyze` | 62 **info**-level items, no warnings or errors: 51 `deprecated_member_use` (Flutter 3.50 deprecates `material.dart` in favour of `material_ui`) and 11 style hints. None are in files changed this session. No rules suppressed. |
| OSV-Scanner 2.7.1 + osv.dev batch API | Maven: 3 advisories left, none reachable (below). pubspec.lock (170 packages): none. package-lock.json (160): none. |

### Not done / not verified (precise reasons)

* **Signed-in Admin browser pass: DONE (after the user granted access to the local test password).** Signed in through the real password + OTP flow on 127.0.0.1. Every Admin page rendered with its own heading and data: Overview, Bookings, Providers, Users, Catalog, Locations, Offers & banners, Emergencies, Live tracking, Booking complaints, Media library, Portfolio moderation, Review moderation, Avatar library and Settings (Revenue mode FREE; plan Hindi name and feature fields). In the real service editor, adding a Hindi name saved it. Renaming in English showed the stale-Hindi notice with the old Hindi, and saving cleared it ("No Hindi name"). The editor sheet has no overflow at 375 px. Two defects were found and fixed:
  * **Admin console ignored URL changes.** Back/Forward and in-tab links such as `#catalog` changed the address but not the screen. `AdminApp.jsx` now follows `hashchange`.
  * **Duplicate React keys in the service editor.** The location-pricing panel and the pricing-policy form shared `key={editS.id}`, which React warns can duplicate or drop elements. They now have distinct keys, and the console is clean on reopen.

  Not exercised in the browser: banner and avatar uploads and evidence media (need Azure), and creating real exceptions or disputes.
* **Physical devices.** `adb devices -l` lists no device. Nothing about device behaviour or performance is claimed.
* **Release Gradle guards.** `flutter build apk --release` (negative test) was not run, as this session's policy forbids release builds. The guards are reviewed source only.
* **Performance instrumentation and N+1/polling work (requirement 10)** was not advanced this session. PERFORMANCE_REPORT.md is unchanged apart from a note.
* **Media renewal, tracking and notification lifecycle items** were not changed this session. Earlier coverage stands, and real Azure and Firebase acceptance is still external.

### External prerequisites (one checklist; nothing here was created or charged)

| # | Prerequisite | Needed for | What to provide (never commit it) |
|---|---|---|---|
| 1 | Non-production Azure Storage account + private container | Photo/video evidence, review media, banners, portfolio, Partner artwork | `AZURE_STORAGE_CONNECTION_STRING` (or `AZURE_STORAGE_ACCOUNT_URL` + managed identity), `AZURE_STORAGE_CONTAINER_NAME`. See AZURE_BLOB_SETUP.md. |
| 2 | Disposable Firebase project + service account | FCM delivery, token refresh, notification taps, role switches | `FIREBASE_CREDENTIALS_PATH` (path outside the workspace) or `FIREBASE_SERVICE_ACCOUNT_JSON`; matching `google-services.json` for a **test** app ID. |
| 3 | MSG91 test widget + one approved test phone | Real OTP timing (web and mobile widgets) | `MSG91_WEB_WIDGET_ID`, `MSG91_WEB_TOKEN_AUTH`, `MSG91_MOBILE_WIDGET_ID`, `MSG91_MOBILE_TOKEN_AUTH`, `MSG91_AUTH_KEY`, and the test number to receive OTPs. |
| 4 | Dialoo Android release key (existing) | Signed release build | `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. The file is git-ignored. No Dialoo key was found on this machine, and none was generated. The SCORAM key files are a different app and were not used. |
| 5 | Vivo and Samsung phones (USB debugging on) | Device acceptance and profile-mode timings | Connect them, accept the RSA prompt, then run `adb devices -l`. Testing uses `adb reverse tcp:8080 tcp:8080` against the local API. |

### User actions (consolidated)

1. (Done) Admin browser pass.
2. Connect the Vivo and Samsung devices (prerequisite 5).
3. Provide prerequisites 1–4 when you want those gates run. Each is used only against non-production resources.
4. Review the uncommitted changes in `G:\Narayanix\dialoo` and `G:\Narayanix\Dialoo_App`. Nothing was committed, pushed, deployed or built for release.

## Overall classification (earlier V53 session — superseded by the section above)

**SOURCE INCOMPLETE.** Dialoo V2.3 is not release ready and must not be declared COMPLETE.

The automated baseline is now green on real infrastructure, including the previously blocked Flutter, React-component, MySQL and FFmpeg suites. Financial concurrency is verified at whole-stack level for the decision, completion and invoice paths. Several approved source requirements, however, are still recorded as open in `IMPLEMENTATION_STATUS.md` (per-screen responsive/bilingual closure, media coverage on every surface, tracking/notification lifecycle items, performance instrumentation). Device, Firebase, Azure and MSG91 acceptance has not run. A UI closure pass then audited 28 Flutter screens automatically (narrow width, large text, Hindi) and the main React Customer/Partner screens at 320 px in a browser, and fixed the defects found (items 10–16). A V54 migration then added Hindi display names for categories, services and plans with Admin fields, and the audit now fails if a catalogue name shows in English in Hindi. Screens outside the automated pass and all device checks remain open.

## Environment actually used

| Tool | Version |
|---|---|
| Java | Temurin 21.0.13 |
| Maven | 3.9.16 |
| Node / npm | 22.19.0 / 10.9.3 |
| Flutter | 3.50.2 stable (Dart per SDK); `PUB_CACHE=G:\pub-cache`, `GRADLE_USER_HOME=G:\gradle-home` |
| FFmpeg / FFprobe | 9.1 essentials (`G:\Tools\FFmpeg\...`) |
| MySQL | 8.0.46. A **separate disposable instance** on `127.0.0.1:33306`, with its data dir at `G:\Narayanix\Backups\mysql_r13_disposable` and a random root password. The user's MySQL80 service was not touched. |
| Docker | not installed |
| ADB | 37.0.0. **No Android device attached** |
| Disk | C: 13 GB free (95% used), G: 298 GB free |

## Phase A — merge reconciliation: VERIFIED

* All 612 reference files are present locally and identical (line endings aside): 417 repo files plus 195 Flutter files. No missing files. No stray local source files.
* `V1`–`V53` (54 files) are **byte-identical** to the reference. Checksums are recorded in `G:\Narayanix\Backups\dialoo_v23_pre_20261213_164150\migration_sha256.txt`.
* `apps/mobile` is a Capacitor wrapper with no Dart. The active Flutter app is the standalone `G:\Narayanix\Dialoo_App`, which is not a git repository.
* The merged V53 work exists only as 137 **uncommitted** changes in `G:\Narayanix\dialoo` (branch `main`, HEAD `8e2230c`).
* Pre-change backup: `G:\Narayanix\Backups\dialoo_v23_pre_20261213_164150\` holds the uncommitted-file tar, the tracked diff, a Flutter app tar (build outputs excluded), HEAD and the migration checksums.

## Defects found and fixed in this session

| # | Severity | Defect | Fix | File |
|---|---|---|---|---|
| 1 | **Release-blocking** | The active Flutter app did not compile: `SessionState(error:)` received `Object`. Seven Flutter test files could not load. | Non-API restore failures are mapped to `ApiException` (timeout → `serverTimeout`, otherwise `unknown`). Tokens are kept and retry stays available. | `Dialoo_App/lib/features/auth/application/session_controller.dart` |
| 2 | High (UI) | `Flexible` sat directly inside a `Wrap` on every Partner comparison card's price line. This raises a ParentDataWidget assertion (red box in debug, broken parent data in release). | `Flexible` removed; the `Wrap` already bounds and wraps the text. | `Dialoo_App/lib/features/catalog/catalog_screens.dart` |
| 3 | Medium (test integrity) | `Revision13MySqlTest` never compiled (missing `partnerInstructions` argument), so it had never run. | Constructor call rewritten with labelled positions. | `apps/api/src/test/.../Revision13MySqlTest.java` |
| 4 | Medium (test integrity) | The Revision 13 booking fixture omitted the mandatory `providers.public_id` (NOT NULL since V4). | Unique fixture `public_id` added. | same |
| 5 | Medium (test integrity) | A Flutter widget test still expected the Partner to type a final amount at completion. The source intentionally confirms the server-authoritative total instead (Phase D). | Test now asserts the confirmation shows the server total with no editable amount. | `Dialoo_App/test/premium_layout_test.dart` |
| 6 | Low (test portability) | The localization-contract test hard-coded the archive layout `apps/Dialoo_App`. | It now resolves `DIALOO_FLUTTER_APP`, the in-repo layout or the standalone sibling, and fails loudly if none exists. | `apps/web/test/flutterLocalizationContract.test.mjs` |
| 7 | Low–Medium (security) | Spring created an unused in-memory user and printed its generated password to the log on every start (Render logs in production). | `UserDetailsServiceAutoConfiguration` excluded. Authentication is JWT-only. Re-verified: 0 occurrences in the startup log, protected endpoints still return 401. | `apps/api/src/main/java/com/narayanix/dialoo/DialooApplication.java` |
| 8 | Moderate (dev-only) | `npm audit` (live advisories) flagged vite 5.4.11 with many dev-server advisories. | Same-major patch bump to vite **5.4.21** (only the vite entry changed in the lockfile). The remaining advisories are listed under risks. | `apps/web/package.json`, `package-lock.json` |
| 9 | Low (analyzer) | Three `unused_result` and two `invalid_null_aware_operator` warnings. | Cleaned up with no behavior change. | `catalog_screens.dart`, `partner_portfolio.dart`, `tracking_screen.dart` |
| 10 | High (UI) | Partner profile service rows used `ListTile` with a long price as `trailing`; at 320 dp it overflowed in every language and text scale. | Replaced with an `InkWell` row: name `Expanded`, price capped at 42% width. Same checkout navigation. | `Dialoo_App/lib/features/catalog/catalog_screens.dart` |
| 11 | Medium (UI) | Partner job header (`ListTile` + trailing status chip) overflowed at 2.0× text. | Card with avatar, expanding name/service column and the chip below. | `Dialoo_App/lib/features/partner/partner_screens.dart` |
| 12 | High (localization) | Every server business error (≈180 messages: booking, quotation, OTP, media, pricing…) was shown in English to Hindi users on both clients. | API adds a reviewed Hindi `localizedError` when `Accept-Language: hi`; `error` stays the stable English text. Flutter and web send the header from the selected language and display the localized text; logic that matches errors still uses the English text. Server validation details are not appended in Hindi. | `apps/api/.../controller/LocalizedErrorAdvice.java`, `apps/api/src/main/resources/i18n/errors-hi.json` (new); `SecurityConfig.java` (CORS allow-list); Flutter `api_exception.dart`, `api_client.dart`, `providers.dart`, `common.dart`; web `shared/api.js` |
| 13 | Medium (localization) | MSG91 widget and client-created web errors (offline, OTP, location, maps) were English in Hindi mode. | Flutter shows app strings `err.otp`/`err.otpVerify` in Hindi; web `shared/localError.js` translates client-created messages. | `login_screen.dart`, `strings.dart`; web `localError.js` (new), `api.js`, `msg91.js`, `native.js`, `otpRequests.js`, `maps/googleMaps.js` |
| 14 | Medium (web) | `<html lang>` never changed from `en`, so Hindi users got English place-search/map language, shared offline-catalogue cache keys and wrong screen-reader pronunciation. | `CustomerApp` keeps `<html lang>` in step with the chosen language. | `apps/web/src/features/customer/CustomerApp.jsx` |
| 15 | Low–Medium (localization) | Partner subscription showed raw `ACTIVE`/`MONTHLY` codes and the server's English success text; web showed hardcoded “Page not found”, coupon “OFF”, and English aria-labels (language switch, Partner navigation, sheet Close, notifications). | Localized labels with passthrough for unknown codes; bilingual web strings. | `partner_screens.dart`, `strings.dart`; web `CustomerApp.jsx`, `Home.jsx`, `PartnerShell.jsx`, `shared/ui.jsx`, `shared/parts.jsx` |
| 17 | Medium (localization) | Category, service and plan names (and plan features) were English database data, so Hindi screens showed English names everywhere. | **V54** adds optional `name_hi`/`description_hi` (categories), `name_hi`/`description_hi` (services) and `name_hi`/`features_hi` (plans). It seeds reviewed Hindi only for rows that still carry the exact English text this project seeded. The API returns the `_hi` fields next to the English ones (`category_hi`, `service_name_hi`, `plan_hi`), search also matches Hindi, and Admin can edit all of them (blank clears; omitted keeps). Both apps show Hindi only in Hindi and fall back to English when blank. | `V54__catalogue_hindi_names.sql` (new), `R__reporting_views.sql` (`category_hi` on `v_provider_search`), `AdminController`, `CatalogController`, `BookingController`, `BookingService`, `ProviderController`, `ServicePricingController`, `PortfolioController`, `NearbyController`, `NotificationController`; web `ManagementPages.jsx`, `ui.jsx` (`loc`), `publicCatalogCache.js` and 9 screens; Flutter `core/localization/catalog_text.dart` (new) and 9 screens |
| 18 | Low (localization) | Web Partner plan card showed raw `ACTIVE`, “/mo”, “Free” and the server's English success text in Hindi. | Localized status, period and plan-change message (same keys as Flutter). | `apps/web/src/features/provider/ProviderDashboard.jsx` |
| 16 | Medium (regression guard) | Web location sharing decided “journey ended”/“already arrived” by regex on `e.message`, which becomes Hindi once errors are localized. | Matches on the stable English `e.code` first. | `apps/web/src/shared/useShareLocation.js` |

## New automated coverage added

* `apps/api/src/test/java/com/narayanix/dialoo/MigrationUpgradeMySqlTest.java` creates and drops its own throwaway schemas. It never uses Flyway clean, repair or baseline.
  * Fresh install V1→V54, `validate()` passes, every migration `SUCCESS`. Every seeded category, service and plan has a Devanagari Hindi name.
  * V53 → V54 upgrade: a category and a service renamed by an Admin before the upgrade get **no** Hindi name (no mismatched label); unchanged seed rows get theirs; plan prices, periods, limits and active flags, and service prices, are byte-for-byte unchanged (FREE mode untouched); `v_provider_search` exposes `category_hi`.
  * V52 → seed (users, category, provider, booking, invoice with all amounts, device token, Hindi notification) → V53, `validate()` passes. Every pre-upgrade column is unchanged, the new columns are NULL, and keyless legacy bookings remain possible.
* `apps/api/src/test/java/com/narayanix/dialoo/FinanceRaceMySqlTest.java` uses the real `BookingService`, `AdditionalWorkController` and `InspectionQuotationController` with real SQL and independent transactions. Notification and media side effects are stubbed. It reads committed rows afterwards.
  1. Approve vs reject of one additional-work request → exactly one decision, total consistent with it.
  2. Three concurrent duplicate approvals → idempotent, charge added once (₹500 → ₹700).
  3. Concurrent approvals of two different requests → no lost update (₹1000).
  4. Duplicate work submission with one request key → one row.
  5. Approval racing completion → one invoice. The invoice total equals `final_amount` and `total_amount`: either billed (₹700) or the request is EXPIRED (₹500).
  6. Three concurrent completions → one success, one invoice, one history row, `completed_jobs_count` +1.
  7. Quotation approve/reject/approve race → one terminal status. The price applies at most once (`version` check).
  * **Mutation check:** with the booking-row `FOR UPDATE` removed from `AdditionalWorkController`, tests 1, 3 and 5 fail (lost update ₹800 instead of ₹1000, both decisions succeeding, approved charge missing from total). The file was then restored byte-for-byte.
* `Dialoo_App/test/ui_closure_audit_test.dart`: 28 Customer and Partner screens (incl. 6 Customer and 5 Partner booking states, Partner dashboard, subscription, application, service pricing, profile with schedule/portfolio/reviews) × en/hi × text 1.0/1.3/2.0 at 320×640 = 168 tests. Each scrolls every list one viewport at a time and fails on any layout exception, on missing fixture content, or on English UI text in Hindi (allow-list: brand, codes, catalogue data). API calls go to an in-memory fixture adapter that mirrors the server's `localizedError`; nothing reaches the network. Mutation check: one hardcoded English label in Hindi failed exactly the affected case.
* `Dialoo_App/test/localized_error_test.dart` (3) and `apps/api/.../LocalizedErrorAdviceTest.java` (3): Hindi/English/malformed/`q=0`/unknown/2xx behaviour, and every catalogue key must exist verbatim in server source and be Devanagari.
* Web jsdom harness: 2 new cases (server `localizedError` shown with stable `code`; offline error in Hindi), plus 1 for V54 names (Hindi when entered, English fallback when blank, English stays English).
* `Dialoo_App/test/catalog_text_test.dart` (1): Hindi only in Hindi, blank/whitespace/missing falls back to English.
* The Flutter UI audit fixtures now carry English catalogue names with `_hi` values, and catalogue names were removed from the Hindi allow-list. Its first run after the change failed on three screens not yet converted (Checkout service list, Partner header category, profile category); those were fixed and are now covered.

## Test results (executed today)

| Suite | Command | Result |
|---|---|---|
| Backend full | `mvn -B clean verify` with disposable MySQL and FFmpeg env | **136 run, 0 failures, 0 errors, 0 skipped** — BUILD SUCCESS (re-run after V54) |
| incl. Revision13MySqlTest | real MySQL | 5/5 (first execution ever) |
| incl. StompSubscriptionTest, PushAuthorizationTest | | 1/1, 2/2 |
| incl. BookingVideoPosterTest | real FFmpeg/FFprobe | 1/1 (previously skipped: Linux default paths) |
| incl. MigrationUpgradeMySqlTest | real MySQL | 3/3 (fresh V1→V54, V52→V54, V53→V54 with Admin-renamed rows) |
| incl. FinanceRaceMySqlTest | real MySQL | 7/7 |
| React unit | `npm test` | **57/57** |
| React component (jsdom) | `npm run test:ui` | **72/72**, incl. Hindi password reset, expired-video renewal, attachment failure, late favourites after account switch |
| React build | `npm run build` | success (index chunk 499.7 kB / 150.7 kB gzip) |
| Flutter analyze | `flutter analyze` | **0 errors, 0 warnings**, 62 infos (all Flutter 3.50 `material.dart` deprecation / style; see risks) |
| Flutter tests | `flutter test` | **217/217** (45 existing + 168 UI audit + 3 localized-error + 1 catalogue text) |
| Live V53→V54 upgrade | local API on the disposable V53 schema | Flyway applied V54 and the reporting views in 1.4 s; API started in 29.3 s. `/categories`: 45/45 with `name_hi`; services, plans (prices unchanged: ₹0, ₹99) return Hindi; `/search/suggest?q=प्लंबर` and `?q=पंखा` find the category and service; `/providers?q=इलेक्ट्रीशियन` finds the Partner. Admin keep/clear rule checked directly in MySQL (omitted keeps, blank clears, text trimmed). Admin editors not exercised in a signed-in browser. |
| Live localized error | local API + curl | `GET /providers/999999` → `{"error":"Provider not found","localizedError":"पार्टनर नहीं मिला।"}` with `Accept-Language: hi`; unchanged without it |
| React 320 px audit (browser pane, local API + disposable schema, local test Partner) | DOM measurement | Customer Home, Explore, Bookings, Account, 404, login (en/hi); Partner dashboard and account, business-details sheet (en/hi); Admin sign-in: **0 elements outside the viewport, no document overflow**. Admin signed-in screens not audited. |
| API boot, empty schema | `java -jar dialoo-api.jar` | 54 migrations → V53, started in 56.5 s (cold, includes migration) |
| API boot, migrated schema | same | started in 31.2 s |
| HTTP smoke (local) | curl | health 200; public catalog/banners/OTP config 200; `/me`, `/admin/stats`, `/bookings/1` 401 without a token; foreign-origin CORS preflight 403; `X-Frame-Options: DENY`, `nosniff`, `Referrer-Policy: no-referrer` |

Baseline before fixes: backend test compilation failed; web unit 56/57; Flutter 7 test files failed to compile and 41 passed / 4 failed after the compile fix.

## Blocked / not executed (precise reasons)

| Item | Status | Reason |
|---|---|---|
| Physical device acceptance (Vivo, Samsung): startup, FCM, tracking, print/PDF, Hindi wrapping | BLOCKED | `adb devices` lists no attached device |
| Profile-mode startup and navigation timings (median/p95) | BLOCKED | needs a device; debug timings are not release evidence |
| Real FCM delivery | BLOCKED | needs an approved **disposable** Firebase project and test installation |
| Private Azure Blob signed links, poster deletion, cleanup accounting | BLOCKED | needs an approved disposable storage container |
| MSG91 OTP acknowledgement and SMS arrival | BLOCKED | needs approved test credentials and a test number. Local OTP config latency (not acknowledgement): median 9 ms, max 394 ms, n=10, warm, localhost |
| OWASP dependency-check (Maven) | NOT RUN | needs the NVD database download (an NVD API key is recommended). Not attempted. |
| `osv-scanner` for `pubspec.lock` | NOT RUN | not installed; downloading it needs your approval |
| End-to-end 28-step journeys on running clients | NOT RUN | needs devices and/or a browser session with seeded accounts |
| Per-screen UI closure | SOURCE IMPLEMENTED — VERIFICATION PENDING | Narrow/large-text/Hindi automated audit and React 320 px pass done (above). Still pending: physical-device check, Admin signed-in screens, receipts/complaints/review-media flows not in the audit. |
| Hindi catalogue names (categories, services, subscription plans) | SOURCE IMPLEMENTED — VERIFICATION PENDING | V54 + API + Admin + both apps done and automated-tested; needs a native Hindi speaker's review of the seeded wording, and a V53→V54 rehearsal on a sanitized production copy (Admin may have renamed rows: those correctly stay without Hindi until an Admin adds it). Not covered: receipts/invoices keep the booked English service name by design, coupons and rental/equipment categories have no Hindi fields. |

## Release-blocking configuration findings (not changed: need your keys)

* **Android release signing:** `Dialoo_App/android/app/build.gradle.kts` lines 58–61 still use `signingConfigs.getByName("debug")` for `release`, and there is no `android/key.properties`. A release APK/AAB built now would be debug-signed and unusable for Play updates. You need to configure your existing authorized upload key. No keys were created.
* **Production fallback URL:** `lib/core/config/app_config.dart` defaults `API_BASE_URL` to `https://dialoo.onrender.com/api/v1`. Every local or test `flutter run` must pass `--dart-define=API_BASE_URL=http://127.0.0.1:<port>/api/v1`, or it talks to production.

## Remaining risks (non-blocking unless noted)

* **vite/esbuild dev-server advisories** remain (vite ≤6.4.3: launch-editor on Windows rated high; esbuild ≤0.24.2 moderate). They affect only `npm run dev`, not the static `dist`. `npm run dev` binds `0.0.0.0`, so do not run it on untrusted networks. A full fix needs a vite major upgrade (with `@vitejs/plugin-react`) and regression testing.
* **Flutter 3.50 deprecation infos:** `package:flutter/material.dart` is deprecated in favor of `package:material_ui`. The app still compiles and tests pass. Migration is a planned dependency change, not done here.
* `flutter pub get` on SDK 3.50.2 updated four SDK-pinned transitive entries in `pubspec.lock` (`listen` added; `meta`/`test_api`-family patch versions). No direct dependency changed. The original lockfile is in the backup tar.
* Historical migrations emit duplicate-key warnings from `INSERT IGNORE` seed data and a MySQL `VALUES()` deprecation warning. Harmless today, and migrations may not be edited. A future MySQL 9 upgrade must be rehearsed.
* Legacy clients without a checkout proof or submission key can still create two identical bookings on retry. That is intentional, so legitimate repeat bookings are not rejected (see `BACKWARD_COMPATIBILITY.md`).
* Cold start of 56 s includes the first-time migration on a constrained machine. Render cold-start latency must be measured separately.
* **`R__reporting_views.sql` now needs V54** (`categories.name_hi`). Flyway always runs versioned migrations before repeatables, so a normal upgrade is safe. Do **not** start this build with `SPRING_FLYWAY_TARGET` below 54 (the older staging steps in `DATABASE_MIGRATIONS.md` must use the older release's code). The migration test's older-release stages skip repeatables for this reason.
* Booking snapshots keep the English service name at booking time; the Hindi name is shown only while that snapshot still equals the current English name, so an Admin rename never shows a mismatched Hindi label on old bookings.

## Where the changes are

The harness pinned this session to the git worktree `G:\Narayanix\dialoo\.claude\worktrees\dialoo-v2-3-final-e96ec5`, and a safety hook blocked direct edits to `G:\Narayanix\dialoo`. The exact uncommitted V53 state of `main` was mirrored into the worktree first (all 134 files plus 3 directories verified identical), then changed there. Flutter changes were made in place in `G:\Narayanix\Dialoo_App`. Nothing was committed or pushed.

Repository files changed in the worktree (copy these over the same paths in `G:\Narayanix\dialoo` to bring them into your main folder):

* `apps/api/src/main/java/com/narayanix/dialoo/DialooApplication.java`
* `apps/api/src/test/java/com/narayanix/dialoo/controller/Revision13MySqlTest.java`
* `apps/api/src/test/java/com/narayanix/dialoo/MigrationUpgradeMySqlTest.java` (new)
* `apps/api/src/test/java/com/narayanix/dialoo/FinanceRaceMySqlTest.java` (new)
* `apps/web/test/flutterLocalizationContract.test.mjs`
* `apps/web/package.json`, `apps/web/package-lock.json`
* `apps/api/src/main/java/com/narayanix/dialoo/controller/LocalizedErrorAdvice.java` (new), `apps/api/src/main/resources/i18n/errors-hi.json` (new), `apps/api/src/test/java/com/narayanix/dialoo/controller/LocalizedErrorAdviceTest.java` (new), `apps/api/src/main/java/com/narayanix/dialoo/config/SecurityConfig.java`
* `apps/web/src/shared/localError.js` (new), `apps/web/src/shared/api.js`, `msg91.js`, `native.js`, `otpRequests.js`, `maps/googleMaps.js`, `useShareLocation.js`, `ui.jsx`, `parts.jsx`; `apps/web/src/features/customer/CustomerApp.jsx`, `Home.jsx`; `apps/web/src/features/partner/PartnerShell.jsx`; `apps/web/test/ui/entry.jsx`
* `.claude/launch.json` (local dev-server preview config; optional)
* `FINAL_RELEASE_READINESS_REPORT.md` (new), `TEST_REPORT.md`, `SECURITY_AUDIT_REPORT.md`, `CHANGED_FILES.md`, `LOCAL_VERIFICATION_HANDOFF.md`, `IMPLEMENTATION_STATUS.md`

V54 files (repository and Flutter) are listed in `CHANGED_FILES.md` under “V54 Hindi catalogue names”.

Flutter files changed in place: `lib/features/auth/application/session_controller.dart`, `lib/features/auth/presentation/login_screen.dart`, `lib/core/network/api_exception.dart`, `lib/core/network/api_client.dart`, `lib/core/providers.dart`, `lib/core/widgets/common.dart`, `lib/core/localization/strings.dart`, `lib/features/partner/partner_screens.dart`, `lib/features/catalog/catalog_screens.dart`, `test/ui_closure_audit_test.dart` (new), `test/localized_error_test.dart` (new), `lib/features/profile/partner_portfolio.dart`, `lib/features/tracking/tracking_screen.dart`, `test/premium_layout_test.dart`, `pubspec.lock` (SDK-driven).

## Proposed deployment sequence (not executed)

1. Copy the worktree changes into `G:\Narayanix\dialoo`, review, and commit on a release branch (needs your approval).
2. Complete the open UI, media and tracking source items and run device acceptance.
3. Take an Azure MySQL backup, then rehearse V53 on a sanitized copy.
4. Deploy the API to Render. Flyway applies V53 (additive: one new table, nullable columns, one unique key) and V54 (additive: six nullable Hindi columns and guarded seed updates; no English, price or plan value changes), then re-creates the reporting views.
5. Deploy the web build, then release the Flutter build (V53 server first, per `BACKWARD_COMPATIBILITY.md`).

## Proposed release-build commands (not executed; need explicit approval)

```powershell
Set-Location "G:\Narayanix\Dialoo_App"
flutter build appbundle --release --dart-define=API_BASE_URL=https://dialoo.onrender.com/api/v1
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://dialoo.onrender.com/api/v1
```

## V2.3.0 release pass (2026-12-16/17) — supersedes the sections above

Full reports: `docs/release/v2.3.0/` (also delivered with the artifacts in `G:\Narayanix\Releases\Dialoo_V2.3.0`).
Classification: **RELEASE CANDIDATE — NOT RELEASE READY**. Pushed to `release/v2.3.0`; `main`/production untouched
because a push to `main` auto-deploys and migrates production without a verified backup. Signed APK/AAB built and
verified with the new release key. Device acceptance incomplete (USB link unstable; Samsung not connected).

Canonical Flutter source: **`apps/Dialoo_App`** in this repository. `G:\Narayanix\Dialoo_App` was the working copy it was
imported from; make further Flutter changes in the repository copy (keep `android/key.properties`, `android/local.properties`
and `android/app/google-services.json` local, they are git-ignored).
