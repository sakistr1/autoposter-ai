(()=>{try{
  const u=new URL(location.href); const tk=u.searchParams.get('token');
  if(tk) localStorage.setItem('autoposter_token',tk);
  const getT=()=>localStorage.getItem('autoposter_token')||'';
  const _f=window.fetch;
  window.fetch=(i,o)=>{o=o||{};o.headers=new Headers(o.headers||{});
    const t=getT(); if(t && !o.headers.has('Authorization')) o.headers.set('Authorization','Bearer '+t);
    return _f(i,o);
  };
}catch(e){console.warn('auth patch failed',e);}})();
