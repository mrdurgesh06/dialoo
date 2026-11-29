package com.narayanix.dialoo.service;

import java.util.Set;
import java.util.regex.Pattern;

/** Pure validation / normalisation rules for customer addresses (no Spring, no database - unit tested in AddressRulesTest). */
public final class AddressRules {
  private AddressRules() {}

  public static final Set<String> LABELS = Set.of("HOME", "OFFICE", "FARM", "SHOP", "OTHER");
  private static final Pattern PIN = Pattern.compile("^[1-9][0-9]{5}$");
  private static final Pattern MOBILE10 = Pattern.compile("^[6-9][0-9]{9}$");

  /** Indian mobile number -> 10 digits. Accepts "+91 98765-43210", "91 9876543210", "09876543210". Returns null when it is not a valid mobile. */
  public static String normalizeMobile(String raw) {
    if (raw == null) return null;
    String d = raw.replaceAll("[^0-9]", "");
    if (d.length() == 12 && d.startsWith("91")) d = d.substring(2);
    else if (d.length() == 11 && d.startsWith("0")) d = d.substring(1);
    return MOBILE10.matcher(d).matches() ? d : null;
  }

  public static boolean validPincode(String pin) { return pin != null && PIN.matcher(pin.trim()).matches(); }

  /** Both null (no pin) or both finite and inside the valid WGS84 range. A single coordinate is never valid. */
  public static boolean validCoordinates(Double lat, Double lng) {
    if (lat == null && lng == null) return true;
    if (lat == null || lng == null) return false;
    return Double.isFinite(lat) && Double.isFinite(lng) && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  /** Trimmed text, or null when blank. Longer input is rejected by bean validation before it gets here; this only guards the DB column. */
  public static String clean(String v, int max) {
    if (v == null) return null;
    String t = v.trim().replaceAll("\\s+", " ");
    if (t.isEmpty()) return null;
    return t.length() > max ? t.substring(0, max) : t;
  }

  /** Instructions keep their line breaks (the partner may need them) but lose control characters. */
  public static String cleanInstructions(String v, int max) {
    if (v == null) return null;
    String t = v.replaceAll("[\\p{Cntrl}&&[^\\n]]", "").trim();
    if (t.isEmpty()) return null;
    return t.length() > max ? t.substring(0, max) : t;
  }

  /** Label shown to people: the custom label for OTHER when given, otherwise a readable name. */
  public static String displayLabel(String label, String customLabel) {
    String l = label == null ? "HOME" : label.toUpperCase();
    if ("OTHER".equals(l) && customLabel != null && !customLabel.isBlank()) return customLabel.trim();
    return switch (l) { case "HOME" -> "Home"; case "OFFICE" -> "Office"; case "FARM" -> "Farm"; case "SHOP" -> "Shop"; default -> "Other"; };
  }

  /** Same-place test used to ignore an accidental double submit (about 1 m). */
  public static boolean samePlace(Double lat1, Double lng1, Double lat2, Double lng2) {
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) return lat1 == null && lng1 == null && lat2 == null && lng2 == null;
    return Math.abs(lat1 - lat2) < 0.00001 && Math.abs(lng1 - lng2) < 0.00001;
  }
}
