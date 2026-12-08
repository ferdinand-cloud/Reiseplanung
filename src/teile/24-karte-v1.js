/* ---------- Kartenansicht „Vorschlag 1 · Tageskapsel, Auswahl schwebt“ (Ferdinand 08.12.2026, Runde 6) ----------
   Nur Telefon hoch (body.k2e). Zielbild: Projektdatei karte-oben/runde-6/1-tageskapsel-schwebende-auswahl.png
   - Kopfleiste oben (#kvTop): Reise-Kapsel (Reise-Menü), Tageskapsel (Tag wählen), Umschalter Planen (Stift) | Unterwegs (Fußgänger) = Bearbeiten | Ansicht.
     Rechts oben bleibt frei. Stöbern: nur „Stöbern ⌄“.
   - Tageslinie links (#kvLine): Stopps des Tages als Kreise, senkrecht mittig zwischen Kopfleiste und KI-Knopf, wächst gleichmäßig nach oben und unten.
     Zu viele Stopps: erstes/letztes Glied wird ein Sammelkreis „+n“ (Tipp rückt die Linie weiter). Tipp auf die Linie = kompakter Plan (#kvPlan).
   - Kompakter Plan ohne Kopf: Orte in Reihenfolge, dazwischen je Etappe Verkehrsmittel + Dauer (antippen = Zu Fuß/ÖPNV/Rad/Auto wählen);
     Ort halten und ziehen sortiert um; Punkte von der Karte/Wunschliste lassen sich in die Linie ziehen (kvDrag).
   - Unten zwischen KI und +: ein Element Suche · Wunschliste · Tagebuch (#kvBar). Offen schwebt darüber die Auswahl-Kapsel (#kvSel).
   - + fächert Foto, Mediathek, Ort, Standort auf, der Hintergrund tritt zurück (addMenu.kvfan). */
function kv(){ return k2(); }
var KVBOOK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 5.5A1.5 1.5 0 0 1 5.5 4H10a2 2 0 0 1 2 2v14a1.6 1.6 0 0 0-1.6-1.6H5.5A1.5 1.5 0 0 1 4 16.9z\"/><path d=\"M20 5.5A1.5 1.5 0 0 0 18.5 4H14a2 2 0 0 0-2 2v14a1.6 1.6 0 0 1 1.6-1.6h4.9a1.5 1.5 0 0 0 1.5-1.5z\"/></svg>";
var KVSTAR = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"m12 3.6 2.5 5.2 5.7.8-4.1 4 1 5.7L12 16.6l-5.1 2.7 1-5.7-4.1-4 5.7-.8z\"/></svg>";
var KVPEN = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M15.5 5.5l3 3L8 19H5v-3z\"/><path d=\"M13.5 7.5l3 3\"/></svg>";
var KVWALK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"13\" cy=\"4.5\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M9 21l2.5-6 2.5 2.5V21M11.5 15l1-5.5-3 1.5-1.5 3M12.5 9.5l2 3 3 1\"/></svg>";
var KVCHK = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3.5 8.5l3 3 6-7\"/></svg>";

