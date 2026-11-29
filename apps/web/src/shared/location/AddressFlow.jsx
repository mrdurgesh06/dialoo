import React, { useState } from 'react';
import { Sheet, useT, useToast } from '../ui.jsx';
import { composeAddress, mergePlace, savePayload } from '../addressFields.js';
import AddressDetails from './AddressDetails.jsx';
import { distanceMeters } from './geoMath.js';
import { useLocation } from './locationContext.js';
import MapPicker from './MapPicker.jsx';
import { addressTitle } from './AddressCard.jsx';

/**
 * map -> details, one reusable flow for every entry point.
 *   mode 'browse'  : map only. "Confirm location & continue" sets the service location; no house address is asked for (browsing needs none).
 *   mode 'address' : map -> details -> saved to My Addresses (add or edit).
 *   mode 'booking' : map -> details (contact required) -> returned to checkout as the booking destination; saving is optional and explicit.
 * Each step is its own Sheet, so Android Back / Esc steps back one screen instead of closing everything.
 * flow = { mode, initial?: { fields, coords, label, customLabel, isDefault, savedId, placeId, place, source, accuracy }, startAt?, onlyDetails?, forOther?, makeSelected?, title? }
 */
export default function AddressFlow({ flow, onDone }) {
  const t = useT(); const toast = useToast(); const { store } = useLocation();
  const init = flow.initial || {};
  const [step, setStep] = useState(flow.onlyDetails ? 'details' : 'map');
  const [pin, setPin] = useState(init.coords ? { ...init.coords, place: init.place || null, placeId: init.placeId || null, source: init.source || 'MAP' } : null);
  const [busy, setBusy] = useState(false);
  const mapInitial = init.coords ? { ...init.coords, place: init.place || null, source: init.source || 'MAP', accuracy: init.accuracy ?? null } : null;

  const mapDone = (r) => {
    if (flow.mode === 'browse') {
      const p = r.place || {};
      store.select({ lat: r.lat, lng: r.lng, precision: 'PIN', source: r.source === 'GPS' ? 'GPS' : r.source === 'SEARCH' ? 'SEARCH' : 'MAP', ...p, placeId: r.placeId, lowAccuracy: r.lowAccuracy, needsCheck: !r.place, confirmed: true });
      onDone({ kind: 'selected' }); return;
    }
    setPin(r); setStep('details');
  };

  const fieldsFor = () => {
    const base = init.fields;
    const moved = pin && init.coords ? distanceMeters(pin, init.coords) > 15 : !!pin;
    return pin?.place && moved ? mergePlace(base, pin.place) : base;
  };

  const submit = async (v) => {
    const coords = pin ? { lat: pin.lat, lng: pin.lng } : null;
    const placeId = pin?.placeId || init.placeId || null;
    if (flow.mode === 'booking') {
      const text = v.save ? (v.label === 'OTHER' ? v.customLabel || t('Other', 'अन्य') : t(v.label === 'HOME' ? 'Home' : 'Office', v.label === 'HOME' ? 'घर' : 'ऑफ़िस')) : t('One-time address', 'एक बार का पता');
      onDone({ kind: 'booking', fields: v.fields, coords, placeId, label: text, savedId: init.savedId || null, save: v.save ? { label: v.label, customLabel: v.customLabel, isDefault: v.isDefault } : null });
      return;
    }
    setBusy(true);
    try {
      const body = savePayload(v.fields, { label: v.label, customLabel: v.customLabel, isDefault: v.isDefault }, coords, placeId);
      const r = await store.saveAddress(body, { id: init.savedId || null, makeSelected: !!flow.makeSelected });
      toast(t('Address saved', 'पता सेव हो गया'), 'ok');
      onDone({ kind: 'saved', id: r.id, row: r.row });
    } catch (e) { toast(e.message || t('Could not save the address. Please try again.', 'पता सेव नहीं हो पाया। फिर कोशिश करें।'), 'err'); } finally { setBusy(false); }
  };

  const mapTitle = flow.title || (flow.mode === 'browse' ? t('Confirm service location', 'सर्विस लोकेशन कन्फ़र्म करें') : t('Pin the exact location', 'सही लोकेशन पिन करें'));
  const detailsTitle = init.savedId ? t('Edit address', 'पता बदलें') : t('Address details', 'पते की जानकारी');
  const fields = step === 'details' ? fieldsFor() : init.fields;
  const summary = { pinned: !!pin, text: pin?.place?.formattedAddress || (fields ? composeAddress(fields) : '') };
  const submitLabel = flow.mode === 'booking' ? t('Use this address', 'यही पता इस्तेमाल करें') : t('Save address', 'पता सेव करें');

  return (
    <>
      <Sheet open={!flow.onlyDetails || step === 'map'} onClose={() => (flow.onlyDetails ? setStep('details') : onDone(null))} title={mapTitle} wide className="loc-full">
        <MapPicker initial={mapInitial} startAt={flow.startAt} onConfirm={mapDone} confirmText={flow.mode === 'browse' ? undefined : t('Confirm location & continue', 'लोकेशन कन्फ़र्म करके आगे बढ़ें')}
          onManual={flow.mode === 'browse' ? undefined : () => { setPin(null); setStep('details'); }} />
      </Sheet>
      <Sheet open={step === 'details'} onClose={() => (flow.onlyDetails ? onDone(null) : setStep('map'))} title={detailsTitle} className="loc-full">
        {step === 'details' && <AddressDetails key={pin ? `${pin.lat},${pin.lng}` : 'm'} initial={{ fields, label: init.label, customLabel: init.customLabel, isDefault: init.isDefault }} summary={summary} mode={flow.mode === 'booking' ? 'booking' : 'address'}
          requireContact={flow.mode === 'booking'} forOther={!!flow.forOther} busy={busy} submitLabel={submitLabel} onSubmit={submit} onChangeLocation={() => setStep('map')} />}
      </Sheet>
    </>
  );
}
export { addressTitle };
