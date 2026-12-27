package com.narayanix.dialoo.controller;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.*;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Client mistakes must be 4xx, not 500 "Internal server error" with an ERROR log. */
class ClientErrorStatusTest {
  record Body(String name) {}
  @RestController
  static class Probe {
    @GetMapping("/items/{id}") Object item(@PathVariable long id) { return java.util.Map.of("id", id); }
    @GetMapping("/near") Object near(@RequestParam double lat) { return java.util.Map.of("lat", lat); }
    @PostMapping("/body") Object body(@RequestBody Body b) { return b; }
  }
  private final MockMvc mvc = MockMvcBuilders.standaloneSetup(new Probe())
      .setControllerAdvice(new ApiExceptionHandler()).build();

  @Test void typeMismatchIs400AndDoesNotEchoTheValue() throws Exception {
    mvc.perform(get("/items/abc<script>")).andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error").value("Invalid or missing value: id"));
  }
  @Test void missingParameterIs400() throws Exception {
    mvc.perform(get("/near")).andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error").value("Invalid or missing value: lat"));
  }
  @Test void malformedJsonIs400() throws Exception {
    mvc.perform(post("/body").contentType("application/json").content("{not json")).andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error").value("Malformed request"));
  }
  @Test void wrongContentTypeIs415() throws Exception {
    mvc.perform(post("/body").contentType("text/plain").content("x")).andExpect(status().isUnsupportedMediaType());
  }
  @Test void unknownRouteIs404() throws Exception {
    mvc.perform(get("/no-such-route")).andExpect(status().isNotFound()).andExpect(jsonPath("$.error").value("Not found"));
  }
}
