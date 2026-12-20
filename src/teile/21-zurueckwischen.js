/* ---------- Zurückwischen auf Vollbildseiten (Regel Ferdinand 07.12.2026) ----------
   Auf jeder Seite ohne Leiste (Vollbild) bringt Wischen von links nach rechts eine Ebene zurück – Schritt für Schritt,
   bis wieder eine Seite mit Leiste zu sehen ist. Wie beim Chat (08-chat.js, eigenes Wischen): die obere Seite folgt dem Finger,
   die Seite darunter steht fest und ist schon zu sehen.
   Ablauf: Sobald die Geste waagerecht nach rechts geht, wird eine Kopie der oberen Seite gelegt und still (ohne Übergänge)
   ihr eigener Zurück-Knopf gedrückt – darunter liegt damit die echte vorige Seite. Die Kopie folgt dem Finger; beim Loslassen
   fährt sie nach rechts weg oder zurück (dann wird der Zustand von vorher wiederhergestellt).
   Neue Vollbildseiten: mit swbAdd() eintragen (Element, offen?, Zurück-Knopf, Zustand merken/wiederherstellen) und
   im Test „Regel: Zurückwischen …“ ergänzen. Der offene Chat hat sein eigenes Wischen (Übersicht darunter, Antworten-Geste). */
var SWB = {L:[], g:null};
function swbAdd(o){ SWB.L.push(o); }
// Seite deckt den ganzen Bildschirm (am Laptop liegen manche Seiten neben der Karte, dort gibt es die Leiste)
function swbFull(el){ if(!el || el.hidden || !el.isConnected) return false; var r = el.getBoundingClientRect();
  return r.left <= 1 && r.top <= 1 && r.width >= innerWidth - 1 && r.height >= innerHeight - 1 && getComputedStyle(el).visibility!=="hidden"; }
// Zustand ohne Übergänge umstellen (Seiten-JS prüft reduceMotion, FX blendet nichts ein, CSS-Übergänge aus)
function swbQuiet(fn){ var rm = reduceMotion, b = document.body; reduceMotion = true; FX.hold(1); b.classList.add("swb-q");
  try { fn(); } finally { void b.offsetWidth; b.classList.remove("swb-q"); FX.hold(-1); reduceMotion = rm; } }
function swbBtn(L){ var bs = L.el().querySelectorAll(L.btn); for(var i = 0; i < bs.length; i++){ if(bs[i].offsetWidth && !bs[i].closest("[hidden],.chi-gh,.acpg-gh,.acpg-bg")) return bs[i]; } return null; }
// Kopie der Seite: gleiche Klassen (und die ID des Wurzelelements für die Gestaltung), Eingaben und Scrollstellen wie im Original
function swbGhost(el){ var g = el.cloneNode(true), all = el.querySelectorAll("*"), gal = g.querySelectorAll("*"), sc = [];
  g.removeAttribute("hidden"); g.classList.remove("fx-in", "fx-fade", "chi-fwd"); g.classList.add("swb-gh"); g.setAttribute("aria-hidden", "true"); g.inert = true;
  for(var i = 0; i < all.length && i < gal.length; i++){ var o = all[i], n = gal[i]; if(n.id) n.removeAttribute("id"); if(n.hasAttribute("for")) n.removeAttribute("for");
    n.classList.remove("acpg-fwd"); if(o.scrollTop || o.scrollLeft) sc.push([n, o.scrollTop, o.scrollLeft]);
    if(o.tagName==="INPUT" || o.tagName==="TEXTAREA"){ try { if(o.type==="checkbox" || o.type==="radio") n.checked = o.checked; else if(o.type!=="file") n.value = o.value; } catch(e){} } }
  return {el:g, sc:sc, top:el.scrollTop, z:getComputedStyle(el).zIndex}; }
// Wo die Geste nicht zurückführt: Eingaben, Karten, Schieber, Griffe (touch-action:none), Zeilen mit eigenem Wischen, waagerecht gescrollte Leisten
function swbBlocked(t, root, edge){ if(t.closest("input,textarea,select,[contenteditable],canvas,.maplibregl-map,[role=slider],.swc,.stc,.nt-sw,.ls-sw")) return true;
  for(var n = t; n && n!==root; n = n.parentElement){ var cs = getComputedStyle(n); if(cs.touchAction==="none") return true;
    if(!edge && n.scrollLeft > 0 && (cs.overflowX==="auto" || cs.overflowX==="scroll")) return true; }
  return false; }