/* ---- Kopfleiste ---- */
function kvTopRender(){
  var el = $("kvTop"); if(!el) return;
  var zs = zsOn(), d = !zs && !noTrip() ? dayByKey(cur) : null, all = d && allOn();
  var h = "<button type=\"button\" class=\"kv-cap kv-trip"+(zs===BRW ? " kv-brw" : "")+"\" id=\"kvTrip\" data-act=\"kvtrip\" aria-haspopup=\"true\" aria-expanded=\""+!$("tripMenu").hidden+"\" aria-label=\"Reise: "+esc(k2TripName())+" – wechseln\">"+
    (zs===BRW ? "<span class=\"k2th kv-glob\">"+ic("globe")+"</span>" : k2TripThumb())+"<b>"+(!zs && isViewerOf(S.cur) ? "<i class=\"tb-obs\">"+ic("eye")+"</i>" : "")+esc(k2TripName())+"</b>"+CHEV+"</button>";
  if(all) h += "<button type=\"button\" class=\"kv-cap kv-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"k2b ab\" style=\"--dc:"+allDc()+"\"></span><b>Alle</b>"+CHEV+"</button>";
  else if(d){ var dd = parseD(d.key);
    h += "<button type=\"button\" class=\"kv-cap kv-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\""+esc(d.title)+" – Tag wechseln\"><span class=\"k2b\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span><b>"+esc(d.wd+" "+dd.getUTCDate()+".")+"</b>"+CHEV+"</button>"; }
  if(!zs && ownTrip() && !isViewer()){ var m = tripMode();
    h += "<span class=\"kv-mode\" role=\"group\" aria-label=\"Modus\"><button type=\"button\" data-act=\"tripmode\" data-v=\"edit\" aria-pressed=\""+(m==="edit")+"\" aria-label=\"Planen\" title=\"Planen\">"+KVPEN+"</button>"+
      "<button type=\"button\" data-act=\"tripmode\" data-v=\"view\" aria-pressed=\""+(m==="view")+"\" aria-label=\"Unterwegs\" title=\"Unterwegs\">"+KVWALK+"</button></span>"; }
  if(el._h!==h){ el._h = h; el.innerHTML = h; fillPhotos(el); }
}

