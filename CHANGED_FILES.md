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

## V2.3 checkpoint inventory

### Updated

- `API_DOCUMENTATION.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEPLOYMENT_GUIDE.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/app/router/app_router.dart`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/customer/home_screen.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdminController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ApiExceptionHandler.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/BookingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CustomerController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ProviderController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/provider/ProviderDashboard.jsx`
- `apps/web/test/ui/entry.jsx`
- `apps/web/test/ui/run.mjs`

### Added

- `APK_BUILD_GUIDE.md`
- `BACKWARD_COMPATIBILITY.md`
- `PERFORMANCE_REPORT.md`
- `PRICING_ARCHITECTURE.md`
- `README_V2_3.md`
- `REVENUE_MODEL.md`
- `UI_UX_CHANGELOG.md`
- `apps/api/src/main/resources/db/migration/V33__booking_price_snapshots.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/service/CheckoutPricingTest.java`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V35 continuation inventory

### Updated

- `API_DOCUMENTATION.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `PRICING_ARCHITECTURE.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/app/theme/app_theme.dart`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/core/push/push_host.dart`
- `apps/Dialoo_App/lib/core/push/push_service.dart`
- `apps/Dialoo_App/lib/features/booking/booking_screens.dart`
- `apps/Dialoo_App/lib/features/booking/review_editor.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_screens.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/Dialoo_App/lib/main.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/CheckoutPricingTest.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Browse.jsx`
- `apps/web/src/features/provider/ProviderDashboard.jsx`
- `apps/web/src/shared/api.js`
- `apps/web/src/shared/parts.jsx`

### Added

- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ServicePricingController.java`
- `apps/api/src/main/resources/db/migration/V34__fixed_price_offer_management.sql`
- `apps/api/src/main/resources/db/migration/V35__partner_price_exceptions.sql`
- `apps/web/src/features/provider/ServicePricing.jsx`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V36 continuation inventory

### Updated

- `API_DOCUMENTATION.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `PRICING_ARCHITECTURE.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/auth/presentation/splash_screen.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/booking/booking_screens.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/customer/Tracking.jsx`
- `apps/web/src/features/provider/ProviderDashboard.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`

### Added

- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/resources/db/migration/V36__booking_additional_work.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/AdditionalWorkAmountsTest.java`
- `apps/web/src/shared/AdditionalWork.jsx`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V37 continuation inventory

### Updated

- `API_DOCUMENTATION.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PRICING_ARCHITECTURE.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_screens.dart`
- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/BookingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CustomerController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ProviderController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ServicePricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/provider/ProviderPage.jsx`
- `apps/web/src/features/provider/ServicePricing.jsx`
- `apps/web/src/shared/AdditionalWork.jsx`
- `apps/web/src/shared/parts.jsx`
- `apps/web/src/shared/ui.jsx`

### Added

- `apps/api/src/main/resources/db/migration/V37__metered_service_pricing.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/service/MeteredPricingTest.java`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V39 continuation inventory

### Updated

- `API_DOCUMENTATION.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PRICING_ARCHITECTURE.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/booking_screens.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_screens.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/BookingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CustomerController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ProviderController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ServicePricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/MeteredPricingTest.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/customer/Tracking.jsx`
- `apps/web/src/features/provider/ProviderDashboard.jsx`
- `apps/web/src/shared/AdditionalWork.jsx`
- `apps/web/src/shared/api.js`
- `apps/web/src/shared/ui.jsx`

### Added

- `apps/Dialoo_App/lib/features/booking/inspection_quotations.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/InspectionQuotationController.java`
- `apps/api/src/main/resources/db/migration/V38__inspection_quotations.sql`
- `apps/api/src/main/resources/db/migration/V39__metered_work_adjustments.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/InspectionAmountsTest.java`
- `apps/web/src/shared/InspectionQuotations.jsx`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V40 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/android/app/src/main/kotlin/com/narayanix/dialoo/MainActivity.kt`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/core/storage/token_store.dart`
- `apps/Dialoo_App/lib/features/auth/application/session_controller.dart`
- `apps/Dialoo_App/lib/features/auth/data/auth_repository.dart`
- `apps/Dialoo_App/lib/features/auth/presentation/login_screen.dart`
- `apps/Dialoo_App/lib/features/booking/active_bookings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/booking/booking_screens.dart`
- `apps/Dialoo_App/lib/features/booking/inspection_quotations.dart`
- `apps/Dialoo_App/lib/features/customer/home_screen.dart`
- `apps/Dialoo_App/lib/features/partner/partner_data.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/BookingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ProviderController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ServicePricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/web/package.json`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Tracking.jsx`
- `apps/web/src/features/provider/ProviderDashboard.jsx`
- `apps/web/src/features/provider/ServicePricing.jsx`
- `apps/web/src/shared/BookingPhotoGallery.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`
- `apps/web/src/shared/api.js`
- `apps/web/src/shared/msg91.js`
- `apps/web/src/styles/global.css`

