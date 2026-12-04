# Azure Blob Storage setup

1. Create a container named `dialoo` in the intended Azure storage account. Disable anonymous access.
2. Add `AZURE_STORAGE_CONNECTION_STRING` to the backend staging environment. Use a connection string with the account key for upload, deletion and service SAS signing. Keep the value server-side.
3. Set `AZURE_STORAGE_CONTAINER_NAME` if the container uses a different name. Apply Flyway V19 and V20 on staging before testing.
4. Configure storage networking so the API can reach Azure and authorized image viewers can use HTTPS SAS links. The uploader keeps the container private and requests write-once blob paths.
5. Verify uploads and signed links with test bookings. For client devices that cannot reach the storage endpoint, the gallery will report a loading error.
6. Without a connection string, checkout remains available and the optional photo upload control stays hidden.

The API uses five-minute, HTTPS-only, read-only service SAS URLs. The API returns them after booking membership or admin permission checks. The link itself remains usable until it expires.

Images are limited to five per booking, JPG/PNG, 5 MB each, 4096 px per side and 12 megapixels. The server decodes and re-encodes images, which excludes the original metadata. Unclaimed drafts expire after 24 hours, and the scheduled cleanup deletes rejected, discarded or expired blobs. Already attached photos are retained. Lifecycle rules for completed bookings, malware scanning, video and private delivery via a proxy remain pending.

V21 and V22 use the same configured container. Banner artwork uses `banners/mobile/` and `banners/desktop/`. Work evidence uses booking-specific `before-work/` and `after-work/` paths. Replaced banner artwork is retired after outstanding read URLs have had time to expire. The scheduled task retries failed deletions. Provision and verify storage before making work evidence mandatory on any category or service.

V23 uses private `profiles/` and `avatars/` prefixes. The API signs eligible reads and retires replaced or abandoned images. V24 booking clips use the existing booking draft flow. On the API host, set `BOOKING_FFMPEG` and `BOOKING_FFPROBE` only if the binaries live somewhere other than `/usr/bin`. Without them, the configuration endpoint disables video/WebP intake and JPG/PNG booking media remains available.

## Identity, thumbnails and optional scanner

Connection-string authentication remains supported. To use managed identity, leave the connection string empty and configure `AZURE_STORAGE_ACCOUNT_URL`; optionally set `AZURE_STORAGE_MANAGED_IDENTITY_CLIENT_ID`. The identity needs data-plane access to the private `dialoo` container and permission at the storage-account scope to generate a user delegation key. Test upload, read-only URL generation and deletion using a non-production container.

Feature-media thumbnails are generated with FFmpeg and use the same private ACLs and cleanup lifecycle as the original. Set `MEDIA_CLAMSCAN_PATH` to a local ClamAV executable with maintained signatures to screen normalized files before storage. If configured, unavailability or a failed scan rejects the upload.

Admins with settings permissions can manage closed-dispute evidence expiry under System settings using `CLOSED_COMPLAINT_EVIDENCE_DAYS`. The default value of 0 retains closed evidence indefinitely. Active disputes are excluded from expiry.

Complaint evidence on hold is excluded from scheduled expiry. Admin evidence previews use the existing private container and short-lived server-generated URLs.

The Admin library reuses the existing validated upload and signing paths. Portfolio replacement uploads under a new blob name. Only a successful database swap updates the portfolio, and the replaced asset and its thumbnail enter scheduled cleanup. Pending and abandoned objects stay subject to the existing orphan grace period.
