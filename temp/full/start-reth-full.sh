#!/usr/bin/env bash
set -euo pipefail

# ================== USER PATHS (from your message) ==================
REPO_DIR="/Users/yanniquendingwan/blockchain/blockchain-node-infra/reth"
CONFIG_FILE="$REPO_DIR/reth.toml"

# Hot DB on SSD (MacBook Pro internal SSD)
SSD_DIR="/Users/yanniquendingwan/Ethereum/data/reth"

# Ancients on large external HDD  (fixed missing leading slash)
HDD_ANCIENT="/Volumes/SeagateHDD1/reth-ancient"

# Logs
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/reth"

# ================== PREP ==================
mkdir -p "$SSD_DIR" "$HDD_ANCIENT" "$LOG_DIR"

# Raise file descriptor limits (best-effort)
ulimit -n 65535 || true

# Reduce macOS background IO overhead (best-effort)
if command -v mdutil >/dev/null 2>&1; then
  mdutil -i off "$SSD_DIR" >/dev/null 2>&1 || true
  mdutil -i off "$HDD_ANCIENT" >/dev/null 2>&1 || true
fi

# Keep the machine awake while running (best-effort, macOS only)
if command -v caffeinate >/dev/null 2>&1; then
  CAFFEINATE_PREFIX="caffeinate -dimsu"
else
  CAFFEINATE_PREFIX=""
fi

# Gracefully stop any running reth first
if pgrep -x reth >/dev/null; then
  echo "[i] Stopping existing reth..."
  pkill -TERM reth || true
  sleep 3
fi

echo "[i] Starting Reth FULL node (SSD hot DB + HDD ancients)…"
echo "[i] Datadir (hot): $SSD_DIR"
echo "[i] Ancients     : $HDD_ANCIENT"
echo "[i] Logs         : $LOG_DIR/reth.out"

# ================== START ==================
# Notes:
# - --full selects full/pruned mode (vs. archive).
# - --datadir / --datadir.ancient must be flags (they’re not reliably honored via TOML across builds).
# - Everything else is in reth.toml.

nohup $CAFFEINATE_PREFIX reth node \
  --full \
  --config "$CONFIG_FILE" \
  --datadir "$SSD_DIR" \
  --datadir.ancient "$HDD_ANCIENT" \
  > "$LOG_DIR/reth.out" 2>&1 &

PID=$!
echo "[i] reth pid: $PID"
echo "[i] Tail logs with: tail -f \"$LOG_DIR/reth.out\""
