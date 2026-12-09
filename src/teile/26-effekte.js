/* ---------- EFFEKTE (Ferdinand 09.12.2026, Antworten in effekte-wuensche / effekte-wuensche-2) ----------
   Grundgefühl: leicht federnd wie iOS. Bereiche von unten federn nie über die Unterkante (Apple-Kurve),
   Federn nur bei Größe (scale) – Pop-ups, Knöpfe. Alles aus bei „Bewegung reduzieren“ (nur Farbe bleibt). */
var FXLOG = [];   // für Tests: welche Effekte ausgelöst wurden (Name), unabhängig vom Zeitpunkt
function fxLog(n){ FXLOG.push(n); if(FXLOG.length > 60) FXLOG.shift(); }
var EASE = {
  std: "cubic-bezier(.2,.8,.2,1)",      // ruhig, für Schieben/Einblenden
  sheet: "cubic-bezier(.32,.72,0,1)",   // Apple-Kurve: Bereiche von unten, Einrasten, Zurückfedern
  spring: "cubic-bezier(.34,1.3,.64,1)",// leichte Feder für Größe (Knöpfe, Ploppen)
  pop: "cubic-bezier(.34,1.56,.64,1)"   // Rückfedern nach dem Drücken (kurz, sichtbar)
};

/* REGEL Wisch-Schwelle (R6-4, einheitlich für Zurückwischen, Seitenwischen, Wegwischen):
   löst aus, wenn mehr als die Hälfte gezogen ODER mit Schwung in Zielrichtung geschnippt wurde; sonst zurückfedern.
   dist = Weg in Zielrichtung (px), size = ganze Strecke (px), v = Tempo in Zielrichtung (px/ms) beim Loslassen. */
var WISCH = {half: .5, flick: .35, flickMin: 16};
function wischGo(dist, size, v){
  if(v < -.15) return false;                                   // zuletzt zurückgezogen
  if(v > WISCH.flick && dist > WISCH.flickMin) return true;    // Schwung
  return dist > size * WISCH.half;                             // halber Weg
}

/* ---------- Tippen (R1-2, R2-1): runde Knöpfe geben nach und federn zurück, Listenzeilen werden kurz grau hinterlegt,
   kleine Symbol-Knöpfe ohne Fläche und Text-Verweise werden kurz blasser (wie iOS).
   Per Web-Animation auf der eigenen Eigenschaft `scale` – stört kein transform und keine eigenen Übergänge der Elemente. */
var FXP_SEL = "button,[role=button],[role=tab],a[href],[data-act],summary,label.sw";
// eigene, passende Rückmeldung (z. B. nur der Kreis im Knopf wird kleiner, Auswahl-Zustände) – nicht doppelt
var FXP_OWN = ".cha-rx button,.rc-mo button,.rc-strip button,.lt-k,.lyk-b,.chi-c,.dh,.dhd,.wmc-a button,.pf-me .pf-stats button,.pfo-pl,.k2add,.dp-acts button,.gp-nav button," +
  "#jpMenu:not(.lm-sheet) > button,#addMenu > button,.addmenu > button,.kv-s,.kv-w,.kvbar #sheetOpen,.sc-btns button,.k2trip,#jpMenu[data-kind] > button";
// nie: Eingaben, Karte, Griffe, Leiste unten (Symbol füllt sich, kein Hüpfen), Chat-Blasen (Halten/Wischen), Story/Foto-Vollbild
var FXP_NO = "input,textarea,select,.maplibregl-canvas-container,.maplibregl-ctrl,.tabbar,.grip,[draggable=true],[data-nofx],.ch-msgs .ch-b,#stV,#hlSt,#pvLayer .pv-iv";
var FXP = {on:null, last:null};
function fxpKind(el){
  var r = el.getBoundingClientRect(), w = r.width, h = r.height; if(w < 4 || h < 4) return null;
  var cs = getComputedStyle(el); if(cs.visibility==="hidden" || cs.pointerEvents==="none") return null;
  var rad = parseFloat(cs.borderTopLeftRadius) || 0, vw = innerWidth;
  var flat = (cs.backgroundColor==="rgba(0, 0, 0, 0)" || cs.backgroundColor==="transparent") && cs.backgroundImage==="none" && (cs.borderTopWidth==="0px" || cs.borderTopStyle==="none") && cs.boxShadow==="none";
  if(el.tagName==="A" && cs.display==="inline") return {k:"dim"};
  if(Math.abs(w - h) <= 6 && w <= 76 && (rad >= w * .35 || flat)) return flat && w <= 48 ? {k:"dim"} : {k:"s", s:.92};   // runder Knopf
  if(w >= Math.min(vw * .6, 320) && h <= 120) return {k:"r"};                                                   // Listenzeile, breite Fläche
  if(flat && w <= 56 && h <= 56) return {k:"dim"};                                                              // Symbol ohne Fläche
  if(h > 150 || w * h > 45000) return {k:"s", s:.985};                                                          // große Karte/Kachel
  return {k:"s", s:.96};                                                                                        // Kapsel, Kachel
}
function fxpRow(){ return (getComputedStyle(document.documentElement).getPropertyValue("--fxp-row") || "rgba(118,118,128,.16)").trim(); }
function fxpDown(p){
  var el = p.el, k = p.k; p.down = 1; FXP.last = {el:el, k:k.k, s:k.s}; fxLog("press-"+k.k);
  if(k.k==="r"){ p.c = fxpRow(); p.a = el.animate({boxShadow:["inset 0 0 0 999px transparent", "inset 0 0 0 999px "+p.c]}, {duration:70, fill:"forwards"}); return; }
  if(k.k==="dim"){ p.a = el.animate({opacity:[1, .45]}, {duration:70, fill:"forwards"}); return; }
  if(reduceMotion) return;
  p.a = el.animate({scale:[1, k.s]}, {duration:120, easing:EASE.std, fill:"forwards"}); }
