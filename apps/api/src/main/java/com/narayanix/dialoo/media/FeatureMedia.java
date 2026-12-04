package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.TooManyRequestsException;
import com.narayanix.dialoo.service.SettingsService;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

@Service
public class FeatureMedia {
  public enum Purpose {
    PORTFOLIO("portfolio_id", 7), REVIEW("review_id", 5), COMPLAINT("complaint_id", 7);
    final String column;
    final int maximum;
    Purpose(String column, int maximum) {
      this.column = column;
      this.maximum = maximum;
    }
  }

  public record Asset(String id, String contentType, String url, String thumbnailUrl) {}
  public record Draft(String id) {}
  public record Config(boolean enabled, boolean video, int limit) {}
  private record Expired(String id, String path, String thumbnail) {}
  private final JdbcTemplate db;
  private final BlobStorage storage;
  private final AttachmentProcessor processor;
  private final TransactionTemplate tx;
  private final SettingsService settings;

  FeatureMedia(JdbcTemplate db, BlobStorage storage, AttachmentProcessor processor, TransactionTemplate tx, SettingsService settings) {
    this.settings=settings;
    this.db = db;
    this.storage = storage;
    this.processor = processor;
    this.tx = tx;
  }

  public Config config(Purpose purpose) {
    return new Config(storage.configured(), purpose != Purpose.REVIEW && processor.enabled(), purpose.maximum);
  }

