# V52 Revision 12 security review

| Source inspected | Finding and impact | Correction or open verification |
| --- | --- | --- |
| Flutter `core/network/api_client.dart`, `core/storage/token_store.dart`, `features/auth/application/session_controller.dart` | High. A pending GET could share a previous account’s result. Refresh or logout completion could overwrite newer credentials. | Session generation keys for authenticated GETs, request and response guards, session-scoped refresh rotation, serialized secure storage writes, and auth operation generation checks. Adapter regression in `test/session_request_isolation_test.dart`. Role-only changes without token replacement still require component-level cancellation. |
| Flutter `core/push/push_service.dart`, `core/push/push_host.dart`, API `DeviceController.java`, `NotificationController.java` | High. Push payloads could drive protected routes, and stale token removal matched the user without checking the role. | Owner and audience lookup gates navigation and foreground banners. The owned notification supplies the booking ID, which is separately checked. Device removal includes actor. Registration uses single flight, generation checks and cancellation. `PushAuthorizationTest.java` verifies controller predicates. Firebase and server-side ordering still require integration coverage. |
| API `service/FcmService.java` | Medium. Generic SDK exception messages could enter logs or delivery records. | Generic exceptions are recorded by type. Firebase provider error codes remain available. |
| Flutter `features/tracking/tracking_data.dart` and `tracking_screen.dart` | Medium. A retired socket could schedule retries or republish state. | Connection generation checks ignore callbacks from replaced sockets. Foreground return refreshes the snapshot. Real socket/REST transition tests are outstanding. |
| API `config/SecurityConfig.java` | Static inspection found stateless authentication, protected Admin paths, live Admin session validation, actor restrictions, configured CORS, frame denial, content type protection and referrer policy. | Production environment values, proxy headers and actual origin enforcement remain unverified. |
| API `service/BookingService.java`, `controller/BookingController.java`, `InspectionQuotationController.java`, `AdditionalWorkController.java` | Location and metered bookings require signed proofs. The legacy fixed-price path recalculates server-side. A signed proof validates the current pricing subject and expiry. It is reusable before expiry. Booking and decision rows use locking on financial paths. | Legacy clients remain supported. Single-use checkout or bounded idempotency design, concurrent approve/reject/completion tests, cross-account route tests and invoice reconciliation across a real migrated database remain open. |
| API `media/FeatureMedia.java`, `media/BookingPhotoService.java` | Source shows booking/dispute rechecks in evidence cleanup and poster deletion alongside video deletion. Blob and database writes span systems, so static reading does not prove recovery after partial failure. | Disposable Azure/MySQL rehearsals remain pending. No production mutations performed. |
| Web `src/shared/revenueProjection.js`, `features/admin/RevenueConfiguration.jsx`, API `RevenueConfigurationController.java` | Preview is inactive and save requires settings management. No new paid execution path. | Duplicate scheduling policy and transactional effective-date validation remain incomplete. |

## Remaining security source work

- Settlement and evidence race integration test source is still required for simultaneous quotation and additional-work decisions, reductions, completion, invoice reconciliation and cleanup racing dispute creation.
- Firebase registration cannot undo a POST the server already accepted before cancellation. The upsert can still race an older in-flight registration. Fully fencing server writes across account or role handoff requires a server-side ordering or installation association strategy and an integration test.
- Complete file-level review remains open for React auth/cache and media recovery, Admin permissions, OTP verification and rate limits, receipt read authorization, STOMP subscriptions, historical reconciliation, and deployment secret defaults.
- Dependency audit was not executed. From `apps/web` run `npm audit` after `npm ci`. From `apps/api` run `mvn org.owasp:dependency-check-maven:check` with approved vulnerability feed access. From `apps/Dialoo_App` run `flutter pub outdated` for version inventory and scan the resolved lockfile with an approved advisory scanner, for example `osv-scanner scan source --lockfile=pubspec.lock`. The Flutter inventory alone is not a vulnerability scan.

## V53 Revision 13 file-level findings

| Inspected path | Finding and disposition | Coverage |
| --- | --- | --- |
| DeviceController, FcmService, Flutter PushService and PushHost | High. Unordered registration and legacy token takeover were possible. V53 row-locked installation revisions reject stale operations, isolate owned token rows, and disable rotated tokens in the same transaction. Managed-device OS text is generic to limit exposure from previously queued delivery. | Revision13MySqlTest added. Flutter storage reset and real Firebase delivery remain unverified. Legacy clients without an installation capability retain their previous behavior on unmanaged tokens. |
| BookingController, BookingService, CustomerController, JwtService | High. Replay could create a second booking and consume attachments/coupons again. A signed proof identifies a submission, the owning user row serializes writes, and V53 stores the unique submission key and payload digest within the booking transaction. Retry returns the existing booking within 24 hours before touching drafts. Digests are stripped from detail responses. | Revision13MySqlTest exercises the controller transaction with a stub booking service. Whole-stack signed replay, stale quote scenarios, legacy no-key duplicate submissions, and accounting races remain open. |
| OtpService, LoggingSmsSender, AuthController, AdminBootstrapConfig | High. Concurrent verification could ignore a failed conditional consume and both requests could succeed. Verification now requires exactly one changed row and checks expiry and the attempts cap atomically; failed attempts are capped. Logging sender masks phone and omits OTP. JWT secret has no built-in default. Bootstrap requires explicit credentials; bootstrap phone logging and a shared distributed issuance limiter remain open. | Concurrent use source in Revision13MySqlTest. Issuance cooldown queries are separate statements, so concurrent issuance still needs DB serialization. |
| StompAuthInterceptor, WsUser | High. A booking participant using the opposite actor, or an expired session, could start a new tracking subscription. New subscriptions require a matching actor and unexpired token except for audited staff ownership override. User queues use the known destinations. | StompSubscriptionTest added. Existing subscriptions surviving token expiry still need enforcement and runtime testing. |
| AdditionalWorkController, InspectionQuotationController, FeatureMedia | Receipt and gallery reads gate on an authorized booking before loading detail. Related evidence is fetched in batches using only parent IDs returned by that authorized query. | Runtime media renewal, ownership, dispute hold, poster and cleanup races still need isolated Azure/MySQL execution. |
| SecurityConfig, application.yml, RevenueConfigurationController | Configured origins remain explicit and CORS now accepts the idempotency header. Proposal writes require settings permission and serialize overlap validation. No proposal activates billing. | Revenue MySQL case added. Production proxy/origin configuration, React cache review, full Admin endpoint review and dependency resolution are still open. |

