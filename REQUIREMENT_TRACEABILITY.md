# Dialoo V2.3 master prompt traceability — V51 Revision 7 (V52)

Source paths and feature names refer to the packaged monorepo. Integrated features can still require runtime acceptance. The current Java source compilation, direct assertions and Node tests are described in TEST_REPORT.md. API integration, React UI/build, Flutter runtime, MySQL concurrency and device acceptance remain blocked or unperformed unless stated.

| Master requirement | Status | Relevant source and integration | Coverage, verification and remaining gap |
| --- | --- | --- | --- |
| 1. Existing project context | Integrated | apps/api, apps/web, apps/Dialoo_App | Existing monorepo continued. Azure, Render and devices untested. |
| 2. Non-negotiable requirements | Partial | Flyway and all three apps | V1–V51 preserved; full regression pending. No production changes. |
| 3. Revenue model | Partial | RevenueConfigurationController, Admin RevenueConfiguration.jsx | FREE and audited proposals. Scheduling and reminders not implemented. |
| 4. Smart service pricing | Partial | PricingService, BookingTax, checkout clients | Four bases and configured non-inspection tax, including new additional work in V46. Booked tax now applies to eligible inspection fees and repair charges. V49 adds original service and travel reduction limits. Approval integration remains unverified. |
| 5. Admin pricing | Integrated | ServicePricingController, LocationPricing.jsx, PartnerTaxEligibility.jsx | Bounds, exceptions, location and eligibility versions. Runtime unverified. |
| 6. Partner services and pricing | Integrated | ServicePricing.jsx, service_pricing_screen.dart | Rates, policy visibility and exceptions. Runtime unverified. |
| 7. Service-first discovery | Partial | CatalogController, Browse.jsx, catalog_screens.dart | Selected service and category rollups use effective location bounds. Category filtering is compiled, with MySQL and client runtime pending. Scoped exceptions are connected to discovery and checkout in V50. MySQL integration remains unverified. |
| 8. Checkout consistency | Integrated | PricingService and BookingService, both checkouts | Signed versions and recomputation. End-to-end security tests pending. |
| 9. Booking price snapshots | Integrated | BookingService, migrations V33/V37/V41/V44 | Frozen pricing identities. Historical migration tests blocked. |
| 10. Inspection quotations | Partial | InspectionQuotationController, Web/Flutter inspection screens | Approval and evidence integrated. V47 stores repair tax and net line amounts and displays tax in React and Flutter. Arithmetic assertions passed. Approval races and MySQL pending. |
| 11. Additional work and revisions | Partial | AdditionalWorkController and Web/Flutter adjustment forms | Metered extensions, evidence, reductions and tax deltas. V46 taxable positive additions feed existing React and Flutter tax displays and invoice totals. JUnit and race verification pending. |
| 12. Completion and invoice | Partial | BookingService, AdditionalWork.jsx, additional_work.dart | Receipts, Android sharing and inspection closure. Repair tax shown in receipt data. Android Print and Save as PDF source integrated. Device and reconciliation rehearsal pending. |
| 13. Flutter UI redesign | Partial | apps/Dialoo_App/lib/features | Major layouts integrated. Accessibility and device audit pending. |
| 14. Compact buttons | Partial | Flutter theme and booking screens | Existing compact actions; app-wide target verification pending. |
| 15. Media gallery | Partial | FeatureMedia.jsx, feature_media.dart, booking gallery | Reuse for evidence. V48 React touch swipe added. Shared Flutter photo viewer, feature video duration and complaint refresh integrated. Review and portfolio refresh are connected in Revision 4. Revision 5 adds public artwork and Admin moderation renewal. Isolated Azure and client runtime checks remain open. |
| 16. Customer Home | Integrated | home_screen.dart, active_bookings.dart | Compact tracking below banners. Device verification pending. |
| 17. Partner booking details | Integrated | partner_screens.dart | Sticky actions, contacts and evidence. Device verification pending. |
| 18. Customer booking details | Integrated | Tracking.jsx, booking_screens.dart | Tracking, receipts and approvals. Device verification pending. |
| 19. Chips, forms and typography | Partial | Flutter theme, checkout, catalog and strings | Contrast improved; complete font and language audit pending. |
| 20. Partner artwork synchronization | Partial | ProfileMediaService and avatar consumers | Canonical images present; all surfaces need audit. |
| 21. Reviews | Partial | Review controllers and Flutter review widgets | Golden stars and existing review flow. Media acceptance pending. |
| 22. Timeline and UTC | Integrated | Tracking.jsx and booking_screens.dart | Connected stages and UTC handling. Device/locale checks pending. |
| 23. GPS and navigation | Partial | Tracking controllers and tracking screen | Live ETA and fallback integrated. V48 Flutter marker anchors separate exactly coincident markers. Manual map movement pauses follow. Revision 4 scopes sockets to account and role. Lifecycle optimization and device QA remain. |
| 24. Startup and splash | Partial | Session restoration, Flutter splash | Coalesced reads and bounded recovery. V47 Flutter first-frame and session restoration markers. Lazy-init audit and device timings pending. |
| 25. OTP speed | Partial | otpRequests.js, Flutter auth | Config cache and dedupe. V47 Flutter submission and verification spans. V48 configuration and widget markers added. External timing and device verification remain. |
| 26. Firebase and notifications | Partial | Flutter notification and Firebase services | Deferred startup; V51 serializes unread refreshes and times initialization. Runtime and remaining lifecycle audit are open. |
| 27. Backend and API performance | Partial | API clients, checkout and Admin controllers | Bounded request paths. V47 adds bounded Flutter offline catalog metadata and stale refresh protection. V48 React allowlists public catalog metadata persistence. Profiling, banner/artwork caching and invalidation remain. |
| 28. Azure and media performance | Partial | FeatureMedia and private media endpoints | Locked orphan cleanup and counters. V48 configures terminal evidence expiry; V51 adds persistent retry backoff and deletion counters and exposes Admin attached and queued counts. Azure failure/hold/race rehearsal and broader cache pending. |
| 29. Admin updates | Integrated | Catalog, operations, settings and revenue screens | New versioned controls. UI runtime unverified. |
| 30. DB and compatibility | Partial | V44–V47 and DATABASE_MIGRATIONS.md | V1–V51 verified byte-for-byte. Fresh and upgrade testing blocked. |
| 31. Security and permissions | Partial | Quote, booking, payment and media controllers | Changed paths reviewed. Ownership and concurrency integration not run. |
| 32. Flutter build/APK | Partial | Android source and APK_BUILD_GUIDE.md | Build guide included. SDK verification not run. |
| 33. Performance targets | Pending | PERFORMANCE_REPORT.md | Device, Render and MSG91 measurements outstanding. |
| 34. Testing | Partial | Java and Node tests | 51 Node tests and three direct FFmpeg booking poster checks. Maven/JUnit, React UI and Flutter blocked. |
| 35. Physical-device acceptance | Pending | DEVICE_TEST_CHECKLIST.md | Vivo and Samsung acceptance outstanding. |
| 36. Execution order | Partial | V43–V47 source and inventory | Tax, discovery, evidence and caching advanced. Remaining work above. |
| 37. Documentation | Integrated | Status, test, architecture and migration guides | Latest verification and blockers documented. |
| 38. Final deliverables | Partial | Cumulative V52 ZIP | Incomplete checkpoint contains updated source and documentation. |
| 39. Verification report | Integrated | TEST_REPORT.md | Counts and blockers reported separately. |
| 40. Final acceptance | Pending | Acceptance and security guides | Remaining implementation and full verification required. |

