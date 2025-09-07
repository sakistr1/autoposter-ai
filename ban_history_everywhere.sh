#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

mkdir -p "$ROOT/static"

# 1) Δημιουργώ global CSS που κρύβει ΟΛΕΣ τις παραλλαγές του history UI
cat > "$ROOT/static/kill-history.css" <<'CSS'
/* GLOBAL HIDE για history (εκτός από /history.html) */
#history-strip, .history-strip, [data-history-strip],
#history-grid, [data-history-grid],
.history-thumbs, .history-row, .history-holder,
.recent-strip, #recent-strip,
#preview-history, .preview-history,
#history, .history { display: none !important; visibility: hidden !important; }
CSS

# 2) Δημιουργώ JS που σβήνει οτιδήποτε history injects ακόμα κι αν μπει αργότερα (MutationObserver)
cat > "$ROOT/static/kill-history.js" <<'JS'
(function () {
  // ΜΗΝ τρέχει στη σελίδα /history.html (εκεί θέλουμε να φαίνεται)
  var p = (location.pathname || '').toLowerCase();
  if (p.endsWith('/history.html') || p === '/history.html') return;

  const SELECTORS = [
    '#history-strip', '.history-strip', '[data-history-strip]',
    '#history-grid', '[data-history-grid]',
    '.history-thumbs', '.history-row', '.history-holder',
    '.recent-strip', '#recent-strip',
    '#preview-history', '.preview-history',
    '#history', '.history'
  ];

  function nuke() {
    SELECTORS.forEach(sel => {
      document.querySelectorAll(sel).forEach(el => {
        el.remove(); // εξαφάνισε εντελώς
      });
    });
  }

  // 1η καθαριότητα
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', nuke, { once: true });
  } else {
    nuke();
  }

  // Παρακολούθηση για μελλοντικά injects
  const mo = new MutationObserver(nuke);
  mo.observe(document.documentElement, { childList: true, subtree: true });
})();
JS

# 3) Ενσωμάτωση του CSS/JS σε ΟΛΑ τα HTML (templates ΚΑΙ static), εκτός από history.html
inject_into() {
  local f="$1"
  [[ "$f" == *"history.html" ]] && return 0
  # Απόφευγε διπλή ένεση
  if grep -q 'id="kill-history-global"' "$f" || grep -q 'id="kill-history-js"' "$f"; then
    return 0
  fi
  cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
  awk 'BEGIN{done=0}
    {
      if(!done && /<\/head>/){
        print "  <link id=\"kill-history-global\" rel=\"stylesheet\" href=\"/static/kill-history.css\">"
        print "  <script id=\"kill-history-js\" src=\"/static/kill-history.js\" defer></script>"
        done=1
      }
      print
    }' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
  echo "🔒 Injected killers σε: $f"
}

echo "== Εύρεση HTML για injection =="
mapfile -t HTMLS < <(ls -1 "$ROOT"/templates/*.html "$ROOT"/static/*.html 2>/dev/null || true)
for f in "${HTMLS[@]:-}"; do
  inject_into "$f"
done

echo "✅ Τέλος. Αν τρέχει uvicorn με --reload, αρκεί ένα hard refresh στον browser (Ctrl+F5)."
echo "👉 Το history θα εμφανίζεται ΜΟΝΟ αν πας χειροκίνητα σε /history.html (αν έχεις φτιάξει αυτή τη σελίδα)."
