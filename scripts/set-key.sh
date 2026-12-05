#!/usr/bin/env bash
# Read an API key from stdin and store it root-only. Never pass the key as an argument.
# Trailing newlines are stripped, so piping from PowerShell is safe.
#   printf '%s' "$BAILIAN_API_KEY" | wsl -d <distro> -u root -e bash set-key.sh [path]
set -euo pipefail

TARGET="${1:-/root/.dashscope_key}"
KEY="$(cat)"
if [[ "${#KEY}" -lt 8 ]]; then
  echo "key too short (${#KEY} chars), not saved" >&2
  exit 1
fi

umask 077
printf '%s' "$KEY" >"$TARGET"
chmod 600 "$TARGET"
echo "saved $TARGET (${#KEY} chars, mode 600)"