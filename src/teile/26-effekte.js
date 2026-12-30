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
  if(t.closest(FXP_NO) || el.closest(FXP_OWN) || el.classList.contains("dc-rc")) return;   // Entdecken: Tipp auf den ganzen Beitrag öffnet das Vollbild, die Karte gibt nicht nach
  if(el.matches("[role=switch],.tf-opt,.frl-sw,.an-tgl") && typeof swTrack==="function" && swTrack(el)) return;   // Zeile mit An/Aus-Schalter: nur der Schalter reagiert (Ferdinand 09.12.2026)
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

/* ---------- Zähler: Zahlen stehen sofort da, nichts zählt oder rollt hoch (Ferdinand 09.12.2026, ersetzt R1-11/R4-1 „Zahlen rollen“).
   data-roll an Zahlen ist nur noch Markierung (Tests, Leiste); bewusst keine Animation mehr – BEWEGUNG.md Block 8 Nr. 2. ---------- */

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
    if(e.closest(".swb-dim,.swb-gh,.ch-ghost,.chi-gh.over,.acpg-gh,.fx-conf,#toast,.offline,.fx-udim")) continue;
    while(e.parentElement && e.parentElement!==document.body) e = e.parentElement; if(over && (e===over || e.contains(over))) continue; return e; }
  return null; }
// Nachgeschärft 09.12. (Zucken): nur translate bewegen (läuft auf der Grafikkarte); das Abdunkeln übernimmt eine eigene schwarze Schicht
// mit opacity direkt über der Seite – filter:brightness auf einer ganzen Seite (samt Karte) zwang WebKit, jedes Bild neu zu malen.
function underAnim(el, toBack, ms){ if(!el || reduceMotion) return null; var d = ms || 500, a = {translate:"0 0"}, b = {translate:(-UNDER_X * 100)+"% 0"};
  try { var p = el.parentNode, dm = document.createElement("div"), z = getComputedStyle(el).zIndex; dm.className = "fx-udim"; dm.setAttribute("aria-hidden", "true");
    dm.style.zIndex = z==="auto" ? "0" : z; p.insertBefore(dm, el.nextSibling);
    var o0 = {opacity:0}, o1 = {opacity:+(1 - UNDER_B).toFixed(3)}, da = dm.animate(toBack ? [o1, o0] : [o0, o1], {duration:d, easing:EASE.sheet, fill:"forwards"});
    var rm = function(){ if(dm.parentNode) dm.parentNode.removeChild(dm); }; da.onfinish = rm; setTimeout(rm, d + 200); } catch(e){}
  return el.animate(toBack ? [b, a] : [a, b], {duration:d, easing:EASE.sheet}); }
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
  L.forEach(function(s){ if(s!==top && !s.contains(top) && !top.contains(s) && !STK.some(function(x){ return x.u===s; }) && stkAbove(top, s)) under = s; }); if(!under) return;
  var r = under.getBoundingClientRect(); if(r.bottom < innerHeight * .8) return;   // nur Bereiche, die unten liegen (über der Leiste-Kapsel endet die Karte etwas höher)
  // Zustand als Attribut (übersteht Neuzeichnen und abgebrochene Animationen), Übergang per CSS
  stkSet(under, true, parseFloat(getComputedStyle(top).animationDuration) || .42); STK.push({t:top, u:under, id:under.id}); stkWatch(); }, true);
// liegt a sichtbar über b? (fährt ein Bereich nur neu ein, der schon unter einem anderen liegt, tritt nicht der obere zurück)
function stkAbove(a, b){ function chain(e){ var L = []; for(; e && e!==document.body; e = e.parentElement) L.unshift(e); return L; }
  var A = chain(a), B = chain(b), i = 0; while(i < A.length && i < B.length && A[i]===B[i]) i++;
  if(i >= A.length || i >= B.length) return true;
  function z(L){ for(var k = i; k < L.length; k++){ var cs = getComputedStyle(L[k]); if(cs.zIndex!=="auto" && cs.position!=="static") return +cs.zIndex; } return 0; }
  var za = z(A), zb = z(B); if(za!==zb) return za > zb;
  return !!(A[i].compareDocumentPosition(B[i]) & Node.DOCUMENT_POSITION_PRECEDING); }
function stkDim(el){ var d = el.querySelector(":scope > .fx-stkdim"); if(d) return d; d = document.createElement("i"); d.className = "fx-stkdim"; d.setAttribute("aria-hidden", "true");
  if(getComputedStyle(el).position==="static") el.style.position = "relative"; el.appendChild(d); void d.offsetWidth; return d; }
function stkSet(el, on, s){ fxLog(on ? "stk-on" : "stk-off"); el.style.setProperty("--stkd", (s || .38).toFixed(3)+"s"); if(on) stkDim(el); el.setAttribute("data-stkt", ""); if(on) el.setAttribute("data-stk", ""); else el.removeAttribute("data-stk");
  clearTimeout(el.__stkT); el.__stkT = setTimeout(function(){ el.removeAttribute("data-stkt"); }, (s || .38) * 1000 + 60); }
function stkWatch(){ if(stkWatch.on) return; stkWatch.on = 1;
  (function tick(){ STK = STK.filter(function(k){
      // neu gezeichnet (Element ersetzt oder Attribut verloren): Zustand ohne Übergang wiederherstellen
      if(!k.u.isConnected && k.id && document.getElementById(k.id)) k.u = document.getElementById(k.id);
      if(stkVis(k.t) && stkVis(k.u)){ stkDim(k.u); if(!k.u.hasAttribute("data-stk")) k.u.setAttribute("data-stk", ""); return true; }
      stkSet(k.u, false, .38); return false; });
    if(STK.length) stkWatch.t = setTimeout(tick, 120); else { stkWatch.on = 0; if(stkWatch.mo) stkWatch.mo.disconnect(); } })();
  // Schließt der obere Bereich, kommt der untere im selben Bild zurück (vorher bis zu 120 ms Verzögerung, dann Sprung)
  if(!stkWatch.mo && window.MutationObserver) stkWatch.mo = new MutationObserver(function(){ if(!STK.length) return; cancelAnimationFrame(stkWatch.r);
    stkWatch.r = requestAnimationFrame(function(){ if(!stkWatch.on) return; clearTimeout(stkWatch.t); stkWatch.on = 0; stkWatch(); }); });
  if(stkWatch.mo) stkWatch.mo.observe(document.body, {subtree:true, childList:true, attributes:true, attributeFilter:["hidden", "class"]}); }

/* ---------- Neues von anderen live (R3-8): kurz zart blau hinterlegt, verblasst in 2 s ---------- */
function fxAccA(a){ var c = getComputedStyle(document.documentElement).getPropertyValue("--accent").trim() || "#007AFF", m = /^#([0-9a-f]{6})$/i.exec(c);
  if(!m) return "rgba(0,122,255,"+a+")"; var n = parseInt(m[1], 16); return "rgba("+(n >> 16)+","+((n >> 8) & 255)+","+(n & 255)+","+a+")"; }
function fxNew(el){ if(!el || reduceMotion) return; fxLog("new");
  el.animate([{boxShadow:"inset 0 0 0 999px "+fxAccA(.13)}, {boxShadow:"inset 0 0 0 999px "+fxAccA(.13), offset:.25}, {boxShadow:"inset 0 0 0 999px "+fxAccA(0)}], {duration:2000, easing:"ease-out"}); }
