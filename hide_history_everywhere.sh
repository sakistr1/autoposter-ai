#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# 1) Βγάλε ΟΛΑ τα injections που είχαμε βάλει για history/strip
mapfile -t FILES < <(grep -RIl --include='*.html' \
  -e 'history-ui-beautify' -e 'history-strip' -e 'history-grid' -e 'data-history-grid' \
  "$ROOT" 2>/dev/null || true)

if [ ${#FILES[@]} -gt 0 ]; then
  echo "→ Καθαρίζω injections από:"
  printf '   - %s\n' "${FILES[@]}"
  for f in "${FILES[@]}"; do
    cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"

    # Βγάλε style/script blocks που βάλαμε παλιότερα
    perl -0777 -pe 's#<style[^>]*id=["\047]history-ui-beautify[^>]*>[\s\S]*?</style>##g' -i "$f"
    perl -0777 -pe 's#<style[^>]*id=["\047]hide-history-under-products["\047][^>]*>[\s\S]*?</style>##g' -i "$f"
    perl -0777 -pe 's#<style[^>]*id=["\047]kill-history-strip["\047][^>]*>[\s\S]*?</style>##g' -i "$f"
    perl -0777 -pe 's#<script[^>]*id=["\047]history-ui-beautify[^>]*>[\s\S]*?</script>##g' -i "$f"
    perl -0777 -pe 's#<script[^>]*id=["\047]history-strip[^>]*>[\s\S]*?</script>##g' -i "$f"
  done
fi

# 2) Πρόσθεσε ένα ΜΟΝΟ style που κρύβει ό,τι έχει σχέση με history στη σελίδα dashboard
target_files=()
while IFS= read -r f; do target_files+=("$f"); done < <(
  grep -RIl --include='*.html' -e 'dashboard' "$ROOT" 2>/dev/null || true
)

if [ ${#target_files[@]} -eq 0 ] && [ ${#FILES[@]} -gt 0 ]; then
  target_files=("${FILES[@]}")
fi

for f in "${target_files[@]}"; do
  # Βάλε CSS που κρύβει strip & grid, για σιγουριά
  if ! grep -q 'id="kill-history-strip"' "$f"; then
    cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
    awk 'BEGIN{done=0}
      {
        if(!done && /<\/head>/){
          print "<style id=\"kill-history-strip\">"
          print "  #history-strip, .history-strip, [data-history-strip],"
          print "  #history-grid, [data-history-grid],"
          print "  .history-thumbs, .history-row, .history-holder { display:none !important; }"
          print "</style>"
          done=1
        }
        print
      }' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
    echo "🔒 Έκρυψα πλήρως history/strip στο: $f"
  fi
done

echo "✅ Έτοιμο. Κάνε HARD refresh στο dashboard (Ctrl+F5)."
