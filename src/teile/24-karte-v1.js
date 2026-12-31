/* ---------- Kartenansicht „Vorschlag 1 · Tageskapsel, Auswahl schwebt“ (Ferdinand 08.12.2026, Runde 6) ----------
   Nur Telefon hoch (body.k2e). Zielbild: Projektdatei karte-oben/runde-6/1-tageskapsel-schwebende-auswahl.png
   - Kopfleiste oben (#kvTop): Reise-Kapsel (Reise-Menü), Tageskapsel (Tag wählen), Umschalter Planen (Stift) | Unterwegs (Fußgänger) = Bearbeiten | Ansicht.
     Rechts oben bleibt frei. Stöbern: nur „Stöbern ⌄“.
   - Tageslinie links (#kvLine): Stopps des Tages als Kreise, senkrecht mittig zwischen Kopfleiste und KI-Knopf, wächst gleichmäßig nach oben und unten.
     Zu viele Stopps: erstes/letztes Glied wird ein Sammelkreis „+n“ (Tipp rückt die Linie weiter). Tipp auf die Linie = kompakter Plan (#kvPlan).
   - Kompakter Plan ohne Kopf: Orte in Reihenfolge, dazwischen je Etappe Verkehrsmittel + Dauer (antippen = Zu Fuß/ÖPNV/Rad/Auto wählen);
     Ort halten und ziehen sortiert um; Punkte von der Karte/aus Gemerkt lassen sich in die Linie ziehen (kvDrag).
   - Unten zwischen KI und +: ein Element Suche · Gemerkt · Tagebuch (#kvBar). Offen schwebt darüber die Auswahl-Kapsel (#kvSel).
   - + fächert Foto, Mediathek, Standort auf, der Hintergrund tritt zurück (addMenu.kvfan). */
function kv(){ return k2(); }
var KVBOOK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 5.5A1.5 1.5 0 0 1 5.5 4H10a2 2 0 0 1 2 2v14a1.6 1.6 0 0 0-1.6-1.6H5.5A1.5 1.5 0 0 1 4 16.9z\"/><path d=\"M20 5.5A1.5 1.5 0 0 0 18.5 4H14a2 2 0 0 0-2 2v14a1.6 1.6 0 0 1 1.6-1.6h4.9a1.5 1.5 0 0 0 1.5-1.5z\"/></svg>";
var KVMARK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M8 3.5h8a2 2 0 0 1 2 2v13.6a1 1 0 0 1-1.6.8L12 16.2l-4.4 3.7a1 1 0 0 1-1.6-.8V5.5a2 2 0 0 1 2-2z\"/></svg>";
var KVPEN = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M15.5 5.5l3 3L8 19H5v-3z\"/><path d=\"M13.5 7.5l3 3\"/></svg>";
var KVWALK = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"13\" cy=\"4.5\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M9 21l2.5-6 2.5 2.5V21M11.5 15l1-5.5-3 1.5-1.5 3M12.5 9.5l2 3 3 1\"/></svg>";
var KVCHEV = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M9 6l6 6-6 6\"/></svg>";
var KVCHK = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3.5 8.5l3 3 6-7\"/></svg>";

/* ---- Kopfleiste ---- */
/* Weltansicht (Ferdinand 10.12.2026, IMG_3414 + Entscheidung „Beides“): oben links nur die Kapsel „Welt“ (Globus-Symbol, öffnet dasselbe Reise-Menü),
   keine Tageskapsel, kein Umschalter Planen | Unterwegs. Gilt am Globus (body.mapspace; die gewählte Reise bleibt, Reinzoomen bringt sie zurück),
   im Modus Welt (früher „Stöbern“, zsOn()===BRW) und ohne Reise. Erst mit gewählter Reise erscheinen Tag und – nur bei Reisen, die man bearbeiten darf – der Umschalter. */
function kvWorld(){ return document.body.classList.contains("mapspace") && zsOn()!==BRW; }
function kvTopRender(){
  var el = $("kvTop"); if(!el) return;
  if(typeof tmWorld==="function" && tmWorld()){ var hw = "<button type=\"button\" class=\"kv-cap kv-trip kv-wsel\" id=\"kvTrip\" data-act=\"kvtrip\" aria-haspopup=\"true\" aria-expanded=\""+!$("tripMenu").hidden+"\" aria-label=\"Welt – Reise wählen\">"+
      "<span class=\"k2th kv-glob\">"+ic("globe")+"</span><b>Welt</b>"+CHEV+"</button>";
    if(el._h!==hw){ el._h = hw; el.innerHTML = hw; } return; }
  var zs = zsOn(), d = !zs && !noTrip() ? dayByKey(cur) : null, all = d && allOn();
  var h = "<button type=\"button\" class=\"kv-cap kv-trip"+(zs===BRW ? " kv-brw" : "")+"\" id=\"kvTrip\" data-act=\"kvtrip\" aria-haspopup=\"true\" aria-expanded=\""+!$("tripMenu").hidden+"\" aria-label=\"Reise: "+esc(k2TripName())+" – wechseln\">"+
    (zs===BRW ? "<span class=\"k2th kv-glob\">"+ic("globe")+"</span>" : k2TripThumb())+"<b>"+(!zs && isViewerOf(S.cur) ? "<i class=\"tb-obs\">"+ic("eye")+"</i>" : "")+esc(k2TripName())+"</b>"+CHEV+"</button>";
  if(all) h += "<button type=\"button\" class=\"kv-cap kv-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"k2b ab\" style=\"--dc:"+allDc()+"\"></span><b>Alle</b>"+CHEV+"</button>";
  else if(d){ var dd = parseD(d.key);
    h += "<button type=\"button\" class=\"kv-cap kv-day\" data-act=\"daypop\" aria-haspopup=\"dialog\" aria-label=\""+esc(d.title)+" – Tag wechseln\"><span class=\"k2b\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span><b>"+esc(d.wd+" "+dd.getUTCDate()+".")+"</b>"+CHEV+"</button>"; }
  if(!zs && ownTrip() && !isViewer()){ var m = tripMode();
    h += "<span class=\"kv-mode seg-sl\" data-sl=\"kvmode\" data-on=\""+(m==="view" ? 1 : 0)+"\" role=\"group\" aria-label=\"Modus\" data-act=\"tripmode\" data-v=\""+(m==="view" ? "edit" : "view")+"\"><i class=\"seg-k\" aria-hidden=\"true\"></i><button type=\"button\" data-act=\"tripmode\" data-v=\"edit\" aria-pressed=\""+(m==="edit")+"\" aria-label=\"Planen\" title=\"Planen\">"+KVPEN+"</button>"+
      "<button type=\"button\" data-act=\"tripmode\" data-v=\"view\" aria-pressed=\""+(m==="view")+"\" aria-label=\"Unterwegs\" title=\"Unterwegs\">"+KVWALK+"</button></span>"; }
  if(el._h!==h){ el._h = h; el.innerHTML = h; fillPhotos(el); }
}

