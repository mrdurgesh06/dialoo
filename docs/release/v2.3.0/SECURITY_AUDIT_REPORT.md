# Dialoo V2.3.0 — Security audit report

Scope: the V2.3.0 source (API, React web/Admin, Flutter app) as committed on branch `release/v2.3.0`.
"Verified" means exercised by a test or a live local request in this release pass or the V54 pass (2026-12-13).
"Reviewed" means read in source without a dedicated test. No production system was probed.

## Result

No open critical or high-severity issue was found in Dialoo's own code. Three framework advisories remain, all
unreachable in Dialoo (below). Two medium items were fixed in this pass.

## Fixed in this release pass (2026-12-16)

| Severity | Issue | Fix | Evidence |
| --- | --- | --- | --- |
| Medium | Unknown routes and malformed input (bad path variable, missing parameter, broken JSON) returned **500** and wrote an ERROR log with a stack trace. Log flooding and misleading monitoring; the response leaked nothing. | `ApiExceptionHandler`: 404 for unknown routes, 400 for missing/mistyped/unreadable input (names only, values never echoed), 415 for wrong content type. | `ClientErrorStatusTest` (5 tests); live: 404/400/400/400 on the four probes |
| Low | `commons-logging` 1.2 (via firebase-admin → httpclient 4) conflicted with spring-jcl. | Excluded; spring-jcl provides the API. | Startup warning gone; dependency tree has no commons-logging |
| Low | Mockito self-attached as a dynamic agent (JDK 21 warning; will be blocked in future JDKs). | Surefire loads Mockito as a declared `-javaagent`. | Warning absent from the 146-test run |
| Low | Debug/profile Android builds could not reach a local API over `adb reverse` without weakening the global cleartext flag. | Debug/profile-only network security config allowing cleartext to 127.0.0.1/localhost only; release keeps `usesCleartextTraffic=false`. | Release APK manifest check (see test report) |

## Dependency vulnerabilities

| Ecosystem | Result | Source |
| --- | --- | --- |
| npm (web, 160 packages) | 0 | `npm audit`, 2026-12-16 |
| Maven (API) | 182 advisories → 3 remaining, not reachable | OSV-Scanner 2.7.1 + osv.dev, V54 pass; Spring Boot 3.5.16, patched Tomcat 10.1.63, Jackson 2.21.7, Netty 4.1.137, Log4j 2.25.5, HttpClient5 5.6.3, Guava 33.7.2 |
| pub (Flutter, 170 packages) | 0 | OSV-Scanner, V54 pass |

The 3 remaining Maven advisories are fixed only in Spring Framework 7 / Spring Boot 4 (a major upgrade, deferred):
spring-web GHSA-549f-4rpc-3rw9, spring-webmvc GHSA-j9f9-w8pj-32f8 and GHSA-pc63-qcmh-9cmg. They concern XSLT views,
server-sent-event fragments and `EscapedErrors` rendering; Dialoo is a JSON-only REST API and uses none of them (source
search empty). A Netty native-transport hit was a scanner false positive (classifier read as version). The API is
JSON-only: `jackson-dataformat-xml` is excluded and `JsonOnlyApiTest` guards it.

Deprecated APIs: the compile with `-Xlint:deprecation` reports no deprecated usage in Dialoo code, including the
Firebase Admin initialisation (`FirebaseOptions.builder().setCredentials(GoogleCredentials.fromStream(...))`).

## Area-by-area

| Area | Status | Evidence |
| --- | --- | --- |
| JWT / refresh lifecycle | Verified | token_version revocation; a logged-out session gets 401 (seen live: the E2E logout step invalidated the benchmark token) |
| Role isolation (customer / partner / staff) | Verified | `/partners/nearby` requires ACTOR_CUSTOMER (401 anonymous); notification audience filtering per actor; Admin permission checks (`perm.require`) |
| IDOR on notifications | Verified | other user's row: GET 403, PATCH read → no effect, on a 306k-row table |
| IDOR on bookings, quotes, additional work | Verified | `BookingResponseSecurityTest`, `Revision13MySqlTest`, E2E negative cases (59/59) |
| SQL injection | Reviewed | all SQL via JdbcTemplate placeholders; dynamic fragments are fixed strings or `?` lists (incl. the new `IN (?,…)`) |
| XSS | Reviewed | React escapes by default; error messages do not echo input (new handler names fields only) |
| OTP rate limiting / replay | Verified | 429 cooldown on repeated OTP send (hit live during E2E); OTP values never logged (masked phone in dev log) |
| Booking / payment manipulation | Verified | price snapshots immutable; FREE mode; `FinanceRaceMySqlTest` 7/7 concurrent finance cases |
| Pricing / quotation tampering | Verified | partner rate bounds from location policy; E2E rejects out-of-range rates |
| WebSocket authentication | Reviewed | `StompAuthInterceptor` requires a valid JWT on CONNECT |
| FCM installation ownership | Verified | V53 fencing; `PushAuthorizationTest` |
| Azure private Blob / signed URLs | Reviewed + unit | private container, short-lived SAS; **not exercised against a real Azure account** |
| Media upload validation | Verified | `AttachmentProcessorTest` with real FFmpeg (4/4), size/type limits |
| Secrets in source | Verified | pattern scan of all 430 files to be committed: 0 hits; `local.properties`, `key.properties`, `google-services.json`, keystores, and a stray "map key.txt" excluded |
| CORS / HTTPS | Reviewed | CORS from `FRONTEND_ORIGIN` only; Android release HTTPS-only; Flutter release refuses non-HTTPS API |
| Admin authentication | Verified | password + OTP; signed-in Admin browser pass (V54) |
| Logging | Verified | dev SMS log masks the phone; no tokens/OTPs in logs; client errors no longer logged as ERROR |
| Production config | Reviewed | `render.yaml`: OTP_DEV_MODE=false, no demo Flyway location, JWT_SECRET generated; app default OTP_DEV_MODE=false |

## Not covered / open

- Azure Blob, Firebase and MSG91 were not exercised against real (test) accounts: no non-production credentials were provided.
- No automated DAST/penetration scan was run.
- `render.yaml` keeps `plan: free` (instance sleeps; 512 MB). Not a vulnerability, but an availability risk for real users.
