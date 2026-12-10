#!/bin/sh
# gear_finish.sh <kind>...: the game-ready gear (live length, glow part) next to Tripo's kit: gear_<kind>/game/final.fbx
# plus its paint and a phone render final_phone360.png (see gear_finish.py)
cd "$(dirname "$0")/../.." || exit 1
B=$(python -c "import sys;sys.path.insert(0,'art/tripo');import pipeline;print(pipeline.BLENDER)")
for k in "$@"; do
  g=art/tripo/gear_$k/game
  "$B" -b -P art/tripo/gear_finish.py -- $g/tripo.fbx $g/final.fbx $k 2>&1 | grep -E "SCALE|GLOW|WHITE|MISSED|Error" | sed "s/^/$k: /"
  cp $g/tripo_paint.png $g/final_paint.png
  "$B" -b -P art/blender/phone_proxy.py -- "$PWD/$g/final.fbx" "$PWD/art/tripo/gear_$k/final_phone360.png" 360 >/dev/null 2>&1
done
