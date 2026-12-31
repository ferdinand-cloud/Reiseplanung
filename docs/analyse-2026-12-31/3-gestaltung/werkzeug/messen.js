// Läuft in der Seite. window.__base() merkt den Ausgangszustand, window.__pruefen() misst die sichtbare Ansicht.
(function(){
function vis(e){ if(!e||e.closest('[hidden]')) return false; var cs=getComputedStyle(e), r=e.getBoundingClientRect(); return r.width>1&&r.height>1&&cs.visibility!=='hidden'&&cs.display!=='none'&&+cs.opacity>0.05&&r.bottom>0&&r.right>0&&r.top<innerHeight&&r.left<innerWidth; }
function d(e){ if(!e) return ''; var c=typeof e.className==='string'?e.className.trim().split(/\s+/).filter(Boolean).slice(0,3).join('.'):''; var a=e.getAttribute&&e.getAttribute('data-act'); return e.tagName.toLowerCase()+(e.id?'#'+e.id:'')+(c?'.'+c:'')+(a?'[act='+a+']':''); }
function pfad(e){ var p=[],n=e; for(var i=0;i<4&&n&&n!==document.body;i++){ p.unshift(d(n)); if(n.id) break; n=n.parentElement; } return p.join(' > '); }
function oben(e){ // liegt das Element an seiner Mitte wirklich oben (nicht verdeckt)?
  var r=e.getBoundingClientRect(), x=Math.min(innerWidth-1,Math.max(0,(r.left+r.right)/2)), y=Math.min(innerHeight-1,Math.max(0,(r.top+r.bottom)/2));
  var h=document.elementFromPoint(x,y); return !!h&&(h===e||e.contains(h)||h.contains(e)); }
function rgb(s){ var m=s&&s.match(/rgba?\(([^)]+)\)/); if(!m) return null; var a=m[1].split(/[ ,/]+/).filter(Boolean).map(Number); return {r:a[0],g:a[1],b:a[2],a:a.length>3?a[3]:1}; }
function over(f,b){ var a=f.a; return {r:f.r*a+b.r*(1-a),g:f.g*a+b.g*(1-a),b:f.b*a+b.b*(1-a),a:1}; }
function lum(c){ function k(v){v/=255;return v<=.03928?v/12.92:Math.pow((v+.055)/1.055,2.4);} return .2126*k(c.r)+.7152*k(c.g)+.0722*k(c.b); }
function ratio(a,b){ var x=lum(a),y=lum(b); return (Math.max(x,y)+.05)/(Math.min(x,y)+.05); }
function grund(e){ // Hintergrund hinter dem Element: Schichten von innen nach außen sammeln
  var st=[], n=e, unsicher='';
  while(n&&n.nodeType===1){ var cs=getComputedStyle(n); var c=rgb(cs.backgroundColor);
    if(cs.backgroundImage&&cs.backgroundImage!=='none'){ if(/gradient/.test(cs.backgroundImage)){ var m=cs.backgroundImage.match(/rgba?\([^)]+\)/g); if(m&&m.length){ var g=rgb(m[m.length-1]); if(g&&g.a>.5){ st.push(g); if(g.a>=.99) break; } unsicher=unsicher||'verlauf'; } } else { unsicher='bild'; break; } }
    if(n.tagName==='IMG'||n.tagName==='CANVAS'||n.tagName==='VIDEO'){ unsicher='bild'; break; }
    if(c&&c.a>0){ st.push(c); if(c.a>=.99) break; }
    var bf=cs.backdropFilter||cs.webkitBackdropFilter; if(bf&&bf!=='none') unsicher=unsicher||'glas';
    n=n.parentElement; }
  var dark=matchMedia('(prefers-color-scheme: dark)').matches||document.documentElement.classList.contains('dark')||document.body.classList.contains('dark');
  var base=dark?{r:28,g:28,b:30,a:1}:{r:255,g:255,b:255,a:1};
  if(!n&&!unsicher&&!(st.length&&st[st.length-1].a>=.99)) unsicher='offen';
  for(var i=st.length-1;i>=0;i--) base=over(st[i],base);
  return {c:base,u:unsicher}; }
