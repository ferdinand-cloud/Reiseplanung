/* ---------- Zwischen den Seiten der Leiste wischen (Ferdinand 08.12.2026, Lösung B, Neubau „wie Instagram“) ----------
   Reihenfolge wie die Leiste: Karte · Besucht · Entdecken · Suche · Chats · Mitteilungen · Profil (nur sichtbare Knöpfe).
   Auf den Seiten wechselt waagerechtes Wischen zur Nachbarseite; auf der Karte nur vom rechten Rand (SWP_RAND px).
   Damit es flüssig ist und nie auf einer falschen Seite landet:
   - Nachbarseiten werden vorher still gezeichnet (swpPrep, nach jedem Seitenwechsel im Leerlauf). Beim Wischen wird nichts
     gezeichnet oder kopiert: die echte Seite und die echte Nachbarseite folgen dem Finger 1:1 (transform, einmal je Bild).
   - Beim Loslassen zählt der Schwung der letzten ~100 ms; die Restfahrt dauert je nach Tempo 160–340 ms.
   - Der Zustand der App wechselt erst am Ende der Fahrt, ohne Neuzeichnen (SWP.keep), mit genau dem Ziel der Geste.
     Neue Berührung während der Fahrt: die Fahrt wird sofort zu Ende gebracht, erst dann beginnt die nächste Geste.
   - Die Auswahl in der Leiste gleitet mit dem Finger mit; Kartenknöpfe blenden passend ein/aus.
   Vorrang: Reiter innerhalb einer Seite (FX), Vollbildseiten mit Zurückwischen (SWB), eigene Wischflächen, Eingaben,
   senkrechtes Scrollen. Kein Wechsel bei offenem Bereich von unten auf der Karte, im offenen Chat und am Laptop.
   Neue Seiten der Leiste: in SWP_PG und SWP_R eintragen, ihre Zeichenfunktion prüft SWP.keep. */
var SWP_RAND = 22, SWP = {g:null, quiet:false, keep:"", prep:{}, set:null};
var SWP_PG = {tbMap:"", tbList:"lsView", tbDisc:"dcView", tbSearch:"gsView", tbChat:"chView", bellBtn:"ntView", tbProf:"profView"};
var SWP_R = {lsView:function(){ renderLs(); }, dcView:function(){ renderDc(); }, gsView:function(){ renderGs(true); }, chView:function(){ renderCh(); },
  ntView:function(){ renderNt(); }, profView:function(){ if(profTab==="welt") return false; renderProfile(); }};
function swpTabs(){ var bar = $("tabbar"); if(!bar) return [];
  return Array.prototype.filter.call(bar.querySelectorAll(".tb"), function(b){ return SWP_PG[b.id]!==undefined && !b.hidden && b.offsetWidth && getComputedStyle(b).visibility!=="hidden"; }); }
// aktuelle Seite als Knopf-ID ("" = keine Seite der Leiste, z. B. offener Chat)
function swpNow(){ if(chPage) return chOpen || chNewOn ? "" : "tbChat";
  var k = pgNow(); return k==="prof" ? "tbProf" : k==="nt" ? "bellBtn" : k==="ls" ? "tbList" : k==="dc" ? "tbDisc" : k==="gs" ? "tbSearch" : "tbMap"; }
// Karte frei: kein Bereich von unten, kein Menü, kein Planer
function swpMapFree(){ if(PL.open || sheetState!=="min") return false;
  if(typeof WEG!=="undefined" && WEG.some(function(w){ var el = document.querySelector(w.m); return el && !el.hidden && el.offsetWidth && el.getClientRects().length; })) return false;
  return !document.querySelector("body > .pop:not([hidden]), body > .acctpop:not([hidden]), body > .cfpop:not([hidden])"); }
function swpBlocked(t, root){ if(t.closest("input,textarea,select,[contenteditable],canvas,.maplibregl-map,.wm-box,.swc,.stc,.nt-sw,.ls-sw,.grip,.pv-track,[role=slider],[data-nowisch],#tabbar")) return true;
  for(var n = t; n && n!==root && n!==document.body; n = n.parentElement){ var cs = getComputedStyle(n); if(cs.touchAction==="none") return true;
    if(n.scrollWidth > n.clientWidth + 2 && (cs.overflowX==="auto" || cs.overflowX==="scroll")) return true; }
  return false; }
// Nachbarseiten still vorzeichnen (nur Seiten, die gerade nicht offen sind)
function swpPrep(maxAge){ if(desktop.matches || SWP.g) return; var T = swpTabs(), i = T.indexOf($(swpNow())); if(i < 0) return;
  [T[i-1], T[i+1]].forEach(function(b){ var id = b && SWP_PG[b.id], el = id && $(id); if(!el || !el.hidden) return;
    if(SWP.prep[id] && Date.now() - SWP.prep[id] < (maxAge || 4000) && el.firstChild) return;
    try { if(SWP_R[id]()!==false) SWP.prep[id] = Date.now(); } catch(e){} }); }