function fxpUp(p, tap){
  if(!p.down){ if(!tap) return; fxpDown(p); setTimeout(function(){ fxpUp(p, false); }, 90); return; }
  var el = p.el, k = p.k, a = p.a, t = a && a.currentTime ? Math.min(1, a.currentTime / (k.k==="s" ? 120 : 70)) : 1;
  if(a) a.cancel(); p.down = 0;
  if(k.k==="r"){ el.animate({boxShadow:["inset 0 0 0 999px "+p.c, "inset 0 0 0 999px transparent"]}, {duration:260, easing:"ease-out"}); return; }
  if(k.k==="dim"){ el.animate({opacity:[1 - .55 * t, 1]}, {duration:220, easing:"ease-out"}); return; }
  if(reduceMotion) return;
  el.animate({scale:[1 - (1 - k.s) * t, 1]}, {duration:360, easing:EASE.pop}); }
function fxpEnd(tap){ var p = FXP.on; if(!p) return; FXP.on = null; clearTimeout(p.tm); fxpUp(p, tap); }
document.addEventListener("pointerdown", function(e){
  fxpEnd(false); if(e.button || !e.isPrimary) return;
  var t = e.target, el = t && t.closest && t.closest(FXP_SEL); if(!el || el.disabled || el.getAttribute("aria-disabled")==="true") return;
  if(t.closest(FXP_NO) || el.closest(FXP_OWN)) return;
  var k = fxpKind(el); if(!k) return;
  var p = FXP.on = {el:el, k:k, x:e.clientX, y:e.clientY, down:0};
  // Touch: kurz warten, damit Scrollen nichts aufblitzen lässt (wie iOS); Maus sofort
  p.tm = setTimeout(function(){ if(FXP.on===p) fxpDown(p); }, e.pointerType==="touch" ? 55 : 0);
}, true);
document.addEventListener("pointermove", function(e){ var p = FXP.on; if(p && e.isPrimary && Math.abs(e.clientX - p.x) + Math.abs(e.clientY - p.y) > 9) fxpEnd(false); }, true);
document.addEventListener("pointerup", function(e){ if(e.isPrimary) fxpEnd(true); }, true);
document.addEventListener("pointercancel", function(){ fxpEnd(false); }, true);
document.addEventListener("scroll", function(){ fxpEnd(false); }, true);
// iOS setzt :active/Pointer-Ereignisse beim Tippen nur zuverlässig, wenn ein touchstart-Lauscher da ist
document.addEventListener("touchstart", function(){}, {passive:true});

/* ---------- Laden (R1-5): Umriss der kommenden Zeilen atmet ruhig (~1,6 s), kein Glanzstreifen, kein Kreisel ---------- */
function skel(n, kind){ var h = "<div class=\"skel"+(kind ? " sk-"+kind : "")+"\" role=\"status\" aria-label=\"Lädt\">";
  for(var i = 0; i < (n || 3); i++) h += "<div class=\"sk-row\"><i class=\"sk-av\"></i><span><i></i><i></i></span></div>";
  return h+"</div>"; }

/* Fotos blenden weich ein (R1-5): nur beim ersten Laden einer Adresse in dieser Sitzung (Neuzeichnen blendet nicht erneut).
   Einzelner Startwert opacity 0 → endet beim eigenen Wert des Bilds (auch wenn es absichtlich blass/versteckt ist). */
var IMGSEEN = new Set();
document.addEventListener("load", function(e){ var im = e.target; if(!im || im.tagName!=="IMG") return; var src = im.currentSrc || im.src; if(!src || IMGSEEN.has(src)) return; IMGSEEN.add(src);
  if(reduceMotion || im.closest(".tabbar,.sp-logo,.maplibregl-ctrl,[data-nofx]") || im.width < 28) return;
  try { im.animate([{opacity:0, offset:0}], {duration:320, easing:"ease-out"}); } catch(err){} }, true);

/* ---------- Zähler (R1-11, R4-1): Ziffern rollen federnd zur neuen Zahl. Element mit data-roll="Schlüssel":
   Ändert sich die Zahl unter demselben Schlüssel (auch wenn das Element neu gezeichnet wurde), rollen die geänderten Ziffern
   von unten (mehr) bzw. von oben (weniger) herein. Erstes Erscheinen und „–“ → Zahl rollt nicht. ---------- */
