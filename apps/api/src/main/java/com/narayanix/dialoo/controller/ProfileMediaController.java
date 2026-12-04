package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.ProfileMediaService;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.RequestThrottle;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Positive;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1")
public class ProfileMediaController {
  public record Visibility(boolean published) {}
  public record AvatarSelection(@Positive Long avatarId) {}
  private final ProfileMediaService media;
  private final CurrentUser me;
  private final PermissionService permissions;
  private final AuditService audit;
  private final RequestThrottle uploads = new RequestThrottle(12, 60 * 60 * 1000L);

  public ProfileMediaController(ProfileMediaService media, CurrentUser me, PermissionService permissions, AuditService audit) {
    this.media = media;
    this.me = me;
    this.permissions = permissions;
    this.audit = audit;
  }

  @GetMapping("/profile/appearance")
  public ResponseEntity<ProfileMediaService.Appearance> appearance(Authentication a) {
    return noStore(media.appearance(me.id(a), me.actor(a)));
  }

  @GetMapping("/profile/avatars")
  public ResponseEntity<List<ProfileMediaService.Avatar>> avatars(Authentication a) {
    return noStore(media.avatars(me.actor(a)));
  }

  @PutMapping("/profile/appearance/avatar")
  public ResponseEntity<ProfileMediaService.Appearance> select(@Valid @RequestBody AvatarSelection request, Authentication a) {
    media.choose(me.id(a), me.actor(a), request.avatarId());
    return appearance(a);
  }

  @PutMapping(value = "/profile/appearance/photo", consumes = "multipart/form-data")
  public ResponseEntity<ProfileMediaService.Appearance> upload(@RequestParam("file") MultipartFile file, Authentication a) {
    long id = me.id(a);
    uploads.check(Long.toString(id), "Profile image upload limit reached.");
    media.replacePhoto(id, me.actor(a), file);
    return appearance(a);
  }

  @DeleteMapping("/profile/appearance/photo")
  public ResponseEntity<ProfileMediaService.Appearance> removePhoto(Authentication a) {
    media.clearPhoto(me.id(a), me.actor(a));
    return appearance(a);
  }

  @PutMapping("/profile/appearance/visibility")
  public ResponseEntity<ProfileMediaService.Appearance> visibility(@RequestBody Visibility input,Authentication auth) {
    media.setVisibility(me.id(auth),me.actor(auth),input.published());
    return appearance(auth);
  }

  @GetMapping("/admin/avatars")
  public ResponseEntity<List<ProfileMediaService.Avatar>> adminList(Authentication a) {
    permissions.require(a, "CATALOG_MANAGE");
    return noStore(media.avatars(null));
  }

  @PostMapping(value = "/admin/avatars", consumes = "multipart/form-data")
  public Map<String, Long> create(@Valid @RequestPart("avatar") ProfileMediaService.AvatarInput input,
      @RequestPart("file") MultipartFile file, Authentication a, HttpServletRequest request) {
    permissions.require(a, "CATALOG_MANAGE");
    uploads.check(Long.toString(me.id(a)), "Profile image upload limit reached.");
    long id = media.addAvatar(input, file);
    audit.log(me.id(a), "AVATAR_CREATED", "AVATAR", String.valueOf(id), input.name(), request.getRemoteAddr());
    return Map.of("id", id);
  }

  @PutMapping("/admin/avatars/{id}")
  public Map<String, Long> edit(@PathVariable long id, @Valid @RequestBody ProfileMediaService.AvatarInput input,
      Authentication a, HttpServletRequest request) {
    permissions.require(a, "CATALOG_MANAGE");
    media.editAvatar(id, input);
    audit.log(me.id(a), "AVATAR_UPDATED", "AVATAR", String.valueOf(id), input.name(), request.getRemoteAddr());
    return Map.of("id", id);
  }

  @PutMapping(value = "/admin/avatars/{id}/image", consumes = "multipart/form-data")
  public Map<String, Long> replace(@PathVariable long id, @RequestPart("file") MultipartFile file,
      Authentication a, HttpServletRequest request) {
    permissions.require(a, "CATALOG_MANAGE");
    uploads.check(Long.toString(me.id(a)), "Profile image upload limit reached.");
    media.replaceAvatar(id, file);
    audit.log(me.id(a), "AVATAR_IMAGE_UPDATED", "AVATAR", String.valueOf(id), null, request.getRemoteAddr());
    return Map.of("id", id);
  }

  private static <T> ResponseEntity<T> noStore(T data) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(data);
  }
}
