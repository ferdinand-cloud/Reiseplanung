/* ---------- Blatt ---------- */
var sheet = $("sheet"), grab = $("grab");
/* Zwei feste Höhen (Ferdinand 07.12.2026): halbhoch beim Öffnen und fast Vollbild knapp unter der Leiste oben (kleiner Abstand, Karte bleibt sichtbar) */
var SHEET_GAP = 14;
// Ferdinand 08.12.2026: hohe Stufe auf dem Telefon = ganz nach oben, überdeckt die Leiste (body.sheetfull/.sheetover hebt das Blatt darüber)
function sheetFullH(){ var h = window.innerHeight; if(document.body.classList.contains("kvcap") && typeof kvMaxTop==="function") return h - kvMaxTop(); if(document.body.classList.contains("k2e")) return h; var t = document.querySelector(".top"); var tb = t ? t.getBoundingClientRect().bottom : 0; return Math.round(Math.min(h*0.92, h - tb - SHEET_GAP)); }
function sheetOverSync(top){ var tb = topEdge(); document.body.classList.toggle("sheetover", top!==null && top < tb); }
function sheetMidH(){ return Math.round(window.innerHeight*0.5); }
/* Blatt stufenlos: nach dem Ziehen bleibt es auf der losgelassenen Höhe (sheetPx); kleinste Höhe zeigt noch Griff und Reiter */
var sheetPx = 0;
function safeBottom(){ var p = $("sbProbe"); if(!p){ p = document.createElement("div"); p.id = "sbProbe"; p.style.cssText = "position:fixed;bottom:0;left:0;width:0;height:var(--sab);visibility:hidden;pointer-events:none"; document.body.appendChild(p); } return p.offsetHeight || 0; }
function sheetLow(){ var gh = grab ? grab.offsetHeight : 70; return Math.round(Math.max(PEEK, gh + 18) + safeBottom()); } // kleinste Höhe = Standardansicht (Reiter + Tagesüberschrift); darunter klappt es ein
function sheetVisible(){ if(desktop.matches) return 0; var h = window.innerHeight; if(sheetPx && sheetState!=="min") return Math.max(sheetLow(), Math.min(sheetFullH(), sheetPx)); return sheetState==="min" ? minVisible() : sheetState==="peek" ? sheetLow() : sheetState==="full" ? sheetFullH() : Math.round(h*0.5); }
function minVisible(){ var b = $("kvBar"); if(!b || !b.offsetHeight) b = $("sheetOpen"); if(!b || !b.offsetHeight) return MIN; /* Kartenansicht V1: #sheetOpen ist nur noch ein Knopf in der Leiste #kvBar – deren Oberkante zählt */ return Math.round(window.innerHeight - b.getBoundingClientRect().top + 6 + stsLift()); } // stsLift: Element der Startseite über der Planungsleiste (19b)
var SHEETV = 0;
function applySheet(){
  var body = $("body");
  if(desktop.matches){ sheet.style.transform = ""; body.style.paddingBottom = ""; return; }
  var hh = sheet.offsetHeight, off = sheetState==="min" ? hh + 20 : Math.max(0, hh - (sheetVisible() - sheetLift()));
  // Fahrt mit der Feder wie alles von unten (UPSPR): Strecke für das Fingertempo
  var m = /,\s*(-?[\d.]+)px/.exec(sheet.style.transform), d = m ? Math.abs(off - parseFloat(m[1])) : 0;
  // Einrasten mit Schwung (R6-9): Fingertempo beim Loslassen (SHEETV, px/ms) bestimmt die Dauer, Apple-Kurve bremst weich an der Stufe
  var vt = m ? (off < parseFloat(m[1]) ? -SHEETV : SHEETV) : 0; SHEETV = 0;
  // gleiche Stelle (d = 0, z. B. zweiter Abgleich direkt nach setSheet): laufende Fahrt nicht auf die CSS-Grundwerte (.28 s) zurücksetzen – sonst fuhren
  // Suche/Gemerkt/Plan beim Öffnen aus der Kartenansicht nicht mit Einheitstempo und Apple-Kurve (gefunden 09.12. beim Neubau der Suche)
  if(d || !m){ sheet.style.transitionDuration = d ? fxFling(d, vt).toFixed(3)+"s" : "";
  sheet.style.transitionTimingFunction = d ? fxEase(d, vt) : ""; }   // Feder wie Apple Karten (10.12.2026)
  sheet.style.transform = "translate3d(0,"+off+"px,0)"; sheetClip(off);
  // --kvkb: Tastatur über dem Blatt in der Kartenansicht (09-profil upd). Mit Tastatur reicht der Inhalt bis direkt an sie heran (kein Home-Balken-Abstand, IMG_3358 – wie früher die Suche)
  var pb = "calc("+off+"px + max(28px + var(--sab), var(--kvkb,0px)))";
  if(body.style.paddingBottom !== pb) body.style.paddingBottom = pb;
}
function setSheet(s, px){ if(s==="peek" && !desktop.matches) s = "min"; // nur noch zwei Höhen: die frühere kleine Stufe klappt ein
  if(s==="min" && typeof KVSR!=="undefined" && KVSR){ sheetState = "min"; closeSearch(true); } // Suche im Bereich: einklappen = Suche schließen
  sheetPx = px || 0; sheetState = s; document.body.classList.toggle("sheetfull", s==="full"); document.body.classList.toggle("sheetmin", s==="min"); if(s!=="min") sideOpen = true; syncSide(); applySheet(); placeFloating(); }
// Wünsche auf der Karte ohne Ebene „Wünsche“ nur, solange die Wunschliste wirklich offen ist (eingeklappt zählt die Ebene)
function planOpen(){ return desktop.matches ? sideOpen : sheetState!=="min"; }
function wishView(){ return tab==="wish" && planOpen(); }
function stayView(){ return PL.open && PL.v==="stay"; } // Unterkünfte stehen nur noch im Planer
var lastPlanOpen = null;
function syncSide(){
  document.body.classList.toggle("side-off", desktop.matches && !sideOpen);
  if(typeof tbPillSync==="function") setTimeout(tbPillSync, 0); // quer ändert sich die Breite der Leiste oben
  var open = planOpen();
  if(lastPlanOpen!==null && open!==lastPlanOpen && (tab==="wish" || tab==="stay") && !layers.wish && typeof scheduleOverlay==="function") scheduleOverlay();
  lastPlanOpen = open;
  $("edgeBtn").setAttribute("aria-label", open ? "Planung einklappen" : "Planung ausklappen");
}
function toggleSide(){
  if(desktop.matches){ sideOpen = !sideOpen; syncSide(); placeFloating(); }
  else setSheet(sheetState==="min" ? "mid" : "min");
}
function placeFloating(){
  var sv = desktop.matches ? 0 : sheetVisible();
  // Telefon: Ortskarte als Bereich von unten (Ferdinand 07.12.2026) – unten angedockt, Höhe fest nach Inhalt (nicht verschiebbar), höchstens 60 %
  $("card").style.bottom = desktop.matches ? "16px" : "";
  var topB = topEdge();
  // Karte nach oben begrenzen: nie hinter die Leiste oben rutschen, Inhalt scrollt stattdessen
  var tr = document.querySelector(".toprow"), cardTop = Math.max(topB, tr && tr.offsetParent ? tr.getBoundingClientRect().bottom : 0);
  var cmax = window.innerHeight - (desktop.matches ? 16 : 0) - (cardTop + 10);
  if(!desktop.matches) cmax = Math.min(cmax - nbLift(), Math.round(nbOn() ? (window.innerHeight - nbLift())*0.78 : window.innerHeight*0.7)); // Leiste unten: 8 px Rand je Seite → etwas schmaler, daher 78 % der Fläche über der Kapsel // oberhalb bleibt Platz für den Punkt (70 %: Inhalt soll ohne Scrollen passen)
  $("card").style.maxHeight = Math.max(160, cmax)+"px";
  $("ctrl").style.top = (topB + 10)+"px"; navPlace();
  $("layers").style.top = Math.round($("layersBtn").getBoundingClientRect().top)+"px";
  $("layers").style.maxHeight = quer.matches ? Math.max(120, window.innerHeight - Math.round($("layersBtn").getBoundingClientRect().top) - safeBottom() - 10)+"px" : "";
  $("mapnote").style.left = "";
  $("tripMenu").style.top = (topB + 6)+"px";
  $("mainMenu").style.top = (topB + 6)+"px"; $("mainMenu").style.left = desktop.matches ? (sideOpen ? Math.round(sheet.getBoundingClientRect().right + 12)+"px" : "calc(env(safe-area-inset-left,0px) + 34px)") : "";
  $("tripMenu").style.left = $("mainMenu").style.left;
  $("pick").style.top = (topB + 10)+"px";
  if(typeof tPlace==="function") tPlace();
  $("offline").style.top = (topB + 10)+"px";
  $("mapnote").style.bottom = (sv + 34)+"px";
  var bell = $("bellBtn"), railTop = topB + 10;
  // Mitteilungen sitzen jetzt in der Leiste oben
  $("rail").style.top = railTop+"px";
  $("rail").style.maxHeight = Math.max(80, window.innerHeight - railTop - sv - 40)+"px";
  $("attr").style.bottom = (sv + 8)+"px";
  $("attr").style.left = "";
  k2Place();
}
/* Loslassen: nur zwei Höhen. Schwung oder deutliches Ziehen = eine Stufe weiter (fast Vollbild ↔ halbhoch, halbhoch → schließen),
   sonst die nächstgelegene Stufe; ganz nach unten gezogen schließt immer. */
function sheetSnap(from, vis, v){
  var F = sheetFullH(), M = sheetMidH();
  if(v < -0.5) return "full";
  if(v > 0.5) return from==="full" && vis > M*0.6 ? "mid" : "min";
  var c = [["min", 0], ["mid", M], ["full", F]].sort(function(a, b){ return Math.abs(vis - a[1]) - Math.abs(vis - b[1]); });
  return c[0][0];
}
var SHRB = 28; // Gummiband über der hohen Stufe (px, höchstens)
(function(){
  /* Ziehen am Blatt: über Griff und Reiter (Maus/Finger) und aus der Liste heraus (Finger) */
  var g = null, raf = 0, nextY = 0, noClick = 0;
  function start(y){
    var hh = sheet.offsetHeight, lf = sheetLift(), off = Math.max(0, hh - (sheetVisible() - lf));
    // R6-11 jederzeit greifbar: fährt das Blatt noch, bleibt es unter dem Finger stehen und folgt ab dort (statt zum Ziel zu springen)
    var ct = getComputedStyle(sheet).transform, cy = null; try { if(ct && ct!=="none") cy = new DOMMatrixReadOnly(ct).m42; } catch(e){}
    if(cy!=null && Math.abs(cy - off) > 2){ off = Math.max(0, cy); sheet.style.transitionDuration = "0s"; sheet.style.transform = "translate3d(0,"+off+"px,0)"; sheetClip(off); if(typeof fxLog==="function") fxLog("grab"); }
    g = {y:y, t0:off, hh:hh, lf:lf, moved:false, last:y, lt:performance.now(), v:0, from:sheetState==="full" ? "full" : "mid"};
    sheet.classList.add("dragging");
  }
  function paint(){ raf = 0; if(g){ sheet.style.transform = "translate3d(0,"+nextY+"px,0)"; sheetClip(nextY); sheetOverSync(window.innerHeight - g.lf - g.hh + nextY); } } // beim Ziehen über die Leiste: Blatt liegt darüber
  function move(y){
    if(!g) return;
    var dy = y - g.y; if(Math.abs(dy) > 10) g.moved = true;
    var now = performance.now(), dt = now - g.lt; if(dt > 0){ g.v = .7*((y - g.last)/dt) + .3*g.v; g.last = y; g.lt = now; }
    // nur bis „fast Vollbild“, nach unten bis ganz weg. Darüber hinaus leichter Gummiband-Zug (Ferdinand 09.12.2026: zäh, höchstens ~28 px, federt beim Loslassen zurück)
    var top = Math.max(0, g.hh - (sheetFullH() - g.lf)), raw = g.t0 + dy;
    nextY = raw < top ? top - SHRB * (1 - Math.exp(-(top - raw) / 90)) : Math.min(g.hh, raw);
    if(!raf) raf = requestAnimationFrame(paint);
  }
  function end(y, tapToggles, real){
    if(!g) return; sheet.classList.remove("dragging");
    if(raf){ cancelAnimationFrame(raf); raf = 0; }
    var G = g; g = null; sheetOverSync(null);
    if(!G.moved){ if(tapToggles) setSheet(sheetState==="full" ? "mid" : "full"); else applySheet(); return; }
    // Finger stand zuletzt still → kein Schwung (wie beim Wegwischen). Nur bei echtem Loslassen: bei pointercancel/touchcancel (Browser übernimmt
    // die Geste) ist die letzte Lage alt, dann trägt das Tempo die Entscheidung (sonst blieb der Bereich unter Last oben stehen, Klicktest 12.12.)
    if(real && performance.now() - G.lt > 90) G.v = 0;
    noClick = Date.now(); SHEETV = G.v;
    setSheet(sheetSnap(G.from, G.hh + G.lf - Math.max(0, G.t0 + (y - G.y)), G.v));
  }
  // Knopf im eingeklappten Zustand: Tippen oder Hochwischen öffnet die Planung
  var so = $("sheetOpen"), soY = null;
  so.addEventListener("click", function(){ setSheet("mid"); }); // öffnet direkt halbhoch (Karte oben bleibt sichtbar)
  so.addEventListener("touchstart", function(e){ soY = e.touches[0].clientY; }, {passive:true});
  so.addEventListener("touchmove", function(e){ if(soY!==null && soY - e.touches[0].clientY > 30){ soY = null; setSheet("mid"); } }, {passive:true});
  // Griff + Reiter: Pointer-Events (Reiter bleiben antippbar)
  var pid = null;
  grab.addEventListener("pointerdown", function(e){
    if(desktop.matches || (e.pointerType==="mouse" && e.button!==0)) return;
    pid = e.pointerId; start(e.clientY);
    g.onTab = !!e.target.closest("button");
  });
  grab.addEventListener("pointermove", function(e){
    if(!g || e.pointerId!==pid) return;
    move(e.clientY);
    if(g && g.moved && !g.cap){ g.cap = true; try{ grab.setPointerCapture(e.pointerId); }catch(_){} }
    // Nur Ziehen NACH UNTEN nimmt die Tastatur mit (BEWEGUNG.md 5 Nr. 5). Nach oben bleibt sie offen: vorher ging sie auch beim Hochziehen zu,
    // der Bereich wurde mitten im Ziehen neu gesetzt (kbFlip) → Zittern (Ferdinand 09.12.2026, Punkt 2)
    if(g && g.moved && !g.kbz && e.clientY - g.y > 10){ g.kbz = true; if(typeof kbAway==="function") kbAway(sheet); }
  });
  function pend(e){ if(e.pointerId!==pid || !g) return; pid = null; var onTab = g.onTab; end(e.type==="pointercancel" ? g.last : e.clientY, !onTab, e.type!=="pointercancel"); } // abgebrochen: letzte bekannte Fingerposition
  grab.addEventListener("pointerup", pend); grab.addEventListener("pointercancel", pend);
  // Maus: schnelles Ziehen verlässt den Griff sofort – Bewegung und Loslassen auch außerhalb verfolgen
  window.addEventListener("pointermove", function(e){ if(g && e.pointerId===pid && e.pointerType==="mouse" && !grab.contains(e.target)) move(e.clientY); });
  window.addEventListener("pointerup", function(e){ if(g && e.pointerId===pid && e.pointerType==="mouse" && !grab.contains(e.target)){ if(!g.moved && Math.abs(e.clientY - g.y) > 10) move(e.clientY); pend(e); } });
  window.addEventListener("pointercancel", function(e){ if(g && e.pointerId===pid && !grab.contains(e.target)) pend(e); }); // sonst bliebe das Blatt zwischen zwei Höhen hängen
  grab.addEventListener("click", function(e){ if(Date.now() - noClick < 350){ e.stopPropagation(); e.preventDefault(); } }, true);
  /* Ziehen aus dem Inhalt (Finger) wie Apple Karten (UISheetPresentationController): steht die Liste oben am Anfang, nimmt ein Zug nach unten
     den ganzen Bereich mit (Suche, Gemerkt, Plan), statt dass der Inhalt nur überscrollt und zurückfedert (Ferdinand 12.12.2026, IMG_3458).
     iOS: Der erste touchmove muss schon abgefangen werden (auch unter 8 px) – sonst beginnt Safari das Scrollen/Federn, und alle weiteren
     touchmove sind nicht mehr abbrechbar (cancelable = false). Steht der Inhalt nicht oben, scrollt er wie gewohnt. */
  var bt = null, bodyEl = $("body");
  function bOff(t){ return !!t.closest("input,textarea,select,[contenteditable=true],input[type=range],.grip,.tf-grip,[data-nowisch],.maplibregl-map,canvas"); }
  function bTop(t){ for(var n = t; n && n.nodeType===1; n = n.parentElement){
      if(n.scrollTop > 0 && n.scrollHeight > n.clientHeight + 1){ var oy = getComputedStyle(n).overflowY; if(oy==="auto" || oy==="scroll") return false; }
      if(n===sheet) break; }
    return true; }
  bodyEl.addEventListener("touchstart", function(e){ bt = null; if(desktop.matches || g || e.touches.length!==1 || sheetState==="min" || bOff(e.target)) return;
    var p = e.touches[0]; if(p.clientY > window.innerHeight - 24) return;   // unterster Randstreifen gehört iOS
    bt = {x:p.clientX, y:p.clientY, top:bTop(e.target), ly:p.clientY}; }, {passive:true});
  bodyEl.addEventListener("touchmove", function(e){ if(!bt) return;
    if(e.touches.length!==1){ if(bt.on) end(bt.ly, false); bt = null; return; }
    var p = e.touches[0], dx = p.clientX - bt.x, dy = p.clientY - bt.y; bt.ly = p.clientY;
    if(!bt.on){
      // nur: Inhalt oben am Anfang, Zug nach unten, eher senkrecht – sonst gehört die Geste dem Inhalt (Scrollen, Wischleisten)
      if(!bt.top || dy < 0 || Math.abs(dx) > dy){ if(dy < 0 || Math.abs(dx) >= 6 || !bt.top) bt = null; return; }
      if(e.cancelable) e.preventDefault();   // Safari nicht scrollen/federn lassen (auch schon unter der Schwelle)
      if(dy < 8) return;
      bt.on = 1; start(bt.y); if(typeof kbAway==="function") kbAway(sheet); }
    if(e.cancelable) e.preventDefault();
    move(p.clientY); }, {passive:false});
  function bEnd(e){ if(!bt) return; var b = bt; bt = null; if(b.on){ var onLast = e.type==="touchcancel" || !e.changedTouches || !e.changedTouches[0]; end(onLast ? b.ly : e.changedTouches[0].clientY, false, !onLast); } }
  bodyEl.addEventListener("touchend", bEnd, {passive:true}); bodyEl.addEventListener("touchcancel", bEnd, {passive:true});
  bodyEl.addEventListener("click", function(e){ if(Date.now() - noClick < 350){ e.stopPropagation(); e.preventDefault(); } }, true);
})();

/* ---------- Reise-Kopf und Tagesleiste ---------- */
var EYE = ic("eye");
var EYEOFF = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\"><path d=\"M1.5 10s3-6 8.5-6c1.6 0 3 .5 4.2 1.2M18.5 10s-3 6-8.5 6c-1.6 0-3-.5-4.2-1.2M3 17L17 3\"/></svg>";
var LMWALK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"13\" cy=\"4\" r=\"2\"/><path d=\"M10 21l2-6 3 3v3M8 12l2-4 4 1 2 3h3M10 8l-1 5\"/></svg>";
var LMSUB = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"5\" y=\"3\" width=\"14\" height=\"14\" rx=\"3\"/><path d=\"M5 11h14M9 17l-2 4M15 17l2 4\"/></svg>";
/* ---------- Citi Bike: Stationen und Verfügbarkeit live aus dem offenen GBFS-Feed (Lyft) ----------
   Standorte werden eine Woche auf dem Gerät gemerkt, die Verfügbarkeit (Räder/Plätze) wird höchstens jede Minute neu geholt,
   und nur solange die Ebene an ist oder eine Etappe mit dem Rad geplant ist. */
var LMNAME = {walk:"Zu Fuß", oepnv:"U-Bahn & Bus", ferry:"Fähre", bike:"Citi Bike", car:"Auto"};
var LMCAR = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M5 16V12l2-5.2A2 2 0 0 1 8.9 5.5h6.2A2 2 0 0 1 17 6.8L19 12v4H5z\"/><path d=\"M5 12h14M6 16v2.5M18 16v2.5\"/><circle cx=\"8.3\" cy=\"14\" r=\".7\" fill=\"currentColor\"/><circle cx=\"15.7\" cy=\"14\" r=\".7\" fill=\"currentColor\"/></svg>";
var LMFERRY = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M4 14l1.6 4h12.8L20 14H4zM7 14v-4h10v4M10 10V6h4v4\"/><path d=\"M2.5 21c1.5 0 1.5-1 3-1s1.5 1 3 1 1.5-1 3-1 1.5 1 3 1 1.5-1 3-1 1.5 1 3 1\"/></svg>";
var FERRYNAME = {ER:"East River", RS:"Rockaway-Soundview", SG:"St. George", AS:"Astoria", SB:"South Brooklyn", SIF:"Staten Island Ferry"};
function ferryLabel(r){ var l = r.legs.filter(function(x){ return x.t==="ride" && isFerry(x.r); })[0]; if(!l) return ""; var n = lineName(l.r); return (FERRYNAME[n] || n)+" ab "+NET.s[l.from][0].replace(/\s*\(Fähre\)$/, ""); }
/* Wahl des Verkehrsmittels je Etappe: oben Umschalter Routenart (Auto · Zu Fuß · ÖPNV · Rad), darunter nur die Angaben und Optionen der gewählten Art.
   ÖPNV umfasst U-Bahn & Bus und Fähre. Umschalten lässt das Menü offen (keep = Inhalt an Ort und Stelle ersetzen). */
function loptRow(li, b, m){ return "<button type=\"button\" role=\"menuitem\" class=\"lm-opt fg-keep\" data-act=\"loptopen\" data-leg=\""+li+"\"><span class=\"ai lmi\">"+LOICO+"</span><span class=\"cm-t\"><b>Routenoptionen</b><small>"+esc(loptSum(legOptOf(b), m, (dayLegs(cur)[li]||[])[0]).replace(/^Optionen: /, ""))+"</small></span></button>"; }
var LMSEG = [["car", "Auto"], ["walk", "Zu Fuß"], ["oepnv", "ÖPNV"], ["bike", "Rad"]];
function lmSegOf(m){ return m==="ferry" ? "oepnv" : m; }
/* Start der Routeninfos (Ferdinand 08.12.2026): vorheriger Ort der Etappe oder „Mein Standort“. Die Wahl gilt für alle Etappen und bleibt gemerkt.
   Der eigene Standort wird als fester Punkt genommen und erst nach 40 m Bewegung erneuert (sonst würden die Wege dauernd neu berechnet). */
var LMFROM = lsGet("rp-lmfrom")==="me" ? "me" : "prev", LMME = null, LMTICK = null;
var LMLOC = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\"><path d=\"M17.6 2.4 2.9 8.7c-.6.3-.5 1.1.1 1.3l5.6 1.6 1.6 5.6c.2.6 1 .7 1.3.1l6.3-14.7c.2-.5-.3-1-.8-.8z\"/></svg>";
var LMPREV = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><circle cx=\"10\" cy=\"10\" r=\"5.5\"/><circle cx=\"10\" cy=\"10\" r=\"1.6\" fill=\"currentColor\" stroke=\"none\"/></svg>";
function lmMe(){
  if(!me){ LMME = null; return null; }
  if(!LMME || dist(LMME, me) > 40) LMME = {id:"me", la:+(+me.la).toFixed(5), lo:+(+me.lo).toFixed(5), n:"Mein Standort"};
  return LMME;
}
function lmSetFrom(v){
  LMFROM = v==="me" ? "me" : "prev"; try { lsSet("rp-lmfrom", LMFROM); } catch(e){}
  if(LMFROM==="me" && !me && watchId===null && "geolocation" in navigator) startLocate(true);
}
/* Bereich offen: Angaben nachladen, sobald Wege/Verbindungen da sind oder der Standort sich bewegt (nur der Inhalt, Kopf bleibt stehen) */
function lmTick(){
  clearInterval(LMTICK); LMTICK = setInterval(function(){
    var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="lmodes"){ clearInterval(LMTICK); LMTICK = null; return; }
    if(typeof loptInSheet==="function" && loptInSheet()) return;
    var li = parseInt((M.getAttribute("data-id")||"").slice(2), 10); if(!isNaN(li)) openLegModes(li, null, "soft");
  }, 1200);
}
/* Start klar als Start (Ferdinand 20.12.2026, Entwurf A „Von / Nach wie Apple Karten“): Routenkarte mit „Von“ und „Nach“, verbunden durch eine
   Punktlinie; „Ändern“ öffnet eine kleine Auswahl am Knopf (vorheriger Stopp | Mein Standort, Haken an der Wahl). Kopf: „Tag n · Etappe zu Stopp m“. */
var LMUD = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M5 6.2 8 3.4l3 2.8M5 9.8l3 2.8 3-2.8\"/></svg>";
var LMCK = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3.5 8.4 6.6 11.4 12.6 4.8\"/></svg>";
function lmSub(a0, b){ var d = dayByKey(cur), n = b && b.id ? stopNo(b.id, cur) : 0;
  return (d ? "Tag "+d.n+" · " : "")+(n ? "Etappe zu Stopp "+n : "Etappe nach "+(b && b.n || "Ziel")); }