/* ---- Tageslinie ---- */
var kvOff = null; // erster sichtbarer Stopp bei vielen Stopps (null = automatisch um den nächsten Stopp)
function kvStops(){
  var d = !zsOn() && !noTrip() && !allOn() ? dayByKey(cur) : null; if(!d) return null;
  return {d:d, ids:ord(cur).filter(function(id){ var p = P(id); return p && p.k!=="hotel"; })};
}
function kvNext(ids){ for(var i = 0; i < ids.length; i++) if(!T().done[ids[i]]) return i; return -1; }
function kvLegOf(id){ var LG = isViewerOf(S.cur) ? [] : dayLegs(cur), li = -1; LG.forEach(function(pr, j){ if(pr[1] && pr[1].id===id) li = j; }); return li; }
function kvLegMins(a, b){
  var m = legMode(a, b), s = 0;
  try {
    if(m==="walk"){ var wd = walkDist(a, b, legVia(a, b)) || dist(a, b)*1.25; s = wd/1.33; }
    else if(m==="car"){ var cp = carPath(a, b, legVia(a, b)), ce = cp || carEst(a, b, legVia(a, b)); s = ce.secs; }
    else if(m==="bike"){ var br = bikeRoute(a, b); s = br.secs || 0; }
    else { var r = legRoute(a, b, cur); s = r && r.secs || 0; }
  } catch(e){}
  return {m:m, min:s ? Math.max(1, Math.round(s/60)) : 0};
}
function kvModeIco(m){ return m==="bike" ? LMBIKE : m==="walk" ? LMWALK : m==="ferry" ? LMFERRY : m==="car" ? LMCAR : LMSUB; }
function kvSpace(){ // Platz zwischen Kopfleiste und KI-Knopf
  var t = $("kvTop"), a = $("k2ai"), H = window.innerHeight;
  var top = t && t.offsetHeight ? t.getBoundingClientRect().bottom : 60, bot = a && a.offsetHeight ? a.getBoundingClientRect().top : H - 140;
  return {top:top, bot:bot};
}
function kvLineRender(){
  var el = $("kvLine"); if(!el) return;
  var s = kvStops(), ro = isRO();
  if(!s || (!s.ids.length && ro)){ if(!el.hidden){ el.hidden = true; el._h = ""; } kvPlanClose(); return; }
  var ids = s.ids, n = ids.length, nx = cur===todayKey() ? kvNext(ids) : -1, sp = kvSpace();
  var STEP = 40, cap = Math.max(3, Math.floor((sp.bot - sp.top - 24 - (ro ? 0 : 38) - 16) / STEP));
  var a = 0, b = n; // sichtbarer Ausschnitt [a, b)
  if(n > cap){
    var vis = cap - 2, f = kvOff!=null ? kvOff : Math.max(0, (nx < 0 ? 0 : nx) - 1);
    f = Math.max(0, Math.min(f, n - vis)); a = f; b = f + vis;
    if(a===1){ a = 0; } if(b===n - 1){ b = n; } // ein einzelner Rest: lieber zeigen als „+1“
  }
  var h = "";
  if(a > 0) h += "<button type=\"button\" class=\"kv-more\" data-act=\"kvshift\" data-to=\""+Math.max(0, a - (b - a))+"\" aria-label=\""+a+" Stopps davor zeigen\">+"+a+"</button>";
  for(var i = a; i < b; i++){ var id = ids[i], p = P(id), dn = !!T().done[id], isN = i===nx && !ro;
    var lbl = p.k==="slot" ? "" : stopNo(id, cur);
    var nxl = ""; // Unterwegs: nächster Stopp mit Name und Gehzeit neben der Linie
    if(i===nx && ro){ var li = kvLegOf(id), lg = li > -1 ? dayLegs(cur)[li] : null, lm = lg ? kvLegMins(lg[0], lg[1]) : null;
      nxl = "<span class=\"kv-nxl\" aria-hidden=\"true\"><b>"+esc(p.n||"")+"</b>"+(lm && lm.min ? "<small>"+kvModeIco(lm.m)+lm.min+" min</small>" : "")+"</span>"; }
    h += "<button type=\"button\" class=\"kv-st"+(dn ? " dn" : "")+(i===nx ? " nx" : "")+(p.k==="slot" ? " slot" : "")+"\" data-act=\"kvplan\" data-id=\""+id+"\" style=\"--dc:"+dayColor(s.d)+"\" aria-label=\""+esc((lbl ? "Stopp "+lbl+": " : "")+(p.n||"Ort"))+(dn ? " (erledigt)" : "")+"\">"+(dn ? KVCHK : "<i>"+(lbl || "·")+"</i>")+nxl+"</button>";
  }
  if(b < n) h += "<button type=\"button\" class=\"kv-more\" data-act=\"kvshift\" data-to=\""+b+"\" aria-label=\""+(n - b)+" Stopps danach zeigen\">+"+(n - b)+"</button>";
  if(!ro) h += "<button type=\"button\" class=\"kv-add\" data-act=\"dayadd\" aria-label=\"Ort zum Tag hinzufügen\">"+ic("plus")+"</button>";
  if(!n && !ro) h = "<button type=\"button\" class=\"kv-add\" data-act=\"dayadd\" aria-label=\"Ort zum Tag hinzufügen\">"+ic("plus")+"</button>";
  if(el.hidden) el.hidden = false;
  if(el._h!==h){ el._h = h; el.innerHTML = h; }
  kvLinePlace();
  if(!$("kvPlan").hidden) kvPlanRender();
}
function kvLinePlace(){
  var el = $("kvLine"); if(!el || el.hidden) return; var sp = kvSpace(), hh = el.offsetHeight;
  var y = Math.round((sp.top + sp.bot)/2 - hh/2); y = Math.max(Math.round(sp.top + 8), y);
  if(el._y!==y){ el._y = y; el.style.top = y+"px"; }
}

