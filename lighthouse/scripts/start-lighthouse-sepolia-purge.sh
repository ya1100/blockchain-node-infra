#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/Ethereum/lighthouse"
# HDD example (kept for reference): /Volumes/SeagateHDD1/lighthouse-sepolia
# DB should live on SSD for reliability + speed.
DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"   # SSD (we'll nest by network)
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/lighthouse"
JWT_SECRET="/Users/yanniquendingwan/secrets/jwt.hex"
NETWORK="sepolia"
DEBUG_LEVEL="info"

# Execution (Engine API) endpoint used by Lighthouse -> Reth (Sepolia)
# Override by exporting EXEC_ENDPOINT before running if needed.
EXEC_ENDPOINT="${EXEC_ENDPOINT:-http://localhost:18551}"

# Sepolia-specific ports to avoid mainnet collisions
HTTP_ADDR="127.0.0.1"; HTTP_PORT="15052"   # REST (mainnet uses 5052)
P2P_PORT="9010"                            # libp2p TCP/UDP + discv5
QUIC_PORT="9011"                           # QUIC UDP (mainnet commonly on 9001)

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

echo "[i] Updating Lighthouse to latest stable version..."
PREV_DIR="$PWD"
cd "$REPO_DIR"
git fetch origin
git checkout stable
git pull --ff-only origin stable
cd "$PREV_DIR"

### Stop only a running Sepolia BN (avoid killing mainnet BN)
echo "[i] Stopping any running Lighthouse BN for $NETWORK …"
pkill -f "lighthouse bn.*--network $NETWORK" || true
sleep 3

### --- Purge/Cleanup logic (runs before start) ---
# Control via env:
#   THRESHOLD_GB: purge if beacon dir > this size (default 20 GB)
#   FORCE_PURGE=true: force purge regardless of size
THRESHOLD_GB="${THRESHOLD_GB:-20}"
FORCE_PURGE="${FORCE_PURGE:-false}"

BEACON_DIR="$DATA_DIR/$NETWORK/beacon"
if [ -d "$BEACON_DIR" ]; then
  # Size in whole GB
  SIZE_GB="$(du -sk "$BEACON_DIR" | awk '{printf "%.0f", $1/1024/1024}')"
  echo "[i] Beacon dir: $BEACON_DIR — size: ${SIZE_GB} GB (threshold: ${THRESHOLD_GB} GB)"
  if [ "$FORCE_PURGE" = "true" ] || [ "${SIZE_GB:-0}" -gt "${THRESHOLD_GB:-20}" ]; then
    echo "[i] Purging beacon DB (checkpoint-sync will rebuild quickly)…"
    rm -rf "$BEACON_DIR"
    mkdir -p "$BEACON_DIR"
  fi
else
  # Ensure base exists for fresh checkpoint sync
  mkdir -p "$BEACON_DIR"
fi

### Checkpoint URL for Sepolia
CHECKPOINT_URL="https://checkpoint-sync.sepolia.ethpandaops.io"

### Start Lighthouse beacon node
LOG_FILE="$LOG_DIR/lighthouse-$NETWORK.out"
echo "[i] Starting Lighthouse beacon node (Sepolia)…"
echo "[i]   network     : $NETWORK"
echo "[i]   datadir     : $DATA_DIR/$NETWORK"
echo "[i]   exec EP     : $EXEC_ENDPOINT"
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

#FORCE_PURGE=true ./start-lighthouse-sepolia-purge.sh
#THRESHOLD_GB=12 ./start-lighthouse-sepolia-purge.sh
#./start-lighthouse-sepolia-purge.sh

#Can i have a bulletproof crontab scripts which i can schedule on my mac to run every 4 hours to check the size of my sephalia lighthouse and if it's more than 15G then we purge and restart. what do you think?