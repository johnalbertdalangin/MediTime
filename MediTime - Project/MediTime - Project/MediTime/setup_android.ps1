# Run from VS Code PowerShell in the MediTime_Flutter_Dart_Android folder.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter SDK is not on PATH. Run flutter doctor in VS Code first.'
}
Write-Host 'MediTime: generating native Android project files (Flutter + Dart)...' -ForegroundColor Cyan
if (-not (Test-Path 'android/app/src/main/AndroidManifest.xml')) {
  flutter create --platforms=android --org=com.meditime --project-name=meditime .
  if ($LASTEXITCODE -ne 0) { throw 'flutter create failed.' }
} else {
  Write-Host 'android/ already exists. Existing Android configuration preserved.'
}
$manifest = 'android/app/src/main/AndroidManifest.xml'
if (Test-Path $manifest) {
  $m = Get-Content $manifest -Raw
  $m = $m.Replace('android:label="meditime"','android:label="MediTime"')
  [System.IO.File]::WriteAllText((Join-Path $PSScriptRoot $manifest), $m)
}
foreach ($d in @('mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi')) {
  $source = Join-Path $PSScriptRoot "android_launcher_icons/mipmap-$d/ic_launcher.png"
  $target = Join-Path $PSScriptRoot "android/app/src/main/res/mipmap-$d/ic_launcher.png"
  if (Test-Path $target) { Copy-Item $source $target -Force }
}
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
Write-Host 'Setup complete. In VS Code run flutter devices, then flutter run.' -ForegroundColor Green
