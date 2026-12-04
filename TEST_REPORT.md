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
