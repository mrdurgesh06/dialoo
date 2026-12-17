# Android build commands

Run from `apps/Dialoo_App` on the development machine after restoring its Flutter dependencies, the authorized Firebase Android config and the restricted Maps key. Reuse existing Gradle and Pub caches. Record Android ABI, asset sizes, JVM memory usage, worker count and elapsed time before changing build settings on the 6 GB laptop.

```powershell
flutter build apk --debug
flutter build apk --profile
flutter build apk --release --target-platform android-arm64
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

The uploaded Gradle source still points the release build type at debug signing. The release commands are reference commands for after configuring the existing authorized upload key and verifying its certificate. No signing keys were created and no APK or bundle was built during this checkpoint.
