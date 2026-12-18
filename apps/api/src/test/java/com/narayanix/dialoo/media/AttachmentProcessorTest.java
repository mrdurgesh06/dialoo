package com.narayanix.dialoo.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;

import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

class AttachmentProcessorTest {
  @TempDir Path tmp;
  private final AttachmentProcessor processor = new AttachmentProcessor(
      new ObjectMapper(), System.getenv().getOrDefault("FFMPEG_PATH", "/usr/bin/ffmpeg"), System.getenv().getOrDefault("FFPROBE_PATH", "/usr/bin/ffprobe"));

  @Test void discriminatesMp4AndWebpSignatures() {
    assertTrue(AttachmentProcessor.signature("0000ftypmp42".getBytes(StandardCharsets.US_ASCII), true));
    assertTrue(AttachmentProcessor.signature("RIFF0000WEBP".getBytes(StandardCharsets.US_ASCII), false));
    assertFalse(AttachmentProcessor.signature("RIFF0000WEBP".getBytes(StandardCharsets.US_ASCII), true));
    assertFalse(AttachmentProcessor.signature(new byte[0], false));
  }

  @Test void compressesMp4AndRejectsVideoAboveDurationLimit() throws Exception {
    assumeTrue(processor.enabled(), "FFmpeg and ffprobe required");
    Path input = tmp.resolve("fixture.mp4");
    generate("color=size=32x32:rate=10", "2", input);
    MockMultipartFile file = new MockMultipartFile("file", "fixture.mp4", "video/mp4", Files.readAllBytes(input));
    var output = processor.read(file, 5, 25, 3);
    assertEquals("video/mp4", output.contentType());
    assertTrue(AttachmentProcessor.signature(java.util.Arrays.copyOf(output.data(), 12), true));
    assertThrows(IllegalArgumentException.class, () -> processor.read(file, 5, 25, 1));
  }

  @Test void decodesAndReencodesWebp() throws Exception {
    assumeTrue(processor.enabled(), "FFmpeg and ffprobe required");
    Path input = tmp.resolve("fixture.webp");
    generate("color=size=32x32:rate=1", "1", input);
    MockMultipartFile file = new MockMultipartFile("file", "fixture.webp", "image/webp", Files.readAllBytes(input));
    var output = processor.read(file, 5, 25, 30);
    assertEquals("image/webp", output.contentType());
    assertTrue(AttachmentProcessor.signature(java.util.Arrays.copyOf(output.data(), 12), false));
  }


  @Test void preservesSmallVideoResolutionAndFrameRate() throws Exception {
    assumeTrue(processor.enabled(), "FFmpeg and ffprobe required");

    Path input = tmp.resolve("small.mp4");
    generate("testsrc2=size=320x180:rate=25", "2", input);

    var file = new MockMultipartFile(
        "file", "small.mp4", "video/mp4", Files.readAllBytes(input));

    var output = processor.read(file, 5, 25, 30);

    Path processed = tmp.resolve("processed-small.mp4");
    Files.write(processed, output.data());

    Path metadata = tmp.resolve("processed-probe.json");

    Process probe = new ProcessBuilder(
        System.getenv().getOrDefault("FFPROBE_PATH", "/usr/bin/ffprobe"),
        "-v", "error",
        "-select_streams", "v:0",
        "-show_entries", "stream=width,height,r_frame_rate",
        "-of", "json", processed.toString())
        .redirectOutput(metadata.toFile())
        .redirectError(ProcessBuilder.Redirect.INHERIT)
        .start();

    try {
      assertTrue(probe.waitFor(30, TimeUnit.SECONDS), "FFprobe fixture inspection timed out after 30 seconds");
      assertEquals(0, probe.exitValue());
    } finally {
      if (probe.isAlive()) probe.destroyForcibly();
    }

    var stream = new ObjectMapper()
        .readTree(metadata.toFile()).path("streams").path(0);

    assertEquals(320, stream.path("width").asInt());
    assertEquals(180, stream.path("height").asInt());
    assertEquals("25/1", stream.path("r_frame_rate").asText());
  }

  private static void generate(String source, String seconds, Path output) throws Exception {
    Process process = new ProcessBuilder(System.getenv().getOrDefault("FFMPEG_PATH", "/usr/bin/ffmpeg"), "-v", "error", "-f", "lavfi",
        "-i", source, "-t", seconds, "-threads", "1", output.toString())
        .redirectOutput(ProcessBuilder.Redirect.DISCARD).redirectError(ProcessBuilder.Redirect.INHERIT).start();
    try {
      assertTrue(process.waitFor(60, TimeUnit.SECONDS), "FFmpeg fixture generation timed out after 60 seconds");
      assertEquals(0, process.exitValue());
    } finally {
      if (process.isAlive()) process.destroyForcibly();
    }
  }
}
