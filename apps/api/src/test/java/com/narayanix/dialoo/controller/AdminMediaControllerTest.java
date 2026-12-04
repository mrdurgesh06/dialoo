package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.BlobStorage;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.ForbiddenException;
import com.narayanix.dialoo.service.PermissionService;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.*;

class AdminMediaControllerTest {
  private static final String VALID_ID = "6c4be531-cc30-41af-9c54-6a45c28c54a0";
  private final JdbcTemplate database = mock(JdbcTemplate.class);
  private final PermissionService permissions = mock(PermissionService.class);
  private final AuditService audit = mock(AuditService.class);
  private final Authentication actor = mock(Authentication.class);
  private final HttpServletRequest request = mock(HttpServletRequest.class);
  private final AdminMediaController controller = new AdminMediaController(
      database, permissions, mock(BlobStorage.class), audit, mock(CurrentUser.class), null);

  @Test void bulkRetentionRequiresWritePermissionBeforeAnyDatabaseOperation() {
    doThrow(new ForbiddenException("Forbidden")).when(permissions).require(actor, "BOOKING_MANAGE");
    assertThrows(ForbiddenException.class, () -> controller.setComplaintRetention(
        new AdminMediaController.RetentionChange(List.of(VALID_ID), true), actor, request));
    verify(permissions).require(actor, "BOOKING_VIEW");
    verifyNoInteractions(database, audit);
  }

  @Test void duplicateIdsFailBeforeAnyDatabaseOperation() {
    assertThrows(IllegalArgumentException.class, () -> controller.setComplaintRetention(
        new AdminMediaController.RetentionChange(List.of(VALID_ID, VALID_ID), false), actor, request));
    verifyNoInteractions(database, audit);
  }

  @Test void orphanCleanupRequiresCatalogManagementBeforeDatabaseAccess() {
    doThrow(new ForbiddenException("Forbidden")).when(permissions).require(actor, "CATALOG_MANAGE");
    assertThrows(ForbiddenException.class, () -> controller.scheduleOrphanCleanup(VALID_ID, actor, request));
    verifyNoInteractions(database, audit);
  }

  @Test void immutableProfileMetadataCannotBeEdited() {
    assertThrows(IllegalArgumentException.class, () -> controller.editMetadata(
        "PROFILE", VALID_ID, new AdminMediaController.MetadataChange("Label", null, null), actor, request));
    verify(permissions).require(actor, "USER_VIEW");
    verifyNoInteractions(database, audit);
  }

  @Test void complaintMetadataRequiresManagementPermissionBeforeReadingOrWriting() {
    doThrow(new ForbiddenException("Forbidden")).when(permissions).require(actor, "BOOKING_MANAGE");
    assertThrows(ForbiddenException.class, () -> controller.editMetadata(
        "COMPLAINT", VALID_ID, new AdminMediaController.MetadataChange("Label", null, null), actor, request));
    verifyNoInteractions(database, audit);
  }

  @Test void portfolioReplacementRequiresCatalogPermissionBeforeUsingStorage() {
    doThrow(new ForbiddenException("Forbidden")).when(permissions).require(actor, "CATALOG_MANAGE");
    assertThrows(ForbiddenException.class, () -> controller.replacePortfolioFile(VALID_ID, null, actor, request));
    verifyNoInteractions(database, audit);
  }

  @Test void successfulMetadataEditWritesAudit() {
    when(database.query(any(org.springframework.jdbc.core.PreparedStatementCreator.class),
        org.mockito.ArgumentMatchers.<org.springframework.jdbc.core.RowMapper<Long>>any())).thenReturn(List.of(1L));
    controller.editMetadata("PORTFOLIO", VALID_ID, new AdminMediaController.MetadataChange("Label", null, "Staff"),
        actor, request);
    verify(database).update(any(org.springframework.jdbc.core.PreparedStatementCreator.class));
    verify(audit).log(0L, "MEDIA_METADATA_UPDATED", "PORTFOLIO", VALID_ID, null, null);
  }

  @Test void mixedOrMissingRetentionRecordsDoNotChangeAnySelectedAssets() {
    when(database.query(any(org.springframework.jdbc.core.PreparedStatementCreator.class),
        org.mockito.ArgumentMatchers.<org.springframework.jdbc.core.RowMapper<String>>any())).thenReturn(List.of());
    assertThrows(IllegalArgumentException.class, () -> controller.setCatalogRetention(
        new AdminMediaController.RetentionChange(List.of(VALID_ID), true), actor, request));
    verify(database, never()).update(any(org.springframework.jdbc.core.PreparedStatementCreator.class));
    verifyNoInteractions(audit);
  }

  @Test void complaintHoldWritesAnAuditEntryForEachLockedAsset() {
    when(database.query(any(org.springframework.jdbc.core.PreparedStatementCreator.class),
        org.mockito.ArgumentMatchers.<org.springframework.jdbc.core.RowMapper<String>>any())).thenReturn(List.of(VALID_ID));
    var result = controller.setComplaintRetention(
        new AdminMediaController.RetentionChange(List.of(VALID_ID), true), actor, request);
    org.junit.jupiter.api.Assertions.assertEquals(1, result.get("updated"));
    verify(audit).log(0L, "MEDIA_RETENTION_HOLD", "FEATURE_MEDIA", VALID_ID, "hold=true", null);
  }

  @Test void orphanRetirementDoesNotAuditAReferencedOrProtectedAssetAsRemoved() {
    assertThrows(IllegalArgumentException.class, () -> controller.scheduleOrphanCleanup(VALID_ID, actor, request));
    var statement = org.mockito.ArgumentCaptor.forClass(org.springframework.jdbc.core.PreparedStatementCreator.class);
    verify(database).update(statement.capture());
    String query = ((org.springframework.jdbc.core.SqlProvider) statement.getValue()).getSql();
    for (String guard : List.of("portfolio_id IS NULL", "review_id IS NULL", "complaint_id IS NULL",
        "retention_hold=FALSE", "expires_at<=UTC_TIMESTAMP()")) {
      org.junit.jupiter.api.Assertions.assertTrue(query.contains(guard), guard);
    }
    verifyNoInteractions(audit);
  }
}
