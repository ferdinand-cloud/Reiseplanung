/* ---------- Kartenansicht Aufbau 2E „Eine Leiste, ein Zweck“ (Ferdinand 07.12.2026) ----------
   Nur Telefon hoch (body.k2e, = kein Breitbild/quer): oben nur die Leiste, keine Reise-/Tag-Kapsel und keine Tagesleiste mehr.
   Rechts unten nur Werkzeugknopf (#layersBtn öffnet das Glas-Menü mit Kartenart, 3D, Tagesroute, Privatsphäre, ÖPNV & Bezirke) und Standort;
   Kompass nur bei gedrehter/gekippter Karte. Unten: KI rund · Leiste „Tagebuch“ (zeigt Reise · Tag nur als Info, öffnet nur den Bereich) · + rund.
   Im geöffneten Bereich oben Felder Reise ⌄ (Reiseauswahl) und Tag ⌄ (Pop-up „Tag wählen“) und ×, darunter die runden Knöpfe (dayKbs). */
function k2(){ return document.body.classList.contains("k2e"); }
function k2DayLbl(D){ var dd = parseD(D.key); return D.wd+", "+dd.getUTCDate()+". "+MON[dd.getUTCMonth()].slice(0,3); }
function k2TripName(){
  var zs = zsOn(), zt = zs && Z(zs);
  return zs===BRW ? "Welt" : zt ? zt.name : noTrip() ? "Reise wählen" : T().name;
}
/* Kopf im geöffneten Bereich, Entwurf B „Reisefeld wie in der Liste“ (Ferdinand 07.12.2026 22:24):
   Zeile 1: graues Reisefeld (Titelbild rund, Name, Status · Zeitraum, ⌄) – antippen = Reise-Menü – und ×.
   Zeile 2: Tag als graue Kapsel (Pop-up „Tag wählen“), rechts Stift (nur Ansicht) und ⋯. Darunter (dayKbs) Umschalter + Vorschläge, in der Ansicht nichts. */
