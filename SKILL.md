---
name: agent-s-vm
description: 在 Windows 上把 Agent-S（simular-ai/Agent-S）电脑操作智能体跑进 WSL 的无头 X 虚拟桌面（Xvfb），用 API 模型看屏幕、点鼠标、打字，全程不占用用户真实桌面的鼠标键盘。当用户说「让 AI 操作电脑但别抢我的鼠标」「后台跑一个 GUI agent」「在虚拟桌面/沙盒里跑 computer-use」「不打断我工作的情况下自动点软件」「隔离环境测试电脑操作智能体」，或要在 Windows 上安全演示、验证 GUI 自动化时使用。触发词：虚拟桌面、无头、不抢鼠标、GUI agent、computer use、Agent-S、Xvfb、后台操作电脑。
---

# Agent-S 虚拟桌面（不抢鼠标的电脑操作智能体）

把 Agent-S 跑在 WSL 里的无头 X 桌面（Xvfb）上。agent 的截图、点击、输入全部发生在虚拟显示里，Windows 真实桌面的鼠标键盘完全不受影响。模型走 API，不需要下载本地模型。

## 什么时候用

- 用户想让 AI 操作电脑，但不想被打断、不想鼠标被抢。
- 要在后台跑 GUI 自动化任务，同时自己继续用电脑。
- 要演示或测试 computer-use agent，但不想让它碰真实桌面。
- 需要截图证据证明任务确实执行了。

什么时候**不要**用：

- 任务必须在用户真实桌面的已登录应用里完成（如企业微信、网银）。虚拟桌面是干净环境，没有用户的登录态。
- 只是网页自动化。用浏览器 agent 或 CDP 方案更轻。
- 机器没有 WSL2 或没有可用的视觉模型 API。

## 原理

```
Windows 桌面（不动）
  └─ WSL2 (Ubuntu)
       └─ Xvfb :97  1920x1080   ← agent 看到和操作的"屏幕"
            ├─ openbox       窗口管理
            ├─ xterm          默认目标应用
            └─ Agent-S (gui_agents.s3.cli_app)
                 ├─ 主模型：qwen3.5-omni-plus（看截图、规划、生成动作代码）
                 └─ 定位模型：qwen3-vl-plus（把"某个按钮"变成坐标）
```

Agent-S 的 CLI 用 pyautogui 发键鼠事件。只要 DISPLAY 指向 Xvfb，事件就落在虚拟桌面，不会进 Windows 输入队列。

## 前置条件

- Windows 10/11 + WSL2，装有一个 Ubuntu 发行版（默认 `Ubuntu-22.04`）。
- 一份 Agent-S 源码（`setup.sh`/`install.ps1` 会自动克隆，也可手动 `git clone https://github.com/simular-ai/Agent-S`）。
- 一个能看图的模型 API。默认用阿里云百炼（DashScope）兼容端点：
  - `BAILIAN_API_KEY`（百炼控制台创建）
  - 主模型 `qwen3.5-omni-plus`，定位模型 `qwen3-vl-plus`
- 首次 setup 需要 root 权限装 apt 包，磁盘约 1GB，网络能到 PyPI 镜像。

## 安装

给新机器或朋友用，一键完成（检查 WSL、克隆 Agent-S、装依赖、提示存 key、可选自检）：

```powershell
powershell -ExecutionPolicy Bypass -File "<SKILL>\scripts\install.ps1"
```

已有源码时加 `-AgentSPath "D:\code\Agent-S"`；不想跑自检加 `-SkipSelfTest`。

只装 WSL 侧（已有源码，或想手动控制克隆位置）：

```bash
wsl -d Ubuntu-22.04 -u root -e bash "<SKILL_WSL>/scripts/setup.sh" ["<AGENT_S_REPO_WSL>"]
```

不传路径会把 Agent-S 克隆到 `/root/Agent-S`。脚本会装 xvfb/openbox/xterm/scrot/xclip/tesseract；复制源码到 `/root/agent-s-repo`；建 venv `/root/agent-s-venv`；装最小依赖（不装 paddle/paddleocr）；放置 dconf/zenity 垫片；最后导入自检。重复执行是安全的，会重建副本和 venv。

## 配置 API key

不要用命令行参数传 key（会出现在进程列表里）。用 stdin 写进 600 权限的文件：

```bash
printf '%s' "$BAILIAN_API_KEY" | wsl -d Ubuntu-22.04 -u root -e bash "<SKILL_WSL>/scripts/set-key.sh"
```

