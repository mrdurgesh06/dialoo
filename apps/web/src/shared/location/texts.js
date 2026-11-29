/** User-facing wording shared by the location screens. Every string is English + Hindi through the app's t(en, hi). */
export function gpsErrorText(code, t) {
  switch (code) {
    case 'DENIED': return t('Location access is off for Dialoo. Turn it on in your phone or browser settings, or search / pick on the map instead.', 'Dialoo के लिए लोकेशन बंद है। फ़ोन या ब्राउज़र सेटिंग्स में चालू करें, या खोजें / मैप पर चुनें।');
    case 'GPS_OFF': return t('Your phone\'s GPS looks switched off. Turn on Location, or search / pick on the map.', 'फ़ोन का GPS बंद लगता है। लोकेशन चालू करें, या खोजें / मैप पर चुनें।');
    case 'TIMEOUT': return t('Could not get a GPS fix in time. Try again outdoors, or search / pick on the map.', 'समय पर GPS नहीं मिला। बाहर खुले में फिर कोशिश करें, या खोजें / मैप पर चुनें।');
    case 'UNSUPPORTED': return t('This device cannot share its location. Search or pick on the map instead.', 'यह डिवाइस लोकेशन नहीं दे सकता। खोजें या मैप पर चुनें।');
    default: return t('Could not get your location. Try again, or search / pick on the map.', 'लोकेशन नहीं मिली। फिर कोशिश करें, या खोजें / मैप पर चुनें।');
  }
}

export function mapsDownText(reason, t) {
  if (reason === 'AUTH') return t('Google Maps could not be authorised for this app. You can still use your current location or type the address.', 'इस ऐप के लिए Google Maps अधिकृत नहीं हो पाया। मौजूदा लोकेशन इस्तेमाल करें या पता लिखें।');
  if (reason === 'OFFLINE') return t('No internet connection, so the map cannot load. You can still type the address.', 'इंटरनेट नहीं है, इसलिए मैप नहीं खुल रहा। पता खुद लिख सकते हैं।');
  return t('The map is not available right now. You can still use your current location or type the address.', 'मैप अभी उपलब्ध नहीं है। मौजूदा लोकेशन इस्तेमाल करें या पता लिखें।');
}

/** Message + tone for a serviceability status. null = nothing to show. */
export function serviceNotice(status, t) {
  switch (status) {
    case 'OUTSIDE_COVERAGE': return { tone: 'bad', title: t('Dialoo is not available at this location yet.', 'Dialoo अभी इस लोकेशन पर उपलब्ध नहीं है।') };
    case 'CATEGORY_UNAVAILABLE': return { tone: 'warn', title: t('This service is not available in your area yet.', 'यह सर्विस आपके इलाके में अभी उपलब्ध नहीं है।') };
    case 'NO_PARTNERS_AVAILABLE': return { tone: 'info', title: t('No Dialoo Partner is online right now. You can still book and schedule for later.', 'अभी कोई Dialoo पार्टनर ऑनलाइन नहीं है। फिर भी बुक या बाद के लिए शेड्यूल कर सकते हैं।') };
    case 'TEMPORARILY_UNAVAILABLE': return { tone: 'warn', title: t('Could not check service availability right now. Please try again in a moment.', 'अभी सर्विस उपलब्धता नहीं जाँच पाए। थोड़ी देर में फिर कोशिश करें।') };
    case 'OFFLINE': return { tone: 'warn', title: t('You are offline. Availability will update when you reconnect.', 'आप ऑफ़लाइन हैं। कनेक्ट होने पर उपलब्धता अपडेट होगी।') };
    default: return null;
  }
}
