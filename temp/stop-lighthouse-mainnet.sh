#!/usr/bin/env bash
set -euo pipefail

if pgrep -f "lighthouse bn" >/dev/null; then
  echo "[i] Stopping Lighthouse beacon node…"
  pkill -TERM -f "lighthouse bn" || true
else
  echo "[i] No lighthouse process found."
fi
