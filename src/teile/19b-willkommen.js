/* ---------- Startbild (Ferdinand 08.12.2026, Entwurf 1 „Foto-Willkommen“ + heller Logo-Start) ----------
   Logo-Start: #splash steht schon im HTML (vor jedem Skript), damit beim Öffnen nie das halbfertige Gerüst oder eine dunkle Fläche
   aufblitzt. Die Ladeanzeige (GATELOAD) sieht gleich aus. splashOff() blendet es aus, sobald das erste echte Bild steht.
   Foto-Willkommen: beim Öffnen der App, wenn eine Reise läuft (sonst die nächste geplante): Titelbild, Begrüßung, „Tag n von N“,
   die Stopps von heute und „Tag n auf der Karte“. Höchstens alle 5 Stunden (Ferdinand 08.12. 13:23) (iOS beendet die App im Hintergrund oft).
   Tests (?rptest): Logo-Start sofort weg, Willkommen nur auf Aufruf (welcShow(true)). */
var WELC = {on:false, shown:false, id:"", auto:!/[?&]rptest/.test(location.search), gap:5*3600e3};
function splashOff(){ var s = $("splash"); if(!s || s.classList.contains("off")) return; s.classList.add("off"); setTimeout(function(){ if(s.parentNode) s.remove(); }, 420); }
function welcToday(){ return todayKey(); }
/* laufende Reise (gewählte zuerst), sonst die nächste geplante */
function welcPick(){
  var tk = welcToday(), ids = liveIds().filter(function(id){ var t = S.trips[id]; return t && parseD(t.start) && parseD(t.end); });
  var run = ids.filter(function(id){ var t = S.trips[id]; return t.start <= tk && tk <= t.end; });
  if(run.length) return {id: run.indexOf(S.cur) > -1 ? S.cur : run.sort(function(a, b){ return S.trips[b].start.localeCompare(S.trips[a].start); })[0], run:true};
  var nx = ids.filter(function(id){ return S.trips[id].start > tk; }).sort(function(a, b){ return S.trips[a].start.localeCompare(S.trips[b].start); });
  return nx.length ? {id:nx[0], run:false} : null;
}
function welcWith(id, fn){ if(id===S.cur) return fn(); var old = S.cur, r; S.cur = id; dirty(); try { r = fn(); } finally { S.cur = old; dirty(); } return r; }
function welcHello(){ var h = new Date().getHours(), g = h >= 5 && h < 11 ? "Guten Morgen" : h >= 11 && h < 17 ? "Guten Tag" : h >= 17 && h < 23 ? "Guten Abend" : "Hallo";
  var n = acct.user && PROF && PROF.name ? String(PROF.name).trim().split(/\s+/)[0] : ""; return g+(n ? ", "+n : ""); }
