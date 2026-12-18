# API changes in this checkpoint

- `POST /api/v1/admin/banners` accepts optional `startsAt` and `endsAt` ISO local date-times interpreted as UTC, for example `2026-12-04T04:30:00`.
- `PUT /api/v1/admin/banners/{id}` accepts the same fields and `updateSchedule: true`. A null bound clears it. Legacy clients can omit the schedule flag to preserve existing values.
- `GET /api/v1/admin/banners` includes nullable UTC `starts_at` and `ends_at` strings. Admin endpoints continue to require `CATALOG_MANAGE`.
- `GET /api/v1/banners` returns active banners whose start is inclusive and end is exclusive. Results sort by display order, then ID.
- Existing partner completion requests accept an optional non-negative final amount with at most two meaningful decimal places and a maximum of ₹99,999,999.99.

See [tracking documentation](docs/TRACKING.md) for tracking endpoints and [mobile API mapping](apps/Dialoo_App/docs/API_MAPPING.md) for existing client integrations.

## Booking photos and rebooking

| Request | Behavior |
| --- | --- |
| GET /api/v1/me/booking-photo-drafts/config | Reports whether upload is configured and the limit. |
| POST /api/v1/me/booking-photo-drafts | Accepts multipart field `file`, returns a draft ID. Customer session required. |
| DELETE /api/v1/me/booking-photo-drafts/{id} | Discards the caller's unattached draft. Safe to repeat. |
| POST /api/v1/bookings | Optionally accepts `photoDraftIds`. All drafts must be ready, unclaimed and owned by the caller. Booking creation and association commit together. |
| GET /api/v1/bookings/{id}/photos | Returns short-lived URLs to the customer or currently assigned eligible partner. |
| GET /api/v1/admin/bookings/{id}/photos | Returns signed URLs to staff with `BOOKING_VIEW`. |
| PATCH /api/v1/provider/me | Accepts optional `avatarIndex` in the range 0–7. Only the authenticated provider profile is updated. |
| GET /api/v1/bookings | Includes `service_id` so completed booking cards can prefill checkout. |

Book Again starts a new regular checkout with the current partner and service. Current pricing and existing serviceability rules apply. The original payment, codes and private photos remain associated with the old booking. The existing offline-partner booking policy still applies.

## Banner presentation and work evidence

- Admin banner mutations accept an optional `presentation` object with Hindi copy, `platform`, display `mode`, hex colors, `action` and `target`. Updates that omit it preserve existing presentation.
- `GET /api/v1/banners?platform=APP` and `?platform=WEB` return applicable active banners. Existing requests without a platform still receive globally targeted banners. Artwork URLs are temporary.
- `PUT /api/v1/admin/banners/{id}/images/{variant}` accepts multipart `file` for `mobile` or `desktop`. Use DELETE on the same path to remove artwork. Both require `CATALOG_MANAGE`.
- `POST /api/v1/provider/bookings/{id}/work-photos/{purpose}` accepts a JPG/PNG from the assigned partner. Use `BEFORE` for accepted/on-the-way bookings and `AFTER` for work in progress. Each stage allows up to five images.
- `GET /api/v1/provider/work-photos/config` reports upload availability. Gallery responses include `purpose` and `uploadedAt`.
- Admin category updates use `beforePhotoRequired` and `afterPhotoRequired`. Service overrides use `beforePhotoPolicy` and `afterPhotoPolicy` with values `INHERIT`, `OPTIONAL`, or `REQUIRED`.

## Profile appearance, booking clips and complaints

- `GET /api/v1/profile/appearance` returns the authenticated account's signed image. `GET /api/v1/profile/avatars` returns active artwork valid for the current session actor. PUT `/profile/appearance/avatar` takes `avatarId` or null to restore the fallback. PUT or DELETE `/profile/appearance/photo` uploads or removes the personal photo.
- Admin avatar endpoints are under `/api/v1/admin/avatars`. Creation is multipart with `avatar` JSON and `file`. Metadata updates are JSON at `/{id}`; image replacement is multipart at `/{id}/image`. Catalog-management permission is required.
- `PATCH /api/v1/provider/me` accepts `businessName`, `yearsExperience`, `serviceRadiusKm`, and `businessHours` in addition to its prior fields.
- The existing booking photo drafts routes accept MP4 and WebP when FFmpeg and ffprobe are installed. Keep sending the draft IDs in `photoDraftIds`. Config includes `maxPhotos`, `maxVideos`, `photoMb`, `videoMb`, `videoSeconds`, and `webp`. Admin can update `BOOKING_*` upload settings through Settings. The server clamps values to supported ranges.
- GET/POST `/api/v1/bookings/{bookingId}/complaints` list and create tickets. GET `/api/v1/complaints/{id}` and POST `/api/v1/complaints/{id}/messages` read and add participant messages.
- Staff GET `/api/v1/admin/complaints` supports `status`, `q` and `page`. Staff detail is GET `/admin/complaints/{id}`. Staff management is PUT `/admin/complaints/{id}` and POST `/admin/complaints/{id}/messages`. Management requires `BOOKING_MANAGE`. Complaint messages use `note`; only staff may set `internal`.