/* ---- Kompakter Plan (Tipp auf die Linie) ---- */
var kvLegOpen = -1;
function kvPlanOpen(){ var P0 = $("kvPlan"); kvLegOpen = -1; P0.hidden = false; document.body.classList.add("kvp-on"); kvPlanRender(); var f = P0.querySelector(".kvp-st"); if(f) try { f.focus({preventScroll:true}); } catch(e){} }
function kvPlanClose(){ var P0 = $("kvPlan"); if(!P0 || P0.hidden) return; P0.hidden = true; P0.innerHTML = ""; P0._h = ""; document.body.classList.remove("kvp-on"); }
function kvPlanRender(){
  var P0 = $("kvPlan"), s = kvStops(); if(!s){ kvPlanClose(); return; }
  var ro = isRO(), LG = ro ? [] : dayLegs(cur), h = "<button type=\"button\" class=\"kvp-x\" data-act=\"kvplanx\" aria-label=\"Plan schließen\">×</button><ol class=\"kvp\">";
  s.ids.forEach(function(id, i){ var p = P(id), dn = !!T().done[id], lbl = p.k==="slot" ? "" : stopNo(id, cur), tm = T().times && T().times[id];
    if(i > 0 && !ro){ var li = -1; LG.forEach(function(pr, j){ if(pr[1] && pr[1].id===id) li = j; });
      if(li > -1){ var lm = kvLegMins(LG[li][0], LG[li][1]), op = kvLegOpen===li;
        h += "<li class=\"kvp-leg"+(op ? " open" : "")+"\"><button type=\"button\" class=\"kvp-lb\" data-act=\"kvleg\" data-leg=\""+li+"\" aria-expanded=\""+op+"\" aria-label=\""+esc(LMNAME[lm.m]||"")+(lm.min ? ", "+lm.min+" Minuten" : "")+" – Verkehrsmittel ändern\">"+kvModeIco(lm.m)+"<span>"+(lm.min ? lm.min+" min" : "…")+"</span>"+CHEV+"</button>";
        if(op) h += "<div class=\"kvp-seg\" role=\"radiogroup\" aria-label=\"Verkehrsmittel\">"+LMSEG.map(function(x){ var on = lmSegOf(lm.m)===x[0];
          return "<button type=\"button\" role=\"radio\" data-act=\"lmode\" data-seg=\"1\" data-leg=\""+li+"\" data-mode=\""+x[0]+"\" aria-checked=\""+on+"\" aria-label=\""+x[1]+"\">"+kvModeIco(x[0])+"<small>"+esc(x[1])+"</small></button>"; }).join("")+"</div>";
        h += "</li>"; } }
    h += "<li class=\"kvp-r"+(dn ? " dn" : "")+"\" data-id=\""+id+"\"><button type=\"button\" class=\"kvp-st\" data-act=\"kvgo\" data-id=\""+id+"\" style=\"--dc:"+dayColor(s.d)+"\"><span class=\"kvp-n"+(p.k==="slot" ? " slot" : "")+"\">"+(dn ? KVCHK : lbl || "·")+"</span><span class=\"kvp-t\"><b>"+esc(p.n || "Ort")+"</b>"+(tm ? "<small>"+esc(tm)+"</small>" : "")+"</span></button></li>";
  });
  h += "</ol>"+(ro ? "" : "<button type=\"button\" class=\"kvp-add\" data-act=\"dayadd\">"+ic("plus")+"<span>Ort hinzufügen</span></button>");
  if(P0._h!==h){ var sc = P0.querySelector(".kvp"), st = sc ? sc.scrollTop : 0; P0._h = h; P0.innerHTML = h; var sc2 = P0.querySelector(".kvp"); if(sc2) sc2.scrollTop = st; }
  var sp = kvSpace(), ln = $("kvLine"), mh = Math.round(sp.bot - sp.top - 20);
  P0.style.maxHeight = mh+"px";
  var y = ln && !ln.hidden ? Math.round(ln.getBoundingClientRect().top + ln.offsetHeight/2 - P0.offsetHeight/2) : sp.top + 10;
  P0.style.top = Math.max(Math.round(sp.top + 8), Math.min(y, Math.round(sp.bot - P0.offsetHeight - 8)))+"px";
}

