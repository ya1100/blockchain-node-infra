#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/Ethereum/lighthouse"
DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"   # SSD (we'll nest by network)
#DATA_DIR="/Volumes/SamsungSSD990PRO/Ethereum/lighthouse-sepolia"    # SSD (external SDD, SamsungSSD990PRO)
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
echo $LIGHTHOUSE_BIN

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