var ROLLV = {};
function rollNum(t){ var m = /-?\d[\d.,]*/.exec(t || ""); return m ? parseFloat(m[0].replace(/\./g, "").replace(",", ".")) : NaN; }
function rollTo(el, from, to){
  var up = rollNum(to) >= rollNum(from), a = String(from), b = String(to), off = b.length - a.length, h = "";
  for(var i = 0; i < b.length; i++){ var c = b.charAt(i), o = a.charAt(i - off), ch = /\d/.test(c) && c!==o;
    h += ch ? "<span class=\"rl\" style=\"--rd:"+(up ? 1 : -1)+"\">"+esc(c)+"</span>" : esc(c); }
  el.innerHTML = h; var n = 0; fxLog("roll");
  el.querySelectorAll(".rl").forEach(function(s, k){ n++; s.animate([{transform:"translateY(calc(var(--rd) * 70%))", opacity:0, filter:"blur(2px)"}, {transform:"none", opacity:1, filter:"none"}], {duration:420, delay:k * 30, easing:EASE.spring, fill:"backwards"}); });
  clearTimeout(el._rlT); el._rlT = setTimeout(function(){ if(el.isConnected && el.textContent===b) el.textContent = b; }, 520 + n * 30); }
function rollScan(root){
  var L = root.matches && root.matches("[data-roll]") ? [root] : [];
  if(root.querySelectorAll) L = L.concat([].slice.call(root.querySelectorAll("[data-roll]")));
  L.forEach(function(el){ var k = el.getAttribute("data-roll"), t = el.textContent.trim(), o = ROLLV[k]; ROLLV[k] = t;
    if(o==null || o===t || reduceMotion || isNaN(rollNum(o)) || isNaN(rollNum(t))) return;
    rollTo(el, o, t); });
}
new MutationObserver(function(ms){ for(var i = 0; i < ms.length; i++){ var m = ms[i];
  if(m.target.nodeType===1 && m.target.closest && m.target.closest("[data-roll]") && !(m.target.classList && m.target.classList.contains("rl"))){ var r = m.target.closest("[data-roll]"); if(!r.querySelector(".rl")) rollScan(r); }
  for(var j = 0; j < m.addedNodes.length; j++){ var nd = m.addedNodes[j]; if(nd.nodeType===1 && !(nd.classList && nd.classList.contains("rl"))) rollScan(nd); } } }).observe(document.documentElement, {childList:true, subtree:true});

/* ---------- Kein Internet (R5-1): kleine graue Glasinsel oben unter der Statusleiste; zurück online kurz „Wieder online“, dann weg ---------- */
var NETI;   // netUi läuft schon beim Start (vor diesem Teil) → hier nichts voraussetzen
function netIsland(el, on, sub){
  if(!NETI) NETI = {tm:0}; clearTimeout(NETI.tm);
  if(on){ if(el.hidden) return; if(!el.classList.contains("off")){ return; }
    el.classList.remove("off"); el.classList.add("back"); el.innerHTML = "<b>Wieder online</b>";
    NETI.tm = setTimeout(function(){ netIslandOut(el); }, 1600); return; }
  el.classList.remove("back"); el.classList.add("off", "isl");
  el.innerHTML = "<b>Offline</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "");
  if(el.hidden){ el.hidden = false; if(!reduceMotion) el.animate([{translate:"0 -160%", scale:".86", opacity:0}, {translate:"0 0", scale:"1", opacity:1}], {duration:520, easing:"cubic-bezier(.34,1.3,.64,1)"}); }
}
function netIslandOut(el){ if(el.hidden || el.classList.contains("off")) return;
  var done = function(){ if(!el.classList.contains("off")){ el.hidden = true; el.classList.remove("back"); } };
  if(reduceMotion){ done(); return; }
  var a = el.animate([{translate:"0 0", opacity:1}, {translate:"0 -160%", opacity:0}], {duration:320, easing:"cubic-bezier(.32,.72,0,1)"}); a.onfinish = done; }

/* ---------- Listen gleiten (R1-6, R4-3): gleiche Zeilen gleiten an ihre neue Stelle (FLIP), Gelöschtes faltet sich zusammen,
   Neues klappt auf. Zeilen werden über data-id (Tagesplan) bzw. data-flip erkannt – auch wenn die Liste komplett neu gezeichnet wird.
   Wechsel auf eine ganz andere Liste (anderer Tag/Reiter: weniger als die Hälfte gleich) bewegt nichts. ---------- */
var FLIP_ROW = "li.st[data-id],[data-flip]";
function flipKey(e){ return e.getAttribute("data-flip") || e.getAttribute("data-id"); }
function flipSc(e){ for(var p = e.parentElement; p && p!==document.body; p = p.parentElement){ var o = getComputedStyle(p).overflowY; if((o==="auto" || o==="scroll") && p.scrollHeight > p.clientHeight) return p; } return null; }
function flipRel(e, sc){ var r = e.getBoundingClientRect(); return sc ? r.top - sc.getBoundingClientRect().top + sc.scrollTop : r.top + scrollY; }
function flipSnap(root){ var m = {}, ks = []; if(!root || reduceMotion) return {m:m, ks:ks};
  root.querySelectorAll(FLIP_ROW).forEach(function(e){ var k = flipKey(e); if(!k || m[k] || e.closest(".skel")) return; var r = e.getBoundingClientRect(); if(!r.height) return;
    var sc = flipSc(e); m[k] = {el:e, y:flipRel(e, sc), h:r.height, sc:sc}; ks.push(k); });
  return {m:m, ks:ks}; }
