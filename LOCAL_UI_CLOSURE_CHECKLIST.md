# Local UI closure checklist

Preserved open requirements: carry forward every source gap and acceptance check in [CUSTOMER_UI_CLOSURE.md](CUSTOMER_UI_CLOSURE.md), [MEDIA_AND_UI_AUDIT.md](MEDIA_AND_UI_AUDIT.md) and [DEVICE_TEST_CHECKLIST.md](DEVICE_TEST_CHECKLIST.md). Those matrices identify the individual screens and paths. This checklist adds verification to the existing screen inventory.

| Platform and screen | Paths | Source correction or runtime acceptance |
| --- | --- | --- |
| React/Flutter Customer authentication | auth/LoginPage.jsx and login.css; auth/presentation/login_screen.dart | Audit remaining Hindi errors and OTP labels. Test 320px and large text with keyboard open. Run the Hindi reset case in test/ui/entry.jsx. |
| Customer Home, discovery, comparison, profile, favourites | customer/Home.jsx, Browse.jsx, provider/ProviderPage.jsx; customer/home_screen.dart, catalog/catalog_screens.dart, profile/profile_screens.dart | Add category/read failure recovery and audit long controls and filters. Test banner-before-tracking, canonical artwork and account switch. |
| Customer booking and tracking display | customer/Checkout.jsx, Tracking.jsx, Bookings.jsx, LiveTrack.jsx; booking/checkout_screen.dart, booking_screens.dart, tracking/tracking_screen.dart | Verify keyboard-safe CTA and timeline, fix small-screen clipping and missing localized upload status. Exercise checkout upload failures and authorized video recovery. |
| Customer account and media | shared/BookingComplaints.jsx, FeatureMedia.jsx, AdditionalWork.jsx; booking/review_editor.dart, booking_complaints.dart, additional_work.dart, profile/profile_screens.dart | Audit remaining translations and file labels. Test expired artwork, error/retry and keyboard. Compare printed PDF with server receipt in Hindi and English. |
| Partner dashboard, jobs, pricing and profile | provider/ProviderDashboard.jsx, ServicePricing.jsx, partner/PartnerShell.jsx; partner/partner_screens.dart, service_pricing_screen.dart, profile/profile_screens.dart | Finish each state-specific narrow layout, pricing form label and canonical artwork gap listed in the media audit. Capture dashboard and booking screenshots at large text. |
| Partner portfolio, reviews, calls and evidence | partner/PartnerPortfolio.jsx, JobSteps.jsx; profile/partner_portfolio.dart, booking/booking_photo_gallery.dart | Verify compact Camera/Gallery and Call/Chat, poster, duration and authorized renewal. Fix remaining raw errors and upload labels. Rehearse both pre- and post-commit cancellation. |
| Admin moderation, banners, complaints and financial controls | admin/ModerationPage.jsx, ManagementPages.jsx, ComplaintsPage.jsx, RevenueConfiguration.jsx | Verify permission-checked refresh and narrow controls. Finish narrow form, bilingual and media acceptance from prior audit. |

Keep screenshot-dependent changes open until reproduced locally. Test Vivo and Samsung at default and large text scales in English and Hindi.

## V52 Revision 12

The existing Customer, Partner and Admin source findings remain open and assigned to the local UI closure phase. Check the live tracking initial loading state with narrow layouts and Hindi, and verify push routes only after session and booking authorization on both device models.

## V53 Revision 13

The existing Customer, Partner and Admin UI source and device backlog remains. Add checks for inactive scheduling conflict feedback and generic managed push alerts in English and Hindi, without changing the cosmetic backlog.

## V2.3 UI closure pass (2026-12-13)

- [x] Flutter automated audit: 28 Customer/Partner screens × en/hi × text 1.0/1.3/2.0 at 320×640 (`flutter test test/ui_closure_audit_test.dart`, 168/168).
- [x] Hindi leak assertion (any English UI text in Hindi fails, brand/codes/catalogue data allow-listed); mutation-checked.
- [x] Server errors localized (`Accept-Language: hi` → `localizedError`), checked live against the local API.
- [x] React 320 px DOM audit: Customer Home/Explore/Bookings/Account/404/Login, Partner dashboard/account/business sheet, Admin sign-in — en and hi.
- [ ] Admin signed-in screens at narrow widths.
- [ ] Receipts, complaints, review media, notification centre in the automated audit.
- [x] Hindi names for categories/services/plans: V54 + API + Admin fields + both apps; audit no longer allow-lists catalogue names. Native-speaker wording review still pending.
- [ ] Physical device pass (Vivo, Samsung): BLOCKED — no device attached.

## V54 final closure (2026-12-13)

* [x] Admin catalogue editors: the stale-Hindi notice on rename, "still matches" keep, and the clear-on-save rule (jsdom, 4 checks).
* [x] Admin Hindi catalogue over the live local API (12 checks).
* [x] Flutter UI audit still green (221 tests incl. 320 dp, Hindi, text ×2.0 cases).
* [x] Signed-in Admin browser walk-through: all 15 pages render; real Hindi editor add, rename and clear; 375 px editor; two defects fixed (hash navigation, duplicate keys). Uploads need Azure.
* [ ] Customer receipts/complaints/review media and Partner portfolio/media on devices: pending device session.
