#!/usr/bin/env bash
set -euo pipefail
F="static/dashboard.html"
[ -f "$F" ] || { echo "❌ Δεν βρέθηκε $F"; exit 1; }
cp -v "$F" "$F.bak.$(date +%Y%m%d-%H%M%S)"

# βγάλε παλιά history scripts/css που μπουρδουκλώνουν τη σελίδα
sed -i -E '/_history_inline\.css/d; /_history_inline\.js/d; /recent_strip_safe\.js/d; /history_grid_safe\.js/d' "$F"

# βάλε το ελαφρύ CSS (π.χ. για spacing της λωρίδας)
grep -q 'ap_history.css' "$F" || sed -i '/<\/head>/i\<link rel="stylesheet" href="/static/ap_history.css">' "$F"

# βάλε το ap_recent.js (λωρίδα 5 thumbnails κάτω από το preview)
grep -q 'ap_recent.js' "$F" || sed -i '/<\/body>/i\<script src="/static/ap_recent.js"></script>' "$F"

# προληπτικά: μηδένισε τα παλιά loadHistory για να μην ξαναζωγραφίζουν ιστορικά μέσα στη σελίδα
awk '
  {print}
  END{
    print "<script>document.addEventListener(\"DOMContentLoaded\",function(){";
    print "  document.querySelectorAll(\"#history-grid,[data-history-grid],.history-grid\").forEach(n=>n.remove());";
    print "  window.loadHistory=function(){}; window.loadHistoryBig=function(){};";
    print "});</script>";
  }' "$F" > "$F.__tmp" && mv "$F.__tmp" "$F"

echo "✅ Έτοιμο. Κάνε hard refresh."
