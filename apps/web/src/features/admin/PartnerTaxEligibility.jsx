import React, { useState } from 'react';
import { adminApi } from '../../shared/api.js';

export default function PartnerTaxEligibility({ providerId }) {
  const [rows,setRows] = useState([]);
  const [error,setError] = useState('');
  const [busy,setBusy] = useState(false);
  const load = () => adminApi.taxEligibility(providerId).then(setRows).catch((failure) => setError(failure.message));
  const save = async (event) => {
    event.preventDefault();
    setBusy(true);setError('');
    const form = Object.fromEntries(new FormData(event.currentTarget));
    try {
      await adminApi.saveTaxEligibility(providerId,{ ...form, eligible:form.eligible === 'true',effectiveUntil:form.effectiveUntil || null });
      await load();
    } catch (failure) { setError(failure.message); }
    finally { setBusy(false); }
  };
  return <details onToggle={(event) => { if (event.currentTarget.open) load(); }}>
    <summary>Tax eligibility</summary>
    {error && <p role="alert">{error}</p>}
    <form className="field" onSubmit={save}>
      <label>Eligibility<select name="eligible"><option value="false">Ineligible</option><option value="true">Verified eligible</option></select></label>
      <label>Internal verification reference<input name="verificationReference" maxLength="120" required /></label>
      <label>Effective from (UTC)<input name="effectiveFrom" type="datetime-local" required /></label>
      <label>Effective until (UTC)<input name="effectiveUntil" type="datetime-local" /></label>
      <button className="adm-btn sm" disabled={busy}>Record version</button>
    </form>
    {rows.map((row) => <p key={row.id}>#{row.id} · {row.eligible ? 'Eligible' : 'Ineligible'} · {row.effective_from} UTC</p>)}
  </details>;
}
