# Dialoo marketplace update

This update ships in phases. Each phase is tested on its own and committed separately.

| Phase | Scope | Status |
|---|---|---|
| 1 | Verified registration, OTP purposes, OTP login for registered numbers only, password reset, completing legacy accounts, new auth screens | **Done** (Part A below) |
| 2 | Partners in many categories and services, partner pricing models per service, migrating single-category partners | **Done** (Part B below) |
| 3 | Partner onboarding wizard, the "My Services & Pricing" module, partner discovery and comparison in booking, Admin catalogue and partner-offering modules | **Done** (Part C below) |
| 4 | Updating the Flutter app (`G:\Narayanix\Dialoo_App`, kept local) to the new flows | Planned |

---

# Part A: Phase 1, verified registration

## 1. The problem that was fixed

Before this update, two endpoints created accounts **without** registration:

- `POST /auth/otp/verify` and `/auth/otp/widget-verify` silently created a `Dialoo User` account, with no password, for any number that passed a login OTP.
- `POST /auth/register` created an active account with no OTP at all.

Both are closed. Signing in never creates an account, and no account exists before its mobile number passes a **REGISTRATION** OTP.

## 2. Authentication architecture

| Piece | Where |
|---|---|
| Endpoints | `controller/AuthController.java` |
| Verified sign-up (registration sessions) | `service/RegistrationService.java` |
| Account lookup by mobile, shared sign-in response | `service/AuthAccounts.java` |
| OTP issue/verify (purpose-bound, hashed, rate limited) | `service/OtpService.java` |
| MSG91 widget token check (single use, recorded per flow) | `service/Msg91WidgetVerifier.java` |
| Password reset and sign-out everywhere | `service/PasswordResetService.java` |
| Password rules (accounts: `checkAccount`; staff: `check`) | `service/PasswordPolicy.java` |
| Errors with a machine-readable `code` | `service/AuthFlowException.java` → `{error, code}` |
| Blocking incomplete legacy accounts | `config/SecurityConfig.java` (`ACCOUNT_INCOMPLETE` authority) |

Sessions are unchanged: JWT access token plus a rotating, hashed refresh token, bound to one side (`actor` = CUSTOMER or PROVIDER). The Admin console keeps its own separate login with 2-step verification.

Roles and profiles:
- An account always starts as a `CUSTOMER` identity, even when the person chose "Dialoo Partner" at sign-up.
- Partner rights come only from Partner onboarding (`/providers/apply` → Admin approval).
- One identity can hold both sides; the side is chosen at sign-in.

## 3. Workflows

### Create account
1. The person picks Customer or Dialoo Partner, then opens **Create account**.
2. They fill in Full name\*, Mobile\*, Email (optional, format checked), Password\*, Confirm password\* and accept the Terms/Privacy\*. The form checks fields on the client, and the server checks them again.
3. `POST /auth/register/start` runs the checks:
   - validation and password strength;
   - duplicate mobile (→ `409 ALREADY_REGISTERED`) and duplicate email (→ `409 EMAIL_TAKEN`);
   - disabled accounts (→ `403 ACCOUNT_DISABLED`).

   It then stores a **registration session** (BCrypt password hash, SHA-256 of the session id, 30-minute life) and sends a REGISTRATION OTP.
4. `POST /auth/register/verify` checks the code (or the MSG91 widget token, which must be for the same number). In one transaction it then:
   - creates the account, or completes an incomplete legacy account for that number in place;
   - marks the number verified;
   - signs the person in.
5. Resume and restart:
   - The open sign-up is kept in `sessionStorage`. After a reload, `POST /auth/register/status` resumes the OTP step.
   - An expired sign-up answers `410 REGISTRATION_EXPIRED`, and the form opens again.
   - Starting again for the same number cancels the older session.