## V52 Revision 8 delta

| Requirement area | Source evidence | Status |
| --- | --- | --- |
| Notification identity and responsive list | NotificationController.java, notifications_data.dart, notifications_screen.dart, parts.jsx, global.css | Scoped Customer booking artwork, bilingual retry and web wrapping implemented. Runtime pending. |
| Media renewal | media_image_viewer.dart, feature_media.dart, booking_photo_gallery.dart | Full-screen photo recovery implemented for galleries with authorized reload. Remaining video renewal and label coverage incomplete. |
| Complete screen review | MEDIA_AND_UI_AUDIT.md | Source and device closure incomplete. |

## V52 Revision 9 delta
Video recovery (shared Flutter feature and booking galleries), Customer auth text and narrow OTP layout, and tracking artwork fallback were updated. See CUSTOMER_UI_CLOSURE.md for source paths, remaining implementation and runtime verification. Customer source closure remains incomplete.

## V52 Revision 10 delta
Customer favourites isolation, responsive discovery and checkout adjustments, localized failure recovery, and Flutter form labels were updated. See CUSTOMER_UI_CLOSURE.md for source-by-source outcomes. Customer source closure and new component runtime verification remain incomplete.

## V52 Revision 11 delta
Tracking and notification lifecycle, OTP timing, and inactive revenue scheduling preview advanced in useTrackingFeed.js, trackingClient.js, scopedRead.js, parts.jsx, notifications_data.dart, api.js and RevenueConfiguration.jsx. The UI backlog is carried forward in LOCAL_UI_CLOSURE_CHECKLIST.md. See IMPLEMENTATION_STATUS.md for remaining source and TEST_REPORT.md for verification.

