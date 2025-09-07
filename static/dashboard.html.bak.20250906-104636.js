<!doctype html>
<html lang="el">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width,initial-scale=1"/>
  <title>AutoPoster — Dashboard</title>
  <style>
    :root{
      --bg:#0f1216;--panel:#141922;--muted:#1b2330;--text:#e7edf5;--sub:#a8b3c7;--brand:#3b82f6;--ok:#22c55e;--bad:#ef4444;
      --chip:#223046;--chipText:#b9c7dc;--shadow:0 6px 18px rgba(0,0,0,.40);
    }
    html,body{height:100%}
    body{margin:0;background:var(--bg);color:var(--text);font:14px/1.45 system-ui,-apple-system,Segoe UI,Roboto,Ubuntu,"Helvetica Neue",Arial}
    .wrap{max-width:1200px;margin:0 auto;padding:16px}
    a{color:var(--text);text-decoration:none}

    .nav{display:flex;align-items:center;gap:8px}
    .nav h1{font-size:18px;margin:0 12px 0 0}
    .pill{background:#223046;color:#b9c7dc;padding:4px 8px;border-radius:999px;font-size:12px}
    .tabs{display:flex;gap:8px;margin-left:8px}
    .tab{padding:8px 12px;border-radius:10px;background:#131a24;border:1px solid #1f2a3c;cursor:pointer}
    .tab.active{background:#1a2332;border-color:#2a3850}
    .btn{background:#172131;border:1px solid #253149;border-radius:10px;color:var(--text);padding:8px 12px;cursor:pointer}
    .btn:hover{filter:brightness(1.1)}
    .btn.brand{background:var(--brand);border-color:var(--brand);color:#fff}
    .btn.ok{background:var(--ok);border-color:var(--ok);color:#03120a}
    .btn.bad{background:#1b2028;border-color:#2b3242;color:#ffb4b4}
    .btn[disabled]{opacity:.55;cursor:not-allowed}

    .alert{background:#2a1317;border:1px solid #4b1e26;color:#ffb4b4;border-radius:10px;padding:10px 12px;margin:12px 0}
    .secTitle{font-weight:600;margin:8px 0}
    .small{color:var(--sub);font-size:12px}
    .help{color:var(--sub);font-size:12px;margin-left:6px}
    .input,.select,.file{background:#0f151f;border:1px solid #1f2a3c;color:#e7edf5;padding:8px 10px;border-radius:10px;outline:none}
    .split{display:grid;grid-template-columns: 480px 1fr;gap:14px}
    .card{background:var(--panel);border:1px solid #1f2a36;border-radius:16px;box-shadow:var(--shadow)}
    .pad{padding:12px}
    .row{display:flex;gap:10px;align-items:center}
    .col{display:flex;flex-direction:column;gap:8px}
    .switch{display:flex;gap:10px}
    .switch .opt{border:1px solid #29364b;background:#131a24;color:var(--text);padding:6px 10px;border-radius:10px;cursor:pointer}
    .opt.active{background:#24324a}

    .previewBox{
      background:#0c1118;border:1px dashed #2a3850;border-radius:14px;
      display:flex;align-items:center;justify-content:center;
      min-height:420px;width:100%;max-width:640px;margin:0;
    }
    .previewBox img{max-width:100%;max-height:420px;border-radius:12px}

    .carouselWrap{position:relative;padding:0 44px}
    .hscroll{display:flex;gap:12px;overflow-x:auto;scroll-behavior:smooth;padding:8px 4px;scroll-snap-type:x mandatory}
    .hscroll::-webkit-scrollbar{height:8px}
    .hscroll::-webkit-scrollbar-thumb{background:#223044;border-radius:10px}
    .arrow{position:absolute;top:50%;transform:translateY(-50%);display:flex}
    .arrow .a{width:36px;height:36px;border-radius:999px;background:#131a24;border:1px solid #1f2a3c;display:flex;align-items:center;justify-content:center;cursor:pointer}
    .arrow.left{left:4px}
    .arrow.right{right:4px}

    .prodCard{min-width:220px;max-width:220px;scroll-snap-align:start}
    .prodCard img{width:100%;height:140px;object-fit:cover;border-radius:16px 16px 0 0;background:#fff}
    .prodPad{padding:10px 12px}

    /* Progress (indeterminate) for video rendering */
    #progressWrap{margin-top:10px}
    .progress{position:relative;height:10px;border-radius:999px;background:#111827;border:1px solid #1f2937;overflow:hidden}
    .progress .bar{position:absolute;left:-40%;top:0;height:100%;width:40%;
      background:linear-gradient(90deg,#3b82f6,#60a5fa);animation:indet 1s linear infinite}
    @keyframes indet{from{left:-40%}to{left:100%}}
    .progressTxt{margin-top:6px;color:var(--sub);font-size:12px}
  </style>




  <link id="kill-history-global" rel="stylesheet" href="/static/kill-history.css">
  <script id="kill-history-js" src="/static/kill-history.js" defer></script>
  <link rel="stylesheet" href="/static/css/history-ui.css">
</head>
<body>
<div class="wrap">
  <div class="nav">
    <h1>AutoPoster</h1>
    <div id="credits" class="pill">Credits: —</div>
    <div class="tabs">
      <div class="tab active" data-view="products">Προϊόντα</div>
      <div class="tab" data-view="editor">Editor</div>
      <div class="tab" data-view="history">Ιστορικό</div>
    </div>
    <div style="margin-left:auto" class="row">
      <button class="btn" id="syncBtn">Συγχρονισμός</button>
      <button class="btn" id="subsBtn">Συνδρομή</button>
      <button class="btn" id="buyBtn">Αγορά Credits</button>
      <button class="btn bad" id="logoutBtn">Έξοδος</button>
    </div>
  </div>

  <div id="noToken" class="alert" style="display:none">Δεν βρέθηκε token. Άνοιξε τη σελίδα με <code>?token=JWT</code> ή κάνε login.</div>

  <section id="view-products">
    <h3 class="secTitle">Προϊόντα</h3>
    <div class="row" style="justify-content:space-between;align-items:center">
      <div class="row">
        <span class="small">Κατηγορία</span>
        <select id="catFilter" class="select">
          <option value="all">Όλες</option>
          <option>Ρούχα</option>
          <option>Παπούτσια</option>
          <option>Ηλεκτρονικά</option>
          <option>Αξεσουάρ</option>
        </select>
      </div>
      <div class="small">Force Demo: το grid δείχνει demo προϊόντα από <code>/static/demo/</code></div>
    </div>

    <div class="carouselWrap" style="margin-top:10px">
      <div class="arrow left"><div class="a" id="pLeft">◀</div></div>
      <div class="arrow right"><div class="a" id="pRight">▶</div></div>
      <div id="prodStrip" class="hscroll"></div>
    </div>
  </section>

  <section id="view-editor" style="display:none">
    <h3 class="secTitle">Editor</h3>

    <div id="post-controls" style="display:flex; gap:1rem; align-items:flex-end; flex-wrap:wrap; margin:.5rem 0;">
      <label>Τύπος Post
        <span class="help">Static=εικόνα • Carousel=πολλαπλές • Video=mp4</span><br>
        <select id="modeTop" class="select">
          <option value="normal">Static</option>
          <option value="carousel">Carousel</option>
          <option value="video">Video</option>
        </select>
      </label>

      <label>Πλατφόρμα
        <span class="help">Ο λόγος πλευρών ορίζεται αυτόματα</span><br>
        <select id="platformTop" class="select">
          <option>instagram</option>
          <option>facebook</option>
          <option>tiktok</option>
          <option>linkedin</option>
        </select>
      </label>

      <label>Ύφος
        <span class="help">Κανονικό / Χιουμοριστικό / Επαγγελματικό</span><br>
        <select id="styleTop" class="select">
          <option value="normal">Κανονικό</option>
          <option value="humor">Χιουμοριστικό</option>
          <option value="pro">Σοβαρό/Επαγγελματικό</option>
        </select>
      </label>

      <!-- Κρυφά βοηθητικά -->
      <label id="image-url-wrap" style="display:none">Εικόνα (relative):
        <input id="image_url" type="text" placeholder="/static/demo/outfit1.webp" style="min-width:280px">
      </label>
      <label id="images-wrap" style="display:none">Εικόνες (μία ανά γραμμή):
        <textarea id="images" rows="3" placeholder="/static/demo/outfit1.webp
/static/demo/shoes1.webp" style="min-width:320px"></textarea>
      </label>
      <label id="fps-wrap" style="display:none">FPS:
        <input id="fps" type="number" value="30" min="15" max="60" step="1">
      </label>
      <label id="duration-wrap" style="display:none">Διάρκεια (s):
        <input id="duration" type="number" value="12" min="5" max="30" step="1">
      </label>

      <!-- ΝΕΟ: BGM επιλογές (εμφανίζονται σε Video/Carousel) -->
      <div id="bgm-wrap" class="col" style="display:none">
        <label class="row small" style="gap:8px;align-items:center">
          <input id="addBgm" type="checkbox" checked/> Πρόσθεσε μουσική (BGM)
        </label>
        <label class="row small" style="gap:8px;align-items:center">
          Ένταση <input id="bgmVol" type="range" min="0" max="100" value="15">
        </label>
      </div>
    </div>

    <div class="split">
      <div class="card">
        <div class="pad col" style="gap:10px">
          <div class="row" style="gap:10px;align-items:flex-start">
            <img id="selImg" src="" alt="" style="width:110px;height:110px;object-fit:cover;border-radius:10px;background:#fff"/>
            <div class="col" style="flex:1">
              <div class="switch" id="rendererSwitch">
                <div class="opt active" data-r="template">Template</div>
                <div class="opt" data-r="ai">AI Visual</div>
              </div>
              <div class="row" style="gap:8px">
                <div class="pill">Facebook</div>
                <div class="pill">Instagram</div>
                <div class="pill">TikTok</div>
                <div class="pill">LinkedIn</div>
              </div>
            </div>
          </div>

          <div class="row" style="gap:10px">
            <input id="title" class="input" placeholder="Τίτλος" style="flex:1"/>
            <input id="newPrice" class="input" placeholder="Τιμή (€)" style="width:120px"/>
            <label class="row small" style="gap:6px"><input type="checkbox" id="hasDiscount"/> Έκπτωση</label>
            <input id="oldPrice" class="input" placeholder="Παλιά τιμή (€)" style="width:120px;display:none"/>
          </div>

          <input id="imageUrl" class="input" placeholder="Κεντρική εικόνα (URL) — αν λείπει, χρησιμοποιείται του προϊόντος"/>
          <div class="row">
            <input id="brandLogo" type="file" class="file" accept="image/*"/>
            <input id="extraImages" type="file" class="file" accept="image/*" multiple/>
          </div>
          <div class="small">* Λογότυπο/επιπλέον φωτογραφίες βελτιώνουν το αποτέλεσμα.</div>

          <div class="col">
            <div class="row" style="align-items:center;gap:6px">
              <input id="purchaseUrl" class="input" placeholder="Link αγοράς (URL)" title="Αν συμπληρωθεί, θα προστεθεί QR με shortlink αυτόματα στο post."/>
              <span class="small" style="opacity:.85" title="Αν συμπληρωθεί, θα προστεθεί QR με shortlink αυτόματα στο post.">ⓘ</span>
            </div>
            <div class="help">Αν βάλεις URL εδώ, το σύστημα δημιουργεί shortlink & QR <b>αυτόματα</b> στο post.</div>
          </div>

          <input id="cta" class="input" placeholder="CTA label" value="Αγορά τώρα"/>

          <div id="tplOpts" class="row" style="gap:10px; display:none">
            <select id="postStyle" class="select">
              <option value="normal">Κανονικό</option>
              <option value="humor">Χιουμοριστικό</option>
              <option value="pro">Σοβαρό/Επαγγελματικό</option>
            </select>
            <select id="platform" class="select">
              <option>instagram</option>
              <option>facebook</option>
              <option>tiktok</option>
              <option>linkedin</option>
            </select>
            <select id="ratio" class="select">
              <option value="1:1">1:1</option>
              <option value="4:5">4:5</option>
              <option value="9:16">9:16</option>
            </select>
            <select id="template" class="select">
              <option value="clean">clean</option>
              <option value="bold">bold</option>
              <option value="minimal">minimal</option>
            </select>
          </div>

          <div id="aiOpts" class="col" style="display:none">
            <textarea id="aiPrompt" class="input" rows="3" placeholder="AI prompt"></textarea>
            <div class="row">
              <select id="aiStyle" class="select">
                <option value="photorealistic">photorealistic</option>
                <option value="illustration">illustration</option>
                <option value="minimal">minimal</option>
                <option value="neon">neon</option>
              </select>
              <label class="row small" style="gap:6px;align-items:center">
                Strength <input id="aiStrength" type="range" min="1" max="10" value="6"/>
              </label>
            </div>
            <div class="alert">AI Visual backend WIP — Preview/Commit απενεργοποιημένα εδώ.</div>
          </div>

          <div class="row" style="gap:8px;justify-content:flex-end">
            <button class="btn" id="previewBtn"><span class="spin" id="spinPrev" style="display:none"></span>Preview</button>
            <button class="btn ok" id="commitBtn" disabled><span class="spin" id="spinCommit" style="display:none"></span>Commit (−1 credit)</button>
            <button class="btn" id="dlBtn" disabled>Λήψη PNG</button>
            <button class="btn" id="shareBtn" disabled>Κοινοποίηση</button>
          </div>
          <div class="small">Δημιουργήθηκε Post: <span id="committedAt" class="small">—</span></div>
        </div>
      </div>

      <div class="card">
        <div class="pad">
          <div class="secTitle">Preview</div>
          <div id="previewBox" class="previewBox"><span class="small">Κάνε Preview για να εμφανιστεί εδώ η εικόνα</span></div>

          <!-- ΝΕΟ: Progress όσο περιμένουμε το mp4 -->
          <div id="progressWrap" style="display:none">
            <div class="progress"><div class="bar"></div></div>
            <div id="progressTxt" class="progressTxt">Επεξεργασία βίντεο…</div>
          </div>

          <div id="shortlinkBox" class="small" style="display:none;margin-top:8px">
            Short URL: <a id="shortUrlA" href="#" target="_blank" rel="noopener"></a>
          </div>
          <div id="image-check-box" style="display:none;margin-top:12px;padding:12px;border:1px solid #1f2937;border-radius:10px;background:#111827;color:#e5e7eb">
            <div style="font-weight:600;margin-bottom:6px">Έλεγχος εικόνας</div>
            <div id="ic-category">Κατηγορία: —</div>
            <div id="ic-quality">Ποιότητα: —</div>
            <div id="ic-bg">Φόντο: —</div>
            <div id="ic-sugg" style="margin-top:6px">Προτάσεις: —</div>
            <div id="ic-meta" class="muted" style="margin-top:6px;font-size:12px;color:#9ca3af"></div>
          </div>
        </div>
        <div class="pad">
          <div class="secTitle">Ιστορικό (τελευταία 10)</div>
          <div class="carouselWrap">
            <div class="arrow left"><div class="a" id="hLeft">◀</div></div>
            <div class="arrow right"><div class="a" id="hRight">▶</div></div>
            <div id="hist" class="hscroll"></div>
          </div>
        </div>
      </div>
    </div>
  </section>

  <section id="view-history" style="display:none">
    <h3 class="secTitle">Ιστορικό</h3>
    <div class="carouselWrap">
      <div class="arrow left"><div class="a" id="HLeft">◀</div></div>
      <div class="arrow right"><div class="a" id="HRight">▶</div></div>
      <div id="histBig" class="hscroll"></div>
    </div>
  </section>
</div>

<script>
  const qs = new URLSearchParams(location.search);
  const TOK_KEY = 'token';
  (function(){ const qp=qs.get('token'); if(qp){ localStorage.setItem(TOK_KEY, qp); }})();
  const getToken=()=>localStorage.getItem(TOK_KEY)||'';
  const setToken=t=>{ if(t) localStorage.setItem(TOK_KEY,t); };
  if(!getToken()) document.getElementById('noToken').style.display='block';

  async function refreshToken(){
    try{ const r=await fetch('/token',{method:'POST'}); if(!r.ok) throw 0; const j=await r.json(); if(j?.access_token) setToken(j.access_token);}catch{}
  }
  async function apiFetch(path,opts={},retry=true){
    const h=new Headers(opts.headers||{}); const tk=getToken();
    if(tk) h.set('Authorization','Bearer '+tk);
    if(opts.body && !h.has('Content-Type')) h.set('Content-Type','application/json');
    const r=await fetch(path,{...opts,headers:h});
    if(r.status===401 && retry){ await refreshToken(); return apiFetch(path,opts,false); }
    return r;
  }

  const $=s=>document.querySelector(s);
  const el=(t,c)=>{const n=document.createElement(t); if(c) n.className=c; return n;}
  const views={products:$('#view-products'),editor:$('#view-editor'),history:$('#view-history')};
  document.querySelectorAll('.tab').forEach(t=>{
    t.onclick=()=>{document.querySelectorAll('.tab').forEach(x=>x.classList.remove('active')); t.classList.add('active');
      Object.values(views).forEach(v=>v.style.display='none'); views[t.dataset.view].style.display='block'; if(t.dataset.view==='history') loadHistoryBig();};
  });

  async function loadCredits(){
    if(!getToken()) return;
    try{
      const r=await apiFetch('/me/credits',{method:'GET'}); const j=await r.json();
      const elC=$('#credits'); const n=j.credits??'—'; elC.textContent='Credits: '+n;
      if(typeof n==='number' && n<10){elC.style.background='#7f1d1d';elC.style.color='#ffe4e6';elC.style.border='1px solid #991b1b';}
      else{elC.style.background='#223046';elC.style.color='#b9c7dc';elC.style.border='';}
    }catch{}
  }

  const DEMO=[
    {id:'p1',cat:'Παπούτσια',title:'Sneakers Alpha',price:'69.00',img:'/static/demo/shoes1.webp'},
    {id:'p2',cat:'Ρούχα',title:'Outfit Black',price:'149.00',img:'/static/demo/outfit1.webp'},
    {id:'p3',cat:'Ηλεκτρονικά',title:'Laptop',price:'799.00',img:'/static/demo/laptop.jpg'},
    {id:'p4',cat:'Παπούτσια',title:'Runner Red',price:'89.00',img:'/static/static/demo/shoes2.webp'},
    {id:'p5',cat:'Παπούτσια',title:'Sneakers White',price:'79.00',img:'/static/demo/shoes3.jpg'},
    {id:'p6',cat:'Ρούχα',title:'Outfit Grey',price:'139.00',img:'/static/static/demo/outfit1.webp'},
  ];
  const catEl=$('#catFilter');
  function productCard(p){
    const c=el('div','card prodCard'); const im=el('img'); im.src=p.img; im.alt=p.title; c.appendChild(im);
    const pad=el('div','prodPad'); c.appendChild(pad);
    pad.appendChild(Object.assign(el('div','small'),{textContent:p.cat}));
    pad.appendChild(Object.assign(el('div'),{textContent:p.title}));
    pad.appendChild(Object.assign(el('div','small'),{textContent:'€ '+p.price}));
    const b=el('button','btn'); b.textContent='Επιλογή'; b.onclick=()=>selectProduct(p); pad.appendChild(b);
    return c;
  }
  function loadProducts(){ const strip=$('#prodStrip'); strip.innerHTML=''; const cat=catEl.value;
    DEMO.filter(p=>cat==='all'||p.cat===cat).forEach(p=>strip.appendChild(productCard(p))); }
  catEl.onchange=loadProducts;

  function firstCardWidth(cont){ const card=cont.querySelector('.prodCard'); const styles=getComputedStyle(cont);
    const gap=parseInt(styles.columnGap||styles.gap||'12',10)||12; return (card?card.getBoundingClientRect().width:220)+gap; }
  function attachArrows(Lid,Rid,Cid){ const L=$(Lid),R=$(Rid),C=$(Cid); const step=()=>firstCardWidth(C);
    L.onclick=()=>C.scrollBy({left:-step(),behavior:'smooth'}); R.onclick=()=>C.scrollBy({left:step(),behavior:'smooth'}); }
  attachArrows('#pLeft','#pRight','#prodStrip');

  let renderer='template'; let lastPreview={id:'',absUrl:'',relUrl:''};

  function selectProduct(p){
    document.querySelector('.tab.active').classList.remove('active');
    document.querySelector('.tab[data-view="editor"]').classList.add('active');
    Object.values(views).forEach(v=>v.style.display='none'); views.editor.style.display='block';

    $('#selImg').src=p.img;
    if(!$('#imageUrl').value) $('#imageUrl').value=p.img;
    $('#image_url').value=p.img; $('#images').value=p.img;
    if(!$('#title').value) $('#title').value=p.title;
    if(!$('#newPrice').value) $('#newPrice').value=p.price;
    if(p.purchase_url) $('#purchaseUrl').value=p.purchase_url;

    lastPreview={id:'',absUrl:'',relUrl:''};
    $('#previewBox').innerHTML='<span class="small">Κάνε Preview για να εμφανιστεί εδώ η εικόνα</span>';
    $('#shortlinkBox').style.display='none';
    $('#commitBtn').disabled=true; $('#dlBtn').disabled=true; $('#shareBtn').disabled=true;

    updateModeFields();
  }

  document.querySelectorAll('#rendererSwitch .opt').forEach(o=>{
    o.onclick=()=>{ document.querySelectorAll('#rendererSwitch .opt').forEach(x=>x.classList.remove('active'));
      o.classList.add('active'); renderer=o.dataset.r; $('#tplOpts').style.display='none';
      $('#aiOpts').style.display= renderer==='ai' ? '' : 'none'; const ai=renderer==='ai';
      $('#previewBtn').disabled=ai; $('#commitBtn').disabled=true; };
  });
  $('#hasDiscount').onchange=()=>{ $('#oldPrice').style.display=$('#hasDiscount').checked?'':''; };

  const abs2rel=u=>u.replace(/^https?:\/\/[^/]+/,''); const fmtTime=s=>{try{return new Date(s).toLocaleString();}catch{return s||'—';}};
  const RATIO_BY_PLATFORM={instagram:'4:5',facebook:'1:1',linkedin:'1:1',tiktok:'9:16'};

  // ==== Ορατότητα πεδίων ανά mode (χωρίς αλλαγή layout)
  function updateModeFields(){
    const mode=$('#modeTop').value;
    $('#image-url-wrap').style.display = (mode==='normal') ? '' : 'none';
    $('#images-wrap').style.display    = (mode!=='normal') ? '' : 'none';
    $('#fps-wrap').style.display       = (mode==='video') ? '' : 'none';
    $('#duration-wrap').style.display  = (mode==='video') ? '' : 'none';
    $('#bgm-wrap').style.display       = (mode!=='normal') ? '' : 'none';
  }
  $('#modeTop').addEventListener('change', updateModeFields);
  updateModeFields();

  // ==== ΝΕΟ: helper για να περιμένουμε το mp4 (HEAD 200) + progress
  async function waitForAsset(url, {timeoutMs=30000, intervalMs=600}={}){
    const start=Date.now();
    while(Date.now()-start < timeoutMs){
      try{
        const res=await fetch(url + (url.includes('?')?'&':'?') + 'cb=' + Date.now(), {method:'HEAD',cache:'no-store'});
        if(res.ok) return true;
      }catch(_){}
      await new Promise(r=>setTimeout(r, intervalMs));
    }
    return false;
  }
  function showProgress(on, txt){
    const wrap=$('#progressWrap'); if(!wrap) return;
    wrap.style.display = on ? '' : 'none';
    if(txt) $('#progressTxt').textContent = txt;
  }

  async function doPreview(){
    const modeTop=$('#modeTop').value;
    if(modeTop!=='normal'){ return pcRender(); }
    if(renderer!=='template'){ alert('AI Visual WIP'); return; }

    const imgIn=($('#imageUrl').value||$('#selImg').src||'/static/demo/outfit1.webp').trim();
    const img=imgIn.startsWith('http')?abs2rel(imgIn):imgIn;
    const platform=$('#platformTop').value;
    const ratio=RATIO_BY_PLATFORM[platform]||'1:1';
    const hasDisc=$('#hasDiscount').checked;
    const targetUrl=($('#purchaseUrl').value||'').trim();

    const payload={
      template:"img_basic_promo",
      platform, ratio,
      mapping:{
        title:$('#title').value||'Demo Προϊόν',
        price:$('#newPrice').value||'',
        old_price:hasDisc?($('#oldPrice').value||''):'',
        discount_badge:hasDisc?'-20%':'',
        image_url:img,
        cta:$('#cta').value||'Αγορά τώρα'
      },
      watermark:true,
      return_absolute_url:true
    };
    if(targetUrl){ payload.qr=true; payload.target_url=targetUrl; }

    $('#previewBtn').disabled=true; $('#commitBtn').disabled=true; $('#spinPrev').style.display='inline-block';
    try{
      const r=await apiFetch('/previews/render',{method:'POST',body:JSON.stringify(payload)});
      const j=await r.json(); if(!r.ok) throw new Error(j.detail||'render failed');
      const abs=j.absolute_url||j.preview_url||j.url||''; const rel=abs2rel(abs);
      lastPreview={id:(j.preview_id||j.id||''),absUrl:abs,relUrl:rel};
      const im=el('img'); im.src=rel; $('#previewBox').innerHTML=''; $('#previewBox').appendChild(im);
      if(j.short_url){ const a=document.getElementById('shortUrlA'); a.textContent=j.short_url; a.href=j.short_url; $('#shortlinkBox').style.display=''; }
      else{ $('#shortlinkBox').style.display='none'; }
      $('#dlBtn').disabled=false; $('#shareBtn').disabled=false; $('#commitBtn').disabled=false;
      loadHistory(); renderImageCheck(extractImageCheck(j));
    }catch(e){ alert('Render error: '+e.message); }
    finally{ $('#spinPrev').style.display='none'; $('#previewBtn').disabled=false; }
  }

  async function doCommit(){
    const modeTop=$('#modeTop').value;
    if(modeTop!=='normal'){ return pcCommit(); }
    if(renderer!=='template'){ alert('AI Visual WIP'); return; }
    if(!lastPreview.relUrl){ alert('Κάνε πρώτα Preview.'); return; }
    $('#commitBtn').disabled=true; $('#spinCommit').style.display='inline-block';
    const body= lastPreview.id ? {preview_id:lastPreview.id,preview_url:lastPreview.relUrl} : {preview_url:lastPreview.relUrl};
    try{
      const r=await apiFetch('/previews/commit',{method:'POST',body:JSON.stringify(body)}); const j=await r.json();
      if(!r.ok) throw new Error(j.detail||'commit failed');
      const committed=j.absolute_url||j.committed_url||''; $('#committedAt').textContent=new Date().toLocaleString();
      if(committed){ $('#dlBtn').onclick=()=>window.open(committed,'_blank'); }
      loadCredits(); loadHistory(); loadHistoryBig(); alert('OK: Post δημιουργήθηκε.');
    }catch(e){ alert('Commit error: '+e.message); }
    finally{ $('#spinCommit').style.display='none'; $('#commitBtn').disabled=false; }
  }
  $('#previewBtn').onclick=doPreview; $('#commitBtn').onclick=doCommit;

  // ===== Carousel/Video builder (χειρουργικό preflight + short_url εμφάνιση + video wait + BGM)
  (function(){
    function buildPayload(){
      const mode=document.getElementById('modeTop').value;  // normal | carousel | video
      const platform=document.getElementById('platformTop').value;
      const ratio=RATIO_BY_PLATFORM[platform]||'1:1';
      const base={ platform, ratio, mode };

      if(mode==='normal'){
        const url=(document.getElementById('image_url').value||document.getElementById('imageUrl').value||document.getElementById('selImg').src||'').trim();
        if(!url || !url.startsWith('/static/')) throw new Error('Δώσε relative path που να ξεκινά με /static/');
        return { ...base, image_url:url };
      }

      // common: collect images
      let lines=(document.getElementById('images').value||'').split('\n').map(s=>s.trim()).filter(Boolean);
      if(lines.length===0){
        const one=(document.getElementById('image_url').value||document.getElementById('imageUrl').value||document.getElementById('selImg').src||'').trim();
        if(one) lines=[one];
      }
      if(lines.length===0) throw new Error('Δώσε τουλάχιστον μία εικόνα');
      if(lines.some(u=>!u.startsWith('/static/'))) throw new Error('Όλες οι εικόνες πρέπει να είναι /static/ paths');

      // BGM flags
      const metaExtras={};
      const useBgm = document.getElementById('addBgm').checked;
      const vol = parseInt(document.getElementById('bgmVol').value||'15',10)/100;
      if(useBgm){ metaExtras.bgm=true; metaExtras.bgm_volume=vol; }

      if(mode==='carousel'){
        return { ...base, meta: { images: lines, ...metaExtras } };
      }

      // video
      const fps=parseInt(document.getElementById('fps').value||'30',10);
      const duration=parseFloat(document.getElementById('duration').value||'12');
      return { ...base, meta: { images: lines, fps: fps, duration_sec: duration, ...metaExtras } };
    }

    async function pcRender(){
      try{
        const body=buildPayload();
        const targetUrl=(document.getElementById('purchaseUrl').value||'').trim();
        if(targetUrl){ body.qr=true; body.target_url=targetUrl; }
        const r=await apiFetch('/previews/render',{method:'POST',body:JSON.stringify(body)});
        const j=await r.json();
        if(!r.ok){
          if(r.status===422 && j?.detail?.error==='missing_images'){
            alert('Λείπουν αρχεία:\n'+(j.detail.missing||[]).join('\n'));
            return;
          }
          throw new Error(j.detail||r.status);
        }

        const abs=j.absolute_url||j.preview_url||j.url||''; const rel=abs2rel(abs);
        lastPreview={id:(j.preview_id||j.id||''),absUrl:abs,relUrl:rel};

        // Πάντα βάζουμε αμέσως το JPG στο preview
        const box=document.getElementById('previewBox');
        box.innerHTML=''; const ph=el('img'); ph.src=rel; box.appendChild(ph);

        // Shortlink box
        if(j.short_url){
          const a=document.getElementById('shortUrlA'); a.textContent=j.short_url; a.href=j.short_url;
          document.getElementById('shortlinkBox').style.display='';
        }else{
          document.getElementById('shortlinkBox').style.display='none';
        }

        // Αν είναι VIDEO, περίμενε το mp4 και αντικατάστησε
        const plan=j.plan||{};
        if(plan.type==='video' && plan.video_url){
          showProgress(true,'Επεξεργασία βίντεο…');
          const ok=await waitForAsset(plan.video_url,{timeoutMs:30000,intervalMs:600});
          showProgress(false);
          if(ok){
            const v=document.createElement('video');
            v.src=plan.video_url + (plan.video_url.includes('?')?'&':'?') + 'cb=' + Date.now();
            v.controls=true; v.playsInline=true; v.muted=true; v.style.width='100%'; v.style.maxHeight='420px';
            box.innerHTML=''; box.appendChild(v);
            try{ v.play().catch(()=>{}); }catch(_){}
          }else{
            console.warn('Video not ready (404). Kept JPG preview.');
          }
        }

        document.getElementById('commitBtn').disabled=false;
        renderImageCheck(extractImageCheck(j));
      }catch(e){ alert('Render error: '+e.message); }
    }

    async function pcCommit(){
      try{
        if(!lastPreview.relUrl) throw new Error('Κάνε πρώτα Preview');
        const r=await apiFetch('/previews/commit',{method:'POST',body:JSON.stringify({ preview_url:lastPreview.relUrl })});
        const j=await r.json(); if(!r.ok) throw new Error(j.detail||j.status);
        alert('Commit OK'); loadCredits(); loadHistory(); loadHistoryBig();
      }catch(e){ alert('Commit error: '+e.message); }
    }

    window.pcRender=pcRender; window.pcCommit=pcCommit;
  })();

  async function loadHistory(){
    if(!getToken()) return;
    try{
      const r=await apiFetch('/previews/committed?limit=10',{method:'GET'}); const j=await r.json();
      const list=j.committed||j.images||j.results||j.items||[];
      const norm=list.map(x=> typeof x==='string' ? {url:abs2rel(x),created_at:null}
        : {url:abs2rel(x.absolute_url||x.url||x.final_url||''),created_at:(x.created_at||x.time||null)}).filter(o=>o.url);
      const box=$('#hist'); box.innerHTML='';
      norm.forEach(o=>{ const a=el('a'); a.href=o.url; a.target='_blank';
        const im=el('img'); im.src=o.url; im.style.cssText='height:90px;border-radius:10px;background:#fff';
        if(o.created_at) im.title=fmtTime(o.created_at); a.appendChild(im); box.appendChild(a); });
    }catch{}
  }
  async function loadHistoryBig(){
    if(!getToken()) return;
    try{
      const r=await apiFetch('/previews/committed?limit=20',{method:'GET'}); const j=await r.json();
      const list=j.committed||j.images||j.results||j.items||[];
      const norm=list.map(x=> typeof x==='string' ? {url:abs2rel(x),created_at:null}
        : {url:abs2rel(x.absolute_url||x.url||x.final_url||''),created_at:(x.created_at||x.time||null)}).filter(o=>o.url);
      const box=$('#histBig'); box.innerHTML='';
      norm.forEach(o=>{ const wrap=document.createElement('div'); wrap.style.cssText='display:flex;flex-direction:column;align-items:flex-start;gap:4px';
        const a=el('a'); a.href=o.url; a.target='_blank'; const im=el('img'); im.src=o.url; im.style.cssText='height:150px;border-radius:12px;background:#fff';
        const cap=el('div','small'); cap.textContent=o.created_at?fmtTime(o.created_at):'—';
        a.appendChild(im); wrap.appendChild(a); wrap.appendChild(cap); box.appendChild(wrap); });
    }catch{}
  }
  attachArrows('#hLeft','#hRight','#hist'); attachArrows('#HLeft','#HRight','#histBig');

  document.getElementById('logoutBtn').onclick=()=>{ localStorage.removeItem(TOK_KEY); location.href='/auth.html'; };
  document.getElementById('syncBtn').onclick=()=>alert('Ρυθμίσεις Woo — WIP');
  document.getElementById('subsBtn').onclick=()=>alert('Συνδρομή — WIP');
  document.getElementById('buyBtn').onclick=()=>alert('Αγορά Credits — WIP');

  loadCredits(); loadProducts(); loadHistory();

  function renderImageCheck(ic){
    const box=document.getElementById('image-check-box'); if(!box) return;
    if(!ic){ box.style.display='none'; return; }
    const cat=ic.category??'—', q=ic.quality??'unknown', bg=ic.background??'unknown', sug=Array.isArray(ic.suggestions)?ic.suggestions:[], meta=ic.meta||{};
    const qColor=q==='ok'?'#10b981':(q==='low'?'#ef4444':'#9ca3af'); const bgColor=bg==='clean'?'#10b981':(bg==='busy'?'#f59e0b':'#9ca3af');
    document.getElementById('ic-category').textContent=`Κατηγορία: ${cat}`;
    document.getElementById('ic-quality').innerHTML=`Ποιότητα: <span style="color:${qColor}">${q}</span>`;
    document.getElementById('ic-bg').innerHTML=`Φόντο: <span style="color:${bgColor}">${bg}</span>`;
    document.getElementById('ic-sugg').innerHTML=`Προτάσεις: ${sug.length?sug.map(s=>`<span style="display:inline-block;background:#1f2937;border:1px solid #374151;border-radius:999px;padding:4px 8px;margin-right:6px;margin-top:4px">${s}</span>`).join(''):'—'}`;
    document.getElementById('ic-meta').textContent=`meta: ${JSON.stringify(meta)}`; box.style.display='block';
  }
  function extractImageCheck(resp){ if(resp?.plan?.image_check) return resp.plan.image_check; if(resp?.image_check) return resp.image_check; return null; }

  setInterval(()=>{ refreshToken(); }, 10*60*1000);
</script>
<script>(function(){
const token=new URLSearchParams(location.search).get("token");
async function loadHistory(){
  try{
    const r=await fetch("/previews/committed?limit=60",{headers:{Authorization:`Bearer ${token}`}});
    const data=await r.json();
    const items=Array.isArray(data)?data:(data.items||[]);
    let root=document.getElementById("history-grid")||document.querySelector("[data-history-grid]")||document.querySelector("#history");
    if(!root){ root=document.createElement("div"); root.id="history-grid"; root.setAttribute("data-history-grid","1"); root.style.cssText="display:grid;grid-template-columns:repeat(auto-fill,160px);gap:10px;padding:12px"; (document.querySelector("[data-history-anchor]")||document.body).appendChild(root);} 
    root.innerHTML="";
    for(const it of items){ const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) continue;
      const a=document.createElement("a"); a.href=src; a.target="_blank"; a.style.cssText="display:block;width:160px;height:160px;overflow:hidden;border-radius:10px;border:1px solid #333;background:#111";
      const img=new Image(); img.src=src; img.width=160; img.height=160; img.loading="lazy"; img.style.objectFit="cover";
      a.appendChild(img); root.appendChild(a);} 
  }catch(e){ console.error("history load failed", e); }
}
document.addEventListener("DOMContentLoaded", loadHistory);
window.loadHistory=loadHistory;
})();</script>
<style id="history-ui-style">
#recent-history{display:flex;gap:8px;flex-wrap:wrap;margin-top:10px}
#recent-history a{width:88px;height:88px;display:block;border-radius:10px;overflow:hidden;border:1px solid #333;background:#111}
#recent-history a img{width:100%;height:100%;object-fit:cover}
#dashboard-history-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px;padding:12px}
#dashboard-history-grid a{aspect-ratio:1/1;display:block;border-radius:12px;overflow:hidden;background:#111;border:1px solid #333;transition:transform .08s ease}
#dashboard-history-grid a:hover{transform:scale(1.02)}
.history-hidden{display:none!important}
</style>
<script id="history-ui-script">(function(){
const token=new URLSearchParams(location.search).get("token");
async function fetchCommitted(limit=60){
  const r=await fetch(`/previews/committed?limit=${limit}`,{headers:{Authorization:`Bearer ${token}`}});
  const j=await r.json();
  return Array.isArray(j)?j:(j.items||[]);
}
function byText(txt){return [...document.querySelectorAll("*" )].find(el=>el.childElementCount===0 && (el.textContent||"").includes(txt));}
function ensureRecentStrip(){
  // Προσπάθησε να βρεις το panel του preview (κείμενο οδηγίας στα Ελληνικά)
  let anchor=byText("Κάνε Preview για να εμφανιστεί εδώ η εικόνα");
  if(!anchor){
    // fallback: βάλε το strip κοντά στα κουμπιά Commit
    const btn=[...document.querySelectorAll("button")].find(b=>/commit/i.test(b.textContent||""));
    anchor = btn? btn.parentElement : null;
  }
  if(!anchor){ return null; }
  let strip=document.getElementById("recent-history");
  if(!strip){ strip=document.createElement("div"); strip.id="recent-history"; anchor.parentElement.insertBefore(strip, anchor.nextSibling); }
  return strip;
}
function hideOldGrid(){
  const old=document.querySelector("#history-grid,[data-history-grid]");
  if(old){ old.classList.add("history-hidden"); }
}
function isHistoryPage(){
  // crude: αν υπάρχει κουμπί/heading με Ιστορικό ενεργό ή url περιέχει history
  if(location.href.toLowerCase().includes("istor")) return true;
  const h=[...document.querySelectorAll("h1,h2,nav a,button")].some(el=>/Ιστορικ/i.test(el.textContent||""));
  return h;
}
async function renderRecent(){
  const strip=ensureRecentStrip(); if(!strip) return;
  const items=await fetchCommitted(8);
  strip.innerHTML="";
  items.slice(0,5).forEach(it=>{
    const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) return;
    const a=document.createElement("a"); a.href=src; a.target="_blank";
    const img=new Image(); img.loading="lazy"; img.src=src; a.appendChild(img);
    strip.appendChild(a);
  });
}
async function renderHistoryPage(){
  const containerId="dashboard-history-grid";
  let root=document.getElementById(containerId);
  if(!root){
    // φτιάξε container κάτω από το κύριο περιεχόμενο
    const anchor=document.querySelector("[data-history-anchor]") || document.body;
    root=document.createElement("div"); root.id=containerId; anchor.appendChild(root);
  }
  const items=await fetchCommitted(60);
  root.innerHTML="";
  for(const it of items){
    const src=it.absolute_url||it.post_url||it.url||it.preview_url; if(!src) continue;
    const a=document.createElement("a"); a.href=src; a.target="_blank";
    const img=new Image(); img.loading="lazy"; img.src=src; img.style.width="100%"; img.style.height="100%"; img.style.objectFit="cover";
    a.appendChild(img); root.appendChild(a);
  }
}
async function boot(){
  hideOldGrid();
  if(isHistoryPage()) { await renderHistoryPage(); }
  else { await renderRecent(); }
}
document.addEventListener("DOMContentLoaded", boot);
window.loadHistory=boot;
})();</script>


</body>
</html>
