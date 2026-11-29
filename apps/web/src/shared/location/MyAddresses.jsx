import React, { useState } from 'react';
import { MapPinHouse, Plus } from 'lucide-react';
import { emptyAddress, fromSaved, labelFromSaved } from '../addressFields.js';
import { Empty, useT, useToast } from '../ui.jsx';
import AddressCard, { ConfirmDialog } from './AddressCard.jsx';
import AddressesError from './AddressesError.jsx';
import { useLocation } from './locationContext.js';

/** Profile -> My Addresses. View, add, edit, delete, set default, and use an address for browsing. Uses the same flow and store as the header selector. */
export default function MyAddresses() {
  const t = useT(); const toast = useToast();
  const { store, user, addresses, addressesLoaded, selected, openFlow } = useLocation();
  const [del, setDel] = useState(null); const [busy, setBusy] = useState(false);
  const profile = () => { const f = emptyAddress(); f.contactName = user?.full_name || ''; f.contactPhone = user?.phone || ''; return f; };
  const add = () => openFlow({ mode: 'address', makeSelected: !selected, initial: { fields: profile(), label: addresses.length ? 'OTHER' : 'HOME', isDefault: addresses.length === 0 }, startAt: selected ? { lat: selected.lat, lng: selected.lng } : undefined });
  const edit = (a) => openFlow({ mode: 'address', startAt: selected ? { lat: selected.lat, lng: selected.lng } : undefined, initial: { savedId: a.id, fields: fromSaved(a), ...labelFromSaved(a), isDefault: !!a.is_default, placeId: a.place_id, coords: a.latitude != null ? { lat: Number(a.latitude), lng: Number(a.longitude) } : null } });
  const use = (a) => { const r = store.selectAddress(a); if (r.needsConfirm) { toast(t('Please confirm the exact pin for this address first.', 'पहले इस पते का सही पिन कन्फ़र्म करें।'), 'info'); edit(a); } else toast(t('Service location updated', 'सर्विस लोकेशन अपडेट हुई'), 'ok'); };
  const remove = async () => { setBusy(true); try { await store.removeAddress(del.id); toast(t('Address deleted', 'पता हटा दिया गया'), 'ok'); setDel(null); } catch (e) { toast(e.message || t('Could not delete the address.', 'पता हटाया नहीं जा सका।'), 'err'); } finally { setBusy(false); } };
  const def = async (a) => { try { await store.makeDefault(a.id); toast(t('Default address updated', 'डिफ़ॉल्ट पता बदल गया'), 'ok'); } catch (e) { toast(e.message || t('Could not update.', 'अपडेट नहीं हो पाया।'), 'err'); } };

  return (
    <section className="card" aria-labelledby="my-addr">
      <div className="row between"><h3 id="my-addr">{t('My Addresses', 'मेरे पते')}</h3><button type="button" className="btn primary sm" onClick={add}><Plus size={15} aria-hidden="true" />{t('Add new address', 'नया पता जोड़ें')}</button></div>
      <AddressesError />
      {!addressesLoaded ? <div className="skeleton-stack" aria-busy="true"><span className="skel line" /><span className="skel line" /></div>
        : addresses.length === 0 ? <Empty icon={<MapPinHouse size={26} aria-hidden="true" />} title={t('No saved addresses yet', 'अभी कोई सेव पता नहीं')} text={t('Save your home, office or shop once and book in a few taps.', 'घर, ऑफ़िस या दुकान एक बार सेव करें और कुछ ही टैप में बुक करें।')} action={<button type="button" className="btn primary" onClick={add}>{t('Add your first address', 'पहला पता जोड़ें')}</button>} />
        : <div className="ls-list">{addresses.map((a) => <AddressCard key={a.id} a={a} selected={selected?.savedAddressId === a.id} onSelect={use} onEdit={edit} onDelete={setDel} onDefault={def} />)}</div>}
      <ConfirmDialog open={!!del} danger busy={busy} title={t('Delete this address?', 'यह पता हटाएँ?')} confirmText={t('Delete', 'हटाएँ')}
        text={t('Your past bookings keep the address they were booked with. Only the saved copy is removed.', 'आपकी पुरानी बुकिंग में वही पता रहेगा जिस पर बुक हुई थी। सिर्फ़ सेव की हुई कॉपी हटेगी।')} onConfirm={remove} onCancel={() => setDel(null)} />
    </section>
  );
}
