# V51 Revision 4 media and UI source audit

| Surface | React | Flutter | Remaining source and device checks |
| --- | --- | --- | --- |
| Booking attachments, Before/After Work | BookingPhotoGallery.jsx uses AssetGallery and reload | booking_photo_gallery.dart uses shared photo viewer and booking reload | Check camera, upload cancellation and expired links on device |
| Customer and Partner reviews | Tracking.jsx, ProviderPage.jsx and PartnerPortfolio.jsx use authorized reloads | review_editor.dart, catalog_screens.dart and partner_portfolio.dart use authorized reloads | Review editing, replacement and moderation acceptance |
| Public and owned portfolio | PartnerPortfolio.jsx requests fresh list data | partner_portfolio.dart refreshes matching Riverpod list | Video poster coverage depends on server response. Test approved visibility and owned replacement |
| Complaints | Customer and Admin use authorized complaint reload | booking_complaints.dart reloads ticket | Test participant, staff and denied-user access |
| Inspection and additional work | Shared evidence gallery and parent reload | Shared evidence gallery and parent reload | Approved evidence immutability and renewal rehearsal |
| Admin moderation | Shared gallery | Admin is web-only | Per-row renewal remains open |

## Responsive source observations

The shared web gallery uses wrapped thumbnails and small retry controls. Flutter video actions now use a compact square footprint and show a poster when supplied. The existing Home banner and tracking order, sticky booking actions, compact booking controls and bundled fonts were preserved. Customer Home, checkout, authentication, discovery, notifications and Partner dashboard still need individual responsive and bilingual acceptance. No physical device was used.

Revision 5 adds the Admin moderation refresh action in `apps/web/src/features/admin/ModerationPage.jsx`. It reloads the existing authorized page while the gallery retains the selected media ID. Review and portfolio moderation runtime acceptance remains pending. React Home and Flutter Home now render eligible cached public banner artwork with offline actions disabled. Individual responsive and bilingual screen acceptance remains open.

## Revision 6 screen inventory

Flutter files below are relative to `apps/Dialoo_App/lib/features`. React files are under `apps/web/src/features`. The Flutter theme change applies across routes, and the React bundles retain their existing fonts. Localization-map parity passed; that check does not prove every label uses a translation. All listed device and runtime layout checks remain pending.

| Screen | Flutter / React sources | Source observation, change or remaining inspection |
| --- | --- | --- |
| Splash | auth/presentation/splash_screen.dart / customer/CustomerApp.jsx | Existing splash retained. Per-screen rendering audit open. |
| Login and OTP | auth/presentation/login_screen.dart / auth/LoginPage.jsx | Flutter uses SafeArea and truncates compact labels. Verify keyboard and Hindi OTP labels. |
| Customer Home | customer/home_screen.dart / customer/Home.jsx | Existing promotional and tracking layout retained. Verify offline art and wrapping. |
| All Services / categories | catalog/catalog_screens.dart / customer/Browse.jsx | Layout and bilingual closure remain open. |
| Service discovery / comparison | catalog/catalog_screens.dart / customer/Browse.jsx | Shared provider cards observed. Check filters, long labels and price rows. |
| Partner profile | catalog/catalog_screens.dart / provider/ProviderPage.jsx | Canonical image wired through shared avatar; image failure and renewal runtime open. |
| Checkout | booking/checkout_screen.dart / customer/Checkout.jsx | Flutter safe-area CTA and flexible price labels inspected. Verify keyboard, chip contrast and attachment progress. |
| Active booking | booking/active_bookings.dart / customer/Home.jsx | Flutter uses authorized photo with avatar/category fallback. Check long labels and placement. |
| Booking details | booking/booking_screens.dart / customer/Tracking.jsx | Shared avatar, timeline and gallery present. Verify local timestamps and Call/Chat. |
| Booking history | booking/booking_screens.dart / customer/Bookings.jsx | Shared avatar present. Check pagination, labels and time/touch behavior. |
| Live tracking | tracking/tracking_screen.dart / customer/LiveTrack.jsx | React preserves canonical image on partial responses and wraps the contact controls on narrow screens. Device verification open. |
| Reviews | booking/review_editor.dart / customer/Tracking.jsx | Shared gallery renewal retained. Check selected/unselected stars, focus order and photo replacement. |
| Favourites | profile/profile_screens.dart / customer/More.jsx | Dedicated source-level closure still open. |
| Notifications | notifications/notifications_screen.dart / customer/CustomerApp.jsx | Flutter localized heading and generic notification icon observed. Notification-artwork contract and per-row validation open. |
| Complaints | booking/booking_complaints.dart / admin/ComplaintsPage.jsx and shared/BookingComplaints.jsx | Authorized refresh retained. Layout, uploads, and status wording remain open. |
| Customer profile | profile/profile_screens.dart / customer/More.jsx | Detailed responsive and bilingual closure remains open. |
| Receipts | booking/additional_work.dart / shared/AdditionalWork.jsx | Print/share preserved. Verify Hindi, long adjustment labels and device PDF. |
| Partner Dashboard | partner/partner_screens.dart / provider/ProviderDashboard.jsx | Flutter now uses authorized profile photo before bundled avatar. Compact summary layout acceptance open. |
| My Services and Pricing | partner/service_pricing_screen.dart / provider/ServicePricing.jsx | No pricing changes. Verify labels and narrow forms. |
| Booking requests / active jobs | partner/partner_screens.dart / provider/ProviderDashboard.jsx | State-based actions preserved. Separate per-state responsive closure open. |
| Partner booking details / Start Work / completion | partner/partner_screens.dart / partner/JobSteps.jsx | Sticky action retained. Verify small screens, keyboard, evidence gating and local time. |
| Before and After Work | booking/booking_photo_gallery.dart / shared/BookingPhotoGallery.jsx | Flutter loading tiles and authorized retry. Web upload cancellation and stage-change cleanup. Test committed-versus-cancelled upload race. |
| Inspection quotation | booking/inspection_quotations.dart / shared/InspectionQuotations.jsx | Existing authorized evidence reload preserved. Form and media acceptance open. |
| Additional work | booking/additional_work.dart / shared/AdditionalWork.jsx | Existing authorized evidence reload preserved. Check long titles and narrow forms. |
| Portfolio | profile/partner_portfolio.dart / partner/PartnerPortfolio.jsx | Shared viewer, authorized refresh and supplied posters. Historical codecs/posters and layout acceptance open. |
| Partner reviews | profile/partner_portfolio.dart / partner/PartnerPortfolio.jsx | Shared media retained. Verify translation and reply editor layouts. |
| Earnings / recorded payments | partner/partner_screens.dart / provider/ProviderDashboard.jsx | Payment labels and partner-side responsive review still open. |
| Business profile / settings | profile/profile_screens.dart / partner/PartnerShell.jsx | Canonical profile image retained. Complete narrow editor and settings audit. |
| Admin moderation / banner management | Web only, admin/ModerationPage.jsx and admin/ManagementPages.jsx | Existing authorized moderation refresh and artwork opt-in retained. Verify media actions and forms at narrow widths. |

