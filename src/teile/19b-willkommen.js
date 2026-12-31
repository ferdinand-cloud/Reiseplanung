/* ---------- Startseite je nach Lage (Ferdinand 08.12.2026 19:23/19:26; ersetzt das Foto-Willkommen #welc von v824) ----------
   Logo-Start: #splash steht schon im HTML (vor jedem Skript), damit beim Öffnen nie das halbfertige Gerüst oder eine dunkle Fläche
   aufblitzt. Die Ladeanzeige (GATELOAD) sieht gleich aus. splashOff() blendet es aus, sobald das erste echte Bild steht.
   Nach einer längeren Pause (5 Stunden seit dem Verlassen, sonst „dort, wo ich aufgehört habe“, unten) öffnet die App die Karte passend zur Lage:
   - „tag“:   eine Reise läuft            → Karte auf den heutigen Tag, oben eine Kapsel „Tag n · Als Nächstes …“
   - „reise“: Reise beginnt in ≤ 14 Tagen → ganze Reise auf der Karte, darunter eine Karte mit Countdown und Planungsstand je Tag
   - „welt“:  sonst                       → Globus ganz sichtbar, darunter die eigenen Reisen als Bildkarten zum Wischen
   Eine Seite davor (Willkommen) gibt es nicht mehr. Die Elemente (#stsBox) weichen von selbst: Tagesplan öffnen, Reise wechseln, × oder Tipp.
   Nur Telefon hoch (Leiste unten) zeigt die Elemente; sonst wird nur Reise/Tag/Ausschnitt gewählt.
   Tests (?rptest): Logo-Start sofort weg, Startseite nur auf Aufruf (stsShow(true) bzw. stsApply). */
var STS = {auto:!/[?&]rptest/.test(location.search), gap:5*3600e3, far:14, mode:"", id:"", shown:false, busy:false, wid:""};
function splashOff(){ var s = $("splash"); if(!s || s.classList.contains("off")) return; s.classList.add("off"); setTimeout(function(){ if(s.parentNode) s.remove(); }, 420); }
function stsDays(a, b){ var A = parseD(a), B = parseD(b); return A && B ? Math.round((B - A) / 864e5) : 0; }
function stsWith(id, fn){ if(id===S.cur) return fn(); var old = S.cur, r; S.cur = id; dirty(); try { r = fn(); } finally { S.cur = old; dirty(); } return r; }
/* Lage: eigene laufende Reise (gewählte zuerst) → Tag; beobachtete laufende Reise → Lebenszeichen (19c, F1: auch vor eigener Reise in ≤ 14 Tagen);
   eigene Reise in höchstens 14 Tagen → Reise; beobachtete beginnt in ≤ 3 Tagen → „reist bald“; beobachtete endete vor ≤ 2 Tagen → „ist zurück“;
   sonst Welt (noch gar keine Reise: nichts). Beobachtete Reisen zählen nie als eigene (Fehler bis v1018: später begonnene beobachtete Reise gewann). */
