import React, { useEffect, useRef, useState } from 'react';
import { featureMediaApi } from './api.js';
import { Sheet, useT } from './ui.jsx';

export function useDraftAssets(purpose, enabled = true, bookingId) {
  const [config, setConfig] = useState(null);
  const [files, setFiles] = useState([]);
  const [progress, setProgress] = useState(null);
  const [previewError, setPreviewError] = useState('');
  const upload = useRef(null);
  const t = useT();
  useEffect(() => {
    if (!enabled) return undefined;
    let active = true;
    featureMediaApi.config(purpose).then((data) => { if (active) setConfig(data); }).catch(() => {});
    return () => { active = false; upload.current?.abort(); };
  }, [purpose, enabled]);

  const add = (selected) => {
    const combined = [...files, ...selected];
    const bad = combined.length > (config?.limit ?? 0)
      || combined.filter((file) => file.type === 'video/mp4').length > 2
      || combined.some((file) => {
        const allowed = ['image/jpeg', 'image/png', 'image/webp'];
        return file.type === 'video/mp4'
          ? !config.video || file.size > 25 * 1024 * 1024
          : !allowed.includes(file.type) || file.size > 5 * 1024 * 1024;
      });
    if (bad) {
      setPreviewError(t('Check the file format, size and attachment count.', 'फ़ाइल का प्रकार, आकार और संख्या जाँचें।'));
      return;
    }
    setPreviewError('');
    setFiles(combined);
  };

  const save = async (operation) => {
    if (upload.current) return;
    const controller = new AbortController();
    upload.current = controller;
    const drafts = [];
    try {
      setProgress(0);
      for (const file of files) {
        const result = await featureMediaApi.upload(purpose, file, controller.signal, bookingId);
        drafts.push(result.id);
        setProgress(drafts.length);
      }
      if (controller.signal.aborted) return;
      await operation(drafts);
      setFiles([]);
    } catch (error) {
      if (!controller.signal.aborted) throw error;
    } finally {
      if (drafts.length) await Promise.allSettled(drafts.map((id) => featureMediaApi.discard(purpose, id)));
      upload.current = null;
      setProgress(null);
    }
  };

  const picker = config?.enabled && <div className="field">
    <label>{t('Add files', 'फ़ाइलें जोड़ें')}
      <input type="file" disabled={progress !== null} multiple
        accept={`image/jpeg,image/png,image/webp${config.video ? ',video/mp4' : ''}`}
        onChange={(event) => { add(Array.from(event.target.files)); event.target.value = ''; }} />
    </label>
    {config.video && <label>{t('Record video', 'वीडियो रिकॉर्ड करें')}
      <input type="file" accept="video/mp4" capture="environment" disabled={progress !== null}
        onChange={(event) => { add(Array.from(event.target.files)); event.target.value = ''; }} />
    </label>}
    {previewError && <p role="alert">{previewError}</p>}
    {files.map((file, index) => <div className="row wrap gap" key={index}>
      <LocalPreview file={file} />
      <span>{file.type.startsWith('video/') ? t('Video', 'वीडियो') : t('Photo', 'फ़ोटो')} {index + 1}</span>
      <button type="button" className="btn ghost sm" disabled={progress !== null}
        onClick={() => setFiles(files.filter((_, i) => i !== index))}>{t('Remove', 'हटाएँ')}</button>
    </div>)}
    {progress !== null && files.length > 0 && <>
      <progress value={progress} max={files.length} aria-label={t('Upload progress', 'अपलोड की प्रगति')} />
      <button type="button" className="btn outline sm" onClick={() => upload.current?.abort()}>{t('Cancel upload', 'अपलोड रद्द करें')}</button>
    </>}
  </div>;
  return { picker, save, count: files.length, reset: () => setFiles([]) };
}

function LocalPreview({ file }) {
  const [url, setUrl] = useState(null);
  useEffect(() => {
    const next = URL.createObjectURL(file);
    setUrl(next);
    return () => URL.revokeObjectURL(next);
  }, [file]);
  if (!url) return null;
  return file.type === 'video/mp4'
    ? <video src={url} width="100" controls preload="metadata" />
    : <img src={url} width="64" height="64" alt="" style={{ objectFit: 'cover' }} />;
}

