// Messages the web client creates itself (offline, OTP widget, location, maps). Server business errors arrive
// already translated as `localizedError` (api i18n/errors-hi.json); these never reach the server, so they are
// translated here. The language follows <html lang>, which CustomerApp keeps in step with the user's choice.
const HINDI = {
  'No internet connection. Please connect and try again.': 'इंटरनेट कनेक्शन नहीं है। कृपया कनेक्ट करके फिर कोशिश करें।',
  'You are offline. Please connect to the internet and try again.': 'आप ऑफ़लाइन हैं। कृपया इंटरनेट से कनेक्ट करके फिर कोशिश करें।',
  'Unexpected server response': 'सर्वर से अनपेक्षित जवाब मिला। कृपया फिर कोशिश करें।',
  'Request failed. Please try again.': 'अनुरोध पूरा नहीं हो सका। कृपया फिर कोशिश करें।',
  'OTP setup is unavailable. Please try again.': 'ओटीपी सेवा अभी उपलब्ध नहीं है। कृपया फिर कोशिश करें।',
  'Incorrect or expired OTP. Please try again.': 'ओटीपी गलत है या उसकी समय-सीमा समाप्त हो गई। कृपया फिर कोशिश करें।',
  'An OTP request is still in progress.': 'ओटीपी का अनुरोध अभी चल रहा है।',
  'Location permission denied': 'लोकेशन की अनुमति नहीं मिली',
  'Could not get your location': 'आपका स्थान नहीं मिल सका',
  'Location is not supported on this device': 'इस डिवाइस पर लोकेशन उपलब्ध नहीं है',
  'Google Maps key is not configured': 'नक्शा अभी उपलब्ध नहीं है',
  'Could not load Google Maps': 'नक्शा लोड नहीं हो सका',
};

export const HINDI_CLIENT_ERRORS = HINDI;

export function localError(english) {
  const hindi = typeof document !== 'undefined' && document.documentElement?.lang === 'hi';
  return (hindi && HINDI[english]) || english;
}

/** An Error whose message is localized and whose `code`-like English text stays available as `english`. */
export function clientError(english, extra = {}) {
  return Object.assign(new Error(localError(english)), { english }, extra);
}
