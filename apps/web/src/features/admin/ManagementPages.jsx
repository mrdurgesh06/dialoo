import RevenueConfiguration from './RevenueConfiguration.jsx';
import LocationPricing from './LocationPricing.jsx';
import React, { useEffect, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { Empty, Sheet, Spinner, dateTime, money, timeAgo, useToast } from '../../shared/ui.jsx';
import { Card, Pager } from './OperationsPages.jsx';
import { ChevronLeft, ChevronRight, CircleCheck, Megaphone, Plus } from 'lucide-react';
import { CategoryIcon } from '../../shared/icons.jsx';
import { hindiForSave, staleHindi } from '../../shared/hindiText.js';

/** Shown under a Hindi field whose English source changed while the Hindi stayed the same. */
export function StaleHindiNotice({ hindi, keep, onKeep }) {
  return <div className="adm-note" role="status"><p>The English text changed, so the saved Hindi <b lang="hi">{hindi}</b> will be removed on save and customers see the English until a new Hindi text is entered.</p>
    <label className="chk"><input type="checkbox" checked={!!keep} onChange={(e) => onKeep(e.target.checked)} /> The Hindi text still matches — keep it</label></div>;
}

const useLoad = (fn, deps = []) => { const [d, setD] = useState(null); const toast = useToast(); const load = () => fn().then(setD).catch((e) => toast(e.message, 'err')); useEffect(() => { load(); }, deps); return [d, load]; }; // eslint-disable-line

/* ------------------------------------------------ Catalog ------------------------------------------------ */
export function CatalogPage() {
  const toast = useToast(); const [cats, loadC] = useLoad(adminApi.categories); const [svcs, loadS] = useLoad(adminApi.services); const [edit, setEdit] = useState(null); const [editS, setEditS] = useState(null);
  const [exceptions, loadExceptions] = useLoad(adminApi.priceExceptions);
  const [reviewed, loadReviewed] = useLoad(adminApi.reviewedPriceExceptions);
  const [decisionReasons, setDecisionReasons] = useState({});
  const reviewException = async (id, approved) => {
    try { await adminApi.reviewPriceException(id, approved, decisionReasons[id] || null); loadExceptions(); loadReviewed(); }
    catch (error) { toast(error.message, 'err'); }
  };
  const savedCat = edit?.id ? (cats || []).find((c) => c.id === edit.id) : null;
  const savedSvc = editS?.id ? (svcs || []).find((x) => x.id === editS.id) : null;
  const saveCat = async () => { try { await adminApi.saveCategory(edit.id, { name: edit.name, icon: edit.icon, description: edit.description, displayOrder: Number(edit.display_order ?? 100), featured: !!edit.is_featured, active: edit.active !== false && edit.active !== 0, etaMinutes: Number(edit.eta_minutes || 45), baseVisitFee: Number(edit.base_visit_fee ?? 49), beforePhotoRequired: !!edit.before_photo_required, afterPhotoRequired: !!edit.after_photo_required, nameHi: hindiForSave(savedCat, edit, 'name', edit.keepNameHi), descriptionHi: hindiForSave(savedCat, edit, 'description', edit.keepDescriptionHi) }); toast('Category saved', 'ok'); setEdit(null); loadC(); } catch (e) { toast(e.message, 'err'); } };
  const saveSvc = async () => { try { await adminApi.saveService(editS.id, { categoryId: Number(editS.category_id), name: editS.name, basePrice: Number(editS.base_price || 0), durationMinutes: Number(editS.duration_minutes || 60), active: editS.is_active !== false && editS.is_active !== 0, beforePhotoPolicy: editS.before_photo_policy || 'INHERIT', afterPhotoPolicy: editS.after_photo_policy || 'INHERIT', requiresQualification: !!editS.requires_qualification, nameHi: hindiForSave(savedSvc, editS, 'name', editS.keepNameHi) }); toast('Service saved', 'ok'); setEditS(null); loadS(); } catch (e) { toast(e.message, 'err'); } };
  const savePolicy = async (event) => {
    event.preventDefault();
    const values = new FormData(event.currentTarget);
    const price = (name) => values.get(name) || null;
    try {
      await adminApi.saveServicePolicy(editS.id, { minimum: price('min'), recommended: price('recommended'), maximum: price('max'),
        pricingType: values.get('pricingType'), minimumMinutes: price('minimumMinutes'), estimatedMinutes: price('estimatedMinutes'),
        incrementMinutes: price('incrementMinutes'), unit: price('unit'), minimumUnits: price('minimumUnits'), inspectionFeePolicy: price('inspectionFeePolicy'),
        includedEn: price('includedEn'), includedHi: price('includedHi'), excludedEn: price('excludedEn'), excludedHi: price('excludedHi') });
      toast('Pricing policy saved', 'ok'); setEditS(null); loadS();
    } catch (error) { toast(error.message, 'err'); }
  };
  if (!cats || !svcs) return <Spinner />;
  return (
    <div className="adm-stack">
      <Card title="Categories" action={<button className="adm-btn sm" onClick={() => setEdit({ name: '', icon: '🛠️', display_order: 100, eta_minutes: 45, base_visit_fee: 49, active: true })}><Plus size={15} aria-hidden="true" /> Add category</button>} className="flush">
        <div className="table-wrap"><table className="adm-table"><thead><tr><th>Order</th><th>Category</th><th>ETA</th><th>Visit fee</th><th>Providers</th><th>Services</th><th>Status</th><th /></tr></thead><tbody>
          {cats.map((c) => <tr key={c.id}><td>{c.display_order}</td><td><b><CategoryIcon slug={c.slug} name={c.name} size={16} style={{ verticalAlign: '-3px', marginRight: 6 }} />{c.name}</b>{c.name_hi ? <small lang="hi">{c.name_hi}</small> : <small className="muted">No Hindi name</small>}<small>{c.description}</small></td><td>{c.eta_minutes} min</td><td>{money(c.base_visit_fee)}</td><td>{c.providers}</td><td>{c.services}</td><td>{c.active ? <span className="badge green">active</span> : <span className="badge grey">hidden</span>}</td><td><button className="adm-btn sm ghost" onClick={() => setEdit({ ...c })}>Edit</button></td></tr>)}</tbody></table></div></Card>
      <Card title="Services" action={<button className="adm-btn sm" onClick={() => setEditS({ name: '', category_id: cats[0]?.id, base_price: 199, duration_minutes: 60, is_active: true })}>+ Add service</button>} className="flush">
        <div className="table-wrap"><table className="adm-table"><thead><tr><th>Service</th><th>Category</th><th>Base price</th><th>Duration</th><th>Status</th><th /></tr></thead><tbody>
          {svcs.map((s) => <tr key={s.id}><td><b>{s.name}</b>{s.name_hi ? <small lang="hi">{s.name_hi}</small> : <small className="muted">No Hindi name</small>}</td><td>{s.category}</td><td>{money(s.base_price)}</td><td>{s.duration_minutes} min</td><td>{s.is_active ? <span className="badge green">active</span> : <span className="badge grey">hidden</span>}</td><td><button className="adm-btn sm ghost" onClick={() => setEditS({ ...s })}>Edit</button></td></tr>)}</tbody></table></div></Card>

      <Card title="Price exception requests">
        {exceptions?.length === 0 && <p>No pending requests.</p>}
        {exceptions?.map((item) => <div className="list-row" key={item.id}>
          <div><b>{item.business_name} · {item.service_name} · {money(item.proposed_price)}</b><small>{item.location_policy_id ? `Location policy #${item.location_policy_id} · ` : ''}{item.reason}</small></div>
          <div className="inline">
            <input aria-label="Decision reason" placeholder="Decision reason" maxLength={500} value={decisionReasons[item.id] || ''}
              onChange={(event) => setDecisionReasons({ ...decisionReasons, [item.id]:event.target.value })} />
            <button className="adm-btn sm" onClick={() => reviewException(item.id, true)}>Approve</button>
            <button className="adm-btn sm ghost" onClick={() => reviewException(item.id, false)}>Reject</button>
          </div>
        </div>)}
        <details><summary>Decision history</summary>
          {reviewed?.map((item) => <p key={item.id}>
            <strong>{item.service_name} · {item.business_name} · {money(item.proposed_price)} · {item.status}{item.location_policy_id ? ` · Location policy #${item.location_policy_id}` : ''}</strong>
            <br />Policy #{item.policy_version} · {item.reviewer_name || item.reviewed_by} · {dateTime(item.reviewed_at)}
            {item.decision_reason && <><br />{item.decision_reason}</>}
          </p>)}
        </details>
      </Card>
      <Sheet open={!!edit} onClose={() => setEdit(null)} title={edit?.id ? 'Edit category' : 'New category'}>{edit && <div className="adm-form">
        <label>Name<input value={edit.name} onChange={(e) => setEdit({ ...edit, name: e.target.value })} /></label><label>Icon (stored value, app shows its own icon)<input value={edit.icon || ''} onChange={(e) => setEdit({ ...edit, icon: e.target.value })} /></label>
        <label>Hindi name (shown when the app is in Hindi; blank shows the English name)<input lang="hi" maxLength={100} value={edit.name_hi || ''} onChange={(e) => setEdit({ ...edit, name_hi: e.target.value })} /></label>
        {staleHindi(savedCat, edit, 'name') && <StaleHindiNotice hindi={savedCat.name_hi} keep={edit.keepNameHi} onKeep={(v) => setEdit({ ...edit, keepNameHi: v })} />}
        <label>Description<input value={edit.description || ''} onChange={(e) => setEdit({ ...edit, description: e.target.value })} /></label>
        <label>Hindi description<input lang="hi" maxLength={255} value={edit.description_hi || ''} onChange={(e) => setEdit({ ...edit, description_hi: e.target.value })} /></label>
        {staleHindi(savedCat, edit, 'description') && <StaleHindiNotice hindi={savedCat.description_hi} keep={edit.keepDescriptionHi} onKeep={(v) => setEdit({ ...edit, keepDescriptionHi: v })} />}
        <div className="adm-two"><label>Display order<input type="number" value={edit.display_order} onChange={(e) => setEdit({ ...edit, display_order: e.target.value })} /></label><label>ETA (minutes)<input type="number" value={edit.eta_minutes} onChange={(e) => setEdit({ ...edit, eta_minutes: e.target.value })} /></label></div>
        <label>Base visit fee (₹)<input type="number" value={edit.base_visit_fee} onChange={(e) => setEdit({ ...edit, base_visit_fee: e.target.value })} /></label>
        <label className="chk"><input type="checkbox" checked={!!edit.active} onChange={(e) => setEdit({ ...edit, active: e.target.checked })} /> Visible to customers</label><label className="chk"><input type="checkbox" checked={!!edit.is_featured} onChange={(e) => setEdit({ ...edit, is_featured: e.target.checked })} /> Featured</label>
        <label className="chk"><input type="checkbox" checked={!!edit.before_photo_required} onChange={(e) => setEdit({ ...edit, before_photo_required: e.target.checked })} />Require photo before starting work</label>
        <label className="chk"><input type="checkbox" checked={!!edit.after_photo_required} onChange={(e) => setEdit({ ...edit, after_photo_required: e.target.checked })} />Require photo before completing work</label>
        <button className="adm-btn" disabled={edit.name.trim().length < 2} onClick={saveCat}>Save</button></div>}</Sheet>
      <Sheet open={!!editS} onClose={() => setEditS(null)} title={editS?.id ? 'Edit service' : 'New service'}>{editS && <div className="adm-form">
        <label>Name<input value={editS.name} onChange={(e) => setEditS({ ...editS, name: e.target.value })} /></label>
        <label>Hindi name (shown when the app is in Hindi; blank shows the English name)<input lang="hi" maxLength={140} value={editS.name_hi || ''} onChange={(e) => setEditS({ ...editS, name_hi: e.target.value })} /></label>
        {staleHindi(savedSvc, editS, 'name') && <StaleHindiNotice hindi={savedSvc.name_hi} keep={editS.keepNameHi} onKeep={(v) => setEditS({ ...editS, keepNameHi: v })} />}
        <label>Category<select value={editS.category_id} disabled={!!editS.id} onChange={(e) => setEditS({ ...editS, category_id: e.target.value })}>{cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
        <div className="adm-two"><label>Base price (₹)<input type="number" value={editS.base_price} onChange={(e) => setEditS({ ...editS, base_price: e.target.value })} /></label><label>Duration (min)<input type="number" value={editS.duration_minutes} onChange={(e) => setEditS({ ...editS, duration_minutes: e.target.value })} /></label></div>
        <div className="adm-two">
          {['before', 'after'].map((stage) => {
            const key = `${stage}_photo_policy`;
            return <label key={stage}>{stage === 'before' ? 'Before-work photo' : 'After-work photo'}<select
              value={editS[key] || 'INHERIT'} onChange={(e) => setEditS({ ...editS, [key]: e.target.value })}>
              <option value="INHERIT">Use category rule</option>
              <option value="OPTIONAL">Optional</option>
              <option value="REQUIRED">Required</option>
            </select></label>;
          })}
        </div>
        <label className="chk"><input type="checkbox" checked={!!editS.is_active} onChange={(e) => setEditS({ ...editS, is_active: e.target.checked })} /> Active</label>
        <label className="chk"><input type="checkbox" checked={!!editS.requires_qualification} onChange={(e) => setEditS({ ...editS, requires_qualification: e.target.checked })} /> Partners need a verified qualification (Admin verifies before the service can be booked)</label><button className="adm-btn" disabled={editS.name.trim().length < 2} onClick={saveSvc}>Save service</button>
        {editS.id && <LocationPricing key={`location-${editS.id}`} serviceId={editS.id} />}
        {editS.id && <form onSubmit={savePolicy} key={`policy-${editS.id}`}>
          <h3>Partner pricing policy</h3>
          <label>Pricing type<select name="pricingType" defaultValue={editS.pricing_type || 'FIXED_PRICE'}>
            <option value="FIXED_PRICE">Fixed price</option><option value="HOURLY">Hourly</option><option value="UNIT_BASED">Per unit</option><option value="INSPECTION_QUOTE">Inspection and repair quote</option>
          </select></label>
          <p className="muted">Changing the pricing type or unit pauses enabled offers until Partners confirm their rates.</p>
          <div className="adm-two">
            <label>Hourly minimum minutes<input name="minimumMinutes" type="number" min="1" max="10080" defaultValue={editS.min_billable_minutes ?? ''} /></label>
            <label>Hourly estimated minutes<input name="estimatedMinutes" type="number" min="1" max="10080" defaultValue={editS.estimated_billable_minutes ?? ''} /></label>
            <label>Hourly rounding increment (minutes)<input name="incrementMinutes" type="number" min="1" max="1440" defaultValue={editS.billing_increment_minutes ?? ''} /></label>
            <label>Unit label<input name="unit" maxLength="40" defaultValue={editS.unit_label ?? ''} /></label>
            <label>Minimum units<input name="minimumUnits" type="number" min="0.01" step="0.01" defaultValue={editS.min_billable_units ?? ''} /></label>
          </div>
          <label>Inspection fee policy<select name="inspectionFeePolicy" defaultValue={editS.inspection_fee_policy || 'SEPARATE'}>
            <option value="SEPARATE">Keep inspection fee separate</option>
            <option value="CREDIT_ON_APPROVAL">Credit inspection payment against approved repair</option>
          </select></label>
          {Object.entries({ includedEn:'Included work (English)',includedHi:'Included work (Hindi)',
            excludedEn:'Excluded work (English)',excludedHi:'Excluded work (Hindi)' }).map(([key,label]) => {
              const column = { includedEn:'inspection_scope_en',includedHi:'inspection_scope_hi',
                excludedEn:'inspection_excluded_en',excludedHi:'inspection_excluded_hi' }[key];
              return <label key={key}>{label}<textarea name={key} maxLength={500} defaultValue={editS[column] ?? ''} /></label>;
          })}
          {['min', 'recommended', 'max'].map((field) => <label key={field}>{field === 'min' ? 'Minimum' : field === 'max' ? 'Maximum' : 'Recommended'} (₹)
            <input type="number" step="0.01" min="0" name={field} defaultValue={editS[field + '_partner_price'] ?? ''} />
          </label>)}
          <button className="adm-btn" type="submit">Save pricing policy</button>
        </form>}</div>}</Sheet>
    </div>
  );
}

/* ------------------------------------------------ Offers & banners ------------------------------------------------ */
export function OffersPage({ can }) {
  const canManageCoupons = can('COUPON_MANAGE');
  const canManageBanners = can('CATALOG_MANAGE');
  const toast = useToast();
  const [coupons, loadC] = useLoad(() => canManageCoupons ? adminApi.coupons() : Promise.resolve([]), [canManageCoupons]);
  const [banners, loadB] = useLoad(() => canManageBanners ? adminApi.banners() : Promise.resolve([]), [canManageBanners]); const [cf, setCf] = useState(null); const [bf, setBf] = useState(null);
  const saveC = async () => { try { await adminApi.addCoupon({ code: cf.code, description: cf.description, discountType: cf.discountType, discountValue: Number(cf.discountValue), maxDiscount: cf.maxDiscount ? Number(cf.maxDiscount) : null, minOrder: Number(cf.minOrder || 0), firstBookingOnly: !!cf.first, usageLimit: cf.usageLimit ? Number(cf.usageLimit) : null, perUserLimit: Number(cf.perUserLimit || 1), validDays: Number(cf.validDays || 90) }); toast('Coupon created', 'ok'); setCf(null); loadC(); } catch (e) { toast(e.message, 'err'); } };
  const [savingBanner, setSavingBanner] = useState(false);
  const [editingImage, setEditingImage] = useState(false);
  const updatePresentation = (key, value) => setBf((banner) => ({
    ...banner,
    presentation: { platform: 'BOTH', mode: 'OVERLAY', action: 'LEGACY', ...banner.presentation, [key]: value },
  }));
  const changeArtwork = async (variant, file) => {
    if (!bf.id || editingImage || savingBanner) return;
    setEditingImage(true);
    try {
      if (file) await adminApi.uploadBannerImage(bf.id, variant, file);
      else await adminApi.removeBannerImage(bf.id, variant);
      const refreshed = (await adminApi.banners()).find((banner) => banner.id === bf.id);
      if (refreshed) {
        setBf((banner) => ({ ...banner,
          mobile_image_url: refreshed.mobile_image_url,
          desktop_image_url: refreshed.desktop_image_url,
        }));
      }
      loadB();
    } catch (error) {
      toast(error.message, 'err');
    } finally {
      setEditingImage(false);
    }
  };
  const invalidSchedule = bf?.starts_at && bf?.ends_at && bf.ends_at <= bf.starts_at;
  const saveB = async () => {
    if (savingBanner || editingImage || invalidSchedule) return;
    setSavingBanner(true);
    try {
      const saved = await adminApi.saveBanner(bf.id, {
        title: bf.title,
        subtitle: bf.subtitle,
        emoji: bf.emoji,
        gradient: bf.gradient,
        ctaLabel: bf.cta_label,
        targetCategorySlug: bf.target_category_slug || null,
        couponCode: bf.coupon_code || null,
        displayOrder: Number(bf.display_order ?? 100),
        active: bf.is_active !== false && bf.is_active !== 0,
        startsAt: bf.starts_at || null,
        endsAt: bf.ends_at || null,
        updateSchedule: true,
        presentation: bf.presentation ? {
          ...bf.presentation,
          target: ['CATEGORY', 'SERVICE', 'COUPON', 'EXTERNAL'].includes(bf.presentation.action)
            ? bf.presentation.target?.trim() || null : null,
        } : null,
      });
      toast('Banner saved', 'ok');
      if (!bf.id) setBf({ ...bf, id: saved.id });
      else setBf(null);
      loadB();
    } catch (error) {
      toast(error.message, 'err');
    } finally {
      setSavingBanner(false);
    }
  };
  if (!coupons || !banners) return <Spinner />;
  return (
    <div className="adm-stack">
      {canManageCoupons && <Card title="Coupons" action={<button className="adm-btn sm" onClick={() => setCf({ code: '', description: '', discountType: 'FLAT', discountValue: 50, minOrder: 0, perUserLimit: 1, validDays: 90 })}>+ New coupon</button>} className="flush">
        <div className="table-wrap"><table className="adm-table"><thead><tr><th>Code</th><th>Offer</th><th>Min order</th><th>Used</th><th>Valid till</th><th>Status</th></tr></thead><tbody>
          {coupons.map((c) => <tr key={c.id}><td><b>{c.code}</b><small>{c.description}</small></td><td>{c.discount_type === 'PERCENT' ? `${Number(c.discount_value)}%${c.max_discount ? ` up to ${money(c.max_discount)}` : ''}` : money(c.discount_value)}{c.first_booking_only ? <small>first booking only</small> : null}</td><td>{money(c.min_order)}</td><td>{c.used_count}{c.usage_limit ? `/${c.usage_limit}` : ''}</td><td>{c.valid_until ? dateTime(c.valid_until) : '—'}</td>
            <td><label className="switch-sm"><input type="checkbox" checked={!!c.is_active} onChange={async (e) => { try { await adminApi.couponActive(c.id, e.target.checked); loadC(); } catch (x) { toast(x.message, 'err'); } }} /><span /></label></td></tr>)}</tbody></table></div></Card>}
      {canManageBanners && <Card title="Home banners" action={<button className="adm-btn sm" onClick={() => setBf({ title: '', subtitle: '', emoji: '🎉', gradient: '#164ecb,#1f68ed', cta_label: 'Book now', display_order: 100, is_active: true })}><Plus size={15} aria-hidden="true" /> New banner</button>}>
        <div className="banner-list">{banners.map((b) => { const [c1, c2] = (b.gradient || '').split(','); return (
          <div key={b.id} className="banner-prev" style={{ background: `linear-gradient(120deg, ${c1}, ${c2 || c1})`, opacity: b.is_active ? 1 : 0.45 }}><div><b>{b.title}</b><small>{b.subtitle}</small></div><span><Megaphone size={22} aria-hidden="true" /></span>
            <div className="bp-actions"><button onClick={() => setBf({
              ...b,
              starts_at: b.starts_at?.replace(' ', 'T').replace(/Z$/, '') || '',
              ends_at: b.ends_at?.replace(' ', 'T').replace(/Z$/, '') || '',
            })}>Edit</button><button onClick={async () => {
              if (!window.confirm('Delete this banner?')) return;
              try { await adminApi.deleteBanner(b.id); loadB(); }
              catch (error) { toast(error.message, 'err'); }
            }}>Delete</button></div></div>); })}</div></Card>}
      <Sheet open={!!cf} onClose={() => setCf(null)} title="New coupon">{cf && <div className="adm-form">
        <label>Code (letters/numbers)<input value={cf.code} onChange={(e) => setCf({ ...cf, code: e.target.value.toUpperCase() })} maxLength={30} /></label><label>Description<input value={cf.description} onChange={(e) => setCf({ ...cf, description: e.target.value })} /></label>
        <div className="adm-two"><label>Type<select value={cf.discountType} onChange={(e) => setCf({ ...cf, discountType: e.target.value })}><option value="FLAT">Flat ₹</option><option value="PERCENT">Percent %</option></select></label><label>Value<input type="number" value={cf.discountValue} onChange={(e) => setCf({ ...cf, discountValue: e.target.value })} /></label></div>
        <div className="adm-two"><label>Max discount (₹, for %)<input type="number" value={cf.maxDiscount || ''} onChange={(e) => setCf({ ...cf, maxDiscount: e.target.value })} /></label><label>Min order (₹)<input type="number" value={cf.minOrder} onChange={(e) => setCf({ ...cf, minOrder: e.target.value })} /></label></div>
        <div className="adm-two"><label>Total usage limit<input type="number" value={cf.usageLimit || ''} onChange={(e) => setCf({ ...cf, usageLimit: e.target.value })} /></label><label>Per-user limit<input type="number" value={cf.perUserLimit} onChange={(e) => setCf({ ...cf, perUserLimit: e.target.value })} /></label></div>
        <label>Valid for (days)<input type="number" value={cf.validDays} onChange={(e) => setCf({ ...cf, validDays: e.target.value })} /></label><label className="chk"><input type="checkbox" checked={!!cf.first} onChange={(e) => setCf({ ...cf, first: e.target.checked })} /> First booking only</label>
        <button className="adm-btn" disabled={cf.code.length < 3 || !cf.discountValue} onClick={saveC}>Create coupon</button></div>}</Sheet>
      <Sheet open={!!bf} onClose={() => { if (!editingImage && !savingBanner) setBf(null); }} title={bf?.id ? 'Edit banner' : 'New banner'}>{bf && <div className="adm-form">
        <label>Title<input value={bf.title} onChange={(e) => setBf({ ...bf, title: e.target.value })} /></label><label>Subtitle<input value={bf.subtitle || ''} onChange={(e) => setBf({ ...bf, subtitle: e.target.value })} /></label>
        <div className="adm-two"><label>Icon (stored value)<input value={bf.emoji || ''} onChange={(e) => setBf({ ...bf, emoji: e.target.value })} /></label><label>Button text<input value={bf.cta_label || ''} onChange={(e) => setBf({ ...bf, cta_label: e.target.value })} /></label></div>
        <label>Gradient colours (two hex, comma separated)<input value={bf.gradient || ''} onChange={(e) => setBf({ ...bf, gradient: e.target.value })} /></label>
        <div className="adm-two"><label>Opens category (slug)<input value={bf.target_category_slug || ''} onChange={(e) => setBf({ ...bf, target_category_slug: e.target.value })} placeholder="electrician" /></label><label>Coupon to copy<input value={bf.coupon_code || ''} onChange={(e) => setBf({ ...bf, coupon_code: e.target.value.toUpperCase() })} /></label></div>
        <div className="adm-two"><label>Order<input type="number" value={bf.display_order} onChange={(e) => setBf({ ...bf, display_order: e.target.value })} /></label><label className="chk"><input type="checkbox" checked={!!bf.is_active} onChange={(e) => setBf({ ...bf, is_active: e.target.checked })} /> Active</label></div>
        <div className="adm-two">
          <label>Start (UTC)<input type="datetime-local" step="1" value={bf.starts_at || ''} onChange={(e) => setBf({ ...bf, starts_at: e.target.value })} /></label>
          <label>End (UTC)<input type="datetime-local" step="1" value={bf.ends_at || ''} onChange={(e) => setBf({ ...bf, ends_at: e.target.value })} /></label>
        </div>
        <div className="adm-two">
          <label>Hindi title<input maxLength={120} value={bf.presentation?.titleHi || ''} onChange={(e) => updatePresentation('titleHi', e.target.value)} /></label>
          <label>Hindi subtitle<input maxLength={200} value={bf.presentation?.subtitleHi || ''} onChange={(e) => updatePresentation('subtitleHi', e.target.value)} /></label>
          <label>Hindi button label<input maxLength={40} value={bf.presentation?.ctaHi || ''} onChange={(e) => updatePresentation('ctaHi', e.target.value)} /></label>
          <label>Platform<select value={bf.presentation?.platform || 'BOTH'} onChange={(e) => updatePresentation('platform', e.target.value)}>
            <option value="BOTH">Web and app</option><option value="WEB">Web</option><option value="APP">App</option>
          </select></label>
          <label>Presentation<select value={bf.presentation?.mode || 'OVERLAY'} onChange={(e) => updatePresentation('mode', e.target.value)}>
            <option value="OVERLAY">Text overlay</option><option value="IMAGE_ONLY">Image only</option>
          </select></label>
          <label><input type="checkbox" checked={!!bf.presentation?.publicArtwork}
            onChange={(e) => updatePresentation('publicArtwork', e.target.checked)} />
            Publish artwork for public offline display</label>
          <label>Action<select value={bf.presentation?.action || 'LEGACY'} onChange={(e) => updatePresentation('action', e.target.value)}>
            {Object.entries({ LEGACY: 'Use category/coupon fields above', NONE: 'No action', SERVICE: 'Search for a service', CATEGORY: 'Open category', OFFER: 'Show offers', COUPON: 'Copy coupon', EXTERNAL: 'Open HTTPS page' }).map(([key, name]) => <option key={key} value={key}>{name}</option>)}
          </select></label>
          {['CATEGORY', 'SERVICE', 'COUPON', 'EXTERNAL'].includes(bf.presentation?.action) &&
            <label>Action target<input maxLength={500} value={bf.presentation?.target || ''} onChange={(e) => updatePresentation('target', e.target.value)} /></label>}
          {Object.entries({ background: 'Background color', textColor: 'Text color', buttonColor: 'Button color' }).map(([key, label]) =>
            <label key={key}>{label}<input value={bf.presentation?.[key] || ''} maxLength={7} placeholder="#164ecb"
              onChange={(e) => updatePresentation(key, e.target.value || null)} /></label>)}
        </div>
        {bf.id ? <div className="adm-two">
          {['mobile', 'desktop'].map((variant) => (
            <div key={variant}>
              <label>{variant === 'mobile' ? 'Mobile artwork' : 'Desktop artwork'}
                <input type="file" accept="image/jpeg,image/png" disabled={editingImage || savingBanner} onChange={(e) => {
                  const file = e.target.files[0];
                  e.target.value = '';
                  if (file) changeArtwork(variant, file);
                }} />
              </label>
              {bf[`${variant}_image_url`] && <>
                <img src={bf[`${variant}_image_url`]} alt={`${variant} artwork preview`} style={{ width: '100%', maxHeight: 160, objectFit: 'contain' }} />
                <button className="adm-btn sm" disabled={editingImage || savingBanner} onClick={() => changeArtwork(variant, null)}>Remove image</button>
              </>}
            </div>
          ))}
        </div> : <p>Save the banner to upload artwork.</p>}
        {invalidSchedule && <p role="alert">End time must be after the start time.</p>}
        <button className="adm-btn" disabled={savingBanner || editingImage || invalidSchedule || bf.title.trim().length < 2} onClick={saveB}>Save banner</button></div>}</Sheet>
    </div>
  );
}

/* ------------------------------------------------ Broadcast ------------------------------------------------ */
export function NotifyPage() {
  const toast = useToast(); const [f, setF] = useState({ title: '', body: '', audience: 'ALL' }); const [hist, loadH] = useLoad(adminApi.broadcasts); const [busy, setBusy] = useState(false);
  const send = async () => { if (!window.confirm(`Send this notification to ${f.audience.toLowerCase()}?`)) return; setBusy(true); try { const r = await adminApi.broadcast(f); toast(`Sent to ${r.recipients} users`, 'ok'); setF({ title: '', body: '', audience: 'ALL' }); loadH(); } catch (e) { toast(e.message, 'err'); } finally { setBusy(false); } };
  return (
    <div className="adm-cols">
      <Card title="Send a notification"><div className="adm-form">
        <label>Audience<select value={f.audience} onChange={(e) => setF({ ...f, audience: e.target.value })}><option value="ALL">Everyone</option><option value="CUSTOMERS">Customers</option><option value="PROVIDERS">Providers</option><option value="ADMINS">Staff</option></select></label>
        <label>Title<input maxLength={160} value={f.title} onChange={(e) => setF({ ...f, title: e.target.value })} /></label><label>Message<textarea rows="4" maxLength={500} value={f.body} onChange={(e) => setF({ ...f, body: e.target.value })} /></label>
        <button className="adm-btn" disabled={busy || f.title.trim().length < 3 || f.body.trim().length < 3} onClick={send}>Send now</button><p className="muted small">Appears in each user’s notification bell within seconds.</p></div></Card>
      <Card title="Recent broadcasts">{!hist ? <Spinner /> : hist.length === 0 ? <p className="muted">Nothing sent yet.</p> : hist.map((h) => <div className="list-col" key={h.id}><b>{h.title}</b><span>{h.body}</span><small>{h.audience} · {h.recipients} recipients · {h.sender || 'system'} · {timeAgo(h.created_at)}</small></div>)}</Card>
    </div>
  );
}

/* ------------------------------------------------ Emergencies ------------------------------------------------ */
export function EmergenciesPage({ can }) {
  const toast = useToast(); const [rows, load] = useLoad(adminApi.emergencies);
  const set = async (id, s) => { try { await adminApi.emergencyStatus(id, s); toast('Updated; customer notified', 'ok'); load(); } catch (e) { toast(e.message, 'err'); } };
  if (!rows) return <Spinner />;
  if (!rows.length) return <Empty icon={<CircleCheck size={26} aria-hidden="true" />} title="No emergency requests" />;
  return <Card className="flush"><div className="table-wrap"><table className="adm-table"><thead><tr><th>Code</th><th>Type</th><th>Customer</th><th>Where</th><th>Status</th><th>Raised</th><th /></tr></thead><tbody>
    {rows.map((e) => <tr key={e.id}><td><b>{e.public_code}</b></td><td>{e.emergency_type}<small>{e.description}</small></td><td>{e.customer_name}<small><a href={`tel:${e.contact_phone}`}>{e.contact_phone}</a></small></td><td>{e.address}</td><td><span className={`badge ${e.status === 'RECEIVED' ? 'red' : e.status === 'IN_PROGRESS' ? 'amber' : 'green'}`}>{e.status}</span></td><td>{timeAgo(e.created_at)}</td>
      <td>{can('BOOKING_MANAGE') && <select value="" onChange={(x) => x.target.value && set(e.id, x.target.value)}><option value="">Update…</option>{['IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'CLOSED'].map((s) => <option key={s}>{s}</option>)}</select>}</td></tr>)}</tbody></table></div></Card>;
}

/* ------------------------------------------------ Security & audit ------------------------------------------------ */
export function SecurityPage({ can }) {
  const toast = useToast(); const [page, setPage] = useState(0); const [filter, setFilter] = useState(''); const [audit, loadA] = useLoad(() => adminApi.audit({ page, size: 25, action: filter }), [page]); const [logins] = useLoad(adminApi.logins); const [sessions, loadS] = useLoad(() => (can('STAFF_MANAGE') ? adminApi.sessions() : Promise.resolve([])));
  const revoke = async (id) => { try { await adminApi.revokeSession(id); toast('Session revoked', 'ok'); loadS(); } catch (e) { toast(e.message, 'err'); } };
  return (
    <div className="adm-stack">
      {can('STAFF_MANAGE') && <Card title="Active admin sessions" className="flush">{!sessions ? <Spinner /> : <div className="table-wrap"><table className="adm-table"><thead><tr><th>Staff</th><th>IP</th><th>Device</th><th>Signed in</th><th>Last seen</th><th /></tr></thead><tbody>
        {sessions.map((s) => <tr key={s.id}><td><b>{s.full_name}</b><small>{s.role} · {s.phone}</small></td><td>{s.ip_address}</td><td className="ua">{s.user_agent}</td><td>{dateTime(s.created_at)}</td><td>{timeAgo(s.last_seen_at)}</td><td><button className="adm-btn sm danger-o" onClick={() => revoke(s.id)}>Revoke</button></td></tr>)}</tbody></table></div>}</Card>}
      <Card title="Recent admin sign-in attempts" className="flush">{!logins ? <Spinner /> : <div className="table-wrap"><table className="adm-table"><thead><tr><th>When</th><th>Identifier</th><th>IP</th><th>Result</th></tr></thead><tbody>
        {logins.map((l, i) => <tr key={i}><td>{dateTime(l.created_at)}</td><td>{l.identifier}</td><td>{l.ip_address}</td><td>{l.success ? <span className="badge green">success</span> : <span className="badge red">{l.reason || 'failed'}</span>}</td></tr>)}</tbody></table></div>}</Card>
      <Card title="Audit log" action={<form onSubmit={(e) => { e.preventDefault(); setPage(0); loadA(); }}><input className="mini" placeholder="Filter action…" value={filter} onChange={(e) => setFilter(e.target.value)} /></form>} className="flush">
        {!audit ? <Spinner /> : <><div className="table-wrap"><table className="adm-table"><thead><tr><th>When</th><th>Who</th><th>Action</th><th>Target</th><th>Detail</th><th>IP</th></tr></thead><tbody>
          {audit.items.map((a) => <tr key={a.id}><td>{dateTime(a.created_at)}</td><td>{a.actor || 'system'}<small>{a.actor_phone}</small></td><td><b>{a.action}</b></td><td>{a.entity_type} {a.entity_id}</td><td className="wrap">{a.detail}</td><td>{a.ip_address}</td></tr>)}</tbody></table></div>
          <div className="adm-pager"><span>Page {page + 1}</span><div><button disabled={page === 0} onClick={() => setPage(page - 1)}><ChevronLeft size={15} aria-hidden="true" /> Prev</button><button disabled={audit.items.length < 25} onClick={() => setPage(page + 1)}>Next <ChevronRight size={15} aria-hidden="true" /></button></div></div></>}</Card>
    </div>
  );
}

/* ------------------------------------------------ Settings ------------------------------------------------ */
export function SettingsPage({ can }) {
  const toast = useToast(); const [s, load] = useLoad(adminApi.settings); const [plans, loadP] = useLoad(adminApi.plans); const [vals, setVals] = useState({});
  const flag = async (k, v) => { try { await adminApi.setFlag(k, v); toast(`${k} ${v ? 'enabled' : 'disabled'}`, 'ok'); load(); } catch (e) { toast(e.message, 'err'); } };
  const save = async (k) => {
    if (['CLOSED_COMPLAINT_EVIDENCE_DAYS', 'DECIDED_BOOKING_EVIDENCE_DAYS'].includes(k) && !window.confirm(
      'Apply this evidence expiry policy? Eligible evidence already older than the new limit may be cleaned up. Evidence on hold is protected.',
    )) return;
    try { await adminApi.setSetting(k, vals[k]); toast('Saved', 'ok'); setVals((x) => { const n = { ...x }; delete n[k]; return n; }); load(); } catch (e) { toast(e.message, 'err'); } };
  const savePlan = async (p) => { try { await adminApi.savePlan(p.id, { price: Number(p.price), features: p.features, active: !!p.active, nameHi: p.name_hi || '', featuresHi: hindiForSave(plans.find((x) => x.id === p.id), p, 'features', p.keepFeaturesHi) }); toast('Plan saved', 'ok'); loadP(); } catch (e) { toast(e.message, 'err'); } };
  const [storage] = useLoad(adminApi.evidenceUsage);
  const [edits, setEdits] = useState({});
  if (!s || !plans) return <Spinner />;
  return (
    <div className="adm-stack">
      {storage && <Card title="Private evidence storage">{storage.evidence.map((row) =>
        <p key={row.purpose}>{row.purpose} · {row.assets} assets · {row.original_bytes} original bytes · {row.held_assets} on hold · {row.attached_assets} attached · {row.pending_cleanup} awaiting cleanup · {row.deferred_assets} deferred · {row.deleted_assets} deleted since tracking began</p>)}</Card>}
      {s.revenue && <Card title="Revenue mode">
        <p><b>{s.revenue.mode}</b> · Customer platform fee {money(s.revenue.customerPlatformFee)}</p>
        <p>{s.revenue.paymentGatewayReady ? 'Gateway ready' : 'Payment gateway unavailable'}</p>
        <p>{s.revenue.futureModes.join(', ')} — disabled</p>
        {can('SETTINGS_MANAGE') && <RevenueConfiguration />}
      </Card>}
      <Card title="Feature flags (city rollout switches)">{s.flags.map((f) => <div className="list-row" key={f.flag_key}><div><b>{f.flag_key}</b><small>{f.description}</small></div><label className="switch-sm"><input type="checkbox" checked={!!f.is_enabled} onChange={(e) => flag(f.flag_key, e.target.checked)} /><span /></label></div>)}</Card>
      <Card title="System settings">{s.settings.map((x) => <div className="list-row" key={x.setting_key}><div><b>{x.setting_key}</b><small>{x.description}</small></div><div className="inline"><input value={vals[x.setting_key] ?? x.setting_value} onChange={(e) => setVals({ ...vals, [x.setting_key]: e.target.value })} />{vals[x.setting_key] !== undefined && vals[x.setting_key] !== x.setting_value && <button className="adm-btn sm" onClick={() => save(x.setting_key)}>Save</button>}</div></div>)}</Card>
      <Card title="Provider subscription plan catalogue" className="flush"><div className="table-wrap"><table className="adm-table"><thead><tr><th>Plan</th><th>Hindi name</th><th>Price / month (₹)</th><th>Features</th><th>Hindi features</th><th>Subscribers</th><th>Active</th><th /></tr></thead><tbody>
        {plans.map((p) => { const e = edits[p.id] || p; return <tr key={p.id}><td><b>{p.name}</b></td><td><input lang="hi" maxLength={60} aria-label={`Hindi name for ${p.name}`} value={e.name_hi || ''} onChange={(x) => setEdits({ ...edits, [p.id]: { ...e, name_hi: x.target.value } })} /></td><td><input className="mini" type="number" value={e.price} onChange={(x) => setEdits({ ...edits, [p.id]: { ...e, price: x.target.value } })} /></td><td><input value={e.features || ''} onChange={(x) => setEdits({ ...edits, [p.id]: { ...e, features: x.target.value } })} /></td><td><input lang="hi" maxLength={1000} aria-label={`Hindi features for ${p.name}`} value={e.features_hi || ''} onChange={(x) => setEdits({ ...edits, [p.id]: { ...e, features_hi: x.target.value } })} />{staleHindi(p, e, 'features') && <StaleHindiNotice hindi={p.features_hi} keep={e.keepFeaturesHi} onKeep={(v) => setEdits({ ...edits, [p.id]: { ...e, keepFeaturesHi: v } })} />}</td><td>{p.subscribers}</td>
          <td><input type="checkbox" checked={!!e.active} onChange={(x) => setEdits({ ...edits, [p.id]: { ...e, active: x.target.checked } })} /></td><td>{edits[p.id] && <button className="adm-btn sm" onClick={() => savePlan(edits[p.id])}>Save</button>}</td></tr>; })}</tbody></table></div></Card>
    </div>
  );
}
