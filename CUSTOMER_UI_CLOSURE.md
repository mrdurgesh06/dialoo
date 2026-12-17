# Customer UI closure, V52 Revision 9

This checkpoint advances Customer source work. A runtime check is separate from an unfinished source audit. No physical device was used.

| Screen | React / Flutter source | Source findings and corrections |
| --- | --- | --- |
| Splash | customer/CustomerApp.jsx / auth/presentation/splash_screen.dart | Existing branded shell preserved. Individual responsive sign-off remains open. |
| Login and OTP | auth/LoginPage.jsx and login.css / auth/presentation/login_screen.dart | React password-reset copy and accessible OTP controls are bilingual. Narrow OTP columns shrink and the primary action wraps. Flutter retains its SafeArea and scroll layout. Browser and device input checks remain pending. |
| Home | customer/Home.jsx / customer/home_screen.dart | Banner-before-tracking order retained. Shared Partner cards use published artwork; full responsive audit open. |
| All Services and categories | customer/Browse.jsx / catalog/catalog_screens.dart | Web sorting accessible name translated. Filter, category and long-label closure remains open. |
| Discovery and Partner comparison | customer/Browse.jsx / catalog/catalog_screens.dart | Shared avatar and rate layout retained; narrow comparison and bilingual coverage remain open. |
| Partner profile | provider/ProviderPage.jsx / catalog/catalog_screens.dart | Web Verified and Favourite labels now bilingual. Shared avatar remains canonical. |
| Favourites | customer/More.jsx / profile/profile_screens.dart | Existing Flutter PartnerCard reused. Individual web and Flutter source closure remains open. |
| Checkout | customer/Checkout.jsx / booking/checkout_screen.dart | Flutter already uses scrollable form, drag keyboard dismissal and canonical artwork. Full web and attachment label audit remains open. |
| Active booking | customer/Home.jsx / booking/active_bookings.dart | Existing compact card and canonical Flutter artwork preserved. Long labels pending review. |
| Booking details | customer/Tracking.jsx / booking/booking_screens.dart | Shared booking photo/video renewal updated. Timeline and local time handling preserved. Remaining layout audit open. |
| History | customer/Bookings.jsx / booking/booking_screens.dart | Revision 7 error/empty differentiation and canonical artwork preserved. Device checks pending. |
| Live tracking display | customer/LiveTrack.jsx / tracking/tracking_screen.dart | TrackingSessionService adds canonical avatar index after existing authorization. Flutter prefers authorized photo, then canonical asset, then emoji. Tracking behavior unchanged. |
| Inspection quotations | shared/InspectionQuotations.jsx / booking/inspection_quotations.dart | Existing authorized gallery refresh and photo-only evidence preserved. Full form audit open. |
| Additional work | shared/AdditionalWork.jsx / booking/additional_work.dart | Existing gallery callback and immutable evidence preserved. Full form and label audit open. |
| Receipt | shared/AdditionalWork.jsx / booking/additional_work.dart | Android print and server totals preserved. Narrow and bilingual closure open. |
| Reviews | customer/Tracking.jsx / booking/review_editor.dart | Uses shared media recovery when parent refresh is available. Remaining form and media acceptance open. |
| Notifications | shared/parts.jsx / notifications/notifications_screen.dart | Revision 8 owned-booking artwork and localized retry preserved. No lifecycle changes. |
| Complaints | shared/BookingComplaints.jsx / booking/booking_complaints.dart | Existing authorized parent refresh retained. Remaining upload/error and layout audit open. |
| Profile and settings | customer/More.jsx and CustomerApp.jsx / profile/profile_screens.dart | Customer navigation accessible names localized. Remaining individual controls and settings audit open. |

Verification: 51 Node tests, including Flutter map parity; Java production compilation; service worker syntax. These do not exercise rendered OTP or video renewal. Runtime commands are in TEST_REPORT.md.

## Revision 10 source outcomes

