import React, { useState } from 'react';
import { LocateFixed, MapPin, MapPinned, Pencil, Plus, TriangleAlert, UserRoundPlus } from 'lucide-react';
import { composeAddress, emptyAddress, fromSaved, mergePlace } from '../../shared/addressFields.js';
import AddressCard, { addressTitle } from '../../shared/location/AddressCard.jsx';
import AddressesError from '../../shared/location/AddressesError.jsx';
import { useLocation } from '../../shared/location/locationContext.js';
import { gpsErrorText } from '../../shared/location/texts.js';
import { Sheet, useT } from '../../shared/ui.jsx';

/** A saved address row -> the booking address shape. The contact defaults to the signed-in customer (the customer's profile itself is never changed). */
export function bookingFromSaved(a, user, t) {
  const fields = fromSaved(a);
  if (!fields.contactName) fields.contactName = user?.full_name || '';
  if (!fields.contactPhone) fields.contactPhone = user?.phone || '';
  return { fields, coords: a.latitude != null ? { lat: Number(a.latitude), lng: Number(a.longitude) } : null, placeId: a.place_id || null, label: addressTitle(a, t), savedId: a.id, save: null };
}
/** The browsing location, if it is an exact pin, as a starting point for the booking address (house details + contact are still asked for). */
export function bookingFromSelected(sel, user, t) {
  const f = emptyAddress(); f.contactName = user?.full_name || ''; f.contactPhone = user?.phone || '';
  return { fields: mergePlace(f, { locality: sel.locality, city: sel.city, district: sel.district, state: sel.state, pincode: sel.pincode }), coords: { lat: sel.lat, lng: sel.lng }, placeId: sel.placeId || null,
    label: sel.label || t('One-time address', 'एक बार का पता'), savedId: sel.savedAddressId || null, save: null };
}

/**
 * Checkout "Service address" section. The destination shown here is exactly what the partner receives and navigates to:
 * it is confirmed per booking and never follows the phone's GPS or later changes to a saved address.
 */
