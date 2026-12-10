#!/bin/sh
# PUT a file to a Tripo upload grant: put2.sh <file> <upload_url> <owner_id> [content_type]  (prints the HTTP status only)
f="$1"; url="$2"; owner="$3"; ct="$4"
[ "$1" = --size ] && { stat -c %s "$2"; exit 0; }
[ -z "$ct" ] && { ct=image/png; case "$f" in *.jpg|*.jpeg) ct=image/jpeg;; *.webp) ct=image/webp;; *.glb|*.fbx|*.obj|*.stl) ct=application/octet-stream;; esac; }
curl -s -o /dev/null -w "%{http_code}\n" -X PUT --upload-file "$f" -H "Content-Type: $ct" -H "If-None-Match: *" \
  -H "X-Amz-Meta-Owner-User-Id: $owner" "$url"