function lmRoute(li, a0, b, fromMe){ var n = b && b.id ? stopNo(b.id, cur) : 0;
  var opt = function(k, ico, t, s){ var on = (k==="me")===fromMe; return "<button type=\"button\" role=\"menuitemradio\" class=\"fg-keep\" data-act=\"lmfrom\" data-leg=\""+li+"\" data-from=\""+k+"\" aria-checked=\""+on+"\"><span class=\"lm-fi\">"+ico+"</span><span class=\"cm-t\"><b>"+esc(t)+"</b><small>"+s+"</small></span><span class=\"lm-fck\">"+(on ? LMCK : "")+"</span></button>"; };
  return "<div class=\"lm-route\" role=\"group\" aria-label=\"Route\">"+
    "<div class=\"lm-rr lm-rfrom\"><span class=\"lm-rdot lm-rme\">"+(fromMe ? LMLOC : LMPREV)+"</span><span class=\"lm-rt\"><small>Von</small><b>"+esc(fromMe ? "Mein Standort" : (a0.n || "Vorheriger Stopp"))+"</b></span>"+
    "<button type=\"button\" class=\"lm-chg fg-keep\" data-act=\"lmfromopen\" aria-haspopup=\"menu\" aria-expanded=\"false\" aria-label=\"Start der Route ändern\">Ändern"+LMUD+"</button></div>"+
    "<div class=\"lm-rr lm-rto\"><span class=\"lm-rdot lm-rday\" style=\"background:"+dayColor(cur)+"\">"+(n || "")+"</span><span class=\"lm-rt\"><small>Nach</small><b>"+esc(b.n || "Ziel")+"</b></span></div>"+
    "<div class=\"lm-fmenu\" role=\"menu\" aria-label=\"Start der Route\" hidden>"+opt("prev", LMPREV, a0.n || "Vorheriger Stopp", "Vorheriger Stopp")+opt("me", LMLOC, "Mein Standort", "Aktuelle Position")+"</div></div>"+
    "<div class=\"lm-fveil fg-keep\" data-act=\"lmfromclose\" hidden></div>";
}
/* kleine Auswahl am Knopf: wächst leicht federnd aus „Ändern“ (BEWEGUNG 4 Nr. 1), Tipp daneben im Bereich schließt nur sie (Nr. 3) */
function lmFromMenu(open){ var M = $("jpMenu"), m = M && M.querySelector(".lm-fmenu"), v = M && M.querySelector(".lm-fveil"), c = M && M.querySelector(".lm-chg"); if(!m) return;
  open = open==null ? m.hidden : !!open; m.hidden = !open; if(v) v.hidden = !open; if(c) c.setAttribute("aria-expanded", String(open));
  if(open && !reduceMotion && m.animate) m.animate([{transform:"scale(.6)", opacity:0}, {transform:"none", opacity:1}], {duration:300, easing:"cubic-bezier(.3,1.2,.5,1)"});
}
function openLegModes(li, btn, keep){
  var lp = dayLegs(cur)[li]; if(!lp) return; var a0 = lp[0], b = lp[1], m = legMode(a0, b), sg = lmSegOf(m);
  if(LMFROM==="me" && !me && watchId===null && "geolocation" in navigator) startLocate(true);
  var fromMe = LMFROM==="me", a = fromMe ? lmMe() : a0, noMe = fromMe && !a;
  if(noMe) a = a0; // nur für die Aufrufe unten; angezeigt wird „Standort wird bestimmt …“
  else if(fromMe) walkPath(a, b, legVia(a0, b)); // Fußweg ab Standort berechnen lassen (für die Etappe selbst macht das der Tagesplan)
  var mins = function(x){ return Math.max(1, Math.round(x/60))+" Min."; };
  var row = function(k, ico, sub, radio){ return "<button type=\"button\" role=\""+(radio ? "menuitemradio" : "menuitem")+"\" class=\"lm-row"+(radio ? " fg-keep" : " lm-info")+"\" data-act=\""+(radio ? "lmode" : "lmnone")+"\" data-leg=\""+li+"\" data-mode=\""+k+"\""+(radio ? " aria-checked=\""+(m===k)+"\"" : "")+"><span class=\"ai lmi\">"+ico+"</span><span class=\"cm-t\"><b>"+LMNAME[k]+"</b><small>"+sub+"</small></span>"+(radio && m===k ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  var body = "";
  if(noMe){ var sw = watchId!==null || !("geolocation" in navigator) ? "Standort wird bestimmt …" : "Standort nicht freigegeben"; body = "<button type=\"button\" role=\"menuitem\" class=\"lm-row lm-info\" data-act=\"lmnone\"><span class=\"ai lmi\">"+LMLOC+"</span><span class=\"cm-t\"><b>Mein Standort</b><small>"+sw+"</small></span></button>"; }
  else if(sg==="walk"){ var wd = walkDist(a, b, legVia(a0, b)) || dist(a, b)*1.25; body = row("walk", LMWALK, mins(wd/1.33)+" · "+fmtDist(wd)); }
  else if(sg==="car"){ var cp = carPath(a, b, legVia(a0, b)), ce = cp || carEst(a, b, legVia(a0, b)); body = row("car", LMCAR, (cp ? "" : "ca. ")+mins(ce.secs)+" · "+fmtDist(ce.d)+" · ohne Verkehr")+loptRow(li, b, "car"); }
  else if(sg==="bike"){ var br = bikeRoute(a, b); body = row("bike", LMBIKE, br.wait ? (CB.err ? "Daten nicht erreichbar" : "Stationen werden geladen …") : br.nosys ? "Hier kein Leihrad-System mit Live-Daten" : br.none ? "Keine passende Station in der Nähe" : mins(br.secs)+" · inkl. Wege zur Station"); }
  else {
    var tr = transit(a, b, cur, legXq(a0, b)), fa = ferryAlts(a, b, cur);
    body = row("oepnv", LMSUB, tr.load ? "Verbindung wird gesucht …" : tr.none ? "Keine Verbindung gefunden" : tr.err ? "Fahrplan-Auskunft nicht erreichbar" : tr.walk ? "Kein Umstieg sinnvoll – zu Fuß schneller" : mins(tr.secs)+(tr.ext ? " · "+tr.legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return lineName(l.r); }).join(" › ") : ""), true)+
      row("ferry", LMFERRY, fa===null ? "Fahrpläne werden geladen …" : !fa.length ? "Keine sinnvolle Fährverbindung" : mins(fa[0].secs)+" · "+esc(ferryLabel(fa[0])), true)+
      loptRow(li, b, "oepnv");
  }
  var seg = "<div class=\"lm-seg\" role=\"radiogroup\" aria-label=\"Routenart\">"+LMSEG.map(function(x){ var ico = {car:LMCAR, walk:LMWALK, oepnv:LMSUB, bike:LMBIKE}[x[0]];
    return "<button type=\"button\" role=\"radio\" class=\"fg-keep\" data-act=\"lmode\" data-seg=\"1\" data-leg=\""+li+"\" data-mode=\""+x[0]+"\" aria-checked=\""+(sg===x[0])+"\" aria-label=\""+x[1]+"\" title=\""+x[1]+"\">"+ico+"</button>"; }).join("")+"</div>";
  var html = "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"lm-hd\"><button type=\"button\" class=\"lm-x\" data-act=\"lmclose\" aria-label=\"Schließen\">×</button><div class=\"lm-tt\"><b>Unterwegs</b><small>"+esc(lmSub(a0, b))+"</small></div></div>"+
    lmRoute(li, a0, b, fromMe)+seg+"<div class=\"lm-body\">"+body+"</div>";
  var M = $("jpMenu");
  if(keep==="soft"){
    // nur nachladen: Inhalt ersetzen, wenn er sich geändert hat (kein Flackern, gedrückte Knöpfe bleiben)
    var bd = M && M.querySelector(".lm-body"), nb = document.createElement("div"); nb.innerHTML = body;
    if(bd && bd.innerHTML!==nb.innerHTML) bd.innerHTML = body;
    var fn = M && M.querySelector(".lm-rfrom .lm-rt b"), fv = fromMe ? "Mein Standort" : (a0.n || "Vorheriger Stopp"); if(fn && fn.textContent!==fv) fn.textContent = fv;
    return;
  }
  if(keep && M && M.getAttribute("data-kind")==="lmodes"){
    // an Ort und Stelle ersetzen: der Bereich hat eine feste Höhe, Kopf und Umschalter bleiben stehen, nur der Inhalt darunter ändert sich
    M.innerHTML = html; return;
  }
  if(!btn) return;
  jpPopover("lm"+li, btn, html, "lmodes");
  // als Bereich von unten mit abgedunkeltem Hintergrund (Tipp daneben schließt)
  M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="lmodes") return;
  M.classList.add("lm-sheet"); M.setAttribute("role", "dialog"); M.setAttribute("aria-label", "Unterwegs auf dieser Etappe");
  var sr = document.createElement("div"); sr.id = "lmScrim"; document.body.insertBefore(sr, M);
  lmTick();
}
var CB_BASE = "https://gbfs.lyft.com/gbfs/1.1/bkn/en/", CBCOL = OV.col.bike, BIKE = 4.2; // Fahrgeschwindigkeit in m/s (ca. 15 km/h)
var CBNYC = [{n:"Citi Bike", by:"Citi Bike (Lyft)", web:"https://citibikenyc.com/how-it-works", info:CB_BASE+"station_information.json", stat:CB_BASE+"station_status.json"}];
/* sys = Leihrad-Systeme mit Live-Daten (New York: Citi Bike, sonst aus dem GBFS-Katalog), dk = Ziel, für das sys gilt ("" = New York, null = noch offen) */
var CB = {st:[], byId:{}, infoAt:0, statAt:0, busy:false, err:"", sys:CBNYC, dk:""};
var LMBIKE = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"5.5\" cy=\"17\" r=\"3.5\"/><circle cx=\"18.5\" cy=\"17\" r=\"3.5\"/><path d=\"M5.5 17L9 9h6l3.5 8M9 9l3 8 3-8M8 6h3\"/></svg>";
function cbJSON(u){ return fetch(u, {cache:"no-store"}).then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); }); }
function cbInfoCached(any){ try { var c = JSON.parse(lsGet("rp-cb-info")||"null"); if(c && c.s && (any || Date.now() - c.at < 7*864e5)) return c; } catch(e){} return null; }
function cbName(){ return CB.sys.length===1 ? CB.sys[0].n : DEST ? "Leihrad" : "Citi Bike"; }
function cbSysOf(s){ return CB.sys[s && s.sy || 0] || {n:cbName()}; }
/* wait = Stationen noch nicht da, nosys = am Ziel kein Leihrad-System mit Live-Daten gefunden */
function cbState(){ if(DEST && CB.dk===DEST.k && !CB.sys.length && !CB.findErr) return "nosys"; return CB.st.length ? "ok" : "wait"; }
function cbInfoSet(rows, at){
  CB.st = rows.map(function(r){ var o = CB.byId[r[0]] || {}; return {id:r[0], n:r[1], la:r[2], lo:r[3], cap:r[4], sy:r[5]||0, b:o.b||0, e:o.e||0, d:o.d!=null ? o.d : 0, ok:o.ok!==false, known:!!o.known}; });
  CB.byId = {}; CB.st.forEach(function(s){ CB.byId[s.id] = s; }); CB.infoAt = at;
}
function cbLoad(force){
  if(DEST && (CB.dk!==DEST.k || CB.findErr)){ gbfsFind(DEST); return; }
  // offline: gespeicherte Stationen (ohne Live-Verfügbarkeit) zeigen, z. B. aus dem Offline-Download
  if(!DEST && !navigator.onLine && !CB.st.length){ var c1 = cbInfoCached(true); if(c1){ cbInfoSet(c1.s, 0); cbApply(); } }
  if(!CB.sys.length || CB.busy || !navigator.onLine || (!force && CB.errAt && Date.now() - CB.errAt < 45000)) return;
  var now = Date.now(), needInfo = !DEST && (!CB.st.length || now - CB.infoAt > 7*864e5), needStat = force || needInfo || now - CB.statAt > 60000;
  if(DEST && now - CB.infoAt > 7*864e5){ CB.dk = null; gbfsFind(DEST); return; }
  if(!needInfo && !needStat) return;
  CB.busy = true;
  var c0 = needInfo ? cbInfoCached() : null;
  var pInfo = !needInfo ? Promise.resolve(null) : c0 ? Promise.resolve(c0) :
    cbJSON(CB_BASE+"station_information.json").then(function(j){
      var s = ((j && j.data && j.data.stations) || []).filter(function(x){ return x && x.lat && x.lon; }).map(function(x){ return [String(x.station_id), String(x.name||"Station").slice(0, 60), +(+x.lat).toFixed(6), +(+x.lon).toFixed(6), x.capacity||0]; });
      var c = {at:Date.now(), s:s}; try { lsSet("rp-cb-info", JSON.stringify(c)); } catch(e){} return c; });
  var sys = CB.sys, fails = 0, last = null;
  pInfo.then(function(info){
    if(info) cbInfoSet(info.s, info.at);
    var jobs = [];
    sys.forEach(function(sy, i){
      if(sy.stat) jobs.push(cbJSON(sy.stat).then(function(j){ cbStat(j, DEST ? i+"~" : ""); }, function(e){ fails++; last = e; }));
      if(sy.ff) jobs.push(cbJSON(sy.ff).then(function(j){ cbFree(j, i); }, function(e){ fails++; last = e; }));
    });
    return Promise.all(jobs).then(function(){ return jobs.length; });
  }).then(function(n){
    if(fails && fails===n) throw last || new Error("");
    CB.statAt = Date.now(); CB.err = ""; CB.errAt = 0;
  }).catch(function(e){ CB.errAt = Date.now(); CB.err = cbName()+"-Daten gerade nicht erreichbar"+(e && e.message ? " ("+e.message+")" : ""); })
  .then(function(){ CB.busy = false; cbApply(); });
}
/* frei stehende Räder eines Systems ersetzen: je Rad ein Punkt (b/e = 1), ohne Rückgabeplätze */
function cbFree(j, i){
  var sy = CB.sys[i]; if(!sy) return; var et = {}; (sy.et||[]).forEach(function(x){ et[x] = 1; });
  var add = cbFreeOf(j, sy, DEST).map(function(v){ var e = !!et[String(v.vehicle_type_id)];
    return {id:i+"~f"+String(v.bike_id || v.vehicle_id), n:sy.n+" "+(e ? "E-Bike" : "Fahrrad"), la:+(+v.lat).toFixed(6), lo:+(+v.lon).toFixed(6), cap:0, sy:i, b:e ? 0 : 1, e:e ? 1 : 0, d:-1, ok:true, known:true, ff:true, rng:v.current_range_meters || 0}; });
  CB.st = CB.st.filter(function(s){ return !(s.ff && s.sy===i); }).concat(add);
  CB.byId = {}; CB.st.forEach(function(s){ CB.byId[s.id] = s; });
}
/* Verfügbarkeit (GBFS 1.x–3.x): Räder, davon E-Bikes, freie Plätze (d = -1: Station ohne Angabe, z. B. ohne Andockplätze) */
function cbStat(j, pre){
  ((j && j.data && j.data.stations) || []).forEach(function(x){ var s = CB.byId[pre+String(x.station_id)]; if(!s) return;
    s.b = (x.num_bikes_available!=null ? x.num_bikes_available : x.num_vehicles_available) || 0; s.e = Math.min(s.b, x.num_ebikes_available || 0); if(pre) s.b -= s.e;
    s.d = x.num_docks_available!=null ? x.num_docks_available : -1;
    s.ok = x.is_installed!==0 && x.is_renting!==0 && x.is_returning!==0 && x.is_installed!==false && x.is_renting!==false; s.known = true; });
}
/* ---------- Leihräder an anderen Zielen: das Bikesharing-System am Ziel automatisch finden ----------
   Quelle ist der offene GBFS-Katalog von MobilityData (systems.csv, über 1.000 Systeme weltweit). Er nennt Land und Stadt,
   aber keine Koordinaten: Die Stadt des Ziels kommt aus Photon (englischer und örtlicher Name), passende Einträge werden
   geprüft (hat Stationen? fährt Fahrräder? Stationen rund ums Ziel?). Ergebnis je Ziel eine Woche gemerkt; findet sich
   nichts oder lässt der Anbieter keine Abfrage aus dem Browser zu (CORS), bleiben die Stationen aus OpenStreetMap ohne Live-Stand. */
