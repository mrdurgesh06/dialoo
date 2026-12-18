# Dialoo V2.2 implementation status

| Area | Source status |
| --- | --- |
| Existing release work | V1–V26 migrations and existing booking, payments, banners, partner avatars, tracking, rebooking, favourites, booking media, and work-photo requirements retained. |
| Partner portfolio | API, React and Flutter authoring, ordering, visibility, customer gallery, photo/video previews, booking action, and admin moderation implemented. Only separately uploaded portfolio media can be published. |
| Photo reviews | Completed-booking eligibility, one review per booking, photos, a 30-day edit window, partner replies, verified-customer labels, rating distribution, and admin moderation implemented. |
| Complaint evidence | Authorized participants can add photo/video drafts on React and Flutter. Staff review from the complaint detail. Active complaints retain evidence. Closed evidence is retained indefinitely by default with an optional configurable expiry. |
| Profiles | Dual-code phone change with account/session binding, customer profile editing, public opt-in partner artwork, and weekly partner schedules implemented. Personal customer photos remain private. Shared Partner artwork is used across discovery, booking, chat and tracking. See ARTWORK_COMPONENT_INVENTORY.md. |
| Azure media | Added identity-backed signing, feature-media thumbnails, orphan cleanup, and optional ClamAV screening. Live identity, rights, key, scanner signature and storage verification are external setup tasks. |
| Admin | Portfolio/review moderation, complaint evidence review, existing profile and audit views, a permissions-based media metadata library, and closed-dispute retention via System settings. The unified media library includes permissions, metadata, replacement, retention batches, orphan coverage and audit access. |
| Stability and acceptance | Tracking configuration caching, push-token deduplication and web bundle cleanup implemented. Device GPS, background behavior, automatic arrival, real FCM deep links and the full responsive/accessibility matrix still need acceptance testing. |
| Database | V32 adds Admin media metadata. V1–V31 match the supplied checkpoint byte-for-byte. The isolated MySQL download timed out and there is no local MySQL server in this workspace. |

## Final source scope

- Partner artwork uses the existing shared renderers, current public-safe API responses and local cache invalidation after successful appearance changes.
- Admin staff can edit display labels, descriptions and notes within their feature permissions. Banner and avatar activation uses catalog permissions. Portfolio moderation and consent remain separate from account artwork and Admin metadata.
- The unified library replaces banner artwork, managed avatars and eligible portfolio assets. Portfolio replacement uploads and validates first, then swaps references in a transaction, keeps the existing media on failure, retires the old file, and returns the portfolio to moderation.
- The orphan inventory covers banners, avatars and profile images, booking and work evidence drafts, portfolio and review uploads, and complaint drafts. Generated thumbnails follow the parent asset's existing lifecycle. References and holds protect eligible media from cleanup.
- Catalog and complaint retention batches use separate authorization scopes, preview their selected records, and produce per-record audit entries. The system setting controls closed-complaint expiry only.

TEST_REPORT.md records local verification. DEVICE_TEST_CHECKLIST.md records staging and physical-device acceptance prerequisites.

## V2.3 checkpoint

| Request sections | Status | State to continue from |
| --- | --- | --- |
| 3 — Revenue | Partial | FREE checkout and subscription-order guard active in source. Admin Settings reports gateway unavailable. Finish mode configuration, effective history, audit, grace periods, reminders and hybrid rule architecture. |
| 4–7 — Pricing policies, Partner pricing, discovery | Partial | Checkout resolves the exact active provider/service offer. Finish all four pricing types, policy and location precedence, tax/travel/material policy, offer management, exceptions, bilingual comparison and filters. |
| 8–9 — Checkout and snapshot | Partial | Web and Flutter carry the signed quote. Server recomputes and validates an offered proof. V33 stores fixed-price components. Finish mandatory confirmation rollout across supported clients, versioned policy/rates, quantity and duration, and database acceptance. |
| 10–12 — Quotations, changes and invoices | Partial | Final amount derives from agreed booking total. New manual payment records have a verification marker. Finish inspection quotations, additional-work approvals, adjustments, itemized invoices and payment method UX. |
| 13–22 — UI, media and timeline | Partial | Flutter Home puts active bookings after banners. Completion and checkout pricing controls were updated in both clients. Remaining screen redesign, button system, galleries, filters, artwork and review verification, and timeline/timezone scope are open. |
| 23–28 — Tracking and performance | Pending | Tracking, startup, OTP, Firebase, API performance and Azure media optimization and measurements remain open. |
| 29–31 — Admin, database and security | Partial | Admin Settings reports FREE; V33 additive SQL and quote integrity checks added. Finish pricing and audit features, isolated MySQL rehearsals, expanded ownership/concurrency testing, and dependency review. |
| 32–40 — Build, testing and delivery | Partial | Source checkpoint and verification notes delivered. Full backend suite, Flutter verification, device acceptance, metrics and release signing remain open. |