function swbTop(t){ for(var i = 0; i < SWB.L.length; i++){ var L = SWB.L[i], el = L.el(); if(el && L.on() && el.contains(t) && swbFull(L.full ? L.full() : el)) return L; } return null; }

/* Die Vollbildseiten (obere zuerst) */
swbAdd({id:"story", el:function(){ return $("stPop"); }, on:function(){ return !!STED && !STED.img && !STED.fs; }, btn:"[data-act=stclose]",
  snap:function(){ var c = Object.assign({}, STED), el = $("stPop"), st = (el.querySelector(".stpg-body")||{}).scrollTop || 0;
    return function(){ STED = c; var e = stEl(); clearTimeout(e.__t); e.hidden = true; stRender(); e.classList.add("on"); var b = e.querySelector(".stpg-body"); if(b) b.scrollTop = st; }; }});
swbAdd({id:"pfo", el:function(){ return $("pfoView"); }, on:function(){ return !!PFO; }, btn:".chi-top > .chi-x",
  snap:function(){ var p = PFO, tr = p.trip, ps = p.sc, el = $("pfoView"), st = el.scrollTop;
    return function(){ var e = pfoEl(); PFO = p; p.trip = tr; p.sc = ps; e.hidden = false; e.classList.add("on"); clearTimeout(e.__t); pfoRender(); e.scrollTop = st; }; }});
swbAdd({id:"reiseseite", el:function(){ return $("rspView"); }, on:function(){ return !!RSP; }, btn:".chi-top > .chi-x[data-act=rspclose]",
  snap:function(){ var id = RSP.id, st = $("rspView").scrollTop; return function(){ rspOpen(id); var e = $("rspView"); e.scrollTop = st; }; }});
swbAdd({id:"zielseite", el:function(){ return $("zsView"); }, on:function(){ return !!(zOpen && $("zsView") && !$("zsView").hidden); }, btn:".chi-top > .chi-x",
  snap:function(){ var z = zOpen, sv = zSetV, al = zAll, st = $("zsView").scrollTop; return function(){ zOpen = z; zSetV = sv; zAll = al; profTab = "ziele"; if(!profOpen) openProfile(); else renderProfile(); var e = $("zsView"); if(e) e.scrollTop = st; }; }});
swbAdd({id:"chinfo", el:function(){ return $("chInfo"); }, on:function(){ return !!CHI; }, btn:".chi-top > .chi-x",
  snap:function(){ var c = Object.assign({}, CHI), el = $("chInfo"), st = el.scrollTop;
    return function(){ if(!CHI){ if(chOpen!==c.cid) return; chiOpen(); } Object.assign(CHI, c); chiRender(); var e = $("chInfo"); clearTimeout(e.__t); e.scrollTop = st; }; }});
swbAdd({id:"konto", el:function(){ return $("acctPop"); }, on:function(){ return accIsPg(accView) && $("acctPop").classList.contains("acpg") && !$("acctPop").classList.contains("acpg-sub"); },
  full:function(){ return $("acctPop").querySelector(":scope > .ag-card.ag-pg"); }, btn:".ag-pgtop > .chi-x",
  snap:function(){ var v = accView, stk = ACCSTK.slice(), scs = Object.assign({}, ACCSC), c = $("acctPop").querySelector(":scope > .ag-card"), st = c ? c.scrollTop : 0;
    return function(){ accView = v; openSettings(); ACCSTK = stk; ACCSC = scs; var c1 = $("acctPop").querySelector(":scope > .ag-card"); if(c1) c1.scrollTop = st; }; }});
swbAdd({id:"planer", el:function(){ return $("plView"); }, on:function(){ return PL.open; }, btn:"[data-act=plclose]",
  snap:function(){ var s = {v:PL.v, from:PL.from, q:PL.q, ir:PL.ir, leg:PL.leg}, st = $("plView").scrollTop;
    return function(){ if(!PL.open) plOpen(s.v); Object.assign(PL, s); plRender(); $("plView").scrollTop = st; }; }});

