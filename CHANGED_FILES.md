# Changed files

| File | Change |
| --- | --- |
| apps/api/src/main/java/com/narayanix/dialoo/controller/AdminController.java | Validate and persist banner scheduling windows, return UTC wall-clock values to the admin UI. |
| apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java | Stable ordering of scheduled public banners. |
| apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java | Validate final amounts against the booking schema before writing. |
| apps/api/src/test/java/com/narayanix/dialoo/controller/BannerScheduleTest.java | Added scheduling validation tests. |
| apps/web/src/features/admin/ManagementPages.jsx | Edit UTC schedule bounds and suppress duplicate saves. |
| apps/web/src/features/customer/Home.jsx | Replace hardcoded promo tiles with the API-driven promotion rail. |
| apps/web/src/features/customer/home.css | Responsive scrollable promotion rail. |
| apps/web/package.json and package-lock.json | Declare the existing UI test runner dependencies directly. |
| apps/Dialoo_App/lib/features/partner/partner_screens.dart | Partner dashboard and navigation updates, dialog validation, booking and payment reconciliation. |
| apps/Dialoo_App/lib/features/tracking/tracking_controllers.dart | Track sharing lifecycle and request generations. |
| apps/Dialoo_App/lib/features/tracking/tracking_data.dart | Deduplicate socket link changes and cancel a queued retry on connection. |
| apps/Dialoo_App/lib/core/localization/strings.dart | English and Hindi labels and validation messages. |
| apps/Dialoo_App/test/premium_layout_test.dart | Added bilingual invalid final amount dialog smoke tests. |

The new root Markdown files document this source checkpoint.

## Continuation changes

- API media adapter, image validation, booking photo controller, and draft cleanup in `apps/api/src/main/java/com/narayanix/dialoo/media` and `controller/BookingPhotoController.java`.
- API booking, provider, pricing and catalog contracts, upload size handling and the Azure dependency/configuration.
- V19 and V20 Flyway migrations, and the repeatable provider reporting view.
- React checkout photo drafts and gallery, booking history/detail rebooking, partner avatar picker, and the bundled avatar artwork. Added UI checks for successful and failed photo uploads.
- Flutter booking photo upload and gallery, rebooking entry points, synced built-in partner avatars, English/Hindi labels, Flutter package and lockfile updates, and completion-dialog test timing fixes.
- API photo-validation and draft-authorization tests.

## Master update pass

- Added V21, `BannerPresentation`, and `BannerMedia`; extended catalog and admin banner routes, web admin and homepage, and Flutter carousel and actions.
- Added V22; extended booking photo routes/service, booking transition requirements, and admin category and service mutations. Extended web and Flutter booking photo galleries and partner upload entry points.
- Added Flutter favourites checkout action and two-language banner checks. Added backend banner-validation and work-evidence state tests.

## In-progress final-release work

- Added profile media controller/service, scoped appearance and avatar controls across web, Flutter and admin, plus V23 migration.
- Added booking MP4/WebP normalization and configuration, Flutter and web media picker/playback paths, generated-media regression tests, and V24 migration.
- Added partner business-editing controls and V25 migration.
- Added the core booking complaint lifecycle in Spring Boot, web/Flutter participant views and staff management, plus V26 migration.

## Latest continuation

- Spring Boot adds portfolio, review moderation, complaint evidence, structured hours, mobile changes and admin media descriptors. Shared feature-media code handles scoped drafts, thumbnails and retention.
- React and Flutter add matching portfolio, review and complaint galleries/editors, schedules and mobile change screens. Public partner photos require explicit opt-in.
- V27–V30 add feature media, weekly hours, phone identity bindings and photo visibility/preview metadata. Existing migrations are unchanged.
- Web separates the React runtime chunk and removes the mixed API import. Flutter caches tracking configuration and deduplicates equivalent FCM token registrations.

- Updated Flutter chat to use opted-in Partner profile artwork and added draft media filename validation coverage in `apps/Dialoo_App/test/feature_media_test.dart`.

- Added unified Admin media inventory, filtering and evidence retention holds in AdminMediaController and MediaLibrary, with holding and byte-count fields in V31 and protected cleanup in FeatureMedia.
- Connected shared Partner artwork in web booking, tracking, chat and Admin listings, and Flutter search and checkout.
- Added focused backend retention authorization tests and a Flutter artwork fallback regression test.
- Added authorized orphan retirement for expired portfolio and review drafts, web artwork fallback UI coverage, and no-store handling for browser-managed caching.

- V32 and Admin media controller/UI add audited metadata, banner and avatar visibility, portfolio file replacement, role-filtered retention batches, and expanded orphan inspection and draft cleanup actions.
- Booking and search APIs and web/Flutter compact views propagate public-safe Partner artwork. Appearance mutations invalidate the web authenticated cache and Flutter profile, discovery and booking state.
- Targeted tests cover compact renderer fallback, cache invalidation, public artwork query restrictions, Admin authorization, failed replacement, orphan guards, retention and audit behavior.
