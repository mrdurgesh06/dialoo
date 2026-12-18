# V2.2 final source test report

| Check | Actual result |
| --- | --- |
| Maven tests | Maven did not reach test execution. The offline run was missing imported BOMs such as `io.netty:netty-bom:4.1.118.Final`. The online retry through the existing Maven Central relay downloaded that BOM and other metadata but timed out while retrieving `io.prometheus:prometheus-metrics-bom:1.3.6` (exit 124). |
| Java 21 and JUnit Console | All current Java sources and test sources compiled directly. 81 tests passed, including metadata authorization and audit, replacement failure, reference protection, retention, and public artwork scope. |
| React unit tests | 40 passed. |
| React UI tests | 60 passed, including artwork fallback and appearance cache invalidation. |
| React production build | Passed. |
| Dart analysis | No issues found. |
| Flutter tests | 42 passed, including the compact active-booking artwork check. |
| Flyway migration preservation | V1–V31 match `Dialoo_V2_2_Media_and_Artwork_Checkpoint(1).zip` byte-for-byte. V32 is new. |
| Isolated MySQL and external acceptance | Pending. No MySQL server or Docker runtime was available locally. See DEVICE_TEST_CHECKLIST.md for Azure, managed identity, MSG91, Firebase, native camera, GPS, and end-to-end booking checks. |

223 automated checks passed across the four executed test suites. No deployment, GitHub push, production database access, live Azure mutation or final APK build occurred.

## V2.3 checkpoint results

| Check | Result |
| --- | --- |
| Java 21 production source compilation | Passed using bundled dependency JARs |
| Backend JUnit subset | 67 passed including 3 checkout regressions |
| Backend tests requiring Mockito or Spring Test | 6 test classes excluded from the direct run because test dependencies were unavailable |
| React unit | 40 passed |
| React UI | 63 passed including selected-service quote checks |
| React production build | Passed |
| Flutter analysis and tests | Pending. Automatic approval review blocked offline dependency resolution after flagging cloud metadata endpoint access. |
| Flyway SQL | V1–V32 checked byte-for-byte against the uploaded ZIP. V33 execution pending on isolated MySQL. |
| Physical devices, staging integrations and latency measurement | Pending |

The checkout regressions cover exact service pricing versus a different general rate, stale/expired quotes, selection and account binding, and rejection of both lower and higher completion overrides.

## V35 continuation verification

| Check | Executed | Passed | Failed | Skipped or blocked |
| --- | --- | --- | --- | --- |
| Java JUnit direct subset | 68 | 68 | 0 | Six Mockito/Spring Test classes were outside the available classpath. |
| Full Maven | 0 | 0 | 0 | Offline Maven stopped before tests. Spring Boot parent POM was absent. |
| React unit | 40 | 40 | 0 | 0 |
| React UI | 63 | 63 | 0 | 0 |
| React production build | 1 | 1 | 0 | 0 |
| Flutter analysis and tests | 0 | 0 | 0 | 161 of 170 cached package roots referenced by the prior package configuration were missing. |
| Dart syntax parser | 11 changed Dart files | 11 | 0 | Package-level analysis was unavailable. |
| Isolated MySQL and device acceptance | 0 | 0 | 0 | MySQL/Docker and physical devices were unavailable. |

The new backend regression checks that even a price-preserving policy version update invalidates a prior quote. The 171 passing automated tests comprise 68 backend, 40 React unit and 63 React UI checks. They do not exercise V34–V35 SQL against a live MySQL instance or establish Flutter runtime behavior.

### Local dependency and test commands

From `apps/api`, run `mvn test` with Java 21 using Maven Central or an approved company mirror. From `apps/web`, use `npm ci`, `npm test`, `npm run test:ui` and `npm run build`. From `apps/Dialoo_App`, use `flutter pub get` with the approved Dart/Flutter package repository, then `flutter analyze` and `flutter test`. An already populated cache can use `flutter pub get --offline`. The previous Flutter resolution attempt was blocked after automatic review flagged cloud metadata. This continuation checked cache paths and ran the local Dart parser. It did not retry that dependency-resolution command or access a metadata endpoint.

