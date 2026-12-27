# Dialoo V2.3.0 — Physical device test report

## Devices

| Device | Serial | Android | Availability |
| --- | --- | --- | --- |
| Vivo V2205 | 10BD590BHH001GB | 14, arm64-v8a | connected intermittently: the USB link dropped three times (2026-12-16 ≈23:30, 2026-12-17 ≈11:20 and after) |
| Samsung SM-A042F | R9ZW8089FRP | — | **never connected** in this pass |

## Executed on the Vivo with the signed production APK (2.3.0 / 230)

| Check | Result | Evidence |
| --- | --- | --- |
| Remove old app | old debug-signed 1.0.0 (1) uninstalled with the owner's approval | adb |
| Install | `Success`; installed versionCode 230, versionName 2.3.0, pkgFlags without DEBUGGABLE | `dumpsys package` |
| First launch after install | 1,105 ms to first frame (`am start -W` TotalTime) | adb |
| Cold start ×5 (force-stop between) | 655, 545, 543, 534, 680 ms: median 545, max 680 | adb |
| Warm start ×5 (Home, then relaunch; LaunchState HOT) | 175, 246, 184, 175, 260 ms: median 184, max 260 | adb |
| Login screen rendered | yes: logo, customer/partner switch, OTP/password tabs, terms, links | `device_evidence/01_release_login.png` |
| Guest home | shell, search, bottom navigation render; catalogue stayed on loading placeholders because **production did not answer** (a direct request from the PC also timed out after 60 s) | `device_evidence/02_…png` |
| Memory after launch + guest home | TOTAL PSS 188 MB, RSS 295 MB (Java heap 3 MB, native 23 MB, graphics 88 MB) | `dumpsys meminfo` |
| Crashes / ANRs | none for Dialoo (`logcat -b crash` empty; no FATAL/ANR lines for the app) | logcat |
| Sensitive logging | no OTP, token, password or Bearer strings for the app in logcat | logcat grep |

Times are Android's launch-to-first-frame figures. They do not include waiting for API data.

## Defect found on the device and fixed

Button and link labels ("Send OTP", "Switch", "See all", "Create account", "Continue as guest") rendered in the phone's
system font instead of Inter, because the button themes set a text style without a font family. Fixed in commit
`d5eafca` (with `button_font_test`). The APKs/AAB built before that commit show the defect; the release artifacts are
rebuilt from `d5eafca` on 2026-12-17 22:40 and re-verified (release certificate, versionCode 230, not debuggable); see `SHA256SUMS.txt`. The rebuilt APK has not yet been installed on a device: the Vivo was disconnected when it finished.

## Not executed (device unavailable or production unreachable)

Customer and partner sign-in, discovery, booking lifecycle, live tracking, arrival/start code, quotation and
additional-work approvals, evidence upload, completion/receipt, notifications, background/resume during a booking, network
interruption, account switching, Hindi/English switching on device, and a Samsung pass.

These need the phone connected and the local API test build (`flutter build apk --profile
--dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1 --dart-define=APP_ENV=local` with `adb reverse tcp:8080 tcp:8080`);
the debug/profile network config for that was added in this release pass. The profile APK was built (44.7 MB) but could
not be installed before the device disconnected. **Physical-device acceptance is therefore NOT complete.**
