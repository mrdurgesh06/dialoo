import React, { useEffect, useRef, useState } from 'react';
import { featureMediaApi } from './api.js';
import { Sheet, useT } from './ui.jsx';

export function useDraftAssets(purpose) {
  const [config, setConfig] = useState(null);
  const [files, setFiles] = useState([]);
  const [progress, setProgress] = useState(null);
  const [previewError, setPreviewError] = useState('');
  const upload = useRef(null);
  const t = useT();
  useEffect(() => {
    let active = true;
    featureMediaApi.config(purpose).then((data) => { if (active) setConfig(data); }).catch(() => {});
    return () => { active = false; upload.current?.abort(); };
  }, [purpose]);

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
        const result = await featureMediaApi.upload(purpose, file, controller.signal);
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
      <span>{file.name}</span>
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

export function AssetGallery({ assets = [] }) {
  const t = useT();
  const [active, setActive] = useState(null);
  return <>
    <div className="row wrap gap">
      {assets.map((asset, index) => asset.contentType === 'video/mp4'
        ? <video key={asset.id} src={asset.url} poster={asset.thumbnailUrl || undefined} controls playsInline preload="metadata" width="220"
            aria-label={`${t('Video', 'वीडियो')} ${index + 1}`} style={{ maxWidth: '100%' }} />
        : <button type="button" className="btn ghost sm" key={asset.id} onClick={() => setActive(asset)}
            aria-label={`${t('Open photo', 'फ़ोटो खोलें')} ${index + 1}`}>
            <img src={asset.thumbnailUrl || asset.url} alt="" width="88" height="88" loading="lazy" referrerPolicy="no-referrer" style={{ objectFit: 'cover' }} />
          </button>)}
    </div>
    <Sheet open={!!active} onClose={() => setActive(null)} title={t('Photo', 'फ़ोटो')} wide>
      {active && <img src={active.url} alt={t('Selected photo', 'चुनी गई फ़ोटो')} referrerPolicy="no-referrer"
        style={{ width: '100%', maxHeight: '75vh', objectFit: 'contain' }} />}
    </Sheet>
  </>;
}
