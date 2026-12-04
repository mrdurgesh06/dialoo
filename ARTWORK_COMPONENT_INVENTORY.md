# Partner artwork component inventory

| View | React | Flutter |
| --- | --- | --- |
| Home, nearby, compact discovery and service listings | Home rails and Browse use ProviderCard and ProviderAvatar. Service-category icons represent services. | Catalog cards use SharedPartnerImage. Service-category tiles retain their service icons. |
| Search | Shared search suggestions now use ProviderAvatar and receive the built-in fallback index from the search API. | Catalog search results already used SharedPartnerImage. |
| Requests, active and historical bookings | Customer booking list uses ProviderAvatar. Booking detail now uses the same component. Partner-side request cards describe the customer and the job. | Existing history and detail cards use SharedPartnerImage. The Home active-booking card now uses artwork supplied by the active-bookings API. |
| Favourites and rebooking | Existing favourite and book-again rails use ProviderCard. Checkout also uses ProviderAvatar. | Favourites reuse PartnerCard. The booking history and checkout show SharedPartnerImage when rebooking. |
| Chat and live tracking | Chat identifies Partner senders and uses ProviderAvatar. The tracking card now displays one shared artwork component in its main identity position. | Chat now uses shared artwork with the sender's Partner avatar fallback. Tracking already uses SharedPartnerImage. |
| Notifications | The existing notifications represent event types and records. | The existing notifications represent event types and records. |
| Reviews and portfolio | Provider profile supplies the Partner identity. Review author labels describe customers, while portfolio cards preview work assets. | Provider profile supplies the Partner identity. Work, review and dispute media remain separate from account artwork. |
| Admin Partner directory | Uses the shared public-safe Partner artwork. | Admin directory is a web feature. |

Successful appearance mutations clear web authenticated offline caches. Flutter invalidates Partner profile, discovery, booking, active-booking and message state. Other sessions receive current opt-in state on their next request. Previously issued Azure URLs can work until their short expiry.
