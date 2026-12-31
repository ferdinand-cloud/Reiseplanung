/* ---------- Profil-Weltkarte als Globus, Entwurf A „Fotokreise“ (Ferdinand 09.12.2026, Projektdateien weltkarte/A-fotokreise.png) ----------
   - Globus wie die Hauptkarte (MapLibre globe; in Klicktests flach wie dort, GLOBE), heller Hintergrund, ohne Atmosphären-Schein im hellen Modus.
   - Länder: bereiste salbeigrün getönt, geplante blau gestrichelt umrandet. Länderformen aus laender.json (Natural Earth 1:110 Mio., gemeinfrei,
     über world-atlas/topojson, Schlüssel ISO-3166 Alpha-2 „cc“). Das Land eines Punkts wird lokal bestimmt (Punkt-in-Fläche), ohne Netz.
   - Je Reise ein Fotokreis mit dem Titelbild (ohne Foto: Initialen in der Reisefarbe). Nachgetragene Reisen blasser (entsättigt),
     geplante als gestrichelter blauer Umriss. Nahe Kreise bündeln sich (Sammelkreis mit Zahl, neueste Reise oben); Antippen zoomt hinein.
   - Antippen eines Fotokreises: er wächst, unten erscheint die Glas-Karte der Reise mit Tage · Städte · Fotos und „Reise öffnen“ (Reiseseite).
   Bilder der Kreise entstehen erst, wenn die Karte sie braucht (styleimagemissing), Name = Inhalt: wmi|tid|art, wmk|Anzahl|Rang. */
var WMLAND = null, WMLANDP = null, WMSEL = "", WMRK = {}, WMRKI = {};
function wmLandLoad(){ if(WMLAND) return Promise.resolve(WMLAND); if(!WMLANDP) WMLANDP = fetch("laender.json").then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){
    (j.features||[]).forEach(function(f){ var b = [180, 90, -180, -90]; (f.geometry.type==="Polygon" ? [f.geometry.coordinates] : f.geometry.coordinates).forEach(function(p){ p[0].forEach(function(c){ if(c[0] < b[0]) b[0] = c[0]; if(c[1] < b[1]) b[1] = c[1]; if(c[0] > b[2]) b[2] = c[0]; if(c[1] > b[3]) b[3] = c[1]; }); }); f.bb = b; });
    WMLAND = j; return j; }).catch(function(e){ WMLANDP = null; throw e; });
  return WMLANDP; }
function wmInRing(x, y, r){ var ins = false; for(var i = 0, j = r.length - 1; i < r.length; j = i++){ var a = r[i], b = r[j]; if(((a[1] > y)!==(b[1] > y)) && x < (b[0] - a[0])*(y - a[1])/(b[1] - a[1]) + a[0]) ins = !ins; } return ins; }
var WMPIP = {};
function wmPip(p){ if(!WMLAND || !p) return ""; var k = (+p.la).toFixed(2)+","+(+p.lo).toFixed(2); if(WMPIP[k]!=null) return WMPIP[k]; var x = +p.lo, y = +p.la, hit = "";
  WMLAND.features.some(function(f){ var b = f.bb; if(x < b[0] || x > b[2] || y < b[1] || y > b[3]) return false;
    return (f.geometry.type==="Polygon" ? [f.geometry.coordinates] : f.geometry.coordinates).some(function(pl){ if(!wmInRing(x, y, pl[0])) return false; for(var h = 1; h < pl.length; h++) if(wmInRing(x, y, pl[h])) return false; hit = f.properties.cc; return true; }); });
  return (WMPIP[k] = hit); }
var WMDN = null;
function wmCName(cc){ try { if(!WMDN) WMDN = new Intl.DisplayNames(["de"], {type:"region"}); return WMDN.of(cc) || cc; } catch(e){ return cc; } }
// Fotokreise: eine Stelle je Reise (erste Stadt mit Lage, sonst erste Unterkunft); Art v = bereist, n = nachgetragen, p = geplant
function wmTrips(){ var tk = todayKeySafe(), out = [];
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || isViewerOf(tid) || t.arch || (t.starter && t.seed)) return;
    var o = (t.orte||[]).filter(hasLoc)[0] || (t.hotels||[]).filter(hasLoc)[0]; if(!o) return;
    var past = t.nach || (t.start && (!tk || t.start <= tk));
    out.push({la:+o.la, lo:+o.lo, tid:tid, n:t.name || "Reise", s:t.nach ? "n" : past ? "v" : "p", k:t.start || rnKey(t) || "0"}); });
  // Rang: neueste Reise am höchsten (Sammelkreis zeigt die neueste); zugleich Reihenfolge fürs Einfärben (älteste zuerst)
  out.sort(function(a, b){ return String(a.k).localeCompare(String(b.k)); }); WMRK = {}; WMRKI = {};
  out.forEach(function(x, i){ x.r = i + 1; WMRK[x.tid] = x.r; WMRKI[x.r] = x.tid; });
  return out; }
