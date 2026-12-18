package com.narayanix.dialoo;

import java.util.TimeZone;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.scheduling.annotation.EnableScheduling;

@EnableScheduling
// Authentication is JWT-only (see SecurityConfig). Without this exclusion Spring creates an unused in-memory
// "user" account and prints its generated password to the application log on every start.
@SpringBootApplication(exclude = UserDetailsServiceAutoConfiguration.class)
public class DialooApplication {
  public static void main(String[] args) {
    TimeZone.setDefault(TimeZone.getTimeZone("UTC")); // all DATETIME columns are stored in UTC
    SpringApplication.run(DialooApplication.class, args);
  }
}
