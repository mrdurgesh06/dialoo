import React, { useEffect, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { Empty, Sheet, Spinner, money, timeAgo, useToast } from '../../shared/ui.jsx';
import { Card, Pager } from './OperationsPages.jsx';
import { CircleCheck } from 'lucide-react';

const truthy = (v) => v === true || v === 1 || v === '1';
const MODEL = { FIXED: 'Fixed', STARTING_FROM: 'Starting from', PER_HOUR: 'Per hour', PER_UNIT: 'Per unit', INSPECTION: 'Inspection fee', CUSTOM_QUOTE: 'Custom quote' };
const QUAL = { VERIFIED: 'green', PENDING: 'amber', REJECTED: 'red', NOT_REQUIRED: 'grey' };

/** Qualification and availability actions for one offer, shared by the partner sheet and the review queue. */
function OfferActions({ offer, can, onDone }) {
  const toast = useToast();
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  const act = async (body, ok) => {
    setBusy(true);
    try { await adminApi.reviewOffering(offer.provider_id, offer.service_id, { ...body, note: note.trim() || null }); toast(ok, 'ok'); setNote(''); onDone(); }
    catch (e) { toast(e.message, 'err'); } finally { setBusy(false); }
  };
  if (!can('PROVIDER_APPROVE')) return null;
  return <div className="inline wrap">
    <input aria-label="Note to the partner" placeholder="Note to the partner" maxLength={300} value={note} onChange={(e) => setNote(e.target.value)} />
    {truthy(offer.requires_qualification) && offer.qualification_status !== 'VERIFIED' && <button className="adm-btn sm" disabled={busy} onClick={() => act({ qualificationStatus: 'VERIFIED' }, 'Qualification verified; the partner was notified')}>Verify</button>}
    {truthy(offer.requires_qualification) && offer.qualification_status !== 'REJECTED' && <button className="adm-btn danger-o sm" disabled={busy || note.trim().length < 3} title="A reason is required" onClick={() => act({ qualificationStatus: 'REJECTED' }, 'Qualification rejected; the partner was notified')}>Reject</button>}
    {truthy(offer.available)
      ? <button className="adm-btn ghost sm" disabled={busy} onClick={() => act({ available: false }, 'Offer paused; the partner was notified')}>Pause</button>
      : <button className="adm-btn ghost sm" disabled={busy} onClick={() => act({ available: true }, 'Offer resumed')}>Resume</button>}
  </div>;
}

function OfferStatus({ o }) {
  return <>
    {truthy(o.bookable) ? <span className="badge green">bookable</span> : truthy(o.offer_enabled) ? <span className="badge amber">not bookable</span> : <span className="badge grey">off</span>}
    {' '}{truthy(o.requires_qualification) && <span className={`badge ${QUAL[o.qualification_status] || 'grey'}`}>{o.qualification_status.toLowerCase().replace('_', ' ')}</span>}
    {' '}{truthy(o.out_of_range) && <span className="badge red">outside range</span>}
    {' '}{!truthy(o.available) && <span className="badge grey">paused</span>}
    {' '}{o.category_active === 0 || o.category_active === false ? <span className="badge grey">category off</span> : null}
  </>;
}

/** A partner's categories and service offerings (opened from the Providers page). */
export function PartnerOfferingsSheet({ provider, can, onClose }) {
  const toast = useToast();
  const [data, setData] = useState(null);
  const load = () => adminApi.providerOfferings(provider.id).then(setData).catch((e) => toast(e.message, 'err'));
  useEffect(() => { if (provider) { setData(null); load(); } }, [provider?.id]); // eslint-disable-line
  const setCategory = async (c, status) => {
    try { await adminApi.providerCategoryStatus(provider.id, c.id, { status }); toast(`Category ${status === 'ACTIVE' ? 'activated' : 'paused'}`, 'ok'); load(); }
    catch (e) { toast(e.message, 'err'); }
  };
  return <Sheet open={!!provider} onClose={onClose} title={provider ? `Services & categories — ${provider.business_name}` : ''} wide>
    {!data ? <Spinner /> : <div className="adm-stack">
      <Card title="Categories">
        {data.categories.map((c) => <div className="list-row" key={c.id}>
          <div><b>{c.icon} {c.name}</b><small>{truthy(c.is_primary) ? 'Main category · ' : ''}{c.offers} services · source {c.source.toLowerCase().replace('_', ' ')}</small></div>
          <div className="inline">
            <span className={`badge ${c.status === 'ACTIVE' ? 'green' : 'grey'}`}>{c.status.toLowerCase()}</span>
            {can('PROVIDER_APPROVE') && !truthy(c.is_primary) && (c.status === 'ACTIVE'
              ? <button className="adm-btn ghost sm" onClick={() => setCategory(c, 'INACTIVE')}>Pause</button>
              : <button className="adm-btn sm" onClick={() => setCategory(c, 'ACTIVE')}>Activate</button>)}
          </div>
        </div>)}
      </Card>
      <Card title={`Service offerings (${data.offerings.length})`} className="flush">
        {data.offerings.length === 0 ? <p className="muted" style={{ padding: 16 }}>No services yet.</p> : <div className="table-wrap"><table className="adm-table"><thead><tr><th>Service</th><th>Partner price</th><th>Admin range</th><th>Details</th><th>Status</th><th /></tr></thead><tbody>
          {data.offerings.map((o) => <tr key={o.service_id}>
            <td><b>{o.service_name}</b><small>{o.category}</small></td>
            <td><b>{money(o.price)}</b><small>{MODEL[o.pricing_model] || o.pricing_model}{Number(o.visit_charge) > 0 ? ` · +${money(o.visit_charge)} visit` : ''}</small></td>
            <td><small>{o.min_partner_price == null ? '—' : money(o.min_partner_price)} – {o.max_partner_price == null ? '—' : money(o.max_partner_price)}</small></td>
            <td><small>{o.duration_minutes ? `${o.duration_minutes} min` : ''}{o.experience_years != null ? ` · ${o.experience_years} yrs` : ''}{truthy(o.materials_included) ? ' · materials incl.' : ''}</small>{o.notes && <small>“{o.notes}”</small>}{o.qualification_note && <small>Note: {o.qualification_note}</small>}</td>
            <td><OfferStatus o={o} /></td>
            <td><OfferActions offer={o} can={can} onDone={load} /></td>
          </tr>)}
        </tbody></table></div>}
      </Card>
    </div>}
  </Sheet>;
}

/** Pricing monitoring and the offer review queue (Admin › Partner pricing). */
export function PartnerPricingPage({ can }) {
  const toast = useToast();
  const [monitor, setMonitor] = useState(null);
  const [filter, setFilter] = useState('PENDING_QUALIFICATION');
  const [serviceId, setServiceId] = useState('');
  const [page, setPage] = useState(0);
  const [queue, setQueue] = useState(null);
  const loadMonitor = () => adminApi.pricingMonitor().then(setMonitor).catch((e) => toast(e.message, 'err'));
  const loadQueue = () => adminApi.partnerOfferings({ filter, serviceId, page, size: 25 }).then(setQueue).catch((e) => toast(e.message, 'err'));
  useEffect(() => { loadMonitor(); }, []); // eslint-disable-line
  useEffect(() => { setQueue(null); loadQueue(); }, [filter, serviceId, page]); // eslint-disable-line
  const refresh = () => { loadQueue(); loadMonitor(); };
  return <div className="adm-stack">
    <Card title="Partner pricing by service" className="flush">
      <p className="muted small" style={{ padding: '0 16px' }}>Partners set their own prices. Dialoo monitors them against the reference range and enforces policy (qualifications, availability, price exceptions) without overriding a partner's price.</p>
      {!monitor ? <Spinner /> : <div className="table-wrap"><table className="adm-table"><thead><tr><th>Service</th><th>Offers</th><th>Bookable</th><th>Partner prices (min · avg · max)</th><th>Admin range</th><th>Attention</th><th /></tr></thead><tbody>
        {monitor.map((s) => <tr key={s.id}>
          <td><b>{s.name}</b><small>{s.category}{truthy(s.is_active) ? '' : ' · inactive'}{truthy(s.requires_qualification) ? ' · verification required' : ''}</small></td>
          <td>{s.offers}<small>{s.enabled_offers || 0} on</small></td>
          <td>{s.bookable_offers}</td>
          <td>{s.min_price == null ? '—' : `${money(s.min_price)} · ${money(s.avg_price)} · ${money(s.max_price)}`}</td>
          <td><small>{s.min_partner_price == null ? '—' : money(s.min_partner_price)} – {s.max_partner_price == null ? '—' : money(s.max_partner_price)}{s.recommended_partner_price != null ? ` · ref ${money(s.recommended_partner_price)}` : ''}</small></td>
          <td>{Number(s.out_of_range) > 0 && <span className="badge red">{s.out_of_range} outside</span>} {Number(s.pending_qualifications) > 0 && <span className="badge amber">{s.pending_qualifications} to verify</span>}</td>
          <td><button className="adm-btn ghost sm" onClick={() => { setServiceId(String(s.id)); setFilter(''); setPage(0); }}>Offers</button></td>
        </tr>)}
      </tbody></table></div>}
    </Card>
    <Card title="Offer review" action={<div className="chips">
      {[['PENDING_QUALIFICATION', 'to verify'], ['OUT_OF_RANGE', 'outside range'], ['NOT_BOOKABLE', 'not bookable'], ['', 'all']].map(([k, label]) =>
        <button key={k || 'all'} className={filter === k ? 'on' : ''} onClick={() => { setFilter(k); setPage(0); }}>{label}</button>)}
      {serviceId && <button onClick={() => { setServiceId(''); setPage(0); }}>× service #{serviceId}</button>}
    </div>} className="flush">
      {!queue ? <Spinner /> : queue.items.length === 0 ? <Empty icon={<CircleCheck size={26} aria-hidden="true" />} title="Nothing to review" /> : <div className="table-wrap"><table className="adm-table"><thead><tr><th>Partner</th><th>Service</th><th>Price</th><th>Status</th><th>Updated</th><th /></tr></thead><tbody>
        {queue.items.map((o) => <tr key={`${o.provider_id}-${o.service_id}`}>
          <td><b>{o.business_name}</b><small>{o.public_id} · {o.provider_status.toLowerCase()}</small></td>
          <td>{o.service_name}<small>{o.category}</small></td>
          <td><b>{money(o.price)}</b><small>{MODEL[o.pricing_model] || o.pricing_model} · range {o.min_partner_price == null ? '—' : money(o.min_partner_price)}–{o.max_partner_price == null ? '—' : money(o.max_partner_price)}</small></td>
          <td><OfferStatus o={o} /></td>
          <td><small>{timeAgo(o.updated_at)}</small></td>
          <td><OfferActions offer={o} can={can} onDone={refresh} /></td>
        </tr>)}
      </tbody></table></div>}
      {queue && <Pager page={page} setPage={setPage} total={queue.total} size={25} />}
    </Card>
  </div>;
}
