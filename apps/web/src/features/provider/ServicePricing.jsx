import React, { useEffect, useMemo, useState } from 'react';
import { Plus, Search, ShieldCheck, Star, Trash2 } from 'lucide-react';
import { providerApi } from '../../shared/api.js';
import { Sheet, Spinner, loc, money, useT, useToast } from '../../shared/ui.jsx';
import { OfferFields } from '../partner/PartnerOnboarding.jsx';
import { MAX_CATEGORIES, MODEL_LABELS, offerProblems } from '../partner/onboardingRules.js';
import '../partner/onboarding.css';

const truthy = (v) => v === true || v === 1 || v === '1';

/** The offer form's values from a GET /provider/service-pricing row. */
export function offerFromRow(row) {
  const blank = (v) => (v === null || v === undefined ? '' : String(v));
  return {
    pricingModel: row.pricing_model || row.allowed_pricing_models?.[0] || 'FIXED',
    price: blank(row.price), visitCharge: blank(row.visit_charge ?? 0), durationMinutes: blank(row.duration_minutes),
    materialsIncluded: truthy(row.materials_included), experienceYears: blank(row.experience_years), notes: row.notes || '',
    enabled: truthy(row.listed) ? truthy(row.enabled) : true, available: row.available === undefined ? true : truthy(row.available),
  };
}

/** Why a switched-on service is not bookable, as [english, hindi], or null. */
export function blockedReason(row) {
  if (!truthy(row.listed) || !truthy(row.enabled) || truthy(row.bookable)) return null;
  if (!truthy(row.available)) return ['Paused', 'रुकी हुई'];
  if (row.provider_status && row.provider_status !== 'APPROVED') return ['Live after approval', 'अप्रूवल के बाद लाइव'];
  if (truthy(row.requires_qualification) && row.qualification_status !== 'VERIFIED') {
    return row.qualification_status === 'REJECTED' ? ['Qualification not accepted', 'योग्यता स्वीकार नहीं हुई'] : ['Awaiting verification', 'सत्यापन बाकी'];
  }
  const p = Number(row.price);
  if ((row.min_partner_price != null && p < Number(row.min_partner_price)) || (row.max_partner_price != null && p > Number(row.max_partner_price))) return ['Outside allowed range', 'अनुमत सीमा से बाहर'];
  return ['Not bookable yet', 'अभी बुक नहीं हो सकती'];
}

