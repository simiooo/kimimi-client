#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${GATEWAY_PROTOCOL_DIR:-$ROOT/../gateway/protocol}"
if [ ! -f "$SRC/openapi.yaml" ]; then
  echo "gateway protocol dir not found: $SRC (set GATEWAY_PROTOCOL_DIR)" >&2
  exit 1
fi
cp "$SRC/openapi.yaml" "$ROOT/contracts/openapi.yaml"
cp "$SRC/ws-protocol.schema.json" "$ROOT/contracts/ws-protocol.schema.json"
echo "synced contracts from $SRC"