## V52 Revision 12 delta

Existing 40-section classifications and the UI backlog remain in force. The Flutter authenticated API and session changes, push authorization and tracking guards are implemented with runtime verification pending. The inactive Admin revenue phase calculation passed Node behavioral tests. Native end-to-end lifecycle, server-side installation ordering, revenue scheduling deduplication, financial and evidence race integration tests, API query inventory and the file-level cumulative audit remain incomplete. See SECURITY_AUDIT_REPORT.md for inspected source paths, test coverage and security blockers, and CHANGED_FILES.md for the actual source comparison.

## V53 Revision 13 delta

The 40-section matrix remains the baseline. This checkpoint advances 3/29 (inactive revenue validation), 8 (checkout retry), 10/11/28 (batched evidence access), 23 (new STOMP subscription authorization), 25 (single-use OTP verification), 26 (Flutter push fencing), 27 (hidden banner polling and evidence batching), and 30/31/34/37–39 (V53, security findings, test source and local handoff). Section 26 still needs real Firebase account/role delivery checks and tap lifecycle tests, 23 needs STOMP expiry for existing subscriptions and fallback/map lifecycle tests, and 10–12/31/34 still need full financial race and disputed cleanup integration fixtures. Section 24 still needs a distinct network-ready trace and the broader request/query review. Sections 13–22 and 35 retain the screen-by-screen UI backlog and device acceptance requirements. See IMPLEMENTATION_STATUS.md, SECURITY_AUDIT_REPORT.md and LOCAL_VERIFICATION_HANDOFF.md for the precise remaining defects and verification steps.

## V54 final closure — 40-section review (2026-12-13)

Classifications: **COMPLETE — VERIFIED LOCALLY**, **SOURCE IMPLEMENTED — VERIFICATION PENDING**, **EXTERNAL DEPENDENCY PENDING**, **NOT IMPLEMENTED / OPEN**.

