# Builds the signed app bundle (.aab) to upload to Google Play.
#
#   powershell -File tools/release/play.ps1 1.0.0
#
# Needs the permanent key in ~/repsi-keys (ADR-020). The build number comes from
# the version (1.2.3 -> 10203), so every upload needs a new version; it is
# always higher than the numbers of the GitHub releases, so Play can update them.
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d{1,2}\.\d{1,2}$')][string]$Version)
$ErrorActionPreference = 'Stop'

$root = Resolve-Path "$PSScriptRoot/../.."
$sha256 = 'F38AB9EEF4AD00E8077548030FADE2AE32926309A1992CB798A7E4B6BBBB45F8'
$p = $Version.Split('.') | ForEach-Object { [int]$_ }
$build = $p[0] * 10000 + $p[1] * 100 + $p[2]
if ($build -lt 10000) { throw 'Play versions start at 1.0.0.' }
if (-not (Test-Path "$HOME/repsi-keys/key.properties")) { throw 'The signing key is missing: ~/repsi-keys/key.properties (README, Releasing).' }

# Public client values only. The map key is optional (ADR-009).
$dev = Get-Content "$root/app/env/dev.json" -Raw | ConvertFrom-Json
$env_ = [ordered]@{
  FLAVOR                   = 'prod'
  APP_VERSION              = $Version
  DISTRIBUTION             = 'play'  # no self-update: Play forbids it
  SUPABASE_URL             = 'https://youvcfemqxqogycixded.supabase.co'
  SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_7125gSmYtfNeuBxzinWvqg_lTRZ5rno'
  MAP_TILES_KEY            = "$($dev.MAP_TILES_KEY)"
}
$envFile = "$root/app/env/play.json"
[IO.File]::WriteAllText($envFile, ($env_ | ConvertTo-Json))

Push-Location "$root/app"
try {
  flutter build appbundle --release "--dart-define-from-file=$envFile" --build-name $Version --build-number $build
  if ($LASTEXITCODE -ne 0) { throw 'The build failed.' }
} finally {
  Pop-Location
  Remove-Item $envFile
}

# The wrong key would lock the app to it at the first upload.
$aab = "$root/app/build/app/outputs/bundle/release/app-release.aab"
$cert = (keytool -printcert -jarfile $aab | Select-String 'SHA256:\s*([0-9A-F:]+)').Matches[0].Groups[1].Value -replace ':', ''
if ($cert -ne $sha256) { throw "Signed with the wrong key: $cert" }

New-Item -ItemType Directory -Force "$root/dist" | Out-Null
$out = "$root/dist/repsi-track-$Version-play.aab"
Copy-Item $aab $out -Force
Write-Host "Ready: $out (version $Version, build $build)"
