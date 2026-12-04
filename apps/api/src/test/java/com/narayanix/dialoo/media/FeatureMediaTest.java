package com.narayanix.dialoo.media;

import java.util.List;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class FeatureMediaTest {
  private static final String ID="12345678-1234-5678-1234-567812345678";

  @Test void acceptsValidDraftsAndRejectsDuplicates() {
    assertDoesNotThrow(()->FeatureMedia.validateIds(FeatureMedia.Purpose.COMPLAINT,List.of(ID)));
    assertThrows(IllegalArgumentException.class,
        ()->FeatureMedia.validateIds(FeatureMedia.Purpose.PORTFOLIO,List.of(ID,ID)));
    assertThrows(IllegalArgumentException.class,
        ()->FeatureMedia.validateIds(FeatureMedia.Purpose.REVIEW,List.of("../photo.png")));
  }

  @Test void invalidReplacementLeavesTheOriginalAttached() {
    var db = mock(org.springframework.jdbc.core.JdbcTemplate.class);
    var storage = mock(BlobStorage.class);
    var processor = mock(AttachmentProcessor.class);
    var file = mock(org.springframework.web.multipart.MultipartFile.class);
    var tx = mock(org.springframework.transaction.support.TransactionTemplate.class);
    when(db.queryForList(anyString(), eq(Long.class), eq(ID))).thenReturn(List.of(42L));
    when(storage.configured()).thenReturn(true);
    when(processor.read(file, 5, 25, 30)).thenThrow(new IllegalArgumentException("Invalid upload"));
    var media = new FeatureMedia(db, storage, processor, tx, null);
    assertThrows(IllegalArgumentException.class, () -> media.replacePortfolioMedia(5L, ID, file,
        ignored -> fail("A failed replacement must not produce a success audit")));
    verify(db).queryForList(anyString(), eq(Long.class), eq(ID));
    verifyNoMoreInteractions(db);
    verify(storage).configured();
    verifyNoMoreInteractions(storage);
    verifyNoInteractions(tx);
  }

  @Test void retentionHoldPreventsOwnerFromRetiringReferencedMedia() {
    var db = mock(org.springframework.jdbc.core.JdbcTemplate.class);
    when(db.queryForList(anyString(), eq(Boolean.class), eq(42L))).thenReturn(List.of(true));
    var media = new FeatureMedia(db, null, null, null, null);
    assertThrows(IllegalArgumentException.class, () -> media.retireAll(FeatureMedia.Purpose.PORTFOLIO, 42L));
    verify(db).queryForList(anyString(), eq(Boolean.class), eq(42L));
    verifyNoMoreInteractions(db);
  }

  @Test void failedStorageUploadDoesNotEnterTheReferenceSwapTransaction() {
    var db = mock(org.springframework.jdbc.core.JdbcTemplate.class);
    var storage = mock(BlobStorage.class);
    var processor = mock(AttachmentProcessor.class);
    var file = mock(org.springframework.web.multipart.MultipartFile.class);
    var tx = mock(org.springframework.transaction.support.TransactionTemplate.class);
    when(db.queryForList(anyString(), eq(Long.class), eq(ID))).thenReturn(List.of(42L));
    when(storage.configured()).thenReturn(true);
    when(processor.read(file, 5, 25, 30))
        .thenReturn(new AttachmentProcessor.Attachment(new byte[]{1}, "image/jpeg", "jpg"));
    doThrow(new IllegalStateException("Storage offline")).when(storage)
        .upload(anyString(), any(byte[].class), eq("image/jpeg"));
    var media = new FeatureMedia(db, storage, processor, tx, null);
    assertThrows(IllegalStateException.class, () -> media.replacePortfolioMedia(5L, ID, file,
        ignored -> fail("A failed storage upload must not produce a success audit")));
    verify(tx).executeWithoutResult(any());
    verify(tx, never()).execute(any());
    verify(db).queryForList(anyString(), eq(Long.class), eq(ID));
    verifyNoMoreInteractions(db);
  }
}
