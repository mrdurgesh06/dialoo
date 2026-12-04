package com.narayanix.dialoo.media;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Locale;
import javax.imageio.ImageIO;
import javax.imageio.stream.MemoryCacheImageInputStream;
import org.springframework.web.multipart.MultipartFile;

record BookingPhoto(byte[] data, String contentType, String extension) {
  static final int MAX_BYTES = 5 * 1024 * 1024;

  static BookingPhoto read(MultipartFile file) {
    if (file.isEmpty() || file.getSize() > MAX_BYTES) {
      throw new IllegalArgumentException("Choose a photo up to 5 MB.");
    }
    try (var input = new MemoryCacheImageInputStream(file.getInputStream())) {
      var readers = ImageIO.getImageReaders(input);
      if (!readers.hasNext()) throw invalid();
      var reader = readers.next();
      try {
        String format = reader.getFormatName().toLowerCase(Locale.ROOT);
        String type = switch (format) {
          case "jpeg" -> "image/jpeg";
          case "png" -> "image/png";
          default -> throw invalid();
        };
        String name = file.getOriginalFilename();
        String lower = name == null ? "" : name.toLowerCase(Locale.ROOT);
        boolean extensionMatches = format.equals("jpeg")
            ? lower.endsWith(".jpg") || lower.endsWith(".jpeg") : lower.endsWith(".png");
        if (!type.equalsIgnoreCase(file.getContentType()) || !extensionMatches) throw invalid();

        reader.setInput(input, true, true);
        int width = reader.getWidth(0), height = reader.getHeight(0);
        if (width < 1 || height < 1 || width > 4096 || height > 4096
            || (long) width * height > 12_000_000) {
          throw new IllegalArgumentException("Choose a photo up to 4096 pixels per side and 12 megapixels.");
        }
        BufferedImage image = reader.read(0);
        try (var output = new ByteArrayOutputStream()) {
          if (!ImageIO.write(image, format, output)) throw invalid();
          if (output.size() > MAX_BYTES) throw new IllegalArgumentException("Choose a smaller photo.");
          return new BookingPhoto(output.toByteArray(), type, format.equals("jpeg") ? "jpg" : format);
        } finally {
          image.flush();
        }
      } finally {
        reader.dispose();
      }
    } catch (IOException error) {
      throw invalid();
    }
  }

  private static IllegalArgumentException invalid() {
    return new IllegalArgumentException("Choose a valid JPG or PNG photo.");
  }
}
