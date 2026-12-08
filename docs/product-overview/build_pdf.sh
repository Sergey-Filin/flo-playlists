#!/usr/bin/env bash
# Renders overview.html to ../FLO_Playlists_Product_Overview.pdf with headless Chrome.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
profile="$(mktemp -d)"
"$chrome" --headless=new --disable-gpu --no-pdf-header-footer \
  --user-data-dir="$profile" \
  --print-to-pdf="$here/../FLO_Playlists_Product_Overview.pdf" \
  "file://$here/overview.html"
rm -rf "$profile"
