# Security notes

Existing catalog permissions and banner audit logging apply to schedule edits. Partner booking status and payment receipt updates use existing server authorization. Reconciliation reads the current booking and does not replay the write. Existing optimistic concurrency and payment state checks continue to guard duplicate writes.

The deliverable excludes environment overrides, local machine settings, Firebase project configuration, crash logs, and generated outputs. Restore the client Firebase configuration and the restricted Maps keys from the project's own configuration before device testing. Keep Firebase Admin credentials and server keys in server-side environment configuration.

Photo reads use five-minute HTTPS-only read SAS links. The response has `Cache-Control: no-store` and the web client bypasses its offline cache for these links. API-controlled opaque IDs and generated blob names are used. Draft owner and booking membership are checked in the API, with access to staff reads restricted by `BOOKING_VIEW`. Photo re-encoding and upload quotas reduce ingestion risk. Live Azure/MySQL validation and device checks are pending.

Banner mutations retain catalog permissions and audits. External banner actions allow HTTPS URLs without embedded credentials or arbitrary ports. Dialoo opens these links client-side and does not fetch the destination on the server. Before/after evidence can only be created by the assigned partner in the matching booking state. It shares the existing booking member and staff read checks. Attached evidence is retained.

Profile artwork and complaint responses use authenticated, no-store endpoints. Avatar selection is scoped to active artwork for the current account actor. Complaint authorization uses the specific booking and session actor. Participant queries omit internal note rows at the database query. Admin note and status operations produce audit entries without copying message contents into the audit log. The complaint workflow has no payment or refund operations.

Video/WebP processing uses local temporary files, fixed demuxers, a file-only protocol allowlist, bounded dimensions, timeouts and process concurrency. Validate resource limits and enable deployment-specific malware scanning or quarantine before a production rollout. This source pass does not include antivirus integration.

Portfolio, review and complaint media must originate from separately scoped upload drafts. Booking-media references are excluded from public publishing. Hidden reviews and unapproved work are omitted from public queries. Signed read links expire and can remain usable until expiry after a moderation or visibility change. Customer review attribution uses a verified-customer label.

Mobile change requires control of both numbers. Session generations fence stale tokens after a change and exact normalized new numbers use the existing database uniqueness constraint. Existing open WebSocket connections follow their normal expiry and reconnect lifecycle.

Set closed complaint evidence retention to 0 to retain indefinitely. Nonzero retention is applied only after an eligible closed case passes its configured age, and reopening before that point protects the evidence.

Unified Admin results apply the permissions for each feature on the server. Profile-photo listing excludes image URLs. Complaint evidence holds require both booking permissions, validate the entire batch before updates, and generate per-asset audit entries. Ordinary timed expiry still requires the complaint to be closed.

Orphan retirement rechecks expiry, feature, hold and all parent references in the database update. Web offline caching skips profile endpoints and respects server no-store responses.

V32 Admin metadata is separate from gallery data. Feature permissions gate edits, visibility and previews. The media inventory includes profile metadata without private photo URLs. Catalog and complaint hold batches lock eligible records and audit changes. Ordinary edits cannot retire media on hold. Portfolio replacement preserves the original reference if upload or transaction fails, and places the portfolio back into moderation.

## V2.3 checkpoint

The checkout proof is a typed short-lived JWT challenge. The access-token filter rejects typed challenge tokens as credentials. Test coverage checks customer/provider/service binding, expiry, pricing changes and rejection of a different final amount. Admin revenue visibility uses the existing Settings permission. Client omission of the proof is allowed for legacy compatibility, and mandatory confirmation, write idempotency, full concurrency testing and dependency audit remain open.

## V35 price exception controls

The Partner's provider ID comes from their authenticated session and is checked against the service category in the database. Admin Catalog permission protects pricing bounds and review operations. Approved exceptions authorize only an exact rate against the same policy version. The unique request key and pending-state update restrict duplicate submissions and decisions. These SQL controls still require concurrent integration verification on isolated MySQL.

## V37

Metered bookings require a valid signed proof binding the billable basis to the rate and policy. The receipt query runs only after the existing booking-party authorization check. Transaction and ownership controls require isolated MySQL and API acceptance tests.

