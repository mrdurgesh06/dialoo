package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.BlobStorage;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/admin")
public class AdminMediaController {
  private enum Kind {
    BANNER("CATALOG_MANAGE", """
        SELECT 'BANNER', CONCAT(id,':mobile'), id, NULL, created_at, CASE WHEN mobile_blob_path LIKE '%.png' THEN 'image/png' WHEN mobile_blob_path LIKE '%.webp' THEN 'image/webp' ELSE 'image/jpeg' END, NULL, mobile_blob_path, NULL, FALSE
        FROM banners WHERE mobile_blob_path IS NOT NULL
        UNION ALL
        SELECT 'BANNER', CONCAT(id,':desktop'), id, NULL, created_at, CASE WHEN desktop_blob_path LIKE '%.png' THEN 'image/png' WHEN desktop_blob_path LIKE '%.webp' THEN 'image/webp' ELSE 'image/jpeg' END, NULL, desktop_blob_path, NULL, FALSE
        FROM banners WHERE desktop_blob_path IS NOT NULL
        """),
    AVATAR("CATALOG_MANAGE", """
        SELECT 'AVATAR', CAST(a.id AS CHAR), a.id, NULL, m.created_at, CASE WHEN m.blob_path LIKE '%.png' THEN 'image/png' WHEN m.blob_path LIKE '%.webp' THEN 'image/webp' ELSE 'image/jpeg' END, NULL, m.blob_path, NULL, FALSE
        FROM profile_avatars a JOIN profile_media m ON m.id=a.media_id
        """),
    PROFILE("USER_VIEW", """
        SELECT 'PROFILE', m.id, app.user_id, app.user_id, m.created_at, CASE WHEN m.blob_path LIKE '%.png' THEN 'image/png' ELSE 'image/jpeg' END, NULL, NULL, NULL, FALSE
        FROM account_profile_appearance app JOIN profile_media m ON m.id=app.photo_id
        """),
    BOOKING("BOOKING_VIEW", """
        SELECT 'BOOKING', id, booking_id, owner_id, created_at, content_type, size_bytes + poster_size_bytes, NULL, NULL, FALSE
        FROM booking_photos WHERE state='READY' AND booking_id IS NOT NULL AND purpose='ATTACHMENT'
        """),
    WORK("BOOKING_VIEW", """
        SELECT 'WORK', id, booking_id, owner_id, created_at, content_type, size_bytes + poster_size_bytes, NULL, NULL, FALSE
        FROM booking_photos WHERE state='READY' AND booking_id IS NOT NULL AND purpose IN ('BEFORE','AFTER')
        """),
    PORTFOLIO("CATALOG_MANAGE", feature("PORTFOLIO", "portfolio_id")),
    REVIEW("CATALOG_MANAGE", feature("REVIEW", "review_id")),
    COMPLAINT("BOOKING_VIEW", feature("COMPLAINT", "complaint_id")),
    ORPHAN("CATALOG_MANAGE", """
        SELECT 'ORPHAN', id, NULL, uploader_id, created_at, content_type, size_bytes, NULL, NULL, FALSE
        FROM feature_media WHERE purpose IN ('PORTFOLIO','REVIEW') AND
          portfolio_id IS NULL AND review_id IS NULL AND complaint_id IS NULL
          AND retention_hold=FALSE AND expires_at<=UTC_TIMESTAMP()
        """),
    COMPLAINT_ORPHAN("BOOKING_VIEW", """
        SELECT 'COMPLAINT_ORPHAN', id, NULL, uploader_id, created_at, content_type, size_bytes, NULL, NULL, FALSE
        FROM feature_media WHERE purpose='COMPLAINT' AND portfolio_id IS NULL AND review_id IS NULL
          AND complaint_id IS NULL AND retention_hold=FALSE AND expires_at<=UTC_TIMESTAMP()
        """),
    BOOKING_ORPHAN("BOOKING_VIEW", """
        SELECT 'BOOKING_ORPHAN', id, NULL, owner_id, created_at, content_type, size_bytes + poster_size_bytes, NULL, NULL, FALSE
        FROM booking_photos WHERE booking_id IS NULL AND
          (expires_at<=UTC_TIMESTAMP() OR (state='EXPIRED' AND created_at<=UTC_TIMESTAMP()-INTERVAL 1 HOUR))
        """),
    PROFILE_ORPHAN("USER_VIEW", """
        SELECT 'PROFILE_ORPHAN', m.id, NULL, NULL, m.created_at, NULL, NULL, NULL, NULL, FALSE
        FROM profile_media m WHERE NOT EXISTS (SELECT 1 FROM profile_avatars a WHERE a.media_id=m.id)
          AND NOT EXISTS (SELECT 1 FROM account_profile_appearance a WHERE a.photo_id=m.id)
          AND (m.retire_after<=UTC_TIMESTAMP() OR (m.retire_after IS NULL AND m.created_at<=UTC_TIMESTAMP()-INTERVAL 1 HOUR))
        """),
    BANNER_ORPHAN("CATALOG_MANAGE", """
        SELECT 'BANNER_ORPHAN', SHA2(r.blob_path,256), NULL, NULL, r.delete_after, NULL, NULL, NULL, NULL, FALSE
        FROM retired_banner_blobs r WHERE r.delete_after<=UTC_TIMESTAMP()
          AND NOT EXISTS (SELECT 1 FROM banners b WHERE b.mobile_blob_path=r.blob_path OR b.desktop_blob_path=r.blob_path)
        """);

