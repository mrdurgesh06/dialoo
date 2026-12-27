package com.narayanix.dialoo.service;

import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Self-service account deletion (Google Play's account deletion requirement).
 *
 * <p>Removes the person's personal details and everything that only serves their account
 * (addresses, favourites, devices, notifications, sessions, profile photo), and closes their
 * partner listing. Bookings, payments, reviews, chats and complaints stay for legal, tax and
 * dispute records (Privacy Policy V6), but now point at an anonymous "Deleted user" account.
 * The mobile number is released, so it can sign up again as a new, empty account.
 */
@Service
public class AccountDeletionService {
  private static final Set<String> STAFF = Set.of("ADMIN", "SUPER_ADMIN", "SUPPORT");
  /** Bookings that still need both sides; the account cannot be deleted while one is open. */
  static final String OPEN_BOOKING = "('REQUESTED','ACCEPTED','ON_THE_WAY','IN_PROGRESS')";
  public static final String DELETED_NAME = "Deleted user";

  private final JdbcTemplate db;
  private final RequestThrottle attempts = new RequestThrottle(5, 600_000);

  public AccountDeletionService(JdbcTemplate db) { this.db = db; }

  @Transactional
  public void delete(long user) {
    attempts.check(Long.toString(user), "Too many account deletion attempts. Please try again later.");
    Map<String, Object> account = db.queryForMap("SELECT phone,role,enabled FROM users WHERE id=? FOR UPDATE", user);
    if (!Boolean.TRUE.equals(account.get("enabled")) || STAFF.contains(account.get("role"))) {
      throw new ForbiddenException("This account cannot be deleted from the app. Please contact support.");
    }
    List<Long> provider = db.queryForList("SELECT id FROM providers WHERE user_id=? FOR UPDATE", Long.class, user);
    Integer open = db.queryForObject("SELECT COUNT(*) FROM bookings WHERE status IN " + OPEN_BOOKING
        + " AND (customer_id=? OR provider_id=?)", Integer.class, user, provider.isEmpty() ? -1L : provider.getFirst());
    if (open != null && open > 0) {
      throw new IllegalArgumentException("Please complete or cancel your active bookings before deleting your account.");
    }

    if (!provider.isEmpty()) {
      long p = provider.getFirst();
      db.update("""
          UPDATE providers SET status='DELETED',available_now=FALSE,verified=FALSE,
          business_name='Deleted partner',description=NULL,address='' WHERE id=?""", p);
      db.update("DELETE FROM provider_live_location WHERE provider_id=?", p);
    }

    // Profile photos: unlink, then let the existing media cleanup job remove the files.
    db.update("""
        UPDATE profile_media SET retire_after=UTC_TIMESTAMP()+INTERVAL 5 MINUTE
        WHERE id IN (SELECT photo_id FROM account_profile_appearance WHERE user_id=? AND photo_id IS NOT NULL)""", user);
    db.update("DELETE FROM account_profile_appearance WHERE user_id=?", user);

    for (String table : List.of("customer_selected_location", "customer_addresses", "favourite_providers",
        "device_tokens", "push_installations", "notification_preferences", "notifications",
        "search_logs", "mobile_change_requests", "refresh_tokens")) {
      db.update("DELETE FROM " + table + " WHERE user_id=?", user);
    }

    String phone = (String) account.get("phone");
    try {
      db.update("INSERT IGNORE INTO mobile_token_fences(mobile) VALUES(?)", OtpService.normalize(phone));
    } catch (IllegalArgumentException legacyNumber) {
      // Older non-standard numbers cannot be fenced; the phone_epoch bump below still ends every session.
    }
    db.update("""
        UPDATE users SET full_name=?,phone=CONCAT('deleted-',id),email=NULL,password_hash=NULL,
        enabled=FALSE,phone_epoch=phone_epoch+1 WHERE id=?""", DELETED_NAME, user);
  }
}