Continue from V33 with isolated upgrade and fresh-install rehearsals. Then integrate pricing policies and offers into the existing catalog and quote engine before building the quotation and approval flows. Keep the completed booking status contract and legacy financial records intact.

## Continuation through V35

| Task | Integrated | Remaining |
| --- | --- | --- |
| 1 | Fixed-price ranges and recommended rates. Offers and policies have version counters bound to the existing quote token and copied into booking snapshots. | Inspection, hourly and unit pricing, quantities, location precedence, bilingual scope text, taxes, materials and travel. |
| 2 | Partner dashboard management on React and Flutter. Rates and offering status are editable within the Partner's eligible category. Version-scoped price exceptions can be submitted from both clients and decided from Admin Catalog. | Full exception history and notification UX, advanced policy forms. |
| 3 | Category-to-service comparison on React and Flutter; exact offer rates, price/rating/distance ordering, experience/availability/verification filters. Direct profile booking stays available. | Comparison and checkout for non-fixed pricing types and device acceptance. |
| 4–5 | Existing start-code, evidence and final-amount controls retained. | Inspection quotation lifecycle, additional work, itemized revision receipts, approvals, notifications and concurrency verification. |
| 6 | Existing FREE guards retained. | Future plan, grace period, dated commission rules and mode history. |
| 7 | Compact Flutter button theme with padded hit targets, readable chip colors, Partner Call/Chat row, review-star colors, and UTC interpretation for the booking timeline. | Remaining redesign and device QA, fonts, media galleries, artwork audit, live map controls and compact active tracking. |
| 8 | Optional foreground Firebase initialization runs after the first Flutter frame and shares one initialization future. | Measure startup/OTP; finish cache, API, maps and media optimization and establish physical-device baseline. |
| 9–11 | Direct Java/JUnit subset, React suites/build, Dart parser check and migration byte comparison. | Full backend Maven suite, Flutter analysis/tests, isolated MySQL rehearsals, pricing/authorization/concurrency integration tests and device/external service acceptance. |

Next, extend the existing bookable-offer view and PricingService for non-fixed rates and policy precedence. Before relying on V34 or V35, exercise their DDL, data preservation, authorization and concurrent reviews against disposable MySQL 8.4.

## Latest authoritative status — V36 continuation

| Area | Integrated in V36 | Remaining |
| --- | --- | --- |
| Pricing and inspection | Existing versioned fixed-price flow retained. | Inspection, hourly, unit pricing, location policy precedence, tax, travel and scope configuration; inspection quotes and work-start approval. |
| Additional work | Partner can submit itemized labour and material requests from Web or Flutter on an in-progress booking with a snapshot. Customer can decide once. Only approval changes the authorized total. Completion closes pending requests and rolls approved charges into invoice labour/material totals. | Evidence photos, duration and configured taxes, historical-booking policy, API/MySQL concurrency and authorization integration verification. |
| Billing | Booking details link to original and authorized totals, itemized adjustment history, and Partner-recorded payment information. Original snapshots remain immutable. | Unified receipt with inspection fees, quantity/duration changes, tax and travel breakdown from policies, and recorded payment method. |
| Revenue | FREE configuration and guards retained. | Future plan periods, grace and renewal, commission rules, effective-date history and auditing. |
| UI | Hide original filenames in updated upload previews, full-screen swipe photo viewer for Flutter booking galleries, single wordmark on the Flutter splash, Web/Flutter additional-work screens. | Full gallery reuse, remaining dashboard/detail/home/map redesign, font audit and physical-device testing. |
| Performance | Prior deferred Firebase initialization retained. | Startup and OTP measurements, remaining cache, media and API optimization. |
| Verification | Java 21 source compilation, monetary smoke checks, React unit suite, migration byte comparison and ZIP integrity. | Full Maven, new JUnit execution, React UI/build, Dart/Flutter verification, isolated MySQL and device acceptance. |