| # | Requirement | Classification | Evidence / remaining gap |
| --- | --- | --- | --- |
| 1 | Existing project context | COMPLETE — VERIFIED LOCALLY | Main project and the standalone Flutter app are the only targets; worktree sync verified by checksum. |
| 2 | Non-negotiable requirements | COMPLETE — VERIFIED LOCALLY | V1–V54 byte-identical, FREE mode, no production access, nothing committed/pushed/deployed. |
| 3 | Revenue model | SOURCE IMPLEMENTED — VERIFICATION PENDING | FREE verified end to end (`revenueMode: FREE`, no fee). Proposal scheduling reminders remain open. |
| 4 | Smart service pricing | COMPLETE — VERIFIED LOCALLY | FIXED, HOURLY (rounded to the increment), UNIT (minimum enforced) and INSPECTION verified against MySQL. |
| 5 | Admin pricing | SOURCE IMPLEMENTED — VERIFICATION PENDING | Pricing-type policies set through the Admin API in the E2E run; browser pass and exception review UI pending. |
| 6 | Partner services and pricing | SOURCE IMPLEMENTED — VERIFICATION PENDING | Rate save was broken on MySQL 8.0 and is fixed with a MySQL test; device UI pending. |
| 7 | Service-first discovery | SOURCE IMPLEMENTED — VERIFICATION PENDING | Hindi search and public catalogue verified on the API; device pending. |
| 8 | Checkout consistency | COMPLETE — VERIFIED LOCALLY | Signed quote token required; tampered token rejected; totals match preview. |
| 9 | Booking price snapshots | COMPLETE — VERIFIED LOCALLY | Snapshot pricing type and amounts checked in `booking_price_snapshots`/`bookings`. |
| 10 | Inspection quotations | COMPLETE — VERIFIED LOCALLY | Arrival gate, draft/submit/approve, credit-on-approval and start gate verified; invoice reconciles. |
| 11 | Additional work and revisions | COMPLETE — VERIFIED LOCALLY | Approve, reject, idempotent request key, extra minutes/units, ownership checks. |
| 12 | Completion and invoice | COMPLETE — VERIFIED LOCALLY | Final-amount guard, payment record, invoices reconcile; receipt rendering on devices is part of 35. |
| 13 | Flutter UI redesign | SOURCE IMPLEMENTED — VERIFICATION PENDING | 221 widget tests incl. 320 dp / Hindi / text ×2.0; device pass pending. |
| 14 | Compact buttons | SOURCE IMPLEMENTED — VERIFICATION PENDING | Widget audit only; device pending. |
| 15 | Media gallery | EXTERNAL DEPENDENCY PENDING | Needs a non-production Azure container. |
| 16 | Customer Home | SOURCE IMPLEMENTED — VERIFICATION PENDING | Order preserved (tracking card below banners); device pending. |
| 17 | Partner booking details | SOURCE IMPLEMENTED — VERIFICATION PENDING | Device pending. |
| 18 | Customer booking details | SOURCE IMPLEMENTED — VERIFICATION PENDING | Data verified by API; device pending. |
| 19 | Chips, forms and typography (incl. Hindi catalogue) | SOURCE IMPLEMENTED — VERIFICATION PENDING | V54 Hindi names verified on API, jsdom and Flutter tests; rename rule fixed; device pending. |
| 20 | Partner artwork synchronization | SOURCE IMPLEMENTED — VERIFICATION PENDING | Unchanged this session; surface audit on devices pending. |
| 21 | Reviews | EXTERNAL DEPENDENCY PENDING | Text reviews verified (duplicate and intruder rejected); review media needs Azure. |
| 22 | Timeline and UTC | SOURCE IMPLEMENTED — VERIFICATION PENDING | Status history rows verified; device/locale pending. |
| 23 | GPS and navigation | SOURCE IMPLEMENTED — VERIFICATION PENDING | Arrival endpoint verified (manual path, ownership); live GPS needs devices. |
| 24 | Startup and splash | SOURCE IMPLEMENTED — VERIFICATION PENDING | Production-API guard added; profile-mode timings need devices. |
| 25 | OTP speed | EXTERNAL DEPENDENCY PENDING | Needs MSG91 test widget and phone; dev-mode OTP and cooldown verified locally. |
| 26 | Firebase and notifications | EXTERNAL DEPENDENCY PENDING | Needs a disposable Firebase project. |
| 27 | Backend and API performance | NOT IMPLEMENTED / OPEN | N+1/duplicate-request/polling review not advanced this session. |
| 28 | Azure and media performance | EXTERNAL DEPENDENCY PENDING | Needs Azure. |
| 29 | Admin updates | COMPLETE — VERIFIED LOCALLY | Signed-in browser pass of all Admin pages plus the real Hindi editors; hash-navigation and duplicate-key defects fixed. Media uploads need Azure (15/28). |
| 30 | DB and compatibility | COMPLETE — VERIFIED LOCALLY | Fresh V1→V54 and V52→V54 upgrade on MySQL 8.0.46; R__ dependency on V54 documented. |
| 31 | Security and permissions | COMPLETE — VERIFIED LOCALLY | Ownership/negative paths in E2E; npm 0 and pub 0 advisories; Maven 3 unreachable advisories (Spring 7-only fixes); XML converter excluded. |
| 32 | Flutter build/APK | EXTERNAL DEPENDENCY PENDING | Needs the existing Dialoo key and explicit approval; guards reviewed, not executed. |
| 33 | Performance targets | EXTERNAL DEPENDENCY PENDING | Needs devices (profile mode) and Render/MSG91 timings. |
| 34 | Testing | COMPLETE — VERIFIED LOCALLY | Backend 137, web 60 + 76, Flutter 221, E2E 59 + 12. |
| 35 | Physical-device acceptance | EXTERNAL DEPENDENCY PENDING | No device attached. |
| 36 | Execution order | SOURCE IMPLEMENTED — VERIFICATION PENDING | Source closure done; device and external gates remain. |
| 37 | Documentation | COMPLETE — VERIFIED LOCALLY | All listed documents updated for V54. |
| 38 | Final deliverables | SOURCE IMPLEMENTED — VERIFICATION PENDING | Source in place, uncommitted; no ZIP per instruction; no release artifacts. |
| 39 | Verification report | COMPLETE — VERIFIED LOCALLY | TEST_REPORT.md and FINAL_RELEASE_READINESS_REPORT.md. |
| 40 | Final acceptance | EXTERNAL DEPENDENCY PENDING | NOT RELEASE READY until device, Azure, Firebase, MSG91, signing and the Admin browser pass are complete. |