function wmTripGeo(L){ return {type:"FeatureCollection", features:L.map(function(p){ return {type:"Feature", properties:{tid:p.tid, n:p.n, s:p.s, r:p.r, i:p.r}, geometry:{type:"Point", coordinates:[p.lo, p.la]}}; })}; }
// Länder mit Reisen: bereist (Städte, besuchte Orte, nachgetragene) und geplant (nur, wenn noch nicht bereist); i = Rang der ersten Reise dort
function wmLandGeo(D, L){ if(!WMLAND) return {type:"FeatureCollection", features:[]}; var v = {}, p = {}, R = {};
  L.forEach(function(x){ R[x.tid] = x.r; });
  D.cities.concat(D.vis).forEach(function(q){ var cc = wmPip(q); if(cc){ var r = R[q.tid] || 999; if(!v[cc] || r < v[cc]) v[cc] = r; } });
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || !t.nach || t.arch || isViewerOf(tid)) return; (t.orte||[]).forEach(function(o){ var cc = o.cc || (hasLoc(o) ? wmPip(o) : ""); if(cc && !v[cc]) v[cc] = R[tid] || 999; }); });
  D.plan.forEach(function(q){ var cc = wmPip(q); if(cc && !v[cc]) p[cc] = R[q.tid] || 999; });
  return {type:"FeatureCollection", features:WMLAND.features.filter(function(f){ return v[f.properties.cc] || p[f.properties.cc]; }).map(function(f){ var cc = f.properties.cc;
    return {type:"Feature", properties:{cc:cc, v:v[cc] ? 1 : 0, i:v[cc] || p[cc]}, geometry:f.geometry}; })}; }
/* Bilder der Kreise */
var WMIS = 44, WMDPR = Math.min(3, Math.max(2, window.devicePixelRatio || 2)), WMPH = {};
function wmDraw(m, name, sz, fn){ var c = document.createElement("canvas"); c.width = Math.ceil(sz*WMDPR); c.height = Math.ceil(sz*WMDPR); var g = c.getContext("2d"); g.scale(WMDPR, WMDPR); fn(g, sz/2, c);
  try { var d = g.getImageData(0, 0, c.width, c.height); if(m.hasImage(name)) m.updateImage(name, d); else m.addImage(name, d, {pixelRatio:WMDPR}); } catch(e){} }
function wmGray(g, c, k){ try { var d = g.getImageData(0, 0, c.width, c.height), a = d.data; for(var i = 0; i < a.length; i += 4){ var l = .3*a[i] + .59*a[i+1] + .11*a[i+2]; a[i] += (l - a[i])*k; a[i+1] += (l - a[i+1])*k; a[i+2] += (l - a[i+2])*k; } g.putImageData(d, 0, 0); } catch(e){} }
function wmFace(g, x, y, r, tid, im){ var t = S.trips[tid] || {};
  g.save(); g.beginPath(); g.arc(x, y, r, 0, 2*Math.PI); g.clip();
  if(im && im.naturalWidth){ var s = Math.max(2*r/im.naturalWidth, 2*r/im.naturalHeight), w = im.naturalWidth*s, h = im.naturalHeight*s; g.drawImage(im, x - w/2, y - h/2, w, h); }
  else { g.fillStyle = tripColor(tid); g.fill(); g.fillStyle = "#fff"; g.font = "600 "+Math.round(r*.72)+"px "+(token("--f-body") || "system-ui, sans-serif"); g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(tripInitials(t.name), x, y + 1); }
  g.restore(); }
function wmTripImg(m, name, tid, s, big){
  var sz = big ? 62 : WMIS, dk = isDark();
  var paint = function(im){ wmDraw(m, name, sz, function(g, x, c){ var r = sz/2 - 4;
    if(s==="p"){ wmFace(g, x, x, r - 2.5, tid, im); g.fillStyle = dk ? "rgba(28,28,30,.35)" : "rgba(255,255,255,.4)"; g.beginPath(); g.arc(x, x, r - 2.5, 0, 2*Math.PI); g.fill();
      g.setLineDash([3.2, 2.6]); g.lineWidth = 2; g.strokeStyle = dk ? "#86B4CB" : "#467B95"; g.beginPath(); g.arc(x, x, r, 0, 2*Math.PI); g.stroke(); g.setLineDash([]); return; }
    g.save(); g.shadowColor = "rgba(0,0,0,.22)"; g.shadowBlur = 5; g.shadowOffsetY = 1.5; g.beginPath(); g.arc(x, x, r, 0, 2*Math.PI); g.fillStyle = big ? (dk ? "#86B4CB" : "#467B95") : "#fff"; g.fill(); g.restore();
    wmFace(g, x, x, r - (big ? 3.5 : 2.6), tid, im);
    if(s==="n"){ wmGray(g, c, .55); g.fillStyle = "rgba(255,255,255,.16)"; g.beginPath(); g.arc(x, x, r - 2.6, 0, 2*Math.PI); g.fill(); } }); };
  paint(null); var cov = tripCover(tid);
  if(cov) (WMPH[cov] ? Promise.resolve(WMPH[cov]) : phGet(cov)).then(function(d){ if(!d || PFMAP!==m) return; WMPH[cov] = d; var im = new Image(); im.decoding = "async"; im.onload = function(){ if(PFMAP===m) { paint(im); m.triggerRepaint(); } }; im.src = d; }).catch(function(){}); }
