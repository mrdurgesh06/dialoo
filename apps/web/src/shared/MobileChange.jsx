import React, { useState } from 'react';
import { profileApi } from './api.js';
import { Sheet, useT, useToast } from './ui.jsx';

export default function MobileChange({ onChanged }) {
  const t = useT();
  const toast = useToast();
  const [open, setOpen] = useState(false);
  const [mobile, setMobile] = useState('');
  const [challenge, setChallenge] = useState(null);
  const [currentCode, setCurrentCode] = useState('');
  const [newCode, setNewCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const submit = async (event) => {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      if (!challenge) {
        setChallenge(await profileApi.requestMobileChange(mobile.trim()));
      } else {
        await profileApi.verifyMobileChange({ challenge: challenge.id, currentCode, newCode });
        toast(t('Mobile number updated. Sign in again.', 'मोबाइल नंबर बदल गया। फिर साइन इन करें।'), 'ok');
        setOpen(false);
        await onChanged?.();
      }
    } catch (failure) { setError(failure.message); }
    finally { setBusy(false); }
  };
  const reset = () => { setChallenge(null); setCurrentCode(''); setNewCode(''); setError(''); };
  return <>
    <button className="btn outline" onClick={() => { reset(); setMobile(''); setOpen(true); }}>
      {t('Change mobile number', 'मोबाइल नंबर बदलें')}
    </button>
    <Sheet open={open} onClose={() => { if (!busy) setOpen(false); }} title={t('Change mobile number', 'मोबाइल नंबर बदलें')}>
      <form className="field" onSubmit={submit}>
        <label>{t('New mobile number', 'नया मोबाइल नंबर')}<input type="tel" required maxLength={24} disabled={busy || !!challenge}
          value={mobile} onChange={(e) => setMobile(e.target.value)} /></label>
        {challenge && <>
          <p>{t('Enter the separate codes sent to your current and new numbers.', 'अपने मौजूदा और नए नंबर पर आए अलग-अलग कोड दर्ज करें।')}</p>
          <label>{t('Current number code', 'मौजूदा नंबर का कोड')}<input inputMode="numeric" pattern="[0-9]{6}" required maxLength={6}
            value={currentCode} onChange={(e) => setCurrentCode(e.target.value)} /></label>
          <label>{t('New number code', 'नए नंबर का कोड')}<input inputMode="numeric" pattern="[0-9]{6}" required maxLength={6}
            value={newCode} onChange={(e) => setNewCode(e.target.value)} /></label>
          <button type="button" className="btn ghost" disabled={busy} onClick={reset}>{t('Start again', 'फिर शुरू करें')}</button>
        </>}
        {error && <p role="alert">{error}</p>}
        <button className="btn primary" disabled={busy}>{challenge ? t('Verify both codes', 'दोनों कोड सत्यापित करें') : t('Send codes', 'कोड भेजें')}</button>
      </form>
    </Sheet>
  </>;
}
