package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.Sql;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Map;
import java.util.HashMap;
import java.util.Collections;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

@Service
public class ProfileMediaService {
  public record AvatarInput(@NotBlank @Size(max = 100) String name,
      @Size(max = 100) String nameHi, @NotBlank @Size(max = 60) String category,
      @NotBlank @Pattern(regexp = "CUSTOMER|PROVIDER|BOTH") String audience,
      @NotNull Integer displayOrder, @NotNull Boolean active) {}
  public record Avatar(long id, String name, String nameHi, String category, String audience,
      int displayOrder, boolean active, String url) {}
  public record Appearance(boolean uploadsEnabled, boolean personalPhoto, Long avatarId, String url, boolean publishPhoto) {}
  private record ImageRef(String id, String path) {}

  private final JdbcTemplate db;
  private final Sql sql;
  private final BlobStorage storage;
  private final TransactionTemplate tx;

  ProfileMediaService(JdbcTemplate db, Sql sql, BlobStorage storage, TransactionTemplate tx) {
    this.db = db;
    this.sql = sql;
    this.storage = storage;
    this.tx = tx;
  }

  public List<Avatar> avatars(String audience) {
    String query = """
        SELECT a.id,a.name,a.name_hi,a.category,a.audience,a.display_order,a.active,m.blob_path
        FROM profile_avatars a JOIN profile_media m ON m.id=a.media_id
        """;
    List<Object> args = audience == null ? List.of() : List.of(audience);
    if (audience != null) query += " WHERE a.active=TRUE AND a.audience IN ('BOTH', ?)";
    return db.query(query + " ORDER BY a.display_order,a.id", (row, index) -> new Avatar(
        row.getLong("id"), row.getString("name"), row.getString("name_hi"), row.getString("category"),
        row.getString("audience"), row.getInt("display_order"), row.getBoolean("active"),
        url(row.getString("blob_path"))), args.toArray());
  }

  public Appearance appearance(long userId, String actor) {
    var rows = db.query("""
        SELECT p.photo_id,p.publish_photo,m.blob_path,a.id AS avatar_id,am.blob_path AS avatar_path
        FROM account_profile_appearance p LEFT JOIN profile_media m ON m.id=p.photo_id
        LEFT JOIN profile_avatars a ON a.id=p.avatar_id AND a.active=TRUE AND a.audience IN ('BOTH',p.actor)
        LEFT JOIN profile_media am ON am.id=a.media_id WHERE p.user_id=? AND p.actor=?
        """, (row, index) -> {
      boolean personal = row.getString("photo_id") != null;
      long avatar = row.getLong("avatar_id");
      return new Appearance(storage.configured(), personal, avatar == 0 ? null : avatar,
          url(row.getString(personal ? "blob_path" : "avatar_path")),row.getBoolean("publish_photo"));
    }, userId, actor);
    return rows.isEmpty() ? new Appearance(storage.configured(), false, null, null, false) : rows.getFirst();
  }

  public void choose(long userId, String actor, Long avatarId) {
    tx.executeWithoutResult(status -> {
      String old = lockAppearance(userId, actor);
      if (avatarId != null && db.queryForList("""
          SELECT id FROM profile_avatars WHERE id=? AND active=TRUE AND audience IN ('BOTH',?) FOR UPDATE
          """, Long.class, avatarId, actor).isEmpty()) {
        throw new IllegalArgumentException("Avatar is not available for this profile.");
      }
      db.update("UPDATE account_profile_appearance SET avatar_id=?, photo_id=NULL, publish_photo=FALSE WHERE user_id=? AND actor=?",
          avatarId, userId, actor);
      retire(old);
    });
  }

  public void replacePhoto(long userId, String actor, MultipartFile file) {
    ImageRef image = upload("profiles/" + actor.toLowerCase(java.util.Locale.ROOT), file);
    tx.executeWithoutResult(status -> {
      String old = lockAppearance(userId, actor);
      db.update("UPDATE account_profile_appearance SET photo_id=?, publish_photo=FALSE WHERE user_id=? AND actor=?",
          image.id(), userId, actor);
      retain(image.id());
      retire(old);
    });
  }

  public void clearPhoto(long userId, String actor) {
    tx.executeWithoutResult(status -> {
      String old = lockAppearance(userId, actor);
      db.update("UPDATE account_profile_appearance SET photo_id=NULL, publish_photo=FALSE WHERE user_id=? AND actor=?", userId, actor);
      retire(old);
    });
  }

  public void setVisibility(long user, String actor, boolean published) {
    if (!"PROVIDER".equals(actor)) throw new IllegalArgumentException("Only partner profile photos can be shared.");
    if (db.update("""
        UPDATE account_profile_appearance SET publish_photo=?
        WHERE user_id=? AND actor='PROVIDER' AND photo_id IS NOT NULL
        """,published,user)==0) throw new IllegalArgumentException("Upload a profile photo first.");
  }