function wmCluImg(m, name, n, rank){ var tid = WMRKI[rank], t = tid && S.trips[tid], sz = 54, dk = isDark();
  var paint = function(im){ wmDraw(m, name, sz, function(g, x){ var cx = x - 3, cy = x - 3, r = WMIS/2 - 4;
    g.save(); g.shadowColor = "rgba(0,0,0,.22)"; g.shadowBlur = 5; g.shadowOffsetY = 1.5; g.beginPath(); g.arc(cx, cy, r, 0, 2*Math.PI); g.fillStyle = "#fff"; g.fill(); g.restore();
    if(t) wmFace(g, cx, cy, r - 2.6, tid, im);
    var tx = String(n), bw = Math.max(18, 8 + tx.length*7), bx = cx + r*.78, by = cy + r*.78;
    g.beginPath(); g.roundRect(bx - bw/2, by - 9, bw, 18, 9); g.fillStyle = dk ? "#F2F2F7" : "#1C1C1E"; g.fill(); g.lineWidth = 1.5; g.strokeStyle = dk ? "#1C1C1E" : "#fff"; g.stroke();
    g.fillStyle = dk ? "#1C1C1E" : "#fff"; g.font = "600 11px "+(token("--f-body") || "system-ui, sans-serif"); g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(tx, bx, by + .5); }); };
  paint(null); var cov = tid && tripCover(tid);
  if(cov) (WMPH[cov] ? Promise.resolve(WMPH[cov]) : phGet(cov)).then(function(d){ if(!d || PFMAP!==m) return; WMPH[cov] = d; var im = new Image(); im.onload = function(){ if(PFMAP===m){ paint(im); m.triggerRepaint(); } }; im.src = d; }).catch(function(){}); }
function wmMissing(m, id){ var a = String(id||"").split("|");
  if(a[0]==="wmi" && S.trips[a[1]]) wmTripImg(m, id, a[1], a[2], a[3]==="s");
  else if(a[0]==="wmk") wmCluImg(m, id, +a[1], +a[2]); }
/* Ebenen anlegen bzw. Daten setzen */
function wmLayers(m, D){
  var L = wmTrips(), dk = isDark();
  var lsrc = m.getSource("wmland"), lg = wmLandGeo(D, L);
  if(lsrc) lsrc.setData(lg); else { m.addSource("wmland", {type:"geojson", data:lg});
    var below = (m.getStyle().layers || []).filter(function(l){ return l.type==="symbol"; })[0];
    m.addLayer({id:"wml", type:"fill", source:"wmland", filter:["==", ["get", "v"], 1], paint:{"fill-color":dk ? "#6E9C7C" : "#86B496", "fill-opacity":dk ? .32 : .34}}, below && below.id);
    m.addLayer({id:"wmlo", type:"line", source:"wmland", filter:["==", ["get", "v"], 1], paint:{"line-color":dk ? "#86B496" : "#6E9C7C", "line-width":.7, "line-opacity":.55}}, below && below.id);
    m.addLayer({id:"wmlp", type:"line", source:"wmland", filter:["==", ["get", "v"], 0], paint:{"line-color":dk ? "#86B4CB" : "#467B95", "line-width":1.3, "line-dasharray":[2, 1.6], "line-opacity":.85}}, below && below.id); }
  var tg = wmTripGeo(L), tsrc = m.getSource("wmt");
  if(tsrc) tsrc.setData(tg); else {
    m.addSource("wmt", {type:"geojson", data:tg, cluster:true, clusterRadius:30, clusterMaxZoom:14, clusterProperties:{top:["max", ["get", "r"]]}});
    // „wmc“: Fotokreise (Name bleibt für Tests/Antippen); gewählter Kreis größer mit blauem Rand
    m.addLayer({id:"wmc", type:"symbol", source:"wmt", layout:{"icon-image":["case", ["has", "point_count"], ["concat", "wmk|", ["to-string", ["get", "point_count"]], "|", ["to-string", ["get", "top"]]],
        ["concat", "wmi|", ["get", "tid"], "|", ["get", "s"], ["case", ["==", ["get", "tid"], WMSEL || "-"], "|s", ""]]],
      "icon-allow-overlap":true, "icon-ignore-placement":true, "symbol-sort-key":["case", ["has", "point_count"], ["get", "top"], ["get", "r"]], "icon-padding":0}}); }
  // besuchte Orte: feine Punkte erst beim Hineinzoomen; gemerkte Ziele klein in Violett (nur für dich)
  [["wmv", D.vis, dk ? "#86B496" : "#5E9970", 3, .85, 3], ["wmz", D.zs, "#AC98D0", 4, .9, 0]].forEach(function(x){
    var src = m.getSource(x[0]); if(src){ src.setData(wmGeo(x[1])); return; }
    m.addSource(x[0], {type:"geojson", data:wmGeo(x[1])});
    m.addLayer({id:x[0], type:"circle", source:x[0], minzoom:x[5], paint:{"circle-radius":x[3], "circle-color":x[2], "circle-opacity":x[4], "circle-stroke-color":"#fff", "circle-stroke-width":x[0]==="wmz" ? 1.5 : 0}}, "wmc"); });
  return L; }