// Liste neu zeichnen mit Gleiten (FLIP) + neue Zeilen zart blau; root() liefert den Listenbehälter
function fxListWrap(get, set, root, isNew){ var f = get(); if(typeof f!=="function") return; set(function(){ var R = root(), s0 = !PTR.g && R && R.isConnected && R.getClientRects().length ? flipSnap(R) : null;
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
  chLsPut = function(el, force){ var R = !chLsQ && !chOpen && !PTR.g && el.querySelector(":scope > .ch-page > .ch-res"), s0 = R && R.getClientRects().length && !reduceMotion ? flipSnap(R) : null; chLsMark();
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

/* ---------- Karte lebendig nur beim Wechsel (R1-7): bei Tages-/Reisewechsel zeichnet sich die Route entlang, die Punkte ploppen
   nacheinander auf, sobald die Linie sie erreicht. Beim Schieben/Zoomen bleibt alles ruhig. Gezeichnet auf einer Leinwand über der Karte
   (Punkte und Wege liegen sonst auf der Grafikkarte); die echten Ebenen sind so lange unsichtbar und blenden am Ende weich ein.
   Gewählter Stopp (R2-17): wächst federnd zur Nadel, schrumpft beim Abwählen zurück. Jedes Bild wird je Bild neu projiziert – die Karte darf sich bewegen. ---------- */
// In den Klicktests (?rptest) aus (Tests wechseln Reise/Tag ständig und prüfen sofort Punkte/Wege); der eigene Test schaltet MFX.on ein
var MFX = {cv:null, raf:0, job:null, key:"", sv:[], sel:null, on:!/[?&]rptest\b/.test(location.search)};
var MFX_RT = ["rt-case", "rt-line", "rt-dot", "rt-hdot", "rt-dash"], MFX_MK = ["mk", "mk-lbl", "mk-lbl-sel"];
function mfxCtx(){ var box = map.getContainer(), c = MFX.cv, d = Math.min(2, devicePixelRatio || 1), w = box.clientWidth, h = box.clientHeight;
  if(!c || c.parentNode!==box){ c = MFX.cv = document.createElement("canvas"); c.className = "fx-map"; c.setAttribute("aria-hidden", "true"); box.appendChild(c); }
  if(c.width!==Math.round(w * d) || c.height!==Math.round(h * d)){ c.width = Math.round(w * d); c.height = Math.round(h * d); c.style.width = w+"px"; c.style.height = h+"px"; }
  c.style.opacity = "1"; var g = c.getContext("2d"); g.setTransform(d, 0, 0, d, 0, 0); g.clearRect(0, 0, w, h); return g; }
// Ebenen-Eigenschaft vorübergehend setzen (ohne Übergang), später zurück (mit kurzem Einblenden)
function mfxSet(id, prop, v){ if(!map.getLayer(id)) return; var o = map.getPaintProperty(id, prop);
  if(!MFX.sv.some(function(x){ return x[0]===id && x[1]===prop; })) MFX.sv.push([id, prop, o]);
  map.setPaintProperty(id, prop+"-transition", {duration:0, delay:0}); map.setPaintProperty(id, prop, v); }
function mfxRestore(ms){ MFX.sv.forEach(function(x){ try { if(!map.getLayer(x[0])) return; map.setPaintProperty(x[0], x[1]+"-transition", {duration:ms || 0, delay:0}); map.setPaintProperty(x[0], x[1], x[2]===undefined ? null : x[2]); } catch(e){} }); MFX.sv = []; }
function mfxStop(fade){ cancelAnimationFrame(MFX.raf); MFX.raf = 0; MFX.job = null; mfxRestore(fade ? 180 : 0);
  var ovE = MFX.ov; if(ovE){ MFX.ov = null; ovE.style.transition = fade ? "opacity .18s" : "none"; ovE.style.opacity = ""; setTimeout(function(){ ovE.style.transition = ""; }, 220); }
  var c = MFX.cv; if(c){ if(fade){ c.style.transition = "opacity .18s"; c.style.opacity = "0"; clearTimeout(c.__t); c.__t = setTimeout(function(){ if(!MFX.raf) c.getContext("2d").clearRect(0, 0, c.width, c.height); c.style.transition = ""; }, 200); }
    else c.getContext("2d").clearRect(0, 0, c.width, c.height); } }
function mfxRun(job){ if(MFX.job) mfxStop(false); MFX.job = job; job.t0 = performance.now();
  (function fr(t){ if(MFX.job!==job) return; var k = t - job.t0, g; try { g = mfxCtx(); if(job.draw(g, k)===false){ mfxStop(true); return; } } catch(e){ MFX.err = e && e.message; mfxStop(false); return; }
    MFX.raf = requestAnimationFrame(fr); })(job.t0); }
function mfxImg(g, name, lng, lat, s, a){ var c = MKCV[name]; if(!c || s <= .01) return; var q = map.project([lng, lat]), w = c.width / MKDPR, h = c.height / MKDPR;
  g.save(); g.globalAlpha = a==null ? 1 : a; g.translate(q.x, q.y); g.scale(s, s); g.drawImage(c, -w / 2, -h / 2, w, h); g.restore(); }
function mfxSpring(x){ if(x >= 1) return 1; if(x <= 0) return 0; return 1 - Math.cos(x * Math.PI * 1.1) * Math.exp(-4.6 * x) * (1 - x * .1); } // leichte Feder (~8 % Überschwingen)
function mfxEase(x){ x = Math.max(0, Math.min(1, x)); return x < .5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; }
function mfxEaseInv(y){ var a = 0, b = 1; for(var i = 0; i < 18; i++){ var m = (a + b) / 2; if(mfxEase(m) < y) a = m; else b = m; } return (a + b) / 2; }
function mfxIntro(){ if(!MFX.on || reduceMotion || !map || !mapReady) return; var R = RTF.slice(), M = MKF.filter(function(f){ return f.properties.t==="m"; }); if(!R.length && !M.length) return;
  fxLog("map-intro");
  // Weg in Bildschirm-Längen (Stand jetzt) → Anteil je Stück, damit die Linie gleichmäßig wächst
  var segs = [], tot = 0; R.forEach(function(f){ var co = f.geometry.coordinates, L = [0]; for(var i = 1; i < co.length; i++){ var a = map.project(co[i-1]), b = map.project(co[i]); L.push(L[i-1] + Math.hypot(b.x - a.x, b.y - a.y)); }
    segs.push({f:f, L:L, s:tot}); tot += L[L.length-1]; });
  var D = Math.max(650, Math.min(1300, 450 + tot * .9));
  // Punkt ploppt, wenn die Linie ihn erreicht (nächster Wegpunkt ≤ 26 px), sonst kurz nacheinander
  var pins = M.map(function(f, i){ var q = map.project(f.geometry.coordinates), best = null, bd = 26;
    segs.forEach(function(sg){ var co = sg.f.geometry.coordinates; for(var j = 0; j < co.length; j++){ var p = map.project(co[j]), d = Math.hypot(p.x - q.x, p.y - q.y); if(d < bd){ bd = d; best = sg.s + sg.L[j]; } } });
    return {f:f, t:best!=null && tot ? D * mfxEaseInv(best / tot) : 60 + i * 55}; });
  pins.sort(function(a, b){ return a.t - b.t; }); pins.forEach(function(p, i){ p.t = Math.max(p.t, i * 45); });
  var end = Math.max(D, pins.length ? pins[pins.length-1].t + 380 : 0) + 30;
  MFX_RT.forEach(function(id){ mfxSet(id, "line-opacity", 0); }); MFX_MK.forEach(function(id){ mfxSet(id, "icon-opacity", 0); });
  // Plaketten und Haltestellen der Wege (SVG darüber) erscheinen erst mit der fertigen Linie
  var ovE = document.getElementById("ov"); if(ovE){ ovE.style.transition = "none"; ovE.style.opacity = "0"; MFX.ov = ovE; }
  var land = token("--land") || "#fff"; MFX.hid = {rt:map.getPaintProperty("rt-line", "line-opacity"), mk:map.getPaintProperty("mk", "icon-opacity")};   // für Tests
  mfxRun({draw:function(g, k){ var z = map.getZoom(), zf = ovAt(OV.rt.zf, z), prog = mfxEase(k / D) * tot;
    // Rand (hell) und Linie je Stück bis zum aktuellen Fortschritt
    [0, 1].forEach(function(pass){ segs.forEach(function(sg){ if(prog <= sg.s) return; var co = sg.f.geometry.coordinates, P0 = sg.f.properties, lim = prog - sg.s, W = P0.w * zf;
      g.save(); g.lineCap = "round"; g.lineJoin = "round";
      if(pass===0){ g.strokeStyle = land; g.globalAlpha = OV.rt.caseOp * P0.o; g.lineWidth = (P0.w + OV.rt.case) * zf; }
      else { g.strokeStyle = P0.c; g.globalAlpha = P0.o; g.lineWidth = W; var dd = P0.d==="1 6" ? [.34, 2] : P0.d==="2 7" ? [.57, 2] : P0.d==="6 6" ? [1.34, 1.34] : null; if(dd) g.setLineDash([dd[0] * W, dd[1] * W]); }
      g.beginPath(); var a = map.project(co[0]); g.moveTo(a.x, a.y);
      for(var j = 1; j < co.length; j++){ var b = map.project(co[j]); if(sg.L[j] <= lim){ g.lineTo(b.x, b.y); a = b; continue; }
        var f = (lim - sg.L[j-1]) / Math.max(.001, sg.L[j] - sg.L[j-1]); g.lineTo(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f); break; }
      g.stroke(); g.restore(); }); });
    pins.forEach(function(p){ var x = (k - p.t) / 360; if(x <= 0) return; var c = p.f.geometry.coordinates; mfxImg(g, p.f.properties.i, c[0], c[1], .25 + .75 * mfxSpring(x), Math.min(1, x * 3)); });
    return k < end; }});
}
// Wechsel erkennen: Reise, gezeigte Tage oder „Alle Tage“ – nicht beim ersten Zeichnen, nicht weit rausgezoomt
(function(){ var ms = mkSet; mkSet = function(){ var r = ms.apply(this, arguments);
  try { var key = (S && S.cur || "")+"|"+mapDays().join(",")+"|"+(typeof farOn==="function" && farOn() ? "far" : ""), old = MFX.key; MFX.key = key;
    if(old && key!==old && !/\|far$/.test(key) && !/\|far$/.test(old) && !(typeof NAV!=="undefined" && NAV && NAV.pts)) mfxIntro();
    // Ort einplanen (R4-2): neuer Stopp am selben Tag → Punkt färbt sich fließend in die Tagesfarbe, Nummer ploppt
    var ids = MKF.filter(function(x){ return x.properties.t==="m" && x.properties.id; }).map(function(x){ return x.properties.id; }), was = MFX.ids; MFX.ids = ids;
    if(was && old===key){ var nw = ids.filter(function(i){ return was.indexOf(i) < 0 && i!==sel; }); if(nw.length && nw.length <= 3 && ids.length > nw.length) mfxPlanFx(nw); }
    mfxSelFx(); } catch(e){ MFX.err = e && e.message; } return r; }; })();
function mfxPlanFx(L, n){ if(!MFX.on || reduceMotion || !map || !mapReady) return;   // läuft gerade noch ein Karten-Effekt: kurz danach ploppen statt gar nicht
  if(MFX.job){ if((n || 0) < 12) setTimeout(function(){ mfxPlanFx(L, (n || 0) + 1); }, 50); return; }
  var F = MKF.filter(function(x){ return x.properties.t==="m" && L.indexOf(x.properties.id) > -1; }); if(!F.length) return;
  fxLog("plan-pop"); mfxRestore(0); MFX.plan = L.slice(); var hide = ["case", ["in", ["get", "id"], ["literal", L]], 0, 1];
  mfxSet("mk", "icon-opacity", hide); mfxSet("mk-lbl", "icon-opacity", hide);
  mfxRun({draw:function(g, k){ var x = Math.min(1, k / 520);
    F.forEach(function(f){ var c = f.geometry.coordinates, s = .5 + .5 * mfxSpring(x);
      if("filter" in g){ g.filter = "grayscale("+(1 - mfxEase(Math.min(1, x * 1.6))).toFixed(2)+")"; } mfxImg(g, f.properties.i, c[0], c[1], s, 1); if("filter" in g) g.filter = "none"; });
    return x < 1; }}); }
// Nadel: gewählter Stopp wächst federnd aus dem Punkt (Ballon steigt auf den Stiel), Abwählen schrumpft ihn zurück
function mfxSelFx(){ var f = MKF.filter(function(x){ return x.properties.t==="m" && x.properties.id && x.properties.id===sel; })[0], nm = f ? f.properties.i : "", was = MFX.sel;
  MFX.sel = f ? {id:sel, i:nm, c:f.geometry.coordinates} : null;
  if(!MFX.on || reduceMotion || MFX.job && !MFX.job.sel) return;
  if(f && (!was || was.id!==sel || was.i.indexOf("needle|")!==0) && nm.indexOf("needle|")===0){ fxLog("needle-grow"); var c = f.geometry.coordinates;
    mfxRestore(0); mfxSet("mk", "icon-opacity", ["case", ["==", ["get", "id"], sel], 0, 1]);
    mfxRun({sel:1, draw:function(g, k){ var x = k / 420, s = .45 + .55 * mfxSpring(x); mfxImg(g, nm, c[0], c[1], s, 1); return x < 1; }}); return; }
  if(was && was.i.indexOf("needle|")===0 && (!f || f.properties.id!==was.id)){ fxLog("needle-shrink"); var w0 = was;
    mfxRun({sel:1, draw:function(g, k){ var x = Math.min(1, k / 200); mfxImg(g, w0.i, w0.c[0], w0.c[1], 1 - .55 * mfxEase(x), 1 - x); return x < 1; }}); } }

/* ---------- Kartenflug nach Entfernung (R3-1): bis 50 km gleiten 0,8 s; bis 2.000 km im Bogen 1,5 s; darüber über den Globus 2,5 s.
   Kleine Wege (< 1 km, z. B. Punkt sichtbar halten) bleiben, wie sie sind. Kippen 2D↔3D (R5-3): weich ~0,6 s, Gebäude wachsen dabei aus dem Boden.
   In den Klicktests (?rptest) aus – viele Tests warten feste Zeiten auf die Kamera; der eigene Test schaltet es mit FXFLY.on ein. ---------- */
var FXFLY = {on:!/[?&]rptest\b/.test(location.search), last:""};
function fxMapPatch(m){ if(!m || m.__fxf) return; m.__fxf = 1; var E = m.easeTo, F = m.flyTo;
  m.easeTo = function(o, ed){ return fxCam(m, o, ed, E, F, false); };
  m.flyTo = function(o, ed){ return fxCam(m, o, ed, E, F, true); }; }
function fxCam(m, o, ed, E, F, fly){ var orig = fly ? F : E;
  if(!FXFLY.on || reduceMotion || !o || o.duration===0 || o.animate===false) return orig.call(m, o, ed);
  try {
    // Kippen: Gebäude wachsen mit (nur hin zu 3D), einheitlich 0,6 s ohne Feder
    var p0 = m.getPitch(); if(o.pitch!=null && !o.center && Math.abs(o.pitch - p0) > 20){ var n0 = Object.assign({}, o, {duration:600}); if(o.pitch > p0) fxB3dGrow(m, 600); FXFLY.last = "tilt"; fxLog("tilt"); return E.call(m, n0, ed); }
    if(!o.center) return orig.call(m, o, ed);
    var c = maplibregl.LngLat.convert(o.center), km = m.getCenter().distanceTo(c) / 1000, n = Object.assign({}, o); delete n.speed; delete n.curve;
    if(km < 1 || (!fly && km <= 50)) return orig.call(m, o, ed);
    if(km <= 50){ n.duration = 800; FXFLY.last = "glide"; fxLog("fly-glide"); return E.call(m, n, ed); }
    if(km <= 2000){ n.duration = 1500; FXFLY.last = "arc"; fxLog("fly-arc"); return F.call(m, n, ed); }
    n.duration = 2500; n.minZoom = Math.min(n.minZoom == null ? 2 : n.minZoom, 2); FXFLY.last = "globe"; fxLog("fly-globe"); return F.call(m, n, ed);
  } catch(e){ return orig.call(m, o, ed); } }
function fxB3dGrow(m, ms){ if(!m.getLayer("b3d")) return; var h = m.getPaintProperty("b3d", "fill-extrusion-height"); if(h==null) return;
  try { m.setPaintProperty("b3d", "fill-extrusion-height-transition", {duration:0, delay:0}); m.setPaintProperty("b3d", "fill-extrusion-height", 0);
    requestAnimationFrame(function(){ try { m.setPaintProperty("b3d", "fill-extrusion-height-transition", {duration:ms, delay:0}); m.setPaintProperty("b3d", "fill-extrusion-height", h); } catch(e){} }); } catch(e){} }

/* ---------- Standorte gleiten (R2-15, wie „Wo ist?“): neue Position eines Freundes gleitet ~1 s dorthin, keine Spur; große Sprünge (> 50 km) sofort ---------- */
var FRLG = {};
function frlAt(g, now){ var e = mfxEase(Math.min(1, (now - g.t0) / 1000)); return [g.a[0] + (g.b[0] - g.a[0]) * e, g.a[1] + (g.b[1] - g.a[1]) * e]; }
function frlGlide(v){ var la = +v.la, lo = +v.lo, g = FRLG[v.uid], now = performance.now(); if(!(la===la && lo===lo)) return v;
  if(!g || reduceMotion){ FRLG[v.uid] = {a:[la, lo], b:[la, lo], t0:0}; return v; }
  if(g.b[0]!==la || g.b[1]!==lo){ var c0 = frlAt(g, now), far = Math.abs(c0[0] - la) + Math.abs(c0[1] - lo) > .5;
    g.a = far ? [la, lo] : c0; g.b = [la, lo]; g.t0 = now; if(!far){ fxLog("frl-glide"); frlAnim(); } }
  var c = frlAt(g, now); return c[0]===la && c[1]===lo ? v : Object.assign({}, v, {la:c[0], lo:c[1]}); }
/* eigener Name: „frlTick“ ist das Senden der Position (23-freunde-standort.js) – gleicher Name hatte es überschrieben, Fehlerprotokoll 10.12. */
function frlAnim(){ if(frlAnim.on) return; frlAnim.on = 1;
  (function f(){ var now = performance.now(), act = Object.keys(FRLG).some(function(k){ return now - FRLG[k].t0 < 1000; }); try { scheduleOverlay(); } catch(e){}
    if(act) requestAnimationFrame(f); else frlAnim.on = 0; })(); }

/* ---------- Seite → Karte (R6-10, „Auf der Karte zeigen“): die Seite gleitet nach rechts weg, die Karte fliegt zum Ort (R3-1),
   der Punkt wächst zur Nadel (R2-17), die Ortskarte fährt hoch. Die Seite schließt wie bisher sofort; gleiten tut eine Kopie. ---------- */
function fxPageSnap(){ if(reduceMotion) return null; var L = document.elementsFromPoint(innerWidth / 2, innerHeight / 2), top = null;
  for(var i = 0; i < L.length && !top; i++){ var e = L[i]; if(e===document.body || e===document.documentElement) continue;
    while(e.parentElement && e.parentElement!==document.body) e = e.parentElement; top = e; }
  if(!top || top.id==="map" || top.id==="gl" || top.contains(document.getElementById("gl"))) return null;
  var r = top.getBoundingClientRect(); if(r.width < innerWidth * .9 || r.height < innerHeight * .8) return null;
  var all = top.querySelectorAll("*"), sc = []; if(top.scrollTop) sc.push([-1, top.scrollTop]);
  for(var j = 0; j < all.length; j++) if(all[j].scrollTop) sc.push([j, all[j].scrollTop]);
  return {el:top, cl:top.cloneNode(true), r:r, sc:sc}; }
function fxPageAway(S0){ if(!S0) return; var el = S0.el; if(el.isConnected && !el.hidden && el.getClientRects().length && getComputedStyle(el).visibility!=="hidden"){ var r2 = el.getBoundingClientRect(); if(r2.width >= innerWidth * .9) return; }
  var g = S0.cl; g.removeAttribute("id"); g.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); g.hidden = false; g.setAttribute("aria-hidden", "true"); g.classList.add("fx-away");
  g.style.cssText += ";position:fixed;left:"+S0.r.left+"px;top:"+S0.r.top+"px;width:"+S0.r.width+"px;height:"+S0.r.height+"px;margin:0;z-index:2147483000;pointer-events:none;display:block";
  document.body.appendChild(g); var all = g.querySelectorAll("*"); S0.sc.forEach(function(x){ var t = x[0] < 0 ? g : all[x[0]]; if(t) t.scrollTop = x[1]; });
  fxLog("page-away"); var a = g.animate([{transform:"translateX(0)", boxShadow:"0 0 30px rgba(0,0,0,.18)"}, {transform:"translateX(100%)", boxShadow:"0 0 30px rgba(0,0,0,0)"}], {duration:420, easing:EASE.sheet, fill:"forwards"});
  a.onfinish = function(){ g.remove(); }; setTimeout(function(){ g.remove(); }, 900); }
function fxToMap(fn){ return function(){ var s0 = fxPageSnap(), r = fn.apply(this, arguments); try { fxPageAway(s0); } catch(e){} return r; }; }
chShowPl = fxToMap(chShowPl); lsGoMap = fxToMap(lsGoMap);

/* ---------- Einrasten mit Schwung (R6-9): übernimmt das Fingertempo beim Loslassen und bremst weich an der Stufe (Apple-Kurve, kein Nachschwingen).
   dist = Reststrecke (px), v = Tempo in Zielrichtung (px/ms), base = Regel-Dauer (s, sonst Federdauer). Anfangstempo der Apple-Kurve = 2,25 × Strecke/Dauer. ---------- */
// Feder wie Apple Karten (10.12.2026): ohne eigene Regel-Dauer gilt die Federdauer; das Fingertempo steckt in der Kurve (fxEase)
function fxEase(dist, v){ dist = Math.abs(dist || 0); return upEase(v > 0 && dist > 0 ? v * 1000 / dist : 0); }
function fxFling(dist, v, base){ dist = Math.abs(dist || 0); if(reduceMotion) return 0; if(base == null) return upDur();
  var d = base;
  if(v > .25 && dist > 0){ d = Math.max(.16, Math.min(d, dist * 2.25 / v / 1000)); fxLog("fling"); } return d; }

/* ---------- Ortskarte seitlich wischen (R6-13): links = nächster, rechts = voriger Stopp desselben Tages; die Karte folgt dem Finger 1:1,
   fährt mit Schwung hinaus, die nächste gleitet von der anderen Seite herein, die Karte fliegt zum Stopp. Ohne Nachbarn: Gummiband.
   Hat Vorrang vor dem Seitenwischen vom Kartenrand (das ist bei offener Ortskarte ohnehin aus). ---------- */
function cardSwList(){ var id = sel, dk = id && dayOf(id); if(!dk) return null; var L = ord(dk).filter(function(x){ var p = P(x); return p && p.k!=="slot" && p.k!=="hotel" && hasLoc(p) && !mapHid(x); });
  var i = L.indexOf(id); return i < 0 ? null : {L:L, i:i}; }
(function(){ var G = null, NOCL = 0;
  function blocked(t){ return !!t.closest("input,textarea,select,[contenteditable],[role=slider],.grip,.sh-grip,[data-nowisch]") ||
    (function(){ for(var n = t; n && n.id!=="card" && n!==document.body; n = n.parentElement){ var cs = getComputedStyle(n); if(n.scrollWidth > n.clientWidth + 2 && (cs.overflowX==="auto" || cs.overflowX==="scroll")) return true; } return false; })(); }
  document.addEventListener("touchstart", function(e){ G = null; if(e.touches.length!==1 || desktop.matches) return; var c = $("card"); if(!c || c.hidden || !c.contains(e.target) || blocked(e.target)) return;
    var S0 = cardSwList(); if(!S0) return; var p = e.touches[0]; G = {el:c, x0:p.clientX, y0:p.clientY, dx:0, on:0, S:S0, pts:[[performance.now(), p.clientX]], w:c.getBoundingClientRect().width}; }, {capture:true, passive:true});
  document.addEventListener("touchmove", function(e){ if(!G) return; var p = e.touches[0], dx = p.clientX - G.x0, dy = p.clientY - G.y0;
    if(!G.on){ if(Math.abs(dx) < 10 && Math.abs(dy) < 10) return; if(Math.abs(dx) < Math.abs(dy) * 1.3){ G = null; return; } G.on = 1; try { G.el.getAnimations().forEach(function(a){ a.cancel(); }); } catch(x){} }
    if(e.cancelable) e.preventDefault(); e.stopPropagation();
    var has = dx < 0 ? G.S.i < G.S.L.length - 1 : G.S.i > 0; G.dx = has ? dx : dx * .28;   // ohne Nachbarn: Gummiband
    G.el.style.translate = G.dx.toFixed(1)+"px 0"; var now = performance.now(); G.pts.push([now, p.clientX]); while(G.pts.length > 2 && now - G.pts[0][0] > 100) G.pts.shift(); }, {capture:true, passive:false});
  function end(){ var g = G; G = null; if(!g || !g.on) return; NOCL = Date.now() + 400; var el = g.el, a = g.pts[0], b = g.pts[g.pts.length - 1], v = b[0] > a[0] ? (b[1] - a[1]) / (b[0] - a[0]) : 0;
    var dir = g.dx < 0 ? 1 : -1, j = g.S.i + dir, nx = g.S.L[j], go = !!nx && wischGo(Math.abs(g.dx), g.w, -dir * v);
    if(!go){ el.animate([{translate:g.dx+"px 0"}, {translate:"0 0"}], {duration:320, easing:EASE.sheet}); el.style.translate = ""; return; }
    fxLog("card-swipe"); var out = -dir * (g.w + 24), du = fxFling(Math.abs(out - g.dx), Math.abs(v), .26) * 1000 || 1;
    var an = el.animate([{translate:g.dx+"px 0"}, {translate:out+"px 0"}], {duration:du, easing:EASE.sheet, fill:"forwards"});
    an.onfinish = function(){ el.style.translate = ""; select(nx); try { revealPoint(P(nx), 0, true); } catch(x){} an.cancel();
      var c2 = $("card"); if(c2 && !c2.hidden && !reduceMotion) c2.animate([{translate:(-out * .6)+"px 0", opacity:.4}, {translate:"0 0", opacity:1}], {duration:340, easing:EASE.sheet}); }; }
  document.addEventListener("touchend", end, {capture:true, passive:true}); document.addEventListener("touchcancel", end, {capture:true, passive:true});
  document.addEventListener("click", function(e){ if(Date.now() < NOCL && $("card") && $("card").contains(e.target)){ e.preventDefault(); e.stopPropagation(); } }, true);
})();

/* ---------- Schalter wie iOS (R3-7, Ferdinand 09.12.2026): nur der Schalter reagiert (die Zeile bleibt ruhig, FXP_NO), die Fläche wechselt weich
   die Farbe, der Knopf gleitet von seiner Seite herüber. Wird der Schalter beim Antippen neu gezeichnet (Einstellungen zeichnen die Seite neu),
   setzt swGlide den neuen Schalter für einen Augenblick ohne Übergang auf den alten Zustand und dann auf den neuen – so läuft derselbe
   CSS-Übergang wie ohne Neuzeichnen (früher Web-Animation auf ::after, die auf dem iPhone nicht flüssig lief). Läuft noch vor dem Malen
   (Lauscher am Fenster = nach allen anderen), Rückfall im nächsten Bild. Knopf je Bauart: Pseudo-Element ::after oder <i>. ---------- */
var SWK = [[".sw-mini", "::after"], [".frl-sw", "i"], [".an-tgl", "i"], [".sw2", "::after"], [".nw-zt .sw", "::after"]];
function swTrack(b){ for(var i = 0; i < SWK.length; i++){ var t = b.matches(SWK[i][0]) ? b : b.querySelector(SWK[i][0]); if(t) return {t:t, k:SWK[i][1]}; } return null; }
function swOn(b, t){ return b.getAttribute("aria-checked")==="true" || t.classList.contains("on") || t.getAttribute("aria-checked")==="true"; }
// Wo der sichtbare Zustand hängt: Klasse .on am Schalter oder aria-checked am Schalter bzw. an der Zeile
function swHolder(t){ if(t.matches(".sw-mini,.an-tgl")) return {el:t, cls:"on"}; if(t.matches(".frl-sw")) return {el:t};
  var p = t.closest(".tf-opt,.nw-zt,[aria-checked]"); return p ? {el:p} : null; }
function swShow(h, v){ if(h.cls) h.el.classList.toggle(h.cls, v); else h.el.setAttribute("aria-checked", String(v)); }
function swGlide(T, was, on){ var h = swHolder(T.t); if(!h) return; var t = T.t, kn = T.k==="i" ? t.querySelector("i") : null;
  t.classList.add("sw-now"); swShow(h, was);
  void t.offsetWidth; void getComputedStyle(t).backgroundColor; void (kn ? getComputedStyle(kn).transform : getComputedStyle(t, "::after").transform);   // alter Zustand steht (Layout, ohne Übergang)
  t.classList.remove("sw-now"); swShow(h, on); }
document.addEventListener("click", function(e){ if(reduceMotion) return; var b = e.target.closest && e.target.closest("[role=switch],.tf-opt,.frl-sw,.an-tgl"); if(!b) return; var T0 = swTrack(b); if(!T0) return;
  var q = b.hasAttribute("data-act") ? "[data-act=\""+b.getAttribute("data-act")+"\"]" : null; if(q) ["data-v", "data-f", "data-k", "data-id", "data-uid"].forEach(function(a){ var v = b.getAttribute(a); if(v) q += "["+a+"=\""+v.replace(/"/g, "\\\"")+"\"]"; });
  var was = swOn(b, T0.t), done = false;
  var fin = function(){ if(done) return; var nb = b.isConnected ? b : q && document.querySelector(q); if(!nb) return;
    if(nb===b){ if(swOn(b, T0.t)!==was) done = true; return; }   // nicht neu gezeichnet: der CSS-Übergang läuft von selbst
    var T = swTrack(nb); if(!T) return; var on = swOn(nb, T.t); if(on===was) return; done = true; fxLog("switch"); swGlide(T, was, on); };
  var w = function(){ window.removeEventListener("click", w); fin(); }; window.addEventListener("click", w);
  requestAnimationFrame(function(){ fin(); requestAnimationFrame(function(){ fin(); window.removeEventListener("click", w); }); }); }, true);

/* ---------- Umschalter mit zwei Seiten als Schiebeschalter (Ferdinand 10.12.2026): Planen/Unterwegs oben rechts, Ansicht/Bearbeiten im Reise-Menü,
   Zeitleiste/Kacheln im Profil. Jeder Tipp auf den Schalter wechselt (auch auf die schon gewählte Seite oder den Rand), der Knopf .seg-k gleitet
   wie beim An/Aus-Schalter (nur transform, 0,38 s, leicht federnd). Lage aus data-on (0 = links, 1 = rechts). Wird beim Antippen neu gezeichnet,
   setzt segGlide den neuen Schalter kurz ohne Übergang auf die alte Lage (gleicher Weg wie swGlide). ---------- */
function segFlip(t, cur, a, b){ var v = t.getAttribute("data-v"); return t.closest && t.closest(".seg-sl") && v===cur ? (cur===a ? b : a) : v; }
function segGlide(el, was){ var on = el.getAttribute("data-on"); if(on===was) return; var k = el.querySelector(".seg-k"); if(!k) return;
  el.classList.add("seg-now"); el.setAttribute("data-on", was); void getComputedStyle(k).transform;
  el.classList.remove("seg-now"); el.setAttribute("data-on", on); fxLog("segslide"); }
document.addEventListener("click", function(e){ if(reduceMotion) return; var b = e.target.closest && e.target.closest(".seg-sl[data-sl]"); if(!b) return;
  var sl = b.getAttribute("data-sl"), was = b.getAttribute("data-on"), done = false;
  var fin = function(){ if(done) return; if(b.isConnected){ if(b.getAttribute("data-on")!==was) done = true; return; }
    var nb = document.querySelector(".seg-sl[data-sl=\""+sl+"\"]"); if(!nb) return; done = true; segGlide(nb, was); };
  var w = function(){ window.removeEventListener("click", w); fin(); }; window.addEventListener("click", w);
  requestAnimationFrame(function(){ fin(); requestAnimationFrame(function(){ fin(); window.removeEventListener("click", w); }); }); }, true);

/* ---------- Kopiert / Link geteilt (R3-2): keine Meldung – das Symbol im gedrückten Knopf wird ~1,5 s zum blauen Haken.
   Ohne passenden Knopf (z. B. Menü schon zu) bleibt die Meldung. ---------- */
var FXLB = null, FXOK = "<svg class=\"fx-oksvg\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4.5 10.4l3.6 3.6 7.4-8\"/></svg>";
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("button,[role=button]"); if(b) FXLB = {el:b, t:Date.now()}; }, true);
function fxCopied(b){ var svg = b && b.querySelector("svg"); if(!svg || b.classList.contains("fx-ok")) return !!(b && b.classList.contains("fx-ok"));
  fxLog("copied"); var old = svg, ok = document.createElement("span"); ok.innerHTML = FXOK; var ns = ok.firstChild;
  ns.setAttribute("width", old.getAttribute("width") || ""); ns.style.width = old.getBoundingClientRect().width+"px"; ns.style.height = old.getBoundingClientRect().height+"px";
  old.replaceWith(ns); b.classList.add("fx-ok"); var lb = b.getAttribute("aria-label"); b.setAttribute("aria-label", "Kopiert");
  if(!reduceMotion){ ns.animate([{transform:"scale(.4)", opacity:0}, {transform:"scale(1)", opacity:1}], {duration:380, easing:EASE.pop}); var p = ns.querySelector("path"); p.setAttribute("pathLength", "1"); p.animate([{strokeDasharray:"1", strokeDashoffset:1}, {strokeDasharray:"1", strokeDashoffset:0}], {duration:300, delay:60, easing:EASE.std, fill:"backwards"}); }
  setTimeout(function(){ if(ns.isConnected) ns.replaceWith(old); b.classList.remove("fx-ok"); if(lb!=null) b.setAttribute("aria-label", lb); else b.removeAttribute("aria-label"); }, 1500); return true; }
(function(){ var t0 = toast; toast = function(msg, undo){
  if(!undo && typeof msg==="string" && /(^|\s)(kopiert|Kopiert)$|^Link geteilt$|^Geteilt$/.test(msg.trim())){ var b = FXLB && Date.now() - FXLB.t < 3000 && FXLB.el.isConnected && FXLB.el.getClientRects().length ? FXLB.el : null;
    if(b && fxCopied(b)) return; }
  return t0.apply(this, arguments); }; })();

/* ---------- Fehler im Feld (R2-3): Feld schüttelt kurz (wie die iOS-Code-Eingabe) und bleibt gedämpft rot umrandet, bis man es korrigiert; der Satz steht darunter.
   Greift für jede Fehlerzeile (p.err[role=alert]) – das Feld davor im selben Formular – und für die Anmeldung. ---------- */
function fxBad(inp){ if(!inp) return; fxLog("shake"); inp.classList.add("fx-bad"); var box = inp.closest(".gi-row,label,.tf-f,.fld") || inp;
  if(!reduceMotion) box.animate([{translate:"0 0"}, {translate:"-8px 0"}, {translate:"7px 0"}, {translate:"-5px 0"}, {translate:"3px 0"}, {translate:"0 0"}], {duration:420, easing:"ease-out"});
  var off = function(){ inp.classList.remove("fx-bad"); inp.removeEventListener("input", off); }; inp.addEventListener("input", off); }
function fxErrField(p){ var root = p.closest("form,.tf,.sh-card,.pop,.acctpop,.ag-card,#gate") || p.parentElement, L = root ? [].slice.call(root.querySelectorAll("input:not([type=hidden]):not([type=checkbox]):not([type=radio]),textarea")) : [], best = null;
  L.forEach(function(i){ if(i.compareDocumentPosition(p) & Node.DOCUMENT_POSITION_FOLLOWING) best = i; }); return best || L[0] || null; }
new MutationObserver(function(ms){ ms.forEach(function(m){ m.addedNodes.forEach(function(n){ if(n.nodeType!==1) return; var L = n.matches("p.err[role=alert]") ? [n] : [].slice.call(n.querySelectorAll ? n.querySelectorAll("p.err[role=alert]") : []);
  L.forEach(function(p){ var k = p.textContent, now = Date.now(); if(fxErrField.k===k && now - fxErrField.t < 2500) return; fxErrField.k = k; fxErrField.t = now; fxBad(fxErrField(p)); }); }); }); }).observe(document.body, {childList:true, subtree:true});
(function(){ var s0 = setAcct; setAcct = function(st, msg){ var r = s0.apply(this, arguments);
  if(typeof msg==="string" && msg && !acct.user && /stimmt nicht|eingeben|ungültig|zu kurz|nicht gefunden|vergeben|existiert/i.test(msg)){ var pw = /Passwort/.test(msg), ml = /E-Mail/.test(msg);
    if(ml || !pw) fxBad($("acMail")); if(pw) fxBad($("acPw")); } return r; }; })();

/* ---------- Weich überblenden (View Transitions, Safari 18+): Hell/Dunkel 0,4 s (R2-16, die Karte blendet mit, sobald sie neu gezeichnet ist),
   nach dem Anmelden in die Startseite 0,4 s (R4-5), neues Profil-/Titelbild 0,3 s (R4-7). Ohne Unterstützung: sofort. ---------- */
// Achtung: die Änderung läuft dabei ein Bild später (View Transition). In den Klicktests aus (FXVT.on), dort sofort.
var FXVT = {on:!/[?&]rptest\b/.test(location.search)};
function fxXfade(fn, ms, wait){ if(!FXVT.on || reduceMotion || !document.startViewTransition || document.hidden){ fn(); return; }
  fxLog("xfade"); var de = document.documentElement; de.style.setProperty("--vtd", (ms || 300)+"ms");
  try { var vt = document.startViewTransition(function(){ fn(); return wait ? wait() : null; }); vt.finished.then(function(){ de.style.removeProperty("--vtd"); }, function(){ de.style.removeProperty("--vtd"); }); }
  catch(e){ fn(); } }
// Karte nach Stilwechsel: bis zu 900 ms warten, bis sie wieder steht (sonst blendet ein leerer Hintergrund ein)
function fxMapIdle(){ return new Promise(function(res){ if(!map || !map.once){ res(); return; } var t = setTimeout(res, 900); map.once("idle", function(){ clearTimeout(t); res(); }); }); }
(function(){ var t0 = themeApply; themeApply = function(){ var a = arguments, self = this, dk = isDark();
  fxXfade(function(){ t0.apply(self, a); }, 400, function(){ return isDark()!==dk ? fxMapIdle() : null; }); }; })();
// Anmelden: verschwindet die Anmeldeseite, blendet eine Kopie von ihr 0,4 s über der Startseite aus (sofort, ohne Warten auf ein Bild)
(function(){ var g0 = renderGate; renderGate = function(){ var g = $("gate"), was = !!(g && !g.hidden && document.body.classList.contains("gated")), cl = was && FXVT.on && !reduceMotion ? g.cloneNode(true) : null, r = g0.apply(this, arguments);
  if(cl && (g.hidden || !document.body.classList.contains("gated"))){ fxLog("login-fade"); cl.removeAttribute("id"); cl.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); cl.hidden = false; cl.setAttribute("aria-hidden", "true"); cl.classList.add("fx-away");
    var rc = g.getBoundingClientRect(); cl.style.cssText += ";position:fixed;inset:0;z-index:2147483000;pointer-events:none"; document.body.appendChild(cl);
    var a = cl.animate([{opacity:1}, {opacity:0}], {duration:400, easing:"ease", fill:"forwards"}); a.onfinish = function(){ cl.remove(); }; setTimeout(function(){ cl.remove(); }, 900); }
  return r; }; })();

