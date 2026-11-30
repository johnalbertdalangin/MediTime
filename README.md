# MediTime

**Medication reminders and tracking for people and pets.**

![Flutter](https://img.shields.io/badge/Flutter-Mobile%20App-234F40?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-Programming%20Language-356B59?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-Platform-45806C?logo=android&logoColor=white)

## Overview

MediTime is an Android medication management application built with Flutter. It helps individuals, families, caregivers, and pet owners organize medication schedules, monitor dose intake, and keep records for multiple care profiles in one place.

The application brings daily medication tasks, reminders, and history together in a single interface, reducing the need for separate alarms and handwritten records. Core medication management is designed to work offline using local storage.

## Features

| Feature | Description |
| --- | --- |
| Account management | Create an account, sign in, and sign out. |
| Human and pet profiles | Organize medication records separately for each person or pet. |
| Medication management | Add, edit, or remove medications, including dosage details and schedules. |
| Today dashboard | Review scheduled doses and monitor daily medication progress. |
| Notifications and alarms | Receive scheduled reminders, subject to Android permissions and device settings. |
| Dose tracking | Record doses as taken, missed, or skipped and review their status. |
| Medication history | Review previous dose records for individual profiles. |
| PDF reports | Generate medication history reports for saving or printing. |
| Profile customization | Manage profile details and images. |
| Reminder preferences | Manage notification and alarm preferences. |
| Offline access | Access core medication information without an internet connection. |

## Technology Stack

| Technology | Purpose |
| --- | --- |
| Flutter | Mobile application framework |
| Dart | Application logic and interface development |
| Android SDK | Android application development and deployment |
| Gradle and Kotlin | Native Android build tooling |
| Shared Preferences | Local key-value storage |
| Figma | UI/UX design and prototyping |
| Git and GitHub | Version control and collaboration |

## Getting Started

### Prerequisites

- Flutter SDK (stable; compatible with the constraints in `pubspec.yaml`)
- Android SDK and configured Android build tools
- Compatible Java Development Kit (JDK)
- Git
- Visual Studio Code with Flutter and Dart extensions, or Android Studio
- An Android device with USB debugging enabled, or an Android emulator

### Installation

Clone the repository and enter the project directory:

```bash
git clone https://github.com/johnalbertdalangin/MediTime.git
cd MediTime
```

Run the following commands from the directory containing `pubspec.yaml`. If the repository contains older nested copies of the project, use the current project at the repository root when available.

```bash
flutter doctor
flutter pub get
flutter devices
flutter run
```

### Build the Android APK

```bash
flutter clean
flutter pub get
flutter build apk --release
```

After a successful build, the APK can be found at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install the APK on a compatible Android device. If production signing is required, configure the appropriate signing credentials privately before building. See `PRODUCTION_SIGNING.md` for project-specific signing guidance if available in the checked-out version.

## Project Structure

```text
MediTime/
├── android/                 # Native Android configuration
├── assets/                  # Images, icons, and other app assets
├── lib/                     # Flutter application source code
├── test/                    # Automated tests
├── analysis_options.yaml    # Dart analysis configuration
├── pubspec.yaml             # Project configuration and dependencies
├── pubspec.lock             # Resolved dependency versions
├── DEVICE_TEST_PLAN.md       # Device testing guidance
├── PRODUCTION_SIGNING.md     # Android signing guidance
├── build_apk.ps1             # Windows APK build helper
├── build_personal_apk.ps1    # Windows personal APK build helper
├── run_android.ps1           # Windows Android run helper
├── setup_android.ps1         # Windows Android setup helper
└── README.md                # Project documentation
```

## Testing and Quality Checks

Run these commands from the Flutter project directory:

```bash
flutter analyze
flutter test
```

Before distributing an APK, test the following on a physical Android device:

- Account creation, sign-in, and sign-out.
- Creating and switching between human and pet profiles.
- Creating, updating, and deleting medication schedules.
- Reminder permissions, notification delivery, and alarm behavior.
- Dose status updates and medication history consistency.
- PDF generation and printing.
- Offline access and data persistence after restarting the app.

Automated tests do not replace physical device testing, especially for alarms and notifications.

## Troubleshooting

### Kotlin or Gradle cache errors on Windows

From the Flutter project directory, run in PowerShell:

```powershell
cd android
.\gradlew.bat --stop
cd ..
flutter clean
flutter pub get
flutter build apk --release
```

If Kotlin incremental cache errors persist, check whether the project and Dart Pub cache are on different Windows drives. Keeping them on the same drive may resolve cross-drive path issues. For detailed diagnostics, run:

```powershell
flutter build apk --release -v
```

### Android device not detected

Run `flutter doctor` and `flutter devices`. For physical devices, enable USB debugging and accept the debugging authorization prompt.

### Notifications or alarms not working

Check Android notification permissions, alarm permissions where applicable, battery restrictions, app reminder settings, and the device's date and time. Reminder delivery can be affected by Android and manufacturer-specific restrictions.

## Development Team

| Member | Responsibility |
| --- | --- |
| Daniel | UI/UX design and frontend development |
| Albert | Mobile application development and notification system |
| Sayson | Database development, PDF reporting, and quality assurance |

## Project Scope and Limitations

MediTime is a medication organization and tracking tool. It does not diagnose medical conditions, prescribe medicine, determine suitable dosages, or replace advice from healthcare or veterinary professionals. Medication information and schedules must be entered and checked by the user.

Reminder delivery depends on device permissions, system settings, and Android background execution behavior. Local data availability also depends on the device and the application's storage and backup behavior.

## Project Status

Academic mobile application project under development and testing. See the repository for the latest source code and updates.

---

**MediTime** | Organized medication care for people and pets.
