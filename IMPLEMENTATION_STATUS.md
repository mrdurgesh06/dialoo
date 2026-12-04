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
