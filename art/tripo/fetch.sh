#!/bin/sh
# fetch.sh <id> <task_id> <model_id> <signed model_url>: download Tripo's GLB and log the ids (queue.sh reviews it)
cd "$(dirname "$0")" || exit 1
curl -s -o $1/tripo.glb "$4" && printf -- "- %s Tripo hd v3.5 task %s model %s\n" "$(date '+%Y-%m-%d %H:%M')" "$2" "$3" >> $1/log.md && echo "fetched $1 $(stat -c %s $1/tripo.glb)"
