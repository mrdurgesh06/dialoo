package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.ProfileMediaService;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ProviderSummaryPerformanceTest {
  @Test void summariesUseOneDiscoveryQueryAndRemoveInternalUserId() {
    var db = mock(JdbcTemplate.class);
    var profiles = mock(ProfileMediaService.class);
    var controller = new CatalogController(db, null, null, profiles, null, null, null);
    var row = new HashMap<String,Object>();
    row.put("id", 7L); row.put("user_id", 99L);
    when(db.queryForList("SELECT * FROM v_provider_search WHERE id IN (?,?)", 7L, 8L))
        .thenReturn(List.of(row));
    var result = controller.providerSummaries(List.of(7L, 8L, 7L));
    assertEquals(1, result.size());
    assertFalse(result.get(0).containsKey("user_id"));
    verify(db).queryForList("SELECT * FROM v_provider_search WHERE id IN (?,?)", 7L, 8L);
    verifyNoMoreInteractions(db);
    verify(profiles).addPartnerArtwork(result, "id", "photo_url");
  }
  @Test void invalidSelectionNeverQueriesDatabase() {
    var db = mock(JdbcTemplate.class);
    var controller = new CatalogController(db, null, null, null, null, null, null);
    assertThrows(IllegalArgumentException.class, () -> controller.providerSummaries(Collections.nCopies(13, 1L)));
    assertThrows(IllegalArgumentException.class, () -> controller.providerSummaries(List.of(-1L)));
    assertTrue(controller.providerSummaries(List.of()).isEmpty());
    verifyNoInteractions(db);
  }
}