function flipPlay(root, S0){
  if(!root || reduceMotion || !S0 || !S0.ks.length || S0.ks.length > 80) return;
  var now = flipSnap(root); if(!now.ks.length) return;
  var same = S0.ks.filter(function(k){ return now.m[k]; }); if(same.length < Math.max(1, S0.ks.length * .5)) return;
  var gone = S0.ks.filter(function(k){ return !now.m[k]; }), born = now.ks.filter(function(k){ return !S0.m[k]; });
  if(gone.length > 6 || born.length > 6) return;
  if(!gone.length && !born.length){   // nur umsortiert: gleiten
    same.forEach(function(k){ var o = S0.m[k], n = now.m[k], dy = o.y - n.y; if(Math.abs(dy) < 1) return;
      fxLog("flip-move"); n.el.animate([{transform:"translateY("+dy+"px)"}, {transform:"none"}], {duration:380, easing:EASE.std}); });
    return; }
  // Gelöschtes faltet sich an seiner alten Stelle zusammen (die alte Zeile kommt kurz zurück, ohne Bedienung)
  gone.forEach(function(k){ var o = S0.m[k], i = S0.ks.indexOf(k), nx = null, pv = null;
    for(var j = i + 1; j < S0.ks.length && !nx; j++) if(now.m[S0.ks[j]]) nx = now.m[S0.ks[j]].el;
    for(var j2 = i - 1; j2 >= 0 && !pv; j2--) if(now.m[S0.ks[j2]]) pv = now.m[S0.ks[j2]].el;
    var g = o.el; if(!(nx || pv)) return; fxLog("flip-gone"); g.classList.add("flip-gone"); g.setAttribute("aria-hidden", "true"); g.removeAttribute("data-id"); g.removeAttribute("data-flip");
    if(nx) nx.parentNode.insertBefore(g, nx); else pv.parentNode.insertBefore(g, pv.nextSibling);
    var cs = getComputedStyle(g), a = g.animate([{height:o.h+"px", opacity:1, marginTop:cs.marginTop, marginBottom:cs.marginBottom, transform:"none"},
      {height:"0px", opacity:0, marginTop:"0px", marginBottom:"0px", transform:"scale(.96)"}], {duration:340, easing:EASE.sheet});
    a.onfinish = function(){ g.remove(); }; setTimeout(function(){ g.remove(); }, 600); });
  // Neues klappt auf und blendet ein
  born.forEach(function(k){ var n = now.m[k], cs = getComputedStyle(n.el);
    n.el.animate([{height:"0px", opacity:0, marginTop:"0px", marginBottom:"0px", overflow:"hidden"}, {height:n.h+"px", opacity:1, marginTop:cs.marginTop, marginBottom:cs.marginBottom, overflow:"hidden"}], {duration:360, easing:EASE.sheet}); });
}
// renderSheet (Tagesplan, Gemerkt) umhüllen: vorher merken, nachher gleiten lassen
(function(){ var rs = renderSheet; renderSheet = function(){ var root = document.getElementById("sheet"), s0 = root && !root.hidden ? flipSnap(root) : null;
  var r = rs.apply(this, arguments); if(s0) try { flipPlay(document.getElementById("sheet"), s0); fxAfterToggle(); } catch(e){} return r; }; })();

/* ---------- Umschalten mit Rückmeldung (R1-9, R4-3, R2-11): Haken zeichnet sich im blauen Kreis, Zeile wird sanft blasser,
   Herz ploppt leicht federnd. Gemerkt wird beim Tipp; nach dem Neuzeichnen wird das neue Element derselben Aktion gefunden. ---------- */
var FXT = null;
var FXT_SEL = "[data-act=done],[data-act=dclike],[data-act=cmlike],[data-act=phlike],[data-act=lkwish],#stV .stv-lk";
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest(FXT_SEL); if(!b) return;
  var li = b.closest("[data-id]"), q = b.hasAttribute("data-act") ? "[data-act=\""+b.getAttribute("data-act")+"\"]" : "#stV .stv-lk";
  ["data-id", "data-v", "data-cid", "data-pid", "data-k"].forEach(function(a){ var v = b.getAttribute(a); if(v) q += "["+a+"=\""+v.replace(/"/g, "\\\"")+"\"]"; });
  FXT = {q:q, row:li ? li.getAttribute("data-id") : "", was:fxtOn(b), t:Date.now(), old:b, act:b.getAttribute("data-act")};
  requestAnimationFrame(function(){ requestAnimationFrame(fxAfterToggle); }); }, true);
function fxtOn(b){ return b.getAttribute("aria-pressed")==="true" || b.classList.contains("on"); }
function fxAfterToggle(){ var f = FXT; if(!f || Date.now() - f.t > 1500) return;
  // Zeile mit derselben id kann mehrfach vorkommen (z. B. Kartenpunkt mit data-id) → die Zeile nehmen, die den Knopf enthält
  var b = null; if(f.row){ var R = document.querySelectorAll("[data-id=\""+f.row+"\"]:not(.flip-gone)"); for(var i = 0; i < R.length && !b; i++) b = R[i].querySelector(f.q); }
  if(!b) b = f.old.isConnected ? f.old : (f.row ? null : document.querySelector(f.q)); if(!b) return;
  var on = fxtOn(b); if(on===f.was) return; FXT = null; if(!on || reduceMotion) return;
  if(f.act==="done"){ fxCheck(b); var row = b.closest("li.st"); if(row){ var sc = row.querySelector(".stc") || row; sc.animate([{opacity:1}, {opacity:getComputedStyle(sc).opacity}], {duration:450, easing:"ease-out"}); } fxDoneParty(f.row); setTimeout(fxMilestones, 300); return; }
  fxPop(b.querySelector("svg") || b); }
