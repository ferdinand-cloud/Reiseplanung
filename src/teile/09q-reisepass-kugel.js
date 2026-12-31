/* ---------- Reisepass mit Weltkugel (Ferdinand 21.12.2026: Runde 2, Variante 3 „Pass-Leiste mit Vollansicht“) ----------
   Im Reiter Reisen eine schmale Zeile (kleine Kugel als Bild, „N Stempel · M Länder“, die drei neuesten Siegel). Tipp öffnet den
   Reisepass bildschirmfüllend auf Dunkel: große Kugel (gezeichnet aus laender.json, bereiste Länder grün), Zahlen, alle Siegel im Raster.
   Tipp auf ein Siegel dreht die Kugel zum Ziel und zeigt die Reise mit „Reise öffnen“. Je Reise ein Siegel mit dem Titelbild.
   Nur das eigene Profil; fremde Profile behalten die Stempel je Land (09b). Ersetzt die Leiste „Reisepass · N Länder“ (pfPassBox). */
var PPK = {el:null, rot:[10, -40], sel:"", raf:0, drag:null, L:null};
/* Eigene begonnene Reisen mit Lage (wie Reisepass/Weltkarte: ohne Beobachtete, Ziele, Gelöschte, Beispielreise), neueste zuerst */
function ppTrips(){ var tk = todayKeySafe(), out = [];
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || isViewerOf(tid) || t.arch || (t.starter && t.seed)) return;
    if(!(t.nach || (t.start && (!tk || t.start <= tk)))) return;
    var os = (t.orte||[]).filter(hasLoc); if(!os.length){ var h = (t.hotels||[]).filter(hasLoc)[0]; if(h) os = [{la:h.la, lo:h.lo, n:t.name}]; }
    if(!os.length) return;
    var key = t.start || (typeof rnKey==="function" ? rnKey(t) : "") || "", x = wmCountry(os[0]) || {}, d = 0, a = parseD(t.start), b = parseD(t.end);
    if(a && b) d = Math.max(0, Math.round((Math.min(b, parseD(tk) || b) - a)/864e5) + 1);
    out.push({tid:tid, n:os[0].n || t.name || "Reise", name:t.name || "Reise", la:+os[0].la, lo:+os[0].lo, cc:x.cc || "", c:x.c || "", ccs:os.map(function(o){ return (wmCountry(o)||{}).cc || ""; }),
      pts:os.map(function(o){ return [+o.lo, +o.la]; }), key:key, lbl:pfMonY(key), cov:tripCover(tid), days:d, von:t.start || "", bis:t.end || "" }); });
  return out.sort(function(a, b){ return a.key < b.key ? 1 : a.key > b.key ? -1 : a.n.localeCompare(b.n); }); }
function ppCountries(L){ var c = {}; L.forEach(function(r){ (r.ccs || [r.cc]).forEach(function(k){ if(k) c[k] = 1; }); });   // alle Ziele einer Rundreise, wie die Zahl im Profilkopf
  return Object.keys(c); }
/* Siegel: gewellter Rand (SVG) um das runde Titelbild, darunter Ziel und Monat */
var PP_WELLE = (function(){ var p = "", n = 22, i; for(i = 0; i <= n*2; i++){ var a = Math.PI*2*i/(n*2) - Math.PI/2, r = i % 2 ? 46 : 50; p += (i ? "L" : "M")+(50 + r*Math.cos(a)).toFixed(2)+" "+(50 + r*Math.sin(a)).toFixed(2); } return p+"Z"; })();
function ppSiegel(r, klein){ var bild = r.cov ? "<img data-ph=\""+esc(r.cov)+"\" alt=\"\">" : "<i style=\"--cc:"+tripColor(r.tid)+"\">"+esc(tripInitials(r.name))+"</i>";
  return "<span class=\"pps-sg"+(klein ? " k" : "")+"\" aria-hidden=\"true\"><svg viewBox=\"0 0 100 100\"><path d=\""+PP_WELLE+"\"/></svg><span>"+bild+"</span></span>"; }
