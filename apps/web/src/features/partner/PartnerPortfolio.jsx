import React, { useEffect, useState } from 'react';
import { catalogApi, portfolioApi, reviewMediaApi } from '../../shared/api.js';
import { AssetGallery, useDraftAssets } from '../../shared/FeatureMedia.jsx';
import { Sheet, loc, useT, useToast } from '../../shared/ui.jsx';

export function CustomerPortfolio({ providerId, onBook }) {
  const t = useT();
  const [rows, setRows] = useState([]);
  const [revision, refresh] = useState(0);
  useEffect(() => {
    let active = true;
    portfolioApi.publicList(providerId).then((items) => { if (active) setRows(items); }).catch(() => {});
    return () => { active = false; };
  }, [providerId, revision]);
  if (!rows.length) return null;
  return <section className="card"><h3>{t('Recent work', 'पिछले काम')}</h3>
    {rows.map((row) => <article key={row.id}><h4>{row.title}</h4>
      <p>{loc(t, row, 'category')} · {row.completed_on}</p><p>{row.description}</p>
      <AssetGallery assets={row.media} onRefresh={() => refresh((value) => value + 1)} />
    </article>)}
    <button className="btn outline" onClick={onBook}>{t('Book partner', 'पार्टनर बुक करें')}</button>
  </section>;
}

export default function PartnerPortfolio() {
  const t = useT();
  const toast = useToast();
  const [rows, setRows] = useState([]);
  const [categories, setCategories] = useState([]);
  const [draft, setDraft] = useState(null);
  const [busy, setBusy] = useState(false);
  const media = useDraftAssets('PORTFOLIO');
  const load = () => portfolioApi.mine().then(setRows);
  useEffect(() => {
    load().catch((error) => toast(error.message, 'err'));
    catalogApi.categories().then(setCategories).catch(() => {});
  }, []);
  const edit = (row) => {
    media.reset();
    setDraft(row ? {
      id: row.id, title: row.title, description: row.description, categoryId: row.category_id,
      completedOn: row.completed_on, displayOrder: row.display_order, visible: !!row.visible, replaceMedia: false,
    } : { title: '', description: '', completedOn: '', categoryId: categories[0]?.id ?? '', displayOrder: 100, visible: false, replaceMedia: false });
  };
  const run = async (operation) => {
    if (busy) return;
    setBusy(true);
    try { await operation(); } catch (error) { toast(error.message, 'err'); } finally { setBusy(false); }
  };
  return <section className="card">
    <div className="row between wrap">
      <h3>{t('Work portfolio', 'काम का पोर्टफ़ोलियो')}</h3>
      <button className="btn outline" onClick={() => edit(null)}>{t('Add work', 'काम जोड़ें')}</button>
    </div>
    {rows.map((row) => <article key={row.id}>
      <h4>{row.title}</h4><p>{row.description}</p><p>{row.moderation} · {row.completed_on}</p>
      <AssetGallery assets={row.media} onRefresh={load} />
      <button className="btn outline sm" disabled={busy} onClick={() => edit(row)}>{t('Edit', 'बदलें')}</button>
      <button className="btn ghost sm" disabled={busy} onClick={() => {
        if (window.confirm(t('Delete this portfolio item?', 'यह काम हटाएँ?'))) run(async () => { await portfolioApi.remove(row.id); await load(); });
      }}>{t('Delete', 'हटाएँ')}</button>
    </article>)}
    <Sheet open={!!draft} onClose={() => { if (!busy) setDraft(null); }} title={t('Portfolio item', 'पोर्टफ़ोलियो का काम')}>
      {draft && <form className="field" onSubmit={(e) => {
        e.preventDefault();
        run(() => media.save(async (drafts) => {
          await portfolioApi.save(draft.id, { ...draft, categoryId: Number(draft.categoryId), displayOrder: Number(draft.displayOrder), drafts });
          setDraft(null);
          await load();
        }));
      }}>
        <label>{t('Title', 'शीर्षक')}<input required maxLength={160} value={draft.title} onChange={(e) => setDraft({ ...draft, title: e.target.value })} /></label>
        <label>{t('Description', 'विवरण')}<textarea required maxLength={2000} value={draft.description} onChange={(e) => setDraft({ ...draft, description: e.target.value })} /></label>
        <label>{t('Category', 'श्रेणी')}<select required value={draft.categoryId} onChange={(e) => setDraft({ ...draft, categoryId: e.target.value })}>
          <option value="">{t('Choose category', 'श्रेणी चुनें')}</option>
          {categories.map((item) => <option key={item.id} value={item.id}>{loc(t, item)}</option>)}
        </select></label>
        <label>{t('Completion date', 'पूरा होने की तारीख')}<input type="date" required value={draft.completedOn} onChange={(e) => setDraft({ ...draft, completedOn: e.target.value })} /></label>
        <label>{t('Display order', 'प्रदर्शन क्रम')}<input type="number" required value={draft.displayOrder} onChange={(e) => setDraft({ ...draft, displayOrder: e.target.value })} /></label>
        <label><input type="checkbox" checked={draft.visible} onChange={(e) => setDraft({ ...draft, visible: e.target.checked })} />{t('Public after approval', 'मंज़ूरी के बाद सार्वजनिक')}</label>
        {draft.id && <label><input type="checkbox" checked={draft.replaceMedia} onChange={(e) => setDraft({ ...draft, replaceMedia: e.target.checked })} />{t('Replace existing files', 'पुरानी फ़ाइलें बदलें')}</label>}
        <p>{t('Upload work media you have permission to share.', 'केवल वही फ़ाइलें जोड़ें जिन्हें साझा करने की अनुमति है।')}</p>
        {media.picker}
        <button className="btn primary" disabled={busy}>{t('Save for moderation', 'समीक्षा के लिए सेव करें')}</button>
      </form>}
    </Sheet>
  </section>;
}

