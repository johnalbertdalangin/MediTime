# MediTime — Flutter + Dart (v1.3, local signup)

This is the updated **genuine Flutter/Dart** MediTime app based on the original 18-screen design. It adds local account registration and blank-account onboarding. It is **not** a React app or WebView.

## New in version 1.3

- **Create an account:** Name, email, password and confirm-password fields.
- **Validate credentials:** Password must be at least eight characters. Passwords are stored as salted SHA-256 digests, not plain text (this is still NOT production-grade authentication).
- **A truly blank account:** A new user starts with **no people, pets, medications or dose history**. A first-run screen invites them to create a human or pet profile.
- **Separate user data:** Switching accounts does not mix profiles, schedules or dose records.
- **Sign out and sign back in:** Local session persistence.
- **Optional demo:** `Explore with demo data` loads original demo records. If you used a previous v1 app, it tries to import your earlier locally saved records into **demo mode**, not your fresh account. Existing v1 storage is left untouched.

## Important limitation

Accounts are **local to one app installation** (or one website origin/browser profile). There is no real backend, email verification, password recovery, cross-device sync, production-level authentication, or encrypted medical record database. Salted SHA-256 in preferences is for a student prototype only. For a public or deployed medication app, use a real authentication provider and secure storage. **Do not use this implementation as a secure medical-data service.** Native background alarms are not implemented.

## Run from VS Code on Windows

1. Extract the ZIP.
2. Open the `MediTime_Flutter_SignUp_v1_3` folder in VS Code.
3. In a terminal opened **inside this folder**, run:

```powershell
flutter create --platforms=web,android --project-name=meditime --org=com.meditime .
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port 8080
```

The fixed web port matters: browser-local data is tied to the URL. When using Chrome, **continue using port 8080** to keep the same local accounts. Android apps use their own on-device storage.

To install on a connected Android device:

```powershell
flutter devices
flutter run -d YOUR_ANDROID_DEVICE_ID
```

Or create an APK:

```powershell
flutter build apk --debug
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`.

## Update your existing MediTime folder without losing data

Copy **`lib/`**, **`test/`**, and **`pubspec.yaml`** from this update into your current Flutter project and replace the old copies. The new `lib/onboarding.dart` file must be present. Do **not** replace your existing `android/` directory. If you were using Chrome, run using the same browser and port as before to access legacy demo data.

Then run:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port 8080
```

If you've used a different random Chrome debug port before, that old site's local storage won't automatically be visible on 8080. Android local data stays with the same installed application identifier.

## Project structure

- `lib/onboarding.dart` — sign-up page and blank account welcome screen
- `lib/ui.dart` — sign-in, Today, Profiles, History and Alerts
- `lib/store.dart` — local account registry, per-account data, credential checks and session
- `lib/main.dart` — authentication/empty-account routing
- `lib/flows.dart` — add/edit profiles and medication forms
- `lib/theme.dart` — forest-green/sage palette
- `test/store_test.dart` — new-account, account-isolation, demo regression tests
- `test/signup_widget_test.dart` — registration screen smoke test
- `test/medication_tile_layout_test.dart` — previous infinite-width button regression test

### Testing status

The files were structurally reviewed and ZIP integrity checked, but **Flutter is not installed in this creation environment**; the app has not been compiled or run here. Use `flutter analyze` and `flutter test` in VS Code to verify on your Windows computer.
