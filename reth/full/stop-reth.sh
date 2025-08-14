#!/usr/bin/env bash
set -euo pipefail
if pgrep -x reth >/dev/null; then
  echo "[i] Stopping reth…"
  pkill -TERM reth || true
  exit 0
else
  echo "[i] No reth process found."
fi
