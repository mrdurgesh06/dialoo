# Device verification checklist

- [ ] At 320, 360, 393 and 430 dp, test both languages and text scales 1.0, 1.3 and 1.8.
- [ ] Test Start Work with correct and incorrect codes, keyboard open, back navigation, and push refresh while the dialog is open.
- [ ] Complete a job with an omitted amount, a decimal amount and invalid amounts. Double-tap and simulate a lost response after a successful write. Confirm one invoice and one completion event.
- [ ] Mark payment received under the same timeout condition and verify the displayed receipt state.
- [ ] Test moving and stationary GPS, socket reconnect and REST fallback, arrival, in-app map and Google Maps handoff on Android and iOS.
- [ ] Verify banner activation and expiry against UTC boundaries, overlapping display order, and empty banner configuration.
- [ ] Verify MSG91 OTP, FCM, and the existing booking and payment flows against staging.
- [ ] Capture a photo, select several photos from the gallery, remove one, cancel upload, and retry on Android.
- [ ] Confirm a failed photo upload leaves the booking unsubmitted. Test with a valid storage connection and an intentionally unavailable staging account.
- [ ] Confirm the customer, assigned partner and permitted admin can open a photo, and a different customer or partner cannot access the gallery. Confirm an old signed link expires.
- [ ] Confirm Book Again opens a fresh quote for a completed booking and requires confirmation before submission. Test a disabled provider, removed service and a changed destination.
- [ ] Save the built-in partner avatar in Flutter and reload the web partner profile, then switch it back on web and reload Flutter.
- [ ] Verify mobile/desktop banner artwork, language and platform changes, action targets, start/end boundaries, and replacement/deletion in staging.
- [ ] Test before/after capture and gallery on Android, and upload/compare on web. Try uploads from the wrong partner and in the wrong booking state.
- [ ] Verify category and service-level evidence overrides against an isolated MySQL instance. Confirm required photos block progression and still require the Start Work code.
- [ ] Verify personal image capture and gallery selection, replacing/removing an image, actor-scoped catalog selection, and synchronization across browser/app.
- [ ] Verify camera video recording, MP4 gallery selection, WebP intake, mixed-media cancellation and retry, duration enforcement, and signed video playback on staging.
- [ ] Verify complaint creation as each booking party, timeline responses, restricted staff notes, assignment, lifecycle notifications and resolution. Test access denial from unrelated users.
- [ ] Verify portfolio add/edit/order/hide/reapprove and media viewing from both clients.
- [ ] Verify a completed customer can add and edit a photo review, the partner can reply, and moderation changes the public rating totals.
- [ ] Verify complaint photo/video access from both participants and permitted admins, refused access from unrelated users, and preservation after reopening.
- [ ] Test live MSG91 delivery for both mobile-change codes, expired and duplicate numbers, token revocation and login with the new number.
- [ ] Verify managed identity and connection-string modes, read URL expiry, thumbnail cleanup, and ClamAV failure behavior in staging.
- [ ] Verify day-by-day hours and opt-in photo appearance, including narrow layouts, Hindi, accessibility scaling and physical-device tracking and push events.

In isolated staging, verify migration V31 and use test media to confirm that preview URLs expire, holding and releasing closed complaint evidence is audited, and active disputes keep their evidence. Check the shared Partner artwork in search and checkout with an opted-in image, an expired URL, and an account that disables public artwork. The real Azure, managed identity, MSG91, Firebase, camera, tracking and end-to-end booking scenarios remain unverified.

## V32 release acceptance

- Rehearse V32 on isolated MySQL using the V31 schema. Verify union inventory filters and permissions and confirm audit entries on edits, replacements and holds.
- In staging, check both Azure credentials and managed identity configurations, signed-preview expiry, physical clips and asynchronous cleanup using disposable assets.
- Verify MSG91 OTP, FCM delivery and deep links, GPS and background tracking, automatic arrival, native camera and recording, device responsiveness and a complete booking on physical devices.
- Exercise hold release on closed evidence and confirm that active complaints and referenced booking media remain protected.

## V2.3 checkpoint acceptance

Use Vivo V2205 and Samsung SM A042F on Android 14 with one staging Customer and one staging Partner. Repeat with account roles swapped. Repeat the existing scenarios above in English and Hindi with slow-network, background and foreground transitions.

- [ ] Compare the service-specific price to checkout for a ₹129 service on a ₹499 Partner general visit. Change the service during loading and verify only the new quote appears.
- [ ] Change a provider's price or let the quote expire before booking. Verify the changed bill requires a fresh click and no stale quote creates a booking.
- [ ] Place a booking with no platform fee. Verify the active card sits below the banner. Accept, track, arrive, use start code, attach work photos, complete and compare invoice against the agreed quote.
- [ ] Record a manual payment, then verify the status is Partner-recorded. Check existing invoices retain historical totals.
- [ ] When delivered, test inspection quotation and additional-work approvals, as separate acceptance scenarios.
- [ ] Collect timestamped cold/warm startup and OTP timings on both devices using authorized test numbers.

- [ ] On both devices, compare the same exact service across two Partners. Switch Price, Rating and Nearest ordering. Disable one listed offer and verify it disappears and cannot be booked.
- [ ] Try a rate outside the Admin range. Submit an exception, approve it through Admin Catalog, then save the approved rate. Repeat with a rejection. Confirm an existing booking and invoice keep the agreed amount.
- [ ] Verify warm startup, cold startup and a notification-open launch after deferred Firebase initialization. Test again with no Firebase configuration.

