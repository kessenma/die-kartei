#!/bin/bash
# render.sh [page ...] -> png/<page>.png (1320×1080 @2x). No args = every board.
# Builds wireframes.html from src.html + the nav wireframes' CSS first.
cd "$(dirname "$0")"
python3 - <<'EOF'
import re, pathlib
base = pathlib.Path.home() / "ws/die-kartei-nav-redesign/docs/navigation/wireframes/wireframes.html"
css = re.search(r"<style>(.*?)</style>", base.read_text(), re.S).group(1)
src = pathlib.Path("src.html").read_text()
pathlib.Path("wireframes.html").write_text(src.replace("/*BASECSS*/", css.strip()))
EOF
CH="$HOME/.hermes/tools/chromium-1248/chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
mkdir -p png
PAGES=${@:-g1 g2 g3 g4 g5 g6}
for P in $PAGES; do
  OUT="$PWD/png/$P.png"
  timeout 60 "$CH" --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="${TMPDIR:-/tmp}/chr-goals" \
    --force-device-scale-factor=2 --window-size=1320,1080 --virtual-time-budget=1500 \
    --screenshot="$OUT" "file://$PWD/wireframes.html#$P" >/dev/null 2>&1
  echo "$OUT"
done
