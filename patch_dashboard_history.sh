#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες πιθανό dashboard html
FILE="$(grep -RIl --include='*.html' -e 'dashboard' -e 'AutoPoster' -e 'Ιστορικ' "$ROOT" | head -n1 || true)"
if [[ -z "${FILE}" ]]; then
  FILE="$(ls -1 "$ROOT"/static/*.html "$ROOT"/templates/*.html 2>/dev/null | head -n1 || true)"
fi
[[ -z "${FILE}" ]] && { echo "❌ Δεν βρέθηκε αρχείο dashboard.html"; exit 1; }

# Μην διπλο-παιτσάρουμε
if grep -q 'history-grid' "$FILE"; then
  echo "ℹ️ Φαίνεται ήδη πατσαρισμένο: $FILE"
  exit 0
fi

echo "→ Πατσάρω: $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

# Κάνε inject JS πριν το </body>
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
  print "    if(!root){ root=document.createElement(\"div\"); root.id=\"history-grid\"; root.style.cssText=\"display:grid;grid-template-columns:repeat(auto-fill,160px);gap:10px;padding:20px\"; (document.querySelector(\"[data-history-anchor]\")||document.body).appendChild(root);} ";
  print "    root.innerHTML=\"\";";
  print "    for(const it of items){";
  print "      const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) continue;";
  print "      const a=document.createElement(\"a\"); a.href=src; a.target=\"_blank\"; a.style.cssText=\"display:block;width:160px;height:160px;overflow:hidden;border-radius:10px;border:1px solid #333;background:#111\";";
  print "      const img=new Image(); img.src=src; img.width=160; img.height=160; img.loading=\"lazy\"; img.style.objectFit=\"cover\";";
  print "      a.appendChild(img); root.appendChild(a);";
  print "    }";
  print "  }catch(e){ console.error(\"history load failed\", e); }";
  print "}";
  print "document.addEventListener(\"DOMContentLoaded\", loadHistory);";
  print "window.loadHistory=loadHistory;";
  print "})();</script>";
  done=1
}
{ print }
END {
  if(!done){
    print "<script>(function(){console.warn(\"No </body> found; history loader not injected\")})();</script>"
  }
}
' "$FILE" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"

echo "✅ Έτοιμο: $FILE"
echo "👉 Κάνε hard refresh στο dashboard (Ctrl+F5). Αν θέλεις, κάλεσε και window.loadHistory() από Console."
