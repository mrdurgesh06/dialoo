package com.narayanix.dialoo.service;

import org.springframework.jdbc.core.JdbcTemplate;

public final class ReviewRatings {
  private ReviewRatings() {}

  /** Serialize public rating updates for a provider within the caller's transaction. */
  public static void lock(JdbcTemplate db, long provider) {
    db.queryForObject("SELECT id FROM providers WHERE id=? FOR UPDATE", Long.class, provider);
  }

  public static void recalculate(JdbcTemplate db, long provider) {
    db.update("""
        UPDATE providers SET
          average_rating=(SELECT COALESCE(ROUND(AVG(rating),2),0.00) FROM reviews WHERE provider_id=? AND status='PUBLISHED'),
          review_count=(SELECT COUNT(*) FROM reviews WHERE provider_id=? AND status='PUBLISHED')
        WHERE id=?
        """, provider, provider, provider);
  }
}