## Latest authoritative verification — V36

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java production compilation | 1 | 1 | 0 | Used Java 21 compiler module and retained runtime JARs. |
| Direct additional-work arithmetic assertions | 4 | 4 | 0 | Rounding, allowed total, zero rejection, overflow rejection. |
| React unit suite | 40 | 40 | 0 | Existing dependency-free tests. |
| Maven/JUnit | 0 | 0 | 0 | Maven and JUnit dependency cache unavailable. Two new JUnit test methods are included for local execution. |
| React UI and build | 0 | 0 | 0 | Commands stopped before tests or bundling. The prior dependency directory is unavailable, including esbuild and Vite. |
| Flutter analysis, syntax checks and tests | 0 | 0 | 0 | Flutter and Dart SDK paths from the previous workspace are unavailable. |
| Isolated MySQL and device acceptance | 0 | 0 | 0 | MySQL, Docker and physical devices unavailable. |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V35 compared against the V35 checkpoint. |

Use the dependency and test commands above in an authorized development environment. Do not treat prior checkpoint results as V36 regression results.

## Latest authoritative verification — V37

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java production compilation | 1 | 1 | 0 | Java 21 compiler module with retained runtime JARs. |
| Direct monetary assertions | 8 | 8 | 0 | Four V37 metered assertions and four V36 additional-work assertions executed on V37. |
| React unit suite | 40 | 40 | 0 | Existing dependency-free checks. |
| Maven/JUnit | 0 | 0 | 0 | Maven and JUnit dependencies unavailable. New JUnit source covers pricing calculations and basis binding for later execution. |
| React UI and build | 0 | 0 | 0 | Commands attempt startup but cannot load esbuild or Vite. |
| Flutter analysis and tests | 0 | 0 | 0 | Flutter and Dart SDK unavailable. |
| MySQL migration/concurrency and device acceptance | 0 | 0 | 0 | MySQL, Docker and physical devices unavailable. |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V36 checked against the V36 source ZIP. |

Local commands remain in the previous verification sections. No dependency resolution was attempted against a disallowed network destination.

## Latest authoritative verification — V39

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java 21 production compilation | 1 | 1 | 0 | Retained runtime JARs and Java compiler module. |
| Direct monetary assertions | 13 | 13 | 0 | Four metered, four additional-work and five inspection/extra-time assertions. |
| React unit suite | 40 | 40 | 0 | Existing Node tests. |
| Maven/JUnit | 0 | 0 | 0 | Maven and JUnit dependencies unavailable. New JUnit source is included. |
| React UI and production build | 0 | 0 | 0 | jsdom and Vite unavailable. Commands stopped before execution. |
| Flutter analysis/runtime | 0 | 0 | 0 | Flutter/Dart unavailable. |
| MySQL and concurrency integration | 0 | 0 | 0 | No MySQL/Docker executable in workspace. |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V37 compared with the V37 ZIP. |

Run `mvn test`, `npm ci && npm test && npm run test:ui && npm run build`, and `flutter pub get && flutter analyze && flutter test` in the relevant application directories with the approved toolchains. MySQL checks are in DATABASE_MIGRATIONS.md.

## Latest authoritative verification — V40

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java 21 production compilation | 1 | 1 | 0 | Compiler module with retained runtime JARs. |
| Direct monetary assertions | 13 | 13 | 0 | Re-executed against compiled V40. |
| Node unit suite | 43 | 43 | 0 | Includes 3 new OTP configuration/submission tests. |
| React UI and production build | 0 | 0 | 0 | Commands stopped before execution because jsdom and Vite were unavailable. |
| Maven/JUnit | 0 | 0 | 0 | Maven and test dependencies unavailable. |
| Flutter and Android integration | 0 | 0 | 0 | Flutter/Dart and SDK unavailable. |
| Isolated MySQL and integration races | 0 | 0 | 0 | No MySQL or Docker available. |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V39 compared against the V39 package. |