(function(){ var G = null, x0 = 0, y0 = 0, t0 = 0, dx = 0, mode = 0, L = null, edge = false, P = [];
  var standalone = function(){ return (window.matchMedia && matchMedia("(display-mode: standalone)").matches) || navigator.standalone; };
  // Geste beginnt: Kopie über die Seite legen, darunter still eine Ebene zurück
  function begin(){ var el = L.el(), b = swbBtn(L); if(!b) return false;
    var gh = swbGhost(el), redo = L.snap(); swbQuiet(function(){ b.click(); });
    var dim = document.createElement("div"); dim.className = "swb-dim"; dim.setAttribute("aria-hidden", "true"); dim.style.zIndex = gh.z;
    gh.el.style.zIndex = gh.z; document.body.appendChild(dim); document.body.appendChild(gh.el);
    gh.el.scrollTop = gh.top; gh.sc.forEach(function(s){ s[0].scrollTop = s[1]; s[0].scrollLeft = s[2]; });
    G = {gh:gh.el, dim:dim, redo:redo}; SWB.g = G;
    // Effekte R6-2: die Seite darunter liegt ~30 % links und kommt mit dem Finger zurück (wie iOS)
    var un = !reduceMotion && underLayer(gh.el); if(un && un!==dim){ G.un = un; un.style.translate = (-UNDER_X * innerWidth).toFixed(1)+"px 0"; }
    return true; }
  function move(d){ if(!G) return; G.gh.style.translate = d+"px 0"; G.dim.style.opacity = Math.max(0, 1 - d / innerWidth).toFixed(3);
    if(G.un) G.un.style.translate = (-UNDER_X * (innerWidth - d)).toFixed(1)+"px 0"; }
  function finish(go){ var g = G; G = null; mode = 0; L = null; if(!g) return; var w = innerWidth;
    g.gh.classList.add("swb-end"); g.dim.classList.add("swb-end"); void g.gh.offsetWidth;
    g.gh.style.translate = (go ? w : 0)+"px 0"; g.dim.style.opacity = go ? "0" : "1";
    if(g.un){ var un = g.un; un.style.transition = "translate .22s cubic-bezier(.2,.8,.2,1)"; un.style.translate = go ? "0px 0" : (-UNDER_X * w).toFixed(1)+"px 0";
      setTimeout(function(){ un.style.transition = ""; un.style.translate = ""; }, 250); }
    setTimeout(function(){ if(!go) swbQuiet(function(){ try { g.redo(); } catch(e){} }); g.gh.remove(); g.dim.remove(); if(SWB.g===g) SWB.g = null; }, 240); }
  document.addEventListener("touchstart", function(e){ mode = 0; L = null; if(G || e.touches.length!==1) return; var t = e.touches[0];
    L = swbTop(e.target); if(!L){ mode = -1; return; } edge = t.clientX < 24;
    if(swbBlocked(e.target, L.el(), edge)){ mode = -1; L = null; return; }
    // Safari-Rand: Safaris eigene Zurück-Geste verschöbe die Seite darunter mit – dort selbst wischen (außer auf Knöpfen, sonst ginge das Antippen verloren)
    if(edge && e.cancelable &&   /* auch in der Home-Bildschirm-App: iOS hat die Zurück-Geste dort ebenfalls (IMG_3391) */
       !(e.target.closest && e.target.closest("button,a,[data-act],[role=button]"))) e.preventDefault();
    x0 = t.clientX; y0 = t.clientY; t0 = Date.now(); dx = 0; P = []; tgOn(e.target); }, {passive:false, capture:true});
  // Das Zurück baut die Seite um – der berührte Knoten ist danach losgelöst und seine Ereignisse erreichen document nicht mehr.
  // Darum hängen die Handler zusätzlich direkt am berührten Element (doppelte Ereignisse werden übersprungen).
  var tg = null;
  function tgOff(){ if(tg){ tg.removeEventListener("touchmove", onMove, {passive:false}); tg.removeEventListener("touchend", onEnd); tg.removeEventListener("touchcancel", onCancel); tg = null; } }
  function tgOn(el){ tgOff(); if(!el || !el.addEventListener) return; tg = el; el.addEventListener("touchmove", onMove, {passive:false}); el.addEventListener("touchend", onEnd); el.addEventListener("touchcancel", onCancel); }
  function onMove(e){ if(e.__swb) return; e.__swb = 1; if(mode < 0 || !L) return; var t = e.touches[0], ddx = t.clientX - x0, ddy = t.clientY - y0;
    if(!mode){ if(Math.abs(ddy) > 10 && Math.abs(ddy) > Math.abs(ddx)){ mode = -1; return; }
      if(ddx < -10){ mode = -1; return; }
      if(!(ddx > 12 && ddx > Math.abs(ddy) * 1.5)) return;
      if(!edge && FX.tabPrev()){ mode = -1; return; }   // Reiter links daneben: Reiter wechseln statt zurück
      FX.tabStop(); if(!begin()){ mode = -1; return; } mode = 1; x0 = t.clientX; }
    if(e.cancelable) e.preventDefault();
    dx = Math.max(0, t.clientX - x0); move(dx);
    var now = Date.now(); P.push([now, dx]); while(P.length > 2 && now - P[0][0] > 100) P.shift(); }
  document.addEventListener("touchmove", onMove, {passive:false, capture:true});
  // REGEL Wisch-Schwelle (R6-4): halber Weg oder Schwung; Tempo aus den letzten 100 ms (Finger stand still → 0)
  function end(cancel){ if(mode!==1){ mode = 0; L = null; return; } var w = innerWidth, a = P[0], z = P[P.length - 1];
    var v = a && z && z[0] > a[0] && Date.now() - z[0] < 120 ? (z[1] - a[1]) / (z[0] - a[0]) : 0;
    finish(cancel ? dx > w * WISCH.half : wischGo(dx, w, v)); }   // touchcancel von iOS: nach Weg entscheiden (Punkt 2, 09.12.)
  function onEnd(e){ if(e.__swb) return; e.__swb = 1; tgOff(); if(mode===1 && e.cancelable) e.preventDefault(); end(false); }
  function onCancel(e){ if(e.__swb) return; e.__swb = 1; tgOff(); end(true); }
  document.addEventListener("touchend", onEnd, {passive:false, capture:true}); document.addEventListener("touchcancel", onCancel, {capture:true});
})();

