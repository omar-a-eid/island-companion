#!/bin/zsh
# Builds the app, puts it in /Applications (or the folder you name) and opens it.
set -euo pipefail
cd "${0:A:h}"
FOLDER="${1:-/Applications}"
[[ -d "$FOLDER" && -w "$FOLDER" ]] || { echo "Can't write to $FOLDER. Try: ./install.sh ~/Applications"; exit 1; }
./build.sh
pkill -x IslandCompanion || true
rm -rf "$FOLDER/Island Companion.app"
ditto "dist/Island Companion.app" "$FOLDER/Island Companion.app"
open "$FOLDER/Island Companion.app"
echo "Installed. Point at the notch to begin; settings are in the menu bar icon."
