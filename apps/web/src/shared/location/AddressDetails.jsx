import React, { useRef, useState } from 'react';
import { MapPin, TriangleAlert } from 'lucide-react';
import { validateAddress } from '../addressFields.js';
import { useT } from '../ui.jsx';

// Module-level on purpose: a component defined inside another component's render is a new type on every keystroke, which remounts the input and drops focus.
function Field({ id, label, req, err, hint, children }) {
  return (
    <div className={`field ${err ? 'has-err' : ''}`}>
      <label htmlFor={id}>{label}{req && <span className="req" aria-hidden="true"> *</span>}</label>
      {children}
      {err ? <p className="fe" id={`${id}-e`} role="alert">{err}</p> : hint ? <p className="fh">{hint}</p> : null}
    </div>
  );
}

export const LABELS = [['HOME', 'Home', 'घर'], ['OFFICE', 'Office', 'ऑफ़िस'], ['OTHER', 'Other', 'अन्य']];

/**
 * Structured address details. Pre-filled from the map / GPS / a saved address; every part stays editable. Nothing is invented for missing parts.
 * mode 'address' = saving to My Addresses (label + default shown). mode 'booking' = destination for one booking (saving is optional and explicit).
 */
export default function AddressDetails({ initial, summary, onChangeLocation, onSubmit, submitLabel, busy, mode = 'address', requireContact = false, forOther = false }) {
  const t = useT();
  const [f, setF] = useState(initial.fields); const [label, setLabel] = useState(initial.label || 'HOME'); const [custom, setCustom] = useState(initial.customLabel || '');
  const [isDefault, setIsDefault] = useState(!!initial.isDefault); const [saveIt, setSaveIt] = useState(mode === 'address');
  const [errs, setErrs] = useState({}); const first = useRef(null);
  const set = (k) => (e) => { setF((p) => ({ ...p, __legacy: k === 'building' ? p.__legacy : false, [k]: e.target.value })); if (errs[k]) setErrs((p) => ({ ...p, [k]: undefined })); };

  const submit = (e) => {
    e.preventDefault();
    if (busy) return;                                                   // no duplicate submissions
    const er = validateAddress(f, t, { requireContact });
    setErrs(er);
    const bad = Object.keys(er)[0];
    if (bad) { document.getElementById(`ad-${bad}`)?.focus(); return; }
    onSubmit({ fields: f, label, customLabel: custom, isDefault, save: saveIt });
  };
  const contactTitle = forOther ? t('Person receiving the service', 'सर्विस लेने वाला व्यक्ति') : t('Contact for the partner', 'पार्टनर के लिए संपर्क');

  return (
    <form className="ad" onSubmit={submit} noValidate>
      {summary && (
        <div className="ad-map">
          <MapPin size={18} aria-hidden="true" />
          <div className="grow"><small>{summary.pinned ? t('Map location confirmed', 'मैप लोकेशन कन्फ़र्म') : t('No map pin set', 'मैप पिन सेट नहीं')}</small><p>{summary.text || t('Pin location', 'पिन की लोकेशन')}</p></div>
          {onChangeLocation && <button type="button" className="link" onClick={onChangeLocation}>{t('Change location', 'लोकेशन बदलें')}</button>}
        </div>
      )}
      {summary && !summary.pinned && <p className="lp-warn"><TriangleAlert size={14} aria-hidden="true" /> {t('Without a map pin the partner may find it harder to reach you.', 'मैप पिन के बिना पार्टनर को आप तक पहुँचना मुश्किल हो सकता है।')}</p>}

      <div className="two">
        <Field id="ad-houseNo" label={t('House / Flat / Shop No.', 'मकान / फ़्लैट / दुकान नं.')} hint={t('Leave empty if there is none', 'न हो तो खाली छोड़ें')}><input id="ad-houseNo" ref={first} value={f.houseNo} onChange={set('houseNo')} maxLength={60} autoComplete="off" /></Field>
        <Field id="ad-building" label={t('Building / Street / Village', 'बिल्डिंग / गली / गाँव')} err={errs.building}><input id="ad-building" value={f.building} onChange={set('building')} maxLength={160} autoComplete="off" /></Field>
      </div>
      <Field id="ad-locality" label={t('Locality / Area', 'इलाका')} req={!String(f.building || '').trim()} err={errs.locality}><input id="ad-locality" value={f.locality} onChange={set('locality')} maxLength={120} autoComplete="off" aria-describedby={errs.locality ? 'ad-locality-e' : undefined} /></Field>
      <Field id="ad-landmark" label={t('Landmark', 'लैंडमार्क')}><input id="ad-landmark" value={f.landmark} onChange={set('landmark')} maxLength={120} placeholder={t('Near temple, opposite school…', 'मंदिर के पास, स्कूल के सामने…')} autoComplete="off" /></Field>
      <div className="two">
        <Field id="ad-city" label={t('City / Town', 'शहर / कस्बा')} req err={errs.city}><input id="ad-city" value={f.city} onChange={set('city')} maxLength={100} autoComplete="address-level2" /></Field>
        <Field id="ad-pincode" label={t('PIN code', 'पिन कोड')} req err={errs.pincode}><input id="ad-pincode" value={f.pincode} onChange={(e) => set('pincode')({ target: { value: e.target.value.replace(/\D/g, '').slice(0, 6) } })} inputMode="numeric" autoComplete="postal-code" /></Field>
      </div>
      <div className="two">
        <Field id="ad-district" label={t('District', 'ज़िला')}><input id="ad-district" value={f.district} onChange={set('district')} maxLength={80} /></Field>
        <Field id="ad-state" label={t('State', 'राज्य')}><input id="ad-state" value={f.state} onChange={set('state')} maxLength={80} autoComplete="address-level1" /></Field>
      </div>
      <Field id="ad-country" label={t('Country', 'देश')}><input id="ad-country" value={f.country} onChange={set('country')} maxLength={60} autoComplete="country-name" /></Field>

      <fieldset className="ad-group"><legend>{contactTitle}</legend>
        <div className="two">
          <Field id="ad-contactName" label={forOther ? t('Recipient name', 'प्राप्तकर्ता का नाम') : t('Contact person name', 'संपर्क व्यक्ति का नाम')} req={requireContact} err={errs.contactName}><input id="ad-contactName" value={f.contactName} onChange={set('contactName')} maxLength={120} autoComplete={forOther ? 'off' : 'name'} /></Field>
          <Field id="ad-contactPhone" label={forOther ? t('Recipient mobile number', 'प्राप्तकर्ता का मोबाइल') : t('Contact number', 'संपर्क नंबर')} req={requireContact} err={errs.contactPhone}><input id="ad-contactPhone" value={f.contactPhone} onChange={set('contactPhone')} inputMode="tel" autoComplete={forOther ? 'off' : 'tel'} placeholder="98765 43210" /></Field>
        </div>
        <Field id="ad-instructions" label={t('Instructions for partner', 'पार्टनर के लिए निर्देश')}><textarea id="ad-instructions" rows={2} value={f.instructions} onChange={set('instructions')} maxLength={300} placeholder={t('Second floor, blue gate, call before arrival...', 'दूसरी मंज़िल, नीला गेट, आने से पहले कॉल करें...')} /></Field>
      </fieldset>

      {mode === 'booking' && <label className="chk"><input type="checkbox" checked={saveIt} onChange={(e) => setSaveIt(e.target.checked)} /> <span>{t('Save this address for next time', 'यह पता अगली बार के लिए सेव करें')}</span></label>}
      {(mode === 'address' || saveIt) && (
        <>
          <div className="field"><span className="lbl" id="ad-label-l">{t('Save as', 'इस नाम से सेव करें')}</span>
            <div className="seg" role="radiogroup" aria-labelledby="ad-label-l">{LABELS.map(([k, en, hi]) => <button key={k} type="button" role="radio" aria-checked={label === k} className={label === k ? 'on' : ''} onClick={() => setLabel(k)}>{t(en, hi)}</button>)}</div>
          </div>
          {label === 'OTHER' && <Field id="ad-custom" label={t('Label name', 'लेबल का नाम')} hint={t("e.g. Parents' Home, Shop, Warehouse, Friend's House", 'जैसे: माता-पिता का घर, दुकान, गोदाम, दोस्त का घर')}><input id="ad-custom" value={custom} onChange={(e) => setCustom(e.target.value)} maxLength={40} /></Field>}
          <label className="chk"><input type="checkbox" checked={isDefault} onChange={(e) => setIsDefault(e.target.checked)} /> <span>{t('Set as default address', 'डिफ़ॉल्ट पता बनाएँ')}</span></label>
        </>
      )}
      <button type="submit" className="btn primary block lp-cta" disabled={busy}>{busy ? t('Saving…', 'सेव हो रहा है…') : submitLabel}</button>
    </form>
  );
}