  public Draft upload(long user, Purpose purpose, MultipartFile file) {
    if (!storage.configured()) throw new IllegalStateException("Media storage is not configured.");
    if (purpose == Purpose.REVIEW && "video/mp4".equalsIgnoreCase(file.getContentType())) {
      throw new IllegalArgumentException("Reviews accept photos only.");
    }
    String id = UUID.randomUUID().toString();
    var attachment = processor.read(file, 5, 25, 30);
    String path = purpose.name().toLowerCase(Locale.ROOT) + "/" + id + "." + attachment.extension();
    tx.executeWithoutResult(status -> {
      db.queryForObject("SELECT id FROM users WHERE id=? AND enabled=TRUE FOR UPDATE", Long.class, user);
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM feature_media WHERE uploader_id=?
          AND (created_at>UTC_TIMESTAMP()-INTERVAL 1 HOUR OR expires_at>UTC_TIMESTAMP())
          """, Integer.class, user);
      if (count != null && count >= 24) throw new TooManyRequestsException("Media upload limit reached.", 3600);
      db.update("""
          INSERT INTO feature_media(id,uploader_id,purpose,blob_path,content_type,size_bytes,expires_at)
          VALUES(?,?,?,?,?,?,UTC_TIMESTAMP()+INTERVAL 24 HOUR)
          """, id, user, purpose.name(), path, attachment.contentType(), attachment.data().length);
    });
    storage.upload(path, attachment.data(), attachment.contentType());
    byte[] thumbnail=processor.thumbnail(attachment);
    if (thumbnail!=null) {
      String preview=path+".thumb.jpg";
      // Record the cleanup path before the storage call, including partial uploads.
      db.update("UPDATE feature_media SET thumbnail_path=? WHERE id=?",preview,id);
      storage.upload(preview,thumbnail,"image/jpeg");
    }
    db.update("UPDATE feature_media SET ready=TRUE WHERE id=?", id);
    return new Draft(id);
  }

  public String replacePortfolioMedia(long actor, String previousId, MultipartFile file,
                                     java.util.function.Consumer<String> recordAudit) {
    var ids = db.queryForList("""
        SELECT portfolio_id FROM feature_media WHERE id=? AND purpose='PORTFOLIO' AND ready=TRUE
          AND portfolio_id IS NOT NULL AND expires_at IS NULL AND retention_hold=FALSE
        """, Long.class, previousId);
    if (ids.isEmpty()) throw new IllegalArgumentException("Portfolio media cannot be replaced.");
    long portfolio = ids.getFirst();
    String replacement = upload(actor, Purpose.PORTFOLIO, file).id();
    return tx.execute(status -> {
      if (db.queryForList("SELECT id FROM partner_portfolio WHERE id=? FOR UPDATE", Long.class, portfolio).isEmpty()) {
        throw new IllegalArgumentException("Portfolio item is no longer available.");
      }
      var owners = db.queryForList("""
          SELECT uploader_id FROM feature_media WHERE id=? AND portfolio_id=? AND purpose='PORTFOLIO'
            AND ready=TRUE AND expires_at IS NULL AND retention_hold=FALSE FOR UPDATE
          """, Long.class, previousId, portfolio);
      if (owners.isEmpty()) throw new IllegalArgumentException("Portfolio media changed before replacement.");
      db.update("""
          UPDATE feature_media SET portfolio_id=NULL,ready=FALSE,expires_at=UTC_TIMESTAMP()+INTERVAL 5 MINUTE
          WHERE id=?
          """, previousId);
      attach(actor, Purpose.PORTFOLIO, portfolio, List.of(replacement));
      db.update("UPDATE feature_media SET uploader_id=? WHERE id=?", owners.getFirst(), replacement);
      db.update("UPDATE admin_media_metadata SET asset_id=? WHERE kind='PORTFOLIO' AND asset_id=?", replacement, previousId);
      db.update("UPDATE partner_portfolio SET moderation='PENDING' WHERE id=?", portfolio);
      recordAudit.accept(replacement);
      return replacement;
    });
  }

  public void discard(long user, Purpose purpose, String id) {
    db.update("""
        UPDATE feature_media SET expires_at=UTC_TIMESTAMP(), ready=FALSE
        WHERE uploader_id=? AND purpose=? AND id=? AND expires_at IS NOT NULL
        """, user, purpose.name(), id);
  }

  /** Parent must be locked or newly created in the caller's transaction. */
  public void attach(long user, Purpose purpose, long parent, List<String> ids) {
    validateIds(purpose, ids);
    if (ids.isEmpty()) return;
    List<String> existing = db.queryForList("SELECT content_type FROM feature_media WHERE " + purpose.column + "=?", String.class, parent);
    if (existing.size() + ids.size() > purpose.maximum) throw new IllegalArgumentException("Attachment limit reached.");
    int videos = (int) existing.stream().filter("video/mp4"::equals).count();
    for (String id : ids.stream().sorted().toList()) {
      var types = db.queryForList("""
          SELECT content_type FROM feature_media WHERE id=? AND uploader_id=?
          AND purpose=? AND ready=TRUE AND expires_at>UTC_TIMESTAMP() FOR UPDATE
          """, String.class, id, user, purpose.name());
      if (types.isEmpty()) throw new IllegalArgumentException("An attachment is unavailable or expired.");
      if ("video/mp4".equals(types.getFirst())) videos++;
      if (videos > 2) throw new IllegalArgumentException("Choose up to two videos.");
      db.update("UPDATE feature_media SET " + purpose.column + "=?, expires_at=NULL WHERE id=?", parent, id);
    }
  }

  static void validateIds(Purpose purpose, List<String> ids) {
    if (ids.size() > purpose.maximum || ids.stream().distinct().count() != ids.size()
        || ids.stream().anyMatch(id -> id == null || !id.matches("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}"))) {
      throw new IllegalArgumentException("Invalid or duplicate attachments.");
    }
  }

  public void retireAll(Purpose purpose, long parent) {
    if (purpose == Purpose.COMPLAINT) throw new IllegalArgumentException("Complaint evidence cannot be removed.");
    var holds = db.queryForList("SELECT retention_hold FROM feature_media WHERE " + purpose.column
        + "=? ORDER BY id FOR UPDATE", Boolean.class, parent);
    if (holds.contains(Boolean.TRUE)) throw new IllegalArgumentException("Media on retention hold cannot be removed.");
    db.update("UPDATE feature_media SET " + purpose.column + "=NULL,ready=FALSE,expires_at=UTC_TIMESTAMP()+INTERVAL 5 MINUTE WHERE "
        + purpose.column + "=?", parent);
  }

  public List<Asset> list(Purpose purpose, long parent) {
    if (!storage.configured()) return List.of();
    return db.query("SELECT id,content_type,blob_path,thumbnail_path FROM feature_media WHERE " + purpose.column
        + "=? AND ready=TRUE ORDER BY created_at,id", (row, index) -> new Asset(
            row.getString("id"), row.getString("content_type"), storage.readUrl(row.getString("blob_path")).toString(),
            row.getString("thumbnail_path")==null ? null : storage.readUrl(row.getString("thumbnail_path")).toString()), parent);
  }

  @Scheduled(fixedDelay = 300_000)
  public void cleanup() {
    if (!storage.configured()) return;
    int retention = Math.clamp(settings.getInt("CLOSED_COMPLAINT_EVIDENCE_DAYS",0),0,3650);
    if (retention > 0) {
      var closed = db.queryForList("""
          SELECT DISTINCT c.id FROM booking_complaints c JOIN feature_media m ON m.complaint_id=c.id
          WHERE m.retention_hold=FALSE AND c.status='CLOSED' AND c.updated_at < UTC_TIMESTAMP()-INTERVAL ? DAY LIMIT 20
          """,Long.class,retention);
      for (long complaint : closed) {
        tx.executeWithoutResult(status -> {
          var eligible = db.queryForList("""
              SELECT id FROM booking_complaints WHERE id=? AND status='CLOSED'
                AND updated_at < UTC_TIMESTAMP()-INTERVAL ? DAY FOR UPDATE
              """,Long.class,complaint,retention);
          if (!eligible.isEmpty()) {
            db.update("""
                UPDATE feature_media SET complaint_id=NULL,ready=FALSE,expires_at=UTC_TIMESTAMP()
                WHERE complaint_id=? AND retention_hold=FALSE
                """,complaint);
          }
        });
      }
    }
    List<Expired> expired = db.query("SELECT id,blob_path,thumbnail_path FROM feature_media WHERE expires_at<=UTC_TIMESTAMP() AND retention_hold=FALSE AND portfolio_id IS NULL AND review_id IS NULL AND complaint_id IS NULL ORDER BY expires_at LIMIT 50",
        (row, index) -> new Expired(row.getString("id"), row.getString("blob_path"),row.getString("thumbnail_path")));
    for (Expired asset : expired) {
      try {
        if (asset.thumbnail()!=null) storage.delete(asset.thumbnail());
        storage.delete(asset.path());
        db.update("DELETE FROM feature_media WHERE id=? AND expires_at<=UTC_TIMESTAMP()", asset.id());
      } catch (IllegalStateException unavailable) {
        return;
      }
    }
  }
}
