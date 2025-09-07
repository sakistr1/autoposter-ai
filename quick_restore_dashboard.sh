#!/usr/bin/env bash
set -euo pipefail

dash="static/dashboard.html"
hist="templates/history.html"

restore_if_backup() {
  local f="$1"
  if [[ -f "$f" ]]; then
    local b
    b=$(ls -1t "$f".bak.* 2>/dev/null | head -n1 || true)
    if [[ -n "$b" ]]; then
      cp -v "$b" "$f"
      echo "✅ Restored $f from $b"
    else
      echo "ℹ️ No backup found for $f (skipping restore)"
    fi
  fi
}

# 1) Επαναφορά από το πιο πρόσφατο .bak αν υπάρχει
restore_if_backup "$dash"
restore_if_backup "$hist"

# 2) Βγάλε εντελώς τα παλιά _history_inline includes από dashboard & history
for f in "$dash" "$hist"; do
  [[ -f "$f" ]] || continue
  sed -i -E 's#<link[^>]*_history_inline\.css[^>]*>##g' "$f"
  sed -i -E 's#<script[^>]*_history_inline\.js[^<]*</script>##g' "$f"
done

# 3) Ασφαλές μικρό JS για τα 5 τελευταία μόνο στον Editor (dashboard)
ts=$(date +%s)
js="static/recent_strip_safe.js"

cat > "$js" <<'JS'
(()=>{try{
  const q=(s,r=document)=>r.querySelector(s); const $$=(s,r=document)=>Array.from(r.querySelectorAll(s));
  const u=new URL(location.href); const tk=u.searchParams.get('token'); if(tk) localStorage.setItem('autoposter_token',tk);
  const token=tk||localStorage.getItem('autoposter_token')||''; const headers= token? {Authorization:`Bearer ${token}`} : {};
  const fetchLast=async()=>{try{const r=await fetch('/previews/committed?limit=5',{headers});if(!r.ok)return [];return await r.json();}catch(e){return[];}};
  const css=`#recent-strip{margin-top:14px}#recent-strip .row{display:flex;gap:10px;align-items:center}#recent-strip img{width:56px;height:56px;object-fit:cover;border-radius:10px;box-shadow:0 2px 10px rgba(0,0,0,.3)}#recent-strip a{display:block}`;
  const style=document.createElement('style'); style.textContent=css; document.head.appendChild(style);

  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`;
  const imgOf=x=>x.thumb_url||x.post_url||`/post_${x.id}.jpg`;

  const place=()=>{ // βρες το container του Preview
    const cand = q('#preview')||q('.preview')||q('[data-role="preview"]')||$$('div').find(d=>/Κάνε Preview|Make Preview/i.test(d.textContent||''));
    if(!cand) return null;
    let anchor=cand.closest('.card, .panel, .box'); if(!anchor) anchor = cand.parentElement||cand;
    return anchor;
  };

  const run=async()=>{
    const anchor=place(); if(!anchor) return;             // όχι στον Editor → μην κάνεις τίποτα
    let host=document.getElementById('recent-strip'); 
    if(!host){ host=document.createElement('div'); host.id='recent-strip'; anchor.insertAdjacentElement('afterend',host); }
    const items=await fetchLast(); host.innerHTML='';
    const row=document.createElement('div'); row.className='row';
    items.forEach(it=>{const a=document.createElement('a'); a.href=hrefOf(it); a.target='_blank'; const img=document.createElement('img'); img.loading='lazy'; img.src=imgOf(it); img.alt=String(it.id); a.appendChild(img); row.appendChild(a);});
    host.appendChild(row);
  };

  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',run); else run();

  // back-compat: αν κάποιος καλέσει window.loadHistory
  window.loadHistory = ()=>{ try{ run(); }catch(e){} };
}catch(e){/* no-op */}})();
JS

# Βάλε το <script> ΜΟΝΟ στο dashboard αν δεν υπάρχει
if [[ -f "$dash" ]]; then
  if grep -q 'recent_strip_safe.js' "$dash"; then
    echo "ℹ️ dashboard already includes recent_strip_safe.js"
  else
    sed -i "s#</body>#<script src=\"/static/recent_strip_safe.js?v=$ts\"></script>\n</body>#" "$dash"
    echo "✅ Injected recent_strip_safe.js into $dash"
  fi
fi

# 4) Προαιρετικό: Ασφαλές JS για σελίδα /history με grid + βελάκια
hist_js="static/history_grid_safe.js"
cat > "$hist_js" <<'JS'
(()=>{try{
  if(!/history/i.test(location.pathname)) return;
  const q=(s,r=document)=>r.querySelector(s);
  const u=new URL(location.href); const tk=u.searchParams.get('token'); if(tk) localStorage.setItem('autoposter_token',tk);
  const token=tk||localStorage.getItem('autoposter_token')||''; const headers= token? {Authorization:`Bearer ${token}`} : {};
  const css=`#history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:14px;padding:22px 24px 70px}#history-grid a{display:block}#history-grid img{width:100%;aspect-ratio:1/1;object-fit:cover;border-radius:12px;box-shadow:0 2px 14px rgba(0,0,0,.25)}#history-pager{position:fixed;right:24px;bottom:24px;display:flex;gap:10px}#history-pager button{border:none;padding:10px 14px;border-radius:10px;cursor:pointer;box-shadow:0 2px 10px rgba(0,0,0,.25);background:#222;color:#fff;opacity:.85}#history-pager button:hover{opacity:1}`;
  const style=document.createElement('style'); style.textContent=css; document.head.appendChild(style);
  const hrefOf=x=>x.absolute_url||x.post_url||`/post_${x.id}.jpg`;
  const imgOf=x=>x.thumb_url||x.post_url||`/post_${x.id}.jpg`;
  const fetchCommitted=async(limit=60,offset=0)=>{try{const r=await fetch(`/previews/committed?limit=${limit}&offset=${offset}`,{headers});if(!r.ok)return [];return await r.json();}catch(e){return[];}};
  let grid=q('#history-grid'); if(!grid){ grid=document.createElement('div'); grid.id='history-grid'; document.body.appendChild(grid); }
  let pager=q('#history-pager'); if(!pager){ pager=document.createElement('div'); pager.id='history-pager'; pager.innerHTML=`<button id="hp-prev" type="button">◀</button><button id="hp-next" type="button">▶</button>`; document.body.appendChild(pager); }
  let off=0;
  async function render(){ const items=await fetchCommitted(60,off); grid.innerHTML=''; items.forEach(it=>{const a=document.createElement('a'); a.href=hrefOf(it); a.target='_blank'; const img=document.createElement('img'); img.loading='lazy'; img.src=imgOf(it); img.alt=String(it.id); a.appendChild(img); grid.appendChild(a);}); }
  document.getElementById('hp-prev').onclick=async()=>{ off=Math.max(0,off-60); await render(); };
  document.getElementById('hp-next').onclick=async()=>{ off+=60; const probe=await fetchCommitted(60,off); if(probe.length===0){ off=Math.max(0,off-60);} await render(); };
  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',render); else render();
}catch(e){/* no-op */}})();
JS

if [[ -f "$hist" ]]; then
  if grep -q 'history_grid_safe.js' "$hist"; then
    echo "ℹ️ history already includes history_grid_safe.js"
  else
    sed -i "s#</body>#<script src=\"/static/history_grid_safe.js?v=$ts\"></script>\n</body>#" "$hist"
    echo "✅ Injected history_grid_safe.js into $hist"
  fi
fi

echo "🎯 Done. Do a hard refresh (Ctrl+F5)."
