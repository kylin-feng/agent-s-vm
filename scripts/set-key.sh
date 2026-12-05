#!/usr/bin/env bash
# Read an API key from stdin and store it root-only. Never pass the key as an argument.
#   printf '%s' "$BAILIAN_API_KEY" | wsl -d <distro> -u root -e bash set-key.sh [path]
set -euo pipefail

TARGET="${1:-/root/.dashscope_key}"
umask 077
cat >"$TARGET"
chmod 600 "$TARGET"

BYTES="$(wc -c <"$TARGET" | tr -d ' ')"
if [[ "$BYTES" -lt 8 ]]; then
  echo "key too short ($BYTES bytes), not saved" >&2
  rm -f "$TARGET"
  exit 1
fi
echo "saved $TARGET ($BYTES bytes, mode 600)"