/* ======================= Schritt 6b: kleine Effekte ======================= */

/* ---------- „mehr“ / „Alle anzeigen“ (R5-4): weich aufklappen ~0,3 s, Inhalt darunter gleitet mit, der Knopf blendet über.
   Greift für jede Aktion in FXEXP_ACT: Höhe des Behälters vor und nach dem Neuzeichnen messen und dazwischen gleiten. ---------- */
var FXEXP_ACT = {dcx:1, zall:1, aktall:1}, FXEXP = {h0:0, h1:0};
function fxExpQ(b){ var q = "[data-act=\""+b.getAttribute("data-act")+"\"]";
  ["data-k", "data-trip"].forEach(function(a){ var v = b.getAttribute(a); if(v) q += "["+a+"=\""+v.replace(/"/g, "\\\"")+"\"]"; }); return q; }
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("[data-act]"); if(!b || !FXEXP_ACT[b.getAttribute("data-act")] || reduceMotion) return;
  var box = b.parentElement, h0 = box ? box.getBoundingClientRect().height : 0, q = fxExpQ(b); if(!h0) return;
  Promise.resolve().then(function(){ setTimeout(function(){ fxExpand(q, h0); }, 0); }); }, true);
function fxExpand(q, h0){ var L = document.querySelectorAll(q), b = null; for(var i = 0; i < L.length && !b; i++) if(L[i].getClientRects().length) b = L[i];
  if(!b) return; var box = b.parentElement, h1 = box.getBoundingClientRect().height; if(Math.abs(h1 - h0) < 3) return; fxLog("expand"); FXEXP = {h0:Math.round(h0), h1:Math.round(h1)};
  var ov = box.style.overflow; box.style.overflow = "hidden";
  var a = box.animate([{height:h0+"px"}, {height:h1+"px"}], {duration:300, easing:EASE.sheet}); a.onfinish = a.oncancel = function(){ box.style.overflow = ov; };
  b.animate([{opacity:0}, {opacity:1}], {duration:260, easing:"ease"}); }