## Portfolio, reviews and complaint evidence

- Authenticated media draft routes are `GET/POST /api/v1/media-drafts/{purpose}` and `DELETE /api/v1/media-drafts/{purpose}/{id}`. Supported purposes are PORTFOLIO, REVIEW and COMPLAINT. POST uses multipart field `file`. Drafts expire after 24 hours and can only be attached by their uploader to a record of the same purpose.
- `/api/v1/provider/portfolio` supports listing and creation, and `/{id}` supports editing and deletion. The public listing is `/api/v1/providers/{id}/portfolio`. Staff moderate at `/api/v1/admin/portfolio/{id}`. Public visibility requires both partner opt-in and approval.
- `POST /api/v1/reviews` optionally accepts `drafts`. `GET /api/v1/bookings/{id}/my-review` returns the caller's review and edit eligibility. `PUT /api/v1/reviews/{id}` edits within 30 days. Partner reply routes remain available. Staff moderation is under `/api/v1/admin/reviews`.
- `POST /api/v1/complaints/{id}/evidence` attaches the participant's drafts. Detail endpoints return authorized evidence with expiry-limited URLs and exclude staff notes for participants.
- `GET/PUT /api/v1/provider/schedule` reads and replaces the seven weekday schedules. `GET /api/v1/providers/{id}/schedule` reads approved-partner hours. Null open/close means closed.
- `POST /api/v1/profile/mobile-change/request` requests distinct OTPs for old and new mobile numbers. `POST /api/v1/profile/mobile-change/verify` accepts both codes and the challenge ID. Successful users must sign in again.
- `PUT /api/v1/profile/appearance/visibility` enables or disables sharing the partner's personal photo. A replacement defaults to private.

`GET /api/v1/admin/media-library` accepts `type`, `page`, `search` (asset ID substring or record ID), `mime`, `owner`, `from`, `through` and `hold`. `ALL` includes only features granted to the caller. The response uses private, short-lived signed previews where permitted and a no-store cache policy.

`PUT /api/v1/admin/media-library/complaint-retention` accepts `{"ids":["<evidence-uuid>"],"hold":true}`. It requires both booking view and management permissions, locks selected attached evidence, and writes individual audit entries in the same transaction. Passing false returns evidence to its normal closed-dispute retention policy.

`DELETE /api/v1/admin/media-library/orphans/{id}` requires catalog management. It only marks expired, unreferenced portfolio or review uploads for normal scheduled cleanup and records an audit entry. It rejects active drafts, complaint evidence and attached records.

## Unified Admin media actions

- PUT `/api/v1/admin/media-library/{kind}/{id}/metadata` updates `displayLabel`, `description`, and `staffNote` using feature permissions. Notes are staff-only. Profiles and orphan records do not accept this update.
- PUT `/api/v1/admin/media-library/{kind}/{record}/visibility` accepts `{"active":true}` for BANNER and AVATAR. The record ID is the banner or avatar ID.
- PUT `/api/v1/admin/media-library/portfolio/{id}/file` accepts multipart `file`. Catalogue access is required. The response contains the new asset ID. Banner and avatar replacement reuse their existing file endpoints.
- PUT `/api/v1/admin/media-library/catalog-retention` accepts `{"ids":["<asset-id>"],"hold":true}` for attached portfolio and review assets. Complaint retention uses its existing route. Both return `updated` and reject out-of-scope batches before modification.
- DELETE `/api/v1/admin/media-library/orphans/{kind}/{id}` queues eligible BOOKING_ORPHAN and COMPLAINT_ORPHAN drafts under booking read and management permissions. Expired profile images and retired banners use their existing background queues.

## V2.3 checkout checkpoint

