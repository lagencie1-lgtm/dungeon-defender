#!/bin/sh
# queue.sh: for every folder with tripo.glb: renders (pipeline.py post) where missing, then the blind judge where the
# result is missing (Codex usage limit: renders stay, the judge is retried on the next run). Commits each model.
cd "$(dirname "$0")/../.." || exit 1
for g in art/tripo/*/tripo.glb; do
  d=$(dirname $g); id=$(basename $d)
  [ -f $d/.busy ] && continue
  touch $d/.busy
  if [ ! -f $d/tripo_renders.json ]; then
    python art/tripo/pipeline.py post $id $g tripo 2>&1 | grep -E "^post|^renders|LIMIT|rror" | tail -2 | sed "s/^/$id: /"
  elif [ ! -f $d/tripo_result.json ]; then
    python art/tripo/pipeline.py judge $id tripo 2>&1 | grep -E "^post|LIMIT|rror" | tail -2 | sed "s/^/$id: /"
  fi
  rm -f $d/.busy
  git add $d >/dev/null 2>&1
  if [ -f $d/tripo_result.json ]; then sh art/tripo/commit.sh $id; else git commit -q -m "Tripo $id: model and renders (judge pending)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" 2>/dev/null; fi
done
git push -q origin claude/project-thread-wv4vt2 2>/dev/null
echo "queue pass done"
