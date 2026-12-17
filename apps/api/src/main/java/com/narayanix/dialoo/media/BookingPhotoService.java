package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.ForbiddenException;
import com.narayanix.dialoo.service.SettingsService;
import com.narayanix.dialoo.service.TooManyRequestsException;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

@Service
public class BookingPhotoService {
  public static final int MAX_PHOTOS = 5;
  public static final int MAX_ATTACHMENTS = 7;
  public record UploadConfig(boolean enabled, int maxPhotos, int maxVideos, int photoMb, int videoMb,
      int videoSeconds, boolean webp) {}
  public record PhotoDraft(String id) {}
  public record PhotoView(String id, String contentType, long sizeBytes, String url, String purpose, String uploadedAt, String thumbnailUrl) {}
  private record ExpiredPhoto(String id, String path, String posterPath) {}

  private final JdbcTemplate db;
  private final BlobStorage storage;
  private final TransactionTemplate tx;
  private final SettingsService settings;
  private final AttachmentProcessor processor;

  BookingPhotoService(JdbcTemplate db, BlobStorage storage, TransactionTemplate tx, SettingsService settings, AttachmentProcessor processor) {
    this.settings = settings;
    this.processor = processor;
    this.db = db;
    this.storage = storage;
    this.tx = tx;
  }

  public boolean configured() {
    return storage.configured();
  }

  public UploadConfig uploadConfig() {
    boolean processing = processor.enabled();
    return new UploadConfig(configured(), setting("BOOKING_MAX_PHOTOS", 5, 0, 5),
        processing ? setting("BOOKING_MAX_VIDEOS", 2, 0, 2) : 0,
        setting("BOOKING_PHOTO_MB", 5, 1, 5), setting("BOOKING_VIDEO_MB", 25, 1, 25),
        setting("BOOKING_VIDEO_SECONDS", 30, 1, 30), processing);
  }

  private int setting(String key, int fallback, int min, int max) {
    return Math.clamp(settings.getInt(key, fallback), min, max);
  }

  public PhotoDraft upload(long ownerId, MultipartFile file) {
    return upload(ownerId, null, "ATTACHMENT", file);
  }

  public PhotoDraft uploadEvidence(long providerUserId, long bookingId, String purpose, MultipartFile file) {
    if (!List.of("BEFORE", "AFTER").contains(purpose)) {
      throw new IllegalArgumentException("Choose before or after work evidence.");
    }
    var statuses = bookingStatuses(bookingId, providerUserId, false);
    verifyEvidenceStage(purpose, statuses);
    return upload(providerUserId, bookingId, purpose, file);
  }

