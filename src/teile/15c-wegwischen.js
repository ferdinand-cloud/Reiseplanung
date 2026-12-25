/* REGEL (Ferdinand 07.12.2026): Jedes Menü/jeder Bereich, der von unten aufgeht, lässt sich nach unten wegwischen.
   Der Bereich folgt dem Finger; ab einer Schwelle (gut ein Drittel der Höhe, höchstens 140 px) oder bei schnellem Wischen
   fährt er mit der Einheitsgeschwindigkeit UPV (1050 px/s, wie beim Einfahren) nach unten weg und schließt, sonst federt er zurück.
   - Innen scrollbare Inhalte: nur wegwischen, wenn sie oben am Anfang stehen (sonst scrollt der Inhalt wie gewohnt).
   - Nicht an Reglern, Textfeldern mit Fokus, Sortier-Griffen; nicht im untersten Randstreifen (Home-Leiste, keine Gesten am Rand).
   - Mit der Maus (Laptop) nur am Griff/Kopf (oberste 44 px).
   NEUE Bereiche von unten: hier in WEG eintragen (Selektor des bewegten Elements + Schließen). Test „Regel: Menüs von unten …“. */
function wegAct(el, act){ var b = el.querySelector("[data-act=\""+act+"\"]"), tmp = null;
  if(!b){ tmp = b = document.createElement("button"); b.type = "button"; b.hidden = true; b.setAttribute("data-act", act); el.appendChild(b); }
  b.click(); if(tmp && tmp.parentNode) tmp.remove(); }
// Wegfahren nach dem Wischen: Tempo = Fingertempo (mindestens 1,6 px/ms), 0,12–0,3 s; Kurve startet mit dem Fingertempo und bremst nur leicht
function wegOutDur(rest, v){ if(reduceMotion) return 0; return Math.max(.12, Math.min(.3, rest / Math.max(1.6, v || 0) / 1000)); }
function wegOutEase(rest, v, dur){ var k = rest > 0 ? Math.max(0, v || 0) * dur * 1000 / rest : 0; return "cubic-bezier(.25,"+Math.min(1, Math.max(.25, .25 * k)).toFixed(3)+",.6,1)"; }
var WEG = [
  {m:"#tripMenu", ok:function(){ return k2(); }, close:function(){ closeMenus(); }},
  {m:"#laySub", ok:function(){ return k2(); }, close:function(){ lfClose(); }},
  {m:"#layers", ok:function(){ return k2(); }, close:function(){ closeMenus(); }},
  {m:"#jpMenu.lm-sheet", close:function(){ closeJpMore(); }, dim:function(){ return $("lmScrim"); }},
  // Kartenansicht V1: Suche wie Gemerkt/Plan mit zwei Höhen (Ferdinand 08.12.2026 23:37) – halbhoch ⇄ hoch (kv-hi) per Ziehen, von halbhoch nach unten schließt
  {m:"#srchPop.sh-on > .ag-card", close:function(){ closeSearch(); }, mini:function(el){ return kvSrMini(el); }, isMini:function(el){ return kv() && !el.parentNode.classList.contains("kv-hi"); }, setMini:function(el, on){ var sp = el.parentNode; if(on){ sp.classList.add("kv-nt"); requestAnimationFrame(function(){ requestAnimationFrame(function(){ sp.classList.remove("kv-nt"); }); }); } sp.classList.toggle("kv-hi", !on); if(on && document.activeElement && el.contains(document.activeElement)) document.activeElement.blur(); kvLoop(); }},
  {m:"#jPop.jpsh .jp-wrap", close:function(){ closeJPop(); }},
  {m:"#tripPop.sh-on > .ag-card", close:function(el){ wegAct(el, "tcancel"); }},
  {m:"#plhPop.sh-on > .ag-card", close:function(){ slotClose(); }},
  {m:"#stArPop.sh-on > .ag-card", close:function(){ stArClose(); }},
  {m:"#hlPop.sh-on > .ag-card", close:function(){ hlClose(); }},
  {m:"#shPop.bupop > .ag-card", close:function(){ shClose(); }},
  {m:"#acctPop.bupop > .ag-card", close:function(el){ wegAct(el, "acctclose"); }},
  {m:"#askPop.sh-on > .ag-card", close:function(){ askClose(); }},
  {m:"#anPop.sh-on > .ag-card", close:function(){ anClose(); }},
  {m:"#rnPop.sh-on > .ag-card", close:function(){ rnClose(); }},
  {m:"#stayPop.sh-on > .ag-card", close:function(){ stayClose(); }},
  {m:"#catPop > .dp-sh", close:function(){ closeCatPop(); }},
  {m:"#cfPop > .cfc", close:function(el){ var b = el.querySelector(".cf-no"); if(b) b.click(); }},   // Rückfrage (Entwurf C, 11.12.): Wegwischen = Abbrechen
  {m:"#aiPop > .ai-chat", close:function(){ var a = $("aiPop"); if(a && !a.hidden) a.click(); }},   // Klick auf die Fläche selbst schließt die KI
  {m:"#ncPop2 > .nc-card, #ncPop3 > .nc-card", close:function(){ ncCloseAll(); }},   // Neuer Chat: Seiten von rechts – Wegwischen schließt alles (19.12.2026)
  {m:".pop > .pop-card:has(> .pop-head)", close:function(el){ var x = el.querySelector(".pop-head .x"); if(x) x.click(); else closeCatPop(); }},
  {m:"#card", ok:function(){ return !desktop.matches; }, close:function(el){ wegAct(el, "close"); }, mini:cardMiniH, isMini:function(el){ return el.classList.contains("cmini"); }, setMini:cardMini}
];
/* Ortskarte: zweite, kleine Stufe (Ferdinand 08.12.2026, IMG_3325). Öffnet immer groß; Herunterziehen rastet zuerst so ein, dass nur
   Kopf (Name, Kategorie), Tag/Reise und die Knopfleiste sichtbar bleiben → oben mehr Karte zum Ansehen und Bewegen.
   Weiteres Ziehen schließt; nach oben wischen oder Kopf/Griff antippen macht sie wieder groß. Gilt für alle Karten in #card
   (Orte, Fotospots, Hotels, Orte der Karte …); ohne Knopfleiste endet die kleine Stufe nach dem Kopf. */
