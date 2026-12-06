#!/bin/sh
# queue.sh: reviews every folder that has tripo.glb but no tripo_result.json, one at a time, then commits it
cd "$(dirname "$0")/../.." || exit 1
while :; do
  next=""
  for g in art/tripo/*/tripo.glb; do d=$(dirname $g); [ -f $d/tripo_result.json ] || [ -f $d/.busy ] || { next=$(basename $d); break; }; done
  [ -z "$next" ] && break
  touch art/tripo/$next/.busy
  python art/tripo/pipeline.py post $next art/tripo/$next/tripo.glb tripo 2>&1 | grep -E "^post|LIMIT|rror" | tail -2
  rm -f art/tripo/$next/.busy
  [ -f art/tripo/$next/tripo_result.json ] && sh art/tripo/commit.sh $next || { echo "FAILED $next"; touch art/tripo/$next/tripo_result.failed; mv art/tripo/$next/tripo.glb art/tripo/$next/tripo_failed.glb; }
done
echo "queue empty"
