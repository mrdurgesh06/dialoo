package com.narayanix.dialoo.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class LocalizedErrorAdviceTest {
  private static final String START_CODE = "Wrong start code. Ask the customer for the 4-digit code shown in their app.";
  private final LocalizedErrorAdvice advice = new LocalizedErrorAdvice(new ObjectMapper());

  @RestController
  static class Probe {
    @GetMapping("/known") Object known() { throw new IllegalArgumentException(START_CODE); }
    @GetMapping("/unknown") Object unknown() { throw new IllegalArgumentException("A message nobody translated"); }
    @GetMapping("/ok") Object ok() { return java.util.Map.of("error", START_CODE); }
  }

  private final MockMvc mvc = MockMvcBuilders.standaloneSetup(new Probe())
      .setControllerAdvice(new ApiExceptionHandler(), advice).build();

  @Test
  void hindiRequestsGetALocalizedMessageWhileTheEnglishErrorStaysStable() throws Exception {
    mvc.perform(get("/known").header("Accept-Language", "hi-IN,hi;q=0.9,en;q=0.8"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error").value(START_CODE))
        .andExpect(jsonPath("$.localizedError").value(advice.catalogue().get(START_CODE)));
  }

  @Test
  void englishUnknownMalformedAndSuccessfulResponsesAreUnchanged() throws Exception {
    mvc.perform(get("/known").header("Accept-Language", "en-IN,hi;q=0.5"))
        .andExpect(jsonPath("$.localizedError").doesNotExist());
    mvc.perform(get("/known")).andExpect(jsonPath("$.localizedError").doesNotExist());
    mvc.perform(get("/known").header("Accept-Language", "hi;q=0"))
        .andExpect(jsonPath("$.localizedError").doesNotExist());
    mvc.perform(get("/known").header("Accept-Language", ";;;=bad"))
        .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error").value(START_CODE));
    mvc.perform(get("/unknown").header("Accept-Language", "hi"))
        .andExpect(jsonPath("$.error").value("A message nobody translated"))
        .andExpect(jsonPath("$.localizedError").doesNotExist());
    mvc.perform(get("/ok").header("Accept-Language", "hi"))
        .andExpect(status().isOk()).andExpect(jsonPath("$.localizedError").doesNotExist());
  }

  @Test
  void everyCatalogueEntryIsARealServerMessageWithDevanagariText() throws IOException {
    String source;
    try (var files = Files.walk(Path.of("src/main/java"))) {
      source = files.filter(p -> p.toString().endsWith(".java")).map(p -> {
        try { return Files.readString(p, StandardCharsets.UTF_8); } catch (IOException e) { throw new RuntimeException(e); }
      }).collect(Collectors.joining("\n"));
    }
    assertTrue(advice.catalogue().size() > 150);
    advice.catalogue().forEach((english, hindi) -> {
      assertTrue(source.contains("\"" + english + "\""), "stale catalogue key: " + english);
      assertTrue(hindi.codePoints().anyMatch(c -> c >= 0x0900 && c <= 0x097F), "not Hindi: " + english);
    });
  }
}