/* ---------- Leere Bereiche (R2-8): feines Linien-Symbol schwebt langsam (~3 s) auf und ab, darunter Satz (+ Knopf).
   emIc(Name) vor den Satz setzen; die Chatliste (.ch-none) und der KI-Verlauf (.ai-empty) schweben ebenso. ---------- */
function emIc(n){ return "<span class=\"em-ic\" aria-hidden=\"true\">"+ic(n)+"</span>"; }

/* ---------- Animierte Symbole (R2-11): Glocke wackelt bei neuer Mitteilung, Papierflieger zischt beim Senden ab,
   Lesezeichen füllt sich beim Merken mit kleinem Ploppen (R4-1, die Zahl am Gemerkt-Knopf rollt per data-roll). ---------- */
var NTBN = null;
(function(){ var b0 = ntBadge; ntBadge = function(){ var r = b0.apply(this, arguments), n = acct.user ? ntUnread() : 0, b = $("bellBtn");
  if(NTBN!==null && n > NTBN && b && !b.hidden && !reduceMotion){ var s = b.querySelector("svg"); if(s){ fxLog("bell");
    s.animate([{rotate:"0deg"}, {rotate:"16deg"}, {rotate:"-13deg"}, {rotate:"9deg"}, {rotate:"-5deg"}, {rotate:"2deg"}, {rotate:"0deg"}], {duration:760, easing:"ease-out"}); } }
  NTBN = n; return r; }; })();
