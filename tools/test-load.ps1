<#
  Loads the QoL mod with Duo Stars in an isolated Factorio instance.

  Uses its own config, mods and write folders under
  %LOCALAPPDATA%\duo-stars-qol-test\<variant>, so it never touches your
  settings, mod list or saves, and the variants can run at the same time.
  Close Factorio first.

  1. Dumps the prototype data to .test\data-raw-dump-<variant>.json.
  2. Creates a map and runs it for 2400 ticks: the self-test mod
     (tools\selftest) makes characters walk between buildings.

  Usage: powershell -ExecutionPolicy Bypass -File tools\test-load.ps1 [-WithWaxo] [-Off] [-WithSqueak]
                                                                  [-Untick merge-chests] [-Difficulty extreme]
    -WithWaxo    also loads ..\wax-o
    -Off         unticks every option
    -Untick      unticks one option (its name without "duo-stars-qol-")
    -Difficulty  the Duo Stars difficulty
    -WithSqueak  also loads Squeak Through 2, copied from your own mods folder:
                 our option must then leave it the work
#>
param(
  [switch]$WithWaxo,
  [switch]$Off,
  [switch]$WithSqueak,
  [string]$Untick = "",
  [string]$Difficulty = "normal",
  [string]$FactorioExe = "C:\Program Files (x86)\Steam\steamapps\common\Factorio\bin\x64\factorio.exe"
)
$ErrorActionPreference = "Stop"

$startupOptions = @("duo-stars-qol-walk-between", "duo-stars-qol-merge-chests", "duo-stars-qol-adjustable-inserters", "duo-stars-qol-repair-turret", "duo-stars-qol-inventory-repair", "duo-stars-qol-long-reach", "duo-stars-qol-large-inventory")

$repo = Split-Path -Parent $PSScriptRoot
$projects = Split-Path -Parent $repo
$variant = $(if ($WithWaxo) { "waxo" } else { "duo" }) + $(if ($Off) { "-off" } else { "" }) + $(if ($WithSqueak) { "-squeak" } else { "" }) + $(if ($Untick) { "-no-$Untick" } else { "" }) + $(if ($Difficulty -ne "normal") { "-$Difficulty" } else { "" })
if ($Untick -and $startupOptions -notcontains "duo-stars-qol-$Untick") { throw "Unknown option: $Untick" }
$testRoot = Join-Path $env:LOCALAPPDATA "duo-stars-qol-test\$variant"
$modsDir = Join-Path $testRoot "mods"
$writeDir = Join-Path $testRoot "write-data"
$configPath = Join-Path $testRoot "config.ini"
$logPath = Join-Path $writeDir "factorio-current.log"
New-Item -ItemType Directory -Force $modsDir, $writeDir, (Join-Path $repo ".test") | Out-Null

# A junction needs no admin rights.
function Link([string]$Name, [string]$Target) {
  $link = Join-Path $modsDir $Name
  if ((Test-Path $link) -and ("$((Get-Item $link).Target)" -ne $Target)) { (Get-Item $link).Delete() }
  if (-not (Test-Path $link)) { New-Item -ItemType Junction -Path $link -Target $Target | Out-Null }
}
Link "duo-stars-qol" $repo
Link "duo-stars-qol-selftest" (Join-Path $repo "tools\selftest")
Link "duo-stars" (Join-Path $projects "duo-stars")
if ($WithWaxo) { Link "wax-o" (Join-Path $projects "wax-o") }

@"
[path]
read-data=__PATH__executable__/../../data
write-data=$($writeDir -replace '\\', '/')
"@ | Set-Content -Encoding ascii $configPath

$mods = @("base", "elevated-rails", "quality", "recycler", "space-age", "duo-stars", "duo-stars-qol", "duo-stars-qol-selftest")
if ($WithWaxo) { $mods += "wax-o" }
if ($WithSqueak) {
  Copy-Item (Join-Path $env:APPDATA "Factorio\mods\squeak-through-2_*.zip") $modsDir
  $mods += "squeak-through-2"
}
@{ mods = @($mods | ForEach-Object { @{ name = $_; enabled = $true } }) } | ConvertTo-Json -Depth 3 |
  Set-Content -Encoding ascii (Join-Path $modsDir "mod-list.json")

