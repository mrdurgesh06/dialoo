package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.*;
import com.narayanix.dialoo.service.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class BookingResponseSecurityTest {

    private JdbcTemplate db;
    private CurrentUser me;
    private BookingService bookings;
    private Authentication auth;
    private BookingController controller;

    @BeforeEach
    void setup() {
        db = mock(JdbcTemplate.class);
        me = mock(CurrentUser.class);
        bookings = mock(BookingService.class);
        auth = mock(Authentication.class);

        controller = new BookingController(
            db,
            me,
            bookings,
            mock(NotificationService.class),
            mock(Sql.class),
            mock(BookingPhotoService.class),
            mock(FeatureMedia.class),
            mock(ProfileMediaService.class)
        );

        when(db.queryForObject(
            anyString(),
            eq(Integer.class),
            eq(4L),
            anyLong(),
            anyLong()
        )).thenReturn(1);

        when(bookings.timeline(4L)).thenReturn(List.of());
    }

    private Map<String, Object> booking(String status) {
        Map<String, Object> data = new HashMap<>();
        data.put("id", 4L);
        data.put("customer_id", 1L);
        data.put("provider_id", 1L);
        data.put("status", status);
        data.put("start_code", "1234");
        data.put("source_address_id", 10L);
        data.put("contact_phone", "6000000001");
        return data;
    }

    @Test
    void customerCanSeeActiveStartCode() {
        when(me.id(auth)).thenReturn(1L);
        when(bookings.detailFor(4L))
            .thenReturn(booking("ACCEPTED"));

        var result = controller.detail(4L, auth);

        assertEquals("1234", result.get("start_code"));
    }

    @Test
    void partnerCannotSeeStartCodeInDetail() {
        when(me.id(auth)).thenReturn(2L);
        when(bookings.detailFor(4L))
            .thenReturn(booking("ACCEPTED"));

        var result = controller.detail(4L, auth);

        assertFalse(result.containsKey("start_code"));
        assertFalse(result.containsKey("source_address_id"));
    }

    @Test
    void acceptanceResponseDoesNotExposeStartCode() {
        when(me.id(auth)).thenReturn(2L);
        when(me.actor(auth)).thenReturn("PROVIDER");
        when(bookings.detailFor(4L))
            .thenReturn(booking("ACCEPTED"));

        var request = new BookingController.StatusUpdate(
            "ACCEPTED", null, null, null
        );

        var result = controller.status(4L, request, auth);

        verify(bookings).transition(
            4L, 2L, "PROVIDER",
            "ACCEPTED", null, null, null
        );

        assertFalse(result.containsKey("start_code"));
    }

    @Test
    void onTheWayResponseDoesNotExposeStartCode() {
        when(me.id(auth)).thenReturn(2L);
        when(me.actor(auth)).thenReturn("PROVIDER");
        when(bookings.detailFor(4L))
            .thenReturn(booking("ON_THE_WAY"));

        var request = new BookingController.StatusUpdate(
            "ON_THE_WAY", null, null, null
        );

        var result = controller.status(4L, request, auth);

        assertFalse(result.containsKey("start_code"));
    }

    @Test
    void paymentResponseDoesNotExposeStartCode() {
        when(me.id(auth)).thenReturn(2L);
        when(bookings.detailFor(4L))
            .thenReturn(booking("COMPLETED"));

        var result = controller.paid(4L, auth);

        verify(bookings).markPaid(4L, 2L);
        assertFalse(result.containsKey("start_code"));
    }

    @Test
    void completedBookingHidesCustomerStartCode() {
        when(me.id(auth)).thenReturn(1L);
        when(bookings.detailFor(4L))
            .thenReturn(booking("COMPLETED"));

        var result = controller.detail(4L, auth);

        assertFalse(result.containsKey("start_code"));
    }

    @Test
    void cancelledBookingHidesCustomerStartCode() {
        when(me.id(auth)).thenReturn(1L);
        when(bookings.detailFor(4L))
            .thenReturn(booking("CANCELLED"));

        var result = controller.detail(4L, auth);

        assertFalse(result.containsKey("start_code"));
    }
}