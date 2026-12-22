#!/bin/zsh
# For development: builds the app and opens it from dist/.
set -euo pipefail
cd "${0:A:h}"
./build.sh
pkill -x IslandCompanion || true
open "dist/Island Companion.app"
