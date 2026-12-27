import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---- Google Maps SDK for Android key (NOT the website key, NOT the backend server key) ----
// Put it in android/local.properties (git-ignored):   MAPS_API_KEY=AIza...
// or pass it:  set MAPS_API_KEY=AIza...   /   flutter build apk --release   (environment variable)  /  -PMAPS_API_KEY=AIza...
// The key must be an *Android-restricted* key: Application restriction = Android apps (package com.narayanix.dialoo + the
// SHA-1 of the keystore that signs the build) and API restriction = "Maps SDK for Android". See docs/GOOGLE-MAPS-SETUP.md.
// ---- Firebase (push). Put google-services.json (from the Firebase console, package com.narayanix.dialoo) in android/app/. Never commit it if your policy forbids.
// Without the file the app still builds and runs; push notifications are simply off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
} else {
    logger.warn("WARNING: android/app/google-services.json not found - push notifications are disabled in this build.")
}

val localProps = Properties().apply {
    val f = rootProject.file("local.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val mapsApiKey: String = (
    localProps.getProperty("MAPS_API_KEY")
        ?: System.getenv("MAPS_API_KEY")
        ?: (project.findProperty("MAPS_API_KEY") as String?)
        ?: ""
    ).trim()
if (mapsApiKey.isEmpty()) {
    val msg = "MAPS_API_KEY is not set - the Google Map will stay blank/grey. Add MAPS_API_KEY=<android key> to android/local.properties (see docs/GOOGLE-MAPS-SETUP.md)."
    // Release and profile APKs go onto real phones, so a missing key must stop the build instead of shipping a grey map.
    if (gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) || it.contains("profile", ignoreCase = true) }) throw GradleException(msg) else logger.warn("WARNING: $msg")
}

// ---- API environment policy (see lib/core/config/app_config.dart) ----
// A release build must say which API it targets: --dart-define=APP_ENV=production or an HTTPS API_BASE_URL.
// Flutter passes dart-defines to Gradle as a comma-separated list of base64 values.
val dartDefines: Map<String, String> = ((project.findProperty("dart-defines") as String?) ?: "")
    .split(",").filter { it.isNotBlank() }
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
    .mapNotNull { d -> d.indexOf('=').takeIf { it > 0 }?.let { d.substring(0, it) to d.substring(it + 1) } }
    .toMap()
if (gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }) {
    val env = dartDefines["APP_ENV"]?.trim()?.lowercase() ?: ""
    val url = dartDefines["API_BASE_URL"]?.trim() ?: ""
    if (url.isNotEmpty() && !url.startsWith("https://")) throw GradleException("Release builds require an HTTPS API_BASE_URL.")
    if (url.isEmpty() && env != "production") throw GradleException("Release build without API configuration: pass --dart-define=APP_ENV=production or an HTTPS API_BASE_URL.")
}

// ---- Release signing ----
// android/key.properties (git-ignored, never commit) holds: storeFile=<path to your upload .jks>, storePassword, keyAlias, keyPassword.
// Without it a release build fails, instead of silently signing with the debug key. For a local-only release run on
// your own device you may opt in with the environment variable DIALOO_ALLOW_DEBUG_SIGNING=true (never for distribution).
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val hasReleaseKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword").all { !keyProps.getProperty(it).isNullOrBlank() }
val allowDebugSigning = System.getenv("DIALOO_ALLOW_DEBUG_SIGNING") == "true"
if (!hasReleaseKey && !allowDebugSigning && gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }) {
    throw GradleException("Release signing is not configured: create android/key.properties (see docs) with your existing upload key.")
}

android {
    namespace = "com.narayanix.dialoo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true // required by flutter_local_notifications
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.narayanix.dialoo"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
