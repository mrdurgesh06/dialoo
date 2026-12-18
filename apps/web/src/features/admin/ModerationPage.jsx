import React, { useEffect, useState } from 'react';
import { adminApi } from '../../shared/api.js';
import { AssetGallery } from '../../shared/FeatureMedia.jsx';
import { useToast } from '../../shared/ui.jsx';
import { Card } from './OperationsPages.jsx';

export default function ModerationPage({ can, portfolio = false }) {
  const access = can('CATALOG_MANAGE');
  const toast = useToast();
  const statuses = portfolio ? ['PENDING', 'APPROVED', 'REJECTED'] : ['PUBLISHED', 'HIDDEN'];
  const [state, setState] = useState(statuses[0]);
  const [page, setPage] = useState(0);
  const [rows, setRows] = useState([]);
  const [busy, setBusy] = useState(false);
  const load = () => (portfolio ? adminApi.portfolio({ moderation: state, page }) : adminApi.reviews({ status: state, page }))
    .then(setRows).catch((error) => toast(error.message, 'err'));
  useEffect(() => { if (access) load(); }, [state, page, access]);

  async function decide(id, next) {
    if (busy) return;
    setBusy(true);
    try {
      if (portfolio) await adminApi.moderatePortfolio(id, next);
      else await adminApi.moderateReview(id, next);
      await load();
    } catch (error) { toast(error.message, 'err'); }
    finally { setBusy(false); }
  }
  if (!access) return <p>Catalog permission is required.</p>;
  return <Card title={portfolio ? 'Portfolio moderation' : 'Review moderation'}>
    <label>Status<select value={state} onChange={(e) => { setPage(0); setState(e.target.value); }}>
      {statuses.map((status) => <option key={status}>{status}</option>)}
    </select></label>
    {rows.map((row) => <section key={row.id}>
      <h4>{row.business_name} · {portfolio ? row.title : `★ ${row.rating}`}</h4>
      <p>{portfolio ? row.description : row.comment}</p>
      <AssetGallery assets={row.media} onRefresh={load} />
      {(portfolio ? ['APPROVED', 'REJECTED'] : statuses).filter((status) => status !== state).map((status) =>
        <button key={status} className="adm-btn sm" disabled={busy} onClick={() => decide(row.id, status)}>{status}</button>)}
    </section>)}
    <div className="row gap">
      <button disabled={!page} onClick={() => setPage(page - 1)}>Previous</button>
      <button disabled={rows.length < 25} onClick={() => setPage(page + 1)}>Next</button>
    </div>
  </Card>;
}