On a supported local machine run `mvn test`, `npm ci && npm test && npm run test:ui && npm run build` and `flutter pub get && flutter analyze && flutter test` from their app directories. Use the migration and device checklists before considering release. No production services were used for validation.

## Latest authoritative verification — V43

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java 21 production source compilation | 1 | 1 | 0 | Direct compiler module against retained runtime JARs. |
| Direct assertions | 20 | 20 | 0 | 13 prior arithmetic checks plus 3 reduction and 4 location rate-bound checks, all rerun on V43. |
| Node unit tests | 43 | 43 | 0 | Existing suite re-executed. |
| Full Maven/JUnit | 0 | 0 | 0 | Maven/JUnit dependencies unavailable; new JUnit source retained. |
| React UI and build | 0 | 0 | 0 | Commands stopped before tests or build because jsdom and Vite were missing. |
| Flutter/Android | 0 | 0 | 0 | Flutter/Dart/mobile toolchains unavailable. |
| Isolated MySQL and integration races | 0 | 0 | 0 | MySQL and Docker unavailable. |
| Byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V40 preserved byte-for-byte against V40. |

From the API project run `mvn test`. From the web project run `npm ci && npm test && npm run test:ui && npm run build`. From the Flutter project run `flutter pub get && flutter analyze && flutter test`, and use the Android build guide for approved device verification. Follow the disposable database rehearsal below and do not reuse prior test counts for release acceptance.

## Latest authoritative verification — V45

| Check | Executed | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: | --- |
| Java 21 production compilation | 1 | 1 | 0 | Compiler module and retained runtime jars. |
| Direct arithmetic and rate-bound assertions | 29 | 29 | 0 | Includes nine new tax assertions. |
| Node unit suite | 43 | 43 | 0 | Existing dependency-free suite rerun. |
| Full Maven/JUnit | 0 | 0 | 0 | Maven and test dependencies unavailable. |
| React UI/build | 0 | 0 | 0 | Commands stopped before execution due to missing jsdom and Vite. |
| Flutter/Android | 0 | 0 | 0 | SDK unavailable. |
| MySQL concurrency, authorization and Azure cleanup | 0 | 0 | 0 | Disposable MySQL/Docker and test Azure unavailable. |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | V1–V43 compared to V43. |

Run mvn test from apps/api. Run npm ci, npm test, npm run test:ui and npm run build from apps/web. Run flutter pub get, flutter analyze and flutter test from apps/Dialoo_App. Verify isolated migrations and physical devices before release. Startup and OTP latency were not measured.

## Latest authoritative checks — V46

| Check | Executed | Passed | Failed | Skipped | Blocked |
| --- | ---: | ---: | ---: | ---: | --- |
| Java 21 production compilation | 1 | 1 | 0 | 0 | |
| Node unit suite | 43 | 43 | 0 | 0 | |
| Migration byte comparison and ZIP integrity | 2 | 2 | 0 | 0 | |
| Full Maven/JUnit, including the new inclusive rounding test | 0 | 0 | 0 | 0 | Maven and test dependencies unavailable |
| React UI and production build | 0 | 0 | 0 | 0 | jsdom and Vite unavailable |
| Flutter/Android | 0 | 0 | 0 | 0 | Flutter SDK unavailable |
| MySQL and Azure integration, authorization and concurrency | 0 | 0 | 0 | 0 | Disposable services unavailable |

Use the local commands in the V45 section and the V46 migration rehearsal. No startup or OTP latency measurements or physical-device acceptance were performed.

## Latest authoritative checks — V47

| Check | Executed | Passed | Failed | Skipped |
| --- | ---: | ---: | ---: | ---: |
| Java 21 production source compilation | 1 | 1 | 0 | 0 |
| Direct inspection credit arithmetic assertions | 8 | 8 | 0 | 0 |
| Node unit tests | 43 | 43 | 0 | 0 |
| V1–V46 byte comparison and ZIP integrity | 2 | 2 | 0 | 0 |