function fxPop(el){ fxLog("pop"); el.animate([{transform:"scale(1)"}, {transform:"scale(1.28)", offset:.4}, {transform:"scale(1)"}], {duration:420, easing:EASE.spring}); }
function fxCheck(b){ fxLog("check"); var i = b.querySelector("i") || b.querySelector("svg") || b;
  i.animate([{transform:"scale(.55)"}, {transform:"scale(1)"}], {duration:420, easing:EASE.spring});
  var p = b.querySelector("svg path:last-of-type");
  if(p){ p.setAttribute("pathLength", "1"); p.animate([{strokeDasharray:"1", strokeDashoffset:1}, {strokeDasharray:"1", strokeDashoffset:0}], {duration:320, delay:80, easing:EASE.std, fill:"backwards"}); }
  else i.animate([{clipPath:"inset(0 100% 0 0)"}, {clipPath:"inset(0 0 0 0)"}], {duration:300, delay:60, easing:EASE.std, fill:"backwards"}); }

/* ---------- Feiern (R1-10): Konfetti in Pastell-Tagesfarben (~1,5 s) nur bei großen Momenten (Reise geschafft, neues Land, erste Reise);
   „Tag erledigt“ = sanfter Schimmer über dem Tag + wenige Funken. ---------- */
var CONF_COL = ["#9EC5E8", "#F4C9A8", "#C9B6E4", "#A8D8C0", "#F2B8C6", "#F3DFA2"];
function confetti(){ if(reduceMotion || document.querySelector(".fx-conf")) return;
  var c = document.createElement("canvas"), dpr = Math.min(2, devicePixelRatio || 1), W = innerWidth, H = innerHeight; c.className = "fx-conf"; c.width = W * dpr; c.height = H * dpr; c.setAttribute("aria-hidden", "true");
  document.body.appendChild(c); var x = c.getContext("2d"); x.scale(dpr, dpr);
  var P = []; for(var i = 0; i < 110; i++){ var fromL = i % 2===0; P.push({x:fromL ? -10 : W + 10, y:H * (.35 + Math.random() * .25), vx:(fromL ? 1 : -1) * (3 + Math.random() * 6), vy:-(8 + Math.random() * 8), r:Math.random() * 6.28, vr:(Math.random() - .5) * .3, w:6 + Math.random() * 5, h:4 + Math.random() * 4, c:CONF_COL[i % CONF_COL.length]}); }
  var t0 = performance.now(), D = 1500;
  (function fr(t){ var k = (t - t0) / D; x.clearRect(0, 0, W, H);
    P.forEach(function(p){ p.vy += .32; p.vx *= .985; p.x += p.vx; p.y += p.vy; p.r += p.vr; x.save(); x.globalAlpha = Math.max(0, 1 - Math.max(0, k - .7) / .3); x.translate(p.x, p.y); x.rotate(p.r); x.fillStyle = p.c; x.fillRect(-p.w / 2, -p.h / 2, p.w, p.h * Math.abs(Math.cos(p.r * 2))); x.restore(); });
    if(k < 1) requestAnimationFrame(fr); else c.remove(); })(t0);
}
function sparks(el){ if(reduceMotion || !el) return; var r = el.getBoundingClientRect(), col = getComputedStyle(el).getPropertyValue("--dc").trim() || "#F3DFA2";
  el.animate([{backgroundImage:"linear-gradient(100deg,transparent 30%,rgba(255,255,255,.55) 50%,transparent 70%)", backgroundSize:"250% 100%", backgroundPosition:"120% 0"},
    {backgroundImage:"linear-gradient(100deg,transparent 30%,rgba(255,255,255,.55) 50%,transparent 70%)", backgroundSize:"250% 100%", backgroundPosition:"-20% 0"}], {duration:900, easing:"ease-in-out"});
  for(var i = 0; i < 7; i++){ var s = document.createElement("i"); s.className = "fx-spark"; s.style.left = (r.left + r.width * (.15 + Math.random() * .7))+"px"; s.style.top = (r.top + r.height / 2)+"px"; s.style.background = i % 2 ? col : "#fff8d6";
    document.body.appendChild(s); var a = Math.random() * 6.28, d = 18 + Math.random() * 22;
    s.animate([{transform:"translate(-50%,-50%) scale(1)", opacity:1}, {transform:"translate(calc(-50% + "+(Math.cos(a) * d).toFixed(1)+"px),calc(-50% + "+(Math.sin(a) * d - 8).toFixed(1)+"px)) scale(.2)", opacity:0}], {duration:650 + Math.random() * 250, delay:i * 30, easing:"cubic-bezier(.2,.8,.2,1)", fill:"backwards"}).onfinish = (function(n){ return function(){ n.remove(); }; })(s); } }