function fxGhostOf(el){ var r = el.getBoundingClientRect(); if(!r.width) return null; var g = el.cloneNode(true);
  g.style.cssText = "position:fixed;left:"+r.left+"px;top:"+r.top+"px;width:"+r.width+"px;height:"+r.height+"px;margin:0;z-index:2147483000;pointer-events:none;color:"+getComputedStyle(el).color;
  g.classList.add("fx-gh"); document.body.appendChild(g); return g; }
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("#chView .ch-send"); if(!b || reduceMotion) return;
  var inp = $("chIn"), s = b.querySelector("svg"); if(!s || !inp || !inp.value.trim()) return; fxLog("plane");
  var g = fxGhostOf(s); if(g){ var a = g.animate([{transform:"none", opacity:1}, {transform:"translate(22px,-26px) scale(.7)", opacity:0}], {duration:340, easing:"cubic-bezier(.5,0,.75,0)"}); a.onfinish = function(){ g.remove(); }; }
  s.animate([{opacity:0, transform:"translate(-12px,12px) scale(.6)"}, {opacity:0, transform:"translate(-12px,12px) scale(.6)", offset:.45}, {opacity:1, transform:"translate(-1px,1px)"}], {duration:620, easing:EASE.spring}); }, true);
var FXMERK = "[data-act=poimerk],[data-act=poiadd][data-to=wish],[data-act=pmerk],[data-act=dctake]:not(.on),[data-act=dcvwish],[data-act=chwish],[data-act=lpmerk],[data-act=slotwish][aria-pressed=false],[data-act=antipst][data-st=m]";
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest(FXMERK); if(!b || reduceMotion) return;
  var s = b.querySelector("svg"); if(!s) return; var g = fxGhostOf(s); if(!g) return; fxLog("bookmark");
  g.setAttribute("fill", "currentColor"); g.style.color = "var(--accent)";
  var a = g.animate([{transform:"scale(1)", opacity:1}, {transform:"scale(1.4)", opacity:1, offset:.38}, {transform:"scale(1)", opacity:1, offset:.7}, {transform:"scale(1)", opacity:0}], {duration:620, easing:EASE.spring});
  a.onfinish = function(){ g.remove(); }; }, true);

/* ---------- Foto-Upload (R2-13): Vorschau sofort blass, feiner weißer Ring füllt sich; fertig = kräftig + Haken.
   Firestore meldet keinen Fortschritt → der Ring läuft gebremst auf ~90 % zu und schließt, sobald das Foto aus der Warteschlange ist.
   Nur angemeldet (sonst lädt nichts hoch). UPFX.on: in den Klicktests aus, der eigene Test schaltet ein. ---------- */
var UPFX = {on:!/[?&]rptest\b/.test(location.search), q:{}, t:{}};
function upfxIds(){ if(!UPFX.on || (!acct.user && !UPFX.force)) return {}; var o = {}; try { phQueue().up.forEach(function(id){ o[id] = 1; }); } catch(e){} return o; }
function upfxMark(root){ var Q = UPFX.q; if(!Object.keys(Q).length || !root.querySelectorAll) return;
  var L = root.matches && root.matches("img[data-ph]") ? [root] : [].slice.call(root.querySelectorAll("img[data-ph]"));
  L.forEach(function(im){ var id = im.getAttribute("data-ph"); if(!Q[id] || im.classList.contains("fx-upl")) return; requestAnimationFrame(function(){ upfxRing(im, id); }); }); }
