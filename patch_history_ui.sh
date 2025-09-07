#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες το κύριο dashboard html (ίδιος αλγόριθμος με πριν)
pick_file() {
  local best="" bestscore=-1
  mapfile -t CANDS < <( \
    printf "%s\n" \
      "$ROOT/static/dashboard.html" \
      "$ROOT/templates/dashboard.html" \
      "$ROOT/production_engine/static/dashboard.html" \
      "$ROOT/production_engine/templates/dashboard.html" \
      $(find "$ROOT" -maxdepth 4 -type f -name '*dashboard*.html' 2>/dev/null) \
      $(grep -RIl --include='*.html' -e 'AutoPoster' -e 'Ιστορικ' -e 'Editor' "$ROOT" 2>/dev/null) \
    | awk 'NF' | uniq )

  [[ ${#CANDS[@]} -eq 0 ]] && return 1
  for f in "${CANDS[@]}"; do
    [[ -f "$f" ]] || continue
    s=0
    [[ "$(basename "$f" | tr '[:upper:]' '[:lower:]')" == *dashboard* ]] && s=$((s+5))
    grep -q 'AutoPoster' "$f" && s=$((s+4)) || true
    grep -q 'Ιστορικ'   "$f" && s=$((s+3)) || true
    grep -q 'Editor'    "$f" && s=$((s+2)) || true
    if (( s > bestscore )); then best="$f"; bestscore=$s; fi
  done
  [[ -n "$best" ]] && { echo "$best"; return 0; }
  return 1
}

FILE="$(pick_file)" || { echo "❌ Δεν βρέθηκε dashboard html"; exit 1; }
echo "→ Επιλογή: $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

# Inject νέο UI/JS πριν το </body> (δεν πειράζουμε το υπόλοιπο)
awk '
/<\/body>/ && !done {
  print "<style id=\"history-ui-style\">";
  print "#recent-history{display:flex;gap:8px;flex-wrap:wrap;margin-top:10px}";
  print "#recent-history a{width:88px;height:88px;display:block;border-radius:10px;overflow:hidden;border:1px solid #333;background:#111}";
  print "#recent-history a img{width:100%;height:100%;object-fit:cover}";
  print "#dashboard-history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px;padding:12px}";
  print "#dashboard-history-grid a{aspect-ratio:1/1;display:block;border-radius:12px;overflow:hidden;background:#111;border:1px solid #333;transition:transform .08s ease}";
  print "#dashboard-history-grid a:hover{transform:scale(1.02)}";
  print ".history-hidden{display:none!important}";
  print "</style>";

  print "<script id=\"history-ui-script\">(function(){";
  print "const token=new URLSearchParams(location.search).get(\"token\");";
  print "async function fetchCommitted(limit=60){";
  print "  const r=await fetch(`/previews/committed?limit=${limit}`,{headers:{Authorization:`Bearer ${token}`}});";
  print "  const j=await r.json();";
  print "  return Array.isArray(j)?j:(j.items||[]);";
  print "}";
  print "function byText(txt){return [...document.querySelectorAll(\"*\" )].find(el=>el.childElementCount===0 && (el.textContent||\"\").includes(txt));}";
  print "function ensureRecentStrip(){";
  print "  // Προσπάθησε να βρεις το panel του preview (κείμενο οδηγίας στα Ελληνικά)"
  print "  let anchor=byText(\"Κάνε Preview για να εμφανιστεί εδώ η εικόνα\");";
  print "  if(!anchor){";
  print "    // fallback: βάλε το strip κοντά στα κουμπιά Commit"
  print "    const btn=[...document.querySelectorAll(\"button\")].find(b=>/commit/i.test(b.textContent||\"\"));";
  print "    anchor = btn? btn.parentElement : null;";
  print "  }";
  print "  if(!anchor){ return null; }";
  print "  let strip=document.getElementById(\"recent-history\");";
  print "  if(!strip){ strip=document.createElement(\"div\"); strip.id=\"recent-history\"; anchor.parentElement.insertBefore(strip, anchor.nextSibling); }";
  print "  return strip;";
  print "}";
  print "function hideOldGrid(){";
  print "  const old=document.querySelector(\"#history-grid,[data-history-grid]\");";
  print "  if(old){ old.classList.add(\"history-hidden\"); }";
  print "}";
  print "function isHistoryPage(){";
  print "  // crude: αν υπάρχει κουμπί/heading με Ιστορικό ενεργό ή url περιέχει history"
  print "  if(location.href.toLowerCase().includes(\"istor\")) return true;";
  print "  const h=[...document.querySelectorAll(\"h1,h2,nav a,button\")].some(el=>/Ιστορικ/i.test(el.textContent||\"\"));";
  print "  return h;";
  print "}";
  print "async function renderRecent(){";
  print "  const strip=ensureRecentStrip(); if(!strip) return;";
  print "  const items=await fetchCommitted(8);";
  print "  strip.innerHTML=\"\";";
  print "  items.slice(0,5).forEach(it=>{";
  print "    const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) return;";
  print "    const a=document.createElement(\"a\"); a.href=src; a.target=\"_blank\";";
  print "    const img=new Image(); img.loading=\"lazy\"; img.src=src; a.appendChild(img);";
  print "    strip.appendChild(a);";
  print "  });";
  print "}";
  print "async function renderHistoryPage(){";
  print "  const containerId=\"dashboard-history-grid\";";
  print "  let root=document.getElementById(containerId);";
  print "  if(!root){";
  print "    // φτιάξε container κάτω από το κύριο περιεχόμενο"
  print "    const anchor=document.querySelector(\"[data-history-anchor]\") || document.body;";
  print "    root=document.createElement(\"div\"); root.id=containerId; anchor.appendChild(root);";
  print "  }";
  print "  const items=await fetchCommitted(60);";
  print "  root.innerHTML=\"\";";
  print "  for(const it of items){";
  print "    const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) continue;";
  print "    const a=document.createElement(\"a\"); a.href=src; a.target=\"_blank\";";
  print "    const img=new Image(); img.loading=\"lazy\"; img.src=src; img.style.width=\"100%\"; img.style.height=\"100%\"; img.style.objectFit=\"cover\";";
  print "    a.appendChild(img); root.appendChild(a);";
  print "  }";
  print "}";
  print "async function boot(){";
  print "  hideOldGrid();";
  print "  if(isHistoryPage()) { await renderHistoryPage(); }";
  print "  else { await renderRecent(); }";
  print "}";
  print "document.addEventListener(\"DOMContentLoaded\", boot);";
  print "window.loadHistory=boot;";  // manual refresh helper
  print "})();</script>";
  print "</body>";
  done=1; next
}
{ print }
END{ if(!done) print; }
' "$FILE" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"

echo "✅ Τελείωσε: $FILE"
echo "👉 Κάνε hard refresh (Ctrl+F5). Στον Editor θα δεις strip 5 τελευταίων κάτω απ το preview."
echo "👉 Στο tab/σελίδα Ιστορικό θα δεις ωραίο grid. Μπορείς να τρέξεις από Console: window.loadHistory()"
