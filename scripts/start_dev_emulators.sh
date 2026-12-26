#!/usr/bin/env bash
set -euo pipefail

echo "Firebase emulators are no longer used by the active app. Starting the local API instead."
exec "$(dirname "${BASH_SOURCE[0]}")/start_local_api.sh"