function swpSoon(){ clearTimeout(SWP.set); SWP.set = setTimeout(function(){ (window.requestIdleCallback || function(f){ setTimeout(f, 1); })(function(){ swpPrep(); }, {timeout:800}); }, 350); }
// Kartenknöpfe und Planung: beim Hineinwischen einer Seite über die Karte ausblenden (wie body.profopen), beim Hinauswischen einblenden
var SWP_MAPUI = ["sheet", "sheetOpen", "rail", "card", "edgeBtn", "mapnote", "attr"];

(function(){ var s = null, raf = 0, lastDx = 0;
  // still umschalten: ohne Einblenden (FX) und ohne Seiten-Animationen – aber ohne swbQuiet, dessen Klasse an <body> alle Stile neu berechnen ließe
  function quiet(fn){ var rm = reduceMotion; SWP.quiet = true; reduceMotion = true; FX.hold(1); try { fn(); } finally { FX.hold(-1); reduceMotion = rm; SWP.quiet = false; } }
  function mapUi(){ return SWP_MAPUI.map(function(id){ return $(id); }).concat([].slice.call(document.querySelectorAll(".ctrl,.navtools,.k2dock"))).filter(Boolean); }
  var dim = null; function dimEl(){ if(!dim){ dim = document.createElement("div"); dim.className = "swp-dim"; dim.setAttribute("aria-hidden", "true"); dim.hidden = true; document.body.appendChild(dim); } return dim; }
  // Geste beginnt (Richtung steht fest): nur Klassen setzen und die vorbereitete Nachbarseite sichtbar machen
  function begin(dir){ var T = swpTabs(), from = $(s.from), i = T.indexOf(from), j = i + dir;
    var to = j >= 0 && j < T.length ? T[j] : null;   // null = Rand (Gummiband)
    var cur = SWP_PG[s.from] ? $(SWP_PG[s.from]) : null, nw = to && SWP_PG[to.id] ? $(SWP_PG[to.id]) : null;
    if(nw && !nw.firstChild){ try { SWP_R[nw.id](); SWP.prep[nw.id] = Date.now(); } catch(e){} }
    var g = {dir:dir, from:from, to:to, cur:cur, nw:nw, w:innerWidth, ui:null, map:!cur || (to && !nw), bar:$("tabbar"), pill:$("tbPill")};
    if(g.bar){ var fr = from.offsetLeft, fw = from.offsetWidth; g.p0 = {x:fr, w:fw}; g.p1 = to ? {x:to.offsetLeft, w:to.offsetWidth} : g.p0; g.bar.classList.add("swp"); }
    if(nw){ quiet(function(){ nw.hidden = false; }); nw.classList.add("swp-mv"); if(!cur) nw.classList.add("swp-over"); nw.style.transform = "translate3d("+(dir * g.w)+"px,0,0)"; }
    if(cur){ cur.classList.add("swp-mv"); if(to && !nw) cur.classList.add("swp-over"); }
    if(g.map && to){ g.ui = mapUi(); document.body.classList.remove("profopen"); var d = dimEl(); d.hidden = false; d.style.zIndex = String((parseInt(getComputedStyle(nw || cur).zIndex, 10) || 21) - 1);
      g.dim = d; g.ui.forEach(function(e){ e.style.transition = "none"; }); }
    s.g = SWP.g = g; swpDeco(g, 0); return true; }
  function paint(){ raf = 0; var g = s && s.g; if(!g) return; var d = lastDx, w = g.w, p = Math.min(1, Math.abs(d) / w);
    if(!g.to) d = d * 0.28;   // Rand: Gummiband
    if(g.cur) g.cur.style.transform = "translate3d("+d.toFixed(1)+"px,0,0)";
    if(g.nw) g.nw.style.transform = "translate3d("+(g.dir * w + d).toFixed(1)+"px,0,0)";
    swpDeco(g, g.to ? p : 0); }
  // Auswahl in der Leiste, Abdunkeln und Kartenknöpfe passend zum Fortschritt p (0 = Start, 1 = Ziel)
  // Färbung (gefülltes Symbol, .on) wechselt mit der Glaskugel, nicht erst nach dem Seitenwechsel (Ferdinand 11.12.2026):
  // während des Ziehens bei mehr als halbem Weg (Kugel näher am Ziel), beim Loslassen sofort aufs Ergebnis – wie beim Antippen.
  // Der echte Zustand (navActive) wird am Ende der Fahrt gesetzt; nur die Klasse wechselt vorher.
  function swpDeco(g, p){ if(g.to && g.from){ var tg = p >= 0.5; if(g.to.classList.contains("on")!==tg){ g.to.classList.toggle("on", tg); g.from.classList.toggle("on", !tg); } }
    if(g.pill && g.p0){ g.pill.style.setProperty("--x", (g.p0.x + (g.p1.x - g.p0.x) * p).toFixed(1)+"px"); g.pill.style.width = (g.p0.w + (g.p1.w - g.p0.w) * p).toFixed(1)+"px"; }
    if(g.dim){ var a = g.nw ? p : 1 - p; g.dim.style.opacity = a.toFixed(3); }
    if(g.ui){ var o = g.nw ? 1 - p : p; g.ui.forEach(function(e){ e.style.opacity = o.toFixed(3); }); } }
  // Restfahrt mit dem Schwung des Fingers; am Ende Zustand umstellen (ohne Neuzeichnen) und aufräumen
  function settle(go, v){ var g = s.g; s = null; if(!g) return; SWP.g = g; var w = g.w, d0 = g.to ? lastDx : lastDx * 0.28;
    var end = go ? -g.dir * w : 0, rest = Math.abs(end - d0), sp = Math.max(Math.abs(v), 1.1);
    var ms = Math.round(Math.max(160, Math.min(340, rest / sp))), ease = "cubic-bezier(.22,.75,.25,1)", t0 = performance.now();
    var els = [g.cur, g.nw].filter(Boolean);
    els.forEach(function(e){ e.style.transition = "transform "+ms+"ms "+ease; });
    if(g.pill){ g.pill.style.transition = "transform "+ms+"ms "+ease+", width "+ms+"ms "+ease; }
    if(g.dim) g.dim.style.transition = "opacity "+ms+"ms "+ease; if(g.ui) g.ui.forEach(function(e){ e.style.transition = "opacity "+ms+"ms "+ease; });
    void document.body.offsetWidth;
    if(g.cur) g.cur.style.transform = "translate3d("+end+"px,0,0)";
    if(g.nw) g.nw.style.transform = "translate3d("+(g.dir * w + end)+"px,0,0)";
    swpDeco(g, go ? 1 : 0);
    if(go && navigator.vibrate) navigator.vibrate(5);
    g.done = function(){ if(g.fin) return; g.fin = true; clearTimeout(g.tm); if(SWP.g===g) SWP.g = null;
      if(go){ var id = g.nw && g.nw.id, fresh = id && SWP.prep[id] && Date.now() - SWP.prep[id] < 15000;
        SWP.keep = fresh ? id : ""; try { quiet(function(){ g.to.click(); }); } finally { SWP.keep = ""; } }
      else if(g.nw) quiet(function(){ g.nw.hidden = true; });
      els.forEach(function(e){ e.style.transition = ""; e.style.transform = ""; e.classList.remove("swp-mv", "swp-over"); });
      if(g.dim){ g.dim.hidden = true; g.dim.style.transition = ""; g.dim.style.opacity = ""; }
      if(g.ui) g.ui.forEach(function(e){ e.style.transition = ""; e.style.opacity = ""; });
      if(g.bar) g.bar.classList.remove("swp"); if(g.pill){ g.pill.style.transition = ""; }
      navActive(); if(go) swpSoon(); };
    g.tm = setTimeout(g.done, ms + 30); g.ms = ms; g.t0 = t0; }
  function swpFinishNow(){ var g = SWP.g; if(g && g.done) g.done(); }
  SWP.finishNow = swpFinishNow;

  document.addEventListener("touchstart", function(e){ if(s && s.g){ settle(false, 0); } s = null; if(e.touches.length!==1 || desktop.matches || document.body.classList.contains("dcfull")) return;   // Entdecken-Vollbild: raus nur per Knopf (Punkt 7)
    var t = e.touches[0], tg = e.target;
    // noch in Fahrt: erst zu Ende bringen, dann die neue Geste – auf der Seite, die jetzt unter dem Finger liegt
    if(SWP.g){ swpFinishNow(); tg = document.elementFromPoint(t.clientX, t.clientY) || tg; } if(!tg || !tg.closest || SWB.g || swbTop(tg))return;
    var from = swpNow(); if(!from) return; var root = SWP_PG[from] ? $(SWP_PG[from]) : null;
    if(!root){ // Karte: nur vom rechten Rand, nur auf der freien Karte
      if(t.clientX < innerWidth - SWP_RAND || !swpMapFree() || !tg.closest("#map") || tg.closest("button,a,[data-act],[role=button]")) return;
      s = {x:t.clientX, y:t.clientY, from:from, mode:0, map:true, v:[[e.timeStamp, t.clientX]]};
      e.stopPropagation(); swpPrep(15000); return; }   // die Karte bekommt diese Berührung nicht (sie würde sonst mitwandern)
    if(!root.contains(tg))return;
    // iOS-Rand (BEWEGUNG.md Block 3 Nr. 10, Ferdinand 11.12.2026 IMG_3433): Nach einem geöffneten Chat steht ein Verlaufseintrag – am linken Rand
    // startete dann zusätzlich die Zurück-Geste von iOS (Safari und Home-Bildschirm-App) und schob ihr Bild der vorigen Seite mit: zwei Gesten,
    // Seite doppelt, Texte übereinander. Darum am Rand immer selbst wischen (außer auf Knöpfen, sonst ginge das Antippen verloren).
    if(t.clientX < 24 && e.cancelable && !tg.closest("button,a,[data-act],[role=button]")) e.preventDefault();
    if(swpBlocked(tg, root))return;
    // Chat-Übersicht: Zeilen haben eigene Gesten (Ungelesen, Mehr, Archivieren) → Seitenwechsel dort nur vom Rand (Ferdinand 09.12.2026, Punkt 7)
    if(tg.closest(".ch-list .ls-row, .chf-row") && t.clientX >= SWP_RAND && t.clientX <= innerWidth - SWP_RAND) return;
    s = {x:t.clientX, y:t.clientY, from:from, mode:0, v:[[e.timeStamp, t.clientX]]}; }, {passive:false, capture:true});
  document.addEventListener("touchmove", function(e){ if(!s) return; if(e.touches.length!==1){ if(s.g) settle(false, 0); s = null; return; }
    // Zeit des Ereignisses (Finger), nicht der Verarbeitung: hängt der Ablauf kurz, bleibt der Schwung richtig
    var t = e.touches[0], dx = t.clientX - s.x, dy = t.clientY - s.y, now = e.timeStamp;
    if(s.map) e.stopPropagation();
    if(!s.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return;
      // senkrecht oder Seite scrollt schon (Ereignis nicht mehr abbrechbar): nicht wischen
      if(Math.abs(dx) < Math.abs(dy) * 1.2 || !e.cancelable){ s = null; return; }
      var dir = dx < 0 ? 1 : -1;
      if(s.map && dir < 0){ s = null; return; }
      if(!s.map && FX.tabCan(dir)){ s = null; return; }   // erst die Reiter der Seite
      FX.tabStop(); begin(dir); s.mode = 1; s.x0 = s.x; s.x = t.clientX; dx = 0; }
    if(e.cancelable) e.preventDefault();
    s.v.push([now, t.clientX]); while(s.v.length > 2 && now - s.v[0][0] > 100) s.v.shift();
    lastDx = s.g.dir > 0 ? Math.min(0, dx) : Math.max(0, dx); s.fx = t.clientX - s.x0;   // fx: ganzer Weg des Fingers (mit Anlauf)
    if(!raf) raf = requestAnimationFrame(paint); }, {passive:false, capture:true});
  function end(e, cancel){ if(!s) return; if(s.map) e.stopPropagation(); if(s.mode!==1 || !s.g){ s = null; return; }
    if(e.cancelable) e.preventDefault(); if(raf){ cancelAnimationFrame(raf); raf = 0; } paint();
    var a = s.v[0], b = s.v[s.v.length - 1], dt = b[0] - a[0], v = dt > 10 ? (b[1] - a[1]) / dt : 0;   // px/ms, negativ = nach links
    if(e.timeStamp - b[0] > 120) v = 0;   // Finger stand vor dem Loslassen still
    var g = s.g, w = g.w, along = -g.dir * v, proj = Math.max(0, -g.dir * (s.fx || 0)) + along * 200;   // Weg in Richtung des Ziels inkl. Schwung
    // touchcancel (Punkt 2, Ferdinand 09.12.2026: „nach vollem Wisch erscheint die Seite und springt zurück“): iOS bricht eine lange Geste
    // oft mit touchcancel statt touchend ab (Finger am Bildschirmrand, System übernimmt). Der Weg ist dann trotzdem gewischt → gleiche Schwelle
    // nach Lage (halber Weg), nur ohne Schwung. Vorher hieß jedes touchcancel „zurück“.
    var go = !!g.to && (cancel ? Math.abs(lastDx) > w * WISCH.half : wischGo(Math.abs(lastDx), w, along));   // REGEL Wisch-Schwelle (R6-4): halber Weg oder Schwung
    SWP.last = {go:go, dx:Math.round(lastDx), v:+v.toFixed(2), to:g.to ? g.to.id : "", end:cancel ? "cancel" : "end"};   // für Tests
    settle(go, v); }
  document.addEventListener("touchend", function(e){ end(e, false); }, {passive:false, capture:true});
  document.addEventListener("touchcancel", function(e){ end(e, true); }, {capture:true});
  window.addEventListener("load", function(){ setTimeout(swpPrep, 1500); });
})();