## Latest authoritative status — V37 continuation

| Area | Integrated | Remaining |
| --- | --- | --- |
| Pricing | Fixed, hourly and unit rates share the booking quote engine. Admin sets basis, minimums and increments. Web and Flutter show comparable rate units and send optional customer duration/quantity. Signed quotes and immutable snapshots carry the billable basis. | Inspection pricing and quotation lifecycle, location precedence, bilingual scope policies, tax/travel/material policy and exception notifications/history. |
| Additional work | V36 approval, amount locking and immutable history retained. | Evidence, duration/quantity-specific revisions, reductions, configured tax, historical eligibility, and approval authorization/concurrency integration tests. |
| Receipts | Booking parties can see recorded booking details, original snapshot charges, the metered basis, resolved work and issued labour/material totals in React and Flutter. Historical snapshot gaps stay null. | Inspection and adjustment details, recorded payment method, standalone printable/downloadable service receipt, and fully integrated historical receipt verification. |
| Revenue | FREE guards retained. | Future plan periods, grace/renewal/commission configuration and history. |
| UI and performance | Previous V36 changes retained. Added updated checkout and receipt labels in English and Hindi. | Remaining gallery, dashboard, booking, home, map and responsiveness work; startup, OTP and API optimization and measurements. |
| Verification | Java 21 source build, direct arithmetic assertions, React unit suite, migration bytes and ZIP integrity. | Full JUnit, React UI/build, Flutter analysis/tests, isolated MySQL, concurrency, device and external acceptance. |

## Latest authoritative status — V39 continuation

- **Inspection:** V38 adds the fourth pricing type to the existing signed checkout, with Partner rates, existing Admin bounds, bilingual inspection scope, and separate/credit-on-approval fee policy. Booking snapshots freeze these terms. React and Flutter support drafting, submitting, reviewing, rejecting and withdrawing quotes with priced labour/material lines, units, discount, duration and validity. Older submitted quotes are superseded; expired quotes cannot be approved. Repair requires approval, the existing start code and required work evidence. Rejection preserves the original amount and permits inspection-only completion with the customer code.
- **Adjustments:** V39 supports customer-approved extra minutes or units at the snapshot rate. New hourly snapshots include the agreed increment. Older hourly rows with missing increments cannot receive hourly adjustments; existing itemized material requests remain available. Metered bookings cannot submit arbitrary labour rates through this screen or API.
- **Receipts and payment:** React and Flutter show inspection fees, credits, approved lines, additional units/minutes and recorded payment method. React offers a downloadable plain-text service receipt. Manual payment remains Partner-recorded. Legacy omissions stay blank.
- **Pending source work:** Location-scoped pricing precedence and effective-date scheduling, general bilingual service scope, material/travel/tax configuration, price exception history/notifications, private quotation and additional-work evidence, reductions/discounts on additional-work requests, and further Admin/UI/receipt/revenue/performance scope from the master prompt. Flutter receipt download is still pending.
- **External verification:** Full Maven/JUnit, React UI/production build, Flutter analysis/runtime, isolated MySQL migration/concurrency checks and physical-device acceptance are still required.

## Latest authoritative status — V40 continuation