### Log in
- **Password**: mobile or email plus password (`POST /auth/login`), with a **Forgot password?** link.
- **OTP**: `POST /auth/otp/request` checks the number first.
  - Unregistered → `404 NOT_REGISTERED`, and the screen offers **Create account** with the number filled in.
  - Disabled → `403 ACCOUNT_DISABLED`.
  - Otherwise a LOGIN code is sent. In MSG91 widget mode the reply tells the client to send it with the widget.
  - `/auth/otp/verify` and `/auth/otp/widget-verify` refuse unknown numbers too.
- A legacy account that signs in gets `needsCompletion: true` and goes to **Complete your account**.

### Forgot password
1. `POST /auth/password/forgot/request` gives the **same reply** whether or not the number has an account. A PASSWORD_RESET code is sent only to an active account.
2. `POST /auth/password/forgot/reset` (or `/widget-reset`) sets the new password, after checking it against the password rules. The code is single use, and every refresh token of the account is revoked.

### Completing a legacy account
- Accounts that the old OTP-only login created have no password or the placeholder name. V56 marks them `INCOMPLETE`.
- After signing in with an OTP (which proves the number again), `POST /auth/complete-profile` takes the name, an optional email, and a password plus confirmation (required when none is set). It then marks the account `COMPLETE`.
- Until then the server answers **every protected API** with `403 {code: "PROFILE_INCOMPLETE"}`. The exceptions are `/auth/me`, `/auth/complete-profile`, `/auth/refresh` and `/auth/logout`; public catalogue reads stay open. The web app listens for this code and shows the completion screen.
- A password reset also completes an account that already has a real name.

## 4. OTP security

| Rule | Implementation |
|---|---|
| Separate purposes | `REGISTRATION`, `LOGIN`, `PASSWORD_RESET`, plus mobile change (its own per-request challenge id). The purpose is part of the HMAC and of the lookup, so a code for one purpose never verifies another. Tested. |
| MSG91 widget tokens | They carry no purpose of their own. Each token is consumed once, by the first flow that presents it, and recorded in `otp_widget_token_uses` (SHA-256 fingerprint, purpose, mobile). This works across instances and restarts. Registration also requires the widget-verified number to equal the sign-up number. |
| Storage | HMAC-SHA256 (server secret) only; codes are never stored in plain text. |
| Expiry | 5 minutes (`app.otp.ttl-seconds`). |
| Resend cooldown | 30 s per number and purpose. |
| Rate limits | 5 per 10 min per number and purpose; **12 per hour per number across all purposes** (new); 20 sends per 10 min per IP; 30 account lookups per 10 min per IP (new). |
| Attempts | 5 wrong codes and the code is dead. |
| Single use | A conditional update marks the code verified; a concurrent second use fails (tested). |
| Status checks | Account status (registered, disabled, incomplete) is always checked on the server before sending and before signing in. |
| No bypass | No hard-coded codes. `devOtp` is only returned when `OTP_DEV_MODE=true`; it must stay `false` in production. |

## 5. Password rules (Customer and Partner)

- 8 to 72 bytes (the BCrypt limit), with at least one letter and one number.
- No leading or trailing space, not a well-known password, and it must not contain the mobile number.
- Stored with BCrypt.
- Applied whenever a password is set (sign-up, completion, reset). Existing passwords are not re-checked at sign-in.
- Staff passwords keep their stricter rules.

## 6. Database changes (Flyway V56, additive)

`V56__verified_registration.sql`. Manual rollback: `db/rollback/U56__verified_registration.sql`. The preferred rollback is redeploying the previous API image, because V56 only adds columns and tables.

| Change | Purpose |
|---|---|
| `users.registration_status` (`COMPLETE`/`INCOMPLETE`, CHECK) | Legacy accounts that must complete registration |
| `users.phone_verified_at`, `users.profile_completed_at` | When the number was proven and the profile completed |
| Backfill | Non-staff users with no password, the placeholder name, or a name under 2 characters → `INCOMPLETE`. Numbers that already passed an OTP get `phone_verified_at`. **No user, booking, payment or review is deleted or recreated.** |
| `registration_sessions` | Pending sign-ups (unique token hash, mobile index, FK to the created user, status/actor CHECKs) |
| `otp_widget_token_uses` | Durable single use of MSG91 widget tokens |