function k2TripThumb(){
  var zs = zsOn(), nm = k2TripName();
  if(zs || noTrip()) return "<span class=\"k2th\" style=\"--cc:var(--muted)\">"+(zs===BRW ? ic("roam") : ic("trip"))+"</span>";
  var cov = typeof tripCover==="function" ? tripCover(S.cur) : null;
  return "<span class=\"k2th\" style=\"--cc:"+tripColor(S.cur)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(nm))+"</i>")+"</span>";
}
function k2Head(){
  var el = $("k2h"); if(!el) return;
  var zs = zsOn(), d = !zs && !noTrip() ? dayByKey(cur) : null, all = d && allOn();
  // Eine Zeile (Ferdinand 08.12.2026): Reise ⌄ · Tag ⌄ · × – spart eine ganze Zeile; kein ⋯ mehr (Platzhalter bei „Ort hinzufügen“, Rückblick im Pop-up „Tag wählen“)
  var h = "<div class=\"k2r1 k2one\"><button type=\"button\" class=\"k2f k2trip\" id=\"k2trip\" data-act=\"k2trip\" aria-haspopup=\"true\" aria-expanded=\""+!$("tripMenu").hidden+"\" aria-label=\"Reise: "+esc(k2TripName())+" – wechseln\">"+
    k2TripThumb()+"<span class=\"k2tn\"><b>"+(!zs && isViewerOf(S.cur) ? "<i class=\"tb-obs\" title=\"Beobachtete Reise\">"+ic("eye")+"</i>" : "")+esc(k2TripName())+"</b></span>"+CHEV+"</button>";
  if(all) h += "<button type=\"button\" class=\"k2f k2day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"k2b ab\" style=\"--dc:"+allDc()+"\"></span><b>Alle Tage</b>"+CHEV+"</button>";
  else if(d) h += "<button type=\"button\" class=\"k2f k2day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\""+esc(d.title)+" – Tag wechseln\"><span class=\"k2b"+yel(d)+"\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span><b>"+esc(k2DayLbl(d))+"</b>"+CHEV+"</button>";
  if(!zs && !noTrip()) h += edToggle("k2m k2pen"); // Wechsel Ansicht/Bearbeiten nur noch hier (Ferdinand 08.12.): Stift in der Ansicht, Auge beim Bearbeiten
  h += "<button type=\"button\" class=\"k2x\" data-act=\"k2close\" aria-label=\"Schließen\" title=\"Schließen\">"+(kv() ? SHX : "×")+"</button></div>";
  // Vergleich mit dem zuletzt geschriebenen HTML (nicht innerHTML): das Titelbild bekommt src nachträglich, sonst würde jeder Aufruf neu schreiben und laden
  if(el._k2h!==h || !el.firstChild){ el._k2h = h; el.innerHTML = h; fillPhotos(el); }
}
/* Leiste unten (eingeklappt): Titel Tagebuch, darunter Reise · Tag nur zur Info; die ganze Leiste öffnet den Bereich */
var K2NOTE = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M14 3.5H7A2.5 2.5 0 0 0 4.5 6v12A2.5 2.5 0 0 0 7 20.5h10a2.5 2.5 0 0 0 2.5-2.5V9z\"/><path d=\"M14 3.5V9h5.5M8.5 13h7M8.5 16.5h5\"/></svg>";
var K2UP = "<svg class=\"k2up\" viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 10l4-4 4 4\"/></svg>";
function k2Bar(){
  var b = $("sheetOpen"); if(!b) return;
  // Vorschlag 1 (Ferdinand 08.12.2026): die Leiste ist jetzt das Element Suche · Wunschliste · Tagebuch (24-karte-v1.js); #sheetOpen = Tagebuch-Knopf
  if(KVBOOK && b.innerHTML!==KVBOOK) b.innerHTML = KVBOOK;
  if(typeof kvRender==="function") kvRender();
}
/* kein angeschnittener Text: passt Reise + Tag nicht in die Leiste, bleibt nur der Tag stehen */
function k2Fit(){ var s = $("sheetOpen") && $("sheetOpen").querySelector("small"); if(!s || !s.querySelector(".k2b")) return; s.classList.remove("nonm"); var n = s.querySelector(".k2s-n"); if(n && n.scrollWidth > n.clientWidth + 1) s.classList.add("nonm"); }
/* Werkzeuge im Glas-Menü der Kartenebenen (oberhalb von ÖPNV & Bezirke) */
function k2Tools(pitch){
  var el = $("lTools"); if(!el) return;
  var p3 = pitch!=null ? pitch > 1 : !!(map && map.getPitch() > 1), gh = $("ghostBtn"), d = dayByKey(cur) && !zsOn();
  // eine Zeile mit runden Knöpfen, Text darunter (Ferdinand 07.12.); Schalter = blau gefüllt, wenn an
  var kb = function(act, ico, lbl, on){ return "<button type=\"button\" class=\"lt-k\" data-act=\""+act+"\""+(on==null ? "" : " role=\"switch\" aria-checked=\""+on+"\" aria-label=\""+lbl+" "+(on ? "an" : "aus")+"\"")+"><span class=\"lt-c\">"+ico+"</span><span class=\"lt-t\">"+lbl+"</span></button>"; };
  // 3D-Ansicht mit kleinem Schloss am Knopf (Ferdinand 08.12.2026): gesperrt = Knopf blass, Schloss blau und zu
  var lk = v3dLock, b3 = kb("k23d", "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M9 4 3.5 6v14L9 18l6 2 5.5-2V4L15 6 9 4z\"/><path d=\"M9 4v14M15 6v14\"/></svg>", "3D-Ansicht", lk ? false : p3);
  if(lk) b3 = b3.replace("class=\"lt-k\"", "class=\"lt-k lt-off\" aria-disabled=\"true\"");
  var ks = ["<div class=\"lt-w\">"+b3+"<button type=\"button\" class=\"lt-s lt-lk"+(lk ? " on" : "")+"\" data-act=\"k23dlock\" aria-pressed=\""+lk+"\" aria-label=\""+(lk ? "3D gesperrt – tippen zum Entsperren" : "3D sperren")+"\"><svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"3.5\" y=\"7\" width=\"9\" height=\"6.5\" rx=\"1.6\""+(lk ? " fill=\"currentColor\"" : "")+"/><path d=\""+(lk ? "M5.5 7V5a2.5 2.5 0 0 1 5 0v2" : "M5.5 7V5a2.5 2.5 0 0 1 4.9-.7")+"\"/></svg></button></div>"];
  if(d) ks.push(kb("k2fit", "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"6\"/><circle cx=\"10\" cy=\"10\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M10 1v3M10 16v3M1 10h3M16 10h3\"/></svg>", "Tagesroute"));
  if(gh && !gh.hidden) ks.push(kb("k2ghost", "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 17.5V9a5 5 0 0 1 10 0v8.5l-1.7-1.3-1.6 1.3-1.7-1.3-1.7 1.3-1.6-1.3z\"/><circle cx=\"8\" cy=\"9\" r=\".9\" fill=\"currentColor\"/><circle cx=\"12\" cy=\"9\" r=\".9\" fill=\"currentColor\"/></svg>", "Privatsphäre", ghostOn()));
  if(typeof frlToolBtn==="function") ks.push(frlToolBtn()); // Freunde auf der Karte (Ferdinand 08.12.2026): Schalter + ⌄ für den Bereich
  el.innerHTML = ks.join("");
  k2LayKbs();
}
/* „Auf der Karte“ als runde Knöpfe (Ferdinand 07.12., Entwurf B): jeder Knopf schaltet die bisherige Ebene (Kästchen bleiben unsichtbar die Quelle), ⌄ am Knopf öffnet deren Auswahl */
var K2LK = [
  ["lTr", "tr", "ÖPNV", "<rect x=\"6\" y=\"3.5\" width=\"12\" height=\"14\" rx=\"3\"/><path d=\"M6 11h12M9 21l1.5-3.5M15 21l-1.5-3.5\"/><circle cx=\"9.5\" cy=\"14.3\" r=\".6\" fill=\"currentColor\"/><circle cx=\"14.5\" cy=\"14.3\" r=\".6\" fill=\"currentColor\"/>"],
  ["lWish", "wish", "Gemerkt", "<path d=\"M8 3.5h8a2 2 0 0 1 2 2v13.6a1 1 0 0 1-1.6.8L12 16.2l-4.4 3.7a1 1 0 0 1-1.6-.8V5.5a2 2 0 0 1 2-2z\"/>"],
  ["lVis", "", "Besucht &amp; Fotospots", "<path d=\"M20 6 9 17l-5-5\"/>"],
  ["lAllP", "", "Alle Orte der Reise", "<circle cx=\"12\" cy=\"10\" r=\"3\"/><path d=\"M12 21s-7-6.1-7-11a7 7 0 0 1 14 0c0 4.9-7 11-7 11z\"/>"],
  ["lPoi", "poi", "Cafés, Lokale &amp; Sehenswertes", "<path d=\"M5 3.5v7a2 2 0 0 0 2 2h0a2 2 0 0 0 2-2v-7M7 12.5V21M16.5 21V3.5c-2 0-3.5 2.5-3.5 6s1.5 4 3.5 4\"/>"],
  ["lNb", "", "Bezirke", "<path d=\"M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2z\"/><path d=\"M9 4v14M15 6v14\" stroke-dasharray=\"2 2\"/>"]];