function cardMiniH(el){ var end = el.querySelector(":scope > .ctiles") || el.querySelector(":scope > .ch") || el.querySelector(":scope > h3 + p") || el.querySelector(":scope > h3");
  if(!end) return 0; var r0 = el.getBoundingClientRect(), mh = Math.ceil(end.getBoundingClientRect().bottom - r0.top + (parseFloat(getComputedStyle(el).paddingBottom) || 14));
  return mh > 0 && mh < el.offsetHeight - 70 ? mh : 0; }
/* Kartenknöpfe (#ctrl) folgen der Ortskarte beim Ziehen/Einrasten (Ferdinand 08.12.2026, IMG_3326) – nur, wenn sie über der Karte sitzen */
function ctrlFollow(el, dy, tr){ var c = $("ctrl"); if(!c || !el || el.id!=="card") return;
  if(dy===null){ c._drag = 0; c.style.removeProperty("transform"); c.style.removeProperty("transition"); return; }
  c._drag = 1; c.style.setProperty("transition", (tr || "none")+", opacity .2s ease"); c.style.transform = "translateY("+Math.max(0, dy).toFixed(1)+"px)"; }
function cardMini(el, on){ el.classList.toggle("cmini", !!on);
  if(on){ el.dataset.msel = String(sel); el.style.setProperty("--cmh", cardMiniH(el)+"px"); el.scrollTop = 0; }
  else { delete el.dataset.msel; el.style.removeProperty("--cmh"); }
  placeFloating(); if(!on && sel && typeof P==="function" && P(sel)) revealPoint(P(sel)); }
// Kleine Stufe nachführen: neuer Ort → wieder groß; gleicher Ort neu gezeichnet (Bewertung …) → Höhe neu messen
function cardMiniSync(){ var el = $("card"); if(!el || !el.classList.contains("cmini")) return;
  if(el.hidden || !sel || el.dataset.msel!==String(sel) || desktop.matches){ el.classList.remove("cmini"); delete el.dataset.msel; el.style.removeProperty("--cmh"); return; }
  el.classList.remove("cmini"); var mh = cardMiniH(el); if(mh){ el.style.setProperty("--cmh", mh+"px"); el.classList.add("cmini"); } }
