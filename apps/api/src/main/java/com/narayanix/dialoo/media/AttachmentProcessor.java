package com.narayanix.dialoo.media;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.narayanix.dialoo.service.TooManyRequestsException;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

@Component
class AttachmentProcessor {
  record Attachment(byte[] data, String contentType, String extension) {}
  private final ObjectMapper json;
  private final String ffmpeg;
  private final String ffprobe;
  private final Semaphore slot = new Semaphore(1);

  AttachmentProcessor(ObjectMapper json,
      @Value("${BOOKING_FFMPEG:/usr/bin/ffmpeg}") String ffmpeg,
      @Value("${BOOKING_FFPROBE:/usr/bin/ffprobe}") String ffprobe) {
    this.json = json;
    this.ffmpeg = ffmpeg;
    this.ffprobe = ffprobe;
  }

  boolean enabled() {
    return Files.isExecutable(Path.of(ffmpeg)) && Files.isExecutable(Path.of(ffprobe));
  }

  Attachment read(MultipartFile file, int photoMb, int videoMb, int videoSeconds) {
    String type = file.getContentType();
    boolean video = "video/mp4".equalsIgnoreCase(type);
    boolean webp = "image/webp".equalsIgnoreCase(type);
    int max = (video ? videoMb : photoMb) * 1024 * 1024;
    if (file.isEmpty() || file.getSize() > max) {
      throw new IllegalArgumentException("Choose an attachment within the configured size limit.");
    }
    if (!video && !webp) {
      BookingPhoto photo = BookingPhoto.read(file);
      if (photo.data().length > max) throw new IllegalArgumentException("Choose a smaller photo.");
      return new Attachment(photo.data(), photo.contentType(), photo.extension());
    }
    if (!enabled()) throw new IllegalStateException("Booking video and WebP processing is unavailable.");
    String extension = video ? "mp4" : "webp";
    String name = file.getOriginalFilename();
    if (name == null || !name.toLowerCase(Locale.ROOT).endsWith("." + extension)) throw invalid();
    if (!slot.tryAcquire()) throw new TooManyRequestsException("Media processing is busy. Try again shortly.", 10);
    Path folder = null;
    try {
      folder = Files.createTempDirectory("dialoo-attachment-");
      Path source = folder.resolve("source." + extension);
      Path output = folder.resolve("processed." + extension);
      Path metadata = folder.resolve("probe.json");
      try (InputStream input = file.getInputStream()) {
        byte[] header = input.readNBytes(12);
        if (!signature(header, video)) throw invalid();
      }
      file.transferTo(source);
      String demuxer = video ? "mov" : "webp_pipe";
      run(metadata, List.of(ffprobe, "-v", "error", "-protocol_whitelist", "file",
          "-f", demuxer, "-select_streams", "v:0", "-show_entries",
          "stream=width,height,duration:format=duration", "-of", "json", source.toString()));
      if (Files.size(metadata) > 8192) throw invalid();
      JsonNode probe = json.readTree(metadata.toFile());
      JsonNode stream = probe.path("streams").path(0);
      int width = stream.path("width").asInt(), height = stream.path("height").asInt();
      if (width < 1 || height < 1 || width > 4096 || height > 4096 || (long) width * height > 12_000_000) {
        throw new IllegalArgumentException("Choose media up to 4096 pixels per side and 12 megapixels.");
      }
      if (video) {
        double duration = Math.max(stream.path("duration").asDouble(0), probe.path("format").path("duration").asDouble(0));
        if (!Double.isFinite(duration) || duration <= 0 || duration > videoSeconds) {
          throw new IllegalArgumentException("Choose a video up to " + videoSeconds + " seconds.");
        }
      }
      List<String> command = new ArrayList<>(List.of(ffmpeg, "-nostdin", "-v", "error", "-xerror",
          "-protocol_whitelist", "file", "-f", demuxer, "-threads", "1", "-i", source.toString(),
          "-map", "0:v:0", "-map_metadata", "-1", "-map_chapters", "-1", "-filter_threads", "1", "-threads", "1"));
      if (video) command.addAll(List.of("-map", "0:a:0?", "-vf",
          "scale=w='min(1280,iw)':h='min(720,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2", "-fpsmax", "30",
          "-c:v", "libx264", "-preset", "fast", "-crf", "28", "-pix_fmt", "yuv420p",
          "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", "-t", Integer.toString(videoSeconds)));
      else command.addAll(List.of("-frames:v", "1", "-c:v", "libwebp", "-quality", "82"));
      command.addAll(List.of("-fs", Integer.toString(max + 1), output.toString()));
      run(null, command);
      if (!Files.isRegularFile(output) || Files.size(output) == 0 || Files.size(output) > max) {
        throw new IllegalArgumentException("Choose a smaller attachment.");
      }
      return new Attachment(Files.readAllBytes(output), video ? "video/mp4" : "image/webp", extension);
    } catch (IOException error) {
      throw invalid();
    } finally {
      if (folder != null) {
        try (var children = Files.list(folder)) {
          for (Path filePath : children.toList()) Files.deleteIfExists(filePath);
          Files.deleteIfExists(folder);
        } catch (IOException ignored) {
          // Temporary directories are local to the API instance.
        }
      }
      slot.release();
    }
  }

  byte[] thumbnail(Attachment attachment) {
    if (!enabled() || !slot.tryAcquire()) return null;
    Path folder = null;
    try {
      folder = Files.createTempDirectory("dialoo-thumb-");
      Path source = folder.resolve("source." + attachment.extension());
      Path output = folder.resolve("thumb.jpg");
      Files.write(source, attachment.data());
      run(null,List.of(ffmpeg,"-nostdin","-v","error","-protocol_whitelist","file",
          "-threads","1","-i",source.toString(),"-an","-map_metadata","-1","-frames:v","1",
          "-filter_threads","1","-vf","scale=320:320:force_original_aspect_ratio=decrease",
          "-threads","1","-q:v","6",output.toString()));
      return Files.isRegularFile(output) && Files.size(output)<=256*1024 ? Files.readAllBytes(output) : null;
    } catch (IOException | IllegalArgumentException failure) {
      return null;
    } finally {
      if (folder!=null) {
        try (var children=Files.list(folder)) {
          for (Path path : children.toList()) Files.deleteIfExists(path);
          Files.deleteIfExists(folder);
        } catch (IOException ignored) {}
      }
      slot.release();
    }
  }

  static boolean signature(byte[] header, boolean video) {
    if (header.length != 12) return false;
    String first = new String(header, 0, 4, StandardCharsets.US_ASCII);
    String second = new String(header, 4, 4, StandardCharsets.US_ASCII);
    String third = new String(header, 8, 4, StandardCharsets.US_ASCII);
    return video ? "ftyp".equals(second) : "RIFF".equals(first) && "WEBP".equals(third);
  }

  private static void run(Path stdout, List<String> args) throws IOException {
    Process process = new ProcessBuilder(args).redirectError(ProcessBuilder.Redirect.DISCARD)
        .redirectOutput(stdout == null ? ProcessBuilder.Redirect.DISCARD : ProcessBuilder.Redirect.to(stdout.toFile()))
        .start();
    try {
      if (!process.waitFor(25, TimeUnit.SECONDS) || process.exitValue() != 0) throw invalid();
    } catch (InterruptedException interrupted) {
      Thread.currentThread().interrupt();
      throw invalid();
    } finally {
      if (process.isAlive()) process.destroyForcibly();
    }
  }

  private static IllegalArgumentException invalid() {
    return new IllegalArgumentException("Choose a valid JPG, PNG, WebP, or MP4 attachment.");
  }
}
