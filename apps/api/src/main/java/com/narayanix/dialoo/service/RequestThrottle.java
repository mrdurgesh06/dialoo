package com.narayanix.dialoo.service;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** Small in-memory sliding-window limiter (per user or per IP). Same approach GeoController already uses; one instance per use case. */
public final class RequestThrottle {
  private final int max; private final long windowMs; private final Map<String, Deque<Long>> hits = new ConcurrentHashMap<>();
  public RequestThrottle(int maxPerWindow, long windowMillis) { this.max = maxPerWindow; this.windowMs = windowMillis; }

  /** @throws TooManyRequestsException when {@code key} has used up its allowance in the current window. */
  public void check(String key, String message) { check(key, message, System.currentTimeMillis()); }

  void check(String key, String message, long now) {
    Deque<Long> q = hits.computeIfAbsent(key == null ? "?" : key, k -> new ArrayDeque<>());
    synchronized (q) {
      while (!q.isEmpty() && now - q.peekFirst() > windowMs) q.pollFirst();
      if (q.size() >= max) throw new TooManyRequestsException(message, (int) Math.max(1, windowMs / 1000));
      q.addLast(now);
    }
    if (hits.size() > 5000) hits.entrySet().removeIf(e -> e.getValue().isEmpty());
  }
}