## 7. API changes

New:

| Endpoint | Body | Result |
|---|---|---|
| `POST /auth/register/start` | `fullName, mobile, email?, password, confirmPassword, acceptedTerms, actor` | `registrationId, mobile, otpMode, expiresInSeconds, resendInSeconds, sessionExpiresInSeconds, devOtp?` |
| `POST /auth/register/resend` | `registrationId` | the same OTP fields |
| `POST /auth/register/status` | `registrationId` | `mobile, maskedMobile, fullName, actor, sessionExpiresInSeconds` |
| `POST /auth/register/verify` | `registrationId, otp` or `registrationId, accessToken` | sign-in result + `isNewUser: true` |
| `POST /auth/complete-profile` (signed in) | `fullName, email?, password?, confirmPassword?` | the `/auth/me` shape |

Changed:

| Endpoint | Change |
|---|---|
| `POST /auth/register` | Always `400 APP_UPDATE_REQUIRED` with a readable message (old app versions show it). |
| `POST /auth/otp/request` | Optional `purpose` (only `LOGIN`). Refuses unregistered/disabled numbers. In widget mode it now answers (with `otpMode: "msg91-widget"`) instead of refusing. |
| `POST /auth/otp/verify`, `/otp/widget-verify` | Never create accounts; `isNewUser` is always `false`. |
| `POST /auth/login` | Accepts `+91`/`0` prefixed numbers; a disabled account (correct password) gets `ACCOUNT_DISABLED`. |
| `POST /auth/password/forgot/request` | Same reply for every number (privacy). |
| `POST /auth/password/forgot/reset`, `/widget-reset` | Password rules enforced; reset is audited. |
| Sign-in results | Add `needsCompletion` and `user.registration_status`, `user.has_password`. |
| `GET /auth/me` | Adds `registration_status`, `has_password`, `needs_completion`. |

Every existing response field is kept, so older clients keep parsing responses.

## 8. Compatibility with the released Flutter app (2.3.3, Play closed test)

| Old-app action | Result now |
|---|---|
| Sign in with password or OTP (registered number) | Works as before |
| OTP sign-in with an unregistered number | The server's message is shown: "This mobile number is not registered. Please create an account." |
| Register (no OTP) | The server's message is shown: update the app or register at dialoo.in |
| Legacy OTP-only account signs in | Signs in, but other screens show "Please complete your account to continue." The person completes it at dialoo.in (or in the updated app) |
| Forgot password (server or widget) | Works; weak new passwords get a clear message |

The user chose this option (enforce now; block incomplete accounts until completed). Phase 4 updates the Flutter app to the new flows.

## 9. Web changes (`apps/web`)

- `features/auth/LoginPage.jsx`: separate **Log in** / **Create account** tabs and **OTP** / **Password** method tabs. It also adds:
  - the registration form with field errors, a password strength meter, show/hide and required Terms;
  - the OTP step with a resend countdown;
  - **Complete your account**;
  - forgot/reset with confirmation.

  `#/signup` opens Create account. Accessibility: labelled inputs, `aria-invalid`/`aria-describedby`, `role="alert"` errors, tab roles, focus rings.
- `shared/api.js`: `registerStart/Resend/Status/Verify`, `completeProfile`; OTP login asks the server before any code is sent; `e.authCode` carries the server `code`; a `dialoo-profile-incomplete` event fires on `PROFILE_INCOMPLETE`.
- `features/customer/CustomerApp.jsx`: incomplete accounts are routed to the completion screen.
- SEO: the auth screens live in the hash-routed app shell, which is not in the sitemap. The public SEO pages are unchanged.