function k2LayKbs(){
  var el = $("lKbs"); if(!el || !k2()) return;
  var h = K2LK.map(function(k){ var inp = $(k[0]); if(!inp) return ""; var lab = inp.closest("label"); if(lab && lab.hidden) return "";
    var on = inp.checked || inp.indeterminate, sub = k[1]==="tr" ? true : k[1]==="wish" ? on && !isRO() : k[1]==="poi" ? on : false;
    var exp = !!k[1] && LF.k===k[1], n = k[1]==="tr" && $("lTrN") ? $("lTrN").textContent.trim() : "";
    return "<div class=\"lyk"+(sub && exp ? " sub" : "")+"\"><button type=\"button\" class=\"lyk-b\" data-act=\"k2lk\" data-in=\""+k[0]+"\" aria-pressed=\""+on+"\"><span class=\"lyk-c\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+k[3]+"</svg></span><span class=\"lyk-t\">"+k[2]+"</span>"+(n ? "<small>"+esc(n)+"</small>" : "")+"</button>"+
      (sub ? "<button type=\"button\" class=\"lyk-s"+(exp ? " open" : "")+"\" data-act=\"k2lsub\" data-k=\""+k[1]+"\" aria-expanded=\""+exp+"\" aria-label=\""+(k[1]==="tr" ? "Verkehrsmittel auswählen" : "Kategorien filtern")+"\"><svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 6l4 4 4-4\"/></svg></button>" : "")+"</div>"; }).join("");
  if(el.innerHTML!==h) el.innerHTML = h;
}
/* gedrehte oder gekippte Karte: Kompass zeigen */
function k2Rot(){ if(!map) return; var r = Math.abs(map.getBearing()) > 1 || map.getPitch() > 1; if(document.body.classList.contains("k2rot")!==r) document.body.classList.toggle("k2rot", r); }
/* Lage der schwebenden Teile im Aufbau 2E (aus placeFloating) */
function k2Place(){
  if(!k2()) return;
  k2Fit(); if(map && typeof globePad==="function") globePad(map.getZoom());
  var sv = sheetVisible(), H = window.innerHeight, c = $("ctrl");
  if(document.body.classList.contains("navon")) c.style.bottom = ""; // Navigation: Knöpfe bleiben oben unter den Hinweisen (navPlace)
  else { // Ortskarte offen (Telefon): Knöpfe sitzen über ihr – groß wie klein – statt hinter ihr (Ferdinand 08.12.2026, IMG_3326)
    var cd = $("card"), cv = !desktop.matches && cd && !cd.hidden && cd.getClientRects().length, cb = cv ? Math.max(0, H - cardTopPx()) : 0;
    // Ort-Detailansicht (Bereich von unten über der Leiste): Knöpfe ebenso darüber, ohne Platz ausgeblendet (Ferdinand 08.12.2026, IMG_3327)
    var jw = !desktop.matches && document.querySelector("#jPop.jpsh:not([hidden]) .jp-wrap"), jb = jw ? nbLift() + jw.offsetHeight : 0; cb = Math.max(cb, jb);
    // Kartenansicht V1: Suche wie Gemerkt/Plan – Kartenknöpfe stehen über dem Bereich statt dahinter (Ferdinand 08.12.2026, Entwurf A)
    var sq = kv() && !KVSR && $("srchPop"), sc = sq && !sq.hidden && sq.querySelector(".ag-card"); if(sc){ var sr = sc.getBoundingClientRect(); if(sr.height) jb = Math.max(jb, Math.round(H - sr.top)); cb = Math.max(cb, jb); }
    var nb = Math.round(Math.max(sv, cb) + 10), ob = parseFloat(c.style.bottom) || 0;
    // Bereich ganz hoch (sheetfull): Knöpfe blenden per CSS aus – an ihrer Stelle, statt erst nach oben zu springen und dort auszublenden (Zucken, 09.12.)
    var fullHide = document.body.classList.contains("sheetfull") && !matchMedia("(min-width:900px), (orientation:landscape) and (max-height:500px)").matches;
    if(fullHide && ob) nb = ob;
    c.style.top = "auto"; c.style.bottom = nb+"px";
    // nur wenn sich die Ortskarte geändert hat (Öffnen, Schließen, kleine Stufe): Knöpfe gleiten mit, sonst sofort (Bereich ziehen)
    var ck = (cv ? "c"+cd.offsetHeight : "-")+(jw ? "j"+jw.offsetHeight : ""); if(ob && ob!==nb && !reduceMotion && !c._drag && typeof kvRideOn==="function" && kvRideOn()) kvRideAnim(c, nb - ob);   // fährt mit dem Bereich (Punkt 1, 09.12.)
    else if(c._ck!==undefined && c._ck!==ck && ob && ob!==nb && !reduceMotion && !c._drag){ try { c.animate([{transform:"translateY("+(nb - ob)+"px)"}, {transform:"none"}], {duration:260, easing:"cubic-bezier(.2,.8,.2,1)"}); } catch(e){} }
    c._ck = ck;
    // Bereich fast ganz offen: kein Platz über ihm → Kartenknöpfe ausblenden statt unter die Leiste oben zu rutschen
    var tb0 = topEdge(), ch = c.offsetHeight, hide = H - Math.max(sv, jb) - 10 - ch < tb0 + 8;
    if((c.style.visibility==="hidden")!==hide) c.style.visibility = hide ? "hidden" : ""; }
  // Werkzeug-Menü ist ein Bereich von unten (Ferdinand 07.12.): Lage nur per CSS, keine Werte am Knopf; Abdunklung solange offen
  var topB = topEdge(), L = $("layers"); if(L.style.top || L.style.bottom || L.style.right || L.style.maxHeight){ L.style.top = L.style.bottom = L.style.right = L.style.maxHeight = ""; }
  if(document.body.classList.contains("k2lay")===L.hidden) document.body.classList.toggle("k2lay", !L.hidden);
  var tm = $("tripMenu"), pop = !tm.hidden; // Reiseauswahl als Pop-up in der Mitte (Ferdinand 07.12.: alles sichtbar, nichts abgeschnitten)
  if(document.body.classList.contains("k2tm")!==pop) document.body.classList.toggle("k2tm", pop);
  // Entwurf C1 (Ferdinand 07.12.): Reise-Menü als Bereich von unten in fester Höhe – Kopf (Reisefeld + Umschalter) steht immer an derselben Stelle, nur der Inhalt darunter wechselt
  if(pop){ tm.style.left = ""; tm.style.right = ""; tm.style.width = ""; tm.style.bottom = ""; tm.style.maxHeight = ""; tm.style.top = Math.round(topB + 34)+"px"; }
  if(typeof kvPlace==="function") kvPlace();

}
function k2TripMenu(btn){
  var open = $("tripMenu").hidden; closeMenus();
  if(!open) return;
  if(!btn.closest("#sheet")) setSheet("mid");
  $("tripMenu").hidden = false; $("tripBtn").setAttribute("aria-expanded", true); btn.setAttribute("aria-expanded", true); placeFloating();
}
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("[data-act^=k2]"); if(!t) return;
  if(LF.k && e.isTrusted && t.closest("#layers")){ e.stopPropagation(); e.preventDefault(); lfClose(); return; } // Filter-Bereich offen: Tipp aufs Karten-Menü dahinter schließt nur ihn
  var a = t.getAttribute("data-act");
  if(a==="k2trip"){ e.stopPropagation(); k2TripMenu(t); }
  else if(a==="k2close"){ e.stopPropagation(); closeMenus(); setSheet("min"); }
  else if(a==="k23dlock"){ e.stopPropagation(); v3dLockSet(!v3dLock); k2Tools(0); }
  else if(a==="k23d"){ e.stopPropagation(); var to3 = !(map && map.getPitch() > 1); v3dToggle(); k2Tools(to3 ? 50 : 0); }
  else if(a==="k2fit"){ e.stopPropagation(); closeMenus(); fitDay(); }
  else if(a==="k2lclose"){ e.stopPropagation(); closeMenus(); }
  else if(a==="k2lk"){ e.stopPropagation(); var li = $(t.getAttribute("data-in")); if(li) li.click(); k2LayKbs(); setTimeout(k2LayKbs, 60); }
  else if(a==="k2lsub"){ e.stopPropagation(); var lk = t.getAttribute("data-k"); if(LF.k===lk) lfClose(); else lfOpen(lk); }
  else if(a==="k2ghost"){ e.stopPropagation(); setGhost(!ghostOn()); k2Tools(); }
  else if(a==="k2frl"){ e.stopPropagation(); if(!frlOn()) lfOpen("frl"); else { frlSave({show:!frlShow()}); } k2Tools(); }   // teilt man noch nicht, sieht man niemanden → gleich die Einstellungen
  else if(a==="k2frlsub"){ e.stopPropagation(); if(LF.k==="frl") lfClose(); else lfOpen("frl"); k2Tools(); }
}, true);
/* Filter als zweiter Bereich von unten (Ferdinand 08.12.2026): ⌄ an ÖPNV, Wünsche oder Cafés öffnet #laySub über dem Karten-Menü.
   Die bisherigen Auswahlen (#lTrGrp, #wishCats, #poiCats) samt ihrer Logik werden dafür hineinverschoben und beim Schließen zurückgelegt.
   Linien eines Verkehrsmittels: zweite Seite im selben Bereich (data-pg), ‹ führt zurück zur Liste. */