| Scope | Integrated | Remaining |
| --- | --- | --- |
| Partner UI | Compact service earnings and booking summary, actual recorded and pending amounts, pending quotation/work counts, responsive grouped actions, connected progress, and one state-based sticky action on Flutter details. | Cross-device visual acceptance, compact map navigation panel refinement, and remaining screen and typography audit. |
| Customer UI | Compact Flutter active-booking card below banners with live feed-derived travel metrics, permitted Call/Chat, shorter details map, and completed/current/pending timeline styles. Web timeline is chronological and interprets zoneless event times as UTC. | All-screen accessibility, narrow-scale rendering and avatar/typography acceptance. |
| Media and map | Reused the web asset gallery for booking evidence, compact thumbnails, photo zoom and navigation, signed-URL refresh for booking images. Flutter loads booking thumbnails on entry and shows video duration. Marker labels and camera-motion serialization preserve the real coordinates. | Device verification, thumbnail generation/caching for every media type, renewal across all galleries, and private quotation/additional-work evidence integration. |
| Startup, OTP and API | Bounded secure-token restoration with coalesced secure-store reads, parallel Home refresh, 60-second in-memory OTP configuration cache, overlapping send deduplication, and removal of automatic MSG91 retry-to-fresh-send. | Fresh/warm/cold benchmarks, device timings, durable public catalog cache, further FCM/tracking/media optimization and production-service validation. |
| Pricing and receipts | Partner/Admin exception history, decision reasons and Partner notifications, Android receipt sharing with clipboard fallback. V39 financial flows retained. | Location/effective-date policies, configured taxes/travel/materials, reductions and full printable receipt formatting. |
| Revenue | Existing FREE controls retained. | Future subscription and commission configuration, dates, renewals and mode history. |
| Release verification | Java source compilation, 13 direct monetary assertions, 43 Node unit tests, preserved V1–V39 bytes and ZIP integrity. | Full Maven/JUnit, Flutter/Android build and tests, React UI/build, isolated MySQL/security/concurrency and physical-device acceptance. |

## Latest authoritative status — V43 continuation

| Scope | Implemented | Pending implementation or external acceptance |
| --- | --- | --- |
| Pricing and charges | Effective-dated AREA, CITY, DISTRICT, STATE and GLOBAL policies with immutable IDs, server-resolved pin coverage, location rate bounds, bilingual scope, disclosed travel, materials inclusion, Admin management, Partner visibility and quote/snapshot binding. | Location-aware discovery filtering before checkout, tax registration/rules and taxable adjustments, and richer charge policy administration. |
| Private evidence | Booking-bound Partner photo drafts and immutable attachment links for inspection quotations and additional work using existing storage, thumbnails and signed previews. Reused Flutter and React pickers with removal before submission, progress and reload. | Azure and cross-account device acceptance, automated retention for attached evidence, and broader gallery/media checks. Attached evidence remains retained. |
| Reductions and receipts | Separate customer-approved negative adjustments through the existing booking lock and decision history. React downloads plain-text or printable branded HTML; Flutter/Android sharing remains. | Tax-bearing reductions require a future tax-aware correction flow. Mobile printable export and receipt layout acceptance are open. |
| Revenue | Admin can audit and save future configurations with cadence, effective-date proposals, validity, grace, renewal, reminders, and commission/premium parameters. FREE remains active. | Paid activation, actual scheduling, reminder dispatch and checkout integration remain deferred without a gateway. |
| UI and performance | Completed V40 screens retained, Flutter public category cache added with validation, size and age bounds. | Durable banner cache, remaining gallery/map/device/typography work, performance measurements and full Firebase/API optimization. |
| Verification | Java source compilation, 20 direct assertions, 43 Node unit tests, archive and preserved migration bytes. | Full Maven/JUnit, React UI/build, Flutter, Android, isolated MySQL, authorization/concurrency integration, dependency audit and external device acceptance. |

## Latest authoritative status — V45

Configured checkout tax now requires both an effective location tax policy and recorded Partner eligibility. Inclusive/exclusive amounts and eligibility identity are frozen; eligible reductions use the original net basis and an itemized frozen tax delta. New taxable work and taxable inspection quotations remain unsupported. Selected-service discovery uses the checkout location rules and bounds, while category rollups and location-specific exceptions remain pending. Cleanup locks and rechecks expired unreferenced evidence, protects holds and active disputes, records successful purges and exposes original-byte metrics. Attached evidence remains protected. Flutter public text banners have a bounded offline fallback; signed URLs and image-only banners are excluded. Immediate cross-client Admin invalidation, durable public artwork/catalog coverage, remaining UI/API/Firebase/media optimization and all external acceptance are pending. FREE remains active. See REQUIREMENT_TRACEABILITY.md for the original master prompt mapping.

