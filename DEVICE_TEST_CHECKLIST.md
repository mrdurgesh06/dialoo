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
