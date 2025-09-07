#!/usr/bin/env bash
set -euo pipefail

stamp="$(date +%s)"

inject_tags () {
  local F="$1"
  [ -f "$F" ] || return 0
  cp -v "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

  # CSS πριν από </head>
  if ! grep -q '_history_inline.css' "$F"; then
    sed -i "/<\/head>/i \<link rel=\"stylesheet\" href=\"/static/_history_inline.css?v=${stamp}\">" "$F"
  fi

  # JS πριν από </body>
  if ! grep -q '_history_inline.js' "$F"; then
    sed -i "/<\/body>/i \<script src=\"/static/_history_inline.js?v=${stamp}\"><\/script>" "$F"
  fi

  echo "✅ Patched: $F"
}

# Editor: το dashboard είναι static file
inject_tags "static/dashboard.html"

# Ιστορικό: είναι template
inject_tags "templates/history.html"

echo "👉 Κάνε Ctrl+F5 (hard refresh) στις δύο σελίδες."
