/* ---------- Navigationsleiste unten (Ferdinand 08.12.2026, Variante 1 „Kleine Kapsel“) ----------
   Nur Telefon hoch (body.k2e): .top enthält dort nur noch die Leiste und sitzt unten als helle Glaskapsel über dem Home-Balken
   (Abstand Safe Area + 2 px, der unterste Rand bleibt frei für die iOS-Geste). Die Planungsleiste (.k2dock) liegt eine Reihe darüber.
   Ist ein Bereich von unten offen (Tagesplan, Ortskarte, Suche, Tag wählen, alle Bereiche aus WEG), wird die Kapsel klein (body.nbo)
   und der Bereich endet als Karte darüber: Abstand nbLift() = Safe Area + 58 px, seitlich 8 px Rand, Ecken 26 px.
   Bereiche, die bewusst den ganzen Bildschirm decken (Formulare wie Neue Reise), blenden die Leiste aus (body.nbh).
   Tastatur offen (body.kb), offenes Chat-Gespräch und Planer: keine Leiste (CSS).
   Oberkante für Knöpfe/Menüs ist dort nur noch die Statusleiste: topEdge() statt .top.getBoundingClientRect().bottom.
   NEUE Bereiche von unten: in WEG (15c-wegwischen.js) eintragen – dann enden sie automatisch über der Kapsel. */
var NB_ADD = 58, NB_COVER = "#tripPop,#askPop,#anPop,#rnPop";
// Bereiche, die vom Bildschirmrand hochfahren und dabei ÜBER die Leiste gleiten (Ferdinand 09.12.2026, Profil › Freunde): Leiste bleibt
// groß an ihrem Platz und liegt darunter (z-index), kein body.nbo/nbh. Neue solche Bereiche hier und im CSS (gleicher Selektor) eintragen.
var NB_OVER = "#acctPop.bupop:is([data-v=friends],[data-v=search])";
// Foto-/Story-Vollbilder (Ferdinand 09.12.2026): Leiste ganz weg, erst nach dem Schließen wieder da. Ist dabei ein Bereich von unten offen,
// lag die Kapsel (z-index 130 bei body.nbo) sonst über dem Foto. Neue Vollbild-Ansichten (über [hidden] direkt unter body) hier eintragen.
var NB_FULL = "#pvLayer,#chPhView,#trs,#stV,#hlSt";
// Seiten, auf denen die Leiste per CSS fehlt (Chat-Gespräch, Planer): dort docken Bereiche von unten ebenfalls ganz unten an (body.nbg). Neue hier eintragen.
var NB_GONE = "body:not(.chwide) #chView.conv,#plView,#stayPop.sh-on"; // Unterkunft: das Abdunkeln deckt die Kapsel ab → ganz unten andocken (11.12.2026)
// Bekannte Bereiche: Lage fest per CSS (app.css, gleicher Selektor) – gleich im ersten Bild richtig breit (Textfelder messen sonst falsch)
var NB_STATIC = "#card,#tripMenu,#layers,#laySub,#jpMenu,#srchPop.sh-on > .ag-card,#jPop.jpsh .jp-wrap,.sh-on > .ag-card,.bupop > .ag-card,#catPop > .dp-sh,#aiPop > .ai-chat,.pop > .pop-card:has(> .pop-head)";
// Fremdes Profil offen (liegt auch über dem Chat-Gespräch): dort ist die Leiste zu sehen
function pfoUp(){ var p = $("pfoView"); return !!(p && !p.hidden && p.classList.contains("on")); }
function nbOn(){ return document.body.classList.contains("k2e"); }
function safeTop(){ var p = $("stProbe"); if(!p){ p = document.createElement("div"); p.id = "stProbe"; p.style.cssText = "position:fixed;top:0;left:0;width:0;height:env(safe-area-inset-top,0px);visibility:hidden;pointer-events:none"; document.body.appendChild(p); } return p.offsetHeight || 0; }
// Oberkante der freien Fläche: unter der Leiste oben, auf dem Telefon hoch nur unter der Statusleiste
function topEdge(){ if(nbOn()) return safeTop(); var t = document.querySelector(".top"); return t ? t.getBoundingClientRect().bottom : 0; }
// Abstand eines offenen Bereichs von unten zum Bildschirmrand (Platz für die kleine Kapsel)
function nbLift(){ return nbOn() && !document.body.classList.contains("kb") ? safeBottom() + NB_ADD : 0; } // Tastatur offen: Leiste weg, Bereiche docken wie bisher unten an
// Tagesplan-Bereich: endet immer über der Kapsel (eingeklappt ganz abgeschnitten)
function sheetLift(){ return nbOn() ? safeBottom() + NB_ADD : 0; } // unabhängig von der Tastatur (sonst verrutscht der Bereich beim Tippen)
// Der Bereich fährt per translate; alles, was dabei unter seine Endkante (über der Kapsel) rutscht, wird abgeschnitten
/* Unterkante steht fest (Ferdinand 09.12.2026, Punkt 2): früher clip-path je Bild – WebKit rechnet clip-path auf dem Hauptfaden, transform auf dem
   Compositor, die Unterkante lief deshalb mit und sprang (BEWEGUNG.md Block 1 Nr. 5). Jetzt schneidet der feste Rahmen #sheetClip (overflow:hidden,
   Unterkante über der Kapsel) ab, der Bereich gleitet nur per transform darin. sheetClip bleibt als leere Hülle für alte Aufrufe. */
