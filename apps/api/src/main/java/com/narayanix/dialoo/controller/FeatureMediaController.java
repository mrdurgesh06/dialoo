package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.FeatureMedia.Purpose;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.ForbiddenException;
import com.narayanix.dialoo.service.RequestThrottle;
import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/media-drafts/{purpose}")
public class FeatureMediaController {
  private final FeatureMedia media;
  private final CurrentUser me;
  private final RequestThrottle uploads = new RequestThrottle(24, 3_600_000);

  public FeatureMediaController(FeatureMedia media, CurrentUser me) {
    this.media = media;
    this.me = me;
  }

  @GetMapping
  public FeatureMedia.Config config(@PathVariable Purpose purpose, Authentication auth) {
    checkRole(purpose, auth);
    return media.config(purpose);
  }

  @PostMapping(consumes = "multipart/form-data")
  public FeatureMedia.Draft upload(@PathVariable Purpose purpose, @RequestParam("file") MultipartFile file, @RequestParam(required=false) Long bookingId, Authentication auth) {
    checkRole(purpose, auth);
    long user = me.id(auth);
    uploads.check(Long.toString(user), "Media upload limit reached.");
    return media.upload(user, purpose, file, bookingId);
  }

  @DeleteMapping("/{id}")
  public Map<String, Boolean> discard(@PathVariable Purpose purpose, @PathVariable String id, Authentication auth) {
    checkRole(purpose, auth);
    media.discard(me.id(auth), purpose, id);
    return Map.of("removed", true);
  }

  private void checkRole(Purpose purpose, Authentication auth) {
    String actor = me.actor(auth);
    if (((purpose == Purpose.PORTFOLIO || purpose == Purpose.QUOTATION || purpose == Purpose.ADDITIONAL_WORK) && !"PROVIDER".equals(actor))
        || (purpose == Purpose.REVIEW && !"CUSTOMER".equals(actor))) {
      throw new ForbiddenException("Media type is unavailable for this account role.");
    }
  }
}
