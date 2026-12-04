package com.narayanix.dialoo.media;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

import static org.junit.jupiter.api.Assertions.*;

class BookingPhotoTest {
  @Test void acceptsAndReencodesValidPng() throws Exception {
    BookingPhoto photo = BookingPhoto.read(file("room.png", "image/png", png(8, 8)));
    assertEquals("image/png", photo.contentType());
    assertEquals("png", photo.extension());
    assertTrue(photo.data().length > 0);
  }

  @Test void rejectsMismatchedMimeExtensionAndSignature() throws Exception {
    byte[] png = png(1, 1);
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhoto.read(file("room.png", "image/jpeg", png)));
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhoto.read(file("room.jpg", "image/png", png)));
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhoto.read(file("room.png", "image/png", new byte[] {1, 2, 3})));
  }

  @Test void rejectsExcessiveDimensionsAndBytes() throws Exception {
    byte[] tooWide = png(4097, 1);
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhoto.read(file("room.png", "image/png", tooWide)));
    assertThrows(IllegalArgumentException.class,
        () -> BookingPhoto.read(file("room.png", "image/png", new byte[BookingPhoto.MAX_BYTES + 1])));
  }

  private static MockMultipartFile file(String filename, String mime, byte[] data) {
    return new MockMultipartFile("file", filename, mime, data);
  }

  private static byte[] png(int width, int height) throws Exception {
    try (var out = new ByteArrayOutputStream()) {
      ImageIO.write(new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB), "png", out);
      return out.toByteArray();
    }
  }
}
