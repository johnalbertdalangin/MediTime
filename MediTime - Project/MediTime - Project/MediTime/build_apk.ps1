$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Test-Path 'android/app/src/main/AndroidManifest.xml')) {
  & "$PSScriptRoot/setup_android.ps1"
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
flutter build apk --release
if ($LASTEXITCODE -eq 0) {
  Write-Host 'APK: build/app/outputs/flutter-apk/app-release.apk' -ForegroundColor Green
}
