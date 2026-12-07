/* ---------- Kartenansicht Aufbau 2E „Eine Leiste, ein Zweck“ (Ferdinand 07.12.2026) ----------
   Nur Telefon hoch (body.k2e, = kein Breitbild/quer): oben nur die Leiste, keine Reise-/Tag-Kapsel und keine Tagesleiste mehr.
   Rechts unten nur Werkzeugknopf (#layersBtn öffnet das Glas-Menü mit Kartenart, 3D, Tagesroute, Privatsphäre, ÖPNV & Bezirke) und Standort;
   Kompass nur bei gedrehter/gekippter Karte. Unten: KI rund · Leiste „Tagebuch“ (zeigt Reise · Tag nur als Info, öffnet nur den Bereich) · + rund.
   Im geöffneten Bereich oben Felder Reise ⌄ (Reiseauswahl) und Tag ⌄ (Pop-up „Tag wählen“) und ×, darunter die runden Knöpfe (dayKbs). */
function k2(){ return document.body.classList.contains("k2e"); }
function k2DayLbl(D){ var dd = parseD(D.key); return D.wd+", "+dd.getUTCDate()+". "+MON[dd.getUTCMonth()].slice(0,3); }
function k2TripName(){
  var zs = zsOn(), zt = zs && Z(zs);
  return zs===BRW ? "Stöbern" : zt ? zt.name : noTrip() ? "Reise wählen" : T().name;
}
/* Kopf im geöffneten Bereich: Reise ⌄ | Tag ⌄ | × */
function k2Head(){
  var el = $("k2h"); if(!el) return;
  var zs = zsOn(), d = !zs && !noTrip() ? dayByKey(cur) : null, all = d && allOn();
  var h = "<button type=\"button\" class=\"k2f k2trip\" id=\"k2trip\" data-act=\"k2trip\" aria-haspopup=\"true\" aria-expanded=\""+!$("tripMenu").hidden+"\" aria-label=\"Reise: "+esc(k2TripName())+" – wechseln\">"+
    (!zs && isViewerOf(S.cur) ? "<i class=\"tb-obs\" title=\"Beobachtete Reise\">"+ic("eye")+"</i>" : "")+"<b>"+esc(k2TripName())+"</b>"+CHEV+"</button>";
  if(all || d) h += "<span class=\"k2dot\" aria-hidden=\"true\">·</span>";
  if(all) h += "<button type=\"button\" class=\"k2f k2day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"k2b ab\" style=\"--dc:"+allDc()+"\"></span><b>Alle Tage</b>"+CHEV+"</button>";
  else if(d) h += "<button type=\"button\" class=\"k2f k2day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\""+esc(d.title)+" – Tag wechseln\"><span class=\"k2b"+yel(d)+"\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span><b>"+esc(k2DayLbl(d))+"</b>"+CHEV+"</button>";
  // Vorschlag C (Ferdinand 07.12.): Reise · Tag als ruhige Textzeile, rechts ⋯ (Mehr zum Tag: Route auf der Karte, Rückblick, Wege …) und ×
  if(d && !all && dayMoreItems(d.key, ord(d.key).filter(function(x){ return !isHStop(x); }).length).length) h += "<button type=\"button\" class=\"k2m\" data-act=\"daymore\" data-day=\""+d.key+"\" aria-haspopup=\"menu\" aria-label=\"Mehr zu diesem Tag\" title=\"Mehr\">"+ic("more")+"</button>";
  h += "<button type=\"button\" class=\"k2x\" data-act=\"k2close\" aria-label=\"Schließen\" title=\"Schließen\">×</button>";
  if(el.innerHTML!==h) el.innerHTML = h;
}
/* Leiste unten (eingeklappt): Titel Tagebuch, darunter Reise · Tag nur zur Info; die ganze Leiste öffnet den Bereich */
var K2NOTE = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M14 3.5H7A2.5 2.5 0 0 0 4.5 6v12A2.5 2.5 0 0 0 7 20.5h10a2.5 2.5 0 0 0 2.5-2.5V9z\"/><path d=\"M14 3.5V9h5.5M8.5 13h7M8.5 16.5h5\"/></svg>";
var K2UP = "<svg class=\"k2up\" viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 10l4-4 4 4\"/></svg>";
function k2Bar(){
  var b = $("sheetOpen"); if(!b) return;
  var zs = zsOn(), d = !zs && !noTrip() ? dayByKey(cur) : null, all = d && allOn();
  var ttl = zs ? "Orte" : !isRO() ? "Planung" : finJ() ? "Tagebuch" : "Tagesplan"; // bearbeiten = Planung (wie vorher), Ansicht = Tagebuch
  var sub = "<span class=\"k2s-n\">"+esc(zs===BRW ? "Keine Reise" : k2TripName())+"</span>"+
    (all ? " <span class=\"k2b ab\" style=\"--dc:"+allDc()+"\"></span>Alle Tage" : d ? " <span class=\"k2b"+yel(d)+"\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span>"+esc(k2DayLbl(d)) : "");
  var h = "<span class=\"k2i\">"+K2NOTE+"</span><span class=\"k2t\"><b>"+ttl+"</b><small>"+sub+"</small></span>"+K2UP;
  if(b.innerHTML!==h) b.innerHTML = h;
  b.setAttribute("aria-label", ttl+" öffnen – "+b.querySelector("small").textContent);
  k2Fit(); requestAnimationFrame(k2Fit);
}
/* kein angeschnittener Text: passt Reise + Tag nicht in die Leiste, bleibt nur der Tag stehen */
function k2Fit(){ var s = $("sheetOpen") && $("sheetOpen").querySelector("small"); if(!s || !s.querySelector(".k2b")) return; s.classList.remove("nonm"); var n = s.querySelector(".k2s-n"); if(n && n.scrollWidth > n.clientWidth + 1) s.classList.add("nonm"); }
/* Werkzeuge im Glas-Menü der Kartenebenen (oberhalb von ÖPNV & Bezirke) */
function k2Tools(pitch){
  var el = $("lTools"); if(!el) return;
  var p3 = pitch!=null ? pitch > 1 : !!(map && map.getPitch() > 1), gh = $("ghostBtn"), d = dayByKey(cur) && !zsOn();
  // eine Zeile mit runden Knöpfen, Text darunter (Ferdinand 07.12.); Schalter = blau gefüllt, wenn an
  var kb = function(act, ico, lbl, on){ return "<button type=\"button\" class=\"lt-k\" data-act=\""+act+"\""+(on==null ? "" : " role=\"switch\" aria-checked=\""+on+"\" aria-label=\""+lbl+" "+(on ? "an" : "aus")+"\"")+"><span class=\"lt-c\">"+ico+"</span><span class=\"lt-t\">"+lbl+"</span></button>"; };
  var ks = [kb("k23d", "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M9 4 3.5 6v14L9 18l6 2 5.5-2V4L15 6 9 4z\"/><path d=\"M9 4v14M15 6v14\"/></svg>", "3D-Ansicht", p3)];
  if(d) ks.push(kb("k2fit", "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"6\"/><circle cx=\"10\" cy=\"10\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M10 1v3M10 16v3M1 10h3M16 10h3\"/></svg>", "Tagesroute"));
  if(gh && !gh.hidden) ks.push(kb("k2ghost", "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 17.5V9a5 5 0 0 1 10 0v8.5l-1.7-1.3-1.6 1.3-1.7-1.3-1.7 1.3-1.6-1.3z\"/><circle cx=\"8\" cy=\"9\" r=\".9\" fill=\"currentColor\"/><circle cx=\"12\" cy=\"9\" r=\".9\" fill=\"currentColor\"/></svg>", "Privatsphäre", ghostOn()));
  el.innerHTML = ks.join("");
}
/* gedrehte oder gekippte Karte: Kompass zeigen */
function k2Rot(){ if(!map) return; var r = Math.abs(map.getBearing()) > 1 || map.getPitch() > 1; if(document.body.classList.contains("k2rot")!==r) document.body.classList.toggle("k2rot", r); }
/* Lage der schwebenden Teile im Aufbau 2E (aus placeFloating) */
function k2Place(){
  if(!k2()) return;
  k2Fit();
  var sv = sheetVisible(), H = window.innerHeight, c = $("ctrl");
  if(document.body.classList.contains("navon")) c.style.bottom = ""; // Navigation: Knöpfe bleiben oben unter den Hinweisen (navPlace)
  else { c.style.top = "auto"; c.style.bottom = Math.round(sv + 10)+"px"; }
  // Werkzeug-Menü ist ein Bereich von unten (Ferdinand 07.12.): Lage nur per CSS, keine Werte am Knopf; Abdunklung solange offen
  var topB = document.querySelector(".top").getBoundingClientRect().bottom, L = $("layers"); if(L.style.top || L.style.bottom || L.style.right || L.style.maxHeight){ L.style.top = L.style.bottom = L.style.right = L.style.maxHeight = ""; }
  if(document.body.classList.contains("k2lay")===L.hidden) document.body.classList.toggle("k2lay", !L.hidden);
  var tm = $("tripMenu"), pop = !tm.hidden; // Reiseauswahl als Pop-up in der Mitte (Ferdinand 07.12.: alles sichtbar, nichts abgeschnitten)
  if(document.body.classList.contains("k2tm")!==pop) document.body.classList.toggle("k2tm", pop);
  // Entwurf B1 (Ferdinand 07.12.): Menü geht direkt unter „Reise ⌄“ im Bereich auf; passt es darunter nicht, darüber. Innen scrollbar, nie aus dem Bild.
  if(pop){
    var kb = $("k2trip"), r = kb && kb.offsetParent ? kb.getBoundingClientRect() : null, W = window.innerWidth, mw = Math.min(400, W - 24), lf = Math.round((W - mw)/2), sb0 = safeBottom ? safeBottom() : 0;
    tm.style.width = mw+"px"; tm.style.left = lf+"px"; tm.style.right = "auto";
    if(!r || !r.height){ tm.style.top = Math.round(topB + 8)+"px"; tm.style.bottom = "auto"; tm.style.maxHeight = Math.max(200, H - topB - 16 - sb0)+"px"; }
    else if(H - r.bottom - 12 - sb0 >= Math.min(360, H*0.42)){ tm.style.top = Math.round(r.bottom + 8)+"px"; tm.style.bottom = "auto"; tm.style.maxHeight = Math.round(H - r.bottom - 20 - sb0)+"px"; }
    else { tm.style.top = "auto"; tm.style.bottom = Math.round(H - r.top + 8)+"px"; tm.style.maxHeight = Math.round(r.top - topB - 16)+"px"; }
  }
}
function k2TripMenu(btn){
  var open = $("tripMenu").hidden; closeMenus();
  if(!open) return;
  if(!btn.closest("#sheet")) setSheet("mid");
  $("tripMenu").hidden = false; $("tripBtn").setAttribute("aria-expanded", true); btn.setAttribute("aria-expanded", true); placeFloating();
}
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("[data-act^=k2]"); if(!t) return;
  var a = t.getAttribute("data-act");
  if(a==="k2trip"){ e.stopPropagation(); k2TripMenu(t); }
  else if(a==="k2close"){ e.stopPropagation(); closeMenus(); setSheet("min"); }
  else if(a==="k23d"){ e.stopPropagation(); var to3 = !(map && map.getPitch() > 1); v3dToggle(); k2Tools(to3 ? 50 : 0); }
  else if(a==="k2fit"){ e.stopPropagation(); closeMenus(); fitDay(); }
  else if(a==="k2lclose"){ e.stopPropagation(); closeMenus(); }
  else if(a==="k2ghost"){ e.stopPropagation(); setGhost(!ghostOn()); k2Tools(); }
}, true);
$("body").addEventListener("scroll", function(){ var st = k2() && this.scrollTop > 2; if(document.body.classList.contains("k2stuck")!==st) document.body.classList.toggle("k2stuck", st); }, {passive:true});
if(k2() && sheetState==="peek") setSheet("min"); // Start: Karte oben frei, unten nur die Leiste
k2Head(); k2Bar();