var GBFS_CAT = "https://raw.githubusercontent.com/MobilityData/gbfs/master/systems.csv";
// nur Carsharing und Mopeds vorab aussortieren; ob ein Anbieter (Dott, Lime, Bolt …) Fahrräder hat, entscheiden seine Fahrzeugtypen
var GBFS_NO = /\b(getaround|cooltra|felyx|yego|zipcar|miles|share ?now|cityscoot|gocar|communauto|cambio|stadtmobil|flinkster|free2move|zity|evo|modo|moped|car ?shar\w*|e-?carsharing)\b/i;
function csvRows(t){
  var rows = [], row = [], f = "", q = false;
  for(var i = 0; i < t.length; i++){ var c = t.charAt(i);
    if(q){ if(c==="\"" && t.charAt(i+1)==="\""){ f += "\""; i++; } else if(c==="\"") q = false; else f += c; }
    else if(c==="\"") q = true; else if(c===","){ row.push(f); f = ""; }
    else if(c==="\n" || c==="\r"){ if(c==="\r" && t.charAt(i+1)==="\n") i++; row.push(f); f = ""; if(row.length > 1) rows.push(row); row = []; }
    else f += c; }
  row.push(f); if(row.length > 1) rows.push(row);
  return rows;
}
function gbfsCat(){
  return destGet("gbfs-cat").then(function(c){
    if(c && Date.now() - c.at < 14*864e5) return c;
    return fetch(GBFS_CAT).then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.text(); }).then(function(t){
      var rows = csvRows(t), h = (rows.shift() || []).map(function(x){ return x.trim().toLowerCase(); }), ix = function(n){ return h.indexOf(n); };
      var C = ix("country code"), N = ix("name"), L = ix("location"), U = ix("auto-discovery url"), W = ix("url"), A = ix("authentication type");
      if(C < 0 || L < 0 || U < 0) throw new Error("Katalog unbekannt");
      var v = {at:Date.now(), s:rows.filter(function(r){ return /^https:\/\//.test(r[U]||"") && !(A > -1 && (r[A]||"").trim()); })
        .map(function(r){ return [(r[C]||"").trim().toUpperCase(), (r[N]||"").trim().slice(0, 60), (r[L]||"").trim().slice(0, 60), (r[U]||"").trim(), /^https:\/\//.test(r[W]||"") ? r[W].trim() : ""]; })};
      destPut("gbfs-cat", v); return v;
    }).catch(function(e){ if(c) return c; throw e; });
  });
}
function gNorm(x){ return String(x||"").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim(); }
/* Stadtnamen des Ziels (englisch, örtlich, wie in der Reise eingetragen) und Ländercode */
function gbfsPlace(d){
  var get = function(l){ return fetch("https://photon.komoot.io/reverse?lat="+d.la+"&lon="+d.lo+"&limit=1"+(l ? "&lang="+l : "")).then(function(r){ return r.ok ? r.json() : null; }).then(function(j){ return (j && j.features && j.features[0] && j.features[0].properties) || null; }).catch(function(){ return null; }); };
  return Promise.all([get("en"), get("default")]).then(function(ps){
    var n = [d.n], cc = "", ln = {};
    ps.forEach(function(p){ if(!p) return; n.push(p.city, p.osm_key==="place" ? p.name : ""); cc = cc || String(p.countrycode||"").toUpperCase(); if(p.country) ln[gNorm(p.country)] = 1; });
    if(DEST===d && d.nb && d.nb.city) n.push(d.nb.city);
    var u = {}; n.map(gNorm).forEach(function(x){ if(x.length > 1) u[x] = 1; });
    if(cc) ln[gNorm(cc)] = 1;
    return {n:Object.keys(u), cc:cc, land:ln};
  });
}
function gTxt(v){ if(Array.isArray(v)){ var h = v.filter(function(x){ return x && /^de/i.test(x.language||""); })[0] || v.filter(function(x){ return x && /^en/i.test(x.language||""); })[0] || v[0]; return h ? h.text : ""; } return v; }
/* ein System prüfen: Feeds aus gbfs.json (1.x/2.x je Sprache, 3.x direkt), nur Fahrräder, Stationen nahe am Ziel */
function gbfsProbe(row, d, i){
  return cbJSON(row[3]).then(function(j){
    var dd = (j && j.data) || {}, lg = dd.feeds ? null : dd.de || dd.en || dd[Object.keys(dd)[0]] || {}, u = {};
    ((lg ? lg.feeds : dd.feeds) || []).forEach(function(f){ if(f && f.name && f.url) u[f.name] = f.url; });
    var ff = u.free_bike_status || u.vehicle_status || "", hasSt = !!(u.station_information && u.station_status);
    if(!hasSt && !(ff && u.vehicle_types)) return null; // frei stehende Fahrzeuge nur mit Fahrzeugtypen (sonst wären es auch Roller)
    var pv = u.vehicle_types ? cbJSON(u.vehicle_types).then(function(v){ return (v && v.data && v.data.vehicle_types) || null; }, function(){ return null; }) : Promise.resolve(null);
    return Promise.all([hasSt ? cbJSON(u.station_information) : null, pv]).then(function(r){
      var vt = r[1]; if(vt && vt.length && !vt.some(function(v){ return /bicycle/.test(v.form_factor||""); })) return null;
      var bt = (vt||[]).filter(function(v){ return /bicycle/.test(v.form_factor||""); }), et = bt.filter(function(v){ return v.propulsion_type && v.propulsion_type!=="human"; });
      var s = ((r[0] && r[0].data && r[0].data.stations) || []).filter(function(x){ return x && x.lat && x.lon && dist({la:+x.lat, lo:+x.lon}, d) < d.r + 4000; })
        .map(function(x){ return [i+"~"+String(x.station_id), String(gTxt(x.name)||"Station").slice(0, 60), +(+x.lat).toFixed(6), +(+x.lon).toFixed(6), x.capacity||0]; });
      var sys = {n:row[1].replace(/\s+(Bike ?Share|Bikeshare)$/i, "").replace(/\s+(Berlin|Germany|Deutschland)$/i, "") || "Leihrad", by:row[1], web:row[4], stat:s.length >= 3 ? u.station_status : "",
        ff:ff && bt.length ? ff : "", bt:bt.map(function(v){ return String(v.vehicle_type_id); }), et:et.map(function(v){ return String(v.vehicle_type_id); })};
      if(!sys.ff) return s.length >= 3 ? {sys:sys, s:s} : null;
      // frei stehende Räder: gibt es rund ums Ziel welche?
      return cbJSON(sys.ff).then(function(fj){ var n = cbFreeOf(fj, sys, d).length; if(n < 3) sys.ff = ""; return sys.ff || s.length >= 3 ? {sys:sys, s:s.length >= 3 ? s : []} : null; },
        function(){ sys.ff = ""; return s.length >= 3 ? {sys:sys, s:s} : null; });
    });
  });
}
/* frei abgestellte Fahrräder und E-Bikes eines Systems (GBFS 2.x free_bike_status, 3.x vehicle_status), nur rund ums Ziel */
function cbFreeOf(j, sy, d){
  var bt = {}, et = {}; (sy.bt||[]).forEach(function(x){ bt[x] = 1; }); (sy.et||[]).forEach(function(x){ et[x] = 1; });
  return ((j && j.data && (j.data.bikes || j.data.vehicles)) || []).filter(function(v){
    return v && v.lat && v.lon && !v.is_reserved && !v.is_disabled && !v.station_id && bt[String(v.vehicle_type_id)] && (!d || dist({la:+v.lat, lo:+v.lon}, d) < d.r + 4000); }).slice(0, 3000);
}
function gbfsDiscover(d){
  return Promise.all([gbfsCat(), gbfsPlace(d)]).then(function(r){
    var pl = r[1], pad = function(x){ return " "+x+" "; };
    var cands = r[0].s.filter(function(c){ if(pl.cc && c[0]!==pl.cc) return false; if(GBFS_NO.test(c[1]) || /citibikenyc|gbfs\.lyft\.com\/gbfs\/[\d.]+\/bkn\//.test(c[3])) return false;
      var lc = gNorm(c[2].split(",")[0]), nm = pad(gNorm(c[1])); return pl.n.some(function(x){ return x===lc || nm.indexOf(pad(x)) > -1; }); }).slice(0, 12);
    // landesweite Anbieter (z. B. Call a Bike: „Germany“) zusätzlich, höchstens vier
    cands = cands.concat(r[0].s.filter(function(c){ return pl.cc && c[0]===pl.cc && pl.land[gNorm(c[2])] && !GBFS_NO.test(c[1]) && cands.indexOf(c) < 0; }).slice(0, 4));
    var soft = false;
    return Promise.all(cands.map(function(c, i){ return gbfsProbe(c, d, i).catch(function(){ soft = true; return null; }); })).then(function(rs){
      var sys = [], st = [], seen = {}, cell = function(s){ return Math.round(s[2]*2000)+","+Math.round(s[3]*1500); };
      rs.filter(Boolean).sort(function(a, b){ return b.s.length - a.s.length; }).forEach(function(x){
        if(sys.length >= 4 || x.s.filter(function(s){ return seen[cell(s)]; }).length > x.s.length/2) return; // dasselbe Netz doppelt im Katalog
        var k = sys.length; sys.push(x.sys);
        x.s.slice(0, 4000 - st.length).forEach(function(s){ seen[cell(s)] = 1; st.push([k+s[0].slice(s[0].indexOf("~")), s[1], s[2], s[3], s[4], k]); });
      });
      return {at:Date.now(), sys:sys, s:st, soft:soft && !sys.length};
    });
  });
}
function gbfsFind(d){
  if(CB.finding===d.k || (CB.findErr && CB.findErr.k===d.k && Date.now() - CB.findErr.at < 60000)) return;
  CB.finding = d.k;
  destGet(d.k+":gbfs2").then(function(c){
    if(c && Date.now() - c.at < (c.sys.length ? 7 : c.soft ? 1 : 14)*864e5) return c;
    if(!navigator.onLine) return c;
    return gbfsDiscover(d).then(function(v){ destPut(d.k+":gbfs2", v); return v; }, function(){ return c; });
  }).then(function(v){
    CB.finding = ""; if(DEST!==d) return;
    if(!v){ CB.findErr = {k:d.k, at:Date.now()}; CB.dk = d.k; CB.sys = []; LMNAME.bike = cbName(); applyLayers(); cbApply(); return; }
    CB.findErr = null; CB.dk = d.k; CB.sys = v.sys; cbInfoSet(v.s, v.at); CB.statAt = 0; LMNAME.bike = cbName();
    applyLayers(); cbApply(); if(CB.sys.length) cbLoad(true);
  });
}
function cbGeo(){ return {type:"FeatureCollection", features:CB.st.map(function(s){ return {type:"Feature", properties:{id:s.id, b:s.known ? s.b + s.e : -1, ok:s.ok ? 1 : 0, f:s.ff ? 1 : 0}, geometry:{type:"Point", coordinates:[s.lo, s.la]}}; })}; }
function cbApply(){
  if(mapReady && map.getSource("cb")) map.getSource("cb").setData(cbGeo());
  if(sel && sel.indexOf("cb:")===0) renderCard();
  renderSheetSoon(); scheduleOverlay();
}
function cbAddLayer(){
  if(map.getSource("cb")) return;
  map.addSource("cb", {type:"geojson", data:cbGeo()});
  map.addLayer({id:"cb", type:"circle", source:"cb", minzoom:12, layout:{visibility:layers.bike ? "visible" : "none"}, paint:{
    // eine Farbe für alle Stationen, die Verfügbarkeit zeigt nur der Ring: grün = genug Räder, orange = 1–2, grau = leer/außer Betrieb, weiß = noch unbekannt
    // frei stehende Räder (f = 1) kleiner, ohne Ring
    "circle-radius":["interpolate",["linear"],["zoom"],12,["case",["==",["get","f"],1],1.2,1.8],14,["case",["==",["get","f"],1],2.2,3.2],16,["case",["==",["get","f"],1],3.4,5]],
    "circle-color":CBCOL,
    "circle-stroke-color":["case",["==",["get","f"],1],"#ffffff",["==",["get","ok"],0],"#8E8E93",["<",["get","b"],0],"#ffffff",["==",["get","b"],0],"#8E8E93",["<",["get","b"],3],"#FF9F0A","#34C759"],
    "circle-stroke-width":["interpolate",["linear"],["zoom"],12,.8,14,1.4,16,2], "circle-opacity":.85}}, LBLB); // dezent und unter der Kartenschrift (Ferdinand 30.10.)
}
function cbNeeded(){ if(layers.bike) return true; if(!cur || isRO()) return false; return dayLegs(cur).some(function(p){ return legMode(p[0], p[1])==="bike"; }); }
setInterval(function(){ if(document.visibilityState==="visible" && cbNeeded()) cbLoad(); }, 30000);
/* Rad holen bei a, abgeben bei b; ein frei stehendes Rad wird direkt am Ziel abgestellt (im Geschäftsgebiet des Anbieters) */
function cbPair(a, b, maxD){
  var s1 = cbNear(a, "bike", maxD), s2 = s1 && s1.s.ff ? {s:{la:b.la, lo:b.lo, n:b.n || "Ziel", drop:true, known:true, b:0, e:0, d:-1, ok:true}, d:0} : cbNear(b, "dock", maxD);
  return {s1:s1, s2:s2};
}
function cbNear(p, need, maxD){
  var best = null, bd = 1e9;
  CB.st.forEach(function(s){ if(!s.ok || (s.known && need==="bike" && s.b + s.e < 1) || (need==="dock" && (s.ff || (s.known && s.d===0)))) return; var d = dist(p, s); if(d < bd){ bd = d; best = s; } });
  return best && bd <= maxD ? {s:best, d:bd} : null;
}
/* Fahrradweg zwischen zwei Stationen über OSRM (Fahrrad-Profil), über die gesetzten Wegpunkte der Etappe.
   Solange der Weg nicht berechnet ist, wird keine Luftlinie gezeichnet. */
var OSRMB = "https://routing.openstreetmap.de/routed-bike/", BIKEC = {};
/* Auto: Weg und Fahrzeit (ohne Verkehr) über OSRM, mit Wegpunkten; Ergebnis je Strecke gemerkt */
var OSRMC = "https://routing.openstreetmap.de/routed-car/", CARC = {};
/* Routenoptionen Auto: Mautstraßen ODER Autobahnen meiden (der Routendienst kann nur eins davon je Anfrage ausschließen) */
var CARAV = [["", "Nichts"], ["toll", "Mautstraßen"], ["motorway", "Autobahnen"]];
function carAvoid(b){ var v = b ? legOptOf(b).av : ""; return v==="toll" || v==="motorway" ? v : ""; }
function carPath(a, b, v){
  v = viaAhead(a, b, v || []); var ex = carAvoid(b), k = bikeKey(a, b, v)+(ex ? "|"+ex : ""), c = CARC[k];
  if(c && c.p) return c;
  if(c && c.pend) return null;
  if(c && c.fail && Date.now() - c.fail < Math.min(60000, 8000 * (c.n || 1))) return null;
  var n = (c && c.n || 0) + 1; CARC[k] = {pend:1, n:n};
  var pts = [a].concat(v.map(function(q){ return {la:q[0], lo:q[1]}; }), [b]);
  var retry = function(){ CARC[k] = {fail:Date.now(), n:n}; setTimeout(function(){ scheduleOverlay(); renderSheetSoon(); }, Math.min(60000, 8000*n) + 50); };
  fetch(OSRMC+"route/v1/driving/"+pts.map(function(q){ return (+q.lo).toFixed(6)+","+(+q.la).toFixed(6); }).join(";")+"?overview=full&geometries=geojson&continue_straight=false"+(ex ? "&exclude="+ex : ""))
    .then(function(r){ return r.ok ? r.json() : null; }).then(function(j){ var rt = j && j.routes && j.routes[0];
      if(!rt || !rt.geometry || !(rt.geometry.coordinates||[]).length){ retry(); return; }
      var gp = rt.geometry.coordinates.map(function(q){ return {la:q[1], lo:q[0]}; }), d = rt.distance + dist(a, gp[0]) + dist(gp[gp.length-1], b);
      CARC[k] = {p:[a].concat(gp, [b]), d:d, secs:(rt.duration || d/8) + (dist(a, gp[0]) + dist(gp[gp.length-1], b))/WALK}; scheduleOverlay(); renderSheetSoon(); })
    .catch(retry);
  return null;
}
function carEst(a, b, v){ var q0 = a, d = 0; (v||[]).forEach(function(q){ var z = {la:q[0], lo:q[1]}; d += dist(q0, z); q0 = z; }); d = (d + dist(q0, b)) * 1.35; return {d:d, secs:d/7}; }
function bikeKey(a, b, v){ return [a].concat((v||[]).map(function(q){ return {la:q[0], lo:q[1]}; }), [b]).map(function(q){ return (+q.la).toFixed(5)+","+(+q.lo).toFixed(5); }).join(">"); }
function bikePath(a, b, v){
  v = v || []; var k = bikeKey(a, b, v), c = BIKEC[k];
  if(c && c.p) return c;
  if(c && c.pend) return null;
  if(c && c.fail && Date.now() - c.fail < Math.min(60000, 8000 * (c.n || 1))) return null;
  var n = (c && c.n || 0) + 1; BIKEC[k] = {pend:1, n:n};
  var pts = [a].concat(v.map(function(q){ return {la:q[0], lo:q[1]}; }), [b]);
  fetch(OSRMB+"route/v1/driving/"+pts.map(function(q){ return (+q.lo).toFixed(6)+","+(+q.la).toFixed(6); }).join(";")+"?overview=full&geometries=geojson&continue_straight=false")
    .then(function(r){ return r.ok ? r.json() : null; }).then(function(j){ var rt = j && j.routes && j.routes[0];
      if(!rt || !rt.geometry || !(rt.geometry.coordinates||[]).length){ BIKEC[k] = {fail:Date.now(), n:n}; setTimeout(function(){ scheduleOverlay(); renderSheetSoon(); }, Math.min(60000, 8000*n) + 50); return; }
      var gp = rt.geometry.coordinates.map(function(q){ return {la:q[1], lo:q[0]}; });
      BIKEC[k] = {p:[a].concat(gp, [b]), d:rt.distance + dist(a, gp[0]) + dist(gp[gp.length-1], b)}; scheduleOverlay(); renderSheetSoon(); })
    .catch(function(){ BIKEC[k] = {fail:Date.now(), n:n}; setTimeout(function(){ scheduleOverlay(); renderSheetSoon(); }, Math.min(60000, 8000*n) + 50); });
  return null;
}
function bikeRoute(a, b){
  if(cbState()==="nosys") return {none:true, nosys:true};
  if(!CB.st.length){ cbLoad(); return {wait:true}; }
  var pr = cbPair(a, b, 900), s1 = pr.s1, s2 = pr.s2;
  if(!s1 || !s2 || s1.s===s2.s) return {none:true, s1:s1, s2:s2};
  var vv = legVia(a, b), bp = bikePath(s1.s, s2.s, vv), est = 0, q0 = s1.s;
  vv.forEach(function(q){ var z = {la:q[0], lo:q[1]}; est += dist(q0, z); q0 = z; }); est = (est + dist(q0, s2.s)) * 1.3;
  var rideD = bp ? bp.d : est;
  return {s1:s1, s2:s2, rideD:rideD, exact:!!bp, path:bp ? bp.p : null, via:vv.length, secs:s1.d/WALK + 90 + rideD/BIKE + 60 + s2.d/WALK};
}
/* ---------- Navigation in der App: Weg vom eigenen Standort zum Ziel mit Abbiegehinweisen ----------
   Zu Fuß und Citi Bike mit Abbiegehinweisen (OSRM), U-Bahn & Bus mit Ein-/Aussteigen. Die Karte folgt dem Standort,
   der Weg wird bei Abweichung neu berechnet. Ausblenden lässt nur eine kleine Leiste stehen. */
var NAV = null, navWake = null, navDragHooked = false, NAVCOL = "#467B95";   // Weg in Akzentblau (Design A „Glas-Kapsel“, 10.12.2026)
var NAVMOD = {left:"links", right:"rechts", "slight left":"leicht links", "slight right":"leicht rechts", "sharp left":"scharf links", "sharp right":"scharf rechts", straight:"geradeaus", uturn:"wenden"};
var NAVANG = {straight:0, "slight right":40, right:90, "sharp right":135, uturn:180, "sharp left":-135, left:-90, "slight left":-40};
function navArrow(deg){ return "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\" style=\"transform:rotate("+deg+"deg)\"><path d=\"M12 20V5M6 11l6-6 6 6\"/></svg>"; }
var NAVFLAG = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 21V4h11l-2 4 2 4H5\"/></svg>";
function navText(m, name){
  var ty = m.type, md = NAVMOD[m.modifier] || "", on = name ? " auf "+name : "";
  if(ty==="depart") return name ? "Los auf "+name : "Losgehen";
  if(ty==="arrive") return "Ziel erreicht";
  if(ty==="roundabout" || ty==="rotary") return "Im Kreisverkehr die "+(m.exit || 1)+". Ausfahrt"+(name ? " auf "+name : "");
  if(ty==="fork") return "An der Gabelung "+(md || "weiter")+" halten"+on;
  if(ty==="end of road") return "Am Ende der Straße "+(md || "abbiegen")+(md && md!=="wenden" ? " abbiegen" : "")+on;
  if(ty==="new name" || (ty==="continue" && (!md || md==="geradeaus"))) return name ? "Weiter auf "+name : "Geradeaus weiter";
  if(md==="wenden") return "Wenden"+on;
  if(md==="geradeaus") return "Geradeaus"+on;
  return md ? md.charAt(0).toUpperCase()+md.slice(1)+" abbiegen"+on : "Weiter"+on;
}
function navOsrm(base, pts, ex){
  return fetch(base+"route/v1/driving/"+pts.map(function(q){ return (+q.lo).toFixed(6)+","+(+q.la).toFixed(6); }).join(";")+"?overview=full&geometries=geojson&steps=true&continue_straight=false"+(ex ? "&exclude="+ex : ""))
    .then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); }).then(function(j){
      var rt = j && j.routes && j.routes[0]; if(!rt) throw new Error("kein Weg");
      var coords = rt.geometry.coordinates.map(function(q){ return {la:q[1], lo:q[0]}; }), steps = [];
      (rt.legs||[]).forEach(function(lg){ (lg.steps||[]).forEach(function(st){ var m = st.maneuver || {}; if(!m.location) return;
        steps.push({at:{la:m.location[1], lo:m.location[0]}, text:navText(m, st.name), ic:m.type==="arrive" ? NAVFLAG : navArrow(m.type==="depart" ? 0 : (NAVANG[m.modifier] || 0)), arrive:m.type==="arrive", dep:m.type==="depart", turn:m.type!=="depart" && m.type!=="arrive"}); }); });
      return {coords:coords, steps:steps, d:rt.distance, secs:rt.duration};
    });
}
/* Valhalla (Stufe 5, Ferdinand 10.12.2026 „Wenige, wichtige Optionen“): Wege zu Fuß, mit dem Rad und dem Auto kommen von der
   FOSSGIS-Instanz (wie auf openstreetmap.org) – mit Wegoptionen, bis zu 2 Alternativen und fertigen deutschen Ansagetexten.
   Antwortet sie nicht (Zeitgrenze 7 s, Fehler), übernimmt wie bisher OSRM; nach einem Ausfall wird 5 Min. gar nicht mehr gefragt.
   Regeln des Betreibers: höchstens 1 Anfrage je Sekunde, keine Dauerlast – deshalb nie mehrere Anfragen gleichzeitig. */
var VALH = "https://valhalla1.openstreetmap.de/", VALOFF = 0;
var VALMOD = {9:"slight right", 10:"right", 11:"sharp right", 12:"uturn", 13:"uturn", 14:"sharp left", 15:"left", 16:"slight left", 18:"slight right", 19:"slight left", 20:"slight right", 21:"slight left", 23:"slight right", 24:"slight left", 37:"slight right", 38:"slight left"};
var VALTXT = {28:"Auf die Fähre", 29:"Fähre verlassen", 39:"Aufzug nehmen", 40:"Treppe nehmen", 41:"Rolltreppe nehmen"};
function navOpt(){ try { return JSON.parse(lsGet("rp-navopt") || "{}") || {}; } catch(e){ return {}; } }
function navOptSet(k, v){ var o = navOpt(); if(v) o[k] = 1; else delete o[k]; lsSet("rp-navopt", JSON.stringify(o)); }
var NAVOPTS = {walk:[["ws", "Treppen meiden"], ["wh", "Weniger Steigung"]], bike:[["bq", "Ruhige Straßen"], ["bh", "Weniger Steigung"]]};
function valCost(mode, ex){ var o = navOpt(), c = {};
  if(mode==="car"){ if(ex==="toll") c.use_tolls = 0; if(ex==="motorway") c.use_highways = 0; return {costing:"auto", costing_options:{auto:c}}; }
  if(mode==="bike"){ c.bicycle_type = "city"; if(o.bq){ c.use_roads = 0; c.use_living_streets = 1; } if(o.bh) c.use_hills = 0; return {costing:"bicycle", costing_options:{bicycle:c}}; }
  if(o.ws) c.step_penalty = 600; if(o.wh) c.use_hills = 0; return {costing:"pedestrian", costing_options:{pedestrian:c}}; }
// Linie in Googles Kurzform mit 6 Nachkommastellen
function valPoly(str){ var i = 0, la = 0, lo = 0, out = [], n = str.length;
  while(i < n){ for(var k = 0; k < 2; k++){ var sh = 0, res = 0, b; do { b = str.charCodeAt(i++) - 63; res |= (b & 31) << sh; sh += 5; } while(b >= 32 && i < n); var d = (res & 1) ? ~(res >> 1) : (res >> 1); if(k) lo += d; else la += d; }
    out.push({la:la/1e6, lo:lo/1e6}); }
  return out; }
function valTrip(trip){
  var coords = [], steps = [];
  (trip.legs || []).forEach(function(lg){ var o = coords.length, sh = valPoly(lg.shape || ""); sh.forEach(function(q){ coords.push(q); });
    (lg.maneuvers || []).forEach(function(m){ var ty = m.type, at = sh[m.begin_shape_index]; if(!at || ty===27) return;
      var dep = ty >= 1 && ty <= 3, arr = ty >= 4 && ty <= 6, nm = (m.street_names || [])[0] || "", md = VALMOD[ty];
      var tx = dep ? navText({type:"depart"}, nm) : arr ? "Ziel erreicht" : VALTXT[ty] ? VALTXT[ty] : ty===26 ? navText({type:"roundabout", exit:m.roundabout_exit_count}, "") : md ? navText({type:"turn", modifier:md}, nm) : navText({type:"new name"}, nm);
      steps.push({at:at, text:tx, ic:arr ? NAVFLAG : navArrow(dep ? 0 : (NAVANG[md] || 0)), arrive:arr, dep:dep, turn:!dep && !arr && !!md,
        vpre:String(m.verbal_transition_alert_instruction || "").slice(0, 200), vnow:String(m.verbal_pre_transition_instruction || "").slice(0, 300)}); }); });
  // mehrere Teilstücke (Zwischenziele): nur das letzte „Ziel erreicht“ zählt
  var last = -1; steps.forEach(function(st, i){ if(st.arrive) last = i; }); steps = steps.filter(function(st, i){ return !st.arrive || i===last; });
  var sm = trip.summary || {};
  return {coords:coords, steps:steps, d:(+sm.length || 0)*1000, secs:+sm.time || 0, val:true, toll:!!sm.has_toll, hwy:!!sm.has_highway};
}
function navVal(mode, pts, ex, alts){
  if(Date.now() < VALOFF) return Promise.reject(new Error("pause"));
  var q = valCost(mode, ex); q.language = "de-DE"; q.units = "kilometers";
  q.locations = pts.map(function(p, i){ return {lat:+(+p.la).toFixed(6), lon:+(+p.lo).toFixed(6), type:i===0 || i===pts.length - 1 ? "break" : "through"}; });
  if(alts && pts.length===2) q.alternates = alts;
  var ac = window.AbortController ? new AbortController() : null, tm = setTimeout(function(){ if(ac) ac.abort(); }, 7000), soft = false;
  return fetch(VALH+"route?json="+encodeURIComponent(JSON.stringify(q)), ac ? {signal:ac.signal} : {}).then(function(r){ clearTimeout(tm); if(r.status===400) soft = true; if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); })
    .then(function(j){ var L = [j && j.trip].concat(((j && j.alternates) || []).map(function(a){ return a && a.trip; })).filter(Boolean).map(valTrip).filter(function(r){ return r.coords.length > 1 && r.secs > 0; });
      if(!L.length) throw new Error("kein Weg"); return L.slice(0, 3); })
    .catch(function(e){ clearTimeout(tm); if(!soft) VALOFF = Date.now() + 300000; throw e; });
}
// Liste der Wege (bester zuerst): Valhalla, sonst wie bisher OSRM
function navRoutes(mode, pts, ex, alts){
  return navVal(mode, pts, ex, alts).catch(function(){ return navOsrm(mode==="car" ? OSRMC : mode==="bike" ? OSRMB : OSRMF, pts, mode==="car" ? ex : "").then(function(r){ return [r]; }); });
}
function navTransit1(from, p, mode){ var k = todayKey(); if(mode==="ferry"){ var f = ferryAlts(from, p, k); if(f && f.length) return f[0]; } return transit(from, p, k); }
/* ÖPNV mit Wegpunkten (Fehler 10.12.2026: die Führung fuhr direkt zum Ziel): wie im Tagesplan (legAlts) je Abschnitt
   Standort → Wegpunkt 1 → … → Ziel eine eigene Verbindung; Fußwege zu einem Wegpunkt enden dort (l.pt, l.wp). */
function navTransit(from, p, mode, vv){
  if(!vv || !vv.length) return navTransit1(from, p, mode);
  var pts = [from].concat(vv, [p]), legs = [], secs = 0, d = 0, any = false, load = false;
  for(var si = 0; si < pts.length - 1; si++){
    var r = navTransit1(pts[si], pts[si+1], mode), last = si===pts.length - 2;
    if(r.load) load = true;
    var L = r.walk || !r.legs || !r.legs.length ? [{t:"walk", secs:r.secs, d:r.d, to:"Ziel"}] : r.legs;
    L.forEach(function(l){ var c = {}; for(var x in l) c[x] = l[x];
      if(c.t==="walk" && c.to==="Ziel" && !last){ c.to = "Wegpunkt "+(si+1); c.wp = si + 1; c.pt = pts[si+1]; delete c.st; }
      legs.push(c); });
    secs += r.secs || 0; d += r.walk ? (r.d || 0) : 0; if(!r.walk) any = true;
  }
  if(!any) return {walk:true, secs:secs, d:d, legs:[{t:"walk", secs:secs, d:d, to:"Ziel"}], load:load};
  return {walk:false, secs:secs, d:dist(from, p), legs:legs, via:true};
}
function navLegVia(p){ var hit = null; if(cur) dayLegs(cur).forEach(function(lg){ if(lg[1]===p) hit = lg; }); return hit ? viaAhead(me ? {la:me.la, lo:me.lo, id:"me"} : hit[0], hit[1], legVia(hit[0], hit[1])) : []; }
function navBuild(){
  var N = NAV; if(!N || !me) return;
  var p = N.tgt, mode = N.mode, from = {la:me.la, lo:me.lo}, vv = navLegVia(N.pref || p).map(function(q){ return {la:q[0], lo:q[1]}; }).concat((N.vias || []).map(function(q){ return {la:q.la, lo:q.lo}; })), jobs;
  N.busy = true; N.err = ""; navRender();
  if(mode==="bike"){
    if(cbState()==="nosys"){ N.busy = false; N.err = "Hier ist kein Leihrad-System mit Live-Daten bekannt – nimm „Zu Fuß“."; navRender(); return; }
    if(!CB.st.length){ cbLoad(true); N.busy = false; N.err = esc(cbName())+"-Stationen werden geladen …"; navRender(); setTimeout(function(){ if(NAV===N) navBuild(); }, 2500); return; }
    var pr = cbPair(from, p, 1200), s1 = pr.s1, s2 = pr.s2;
    if(!s1 || !s2 || s1.s===s2.s){ N.busy = false; N.err = "Keine passende "+esc(cbName())+"-Station in der Nähe – nimm „Zu Fuß“."; navRender(); return; }
    jobs = [navOsrm(OSRMF, [from, s1.s]).then(function(r){ r.kind = "walk"; r.steps = r.steps.filter(function(x){ return !x.arrive; }); r.steps.push({at:s1.s, text:"Rad an „"+s1.s.n+"“ ausleihen", sub:cbAvail(s1.s), ic:LMBIKE}); return r; }),
            navRoutes("bike", [s1.s].concat(vv, [s2.s]), "", 0).then(function(L){ var r = L[0]; r.kind = "bike"; r.steps = r.steps.filter(function(x){ return !x.arrive && x.text.indexOf("Los")!==0; }); r.steps.push({at:s2.s, text:"Rad an „"+s2.s.n+"“ abgeben", sub:cbAvail(s2.s), ic:LMBIKE}); return r; }),
            navOsrm(OSRMF, [s2.s, p]).then(function(r){ r.kind = "walk"; r.steps = r.steps.filter(function(x){ return x.text.indexOf("Los")!==0; }); return r; })];
  } else if((mode==="oepnv" || mode==="ferry") && !navTransit(from, p, mode, vv).walk){
    var tr = navTransit(from, p, mode, vv), at = from; jobs = [];
    tr.legs.forEach(function(l, i){
      if(l.t==="walk"){ var to = l.pt ? l.pt : l.to==="Ziel" ? p : stLL(l.st), a0 = at; jobs.push(navOsrm(OSRMF, [a0, to]).then(function(r){ r.kind = "walk"; if(i) r.steps = r.steps.filter(function(x){ return x.text.indexOf("Los")!==0; }); if(l.to!=="Ziel") r.steps = r.steps.filter(function(x){ return !x.arrive; }); if(l.wp) r.steps.push({at:to, text:"Über Wegpunkt "+l.wp, ic:VIAICO}); return r; })); at = to; }
      else if(l.t==="xfer"){ var tx = stLL(l.to); jobs.push(Promise.resolve({kind:"walk", coords:[at, tx], d:dist(at, tx), secs:l.secs||60, steps:[{at:at, text:"Umsteigen in "+NET.s[l.to][0], ic:LMWALK}]})); at = tx; }
      else if(l.t==="ride"){ var rp0 = ridePath(l), n = l.stops.length - 1, rc = NET.r[l.r][1], rs = l.alt || [l.r];
        var ri = {lines:rs, hd:l.hd||"", from:NET.s[l.from][0], to:NET.s[l.to][0], n:n, bus:isBus(l.r) || isFerry(l.r)};
        jobs.push(Promise.resolve({kind:"ride", col:rc, ride:ri, coords:rp0, d:0, secs:l.secs, steps:[{at:stLL(l.from), text:rs.map(lineName).join("/")+" Richtung "+(l.hd||""), lines:rs, dir:l.hd ? "Richtung "+l.hd : "", sub:"Einsteigen an "+NET.s[l.from][0]+" · "+n+(n===1 ? " Station" : " Stationen")+" bis "+NET.s[l.to][0], ic:LMSUB, ride:true}, {at:stLL(l.to), text:"Aussteigen: "+NET.s[l.to][0], ic:LMSUB}]}));
        at = stLL(l.to); }
    });
  } else {
    var pre = N.pre && !vv.length && dist(from, N.pre.coords[0]) < 60 ? N.pre : null; N.pre = null;
    jobs = [(pre ? Promise.resolve([pre]) : navRoutes(mode==="car" ? "car" : "walk", [from].concat(vv, [p]), mode==="car" ? carAvoid(N.pref || p) : "", 0)).then(function(L){ var r = L[0]; r.kind = mode==="car" ? "car" : "walk"; return r; })];
  }
  Promise.all(jobs).then(function(segs){
    if(NAV!==N) return;
    var pts = [], steps = [], segInfo = [], secs = 0;
    segs.forEach(function(sg){ var o = pts.length; sg.coords.forEach(function(q){ pts.push(q); }); segInfo.push({o:o, n:sg.coords.length, kind:sg.kind, col:sg.col, ride:sg.ride}); secs += sg.secs || 0;
      sg.steps.forEach(function(st){ var bi = o, bd = 1e9; for(var i = o; i < o + sg.coords.length; i++){ var d = dist(pts[i], st.at); if(d < bd){ bd = d; bi = i; } } st.i = bi; steps.push(st); }); });
    var cum = [0]; for(var i = 1; i < pts.length; i++) cum.push(cum[i-1] + dist(pts[i-1], pts[i]));
    N.pts = pts; N.cum = cum; N.steps = steps; N.segs = segInfo; N.secs = secs; N.total = cum[cum.length-1] || 1; N.pi = 0; N.off = 0; N.rt = Date.now(); N.busy = false;
    navNearFind(); navProgress(); navRender(); scheduleOverlay();
    if(N.first){ N.first = false; fitPoints(pts.concat([p]), 1); setTimeout(function(){ if(NAV===N && N.follow) navFollow(true); }, 1600); }
  }, function(e){ if(NAV!==N) return; N.busy = false; N.err = (navigator.onLine===false ? "Keine Internetverbindung" : "Weg konnte nicht berechnet werden")+". Neuer Versuch …"; navRender(); setTimeout(function(){ if(NAV===N) navBuild(); }, 8000); });
}
/* Navigation zu beliebigen Zielen (U-Bahn-Station, Citi-Bike-Station, Ort aus der Karte, Hotel): Menü mit Verkehrsmitteln */
var NAVPICK = null;
function navPick(tg, btn, ext){ navPreview(tg, null, null, ext); }
/* Vorschau vor dem Start (Ferdinand 10.12.2026, Frage 2 „Vorschau mit Los“): Bereich von unten mit Ziel, Umschalter der Verkehrsmittel
   samt Dauer, Weg auf der Karte und „Los“. Ersetzt das Menü am Knopf. Der Tipp auf „Los“ zählt am iPhone als Erlaubnis für den Kompass. */
var NAVPV = null;
function navPvModes(ext){ var m = ["walk"]; if(ext!=="nosub") m.push("oepnv"); if(cbState()!=="nosys") m.push("bike"); m.push("car"); if(ext!=="nosub") m.push("ferry"); return m; }
function navPvEst(m){
  var V = NAVPV, p = V.tgt; if(!me) return null; var a = {la:me.la, lo:me.lo};
  try {
    if(m==="walk"){ var w = V.rt.walk, d = w ? w.d : dist(a, p)*1.25; return {secs:w ? w.secs : d/1.33, d:d, ca:!w}; }
    if(m==="car"){ var c = V.rt.car || carEst(a, p, []); return {secs:c.secs, d:c.d, ca:!V.rt.car}; }
    if(m==="bike"){ var b = bikeRoute(a, p); return b && b.secs && !b.wait && !b.nosys && !b.none ? {secs:b.secs} : null; }
    if(m==="oepnv"){ var t = navTransit(a, p, "oepnv", navPvVia(V)); return t && !t.load && !t.none && !t.err && !t.walk && t.secs ? {secs:t.secs} : null; }
    if(m==="ferry"){ var f = ferryAlts(a, p, todayKey()); return f && f.length ? {secs:f[0].secs} : null; }
  } catch(e){}
  return null;
}
function navPvHtml(){
  var V = NAVPV, p = V.tgt, ms = navPvModes(V.ext), k = p.id && P(p.id) ? dayOf(p.id) : "", no = k ? stopNo(p.id, k) : 0;
  var ico = {walk:LMWALK, oepnv:LMSUB, bike:LMBIKE, car:LMCAR, ferry:LMFERRY}, nm = {walk:"Zu Fuß", oepnv:"ÖPNV", bike:"Fahrrad", car:"Auto", ferry:"Fähre"};
  var seg = "<div class=\"npv-seg\" role=\"radiogroup\" aria-label=\"Verkehrsmittel\">"+ms.map(function(m){ var e = navPvEst(m);
    return "<button type=\"button\" role=\"radio\" class=\"fg-keep\" data-act=\"navpvm\" data-mode=\""+m+"\" aria-checked=\""+(V.mode===m)+"\" aria-label=\""+nm[m]+"\">"+ico[m]+"<em>"+(e ? navMins(e.secs)+" Min." : nm[m])+"</em></button>"; }).join("")+"</div>";
  var hm = function(secs){ return navHm(Date.now() + secs*1000); };
  var e = navPvEst(V.mode);
  var sub = !me ? "Standort wird bestimmt …" : V.mode==="bike" ? (cbName()!=="Leihrad" ? esc(cbName())+" · " : "")+(e ? navMins(e.secs)+" Min. · " : "")+"Station holen, fahren, abgeben"
    : e ? (e.ca ? "ca. " : "")+navMins(e.secs)+" Min."+(e.d ? " · "+fmtDist(e.d) : "")+" · Ankunft "+hm(e.secs)+(V.mode==="car" ? " · ohne Verkehr" : "")
    : V.mode==="oepnv" ? "Verbindung wird beim Start gesucht" : V.mode==="ferry" ? "NYC Ferry, Staten Island Ferry …" : "";
  // bis zu 3 Wege zur Wahl (zu Fuß, Auto); sonst eine Zeile zum gewählten Verkehrsmittel
  var A = V.alts[V.mode] || [], si = V.sel[V.mode] || 0, rows;
  if(A.length > 1) rows = A.map(function(r, i){ var mk = i===0 ? "Empfohlen" : r.d < A[0].d - 30 ? "Kürzer" : "Alternative";
    return "<button type=\"button\" class=\"npv-row npv-alt fg-keep\" data-act=\"navpva\" data-i=\""+i+"\" data-mode=\""+V.mode+"\" role=\"radio\" aria-checked=\""+(i===si)+"\"><span class=\"ai lmi\">"+ico[V.mode]+"</span><span class=\"cm-t\"><b>"+navMins(r.secs)+" Min. · "+mk+"</b><small>"+fmtDist(r.d)+" · Ankunft "+hm(r.secs)+(V.mode==="car" ? (r.toll ? " · Maut" : "")+" · ohne Verkehr" : "")+"</small></span><i class=\"nsh-c\">"+(i===si ? NAVCHK : "")+"</i></button>"; }).join("");
  else rows = "<div class=\"npv-row\" data-mode=\""+V.mode+"\"><span class=\"ai lmi\">"+ico[V.mode]+"</span><span class=\"cm-t\"><b>"+nm[V.mode]+"</b><small>"+sub+"</small></span></div>";
  // Wegoptionen (zu Fuß, Rad): Kapseln zum An- und Abschalten; nur solange der Routendienst sie kann
  var O = NAVOPTS[V.mode], ov = navOpt(), r0 = V.rt[V.mode], optH = O && !(r0 && !r0.val) && Date.now() >= VALOFF ? "<div class=\"npv-opt\" role=\"group\" aria-label=\"Wegoptionen\">"+O.map(function(x){
    return "<button type=\"button\" class=\"fg-keep\" data-act=\"navpvo\" data-k=\""+x[0]+"\" aria-pressed=\""+!!ov[x[0]]+"\">"+x[1]+"</button>"; }).join("")+"</div>" : "";
  var gm = {walk:"walking", oepnv:"transit", ferry:"transit", bike:"bicycling", car:"driving"}[V.mode];
  var ext = V.ext==="noext" ? "" : "<a class=\"np-ext\" target=\"_blank\" rel=\"noopener\" href=\"https://www.google.com/maps/dir/?api=1&destination="+p.la+","+p.lo+"&travelmode="+gm+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M11 4h5v5M16 4l-7 7M14 11v5H4V6h5\"/></svg><span>In Google Maps öffnen</span></a>";
  return "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"lm-hd\"><button type=\"button\" class=\"lm-x\" data-act=\"lmclose\" aria-label=\"Schließen\">×</button><div class=\"lm-tt\"><b>"+esc(p.n || "Ziel")+"</b><small>"+(no ? "Stopp "+no+" · " : "")+"ab deinem Standort</small></div></div>"+
    seg+"<div class=\"npv-mid\"><div class=\"npv-body\""+(A.length > 1 ? " role=\"radiogroup\" aria-label=\"Wege\"" : "")+">"+rows+"</div>"+optH+"</div>"+ext+
    "<div class=\"npv-ft\"><button type=\"button\" class=\"npv-go\" data-act=\"navlos\">Los</button></div>";
}
function navPreview(tg, mode, pref, ext){
  if(!tg || !hasLoc(tg)) return;
  closeJpMore(); try { closeCatPop(); } catch(e){}
  var ms = navPvModes(ext);
  NAVPV = {tgt:{la:+tg.la, lo:+tg.lo, n:tg.n || "Ziel", id:tg.id || null}, pref:pref || null, ext:ext || "", mode:ms.indexOf(mode) > -1 ? mode : "walk", rt:{}, alts:{}, sel:{}};
  NAVPICK = NAVPV.tgt;
  if(!me && watchId===null && "geolocation" in navigator) startLocate(true);
  jpPopover("navpv", document.body, navPvHtml(), "navpv");
  var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navpv") return;
  M.classList.add("lm-sheet", "npv"); M.setAttribute("role", "dialog"); M.setAttribute("aria-label", "Route zu "+NAVPV.tgt.n);
  navSheetBg(M);
  navPvLoad(); navPvTick();
}
// Fuß- und Fahrweg ab dem Standort holen (Dauer genau statt „ca.“, Linie auf der Karte)
// Wegpunkte der Etappe, zu deren Ziel die Vorschau führt (wie navBuild): die Vorschau zeigt denselben Weg wie die Führung
function navPvVia(V){ var q = V.pref || (V.tgt.id && P(V.tgt.id)) || V.tgt; return navLegVia(q).map(function(x){ return {la:x[0], lo:x[1]}; }); }
function navPvLoad(){
  var V = NAVPV; if(!V || !me || V.ld) return; V.ld = true; var a = {la:me.la, lo:me.lo}, vv = navPvVia(V);
  // nacheinander (Betreiber-Regel: höchstens 1 Anfrage je Sekunde): erst das gewählte Verkehrsmittel, dann das andere
  var L = V.mode==="car" ? ["car", "walk"] : ["walk", "car"];
  var one = function(m){ return navRoutes(m, [a].concat(vv, [V.tgt]), m==="car" ? carAvoid(V.pref || V.tgt) : "", vv.length ? 0 : 2).then(function(R){ if(NAVPV!==V) return; V.alts[m] = R; V.sel[m] = 0; V.rt[m] = R[0]; navPvUpd(); scheduleOverlay(); if(m===V.mode) navPvFit(); }, function(){}); };
  one(L[0]).then(function(){ setTimeout(function(){ if(NAVPV===V) one(L[1]); }, 1100); });
  navPvFit();
}
// Wegoption umgeschaltet: Weg des Verkehrsmittels neu holen (Linie und Zeiten ändern sich, der Bereich bleibt stehen)
function navPvOpt(k){
  var V = NAVPV; if(!V) return; navOptSet(k, !navOpt()[k]); navPvUpd();
  if(V.mode!=="walk" || !me) return; var a = {la:me.la, lo:me.lo}, tk = V.otk = (V.otk || 0) + 1;
  setTimeout(function(){ if(NAVPV!==V || V.otk!==tk) return;
    navRoutes("walk", [a].concat(navPvVia(V), [V.tgt]), "", navPvVia(V).length ? 0 : 2).then(function(R){ if(NAVPV!==V || V.otk!==tk) return; V.alts.walk = R; V.sel.walk = 0; V.rt.walk = R[0]; navPvUpd(); scheduleOverlay(); navPvFit(); }, function(){}); }, 1000);
}
function navPvAlt(i){ var V = NAVPV; if(!V) return; var A = V.alts[V.mode] || []; if(!A[i]) return; V.sel[V.mode] = i; V.rt[V.mode] = A[i]; navPvUpd(); scheduleOverlay(); navPvFit(); }
function navPvFit(){ var V = NAVPV; if(!V || !me || !map) return; var r = V.rt[V.mode]; try { fitPoints((r ? r.coords : [{la:me.la, lo:me.lo}]).concat([V.tgt]), 1); } catch(e){} }
function navPvUpd(){ var M = $("jpMenu"); if(!NAVPV || !M || M.getAttribute("data-kind")!=="navpv") return; var h = navPvHtml(); if(M.__h!==h){ M.__h = h; M.innerHTML = h; } }
function navPvTick(){ var V = NAVPV; setTimeout(function(){ if(NAVPV!==V) return; var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navpv"){ NAVPV = null; scheduleOverlay(); return; } navPvLoad(); navPvUpd(); navPvTick(); }, 1200); }
function navPvN(){ var V = NAVPV, r = V.rt[V.mode]; return {pts:r.coords, segs:[{o:0, n:r.coords.length, kind:V.mode==="car" ? "car" : "walk"}], pi:0, mode:V.mode, tgt:V.tgt, hidden:true, next:null, arrived:false}; }
// Navigation starten ist eine abgeschlossene Aktion: alle Pop-ups, Detail- und Listenansichten schließen, damit die Navigation sichtbar ist
function navClearViews(){
  closeJpMore(); closeMenus(); planPopClose(); if(DCV) dcvClose(); if(zOpen) zClosePop(); pvHide();
  if(jp || !$("jPop").hidden) closeJPop(); closeRecap();
  closeLsPage(); closeChPage(); closeDcPage(); closeGsPage(); closeNtPage(); closeProfile();
}
function navStart(p, mode, pref, pre){
  if(!p || !hasLoc(p)) return;
  navEnd(true); try { navClearViews(); } catch(e){}
  NAV = {tgt:{la:p.la, lo:p.lo, n:p.n, id:p.id || null}, pref:pref || p, mode:mode || "walk", follow:true, hidden:false, first:true, busy:false, err:"", pre:pre || null};
  NAVREST.t = Date.now(); clearInterval(NAVREST.iv); NAVREST.iv = setInterval(navRestTick, 1000);
  RETW = []; closeCatPop(); select(null); if(!desktop.matches) setSheet("min");
  document.body.classList.add("navon"); try { startCompass(); } catch(e){}
  if(!navDragHooked && map){ navDragHooked = true; map.on("dragstart", function(){ if(NAV && NAV.follow){ NAV.follow = false; navRender(); } }); }
  try { if(navigator.wakeLock) navigator.wakeLock.request("screen").then(function(l){ navWake = l; }, function(){}); } catch(e){}
  if(!me){ NAV.err = "Standort wird bestimmt …"; navRender(); startLocate(true); return; }
  navBuild();
}
/* × während der Führung fragt nach (Ferdinand 10.12.2026, Entwurf C): kleiner Bereich von unten, Text mittig, links grau „Weiter“,
   rechts rot „Beenden“, ohne × (eine reine Entscheidung). Am Ziel oder ohne berechneten Weg endet es sofort. */
function navEndAsk(){
  var N = NAV; if(!N) return; if(N.arrived || !N.pts){ navEnd(); return; }
  var left = N.left!=null ? N.left : N.total || 0, secs = N.secs && N.total ? N.secs * (left / N.total) : left / WALK;
  closeJpMore();
  jpPopover("navq", document.body, "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"nq-t\"><b>Route beenden?</b><small>Noch "+navMins(secs)+" Min. bis "+esc(N.tgt.n || "zum Ziel")+"</small></div>"+
    "<div class=\"npv-ft nq-f\"><button type=\"button\" class=\"npv-go sec\" data-act=\"lmclose\">Weiter</button><button type=\"button\" class=\"npv-go del\" data-act=\"navendok\">Beenden</button></div>", "navq");
  var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navq") return;
  M.classList.add("lm-sheet", "npv", "nq"); M.setAttribute("role", "alertdialog"); M.setAttribute("aria-label", "Route beenden?");
  navSheetBg(M);
}
function navEnd(silent){
  if(!NAV) return; navSmReset(); clearInterval(NAVREST.iv); if(NAVREST.on) navRestSet(false); try { if(window.speechSynthesis) speechSynthesis.cancel(); } catch(e){} try { navShEnd(); } catch(e){} NAVSH = null; var jm = $("jpMenu"); if(jm && /^nav(st|sh|q)$/.test(jm.getAttribute("data-kind")||"")) closeJpMore(); NAV = null; v3dDone = true; cancelAnimationFrame(nav3dArrowRaf); nav3dUpdate();
  if(map && (map.getPitch() > 1 || (navRotOn || nav3d) && map.getBearing())) map.easeTo({bearing:0, pitch:0, duration: reduceMotion ? 0 : 500}); document.body.classList.remove("navon");
  try { if(navWake) navWake.release(); } catch(e){} navWake = null;
  var el = $("navUi"); if(el) el.remove(); scheduleOverlay(); placeFloating();
  if(!silent) toast("Navigation beendet", false);
}
document.addEventListener("visibilitychange", function(){ if(NAV && document.visibilityState==="visible" && navigator.wakeLock && !navWake) navigator.wakeLock.request("screen").then(function(l){ navWake = l; }, function(){}); });
function navProgress(){
  var N = NAV; if(!N || !N.pts || !me) return;
  var P0 = N.pts, from = Math.max(0, N.pi - 3), to = Math.min(P0.length - 1, N.pi + 400), bi = N.pi, bd = 1e9;
  for(var i = from; i <= to; i++){ var d = dist(me, P0[i]); if(d < bd){ bd = d; bi = i; } }
  if(bd > 120){ for(var j = 0; j < P0.length; j++){ var d2 = dist(me, P0[j]); if(d2 < bd){ bd = d2; bi = j; } } }
  // U-Bahn, Bus, Fähre: wer an der Einstiegsstation ist (oder schnell fährt) und nahe der Linie bleibt, sitzt drin – der Fortschritt
  // folgt der Linie und es wird nicht neu berechnet (unterirdisch ist die Ortung ungenau, sonst gingen Verbindung und Ausstieg verloren)
  N.inRide = null;
  (N.segs||[]).some(function(sg){ var e = sg.o + sg.n - 1;
    if(sg.kind!=="ride" || N.pi > e) return false;
    var rb = -1, rd = 1e9; for(var k = Math.max(sg.o, N.pi - 1); k <= e; k++){ var dk = navSegD(P0[k], P0[Math.min(e, k + 1)]); if(dk < rd){ rd = dk; rb = k; } }
    // eingestiegen: einmal erkannt bleibt es dabei; sonst an der Einstiegsstation, schnell unterwegs (Bus in der Stadt oft nur 15–25 km/h)
    // oder zwei Meldungen hintereinander dicht an der Linie und dabei vorwärts (auch wenn man nicht über den Fußweg zur Haltestelle kam)
    var C = N.rideC, fw = C && C.sg===sg && rd < 80 && rb > C.rb;
    N.rideC = rd < 80 ? {sg:sg, rb:Math.max(rb, C && C.sg===sg ? C.rb : -1)} : null;
    if(!(N.board===sg || fw || N.pi >= sg.o - 1 || N.cum[sg.o] - (N.cum[N.pi]||0) < 150 || (me.spd!=null && me.spd > 4))) return true;
    if(rb >= 0 && rd < 400 + 2*(me.acc||0)){ N.inRide = N.board = sg;
      // der nächste Wegpunkt liegt woanders (z. B. auf dem Fußweg nach dem Ausstieg, an dem die Linie vorbeiführt): in der Bahn bleiben
      if(bd > 45 || ((bi < sg.o - 1 || bi > e + 1) && rd <= bd + 40)){ bi = rb; bd = rd; } }
    return true;
  });
  N.pi = Math.max(N.pi, bi); N.offD = bd;
  N.s = navAlong(N);
  N.left = Math.max(0, N.total - N.s);
  // ein Abbiegehinweis bleibt stehen, bis man die Kurve wirklich hinter sich hat (10 m danach) – nicht schon kurz davor umspringen
  N.next = N.steps.filter(function(st){ return !st.dep && N.cum[st.i] + 10 > N.s; })[0] || null;
  if(dist(me, N.tgt) < 25 || (N.left < 20 && N.pi >= P0.length - 2)) N.arrived = true;
}
// Abstand des eigenen Standorts zum Wegstück a–b in Metern
function navSegD(a, b){
  var kx = 111320*Math.cos(a.la*Math.PI/180), vx = (b.lo - a.lo)*kx, vy = (b.la - a.la)*111320, wx = (me.lo - a.lo)*kx, wy = (me.la - a.la)*111320, L = vx*vx + vy*vy;
  var t = L ? Math.max(0, Math.min(1, (wx*vx + wy*vy) / L)) : 0; return Math.hypot(wx - t*vx, wy - t*vy);
}
// Position entlang des Wegs in Metern: nächster Wegpunkt plus Projektion auf das folgende Wegstück
function navAlong(N){
  var P0 = N.pts, i = N.pi, a = P0[i], b = P0[Math.min(P0.length - 1, i + 1)];
  if(!me || !a || a===b) return N.cum[i] || 0;
  var kx = 111320*Math.cos(a.la*Math.PI/180), vx = (b.lo - a.lo)*kx, vy = (b.la - a.la)*111320, L = Math.hypot(vx, vy) || 1;
  var pr = ((me.lo - a.lo)*kx*vx + (me.la - a.la)*111320*vy) / L;
  // liegt man noch vor dem nächsten Wegknoten: auf das vorige Wegstück projizieren (sonst springt die Position nach vorn)
  if(pr <= 0 && i > 0){ var z = P0[i-1], ux = (a.lo - z.lo)*kx, uy = (a.la - z.la)*111320, L2 = Math.hypot(ux, uy) || 1;
    var p2 = ((me.lo - z.lo)*kx*ux + (me.la - z.la)*111320*uy) / L2; return N.cum[i-1] + Math.max(0, Math.min(L2, p2)); }
  return N.cum[i] + Math.max(0, Math.min(L, pr));
}
function navOnPos(){
  var N = NAV; if(!N) return;
  if(!N.pts){ if(!N.busy && me) navBuild(); return; }
  // ungenauer Ausreißer (z. B. kurz ohne GPS): bis zu 8 s übergehen, der Standort gleitet solange auf dem Weg weiter
  if(me.acc > 150 && NAVSM.onRt && NAVSM.N===N && performance.now() - NAVSM.tFix < 8000 && !N.arrived){ navRender(); return; }
  navProgress(); navSmFix(); if(N.inRide) N.rideT = Date.now(); try { navSay(); } catch(e){} navViaCheck();
  // vom Weg abgekommen: zweimal hintereinander > 45 m (bei brauchbarer Genauigkeit) → neu berechnen
  // nach der Fahrt (Bahn eben noch erkannt) erst nach vier klaren Meldungen neu berechnen
  if(!N.arrived && N.offD > 45 && !N.inRide && (!me.acc || me.acc < 50)){ N.off = (N.off||0) + 1; if(N.off >= (N.rideT && Date.now() - N.rideT < 120000 ? 4 : 2) && Date.now() - N.rt > 15000 && !N.busy){ N.off = 0; N.pi = 0; navBuild(); toast("Neuer Weg wird berechnet", false); } } else N.off = 0;
  // Bewegung vom nächsten Wegstück weg (bei Gehtempo, drei Meldungen hintereinander) → „Falsche Richtung“
  if(N.inRide){ N.awayN = 0; N.wrongWay = false; N.lastLook = null; }
  else if(N.pts && !N.arrived && (me.spd==null || me.spd > 0.5)){ var lk = navLook(N), dl = lk ? dist(me, lk) : null;
    if(dl!=null && N.lastLook!=null && N.lastPi===N.pi && dl > N.lastLook + 2){ N.awayN = (N.awayN||0) + 1; } else if(dl!=null && N.lastLook!=null && dl < N.lastLook - 2){ N.awayN = 0; }
    N.wrongWay = (N.awayN||0) >= 3; N.lastLook = dl; N.lastPi = N.pi; }
  if(N.follow && !N.hidden) navFollow(false);
  navRender(); scheduleOverlay();
}
/* Karte in Soll-Gehrichtung drehen (per Knopf): Blickrichtung = Richtung des Wegs ca. 35 m voraus, dreht an Kurven mit */
var navRotOn = lsGet("rp-nav-rot")!=="0";   // Standard seit 10.12.2026 (Ferdinand): Karte in Fahrtrichtung, Kompass-Knopf schaltet auf Norden oben
function navAhead(N, m){ var P0 = N.pts, s0 = N.s!=null ? N.s : N.cum[N.pi], i = N.pi; while(i < P0.length - 1 && N.cum[i] - s0 < m) i++; return P0[i]; }
// Querformat: Hinweise stehen links, der eigene Standort rückt in die Mitte der freien Karte rechts daneben
function navOffX(){ var u = $("navUi"); if(!quer.matches || !u) return 0; var r = u.getBoundingClientRect(); return r.width ? Math.round(r.right / 2) : 0; }
/* Ruhiger Standort (Ferdinand 10.12.2026: „Punkt ruckelt und springt“): Navigations-Apps zeigen nie die rohe Ortung. Hier genauso:
   – nah am Weg rastet der Standort auf dem Weg ein und gleitet in jedem Bild weiter (Tempo aus den Ortungen, höchstens 2 s voraus),
   – abseits vom Weg folgt er der Ortung gedämpft, – ungenaue Ausreißer werden übergangen,
   – Punkt, Richtung und Kamera kommen aus derselben Rechnung (keine eigene Kamerafahrt je Ortung). */
var NAVSM = {on:false, raf:0, sd:null, v:0, tFix:0, sT:0, pos:null, hd:null, tPrev:0, t3:0, camT:0, onRt:false, N:null};
function navEase(o){ NAVSM.camT = performance.now() + (o.duration || 0) + 80; map.easeTo(o); }
// Standort während der Navigation: blauer Kreis mit weißem Pfeil in Fahrtrichtung (wie Apple Karten); dreht die Karte mit, zeigt er nach oben
function navPuck(q){
  var N = NAV; if(!N || N.hidden || N.arrived) return "";
  var hd = NAVSM.N===N && NAVSM.hd!=null ? NAVSM.hd : meHeading(); if(hd==null) return "";
  var rot = hd - map.getBearing();
  return "<g class=\"nv-puck\" transform=\"translate("+f1(q[0])+" "+f1(q[1])+") rotate("+f1(rot)+")\"><circle r=\"17\" fill=\""+NAVCOL+"\" opacity=\".18\"/><circle r=\"13\" fill=\""+NAVCOL+"\" stroke=\"#fff\" stroke-width=\"2.5\"/><path d=\"M0-7.2L5.6 5.4 0 2.6-5.6 5.4z\" fill=\"#fff\"/></g>";
}
function meDisp(){ return NAV && NAVSM.N===NAV && NAVSM.pos && me ? {la:NAVSM.pos.la, lo:NAVSM.pos.lo, acc:me.acc, hd:NAVSM.hd} : me; }
function navSmReset(){ cancelAnimationFrame(NAVSM.raf); NAVSM.on = false; NAVSM.raf = 0; NAVSM.sd = null; NAVSM.pos = null; NAVSM.hd = null; NAVSM.v = 0; NAVSM.onRt = false; NAVSM.N = null; }
// bei jeder Ortung: Ziel und Tempo neu setzen
function navSmFix(){
  var N = NAV, now = performance.now(); if(!N || !me) return;
  if(NAVSM.N!==N){ navSmReset(); NAVSM.N = N; }
  var onRt = !!(N.pts && N.s!=null && !N.arrived && N.offD <= 30 + Math.min(40, (me.acc || 0)/2));
  if(onRt){ var dt = (now - NAVSM.tFix)/1000, vm = me.spd!=null && !isNaN(me.spd) && me.spd >= 0 ? me.spd : (NAVSM.onRt && dt > 0.2 && dt < 5 ? Math.max(0, (N.s - NAVSM.sT)/dt) : NAVSM.v);
    NAVSM.v = NAVSM.onRt ? NAVSM.v*0.5 + vm*0.5 : vm; if(NAVSM.v < 0.3 || (me.spd!=null && me.spd >= 0 && me.spd < 0.3)) NAVSM.v = 0;   // meldet das Gerät Stillstand, sofort nicht mehr vorausrechnen NAVSM.v = Math.min(NAVSM.v, 60);
    NAVSM.sT = N.s; if(NAVSM.sd==null || !NAVSM.onRt || Math.abs(NAVSM.sd - N.s) > 60){ if(NAVSM.sd!=null && NAVSM.onRt) NAVSM.pos = null; NAVSM.sd = N.s; } }   // großer Sprung (z. B. neuer Weg): Stelle neu ansetzen statt hinüberzugleiten; die Richtung dreht weich nach
  NAVSM.onRt = onRt; NAVSM.tFix = now;
  if(!NAVSM.pos || reduceMotion){ var q0 = onRt ? navAt(N, NAVSM.sd) : me; NAVSM.pos = {la:q0.la, lo:q0.lo}; }
  if(reduceMotion) return;
  if(!NAVSM.on){ NAVSM.on = true; NAVSM.tPrev = now; NAVSM.raf = requestAnimationFrame(navSmFrame); }
}
function navSmFrame(now){
  NAVSM.raf = 0; var N = NAV; if(!N || !me || NAVSM.N!==N || document.visibilityState==="hidden"){ NAVSM.on = false; return; }
  var dt = Math.min(0.1, Math.max(0.001, (now - NAVSM.tPrev)/1000)); NAVSM.tPrev = now;
  var tgt, hdT = null;
  if(NAVSM.onRt && N.pts && NAVSM.sd!=null){
    var age = Math.min(2, (now - NAVSM.tFix)/1000), pred = Math.min(N.total, NAVSM.sT + NAVSM.v*age), ns = NAVSM.sd + (pred - NAVSM.sd)*(1 - Math.exp(-dt/0.35));
    if(ns < NAVSM.sd && NAVSM.sd - pred < 8) ns = NAVSM.sd;   // kleine Rückschritte der Ortung nicht mitmachen (kein Zittern)
    NAVSM.sd = ns; tgt = navAt(N, ns); var ah = navAt(N, Math.min(N.total, ns + (N.mode==="car" ? 25 : 10))); if(dist(tgt, ah) > 1) hdT = navBear(tgt, ah);
  } else { tgt = me; if(me.spd!=null && me.spd > 0.8 && me.hd!=null && !isNaN(me.hd)) hdT = me.hd; }
  var P0 = NAVSM.pos, gap = dist(P0, tgt), kp = gap > 80 ? 1 : 1 - Math.exp(-dt/(NAVSM.onRt ? 0.12 : 0.6));
  P0.la += (tgt.la - P0.la)*kp; P0.lo += (tgt.lo - P0.lo)*kp;
  if(hdT!=null){ if(NAVSM.hd==null) NAVSM.hd = hdT; else { var dh = ((hdT - NAVSM.hd + 540) % 360) - 180; NAVSM.hd = (NAVSM.hd + dh*(1 - Math.exp(-dt/0.45)) + 360) % 360; } }
  if(N.follow && !N.hidden && !N.arrived && map && now > NAVSM.camT) navSmCam(N);
  else if(gap > 0.03) scheduleOverlay();
  if(now - NAVSM.t3 > 250){ NAVSM.t3 = now; if(nav3dOn()) nav3dUpdate(); }
  // läuft, solange sich etwas bewegt – steht man, ruht auch die Rechnung
  if(gap > 0.03 || now - NAVSM.tFix < 2500) NAVSM.raf = requestAnimationFrame(navSmFrame); else NAVSM.on = false;
}
// Wo der Standort im Bild sitzt: in Fahrtrichtung im unteren Drittel (Sicht nach vorn, frei über dem Bereich unten und über Meldungen),
// bei Norden oben in der Mitte der freien Kartenfläche (der Weg kann in jede Richtung führen)
function navCamOff(d3){ var h = window.innerHeight; return [navOffX(), !navRotOn ? 0 : Math.round(h * (quer.matches ? 0.1 : d3 ? 0.17 : 0.14))]; }
// Kamera hängt am geglätteten Standort: Mitte und Richtung in jedem Bild, Neigung und Zoom setzt navFollow(true)
function navSmCam(N){
  var P0 = NAVSM.pos, o = {center:[P0.lo, P0.la], duration:0, essential:true}, h = window.innerHeight, d3 = nav3dOn();
  if(navRotOn && NAVSM.hd!=null && N.pts) o.bearing = NAVSM.hd;
  o.offset = navCamOff(d3);
  try { map.easeTo(o); } catch(e){}
}
function navFollow(zoom){
  if(!NAV || !me || !map) return;
  if(!zoom && NAVSM.on) return;   // die Glättung führt die Kamera in jedem Bild nach – keine eigene Fahrt je Ortung
  var o = {center:[me.lo, me.la], zoom: zoom ? Math.max(map.getZoom(), 16.5) : map.getZoom(), duration: reduceMotion ? 0 : 600};
  // 3D: geneigte Kamera hinter dem eigenen Standort, Blick in Weg-Richtung, Zoom je Verkehrsmittel
  if(nav3dOn() && !NAV.arrived){
    var ah3 = navAhead(NAV, NAV.mode==="car" ? 45 : 20); o.pitch = 57; o.zoom = NAV3DZ[NAV.mode] || 18;
    if(!navRotOn) o.bearing = 0; else if(ah3 && dist(me, ah3) > 3){ var b3 = navBear(me, ah3), cb3 = (map.getBearing() + 360) % 360, d3 = ((b3 - cb3 + 540) % 360) - 180; if(Math.abs(d3) > 4 || zoom) o.bearing = b3; if(!reduceMotion) o.duration = Math.min(1500, 650 + Math.abs(d3) * 6); }
    o.offset = navCamOff(true);
    navEase(o); return;
  }
  if(map.getPitch() > 1) o.pitch = 0;
  if(quer.matches) o.offset = [navOffX(), 0];
  if(navRotOn && NAV.pts && !NAV.arrived){ var ah = navAhead(NAV, 14); // kurzer Blick voraus: dreht erst in der Kurve, nicht schon davor
    if(ah && dist(me, ah) > 5){ var b = navBear(me, ah), cb = (map.getBearing() + 360) % 360, d = ((b - cb + 540) % 360) - 180;
      if(Math.abs(d) > 8 || zoom){ o.bearing = b; if(!reduceMotion) o.duration = Math.min(1600, 700 + Math.abs(d) * 8); } }
    o.offset = navCamOff(false); // eigener Standort etwas unterhalb der Mitte – mehr Sicht nach vorn
  }
  navEase(o);
}
/* ---------- 3D-Navigation (Zu Fuß, Citi Bike, Auto): geneigte Karte, Weg auf der Straße unter den Gebäuden,
   3D-Abbiegepfeil ab 60 m vor der Kurve; U-Bahn, Bus und Fähre bleiben flach. Schalter 2D/3D, gemerkt auf dem Gerät. */
var nav3d = lsGet("rp-nav-3d")!=="0", NAV3DZ = {walk:18.2, bike:17.6, car:16.8}, nav3dArrowRaf = 0;
function nav3dCan(N){ return !!(N && !v3dLock && (N.mode==="walk" || N.mode==="bike" || N.mode==="car")); }
function nav3dOn(){ var N = NAV; return !!(nav3d && nav3dCan(N) && N.pts && !N.hidden && map); }
function navAt(N, sm){ var P0 = N.pts, C = N.cum; if(sm <= 0) return P0[0]; var i = 1; while(i < C.length - 1 && C[i] < sm) i++;
  var a = P0[i-1], b = P0[i], L = C[i] - C[i-1] || 1, t = Math.max(0, Math.min(1, (sm - C[i-1]) / L)); return {la:a.la + (b.la - a.la)*t, lo:a.lo + (b.lo - a.lo)*t}; }
function nav3dArrow(N, ts){
  // flacher Körper: Weg um die Kurve, Kurve abgerundet, mit Pfeilspitze (Meter um die Abbiegestelle)
  var c0 = navAt(N, ts), kx = 111320*Math.cos(c0.la*Math.PI/180);
  var M = function(q){ return [(q.lo - c0.lo)*kx, (q.la - c0.la)*110540]; }, LL = function(m){ return [c0.lo + m[0]/kx, c0.la + m[1]/110540]; };
  var A = function(x){ return M(navAt(N, x)); }, a = A(ts - 16), c = A(ts), e = A(ts + 13), p0 = A(ts - 7), p1 = A(ts + 7), pts = [];
  for(var i = 0; i <= 6; i++){ var f = i/6; pts.push([a[0] + (p0[0]-a[0])*f, a[1] + (p0[1]-a[1])*f]); }
  for(var j = 1; j < 12; j++){ var g = j/12, h = 1-g; pts.push([h*h*p0[0] + 2*h*g*c[0] + g*g*p1[0], h*h*p0[1] + 2*h*g*c[1] + g*g*p1[1]]); }
  for(var k = 0; k <= 4; k++){ var f2 = k/4; pts.push([p1[0] + (e[0]-p1[0])*f2, p1[1] + (e[1]-p1[1])*f2]); }
  var W = N.mode==="car" ? 2.6 : 1.5, Lf = [], Rt = [];
  pts.forEach(function(q, i2){ var pa = pts[Math.max(0, i2-1)], pb = pts[Math.min(pts.length-1, i2+1)], dx = pb[0]-pa[0], dy = pb[1]-pa[1], n = Math.hypot(dx, dy) || 1;
    Lf.push([q[0] - dy/n*W, q[1] + dx/n*W]); Rt.push([q[0] + dy/n*W, q[1] - dx/n*W]); });
  var z = pts[pts.length-1], y = pts[pts.length-2], dx = z[0]-y[0], dy = z[1]-y[1], n = Math.hypot(dx, dy) || 1, ux = dx/n, uy = dy/n, HW = W*2.4, HL = W*3.7;
  var ring = Lf.concat([[z[0] - uy*HW, z[1] + ux*HW], [z[0] + ux*HL, z[1] + uy*HL], [z[0] + uy*HW, z[1] - ux*HW]], Rt.reverse()); ring.push(ring[0]);
  return {type:"Feature", properties:{}, geometry:{type:"Polygon", coordinates:[ring.map(LL)]}};
}
function nav3dLayers(){
  if(map.getSource("nv3-rt")) return true;
  try {
    var E = {type:"FeatureCollection", features:[]}, below = map.getLayer("b3d") ? "b3d" : undefined;
    ["nv3-rt", "nv3-done", "nv3-arrow", "nv3-tgt"].forEach(function(id){ map.addSource(id, {type:"geojson", data:E}); });
    var lw = function(w){ return ["interpolate",["exponential",2],["zoom"],15,w/4,18,w,20,w*3]; };
    map.addLayer({id:"nv3-done", type:"line", source:"nv3-done", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":"#8E8E93", "line-width":lw(7), "line-opacity":.5}}, below);
    map.addLayer({id:"nv3-case", type:"line", source:"nv3-rt", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":"#ffffff", "line-width":lw(12), "line-opacity":.9}}, below);
    map.addLayer({id:"nv3-line", type:"line", source:"nv3-rt", layout:{"line-cap":"round","line-join":"round"}, paint:{"line-color":NAVCOL, "line-width":lw(8.5)}}, below);
    if(!map.hasImage("nv3-chev")){ var cv = document.createElement("canvas"); cv.width = cv.height = 48; var g = cv.getContext("2d"); g.strokeStyle = "#fff"; g.lineWidth = 7; g.lineCap = "round"; g.lineJoin = "round"; g.beginPath(); g.moveTo(17, 10); g.lineTo(31, 24); g.lineTo(17, 38); g.stroke();
      map.addImage("nv3-chev", {width:48, height:48, data:g.getImageData(0, 0, 48, 48).data}, {pixelRatio:2}); }
    map.addLayer({id:"nv3-chev", type:"symbol", source:"nv3-rt", layout:{"symbol-placement":"line", "symbol-spacing":["interpolate",["linear"],["zoom"],16,40,19,70], "icon-image":"nv3-chev", "icon-size":["interpolate",["linear"],["zoom"],16,.45,19,.9], "icon-rotation-alignment":"map", "icon-pitch-alignment":"map", "icon-allow-overlap":true, "icon-ignore-placement":true}, paint:{"icon-opacity":.9}}, below);
    map.addLayer({id:"nv3-tgt", type:"circle", source:"nv3-tgt", paint:{"circle-radius":["interpolate",["exponential",2],["zoom"],15,6,19,13], "circle-color":"#C4584F", "circle-stroke-color":"#fff", "circle-stroke-width":3, "circle-pitch-alignment":"map"}});
    map.addLayer({id:"nv3-arrow-sh", type:"fill", source:"nv3-arrow", paint:{"fill-color":"#000", "fill-opacity":.28, "fill-translate":[2, 3]}});
    map.addLayer({id:"nv3-arrow", type:"fill-extrusion", source:"nv3-arrow", paint:{"fill-extrusion-color":"#eaf6ff", "fill-extrusion-base":0.4, "fill-extrusion-height":0.4, "fill-extrusion-opacity":.96, "fill-extrusion-vertical-gradient":true}});
    return true;
  } catch(e){ return false; }
}
function nav3dUpdate(){
  if(!map || !map.getStyle) return;
  var E = {type:"FeatureCollection", features:[]}, on = nav3dOn() && nav3dLayers(), N = NAV;
  if(!on){ if(map.getSource("nv3-rt")) ["nv3-rt", "nv3-done", "nv3-arrow", "nv3-tgt"].forEach(function(id){ try { map.getSource(id).setData(E); } catch(e){} }); if(N) N.arrowFor = null; return; }
  var s0 = NAVSM.N===N && NAVSM.onRt && NAVSM.sd!=null ? NAVSM.sd : N.s!=null ? N.s : (N.cum[N.pi] || 0), here = navAt(N, s0), ll = function(q){ return [q.lo, q.la]; };
  var ahead = [here].concat(N.pts.filter(function(q, i){ return N.cum[i] > s0; })), done = N.pts.filter(function(q, i){ return N.cum[i] < s0; }).concat([here]);
  map.getSource("nv3-rt").setData(ahead.length > 1 && !N.arrived ? {type:"Feature", properties:{}, geometry:{type:"LineString", coordinates:ahead.map(ll)}} : E);
  map.getSource("nv3-done").setData(done.length > 1 ? {type:"Feature", properties:{}, geometry:{type:"LineString", coordinates:done.map(ll)}} : E);
  map.getSource("nv3-tgt").setData({type:"Feature", properties:{}, geometry:{type:"Point", coordinates:[N.tgt.lo, N.tgt.la]}});
  // 3D-Pfeil an der nächsten Abbiegung: ab 60 m davor, wächst heraus, nach der Kurve weg
  var nx = N.next, dn = nx ? N.cum[nx.i] - s0 : 1e9, show = nx && nx.turn && !N.arrived && dn < 60 && dn > -8;
  if(show && N.arrowFor!==nx.i){ N.arrowFor = nx.i; map.getSource("nv3-arrow").setData(nav3dArrow(N, N.cum[nx.i]));
    var t0 = performance.now(); cancelAnimationFrame(nav3dArrowRaf);
    (function grow(now){ var gr = Math.min(1, (now - t0)/700), bc = 1 - Math.pow(1-gr, 3) * Math.cos(gr*6);
      try { map.setPaintProperty("nv3-arrow", "fill-extrusion-height", 0.4 + 2.2*(reduceMotion ? 1 : bc)); } catch(e){}
      if(gr < 1 && !reduceMotion) nav3dArrowRaf = requestAnimationFrame(grow); })(t0); }
  if(!show && N.arrowFor!=null){ N.arrowFor = null; map.getSource("nv3-arrow").setData(E); }
}
function nav3dToggle(){
  nav3d = !nav3d; lsSet("rp-nav-3d", nav3d ? "1" : "0");
  if(NAV){ NAV.follow = true; if(!nav3d) navEase({pitch:0, bearing:navRotOn ? map.getBearing() : 0, duration: reduceMotion ? 0 : 600}); else navFollow(true); navRender(); scheduleOverlay(); }
  toast(nav3d ? "3D-Ansicht an" : "2D – flache Karte", false);
}
function navRotToggle(){
  navRotOn = !navRotOn; lsSet("rp-nav-rot", navRotOn ? "1" : "0");
  if(NAV){ NAV.follow = true; if(navRotOn) navFollow(true); else navEase({bearing:0, duration: reduceMotion ? 0 : 500}); navRender(); scheduleOverlay(); }
  toast(navRotOn ? "Karte dreht sich in Fahrtrichtung" : "Norden oben", false);
}
/* Kartenknöpfe während der Navigation unter die Kacheln setzen, damit nichts verdeckt wird */
function navPlace(){
  var c = $("ctrl"), el = $("navUi"); if(!c || desktop.matches) return;
  if(!NAV || NAV.hidden || !el || el.classList.contains("min")) return;
  var b = 0; [".nv-hero", ".nv-then", "#navOri", ".nv-off"].forEach(function(q){ var x = el.querySelector(q); if(!x || x.hidden || !x.firstChild && q!=="#navOri") return;
    var r = x.getBoundingClientRect(); if(r.height > 0) b = Math.max(b, r.bottom); });
  if(!b) return;
  var t = Math.round(b + 10)+"px"; if(c.style.top!==t) c.style.top = t;
  var nt = $("navTools"); if(nt && nt.style.top!==t) nt.style.top = t;
}
var NAVCHK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 12.5l4.5 4.5L19 7.5\"/></svg>";
var NAVXICO = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M6 6l12 12M18 6L6 18\"/></svg>";
/* Nächster Stopp des Tages nach dem Ziel (Ferdinand 10.12.2026: am Ziel „Abhaken“ und „Weiter zu …“ anbieten, nichts startet von selbst).
   Wird bei der Ankunft einmal bestimmt, weil Abhaken die Reihenfolge ändern kann. */
function navNextStop(N){
  if(!N || !N.tgt.id || !P(N.tgt.id)) return null;
  if(N.nxId!==undefined) return N.nxId && P(N.nxId) ? P(N.nxId) : null;
  var k = dayOf(N.tgt.id), o = k ? ord(k) : [], i = o.indexOf(N.tgt.id), hit = null;
  for(var j = i + 1; i >= 0 && j < o.length && !hit; j++){ var q = P(o[j]); if(q && hasLoc(q) && q.k!=="slot" && !T().done[o[j]]) hit = q; }
  N.nxId = hit ? hit.id : null; return hit;
}
function navMins(s){ return Math.max(1, Math.round(s/60)); }
function navRender(){
  var N = NAV, el = $("navUi");
  document.body.classList.toggle("navon", !!N && !N.hidden);
  if(!N){ if(el) el.remove(); return; }
  if(!el){ el = document.createElement("div"); el.id = "navUi"; document.body.appendChild(el); }
  var left = N.left!=null ? N.left : N.total, secs = N.secs && N.total ? N.secs * (left / N.total) : left / WALK;
  var eta = new Date(Date.now() + secs*1000), etaS = String(eta.getHours()).padStart(2, "0")+":"+String(eta.getMinutes()).padStart(2, "0");
  var mi = {walk:LMWALK, bike:LMBIKE, oepnv:LMSUB, ferry:LMFERRY, car:LMCAR}[N.mode], mn = LMNAME[N.mode];
  if(N.hidden){
    if(el.className!=="nav-ui min") setTimeout(placeFloating, 0);
    el.className = "nav-ui min"; el.innerHTML = "<button type=\"button\" class=\"nav-pill\" data-act=\"navshow\"><span class=\"nav-pi\">"+mi+"</span><span><b>"+esc(N.tgt.n||"Ziel")+"</b> · "+(N.pts ? navMins(secs)+" Min." : "…")+"</span><span class=\"nav-pe\">Einblenden</span></button>";
    return;
  }
  var prog = N.pts ? Math.min(1, Math.max(0, 1 - left / N.total)) : 0, hero, key, tone = "walk", ap = 0, acc = "";
  var ring = function(){ return "<svg class=\"nh-ap\" viewBox=\"0 0 72 72\" aria-hidden=\"true\"><circle class=\"bg\" cx=\"36\" cy=\"36\" r=\"33\"/><circle class=\"fg\" cx=\"36\" cy=\"36\" r=\"33\" pathLength=\"100\" style=\"stroke-dashoffset:"+(100 - ap*100).toFixed(1)+"\"/></svg>"; };
  if(N.arrived){ key = "arr"; tone = "arr"; ap = 1;
    hero = "<div class=\"nh-ic\">"+ring()+"<span class=\"nh-ring\">"+NAVFLAG+"</span></div><div class=\"nh-tx\"><em class=\"nh-w\">Angekommen</em><b>"+esc(N.tgt.n||"Ziel")+"</b><small>Du bist da</small></div>"; }
  else if(!N.pts || N.busy){ key = "busy";
    hero = "<div class=\"nh-ic\">"+ring()+"<span class=\"nh-ring spin\">"+mi+"</span></div><div class=\"nh-tx\"><em class=\"nh-w\">"+mn+"</em><b>"+esc(N.err || "Weg wird berechnet …")+"</b><small>zu "+esc(N.tgt.n||"Ziel")+"</small></div>"; }
  else { var nx = N.next, dn = nx ? Math.max(0, N.cum[nx.i] - N.s) : left;
    key = nx ? nx.i+"|"+nx.text : "end"; tone = nx && nx.ride ? "ride" : nx && nx.ic===LMBIKE ? "bike" : N.mode==="bike" && N.segs && N.segs.some(function(sg){ return sg.kind==="bike" && N.pi >= sg.o && N.pi < sg.o + sg.n; }) ? "bike" : "walk";
    if(tone==="ride" && N.segs) N.segs.forEach(function(sg){ if(sg.kind==="ride" && nx.i >= sg.o - 1 && nx.i < sg.o + sg.n && sg.col) acc = sg.col; });
    ap = nx ? 1 - Math.min(dn, 200) / 200 : 1;
    var tx = nx ? navSplit(nx.text) : {a:"Ziel erreicht", s:""}, fd = nx && dn > 8 ? fmtDist(dn) : "Jetzt", k = fd.lastIndexOf(" ");
    var dH = k > 0 ? esc(fd.slice(0, k))+"<span>"+esc(fd.slice(k + 1))+"</span>" : esc(fd);
    var gl = nx ? navGlyph(N, nx) : "";
    hero = "<div class=\"nh-ic\">"+ring()+"<span class=\"nh-ring"+(dn < 40 ? " soon" : "")+"\">"+(gl || (nx ? nx.ic : NAVFLAG))+"</span></div><div class=\"nh-tx\"><em class=\"nh-d\">"+dH+"</em><b>"+(nx && nx.lines ? "<span class=\"nh-lines\">"+navBuls(nx.lines)+"</span>"+esc(nx.dir || "") : esc(tx.s || tx.a))+"</b>"+((tx.s || (nx && nx.sub)) ? "<small>"+esc(tx.s ? tx.a+(nx && nx.sub ? " · "+nx.sub : "") : nx.sub)+"</small>" : "")+"</div>"; }
  var enter = N.heroKey!==key; N.heroKey = key;
  // danach: nur der eine folgende Schritt, dezent als kleine Zeile
  var up = (!N.arrived && N.pts && N.next) ? N.steps.filter(function(st){ return st.i > N.next.i && !st.arrive; })[0] : null;
  var nextH = up ? "<div class=\"nav-then\"><span class=\"nt-l\">Danach</span><span class=\"nt-ic\">"+up.ic+"</span><span class=\"nt-tx\">"+(up.lines ? navBuls(up.lines)+" "+esc(up.dir || "") : esc(up.text))+"</span></div>" : "";
  // Bereich unten (Design A): Restzeit groß, × rechts, darunter runde Knöpfe mit Text; am Ziel der nächste Stopp und „Weiter zu …“
  var canDone = N.arrived && N.tgt.id && P(N.tgt.id) && dayOf(N.tgt.id) && !isRO(), isDone = canDone && !!T().done[N.tgt.id];
  var offH = N.offD > 45 && !N.inRide && !N.arrived && N.pts ? "<div class=\"nav-off\">Vom Weg abgekommen – neuer Weg wird berechnet …</div>" : "";
  var rbb = function(act, icn, tx, cls, ext){ return "<button type=\"button\" class=\"nav-b rb"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\""+(ext || "")+"><span class=\"rbi\">"+icn+"</span><em>"+tx+"</em></button>"; };
  var shOn = navShOn(); var snd = navSndLv(N.mode);
  var btns = (canDone ? rbb("navdone", NAVCHK, isDone ? "Abgehakt" : "Abhaken", isDone ? "on" : "", " aria-pressed=\""+isDone+"\"") : "")+
    (N.arrived || !N.pts ? "" : rbb("navsteps", ic("list"), "Schritte", "", ""))+
    (N.arrived && !shOn ? "" : rbb("navshare", ic("share"), shOn ? "Geteilt" : "Ankunft teilen", shOn ? "on" : "", " aria-pressed=\""+shOn+"\""))+
    (N.arrived ? "" : rbb("navsnd", NAVSNDICO[snd], NAVSNDNAME[snd], snd ? "on" : "", " aria-label=\"Ton: "+NAVSNDNAME[snd]+" – tippen zum Wechseln\""))+
    (N.arrived ? "" : rbb("navhide", NAVHIDEICO, "Ausblenden", "", " aria-label=\"Ausblenden\" title=\"Ausblenden\""));
  // Kartenknöpfe rechts (wie im Entwurf 1A): Ansicht 3D/2D und Kartenausrichtung, klein und rund
  var sdb = function(act, icn, cls, ext){ return "<button type=\"button\" class=\"nav-b sd "+cls+"\" data-act=\""+act+"\""+ext+">"+icn+"</button>"; };
  var sideH = (!N.follow && !N.arrived ? sdb("navfollow", LOCICO, "fl on", " aria-label=\"Karte folgt mir\" title=\"Folgen\"") : "")+(N.arrived || !nav3dCan(N) ? "" : sdb("nav3d", nav3d ? "3D" : "2D", "n3d"+(nav3d ? " on" : ""), " aria-pressed=\""+nav3d+"\" aria-label=\""+(nav3d ? "3D-Ansicht – tippen für 2D" : "2D-Ansicht – tippen für 3D")+"\" title=\""+(nav3d ? "3D" : "2D")+"\""))+
    (N.arrived ? "" : sdb("navrot", navRotOn ? NAVROTICO : NAVNICO, "rot"+(navRotOn ? " on" : ""), " aria-pressed=\""+navRotOn+"\" aria-label=\""+(navRotOn ? "Karte in Fahrtrichtung – tippen für Norden oben" : "Norden oben – tippen für Fahrtrichtung")+"\" title=\""+(navRotOn ? "In Fahrtrichtung" : "Norden oben")+"\""));
  var nxs = N.arrived ? navNextStop(N) : null, nxH = "";
  if(nxs){ var nxd = dist(N.tgt, nxs), nxm = legMode(P(N.tgt.id) || N.tgt, nxs), nxk = dayOf(nxs.id);
    nxH = "<div class=\"nf-nx\"><i class=\"nf-sc\" style=\"background:"+dayColor(nxk)+"\">"+(stopNo(nxs.id, nxk) || "")+"</i><span><b>"+esc(nxs.n || "Nächster Stopp")+"</b><small>"+(nxm==="walk" ? "ca. "+navMins(nxd*1.25/1.33)+" Min. zu Fuß · "+fmtDist(nxd*1.25) : esc(LMNAME[nxm] || "")+" · "+fmtDist(nxd))+"</small></span></div>"+
      "<button type=\"button\" class=\"nf-go\" data-act=\"navnext\">Weiter zu "+esc(nxs.n || "nächstem Stopp")+"</button>"; }
  var footH = "<div class=\"nav-foot\">"+navLineRow(N)+"<div class=\"nf-top\"><div class=\"nav-sum\"><span class=\"nav-mode\">"+mi+"</span><span><b>"+(N.arrived ? "Am Ziel" : N.pts ? navMins(secs)+"<span>Min.</span>" : "–")+"</b><small>"+(N.arrived ? esc(mn) : N.pts ? fmtDist(left)+" · Ankunft "+etaS : mn)+"</small></span></div>"+
    "<button type=\"button\" class=\"nav-b end\" data-act=\"navend\" aria-label=\"Beenden\" title=\"Beenden\">"+NAVXICO+"</button></div>"+
    (btns ? "<div class=\"nf-rb\">"+btns+"</div>" : "")+nxH+"</div>";
  if(el.className!=="nav-ui" || !el.querySelector(".nv-hero")){
    el.className = "nav-ui"; el.innerHTML = "<div class=\"nv-hero\"></div><div class=\"nv-then\"></div><div id=\"navOri\" class=\"nav-ori\" hidden></div><div class=\"nv-off\"></div><div class=\"nv-side\"></div><div class=\"nv-foot\"></div>"; enter = true; }
  // Hauptkachel: bei neuem Schritt komplett neu (mit Animation), sonst nur Entfernung, Text und Fortschritt anpassen
  var hb = el.querySelector(".nv-hero"), cls = "nav-hero t-"+tone+(enter ? " enter" : "");
  if(enter || !hb.firstChild){ hb.innerHTML = "<div class=\""+cls+"\">"+hero+"</div>"; }
  else { var hc = hb.firstChild, tmp = document.createElement("div"); tmp.innerHTML = hero;
    var oldTx = hc.querySelector(".nh-tx"), newTx = tmp.querySelector(".nh-tx"); if(oldTx && newTx && oldTx.innerHTML!==newTx.innerHTML) oldTx.innerHTML = newTx.innerHTML;
    var oldR = hc.querySelector(".nh-ring"), newR = tmp.querySelector(".nh-ring"); if(oldR && newR) oldR.classList.toggle("soon", newR.classList.contains("soon"));
    var fg = hc.querySelector(".nh-ap .fg"); if(fg) fg.style.strokeDashoffset = (100 - ap*100).toFixed(1);
    hc.className = "nav-hero t-"+tone; }
  hb.firstChild.style.setProperty("--ac", acc || "");
  if(!acc) hb.firstChild.style.removeProperty("--ac");
  var put = function(sel, h){ var b = el.querySelector(sel); if(b && b.__h!==h){ b.__h = h; b.innerHTML = h; } };
  put(".nv-then", nextH); put(".nv-off", offH); put(".nv-side", sideH); put(".nv-foot", footH);
  var ft = el.querySelector(".nav-foot"), fr = ft ? ft.getBoundingClientRect() : null, fh = fr && fr.height && fr.right > innerWidth - 80 ? Math.round(innerHeight - fr.top) : 84;
  if(el.__fh!==fh){ el.__fh = fh; el.style.setProperty("--nav-foot-h", fh+"px"); }
  navStUpd(); navShTick(); navRestTick();
  el.querySelector(".nv-foot").style.setProperty("--p", prog.toFixed(3));
  navOrient(); navPlace(); nav3dUpdate();
}
/* Ansagen in drei Stufen (Stufe 4, Ferdinand 10.12.2026, „wie Apple“): 0 Stumm · 1 nur Hinweiston · 2 Ansagen.
   Standard: Auto = Ansagen, zu Fuß/Rad/ÖPNV = Stumm; die Wahl wird je Gruppe gemerkt (rp-navsnd).
   iPhone-Web: Ton und Sprache gehen nur bei offener App und erst nach einem Tipp – „Los“ und der Ton-Knopf schalten beides frei. */
var NAVSNDNAME = ["Stumm", "Hinweiston", "Ansagen"], NAVSAYLOG = [], navAc = null;
var NAVSNDICO = ["<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 9.5h3.2L12 5.5v13l-4.8-4H4z\"/><path d=\"M16 9.5l5 5M21 9.5l-5 5\"/></svg>",
  "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M6.5 16.5V11a5.5 5.5 0 0 1 11 0v5.5l1.5 1.5h-14z\"/><path d=\"M10.2 20.5a2 2 0 0 0 3.6 0\"/></svg>",
  "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 9.5h3.2L12 5.5v13l-4.8-4H4z\"/><path d=\"M15.5 9.2a4 4 0 0 1 0 5.6M18.2 6.8a7.5 7.5 0 0 1 0 10.4\"/></svg>"];
function navSndGrp(mode){ return mode==="car" ? "car" : "o"; }
function navSndLv(mode){ var o = {}; try { o = JSON.parse(lsGet("rp-navsnd") || "{}") || {}; } catch(e){} var v = o[navSndGrp(mode)]; return v===0 || v===1 || v===2 ? v : (mode==="car" ? 2 : 0); }
function navSndSet(mode, v){ var o = {}; try { o = JSON.parse(lsGet("rp-navsnd") || "{}") || {}; } catch(e){} o[navSndGrp(mode)] = v; lsSet("rp-navsnd", JSON.stringify(o)); }
// im Tipp aufrufen: Tonausgabe und Sprachausgabe freischalten (iOS erlaubt beides erst nach einer Berührung)
function navSndUnlock(lv){
  try { var AC = window.AudioContext || window.webkitAudioContext; if(AC && lv >= 1){ navAc = navAc || new AC(); if(navAc.state==="suspended") navAc.resume(); } } catch(e){}
  try { if(lv===2 && window.speechSynthesis && !navSndUnlock.sp){ navSndUnlock.sp = true; var u = new SpeechSynthesisUtterance(" "); u.volume = 0; u.lang = "de-DE"; speechSynthesis.speak(u); } } catch(e){}
}
function navBeep(n){
  var a = navAc; if(!a) return; try { if(a.state==="suspended") a.resume();
    for(var i = 0; i < (n || 1); i++){ var o = a.createOscillator(), g = a.createGain(), t = a.currentTime + i*0.22; o.type = "sine"; o.frequency.value = i ? 1175 : 880;
      g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.22, t + 0.02); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.18); o.connect(g); g.connect(a.destination); o.start(t); o.stop(t + 0.2); } } catch(e){}
}
function navSpeak(txt){
  try { var ss = window.speechSynthesis; if(!ss || !window.SpeechSynthesisUtterance) return; ss.cancel();
    var u = new SpeechSynthesisUtterance(txt); u.lang = "de-DE"; u.rate = 1; var vs = ss.getVoices ? ss.getVoices() : [], v = vs.filter(function(x){ return /^de/i.test(x.lang) && x.localService; })[0] || vs.filter(function(x){ return /^de/i.test(x.lang); })[0]; if(v) u.voice = v;
    ss.speak(u); } catch(e){}
}
// „In 80 Metern“, „In 300 Metern“, „In 1,2 Kilometern“ (gerundet, wie man es spricht)
function navSayDist(m){ if(m >= 950){ var km = Math.round(m/100)/10; return "In "+String(km).replace(".", ",")+" Kilometern"; } var r = m < 100 ? Math.max(10, Math.round(m/10)*10) : Math.round(m/50)*50; return "In "+r+" Metern"; }
function navSayOut(lv, txt, beeps){ NAVSAYLOG.push({lv:lv, t:txt}); if(NAVSAYLOG.length > 40) NAVSAYLOG.shift(); if(document.visibilityState==="hidden") return; if(lv===2) navSpeak(txt); else navBeep(beeps || 1); }
// je Schritt zwei Hinweise: Vorankündigung (zu Fuß 80 m, Rad 150 m, Auto 300 m, Aussteigen 400 m) und „Jetzt“ direkt an der Stelle; dazu Ankunft
function navSay(){
  var N = NAV; if(!N || !N.pts) return; var lv = navSndLv(N.mode); if(!lv) return;
  if(N.arrived){ if(!N.saidArr){ N.saidArr = true; navSayOut(lv, "Du hast dein Ziel erreicht: "+(N.tgt.n || "Ziel"), 2); } return; }
  var st = N.next; if(!st || st.arrive) return;
  var dn = Math.max(0, N.cum[st.i] - N.s), ride = /^Aussteigen/.test(st.text), fast = N.mode==="car" ? 300 : N.mode==="bike" && !ride ? 150 : ride ? 400 : 80, near = N.mode==="car" ? 40 : N.mode==="bike" ? 25 : ride ? 60 : 15;
  var tx = st.lines ? st.text+(st.sub ? ". "+st.sub : "") : st.text, low = tx.charAt(0).toLowerCase()+tx.slice(1);
  var vp = st.vpre ? st.vpre.replace(/\.$/, "") : "";
  if(dn <= near){ if((st.sp||0) < 2){ st.sp = 2; navSayOut(lv, st.vnow ? st.vnow : ride ? tx : st.lines || st.ic===LMBIKE ? tx : "Jetzt "+low, 2); } }
  else if(dn <= fast && !st.sp){ st.sp = 1; navSayOut(lv, ride ? "Gleich a"+tx.slice(1) : navSayDist(dn)+" "+(vp ? vp.charAt(0).toLowerCase()+vp.slice(1) : low), 1); }
}
// Ton-Knopf: Stumm → Hinweiston → Ansagen → Stumm; sagt kurz, was gilt
function navSndNext(){
  var N = NAV; if(!N) return; var lv = (navSndLv(N.mode) + 1) % 3; navSndSet(N.mode, lv); navSndUnlock(lv);
  if(lv===1) navBeep(1); else if(lv===2) navSpeak("Ansagen an"); else try { if(window.speechSynthesis) speechSynthesis.cancel(); } catch(e){}
  navRender();
}

/* Gemerktes am Weg (Stufe 6, Ferdinand 10.12.2026): gemerkte Orte und Tipps von Freunden, die nah am restlichen Weg liegen, stehen
   dezent als kleine Lesezeichen auf der Karte (höchstens 6). Antippen zeigt den Umweg und fügt den Ort als Zwischenstopp ein.
   Nur zu Fuß, mit dem Rad und dem Auto – nicht bei Bus und Bahn. Keine Suche am Weg. */
var NAVBMK = "M-3.2-4.6h6.4a.9.9 0 0 1 .9.9v8.3L0 2.2l-4.1 2.4v-8.3a.9.9 0 0 1 .9-.9z";
function navNearFind(){
  var N = NAV; if(!N || !N.pts) return; N.near = [];
  if(N.mode==="oepnv" || N.mode==="ferry") return;
  var lim = N.mode==="car" ? 800 : N.mode==="bike" ? 400 : 250, P0 = N.pts, stp = Math.max(1, Math.floor(P0.length / 400)), vi = (N.vias || []).map(function(v){ return v.id; });
  var L = []; try { L = wishes().filter(hasLoc); } catch(e){}
  L.forEach(function(p){ if(p.id===N.tgt.id || vi.indexOf(p.id) > -1 || dist(p, N.tgt) < 40) return; var bd = 1e9, bi = 0;
    for(var i = 0; i < P0.length; i += stp){ var d = dist(P0[i], p); if(d < bd){ bd = d; bi = i; } }
    if(bd <= lim) N.near.push({p:p, i:bi, d:bd}); });
  N.near.sort(function(a, b){ return a.d - b.d; }); N.near = N.near.slice(0, 6);
}
function navNearSvg(N){
  var s = ""; N.nearMk = []; if(N.hidden || N.arrived) return s; var won = false; try { won = !!wishOn(); } catch(e){}
  (N.near || []).forEach(function(x){ if(x.i < N.pi - 2) return; var z = pt(x.p); N.nearMk.push({x:z[0], y:z[1], id:x.p.id});
    if(won) return;   // die Gemerkt-Ebene zeigt den Ort schon – kein zweites Zeichen darüber, der Tipp gilt trotzdem
    s += "<g class=\"nv-near\" transform=\"translate("+f1(z[0])+" "+f1(z[1])+")\"><circle r=\"11\" fill=\"#fff\" stroke=\"rgba(60,60,67,.28)\" stroke-width=\"1\"/><path d=\""+NAVBMK+"\" fill=\"none\" stroke=\"#7E8088\" stroke-width=\"1.25\" stroke-linejoin=\"round\"/></g>"; });
  (N.vias || []).forEach(function(v){ var z = pt(v); N.nearMk.push({x:z[0], y:z[1], id:v.id, via:true});
    s += "<g class=\"nv-via\" transform=\"translate("+f1(z[0])+" "+f1(z[1])+")\"><circle r=\"11\" fill=\""+NAVCOL+"\" stroke=\"#fff\" stroke-width=\"2.5\"/><path d=\""+NAVBMK+"\" fill=\"#fff\" stroke=\"none\"/></g>"; });
  return s;
}
// Tipp auf die Karte: trifft er ein Lesezeichen am Weg, öffnet sich der kleine Bereich dazu
function navNearTap(x, y){
  var N = NAV; if(!N || N.hidden || !N.nearMk) return false;
  var h = N.nearMk.filter(function(m){ return Math.hypot(m.x - x, m.y - y) < 22; }).sort(function(a, b){ return Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y); })[0];
  if(!h) return false; navNearOpen(h.id); return true;
}
function navNearInfo(id){ var N = NAV, p = P(id); if(!N || !p) return null; var via = (N.vias || []).some(function(v){ return v.id===id; }), x = (N.near || []).filter(function(q){ return q.p.id===id; })[0];
  var d = x ? x.d : 0, sp = N.mode==="car" ? 8.3 : N.mode==="bike" ? 4.2 : 1.33; return {p:p, via:via, d:d, min:Math.max(1, Math.round(d*2*1.25/sp/60))}; }
function navNearOpen(id){
  var I = navNearInfo(id); if(!I) return; closeJpMore(); var p = I.p;
  var who = p.rec && p.rec.name ? "Tipp von "+atn(p.rec.name) : "Gemerkt";
  var h = "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"lm-hd\"><button type=\"button\" class=\"lm-x\" data-act=\"lmclose\" aria-label=\"Schließen\">×</button><div class=\"lm-tt\"><b>"+esc(p.n || "Ort")+"</b><small>"+esc(who)+(CATNAME[p.c] ? " · "+esc(CATNAME[p.c]) : "")+"</small></div></div>"+
    "<div class=\"nst-body\"><div class=\"nst-r\"><span class=\"ai lmi\">"+ic("route")+"</span><span class=\"cm-t\"><b>"+(I.via ? "Zwischenstopp auf deinem Weg" : "Umweg ca. "+I.min+" Min.")+"</b><small>"+(I.via ? "Der Weg führt hier vorbei" : esc(fmtDist(I.d))+" von deinem Weg entfernt")+"</small></span></div></div>"+
    "<div class=\"npv-ft\"><button type=\"button\" class=\"npv-go"+(I.via ? " sec" : "")+"\" data-act=\"navvia\" data-id=\""+esc(id)+"\">"+(I.via ? "Zwischenstopp entfernen" : "Als Zwischenstopp einfügen")+"</button></div>";
  jpPopover("navnear", document.body, h, "navnear");
  var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navnear") return;
  M.classList.add("lm-sheet", "npv", "nst"); M.setAttribute("role", "dialog"); M.setAttribute("aria-label", p.n || "Ort am Weg");
  navSheetBg(M);
}
// einfügen oder wieder entfernen; der Weg wird neu berechnet
function navViaToggle(id){
  var N = NAV, p = P(id); closeJpMore(); if(!N || !p || !hasLoc(p)) return;
  N.vias = N.vias || []; var had = N.vias.some(function(v){ return v.id===id; });
  if(had) N.vias = N.vias.filter(function(v){ return v.id!==id; }); else N.vias.push({id:id, la:+p.la, lo:+p.lo, n:p.n || "Ort"});
  // in Wegreihenfolge halten (nächster zuerst)
  N.vias.sort(function(a, b){ return dist(me || N.pts[0], a) - dist(me || N.pts[0], b); });
  N.pi = 0; N.pre = null; navBuild(); toast(had ? "Zwischenstopp entfernt" : "Zwischenstopp eingefügt: "+(p.n || "Ort"), false);
}
function navViaCheck(){ var N = NAV; if(!N || !me || !N.vias || !N.vias.length) return; var v = N.vias[0];
  if(dist(me, v) < 30){ N.vias.shift(); toast("Zwischenstopp erreicht: "+v.n, false); try { var lv = navSndLv(N.mode); if(lv) navSayOut(lv, "Zwischenstopp erreicht: "+v.n, 2); } catch(e){} scheduleOverlay(); } }

// Bereiche der Navigation von unten: leichter Schleier dahinter; eine noch sichtbare Meldung rückt über den Bereich
function navSheetBg(M){ var sr = document.createElement("div"); sr.id = "lmScrim"; sr.className = "npv"; document.body.insertBefore(sr, M); [80, 450, 800].forEach(function(ms){ setTimeout(function(){ try { tPlace(); } catch(e){} }, ms); }); }
/* Ruhe-Anzeige (Stufe 7, Ferdinand 10.12.2026): nach 30 s ohne Berührung wird der Bildschirm dunkel und zeigt nur den nächsten Schritt groß
   (spart Strom, lenkt nicht ab). Hell wird es wieder bei einem Tipp, kurz vor dem Abbiegen/Aussteigen, am Ziel, wenn man vom Weg abkommt
   und sobald ein Bereich offen ist. Nur Ein- und Ausblenden (opacity), keine Bewegung. */
var NAVREST = {t:Date.now(), on:false, iv:0, ms:30000};
function navRestCan(){ var N = NAV; return !!(N && N.pts && !N.busy && !N.arrived && !N.hidden && !$("jpMenu") && document.visibilityState!=="hidden" && !(N.offD > 45 && !N.inRide)); }
// nah an der nächsten Stelle: wach bleiben (gleiche Schwellen wie die Vorankündigung der Ansagen)
function navRestNear(){ var N = NAV, st = N && N.next; if(!st || st.arrive) return N ? N.left < 120 : false; var dn = Math.max(0, N.cum[st.i] - N.s), ride = /^Aussteigen/.test(st.text);
  return dn <= (N.mode==="car" ? 300 : ride ? 400 : N.mode==="bike" ? 150 : 80); }
function navRestWake(){ NAVREST.t = Date.now(); if(NAVREST.on) navRestSet(false); }
function navRestSet(on){
  NAVREST.on = on; var el = $("navRest");
  if(on && !el){ el = document.createElement("div"); el.id = "navRest"; el.setAttribute("role", "button"); el.setAttribute("aria-label", "Ruhe-Anzeige – tippen zum Aufwecken"); document.body.appendChild(el);
    el.addEventListener("pointerdown", function(e){ e.preventDefault(); e.stopPropagation(); navRestWake(); }, true);
    el.addEventListener("click", function(e){ e.preventDefault(); e.stopPropagation(); }, true); }
  if(!el) return;
  if(on){ navRestDraw(); void el.offsetWidth; el.classList.add("on"); }
  else { el.classList.remove("on"); setTimeout(function(){ var x = $("navRest"); if(x && !NAVREST.on) x.remove(); }, 450); }
  document.body.classList.toggle("navrest", on);
}
function navRestDraw(){
  var N = NAV, el = $("navRest"); if(!N || !el || !NAVREST.on) return;
  var nx = N.next, left = N.left!=null ? N.left : N.total, secs = N.secs && N.total ? N.secs * (left / N.total) : left / WALK, dn = nx ? Math.max(0, N.cum[nx.i] - N.s) : left;
  var fd = nx && dn > 8 ? fmtDist(dn) : nx ? "Jetzt" : fmtDist(left), k = fd.lastIndexOf(" "), dH = k > 0 ? esc(fd.slice(0, k))+"<span>"+esc(fd.slice(k + 1))+"</span>" : esc(fd);
  var tx = nx ? navSplit(nx.text) : {a:"Weiter zum Ziel", s:N.tgt.n || ""}, gl = nx ? (nx.ic || navGlyph(N, nx)) : NAVFLAG;   // kräftiger Pfeil statt der feinen Kreuzungs-Zeichnung: aus der Entfernung lesbar
  var h = "<div class=\"nr-c\"><div class=\"nr-i\">"+gl+"</div><div class=\"nr-d\">"+dH+"</div><div class=\"nr-s\">"+(nx && nx.lines ? "<span class=\"nh-lines\">"+navBuls(nx.lines)+"</span>"+esc(nx.dir || "") : esc(tx.s || tx.a))+"</div>"+(tx.s ? "<div class=\"nr-a\">"+esc(tx.a)+"</div>" : "")+"</div>"+
    "<div class=\"nr-f\"><b>"+navMins(secs)+" Min. · Ankunft "+navHm(Date.now() + secs*1000)+"</b><small>Tippen zum Aufwecken</small></div>";
  if(el.__h!==h){ el.__h = h; el.innerHTML = h; }
}
// läuft jede Sekunde und bei jeder Standortmeldung
function navRestTick(){
  if(!NAV){ if(NAVREST.on) navRestSet(false); return; }
  if(!navRestCan() || navRestNear()){ NAVREST.t = Date.now(); if(NAVREST.on) navRestSet(false); return; }
  if(!NAVREST.on && Date.now() - NAVREST.t >= NAVREST.ms) navRestSet(true);
  if(NAVREST.on) navRestDraw();
}
["pointerdown", "keydown", "wheel"].forEach(function(ev){ document.addEventListener(ev, function(e){ if(NAV && !(e.target && e.target.id==="navRest")) navRestWake(); }, {capture:true, passive:true}); });

/* Schritte-Liste (Stufe 3): alle kommenden Schritte als Bereich von unten; der nächste ist hervorgehoben, Entfernung läuft mit */
function navStHtml(){
  var N = NAV; if(!N) return "";
  var L = (N.steps || []).filter(function(st){ return !st.dep && (N.s==null || N.cum[st.i] + 10 > N.s); });
  var rows = L.map(function(st){ var d = Math.max(0, N.cum[st.i] - (N.s || 0)), tx = st.lines ? "<span class=\"nh-lines\">"+navBuls(st.lines)+"</span>"+esc(st.dir || "") : esc(st.arrive ? (N.tgt.n || "Ziel") : st.text);
    return "<div class=\"nst-r"+(N.next===st ? " cur" : "")+"\"><span class=\"ai lmi\">"+(st.arrive ? NAVFLAG : (navGlyph(N, st) || st.ic || ""))+"</span><span class=\"cm-t\"><b>"+tx+"</b>"+(st.arrive ? "<small>Ziel</small>" : st.sub ? "<small>"+esc(st.sub)+"</small>" : "")+"</span><em>"+(d > 8 ? esc(fmtDist(d)) : "Jetzt")+"</em></div>"; }).join("");
  var left = N.left!=null ? N.left : N.total || 0;
  return "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"lm-hd\"><button type=\"button\" class=\"lm-x\" data-act=\"lmclose\" aria-label=\"Schließen\">×</button><div class=\"lm-tt\"><b>Schritte</b><small>"+esc(N.tgt.n || "Ziel")+(N.pts ? " · "+esc(fmtDist(left)) : "")+"</small></div></div>"+
    "<div class=\"nst-body\">"+(rows || "<div class=\"nst-e\">"+(N.arrived ? "Du bist da" : "Weg wird berechnet …")+"</div>")+"</div>";
}
function navStOpen(){
  if(!NAV) return; closeJpMore();
  jpPopover("navst", document.body, navStHtml(), "navst");
  var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navst") return;
  M.classList.add("lm-sheet", "npv", "nst"); M.setAttribute("role", "dialog"); M.setAttribute("aria-label", "Schritte");
  navSheetBg(M);
}
function navStUpd(){ var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navst") return; if(!NAV){ closeJpMore(); return; }
  var h = navStHtml(); if(M.__h===h) return; M.__h = h; var b = M.querySelector(".nst-body"), y = b ? b.scrollTop : 0; M.innerHTML = h; b = M.querySelector(".nst-body"); if(b) b.scrollTop = y; }

/* Ankunft teilen (Stufe 3, Ferdinand 10.12.2026): per Tipp Ziel + Ankunftszeit in den Reisechat oder an einzelne Freunde.
   Eine Nachricht je Chat (msgs.eta), deren Zeit sich mitbewegt (höchstens 1× je Minute, ab 2 Min. Abweichung); am Ziel „Angekommen“,
   beim Beenden „beendet“. Kein Standort, kein Weg – nur Ziel, Zeit, Verkehrsmittel. */
var NAVSH = null;
function navShOn(){ return !!(NAVSH && Object.keys(NAVSH.to).length); }
function navShEta(){ var N = NAV; if(!N) return 0; var left = N.left!=null ? N.left : N.total || 0, secs = N.secs && N.total ? N.secs * (left / N.total) : left / WALK; return Math.round((Date.now() + secs*1000) / 60000) * 60000; }
function navHm(ms){ var d = new Date(ms); return String(d.getHours()).padStart(2, "0")+":"+String(d.getMinutes()).padStart(2, "0"); }
function navShData(st){ var N = NAV; return {n:(N.tgt.n || "Ziel").slice(0, 80), at:st==="go" ? navShEta() : Date.now(), mode:N.mode, st:st}; }
function navShLast(e){ return (e.st==="arr" ? "Angekommen · " : e.st==="end" ? "Ankunft teilen beendet · " : "Ankunft "+navHm(e.at)+" · ")+e.n; }
function navShTargets(){
  var me = acct.user && acct.user.uid, L = []; if(!me) return L;
  try { var rc = rcId(gidFor(S.cur)); if(CH.byId[rc]) L.push({cid:rc, grp:true, n:"Reisechat", sub:(T().name || "Reise")+" · "+(CH.byId[rc].members || []).length+" Mitreisende"}); } catch(e){}
  FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); })
    .forEach(function(f){ L.push({cid:chId(me, f.uid), uid:f.uid, n:chName(f.uid), sub:""}); });
  return L;
}
/* Ankunft teilen, Entwurf A (Ferdinand 10.12.2026): erst auswählen (Kreis rechts), mit Suche, geteilt wird erst mit dem Knopf unten.
   NAVSHP = Auswahl im offenen Bereich (noch nicht geteilt); NAVSH.to = tatsächlich geteilt. */
var NAVSHP = null;
function navShRows(){
  var P0 = NAVSHP || {sel:{}, q:""}, q = P0.q.trim().toLowerCase(), all = navShTargets();
  var L = all.filter(function(x){ return !q || (x.n+" "+(x.sub || "")).toLowerCase().indexOf(q) > -1; });
  var none = !acct.user ? "Melde dich an, um deine Ankunft zu teilen." : all.length ? "Niemand gefunden" : "Noch niemand da: Lade Mitreisende ein oder werdet Freunde.";
  return L.map(function(x){ var a = !!P0.sel[x.cid];
    return "<button type=\"button\" class=\"nsh-r fg-keep\" data-act=\"navshto\" data-cid=\""+esc(x.cid)+"\" role=\"menuitemcheckbox\" aria-checked=\""+a+"\"><span class=\"ai\">"+(x.grp ? "<span class=\"lmi\">"+ic("trip")+"</span>" : chAv(x.uid, "ch-av xs"))+"</span><span class=\"cm-t\"><b>"+esc(x.n)+"</b>"+(x.sub ? "<small>"+esc(x.sub)+"</small>" : "")+"</span><i class=\"nsh-c\">"+(a ? NAVCHK : "")+"</i></button>"; }).join("") || "<div class=\"nst-e\">"+none+"</div>";
}
// Knopf unten: „Mit n teilen“ · „Teilen beenden“ (alle abgewählt) · „Fertig“ (nichts geändert) · ohne Auswahl aus
function navShBtn(){
  var sel = Object.keys((NAVSHP || {sel:{}}).sel), cur = Object.keys(NAVSH ? NAVSH.to : {}), same = sel.length===cur.length && sel.every(function(c){ return cur.indexOf(c) > -1; });
  return {t:same && cur.length ? "Fertig" : sel.length ? "Mit "+sel.length+" teilen" : cur.length ? "Teilen beenden" : "Teilen", off:!sel.length && !cur.length};
}
function navShSub(){ var N = NAV; return (N.tgt.n || "Ziel")+(N.pts && !N.arrived ? " · Ankunft "+navHm(navShEta()) : ""); }
function navShHtml(){
  var b = navShBtn();
  return "<div class=\"lm-grab\" aria-hidden=\"true\"></div><div class=\"lm-hd\"><button type=\"button\" class=\"lm-x\" data-act=\"lmclose\" aria-label=\"Schließen\">×</button><div class=\"lm-tt\"><b>Ankunft teilen</b><small>"+esc(navShSub())+"</small></div></div>"+
    "<label class=\"nsh-q\"><svg viewBox=\"0 0 24 24\" width=\"18\" height=\"18\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"11\" cy=\"11\" r=\"6.5\"/><path d=\"M16 16l4.5 4.5\"/></svg><input type=\"search\" id=\"navShQ\" placeholder=\"Suchen\" aria-label=\"Suchen\" autocomplete=\"off\" autocorrect=\"off\" enterkeyhint=\"search\" value=\""+esc(NAVSHP ? NAVSHP.q : "")+"\"></label>"+
    "<div class=\"nst-body nsh\" id=\"navShL\">"+navShRows()+"</div><div class=\"nsh-n\">Geteilt werden nur Ziel und Ankunftszeit, nicht dein Standort.</div>"+
    "<div class=\"npv-ft\"><button type=\"button\" class=\"npv-go\" data-act=\"navshgo\""+(b.off ? " disabled" : "")+">"+b.t+"</button></div>";
}
function navShOpen(){
  if(!NAV) return; closeJpMore();
  NAVSHP = {sel:{}, q:""}; Object.keys(NAVSH ? NAVSH.to : {}).forEach(function(c){ NAVSHP.sel[c] = true; });
  jpPopover("navsh", document.body, navShHtml(), "navsh");
  var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navsh") return;
  M.classList.add("lm-sheet", "npv", "nst", "nshs"); M.setAttribute("role", "dialog"); M.setAttribute("aria-label", "Ankunft teilen");
  M.addEventListener("input", function(e){ if(e.target && e.target.id==="navShQ" && NAVSHP){ NAVSHP.q = e.target.value; navShUpd(); } });
  M.addEventListener("keydown", function(e){ if(e.key==="Enter" && e.target && e.target.id==="navShQ"){ e.preventDefault(); e.target.blur(); } });
  navSheetBg(M);
}
// nur die Teile tauschen (das Suchfeld bleibt stehen und behält die Tastatur)
function navShUpd(){ var M = $("jpMenu"); if(!M || M.getAttribute("data-kind")!=="navsh" || !NAV) return;
  var l = $("navShL"), h = navShRows(); if(l && l.__h!==h){ l.__h = h; var y = l.scrollTop; l.innerHTML = h; l.scrollTop = y; }
  var sm = M.querySelector(".lm-tt small"), st = navShSub(); if(sm && sm.textContent!==st) sm.textContent = st;
  var g = M.querySelector("[data-act=navshgo]"), b = navShBtn(); if(g){ if(g.textContent!==b.t) g.textContent = b.t; g.disabled = b.off; } }
// Antippen wählt nur aus; geteilt wird mit dem Knopf unten (navShGo)
function navShTo(cid){ if(!NAVSHP || !cid) return; if(NAVSHP.sel[cid]) delete NAVSHP.sel[cid]; else NAVSHP.sel[cid] = true; navShUpd(); }
function navShGo(){
  var N = NAV, me = acct.user && acct.user.uid, P0 = NAVSHP; if(!N || !me || !P0) return;
  var cur = Object.keys(NAVSH ? NAVSH.to : {}), add = Object.keys(P0.sel).filter(function(c){ return cur.indexOf(c) < 0; }), del = cur.filter(function(c){ return !P0.sel[c]; });
  if(!add.length && !del.length){ closeJpMore(); return; }
  if(!fbDb){ toast("Teilen geht gerade nicht (keine Verbindung)", false); return; }
  if(!N.pts){ toast("Einen Moment – der Weg wird noch berechnet", false); return; }
  NAVSH = NAVSH || {to:{}};
  del.forEach(function(cid){ var r = NAVSH.to[cid]; delete NAVSH.to[cid]; navShWrite(cid, r, navShData("end")); });
  add.forEach(navShSend);
  closeJpMore(); navRender();
  if(!add.length) toast("Teilen beendet", false);
}
function navShSend(cid){
  var N = NAV, me = acct.user.uid;
  var now = Date.now(), e = navShData(N.arrived ? "arr" : "go"), read = {}, typ = {}; read[me] = now; typ[me] = 0;
  var cref = fbDb.collection("chats").doc(cid), mref = cref.collection("msgs").doc(), b = fbDb.batch(), rec = {ref:mref, at:e.at, w:now, st:e.st};
  b.set(cref, chDocSet(cid, {at:now, last:{t:navShLast(e), from:me, at:now, place:"", ph:false}, typ:typ}), {merge:true});
  b.set(mref, {from:me, t:"", at:now, eta:e});
  NAVSH.to[cid] = rec;
  b.commit().then(function(){ toast("Ankunft geteilt", false); }, function(err){ if(NAVSH && NAVSH.to[cid]===rec) delete NAVSH.to[cid]; navRender();
    toast((err && err.code)==="permission-denied" ? "Teilen nicht möglich (keine Berechtigung in diesem Chat)" : "Teilen fehlgeschlagen", false); });
}
function navShWrite(cid, rec, e){ rec.at = e.at; rec.w = Date.now(); rec.st = e.st; try { rec.ref.update({eta:e}).catch(function(){}); } catch(x){} }
// läuft bei jeder Anzeige mit: Zeit nachführen, Ankunft melden
function navShTick(){
  var N = NAV; if(!N || !navShOn() || !N.pts) return; var now = Date.now(), eta = navShEta();
  Object.keys(NAVSH.to).forEach(function(cid){ var r = NAVSH.to[cid];
    if(N.arrived){ if(r.st!=="arr") navShWrite(cid, r, navShData("arr")); }
    else if(r.st==="go" && now - r.w > 60000 && Math.abs(eta - r.at) >= 120000) navShWrite(cid, r, navShData("go")); });
}
// Navigation endet: wer noch unterwegs war, bekommt „beendet“; Angekommen bleibt stehen
function navShEnd(){ if(!NAVSH) return; var S0 = NAVSH; NAVSH = null; if(!NAV) return; Object.keys(S0.to).forEach(function(cid){ var r = S0.to[cid]; if(r.st==="go") navShWrite(cid, r, navShData(NAV.arrived ? "arr" : "end")); }); }
// Karte im Chat
function chEtaCard(e, mine){
  // App geschlossen, ohne die Navigation zu beenden: eine Stunde nach der Ankunftszeit gilt „Unterwegs“ als beendet (Ferdinand 25.12.2026)
  if(e.st==="go" && e.at && e.at + 3600000 < Date.now()) e = Object.assign({}, e, {st:"end"});
  var mn = {walk:"zu Fuß", bike:"mit dem Rad", oepnv:"mit Bus und Bahn", ferry:"mit der Fähre", car:"mit dem Auto"}[e.mode] || "";
  var t1 = e.st==="arr" ? "Angekommen" : e.st==="end" ? "Unterwegs beendet" : "Ankunft "+navHm(e.at), t2 = (e.st==="go" ? "Unterwegs zu " : "")+(e.n || "Ziel")+(e.st==="go" && mn ? " · "+mn : e.st==="arr" ? " · "+navHm(e.at) : "");
  return "<div class=\"ch-pl ch-eta"+(e.st==="go" ? " go" : "")+"\"><span class=\"ce-i\">"+(e.st==="arr" ? NAVCHK : NAVFLAG)+"</span><span class=\"ce-t\"><b>"+esc(t1)+"</b><small>"+esc(t2)+"</small></span></div>";
}

/* Welche Linie(n): alle Linien, die von der Einstiegs- bis zur Ausstiegsstation fahren, als Liniensymbole */
function navBuls(rs){ return rs.map(lineBul).join("<span class=\"or\">/</span>"); }
function navLineRow(N){
  if(!N || N.arrived || !N.pts || !N.segs) return "";
  var rides = N.segs.filter(function(sg){ return sg.ride && N.pi <= sg.o + sg.n - 1; }); if(!rides.length) return "";
  var sg = rides[0], r = sg.ride, on = N.pi >= sg.o;
  var sub = on ? "Aussteigen an "+r.to : "Einsteigen an "+r.from+" · "+r.n+(r.bus ? (r.n===1 ? " Haltestelle" : " Haltestellen") : (r.n===1 ? " Station" : " Stationen"))+" bis "+r.to;
  var more = rides.slice(1).map(function(x){ return navBuls(x.ride.lines); }).join(" ");
  return "<div class=\"nav-line\"><span class=\"nl-b\">"+navBuls(r.lines)+"</span><span class=\"nl-t\"><b>"+(on ? (r.bus ? "Im Bus" : "Im Zug") : r.lines.length > 1 ? "Nimm eine dieser Linien" : "Nimm diese Linie")+(r.hd ? " · Richtung "+esc(r.hd) : "")+"</b><small>"+esc(sub)+(more ? " · danach "+more : "")+"</small></span></div>";
}
function navSplit(t){ var i = t.indexOf(" auf "); return i > 0 ? {a:t.slice(0, i), s:t.slice(i + 5)} : {a:t, s:""}; }
/* Kreuzungsskizze: der echte Wegverlauf ±22 m um die Abbiegestelle, so gedreht, dass man von unten kommt */
function navGlyph(N, st){
  if(st.gl!==undefined) return st.gl; st.gl = "";
  if(!st.turn) return "";
  var P0 = N.pts, i = st.i, c = P0[i]; if(!c) return "";
  // Weg von der Abbiegestelle aus genau 22 m zurück und 22 m voraus (lange Wegstücke werden abgeschnitten)
  var walk = function(dir){ var out = [], acc = 0, j = i;
    while(j + dir >= 0 && j + dir < P0.length){ var a = P0[j], b = P0[j + dir], sg = dist(a, b);
      if(acc + sg >= 22){ var t = sg ? (22 - acc) / sg : 0; out.push({la:a.la + (b.la - a.la)*t, lo:a.lo + (b.lo - a.lo)*t}); return out; }
      out.push(b); acc += sg; j += dir; }
    return out; };
  var bk = walk(-1), fw = walk(1);
  if(!bk.length || !fw.length) return "";
  var kx = 111320*Math.cos(c.la*Math.PI/180), loc = function(q){ return [(q.lo - c.lo)*kx, -(q.la - c.la)*111320]; };
  var pb = loc(bk[bk.length - 1]), th = Math.atan2(pb[0], pb[1]), cs = Math.cos(th), sn = Math.sin(th), sc = 17/22;
  var tr = function(q){ var z = loc(q); return [24 + (z[0]*cs - z[1]*sn)*sc, 27 + (z[0]*sn + z[1]*cs)*sc]; };
  var pts = bk.slice().reverse().concat([c], fw).map(tr);
  var mnx = Math.min.apply(null, pts.map(function(z){ return z[0]; })), mxx = Math.max.apply(null, pts.map(function(z){ return z[0]; })), dx = 24 - (mnx + mxx)/2;
  pts = pts.map(function(z){ return [z[0] + dx, z[1]]; });
  var e = pts[pts.length - 1], k = pts.length - 2; while(k > 0 && Math.hypot(e[0] - pts[k][0], e[1] - pts[k][1]) < 4) k--;
  var q = pts[k], ang = Math.atan2(e[1] - q[1], e[0] - q[0]);
  // Linie etwas vor der Spitze enden lassen, damit der Pfeilkopf sauber sitzt
  var tip = [e[0] + Math.cos(ang)*2, e[1] + Math.sin(ang)*2], base = [e[0] - Math.cos(ang)*4, e[1] - Math.sin(ang)*4];
  pts[pts.length - 1] = base;
  var d = pts.map(function(z, n){ return (n ? "L" : "M")+z[0].toFixed(1)+" "+z[1].toFixed(1); }).join("");
  var wing = function(s1){ var a2 = ang + s1*2.45; return (tip[0] + Math.cos(a2)*9).toFixed(1)+" "+(tip[1] + Math.sin(a2)*9).toFixed(1); };
  st.gl = "<svg class=\"nh-gl\" viewBox=\"0 0 48 48\" fill=\"none\" aria-hidden=\"true\">"+
    "<path d=\"M"+(24 + dx).toFixed(1)+" 46V6\" stroke=\"currentColor\" style=\"stroke-width:7;opacity:.22\" stroke-linecap=\"round\"/>"+
    "<path d=\""+d+"\" stroke=\"currentColor\" style=\"stroke-width:4.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"+
    "<path d=\"M"+tip[0].toFixed(1)+" "+tip[1].toFixed(1)+"L"+wing(1)+"L"+wing(-1)+"Z\" fill=\"currentColor\" stroke=\"currentColor\" style=\"stroke-width:1.6\" stroke-linejoin=\"round\"/></svg>";
  return st.gl;
}
var NAVROTICO = "<svg viewBox=\"0 0 24 24\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"9.5\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\"/><path d=\"M12 5.5l4.2 10.2L12 13.4l-4.2 2.3z\" fill=\"currentColor\"/></svg>";
var NAVNICO = "<svg viewBox=\"0 0 24 24\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"9.5\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\"/><path d=\"M12 4.5l3 7.5h-6z\" fill=\"#FF3B30\"/><path d=\"M12 19.5l-3-7.5h6z\" fill=\"currentColor\" opacity=\".45\"/></svg>";
var NAVHIDEICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 8l5 5 5-5\"/></svg>";
/* Ausrichtung: zeigt eine Kachel, wenn man in die falsche Richtung schaut oder geht – der Pfeil dreht sich live mit dem Kompass */
function navLook(N){
  var P0 = N.pts, need = 22, i = N.pi; while(i < P0.length - 1 && N.cum[i] - N.cum[N.pi] < need) i++;
  return P0[i];
}
function navBear(a, b){ var dy = (b.la - a.la)*111320, dx = (b.lo - a.lo)*111320*Math.cos(a.la*Math.PI/180); return (Math.atan2(dx, dy)*180/Math.PI + 360) % 360; }
function navOrient(){ navOrient0(); navPlace(); }
function navOrient0(){
  var N = NAV, box = $("navOri"); if(!N || !box || N.hidden || !N.pts || N.arrived || !me) { if(box) box.hidden = true; return; }
  var tgt = navLook(N); if(!tgt){ box.hidden = true; return; }
  var moving = me.spd!=null && me.spd > 0.8 && me.hd!=null && !isNaN(me.hd);
  var hd = moving ? me.hd : compass!=null ? compass : meHeading();
  // Kompass glätten, damit kurzes Wegdrehen des Handys nicht sofort zählt
  if(hd!=null){ if(N.hdS==null) N.hdS = hd; else { var dh = ((hd - N.hdS + 540) % 360) - 180; N.hdS = (N.hdS + dh * (moving ? .6 : .18) + 360) % 360; } }
  var wrong = !!N.wrongWay, delta = N.hdS!=null && hd!=null ? ((navBear(me, tgt) - N.hdS + 540) % 360) - 180 : null, now = Date.now();
  // erst nach 2,5 s dauerhafter Abweichung > 75° melden; wieder ausblenden, sobald < 40°
  var off = delta!=null && Math.abs(delta) > (N.oriWasBad ? 40 : 75);
  if(off){ if(!N.offSince) N.offSince = now; } else N.offSince = 0;
  // läuft man in die richtige Richtung (GPS), keine Dreh-Hinweise
  if(moving && delta!=null && Math.abs(delta) < 60) { off = false; N.offSince = 0; }
  var bad = wrong || (off && now - N.offSince > (N.oriWasBad ? 0 : 2500));
  if(off && !bad){ clearTimeout(N.oriT); N.oriT = setTimeout(function(){ if(NAV===N){ navOrient(); navPlace(); } }, 2600); }
  if(!bad){
    if(N.oriWasBad && !N.oriOk){ N.oriOk = true; N.oriWasBad = false; box.className = "nav-ori ok"; box.innerHTML = "<span class=\"no-ic\">✓</span><span class=\"no-tx\"><b>Richtung stimmt</b><small>Folge dem Weg</small></span>"; box.hidden = false; setTimeout(function(){ if(NAV===N){ N.oriOk = false; var b2 = $("navOri"); if(b2 && b2.classList.contains("ok")){ b2.hidden = true; navPlace(); } } }, 1600); }
    else if(!N.oriOk) box.hidden = true;
    return;
  }
  N.oriWasBad = true; N.oriOk = false;
  var turn = delta==null ? 180 : delta, ab = Math.abs(turn);
  var title = wrong && ab < 50 ? "Falsche Richtung" : ab > 135 ? "Umdrehen" : turn < 0 ? "Nach links drehen" : "Nach rechts drehen";
  var sub = wrong ? "Du entfernst dich vom Weg – dreh um" : "Der Weg geht "+(ab > 135 ? "hinter dir" : turn < 0 ? "links von dir" : "rechts von dir")+" weiter";
  var arrow = box.querySelector(".no-arr");
  if(!arrow || box.hidden || box.classList.contains("ok")){
    box.className = "nav-ori bad"+(box.hidden ? " enter" : "");
    box.innerHTML = "<span class=\"no-ic\"><span class=\"no-dial\"><i class=\"no-n\"></i><svg class=\"no-arr\" viewBox=\"0 0 40 40\" aria-hidden=\"true\"><path d=\"M20 5 L30 27 L20 22 L10 27 Z\" fill=\"currentColor\"/></svg></span></span><span class=\"no-tx\"><b></b><small></small></span>";
    box.hidden = false; arrow = box.querySelector(".no-arr");
  }
  arrow.style.transform = "rotate("+(delta==null ? 180 : delta).toFixed(1)+"deg)";
  box.querySelector(".no-tx b").textContent = title; box.querySelector(".no-tx small").textContent = sub;
}
var navOriRaf = 0;
function navOrientSoon(){ if(!NAV || navOriRaf) return; navOriRaf = requestAnimationFrame(function(){ navOriRaf = 0; navOrient(); navPlace(); }); }
var LOCICO = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><path d=\"M17.6 2.4 2.9 8.7c-.6.3-.5 1.1.1 1.3l5.6 1.6 1.6 5.6c.2.6 1 .7 1.3.1l6.3-14.7c.2-.5-.3-1-.8-.8z\"/></svg>";
function navSvg(){
  var N = NAV || (NAVPV && NAVPV.rt[NAVPV.mode] ? navPvN() : null); if(!N || !N.pts) return ""; // Vorschau zeigt den Weg schon vor dem Start; auch ausgeblendet bleibt der Navigationsweg auf der Karte – nur die Leisten verschwinden
  if(nav3dOn()) return N===NAV ? navNearSvg(N) : "";   // 3D: Weg kommt aus den Kartenebenen, die Lesezeichen am Weg bleiben im Overlay
  var s = "", P0 = N.pts;
  N.segs.forEach(function(sg){
    var a = sg.o, b = sg.o + sg.n - 1, col = sg.kind==="bike" ? CBCOL : sg.kind==="ride" ? (sg.col || NAVCOL) : NAVCOL;
    var mk = function(i0, i1){ var d = ""; for(var i = i0; i <= i1; i++){ var z = pt(P0[i]); d += (i===i0 ? "M" : "L")+f1(z[0])+" "+f1(z[1]); } return d; };
    var cut = Math.min(Math.max(N.pi, a), b);
    if(cut > a){ s += "<path d=\""+mk(a, cut)+"\" stroke=\"#8E8E93\" stroke-width=\"5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".55\"/>"; }
    if(cut < b){ var d1 = mk(cut, b), dot = sg.kind==="walk" && N.mode!=="walk";
      if(dot){
        // Fußweg zur/von der Station: einzelne Punkte mit eigenem weißen Rand – kein durchgehendes Band, damit er sich klar von der Fahrt abhebt
        s += "<path class=\"nv-walk\" d=\""+d1+"\" stroke=\"#fff\" stroke-width=\"10.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-dasharray=\"0.1 13\" fill=\"none\"/><path d=\""+d1+"\" stroke=\""+NAVCOL+"\" stroke-width=\"6.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-dasharray=\"0.1 13\" fill=\"none\"/>";
      } else {
        var ride = sg.kind==="ride";
        s += "<path d=\""+d1+"\" stroke=\""+col+"\" stroke-width=\""+(ride ? 24 : 20)+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".16\"/>";
        s += "<path"+(ride ? " class=\"nv-ride\"" : "")+" d=\""+d1+"\" stroke=\"#fff\" stroke-width=\""+(ride ? 13 : 10)+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".95\"/><path d=\""+d1+"\" stroke=\""+col+"\" stroke-width=\""+(ride ? 9 : 6.5)+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\"/>";
      }
      // fließende Punkte zeigen die Richtung; Verzögerung aus der Uhrzeit, damit die Bewegung beim Neuzeichnen nicht neu startet
      if(!dot && !N.hidden) s += "<path class=\"nv-flow\" d=\""+d1+"\" stroke=\"#fff\" stroke-width=\"2.4\" stroke-linecap=\"round\" stroke-dasharray=\"0.1 16\" fill=\"none\" opacity=\".85\" style=\"animation-delay:-"+((Date.now() % 1400)/1000).toFixed(2)+"s\"/>"; }
  });
  // Ein- und Ausstieg als Stationspunkte in Linienfarbe – markieren den Wechsel zwischen Fußweg und Fahrt
  N.segs.forEach(function(sg){ if(sg.kind!=="ride") return; var col = sg.col || NAVCOL, b = sg.o + sg.n - 1;
    [sg.o, b].forEach(function(i){ if(i < N.pi) return; var z = pt(P0[i]); s += "<circle class=\"nv-st\" cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"7.5\" fill=\"#fff\" stroke=\""+col+"\" stroke-width=\"4\"/>"; });
    // am Einstieg die Liniensymbole direkt neben der Station
    if(sg.ride && b >= N.pi && !N.hidden){ var z0 = pt(P0[sg.o]), x = z0[0] + 22;
      sg.ride.lines.forEach(function(ri){ var rr = NET.r[ri], bus = ri >= NR0, nm = lineName(ri), w = bus ? Math.max(24, nm.length*8 + 10) : 22;
        s += "<g class=\"nv-bul\">"+(bus ? "<rect x=\""+f1(x - 11)+"\" y=\""+f1(z0[1] - 11)+"\" width=\""+w+"\" height=\"22\" rx=\"6\"" : "<circle cx=\""+f1(x)+"\" cy=\""+f1(z0[1])+"\" r=\"11\"")+" fill=\""+rr[1]+"\" stroke=\"#fff\" stroke-width=\"2.5\"/><text x=\""+f1(bus ? x - 11 + w/2 : x)+"\" y=\""+f1(z0[1] + 4.5)+"\" text-anchor=\"middle\" font-size=\"13\" font-weight=\"700\" font-family=\"-apple-system,system-ui,sans-serif\" fill=\""+rr[2]+"\">"+esc(nm)+"</text></g>";
        x += w + 4; }); } });
  if(N.next && !N.arrived && !N.hidden){ var z = pt(N.next.at); s += "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"8\" fill=\"#fff\" stroke=\""+NAVCOL+"\" stroke-width=\"3.5\"/>"; }
  if(N===NAV) s += navNearSvg(N);
  var zt = pt(N.tgt); s += "<circle cx=\""+f1(zt[0])+"\" cy=\""+f1(zt[1])+"\" r=\"11\" fill=\"#C4584F\" stroke=\"#fff\" stroke-width=\"3\"/>";
  return s;
}
function subLL(st){ return {la: LAT0 - st[2]/KM, lo: st[1]/(COS*KM) - 74}; }
/* Ein-/Ausstieg einer Etappe auf der Karte angetippt: U-Bahn → Stationskarte, sonst (Bus, Fähre, Fernverkehr) eigene kleine Karte */
var RTST = null;
function rtStop(si, r){
  var s0 = NET.s[si]; if(!s0) return;
  if(typeof si==="number" && !isBus(r) && !isFerry(r)){ var bi = -1, bd = 150; TRANSIT.stations.forEach(function(st, i){ var d = Math.hypot(st[1]-s0[1], st[2]-s0[2]); if(d < bd){ bd = d; bi = i; } }); if(bi > -1){ select("sub:"+bi); return; } }
  var q = stLL(si); RTST = {la:q.la, lo:q.lo, n:s0[0], r:r}; select("rtst");
}
/* Haltestellen außerhalb des NYC-Netzes (Stadtpaket, OpenStreetMap, Transitland): Treffer aus den Kartenebenen, Linien = Linien, die an der Stelle gezeichnet sind */
var DSTL = ["dst","dst-ic","ddot","dbst","tl-st","tl-bst"], DLNL = ["dtr","dtr-f","dbus","tl-rail","tl-ferry","tl-bus"];
function dstAt(x, y){
  if(!map || !mapReady) return null;
  var vis = function(l){ return map.getLayer(l) && map.getLayoutProperty(l, "visibility")!=="none"; };
  var ls = DSTL.filter(vis); if(!ls.length) return null;
  var fs = []; try { fs = map.queryRenderedFeatures([[x-14, y-14], [x+14, y+14]], {layers:ls}); } catch(e){}
  var best = null, bd = 1e9;
  fs.forEach(function(f){ if(!f.geometry || f.geometry.type!=="Point") return; var c = f.geometry.coordinates, q = map.project(c), d = Math.hypot(q.x-x, q.y-y); if(d < bd){ bd = d; best = f; } });
  if(!best) return null;
  var p = best.properties || {}, c = best.geometry.coordinates, z = map.project(c), seen = {}, lines = [], lf = [];
  try { lf = map.queryRenderedFeatures([[z.x-8, z.y-8], [z.x+8, z.y+8]], {layers:DLNL.filter(vis)}); } catch(e){}
  lf.forEach(function(f){ var q = f.properties || {}, k = String(q.k || q.route_short_name || q.route_long_name || "").trim().slice(0, 24); if(!k) return;
    var m = q.m || (best.layer.id==="tl-bst" || f.layer.id==="tl-bus" ? "bus" : f.layer.id==="tl-ferry" || f.layer.id==="dtr-f" ? "ferry" : ""), col = okCol(q.c) || okCol(q.route_color) || vtCol(m || "metro", k);
    if(seen[m+":"+k]) return; seen[m+":"+k] = 1; lines.push({k:k, c:col, m:m}); });
  lines.sort(function(a, b){ return (a.m==="bus") - (b.m==="bus") || natCmp(a.k, b.k); });
  var bus = best.layer.id==="tl-bst" || p.m==="bus", fer = p.m==="ferry";
  return {la:c[1], lo:c[0], n:String(p.n || p.stop_name || "Haltestelle"), ls:lines.slice(0, 16), kind:fer ? "Anleger" : bus ? "Haltestelle" : "Station"};
}
function rtCard(){
  var q = RTST, d = me ? dist(me, q) : null, k = q.ls ? q.kind : isFerry(q.r) ? "Anleger" : isBus(q.r) ? "Haltestelle" : "Station";
  return "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button>"+
    "<div class=\"ch\"><span class=\"cic\" style=\"--cc:#17212c\">"+TICSUB+"</span><div class=\"cht\"><h3>"+esc(q.n)+"</h3><p>"+k+(d!=null ? " · "+fmtDist(d)+" entfernt" : "")+"</p></div></div>"+
    (q.ls ? (q.ls.length ? "<p class=\"tline\"><span class=\"tlx\">"+q.ls.map(function(l){ return "<span class=\"bul"+(l.m==="bus" || l.m==="ferry" || l.k.length > 2 ? " bus" : "")+"\" style=\"background:"+l.c+";color:"+txtCol(l.c)+"\">"+esc(l.k)+"</span>"; }).join("")+"</span></p>" : "")
      : "<p class=\"tline\"><span class=\"tlx\">"+lineBul(q.r)+"</span></p>")+
    "<div class=\"jp-tiles ctiles\"><button type=\"button\" class=\"jp-tile pri\" data-act=\"navpick\" data-rt=\"1\">"+NAVGOICO+"<span>Navigieren</span></button></div>";
}
function subCard(i){
  var st = TRANSIT.stations[i]; if(!st) return "";
  var sis = []; NET.s.forEach(function(s2, k){ if(Math.hypot(s2[1]-st[1], s2[2]-st[2]) < 150) sis.push(k); });
  var key = sis.join(","), open = !!depOpen[key], q = subLL(st), d = me ? dist(me, q) : null;
  return "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button>"+
    "<div class=\"ch\"><span class=\"cic\" style=\"--cc:#17212c\">"+TICSUB+"</span><div class=\"cht\"><h3>"+esc(st[0])+"</h3><p>U-Bahn-Station"+(d!=null ? " · "+fmtDist(d)+" entfernt" : "")+"</p></div></div>"+
    "<p class=\"tline\"><span class=\"tlx\">"+bullets(st[3])+"</span></p>"+
    (open && sis.length ? stationDeps(sis) : "")+
    "<div class=\"jp-tiles ctiles\"><button type=\"button\" class=\"jp-tile pri\" data-act=\"navpick\" data-sub=\""+i+"\">"+NAVGOICO+"<span>Navigieren</span></button>"+
    (sis.length ? "<button type=\"button\" class=\"jp-tile\" data-act=\"depopen\" data-st=\""+key+"\" aria-expanded=\""+open+"\">"+"<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M10 6v4l2.6 1.8\"/></svg><span>"+(open ? "Ausblenden" : "Abfahrten")+"</span></button>" : "")+"</div>";
}
var HSICO = ic("hotel");
var NAVGOICO = ic("route");
function cbAvail(s){ if(s.drop) return "frei abstellen (im Geschäftsgebiet des Anbieters)"; if(s.ff) return (s.e ? "E-Bike" : "Fahrrad")+" frei verfügbar"+(s.rng ? " · Reichweite ca. "+Math.round(s.rng/1000)+" km" : ""); return s.known ? (s.b + s.e)+(s.b + s.e===1 ? " Rad" : " Räder")+(s.e ? " ("+s.e+" E-Bike"+(s.e===1?"":"s")+")" : "")+(s.d < 0 ? "" : " · "+s.d+(s.d===1 ? " freier Platz" : " freie Plätze")) : "Verfügbarkeit wird geladen …"; }
function cbCard(id){
  var s = CB.byId[id]; if(!s) return "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button><h3>"+esc(cbName())+"</h3><p class=\"note\">Station nicht gefunden.</p>";
  var sy = cbSysOf(s), age = CB.statAt ? Math.max(0, Math.round((Date.now() - CB.statAt)/60000)) : null;
  return "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button>"+
    "<div class=\"ch\"><span class=\"cic\" style=\"--cc:"+CBCOL+"\">"+LMBIKE+"</span><div class=\"cht\"><h3>"+esc(s.n)+"</h3><p>"+(s.ff ? "frei abgestellt · ohne Station" : esc(sy.n)+" Station"+(s.cap ? " · "+s.cap+" Plätze" : ""))+"</p></div></div>"+
    (s.ff ? "<p class=\"note\">"+esc(cbAvail(s))+". Ausleihen und Abstellen über die App des Anbieters.</p>" : "<div class=\"cb-av\"><span class=\"cb-b"+(s.known && s.b + s.e < 1 ? " zero" : "")+"\"><b>"+(s.known ? s.b + s.e : "–")+"</b>Räder"+(s.known && s.e ? "<small>davon "+s.e+" E-Bike"+(s.e===1?"":"s")+"</small>" : "")+"</span>"+(s.d < 0 ? "" : "<span class=\"cb-d"+(s.known && s.d < 1 ? " zero" : "")+"\"><b>"+(s.known ? s.d : "–")+"</b>freie Plätze</span>")+"</div>")+
    (!s.ok ? "<p class=\"note\">Diese Station ist gerade außer Betrieb.</p>" : "")+
    "<p class=\"note cb-note\">"+(CB.err ? esc(CB.err) : age===null ? "Wird geladen …" : "Stand: "+(age < 1 ? "gerade eben" : "vor "+age+" Min."))+" · Daten: "+esc(sy.by || sy.n)+"</p>"+
    "<div class=\"jp-tiles ctiles\"><button type=\"button\" class=\"jp-tile pri\" data-act=\"navpick\" data-cb=\""+esc(s.id)+"\">"+NAVGOICO+"<span>Navigieren</span></button>"+
    (sy.web ? "<a class=\"jp-tile\" target=\"_blank\" rel=\"noopener\" href=\""+esc(sy.web)+"\">"+LMBIKE+"<span>So geht’s</span></a>" : "")+
    "<button type=\"button\" class=\"jp-tile\" data-act=\"cbrefresh\">"+"<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M16 10a6 6 0 1 1-1.8-4.3M16 3.5v3.2h-3.2\"/></svg><span>Aktualisieren</span></button></div>";
}
/* Reise-Menü (Ferdinand 08.12.2026, Entwurf H oben + J unten): oben die gewählte Reise mit runden Knöpfen (Planer, Einstellungen, Ankündigen),
   grauer Balken, darunter „Reise wechseln“ mit leiser Filterzeile Aktuell/Ziele/Vergangen/Beobachtet, Liste und „Ohne Reise stöbern“.
   Kein Umschalter Ansicht/Bearbeiten mehr (Stift/Auge im Tagesplan-Kopf), Menü in Ansicht und Planung gleich. */
var tmPick = false, tmTab = "", tmQ = "", tmSq = false; // tmPick bleibt nur für alte Aufrufer; tmSq = Suchfeld offen
function tmLists(){ return {now:scopeNow("map"), z:zielIds(), past:scopePast("map"), obs:scopeObs("map")}; }
function tmTabOf(id){ var L = tmLists(); return ["z", "past", "obs"].filter(function(k){ return L[k].indexOf(id) > -1; })[0] || "now"; }
function tmRb(act, v, ico, lbl, n){ return "<button type=\"button\" class=\"tm-rb\" data-act=\""+act+"\""+(v ? " data-v=\""+esc(v)+"\"" : "")+"><span class=\"k\">"+ico+(n ? "<i class=\"tm-n\">"+n+"</i>" : "")+"</span><span class=\"l\">"+lbl+"</span></button>"; }
// Neue Tipps zur Ankündigung (09e-ankuendigen.js) als Zähler am Kreis „Übersicht“ – Ankündigen/Tipps selbst liegen seit 20.12.2026 auf der Reiseseite
function tmAnN(cur){ if(typeof anBtnInfo!=="function" || !cur || !S.trips[cur] || S.trips[cur].ziel) return ""; var b = anBtnInfo(cur); return b && b.n ? b.n : ""; }
// Reisechat (Ferdinand 08.12.2026: neben Planer und Einstellungen) – immer da; ohne Mitreisende erklärt rcOpen, was fehlt
function tmChatBtn(cur){ if(!cur || !S.trips[cur] || S.trips[cur].ziel || isViewerOf(cur)) return ""; var rc = typeof rcFor==="function" && acct.user ? rcFor(cur) : null, un = rc && typeof chUnread==="function" ? chUnread(rc) : 0;
  return tmRb("rcopen", "", ic("comment", "ii"), "Reisechat", typeof un==="number" && un > 0 ? un : "").replace("data-act=\"rcopen\"", "data-act=\"rcopen\" data-trip=\""+esc(cur)+"\""); }
/* ===== Reise-Menü „Ein Blatt“ (Ferdinand 10.12.2026, Entwurf 1 + Freunde B + Suchfeld 1 + „Alle Reisen“ als eigene Liste) =====
   Kopf (.tm-top) steht fest: Welt bzw. gewählte Reise + ×. Darunter scrollt der Inhalt; das Suchfeld (.tm-sf) bleibt beim Scrollen oben kleben.
   Welt (am Globus, im Modus Welt = früher „Stöbern“ oder ohne Reise): Als Nächstes · Freunde unterwegs · Weitere Reisen (3) · Alle Reisen › · Ziele · Neue Reise.
   Reise gewählt: Knöpfe der Reise (Beobachter nur Reise-Details) · Suchfeld · Freunde · Wechseln (Welt + 3 Reisen) · Alle Reisen › · Ziele · Neue Reise.
   tmTab = "all": Seite „Alle Reisen“ im selben Menü (‹ zurück, Wischen nach rechts), Suche nur in Reisen. Projektdateien welt-kapsel/menue/. */
var TMCHEV = "<svg class=\"tm-chev\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M9 6l6 6-6 6\"/></svg>";
var TMSQ = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"9\" cy=\"9\" r=\"5.5\"/><path d=\"m13 13 4 4\"/></svg>";
function tmWorld(){ var zs = zsOn(); return zs===BRW || (!zs && (noTrip() || (typeof kvWorld==="function" && kvWorld()))); }
// Bereiche als Karten mit Kopfzeile (Ferdinand 20.12.2026, Entwurf B): jeder Bereich eine weiße Karte, Überschrift IN der Karte,
// rechts optional ein Link (z. B. „Alle · 12 ›“); Freunde und Ziele als seitlich wischbare Kapseln
function tmKarte(cls, titel, zusatz, rechts, inhalt){ return "<section class=\"tm-kt "+cls+"\"><div class=\"tm-kth\"><b>"+esc(titel)+"</b>"+(zusatz ? "<small>&nbsp;· "+esc(zusatz)+"</small>" : "")+(rechts||"")+"</div>"+inhalt+"</section>"; }
function tmThumb(id){ var t = S.trips[id]; if(!t) return "";
  if(t.ziel) return "<span class=\"tm-tt tm-tz\">"+ZBM+"</span>";
  var cov = typeof tripCover==="function" ? tripCover(id) : null;
  return "<span class=\"tm-tt\" style=\"--cc:"+tripColor(id)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name||"R"))+"</i>")+"</span>"; }
