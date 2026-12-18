import { AssetGallery, useDraftAssets } from './FeatureMedia.jsx';
import React, { useState } from 'react';
import { api } from './api.js';
import { dateTime, money, useT } from './ui.jsx';

const emptyLine = { kind: 'LABOUR', description: '', quantity: '1', unitPrice: '' };

export default function AdditionalWork({ booking, partner, onChanged }) {
  const t = useT();
  const evidence = useDraftAssets('ADDITIONAL_WORK', partner, booking.id);
  const path = `/bookings/${booking.id}/additional-work`;
  const [details, setDetails] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [lines, setLines] = useState([{ ...emptyLine }]);
  const [requestKey, setRequestKey] = useState(null);
  const [reducing, setReducing] = useState(false);
  const [meteredRequest, setMeteredRequest] = useState(false);

  const load = async () => setDetails(await api(path, { cache: false }));
  const run = async (action) => {
    setBusy(true); setError('');
    try { await action(); } catch (failure) { setError(failure.message); }
    finally { setBusy(false); }
  };
  const submit = (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const values = new FormData(form);
    run(async () => {
      const key = requestKey ?? crypto.randomUUID();
      setRequestKey(key);
      await evidence.save((drafts) => api(path, { method: 'POST', body: {
        drafts,
        requestKey: key, description: values.get('description'), reason: values.get('reason'), items: meteredRequest || reducing ? [] : lines.map((line) => metered ? { ...line, kind:'MATERIAL' } : line),
        reduction: reducing ? values.get('reduction') : null,
        reductionComponent: reducing ? values.get('reductionComponent') : null,
        additionalTravel: !reducing ? values.get('additionalTravel') || null : null,
        extraMinutes: !reducing && meteredRequest && hourly ? values.get('extra') : null,
        extraQuantity: !reducing && meteredRequest && !hourly ? values.get('extra') : null,
      } }));
      setRequestKey(null);
      form.reset();
      setLines([{ ...emptyLine }]);
      await load();
    });
  };
  const review = (id, approved) => run(async () => {
    await api(`${path}/${id}/decision`, { method: 'PUT', body: { approved } });
    await load();
    onChanged?.();
  });

  const receipt = details?.receipt;
  const hourly = receipt?.pricing_type === 'HOURLY';
  const metered = hourly || receipt?.pricing_type === 'UNIT_BASED';
  const paymentMethod = { CASH:t('Cash','नकद'), UPI:'UPI', BANK_TRANSFER:t('Bank transfer','बैंक ट्रांसफ़र'),
    OTHER:t('Other','अन्य') }[receipt?.recorded_payment_method];
  const download = (html = false) => {
    const rows = [
      [t('Service receipt','सर्विस रसीद'), receipt.booking_code], [t('Partner','पार्टनर'), receipt.partner_name],
      [t('Customer','ग्राहक'), receipt.customer_name], [t('Service','सर्विस'), receipt.service_name],
      [t('Completed','पूरा हुआ'), receipt.completed_at],
      [t('Original price','मूल कीमत'), details.originalTotal == null ? null : money(details.originalTotal)],
      [t('Inspection fee','निरीक्षण शुल्क'), receipt.inspection_fee == null ? null : money(receipt.inspection_fee)],
      [t('Inspection credit','निरीक्षण समायोजन'), receipt.inspection_fee_credit == null ? null : money(receipt.inspection_fee_credit)],
      [t('Quotation discount','कोटेशन छूट'), receipt.quotation_discount == null ? null : money(receipt.quotation_discount)],
      ...(details.approvedQuotationItems ?? []).map((line) => [line.description,`${line.quantity} ${line.unit_label} × ${money(line.unit_price)} = ${money(line.amount)}`]),
      ...details.revisions.filter((row) => row.status === 'APPROVED').flatMap((row) => details.items.filter((item) => item.work_id === row.id).map((line) =>
        [`${row.description} / ${line.description}`,`${line.quantity} × ${money(line.unit_price)} = ${money(line.amount)}`])),
      [t('Repair tax after credit','समायोजन के बाद मरम्मत कर'), receipt.quotation_tax == null ? null : money(receipt.quotation_tax)],
      [t('Final travel','अंतिम यात्रा शुल्क'), receipt.invoice_travel == null ? null : money(receipt.invoice_travel)],
      [t('Final tax','अंतिम कर'), receipt.invoice_tax == null ? null : money(receipt.invoice_tax)],
      [t('Payable','देय राशि'),money(details.finalAmount ?? details.authorizedTotal)],
      [t('Payment method','भुगतान का तरीका'),paymentMethod],
      [t('Payment recording','भुगतान दर्ज स्थिति'), details.paymentVerification === 'PARTNER_RECORDED' ?
        t('Payment recorded by Partner','पार्टनर ने भुगतान दर्ज किया') : null],
    ];
    const contents = rows.filter(([,value]) => value != null).map(([key,value]) => `${key} — ${value}`).join('\n');
    const documentCopy = document.implementation.createHTMLDocument('Dialoo service receipt');
    if (html) {
      documentCopy.documentElement.lang = 'en';
      const title = documentCopy.createElement('h1');
      title.textContent = 'Dialoo · ' + t('Service receipt','सर्विस रसीद');
      documentCopy.body.append(title);
      const style = documentCopy.createElement('style');
      style.textContent = 'body{font:16px system-ui;color:#14283e;max-width:760px;margin:36px auto;padding:0 20px}h1{border-bottom:2px solid #2659c7;padding-bottom:16px}table{border-collapse:collapse;width:100%}td,th{padding:10px;text-align:left;border-bottom:1px solid #dae2ea}tr{break-inside:avoid}';
      documentCopy.head.append(style);
      const table = documentCopy.createElement('table');
      for (const [key,value] of rows) {
        if (value == null) continue;
        const row = table.insertRow();
        row.insertCell().textContent = key;
        row.insertCell().textContent = value;
      }
      documentCopy.body.append(table);
    }
    const url = URL.createObjectURL(new Blob([html ? '<!doctype html>' + documentCopy.documentElement.outerHTML : contents],
      { type:html ? 'text/html;charset=utf-8' : 'text/plain;charset=utf-8' }));
    const link = document.createElement('a');
    link.href = url; link.download = `${receipt.booking_code}-receipt.${html ? 'html' : 'txt'}`; link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  };
  return <section className="card">
    <button className="btn outline sm" type="button" disabled={busy} onClick={() => run(load)}>
      {t('Additional work & bill', 'अतिरिक्त काम और बिल')}
    </button>
    {error && <p role="alert">{error}</p>}
    {details && <>
      {receipt && <dl>
        <dt>{t('Booking', 'बुकिंग')}</dt><dd>{receipt.booking_code}</dd>
        <dt>{t('Partner', 'पार्टनर')}</dt><dd>{receipt.partner_name}</dd>
        {receipt.customer_name && <><dt>{t('Customer', 'ग्राहक')}</dt><dd>{receipt.customer_name}</dd></>}
        {receipt.service_name && <><dt>{t('Service', 'सर्विस')}</dt><dd>{receipt.service_name}</dd></>}
        {receipt.completed_at && <><dt>{t('Completed', 'पूरा हुआ')}</dt><dd>{dateTime(receipt.completed_at)}</dd></>}
        {receipt.pricing_type === 'HOURLY' && <><dt>{t('Hourly basis', 'प्रति घंटे का आधार')}</dt><dd>{money(receipt.unit_rate)} {t('/ hour', '/ घंटा')} · {receipt.billable_minutes} {t('min', 'मिनट')}</dd></>}
        {receipt.pricing_type === 'UNIT_BASED' && <><dt>{t('Unit basis', 'इकाई का आधार')}</dt><dd>{money(receipt.unit_rate)} / {receipt.unit_label} × {receipt.billable_units}</dd></>}
        {receipt.pricing_type === 'FIXED_PRICE' && <><dt>{t('Pricing basis', 'बिलिंग का आधार')}</dt><dd>{t('Fixed price', 'तय कीमत')}</dd></>}
        {[
          [receipt.inspection_fee == null ? 'original_labour' : 'inspection_fee', receipt.inspection_fee == null ? t('Original labour','मूल मज़दूरी') : t('Inspection fee','निरीक्षण शुल्क')],
          ['inspection_fee_credit', t('Inspection credit','निरीक्षण समायोजन')], ['quotation_discount', t('Quotation discount','कोटेशन छूट')], ['original_travel', t('Travel', 'यात्रा शुल्क')],
          ['original_discount', t('Discount', 'छूट')], ['original_tax', t('Tax recorded', 'दर्ज कर')],
          ['invoice_travel', t('Final travel', 'अंतिम यात्रा शुल्क')], ['invoice_labour', t('Final labour', 'अंतिम मज़दूरी')], ['invoice_material', t('Final materials', 'अंतिम सामग्री')],
        ].filter(([key]) => receipt[key] != null).map(([key, label]) =>
          <React.Fragment key={key}><dt>{label}</dt><dd>{money(receipt[key])}</dd></React.Fragment>)}
      </dl>}
      {details.originalTotal != null && <p>{t('Original price', 'मूल कीमत')} · {money(details.originalTotal)}</p>}
      <p>{t('Payable', 'देय राशि')} · {money(details.finalAmount ?? details.authorizedTotal)}</p>
      {details.paymentVerification === 'PARTNER_RECORDED' && <p>{t('Payment recorded by Partner', 'पार्टनर ने भुगतान दर्ज किया')}</p>}
      {paymentMethod && <p>{t('Payment method','भुगतान का तरीका')} · {paymentMethod}</p>}
      {details.approvedQuotationItems?.length > 0 && <section><b>{t('Approved quotation','स्वीकृत कोटेशन')}</b><ul>
        {details.approvedQuotationItems.map((line) => <li key={line.line_no}>{line.description} · {line.quantity} {line.unit_label} × {money(line.unit_price)} = {money(line.amount)}</li>)}
      </ul></section>}
      {receipt?.completed_at && <button className="btn outline sm" onClick={() => download()}>{t('Download service receipt','सर्विस रसीद डाउनलोड करें')}</button>}
      {receipt?.completed_at && <button className="btn outline sm" onClick={() => download(true)}>{t('Download printable receipt','प्रिंट करने योग्य रसीद डाउनलोड करें')}</button>}
      {details.revisions.map((revision) => <article key={revision.id}>
        <b>{revision.description} · {money(revision.amount)}</b>
        <p>{revision.reason} · {{
          PENDING: t('Pending', 'लंबित'), APPROVED: t('Approved', 'स्वीकृत'), REJECTED: t('Rejected', 'अस्वीकृत'), EXPIRED: t('Closed at completion', 'बुकिंग पूरी होने पर बंद'),
        }[revision.status]}</p>
        {revision.reduction_component && <p>{t('Original charge','मूल शुल्क')}: {revision.reduction_component === 'TRAVEL' ? t('Travel','यात्रा') : t('Service','सेवा')}</p>}
        {revision.additional_billable_minutes != null && <p>{revision.additional_billable_minutes} {t('billable min','देय मिनट')} · {money(revision.agreed_metered_rate)} {t('/ hour','/ घंटा')}</p>}
        {revision.additional_billable_units != null && <p>{revision.additional_billable_units} {revision.agreed_metered_unit} · {money(revision.agreed_metered_rate)} / {revision.agreed_metered_unit}</p>}
        <ul>{details.items.filter((item) => item.work_id === revision.id).map((item) =>
          <li key={item.line_no}>{item.kind === 'DISCOUNT' ? t('Reduction','राशि में कमी') : item.kind === 'TRAVEL' ? t('Travel','यात्रा') : item.kind === 'MATERIAL' ? t('Materials', 'सामग्री') : t('Labour', 'मज़दूरी')} · {item.description} · {item.quantity} × {money(item.unit_price)} = {money(item.amount)}</li>
        )}</ul>
        {Number(revision.approved_tax_delta ?? revision.proposed_tax_delta ?? 0) !== 0 &&
          <p>{t('Tax adjustment','कर समायोजन')} · {money(revision.approved_tax_delta ?? revision.proposed_tax_delta)}</p>}
        <AssetGallery assets={revision.evidence || []} onRefresh={load} />
        {!partner && booking.status === 'IN_PROGRESS' && revision.status === 'PENDING' && <div className="row gap">
          <button className="btn primary sm" disabled={busy} onClick={() => review(revision.id, true)}>{t('Approve', 'स्वीकृत करें')} · {money(Number(revision.amount) + Number(revision.proposed_tax_delta ?? 0))}</button>
          <button className="btn outline sm" disabled={busy} onClick={() => review(revision.id, false)}>{t('Reject', 'अस्वीकार करें')}</button>
        </div>}
      </article>)}
      {partner && booking.status === 'IN_PROGRESS' && details.originalTotal != null && <form onSubmit={submit} className="field">
        <label>{t('Additional work description', 'अतिरिक्त काम का विवरण')}<input name="description" required maxLength={300} /></label>
        <label>{t('Reason', 'कारण')}<input name="reason" required maxLength={300} /></label>
        <label><input type="checkbox" checked={reducing} onChange={(e) => setReducing(e.target.checked)} />{t('Request a price reduction','राशि में कमी का अनुरोध')}</label>
        {reducing && <label>{t('Original charge', 'मूल शुल्क')}<select name="reductionComponent"><option value="SERVICE">{t('Service','सेवा')}</option><option value="TRAVEL" disabled={Number(receipt.original_travel) <= 0}>{t('Travel','यात्रा')}</option></select></label>}
        {!reducing && Number(receipt.travel_limit) > 0 && <label>{t('Additional travel (₹)', 'अतिरिक्त यात्रा (₹)')}<input name="additionalTravel" type="number" min="0.01" max={receipt.travel_limit} step="0.01" /></label>}
        {reducing && <label>{details.receipt?.tax_percent ? t('Reduction before tax (₹)','कर से पहले कमी (₹)') : t('Reduction (₹)','कमी (₹)')}<input name="reduction" type="number" min="0.01" step="0.01" required /></label>}
        {!reducing && metered && (!hourly || receipt.billing_increment_minutes != null) && <label>
          <input type="checkbox" checked={meteredRequest} onChange={(e) => setMeteredRequest(e.target.checked)} />
          {hourly ? t('Request additional billable time','अतिरिक्त देय समय माँगें') : t('Request additional units','अतिरिक्त इकाइयाँ माँगें')}
        </label>}
        {!reducing && meteredRequest && <label>{hourly ? t('Extra minutes','अतिरिक्त मिनट') : t('Extra quantity','अतिरिक्त मात्रा')}
          <input name="extra" type="number" min={hourly ? 1 : .01} step={hourly ? 1 : .01} required />
        </label>}
        {!reducing && !meteredRequest && lines.map((line, index) => <fieldset key={index} disabled={busy}>
          {Object.entries(line).filter(([field]) => !metered || field !== 'kind').map(([field, value]) => {
            const update = (e) => setLines((current) => current.map((row, i) =>
              index === i ? { ...row, [field]: e.target.value } : row));
            const label = { kind: t('Type', 'प्रकार'), description: t('Item', 'मद'),
              quantity: t('Quantity', 'मात्रा'), unitPrice: t('Unit price (₹)', 'इकाई कीमत (₹)') }[field];
            return <label key={field}>{label}{field === 'kind'
              ? <select value={value} onChange={update}><option value="LABOUR">{t('Labour', 'मज़दूरी')}</option><option value="MATERIAL">{t('Materials', 'सामग्री')}</option></select>
              : <input required value={value} onChange={update} type={field === 'description' ? 'text' : 'number'}
                  maxLength={150} min={field !== 'description' ? '0.01' : undefined} step={field !== 'description' ? '0.01' : undefined} />}</label>;
          })}
          {(lines.length > 1 || Number(receipt.travel_limit) > 0) && <button type="button" className="btn outline sm" onClick={() => setLines(lines.filter((_, i) => i !== index))}>{t('Remove', 'हटाएँ')}</button>}
        </fieldset>)}
        {evidence.picker}
        <div className="row gap">
          <button type="button" className="btn outline sm" disabled={busy || reducing || meteredRequest || lines.length >= 20} onClick={() => setLines([...lines, { ...emptyLine }])}>{t('Add item', 'मद जोड़ें')}</button>
          <button className="btn primary sm" disabled={busy}>{t('Request approval', 'स्वीकृति माँगें')}</button>
        </div>
      </form>}
    </>}
  </section>;
}
