#!/bin/sh
# fetch_post.sh <id> <task_id> <model_id> <signed model_url>: download Tripo's GLB, log the ids, run pipeline.py post
cd "$(dirname "$0")/../.." || exit 1
id=$1; curl -s -o art/tripo/$id/tripo.glb "$4" || exit 1
printf -- "- %s Tripo hd v3.5 task %s model %s\n" "$(date '+%Y-%m-%d %H:%M')" "$2" "$3" >> art/tripo/$id/log.md
python art/tripo/pipeline.py post $id art/tripo/$id/tripo.glb tripo 2>&1 | grep -E "^post|LIMIT|rror" | tail -3