function tmAllIds(){ var L = tmLists(); return L.now.concat(L.obs.filter(function(id){ return tripOpenSt(id); }), L.past, L.obs.filter(function(id){ return !tripOpenSt(id); })); }
function tmSub(id){ var x = S.trips[id]; if(!x) return ""; if(isViewerOf(id)) return esc(obsSub(id))+(tripStatus(x)==="now" ? " · läuft" : "");
  return tstatHTML(x)+esc(x.opt ? "" : " · "+rangeLabel(x.start, x.end)); }
function tmHl(nm, q){ var i = q ? nm.toLowerCase().indexOf(q) : -1; return i < 0 ? esc(nm) : esc(nm.slice(0, i))+"<mark class=\"tm-hl\">"+esc(nm.slice(i, i + q.length))+"</mark>"+esc(nm.slice(i + q.length)); }
function tmTripRow(id, q){ var x = S.trips[id]; if(!x) return ""; var cur = !zsOn() && !tmWorld() && id===S.cur;
  return "<button type=\"button\" class=\"tm-row\" data-act=\"trip\" data-trip=\""+esc(id)+"\" data-frn=\""+esc(tmFrn(id, "now"))+"\" aria-current=\""+cur+"\">"+tmThumb(id)+
    "<span class=\"tm-rn\"><b>"+(isViewerOf(id) ? "<i class=\"tm-oi\">"+ic("eye")+"</i>" : "")+tmHl(x.name||"Reise", q)+"</b><small>"+tmSub(id)+"</small></span>"+(cur ? "<i class=\"ck\">✓</i>" : "")+"</button>"; }
