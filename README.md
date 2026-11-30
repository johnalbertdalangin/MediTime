# MediTime Personal

MediTime is a Flutter Android app for managing medication schedules, reminders, and dose history for people and pets. The personal edition starts with an empty account.

## Run on an Android phone

Open this folder in VS Code. It contains `pubspec.yaml`. Use Flutter 3.47 or later with Dart 3.13 or later and the Android SDK. Connect the phone with USB debugging enabled and approve the connection on the phone.

```powershell
flutter pub get
flutter devices
```

Select the phone in VS Code's device picker and press F5.

## Test and build

```powershell
flutter test --concurrency=1
flutter build apk --release
```

The release APK is written to `build/app/outputs/flutter-apk/app-release.apk`. To update an existing installation, use the same application ID and signing key. See [Production signing](PRODUCTION_SIGNING.md) and the [device test plan](DEVICE_TEST_PLAN.md).