/* ---------- Verlauf: Zurück führt dorthin, wo man herkam (Regel Ferdinand 07.12.2026) ----------
   Nicht zur „logischen“ Elternseite: Wer z. B. aus dem Profil „Profil bearbeiten“ öffnet, kommt mit Zurück (Pfeil oder Wischen)
   wieder aufs Profil, nicht auf die Konto-Hauptseite. Seiten, die beim Öffnen die vorige Seite schließen (Chat, Planer),
   merken sich mit pgFrom() die Seite mit Leiste, die offen war, und öffnen sie beim Zurück mit pgBack() still wieder. */
var PGV = {prof:"profView", nt:"ntView", ls:"lsView", dc:"dcView", gs:"gsView"};
function pgNow(){ return profOpen ? "prof" : ntPage ? "nt" : lsPage ? "ls" : dcPage ? "dc" : gsPage ? "gs" : ""; }
// {to, pg:Seite ("map" = Karte), sc:Scrollstelle, html/cls: Bild der Seite für die Unterlage beim Wischen (nicht bei sehr großen Seiten)}
/* Ausgangslage auf der Karte (Regel VERLAUF allgemein, Ferdinand 08.12.2026: „nicht jedes Beispiel einzeln“): offene Bereiche von unten mit Höhe,
   Reiter (Plan/Gemerkt), Tag, Scrollstand, Reise-Menü (Filter, Scrollstand), Ortskarte und Kartenausschnitt. pgFrom() merkt sie, wenn man von der Karte
   aus eine Seite öffnet (Planer, Chat …); pgBack() stellt sie wieder her. Neue Seiten: beim Öffnen pgFrom(), beim Schließen pgBack(). */
