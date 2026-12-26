#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v npm >/dev/null 2>&1; then
  echo "Error: npm is required to start the local API." >&2
  exit 1
fi

echo "Starting the local Neon-backed API. Configure DATABASE_URL and Neon Auth in .env.local."
exec npm run dev