// Als Nächstes: laufende eigene Reise, sonst die nächste geplante
function tmNext(){ var tk = todayKey(), own = tmLists().now.filter(function(id){ var t = S.trips[id]; return t && parseD(t.start) && parseD(t.end); });
  var run = own.filter(function(id){ var t = S.trips[id]; return t.start <= tk && tk <= t.end; })[0]; if(run) return run;
  return own.filter(function(id){ return S.trips[id].start > tk; }).sort(function(a, b){ return S.trips[a].start.localeCompare(S.trips[b].start); })[0] || ""; }
function tmPlanned(t){ var n = 0; Object.keys(t.order||{}).forEach(function(k){ if(k >= t.start && k <= t.end && (t.order[k]||[]).some(function(x){ var p = t.places && t.places[x]; return p && p.k!=="hotel"; })) n++; }); return n; }
function tmHero(id){ var t = S.trips[id], tk = todayKey(), all = stsDays(t.start, t.end) + 1, run = t.start <= tk;
  var sub = run ? "Läuft · Tag "+(stsDays(t.start, tk) + 1)+" von "+all : (function(w){ return (w===1 ? "Morgen" : "In "+w+" Tagen")+" · "+tmPlanned(t)+" von "+all+" Tagen geplant"; })(stsDays(tk, t.start));
  return tmKarte("tm-kn", "Als Nächstes", "", "", "<button type=\"button\" class=\"tm-hero\" data-act=\"trip\" data-trip=\""+esc(id)+"\">"+tmThumb(id).replace("tm-tt", "tm-tt tm-big")+
    "<span class=\"tm-rn\"><b>"+esc(t.name||"Reise")+"</b><small>"+esc(sub)+"</small></span><span class=\"tm-open\">Öffnen</span></button>"); }
