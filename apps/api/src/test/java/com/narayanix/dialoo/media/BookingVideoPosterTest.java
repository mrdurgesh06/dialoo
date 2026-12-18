package com.narayanix.dialoo.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.ByteArrayInputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

class BookingVideoPosterTest {
  @Test void generatesCompactJpegFromSupportedVideo() throws Exception {
    String ffmpeg=System.getenv().getOrDefault("BOOKING_FFMPEG","/usr/bin/ffmpeg");
    String ffprobe=System.getenv().getOrDefault("BOOKING_FFPROBE","/usr/bin/ffprobe");
    assumeTrue(Files.isExecutable(Path.of(ffmpeg)) && Files.isExecutable(Path.of(ffprobe)));
    var processor=new AttachmentProcessor(new ObjectMapper(),ffmpeg,ffprobe);
    try (var source=getClass().getResourceAsStream("/media/booking-poster-source.mp4")) {
      assertNotNull(source);
      var bytes=processor.thumbnail(new AttachmentProcessor.Attachment(source.readAllBytes(),"video/mp4","mp4"));
      assertNotNull(bytes);
      assertTrue(bytes.length<=256*1024);
      var image=ImageIO.read(new ByteArrayInputStream(bytes));
      assertNotNull(image);
      assertEquals(320,image.getWidth());
      assertEquals(180,image.getHeight());
    }
    assertNull(processor.thumbnail(new AttachmentProcessor.Attachment(new byte[]{1},"video/mp4","mp4")));
  }
}
