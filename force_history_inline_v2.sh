#!/usr/bin/env bash
set -euo pipefail

ROOT="$(pwd)"
STATIC_DIR="$ROOT/static"
CSS_FILE="$STATIC_DIR/_history_inline.css"
JS_FILE="$STATIC_DIR/_history_inline.js"

mkdir -p "$STATIC_DIR"

# ---------- CSS ----------
cat > "$CSS_FILE" <<'CSS'
/* mini row κάτω από Preview (μόνο στον Editor) */
.mini-history-row{display:flex;gap:10px;align-items:center;margin:12px 0 0}
.mini-history-row .mini-thumb{width:64px;height:64px;border-radius:10px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.3);background:#0f1113}
.mini-history-row .mini-thumb img{width:100%;height:100%;object-fit:cover;display:block}

/* πλήρες ιστορικό (σελίδα Ιστορικό) */
.history-toolbar{display:flex;justify-content:flex-end;gap:8px;margin:10px 0}
.history-toolbar button{background:#1f2937;border:none;border-radius:10px;padding:6px 10px;color:#cbd5e1;cursor:pointer}
.history-toolbar button:disabled{opacity:.4;cursor:not-allowed}

#history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}
#history-grid .hist-card{display:block;border-radius:14px;overflow:hidden;background:#0f1113;box-shadow:0 2px 10px rgba(0,0,0,.35)}
#history-grid .hist-card img{width:100%;height:160px;object-fit:cover;display:block}
.hist-empty{opacity:.7;padding:20px;text-align:center}
CSS

# ---------- JS ----------
cat > "$JS_FILE" <<'JS'
(function(){
  try{ console.log("[history-inline-v2] boot"); }catch(_){}

  var token = new URLSearchParams(location.search).get('token');
  var AUTH = token ? { 'Authorization':'Bearer '+token } : {};
  function H(url, opt){
    opt = opt || {};
    opt.headers = Object.assign({}, AUTH, opt.headers || {});
    return fetch(url, opt);
  }

  function getCommitted(limit, offset){
    if (limit === undefined) limit = 60;
    if (offset === undefined) offset = 0;
    return H('/previews/committed?limit='+limit+'&offset='+offset)
      .then(function(r){ if(!r.ok) return {items:[], total:0}; return r.json(); })
      .then(function(d){
        var items = Array.isArray(d) ? d : (d.items||[]);
        var total = (d.total!=null)? d.total : items.length;
        return {items:items, total:total};
      })
      .catch(function(){ return {items:[], total:0}; });
  }

  function idOf(it){
    if (!it) return '';
    if (it.id) return it.id;
    var u = (it.url||'');
    var m = u.match(/post_(\d+)/);
    if (m) return m[1];
    return String(it).replace(/^\D+/, '');
  }

  function postUrl(id){ return '/post_'+id+'.jpg'; }
  function prevUrl(id){ return '/previews/preview/'+id; }

  function inEditor(){
    // Υπάρχει panel που γράφει "Preview" και/ή το κείμενο "Κάνε Preview ..."
    var hasPreviewWord = document.body && (document.body.innerText||'').match(/Κάνε\s*Preview/i);
    var anyLabel = Array.prototype.some.call(document.querySelectorAll('*'), function(el){
      return /Preview/i.test((el.textContent||'').trim());
    });
    return !!(hasPreviewWord || anyLabel);
  }

  function inHistory(){
    // Σελίδα που έχει τίτλο "Ιστορικό"
    var t = Array.prototype.find.call(document.querySelectorAll('*'), function(el){
      return /^\s*Ιστορικό\s*$/.test((el.textContent||'').trim());
    });
    return !!t;
  }

  function mountMini(){
    if (!inEditor()) return;
    if (document.getElementById('mini-history-row')) return;

    // Βρες panel του Preview (κοντά στο κείμενο "Κάνε Preview ...")
    var marker = Array.prototype.find.call(document.querySelectorAll('*'), function(el){
      return /Κάνε\s*Preview.*εικόνα/i.test((el.textContent||''));
    });
    var panel = marker ? (marker.closest('section,.card,.panel,.box,.container,.content')||marker.parentElement) : null;
    if (!panel) return;

    var host = document.createElement('div');
    host.id = 'mini-history-row';
    host.className = 'mini-history-row';
    panel.insertAdjacentElement('afterend', host);

    getCommitted(5,0).then(function(out){
      var html = out.items.slice(0,5).map(function(it){
        var id = idOf(it), src = postUrl(id), fb = prevUrl(id);
        return '<a class="mini-thumb" href="'+src+'" target="_blank">'
             + '<img loading="lazy" src="'+src+'" onerror="this.onerror=null;this.src=\''+fb+'\';" alt="post '+id+'">'
             + '</a>';
      }).join('');
      host.innerHTML = html;
    });
  }

  function mountHistoryGrid(){
    if (!inHistory()) return;

    var title = Array.prototype.find.call(document.querySelectorAll('*'), function(el){
      return /^\s*Ιστορικό\s*$/.test((el.textContent||'').trim());
    });

    var toolbar = document.getElementById('hist-toolbar');
    var grid = document.getElementById('history-grid');
    if (!toolbar){
      toolbar = document.createElement('div');
      toolbar.id = 'hist-toolbar';
      toolbar.className = 'history-toolbar';
      toolbar.innerHTML = '<button id="hist-prev">&lsaquo;</button><button id="hist-next">&rsaquo;</button>';
      if (title) title.insertAdjacentElement('afterend', toolbar);
    }
    if (!grid){
      grid = document.createElement('div');
      grid.id = 'history-grid';
      if (toolbar) toolbar.insertAdjacentElement('afterend', grid);
    }

    if (!grid) return;

    var page = 0, pageSize = 20, cache = [];
    var prevBtn = document.getElementById('hist-prev');
    var nextBtn = document.getElementById('hist-next');

    function render(){
      var start = page*pageSize;
      var slice = cache.slice(start, start+pageSize);
      if (!slice.length){
        grid.innerHTML = '<div class="hist-empty">— Δεν υπάρχουν posts —</div>';
      } else {
        grid.innerHTML = slice.map(function(it){
          var id = idOf(it), src = postUrl(id), fb = prevUrl(id);
          return '<a class="hist-card" href="'+src+'" target="_blank">'
               + '<img loading="lazy" src="'+src+'" onerror="this.onerror=null;this.src=\''+fb+'\';" alt="post '+id+'">'
               + '</a>';
        }).join('');
      }
      if (prevBtn) prevBtn.disabled = (page===0);
      if (nextBtn) nextBtn.disabled = ((page+1)*pageSize >= cache.length);
    }

    function load(){
      getCommitted(200,0).then(function(out){
        cache = out.items||[];
        render();
      });
    }

    if (prevBtn) prevBtn.addEventListener('click', function(){ if (page>0){ page--; render(); } });
    if (nextBtn) nextBtn.addEventListener('click', function(){ if ((page+1)*pageSize<cache.length){ page++; render(); } });

    load();
  }

  // μην δείχνεις οποιαδήποτε παλιά strip εμφάνιση σε άλλες σελίδες
  ['[data-history-grid]','#history-strip','.history-row-strip'].forEach(function(sel){
    Array.prototype.forEach.call(document.querySelectorAll(sel), function(n){ n.style.display='none'; });
  });

  function boot(){
    mountMini();
    mountHistoryGrid();
  }
  document.addEventListener('DOMContentLoaded', boot);
  if (document.readyState !== 'loading') boot();
})();
JS

# ---- Βρες html και κάνε inject <link>/<script> (αν δεν υπάρχουν ήδη) ----
mapfile -t HTMLS < <(grep -RIl --include='*.html' -e 'AutoPoster' -e 'Ιστορικό' -e '>Editor<' templates static 2>/dev/null || true)
if [ ${#HTMLS[@]} -eq 0 ]; then
  echo "❌ Δεν βρέθηκαν HTML."
  exit 1
fi

for FILE in "${HTMLS[@]}"; do
  # μην ξαναβάλουμε tags
  if grep -q '_history_inline.js' "$FILE"; then
    echo "ℹ️ Ήδη συνδεδεμένο: $FILE"
    continue
  fi
  cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

  # link CSS πριν το </head>
  if grep -q '</head>' "$FILE"; then
    sed -i "/<\/head>/i\\
<link rel=\"stylesheet\" href=\"/static/_history_inline.css?v=$(date +%s)\">" "$FILE"
  fi

  # script JS πριν το </body>
  if grep -q '</body>' "$FILE"; then
    sed -i "/<\/body>/i\\
<script src=\"/static/_history_inline.js?v=$(date +%s)\"></script>" "$FILE"
  fi

  echo "✅ Patched: $FILE"
done

echo "👉 Κάνε hard refresh (Ctrl+F5). Αν ο uvicorn τρέχει με --reload, δεν χρειάζεται restart."