function stsPick(){
  if(noTrip()) return null;
  var tk = todayKey(), ids = liveIds().filter(function(id){ var t = S.trips[id]; return t && parseD(t.start) && parseD(t.end); });
  var own = ids.filter(function(id){ return !isViewerOf(id); }), obs = ids.filter(function(id){ return isViewerOf(id); });
  var byStart = function(dir){ return function(a, b){ return dir*S.trips[a].start.localeCompare(S.trips[b].start); }; };
  var run = own.filter(function(id){ var t = S.trips[id]; return t.start <= tk && tk <= t.end; });
  if(run.length) return {mode:"tag", id: run.indexOf(S.cur) > -1 ? S.cur : run.sort(byStart(-1))[0]};
  var nx = own.filter(function(id){ return S.trips[id].start > tk; }).sort(byStart(1)), near = nx.length && stsDays(tk, S.trips[nx[0]].start) <= STS.far ? nx[0] : "";
  var orun = obs.filter(function(id){ var t = S.trips[id]; return t.start <= tk && tk <= t.end; });
  // mehrere beobachtete Reisen laufen: die mit mehr Neuem zuerst, sonst die gewählte, sonst die zuletzt begonnene
  if(orun.length){ orun.sort(function(a, b){ return (obsNew(b).n - obsNew(a).n) || ((b===S.cur) - (a===S.cur)) || byStart(-1)(a, b); }); return {mode:"folge", id:orun[0], own:near}; }
  if(near) return {mode:"reise", id:near};
  var osoon = obs.filter(function(id){ var w = stsDays(tk, S.trips[id].start); return w > 0 && w <= OBS.soon; }).sort(byStart(1));
  if(osoon.length) return {mode:"bald", id:osoon[0]};
  var oback = obs.filter(function(id){ var w = stsDays(S.trips[id].end, tk); return w > 0 && w <= OBS.back; }).sort(function(a, b){ return S.trips[b].end.localeCompare(S.trips[a].end); });
  if(oback.length) return {mode:"zurueck", id:oback[0]};
  var past = own.filter(function(id){ return S.trips[id].end < tk; }).sort(function(a, b){ return S.trips[b].end.localeCompare(S.trips[a].end); });
  return {mode:"welt", id: nx[0] || past[0] || ""};
}
function stsDate(k, yr){ var d = parseD(k); return d ? d.getUTCDate()+". "+MON[d.getUTCMonth()].slice(0, 3)+(yr ? " "+d.getUTCFullYear() : "") : ""; }
function stsRange(t){ var a = parseD(t.start), b = parseD(t.end); if(!a || !b) return "";
  var yr = b.getUTCFullYear()!==new Date().getFullYear();
  if(a.getUTCMonth()===b.getUTCMonth() && a.getUTCFullYear()===b.getUTCFullYear()) return a.getUTCDate()+"."+(t.start===t.end ? "" : "–"+b.getUTCDate()+".")+" "+MON[b.getUTCMonth()].slice(0, 3)+(yr ? " "+b.getUTCFullYear() : "");
  return stsDate(t.start)+" – "+stsDate(t.end, yr); }