/* Zeile im Reiter Reisen */
function ppLeisteHTML(){ var L = ppTrips(); if(!L.length) return ""; var nc = ppCountries(L).length, mehr = L.length - 3;
  return "<button type=\"button\" class=\"pps-row\" data-act=\"ppopen\" aria-label=\"Reisepass: "+L.length+(L.length===1 ? " Stempel" : " Stempel")+", "+nc+(nc===1 ? " Land" : " Länder")+", öffnen\">"+
    "<canvas class=\"pps-mini\" width=\"88\" height=\"88\" aria-hidden=\"true\"></canvas><span class=\"pps-tx\"><b>Reisepass</b><small>"+L.length+" Stempel"+(nc || WMLAND ? " · "+nc+(nc===1 ? " Land" : " Länder") : "")+"</small></span>"+
    "<span class=\"pps-st\">"+L.slice(0, 3).map(function(r){ return ppSiegel(r, true); }).join("")+"</span>"+(mehr > 0 ? "<em>+"+mehr+"</em>" : "")+
    "<svg class=\"pps-chev\" viewBox=\"0 0 8 14\" aria-hidden=\"true\"><path d=\"M1 1l6 6-6 6\"/></svg></button>"; }
/* Nach renderProfile: kleine Kugel zeichnen (zur neuesten Reise gedreht) */
function ppLeisteFill(root){ var c = root && root.querySelector(".pps-mini"); if(!c) return; var L = ppTrips();
  var go = function(){ if(!c.isConnected) return; var r = L[0]; ppZeichnen(c, r ? [-r.lo, -Math.max(-50, Math.min(50, r.la))] : [10, -40], ppCountries(L), [], "", true); };
  if(WMLAND) go(); else wmLandLoad().then(go).catch(function(){}); }

/* ---------- Kugel zeichnen: orthografische Projektion, Rückseite an den Rand gelegt (genügt für Flächen) ---------- */
function ppProj(lo, la, rot){ var l = (lo + rot[0])*Math.PI/180, p = la*Math.PI/180, p0 = -rot[1]*Math.PI/180,
    cp = Math.cos(p), x = cp*Math.sin(l), y = Math.cos(p0)*Math.sin(p) - Math.sin(p0)*cp*Math.cos(l), z = Math.sin(p0)*Math.sin(p) + Math.cos(p0)*cp*Math.cos(l);
  return [x, -y, z]; }
