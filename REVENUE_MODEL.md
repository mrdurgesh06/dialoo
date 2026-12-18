# Revenue in this checkpoint

FREE is the only available mode. Customer platform fees are zero, there is no gateway dependency, and paid subscription selection exits before it creates an order. Legacy free-plan selection remains available. Booking creation has no subscription entitlement check.

Admin Settings shows FREE, gateway readiness and the two future mode names. Subscription-only and hybrid are disabled. Plan configuration remains available in the existing catalogue. Future activation, commission rules, audit history and settlement are pending.

## V43 draft planning

Settings Manage can save a versioned revenue proposal with monthly, quarterly or annual cadence, validity, grace days, renewal and reminder preferences, hybrid commission, premium reduction and a proposed effective time. Each version is audit logged. No job or checkout operation activates a proposal: FREE remains active and payment-gateway readiness remains false.

## V52 Revision 12

Admin draft history displays an inactive simulation of scheduled, valid, grace and expired phases with UTC boundaries and reminder/renewal eligibility. No reminder, subscription or commission is executed. FREE remains active. Scheduling uniqueness and server-side effective-date validation remain open.

## V53 Revision 13

Inactive proposal saves serialize using a database row lock. Scheduled intervals are UTC, half-open, and reserve a cadence through validity and grace. Saves reject past times, overlapping schedules and identical unscheduled proposals. Existing history is undisturbed and changes are audited. FREE is always reported as active. No subscription, reminder, commission or payment execution was introduced. Legacy overlapping history is retained; transitions that supersede or cancel future draft versions are still open.