export function AssetGallery({ assets = [], onRefresh }) {
  const t = useT();
  const [activeId, setActiveId] = useState(null);
  const [unavailable, setUnavailable] = useState(null);
  const [zoom, setZoom] = useState(false);
  const [durationFor, setDurationFor] = useState(null);
  const [refreshing, setRefreshing] = useState(false);
  const refreshLock = useRef(false);
  const swipeStart = useRef(null);
  const index = assets.findIndex((asset) => String(asset.id) === activeId);
  const active = assets[index];
  const open = (id) => { setActiveId(String(id)); setUnavailable(null); setZoom(false); };
  const refresh = async () => {
    if (!onRefresh || refreshLock.current) return;
    refreshLock.current = true;
    setRefreshing(true);
    try { await onRefresh(); } catch { /* Keep the failure visible and allow retry. */ }
    finally { refreshLock.current = false; setRefreshing(false); }
  };
  const label = (asset, i) => `${asset.contentType === 'video/mp4' ? t('Video', 'वीडियो') : t('Photo', 'फ़ोटो')} ${i + 1}`;
  return <>
    <div className="row wrap gap">
      {assets.map((asset, i) => <button type="button" className="btn ghost sm" key={asset.id} onClick={() => open(asset.id)} aria-label={label(asset,i)}>
        <MediaThumbnail asset={asset} label={label(asset,i)} />
      </button>)}
    </div>
    <Sheet open={!!active} onClose={() => setActiveId(null)} title={active ? label(active,index) : t('Photo','फ़ोटो')} wide>
      {active && <div key={active.url} onTouchStart={(event) => {
        const touch = event.touches[0];
        swipeStart.current = !zoom && active.contentType !== 'video/mp4' && event.touches.length === 1
          ? [touch.clientX, touch.clientY] : null;
      }} onTouchEnd={(event) => {
        const start = swipeStart.current;
        swipeStart.current = null;
        const touch = event.changedTouches[0];
        if (!start || !touch) return;
        const dx = touch.clientX - start[0];
        if (Math.abs(dx) < 50 || Math.abs(dx) <= Math.abs(touch.clientY - start[1])) return;
        const next = assets[index + (dx < 0 ? 1 : -1)];
        if (next) open(next.id);
      }}>
        {unavailable === active.url ? <div role="status">
          <p>{t('Media could not be opened.', 'मीडिया नहीं खुल सका।')}</p>
          {onRefresh && <button className="btn outline sm" disabled={refreshing} onClick={refresh}>{t('Refresh media', 'मीडिया रीफ़्रेश करें')}</button>}
        </div> : active.contentType === 'video/mp4'
          ? <><video src={active.url} poster={active.thumbnailUrl || undefined} controls playsInline preload="metadata"
              style={{ width:'100%', maxHeight:'70vh' }}
              onLoadedMetadata={(event) => {
                const seconds = Math.floor(event.currentTarget.duration);
                if (Number.isFinite(seconds)) setDurationFor({ url: active.url, seconds });
              }} onError={() => setUnavailable(active.url)} />
              {durationFor?.url === active.url && <small>{t('Duration', 'अवधि')} · {Math.floor(durationFor.seconds / 60)}:{String(durationFor.seconds % 60).padStart(2, '0')}</small>}</>
          : <>
              <div style={{ maxHeight:'70vh', overflow:'auto' }}>
                <img src={active.url} alt={label(active,index)} referrerPolicy="no-referrer"
                  style={{ width:zoom ? '180%' : '100%', maxWidth:zoom ? 'none' : '100%', objectFit:'contain' }}
                  onError={() => setUnavailable(active.url)} />
              </div>
              <button className="btn ghost sm" onClick={() => setZoom(!zoom)}>{zoom ? t('Zoom out','ज़ूम कम करें') : t('Zoom in','ज़ूम बढ़ाएँ')}</button>
            </>}
        {assets.length > 1 && <div className="row gap">
          <button className="btn outline sm" disabled={index === 0} onClick={() => open(assets[index-1].id)}>{t('Previous','पिछला')}</button>
          <button className="btn outline sm" disabled={index === assets.length-1} onClick={() => open(assets[index+1].id)}>{t('Next','अगला')}</button>
        </div>}
      </div>}
    </Sheet>
  </>;
}

function MediaThumbnail({ asset, label }) {
  const src = asset.thumbnailUrl || (asset.contentType === 'video/mp4' ? null : asset.url);
  const [failed, setFailed] = useState(null);
  return src && failed !== src
    ? <img src={src} alt="" width="76" height="76" loading="lazy" decoding="async" referrerPolicy="no-referrer"
        style={{ objectFit:'cover', borderRadius:8 }} onError={() => setFailed(src)} />
    : <span style={{ width:76, minHeight:48, display:'inline-grid', placeItems:'center' }}>{label}</span>;
}
