# Customer location & address management (V17)

One system now owns everything about where a customer is, where they want service, and where a partner must arrive.

## 1. Three separate concepts
| Concept | Owner | Persisted | Notes |
|---|---|---|---|
| **Current device location** (GPS) | `locationStore.current` | Never | One shared, de-duplicated request (30 s freshness). Never moves the service location by itself. No background tracking. |
| **Selected service location** | `locationStore.selected` | Server (`customer_selected_location`, exact pin, only when the customer confirmed it) + device cache at ~110 m precision, scoped per account | Drives header, nearby partners, serviceability. |
| **Confirmed booking address** | Checkout `BookingAddress` -> `bookings` snapshot | In the booking row | Partner navigation / ETA / tracking read `bookings.latitude/longitude`. Editing or deleting a saved address, or the phone moving, cannot change it. |

Open-app priority: confirmed selection -> default saved address (derived, not stored as confirmed) -> GPS (only if permission is already granted; shown for confirmation) -> manual. A confirmed choice is never silently replaced; a one-time, dismissible "you are in a different place" suggestion appears when GPS is > 2 km away.

## 2. Frontend map (`apps/web/src/shared/location/`)
- `locationStore.js` framework-agnostic store (all rules above; unit tested). `locationContext.js`, `LocationProvider.jsx` (React binding, hooks `useLocation / useServiceLocation / useCurrentLocation`).
- UI: `LocationSelector` (header + notices), `LocationSheet` (unified "Select service location"), `MapPicker`, `PlaceSearch`, `AddressDetails`, `AddressCard`, `AddressFlow` (map -> details, one flow for browse / save / booking), `MyAddresses` (Profile), `features/customer/BookingAddress.jsx` (checkout).
- Pure helpers: `geoMath.js`, `placesSession.js`, `bookingAddress.js`, `texts.js`; `shared/addressFields.js` (model + validation).

### Removed legacy code
`shared/LocationPicker.jsx`, `shared/AddressForm.jsx`, `styles/locpicker.css`; in `CustomerApp.jsx` the `loc` + `city` states, `dialoo-loc` / `dialoo-city` / `dialoo-city-manual` / `dialoo-recent-locs` storage (purged on first start), `detect()`, `pickLocation`, the "Choose your city" sheet and picker sheet; `.city-pill`, `.locate-btn`, `.loc-line`, `.city-search`, `.city-list` CSS; Checkout's own GPS/map/address state; Profile's one-line address form. Kept on purpose: `native.getPosition` (still used by partner/admin code, extended with `reason`) and everything under partner tracking.

## 3. Backend
| Endpoint | Change |
|---|---|
| `GET/POST/PUT/DELETE /me/addresses[/{id}]` | Same paths; new optional fields (city, customLabel, contact, partnerInstructions); transactional default; ownership checked; duplicate submit within 15 s returns the existing row; delete promotes a new default. |
| `POST /me/addresses/{id}/default` | New. |
| `GET/PUT/DELETE /me/service-location` | New. |
| `GET /serviceability?lat&lng[&categorySlug]` | New, public, per-IP limited. `SERVICEABLE / OUTSIDE_COVERAGE / CATEGORY_UNAVAILABLE / NO_PARTNERS_AVAILABLE`. Coverage = nearest active city <= 60 km (same rule as `/geo/reverse`). "No partner online" never means "unsupported". |
| `POST /bookings` | Optional snapshot fields (landmark, locality, city, district, state, pincode, instructions, label, forSomeoneElse, sourceAddressId); coordinates validated; **serviceability re-checked**; optional provider-radius rule behind setting `BOOKING_ENFORCE_PROVIDER_RADIUS` (default off). Old clients keep working. |
| Partner views | `contact_phone`, `partner_instructions`, coordinates are withheld until the partner has accepted (previously `/provider/bookings` returned the phone for `REQUESTED` bookings). |
| `GET /cities` | Adds city centroid `latitude/longitude`. |

## 4. Migration `V17__customer_location_management.sql`
Additive only. Adds address columns, `uq_ca_one_default` (after repairing any customer who already has several defaults), `needs_confirmation` marking for legacy addresses without a pin (coordinates are never guessed), booking snapshot columns, `customer_selected_location`.
- **Verify:** `scripts/verify_migrations.sh` (needs a MySQL client), then `SELECT user_id,COUNT(*) FROM customer_addresses WHERE is_default AND deleted_at IS NULL GROUP BY user_id HAVING COUNT(*)>1` must return no rows.
- **Rollback:** preferred = redeploy the previous API image (V17 is additive, old code runs on the new schema). Manual = `db/rollback/U17__customer_location_management.sql` (back up first) and delete the V17 row from `flyway_schema_history`.

## 5. Google Maps usage / cost
Autocomplete: 400 ms debounce (server `autocompleteDebounceMs` honoured), >= 3 characters, one session token per search, stale answers dropped, `includedRegionCodes: in` + bias to the selected area (no city restriction), **only the `location` field** requested. Reverse geocoding: only after the map is still ~350 ms, sequence-guarded, de-duplicated per ~11 m cell, cached; server cache and per-IP limit unchanged. One map instance per screen. No Routes API call from any location screen; nearby search uses existing bounding-box + Haversine SQL. Google-derived address text is not persisted by V17 (only customer-entered text, the customer's own pin and `place_id`).

## 6. Privacy
Browser storage holds only area-level data (rounded to ~110 m, no house number / contact), keyed per account, removed on account switch and on leaving the consumer app; `/me/addresses`, `/me/service-location`, `/geo/*`, `/serviceability` are excluded from the offline GET cache. Partner sees contact + instructions only after accepting.

## 7. Capacitor
Permissions already declared (Android fine/coarse, iOS when-in-use string). The Maps JavaScript key is a browser key: for the Android WebView add the referrer `https://localhost/*` (androidScheme is `https`) and for iOS `capacitor://localhost/*` to its allowed referrers. Do **not** loosen the production key otherwise.

## 8. Tests
`cd apps/web && npm test` (39 unit tests), `npm i --no-save jsdom@24 && npm run test:ui` (43-check runtime UI smoke), `npm run build`. Backend: `AddressRulesTest`, `ServiceAreaClassifyTest`, `RequestThrottleTest`, `AddressServiceValidationTest` (run with `mvn -f apps/api test`).