// Freunde unterwegs: geteilter Standort und/oder laufende Reise, die ich beobachte (Ferdinand 10.12.: Entwurf B, Reihe seitlich wischbar)
function tmFriends(){ var by = {}, out = [];
  var vis = typeof frlVisible==="function" && FRL && FRL.got ? frlVisible() : [];
  vis.forEach(function(v){ if(!by[v.uid]){ by[v.uid] = {uid:v.uid, v:v}; out.push(by[v.uid]); } });
  tmLists().obs.forEach(function(id){ var t = S.trips[id], m = META[id], u = m && m.owner; if(!u || !t || tripStatus(t)!=="now") return;
    if(!by[u]){ by[u] = {uid:u}; out.push(by[u]); } if(!by[u].trip) by[u].trip = id; });
  return out; }
function tmFriendsHTML(L){ if(!L.length) return "";
  return tmKarte("tm-kf", "Freunde unterwegs", "", "", "<div class=\"tm-frs\" role=\"list\">"+L.map(function(f){ var t = f.trip && S.trips[f.trip], nw = !!(t && typeof obsNew==="function" && obsNew(f.trip).n > 0);
    var sub = t ? (t.name||"Reise") : (f.v && f.v.city) || "Standort geteilt";
    return "<button type=\"button\" class=\"tm-fr"+(nw ? " new" : f.v ? " loc" : "")+"\" role=\"listitem\" data-act=\"tmfr\" data-uid=\""+esc(f.uid)+"\""+(f.trip ? " data-trip=\""+esc(f.trip)+"\"" : "")+" aria-label=\""+esc(chName(f.uid)+" · "+sub)+"\">"+
      "<span class=\"tm-fa\">"+chAv(f.uid, "tm-fav")+(t ? tmThumb(f.trip).replace("tm-tt", "tm-tt tm-fb") : "")+"</span><span class=\"tm-rn\"><b>"+esc(chName(f.uid))+"</b><small>"+esc(sub)+"</small></span></button>"; }).join("")+"</div>"); }