## Latest authoritative status — V46 — INCOMPLETE CHECKPOINT

Additional labour, materials, extra hours and extra units use the confirmed booking tax mode and rate when present. Existing Web and Flutter decision views display the proposed tax delta and payable change. V46 preserves entered line amounts and records nullable invoice net line amounts. Category Partner discovery resolves the effective policy for each active service before selecting and sorting by the lowest eligible offered rate. Existing Admin tax and location policy controls supply the applicable versions.

Pending source work includes taxable inspection quotations and inspection credits, charge-specific reductions and post-booking travel, location-specific exceptions and location refresh across all clients, attached evidence retention and disposal accounting, durable catalog and artwork cache coverage and invalidation, remaining UI/media and tracking work, startup/OTP diagnostics and API/FCM optimization. See the 40-section matrix for integration and verification gaps. FREE remains active.

## Latest authoritative status — V47 — INCOMPLETE CHECKPOINT

Inspection fees and repair charges now use the confirmed tax mode and rate when the booking has eligible tax settings. The quotation freezes repair tax after the eligible inspection credit and preserves entered line prices alongside net amounts. Approval updates the booking total and tax under the existing booking lock. React and Flutter display repair tax. Web category comparison resets pagination on location changes, and Flutter manual refresh discards results from earlier requests. Flutter keeps a bounded offline metadata fallback for the last queried category per supported language and emits profile timeline spans for first frame, session restoration and OTP flows.

Remaining source work includes charge-specific reductions and post-booking travel, location-scoped price exception approval and history, automated attached evidence retention and accounting, cross-client cache invalidation and durable artwork/banner coverage, the remaining UI, media and tracking audit, unread counts and API/FCM optimization, and finer-grained startup/OTP markers. Future paid settings remain inactive proposals in FREE mode. Runtime rehearsals and device measurements remain open.

## V48 — INCOMPLETE CHECKPOINT

V48 adds an Admin retention setting for eligible terminal quotation and additional-work evidence. Default is 0 days, which keeps evidence indefinitely. The scheduler rechecks decision state, active disputes and holds before detaching references, and the existing scheduled deletion path processes detached files. Admin usage shows attached and queued counts. Web offline storage allows only public category and service metadata and excludes rates. Web shared galleries support photo swipe and coincident Flutter map markers use separate anchors while retaining their coordinates. Flutter profile instrumentation captures API method timing, OTP configuration retrieval and MSG91 widget initialization. Untaxed reductions with a usable original basis are now subject to a cumulative eligible balance limit.

Remaining source: component-linked reductions and travel charges with approval and receipt reconciliation, location-specific exception request/decision/versioning, complete dispute/cleanup race verification and backoff/accounting, durable banner/artwork and cross-client invalidation, remaining UI and media surface integrations, tracking lifecycle profiling and remaining optimization, first-usable/Home/notification/FCM/tracking timing and lifecycle work, future revenue scheduling/reminders, and the cross-platform source and security audit.

## V49 — INCOMPLETE CHECKPOINT

Phase 1 advanced. React and Flutter can request reductions against the original service or travel components and can request additional travel. The server allocates the immutable original discount to service before travel for reduction eligibility and conservatively counts prior unscoped reductions against the selected component. Additional travel uses the booked policy's original configured travel charge as the cumulative ceiling on new travel and requires customer approval. Submit and approve enforce limits under the booking lock. Invoices include approved net travel and preserve entered line amounts. FREE mode remains active.

Phase 1 remains incomplete. Location-scoped exception request, decision, notification, history, policy version binding and signed quote invalidation remain open. Approval, concurrent reductions, travel tax and invoice reconciliation need isolated integration verification. Phases 2–4 were not started in this continuation to preserve the requested sequence. The V48 open items remain authoritative for those phases.

## V50 — INCOMPLETE CHECKPOINT

Partners can request an exception for a current location-policy version in React and Flutter. Admin can view the scope and make decisions through the existing audited workflow with Partner notifications. Checkout, selected-service discovery and category comparison honor an approved exception for the selected policy, service version, Partner and exact published rate. Global offer publishing continues to require service-wide eligibility. A scoped approval cannot publish a globally unavailable rate. Signed quote subjects include the scoped exception identity when used. The policy's effective interval controls eligibility.

