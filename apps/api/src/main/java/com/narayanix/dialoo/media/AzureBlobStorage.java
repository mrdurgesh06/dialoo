package com.narayanix.dialoo.media;

import com.azure.core.util.BinaryData;
import com.azure.core.util.Context;
import com.azure.identity.ManagedIdentityCredentialBuilder;
import com.azure.storage.blob.models.UserDelegationKey;
import com.azure.storage.blob.BlobContainerClient;
import com.azure.storage.blob.BlobContainerClientBuilder;
import com.azure.storage.blob.models.BlobHttpHeaders;
import com.azure.storage.blob.models.BlobRequestConditions;
import com.azure.storage.blob.options.BlobParallelUploadOptions;
import com.azure.storage.blob.sas.BlobSasPermission;
import com.azure.storage.blob.sas.BlobServiceSasSignatureValues;
import com.azure.storage.common.sas.SasProtocol;
import java.net.URI;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
final class AzureBlobStorage implements BlobStorage {
  private final BlobContainerClient container;
  private final MediaScanner scanner;
  private final boolean managedIdentity;
  private UserDelegationKey delegation;
  private OffsetDateTime delegationRefreshAt;

  AzureBlobStorage(
      @Value("${AZURE_STORAGE_CONNECTION_STRING:}") String connection,
      @Value("${AZURE_STORAGE_CONTAINER_NAME:dialoo}") String containerName,
      @Value("${AZURE_STORAGE_ACCOUNT_URL:}") String accountUrl,
      @Value("${AZURE_STORAGE_MANAGED_IDENTITY_CLIENT_ID:}") String identityClientId,MediaScanner scanner) {
    this.scanner=scanner;
    managedIdentity = connection.isBlank() && !accountUrl.isBlank();
    if (managedIdentity) {
      URI endpoint=URI.create(accountUrl);
      if (!"https".equals(endpoint.getScheme()) || endpoint.getHost()==null || endpoint.getUserInfo()!=null) {
        throw new IllegalArgumentException("Azure storage account URL must be HTTPS.");
      }
      var credentials=new ManagedIdentityCredentialBuilder();
      if (!identityClientId.isBlank()) credentials.clientId(identityClientId);
      container=new BlobContainerClientBuilder().endpoint(accountUrl).containerName(containerName)
          .credential(credentials.build()).buildClient();
    } else {
      container = connection.isBlank() ? null : new BlobContainerClientBuilder()
          .connectionString(connection).containerName(containerName).buildClient();
    }
  }

  @Override public boolean configured() {
    return container != null;
  }

  @Override public void upload(String path, byte[] data, String contentType) {
    requireStorage();
    scanner.scan(data);
    try {
      var options = new BlobParallelUploadOptions(BinaryData.fromBytes(data))
          .setHeaders(new BlobHttpHeaders().setContentType(contentType)
              .setCacheControl("private, no-store"))
          .setRequestConditions(new BlobRequestConditions().setIfNoneMatch("*"));
      container.getBlobClient(path).uploadWithResponse(options, Duration.ofSeconds(25), Context.NONE);
    } catch (RuntimeException failure) {
      throw new IllegalStateException("Photo storage is temporarily unavailable.");
    }
  }

  @Override public URI readUrl(String path) {
    requireStorage();
    try {
      var blob = container.getBlobClient(path);
      var signature = new BlobServiceSasSignatureValues(
          OffsetDateTime.now(ZoneOffset.UTC).plusMinutes(5),
          new BlobSasPermission().setReadPermission(true)).setProtocol(SasProtocol.HTTPS_ONLY);
      String signed = managedIdentity ? blob.generateUserDelegationSas(signature, delegationKey())
          : blob.generateSas(signature);
      return URI.create(blob.getBlobUrl() + "?" + signed);
    } catch (RuntimeException failure) {
      throw new IllegalStateException("Photo storage is temporarily unavailable.");
    }
  }

  private synchronized UserDelegationKey delegationKey() {
    OffsetDateTime now=OffsetDateTime.now(ZoneOffset.UTC);
    if (delegation==null || !now.isBefore(delegationRefreshAt)) {
      delegation=container.getServiceClient().getUserDelegationKey(now.minusMinutes(5),now.plusHours(1));
      delegationRefreshAt=now.plusMinutes(45);
    }
    return delegation;
  }

  @Override public byte[] readPublicBanner(String path, int limit) {
    requireStorage();
    var blob=container.getBlobClient(path);
    if (blob.getProperties().getBlobSize()>limit) return null;
    return blob.downloadContent().toBytes();
  }

  @Override public void delete(String path) {
    requireStorage();
    try {
      container.getBlobClient(path).deleteIfExists();
    } catch (RuntimeException failure) {
      throw new IllegalStateException("Photo storage is temporarily unavailable.");
    }
  }

  private void requireStorage() {
    if (!configured()) throw new IllegalStateException("Booking photo storage is not configured.");
  }
}
