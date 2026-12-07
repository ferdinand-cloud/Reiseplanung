/* ---------- Start ---------- */
var hadData = !!lsGet(KEY);
try { var wc0 = localStorage.getItem("nyc-walk-cache"); if(wc0 && wc0.length > 300000) walkSave(); } catch(e){}
S = load();
var addrFixed = applyAddrFix(S);
acctInitSigs();
if(addrFixed && !hadData) lsSet(KEY, JSON.stringify(S)); else if(addrFixed){ save(); setTimeout(function(){ toast(addrFixed+(addrFixed===1?" Adresse":" Adressen")+" aktualisiert", false); }, 1200); }
pickDefaultDay();
applyLayers();
applyLines();
applyNb();
renderAll();
try { if(tripInNYC()) nycNeed(); } catch(e){}
/* Verbindungs-Pille: nur wenn sie wirklich nicht passt, rechts sanft ausblenden statt umbrechen */
function markLegOverflow(){ Array.prototype.forEach.call(document.querySelectorAll(".tl > .tsum"), function(x){ x.classList.toggle("ovf", x.scrollWidth > x.clientWidth + 1); }); }
var renderSheet0 = renderSheet; renderSheet = function(){ var r = renderSheet0.apply(this, arguments); markLegOverflow(); return r; };
window.addEventListener("resize", markLegOverflow);
/* ---------- Tagesrückblick: Karte mit animierter Route, Stationen, Fotos und Tagebuch pro Tag ---------- */
var RC = {key:null, map:null, io:null, raf:0, ph:[], mks:[], drawn:false};
function rcColor(D){ var v = getComputedStyle(document.documentElement).getPropertyValue("--c"+((D.i%7)+1)).trim(); return v || "#0A84FF"; }
function rcStops(k){
  var all = ord(k).filter(function(id){ return P(id); }), done = all.filter(function(id){ return T().done[id]; });
  return {list: done.length ? done : all, pre: !done.length, all: all};
}
function rcPhotos(list){ var out = []; list.forEach(function(id){ photosOf(id).forEach(function(ph){ out.push({ph:ph, id:id}); }); }); return out; }
function rcKm(D, list){
  var pts = list.map(P).filter(hasLoc), HT = hRim(D) && hasLoc(D.hotel) ? D.hotel : null, HS = hRimS(D), all = (HS?[HS]:[]).concat(pts, HT && pts.length?[HT]:[]), m = 0;
  for(var i=0;i<all.length-1;i++) m += dist(all[i], all[i+1]);
  return m;
}
/* Einstieg im Tagesplan */
var RCICO = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><path d=\"M8 2.5l1.3 3.7 3.7 1.3-3.7 1.3L8 12.5 6.7 8.8 3 7.5l3.7-1.3zM14.5 11l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z\"/></svg>";
function rcEntry(D){
  var s = rcStops(D.key); if(!s.all.length) return "";
  var ph = rcPhotos(s.list);
  var lbl = s.pre ? "Tagesvorschau" : D.key===todayKey() ? "Dein Tag bisher" : "Tagesrückblick";
  var sub = s.list.length+(s.list.length===1?" Ort":" Orte")+(ph.length ? ", "+ph.length+(ph.length===1?" Foto":" Fotos") : "");
  return "<button type=\"button\" class=\"dhi rc-open"+(ph.length?" ph":"")+"\" data-act=\"recap\" data-day=\""+D.key+"\" style=\"--dc:"+rcColor(D)+"\" title=\""+lbl+"\" aria-label=\""+lbl+": "+esc(sub)+"\">"+(ph.length ? "<img data-ph=\""+ph[0].ph+"\" alt=\"\">" : "")+RCICO+"</button>";
}
function rcHTML(k){
  var D = dayByKey(k), ds = days(), s = rcStops(k), list = s.list, ph = rcPhotos(list), J = (T().journal||{})[k] || {};
  var km = rcKm(D, list), hlId = J.hl ? list.filter(function(id){ return P(id).n===J.hl; })[0] : null;
  var heroPh = (hlId && photosOf(hlId)[0]) || (ph[0] && ph[0].ph) || "";
  var kick = s.pre ? "Vorschau" : k===todayKey() ? "Heute bisher" : "Rückblick";
  var h = "<div class=\"rc-bar\"><button type=\"button\" class=\"rc-x rc-glass\" data-rc=\"close\" aria-label=\"Schließen\">×</button><div class=\"rc-days rc-glass\" role=\"tablist\" aria-label=\"Tag wählen\">"+
    ds.map(function(d){ return "<button type=\"button\" role=\"tab\" data-rc=\"day\" data-day=\""+d.key+"\" aria-current=\""+(d.key===k)+"\">"+d.n+"<span class=\"d\">"+esc(d.wd)+"</span></button>"; }).join("")+"</div></div>";
  h += "<section class=\"rc-hero"+(heroPh?" ph":"")+"\">"+(heroPh ? "<div class=\"rc-hbg\"><img data-ph=\""+heroPh+"\" alt=\"\"></div>" : "")+
    "<div class=\"rc-in\"><div class=\"rc-kick rc-rv\"><i></i>"+kick+" · "+esc(T().name)+"</div>"+
    "<div class=\"rc-big rc-rv\" style=\"--dl:.08s\">Tag "+D.n+"</div><div class=\"rc-date rc-rv\" style=\"--dl:.14s\">"+esc(D.title)+"</div>"+
    (D.ort || D.hotel ? "<div class=\"rc-sub rc-rv\" style=\"--dl:.18s\">"+esc([D.ort && D.ort.n, D.hotel && "🛏 "+D.hotel.n].filter(Boolean).join(" · "))+"</div>" : "")+
    "<div class=\"rc-stats\">"+
      "<div class=\"rc-stat rc-glass rc-rv\" style=\"--dl:.22s\"><b data-cu=\""+list.length+"\">0</b><span>"+(s.pre?"geplante Orte":"besuchte Orte")+"</span></div>"+
      "<div class=\"rc-stat rc-glass rc-rv\" style=\"--dl:.3s\"><b data-cu=\""+(Math.round(km/100)/10)+"\" data-dec=\"1\">0</b><span>km Luftlinie</span></div>"+
      "<div class=\"rc-stat rc-glass rc-rv\" style=\"--dl:.38s\"><b data-cu=\""+ph.length+"\">0</b><span>Fotos</span></div></div>"+
    (J.hl ? "<div class=\"rc-hl rc-glass rc-rv\" style=\"--dl:.46s\"><span class=\"st\">★</span><span>"+esc(J.hl)+"<small>Highlight des Tages</small></span></div>" : "")+
    "</div></section>";
  h += "<div class=\"rc-in\">";
  // Karte
  h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Route <small>"+(list.filter(function(id){ return hasLoc(P(id)); }).length)+" Stationen</small></h2>"+
    "<div class=\"rc-mapw rc-rv\"><div class=\"rc-map\" id=\"rcMap\"></div><button type=\"button\" class=\"rc-mapbtn rc-glass\" data-rc=\"mapmove\">Karte bewegen</button></div></section>";
  // Stationen
  h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">"+(s.pre?"Geplant":"Stationen")+" <small>"+list.length+"</small></h2>";
  if(list.length){
    h += "<div class=\"rc-tl\">"+list.map(function(id, i){
      var p = P(id), nt = noteOf(id), pp = photosOf(id), tm = timeOf(id), rv = rateOf(id), r = rv ? rateDef(rv) : null;
      return "<div class=\"rc-it rc-rv\"><span class=\"no\">"+(i+1)+"</span><div class=\"rc-card rc-glass\" data-rc=\"focus\" data-pid=\""+id+"\">"+
        "<div class=\"tp\">"+(tm ? "<span>"+esc(tm)+"</span>·" : "")+"<span class=\"cat\" style=\"--cc:"+catCol(p.c)+"\"><i></i>"+esc(CATNAME[p.c]||"")+"</span>"+(J.hl===p.n ? "<span style=\"color:#FFD60A\">★ Highlight</span>" : "")+"</div>"+
        "<h3>"+esc(p.n)+(r ? "<span class=\"rb\" style=\"--rc:"+r[2]+"\">"+esc(r[1])+"</span>" : "")+"</h3>"+
        (nt ? "<p>"+esc(nt)+"</p>" : "")+
        (pp.length ? "<div class=\"rc-strip\">"+pp.map(function(x){ return "<button type=\"button\" data-rc=\"ph\" data-ph=\""+x+"\"><img data-ph=\""+x+"\" alt=\"\" loading=\"lazy\"></button>"; }).join("")+"</div>" : "")+
        "</div></div>";
    }).join("")+"</div>";
  } else h += "<p class=\"rc-empty\">Für diesen Tag ist noch nichts eingeplant.</p>";
  h += "</section>";
  // Fotos
  if(ph.length > 1) h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Momente <small>"+ph.length+" Fotos</small></h2><div class=\"rc-mo\">"+
    ph.map(function(x, i){ return "<button type=\"button\" class=\"rc-rv\" style=\"--dl:"+((i%6)*0.06)+"s\" data-rc=\"ph\" data-ph=\""+x.ph+"\"><img data-ph=\""+x.ph+"\" alt=\"\" loading=\"lazy\"></button>"; }).join("")+"</div></section>";
  // Tagebuch
  if(J.text) h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Tagebuch</h2><div class=\"rc-quote rc-glass rc-rv\">"+esc(J.text)+"</div></section>";
  // weiter
  var nx = ds[D.i+1];
  h += "<section class=\"rc-sec\">"+(nx ? "<button type=\"button\" class=\"rc-next rc-glass rc-rv\" data-rc=\"day\" data-day=\""+nx.key+"\"><span><small>Nächster Tag</small><b>Tag "+nx.n+" · "+esc(nx.title)+"</b></span><span class=\"ar\">→</span></button>"
    : "<button type=\"button\" class=\"rc-next rc-glass rc-rv\" data-rc=\"trip\"><span><small>Ende der Reise</small><b>Rückblick auf die ganze Reise</b></span><span class=\"ar\">→</span></button>")+"</section><div class=\"rc-end\"></div></div>";
  RC.ph = ph.map(function(x){ return x.ph; });
  return h;
}
function rcCountUp(root){
  root.querySelectorAll("[data-cu]").forEach(function(b){
    var to = parseFloat(b.getAttribute("data-cu")) || 0, dec = b.hasAttribute("data-dec"), t0 = performance.now(), dur = reduceMotion ? 0 : 1300;
    var fmt = function(v){ return dec ? v.toFixed(1).replace(".", ",") : String(Math.round(v)); };
    (function step(now){ var q = dur ? Math.min(1, (now - t0)/dur) : 1, e = 1 - Math.pow(1 - q, 3); b.textContent = fmt(to*e); if(q < 1) requestAnimationFrame(step); })(t0);
  });
}
function rcMapStop(){ cancelAnimationFrame(RC.raf); RC.raf = 0; RC.mks.forEach(function(m){ m.remove(); }); RC.mks = []; if(RC.map){ try { RC.map.remove(); } catch(e){} RC.map = null; } }
function rcMap(k){
  rcMapStop(); RC.drawn = false;
  var el = $("rcMap"), D = dayByKey(k); if(!el || !D || !window.maplibregl) return;
  var list = rcStops(k).list.filter(function(id){ return hasLoc(P(id)); }), HT = hRim(D) && hasLoc(D.hotel) ? D.hotel : null;
  var pts = (HT?[HT]:[]).concat(list.map(P), HT && list.length?[HT]:[]);
  if(!pts.length){ el.innerHTML = "<p class=\"rc-empty\" style=\"padding:24px\">Keine Orte mit Lage für diesen Tag.</p>"; return; }
  var col = rcColor(D), b = new maplibregl.LngLatBounds();
  pts.forEach(function(p){ b.extend([p.lo, p.la]); });
  var m = RC.map = new maplibregl.Map({container:el, style:STYLE_URL, bounds:b, fitBoundsOptions:{padding:64, maxZoom:15.5}, attributionControl:false, dragPan:false, scrollZoom:false, boxZoom:false, dragRotate:false, keyboard:false, doubleClickZoom:false, touchZoomRotate:false, touchPitch:false, fadeDuration:0, maxZoom:17.5, pixelRatio:Math.min(2, window.devicePixelRatio || 1), maxTileCacheSize:60});
  // Stationen als Marker: mit Foto, sonst Nummer
  var mkEls = [];
  if(HT){ var hw = document.createElement("div"); hw.className = "rc-mkw"; var he = document.createElement("div"); he.className = "rc-mk hot"; he.textContent = "H"; hw.appendChild(he); mkEls.push({el:he, at:0}); RC.mks.push(new maplibregl.Marker({element:hw}).setLngLat([HT.lo, HT.la]).addTo(m)); }
  list.forEach(function(id, i){
    var p = P(id), ph = photosOf(id)[0], w = document.createElement("div"); w.className = "rc-mkw";
    var e = document.createElement("div"); e.className = "rc-mk"+(ph?" ph":""); e.style.setProperty("--dc", col);
    e.innerHTML = ph ? "<img data-ph=\""+ph+"\" alt=\"\"><em>"+(i+1)+"</em>" : String(i+1);
    w.appendChild(e); mkEls.push({el:e, at:(HT?i+1:i)});
    RC.mks.push(new maplibregl.Marker({element:w}).setLngLat([p.lo, p.la]).addTo(m));
  });
  fillPhotos(el);
  var coords = pts.map(function(p){ return [p.lo, p.la]; });
  // Länge je Abschnitt für gleichmäßiges Zeichnen
  var seg = [], tot = 0; for(var i=0;i<coords.length-1;i++){ var d = dist(pts[i], pts[i+1]); seg.push(d); tot += d; }
  function partial(q){
    if(coords.length < 2) return coords.slice(); var goal = tot*q, acc = 0, out = [coords[0]];
    for(var i=0;i<seg.length;i++){ if(acc + seg[i] >= goal){ var f = seg[i] ? (goal - acc)/seg[i] : 1; out.push([coords[i][0] + (coords[i+1][0]-coords[i][0])*f, coords[i][1] + (coords[i+1][1]-coords[i][1])*f]); return {c:out, n:i}; } acc += seg[i]; out.push(coords[i+1]); }
    return {c:out, n:seg.length};
  }
  var lineData = function(c){ return {type:"Feature", geometry:{type:"LineString", coordinates:c.length > 1 ? c : [coords[0], coords[0]]}}; }, lastC = [coords[0], coords[0]];
  RC.draw = function(){
    if(RC.drawn) return; RC.drawn = true;
    var t0 = performance.now(), dur = reduceMotion ? 0 : Math.min(4200, 1400 + coords.length*260);
    (function step(now){
      if(!RC.map) return;
      var q = dur ? Math.min(1, (now - t0)/dur) : 1, e = q<.5 ? 2*q*q : 1 - Math.pow(-2*q + 2, 2)/2, r = partial(e);
      lastC = r.c; var src = m.getSource && m.getSource("rc"); if(src) src.setData(lineData(r.c));
      mkEls.forEach(function(x){ if(x.at <= r.n + (q>=1?1:0) || x.at===0) x.el.classList.add("in"); });
      if(q < 1) RC.raf = requestAnimationFrame(step); else mkEls.forEach(function(x){ x.el.classList.add("in"); });
    })(t0);
  };
  m.on("load", function(){
    m.addSource("rc", {type:"geojson", data:lineData(lastC)});
    m.addLayer({id:"rc-glow", type:"line", source:"rc", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":col, "line-width":16, "line-blur":12, "line-opacity":.55}});
    m.addLayer({id:"rc-line", type:"line", source:"rc", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":"#ffffff", "line-width":3.2}});
    // filmischer Kameraschwenk in die Schräge
    if(!reduceMotion) setTimeout(function(){ if(RC.map===m) m.easeTo({pitch:42, bearing:-12, duration:2400, easing:function(t){ return 1 - Math.pow(1 - t, 3); }}); }, 500);
    m.addLayer({id:"rc-core", type:"line", source:"rc", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":col, "line-width":1.6}});
  });
  // nach dem Einblenden des Rückblicks Größe neu bestimmen und Route einpassen
  setTimeout(function(){ if(RC.map!==m) return; m.resize(); m.fitBounds(b, {padding:64, maxZoom:15.5, duration:0}); }, 420);
  if(RC.mapSeen) setTimeout(RC.draw, 300);
}
function rcObserve(root){
  if(RC.io) RC.io.disconnect(); RC.mapSeen = false;
  if(!("IntersectionObserver" in window) || reduceMotion){ root.querySelectorAll(".rc-rv").forEach(function(x){ x.classList.add("in"); }); RC.mapSeen = true; return; }
  RC.io = new IntersectionObserver(function(es){ es.forEach(function(e){ if(!e.isIntersecting) return; e.target.classList.add("in"); RC.io.unobserve(e.target);
    if(e.target.classList.contains("rc-mapw")){ RC.mapSeen = true; if(RC.draw) setTimeout(RC.draw, 350); } }); }, {root:root, threshold:.12, rootMargin:"0px 0px -6% 0px"});
  root.querySelectorAll(".rc-rv").forEach(function(x){ RC.io.observe(x); });
}
function renderRecap(k){
  var el = $("rc"); if(!el || !dayByKey(k)) return;
  RC.key = k; RC.draw = null; el.style.setProperty("--dc", rcColor(dayByKey(k)));
  var rh = rcHTML(k), ri = rh.indexOf("<section class=\"rc-hero"); el.innerHTML = ri > -1 ? rh.slice(0, ri)+"<div class=\"rc-pg\">"+rh.slice(ri)+"</div>" : rh; el.scrollTop = 0;
  fillPhotos(el); rcObserve(el);
  setTimeout(function(){ rcCountUp(el); }, 250);
  rcMap(k);
  var a = el.querySelector(".rc-days [aria-current=\"true\"]"); if(a) a.scrollIntoView({inline:"center", block:"nearest"});
}
function openRecap(k){
  var el = $("rc");
  if(!el){
    el = document.createElement("div"); el.id = "rc"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Tagesrückblick"); el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", rcClick);
    // seitlich wischen: rechts = Vortag, links = nächster Tag (nicht auf Karte, Foto-Streifen oder Tagesleiste)
    var dsw = null;
    el.addEventListener("touchstart", function(e){ dsw = null; if(e.touches.length!==1) return; var tg = e.target;
      if(tg.closest && tg.closest(".rc-map,.rc-mapw,.rc-strip,.rc-days,.rc-bar,input,textarea")) return;
      var t = e.touches[0]; if(t.clientX < 20 || t.clientX > window.innerWidth - 20) return; dsw = {x:t.clientX, y:t.clientY, t:Date.now(), h:null}; }, {passive:true});
    // nur der Inhalt (.rc-pg) gleitet, der dunkle Hintergrund bleibt stehen – kein Durchblitzen der App darunter
    var pgOf = function(){ return el.querySelector(".rc-pg"); };
    el.addEventListener("touchmove", function(e){ if(!dsw || e.touches.length!==1) return; var t = e.touches[0], dx = t.clientX - dsw.x, dy = t.clientY - dsw.y;
      if(dsw.h===null){ if(Math.abs(dx) < 10 && Math.abs(dy) < 10) return; dsw.h = Math.abs(dx) > Math.abs(dy)*1.5; if(!dsw.h){ dsw = null; return; } }
      var ds = days(), D = dayByKey(RC.key), nb = D && ds[D.i + (dx < 0 ? 1 : -1)], pg = pgOf(); if(!pg) return;
      pg.style.transition = "none"; pg.style.transform = "translateX("+(nb ? dx : dx*0.25)+"px)"; dsw.dx = dx; }, {passive:true});
    var dend = function(){ if(!dsw || !dsw.h){ dsw = null; return; } var s0 = dsw, dx = s0.dx || 0; dsw = null;
      var ds = days(), D = dayByKey(RC.key), nb = D && ds[D.i + (dx < 0 ? 1 : -1)], pg = pgOf(), W = el.clientWidth || window.innerWidth; if(!pg) return;
      if(nb && (Math.abs(dx) > 80 || (Math.abs(dx) > 40 && Date.now() - s0.t < 250))){
        pg.style.transition = "transform .2s cubic-bezier(.4,0,.6,1)"; pg.style.transform = "translateX("+(dx < 0 ? -W : W)+"px)";
        setTimeout(function(){
          renderRecap(nb.key);
          var np = pgOf(); if(!np) return;
          // was gleich zu sehen ist, sofort zeigen (ohne Einblend-Effekt)
          Array.prototype.forEach.call(np.querySelectorAll(".rc-rv"), function(x){ if(x.getBoundingClientRect().top < window.innerHeight) x.classList.add("in"); });
          np.style.transition = "none"; np.style.transform = "translateX("+(dx < 0 ? W : -W)+"px)";
          requestAnimationFrame(function(){ requestAnimationFrame(function(){ np.style.transition = "transform .3s cubic-bezier(.2,.8,.2,1)"; np.style.transform = ""; setTimeout(function(){ np.style.transition = ""; }, 320); }); });
        }, 200);
      } else { pg.style.transition = "transform .22s ease"; pg.style.transform = ""; setTimeout(function(){ pg.style.transition = ""; }, 240); } };
    el.addEventListener("touchend", dend); el.addEventListener("touchcancel", dend);
    ["gesturestart","gesturechange","gestureend"].forEach(function(n){ el.addEventListener(n, function(e){ e.preventDefault(); }, {passive:false}); });
    el.addEventListener("touchmove", function(e){ if(e.touches.length > 1 && !(e.target.closest && e.target.closest(".rc-map.moving"))) e.preventDefault(); }, {passive:false});
  }
  document.body.classList.add("rc-on");
  closeMenus && closeMenus();
  el.hidden = false; renderRecap(k || cur);
  requestAnimationFrame(function(){ requestAnimationFrame(function(){ el.classList.add("on"); }); });
}
function closeRecap(){
  var el = $("rc"); if(!el || el.hidden) return; rcLbClose();
  if(RC.io) RC.io.disconnect(); el.classList.remove("on"); if(!trcOpen()) document.body.classList.remove("rc-on");
  setTimeout(function(){ rcMapStop(); el.hidden = true; el.innerHTML = ""; }, reduceMotion ? 0 : 360);
}
/* ---------- Reise-Rückblick: ganze Reise auf einer Seite (Zahlen, Tage, Lieblingsorte, Tagebuch); Tage öffnen den Tagesrückblick darüber ---------- */
var TRC = {io:null, ph:[]};
function trcOpen(){ var el = $("trc"); return !!(el && !el.hidden); }
function trcRange(t){ var A = parseD(t.start), B = parseD(t.end); if(!A || !B) return "";
  var M = ["Januar","Februar","März","April","Mai","Juni","Juli","August","September","Oktober","November","Dezember"];
  if(A.getUTCFullYear()!==B.getUTCFullYear()) return A.getUTCDate()+". "+M[A.getUTCMonth()]+" "+A.getUTCFullYear()+" – "+B.getUTCDate()+". "+M[B.getUTCMonth()]+" "+B.getUTCFullYear();
  if(A.getUTCMonth()!==B.getUTCMonth()) return A.getUTCDate()+". "+M[A.getUTCMonth()]+" – "+B.getUTCDate()+". "+M[B.getUTCMonth()]+" "+B.getUTCFullYear();
  return (A.getUTCDate()===B.getUTCDate() ? "" : A.getUTCDate()+".–")+B.getUTCDate()+". "+M[B.getUTCMonth()]+" "+B.getUTCFullYear(); }
/* Mitreisende (ohne mich, ohne Beobachter) als @Namen */
function trcMates(id){ var m = META[id]; if(!m || !acct.user) return [];
  return (m.members||[]).filter(function(u){ return u!==acct.user.uid && (m.viewers||[]).indexOf(u) < 0; }).map(function(u){ var f = FR.friends.filter(function(x){ return x.uid===u; })[0]; var n = (f && f.name) || INVN[u]; return n ? atn(n) : ""; }).filter(Boolean); }
/* Lieblingsorte: Outstanding, dann Must Have; je Ort einmal (Wiederholungsbesuche zählen zum ersten) */
function trcFavs(){ var t = T(), rt = rateMap(t, S.cur), out = [];
  Object.keys(rt).forEach(function(id){ var p = t.places[id]; if(p && !p.of && (rt[id]===1 || rt[id]===2)) out.push(id); });
  return out.sort(function(a, b){ return rateRank(rt[a]) - rateRank(rt[b]) || (dayOf(a)||"~").localeCompare(dayOf(b)||"~"); }); }
/* Titelbild: gewähltes Titelbild, sonst Foto des ersten Lieblingsorts, sonst neuestes Foto */
function trcHero(){ var c = coverSet(S.cur); if(c && c.ph && tripPhotos(S.cur).indexOf(c.ph) > -1) return c.ph;
  var fv = trcFavs().filter(function(id){ return photosAll(id).length; })[0]; return fv ? photosAll(fv)[0] : tripCover(S.cur); }
function trcHTML(){
  var t = T(), x = tripStats(t), ds = days(), mates = trcMates(S.cur), favs = trcFavs(), hero = trcHero();
  var big = String(t.name||"Reise"), fs = big.length > 14 ? ";font-size:clamp(36px,10.5vw,64px)" : big.length > 7 ? ";font-size:clamp(44px,14vw,84px)" : "";
  var stat = function(n, lbl, dec, pre, dl){ return "<div class=\"rc-stat rc-glass rc-rv\" style=\"--dl:"+dl+"s\"><b"+(pre ? "" : " data-cu=\""+n+"\"")+">"+(pre ? pre : "0")+"</b><span>"+lbl+"</span></div>"; };
  var h = "<div class=\"rc-bar\"><button type=\"button\" class=\"rc-x rc-glass\" data-trc=\"close\" aria-label=\"Schließen\">×</button><span style=\"flex:1\"></span>"+(pdfCan() ? "<button type=\"button\" class=\"trs-play rc-glass\" data-trc=\"pdf\" aria-label=\"Als PDF sichern\">PDF</button>" : "")+"<button type=\"button\" class=\"trs-play rc-glass\" data-trc=\"story\"><svg viewBox=\"0 0 12 12\" width=\"11\" height=\"11\" aria-hidden=\"true\"><path d=\"M2.5 1.2l8 4.8-8 4.8z\" fill=\"currentColor\"/></svg>Als Story</button></div>";
  h += "<section class=\"rc-hero"+(hero?" ph":"")+"\">"+(hero ? "<div class=\"rc-hbg\"><img data-ph=\""+hero+"\" alt=\"\"></div>" : "")+
    "<div class=\"rc-in\"><div class=\"rc-kick rc-rv\"><i></i>Rückblick · Reise</div><div class=\"rc-big rc-rv\" style=\"--dl:.08s"+fs+"\">"+esc(big)+"</div>"+
    "<div class=\"rc-date rc-rv\" style=\"--dl:.14s\">"+esc(trcRange(t))+"</div>"+
    "<div class=\"rc-sub rc-rv\" style=\"--dl:.18s\">"+esc([x.days+(x.days===1?" Tag":" Tage"), mates.length ? "mit "+mates.join(", ") : ""].filter(Boolean).join(" · "))+"</div>"+
    "<div class=\"rc-stats six\">"+
      stat(x.places, x.places===1 ? "besuchter Ort" : "besuchte Orte", 0, "", .22)+
      stat(0, uLbl()+" unterwegs", 0, x.km ? "≈ "+kmN(x.km) : "–", .26)+
      stat(x.photos, x.photos===1 ? "Foto" : "Fotos", 0, "", .3)+
      (x.flights ? stat(0, (x.flights===1 ? "Flug" : x.flights+" Flüge")+" · "+uLbl(), 0, kmN(x.flKm), .34) : stat(x.cities, x.cities===1 ? "Ziel" : "Ziele", 0, "", .34))+
      stat(x.days, x.days===1 ? "Tag" : "Tage", 0, "", .38)+
      stat(x.favs, x.favs===1 ? "Lieblingsort" : "Lieblingsorte", 0, "", .42)+
    "</div></div></section><div class=\"rc-in\">";
  // Tage
  if(ds.length){
    h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Tage <small>"+ds.length+"</small></h2><div class=\"trc-days rc-rv\">"+ds.map(function(D){
      var s = rcStops(D.key), ph = rcPhotos(s.list)[0], J = (t.journal||{})[D.key] || {};
      var sub = J.hl || (D.ort && D.ort.n) || (s.list[0] && P(s.list[0]) ? P(s.list[0]).n : D.wd+" "+D.title);
      return "<button type=\"button\" class=\"trc-day\" data-trc=\"day\" data-day=\""+D.key+"\" style=\"--dc:"+rcColor(D)+"\">"+(ph ? "<img data-ph=\""+ph.ph+"\" alt=\"\" loading=\"lazy\">" : "")+"<span>Tag "+D.n+"<small>"+esc(sub||"")+"</small></span></button>"; }).join("")+"</div></section>";
  }
  // Lieblingsorte
  if(favs.length) h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Lieblingsorte <small>"+favs.length+"</small></h2>"+favs.slice(0, 12).map(function(id){
    var p = P(id), ph = photosAll(id)[0], r = rateDef(rateOf(id)), dk = dayOf(id);
    return "<button type=\"button\" class=\"trc-fav rc-glass rc-rv\" data-trc=\"day\" data-day=\""+dk+"\" style=\"--cc:"+catCol(p.c)+"\"><span class=\"th\">"+(ph ? "<img data-ph=\""+ph+"\" alt=\"\" loading=\"lazy\">" : "")+"</span><span><b>"+esc(p.n)+"</b><small>"+esc(CATNAME[p.c]||"")+"</small></span>"+(r ? "<span class=\"rb\" style=\"--rc:"+r[2]+"\">"+esc(r[1])+"</span>" : "")+"</button>"; }).join("")+(favs.length > 12 ? "<p class=\"rc-empty\">und "+(favs.length - 12)+" weitere</p>" : "")+"</section>";
  // Tagebuch
  var jd = ds.filter(function(D){ var J = (t.journal||{})[D.key]; return J && J.text; });
  if(jd.length) h += "<section class=\"rc-sec\"><h2 class=\"rc-h rc-rv\">Tagebuch</h2>"+jd.map(function(D){ var tx = String(t.journal[D.key].text);
    return "<button type=\"button\" class=\"trc-j rc-glass rc-rv\" data-trc=\"day\" data-day=\""+D.key+"\"><small>Tag "+D.n+" · "+esc(D.title)+"</small>"+esc(tx.length > 220 ? tx.slice(0, 217).replace(/\s+\S*$/, "")+" …" : tx)+"</button>"; }).join("")+"</section>";
  h += "<section class=\"rc-sec\"><button type=\"button\" class=\"rc-next rc-glass rc-rv\" data-trc=\"close\"><span><small>Ende des Rückblicks</small><b>Zurück zur Reise</b></span><span class=\"ar\">✓</span></button></section><div class=\"rc-end\"></div></div>";
  return h;
}
function trcObserve(root){
  if(TRC.io) TRC.io.disconnect();
  if(!("IntersectionObserver" in window) || reduceMotion){ root.querySelectorAll(".rc-rv").forEach(function(x){ x.classList.add("in"); }); return; }
  TRC.io = new IntersectionObserver(function(es){ es.forEach(function(e){ if(e.isIntersecting){ e.target.classList.add("in"); TRC.io.unobserve(e.target); } }); }, {root:root, threshold:.12});
  root.querySelectorAll(".rc-rv").forEach(function(x){ TRC.io.observe(x); });
}
function openTripRecap(){
  if(!T() || T().ziel) return;
  var el = $("trc");
  if(!el){ el = document.createElement("div"); el.id = "trc"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Reise-Rückblick"); el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", function(e){ var b = e.target.closest("[data-trc]"); if(!b) return; var a = b.getAttribute("data-trc");
      if(a==="close") closeTripRecap(); else if(a==="story") openStory(); else if(a==="pdf") pdfAsk(); else if(a==="day"){ var k = b.getAttribute("data-day"); if(k && dayByKey(k)) openRecap(k); } }); }
  closeMenus && closeMenus(); document.body.classList.add("rc-on");
  el.style.setProperty("--dc", "#0A84FF"); el.innerHTML = trcHTML(); el.scrollTop = 0; el.hidden = false;
  fillPhotos(el); trcObserve(el); setTimeout(function(){ rcCountUp(el); }, 250);
  requestAnimationFrame(function(){ requestAnimationFrame(function(){ el.classList.add("on"); }); });
}
function closeTripRecap(){ var el = $("trc"); if(!el || el.hidden) return; if(TRC.io) TRC.io.disconnect(); el.classList.remove("on");
  if(!$("rc") || $("rc").hidden) document.body.classList.remove("rc-on");
  setTimeout(function(){ el.hidden = true; el.innerHTML = ""; }, reduceMotion ? 0 : 360); }
/* ---------- Reise-Story: Folien laufen von selbst weiter (Instagram-artig), Fotos im Mittelpunkt.
   Rechts tippen = weiter, links = zurück, halten = Pause. Nur die aktuelle Folie im DOM, das nächste Foto wird vorgeladen (Speicher am iPhone). ---------- */
var TRS = {sl:[], i:0, t0:0, el:0, raf:0, pz:false, f:1, hold:0, held:false, wait:false};
/* Fotos eines Tages: Highlight des Tages zuerst, dann Lieblingsorte, dann gleichmäßig verteilt; private Fotos nur für Mitreisende (pubOf filtert bei Beobachtern ohnehin) */
function trsDayPhotos(D, n){
  var t = T(), s = rcStops(D.key), J = (t.journal||{})[D.key] || {}, rt = rateMap(t, S.cur);
  var all = rcPhotos(s.list); if(!all.length) return [];
  var sc = function(x){ var p = P(x.id) || {}, r = rt[rootOf(x.id)] || 0; return (J.hl && p.n===J.hl ? 0 : r===1 ? 1 : r===2 ? 2 : 3); };
  var first = [], rest = [];
  all.forEach(function(x, i){ (sc(x) < 3 ? first : rest).push(x); });
  first.sort(function(a, b){ return sc(a) - sc(b); });
  var out = first.slice(0, n), k = n - out.length;
  if(k > 0 && rest.length){ var step = rest.length / k; for(var i=0;i<k && i<rest.length;i++) out.push(rest[Math.min(rest.length - 1, Math.floor(i*step))]); }
  var seen = {}; return out.filter(function(x){ if(seen[x.ph]) return false; seen[x.ph] = 1; return true; });
}
function trsSlides(){
  var t = T(), x = tripStats(t), ds = days(), favs = trcFavs(), hero = trcHero(), out = [];
  out.push({k:"title", du:5000, ph:hero});
  out.push({k:"nums", du:6000});
  var pts = []; ds.forEach(function(D){ rcStops(D.key).list.forEach(function(id){ var p = P(id); if(p && T().done[id] && hasLoc(p)) pts.push({la:+p.la, lo:+p.lo, d:D}); }); });
  if(pts.length > 1) out.push({k:"route", du:6000, pts:pts});
  ds.forEach(function(D){ var ph = trsDayPhotos(D, 5), s = rcStops(D.key); if(!ph.length && s.pre) return;
    out.push({k:"day", du:5000, D:D, ph:ph[0] && ph[0].ph});
    ph.slice(1).forEach(function(q){ out.push({k:"photo", du:4000, D:D, ph:q.ph, id:q.id}); }); });
  if(favs.length) out.push({k:"favs", du:6500, favs:favs});
  out.push({k:"end", du:0});
  return out;
}
function trsPubCands(){ if(isRO() || !acct.user) return []; return trcFavs().filter(function(id){ var ro = rootOf(id); return visOf(ro)==="trip" && wasVisited(ro); }); }
function trsHTML(S0){
  if(S0.k.charAt(0)==="y") return yrHTML(S0);
  var t = T(), x = tripStats(t), I = function(ph){ return ph ? "<div class=\"trs-bg\"><img data-ph=\""+ph+"\" alt=\"\"></div>" : "<div class=\"trs-bg\"></div>"; };
  var du = " style=\"--du:"+Math.round((S0.du||5000)*TRS.f)+"ms"+(S0.D ? ";--dc:"+rcColor(S0.D) : "")+"\"";
  if(S0.k==="title"){ var m = trcMates(S.cur);
    return "<div class=\"trs-s"+(S0.ph ? " ph" : " gl")+"\""+du+">"+I(S0.ph)+"<div class=\"trs-k\"><i></i>Eure Reise</div><div class=\"trs-big\">"+esc(t.name||"Reise")+"</div><div class=\"trs-t\">"+esc(trcRange(t))+"</div>"+(m.length ? "<div class=\"trs-sub\">mit "+esc(m.join(", "))+"</div>" : "")+"</div>"; }
  if(S0.k==="nums"){ var g = function(b, l){ return "<div class=\"rc-glass\"><b>"+b+"</b><span>"+l+"</span></div>"; };
    return "<div class=\"trs-s gl trs-mid\" style=\"justify-content:flex-start;padding-top:calc(env(safe-area-inset-top,0px) + 110px)\">"+I("")+"<div class=\"trs-k\"><i></i>In Zahlen</div><div class=\"trs-num\">"+x.days+"</div><div class=\"trs-t\" style=\"opacity:.8\">"+(x.days===1 ? "Tag" : "Tage")+" unterwegs</div><div class=\"trs-g\">"+
      g(x.places, x.places===1 ? "besuchter Ort" : "besuchte Orte")+g(x.km ? "≈ "+kmN(x.km)+" "+uLbl() : "–", "unterwegs")+g(x.photos, x.photos===1 ? "Foto" : "Fotos")+
      (x.flights ? g(x.flights, (x.flights===1 ? "Flug · " : "Flüge · ")+kmN(x.flKm)+" "+uLbl()) : g(x.cities, x.cities===1 ? "Ziel" : "Ziele"))+g(x.favs, x.favs===1 ? "Lieblingsort" : "Lieblingsorte")+g((t.orte||[]).length || 1, (t.orte||[]).length > 1 ? "Ziele" : "Ziel")+
      "</div>"+(x.km ? "<div class=\"trs-note\" style=\"margin-top:16px\">km geschätzt aus den besuchten Orten</div>" : "")+"</div>"; }
  if(S0.k==="route"){
    var P0 = S0.pts, la0 = Math.min.apply(null, P0.map(function(p){ return p.la; })), la1 = Math.max.apply(null, P0.map(function(p){ return p.la; })), lo0 = Math.min.apply(null, P0.map(function(p){ return p.lo; })), lo1 = Math.max.apply(null, P0.map(function(p){ return p.lo; }));
    var kx = Math.cos((la0 + la1)/2*Math.PI/180), w = Math.max(1e-4, (lo1 - lo0)*kx), h = Math.max(1e-4, la1 - la0), sc = Math.min(100/w, 140/h);
    var X = function(p){ return 50 + ((p.lo - (lo0 + lo1)/2)*kx)*sc; }, Y = function(p){ return 70 - (p.la - (la0 + la1)/2)*sc; };
    var path = "", lines = "", dots = "", tot = 0, last = null;
    P0.forEach(function(p, i){ if(i && last){ tot += Math.hypot(X(p) - X(last), Y(p) - Y(last)); } last = p; });
    var segs = {}; P0.forEach(function(p){ var k = p.d.key; (segs[k] = segs[k] || {c:rcColor(p.d), p:[]}).p.push(p); });
    Object.keys(segs).forEach(function(k){ var sg = segs[k]; if(sg.p.length > 1) lines += "<polyline points=\""+sg.p.map(function(p){ return X(p).toFixed(2)+","+Y(p).toFixed(2); }).join(" ")+"\" fill=\"none\" stroke=\""+sg.c+"\" stroke-width=\"1.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" pathLength=\"1\" class=\"trs-ln\"/>";
      dots += sg.p.map(function(p){ return "<circle cx=\""+X(p).toFixed(2)+"\" cy=\""+Y(p).toFixed(2)+"\" r=\"1.5\" fill=\""+sg.c+"\" stroke=\"#fff\" stroke-width=\".5\"/>"; }).join(""); });
    var fl = (t.flights||[]).filter(function(f){ return f && f.a && f.b; }).map(function(f){ return "<span class=\"rc-glass\">Flug "+esc(f.a.c||"")+" → "+esc(f.b.c||"")+"</span>"; }).join("");
    var nd = Object.keys(segs).length;
    return "<div class=\"trs-s gl\""+du+">"+I("")+"<div class=\"trs-map\"><svg viewBox=\"0 0 100 140\" preserveAspectRatio=\"xMidYMid meet\" aria-hidden=\"true\">"+lines+dots+"</svg></div><div class=\"trs-k\"><i></i>Eure Route</div><div class=\"trs-t\" style=\"font-size:24px;margin-top:10px\">"+nd+(nd===1 ? " Tag, " : " Tage, ")+x.places+(x.places===1 ? " Ort" : " Orte")+"</div>"+(fl ? "<div class=\"trs-fl\">"+fl+"</div>" : "")+"</div>"; }
  if(S0.k==="day"){ var D = S0.D, J = (t.journal||{})[D.key] || {}, s = rcStops(D.key), nm = (D.ort && (t.orte||[]).length > 1 ? D.ort.n : "") || J.hl || (s.list[0] && P(s.list[0]) ? P(s.list[0]).n : ""), ld = D.title || "";
    return "<div class=\"trs-s"+(S0.ph ? " ph" : " gl")+"\""+du+">"+I(S0.ph)+"<div class=\"trs-k\"><i></i>Tag "+D.n+" · "+esc(ld)+"</div><div class=\"trs-big\" style=\"font-size:clamp(34px,11vw,56px)\">"+esc(nm || "Tag "+D.n)+"</div>"+
      (J.hl ? "<div class=\"trs-fav rc-glass\" style=\"--cc:#FFD60A\"><span style=\"color:#FFD60A;font-size:18px\">★</span><span><b>"+esc(J.hl)+"</b><small>Highlight des Tages</small></span></div>" : "")+
      "<button type=\"button\" class=\"trs-btn sec\" data-trs=\"day\" data-day=\""+D.key+"\">Tag ansehen</button></div>"; }
  if(S0.k==="photo"){ var p = P(S0.id) || {}, D2 = S0.D;
    return "<div class=\"trs-s ph\""+du+">"+I(S0.ph)+"<div class=\"trs-cap\">"+esc(p.n||"")+"<small>Tag "+D2.n+" · "+esc(D2.title||"")+"</small></div></div>"; }
  if(S0.k==="favs"){ return "<div class=\"trs-s gd\" style=\"justify-content:flex-start;padding-top:calc(env(safe-area-inset-top,0px) + 100px)\">"+I("")+"<div class=\"trs-k\"><i style=\"background:#FFD60A;box-shadow:0 0 12px #FFD60A\"></i>Eure Lieblingsorte</div><div style=\"height:12px\"></div>"+
      S0.favs.slice(0, 5).map(function(id){ var p = P(id), ph = photosAll(id)[0], r = rateDef(rateOf(id)); return "<div class=\"trs-fav rc-glass\" style=\"--cc:"+catCol(p.c)+"\"><span class=\"th\">"+(ph ? "<img data-ph=\""+ph+"\" alt=\"\">" : "")+"</span><span><b>"+esc(p.n)+"</b><small>"+esc(CATNAME[p.c]||"")+"</small></span>"+(r ? "<span class=\"rb\" style=\"--rc:"+r[2]+"\">"+esc(r[1])+"</span>" : "")+"</div>"; }).join("")+
      (S0.favs.length > 5 ? "<div class=\"trs-note\">+ "+(S0.favs.length - 5)+" weitere</div>" : "")+"</div>"; }
  // Schluss: Empfehlungen weitergeben (bewusst, einzeln wählbar); Story bleibt hier stehen
  var c = trsPubCands();
  return "<div class=\"trs-s gg trs-mid\">"+I("")+"<div class=\"trs-k\"><i style=\"background:#30D158;box-shadow:0 0 12px #30D158\"></i>"+(c.length ? "Gib deine Tipps weiter" : "Ende der Reise")+"</div>"+
    (c.length ? "<div class=\"trs-t\" style=\"font:800 30px/1.12 var(--f-body,system-ui);letter-spacing:-.02em;margin-top:14px\">"+c.length+(c.length===1 ? " Lieblingsort ist" : " Lieblingsorte sind")+" noch nicht veröffentlicht.</div><div class=\"trs-sub\" style=\"font-size:16px;line-height:1.4;margin-top:10px\">Für Freunde veröffentlichen, damit sie deine Tipps bei ihrer Reise finden?</div>"+
      "<button type=\"button\" class=\"trs-btn pri\" data-trs=\"pub\" style=\"margin-top:24px\">Orte auswählen und veröffentlichen</button>" : "<div class=\"trs-t\" style=\"font:800 30px/1.12 var(--f-body,system-ui);margin-top:14px\">"+esc(t.name||"Reise")+"</div>")+
    (pdfCan() ? "<button type=\"button\" class=\"trs-btn sec\" data-trs=\"pdf\">Als PDF sichern</button>" : "")+"<button type=\"button\" class=\"trs-btn sec\" data-trs=\"again\">Nochmal ansehen</button><button type=\"button\" class=\"trs-btn sec\" data-trs=\"close\">Zum Rückblick</button>"+
    (c.length ? "<div class=\"trs-note\">Nichts wird automatisch veröffentlicht.</div>" : "")+"</div>";
}
/* ---------- Jahresrückblick „Dein Reisejahr“ als Story: alle eigenen, begonnenen Reisen des Jahres ---------- */
function yrTrips(y){ var tk = todayKeySafe() || todayKey();
  return Object.keys(S.trips).filter(function(tid){ var t = S.trips[tid]; return t && !t.ziel && !isViewerOf(tid) && !t.arch && !(t.starter && t.seed) && t.start && t.start.slice(0, 4)===String(y) && t.start <= tk; })
    .sort(function(a, b){ return S.trips[a].start < S.trips[b].start ? -1 : 1; }); }
function yrYear(){ var y = +(todayKey().slice(0, 4)); return yrTrips(y).length ? y : yrTrips(y - 1).length ? y - 1 : 0; }
function yrPick(arr, n){ if(arr.length <= n) return arr.slice(); var out = [], st = arr.length / n; for(var i=0;i<n;i++) out.push(arr[Math.floor(i*st + st/2)]); return out; }
function yrSlides(y){
  var ids = yrTrips(y), out = [], tot = {days:0, places:0, km:0, flights:0, photos:0, cities:{}}, favs = [];
  var tk = todayKeySafe();
  ids.forEach(function(tid){ var t = S.trips[tid], x = tripStats(t), d = x.days;
    if(tk && t.end && t.end > tk){ var A = parseD(t.start), B = parseD(tk); if(A && B) d = Math.max(0, Math.round((B - A)/864e5) + 1); } // laufende Reise: bisherige Tage (wie im Profil)
    tot.days += d; tot.places += x.places; tot.km += x.km + x.flKm; tot.flights += x.flights; tot.photos += x.photos;
    (t.orte||[]).forEach(function(o){ if(o && o.n) tot.cities[norm(o.n)] = 1; });
    var rm = rateMap(t, tid); Object.keys(rm).forEach(function(pid){ var p = t.places[pid]; if(p && !p.of && rm[pid]===1) favs.push({tid:tid, pid:pid, n:p.n, c:p.c, ph:((t.photos||{})[pid]||[])[0] || ""}); }); });
  var all = []; ids.forEach(function(tid){ tripPhotos(tid).forEach(function(ph){ all.push(ph); }); });
  out.push({k:"ytitle", du:5000, ph:yrPick(all, 1)[0] || "", y:y, n:ids.length});
  out.push({k:"ynums", du:6500, tot:tot, n:ids.length});
  ids.forEach(function(tid){ var t = S.trips[tid], phs = tripPhotos(tid), cv = tripCover(tid);
    out.push({k:"ytrip", du:5000, tid:tid, ph:cv || "", col:tripColor(tid)});
    yrPick(phs.filter(function(x){ return x!==cv; }), 3).forEach(function(ph){ out.push({k:"yphoto", du:4000, tid:tid, ph:ph}); }); });
  if(favs.length) out.push({k:"yfavs", du:6500, favs:favs});
  out.push({k:"yend", du:0, y:y});
  return out;
}
function yrHTML(S0){
  var I = function(ph){ return ph ? "<div class=\"trs-bg\"><img data-ph=\""+ph+"\" alt=\"\"></div>" : "<div class=\"trs-bg\"></div>"; }, du = " style=\"--du:"+Math.round((S0.du||5000)*TRS.f)+"ms\"";
  if(S0.k==="ytitle") return "<div class=\"trs-s"+(S0.ph ? " ph" : " gl")+"\""+du+">"+I(S0.ph)+"<div class=\"trs-k\"><i></i>Dein Reisejahr</div><div class=\"trs-big\">"+S0.y+"</div><div class=\"trs-t\">"+S0.n+(S0.n===1 ? " Reise" : " Reisen")+"</div></div>";
  if(S0.k==="ynums"){ var x = S0.tot, g = function(b, l){ return "<div class=\"rc-glass\"><b>"+b+"</b><span>"+l+"</span></div>"; }, nc = Object.keys(x.cities).length;
    return "<div class=\"trs-s gl\" style=\"justify-content:flex-start;padding-top:calc(env(safe-area-inset-top,0px) + 110px)\">"+I("")+"<div class=\"trs-k\"><i></i>Dein Jahr in Zahlen</div><div class=\"trs-num\">"+x.days+"</div><div class=\"trs-t\" style=\"opacity:.8\">"+(x.days===1 ? "Tag" : "Tage")+" unterwegs</div><div class=\"trs-g\">"+
      g(S0.n, S0.n===1 ? "Reise" : "Reisen")+g(nc || "–", nc===1 ? "Ziel" : "Ziele")+g(x.places, "besuchte Orte")+g(x.km ? "≈ "+kmN(x.km) : "–", uLbl())+g(x.flights, x.flights===1 ? "Flug" : "Flüge")+g(x.photos, "Fotos")+"</div></div>"; }
  if(S0.k==="ytrip"){ var t = S.trips[S0.tid] || {}, x2 = tripStats(t);
    return "<div class=\"trs-s"+(S0.ph ? " ph" : " gl")+"\""+du+">"+I(S0.ph)+"<div class=\"trs-k\"><i style=\"background:"+S0.col+";box-shadow:0 0 12px "+S0.col+"\"></i>"+esc(trcRange(t))+"</div><div class=\"trs-big\" style=\"font-size:clamp(36px,12vw,64px)\">"+esc(t.name||"Reise")+"</div><div class=\"trs-sub\">"+x2.days+(x2.days===1 ? " Tag" : " Tage")+" · "+x2.places+(x2.places===1 ? " Ort" : " Orte")+" · "+x2.photos+(x2.photos===1 ? " Foto" : " Fotos")+"</div></div>"; }
  if(S0.k==="yphoto"){ var t3 = S.trips[S0.tid] || {}, pid = Object.keys(t3.photos||{}).filter(function(k){ return (t3.photos[k]||[]).indexOf(S0.ph) > -1; })[0], pn = pid && t3.places && t3.places[pid] ? t3.places[pid].n : "";
    return "<div class=\"trs-s ph\""+du+">"+I(S0.ph)+"<div class=\"trs-cap\">"+esc(pn || t3.name || "")+"<small>"+esc(t3.name||"")+"</small></div></div>"; }
  if(S0.k==="yfavs") return "<div class=\"trs-s gd\" style=\"justify-content:flex-start;padding-top:calc(env(safe-area-inset-top,0px) + 100px)\">"+I("")+"<div class=\"trs-k\"><i style=\"background:#FFD60A;box-shadow:0 0 12px #FFD60A\"></i>Deine Outstanding-Orte</div><div style=\"height:12px\"></div>"+
    S0.favs.slice(0, 6).map(function(f){ return "<div class=\"trs-fav rc-glass\" style=\"--cc:"+catCol(f.c)+"\"><span class=\"th\">"+(f.ph ? "<img data-ph=\""+f.ph+"\" alt=\"\">" : "")+"</span><span><b>"+esc(f.n)+"</b><small>"+esc((S.trips[f.tid]||{}).name||"")+"</small></span></div>"; }).join("")+
    (S0.favs.length > 6 ? "<div class=\"trs-note\">+ "+(S0.favs.length - 6)+" weitere</div>" : "")+"</div>";
  return "<div class=\"trs-s gg trs-mid\">"+I("")+"<div class=\"trs-k\"><i style=\"background:#30D158;box-shadow:0 0 12px #30D158\"></i>Das war "+S0.y+"</div><div class=\"trs-t\" style=\"font:800 30px/1.12 var(--f-body,system-ui);margin-top:14px\">Wohin geht es als Nächstes?</div>"+
    "<button type=\"button\" class=\"trs-btn sec\" data-trs=\"again\" style=\"margin-top:24px\">Nochmal ansehen</button><button type=\"button\" class=\"trs-btn sec\" data-trs=\"close\">Schließen</button></div>";
}
function openYearStory(y){ y = y || yrYear(); if(!y || !yrTrips(y).length){ toast("Noch keine Reise in diesem Jahr", false); return; } openStory(y); }
function trsBars(){ var b = TRS.box.querySelector(".trs-bars"); b.innerHTML = TRS.sl.map(function(x, i){ return "<i class=\""+(i < TRS.i ? "d" : "")+"\"><b></b></i>"; }).join(""); }
function trsShow(i){
  TRS.i = Math.max(0, Math.min(TRS.sl.length - 1, i)); TRS.el = 0; TRS.t0 = performance.now(); TRS.wait = false;
  var S0 = TRS.sl[TRS.i], st = TRS.box.querySelector(".trs-st"); st.innerHTML = trsHTML(S0); fillPhotos(st);
  TRS.box.querySelector(".trs-p").textContent = (TRS.i + 1)+" / "+TRS.sl.length;
  // Foto-Folie: Zeit läuft erst, wenn das Foto da ist (höchstens 2 s warten)
  var im = st.querySelector(".trs-bg img"); if(im && !im.complete){ TRS.wait = true; var go = function(){ if(TRS.wait){ TRS.wait = false; TRS.t0 = performance.now(); } }; im.addEventListener("load", go); setTimeout(go, 2000); }
  // nächstes Foto vorladen (nur eins)
  var nx = TRS.sl[TRS.i + 1]; if(nx && nx.ph && typeof phGet==="function") phGet(nx.ph).catch(function(){});
  trsBars(); trsTick();
}
function trsTick(){
  cancelAnimationFrame(TRS.raf);
  var S0 = TRS.sl[TRS.i], bar = TRS.box && TRS.box.querySelectorAll(".trs-bars i")[TRS.i]; if(!S0 || !bar) return;
  var du = (S0.du||0)*TRS.f;
  (function step(now){
    if(!TRS.box || TRS.box.hidden) return;
    if(TRS.pz || TRS.wait || document.hidden){ TRS.t0 = now - TRS.el; TRS.raf = requestAnimationFrame(step); return; }
    TRS.el = now - TRS.t0;
    if(!du){ bar.firstChild.style.width = "100%"; return; } // Schluss-Folie bleibt stehen
    bar.firstChild.style.width = Math.min(100, TRS.el/du*100)+"%";
    if(TRS.el >= du){ if(TRS.i < TRS.sl.length - 1) trsShow(TRS.i + 1); return; }
    TRS.raf = requestAnimationFrame(step);
  })(performance.now());
}
function trsPause(on){ TRS.pz = on; if(TRS.box) TRS.box.classList.toggle("pz", on); }
function openStory(yr){
  if(!yr && (!T() || T().ziel)) return;
  var el = $("trs");
  if(!el){ el = document.createElement("div"); el.id = "trs"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Reise-Story"); el.hidden = true; document.body.appendChild(el); noPinch(el);
    el.innerHTML = "<div class=\"trs-st\"></div><div class=\"trs-bars\"></div><div class=\"trs-top\"><span class=\"av\"></span><span class=\"trs-n\"></span><span class=\"trs-p\"></span><button type=\"button\" class=\"trs-x\" data-trs=\"close\" aria-label=\"Story schließen\">×</button></div>"+
      "<div class=\"trs-pz\"><svg viewBox=\"0 0 20 20\" width=\"26\" height=\"26\" fill=\"#fff\" aria-hidden=\"true\"><rect x=\"5\" y=\"4\" width=\"3.2\" height=\"12\" rx=\"1\"/><rect x=\"11.8\" y=\"4\" width=\"3.2\" height=\"12\" rx=\"1\"/></svg></div>";
    var down = null;
    el.addEventListener("pointerdown", function(e){ if(e.target.closest("[data-trs],.trs-pub")) return; down = {x:e.clientX, t:Date.now()}; TRS.held = false; clearTimeout(TRS.hold); TRS.hold = setTimeout(function(){ TRS.held = true; trsPause(true); }, 220); });
    var up = function(e){ clearTimeout(TRS.hold); if(!down) return; var d = down; down = null; if(TRS.held){ TRS.held = false; if(!pulledRecently(el)) trsPause(false); return; }
      if(e.type==="pointercancel" || pulledRecently(el)) return; if(d.x < el.clientWidth*0.3) trsShow(TRS.i - 1); else if(TRS.i < TRS.sl.length - 1) trsShow(TRS.i + 1); };
    el.addEventListener("pointerup", up); el.addEventListener("pointercancel", up);
    // Wischen nach unten schließt (gemeinsame Funktion pullDown)
    pullDown(el, {mover:function(){ return el.querySelector(".trs-st"); }, fade:function(){ return [].slice.call(el.querySelectorAll(".trs-bars,.trs-top")); },
      skip:function(e){ return !!(e.target.closest && e.target.closest(".trs-pub")); }, begin:function(){ clearTimeout(TRS.hold); trsPause(true); }, cancel:function(){ trsPause(false); }, done:function(){ closeStory(); }});
    el.addEventListener("click", function(e){ var b = e.target.closest("[data-trs]"); if(!b) return; e.stopPropagation(); var a = b.getAttribute("data-trs");
      if(a==="close") closeStory(); else if(a==="again") trsShow(0); else if(a==="pub") trsPubAsk(); else if(a==="pdf"){ trsPause(true); pdfAsk(); }
      else if(a==="day"){ var k = b.getAttribute("data-day"); trsPause(true); if(k && dayByKey(k)){ closeStory(); if(!trcOpen()) openTripRecap(); openRecap(k); } } });
    el.addEventListener("contextmenu", function(e){ e.preventDefault(); });
  }
  TRS.box = el; TRS.yr = yr || 0; TRS.sl = yr ? yrSlides(yr) : trsSlides(); trsPause(false);
  var t = T() || {}, av = el.querySelector(".trs-top .av"); el.querySelector(".trs-n").textContent = yr ? "Dein Reisejahr "+yr : "Reise-Story · "+(t.name||"Reise");
  av.textContent = yr ? String(yr).slice(2) : tripInitials(t.name); av.style.background = yr ? "#0A84FF" : tripColor(S.cur);
  closeMenus && closeMenus(); document.body.classList.add("rc-on"); el.hidden = false; trsShow(0);
  requestAnimationFrame(function(){ requestAnimationFrame(function(){ el.classList.add("on"); }); });
}
function closeStory(){ var el = $("trs"); if(!el || el.hidden) return; cancelAnimationFrame(TRS.raf); clearTimeout(TRS.hold); el.classList.remove("on"); var p = el.querySelector(".trs-pub"); if(p) p.remove();
  if(!trcOpen() && (!$("rc") || $("rc").hidden)) document.body.classList.remove("rc-on");
  setTimeout(function(){ el.hidden = true; el.querySelector(".trs-st").innerHTML = ""; }, reduceMotion ? 0 : 300); }
function trsOpen(){ var el = $("trs"); return !!(el && !el.hidden); }
/* Lieblingsorte für Freunde veröffentlichen: bewusst, einzeln abwählbar; Fotos und Notizen bleiben in der Reise */
function trsPubAsk(){
  var c = trsPubCands(); if(!c.length) return; trsPause(true);
  var d = document.createElement("div"); d.className = "trs-pub";
  d.innerHTML = "<div class=\"cf-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"trsPubT\"><b id=\"trsPubT\">Für Freunde veröffentlichen</b><p>Deine Freunde sehen diese Orte mit deiner Bewertung und bekommen sie vorgeschlagen. Fotos und Notizen bleiben in der Reise, die gibst du im Ort einzeln frei.</p><div class=\"tp-list\">"+
    c.map(function(id){ var p = P(id), r = rateDef(rateOf(id)); return "<label><input type=\"checkbox\" checked data-id=\""+id+"\"><span>"+esc(p.n)+"<small>"+esc(r ? r[1] : "")+" · "+esc(CATNAME[p.c]||"")+"</small></span></label>"; }).join("")+
    "</div><div class=\"cf-row\"><button type=\"button\" class=\"cf-no\" data-tp=\"no\">Abbrechen</button><button type=\"button\" class=\"cf-ok\" data-tp=\"ok\">Veröffentlichen</button></div></div>";
  TRS.box.appendChild(d);
  var upd = function(){ var n = d.querySelectorAll("input:checked").length; var b = d.querySelector("[data-tp=ok]"); b.disabled = !n; b.textContent = n ? "Veröffentlichen ("+n+")" : "Veröffentlichen"; };
  d.addEventListener("change", upd); upd();
  d.addEventListener("click", function(e){ e.stopPropagation(); var b = e.target.closest("[data-tp]"); if(!b && e.target!==d) return; var a = b ? b.getAttribute("data-tp") : "no";
    if(a==="ok"){ var t = T(), pb = (acct.user && acct.user.uid) || 1, ids = [].slice.call(d.querySelectorAll("input:checked")).map(function(x){ return x.getAttribute("data-id"); });
      t.privP = t.privP || {}; t.pubP = t.pubP || {};
      ids.forEach(function(id){ var ro = rootOf(id); visitIds(ro).forEach(function(k){ delete t.privP[k]; delete t.pubP[k]; }); t.pubP[ro] = pb; });
      save(); ids.forEach(function(id){ phPrivSync(photosAll(rootOf(id))); }); cmResync(); pubCmSyncSoon(); recSyncSoon();
      toast(ids.length===1 ? "1 Ort für Freunde veröffentlicht" : ids.length+" Orte für Freunde veröffentlicht", false); d.remove(); trsShow(TRS.i); return; }
    d.remove(); trsPause(false); });
  d.addEventListener("pointerdown", function(e){ e.stopPropagation(); }); d.addEventListener("pointerup", function(e){ e.stopPropagation(); });
}
function rcLb(ph){
  var i = Math.max(0, RC.ph.indexOf(ph)), lb = document.createElement("div"); lb.className = "rc-lb"; lb.id = "rcLb";
  lb.innerHTML = RC.ph.map(function(x, j){ return "<figure><img data-ph=\""+x+"\" alt=\"\"><figcaption>"+(j+1)+" / "+RC.ph.length+"</figcaption></figure>"; }).join("");
  var x = document.createElement("button"); x.type = "button"; x.className = "rc-x rc-glass rc-lbx"; x.id = "rcLbX"; x.setAttribute("aria-label", "Foto schließen"); x.textContent = "×";
  x.addEventListener("click", function(){ var ph0 = rcLbPh(); rcLbClose(); rcGoToPh(ph0); }); lb.addEventListener("click", function(e){ if(e.target===lb || e.target.tagName==="FIGURE") rcLbClose(); });
  var sd = document.createElement("div"); sd.className = "rc-lbside"; sd.id = "rcLbSide";
  document.body.appendChild(lb); document.body.appendChild(x); document.body.appendChild(sd); fillPhotos(lb);
  lb.scrollLeft = i * lb.clientWidth; RC.lbi = i; rcLbSide();
  var lbt = 0; lb.addEventListener("scroll", function(){ clearTimeout(lbt); lbt = setTimeout(function(){ var j = Math.round(lb.scrollLeft / Math.max(1, lb.clientWidth)); if(j!==RC.lbi){ RC.lbi = j; rcLbSide(); } }, 90); }, {passive:true});
  rcZoom(lb); rcLbSwipe(lb);
}
/* Vollbild im Rückblick: von oben nach unten ziehen schließt das Foto und springt zur Stelle dieses Fotos im Rückblick */
function rcLbSwipe(lb){ dragDownClose(lb, function(){ return [$("rcLbX"), $("rcLbSide")].concat([].slice.call(lb.querySelectorAll("figcaption"))).filter(Boolean); }, function(){ var ph = rcLbPh(); rcLbClose(); rcGoToPh(ph); },
  function(){ return lb.children[Math.max(0, Math.min(lb.children.length - 1, Math.round(lb.scrollLeft / Math.max(1, lb.clientWidth))))]; }); }
/* Vollbild nach unten ziehen schließt (Fotos im Rückblick, Profilbild): el folgt dem Finger, others blenden aus, done schließt */
/* Foto herunterziehen zum Schließen – wie in Apple Fotos: Das Foto folgt dem Finger frei (auch seitlich), wird beim Ziehen
   kleiner, der dunkle Hintergrund blendet stufenlos aus, Knöpfe und Beschriftung verschwinden. Beim Loslassen schließt es nach
   Weg oder Schwung (o.close, sonst fliegt es in Wischrichtung weiter und o.done), sonst federt es sanft zurück.
   Bewegt wird nur per transform, gezeichnet einmal je Bildschirmbild (requestAnimationFrame).
   o: {el() = bewegtes Element, bg = Fläche mit dem Hintergrund, a = deren Deckkraft, fade() = auszublendende Elemente, close(s, vy), done()} */
function phPullMode(dx, dy){ return dy > 0 && dy >= Math.abs(dx) * 0.8 ? "v" : "h"; }
function phPull(o){
  var s = null, raf = 0, SPR = "cubic-bezier(.3,1.25,.45,1)", B = function(){ return typeof o.bg==="function" ? o.bg() : o.bg; };
  function k(d){ return Math.min(1, Math.max(0, d) / (innerHeight * .5)); }
  function paint(){ raf = 0; if(!s) return; var d = s.dy, ty = d < 0 ? d * .2 : d, sc = 1 - k(d) * .32;
    s.el.style.transform = "translate3d("+s.dx+"px,"+ty+"px,0) scale("+sc+")";
    B().style.background = "rgba(0,0,0,"+(o.a * (1 - Math.min(1, Math.max(0, d) / (innerHeight * .38)))).toFixed(3)+")";
    s.fade.forEach(function(n){ n.style.opacity = String(Math.max(0, 1 - Math.max(0, d) / 80)); }); }
  function clear(s0, ms){ setTimeout(function(){ if(s) return; s0.el.style.transition = ""; s0.el.style.transform = ""; s0.el.style.willChange = ""; s0.el.style.transformOrigin = ""; B().style.transition = ""; B().style.background = "";
    s0.fade.forEach(function(n){ n.style.transition = ""; n.style.opacity = ""; }); }, ms); }
  var api = {
    on:function(){ return !!s; },
    begin:function(x, y){ var el = o.el && o.el(); if(!el) return false; var now = performance.now();
      s = {x0:x, y0:y, dx:0, dy:0, el:el, fade:o.fade ? o.fade() : [], h:[{x:x, y:y, t:now}]};
      var rb = el.getBoundingClientRect(); el.style.transformOrigin = Math.round(x - rb.left)+"px "+Math.round(y - rb.top)+"px"; // um den Punkt unter dem Finger verkleinern
      el.style.transition = "none"; el.style.willChange = "transform"; B().style.transition = "none"; s.fade.forEach(function(n){ n.style.transition = "none"; }); return true; },
    move:function(x, y){ if(!s) return; var now = performance.now(); s.dx = x - s.x0; s.dy = y - s.y0; s.h.push({x:x, y:y, t:now});
      while(s.h.length > 2 && now - s.h[0].t > 90) s.h.shift(); if(!raf) raf = requestAnimationFrame(paint); },
    end:function(){ if(!s) return; if(raf){ cancelAnimationFrame(raf); raf = 0; } paint(); var s0 = s; s = null;
      var h = s0.h, a = h[0], b = h[h.length-1], dt = Math.max(1, b.t - a.t), vy = (b.y - a.y) / dt, vx = (b.x - a.x) / dt;
      if(performance.now() - b.t > 120){ vx = 0; vy = 0; }   // Finger lag zuletzt still: kein Schwung
      api.last = {dy:Math.round(s0.dy), vy:+vy.toFixed(2)};
      if(s0.dy > 110 || (vy > .4 && s0.dy > 20)){
        B().style.transition = ""; if(o.close && o.close(s0, vy)) return;
        // weiterfliegen in Wischrichtung, dabei ausblenden
        var ms = 240, sc = 1 - k(s0.dy) * .32, ty = s0.dy + Math.max(innerHeight * .45, vy * 320), tx = s0.dx + vx * 200;
        s0.el.style.transition = "transform "+ms+"ms cubic-bezier(.3,.6,.4,1), opacity "+ms+"ms ease"; s0.el.style.transform = "translate3d("+tx+"px,"+ty+"px,0) scale("+(sc * .9)+")"; s0.el.style.opacity = "0";
        B().style.transition = "background "+ms+"ms ease"; B().style.background = "rgba(0,0,0,0)";
        setTimeout(function(){ s0.el.style.opacity = ""; clear(s0, 0); if(o.done) o.done(); }, ms);
        return;
      }
      // sanft zurückfedern
      s0.el.style.transition = "transform .42s "+SPR; s0.el.style.transform = "translate3d(0,0,0) scale(1)";
      B().style.transition = "background .3s ease"; B().style.background = "rgba(0,0,0,"+o.a+")";
      s0.fade.forEach(function(n){ n.style.transition = "opacity .3s ease"; n.style.opacity = "1"; });
      clear(s0, 450);
    },
    cancel:function(){ if(!s) return; var s0 = s; s = null; if(raf){ cancelAnimationFrame(raf); raf = 0; } s0.el.style.transition = "transform .25s ease"; s0.el.style.transform = ""; clear(s0, 260); }
  };
  return api;
}
/* Wischen nach unten schließt – gemeinsame Funktion für Story-Vollbilder (Highlights, Stories, Reise-Story; Ferdinand 07.12.2026:
   „von oben nach unten wischen ist Standard, soll sehr smooth sein“). Bild folgt dem Finger (auch seitlich), wird um den Fingerpunkt kleiner,
   Hintergrund blendet aus, Knöpfe/Text verschwinden; ab 110 px oder mit Schwung fliegt es raus und schließt, sonst federt es zurück.
   o = {mover:fn → bewegtes Element, fade:fn → [Elemente], done:fn (nach dem Rausfliegen), skip:fn → true = jetzt nicht (z. B. Bereich offen),
        begin:fn (z. B. Pause), cancel:fn (zurückgefedert)}. root.__pulled = Zeitpunkt des letzten Ziehens (Tipp danach ignorieren). */
function pullDown(root, o){
  var sw = null, pull = phPull({el:o.mover, bg:root, a:1, fade:o.fade, done:o.done});
  root.addEventListener("touchstart", function(e){ sw = null; if(e.touches.length!==1 || (o.skip && o.skip(e))) return; var t = e.touches[0]; sw = {x:t.clientX, y:t.clientY, mode:null}; }, {passive:true});
  root.addEventListener("touchmove", function(e){ if(!sw) return;
    if(e.touches.length!==1){ if(sw.mode==="v") pull.end(); sw = null; return; }
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(dy > 0 && dy >= Math.abs(dx)) e.preventDefault(); if(Math.abs(dx) < 6 && Math.abs(dy) < 6) return; sw.mode = phPullMode(dx, dy);
      if(sw.mode==="v"){ if(!pull.begin(sw.x, sw.y)){ sw.mode = "x"; return; } if(o.begin) o.begin(); } }
    if(sw.mode!=="v") return; e.preventDefault(); root.__pulled = performance.now(); pull.move(t.clientX, t.clientY); }, {passive:false});
  var end = function(){ if(!sw) return; var s0 = sw; sw = null; if(s0.mode!=="v") return; root.__pulled = performance.now(); pull.end();
    var L = pull.last || {}; if(!(L.dy > 110 || (L.vy > .4 && L.dy > 20)) && o.cancel) o.cancel(); };
  root.addEventListener("touchend", end); root.addEventListener("touchcancel", end);
  return pull; }
function pulledRecently(root){ return !!(root && root.__pulled && performance.now() - root.__pulled < 400); }
function dragDownClose(lb, others, done, mover){
  var sw = null, pull = phPull({el:function(){ return mover ? mover() : lb.firstElementChild; }, bg:lb, a:.94, fade:function(){ return others ? others() : []; }, done:done});
  lb.addEventListener("touchstart", function(e){
    sw = null; if(e.touches.length!==1 || lb.classList.contains("zoomed")) return;
    var t = e.touches[0]; sw = {x:t.clientX, y:t.clientY, mode:null};
  }, {passive:true});
  lb.addEventListener("touchmove", function(e){
    if(!sw) return;
    if(e.touches.length!==1 || lb.classList.contains("zoomed")){ pull.cancel(); sw = null; return; }
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(dy > 0 && dy >= Math.abs(dx)) e.preventDefault(); if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = phPullMode(dx, dy); if(sw.mode==="v" && !pull.begin(sw.x, sw.y)) sw.mode = "x"; }
    if(sw.mode!=="v") return;
    e.preventDefault(); pull.move(t.clientX, t.clientY);
  }, {passive:false});
  function end(){ if(!sw) return; var s0 = sw; sw = null; if(s0.mode==="v") pull.end(); }
  lb.addEventListener("touchend", end); lb.addEventListener("touchcancel", end);
}
/* nach dem Schließen dorthin scrollen, wo das zuletzt angezeigte Foto im Rückblick steht (bevorzugt im selben Abschnitt wie beim Öffnen) */
function rcGoToPh(ph){
  var root = $("rc"); if(!root || root.hidden || !ph) return;
  var from = RC.lbFrom && root.contains(RC.lbFrom) ? RC.lbFrom : null, sec = from && (from.closest(".rc-mo") || from.closest(".rc-card")), el = null;
  var all = root.querySelectorAll("[data-rc=ph]");
  if(sec && sec.classList.contains("rc-mo")) el = sec.querySelector("[data-rc=ph][data-ph=\""+ph+"\"]");
  if(!el) for(var i=0;i<all.length;i++){ if(all[i].getAttribute("data-ph")===ph && (!sec || !sec.classList.contains("rc-mo") || !all[i].closest(".rc-mo"))){ el = all[i]; break; } }
  if(!el) for(var j=0;j<all.length;j++){ if(all[j].getAttribute("data-ph")===ph){ el = all[j]; break; } }
  if(!el) return;
  var r = el.getBoundingClientRect(), rr = root.getBoundingClientRect();
  root.scrollTop += (r.top - rr.top) - (root.clientHeight - r.height)/2;
  var strip = el.closest(".rc-strip"); if(strip){ var sr = strip.getBoundingClientRect(); strip.scrollLeft += (r.left - sr.left) - (strip.clientWidth - r.width)/2; }
  el.classList.add("rc-flash"); setTimeout(function(){ el.classList.remove("rc-flash"); }, 900);
}
/* Zoomen im Vollbild: zwei Finger zum Zoomen, ein Finger verschiebt das gezoomte Bild, Doppeltipp schaltet um */
function rcZoom(lb){
  var Z = null, last = 0, TP = null;
  function st(img){ return img._z || (img._z = {s:1, x:0, y:0}); }
  function paint(img){ var z = st(img); img.style.transform = "translate("+z.x+"px,"+z.y+"px) scale("+z.s+")"; lb.classList.toggle("zoomed", z.s > 1.01); }
  function clamp(img){ var z = st(img), w = img.offsetWidth, h = img.offsetHeight;
    if(z.s <= 1.01){ z.s = 1; z.x = 0; z.y = 0; return; }
    z.x = Math.min(0, Math.max(w - w*z.s, z.x)); z.y = Math.min(0, Math.max(h - h*z.s, z.y)); }
  function rel(img, cx, cy){ var r = img.getBoundingClientRect(), z = st(img); return [(cx - r.left)/z.s, (cy - r.top)/z.s]; }
  function zoomAt(img, s, cx, cy){ var z = st(img), r = img.getBoundingClientRect(), base = [r.left - z.x, r.top - z.y], p = rel(img, cx, cy);
    z.s = Math.max(1, Math.min(5, s)); z.x = cx - base[0] - p[0]*z.s; z.y = cy - base[1] - p[1]*z.s; clamp(img); paint(img); }
  lb.addEventListener("touchstart", function(e){
    var img = e.target.closest && e.target.closest(".rc-lb img"); if(!img){ Z = null; return; }
    var z = st(img);
    if(e.touches.length===2){ e.preventDefault(); var a = e.touches[0], b = e.touches[1];
      Z = {img:img, d:Math.hypot(a.clientX-b.clientX, a.clientY-b.clientY) || 1, s:z.s, cx:(a.clientX+b.clientX)/2, cy:(a.clientY+b.clientY)/2}; return; }
    if(e.touches.length===1){ var t = e.touches[0];
      TP = {img:img, x:t.clientX, y:t.clientY, at:Date.now(), moved:false};
      Z = z.s > 1.01 ? {img:img, pan:true, x:t.clientX, y:t.clientY, ox:z.x, oy:z.y} : null; }
  }, {passive:false});
  lb.addEventListener("touchmove", function(e){
    if(TP && e.touches.length===1 && Math.hypot(e.touches[0].clientX - TP.x, e.touches[0].clientY - TP.y) > 10) TP.moved = true;
    if(e.touches.length > 1 && TP) TP.moved = true;
    if(!Z) return; var z = st(Z.img);
    if(e.touches.length===2 && Z.d){ e.preventDefault(); var a = e.touches[0], b = e.touches[1], d = Math.hypot(a.clientX-b.clientX, a.clientY-b.clientY);
      zoomAt(Z.img, Z.s * d / Z.d, (a.clientX+b.clientX)/2, (a.clientY+b.clientY)/2); return; }
    if(e.touches.length===1 && Z.pan){ e.preventDefault(); var t = e.touches[0]; z.x = Z.ox + (t.clientX - Z.x); z.y = Z.oy + (t.clientY - Z.y); clamp(Z.img); paint(Z.img); }
  }, {passive:false});
  var end = function(e){
    // Doppeltipp: zwei kurze Tipps ohne Bewegung – schnelles Weiterwischen löst keinen Zoom mehr aus
    if(e.type==="touchend" && TP && !TP.moved && e.touches.length===0 && Date.now() - TP.at < 300){
      var now = Date.now(), img = TP.img, z = st(img), c = e.changedTouches[0];
      if(now - last < 320){ last = 0; e.preventDefault(); img.style.transition = "transform .25s ease"; if(z.s > 1.01){ z.s = 1; z.x = 0; z.y = 0; paint(img); } else zoomAt(img, 2.6, c.clientX, c.clientY); setTimeout(function(){ img.style.transition = ""; }, 260); Z = null; TP = null; return; }
      last = now;
    } else if(e.type==="touchend" && TP && TP.moved) last = 0;
    if(e.touches.length===0) TP = null;
    if(Z && e.touches.length===0){ clamp(Z.img); paint(Z.img); Z = null; } };
  lb.addEventListener("touchend", end); lb.addEventListener("touchcancel", end);
  // Safari-Seitenzoom innerhalb des Vollbilds unterdrücken (verhindert Abstürze bei großen Seiten)
  ["gesturestart","gesturechange","gestureend"].forEach(function(n){ lb.addEventListener(n, function(e){ e.preventDefault(); }, {passive:false}); });
  // beim Weiterblättern Zoom des vorigen Bildes zurücksetzen
  lb.addEventListener("scroll", function(){ lb.querySelectorAll("img").forEach(function(im){ if(im._z && im._z.s > 1 && !lb.classList.contains("zoomed")){ im._z = {s:1,x:0,y:0}; im.style.transform = ""; } }); }, {passive:true});
}
function rcLbPh(){ return RC.ph[RC.lbi || 0]; }
function rcLbSide(){
  var sd = $("rcLbSide"), ph = rcLbPh(); if(!sd || !ph) return;
  var nc = (CMTS["ph:"+ph] || []).length, SV = function(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  sd.innerHTML = (phSocial() ? "<button type=\"button\" class=\"pvi\" data-act=\"rclbcm\" aria-label=\"Kommentare und Gefällt mir\">"+SV(IC.comment)+"<span>"+(nc || "")+"</span></button>" : "")+
    (acct.user ? "<button type=\"button\" class=\"pvi\" data-act=\"rclbsend\" aria-label=\"Im Chat schicken\">"+SV(IC.send)+"</button>" : "")+
    (isViewer() ? "" : "<button type=\"button\" class=\"pvi\" data-act=\"rclbsave\" aria-label=\"In Fotos sichern\">"+SV(IC.download)+"</button>")+
    (phPlace(ph) ? "<button type=\"button\" class=\"pvi\" data-act=\"rclbopen\" aria-label=\"Alle Optionen zum Foto\">"+SV(IC.more)+"</button>" : "");
}
function rcLbFull(cm){ var ph = rcLbPh(), pid = ph && phPlace(ph); if(!pid || !P(pid)) return; openJPop(pid, dayOf(pid) || "", ph); if(jp) jp.ret = "recap"; if(cm){ pvCm = true; phMetaRefresh(); } }
function rcLbClose(){ ["rcLb","rcLbX","rcLbSide"].forEach(function(id){ var n = $(id); if(n) n.remove(); }); }
function rcClick(e){
  var t = e.target.closest("[data-rc]"); if(!t) return;
  var a = t.getAttribute("data-rc");
  if(a==="close") closeRecap();
  else if(a==="trip"){ if(trcOpen()) closeRecap(); else { closeRecap(); openTripRecap(); } }
  else if(a==="day"){ var k = t.getAttribute("data-day"); if(k!==RC.key) renderRecap(k); }
  else if(a==="ph"){ e.stopPropagation(); RC.lbFrom = t; var rph = t.getAttribute("data-ph"), rpid = phPlace(rph) || (t.closest("[data-pid]") && t.closest("[data-pid]").getAttribute("data-pid"));
    if(!rpid || !P(rpid)) return; pvCm = false; jp = {pid:rpid, dk:dayOf(rpid) || RC.key, view:rph, list:RC.ph.slice(), ret:"recap"}; renderJPop(); }
  else if(a==="mapmove" && RC.map){
    var on = t.getAttribute("aria-pressed")!=="true", m = RC.map;
    ["dragPan","touchZoomRotate","doubleClickZoom","scrollZoom"].forEach(function(h){ if(m[h]) m[h][on ? "enable" : "disable"](); });
    if(m.touchZoomRotate) m.touchZoomRotate.disableRotation();
    var mc = $("rcMap"); if(mc) mc.classList.toggle("moving", on);
    t.setAttribute("aria-pressed", on); t.textContent = on ? "Fertig" : "Karte bewegen";
  }
  else if(a==="focus"){
    var pid = t.getAttribute("data-pid"), p = P(pid); if(!p || !hasLoc(p) || !RC.map) return;
    var mw = $("rcMap"); if(mw) mw.closest(".rc-sec").scrollIntoView({behavior: reduceMotion ? "auto" : "smooth", block:"start"});
    RC.map.flyTo({center:[p.lo, p.la], zoom:16.2, pitch:50, speed:.9, essential:true});
  }
}
document.addEventListener("keydown", function(e){ if(e.key!=="Escape" || e.defaultPrevented) return; if(pvOpen() || ($("cfPop") && !$("cfPop").hidden) || $("jpMenu")) return; if($("rcLb")){ e.stopPropagation(); rcLbClose(); return; } if(trsOpen()){ e.stopPropagation(); var tp = document.querySelector("#trs .trs-pub"); if(tp){ tp.remove(); trsPause(false); } else closeStory(); return; } var el = $("rc"); if(el && !el.hidden){ e.stopPropagation(); closeRecap(); return; } if(trcOpen()){ e.stopPropagation(); closeTripRecap(); } }, true);
/* Tipp-Schutz: Hintergrund-Aktualisierungen (Standort, Sync, Timer) bauen die Oberfläche nicht neu auf,
   während ein Finger liegt oder gerade abgehoben wurde – sonst wird der Knopf unter dem Finger ersetzt und der Tipp geht verloren */
(function(){
  var down = 0, upAt = 0, queued = {}, flushT = 0, HOLD = 380;
  function busy(){ return down > 0 || Date.now() - upAt < HOLD; }
  function userEvent(){ var e = window.event; return !!(e && e.type && e.isTrusted !== false); }
  function flush(){ flushT = 0; if(busy()){ flushT = setTimeout(flush, 120); return; } var q = queued; queued = {};
    if(q.all){ renderAll(); return; } if(q.top) renderTop(); if(q.sheet){ var y = document.querySelector(".body"), st = y ? y.scrollTop : 0; renderSheet(); var y2 = document.querySelector(".body"); if(y2) y2.scrollTop = st; } if(q.card) renderCard(); }
  function guard(name, fn){ return function(){ if(busy() && !userEvent()){ queued[name] = 1; if(!flushT) flushT = setTimeout(flush, 120); return; } if(name==="all") queued = {}; else delete queued[name]; return fn.apply(this, arguments); }; }
  document.addEventListener("touchstart", function(e){ down = e.touches.length; }, {passive:true, capture:true});
  var up = function(e){ down = e.touches ? e.touches.length : 0; upAt = Date.now(); };
  document.addEventListener("touchend", up, {passive:true, capture:true}); document.addEventListener("touchcancel", up, {passive:true, capture:true});
  renderAll = guard("all", renderAll); renderSheet = guard("sheet", renderSheet); renderCard = guard("card", renderCard); renderTop = guard("top", renderTop);
})();
syncSide();
initMap();
resize();
map.once("load", function(){ fitDay(); });
setSync("local");
acctStart();
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="visible" && acct.user) acctPull(); });
window.addEventListener("online", function(){ if(acct.user){ acctPull(); phFlush(); } });
setNet(navigator.onLine);
setTimeout(lkCheck, 600); window.addEventListener("hashchange", lkCheck);
if(navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(function(){});
if("serviceWorker" in navigator) window.addEventListener("load", function(){ navigator.serviceWorker.register("sw.js").catch(function(){}); });
// Zugang für die automatischen Klicktests (tests/smoke.mjs) – nur mit ?rptest in der Adresse
if(/[?&]rptest\b/.test(location.search)) window.__rp = function(code){ return eval(code); };
