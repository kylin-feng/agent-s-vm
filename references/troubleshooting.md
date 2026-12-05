# 排障

按出现频率排序，都是实际踩过的。

## 1. `'temperature' must be Float`（DashScope 400）

Agent-S 的 CLI 把 `--model_temperature` 的默认值 `None` 传给 OpenAI SDK，DashScope 拒绝 null。
修法：永远传 `--model_temperature 0.0`（`run.sh` 已经写死）。

## 2. 截图全黑 / xterm 一闪就没 / `KillClient on X server`

X 服务器默认在最后一个客户端断开时 reset，而且 WSL 会在发起命令的会话结束时带走同会话的后台进程。

- Xvfb 用 `-noreset`。
- 整个流程放在**同一个** `wsl -e bash -lc` 会话里跑（`run.ps1`/`run.sh` 就是这么做的），不要分多次 `wsl` 命令起后台进程。
- 想跨命令保留显示，用 `--keep-display`，并且由一个常驻会话托管 Xvfb。

## 2.5 结束时 `sh: 1: zenity: not found`

Agent-S 完成任务后想弹一个 zenity 对话框。无头环境里它要么报 not found，要么装上后**阻塞**等人点确定。
setup 在 `/usr/local/bin/zenity` 放了一个立即返回 0 的垫片，不用管这个报错。

## 3. `Your computer uses the Wayland window system. Scrot works on X11...`

WSLg 会设置 `WAYLAND_DISPLAY` / `XDG_SESSION_TYPE=wayland`，pyscreeze 据此拒绝 scrot。
`run.sh` 已做：`unset WAYLAND_DISPLAY WAYLAND_SOCKET`，`export XDG_SESSION_TYPE=x11`。

## 3.5 `PermissionError: [Errno 13] Permission denied: 'dconf'`

WSL 会把 Windows 的 PATH 追加进 Linux。`/mnt/c/...` 里若有一个同名目录 `dconf`，`subprocess.Popen(['dconf'])` 会命中目录并报 Permission denied，pyautogui 的点击直接崩。

两道保险：
- setup 在 `/usr/local/bin/dconf` 放一个输出 `false` 的垫片（无头环境没有 GNOME 设置，这个查询本来就没意义）；
- `run.sh` 把 agent 的 `PATH` 收敛为纯 Linux 路径，不继承 Windows 项。

不要用 `dconf-cli`：它依赖 session bus，在很多精简 WSL 源里也装不上。

## 4. `XDG_RUNTIME_DIR not set, defaulting to /tmp/runtime-root`

无害。`run.sh` 主动设置并 chmod 700。

## 5. 屏幕是黑的但进程都在

检查 `/tmp/.X97-lock` 残留；`run.sh` 在启动前会删掉对应锁文件。或者显示号被别的 X server 占用，换 `--display :98`。

## 6. 模型自己说 done，但屏幕上什么都没变

这是这类 agent 最常见的问题，不是脚本 bug。
判断标准只有一个：`after.png`。`agent.log` 里的 reflection 会盲目乐观。
`SCREEN_CHANGED False` 就是没做事，换模型或把任务拆小。

## 7. 输入的文字少了空格（`hellofromAgent-S`）

pyautogui.write 本身支持空格。实际是模型生成动作参数时把空格丢了。
用更强的模型（`qwen3.5-omni-plus` 优于 `qwen3-vl-plus` 做主模型），或任务里明确要求“exactly”。

## 8. 点击位置偏

定位模型决定坐标精度。通用 VLM 在密集界面上会偏几十像素。
换专用 grounding 模型（UI-TARS-1.5-7B），或者把界面放大、减少候选元素。

## 9. `wslpath: command not found` / 路径是 `/mnt/c/...` 还是 `C:\...`

`run.ps1` 用 `wslpath -a` 统一转换。手工调用时注意：WSL 内只用 `/mnt/c/...`。

## 10. setup 卡在 pip

国内网络给 pip 设镜像：`PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple`。
setup 会把这个变量透传给 pip。

## 11. 第一次 setup 后 `ModuleNotFoundError: gui_agents`

editable 安装指向 `/root/agent-s-repo`。如果你删了这个目录，重跑 setup。
另外确认用的是 `/root/agent-s-venv/bin/python`，不是系统 python。