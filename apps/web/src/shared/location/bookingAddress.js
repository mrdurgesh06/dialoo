import { composeAddress } from '../addressFields.js';
import { normalizeMobile } from './geoMath.js';

/**
 * Body of POST /bookings. The destination (serviceAddress + latitude/longitude + snapshot parts) comes ONLY from the confirmed booking address
 * the customer reviewed. There is deliberately no parameter for the phone's GPS position: a moving GPS fix can never become the partner's destination.
 * address = { fields, coords: {lat,lng}|null, label (text), savedId, forSomeoneElse }
 */
export function buildBookingPayload({ providerId, serviceId, notes, when, slot, urgent, couponCode, address }) {
  const f = address.fields; const c = address.coords;
  return {
    providerId, serviceId: serviceId || null, description: (notes || '').trim() || null,
    scheduledAt: when === 'LATER' ? slot : null, urgency: urgent || when === 'NOW' ? 'URGENT' : 'NORMAL', couponCode: couponCode || null,
    serviceAddress: composeAddress(f).trim(),
    latitude: c ? c.lat : null, longitude: c ? c.lng : null,
    landmark: f.landmark || null, locality: f.locality || null, city: f.city || null, district: f.district || null, state: f.state || null, pincode: f.pincode || null,
    partnerInstructions: f.instructions || null, label: address.label || null,
    contactName: (f.contactName || '').trim(), contactPhone: normalizeMobile(f.contactPhone) || (f.contactPhone || '').trim(),
    forSomeoneElse: !!address.forSomeoneElse, sourceAddressId: address.savedId || null,
  };
}

/** Why a booking cannot be placed at this spot (null = fine). Only "outside coverage" blocks: "no partner online" is the chosen partner's business. */
export function blockingServiceability(res, t) {
  if (!res) return null;
  if (res.status === 'OUTSIDE_COVERAGE') return t('Dialoo is not available at this location yet.', 'Dialoo अभी इस लोकेशन पर उपलब्ध नहीं है।');
  if (res.status === 'OFFLINE') return t('No internet connection. Please connect and try again.', 'इंटरनेट नहीं है। कनेक्ट करके फिर कोशिश करें।');
  return null;
}
