# Pricing in this checkpoint

A selected service uses the exact active provider-service price. General booking uses the provider's starting price as before. V2.3 preview charges no default visit or tax surcharge. The same server method applies existing coupon rules and computes the booking total.

The ₹129/₹499 path was possible when a specific service was represented by a general booking selection. The legacy quote path also permitted a category base-price fallback for an unlisted service. The updated clients retain selected IDs; unlisted pairs are rejected. The actual device incident was not replayed.

The signed, five-minute checkout token binds the customer, provider, service, coupon and monetary breakdown. A changed or expired signed quote returns HTTP 409. The updated checkout loads a fresh quote for the customer's next confirmation. Legacy submissions without a proof still receive server-side recalculation.

V33 persists provider, service and name, labour, travel, tax, discount, original total, INR, FREE mode and confirmation time. Partner completion uses the authorized booking total, which removes the previous mechanism that could persist ₹100 against a ₹184.45 booking. The actual historic record was not accessed. Inspection, duration, units, pricing versions, explicit work revisions and legally reviewed tax rules remain pending.

## V34–V35 fixed-price offer management

Admin Catalog stores nullable minimum and maximum prices and a nullable recommendation, in INR. Changing the policy increments its version. An enabled Partner offer outside the current range is hidden from comparison and rejected by checkout unless the exact rate has an approved exception. The same database view drives comparison, the Partner's public service list and checkout.

Partners can toggle offerings in their eligible category and submit a proposed out-of-range price with a reason. The request key deduplicates the same amount under the same policy version. An approved request permits the Partner to save that exact rate. Pending and rejected requests do not grant an exception. Review requires Catalog Manage permission and updates pending requests only. Changing the policy supersedes previous exceptions for future bookings. Older signed tokens require fresh confirmation after the server moves to the new token format.

Version numbers are bound to each signed quote and stored alongside its monetary snapshot. Existing V33 rows retain null version values. Confirmed totals remain based on the booking's frozen amounts. Hourly, unit-based and inspection prices, location-specific policies and approved additional work remain pending.

## V36 authorized additional work

Approving a revision increases the booking total transactionally while preserving the original snapshot and original billing components. The decision and completion paths lock the booking row. Completion derives the final amount from that authorized total and includes approved labour and material line sums in existing invoice fields. A rejected or expired revision contributes zero. V36 applies to in-progress bookings with a pricing snapshot. Inspection and non-fixed pricing remain pending.

## V37 hourly and unit pricing

The selected offer still comes from the bookable-offer view and uses the existing Admin range and exception controls. Hourly pricing uses the higher of the requested (or configured estimated) duration and the minimum, rounded up to the configured increment. Unit pricing uses the higher of the requested quantity and the minimum; omitted quantity uses the minimum. Money is rounded to two places after multiplication/division. Public comparison ranks by the rate for the same selected service, with hourly or unit labels exposed in the clients. Changing type or unit disables existing offers until the Partner confirms the new rate. Newly applied Partners must explicitly enable non-fixed offers.

Non-fixed booking creation requires a valid signed quote. The signed basis includes type, rate and billable minutes/quantity; it is copied into the booking snapshot. Amendments to minutes or units after booking and inspection pricing are pending.

## V38–V39 inspection and post-booking basis

The Partner rate is the inspection fee. The approved repair price adds labour/materials less the quotation discount. Under credit-on-approval, the credit is capped at both the original payable inspection amount and the net repair amount. A rejected quotation leaves the agreed inspection total intact. Quotations currently carry no calculated tax and support no evidence attachments. The Booking transaction serializes quotation decisions with work transitions. Extra metered quantity uses the snapshot unit rate; extra time rounds with the snapshot increment and uses its hourly rate.

## V41–V43 policies and reductions

Checkout resolves the nearest server-known covered city from the proposed pin, ignoring client-provided city/state/district pricing identifiers. Within that city, a circular service area takes precedence over city, district, state and global rows. Effective start is inclusive and end exclusive. Newest effective start, then row ID, breaks ties. Without a configured match, the existing service configuration applies. The app retains the Partner's offered rate; bounds can reject the offer at checkout. Location rule IDs and resolved city IDs bind quotes and confirmed snapshots. Published versions are immutable.

Travel is disclosed as the visit-fee component. If a booked policy includes materials, later repair and work requests cannot add a material charge. Inspection credits exclude disclosed travel. This continuation does not calculate GST or activate the legacy tax setting. Reductions are independent discount line items. Only approved amounts update the total, under the existing booking lock. A reduction cannot exceed the current payable amount; taxable bookings require a future tax-aware correction workflow.

## V44–V45

Configured tax applies after discounts when both the selected location policy and an active Partner eligibility record allow it. Inclusive amounts are split into net and tax. Taxable reductions are pre-tax amounts against the remaining original base, with tax deltas recalculated under the booking lock and compared to the proposal before approval. New taxable work, taxable inspection and separate tax categories for material/travel remain pending. Selected-service discovery uses the existing location policy for bounds before pagination.

V49 records an optional original service or travel component on reductions. Eligibility allocates the snapshot discount against service first, with overflow against travel. Earlier unscoped approvals conservatively reserve balance against either selected component. Aggregate tax delta continues to use the immutable tax snapshot and is revalidated at approval. Additional travel uses the booked location-policy travel amount as a cumulative ceiling on extra charges. Approved travel is split using booked tax rules and contributes its recorded net amount to the invoice travel subtotal.

V50 adds a location scope to the existing exception request. An approval permits an existing published rate to exceed the selected location policy bounds for the exact policy ID, service policy version and Partner. The location policy's effective interval determines which approval can be used. Signed checkout subjects include the applied exception ID.