/* ---- Unten: Suche · Wunschliste · Tagebuch ---- */
function kvDayLbl(){ return zsOn() ? "Orte" : !isRO() ? "Plan" : "Tagebuch"; }
function kvBarRender(){
  var w = $("kvWish"), b = $("sheetOpen"); if(!w || !b) return;
  var nW = !zsOn() && !noTrip() && !isRO() ? wishes().length : 0, n = $("kvWn"), canW = !zsOn() && !noTrip() && !isRO();
  if(w.hidden===canW) w.hidden = !canW;
  if(n && n.textContent!==(nW ? String(nW) : "")){ n.textContent = nW ? String(nW) : ""; n.hidden = !nW; }
  var bl = kvDayLbl()+" öffnen"; if(b.getAttribute("aria-label")!==bl){ b.setAttribute("aria-label", bl); b.title = kvDayLbl(); }
}
function kvWhich(){ // welcher der drei Bereiche ist offen?
  if(!$("srchPop").hidden && $("srchPop").classList.contains("srsh")) return "s";
  if(sheetState!=="min" && !desktop.matches) return sheetTab==="wish" ? "w" : "d";
  return "";
}
function kvSelRender(){
  var el = $("kvSel"); if(!el) return; var w = kv() ? kvWhich() : "";
  var bc = document.body.classList, hide = !w || bc.contains("profopen") || bc.contains("navon") || bc.contains("kb") || (w==="d" && tab==="trip") || !$("catPop").hidden || !$("tripPop").hidden || !$("acctPop").hidden || !$("jPop").hidden || !$("card").hidden || (w==="d" && bc.contains("sheetfull"));
  if(document.body.classList.contains("kvsel-on")===hide) document.body.classList.toggle("kvsel-on", !hide);
  if(hide){ if(!el.hidden){ el.hidden = true; } return; }
  var canW = !zsOn() && !noTrip() && !isRO(), it = function(k, ico, lbl){ var on = w===k; return "<button type=\"button\" role=\"tab\" data-act=\"kvsel\" data-k=\""+k+"\" aria-selected=\""+on+"\" aria-label=\""+lbl+"\""+(on ? " class=\"on\"" : "")+">"+ico+(on ? "<span>"+lbl+"</span>" : "")+"</button>"; };
  var h = it("s", SRLUPE, "Suche")+(canW ? it("w", KVSTAR, "Wunschliste") : "")+(zsOn()===BRW ? "" : it("d", KVBOOK, kvDayLbl()));
  if(el._h!==h){ el._h = h; el.innerHTML = h; }
  if(el.hidden) el.hidden = false;
  kvSelPlace();
}
function kvSelPlace(){
  var el = $("kvSel"); if(!el || el.hidden) return; var w = kvWhich(), top = 0;
  if(w==="s"){ var c = $("srchPop").querySelector(".ag-card"); top = c ? c.getBoundingClientRect().top : 0; }
  else if(w){ top = $("sheet").getBoundingClientRect().top; }
  var y = Math.round(top - el.offsetHeight - 10), lim = Math.round(safeTop() + 6);
  // kein Platz über dem Bereich (ganz hoch gezogen): Kapsel tritt zurück statt Inhalt zu verdecken
  var no = y < lim; if(el.classList.contains("kv-no")!==no) el.classList.toggle("kv-no", no); y = Math.max(lim, y);
  if(el._y!==y){ el._y = y; el.style.top = y+"px"; }
}
var kvRaf = 0;
function kvLoop(){ // folgt dem Bereich beim Ziehen/Einfahren (nur solange einer offen ist)
  if(kvRaf) return; var n = 0;
  var f = function(){ kvRaf = 0; kvSelRender(); if(kvWhich() || n++ < 30) kvRaf = requestAnimationFrame(f); };
  kvRaf = requestAnimationFrame(f);
}
function kvOpen(k){
  if(k==="s"){ if(kvWhich()==="s") return; closeMenus(); if(sheetState!=="min") setSheet("min"); openSearch(false); }
  else {
    if(!$("srchPop").hidden) closeSearch();
    tab = k==="w" ? "wish" : "day"; if(tab==="day" && typeof setDView==="function" && dViewOf()==="j" && !isRO()) setDView("p");
    renderSheet(); if(sheetState==="min" || sheetState==="peek") setSheet("mid");
  }
  kvLoop();
}

