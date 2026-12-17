import { AssetGallery, useDraftAssets } from './FeatureMedia.jsx';
import React, { useState } from 'react';
import { api, customerApi } from './api.js';
import { money, useT } from './ui.jsx';

const newLine = () => ({ kind: 'LABOUR', description: '', quantity: '1', unitPrice: '', unit: '' });

export default function InspectionQuotations({ booking, partner = false, onChanged }) {
  const t = useT();
  const evidence = useDraftAssets('QUOTATION', partner, booking.id);
  const path = `/bookings/${booking.id}/inspection-quotations`;
  const [data, setData] = useState(null);
  const [lines, setLines] = useState([newLine()]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [code, setCode] = useState('');
  if (booking.snapshot_pricing_type !== 'INSPECTION_QUOTE') return null;
  const load = async () => setData(await api(path, { cache: false }));
  const run = async (fn) => {
    setBusy(true); setError('');
    try { await fn(); } catch (e) { setError(e.message); }
    finally { setBusy(false); }
  };
  const action = (id, value) => run(async () => {
    await api(`${path}/${id}/action`, { method: 'PUT', body: { action: value } });
    await load();
    onChanged?.();
  });
  const draft = (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const values = new FormData(form);
    run(async () => {
      await evidence.save((drafts) => api(path, { method: 'POST', body: {
        drafts,
        description: values.get('description'), validityHours: values.get('validity'),
        durationMinutes: values.get('duration') || null, discount: values.get('discount') || null,
        items: lines.map(({ unit, ...item }) => ({ unit, item })),
      } }));
      form.reset(); setLines([newLine()]); await load();
    });
  };
  const editable = data?.bookingStatus === 'ON_THE_WAY' && !data.quotations.some((q) => q.status === 'APPROVED');
  const status = (value) => ({
    DRAFT: t('Draft','मसौदा'), SUBMITTED: t('Submitted','भेजा गया'), APPROVED: t('Approved','स्वीकृत'),
    REJECTED: t('Rejected','अस्वीकृत'), EXPIRED: t('Expired','समाप्त'), WITHDRAWN: t('Withdrawn','वापस लिया'), SUPERSEDED: t('Replaced','बदला गया'),
  })[value];
  return <section className="card">
    <button type="button" className="btn outline sm" disabled={busy} onClick={() => run(load)}>{t('Inspection quotations','निरीक्षण कोटेशन')}</button>
    {error && <p role="alert">{error}</p>}
    {data && <>
      <p>{t('Agreed inspection payable','तय निरीक्षण राशि')} · {money(data.fee)}</p>
      <p>{data.feePolicy === 'CREDIT_ON_APPROVAL' ? t('Inspection credit applies only to an approved repair.','निरीक्षण राशि केवल स्वीकृत मरम्मत में समायोजित होगी।') : t('The inspection fee is separate from repair charges.','निरीक्षण शुल्क मरम्मत खर्च से अलग है।')}</p>
      {data.quotations.map((q) => <article key={q.id}>
        <b>#{q.revision} · {status(q.status)}</b>
        <p>{q.description}</p>
        <ul>{data.items.filter((item) => item.quotation_id === q.id).map((item) => <li key={item.line_no}>
          {item.description} · {item.quantity} {item.unit_label} × {money(item.unit_price)} = {money(item.amount)}
        </li>)}</ul>
        {q.duration_minutes && <p>{q.duration_minutes} {t('estimated min','अनुमानित मिनट')}</p>}
        <p>{t('Labour','मज़दूरी')} {money(q.labour)} · {t('Materials','सामग्री')} {money(q.materials)}</p>
        <p>{t('Discount','छूट')} {money(q.discount)} · {t('Inspection credit','निरीक्षण समायोजन')} {money(q.fee_credit)}</p>
        {Number(q.repair_tax) > 0 && <p>{t("Repair tax after credit", "समायोजन के बाद मरम्मत कर")} · {money(q.repair_tax)}</p>}
        <p><strong>{t('Total including inspection','निरीक्षण सहित कुल')} · {money(q.payable)}</strong></p>
        {q.expires_at && <p>{t('Valid until','तक मान्य')} {new Date(String(q.expires_at).replace(' ','T') + (/(Z|[+-]\d\d:\d\d)$/.test(String(q.expires_at)) ? '' : 'Z')).toLocaleString()}</p>}
        <AssetGallery assets={q.evidence || []} onRefresh={load} />
        <div className="row gap">
          {editable && partner && q.status === 'DRAFT' && <button disabled={busy} className="btn primary sm" onClick={() => action(q.id,'SUBMIT')}>{t('Submit quotation','कोटेशन भेजें')}</button>}
          {editable && partner && ['DRAFT','SUBMITTED'].includes(q.status) && <button disabled={busy} className="btn outline sm" onClick={() => action(q.id,'WITHDRAW')}>{t('Withdraw','वापस लें')}</button>}
          {editable && !partner && q.status === 'SUBMITTED' && <>
            <button disabled={busy} className="btn primary sm" onClick={() => action(q.id,'APPROVE')}>{t('Approve','स्वीकृत करें')} · {money(q.payable)}</button>
            <button disabled={busy} className="btn outline sm" onClick={() => action(q.id,'REJECT')}>{t('Reject','अस्वीकार करें')}</button>
          </>}
        </div>
      </article>)}
      {partner && editable && data.quotations.find((q) => q.submitted_at)?.status === 'REJECTED' && <form onSubmit={(e) => {
        e.preventDefault();
        run(async () => { await customerApi.setStatus(booking.id,{status:'COMPLETED',startCode:code}); await load(); onChanged?.(); });
      }}>
        <label>{t('Customer code','ग्राहक कोड')}<input required pattern="[0-9]{4}" inputMode="numeric" value={code} onChange={(e) => setCode(e.target.value)} /></label>
        <button disabled={busy} className="btn primary sm">{t('Complete inspection only','केवल निरीक्षण पूरा करें')}</button>
      </form>}
      {partner && editable && <form className="field" onSubmit={draft}>
        <label>{t('Proposed work','प्रस्तावित काम')}<input name="description" required maxLength={500} /></label>
        <label>{t('Estimated minutes','अनुमानित मिनट')}<input name="duration" type="number" min="1" max="10080" /></label>
        <label>{t('Valid for hours','मान्यता अवधि (घंटे)')}<input name="validity" type="number" min="1" max="168" defaultValue="24" required /></label>
        <label>{t('Discount (₹)','छूट (₹)')}<input name="discount" type="number" min="0" step=".01" /></label>
        {lines.map((line,index) => <fieldset key={index} disabled={busy}>
          <select aria-label={t('Item type','मद का प्रकार')} value={line.kind} onChange={(e) => setLines(lines.map((row,i) => i === index ? { ...row,kind:e.target.value } : row))}>
            <option value="LABOUR">{t('Labour','मज़दूरी')}</option><option value="MATERIAL">{t('Materials','सामग्री')}</option>
          </select>
          {Object.entries({ description:t('Item','मद'), unit:t('Unit','इकाई'), quantity:t('Quantity','मात्रा'), unitPrice:t('Unit price','इकाई मूल्य') }).map(([key,label]) => <label key={key}>{label}
            <input required maxLength={key === 'unit' ? 40 : 150} value={line[key]} onChange={(e) => setLines(lines.map((row,i) => i === index ? { ...row,[key]:e.target.value } : row))} />
          </label>)}
        </fieldset>)}
        {evidence.picker}
        <div className="row gap">
          <button type="button" disabled={busy || lines.length >= 20} className="btn outline sm" onClick={() => setLines([...lines,newLine()])}>{t('Add item','मद जोड़ें')}</button>
          <button type="button" disabled={busy || lines.length < 2} className="btn outline sm" onClick={() => setLines(lines.slice(0,-1))}>{t('Remove last item','अंतिम मद हटाएँ')}</button>
          <button disabled={busy} className="btn primary sm">{t('Save new draft','नया मसौदा सहेजें')}</button>
        </div>
      </form>}
    </>}
  </section>;
}