### Added

- `apps/api/src/main/resources/db/migration/V40__price_exception_decision_reason.sql`
- `apps/web/src/shared/otpRequests.js`
- `apps/web/test/otpRequests.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V43 continuation inventory

### Updated

- `BACKWARD_COMPATIBILITY.md`
- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `PRICING_ARCHITECTURE.md`
- `REVENUE_MODEL.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/booking/inspection_quotations.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CustomerController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/FeatureMediaController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/InspectionQuotationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/MeteredPricingTest.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/provider/ServicePricing.jsx`
- `apps/web/src/shared/AdditionalWork.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`
- `apps/web/src/shared/InspectionQuotations.jsx`
- `apps/web/src/shared/api.js`

### Added

- `apps/api/src/main/java/com/narayanix/dialoo/controller/LocationPricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/RevenueConfigurationController.java`
- `apps/api/src/main/resources/db/migration/V41__location_price_policies.sql`
- `apps/api/src/main/resources/db/migration/V42__private_booking_adjustment_evidence.sql`
- `apps/api/src/main/resources/db/migration/V43__revenue_configuration_drafts.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/ApprovedReductionTest.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/LocationPolicyBoundsTest.java`
- `apps/web/src/features/admin/LocationPricing.jsx`
- `apps/web/src/features/admin/RevenueConfiguration.jsx`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V45 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `PRICING_ARCHITECTURE.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/checkout_screen.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_screens.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CustomerController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/LocationPricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/RevenueConfigurationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/MeteredPricingTest.java`
- `apps/web/src/features/admin/LocationPricing.jsx`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/admin/OperationsPages.jsx`
- `apps/web/src/features/customer/Browse.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/shared/AdditionalWork.jsx`
- `apps/web/src/shared/api.js`

### Added

- `REQUIREMENT_TRACEABILITY.md`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/PartnerTaxController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingTax.java`
- `apps/api/src/main/resources/db/migration/V44__configured_booking_tax.sql`
- `apps/api/src/main/resources/db/migration/V45__evidence_cleanup_controls.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/service/BookingTaxTest.java`
- `apps/web/src/features/admin/PartnerTaxEligibility.jsx`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V46 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/BookingTaxTest.java`

### Added

- `apps/api/src/main/resources/db/migration/V46__additional_work_net_line_amount.sql`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V47 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/auth/application/session_controller.dart`
- `apps/Dialoo_App/lib/features/auth/presentation/login_screen.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/inspection_quotations.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/main.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/InspectionQuotationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/LocationPricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingTax.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/BookingTaxTest.java`
- `apps/web/src/features/customer/Browse.jsx`
- `apps/web/src/shared/AdditionalWork.jsx`
- `apps/web/src/shared/InspectionQuotations.jsx`

### Added

- `apps/api/src/main/resources/db/migration/V47__inspection_repair_tax.sql`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V48 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/network/api_client.dart`
- `apps/Dialoo_App/lib/features/auth/data/auth_repository.dart`
- `apps/Dialoo_App/lib/features/auth/data/otp_gateway.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdminController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/RevenueConfigurationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/web/package.json`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`
- `apps/web/src/shared/api.js`

### Added

- `apps/api/src/main/resources/db/migration/V48__decided_booking_evidence_retention.sql`
- `apps/web/src/shared/publicCatalogCache.js`
- `apps/web/test/publicCatalogCache.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V49 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PRICING_ARCHITECTURE.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/AdditionalWorkAmountsTest.java`
- `apps/web/src/shared/AdditionalWork.jsx`

### Added

- `apps/api/src/main/resources/db/migration/V49__additional_work_charge_components.sql`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V50 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PRICING_ARCHITECTURE.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/features/customer/home_screen.dart`
- `apps/Dialoo_App/lib/features/partner/service_pricing_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/ServicePricingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/PricingService.java`
- `apps/api/src/test/java/com/narayanix/dialoo/service/MeteredPricingTest.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/provider/ServicePricing.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`