function upfxRing(im, id){ if(!im.isConnected || im.offsetWidth < 36 || !im.parentElement || im.classList.contains("fx-upl")) return;
  im.classList.add("fx-upl"); var p = im.parentElement, o = document.createElement("span"), el = Date.now() - (UPFX.t[id] || Date.now());
  if(getComputedStyle(p).position==="static" && getComputedStyle(im).position==="static"){ o.style.left = im.offsetLeft+"px"; o.style.top = im.offsetTop+"px"; }
  else { o.style.left = im.offsetLeft+"px"; o.style.top = im.offsetTop+"px"; }
  o.style.width = im.offsetWidth+"px"; o.style.height = im.offsetHeight+"px"; o.className = "fx-upr"; o.setAttribute("data-up", id); o.setAttribute("aria-hidden", "true");
  o.innerHTML = "<svg viewBox=\"0 0 36 36\"><circle class=\"u0\" cx=\"18\" cy=\"18\" r=\"14\"/><circle class=\"u1\" cx=\"18\" cy=\"18\" r=\"14\" pathLength=\"1\" style=\"animation-delay:-"+el+"ms\"/><path class=\"uk\" d=\"M12.5 18.4l3.6 3.6 7.4-7.6\" pathLength=\"1\"/></svg>";
  im.insertAdjacentElement("afterend", o); }
function upfxSync(){ var N = upfxIds(), O = UPFX.q; UPFX.q = N;
  Object.keys(N).forEach(function(id){ if(!UPFX.t[id]) UPFX.t[id] = Date.now(); });
  Object.keys(O).forEach(function(id){ if(N[id]) return; delete UPFX.t[id]; fxLog("upload-done");
    document.querySelectorAll(".fx-upr[data-up=\""+id+"\"]").forEach(function(o){ o.classList.add("done"); setTimeout(function(){ o.classList.add("out"); setTimeout(function(){ o.remove(); }, 320); }, 900); });
    document.querySelectorAll("img.fx-upl[data-ph=\""+id+"\"]").forEach(function(im){ im.classList.remove("fx-upl"); }); });
  upfxMark(document.body); }
(function(){ var s0 = phSaveQ; phSaveQ = function(){ var r = s0.apply(this, arguments); try { upfxSync(); } catch(e){} return r; }; })();
new MutationObserver(function(ms){ if(!Object.keys(UPFX.q).length) return; ms.forEach(function(m){ m.addedNodes.forEach(function(n){ if(n.nodeType===1) upfxMark(n); }); }); }).observe(document.documentElement, {childList:true, subtree:true});
setTimeout(upfxSync, 0);

/* ---------- Bewerten (R2-14): die Bewertung gleitet zur neuen Stufe (Farbe und Text), bei Outstanding, Must Have und Highlight
   läuft einmal ein kurzer Schimmer darüber. Das Menü schließt sofort (Regel), der Effekt spielt am Bewerten-Knopf. ---------- */
var FXRP = null, FXRT = null;
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("[data-act=ratepick]");
  if(b){ var cs = getComputedStyle(b); FXRP = {bg:cs.backgroundColor, col:cs.color, t:Date.now()}; return; }
  var r = e.target.closest && e.target.closest("#jpMenu [data-act=rate],#jpMenu [data-act=rateover],#jpMenu [data-act=jphl]"); if(!r || reduceMotion) return;
  var m = r.closest("#jpMenu"), act = r.getAttribute("data-act"), on = r.getAttribute("aria-checked")!=="true";
  FXRT = {id:m.getAttribute("data-id"), shim:on && (act==="jphl" || (act==="rate" && /^(1|2)$/.test(r.getAttribute("data-v")))), t:Date.now()};
  requestAnimationFrame(function(){ requestAnimationFrame(fxRateFx); }); }, true);
function fxRateFx(){ var f = FXRT, o = FXRP && Date.now() - FXRP.t < 30000 ? FXRP : null; FXRT = null; if(!f) return;
  var L = [].slice.call(document.querySelectorAll("[data-act=ratepick]")).filter(function(b){ return b.getClientRects().length; }); if(!L.length) return; fxLog("rate-glide");
  L.forEach(function(b){ var cs = getComputedStyle(b);
    if(o && (o.bg!==cs.backgroundColor || o.col!==cs.color)) b.animate([{backgroundColor:o.bg, color:o.col}, {backgroundColor:cs.backgroundColor, color:cs.color}], {duration:360, easing:EASE.std});
    [].slice.call(b.children).forEach(function(c){ c.animate([{transform:"translateY(7px)", opacity:.2}, {transform:"none", opacity:1}], {duration:380, easing:EASE.spring}); });
    // Schimmer auf der Form des Knopfs (runder Kreis über der Beschriftung), nicht als Rechteck über Kreis und Text
    var sh = [].slice.call(b.children).filter(function(c){ var r = getComputedStyle(c).borderTopLeftRadius; return c.offsetWidth > 24 && r && r!=="0px"; })[0] || b;
    if(f.shim){ fxLog("shimmer"); sh.classList.remove("fx-shim"); void sh.offsetWidth; sh.classList.add("fx-shim"); clearTimeout(sh._shT); sh._shT = setTimeout(function(){ sh.classList.remove("fx-shim"); }, 1300); } }); }

/* ---------- Reise-Fortschritt (R3-9): Ring in der Statuszeile der Reiseseite füllt sich beim Öffnen, die Zahl steht sofort da.
   Läuft: Tag x von n · Geplant: Anteil geplanter Tage (Zahl = Tage bis zur Abreise) · Abgeschlossen: voll. ---------- */
function rspRing(k){ k = Math.max(0, Math.min(1, k)); return "<svg class=\"rsp-rg\" viewBox=\"0 0 20 20\" aria-hidden=\"true\"><circle class=\"r0\" cx=\"10\" cy=\"10\" r=\"7.6\"/><circle class=\"r1\" cx=\"10\" cy=\"10\" r=\"7.6\" pathLength=\"1\" style=\"stroke-dasharray:"+k.toFixed(3)+" 1\" transform=\"rotate(-90 10 10)\"/></svg>"; }
(function(){ var o0 = rspOpen; rspOpen = function(id){ var r = o0.apply(this, arguments), el = $("rspView");
  var c = el && !el.hidden && el.querySelector(".rsp-rg .r1"); if(c && !reduceMotion){ fxLog("ring-fill"); var k = (c.style.strokeDasharray || "0").split(/[ ,]+/)[0];
    c.animate([{strokeDasharray:"0 1"}, {strokeDasharray:k+" 1"}], {duration:900, delay:260, easing:EASE.sheet, fill:"backwards"}); }
  return r; }; })();

/* ---------- Fotos mehrfach auswählen (R4-6): gewähltes Foto schrumpft leicht (~0,88), die blaue Nummer der Reihenfolge ploppt oben rechts. ---------- */
document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("[data-act=hlpick],[data-pubph]"); if(!b || reduceMotion) return;
  var q = b.hasAttribute("data-pubph") ? "[data-pubph=\""+b.getAttribute("data-pubph")+"\"]" : "[data-act=hlpick][data-k=\""+b.getAttribute("data-k").replace(/"/g, "\\\"")+"\"]", was = b.getAttribute("aria-pressed")==="true";
  setTimeout(function(){ var n = document.querySelector(q) || b; if(!n.isConnected) return; var on = n.getAttribute("aria-pressed")==="true"; if(on===was) return; fxLog(on ? "pick" : "unpick");
    var im = n.querySelector("img"); if(im) im.animate([{scale:on ? "1" : ".88"}, {scale:on ? ".88" : "1"}], {duration:320, easing:EASE.spring});
    var s = n.querySelector(".hl-sel,i"); if(s && on) s.animate([{transform:"scale(.3)"}, {transform:"scale(1.18)", offset:.55}, {transform:"scale(1)"}], {duration:380, easing:EASE.spring}); }, 0); }, true);

/* ---------- Story (R5-6, R2-20): Teilen → die Story schrumpft und fliegt in den eigenen Kreis der Stories-Leiste, der Ring dreht sich,
   bis das Hochladen fertig ist, dann ist er farbig. Fehler: die Story kommt zurück. Beim Öffnen einer Story dreht sich der Ring am Profilbild,
   bis das ganze Bild geladen ist. ---------- */
var STUP = null;
function stRingUp(on){ var c = document.querySelector("#stRowBox .st-me"); if(c) { c.classList.toggle("fx-up", !!on); var n = c.querySelector(":scope > i"); if(n) n.textContent = on ? "Wird geteilt" : "Deine Story"; } }
(function(){
  var p0 = stPost; stPost = function(){ var el = $("stPop"), pv = el && el.querySelector(".st-prev img"), r = pv && pv.getBoundingClientRect(), src = pv && pv.src;
    var res = p0.apply(this, arguments);
    if(STED && STED.busy && pv && r && r.width && !reduceMotion){ STUP = {t:Date.now()}; fxLog("story-fly"); el.classList.add("fx-stgone"); stRingUp(true);
      var tg = document.querySelector("#stRowBox .st-me .st-ring"), tr = tg && tg.getBoundingClientRect(), g = document.createElement("img");
      if(!tr || !tr.width || tr.bottom < 0 || tr.top > innerHeight) tr = {left:innerWidth/2 - 30, top:60, width:60, height:60};
      g.src = src; g.className = "fx-gh"; g.style.cssText = "position:fixed;left:"+r.left+"px;top:"+r.top+"px;width:"+r.width+"px;height:"+r.height+"px;object-fit:cover;border-radius:18px;z-index:2147483000;pointer-events:none;transform-origin:0 0";
      document.body.appendChild(g); var sx = tr.width / r.width, sy = tr.height / r.height;
      var a = g.animate([{transform:"none", borderRadius:"18px", opacity:1}, {transform:"translate("+(tr.left - r.left)+"px,"+(tr.top - r.top)+"px) scale("+sx+","+sy+")", borderRadius:(r.width/2)+"px "+(r.height/2)+"px", opacity:.9}],
        {duration:560, easing:EASE.sheet}); a.onfinish = function(){ g.remove(); }; }
    return res; };
  var r0 = stRender; stRender = function(){ var res = r0.apply(this, arguments), el = $("stPop");
    if(el && el.classList.contains("fx-stgone") && STED && !STED.busy){ el.classList.remove("fx-stgone"); STUP = null; stRingUp(false); } return res; };
  var c0 = stEdClose; stEdClose = function(){ var el = $("stPop"), up = !!STUP; STUP = null; var res = c0.apply(this, arguments);
    if(el) setTimeout(function(){ el.classList.remove("fx-stgone"); }, 600);
    if(up) setTimeout(function(){ var c = document.querySelector("#stRowBox .st-me .st-ring"); stRingUp(false); if(c && !reduceMotion){ fxLog("story-done"); c.animate([{transform:"scale(.9)"}, {transform:"scale(1)"}], {duration:420, easing:EASE.spring}); } }, 0);
    return res; };
  var w0 = stRowRender; stRowRender = function(){ var res = w0.apply(this, arguments); if(STUP) stRingUp(true); return res; };
  var s0 = stShow; stShow = function(){ var res = s0.apply(this, arguments), el = $("stV"), seq = STV && STV.seq, av = el && el.querySelector(".stv-av"), t0 = Date.now();
    if(!av || reduceMotion) return res;
    var chk = function(){ if(!STV || STV.seq!==seq || !av.isConnected){ av.classList.remove("fx-ld"); return; }
      var im = el.querySelector(".stv-img img:not(.stv-th)"); if(im && im.complete){ av.classList.remove("fx-ld"); return; }
      if(Date.now() - t0 > 140 && !av.classList.contains("fx-ld")){ av.classList.add("fx-ld"); fxLog("story-load"); }
      if(Date.now() - t0 < 20000) setTimeout(chk, 80); else av.classList.remove("fx-ld"); };
    setTimeout(chk, 0); return res; };
})();