export function PartnerReviews() {
  const t = useT();
  const toast = useToast();
  const [rows, setRows] = useState([]);
  const [page, setPage] = useState(0);
  const [reply, setReply] = useState(null);
  const [busy, setBusy] = useState(false);
  const load = () => reviewMediaApi.assigned(page).then(setRows);
  useEffect(() => { load().catch((error) => toast(error.message, 'err')); }, [page]);
  return <section className="card"><h3>{t('Customer reviews', 'ग्राहकों के रिव्यू')}</h3>
    {rows.map((row) => <article key={row.id}><p>★ {row.rating} · {row.comment}</p>
      <AssetGallery assets={row.media} onRefresh={load} />
      {row.provider_response && <p>{row.provider_response}</p>}
      <button className="btn outline sm" onClick={() => setReply({ id: row.id, text: row.provider_response || '' })}>{t('Reply', 'जवाब दें')}</button>
    </article>)}
    <button disabled={!page} onClick={() => setPage(page - 1)}>{t('Previous', 'पिछला')}</button>
    <button disabled={rows.length < 25} onClick={() => setPage(page + 1)}>{t('Next', 'अगला')}</button>
    <Sheet open={!!reply} onClose={() => { if (!busy) setReply(null); }} title={t('Reply to review', 'रिव्यू का जवाब')}>
      {reply && <form className="field" onSubmit={async (event) => {
        event.preventDefault();
        if (busy) return;
        setBusy(true);
        try { await reviewMediaApi.reply(reply.id, reply.text.trim()); setReply(null); await load(); }
        catch (error) { toast(error.message, 'err'); }
        finally { setBusy(false); }
      }}>
        <textarea required maxLength={1000} value={reply.text} onChange={(e) => setReply({ ...reply, text: e.target.value })} />
        <button className="btn primary" disabled={busy || !reply.text.trim()}>{t('Send', 'भेजें')}</button>
      </form>}
    </Sheet>
  </section>;
}
