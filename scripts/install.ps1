# One-shot installer for Agent-S VM. Run from PowerShell:
#   powershell -ExecutionPolicy Bypass -File install.ps1
#   powershell -ExecutionPolicy Bypass -File install.ps1 -AgentSPath C:\path\to\Agent-S
param(
  [string]$Distro = "Ubuntu-22.04",
  [string]$AgentSPath = "",
  [switch]$SkipSelfTest
)

$ErrorActionPreference = "Stop"

function Fail([string]$msg) {
  Write-Host $msg -ForegroundColor Red
  exit 1
}

function To-WslPath([string]$p) {
  (& wsl -d $Distro -e wslpath -a $p).Trim()
}

# 1. WSL and the distro
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
  Fail "没找到 WSL。先在管理员 PowerShell 里运行: wsl --install -d $Distro ，重启后再来。"
}
# Probe the distro directly: `wsl -l -q` speaks UTF-16 and its NUL bytes make
# substring matching unreliable in PowerShell 5.1.
& wsl -d $Distro -e true 2>$null
if ($LASTEXITCODE -ne 0) {
  Fail "没找到 WSL 发行版 $Distro。运行: wsl --install -d $Distro"
}

# 2. Agent-S source (clone on Windows if absent)
if (-not $AgentSPath) { $AgentSPath = Join-Path $HOME "Agent-S" }
if (-not (Test-Path (Join-Path $AgentSPath "gui_agents"))) {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Fail "需要 Git for Windows 才能自动克隆 Agent-S；或者手动下载，然后用 -AgentSPath 指定目录。"
  }
  Write-Host "克隆 Agent-S 到 $AgentSPath ..." -ForegroundColor Cyan
  & git clone --depth 1 https://github.com/simular-ai/Agent-S $AgentSPath
  if ($LASTEXITCODE -ne 0) {
    Fail "克隆失败。检查网络，或手动克隆后用 -AgentSPath 指定。"
  }
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillDir = Split-Path -Parent $scriptDir
$wslSkill = To-WslPath $skillDir
$wslAgentS = To-WslPath $AgentSPath

# 3. Install the WSL side (apt packages, venv, deps, shims)
Write-Host "安装 WSL 依赖（首次约 1GB，几分钟）..." -ForegroundColor Cyan
& wsl -d $Distro -u root -e bash "$wslSkill/scripts/setup.sh" $wslAgentS
if ($LASTEXITCODE -ne 0) { Fail "setup.sh 失败，看上面的输出。" }

# 4. API key (stored root-only, never as a command-line argument)
& wsl -d $Distro -u root -e test -f /root/.dashscope_key
$hasKey = ($LASTEXITCODE -eq 0)
if (-not $hasKey) {
  Write-Host ""
  Write-Host "需要一个能看图的模型 API key（默认阿里云百炼 DashScope）。" -ForegroundColor Cyan
  $sec = Read-Host "粘贴百炼 API Key（不回显，直接回车跳过）" -AsSecureString
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
  if ($plain -and $plain.Length -ge 8) {
    $plain | & wsl -d $Distro -u root -e bash "$wslSkill/scripts/set-key.sh"
    if ($LASTEXITCODE -ne 0) { Fail "保存 key 失败。" }
    $hasKey = $true
  } else {
    Write-Host "跳过。之后可用 set-key.sh 补上。" -ForegroundColor Yellow
  }
  $plain = $null
}

# 5. Self test (one real task on the virtual desktop)
if (-not $SkipSelfTest -and $hasKey) {
  Write-Host ""
  Write-Host "自检：在虚拟桌面输入一行字（约 20 秒，消耗少量 API 额度）..." -ForegroundColor Cyan
  $out = Join-Path $HOME ("agent-s-vm-selftest-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $scriptDir "run.ps1") -Task "Type exactly: hello from Agent-S into the terminal window" -Out $out -TimeoutSec 180
  Write-Host "自检截图: $out\after.png" -ForegroundColor Green
}

Write-Host ""
Write-Host "完成。日常用法:" -ForegroundColor Green
Write-Host "  powershell -File `"$skillDir\run.ps1`" -Task `"你的任务`" -Out `"$HOME\agent-runs\demo`""
Write-Host "详细说明: $skillDir\README.md"