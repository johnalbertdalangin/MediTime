# MediTime full feature Personal edition (v2.3.12, reliable Taken and Skip for single/grouped alarms)
# Open this folder in VS Code; run from a PowerShell terminal:
# powershell -NoProfile -ExecutionPolicy Bypass -File .\build_personal_apk.ps1
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Test-Path '.\pubspec.yaml')) { throw 'Open the folder containing pubspec.yaml.' }
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter was not found. Add your Flutter SDK bin folder to PATH.'
}
Write-Host 'Setting up Android wrapper, keeping the notification and audio services...' -ForegroundColor Cyan
& "$PSScriptRoot\setup_android.ps1"
if ($LASTEXITCODE -ne 0) { throw 'Android setup failed.' }
Write-Host 'Checking dependencies...' -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
Write-Host 'Running core Personal feature tests...' -ForegroundColor Cyan
flutter test test/typography_smoke_test.dart test/alarm_action_consistency_test.dart test/single_dose_alarm_actions_test.dart test/skip_alarm_reliability_test.dart test/personal_full_parity_test.dart test/alarm_decisions_test.dart test/v239_reliability_test.dart --concurrency=1 --reporter expanded
if ($LASTEXITCODE -ne 0) { throw 'Core feature test failed. See messages above.' }
Write-Host 'Building full-feature Personal release APK...' -ForegroundColor Cyan
flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw 'Flutter APK build failed. See the first error above.' }
$apk = 'build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $apk)) { throw 'Build completed but APK could not be located.' }
Copy-Item $apk 'MediTime_Personal_v2.3.12_UIPolish.apk' -Force
Write-Host 'Created MediTime_Personal_v2.3.12_UIPolish.apk' -ForegroundColor Green