- `POST /checkout/preview` returns `quoteToken`, `quoteValidSeconds` and `revenueMode` alongside the existing amounts. The proof is scoped to the signed-in customer and selection.
- `POST /bookings` accepts `quoteToken`. An expired or mismatched token returns HTTP 409 and writes no booking. Existing clients may omit it during transition.
- Booking detail includes `pricing_source` with `SNAPSHOT` or `LEGACY`, and nullable `payment_verification`. A newly recorded direct payment is `PARTNER_RECORDED`.
- Completion validates an optional legacy `finalAmount` against the agreed total and invoices that total.
- The existing authorized Admin Settings response exposes the read-only `revenue` object. The Partner subscription endpoint returns `DISABLED` for paid plans.

## V34–V35 service pricing

- `GET /provider/service-pricing` lists services in the signed-in Partner's category, rates, bounds and whether each offer is bookable.
- `PUT /provider/service-pricing/{id}` accepts `price` and `enabled`. The server derives the Partner from the session.
- `POST /provider/service-pricing/{id}/exceptions` accepts `price` and `reason` and returns the request ID and state.
- `PUT /admin/services/{id}/pricing` sets nullable `minimum`, `recommended` and `maximum`. The Admin Catalog permission is required.
- `GET /admin/service-price-exceptions` lists current pending requests. `PUT /admin/service-price-exceptions/{id}` records a decision with `approved`.
- `GET /providers?serviceId=23&sort=price&minExperience=5` filters for an exact bookable offer and returns `selected_service_price`. Existing distance, availability and verification parameters still apply.

## V36 additional work

- `GET /bookings/{id}/additional-work` returns booking-party-only original, authorized and final totals when present, payment status/verification, revisions and line items.
- `POST /bookings/{id}/additional-work` accepts a UUID `requestKey`, description, reason, and up to 20 positive-quantity, positive-price labour/material lines. Rate arithmetic uses decimal values rounded per line. The Partner can retry with the same request key.
- `PUT /bookings/{id}/additional-work/{workId}/decision` accepts `approved` from the Customer. Matching retries return the recorded decision. Completion closes unresolved requests without changing the total.

## V37 metered pricing and receipts

Checkout preview and booking creation accept optional `requestedMinutes` or `requestedQuantity` for the matching pricing type. Preview returns `pricingBasis` with type, rate, and billable minutes or unit/quantity. Non-fixed confirmation requires the matching signed proof. `GET /bookings/{id}/additional-work` now also returns booking-party-only `receipt` fields including the stored snapshot basis and recorded invoice labour/material figures. Missing historic snapshot values are returned as null.

## V38–V39 inspection, receipt and adjustments

- `GET /bookings/{id}/inspection-quotations` exposes quotation history to the booking parties. Customer views only include quotations that were submitted.
- `POST /bookings/{id}/inspection-quotations` saves a Partner draft after arrival. A draft contains description, validityHours, optional durationMinutes/discount and items shaped as `{unit,item:{kind, description, quantity, unitPrice}}`.
- `PUT /bookings/{id}/inspection-quotations/{quotationId}/action` takes `SUBMIT`, `APPROVE`, `REJECT` or `WITHDRAW`. Approve/reject require the Customer. A rejected inspection is completed through the existing status endpoint using the start code.
- `POST /bookings/{id}/additional-work` accepts optional extraMinutes or extraQuantity. The server computes the metered labour line from the booked basis. Free-form material lines remain supported.
- `POST /bookings/{id}/payment-received` optionally accepts method CASH, UPI, BANK_TRANSFER or OTHER. Requests without a body continue to record payment with an unspecified method.

## V54 Hindi catalogue names

Additive, optional fields (null when no Hindi text has been entered). Clients show them only when the user has chosen Hindi and fall back to the English field when null.

* `GET /categories`: `name_hi`, `description_hi`. `GET /categories/{slug}/services`: `name_hi`, `description_hi`.
* `GET /providers`, `GET /providers/{id}`, nearby and portfolio rows: `category_hi`; provider services: `name_hi`.
* `GET /search/suggest`: `name_hi` on categories and services; search matches English or Hindi text. `GET /providers?q=` also matches Hindi category and service names.
* Customer and Partner booking lists/details: `category_hi`, `service_name_hi` (null when the booked snapshot name differs from the current English name).
* `GET /subscription-plans`: `name_hi`, `features_hi`. `GET /provider/subscription`: `plan_hi`, `features_hi`. `GET /provider/service-pricing`: `name_hi`.
* Admin: `POST/PUT /admin/categories` accept `nameHi` (≤100), `descriptionHi` (≤255); `POST/PUT /admin/services` accept `nameHi` (≤140); `PUT /admin/plans/{id}` accepts `nameHi` (≤60), `featuresHi` (≤1000). On update an omitted field keeps the stored value and an empty string clears it.