var LF = {k:null, pg:null, home:{}};
var LFBACK = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 3.5 5.5 8l4.5 4.5\"/></svg>";
var LFID = {tr:"lTrGrp", wish:"wishCats", poi:"poiCats"}, LFTTL = {tr:"ÖPNV", wish:"Gemerkt", poi:"Cafés, Lokale & Sehenswertes", frl:"Freunde auf der Karte"}, LFH = {tr:"Verkehrsmittel", wish:"Kategorien", poi:"Kategorien", frl:""};
function lfRender(k){ if(k==="tr"){ trOpen0 = true; trSync(); } else { lcatOpen[k] = true; if(k==="poi") renderPoiCats(); else renderWishCats(); } }
function lfHead(){
  var x = document.querySelector("#laySub .ls-x"), pg = LF.pg;
  $("lsT").textContent = pg ? pg.t : LFTTL[LF.k] || ""; $("lsH").textContent = LFH[LF.k] || "";
  // Freunde (frl): ‹ links, × bleibt rechts (Regel 08.12.); die älteren Filter tauschen × gegen ‹
  var own = LF.k==="frl", bk = document.querySelector("#laySub .ls-bk"); if(bk) bk.hidden = !(own && pg);
  x.setAttribute("data-act", own ? "lsclose" : "lsback");
  x.innerHTML = pg && !own ? LFBACK : "×"; x.setAttribute("aria-label", pg && !own ? "Zurück" : "Schließen"); x.title = pg && !own ? "Zurück" : "Schließen";
  if(pg) $("laySub").setAttribute("data-pg", pg.k); else $("laySub").removeAttribute("data-pg");
}
function lfOpen(k){
  if(k==="frl"){ if(LF.k) lfClose(true); var L0 = $("layers"), lh0 = L0.getBoundingClientRect().height; if(lh0) L0.style.height = lh0+"px";
    if(FRL.noRules) frlStart(); // Regeln inzwischen veröffentlicht? erneut versuchen
    LF.k = k; LF.pg = null; $("lsB").innerHTML = ""; $("lsB")._frl = ""; frlUi(); $("laySub").hidden = false; document.body.classList.add("k2sub"); $("laySub").scrollTop = 0; k2LayKbs(); return; }
  if(!LFID[k]) return; if(LF.k) lfClose(true);
  var el = $(LFID[k]); if(!el) return;
  if(!LF.home[k]){ LF.home[k] = document.createComment("laySub:"+k); el.parentNode.insertBefore(LF.home[k], el); }
  var L = $("layers"), lh = L.getBoundingClientRect().height; if(lh) L.style.height = lh+"px"; // Karten-Menü behält Lage und Höhe, solange der Bereich offen ist (Ferdinand 08.12.)
  LF.k = k; LF.pg = null; $("lsB").appendChild(el); lfRender(k); lfHead();
  $("laySub").hidden = false; document.body.classList.add("k2sub"); $("laySub").scrollTop = 0; k2LayKbs();
}
function lfLinesOff(){ lnOpen.sub = lnOpen.bus = false; for(var m in dOpen) dOpen[m] = false; }
function lfPage(kind, key){
  lfLinesOff();
  if(kind==="ln"){ lnOpen[key] = true; renderLineMenus(); } else { dOpen[key] = true; if(key==="bus") destNeed("bus"); destUi(); }
  LF.pg = {kind:kind, key:key, k:(kind==="ln" ? "" : "d-")+key, t:kind==="ln" ? (key==="sub" ? "U-Bahn" : "Buslinien") : DMNAME[key] || key};
  lfHead(); $("laySub").scrollTop = 0;
}
function lfBack(){
  if(!LF.pg){ lfClose(); return; }
  if(LF.pg.kind==="frl"){ LF.pg = null; $("lsB")._frl = ""; frlUi(); $("laySub").scrollTop = 0; return; }
  var kind = LF.pg.kind; LF.pg = null; lfLinesOff(); if(kind==="ln") renderLineMenus(); else destUi(); lfHead();
}
function lfClose(keep){
  if(!LF.k) return; var k = LF.k, el = $(LFID[k]), h = LF.home[k];
  if(k==="frl"){ LF.k = null; LF.pg = null; $("lsB").innerHTML = ""; $("lsB")._frl = ""; if(!keep){ $("laySub").hidden = true; document.body.classList.remove("k2sub"); $("layers").style.height = ""; } lfHead(); k2LayKbs(); if(!$("layers").hidden) k2Tools(); return; }
  if(LF.pg){ var kind = LF.pg.kind; LF.pg = null; lfLinesOff(); if(kind==="ln") renderLineMenus(); else destUi(); }
  if(el && h && h.parentNode) h.parentNode.insertBefore(el, h.nextSibling);
  LF.k = null; if(k==="tr"){ trOpen0 = false; trSync(); } else { lcatOpen[k] = false; if(k==="poi") renderPoiCats(); else renderWishCats(); }
  if(!keep){ $("laySub").hidden = true; document.body.classList.remove("k2sub"); $("layers").style.height = ""; } lfHead(); k2LayKbs();
}
// Linien-Pfeil im Bereich: zweite Seite statt Aufklappen darunter; Tipp auf das Karten-Menü dahinter schließt nur den Bereich
$("laySub").addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("[data-act=lnfold],[data-act=dfold],[data-act=lsback],[data-act=lsclose]"); if(!t) return;
  e.stopPropagation(); e.preventDefault();
  var a = t.getAttribute("data-act");
  if(a==="lsclose") lfClose(); else if(a==="lsback") lfBack(); else if(a==="lnfold") lfPage("ln", t.getAttribute("data-k")); else lfPage("d", t.getAttribute("data-m"));
}, true);
$("layers").addEventListener("click", function(e){ if(!LF.k || !e.isTrusted) return; e.stopPropagation(); e.preventDefault(); lfClose(); }, true);
$("body").addEventListener("scroll", function(){ var st = k2() && this.scrollTop > 2; if(document.body.classList.contains("k2stuck")!==st) document.body.classList.toggle("k2stuck", st); }, {passive:true});
if(k2() && sheetState==="peek") setSheet("min"); // Start: Karte oben frei, unten nur die Leiste
k2Head(); k2Bar();

