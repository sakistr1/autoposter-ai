#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

echo "== 1) Αφαίρεση παλιών injections history =="
mapfile -t FILES < <(grep -RIl --include='*.html' \
  -e 'history-ui-beautify' -e 'history-strip' -e 'history-grid' -e 'data-history-grid' \
  "$ROOT" 2>/dev/null || true)

for f in "${FILES[@]:-}"; do
  cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
  perl -0777 -pe 's#<style[^>]*id=["\047]history-ui-beautify[^>]*>[\s\S]*?</style>##g' -i "$f"
  perl -0777 -pe 's#<style[^>]*id=["\047]hide-history-under-products["\047][^>]*>[\s\S]*?</style>##g' -i "$f"
  perl -0777 -pe 's#<style[^>]*id=["\047]kill-history-strip["\047][^>]*>[\s\S]*?</style>##g' -i "$f"
  perl -0777 -pe 's#<script[^>]*id=["\047]history-ui-beautify[^>]*>[\s\S]*?</script>##g' -i "$f"
  perl -0777 -pe 's#<script[^>]*id=["\047]history-strip[^>]*>[\s\S]*?</script>##g' -i "$f"
done

echo "== 2) Global απόκρυψη history σε ΟΛΕΣ τις σελίδες (εκτός history.html) =="
mapfile -t ALL_HTML < <(ls -1 "$ROOT"/templates/*.html 2>/dev/null || true)

for f in "${ALL_HTML[@]:-}"; do
  [[ "$f" == *history.html ]] && continue
  if ! grep -q 'id="hide-history-global"' "$f"; then
    cp -v "$f" "$f.bak.$(date +%Y%m%d-%H%M%S)"
    awk 'BEGIN{done=0}
      {
        if(!done && /<\/head>/){
          print "<style id=\"hide-history-global\">"
          print "  /* Κρύψε history από dashboard/editor/preview */"
          print "  #history-strip, .history-strip, [data-history-strip],"
          print "  #history-grid, [data-history-grid],"
          print "  .history-thumbs, .history-row, .history-holder {"
          print "    display: none !important;"
          print "  }"
          print "</style>"
          done=1
        }
        print
      }' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
    echo "🔒 Απόκρυψη history σε: $f"
  fi
done

echo "== 3) Δημιουργία templates/history.html =="
mkdir -p "$ROOT/templates"
cat > "$ROOT/templates/history.html" <<'HTML'
<!doctype html>
<html lang="el">
<head>
  <meta charset="utf-8">
  <title>AutoPoster — Ιστορικό</title>
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <style>
    :root { --gap:14px; --tile:160px; --bg:#0d1016; --card:#141926; --muted:#9aa3b2; --fg:#e8eefc; }
    html,body{margin:0;background:var(--bg);color:var(--fg);font-family:system-ui,Segoe UI,Roboto,Arial,sans-serif}
    header{display:flex;align-items:center;gap:10px;padding:14px 18px;position:sticky;top:0;background:linear-gradient(180deg,rgba(13,16,22,.95),rgba(13,16,22,.8))}
    a.btn{padding:8px 12px;border-radius:10px;background:#1e2535;color:#fff;text-decoration:none}
    h1{font-size:16px;margin:0 6px 0 0;opacity:.9}
    /* Grid ιστορικού */
    .grid{--size:var(--tile);display:grid;grid-template-columns:repeat(auto-fill,minmax(var(--size),1fr));gap:var(--gap);padding:18px}
    .card{background:var(--card);border-radius:14px;overflow:hidden;box-shadow:0 0 0 1px rgba(255,255,255,.04) inset}
    .thumb{width:100%;aspect-ratio:1/1;object-fit:cover;display:block;background:#0b0e14}
    .meta{padding:10px 12px;color:var(--muted);font-size:12px;display:flex;justify-content:space-between;align-items:center;gap:8px}
    .meta b{color:#cfd8ea;font-weight:600}
    .open{border:0;background:#2a3450;color:#fff;font-size:12px;padding:6px 8px;border-radius:8px;cursor:pointer}
    /* Ενεργοποίηση εμφάνισης ΜΟΝΟ εδώ (override του global hide) */
    #history-grid { display:grid !important; }
  </style>
</head>
<body>
  <header>
    <a class="btn" href="/dashboard.html">← Πίσω</a>
    <h1>Ιστορικό</h1>
    <span id="count" style="opacity:.7"></span>
  </header>

  <main id="history-grid" class="grid" data-history-grid></main>

  <script>
  (async () => {
    const qp = new URLSearchParams(location.search);
    const token = qp.get('token');
    const headers = token ? {Authorization: `Bearer ${token}`} : {};

    const res = await fetch('/previews/committed?limit=60', {headers});
    if (!res.ok) { console.error('failed', await res.text()); return; }
    const list = await res.json();
    document.getElementById('count').textContent = `(${list.length})`;

    const root = document.getElementById('history-grid');
    root.innerHTML = '';
    for (const it of list) {
      const id = it.id || it.post_id || String(it).replace(/\D/g,'');
      const url = it.absolute_url || `/post_${id}.jpg`;
      const el = document.createElement('div');
      el.className = 'card';
      el.innerHTML = `
        <img class="thumb" loading="lazy" src="${url}" alt="post ${id}">
        <div class="meta">
          <b>#${id}</b>
          <button class="open" data-url="${url}">Άνοιγμα</button>
        </div>`;
      el.querySelector('.open').onclick = (e)=>window.open(e.target.dataset.url,'_blank');
      root.appendChild(el);
    }
  })();
  </script>
</body>
</html>
HTML

echo "✅ Έτοιμο: templates/history.html"
echo "👉 Άνοιξε:  http://127.0.0.1:8000/history.html?token=<BEARER_TOKEN>"
echo "ℹ️ Στο dashboard/editor δεν θα εμφανίζεται πια τίποτα από history/strip."
