package com.narayanix.dialoo.media;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

@Service
public class BannerMedia {
  private static final List<String> VARIANTS = List.of("mobile", "desktop");
  private final JdbcTemplate db;
  private final BlobStorage storage;
  private final TransactionTemplate tx;
  private final ObjectMapper json;

  BannerMedia(JdbcTemplate db, BlobStorage storage, TransactionTemplate tx, ObjectMapper json) {
    this.db = db;
    this.storage = storage;
    this.tx = tx;
    this.json = json;
  }

  public String encode(BannerPresentation presentation) {
    if (presentation == null) return null;
    try {
      return json.writeValueAsString(presentation);
    } catch (JsonProcessingException invalid) {
      throw new IllegalArgumentException("Invalid banner presentation.");
    }
  }

  public Map<String, Object> display(Map<String, Object> row) {
    Map<String, Object> data = new LinkedHashMap<>(row);
    for (String variant : VARIANTS) {
      Object path = data.remove(variant + "_blob_path");
      if (path instanceof String blob && storage.configured()) {
        try {
          data.put(variant + "_image_url", storage.readUrl(blob).toString());
        } catch (IllegalStateException unavailable) {
          // Leave the banner text accessible while image signing is unavailable.
        }
      }
    }
    if (data.get("presentation") instanceof String raw) {
      try {
        data.put("presentation", json.readValue(raw, BannerPresentation.class));
      } catch (JsonProcessingException invalid) {
        data.remove("presentation");
      }
    }
    return data;
  }

  public Map<String,Object> publicDisplay(Map<String,Object> row) {
    var result=display(row);
    if (result.get("presentation") instanceof BannerPresentation config && Boolean.TRUE.equals(config.publicArtwork())) {
      for (String variant:VARIANTS) {
        if (row.get(variant+"_blob_path") instanceof String blob) {
          result.put(variant+"_artwork_version",blob.substring(blob.lastIndexOf('/')+1));
        }
      }
    }
    return result;
  }

  public Map<String,Object> publicArtwork(long id,String variant,String platform) {
    String column=columnFor(variant);
    if (!List.of("APP","WEB").contains(platform)) throw new IllegalArgumentException("Invalid banner platform.");
    if (!storage.configured()) return Map.of();
    var rows=db.queryForList("""
      SELECT %s AS blob, presentation FROM banners
      WHERE id=? AND is_active=TRUE AND (starts_at IS NULL OR starts_at<=UTC_TIMESTAMP())
        AND (ends_at IS NULL OR ends_at>UTC_TIMESTAMP())
      """.formatted(column),id);
    if (rows.isEmpty()) return Map.of();
    var row=rows.getFirst();
    if (!(row.get("presentation") instanceof String raw) || !(row.get("blob") instanceof String blob)) return Map.of();
    try {
      var config=json.readValue(raw,BannerPresentation.class);
      if (!Boolean.TRUE.equals(config.publicArtwork()) ||
          !("BOTH".equals(config.platform()) || platform.equals(config.platform()))) return Map.of();
      if (!blob.matches("banners/"+variant+"/[a-f0-9-]{36}\\.(jpg|jpeg|png|webp)")) return Map.of();
      var bytes=storage.readPublicBanner(blob,256*1024);
      if (bytes==null || bytes.length>256*1024) return Map.of();
      String type=blob.endsWith(".png")?"png":blob.endsWith(".webp")?"webp":"jpeg";
      return Map.of("version",blob.substring(blob.lastIndexOf('/')+1),
          "data","data:image/"+type+";base64,"+java.util.Base64.getEncoder().encodeToString(bytes));
    } catch (JsonProcessingException | RuntimeException invalid) {
      return Map.of();
    }
  }

  public void replaceImage(long id, String variant, MultipartFile file) {
    if (!storage.configured()) throw new IllegalStateException("Banner image storage is not configured.");
    String column = columnFor(variant);
    BookingPhoto image = BookingPhoto.read(file);
    String path = "banners/" + variant + "/" + UUID.randomUUID() + "." + image.extension();
    // Record an unclaimed upload before calling Azure so an interrupted upload is still collected.
    db.update("INSERT INTO retired_banner_blobs(blob_path, delete_after) VALUES(?, UTC_TIMESTAMP()+INTERVAL 1 HOUR)", path);
    storage.upload(path, image.data(), image.contentType());
    tx.executeWithoutResult(status -> {
      String previous = lock(id).get(column);
      db.update("UPDATE banners SET " + column + "=? WHERE id=?", path, id);
      db.update("DELETE FROM retired_banner_blobs WHERE blob_path=?", path);
      retire(previous);
    });
  }

  public void removeImage(long id, String variant) {
    String column = columnFor(variant);
    tx.executeWithoutResult(status -> {
      String previous = lock(id).get(column);
      db.update("UPDATE banners SET " + column + "=NULL WHERE id=?", id);
      retire(previous);
    });
  }

  public void deleteBanner(long id) {
    tx.executeWithoutResult(status -> {
      Map<String, String> images = lock(id);
      db.update("DELETE FROM banners WHERE id=?", id);
      images.values().forEach(this::retire);
    });
  }

  private Map<String, String> lock(long id) {
    return db.queryForObject("""
        SELECT mobile_blob_path, desktop_blob_path FROM banners WHERE id=? FOR UPDATE
        """, (row, index) -> {
      Map<String, String> images = new LinkedHashMap<>();
      images.put("mobile_blob_path", row.getString("mobile_blob_path"));
      images.put("desktop_blob_path", row.getString("desktop_blob_path"));
      return images;
    }, id);
  }

  private static String columnFor(String variant) {
    if (!VARIANTS.contains(variant)) throw new IllegalArgumentException("Choose mobile or desktop artwork.");
    return variant + "_blob_path";
  }

  private void retire(String path) {
    if (path != null) {
      db.update("INSERT IGNORE INTO retired_banner_blobs(blob_path, delete_after) VALUES(?, UTC_TIMESTAMP()+INTERVAL 5 MINUTE)", path);
    }
  }

  @Scheduled(fixedDelay = 300_000)
  public void clearRetiredImages() {
    if (!storage.configured()) return;
    for (String path : db.queryForList("""
        SELECT r.blob_path FROM retired_banner_blobs r WHERE r.delete_after<=UTC_TIMESTAMP()
          AND NOT EXISTS (SELECT 1 FROM banners b WHERE b.mobile_blob_path=r.blob_path OR b.desktop_blob_path=r.blob_path)
        ORDER BY delete_after LIMIT 40
        """, String.class)) {
      try {
        storage.delete(path);
        db.update("DELETE FROM retired_banner_blobs WHERE blob_path=?", path);
      } catch (IllegalStateException unavailable) {
        return;
      }
    }
  }
}
