import React, { useEffect, useState } from 'react';
import { profileApi } from './api.js';
import { Sheet } from './ui.jsx';

export default function ProfileAppearance({ fallback, lang, partner = false }) {
  const t = (en, hi) => lang === 'hi' ? hi : en;
  const [brokenUrl, setBrokenUrl] = useState(null);
  const [appearance, setAppearance] = useState(null);
  const [avatars, setAvatars] = useState([]);
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    profileApi.appearance().then((next) => { if (active) setAppearance(next); }).catch(() => {});
    return () => { active = false; };
  }, []);

  async function edit() {
    setOpen(true);
    setError('');
    try {
      const [next, choices] = await Promise.all([profileApi.appearance(), profileApi.avatars()]);
      setAppearance(next);
      setAvatars(choices);
    } catch (e) {
      setError(e.message);
    }
  }

  async function save(operation) {
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      setAppearance(await operation());
    } catch (e) {
      setError(e.message);
    } finally {
      setBusy(false);
    }
  }

  const image = appearance?.url && appearance.url !== brokenUrl
    ? <img className="avatar xl" src={appearance.url} alt="" onError={() => setBrokenUrl(appearance.url)} referrerPolicy="no-referrer" style={{ objectFit: 'cover' }} />
    : fallback;

  return (
    <div>
      {image}
      <button type="button" className="btn ghost sm" onClick={edit}>{t('Change profile image', 'प्रोफ़ाइल फ़ोटो बदलें')}</button>
      <Sheet open={open} onClose={() => { if (!busy) setOpen(false); }} title={t('Profile image', 'प्रोफ़ाइल फ़ोटो')}>
        {error && <p role="alert">{error}</p>}
        {appearance?.uploadsEnabled && <label className="field">
          {t('Select a JPG or PNG up to 5 MB', 'अधिकतम 5 MB की JPG या PNG फ़ोटो चुनें')}
          <input type="file" disabled={busy} accept="image/jpeg,image/png" onChange={(e) => {
            const file = e.target.files[0];
            e.target.value = '';
            if (file) save(() => profileApi.uploadPhoto(file));
          }} />
        </label>}
        {partner && appearance?.personalPhoto && <label>
          <input type="checkbox" checked={!!appearance.publishPhoto} disabled={busy}
            onChange={(e) => save(() => profileApi.publishPhoto(e.target.checked))} />
          {t('Share this photo in your partner profile and booking views', 'यह फ़ोटो पार्टनर प्रोफ़ाइल और बुकिंग में दिखाएँ')}
        </label>}
        <div className="row wrap gap">
          {appearance?.personalPhoto && <button className="btn outline sm" disabled={busy} onClick={() => save(profileApi.removePhoto)}>
            {t('Remove photo', 'फ़ोटो हटाएँ')}
          </button>}
          <button className="btn outline sm" disabled={busy} onClick={() => save(() => profileApi.chooseAvatar(null))}>
            {t('Use default', 'डिफ़ॉल्ट इस्तेमाल करें')}
          </button>
        </div>
        <div className="row wrap gap">
          {avatars.filter((avatar) => avatar.url).map((avatar) => (
            <button key={avatar.id} className="btn outline sm" aria-pressed={appearance?.avatarId === avatar.id && !appearance.personalPhoto}
              disabled={busy} onClick={() => save(() => profileApi.chooseAvatar(avatar.id))}>
              <img src={avatar.url} width="48" height="48" alt="" referrerPolicy="no-referrer" style={{ objectFit: 'cover' }} />
              {lang === 'hi' && avatar.nameHi ? avatar.nameHi : avatar.name}
            </button>
          ))}
        </div>
      </Sheet>
    </div>
  );
}
