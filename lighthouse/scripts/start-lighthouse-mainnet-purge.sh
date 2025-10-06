#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/Ethereum/lighthouse"
#DATA_DIR="/Volumes/SeagateHDD1/lighthouse-mainnet"                 # old HDD path (kept for reference)
DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"        # SSD (we'll nest by network)
#DATA_DIR="/Volumes/SamsungSSD990PRO/Ethereum/lighthouse-mainnet"   # SSD (external SDD, SamsungSSD990PRO)
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/lighthouse"
JWT_SECRET="/Users/yanniquendingwan/secrets/jwt.hex"
NETWORK="mainnet"
DEBUG_LEVEL="info"

# Execution (Engine API) endpoint used by Lighthouse -> Reth (Mainnet)
EXEC_ENDPOINT="${EXEC_ENDPOINT:-http://localhost:8551}"

# Explicit mainnet ports (document defaults)
HTTP_ADDR="127.0.0.1"; HTTP_PORT="5052" # REST (mainnet uses 5052)
P2P_PORT="9000"                         # libp2p TCP/UDP + discv5
QUIC_PORT="9011"                        # QUIC UDP (mainnet commonly on 9001)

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

### --- Purge/Cleanup logic (runs before start) ---
# Control via env:
#   THRESHOLD_GB: purge if beacon dir > this size (default 50 GB)
#   FORCE_PURGE=true: force purge regardless of size
THRESHOLD_GB="${THRESHOLD_GB:-200}"
FORCE_PURGE="${FORCE_PURGE:-false}"

BEACON_DIR="$DATA_DIR/$NETWORK/beacon"
if [ -d "$BEACON_DIR" ]; then
  SIZE_GB="$(du -sk "$BEACON_DIR" | awk '{printf "%.0f", $1/1024/1024}')"  # size in whole GB
  echo "[i] Beacon dir: $BEACON_DIR — size: ${SIZE_GB} GB (threshold: ${THRESHOLD_GB} GB)"
  if [ "$FORCE_PURGE" = "true" ] || [ "${SIZE_GB:-0}" -gt "${THRESHOLD_GB:-50}" ]; then
    echo "[i] Purging beacon DB (checkpoint-sync will rebuild quickly)…"
    rm -rf "$BEACON_DIR"
    mkdir -p "$BEACON_DIR"
  fi
else
  mkdir -p "$BEACON_DIR"
fi

### Checkpoint URL
CHECKPOINT_URL="https://mainnet.checkpoint.sigp.io"

### Start Lighthouse beacon node
LOG_FILE="$LOG_DIR/lighthouse-$NETWORK.out"
echo "[i] Starting Lighthouse beacon node (Mainnet)…"
echo "[i]   network     : $NETWORK"
echo "[i]   datadir     : $DATA_DIR/$NETWORK"
echo "[i]   exec EP     : $EXEC_ENDPOINT"
echo "[i]   jwt         : $JWT_SECRET"
echo "[i]   checkpoint  : $CHECKPOINT_URL"
echo "[i]   REST        : http://$HTTP_ADDR:$HTTP_PORT"
echo "[i]   P2P TCP/UDP : $P2P_PORT   | QUIC UDP: $QUIC_PORT"
echo "[i]   logs        : $LOG_FILE"

nohup $CAFFEINATE "$LIGHTHOUSE_BIN" bn \
  --network "$NETWORK" \
  --datadir "$DATA_DIR/$NETWORK" \
  --execution-endpoint "$EXEC_ENDPOINT" \
  --execution-jwt "$JWT_SECRET" \
  --checkpoint-sync-url "$CHECKPOINT_URL" \
  --prune-payloads true \
  --disable-deposit-contract-sync \
  --debug-level "$DEBUG_LEVEL" \
  --http \
  --http-address "$HTTP_ADDR" \
  --http-port "$HTTP_PORT" \
  --port "$P2P_PORT" \
  --discovery-port "$P2P_PORT" \
  --quic-port "$QUIC_PORT" \
  > "$LOG_FILE" 2>&1 &

PID=$!
echo "[i] Lighthouse ($NETWORK) PID: $PID"
echo "[i] Tail logs with: tail -f \"$LOG_FILE\""

#FORCE_PURGE=true ./start-lighthouse-mainnet-purge.sh
#THRESHOLD_GB=12 ./start-lighthouse-mainnet-purge.sh
#./start-lighthouse-mainnet-purge.sh
