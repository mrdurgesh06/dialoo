import React, { useEffect, useRef, useState } from 'react';
import { MapPin, Search, X } from 'lucide-react';
import { loadLibrary, mapsConfigured } from '../maps/googleMaps.js';
import { useT, useToast } from '../ui.jsx';
import { useLocation } from './locationContext.js';
import { createPlacesSession } from './placesSession.js';

/**
 * Google Places Autocomplete (New) search box. 400 ms debounce (server-configurable), >= 3 characters, one session token per search,
 * stale answers dropped. Accessible combobox: arrow keys + Enter + Escape. onPick({ lat, lng, placeId, label }).
 */
export default function PlaceSearch({ bias, onPick, debounceMs, autoFocus = false, inputRef, onUnavailable }) {
  const t = useT(); const toast = useToast(); const { debounceMs: cfgMs } = useLocation(); const wait = debounceMs ?? cfgMs ?? 400;
  const [q, setQ] = useState(''); const [list, setList] = useState([]); const [busy, setBusy] = useState(false); const [done, setDone] = useState(false); const [fail, setFail] = useState(false); const [act, setAct] = useState(-1);
  const S = useRef({ session: null, seq: 0 }); const own = useRef(null); const field = inputRef || own;
  const biasKey = bias ? `${bias.lat.toFixed(2)},${bias.lng.toFixed(2)}` : '';

  useEffect(() => {
    const text = q.trim();
    if (text.length < 3) { setList([]); setDone(false); setBusy(false); return undefined; }
    const my = ++S.current.seq;
    const id = setTimeout(async () => {
      setBusy(true); setFail(false);
      try {
        if (!S.current.session) S.current.session = createPlacesSession(await loadLibrary('places'));
        const res = await S.current.session.suggest(text, { bias, lang: document.documentElement.lang });
        if (my !== S.current.seq) return;                         // a newer keystroke is already being searched
        setList(res); setDone(true); setAct(-1);
      } catch { if (my === S.current.seq) { setList([]); setFail(true); onUnavailable?.(); } }
      finally { if (my === S.current.seq) setBusy(false); }
    }, wait);
    return () => clearTimeout(id);
  }, [q, biasKey, wait]); // eslint-disable-line react-hooks/exhaustive-deps

  if (!mapsConfigured()) return null;

  const choose = async (s) => {
    setList([]); setQ(s.text); setDone(false); setBusy(true);
    try { const p = await S.current.session.resolve(s); onPick({ ...p, label: s.main }); setQ(''); }
    catch { toast(t('Could not open that place. Try another.', 'यह जगह नहीं खुली। दूसरी चुनें।'), 'err'); }
    finally { setBusy(false); }
  };
  const key = (e) => {
    if (e.key === 'ArrowDown') { e.preventDefault(); setAct((i) => Math.min(list.length - 1, i + 1)); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); setAct((i) => Math.max(0, i - 1)); }
    else if (e.key === 'Enter' && act >= 0 && list[act]) { e.preventDefault(); choose(list[act]); }
    else if (e.key === 'Escape' && list.length) { e.stopPropagation(); setList([]); }
  };
  const open = list.length > 0;
  return (
    <div className="lp-search" role="combobox" aria-expanded={open} aria-haspopup="listbox" aria-owns="lp-sug">
      <Search size={17} aria-hidden="true" />
      <input ref={field} value={q} onChange={(e) => setQ(e.target.value)} onKeyDown={key} autoFocus={autoFocus} autoComplete="off" enterKeyHint="search"
        placeholder={t('Search area, street or landmark', 'इलाका, गली या लैंडमार्क खोजें')} aria-label={t('Search area, street or landmark', 'इलाका, गली या लैंडमार्क खोजें')} aria-autocomplete="list" aria-controls="lp-sug" aria-activedescendant={act >= 0 ? `lp-o${act}` : undefined} />
      {busy && <span className="lp-spin" aria-hidden="true" />}
      {q && !busy && <button type="button" className="lp-clear" onClick={() => { setQ(''); setList([]); field.current?.focus(); }} aria-label={t('Clear search', 'खोज हटाएँ')}><X size={15} aria-hidden="true" /></button>}
      {open && (
        <ul id="lp-sug" className="lp-sugs" role="listbox">
          {list.map((s, i) => <li key={i} id={`lp-o${i}`} role="option" aria-selected={i === act}><button type="button" className={i === act ? 'act' : ''} onClick={() => choose(s)}><MapPin size={15} aria-hidden="true" /><span><b>{s.main}</b><em>{s.sub}</em></span></button></li>)}
        </ul>
      )}
      {!open && done && !busy && q.trim().length >= 3 && <p className="lp-none" role="status">{t('No places found. Try a nearby landmark or move the map.', 'कोई जगह नहीं मिली। पास का लैंडमार्क खोजें या मैप हिलाएँ।')}</p>}
      {fail && <p className="lp-none" role="status">{t('Search is unavailable right now. You can still move the map or use your current location.', 'खोज अभी उपलब्ध नहीं है। मैप हिला सकते हैं या मौजूदा लोकेशन इस्तेमाल करें।')}</p>}
    </div>
  );
}