## 10. Test results (phase 1)

| Suite | Result |
|---|---|
| API, full `mvn test` with MySQL tests enabled (disposable MySQL 8.0 on 127.0.0.1:33306) | **167/167 pass, 0 skipped**. The first run had 4 expected failures after V56 (3 tests pinned to the old latest version, 1 stale Hindi key); those were fixed before the final run. |
| `VerifiedAuthMySqlTest` (new, 11 tests) | Pass. Covers: no account from OTP login, legacy `/register` refused, account only after the REGISTRATION OTP, purpose separation, weak/mismatched/unaccepted sign-ups, expired sessions, legacy completion keeping the same id, registering a legacy number, disabled accounts, privacy-aware single-use reset with sign-out everywhere, and the V56 backfill on an upgrade from V55. |
| `IncompleteAccountGateTest` (new, 3 tests) | Pass |
| Web `npm test` | 73/73 |
| Web `npm run test:ui` | 88/88 (10 new auth checks) |
| Web `npm run build` | OK |
| Manual end to end (local API on V56 + web dev server) | Sign-up → OTP → signed in. No account existed before the OTP. A legacy account was blocked (403) until completed, then entered the app with its id kept. Old-app calls checked with curl. |

## 11. Deployment requirements

1. Deploy the API first. Flyway applies V56 on start (additive; about 4 s on a freshly migrated database, longer in proportion to the number of users). Take a database backup beforehand, as for any release.
2. Then deploy the web app (Render static site / Azure Static Web Apps).
3. Keep `OTP_DEV_MODE=false` in production.
4. MSG91 widget mode needs no new settings. If MSG91 uses an IP allow-list, it must still include the API's outbound IPs (as today).
5. Let support know: legacy OTP-only customers will be asked to complete their account once. Old-app users cannot create accounts until the Flutter update ships.

---

# Part B: Phase 2, partners in many categories, partner pricing per service

## B1. What changed

- A Dialoo Partner can work in several categories (up to 10) and offer any active service of those categories from the Admin master catalogue. Partners cannot invent services.
- For each service the partner sets their own offer: price, pricing model, visit charge, duration, whether materials are included, notes, experience in that service, and whether they are available for it right now.
- The partner's visit charge is priced on the server and added to the checkout quote. The client never sends prices.
- Existing single-category partners are migrated with no data loss, and their offers stay exactly as bookable as before.

## B2. Data model (Flyway V57, additive; manual rollback `db/rollback/U57__multi_category_partners.sql`)

| Change | Details |
|---|---|
| `provider_categories` (new) | `provider_id`, `category_id`, `is_primary`, `status` (ACTIVE / INACTIVE), `source` (PARTNER, ADMIN, LEGACY_PRIMARY, LEGACY_OFFER), timestamps. Unique per partner and category. |
| Backfill | Every partner's `providers.category_id` becomes their primary category (LEGACY_PRIMARY). A category in which a partner already had an offer is added as LEGACY_OFFER, so no existing offer stops being bookable. |
| `providers.category_id` | Kept. It always holds the primary category, so older clients and reports keep working. |
| `services.requires_qualification` | New Admin flag, default off. When on, a partner's offer is bookable only after their qualification is VERIFIED. |
| `provider_services` new columns | `pricing_model`, `visit_charge` (default 0), `duration_minutes`, `materials_included`, `notes` (≤500), `experience_years`, `available` (default on), `qualification_status` (NOT_REQUIRED, PENDING, VERIFIED, REJECTED), `qualification_note`, `updated_at`. CHECK constraints bound every value. `pricing_model` is backfilled from the service's billing basis; prices are untouched. |
| `booking_price_snapshots` | Adds `pricing_model` and `partner_visit_charge`, so each booking keeps the terms the customer agreed to even if the partner changes their offer later. |
| `v_bookable_service_offers` | An offer is bookable only if it is enabled and available, the service and its category are active, the partner works in that category (ACTIVE), the qualification is verified where required, and the price is inside the Admin bounds (or has an approved exception). The view now also returns `pricing_model` and `visit_charge`. |