// Ausgangsansicht: ganze Kugel im Rahmen (wie das weiteste Rauszoomen der Hauptkarte), Mitte über den Reisen
function wmGlobeZ(el){ var w = el.clientWidth || 340, h = el.clientHeight || 300; return Math.max(0, Math.log2(.86*Math.min(w, h)*Math.PI/512)); }
function wmCenter(L){ if(!L.length) return [10, 30]; var sx = 0, sy = 0, cx = 0, cy = 0; L.forEach(function(p){ var a = p.lo*Math.PI/180; sx += Math.sin(a); cx += Math.cos(a); sy += p.la; cy++; });
  return [Math.atan2(sx, cx)*180/Math.PI, Math.max(-20, Math.min(50, sy/cy))]; }
/* Antippen eines Fotokreises: Kreis wächst (Feder, ~0,3 s), Glas-Karte unten; erneut/× schließt */
function wmSel(tid){ var m = PFMAP; WMSEL = tid || ""; if(m && m.getLayer("wmc")){
    try { m.setLayoutProperty("wmc", "icon-image", ["case", ["has", "point_count"], ["concat", "wmk|", ["to-string", ["get", "point_count"]], "|", ["to-string", ["get", "top"]]], ["concat", "wmi|", ["get", "tid"], "|", ["get", "s"], ["case", ["==", ["get", "tid"], WMSEL || "-"], "|s", ""]]]); } catch(e){}
    if(WMSEL && !reduceMotion){ var t0 = performance.now(), D = 320;
      (function st(now){ if(PFMAP!==m || WMSEL!==tid) return; var k = Math.min(1, (now - t0)/D), e = k >= 1 ? 1 : 1 + 2.2*Math.pow(k - 1, 3) + 1.2*Math.pow(k - 1, 2);   // leichte Feder
        try { m.setLayoutProperty("wmc", "icon-size", ["case", ["==", ["get", "tid"], tid], .72 + .28*e, 1]); } catch(x){} if(k < 1) requestAnimationFrame(st); })(t0); }
    else try { m.setLayoutProperty("wmc", "icon-size", 1); } catch(e){} }
  var box = document.querySelector("#profView .wm-box"), old = box && box.querySelector(".wm-gc"); if(old) old.remove();
  if(!box || !WMSEL || !S.trips[WMSEL]) return;
  var d = document.createElement("div"); d.className = "wm-gc"; d.setAttribute("role", "dialog"); d.setAttribute("aria-label", "Reise"); d.innerHTML = wmGcHTML(WMSEL); box.appendChild(d); fillPhotos(d); }
function wmGcHTML(tid){ var t = S.trips[tid], cov = tripCover(tid), x = tripStats(t), st = tripStatus(t);
  var when = t.nach && !t.start ? rnTripLbl(t) : t.opt ? "ohne Termin" : t.start && t.end ? rangeLabel(t.start, t.end)+" "+t.end.slice(0, 4) : "";
  var n = function(v, l1, l2){ return "<span><b>"+v+"</b><small>"+(v===1 ? l1 : l2)+"</small></span>"; };
  return "<div class=\"wm-gch\"><span class=\"wm-gcth\" style=\"--cc:"+tripColor(tid)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name))+"</i>")+"</span>"+
    "<span class=\"wm-gct\"><b>"+esc(t.name || "Reise")+"</b><small>"+esc([when, t.nach ? "nachgetragen" : TSTAT[st].toLowerCase()].filter(Boolean).join(" · "))+"</small></span>"+
    "<button type=\"button\" class=\"wm-gcx\" data-act=\"wmselx\" aria-label=\"Schließen\">"+SHX+"</button></div>"+
    "<div class=\"wm-gcn\">"+n(x.days || "–", "Tag", "Tage")+n(x.cities, "Stadt", "Städte")+n(x.photos, "Foto", "Fotos")+"</div>"+
    "<button type=\"button\" class=\"an-main wm-gco\" data-act=\"wmgo\" data-trip=\""+esc(tid)+"\">Reise öffnen</button>"; }
