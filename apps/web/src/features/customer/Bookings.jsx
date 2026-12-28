import { ProviderAvatar } from '../../shared/parts.jsx';
import React, { useState } from 'react';
import { customerApi } from '../../shared/api.js';
import { go } from '../../shared/router.js';
import { Empty, Spinner, StatusBadge, dateTime, money, useT, usePolling } from '../../shared/ui.jsx';
import { ClipboardList } from 'lucide-react';
import { CategoryIcon } from '../../shared/icons.jsx';

export const ACTIVE = ['REQUESTED', 'ACCEPTED', 'ON_THE_WAY', 'IN_PROGRESS'];

export default function Bookings({ onRebook }) {
  const t = useT(); const [rows, setRows] = useState(null); const [tab, setTab] = useState('active'); const [err, setErr] = useState('');
  usePolling(() => customerApi.bookings().then((items) => { setRows(items); setErr(''); })
    .catch(() => setErr(t('Bookings could not be loaded.', 'बुकिंग लोड नहीं हो सकीं।'))), 10000);
  if (!rows) return err ? <p className="error" role="alert">{err}</p> : <Spinner />;
  const list = rows.filter((b) => (tab === 'active' ? ACTIVE.includes(b.status) : !ACTIVE.includes(b.status)));
  return (
    <div className="bookings-page">
      <h1 className="page-title">{t('My bookings', 'मेरी बुकिंग')}</h1>
      <div className="seg"><button className={tab === 'active' ? 'on' : ''} onClick={() => setTab('active')}>{t('Active', 'चालू')} ({rows.filter((b) => ACTIVE.includes(b.status)).length})</button><button className={tab === 'past' ? 'on' : ''} onClick={() => setTab('past')}>{t('Past', 'पुरानी')}</button></div>
      {err && <p className="error" role="alert">{err}</p>}
      {list.length === 0 ? <Empty icon={<ClipboardList size={26} aria-hidden="true" />} title={tab === 'active' ? t('No active bookings', 'कोई चालू बुकिंग नहीं') : t('No past bookings', 'कोई पुरानी बुकिंग नहीं')} action={<button className="btn primary" onClick={() => go('/browse')}>{t('Book a service', 'सर्विस बुक करें')}</button>} /> : (
        <div className="list">{list.map((b) => (
          <div key={b.id}>
          <button className="bk" onClick={() => go(`/booking/${b.id}`)}>
            <div className="avatar"><ProviderAvatar p={b} size={36} fallback={<CategoryIcon name={b.category || b.service_name} size={26} strokeWidth={1.9} />} /></div>
            <div className="bk-main"><b>{b.business_name}</b><span className="muted">{b.service_name || b.category} · #{b.booking_code}</span><span className="muted small">{dateTime(b.created_at)}</span></div>
            <div className="bk-side"><StatusBadge status={b.status} /><b>{money(b.total_amount)}</b></div>
          </button>
          {b.status === 'COMPLETED' && b.provider_id && (
            <button className="btn outline sm" onClick={() => onRebook(b)}>{t('Book again', 'फिर बुक करें')}</button>
          )}
          </div>
        ))}</div>
      )}
    </div>
  );
}