## B3. Pricing models

The Admin still decides how a service is billed (`services.pricing_type`), and the checkout engine prices that basis unchanged. The partner picks a pricing model that fits it:

| Admin billing basis | Partner pricing models | Meaning |
|---|---|---|
| FIXED_PRICE | FIXED, STARTING_FROM | A fixed price, or a starting price where extra work needs the customer's approval (existing additional-work flow). |
| HOURLY | PER_HOUR | The price is an hourly rate; billable minutes follow the service settings. |
| UNIT_BASED | PER_UNIT | The price is per unit. |
| INSPECTION_QUOTE | INSPECTION, CUSTOM_QUOTE | The price is the inspection/visit fee; the final price is quoted after inspection and needs the customer's approval. The partner's visit charge must be 0 here, so the visit is never billed twice. CUSTOM_QUOTE may be enabled at price 0. |

Rules the server enforces:
- A model that doesn't fit the basis is refused ("This pricing model does not fit this service.").
- The price must be at least 0 with at most 2 decimals, and above 0 to enable the offer (except CUSTOM_QUOTE). It must sit inside the Admin minimum and maximum, or have an approved price exception (unchanged from before).
- Visit charge: 0–5000. Duration: 5 minutes – 7 days. Experience: 0–70 years. Notes: up to 500 characters.
- Visit fee on the quote = the location's travel charge (Admin) + the partner's visit charge.
- A change to the price, the on/off switch, the model, the visit charge or availability moves the offer's `pricing_version`. A checkout quote signed for the old version is then refused, so price changes apply to future bookings only. Bookings already made keep their snapshot.

## B4. API changes (all backward compatible)

| Endpoint | Change |
|---|---|
| `POST /providers/apply` | Optional `categoryIds[]` beside `categoryId` (still required; it is the primary). `serviceIds` are accepted only from the chosen categories; others are ignored. New offers get the default model for their basis and PENDING qualification where required. |
| `GET /provider/me` | Adds `categories[]`. `category`, `category_hi` and `category_icon` stay the primary category. |
| `GET /provider/categories` (new) | Every active category with `selected`, `is_primary`, `service_count` and `listed_services`. |
| `PUT /provider/categories` (new) | `{categoryIds[], primaryCategoryId?}`. A category left out becomes INACTIVE: its offers stop being bookable, but the partner's prices are kept if they add it back. The primary category is written to `providers.category_id`. |
| `GET /provider/service-pricing` | Lists the services of every category the partner works in, not only the primary one. New fields: `listed`, `category_id`, `category`, `category_hi`, `category_icon`, `pricing_model`, `allowed_pricing_models`, `visit_charge`, `duration_minutes`, `materials_included`, `notes`, `experience_years`, `available`, `requires_qualification`, `qualification_status`. Existing fields are unchanged. |
| `PUT /provider/service-pricing/{id}` | Still accepts `{price, enabled}`. Optional fields: `pricingModel`, `visitCharge`, `durationMinutes`, `materialsIncluded`, `notes`, `experienceYears`, `available`. A field left out keeps its stored value, so older apps don't wipe the newer details. The reply adds `pricingModel` and `bookable`. |
| `DELETE /provider/service-pricing/{id}` (new) | Removes the service from the partner's services (audited as PARTNER_SERVICE_REMOVED). |
| `GET /providers` (search) | The category filters (`categoryId`, `categorySlug`) match any active category of a partner. With `serviceId`, each row adds `selected_pricing_model`, `selected_visit_charge`, `selected_duration_minutes`, `selected_experience_years`, `selected_materials_included`. |
| `GET /providers/{id}` | `services[]` adds the offer details and each service's category. Adds `categories[]`. |
| `GET /categories` | `provider_count` counts partners in any of their categories. |
| `GET /partners/nearby`, service-area check, Admin category counts | Use the partner's active categories. |
| `POST /bookings` | Unchanged request. The booking's category is now the booked service's category (the primary category for a general visit), and the snapshot stores the pricing model and partner visit charge. |