Blocked checks with zero executed include Maven/JUnit, React UI/build, Flutter analyze/tests, Android integration, isolated MySQL migrations and concurrency, isolated Azure cleanup and authorization integration. Maven, Flutter, MySQL and Docker are absent. The web dependency link is dangling. See V45 for local commands, and run `mvn -Dtest=BookingTaxTest test` from `apps/api` for the rounding and inspection tax regressions. Physical-device acceptance and performance measurements remain external.

## V48 verification

Java 21 main source compilation passed. The direct inspection-tax runner was rerun and passed 8 assertions. The Node suite passed 45 tests, including 2 new offline storage tests. ZIP integrity and V1–V47 byte comparison passed. No failed or skipped tests in the executed Node suite.

React UI/build dependencies remain unavailable. Maven, Flutter, Android tooling and isolated MySQL and Azure are unavailable here. Run `npm ci && npm test && npm run test:ui && npm run build` in `apps/web`, `mvn test` in `apps/api`, and `flutter pub get && flutter analyze && flutter test` in `apps/Dialoo_App`. Use the V48 migration rehearsal to check SQL, concurrency and Azure cleanup against disposable infrastructure. Vivo/Samsung and latency acceptance remain unperformed.

## V49 checkpoint checks

Java 21 production source compilation passed. Three direct original-component allocation assertions passed. All 45 Node unit tests passed, with zero failures and zero skips. ZIP integrity and V1–V48 byte comparison passed.

Full Maven/JUnit, React UI/build, Flutter/Android and isolated MySQL/Azure remain blocked by the same missing tooling/dependencies described in V48. Run `mvn -Dtest=AdditionalWorkAmountsTest test` in `apps/api` for component arithmetic. Use the V49 migration rehearsal and V48 local commands for the remaining checks. No device acceptance or latency measurements were performed.

## V50 checkpoint checks

Java 21 production compilation, one direct scoped quote signature assertion, 45 Node tests, ZIP integrity, and V1–V49 byte comparison passed. No Node failures or skips. Maven/JUnit, React UI/build, Flutter/Android, MySQL, Azure and device acceptance remain unverified. See the exact V48 commands and V49–V50 rehearsal steps. No new latency measurements were collected.

## V51 checkpoint verification

Java 21 production compilation passed. Node tests passed 46/46, including one new service worker interception test. Service worker syntax, ZIP integrity and V1–V50 byte comparison passed. Flutter/Android, Maven/JUnit, React UI/build, isolated MySQL/Azure, financial concurrency and device tests were not executed. Use `mvn test` in apps/api, `npm ci && npm test && npm run test:ui && npm run build` in apps/web, and `flutter pub get && flutter analyze && flutter test` in apps/Dialoo_App. Use the disposable migration rehearsals for authorization, cleanup and transaction verification. No performance measurements were collected.

## V51 client continuation verification

Java 21 production compilation and Node 48/48 passed, including two new banner-cache tests. ZIP integrity and Flyway V1–V51 byte comparison passed. Flutter, Android print integration, full Maven/JUnit, React UI/build, isolated MySQL/Azure and device acceptance remain unexecuted. Use the preceding exact local commands and V49–V51 isolated rehearsals. For Android print on Vivo/Samsung, open a completed receipt, choose Print receipt / save PDF and verify the PDF, Hindi wrapping, payment label and totals match the server receipt. No APK was built or latency measurements taken.

## V51 Revision 3 verification

Node unit tests passed 49/49 and service worker syntax passed. ZIP integrity and V1–V51 byte comparison passed. This revision did not change Java source. React UI/build, Maven/JUnit, Flutter analysis/tests, Android integration, isolated MySQL/Azure, authorization and financial concurrency were not run. Use the local commands in the preceding sections and the V49–V51 isolated rehearsals. Device acceptance, including Android print/PDF totals, manual payment labels, Hindi wrapping, and receipt consistency on Vivo/Samsung, remains pending. No latency results were collected.

## V51 Revision 4 checks

49 Node tests, service worker syntax, ZIP integrity and V1–V51 byte comparison passed. New Dart and JSX integrations require runtime verification. Backend Java was unchanged and was not recompiled in this run. Use the preceding exact local commands and disposable V49–V51 rehearsals. Android Print / Save PDF on Vivo and Samsung remains pending, including server totals, Hindi wrapping and manual payment label checks. No latency benchmarks were run.

