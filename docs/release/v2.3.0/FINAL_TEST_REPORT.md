# Dialoo V2.3.0 — Final test report

Every result below was executed on the final source (branch `release/v2.3.0`) on 2026-12-16/17. Nothing is counted as
passed if it was skipped. Databases were disposable local MySQL 8.0.46 schemas only.

## Automated suites

| Suite | Command | Result |
| --- | --- | --- |
| Backend (all, incl. real MySQL) | `mvn clean verify` with `DIALOO_TEST_MYSQL_*` set | **146 / 146, 0 skipped**, BUILD SUCCESS |
| ↳ migration upgrades (fresh V1→V55, V52/V53→V55) | `MigrationUpgradeMySqlTest` | 3 / 3 |
| ↳ finance race / concurrency | `FinanceRaceMySqlTest` | 7 / 7 |
| ↳ revision-13 security on MySQL | `Revision13MySqlTest` | 5 / 5 |
| ↳ batched discovery policies = per-service (54 combinations) | `DiscoveryPoliciesMySqlTest` (new) | 1 / 1 |
| ↳ FFmpeg media processing (real FFmpeg 9.1) | `AttachmentProcessorTest` | 4 / 4 |
| ↳ notifications | `NotificationPerformanceTest` | 1 / 1 |
| ↳ 404/400/415 client errors | `ClientErrorStatusTest` (new) | 5 / 5 |
| Web unit | `npm test` | **60 / 60** |
| Web UI (jsdom) | `npm run test:ui` | **76 / 76** |
| Web production build | `npm run build` | OK, entry 16.78 kB (gzip 6.63 kB) |
| Web dependencies | `npm audit` | 0 vulnerabilities |
| Flutter tests | `flutter test` | **221 / 221** full suite before the font fix; after it, the new `button_font_test` (2) + UI audit + layout suites **179 / 179** |
| Flutter analyze | `flutter analyze` | 0 errors, 0 warnings, 62 info (51 Flutter 3.50 deprecations, 11 style) |
| Flutter integration tests | — | none exist in the project (`integration_test/` is empty) |

## Local end-to-end over HTTP (real API + disposable MySQL)

| Script | Result |
| --- | --- |
| `tools/local-e2e/journey.cjs`: FIXED, HOURLY, UNIT, INSPECTION lifecycles, quotation approve/reject, additional work, receipts, cancellation, rejection, negative/IDOR cases | **59 / 59**, run on V55 before and again after the JPA removal |
| `tools/local-e2e/hindi_admin.cjs`: Admin Hindi catalogue behaviour | **12 / 12** (twice) |
| Notification isolation on a 306k-row table | all checks passed (see `PERFORMANCE_REPORT.md`) |

## Release build verification (Android build-tools 37.0.0)

| Check | Result |
| --- | --- |
| Signature (`apksigner verify`) | universal + 3 ABI APKs verified (v2 scheme); AAB `jarsigner -verify`: verified |
| Certificate | CN=Dialoo, O=Narayanix, L=Lucknow, ST=Uttar Pradesh, C=IN; SHA-256 `B8:42:EF:C3:…:8D:CD:6B` (release key, not debug) |
| Package / version | `com.narayanix.dialoo`, versionName 2.3.0, versionCode 230 (ABI splits 1230/2230/4230) |
| Debuggable | no (`application-debuggable` absent; installed pkgFlags without DEBUGGABLE) |
| Cleartext | `usesCleartextTraffic=false` |
| API URL | `https://dialoo.onrender.com/api/v1` compiled in; release builds reject non-HTTPS |
| Install + launch on device | Vivo V2205, Android 14: the first build (pre-font-fix) installed and launched; the final rebuild from `d5eafca` is verified but not yet installed (device disconnected). See `PHYSICAL_DEVICE_TEST_REPORT.md` |

## Browser testing

The signed-in Admin browser pass (all 15 pages, Hindi editors, 375 px) was run in the V54 pass on 2026-12-13. The web
source changed after that only in the V55 code-splitting (`main.jsx`, `CustomerApp.jsx`, `Home.jsx`, `api.js`), which the
76 UI tests and the production build cover. A new customer/partner/admin browser pass was **not** repeated in this release pass.
