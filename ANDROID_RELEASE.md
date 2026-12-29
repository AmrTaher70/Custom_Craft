# The Android app for the store

## The key, once

The store accepts updates only when they are signed with the same key. Make it on your own computer, and
keep a copy of the file and its password in a safe place. Nobody can make it again.

```
keytool -genkeypair -v -keystore custom-craft.jks -alias craft -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` comes with Java and Android Studio. Then write `android/key.properties`:

```
storeFile=C:/safe/custom-craft.jks
storePassword=...
keyAlias=craft
keyPassword=...
```

Git ignores this file and `*.jks`. Never send either to anybody, and never put them into this project's
history. Without them, a build still works for testing but is signed with the debug key, which the store
refuses.

## A release

1. Raise `version` in `pubspec.yaml`, for example `1.0.1+2`. The number after `+` has to grow each time.
   Change `AppConfig.version` in `lib/core/config.dart` to match.
2. `flutter build appbundle --release --dart-define=AI_URL=https://custom-craft-ai.custom-craft.workers.dev`
3. Upload `build/app/outputs/bundle/release/app-release.aab` in the Play Console.

## The ID

The app is `com.customcraft.app`. It can still be changed in `android/app/build.gradle.kts`, but not after
the first release. Test apps from before 29 December 2026 were `com.example.custom_craft`. Android treats
them as another app: both can be installed, and designs do not move over.

## Before the first release

- Accounts use a server without HTTPS today. Do not release with accounts before that is solved
- The store asks for a privacy policy, because photos can go to the AI server
