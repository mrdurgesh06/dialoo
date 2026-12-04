import React, { useEffect, useState } from 'react';
import { adminApi, customerApi, providerApi } from './api.js';
import { dateTime, useT } from './ui.jsx';

let pendingPhotoConfig;
function loadPhotoConfig() {
  pendingPhotoConfig ??= providerApi.workPhotoConfig().finally(() => { pendingPhotoConfig = null; });
  return pendingPhotoConfig;
}

export default function BookingPhotoGallery({ bookingId, admin = false, workStage = null }) {
  const t = useT();
  const [result, setResult] = useState(null);
  const [loading, setLoading] = useState(false);
  const [uploadEnabled, setUploadEnabled] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [uploadError, setUploadError] = useState('');

  useEffect(() => {
    setResult(null);
    setLoading(false);
  }, [bookingId]);

  useEffect(() => {
    if (!workStage) return undefined;
    let active = true;
    loadPhotoConfig().then((config) => {
      if (active) setUploadEnabled(config.enabled);
    }).catch(() => {});
    return () => { active = false; };
  }, [workStage]);

  const load = async () => {
    setLoading(true);
    try {
      const api = admin ? adminApi : customerApi;
      const photos = await api.bookingPhotos(bookingId);
      setResult({ bookingId, photos });
    } catch {
      setResult({ bookingId, error: true });
    } finally {
      setLoading(false);
    }
  };

  const upload = async (event) => {
    const file = event.target.files[0];
    event.target.value = '';
    if (!file || uploading || !workStage) return;
    if (!['image/jpeg', 'image/png'].includes(file.type) || file.size > 5 * 1024 * 1024) {
      setUploadError(t('Choose JPG or PNG up to 5 MB.', 'अधिकतम 5 MB की JPG या PNG फ़ोटो चुनें।'));
      return;
    }
    setUploading(true);
    setUploadError('');
    try {
      await providerApi.uploadWorkPhoto(bookingId, workStage, file);
      await load();
    } catch (error) {
      setUploadError(error.message);
    } finally {
      setUploading(false);
    }
  };

  const current = result?.bookingId === bookingId ? result : null;
  const groups = [
    ['ATTACHMENT', t('Booking attachments', 'बुकिंग की फ़ोटो')],
    ['BEFORE', t('Before work', 'काम से पहले')],
    ['AFTER', t('After work', 'काम के बाद')],
  ];

  return (
    <div>
      {uploadEnabled && workStage && <label className="field">
        {workStage === 'BEFORE' ? t('Add before-work photo', 'काम से पहले की फ़ोटो जोड़ें') : t('Add after-work photo', 'काम के बाद की फ़ोटो जोड़ें')}
        <input type="file" accept="image/jpeg,image/png" disabled={uploading} onChange={upload} />
        {uploading && <small role="status">{t('Uploading…', 'अपलोड हो रही है…')}</small>}
      </label>}
      {uploadError && <p role="alert">{uploadError}</p>}
      <button type="button" className="btn outline sm" onClick={load} disabled={loading || uploading}>
        {loading ? t('Loading photos…', 'फ़ोटो लोड हो रही हैं…') : current?.photos?.length
          ? t('Refresh booking photos', 'बुकिंग की फ़ोटो रीफ़्रेश करें')
          : t('View booking photos', 'बुकिंग की फ़ोटो देखें')}
      </button>
      {current?.error && <p role="alert">{t('Photos could not be loaded.', 'फ़ोटो लोड नहीं हो सकीं।')}</p>}
      {current?.photos?.length === 0 && <p>{t('No booking photos.', 'बुकिंग की कोई फ़ोटो नहीं है।')}</p>}
      {!!current?.photos?.length && (
        <div className="row wrap gap">
          {groups.map(([purpose, title]) => {
            const photos = current.photos.filter((photo) => (photo.purpose || 'ATTACHMENT') === purpose);
            return photos.length > 0 && <section key={purpose}>
              <h4>{title}</h4>
              <div className="row wrap gap">
                {photos.map((photo, index) => photo.contentType === 'video/mp4'
                  ? <div key={photo.id}>
                      <video src={photo.url} controls playsInline preload="metadata" width="220" aria-label={`${title} ${index + 1}`} />
                      {photo.uploadedAt && <small>{dateTime(photo.uploadedAt)}</small>}
                    </div>
                  : <a href={photo.url} key={photo.id} target="_blank" rel="noreferrer" referrerPolicy="no-referrer">
                    <img src={photo.url} width="96" height="96" loading="lazy" referrerPolicy="no-referrer"
                      style={{ display: 'block', objectFit: 'cover', borderRadius: 8 }}
                      alt={`${title} ${index + 1}`} />
                    {photo.uploadedAt && <small>{dateTime(photo.uploadedAt)}</small>}
                  </a>
                )}
              </div>
            </section>;
          })}
        </div>
      )}
    </div>
  );
}