    final String permission;
    final String sql;
    Kind(String permission, String sql) {
      this.permission = permission;
      this.sql = sql;
    }

    private static String feature(String type, String parent) {
      return """
          SELECT '%s', id, %s, uploader_id, created_at, content_type, size_bytes, blob_path, thumbnail_path, retention_hold
          FROM feature_media WHERE purpose='%s' AND ready=TRUE AND expires_at IS NULL AND %s IS NOT NULL
          """.formatted(type, parent, type, parent);
    }
  }

  private final NamedParameterJdbcTemplate db;
  private final PermissionService permissions;
  private final BlobStorage blobs;
  private final AuditService audit;
  private final CurrentUser currentUser;
  private final com.narayanix.dialoo.media.FeatureMedia media;

  public AdminMediaController(JdbcTemplate db, PermissionService permissions, BlobStorage blobs, AuditService audit, CurrentUser currentUser, com.narayanix.dialoo.media.FeatureMedia media) {
    this.db = new NamedParameterJdbcTemplate(db);
    this.permissions = permissions;
    this.blobs = blobs;
    this.audit = audit;
    this.currentUser = currentUser;
    this.media = media;
  }

  @GetMapping("/media-library")
  public ResponseEntity<List<Map<String,Object>>> library(@RequestParam(defaultValue="ALL") String type,
      @RequestParam(defaultValue="0") int page, @RequestParam(required=false) String search,
      @RequestParam(required=false) String mime, @RequestParam(required=false) Long owner,
      @RequestParam(required=false) Boolean hold,
      @RequestParam(required=false) LocalDate from, @RequestParam(required=false) LocalDate through,
      Authentication auth) {
    var sources = new ArrayList<String>();
    if ("ALL".equals(type)) {
      var allowed = new java.util.HashMap<String,Boolean>();
      for (Kind kind : Kind.values()) {
        if (allowed.computeIfAbsent(kind.permission, permission -> permissions.has(auth, permission))) {
          sources.add(kind.sql);
        }
      }
    } else {
      Kind kind = Kind.valueOf(type);
      permissions.require(auth, kind.permission);
      sources.add(kind.sql);
    }
    if (sources.isEmpty()) return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(List.of());
    var parameters = new MapSqlParameterSource("offset", Math.clamp(page, 0, 20000) * 25);
    var filters = new ArrayList<String>();
    if (search != null && !search.isBlank()) {
      filters.add("(LOCATE(:search,media.id)>0 OR CAST(media.record_id AS CHAR)=:search)");
      parameters.addValue("search", search.strip());
    }
    if (mime != null && !mime.isBlank()) {
      filters.add("content_type=:mime");
      parameters.addValue("mime", mime);
    }
    if (hold != null) {
      filters.add("media.kind IN ('COMPLAINT','PORTFOLIO','REVIEW') AND retention_hold=:hold");
      parameters.addValue("hold", hold);
    }
    if (owner != null) {
      filters.add("owner_id=:owner");
      parameters.addValue("owner", owner);
    }
    if (from != null) {
      filters.add("media.created_at>=:from");
      parameters.addValue("from", from);
    }
    if (through != null) {
      filters.add("media.created_at<DATE_ADD(:through, INTERVAL 1 DAY)");
      parameters.addValue("through", through);
    }
    String sql = "SELECT media.*, metadata.display_label, metadata.description, metadata.staff_note, "
        + "CASE media.kind WHEN 'BANNER' THEN banner.is_active WHEN 'AVATAR' THEN avatar.active END AS active FROM (" + String.join(" UNION ALL ", sources)
        + ") media(kind,id,record_id,owner_id,created_at,content_type,size_bytes,blob_path,thumbnail_path,retention_hold)"
        + " LEFT JOIN admin_media_metadata metadata ON metadata.kind=media.kind AND metadata.asset_id=CONVERT(media.id USING ascii) COLLATE ascii_bin"
        + " LEFT JOIN banners banner ON media.kind='BANNER' AND banner.id=media.record_id"
        + " LEFT JOIN profile_avatars avatar ON media.kind='AVATAR' AND avatar.id=media.record_id"
        + (filters.isEmpty() ? "" : " WHERE " + String.join(" AND ", filters))
        + " ORDER BY media.created_at DESC, media.kind, media.id LIMIT 25 OFFSET :offset";
    var rows = db.queryForList(sql, parameters);
    var editable = new java.util.EnumMap<Kind,Boolean>(Kind.class);
    for (var row : rows) {
      Kind kind = Kind.valueOf(row.get("kind").toString());
      if (!editable.computeIfAbsent(kind, key -> canEditMetadata(auth, key))) row.remove("staff_note");
      Object path = row.remove("blob_path");
      Object thumbnail = row.remove("thumbnail_path");
      if (blobs.configured() && path instanceof String value) row.put("url", blobs.readUrl(value).toString());
      if (blobs.configured() && thumbnail instanceof String value) row.put("thumbnail_url", blobs.readUrl(value).toString());
    }
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(rows);
  }

