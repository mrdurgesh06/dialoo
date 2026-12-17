import React, { useEffect, useState } from 'react';
import { evaluateRevenueDraft, revenueProjection } from '../../shared/revenueProjection.js';
import { adminApi } from '../../shared/api.js';

export default function RevenueConfiguration() {
  const [history,setHistory] = useState([]);
  const [open,setOpen] = useState(false);
  const [busy,setBusy] = useState(false);
  const [error,setError] = useState('');
  const load = () => adminApi.revenueConfiguration().then((data) => setHistory(data.draftHistory));
  useEffect(() => { if (open) load().catch((e) => setError(e.message)); },[open]);
  const save = async (event) => {
    event.preventDefault();
    const values = Object.fromEntries(new FormData(event.currentTarget));
    setError(''); setBusy(true);
    try {
      await adminApi.saveRevenueConfiguration({
        ...values,
        renewalEnabled:values.renewalEnabled === 'on',
        proposedEffectiveFrom:values.proposedEffectiveFrom || null,
      });
      await load();
    } catch (e) { setError(e.message); }
    finally { setBusy(false); }
  };
  return <details onToggle={(e) => setOpen(e.currentTarget.open)}>
    <summary>Future revenue configuration</summary>
    {error && <p role="alert">{error}</p>}
    {open && <form className="field" onSubmit={save}>
      <label>Proposed mode<select name="mode"><option>FREE</option><option>SUBSCRIPTION_ONLY</option><option>HYBRID</option></select></label>
      <label>Plan interval<select name="cadence"><option>MONTHLY</option><option>QUARTERLY</option><option>ANNUAL</option></select></label>
      <label>Validity (days)<input name="validityDays" type="number" min="1" max="366" defaultValue="30" required /></label>
      <label>Grace period (days)<input name="graceDays" type="number" min="0" max="90" defaultValue="0" required /></label>
      <label>Reminder before expiry (days)<input name="reminderDays" type="number" min="0" max="90" defaultValue="0" required /></label>
      <label><input name="renewalEnabled" type="checkbox" />Propose automatic renewal</label>
      <label>Commission (%)<input name="commission" type="number" min="0" max="100" step=".01" defaultValue="0" required /></label>
      <label>Premium commission reduction (percentage points)<input name="premiumReduction" type="number" min="0" max="100" step=".01" defaultValue="0" required /></label>
      <label>Proposed effective time (UTC)<input name="proposedEffectiveFrom" type="datetime-local" /></label>
      <button className="adm-btn" disabled={busy}>Save draft</button>
    </form>}
    {open && history.map((row) => {
      const dates = revenueProjection(row);
      const simulated = evaluateRevenueDraft(row, Date.now());
      return <div key={row.id}>
        <p>#{row.id} · Inactive draft · {row.mode} · {row.cadence} · {row.proposed_effective_from || 'Unscheduled'}</p>
        {simulated && <p>Simulation · {simulated.phase}{simulated.reminderEligible && " · Reminder eligible"}{simulated.renewalEligible && " · Renewal eligible"}</p>}
        {dates && <p>Illustrative UTC dates · expires {dates.expiry} · grace ends {dates.graceEnds}
          {dates.reminder && ` · reminder ${dates.reminder}`}
          {dates.renewal && ` · renewal ${dates.renewal}`}</p>}
      </div>;
    })}
  </details>;
}
