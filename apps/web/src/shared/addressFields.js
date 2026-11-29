import { normalizeMobile } from './location/geoMath.js';

/**
 * Structured service address.
 * MANDATORY: area / street / village (either "Locality / Area" or "Building / Street / Village"), city or town, 6-digit PIN.
 * OPTIONAL: house / flat / shop number (many villages and shops have none), landmark, district, state, country, contact person + number, partner instructions.
 * Contact person and a valid Indian mobile number become mandatory only when the address is used for a booking (requireContact).
 * A saved address from before structured fields existed (one text line) is accepted as-is until the customer edits it.
 * Nothing is ever invented: fields the map could not provide stay empty for the customer to fill.
 */
export const FIELD_KEYS = ['houseNo', 'building', 'landmark', 'locality', 'city', 'district', 'state', 'pincode', 'country', 'contactName', 'contactPhone', 'instructions'];
export const emptyAddress = () => ({ ...Object.fromEntries(FIELD_KEYS.map((k) => [k, ''])), country: 'India' });

// "temple" becomes "Near temple", but a landmark the customer already phrased ("Near temple", "Opposite school") is kept as typed
const PHRASED = /^(near|nr\.?|opp\.?|opposite|behind|beside|next to|in front of|front of|adjacent|close to)\b/i;
const landmarkText = (l) => { const x = String(l || '').trim(); return x && (PHRASED.test(x) ? x : `Near ${x}`); };
export const composeAddress = (f) => [f.houseNo, f.building, landmarkText(f.landmark), f.locality, f.city, f.state && f.pincode ? `${f.state} - ${f.pincode}` : (f.state || f.pincode)]
  .filter((x) => x && String(x).trim()).map((x) => String(x).trim()).join(', ').slice(0, 255);

/** @returns {{[key:string]: string}} field -> message (empty object = valid). */
export function validateAddress(f, t, { requireContact = false } = {}) {
  const e = {};
  if (f.__legacy) { if (composeAddress(f).length < 6) e.building = t('Please enter your full address.', 'कृपया पूरा पता लिखें।'); }
  else {
    if (String(f.locality || '').trim().length < 2 && String(f.building || '').trim().length < 2) e.locality = t('Enter your area, street or village.', 'अपना इलाका, गली या गाँव लिखें।');
    if (String(f.city || '').trim().length < 2) e.city = t('Enter your city or town.', 'अपना शहर या कस्बा लिखें।');
    if (!/^[1-9][0-9]{5}$/.test(String(f.pincode || '').trim())) e.pincode = t('Enter a valid 6-digit PIN code.', '6 अंकों का सही पिन कोड लिखें।');
  }
  const phone = String(f.contactPhone || '').trim();
  if (phone && !normalizeMobile(phone)) e.contactPhone = t('Enter a valid 10-digit mobile number.', '10 अंकों का सही मोबाइल नंबर लिखें।');
  if (requireContact) {
    if (!phone) e.contactPhone = t('Enter a mobile number the partner can call.', 'पार्टनर के कॉल करने के लिए मोबाइल नंबर लिखें।');
    if (String(f.contactName || '').trim().length < 2) e.contactName = t('Enter the contact person\'s name.', 'संपर्क व्यक्ति का नाम लिखें।');
  }
  return e;
}

/** Merge a reverse-geocoded place into the form WITHOUT touching what the customer typed by hand (house no., building, landmark, contact, instructions). */
export function mergePlace(f, p) {
  return { ...f, __legacy: false, locality: p.locality || f.locality || '', city: p.city || p.cityName || f.city || '', district: p.district || f.district || '',
    state: p.state || f.state || '', pincode: p.pincode || f.pincode || '', country: p.country || f.country || 'India' };
}

export function fromSaved(a) {
  const f = { ...emptyAddress(), houseNo: a.house_no || '', building: a.building || '', landmark: a.landmark || '', locality: a.locality || '', city: a.city || '', district: a.district || '',
    state: a.state || '', pincode: a.pincode || '', country: a.country || 'India', contactName: a.contact_name || '', contactPhone: a.contact_phone || '', instructions: a.partner_instructions || '' };
  const structured = !!(a.house_no || a.locality || a.pincode || a.city || a.building);
  if (!structured) { f.building = a.address_line || ''; f.__legacy = true; }
  else if (!f.city) {
    // addresses saved before the city column existed: the composed line ends with "city, state - pin"; recover the city so editing starts from a complete form
    const parts = String(a.address_line || '').split(',').map((x) => x.trim()).filter(Boolean);
    const idx = parts.findIndex((x) => x === f.locality);
    f.city = idx >= 0 && parts[idx + 1] && !/\d{6}/.test(parts[idx + 1]) ? parts[idx + 1] : '';
  }
  return f;
}

/** Label state from a saved row: { label: 'HOME'|'OFFICE'|'OTHER'..., customLabel }. */
export const labelFromSaved = (a) => ({ label: ['HOME', 'OFFICE'].includes(a.label) ? a.label : 'OTHER', customLabel: a.label === 'OTHER' ? (a.custom_label || '') : (['FARM', 'SHOP'].includes(a.label) ? a.label[0] + a.label.slice(1).toLowerCase() : '') });

/** Body for POST/PUT /me/addresses. `meta` = { label, customLabel, isDefault }. */
export const savePayload = (f, meta, coords, placeId) => ({
  label: meta.label || 'HOME', customLabel: meta.label === 'OTHER' && meta.customLabel ? meta.customLabel.trim() : null, isDefault: !!meta.isDefault,
  addressLine: composeAddress(f), latitude: coords ? coords.lat : null, longitude: coords ? coords.lng : null, placeId: placeId || null,
  houseNo: f.houseNo, building: f.building, landmark: f.landmark, locality: f.locality, city: f.city, district: f.district, state: f.state, pincode: f.pincode, country: f.country,
  contactName: f.contactName, contactPhone: normalizeMobile(f.contactPhone) || '', partnerInstructions: f.instructions,
});