function ppZeichnen(cv, rot, bereist, punkte, sel, klein){ var g = cv.getContext("2d"), W = cv.width, H = cv.height, R = Math.min(W, H)/2 - (klein ? 1 : 4), cx = W/2, cy = H/2, on = {};
  bereist.forEach(function(k){ on[k] = 1; });
  g.clearRect(0, 0, W, H);
  var og = g.createRadialGradient(cx - R*.35, cy - R*.4, R*.1, cx, cy, R); og.addColorStop(0, "#2E5372"); og.addColorStop(1, "#11263A");
  g.beginPath(); g.arc(cx, cy, R, 0, Math.PI*2); g.fillStyle = og; g.fill();
  if(WMLAND) WMLAND.features.forEach(function(f){ var gr = f.geometry, P = gr.type==="Polygon" ? [gr.coordinates] : gr.coordinates, hit = on[f.properties.cc];
    g.beginPath(); var any = false;
    P.forEach(function(pl){ var ring = pl[0], vis = false, pts = ring.map(function(c){ var q = ppProj(c[0], c[1], rot); if(q[2] > 0) vis = true; return q; }); if(!vis) return; any = true;
      pts.forEach(function(q, i){ var x = q[0], y = q[1]; if(q[2] < 0){ var m = Math.sqrt(x*x + y*y) || 1; x /= m; y /= m; } g[i ? "lineTo" : "moveTo"](cx + x*R, cy + y*R); }); g.closePath(); });
    if(!any) return;
    g.fillStyle = hit ? "#7ED6A1" : "rgba(160,190,215,.22)"; g.fill();
    if(!klein){ g.strokeStyle = hit ? "rgba(210,255,225,.55)" : "rgba(190,215,235,.16)"; g.lineWidth = 1; g.stroke(); } });
  var lg = g.createRadialGradient(cx - R*.4, cy - R*.5, R*.05, cx, cy, R*1.02); lg.addColorStop(0, "rgba(255,255,255,.16)"); lg.addColorStop(.55, "rgba(255,255,255,0)"); lg.addColorStop(1, "rgba(0,0,0,.28)");
  g.beginPath(); g.arc(cx, cy, R, 0, Math.PI*2); g.fillStyle = lg; g.fill();
  if(!klein){ g.lineWidth = 1.5; g.strokeStyle = "rgba(170,205,230,.35)"; g.stroke(); }
  punkte.forEach(function(p){ var q = ppProj(p.lo, p.la, rot); if(q[2] <= 0.02) return; var x = cx + q[0]*R, y = cy + q[1]*R, s = p.tid===sel;
    g.beginPath(); g.arc(x, y, s ? 6 : 3.5, 0, Math.PI*2); g.fillStyle = "#fff"; g.fill();
    if(s){ g.beginPath(); g.arc(x, y, 13, 0, Math.PI*2); g.strokeStyle = "rgba(255,255,255,.75)"; g.lineWidth = 2; g.stroke(); g.beginPath(); g.arc(x, y, 22, 0, Math.PI*2); g.strokeStyle = "rgba(255,255,255,.3)"; g.stroke(); } }); }

/* ---------- Vollansicht ---------- */
function ppHTML(L){ var nc = ppCountries(L).length, tage = L.reduce(function(s, r){ return s + r.days; }, 0);
  return "<div class=\"pp-kopf\"><button type=\"button\" class=\"pp-x\" data-pp=\"zu\" aria-label=\"Schließen\"><svg viewBox=\"0 0 14 14\" aria-hidden=\"true\"><path d=\"M2 2l10 10M12 2L2 12\"/></svg></button><h2>Reisepass</h2><span></span></div>"+
    "<div class=\"pp-inhalt\"><div class=\"pp-kugel\"><canvas aria-label=\"Weltkugel mit deinen bereisten Ländern. Zum Drehen ziehen.\" role=\"img\"></canvas></div>"+
    "<div class=\"pp-info\" hidden></div>"+
    "<div class=\"pp-zahlen\"><span><b>"+nc+"</b><small>"+(nc===1 ? "Land" : "Länder")+"</small></span><span><b>"+L.length+"</b><small>"+(L.length===1 ? "Reise" : "Reisen")+"</small></span><span><b>"+fmtN(tage)+"</b><small>"+(tage===1 ? "Tag" : "Tage")+"</small></span></div>"+
    "<div class=\"pp-raster\">"+L.map(function(r){ return "<button type=\"button\" class=\"pp-sg\" data-pp=\"sel\" data-v=\""+esc(r.tid)+"\" aria-label=\""+esc(r.n+", "+r.lbl)+"\">"+ppSiegel(r)+"<b>"+esc(r.n)+"</b><small>"+esc(r.lbl)+"</small></button>"; }).join("")+
      "<button type=\"button\" class=\"pp-sg pp-neu\" data-pp=\"nach\"><span class=\"pps-sg\" aria-hidden=\"true\"><span>"+ic("plus")+"</span></span><b>Nachtragen</b><small>&nbsp;</small></button></div>"+
    "<button type=\"button\" class=\"pp-welt\" data-pp=\"welt\">"+ic("globe")+"<span>Weltkarte mit allen Orten</span></button></div>"; }