export default function BookingAddress({ addr, onChange, forOther, onForOther, user, error }) {
  const t = useT();
  const { store, addresses, selected, openFlow } = useLocation();
  const [chooser, setChooser] = useState(false); const [gpsErr, setGpsErr] = useState(''); const [gpsBusy, setGpsBusy] = useState(false);
  const blank = () => { const f = emptyAddress(); if (!forOther) { f.contactName = user?.full_name || ''; f.contactPhone = user?.phone || ''; } return f; };
  const startAt = selected ? { lat: selected.lat, lng: selected.lng } : undefined;
  const apply = (r) => { if (r?.kind === 'booking') { onChange({ fields: r.fields, coords: r.coords, placeId: r.placeId, label: r.label, savedId: r.savedId, save: r.save }); setChooser(false); } };

  const pickSaved = async (a) => {
    const next = bookingFromSaved(a, user, t);
    if (forOther) { next.fields.contactName = ''; next.fields.contactPhone = ''; }
    if (!next.coords) { apply(await openFlow({ mode: 'booking', forOther, startAt, initial: { fields: next.fields, savedId: a.id, placeId: next.placeId } })); return; }   // legacy address without a pin: confirm it on the map
    onChange(next); setChooser(false);
  };
  const useCurrent = async () => {
    setGpsBusy(true); setGpsErr('');
    const cur = await store.detectCurrent({ force: true });
    setGpsBusy(false);
    if (cur.status !== 'ok') { setGpsErr(gpsErrorText(cur.error, t)); return; }
    apply(await openFlow({ mode: 'booking', forOther, initial: { fields: blank(), coords: cur.pos, source: 'GPS', accuracy: cur.accuracy } }));   // GPS is only the starting pin: the customer confirms it
  };
  const newAddress = async () => apply(await openFlow({ mode: 'booking', forOther, startAt, initial: { fields: blank() } }));
  const editDetails = async () => apply(await openFlow({ mode: 'booking', onlyDetails: true, forOther, initial: { fields: addr.fields, coords: addr.coords, placeId: addr.placeId, savedId: addr.savedId } }));

  const f = addr?.fields;
  return (
    <div className="sa" aria-labelledby="sa-h">
      <div className="row between"><label id="sa-h" className="lbl"><b>{t('Service address', 'सर्विस का पता')}</b> <span className="req" aria-hidden="true">*</span></label>
        {addr && <button type="button" className="link" onClick={() => setChooser(true)}>{t('Change address', 'पता बदलें')}</button>}</div>

      {addr ? (
        <div className="sa-card">
          <MapPin size={18} aria-hidden="true" />
          <div className="grow">
            <b>{addr.label}</b>
            <p>{composeAddress(f)}</p>
            {f.landmark && <small>{t('Landmark', 'लैंडमार्क')}: {f.landmark}</small>}
            <p><small>{forOther ? t('Recipient', 'प्राप्तकर्ता') : t('Contact', 'संपर्क')}: {f.contactName || '—'}{f.contactPhone ? ` · ${f.contactPhone}` : ''}</small></p>
            {f.instructions && <p><small>{t('Instructions', 'निर्देश')}: {f.instructions}</small></p>}
            {addr.coords ? <span className="sa-pin"><MapPinned size={13} aria-hidden="true" />{t('Map location confirmed. The partner will navigate here.', 'मैप लोकेशन कन्फ़र्म। पार्टनर यहीं आएगा।')}</span>
              : <span className="sa-pin no"><TriangleAlert size={13} aria-hidden="true" />{t('No map pin. Add one so the partner finds you faster and you can track them live.', 'मैप पिन नहीं है। पिन लगाएँ ताकि पार्टनर जल्दी पहुँचे और आप लाइव ट्रैक कर सकें।')}</span>}
            <div className="row gap wrap" style={{ marginTop: 8 }}><button type="button" className="btn outline sm" onClick={editDetails}><Pencil size={14} aria-hidden="true" />{t('Edit details', 'जानकारी बदलें')}</button></div>
          </div>
        </div>
      ) : (
        <div className="sa-card"><MapPin size={18} aria-hidden="true" /><div className="grow"><b>{t('Add the address where the partner should come', 'वह पता जोड़ें जहाँ पार्टनर को आना है')}</b>
          <div className="row gap wrap" style={{ marginTop: 8 }}><button type="button" className="btn primary sm" onClick={() => setChooser(true)}><Plus size={14} aria-hidden="true" />{t('Choose address', 'पता चुनें')}</button></div></div></div>
      )}
      {error && <p className="error" role="alert">{error}</p>}

      <label className="chk"><input type="checkbox" checked={forOther} onChange={(e) => onForOther(e.target.checked)} /><span><UserRoundPlus size={15} aria-hidden="true" style={{ verticalAlign: '-3px' }} /> {t('Book for someone else', 'किसी और के लिए बुक करें')}</span></label>
      {forOther && <p className="muted ls-small">{t("Enter the recipient's name, number and address. Your own profile is not changed, and the partner sees these details only after accepting.", 'प्राप्तकर्ता का नाम, नंबर और पता लिखें। आपकी प्रोफ़ाइल नहीं बदलेगी, और पार्टनर को ये जानकारी स्वीकार करने के बाद ही दिखेगी।')}</p>}

      <Sheet open={chooser} onClose={() => setChooser(false)} title={t('Choose service address', 'सर्विस का पता चुनें')} wide className="loc-sheet">
        <div className="ls">
          <AddressesError />
          {addresses.length > 0 && <section><h4>{t('Saved addresses', 'सेव किए पते')}</h4><div className="ls-list">{addresses.map((a) => <AddressCard key={a.id} a={a} onSelect={pickSaved} selected={addr?.savedId === a.id} />)}</div></section>}
          <button type="button" className="ls-act" onClick={useCurrent} disabled={gpsBusy}><span className="ls-ico"><LocateFixed size={20} aria-hidden="true" /></span><span><b>{gpsBusy ? t('Getting your location…', 'आपकी लोकेशन ले रहे हैं…') : t('Use current location', 'मौजूदा लोकेशन इस्तेमाल करें')}</b><em>{t('Start from your GPS spot, then confirm the exact pin', 'GPS लोकेशन से शुरू करें, फिर सही पिन कन्फ़र्म करें')}</em></span></button>
          {gpsErr && <p className="error" role="alert">{gpsErr}</p>}
          <button type="button" className="ls-act" onClick={newAddress}><span className="ls-ico"><MapPinned size={20} aria-hidden="true" /></span><span><b>{t('Choose on map / new address', 'मैप पर चुनें / नया पता')}</b><em>{t('Use it once, or save it for next time', 'एक बार के लिए इस्तेमाल करें या अगली बार के लिए सेव करें')}</em></span></button>
        </div>
      </Sheet>
    </div>
  );
}