## V38–V39

Only the booking participants can read inspection quotations; writes verify the matching actor side. Customer views exclude never-submitted drafts. Active bookings lock the booking row before price-changing transitions. Start-work-code and media checks remain mandatory for repairs. Inspection-only closure after rejection requires the code, and payment recording captures the stated method without gateway verification. Database concurrency and private-media extensions remain pending.

## V40

Active-booking contact access is constrained by the same customer ownership and active booking stages as contact details in the booking view. Receipt sharing is explicit and only uses the already-authorized receipt response. Partner pricing history uses Partner ownership; administrative review history and decision reasons require Catalog Manage. Decision notification follows the successful pending-to-reviewed update. The existing code still requires start-code validation for inspection-only closure and uses acknowledged charges when completing work. Endpoint authorization, simultaneous transitions and private media rules still need functional integration tests; no JUnit or database-level security results are implied by compilation.

## V41–V43

Pricing geography derives from the service pin and server coverage records. Active policy identity and city are quote-bound, and the immutable policy row is associated with the booked snapshot. Adjustment photo drafts are Partner- and booking-bound at upload and attachment. Written parent links are immutable through the client and signed previews use the existing booking-party checks. Repeated decisions are guarded by the existing row lock and terminal decision status. Inspection approval and code checks are retained. Integration tests against a disposable database and real Azure access controls remain required.

## V45

Tax requires a versioned Admin eligibility record and configured policy. Reduction limits use the original immutable tax basis and existing booking lock. Evidence cleanup rechecks draft expiry, references and holds under a row lock, skips active disputes and logs successful removals. Integration authorization, dependency and concurrency audits are outstanding.

V48 restricts the web persistent response cache to explicitly allowed public category and service metadata and removes previously persisted authenticated entries. Approved adjustments are excluded from attached retention cleanup. Verify dispute creation, hold updates and cleanup convergence during the disposable storage rehearsal.

V51 narrows web worker caching to published same-origin static assets. Requests with URL query parameters or Authorization headers are excluded, and eligible requests omit credentials. Failed evidence cleanup records a generic audit event without storage paths or exception payloads. Production storage was not accessed.

V51 client continuation keeps signed banner artwork URLs out of persistent promotional caches and disables actions on cached banner text. Native receipt printing encodes receipt text before loading it into an offline Android WebView with file and content access disabled.

V51 Revision 3 scopes queued Flutter FCM operations to an activation generation. Complaint media refresh uses the existing authorized complaint read. Private signed URLs remain excluded from public persistence. Account-switch, signed-link and financial concurrency acceptance tests are still required.

V51 Revision 4 limits renewed review and portfolio URLs to fresh responses from their existing public or authenticated endpoints. Flutter tracking sockets are recreated across account and role changes. Private URLs remain excluded from public persistence.

Revision 5 public offline artwork is explicitly opted in by Admin. The public endpoint reads current active banner-owned paths under the requested platform. Cacheable projections contain bounded raster image data with no signed URLs or campaign actions. Offline copies may remain visible for up to the documented five-minute freshness window. Existing private media and live signed artwork access paths remain separate.

## Revision 11
Web access-token refresh and tracking socket reuse are guarded by session version. Old session callbacks cannot apply tracking responses, retry a request with the next session's token, or navigate from an already-stale notification read. Flutter notification reads key on account and actor. Integration proof, dependency review, financial concurrency and media/retention checks remain open.

## V52 Revision 12

See SECURITY_AUDIT_REPORT.md for corrected session, push and tracking isolation defects and unfinished coverage. A device request already accepted before client cancellation can still be committed by the server. Cross-account and role registration ordering needs explicit staging coverage and server-side fencing.

## V53 Revision 13

Install the API migration before updating Flutter. Managed push installations use a random capability stored in device secure storage. Revision ordering and account/actor scope are enforced in the transaction. The old registration endpoint remains available for legacy devices and cannot mutate managed rows. See SECURITY_AUDIT_REPORT.md for the remaining legacy, dispatch, OTP issuance, session and finance checks.
