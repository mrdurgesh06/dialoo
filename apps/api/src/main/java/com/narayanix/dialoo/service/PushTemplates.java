package com.narayanix.dialoo.service;

import java.util.Map;

/**
 * Localised push text (en / hi) for the booking lifecycle. Keys are notification types already used by BookingService and
 * TrackingSessionService. Unknown types fall back to the stored (English) title/body. Texts never contain start codes, OTPs or addresses.
 */
final class PushTemplates {
  private PushTemplates() {}

  record Text(String title, String body) {}

  private static final Map<String, Map<String, Text>> CUSTOMER = Map.ofEntries(
    Map.entry("BOOKING_ACCEPTED", both("Booking accepted", "Your booking has been accepted.", "बुकिंग स्वीकार", "आपकी बुकिंग स्वीकार कर ली गई है।")),
    Map.entry("BOOKING_ON_THE_WAY", both("Partner on the way", "Your Dialoo partner is on the way.", "पार्टनर रास्ते में है", "आपका Dialoo पार्टनर रास्ते में है।")),
    Map.entry("PROVIDER_APPROACHING", both("Partner nearby", "Your partner is near your location.", "पार्टनर पास में है", "आपका पार्टनर आपके स्थान के पास है।")),
    Map.entry("PROVIDER_ARRIVED", both("Partner arrived", "Your partner has arrived.", "पार्टनर पहुँच गया है", "आपका पार्टनर पहुँच गया है।")),
    Map.entry("BOOKING_IN_PROGRESS", both("Service started", "Your service has started.", "सेवा शुरू हुई", "आपकी सेवा शुरू हो गई है।")),
    Map.entry("BOOKING_COMPLETED", both("Service completed", "Your service has been completed.", "सेवा पूरी हुई", "आपकी सेवा पूरी हो गई है।")),
    Map.entry("BOOKING_CANCELLED", both("Booking cancelled", "Your booking has been cancelled.", "बुकिंग रद्द", "आपकी बुकिंग रद्द कर दी गई है।")),
    Map.entry("BOOKING_REJECTED", both("Booking declined", "Your booking request was declined.", "बुकिंग अस्वीकृत", "आपका बुकिंग अनुरोध अस्वीकार कर दिया गया है।")),
    Map.entry("CHAT_MESSAGE", both("New message", "You have a new message.", "नया संदेश", "आपको एक नया संदेश मिला है।")));

  private static final Map<String, Map<String, Text>> PARTNER = Map.ofEntries(
    Map.entry("BOOKING_REQUESTED", both("New booking request", "You have a new booking request.", "नया बुकिंग अनुरोध", "आपके पास एक नया बुकिंग अनुरोध है।")),
    Map.entry("BOOKING_CANCELLED", both("Booking cancelled", "A booking has been cancelled.", "बुकिंग रद्द", "एक बुकिंग रद्द कर दी गई है।")),
    Map.entry("BOOKING_EXPIRED", both("Request expired", "A booking request has expired.", "अनुरोध समाप्त", "एक बुकिंग अनुरोध की समय-सीमा समाप्त हो गई है।")),
    Map.entry("CHAT_MESSAGE", both("New message", "You have a new message from the customer.", "नया संदेश", "ग्राहक की ओर से आपको एक नया संदेश मिला है।")));

  private static Map<String, Text> both(String enTitle, String enBody, String hiTitle, String hiBody) {
    return Map.of("en", new Text(enTitle, enBody), "hi", new Text(hiTitle, hiBody));
  }

  /** @return localised text, or null when this type has no template (caller then uses the stored English text). */
  static Text find(String type, String audience, String lang) {
    Map<String, Text> m = ("PROVIDER".equals(audience) ? PARTNER : CUSTOMER).get(type);
    if (m == null) return null;
    return m.getOrDefault("hi".equals(lang) ? "hi" : "en", m.get("en"));
  }

  /** Where the app should open when the notification is tapped. The client resolves it to a route for its own role. */
  static String targetScreen(String type, String audience) {
    return switch (type) {
      case "BOOKING_ON_THE_WAY", "PROVIDER_APPROACHING" -> "LIVE_TRACKING";
      case "PROVIDER_ARRIVED", "PROVIDER_REACHED" -> "BOOKING_START_CODE";
      case "BOOKING_REQUESTED" -> "PARTNER_REQUEST";
      case "CHAT_MESSAGE" -> "CHAT";
      case "BOOKING_COMPLETED" -> "BOOKING_SUMMARY";
      default -> "BOOKING_DETAILS";
    };
  }
}
