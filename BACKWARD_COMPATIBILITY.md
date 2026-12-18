# Compatibility

Request and response fields remain additive. Existing clients can omit the quote token during transition. These clients do not have stale-quote confirmation. Specific service bookings require a current listed offer. General booking remains available. Existing completed bookings and invoices keep their historical amounts. Legacy completion requests that send a different final amount are rejected. Reopening an old booking for a new appointment uses today's offer and price.

V32 and earlier booking records have no V33 snapshot. Booking details identify these as `LEGACY`. Historical payment verification stays unknown unless a new manual payment is recorded. Restore the authorized environment configuration separately.

## V43

Existing bookings retain historical amounts and snapshots. Untyped or unused legacy location settings are not backfilled. A new booking for a service with active location-scoped policies requires a service pin. A matching policy requires a signed quote, even for fixed-price offers. New evidence requests carry draft IDs scoped to that booking; old clients can still submit quotations and adjustments without evidence.

## V54 (2026-12-13)

* V54 adds nullable Hindi columns only. Older clients ignore the new `*_hi` fields, and English remains the source of truth and the fallback.
* `R__reporting_views.sql` now depends on V54 (`category_hi` in `v_provider_search`). A database cannot be held below V54 with this build.
* Admin: an update that omits a Hindi field still keeps it, unless the English text it translates changed in the same update; then it is cleared (English fallback). Sending a Hindi value always stores it.
* The API is JSON-only (as before). The Spring Boot 3.5 upgrade does not change response shapes. The XML converter that a transitive dependency would have added is excluded.
* Partner rate updates now work on MySQL 8.0 (the previous statement failed). `pricing_version` still increments only on a real price or availability change.
