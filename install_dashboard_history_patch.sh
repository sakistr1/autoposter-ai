#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Μάζεψε πιθανά dashboard html
CANDS=()
for p in \
  "$ROOT/static/dashboard.html" \
  "$ROOT/templates/dashboard.html" \
  "$ROOT/production_engine/static/dashboard.html" \
  "$ROOT/production_engine/templates/dashboard.html" \
  $(find "$ROOT" -maxdepth 4 -type f -name '*dashboard*.html' 2>/dev/null) \
  $(grep -RIl --include='*.html' -e 'AutoPoster' -e 'Ιστορικ' -e 'Editor' "$ROOT" 2>/dev/null); do
  [[ -f "$p" ]] && CANDS+=("$p")
done
[[ ${#CANDS[@]} -eq 0 ]] && { echo "❌ Δεν βρέθηκε dashboard html"; exit 1; }

# Scoring για να διαλέξουμε το πιο πιθανό
best=""; bestscore=-1
for f in "${CANDS[@]}"; do
  s=0
  [[ "$(basename "$f" | tr '[:upper:]' '[:lower:]')" == *dashboard* ]] && s=$((s+5))
  grep -q 'AutoPoster' "$f" && s=$((s+4)) || true
  grep -q 'Ιστορικ'   "$f" && s=$((s+3)) || true
  grep -q 'Editor'    "$f" && s=$((s+2)) || true
  grep -q 'Προϊόντα'  "$f" && s=$((s+1)) || true
  if (( s > bestscore )); then best="$f"; bestscore=$s; fi
done

FILE="$best"
echo "→ Επιλογή: $FILE (score=$bestscore)"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

# Αν έχει ήδη μπει το block, μην το διπλοβάλουμε
if grep -q 'history-grid' "$FILE"; then
  echo "ℹ️ Ήδη υπάρχει history-grid — τίποτα να γίνει."
  exit 0
fi

# Inject loader πριν το </body>
awk '
/<\/body>/ && !done {
  print "<script>(function(){";
  print "const token=new URLSearchParams(location.search).get(\"token\");";
  print "async function loadHistory(){";
  print "  try{";
  print "    const r=await fetch(\"/previews/committed?limit=60\",{headers:{Authorization:`Bearer ${token}`}});";
  print "    const data=await r.json();";
  print "    const items=Array.isArray(data)?data:(data.items||[]);";
  print "    let root=document.getElementById(\"history-grid\")||document.querySelector(\"[data-history-grid]\")||document.querySelector(\"#history\");";
  print "    if(!root){ root=document.createElement(\"div\"); root.id=\"history-grid\"; root.setAttribute(\"data-history-grid\",\"1\"); root.style.cssText=\"display:grid;grid-template-columns:repeat(auto-fill,160px);gap:10px;padding:12px\"; (document.querySelector(\"[data-history-anchor]\")||document.body).appendChild(root);} ";
  print "    root.innerHTML=\"\";";
  print "    for(const it of items){ const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) continue;";
  print "      const a=document.createElement(\"a\"); a.href=src; a.target=\"_blank\"; a.style.cssText=\"display:block;width:160px;height:160px;overflow:hidden;border-radius:10px;border:1px solid #333;background:#111\";";
  print "      const img=new Image(); img.src=src; img.width=160; img.height=160; img.loading=\"lazy\"; img.style.objectFit=\"cover\";";
  print "      a.appendChild(img); root.appendChild(a);} ";
  print "  }catch(e){ console.error(\"history load failed\", e); }";
  print "}";
  print "document.addEventListener(\"DOMContentLoaded\", loadHistory);";
  print "window.loadHistory=loadHistory;";
  print "})();</script>";
  done=1
}
{ print }
END{ if(!done) print "<!-- history patch: no </body> found -->" }
' "$FILE" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"

echo "✅ Patch ok: $FILE"
echo "👉 Ctrl+F5 στο dashboard. Από Console μπορείς: window.loadHistory()"