/** "My Services & Pricing": the partner's services, every service they can add, and their categories. */
export default function ServicePricing() {
  const t = useT(); const toast = useToast();
  const [rows, setRows] = useState(null);
  const [error, setError] = useState('');
  const [tab, setTab] = useState('active');
  const [category, setCategory] = useState('');
  const [q, setQ] = useState('');
  const [editing, setEditing] = useState(null);
  const [managing, setManaging] = useState(false);
  const load = () => providerApi.servicePricing().then((r) => { setRows(r); setError(''); }).catch((failure) => setError(failure.message));
  useEffect(() => { load(); }, []);

  const groups = useMemo(() => {
    const all = rows || [];
    return {
      active: all.filter((r) => truthy(r.listed) && truthy(r.enabled) && truthy(r.available)),
      inactive: all.filter((r) => truthy(r.listed) && !(truthy(r.enabled) && truthy(r.available))),
      available: all.filter((r) => !truthy(r.listed)),
    };
  }, [rows]);
  const categories = useMemo(() => {
    const map = new Map(); (rows || []).forEach((r) => map.set(r.category_id, r)); return [...map.values()];
  }, [rows]);
  const shown = groups[tab].filter((r) => (!category || String(r.category_id) === category)
    && (!q || `${r.name} ${r.name_hi || ''}`.toLowerCase().includes(q.toLowerCase())));

  const remove = async (row) => {
    if (!window.confirm(t(`Remove ${row.name} from your services? Bookings already made are not affected.`, `${row.name_hi || row.name} को अपनी सेवाओं से हटाएँ? पहले की बुकिंग पर असर नहीं होगा।`))) return;
    try { await providerApi.removeServicePricing(row.id); toast(t('Service removed', 'सेवा हटाई गई'), 'ok'); load(); }
    catch (failure) { toast(failure.message, 'err'); }
  };

  return <section className="card" aria-labelledby="mysvc-title">
    <div className="mysvc-head">
      <h2 id="mysvc-title">{t('My services & pricing', 'मेरी सर्विस और कीमतें')}</h2>
      <button type="button" className="btn outline sm" onClick={() => setManaging(true)}>{t('My categories', 'मेरी श्रेणियाँ')}</button>
    </div>
    {error && <p className="error" role="alert">{error}</p>}
    {!rows && !error && <Spinner />}
    {rows && <>
      <div className="mysvc-tabs" role="tablist">
        {[['active', t('Active', 'सक्रिय')], ['inactive', t('Inactive', 'बंद')], ['available', t('Add from catalogue', 'कैटलॉग से जोड़ें')]].map(([k, label]) =>
          <button key={k} type="button" role="tab" aria-selected={tab === k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>{label} · {groups[k].length}</button>)}
      </div>
      <div className="mysvc-tools">
        <label className="onb-search"><Search size={16} aria-hidden="true" /><span className="sr-only">{t('Search services', 'सेवा खोजें')}</span>
          <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('Search services', 'सेवा खोजें')} /></label>
        <select aria-label={t('Category', 'श्रेणी')} value={category} onChange={(e) => setCategory(e.target.value)}>
          <option value="">{t('All categories', 'सभी श्रेणियाँ')}</option>
          {categories.map((c) => <option key={c.category_id} value={c.category_id}>{loc(t, c, 'category')}</option>)}
        </select>
      </div>
      <div className="mysvc-list">
        {shown.length === 0 && <p className="muted">{tab === 'available' ? t('You already offer every service in your categories. Add a category to see more.', 'आप अपनी श्रेणियों की सभी सेवाएँ दे रहे हैं। और देखने के लिए श्रेणी जोड़ें।') : t('No services here.', 'यहाँ कोई सेवा नहीं है।')}</p>}
        {shown.map((row) => <ServiceRow key={row.id} row={row} onEdit={() => setEditing(row)} onRemove={() => remove(row)} />)}
      </div>
    </>}
    <Sheet open={!!editing} onClose={() => setEditing(null)} title={editing ? loc(t, editing) : ''} wide>
      {editing && <OfferEditor row={editing} onSaved={() => { setEditing(null); load(); }} />}
    </Sheet>
    <Sheet open={managing} onClose={() => setManaging(false)} title={t('My categories', 'मेरी श्रेणियाँ')}>
      {managing && <CategoryManager onSaved={() => { setManaging(false); load(); }} />}
    </Sheet>
  </section>;
}

