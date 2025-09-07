#!/usr/bin/env bash
set -euo pipefail
: "${BASE:?}"; : "${AUTHZ:?}"

miss=0 ok=0
curl -sS "$BASE/previews/committed?limit=500&offset=0" -H "$AUTHZ" \
| jq -r '.items // [] | .[].preview_id' \
| while read -r pid; do
  [ -z "$pid" ] && continue
  id="${pid#prev_}"
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/post_${id}.jpg")
  if [ "$code" = "200" ]; then
    printf "[keep] %s (post ok)\n" "$pid"
    ((ok++))||true
  else
    printf "[commit] %s ... " "$pid"
    curl -sS -X POST "$BASE/previews/commit" \
      -H "$AUTHZ" -H 'Content-Type: application/json' \
      -d '{"preview_id":"'"$pid"'"}' >/dev/null || true
    # ξανατσεκ
    code2=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/generated/post_${id}.jpg")
    echo "$code2"
    [ "$code2" != "200" ] && ((miss++))||true
  fi
done
echo "DONE (ok=$ok, still_missing=$miss)"