### Added

- `apps/api/src/main/resources/db/migration/V50__location_price_exception_scope.sql`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 continuation inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/push/push_host.dart`
- `apps/Dialoo_App/lib/features/notifications/notifications_data.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/RevenueConfigurationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/web/package.json`
- `apps/web/public/sw.js`
- `apps/web/src/features/admin/ManagementPages.jsx`

### Added

- `apps/api/src/main/resources/db/migration/V51__feature_media_cleanup_accounting.sql`
- `apps/web/test/publicArtworkWorker.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 client continuation inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/android/app/src/main/kotlin/com/narayanix/dialoo/MainActivity.kt`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/core/push/push_service.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_controllers.dart`
- `apps/web/package.json`
- `apps/web/src/features/customer/Home.jsx`

### Added

- `apps/web/src/shared/publicBannerCache.js`
- `apps/web/test/publicBannerCache.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 Revision 3 inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/core/push/push_host.dart`
- `apps/Dialoo_App/lib/core/push/push_service.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/booking_complaints.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/booking/inspection_quotations.dart`
- `apps/Dialoo_App/lib/features/customer/home_screen.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_screen.dart`
- `apps/web/public/sw.js`
- `apps/web/src/features/admin/ComplaintsPage.jsx`
- `apps/web/src/shared/BookingComplaints.jsx`
- `apps/web/src/styles/global.css`
- `apps/web/src/styles/tokens.css`
- `apps/web/test/publicBannerCache.test.mjs`

### Added

- `apps/Dialoo_App/lib/core/media/media_image_viewer.dart`
- `apps/web/public/assets/fonts/Inter-400.ttf`
- `apps/web/public/assets/fonts/Inter-700.ttf`
- `apps/web/public/assets/fonts/Inter-OFL.txt`
- `apps/web/public/assets/fonts/NotoSansDevanagari-400.ttf`
- `apps/web/public/assets/fonts/NotoSansDevanagari-700.ttf`
- `apps/web/public/assets/fonts/NotoSansDevanagari-OFL.txt`
- `apps/web/src/styles/fonts.css`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 Revision 4 inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/features/booking/active_bookings.dart`
- `apps/Dialoo_App/lib/features/booking/review_editor.dart`
- `apps/Dialoo_App/lib/features/catalog/catalog_screens.dart`
- `apps/Dialoo_App/lib/features/profile/partner_portfolio.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_data.dart`
- `apps/web/src/features/customer/Tracking.jsx`
- `apps/web/src/features/partner/PartnerPortfolio.jsx`
- `apps/web/src/features/provider/ProviderPage.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`

### Added

- `MEDIA_AND_UI_AUDIT.md`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 Revision 5 inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/features/catalog/catalog_data.dart`
- `apps/Dialoo_App/lib/features/customer/home_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/config/SecurityConfig.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/CatalogController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/AzureBlobStorage.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/BannerMedia.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/BannerPresentation.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/BlobStorage.java`
- `apps/web/src/features/admin/ManagementPages.jsx`
- `apps/web/src/features/admin/ModerationPage.jsx`
- `apps/web/src/features/customer/Home.jsx`
- `apps/web/src/shared/publicBannerCache.js`
- `apps/web/test/publicBannerCache.test.mjs`

### Added


Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V51 Revision 6 inventory

### Updated