默认读到 `/root/.dashscope_key`。也可以用 `--api-key-file` 指定别的文件。

## 运行

Windows PowerShell（最省事）：

```powershell
powershell -ExecutionPolicy Bypass -File "<SKILL>\scripts\run.ps1" `
  -Task "Type exactly: hello from Agent-S into the terminal window"
```

带中文任务、指定输出目录：

```powershell
powershell -ExecutionPolicy Bypass -File "<SKILL>\scripts\run.ps1" `
  -Task "在终端里输入 hello，然后停下" `
  -Out "C:\Users\you\agent-runs\demo1" `
  -KeepDisplay
```

PowerShell 脚本会先把任务写成 UTF-8 临时文件，避免中文和引号在多层命令行里被吃掉。

直接在 WSL 里跑：

```bash
bash scripts/run.sh --task "Type exactly: hello from Agent-S" --out /mnt/c/Users/you/agent-runs/demo1
```

## 参数

| 参数 | 默认 | 说明 |
|---|---|---|
| `--task` | 必填 | 任务描述。涉及打字时用英文最稳（pyautogui.write 只支持 ASCII；中文走剪贴板，需要 xclip，已装） |
| `--task-file` | - | 任务文本文件（UTF-8），优先于 `--task` |
| `--app` | `xterm` | 启动的目标应用；`none` 表示不预开 |
| `--display` | `:97` | X 显示号，避开 WSLg 的 `:0` |
| `--size` | `1920x1080` | 虚拟屏幕分辨率，grounding 宽高自动跟着它 |
| `--out` | `/root/agent-s-runs/<时间戳>` | 产物目录；传 `/mnt/c/...` 就能直接在 Windows 看 |
| `--provider` | `qwen` | 主模型提供方：`qwen`/`openai`/`deepseek`/`vllm`/`open_router` |
| `--model` | `qwen3.5-omni-plus` | 主模型，必须能看图 |
| `--model-url` | 空 | 自定义 OpenAI 兼容端点；`qwen` 默认走 DashScope |
| `--ground-provider` | `qwen` | 定位模型提供方 |
| `--ground-url` | DashScope 兼容端点 | 定位模型端点 |
| `--ground-model` | `qwen3-vl-plus` | 定位模型 |
| `--api-key-file` | `/root/.dashscope_key` | key 文件，同时导出为 `QWEN_API_KEY` 和 `OPENAI_API_KEY` |
| `--timeout` | `600` | agent 最长运行秒数 |
| `--keep-display` | 关 | 跑完保留 Xvfb，方便人工接着看/调试 |

## 产物与判定

输出目录里有：

- `before.png` / `after.png`：执行前后整屏截图。**这是判定依据**。
- `agent.log`：模型规划、反思、实际执行的 Python 动作。
- `screen_diff` 行：`SCREEN_CHANGED True/False`，判断画面是否有任何变化。
- `xvfb.log` / `openbox.log` / `app.log`。

注意：Agent-S CLI 跑完 15 步就退出，**退出码永远是 0**，它不是任务成功信号。必须看 `after.png` 和 `agent.log` 里最后的 `done/fail`。只看日志不够，模型会误报完成。

## 模型配置

默认 DashScope。换端点时保证主模型和定位模型都能看图：

| 提供方 | `--provider` | 说明 |
|---|---|---|
| 阿里百炼 | `qwen` | 默认，`QWEN_API_KEY` |
| OpenAI 兼容 | `openai` | 配 `--model-url`，读 `OPENAI_API_KEY` |
| vLLM 自建 | `vllm` | `VLLM_ENDPOINT_URL` |
| OpenRouter | `open_router` | `OPENROUTER_API_KEY` |
| DeepSeek | `deepseek` | 只有文本模型，**不能**做截图任务，别用 |

定位模型决定点击精度。用通用 VLM 当定位模型时，坐标会偏，复杂界面优先换 UI-TARS-1.5-7B 之类的专用 grounding 模型（`--ground-provider vllm` + 端点）。

## 排障

遇到黑屏、Wayland 报错、进程被会话带走、temperature 400、坐标偏移，读 `references/troubleshooting.md`。模型选择和坐标约定读 `references/models.md`。

## 安全

- 虚拟桌面与真实桌面隔离，但**不是网络隔离**：截图会发给模型提供方。敏感内容先遮。
- 不要开 `--enable_local_env`，那会让模型在 WSL 里执行任意代码。
- agent 只活在本次运行的 Xvfb 里，脚本结束默认连 Xvfb 一起关掉。