  private PhotoDraft upload(long ownerId, Long bookingId, String purpose, MultipartFile file) {
    if (!configured()) throw new IllegalStateException("Booking photo storage is not configured.");
    AttachmentProcessor.Attachment photo;
    if (bookingId == null) {
      UploadConfig config = uploadConfig();
      if ("video/mp4".equalsIgnoreCase(file.getContentType()) ? config.maxVideos() == 0 : config.maxPhotos() == 0) {
        throw new IllegalArgumentException("This attachment type is disabled.");
      }
      photo = processor.read(file, config.photoMb(), config.videoMb(), config.videoSeconds());
    } else {
      BookingPhoto image = BookingPhoto.read(file);
      photo = new AttachmentProcessor.Attachment(image.data(), image.contentType(), image.extension());
    }
    String id = UUID.randomUUID().toString();
    String folder = bookingId == null ? "bookings/attachments/" :
        "bookings/" + bookingId + "/" + purpose.toLowerCase(java.util.Locale.ROOT) + "-work/";
    String path = folder + id + "." + photo.extension();
    byte[] poster = "video/mp4".equals(photo.contentType()) ? processor.thumbnail(photo) : null;
    String posterPath = poster == null ? null : folder + id + ".poster.jpg";
    tx.executeWithoutResult(status -> {
      db.queryForObject("SELECT id FROM users WHERE id=? AND enabled=TRUE FOR UPDATE", Long.class, ownerId);
      Integer recent = db.queryForObject("""
          SELECT COUNT(*) FROM booking_photos
          WHERE owner_id=? AND (created_at > UTC_TIMESTAMP()-INTERVAL 1 HOUR
            OR (booking_id IS NULL AND state<>'EXPIRED' AND expires_at>UTC_TIMESTAMP()))
          """, Integer.class, ownerId);
      if (recent != null && recent >= 20) {
        throw new TooManyRequestsException("Photo upload limit reached. Please try again later.", 3600);
      }
      db.update("""
          INSERT INTO booking_photos(id, owner_id, blob_path, content_type, size_bytes, state, expires_at, purpose, poster_blob_path)
          VALUES(?,?,?,?,?,'UPLOADING', UTC_TIMESTAMP()+INTERVAL 24 HOUR, ?, ?)
          """, id, ownerId, path, photo.contentType(), photo.data().length, purpose, posterPath);
    });
    try {
      storage.upload(path, photo.data(), photo.contentType());
      if (bookingId == null) {
        int posterSize = storePoster(posterPath, poster);
        db.update("UPDATE booking_photos SET state='READY', poster_size_bytes=? WHERE id=? AND state='UPLOADING'",
            posterSize,id);
      } else {
        tx.executeWithoutResult(status -> {
          verifyEvidenceStage(purpose, bookingStatuses(bookingId, ownerId, true));
          Integer count = db.queryForObject("""
              SELECT COUNT(*) FROM booking_photos WHERE booking_id=? AND purpose=? AND state='READY'
              """, Integer.class, bookingId, purpose);
          if (count != null && count >= MAX_PHOTOS) {
            throw new IllegalArgumentException("This stage already has five photos.");
          }
          db.update("UPDATE booking_photos SET booking_id=?, state='READY' WHERE id=? AND state='UPLOADING'",
              bookingId, id);
        });
      }
      return new PhotoDraft(id);
    } catch (RuntimeException failure) {
      db.update("UPDATE booking_photos SET state='EXPIRED' WHERE id=? AND state='UPLOADING'", id);
      throw failure;
    }
  }

  private int storePoster(String path, byte[] poster) {
    if (path==null) return 0;
    try {
      storage.upload(path,poster,"image/jpeg");
      return poster.length;
    } catch (RuntimeException unavailable) {
      // Keep the pending blob path for cleanup even if the storage result was uncertain.
      return 0;
    }
  }

  private String posterUrl(String path, int size) {
    if (path==null || size==0) return null;
    try { return storage.readUrl(path).toString(); }
    catch (IllegalStateException unavailable) { return null; }
  }

  private List<String> bookingStatuses(long bookingId, long providerUserId, boolean lock) {
    String sql = """
        SELECT b.status FROM bookings b JOIN providers p ON p.id=b.provider_id
        WHERE b.id=? AND p.user_id=?
        """;
    return db.queryForList(lock ? sql + " FOR UPDATE" : sql, String.class, bookingId, providerUserId);
  }

  static void verifyEvidenceStage(String purpose, List<String> statuses) {
    if (statuses.isEmpty()) throw new ForbiddenException("You cannot upload work photos for this booking.");
    String status = statuses.getFirst();
    if ("BEFORE".equals(purpose) && List.of("ACCEPTED", "ON_THE_WAY").contains(status)) return;
    if ("AFTER".equals(purpose) && "IN_PROGRESS".equals(status)) return;
    throw new IllegalArgumentException("Work photos cannot be added at this booking stage.");
  }

