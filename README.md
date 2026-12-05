# agent-s-vm

在 Windows 上把 [Agent-S](https://github.com/simular-ai/Agent-S)（开源 computer-use 智能体）跑进 WSL 的无头 X 虚拟桌面。它看虚拟屏幕、点虚拟鼠标、打虚拟键盘，**不占用你真实桌面的鼠标键盘**，模型走 API，不下载本地模型。

![demo](docs/demo.png)

上图：agent 在虚拟桌面里把 `hello from Agent-S` 输入 xterm，全程 Windows 鼠标没动。

## 为什么

Agent-S 的 CLI 直接用 pyautogui 操作当前桌面。你一边工作，它一边抢鼠标，没法用。
把 `DISPLAY` 指向 WSL 里的 Xvfb，所有输入事件就落在虚拟屏幕上；Windows 桌面完全不受影响。

## 架构

```
Windows 桌面（不动）
  └─ WSL2 Ubuntu
       └─ Xvfb :97 1920x1080        ← agent 的"屏幕"
            ├─ openbox
            ├─ xterm                 ← 默认目标应用
            └─ Agent-S S3
                 ├─ 主模型 qwen3.5-omni-plus（截图、规划、生成动作）
                 └─ 定位模型 qwen3-vl-plus（描述 → 坐标）
```

## 要求

- Windows 10/11 + WSL2 + Ubuntu 发行版
- 一份 Agent-S 源码：`git clone https://github.com/simular-ai/Agent-S`
- 一个能看图的模型 API。默认阿里云百炼：`BAILIAN_API_KEY`
- 首次安装约 1GB 磁盘

## 三步跑起来

```bash
# 1. 安装（WSL 内，root）
wsl -d Ubuntu-22.04 -u root -e bash "/mnt/c/path/to/agent-s-vm/scripts/setup.sh" "/mnt/c/path/to/Agent-S"

# 2. 存 API key（走 stdin，不进命令行）
printf '%s' "$BAILIAN_API_KEY" | wsl -d Ubuntu-22.04 -u root -e bash "/mnt/c/path/to/agent-s-vm/scripts/set-key.sh"
```

```powershell
# 3. 跑任务（PowerShell）
powershell -ExecutionPolicy Bypass -File "C:\path\to\agent-s-vm\scripts\run.ps1" `
  -Task "Type exactly: hello from Agent-S into the terminal window" `
  -Out "C:\Users\you\agent-runs\demo1"
```

## 产物

每次运行输出到 `-Out` 目录：

- `before.png` / `after.png`：执行前后截图，**唯一可靠的成败依据**
- `agent.log`：规划、反思、实际执行的代码
- `SCREEN_CHANGED True/False`：画面有没有变
- `xvfb.log` / `openbox.log` / `app.log`

Agent-S CLI 的退出码永远是 0，不要拿它当成功信号。

## 常用参数

```powershell
-Task "..."           任务（中文可以，脚本用 UTF-8 临时文件传）
-App xterm            目标应用；none 表示不预开
-Out C:\runs\demo     产物目录
-Model qwen3.5-omni-plus
-GroundModel qwen3-vl-plus
-Provider qwen
-KeepDisplay          跑完保留虚拟屏幕，方便接着看
-TimeoutSec 600
```

完整参数见 [SKILL.md](SKILL.md)，模型与坐标约定见 [references/models.md](references/models.md)，踩坑记录见 [references/troubleshooting.md](references/troubleshooting.md)。

## 边界

- 虚拟桌面是干净环境：没有你的登录态、没有装你的软件。适合演示、测试、跑无登录任务。
- 网络不隔离：截图会发给模型提供方。
- 别开 `--enable_local_env`，那会让模型在 WSL 里执行任意代码。
- 基于 simular-ai/Agent-S（Apache-2.0），不修改其源码，只负责隔离运行与配置。

## 已测试

Windows 11 26H2 + WSL2 Ubuntu 22.04 + Python 3.10
Agent-S 0.3.2（S3）+ DashScope qwen3.5-omni-plus / qwen3-vl-plus
任务「在 xterm 输入 hello from Agent-S」：2 步完成，运行前后 Windows 鼠标坐标不变。