function mapSnap(){ var b = $("body"), tm = $("tripMenu"), tmb = tm && (tm.querySelector(".tm-body") || tm);
  return {sh:sheetState, tab:tab, cur:cur, bsc:b ? b.scrollTop : 0, tm:!!tm && !tm.hidden, tmTab:tmTab, tmsc:tmb ? tmb.scrollTop : 0, sel:sel,
    cam:map ? {center:map.getCenter(), zoom:map.getZoom(), bearing:map.getBearing(), pitch:map.getPitch()} : null}; }
/* Zurück an eine Stelle: Was wieder aufgeht (Reise-Menü), steht sofort da und fährt nicht neu von unten ein (Ferdinand 20.12.2026, IMG_3586:
   „direkt diese Ansicht wieder da, nicht dass das Menü erst wieder hochfährt“). Die Einfahr-Animation ruht, bis das Element wieder zu ist;
   das nächste echte Öffnen fährt wie immer. */
function fxStill(el){ if(!el) return; el.style.setProperty("animation", "none", "important"); el.setAttribute("data-fxrest", ""); el.setAttribute("data-fxstill", "");
  if(el.__fxsMo) return; el.__fxsMo = new MutationObserver(function(){ if(!el.hidden || !el.hasAttribute("data-fxstill")) return;
    el.removeAttribute("data-fxstill"); el.removeAttribute("data-fxrest"); el.style.removeProperty("animation"); });
  el.__fxsMo.observe(el, {attributes:true, attributeFilter:["hidden"]}); }
function mapRestore(m, noCam){ if(!m) return;
  if(m.tab!==tab || m.cur!==cur){ if(m.tab!=="trip") tab = m.tab; if(!m.cur || dayByKey(m.cur) || m.cur==="all") cur = m.cur; renderSheet(); }
  if(!desktop.matches && m.sh!==sheetState) setSheet(m.sh);
  var b = $("body"); if(b){ b.scrollTop = m.bsc; requestAnimationFrame(function(){ b.scrollTop = m.bsc; }); }
  if(m.sel && m.sel!==sel && (m.sel==="poi" || P(m.sel))) select(m.sel);
  if(m.tm && $("tripMenu").hidden){ var tm = $("tripMenu"); tmTab = m.tmTab; tmQ = ""; tmSq = false; tm.innerHTML = tmHTML(); tmPh(); fxStill(tm); tm.hidden = false; $("tripBtn").setAttribute("aria-expanded", true); placeFloating();
    var tmb = tm.querySelector(".tm-body") || tm; tmb.scrollTop = m.tmsc; requestAnimationFrame(function(){ tmb.scrollTop = m.tmsc; }); }
  if(m.cam && map && !noCam) setTimeout(function(){ map.easeTo(Object.assign({duration:450}, m.cam)); }, 40); }
function pgFrom(to){ var k = pgNow() || "map", el = PGV[k] && $(PGV[k]), big = !el || el.getElementsByTagName("*").length > 2500 || el.getElementsByTagName("img").length > 30 || k==="dc";
  return {to:to || null, pg:k, ms:k==="map" ? RETNOW || mapSnap() : null, rs:k==="prof" && RSP ? RSP.id : "", rsc:RSP ? ($("rspView")||{}).scrollTop || 0 : 0, sc:el ? el.scrollTop : 0, html:el && !big ? el.innerHTML : "", cls:el ? el.className : ""}; }
function pgBack(b){ if(!b || !b.pg) return; if(b.acc) setTimeout(function(){ accReturn(b.acc); }, 0); if(b.pg==="map"){ mapRestore(b.ms); return; }
  swbQuiet(function(){ if(b.pg==="prof") openProfile(); else if(b.pg==="nt") openNtPage(); else if(b.pg==="ls") openLsPage(); else if(b.pg==="dc") openDcPage(); else if(b.pg==="gs") openGsPage(); });
  var el = $(PGV[b.pg]); if(el) el.scrollTop = b.sc || 0;
  // Reiseseite lag über dem Profil (09g-reiseseite.js): wieder öffnen
  if(b.pg==="prof" && b.rs && rspOk(b.rs)){ swbQuiet(function(){ rspOpen(b.rs); }); var re = $("rspView"); if(re) re.scrollTop = b.rsc || 0; } }

