#!/bin/sh
# commit.sh <id> [<id>...]: commit and push each finished model folder with its result line
cd "$(dirname "$0")/../.." || exit 1
for id in "$@"; do
  git add art/tripo/$id art/tripo/RESULTS.md art/tripo/*.py art/tripo/*.sh art/tripo/README.md 2>/dev/null
  line=$(grep "^| $id |" art/tripo/RESULTS.md | tail -1)
  git commit -q -m "Tripo $id: $line

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" && echo "committed $id"
done
for i in 1 2 3 4; do git push -q origin claude/project-thread-wv4vt2 2>/dev/null && break; sleep $((i*5)); done
