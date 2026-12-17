package com.narayanix.dialoo.media;

import java.net.URI;

public interface BlobStorage {
  boolean configured();
  void upload(String path, byte[] data, String contentType);
  URI readUrl(String path);
  default byte[] readPublicBanner(String path, int limit) { return null; }
  void delete(String path);
}
