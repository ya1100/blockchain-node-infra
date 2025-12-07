#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/Ethereum/lighthouse"
DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"   # SSD
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/lighthouse"
JWT_SECRET="/Users/yanniquendingwan/secrets/jwt.hex"
NETWORK="mainnet"
DEBUG_LEVEL="info"

# Explicit mainnet ports (document defaults)
HTTP_ADDR="127.0.0.1"; HTTP_PORT="5052"
P2P_PORT="9000"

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

### Pull latest stable branch and update
#if [ ! -d "$REPO_DIR/.git" ]; then
#  echo "[i] Cloning Lighthouse repository..."
#  git clone https://github.com/sigp/lighthouse.git "$REPO_DIR"
#fi

echo "[i] Updating Lighthouse to latest stable version..."
PREV_DIR="$PWD"
cd "$REPO_DIR"
git fetch origin
git checkout stable
git pull --ff-only origin stable
cd "$PREV_DIR"

### Stop only mainnet BN (avoid killing Sepolia)
echo "[i] Stopping any running Lighthouse BN for $NETWORK …"
pkill -f "lighthouse bn.*--network $NETWORK" || true
sleep 3

### Checkpoint URL
CHECKPOINT_URL="https://mainnet.checkpoint.sigp.io"

### Start Lighthouse beacon node
echo "[i] Starting Lighthouse beacon node (Mainnet)…"
echo "[i]   network     : $NETWORK"
echo "[i]   datadir     : $DATA_DIR/$NETWORK"
echo "[i]   jwt         : $JWT_SECRET"
echo "[i]   checkpoint  : $CHECKPOINT_URL"
echo "[i]   REST        : http://$HTTP_ADDR:$HTTP_PORT"
echo "[i]   P2P port    : $P2P_PORT"
echo "[i]   logs        : $LOG_DIR/lighthouse-$NETWORK.out"

nohup $CAFFEINATE "$LIGHTHOUSE_BIN" bn \
  --network "$NETWORK" \
  --datadir "$DATA_DIR/$NETWORK" \
  --execution-endpoint http://localhost:8551 \
  --execution-jwt "$JWT_SECRET" \
  --checkpoint-sync-url "$CHECKPOINT_URL" \
  --prune-payloads true \
  --disable-deposit-contract-sync \
  --debug-level "$DEBUG_LEVEL" \
  --http \
  --http-address "$HTTP_ADDR" \
  --http-port "$HTTP_PORT" \
  --port "$P2P_PORT" \
  > "$LOG_DIR/lighthouse-$NETWORK.out" 2>&1 &

PID=$!
echo "[i] Lighthouse ($NETWORK) PID: $PID"
echo "[i] Tail logs with: tail -f \"$LOG_DIR/lighthouse-$NETWORK.out\""