document.addEventListener("click", function(e){ var el = $("card"); if(!el || !el.classList.contains("cmini") || !el.contains(e.target)) return;
  if(e.target.closest("button,a,label,input,select,textarea,[data-act]")) return; cardMini(el, false); }, false);
function kbAway(el){ var a = document.activeElement; if(a && el && el.contains(a) && typeof isTypeField==="function" && isTypeField(a)) a.blur(); }
(function(){
  var G = null, NOCLICK = 0, LASTT = 0;
  function spec(t){ if(!t || !t.closest) return null;
    for(var i = 0; i < WEG.length; i++){ var w = WEG[i], el = t.closest(w.m); if(!el || el.hidden || (w.ok && !w.ok())) continue;
      // nur, solange der Bereich wirklich unten anliegt (nicht bei offener Tastatur, nicht als schwebende Karte am Laptop)
      // Kartenansicht: die Suche endet auch bei offener Tastatur über der Leiste (fester Abstand sheetLift) – auch dann ziehbar (Ferdinand 09.12.2026, IMG_3386)
      var r = el.getBoundingClientRect(); if(r.height < 40 || (Math.abs(r.bottom - window.innerHeight) > 6 && Math.abs(r.bottom - (window.innerHeight - nbLift())) > 6 && !(document.body.classList.contains("kvcap") && Math.abs(r.bottom - (window.innerHeight - sheetLift())) <= 6))) return null;
      return {w:w, el:el}; }
    return null; }
  function scrolled(t, el){ for(var n = t; n && n.nodeType===1; n = n.parentElement){
      if(n.scrollTop > 0 && n.scrollHeight > n.clientHeight + 1){ var oy = getComputedStyle(n).overflowY; if(oy==="auto" || oy==="scroll") return true; }
      if(n===el) break; }
    return false; }
  function blocked(t){ if(t.closest("textarea,select,[contenteditable=true],input[type=range],.grip,.tf-grip,[data-nowisch]")) return true;
    return t===document.activeElement && /^(INPUT)$/.test(t.tagName); }
  function begin(t, x, y, mouse){
    if(G || y > window.innerHeight - 24) return;
    var s = spec(t); if(!s || blocked(t)) return;
    if(mouse && y - s.el.getBoundingClientRect().top > 44 && !t.closest(".tm-grip,.sh-grip,.sh-head")) return;
    G = {s:s, el:s.el, x0:x, y0:y, dy:0, on:mouse ? 1 : 0, sc:scrolled(t, s.el), t:t, pts:[[performance.now(), y]], mouse:mouse}; }
  // Ziehen beginnt: Tastatur geht gleichzeitig mit weg (Ferdinand 09.12.2026 – „Tastaturen müssen immer gleichmäßig mit weggehen“)
  function take(){ var el = G.el; G.on = 1; kbAway(el);
    try { el.getAnimations().forEach(function(a){ a.cancel(); }); } catch(e){}   // Einfahr-Animation (fill) würde transform überdecken
    el.style.setProperty("transition", "none", "important"); el.style.setProperty("will-change", "transform");
    G.h = el.offsetHeight || el.getBoundingClientRect().height; G.dim = G.s.w.dim && G.s.w.dim(); }
  function ogTry(dx, dy, y, upMini){
    var ogUp = dy < 0 && G.el.id==="card" && !upMini && -dy > Math.abs(dx) * 1.2 && ogCan(), ogDn = dy > 0 && dy > Math.abs(dx) * 1.2 && G.el.classList.contains("jp-wrap") && !G.sc && !scrolled(G.t, G.el) && ogBackCan();
    if(!(ogUp || ogDn) || !ogStart(ogUp ? 0 : 1)) return false;
    G.og = ogUp ? 0 : 1; G.on = 1; G.y0 = y; kbAway(G.el); return true; }
  function move(x, y, ev){
    if(!G) return; var dx = x - G.x0, dy = y - G.y0;
    if(G.on===0){
      // iOS (Ferdinand 12.12.2026, IMG_3458): schon den ersten kleinen Zug nach unten abfangen, solange der Inhalt oben steht – sonst beginnt
      // Safari das Überscrollen/Federn, und alle weiteren touchmove sind nicht mehr abbrechbar (die Geste gehört dann dem Inhalt)
      if(ev && ev.cancelable && dy > 0 && dy >= Math.abs(dx) && !G.sc && !scrolled(G.t, G.el)) ev.preventDefault();
      if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return;
      var upMini = dy < 0 && G.s.w.isMini && G.s.w.isMini(G.el) && -dy > Math.abs(dx) * 1.2;
      // Ortskarte Mittel → Groß (nach oben ziehen) und Groß → Mittel (nach unten, Inhalt oben am Anfang): fingergeführter Übergang (15d-ortskarte-gross.js)
      if(ogTry(dx, dy, y, upMini)){}
      else if(!upMini && (dy <= 0 || Math.abs(dx) * 1.2 > dy || G.sc || scrolled(G.t, G.el))){ G = null; return; }
      else take(); }
    if(G.og!==undefined){ if(ev && ev.cancelable) ev.preventDefault(); ogMove(G.og - (y - G.y0) / ogDist()); var tn = performance.now(); G.pts.push([tn, y]); while(G.pts.length > 2 && tn - G.pts[0][0] > 100) G.pts.shift(); return; }
    if(G.on===1 && !G.h && G.og===undefined){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; if(!ogTry(dx, dy, y, G.s.w.isMini && G.s.w.isMini(G.el))) take(); }
    if(ev && ev.cancelable) ev.preventDefault();
    G.dy = dy > 0 ? dy : dy / 6; // nach oben nur leicht nachgeben
    G.el.style.setProperty("transform", "translateY("+G.dy.toFixed(1)+"px)", "important");
    ctrlFollow(G.el, G.dy);
    if(G.dim) G.dim.style.opacity = String(Math.max(0, 1 - G.dy / G.h));
    var now = performance.now(); G.pts.push([now, y]); while(G.pts.length > 2 && now - G.pts[0][0] > 100) G.pts.shift(); }
  function clear(el, dim){ if(el.classList.contains("weg-out")){ el.classList.remove("weg-out"); if(typeof nbSync==="function") nbSync(); } ["transform", "transition", "will-change"].forEach(function(p){ el.style.removeProperty(p); }); if(dim) dim.style.opacity = ""; ctrlFollow(el, null); }
  function end(){
    if(!G) return; var g = G; G = null;
    if(g.og!==undefined){ NOCLICK = Date.now() + 400; var oa = g.pts[0], ob = g.pts[g.pts.length - 1]; ogEnd(ob[0] > oa[0] && performance.now() - ob[0] < 90 ? (ob[1] - oa[1]) / (ob[0] - oa[0]) : 0); return; }   // Finger stand zuletzt still → kein Schwung
    if(g.on!==1 || !g.h) return;
    if(Math.abs(g.dy) > 6) NOCLICK = Date.now() + 400;
    var a = g.pts[0], b = g.pts[g.pts.length - 1], v = b[0] > a[0] ? (b[1] - a[1]) / (b[0] - a[0]) : 0; // px/ms, + = nach unten
    var el = g.el, dim = g.dim, w = g.s.w;
    // REGEL Wisch-Schwelle (R6-4): halber Weg oder Schwung (wischGo). Mit kleiner Stufe rastet schon ein kürzerer Zug dort ein (nächste Stufe).
    var shut = wischGo(g.dy, g.h, v) || (v > -.1 && w.mini && !(w.isMini && w.isMini(el)) && g.dy > Math.min(140, g.h * .35));
    // kleine Stufe: aus „klein“ nach oben → wieder groß; aus „groß“ nach unten → erst klein (weites Ziehen über die kleine Stufe hinaus schließt)
    if(w.isMini && w.isMini(el) && (g.dy < -24 || (v < -.3 && g.dy < -6))){
      clear(el, dim); ctrlFollow(el, 0); w.setMini(el, false); var hf = el.offsetHeight, off = Math.max(0, hf - g.h);
      if(!off || reduceMotion){ ctrlFollow(el, null); return; }
      el.style.setProperty("transition", "none", "important"); el.style.setProperty("transform", "translateY("+off+"px)", "important"); el.offsetHeight;
      ctrlFollow(el, off); $("ctrl").offsetHeight;
      var du = fxFling(off, -v), tr = "transform "+du.toFixed(3)+"s "+fxEase(off, -v);   // Einrasten mit Schwung (R6-9)
      el.style.setProperty("transition", tr, "important"); el.style.setProperty("transform", "translateY(0px)", "important"); ctrlFollow(el, 0, tr);
      setTimeout(function(){ if(!G || G.el!==el) clear(el, dim); }, du * 1000 + 80); return; }
    var mh = shut && w.mini && !(w.isMini && w.isMini(el)) ? w.mini(el) : 0;
    if(mh && g.dy < g.h - mh + Math.min(120, mh * .6)){
      var off2 = g.h - mh, d2 = fxFling(off2 - g.dy, v), dn2 = false;
      var fin2 = function(){ if(dn2) return; dn2 = true; w.setMini(el, true); clear(el, dim); };
      if(!d2){ fin2(); return; }
      var e2 = fxEase(off2 - g.dy, v);
      el.style.setProperty("transition", "transform "+d2.toFixed(3)+"s "+e2, "important");
      el.style.setProperty("transform", "translateY("+off2+"px)", "important"); ctrlFollow(el, off2, "transform "+d2.toFixed(3)+"s "+e2);
      el.addEventListener("transitionend", function te2(e){ if(e.target===el){ el.removeEventListener("transitionend", te2); fin2(); } });
      setTimeout(fin2, d2 * 1000 + 80); return; }
    if(shut){
      // Wegfahren (Ferdinand 10.12.2026, „hakelig, stoppt unten“): KEINE Feder – die Fahrt behält den Fingerschwung und ist zügig draußen
      // (höchstens 0,3 s, ohne Auslauf an der Unterkante); die Leiste kommt schon beim Loslassen (weg-out zählt in nbSync als zu), wie beim ×
      // ganz aus dem Bild (bis unter den Bildschirmrand, nicht nur um die eigene Höhe – sonst parkt ein Streifen hinter der Leiste, bis die Karte zu ist)
      var outY = Math.max(g.h + 12, Math.ceil(window.innerHeight - (el.getBoundingClientRect().top - g.dy)) + 12);
      var rest = Math.max(0, outY - g.dy), dur = wegOutDur(rest, v);
      el.classList.add("weg-out"); if(typeof nbSync==="function") nbSync();
      var done = false, fin = function(){ if(done) return; done = true;
        try { g.s.w.close(el); } catch(e){}
        // Schließen kann kurz verzögert sein (Tipp-Schutz in 19-start-rueckblick.js baut bis 380 ms nach dem Abheben nichts neu auf, z. B. Ortskarte
        // nach schnellem Wisch): unten draußen warten, bis sie wirklich zu ist – erst wenn sie dann noch offen ist, zurückfedern
        // (Ferdinand 09.12.2026: „springt erst wieder nach oben und schließt sich danach“)
        var still = function(){ return el.isConnected && !el.hidden && el.getClientRects().length && !el.closest("[hidden]"); }, t0 = Date.now();
        (function wait(){ if(!still()){ clear(el, dim); return; } if(Date.now() - t0 < 700){ setTimeout(wait, 40); return; }
          el.style.setProperty("transition", "transform "+upDur()+"s "+upEase(0), "important"); el.style.setProperty("transform", "translateY(0px)", "important"); if(dim) dim.style.opacity = "";
          ctrlFollow(el, 0, "transform "+upDur()+"s "+upEase(0)); setTimeout(function(){ clear(el, dim); }, upDur() * 1000 + 20); })(); };
      if(!dur){ fin(); return; }
      var e3 = wegOutEase(rest, v, dur);
      el.style.setProperty("transition", "transform "+dur.toFixed(3)+"s "+e3, "important");
      el.style.setProperty("transform", "translateY("+outY+"px)", "important"); ctrlFollow(el, outY, "transform "+dur.toFixed(3)+"s "+e3);
      if(dim){ dim.style.transition = "opacity "+dur.toFixed(3)+"s linear"; dim.style.opacity = "0"; }
      el.addEventListener("transitionend", function te(e){ if(e.target===el){ el.removeEventListener("transitionend", te); fin(); } });
      setTimeout(fin, dur * 1000 + 80);
    } else {
      el.style.setProperty("transition", "transform "+upDur()+"s "+upEase(0), "important"); el.style.setProperty("transform", "translateY(0px)", "important"); ctrlFollow(el, 0, "transform "+upDur()+"s "+upEase(0));
      if(dim){ dim.style.transition = "opacity .3s"; dim.style.opacity = ""; }
      setTimeout(function(){ if(!G || G.el!==el) clear(el, dim); }, upDur() * 1000 + 20);
    }
  }
  document.addEventListener("touchstart", function(e){ if(e.touches.length!==1){ G = null; return; } var p = e.touches[0]; begin(e.target, p.clientX, p.clientY, false); }, {capture:true, passive:true});
  document.addEventListener("touchmove", function(e){ if(!G) return; if(e.touches.length!==1){ G = null; return; } var p = e.touches[0]; move(p.clientX, p.clientY, e); }, {capture:true, passive:false});
  document.addEventListener("touchend", end, {capture:true, passive:true});
  document.addEventListener("touchcancel", end, {capture:true, passive:true});
  document.addEventListener("mousedown", function(e){ if(e.button!==0 || Date.now() - LASTT < 800) return; begin(e.target, e.clientX, e.clientY, true); }, true);
  document.addEventListener("touchstart", function(){ LASTT = Date.now(); }, {capture:true, passive:true});
  document.addEventListener("mousemove", function(e){ if(G && G.mouse) move(e.clientX, e.clientY, e); }, true);
  document.addEventListener("mouseup", function(){ if(G && G.mouse) end(); }, true);
  document.addEventListener("click", function(e){ if(e.isTrusted && Date.now() < NOCLICK){ NOCLICK = 0; e.stopPropagation(); e.preventDefault(); } }, true);
})();
/* REGEL (Ferdinand 08.12.2026): Die Hauptaktion eines Bereichs (Fertig, Sichern, Weiter, Hinzufügen …) steht als blauer Knopf
   unten über die volle Breite, das × allein oben rechts. shHead liefert die Aktion als .sh-foot direkt hinter dem Kopf;
   hier wandert sie ans Ende desselben Bereichs (bleibt im selben Formular → Absenden geht weiter) und klebt dort unten. */