- `CHANGED_FILES.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/app/app.dart`
- `apps/Dialoo_App/lib/app/theme/app_theme.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/partner/partner_avatar.dart`
- `apps/Dialoo_App/lib/features/partner/partner_screens.dart`
- `apps/Dialoo_App/test/premium_layout_test.dart`
- `apps/web/package.json`
- `apps/web/src/features/customer/LiveTrack.jsx`
- `apps/web/src/shared/BookingPhotoGallery.jsx`
- `apps/web/src/shared/FeatureMedia.jsx`
- `apps/web/src/shared/api.js`
- `apps/web/src/styles/track.css`

### Added

- `apps/web/test/flutterLocalizationContract.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 7 inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `UI_UX_CHANGELOG.md`
- `apps/Dialoo_App/lib/features/booking/booking_data.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdminMediaController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/BookingPhotoService.java`
- `apps/web/src/features/customer/Bookings.jsx`
- `apps/web/src/shared/BookingPhotoGallery.jsx`
- `apps/web/src/styles/global.css`

### Added

- `apps/api/src/main/resources/db/migration/V52__booking_video_posters.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/media/BookingVideoPosterTest.java`
- `apps/api/src/test/resources/media/booking-poster-source.mp4`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 8 inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/core/media/media_image_viewer.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/notifications/notifications_data.dart`
- `apps/Dialoo_App/lib/features/notifications/notifications_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/NotificationController.java`
- `apps/web/src/shared/parts.jsx`
- `apps/web/src/styles/global.css`

### Added


Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 9 inventory

### Updated

- `CHANGED_FILES.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/core/media/feature_media.dart`
- `apps/Dialoo_App/lib/features/booking/booking_photo_gallery.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/tracking/TrackingSessionService.java`
- `apps/web/src/features/auth/LoginPage.jsx`
- `apps/web/src/features/auth/login.css`
- `apps/web/src/features/customer/Browse.jsx`
- `apps/web/src/features/customer/CustomerApp.jsx`
- `apps/web/src/features/provider/ProviderPage.jsx`

### Added

- `CUSTOMER_UI_CLOSURE.md`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 10 inventory

### Updated

- `CHANGED_FILES.md`
- `CUSTOMER_UI_CLOSURE.md`
- `IMPLEMENTATION_STATUS.md`
- `MEDIA_AND_UI_AUDIT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/localization/strings.dart`
- `apps/Dialoo_App/lib/features/booking/additional_work.dart`
- `apps/Dialoo_App/lib/features/booking/review_editor.dart`
- `apps/web/src/features/auth/LoginPage.jsx`
- `apps/web/src/features/customer/Browse.jsx`
- `apps/web/src/features/customer/Checkout.jsx`
- `apps/web/src/features/customer/CustomerApp.jsx`
- `apps/web/src/shared/parts.jsx`
- `apps/web/src/styles/global.css`
- `apps/web/test/ui/entry.jsx`

### Added

- `apps/Dialoo_App/test/customer_labels_test.dart`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 11 inventory

### Updated

- `CHANGED_FILES.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/features/notifications/notifications_data.dart`
- `apps/web/package.json`
- `apps/web/src/features/admin/RevenueConfiguration.jsx`
- `apps/web/src/shared/api.js`
- `apps/web/src/shared/otpRequests.js`
- `apps/web/src/shared/parts.jsx`
- `apps/web/src/shared/trackingClient.js`
- `apps/web/src/shared/ui.jsx`
- `apps/web/src/shared/useTrackingFeed.js`

### Added

- `LOCAL_UI_CLOSURE_CHECKLIST.md`
- `apps/web/src/shared/revenueProjection.js`
- `apps/web/src/shared/scopedRead.js`
- `apps/web/test/functionalLifecycle.test.mjs`

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V52 Revision 12 inventory

### Updated

- `CHANGED_FILES.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `LOCAL_UI_CLOSURE_CHECKLIST.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `REVENUE_MODEL.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/network/api_client.dart`
- `apps/Dialoo_App/lib/core/push/push_host.dart`
- `apps/Dialoo_App/lib/core/push/push_service.dart`
- `apps/Dialoo_App/lib/core/storage/token_store.dart`
- `apps/Dialoo_App/lib/features/auth/application/session_controller.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_data.dart`
- `apps/Dialoo_App/lib/features/tracking/tracking_screen.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/DeviceController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/NotificationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/FcmService.java`
- `apps/web/src/features/admin/RevenueConfiguration.jsx`
- `apps/web/src/shared/revenueProjection.js`
- `apps/web/test/functionalLifecycle.test.mjs`