/* ---- Plus: Fächer mit Foto, Mediathek, Ort, Standort; Hintergrund tritt zurück ---- */
var KVFAN = [["camshot", "Foto"], ["libpick", "Mediathek"], ["dayadd", "Ort"], ["locset", "Standort"]];
function kvFan(){
  var m = $("addMenu"), b = $("k2add"); if(!m || !b || !b.offsetHeight) return;
  var r = b.getBoundingClientRect(), cx = r.left + r.width/2, cy = r.top + r.height/2, R = 162;
  var src = {}; Array.prototype.forEach.call(m.querySelectorAll("button[data-act]"), function(x){ src[x.getAttribute("data-act")] = x.querySelector(".ai").innerHTML; });
  m.innerHTML = KVFAN.filter(function(f){ return src[f[0]]; }).map(function(f, i, A){ var a = ([90, 119, 150, 180][i] || 90)*Math.PI/180;
    return "<button type=\"button\" data-act=\""+f[0]+"\" style=\"--fx:"+Math.round(Math.cos(a)*R)+"px;--fy:"+Math.round(-Math.sin(a)*R)+"px;--fd:"+(i*35)+"ms\"><span class=\"ai\">"+src[f[0]]+"</span><span>"+f[1]+"</span></button>"; }).join("")+
    "<button type=\"button\" class=\"kvf-x\" data-act=\"addclose\" aria-label=\"Schließen\">"+ic("plus")+"</button>";
  m.classList.add("kvfan"); m.style.left = Math.round(cx)+"px"; m.style.top = Math.round(cy)+"px"; m.style.right = m.style.bottom = "auto";
  if(!$("kvScrim")){ var sc = document.createElement("div"); sc.id = "kvScrim"; sc.className = "kvscrim"; document.body.insertBefore(sc, m); }
  document.body.classList.add("kvfan-on");
}
function kvFanOff(){ var m = $("addMenu"); if(m) m.classList.remove("kvfan"); var sc = $("kvScrim"); if(sc) sc.remove(); document.body.classList.remove("kvfan-on"); }
// Standort setzen öffnet das bisherige Formular an derselben Stelle: Fächer vorher auflösen
document.addEventListener("click", function(e){ var t = e.target.closest && e.target.closest("#addMenu.kvfan [data-act=locset]"); if(!t) return; kvFanOff(); var m = $("addMenu"); m.style.left = m.style.top = ""; placeAddMenu(); }, true);

/* ---- Punkte von der Karte in die Linie ziehen (gedrückt halten, mv in 10-karte.js) ----
   Ferdinand 08.12.: muss „richtig smooth und einfach“ gehen. Ziehbar: Wunschorte, Stopps anderer Tage (werden verschoben), Stopps des Tages
   (umsortieren), Orte der Karte/Suchtreffer (id "poi", werden gemerkt und eingeplant). Beim Ziehen leuchtet die Linie, die Kreise rücken an der
   Ablagestelle auseinander, über „+n“ kurz verweilen blättert weiter. */
var kvPoi = null, kvHov = null;
function kvBase(){ return kv() && !isRO() && !zsOn() && !allOn() && !!dayByKey(cur); }
function kvCanPlan(id){ if(!kvBase()) return false; if(id==="poi") return !!(kvPoi && hasLoc(kvPoi)); var p = P(id); return !!p && p.k!=="hotel"; }
function kvDropRect(){ var a = [$("kvPlan"), $("kvLine")].filter(function(e){ return e && !e.hidden && e.offsetHeight; })[0]; return a ? {el:a, r:a.getBoundingClientRect()} : null; }
function kvIn(d, x, y){ return !!d && x >= d.r.left - 30 && x <= d.r.right + 70 && y >= d.r.top - 36 && y <= d.r.bottom + 36; }
// Lage der Einträge ohne den Versatz, den das Auseinanderrücken gerade setzt
function kvItems(el, skip){ return Array.prototype.filter.call(el.querySelectorAll(".kv-st[data-id],.kvp-r[data-id]"), function(b){ return b.getAttribute("data-id")!==skip; }).map(function(b){
  var r = b.getBoundingClientRect(), dy = b.classList.contains("kv-gd") ? 14 : b.classList.contains("kv-gu") ? -14 : 0; return {b:b, id:b.getAttribute("data-id"), top:r.top - dy, bot:r.bottom - dy}; }); }
