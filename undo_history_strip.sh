#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# 1) Βρες HTML αρχεία που περιέχουν τα παλιά injections και αφαίρεσέ τα
mapfile -t FILES < <(grep -RIl --include='*.html' \
  -e 'history-ui-beautify-v2' -e 'history-ui-beautify-js-v2' "$ROOT" 2>/dev/null || true)

if [ ${#FILES[@]} -eq 0 ]; then
  echo "ℹ️ Δεν βρέθηκαν πατσαρισμένα αρχεία (δεν υπάρχει strip)."
else
  echo "→ Αφαιρώ τα injections από:"
  printf '   - %s\n' "${FILES[@]}"
  for f in "${FILES[@]}"; do
    cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
    perl -0777 -pe 's#<style[^>]*id=["\047]history-ui-beautify-v2["\047][\s\S]*?</style>##g' -i "$f"
    perl -0777 -pe 's#<script[^>]*id=["\047]history-ui-beautify-js-v2["\047][\s\S]*?</script>##g' -i "$f"
  done
  echo "✅ Strip αφαιρέθηκε."
fi

# 2) Κράτα κρυφό το παλιό μεγάλο history grid κάτω από τα προϊόντα
mapfile -t GRIDFILES < <(grep -RIl --include='*.html' -e 'id="history-grid"' -e 'data-history-grid' "$ROOT" 2>/dev/null || true)
for f in "${GRIDFILES[@]}"; do
  if ! grep -q 'id="hide-history-under-products"' "$f"; then
    cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
    awk 'BEGIN{done=0}
      {
        if(!done && /<\/head>/){
          print "<style id=\"hide-history-under-products\">#history-grid{display:none!important}</style>"
          done=1
        }
        print
      }' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
    echo "🔒 Έκρυψα #history-grid στο: $f"
  fi
done

echo "👉 Κάνε HARD refresh (Ctrl+F5) στο dashboard."