/* Systemgeste am unteren Rand (BEWEGUNG.md Block 9 Nr. 16, Ferdinand 11.12.2026): Wischt man vom Home-Balken nach oben (Multitasking/Home),
   meldet iOS den Anfang der Bewegung noch an die Seite (touchstart + einige touchmove), erst danach übernimmt das System (touchcancel).
   Eine Webseite kann diese Geste nicht zurückstellen (kein preferredScreenEdgesDeferringSystemGestures, preventDefault hält sie nicht auf).
   MapLibre schob die Karte dabei mit. Darum: Berührungen, die in der Zone des Home-Balkens (Sicherheitsrand unten, mindestens 20 px –
   bei iPhones mit Home-Taste öffnet dort das Kontrollzentrum) auf einer Karte beginnen, erreichen keine Karte – bis alle Finger weg sind.
   Knöpfe dort bleiben antippbar (Klicks laufen weiter). Gilt für jede MapLibre-Karte (Hauptkarte, Profil, Chat). */
var RANDU = {h:0, on:false};
function randUntenH(){ if(!RANDU.h){ var m = saMeasure(), sv = saSaved(); RANDU.h = Math.max(20, m.b || 0, (sv && sv.b) || 0); } return RANDU.h; }
window.addEventListener("resize", function(){ RANDU.h = 0; });
(function(){
  document.addEventListener("touchstart", function(e){ if(RANDU.on){ e.stopPropagation(); return; }
    if(e.touches.length!==1) return; var t = e.touches[0], tg = e.target;
    if(t.clientY < innerHeight - randUntenH() || !tg || !tg.closest || !tg.closest(".maplibregl-map") || tg.closest("button,a,[data-act],[role=button],input,textarea")) return;
    RANDU.on = true; e.stopPropagation(); }, {capture:true, passive:true});
  document.addEventListener("touchmove", function(e){ if(RANDU.on) e.stopPropagation(); }, {capture:true, passive:true});
  function end(e){ if(!RANDU.on) return; e.stopPropagation(); if(!e.touches || !e.touches.length) RANDU.on = false; }
  document.addEventListener("touchend", end, {capture:true, passive:true});
  document.addEventListener("touchcancel", end, {capture:true, passive:true});
})();
