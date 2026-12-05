# agent-s-vm

**给 AI 一台看不见的电脑。** 把 [Agent-S](https://github.com/simular-ai/Agent-S)（开源 computer-use 智能体）跑进 WSL 的无头虚拟桌面，让它看屏幕、点鼠标、打字，而你的 Windows 鼠标键盘完全不受影响。

模型走 API，不下载本地模型；整个虚拟电脑由脚本开关，跑完不留进程。

![架构](docs/architecture.png)

![运行前后](docs/before-after.png)

上图是真实运行记录：agent 在虚拟桌面里把 `hello from Agent-S` 输入 xterm；同一时刻 Windows 鼠标坐标运行前后都是 `(1009, 1051)`，没动。

---

## 这是什么

Agent-S 是一个开源的电脑操作智能体：给它一句自然语言任务，它截屏、识别界面、点击、输入，把任务做完。官方 CLI 直接用 `pyautogui` 操作当前桌面——你一边工作，它一边抢鼠标。

这个项目做的事很简单：在 WSL 里开一个 **Xvfb 无头 X 屏幕**，把 `DISPLAY` 指过去。agent 的截图、点击、打字全部落在虚拟屏幕里，Windows 输入队列收不到任何事件。真实桌面该干嘛干嘛。

## 适合 / 不适合

| 适合 | 不适合 |
|---|---|
| 演示、录屏、评测 computer-use agent | 必须操作你真实桌面已登录的应用（微信、网银、公司系统） |
| 在后台跑无登录态的 GUI 自动化 | 需要 GPU 加速的图形程序 |
| 给 agent 一个干净、可重置的实验环境 | 只是网页自动化（用浏览器 agent / CDP 更轻） |
| 不想被打断，同时让 AI 干活 | 机器没有 WSL2 或没有可用的视觉模型 API |

虚拟桌面是干净环境：没有你的账号、没有你装的软件。这是隔离的优点，也是它的边界。

## 原理

```
Windows 真实桌面（不动）
  └─ WSL2 Ubuntu
       └─ Xvfb :97 1920x1080          ← agent 看到的"屏幕"
            ├─ openbox               窗口管理
            ├─ xterm                 默认目标应用
            └─ Agent-S S3
                 ├─ 主模型 qwen3.5-omni-plus   看截图、规划、生成动作代码
                 └─ 定位模型 qwen3-vl-plus     把"某个按钮"变成坐标
```

- Agent-S 每步截一张虚拟屏幕，发给主模型规划下一步，生成一段 Python 动作代码。
- 代码里的 `pyautogui.click/type` 由定位模型给出的坐标驱动，事件落在 Xvfb。
- 脚本结束默认连 Xvfb 一起关掉，虚拟电脑"关机"。

## 环境要求

| 项 | 要求 |
|---|---|
| 系统 | Windows 10/11 |
| 虚拟化 | WSL2 + 一个 Ubuntu 发行版（默认 `Ubuntu-22.04`） |
| 源码 | Agent-S（一键脚本会自动克隆） |
| Git | Git for Windows（自动克隆需要；也可手动下载 ZIP 后用 `-AgentSPath` 指定） |
| 模型 | 一个能看图的 API，默认阿里云百炼（DashScope） |
| 磁盘 | 首次约 1GB（apt 包 + venv） |
| 网络 | 能访问 GitHub、PyPI（或配镜像）、模型 API |

## 安装

### 方式一：一键（推荐）

```powershell
git clone https://github.com/kylin-feng/agent-s-vm
cd agent-s-vm
powershell -ExecutionPolicy Bypass -File scripts\install.ps1
```

脚本会依次做：

1. 检查 WSL 和 `Ubuntu-22.04`；
2. 没有 Agent-S 就克隆到 `%USERPROFILE%\Agent-S`；
3. 在 WSL 里装 xvfb/openbox/xterm/scrot 等包，建独立 venv，装最小依赖（不装 paddle 全家桶）；
4. 提示你粘贴百炼 API Key（不回显），存成 `/root/.dashscope_key`（600 权限）；
5. 跑一次自检任务，把截图存到 `%USERPROFILE%\agent-s-vm-selftest-*`。

已有 Agent-S 源码就指定路径，跳过克隆：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -AgentSPath "D:\code\Agent-S"
```

### 方式二：手动

```bash
# WSL 内，root
wsl -d Ubuntu-22.04 -u root -e bash "/mnt/c/path/to/agent-s-vm/scripts/setup.sh"
```

`setup.sh` 不带参数会自动克隆 Agent-S 到 `/root/Agent-S`；也可以传一个已有源码路径。

### 方式三：还没装 WSL

管理员 PowerShell：

```powershell
wsl --install -d Ubuntu-22.04
```

重启后设置 Linux 用户名密码，再回到方式一。

## 配置 API Key

一键安装会提示输入。手动方式：

```bash
printf '%s' "$BAILIAN_API_KEY" | wsl -d Ubuntu-22.04 -u root -e bash "/mnt/c/path/to/agent-s-vm/scripts/set-key.sh"
```

key 只写进 `/root/.dashscope_key`（mode 600），脚本运行时导出为 `QWEN_API_KEY` / `OPENAI_API_KEY`，**不会出现在命令行和日志里**。

## 运行

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run.ps1 `
  -Task "Type exactly: hello from Agent-S into the terminal window" `
  -Out "$HOME\agent-runs\demo1"
```

指定别的模型 / 保留虚拟屏幕：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run.ps1 `
  -Task "打开终端，输入 hello" `
  -Model qwen3.5-omni-plus `
  -GroundModel qwen3-vl-plus `
  -Out "$HOME\agent-runs\demo2" `
  -KeepDisplay
```

直接在 WSL 里跑：

```bash
bash scripts/run.sh --task "Type exactly: hello from Agent-S" --out /mnt/c/Users/you/agent-runs/demo
```

### 参数

| 参数 | 默认 | 说明 |
|---|---|---|
| `-Task` | 必填 | 任务描述。打字类任务用英文最稳；中文走剪贴板（已装 xclip） |
| `-App` | `xterm` | 预开的目标应用；`none` 不预开 |
| `-Out` | WSL 时间戳目录 | 产物目录，建议放 Windows 路径 |
| `-Model` | `qwen3.5-omni-plus` | 主模型，必须能看图 |
| `-GroundModel` | `qwen3-vl-plus` | 定位模型 |
| `-Provider` | `qwen` | `qwen`/`openai`/`vllm`/`open_router` |
| `-TimeoutSec` | `600` | 最长运行秒数 |
| `-KeepDisplay` | 关 | 跑完保留虚拟屏幕 |

完整参数和换端点方式见 [SKILL.md](SKILL.md) 与 [references/models.md](references/models.md)。

## 产物

每次运行输出到 `-Out` 目录：

| 文件 | 内容 |
|---|---|
| `before.png` / `after.png` | 执行前后整屏截图，**唯一可靠的成败依据** |
| `agent.log` | 规划、反思、实际执行的 Python 代码 |
| `SCREEN_CHANGED` | 前后像素差，`True` 表示画面确实变了 |
| `xvfb.log` / `openbox.log` / `app.log` | 显示与目标应用的日志 |

> Agent-S CLI 跑完 15 步就退出，**退出码永远是 0**。不要拿退出码当成功信号，看 `after.png`。

## 常见问题

| 现象 | 原因 / 处理 |
|---|---|
| `'temperature' must be Float` | DashScope 拒绝 null 温度；脚本已固定 `--model_temperature 0.0` |
| 截图全黑、xterm 闪退 | Xvfb 默认在最后一个客户端断开时重置；脚本用 `-noreset` 并保持单会话 |
| `Your computer uses the Wayland...` | WSLg 的环境变量骗过了 pyscreeze；脚本强制 X11 |
| `Permission denied: 'dconf'` | WSL 把 Windows PATH 带进来，撞上同名目录；脚本收敛 PATH 并放 dconf 垫片 |
| 模型说完成了但屏幕没变 | 看 `after.png` 和 `SCREEN_CHANGED`，模型会盲目乐观 |
| 输入少了空格 | 模型给的动作参数丢空格，换更强的主模型 |
| 点击位置偏 | 定位模型精度问题，换专用 grounding 模型（UI-TARS-1.5-7B） |

更多见 [references/troubleshooting.md](references/troubleshooting.md)。

## 安全与隐私

- 虚拟桌面与真实桌面隔离，但**网络不隔离**：截图会发给模型提供方。敏感内容先遮。
- 不要开 `--enable_local_env`，那会让模型在 WSL 里执行任意代码。
- key 只存在 root-only 文件里，不进命令行、不进仓库。
- 脚本结束默认关掉 Xvfb；`-KeepDisplay` 才会保留，用完记得手动清理。

## 卸载

```bash
wsl -d Ubuntu-22.04 -u root -e bash -c "rm -rf /root/agent-s-repo /root/agent-s-venv /root/agent-s-runs /root/.dashscope_key"
```

apt 包和 `/root/Agent-S` 按需删除；不卸载也不影响系统。

## 目录结构

```
agent-s-vm/
├── SKILL.md                  # 给 AI agent 的说明书（触发条件、参数、判定标准）
├── README.md                 # 本文件
├── scripts/
│   ├── install.ps1           # 一键安装（Windows）
│   ├── run.ps1               # 运行任务（Windows）
│   ├── setup.sh              # WSL 侧安装
│   ├── set-key.sh            # 保存 API key
│   └── run.sh                # WSL 侧运行（单会话启动 Xvfb + agent）
├── references/
│   ├── models.md             # 模型组合、坐标约定、成本
│   └── troubleshooting.md    # 踩坑记录
└── docs/                     # 架构图、运行截图、生成脚本
```

## 实测环境

Windows 11 26H2 · WSL2 Ubuntu 22.04 · Python 3.10 · Agent-S 0.3.2（S3）
主模型 `qwen3.5-omni-plus`，定位模型 `qwen3-vl-plus`，百炼 DashScope 兼容端点。
任务「在 xterm 输入 hello from Agent-S」：2 步完成，`SCREEN_CHANGED True`，Windows 鼠标坐标不变。

## 分享给朋友

可以直接复制这段：

> 给 AI 装一台看不见的电脑：它在你电脑的虚拟桌面里点鼠标、打字，你的鼠标键盘完全不受影响。模型走 API，装完就能用。
> https://github.com/kylin-feng/agent-s-vm

## 许可

MIT。基于 [simular-ai/Agent-S](https://github.com/simular-ai/Agent-S)（Apache-2.0），不修改其源码，只负责隔离运行与配置。