var anims=[]; document.addEventListener('animationstart',function(e){ anims.push({n:e.animationName,t:d(e.target),dur:getComputedStyle(e.target).animationDuration}); },true);
window.__base=function(){ anims.length=0; };
window.__pruefen=function(){
  var vw=innerWidth,vh=innerHeight,out={vw:vw,vh:vh};
  var all=[].filter.call(document.body.querySelectorAll('*'),function(e){return vis(e);});
  // 1 Tippflächen
  var tap=[], unnamed=[], seenT={};
  all.forEach(function(e){ if(!e.matches('button,a[href],[data-act],[role=button],input:not([type=hidden]),select,textarea,summary,[onclick]')) return;
    if(e.matches('[data-act]')&&e.querySelector('button,[data-act]')&&!e.matches('button')) {/* Hülle mit eigenen Knöpfen */}
    if(!oben(e)) return; var r=e.getBoundingClientRect(); if(r.width>=vw-2&&r.height>=vh/2) return;
    // wirksame Tippfläche: ::before/::after mit inset vergrößern? → per elementFromPoint 22 px um die Mitte prüfen
    var cx=(r.left+r.right)/2, cy=(r.top+r.bottom)/2, ew=r.width, eh=r.height;
    function hit(x,y){ var h=document.elementFromPoint(x,y); return !!h&&(h===e||e.contains(h)); }
    if(r.width<44){ var l=0,rr=0; for(var k=1;k<=22;k++){ if(cx-r.width/2-k>=0&&hit(cx-r.width/2-k,cy)) l=k; else break; } for(k=1;k<=22;k++){ if(cx+r.width/2+k<vw&&hit(cx+r.width/2+k,cy)) rr=k; else break; } ew=r.width+l+rr; }
    if(r.height<44){ var t=0,b=0; for(k=1;k<=22;k++){ if(cy-r.height/2-k>=0&&hit(cx,cy-r.height/2-k)) t=k; else break; } for(k=1;k<=22;k++){ if(cy+r.height/2+k<vh&&hit(cx,cy+r.height/2+k)) b=k; else break; } eh=r.height+t+b; }
    var key=d(e); 
    if(Math.min(ew,eh)<43.5&&!e.matches('input[type=text],input[type=search],input:not([type]),textarea')){ if(!seenT[key]){ seenT[key]=1; tap.push({el:pfad(e),w:Math.round(ew),h:Math.round(eh),sicht:Math.round(r.width)+'x'+Math.round(r.height),txt:(e.getAttribute('aria-label')||e.textContent||'').trim().slice(0,24),x:Math.round(r.left),y:Math.round(r.top)}); } }
    if(e.matches('button,a[href],[role=button],[data-act]')){ var name=(e.getAttribute('aria-label')||e.getAttribute('title')||e.textContent||'').trim(); var lab=e.getAttribute('aria-labelledby'); if(!name&&!lab&&!e.querySelector('img[alt]:not([alt=""])')&&!e.closest('[aria-hidden=true]')&&!(e.matches('[data-act]')&&!e.matches('button,a,[role=button]')&&e.parentElement&&e.parentElement.closest('button'))){ if(!unnamed.some(function(u){return u.el===pfad(e)})) unnamed.push({el:pfad(e),x:Math.round(r.left),y:Math.round(r.top),w:Math.round(r.width)}); } }
    if(e.matches('[data-act]:not(button):not(a):not(input):not(label):not(select):not(textarea)')&&!e.getAttribute('role')&&e.tabIndex<0){ (out.keinKnopf=out.keinKnopf||[]); if(out.keinKnopf.length<40&&out.keinKnopf.indexOf(key)<0) out.keinKnopf.push(key); }
  });
  out.tipp=tap; out.ohneName=unnamed;
  // 2 Text: Kontrast, Größe, abgeschnitten
  var kon=[], klein=[], cut=[], seenK={}, sizes={};
  all.forEach(function(e){ var own=[].some.call(e.childNodes,function(k){return k.nodeType===3&&k.textContent.trim().length>0;}); 
    var isIn=e.matches('input,textarea')&&(e.value||e.placeholder); if(!own&&!isIn) return; if(!oben(e)) return;
    var cs=getComputedStyle(e), fs=parseFloat(cs.fontSize), fw=+cs.fontWeight||400; var txt=(own?e.textContent:(e.value||e.placeholder)).trim().slice(0,28);
    sizes[fs]=(sizes[fs]||0)+1;
    var fg=rgb(isIn&&!e.value?getComputedStyle(e,'::placeholder').color:cs.color); if(!fg) return;
    var op=1,n=e; while(n&&n.nodeType===1){ op*=+getComputedStyle(n).opacity; n=n.parentElement; }
    var g=grund(e); fg.a*=op; var f=over(fg,g.c); var ra=ratio(f,g.c); var gross=fs>=24||(fs>=18.66&&fw>=600); var soll=gross?3:4.5;
    if(ra<soll){ var key=d(e)+'|'+cs.color+'|'+Math.round(g.c.r)+','+Math.round(g.c.g)+','+Math.round(g.c.b); if(!seenK[key]){ seenK[key]=1; var r=e.getBoundingClientRect(); kon.push({el:pfad(e),txt:txt,ra:+ra.toFixed(2),soll:soll,fs:fs,fw:fw,fg:cs.color,op:+op.toFixed(2),bg:'rgb('+Math.round(g.c.r)+','+Math.round(g.c.g)+','+Math.round(g.c.b)+')',u:g.u,ph:!!(isIn&&!e.value),dis:!!(e.disabled||e.closest('[disabled],.dis,.off')),x:Math.round(r.left),y:Math.round(r.top)}); } }
    if(fs<11){ klein.push({el:pfad(e),txt:txt,fs:fs}); }
    if(own&&(e.scrollWidth>e.clientWidth+1)&&/hidden|clip/.test(cs.overflowX)&&e.clientWidth>0){ cut.push({el:pfad(e),txt:e.textContent.trim().slice(0,50),sw:e.scrollWidth,cw:e.clientWidth,ell:cs.textOverflow}); }
    else if(own&&cs.webkitLineClamp&&cs.webkitLineClamp!=='none'&&e.scrollHeight>e.clientHeight+2){ cut.push({el:pfad(e),txt:e.textContent.trim().slice(0,50),zeilen:cs.webkitLineClamp}); }
  });
  out.kontrast=kon; out.klein=klein.slice(0,40); out.abgeschnitten=cut.slice(0,40); out.groessen=sizes;
  // 3 über den Rand / seitliches Scrollen
  var rand=[]; all.forEach(function(e){ var r=e.getBoundingClientRect(); if(r.width<4||r.height<4) return; if((r.right>vw+1.5||r.left<-1.5)&&r.left<vw&&r.right>0){ var n=e.parentElement, scroller=false, fixedWide=false; while(n&&n!==document.body){ var c=getComputedStyle(n); if(/auto|scroll|hidden|clip/.test(c.overflowX)) { scroller=true; break; } n=n.parentElement; } if(!scroller&&oben(e)&&!e.closest('#map,.maplibregl-map,#ov')) rand.push({el:pfad(e),l:Math.round(r.left),r:Math.round(r.right)}); } });
  out.ueberRand=rand.slice(0,20);
  var se=document.scrollingElement; out.seiteScrolltSeitlich=se.scrollWidth>vw+1?se.scrollWidth:0;
  // 4 Überlappung interaktiver Elemente (ohne Verschachtelung)
  var inter=all.filter(function(e){return e.matches('button,a[href],input,select,textarea,[role=button]')&&oben(e);}), ovl=[];
  for(var i=0;i<inter.length&&ovl.length<15;i++) for(var j=i+1;j<inter.length;j++){ var a=inter[i],b=inter[j]; if(a.contains(b)||b.contains(a)) continue; var x=a.getBoundingClientRect(),y=b.getBoundingClientRect(); var w=Math.min(x.right,y.right)-Math.max(x.left,y.left),h=Math.min(x.bottom,y.bottom)-Math.max(x.top,y.top); if(w>4&&h>4&&w*h>0.25*Math.min(x.width*x.height,y.width*y.height)) ovl.push({a:pfad(a),b:pfad(b),w:Math.round(w),h:Math.round(h)}); }
  out.ueberlappt=ovl;
  // 5 Bildschirmleser
  var a11y={}; 
  a11y.bilderOhneAlt=[].filter.call(document.querySelectorAll('img'),function(i){return vis(i)&&!i.hasAttribute('alt')&&!i.closest('[aria-hidden=true],button,a,[role=button]');}).length;
  a11y.felderOhneName=[].filter.call(document.querySelectorAll('input:not([type=hidden]):not([type=file]),textarea,select'),function(i){ if(!vis(i)) return false; return !(i.getAttribute('aria-label')||i.getAttribute('aria-labelledby')||i.getAttribute('title')||(i.id&&document.querySelector('label[for="'+i.id+'"]'))||i.closest('label')); }).map(function(i){return pfad(i)+(i.placeholder?' („'+i.placeholder.slice(0,20)+'“ nur Platzhalter)':'')}).slice(0,12);
  var dlg=[].filter.call(document.querySelectorAll('[role=dialog],[aria-modal]'),vis).map(d); a11y.dialoge=dlg;
  a11y.ueberschriften=[].filter.call(document.querySelectorAll('h1,h2,h3,[role=heading]'),vis).length;
  a11y.live=[].filter.call(document.querySelectorAll('[aria-live],[role=status],[role=alert]'),function(){return true}).map(d).slice(0,6);
  out.a11y=a11y;
  // 6 Flächen (wie Messwerkzeug 08.12.)
  var ROOTSEL='.pop-card,.ag-card,.cf-card,.cfc,.dm-card,.su-card,.gp-sh,#tripMenu,#addMenu,#layers,#laySub,#card,#sheet,.profview,#jpMenu,.pv-panel,.toast,.ai-chat,.sh-card,#gate,.banner,.mapnote,#fbPanel,#plView,#rspView';
  var roots=[].filter.call(document.querySelectorAll(ROOTSEL),function(e){return vis(e)&&oben(e);});
  out.flaechen=roots.map(function(e){ var r=e.getBoundingClientRect(), cs=getComputedStyle(e); var o={el:d(e),rect:[Math.round(r.left),Math.round(r.top),Math.round(r.width),Math.round(r.height)],bg:cs.backgroundColor,blur:cs.backdropFilter||cs.webkitBackdropFilter,rad:cs.borderTopLeftRadius};
    var x=[].filter.call(e.querySelectorAll('[aria-label=Schließen],[aria-label=Zurück],.x,.ag-x,.sh-x,.ls-x'),vis)[0]; if(x){ var xr=x.getBoundingClientRect(); o.x=((xr.left+xr.right)/2<r.left+r.width/2?'links':'rechts')+' '+(x.getAttribute('aria-label')||'')+' '+Math.round(xr.width)+'x'+Math.round(xr.height); } else o.x='kein';
    var best=null; [].forEach.call(e.querySelectorAll('*'),function(n){ if(!vis(n)) return; var own=[].some.call(n.childNodes,function(k){return k.nodeType===3&&k.textContent.trim();}); if(!own) return; var nr=n.getBoundingClientRect(); if(nr.top>r.top+95) return; var fs=parseFloat(getComputedStyle(n).fontSize); if(!best||fs>best.fs) best={fs:fs,n:n}; });
    if(best){ var br=best.n.getBoundingClientRect(); o.kopf=best.n.textContent.trim().slice(0,30)+' '+best.fs+'/'+getComputedStyle(best.n).fontWeight+' '+(Math.abs((br.left+br.right)/2-(r.left+r.right)/2)<25?'mittig':'links'); }
    return o; });
  out.anim=anims.slice(0,8);
  // 7 Schriftstärken > 600, fremde Schrift
  var fett=[]; all.forEach(function(e){ var own=[].some.call(e.childNodes,function(k){return k.nodeType===3&&k.textContent.trim();}); if(!own) return; var c=getComputedStyle(e); if(+c.fontWeight>600&&fett.length<10) fett.push(pfad(e)+' '+c.fontWeight); });
  out.fett=fett;
  var farben={}; var hex=function(c){ return '#'+[c.r,c.g,c.b].map(function(v){ return ('0'+Math.round(v).toString(16)).slice(-2); }).join(''); };
  var satt=function(c){ var mx=Math.max(c.r,c.g,c.b), mn=Math.min(c.r,c.g,c.b); return mx-mn; };
  all.forEach(function(e){ var r=e.getBoundingClientRect(); if(r.width<3||r.height<3||r.bottom<0||r.top>innerHeight) return; if(e.closest('#map,.maplibregl-map,#ov,img,canvas,.dm-phone,.ms')) return; var c=getComputedStyle(e); if(c.visibility==='hidden'||+c.opacity<.3) return;
    var b=rgb(c.backgroundColor); if(b&&b.a>.5&&satt(b)>40){ var k='bg '+hex(b); (farben[k]=farben[k]||{n:0,b:pfad(e)}).n++; }
    var own=[].some.call(e.childNodes,function(k){return k.nodeType===3&&k.textContent.trim();}); if(own){ var t=rgb(c.color); if(t&&t.a>.5&&satt(t)>40){ var k2='tx '+hex(t); (farben[k2]=farben[k2]||{n:0,b:pfad(e)}).n++; } }
    if(e instanceof SVGElement && e.tagName==='svg'){ var st=rgb(c.color); if(st&&st.a>.5&&satt(st)>40){ var k3='sy '+hex(st); (farben[k3]=farben[k3]||{n:0,b:pfad(e)}).n++; } } });
  out.farben=farben;
  return out;
};
})();
