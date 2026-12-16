#!/usr/bin/env bash
# Downloads the Cairo font (SIL Open Font License) used by the app for Arabic and Latin text.
# Run once from mobile/ before building:  bash tool/fetch_fonts.sh
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p assets/fonts
if [ -s assets/fonts/Cairo.ttf ]; then
  echo "Cairo already present"
  exit 0
fi
curl -fsSL -o assets/fonts/Cairo.ttf "https://github.com/google/fonts/raw/main/ofl/cairo/Cairo%5Bslnt,wght%5D.ttf"
curl -fsSL -o assets/fonts/OFL.txt "https://github.com/google/fonts/raw/main/ofl/cairo/OFL.txt"
ls -l assets/fonts
