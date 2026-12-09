#!/bin/sh
# skin_tripo.sh <account: tripo2|tripo> <Theme> <tower>...: builds each skin's model from its four views
# (skins/<Theme>/<tower>/views/*.jpg) with Tripo HD v3.5 (same settings as the towers: 4 views, face_limit 20000,
# texture detailed, pbr off) through a claude -p subprocess that holds that account's MCP tools, and downloads
# skins/<Theme>/<tower>/tripo.glb. Prints NO_CREDITS and stops when the account is out of credits.
cd "$(dirname "$0")" || exit 1
acc=$1; theme=$2; shift 2
owner=13257193; [ "$acc" = tripo ] && owner=2814749767166771
for t in "$@"; do
  d=skins/$theme/$t
  [ -f "$d/tripo.glb" ] && { echo "$t kept"; continue; }
  out=$(ACC=$acc claude -p "Use ONLY the $acc MCP tools (mcp__${acc}__*). Never print upload URLs, grants or object keys.
1. For each view in front, left, back, right: get the byte size with: sh put2.sh --size $d/views/<view>.jpg ; call mcp__${acc}__tripo_create_image_upload_grant (image/jpeg, that size); then upload with: sh put2.sh $d/views/<view>.jpg '<upload_url>' $owner image/jpeg  (must print 200).
2. Call mcp__${acc}__tripo_multiview_to_model with family hd, model_version v3.5-20261108, texture true, texture_quality detailed, pbr false, face_limit 20000, the four object_keys, idempotency_key skin-$theme-$t-${SKIN_V:-v1}.
3. If any call reports insufficient credits / balance, reply exactly NO_CREDITS and stop.
4. Poll mcp__${acc}__tripo_get_model_task (sleep 20 between polls) until success; then mcp__${acc}__tripo_get_model_asset for the model and download its model_url with: sh get2.sh $d tripo.glb 'skin $theme Tripo hd v3.5' <task_id> <model_id> '<model_url>'
5. Reply with one line: DONE <task_id> <model_id>, or FAILED <reason>." \
    --allowedTools "mcp__${acc}__tripo_create_image_upload_grant,mcp__${acc}__tripo_multiview_to_model,mcp__${acc}__tripo_get_model_task,mcp__${acc}__tripo_get_model_asset,Bash(sh put2.sh:*),Bash(sh get2.sh:*),Bash(sleep:*)" < /dev/null 2>&1 | tail -3)
  echo "$t: $out"
  case "$out" in *NO_CREDITS*) echo NO_CREDITS; exit 3;; esac
done
