# Connects GaadiTime to the Firebase project gaadi-kab. Safe to run again.
# Works with the PowerShell that comes with Windows (5.1). Plain ASCII on purpose.
#
#   setup.bat
#   setup.bat -PlaySha AA:BB:CC...     adds the SHA-1 that Google Play signs with
param(
  [string] $Project = 'gaadi-kab',
  [string] $PlaySha = '',
  [switch] $SkipRules
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$package = 'com.ibtidaatech.gaaditime'
Set-Location $root

function Say($text, $color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Stop-Here($text) { Say ''; Say "STOPPED: $text" 'Red'; exit 1 }
function Need($name, $help) { if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { Stop-Here $help } }

# Runs a program, shows what it says, and returns its text.
function Run([string] $program, [string[]] $arguments) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $text = ''
  & $program @arguments 2>&1 | ForEach-Object { $line = "$_"; Write-Host $line; $text += "$line`n" }
  $script:code = $LASTEXITCODE
  $ErrorActionPreference = $old
  return $text
}

Need 'flutter' 'Flutter was not found. Open a new CMD window where "flutter --version" works, then try again.'
Need 'firebase' 'The Firebase CLI was not found. Run:  npm install -g firebase-tools   then:  firebase login'
$env:Path += ";$env:LOCALAPPDATA\Pub\Cache\bin"
if (-not (Get-Command flutterfire -ErrorAction SilentlyContinue)) {
  Say 'Installing the FlutterFire tool (once only)...' 'Cyan'
  Run 'dart' @('pub', 'global', 'activate', 'flutterfire_cli') | Out-Null
  Need 'flutterfire' 'FlutterFire could not be installed. Send me the text above.'
}

Say ''
Say '1 of 4  Getting packages' 'Cyan'
Run 'flutter' @('pub', 'get') | Out-Null
if ($code -ne 0) { Stop-Here 'flutter pub get failed. Check your internet and send me the text above.' }

Say ''
Say "2 of 4  Adding $package to Firebase project $Project" 'Cyan'
Run 'flutterfire' @('configure', "--project=$Project", '--platforms=android,web', "--android-package-name=$package", '--yes', '--overwrite-firebase-options') | Out-Null
$json = Join-Path $root 'android/app/google-services.json'
$options = Join-Path $root 'lib/firebase_options.dart'
if ($code -ne 0 -or -not (Test-Path $json) -or -not (Test-Path $options)) {
  Stop-Here 'Firebase could not be connected. Run "firebase login" with the Google account that owns gaadi-kab, then run setup.bat again. If it still stops, send me the text above.'
}
$client = (Get-Content $json -Raw | ConvertFrom-Json).client | Where-Object { $_.client_info.android_client_info.package_name -eq $package } | Select-Object -First 1
if (-not $client) { Stop-Here "google-services.json has no entry for $package. Send me the text above." }
$appId = $client.client_info.mobilesdk_app_id

Say ''
Say '3 of 4  Google sign-in: telling Firebase about your signing keys' 'Cyan'
function Find-Keytool {
  $places = @()
  if ($env:JAVA_HOME) { $places += (Join-Path $env:JAVA_HOME 'bin') }
  foreach ($base in @($env:ProgramFiles, "$env:LOCALAPPDATA\Programs", $env:ProgramW6432)) {
    if ($base) { $places += "$base\Android\Android Studio\jbr\bin"; $places += "$base\Android Studio\jbr\bin" }
  }
  foreach ($p in $places) { $f = Join-Path $p 'keytool.exe'; if (Test-Path $f) { return $f } }
  $c = Get-Command keytool -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  return $null
}
$keytool = Find-Keytool
if (-not $keytool) { Stop-Here 'keytool was not found. It comes with Android Studio.' }
function Get-Sha1([string] $store, [string] $alias) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $text = (& $keytool '-J-Duser.language=en' '-list' '-v' '-keystore' $store '-alias' $alias '-storepass:env' 'IBT_KEY_PASS' 2>&1 | Out-String)
  $ErrorActionPreference = $old
  $m = [regex]::Match($text, 'SHA-?1:\s*([0-9A-Fa-f:]{59})')
  if ($m.Success) { return $m.Groups[1].Value }
  return ''
}
$shas = @()
$debug = Join-Path $HOME '.android/debug.keystore'
if (-not (Test-Path $debug)) {
  # Android makes this key with the first build; make the same one now.
  New-Item -ItemType Directory -Force -Path (Split-Path $debug) | Out-Null
  $env:IBT_KEY_PASS = 'android'
  & $keytool -genkeypair -keystore $debug -storetype PKCS12 -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10950 '-storepass:env' IBT_KEY_PASS -dname 'CN=Android Debug,O=Android,C=US' 2>&1 | Out-Null
}
$env:IBT_KEY_PASS = 'android'
$sha = Get-Sha1 $debug 'androiddebugkey'
if ($sha) { $shas += $sha } else { Say 'The test key could not be read, so Google sign-in may not work on test builds.' 'Yellow' }
$jks = Join-Path $HOME 'IbtidaaKeys/ibtidaatech-upload.jks'
$passFile = Join-Path $HOME 'IbtidaaKeys/password.txt'
if ((Test-Path $jks) -and (Test-Path $passFile)) {
  $env:IBT_KEY_PASS = ([IO.File]::ReadAllLines($passFile) | Where-Object { $_.Trim() } | Select-Object -First 1).Trim()
  $sha = Get-Sha1 $jks 'upload'
  if ($sha) { $shas += $sha }
}
$env:IBT_KEY_PASS = ''
if ($PlaySha) {
  if ($PlaySha -notmatch '^([0-9A-Fa-f]{2}:){19}[0-9A-Fa-f]{2}$') { Stop-Here 'The SHA-1 after -PlaySha must look like AA:BB:CC:... with 20 pairs.' }
  $shas += $PlaySha
}
foreach ($s in $shas) {
  $text = Run 'firebase' @('apps:android:sha:create', $appId, $s, '--project', $Project)
  if ($code -ne 0 -and $text -notmatch 'already|exist') { Say "This key could not be added: $s" 'Yellow' }
}
# The file has to be fetched again, now with the sign-in details inside.
$fresh = Join-Path $env:TEMP 'gaaditime-google-services.json'
if (Test-Path $fresh) { Remove-Item $fresh }
Run 'firebase' @('apps:sdkconfig', 'ANDROID', $appId, '--out', $fresh, '--project', $Project) | Out-Null
if (Test-Path $fresh) { Move-Item -Force $fresh $json }
$c = (Get-Content $json -Raw | ConvertFrom-Json).client | Where-Object { $_.client_info.android_client_info.package_name -eq $package } | Select-Object -First 1
$web = @($c.oauth_client) + @($c.services.appinvite_service.other_platform_oauth_client) | Where-Object { $_ -and $_.client_type -eq 3 }
if (-not $web) {
  Say 'Google sign-in is not switched on in this project yet. Open this page, enable Google, save, then run setup.bat again:' 'Yellow'
  Say "https://console.firebase.google.com/project/$Project/authentication/providers" 'Yellow'
}

Say ''
if ($SkipRules) {
  Say '4 of 4  Database rules: skipped' 'Cyan'
} else {
  Say '4 of 4  Sending the database rules and indexes' 'Cyan'
  Run 'firebase' @('deploy', '--only', 'firestore', '--project', $Project, '--non-interactive') | Out-Null
  if ($code -ne 0) { Stop-Here 'The rules could not be sent. Send me the text above.' }
}

Say ''
Say 'Ready. Connect your phone by USB and run:  phone.bat' 'Green'