## Local audit additions — 2026-12-13

| Severity | Finding | Path | Status / evidence |
|---|---|---|---|
| Low–Medium | Spring generated an unused in-memory user and logged its password on every start | `apps/api/src/main/java/com/narayanix/dialoo/DialooApplication.java` | Fixed: `UserDetailsServiceAutoConfiguration` excluded. Startup log shows 0 occurrences; protected endpoints still return 401. |
| Moderate (dev only) | vite 5.4.11 dev-server advisories (fs.deny bypasses, cross-origin reads) | `apps/web/package.json` | Patched to 5.4.21. Still open: vite ≤6.4.3 launch-editor (Windows, rated high) and esbuild ≤0.24.2. Dev server only, but `dev` binds 0.0.0.0. Needs a reviewed vite major upgrade. |
| High (release config) | Release build type signed with debug key | `Dialoo_App/android/app/build.gradle.kts:58-61` | Open: needs the authorized upload key. |
| Info | OTP values are not logged; the dev SMS sender masks the number | `LoggingSmsSender.java` | Verified by source review and log inspection |
| Info | CORS rejects foreign origins (preflight 403); allowed origin echoed only for `FRONTEND_ORIGIN` | `SecurityConfig.java` | Verified with curl against the local API |
| Info | Security headers: `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store` | API responses | Verified locally |
| Verified | Financial decision/completion/invoice serialization under real concurrency | `FinanceRaceMySqlTest.java` | 7/7, with a mutation check |

Not run: OWASP dependency-check (needs NVD data), osv-scanner (not installed). `npm audit` ran with live advisory data.

## V54 final local closure — dependency and configuration audit (2026-12-13)

Advisory data came from OSV-Scanner 2.7.1 (official release) and the osv.dev batch API against the resolved Maven tree (`mvn dependency:tree`, 253 artifacts including transitive and test scope), `pubspec.lock` (170) and `package-lock.json` (160). It was retrieved live on 2026-12-13.

| Ecosystem | Before | After | Change |
|---|---|---|---|
| npm (web) | Vite 5 dev-server advisories | **0** (`npm audit` and OSV) | Vite 6.4.6, esbuild 0.25.12 (exact pins, no `--force`). Dev/preview bound to 127.0.0.1. |
| Maven (api) | 182 advisories in 36 packages (Spring Boot 3.4.3 line) | **3**, not reachable | Spring Boot 3.5.16; azure-identity 1.19.1; azure-storage-blob 12.37.3; firebase-admin 9.12.0; pins for Tomcat 10.1.63, Jackson 2.21.7, Netty 4.1.137.Final, Log4j API 2.25.5, HttpClient5 5.6.3/HttpCore5 5.4.3, OpenTelemetry 1.67.0, Guava 33.7.2-jre. |
| pub (Flutter) | 0 | 0 | — |

Remaining Maven advisories (fixed only in Spring Framework 7.0.9, i.e. Spring Boot 4.x, a major upgrade not done blindly):

* GHSA-549f-4rpc-3rw9 (spring-web `EscapedErrors` XSS): needs server-rendered views with `BindStatus`. Dialoo renders none.
* GHSA-j9f9-w8pj-32f8 (spring-webmvc SSE fragment rendering): no `SseEmitter`/`FragmentsRendering` in the source.
* GHSA-pc63-qcmh-9cmg (spring-webmvc `XsltView` path limitation): no XSLT views.

A source search for these types found no usages. Netty `netty-transport-native-*` hits (GHSA-w573-9ffj-6ff9) were a scanner false positive: the platform classifier was read as the version, and the resolved 4.1.137.Final is past the 4.1.135 fix.

New finding fixed: the firebase-admin upgrade brought `jackson-dataformat-xml` (through google-cloud-storage), which makes Spring MVC accept XML request bodies and answer in XML. It is excluded in `pom.xml`, and `JsonOnlyApiTest` fails if it comes back.

Configuration: the Flutter app no longer silently targets production (debug/test default to the local API; release requires explicit configuration, https only). The backend has no production defaults. The local API was bound to 127.0.0.1 for testing. The Android release signing guard refuses to sign a release with the debug key unless `DIALOO_ALLOW_DEBUG_SIGNING=true` is set deliberately; `key.properties`, `*.jks` and `*.keystore` are git-ignored. No credentials were printed or committed.
