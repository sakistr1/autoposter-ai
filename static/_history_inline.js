;(() => {
  const $ = (s, r=document) => r.querySelector(s);
  const $$ = (s, r=document) => Array.from(r.querySelectorAll(s));

  // Token: από URL ή localStorage
  const u = new URL(location.href);
  const tkUrl = u.searchParams.get('token');
  if (tkUrl) localStorage.setItem('autoposter_token', tkUrl);
  const token = tkUrl || localStorage.getItem('autoposter_token') || '';
  const auth = token ? { Authorization: `Bearer ${token}` } : {};

  function hrefOf(x){ return x.absolute_url || x.post_url || `/post_${x.id}.jpg`; }
  function imgOf(x){  return x.thumb_url    || x.post_url || `/post_${x.id}.jpg`; }

  async function fetchCommitted(limit=60, offset=0){
    try{
      const r = await fetch(`/previews/committed?limit=${limit}&offset=${offset}`, { headers: auth });
      if (!r.ok) return [];
      return await r.json();
    } catch { return []; }
  }

  function ensureHistoryLink(){
    const a = $$('a,button').find(el => /Ιστορικ|History/i.test((el.textContent||'')));
    if (a && a.tagName === 'A' && token){
      try{
        const url = new URL(a.getAttribute('href') || '/history', location.origin);
        url.searchParams.set('token', token);
        a.setAttribute('href', url.pathname + url.search);
      } catch {}
    }
  }

  // ---------- Editor: 5 τελευταίες κάτω από το Preview ----------
  function renderEditorStrip(items){
    // βρες το block του Preview
    const previewInner =
      $('#preview') ||
      $('.preview') ||
      $('[data-role="preview"]') ||
      $$('div').find(d => /Κάνε Preview|Make Preview/i.test(d.textContent||''));

    if (!previewInner) return; // δεν είμαστε στον Editor

    // Άγκυρα = όσο πιο "έξω" γίνεται (container του preview)
    let anchor = previewInner.closest('.card, .panel, .box');
    if (!anchor) anchor = previewInner.parentElement || previewInner;

    // φτιάξε/βρες το host ΚΑΤΩ από το preview container
    let host = $('#recent-strip');
    if (!host){
      host = document.createElement('div');
      host.id = 'recent-strip';
      anchor.insertAdjacentElement('afterend', host);
    }

    // περιεχόμενο
    host.innerHTML = '';
    const row = document.createElement('div');
    row.className = 'recent-strip';
    items.slice(0,5).forEach(it => {
      const a = document.createElement('a');
      a.href = hrefOf(it);
      a.target = '_blank';
      const img = document.createElement('img');
      img.loading = 'lazy';
      img.src = imgOf(it);
      img.alt = String(it.id);
      a.appendChild(img);
      row.appendChild(a);
    });
    host.appendChild(row);
  }

  // ---------- Σελίδα Ιστορικού: grid + βελάκια ----------
  function renderHistoryPage(items){
    if (!/history/i.test(location.pathname)) return;

    let grid = $('#history-grid');
    if (!grid){
      grid = document.createElement('div');
      grid.id = 'history-grid';
      document.body.appendChild(grid);
    }
    grid.innerHTML = '';
    items.forEach(it => {
      const a = document.createElement('a');
      a.href = hrefOf(it);
      a.target = '_blank';
      const img = document.createElement('img');
      img.loading = 'lazy';
      img.src = imgOf(it);
      img.alt = String(it.id);
      a.appendChild(img);
      grid.appendChild(a);
    });

    let pager = $('#history-pager');
    if (!pager){
      pager = document.createElement('div');
      pager.id = 'history-pager';
      pager.innerHTML = `
        <button id="hp-prev" type="button" aria-label="Προηγούμενα">◀</button>
        <button id="hp-next" type="button" aria-label="Επόμενα">▶</button>
      `;
      document.body.appendChild(pager);
      let off = 0;
      $('#hp-prev').addEventListener('click', async () => {
        off = Math.max(0, off - 60);
        renderHistoryPage(await fetchCommitted(60, off));
      });
      $('#hp-next').addEventListener('click', async () => {
        off += 60;
        const d = await fetchCommitted(60, off);
        if (d.length === 0) off = Math.max(0, off - 60);
        renderHistoryPage(d);
      });
    }
  }

  async function boot(){
    ensureHistoryLink();
    const items = await fetchCommitted(60, 0);
    renderEditorStrip(items);
    renderHistoryPage(items);
  }

  // Back-compat: αν κάπου μείνει παλιά κλήση loadHistory(), να μη σκάει
  window.loadHistory = () => { boot().catch(()=>{}); };

  document.addEventListener('DOMContentLoaded', boot);
})();