### Added

- `SECURITY_AUDIT_REPORT.md`
- `apps/Dialoo_App/test/session_request_isolation_test.dart`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/PushAuthorizationTest.java`

### Removed

None.

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## V53 Revision 13 inventory

### Updated

- `CHANGED_FILES.md`
- `DATABASE_MIGRATIONS.md`
- `DEVICE_TEST_CHECKLIST.md`
- `IMPLEMENTATION_STATUS.md`
- `LOCAL_UI_CLOSURE_CHECKLIST.md`
- `PERFORMANCE_REPORT.md`
- `REQUIREMENT_TRACEABILITY.md`
- `REVENUE_MODEL.md`
- `SECURITY_AUDIT_REPORT.md`
- `SECURITY_NOTES.md`
- `TEST_REPORT.md`
- `apps/Dialoo_App/lib/core/push/push_service.dart`
- `apps/Dialoo_App/lib/features/notifications/notifications_data.dart`
- `apps/api/src/main/java/com/narayanix/dialoo/config/SecurityConfig.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/AdditionalWorkController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/BookingController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/DeviceController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/InspectionQuotationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/controller/RevenueConfigurationController.java`
- `apps/api/src/main/java/com/narayanix/dialoo/media/FeatureMedia.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/BookingService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/FcmService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/JwtService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/service/OtpService.java`
- `apps/api/src/main/java/com/narayanix/dialoo/tracking/StompAuthInterceptor.java`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/PushAuthorizationTest.java`
- `apps/web/src/features/customer/Home.jsx`

### Added

- `LOCAL_VERIFICATION_HANDOFF.md`
- `apps/api/src/main/resources/db/migration/V53__push_installation_fencing.sql`
- `apps/api/src/test/java/com/narayanix/dialoo/controller/Revision13MySqlTest.java`
- `apps/api/src/test/java/com/narayanix/dialoo/tracking/StompSubscriptionTest.java`

### Removed

None.

Generated output, caches, machine-local settings and Android Firebase configuration were excluded from this archive. The Android Gradle wrapper is included.

## Local verification session — 2026-12-13

Modified: `apps/api/src/main/java/com/narayanix/dialoo/DialooApplication.java`, `apps/api/src/test/java/com/narayanix/dialoo/controller/Revision13MySqlTest.java`, `apps/web/test/flutterLocalizationContract.test.mjs`, `apps/web/package.json`, `apps/web/package-lock.json`, `TEST_REPORT.md`, `SECURITY_AUDIT_REPORT.md`, `CHANGED_FILES.md`, `LOCAL_VERIFICATION_HANDOFF.md`, `IMPLEMENTATION_STATUS.md`.
Added: `apps/api/src/test/java/com/narayanix/dialoo/MigrationUpgradeMySqlTest.java`, `apps/api/src/test/java/com/narayanix/dialoo/FinanceRaceMySqlTest.java`, `FINAL_RELEASE_READINESS_REPORT.md`.
Flutter (`G:\Narayanix\Dialoo_App`): `lib/features/auth/application/session_controller.dart`, `lib/features/catalog/catalog_screens.dart`, `lib/features/profile/partner_portfolio.dart`, `lib/features/tracking/tracking_screen.dart`, `test/premium_layout_test.dart`, `pubspec.lock`.
Migrations: none added or changed (V1–V53 byte-identical to the baseline).

### V2.3 UI closure pass (2026-12-13)

API: `controller/LocalizedErrorAdvice.java` (new), `resources/i18n/errors-hi.json` (new), `config/SecurityConfig.java` (CORS allows `Accept-Language`), test `controller/LocalizedErrorAdviceTest.java` (new).
Web: `shared/localError.js` (new), `shared/api.js`, `shared/msg91.js`, `shared/native.js`, `shared/otpRequests.js`, `shared/maps/googleMaps.js`, `shared/useShareLocation.js`, `shared/ui.jsx`, `shared/parts.jsx`, `features/customer/CustomerApp.jsx`, `features/customer/Home.jsx`, `features/partner/PartnerShell.jsx`, `test/ui/entry.jsx`.
Flutter (`G:\Narayanix\Dialoo_App`): `lib/core/network/api_exception.dart`, `lib/core/network/api_client.dart`, `lib/core/providers.dart`, `lib/core/widgets/common.dart`, `lib/core/localization/strings.dart`, `lib/features/auth/presentation/login_screen.dart`, `lib/features/partner/partner_screens.dart`, `lib/features/catalog/catalog_screens.dart`, `test/ui_closure_audit_test.dart` (new), `test/localized_error_test.dart` (new).
No migrations added or edited.