## B5. Compatibility

- Older Flutter apps (2.3.3) keep working: scalar `category` / `category_slug` remain the primary category, service-pricing ids are still service ids, `{price, enabled}` updates still work and no longer reset the newer details, and pricing types are unchanged.
- Until the Flutter update (phase 4), partners can only manage extra categories and the new offer details from the web app (phase 3 UI) or the API.

## B6. Known limits and follow-ups

- Admin review of partner qualifications, of LEGACY_OFFER categories and of new categories: done in phase 3 (Part C). Today, a category a partner adds is active immediately; services flagged `requires_qualification` stay unbookable until an Admin marks the qualification VERIFIED.
- If an Admin turns on `requires_qualification` for a service later, existing offers for it stop being bookable until verified.

## B7. Test results (phase 2)

| Suite | Result |
|---|---|
| API, full `mvn test` with MySQL tests enabled (disposable MySQL 8.0 on 127.0.0.1:33306) | **173/173 pass, 0 skipped**, BUILD SUCCESS |
| `PartnerMarketplaceMySqlTest` (new, 4 tests) | Pass. Covers: applying in several categories (services outside them ignored, primary kept in `providers.category_id`), listing services of every category, qualification gating, pricing model and visit-charge validation, the partner visit charge in the server quote, the offer version moving on price changes, older `{price, enabled}` updates keeping newer details, unavailable and removed offers, switching categories off and on with prices kept, changing the primary category, and the V57 backfill on an upgrade from V56. |
| `PartnerOffersTest` (new, 2 tests) | Pass |
| `MigrationUpgradeMySqlTest` | Pass on V57 (fresh install and upgrades) |
| Web | Not affected in this phase (API only). The phase 3 UI will use the new endpoints. |

Deployment: deploy the API. Flyway applies V57 on start (additive). Take a database backup beforehand, as for any release.

---

# Part C: Phase 3, onboarding, My Services & Pricing, comparison and Admin modules

## C1. Partner onboarding wizard (web)

`#/become-provider` (`features/partner/PartnerOnboarding.jsx`, rules in `onboardingRules.js`). Steps 1–2 (account and registration OTP) are the Phase 1 sign-up; the wizard covers the rest:

| Step | What the partner does | Checked before Next |
|---|---|---|
| 3 Business details | Name, total experience, about | Name of at least 3 letters |
| 4 Categories | Searchable multi-select (up to 10), mark the main category | At least one |
| 5 Services | Admin catalogue services of the chosen categories, grouped and searchable, "Select all" per category | At least one |
| 6 Pricing | Per service: pricing model allowed by the service's billing type, price, visit charge, duration, experience, materials, notes, accept bookings | Price inside the Admin min/max, model allowed |
| 7 Location & hours | City, travel radius (0.5–100 km), address, current location, weekly hours, emergency | City and address, opening before closing |
| 8 Verification | Mobile verified, KYC note, qualification declaration if needed, Partner Terms | Terms accepted |
| 9 Review & submit | Summary with edit links | All steps valid |
| 10 Dashboard | Dialoo ID and "Under review" status | — |

Save and resume: every Next saves the draft (`PUT /provider/onboarding`), so the partner comes back to the same step after logging in on any device. Submitting sends one `POST /providers/apply` with categories, offers, radius and the schedule; the server re-checks every price and deletes the draft.

## C2. API

