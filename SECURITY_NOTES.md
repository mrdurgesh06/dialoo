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
