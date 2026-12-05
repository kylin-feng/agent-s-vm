#!/usr/bin/env bash
# Install the WSL side of agent-s-vm. Run as root inside WSL.
#   setup.sh <path-to-Agent-S-repo-in-WSL>
set -euo pipefail

SRC="${1:-${AGENT_S_SRC:-}}"
REPO="${AGENT_S_REPO:-/root/agent-s-repo}"
VENV="${AGENT_S_VENV:-/root/agent-s-venv}"
PIP_INDEX="${PIP_INDEX_URL:-}"

if [[ -z "$SRC" ]]; then
  echo "usage: setup.sh <path-to-Agent-S-repo-in-WSL>" >&2
  exit 2
fi
if [[ ! -d "$SRC/gui_agents" ]]; then
  echo "not an Agent-S checkout: $SRC" >&2
  exit 2
fi
if [[ "$(id -u)" -ne 0 ]]; then
  echo "run as root: wsl -d <distro> -u root -e bash $0 ..." >&2
  exit 2
fi

export DEBIAN_FRONTEND=noninteractive
echo "== apt packages"
apt-get update -qq
apt-get install -y -qq \
  xvfb openbox xterm scrot x11-utils xdotool xclip xsel \
  python3-venv python3-pip python3-xlib python3-tk tesseract-ocr >/dev/null

# Headless environments have no GNOME/dconf. pyautogui still executes
# `dconf read ...` on X11 to detect a swapped mouse, and crashes if the binary
# is missing (or worse, resolves to a same-named Windows directory on /mnt/c).
# A tiny shim is more reliable than dconf-cli, which needs a session bus.
printf '#!/bin/sh\necho false\n' >/usr/local/bin/dconf
chmod 755 /usr/local/bin/dconf

# Agent-S pops a modal "Task Completed" dialog through zenity when it finishes.
# On a headless display that either errors or blocks until someone clicks OK,
# so answer it instantly.
printf '#!/bin/sh\nexit 0\n' >/usr/local/bin/zenity
chmod 755 /usr/local/bin/zenity

echo "== copy repo to $REPO"
rm -rf "$REPO"
mkdir -p "$REPO"
tar -C "$SRC" \
  --exclude=.venv --exclude=.git --exclude=logs --exclude=__pycache__ \
  -cf - . | tar -C "$REPO" -xf -

echo "== venv $VENV"
rm -rf "$VENV"
python3 -m venv "$VENV"
"$VENV/bin/pip" install -q -U pip ${PIP_INDEX:+--index-url "$PIP_INDEX"}

echo "== install gui-agents (no heavy paddle deps)"
"$VENV/bin/pip" install -q --no-deps -e "$REPO" ${PIP_INDEX:+--index-url "$PIP_INDEX"}

echo "== runtime deps"
"$VENV/bin/pip" install -q ${PIP_INDEX:+--index-url "$PIP_INDEX"} \
  numpy pandas openai anthropic fastapi uvicorn together websockets tiktoken \
  selenium toml pytesseract google-genai backoff pillow pyautogui pyperclip \
  python-xlib pyscreeze pymsgbox pytweening mouseinfo pyrect psutil

echo "== self check"
"$VENV/bin/python" - <<'PY'
import gui_agents  # noqa: F401
import pyautogui  # noqa: F401
print("gui_agents + pyautogui OK")
PY

echo "DONE"
echo "next: printf '%s' \"\$BAILIAN_API_KEY\" | wsl -d <distro> -u root -e bash $(dirname "$0")/set-key.sh"