function kvGap(y, it){ for(var i = 0; i < it.length; i++){ if(y < (it[i].top + it[i].bot)/2) return i; } return it.length; }
function kvDropIdx(y, el, skip){ // Stelle in ord(cur) ohne den gezogenen Punkt
  var o = ord(cur).filter(function(x){ return x!==skip; }), it = kvItems(el, skip), g = kvGap(y, it);
  if(g < it.length){ var at = o.indexOf(it[g].id); if(at > -1) return at; }
  var li = it.length ? o.indexOf(it[it.length - 1].id) : -1; return li > -1 ? li + 1 : o.length;
}
function kvDragOn(on){ document.body.classList.toggle("kvdrag", !!on); }
function kvDropHint(x, y, id){
  var d = kvDropRect(), on = !!(d && id && kvCanPlan(id) && kvIn(d, x, y));
  [$("kvLine"), $("kvPlan")].forEach(function(e){ if(e) e.classList.toggle("kvdrop", on && e===d.el); });
  document.body.classList.toggle("kvover", on); // über der Linie: Punkt rückt rechts neben den Finger, die Linie bleibt sichtbar
  var all = document.querySelectorAll("#kvLine .kv-st,#kvLine .kv-add,#kvLine .kv-more");
  Array.prototype.forEach.call(all, function(b){ b.classList.toggle("kv-dragged", !!id && b.getAttribute("data-id")===id); });
  var bar = $("kvDropBar");
  if(!on){ if(bar) bar.remove(); Array.prototype.forEach.call(all, function(b){ b.classList.remove("kv-gd", "kv-gu"); }); clearTimeout(kvHov && kvHov.t); kvHov = null; return; }
  // über „+n“ verweilen: weiterblättern
  var mo = Array.prototype.filter.call(d.el.querySelectorAll(".kv-more"), function(b){ var r = b.getBoundingClientRect(); return y >= r.top - 6 && y <= r.bottom + 6; })[0];
  if(mo){ if(!kvHov || kvHov.b!==mo) { clearTimeout(kvHov && kvHov.t); kvHov = {b:mo, t:setTimeout(function(){ kvOff = parseInt(mo.getAttribute("data-to"), 10) || 0; kvLineRender(); kvHov = null; if(mv) kvDropHint(mv.x, mv.y, mv.id); }, 550)}; } }
  else if(kvHov){ clearTimeout(kvHov.t); kvHov = null; }
  var it = kvItems(d.el, id), g = kvGap(y, it), by;
  if(d.el.id==="kvLine") it.forEach(function(o, i){ o.b.classList.toggle("kv-gu", i < g); o.b.classList.toggle("kv-gd", i >= g); });
  if(!it.length) by = d.r.top + 8; else if(g===0) by = it[0].top - 6; else if(g===it.length) by = it[g-1].bot + 6; else by = (it[g-1].bot + it[g].top)/2;
  if(!bar){ bar = document.createElement("div"); bar.id = "kvDropBar"; bar.className = "kvdropbar"; bar.innerHTML = "<span>Hier ablegen</span>"; document.body.appendChild(bar); }
  bar.style.left = Math.round(d.r.left + 4)+"px"; bar.style.top = Math.round(by)+"px";
}
function kvDropAt(x, y, id){
  var d = kvDropRect(); if(!d || !kvCanPlan(id) || !kvIn(d, x, y)) return false;
  var at = kvDropIdx(y, d.el, id);
  if(id==="poi"){ poiSel = kvPoi; kvPoi = null; poiAdd("day", at, cur); kvOff = null; dirty(); renderAll(); return true; }
  var p = P(id), from = dayOf(id);
  if(!from){ plan(id, cur, at); }
  else { var o0 = ord(from).indexOf(id);
    if(from===cur && (o0===at)) return true; // gleiche Stelle
    undoSnap = snapshot(); T().order[from] = ord(from).filter(function(x){ return x!==id; }); ord(cur).splice(Math.max(0, Math.min(at, ord(cur).length)), 0, id);
    save(); toast(from===cur ? (p.n||"Ort")+" ist jetzt Stopp "+stopNo(id, cur) : (p.n||"Ort")+" verschoben von "+dayByKey(from).lbl+" auf "+dayByKey(cur).lbl+" (Stopp "+stopNo(id, cur)+")", true); }
  sel = id; kvOff = null; dirty(); renderAll(); return true;
}
// Ort der Karte / Suchtreffer unter dem Finger (für das Ziehen); setzt kvPoi
function kvPoiAt(x, y){ if(!kvBase()) return null;
  if(sel==="poi" && poiSel && hasLoc(poiSel)){ var q = pt(poiSel); if(Math.hypot(q[0]-x, q[1]-y) < 26){ kvPoi = poiSel; return "poi"; } }
  var f = typeof poiAt==="function" ? poiAt(x, y) : null; if(f && f.n){ kvPoi = f; return "poi"; } return null; }