## V51 Revision 5 checks

Java 21 production compilation passed. Node tests passed 50/50, including explicit artwork opt-in and stale version rejection. Service worker syntax, V1–V51 byte comparison and ZIP integrity passed. Full Maven/JUnit, React UI/build, Flutter analyze/tests, Android print, isolated MySQL/Azure, financial authorization/concurrency and physical device checks were not executed. Use the preceding local commands and isolated rehearsals. With disposable Azure, verify opted-out, inactive, expired, wrong-audience and oversized artwork returns no bytes. Verify opted-in artwork survives app restart offline, expires, and is replaced after publishing a new version. No latency metrics were collected.

## V51 Revision 6 checks

51 Node tests passed, including new Flutter translation-key parity and the existing artwork isolation/expiry suite. Service worker syntax, ZIP integrity and Flyway V1–V51 byte comparison passed. Backend source is unchanged and Java compilation was not rerun. React UI/build and Flutter analysis/tests were blocked by missing dependencies and SDK. Run `npm ci && npm run test:ui && npm run build` from apps/web and `flutter pub get && flutter analyze && flutter test` from apps/Dialoo_App. The new Flutter typography test was added but not run. Device and Azure runtime verification remain pending.

## V52 Revision 7 verification

Java 21 production source compilation, three direct FFmpeg poster assertions, all 51 Node tests, service worker syntax, ZIP integrity and V1–V51 byte comparison passed. The direct checks used the synthetic MP4 fixture and verified JPEG size, dimensions, and malformed-input fallback. Run `BOOKING_FFMPEG=/usr/bin/ffmpeg BOOKING_FFPROBE=/usr/bin/ffprobe mvn -Dtest=BookingVideoPosterTest test` from apps/api. Full Maven/JUnit, React UI/build, Flutter analysis and tests, isolated MySQL/Azure and device verification were not executed. Use `npm ci && npm run test:ui && npm run build` in apps/web and `flutter pub get && flutter analyze && flutter test` in apps/Dialoo_App and the V52 disposable migration rehearsal.

## V52 Revision 8 verification

Fresh Java 21 production compilation and all 51 Node tests passed. Service worker syntax, ZIP integrity and V1–V52 byte comparison passed. The Node suite includes existing cache and localization parity tests; it does not exercise the new notification authorization join or Flutter gallery retry. No device or cloud integration checks were executed.

Run `mvn test` from apps/api, `npm ci && npm test && npm run test:ui && npm run build` from apps/web, and `flutter pub get && flutter analyze && flutter test` from apps/Dialoo_App. With disposable MySQL and Azure, verify the customer receives only their booking's published Partner artwork and role switches, other owners, private photos and non-booking notifications cannot expose it. Rehearse expired gallery-link recovery on Vivo and Samsung.

## V52 Revision 9 verification
Fresh Java 21 compilation, 51 Node tests, service worker syntax, ZIP integrity and preservation of Flyway V1–V52 passed. Browser UI/build and Flutter analysis/tests were not executed because the installed workspace lacks the corresponding dependencies and SDK. From apps/web run `npm ci && npm test && npm run test:ui && npm run build`. From apps/Dialoo_App run `flutter pub get && flutter analyze && flutter test`. On disposable staging with Customer session tokens, check authorized and unrelated IDs with `curl -i -H "Authorization: Bearer $CUSTOMER_TEST_TOKEN" "$STAGING_URL/api/v1/bookings/$BOOKING_ID/photos"` and repeat for `/api/v1/bookings/$BOOKING_ID/tracking`. Reopen a video after forcing its signed URL to expire and verify only the authorized parent request renews it. Test OTP/reset keyboard and large Hindi text on Vivo/Samsung. No staging or physical-device tests were performed.