function fxDoneParty(id){ var k = id && dayOf(id); if(!k) return; var t = T(), o = (t.order[k] || []).filter(function(x){ var p = t.places[x]; return p && p.k!=="slot"; });
  if(!o.length || !o.every(function(x){ return t.done[x]; })) return;
  var all = days().every(function(d){ var L = (t.order[d.key] || []).filter(function(x){ var p = t.places[x]; return p && p.k!=="slot"; }); return !L.length || L.every(function(x){ return t.done[x]; }); });
  if(all){ confetti(); return; }   // letzter Tag geschafft = Reise geschafft
  setTimeout(function(){ sparks(document.querySelector("#sheet .dhd, #sheet .dh, #sheet .rd-day") || document.querySelector("#sheet li.st[data-id=\""+id+"\"]")); }, 120); }
// neues Land / erste Reise: Stand wird still gemerkt, Feiern nur bei echtem Zuwachs
function fxMilestones(){ try { if(!acct || !acct.user || typeof pfCountries!=="function") return;
  var cc = pfCountries().map(function(c){ return c.cc || c.c; }), nT = liveIds().filter(function(id){ return !isViewerOf(id); }).length, key = "rp-fx-ms-"+acct.user.uid, o = JSON.parse(localStorage.getItem(key) || "null");
  localStorage.setItem(key, JSON.stringify({cc:cc, n:nT}));
  if(!o) return; if((o.n===0 && nT===1) || cc.some(function(c){ return o.cc.indexOf(c) < 0; })) confetti(); } catch(e){} }
(function(){ var st = saveTrip; saveTrip = function(){ var r = st.apply(this, arguments); if(!r) setTimeout(fxMilestones, 400); return r; }; })();
setTimeout(fxMilestones, 4000);

/* ---------- Seite von rechts (R6-2): die Seite darunter weicht wie bei iOS um ~30 % nach links aus und wird leicht dunkler;
   beim Zurück (Pfeil oder Wischen) kommt sie mit der oberen Seite bzw. dem Finger zurück. ---------- */
var UNDER_X = .3, UNDER_B = .88;
// oberste sichtbare Ebene unter einem Element (direktes Kind von body), z. B. Profilseite, Chat-Übersicht oder Karte
function underLayer(over){ var L = document.elementsFromPoint(innerWidth * .25, innerHeight * .5);
  for(var i = 0; i < L.length; i++){ var e = L[i]; if(e===document.documentElement || e===document.body) continue; if(over && (over===e || over.contains(e))) continue;
    if(e.closest(".swb-dim,.swb-gh,.ch-ghost,.chi-gh.over,.acpg-gh,.fx-conf,#toast,.offline")) continue;
    while(e.parentElement && e.parentElement!==document.body) e = e.parentElement; if(over && (e===over || e.contains(over))) continue; return e; }
  return null; }
function underAnim(el, toBack, ms){ if(!el || reduceMotion) return null; var a = {translate:"0 0", filter:"brightness(1)"}, b = {translate:(-UNDER_X * 100)+"% 0", filter:"brightness("+UNDER_B+")"};
  return el.animate(toBack ? [b, a] : [a, b], {duration:ms || 500, easing:EASE.sheet}); }
// Hereinschieben: Konto-Seiten (acpgIn) – darunter liegt die echte App bzw. bei Unterseiten die Kopie der vorigen Seite
document.addEventListener("animationstart", function(e){ if(e.animationName!=="acpgIn") return; var pop = e.target.closest(".acctpop"); if(!pop) return;
  var bg = pop.querySelector(":scope > .acpg-bg"); underAnim(bg && bg.offsetParent ? bg : underLayer(pop), false, parseFloat(getComputedStyle(e.target).animationDuration) * 1000 || 500); }, true);
// Zurück per Pfeil: die obere Seite fährt als Kopie nach rechts weg (Klasse „out“) – die echte Seite darunter kommt von links zurück
document.addEventListener("transitionstart", function(e){ var g = e.target; if(e.propertyName!=="transform" || !g.classList || !g.classList.contains("out")) return;
  if(!(g.classList.contains("ch-ghost") || g.classList.contains("chi-gh") || g.classList.contains("acpg-gh"))) return;
  if(g.__und) return; g.__und = 1; underAnim(underLayer(g), true, parseFloat(getComputedStyle(g).transitionDuration) * 1000 || 500); }, true);

/* ---------- Bereich auf Bereich (R6-7): Geht aus einem Bereich von unten ein zweiter auf, tritt der erste leicht zurück
   (etwas kleiner, höher, dunkler – Stapel wie iOS). Schließt der obere, kommt der erste zurück. Hintergrund bleibt nur abgedunkelt (R1-4). ---------- */
var STK = [];
function stkVis(el){ return el && el.isConnected && !el.closest("[hidden]") && el.getClientRects().length && getComputedStyle(el).visibility!=="hidden"; }
function stkSheets(){ var L = []; (typeof WEG!=="undefined" ? WEG : []).forEach(function(w){ document.querySelectorAll(w.m).forEach(function(e){ if(stkVis(e) && L.indexOf(e) < 0) L.push(e); }); }); return L; }
document.addEventListener("animationstart", function(e){ if(UPANIM[e.animationName]!==1 || reduceMotion) return; var top = e.target;
  var L = stkSheets(), under = null; if(L.indexOf(top) < 0 || STK.some(function(x){ return x.t===top || x.u===top; })) return;
  L.forEach(function(s){ if(s!==top && !s.contains(top) && !top.contains(s) && !STK.some(function(x){ return x.u===s; })) under = s; }); if(!under) return;
  var r = under.getBoundingClientRect(); if(r.bottom < innerHeight * .8) return;   // nur Bereiche, die unten liegen (über der Leiste-Kapsel endet die Karte etwas höher)
  // Zustand als Attribut (übersteht Neuzeichnen und abgebrochene Animationen), Übergang per CSS
  stkSet(under, true, parseFloat(getComputedStyle(top).animationDuration) || .42); STK.push({t:top, u:under, id:under.id}); stkWatch(); }, true);
