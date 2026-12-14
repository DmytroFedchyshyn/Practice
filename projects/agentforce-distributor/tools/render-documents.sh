#!/usr/bin/env bash
# Prints the invented reference documents in data/documents/src/*.html to PDF with headless Google Chrome (D-60).
#   tools/render-documents.sh
set -euo pipefail
cd "$(dirname "$0")/../data/documents"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
for f in src/*.html; do
    "$CHROME" --headless=new --disable-gpu --no-pdf-header-footer --print-to-pdf="$PWD/$(basename "$f" .html).pdf" "file://$PWD/$f" >/dev/null 2>&1
done
ls -1 *.pdf