## V40 Vivo and Samsung Android acceptance — pending

Run on both physical devices in a disposable test environment. Record device model and build version, network, and language.

- [ ] Measure cold/warm startup, first frame and authenticated Home. Repeat with slow/no internet and retry after the bounded splash message. Exercise account switching.
- [ ] Capture OTP configuration, widget load, send acknowledgement, SMS arrival and verification timing. Check cooldown, double taps, resend ambiguity, and warm versus cold backend.
- [ ] Discover services and compare all four pricing types. Change Partner prices and ranges and review exception history and decision notifications.
- [ ] Approve and reject inspection quotations. Confirm repair is blocked without approval and code, and rejection can close with the inspection charge only.
- [ ] Approve and reject additional work, extra minutes and quantities. Compare original and authorized totals, run concurrency tests on disposable data, and retest reductions once implemented.
- [ ] Use Customer Home with no bookings and multiple active bookings. Confirm banners, stage progress, real ETA/distance, Call/Chat permission and keyboard-safe layout.
- [ ] Inspect both booking detail screens and Partner dashboard with small screen/font scaling, rotation, English and Hindi. Check timeline timezones, connectors, sticky actions, margins and RenderFlex errors.
- [ ] Test automatic/manual arrival, background tracking, overlapping pins, GPS permissions, loss of WebSocket/REST recovery, navigation, and start-code validation.
- [ ] Verify attachments, photo swipe and zoom, video playback/duration, Before/After evidence, expired signed URLs, failed loads, and retry. Check evidence authorization across accounts once integrated.
- [ ] Verify final receipt, payment recording, native receipt share and FCM notifications. Confirm older records do not show invented amounts.

## V43 continuation on Vivo and Samsung — pending

Retain all V40 steps. In both languages test service-pin changes and every location priority, safe global fallback and policy expiry. Confirm checkout and receipts show the agreed travel and material treatment. Rehearse all four pricing modes, quote approval/rejection and inspection-only completion. Approve and reject separate reductions, including an excessive reduction and simultaneous completion. Upload and remove draft photos for quotes and adjustments, deny cross-booking access, and load signed thumbnails across expiration. Download the printable web receipt, share the Android receipt, and verify direct payment recording. Test offline catalog fallback, OTP acknowledgement/SMS timing, unread-count synchronization, small-screen layout, tracking, galleries and all pending physical-device checks above.

## V51 Revision 6 Vivo and Samsung acceptance

- [ ] Compare English and Hindi headings, forms and buttons, including large font scaling and keyboard transitions.
- [ ] Verify canonical Partner artwork on dashboard, live tracking and booking details, including expired-image fallback.
- [ ] Rehearse upload cancellation and booking navigation, signed photo retry and video duration.
- [ ] Validate offline opted-in artwork, image replacement and expiry. Confirm offline campaign actions remain disabled.

## V52 Revision 7 Vivo and Samsung acceptance

- [ ] On both devices compare new video posters and historical fallback, play videos, and renew expired links with authorized accounts.
- [ ] Check browser upload cancellation before and after server commit. Refresh to confirm server state before retrying.
- [ ] Verify Hindi and English booking history with long titles, large font scaling, and failed-then-successful polling.

## Revision 11 lifecycle rehearsal
- [ ] Switch accounts and roles while a snapshot and notification list are pending; no prior-account state may appear.
- [ ] Toggle network and background/foreground on Vivo and Samsung; verify socket reconnection, REST fallback and fresh server data.
- [ ] Record cold and warm startup in profile mode. Capture configuration, acknowledgement and verification separately from telecom delivery.

## V52 Revision 12 — NOT EXECUTED

On Vivo and Samsung, use disposable accounts to test duplicate foreground and background taps, cold-start restoration, role switch with a pending registration, logout during notification navigation, token refresh, unread refresh on resume and tracking after a background interval. Confirm that cross-account notifications never navigate to a protected booking. Exercise REST fallback with an interrupted socket. Printing and cold/warm startup and OTP measurement remain pending.

## V53 Revision 13 — NOT EXECUTED

Rehearse a delayed old-account registration, rapid role swap, logout during rotation, repeated registration, and device reinstall on a disposable test project. A managed OS alert should contain generic text and protected navigation must resolve the owned notification first. Repeat checkout after losing the response and verify the same signed submission returns the original booking. Continue the existing printing, measurement and UI acceptance cases.

## V54 device session prerequisites (2026-12-13)

Status: **not started.** `adb devices -l` showed no device. Before the device pass:

1. Connect the Vivo and Samsung phones with USB debugging and accept the RSA prompt, then run `adb devices -l`.
2. Start the local API on 127.0.0.1:8080 against a disposable schema, then run `adb reverse tcp:8080 tcp:8080` on each device.
3. Debug/profile builds use the local API by default (`AppConfig`). To point elsewhere, pass `--dart-define=API_BASE_URL=...` explicitly. Never use the production API for automated tests.
4. Performance figures must come from `flutter run --profile` (median and p95 over repeated cold starts). Do not quote debug-mode numbers.
5. Real OTP, push and media checks need FINAL_RELEASE_READINESS_REPORT.md prerequisites 1–3 (non-production Azure, Firebase and MSG91).