function stkSet(el, on, s){ fxLog(on ? "stk-on" : "stk-off"); el.style.setProperty("--stkd", (s || .38).toFixed(3)+"s"); el.setAttribute("data-stkt", ""); if(on) el.setAttribute("data-stk", ""); else el.removeAttribute("data-stk");
  clearTimeout(el.__stkT); el.__stkT = setTimeout(function(){ el.removeAttribute("data-stkt"); }, (s || .38) * 1000 + 60); }
function stkWatch(){ if(stkWatch.on) return; stkWatch.on = 1;
  (function tick(){ STK = STK.filter(function(k){
      // neu gezeichnet (Element ersetzt oder Attribut verloren): Zustand ohne Übergang wiederherstellen
      if(!k.u.isConnected && k.id && document.getElementById(k.id)) k.u = document.getElementById(k.id);
      if(stkVis(k.t) && stkVis(k.u)){ if(!k.u.hasAttribute("data-stk")) k.u.setAttribute("data-stk", ""); return true; }
      stkSet(k.u, false, .38); return false; });
    if(STK.length) setTimeout(tick, 120); else stkWatch.on = 0; })(); }

/* ---------- Neues von anderen live (R3-8): kurz zart blau hinterlegt, verblasst in 2 s ---------- */
function fxAccA(a){ var c = getComputedStyle(document.documentElement).getPropertyValue("--accent").trim() || "#007AFF", m = /^#([0-9a-f]{6})$/i.exec(c);
  if(!m) return "rgba(0,122,255,"+a+")"; var n = parseInt(m[1], 16); return "rgba("+(n >> 16)+","+((n >> 8) & 255)+","+(n & 255)+","+a+")"; }
function fxNew(el){ if(!el || reduceMotion) return; fxLog("new");
  el.animate([{boxShadow:"inset 0 0 0 999px "+fxAccA(.13)}, {boxShadow:"inset 0 0 0 999px "+fxAccA(.13), offset:.25}, {boxShadow:"inset 0 0 0 999px "+fxAccA(0)}], {duration:2000, easing:"ease-out"}); }
// Liste neu zeichnen mit Gleiten (FLIP) + neue Zeilen zart blau; root() liefert den Listenbehälter
function fxListWrap(get, set, root, isNew){ var f = get(); if(typeof f!=="function") return; set(function(){ var R = root(), s0 = R && R.isConnected && R.getClientRects().length ? flipSnap(R) : null;
  var r = f.apply(this, arguments); if(!s0 || !s0.ks.length) return r;
  try { var R2 = root(); if(!R2) return r; flipPlay(R2, s0); R2.querySelectorAll("[data-flip]").forEach(function(e){ var k = e.getAttribute("data-flip"); if((!s0.m[k] && isNew(k, true)) || (s0.m[k] && isNew(k, false))) fxNew(e); }); } catch(e){} return r; }); }
// Mitteilungen: neue Zeilen (noch ungelesen) leuchten kurz
fxListWrap(function(){ return renderNt; }, function(f){ renderNt = f; }, function(){ return document.querySelector("#ntView .nt-page"); },
  function(k, born){ if(!born) return false; var id = k.slice(3), it = NT.items.filter(function(x){ return x.id===id; })[0]; return !!(it && !it.read); });
// Chat-Übersicht: neue Nachricht von anderen → Zeile gleitet nach oben und leuchtet kurz (nicht während der Suche)
var CHLSAT = {}, CHLSNEW = {};
function chLsMark(){ var me = acct.user && acct.user.uid; CHLSNEW = {};
  (CH.list || []).forEach(function(c){ var L = c.last || {}, o = CHLSAT[c.id]; if(o != null && (L.at||0) > o && L.from && L.from!==me) CHLSNEW[c.id] = 1; CHLSAT[c.id] = L.at || 0; }); }
(function(){ var put0 = chLsPut;
  chLsPut = function(el, force){ var R = !chLsQ && !chOpen && el.querySelector(":scope > .ch-page > .ch-res"), s0 = R && R.getClientRects().length && !reduceMotion ? flipSnap(R) : null; chLsMark();
    var r = put0.apply(this, arguments); if(!r || !s0 || !s0.ks.length || chLsQ) return r;
    try { var R2 = el.querySelector(":scope > .ch-page > .ch-res"); if(!R2) return r; flipPlay(R2, s0); R2.querySelectorAll("[data-flip]").forEach(function(e){ if(CHLSNEW[e.getAttribute("data-flip").slice(3)]) fxNew(e); }); } catch(e){} return r; }; })();

