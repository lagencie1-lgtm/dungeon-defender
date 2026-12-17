#!/bin/sh
# Take a Tripo model built from a gear sheet: sheet_take.sh <Set> <piece> <download_url>
# Moves the piece's older files to <piece>/_v1 (kept), downloads tripo.glb, uses the front view as hero.png.
d="$(dirname "$0")/sets/$1/$2"
mkdir -p "$d/_v1"
for f in "$d"/*; do case "$f" in */_v1|*/view_*.png) ;; *) mv "$f" "$d/_v1/";; esac; done
curl -s -o "$d/tripo.glb" "$3"
cp "$d/view_front.png" "$d/hero.png"
ls -la "$d/tripo.glb" | awk '{print $5, $NF}'