Evidence cleanup now locks the linked booking and rechecks active disputes before deleting eligible drafts. Shared web thumbnails decode asynchronously. Flutter records Home refresh timing without recording payloads. FREE remains active.

Still open: integration tests for scoped approvals and pricing lookup, stronger evidence retry/backoff and accounting verification, durable banner and artwork caching and invalidation, remaining media/UI/tracking and notification work, finer startup/Home timings, and the final revenue and security audit.

## V51 — INCOMPLETE CHECKPOINT

Evidence cleanup now persists retry scheduling, increases the interval from five minutes to a cap of 1,280 minutes, records retry audit events, and increments deletion counters in the same transaction as the media-row deletion. Admin usage exposes queued, deferred, attached, held and deleted counts. V51 counters start at zero. Existing booking, hold, dispute and reference safeguards remain in place.

The web worker durably caches allowlisted public static assets including service artwork, with credential-free requests, size, age and entry limits and a versioned namespace. Flutter serializes unread refreshes, clears old push UI state on account changes and records notification initialization timing. Pricing remains unchanged and FREE mode remains active.

Open source work includes signed banner artwork and promotional cache integration, complete media-gallery and responsive screen coverage, mobile printable receipts, full tracking and notification lifecycle work, remaining timing and API optimizations, and final security, revenue and cross-platform audits.

## V51 client continuation — INCOMPLETE CHECKPOINT

Android Flutter receipts can open native printing and Save as PDF alongside the existing share action. The document uses the same server-backed receipt text and itemized approved charges. Web Home stages a bounded public promotional text projection during network refresh; Flutter's fallback is language-scoped and explicitly allowlisted. The fallback omits artwork URLs and disables campaign actions until live content arrives. Flutter adds FCM registration and tracking initialization timeline spans and a shared gallery photo loading placeholder. React Home ignores late booking-history results after account changes.

Latest Flyway remains V51. No pricing, revenue or evidence schema changes were needed. FREE mode remains active.

Open source requirements include offline banner artwork with trustworthy public authorization, all-surface media/renewal coverage, remaining responsive UI and typography, tracking maps and lifecycle, finer performance instrumentation and final cross-platform security and revenue review.

## V51 Revision 3 — INCOMPLETE CHECKPOINT

Flutter booking and feature photos share the full-screen swipe and zoom viewer. Inspection, additional-work and complaint thumbnail errors can reload their authorized parent data. Feature video shows duration after initialization. React customer and Admin complaints can renew links through their existing authorized endpoints. Web now bundles licensed Inter and Noto Sans Devanagari faces. Flutter pauses camera follow when the user moves the map and drops queued FCM work from deactivated generations. Home emits a first content-ready frame marker. The promotional cache test now checks audience and schema-version isolation.

Remaining source: durable caching for promotional artwork with an explicit trusted public publication contract, full private media renewal and video-thumbnail coverage on all surfaces, responsive and translation audit, remaining tracking/notification lifecycle and startup/OTP instrumentation, future revenue scheduling/reminder configuration gaps, and the complete cumulative security and integration audit. Pricing and FREE revenue behavior remain as in V51 Revision 2.

## V51 Revision 4 — INCOMPLETE CHECKPOINT

React and Flutter customer reviews and public/owned Partner portfolios now wire gallery refresh to existing authorized reads. Flutter uses compact video posters where supplied and disposes/replaces tracking sockets across account, actor or authentication changes. React provider pages ignore obsolete requests when the selected provider changes. See MEDIA_AND_UI_AUDIT.md for the media surface matrix.

Open source includes public promotional artwork publication/caching, full media renewal and video poster coverage, app-wide responsive and bilingual closure, remaining tracking and notification lifecycle and timing, future revenue reminders, and complete security/regression closure. Existing revenue proposals already carry cadence, validity, grace, renewal, reminder lead days, commission, premium reductions and proposed effective date. Paid configuration remains inactive, and FREE remains active.

## V51 Revision 5 — INCOMPLETE CHECKPOINT