/* ---------- Chat wie iMessage (R1-8, R3-3, R5-2) ----------
   Eigene Blase steigt aus dem Eingabefeld auf, fremde gleiten weich herein; Reaktion ploppt; Abstimmungsbalken wachsen weich,
   eigene Wahl: Haken ploppt; nicht gesendet: Blase wackelt kurz, rotes ! ploppt. Der Verlauf wird jedes Mal neu gezeichnet –
   daher vorher merken (je Nachricht), nachher vergleichen. Erstes Zeichnen eines Chats und ältere Nachrichten: keine Bewegung. */
var CHFX = {cid:null};
function chFxSnap(box){ var m = {}, last = null;
  box.querySelectorAll(".ch-msg[data-mid]").forEach(function(e){ var k = e.getAttribute("data-mid"), rx = e.querySelector(".ch-rxs");
    m[k] = {rx:rx ? rx.textContent : "", p:[].map.call(e.querySelectorAll(".ch-pollb"), function(b){ return b.style.getPropertyValue("--p"); }),
      on:[].map.call(e.querySelectorAll(".ch-pollr"), function(r){ return r.classList.contains("on"); })}; last = k; });
  return {m:m, last:last}; }
function chFxIn(e, mine){ var b = e.getBoundingClientRect(), comp = document.querySelector("#chView .ch-comp"), c = comp && comp.getBoundingClientRect();
  if(mine){ fxLog("ch-rise"); var dy = c && c.height ? Math.max(18, Math.min(90, c.bottom - b.bottom)) : 40;   // von der Höhe des Eingabefelds nach oben
    e.style.transformOrigin = "100% 100%";
    e.animate([{transform:"translateY("+dy+"px) scale(.86)", opacity:.4}, {opacity:1, offset:.35}, {transform:"none", opacity:1}], {duration:420, easing:EASE.sheet}); }
  else { fxLog("ch-in"); e.style.transformOrigin = "0 100%";
    e.animate([{transform:"translateY(10px) scale(.92)", opacity:0}, {transform:"none", opacity:1}], {duration:360, easing:EASE.spring}); } }
function chFxFail(e){ fxLog("ch-fail");
  (e.querySelector(".ch-bub") || e).animate([{transform:"translateX(0)"}, {transform:"translateX(-7px)"}, {transform:"translateX(6px)"}, {transform:"translateX(-4px)"}, {transform:"translateX(2px)"}, {transform:"translateX(0)"}], {duration:420, easing:"ease-out"});
  var x = e.querySelector(".ch-fail"); if(x) x.animate([{transform:"scale(0)"}, {transform:"scale(1)"}], {duration:380, delay:260, easing:EASE.pop, fill:"backwards"}); }
function chFxPlay(S0, box){ if(!S0 || reduceMotion) return; var me = acct.user && acct.user.uid, M = box.querySelectorAll(".ch-msg[data-mid]"), seenLast = false, fresh = [];
  [].forEach.call(M, function(e){ var k = e.getAttribute("data-mid"), o = S0.m[k];
    if(!o){ if(seenLast || !S0.last) fresh.push(e); return; }
    if(k===S0.last) seenLast = true;
    // Reaktion neu/geändert: ploppt
    var rx = e.querySelector(".ch-rxs"); if(rx && rx.textContent!==o.rx){ fxLog("rx-pop"); rx.animate([{transform:"scale(.3)", opacity:0}, {transform:"scale(1)", opacity:1}], {duration:380, easing:EASE.pop}); }
    // Abstimmung: Balken wachsen von der alten Breite (Übergang in app.css), Haken der eigenen Wahl ploppt
    e.querySelectorAll(".ch-pollb").forEach(function(b, i){ var nv = b.style.getPropertyValue("--p"), ov = o.p[i]; if(ov==null || ov===nv) return; fxLog("poll-grow");
      b.style.setProperty("--p", ov); void getComputedStyle(b, "::before").width; requestAnimationFrame(function(){ b.style.setProperty("--p", nv); }); });
    e.querySelectorAll(".ch-pollr").forEach(function(r, i){ if(r.classList.contains("on") && o.on[i]===false){ var ck = r.querySelector(".ch-pollck"); if(ck) fxPop(ck); } });
  });
  if(fresh.length > 4) return;   // viele auf einmal (z. B. Verlauf nachgeladen): ruhig
  fresh.forEach(function(e){ if(e.classList.contains("fail")) chFxFail(e); else chFxIn(e, e.classList.contains("me")); }); }
(function(){ var r0 = renderChMsgs; renderChMsgs = function(){ var box = $("chMsgs"), S0 = box && CHFX.cid===chOpen && box.querySelector(".ch-msg[data-mid]") ? chFxSnap(box) : null;
  var r = r0.apply(this, arguments); CHFX.cid = chOpen; try { if(S0 && box && box.isConnected) chFxPlay(S0, box); } catch(e){} return r; }; })();
// „tippt …“: die Blase mit den drei hüpfenden Punkten ploppt weich auf
(function(){ var t0 = chTypUpd; chTypUpd = function(){ var box = $("chMsgs"), had = !!(box && box.querySelector(".ch-typ")); var r = t0.apply(this, arguments);
  var el = !had && !reduceMotion && box && box.querySelector(".ch-typ"); if(el){ fxLog("typ-in"); el.style.transformOrigin = "0 100%"; el.animate([{transform:"scale(.6)", opacity:0}, {transform:"none", opacity:1}], {duration:320, easing:EASE.spring}); } return r; }; })();