/* Länder sind da (laender.json oder Photon): nur Zahlen und Länderliste neu, Karte und Glas-Karte bleiben stehen (kein Neuaufbau des Profils → nichts springt) */
function wmSoft(){ var w = document.querySelector("#profView .wm"); if(!w || profTab!=="welt"){ if(profOpen) wmHdr(); return; }   // anderer Reiter: nur Länderzahl, kein Neuzeichnen (sonst springt Scrollstand)
  var tmp = document.createElement("div"); tmp.innerHTML = wmHTML(); var nw = tmp.firstChild; if(!nw) return;
  var os = w.querySelector(".wm-stats"), ns = nw.querySelector(".wm-stats"); if(os && ns) os.replaceWith(ns);
  [].slice.call(w.children).forEach(function(c){ if(!c.classList.contains("wm-box")) c.remove(); });
  [].slice.call(nw.children).forEach(function(c){ if(!c.classList.contains("wm-box")) w.appendChild(c); });
  fillPhotos(w); wmHdr(); }
// Länderzahl im Profilkopf nachziehen, sobald die Länderformen geladen sind
function wmHdr(){ var b = document.querySelector('#profView [data-roll="me:pftab:welt"]'); if(!b) return; var n = pfCountries().length; if(b.textContent===String(n)) return;
  b.textContent = n; var l = b.nextElementSibling; if(l) l.textContent = n===1 ? "Land" : "Länder"; }

/* ---------- Globus im fremden Profil (Reiter „Karte“, Ferdinand 09.12.2026: „wie das eigene Profil“) ----------
   Gleicher Globus wie die eigene Weltkarte (Entwurf A Fotokreise): bereiste Länder getönt, je Reise der Person ein Fotokreis
   (Titelbild = ein veröffentlichtes Foto der Reise, sonst Initialen), nahe Kreise bündeln sich, beim Hineinzoomen feine Punkte je Ort.
   PRIVATSPHÄRE: Quelle sind NUR die schon geladenen, für den Betrachter freigegebenen Orte (PFO.items: Freunde → recs, sonst pub „Alle“).
   Keine geplanten Reisen, keine Wunschliste, keine Routen/Flüge – die kennt der Betrachter nicht.
   Antippen eines Fotokreises: Kreis wächst, Glas-Karte mit Orte · Fotos · Länder und „Reise ansehen“ (Unterseite der Reise im Profil).
   Ort-Punkt antippen: Ortskarte über dem Profil (pfoItem). */
var PFWG = [], PFWSEL = "";
// Reisen der Person mit Lage: eine Stelle je Reise (neuester Ort mit Koordinaten), Rang r = Alter (neueste oben)
function pfwTrips(){ var out = [];
  pfoTrips().forEach(function(g){ var L = g.items.filter(function(r){ return isFinite(r.la) && isFinite(r.lo); }); if(!L.length) return;
    var P = pfoPhotos(g.items); out.push({n:g.n, la:+L[0].la, lo:+L[0].lo, at:g.at || 0, cov:P.length ? P[0].u : "", items:g.items, pl:L, ph:P.length}); });
  out.sort(function(a, b){ return a.at - b.at; }); out.forEach(function(x, i){ x.r = i + 1; x.i = i; }); PFWG = out; return out; }
function pfwLandGeo(G){ if(!WMLAND) return {type:"FeatureCollection", features:[]}; var v = {};
  G.forEach(function(g){ g.pl.forEach(function(q){ var cc = wmPip(q); if(cc && (!v[cc] || g.r < v[cc])) v[cc] = g.r; }); });
  return {type:"FeatureCollection", features:WMLAND.features.filter(function(f){ return v[f.properties.cc]; }).map(function(f){ return {type:"Feature", properties:{cc:f.properties.cc, v:1, i:v[f.properties.cc]}, geometry:f.geometry}; })}; }
function pfwCountries(){ var C = {}; (PFO && PFO.items || []).forEach(function(r){ if(isFinite(r.la) && isFinite(r.lo)){ var c = wmPip(r); if(c) C[c] = 1; } }); return Object.keys(C).length; }
function pfwColor(n){ var h = 0; String(n || "-").split("").forEach(function(ch){ h = (h*31 + ch.charCodeAt(0)) >>> 0; }); return CV_COLS[h % CV_COLS.length]; }
function pfwFace(g, x, y, r, G, im){ g.save(); g.beginPath(); g.arc(x, y, r, 0, 2*Math.PI); g.clip();
  if(im && im.naturalWidth){ var s = Math.max(2*r/im.naturalWidth, 2*r/im.naturalHeight), w = im.naturalWidth*s, h = im.naturalHeight*s; g.drawImage(im, x - w/2, y - h/2, w, h); }
  else { g.fillStyle = pfwColor(G.n); g.fill(); g.fillStyle = "#fff"; g.font = "600 "+Math.round(r*.72)+"px "+(token("--f-body") || "system-ui, sans-serif"); g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(G.n ? tripInitials(G.n) : "•", x, y + 1); }
  g.restore(); }
