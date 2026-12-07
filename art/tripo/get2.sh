#!/bin/sh
# get2.sh <id> <file> <what> <task> <model> <url>: download a Tripo account-2 GLB into art/tripo/<id>/<file> and log it
curl -s -o "$1/$2" "$6" || exit 1
echo "- $(date '+%Y-%m-%d %H:%M') $3, account: tripo2 (Studio/MCP, owner 13257193), task $4 model $5 -> $2" >> "$1/log.md"
echo "$1/$2 $(stat -c %s "$1/$2")"
