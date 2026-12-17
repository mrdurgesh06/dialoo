import React, { useEffect, useState } from 'react';
import { providerApi } from '../../shared/api.js';
import { loc, money, useT, rateLabel } from '../../shared/ui.jsx';

export default function ServicePricing() {
  const t = useT();
  const [rows, setRows] = useState(null);
  const [open, setOpen] = useState(false);
  const [error, setError] = useState('');
  useEffect(() => {
    if (!open) return undefined;
    let active = true;
    providerApi.servicePricing().then((offers) => {
      if (active) setRows(offers);
    }).catch((failure) => { if (active) setError(failure.message); });
    return () => { active = false; };
  }, [open]);

  return <details className="card" onToggle={(event) => {
    setOpen(event.currentTarget.open);
    setError('');
  }}>
    <summary>{t('My services & pricing', 'मेरी सर्विस और कीमतें')}</summary>
    {open && error && <p role="alert">{error}</p>}
    {open && rows?.length === 0 && <p>{t('No eligible services', 'कोई योग्य सर्विस उपलब्ध नहीं है')}</p>}
    {open && rows?.map((row) => <Offer key={row.id} row={row} />)}
  </details>;
}

function Offer({ row }) {
  const t = useT();
  const [locationPolicies,setLocationPolicies] = useState([]);
  const loadPolicies = () => providerApi.locationPolicies(row.id).then(setLocationPolicies).catch((error) => setMessage(error.message));
  const [history, setHistory] = useState(null);
  const loadHistory = async () => {
    try { setHistory(await providerApi.priceExceptionHistory(row.id)); }
    catch (error) { setMessage(error.message); }
  };
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  const save = async (event) => {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    setBusy(true);
    setMessage('');
    try {
      if (event.nativeEvent.submitter?.value === 'exception') {
        const reason = form.get('reason').trim();
        if (!reason) {
          setMessage(t('Enter a reason for the exception.', 'कीमत में छूट का कारण दर्ज करें।'));
          return;
        }
        const result = await providerApi.requestPriceException(row.id, { price: form.get('rate'), reason, locationPolicyId: Number(form.get('locationPolicyId')) || null });
        setMessage({
          PENDING: t('Pending review', 'समीक्षा बाकी है'),
          APPROVED: t('Approved. Save this rate to publish it.', 'स्वीकृत। कीमत लागू करने के लिए सेव करें।'),
          REJECTED: t('This exception was rejected.', 'यह अनुरोध अस्वीकृत हो गया।'),
        }[result.status]);
      } else {
        await providerApi.saveServicePricing(row.id, { price: form.get('rate'), enabled: form.has('enabled') });
        setMessage(t('Saved', 'सेव हो गया'));
      }
    } catch (error) { setMessage(error.message); }
    finally { setBusy(false); }
  };
  return <form className="field" onSubmit={save}>
    <strong>{loc(t, row)}</strong>
    {row.recommended_partner_price != null && <small>{t('Recommended', 'सुझाई गई कीमत')} {money(row.recommended_partner_price)}</small>}
    {(row.min_partner_price != null || row.max_partner_price != null) && <small>
      {t('Permitted range', 'अनुमत सीमा')} {row.min_partner_price == null ? '—' : money(row.min_partner_price)} – {row.max_partner_price == null ? '—' : money(row.max_partner_price)}
    </small>}
    <label>{t('Service price (₹)', 'सर्विस की कीमत (₹)')} {rateLabel(row, t)} <input name="rate" type="number" required min="0" step="0.01" defaultValue={row.price} disabled={busy} /></label>
    <label><input type="checkbox" name="enabled" defaultChecked={Boolean(row.enabled)} disabled={busy} /> {t('Accept bookings for this service', 'इस सर्विस के लिए बुकिंग लें')}</label>
    <button className="btn primary sm" disabled={busy}>{t('Save', 'सेव करें')}</button>
    <details onToggle={(event) => { if (event.currentTarget.open) loadPolicies(); }}>
      <summary>{t('Price exception', 'कीमत सीमा में छूट')}</summary>
      <label>{t('Policy scope', 'नीति क्षेत्र')}<select name="locationPolicyId" disabled={busy}>
        <option value="">{t('Service-wide', 'पूरी सेवा')}</option>
        {locationPolicies.map((rule) => <option key={rule.id} value={rule.id}>#{rule.id} · {rule.city_name || rule.scope}</option>)}
      </select></label>
      <label>{t('Reason', 'कारण')} <textarea name="reason" maxLength={500} disabled={busy} /></label>
      <button value="exception" className="btn ghost sm" disabled={busy}>{t('Request exception for this price', 'इस कीमत के लिए छूट माँगें')}</button>
    </details>
    <details onToggle={(event) => { if (event.currentTarget.open) loadPolicies(); }}>
      <summary>{t('Location pricing limits','स्थान के अनुसार दर सीमा')}</summary>
      {locationPolicies.map((rule) => <p key={rule.id}>#{rule.id} · {rule.city_name || t('Global','सभी क्षेत्र')} · {rule.scope} ·
        {rule.minimum_rate != null && ` ${t('Minimum','न्यूनतम')} ${money(rule.minimum_rate)}`}
        {rule.recommended_rate != null && ` ${t('Recommended','सुझाई गई')} ${money(rule.recommended_rate)}`}
        {rule.maximum_rate != null && ` ${t('Maximum','अधिकतम')} ${money(rule.maximum_rate)}`}
        {' · '}{rule.effective_from} UTC
      </p>)}
    </details>
    <details onToggle={(event) => { if (event.currentTarget.open) loadHistory(); }}>
      <summary>{t('Exception history', 'छूट अनुरोधों का इतिहास')}</summary>
      {history?.map((entry) => <p key={entry.id}>{money(entry.proposed_price)} · {{
        APPROVED:t('Approved','स्वीकृत'), REJECTED:t('Declined','अस्वीकृत'), PENDING:t('Pending','लंबित'),
      }[entry.status]} · {t('Policy','नीति')} #{entry.policy_version}
        {entry.location_policy_id && <> · {t('Location policy','स्थान नीति')} #{entry.location_policy_id}</>}
        {entry.decision_reason && <><br />{entry.decision_reason}</>}
      </p>)}
    </details>
    <small role="status">{message}</small>
  </form>;
}
