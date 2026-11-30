# Production signing (Android)

The included Gradle file supports a private production keystore, but it deliberately falls back to Android debug signing for local test builds. **Do not distribute a debug-signed build as a production medication app.**

1. Create your own keystore on your Windows computer (not included in this ZIP):

```powershell
keytool -genkeypair -v -keystore meditime-release.jks -keyalg RSA -keysize 3072 -validity 10000 -alias meditime
```

2. Store the keystore in a private directory and do not commit or share it.
3. Create `android/key.properties` (excluded from version control) using this format:

```properties
storeFile=C:/private/meditime-release.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=meditime
keyPassword=YOUR_KEY_PASSWORD
```

4. Run `flutter build apk --release` and verify the signing certificate with Android SDK `apksigner verify --print-certs`.

Changing signing certificates later can prevent upgrading an existing installation in place. Export backups first and preserve your keystore securely. The Personal and Demo editions have different application IDs; sign them separately or with the same production key as appropriate.