function pfwImg(m, name, G, paint){ paint(null); if(!G || !G.cov) return; var im = new Image(); im.decoding = "async";
  im.onload = function(){ if(PFOMAP===m){ paint(im); m.triggerRepaint(); } }; im.src = G.cov; }
function pfwMissing(m, id){ var a = String(id||"").split("|"), dk = isDark();
  if(a[0]==="pfi"){ var G = PFWG[+a[1]], big = a[2]==="s", sz = big ? 62 : WMIS; if(!G) return;
    pfwImg(m, id, G, function(im){ wmDraw(m, id, sz, function(g, x){ var r = sz/2 - 4;
      g.save(); g.shadowColor = "rgba(0,0,0,.22)"; g.shadowBlur = 5; g.shadowOffsetY = 1.5; g.beginPath(); g.arc(x, x, r, 0, 2*Math.PI); g.fillStyle = big ? (dk ? "#86B4CB" : "#467B95") : "#fff"; g.fill(); g.restore();
      pfwFace(g, x, x, r - (big ? 3.5 : 2.6), G, im); }); }); }
  else if(a[0]==="pfk"){ var n = +a[1], T = PFWG.filter(function(x){ return x.r===+a[2]; })[0], sz2 = 54;
    pfwImg(m, id, T, function(im){ wmDraw(m, id, sz2, function(g, x){ var cx = x - 3, cy = x - 3, r = WMIS/2 - 4;
      g.save(); g.shadowColor = "rgba(0,0,0,.22)"; g.shadowBlur = 5; g.shadowOffsetY = 1.5; g.beginPath(); g.arc(cx, cy, r, 0, 2*Math.PI); g.fillStyle = "#fff"; g.fill(); g.restore();
      if(T) pfwFace(g, cx, cy, r - 2.6, T, im);
      var tx = String(n), bw = Math.max(18, 8 + tx.length*7), bx = cx + r*.78, by = cy + r*.78;
      g.beginPath(); g.roundRect(bx - bw/2, by - 9, bw, 18, 9); g.fillStyle = dk ? "#F2F2F7" : "#1C1C1E"; g.fill(); g.lineWidth = 1.5; g.strokeStyle = dk ? "#1C1C1E" : "#fff"; g.stroke();
      g.fillStyle = dk ? "#1C1C1E" : "#fff"; g.font = "600 11px "+(token("--f-body") || "system-ui, sans-serif"); g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(tx, bx, by + .5); }); }); } }
function pfwIcon(){ return ["case", ["has", "point_count"], ["concat", "pfk|", ["to-string", ["get", "point_count"]], "|", ["to-string", ["get", "top"]]],
  ["concat", "pfi|", ["to-string", ["get", "i"]], ["case", ["==", ["get", "i"], PFWSEL==="" ? -1 : +PFWSEL], "|s", ""]]]; }
function pfwLayers(m){ var G = pfwTrips(), dk = isDark();
  var lg = pfwLandGeo(G), ls = m.getSource("pfwland");
  if(ls) ls.setData(lg); else { m.addSource("pfwland", {type:"geojson", data:lg}); var below = (m.getStyle().layers || []).filter(function(l){ return l.type==="symbol"; })[0];
    m.addLayer({id:"pfwl", type:"fill", source:"pfwland", paint:{"fill-color":dk ? "#6E9C7C" : "#86B496", "fill-opacity":dk ? .32 : .34}}, below && below.id);
    m.addLayer({id:"pfwlo", type:"line", source:"pfwland", paint:{"line-color":dk ? "#86B496" : "#6E9C7C", "line-width":.7, "line-opacity":.55}}, below && below.id); }
  var tg = {type:"FeatureCollection", features:G.map(function(g){ return {type:"Feature", properties:{i:g.i, r:g.r}, geometry:{type:"Point", coordinates:[g.lo, g.la]}}; })}, ts = m.getSource("pfwt");
  if(ts) ts.setData(tg); else { m.addSource("pfwt", {type:"geojson", data:tg, cluster:true, clusterRadius:30, clusterMaxZoom:14, clusterProperties:{top:["max", ["get", "r"]]}});
    m.addLayer({id:"pfwc", type:"symbol", source:"pfwt", layout:{"icon-image":pfwIcon(), "icon-allow-overlap":true, "icon-ignore-placement":true, "symbol-sort-key":["case", ["has", "point_count"], ["get", "top"], ["get", "r"]], "icon-padding":0}}); }
  // einzelne veröffentlichte Orte: feine Punkte erst beim Hineinzoomen (wie besuchte Orte auf der eigenen Weltkarte)
  var pg = {type:"FeatureCollection", features:[]}; G.forEach(function(g){ g.pl.forEach(function(r){ pg.features.push({type:"Feature", properties:{k:r.key, i:g.r}, geometry:{type:"Point", coordinates:[+r.lo, +r.la]}}); }); });
  var ps = m.getSource("pfwv"); if(ps) ps.setData(pg); else { m.addSource("pfwv", {type:"geojson", data:pg});
    m.addLayer({id:"pfwv", type:"circle", source:"pfwv", minzoom:3, paint:{"circle-radius":3.5, "circle-color":dk ? "#86B496" : "#5E9970", "circle-opacity":.9, "circle-stroke-color":"#fff", "circle-stroke-width":1}}, "pfwc"); }
  return G; }
