/* ---------- Zwischen den Seiten der Leiste wischen (Ferdinand 08.12.2026, Lösung B) ----------
   Reihenfolge wie die Leiste: Karte · Besucht · Entdecken · Suche · Chats · Mitteilungen · Profil (nur sichtbare Knöpfe).
   Auf den Seiten wechselt waagerechtes Wischen zur Nachbarseite: die alte Seite (als Kopie) und die neue folgen dem Finger.
   Auf der Karte nur vom rechten Rand (Streifen SWP_RAND px): die nächste Seite fährt über die stehende Karte herein,
   sonst verschiebt der Finger die Karte wie gewohnt. Zur Karte zurück: auf „Besucht“ nach rechts wischen.
   Vorrang haben: Reiter innerhalb einer Seite (FX, erst am letzten Reiter wechselt die Seite), Vollbildseiten mit Zurückwischen
   (SWB), Zeilen und Leisten mit eigenem Wischen, Eingaben. Kein Wechsel, solange auf der Karte ein Bereich von unten offen ist,
   im offenen Chat, am Laptop (Seiten neben der Karte) und am linken Rand im Browser (Safaris Zurück-Geste). */
var SWP_RAND = 22, SWP = {g:null, quiet:false};
var SWP_PG = {tbMap:"", tbList:"lsView", tbDisc:"dcView", tbSearch:"gsView", tbChat:"chView", bellBtn:"ntView", tbProf:"profView"};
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

