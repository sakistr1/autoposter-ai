#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# 1) CSS
cat > "$ROOT/static/ap_history.css" <<'CSS'
#recent-strip{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
#recent-strip a{display:block;width:72px;height:72px;border-radius:8px;overflow:hidden;background:#111}
#recent-strip img{width:100%;height:100%;object-fit:cover;display:block}

#history-root{padding:16px}
.ap-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px}
.ap-grid a{display:block;aspect-ratio:1;border-radius:12px;overflow:hidden;background:#0e0e10;border:1px solid #232323}
.ap-grid img{width:100%;height:100%;object-fit:cover;display:block}
.ap-pager{display:flex;align-items:center;gap:12px;margin:8px 0}
.ap-btn{background:#1f2937;color:#cbd5e1;border:0;padding:6px 10px;border-radius:10px;cursor:pointer}
.ap-btn:disabled{opacity:.5;cursor:not-allowed}
CSS

# 2) JS – μικρή λωρίδα 5 τελευταίων ΜΟΝΟ στο dashboard/editor (κάτω από το Preview)
cat > "$ROOT/static/ap_recent.js" <<'JS'
(()=>{ try {
  const u = new URL(location.href);
  const tk = u.searchParams.get('token');
  if (tk) localStorage.setItem('autoposter_token', tk);
  const token = tk || localStorage.getItem('autoposter_token') || '';
  const headers = token ? { 'Authorization': `Bearer ${token}` } : {};

  const previewAnchor =
    document.querySelector('[data-preview]') ||
    document.querySelector('#preview') ||
    document.querySelector('.preview-panel');

  if (!previewAnchor) return;

  let strip = document.getElementById('recent-strip');
  if (!strip) {
    strip = document.createElement('div');
    strip.id = 'recent-strip';
    previewAnchor.parentNode.insertBefore(strip, previewAnchor.nextSibling);
  } else {
    strip.textContent = '';
  }

  fetch('/previews/committed?limit=5', { headers })
    .then(r => r.ok ? r.json() : [])
    .then(items => {
      items.forEach(x => {
        const id = x.id;
        const href = x.absolute_url || x.post_url || `/post_${id}.jpg`;
        const src  = x.thumb_url    || x.post_url || `/post_${id}.jpg`;
        const a = document.createElement('a'); a.href=href; a.target='_blank';
        const img = document.createElement('img'); img.alt=`post ${id}`; img.loading='lazy'; img.src=src;
        a.appendChild(img); strip.appendChild(a);
      });
    })
    .catch(()=>{});
} catch(e) { console.warn('ap_recent failed', e); }})();
JS

# 3) JS – σελίδα Ιστορικό (grid + pager)
cat > "$ROOT/static/ap_history.js" <<'JS'
(()=>{ try {
  const grid = document.getElementById('history-grid');
  if (!grid) return;

  const u = new URL(location.href);
  const tk = u.searchParams.get('token');
  if (tk) localStorage.setItem('autoposter_token', tk);
  const token = tk || localStorage.getItem('autoposter_token') || '';
  const headers = token ? { 'Authorization': `Bearer ${token}` } : {};

  let offset = 0, limit = 24;
  const btnPrev = document.getElementById('hp-prev');
  const btnNext = document.getElementById('hp-next');
  const info    = document.getElementById('hp-info');

  const hrefOf = x => x.absolute_url || x.post_url || `/post_${x.id}.jpg`;
  const imgOf  = x => x.thumb_url    || x.post_url || `/post_${x.id}.jpg`;

  function render(list){
    grid.innerHTML = '';
    list.forEach(x=>{
      const a = document.createElement('a'); a.href = hrefOf(x); a.target='_blank';
      const img = document.createElement('img'); img.loading='lazy'; img.alt=`post ${x.id}`; img.src=imgOf(x);
      a.appendChild(img); grid.appendChild(a);
    });
    if (info) info.textContent = `offset ${offset}`;
    if (btnPrev) btnPrev.disabled = offset<=0;
    if (btnNext) btnNext.disabled = list.length < limit;
  }

  async function load(){
    try{
      const r = await fetch(`/previews/committed?limit=${limit}&offset=${offset}`, { headers });
      render(r.ok ? await r.json() : []);
    }catch(_){ render([]); }
  }

  if (btnPrev) btnPrev.addEventListener('click', ()=>{ offset=Math.max(0, offset-limit); load(); });
  if (btnNext) btnNext.addEventListener('click', ()=>{ offset+=limit; load(); });
  load();
} catch(e) { console.warn('ap_history failed', e); }})();
JS

dash="$ROOT/static/dashboard.html"
hist="$ROOT/templates/history.html"

# 4) καθάρισε παλιά inline includes (αυτά προκαλούσαν το DOMException)
sed -i '/_history_inline\.js/d;/_history_inline\.css/d;/recent_strip_safe\.js/d' "$dash" || true
sed -i '/_history_inline\.js/d;/_history_inline\.css/d;/history_grid_safe\.js/d' "$hist" || true

# 5) βάλε CSS σε <head>
grep -q 'ap_history.css' "$dash" || sed -i 's#</head>#<link rel="stylesheet" href="/static/ap_history.css">\n</head>#' "$dash"
grep -q 'ap_history.css' "$hist" || sed -i 's#</head>#<link rel="stylesheet" href="/static/ap_history.css">\n</head>#' "$hist"

# 6) βάλε recent-strip JS στο dashboard
grep -q 'ap_recent.js' "$dash" || sed -i 's#</body>#<script src="/static/ap_recent.js"></script>\n</body>#" "$dash"

# 7) history skeleton (αν λείπει) + history JS στη σελίδα Ιστορικό
if ! grep -q 'history-root' "$hist"; then
  sed -i 's#</main>#<div id="history-root"><div class="ap-pager"><button id="hp-prev" class="ap-btn">‹</button><span id="hp-info"></span><button id="hp-next" class="ap-btn">›</button></div><div id="history-grid" class="ap-grid"></div></div>\n</main>#' "$hist"
fi
grep -q 'ap_history.js' "$hist" || sed -i 's#</body>#<script src="/static/ap_history.js"></script>\n</body>#" "$hist"

echo "✅ UI history patched. Κάνε hard refresh (Ctrl+F5) στο dashboard & στο /history."
