import React from 'react';
import { useT } from '../ui.jsx';
import { useLocation } from './locationContext.js';

/** Shown instead of a silent empty list when the saved-address request failed. */
export default function AddressesError() {
  const t = useT(); const { addressesError, store } = useLocation();
  if (!addressesError) return null;
  return (
    <div className="lp-warn bad" role="alert">
      <span>{t('Could not load your saved addresses.', 'आपके सेव किए पते लोड नहीं हो पाए।')}</span>{' '}
      <button type="button" className="link" onClick={() => store.reloadAddresses()}>{t('Try again', 'फिर कोशिश करें')}</button>
    </div>
  );
}
