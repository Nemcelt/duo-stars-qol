<#
  Builds dist\duo-stars-qol_<version>.zip for the Factorio mod portal: only
  what the game reads. A published version must never be rebuilt with other
  content.

  Usage: powershell -ExecutionPolicy Bypass -File tools\package.ps1
#>
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repo = Split-Path -Parent $PSScriptRoot
$info = Get-Content (Join-Path $repo "info.json") -Raw | ConvertFrom-Json
$folder = "$($info.name)_$($info.version)"
$dist = Join-Path $repo "dist"
New-Item -ItemType Directory -Force $dist | Out-Null

$files = @(Get-ChildItem $repo -File | Where-Object {
    $_.Extension -eq ".lua" -or $_.Name -in "info.json", "changelog.txt", "thumbnail.png", "LICENSE", "CREDITS.md" })
foreach ($name in "graphics", "lib", "locale", "migrations", "prototypes", "scripts", "sound") {
  $path = Join-Path $repo $name
  if (Test-Path $path) { $files += Get-ChildItem $path -Recurse -File | Where-Object { $_.Name -notin "Thumbs.db", "desktop.ini" } }
}

$zipPath = Join-Path $dist "$folder.zip"
Remove-Item $zipPath -ErrorAction SilentlyContinue
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($file in $files) {
    # "/" separators: Factorio rejects "\"
    $relative = $file.FullName.Substring($repo.Length + 1).Replace("\", "/")
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, "$folder/$relative") | Out-Null
  }
} finally { $zip.Dispose() }
Write-Host "Built $folder.zip ($($files.Count) files)"
