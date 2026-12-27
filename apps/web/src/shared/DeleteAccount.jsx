import React, { useState } from 'react';
import { profileApi } from './api.js';
import { Sheet, useT, useToast } from './ui.jsx';
import { go } from './router.js';

/** "Delete account" button + confirmation sheet. The user must type DELETE. */
export default function DeleteAccount({ onDeleted }) {
  const t = useT();
  const toast = useToast();
  const [open, setOpen] = useState(false);
  const [typed, setTyped] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const ready = typed.trim().toUpperCase() === 'DELETE';
  const submit = async (event) => {
    event.preventDefault();
    if (busy || !ready) return;
    setBusy(true);
    setError('');
    try {
      await profileApi.deleteAccount();
      toast(t('Your Dialoo account has been deleted.', 'आपका Dialoo अकाउंट मिटा दिया गया है।'), 'ok');
      setOpen(false);
      await onDeleted?.();
    } catch (failure) { setError(failure.message); }
    finally { setBusy(false); }
  };
  return <>
    <button className="btn ghost block" style={{ color: "var(--red)" }} onClick={() => { setTyped(''); setError(''); setOpen(true); }}>
      {t('Delete account', 'अकाउंट मिटाएँ')}
    </button>
    <Sheet open={open} onClose={() => { if (!busy) setOpen(false); }} title={t('Delete your Dialoo account?', 'अपना Dialoo अकाउंट मिटाएँ?')}>
      <form className="field" onSubmit={submit}>
        <p>{t('This permanently removes your name, mobile number, email, saved addresses, favourites, profile photo and notifications, and closes your Partner listing if you have one. You will be signed out.',
          'इससे आपका नाम, मोबाइल नंबर, ईमेल, सेव पते, पसंदीदा, प्रोफ़ाइल फ़ोटो और सूचनाएँ हमेशा के लिए हट जाएँगी, और अगर आप पार्टनर हैं तो आपकी लिस्टिंग बंद हो जाएगी। आप साइन आउट हो जाएँगे।')}</p>
        <p className="muted">{t('Past bookings, payments and reviews are kept without your name where the law requires. Active bookings must be completed or cancelled first. This cannot be undone.',
          'पुरानी बुकिंग, भुगतान और रिव्यू कानून के अनुसार आपके नाम के बिना रखे जाते हैं। चालू बुकिंग पहले पूरी या रद्द करें। इसे वापस नहीं किया जा सकता।')}{' '}
          <a href="#/delete-account" onClick={(e) => { e.preventDefault(); setOpen(false); go('/delete-account'); }}>{t('Details', 'पूरी जानकारी')}</a></p>
        <label>{t('Type DELETE to confirm', 'पुष्टि के लिए DELETE लिखें')}
          <input autoComplete="off" autoCapitalize="characters" maxLength={10} value={typed} disabled={busy} onChange={(e) => setTyped(e.target.value)} /></label>
        {error && <p role="alert">{error}</p>}
        <button className="btn danger block" disabled={busy || !ready}>{busy ? t('Deleting…', 'मिटा रहे हैं…') : t('Delete my account', 'मेरा अकाउंट मिटाएँ')}</button>
      </form>
    </Sheet>
  </>;
}