Totals: COMPLETE — VERIFIED LOCALLY: 14; SOURCE IMPLEMENTED — VERIFICATION PENDING: 16; EXTERNAL DEPENDENCY PENDING: 9; NOT IMPLEMENTED / OPEN: 1.

## V2.3.0 release pass — changes to the 40-section review (2026-12-16/17)

| # | Section | New classification | Evidence |
| --- | --- | --- | --- |
| 27 | Backend and API performance | COMPLETE — VERIFIED LOCALLY | Authenticated customer/partner benchmarks on 306k notifications / 20k bookings; 16-client concurrency 0 errors; N+1 check per endpoint; discovery N+1 fixed (13 → 3 statements); JPA removed. `docs/release/v2.3.0/PERFORMANCE_REPORT.md` |
| 32 | Flutter build/APK | COMPLETE — VERIFIED LOCALLY | Signed universal, 3 ABI APKs and AAB with the new release key (owner-approved); `apksigner`/`jarsigner` verified; installed and launched on Vivo V2205 |
| 33 | Performance targets | PARTIALLY MET | API targets met; Android start-up measured (cold median 545 ms, warm 184 ms to first frame); local API start 21–31 s misses the 15 s target on this PC; OTP delivery not measured |
| 35 | Physical-device acceptance | EXTERNAL DEPENDENCY PENDING | Vivo: install/launch/start-up/memory/no crash. Customer/partner flows not run: USB link dropped; Samsung never connected |
| 40 | Final acceptance | NOT RELEASE READY | Pushed to `release/v2.3.0`; production deploy blocked on DB backup/rehearsal; device and external-service acceptance pending |

Updated totals: COMPLETE — VERIFIED LOCALLY: 16; SOURCE IMPLEMENTED — VERIFICATION PENDING: 16; EXTERNAL DEPENDENCY PENDING: 6; PARTIALLY MET: 1; NOT RELEASE READY: 1; NOT IMPLEMENTED / OPEN: 0.