function stsZiele(t){ return (t.orte||[]).filter(function(o){ return o && o.n; }).slice().sort(function(a, b){ return String(a.from||"").localeCompare(String(b.from||"")); }); }
var STS_X = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.4\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M6 6l12 12M18 6 6 18\"/></svg>";
/* „Der Tag“: Kapsel oben mit dem, was ansteht */
function stsTagHTML(){
  var D = dayByKey(cur); if(!D) return "";
  var ids = ord(D.key).filter(function(id){ var q = P(id); return q && !isHStop(id); }), done = T().done || {}, nx = ids.filter(function(id){ return !done[id]; })[0];
  var tx = !ids.length ? "Heute ist noch nichts geplant" : !nx ? "Für heute ist alles erledigt" : (ids.indexOf(nx) ? "Als Nächstes: " : "Zuerst: ")+esc(P(nx).n);
  return "<button type=\"button\" class=\"sts-cap\" data-sts=\"next\""+(nx ? " data-pid=\""+esc(nx)+"\"" : "")+"><span class=\"sts-pill\" style=\"background:"+dayColor(D)+"\">Tag "+D.n+"</span><span class=\"sts-ct\">"+tx+"</span>"+(nx && timeOf(nx) ? "<span class=\"sts-tm\">"+esc(timeOf(nx))+"</span>" : "")+"</button>";
}
/* „Die Reise“: Countdown, Planungsstand je Tag (farbig = geplant, grau = noch leer) */
function stsReiseHTML(){
  var t = T(), ds = days(), tk = todayKey(), wait = Math.max(1, stsDays(tk, t.start)), zs = stsZiele(t), d0 = parseD(t.start);
  var plan = ds.filter(function(D){ return ord(D.key).some(function(id){ return P(id) && !isHStop(id); }); });
  var ti = wait===1 ? "Morgen geht’s los" : "Noch "+wait+" Tage bis "+esc(zs.length ? zs[0].n : (t.name || "zur Reise"));
  var su = (d0 ? WD[d0.getUTCDay()]+", "+stsDate(t.start)+" · " : "")+plan.length+" von "+ds.length+" Tagen geplant";
  var C = 2*Math.PI*22, k = Math.max(.04, Math.min(1, (STS.far - wait + 1)/STS.far));
  var h = "<div class=\"sts-card\"><button type=\"button\" class=\"sts-main\" data-sts=\"open\" aria-label=\""+esc(ti.replace(/<[^>]+>/g, ""))+" – Tagesplan öffnen\">"+
    "<span class=\"sts-ring\"><svg viewBox=\"0 0 52 52\" aria-hidden=\"true\"><circle cx=\"26\" cy=\"26\" r=\"22\" class=\"r0\"/><circle cx=\"26\" cy=\"26\" r=\"22\" class=\"r1\" stroke-dasharray=\""+(C*k).toFixed(1)+" "+C.toFixed(1)+"\" transform=\"rotate(-90 26 26)\"/></svg><b>"+wait+"</b></span>"+
    "<span class=\"sts-tx\"><b>"+ti+"</b><small>"+esc(su)+"</small></span></button>"+
    "<button type=\"button\" class=\"sts-x\" data-sts=\"x\" aria-label=\"Schließen\">"+STS_X+"</button>";
  if(ds.length > 1 && ds.length <= 14) h += "<div class=\"sts-days\">"+ds.map(function(D){ var on = plan.indexOf(D) > -1;
    return "<button type=\"button\" class=\"sts-d"+(on ? " on" : "")+"\" data-sts=\"day\" data-k=\""+esc(D.key)+"\""+(on ? " style=\"background:"+dayColor(D)+"\"" : "")+" aria-label=\"Tag "+D.n+(on ? "" : ", noch leer")+"\">"+D.n+"</button>"; }).join("")+"</div>";
  else if(ds.length > 14) h += "<div class=\"sts-bar\"><i style=\"width:"+Math.round(100*plan.length/ds.length)+"%\"></i></div>";
  return h+"</div>";
}
/* „Die Welt“: eigene Reisen als Bildkarten – laufende, dann kommende (nächste zuerst), dann vergangene (jüngste zuerst), zuletzt ohne Datum */
function stsWeltIds(){
  var tk = todayKey(), ids = liveIds(), ok = function(id){ var t = S.trips[id]; return !!(parseD(t.start) && parseD(t.end)); };
  var by = function(f, dir){ return function(a, b){ return dir*String(S.trips[a][f]).localeCompare(String(S.trips[b][f])); }; };
  var run = ids.filter(function(id){ var t = S.trips[id]; return ok(id) && t.start <= tk && tk <= t.end; }).sort(by("start", -1));
  var nx = ids.filter(function(id){ return ok(id) && S.trips[id].start > tk; }).sort(by("start", 1));
  var past = ids.filter(function(id){ return ok(id) && S.trips[id].end < tk; }).sort(by("end", -1));
  var all = run.concat(nx, past, ids.filter(function(id){ return !ok(id); }));
  // eigene zuerst, beobachtete danach (gleiche Reihenfolge) – fremde Reisen stehen nie unter „Deine Reisen“ (Ferdinand 10.12.2026)
  return all.filter(function(id){ return !isViewerOf(id); }).concat(all.filter(function(id){ return isViewerOf(id); }));
}
function stsWeltHTML(){
  var tk = todayKey(), L = stsWeltIds(), mine = L.some(function(id){ return !isViewerOf(id); }), oth = L.some(function(id){ return isViewerOf(id); });
  return "<div class=\"sts-wh\">"+(mine && !oth ? "Deine Reisen" : !mine ? "Reisen, denen du folgst" : "Reisen")+"</div><div class=\"sts-wl\" role=\"list\">"+L.map(function(id){
    var t = S.trips[id], a = parseD(t.start), has = a && parseD(t.end), ph = tripCover(id), zs = stsZiele(t), w = has ? stsDays(tk, t.start) : 0;
    var run = has && t.start <= tk && tk <= t.end, vw = isViewerOf(id), pill = vw ? "Von "+obsWho(id) : !has ? "Ohne Datum" : run ? "Läuft gerade" : w===1 ? "Morgen" : w > 1 && w <= 60 ? "In "+w+" Tagen" : MON[a.getUTCMonth()]+" "+a.getUTCFullYear();
    var su = [has ? stsRange(t) : "", zs.length > 1 ? zs.length+" Ziele" : ""].filter(Boolean).join(" · ");
    return "<button type=\"button\" role=\"listitem\" class=\"sts-tc\" data-sts=\"trip\" data-id=\""+esc(id)+"\" style=\"--tc:"+esc(tripColor(id))+"\">"+(ph ? "<img data-ph=\""+esc(ph)+"\" alt=\"\">" : "")+
      "<span class=\"sts-pl"+(vw ? " vw" : "")+"\">"+(vw ? ic("eye") : run || (w > 0 && w <= 60) ? "<i></i>" : "")+esc(pill)+"</span><span class=\"sts-tt\"><b>"+esc(t.name || "Reise")+"</b>"+(su ? "<small>"+esc(su)+"</small>" : "")+"</span></button>";
  }).join("")+"</div>";
}
function stsEl(){ var el = $("stsBox"); if(!el){ el = document.createElement("div"); el.id = "stsBox"; el.hidden = true; el.setAttribute("data-nowisch", ""); document.body.appendChild(el); stsWire(el); } return el; }
// Höhe des Elements über der Planungsleiste: Kartenknöpfe, Ausschnitt und Globus rücken darüber (minVisible, globePad)
function stsLift(){ var el = $("stsBox"); return el && !el.hidden && el.classList.contains("st-u") && el.offsetHeight ? el.offsetHeight + 8 : 0; }
function stsTopLift(){ var el = $("stsBox"); return el && !el.hidden && el.classList.contains("st-o") && el.offsetHeight ? Math.max(0, Math.round(el.getBoundingClientRect().bottom - topEdge() - 8) + 6) : 0; } // bis zur Unterkante der Kapsel (sie sitzt unter der Kopfleiste der Karte)
function stsCam(fn){ var go = function(){ try { fn(); } catch(e){} }; if(mapReady){ go(); return; } var n = 0, t = setInterval(function(){ if(mapReady || ++n > 60){ clearInterval(t); if(mapReady) setTimeout(go, 60); } }, 150); }
function stsGlobe(id, dur){ if(!map) return; var c = id && S.trips[id] ? tripCenter(S.trips[id]) : null, o = {bearing:0, pitch:0};
  if(c) o.center = [c.lo, Math.max(-35, Math.min(42, c.la))];
  // MapLibre zeichnet die Kugel bei gleichem Zoom um 1/cos(Breite) größer → Zoom entsprechend kleiner, damit sie überall ganz zu sehen ist
  var la = c ? o.center[1] : map.getCenter().lat; o.zoom = globeMinZ() + Math.log2(Math.cos(la*Math.PI/180));
  try { if(reduceMotion || dur===0) map.jumpTo(o); else map.easeTo(Object.assign(o, {duration: dur || 900, essential:true})); } catch(e){} }
