# Dialoo V2.3.0 — Final release readiness report

**Classification: RELEASE CANDIDATE — NOT RELEASE READY.**
The source is complete, tested, signed and pushed. Production deployment, physical-device acceptance and external
service acceptance are not done, for the reasons below. 100 % completion is **not** claimed.

## Acceptance criteria

| Criterion | Status | Evidence / blocker |
| --- | --- | --- |
| Required functionality implemented | Source complete | 40-section matrix in `REQUIREMENT_TRACEABILITY.md`; E2E 59/59 for all four pricing types |
| No unresolved critical/high security issue | **Met** | `SECURITY_AUDIT_REPORT.md` |
| Required automated tests pass | **Met** | backend 146/146 (0 skipped, real MySQL), web 60/60 + 76/76, Flutter 221/221 (+2 new), E2E 59/59 + 12/12 |
| Database migration safety verified | **Met locally** | V1–V55 unchanged; fresh and upgrade paths tested; production rehearsal not possible from here |
| Customer and partner physical device testing | **Not met** | Vivo: install, launch, start-up, memory, no crashes. Flows not run: the USB link kept dropping; Samsung never connected |
| Production configuration verified | Met in source | `DEPLOYMENT_REPORT.md`; live Render dashboard not accessible |
| GitHub push successful | **Met** | `release/v2.3.0` (see `CHANGED_FILES.md`); `main` intentionally untouched |
| Production deployment healthy | **Not done** | push to `main` auto-deploys and migrates production; no DB backup/rehearsal access |
| APK correctly signed and verified | **Met** | release key; `apksigner`/`jarsigner` verified; not debuggable; production HTTPS URL |
| Release artifacts and documentation | **Met** | this folder |

## Measured highlights

- API at 16 concurrent clients: 6,400 requests, 0 errors; worst p95 95 ms (targets 100–250 ms).
- Discovery N+1 removed (13 → 3 SQL statements), about 3× faster.
- API warm start 21–31 s on this PC after removing unused JPA (was 84–97 s). The 15 s target was **not met** on this hardware.
- Android (Vivo, release): cold start median 545 ms, warm start median 184 ms to first frame, 188 MB PSS.

## Exact blockers and owner actions

1. **Production database backup and rehearsal**: back up Azure MySQL, restore to a copy, run V2.3.0 against it
   (`ROLLBACK_GUIDE.md`, `DEPLOYMENT_REPORT.md`). Then merge `release/v2.3.0` → `main` and tag `v2.3.0`.
2. **Devices**: connect the Vivo on a stable USB port (and the Samsung), unlocked, USB debugging allowed. Then the customer/
   partner flows run against the local API test build.
3. **Firebase and Google Maps**: add the new release certificate (SHA-1 `C8:43:33:4A:63:90:D1:91:07:95:99:7B:3B:E5:08:0D:41:19:7B:C8`,
   SHA-256 `B8:42:EF:C3:AA:BC:DA:56:27:C5:C8:2C:CA:C8:6B:05:B6:E7:BD:77:D6:6D:8E:BE:F6:B4:05:7F:5A:8D:CD:6B`) to the
   Firebase Android app and to the Maps Android key restriction.
4. **External acceptance with test accounts**: Azure Blob (test container), Firebase (test project), MSG91 (test widget and phone).
5. **Signing key custody**: back up `G:\Narayanix\Signing\dialoo\` (keystore and password file) to two offline places.
6. **Render plan**: production on the free plan was slow to wake (50–90 s) or unresponsive during this pass; move to a paid instance before real users.

## Artifacts (this folder)

Final artifacts were built from commit `d5eafca` (includes the button-font fix). See `SHA256SUMS.txt` for sizes and checksums of `Dialoo_V2.3.0_Production.apk`, the arm64-v8a / armeabi-v7a / x86_64 APKs
and `Dialoo_V2.3.0.aab`. Device screenshots are in `device_evidence/`. No secrets or signing credentials are included.