function footPlace(){ var L = document.querySelectorAll(".sh-foot"); for(var i = 0; i < L.length; i++){ var f = L[i], n = f.nextElementSibling;
  if(n && !n.classList.contains("sh-foot") && f.parentNode) f.parentNode.appendChild(f);
  // Klasse statt „:has(> .sh-foot) > *“ (app.css): ein * hinter :has() ließ den Browser bei JEDER Änderung alle Elemente der Seite neu gestalten
  var k = f.parentNode; if(k && k.classList && !k.classList.contains("shf")) k.classList.add("shf"); } }
new MutationObserver(footPlace).observe(document.documentElement, {childList:true, subtree:true});
/* Kopf nahtlos (08.12.2026, Entwurf A): erst beim Scrollen bekommt der Kopf weiches Glas (.hd-scr) */
document.addEventListener("scroll", function(e){
  var t = e.target; if(!t || !t.classList || !t.matches) return;
  if(!t.matches(".pop > .pop-card, .sh-on > .ag-card.sh-card, .bupop > .ag-card, #laySub, #body")) return; // #laySub: zweiter Bereich im Karten-Menü; #body: erste Zeile von Gemerkt/Plan neben dem × (Entwurf A, 08.12.)
  var on = t.scrollTop > 4; if(on !== t.classList.contains("hd-scr")) t.classList.toggle("hd-scr", on);
}, true);