  private static String writePermission(Kind kind) {
    return switch (kind) {
      case BANNER, AVATAR, PORTFOLIO, REVIEW -> "CATALOG_MANAGE";
      case BOOKING, WORK, COMPLAINT -> "BOOKING_MANAGE";
      default -> null;
    };
  }

  private boolean canEditMetadata(Authentication auth, Kind kind) {
    String permission = writePermission(kind);
    return permission != null && (permission.equals(kind.permission) || permissions.has(auth, permission));
  }

  public record MetadataChange(
      @jakarta.validation.constraints.Size(max=120) String displayLabel,
      @jakarta.validation.constraints.Size(max=1000) String description,
      @jakarta.validation.constraints.Size(max=1000) String staffNote) {}

  @PutMapping("/media-library/{kind}/{id}/metadata")
  @Transactional
  public void editMetadata(@PathVariable String kind, @PathVariable String id,
      @jakarta.validation.Valid @RequestBody MetadataChange change, Authentication auth, HttpServletRequest request) {
    Kind type = Kind.valueOf(kind);
    permissions.require(auth, type.permission);
    String permission = writePermission(type);
    if (permission == null) throw new IllegalArgumentException("This media type has no editable metadata.");
    if (!permission.equals(type.permission)) permissions.require(auth, permission);
    if (id.length() > 80) throw new IllegalArgumentException("Invalid media ID.");
    var parameters = new MapSqlParameterSource("kind", kind).addValue("id", id)
        .addValue("label", change.displayLabel()).addValue("description", change.description())
        .addValue("note", change.staffNote());
    Long count = db.queryForObject("SELECT COUNT(*) FROM (" + type.sql
        + ") item(kind,id,record_id,owner_id,created_at,content_type,size_bytes,blob_path,thumbnail_path,retention_hold) WHERE id=:id",
        parameters, Long.class);
    if (count == null || count != 1) throw new IllegalArgumentException("Media item not found.");
    db.update("""
        INSERT INTO admin_media_metadata(kind,asset_id,display_label,description,staff_note)
        VALUES(:kind,:id,:label,:description,:note)
        ON DUPLICATE KEY UPDATE display_label=:label,description=:description,staff_note=:note
        """, parameters);
    audit.log(currentUser.id(auth), "MEDIA_METADATA_UPDATED", kind, id, null, request.getRemoteAddr());
  }

