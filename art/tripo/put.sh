#!/bin/sh
# PUT one image to a Tripo upload grant: put.sh <file> <upload_url> <owner_id>   (prints the HTTP status)
f="$1"; url="$2"; owner="$3"
ct=image/png; case "$f" in *.jpg|*.jpeg) ct=image/jpeg;; *.webp) ct=image/webp;; esac
curl -s -o /dev/null -w "%{http_code}\n" -X PUT --upload-file "$f" -H "Content-Type: $ct" -H "If-None-Match: *" \
  -H "X-Amz-Meta-Owner-User-Id: $owner" "$url"
