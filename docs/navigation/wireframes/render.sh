#!/bin/bash
# render.sh [page ...]  -> wireframes/png/<page>.png (1320×1080 @2x). No args = every board.
cd "$(dirname "$0")"
CH="$HOME/.hermes/tools/chromium-1248/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
mkdir -p png
PAGES=${@:-p0 p1 p2 p3 p4 p5}
for P in $PAGES; do
  OUT="$PWD/png/$P.png"
  timeout 60 "$CH" --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="${TMPDIR:-/tmp}/chr-nav" \
    --force-device-scale-factor=2 --window-size=1320,1080 --virtual-time-budget=1500 \
    --screenshot="$OUT" "file://$PWD/wireframes.html#$P" >/dev/null 2>&1
  echo "$OUT"
done