// Länder färben sich beim ersten Zeigen nacheinander (BEWEGUNG.md Block 9 Nr. 12, wie die eigene Weltkarte)
function pfwSeq(m){ var mx = PFWG.length; if(reduceMotion || !mx) return; var t0 = performance.now(), D = 1500, L = ["pfwl", "pfwlo", "pfwc", "pfwv"];
  (function st(now){ if(PFOMAP!==m) return; var k = Math.min(1, (now - t0)/D), th = (1 - Math.pow(1 - k, 2))*mx;
    L.forEach(function(l){ try { if(m.getLayer(l)) m.setFilter(l, k >= 1 ? null : ["any", ["has", "point_count"], ["<=", ["coalesce", ["get", "i"], ["get", "r"], 0], th]]); } catch(x){} });
    if(k < 1) requestAnimationFrame(st); })(t0); }
function pfwStats(){ var b = document.querySelector("#pfoView .pfo-wm .wm-stats"); if(!b || !PFO) return; var G = PFWG.length ? PFWG : pfwTrips(), nc = pfwCountries(), np = G.reduce(function(s, g){ return s + g.pl.length; }, 0);
  var hc = document.querySelector('#pfoView [data-roll="pfo:'+PFO.uid+':Länder"]'); if(hc && nc && hc.textContent!==String(nc)) hc.textContent = nc;   // Länderzahl im Kopf nachziehen, sobald die Länderformen da sind
  b.innerHTML = "<div><b>"+(nc || "–")+"</b><span>"+(nc===1 ? "Land" : "Länder")+"</span></div><div><b>"+G.filter(function(g){ return g.n; }).length+"</b><span>Reisen</span></div><div><b>"+np+"</b><span>Orte</span></div>"; }
function pfoWmHTML(){ var nm = chName(PFO.uid) || "";
  return "<div class=\"wm-box pfo-wm\"><div class=\"wm-map\" id=\"pfoMap\" role=\"img\" aria-label=\""+esc("Weltkarte der Reisen von "+(nm || "dieser Person"))+"\"></div><div class=\"wm-stats\"></div></div>"; }
function pfoMap(){ var el = $("pfoMap"); if(!el || !window.maplibregl || !PFO) return; var u = PFO.uid;
  if(PFOMAP && PFOMAPEL && PFOMAP.__uid===u){ el.replaceWith(PFOMAPEL); try { PFOMAP.resize(); } catch(e){} pfwStats(); if(PFOMAP.isStyleLoaded()) pfwLayers(PFOMAP); pfwSel(PFWSEL); return; }
  pfoMapStop(); var G = pfwTrips(), z0 = wmGlobeZ(el), c0 = wmCenter(G), m;
  try { m = PFOMAP = new maplibregl.Map({container:el, style:STYLE_URL, center:c0, zoom:GLOBE ? z0 : Math.max(0, z0 - .6), minZoom:GLOBE ? z0 : 0, attributionControl:false, dragRotate:false, touchPitch:false, pitchWithRotate:false, maxPitch:0, renderWorldCopies:!GLOBE, fadeDuration:0, maxTileCacheSize:40, pixelRatio:Math.min(2, window.devicePixelRatio || 1)}); }
  catch(e){ PFOMAP = null; return; }
  m.__uid = u; PFOMAPEL = el; mapDarkOn(m); pfwStats();
  m.on("styleimagemissing", function(e){ pfwMissing(m, e.id); });
  m.on("style.load", function(){ if(GLOBE){ try { m.setProjection({type:"globe"}); } catch(e){} try { m.setSky({"atmosphere-blend":isDark() ? .6 : 0}); } catch(e){} } });
  var first = true, fill = function(){ if(PFOMAP!==m || !m.isStyleLoaded()) return; pfwLayers(m); pfwStats(); if(first && WMLAND){ first = false; pfwSeq(m); } };
  m.on("load", function(){ try { m.resize(); } catch(e){} fill(); });
  m.on("click", function(e){ pfwTap(e.point); });
  ["pfwc", "pfwv"].forEach(function(l){ m.on("mouseenter", l, function(){ m.getCanvas().style.cursor = "pointer"; }); m.on("mouseleave", l, function(){ m.getCanvas().style.cursor = ""; }); });
  if(!WMLAND) wmLandLoad().then(fill).catch(function(){});
  setTimeout(function(){ if(PFOMAP===m) try { m.resize(); } catch(e){} }, 60); }