/* Allgemeine Rückkehr (Regel VERLAUF, Ferdinand 08.12.2026): Öffnet ein Tipp auf der Karte etwas Großes (Seite, Bereich von unten, Pop-up)
   und schließt dabei das Reise-Menü oder klappt den Tagesplan-Bereich ein, merkt sich RETW die Lage vorher. Sobald alles, was dieser Tipp
   geöffnet hat, wieder zu ist (×, Zurück, Wischen …) und man nicht auf eine andere Seite gewechselt ist, kommt die Lage zurück –
   ohne dass jede Funktion es einzeln können muss. Gilt nur für Dinge direkt unter <body>, die über [hidden] ein- und ausgeblendet werden. */
var RETW = [], retTok = 0;
/* Lage VOR dem laufenden Tipp (merkt der Klick-Abhörer unten, bevor die Aktion Menüs schließt): Seiten, die im selben Tipp aufgehen (Planer aus dem
   Reise-Menü), merken damit das offene Menü und stellen es beim Zurück sofort wieder her, nicht erst über RETW Bilder später (Ferdinand 20.12.2026). */
var RETNOW = null;
function retLost(m){ return (m.tm && $("tripMenu").hidden) || (!desktop.matches && m.sh!=="min" && sheetState==="min"); }
function retBig(el){ if(!el || el.hidden || el.id==="tripMenu" || el.id==="sheet") return false; var r = el.getBoundingClientRect(); return r.height > innerHeight * 0.2 && r.width > 0; }
function retCheck(){ RETW = RETW.filter(function(w){ if(w.els.some(function(el){ return !el.hidden && el.isConnected; })) return true;
  // hat das Schließen selbst woandershin geführt (z. B. Planer › „Tag auf der Karte planen“), gilt das Ziel dieser Aktion
  var nav = w.p.tab!==tab || w.p.cur!==cur || w.p.sh!==sheetState;
  // läuft eine Navigation, bleibt alles zu: „Los“ ist eine abgeschlossene Aktion (Fehler 10.12.2026: Tagesplan ging beim Start der Route wieder auf)
  if(!nav && !NAV && !pgNow() && retLost(w.m) && !PL.open && !chPage) mapRestore(w.m, true); return false; }); }
(function(){
  var mo = new MutationObserver(function(){ if(RETW.length) setTimeout(retCheck, 60); });
  mo.observe(document.body, {attributes:true, attributeFilter:["hidden"], subtree:true, childList:true});
  window.addEventListener("click", function(e){ if(!e.target || !e.target.closest || !e.target.closest("[data-act]")) return; if(pgNow() || (typeof PL!=="undefined" && PL.open)) return;
    // Kartenansicht: Suche · Wunschliste · Plan sind EIN Umschalter (#kvSel) – Suche ersetzt den Plan, legt sich nicht darüber.
    // Wegwischen/× der Suche schließt dann alles, statt den Plan wieder hochzuholen (Fehler 08.12.2026, IMG_3359)
    if(e.target.closest("[data-act=kvsel]")) return;
    var m = mapSnap(); RETNOW = m; setTimeout(function(){ if(RETNOW===m) RETNOW = null; }, 0);
    if(!m.tm && (desktop.matches || m.sh==="min")) return; // nichts offen, das verloren gehen könnte
    var tok = ++retTok, shown = [], kids = [].slice.call(document.body.children), was = kids.map(function(el){ return el.hidden; });
    setTimeout(function(){ if(tok!==retTok || !retLost(m) || pgNow()) return; // ein späterer Tipp gilt (nur dessen Lage vorher zählt)
      document.body.childNodes.forEach(function(el){ if(el.nodeType!==1) return; var i = kids.indexOf(el); if((i < 0 || was[i]) && retBig(el)) shown.push(el); });
      if(shown.length) RETW.push({m:m, els:shown, p:{tab:tab, cur:cur, sh:sheetState}}); }, 450);
  }, true);
})();
// Konto-Seite lag oben, als der Chat aufging (Hinweis-Banner): dieselbe Unterseite mit Verlauf und Scrollstand wieder öffnen
function accReturn(a){ if(!a) return; swbQuiet(function(){ accView = a.v; openSettings(); ACCSTK = (a.stk || []).slice(); });
  var c = $("acctPop").querySelector(":scope > .ag-pg, :scope > .ag-card"); if(c) c.scrollTop = a.sc || 0; }
