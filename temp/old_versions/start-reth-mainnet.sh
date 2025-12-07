#!/usr/bin/env bash
set -euo pipefail

### Paths (edit if needed)
REPO_DIR="/Users/yanniquendingwan/blockchain/blockchain-node-infra/reth"
PRUNE_CONFIG="$REPO_DIR/config/reth-mainnet.toml"

#SSD_DIR="/Users/yanniquendingwan/Ethereum/data/reth"         # hot DB on internal SSD
SSD_DIR="/Volumes/SamsungSSD990PRO/Ethereum/reth-mainnet"         # hot DB on external SSD
HDD_STATIC="/Volumes/SeagateHDD1/reth-static"                # immutable static files on HDD
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/reth"
JWT_SECRET="/Users/yanniquendingwan/secrets/jwt.hex"

HTTP_ADDR="127.0.0.1"; HTTP_PORT="8545"
WS_ADDR="127.0.0.1";   WS_PORT="8546"
AUTH_ADDR="127.0.0.1"; AUTH_PORT="8551"
P2P_PORT="30303"
CHAIN="mainnet"

mkdir -p "$SSD_DIR" "$HDD_STATIC" "$LOG_DIR" "$(dirname "$JWT_SECRET")"

### Ensure a JWT exists
if [ ! -s "$JWT_SECRET" ]; then
  echo "[i] Creating JWT at $JWT_SECRET"
  openssl rand -hex 32 | tr -d '\n' > "$JWT_SECRET"
  chmod 600 "$JWT_SECRET"
fi

### macOS niceties (best-effort)
ulimit -n 65535 || true
command -v mdutil >/dev/null 2>&1 && mdutil -i off "$SSD_DIR" >/dev/null 2>&1 || true
command -v mdutil >/dev/null 2>&1 && mdutil -i off "$HDD_STATIC" >/dev/null 2>&1 || true
CAFFEINATE=""; if command -v caffeinate >/dev/null 2>&1; then CAFFEINATE="caffeinate -dimsu"; fi

### Stop only existing MAINNET reth (don’t kill Sepolia)
EXIST_PID=$(pgrep -fl "reth .*--chain $CHAIN" | awk '{print $1}' || true)
if [ -n "${EXIST_PID:-}" ]; then
  echo "[i] Stopping existing reth ($CHAIN)…"
  kill -TERM "$EXIST_PID" || true
  sleep 3
fi

LOG_FILE="$LOG_DIR/reth-${CHAIN}.out"

echo "[i] Starting Reth FULL (pruned) on SSD with static files on HDD"
echo "[i]   datadir          : $SSD_DIR"
echo "[i]   static files     : $HDD_STATIC"
echo "[i]   logs             : $LOG_FILE"
echo "[i]   authrpc (Engine) : http://$AUTH_ADDR:$AUTH_PORT"
echo "[i]   http rpc         : http://$HTTP_ADDR:$HTTP_PORT"
echo "[i]   ws rpc           : ws://$WS_ADDR:$WS_PORT"

nohup $CAFFEINATE reth node \
  --full \
  --config "$PRUNE_CONFIG" \
  --chain "$CHAIN" \
  --datadir "$SSD_DIR" \
  --datadir.static-files "$HDD_STATIC" \
  --port "$P2P_PORT" \
  --authrpc.addr "$AUTH_ADDR" \
  --authrpc.port "$AUTH_PORT" \
  --authrpc.jwtsecret "$JWT_SECRET" \
  --http \
  --http.addr "$HTTP_ADDR" \
  --http.port "$HTTP_PORT" \
  --ws \
  --ws.addr "$WS_ADDR" \
  --ws.port "$WS_PORT" \
  --prune.receipts.pre-merge \
  --prune.bodies.pre-merge \
  > "$LOG_FILE" 2>&1 &

PID=$!
echo "[i] reth ($CHAIN) pid: $PID"
echo "[i] Tail logs with: tail -f \"$LOG_FILE\""
