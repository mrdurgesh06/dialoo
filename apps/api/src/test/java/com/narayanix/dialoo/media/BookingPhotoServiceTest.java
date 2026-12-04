package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.ForbiddenException;
import java.net.URI;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;

import static org.junit.jupiter.api.Assertions.*;

class BookingPhotoServiceTest {
  private int databaseCalls;
  private final JdbcTemplate db = new JdbcTemplate() {
    @Override public <T> T queryForObject(String sql, Class<T> type, Object... args) {
      databaseCalls++;
      assertArrayEquals(new Object[] {7L, 11L, 11L}, args);
      return type.cast(0);
    }

    @Override public <T> List<T> queryForList(String sql, Class<T> type, Object... args) {
      databaseCalls++;
      assertArrayEquals(new Object[] {"other-draft", 7L}, args);
      return List.of();
    }
  };
  private final BlobStorage storage = new BlobStorage() {
    @Override public boolean configured() { return true; }
    @Override public void upload(String path, byte[] data, String type) { fail("Unexpected upload"); }
    @Override public URI readUrl(String path) { return fail("Unexpected signed URL"); }
    @Override public void delete(String path) { fail("Unexpected delete"); }
  };
  private final BookingPhotoService service = new BookingPhotoService(db, storage, new TransactionTemplate(), null, null);

  @Test void deniesPhotoAccessBeforeGeneratingSignedUrls() {
    assertThrows(ForbiddenException.class, () -> service.list(7, 11));
    assertEquals(1, databaseCalls);
  }

  @Test void acceptsOnlyEvidenceForTheCurrentBookingStage() {
    assertDoesNotThrow(() -> BookingPhotoService.verifyEvidenceStage("BEFORE", List.of("ACCEPTED")));
    assertDoesNotThrow(() -> BookingPhotoService.verifyEvidenceStage("BEFORE", List.of("ON_THE_WAY")));
    assertDoesNotThrow(() -> BookingPhotoService.verifyEvidenceStage("AFTER", List.of("IN_PROGRESS")));
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhotoService.verifyEvidenceStage("AFTER", List.of("ON_THE_WAY")));
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhotoService.verifyEvidenceStage("BEFORE", List.of("IN_PROGRESS")));
    assertThrows(ForbiddenException.class,
        () -> BookingPhotoService.verifyEvidenceStage("BEFORE", List.of()));
  }

  @Test void missingOrForeignDraftAbortsBookingAttachment() {
    assertThrows(IllegalArgumentException.class,
        () -> service.lockDrafts(7, List.of("other-draft")));
    assertEquals(1, databaseCalls);
  }

  @Test void disallowsDuplicateDraftIdsWithoutTouchingStorageOrDatabase() {
    assertThrows(IllegalArgumentException.class,
        () -> service.lockDrafts(7, List.of("draft", "draft")));
    assertEquals(0, databaseCalls);
  }
}
