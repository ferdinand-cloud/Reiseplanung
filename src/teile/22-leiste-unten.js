/* ---------- Navigationsleiste unten (Ferdinand 08.12.2026, Variante 1 „Kleine Kapsel“) ----------
   Nur Telefon hoch (body.k2e): .top enthält dort nur noch die Leiste und sitzt unten als helle Glaskapsel über dem Home-Balken
   (Abstand Safe Area + 2 px, der unterste Rand bleibt frei für die iOS-Geste). Die Planungsleiste (.k2dock) liegt eine Reihe darüber.
   Ist ein Bereich von unten offen (Tagesplan, Ortskarte, Suche, Tag wählen, alle Bereiche aus WEG), wird die Kapsel klein (body.nbo)
   und der Bereich endet als Karte darüber: Abstand nbLift() = Safe Area + 58 px, seitlich 8 px Rand, Ecken 26 px.
   Bereiche, die bewusst den ganzen Bildschirm decken (Formulare wie Neue Reise), blenden die Leiste aus (body.nbh).
   Tastatur offen (body.kb), offenes Chat-Gespräch und Planer: keine Leiste (CSS).
   Oberkante für Knöpfe/Menüs ist dort nur noch die Statusleiste: topEdge() statt .top.getBoundingClientRect().bottom.
   NEUE Bereiche von unten: in WEG (15c-wegwischen.js) eintragen – dann enden sie automatisch über der Kapsel. */
var NB_ADD = 58, NB_COVER = "#tripPop,#askPop,#anPop";
// Bekannte Bereiche: Lage fest per CSS (app.css, gleicher Selektor) – gleich im ersten Bild richtig breit (Textfelder messen sonst falsch)
var NB_STATIC = "#card,#tripMenu,#layers,#laySub,#jpMenu,#srchPop.sh-on > .ag-card,#jPop.jpsh .jp-wrap,.sh-on > .ag-card,.bupop > .ag-card,#catPop > .dp-sh,#aiPop > .ai-chat,.pop > .pop-card:has(> .pop-head)";
function nbOn(){ return document.body.classList.contains("k2e"); }
function safeTop(){ var p = $("stProbe"); if(!p){ p = document.createElement("div"); p.id = "stProbe"; p.style.cssText = "position:fixed;top:0;left:0;width:0;height:env(safe-area-inset-top,0px);visibility:hidden;pointer-events:none"; document.body.appendChild(p); } return p.offsetHeight || 0; }
// Oberkante der freien Fläche: unter der Leiste oben, auf dem Telefon hoch nur unter der Statusleiste
function topEdge(){ if(nbOn()) return safeTop(); var t = document.querySelector(".top"); return t ? t.getBoundingClientRect().bottom : 0; }
// Abstand eines offenen Bereichs von unten zum Bildschirmrand (Platz für die kleine Kapsel)
function nbLift(){ return nbOn() && !document.body.classList.contains("kb") ? safeBottom() + NB_ADD : 0; } // Tastatur offen: Leiste weg, Bereiche docken wie bisher unten an
// Tagesplan-Bereich: endet immer über der Kapsel (eingeklappt ganz abgeschnitten)
function sheetLift(){ return nbOn() ? safeBottom() + NB_ADD : 0; } // unabhängig von der Tastatur (sonst verrutscht der Bereich beim Tippen)
// Der Bereich fährt per translate; alles, was dabei unter seine Endkante (über der Kapsel) rutscht, wird abgeschnitten
function sheetClip(off){ sheet.style.clipPath = nbOn() ? "inset(-40px 0 "+Math.max(0, Math.round(off))+"px 0 round 0 0 26px 26px)" : ""; }
var NBU = {els:[], busy:false};
function nbVis(el){ if(!el || el.hidden || !el.isConnected || el.closest("[hidden]")) return false; var r = el.getBoundingClientRect(); return r.width > 0 && r.height > 0 && getComputedStyle(el).visibility!=="hidden"; }
function nbSync(){
  if(NBU.busy) return; NBU.busy = true;
  try {
    var b = document.body, on = nbOn(), open = false, cover = false, now = [];
    if(on){
      var page = [].some.call(document.querySelectorAll(".profview"), function(p){ return !p.hidden && !p.classList.contains("swb-gh"); });
      if(sheetState!=="min" && !page) open = true;
      if(nbVis($("card"))) open = true;
      WEG.forEach(function(w){ if(w.ok && !w.ok()) return;
        [].forEach.call(document.querySelectorAll(w.m), function(el){
          if(el.classList.contains("swb-gh") || !nbVis(el)) return;
          if(el.closest(NB_COVER)){ cover = true; return; }
          open = true; if(el.matches(NB_STATIC)) return; // per CSS gesetzt
          now.push(el); }); });
    }
    NBU.els.forEach(function(el){ if(now.indexOf(el) < 0) el.classList.remove("nb-lf", "nb-lc"); });
    now.forEach(function(el){ if(el.classList.contains("nb-lf") || el.classList.contains("nb-lc")) return;
      var ps = getComputedStyle(el).position; el.classList.add(ps==="fixed" || ps==="absolute" ? "nb-lf" : "nb-lc"); });
    NBU.els = now;
    if(b.classList.contains("nbo")!==open) b.classList.toggle("nbo", open);
    if(b.classList.contains("nbh")!==cover) b.classList.toggle("nbh", cover);
  } finally { NBU.busy = false; }
}
(function(){
  var q = 0;
  // sofort (vor dem Zeichnen) nachziehen, sonst blitzt ein neuer Bereich einen Moment am unteren Rand auf
  try { new MutationObserver(function(ms){
    for(var i = 0; i < ms.length; i++){ var t = ms[i].target; if(t.nodeType===1 && (t.id==="tabbar" || t.id==="tbPill" || (t.closest && t.closest("#tabbar")))) continue; nbSync(); return; }
  }).observe(document.body, {subtree:true, attributes:true, attributeFilter:["hidden", "class"], childList:true}); } catch(e){}
  window.addEventListener("resize", function(){ if(!q) q = requestAnimationFrame(function(){ q = 0; nbSync(); }); });
  var bar = $("tabbar");
  // Leiste antippen, während ein Bereich von unten offen ist: erst den Bereich schließen (er läge sonst über der neuen Seite)
  bar.addEventListener("click", function(e){
    if(!nbOn() || !document.body.classList.contains("nbo") || !e.target.closest(".tb")) return;
    WEG.forEach(function(w){ if(w.ok && !w.ok()) return; [].forEach.call(document.querySelectorAll(w.m), function(el){ if(el.id==="card" || !nbVis(el) || el.closest(NB_COVER)) return; try { w.close(el); } catch(_){} }); });
  }, true);
  // Kapsel wird kleiner/größer (Übergang): Pille danach neu setzen
  bar.addEventListener("transitionend", function(e){ if(e.target===bar && typeof tbPillSync==="function") tbPillSync(); });
  // Schatten unter der Endkante des Tagesplan-Bereichs (der Bereich selbst ist abgeschnitten und kann keinen Schatten werfen)
  var ed = document.createElement("div"); ed.id = "nbEdge"; ed.setAttribute("aria-hidden", "true"); sheet.parentNode.insertBefore(ed, sheet);
  nbSync();
})();