(function(){ var G = null, s = null;
  var standalone = function(){ return (window.matchMedia && matchMedia("(display-mode: standalone)").matches) || navigator.standalone; };
  function quiet(fn){ SWP.quiet = true; try { swbQuiet(fn); } finally { SWP.quiet = false; } }
  function pillOn(b){ swpTabs().forEach(function(x){ x.classList.toggle("on", x===b); }); tbPillSync(); }
  // Geste beginnt (Richtung steht fest): alte Seite als Kopie, darunter still zur neuen Seite wechseln
  function begin(dir){ var T = swpTabs(), i = T.indexOf($(s.from)), j = i + dir; if(i < 0 || j < 0 || j >= T.length) return false;
    var oldId = SWP_PG[s.from], old = oldId && $(oldId), gh = null, sc = old ? old.scrollTop : 0;
    if(old){ gh = swbGhost(old); }
    var from = T[i], to = T[j]; quiet(function(){ to.click(); pillOn(from); });
    if(swpNow()!==to.id){ quiet(function(){ from.click(); }); return false; }   // Wechsel ging nicht (z. B. Anmeldung nötig)
    var nw = SWP_PG[to.id] ? $(SWP_PG[to.id]) : null, z = nw ? getComputedStyle(nw).zIndex : old ? getComputedStyle(old).zIndex : "21";
    var dim = null;
    if(!old || !nw){ dim = document.createElement("div"); dim.className = "swb-dim swp-dim"; dim.setAttribute("aria-hidden", "true"); dim.style.zIndex = z; document.body.appendChild(dim); }
    if(gh){ gh.el.style.zIndex = z; gh.el.classList.add("swp-gh"); document.body.appendChild(gh.el); gh.el.scrollTop = gh.top; gh.sc.forEach(function(x){ x[0].scrollTop = x[1]; x[0].scrollLeft = x[2]; }); }
    if(nw){ nw.classList.add("swp-in"); nw.style.zIndex = z; if(gh) gh.el.style.zIndex = z; }
    G = {dir:dir, from:from, to:to, gh:gh && gh.el, nw:nw, dim:dim, sc:sc, oldId:oldId}; SWP.g = G; return true; }
  function move(d){ if(!G) return; var w = innerWidth, p = Math.min(1, Math.abs(d) / w);
    if(G.gh) G.gh.style.translate = d+"px 0";
    if(G.nw) G.nw.style.translate = (G.dir > 0 ? w + d : -w + d)+"px 0";
    if(G.dim) G.dim.style.opacity = (G.nw ? p : 1 - p).toFixed(3); }
  function finish(go){ var g = G; G = null; if(!g) return; var w = innerWidth, els = [g.gh, g.nw, g.dim].filter(Boolean);
    els.forEach(function(e){ e.classList.add("swb-end"); }); void document.body.offsetWidth;
    if(g.gh) g.gh.style.translate = (go ? -g.dir * w : 0)+"px 0";
    if(g.nw) g.nw.style.translate = (go ? 0 : g.dir * w)+"px 0";
    if(g.dim) g.dim.style.opacity = go ? (g.nw ? "1" : "0") : (g.nw ? "0" : "1");
    if(go){ g.from.classList.remove("on"); navActive(); if(navigator.vibrate) navigator.vibrate(5); }
    setTimeout(function(){
      if(g.nw){ g.nw.classList.remove("swb-end", "swp-in"); g.nw.style.translate = ""; g.nw.style.zIndex = ""; }
      if(!go){ quiet(function(){ g.from.click(); }); var o = g.oldId && $(g.oldId); if(o) o.scrollTop = g.sc; navActive(); }
      if(g.gh) g.gh.remove(); if(g.dim) g.dim.remove(); if(SWP.g===g) SWP.g = null; }, 240); }

  document.addEventListener("touchstart", function(e){ s = null; if(G || e.touches.length!==1 || desktop.matches) return; var t = e.touches[0], tg = e.target;
    if(!tg || !tg.closest || SWB.g || swbTop(tg)) return;
    var from = swpNow(); if(!from) return; var root = SWP_PG[from] ? $(SWP_PG[from]) : null;
    if(!root){ // Karte: nur vom rechten Rand, nur auf der freien Karte
      if(t.clientX < innerWidth - SWP_RAND || !swpMapFree() || !tg.closest("#map") || tg.closest("button,a,[data-act],[role=button]")) return;
      s = {x:t.clientX, y:t.clientY, t:Date.now(), from:from, mode:0, dx:0, map:true};
      e.stopPropagation(); return; }   // die Karte bekommt diese Berührung nicht (sie würde sonst mitwandern)
    if(!root.contains(tg) || swpBlocked(tg, root)) return;
    if(t.clientX < 18 && !standalone()) return;   // linker Rand gehört Safari
    s = {x:t.clientX, y:t.clientY, t:Date.now(), from:from, mode:0, dx:0}; }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ if(!s) return; if(e.touches.length!==1){ if(s.mode===1) finish(false); s = null; return; }
    var t = e.touches[0], dx = t.clientX - s.x, dy = t.clientY - s.y;
    if(s.map) e.stopPropagation();
    if(!s.mode){ if(Math.abs(dx) < 10 && Math.abs(dy) < 10) return;
      if(Math.abs(dx) < Math.abs(dy) * 1.4){ s = null; return; }
      var dir = dx < 0 ? 1 : -1;
      if(s.map && dir < 0){ s = null; return; }
      if(!s.map && FX.tabCan(dir)){ s = null; return; }   // erst die Reiter der Seite
      FX.tabStop(); if(!begin(dir)){ s = null; return; } s.mode = 1; s.x = t.clientX; s.dir = dir; }
    if(e.cancelable) e.preventDefault();
    s.dx = s.dir > 0 ? Math.min(0, t.clientX - s.x) : Math.max(0, t.clientX - s.x); move(s.dx); }, {passive:false, capture:true});
  function end(e, cancel){ if(!s) return; var g = s; s = null; if(g.map) e.stopPropagation(); if(g.mode!==1) return;
    if(e.cancelable) e.preventDefault();
    var w = innerWidth, a = Math.abs(g.dx), v = a / Math.max(1, Date.now() - g.t); finish(!cancel && (a > w * 0.33 || (v > 0.45 && a > 50))); }
  document.addEventListener("touchend", function(e){ end(e, false); }, {passive:false, capture:true});
  document.addEventListener("touchcancel", function(e){ end(e, true); }, {capture:true});
})();