  public void addPartnerArtwork(List<Map<String,Object>> rows,String idKey,String imageKey) {
    if (!storage.configured()) return;
    var ids=rows.stream().map(row->row.get(idKey)).filter(Number.class::isInstance)
        .map(Number.class::cast).map(Number::longValue).distinct().toList();
    if (ids.isEmpty()) return;
    var artwork=new HashMap<Long,String>();
    db.query("""
        SELECT p.id,CASE WHEN app.publish_photo THEN COALESCE(photo.blob_path, avatar.blob_path)
          ELSE avatar.blob_path END AS path
        FROM v_provider_search p JOIN account_profile_appearance app ON app.user_id=p.user_id AND app.actor='PROVIDER'
        LEFT JOIN profile_media photo ON photo.id=app.photo_id
        LEFT JOIN profile_avatars a ON a.id=app.avatar_id AND a.active=TRUE AND a.audience IN ('BOTH','PROVIDER')
        LEFT JOIN profile_media avatar ON avatar.id=a.media_id
        WHERE p.id IN (
        """+String.join(",",Collections.nCopies(ids.size(),"?"))+")", row->{
      String value=url(row.getString("path"));
      if (value!=null) artwork.put(row.getLong("id"),value);
    },ids.toArray());
    for (var row:rows) {
      if (row.get(idKey) instanceof Number id && artwork.containsKey(id.longValue())) {
        row.put(imageKey,artwork.get(id.longValue()));
      }
    }
  }

  public long addAvatar(AvatarInput input, MultipartFile file) {
    ImageRef image = upload("avatars", file);
    return tx.execute(status -> {
      long id = sql.insert("""
          INSERT INTO profile_avatars(media_id,name,name_hi,category,audience,display_order,active)
          VALUES(?,?,?,?,?,?,?)
          """, image.id(), input.name().trim(), input.nameHi(), input.category().trim(), input.audience(),
          input.displayOrder(), input.active());
      retain(image.id());
      return id;
    });
  }

  public void editAvatar(long id, AvatarInput input) {
    db.update("""
        UPDATE profile_avatars SET name=?,name_hi=?,category=?,audience=?,display_order=?,active=? WHERE id=?
        """, input.name().trim(), input.nameHi(), input.category().trim(), input.audience(),
        input.displayOrder(), input.active(), id);
  }

  public void replaceAvatar(long id, MultipartFile file) {
    ImageRef image = upload("avatars", file);
    tx.executeWithoutResult(status -> {
      String old = db.queryForObject("SELECT media_id FROM profile_avatars WHERE id=? FOR UPDATE", String.class, id);
      db.update("UPDATE profile_avatars SET media_id=? WHERE id=?", image.id(), id);
      retain(image.id());
      retire(old);
    });
  }

  private String lockAppearance(long userId, String actor) {
    db.update("""
        INSERT INTO account_profile_appearance(user_id,actor) VALUES(?,?)
        ON DUPLICATE KEY UPDATE user_id=user_id
        """, userId, actor);
    return db.queryForObject("SELECT photo_id FROM account_profile_appearance WHERE user_id=? AND actor=? FOR UPDATE",
        String.class, userId, actor);
  }

  private ImageRef upload(String folder, MultipartFile file) {
    if (!storage.configured()) throw new IllegalStateException("Profile artwork storage is not configured.");
    BookingPhoto photo = BookingPhoto.read(file);
    String id = UUID.randomUUID().toString();
    String path = folder + "/" + id + "." + photo.extension();
    db.update("INSERT INTO profile_media(id,blob_path,retire_after) VALUES(?,?,UTC_TIMESTAMP()+INTERVAL 1 HOUR)", id, path);
    storage.upload(path, photo.data(), photo.contentType());
    return new ImageRef(id, path);
  }

  private void retain(String id) {
    db.update("UPDATE profile_media SET retire_after=NULL WHERE id=?", id);
  }

  private void retire(String id) {
    if (id != null) db.update("UPDATE profile_media SET retire_after=UTC_TIMESTAMP()+INTERVAL 5 MINUTE WHERE id=?", id);
  }

  private String url(String path) {
    if (path == null || !storage.configured()) return null;
    try {
      return storage.readUrl(path).toString();
    } catch (IllegalStateException unavailable) {
      return null;
    }
  }

  @Scheduled(fixedDelay = 300_000)
  public void cleanRetired() {
    if (!storage.configured()) return;
    for (ImageRef image : db.query("""
        SELECT id,blob_path FROM profile_media m WHERE
          (m.retire_after<=UTC_TIMESTAMP() OR (m.retire_after IS NULL AND m.created_at<=UTC_TIMESTAMP()-INTERVAL 1 HOUR))
          AND NOT EXISTS (SELECT 1 FROM profile_avatars a WHERE a.media_id=m.id)
          AND NOT EXISTS (SELECT 1 FROM account_profile_appearance p WHERE p.photo_id=m.id)
        LIMIT 40
        """, (row, index) -> new ImageRef(row.getString("id"), row.getString("blob_path")))) {
      try {
        storage.delete(image.path());
        db.update("DELETE FROM profile_media WHERE id=?", image.id());
      } catch (IllegalStateException unavailable) {
        return;
      }
    }
  }
}
