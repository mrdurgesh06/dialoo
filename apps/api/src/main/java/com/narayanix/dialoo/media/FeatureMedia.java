package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.TooManyRequestsException;
import com.narayanix.dialoo.service.SettingsService;
import java.util.List;
import java.util.Map;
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
    PORTFOLIO("portfolio_id", 7), REVIEW("review_id", 5), COMPLAINT("complaint_id", 7),
    QUOTATION("quotation_id", 5), ADDITIONAL_WORK("additional_work_id", 5);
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
  private record Expired(String id, String path, String thumbnail, String purpose, long bytes) {}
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

  private boolean evidence(Purpose purpose) {
    return purpose==Purpose.QUOTATION || purpose==Purpose.ADDITIONAL_WORK;
  }

  private int maximum(Purpose purpose) {
    return evidence(purpose) ? Math.clamp(settings.getInt("BOOKING_ADJUSTMENT_PHOTO_LIMIT",5),1,5) : purpose.maximum;
  }

  public Config config(Purpose purpose) {
    return new Config(storage.configured(), purpose != Purpose.REVIEW && !evidence(purpose) && processor.enabled(), maximum(purpose));
  }

  public Draft upload(long user, Purpose purpose, MultipartFile file) {
    return upload(user,purpose,file,null);
  }

  public Draft upload(long user, Purpose purpose, MultipartFile file, Long bookingId) {
    if (evidence(purpose) && (bookingId==null || db.queryForList("""
        SELECT b.id FROM bookings b JOIN providers p ON p.id=b.provider_id
        JOIN booking_price_snapshots s ON s.booking_id=b.id
        WHERE b.id=? AND p.user_id=? AND (
          (?='QUOTATION' AND s.pricing_type='INSPECTION_QUOTE' AND b.status='ON_THE_WAY')
          OR (?='ADDITIONAL_WORK' AND b.status='IN_PROGRESS'))
        """,Long.class,bookingId,user,purpose.name(),purpose.name()).isEmpty())) {
      throw new com.narayanix.dialoo.service.ForbiddenException("Evidence upload is unavailable for this booking.");
    }

    if (!storage.configured()) throw new IllegalStateException("Media storage is not configured.");
    if ((purpose == Purpose.REVIEW || evidence(purpose)) && "video/mp4".equalsIgnoreCase(file.getContentType())) {
      throw new IllegalArgumentException("This attachment type accepts photos only.");
    }
    String id = UUID.randomUUID().toString();
    int photoLimit=evidence(purpose) ? Math.clamp(settings.getInt("BOOKING_ADJUSTMENT_PHOTO_MB",5),1,5) : 5;
    var attachment = processor.read(file, photoLimit, 25, 30);
    if (evidence(purpose) && "video/mp4".equals(attachment.contentType())) throw new IllegalArgumentException("This attachment type accepts photos only.");
    String path = purpose.name().toLowerCase(Locale.ROOT) + "/" + id + "." + attachment.extension();
    tx.executeWithoutResult(status -> {
      db.queryForObject("SELECT id FROM users WHERE id=? AND enabled=TRUE FOR UPDATE", Long.class, user);
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM feature_media WHERE uploader_id=?
          AND (created_at>UTC_TIMESTAMP()-INTERVAL 1 HOUR OR expires_at>UTC_TIMESTAMP())
          """, Integer.class, user);
      if (count != null && count >= 24) throw new TooManyRequestsException("Media upload limit reached.", 3600);
      db.update("""
          INSERT INTO feature_media(id,uploader_id,purpose,blob_path,content_type,size_bytes,expires_at,draft_booking_id)
          VALUES(?,?,?,?,?,?,UTC_TIMESTAMP()+INTERVAL ? HOUR,?)
          """, id, user, purpose.name(), path, attachment.contentType(), attachment.data().length,evidence(purpose)?Math.clamp(settings.getInt("BOOKING_EVIDENCE_DRAFT_HOURS",24),1,168):24,evidence(purpose)?bookingId:null);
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
    attach(user,purpose,parent,ids,null);
  }

  public void attach(long user, Purpose purpose, long parent, List<String> ids, Long bookingId) {
    validateIds(purpose, ids);
    if (ids.isEmpty()) return;
    List<String> existing = db.queryForList("SELECT content_type FROM feature_media WHERE " + purpose.column + "=?", String.class, parent);
    if (existing.size() + ids.size() > maximum(purpose)) throw new IllegalArgumentException("Attachment limit reached.");
    int videos = (int) existing.stream().filter("video/mp4"::equals).count();
    for (String id : ids.stream().sorted().toList()) {
      var types = db.queryForList("""
          SELECT content_type FROM feature_media WHERE id=? AND uploader_id=?
          AND purpose=? AND ready=TRUE AND expires_at>UTC_TIMESTAMP() AND draft_booking_id <=> ? FOR UPDATE
          """, String.class, id, user, purpose.name(),bookingId);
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
    return listByParent(purpose, List.of(parent)).getOrDefault(parent, List.of());
  }

  /** For internally authorized parent IDs only. Batches history galleries without widening their scope. */
  public Map<Long, List<Asset>> listByParent(Purpose purpose, List<Long> parents) {
    if (!storage.configured() || parents.isEmpty()) return Map.of();
    Map<Long, List<Asset>> byParent = new java.util.HashMap<>();
    for (int offset = 0; offset < parents.size(); offset += 100) {
      var batch = parents.subList(offset, Math.min(offset + 100, parents.size()));
      String markers = String.join(",", java.util.Collections.nCopies(batch.size(), "?"));
      db.query("SELECT " + purpose.column + " AS parent_id,id,content_type,blob_path,thumbnail_path FROM feature_media WHERE "
          + purpose.column + " IN (" + markers + ") AND ready=TRUE ORDER BY created_at,id", row -> {
        String thumbnail = row.getString("thumbnail_path");
        var asset = new Asset(row.getString("id"), row.getString("content_type"),
            storage.readUrl(row.getString("blob_path")).toString(),
            thumbnail == null ? null : storage.readUrl(thumbnail).toString());
        byParent.computeIfAbsent(row.getLong("parent_id"), ignored -> new java.util.ArrayList<>()).add(asset);
      }, batch.toArray());
    }
    return byParent;
  }

  private void expireDecidedEvidence(int days, Purpose purpose, String table, String states) {
    var bookings = db.queryForList("""
      SELECT DISTINCT r.booking_id FROM feature_media m JOIN %s r ON r.id=m.%s
      WHERE m.retention_hold=FALSE AND r.status IN (%s)
        AND r.decided_at < UTC_TIMESTAMP()-INTERVAL ? DAY
        AND NOT EXISTS (SELECT 1 FROM booking_complaints c WHERE c.booking_id=r.booking_id AND c.status<>'CLOSED')
      ORDER BY r.booking_id LIMIT 20
      """.formatted(table,purpose.column,states),Long.class,days);
    for (long booking : bookings) {
      tx.executeWithoutResult(status -> {
        db.queryForList("SELECT id FROM bookings WHERE id=? FOR UPDATE",Long.class,booking);
        if (!db.queryForList("SELECT id FROM booking_complaints WHERE booking_id=? AND status<>'CLOSED' FOR UPDATE",
            Long.class,booking).isEmpty()) return;
        var decisions=db.queryForList("""
          SELECT id FROM %s WHERE booking_id=? AND status IN (%s)
            AND decided_at < UTC_TIMESTAMP()-INTERVAL ? DAY FOR UPDATE
          """.formatted(table,states),Long.class,booking,days);
        for (long decision : decisions) {
          int count=db.update("""
            UPDATE feature_media SET %s=NULL,ready=FALSE,expires_at=UTC_TIMESTAMP(),draft_booking_id=?
            WHERE %s=? AND retention_hold=FALSE AND complaint_id IS NULL
            """.formatted(purpose.column,purpose.column),booking,decision);
          if (count>0) db.update("""
            INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,detail)
            VALUES(NULL,'DECIDED_EVIDENCE_EXPIRED','BOOKING',?,?)
            """,Long.toString(booking),purpose.name()+": "+count);
        }
      });
    }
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
    int decidedDays=Math.clamp(settings.getInt("DECIDED_BOOKING_EVIDENCE_DAYS",0),0,3650);
    if (decidedDays>0) {
      expireDecidedEvidence(decidedDays,Purpose.QUOTATION,"inspection_quotations","'REJECTED','WITHDRAWN','SUPERSEDED','EXPIRED'");
      expireDecidedEvidence(decidedDays,Purpose.ADDITIONAL_WORK,"booking_additional_work","'REJECTED','EXPIRED'");
    }
    List<String> candidates = db.queryForList("""
      SELECT id FROM feature_media m
      WHERE expires_at<=UTC_TIMESTAMP() AND (cleanup_retry_at IS NULL OR cleanup_retry_at<=UTC_TIMESTAMP())
        AND retention_hold=FALSE AND portfolio_id IS NULL AND review_id IS NULL
        AND complaint_id IS NULL AND quotation_id IS NULL AND additional_work_id IS NULL
        AND NOT EXISTS (SELECT 1 FROM booking_complaints c WHERE c.booking_id=m.draft_booking_id AND c.status<>'CLOSED')
      ORDER BY expires_at LIMIT 50
      """,String.class);
    for (String id:candidates) {
      try {
        tx.executeWithoutResult(status -> {
          var linkedBookings=db.queryForList("SELECT draft_booking_id FROM feature_media WHERE id=? AND draft_booking_id IS NOT NULL",Long.class,id);
          if (!linkedBookings.isEmpty()) {
            long booking=linkedBookings.getFirst();
            db.queryForList("SELECT id FROM bookings WHERE id=? FOR UPDATE",Long.class,booking);
            if (!db.queryForList("SELECT id FROM booking_complaints WHERE booking_id=? AND status<>'CLOSED' FOR UPDATE",
                Long.class,booking).isEmpty()) return;
          }
          var assets=db.query("""
            SELECT id,blob_path,thumbnail_path,purpose,size_bytes FROM feature_media m
            WHERE id=? AND expires_at<=UTC_TIMESTAMP() AND retention_hold=FALSE
              AND (cleanup_retry_at IS NULL OR cleanup_retry_at<=UTC_TIMESTAMP())
              AND portfolio_id IS NULL AND review_id IS NULL AND complaint_id IS NULL
              AND quotation_id IS NULL AND additional_work_id IS NULL
              AND NOT EXISTS (SELECT 1 FROM booking_complaints c
                WHERE c.booking_id=m.draft_booking_id AND c.status<>'CLOSED')
            FOR UPDATE
            """,(row,index)->new Expired(row.getString("id"),row.getString("blob_path"),row.getString("thumbnail_path"),row.getString("purpose"),row.getLong("size_bytes")),id);
          if (assets.isEmpty()) return;
          var asset=assets.getFirst();
          if (asset.thumbnail()!=null) storage.delete(asset.thumbnail());
          storage.delete(asset.path());
          db.update("""
            INSERT INTO feature_media_cleanup_totals(purpose,deleted_assets,deleted_original_bytes) VALUES (?,1,?)
            ON DUPLICATE KEY UPDATE deleted_assets=deleted_assets+1,deleted_original_bytes=deleted_original_bytes+?
            """,asset.purpose(),asset.bytes(),asset.bytes());
          db.update("DELETE FROM feature_media WHERE id=?",id);
          db.update("""
            INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,detail)
            VALUES(NULL,'EXPIRED_MEDIA_REMOVED','FEATURE_MEDIA',?,'Expired unattached media')
            """,id);
        });
      } catch (RuntimeException unavailable) {
        try {
          int deferred=db.update("""
            UPDATE feature_media SET
              cleanup_retry_at=TIMESTAMPADD(MINUTE, 5 * POW(2,LEAST(cleanup_failures,8)),UTC_TIMESTAMP()),
              cleanup_failures=LEAST(cleanup_failures+1,9)
            WHERE id=? AND expires_at<=UTC_TIMESTAMP() AND retention_hold=FALSE
              AND quotation_id IS NULL AND additional_work_id IS NULL AND complaint_id IS NULL
              AND portfolio_id IS NULL AND review_id IS NULL
            """,id);
          if (deferred>0) db.update("""
            INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,detail)
            VALUES(NULL,'EXPIRED_MEDIA_RETRY','FEATURE_MEDIA',?,'Cleanup deferred')
            """,id);
        } catch (RuntimeException retryFailure) {
          org.slf4j.LoggerFactory.getLogger(FeatureMedia.class).warn("Could not record deferred media cleanup.");
        }
      }
    }
  }
}
