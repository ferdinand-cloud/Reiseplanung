/* ---------- EFFEKTE (Ferdinand 09.12.2026, Antworten in effekte-wuensche / effekte-wuensche-2) ----------
   Grundgefühl: leicht federnd wie iOS. Bereiche von unten federn nie über die Unterkante (Apple-Kurve),
   Federn nur bei Größe (scale) – Pop-ups, Knöpfe. Alles aus bei „Bewegung reduzieren“ (nur Farbe bleibt). */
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
  var el = p.el, k = p.k; p.down = 1; FXP.last = {el:el, k:k.k, s:k.s};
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
  el.innerHTML = h; var n = 0;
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