function ServiceRow({ row, onEdit, onRemove }) {
  const t = useT();
  const listed = truthy(row.listed);
  const blocked = blockedReason(row);
  return <article className="mysvc-row">
    <div className="info">
      <b>{loc(t, row)}</b>
      <span className="muted small">{loc(t, row, 'category')}</span>
      <span className="mysvc-pills">
        {listed && <span className="pill blue">{t(...(MODEL_LABELS[row.pricing_model] || ['', '']))}</span>}
        {listed && truthy(row.bookable) && <span className="pill green">{t('Bookable', 'बुक हो सकती है')}</span>}
        {blocked && <span className="pill amber">{t(...blocked)}</span>}
        {truthy(row.requires_qualification) && <span className={`pill ${row.qualification_status === 'VERIFIED' ? 'green' : row.qualification_status === 'REJECTED' ? 'red' : 'amber'}`}><ShieldCheck size={11} aria-hidden="true" /> {
          { VERIFIED: t('Verified', 'सत्यापित'), REJECTED: t('Not accepted', 'अस्वीकृत'), PENDING: t('Verification needed', 'सत्यापन ज़रूरी'), NOT_REQUIRED: t('Verification needed', 'सत्यापन ज़रूरी') }[row.qualification_status]}</span>}
        {listed && row.experience_years != null && <span className="pill">{row.experience_years} {t('yrs', 'साल')}</span>}
      </span>
      {row.qualification_status === 'REJECTED' && row.qualification_note && <small className="error">{row.qualification_note}</small>}
    </div>
    <div className="price">
      {listed ? <><b>{money(row.price)}</b>{Number(row.visit_charge) > 0 && <small className="muted">+ {money(row.visit_charge)} {t('visit', 'विज़िट')}</small>}</>
        : row.recommended_partner_price != null && <small className="muted">{t('Reference', 'संदर्भ')} {money(row.recommended_partner_price)}</small>}
    </div>
    <div className="row gap">
      {listed ? <>
        <button type="button" className="btn outline sm" onClick={onEdit}>{t('Edit', 'बदलें')}</button>
        <button type="button" className="btn ghost sm" onClick={onRemove} aria-label={`${t('Remove', 'हटाएँ')} ${loc(t, row)}`}><Trash2 size={15} aria-hidden="true" /></button>
      </> : <button type="button" className="btn primary sm" onClick={onEdit}><Plus size={15} aria-hidden="true" /> {t('Add', 'जोड़ें')}</button>}
    </div>
  </article>;
}

function OfferEditor({ row, onSaved }) {
  const t = useT(); const toast = useToast();
  const [offer, setOffer] = useState(() => offerFromRow(row));
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const problems = offerProblems(row, offer);
  // Outside the range is allowed to save switched off, and can go live with an approved exception.
  const blocking = problems.filter((p) => !(p[0] === 'price' && /allowed price/.test(p[1])));
  const save = async (event) => {
    event.preventDefault();
    if (blocking.length) { setMessage(t(blocking[0][1], blocking[0][2])); return; }
    setBusy(true); setMessage('');
    const blank = (v) => v === '' || v === null || v === undefined;
    try {
      const r = await providerApi.saveServicePricing(row.id, {
        price: Number(offer.price), enabled: offer.enabled !== false, pricingModel: offer.pricingModel,
        visitCharge: offer.pricingModel === 'INSPECTION' || offer.pricingModel === 'CUSTOM_QUOTE' ? 0 : Number(offer.visitCharge || 0),
        durationMinutes: blank(offer.durationMinutes) ? null : Number(offer.durationMinutes), materialsIncluded: !!offer.materialsIncluded,
        notes: offer.notes || '', experienceYears: blank(offer.experienceYears) ? null : Number(offer.experienceYears), available: offer.available !== false,
      });
      toast(r.bookable ? t('Saved. Customers can book this service.', 'सेव हुआ। ग्राहक यह सेवा बुक कर सकते हैं।') : t('Saved', 'सेव हो गया'), 'ok');
      onSaved();
    } catch (failure) { setMessage(failure.message); } finally { setBusy(false); }
  };
  return <form onSubmit={save}>
    <OfferFields service={row} offer={offer} idPrefix={`svc-${row.id}`} onChange={(c) => setOffer((o) => ({ ...o, ...c }))} />
    {truthy(row.listed) && <label className="check"><input type="checkbox" checked={offer.available !== false} onChange={(e) => setOffer((o) => ({ ...o, available: e.target.checked }))} /> {t('I am available for this service now', 'मैं अभी इस सेवा के लिए उपलब्ध हूँ')}</label>}
    {truthy(row.requires_qualification) && row.qualification_status !== 'VERIFIED' && <p className="small onb-range"><ShieldCheck size={13} aria-hidden="true" /> {t('Customers can book this service after the Dialoo team verifies your qualification.', 'Dialoo टीम के आपकी योग्यता जाँचने के बाद ग्राहक यह सेवा बुक कर सकेंगे।')}</p>}
    {message && <p className="error" role="alert">{message}</p>}
    <button className="btn primary block" disabled={busy}>{busy ? t('Saving…', 'सेव हो रहा है…') : t('Save', 'सेव करें')}</button>
    {truthy(row.listed) && <PriceException row={row} price={offer.price} />}
  </form>;
}