/* ---- Tageslinie ---- */
var kvOff = null; // erster sichtbarer Stopp bei vielen Stopps (null = automatisch um den nächsten Stopp)
function kvStops(){
  var d = !zsOn() && !noTrip() && !allOn() ? dayByKey(cur) : null; if(!d) return null;
  return {d:d, ids:ord(cur).filter(function(id){ var p = P(id); return p && p.k!=="hotel" && !(p.k==="slot" && slotHidden()); })};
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
// Ferdinand 09.12.2026: Die Linie sprang beim Wechsel Suche ⇄ Gemerkt um ~9 px – bei Gemerkt/Plan ist der KI-Knopf versteckt, dann galt ein
// geschätzter Abstand statt seiner Lage. Jetzt: Lage des KI-Knopfs (Abstand zum unteren Rand) merken und auch bei verstecktem Knopf nehmen.
var kvAiB = 0;
function kvSpace(plan){ // Platz zwischen Kopfleiste und KI-Knopf (plan: für den kompakten Plan zusätzlich über der schwebenden Auswahl)
  var t = $("kvTop"), a = $("k2ai"), H = window.innerHeight;
  if(a && a.offsetHeight && !document.body.classList.contains("kb")){ var ar = a.getBoundingClientRect(), tr = getComputedStyle(a).transform; if(!tr || tr==="none") kvAiB = Math.round(H - ar.top); }
  var top = t && t.offsetHeight ? t.getBoundingClientRect().bottom : 60, bot = H - (kvAiB || 140);
  // schwebende Auswahl (Suche · Gemerkt · Plan) über dem halb offenen Bereich: der kompakte Plan endet darüber, sonst liegt sie auf ihm (Rundgang 21.12.2026). Die Linie selbst bleibt stehen (Test „Tageslinie steht“).
  var ks = plan && $("kvSel"); if(ks && !ks.hidden && ks.offsetHeight){ var kt = ks.getBoundingClientRect().top; if(kt > top + 160 && kt - 8 < bot) bot = Math.round(kt - 8); }
  return {top:top, bot:bot};
}
function kvLineRender(){
  var el = $("kvLine"); if(!el) return;
  var s = kvStops(), ro = isRO();
  if(!s || (!s.ids.length && ro)){ if(!el.hidden){ el.hidden = true; el._h = ""; } kvPlanClose(); return; }
  // Erledigte Stopps als blasser Stapel oben (Ferdinand 20.12.2026, Entwurf A „Gestapelt“): Haken + Zahl, Antippen öffnet den Plan wie jeder Kreis.
  // Kein Fächer (Ferdinand 11:17, IMG_3574); der Stapel gehört zur Liste und verschwindet beim Weiterblättern mit „+n“.
  var nxId = cur===todayKey() ? s.ids[kvNext(s.ids)] : null, dnIds = s.ids.filter(function(id){ return T().done[id] && P(id).k!=="slot"; });
  var ids = s.ids.filter(function(id){ return dnIds.indexOf(id) < 0; }), n = ids.length, nx = nxId ? ids.indexOf(nxId) : -1, sp = kvSpace();
  var STEP = 40, cap = Math.max(3, Math.floor((sp.bot - sp.top - 24 - (ro ? 0 : 38) - (dnIds.length ? STEP : 0) - 16) / STEP));
  var a = 0, b = n; // sichtbarer Ausschnitt [a, b)
  if(n > cap){
    var vis = cap - 2, f = kvOff!=null ? kvOff : Math.max(0, (nx < 0 ? 0 : nx) - 1);
    f = Math.max(0, Math.min(f, n - vis)); a = f; b = f + vis;
    if(a===1){ a = 0; } if(b===n - 1){ b = n; } // ein einzelner Rest: lieber zeigen als „+1“
  }
  var h = "";
  if(kvMini){ // eingeklappt: Punktlinie (ein Punkt je Stopp in Tagesreihenfolge, erledigte blass, nächster mit Ring), darunter der Ausklapp-Pfeil
    var mx = Math.max(3, Math.floor((sp.bot - sp.top - 70) / 11)), pts = s.ids.slice(0, mx).map(function(id){ var dn = !!T().done[id] && P(id).k!=="slot";
      return "<i class=\""+(dn ? "dn" : id===nxId ? "nx" : P(id).k==="slot" ? "slot" : "")+"\"></i>"; }).join("");
    h = "<button type=\"button\" class=\"kv-mini\" data-act=\"kvmini\" style=\"--dc:"+dayColor(s.d)+"\" aria-expanded=\"false\" aria-label=\"Tagesleiste ausklappen"+(s.ids.length ? " ("+s.ids.length+(s.ids.length===1 ? " Stopp" : " Stopps")+")" : "")+"\">"+pts+KVCHEV+"</button>";
    el.classList.add("mini"); if(el.hidden) el.hidden = false;
    if(el._h!==h){ el._h = h; el.innerHTML = h; }
    kvLinePlace(); if(!$("kvPlan").hidden) kvPlanRender(); return; }
  el.classList.remove("mini");
  if(dnIds.length && a===0) h += "<button type=\"button\" class=\"kv-dg\" data-act=\"kvplan\" style=\"--dc:"+dayColor(s.d)+"\" aria-label=\""+dnIds.length+" erledigte "+(dnIds.length===1 ? "Stopp" : "Stopps")+"\"><span class=\"kv-dgs\" aria-hidden=\"true\">"+KVCHK+"</span><b aria-hidden=\"true\">"+dnIds.length+"</b></button>";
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
  if(!n && !dnIds.length && !ro) h = "<button type=\"button\" class=\"kv-add\" data-act=\"dayadd\" aria-label=\"Ort zum Tag hinzufügen\">"+ic("plus")+"</button>";
  if(el.hidden) el.hidden = false;
  if(el._h!==h){ el._h = h; el.innerHTML = h; }
  kvLinePlace();
  if(!$("kvPlan").hidden) kvPlanRender();
}
function kvLinePlace(){
  var el = $("kvLine"); if(!el || el.hidden) return; var sp = kvSpace(), hh = el.offsetHeight;
  var y = Math.round((sp.top + sp.bot)/2 - hh/2); y = Math.max(Math.round(sp.top + 8), y);
  if(el._y!==y){ el._y = y; el.style.top = y+"px"; var tt = $("toast"); if(tt && !tt.hidden && typeof tPlace==="function") tPlace(); }   // sichtbare Meldung rückt mit der Auswahl mit
}

/* ---- Tageslinie einklappen (Ferdinand 20.12.2026, Entwurf C „Punktlinie“) ----
   Die Linie nach links wischen: sie folgt dem Finger (nur transform/opacity) und wird über der Schwelle zur schmalen Punktlinie am linken Rand.
   Antippen der Punktlinie oder Ziehen nach rechts klappt sie wieder aus. Gemerkt je Gerät (rp-kvmini). Regeln: docs/BEWEGUNG.md Block 9. */
var kvMini = false, kvSwT = 0, KVSW = null; try { kvMini = localStorage.getItem("rp-kvmini")==="1"; } catch(e){}
function kvFxOff(){ return !!(window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches) || !Element.prototype.animate; }
function kvMiniSet(on, x0){ // x0 = Verschiebung, an der der Finger losließ (die Bewegung läuft von dort weiter)
  var el = $("kvLine"); if(!el || kvMini===!!on && x0==null) return;
  var go = function(){ kvMini = !!on; try { if(on) localStorage.setItem("rp-kvmini", "1"); else localStorage.removeItem("rp-kvmini"); } catch(e){}
    el.style.transform = ""; el.style.opacity = ""; if(on) kvPlanClose(); el._h = ""; kvLineRender();
    if(!kvFxOff() && !el.hidden) el.animate([{transform:"translateX("+(on ? -14 : -36)+"px)", opacity:0}, {transform:"none", opacity:1}], {duration:on ? 220 : 300, easing:"cubic-bezier(.32,.72,0,1)"}); };
  if(on && !kvFxOff() && !el.hidden){ var a = el.animate([{transform:"translateX("+(x0 || 0)+"px)", opacity:Math.max(.2, 1 + (x0 || 0)/70)}, {transform:"translateX(-64px)", opacity:0}], {duration:180, easing:"cubic-bezier(.2,.8,.2,1)", fill:"forwards"});
    a.onfinish = a.oncancel = function(){ a.onfinish = a.oncancel = null; go(); try { a.cancel(); } catch(e){} }; }
  else go();
}
(function(){ var el = $("kvLine"); if(!el) return;
  el.addEventListener("pointerdown", function(e){ if(!kv() || e.button || document.body.classList.contains("kvdrag")) return; KVSW = {id:e.pointerId, x:e.clientX, y:e.clientY, dx:0, on:false, t:Date.now()}; });
  el.addEventListener("pointermove", function(e){ var w = KVSW; if(!w || w.id!==e.pointerId) return; var dx = e.clientX - w.x, dy = e.clientY - w.y;
    if(!w.on){ if(Math.abs(dy) > 10 && Math.abs(dy) > Math.abs(dx)){ KVSW = null; return; } if(Math.abs(dx) < 8 || Math.abs(dx) < Math.abs(dy)*1.2) return;
      w.on = true; try { el.setPointerCapture(e.pointerId); } catch(er){} }
    w.dx = dx; var m = kvMini ? Math.max(-4, Math.min(dx, 26)) : (dx > 0 ? Math.min(6, dx*.25) : Math.max(dx, -64)); // gegen die Richtung nur ein Hauch Gummiband
    el.style.transform = "translateX("+m+"px)"; el.style.opacity = kvMini ? "" : String(Math.max(.2, 1 + Math.min(0, m)/70)); w.m = m; });
  var end = function(e){ var w = KVSW; if(!w || w.id!==e.pointerId) return; KVSW = null; if(!w.on) return; kvSwT = Date.now();
    var v = w.dx / Math.max(1, Date.now() - w.t), hit = e.type==="pointerup" && (kvMini ? (w.dx > 16 || v > .35) : (w.dx < -22 || v < -.35));
    if(hit){ if(kvMini){ el.style.transform = ""; kvMiniSet(false); } else { el.style.transform = ""; el.style.opacity = ""; kvMiniSet(true, w.m || 0); } }
    else { var m = w.m || 0, o = el.style.opacity || 1; el.style.transform = ""; el.style.opacity = ""; if(!kvFxOff()) el.animate([{transform:"translateX("+m+"px)", opacity:o}, {transform:"none", opacity:1}], {duration:300, easing:"cubic-bezier(.32,.72,0,1)"}); } };
  el.addEventListener("pointerup", end); el.addEventListener("pointercancel", end);
})();

/* ---- Kompakter Plan (Tipp auf die Linie) ---- */
var kvLegOpen = -1;
function kvPlanOpen(nf){ var P0 = $("kvPlan"); kvLegOpen = -1; P0.hidden = false; document.body.classList.add("kvp-on"); kvPlanRender(); var f = !nf && P0.querySelector(".kvp-st"); if(f) try { f.focus({preventScroll:true}); } catch(e){} }
function kvPlanClose(){ var P0 = $("kvPlan"); if(!P0 || P0.hidden) return; P0.hidden = true; P0.innerHTML = ""; P0._h = ""; document.body.classList.remove("kvp-on"); }
// Untertitel einer Zeile: Uhrzeit; bei Platzhaltern dazu die Zahl der Alternativen (Ziel beim Hineinziehen, Ferdinand 11.12.2026)
function kvSub(id, tm){ var p = P(id), t = tm || ""; if(p && p.k==="slot" && typeof slotAlts==="function"){ var n = slotAlts(id).length; t = (t ? t+" · " : "")+(n ? n+(n===1 ? " Alternative" : " Alternativen") : "Platzhalter"); }
  return t ? "<small>"+esc(t)+"</small>" : ""; }
function kvPlanRender(){
  var P0 = $("kvPlan"), s = kvStops(); if(!s){ kvPlanClose(); return; }
  var ro = isRO(), vw = isViewer(), LG = vw ? [] : dayLegs(cur), // Unterwegs (eigene Reise): Etappen mit Routen + Navigation (Ferdinand 08.12. 22:56); Beobachter sehen keine Routen
    nx = ro && !vw ? s.ids.filter(function(q){ return !T().done[q] && P(q).k!=="slot"; })[0] : null, h = "<button type=\"button\" class=\"kvp-x\" data-act=\"kvplanx\" aria-label=\"Plan schließen\">×</button>";
  // Ferdinand 08.12. 22:36 (Vorschlag 1): Tag-Kapsel oben öffnet mit einem Tipp den ganzen Plan bzw. das Tagebuch
  var dd = s.d && parseD(s.d.key), wl = ro ? "Tagebuch" : "Ganzer Plan";
  if(dd) h += "<button type=\"button\" class=\"kvp-day\" data-act=\"kvfull\" aria-label=\""+esc(s.d.title+" – "+wl+" öffnen")+"\"><i style=\"background:"+dayColor(s.d)+"\">"+s.d.n+"</i><b>"+esc(s.d.wd+" "+dd.getUTCDate()+". "+MON[dd.getUTCMonth()].slice(0, 3))+"</b><span>· "+wl+"</span>"+KVCHEV+"</button>";
  h += "<ol class=\"kvp\">";
  s.ids.forEach(function(id, i){ var p = P(id), dn = !!T().done[id], lbl = p.k==="slot" ? "" : stopNo(id, cur), tm = T().times && T().times[id];
    if(i > 0 && !vw){ var li = -1; LG.forEach(function(pr, j){ if(pr[1] && pr[1].id===id) li = j; });
      if(li > -1){ var lm = kvLegMins(LG[li][0], LG[li][1]), op = kvLegOpen===li;
        h += "<li class=\"kvp-leg"+(op && !ro ? " open" : "")+"\"><button type=\"button\" class=\"kvp-lb\" data-act=\""+(ro ? "kvlegm" : "kvleg")+"\" data-leg=\""+li+"\" aria-expanded=\""+op+"\" aria-label=\""+esc(LMNAME[lm.m]||"")+(lm.min ? ", "+lm.min+" Minuten" : "")+" – Verkehrsmittel ändern\">"+kvModeIco(lm.m)+"<span>"+(lm.min ? lm.min+" min" : "…")+"</span>"+CHEV+"</button>";
        if(op && !ro) h += "<div class=\"kvp-seg\" role=\"radiogroup\" aria-label=\"Verkehrsmittel\">"+LMSEG.map(function(x){ var on = lmSegOf(lm.m)===x[0];
          return "<button type=\"button\" role=\"radio\" data-act=\"lmode\" data-seg=\"1\" data-leg=\""+li+"\" data-mode=\""+x[0]+"\" aria-checked=\""+on+"\" aria-label=\""+x[1]+"\">"+kvModeIco(x[0])+"<small>"+esc(x[1])+"</small></button>"; }).join("")+"</div>";
        h += "</li>"; } }
    h += "<li class=\"kvp-r"+(dn ? " dn" : "")+"\" data-id=\""+id+"\"><button type=\"button\" class=\"kvp-st\" data-act=\"kvgo\" data-id=\""+id+"\" style=\"--dc:"+dayColor(s.d)+"\"><span class=\"kvp-n"+(p.k==="slot" ? " slot" : "")+"\">"+(dn ? KVCHK : lbl || "·")+"</span><span class=\"kvp-t\"><b>"+esc(p.n || "Ort")+"</b>"+kvSub(id, tm)+"</span></button>"+(ro && !vw && hasLoc(p) ? "<button type=\"button\" class=\"kvp-go"+(id===nx ? " nx" : "")+"\" data-act=\"kvnav\" data-id=\""+id+"\" aria-label=\"Navigation zu "+esc(p.n || "Ort")+" starten\">"+NAVGOICO+"</button>" : "")+"</li>";
  });
  h += "</ol>"+(ro ? "" : "<button type=\"button\" class=\"kvp-add\" data-act=\"dayadd\">"+ic("plus")+"<span>Ort hinzufügen</span></button>");
  if(P0._h!==h){ var sc = P0.querySelector(".kvp"), st = sc ? sc.scrollTop : 0; P0._h = h; P0.innerHTML = h; var sc2 = P0.querySelector(".kvp"); if(sc2) sc2.scrollTop = st; }
  if(document.body.classList.contains("kvdrag") && P0.style.top) return; // beim Ziehen steht der Plan still (sonst springt er mit jeder Höhenänderung)
  var sp = kvSpace(true), ln = $("kvLine"), mh = Math.round(sp.bot - sp.top - 20);
  P0.style.maxHeight = mh+"px";
  var y = ln && !ln.hidden ? Math.round(ln.getBoundingClientRect().top + ln.offsetHeight/2 - P0.offsetHeight/2) : sp.top + 10;
  P0.style.top = Math.max(Math.round(sp.top + 8), Math.min(y, Math.round(sp.bot - P0.offsetHeight - 8)))+"px";
}

/* ---- Unten: Suche · Gemerkt · Tagebuch ---- */
function kvDayLbl(){ return zsOn() ? "Orte" : !isRO() ? "Plan" : "Tagebuch"; }
function kvBarRender(){
  var w = $("kvWish"), b = $("sheetOpen"); if(!w || !b) return;
  var nW = !zsOn() && !noTrip() && !isRO() ? wishes().length : 0, n = $("kvWn"), canW = !zsOn() && !noTrip() && !isRO();
  if(w.hidden===canW) w.hidden = !canW;
  if(n && n.textContent!==(nW ? String(nW) : "")){ n.textContent = nW ? String(nW) : ""; n.hidden = !nW; }
  var bl = kvDayLbl()+" öffnen"; if(b.getAttribute("aria-label")!==bl){ b.setAttribute("aria-label", bl); b.title = kvDayLbl(); }
}
function kvWhich(){ // welcher der drei Bereiche ist offen?
  if(KVSR) return sheetState!=="min" && !desktop.matches ? "s" : "";
  if(!$("srchPop").hidden && $("srchPop").classList.contains("srsh")) return "s";
  if(sheetState!=="min" && !desktop.matches) return sheetTab==="wish" ? "w" : "d";
  return "";
}
// Tastatur für ein Feld in Suche oder Gemerkt/Plan: Bereich bleibt in der hohen Stufe, Kopfleiste und Auswahl bleiben stehen
function kvKbIn(){ var a = document.activeElement; return !!(a && a.closest && kvCapOn() && (a.closest("#srchPop") || a.closest("#sheet"))); }
/* Abdunkeln (Ferdinand 09.12.2026, gewählt „Nur ganz hoch abdunkeln“): halbhoch bleibt die Karte bei Suche, Gemerkt und Plan klar,
   in der hohen Stufe liegt bei allen dreien derselbe leichte Schleier (#kvDim) über der Karte – unter Tageslinie, Kartenknöpfen, Kopfleiste und Bereich. */
function kvDimSync(w){
  var on = !!w && kvCapOn() && !document.body.classList.contains("profopen") && !document.body.classList.contains("navon") && (w==="s" && !KVSR ? $("srchPop").classList.contains("kv-hi") : sheetState==="full");
  var d = $("kvDim"); if(!d){ if(!on) return; d = document.createElement("div"); d.id = "kvDim"; d.className = "kvdim"; d.setAttribute("aria-hidden", "true"); document.body.appendChild(d); }
  if(d.classList.contains("on")!==on) d.classList.toggle("on", on);
}
function kvSelRender(){
  var el = $("kvSel"); if(!el) return; var w = kv() ? kvWhich() : ""; kvDimSync(w);
  var bc = document.body.classList, hide = !w || bc.contains("profopen") || bc.contains("navon") || (bc.contains("kb") && isTypeField(document.activeElement) && !kvKbIn()) || (w==="d" && tab==="trip") || !$("catPop").hidden || !$("tripPop").hidden || !$("acctPop").hidden || !$("jPop").hidden || !$("card").hidden || (w==="d" && bc.contains("sheetfull") && !bc.contains("kvcap"));
  if(document.body.classList.contains("kvsel-on")===hide) document.body.classList.toggle("kvsel-on", !hide);
  if(hide){ if(!el.hidden){ el.hidden = true; } return; }
  var canW = !zsOn() && !noTrip() && !isRO(), it = function(k, ico, lbl){ var on = w===k; return "<button type=\"button\" role=\"tab\" data-act=\"kvsel\" data-k=\""+k+"\" aria-selected=\""+on+"\" aria-label=\""+lbl+"\""+(on ? " class=\"on\"" : "")+">"+ico+(on ? "<span>"+lbl+"</span>" : "")+"</button>"; };
  var h = it("s", SRLUPE, "Suche")+(canW ? it("w", KVMARK, "Gemerkt") : "")+(zsOn()===BRW ? "" : it("d", KVBOOK, kvDayLbl()));
  if(el._h!==h){ el._h = h; el.innerHTML = h; }
  if(el.hidden) el.hidden = false;
  kvSelPlace();
}
/* Mitläufer des Bereichs (Ferdinand 09.12.2026, Punkt 1 „Suche und Tagesplan öffnen ruckelt“): Auswahl-Kapsel und Kartenknöpfe folgten dem
   einfahrenden Bereich Bild für Bild per top/bottom (Hauptfaden, hinkt dem per transform fahrenden Bereich hinterher), die Kartenknöpfe sprangen
   sogar sofort an die Endlage. Jetzt: Endlage einmal setzen und per transform mit derselben Dauer, Kurve und Startzeit wie der Bereich gleiten
   (BEWEGUNG.md Block 1 Nr. 5/6, Block 2 Nr. 1). KVRIDE gilt, solange der Bereich nach einem setSheet fährt (nicht beim Ziehen mit dem Finger). */
var KVRIDE = null;
// Mitfahrt gilt, solange die Fahrt des Bereichs WIRKLICH läuft: nach langem ersten Bild beginnt sie später als geplant (Ende = Startzeit der Transition + Dauer)
function kvRideTr(){ return sheet.getAnimations ? sheet.getAnimations().filter(function(x){ return x.transitionProperty==="transform" && x.playState==="running"; })[0] : null; }
function kvRideOn(){ return !!KVRIDE && (performance.now() < KVRIDE.end || !!kvRideTr()); }
function kvRideAnim(el, dy){ if(!KVRIDE || Math.abs(dy) < 1 || !el.animate) return;
  // über „translate“, nicht „transform“: die Kapsel ist per transform:translateX(-50%) mittig – ein transform-Keyframe ersetzte das,
  // sie fuhr rechtsbündig mit und sprang am Ende in die Mitte (Ferdinand 09.12.2026 20:57, v983–v991)
  var a = el.animate([{translate:"0 "+dy.toFixed(1)+"px"}, {translate:"0 0"}], {duration:KVRIDE.dur*1000, easing:($("sheet") && $("sheet").style.transitionTimingFunction) || EASE.sheet});   // gleiche Kurve wie der Bereich (Feder, 10.12.)
  el._ra = a; var R = KVRIDE, tr = kvRideTr();   // gleiche Startzeit wie die Fahrt des Bereichs
  if(tr && tr.ready) tr.ready.then(function(){ try { if(tr.startTime!=null){ R.end = Math.max(R.end, tr.startTime + R.dur*1000 + 40); if(a.playState==="running") a.startTime = tr.startTime; } } catch(e){} }, function(){}); }
(function(){ var a0 = applySheet; applySheet = function(){ var r = a0.apply(this, arguments);
  if(kv() && !desktop.matches && !reduceMotion){ var dur = parseFloat(sheet.style.transitionDuration) || 0, m = /,\s*(-?[\d.]+)px/.exec(sheet.style.transform);
    if(dur > 0 && m){ var cs = getComputedStyle(sheet).transform, m42 = 0; try { m42 = cs && cs!=="none" ? new DOMMatrix(cs).m42 : 0; } catch(e){}
      KVRIDE = {end:performance.now() + dur*1000 + 40, dur:dur, top:sheet.getBoundingClientRect().top - m42 + parseFloat(m[1])}; } }
  return r; }; })();
function kvSelPlace(){
  var el = $("kvSel"); if(!el || el.hidden) return; var w = kvWhich(), top = 0;
  if(w && w!=="s" || KVSR) if(kvRideOn()){ var ye = Math.max(Math.round(safeTop() + 6), Math.round(KVRIDE.top - el.offsetHeight - 10));
    if(el._ry===KVRIDE && el._y===ye) return;
    var yc = Math.round($("sheet").getBoundingClientRect().top - el.offsetHeight - 10); el._ry = KVRIDE;
    if(el.classList.contains("kv-no")) el.classList.remove("kv-no");
    if(el._y!==ye){ el._y = ye; el.style.top = ye+"px"; } kvRideAnim(el, yc - ye); return; }
  if(el._ra){ try { el._ra.cancel(); } catch(e){} el._ra = null; el._ry = null; }   // Mitfahrt vorbei: nie Rest-transform über neuer Lage
  if(w==="s" && !KVSR){ var c = $("srchPop").querySelector(".ag-card"); top = c ? c.getBoundingClientRect().top : 0; }
  else if(w){ top = $("sheet").getBoundingClientRect().top; }
  var y = Math.round(top - el.offsetHeight - 10), lim = Math.round(safeTop() + 6);
  // kein Platz über dem Bereich (ganz hoch gezogen): Kapsel tritt zurück statt Inhalt zu verdecken
  var no = y < lim; if(el.classList.contains("kv-no")!==no) el.classList.toggle("kv-no", no); y = Math.max(lim, y);
  if(el._y!==y){ el._y = y; el.style.top = y+"px"; }
}
var kvRaf = 0, kvWart = 0;
function kvZu(){ return profOpen || lsPage || dcPage || ntPage || gsPage || chPage; }
// Suche wie Gemerkt/Plan (Entwurf A, Ferdinand 08.12.2026): Kartenknöpfe folgen der Oberkante der Suche (auch beim Einfahren/Ziehen), ohne Platz weichen sie
function kvSrMini(el){ var p = el.parentNode; if(!kv() || !p.classList.contains("kv-hi")) return 0; p.classList.remove("kv-hi"); var h = el.offsetHeight; p.classList.add("kv-hi"); return h; }
function kvSrchTop(){ var sq = $("srchPop"), sc = kv() && !KVSR && sq && !sq.hidden && sq.querySelector(".ag-card"); if(!sc) return 0; var r = sc.getBoundingClientRect(); return r.height ? r.top : 0; }
function kvCtrlSync(){
  var c = $("ctrl"), sq = $("srchPop"), sc = !KVSR && sq && !sq.hidden && sq.querySelector(".ag-card"); if(!c || !sc || document.body.classList.contains("navon")) return;
  var r = sc.getBoundingClientRect(); if(!r.height) return;
  if(map && typeof globePad==="function") globePad(map.getZoom()); // Globus-Versatz nach der Oberkante der Suche (sonst springt die Karte beim Umschalten)
  var H = window.innerHeight, nb = Math.round(Math.max(sheetVisible(), H - r.top) + 10), hide = H - nb - c.offsetHeight < topEdge() + 8;
  if(c.style.bottom!==nb+"px"){ c.style.top = "auto"; c.style.bottom = nb+"px"; }
  if((c.style.visibility==="hidden")!==hide) c.style.visibility = hide ? "hidden" : "";
}
function kvLoop(){ // folgt dem Bereich beim Ziehen/Einfahren (nur solange einer offen ist)
  if(kvRaf) return; clearTimeout(kvWart); kvWart = 0; var n = 0;
  var f = function(){ kvRaf = 0; kvSelRender(); kvCtrlSync();
    // Karte von einer anderen Seite verdeckt (Liste, Entdecken, Chats, Mitteilungen, Suche, Profil): dort bewegt sich nichts – 4× statt 60× je Sekunde
    // nachsehen (Akku, 31.12.2026); beim Verlassen der Seite startet navActive() sofort wieder den vollen Takt
    if(kvZu() && kvWhich()){ kvWart = setTimeout(f, 250); return; }
    if(kvWhich() || n++ < 30) kvRaf = requestAnimationFrame(f); };
  kvRaf = requestAnimationFrame(f);
}
// Ferdinand 08.12. 21:53: Umschalten über die schwebende Auswahl wechselt nur den Inhalt – kein Zu- und Auffahren, alle drei auf gleicher Höhe (Suche ohne Tastatur = halbhoch wie das Blatt)
function kvSheetNow(s){ sheet.style.transition = "none"; setSheet(s); void sheet.offsetHeight; sheet.style.transition = ""; }
function kvOpen(k){
  var from = kvWhich(), sw = !!from && from!==k, sp = $("srchPop"), hi = from==="s" ? sp.classList.contains("kv-hi") : sheetState==="full"; // Höhe beim Umschalten mitnehmen
  if(k==="s"){ if(from==="s") return; closeMenus();
    if(kvCapOn()){ openSearch(false); kvLoop(); return; } // Suche im selben Bereich: Höhe bleibt, nur der Inhalt wechselt
    sp.classList.toggle("kv-sw", sw); sp.classList.toggle("kv-hi", sw && hi); // bleiben bis zum Schließen (Entfernen würde die Einfahr-Animation neu starten)
    if(sheetState!=="min"){ if(sw) kvSheetNow("min"); else setSheet("min"); } openSearch(false); }
  else {
    if(!sp.hidden) closeSearch(true);
    tab = k==="w" ? "wish" : "day"; if(tab==="day" && typeof setDView==="function" && dViewOf()==="j" && !isRO()) setDView("p");
    renderSheet(); if(sheetState==="min" || sheetState==="peek"){ if(sw) kvSheetNow(hi ? "full" : "mid"); else setSheet("mid"); }
  }
  kvLoop();
}

/* ---- Plus: Fächer mit Foto, Mediathek, Standort; Hintergrund tritt zurück ---- */
var KVFAN = [["camshot", "Foto"], ["libpick", "Mediathek"], ["locset", "Standort"], ["kstquick", "Ausgabe"]]; // „Ort“ entfällt (Ferdinand 08.12. 23:11: öffnet nur die Suche, die unten schon da ist)
function kvFan(){
  var m = $("addMenu"), b = $("k2add"); if(!m || !b || !b.offsetHeight) return;
  var r = b.getBoundingClientRect(), cx = r.left + r.width/2, cy = r.top + r.height/2;
  var src = {}; Array.prototype.forEach.call(m.querySelectorAll("button[data-act]"), function(x){ src[x.getAttribute("data-act")] = x.querySelector(".ai").innerHTML; });
  var F = KVFAN.filter(function(f){ return src[f[0]]; }), n = F.length;
  m.innerHTML = F.map(function(f, i){ return "<button type=\"button\" data-act=\""+f[0]+"\" style=\"--fd:"+(i*35)+"ms\"><span class=\"ai\">"+src[f[0]]+"</span><span class=\"kvf-l\">"+f[1]+"</span></button>"; }).join("")+
    "<button type=\"button\" class=\"kvf-x\" data-act=\"addclose\" aria-label=\"Schließen\">"+ic("plus")+"</button>";
  m.classList.add("kvfan"); m.style.left = Math.round(cx)+"px"; m.style.top = Math.round(cy)+"px"; m.style.right = m.style.bottom = "auto";
  kvFanPlace(m, n, cx);
  if(!$("kvScrim")){ var sc = document.createElement("div"); sc.id = "kvScrim"; sc.className = "kvscrim"; document.body.insertBefore(sc, m); }
  document.body.classList.add("kvfan-on");
}
/* Ferdinand 08.12. 22:45: Knöpfe gleichmäßig auf dem Viertelkreis (gleiche Winkel), Beschriftung darf nie einen anderen Knopf oder Text
   berühren: kleinsten Radius suchen, bei dem alle Knopf- und Textflächen frei bleiben. 23:53 (Entwurf 4): Text gerade OBEN LINKS neben dem
   Knopf – oben (90°) deutlich höher, ganz links (180°) auf Knopfhöhe; Lage je Winkel: kvFanLbl. */
var KVF_D = 54, KVF_LH = 18, KVF_PAD = 10;
function kvFanLbl(deg){ var t = (180 - deg)/90; return {x:-36 - 10*Math.sin(2*(deg - 90)*Math.PI/180), y:-(2 + 38*t)}; } // rechter Rand / Mitte des Textes, ab Knopfmitte
function kvFanRects(R, W, n){
  var out = [{l:-26, t:-26, r:26, b:26}];
  for(var i = 0; i < n; i++){ var deg = 90 + (n > 1 ? 90*i/(n-1) : 0), a = deg*Math.PI/180, x = Math.cos(a)*R, y = -Math.sin(a)*R, h = KVF_D/2, o = kvFanLbl(deg);
    out.push({l:x-h, t:y-h, r:x+h, b:y+h, x:x, y:y, lx:o.x, ly:o.y}, {l:x+o.x-W[i], t:y+o.y-KVF_LH/2, r:x+o.x, b:y+o.y+KVF_LH/2}); }
  return out;
}
function kvFanFree(rs, cx){
  for(var i = 0; i < rs.length; i++){ if(rs[i].l + cx < 8) return false;
    for(var j = i+1; j < rs.length; j++){ var a = rs[i], c = rs[j]; if(i % 2 && j===i+1) continue; // Knopf und eigene Beschriftung
      if(a.l < c.r + KVF_PAD && c.l < a.r + KVF_PAD && a.t < c.b + KVF_PAD && c.t < a.b + KVF_PAD) return false; } }
  return true;
}
function kvFanPlace(m, n, cx){
  var bs = m.querySelectorAll("button[data-act]:not(.kvf-x)"), W = Array.prototype.map.call(bs, function(b){ var l = b.querySelector(".kvf-l"); return l ? Math.ceil(l.getBoundingClientRect().width) : 60; });
  var R = 140, rs;
  for(; R < 240; R += 4){ rs = kvFanRects(R, W, n); if(kvFanFree(rs, cx)) break; }
  rs = kvFanRects(R, W, n);
  Array.prototype.forEach.call(bs, function(b, i){ var c = rs[1+2*i]; b.style.setProperty("--fx", Math.round(c.x)+"px"); b.style.setProperty("--fy", Math.round(c.y)+"px"); b.style.setProperty("--lx", Math.round(c.lx)+"px"); b.style.setProperty("--ly", Math.round(c.ly)+"px"); });
  m.setAttribute("data-r", R);
}
function kvFanOff(){ var m = $("addMenu"); if(m) m.classList.remove("kvfan"); var sc = $("kvScrim"); if(sc) sc.remove(); document.body.classList.remove("kvfan-on"); }
// Standort setzen öffnet einen Bereich von unten (locStart schließt den Fächer)

/* ---- Punkte von der Karte in die Linie ziehen (gedrückt halten, mv in 10-karte.js) ----
   Ferdinand 08.12.: muss „richtig smooth und einfach“ gehen. Ziehbar: Wunschorte, Stopps anderer Tage (werden verschoben), Stopps des Tages
   (umsortieren), Orte der Karte/Suchtreffer (id "poi", werden gemerkt und eingeplant). Beim Ziehen leuchtet die Linie, die Kreise rücken an der
   Ablagestelle auseinander, über „+n“ kurz verweilen blättert weiter. */
var kvPoi = null, kvHov = null;
function kvBase(){ return kv() && !isRO() && !zsOn() && !allOn() && !!dayByKey(cur); }
function kvCanPlan(id){ if(!kvBase()) return false; if(id==="poi") return !!(kvPoi && hasLoc(kvPoi)); var p = P(id); return !!p && p.k!=="hotel"; }
function kvDropRect(){ var a = [$("kvPlan"), $("kvLine")].filter(function(e){ return e && !e.hidden && e.offsetHeight; })[0]; return a ? {el:a, r:a.getBoundingClientRect()} : null; }
function kvIn(d, x, y){ return !!d && x >= d.r.left - 30 && x <= d.r.right + 70 && y >= d.r.top - 36 && y <= d.r.bottom + 36; }
// Lage der Einträge ohne den Versatz, den das Auseinanderrücken gerade setzt (data-kvdy)
// Ruhige Lage (Ferdinand 22:44): aus offsetTop, das Verschiebungen (transform) und laufende Übergänge NICHT kennt – so wirkt das
// Auseinanderrücken nie auf die Entscheidung zurück (vorher: Lage mitten im Übergang gemessen → Lücke sprang hin und her)
function kvItems(el, skip){ return Array.prototype.filter.call(el.querySelectorAll(".kv-st[data-id],.kvp-r[data-id]"), function(b){ return b.getAttribute("data-id")!==skip; }).map(function(b){
  var op = b.offsetParent || el, r = op.getBoundingClientRect(), t = r.top + (op.clientTop || 0) + b.offsetTop - (op.scrollTop || 0); return {b:b, id:b.getAttribute("data-id"), top:t, bot:t + b.offsetHeight}; }); }
function kvGap(y, it){ for(var i = 0; i < it.length; i++){ if(y < (it[i].top + it[i].bot)/2) return i; } return it.length; }
function kvDropIdx(y, el, skip, g0){ // Stelle in ord(cur) ohne den gezogenen Punkt (g0: gerade gezeigte Lücke)
  var o = ord(cur).filter(function(x){ return x!==skip; }), it = kvItems(el, skip), g = g0!=null && g0 <= it.length ? g0 : kvGap(y, it);
  if(g < it.length){ var at = o.indexOf(it[g].id); if(at > -1) return at; }
  var li = it.length ? o.indexOf(it[it.length - 1].id) : -1; return li > -1 ? li + 1 : o.length;
}
/* Ferdinand 08.12. 21:27: Beim Hineinziehen verschwand der Punkt unter dem Finger. Jetzt: Sobald der Finger die Linie erreicht, geht der kompakte
   Plan auf (wie beim Antippen). Der Ort schwebt als Karte ÜBER der Fingerspitze (KVLIFT), die Einträge rücken an dieser Stelle auseinander –
   was man sieht, ist genau, wo er landet. Am Rand der Liste rollt sie mit. Nach dem Ablegen leuchtet der neue Stopp kurz, der Plan schließt sich. */
var kvMute = false, KVLIFT = 52, kvLiftY = 52, KVGAP = 46, KVHYS = 10, kvAuto = false, kvAutoT = 0, kvG = null, kvEdge = 0;
function kvDragOn(on){ document.body.classList.toggle("kvdrag", !!on); var s = on && kvStops(); if(s) document.body.style.setProperty("--dc", dayColor(s.d)); else document.body.style.removeProperty("--dc"); }
function kvLiftCard(id){ var c = $("kvLift"); if(c && c.getAttribute("data-id")===id) return c;
  if(!c){ c = document.createElement("div"); c.id = "kvLift"; c.className = "kvlift"; c.setAttribute("aria-hidden", "true"); document.body.appendChild(c); }
  var p = id==="poi" ? kvPoi : P(id), s = kvStops(); c.setAttribute("data-id", id);
  c.innerHTML = "<span class=\"kvl-n\" style=\"--dc:"+(s ? dayColor(s.d) : "var(--accent)")+"\">"+ic("plus")+"</span><span class=\"kvl-t\"><b>"+esc((p && p.n) || "Ort")+"</b><small>"+esc(id==="poi" ? "Neu einplanen" : dayOf(id)===cur ? "Umsortieren" : dayOf(id) ? "Von "+(dayByKey(dayOf(id)) || {}).lbl : "Aus Gemerkt")+"</small></span>";
  return c; }
function kvGapClear(){ Array.prototype.forEach.call(document.querySelectorAll("[data-kvdy]"), function(e){ e.removeAttribute("data-kvdy"); e.style.transform = ""; });
  Array.prototype.forEach.call(document.querySelectorAll(".kv-hole"), function(e){ e.classList.remove("kv-hole"); });
  Array.prototype.forEach.call(document.querySelectorAll(".kv-dragged"), function(e){ e.classList.remove("kv-dragged"); }); }
function kvDropOff(){ kvGapClear(); kvG = null; Array.prototype.forEach.call(document.querySelectorAll(".kv-slothit"), function(e){ e.classList.remove("kv-slothit"); }); var c = $("kvLift"); if(c) c.remove(); var bar = $("kvDropBar"); if(bar) bar.remove();
  [$("kvLine"), $("kvPlan")].forEach(function(e){ if(e) e.classList.remove("kvdrop"); }); document.body.classList.remove("kvover"); }
/* Ort der offenen Leiste verschieben wie Listen in iOS (Ferdinand 19.12.2026, IMG_3530/3531): der eigene Platz (Zeile + Etappe davor)
   bleibt leer (.kv-hole), die Einträge zwischen alter Stelle und Lücke rücken um genau seine Höhe hoch bzw. runter; beim Anheben rückt nichts. */
function kvRowShift(lis, it, id, g){
  var own = lis.filter(function(e){ return e.getAttribute && e.getAttribute("data-id")===id; })[0]; if(!own) return false;
  var k = lis.indexOf(own), b0 = k > 0 && lis[k-1].classList.contains("kvp-leg") ? k - 1 : k, nx = lis[k + 1];
  var h = nx ? nx.offsetTop - lis[b0].offsetTop : own.offsetTop + own.offsetHeight - lis[b0].offsetTop;
  var qi = it.filter(function(o){ return lis.indexOf(o.b) < k; }).length, dys = lis.map(function(){ return 0; });
  it.forEach(function(o, j){ var dy = j < qi && j >= g ? h : j >= qi && j < g ? -h : 0; if(!dy) return; var m = lis.indexOf(o.b); dys[m] = dy;
    if(m > 0 && lis[m-1].classList.contains("kvp-leg") && (m - 1 < b0 || m - 1 > k)) dys[m-1] = dy; });
  lis.forEach(function(e, i){ e.classList.toggle("kv-hole", i >= b0 && i <= k); var dy = dys[i];
    if(+(e.getAttribute("data-kvdy") || 0)!==dy){ if(dy){ e.setAttribute("data-kvdy", dy); e.style.transform = "translateY("+dy+"px)"; } else { e.removeAttribute("data-kvdy"); e.style.transform = ""; } } });
  return true;
}
/* künftige Stopp-Nummer an der Lücke wie in der Leiste gezählt (stopNo): Platzhalter und Unterkünfte zählen nicht mit
   (Ferdinand 19.12.2026, IMG_3540: Stopp 7 zeigte beim Anheben „wird Stopp 8“, weil der Platzhalter davor mitgezählt wurde) */
function kvNoAt(it, g, id){ var q = id==="poi" ? null : P(id); if(q && (q.k==="slot" || q.k==="hotel")) return "·";
  var n = 1; for(var i = 0; i < Math.min(g, it.length); i++){ var p = P(it[i].id); if(p && (p.k==="slot" || p.k==="hotel")) continue; n++; } return String(n); }
function kvDropHint(x, y, id){
  if(!id || !kvCanPlan(id)){ kvDropOff(); return; }
  var d = kvDropRect(), on = kvIn(d, x, y);
  // an der Linie angekommen: den Plan öffnen (wie Antippen), dann wird er das Ziel
  if(on && d.el.id==="kvLine"){ clearTimeout(kvAutoT); kvAuto = true; kvPlanOpen(true); try { navigator.vibrate && navigator.vibrate(12); } catch(e){} d = kvDropRect(); on = kvIn(d, x, y); }
  if(!on || d.el.id!=="kvPlan"){ kvDropOff(); return; }
  var P0 = d.el, sc = P0.querySelector(".kvp"), yl = y - kvLiftY;
  // am Rand mitrollen – nur wenn die Liste wirklich länger ist und der Finger kurz am Rand verweilt (sonst rollt sie beim Halten unter dem Finger weg)
  if(sc && sc.scrollHeight - KVGAP > sc.clientHeight + 2){ var sr = sc.getBoundingClientRect(), edge = yl < sr.top + 22 ? -1 : yl > sr.bottom - 22 ? 1 : 0, now = Date.now();
    if(!edge) kvEdge = 0; else if(!kvEdge) kvEdge = now; else if(now - kvEdge > 280) sc.scrollTop += edge * 5; } else kvEdge = 0;
  P0.classList.add("kvdrop"); document.body.classList.add("kvover");
  var it = kvItems(P0, id), hs = kvSlotHit(yl, it, id);
  if(hs){ kvSlotHint(P0, d, kvLiftCard(id), id, hs, yl); return; }
  kvSlotMark(P0, ""); if(kvG && kvG.s) kvG = null;
  var g = kvGap(yl, it);
  // Ruhe: die Lücke wechselt erst, wenn der Finger die Grenze zwischen zwei Einträgen um KVHYS px überschritten hat
  // feste Entscheidungszone: liegt die Karte über der Mitte eines Stopps (mittlere Hälfte), bleibt die Lücke, wo sie war (davor oder danach)
  if(kvG && kvG.id===id && kvG.g!==g) it.some(function(o, i){ var h = o.bot - o.top; if(yl >= o.top + h*.25 && yl <= o.bot - h*.25){ if(kvG.g===i || kvG.g===i + 1) g = kvG.g; return true; } return false; });
  if(kvG && kvG.id===id && kvG.g!==g && kvG.g <= it.length){ var a = Math.min(g, kvG.g), b2 = Math.max(g, kvG.g), lo = it[a] ? (it[a].top + it[a].bot)/2 : null, hi = it[b2 - 1] ? (it[b2 - 1].top + it[b2 - 1].bot)/2 : null;
    var bd = g > kvG.g ? hi : lo; if(bd!=null && Math.abs(yl - bd) < KVHYS) g = kvG.g; }
  if(!kvG || kvG.id!==id || kvG.g!==g){ kvG = {id:id, g:g}; try { navigator.vibrate && navigator.vibrate(6); } catch(e){} }
  var dr = P0.querySelector(".kvp-r[data-id=\""+id+"\"]"); if(dr) dr.classList.add("kv-dragged");
  // ab der Lücke rückt alles (Stopps und Etappen dazwischen) nach unten
  var lis = sc ? Array.prototype.slice.call(sc.children) : [], from = lis.length;
  var rs = !!(KVRD && KVRD.id===id && kvRowShift(lis, it, id, g));
  if(!rs && g < it.length){ var li = it[g].b, k = lis.indexOf(li); if(k > 0 && lis[k-1].classList.contains("kvp-leg")) k--; from = k; }
  if(!rs) lis.forEach(function(e, i){ var dy = i >= from ? KVGAP : 0; if(+(e.getAttribute("data-kvdy") || 0)!==dy){ if(dy){ e.setAttribute("data-kvdy", dy); e.style.transform = "translateY("+dy+"px)"; } else { e.removeAttribute("data-kvdy"); e.style.transform = ""; } } });
  var c = kvLiftCard(id);
  // B „Tagesfarbe“ (Ferdinand 08.12. 22:23): Plan zart in der Tagesfarbe, die Karte zeigt die künftige Nummer
  var ks = kvStops(), dc = ks ? dayColor(ks.d) : ""; if(dc && P0.style.getPropertyValue("--dc")!==dc){ P0.style.setProperty("--dc", dc); c.style.setProperty("--dc", dc); }
  var nn = c.querySelector(".kvl-n"), sm = c.querySelector(".kvl-t small"), nt = kvNoAt(it, g, id); if(nn && nn.classList.contains("alt")){ nn.classList.remove("alt"); nn.textContent = ""; } if(nn && nn.textContent!==nt){ nn.textContent = nt; if(sm) sm.textContent = nt==="·" ? "Umsortieren" : "wird Stopp "+nt; }
  c.style.left = Math.round(d.r.left + 6)+"px"; c.style.width = Math.round(d.r.width - 12)+"px";
  // Karte folgt dem Finger 1:1 (Ferdinand 09.12.2026, Punkt 4: vorher rastete sie in der Lücke ein und sprang erst beim Wechsel der Stelle);
  // nur die Einträge gleiten an der passenden Stelle sanft beiseite (wie beim Sortieren im Tagesplan-Bereich)
  var gy = yl - 22;
  c.style.transform = "translate3d(0,"+Math.round(Math.max(d.r.top - 30, Math.min(d.r.bottom - 14, gy)))+"px,0)"; // nur grob in der Leiste halten (ganze Fläche, nicht nur die Liste)
  if(!c.classList.contains("kvl-on")) requestAnimationFrame(function(){ c.classList.add("kvl-on"); });
}
/* Ort auf einen Platzhalter der Leiste ziehen = Alternative dafür (Ferdinand 11.12.2026). Ziel ist die mittlere Hälfte einer Platzhalter-Zeile
   (wie die Ruhezone beim Einsortieren); dann rückt nichts auseinander, die Zeile leuchtet gestrichelt in Tagesfarbe, die Karte sagt „Alternative für …“.
   Als Alternative ziehbar: Orte der Karte/Suchtreffer und noch nicht eingeplante Orte (Gemerkt) – Stopps werden weiter nur umsortiert. */
function kvSlotCan(id){ if(id==="poi") return !!(kvPoi && hasLoc(kvPoi)); var p = P(id); return !!p && p.k!=="slot" && p.k!=="hotel" && !p.of && !dayOf(id); }
function kvSlotHit(yl, it, id){ if(typeof isSlot!=="function" || !kvSlotCan(id)) return "";
  for(var i = 0; i < it.length; i++){ var o = it[i], h = o.bot - o.top; if(isSlot(o.id) && yl >= o.top + h*.25 && yl <= o.bot - h*.25) return o.id; } return ""; }
function kvSlotMark(P0, sid){ Array.prototype.forEach.call(P0.querySelectorAll(".kvp-r.kv-slothit"), function(e){ if(e.getAttribute("data-id")!==sid) e.classList.remove("kv-slothit"); });
  var r = sid && P0.querySelector(".kvp-r[data-id='"+sid+"']"); if(r && !r.classList.contains("kv-slothit")) r.classList.add("kv-slothit"); }
function kvSlotHint(P0, d, c, id, sid, yl){
  kvGapClear(); var dr = P0.querySelector(".kvp-r[data-id='"+id+"']"); if(dr) dr.classList.add("kv-dragged");
  if(!kvG || kvG.s!==sid){ kvG = {id:id, g:-1, s:sid}; try { navigator.vibrate && navigator.vibrate(10); } catch(e){} }
  kvSlotMark(P0, sid);
  var ks = kvStops(), dc = ks ? dayColor(ks.d) : ""; if(dc){ P0.style.setProperty("--dc", dc); c.style.setProperty("--dc", dc); }
  var nn = c.querySelector(".kvl-n"), sm = c.querySelector(".kvl-t small"), t = "Alternative für „"+((P(sid) || {}).n || "Platzhalter")+"“";
  if(nn && !nn.classList.contains("alt")){ nn.classList.add("alt"); nn.innerHTML = ic("plus"); } if(sm && sm.textContent!==t) sm.textContent = t;
  c.style.left = Math.round(d.r.left + 6)+"px"; c.style.width = Math.round(d.r.width - 12)+"px";
  c.style.transform = "translate3d(0,"+Math.round(Math.max(d.r.top - 30, Math.min(d.r.bottom - 14, yl - 22)))+"px,0)";
  if(!c.classList.contains("kvl-on")) requestAnimationFrame(function(){ c.classList.add("kvl-on"); });
}
function kvDropAt(x, y, id){
  var d = kvDropRect(); if(!d || !kvCanPlan(id) || !kvIn(d, x, y)){ kvDropEnd(false); return false; }
  if(kvG && kvG.id===id && kvG.s && isSlot(kvG.s) && kvSlotCan(id)){ var sid = kvG.s; kvGapClear(); kvG = null; undoSnap = snapshot(); SLOTADD = sid; SLOTQ = 1; kvMute = true;
    try { if(id==="poi"){ poiSel = kvPoi; kvPoi = null; poiAdd("wish", null, cur); select(null); } else slotAfterAdd(id); } finally { kvMute = false; SLOTADD = ""; SLOTQ = 0; }
    kvOff = null; dirty(); renderAll(); kvDropEnd(true, sid); return true; }
  var yl = d.el.id==="kvPlan" ? y - kvLiftY : y, at = kvDropIdx(yl, d.el, id, kvG && kvG.id===id ? kvG.g : null);
  kvGapClear(); kvMute = true; // Ferdinand 08.12. 22:02: keine Meldung „… ist jetzt Stopp n“ – das Aufleuchten im Plan reicht
  try {
  if(id==="poi"){ poiSel = kvPoi; kvPoi = null; poiAdd("day", at, cur); id = sel; select(null); }
  else { var p = P(id), from = dayOf(id);
    if(!from){ plan(id, cur, at); }
    else if(!(from===cur && ord(from).indexOf(id)===at)){
      undoSnap = snapshot(); T().order[from] = ord(from).filter(function(q){ return q!==id; }); ord(cur).splice(Math.max(0, Math.min(at, ord(cur).length)), 0, id);
      save(); toast(from===cur ? (p.n||"Ort")+" ist jetzt Stopp "+stopNo(id, cur) : (p.n||"Ort")+" verschoben von "+dayByKey(from).lbl+" auf "+dayByKey(cur).lbl+" (Stopp "+stopNo(id, cur)+")", true); } }
  } finally { kvMute = false; }
  kvOff = null; dirty(); renderAll(); // keine Ortskarte öffnen: der Plan zeigt den neuen Stopp
  kvDropEnd(true, id); return true;
}
// Ende des Ziehens: neuen Stopp kurz aufleuchten lassen; der beim Ziehen geöffnete Plan schließt sich danach von selbst
function kvDropEnd(ok, id){
  kvDropOff(); if(!kvAuto) return; kvAuto = false;
  if(!ok){ kvPlanClose(); return; }
  if(!$("kvPlan").hidden) kvPlanRender();
  var r = id && document.querySelector("#kvPlan .kvp-r[data-id=\""+id+"\"]"); if(r){ r.classList.add("kvp-new"); try { r.scrollIntoView({block:"nearest"}); } catch(e){} }
  clearTimeout(kvAutoT); kvAutoT = setTimeout(kvPlanClose, 1700);
}
document.addEventListener("pointerdown", function(e){ if(kvAutoT && e.target.closest && e.target.closest("#kvPlan")){ clearTimeout(kvAutoT); kvAutoT = 0; } }, true); // wer im Plan weitermacht, dem schließt er nicht unter dem Finger

// Ort der Karte / Suchtreffer unter dem Finger (für das Ziehen); setzt kvPoi
function kvPoiAt(x, y){ if(!kvBase()) return null;
  if(sel==="poi" && poiSel && hasLoc(poiSel)){ var q = pt(poiSel); if(Math.hypot(q[0]-x, q[1]-y) < 26){ kvPoi = poiSel; return "poi"; } }
  var f = typeof poiAt==="function" ? poiAt(x, y) : null; if(f && f.n){ kvPoi = f; return "poi"; } return null; }

/* ---- Orte in der offenen Tagesleiste verschieben (Ferdinand 09.12.2026, Punkt 5) ----
   Gedrückt halten (KVLP) hebt den Ort an; er schwebt dann genau wie beim Hineinziehen von der Karte als Karte über dem Finger (kvDropHint),
   die anderen Einträge gleiten an der passenden Stelle sanft beiseite. Loslassen in der Leiste = neue Stelle. Aus der Leiste herausgezogen
   zeigt die Karte „Loslassen: zurück in Gemerkt“; Loslassen nimmt den Ort aus dem Tag (Ferdinand 20.12.2026: kein Menü mehr; Platzhalter: löschen). */
var KVLP = 300, KVRD = null; // wie Punkte auf der Karte halten (mvStart nach 300 ms, Ferdinand 09.12.2026)
(function(){
  var lp = null, eat = 0;
  function row(t){ if(!t || !t.closest || !kvBase() || t.closest(".kvp-go,.kvp-x,.kvp-add,.kvp-lb,.kvp-seg")) return null;
    var r = t.closest("#kvPlan .kvp-r[data-id]"); return r && kvCanPlan(r.getAttribute("data-id")) ? r : null; }
  function lpStop(){ if(lp){ clearTimeout(lp.tm); if(lp.ring) lp.ring.remove(); } lp = null; }
  // gleiche Rückmeldung wie beim Halten eines Kartenpunkts: Leuchtring unter dem Finger (.lpring.mvring)
  function lpStart(r, x, y, pid){ lpStop(); var ring = document.createElement("div"); ring.className = "lpring mvring"; ring.style.left = x+"px"; ring.style.top = y+"px"; document.body.appendChild(ring);
    lp = {r:r, x:x, y:y, pid:pid, ring:ring, sc:(r.closest(".kvp") || {}).scrollTop || 0};
    lp.tm = setTimeout(function(){ var L = lp; lpStop(); if(!L || ((L.r.closest(".kvp") || {}).scrollTop || 0)!==L.sc) return; lift(L.r, L.x, L.y, L.pid); }, KVLP); }
  function lift(r, x, y, pid){ var id = r.getAttribute("data-id"); clearTimeout(kvAutoT); kvAutoT = 0;
    try { navigator.vibrate && navigator.vibrate(25); } catch(e){}
    // Ferdinand 19.12.2026 (IMG_3531): die Karte hebt genau an der Stelle der Zeile ab (Mitte auf Mitte), nicht 52 px höher
    var rb = (r.querySelector(".kvp-st") || r).getBoundingClientRect(); kvLiftY = y - (rb.top + rb.height/2);
    KVRD = {id:id, pid:pid, x:x, y:y, out:false}; eat = Date.now() + 600; kvDragOn(true); noSel(); move(x, y); }
  function outCard(x, y){ var c = kvLiftCard(KVRD.id), d = kvDropRect(); c.classList.add("kvl-out"); c.classList.add("kvl-on");
    var sm = c.querySelector(".kvl-t small"), tx = kvCanMerk(KVRD.id) ? "Loslassen: zurück in Gemerkt" : "Loslassen zum Löschen"; c.classList.toggle("kvl-del", !kvCanMerk(KVRD.id)); if(sm && sm.textContent!==tx) sm.textContent = tx;
    var w = d ? d.r.width - 12 : 260; c.style.width = Math.round(w)+"px"; c.style.left = Math.round(Math.max(6, Math.min(innerWidth - w - 6, x - w/2)))+"px";
    c.style.transform = "translate3d(0,"+Math.round(y - kvLiftY - 22)+"px,0)"; }
  function move(x, y){ if(!KVRD) return; KVRD.x = x; KVRD.y = y; var d = kvDropRect(), on = kvIn(d, x, y);
    if(on){ var c0 = $("kvLift"); if(c0 && KVRD.out){ c0.classList.remove("kvl-out"); c0.removeAttribute("data-id"); } KVRD.out = false; kvDropHint(x, y, KVRD.id); }
    else { if(!KVRD.out){ kvGapClear(); [$("kvPlan")].forEach(function(e){ if(e) e.classList.remove("kvdrop"); }); var dr = document.querySelector("#kvPlan .kvp-r[data-id=\""+KVRD.id+"\"]"); if(dr) dr.classList.add("kv-dragged"); }
      KVRD.out = true; kvG = null; outCard(x, y); } }
  function end(cancel){ var R = KVRD; if(!R) return; eat = Date.now() + 600;
    var fin = function(){ KVRD = null; kvDragOn(false); kvLiftY = KVLIFT; };
    if(cancel){ fin(); kvDropOff(); return; }
    if(!R.out){ kvDropAt(R.x, R.y, R.id); fin(); kvDropOff(); if(!$("kvPlan").hidden) kvPlanRender(); return; }
    fin(); kvDropOff(); kvRowOut(R.id); }
  /* Kein Menü mehr (Ferdinand 20.12.2026, ersetzt die Rückfrage von unten): Wischen wie im Tagesplan. Rechts → links = Löschen (mit Rückgängig),
     links → rechts = zurück in Gemerkt (mit Rückgängig; nicht bei erledigten Stopps und Platzhaltern, weiterer Besuch = „Besuch entfernen“).
     Herausziehen = zurück in Gemerkt; was nicht nach Gemerkt kann (Platzhalter), wird gelöscht. */
  function kvCanMerk(id){ var p = P(id); return !!p && p.k!=="slot"; }
  function kvRowOut(id){ if(kvCanMerk(id)){ unplan(id); renderAll(); } else deletePlace(id); }
  /* Die Zeile folgt dem Finger, dahinter steht, was passiert (gedämpft, über der Wisch-Schwelle kräftig: rot Löschen, blau Gemerkt);
     über die Schwelle (Hälfte oder Schwung, wischGo) gleitet sie ganz hinaus und es passiert sofort, sonst gleitet sie zurück. */
  var sw = null;
  function swMove(x, y){ var dx = x - sw.x; if(!sw.on){ if(Math.abs(dx) < 8 && Math.abs(y - sw.y) < 8) return false; if(Math.abs(dx) <= Math.abs(y - sw.y)){ sw = null; return false; }
      var id = sw.r.getAttribute("data-id"), p = P(id); sw.rt = kvCanMerk(id) && !T().done[id];
      if(dx > 0 && !sw.rt){ sw = null; return false; }
      sw.on = true; lpStop(); sw.r.classList.add("kvsw"); sw.r.setAttribute("data-swr", p && p.of ? "Besuch entfernen" : "Gemerkt"); sw.st.style.transition = "none"; }
    var now = performance.now(), d = sw.rt ? dx : Math.min(0, dx); sw.v = Math.abs(sw.lx - x) / Math.max(1, now - sw.lt); if((x - sw.lx) * d < 0) sw.v = 0; sw.lx = x; sw.lt = now;
    sw.dx = d; sw.st.style.transform = "translate3d("+d.toFixed(1)+"px,0,0)"; sw.r.classList.toggle("kvsw-r", d > 0); sw.r.classList.toggle("far", Math.abs(d) > sw.r.offsetWidth * WISCH.half); return true; }
  function swEnd(){ var S0 = sw; sw = null; if(!S0 || !S0.on) return; eat = Date.now() + 400;
    var w = S0.r.offsetWidth, id = S0.r.getAttribute("data-id");
    if(wischGo(Math.abs(S0.dx), w, S0.v)){ var rt = S0.dx > 0; S0.r.classList.add("far"); S0.st.style.transition = "transform .2s "+EASE.sheet; S0.st.style.transform = "translate3d("+(rt ? w : -w)+"px,0,0)";
      setTimeout(function(){ if(!P(id)) return; if(rt){ unplan(id); renderAll(); } else deletePlace(id); }, 200); }
    else { S0.st.style.transition = "transform .3s "+EASE.sheet; S0.st.style.transform = ""; S0.r.classList.remove("far");
      setTimeout(function(){ S0.st.style.transition = ""; S0.r.classList.remove("kvsw", "kvsw-r"); }, 320); } }

  document.addEventListener("click", function(e){ if(Date.now() < eat && e.target.closest && e.target.closest("#kvPlan")){ e.stopPropagation(); e.preventDefault(); } }, true);
  document.addEventListener("contextmenu", function(e){ if((lp || KVRD) && e.target.closest && e.target.closest("#kvPlan")) e.preventDefault(); });
  document.addEventListener("selectstart", function(e){ if(lp || KVRD) e.preventDefault(); }, true); // iOS: Halten soll nicht markieren
  function noSel(){ try { var g = window.getSelection && window.getSelection(); if(g && g.rangeCount) g.removeAllRanges(); } catch(e){} }
  document.addEventListener("touchstart", function(e){ sw = null; if(e.touches.length!==1 || KVRD){ lpStop(); return; } var r = row(e.target); if(!r) return; var t = e.touches[0];
    lpStart(r, t.clientX, t.clientY, "t"); sw = {r:r, st:r.querySelector(".kvp-st"), x:t.clientX, y:t.clientY, lx:t.clientX, lt:performance.now(), v:0, dx:0, on:false}; if(!sw.st) sw = null; }, {passive:true});
  document.addEventListener("touchmove", function(e){ var t = e.touches[0];
    if(KVRD && KVRD.pid==="t"){ if(e.cancelable) e.preventDefault(); move(t.clientX, t.clientY); return; }
    if(sw && swMove(t.clientX, t.clientY)){ if(e.cancelable) e.preventDefault(); return; }
    if(lp && (Math.abs(t.clientX - lp.x) > 8 || Math.abs(t.clientY - lp.y) > 8)) lpStop(); }, {passive:false});
  document.addEventListener("touchend", function(){ lpStop(); swEnd(); if(KVRD && KVRD.pid==="t") end(false); });
  document.addEventListener("touchcancel", function(){ lpStop(); if(sw){ sw.dx = 0; sw.v = 0; swEnd(); } if(KVRD && KVRD.pid==="t") end(true); });
  document.addEventListener("pointerdown", function(e){ if(e.pointerType==="touch" || e.button>0) return; var r = row(e.target); if(r) lpStart(r, e.clientX, e.clientY, e.pointerId); });
  document.addEventListener("pointermove", function(e){ if(e.pointerType==="touch") return; if(KVRD && KVRD.pid===e.pointerId){ move(e.clientX, e.clientY); return; }
    if(lp && lp.pid===e.pointerId && (Math.abs(e.clientX - lp.x) > 8 || Math.abs(e.clientY - lp.y) > 8)) lpStop(); });
  document.addEventListener("pointerup", function(e){ if(e.pointerType==="touch") return; lpStop(); if(KVRD && KVRD.pid===e.pointerId) end(false); });
  document.addEventListener("scroll", function(e){ if(lp && e.target && e.target.closest && e.target.closest("#kvPlan")) lpStop(); }, true);
})();

/* ---- Zusammenspiel ---- */
function kvRender(){ if(!kv()) return; kvCapSync(); kvTopRender(); kvBarRender(); kvLineRender(); kvSelRender(); }
// Ferdinand 08.12. 22:15: höchste Stufe von Plan, Wunschliste und Suche = direkt unter der Auswahl, die unter der Kopfleiste schwebt (nie höher)
function kvCapOn(){ return kv() && !desktop.matches && !quer.matches && !!$("kvTop"); }
// Höhe der Auswahl merken: ist sie kurz versteckt (Umschalten), galt sonst 52 statt 50 → Suche und Blatt landeten 2 px versetzt (Ferdinand 09.12.2026)
var kvSelH = 0;
function kvMaxTop(){ var t = $("kvTop"), s = $("kvSel"), tb = t && t.offsetHeight ? t.getBoundingClientRect().bottom : safeTop() + 52; if(s && s.offsetHeight) kvSelH = s.offsetHeight; return Math.round(tb + 8 + (kvSelH || 50) + 10); }
function kvCapSync(){ var on = kvCapOn(), bc = document.body.classList; if(bc.contains("kvcap")!==on) bc.toggle("kvcap", on);
  // Suche und Blatt mit derselben Bildschirmhöhe rechnen (iPhone: 100dvh ≠ innerHeight → Suche saß 3 pt höher als Gemerkt/Plan)
  var vh = on ? window.innerHeight+"px" : ""; if(document.documentElement.style.getPropertyValue("--kvh")!==vh){ if(vh) document.documentElement.style.setProperty("--kvh", vh); else document.documentElement.style.removeProperty("--kvh"); }
  var hd = on ? upDur().toFixed(3)+"s" : ""; if(document.documentElement.style.getPropertyValue("--kvhd")!==hd){ if(hd) document.documentElement.style.setProperty("--kvhd", hd); else document.documentElement.style.removeProperty("--kvhd"); } // Suche halbhoch ⇄ hoch mit Einheitsgeschwindigkeit
  var v = on ? kvMaxTop()+"px" : ""; if(document.documentElement.style.getPropertyValue("--kvmt")!==v){ if(v) document.documentElement.style.setProperty("--kvmt", v); else document.documentElement.style.removeProperty("--kvmt"); } }
// Suche: wer ins Feld tippt, bekommt die hohe Stufe – und behält sie bis zum Schließen (kein Springen beim Antippen von Filtern danach)
// Gemerkt/Plan genauso (Ferdinand 09.12.2026): Feld antippen = hohe Stufe; vorher sprang das Blatt bei Tastatur ganz nach oben unter die Statusleiste (kb-sheet)
document.addEventListener("focusin", function(e){ var sp = $("srchPop"); if(kv() && !KVSR && e.target && e.target.tagName==="INPUT" && sp && !sp.hidden && sp.contains(e.target) && !sp.classList.contains("kv-hi")){ sp.classList.add("kv-hi"); kvLoop(); }
  else if(kvCapOn() && isTypeField(e.target) && e.target.closest && e.target.closest("#sheet") && (sheetState==="mid" || (sheetPx && sheetState!=="min"))){ setSheet("full"); kvLoop(); } });
function kvPlace(){ if(!kv()) return; kvCapSync(); kvLinePlace(); kvSelRender(); if(kvWhich()) kvLoop(); if(!$("kvPlan").hidden) kvPlanRender();
  var tm = $("tripMenu"); if(!tm.hidden){ var t = $("kvTop"); if(t && t.offsetHeight) tm.style.top = Math.round(t.getBoundingClientRect().bottom + 8)+"px"; } }
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("[data-act^=kv]"); if(!t) return;
  var a = t.getAttribute("data-act"); e.stopPropagation();
  if(a==="kvtrip"){ var open = $("tripMenu").hidden; closeMenus(); kvPlanClose(); if(!open){ kvTopRender(); return; }
    if(sheetState!=="min") setSheet("min"); if(!$("srchPop").hidden) closeSearch();
    tmTab = ""; tmQ = ""; $("tripMenu").innerHTML = tmHTML(); tmPh(); // frisch: Welt oder Reise (Globus kann sich seit dem letzten Aufbau geändert haben)
    $("tripMenu").hidden = false; $("tripBtn").setAttribute("aria-expanded", true); placeFloating(); kvTopRender(); }
  if((a==="kvplan" || a==="kvmini" || a==="kvshift") && Date.now() - kvSwT < 350) return; // der Tipp am Ende eines Wischens zählt nicht
  if(a==="kvmini") kvMiniSet(false);
  else if(a==="kvplan"){ if($("kvPlan").hidden) kvPlanOpen(); else kvPlanClose(); }
  else if(a==="kvplanx") kvPlanClose();
  else if(a==="kvfull"){ kvPlanClose(); closeMenus(); if(!$("srchPop").hidden) closeSearch(true); tab = "day"; sheetTab = "day"; renderSheet(); setSheet("mid"); kvLoop(); }
  else if(a==="kvshift"){ kvOff = parseInt(t.getAttribute("data-to"), 10) || 0; kvLineRender(); }
  else if(a==="kvlegm"){ var lgi = parseInt(t.getAttribute("data-leg"), 10); kvPlanClose(); setTimeout(function(){ openLegModes(lgi, $("kvLine") || $("kvBar")); }, 0); } // als Bereich von unten (Anker nur fürs Pop-up)
  else if(a==="kvnav"){ var gid = t.getAttribute("data-id"); kvPlanClose(); if(P(gid)) openGo(gid); }
  else if(a==="kvleg"){ var li = parseInt(t.getAttribute("data-leg"), 10); kvLegOpen = kvLegOpen===li ? -1 : li; kvPlanRender(); }
  // Ferdinand 20.12.2026: Ort aus der Tagesleiste öffnete die Ortskarte, die Karte zoomte aber nicht hin (nur Mitte, verdeckt von der Ortskarte)
  // → hineinzoomen (mind. 16) und Punkt über der Ortskarte frei halten, wie jeder andere Einstieg (revealPoint, FALLEN)
  else if(a==="kvgo"){ var id = t.getAttribute("data-id"), p = P(id); kvPlanClose(); if(!p) return; select(id); if(map && hasLoc(p)) revealPoint(p, 16, true); }
  else if(a==="kvsrch") kvOpen("s");
  else if(a==="kvwish") kvOpen("w");
  else if(a==="kvsel"){ var k = t.getAttribute("data-k"); if(kvWhich()!==k) kvOpen(k); }
}, true);
// Tagebuch-Knopf (#sheetOpen) öffnet den Tag (nicht die Wunschliste, falls die zuletzt offen war)
$("sheetOpen").addEventListener("click", function(){ if(!kv()) return; if(KVSR) closeSearch(true); if(sheetTab==="wish"){ tab = "day"; renderSheet(); } kvLoop(); }, true);
// Wechsel des Tages/der Reise: Linie wieder um den nächsten Stopp
var kvCur0 = "";
setInterval(function(){ if(!kv()) return; var k = (S && S.cur)+"|"+cur; if(k!==kvCur0){ kvCur0 = k; kvOff = null; kvLegOpen = -1; kvLineRender(); } }, 500);
window.addEventListener("resize", function(){ if(kv()){ kvLineRender(); kvPlace(); } });
// Tipp neben den kompakten Plan schließt ihn (der Tipp wirkt dann nicht weiter) – Hinweis unten (#toast, „Rückgängig“) zählt nicht als daneben (Ferdinand 10.12.2026)
document.addEventListener("pointerdown", function(e){ var P0 = $("kvPlan"); if(!P0 || P0.hidden || !e.target.closest) return;
  if(e.target.closest("#kvPlan,#kvLine,#jpMenu,#lmScrim,#cfPop,#toast")) return; kvPlanClose(); }, true);
k2Bar();