function stsOff(){ if(!STS.mode) return; if((STS.mode==="folge" || STS.mode==="zurueck") && STS.id) obsSeenSet(STS.id); STS.mode = ""; STS.id = ""; STS.wid = ""; var el = $("stsBox"); if(el){ el.hidden = true; el.innerHTML = ""; el.className = ""; }
  document.body.classList.remove("sts-on"); if(typeof placeFloating==="function") placeFloating(); }
/* Lage anwenden: Reise, Tag, Ausschnitt und das passende Element */
function stsApply(p){
  if(!p || !p.mode) return false; stsOff(); STS.busy = true;
  try {
    if(p.mode!=="welt" && p.id && S.trips[p.id] && p.id!==S.cur) tripSwitch(p.id);
    var ob = p.mode==="folge" || p.mode==="bald" || p.mode==="zurueck";
    if(p.mode==="tag" || p.mode==="folge"){ var tk = todayKey(); if(dayByKey(tk)) cur = tk; tab = "day"; }
    if(p.mode==="reise" || p.mode==="bald" || p.mode==="zurueck"){ var d0 = days()[0]; if(d0) cur = d0.key; tab = "day"; }
    sel = null; if(!desktop.matches && sheetState!=="min") setSheet("min"); renderAll();
    var el = stsEl(), h = nbOn() ? (ob ? obsHTML(p) : p.mode==="tag" ? stsTagHTML() : p.mode==="reise" ? stsReiseHTML() : stsWeltHTML()) : "";
    STS.mode = p.mode; STS.id = p.id || ""; STS.p = p; STS.wid = p.mode==="welt" ? STS.id : "";
    STS.h = h; if(h){ el.className = (p.mode==="tag" ? "st-o" : "st-u")+" m-"+p.mode; el.innerHTML = h; el.hidden = false; document.body.classList.add("sts-on"); fillPhotos(el); if(ob){ obsAfter(p, el); if(p.mode!=="zurueck" && STS.auto) setTimeout(function(){ if(STS.mode===p.mode) obsAsk(p.id); }, 1800); }
      if(p.mode==="welt" && STS.id){ var c0 = el.querySelector(".sts-tc[data-id=\""+STS.id+"\"]"), wl = el.querySelector(".sts-wl"); if(c0 && wl) wl.scrollLeft = c0.offsetLeft - 16; } }
    placeFloating();
  } finally { STS.busy = false; }
  stsCam(function(){ if(STS.mode!==p.mode) return; if(p.mode==="tag") fitDay(); else if(p.mode==="reise" || ob) fitAll(); else stsGlobe(STS.id, 0); });
  return true;
}
/* force: auch ohne Pause (Tests). Sonst nur nach mindestens 5 Stunden seit dem Verlassen der App (rp-last) – oder wenn es noch keine gemerkte Lage gibt. */
function stsShow(force){
  if(!force){ if(!STS.auto || STS.shown) return false; var o = null; try { o = JSON.parse(lsGet("rp-last") || "null"); } catch(e){} if(o && o.at && Date.now() - o.at < STS.gap) return false; }
  var p = stsPick(); if(!p) return false;
  if(p.mode==="welt" && !nbOn()) return false; // Laptop/quer: ohne die Reisekarten wäre der Globus allein kein guter Start → gemerkte Lage
  STS.shown = true; return stsApply(p);
}
/* Name/Freundschaft des Reisenden kam erst nach dem Öffnen an: Bereich im Stand neu füllen (31.12.2026, vorher blieb „Jemand ist in …“ ohne „Nachricht“ stehen) */
function stsRedo(){ var p = STS.p, el = $("stsBox"), wl; if(!p || !STS.mode || STS.mode==="tag" || STS.mode==="reise" || !el || el.hidden || !S.trips[p.id]) return;
  var ob = p.mode!=="welt", h = ob ? obsHTML(p) : stsWeltHTML(), x = (wl = el.querySelector(".sts-wl")) ? wl.scrollLeft : 0; if(STS.h===h) return; STS.h = h;
  el.innerHTML = h; fillPhotos(el); if(ob) obsAfter(p, el); else if((wl = el.querySelector(".sts-wl"))) wl.scrollLeft = x; placeFloating(); }
