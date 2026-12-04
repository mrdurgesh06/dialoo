package com.narayanix.dialoo.media;

import com.narayanix.dialoo.service.TooManyRequestsException;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
class MediaScanner {
  private final String executable;
  private final Semaphore slots=new Semaphore(2);

  MediaScanner(@Value("${MEDIA_CLAMSCAN_PATH:}") String executable) {
    this.executable=executable;
  }

  void scan(byte[] bytes) {
    if (executable.isBlank()) return;
    if (!slots.tryAcquire()) throw new TooManyRequestsException("Media screening is busy.",10);
    Path file=null;
    Process process=null;
    try {
      file=Files.createTempFile("dialoo-scan-",".bin");
      Files.write(file,bytes);
      process=new ProcessBuilder(executable,"--no-summary",file.toString())
          .redirectOutput(ProcessBuilder.Redirect.DISCARD).redirectError(ProcessBuilder.Redirect.DISCARD).start();
      if (!process.waitFor(20,TimeUnit.SECONDS)) throw unavailable();
      if (process.exitValue()==1) throw new IllegalArgumentException("The file did not pass media screening.");
      if (process.exitValue()!=0) throw unavailable();
    } catch (IOException error) {
      throw unavailable();
    } catch (InterruptedException error) {
      Thread.currentThread().interrupt();
      throw unavailable();
    } finally {
      if (process!=null && process.isAlive()) process.destroyForcibly();
      if (file!=null) {
        try { Files.deleteIfExists(file); } catch (IOException ignored) {}
      }
      slots.release();
    }
  }

  private static IllegalStateException unavailable() {
    return new IllegalStateException("Media screening is temporarily unavailable.");
  }
}