## V52 Revision 10 verification
51 Node tests, service worker syntax, ZIP integrity and byte-for-byte V1–V52 comparison passed. The new React behavioral cases are in apps/web/test/ui/entry.jsx. `npm run test:ui` stopped before execution because jsdom was unavailable. The new Flutter label test was not executed because Flutter is unavailable. Static Node parity is not proof of rendered behavior. No Java changed.

Run `npm ci && npm run test:ui && npm run build` from apps/web and `flutter pub get && flutter analyze && flutter test` from apps/Dialoo_App. Use Revision 9 disposable staging instructions for authorization and expired media checks. No staging or device testing took place.

## V52 Revision 11 verification
55 Node tests passed, including four new behavioral checks for shared reads, abort cleanup, inactive revenue projections and OTP instrumentation without retry. JS syntax, ZIP integrity and V1–V52 byte comparison passed. No Java production source changed. React UI/build, Flutter and staged integration were NOT EXECUTED. This run did not benchmark latency.

Windows PowerShell, from the repo root:

```powershell
Push-Location apps/api
mvn test
Pop-Location
Push-Location apps/web
npm ci
npm test
npm run test:ui
npm run build
Pop-Location
Push-Location apps/Dialoo_App
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run --profile -d <device-id>
Pop-Location
```

For disposable MySQL, use the Docker command and DB settings in DATABASE_MIGRATIONS.md. In PowerShell set `$env:SPRING_FLYWAY_TARGET = '51'` before `mvn spring-boot:run` to stage the upgrade, then stop and use `Remove-Item Env:SPRING_FLYWAY_TARGET` before restarting to V52. For Azure set `$env:AZURE_STORAGE_CONNECTION_STRING` and `$env:AZURE_STORAGE_CONTAINER_NAME` to disposable values before starting the API. Run approved and denied token checks against that disposable URL with `curl.exe -i -H "Authorization: Bearer $env:TEST_TOKEN" "$env:TEST_API/api/v1/notifications"` and repeat for `/api/v1/bookings/<id>/photos` and `/api/v1/bookings/<id>/tracking`. Use the competing-decision and receipt reconciliation cases in DATABASE_MIGRATIONS.md. Use DEVICE_TEST_CHECKLIST.md for Android printing, Vivo/Samsung, cold/warm startup and OTP acknowledgement vs. SMS delivery.

## V52 Revision 12 verification

- Executed and passed 57 Node tests, including two new revenue simulation cases. Service worker and revenue module syntax checks passed.
- Java 21 production compilation passed against existing dependency jars. JUnit compilation and execution were NOT EXECUTED.
- React UI and build invocations stopped before execution because jsdom and Vite were missing. No UI cases ran.
- Flutter analysis/tests, Maven/JUnit, MySQL rehearsals, Azure cleanup, dependency audits, staging authorization, printing, financial concurrency and physical-device checks were NOT EXECUTED. No functional tests were deliberately skipped. Startup and OTP latency remain unmeasured.
- ZIP integrity and all 52 migration comparisons are enforced by packaging.

Use the Revision 11 Windows commands above. Add the following targeted commands for Revision 12.

```powershell
Push-Location apps/api
mvn '-Dtest=PushAuthorizationTest,BookingResponseSecurityTest,AdditionalWorkAmountsTest,ApprovedReductionTest,InspectionAmountsTest' test
mvn org.owasp:dependency-check-maven:check
Pop-Location
Push-Location apps/web
npm ci
npm test
npm run test:ui
npm run build
npm audit
Pop-Location
Push-Location apps/Dialoo_App
flutter pub get
flutter analyze
flutter test test/session_request_isolation_test.dart
flutter test
flutter pub outdated
Pop-Location
curl.exe -i -H "Authorization: Bearer $env:TEST_TOKEN" "$env:TEST_API/api/v1/notifications/$env:TEST_NOTIFICATION_ID"
curl.exe -i -H "Authorization: Bearer $env:OTHER_TEST_TOKEN" "$env:TEST_API/api/v1/notifications/$env:TEST_NOTIFICATION_ID"
```

