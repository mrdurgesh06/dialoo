import { AssetGallery, useDraftAssets } from './FeatureMedia.jsx';
import React, { useState } from 'react';
import { complaintApi } from './api.js';
import { Sheet, dateTime, useT } from './ui.jsx';

const CATEGORIES = [
  ['SERVICE_QUALITY', 'Service quality', 'सेवा की गुणवत्ता'],
  ['PAYMENT', 'Payment issue', 'भुगतान की समस्या'],
  ['INCOMPLETE_WORK', 'Incomplete work', 'अधूरा काम'],
  ['EXTRA_CHARGES', 'Extra charges', 'अतिरिक्त शुल्क'],
  ['BEHAVIOUR', 'Behaviour', 'व्यवहार'],
  ['DAMAGE', 'Damage', 'नुकसान'],
  ['NO_SHOW', 'No-show', 'पार्टनर नहीं आए'],
  ['CANCELLATION', 'Cancellation', 'रद्दीकरण'],
  ['OTHER', 'Other', 'अन्य'],
];
const STATES = {
  OPEN: ['Open', 'खुली'], UNDER_REVIEW: ['Under review', 'समीक्षा जारी'],
  AWAITING_CUSTOMER: ['Awaiting customer', 'ग्राहक के जवाब का इंतज़ार'],
  AWAITING_PARTNER: ['Awaiting partner', 'पार्टनर के जवाब का इंतज़ार'],
  RESOLVED: ['Resolved', 'समाधान हो गया'], CLOSED: ['Closed', 'बंद'], REOPENED: ['Reopened', 'फिर खोली गई'],
};
const blank = { category: 'SERVICE_QUALITY', subject: '', description: '' };

export function ComplaintTimeline({ timeline }) {
  const t = useT();
  const sides = { CUSTOMER: ['Customer', 'ग्राहक'], PROVIDER: ['Partner', 'पार्टनर'], STAFF: ['Support', 'सहायता'] };
  return <ol className="timeline">{timeline.map((entry) => <li key={entry.id}>
    <b>{t(...(sides[entry.author_side] || [entry.author_side]))} {entry.internal_note && t('· Internal note', '· निजी नोट')}</b>
    {entry.created_at && <small>{dateTime(entry.created_at)}</small>}
    {entry.status && <span>{t(...(STATES[entry.status] || [entry.status]))}</span>}
    {entry.note && <p>{entry.note}</p>}
  </li>)}</ol>;
}

export default function BookingComplaints({ bookingId }) {
  const t = useT();
  const media = useDraftAssets('COMPLAINT');
  const [open, setOpen] = useState(false);
  const [tickets, setTickets] = useState([]);
  const [ticket, setTicket] = useState(null);
  const [draft, setDraft] = useState(null);
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const run = async (operation) => {
    if (busy) return;
    setBusy(true);
    setError('');
    try { await operation(); } catch (e) { setError(e.message); } finally { setBusy(false); }
  };
  const load = async () => setTickets(await complaintApi.list(bookingId));
  const view = async (id) => setTicket(await complaintApi.detail(id));
  return <div>
    <button className="btn outline sm" onClick={() => { setOpen(true); setTicket(null); setDraft(null); media.reset(); run(load); }}>
      {t('Booking complaints', 'बुकिंग की शिकायतें')}
    </button>
    <Sheet open={open} onClose={() => { if (!busy) setOpen(false); }} title={t('Booking complaints', 'बुकिंग की शिकायतें')}>
      {error && <p role="alert">{error}</p>}
      {ticket && <>
        <button className="btn ghost sm" onClick={() => { setTicket(null); run(load); }}>{t('Back to complaints', 'शिकायतों पर वापस जाएँ')}</button>
        <h3>{ticket.subject}</h3>
        <p>{ticket.ticket_number} · {t(...(STATES[ticket.status] || [ticket.status]))}</p>
        <p>{ticket.description}</p>
        <ComplaintTimeline timeline={ticket.timeline || []} />
        <AssetGallery assets={ticket.evidence} onRefresh={() => run(() => view(ticket.id))} />
        {!['CLOSED', 'RESOLVED'].includes(ticket.status) && <>
          {media.picker}
          <button className="btn outline sm" disabled={busy || !media.count} onClick={() => run(() => media.save(async (drafts) => {
            await complaintApi.attach(ticket.id, drafts); await view(ticket.id);
          }))}>{t('Add evidence', 'सबूत जोड़ें')}</button>
        </>}
        {!['CLOSED', 'RESOLVED'].includes(ticket.status) && <form className="field" onSubmit={(event) => {
          event.preventDefault();
          run(async () => { await complaintApi.reply(ticket.id, message.trim()); setMessage(''); await view(ticket.id); });
        }}>
          <label>{t('Reply', 'जवाब')}<textarea value={message} onChange={(e) => setMessage(e.target.value)} maxLength={2000} required /></label>
          <button className="btn primary" disabled={busy || !message.trim()}>{t('Send', 'भेजें')}</button>
        </form>}
      </>}
      {draft && <form className="field" onSubmit={(event) => {
        event.preventDefault();
        run(async () => { const next = await complaintApi.create(bookingId, draft); setDraft(null); await view(next.id); });
      }}>
        <label>{t('Category', 'श्रेणी')}<select value={draft.category} onChange={(e) => setDraft({ ...draft, category: e.target.value })}>
          {CATEGORIES.map(([id, en, hi]) => <option key={id} value={id}>{t(en, hi)}</option>)}
        </select></label>
        <label>{t('Subject', 'विषय')}<input required maxLength={160} value={draft.subject} onChange={(e) => setDraft({ ...draft, subject: e.target.value })} /></label>
        <label>{t('Describe the issue', 'समस्या बताएँ')}<textarea required maxLength={2000} value={draft.description} onChange={(e) => setDraft({ ...draft, description: e.target.value })} /></label>
        <button className="btn primary" disabled={busy || !draft.subject.trim() || !draft.description.trim()}>{t('Submit complaint', 'शिकायत दर्ज करें')}</button>
        <button type="button" className="btn ghost" disabled={busy} onClick={() => setDraft(null)}>{t('Cancel', 'रद्द करें')}</button>
      </form>}
      {!ticket && !draft && <>
        {tickets.map((row) => <button className="btn outline block" key={row.id} onClick={() => run(() => view(row.id))} disabled={busy}>
          {row.ticket_number} · {row.subject}
        </button>)}
        <button className="btn primary" onClick={() => setDraft(blank)} disabled={busy}>{t('New complaint', 'नई शिकायत')}</button>
      </>}
    </Sheet>
  </div>;
}
