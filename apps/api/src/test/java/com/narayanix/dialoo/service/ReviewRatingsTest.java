package com.narayanix.dialoo.service;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ReviewRatingsTest {

    @Test
    void zeroPublishedReviewsUsesZeroRatingInsteadOfNull() {
        JdbcTemplate db = mock(JdbcTemplate.class);

        ReviewRatings.recalculate(db, 1L);

        ArgumentCaptor<String> sql =
            ArgumentCaptor.forClass(String.class);

        verify(db).update(
            sql.capture(),
            eq(1L),
            eq(1L),
            eq(1L)
        );

        assertTrue(sql.getValue().contains(
            "COALESCE(ROUND(AVG(rating),2),0.00)"
        ));
    }

    @Test
    void ratingAndCountIncludeOnlyPublishedReviews() {
        JdbcTemplate db = mock(JdbcTemplate.class);

        ReviewRatings.recalculate(db, 7L);

        ArgumentCaptor<String> sql =
            ArgumentCaptor.forClass(String.class);

        verify(db).update(
            sql.capture(),
            eq(7L),
            eq(7L),
            eq(7L)
        );

        String query = sql.getValue();

        assertTrue(query.contains("AVG(rating)"));
        assertTrue(query.contains("COUNT(*)"));

        assertEquals(
            2,
            query.split("status='PUBLISHED'", -1).length - 1
        );
    }

    @Test
    void providerRowIsLockedBeforeRatingChanges() {
        JdbcTemplate db = mock(JdbcTemplate.class);

        when(db.queryForObject(
            "SELECT id FROM providers WHERE id=? FOR UPDATE",
            Long.class,
            1L
        )).thenReturn(1L);

        ReviewRatings.lock(db, 1L);

        verify(db).queryForObject(
            "SELECT id FROM providers WHERE id=? FOR UPDATE",
            Long.class,
            1L
        );
    }
}