function sheetClip(){ if(sheet.style.clipPath) sheet.style.clipPath = ""; }
var NBU = {els:[], busy:false};
function nbVis(el){ if(!el || el.classList.contains("weg-out") || el.hidden || !el.isConnected || el.closest("[hidden]")) return false; var r = el.getBoundingClientRect(); return r.width > 0 && r.height > 0 && getComputedStyle(el).visibility!=="hidden"; }
function nbSync(){
  if(NBU.busy) return; NBU.busy = true;
  try {
    var b = document.body, on = nbOn(), open = false, cover = false, under = false, now = [];
    if(on){
      var page = [].some.call(document.querySelectorAll(".profview"), function(p){ return !p.hidden && !p.classList.contains("swb-gh"); });
      if(sheetState!=="min" && !page) open = true;
      if(nbVis($("card"))) open = true;
      if([].some.call(document.querySelectorAll(NB_FULL), function(el){ return !el.hidden; })) cover = true;
      WEG.forEach(function(w){ if(w.ok && !w.ok()) return;
        [].forEach.call(document.querySelectorAll(w.m), function(el){
          if(el.classList.contains("swb-gh") || !nbVis(el)) return;
          if(el.closest(NB_COVER)){ cover = true; return; }
          if(el.closest(NB_OVER)){ under = true; return; }
          open = true; if(el.matches(NB_STATIC)) return; // per CSS gesetzt
          now.push(el); }); });
    }
    NBU.els.forEach(function(el){ if(now.indexOf(el) < 0 && !el.classList.contains("weg-out")) el.classList.remove("nb-lf", "nb-lc"); });
    now.forEach(function(el){ if(el.classList.contains("nb-lf") || el.classList.contains("nb-lc")) return;
      var ps = getComputedStyle(el).position; el.classList.add(ps==="fixed" || ps==="absolute" ? "nb-lf" : "nb-lc"); });
    NBU.els = now;
    if(b.classList.contains("nbo")!==open) b.classList.toggle("nbo", open);
    if(b.classList.contains("nbh")!==cover) b.classList.toggle("nbh", cover);
    if(b.classList.contains("nbu")!==under) b.classList.toggle("nbu", under); // Leiste unter einem Bereich (NB_OVER): blendet aus, scheint nicht durchs Glas
    // Leiste gar nicht zu sehen (ausgeblendet unter NB_OVER, deckendes Formular, Vollbild, Chat-Gespräch, Planer): Bereiche von unten docken ganz
    // unten an, volle Breite, nur oben rund – kein leerer Streifen für die unsichtbare Kapsel (Ferdinand 11.12.2026, IMG_3430). Tastatur (kb) wie bisher.
    var gone = on && (cover || under || [].some.call(document.querySelectorAll(NB_GONE), function(el){ return !el.hidden && !el.closest("[hidden]") && !(el.id==="chView" && pfoUp()); }));
    if(b.classList.contains("nbg")!==gone) b.classList.toggle("nbg", gone);
    sbSync(); clearTimeout(NBU.sbT); NBU.sbT = setTimeout(sbSync, 480); // nach dem Einfahren eines Bereichs noch einmal prüfen
  } finally { NBU.busy = false; }
}
/* Glas-Unschärfe unter der Statusleiste (#sbMap) nur, solange dort wirklich die Karte zu sehen ist.
   Am iPhone schlug die Unschärfe sonst auf Seiten durch, die über der Karte liegen (Profil: Name und Profilbild unscharf, IMG_3345) –
   Seite, hoher Tagesplan-Bereich, Foto-Ansicht usw. schalten sie ab. Ohne Statusleiste über der Seite (Browser) passiert nichts. */