function ppOpen(){ var L = ppTrips(); if(!L.length) return; PPK.L = L; PPK.sel = "";
  var el = PPK.el || (PPK.el = document.createElement("div")); el.id = "ppView"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Reisepass");
  el.innerHTML = ppHTML(L); if(!el.isConnected) document.body.appendChild(el);
  var r = L[0]; PPK.rot = [-r.lo, -Math.max(-50, Math.min(50, r.la))];
  fillPhotos(el); el.classList.remove("an"); void el.offsetWidth; el.classList.add("an"); document.body.classList.add("pp-open");
  ppGross(); if(!WMLAND) wmLandLoad().then(ppMalen).catch(function(){});
  if(!el.ppWired){ el.ppWired = 1;
    el.addEventListener("click", function(e){ e.stopPropagation(); var b = e.target.closest("[data-pp]"); if(!b) return; var a = b.getAttribute("data-pp");
      if(a==="zu") ppClose(); else if(a==="sel") ppWaehlen(b.getAttribute("data-v"));
      else if(a==="offen"){ var tid = b.getAttribute("data-v"); ppClose(true); var f = document.createElement("button"); f.setAttribute("data-act", "pfopen"); f.setAttribute("data-trip", tid); f.hidden = true; document.body.appendChild(f); f.click(); f.remove(); }
      else if(a==="welt"){ ppClose(); profTab = "welt"; renderProfile(); }
      else if(a==="nach"){ ppClose(true); if(typeof rnOpen==="function") rnOpen(); } });
    el.addEventListener("keydown", function(e){ if(e.key==="Escape") ppClose(); });
    var cv = el.querySelector("canvas");
    el.addEventListener("pointerdown", function(e){ if(!e.target.closest(".pp-kugel")) return; PPK.drag = {x:e.clientX, y:e.clientY, r:PPK.rot.slice(), id:e.pointerId}; cancelAnimationFrame(PPK.raf); try { e.target.setPointerCapture(e.pointerId); } catch(x){} });
    el.addEventListener("pointermove", function(e){ var d = PPK.drag; if(!d || d.id!==e.pointerId) return; var k = 180/Math.max(160, el.querySelector(".pp-kugel").clientWidth);
      PPK.rot = [d.r[0] + (e.clientX - d.x)*k, Math.max(-70, Math.min(70, d.r[1] + (e.clientY - d.y)*k))]; ppMalen(); });
    ["pointerup", "pointercancel"].forEach(function(n){ el.addEventListener(n, function(){ PPK.drag = null; }); });
    // Nach unten wegwischen (wie Foto-Vollbild): oben im Inhalt oder am Kopf ansetzen, folgt dem Finger, ab 110 px oder schnell → zu, sonst zurück
    var sw = null, inh = function(){ return el.querySelector(".pp-inhalt"); };
    el.addEventListener("touchstart", function(e){ if(e.touches.length!==1 || e.target.closest(".pp-kugel")) return; var c = inh(); if(c && c.scrollTop > 0 && !e.target.closest(".pp-kopf")) return;
      sw = {y:e.touches[0].clientY, x:e.touches[0].clientX, t:Date.now(), d:0, on:false}; }, {passive:true});
    el.addEventListener("touchmove", function(e){ if(!sw) return; var dy = e.touches[0].clientY - sw.y, dx = e.touches[0].clientX - sw.x;
      if(!sw.on){ if(Math.abs(dx) > 10 && Math.abs(dx) > Math.abs(dy)){ sw = null; return; } if(dy < 8) { if(dy < -8) sw = null; return; } sw.on = true; el.style.transition = "none"; }
      sw.d = Math.max(0, dy); el.style.transform = "translateY("+sw.d+"px)"; if(e.cancelable) e.preventDefault(); }, {passive:false});
    el.addEventListener("touchend", function(){ if(!sw) return; var o = sw; sw = null; if(!o.on) return; el.style.transition = ""; el.style.transform = "";
      if(o.d > 110 || (o.d > 30 && o.d/Math.max(1, Date.now() - o.t) > .5)) ppClose(); });
    el.addEventListener("touchcancel", function(){ if(sw && sw.on){ el.style.transition = ""; el.style.transform = ""; } sw = null; });
    addEventListener("resize", function(){ if(document.body.classList.contains("pp-open")) ppGross(); });
    void cv; }
  setTimeout(function(){ var x = el.querySelector(".pp-x"); if(x) x.focus({preventScroll:true}); }, 60); }
