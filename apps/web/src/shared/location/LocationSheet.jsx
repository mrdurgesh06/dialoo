import React, { useMemo, useState } from 'react';
import { Clock, LocateFixed, Map as MapIcon, MapPinned, Plus, Search, Trash2 } from 'lucide-react';
import { emptyAddress, fromSaved, labelFromSaved } from '../addressFields.js';
import { mapsConfigured } from '../maps/googleMaps.js';
import { useT, useToast } from '../ui.jsx';
import AddressCard, { ConfirmDialog } from './AddressCard.jsx';
import AddressesError from './AddressesError.jsx';
import { shortAddress, titleFor } from './geoMath.js';
import { useLocation } from './locationContext.js';
import PlaceSearch from './PlaceSearch.jsx';
import { gpsErrorText, serviceNotice } from './texts.js';

/** The one "Select service location" screen (modal on desktop, bottom sheet on phones). Everything else in the app opens this; nothing else has its own picker. */
export default function LocationSheet({ onClose }) {
  const t = useT(); const toast = useToast();
  const { store, user, selected, addresses, recents, current, cities, serviceability, openFlow, ui } = useLocation();
  const [gps, setGps] = useState({ busy: false, error: null }); const [del, setDel] = useState(null); const [delBusy, setDelBusy] = useState(false); const [q, setQ] = useState('');
  const notice = serviceNotice(serviceability.status, t);
  const areasOpen = ui.section === 'areas' || serviceability.status === 'OUTSIDE_COVERAGE' || !mapsConfigured();
  const pos = selected ? { lat: selected.lat, lng: selected.lng } : current.pos;
  const profile = () => { const f = emptyAddress(); f.contactName = user?.full_name || ''; f.contactPhone = user?.phone || ''; return f; };

  const run = async (opts) => { const r = await openFlow(opts); if (r?.kind === 'selected' || r?.kind === 'saved') onClose(); };

  const useCurrent = async () => {
    if (gps.busy) return;
    setGps({ busy: true, error: null });
    const cur = await store.detectCurrent({ force: true });                      // the one shared, de-duplicated GPS request
    setGps({ busy: false, error: cur.status === 'ok' ? null : cur.error });
    if (cur.status === 'ok') run({ mode: 'browse', initial: { coords: cur.pos, source: 'GPS', accuracy: cur.accuracy } });
  };
  const chooseOnMap = () => run({ mode: 'browse', ...(selected && selected.precision === 'PIN' ? { initial: { coords: pos, source: selected.source === 'GPS' ? 'GPS' : 'MAP' } } : { startAt: pos || undefined }) });
  const addNew = () => run({ mode: 'address', makeSelected: true, initial: { fields: profile(), label: addresses.length ? 'OTHER' : 'HOME', isDefault: addresses.length === 0 }, startAt: pos || undefined });
  const edit = (a) => run({ mode: 'address', makeSelected: selected?.savedAddressId === a.id, startAt: pos || undefined, initial: { savedId: a.id, fields: fromSaved(a), ...labelFromSaved(a), isDefault: !!a.is_default, placeId: a.place_id, coords: a.latitude != null ? { lat: Number(a.latitude), lng: Number(a.longitude) } : null } });
  const pick = (a) => {
    const r = store.selectAddress(a);
    if (r.needsConfirm) { toast(t('Please confirm the exact pin for this address first.', 'पहले इस पते का सही पिन कन्फ़र्म करें।'), 'info'); edit(a); } else onClose();
  };
  const confirmDelete = async () => {
    setDelBusy(true);
    try { await store.removeAddress(del.id); toast(t('Address deleted', 'पता हटा दिया गया'), 'ok'); setDel(null); }
    catch (e) { toast(e.message || t('Could not delete the address.', 'पता हटाया नहीं जा सका।'), 'err'); } finally { setDelBusy(false); }
  };
  const makeDefault = async (a) => { try { await store.makeDefault(a.id); toast(t('Default address updated', 'डिफ़ॉल्ट पता बदल गया'), 'ok'); } catch (e) { toast(e.message || t('Could not update.', 'अपडेट नहीं हो पाया।'), 'err'); } };
  const pickRecent = (r) => { store.select({ lat: r.lat, lng: r.lng, precision: 'AREA', source: r.source === 'GPS' ? 'MAP' : r.source, label: r.label, locality: r.locality, city: r.city, state: r.state, pincode: r.pincode, cityId: r.cityId, needsCheck: true }); onClose(); };
  const pickCity = (c) => { store.selectCity(c); onClose(); };
  const shownCities = useMemo(() => cities.filter((c) => !q.trim() || `${c.name} ${c.district}`.toLowerCase().includes(q.trim().toLowerCase())), [cities, q]);

  return (
    <div className="ls">
      {selected && <p className="ls-now" aria-live="polite"><span>{t('Current selection', 'अभी चुना हुआ')}</span><b>{titleFor(selected, t)}</b> · {shortAddress(selected)}</p>}
      {notice && notice.tone !== 'info' && <p className={`lp-warn ${notice.tone === 'bad' ? 'bad' : ''}`} role="status">{notice.title}</p>}

      <PlaceSearch bias={pos} onPick={(p) => run({ mode: 'browse', initial: { coords: { lat: p.lat, lng: p.lng }, source: 'SEARCH', placeId: p.placeId } })} />

      <button type="button" className="ls-act" onClick={useCurrent} disabled={gps.busy}>
        <span className="ls-ico"><LocateFixed size={20} aria-hidden="true" /></span>
        <span><b>{gps.busy ? t('Getting your location…', 'आपकी लोकेशन ले रहे हैं…') : t('Use current location', 'मौजूदा लोकेशन इस्तेमाल करें')}</b><em>{t('Automatically detect your location using GPS', 'GPS से अपनी लोकेशन अपने-आप पाएँ')}</em></span>
      </button>
      {gps.error && <p className="error" role="alert">{gpsErrorText(gps.error, t)}</p>}
      {!gps.error && current.permission === 'denied' && <p className="muted ls-small">{gpsErrorText('DENIED', t)}</p>}

      {mapsConfigured() && (
        <button type="button" className="ls-act" onClick={chooseOnMap}>
          <span className="ls-ico"><MapIcon size={20} aria-hidden="true" /></span>
          <span><b>{t('Choose location on map', 'मैप पर लोकेशन चुनें')}</b><em>{t('Set your exact service location', 'अपनी सही सर्विस लोकेशन सेट करें')}</em></span>
        </button>
      )}

      <section aria-labelledby="ls-saved">
        <h4 id="ls-saved">{t('Saved addresses', 'सेव किए पते')}</h4>
        <AddressesError />
        {!user ? <p className="muted ls-small">{t('Sign in to save and reuse your addresses.', 'पते सेव करने के लिए साइन इन करें।')}</p>
          : addresses.length ? <div className="ls-list">{addresses.map((a) => <AddressCard key={a.id} a={a} compact selected={selected?.savedAddressId === a.id} onSelect={pick} onEdit={edit} onDelete={setDel} onDefault={makeDefault} />)}</div>
          : <p className="muted ls-small">{t('No saved addresses yet. Add one for quicker bookings.', 'अभी कोई सेव पता नहीं। जल्दी बुकिंग के लिए एक जोड़ें।')}</p>}
        {user && <button type="button" className="ls-add" onClick={addNew}><Plus size={16} aria-hidden="true" />{t('Add new address', 'नया पता जोड़ें')}</button>}
      </section>

      {recents.length > 0 && (
        <section aria-labelledby="ls-rec">
          <div className="ls-h"><h4 id="ls-rec">{t('Recent locations', 'हाल की लोकेशन')}</h4><button type="button" className="link" onClick={() => store.clearRecents()}><Trash2 size={13} aria-hidden="true" /> {t('Clear', 'हटाएँ')}</button></div>
          <div className="ls-list">{recents.map((r, i) => (
            <button type="button" key={i} className="ls-rec" onClick={() => pickRecent(r)}><Clock size={16} aria-hidden="true" /><span><b>{r.locality || r.city || t('Selected location', 'चुनी हुई लोकेशन')}</b><em>{[r.city !== r.locality ? r.city : '', r.state].filter(Boolean).join(', ')}</em></span></button>))}</div>
        </section>
      )}

      {cities.length > 0 && (
        <details className="ls-areas" open={areasOpen}>
          <summary><MapPinned size={16} aria-hidden="true" /> {t('Browse Dialoo service areas', 'Dialoo सर्विस एरिया देखें')}</summary>
          <div className="lp-search sm"><Search size={15} aria-hidden="true" /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('Search city', 'शहर खोजें')} aria-label={t('Search city', 'शहर खोजें')} /></div>
          <div className="ls-cities">{shownCities.map((c) => <button type="button" key={c.id} className={selected?.cityId === c.id && selected?.source === 'CITY' ? 'on' : ''} onClick={() => pickCity(c)}>{c.name}<em>{c.district}</em></button>)}{!shownCities.length && <p className="muted ls-small">{t('No matching city.', 'कोई शहर नहीं मिला।')}</p>}</div>
        </details>
      )}

      <ConfirmDialog open={!!del} danger busy={delBusy} title={t('Delete this address?', 'यह पता हटाएँ?')} confirmText={t('Delete', 'हटाएँ')}
        text={t('Your past bookings keep the address they were booked with. Only the saved copy is removed.', 'आपकी पुरानी बुकिंग में वही पता रहेगा जिस पर बुक हुई थी। सिर्फ़ सेव की हुई कॉपी हटेगी।')} onConfirm={confirmDelete} onCancel={() => setDel(null)} />
    </div>
  );
}
