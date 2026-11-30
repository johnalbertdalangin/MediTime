# Run from VS Code PowerShell in the extracted MediTime folder.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter is not installed/on PATH. Install Flutter 3.47.0 or newer and run flutter doctor.'
}
Write-Host 'Setting up MediTime Android support...' -ForegroundColor Cyan
$mustGenerateWrapper = -not (Test-Path 'android/gradlew.bat') -or -not (Test-Path 'android/gradle/wrapper/gradle-wrapper.jar')
if ($mustGenerateWrapper) {
  Write-Host 'Generating missing Gradle wrapper files with Flutter...' -ForegroundColor Cyan
  # flutter create may regenerate the native template. Save the customized
  # Android notification manifest and Gradle configuration before doing so.
  $backupRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('meditime_android_' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $backupRoot | Out-Null
  $keep = @(
    'android/app/src/main/AndroidManifest.xml',
    'android/app/src/main/kotlin/com/meditime/meditime/MainActivity.kt',
    'android/app/src/main/kotlin/com/meditime/meditime/DoseAlarmAudioScheduler.kt',
    'android/app/src/main/kotlin/com/meditime/meditime/DoseAlarmAudioReceiver.kt',
    'android/app/src/main/kotlin/com/meditime/meditime/DoseAlarmPlayerService.kt',
    'android/app/src/main/kotlin/com/meditime/meditime/DoseAlarmDecisionReceiver.kt',
    'android/app/src/main/res/raw/meditime_dose_30s.wav',
    'android/app/src/main/res/raw/meditime_dose_chime.wav',
    'android/app/src/main/res/raw/keep.xml',
    'android/app/build.gradle.kts',
    'android/settings.gradle.kts',
    'android/build.gradle.kts',
    'android/gradle.properties',
    'android/gradle/wrapper/gradle-wrapper.properties'
  )
  $keep += @(Get-ChildItem 'android/app/src/main/res' -Recurse -File |
    ForEach-Object { $_.FullName.Substring($PSScriptRoot.Length + 1) })
  foreach ($f in $keep) {
    if (Test-Path $f) {
      $destination = Join-Path $backupRoot $f
      New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
      Copy-Item $f $destination -Force
    }
  }
  try {
    flutter create --platforms=android --org=com.meditime --project-name=meditime .
    if ($LASTEXITCODE -ne 0) { throw 'Flutter could not generate Android files.' }
  } finally {
    foreach ($f in $keep) {
      $source = Join-Path $backupRoot $f
      if (Test-Path $source) { Copy-Item $source $f -Force }
    }
    Remove-Item $backupRoot -Force -Recurse
  }
}
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed. Check your Flutter version.' }
Write-Host 'Setup complete. Now run: flutter devices, flutter analyze, flutter test, flutter run' -ForegroundColor Green