function pfwTap(pt){ var m = PFOMAP; if(!m) return; var hc = [];
  try { hc = m.queryRenderedFeatures([[pt.x - 6, pt.y - 6], [pt.x + 6, pt.y + 6]], {layers:["pfwc"].filter(function(l){ return m.getLayer(l); })}); } catch(e){}
  if(hc.length){ var f0 = hc[0], pr = f0.properties || {};
    if(pr.cluster || pr.point_count){ var src = m.getSource("pfwt"), cc = f0.geometry.coordinates; pfwSel("");
      var go = function(z){ m.easeTo({center:cc, zoom:Math.min((z || m.getZoom() + 2) + .3, 14), duration:reduceMotion ? 0 : 650}); };
      try { var r = src.getClusterExpansionZoom(pr.cluster_id); if(r && r.then) r.then(go).catch(function(){ go(); }); else if(typeof r==="number") go(r); else src.getClusterExpansionZoom(pr.cluster_id, function(e, z){ go(e ? 0 : z); }); } catch(e){ go(); }
      return; }
    if(pr.i!=null){ var k = String(pr.i); pfwSel(PFWSEL===k ? "" : k); return; } }
  try { var hv = m.queryRenderedFeatures([[pt.x - 9, pt.y - 9], [pt.x + 9, pt.y + 9]], {layers:["pfwv"].filter(function(l){ return m.getLayer(l); })}); if(hv.length && hv[0].properties.k){ pfoItem(hv[0].properties.k); return; } } catch(e){}
  if(PFWSEL!=="") pfwSel(""); }
function pfwSel(k){ var m = PFOMAP; PFWSEL = k==null ? "" : String(k); var G = PFWSEL==="" ? null : PFWG[+PFWSEL];
  if(m && m.getLayer("pfwc")){ try { m.setLayoutProperty("pfwc", "icon-image", pfwIcon()); } catch(e){}
    if(G && !reduceMotion){ var t0 = performance.now(), want = PFWSEL;
      (function st(now){ if(PFOMAP!==m || PFWSEL!==want) return; var q = Math.min(1, (now - t0)/320), e = q >= 1 ? 1 : 1 + 2.2*Math.pow(q - 1, 3) + 1.2*Math.pow(q - 1, 2);
        try { m.setLayoutProperty("pfwc", "icon-size", ["case", ["==", ["get", "i"], G.i], .72 + .28*e, 1]); } catch(x){} if(q < 1) requestAnimationFrame(st); })(t0); }
    else try { m.setLayoutProperty("pfwc", "icon-size", 1); } catch(e){} }
  var box = document.querySelector("#pfoView .pfo-wm"), old = box && box.querySelector(".wm-gc"); if(old) old.remove();
  if(!box || !G) return;
  var cs = {}; G.pl.forEach(function(r){ var c = wmPip(r); if(c) cs[c] = 1; }); var nc = Object.keys(cs).length;
  var n = function(v, l1, l2){ return "<span><b>"+v+"</b><small>"+(v===1 ? l1 : l2)+"</small></span>"; };
  var when = G.at ? pfoMon(G.at)+" "+new Date(G.at).getFullYear() : "";
  var d = document.createElement("div"); d.className = "wm-gc"; d.setAttribute("role", "dialog"); d.setAttribute("aria-label", "Reise");
  d.innerHTML = "<div class=\"wm-gch\"><span class=\"wm-gcth\" style=\"--cc:"+pfwColor(G.n)+"\">"+(G.cov ? "<img src=\""+imgQ(G.cov)+"\" alt=\"\">" : "<i>"+esc(G.n ? tripInitials(G.n) : "•")+"</i>")+"</span>"+
    "<span class=\"wm-gct\"><b>"+esc(G.n || "Weitere Orte")+"</b><small>"+esc([when, Object.keys(cs).map(wmCName).slice(0, 3).join(", ")].filter(Boolean).join(" · "))+"</small></span>"+
    "<button type=\"button\" class=\"wm-gcx\" data-act=\"pfwselx\" aria-label=\"Schließen\">"+SHX+"</button></div>"+
    "<div class=\"wm-gcn\">"+n(G.items.length, "Ort", "Orte")+n(G.ph, "Foto", "Fotos")+n(nc || "–", "Land", "Länder")+"</div>"+
    "<button type=\"button\" class=\"an-main wm-gco\" data-act=\"pfwgo\" data-i=\""+G.i+"\">Reise ansehen</button>";
  box.appendChild(d); }
