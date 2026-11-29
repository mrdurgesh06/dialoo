/**
 * Google Places Autocomplete (New) session handling, kept free of React so the cost rules are unit tested:
 *  - ONE session token per search; it is reused for every keystroke and discarded once a place is chosen (a new search starts a new session),
 *    which is what lets Google bill the whole search + selection as a single session.
 *  - Only the `location` field of the chosen place is requested (cheapest Place Details tier); address parts come from our own reverse geocoder.
 *  - Results are biased to India and to the currently selected area, but never restricted to the current city.
 * `lib` = google.maps.importLibrary('places').
 */
export function createPlacesSession(lib, { region = 'in', radiusM = 30000, max = 6 } = {}) {
  let token = null;
  return {
    async suggest(input, { bias = null, lang = 'en' } = {}) {
      if (!token) token = new lib.AutocompleteSessionToken();
      const req = { input: String(input).trim(), sessionToken: token, includedRegionCodes: [region], language: lang === 'hi' ? 'hi' : 'en' };
      if (bias) req.locationBias = { center: { lat: bias.lat, lng: bias.lng }, radius: radiusM };
      const { suggestions } = await lib.AutocompleteSuggestion.fetchAutocompleteSuggestions(req);
      return (suggestions || []).filter((s) => s.placePrediction).slice(0, max).map((s) => ({
        text: s.placePrediction.text.toString(), main: s.placePrediction.mainText?.toString() || s.placePrediction.text.toString(), sub: s.placePrediction.secondaryText?.toString() || '', pred: s.placePrediction,
      }));
    },
    async resolve(s) {
      const place = s.pred.toPlace();
      await place.fetchFields({ fields: ['location'] });
      token = null;                                           // the session ends with the selection
      return { lat: place.location.lat(), lng: place.location.lng(), placeId: place.id || null };
    },
    reset() { token = null; },
    hasSession: () => token !== null,
  };
}