function tmZieleHTML(){ var Z0 = zielIds(); if(!Z0.length) return "";
  return tmKarte("tm-kz", "Ziele", "gemerkte Orte je Stadt", "", "<div class=\"tm-zs\">"+Z0.map(function(id){ var n = zOpenPl(id).length;
    return "<button type=\"button\" class=\"tm-z\" data-act=\"scopeset\" data-ctx=\"map\" data-v=\""+esc(id)+"\" data-frn=\""+esc(tmFrn(id, "z"))+"\" aria-current=\""+(zsOn()===id)+"\"><span class=\"tm-zi\">"+ZBM+"</span><span class=\"tm-rn\"><b>"+esc(S.trips[id].name||"Ziel")+"</b><small>"+n+" gemerkt</small></span></button>"; }).join("")+"</div>"); }
function tmField(){ var ph = tmTab==="all" ? "Reisen suchen" : "Reisen, Ziele, Freunde";
  return "<div class=\"tm-sf\"><label class=\"tm-fld\">"+TMSQ+"<input type=\"search\" class=\"tm-q\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" value=\""+esc(tmQ)+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>"+
    "<button type=\"button\" class=\"tm-abb\" data-act=\"tmabb\""+(tmQ ? "" : " hidden")+">Abbrechen</button></div>"; }
