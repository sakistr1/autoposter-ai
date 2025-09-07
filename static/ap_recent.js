(()=>{try{
  const u=new URL(location.href); const tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token', tk);
  const token=tk||localStorage.getItem('autoposter_token')||'';
  const headers= token? {Authorization:`Bearer ${token}`} : {};

  // Ζωγράφισε ΜΟΝΟ αν υπάρχει ρητό anchor
  const anchor=document.getElementById('history-anchor');
  if(!anchor) return;

  let strip=document.getElementById('recent-strip');
  if(!strip){ strip=document.createElement('div'); strip.id='recent-strip'; anchor.replaceChildren(strip); }
  else { strip.textContent=''; }

  fetch('/previews/committed?limit=5',{headers})
    .then(r=>r.ok?r.json():[])
    .then(list=>{
      list.forEach(x=>{
        const id=x.id;
        const href=x.absolute_url||x.post_url||`/post_${id}.jpg`;
        const src=x.thumb_url||x.post_url||`/post_${id}.jpg`;
        const a=document.createElement('a'); a.href=href; a.target='_blank';
        const img=document.createElement('img'); img.loading='lazy'; img.alt=`post ${id}`; img.src=src;
        a.appendChild(img); strip.appendChild(a);
      });
    }).catch(()=>{});
}catch(e){console.warn('ap_recent failed',e);}})();
