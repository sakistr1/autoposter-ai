#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-.}"

# Βρες ΟΛΑ τα html που μοιάζουν με το dashboard
readarray -t FILES < <(grep -RIl --include='*.html' \
  -e 'AutoPoster' \
  -e 'Κάνε Preview για να εμφανιστεί εδώ η εικόνα' \
  -e 'Ιστορικό' \
  "$ROOT" 2>/dev/null || true)

if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "❌ Δεν βρέθηκαν HTML με το UI του dashboard."
  exit 1
fi

echo "→ Θα γίνουν αλλαγές στα:"
printf '   - %s\n' "${FILES[@]}"

for FILE in "${FILES[@]}"; do
  # Αν έχει ήδη το patch, προσπέρασέ το
  if grep -q 'history-ui-beautify' "$FILE"; then
    echo "ℹ️ Ηδη patched: $FILE"
    continue
  fi

  cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

  # 1) CSS πριν το </head>
  awk '
  BEGIN{done=0}
  {
    if(!done && /<\/head>/){
      print "<style id=\"history-ui-beautify\">"
      print "  /* Make history nicer & hide the big grid under products */"
      print "  #history-grid{display:none!important}"
      print "  #history-strip{display:flex;gap:10px;padding:8px 0;overflow-x:auto}"
      print "  #history-strip img{width:80px;height:80px;object-fit:cover;border-radius:12px;box-shadow:0 2px 12px rgba(0,0,0,.25)}"
      print "  [data-history-grid],#full-history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}"
      print "  [data-history-grid] a,#full-history-grid a{position:relative;display:block;background:#111;border-radius:12px;overflow:hidden}"
      print "  [data-history-grid] img,#full-history-grid img{width:100%;aspect-ratio:1/1;object-fit:cover;display:block}"
      print "  [data-history-grid] a::after,#full-history-grid a::after{content: attr(data-id);position:absolute;bottom:6px;right:8px;font-size:10px;color:#fff9}"
      print "</style>"
      done=1
    }
    print
  }' "$FILE" > "$FILE.tmp1"

  # 2) JS πριν το </body>
  awk '
  BEGIN{done=0}
  {
    if(!done && /<\/body>/){
      print "<script id=\"history-ui-beautify-js\">"
      print "(()=>{"
      print "  const token=new URLSearchParams(location.search).get(\"token\");"
      print "  const api=(p)=>fetch(p,{headers:{Authorization:`Bearer ${token}`}});"
      print "  function injectStrip(){"
      print "    const hint=Array.from(document.querySelectorAll(\"div\")).find(d=>d.textContent&&d.textContent.includes(\"Κάνε Preview\"));"
      print "    if(!hint) return;"
      print "    let strip=document.getElementById(\"history-strip\");"
      print "    if(!strip){strip=document.createElement(\"div\");strip.id=\"history-strip\";(hint.parentElement||hint).appendChild(strip);} "
      print "    strip.innerHTML=\"\";"
      print "    api(\"/previews/committed?limit=5\").then(r=>r.json()).then(list=>{"
      print "      list.slice(0,5).forEach(x=>{const i=new Image();i.loading=\"lazy\";i.src=`/post_${x.id}.jpg`;i.alt=x.id;i.title=x.id;strip.appendChild(i);});"
      print "    }).catch(()=>{});"
      print "  }"
      print "  window.loadHistory=function(){"
      print "    const host=document.querySelector(\"[data-history-grid]\")||document.getElementById(\"full-history-grid\")||document.getElementById(\"history-grid\");"
      print "    if(!host) return; host.innerHTML=\"\";"
      print "    api(\"/previews/committed?limit=60\").then(r=>r.json()).then(list=>{"
      print "      list.forEach(x=>{"
      print "        const a=document.createElement(\"a\");a.href=`/post_${x.id}.jpg`;a.target=\"_blank\";a.setAttribute(\"data-id\",x.id);"
      print "        const i=new Image();i.loading=\"lazy\";i.src=`/post_${x.id}.jpg`;i.alt=x.id;a.appendChild(i);host.appendChild(a);"
      print "      });"
      print "    }).catch(()=>{});"
      print "  };"
      print "  const big=document.getElementById(\"history-grid\"); if(big) big.style.display=\"none\";"
      print "  injectStrip();"
      print "  document.addEventListener(\"click\",(e)=>{const t=e.target.closest(\"a,button,div\");if(!t)return; if(String(t.textContent||\"\").trim().toLowerCase().includes(\"ιστορικό\")){setTimeout(()=>window.loadHistory(),200);}});"
      print "})();"
      print "</script>"
      done=1
    }
    print
  }' "$FILE.tmp1" > "$FILE.tmp2"

  mv -f "$FILE.tmp2" "$FILE"
  rm -f "$FILE.tmp1"
  echo "✅ Patched: $FILE"
done

echo "👉 Κάνε HARD refresh (Ctrl+F5) στο dashboard, ή άνοιξέ το με cache-bust:"
echo "   http://127.0.0.1:8000/dashboard.html?v=$(date +%s)&token=<TOKEN>"