function stsWire(el){
  el.addEventListener("click", function(e){ var b = e.target.closest("[data-sts]"); if(!b) return; var a = b.getAttribute("data-sts");
    if(a==="x") stsOff();
    else if(obsAct(a, b)) return;
    else if(a==="next"){ var pid = b.getAttribute("data-pid"); stsOff(); if(pid && P(pid)) select(pid); else setSheet("mid"); }
    else if(a==="open"){ stsOff(); setSheet("mid"); }
    else if(a==="day"){ var k = b.getAttribute("data-k"); stsOff(); if(dayByKey(k)){ cur = k; tab = "day"; sel = null; renderAll(); try { fitDay(); } catch(e2){} } }
    else if(a==="trip"){ var id = b.getAttribute("data-id"); stsOff(); if(S.trips[id]){ if(id!==S.cur) tripSwitch(id); sel = null; renderAll(); try { fitAll(); } catch(e3){} } } });
  // Reisen durchwischen: der Globus dreht sich zur Karte, die vorn steht
  var tm = 0; el.addEventListener("scroll", function(e){ if(STS.mode!=="welt" || !e.target.classList || !e.target.classList.contains("sts-wl")) return; var wl = e.target; clearTimeout(tm);
    tm = setTimeout(function(){ if(STS.mode!=="welt") return; var best = null, bd = 1e9; [].forEach.call(wl.querySelectorAll(".sts-tc"), function(c){ var d = Math.abs(c.offsetLeft - 16 - wl.scrollLeft); if(d < bd){ bd = d; best = c; } });
      var id = best && best.getAttribute("data-id"); if(id && id!==STS.wid){ STS.wid = id; stsGlobe(id); } }, 140); }, true);
}
// von selbst weichen: Tagesplan-Bereich geöffnet oder Reise von Hand gewechselt
var stsSetSheet0 = setSheet; setSheet = function(s){ var r = stsSetSheet0.apply(this, arguments); if(STS.mode && !STS.busy && s!=="min") stsOff(); return r; };
var stsTripSwitch0 = tripSwitch; tripSwitch = function(id){ if(STS.mode && !STS.busy && id!==S.cur) stsOff(); return stsTripSwitch0.apply(this, arguments); };
/* ---------- Kurze Pause: dort weiter, wo man aufgehört hat (Ferdinand 08.12.2026 13:27, Vorschlag 1) ----------
   Beim Verlassen (App in den Hintergrund, Seite schließen) merkt sich die App die Lage im Gerät (rp-last): Reise, Seite der Leiste
   (Karte, Profil samt Reiseseite, Mitteilungen, Liste, Entdecken, Suche, Chats samt offenem Chat), Scrollstand und auf der Karte
   Tagesplan-Bereich (Höhe, Reiter, Tag, Scrollstand), Reise-Menü, Ortskarte und Kartenausschnitt (mapSnap, Regel VERLAUF).
   Beim Öffnen nach kurzer Pause (unter 5 Stunden) kommt diese Lage zurück; nach längerer Pause die Startseite je nach Lage (oben). */