function welcDays(a, b){ var A = parseD(a), B = parseD(b); return A && B ? Math.round((B - A) / 864e5) : 0; }
function welcData(p){
  return welcWith(p.id, function(){
    var t = T(), ds = days(), tk = welcToday(), D = p.run ? dayByKey(tk) : ds[0];
    if(!D) return null;
    var ids = ord(D.key).filter(function(id){ var q = P(id); return q && !isHStop(id); }), done = t.done || {};
    var nx = -1; for(var i=0;i<ids.length;i++){ if(!done[ids[i]]){ nx = i; break; } }
    var from = Math.max(0, Math.min(nx > 0 ? nx - 1 : 0, ids.length - 3));
    return {t:t, D:D, n:ds.length, col:dayColor(D), next:nx, stops:ids.slice(from, from + 3).map(function(id){ var q = P(id); return {id:id, no:ids.indexOf(id) + 1, n:q.n, tm:timeOf(id), cat:CATNAME[q.c] || "", done:!!done[id]}; }),
      more:ids.length, cover:tripCover(p.id), tcol:tripColor(p.id), wait:p.run ? 0 : welcDays(tk, t.start)};
  });
}
function welcHTML(p, d){
  var t = d.t, D = d.D, ph = d.cover;
  var pill = p.run ? "<span class=\"wl-dc\" style=\"background:"+d.col+"\">"+D.n+"</span>Tag "+D.n+" von "+d.n+" · "+esc(WDL[parseD(D.key).getUTCDay()])
    : (d.wait===1 ? "Morgen geht’s los" : "In "+d.wait+" Tagen")+" · "+esc(D.title);
  var h = "<div class=\"wl-hero\" style=\"--wl-c:"+esc(d.tcol)+"\">"+(ph ? "<img data-ph=\""+esc(ph)+"\" alt=\"\">" : "")+"</div>"+
    "<button type=\"button\" class=\"wl-x\" data-wl=\"close\" aria-label=\"Schließen\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M6 6l12 12M18 6 6 18\"/></svg></button>"+
    "<div class=\"wl-head\"><div class=\"wl-hi\">"+esc(welcHello())+"</div><h1 class=\"wl-name\">"+esc(t.name || "Deine Reise")+"</h1><div class=\"wl-pill\">"+pill+"</div></div>"+
    "<div class=\"wl-sheet\"><div class=\"wl-grip\" aria-hidden=\"true\"></div><div class=\"wl-h\">"+(p.run ? "Heute" : "Tag 1")+"</div>";
  if(d.stops.length){
    h += "<div class=\"wl-isl\">"+d.stops.map(function(s){
      var nx = p.run && s.no - 1===d.next;
      return "<button type=\"button\" class=\"wl-row"+(s.done ? " done" : "")+"\" data-wl=\"stop\" data-pid=\""+esc(s.id)+"\"><span class=\"wl-dc\" style=\"background:"+d.col+"\">"+s.no+"</span><span class=\"wl-tx\"><b>"+esc(s.n)+"</b><small>"+esc([s.tm, s.cat].filter(Boolean).join(" · ")+(s.done ? " · erledigt" : ""))+"</small></span>"+
        (nx ? "<span class=\"wl-nx\">Als Nächstes</span>" : "<span class=\"wl-ch\" aria-hidden=\"true\">›</span>")+"</button>";
    }).join("")+"</div>"+(d.more > 3 ? "<div class=\"wl-more\">"+d.more+" Stopps an diesem Tag</div>" : "");
  } else h += "<div class=\"wl-isl wl-empty\">"+(p.run ? "Für heute ist noch nichts geplant." : "Für den ersten Tag ist noch nichts geplant.")+"</div>";
  h += "<button type=\"button\" class=\"wl-go\" data-wl=\"go\">"+(p.run ? "Tag "+D.n+" auf der Karte" : "Reise ansehen")+"</button></div>";
  return h;
}
/* force: auch ohne Zeitabstand (Tests) */
function welcShow(force){
  if(WELC.on) return false;
  if(!force){ if(!WELC.auto || WELC.shown) return false; var last = +(lsGet("rp-welc-at") || 0); if(Date.now() - last < WELC.gap) return false; }
  var p = welcPick(); if(!p) return false; var d = welcData(p); if(!d) return false;
  WELC.shown = true; WELC.on = true; WELC.id = p.id; WELC.run = p.run; WELC.day = d.D.key; lsSet("rp-welc-at", String(Date.now()));
  var el = $("welc"); if(!el){ el = document.createElement("div"); el.id = "welc"; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Willkommen"); el.setAttribute("data-nowisch", ""); document.body.appendChild(el); welcWire(el); }
  el.className = p.run ? "run" : "next"; el.innerHTML = welcHTML(p, d); el.hidden = false; document.body.classList.add("welc-on");
  var im = el.querySelector(".wl-hero img"); if(im){ im.addEventListener("load", function(){ im.classList.add("in"); }); fillPhotos(el); }
  requestAnimationFrame(function(){ el.classList.add("on"); });
  return true;
}
function welcClose(then){
  var el = $("welc"); if(!el || !WELC.on) return; WELC.on = false; document.body.classList.remove("welc-on");
  el.classList.remove("on"); el.classList.add("out"); setTimeout(function(){ el.hidden = true; el.classList.remove("out"); el.innerHTML = ""; }, 320);
  if(then) then();
}
/* zur Reise und zum Tag wechseln (laufende Reise: heute) */
function welcGo(pid){
  var id = WELC.id, dk = WELC.day;
  welcClose(function(){
    if(S.trips[id] && id!==S.cur) tripSwitch(id);
    if(dk && dayByKey(dk)){ cur = dk; tab = "day"; }
    sel = null; renderAll(); try { fitDay(); } catch(e){}
    if(pid && P(pid)) setTimeout(function(){ select(pid); }, 360);
  });
}
function welcWire(el){
  el.addEventListener("click", function(e){ var b = e.target.closest("[data-wl]"); if(!b) return; var a = b.getAttribute("data-wl");
    if(a==="close") welcClose(function(){ lstRestore(true); }); else if(a==="go") welcGo(); else if(a==="stop") welcGo(b.getAttribute("data-pid")); });
  // nach unten wischen schließt (folgt dem Finger, wie andere Bereiche)
  var y0 = null, x0 = 0, dy = 0;
  el.addEventListener("touchstart", function(e){ if(e.touches.length!==1) return; y0 = e.touches[0].clientY; x0 = e.touches[0].clientX; dy = 0; el.style.transition = "none"; }, {passive:true});
  el.addEventListener("touchmove", function(e){ if(y0===null) return; dy = e.touches[0].clientY - y0; var dx = e.touches[0].clientX - x0;
    if(dy > 0 && dy > Math.abs(dx)){ el.style.transform = "translateY("+(dy*.6)+"px)"; el.style.opacity = String(Math.max(.4, 1 - dy/700)); } }, {passive:true});
  el.addEventListener("touchend", function(){ if(y0===null) return; y0 = null; el.style.transition = ""; el.style.transform = ""; el.style.opacity = ""; if(dy > 110) welcClose(function(){ lstRestore(true); }); }, {passive:true});
}
/* ---------- Ohne Willkommen: dort weiter, wo man aufgehört hat (Ferdinand 08.12.2026 13:27, Vorschlag 1) ----------
   Beim Verlassen (App in den Hintergrund, Seite schließen) merkt sich die App die Lage im Gerät (rp-last): Reise, Seite der Leiste
   (Karte, Profil samt Reiseseite, Mitteilungen, Liste, Entdecken, Suche, Chats samt offenem Chat), Scrollstand und auf der Karte
   Tagesplan-Bereich (Höhe, Reiter, Tag, Scrollstand), Reise-Menü, Ortskarte und Kartenausschnitt (mapSnap, Regel VERLAUF).
   Beim Öffnen ohne Willkommen – und beim Schließen des Willkommens mit × oder Wischen – kommt diese Lage zurück. */
var LST = {done:false};
function lstSave(){
  if(!LST.done || (WELC && WELC.on) || (!WELC.auto && !LST.test) || !S || !S.trips[S.cur]) return;
  try { var ms = mapSnap(); if(ms.cam) ms.cam = {center:[ms.cam.center.lng, ms.cam.center.lat], zoom:ms.cam.zoom, bearing:ms.cam.bearing, pitch:ms.cam.pitch};
    var pg = chPage ? "ch" : (pgNow() || "map"), el = PGV[pg] ? $(PGV[pg]) : null, rv = $("rspView");
    var o = {at:Date.now(), trip:S.cur, pg:pg, ms:ms, sc:el ? el.scrollTop : 0, ch:chPage ? (chOpen || "") : "", rs:profOpen && RSP && rv && !rv.hidden ? RSP.id : "", rsc:rv ? rv.scrollTop : 0};
    lsSet("rp-last", JSON.stringify(o)); return o; } catch(e){ return null; } }
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="hidden") lstSave(); });
window.addEventListener("pagehide", lstSave);
function lstCam(c){ if(!c || !c.center) return; var go = function(){ try { map.jumpTo({center:c.center, zoom:c.zoom, bearing:c.bearing || 0, pitch:c.pitch || 0}); } catch(e){} };
  if(mapReady){ go(); return; } var n = 0, t = setInterval(function(){ if(mapReady || ++n > 60){ clearInterval(t); if(mapReady) setTimeout(go, 60); } }, 150); }
