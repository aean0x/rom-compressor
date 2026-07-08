#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
export ROM_COMPRESSOR_NONINTERACTIVE=1
if command -v nix >/dev/null 2>&1; then
  exec nix develop "$ROOT" --command pwsh -NoProfile -File "$ROOT/rom-compressor.ps1" "$@"
fi
exec pwsh -NoProfile -File "$ROOT/rom-compressor.ps1" "$@"