## V54 Hindi catalogue names

Repository (worktree): `apps/api/src/main/resources/db/migration/V54__catalogue_hindi_names.sql` (new), `R__reporting_views.sql`; `controller/AdminController.java`, `CatalogController.java`, `BookingController.java`, `ProviderController.java`, `ServicePricingController.java`, `PortfolioController.java`, `NearbyController.java`, `NotificationController.java`; `service/BookingService.java`; `src/test/.../MigrationUpgradeMySqlTest.java`; web `src/shared/ui.jsx`, `parts.jsx`, `publicCatalogCache.js`, `features/admin/ManagementPages.jsx`, `features/customer/Browse.jsx`, `Checkout.jsx`, `Home.jsx`, `Tracking.jsx`, `features/partner/PartnerPortfolio.jsx`, `features/provider/ProviderDashboard.jsx`, `ProviderPage.jsx`, `ServicePricing.jsx`, `test/ui/entry.jsx`; docs.

Flutter (in place): `lib/core/localization/catalog_text.dart` (new), `lib/features/booking/booking_screens.dart`, `checkout_screen.dart`, `active_bookings.dart`, `lib/features/catalog/catalog_screens.dart`, `lib/features/customer/home_screen.dart`, `lib/features/partner/partner_screens.dart`, `service_pricing_screen.dart`, `lib/features/profile/partner_portfolio.dart`, `profile_screens.dart`, `test/ui_closure_audit_test.dart`, `test/catalog_text_test.dart` (new).

## V54 final local closure (2026-12-13)

Migrations: none added or changed (V1–V54 byte-identical).

* `apps/api/pom.xml`: Spring Boot 3.5.16, Azure/Firebase SDK upgrades, security patch pins, `jackson-dataformat-xml` exclusion.
* `apps/api/.../controller/ServicePricingController.java`: Partner rate upsert fixed (`UPSERT_OFFER`).
* `apps/api/.../controller/AdminController.java`: `hindiFollowing`; category, service and plan updates drop Hindi made stale by an English change.
* `apps/api/src/test/.../MigrationUpgradeMySqlTest.java`: rate upsert and rename checks on MySQL. New `JsonOnlyApiTest.java`.
* `apps/web/package.json`, `package-lock.json`, `vite.config.js`: Vite 6.4.6, esbuild 0.25.12, localhost binding, `dev:lan`, `hindiText` test in `npm test`.
* `apps/web/src/shared/hindiText.js` (new), `features/admin/ManagementPages.jsx`, `features/admin/admin.css`: stale-Hindi notice and save rule.
* `apps/web/src/features/admin/AdminApp.jsx`: follows `hashchange` (Back/Forward). `ManagementPages.jsx`: distinct keys for the service editor panels.
* `apps/web/test/hindiText.test.mjs` (new), `test/ui/entry.jsx`: editor tests.
* `tools/local-e2e/` (new): local journey scripts and README.
* Flutter (`G:\Narayanix\Dialoo_App`): `lib/core/config/app_config.dart`, `lib/main.dart`, `android/app/build.gradle.kts`, new `test/app_config_test.dart`.
* Docs: FINAL_RELEASE_READINESS_REPORT, SECURITY_AUDIT_REPORT, TEST_REPORT, CHANGED_FILES, DEVICE_TEST_CHECKLIST, DEPLOYMENT_GUIDE, BACKWARD_COMPATIBILITY, DATABASE_MIGRATIONS, IMPLEMENTATION_STATUS, PERFORMANCE_REPORT, REQUIREMENT_TRACEABILITY, LOCAL_UI_CLOSURE_CHECKLIST.
