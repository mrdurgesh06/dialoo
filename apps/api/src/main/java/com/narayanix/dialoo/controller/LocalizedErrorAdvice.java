package com.narayanix.dialoo.controller;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.core.MethodParameter;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.MediaType;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.http.server.ServletServerHttpResponse;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.servlet.mvc.method.annotation.ResponseBodyAdvice;

/**
 * Adds a Hindi {@code localizedError} to error bodies when the client asks for Hindi ({@code Accept-Language: hi}).
 * The English {@code error} is never changed: clients and older app versions match on it, and only reviewed
 * catalogue entries are translated. Unknown messages simply get no localized field.
 */
@RestControllerAdvice
public class LocalizedErrorAdvice implements ResponseBodyAdvice<Object> {
  private final Map<String, String> hindi;

  public LocalizedErrorAdvice(ObjectMapper json) {
    this.hindi = load(json);
  }

  static Map<String, String> load(ObjectMapper json) {
    try (var in = new ClassPathResource("i18n/errors-hi.json").getInputStream()) {
      return Map.copyOf(json.readValue(in, new TypeReference<Map<String, String>>() {}));
    } catch (IOException e) {
      throw new UncheckedIOException("Hindi error catalogue is missing or invalid", e);
    }
  }

  Map<String, String> catalogue() { return hindi; }

  static boolean wantsHindi(List<Locale.LanguageRange> ranges) {
    for (var range : ranges) {
      String tag = range.getRange().toLowerCase(Locale.ROOT);
      if (tag.equals("hi") || tag.startsWith("hi-")) return range.getWeight() > 0;
      if (tag.equals("en") || tag.startsWith("en-") || tag.equals("*")) return false;
    }
    return false;
  }

  @Override
  public boolean supports(MethodParameter returnType, Class converterType) { return true; }

  @Override
  public Object beforeBodyWrite(Object body, MethodParameter returnType, MediaType contentType, Class converterType,
      ServerHttpRequest request, ServerHttpResponse response) {
    if (!(body instanceof Map<?, ?> map) || !(map.get("error") instanceof String english)) return body;
    if (response instanceof ServletServerHttpResponse servlet && servlet.getServletResponse().getStatus() < 400) return body;
    List<Locale.LanguageRange> ranges;
    try {
      ranges = request.getHeaders().getAcceptLanguage();
    } catch (IllegalArgumentException malformed) {
      return body;
    }
    if (!wantsHindi(ranges)) return body;
    String translated = hindi.get(english);
    if (translated == null) return body;
    var localized = new LinkedHashMap<Object, Object>(map);
    localized.put("localizedError", translated);
    return localized;
  }
}
