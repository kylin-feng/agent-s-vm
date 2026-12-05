#!/usr/bin/env bash
# Run Agent-S on a headless X display inside WSL. Nothing touches the Windows desktop.
#   run.sh --task "..." [options]
set -euo pipefail

TASK=""; TASK_FILE=""; APP="xterm"; DISPLAY_NUM=":97"; SIZE="1920x1080"; OUT=""
PROVIDER="qwen"; MODEL="qwen3.5-omni-plus"; MODEL_URL=""
GROUND_PROVIDER="qwen"; GROUND_URL="https://dashscope.aliyuncs.com/compatible-mode/v1"
GROUND_MODEL="qwen3-vl-plus"; API_KEY_FILE="/root/.dashscope_key"
TIMEOUT=600; KEEP_DISPLAY=0
VENV="${AGENT_S_VENV:-/root/agent-s-venv}"

usage() {
  cat <<'EOF'
run.sh --task "..." [--task-file f] [--app xterm|none|<cmd>]
       [--display :97] [--size 1920x1080] [--out DIR] [--timeout 600]
       [--provider qwen] [--model qwen3.5-omni-plus] [--model-url URL]
       [--ground-provider qwen] [--ground-url URL] [--ground-model qwen3-vl-plus]
       [--api-key-file /root/.dashscope_key] [--keep-display]
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --task) TASK="$2"; shift 2;;
    --task-file) TASK_FILE="$2"; shift 2;;
    --app) APP="$2"; shift 2;;
    --display) DISPLAY_NUM="$2"; shift 2;;
    --size) SIZE="$2"; shift 2;;
    --out) OUT="$2"; shift 2;;
    --provider) PROVIDER="$2"; shift 2;;
    --model) MODEL="$2"; shift 2;;
    --model-url) MODEL_URL="$2"; shift 2;;
    --ground-provider) GROUND_PROVIDER="$2"; shift 2;;
    --ground-url) GROUND_URL="$2"; shift 2;;
    --ground-model) GROUND_MODEL="$2"; shift 2;;
    --api-key-file) API_KEY_FILE="$2"; shift 2;;
    --timeout) TIMEOUT="$2"; shift 2;;
    --keep-display) KEEP_DISPLAY=1; shift;;
    -h|--help) usage; exit 0;;
    *) echo "unknown argument: $1" >&2; usage; exit 2;;
  esac
done

if [[ -n "$TASK_FILE" ]]; then
  [[ -f "$TASK_FILE" ]] || { echo "task file not found: $TASK_FILE" >&2; exit 2; }
  TASK="$(cat "$TASK_FILE")"
fi
[[ -n "$TASK" ]] || { echo "missing --task or --task-file" >&2; exit 2; }

OUT="${OUT:-/root/agent-s-runs/$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$OUT"
W="${SIZE%x*}"; H="${SIZE#*x}"

# Keep Windows executables out of the Linux agent's PATH. WSL appends the Windows
# PATH to /mnt/c/..., and a same-named directory there makes pyautogui's dconf
# probe fail with PermissionError.
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# X11, not Wayland: pyscreeze refuses scrot when a Wayland session is detected.
export XDG_SESSION_TYPE=x11
unset WAYLAND_DISPLAY WAYLAND_SOCKET 2>/dev/null || true
export DISPLAY="$DISPLAY_NUM"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/runtime-root}"
mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"

# API key never goes on the command line.
if [[ -f "$API_KEY_FILE" ]]; then
  KEY="$(cat "$API_KEY_FILE")"
  export QWEN_API_KEY="$KEY"
  export OPENAI_API_KEY="$KEY"
elif [[ -z "${QWEN_API_KEY:-}" && -z "${OPENAI_API_KEY:-}" ]]; then
  echo "no API key: create $API_KEY_FILE via set-key.sh, or export QWEN_API_KEY" >&2
  exit 2
fi

STARTED_XVFB=0; STARTED_WM=0; XPID=""; WM=""; APPPID=""