| Endpoint | Purpose |
|---|---|
| `GET /provider/onboarding` | `{provider, step, data, updated_at}`. Once an application exists, the draft is hidden and `provider` carries the status. |
| `PUT /provider/onboarding` | Saves `{step 3..10, data}`; data must be a JSON object up to 32 KB. Refused after applying. |
| `DELETE /provider/onboarding` | Discards the draft. |
| `GET /provider/catalog?categoryIds=` | Active catalogue services of those categories with price bounds and allowed pricing models. |
| `POST /providers/apply` | Now also takes `offers[]` (up to 80) and `serviceRadiusKm`. Transactional: one out-of-range price rejects the whole application. |
| `GET /admin/providers/{id}/offerings` | A partner's categories and offerings (out of range, bookable, category active). `PROVIDER_VIEW`. |
| `PATCH /admin/providers/{id}/categories/{categoryId}` | Pause or activate a category (not the main one). Audited, partner notified. `PROVIDER_APPROVE`. |
| `PATCH /admin/providers/{id}/offerings/{serviceId}` | Verify or reject a qualification (rejection needs a reason), pause or resume an offer. Records the reviewer, bumps the offer version, audited, partner notified. `PROVIDER_APPROVE`. |
| `GET /admin/pricing-monitor?categoryId=` | Per service: offers, enabled, bookable, min/avg/max partner price, out of range, pending qualifications. |
| `GET /admin/partner-offerings?filter=` | Review queue: `PENDING_QUALIFICATION`, `OUT_OF_RANGE`, `NOT_BOOKABLE`; paged. |
| `POST/PUT /admin/services` | Accept `requiresQualification`. |
| `GET /provider/service-pricing` | `bookable` is now true only for an APPROVED partner; adds `provider_status`. |

Migration V58 (rollback U58): `partner_onboarding_progress` table; `provider_services.qualification_reviewed_by/at`.

## C3. Web screens

- **My services & pricing** (partner dashboard, also shown while the application is under review): Active, Inactive and "Add from catalogue" tabs, search, category filter, status pills (Bookable, Paused, Needs qualification, Live after approval), an editor sheet per service, remove, "My categories", and the existing price-exception request.
- **Compare partners** (customer Browse with a service picked): one row per partner with rating, verified mark, ETA, distance, experience, availability, price and model ("from ₹199"), materials and visit charge, Profile and Book. Sorting and filters are unchanged.
- **Partner profile**: each service shows its pricing model, visit charge, materials and notes.
- **Admin**: "Partner pricing" page (monitor plus review queue); "Services & categories" sheet on each partner in Providers; "Requires qualification" in the service editor.

## C4. Test results (phase 3)

| Suite | Result |
|---|---|
| `PartnerMarketplaceMySqlTest` (6 tests, 2 new) | Pass. New: draft saved, resumed, refused after applying and cleared on submit with partner pricing; Admin verifying and rejecting qualifications, pausing offers and categories, the pricing monitor and the review queue. |
| `LocalizedErrorAdviceTest` | Pass (9 new Hindi error messages) |
| `MigrationUpgradeMySqlTest` | Pass on V58 (fresh install and upgrades) |
| API, full `mvn test` | **175/175 pass, 0 skipped**, BUILD SUCCESS |
| Web `npm test` | 78/78 pass (5 new onboarding rule tests) |
| Web `npm run test:ui` | 88/88 pass |
| Web build | `vite build` OK |
| Browser, local API and MySQL | Signed up a partner with OTP, walked steps 3–9 (validation messages, reload resumes at the saved step), submitted; checked categories, prices, pricing models, visit charge, radius and weekly hours in the database and that the draft was deleted. My services showed the offers as "Live after approval" and added a catalogue service. After approval, the customer comparison listed two partners with price, model, visit charge, materials, ETA and experience. |

Not checked in a browser: the Admin screens (the local admin login needs MFA); they are covered by the API test above and the web build.

Deployment: deploy API and web together. Flyway applies V58 on start (additive). Take a database backup first.
