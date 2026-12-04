package com.narayanix.dialoo.controller;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.web.HttpRequestMethodNotSupportedException;

import static org.junit.jupiter.api.Assertions.*;

class ApiExceptionHandlerTest {

    private final ApiExceptionHandler handler =
        new ApiExceptionHandler();

    @Test
    void unsupportedMethodReturns405() {
        var exception =
            new HttpRequestMethodNotSupportedException(
                "GET", java.util.List.of("DELETE")
            );

        var response = handler.methodNotAllowed(exception);

        assertEquals(405, response.getStatusCode().value());
    }

    @Test
    void supportedMethodsArePreservedInAllowHeader() {
        var exception =
            new HttpRequestMethodNotSupportedException(
                "GET", java.util.List.of("DELETE", "POST")
            );

        var response = handler.methodNotAllowed(exception);

        assertTrue(response.getHeaders().getAllow()
            .contains(HttpMethod.DELETE));

        assertTrue(response.getHeaders().getAllow()
            .contains(HttpMethod.POST));
    }

    @Test
    void unsupportedMethodReturnsSafeJsonError() {
        var exception =
            new HttpRequestMethodNotSupportedException(
                "GET", java.util.List.of("DELETE")
            );

        var response = handler.methodNotAllowed(exception);

        assertEquals(
            java.util.Map.of(
                "error", "HTTP method not supported"
            ),
            response.getBody()
        );
    }
}