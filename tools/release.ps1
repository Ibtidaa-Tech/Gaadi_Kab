# Builds the signed .aab for Google Play and checks it. Uses the Ibtidaa Tech
# key you already have; it never makes a new one.
# Works with the PowerShell that comes with Windows (5.1). Plain ASCII on purpose.
param(
  [string] $KeyFolder = '',
  [switch] $SkipTests
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $KeyFolder) { $KeyFolder = Join-Path $HOME 'IbtidaaKeys' }
$jks = Join-Path $KeyFolder 'ibtidaatech-upload.jks'
$passFile = Join-Path $KeyFolder 'password.txt'
$alias = 'upload'

function Say($text, $color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Stop-Here($text) { Say ''; Say "STOPPED: $text" 'Red'; exit 1 }

function Find-Keytool {
  $places = @()
  if ($env:JAVA_HOME) { $places += (Join-Path $env:JAVA_HOME 'bin') }
  foreach ($base in @($env:ProgramFiles, "$env:LOCALAPPDATA\Programs", $env:ProgramW6432)) {
    if ($base) { $places += "$base\Android\Android Studio\jbr\bin"; $places += "$base\Android Studio\jbr\bin" }
  }
  foreach ($p in $places) {
    foreach ($n in @('keytool.exe', 'keytool')) { $f = Join-Path $p $n; if (Test-Path $f) { return $f } }
  }
  $c = Get-Command keytool -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  return $null
}

# Runs keytool and returns its text. Never prints the password.
function Read-Keytool([string[]] $arguments) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $text = (& $script:keytool '-J-Duser.language=en' $arguments 2>&1 | Out-String)
  $ErrorActionPreference = $old
  return $text
}
function Get-Sha256($text) {
  $m = [regex]::Match($text, 'SHA-?256:\s*([0-9A-Fa-f:]{95})')
  if ($m.Success) { return $m.Groups[1].Value.ToUpper() }
  return ''
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { Stop-Here 'Flutter was not found. Open a new CMD window where "flutter --version" works, then try again.' }
$keytool = Find-Keytool
if (-not $keytool) { Stop-Here 'keytool was not found. It comes with Android Studio. Install Android Studio, then try again.' }

# ---------------------------------------------------------------- the key
if (-not (Test-Path $jks)) { Stop-Here "Your signing key was not found in $KeyFolder. Copy ibtidaatech-upload.jks and password.txt there from your backup. Do not make a new key." }
if (-not (Test-Path $passFile)) { Stop-Here "Found your key but not its password. Put the password on the first line of $passFile" }
if (-not (Test-Path (Join-Path $root 'android/app/google-services.json'))) { Stop-Here 'Run setup.bat first.' }
$pass = ([IO.File]::ReadAllLines($passFile) | Where-Object { $_.Trim() } | Select-Object -First 1)
if (-not $pass) { Stop-Here "$passFile is empty." }
$pass = $pass.Trim()
$env:IBT_KEY_PASS = $pass
$keySha = Get-Sha256 (Read-Keytool @('-list', '-v', '-keystore', $jks, '-alias', $alias, '-storepass:env', 'IBT_KEY_PASS'))
if (-not $keySha) { Stop-Here "The password in $passFile does not open the key." }
Say "Key:  $jks" 'Green'

# ---------------------------------------------------------------- build
$name = 'GaadiTime'
$dir = $root
$outDir = Join-Path $root 'out'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$line = Select-String -Path (Join-Path $dir 'pubspec.yaml') -Pattern '^version:\s*([0-9.]+)\+([0-9]+)' | Select-Object -First 1
if (-not $line) { Stop-Here "$name has no version in pubspec.yaml." }
$version = $line.Matches[0].Groups[1].Value
$build = $line.Matches[0].Groups[2].Value
Say ''
Say "===== $name $version (build $build) =====" 'Cyan'

$props = "storeFile=$($jks.Replace('\', '/'))`nstorePassword=$pass`nkeyAlias=$alias`nkeyPassword=$pass`n"
[IO.File]::WriteAllText((Join-Path $dir 'android/key.properties'), $props, [Text.Encoding]::ASCII)

$aab = Join-Path $dir 'build/app/outputs/bundle/release/app-release.aab'
if (Test-Path $aab) { Remove-Item $aab }
Push-Location $dir
try {
  & flutter pub get
  if ($LASTEXITCODE -ne 0) { Stop-Here "$name`: flutter pub get failed. Check your internet and send me the text above." }
  if (-not $SkipTests) {
    & flutter test
    if ($LASTEXITCODE -ne 0) { Stop-Here "$name`: a test failed, so nothing was built. Send me the text above." }
  }
  & flutter build appbundle --release
  if ($LASTEXITCODE -ne 0) { Stop-Here "$name`: the build failed. If it mentions debug symbols, open Android Studio > SDK Manager > SDK Tools, tick 'Android SDK Command-line Tools' and 'NDK', then try again. Otherwise send me the text above." }
} finally { Pop-Location }
if (-not (Test-Path $aab)) { Stop-Here "$name`: Flutter finished but the .aab file is not there." }

# Google Play refuses the test key, so look at the finished file itself.
$cert = Read-Keytool @('-printcert', '-jarfile', $aab)
if ($cert -match 'Android Debug') { Stop-Here "$name was signed with the test key. Send me the text above." }
if ((Get-Sha256 $cert) -ne $keySha) { Stop-Here "$name is not signed with your key. Send me the text above." }

$copy = Join-Path $outDir "$($name)_$($version)_build$build.aab"
Copy-Item $aab $copy -Force
$mb = [math]::Round((Get-Item $copy).Length / 1MB, 1)
Say "$name is ready and signed with your key." 'Green'
Remove-Item Env:IBT_KEY_PASS -ErrorAction SilentlyContinue

Say ''
Say 'DONE. Upload this to Play Console:' 'Green'
Say "  $copy  ($mb MB)" 'White'
