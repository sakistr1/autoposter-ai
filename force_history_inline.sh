#!/usr/bin/env bash
set -euo pipefail

ROOT="$(pwd)"

# Πάτσαρε ΟΛΑ τα πιθανά HTML (templates/ και static/) που έχουν “Ιστορικό” ή “Editor”
mapfile -t CANDS < <(grep -RIl --include='*.html' -e 'Ιστορικό' -e '>Editor<' "$ROOT"/templates "$ROOT"/static 2>/dev/null || true)
if [ ${#CANDS[@]} -eq 0 ]; then
  echo "❌ Δεν βρέθηκαν html με 'Ιστορικό' ή 'Editor' σε templates/ ή static/."
  exit 1
fi

for FILE in "${CANDS[@]}"; do
  # Μην ξαναπατσάρουμε αν υπάρχει το marker μας
  if grep -q 'id="history-inline-js"' "$FILE"; then
    echo "ℹ️ Ήδη patched: $FILE"
    continue
  fi
  cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

  # 1) Inline CSS πριν το </head>
  awk 'BEGIN{done=0}
       /<\/head>/ && done==0 {
         print "  <style id=\"history-inline-css\">";
         print "  .mini-history-row{display:flex;gap:10px;align-items:center;margin:12px 0 0}";
         print "  .mini-history-row .mini-thumb{width:64px;height:64px;border-radius:10px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.3);background:#0f1113}";
         print "  .mini-history-row .mini-thumb img{width:100%;height:100%;object-fit:cover;display:block}";
         print "  .history-toolbar{display:flex;justify-content:flex-end;gap:8px;margin:10px 0}";
         print "  .history-toolbar button{background:#1f2937;border:none;border-radius:10px;padding:6px 10px;color:#cbd5e1;cursor:pointer}";
         print "  .history-toolbar button:disabled{opacity:.4;cursor:not-allowed}";
         print "  #history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}";
         print "  #history-grid .hist-card{display:block;border-radius:14px;overflow:hidden;background:#0f1113;box-shadow:0 2px 10px rgba(0,0,0,.35)}";
         print "  #history-grid .hist-card img{width:100%;height:160px;object-fit:cover;display:block}";
         print "  .hist-empty{opacity:.7;padding:20px;text-align:center}";
         print "  </style>";
         done=1
       }
       {print $0}' "$FILE" > "$FILE.tmp1" && mv "$FILE.tmp1" "$FILE"

  # 2) Inline JS πριν το </body>
  awk 'BEGIN{done=0}
       /<\/body>/ && done==0 {
         print "  <script id=\"history-inline-js\">";
         print "  (()=>{";
         print "    console.log(\"[history-inline] boot\");";
         print "    const token=new URLSearchParams(location.search).get(\"token\");";
         print "    const AUTH=token?{Authorization:\"Bearer \"+token}:{}, H= (u,o={})=>fetch(u,{headers:AUTH,...o});";
         print "    async function getCommitted(limit=60,offset=0){";
         print "      try{ const r=await H(`/previews/committed?limit=${limit}&offset=${offset}`);";
         print "           if(!r.ok) return {items:[],total:0}; const d=await r.json();";
         print "           const items=Array.isArray(d)?d:(d.items||[]); const total=(d.total??items.length);";
         print "           return {items,total}; }catch(e){ console.warn(\"[history-inline] fetch fail\",e); return {items:[],total:0}; } }";
         print "    const idOf = (it)=> (it?.id) || ((it?.url||\"\").match(/post_(\\d+)/)?.[1]) || String(it).replace(/^\\D+/,\"\");";
         print "    const postUrl=(id)=>`/post_${id}.jpg`, prevUrl=(id)=>`/previews/preview/${id}`;";
         print "    // --- MINI κάτω από Preview (Editor) ---";
         print "    function mountMini(){";
         print "      if(document.getElementById(\"mini-history-row\")) return;";
         print "      const marker=[...document.querySelectorAll(\"*\" )].find(el=>/Κάνε\\s*Preview.*εικόνα/i.test(el.textContent||\"\"));";
         print "      if(!marker) return;";
         print "      const panel=marker.closest(\"section,.card,.panel,.box,.container,.content\")||marker.parentElement;";
         print "      if(!panel) return;";
         print "      const host=document.createElement(\"div\"); host.id=\"mini-history-row\"; host.className=\"mini-history-row\";";
         print "      panel.insertAdjacentElement(\"afterend\",host);";
         print "      getCommitted(5,0).then(({items})=>{";
         print "        host.innerHTML = items.slice(0,5).map(it=>{ const id=idOf(it); const src=postUrl(id),fb=prevUrl(id);";
         print "          return `<a class=\\\"mini-thumb\\\" href=\\\"${src}\\\" target=\\\"_blank\\\"><img loading=\\\"lazy\\\" src=\\\"${src}\\\" onerror=\\\"this.onerror=null;this.src='${fb}'\\\" alt=\\\"post ${id}\\\"></a>`;";
         print "        }).join(\"\");";
         print "      });";
         print "    }";
         print "    // --- GRID με βελάκια στη σελίδα Ιστορικό ---";
         print "    function mountHistoryGrid(){";
         print "      let root=document.getElementById(\"history-grid\");";
         print "      if(!root){";
         print "        // Βρες τον τίτλο \"Ιστορικό\" και φτιάξε anchors αν λείπουν";
         print "        const title=[...document.querySelectorAll(\"*\" )].find(el=>/^\\s*Ιστορικό\\s*$/.test((el.textContent||\"\").trim()));";
         print "        if(title){";
         print "          const toolbar=document.createElement(\"div\"); toolbar.className=\"history-toolbar\";";
         print "          toolbar.innerHTML=`<button id=\\\"hist-prev\\\">&lsaquo;</button><button id=\\\"hist-next\\\">&rsaquo;</button>`;";
         print "          title.insertAdjacentElement(\"afterend\",toolbar);";
         print "          root=document.createElement(\"div\"); root.id=\"history-grid\"; root.setAttribute(\"data-history-root\",\"\");";
         print "          toolbar.insertAdjacentElement(\"afterend\",root);";
         print "        }";
         print "      }";
         print "      if(!root) return;";
         print "      let page=0, pageSize=20, cache=[], total=0;";
         print "      const prev=document.getElementById(\"hist-prev\"), next=document.getElementById(\"hist-next\");";
         print "      function render(){";
         print "        const start=page*pageSize, slice=cache.slice(start,start+pageSize);";
         print "        root.innerHTML = slice.map(it=>{ const id=idOf(it); const src=postUrl(id), fb=prevUrl(id);";
         print "          return `<a class=\\\"hist-card\\\" href=\\\"${src}\\\" target=\\\"_blank\\\"><img loading=\\\"lazy\\\" src=\\\"${src}\\\" onerror=\\\"this.onerror=null;this.src='${fb}'\\\" alt=\\\"post ${id}\\\"></a>`;}).join(\"\")";
         print "          || `<div class=\\\"hist-empty\\\">— Δεν υπάρχουν posts —</div>`;";
         print "        if(prev) prev.disabled = (page===0); if(next) next.disabled = ((page+1)*pageSize >= cache.length);";
         print "      }";
         print "      async function load(){";
         print "        const out=await getCommitted(200,0); cache=out.items||[]; total=out.total||cache.length; render();";
         print "      }";
         print "      prev?.addEventListener(\"click\",()=>{ if(page>0){page--; render();} });";
         print "      next?.addEventListener(\"click\",()=>{ if((page+1)*pageSize<cache.length){page++; render();} });";
         print "      load();";
         print "    }";
         print "    // Κρύψε τυχόν παλιές λωρίδες ιστορικού/strip που μπαίνουν αλλού";
         print "    const killers=[\"[data-history-grid]\",\"#history-strip\",\".history-row-strip\"];";
         print "    killers.forEach(sel=>document.querySelectorAll(sel).forEach(n=>{n.style.display=\"none\";}));";
         print "    document.addEventListener(\"DOMContentLoaded\",()=>{ mountMini(); mountHistoryGrid(); });";
         print "    // εκτελέσ’ το και τώρα αν το DOM είναι ήδη έτοιμο";
         print "    if(document.readyState!=\"loading\"){ mountMini(); mountHistoryGrid(); }";
         print "  })();";
         print "  </script>";
         print "";
         done=1
       }
       {print $0}' "$FILE" > "$FILE.tmp2" && mv "$FILE.tmp2" "$FILE"

  echo "✅ Patched: $FILE"
done

echo "👉 Κάνε hard refresh (Ctrl+F5). Αν τρέχει uvicorn με --reload θα σηκώσει μόνο του. Αλλιώς κάνε restart."
