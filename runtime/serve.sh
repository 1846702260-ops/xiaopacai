#!/usr/bin/env bash
# Start the upstream process on loopback, separate from the Flutter client.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
if [[ ! -f nanoMuse/pyproject.toml ]]; then
  git submodule update --init -- nanoMuse
fi
base="${PACAI_RUNTIME_DIR:-$HOME/.local/share/pacai-runtime}"
mkdir -p "$base/workspace" "$base/data"
export NANOMUSE_WORKSPACE="$base/workspace" NANOMUSE_DATA_DIR="$base/data"
export NANOMUSE_CONFIG="$base/config.toml"
if [[ ! -f "$NANOMUSE_CONFIG" ]]; then
  cp nanoMuse/config/config.example.toml "$NANOMUSE_CONFIG"
fi
revision=$(git -C nanoMuse rev-parse HEAD)
if [[ ! -x "$base/venv/bin/nanomuse" || "$(cat "$base/revision" 2>/dev/null || true)" != "$revision" ]]; then
  python3 -m venv "$base/venv"
  "$base/venv/bin/python" -m pip install ./nanoMuse
  printf '%s\n' "$revision" > "$base/revision"
fi
if [[ "${1:-}" == check ]]; then
  cd ..
  PATH="$base/venv/bin:$PATH" python3 tool/check_runtime.py
  exit
fi
: "${NANOMUSE_SERVER_TOKEN:?Set a private NANOMUSE_SERVER_TOKEN before serving}"
cd "$base"
exec "$base/venv/bin/nanomuse" serve --host 127.0.0.1 --port "${PACAI_PORT:-8787}" --no-qr