Admin can explicitly opt a promotional banner into public offline artwork. BannerMedia and CatalogController restrict downloadable bytes to active opt-in campaigns, the requested platform, the current banner-owned blob and 256 KiB per image. The upload version keys the response; React and Flutter limit persistence to two images per language/platform cache, with five-minute expiry and inactive offline actions. Existing private signed links continue for live rendering. Admin moderation now exposes refresh through the permission-checked list. No migration was added and FREE remains active.

Open source work includes remaining media poster and retry coverage, individual responsive and bilingual screens and avatar consumers, tracking/notification lifecycle regression coverage and remaining UX issues, remaining performance instrumentation, future inactive revenue scheduling/reminder workflows, and comprehensive security and cross-platform audit closure. Artwork source is integrated; Azure and device cache acceptance remain unverified.

## V51 Revision 6 — INCOMPLETE CHECKPOINT

Flutter selects the bundled Inter or Noto Sans Devanagari family by locale and gives Hindi body copy more line height. Flutter dashboard and React live tracking preserve authorized Partner artwork. Work-photo uploads on React can be cancelled and are aborted on stage/booking changes. Flutter booking photo tiles have loading and retry controls. React gallery videos display duration when metadata arrives. The attached audit records remaining per-screen defects and runtime checks.

Assigned source work still open includes missing booking video posters, coverage of labels and media errors across all screens, individual responsive and bilingual closure, and canonical artwork coverage on remaining identity surfaces. Tracking behavior, notification lifecycle, performance, revenue and cumulative security work were deferred as directed. No database migration was added and FREE mode remains active.

## V52 Revision 7 — INCOMPLETE CHECKPOINT

V52 introduces nullable booking video poster paths and accounted byte sizes for existing private booking media. New supported booking videos get a best-effort compact JPEG using the existing FFmpeg pipeline. Authorized booking photo views return an optional signed poster URL. Expired unattached uploads clean up poster objects with their video. Historical and failed-poster videos retain playback. React and Flutter use the same contract. Web work-photo cancellation distinguishes stopped client transfer from server commit. Web booking history fixes the error/empty state and narrow card layout.

Remaining assigned source work includes screen-by-screen responsive and bilingual closure, remaining media retries, labels and cancellation coverage, and canonical artwork across remaining identity views including notifications. Tracking behavior, notification lifecycle, performance, revenue and cumulative security remain deferred per scope.

## V52 Revision 8 — INCOMPLETE CHECKPOINT

Booking notifications in the Customer session now resolve a Partner avatar only through an owned booking and the existing published profile artwork service. The React and Flutter notification lists display that artwork with the existing icon as fallback. React notification errors are translated, retriable and clear on recovery. Narrow notification rows wrap long content. Flutter full-screen booking and feature photo failures can return to the parent and renew signed links using the existing authorized reads.

Still open are the all-screen responsive and bilingual closure audit, video-dialog renewal and remaining media labels, and canonical artwork coverage outside the updated Customer booking notifications. No new migration.

## V52 Revision 9 — INCOMPLETE CHECKPOINT
Customer-facing Flutter booking and feature videos now expose localized failure and authorized refresh after initialization or playback errors, where a parent reload is available. Web Customer login/reset/OTP, navigation, sorting and profile labels received bilingual and responsive fixes. The existing tracking read supplies the canonical Partner avatar index for Flutter fallback. No tracking behavior, pricing or migration change. FREE mode remains active.

Remaining source gaps include full per-screen responsive and bilingual closure, remaining media labels and upload-error coverage, and partial-response artwork handling beyond the updated tracking view. Other workstreams remain deferred.

## V52 Revision 10 — INCOMPLETE CHECKPOINT
Customer account changes remount the shell and clear favourites/artwork held within it. Browse filters expose selected state and a failed load shows localized retry. Checkout attachment failures are actionable without claiming booking success. Flutter review comments have bilingual labels, and additional-work forms dismiss the keyboard on drag. Component tests and a Flutter localization test were added.

Customer source closure is incomplete. Remaining defects and runtime prerequisites are documented per screen in CUSTOMER_UI_CLOSURE.md. No migration or pricing change. FREE remains active.

