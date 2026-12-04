import React, { useEffect, useRef, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { useToast } from '../../shared/ui.jsx';
import { Card } from './OperationsPages.jsx';

const KINDS = [
  ['BANNER', 'Banners', 'CATALOG_MANAGE'],
  ['AVATAR', 'Avatars', 'CATALOG_MANAGE'],
  ['PORTFOLIO', 'Portfolio', 'CATALOG_MANAGE'],
  ['REVIEW', 'Reviews', 'CATALOG_MANAGE'],
  ['ORPHAN', 'Expired catalog media', 'CATALOG_MANAGE'],
  ['BANNER_ORPHAN', 'Retired banner artwork', 'CATALOG_MANAGE'],
  ['PROFILE_ORPHAN', 'Unreferenced profile and avatar artwork', 'USER_VIEW'],
  ['BOOKING_ORPHAN', 'Expired booking and work evidence drafts', 'BOOKING_VIEW'],
  ['COMPLAINT_ORPHAN', 'Expired complaint drafts', 'BOOKING_VIEW'],
  ['COMPLAINT', 'Complaint evidence', 'BOOKING_VIEW'],
  ['BOOKING', 'Booking attachments', 'BOOKING_VIEW'],
  ['WORK', 'Before and after evidence', 'BOOKING_VIEW'],
  ['PROFILE', 'Profile photos', 'USER_VIEW'],
];

export default function MediaLibrary({ can, go }) {
  const toast = useToast();
  const previewDialog = useRef(null);
  const confirmDialog = useRef(null);
  const editDialog = useRef(null);
  const [edit, setEdit] = useState(null);
  const [selection, setSelection] = useState([]);
  const [orphan, setOrphan] = useState(null);
  const [hold, setHold] = useState(true);
  const [saving, setSaving] = useState(false);
  const [version, setVersion] = useState(0);
  const manageEvidence = can('BOOKING_VIEW') && can('BOOKING_MANAGE');
  const manageCatalog = can('CATALOG_MANAGE');
  const retentionGroup = (kind) => kind === 'COMPLAINT' && manageEvidence ? 'complaint' :
    ['PORTFOLIO', 'REVIEW'].includes(kind) && manageCatalog ? 'catalog' : null;
  const selectedGroup = selection.length ? retentionGroup(selection[0].kind) : null;
  const canEdit = (kind) => ['BANNER', 'AVATAR', 'PORTFOLIO', 'REVIEW'].includes(kind) ? manageCatalog :
    ['BOOKING', 'WORK', 'COMPLAINT'].includes(kind) && manageEvidence;
  const [preview, setPreview] = useState(null);
  const [filters, setFilters] = useState({ type: 'ALL' });
  const [page, setPage] = useState(0);
  const [rows, setRows] = useState(null);
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    let active = true;
    setRows(null);
    setSelection([]);
    setFailed(false);
    adminApi.mediaLibrary({ ...filters, page }).then((items) => {
      if (active) setRows(items);
    }).catch((error) => {
      if (active) {
        setFailed(true);
        toast(error.message, 'err');
      }
    });
    return () => { active = false; };
  }, [filters, page, version]);
  useEffect(() => {
    if (preview) previewDialog.current.showModal();
  }, [preview]);
  const applyHold = async () => {
    setSaving(true);
    try {
      if (orphan) await adminApi.retireMediaOrphan(orphan.kind, orphan.id);
      const ids = selection.map((item) => item.id);
      const result = orphan ? null : await (selectedGroup === 'complaint'
        ? adminApi.setComplaintEvidenceHold(ids, hold) : adminApi.setCatalogMediaHold(ids, hold));
      confirmDialog.current.close();
      setVersion((value) => value + 1);
      toast(orphan ? 'Media queued for cleanup' : `${result.updated} media item(s) updated`, 'ok');
    } catch (error) {
      toast(error.message, 'err');
    } finally {
      setSaving(false);
    }
  };
  const openEdit = (item, mode = 'metadata') => {
    setEdit({ item, mode });
    editDialog.current.showModal();
  };

  const saveEdit = async (event) => {
    event.preventDefault();
    if (saving) return;
    const data = new FormData(event.currentTarget);
    const { item, mode } = edit;
    setSaving(true);
    try {
      if (mode === 'replace') {
        const file = data.get('file');
        if (!file?.size) return;
        if (item.kind === 'BANNER') await adminApi.uploadBannerImage(item.record_id, item.id.split(':')[1], file);
        else if (item.kind === 'AVATAR') await adminApi.replaceAvatar(item.record_id, file);
        else await adminApi.replacePortfolioMedia(item.id, file);
      } else if (mode === 'visibility') {
        await adminApi.setMediaVisibility(item.kind, item.record_id, !item.active);
      } else await adminApi.editMediaMetadata(item.kind, item.id, Object.fromEntries(data));
      editDialog.current.close();
      setVersion((value) => value + 1);
      toast('Media changes saved', 'ok');
    } catch (error) {
      toast(error.message, 'err');
    } finally {
      setSaving(false);
    }
  };

  return <Card title="Media library">
    <div className="row gap">
      {can('AUDIT_VIEW') && <button type="button" onClick={() => go('security')}>Audit history</button>}
      {can('SETTINGS_MANAGE') && <button type="button" onClick={() => go('settings')}>Retention policy settings</button>}
    </div>
    <form className="row gap" onSubmit={(event) => {
      event.preventDefault();
      setPage(0);
      setFilters(Object.fromEntries([...new FormData(event.currentTarget)].filter(([, value]) => value)));
    }}>
      <label>Feature<select name="type">
        <option value="ALL">All accessible features</option>
        {KINDS.filter(([, , permission]) => can(permission)).map(([code, label]) => <option value={code} key={code}>{label}</option>)}
      </select></label>
      <label>Asset or record<input name="search" maxLength={80} /></label>
      <label>Owner ID<input name="owner" type="number" min="1" step="1" /></label>
      <label>MIME type<select name="mime">
        <option value="">Any</option><option>image/jpeg</option><option>image/png</option><option>image/webp</option><option>video/mp4</option>
      </select></label>
      <label>Retention hold<select name="hold">
        <option value="">Any</option><option value="true">On hold</option><option value="false">Default policy</option>
      </select></label>
      <label>Uploaded from<input name="from" type="date" /></label>
      <label>Uploaded through<input name="through" type="date" /></label>
      <button className="adm-btn" type="submit">Apply filters</button>
    </form>
    {failed ? <p role="alert">Media could not be loaded.</p> : !rows ? <p role="status">Loading media…</p> : !rows.length ? <p>No media matched these filters.</p> : (
      <div className="table-wrap"><table className="adm-table">
        <thead><tr>{(manageEvidence || manageCatalog) && <th>Select media</th>}<th>Preview</th><th>Feature</th><th>Asset</th><th>Record</th><th>Owner</th><th>Uploaded</th><th>MIME type</th><th>Bytes</th><th>Retention</th><th>Actions</th></tr></thead>
        <tbody>{rows.map((item) => <tr key={`${item.kind}:${item.id}:${item.record_id}`}>
          {(manageEvidence || manageCatalog) && <td>{retentionGroup(item.kind) && <input type="checkbox"
            aria-label={`Select ${item.kind} ${item.id}`} checked={selection.some((row) => row.id === item.id)}
            disabled={!!selectedGroup && retentionGroup(item.kind) !== selectedGroup}
            onChange={(event) => setSelection(event.target.checked ? [...selection, item] : selection.filter((row) => row.id !== item.id))} />}</td>}
          <td>{item.url ? <button type="button" onClick={() => setPreview(item)} aria-label={`Preview ${item.kind} ${item.id}`}>
            {item.thumbnail_url || item.content_type?.startsWith('image/') ?
              <img src={item.thumbnail_url || item.url} loading="lazy" width="56" height="40" alt="" referrerPolicy="no-referrer" /> : 'Play video'}
          </button> : '—'}</td>
          <td>{KINDS.find(([kind]) => kind === item.kind)?.[1]}</td>
          <td>{item.display_label && <><b>{item.display_label}</b><br /></>}{item.id}</td><td>{item.record_id}</td><td>{item.owner_id ?? '—'}</td>
          <td>{item.created_at}</td><td>{item.content_type}</td><td>{item.size_bytes ?? '—'}</td><td>{['COMPLAINT','PORTFOLIO','REVIEW'].includes(item.kind) ? (item.retention_hold ? 'On hold' : 'Default policy') : '—'}</td>
          <td>{(item.kind === 'ORPHAN' || (manageEvidence && ['BOOKING_ORPHAN', 'COMPLAINT_ORPHAN'].includes(item.kind))) &&
            <button onClick={() => { setOrphan(item); confirmDialog.current.showModal(); }}>Queue cleanup</button>}
            {/_ORPHAN$/.test(item.kind) && 'Scheduled cleanup'}
            {canEdit(item.kind) && <button onClick={() => openEdit(item)}>Edit metadata</button>}
            {manageCatalog && !item.retention_hold && ['BANNER', 'AVATAR', 'PORTFOLIO'].includes(item.kind) &&
              <button onClick={() => openEdit(item, 'replace')}>Replace file</button>}
            {manageCatalog && item.active != null && <button onClick={() => openEdit(item, 'visibility')}>
              {item.active ? 'Deactivate' : 'Activate'}
            </button>}
          </td>
        </tr>)}</tbody>
      </table></div>
    )}
    <div className="row gap">
      <button disabled={!page || !rows} onClick={() => setPage(page - 1)}>Previous</button>
      <button disabled={!rows || rows.length < 25} onClick={() => setPage(page + 1)}>Next</button>
    </div>
    {(manageEvidence || manageCatalog) && <div className="row gap">
      <button disabled={!selection.length} onClick={() => { setHold(true); confirmDialog.current.showModal(); }}>Place retention hold</button>
      <button disabled={!selection.length} onClick={() => { setHold(false); confirmDialog.current.showModal(); }}>Release retention hold</button>
    </div>}
    <dialog ref={confirmDialog} onClose={() => setOrphan(null)} aria-label="Confirm media management action">
      {orphan ? <p>Queue this expired, unreferenced asset for permanent cleanup?</p> : <><p>{hold ? 'Place a hold on' : 'Return to the default retention policy for'} {selection.length} selected evidence item(s)?</p>
      <ul>{selection.map((item) => <li key={item.id}>{item.display_label || item.id} (record {item.record_id})</li>)}</ul>
      {selectedGroup === 'complaint' && <p>Time-based expiry only applies to closed complaints.</p>}</>}
      <div className="row gap">
        <button disabled={saving} onClick={() => confirmDialog.current.close()}>Cancel</button>
        <button disabled={saving} onClick={applyHold}>Confirm</button>
      </div>
    </dialog>
    <dialog ref={editDialog} onClose={() => setEdit(null)} aria-label="Manage media">
      {edit && <form key={edit.item.id} onSubmit={saveEdit}>
        {edit.mode === 'visibility' ? <p>{edit.item.active ? 'Deactivate' : 'Activate'} this {edit.item.kind.toLowerCase()}?</p> : edit.mode === 'replace' ? <><label>Replacement file<input required name="file" type="file"
          accept={edit.item.kind === 'PORTFOLIO' ? 'image/jpeg,image/png,image/webp,video/mp4' : 'image/jpeg,image/png'} /></label>
          {edit.item.kind === 'PORTFOLIO' && <p>The portfolio returns to moderation after replacement.</p>}</> : <>
          <label>Display label<input name="displayLabel" maxLength={120} defaultValue={edit.item.display_label || ''} /></label>
          <label>Description<textarea name="description" maxLength={1000} defaultValue={edit.item.description || ''} /></label>
          <label>Administrative note<textarea name="staffNote" maxLength={1000} defaultValue={edit.item.staff_note || ''} /></label>
        </>}
        <div className="row gap">
          <button type="button" disabled={saving} onClick={() => editDialog.current.close()}>Cancel</button>
          <button type="submit" disabled={saving}>Save</button>
        </div>
      </form>}
    </dialog>
    <dialog ref={previewDialog} onClose={() => setPreview(null)} aria-label="Media preview">
      <form method="dialog"><button type="submit" autoFocus>Close preview</button></form>
      {preview?.content_type === 'video/mp4' ? <video src={preview.url} controls preload="metadata" style={{ maxWidth: '85vw', maxHeight: '78vh' }} /> :
        preview && <img src={preview.url} referrerPolicy="no-referrer" alt="Selected media" style={{ maxWidth: '85vw', maxHeight: '78vh' }} />}
    </dialog>
  </Card>;
}
