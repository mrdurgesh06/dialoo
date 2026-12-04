package com.narayanix.dialoo.media;

import java.net.URI;

public interface BlobStorage {
  boolean configured();
  void upload(String path, byte[] data, String contentType);
  URI readUrl(String path);
  void delete(String path);
}