function tmHTML(){
  var zs = zsOn(), w = tmWorld(), all = tmTab==="all", cur = scopeCur("map"), t = !w && cur && cur!==BRW ? S.trips[cur] : null, ob = !!t && !t.ziel && isViewerOf(cur);
  if(tmTab && !all) tmTab = "";
  var L = tmLists(), nT = tmAllIds().length, nF = tmFriends().length;
  var nm = all ? "Alle Reisen" : w ? "Welt" : t ? (t.name || (t.ziel ? "Ziel" : "Reise")) : "Welt";
  var sub = all ? nT+(nT===1 ? " Reise" : " Reisen")+" · neueste zuerst" : w ? [nT+(nT===1 ? " Reise" : " Reisen"), L.z.length ? L.z.length+(L.z.length===1 ? " Ziel" : " Ziele") : "", nF ? nF+" Freunde unterwegs" : ""].filter(Boolean).join(" · ") : !t ? "" : t.ziel ? "Ziel" : ob ? esc(obsSub(cur)) : tstatHTML(t)+esc(t.opt ? "" : " · "+rangeLabel(t.start, t.end));
  var th = all ? "<button type=\"button\" class=\"tm-back\" data-act=\"tmback\" aria-label=\"Zurück\">"+ic("back")+"</button>" : w ? "<span class=\"tm-th tm-glob\">"+ic("globe")+"</span>" : zs ? "<span class=\"tm-th\">"+ZBM+"</span>" : (typeof k2TripThumb==="function" ? k2TripThumb().replace("k2th", "k2th tm-th") : "");
  var h = "<div class=\"tm-grip\" aria-hidden=\"true\"></div><div class=\"tm-top\"><div class=\"tm-cur tm-head"+(ob ? " tm-obs" : "")+(w ? " tm-welt" : "")+"\" aria-current=\"true\">"+th+
    "<span class=\"tm-cn\"><b>"+(ob ? "<i class=\"tm-oi\">"+ic("eye")+"</i>" : "")+"<span class=\"tm-nm\">"+esc(nm)+"</span></b>"+(sub ? "<small>"+sub+"</small>" : "")+"</span>"+
    "<button type=\"button\" class=\"tm-x\" data-act=\"tmcur\" aria-label=\"Schließen\" title=\"Schließen\">×</button></div></div><div class=\"tm-body"+(all ? " tm-allpg" : "")+"\">";
  // Knöpfe dieser Reise – gleich in Ansicht und Planung (Rechte: Beobachter nur Reise-Details)
  var acts = all || w || zs ? "" : acct.user && isViewerOf(S.cur) ? tmRb("opentrip", "", ic("friends", "ii"), "Reise-Details") :
    tmRb("plopen", "", ic("cal", "ii"), "Planer")+tmRb("tmrsp", "", ic("trip", "ii"), "Übersicht", tmAnN(cur))+tmChatBtn(cur);   // Ferdinand 20.12.2026: nur Planer · Übersicht (Reiseseite) · Reisechat; Einstellungen/Ankündigen über die Übersicht
  if(acts) h += "<div class=\"tm-acts\">"+acts+"</div>";
  return h+tmField()+"<div class=\"tm-res"+(tmQ.trim() ? " tm-typing" : "")+"\">"+tmResHTML()+"</div></div>";
}
function tmResHTML(){
  var q = tmQ.trim().toLowerCase(), all = tmTab==="all", w = tmWorld(), L = tmLists();
  if(q){ var out = "", trips = tmAllIds().filter(function(id){ return tmFrn(id, "now").indexOf(q) > -1; });
    if(trips.length) out += "<p class=\"tm-gh\">Reisen</p><div class=\"tm-list\">"+trips.map(function(id){ return tmTripRow(id, q); }).join("")+"</div>";
    if(!all){
      var zz = L.z.filter(function(id){ return tmFrn(id, "z").indexOf(q) > -1; });
      if(zz.length) out += "<p class=\"tm-gh\">Ziele</p><div class=\"tm-list\">"+zz.map(function(id){ return "<button type=\"button\" class=\"tm-row\" data-act=\"scopeset\" data-ctx=\"map\" data-v=\""+esc(id)+"\">"+tmThumb(id)+"<span class=\"tm-rn\"><b>"+tmHl(S.trips[id].name||"Ziel", q)+"</b><small>Ziel · "+zOpenPl(id).length+" gemerkt</small></span></button>"; }).join("")+"</div>";
      var fl = tmFriends(), fby = {}; fl.forEach(function(f){ fby[f.uid] = f; });
      var ff = fl.filter(function(f){ return chName(f.uid).toLowerCase().indexOf(q) > -1 || (f.v && String(f.v.city||"").toLowerCase().indexOf(q) > -1) || (f.trip && S.trips[f.trip] && String(S.trips[f.trip].name||"").toLowerCase().indexOf(q) > -1); });   // nur Freunde, die gerade auf der Karte stehen (Ferdinand 10.12.2026) – Profilsuche ist die andere Suche
      if(ff.length) out += "<p class=\"tm-gh\">Freunde</p><div class=\"tm-list\">"+ff.map(function(f){ var x = fby[f.uid], tt = x && x.trip && S.trips[x.trip];
        var s = tt ? "Unterwegs · "+(tt.name||"Reise") : x && x.v ? "Standort geteilt"+(x.v.city ? " · "+x.v.city : "") : "Freund";
        return "<button type=\"button\" class=\"tm-row\" data-act=\"tmfr\" data-uid=\""+esc(f.uid)+"\""+(x && x.trip ? " data-trip=\""+esc(x.trip)+"\"" : "")+">"+chAv(f.uid, "tm-tt tm-av")+"<span class=\"tm-rn\"><b>"+tmHl(chName(f.uid), q)+"</b><small>"+esc(s)+"</small></span></button>"; }).join("")+"</div>"; }
    return out || "<div class=\"tm-list\"><p class=\"tm-none\">Nichts gefunden</p></div>"; }
  if(all){ var h0 = "", now = L.now, ob = L.obs, past = L.past, yrs = {}, order = [];
    if(now.length) h0 += "<p class=\"tm-gh\">Aktuell und geplant</p><div class=\"tm-list\">"+now.map(function(id){ return tmTripRow(id); }).join("")+"</div>";
    if(ob.length) h0 += "<p class=\"tm-gh\">Beobachtet</p><div class=\"tm-list\">"+ob.map(function(id){ return tmTripRow(id); }).join("")+"</div>";
    past.forEach(function(id){ var y = String(S.trips[id].end || S.trips[id].start || "").slice(0, 4) || "Ohne Datum"; if(!yrs[y]){ yrs[y] = []; order.push(y); } yrs[y].push(id); });
    order.forEach(function(y){ h0 += "<p class=\"tm-gh tm-yh\"><span>"+esc(y)+"</span><span>"+yrs[y].length+"</span></p><div class=\"tm-list\">"+yrs[y].map(function(id){ return tmTripRow(id); }).join("")+"</div>"; });
    return h0 || "<div class=\"tm-list\"><p class=\"tm-none\">Noch keine Reisen</p></div>"; }
  var nx = w ? tmNext() : "", cur = !w && !zsOn() ? S.cur : "";
  var more = L.now.concat(L.obs.filter(function(id){ return tripOpenSt(id); })).filter(function(id){ return id!==nx && id!==cur; }), top3 = more.slice(0, 3), nAll = tmAllIds().length;
  var h = (nx ? tmHero(nx) : "")+tmFriendsHTML(tmFriends());
  // „Alle · n ›“ rechts in der Kopfzeile von „Wechseln“ (Entwurf B), ohne Wechseln-Karte als eigene Karte „Reisen“
  var alle = nAll > 1 ? "<button type=\"button\" class=\"tm-all\" data-act=\"tmall\" aria-label=\"Alle Reisen · "+nAll+"\">Alle · "+nAll+TMCHEV+"</button>" : "";
  if(!w || top3.length) h += tmKarte("tm-kw", w ? "Weitere Reisen" : "Wechseln", "", alle, "<div class=\"tm-list\">"+(w ? "" : "<button type=\"button\" class=\"tm-row tm-wrow\" data-act=\"tmwelt\"><span class=\"tm-tt tm-glob\">"+ic("globe")+"</span><span class=\"tm-rn\"><b>Welt</b><small>Freunde auf der Karte, Reisen anderer</small></span>"+TMCHEV+"</button>")+
    top3.map(function(id){ return tmTripRow(id); }).join("")+"</div>");
  else if(alle) h += tmKarte("tm-kw", "Reisen", "", alle, "");
  h += tmZieleHTML()+"<button type=\"button\" class=\"tm-new\" data-act=\"tripnew\">"+ic("plus")+"<span>Neue Reise</span></button>";
  return h;
}
function tmFrn(id, k){ var x = S.trips[id]; return x ? ((x.name||"")+" "+(k==="z" ? (x.orte||[]).map(function(o){ return o.n||""; }).join(" ") : (x.start||"").slice(0, 4))).toLowerCase() : ""; }
// Seite im Menü wechseln (Hauptteil ⇄ „Alle Reisen“): Inhalt gleitet von rechts bzw. links herein (0,3 s, nur transform/opacity), Kopf bleibt stehen
function tmPage(pg){ tmTab = pg; tmQ = ""; tmRefresh(); var b = $("tripMenu").querySelector(".tm-body"); if(!b) return; b.scrollTop = 0;
  if(!reduceMotion && b.animate) b.animate([{transform:"translateX("+(pg ? 40 : -40)+"px)", opacity:0}, {transform:"none", opacity:1}], {duration:300, easing:"cubic-bezier(.32,.72,0,1)"}); }
// Suchfeld klebt oben: Glasgrund erst, wenn Inhalt darunter durchscrollt (sonst sichtbarer Streifen)
document.addEventListener("scroll", function(e){ var b = e.target; if(b && b.classList && b.classList.contains("tm-body")) $("tripMenu").classList.toggle("tm-scr", b.scrollTop > 2); }, true);
// „Alle Reisen“: Wischen nach rechts führt zurück zum Hauptteil
(function(){ var x0 = 0, y0 = 0, on = false;
  document.addEventListener("touchstart", function(e){ var b = e.target.closest && e.target.closest("#tripMenu .tm-allpg, #tripMenu .tm-top"); on = !!b && tmTab==="all" && e.touches.length===1; if(on){ x0 = e.touches[0].clientX; y0 = e.touches[0].clientY; } }, {passive:true});
  document.addEventListener("touchend", function(e){ if(!on) return; on = false; var t = e.changedTouches[0], dx = t.clientX - x0, dy = t.clientY - y0; if(dx > 70 && Math.abs(dx) > Math.abs(dy)*1.5 && tmTab==="all") tmPage(""); }, {passive:true});
})();
function tmRefresh(){ if(!$("tripMenu").hidden){ $("tripMenu").innerHTML = tmHTML(); tmPh(); placeFloating(); } }
function tmPh(){ if(typeof fillPhotos==="function") fillPhotos($("tripMenu")); }
// Suche im Reise-Menü: filtert die Liste des gewählten Reiters, ohne das Menü neu zu bauen (Tastatur bleibt offen)
document.addEventListener("input", function(e){ var q = e.target; if(!q.classList || !q.classList.contains("tm-q") || !q.closest("#tripMenu")) return;
  tmQ = q.value; var r = $("tripMenu").querySelector(".tm-res"); if(!r) return; r.classList.toggle("tm-typing", !!tmQ.trim()); r.innerHTML = tmResHTML(); tmPh();
  var ab = $("tripMenu").querySelector(".tm-abb"); if(ab) ab.hidden = !tmQ;
  // Feld nach oben an den Rand (Knöpfe der Reise rollen weg), Treffer darunter – das Feld selbst klebt (position:sticky) und springt nicht
  var b = $("tripMenu").querySelector(".tm-body"), sf = $("tripMenu").querySelector(".tm-sf"); if(b && sf) b.scrollTop = tmQ.trim() ? sf.offsetTop - b.offsetTop : 0; });
// Bereich von unten (Entwurf C1): Wegwischen nach unten übernimmt die gemeinsame Funktion WEG (15c-wegwischen.js)
var CHEV = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><path d=\"M4 6l4 4 4-4\"/></svg>";
function renderTop(){
  var t = T(), zs = zsOn(), zt = zs && Z(zs);
  $("tripBtn").innerHTML = zs===BRW ? "<b>Welt</b><span>Keine Reise</span>"+CHEV : zt ? "<b>"+esc(zt.name)+"</b><span>Ziel</span>"+CHEV : (isViewerOf(S.cur) ? "<i class=\"tb-obs\" title=\"Beobachtete Reise\" aria-label=\"Beobachtet\">"+ic("eye")+"</i>" : "")+"<b>"+esc(t.name)+"</b><span>"+esc(t.opt ? "Option" : rangeLabel(t.start,t.end))+"</span>"+CHEV; tripFit(); requestAnimationFrame(tripFit);
  // Reise-Menü (Entwurf H + J, 08.12.): beim Tippen in die Suche nicht neu bauen (Tastatur bleibt offen)
  var tmA = document.activeElement, tmKeep = !$("tripMenu").hidden && tmA && tmA.classList && tmA.classList.contains("tm-q") && $("tripMenu").contains(tmA);
  if(!tmKeep){ $("tripMenu").innerHTML = tmHTML(); tmPh(); }
  var d = dayByKey(cur), r = "";
  if(d && allOn()) r = "<button type=\"button\" class=\"rd-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"b ab\" style=\"--dc:"+allDc()+"\"></span>Alle<span class=\"cnt\">"+days().length+" Tage</span><span class=\"chev\">"+CHEV+"</span></button>";
  else if(d) r = "<button type=\"button\" class=\"rd-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\""+esc(d.title)+" – Tag wechseln\"><span class=\"b"+yel(d)+"\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span>"+d.wd+"<span class=\"cnt\">"+shortD(d.key)+"</span><span class=\"chev\">"+CHEV+"</span></button>";
  $("rail").innerHTML = r;
  $("rail").hidden = !d || !!zs;
  k2Head(); k2Bar();
}
// Menüs schließen, sobald man außerhalb tippt (auch auf Reiter oder Liste)
document.addEventListener("pointerdown", function(e){
  var t = e.target;
  if(!t.closest) return;
  if(t.closest("#mainMenu,#menuBtn,#tripMenu,#tripBtn,#k2trip,#layers,#laySub,#layersBtn,#addMenu,#camBtn,#k2add")) return;
  if(!$("mainMenu").hidden || !$("tripMenu").hidden || !$("layers").hidden || !$("addMenu").hidden) closeMenus();
}, true);
$("menuBtn").addEventListener("click", function(){ var open = $("mainMenu").hidden; closeMenus(); $("mainMenu").hidden = !open; this.setAttribute("aria-expanded", open); placeFloating(); });
$("tripBtn").addEventListener("click", function(){ var open = $("tripMenu").hidden; closeMenus(); $("tripMenu").hidden = !open; this.setAttribute("aria-expanded", open); placeFloating(); });

