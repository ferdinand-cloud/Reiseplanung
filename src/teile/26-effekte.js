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
