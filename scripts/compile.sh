#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! command -v solc >/dev/null 2>&1; then
  printf 'solc is required on PATH\n' >&2
  exit 1
fi

mkdir -p build
solc --bin --abi EventIndex.sol -o build --overwrite
printf 'wrote build artifacts\n'