/* ======================= Schritt 6c ======================= */

/* ---------- Reise öffnen (R2-2): die angetippte Reise-Kachel wächst zur Reiseseite (wie App Store), der Zurück-Pfeil lässt sie
   zur Kachel zurückschrumpfen. Zurückwischen bleibt wie gehabt (Seite folgt dem Finger). Ohne Kachel: von rechts wie bisher. ---------- */
var FXTAPEL = {el:null, t:0}, RSPT = null, FXGROW = {on:!/[?&]rptest\b/.test(location.search)};   // in den Klicktests aus (feste Wartezeiten), eigener Test schaltet ein
document.addEventListener("pointerdown", function(e){ FXTAPEL = {el:e.target && e.target.closest ? e.target.closest("[data-trip]") : null, t:Date.now()}; }, true);
function rspTileOf(id){ var e = FXTAPEL.el; if(!FXGROW.on || !e || Date.now() - FXTAPEL.t > 1200 || e.getAttribute("data-trip")!==id || !e.isConnected || e.closest("#rspView")) return null;
  var r = e.getBoundingClientRect(); return r.width >= 60 && r.height >= 40 && r.bottom > 0 && r.top < innerHeight ? {el:e, r:r} : null; }
function rspClipOf(r){ return "inset("+r.top+"px "+(innerWidth - r.right)+"px "+(innerHeight - r.bottom)+"px "+r.left+"px round 18px)"; }
// Nachgeschärft 09.12. (Zucken): früher clip-path (Rand) + transform (Inhalt). WebKit rechnet clip-path auf dem Hauptfaden, transform auf der
// Grafikkarte – ist der Hauptfaden beim Aufbau der Reiseseite beschäftigt, laufen Rand und Inhalt auseinander. Jetzt nur transform + opacity
// (wie der Zoom-Übergang von iOS 18): die Seite wächst aus der Kachel und blendet dabei ein; beim Zurück umgekehrt.
function rspGrow(el, r, back){ var k = r.width / Math.max(1, el.clientWidth), t0 = "translate("+r.left.toFixed(1)+"px,"+r.top.toFixed(1)+"px) scale("+k.toFixed(4)+")";
  var o = {duration:back ? 420 : 500, easing:EASE.sheet, fill:back ? "forwards" : "none"};
  el.style.transformOrigin = "0 0"; el.style.borderRadius = Math.round(18 / Math.max(.2, k))+"px";
  var a = el.animate(back ? [{transform:"none", opacity:1}, {opacity:1, offset:.6}, {transform:t0, opacity:0}] : [{transform:t0, opacity:0}, {opacity:1, offset:.35}, {transform:"none", opacity:1}], o);
  var end = function(){ el.style.borderRadius = ""; el.style.transformOrigin = ""; }; a.addEventListener("finish", end); a.addEventListener("cancel", end);
  return a; }
(function(){
  var o0 = rspOpen; rspOpen = function(id){ var T0 = reduceMotion ? null : rspTileOf(id), el = rspEl();
    if(T0){ el.getAnimations({subtree:true}).forEach(function(a){ a.cancel(); }); el.style.transition = "none"; el.style.transform = ""; }
    var res = o0.apply(this, arguments);
    if(T0 && RSP && RSP.id===id){ fxLog("tile-grow"); RSPT = {id:id, el:T0.el}; var a = rspGrow(el, T0.r, false); a.onfinish = a.oncancel = function(){ el.style.transition = ""; }; }
    else { RSPT = null; el.style.transition = ""; }
    return res; };
  var BK = 0; document.addEventListener("click", function(e){ if(e.target.closest && e.target.closest("#rspView [data-act=rspclose]")) BK = Date.now(); }, true);
  var c0 = rspClose; rspClose = function(now){ var el = $("rspView"), T0 = RSPT, back = !now && T0 && Date.now() - BK < 400 && !reduceMotion && el && !el.hidden;
    RSPT = null; var tile = back && T0.el.isConnected ? T0.el : back ? document.querySelector("[data-trip=\""+T0.id+"\"]:not(#rspView *)") : null, r = tile && tile.getBoundingClientRect();
    if(!(r && r.width >= 40 && r.bottom > 0 && r.top < innerHeight)) return c0.apply(this, arguments);
    fxLog("tile-shrink"); el.style.transition = "none"; el.style.transform = "none"; var res = c0.apply(this, arguments);
    rspGrow(el, r, true); setTimeout(function(){ el.getAnimations({subtree:true}).forEach(function(a){ a.cancel(); }); el.style.transform = ""; el.style.transition = ""; }, 560);
    return res; };
})();

/* ---------- Langes Drücken (R2-4): Element drückt kurz ein und hebt sich ~108 % mit Schatten, der Rest wird dunkler (keine Unschärfe),
   das Menü federt daneben auf. Greift für die Chat-Blase (Reaktionen) – die Kopie im Vordergrund hebt sich an. ---------- */
function fxLift(el){ if(!el || reduceMotion) return; fxLog("lift");
  el.style.transformOrigin = el.style.transformOrigin || "center";
  el.animate([{scale:"1", boxShadow:"0 0 0 rgba(0,0,0,0)"}, {scale:".96", offset:.25}, {scale:"1.08", boxShadow:"0 14px 36px rgba(0,0,0,.22)"}],
    {duration:380, easing:EASE.spring, fill:"forwards"}); }
(function(){ var a0 = chActOpen; chActOpen = function(el){ var res = a0.apply(this, arguments), m = chActM && chActM.a && chActM.a.querySelector(".cha-msg");
  // Mitte dort, wo die Nachricht nach dem Verschieben steht (dy): sonst vergrößert „scale“ auch die Verschiebung und die Blase rückt unter die Reaktionen (FALLEN 11)
  if(m){ m.style.transformOrigin = (el && el.classList.contains("me") ? "right" : "left")+" calc(50% + "+((chActM && chActM.dy) || 0).toFixed(1)+"px)"; fxLift(m); } return res; }; })();

/* ---------- Profil-Weltkarte (R3-5): beim ersten Zeigen erscheinen die Orte nacheinander in der Reihenfolge der Reisen (~1,5 s),
   die Zähler (Länder, Städte, Orte) rollen von 0 hoch. Die Karte zeigt Punkte statt Ländergrenzen → die Punkte färben sich nacheinander. ---------- */
var WMFX = {run:0, raf:0}, WMBASEF = {wml:["==", ["get", "v"], 1], wmlo:["==", ["get", "v"], 1], wmlp:["==", ["get", "v"], 0]};   // Grundfilter der Länder-Ebenen (09j)
function wmRank(){ var L = Object.keys(S.trips).filter(function(k){ return S.trips[k]; }).sort(function(a, b){ return String(S.trips[a].start || "9").localeCompare(String(S.trips[b].start || "9")); }), o = {};
  L.forEach(function(k, i){ o[k] = i + 1; }); return o; }
(function(){
  var g0 = wmGeo; wmGeo = function(list){ var r = g0.apply(this, arguments), R = wmRank(); r.features.forEach(function(f){ f.properties.i = R[f.properties.tid] || 0; }); return r; };
  var m0 = wmMount; wmMount = function(){ var fresh = !PFMAP; if(fresh && !reduceMotion) WMFX.run = 1; return m0.apply(this, arguments); };
  var f0 = wmFill; wmFill = function(){ var res = f0.apply(this, arguments), m = PFMAP; if(!WMFX.run || !m || !m.getLayer || !m.getLayer("wmv")) return res; WMFX.run = 0;
    var mx = 0; Object.keys(wmRank()).length && (mx = Object.keys(wmRank()).length); if(!mx) return res; fxLog("wm-seq");
    var L = ["wml", "wmlo", "wmlp", "wmc", "wmv", "wmz"].filter(function(l){ return m.getLayer(l); }), t0 = performance.now(), D = 1500;
    cancelAnimationFrame(WMFX.raf);
    (function step(now){ if(PFMAP!==m) return; var k = Math.min(1, (now - t0) / D), e = 1 - Math.pow(1 - k, 2), th = e * mx;
      L.forEach(function(l){ try { m.setFilter(l, k >= 1 ? (WMBASEF[l] || null) : ["all", WMBASEF[l] || true, ["any", ["has", "point_count"], ["<=", ["coalesce", ["get", "i"], 0], th]]]); } catch(x){} });
      if(k < 1) WMFX.raf = requestAnimationFrame(step); })(t0);
    return res; };
})();

/* ---------- Scrollkopf (R1-12, wie iOS mit Titelbild): Vollbildseiten bekommen erst beim Scrollen Glas im Kopf (.sc);
   Reiseseite: Titelbild zieht langsamer mit (Parallaxe), der große Titel tritt zurück und erscheint klein mittig im Glas-Kopf.
   Regel „fester Kopf wackelt nie“ bleibt: nur Farbe/Deckkraft im Kopf ändern sich, nichts verschiebt sich. ---------- */