  public record VisibilityChange(@jakarta.validation.constraints.NotNull Boolean active) {}

  @PutMapping("/media-library/{kind}/{record}/visibility")
  @Transactional
  public void editVisibility(@PathVariable String kind, @PathVariable long record,
      @jakarta.validation.Valid @RequestBody VisibilityChange change, Authentication auth, HttpServletRequest request) {
    permissions.require(auth, "CATALOG_MANAGE");
    String sql = switch (Kind.valueOf(kind)) {
      case BANNER -> "UPDATE banners SET is_active=:active WHERE id=:id";
      case AVATAR -> "UPDATE profile_avatars SET active=:active WHERE id=:id";
      default -> throw new IllegalArgumentException("Visibility is managed by this feature's existing workflow.");
    };
    if (db.update(sql, new MapSqlParameterSource("active", change.active()).addValue("id", record)) != 1) {
      throw new IllegalArgumentException("Media record not found.");
    }
    audit.log(currentUser.id(auth), "MEDIA_VISIBILITY_UPDATED", kind, Long.toString(record),
        "active=" + change.active(), request.getRemoteAddr());
  }

  @DeleteMapping("/media-library/orphans/{id}")
  @Transactional
  public void scheduleOrphanCleanup(@PathVariable String id, Authentication auth, HttpServletRequest request) {
    permissions.require(auth, "CATALOG_MANAGE");
    if (!validId(id)) throw new IllegalArgumentException("Invalid media ID.");
    int changed = db.update("""
        UPDATE feature_media SET ready=FALSE
        WHERE id=:id AND purpose IN ('PORTFOLIO','REVIEW') AND retention_hold=FALSE AND ready=TRUE
          AND portfolio_id IS NULL AND review_id IS NULL AND complaint_id IS NULL
          AND expires_at<=UTC_TIMESTAMP()
        """, new MapSqlParameterSource("id", id));
    if (changed != 1) throw new IllegalArgumentException("This item is no longer eligible for orphan cleanup.");
    audit.log(currentUser.id(auth), "MEDIA_ORPHAN_RETIRE", "FEATURE_MEDIA", id, null, request.getRemoteAddr());
  }

