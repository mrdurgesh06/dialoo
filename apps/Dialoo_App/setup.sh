#!/usr/bin/env bash
# One-time: generates android/ and ios/ with the existing app identity, then applies the overlay.
set -euo pipefail
cd "$(dirname "$0")"
flutter create --org com.narayanix --project-name dialoo --platforms android,ios .
# keep the real package id used by the existing Capacitor app
sed -i 's/applicationId = ".*"/applicationId = "com.narayanix.dialoo"/' android/app/build.gradle* || true
cp platform_overlay/android/app/src/main/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
echo "Add MAPS_API_KEY=<Android-restricted key> to android/local.properties (build.gradle reads it; see docs/GOOGLE-MAPS-SETUP.md section 6)."
echo "Then apply platform_overlay/ios/Info.plist.additions.txt manually."
flutter pub get
