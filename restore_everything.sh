#!/usr/bin/env bash
set -euo pipefail

restore_latest () {
  local ORIG="$1"
  local LATEST
  LATEST=$(ls -1 "${ORIG}.bak."* 2>/dev/null | tail -n1 || true)
  if [[ -n "${LATEST}" && -f "${LATEST}" ]]; then
    echo "↩️  Restoring ${ORIG} <- ${LATEST}"
    cp -f -- "${LATEST}" "${ORIG}"
  else
    echo "ℹ️  No backup found for ${ORIG} (skipping)"
  fi
}

restore_latest static/dashboard.html
restore_latest templates/history.html

rm -f static/recent_strip_safe.js static/history_grid_safe.js \
      static/recent_strip.js static/history_grid.js || true

echo "🔎 Leftover references (should be none):"
grep -nE 'history_inline|_history_inline|loadHistory\(|recent_strip|history_grid' \
    static/dashboard.html templates/history.html || true

echo "✅ Done. Now: Hard refresh (Ctrl+F5) στο /dashboard.html & στη σελίδα Ιστορικό."