  @DeleteMapping("/media-library/orphans/{kind}/{id}")
  @Transactional
  public void queueExpiredEvidence(@PathVariable String kind, @PathVariable String id,
      Authentication auth, HttpServletRequest request) {
    permissions.require(auth, "BOOKING_VIEW");
    permissions.require(auth, "BOOKING_MANAGE");
    if (!validId(id)) throw new IllegalArgumentException("Invalid media ID.");
    String statement = switch (Kind.valueOf(kind)) {
      case BOOKING_ORPHAN -> """
          UPDATE booking_photos SET state='EXPIRED'
          WHERE id=:id AND booking_id IS NULL AND expires_at<=UTC_TIMESTAMP() AND state<>'EXPIRED'
          """;
      case COMPLAINT_ORPHAN -> """
          UPDATE feature_media SET ready=FALSE
          WHERE id=:id AND purpose='COMPLAINT' AND portfolio_id IS NULL AND review_id IS NULL
            AND complaint_id IS NULL AND retention_hold=FALSE AND expires_at<=UTC_TIMESTAMP() AND ready=TRUE
          """;
      default -> throw new IllegalArgumentException("Media cannot be queued here.");
    };
    int changed = db.update(statement, new MapSqlParameterSource("id", id));
    if (changed == 1) {
      audit.log(currentUser.id(auth), "MEDIA_ORPHAN_RETIRE", kind, id, null, request.getRemoteAddr());
    }
  }

  private static boolean validId(String id) {
    return id != null && id.matches("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}");
  }

  @PutMapping(value="/media-library/portfolio/{id}/file", consumes="multipart/form-data")
  public Map<String,String> replacePortfolioFile(@PathVariable String id,
      @RequestParam("file") org.springframework.web.multipart.MultipartFile file,
      Authentication auth, HttpServletRequest request) {
    permissions.require(auth, "CATALOG_MANAGE");
    if (!validId(id)) throw new IllegalArgumentException("Invalid media ID.");
    long actor = currentUser.id(auth);
    String replacement = media.replacePortfolioMedia(actor, id, file,
        newId -> audit.log(actor, "MEDIA_FILE_REPLACED", "PORTFOLIO", id, newId, request.getRemoteAddr()));
    return Map.of("id", replacement);
  }

  public record RetentionChange(List<String> ids, Boolean hold) {}

  @PutMapping("/media-library/catalog-retention")
  @Transactional
  public Map<String,Integer> setCatalogRetention(@RequestBody RetentionChange change, Authentication auth,
      HttpServletRequest request) {
    permissions.require(auth, "CATALOG_MANAGE");
    return Map.of("updated", updateRetention(change, false, auth, request));
  }


  @PutMapping("/media-library/complaint-retention")
  @Transactional
  public Map<String,Integer> setComplaintRetention(@RequestBody RetentionChange change, Authentication auth, HttpServletRequest request) {
    permissions.require(auth, "BOOKING_VIEW");
    permissions.require(auth, "BOOKING_MANAGE");
    return Map.of("updated", updateRetention(change, true, auth, request));
  }

  private int updateRetention(RetentionChange change, boolean complaint, Authentication auth,
      HttpServletRequest request) {
    if (change.ids() == null || change.hold() == null || change.ids().isEmpty() || change.ids().size() > 25
        || change.ids().stream().anyMatch(id -> !validId(id))
        || change.ids().stream().distinct().count() != change.ids().size()) {
      throw new IllegalArgumentException("Select 1 to 25 distinct media items.");
    }
    var parameters = new MapSqlParameterSource("ids", change.ids()).addValue("hold", change.hold());
    String eligibility = complaint ? "purpose='COMPLAINT' AND complaint_id IS NOT NULL"
        : "((purpose='PORTFOLIO' AND portfolio_id IS NOT NULL) OR (purpose='REVIEW' AND review_id IS NOT NULL))";
    var locked = db.queryForList("SELECT id FROM feature_media WHERE id IN (:ids) AND " + eligibility
        + " AND ready=TRUE AND expires_at IS NULL ORDER BY id FOR UPDATE", parameters, String.class);
    if (locked.size() != change.ids().size()) {
      throw new IllegalArgumentException("All selected items must belong to the supported retention group.");
    }
    db.update("UPDATE feature_media SET retention_hold=:hold WHERE id IN (:ids)", parameters);
    long actor = currentUser.id(auth);
    for (String id : locked) {
      audit.log(actor, "MEDIA_RETENTION_HOLD", "FEATURE_MEDIA", id, "hold=" + change.hold(), request.getRemoteAddr());
    }
    return locked.size();
  }
}