Use disposable accounts, MySQL, Azure and Firebase only. The arithmetic and controller unit classes above do not exercise database locks. Follow DATABASE_MIGRATIONS.md for fresh-install and upgrade rehearsals and the staged finance checks, and DEVICE_TEST_CHECKLIST.md for receipt printing and measured startup and OTP traces.

## V53 Revision 13

- Passed on this revision: 57 Node tests, service worker syntax, and Java 21 production compilation against existing dependency jars. Final packaging verifies V1–V52 byte equality and ZIP integrity.
- React UI and build commands stopped before test/build execution because jsdom and Vite are missing.
- Added but NOT EXECUTED: `Revision13MySqlTest.java` and `StompSubscriptionTest.java`. Maven, disposable MySQL, and Flutter are unavailable. The MySQL class is opt-in and no endpoints were called against live services.
- Offline npm audit returned zero findings but no live advisory feed was reached. Treat dependency vulnerability status as unverified. Maven and Flutter advisory scanners were unavailable.
- Firebase, Azure, device printing, Vivo/Samsung acceptance and latency measurements were not performed. See LOCAL_VERIFICATION_HANDOFF.md for Windows commands.

## Local Windows verification — 2026-12-13 (actual execution)

These results come from today's runs on the development machine. Earlier cloud results above are historical. Details and fixes are in `FINAL_RELEASE_READINESS_REPORT.md`.

| Suite | Result |
|---|---|
| `mvn -B clean verify` (disposable MySQL 8.0.46 on 127.0.0.1:33306, FFmpeg 9.1) | 132 run, 0 failures, 0 errors, 0 skipped |
| Revision13MySqlTest | 5/5. First execution: it previously did not compile, and its fixture lacked `public_id`. |
| MigrationUpgradeMySqlTest (new) | 2/2: fresh V1→V53, and V52→V53 with data preservation |
| FinanceRaceMySqlTest (new) | 7/7. Mutation check: 3 tests fail when the booking row lock is removed |
| BookingVideoPosterTest | 1/1 with `BOOKING_FFMPEG`/`BOOKING_FFPROBE` set (it skips on Windows without them) |
| `npm test` | 57/57 (needs `DIALOO_FLUTTER_APP` when run from a worktree) |
| `npm run test:ui` | 69/69 |
| `npm run build` | success |
| `flutter analyze` | 0 errors, 0 warnings, 59 infos |
| `flutter test` | 45/45 |

Before fixes: backend test-compile failure, web 56/57, Flutter app compile error (7 test files failed to load), then 4 layout/test failures.

Not run: device acceptance (no device attached), FCM/Azure/MSG91 integration (no approved disposable credentials), OWASP dependency-check, osv-scanner.

## V54 final local closure — consolidated regression (2026-12-13)

Run once on the final source, after targeted tests during the work:

| Suite | Result |
|---|---|
| `mvn -B clean verify` with the disposable MySQL 8.0.46 and FFmpeg 9.1 | **137/137, 0 skipped, BUILD SUCCESS** (new: `JsonOnlyApiTest`; `MigrationUpgradeMySqlTest` now also covers the Partner rate upsert and the Hindi rename rule on real MySQL) |
| `npm test` | 60/60 (new `test/hindiText.test.mjs`, 3) |
| `npm run test:ui` | 76/76 (new: Admin catalogue editor rename/keep, 4) |
| `npm run build` / `npm audit` | OK / 0 vulnerabilities |
| `flutter test` | 221/221 (new `test/app_config_test.dart`, 4) |
| `flutter analyze` | 62 info items (51 SDK deprecations of `material.dart`, 11 style hints in untouched files), 0 warnings, 0 errors |
| Local end-to-end (`tools/local-e2e`) against the real API + disposable schema | 59/59 lifecycle checks (all four pricing types and negative cases), 12/12 Admin Hindi catalogue checks; DB records and invoices reconciled |

Migration rehearsal: fresh V1→V54 (inside `clean verify` and again by the API on an empty `dialoo_e2e` schema: 55 migrations, 31.6 s) and V52→V54 upgrade with data preservation. Not run: release builds, device tests, signed-in Admin browser pass (see FINAL_RELEASE_READINESS_REPORT.md).