  /** Call inside the booking transaction, before creating the booking. */
  public void lockDrafts(long ownerId, List<String> ids) {
    if (ids.size() > MAX_ATTACHMENTS || ids.stream().distinct().count() != ids.size()) {
      throw new IllegalArgumentException("Choose up to seven different attachments.");
    }
    if (ids.isEmpty()) return;
    int photos = 0;
    int videos = 0;
    for (String id : ids.stream().sorted(Comparator.naturalOrder()).toList()) {
      List<String> mime = db.queryForList("""
          SELECT content_type FROM booking_photos WHERE id=? AND owner_id=? AND booking_id IS NULL
            AND state='READY' AND purpose='ATTACHMENT' AND expires_at>UTC_TIMESTAMP() FOR UPDATE
          """, String.class, id, ownerId);
      if (mime.isEmpty()) {
        throw new IllegalArgumentException("A booking attachment is missing or expired. Upload it again.");
      }
      if ("video/mp4".equals(mime.getFirst())) videos++;
      else photos++;
    }
    int maxPhotos = setting("BOOKING_MAX_PHOTOS", 5, 0, 5);
    int maxVideos = setting("BOOKING_MAX_VIDEOS", 2, 0, 2);
    if (photos > maxPhotos || videos > maxVideos) throw new IllegalArgumentException("Too many photos or videos.");
  }

  public void attachDrafts(long ownerId, long bookingId, List<String> ids) {
    for (String id : ids) {
      db.update("UPDATE booking_photos SET booking_id=? WHERE id=? AND owner_id=?", bookingId, id, ownerId);
    }
  }

  public List<PhotoView> list(long bookingId, long viewerId) {
    Integer allowed = db.queryForObject("""
        SELECT COUNT(*) FROM bookings b JOIN providers p ON p.id=b.provider_id
        WHERE b.id=? AND (b.customer_id=? OR (p.user_id=? AND b.status NOT IN ('REJECTED','CANCELLED','EXPIRED')))
        """, Integer.class, bookingId, viewerId, viewerId);
    if (allowed == null || allowed == 0) throw new ForbiddenException("You cannot view these booking photos.");
    return views(bookingId);
  }

  public List<PhotoView> views(long bookingId) {
    return db.query("""
        SELECT id, blob_path, content_type, size_bytes, purpose, poster_blob_path, poster_size_bytes,
          DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%sZ') AS uploaded_at
        FROM booking_photos
        WHERE booking_id=? AND state='READY' ORDER BY created_at, id
        """, (row, index) -> new PhotoView(row.getString("id"), row.getString("content_type"),
            row.getLong("size_bytes"), storage.readUrl(row.getString("blob_path")).toString(),
            row.getString("purpose"), row.getString("uploaded_at"),
            posterUrl(row.getString("poster_blob_path"),row.getInt("poster_size_bytes"))), bookingId);
  }

  public void discard(long ownerId, String photoId) {
    db.update("""
        UPDATE booking_photos SET state='EXPIRED'
        WHERE id=? AND owner_id=? AND booking_id IS NULL AND state='READY'
        """, photoId, ownerId);
  }

  @Scheduled(fixedDelay = 300_000)
  public void cleanDrafts() {
    if (!configured()) return;
    db.update("""
        UPDATE booking_photos SET state='EXPIRED' WHERE booking_id IS NULL
        AND expires_at<=UTC_TIMESTAMP() AND state<>'EXPIRED' LIMIT 100
        """);
    List<ExpiredPhoto> expired = db.query("""
        SELECT id, blob_path, poster_blob_path FROM booking_photos WHERE booking_id IS NULL
        AND state='EXPIRED' AND created_at<=UTC_TIMESTAMP()-INTERVAL 1 HOUR LIMIT 100
        """, (row, i) -> new ExpiredPhoto(row.getString("id"), row.getString("blob_path"), row.getString("poster_blob_path")));
    for (ExpiredPhoto photo : expired) {
      try {
        if (photo.posterPath()!=null) storage.delete(photo.posterPath());
        storage.delete(photo.path());
      } catch (IllegalStateException unavailable) {
        return;
      }
      db.update("DELETE FROM booking_photos WHERE id=? AND state='EXPIRED' AND booking_id IS NULL", photo.id());
    }
  }
}
