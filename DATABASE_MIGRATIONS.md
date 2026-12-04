# Database migrations

| Migration | Purpose |
| --- | --- |
| V19__booking_photo_drafts.sql | Adds private photo draft and booking associations, upload state, ownership, blob metadata, and expiry indexes. |
| V20__partner_avatar_selection.sql | Stores nullable built-in avatar indexes in the provider profile. Index 0 means an explicit default selection. |
| R__reporting_views.sql | Updates the repeatable provider view to return the selected avatar index in discovery responses. |

The previous versioned migrations V1–V18 remain as delivered. Run Flyway against an isolated copy of the database first, verify existing bookings, and use the existing database backup process before applying to production. The previous application version can generally coexist with the additive columns and table. A database rollback must account for any uploaded blob paths and new data.

| Migration | Purpose |
| --- | --- |
| V21__banner_presentation.sql | Stores presentation metadata and private artwork paths, with delayed deletion of retired images. |
| V22__booking_work_evidence.sql | Adds photo purpose, category requirements and service overrides. Existing photos default to booking attachments. Existing categories and services do not require evidence by default. |

| Migration | Purpose |
| --- | --- |
| V23__profile_media.sql | Private profile artwork, scoped avatar catalog and per-account/actor appearance selection. |
| V24__booking_attachment_limits.sql | Configurable booking attachment limits. Defaults are 5 images, 2 videos, 5/25 MB and 30 seconds. |
| V25__partner_business_hours.sql | Optional business-hours text for partner profiles. |
| V26__booking_complaints.sql | Complaint ticket, assignment and status tables with private timeline support. |

| Migration | Purpose |
| --- | --- |
| V27 | Partner portfolio and purpose-scoped draft media with foreign keys to portfolios, reviews and complaints. |
| V28 | Per-weekday partner hours and closed complaint evidence retention setting. |
| V29 | Mobile change challenges, phone-bound token generations and legacy-token fences. |
| V30 | Opt-in partner photo visibility and feature-media thumbnail metadata. |

V31 adds feature-media byte counts and a complaint evidence retention hold. Existing feature media may have no stored size. V1–V30 match the consolidated checkpoint byte-for-byte. V31 still requires an isolated MySQL migration run.

V32 creates `admin_media_metadata` for staff-managed labels, descriptions and notes. It preserves existing media ownership and relationship constraints. The V1–V31 byte comparison uses the supplied media and artwork checkpoint.
