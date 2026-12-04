package com.narayanix.dialoo.media;

import java.net.URI;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;

import static org.junit.jupiter.api.Assertions.*;

class ProfileMediaServiceTest {
  private final BlobStorage storage = new BlobStorage() {
    @Override public boolean configured() { return true; }
    @Override public void upload(String path, byte[] data, String type) { fail("Unexpected upload"); }
    @Override public URI readUrl(String path) { return fail("Unexpected signing"); }
    @Override public void delete(String path) { fail("Unexpected blob deletion"); }
  };

  @Test void wrongAudienceOrInactiveAvatarDoesNotUpdateAppearance() {
    JdbcTemplate db = new JdbcTemplate() {
      @Override public int update(String sql, Object... args) {
        assertTrue(sql.contains("INSERT INTO account_profile_appearance"));
        assertArrayEquals(new Object[]{24L, "PROVIDER"}, args);
        return 1;
      }
      @Override public <T> T queryForObject(String sql, Class<T> type, Object... args) {
        assertTrue(sql.contains("FOR UPDATE"));
        return null;
      }
      @Override public <T> List<T> queryForList(String sql, Class<T> type, Object... args) {
        assertTrue(sql.contains("active=TRUE"));
        assertTrue(sql.contains("audience IN ('BOTH',?)"));
        assertArrayEquals(new Object[]{99L, "PROVIDER"}, args);
        return List.of();
      }
    };
    var tx = new TransactionTemplate() {
      @Override public <T> T execute(org.springframework.transaction.support.TransactionCallback<T> callback) {
        return callback.doInTransaction(new org.springframework.transaction.support.SimpleTransactionStatus());
      }
    };
    var media = new ProfileMediaService(db, null, storage, tx);
    assertThrows(IllegalArgumentException.class, () -> media.choose(24, "PROVIDER", 99L));
  }

  @Test void publicArtworkQueryRequiresPartnerScopeAndPersonalPhotoOptIn() {
    var db = new JdbcTemplate() {
      @Override public void query(String sql, org.springframework.jdbc.core.RowCallbackHandler handler, Object... args) {
        assertTrue(sql.contains("app.actor='PROVIDER'"));
        assertTrue(sql.contains("CASE WHEN app.publish_photo THEN COALESCE(photo.blob_path, avatar.blob_path)"));
        assertTrue(sql.contains("ELSE avatar.blob_path"));
        assertTrue(sql.contains("a.active=TRUE"));
        assertArrayEquals(new Object[]{24L}, args);
      }
    };
    var row = new java.util.HashMap<String,Object>();
    row.put("id", 24L);
    new ProfileMediaService(db, null, storage, null).addPartnerArtwork(List.of(row), "id", "photo_url");
    assertFalse(row.containsKey("photo_url"));
  }
}
