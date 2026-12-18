package com.narayanix.dialoo;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * The API is JSON-only. If a dependency puts jackson-dataformat-xml back on the classpath, Spring MVC starts accepting XML
 * request bodies and can answer in XML (found when firebase-admin 9.12 pulled google-cloud-storage). Exclude it in pom.xml.
 */
class JsonOnlyApiTest {
  @Test
  void xmlDataFormatIsNotOnTheClasspath() {
    assertThrows(ClassNotFoundException.class, () -> Class.forName("com.fasterxml.jackson.dataformat.xml.XmlMapper"));
  }
}
