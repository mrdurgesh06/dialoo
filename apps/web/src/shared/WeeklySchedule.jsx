import React, { useEffect, useState } from 'react';
import { scheduleApi } from './api.js';
import { useT, useToast } from './ui.jsx';

export function WeeklySchedule({ providerId }) {
  const t = useT();
  const toast = useToast();
  const [rows, setRows] = useState(null);
  const [saving, setSaving] = useState(false);
  const [editing, setEditing] = useState(false);
  useEffect(() => {
    let active = true;
    (providerId ? scheduleApi.published(providerId) : scheduleApi.mine()).then((days) => {
      if (active) setRows(days);
    }).catch(() => {});
    return () => { active = false; };
  }, [providerId]);
  const weekdays = [
    t('Monday', 'सोमवार'), t('Tuesday', 'मंगलवार'), t('Wednesday', 'बुधवार'),
    t('Thursday', 'गुरुवार'), t('Friday', 'शुक्रवार'), t('Saturday', 'शनिवार'), t('Sunday', 'रविवार'),
  ];
  if (!rows || providerId && !rows.length) return null;
  const setDay = (weekday, changes) => setRows((days) => days.map((day) => day.weekday === weekday ? { ...day, ...changes } : day));
  return <section className="card">
    <h3>{t('Weekly schedule', 'साप्ताहिक समय')}</h3>
    {rows.length > 0 && !editing && <dl>{rows.map((day) => <div key={day.weekday} className="row between wrap">
      <dt>{weekdays[day.weekday - 1]}</dt><dd>{day.opens ? `${day.opens}–${day.closes}` : t('Closed', 'बंद')}</dd>
    </div>)}</dl>}
    {!providerId && !editing && <button className="btn outline sm" onClick={() => {
      if (!rows.length) setRows(weekdays.map((_, i) => ({ weekday: i + 1, opens: null, closes: null })));
      setEditing(true);
    }}>{t('Edit schedule', 'समय बदलें')}</button>}
    {editing && <form className="field" onSubmit={async (event) => {
      event.preventDefault();
      if (saving) return;
      setSaving(true);
      try { setRows(await scheduleApi.save(rows)); setEditing(false); }
      catch (error) { toast(error.message, 'err'); }
      finally { setSaving(false); }
    }}>
      {rows.map((day) => <div key={day.weekday} className="row wrap gap">
        <label><input type="checkbox" disabled={saving} checked={day.opens !== null} onChange={(e) =>
          setDay(day.weekday, e.target.checked ? { opens: '09:00', closes: '18:00' } : { opens: null, closes: null })} />
          {weekdays[day.weekday - 1]}</label>
        {day.opens !== null && <>
          <input required type="time" disabled={saving} aria-label={t('Opens', 'खुलता है')} value={day.opens} onChange={(e) => setDay(day.weekday, { opens: e.target.value })} />
          <input required type="time" disabled={saving} aria-label={t('Closes', 'बंद होता है')} value={day.closes} onChange={(e) => setDay(day.weekday, { closes: e.target.value })} />
        </>}
      </div>)}
      <button className="btn primary" disabled={saving}>{t('Save schedule', 'समय सेव करें')}</button>
    </form>}
  </section>;
}
