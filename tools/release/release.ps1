<#
  One-command release.  Usage (from anywhere in the repo):
      powershell -File tools/release/release.ps1 0.1.2
  Checks the tree is clean and on main, writes docs/releases/v0.1.2.md from the
  commit log if it doesn't exist yet, then pushes main and the tag. GitHub
  Actions builds every platform and attaches each file as soon as it is ready.
#>
param([Parameter(Mandatory = $true)][string]$Version)
$ErrorActionPreference = 'Stop'

$V = $Version.TrimStart('v'); $Tag = "v$V"
if ($V -notmatch '^\d+\.\d+\.\d+$') { throw "Version must look like 0.1.2" }
Set-Location (git rev-parse --show-toplevel)

if ((git branch --show-current) -ne 'main') { throw 'Switch to main first.' }
if (git status --porcelain) { throw 'Commit or stash your changes first.' }
git pull --ff-only --quiet
if (git tag -l $Tag) { throw "$Tag already exists." }

$notes = "docs/releases/$Tag.md"
if (-not (Test-Path $notes)) {
  $last = git tag -l 'v*' --sort=-v:refname | Select-Object -First 1
  $range = if ($last) { "$last..HEAD" } else { 'HEAD' }
  $changes = git log --no-merges --pretty='- %s' $range
  $body = @("**REPSI TRACK $Tag**", '', '### Changes') + $changes + @(
    '', 'Downloads: Android `.apk`, Windows `-setup.exe` / portable `.zip`, Linux `.tar.gz`,',
    'macOS `.zip` (unsigned), iOS `.ipa` (unsigned), web `.zip`. Checksums in `SHA256SUMS.txt`.')
  [IO.File]::WriteAllLines((Join-Path (Get-Location) $notes), $body)
  git add $notes
  git commit --quiet -m "Release notes for $Tag"
}

git tag -a $Tag -m "REPSI TRACK $Tag"
git push --quiet origin main
git push --quiet origin $Tag
Write-Host "Release $Tag started: https://github.com/repsi-technologies/repsi-track/actions"
Write-Host "Files appear at:     https://github.com/repsi-technologies/repsi-track/releases/tag/$Tag"
