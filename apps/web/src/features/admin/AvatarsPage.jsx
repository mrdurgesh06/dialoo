import React, { useEffect, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { Sheet, Spinner, useToast } from '../../shared/ui.jsx';
import { Card } from './OperationsPages.jsx';

export default function AvatarsPage({ can }) {
  const toast = useToast();
  const allowed = can('CATALOG_MANAGE');
  const [rows, setRows] = useState(null);
  const [draft, setDraft] = useState(null);
  const [file, setFile] = useState(null);
  const [busy, setBusy] = useState(false);

  const load = () => adminApi.avatars().then(setRows).catch((error) => {
    setRows([]);
    toast(error.message, 'err');
  });
  useEffect(() => { if (allowed) load(); }, [allowed]);

  const edit = (avatar) => {
    setFile(null);
    setDraft(avatar);
  };
  const save = async (event) => {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    try {
      const { name, nameHi, category, audience, displayOrder, active } = draft;
      const body = { name, nameHi, category, audience, displayOrder: Number(displayOrder), active };
      if (draft.id) {
        if (file) await adminApi.replaceAvatar(draft.id, file);
        await adminApi.editAvatar(draft.id, body);
      } else {
        await adminApi.createAvatar(body, file);
      }
      setDraft(null);
      load();
    } catch (error) {
      toast(error.message, 'err');
    } finally {
      setBusy(false);
    }
  };

  if (!allowed) return <p>Catalog permission is required.</p>;
  if (!rows) return <Spinner />;
  return (
    <Card title="Avatar library" action={<button type="button" className="adm-btn" onClick={() => edit({
      name: '', nameHi: '', category: '', audience: 'BOTH', active: true, displayOrder: 100,
    })}>Add avatar</button>}>
      <div className="row wrap gap">
        {rows.map((row) => <button className="adm-btn ghost" key={row.id} onClick={() => edit(row)}>
          {row.url && <img src={row.url} width="48" height="48" alt="" referrerPolicy="no-referrer" />}
          {row.name} · {row.audience}{row.active ? '' : ' · Inactive'}
        </button>)}
      </div>
      <Sheet open={!!draft} onClose={() => { if (!busy) setDraft(null); }} title={draft?.id ? 'Edit avatar' : 'New avatar'}>
        {draft && <form className="adm-form" onSubmit={save}>
          <label>Name<input required maxLength={100} value={draft.name} onChange={(e) => setDraft({ ...draft, name: e.target.value })} /></label>
          <label>Hindi name<input maxLength={100} value={draft.nameHi || ''} onChange={(e) => setDraft({ ...draft, nameHi: e.target.value })} /></label>
          <label>Category<input required maxLength={60} value={draft.category} onChange={(e) => setDraft({ ...draft, category: e.target.value })} /></label>
          <label>Audience<select value={draft.audience} onChange={(e) => setDraft({ ...draft, audience: e.target.value })}>
            <option value="BOTH">All accounts</option><option value="CUSTOMER">Customers</option><option value="PROVIDER">Partners</option>
          </select></label>
          <label>Order<input type="number" required value={draft.displayOrder} onChange={(e) => setDraft({ ...draft, displayOrder: e.target.value })} /></label>
          <label className="chk"><input type="checkbox" checked={draft.active} onChange={(e) => setDraft({ ...draft, active: e.target.checked })} />Active</label>
          <label>Artwork<input type="file" required={!draft.id} accept="image/jpeg,image/png" onChange={(e) => setFile(e.target.files[0] || null)} /></label>
          <button className="adm-btn" disabled={busy}>Save</button>
        </form>}
      </Sheet>
    </Card>
  );
}