function sbSync(){
  var m = $("sbMap"); if(!m) return;
  var st = safeTop(), on = false;
  if(st > 0 && !document.body.classList.contains("profopen")){
    var e = document.elementFromPoint(Math.round(innerWidth / 2), Math.max(2, Math.round(st / 2)));
    on = !!(e && (e.id==="map" || (e.closest && e.closest("#map"))));
  }
  if(m.classList.contains("off")===on) m.classList.toggle("off", !on);
}
(function(){
  var q = 0;
  // sofort (vor dem Zeichnen) nachziehen, sonst blitzt ein neuer Bereich einen Moment am unteren Rand auf
  // #ov (Zeichnung über der Karte) und #gl (MapLibre) ändern sich beim Verschieben mit jedem Bild und enthalten nie einen Bereich: überspringen (31.12.2026)
  try { new MutationObserver(function(ms){
    for(var i = 0; i < ms.length; i++){ var t = ms[i].target; if(t.nodeType===1 && (t.id==="ov" || t.id==="gl" || t.id==="tabbar" || t.id==="tbPill" || (t.closest && t.closest("#tabbar")))) continue; nbSync(); return; }
  }).observe(document.body, {subtree:true, attributes:true, attributeFilter:["hidden", "class"], childList:true}); } catch(e){}
  window.addEventListener("resize", function(){ if(!q) q = requestAnimationFrame(function(){ q = 0; nbSync(); }); });
  var bar = $("tabbar");
  // Leiste antippen, während ein Bereich von unten offen ist: erst den Bereich schließen (er läge sonst über der neuen Seite)
  // Fremdes Profil liegt über den Seiten (z 69): Antippen der Leiste schließt es samt Chat-Info, sonst bliebe es über der neuen Seite
  bar.addEventListener("click", function(e){ if(e.target.closest(".tb") && pfoUp()){ pfoClose(true); if(typeof chiClose==="function") chiClose(true); } });
  bar.addEventListener("click", function(e){
    if(!nbOn() || !document.body.classList.contains("nbo") || !e.target.closest(".tb")) return;
    WEG.forEach(function(w){ if(w.ok && !w.ok()) return; [].forEach.call(document.querySelectorAll(w.m), function(el){ if(el.id==="card" || !nbVis(el) || el.closest(NB_COVER) || el.closest(NB_OVER)) return; try { w.close(el); } catch(_){} }); });
  }, true);
  // Beim Scrollen nach unten wird die Kapsel klein (body.nbsm, gleiche Größe wie bei offenem Bereich), beim Scrollen nach oben wieder groß
  // Fenster IN einer Seite (Ferdinand 09.12.2026, Punkt 6): Scrollen dort bewegt die Leiste nicht, nur ganze Seiten. Neue Fenster hier eintragen.
  var lastY = new WeakMap(), NB_WIN = "#kvPlan,#kvLine,#acctPop.bupop";
  document.addEventListener("scroll", function(e){
    var t = e.target===document ? document.scrollingElement : e.target; if(!t || t.nodeType!==1 || (t.closest && t.closest(NB_WIN))) return;
    var y = t.scrollTop, p = lastY.get(t) || 0; lastY.set(t, y); // erstes Ereignis: von 0 aus gerechnet (Ereignisse kommen je Bild nur einmal)
    if(!nbOn() || document.body.classList.contains("nbo")) return;
    var d = y - p; if(Math.abs(d) < 3) return;
    var sm = document.body.classList.contains("nbsm"), lim = t.scrollHeight - t.clientHeight - 2;
    if(d > 0 && y > 30 && !sm) document.body.classList.add("nbsm");
    else if(sm && (y <= 8 || (d < -3 && y < lim))) document.body.classList.remove("nbsm"); // am Ende federt iOS zurück – das ist kein Hochscrollen
  }, {capture:true, passive:true});
  bar.addEventListener("click", function(e){ if(e.target.closest(".tb")) document.body.classList.remove("nbsm"); }, true);
  // Inhalte hinter und unter der Kapsel sind nicht antippbar (erst, wenn sie darüber liegen). Gilt nur, wenn die Kapsel oben liegt
  // (nicht von einer Vollbild-Ebene verdeckt) – geprüft per elementFromPoint in ihrer Mitte.
  function nbBlocks(x, y){
    if(!nbOn()) return false; var b = document.body.classList;
    if(b.contains("kb") || b.contains("nbh")) return false;
    var r = bar.getBoundingClientRect(); if(!r.height || y < r.top - 2) return false;
    var hit = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2);
    return !!(hit && hit.closest(".top"));
  }
  NBU.blocks = nbBlocks;
  window.addEventListener("click", function(e){
    if(!e.isTrusted || (e.clientX===0 && e.clientY===0) || (e.target.closest && e.target.closest(".top"))) return;
    if(nbBlocks(e.clientX, e.clientY)){ e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }
  }, true);
  // Kapsel wird kleiner/größer (Übergang): Pille danach neu setzen
  bar.addEventListener("transitionend", function(e){ if(e.target===bar && typeof tbPillSync==="function") tbPillSync(); });
  // Schatten unter der Endkante des Tagesplan-Bereichs (der Bereich selbst ist abgeschnitten und kann keinen Schatten werfen)
  var ed = document.createElement("div"); ed.id = "nbEdge"; ed.setAttribute("aria-hidden", "true"); var shw = sheet.closest(".sheetclip") || sheet; shw.parentNode.insertBefore(ed, shw);
  nbSync();
})();