var LST = {done:false};
function lstSave(){
  if(!LST.done || (!STS.auto && !LST.test) || !S || !S.trips[S.cur]) return;
  try { var ms = mapSnap(); if(ms.cam) ms.cam = {center:[ms.cam.center.lng, ms.cam.center.lat], zoom:ms.cam.zoom, bearing:ms.cam.bearing, pitch:ms.cam.pitch};
    var pg = chPage ? "ch" : (pgNow() || "map"), el = PGV[pg] ? $(PGV[pg]) : null, rv = $("rspView");
    var o = {at:Date.now(), trip:S.cur, pg:pg, ms:ms, sc:el ? el.scrollTop : 0, ch:chPage ? (chOpen || "") : "", rs:profOpen && RSP && rv && !rv.hidden ? RSP.id : "", rsc:rv ? rv.scrollTop : 0};
    lsSet("rp-last", JSON.stringify(o)); return o; } catch(e){ return null; } }
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="hidden") lstSave(); });
window.addEventListener("pagehide", lstSave);
function lstCam(c){ if(!c || !c.center) return; var go = function(){ try { map.jumpTo({center:c.center, zoom:c.zoom, bearing:c.bearing || 0, pitch:c.pitch || 0}); } catch(e){} };
  if(mapReady){ go(); return; } var n = 0, t = setInterval(function(){ if(mapReady || ++n > 60){ clearInterval(t); if(mapReady) setTimeout(go, 60); } }, 150); }
function lstRestore(force){
  if(!force && (LST.done || !STS.auto)) return false; LST.done = true;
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
/* Start: Logo-Start weg, sobald das erste echte Bild steht. Liegt das Anmeldefenster nicht (mehr) davor: nach langer Pause die Startseite je nach Lage, sonst die alte Lage */
function stsMaybe(){ if(!STS.ready) return; var g = $("gate"); if(g && !g.hidden) return; if(LST.done) return;
  if(stsShow()){ LST.done = true; setTimeout(splashOff, 60); } else lstRestore(); }
/* Anmeldefenster: steht es, ist der Logo-Start fertig (die Ladeanzeige sieht gleich aus); geht es weg, kommt die Startseite */
var renderGate0 = renderGate; renderGate = function(){ var r = renderGate0.apply(this, arguments), g = $("gate"); if(g && !g.hidden) splashOff(); else stsMaybe(); return r; };
(function(){
  if(!STS.auto){ STS.ready = true; splashOff(); return; }
  // erst wenn alle Teile der App geladen sind (Leiste unten, Kartenaufbau stehen in späteren Teilen)
  setTimeout(function(){ STS.ready = true; var g = $("gate"); if(g && !g.hidden){ splashOff(); return; } stsMaybe(); setTimeout(splashOff, 640); }, 0);
})();