/* ---- Zusammenspiel ---- */
function kvRender(){ if(!kv()) return; kvTopRender(); kvBarRender(); kvLineRender(); kvSelRender(); }
function kvPlace(){ if(!kv()) return; kvLinePlace(); kvSelRender(); if(kvWhich()) kvLoop(); if(!$("kvPlan").hidden) kvPlanRender();
  var tm = $("tripMenu"); if(!tm.hidden){ var t = $("kvTop"); if(t && t.offsetHeight) tm.style.top = Math.round(t.getBoundingClientRect().bottom + 8)+"px"; } }
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("[data-act^=kv]"); if(!t) return;
  var a = t.getAttribute("data-act"); e.stopPropagation();
  if(a==="kvtrip"){ var open = $("tripMenu").hidden; closeMenus(); kvPlanClose(); if(!open){ kvTopRender(); return; }
    if(sheetState!=="min") setSheet("min"); if(!$("srchPop").hidden) closeSearch();
    $("tripMenu").hidden = false; $("tripBtn").setAttribute("aria-expanded", true); placeFloating(); kvTopRender(); }
  else if(a==="kvplan"){ if($("kvPlan").hidden) kvPlanOpen(); else kvPlanClose(); }
  else if(a==="kvplanx") kvPlanClose();
  else if(a==="kvshift"){ kvOff = parseInt(t.getAttribute("data-to"), 10) || 0; kvLineRender(); }
  else if(a==="kvleg"){ var li = parseInt(t.getAttribute("data-leg"), 10); kvLegOpen = kvLegOpen===li ? -1 : li; kvPlanRender(); }
  else if(a==="kvgo"){ var id = t.getAttribute("data-id"), p = P(id); kvPlanClose(); if(!p) return; select(id); if(map && hasLoc(p)) map.easeTo({center:[+p.lo, +p.la], duration:500}); }
  else if(a==="kvsrch") kvOpen("s");
  else if(a==="kvwish") kvOpen("w");
  else if(a==="kvsel"){ var k = t.getAttribute("data-k"); if(kvWhich()!==k) kvOpen(k); }
}, true);
// Tagebuch-Knopf (#sheetOpen) öffnet den Tag (nicht die Wunschliste, falls die zuletzt offen war)
$("sheetOpen").addEventListener("click", function(){ if(!kv()) return; if(sheetTab==="wish"){ tab = "day"; renderSheet(); } kvLoop(); }, true);
// Wechsel des Tages/der Reise: Linie wieder um den nächsten Stopp
var kvCur0 = "";
setInterval(function(){ if(!kv()) return; var k = (S && S.cur)+"|"+cur; if(k!==kvCur0){ kvCur0 = k; kvOff = null; kvLegOpen = -1; kvLineRender(); } }, 500);
window.addEventListener("resize", function(){ if(kv()){ kvLineRender(); kvPlace(); } });
// Tipp neben den kompakten Plan schließt ihn (der Tipp wirkt dann nicht weiter)
document.addEventListener("pointerdown", function(e){ var P0 = $("kvPlan"); if(!P0 || P0.hidden || !e.target.closest) return;
  if(e.target.closest("#kvPlan,#kvLine,#jpMenu,#lmScrim")) return; kvPlanClose(); }, true);
k2Bar();
