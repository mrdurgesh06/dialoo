package com.narayanix.dialoo.media;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.net.URI;

public record BannerPresentation(
    @Size(max = 120) String titleHi,
    @Size(max = 200) String subtitleHi,
    @Size(max = 40) String ctaHi,
    @NotBlank @Pattern(regexp = "APP|WEB|BOTH") String platform,
    @NotBlank @Pattern(regexp = "OVERLAY|IMAGE_ONLY") String mode,
    @Pattern(regexp = "#[0-9a-fA-F]{6}") String background,
    @Pattern(regexp = "#[0-9a-fA-F]{6}") String textColor,
    @Pattern(regexp = "#[0-9a-fA-F]{6}") String buttonColor,
    @NotBlank @Pattern(regexp = "LEGACY|NONE|SERVICE|CATEGORY|OFFER|COUPON|EXTERNAL") String action,
    @Size(max = 500) String target, Boolean publicArtwork) {
  public BannerPresentation(String titleHi,String subtitleHi,String ctaHi,String platform,String mode,
      String background,String textColor,String buttonColor,String action,String target) {
    this(titleHi,subtitleHi,ctaHi,platform,mode,background,textColor,buttonColor,action,target,false);
  }


  @com.fasterxml.jackson.annotation.JsonIgnore
  @AssertTrue(message = "Enter a valid target for the selected banner action")
  public boolean isTargetValid() {
    if (action == null) return false;
    return switch (action) {
      case "LEGACY", "NONE", "OFFER" -> target == null || target.isBlank();
      case "CATEGORY" -> target != null && target.matches("[a-z0-9][a-z0-9-]{0,119}");
      case "COUPON" -> target != null && target.matches("[A-Z0-9]{3,30}");
      case "SERVICE" -> target != null && !target.isBlank() && target.length() <= 120;
      case "EXTERNAL" -> validExternalUrl(target);
      default -> false;
    };
  }

  static boolean validExternalUrl(String value) {
    if (value == null || value.chars().anyMatch(Character::isISOControl)) return false;
    try {
      URI uri = URI.create(value);
      String host = uri.getHost();
      return "https".equalsIgnoreCase(uri.getScheme()) && uri.getUserInfo() == null
          && host != null && host.matches("(?i)[a-z0-9-]+(?:\\.[a-z0-9-]+)*\\.[a-z]{2,63}")
          && (uri.getPort() == -1 || uri.getPort() == 443)
          && !host.toLowerCase(java.util.Locale.ROOT).matches(".*\\.(localhost|local|internal|test|invalid)");
    } catch (IllegalArgumentException badUrl) {
      return false;
    }
  }
}
