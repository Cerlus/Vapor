#!/bin/bash
# Rebuild Vapor.app and launch it (quits any running copy first).
set -euo pipefail
cd "$(dirname "$0")"
osascript -e 'quit app "Vapor"' 2>/dev/null || true
./build.sh
open build/Vapor.app
