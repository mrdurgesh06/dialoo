package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.BookingPhotoService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1")
public class BookingPhotoController {
  private final BookingPhotoService photos;
  private final CurrentUser me;
  private final PermissionService permissions;

  public BookingPhotoController(BookingPhotoService photos, CurrentUser me, PermissionService permissions) {
    this.photos = photos;
    this.me = me;
    this.permissions = permissions;
  }

  @GetMapping("/me/booking-photo-drafts/config")
  public BookingPhotoService.UploadConfig config() {
    return photos.uploadConfig();
  }

  @PostMapping(value = "/me/booking-photo-drafts", consumes = "multipart/form-data")
  public BookingPhotoService.PhotoDraft upload(@RequestParam("file") MultipartFile file, Authentication auth) {
    return photos.upload(me.id(auth), file);
  }

  @DeleteMapping("/me/booking-photo-drafts/{id}")
  public Map<String, Boolean> discard(@PathVariable String id, Authentication auth) {
    photos.discard(me.id(auth), id);
    return Map.of("removed", true);
  }

  @GetMapping("/provider/work-photos/config")
  public Map<String, Boolean> workPhotoConfig() {
    return Map.of("enabled", photos.configured());
  }

  @PostMapping(value = "/provider/bookings/{id}/work-photos/{purpose}", consumes = "multipart/form-data")
  public BookingPhotoService.PhotoDraft uploadEvidence(@PathVariable long id, @PathVariable String purpose,
      @RequestParam("file") MultipartFile file, Authentication auth) {
    return photos.uploadEvidence(me.id(auth), id, purpose, file);
  }

  @GetMapping("/bookings/{id}/photos")
  public ResponseEntity<List<BookingPhotoService.PhotoView>> list(@PathVariable long id, Authentication auth) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(photos.list(id, me.id(auth)));
  }

  @GetMapping("/admin/bookings/{id}/photos")
  public ResponseEntity<List<BookingPhotoService.PhotoView>> admin(@PathVariable long id, Authentication auth) {
    permissions.require(auth, "BOOKING_VIEW");
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(photos.views(id));
  }
}