function ppGross(){ var el = PPK.el, cv = el && el.querySelector("canvas"); if(!cv) return; var w = cv.parentNode.clientWidth || 300, dpr = Math.min(3, devicePixelRatio || 1);
  cv.width = Math.round(w*dpr); cv.height = Math.round(w*dpr); cv.style.width = cv.style.height = w+"px"; ppMalen(); }
function ppMalen(){ var el = PPK.el, cv = el && el.querySelector("canvas"); if(!cv || !PPK.L) return;
  ppZeichnen(cv, PPK.rot, ppCountries(PPK.L), PPK.L, PPK.sel, false); }
/* Siegel antippen: Kugel dreht sich in 0,9 s zum Ziel (kürzester Weg), darüber die Reise mit „Reise öffnen“ */
function ppWaehlen(tid){ var r = (PPK.L||[]).filter(function(x){ return x.tid===tid; })[0], el = PPK.el; if(!r || !el) return;
  PPK.sel = tid; el.querySelectorAll(".pp-sg").forEach(function(b){ b.classList.toggle("on", b.getAttribute("data-v")===tid); b.setAttribute("aria-pressed", b.getAttribute("data-v")===tid ? "true" : "false"); });
  var inf = el.querySelector(".pp-info"), zr = r.von && r.bis ? shortD(r.von)+"–"+shortD(r.bis) : r.lbl;
  inf.innerHTML = "<div><b>"+esc(r.n)+(r.c ? " · "+esc(r.c)+" "+wmFlag(r.cc) : "")+"</b><small>"+esc([zr, r.days ? r.days+(r.days===1 ? " Tag" : " Tage") : ""].filter(Boolean).join(" · "))+"</small></div>"+
    "<button type=\"button\" class=\"pp-auf\" data-pp=\"offen\" data-v=\""+esc(tid)+"\">Reise öffnen</button>"; inf.hidden = false;
  var a = PPK.rot.slice(), z = [-r.lo, -Math.max(-60, Math.min(60, r.la))], d0 = ((z[0] - a[0]) % 360 + 540) % 360 - 180, t0 = performance.now(), T = matchMedia("(prefers-reduced-motion: reduce)").matches ? 1 : 900;
  cancelAnimationFrame(PPK.raf);
  (function step(now){ var k = Math.min(1, (now - t0)/T), e = 1 - Math.pow(1 - k, 3); PPK.rot = [a[0] + d0*e, a[1] + (z[1] - a[1])*e]; if(k >= 1) PPK.rot[0] = ((PPK.rot[0] % 360) + 540) % 360 - 180; ppMalen(); if(k < 1) PPK.raf = requestAnimationFrame(step); })(t0);
  var kg = el.querySelector(".pp-inhalt"); if(kg && kg.scrollTop > 40) kg.scrollTo({top:0, behavior:"smooth"}); }
function ppClose(sofort){ var el = PPK.el; if(!el || !document.body.classList.contains("pp-open")) return; cancelAnimationFrame(PPK.raf); document.body.classList.remove("pp-open");
  if(sofort){ el.classList.remove("an"); el.remove(); return; }
  el.classList.remove("an"); el.classList.add("weg"); setTimeout(function(){ el.classList.remove("weg"); if(!document.body.classList.contains("pp-open")) el.remove(); }, 420);
  var b = document.querySelector("#profView .pps-row"); if(b) b.focus({preventScroll:true}); }
