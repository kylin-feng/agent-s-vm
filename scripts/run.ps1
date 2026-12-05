# Windows wrapper around scripts/run.sh.
# The task is written to a UTF-8 temp file so Chinese text and quotes survive
# the Windows -> WSL -> bash -> python layers untouched.
param(
  [Parameter(Mandatory = $true)][string]$Task,
  [string]$App = "xterm",
  [string]$Out = "",
  [string]$Model = "qwen3.5-omni-plus",
  [string]$GroundModel = "qwen3-vl-plus",
  [string]$Provider = "qwen",
  [string]$Distro = "Ubuntu-22.04",
  [int]$TimeoutSec = 600,
  [switch]$KeepDisplay
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillDir = Split-Path -Parent $scriptDir

function To-WslPath([string]$p) {
  (& wsl -d $Distro -e wslpath -a $p).Trim()
}

$wslSkill = To-WslPath $skillDir
$tmp = Join-Path $env:TEMP ("agent-s-task-" + [guid]::NewGuid().ToString("N") + ".txt")
[System.IO.File]::WriteAllText($tmp, $Task, [System.Text.UTF8Encoding]::new($false))
$wslTask = To-WslPath $tmp

$argsList = @(
  "--task-file", $wslTask,
  "--app", $App,
  "--provider", $Provider,
  "--model", $Model,
  "--ground-model", $GroundModel,
  "--timeout", "$TimeoutSec"
)
if ($Out) {
  New-Item -ItemType Directory -Force -Path $Out | Out-Null
  $argsList += @("--out", (To-WslPath $Out))
}
if ($KeepDisplay) { $argsList += "--keep-display" }

try {
  & wsl -d $Distro -u root -e bash -lc 'exec "$0" "$@"' "$wslSkill/scripts/run.sh" @argsList
  $code = $LASTEXITCODE
} finally {
  Remove-Item $tmp -ErrorAction SilentlyContinue
}
if ($code -ne 0) { Write-Host "agent-s-vm exited with $code" -ForegroundColor Yellow }
exit $code