/* Leiste antippen (Ferdinand 09.12.2026, Punkt 4, Entwurf „Glaslinse wie iOS 26“): Beim Drücken bläht sich die Auswahl-Kapsel (#tbPill) zur
   Glaslinse auf und gleitet federnd unter den gedrückten Punkt; beim Loslassen schrumpft sie zurück. Ist der Punkt schon offen, pulst die Linse
   an Ort und Stelle. Nur transform/opacity (Regel 1 Nr. 5), nie transform auf .tabbar selbst (dort liegt scale(.8) für klein, Regel 6 Nr. 7).
   Keine Vibration (Regel 1 Nr. 9). */
(function(){
  var bar = $("tabbar"); if(!bar) return; var pid = null, offT = 0;
  var outT = 0;   // .tlout: Schrumpfen läuft wie das Aufblähen 0,6 s (Ferdinand 09.12.2026: „Alles doppelt so langsam“)
  function lensOff(){ clearTimeout(offT); offT = setTimeout(function(){ clearTimeout(outT); bar.classList.add("tlout"); bar.classList.remove("tlens"); if(typeof tbPillSync==="function") tbPillSync();
    outT = setTimeout(function(){ bar.classList.remove("tlout"); }, 650); }, 140); }
  bar.addEventListener("pointerdown", function(e){ if(e.button > 0 || reduceMotion) return; var b = e.target.closest && e.target.closest(".tb"), pill = $("tbPill");
    if(!b || !pill || !pill.classList.contains("ready")) return; pid = e.pointerId; clearTimeout(offT); clearTimeout(outT); bar.classList.remove("tlout");
    pill.style.width = b.offsetWidth+"px"; pill.style.setProperty("--x", b.offsetLeft+"px"); bar.classList.add("tlens"); });
  var up = function(e){ if(pid===null || e.pointerId!==pid) return; pid = null; lensOff(); };
  bar.addEventListener("pointerup", up); bar.addEventListener("pointercancel", up);
  bar.addEventListener("pointerleave", up);
})();
/* Erneutes Antippen eines offenen Punkts (Ferdinand 09.12.2026): zur Startansicht dieses Bereichs und nach oben scrollen.
   Karte: alles Offene schließen (Ortskarte, Tagesplan-Bereich, Suche, Menüs), der Kartenausschnitt bleibt stehen (Entscheidung „Alles zu, Karte bleibt“).
   Seiten: offene Menüs und den Filterbereich oben schließen, Profil zurück auf den ersten Reiter, dann nach oben (pageTop). */
function tbHome(v){
  closeMenus(); if(typeof fbClose==="function") fbClose(true);
  if(v==="map"){ if(sel) select(null); if(!$("srchPop").hidden) closeSearch(); if(!desktop.matches && sheetState!=="min") setSheet("min"); return; }
  if(v==="profView"){ if(typeof rspClose==="function" && RSP) rspClose(true); if(profTab!=="mine"){ profTab = "mine"; renderProfile(); } }
  pageTop(v); }