function lstRestore(force){
  if(!force && (LST.done || !WELC.auto)) return false; LST.done = true;
  var o = null; try { o = JSON.parse(lsGet("rp-last") || "null"); } catch(e){} if(!o || !o.pg) return false;
  if(o.trip && o.trip!==S.cur && rspOk(o.trip)) tripSwitch(o.trip);
  if(o.trip && o.trip!==S.cur) o.ms = null;   // Reise gibt es nicht mehr: nur die Seite
  if(o.ms){ var m = o.ms, cam = m.cam; m.cam = null; mapRestore(m, true); lstCam(cam); }
  var sc = function(id, v){ var el = $(id); if(!el || !v) return; el.scrollTop = v; requestAnimationFrame(function(){ el.scrollTop = v; }); setTimeout(function(){ el.scrollTop = v; }, 400); };
  if(o.pg==="ch") swbQuiet(function(){ openChPage(o.ch || undefined); });
  else if(PGV[o.pg]){ swbQuiet(function(){ if(o.pg==="prof") openProfile(); else if(o.pg==="nt") openNtPage(); else if(o.pg==="ls") openLsPage(); else if(o.pg==="dc") openDcPage(); else if(o.pg==="gs") openGsPage(); });
    sc(PGV[o.pg], o.sc);
    if(o.pg==="prof" && o.rs && rspOk(o.rs)){ swbQuiet(function(){ rspOpen(o.rs); }); sc("rspView", o.rsc); } }
  return true; }
/* Start: Logo-Start weg, sobald das erste echte Bild steht; Willkommen, wenn das Anmeldefenster nicht (mehr) davor liegt, sonst die alte Lage */
function welcMaybe(){ if(!WELC) return; var g = $("gate"); if(g && !g.hidden) return; if(LST.done) return;
  if(welcShow()){ LST.done = true; setTimeout(splashOff, 60); } else lstRestore(); }
/* Anmeldefenster: steht es, ist der Logo-Start fertig (die Ladeanzeige sieht gleich aus); geht es weg, kommt ggf. das Willkommen */
var renderGate0 = renderGate; renderGate = function(){ var r = renderGate0.apply(this, arguments), g = $("gate"); if(g && !g.hidden) splashOff(); else welcMaybe(); return r; };
(function(){
  if(!WELC.auto){ splashOff(); return; }
  var g = $("gate");
  if(g && !g.hidden){ splashOff(); return; }
  welcMaybe(); setTimeout(splashOff, 700);
})();