The source paths above are the cross-platform map. New tests are in `apps/web/test/ui/entry.jsx` and `apps/Dialoo_App/test/customer_labels_test.dart`. Neither new test suite ran here. All device, browser rendering and staging verification remain pending.

| Group | Source status | Revision 10 correction or specific remaining gap |
| --- | --- | --- |
| Splash | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | No Revision 10 splash corrections. Large-text splash layout has not been audited in both clients. |
| Login and OTP | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | React reset labels now identify their inputs. Component test covers the Hindi reset flow. Narrow OTP viewport and complete Flutter error copy remain unverified at source review level. |
| Home | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Customer shell remounts on account change, clearing its Home artwork/favourites cache. Individual banner and nearby rail responsive closure remains open. |
| All Services and categories | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Browse selector width constrained. Category-load errors remain silent. |
| Discovery and Partner comparison | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | React filter chips expose pressed state. Error has a localized retry distinct from no results. Flutter category failure messages remain open. |
| Partner profile | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Canonical components preserved. Image renewal and narrow profile control audit remain open. |
| Favourites | SOURCE IMPLEMENTED — RUNTIME VERIFICATION PENDING | Customer shell identity scopes previous responses and cached cards. Hook localizes add/failure toasts, guards repeat clicks and ignores stale reads. React test verifies late response after remount. Flutter already renders PartnerCard and retries unavailable provider details. |
| Checkout | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Web attachment error tells the user the booking was unsubmitted, and coupon controls and bill wrap better. Component harness verifies failure and no submission. Flutter attachment copy and keyboard acceptance remain open. |
| Active booking | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Long-label layout and empty-state behavior remain unaudited. |
| Booking details | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Existing timeline and media callbacks retained. Narrow timeline and action audit remains open. |
| History | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Existing React error/empty separation retained. Flutter long status-label review remains open. |
| Live tracking display | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Previous canonical artwork fallback retained. Small-screen overlay/large-text audit remains open. |
| Inspection quotations | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Long line-item labels and attachment actions still need source review. |
| Additional work | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Flutter scroll dismisses keyboard and refresh has a localized tooltip. Long item and approval labels remain open. |
| Receipt | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Flutter print/share retained. Long financial label wrapping and narrow receipts remain open. |
| Reviews | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Flutter comment field now has a translated label. Media upload error and edit-form audit remains open. |
| Notifications | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Owned booking artwork and retry retained. Remaining accessible control and long-text audit open. |
| Complaints | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Existing signed-link reload retained. Attachment upload and form errors not exhaustively localized. |
| Profile and settings | SOURCE INCOMPLETE — SPECIFIC DEFECT REMAINS | Remaining settings controls, long labels and partial artwork responses remain open. |

## V2.3 UI closure pass (2026-12-13)

Automated: `Dialoo_App/test/ui_closure_audit_test.dart` renders Onboarding, Login, Register, Forgot password, Search, Partner comparison, Partner profile, Checkout, Customer profile, Favourites, Addresses and Customer booking in all six states (REQUESTED, ACCEPTED, ON_THE_WAY, IN_PROGRESS, COMPLETED, CANCELLED) at 320×640 in English and Hindi at text scale 1.0/1.3/2.0. It scrolls each list one viewport at a time and fails on overflow/exceptions or English UI text in Hindi. Result: all pass after fixes — VERIFIED (automated, not on device).

Fixed in this pass: Partner profile service-row overflow (all scales); server business errors now shown in reviewed Hindi (`localizedError`); MSG91 OTP failures shown with app strings in Hindi; web `<html lang>` now follows the chosen language; web 404 page, coupon "OFF", sheet "Close" and notification labels localized.

React (browser, 320 px, local API): Home, Explore, Bookings, Account, 404 and Login in English and Hindi have no element outside the viewport — VERIFIED (local browser).

Still open: receipt, complaints, review-media and notification flows are not in the automated audit; category/service/plan names now have Hindi (V54; wording review by a native speaker pending); physical-device checks — BLOCKED (no device attached).
