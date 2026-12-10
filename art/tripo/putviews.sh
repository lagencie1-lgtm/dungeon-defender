#!/bin/sh
# putviews.sh <id> <front_url> <left_url> <back_url> <right_url>: upload the 4 views to Tripo grants
cd "$(dirname "$0")" || exit 1
id=$1; shift
for v in front left back right; do sh put.sh $id/views/$v.jpg "$1" 2814749767166771; shift; done