# mod-settings.dat is a binary "property tree"; settings left out keep their default.
function Write-Settings([string]$Path, [string[]]$Unticked, [string]$Difficulty) {
  $bytes = New-Object System.Collections.Generic.List[byte]
  function Add-UInt32([int]$v) { $bytes.AddRange([BitConverter]::GetBytes([uint32]$v)) }
  function Add-String([string]$s) {
    if ($s -eq "") { $bytes.Add(1); return }
    $data = [Text.Encoding]::UTF8.GetBytes($s)
    $bytes.Add(0); $bytes.Add([byte]$data.Length); $bytes.AddRange($data)
  }
  function Add-Dictionary([int]$count) { $bytes.Add(5); $bytes.Add(0); Add-UInt32 $count }
  2, 1, 24, 0 | ForEach-Object { $bytes.AddRange([BitConverter]::GetBytes([uint16]$_)) }  # game version
  $bytes.Add(0)
  Add-Dictionary 3
  Add-String "startup"; Add-Dictionary ($Unticked.Count + 1)
  foreach ($name in $Unticked) {
    Add-String $name; Add-Dictionary 1; Add-String "value"
    $bytes.Add(1); $bytes.Add(0); $bytes.Add(0)
  }
  Add-String "duo-stars-difficulty"; Add-Dictionary 1; Add-String "value"
  $bytes.Add(3); $bytes.Add(0); Add-String $Difficulty
  Add-String "runtime-global"; Add-Dictionary 0
  Add-String "runtime-per-user"; Add-Dictionary 0
  [IO.File]::WriteAllBytes($Path, $bytes.ToArray())
}
$settingsPath = Join-Path $modsDir "mod-settings.dat"
Remove-Item $settingsPath -ErrorAction SilentlyContinue
$unticked = @(if ($Off) { $startupOptions } elseif ($Untick) { "duo-stars-qol-$Untick" })
if ($unticked.Count -or $Difficulty -ne "normal") { Write-Settings $settingsPath $unticked $Difficulty }

function Invoke-Factorio([string[]]$FactorioArgs, [string]$Step) {
  $allArgs = @("--config", "`"$configPath`"", "--mod-directory", "`"$modsDir`"") + $FactorioArgs
  $process = Start-Process -FilePath $FactorioExe -ArgumentList $allArgs -Wait -PassThru -WindowStyle Hidden
  $errors = Select-String -Path $logPath -Pattern "Error|Failed to load mods" -ErrorAction SilentlyContinue
  if ($process.ExitCode -ne 0 -or $errors) {
    Write-Host "FAILED ($variant): $Step (exit code $($process.ExitCode))" -ForegroundColor Red
    $errors | ForEach-Object { Write-Host $_.Line }
    Write-Host "Full log: $logPath"
    exit 1
  }
  Write-Host "OK ($variant): $Step" -ForegroundColor Green
}

Invoke-Factorio @("--dump-data") "data stage (dump-data)"
Copy-Item (Join-Path $writeDir "script-output\data-raw-dump.json") (Join-Path $repo ".test\data-raw-dump-$variant.json") -Force

if ($WithSqueak) {
  if (Select-String -Path $logPath -Pattern "walking between buildings is left to squeak-through-2" -Quiet) {
    Write-Host "OK ($variant): left to Squeak Through 2" -ForegroundColor Green
    exit 0
  }
  Write-Host "FAILED ($variant): our option still acts" -ForegroundColor Red
  exit 1
}

# Headless runs do not load images: check that the files exist.
$missing = foreach ($mod in "duo-stars-qol", "duo-stars") {
  Select-String -Path (Join-Path $repo ".test\data-raw-dump-$variant.json") -Pattern "__${mod}__/([^`"]+)" -AllMatches |
    ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique |
    Where-Object { -not (Test-Path (Join-Path (Join-Path $projects $mod) $_)) }
}
if ($missing) {
  Write-Host "FAILED ($variant): $(@($missing).Count) files missing, first: $(@($missing)[0])" -ForegroundColor Red
  exit 1
}
Write-Host "OK ($variant): every mod file exists" -ForegroundColor Green

$names = python (Join-Path $PSScriptRoot "check-locale.py") $variant
if ($LASTEXITCODE -ne 0) {
  $names | ForEach-Object { Write-Host "  $_" }
  Write-Host "FAILED ($variant): names missing" -ForegroundColor Red
  exit 1
}
Write-Host "OK ($variant): every name exists in English and French" -ForegroundColor Green

$map = Join-Path $testRoot "test-map.zip"
$reportPath = Join-Path $writeDir "script-output\duo-stars-qol-selftest.txt"
Remove-Item $reportPath -ErrorAction SilentlyContinue
Invoke-Factorio @("--create", "`"$map`"", "--map-gen-seed", "123456") "control stage (new map)"
Invoke-Factorio @("--benchmark", "`"$map`"", "--benchmark-ticks", "2400", "--disable-audio") "runtime (2400 ticks)"

$report = Get-Content $reportPath -ErrorAction SilentlyContinue
if (-not $report) { Write-Host "FAILED ($variant): self-test report missing" -ForegroundColor Red; exit 1 }
$report | ForEach-Object { Write-Host "  $_" }
if ($report | Where-Object { $_ -like "FAIL*" }) { Write-Host "FAILED ($variant): self-test" -ForegroundColor Red; exit 1 }
Write-Host "All checks passed ($variant)" -ForegroundColor Green
