import React from 'react';
import { Sheet, useT } from '../ui.jsx';
import AddressFlow from './AddressFlow.jsx';
import LocationSheet from './LocationSheet.jsx';

/** Mounted once by <LocationProvider>: the selector sheet and the map/details flow. No other component renders a location picker. */
export default function LocationUI({ ui, closeSelector, flow, finishFlow }) {
  const t = useT();
  return (
    <>
      <Sheet open={ui.selector} onClose={closeSelector} title={t('Select service location', 'सर्विस लोकेशन चुनें')} wide className="loc-sheet"><LocationSheet onClose={closeSelector} /></Sheet>
      {flow && <AddressFlow flow={flow} onDone={finishFlow} />}
    </>
  );
}