var SCHK = {raf:0, el:null};
function schApply(el){ var y = el.scrollTop, sc = y > 4; if(el.classList.contains("sc")!==sc) el.classList.toggle("sc", sc);
  if(!el.classList.contains("rsp")) return; var hero = el.querySelector(".rsp-hero"); if(!hero) return; var H = hero.offsetHeight, top = el.querySelector(".rsp-top");
  var im = hero.querySelector(":scope > img, :scope > i"); if(im && !reduceMotion) im.style.transform = y > 0 && y < H ? "translate3d(0,"+(y * .45).toFixed(1)+"px,0)" : y >= H ? "translate3d(0,"+(H * .45).toFixed(1)+"px,0)" : "";
  var tt = hero.querySelector(".rsp-tt"); if(tt && !reduceMotion){ var k = Math.max(0, Math.min(1, y / Math.max(1, H * .6))); tt.style.opacity = (1 - k).toFixed(3); tt.style.transform = k ? "scale("+(1 - k * .08).toFixed(3)+")" : ""; tt.style.transformOrigin = "0 100%"; }
  var hd = y > H - 64 - (parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--sat")) || 0); if(el.classList.contains("hdr")!==hd){ el.classList.toggle("hdr", hd); if(hd) fxLog("hdr-glass"); }
  if(top && !top.hasAttribute("data-t")){ var b = hero.querySelector(".rsp-tt b"); if(b) top.setAttribute("data-t", b.textContent); } }
document.addEventListener("scroll", function(e){ var el = e.target; if(!el || !el.classList || !el.classList.contains("chi")) return; SCHK.el = el;
  if(!SCHK.raf) SCHK.raf = requestAnimationFrame(function(){ SCHK.raf = 0; if(SCHK.el) schApply(SCHK.el); }); }, true);
(function(){ var r0 = rspRender; rspRender = function(){ var res = r0.apply(this, arguments), el = $("rspView"); if(el && !el.hidden) schApply(el); return res; }; })();

/* ---------- Herunterziehen zum Aktualisieren (BEWEGUNG.md Block 6 Nr. 6; Ferdinand 09.12.2026: einheitlich in Chats, Entdecken,
   Mitteilungen – der alte Kreisel im Chat war „zu unflüssig“). Ein gemeinsamer iOS-Kreisel für alle Seiten.
   Ursachen beim alten Kreisel: Lage per style.top (Layout in jedem Bild), Zeichnen in jedem touchmove statt einmal je Bild, beim Loslassen
   glitt nur der Inhalt (Kreisel sprang/verschwand hart), neu gezeichneter Inhalt verlor während des Ladens seine Verschiebung (Sprung).
   Jetzt (Block 1 Nr. 5): Kreisel und Inhalt nur per transform, einmal je Bild (rAF), beim Loslassen beide mit derselben Apple-Kurve,
   Kreisel blendet mit dem Inhalt aus; wird der Inhalt während des Ladens neu gezeichnet, bekommt das neue Element sofort dieselbe Lage.
   ptrAdd({root(), on(), sc(), tgt(), refresh() → Promise, skip}) – neue Seiten hier anschließen. ---------- */
var PTR = {L:[], g:null, el:null, rs:null, n:-1, raf:0, TH:64, HOLD:54, MIN:600, DUR:420};
function ptrAdd(o){ PTR.L.push(o); }
function ptrInd(){ if(PTR.el && PTR.el.isConnected) return PTR.el; var old = document.getElementById("chPtr"); if(old) old.remove();
  var ind = document.createElement("div"); ind.id = "chPtr"; var sp = "";
  for(var k = 0; k < 8; k++) sp += "<rect x=\"11\" y=\"2\" width=\"2.4\" height=\"6.4\" rx=\"1.2\" transform=\"rotate("+(k*45)+" 12.2 12)\" style=\"--k:"+k+"\"/>";
  ind.innerHTML = "<svg viewBox=\"0 0 24.4 24\" aria-hidden=\"true\">"+sp+"</svg>"; document.body.appendChild(ind); PTR.el = ind; PTR.rs = ind.querySelectorAll("rect"); PTR.n = -1; return ind; }
// Weg des Fingers → Verschiebung des Inhalts (gebremst, ab der Schwelle stärker)
function ptrShift(d){ var T = PTR.TH; return d <= 0 ? 0 : Math.min(150, d < T ? d * .62 : T * .62 + (d - T) * .28); }
function ptrDraw(){ PTR.raf = 0; var g = PTR.g; if(!g) return; var ind = ptrInd(), t = g.o.tgt();
  if(t!==g.t){ if(g.t && g.t.isConnected){ g.t.style.transform = ""; g.t.style.transition = ""; } g.t = t; if(t) t.style.transition = ""; }   // neu gezeichneter Inhalt: sofort an dieselbe Lage, nicht von 0 hergleiten
  if(g.t) g.t.style.transform = g.off > .5 ? "translate3d(0,"+g.off.toFixed(1)+"px,0)" : "";
  var spin = g.spin, p = Math.min(1, g.prog), s = spin ? 1 : .6 + .4 * p;
  ind.style.transform = "translate3d(-50%,"+(g.top0 + Math.max(0, g.off / 2) - 14).toFixed(1)+"px,0) scale("+s.toFixed(3)+")";
  ind.style.opacity = g.hide ? "0" : spin ? "1" : Math.min(1, p * 1.4).toFixed(3);
  var n = spin ? 8 : Math.max(0, Math.min(8, Math.ceil(p * 8)));
  if(n!==PTR.n || spin!==PTR.sp){ PTR.n = n; PTR.sp = spin; Array.prototype.forEach.call(PTR.rs, function(r, i){ r.style.opacity = spin ? "" : i < n ? (.25 + .75 * (i + 1) / 8).toFixed(3) : "0"; }); }
  ind.classList.toggle("spin", !!spin);
  if(g.busy) PTR.raf = requestAnimationFrame(ptrDraw); }   // während des Ladens: neu gezeichneten Inhalt sofort an dieselbe Lage
function ptrPaint(){ if(!PTR.raf) PTR.raf = requestAnimationFrame(ptrDraw); }
// Loslassen/Ende: Inhalt und Kreisel gleiten gemeinsam (Apple-Kurve) an die Halte-Lage bzw. zurück
function ptrSettle(off, done){ var g = PTR.g; if(!g) return; var ind = ptrInd(), d = reduceMotion ? 0 : PTR.DUR;
  g.tr = d ? "transform "+d+"ms "+EASE.sheet : ""; if(g.t) g.t.style.transition = g.tr;
  ind.style.transition = d ? "transform "+d+"ms "+EASE.sheet+",opacity "+Math.round(d * .7)+"ms ease" : "";
  g.off = off; g.prog = off ? 1 : 0; g.spin = !!off; g.hide = !off; cancelAnimationFrame(PTR.raf); PTR.raf = 0; ptrDraw();
  clearTimeout(g.st); g.st = setTimeout(function(){ if(PTR.g!==g) return; g.tr = ""; if(g.t) g.t.style.transition = ""; ind.style.transition = ""; if(done) done(); }, d + 30); }
function ptrEnd(){ var g = PTR.g; if(!g) return; if(g.t && g.t.isConnected){ g.t.style.transform = ""; g.t.style.transition = ""; } PTR.g = null; }
(function(){
  var cur = null, y0 = 0, x0 = 0, d = 0, mode = 0;
  document.addEventListener("touchstart", function(e){ cur = null; mode = 0; if(PTR.g || e.touches.length!==1) return; var t = e.target;
    for(var i = 0; i < PTR.L.length; i++){ var o = PTR.L[i], r = o.root(); if(!r || !r.contains(t) || !o.on()) continue;
      if(o.skip && t.closest && t.closest(o.skip)) return; var sc = o.sc(); if(!sc || sc.scrollTop > 0) return; cur = o; break; }
    if(!cur) return; y0 = e.touches[0].clientY; x0 = e.touches[0].clientX; d = 0; }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ if(!cur || mode < 0) return; var tt = e.touches[0], dy = tt.clientY - y0, dx = tt.clientX - x0;
    // Entscheidung beim ersten Zug: senkrecht nach unten oben am Anfang = Ziehen (sofort, sonst beginnt iOS selbst zu federn); sonst nichts tun
    if(!mode){ if(!dx && !dy) return; if(dy <= 0 || Math.abs(dx) > dy || !cur.on() || cur.sc().scrollTop > 0){ mode = -1; return; }
      mode = 1; var t = cur.tgt(); if(!t){ mode = -1; return; } ptrInd();
      PTR.g = {o:cur, t:t, top0:t.getBoundingClientRect().top, off:0, prog:0, spin:false, hide:false, busy:false, tr:""}; t.style.transition = ""; PTR.el.style.transition = ""; y0 = tt.clientY; }
    var g = PTR.g; if(!g || g.busy) return; if(!cur.on()){ mode = -1; ptrSettle(0, ptrEnd); return; }
    d = tt.clientY - y0; if(e.cancelable) e.preventDefault();
    g.off = ptrShift(d); g.prog = d / PTR.TH; g.spin = d > PTR.TH; g.hide = false; ptrPaint(); }, {passive:false, capture:true});
  function end(cancel){ var o = cur; cur = null; if(mode!==1){ mode = 0; return; } mode = 0; var g = PTR.g; if(!g || g.busy) return;
    if(!cancel && d > PTR.TH){ g.busy = true; ptrSettle(PTR.HOLD); var t0 = Date.now(), fin = function(){ setTimeout(function(){ if(PTR.g!==g) return; g.busy = false;
        ptrSettle(0, function(){ ptrEnd(); if(o.after) o.after(); }); }, Math.max(0, PTR.MIN - (Date.now() - t0))); };
      var p = null; try { p = o.refresh(); } catch(err){} if(p && p.then) p.then(fin, fin); else fin(); }
    else ptrSettle(0, ptrEnd);
    d = 0; }
  document.addEventListener("touchend", function(){ end(false); }, true); document.addEventListener("touchcancel", function(){ end(true); }, true);
})();
// Chats (Übersicht und offener Chat) – wie bisher
ptrAdd({root:function(){ return $("chView"); }, on:function(){ return chPage && !chSwOn && !CHPV && !CHFD && !($("chPick") && !$("chPick").hidden); },
  sc:function(){ return chOpen ? $("chMsgs") : $("chView"); }, tgt:function(){ return chOpen ? $("chMsgs") : $("chView").querySelector(".pf"); },
  refresh:function(){ return chRefresh(); }, after:function(){ if(chPage && !chOpen) renderCh(); }, skip:".ch-comp,textarea,input,.ch-pick"});
// Entdecken: alles kommt ohnehin live (onSnapshot) – Ziehen holt nichts doppelt (keine zusätzlichen Lesekosten), zeigt nur den neuesten Stand
ptrAdd({root:function(){ return $("dcView"); }, on:function(){ return dcPage && !$("dcView").hidden; },
  sc:function(){ return $("dcFeed") || $("dcView"); }, tgt:function(){ return $("dcFeed") || $("dcView").firstElementChild; },
  refresh:function(){ try { dcLoad(); pubLoad(); } catch(e){} return null; }, after:function(){ if(dcPage) renderDc(); }, skip:"input,textarea,.fb-grip"});   // Fotos (.dc-ph) füllen die ganze Karte: Ziehen auch dort (seitlich wischen erkennt dx)
// Mitteilungen
ptrAdd({root:function(){ return $("ntView"); }, on:function(){ return ntPage && !$("ntView").hidden; },
  sc:function(){ return $("ntView"); }, tgt:function(){ return $("ntView").querySelector(".nt-page"); },
  refresh:function(){ try { ntSyncTrips(); } catch(e){} return null; }, after:function(){ if(ntPage) renderNt(); }, skip:"input,textarea"});
