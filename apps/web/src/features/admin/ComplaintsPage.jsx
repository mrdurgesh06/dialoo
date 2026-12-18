import { AssetGallery } from '../../shared/FeatureMedia.jsx';
import React, { useEffect, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { ComplaintTimeline } from '../../shared/BookingComplaints.jsx';
import { Sheet, useToast } from '../../shared/ui.jsx';
import { Card } from './OperationsPages.jsx';

const statuses = ['OPEN', 'UNDER_REVIEW', 'AWAITING_CUSTOMER', 'AWAITING_PARTNER', 'RESOLVED', 'CLOSED', 'REOPENED'];

export default function ComplaintsPage({ can }) {
  const toast = useToast();
  const [rows, setRows] = useState([]);
  const [status, setStatus] = useState('');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(0);
  const [ticket, setTicket] = useState(null);
  const [draft, setDraft] = useState(null);
  const [message, setMessage] = useState('');
  const [internal, setInternal] = useState(false);
  const [busy, setBusy] = useState(false);

  const run = async (operation) => {
    if (busy) return;
    setBusy(true);
    try { await operation(); } catch (error) { toast(error.message, 'err'); } finally { setBusy(false); }
  };
  const load = () => adminApi.complaints({ status, q: query, page }).then(setRows);
  useEffect(() => {
    if (!can('BOOKING_VIEW')) return undefined;
    const timer = setTimeout(() => load().catch((e) => toast(e.message, 'err')), 200);
    return () => clearTimeout(timer);
  }, [status, query, page]);
  const view = async (id) => {
    const data = await adminApi.complaint(id);
    setTicket(data);
    setDraft({ status: data.status, priority: data.priority, assignedAdminId: data.assigned_admin_id ?? '', resolution: '' });
  };
  if (!can('BOOKING_VIEW')) return <p>Booking permission is required.</p>;
  return <Card title="Booking complaints">
    <div className="adm-two">
      <label>Search<input value={query} onChange={(e) => { setQuery(e.target.value); setPage(0); }} placeholder="Ticket or subject" /></label>
      <label>Status<select value={status} onChange={(e) => { setStatus(e.target.value); setPage(0); }}>
        <option value="">All</option>{statuses.map((state) => <option key={state}>{state}</option>)}
      </select></label>
    </div>
    {rows.map((row) => <div key={row.id} className="row between">
      <button className="adm-btn ghost" onClick={() => run(() => view(row.id))} disabled={busy}>{row.ticket_number} · {row.subject}</button>
      <small>{row.status} · {row.priority}</small>
    </div>)}
    <div className="row gap"><button disabled={page === 0} onClick={() => setPage(page - 1)}>Previous</button>
      <button disabled={rows.length < 25} onClick={() => setPage(page + 1)}>Next</button></div>
    <Sheet open={!!ticket} onClose={() => { if (!busy) setTicket(null); }} title={ticket?.ticket_number}>
      {ticket && <>
        <h3>{ticket.subject}</h3>
        <p>Booking #{ticket.booking_id} · {ticket.category}</p>
        <p>{ticket.description}</p>
        <ComplaintTimeline timeline={ticket.timeline || []} />
        <AssetGallery assets={ticket.evidence} onRefresh={() => run(async () => setTicket(await adminApi.complaint(ticket.id)))} />
        {can('BOOKING_MANAGE') && <>
          <form className="adm-form" onSubmit={(event) => {
            event.preventDefault();
            run(async () => {
              await adminApi.updateComplaint(ticket.id, { ...draft, assignedAdminId: draft.assignedAdminId ? Number(draft.assignedAdminId) : null });
              await view(ticket.id); await load();
            });
          }}>
            <label>Status<select value={draft.status} onChange={(e) => setDraft({ ...draft, status: e.target.value })}>
              {statuses.map((state) => <option key={state}>{state}</option>)}
            </select></label>
            <label>Priority<select value={draft.priority} onChange={(e) => setDraft({ ...draft, priority: e.target.value })}>
              {['LOW', 'NORMAL', 'HIGH', 'URGENT'].map((value) => <option key={value}>{value}</option>)}
            </select></label>
            <label>Assigned staff ID<input type="number" min="1" value={draft.assignedAdminId} onChange={(e) => setDraft({ ...draft, assignedAdminId: e.target.value })} /></label>
            <label>Resolution<textarea value={draft.resolution} maxLength={2000} onChange={(e) => setDraft({ ...draft, resolution: e.target.value })} /></label>
            <button className="adm-btn" disabled={busy}>Save ticket</button>
          </form>
          <form className="adm-form" onSubmit={(event) => {
            event.preventDefault();
            run(async () => { await adminApi.replyComplaint(ticket.id, { note: message.trim(), internal }); setMessage(''); await view(ticket.id); });
          }}>
            <label>Message or note<textarea required maxLength={2000} value={message} onChange={(e) => setMessage(e.target.value)} /></label>
            <label className="chk"><input type="checkbox" checked={internal} onChange={(e) => setInternal(e.target.checked)} />Internal note</label>
            <button className="adm-btn" disabled={busy || !message.trim()}>Add message</button>
          </form>
        </>}
      </>}
    </Sheet>
  </Card>;
}
