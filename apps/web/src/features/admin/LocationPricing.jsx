import React, { useEffect, useState } from 'react';
import { adminApi, catalogApi } from '../../shared/api.js';
import { money } from '../../shared/ui.jsx';

export default function LocationPricing({ serviceId }) {
  const [scope,setScope] = useState('GLOBAL');
  const [open,setOpen] = useState(false);
  const [rows,setRows] = useState([]);
  const [cities,setCities] = useState([]);
  const [error,setError] = useState('');
  const [busy,setBusy] = useState(false);
  useEffect(() => {
    if (!open) return;
    let live = true;
    Promise.all([adminApi.locationPolicies(serviceId),catalogApi.cities()]).then(([policies,cityRows]) => {
      if (live) { setRows(policies); setCities(cityRows); }
    }).catch((e) => { if (live) setError(e.message); });
    return () => { live = false; };
  }, [serviceId,open]);
  const save = async (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const data = Object.fromEntries(new FormData(form));
    const body = Object.fromEntries(Object.entries(data).map(([key,value]) => [key,value === '' ? null : value]));
    body.materialsIncluded = data.materialsIncluded === 'on';
    setBusy(true); setError('');
    try {
      await adminApi.addLocationPolicy(serviceId,body);
      setRows(await adminApi.locationPolicies(serviceId));
    } catch (e) { setError(e.message); }
    finally { setBusy(false); }
  };
  return <details onToggle={(event) => setOpen(event.currentTarget.open)}>
    <summary>Location pricing and disclosed charges</summary>
    {error && <p role="alert">{error}</p>}
    {open && <form onSubmit={save} className="field">
      <label>Scope<select name="scope" value={scope} onChange={(event) => setScope(event.target.value)}>
        {['GLOBAL','STATE','DISTRICT','CITY','AREA'].map((value) => <option key={value}>{value}</option>)}
      </select></label>
      {scope !== 'GLOBAL' && <label>Active city anchor<select name="cityId" required defaultValue="">
        <option value="">Select city</option>
        {cities.map((city) => <option key={city.id} value={city.id}>{city.name} · {city.district}</option>)}
      </select></label>}
      {scope === 'AREA' && <div className="adm-grid">
        <label>Centre latitude<input name="latitude" type="number" step=".000001" min="-90" max="90" required /></label>
        <label>Centre longitude<input name="longitude" type="number" step=".000001" min="-180" max="180" required /></label>
        <label>Radius (km)<input name="radiusKm" type="number" step=".01" min=".1" max="60" required /></label>
      </div>}
      {Object.entries({ minimum:'Minimum rate',recommended:'Recommended rate',maximum:'Maximum rate',travel:'Travel charge' }).map(([key,label]) =>
        <label key={key}>{label} (₹)<input name={key} type="number" step=".01" min="0" required={key === 'travel'} defaultValue={key === 'travel' ? 0 : undefined} /></label>)}
      <label><input name="materialsIncluded" type="checkbox" />Materials included in quoted price</label>
      {Object.entries({ includedEn:'Included (English)',includedHi:'Included (Hindi)',excludedEn:'Excluded (English)',excludedHi:'Excluded (Hindi)' }).map(([key,label]) =>
        <label key={key}>{label}<textarea name={key} maxLength={500} /></label>)}
      <label>Tax treatment<select name="taxMode"><option>NONE</option><option>INCLUSIVE</option><option>EXCLUSIVE</option></select></label>
      <label>Configured rate (%)<input name="taxPercent" type="number" step=".01" min=".01" max="100" /></label>
      <label>Effective from (UTC)<input name="effectiveFrom" type="datetime-local" required /></label>
      <label>Effective until (UTC)<input name="effectiveUntil" type="datetime-local" /></label>
      <button className="adm-btn" disabled={busy}>Save policy version</button>
    </form>}
    {open && rows.map((row) => <p key={row.id}>#{row.id} · {row.scope} {row.city_name} · {row.effective_from} UTC · Travel {money(row.travel_charge)}</p>)}
  </details>;
}