cleanup() {
  [[ -n "$APPPID" ]] && kill "$APPPID" 2>/dev/null || true
  [[ "$KEEP_DISPLAY" -eq 0 && -n "$WM" ]] && kill "$WM" 2>/dev/null || true
  if [[ "$KEEP_DISPLAY" -eq 0 && "$STARTED_XVFB" -eq 1 && -n "$XPID" ]]; then
    kill "$XPID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if ! xdpyinfo -display "$DISPLAY_NUM" >/dev/null 2>&1; then
  rm -f "/tmp/.X${DISPLAY_NUM#:}-lock"
  Xvfb "$DISPLAY_NUM" -screen 0 "${SIZE}x24" -noreset >"$OUT/xvfb.log" 2>&1 &
  XPID=$!; STARTED_XVFB=1
  for _ in $(seq 1 50); do
    xdpyinfo -display "$DISPLAY_NUM" >/dev/null 2>&1 && break
    sleep 0.1
  done
  xdpyinfo -display "$DISPLAY_NUM" >/dev/null 2>&1 || { echo "Xvfb failed, see $OUT/xvfb.log" >&2; exit 1; }
else
  echo "reusing existing display $DISPLAY_NUM"
fi

if ! pgrep -x openbox >/dev/null 2>&1; then
  openbox >"$OUT/openbox.log" 2>&1 & WM=$!; STARTED_WM=1
  sleep 0.5
fi

if [[ "$APP" != "none" ]]; then
  case "$APP" in
    xterm) ( cd /root && exec xterm -geometry 100x30+80+80 ) >"$OUT/app.log" 2>&1 & APPPID=$!;;
    *) ( cd /root && exec "$APP" ) >"$OUT/app.log" 2>&1 & APPPID=$!;;
  esac
  for _ in $(seq 1 30); do
    xdotool search --onlyvisible --class XTerm >/dev/null 2>&1 && break
    sleep 0.1
  done
  if [[ "$APP" == "xterm" ]]; then
    xdotool search --onlyvisible --class XTerm 2>/dev/null | tail -1 | xargs -r -n1 xdotool windowactivate 2>/dev/null || true
  fi
  sleep 1
fi

snap() { "$VENV/bin/python" - "$1" <<'PY'
import sys
import pyautogui
pyautogui.screenshot().save(sys.argv[1])
PY
}

snap "$OUT/before.png"

ARGS=(--provider "$PROVIDER" --model "$MODEL" --model_temperature 0.0
      --ground_provider "$GROUND_PROVIDER" --ground_url "$GROUND_URL"
      --ground_model "$GROUND_MODEL"
      --grounding_width "$W" --grounding_height "$H"
      --task "$TASK")
[[ -n "$MODEL_URL" ]] && ARGS+=(--model_url "$MODEL_URL")

echo "== agent: $MODEL / grounder: $GROUND_MODEL / display: $DISPLAY_NUM ($SIZE)"
cd "$OUT"
set +e
timeout "$TIMEOUT" "$VENV/bin/python" -u -m gui_agents.s3.cli_app "${ARGS[@]}" 2>&1 | tee "$OUT/agent.log"
RC=${PIPESTATUS[0]}
set -e
echo "== agent exit: $RC (0 does NOT mean success; inspect after.png)"

snap "$OUT/after.png"

"$VENV/bin/python" - "$OUT/before.png" "$OUT/after.png" <<'PY'
import sys
from PIL import Image, ImageChops
a = Image.open(sys.argv[1]).convert("RGB")
b = Image.open(sys.argv[2]).convert("RGB")
diff = ImageChops.difference(a, b).convert("L").point(lambda x: 255 if x > 8 else 0)
total = diff.size[0] * diff.size[1]
changed = diff.histogram()[255]
print("SCREEN_CHANGED", changed > 0, "pixels", changed, "ratio", round(changed / total, 6))
PY

echo "OUT=$OUT"
echo "artifacts: before.png after.png agent.log"