/** Asking the Admin to allow a price outside the permitted range, plus the location limits and request history. */
function PriceException({ row, price }) {
  const t = useT();
  const [policies, setPolicies] = useState([]);
  const [history, setHistory] = useState(null);
  const [reason, setReason] = useState('');
  const [policyId, setPolicyId] = useState('');
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);
  const loadPolicies = () => providerApi.locationPolicies(row.id).then(setPolicies).catch((e) => setMessage(e.message));
  const loadHistory = () => providerApi.priceExceptionHistory(row.id).then(setHistory).catch((e) => setMessage(e.message));
  const request = async () => {
    if (!reason.trim()) { setMessage(t('Enter a reason for the exception.', 'कीमत में छूट का कारण दर्ज करें।')); return; }
    setBusy(true); setMessage('');
    try {
      const result = await providerApi.requestPriceException(row.id, { price, reason: reason.trim(), locationPolicyId: Number(policyId) || null });
      setMessage({ PENDING: t('Pending review', 'समीक्षा बाकी है'), APPROVED: t('Approved. Save this rate to publish it.', 'स्वीकृत। कीमत लागू करने के लिए सेव करें।'), REJECTED: t('This exception was rejected.', 'यह अनुरोध अस्वीकृत हो गया।') }[result.status]);
      loadHistory();
    } catch (e) { setMessage(e.message); } finally { setBusy(false); }
  };
  return <div className="mysvc-extra">
    <details onToggle={(e) => { if (e.currentTarget.open) loadPolicies(); }}>
      <summary>{t('Price exception', 'कीमत सीमा में छूट')}</summary>
      <p className="muted small">{t('Ask Dialoo to allow the price above when it is outside the allowed range.', 'ऊपर की कीमत अनुमत सीमा से बाहर हो तो Dialoo से अनुमति माँगें।')}</p>
      <label>{t('Policy scope', 'नीति क्षेत्र')} <select value={policyId} onChange={(e) => setPolicyId(e.target.value)} disabled={busy}>
        <option value="">{t('Service-wide', 'पूरी सेवा')}</option>
        {policies.map((rule) => <option key={rule.id} value={rule.id}>#{rule.id} · {rule.city_name || rule.scope}</option>)}
      </select></label>
      <label>{t('Reason', 'कारण')} <textarea maxLength={500} value={reason} onChange={(e) => setReason(e.target.value)} disabled={busy} /></label>
      <button type="button" className="btn ghost sm" disabled={busy} onClick={request}>{t('Request exception for this price', 'इस कीमत के लिए छूट माँगें')}</button>
    </details>
    <details onToggle={(e) => { if (e.currentTarget.open) loadPolicies(); }}>
      <summary>{t('Location pricing limits', 'स्थान के अनुसार दर सीमा')}</summary>
      {policies.length === 0 && <p className="muted small">{t('No location limits.', 'कोई स्थान सीमा नहीं।')}</p>}
      {policies.map((rule) => <p key={rule.id} className="small">#{rule.id} · {rule.city_name || t('Global', 'सभी क्षेत्र')} · {rule.scope}
        {rule.minimum_rate != null && ` · ${t('Minimum', 'न्यूनतम')} ${money(rule.minimum_rate)}`}
        {rule.recommended_rate != null && ` · ${t('Recommended', 'सुझाई गई')} ${money(rule.recommended_rate)}`}
        {rule.maximum_rate != null && ` · ${t('Maximum', 'अधिकतम')} ${money(rule.maximum_rate)}`}
        {rule.travel_charge != null && Number(rule.travel_charge) > 0 && ` · ${t('Travel', 'यात्रा')} ${money(rule.travel_charge)}`}</p>)}
    </details>
    <details onToggle={(e) => { if (e.currentTarget.open) loadHistory(); }}>
      <summary>{t('Exception history', 'छूट अनुरोधों का इतिहास')}</summary>
      {history?.length === 0 && <p className="muted small">{t('No requests yet.', 'अभी कोई अनुरोध नहीं।')}</p>}
      {history?.map((entry) => <p key={entry.id} className="small">{money(entry.proposed_price)} · {{ APPROVED: t('Approved', 'स्वीकृत'), REJECTED: t('Declined', 'अस्वीकृत'), PENDING: t('Pending', 'लंबित') }[entry.status]} · {t('Policy', 'नीति')} #{entry.policy_version}
        {entry.location_policy_id && <> · {t('Location policy', 'स्थान नीति')} #{entry.location_policy_id}</>}
        {entry.decision_reason && <><br />{entry.decision_reason}</>}</p>)}
    </details>
    {message && <small role="status">{message}</small>}
  </div>;
}

function CategoryManager({ onSaved }) {
  const t = useT(); const toast = useToast();
  const [rows, setRows] = useState(null);
  const [chosen, setChosen] = useState([]);
  const [primary, setPrimary] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  useEffect(() => {
    providerApi.categories().then((r) => {
      setRows(r);
      setChosen(r.filter((c) => truthy(c.selected)).map((c) => c.id));
      setPrimary(r.find((c) => truthy(c.is_primary))?.id ?? null);
    }).catch((e) => setError(e.message));
  }, []);
  const toggle = (id) => setChosen((list) => {
    if (list.includes(id)) { const next = list.filter((x) => x !== id); if (primary === id) setPrimary(next[0] ?? null); return next; }
    return list.length >= MAX_CATEGORIES ? list : [...list, id];
  });
  const save = async () => {
    if (!chosen.length) { setError(t('Choose at least one category.', 'कम से कम एक श्रेणी चुनें।')); return; }
    setBusy(true); setError('');
    try { await providerApi.saveCategories(chosen, chosen.includes(primary) ? primary : chosen[0]); toast(t('Categories saved', 'श्रेणियाँ सेव हुईं'), 'ok'); onSaved(); }
    catch (e) { setError(e.message); } finally { setBusy(false); }
  };
  if (!rows) return error ? <p className="error">{error}</p> : <Spinner />;
  return <div>
    <p className="muted small">{t('Services in a category you switch off stop taking new bookings. Your prices are kept if you add it back.', 'जिस श्रेणी को आप बंद करेंगे, उसकी सेवाओं की नई बुकिंग रुक जाएगी। वापस जोड़ने पर आपकी कीमतें बनी रहेंगी।')}</p>
    <div className="onb-grid">{rows.map((c) => {
      const on = chosen.includes(c.id);
      return <div key={c.id} className={`onb-tile ${on ? 'on' : ''}`}>
        <button type="button" className="onb-tile-main" aria-pressed={on} onClick={() => toggle(c.id)}><span className="ico" aria-hidden="true">{c.icon || '🛠️'}</span><span>{loc(t, c)}<small className="muted"> · {c.listed_services}/{c.service_count}</small></span></button>
        {on && <button type="button" className={`onb-primary ${primary === c.id ? 'on' : ''}`} aria-pressed={primary === c.id} onClick={() => setPrimary(c.id)}><Star size={13} aria-hidden="true" fill={primary === c.id ? 'currentColor' : 'none'} /> {primary === c.id ? t('Main category', 'मुख्य श्रेणी') : t('Make main', 'मुख्य बनाएँ')}</button>}
      </div>;
    })}</div>
    {error && <p className="error" role="alert">{error}</p>}
    <button type="button" className="btn primary block" disabled={busy} onClick={save}>{busy ? t('Saving…', 'सेव हो रहा है…') : t('Save categories', 'श्रेणियाँ सेव करें')}</button>
  </div>;
}
