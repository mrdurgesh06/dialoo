import React, { useEffect, useRef, useState } from 'react';
import { Briefcase, Building2, Check, EllipsisVertical, Home, MapPin, Pencil, Star, Store, Tractor, Trash2 } from 'lucide-react';
import { Sheet, useT } from '../ui.jsx';

const ICON = { HOME: Home, OFFICE: Briefcase, FARM: Tractor, SHOP: Store, OTHER: Building2 };
export const addressTitle = (a, t) => (a.label === 'OTHER' ? (a.custom_label || t('Other', 'अन्य')) : ({ HOME: t('Home', 'घर'), OFFICE: t('Office', 'ऑफ़िस'), FARM: t('Farm', 'खेत'), SHOP: t('Shop', 'दुकान') }[a.label] || a.label));
export const addressShort = (a) => [a.locality, a.city].filter((x, i, l) => x && l.indexOf(x) === i).join(', ') || a.address_line;

/** Small confirmation dialog (replaces window.confirm, which is not styled, not translated and blocked in some WebViews). */
export function ConfirmDialog({ open, title, text, confirmText, danger, busy, onConfirm, onCancel }) {
  const t = useT();
  return (
    <Sheet open={open} onClose={onCancel} title={title}>
      <p className="muted">{text}</p>
      <div className="row gap end" style={{ marginTop: 14 }}>
        <button type="button" className="btn outline" onClick={onCancel} disabled={busy}>{t('Cancel', 'रद्द करें')}</button>
        <button type="button" className={`btn ${danger ? 'danger' : 'primary'}`} onClick={onConfirm} disabled={busy} autoFocus>{busy ? t('Please wait…', 'कृपया रुकें…') : confirmText}</button>
      </div>
    </Sheet>
  );
}

/** Saved address card. onSelect makes it the active choice; the kebab menu holds default / edit / delete. */
export default function AddressCard({ a, selected, onSelect, onEdit, onDelete, onDefault, compact }) {
  const t = useT(); const Icon = ICON[a.label] || MapPin;
  const [menu, setMenu] = useState(false); const box = useRef(null);
  useEffect(() => {
    if (!menu) return undefined;
    const off = (e) => { if (!box.current?.contains(e.target)) setMenu(false); };
    const esc = (e) => { if (e.key === 'Escape') setMenu(false); };
    document.addEventListener('pointerdown', off); document.addEventListener('keydown', esc);
    return () => { document.removeEventListener('pointerdown', off); document.removeEventListener('keydown', esc); };
  }, [menu]);
  const needs = !!(a.needs_confirmation || a.latitude == null);
  return (
    <div className={`ac ${selected ? 'on' : ''}`}>
      <button type="button" className="ac-main" onClick={() => onSelect?.(a)} aria-pressed={selected}>
        <span className="ac-ico"><Icon size={18} aria-hidden="true" /></span>
        <span className="ac-body">
          <span className="ac-top"><b>{addressTitle(a, t)}</b>{a.is_default && <em className="ac-chip"><Star size={11} aria-hidden="true" />{t('Default', 'डिफ़ॉल्ट')}</em>}{selected && <em className="ac-chip sel"><Check size={11} aria-hidden="true" />{t('Selected', 'चुना हुआ')}</em>}</span>
          <span className="ac-line">{compact ? addressShort(a) : a.address_line}</span>
          {!compact && a.landmark && <span className="ac-sub">{t('Landmark', 'लैंडमार्क')}: {a.landmark}</span>}
          {!compact && a.contact_name && <span className="ac-sub">{a.contact_name}{a.contact_phone ? ` · ${a.contact_phone}` : ''}</span>}
          {needs && <span className="ac-warn">{t('Set the exact map pin to use this address', 'इस पते के लिए सही मैप पिन सेट करें')}</span>}
        </span>
      </button>
      {(onEdit || onDelete || onDefault) && (
        <div className="ac-actions" ref={box}>
          {onEdit && <button type="button" className="icon-btn" onClick={() => onEdit(a)} aria-label={t('Edit address', 'पता बदलें')}><Pencil size={16} aria-hidden="true" /></button>}
          <button type="button" className="icon-btn" onClick={() => setMenu((m) => !m)} aria-haspopup="menu" aria-expanded={menu} aria-label={t('More options', 'और विकल्प')}><EllipsisVertical size={16} aria-hidden="true" /></button>
          {menu && (
            <div className="ac-menu" role="menu">
              {!a.is_default && onDefault && <button type="button" role="menuitem" onClick={() => { setMenu(false); onDefault(a); }}><Star size={14} aria-hidden="true" />{t('Set as default', 'डिफ़ॉल्ट बनाएँ')}</button>}
              {onEdit && <button type="button" role="menuitem" onClick={() => { setMenu(false); onEdit(a); }}><Pencil size={14} aria-hidden="true" />{t('Edit', 'बदलें')}</button>}
              {onDelete && <button type="button" role="menuitem" className="bad" onClick={() => { setMenu(false); onDelete(a); }}><Trash2 size={14} aria-hidden="true" />{t('Delete', 'हटाएँ')}</button>}
            </div>
          )}
        </div>
      )}
    </div>
  );
}
