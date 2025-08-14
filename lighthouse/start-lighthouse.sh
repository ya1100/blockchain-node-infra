#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/Ethereum/lighthouse"
DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"   # SSD
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/lighthouse"
JWT_SECRET="/Users/yanniquendingwan/secrets/jwt.hex"
NETWORK="mainnet"
DEBUG_LEVEL="info"

mkdir -p "$DATA_DIR" "$LOG_DIR" "$(dirname "$JWT_SECRET")"

### Ensure JWT exists
if [ ! -s "$JWT_SECRET" ]; then
  echo "[i] Creating JWT at $JWT_SECRET"
  openssl rand -hex 32 | tr -d '\n' > "$JWT_SECRET"
  chmod 600 "$JWT_SECRET"
fi

### macOS niceties
ulimit -n 65535 || true
command -v mdutil >/dev/null 2>&1 && mdutil -i off "$DATA_DIR" >/dev/null 2>&1 || true
CAFFEINATE=""
if command -v caffeinate >/dev/null 2>&1; then CAFFEINATE="caffeinate -dimsu"; fi

LIGHTHOUSE_BIN="$HOME/.cargo/bin/lighthouse"

### Pull latest stable branch and build if missing
if [ ! -d "$REPO_DIR/.git" ]; then
  echo "[i] Cloning Lighthouse repository..."
  git clone https://github.com/sigp/lighthouse.git "$REPO_DIR"
fi

echo "[i] Updating Lighthouse to latest stable version..."
PREV_DIR="$PWD"
cd "$REPO_DIR/lighthouse"
git fetch origin
git checkout stable
git pull origin stable
#make  # optional: only uncomment if you want rebuild here
cd "$PREV_DIR"

### Stop Lighthouse if running
echo "[i] Stopping any running Lighthouse instance..."
pkill -f "lighthouse bn" || true
sleep 3

### Checkpoint URL
CHECKPOINT_URL="https://mainnet.checkpoint.sigp.io"

### Start Lighthouse beacon node
echo "[i] Starting Lighthouse beacon node with optimized settings..."
echo "[i]   network     : $NETWORK"
echo "[i]   datadir     : $DATA_DIR"
echo "[i]   jwt         : $JWT_SECRET"
echo "[i]   checkpoint  : $CHECKPOINT_URL"
echo "[i]   logs        : $LOG_DIR/lighthouse.out"

nohup $CAFFEINATE "$LIGHTHOUSE_BIN" bn \
  --network "$NETWORK" \
  --datadir "$DATA_DIR/$NETWORK" \
  --execution-endpoint http://localhost:8551 \
  --execution-jwt "$JWT_SECRET" \
  --checkpoint-sync-url "$CHECKPOINT_URL" \
  --prune-payloads true \
  --disable-deposit-contract-sync \
  --debug-level "$DEBUG_LEVEL" \
  > "$LOG_DIR/lighthouse.out" 2>&1 &

PID=$!
echo "[i] Lighthouse PID: $PID"
echo "[i] Tail logs with: tail -f \"$LOG_DIR/lighthouse.out\""