## V52 Revision 11 — INCOMPLETE CHECKPOINT
Web tracking reads coalesce and drop late account/booking responses. Session changes close the shared tracking socket; stale releases cannot close the replacement. Web notification reads are scoped, general polling is serialized, and Flutter notification feeds invalidate across role/account changes. Web OTP configuration, acknowledgement and verification have dedicated timing markers. Admin can preview an inactive proposal's UTC expiry, grace, reminder and renewal dates without creating work or charges. FREE remains active.

Still open: real-device tracking/FCM and reconnect verification, remaining Flutter token/navigation races, startup and API/query profiling, full staged authorization/security and financial concurrency audit, future inactive lifecycle requirements beyond preview, and screenshot-dependent UI source gaps in LOCAL_UI_CLOSURE_CHECKLIST.md.

## V52 Revision 12 — INCOMPLETE CHECKPOINT

Added Flutter session generation checks across API deduplication, retry and refresh, guarded push routing and account cleanup, added authorized notification detail and role-bound device removal, and ignored retired tracking socket callbacks. Added foreground tracking refresh and lazy map mounting. Added inactive revenue phase simulation to Admin. Input SHA-256 verified as `d73ec63d645ced47949add2dc9b035493b8dd88dbff1b5e673895ddf5d3d1be3`. Flyway V1–V52 are unchanged.

Remaining source work includes server-side push installation fencing for already accepted stale writes, device and tracking behavioral lifecycle test expansion, background/rest polling and map rebuild audit, remaining startup/API query audit, inactive duplicate scheduling and effective-date validation, financial and dispute concurrency integration test source, and the incomplete audit items in SECURITY_AUDIT_REPORT.md. The local Customer, Partner and Admin UI backlog is preserved. No paid behavior was added.

## V53 Revision 13 — Functional Source Open

Verified the Revision 12 input SHA-256 `06022af81deb8ac9550e6a53aa4ee100c4fddd125fb2cc53eae1e1f4d1e8db18`. V53 adds installation fencing, booking submission keys and an inactive proposal lock. Flutter persists installation operation revisions, and managed devices are protected from stale register/remove and legacy updates. Push dispatch rechecks the association and uses generic OS notification text for managed devices. Checkout deduplicates signed proofs and accepts optional idempotency keys for legacy fixed-price requests. Inactive proposal saves reject past dates and duplicate or overlapping entries. OTP consumption and STOMP subscription guards were tightened. Quotation and additional-work gallery reads now batch evidence per authorized parent set.

Open source work: full MySQL financial and evidence race fixtures, application-level quote expiry and receipt integration coverage, legacy clients without a checkout proof or key, notification tap and tracking lifecycle test expansion, established STOMP subscription expiry/revocation, concurrent OTP issuance serialization, remaining startup/query review including Home provider fan-out and tracking polling, and the existing local UI backlog. No active paid behavior changed.

## Local verification — 2026-12-13 — SOURCE INCOMPLETE

The automated baseline is green on real infrastructure (backend 132/132 including MySQL, React 57 + 69, Flutter 45/45, analyzer clean of errors and warnings). A Flutter compile error and a Partner-card layout assertion were fixed. Whole-stack financial race fixtures and migration upgrade tests were added. The open source items listed in earlier sections were not re-audited in this session and remain open. See `FINAL_RELEASE_READINESS_REPORT.md`.

## V54 final local source closure (2026-12-13)

Done:
* Worktree→main sync (verified).
* Flutter production-API guard and release signing guard.
* Localhost-bound dev servers.
* Dependency upgrades: npm 0 advisories; Maven 182→3, all unreachable.
* Three defects fixed: Partner rate save 500 on MySQL 8.0; stale Hindi after an English rename; XML converter introduced by a transitive dependency.
* Local E2E for all four pricing types with DB and invoice reconciliation (59/59).
* Admin Hindi catalogue API checks (12/12).
* Consolidated regression green: backend 137, web 60 + 76, Flutter 221.

Still open:
* Device acceptance (no device attached).
* Azure, Firebase and MSG91 acceptance (credentials needed).
* Performance instrumentation and profile-mode timings.
* Release build (needs approval).

Classification: **NOT RELEASE READY**. See FINAL_RELEASE_READINESS_REPORT.md.
