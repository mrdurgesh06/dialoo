import React, { useEffect, useRef, useState } from 'react';
import { catalogApi, customerApi } from '../../shared/api.js';
import { go } from '../../shared/router.js';
import { Sheet, money, useT, useToast } from '../../shared/ui.jsx';
import { haptic } from '../../shared/native.js';
import { savePayload, validateAddress } from '../../shared/addressFields.js';
import { blockingServiceability, buildBookingPayload } from '../../shared/location/bookingAddress.js';
import { useLocation } from '../../shared/location/locationContext.js';
import { CalendarClock, Clock, TicketPercent, Zap } from 'lucide-react';
import { ProviderAvatar } from '../../shared/parts.jsx';
import BookingAddress, { bookingFromSaved, bookingFromSelected } from './BookingAddress.jsx';

function PhotoPreview({ file }) {
  const [url, setUrl] = useState(null);
  useEffect(() => {
    const preview = URL.createObjectURL(file);
    setUrl(preview);
    return () => URL.revokeObjectURL(preview);
  }, [file]);
  if (file.type === 'video/mp4') return url && <video src={url} controls preload="metadata" width="120" />;
  return url && <img src={url} width="48" height="48" alt="" style={{ objectFit: 'cover', borderRadius: 6 }} />;
}

/** Flipkart-style checkout: pick service, address, time, coupon, see the bill, place booking. */
export default function Checkout({ target, user, onClose, onDone }) {
  const t = useT(); const toast = useToast();
  const { store, selected, addresses, addressesLoaded, openFlow } = useLocation();
  const p = target?.provider;
  const [cat, setCat] = useState(null); const [services, setServices] = useState([]); const [serviceId, setServiceId] = useState(target?.serviceId || '');
  // The booking destination. Confirmed per booking: it never follows the phone's GPS, and later edits to a saved address cannot change it.
  const [addr, setAddr] = useState(null); const [forOther, setForOther] = useState(false); const [addrErr, setAddrErr] = useState(''); const touched = useRef(false);
  const [when, setWhen] = useState('NOW'); const [slot, setSlot] = useState(''); const [notes, setNotes] = useState(''); const [urgent, setUrgent] = useState(false);
  const [code, setCode] = useState(''); const [coupons, setCoupons] = useState([]); const [bill, setBill] = useState(null); const [busy, setBusy] = useState(false); const [err, setErr] = useState('');
  const timer = useRef();
  const upload = useRef(null);
  const [limits, setLimits] = useState(null);
  const photoLimit = limits?.maxPhotos ?? 0;
  const videoLimit = limits?.maxVideos ?? 0;

  const [photos, setPhotos] = useState([]);
  const [uploaded, setUploaded] = useState(null);

  useEffect(() => {
    if (!p) return undefined;
    let active = true;
    setLimits(null);
    setPhotos([]);
    setUploaded(null);
    customerApi.bookingPhotoConfig().then((config) => {
      if (active && config.enabled) setLimits(config);
    }).catch(() => {});
    return () => {
      active = false;
      upload.current?.abort();
    };
  }, [p?.id]); // eslint-disable-line

  const addPhotos = (event) => {
    const selectedPhotos = Array.from(event.target.files);
    event.target.value = '';
    const imageTypes = ['image/jpeg', 'image/png', ...(limits?.webp ? ['image/webp'] : [])];
    if (selectedPhotos.some((file) => {
      if (file.type === 'video/mp4') return !videoLimit || file.size > (limits.videoMb ?? 25) * 1024 * 1024;
      return !imageTypes.includes(file.type) || file.size > (limits?.photoMb ?? 5) * 1024 * 1024;
    })) {
      setErr(t('Choose supported attachments within the size limits.', 'सही फ़ाइल प्रकार और आकार सीमा के भीतर अटैचमेंट चुनें।'));
      return;
    }
    const combined = [...photos, ...selectedPhotos];
    const videos = combined.filter((file) => file.type === 'video/mp4').length;
    if (videos > videoLimit || combined.length - videos > photoLimit) {
      setErr(t(`Choose up to ${photoLimit} photos and ${videoLimit} videos.`, `अधिकतम ${photoLimit} फ़ोटो और ${videoLimit} वीडियो चुनें।`));
      return;
    }
    setErr('');
    setPhotos([...photos, ...selectedPhotos]);
  };

  useEffect(() => {
    if (!p) return;
    setServiceId(target?.serviceId || ''); setUrgent(false); setCode(''); setBill(null); setErr(''); setWhen('NOW'); setSlot(''); setNotes('');
    catalogApi.provider(p.id).then((d) => setServices(d.services || [])).catch(() => setServices([]));
    catalogApi.coupons().then(setCoupons).catch(() => {});
    setAddr(null); setForOther(false); setAddrErr(''); touched.current = false;
  }, [p?.id, target?.serviceId]); // eslint-disable-line

  // Starting suggestion for the booking address (never auto-confirmed: house details + contact are still checked before booking):
  // the selected saved address, else the selected exact pin, else the default saved address.
  useEffect(() => {
    if (!p || touched.current || addr) return;
    const sel = selected?.savedAddressId != null ? addresses.find((a) => a.id === selected.savedAddressId) : null;
    const def = addresses.find((a) => a.is_default);
    if (sel && sel.latitude != null) setAddr(bookingFromSaved(sel, user, t));
    else if (selected && selected.precision === 'PIN' && selected.confirmed && selected.source !== 'GPS') setAddr(bookingFromSelected(selected, user, t));
    else if (def && def.latitude != null) setAddr(bookingFromSaved(def, user, t));
  }, [p?.id, addressesLoaded, addresses.length, selected?.lat, selected?.lng]); // eslint-disable-line
  const changeAddr = (a) => { touched.current = true; setAddr(a); setAddrErr(''); };
  const toggleOther = (on) => {
    setForOther(on); touched.current = true;
    if (!addr) return;
    const fields = { ...addr.fields, ...(on ? { contactName: '', contactPhone: '' } : { contactName: user?.full_name || '', contactPhone: user?.phone || '' }) };
    setAddr({ ...addr, fields, savedId: on ? null : addr.savedId });
  };

  useEffect(() => {
    if (!p) return undefined;
    let current = true;
    setBill(null);
    setErr('');
    timer.current = setTimeout(() => {
      customerApi.preview({ providerId: p.id, serviceId: serviceId || null, couponCode: code || null })
        .then((quote) => { if (current) setBill(quote); })
        .catch((error) => { if (current) setErr(error.message); });
    }, 250);
    return () => {
      current = false;
      clearTimeout(timer.current);
    };
  }, [p?.id, serviceId, code]);

  if (!p) return null;
  const place = async () => {
    if (busy || !bill) return;
    setErr(''); setAddrErr('');
    if (!addr) { setAddrErr(t('Add the service address.', 'सर्विस का पता जोड़ें।')); return; }
    const ve = validateAddress(addr.fields, t, { requireContact: true });
    if (Object.keys(ve).length) {                                   // missing house area / PIN / contact: open the details form on exactly those fields
      setAddrErr(Object.values(ve)[0]);
      const r = await openFlow({ mode: 'booking', onlyDetails: true, forOther, initial: { fields: addr.fields, coords: addr.coords, placeId: addr.placeId, savedId: addr.savedId } });
      if (r?.kind === 'booking') changeAddr({ fields: r.fields, coords: r.coords, placeId: r.placeId, label: r.label, savedId: r.savedId, save: r.save });
      return;
    }
    if (when === 'LATER' && !slot) return setErr(t('Choose a date and time.', 'तारीख और समय चुनें।'));
    if (when === 'LATER' && new Date(slot) < new Date()) return setErr(t('Choose a future time.', 'भविष्य का समय चुनें।'));
    setBusy(true);
    const draftIds = [];
    let bookingAttempted = false;
    try {
      if (addr.coords) {                                            // serviceability is checked again for the exact destination, right before the booking is created
        const block = blockingServiceability(await store.verify(addr.coords), t);
        if (block) { setAddrErr(block); setBusy(false); return; }
      }
      if (photos.length) {
        const controller = new AbortController();
        upload.current = controller;
        setUploaded(0);
        for (const file of photos) {
          const draft = await customerApi.uploadBookingPhoto(file, controller.signal);
          draftIds.push(draft.id);
          setUploaded(draftIds.length);
        }
        if (controller.signal.aborted) return;
        upload.current = null;
        setUploaded(null);
      }
      bookingAttempted = true;
      const payload = buildBookingPayload({ providerId: p.id, serviceId, notes, when, slot, urgent, couponCode: bill?.couponApplied ? code.trim().toUpperCase() : null, address: { ...addr, forSomeoneElse: forOther } });
      const b = await customerApi.book({ ...payload, ...(draftIds.length ? { photoDraftIds: draftIds } : {}) });
      if (addr.save) {                                              // optional, explicit, and never blocks the booking
        try { await store.saveAddress(savePayload(addr.fields, addr.save, addr.coords, addr.placeId), { makeSelected: false }); } catch { /* ignore */ }
      }
      haptic('medium'); toast(t('Booking placed! Waiting for the Dialoo Partner to accept.', 'बुकिंग हो गई! Dialoo पार्टनर के स्वीकार करने का इंतज़ार।'), 'ok');
      onDone?.(); onClose(); go(`/booking/${b.id}`);
    } catch (error) {
      if (error.name !== 'AbortError') setErr(error.message);
    } finally {
      upload.current = null;
      setUploaded(null);
      if (!bookingAttempted) {
        await Promise.allSettled(draftIds.map((id) => customerApi.discardBookingPhoto(id)));
      }
      setBusy(false);
    }
  };

  return (
    <Sheet open={!!p} onClose={busy ? () => {} : onClose} title={t('Confirm booking', 'बुकिंग कन्फ़र्म करें')}>
      <div className="co-provider"><ProviderAvatar p={p} /><div><b>{p.business_name}</b><span className="muted">{p.category} · <Clock size={13} aria-hidden="true" style={{ verticalAlign: '-2px' }} /> ~{p.eta_minutes || 45} {t('min', 'मिनट')}</span></div></div>

      {services.length > 0 && (
        <div className="field"><label>{t('Select service', 'सर्विस चुनें')}</label>
          <div className="radio-list">
            <label className={`radio ${serviceId === '' ? 'on' : ''}`}><input type="radio" checked={serviceId === ''} onChange={() => setServiceId('')} /><span>{t('General visit / not sure', 'सामान्य विज़िट / पता नहीं')}</span><b>{money(p.price_from)}</b></label>
            {services.map((s) => <label key={s.id} className={`radio ${String(serviceId) === String(s.id) ? 'on' : ''}`}><input type="radio" checked={String(serviceId) === String(s.id)} onChange={() => setServiceId(s.id)} /><span>{s.name}</span><b>{money(s.price)}</b></label>)}
          </div>
        </div>
      )}

      <BookingAddress addr={addr} onChange={changeAddr} forOther={forOther} onForOther={toggleOther} user={user} error={addrErr} />

      <div className="field"><label>{t('When do you need it?', 'कब चाहिए?')}</label>
        <div className="seg"><button type="button" className={when === 'NOW' ? 'on' : ''} onClick={() => setWhen('NOW')}><Zap size={15} aria-hidden="true" />{t('Now', 'अभी')}</button><button type="button" className={when === 'LATER' ? 'on' : ''} onClick={() => setWhen('LATER')}><CalendarClock size={15} aria-hidden="true" />{t('Schedule', 'शेड्यूल')}</button></div>
        {when === 'LATER' && <input type="datetime-local" value={slot} min={new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 16)} onChange={(e) => setSlot(e.target.value)} />}
      </div>
      {(photoLimit > 0 || videoLimit > 0) && (
        <div className="field">
          <label htmlFor="booking-photos">{t('Booking attachments (optional)', 'बुकिंग के अटैचमेंट (वैकल्पिक)')}</label>
          <input id="booking-photos" type="file" accept={['image/jpeg', 'image/png', ...(limits?.webp ? ['image/webp'] : []), ...(videoLimit ? ['video/mp4'] : [])].join(',')} multiple
            disabled={busy || photos.length >= photoLimit + videoLimit} onChange={addPhotos} />
          {videoLimit > 0 && <label>
            {t('Record a short video', 'छोटा वीडियो रिकॉर्ड करें')}
            <input type="file" accept="video/mp4" capture="environment" disabled={busy} onChange={addPhotos} />
            <small>{t(`Up to ${limits.videoSeconds} seconds and ${limits.videoMb} MB per video`, `प्रति वीडियो अधिकतम ${limits.videoSeconds} सेकंड और ${limits.videoMb} MB`)}</small>
          </label>}
          {photos.map((file, index) => (
            <div key={index} className="row gap wrap">
              <PhotoPreview file={file} />
              <span>{file.name}</span>
              <button className="btn ghost sm" disabled={busy} onClick={() => setPhotos(photos.filter((_, i) => i !== index))}>
                {t('Remove', 'हटाएँ')}
              </button>
            </div>
          ))}
          {busy && uploaded !== null && (
            <div className="row gap wrap">
              <progress value={uploaded} max={photos.length} aria-label={t('Photo upload progress', 'फ़ोटो अपलोड की प्रगति')} />
              <button className="btn outline sm" onClick={() => upload.current?.abort()}>{t('Cancel upload', 'अपलोड रद्द करें')}</button>
            </div>
          )}
        </div>
      )}
      <div className="field"><label>{t('Notes for Dialoo Partner (optional)', 'Dialoo पार्टनर के लिए नोट (वैकल्पिक)')}</label><textarea rows="2" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder={t('Describe the problem', 'समस्या बताएँ')} /></div>

      <div className="field"><label>{t('Coupon', 'कूपन')}</label>
        <div className="coupon-box"><input value={code} onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="WELCOME50" maxLength={30} /></div>
        {coupons.length > 0 && <div className="chip-row scroll">{coupons.slice(0, 4).map((c) => <button type="button" key={c.code} className={`chip ${code === c.code ? 'on' : ''}`} onClick={() => setCode(code === c.code ? '' : c.code)}><TicketPercent size={14} aria-hidden="true" />{c.code}</button>)}</div>}
        {bill?.couponMessage && <p className={bill.couponApplied ? 'ok' : 'error'}>{bill.couponMessage}</p>}
      </div>

      {bill && (
        <div className="bill">
          <div><span>{t('Service charge', 'सर्विस चार्ज')}</span><span>{money(bill.serviceAmount)}</span></div>
          <div><span>{t('Visit & platform fee', 'विज़िट व प्लेटफ़ॉर्म फ़ीस')}</span><span>{money(bill.visitFee)}</span></div>
          <div><span>{t('Taxes', 'टैक्स')}</span><span>{money(bill.taxAmount)}</span></div>
          {Number(bill.discount) > 0 && <div className="save"><span>{t('Coupon discount', 'कूपन छूट')}</span><span>− {money(bill.discount)}</span></div>}
          <div className="total"><span>{t('To pay after service', 'सर्विस के बाद देय')}</span><span>{money(bill.total)}</span></div>
          <p className="muted small">{t('Final amount may change if extra work or material is needed — agree with the Dialoo Partner first.', 'अतिरिक्त काम/सामान होने पर अंतिम राशि बदल सकती है — पहले Dialoo पार्टनर से सहमति लें।')}</p>
        </div>
      )}
      {err && <p className="error" role="alert">{err}</p>}
      <button className="btn primary block" disabled={busy || !bill} onClick={place}>{busy ? t('Placing…', 'बुक हो रही है…') : `${t('Place booking', 'बुकिंग करें')} · ${bill ? money(bill.total) : ''}`}</button>
    </Sheet>
  );
}