### Media and artwork gaps

Booking video rows still lack generated posters in the current server contract, and some older feature videos have no poster. Shared React video shows duration after metadata loads. Flutter booking videos already display duration after opening. Verify technical-label removal on all upload/error surfaces. Private media remains outside persistent public caches. Revision 5 public artwork retains explicit opt-in, platform scope, current version, a two-image limit, five-minute expiration and a 256 KiB per-image limit. The available Node cache tests were rerun. End-to-end Azure and Flutter cache checks remain pending.

## V52 Revision 7 media and screen changes

| Surface | Inspected source and result | Remaining verification or source gap |
| --- | --- | --- |
| Booking attachments | BookingPhotoService returns optional authorized thumbnailUrl. Shared React gallery consumes it and Flutter booking_photo_gallery.dart shows it with a compact play control. | Older videos use a play icon. Disposable Azure permission and URL expiry checks are pending. |
| Before and After Work | BookingPhotoGallery.jsx separates cancellation from success, localizes upload failures and directs users to refresh before retrying an uncertain upload. Server still enforces photo-only stages. | Verify cancellation before and after server commit. |
| Booking history | Bookings.jsx distinguishes first-load failure from an empty list and clears errors after successful polling. global.css wraps status and amount below the text on narrow screens. Existing canonical artwork stays in ProviderAvatar. | Verify long Hindi strings and large text on devices. |
| Reviews, portfolio and complaints | Existing shared playback and authorized refresh retained. | Per-screen media/error, Hindi labels and responsive closure remain open. |
| Inspection and additional work | Existing photo-only evidence and immutable handling retained. | Per-state layout and label closure remains open. |
| Admin moderation and booking media | Existing authorized booking gallery receives optional poster. Admin booking media size includes uploaded poster bytes. | Permission and renewal integration rehearsal pending. |

The Revision 6 inventory remains the list of open screen-by-screen responsive, localization and artwork review. This continuation did not complete that audit. Notification identity artwork remains open. Node translation-key parity still passes, but does not test every screen label.

## V52 Revision 8 inspected integrations

| Surface | Actual changed files and correction | Source or runtime gap |
| --- | --- | --- |
| Booking attachments, Before/After Work | booking_photo_gallery.dart and media_image_viewer.dart return to the authorized gallery and reload after a full-screen photo failure. Retry uses the existing translation. | Expired-link runtime check remains. Video-dialog renewal remains open. |
| Reviews, portfolio, complaints, quotes and additional work | feature_media.dart and media_image_viewer.dart expose the same localized recovery wherever an authorized reload callback is already wired. | Verify each parent route independently; all-surface labels and video retry remain open. |
| Customer booking notifications | NotificationController.java enforces booking ownership and Customer-session scope before canonical artwork lookup. parts.jsx and notifications_screen.dart use shared avatars and safe fallbacks. global.css wraps narrow web rows. | Compare CUSTOMER and PROVIDER sessions, unowned bookings, hidden photos, long Hindi text and image failure on staging. |
| React notification list errors | parts.jsx uses bilingual error and retry labels and clears the error after successful reload. | Runtime retry and screen reader verification remain. |

Other screens and artwork consumers remain open where the earlier audit did not establish closure. Flutter locale and font configuration was preserved.

## V52 Revision 9 Customer changes
Flutter booking and feature video initialization and playback failures can return to the authorized parent reload. Localized failure labels are available in both languages. Historical videos and existing posters are preserved. CUSTOMER_UI_CLOSURE.md records screen-level changes and open items.

## V52 Revision 10
Customer favourites now reset across account changes. Browse errors expose localized retry, and failed checkout attachments are distinguished from booking failures. See the Customer closure matrix for scope and new runtime tests.
