/* ---------- Kartenmarker ---------- */
function catCol(c){ return CATCOL[c] || CATCOL.sight; }
var THUMB = {}, thumbBusy = {}, thumbTry = {}, PHMK = [], VIAMK = [], RTMK = [];
/* kleine runde Vorschaubilder für die Karte (96 px), einmal erzeugt und zwischengespeichert */
function thumbOf(ph){
  if(THUMB[ph]) return THUMB[ph];
  if(thumbBusy[ph]) return null; thumbBusy[ph] = 1;
  // nicht geladen (z. B. Anmeldung noch nicht fertig, offline): später erneut versuchen statt für immer aufzugeben
  var retry = function(){ thumbTry[ph] = (thumbTry[ph]||0) + 1; setTimeout(function(){ delete thumbBusy[ph]; scheduleOverlay(); }, Math.min(60000, 1500 * Math.pow(2, thumbTry[ph]))); };
  (PHC[ph] ? Promise.resolve(PHC[ph]) : phGet(ph)).then(function(d){
    if(!d){ retry(); return; }
    var im = new Image(); im.onerror = retry; im.onload = function(){ var c = document.createElement("canvas"), z = 96, w = im.naturalWidth, h = im.naturalHeight, k = z/Math.min(w, h); c.width = z; c.height = z;
      c.getContext("2d", {willReadFrequently:true}).drawImage(im, (z - w*k)/2, (z - h*k)/2, w*k, h*k); THUMB[ph] = c.toDataURL("image/jpeg", .82); scheduleOverlay(); };
    im.src = d;
  }).catch(retry);
  return null;
}
function firstThumb(id){ var a = ((T().photos||{})[id]) || []; for(var i = a.length - 1; i >= 0; i--){ var t = thumbOf(a[i]); if(t) return t; } return null; }
var cpN = 0, WISHN = 0; // WISHN: Anzahl gezeichneter Wunsch-Pins
/* Beschriftung als kleine Glas-Pille */
var LBLQ = [];
function mkLabel(x, y, txt, strong, pri){ LBLQ.push({x:x, y:y, txt:txt, strong:strong, pri:pri==null ? (strong ? 2 : 1) : pri}); return ""; }
/* Beschriftungen ohne Überlappung: wichtigste zuerst, Rest weglassen */
function flushLabels(marks){
  var placed = (marks||[]).slice(), out = "";
  LBLQ.sort(function(a, b){ return b.pri - a.pri; }).forEach(function(l){
    var t = l.txt.length > 26 ? l.txt.slice(0, 25)+"…" : l.txt, w = Math.round(t.length*(l.strong?6.7:6.2) + 16), r = {x0:l.x, y0:l.y-11, x1:l.x+w, y1:l.y+11};
    if(l.pri < 9 && placed.some(function(q){ return r.x0 < q.x1 && r.x1 > q.x0 && r.y0 < q.y1 && r.y1 > q.y0; })) return;
    placed.push(r); out += drawLabel(l.x, l.y, t, l.strong);
  });
  LBLQ = []; return out;
}
function drawLabel(x, y, t, strong){
  var w = Math.round(t.length*(strong?6.7:6.2) + 16);
  return "<g class=\"mlab"+(strong?" st":"")+"\"><rect x=\""+f1(x)+"\" y=\""+f1(y-10)+"\" width=\""+w+"\" height=\"20\" rx=\"10\"/><text x=\""+f1(x+8)+"\" y=\""+f1(y+4)+"\">"+esc(t)+"</text></g>";
}
/* Wege des Tages auf der Grafikkarte (MapLibre-Linien statt SVG): Daten nur neu setzen, wenn sich der Weg ändert – Verschieben/Zoomen kostet dann nichts */
var RTF = [], RTKEY = "", CSSC = {};
function cssCol(c){ c = String(c||""); var m = /^var\((--[\w-]+)\)$/.exec(c); if(!m) return c; var k = c+(isDark() ? "d" : ""); return CSSC[k] || (CSSC[k] = token(m[1]) || "#5B6B7A"); }
var RTSM = new WeakMap();
function rtAdd(ps, color, w, dash, op){
  if(!ps || ps.length < 2) return;
  var co = w===OV.rt.ride && RTSM.get(ps);
  if(!co){ co = ps.map(function(q){ return [Math.round(q.lo*1e6)/1e6, Math.round(q.la*1e6)/1e6]; }); if(w===OV.rt.ride){ co = ovSmooth(co); RTSM.set(ps, co); } } // Fahrten geglättet (Anfang/Ende bleiben → Fußwege schließen an)
  RTF.push({type:"Feature", properties:{c:cssCol(color), w:w, d:dash || "", o:w===OV.rt.ride ? op*OV.rt.rideOp : op}, geometry:{type:"LineString", coordinates:co}});
}
/* Beobachter sehen den bisherigen Weg (Ferdinand 16.12.2026, Polarsteps-Vergleich): je Tag die erlebten Orte (abgehakt, Foto oder Bewertung)
   in Planreihenfolge, vom Start-Hotel aus, an vergangenen Tagen zurück zum Hotel. Linie entlang der Straße (Fuß-/Autoweg), NIE Luftlinie:
   solange ein Weg noch lädt, fehlt das Stück. Keine Zeiten, keine Verkehrsmittel-Details, keine kommenden Stopps. */
function obsWayPts(k){
  var D = dayByKey(k), t = T(); if(!D || !t) return [];
  var seen = ord(k).map(P).filter(function(p){ return p && hasLoc(p) && !p.nl && p.k!=="hotel" && p.k!=="slot" && obsSeenP(t, p.id); });
  if(!seen.length) return [];
  var HS = hRimS(D), HT = hRim(D), out = (HS && hasLoc(HS) ? [HS] : []).concat(seen);
  if(k < todayKey() && HT && hasLoc(HT)) out.push(HT);
  return out;
}
function obsWayLeg(a, b){
  var d = dist(a, b); if(d < 40) return [a, b];
  if(legMode(a, b)==="walk" || d < 1500){ var w = walkPath(a, b, []); return w && w.length > 2 ? w : null; }
  var c = carPath(a, b, []); return c && c.p ? c.p : null;
}
function obsWayDraw(){
  mapDays().forEach(function(k){ var ps = obsWayPts(k), col = dayColor(k);
    for(var i = 1; i < ps.length; i++){ var w = obsWayLeg(ps[i-1], ps[i]); if(w) rtAdd(w, col, OV.rt.walk, "", .85); } });
}
function rtSet(){
  var src = mapReady && map.getSource("rt"); if(!src) return;
  var k = JSON.stringify(RTF); if(k===RTKEY) return; RTKEY = k;
  src.setData({type:"FeatureCollection", features:RTF});
}
/* ---------- Flugbögen: Großkreis, dünn gestrichelt mit kleinem Flugzeug (ein Flug ist kein Bodenweg, daher bewusst keine „Luftlinie“ im Sinne der Wege).
   Gewählter Tag bzw. „Alle Tage“: immer sichtbar; übrige Flüge der Reise nur weit rausgezoomt (bis Zoom 6), damit sie die Stadtansicht nicht kreuzen ---------- */
function flArc(a, b, n){
  n = n || 64; var R = Math.PI/180, la1 = a.la*R, lo1 = a.lo*R, la2 = b.la*R, lo2 = b.lo*R;
  var d = 2*Math.asin(Math.sqrt(Math.pow(Math.sin((la2-la1)/2), 2) + Math.cos(la1)*Math.cos(la2)*Math.pow(Math.sin((lo2-lo1)/2), 2)));
  if(!(d > 1e-6)) return [[a.lo, a.la], [b.lo, b.la]];
  var out = [], prev = null;
  for(var i = 0; i <= n; i++){ var f = i/n, A = Math.sin((1-f)*d)/Math.sin(d), B = Math.sin(f*d)/Math.sin(d);
    var x = A*Math.cos(la1)*Math.cos(lo1) + B*Math.cos(la2)*Math.cos(lo2), y = A*Math.cos(la1)*Math.sin(lo1) + B*Math.cos(la2)*Math.sin(lo2), z = A*Math.sin(la1) + B*Math.sin(la2);
    var lo = Math.atan2(y, x)/R, la = Math.atan2(z, Math.sqrt(x*x + y*y))/R;
    if(prev!==null){ while(lo - prev > 180) lo -= 360; while(prev - lo > 180) lo += 360; } // über die Datumsgrenze ohne Sprung
    prev = lo; out.push([Math.round(lo*1e5)/1e5, Math.round(la*1e5)/1e5]); }
  return out;
}
function flBear(p, q){ var R = Math.PI/180, y = Math.sin((q[0]-p[0])*R)*Math.cos(q[1]*R), x = Math.cos(p[1]*R)*Math.sin(q[1]*R) - Math.sin(p[1]*R)*Math.cos(q[1]*R)*Math.cos((q[0]-p[0])*R); return Math.atan2(y, x)/R; }
function flGeo(list, near){
  var fs = [];
  list.forEach(function(x){ var f = x.f, c = flArc(f.a, f.b), m = Math.floor(c.length/2), z = near && near(f) ? 0 : 1, pr = {id:f.id, tid:x.tid || "", z:z};
    fs.push({type:"Feature", properties:pr, geometry:{type:"LineString", coordinates:c}});
    fs.push({type:"Feature", properties:Object.assign({r:Math.round(flBear(c[m-1], c[m+1]))}, pr), geometry:{type:"Point", coordinates:c[m]}}); });
  return {type:"FeatureCollection", features:fs};
}
function flImg(m){ if(m.hasImage && m.hasImage("flplane")) return;
  var S2 = 2, c = document.createElement("canvas"); c.width = c.height = 20*S2; var g = c.getContext("2d"); if(!g || !window.Path2D) return;
  g.scale(S2, S2); var pa = new Path2D((IC.plane.match(/d=\\?"([^"\\]+)/) || [])[1] || "");
  g.lineJoin = "round"; g.lineWidth = 2.6; g.strokeStyle = isDark() ? "#2C2B28" : "#ffffff"; g.stroke(pa); g.fillStyle = token("--ink") || "#17212C"; g.fill(pa);
  try { m.addImage("flplane", {width:c.width, height:c.height, data:new Uint8Array(g.getImageData(0, 0, c.width, c.height).data.buffer)}, {pixelRatio:S2}); } catch(e){}
}
var FLLY = ["fl-line", "fl-line-z", "fl-pl", "fl-pl-z"];
function flAddLayers(m, before){
  if(m.getSource("fl")) return; FLKEY = "";
  m.addSource("fl", {type:"geojson", data:{type:"FeatureCollection", features:[]}}); flImg(m);
  var col = token("--ink") || "#17212C", line = {"line-color":col, "line-opacity":.55, "line-width":["interpolate", ["linear"], ["zoom"], 1, 1.2, 8, 1.8], "line-dasharray":[3, 2.5]};
  var sym = {"icon-image":"flplane", "icon-size":["interpolate", ["linear"], ["zoom"], 1, .8, 8, 1.05], "icon-rotate":["-", ["get", "r"], 45], "icon-rotation-alignment":"map", "icon-allow-overlap":true, "icon-ignore-placement":true};
  [["fl-line", 0], ["fl-line-z", 1]].forEach(function(x){ m.addLayer(Object.assign({id:x[0], type:"line", source:"fl", filter:["all", ["==", ["geometry-type"], "LineString"], ["==", ["get", "z"], x[1]]], layout:{"line-cap":"round"}, paint:line}, x[1] ? {maxzoom:6} : {}), before); });
  [["fl-pl", 0], ["fl-pl-z", 1]].forEach(function(x){ m.addLayer(Object.assign({id:x[0], type:"symbol", source:"fl", filter:["all", ["==", ["geometry-type"], "Point"], ["==", ["get", "z"], x[1]]], layout:sym}, x[1] ? {maxzoom:6} : {}), before); });
}
var FLKEY = "";
function flSet(){
  var src = mapReady && map.getSource("fl"); if(!src) return;
  var t = S && S.trips && T(), fl = t && !t.ziel && !zsOn() ? t.flights || [] : [], ad = allOn();
  var k = JSON.stringify([fl, ad ? "" : cur]); if(k===FLKEY) return; FLKEY = k;
  src.setData(flGeo(fl.map(function(f){ return {f:f}; }), function(f){ return ad || f.dd===cur || f.ad===cur; }));
}
/* Bogen/Flugzeug antippen: Pop-up mit Strecke, Zeiten, Flugnummer und „Im Tagesplan zeigen“ */
function flAt(m, x, y){ var ls = FLLY.filter(function(l){ return m.getLayer(l); }); if(!ls.length) return null; var fs = [];
  try { fs = m.queryRenderedFeatures([[x-12, y-12], [x+12, y+12]], {layers:ls}); } catch(e){} return fs[0] ? fs[0].properties : null; }
function flPop(f, tid, x, y, cont){
  var r = cont.getBoundingClientRect(), a = $("flAnc");
  if(!a){ a = document.createElement("i"); a.id = "flAnc"; a.setAttribute("aria-hidden", "true"); a.style.cssText = "position:fixed;width:2px;height:2px;pointer-events:none;"; document.body.appendChild(a); }
  a.style.left = Math.round(r.left + x - 1)+"px"; a.style.top = Math.round(r.top + y - 1)+"px";
  var h = "<div class=\"vp-h fl-pop\">"+ic("plane", "ii")+" "+esc(f.a.c+" → "+f.b.c)+"</div><p class=\"fl-pp\">"+esc((f.a.ci || f.a.n)+" → "+(f.b.ci || f.b.n))+"<br>"+esc(flSub(f))+"</p>"+(tid===S.cur ? flBkLine(f).replace("<small", "<p").replace("</small>", "</p>").replace("fl-bk", "fl-bk fl-pp") : "")+
    (tid===S.cur && dayByKey(f.dd) ? "<button type=\"button\" role=\"menuitem\" data-act=\"flday\" data-day=\""+f.dd+"\"><span class=\"ai\">"+ic("cal")+"</span><span>Im Tagesplan zeigen</span></button>" : "");
  jpPopover("", a, h, "flpop");
}
function flTap(x, y){
  if(!map || !mapReady) return false; var pr = flAt(map, x, y); if(!pr) return false;
  var f = (T().flights || []).filter(function(q){ return q.id===pr.id; })[0]; if(!f) return false;
  flPop(f, S.cur, x, y, map.getContainer()); return true;
}
function rtAddLayers(){
  RTKEY = ""; CSSC = {};
  if(map.getSource("rt")) return;
  map.addSource("rt", {type:"geojson", data:{type:"FeatureCollection", features:[]}, tolerance:.2});
  STKEY = "-"; map.addSource("subst", {type:"geojson", data:{type:"FeatureCollection", features:[]}});
  var lay = Object.assign({}, OV.lay);
  map.addLayer({id:"rt-case", type:"line", source:"rt", layout:lay, paint:{"line-color":token("--land") || "#fff", "line-width":ovRtW(OV.rt.case), "line-opacity":["*", OV.rt.caseOp, ["get","o"]]}}, LBLB); // Route über allen ÖPNV-Linien, aber unter Straßen- und Ortsnamen
  // Strichmuster in Linienbreiten (SVG „1 6“ bei 3 px = Punkte, „2 7“ Hotelweg, „6 6“ Luftlinie mit dem Auto)
  [["rt-line", "", null], ["rt-dot", "1 6", [.34, 2]], ["rt-hdot", "2 7", [.57, 2]], ["rt-dash", "6 6", [1.34, 1.34]]].forEach(function(x){
    var paint = {"line-color":["get","c"], "line-width":ovRtW(), "line-opacity":["get","o"]}; if(x[2]) paint["line-dasharray"] = x[2];
    map.addLayer({id:x[0], type:"line", source:"rt", filter:["==", ["get","d"], x[1]], layout:lay, paint:paint}, LBLB); });
  map.addLayer({id:"subst", type:"circle", source:"subst", minzoom:OV.z.stop, maxzoom:OV.z.stopIcon, filter:stZ(true), paint:STPAINT("metro")}, "rt-case"); // New York: U-Bahn-Stationen wie alle Stationen
  // ab Zoom 14 Symbol des Verkehrsmittels statt Punkt (wie in den anderen Städten)
  map.addLayer({id:"subst-ic", type:"symbol", source:"subst", minzoom:OV.z.stopIcon, layout:{"icon-image":"ts|metro", "icon-size":ovZx(OV.w.stopIcon, OV.w.stopIconX), "icon-allow-overlap":true, "icon-ignore-placement":true, "symbol-sort-key":["-", 0, SR]}});
  // Name + Linien-Plaketten wie in den anderen Städten (gleiches Bild „tn|…“, Plaketten ab Zoom 14,5), mit Kollisionsprüfung statt SVG; Namen wegen des dichten Netzes je Rang eine Zoomstufe später
  map.addLayer({id:"subst-lbl", type:"symbol", source:"subst", minzoom:OV.z.stopName, filter:zStep(["==", ["get","h"], 0], [[13, [">=", SR, 3]], [14, [">=", SR, 2]], [15, null]]), layout:{"symbol-sort-key":["-", 0, SR], "icon-image":dstImg("lb"),
    "icon-anchor":["case", ["==", ["get","f"], 1], "top-right", "top-left"], "icon-offset":["step", ["zoom"], ["case", ["==", ["get","f"], 1], ["literal", [-6, -10]], ["literal", [6, -10]]], 14, ["case", ["==", ["get","f"], 1], ["literal", [-13, -10]], ["literal", [13, -10]]]], "icon-padding":2}}, "subst-ic"); // f = 1: Name links (stFlip) // Namen weichen einander aus (Symbole sperren nichts, wie dst)
  mkAddLayers();
}
/* Name links statt rechts vom Symbol, wo er sonst unter die Kartenknöpfe (#ctrl) oder über den Rand liefe (MapLibre kann Bild-Anker nicht selbst ausweichen lassen);
   nach jedem Verschieben neu, Daten nur bei Änderung */
var STF = null, STFL = "";
function stFlip(){
  if(!STF || !mapReady || !map.getSource("subst") || map.getZoom() < OV.z.stopName) return;
  var mr = map.getContainer().getBoundingClientRect(), W = mr.width, H = mr.height, rs = [], z = map.getZoom(), ox = z >= 14 ? 13 : 6, dl = isDark() ? "d" : "l";
  [$("rail"), $("edgeBtn")].concat([].slice.call(document.querySelectorAll("#ctrl .cg"))).forEach(function(el){ if(!el || el.hidden) return; var r = el.getBoundingClientRect(); if(r.width && r.height) rs.push([r.left - mr.left - 4, r.top - mr.top - 4, r.right - mr.left + 4, r.bottom - mr.top + 4]); });
  var hit = function(x0, y0, x1, y1){ return rs.some(function(r){ return x0 < r[2] && x1 > r[0] && y0 < r[3] && y1 > r[1]; }); };
  var on = [], b = map.getBounds().toArray(); // nur Stationen im Bild
  STF.features.forEach(function(f){ var p = f.properties, c = f.geometry.coordinates; p.f = 0; if(p.h || c[0] < b[0][0] || c[0] > b[1][0] || c[1] < b[0][1] || c[1] > b[1][1]) return;
    var im = map.getImage("tn|"+p.n+"|"+(z >= 14.5 ? p.lb : "")+"|"+dl), w = im ? im.data.width/im.pixelRatio : 150, h = im ? im.data.height/im.pixelRatio : 36, q = map.project(c);
    if(!hit(q.x + ox, q.y - 10, q.x + ox + w, q.y - 10 + h) && q.x + ox + w <= W) return;
    if(q.x - ox - w >= 0 && !hit(q.x - ox - w, q.y - 10, q.x - ox, q.y - 10 + h)){ p.f = 1; on.push(p.i); } });
  var k = on.join(","); if(k===STFL) return; STFL = k; map.getSource("subst").setData(STF);
}
/* Umstiegsknoten New York: Station → Knotennummer (Union-Find über die MTA-Umstiege NET.t zwischen Stationen gleichen Namens); einmal berechnet */
var STCX = null;
function stCx(){
  if(STCX) return STCX;
  var S = TRANSIT.stations, par = S.map(function(_, i){ return i; }), byN = {};
  var f = function(i){ while(par[i]!==i) i = par[i] = par[par[i]]; return i; };
  S.forEach(function(st, i){ (byN[st[0]] = byN[st[0]] || []).push(i); });
  var nk = function(si){ var n = NET.s[si], c = byN[n[0]] || [], b = -1, bd = 60; c.forEach(function(i){ var d = Math.hypot(S[i][1]-n[1], S[i][2]-n[2]); if(d < bd){ bd = d; b = i; } }); return b; };
  (NET.t || []).forEach(function(t){ if(NET.s[t[0]][0]!==NET.s[t[1]][0]) return; var a = nk(t[0]), b = nk(t[1]); if(a > -1 && b > -1) par[f(a)] = f(b); });
  return (STCX = S.map(function(_, i){ return f(i); }));
}
/* U-Bahn-Stationen New York als Kartenebene (Punkte auf der Grafikkarte); Linien-Kreise und Namen nur ganz nah im Overlay */
var STKEY = "";
function stSet(on){
  var src = mapReady && map.getSource("subst"); if(!src) return;
  var ids = []; if(on) TRANSIT.stations.forEach(function(st, i){ if(stationOn(st)) ids.push(i); });
  var k = ids.join(",")+"|"+Object.keys(offSub).filter(function(c){ return offSub[c]; }).join(","); if(k===STKEY) return; STKEY = k;
  // Umstiegsknoten (gleicher Name + Umstieg laut MTA, z. B. Times Sq-42 St: 1/2/3, 7, S, N/Q/R/W) = ein Name mit allen Linien-Plaketten, an der mittleren Station
  var cx = stCx(), grp = {}, mem = {}, xk = {}; ids.forEach(function(i){ (mem[cx[i]] = mem[cx[i]] || []).push(i); });
  Object.keys(mem).forEach(function(k){ var m = mem[k], x = 0, y = 0, ls = [];
    m.forEach(function(i){ var st = TRANSIT.stations[i]; x += st[1]/m.length; y += st[2]/m.length; stLines(st).forEach(function(r){ if(ls.indexOf(r) < 0) ls.push(r); }); });
    var h = m.reduce(function(a, i){ var A = TRANSIT.stations[a], B = TRANSIT.stations[i]; return Math.hypot(B[1]-x, B[2]-y) < Math.hypot(A[1]-x, A[2]-y) ? i : a; }, m[0]);
    var x = ls.map(function(r){ return (LINECOL[r] || ["#808183"])[0]; }).filter(function(c, j, a){ return a.indexOf(c)===j; }).length > 1 ? 1 : 0; // Umstieg: mehrere Linienfarben
    m.forEach(function(i){ grp[i] = i===h ? ls : null; xk[i] = x; }); });
  STF = {type:"FeatureCollection", features:ids.map(function(i){ var st = TRANSIT.stations[i], l = llW(st[1], st[2]), ls = grp[i] || [], n = ls.length;
    var lb = ls.filter(lineOn).map(function(r){ return r+","+(LINECOL[r] || ["#808183"])[0]; }).join(";"); // Linien-Plaketten: Kürzel + Originalfarbe der haltenden Linien
    return {type:"Feature", properties:{i:i, r:grp[i] ? (n >= 4 ? 3 : n >= 2 ? 2 : 1) : 1, n:st[0], lb:lb, h:grp[i] ? 0 : 1, x:xk[i], f:0}, geometry:{type:"Point", coordinates:[l.lo, l.la]}}; })};
  STFL = ""; src.setData(STF); stFlip();
}
/* ---------- Kartenpunkte auf der Grafikkarte: Stopps, Wünsche, Hotels, Fotos und ihre Beschriftungen als MapLibre-Symbole.
   Jedes Aussehen wird einmal auf eine Leinwand gezeichnet (Bildname = Aussehen), danach verschiebt/zoomt/dreht die Grafikkarte nur noch.
   Daten werden nur neu gesetzt, wenn sich Punkte ändern; Tipp-Positionen (MK, ZSMK, PHMK …) rechnet drawOverlay weiter selbst. ---------- */
var MKCV = {}; // gezeichnete Bilder je Name (für Effekte über der Karte, z. B. Punkte ploppen)
var MKF = [], MKKEY = "", MKIM = {}, MKDPR = Math.min(3, Math.max(1, window.devicePixelRatio || 1)), MKCOL = {}, MKPH = new Map(), MKPHN = 0;
function mkCol(c){ c = String(c||""); if(/^#[0-9a-f]{3,8}$/i.test(c)) return c; var k = c+(isDark() ? "|d" : ""); if(MKCOL[k]) return MKCOL[k];
  var e = document.createElement("i"); e.style.cssText = "position:absolute;visibility:hidden"; e.style.color = c; document.body.appendChild(e); var v = getComputedStyle(e).color; e.remove(); return (MKCOL[k] = v || c); }
function mkFont(w, px, v){ return w+" "+px+"px "+(token(v || "--f-round") || "system-ui, sans-serif"); }
/* Bild einmal zeichnen und der Karte geben; Größe in Bildschirmpunkten, Mittelpunkt = Kartenpunkt */
function mkImg(name, w, h, draw){
  if(MKIM[name]) return name;
  var c = document.createElement("canvas"); c.width = Math.ceil(w*MKDPR); c.height = Math.ceil(h*MKDPR);
  var g = c.getContext("2d", {willReadFrequently:true}); g.scale(MKDPR, MKDPR); draw(g, w/2, h/2);
  try { if(map.hasImage(name)) map.removeImage(name); map.addImage(name, g.getImageData(0, 0, c.width, c.height), {pixelRatio:MKDPR}); MKIM[name] = 1; MKCV[name] = c; } catch(e){}
  return name;
}
/* ÖPNV-Plaketten wie Apple Karten, bei Bedarf gezeichnet (Bildname = Inhalt):
   tl|4 · N4|#E2001A = Linien-Plakette(n) an der Linie · tb|20|#2F6BC8|Madison|l = Bus-Plakette mit Name an der Linie · ts|tram = Stationssymbol */
var TPF = "600 10.5px -apple-system, BlinkMacSystemFont, system-ui, sans-serif";
function tpInk(c){ var m = /^#?([0-9a-f]{6})$/i.exec(c||""); if(!m) return "#fff"; var n = parseInt(m[1], 16), r = n >> 16, g = n >> 8 & 255, b = n & 255; return .299*r + .587*g + .114*b > 170 ? "#16202a" : "#fff"; }
function tpRow(list){ // [[Nummer, Farbe], …] → Zeilen mit Plaketten; bis 10 je Zeile, damit große Umstiegsknoten (Times Sq-42 St: 9 Linien) einzeilig bleiben
  var cv = document.createElement("canvas").getContext("2d"); cv.font = TPF;
  var H = 15, gap = 2.5, rows = [[]], rw = [0], max = 10;
  list.forEach(function(x){ if(x[0]==="/"){ if(rows[rows.length-1].length){ rows.push([]); rw.push(0); } return; } var w = /^[@#]/.test(x[0]) ? H : Math.max(H, Math.ceil(cv.measureText(x[0]).width) + 8); if(rows[rows.length-1].length >= max){ rows.push([]); rw.push(0); } var r = rows.length - 1; rows[r].push([x[0], x[1], w]); rw[r] += w + (rows[r].length > 1 ? gap : 0); });
  return {rows:rows, W:Math.max.apply(null, rw) + 2, H:rows.length*(H + gap) - gap + 2, h:H, gap:gap};
}
/* Klassen-Symbol (h × h): @long Fernverkehr rot, @reg Regionalverkehr blau (Zug von vorn), @sbahn grüner Kreis mit S */
var TPCLS = {long:"#C8102E", reg:"#2F5C9E", sbahn:"#2E8B3D"};
function tpCls(g, x, y, k, h){ var col = TPCLS[k] || "#3B4A5A", s = h/16;
  g.save(); g.translate(x, y); g.scale(s, s);
  if(k==="sbahn"){ g.beginPath(); g.arc(8, 8, 7.6, 0, 7); g.fillStyle = col; g.fill(); g.fillStyle = "#fff"; g.font = "800 11px -apple-system, BlinkMacSystemFont, system-ui, sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("S", 8, 8.6); g.restore(); return; }
  tpRR(g, .4, .4, 15.2, 15.2, 3.6); g.fillStyle = col; g.fill();
  g.fillStyle = "#fff"; if(k==="long"){ g.beginPath(); g.moveTo(4.4, 10.8); g.lineTo(4.4, 6); g.quadraticCurveTo(4.6, 3, 8, 3); g.quadraticCurveTo(11.4, 3, 11.6, 6); g.lineTo(11.6, 10.8); g.closePath(); g.fill(); g.fillStyle = col; g.fillRect(5.6, 5, 4.8, 2.2); }
  else { tpRR(g, 4.6, 3.4, 6.8, 7.4, 1.6); g.fill(); g.fillStyle = col; g.fillRect(5.7, 4.6, 4.6, 2.6); }
  g.fillStyle = col; g.beginPath(); g.arc(6.3, 9.1, .75, 0, 7); g.arc(9.7, 9.1, .75, 0, 7); g.fill();
  g.strokeStyle = "#fff"; g.lineWidth = 1.1; g.lineCap = "round"; g.beginPath(); g.moveTo(6, 11.4); g.lineTo(5, 12.8); g.moveTo(10, 11.4); g.lineTo(11, 12.8); g.stroke();
  g.restore(); }
/* Verkehrsmittel-Symbol am Anfang einer Linienreihe (#tram, #bus …), wenn eine Haltestelle mehrere Arten hat: Tram mit Stromabnehmer, Bus breit mit Rädern */
var TPMCOL = OV.col.sm;
function tpMode(g, x, y, m, h){ var col = TPMCOL[m] || "#3B4A5A", s = h/16;
  g.save(); g.translate(x, y); g.scale(s, s); tpRR(g, .4, .4, 15.2, 15.2, 3.6); g.fillStyle = col; g.fill(); g.fillStyle = "#fff"; g.strokeStyle = "#fff"; g.lineCap = "round";
  if(m==="ferry"){ g.beginPath(); g.moveTo(2.6, 8.4); g.lineTo(13.4, 8.4); g.lineTo(11.6, 11.4); g.lineTo(4.4, 11.4); g.closePath(); g.fill(); tpRR(g, 5.4, 4.6, 5.2, 3.2, .9); g.fill(); g.fillRect(7.4, 2.8, 1.2, 2); // Fähre: Rumpf, Aufbau, Schornstein, Welle
    g.lineWidth = .9; g.beginPath(); g.moveTo(2.8, 13.4); g.quadraticCurveTo(4.4, 12.4, 6, 13.4); g.quadraticCurveTo(7.6, 14.4, 9.2, 13.4); g.quadraticCurveTo(10.8, 12.4, 12.6, 13.4); g.stroke(); }
  else if(m==="bus"){ tpRR(g, 3.2, 3.4, 9.6, 8.2, 1.8); g.fill(); g.fillStyle = col; g.fillRect(4.3, 4.6, 7.4, 3); g.beginPath(); g.arc(5.6, 9.6, .7, 0, 7); g.arc(10.4, 9.6, .7, 0, 7); g.fill(); g.fillStyle = "#fff"; g.fillRect(4.2, 11.6, 1.8, 1.6); g.fillRect(10, 11.6, 1.8, 1.6); }
  else if(m==="funi"){ g.lineWidth = .9; g.beginPath(); g.moveTo(2.2, 4.4); g.lineTo(13.8, 1.8); g.moveTo(8, 3.1); g.lineTo(8, 5.6); g.stroke(); // Seilbahn: Seil, Gehänge, Kabine
    tpRR(g, 4.4, 5.6, 7.2, 7.4, 1.8); g.fill(); g.fillStyle = col; g.fillRect(5.4, 6.8, 2.2, 2.6); g.fillRect(8.4, 6.8, 2.2, 2.6); }
  else if(m==="metro"){ tpRR(g, 4.2, 2.6, 7.6, 9, 2.4); g.fill(); g.fillStyle = col; g.fillRect(5.3, 4.2, 2.3, 2.6); g.fillRect(8.4, 4.2, 2.3, 2.6); // U-Bahn: zwei Frontfenster, ohne Stromabnehmer
    g.beginPath(); g.arc(6.2, 9.4, .7, 0, 7); g.arc(9.8, 9.4, .7, 0, 7); g.fill(); g.lineWidth = 1.1; g.beginPath(); g.moveTo(6, 11.6); g.lineTo(5, 13); g.moveTo(10, 11.6); g.lineTo(11, 13); g.stroke(); }
  else if(railFam(m)){ g.beginPath(); g.moveTo(4, 11.4); g.lineTo(4, 5.6); g.quadraticCurveTo(4, 2.4, 8, 2.4); g.quadraticCurveTo(12, 2.4, 12, 5.6); g.lineTo(12, 11.4); g.closePath(); g.fill(); // Zug: runde Front, eine Scheibe, Schienen
    g.fillStyle = col; tpRR(g, 5.3, 4, 5.4, 2.8, 1.2); g.fill(); g.beginPath(); g.arc(6.1, 9.3, .7, 0, 7); g.arc(9.9, 9.3, .7, 0, 7); g.fill();
    g.lineWidth = .9; g.beginPath(); g.moveTo(3, 13.4); g.lineTo(13, 13.4); g.moveTo(5.6, 11.4); g.lineTo(4.6, 13.4); g.moveTo(10.4, 11.4); g.lineTo(11.4, 13.4); g.stroke(); }
  else { g.lineWidth = .9; g.beginPath(); g.moveTo(6, 2); g.lineTo(10, 2); g.moveTo(8, 2); g.lineTo(8, 4); g.stroke(); tpRR(g, 4.6, 4, 6.8, 7.4, 1.6); g.fill(); g.fillStyle = col; g.fillRect(5.7, 5.2, 4.6, 2.4); // Tram/Stadtbahn: mit Stromabnehmer
    g.beginPath(); g.arc(6.3, 9.5, .7, 0, 7); g.arc(9.7, 9.5, .7, 0, 7); g.fill(); g.lineWidth = 1.1; g.beginPath(); g.moveTo(6, 11.6); g.lineTo(5, 13); g.moveTo(10, 11.6); g.lineTo(11, 13); g.stroke(); }
  g.restore(); }
function tpRR(g, x, y, w, h, r){ g.beginPath(); g.moveTo(x+r, y); g.arcTo(x+w, y, x+w, y+h, r); g.arcTo(x+w, y+h, x, y+h, r); g.arcTo(x, y+h, x, y, r); g.arcTo(x, y, x+w, y, r); g.closePath(); }
/* Stationsname in der Systemschrift (auf dem iPhone SF, wie Apple Karten) fett mit Rand, darunter die Linien-Plaketten; Bezugspunkt links Mitte der Namenszeile */
function tpName(id, n, lb, dark){
  var F = "700 13px -apple-system, BlinkMacSystemFont, system-ui, sans-serif", cv = document.createElement("canvas").getContext("2d"); cv.font = F;
  var words = String(n||"").split(" "), lines = [""], maxW = 150;
  words.forEach(function(w){ var t = lines[lines.length-1] ? lines[lines.length-1]+" "+w : w; if(cv.measureText(t).width > maxW && lines[lines.length-1]) lines.push(w); else lines[lines.length-1] = t; });
  lines = lines.slice(0, 2).filter(Boolean);
  var list = String(lb||"").split(";").map(function(x){ var i = x.lastIndexOf(","); return i > 0 ? [x.slice(0, i), x.slice(i+1)] : null; }).filter(Boolean);
  var R = list.length ? tpRow(list) : null, LH = 16, tw = Math.max.apply(null, [0].concat(lines.map(function(l){ return cv.measureText(l).width; })));
  if(!lines.length && !R) return false;
  var W = Math.ceil(Math.max(tw + 6, R ? R.W + 2 : 0)), H = lines.length ? Math.ceil(lines.length*LH + 4 + (R ? R.H + 3 : 0)) : Math.ceil(R.H + 5);
  mkImg(id, W, H, function(g){
    g.font = F; g.textBaseline = "middle"; g.lineJoin = "round";
    lines.forEach(function(l, i){ var y = 2 + LH/2 + i*LH; g.lineWidth = 3.2; g.strokeStyle = dark ? "rgba(17,26,34,.92)" : "rgba(255,255,255,.95)"; g.strokeText(l, 2, y); g.fillStyle = dark ? "#f1f4f7" : "#121a23"; g.fillText(l, 2, y); });
    if(R){ g.font = TPF; g.textAlign = "center"; var y0 = lines.length ? 2 + lines.length*LH + 3 : 2.5; // ohne Namen: Plakettenreihe mittig neben dem Symbol
      R.rows.forEach(function(row, ri){ var x = 2, y = y0 + ri*(R.h + R.gap);
        row.forEach(function(b){ if(/^[@#]/.test(b[0])){ (b[0].charAt(0)==="@" ? tpCls : tpMode)(g, x, y, b[0].slice(1), R.h); g.font = TPF; g.textAlign = "center"; g.textBaseline = "middle"; x += b[2] + R.gap; return; }
          tpRR(g, x, y, b[2], R.h, 3.2); g.fillStyle = b[1]; g.fill(); g.fillStyle = tpInk(b[1]); g.fillText(b[0], x + b[2]/2, y + R.h/2 + .5); x += b[2] + R.gap; }); }); }
  });
  return true;
}
/* Bus-Beschriftung wie Apple Karten: Plakette mit der Nummer in der Linienfarbe, rechts daneben der Name in derselben Farbe mit hellem Rand */
function tpBus(id, k, c, n, dark){
  var R = tpRow([[k, c]]), F = "600 11.5px -apple-system, BlinkMacSystemFont, system-ui, sans-serif", cv = document.createElement("canvas").getContext("2d"); cv.font = F;
  var tw = n ? Math.ceil(cv.measureText(n).width) + 8 : 0, W = R.W + tw + 2, H = Math.max(R.H + 2, 16);
  mkImg(id, W, H, function(g){ var y = (H - R.h)/2, b = R.rows[0][0];
    g.font = TPF; g.textAlign = "center"; g.textBaseline = "middle";
    tpRR(g, 1, y, b[2], R.h, 3.2); g.fillStyle = c; g.fill(); g.lineWidth = 1; g.strokeStyle = "rgba(255,255,255,.95)"; g.stroke(); g.fillStyle = tpInk(c); g.fillText(b[0], 1 + b[2]/2, y + R.h/2 + .5);
    if(n){ g.font = F; g.textAlign = "left"; g.lineJoin = "round"; g.lineWidth = 3; g.strokeStyle = dark ? "rgba(17,26,34,.92)" : "rgba(255,255,255,.95)"; g.strokeText(n, b[2] + 5, H/2 + .5);
      g.fillStyle = dark ? tpLight(c) : c; g.fillText(n, b[2] + 5, H/2 + .5); } });
  return true;
}
function tpLight(c){ var h = c.replace("#", ""); if(h.length!==6) return c; var f = function(i){ var v = parseInt(h.substr(i, 2), 16); return Math.round(v + (255 - v)*.35).toString(16).padStart(2, "0"); }; return "#"+f(0)+f(2)+f(4); } // im Dunkelmodus heller, sonst kaum lesbar
function tpImg(id){
  if(!/^(t[lbsn]|pd)\|/.test(id)) return false;
  var p = id.split("|"), list = [];
  if(p[0]==="tb") return tpBus(id, p[1], p[2], p[3], p[4]==="d");
  if(p[0]==="pd"){ var dd = (+p[2] || 0)*ovAt(OV.w.off, 16), R = dd + 5.5; mkImg(id, 2*R, 2*R, function(g, x, y){ g.beginPath(); g.arc(x, y - dd, 3.6, 0, 7); g.fillStyle = "#fff"; g.fill(); g.beginPath(); g.arc(x, y - dd, 2.5, 0, 7); g.fillStyle = p[1]; g.fill(); }); return true; } // Stationspunkt auf der Linie: Versatz nach oben, gedreht auf die Seite der Linie
  if(p[0]==="tn") return tpName(id, p[1], p[2], p[3]==="d");
  if(p[0]==="ts"){ mkImg(id, 16, 16, function(g){ tpMode(g, 0, 0, p[1], 16); g.lineWidth = 1; g.strokeStyle = "rgba(255,255,255,.9)"; tpRR(g, .9, .9, 14.2, 14.2, 3.3); g.stroke(); }); return true; } // gleiches Symbol wie vor den Linienreihen
  if(p[0]==="tl"){ var c = p[2] || "#5B6B7A"; String(p[1]||"").split(" · ").filter(Boolean).forEach(function(k){ list.push([k, c]); }); }
  else String(p[1]||"").split(";").forEach(function(x){ var i = x.lastIndexOf(","); if(i > 0) list.push([x.slice(0, i), x.slice(i+1)]); });
  if(!list.length) return false;
  var R = tpRow(list);
  mkImg(id, R.W, R.H, function(g){ g.font = TPF; g.textAlign = "center"; g.textBaseline = "middle";
    R.rows.forEach(function(row, ri){ var x = 1, y = 1 + ri*(R.h + R.gap);
      row.forEach(function(b){ tpRR(g, x, y, b[2], R.h, 3.2); g.fillStyle = b[1]; g.fill(); g.fillStyle = tpInk(b[1]); g.fillText(b[0], x + b[2]/2, y + R.h/2 + .5); x += b[2] + R.gap; }); }); });
  return true;
}
function mkC(g, x, y, r, fill){ g.beginPath(); g.arc(x, y, r, 0, 2*Math.PI); g.fillStyle = mkCol(fill); g.fill(); }
function mkS(g, x, y, r){ g.save(); g.globalAlpha *= .22; g.beginPath(); g.ellipse(x, y + r*.28, r*1.02, r*.98, 0, 0, 2*Math.PI); g.fillStyle = "#0b1219"; g.fill(); g.restore(); }
function mkT(g, x, y, t, px, col, w){ g.font = mkFont(w || 700, px); g.fillStyle = mkCol(col); g.textAlign = "center"; g.textBaseline = "alphabetic"; g.fillText(t, x, y); }
/* Kategorie-Symbol aus den <symbol id="i-…">-Vorlagen (nur Striche) */
function mkIcon(g, cat, x, y, size, col){
  var sym = document.getElementById("i-"+cat); if(!sym) return;
  var vb = (sym.getAttribute("viewBox") || "0 0 24 24").split(/[\s,]+/).map(Number), k = size/vb[2];
  g.save(); g.translate(x - size/2, y - size/2); g.scale(k, k); g.translate(-vb[0], -vb[1]); g.strokeStyle = mkCol(col);
  [].forEach.call(sym.children, function(el){ var pth;
    if(el.tagName==="path") pth = new Path2D(el.getAttribute("d"));
    else if(el.tagName==="circle"){ pth = new Path2D(); pth.arc(+el.getAttribute("cx"), +el.getAttribute("cy"), +el.getAttribute("r"), 0, 2*Math.PI); }
    else return;
    g.lineWidth = +(el.getAttribute("stroke-width") || 2); g.lineCap = el.getAttribute("stroke-linecap") || "butt"; g.lineJoin = el.getAttribute("stroke-linejoin") || "miter"; g.stroke(pth); });
  g.restore();
}
function mkiPin(cat, ring, r, sw, cc, op){
  return mkImg("pin|"+cat+"|"+mkCol(ring)+"|"+r+"|"+sw+"|"+mkCol(cc)+"|"+op, 2*r + 10, 2*r + 14, function(g, x, y){ g.globalAlpha = op;
    mkS(g, x, y, r); mkC(g, x, y, r + sw/2, ring); mkC(g, x, y, r - sw/2, "#fff"); mkIcon(g, cat, x, y, r*1.1, cc); });
}
function mkiSeen(){ return mkImg("seen", 36, 40, function(g, x, y){ g.globalAlpha = .9; mkS(g, x, y, 11); mkC(g, x, y, 12.6, "#fff"); mkC(g, x, y, 10.4, "#7d8a96"); mkT(g, x, y + 4, "✓", 12, "#fff"); }); }
function mkiDot(cc, op){ return mkImg("dot|"+mkCol(cc)+"|"+op, 16, 18, function(g, x, y){ g.globalAlpha = .18; mkC(g, x, y + 1, 6, "#0b1219"); g.globalAlpha = op; mkC(g, x, y, 5.9, "#fff"); mkC(g, x, y, 4.1, cc); }); }
function mkiHotel(op){
  return mkImg("hotel|"+op, 34, 38, function(g, x, y){ g.globalAlpha = op; mkS(g, x, y, 12);
    g.fillStyle = "#fff"; g.beginPath(); g.roundRect(x - 13, y - 13, 26, 26, 8); g.fill();
    g.fillStyle = "#17212c"; g.beginPath(); g.roundRect(x - 10.5, y - 10.5, 21, 21, 6); g.fill();
    g.strokeStyle = "#fff"; g.lineWidth = 1.7; g.lineCap = "round"; g.lineJoin = "round";
    g.stroke(new Path2D("M"+(x-6)+" "+(y+5)+"v-9.5M"+(x-6)+" "+(y+1.5)+"h12v3.5M"+(x-6)+" "+(y+1.5)+"v-3.2h4.2a2.6 2.6 0 0 1 2.6 2.6")); mkC(g, x + 3.4, y - 2.2, 1.9, "#fff"); });
}
function mkiStop(t, fill, txt, R, op, nl, spot){
  var h = R*1.4 + 9;
  return mkImg("stop|"+t+"|"+mkCol(fill)+"|"+txt+"|"+R+"|"+op+"|"+(nl?1:0)+(spot?1:0), 2*h, 2*h, function(g, x, y){ g.globalAlpha = op;
    mkS(g, x, y, R + 1.5); mkC(g, x, y, R + 2.6, "#fff"); mkC(g, x, y, R, fill); mkT(g, x, y + R*.36, t, R*1.12, txt);
    g.globalAlpha = 1;
    if(nl){ var bx = x + R*.78, by = y - R*.78; mkC(g, bx, by, 7.4, "#fff"); mkC(g, bx, by, 5.8, "#C9772F"); mkT(g, bx, by + 3.2, "?", 9, "#fff", 800); }
    if(spot){ mkC(g, x + R*.72, y + R*.72, 5.2, "#fff"); mkC(g, x + R*.72, y + R*.72, 3.3, "#007AFF"); } });
}
/* Gewählter Stopp (R2-17, wie Apple Karten): Ballon mit Nummer steht auf einem feinen Stiel über dem Ort, kleiner Schatten am Fuß.
   Bildmitte = Ort (Stiel endet dort), daher kein eigener Anker nötig. NDL.L = Stiellänge, Ballon-Mitte liegt NDL.L + R über dem Ort. */
var NDL = {L:14};
function mkiNeedle(t, fill, txt, R, nl, spot){
  var L = NDL.L, h = L + 2*R + 10, w = R + 10;
  return mkImg("needle|"+t+"|"+mkCol(fill)+"|"+txt+"|"+R+"|"+(nl?1:0)+(spot?1:0), 2*w, 2*h, function(g, x, y){ var cy = y - L - R;
    g.save(); g.globalAlpha = .28; g.fillStyle = "#0b1219"; g.beginPath(); g.ellipse(x, y, 5, 1.8, 0, 0, 2*Math.PI); g.fill(); g.restore();
    g.strokeStyle = "#fff"; g.lineCap = "round"; g.lineWidth = 3.4; g.beginPath(); g.moveTo(x, cy + R); g.lineTo(x, y); g.stroke();
    g.strokeStyle = fill; g.lineWidth = 1.6; g.beginPath(); g.moveTo(x, cy + R); g.lineTo(x, y - .6); g.stroke();
    mkS(g, x, cy, R + 1.5); mkC(g, x, cy, R + 2.6, "#fff"); mkC(g, x, cy, R, fill); mkT(g, x, cy + R*.36, t, R*1.12, txt);
    if(nl){ var bx = x + R*.78, by = cy - R*.78; mkC(g, bx, by, 7.4, "#fff"); mkC(g, bx, by, 5.8, "#C9772F"); mkT(g, bx, by + 3.2, "?", 9, "#fff", 800); }
    if(spot){ mkC(g, x + R*.72, cy + R*.72, 5.2, "#fff"); mkC(g, x + R*.72, cy + R*.72, 3.3, "#007AFF"); } });
}
/* Foto-Marker: Ring, weißer Rand, Bild rund beschnitten; optional Nummer-Plakette. Das Bild lädt nach und wird dann ersetzt. */
function mkiPhoto(th, r, ring, op, num, txt){
  var id = MKPH.get(th); if(!id){ id = "f"+(++MKPHN); MKPH.set(th, id); }
  var name = "ph|"+id+"|"+r+"|"+mkCol(ring)+"|"+op+"|"+(num || "")+"|"+(txt || ""), h = r + 13;
  var draw = function(img){ return function(g, x, y){ g.globalAlpha = op;
    mkS(g, x, y, r + 2.5); mkC(g, x, y, r + 2.5, ring); mkC(g, x, y, r + .6, "#fff");
    g.save(); g.beginPath(); g.arc(x, y, r - .6, 0, 2*Math.PI); g.clip();
    if(img && img.naturalWidth){ var s = Math.max(2*r/img.naturalWidth, 2*r/img.naturalHeight), w = img.naturalWidth*s, hh = img.naturalHeight*s; g.drawImage(img, x - w/2, y - hh/2, w, hh); }
    else { g.fillStyle = "#d9dee3"; g.fill(); }
    g.restore();
    if(num){ var bx = x + r*.78, by = y - r*.78; mkC(g, bx, by, 9.5, "#fff"); mkC(g, bx, by, 7.8, ring); mkT(g, bx, by + 3.8, num, 11.5, txt || "#fff"); } }; };
  if(MKIM[name]) return name;
  mkImg(name, 2*h, 2*h, draw(null));
  var im = new Image(); im.decoding = "async";
  im.onload = function(){ if(!MKIM[name]) return; delete MKIM[name]; mkImg(name, 2*h, 2*h, draw(im)); map.triggerRepaint(); };
  im.src = th;
  return name;
}
function mkPt(p, img, z){ MKF.push({type:"Feature", properties:{t:"m", i:img, z:z, id:(p && p.id) || ""}, geometry:{type:"Point", coordinates:[Math.round(p.lo*1e6)/1e6, Math.round(p.la*1e6)/1e6]}}); }
/* Beschriftung als Glas-Pille rechts neben dem Punkt; pri ≥ 9 (Auswahl) immer sichtbar, sonst wichtigste zuerst ohne Überlappung */
function mkLbl(p, txt, dx, strong, pri, dy){
  var t = String(txt || ""); if(!t) return; if(t.length > 26) t = t.slice(0, 25)+"…";
  var name = "lbl|"+(isDark() ? "d" : "h")+(strong ? 1 : 0)+"|"+t;
  if(!MKIM[name]){ var cv = document.createElement("canvas").getContext("2d"), f = mkFont(strong ? 600 : 600, strong ? 11.5 : 11, "--f-body"); cv.font = f;
    var w = Math.ceil(cv.measureText(t).width) + 16;
    mkImg(name, w + 2, 22, function(g){ g.fillStyle = mkCol(token("--glass-hi") || "rgba(255,255,255,.86)"); g.strokeStyle = mkCol(token("--hair") || "rgba(0,0,0,.09)"); g.lineWidth = .5;
      g.beginPath(); g.roundRect(1, 1, w, 20, 10); g.fill(); g.stroke();
      g.font = f; g.fillStyle = mkCol(token("--ink") || "#17212c"); g.globalAlpha = strong ? 1 : .82; g.textAlign = "left"; g.textBaseline = "middle"; g.fillText(t, 9, 11.5); }); }
  MKF.push({type:"Feature", properties:{t:pri >= 9 ? "ls" : "l", i:name, z:100 - pri, o:[dx - 1, dy || 0]}, geometry:{type:"Point", coordinates:[Math.round(p.lo*1e6)/1e6, Math.round(p.la*1e6)/1e6]}});
}
function mkSet(){
  var src = mapReady && map.getSource("mk"); if(!src) return;
  var k = JSON.stringify(MKF); if(k===MKKEY) return; MKKEY = k;
  src.setData({type:"FeatureCollection", features:MKF});
}
function mkAddLayers(){
  MKKEY = ""; MKIM = {}; MKCOL = {};
  if(map.getSource("mk")) return;
  map.addSource("mk", {type:"geojson", data:{type:"FeatureCollection", features:[]}});
  var base = {"icon-image":["get","i"], "symbol-sort-key":["get","z"], "icon-rotation-alignment":"viewport", "icon-pitch-alignment":"viewport"};
  map.addLayer({id:"mk-lbl", type:"symbol", source:"mk", filter:["==", ["get","t"], "l"], layout:Object.assign({"icon-anchor":"left", "icon-offset":["get","o"], "icon-allow-overlap":false, "icon-padding":1}, base)});
  map.addLayer({id:"mk-lbl-sel", type:"symbol", source:"mk", filter:["==", ["get","t"], "ls"], layout:Object.assign({"icon-anchor":"left", "icon-offset":["get","o"], "icon-allow-overlap":true}, base)});
  // Punkte über den Beschriftungen, immer alle sichtbar (Bildränder samt Schatten wären als Sperrfläche zu groß; Beschriftungen weichen nur einander aus)
  map.addLayer({id:"mk", type:"symbol", source:"mk", filter:["==", ["get","t"], "m"], layout:Object.assign({"icon-allow-overlap":true, "icon-ignore-placement":true}, base)});
}
/* ---------- Weit rausgezoomt: je Ziel ein runder Fotokreis statt der einzelnen Punkte ----------
   Unter FARZ rücken Stopps, Wünsche, Hotel und Wege zu einem Haufen zusammen → stattdessen alle eigenen Reisen und Ziele als Kreis
   (gewählte groß, andere klein; beobachtete nur, wenn gewählt). Kreise derselben Reise, die sich berühren, verschmelzen (Reisename + Zahl). */
// Klicktests: die Testreise steht nach dem Anlegen in der Weltansicht (Zoom 1,2) und viele Tests prüfen dort Wege/Punkte → aus, außer der eigene Test setzt FARZ = 9
var FARZ = /[?&]rptest\b/.test(location.search) ? 0 : 9, TCMK = [];
function farOn(){ return !!map && map.getZoom() < FARZ && !(NAV && NAV.pts) && !pick && !vmPick && !viaPick; }
function farCurId(){ var zs = zsOn(); return zs ? (zs===BRW ? "" : zs) : S.cur; }
function farItems(){
  var out = [], cid = farCurId();
  Object.keys(S.trips||{}).forEach(function(tid){
    var t = S.trips[tid]; if(!t || t.arch || (t.starter && t.seed) || (isViewerOf(tid) && tid!==cid)) return;
    var os = (t.orte||[]).filter(hasLoc).map(function(o){ return {la:+o.la, lo:+o.lo, n:o.n || t.name}; });
    if(!os.length){ var h = (t.hotels||[]).filter(hasLoc)[0], pl = t.places || {}, k = h ? null : Object.keys(pl).filter(function(id){ return hasLoc(pl[id]); })[0];
      if(h) os = [{la:+h.la, lo:+h.lo, n:t.name}]; else if(k) os = [{la:+pl[k].la, lo:+pl[k].lo, n:t.name}]; }
    os.forEach(function(o){ out.push({tid:tid, t:t, la:o.la, lo:o.lo, n:o.n, cur:tid===cid, all:os.length}); });
  });
  return out;
}
function mkiTrip(th, r, col, ini, ziel, badge){
  var key = th ? (MKPH.get(th) || (MKPH.set(th, "f"+(++MKPHN)), MKPH.get(th))) : "";
  var name = "trip|"+key+"|"+r+"|"+mkCol(col)+"|"+(ziel ? "z" : ini)+"|"+(badge || "")+"|"+(isDark() ? "d" : "h"), h = r + 14;
  var draw = function(img){ return function(g, x, y){
    mkS(g, x, y, r + 3); mkC(g, x, y, r + 3, "#fff");
    g.save(); g.beginPath(); g.arc(x, y, r, 0, 2*Math.PI); g.clip();
    if(img && img.naturalWidth){ var k = Math.max(2*r/img.naturalWidth, 2*r/img.naturalHeight), w = img.naturalWidth*k, hh = img.naturalHeight*k; g.drawImage(img, x - w/2, y - hh/2, w, hh); }
    else if(ziel){ g.fillStyle = "#fff"; g.fill(); }
    else { g.fillStyle = mkCol(col); g.fill(); mkT(g, x, y + r*.36, ini, r*.95, "#fff"); }
    g.restore();
    if(ziel && !(img && img.naturalWidth)){ var sc = r/11; g.save(); g.translate(x - 10*sc, y - 10*sc); g.scale(sc, sc); g.strokeStyle = mkCol(col); g.lineWidth = 1.9; g.lineJoin = "round"; g.stroke(new Path2D("M6.8 3h6.4A1.8 1.8 0 0 1 15 4.8v11.1a.8.8 0 0 1-1.3.6L10 13.4l-3.7 3.1a.8.8 0 0 1-1.3-.6V4.8A1.8 1.8 0 0 1 6.8 3z")); g.restore(); }
    if(badge){ var bx = x + r*.74, by = y - r*.74; mkC(g, bx, by, 10, "#fff"); mkC(g, bx, by, 8.3, "#007AFF"); mkT(g, bx, by + 4, String(badge), 11.5, "#fff"); } }; };
  if(MKIM[name]) return name;
  mkImg(name, 2*h, 2*h, draw(null));
  if(th){ var im = new Image(); im.decoding = "async"; im.onload = function(){ if(!MKIM[name]) return; delete MKIM[name]; mkImg(name, 2*h, 2*h, draw(im)); map.triggerRepaint(); }; im.src = th; }
  return name;
}
function farDraw(MK){
  var its = farItems(), groups = [];
  its.forEach(function(it){ var q = pt(it); it.q = q; it.r = it.cur ? 22 : 15;
    var g = groups.filter(function(g){ return g.tid===it.tid && Math.hypot(g.q[0]-q[0], g.q[1]-q[1]) < 2*it.r + 8; })[0];
    if(g) g.its.push(it); else groups.push({tid:it.tid, t:it.t, q:q, la:it.la, lo:it.lo, r:it.r, cur:it.cur, its:[it]}); });
  groups.sort(function(a, b){ return a.cur - b.cur; }); // gewählte Reise zuletzt = oben
  // andere Reise liegt unter dem Kreis der gewählten (z. B. Roadtrip um dieselbe Stadt): daneben rücken statt verdecken
  groups.filter(function(g){ return g.cur; }).forEach(function(c){ groups.forEach(function(g){ if(g.cur) return;
    var dx = g.q[0] - c.q[0], dy = g.q[1] - c.q[1], d = Math.hypot(dx, dy), need = c.r + g.r + 8; if(d >= need) return;
    if(d < 1){ dx = .7; dy = .7; d = Math.hypot(dx, dy); }
    var q = [c.q[0] + dx/d*need, c.q[1] + dy/d*need]; try { var ll = map.unproject(q); g.q = q; g.la = ll.lat; g.lo = ll.lng; } catch(e){} }); });
  groups.forEach(function(g){
    var t = g.t, n = g.its.length, ph = t.ziel ? null : tripCover(g.tid), th = ph && thumbOf(ph);
    var nm = n > 1 || g.its[0].all < 2 ? (t.name || g.its[0].n) : g.its[0].n;
    mkPt(g, mkiTrip(th, g.r, t.ziel ? "#17212c" : tripColor(g.tid), tripInitials(t.name), !!t.ziel, n > 1 ? n : 0), g.cur ? 22 : 8);
    mkLbl(g, nm, g.r + 9, g.cur, g.cur ? 9 : 4);
    if(!onScreen(g.q, 40)) return;
    TCMK.push({x:g.q[0], y:g.q[1], r:g.r, tid:g.tid, cur:g.cur, la:g.la, lo:g.lo, pts:g.its.map(function(i){ return {la:i.la, lo:i.lo}; }), all:g.its[0].all});
    MK.push({x0:g.q[0]-g.r, y0:g.q[1]-g.r, x1:g.q[0]+g.r, y1:g.q[1]+g.r});
  });
}
// Kreis antippen: gewählte Reise → hineinzoomen; andere Reise/Ziel → Pop-up wie auf der Profil-Weltkarte (Öffnen · Teilen …)
function farTap(x, y){
  var h = TCMK.filter(function(m){ return Math.hypot(m.x-x, m.y-y) < m.r + 8; }).sort(function(a, b){ return (b.cur - a.cur) || (Math.hypot(a.x-x, a.y-y) - Math.hypot(b.x-x, b.y-y)); })[0];
  if(!h) return false;
  var t = S.trips[h.tid]; if(!t) return false;
  if(h.cur){
    if(t.ziel){ zsFit(h.tid); return true; }
    if(h.pts.length > 1) fitPoints(h.pts, 1.6);
    else if(h.all < 2){ fitAll(); }
    else { var ins = insets(); try { map.stop(); map.flyTo({center:[h.lo, h.la], zoom:12, offset:[Math.round((ins.left - ins.right)/2), Math.round((ins.top - ins.bottom)/2)], duration:reduceMotion ? 0 : 900, essential:true}); } catch(e){} }
    return true;
  }
  var r = mapEl.getBoundingClientRect(), a = $("wmAnc");
  if(!a){ a = document.createElement("i"); a.id = "wmAnc"; a.setAttribute("aria-hidden", "true"); a.style.cssText = "position:fixed;width:2px;height:2px;pointer-events:none;"; document.body.appendChild(a); }
  a.style.left = Math.round(r.left + h.x - 1)+"px"; a.style.top = Math.round(r.top + h.y - 1)+"px";
  jpPopover("", a, wmCard({tid:h.tid, t:t, la:h.la, lo:h.lo, ly:""}), "wmpt"); var mm = $("jpMenu"); if(mm) fillPhotos(mm);
  return true;
}
// Fotos aller anderen Punkte (andere Tage, ausgeblendete erledigte Stopps), die sonst nicht auf der Karte stehen
function phOthers(){
  if(!visOn() || zsOn() || farOn()) return [];
  var allP = allPOn() || allOn(), mds = mapDays(), shown = {}, ps = T().photos || {}, out = [];
  mds.forEach(function(dk){ ord(dk).forEach(function(id){ if(!mapHid(id) && !(P(id) && P(id).k==="hotel")) shown[id] = 1; }); });
  if(wishOn() && !isRO()) mapWishes().forEach(function(w){ shown[w.id] = 1; });
  Object.keys(ps).forEach(function(pid){
    var p = P(pid); if(shown[pid] || !p || !hasLoc(p) || (!allP && mds.indexOf(dayOf(pid)) < 0) || !(ps[pid]||[]).length || (isRO() && !dayOf(pid))) return;
    var th = firstThumb(pid); if(th) out.push({id:pid, p:p, th:th, dk:dayOf(pid)});
  });
  return out;
}
function drawOverlay(){
  if(!map) return;
  var s = "", zoomed = V.m < 3.6, rdeg = V.r*180/Math.PI, D = dayByKey(cur);
  var act = nbActive();
  act.forEach(function(n){ var i = nbByName(n); if(i<0) return; var q = toS(NB[i].c[0], NB[i].c[1]); if(onScreen(q,80)) s += "<text class=\"nbl\" x=\""+f1(q[0])+"\" y=\""+f1(q[1])+"\" text-anchor=\"middle\">"+esc(n)+"</text>"; });
  if(layers.nb && V.m < 30){
    NB.forEach(function(nb){ if(act.indexOf(nb.n)>-1) return; var q = toS(nb.c[0], nb.c[1]); if(onScreen(q,60)) s += "<text class=\"hood\" x=\""+f1(q[0])+"\" y=\""+f1(q[1])+"\" text-anchor=\"middle\">"+esc(nb.n)+"</text>"; });
  }
  if(layers.bus && !trRO() && !DEST && V.m < 4){
    BUSLAB.forEach(function(b){ if(offBus[b[0]]) return; var q = toS(b[1], b[2]); if(!onScreen(q,20)) return; var w = b[0].length*6+8;
      s += "<rect x=\""+f1(q[0]-w/2)+"\" y=\""+f1(q[1]-7)+"\" width=\""+w+"\" height=\"14\" rx=\"4\" fill=\"var(--bus)\"/><text class=\"busl\" x=\""+f1(q[0])+"\" y=\""+f1(q[1]+3.5)+"\" text-anchor=\"middle\">"+esc(b[0])+"</text>"; });
  }
  stSet(layers.sub && !trRO() && !DEST);
  // Wünsche (dezent) – als Kartenpunkte auf der Grafikkarte; Tipp-Positionen weiter nur für sichtbare
  var sugIds = {}, wishMarks = [], wlabels = "", MK = []; cpN = 0; WISHN = 0; CLMK = []; CLSKIP = {}; var clSvg = ""; LBLQ = []; MKF = [];
  // Ziel-Ansicht: nur die Orte des Ziels (gemerkt: weiß mit Symbol, besucht: grau mit Haken), keine Reise-Inhalte
  var zs = zsOn(), far = farOn(); ZSMK = []; TCMK = [];
  if(zs && Z(zs) && !far) zsItems(zs).forEach(function(x, i){
    if(!hasLoc(x.p)) return; var cc = catCol(x.p.c);
    mkPt(x.p, x.k==="m" ? mkiPin(CATNAME[x.p.c] ? x.p.c : "sight", cc, 11.5, 2.2, cc, 1) : mkiSeen(), 1);
    if(zoomed) mkLbl(x.p, x.p.n, 16, false, x.k==="m" ? 2 : 1);
    var q = pt(x.p); if(!onScreen(q, 30)) return;
    ZSMK.push({x:q[0], y:q[1], i:i}); MK.push({x0:q[0]-14, y0:q[1]-14, x1:q[0]+14, y1:q[1]+14});
  });
  if(tab==="day" && sugOpen && D) suggest(cur,3).forEach(function(x){ sugIds[x.w.id] = 1; });
  // Platzhalter des Tages: ihre Alternativen als gestrichelte Ringe in Tagesfarbe (nicht zusätzlich als Wunsch-Punkt)
  var altD = {}, altL = tab==="day" && D && !isRO() && !zs && !far ? slotAltsDay(cur) : [];
  var SLP = !zs && !far && typeof slotMapAlts==="function" ? slotMapAlts() : null; if(SLP) altL = SLP.list; // offene Platzhalter-Karte: nur ihre Alternativen, mit Schildern
  altL.forEach(function(w){ altD[w.id] = 1; });
  if(wishOn() && !isRO() && !zs && !far){
    mapWishes().forEach(function(w){
      if(!hasLoc(w) || altD[w.id]) return;
      if(((!catOk(w.c) && w.c!=="hotel") || (tab==="wish" && (!nbMatch(w) || !qMatch(w) || !grpOk(w)))) && sel!==w.id) return;
      var strong = (tab==="wish" && activeList!=="open" && (w.list||"none")===activeList) || sugIds[w.id];
      wishMarks.push({w:w, q:pt(w), strong:strong});
    });
  }
  // Rausgezoomt: alles, was sich berühren würde, wird ein Sammelkreis (Stopps, Gemerktes, Alternativen, Hotels, Fotos) – eine gemeinsame Bündelung
  var PHO = phOthers(), clSt = clStage();
  if(!zoomed && !zs && !far) clSvg = clPlan(clItems(wishMarks, SLP ? [] : altL, PHO, clSt), clSt);
  altL.forEach(function(w){ if(CLSKIP[w.id] && !SLP) return; var isSel = sel===w.id; mkPt(w, mkiAlt(CATNAME[w.c] ? w.c : "sight", dayColor(cur)), isSel ? 20 : 4);
    if(SLP && SLP.lab[w.id]){ var L = SLP.lab[w.id]; MKF.push({type:"Feature", properties:{t:"ls", i:slotPill(L, w.n), z:90 - L.n + (L.ld ? -20 : 0), o:[13, 0]}, geometry:{type:"Point", coordinates:[Math.round(w.lo*1e6)/1e6, Math.round(w.la*1e6)/1e6]}}); return; }
    if(zoomed || isSel) mkLbl(w, w.n, 16, isSel, isSel ? 10 : 2); });
  {
    wishMarks.forEach(function(m){
      if(CLSKIP[m.w.id]) return;
      var w = m.w, q = m.q, isSel = sel===w.id, cc = catCol(w.c), big = zoomed || m.strong || isSel;
      var ring = (tab==="day" && sugIds[w.id]) ? dayColor(cur) : cc, op = big ? 1 : .92, th = firstThumb(w.id); // eigenes Foto steht auch rausgezoomt im Kreis
      if(onScreen(q, 30)){ WISHN++; if(isSel) s += "<circle cx=\""+f1(q[0])+"\" cy=\""+f1(q[1])+"\" r=\"22\" fill=\""+cc+"\" opacity=\".16\"/>"; }
      if(th) mkPt(w, mkiPhoto(th, isSel ? 15 : 12.5, ring, op), isSel ? 20 : 3);
      else if(big){ var r = isSel ? 14 : 11.5; mkPt(w, mkiPin(CATNAME[w.c] ? w.c : "sight", ring, r, m.strong || isSel ? 2.4 : 1.6, cc, 1), isSel ? 20 : 3); }
      else mkPt(w, mkiDot(cc, op), 2);
      if(big) mkLbl(w, w.n, isSel ? 19 : 16, isSel, isSel ? 10 : m.strong ? 2 : 1);
    });
  }
  // Route des Tages: Hotel → Stopps → Hotel (Fußweg oder ÖPNV)
  var ALL = allOn(), viaSvg = ""; VIAMK = []; RTMK = []; RTF = [];
  if(!far && !zs && layers.route && isViewer() && !(NAV && NAV.pts)) obsWayDraw(); // Beobachter: nur der schon erlebte Weg (16.12.2026)
  if(far || zs || !layers.route || isRO() || (NAV && NAV.pts)){ /* Route ausgeblendet; eigene Ansicht ohne Routen; während der Navigation (auch ausgeblendet) nur deren Weg */ }
  else mapDays().forEach(function(cur){ // Gesamtansicht: Wege aller Tage in ihrer Tagesfarbe
    var DD = dayByKey(cur), HT = DD && hRim(DD), HS = DD && hRimS(DD), pts = routePts(cur), col = dayColor(cur);
    if(!pts.length && !dayLegs(cur).length) return; // Fahrtag ohne Stopps (Roadtrip): Fahrt A → B trotzdem zeichnen
    var labels = "";
    if(vmPick){ var vmz = pt({la:vmPick.q[0], lo:vmPick.q[1]}); viaSvg += "<circle class=\"vmring\" cx=\""+f1(vmz[0])+"\" cy=\""+f1(vmz[1])+"\" r=\"13\" fill=\"none\" stroke=\"#FF9F0A\" stroke-width=\"3\"/>";
      if(vmPick.first){ var vf = vmNode(vmPick.first); if(vf && hasLoc(vf)){ var vfz = pt(vf); viaSvg += "<circle cx=\""+f1(vfz[0])+"\" cy=\""+f1(vfz[1])+"\" r=\"19\" fill=\"rgba(255,159,10,.18)\" stroke=\"#FF9F0A\" stroke-width=\"3\"/>"; } } }
    dayLegs(cur).forEach(function(pair, li){
      if(legHidden(pair[0], pair[1])) return;
      var op = (ALL || legSel<0 || legSel===li) ? 1 : .28;
      var vv = legVia(pair[0], pair[1]);
      if(!ALL) vv.forEach(function(q, vi){ var z = pt({la:q[0], lo:q[1]}); VIAMK.push({li:li, vi:vi, x:z[0], y:z[1]});
        viaSvg += "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"7\" fill=\"#fff\" stroke=\""+col+"\" stroke-width=\"3\" opacity=\""+op+"\"/><circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"2.2\" fill=\""+col+"\" opacity=\""+op+"\"/>"; });
      if(legMode(pair[0], pair[1])==="bike"){
        var br = bikeRoute(pair[0], pair[1]);
        if(br && br.s1 && br.s2 && !br.none){
          var pth = function(ps, color, w, dash){ rtAdd(ps, color, w, dash, op); };
          pth(walkPath(pair[0], br.s1.s, []), "var(--ink)", OV.rt.foot, "1 6");
          if(br.path) pth(br.path, CBCOL, OV.rt.bike);
          pth(walkPath(br.s2.s, pair[1], []), "var(--ink)", OV.rt.foot, "1 6");
          [br.s1.s, br.s2.s].forEach(function(st0){ var z = pt(st0); s += "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"6\" fill=\"#fff\" stroke=\""+CBCOL+"\" stroke-width=\"3\" opacity=\""+op+"\"/>"; });
          return;
        }
      }
      if(legMode(pair[0], pair[1])==="car"){
        var cpp = carPath(pair[0], pair[1], vv), cps = cpp ? cpp.p : [pair[0]].concat(vv.map(function(q){ return {la:q[0], lo:q[1]}; }), [pair[1]]);
        rtAdd(cps, col, OV.rt.car, cpp ? "" : "6 6", op);
        return;
      }
      if(legMode(pair[0], pair[1])==="walk" || legMode(pair[0], pair[1])==="bike"){
        var hotelLeg = (HT && (pair[0]===HT || pair[1]===HT)) || (HS && pair[0]===HS) || pair[0].k==="hotel" || pair[1].k==="hotel";
        rtAdd(walkPath(pair[0], pair[1], vv), col, OV.rt.walk, hotelLeg ? "2 7" : "", op);
        return;
      }
      var r = legRoute(pair[0], pair[1], cur);
      var at = pair[0], pathPts;
      function seg(ptsLL, color, dash, w){ rtAdd(ptsLL, color, w, dash, op); }
      var wsegs = [], at0 = pair[0];
      r.legs.forEach(function(l){ if(l.t==="walk"){ var to0 = l.pt ? l.pt : l.to==="Ziel" ? pair[1] : stLL(l.st); wsegs.push([at0, to0]); at0 = to0; } else if(l.t==="xfer") at0 = stLL(l.to); else if(l.t==="ride"){ var l0 = l.stops.map(stLL); at0 = l0[l0.length-1]; } });
      var segVia = viaForSegs(wsegs, vv), wi = 0;
      r.legs.forEach(function(l){
        if(l.t==="walk"){ var to = l.pt ? l.pt : l.to==="Ziel" ? pair[1] : stLL(l.st); seg(walkPath(at, to, l.vv || segVia[wi] || []), "var(--ink)", "1 6", OV.rt.foot); wi++; at = to; }
        else if(l.t==="xfer"){ var tx = stLL(l.to); seg([at, tx], "var(--ink)", "1 6", OV.rt.foot); at = tx; }
        else if(l.t==="ride"){
          var ll = l.stops.map(stLL); seg(ridePath(l), NET.r[l.r][1], "", OV.rt.ride); at = ll[ll.length-1];
          ll.forEach(function(q, j){ if(j===0 || j===ll.length-1){ var z = pt(q); if(clHit(z[0], z[1], 6)) return; if(!ALL) RTMK.push({x:z[0], y:z[1], si:j ? l.to : l.from, r:l.r}); s += "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"4.5\" fill=\"var(--land)\" stroke=\""+NET.r[l.r][1]+"\" stroke-width=\"2.5\" opacity=\""+op+"\"/>"; } });
          if(op===1){
            var m = pt(ll[Math.floor(ll.length/2)]), rr = NET.r[l.r];
            if(!clHit(m[0], m[1], 10)) labels += lineBadge(m, l.r); // Linien-Plakette nie auf einem Sammelkreis
            if(legSel===li || V.m < 3){ [l.from, l.to].forEach(function(si){ var z = pt(stLL(si)); labels += "<text class=\"stn\" x=\""+f1(z[0]+8)+"\" y=\""+f1(z[1]-8)+"\">"+esc(NET.s[si][0])+"</text>"; }); }
          }
        }
      });
    });
    s += labels;
  });
  rtSet(); flSet();
  // Hotels der Reise (das Hotel des Tages kräftig)
  if(!zs && !far) T().hotels.filter(hasLoc).forEach(function(h){
    if(CLSKIP[h.id]) return;
    var on = ALL || (D && ((D.hotel && D.hotel.id===h.id) || (D.hotelS && D.hotelS.id===h.id)));
    mkPt(h, mkiHotel(on ? 1 : .6), sel===h.id ? 20 : 4);
    if(zoomed || sel===h.id) mkLbl(h, h.n, 18, sel===h.id, sel===h.id ? 10 : 2);
  });
  s += viaSvg;
  // Stopps
  var n = 0, ancIds = {}, slabels = "";
  if(!zs && !far) mapDays().forEach(function(dk){ var n = 0, col = dayColor(dk), yl = yel(dk); ord(dk).forEach(function(id){
    var p = P(id); if(p && p.k==="hotel") return; n++;
    if(!hasLoc(p) || mapHid(id) || CLSKIP[id]) return;
    var q = pt(p); MK.push({x0:q[0]-15, y0:q[1]-15, x1:q[0]+15, y1:q[1]+15});
    var done = !!T().done[id], isSel = sel===id, fill = done ? "#7d8a96" : col, txt = yl && !done ? "#17212c" : "#fff", th = firstThumb(id), op = done && !isSel ? .82 : 1;
    var ndl = isSel && !th;   // gewählt ohne Foto: Nadel (Ballon auf Stiel) statt Lichthof
    if(isSel && th && onScreen(q, 40)) s += "<circle class=\"halo\" cx=\""+f1(q[0])+"\" cy=\""+f1(q[1])+"\" r=\"26\" fill=\""+col+"\" opacity=\".18\"/>";
    var r = th ? (isSel ? 18 : 15.5) : (isSel ? 15.5 : 13);
    mkPt(p, th ? mkiPhoto(th, r, fill, op, done ? "✓" : String(n), txt) : ndl ? mkiNeedle(done ? "✓" : String(n), fill, txt, r, !!p.nl, p.k==="spot") : mkiStop(done ? "✓" : String(n), fill, txt, r, op, !!p.nl, p.k==="spot"), isSel ? 21 : 5);
    if(zoomed || isSel) mkLbl(p, p.n, th ? r + 12 : r + 9, true, isSel ? 10 : 3, ndl ? -(NDL.L + r) : 0);
  }); });
  // Fotos aller anderen Punkte (andere Tage, ausgeblendete erledigte Stopps): kleine Foto-Marker, damit Erinnerungen immer auf der Karte sind
  PHMK = [];
  PHO.forEach(function(x){
    if(CLSKIP[x.id]) return;
    var isSel2 = sel===x.id, r2 = isSel2 ? 15 : 11;
    mkPt(x.p, mkiPhoto(x.th, r2, x.dk ? dayColor(x.dk) : "#7d8a96", isSel2 ? 1 : .95), isSel2 ? 20 : 6);
    if(isSel2) mkLbl(x.p, x.p.n, r2 + 10, true, 10);
    var qq = pt(x.p); if(!onScreen(qq, 30)) return;
    PHMK.push(x.id); MK.push({x0:qq[0]-r2, y0:qq[1]-r2, x1:qq[0]+r2, y1:qq[1]+r2});
  });
  if(far) farDraw(MK);
  mkSet();
  s += drawLocs() + (typeof frlDraw==="function" ? frlDraw() : ""); ghostBtn();
  s += flushLabels(MK) + clSvg; // zusammengefasste Punkte und Gruppen-Kapseln über Wegen und Linien
  var dl = draft.open ? parseLoc(draft.loc) : null;
  if(dl){ var pq = pt(dl); s += "<circle cx=\""+f1(pq[0])+"\" cy=\""+f1(pq[1])+"\" r=\"7\" fill=\"var(--land)\" stroke=\"var(--ink)\" stroke-width=\"2.5\" stroke-dasharray=\"3 3\"/>"; }
  s += lineVSvg() + drawMeRoute() + navSvg() + drawMe();
  if(sel==="poi" && poiSel){ var pq2 = pt(poiSel); s += "<circle cx=\""+f1(pq2[0])+"\" cy=\""+f1(pq2[1])+"\" r=\"11\" fill=\"none\" stroke=\"var(--ink)\" stroke-width=\"2.5\"/>"; }
  var ew = mapEl.clientWidth, eh = mapEl.clientHeight;   // vor dem Schreiben messen – danach müsste der Browser die ganze Seite sofort neu berechnen (31.12.2026)
  ov.setAttribute("viewBox","0 0 "+W+" "+H);
  ov.innerHTML = s;
  // Kartenfläche hat sich ohne resize-Ereignis geändert (iOS-Leiste, Tastatur …): MapLibre folgt selbst, das Overlay würde gestreckt → nachführen und neu zeichnen
  if(ew && (ew!==W || eh!==H)) requestAnimationFrame(resize);
}

/* ---------- Ausschnitt ---------- */
// Telefon: Ortskarte ist unten angedockt und fährt hoch – ihre Endlage (ohne die laufende Einblend-Bewegung) zählt, sonst springt die Karte zweimal
function cardTopPx(){ var cd = $("card"); return desktop.matches ? cd.getBoundingClientRect().top : window.innerHeight - nbLift() - cd.offsetHeight; }
var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
function insets(){
  var top = topEdge() + 8 + stsTopLift(); // Kapsel der Startseite „Der Tag“ (19b)
  var rail = $("rail").getBoundingClientRect(), mr = mapEl.getBoundingClientRect();
  // rechts: Kartenknöpfe (KI, Zoom, Ebenen …) plus Platz für den Namen am Punkt
  var cr = $("ctrl") && $("ctrl").getBoundingClientRect(), right = cr && cr.width ? Math.max(56, mr.right - cr.left + 8) : 56;
  var bottom = desktop.matches ? 0 : sheetVisible();
  // Telefon: offene Karte des Ortes liegt über der Karte → Punkte darüber zeigen
  var cd = $("card"); if(!desktop.matches && cd && !cd.hidden && cd.getClientRects().length){ var cdt = cardTopPx(); if(cdt > mr.top + mr.height/3) bottom = Math.max(bottom, mr.bottom - cdt + 4); }
  var left = rail.width ? rail.right + 4 : 4;
  if(desktop.matches){ var sh = $("sheet") && $("sheet").getBoundingClientRect(); if(sh && sh.width && !document.body.classList.contains("side-off")) left = Math.max(left, sh.right + 4); }
  // Platzhalter-Karte (Bereich von unten): Punkte darüber zeigen
  var pp = $("plhPop"), pc = pp && !pp.hidden && pp.classList.contains("sh-on") && pp.querySelector(".ag-card");
  if(!desktop.matches && pc){ var pcs = getComputedStyle(pc); bottom = Math.max(bottom, pc.offsetHeight + (parseFloat(pcs.marginBottom) || 0) + 4); }
    if(PL.open){ var pr = $("plView").getBoundingClientRect(); if(desktop.matches) left = Math.max(left, pr.right + 4); else bottom = Math.max(bottom, mr.bottom - pr.top + 4); } // Planer: Karte im freien Streifen darüber bzw. daneben
  return {top:top, left: left, bottom: bottom, right: right};
}
var fitLater = false;
function visCenterOffset(){ var ins = insets(); return [ (ins.left - ins.right)/2, (ins.top - ins.bottom)/2 ]; }
function fitPoints(pts, minM){
  if(!pts.length || !map) return;
  if(W < 80 || H < 80){ fitLater = true; return; } // Karte noch ohne Fläche (ausgeblendetes Fenster): beim ersten resize nachholen
  var minLa=90,maxLa=-90,minLo=180,maxLo=-180;
  pts.forEach(function(p){ minLa=Math.min(minLa,p.la); maxLa=Math.max(maxLa,p.la); minLo=Math.min(minLo,p.lo); maxLo=Math.max(maxLo,p.lo); });
  var ins = insets(), mg = 30;
  var pad = {top:ins.top+mg, bottom:ins.bottom+mg, left:ins.left+mg, right:ins.right+mg};
  if(pad.top+pad.bottom > H-80){ var k = (H-80)/(pad.top+pad.bottom); pad.top*=k; pad.bottom*=k; }
  if(pad.left+pad.right > W-80){ var k2 = (W-80)/(pad.left+pad.right); pad.left*=k2; pad.right*=k2; }
  var lat = (minLa+maxLa)/2;
  try {
    map.fitBounds([[minLo,minLa],[maxLo,maxLa]], {padding:pad, maxZoom: zoomFor(minM||1.2, lat), bearing: map.getBearing(), duration: reduceMotion?0:600});
  } catch(e){ map.jumpTo({center:[(minLo+maxLo)/2, lat]}); }
}
function fitAll(){
  var pts = T().hotels.filter(hasLoc);
  days().forEach(function(d){ pts = pts.concat(routePts(d.key)); });
  if(pts.length > 1) return fitPoints(pts, 1.6);
  fitDay();
}
function fitDay(){
  var zs = zsOn(); if(zs){ zsFit(zs); return; } // Ziel-Ansicht: auf das Ziel, nicht auf die aktive Reise
  if(noTrip()){ if(map) try { map.jumpTo({center:[0, 25], zoom:1.2}); } catch(e){} return; }
  var D = dayByKey(cur), pts = [];
  if(D){ if(D.hotel) pts.push(D.hotel); pts = pts.concat(routePts(cur)); }
  if(pts.length > 1 || (pts.length===1 && routePts(cur).length)) return fitPoints(pts, 1.6);
  var ctr = (D && (D.hotel || D.ort)) || T().hotels.filter(hasLoc)[0] || T().orte.filter(hasLoc)[0];
  var ws = wishes().filter(hasLoc).filter(function(w){ return !ctr || dist(w, ctr) < 15000; });
  if(ctr && ws.length) return fitPoints([ctr].concat(ws), 1.6);
  if(ctr) return fitPoints([ctr, {la:ctr.la+0.012, lo:ctr.lo+0.012}, {la:ctr.la-0.012, lo:ctr.lo-0.012}], 1.6);
  var c1 = destNow(); if(c1) return fitPoints([{la:c1.la+0.03, lo:c1.lo+0.03}, {la:c1.la-0.03, lo:c1.lo-0.03}], 1.6); // Reise ohne Orte mit Koordinaten: Reiseziel, nicht New York
  if(map) try { map.jumpTo({center:[10, 30], zoom:1.6}); } catch(e){} // Reise ganz ohne Ort (frisch angelegt): Welt statt New York
}
function centerOn(p, z){
  if(!hasLoc(p) || !map) return;
  map.easeTo({center:[p.lo, p.la], zoom: Math.max(map.getZoom(), z || zoomFor(3.2, p.la)), offset: visCenterOffset(), duration: reduceMotion?0:500});
}
// Punkt so zeigen, dass weder Fenster noch Karte des Ortes noch das Blatt ihn verdecken:
// er kommt in die Mitte des größten freien Bereichs. always=false: nur bewegen, wenn er gerade verdeckt ist.
function revealPoint(p, z, always, again){
  if(!p || !hasLoc(p) || !map) return;
  if(!again){ clearTimeout(revealPoint.t); var chk = function(){ if(map.isMoving()){ revealPoint.t = setTimeout(chk, 150); return; } revealPoint(p, 0, false, true); }; revealPoint.t = setTimeout(chk, reduceMotion ? 150 : 900); }
  requestAnimationFrame(function(){ requestAnimationFrame(function(){
    var mr = mapEl.getBoundingClientRect(), Hh = window.innerHeight, cx = mr.left + mr.width/2;
    var obs = [], vis = function(el){ return el && !el.hidden && el.getClientRects().length; };
    var jc = vis($("jPop")) ? $("jPop").querySelector(".ag-card") : null;
    if(desktop.matches) return revealFree(p, z, always, mr, [vis($("card")) ? $("card") : null, jc]);
    [vis($("card")) ? $("card") : null, jc].forEach(function(el){ if(!el) return; var r = el.getBoundingClientRect(); if(r.left < cx && r.right > cx) obs.push(el.id==="card" ? [cardTopPx() - 8, Hh] : [r.top - 8, r.bottom + 8]); });
    var sv = sheetVisible(); if(sv) obs.push([Hh - sv, Hh]);
    var top = $("rail") && $("rail").getBoundingClientRect ? Math.max(0, $("rail").getBoundingClientRect().bottom) : 60; if(!(top > 0 && top < Hh/3)) top = 60;
    obs.push([0, top + 6]);
    // freie Bereiche berechnen
    obs.sort(function(a, b){ return a[0] - b[0]; });
    var free = [], y = 0; obs.forEach(function(o){ if(o[0] > y) free.push([y, o[0]]); y = Math.max(y, o[1]); }); if(y < Hh) free.push([y, Hh]);
    if(!free.length) return;
    var best = free.reduce(function(a, b){ return (b[1]-b[0]) > (a[1]-a[0]) ? b : a; });
    // kein Platz zwischen Pop-up und Planung: von „fast Vollbild“ auf die Öffnungshöhe, dann neu ausrichten (nur zwei Höhen, nie ungefragt ganz einklappen)
    if(best[1] - best[0] < 110 && !desktop.matches && sheetState==="full"){ setSheet("mid"); setTimeout(function(){ revealPoint(p, z, true, true); }, 340); return; }
    var q = map.project([p.lo, p.la]), qy = q.y + mr.top, qx = q.x + mr.left;
    var covered = !(qy > best[0] + 16 && qy < best[1] - 16) || qx < mr.left + 16 || qx > mr.right - 16;
    var zz = z ? Math.max(map.getZoom(), z) : map.getZoom();
    if(!always && !covered && zz===map.getZoom()) return;
    var ty = (best[0] + best[1]) / 2;
    map.easeTo({center:[p.lo, p.la], zoom:zz, offset:[0, Math.round(ty - (mr.top + mr.height/2))], duration: reduceMotion?0:500});
  }); });
}
// Breitbild und Querformat (iPad, iPhone quer): Fenster und Karte des Ortes liegen nicht über die ganze Breite,
// darum in der Fläche suchen: der Punkt kommt an die Stelle mit dem größten Abstand zu Fenstern, Leisten und Kartenknöpfen
// (nahe der Mitte bzw. bei always=false möglichst nah an seiner jetzigen Stelle)
function revealFree(p, z, always, mr, els){
  var L = Math.max(mr.left, 0), R = Math.min(mr.right, window.innerWidth), Tp = Math.max(mr.top, 0), B = Math.min(mr.bottom, window.innerHeight);
  var rs = [];
  els.forEach(function(el){ if(el){ var r = el.getBoundingClientRect(); if(r.width && r.height) rs.push([r.left - 8, r.top - 8, r.right + 8, r.bottom + 8]); } });
  var tbB = topEdge(); if(tbB > Tp && tbB < B/2) Tp = tbB + 6; if(nbOn()){ var nbt = document.querySelector(".top").getBoundingClientRect(); if(nbt.height && nbt.top < B) B = nbt.top - 6; }
  [$("rail"), $("sheet"), $("edgeBtn")].concat([].slice.call(document.querySelectorAll("#ctrl .cg"))).forEach(function(el){ if(!el || el.hidden) return; var r = el.getBoundingClientRect(); if(r.width && r.height) rs.push([r.left - 6, r.top - 6, r.right + 6, r.bottom + 6]); });
  var clr = function(x, y){ var c = Math.min(x - L, R - x - 60, y - Tp, B - y); // rechts Platz für den Namen am Punkt
    for(var i = 0; i < rs.length && c > 0; i++){ var r = rs[i], dx = Math.max(r[0] - x - 60, 0, x - r[2]), dy = Math.max(r[1] - y, 0, y - r[3]); c = Math.min(c, dx || dy ? Math.sqrt(dx*dx + dy*dy) : 0); }
    return c; };
  var q = map.project([p.lo, p.la]), qx = q.x + mr.left, qy = q.y + mr.top, cx0 = (L + R)/2, cy0 = (Tp + B)/2;
  var pts = [], mx = 0, st = 10;
  for(var y = Tp + st; y < B; y += st) for(var x = L + st; x < R; x += st){ var c = clr(x, y); if(c > 0){ pts.push([x, y, c]); if(c > mx) mx = c; } }
  if(!pts.length) return;
  var need = Math.min(80, mx * 0.9), zz = z ? Math.max(map.getZoom(), z) : map.getZoom();
  // gilt als frei, wenn er gut sichtbar ist (Abstand mindestens 28 px bzw. fast so viel wie möglich)
  if(!always && zz===map.getZoom() && clr(qx, qy) >= Math.min(28, mx * 0.8)) return;
  var rx = always ? cx0 : qx, ry = always ? cy0 : qy, best = null, bd = 1e12;
  pts.forEach(function(t){ if(t[2] < need) return; var d = (t[0]-rx)*(t[0]-rx) + (t[1]-ry)*(t[1]-ry); if(d < bd){ bd = d; best = t; } });
  if(!best) return;
  map.easeTo({center:[p.lo, p.la], zoom:zz, offset:[Math.round(best[0] - (mr.left + mr.width/2)), Math.round(best[1] - (mr.top + mr.height/2))], duration: reduceMotion?0:500});
}
function resize(){ var r = mapEl.getBoundingClientRect(); W = r.width; H = r.height; applySheet(); if(map) map.resize(); placeFloating(); scheduleOverlay(); if(fitLater && W >= 80 && H >= 80){ fitLater = false; fitDay(); } }
$("zin").addEventListener("click", function(){ map.zoomIn(); });
$("zout").addEventListener("click", function(){ map.zoomOut(); });
$("zfit").addEventListener("click", fitDay);
$("compass").addEventListener("click", function(){ v3dDone = true; map.easeTo({bearing:0, pitch:0, duration: reduceMotion?0:400}); });
$("b3dBtn").addEventListener("click", v3dToggle);
window.addEventListener("resize", function(){ requestAnimationFrame(v3dPlace); });
$("layersBtn").addEventListener("click", function(){ var open = $("layers").hidden; $("layers").hidden = !open; document.body.classList.toggle("k2lay", open && k2()); if(open){ k2Tools(); $("lVis").checked = visOn(); $("lAllP").checked = allPOn(); renderWishCats(); renderPoiCats(); if(DEST) destNeed("nb"); } this.setAttribute("aria-expanded", open); vtView(); placeFloating(); });
["lSub","lBus","lFerry","lWish","lNb","lRoute"].forEach(function(id){
  $(id).addEventListener("change", function(){
    layers = {sub:$("lSub").checked, bus:$("lBus").checked, ferry:$("lFerry").checked, wish:$("lWish").checked, nb:$("lNb").checked, route:$("lRoute").checked, bike:$("lBike").checked}; lsSet("nyc-l-ferry", layers.ferry?"1":"0"); lsSet("nyc-l-nb", layers.nb?"1":"0"); lsSet("nyc-l-route", layers.route?"1":"0"); if(tab==="day") renderSheet();
    lsSet("nyc-l-sub", layers.sub?"1":"0"); lsSet("nyc-l-bus", layers.bus?"1":"0"); lsSet("nyc-l-wish", layers.wish?"1":"0");
    applyLayers(); scheduleOverlay(); renderWishCats();
    if(layers.nb && DEST) destNeed("nb");
  });
});

$("lBike").addEventListener("change", function(){ layers.bike = this.checked; lsSet("nyc-l-bike", layers.bike ? "1" : "0"); applyLayers(); if(layers.bike){ cbLoad(); if(map.getZoom() < 13.5) map.easeTo({zoom:14, duration: reduceMotion ? 0 : 500}); } });
/* ÖPNV-Gruppe: ein Schalter für U-Bahn, Bus, Fähren und Bike Share, Auswahl aufklappbar wie die Filter der anderen Ebenen */
var TRIDS = ["lSub","lBus","lFerry","lBike"], trOpen0 = false;
function trSync(){
  var ids = trIds().filter(function(id){ return !(trRO() && id!=="lBike"); }), on = ids.filter(function(id){ var e = $(id); return e && e.checked; }).length, tot = ids.length, m = $("lTr");
  // außerhalb New Yorks zeichnet die Linienkarte jede eingeschaltete Verkehrsart (DL), auch wenn das Menü sie noch nicht listet (Daten des Ausschnitts
  // nicht geladen): der Schalter zeigt, was die Karte zeigt (Ferdinand 01.11.: ÖPNV aus, Linien trotzdem sichtbar)
  var any = on > 0 || (dynOn() && trDynOn());
  m.checked = any; m.indeterminate = any && on > 0 && on < tot;
  $("lTrN").textContent = on > 0 && on < tot ? on+" von "+tot : "";
  $("lTrGrp").hidden = !trOpen0; var b = $("lTrBtn"); b.classList.toggle("open", trOpen0); b.setAttribute("aria-expanded", trOpen0);
}
$("lTr").addEventListener("change", function(){
  var want = this.checked, ids = trIds().filter(function(id){ return !(trRO() && id!=="lBike"); }), sk = dynOn() ? "rp-dl-trsel" : "nyc-l-trsel", d0 = ids[0] || "";
  if(cpView()) d0 = ids.filter(function(id){ return id!=="ld-bus" && id!=="lBike"; }).join(",") || d0; // Stadtpaket: alle Bahnen (Metro, S-Bahn/RER, Tram …), Busse extra
  // Ziel außerhalb New Yorks, Linien noch nicht geladen: laden und danach das erste Verkehrsmittel einschalten
  // aus: alle Verkehrsarten aus, auch die, die das Menü gerade nicht listet (sonst zeichnet die Linienkarte sie weiter)
  if(dynOn() && !want){ var keep = DMODES.map(function(x){ return x[0]; }).filter(dOn).map(function(x){ return "ld-"+x; }); if($("lBike").checked) keep.push("lBike");
    if(keep.length) lsSet(sk, keep.join(","));
    DMODES.forEach(function(x){ DL[x[0]] = 0; }); lsSet("rp-dl", JSON.stringify(DL)); dWant = false;
    if($("lBike").checked){ $("lBike").checked = false; $("lBike").dispatchEvent(new Event("change", {bubbles:true})); }
    applyLayers(); scheduleOverlay(); trSync(); return; }
  // an, Menü noch leer: zuletzt gewählte Verkehrsarten wieder an, sonst nach dem Laden die erste
  if(dynOn() && want && !ids.length){ var back = (lsGet(sk) || "").split(",").map(function(x){ return x.slice(3); }).filter(function(x){ return DMNAME[x]; });
    var bk = (lsGet(sk) || "").split(",").indexOf("lBike") > -1 && dBike().length;
    if(back.length){ back.forEach(function(x){ DL[x] = 1; }); lsSet("rp-dl", JSON.stringify(DL)); applyLayers(); scheduleOverlay(); } else dWant = true;
    if(bk){ $("lBike").checked = true; $("lBike").dispatchEvent(new Event("change", {bubbles:true})); }
    vtView(); trSync(); return; }
  var set = want ? (lsGet(sk) || d0).split(",").filter(function(id){ return ids.indexOf(id) > -1; }) : [];
  if(want && !set.length) set = [ids[0]];
  if(!want) lsSet(sk, ids.filter(function(id){ return $(id).checked; }).join(",") || d0);
  ids.forEach(function(id){ var e = $(id), v = set.indexOf(id) > -1; if(e && e.checked!==v){ e.checked = v; e.dispatchEvent(new Event("change", {bubbles:true})); } });
  trSync();
});
TRIDS.forEach(function(id){ $(id).addEventListener("change", trSync); });
$("lTrDyn").addEventListener("change", function(e){ var m = e.target.getAttribute("data-dm"); if(m) dToggle(m, e.target.checked); });
$("lAllP").addEventListener("change", function(){ lsSet("rp-l-allp", this.checked ? "1" : "0"); scheduleOverlay(); });
$("lVis").addEventListener("change", function(){ lsSet(visKey(), this.checked ? "1" : "0"); scheduleOverlay(); });

/* ---------- Eigener Standort ---------- */
var me = null, watchId = null, firstFix = false, meRoute = false;
function setLocBtn(){ var b = $("locBtn"); b.setAttribute("aria-pressed", watchId!==null); b.classList.toggle("on", !!me); }
/* Richtung: Kompass des Geräts (Stehen) oder GPS-Kurs (Gehen) + Spur der letzten Positionen */
var compass = null, trail = [], compOn = false, compAsked = false, compDenied = false;
function startCompass(){
  if(compOn || compAsked || !window.DeviceOrientationEvent) return;
  compAsked = true;
  var go = function(){ compOn = true;
    if(typeof DeviceOrientationEvent.requestPermission==="function") setTimeout(function(){ if(compass==null && me) toast("Kein Kompass-Signal. Prüfe Einstellungen › Datenschutz › Ortungsdienste › Systemdienste › Kompasskalibrierung.", false); }, 4000);
    window.addEventListener("deviceorientation", function(e){
    var h = typeof e.webkitCompassHeading==="number" ? e.webkitCompassHeading : (e.absolute && e.alpha!=null ? (360 - e.alpha) % 360 : null);
    if(h==null) return;
    var so = (screen.orientation && screen.orientation.angle) || window.orientation || 0;
    h = (h + so + 360) % 360;
    if(compass==null || Math.abs(((h - compass + 540) % 360) - 180) > 2){ compass = h; if(me) scheduleOverlay(); navOrientSoon(); }
  }, true); };
  if(typeof DeviceOrientationEvent.requestPermission==="function"){
    DeviceOrientationEvent.requestPermission().then(function(r){
      if(r==="granted") go();
      else { compDenied = true; toast("Blickrichtung nicht erlaubt. Schließe die App ganz, öffne sie neu und tippe auf den Standort-Button – dann „Erlauben“ wählen.", false); }
    }).catch(function(){ compAsked = false; });
  } else go();
}
function meHeading(){
  if(!me) return null;
  if(compass!=null) return compass;
  if(me.hd!=null && !isNaN(me.hd) && me.spd!=null && me.spd > 0.7) return me.hd;
  if(trail.length > 2){ var a = trail[Math.max(0, trail.length-4)], b = trail[trail.length-1]; if(dist(a, b) > 12){ var dy = (b.la-a.la)*111320, dx = (b.lo-a.lo)*111320*Math.cos(b.la*Math.PI/180); return (Math.atan2(dx, dy)*180/Math.PI + 360) % 360; } }
  return null;
}
function startLocate(silent){
  if(!("geolocation" in navigator)){ toast("Dieses Gerät gibt keinen Standort frei.", false); return; }
  startCompass();
  if(watchId!==null){ if(me) centerOn(me, 15.5); return; }
  firstFix = silent!==true;
  watchId = navigator.geolocation.watchPosition(function(pos){
    me = {la:pos.coords.latitude, lo:pos.coords.longitude, acc:pos.coords.accuracy, hd:pos.coords.heading, spd:pos.coords.speed};
    if(me.acc < 60){ var lt = trail[trail.length-1]; if(!lt || dist(lt, me) > 6){ trail.push({la:me.la, lo:me.lo, t:Date.now()}); if(trail.length > 400) trail.shift(); } }
    if(firstFix){ firstFix = false; centerOn(me, 15.5); }
    setLocBtn(); scheduleOverlay(); locShare(); if(typeof frlTick==="function") frlTick();
    // Orts-Pop-up bei Standort-Updates höchstens alle 15 s neu aufbauen (sonst flackert es)
    if(sel && !$("card").hidden && Date.now() - (window.__cardLoc||0) > 15000){ window.__cardLoc = Date.now(); renderCard(); }
    var oldA = meA; meAnchor(); if(meA!==oldA && cur===todayKey()){ if(tab==="day") renderSheetSoon(); scheduleOverlay(); }
    if(goSt && !$("catPop").hidden && $("catPop").querySelector("[data-act=gofrom]")) renderGo(true);
    navOnPos();
  }, function(err){
    var m = err && err.code===1 ? "Standortzugriff abgelehnt. Erlaube ihn unter Einstellungen › Datenschutz › Ortungsdienste › Safari-Websites." : "Standort konnte nicht bestimmt werden.";
    if(!me || (err && err.code===1)) toast(m, false);
    if(err && err.code===1){ navigator.geolocation.clearWatch(watchId); watchId = null; me = null; }
    setLocBtn();
  }, {enableHighAccuracy:true, maximumAge:5000, timeout:20000});
  setLocBtn();
}
$("locBtn").addEventListener("click", function(){ startLocate(); });
/* ---------- App-Demo: Einführung zum Durchklicken ----------
   Eigene Ebene über der App mit gezeichneten Mini-Bildschirmen. Sie liest und ändert keine Reisedaten;
   gemerkt wird nur, dass ein neues Konto die Demo auf diesem Gerät schon gesehen hat. */
/* Schritte je Rolle, in Kapitel gegliedert (ch, siehe DM_CH). s = Bildschirm im Mini-Handy, on = hervorgehobene Teile, ring = pulsierender Ring,
   f = Fingerposition [x, y] im Mini-Handy (224 × 316), fm = "swipe"/"up" für Wischbewegung, v = Reiter im Tagesplan, a = Animation, b = Infoblase,
   real = das echte Bedienelement dazu: {v: Ansicht aus DM_VIEW, el: Selektor} – „In der App zeigen“ öffnet die Ansicht und hebt es hervor */
var DM_CH = {start:"Willkommen", plan:"Planen", go:"Unterwegs", follow:"Mitverfolgen", photo:"Fotos", share:"Teilen", comm:"Community", end:"Los geht’s"};
var DM_ROLES = {
  trav: [
    {ch:"start", s:"hero", t:"Willkommen bei Yovamo", p:"Deine Reisen, deine Freunde und ihre besten Tipps an einem Ort. Plane jeden Tag mit echten Wegen, entdecke, was Menschen empfehlen, denen du vertraust, und teile deine schönsten Momente."},
    {ch:"start", s:"why", t:"Tipps von Freunden statt anonymer Sterne", p:"Sieh, wo deine Freunde waren und was sie wirklich lieben. Ein Tipp – und der Ort liegt in deinem Plan, samt Fußweg und U-Bahn dorthin.", ring:".mw-take", f:[195,142]},
    {ch:"start", s:"pillars", t:"Vorher, unterwegs, danach", p:"Vorher planst du Tag für Tag. Unterwegs führt dich die Karte und du hältst Fotos fest – auch ohne Netz. Danach bleibt ein Rückblick, den du mit Freunden teilst."},
    {ch:"plan", t:"Die Leiste", p:"Karte, Liste deiner Orte, Entdecken, Suche, Chats, Mitteilungen und dein Profil – von hier erreichst du alles mit einem Tipp.", on:".m-bar", ring:".m-bar", f:[112,21], real:{v:"map", el:"#tabbar"}},
    {ch:"plan", s:"trips", t:"Deine Reisen auf einen Blick", p:"Tippe auf die Reise und dann aufs Reisefeld: Dort wechselst du zwischen Reisen und siehst ihren Status – Aktuell, In Planung, Option oder Abgeschlossen. Ziele, vergangene und beobachtete Reisen haben eigene Reiter, mit Suche.", ring:".mt-now", f:[60,50], real:{v:"tripmenu", el:"#tripMenu"}},
    {ch:"plan", s:"opt", t:"Noch nicht sicher? Als Option anlegen", p:"Im Profil bei „Neue Reise“ schaltest du „Option“ ein: Die Reise braucht dann keinen Termin und kein Hotel, nur Name und Ziel. Sammle schon Ideen und leg sie später fest.", ring:".mo-sw", f:[192,64], real:{v:"prof", el:"#profView [data-act=pfnew]"}},
    {ch:"plan", t:"Orte sammeln", p:"Über die Lupe findest du Cafés, Sehenswürdigkeiten und mehr. Alles, was dich interessiert, merkst du dir mit dem Lesezeichen unter „Gemerkt“. Mit dem ＋ planst du einen Ort für einen Tag ein.", on:".m-srch,.m-sheet", ring:".m-srch", v:"wish", f:[199,232], real:{v:"map", el:"#srchBtn"}},
    {ch:"plan", s:"stay", t:"Unterkünfte planen", p:"Im Planer unter „Unterkünfte“ siehst du für jede Nacht, wo ihr schlaft, und offene Nächte fallen sofort auf. Kandidaten vergleichst du nach Bewertung, Preis und Lage; „Einplanen“ legt die Nächte fest.", ring:".ms-h2", f:[176,226], real:{v:"stay", el:"#plView .stay"}},
    {ch:"plan", t:"Tag für Tag planen", p:"Links wählst du den Reisetag. Im Tagesplan stehen deine Stopps in der richtigen Reihenfolge, auf der Karte siehst du die Route mit Fußwegen und U-Bahn.", on:".m-rail,.m-sheet,.m-route,.m-pin,.m-hotel", ring:".m-rail", f:[22,87], real:{v:"day", el:"#rail"}},
    {ch:"plan", t:"Reihenfolge ändern", p:"Halte einen Stopp 1 Sekunde gedrückt, bis er sich anhebt, und zieh ihn an die gewünschte Stelle. Die Route passt sich automatisch an.", on:".m-sheet", a:"sort", real:{v:"day", el:"#body li.st > .stc"}},
    {ch:"plan", s:"card", t:"Ort antippen", p:"Ein Tipp auf einen Ort öffnet seine Karte: Tipps von Freunden, die nächste Haltestelle und darunter Zur Planung, Route, Details und Mehr.", ring:".mc-plan", f:[38,262], real:{v:"wish", el:"#body li.wi"}},
    {ch:"go", s:"lay", t:"Die Karte kennt dein Reiseziel", p:"Über die Ebenen blendest du ÖPNV, Bezirke und Cafés ein – vom Verkehrsmittel bis zur einzelnen Linie. Das gilt nicht nur für New York: Wohin du die Karte auch schiebst, lädt die App die Linien dazu, am Reiseziel auch die Bezirke.", ring:".ml-tr", f:[150,70], real:{v:"map", el:"#layersBtn"}},
    {ch:"go", s:"bike", t:"Leihräder in vielen Städten", p:"Bike Share zeigt Stationen mit freien Rädern und Plätzen live – in New York und vielen weiteren Städten. Plane eine Etappe mit dem Rad, die Navigation führt dich zur Station.", ring:".mb-card", f:[112,250], real:{v:"layers", el:"#layers label:has(#lBike)"}},
    {ch:"go", s:"off", t:"Auch ohne Netz unterwegs", p:"Lade Karte und ÖPNV deiner Reise vorab herunter. Ohne Netz gehen Plan, Standort, Fotospots und Fotos weiter – hochgeladen wird, sobald wieder Internet da ist.", ring:".mf-btn", f:[60,125], real:{v:"tripset", el:"#offBox"}},
    {ch:"go", t:"Unterwegs festhalten", p:"Mit ＋ hältst du Fotos und neue Orte fest, erledigte Stopps hakst du ab. Der Pfeil zeigt deinen Standort.", on:".m-loc,.m-add,.m-sheet", ring:".m-add", f:[205,50], real:{v:"map", el:"#camBtn"}},
    {ch:"go", s:"photo", t:"Fotos ansehen", p:"Tippe auf ein Foto für das Vollbild. Nach links und rechts wischen zeigt die weiteren Fotos, nach unten ziehen schließt. Rechts unten stehen immer die Optionen zum Foto.", ring:".ms-side", f:[150,145], fm:"swipe", real:{v:"photo", el:"#pvLayer .pv-side"}},
    {ch:"go", s:"comment", t:"Gefällt mir & kommentieren", p:"Mit dem Herz zeigst du, dass dir ein Foto gefällt. Über die Sprechblase kommentierst du – mit @Name erwähnst du Mitreisende.", ring:".ms-cm", f:[18,95], real:{v:"photo", el:"#pvLayer .pv-side"}},
    {ch:"go", s:"vis", t:"Wer sieht was?", p:"Über das Symbol links legst du fest, wer ein Foto sieht: Privat nur Mitreisende, Reise auch Beobachter, Freunde zusätzlich deine Freunde, Alle jeder. Die Farbe zeigt die Wahl.", ring:".ms-vis", f:[18,145], real:{v:"photo", el:"#pvLayer [data-act=itemvispick]"}},
    {ch:"share", s:"send", t:"Foto oder Ort versenden", p:"Mit dem Papierflieger schickst du ein Foto oder einen Ort direkt in einen Chat. Oben suchst du den passenden Freund.", ring:".ms-pick", f:[110,128], real:{v:"photo", el:"#pvLayer [data-act=phsend]"}},
    {ch:"share", s:"chat", t:"Chatten", p:"In den Chats stimmt ihr euch ab. Geteilte Orte und Fotos erscheinen als Karte – ein Tipp öffnet sie auf deiner Karte.", ring:".mh-card", f:[160,68], real:{v:"map", el:"#tbChat"}},
    {ch:"share", s:"recap", t:"Tagesrückblick", p:"Aus deinen Stopps, Fotos und Notizen entsteht für jeden Tag ein Rückblick mit animierter Route. Seitlich wischen springt zum Vortag oder nächsten Tag.", f:[150,200], fm:"swipe", real:{v:"day", el:"#body .dkbs [data-act=recap]"}},
    {ch:"share", s:"share", t:"Gemeinsam reisen", p:"Lade Freunde als Mitreisende ein – sie planen mit. Beobachter sehen die Reise mit Fotos und Rückblick, können aber nichts ändern.", ring:".mx-seg", f:[75,193], real:{v:"tripset", el:"#plView .rs-isl"}},
    {ch:"comm", s:"reels", t:"Entdecken: Tipps zum Durchwischen", p:"Wische nach oben durch Fotos und Bewertungen von Freunden und der Community – passend zu deiner Reise. Mit dem Herz gefällt dir ein Ort, mit dem Lesezeichen merkst du ihn dir.", ring:".mr-take", f:[112,200], fm:"up", real:{v:"map", el:"#tbDisc"}},
    {ch:"comm", s:"insp", t:"Inspiration für später", p:"Unter „Inspiration“ siehst du Orte aus aller Welt. Übernimmst du einen, landet er in einem Ziel – auch ohne geplante Reise. Fährst du später hin, liegt alles schon bereit.", ring:".mi-z", f:[112,212], real:{v:"disc", el:"#dcView .fb-grip"}},
    {ch:"comm", s:"fol", t:"Freunde und Abos", p:"Schick Leuten eine Freundschaftsanfrage – nehmen sie an, seid ihr Freunde: Ihr seht Freunde-Inhalte, chattet und ladet euch zu Reisen ein. Creator kannst du auch ohne Freundschaft abonnieren.", ring:".mf-ok", f:[137,134], real:{v:"friends", el:"#acctPop [data-act=frtab][data-v=req]"}},
    {ch:"comm", s:"grp", t:"Gruppen für deine Leute", p:"Fasse Freunde in Gruppen zusammen, etwa Familie oder Lauftreff. Gruppen siehst nur du. Beim Einladen, Teilen oder Tipps-Fragen wählst du eine ganze Gruppe mit einem Tipp.", ring:".mg-q", f:[70,250], real:{v:"friends", el:"#acctPop [data-act=frmain][data-v=grp]"}},
    {ch:"comm", s:"prof", t:"Dein Profil", p:"Hier liegen deine Reisen als Kacheln mit Status, beobachtete Reisen, deine Ziele und eine Karte aller Orte. Oben siehst du, wer dir folgt und wem du folgst.", ring:".mp-cap", f:[120,62], real:{v:"prof", el:"#profView .pf-stats"}},
    {ch:"end", t:"Bereit für die nächste Reise?", p:"Bald hilft dir der KI-Assistent beim Planen, per Text oder Sprache. Diese Einführung findest du jederzeit wieder in deinem Profil.", on:".m-ki", ring:".m-ki", f:[205,78], real:{v:"map", el:"#aiBtn"}}
  ],
  obs: [
    {ch:"start", s:"hero", t:"Willkommen an Bord", p:"Jemand nimmt dich mit auf die Reise! Du siehst Plan, Karte, Fotos und Rückblicke, likest, kommentierst und chattest. Ändern können nur die Mitreisenden."},
    {ch:"follow", t:"Die Leiste", p:"Karte, Liste, Entdecken, Suche, Chats, Mitteilungen und dein Profil. Über die Glocke erfährst du, wenn es Neues von der Reise gibt.", on:".m-bar", ring:".m-bar", f:[170,21], real:{v:"map", el:"#tabbar"}},
    {ch:"follow", t:"Beobachtete Reisen", p:"Oben steht die Reise, die du gerade ansiehst. Tippe darauf, um zwischen beobachteten Reisen zu wechseln. Im Profil findest du sie unter „Beobachtet“.", on:".m-trip", ring:".m-trip", f:[42,50], real:{v:"map", el:"#tripBtn"}},
    {ch:"follow", t:"Den Tag verfolgen", p:"Links wählst du den Reisetag. Im Tagesplan siehst du alle Stopps, abgehakte sind schon besucht. Auf der Karte erscheinen die Orte mit ihren Fotos.", on:".m-rail,.m-sheet,.m-pin,.m-hotel", ring:".m-rail", f:[22,87], a:"done", real:{v:"day", el:"#rail"}},
    {ch:"follow", s:"notif", t:"Neues mitbekommen", p:"Neue Fotos, Kommentare und abgeschlossene Tage meldet dir die Glocke oben. Ein Tipp bringt dich direkt dorthin.", ring:".mn-first", f:[150,62], real:{v:"map", el:"#bellBtn"}},
    {ch:"photo", s:"photo", t:"Fotos ansehen", p:"Tippe auf ein Foto für das Vollbild und wische durch alle Fotos des Tages. Nach unten ziehen schließt die Ansicht wieder.", ring:".ms-img", f:[150,145], fm:"swipe", real:{v:"photo", el:"#pvLayer .pv-wrap"}},
    {ch:"photo", s:"comment", t:"Gefällt mir & kommentieren", p:"Zeig mit dem Herz, was dir gefällt, und schreib Kommentare zu Fotos. Die Reisenden sehen sie sofort.", ring:".ms-like,.ms-cm", f:[18,70], real:{v:"photo", el:"#pvLayer .pv-side"}},
    {ch:"photo", s:"photo", t:"Was Beobachter nicht sehen", p:"Als privat markierte Orte, Notizen und Fotos bleiben nur für die Mitreisenden. Fotos herunterladen und den Plan ändern können nur Mitreisende.", ring:".ms-side", obsNote:true, real:{v:"photo", el:"#pvLayer .pv-side"}},
    {ch:"share", s:"recap", t:"Tagesrückblick", p:"Für jeden Tag gibt es einen Rückblick mit Route, Stationen und Momenten. Seitlich wischen springt zum Vortag oder nächsten Tag.", f:[150,200], fm:"swipe", real:{v:"day", el:"#body .dkbs [data-act=recap]"}},
    {ch:"share", s:"chat", t:"Chatten & teilen", p:"Schick ein Foto oder einen Ort mit dem Papierflieger an Freunde und schreib den Reisenden direkt im Chat.", ring:".mh-card", f:[160,68], real:{v:"map", el:"#tbChat"}},
    {ch:"comm", s:"reels", t:"Entdecken", p:"Wische durch die Tipps von Freunden und der Community. Gefällt dir ein Ort, merkst du ihn dir mit dem Lesezeichen für deine eigene nächste Reise.", ring:".mr-take", f:[112,200], fm:"up", real:{v:"map", el:"#tbDisc"}},
    {ch:"comm", s:"fol", t:"Freundschaftsanfrage", p:"Schick den Reisenden eine Freundschaftsanfrage – nehmen sie an, seid ihr Freunde und könnt chatten.", ring:".mf-ok", f:[137,134], real:{v:"friends", el:"#acctPop [data-act=frtab][data-v=req]"}},
    {ch:"end", t:"Viel Spaß beim Mitreisen!", p:"Beobachtete Reisen findest du im Profil unter „Beobachtet“. Diese Einführung findest du dort jederzeit wieder.", on:".m-bar", ring:".m-bar .av", f:[200,21], real:{v:"map", el:"#tbProf"}}
  ]
};
var dmRole = "trav", dmI = 0;
function DM_STEPS_NOW(){ return DM_ROLES[dmRole]; }
function dmSv(d, vb, sw){ return "<svg viewBox=\"0 0 "+(vb||24)+" "+(vb||24)+"\" fill=\"none\" stroke=\"currentColor\" stroke-width=\""+(sw||2)+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; }
var DMI = {
  map:"<path d=\"M9 4 3.5 6v14L9 18l6 2 5.5-2V4L15 6 9 4z\"/><path d=\"M9 4v14M15 6v14\"/>",
  list:"<path d=\"M9 6h11M9 12h11M9 18h11\"/><circle cx=\"4.5\" cy=\"6\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"4.5\" cy=\"12\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"4.5\" cy=\"18\" r=\"1.3\" fill=\"currentColor\"/>",
  disc:"<circle cx=\"12\" cy=\"12\" r=\"9\"/><path d=\"m15.5 8.5-2.2 4.8-4.8 2.2 2.2-4.8z\"/>",
  srch:"<circle cx=\"10.5\" cy=\"10.5\" r=\"6.5\"/><path d=\"m20 20-4.8-4.8\"/>",
  chat:"<path d=\"M20.5 11.6c0 4.3-3.8 7.6-8.5 7.6-1.2 0-2.3-.2-3.3-.6L4 20l1.2-3.6C4.1 15 3.5 13.4 3.5 11.6 3.5 7.4 7.3 4 12 4s8.5 3.4 8.5 7.6z\"/>",
  bell:"<path d=\"M6 9.8a6 6 0 0 1 12 0c0 4.3 1.7 6 2.3 6.7H3.7C4.3 15.8 6 14.1 6 9.8z\"/><path d=\"M9.8 19.6a2.3 2.3 0 0 0 4.4 0\"/>",
  heart:"<path d=\"M10 17s-6.5-4-6.5-8.6A3.6 3.6 0 0 1 10 6.3a3.6 3.6 0 0 1 6.5 2.1C16.5 13 10 17 10 17z\"/>",
  cm:"<path d=\"M4 4.5h12v8.5H9l-3.5 3v-3H4z\"/>",
  send:"<path d=\"M17.5 2.5 9 11M17.5 2.5l-5 15-3.5-6.5-6.5-3.5z\"/>",
  more:"<circle cx=\"5\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"10\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"15\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/>",
  route:"<path d=\"M17 3L3 9.2l6 1.8 1.8 6z\"/>",
  plus:"<path d=\"M10 4.5v11M4.5 10h11\"/>"
};
function dmPhotoHTML(){
  var b = function(cls, ic, extra){ return "<span class=\"mk ms-b "+cls+"\">"+ic+(extra||"")+"</span>"; };
  return "<div class=\"ms ms-ph\"><div class=\"mk ms-img\"><i class=\"sun\"></i><svg class=\"br\" viewBox=\"0 0 224 150\" aria-hidden=\"true\"><path d=\"M0 92 Q60 40 78 22 M78 22 Q110 70 146 22 M146 22 Q170 50 224 70\" stroke=\"#e8e1d6\" stroke-width=\"1.4\" fill=\"none\" opacity=\".9\"/><path d=\"M0 104 H224\" stroke=\"#6b5a4a\" stroke-width=\"5\"/><g fill=\"#b9a68e\"><path d=\"M68 18 h20 v92 h-20z\"/><path d=\"M136 18 h20 v92 h-20z\"/></g><g fill=\"#7a8fa3\"><path d=\"M72 46 h4 v-8 a2 2 0 0 1 4 0 v8 h4 v20 h-12z\"/><path d=\"M140 46 h4 v-8 a2 2 0 0 1 4 0 v8 h4 v20 h-12z\"/></g><path d=\"M78 22 L40 104 M78 22 L110 104 M146 22 L118 104 M146 22 L190 104\" stroke=\"#e8e1d6\" stroke-width=\".7\" opacity=\".7\"/></svg></div>"+
    "<div class=\"ms-ttl\">Brooklyn Bridge</div><span class=\"ms-x\">✕</span>"+
    "<div class=\"mk ms-side\">"+b("ms-like on", dmSv(DMI.heart, 20, 1.8), "<em>4</em>")+b("ms-cm", dmSv(DMI.cm, 20, 1.8), "<em>2</em>")+b("ms-map", dmSv(DMI.map, 24, 2))+
      b("ms-send", dmSv(DMI.send, 20, 1.8))+b("ms-more mx-own", dmSv(DMI.more, 20, 1.8))+"</div>"+
    "<div class=\"ms-cap\">Abendlicht über dem East River</div><div class=\"ms-cnt\">3 / 12</div>"+
    "<div class=\"ms-obsnote\">"+ic("lock", "ii")+" Private Fotos und Notizen siehst du nicht · Herunterladen nur für Mitreisende</div>"+
    "<div class=\"ms-panel\"><b>Kommentare · 2</b><p><i style=\"background:#E5A100\">A</i><span><b>@anna</b> Traumhaft! 😍</span></p><p><i style=\"background:#5E9970\">L</i><span><b>@Ludwig</b> Da müssen wir auch hin</span></p><span class=\"ms-in\">Kommentieren · @ erwähnt</span></div>"+
    "<div class=\"mk ms-vispop\"><div class=\"vh\">Foto sichtbar für</div><p><i class=\"pr\">"+ILOCK+"</i><span><b>Privat</b><small>nur Mitreisende</small></span></p><p class=\"sel\"><i class=\"tr\">"+VISTRIP+"</i><span><b>Reise</b><small>+ Beobachter</small></span><em>✓</em></p><p><i class=\"pu\">"+VISPUB+"</i><span><b>Freunde</b><small>+ Freunde</small></span></p><p><i class=\"al\">"+VISALL+"</i><span><b>Alle</b><small>öffentlich, mit Rückfrage</small></span></p></div>"+
    "<div class=\"mk ms-pick\"><div class=\"vh\">Foto im Chat schicken an …</div><span class=\"ms-q\">Freunde suchen</span><p><i style=\"background:#E5A100\">A</i>@anna</p><p><i style=\"background:#5E9970\">L</i>@Ludwig</p><p><i style=\"background:#8C78AE\">C</i>@Clara</p></div></div>";
}
/* Weitere Bildschirme im Mini-Handy (data-sc = Schritt s); jeder bildet die echte Ansicht der App nach */
function dmAv(c, l){ return "<i class=\"mz-av\" style=\"background:"+c+"\">"+l+"</i>"; }
function dmScreensHTML(){
  var I = function(n){ return ic(n, "ii"); }, HEART = dmSv(DMI.heart, 20, 1.8), SAVE = I("save");
  return ""+
  // Willkommen: Karte mit Route, Empfehlungen schweben herein
  "<div class=\"ms mz mz-hero\" data-sc=\"hero\"><div class=\"mzh-glow\"></div>"+
    "<svg class=\"mzh-map\" viewBox=\"0 0 224 316\" aria-hidden=\"true\"><path class=\"st\" d=\"M-10 210 L240 120 M-10 120 L240 250 M40 -10 L120 330 M150 -10 L190 330\"/>"+
      "<path class=\"rt\" d=\"M44 236 C70 200 60 170 96 158 S150 150 158 116 S176 74 186 60\"/>"+
      "<circle class=\"pn p1\" cx=\"44\" cy=\"236\" r=\"6\"/><circle class=\"pn p2\" cx=\"96\" cy=\"158\" r=\"6\"/><circle class=\"pn p3\" cx=\"158\" cy=\"116\" r=\"6\"/><circle class=\"pn p4\" cx=\"186\" cy=\"60\" r=\"6\"/></svg>"+
    "<div class=\"mzh-brand\"><b>Yovamo</b><small>Planen · Entdecken · Teilen</small></div>"+
    "<div class=\"mzh-c mzh-c1\">"+dmAv("#E5A100", "A")+"<span><b>@anna empfiehlt</b><small>Katz’s Delicatessen</small></span><em>Outstanding</em></div>"+
    "<div class=\"mzh-c mzh-c2\"><span class=\"hz\">"+HEART+"</span><b>128</b></div>"+
    "<div class=\"mzh-c mzh-c3\"><span class=\"ok\">✓</span><span><b>Eingeplant</b><small>Tag 2 · 12 Min. zu Fuß</small></span></div>"+
    "<div class=\"mzh-c mzh-c4\">"+dmAv("#5E9970", "L")+dmAv("#8C78AE", "C")+dmAv("#007AFF", "F")+"<small>reisen mit</small></div></div>"+
  // Warum: Tipp eines Freundes → im Plan
  "<div class=\"ms mz mz-why\" data-sc=\"why\"><div class=\"mzw-reel\"><div class=\"mzw-who\">"+dmAv("#E5A100", "A")+"<span><b>@anna</b><small>Freundin · New York</small></span></div>"+
      "<div class=\"mzw-side\"><span>"+HEART+"<em>24</em></span><span class=\"mk mw-take\">"+SAVE+"<em>9</em></span></div>"+
      "<div class=\"mzw-txt\"><b>Katz’s Delicatessen</b><small>Restaurant · <em>Must Have</em></small><p>„Pastrami! Unbedingt am Tresen bestellen.“</p></div></div>"+
    "<div class=\"mzw-arr\">"+dmSv("<path d=\"M12 4v15M6 13l6 6 6-6\"/>", 24, 2.4)+"</div>"+
    "<div class=\"mzw-plan\"><span class=\"n\">3</span><span><b>Katz’s Delicatessen</b><small>Tag 2 · 12 Min. zu Fuß · F-Linie 2 Av</small></span><span class=\"ok\">✓</span></div></div>"+
  // Vorher · unterwegs · danach
  "<div class=\"ms mz mz-pil\" data-sc=\"pillars\">"+
    "<div class=\"mzp-r\"><i style=\"--c:#007AFF\">"+I("cal")+"</i><span><b>Vorher</b><small>Tage planen, echte Wege, Unterkünfte</small></span></div>"+
    "<div class=\"mzp-r\"><i style=\"--c:#2e9b5a\">"+I("camera")+"</i><span><b>Unterwegs</b><small>Navigation, ÖPNV, Fotos – auch offline</small></span></div>"+
    "<div class=\"mzp-r\"><i style=\"--c:#AF52DE\">"+I("star")+"</i><span><b>Danach</b><small>Rückblick, Bewertungen, Tipps für Freunde</small></span></div></div>"+
  // Reise-Menü mit Status
  "<div class=\"ms mz mz-trips\" data-sc=\"trips\"><div class=\"mzt-menu\">"+
    "<p class=\"mk mt-now sel\"><b>New York</b><small><em class=\"tg\">Aktuell</em> · 21.–27. Okt.</small></p>"+
    "<p><b>Lissabon</b><small><em class=\"to\">In Planung</em> · 14.–20. Mai</small></p>"+
    "<p><b>Japan</b><small><em class=\"tv\">Option</em> · ohne Termin</small></p>"+
    "<p><b>Rom</b><small><em class=\"td\">Abgeschlossen</em> · Apr. 2026</small></p>"+
    "<hr><p class=\"a\">Planer</p><p class=\"a\">Einstellungen</p><p class=\"a\">Stöbern</p></div></div>"+
  // Neue Reise als Option
  "<div class=\"ms mz mz-opt\" data-sc=\"opt\"><div class=\"mzo-h\"><b>Neue Reise</b><span class=\"x\">✕</span></div>"+
    "<div class=\"mzo-opt\"><span><b>Option</b><small>Noch nicht fest? Ohne Termin anlegen</small></span><span class=\"mk mo-sw\"></span></div>"+
    "<div class=\"mzo-l\">Reise</div><div class=\"mzo-g\"><span>Name</span><b>Japan</b></div>"+
    "<div class=\"mzo-fade\"><div class=\"mzo-l\">Zeitraum</div><div class=\"mzo-g\"><span>Anreise</span><i>Datum</i></div><div class=\"mzo-l\">Hotels</div><div class=\"mzo-g\"><span>Hotel</span><i>Lage fehlt</i></div></div>"+
    "<div class=\"mzo-l\">Reiseziel</div><div class=\"mzo-g\"><span>Ort</span><b>Tokio</b></div><div class=\"mzo-g\"><span>Ort</span><b>Kyoto</b></div>"+
    "<div class=\"mzo-f\"><span>Abbrechen</span><span class=\"p\">Reise anlegen</span></div></div>"+
  // Unterkünfte im eigenen Reiter
  "<div class=\"ms mz mz-stay\" data-sc=\"stay\"><div class=\"mzs-sh\"><span class=\"m-handle\"></span><div class=\"m-tabs\"><span>Tagesplan</span><span>Gemerkt</span><span class=\"a\">Unterkünfte</span></div>"+
    "<div class=\"mzs-ch\"><span class=\"y\">5 von 6 Nächten</span><span>Mo 26. offen</span></div>"+
    "<div class=\"mzs-r\"><i>"+I("hotel")+"</i><span><b>voco Times Square South</b><small>Gebucht · Mi 21. – So 25. · 4 Nächte</small></span></div>"+
    "<div class=\"mzs-r\"><i>"+I("hotel")+"</i><span><b>The Hoxton Williamsburg</b><small>Very Good · Tipp von @anna</small></span><em class=\"mk ms-h2\">Einplanen</em></div>"+
    "<div class=\"mzs-r\"><i>"+I("hotel")+"</i><span><b>Arlo SoHo</b><small>2 Fotos · 450 m zur U-Bahn</small></span></div></div></div>"+
  // Kartenebenen je Reiseziel (hier Lissabon)
  "<div class=\"ms mz mz-lay\" data-sc=\"lay\"><svg class=\"mzl-map\" viewBox=\"0 0 224 316\" aria-hidden=\"true\"><path d=\"M-5 250 C60 230 120 260 230 220\" stroke=\"#c3d6e2\" stroke-width=\"40\" fill=\"none\"/><path d=\"M20 40 L200 200\" stroke=\"#3a8fd6\" stroke-width=\"3\"/><path d=\"M10 150 C80 120 140 140 220 90\" stroke=\"#E5A100\" stroke-width=\"3\"/><path d=\"M60 0 L120 210\" stroke=\"#d6453a\" stroke-width=\"2.4\" stroke-dasharray=\"5 3\"/></svg>"+
    "<div class=\"mzl-trip\">Lissabon <small>14.–20. Mai ⌄</small></div>"+
    "<div class=\"mz-pop mzl-pop\"><div class=\"mzo-l\">Auf der Karte</div>"+
      "<p class=\"mk ml-tr\"><i class=\"ck part\"></i><span class=\"sw\" style=\"background:linear-gradient(90deg,#3a8fd6 0 33%,#E5A100 33% 66%,#d6453a 66%)\"></span><b>ÖPNV</b><small>3 von 6</small><em class=\"cv\">⌃</em></p>"+
      "<div class=\"mzl-sub\"><p><i class=\"ck y\"></i><span class=\"sw\" style=\"background:#3a8fd6\"></span>Metro / U-Bahn</p><p><i class=\"ck y\"></i><span class=\"sw\" style=\"background:#E5A100\"></span>Tram</p><p><i class=\"ck y\"></i><span class=\"sw\" style=\"background:#d6453a\"></span>Seilbahnen</p><p><i class=\"ck\"></i><span class=\"sw\" style=\"background:#2f6fd6\"></span>Busse</p><p><i class=\"ck\"></i><span class=\"sw\" style=\"background:#1BA1E2\"></span>Fähren</p><p><i class=\"ck\"></i><span class=\"sw\" style=\"background:#0A6CDB\"></span>Bike Share</p></div>"+
      "<p><i class=\"ck y\"></i><span class=\"sw\" style=\"background:#8e8e93\"></span><b>Gemerkt</b></p><p><i class=\"ck\"></i><span class=\"sw dash\"></span><b>Bezirke</b></p></div></div>"+
  // Leihräder (Station mit Live-Verfügbarkeit, hier Paris)
  "<div class=\"ms mz mz-bike\" data-sc=\"bike\"><div class=\"mzb-map\"><i style=\"left:40px;top:70px\">7</i><i style=\"left:120px;top:52px\">3</i><i class=\"z\" style=\"left:170px;top:110px\">0</i><i style=\"left:84px;top:132px\">12</i><i style=\"left:150px;top:168px\">5</i></div>"+
    "<div class=\"mk mb-card\"><div class=\"mzb-h\"><span class=\"cic\">"+LMBIKE+"</span><span><b>Rue de Rivoli – Louvre</b><small>Vélib’ Station · 35 Plätze</small></span></div>"+
      "<div class=\"mzb-av\"><span><b>7</b>Räder<small>davon 2 E-Bikes</small></span><span><b>21</b>freie Plätze</span></div><small class=\"mzb-n\">Stand: gerade eben · live</small>"+
      "<div class=\"mzb-t\"><span class=\"p\">"+dmSv(DMI.route, 20, 1.8)+"Navigieren</span><span>"+LMBIKE+"So geht’s</span><span>"+I("sync")+"Aktualisieren</span></div></div></div>"+
  // Offline verfügbar (Reise-Ansicht)
  "<div class=\"ms mz mz-off\" data-sc=\"off\"><div class=\"mzf-ban\">Offline: Plan und Routen gehen weiter · 2 Fotos warten</div>"+
    "<div class=\"mz-pop mzf-pop\"><b class=\"mzf-t\">New York</b><small class=\"mzf-s\"><em class=\"tg\">Aktuell</em> · 21.–27. Okt. · 7 Tage</small>"+
      "<div class=\"mzo-l\">Offline verfügbar</div><small class=\"mzf-n\">Karte und ÖPNV des Reisegebiets ohne Netz nutzen · ca. 300 Kacheln (~15 MB)</small>"+
      "<div class=\"mzf-row\"><span class=\"mk mf-btn\"><span class=\"l\">Laden</span><span class=\"bar\"><i></i></span><span class=\"ok\">✓ Offline bereit</span></span></div>"+
      "<small class=\"mzf-n\">Ohne Netz gehen Plan, GPS-Standort, Fotospots und Fotos weiter.</small></div></div>"+
  // Entdecken als Reels
  "<div class=\"ms mz mz-reel\" data-sc=\"reels\"><div class=\"mzr-top\"><span class=\"tg\"><i></i>New York ⌄</span><span class=\"sg\"><b>Alle</b><span>Freunde</span></span></div>"+
    "<div class=\"mzr-track\">"+
      "<div class=\"mzr-c\" style=\"--a:#3f8f7a;--b:#16302b\"><span class=\"n\">1/3</span><div class=\"mzr-side\"><span>"+HEART+"<em>342</em></span><span class=\"mk mr-take\">"+SAVE+"<em>97</em></span><span>"+dmSv(DMI.cm, 20, 1.8)+"<em>3</em></span><span>"+dmSv(DMI.more, 20, 1.8)+"</span></div>"+
        "<div class=\"mzr-tx\"><div class=\"w\">"+dmAv("#E5A100", "A")+"<b>@anna</b><small>Freund · Okt. 2026</small></div><b class=\"t\">The High Line</b><small>Park · Gansevoort St bis 34th St</small><span class=\"r\">Ø Must Have · 2 Bewertungen</span></div></div>"+
      "<div class=\"mzr-c\" style=\"--a:#c9853f;--b:#3a1e10\"><span class=\"n\">1/2</span><div class=\"mzr-side\"><span>"+HEART+"<em>58</em></span><span>"+SAVE+"<em>21</em></span><span>"+dmSv(DMI.cm, 20, 1.8)+"<em>1</em></span><span>"+dmSv(DMI.more, 20, 1.8)+"</span></div>"+
        "<div class=\"mzr-tx\"><div class=\"w\">"+dmAv("#5E9970", "L")+"<b>@Ludwig</b><small>öffentlich · Sep. 2026</small></div><b class=\"t\">Joe’s Pizza</b><small>Restaurant · Carmine St</small><span class=\"r\">Ø Very Good · 4 Bewertungen</span></div></div></div></div>"+
  // Inspiration → Ziel ohne Reise
  "<div class=\"ms mz mz-reel mz-insp\" data-sc=\"insp\"><div class=\"mzr-top\"><span class=\"tg in\">"+I("compass")+"Inspiration ⌄</span><span class=\"sg\"><b>Alle</b><span>Freunde</span></span></div>"+
    "<div class=\"mzr-track\"><div class=\"mzr-c\" style=\"--a:#5c8fc9;--b:#1d2c47\"><span class=\"n\">1/4</span><div class=\"mzr-side\"><span>"+HEART+"<em>211</em></span><span class=\"y\">"+SAVE+"<em>65</em></span><span>"+dmSv(DMI.cm, 20, 1.8)+"<em>6</em></span><span>"+dmSv(DMI.more, 20, 1.8)+"</span></div>"+
      "<div class=\"mzr-tx\"><div class=\"w\">"+dmAv("#8C78AE", "C")+"<b>@Clara</b><small>öffentlich · Lissabon</small></div><b class=\"t\">Miradouro da Graça</b><small>Aussicht · Graça, Lissabon</small><span class=\"r\">Ø Outstanding · 5 Bewertungen</span></div></div></div>"+
    "<div class=\"mk mi-z\"><span class=\"ok\">"+SAVE+"</span><span><b>Im Ziel „Lissabon“ gemerkt</b><small>Liegt bereit, wenn du dorthin reist</small></span></div></div>"+
  // Follower & Gefolgt mit Anfragen
  "<div class=\"ms mz mz-fol\" data-sc=\"fol\"><div class=\"mz-pop\"><div class=\"mzk-h\"><b>Freunde &amp; Abos</b><span class=\"x\">✕</span></div>"+
    "<div class=\"mzf-pills\"><span>"+I("friends")+"Gruppen <em>2</em></span><span>"+FRREQICO+"Anfragen <i class=\"bd\">1</i></span></div>"+
    "<div class=\"mzf-seg\"><b>Freunde <em>12</em></b><span>Abos <em>9</em></span></div>"+
    "<div class=\"mzf-req\">"+dmAv("#8C78AE", "C")+"<span><b>@Clara</b><small>möchte mit dir befreundet sein</small></span><em class=\"mk mf-ok\">Annehmen</em><em class=\"no\">✕</em></div>"+
    "<div class=\"mzf-p\">"+dmAv("#E5A100", "A")+"<span><b>@anna</b><small>Ihr folgt euch · Freunde</small></span></div>"+
    "<div class=\"mzf-p\">"+dmAv("#5E9970", "L")+"<span><b>@Ludwig</b><small>Creator</small></span><em class=\"fb\">Abonnieren</em></div></div></div>"+
  // Freundesgruppen
  "<div class=\"ms mz mz-grp\" data-sc=\"grp\"><div class=\"mz-pop\"><div class=\"mzk-h\"><b>Gruppen</b><span class=\"x\">✕</span></div>"+
    "<div class=\"mzf-p\"><span class=\"gi\">"+I("friends")+"</span><span><b>Familie</b><small>4 Personen</small></span></div>"+
    "<div class=\"mzf-p\"><span class=\"gi\">"+I("friends")+"</span><span><b>Lauftreff</b><small>6 Personen</small></span></div>"+
    "<div class=\"mzf-p\"><span class=\"gi add\">+</span><span><b>Neue Gruppe</b><small>Nur für dich sichtbar</small></span></div></div>"+
    "<div class=\"mz-pop mzg-ask\"><div class=\"mzo-l\">Freunde nach Tipps fragen · An</div><div class=\"mzg-q\"><span class=\"mk mg-q y\">"+I("friends")+"Familie <small>4</small></span><span>"+I("friends")+"Lauftreff <small>6</small></span></div></div></div>"+
  // Profil
  "<div class=\"ms mz mz-prof\" data-sc=\"prof\"><div class=\"mzq-h\"><span class=\"mzq-av\">F</span><span class=\"mzq-n\"><b>Ferdinand</b><span class=\"mk mp-cap\">"+I("friends")+"<b>12</b> Freunde <i></i><b>9</b> Abos</span></span><span class=\"mzq-g\">⚙</span></div>"+
    "<div class=\"mzq-seg\"><b>Reisen <em>4</em></b><span>Beobachtet <em>1</em></span><span>Ziele</span><span>Karte</span></div>"+
    "<div class=\"mzq-tiles\"><span style=\"--a:#3a6fd6;--b:#12224a\"><em class=\"pfs-now\">Aktuell</em><b>New York</b><small>21.–27.10.</small></span><span style=\"--a:#d9a24a;--b:#6b3f12\"><em class=\"pfs-plan\">In Planung</em><b>Lissabon</b><small>14.–20.5.</small></span>"+
      "<span style=\"--a:#b07ad6;--b:#3b1d57\"><em class=\"pfs-opt\">Option</em><b>Japan</b><small>ohne Termin</small></span><span style=\"--a:#8d8d93;--b:#2b2b30\"><em class=\"pfs-done\">Abgeschlossen</em><b>Rom</b><small>Apr. 2026</small></span></div></div>";
}
function dmMockHTML(){
  var bar = ["map","list","disc","srch","chat","bell"].map(function(k, i){ return "<span class=\"bi"+(i===0?" a":"")+"\">"+dmSv(DMI[k])+"</span>"; }).join("")+"<span class=\"bi av\">F</span>";
  return "<div class=\"m-water\"></div><div class=\"m-park\"></div><div class=\"m-streets\"></div>"+
    "<div class=\"mk m-route\"><svg viewBox=\"0 0 224 316\" aria-hidden=\"true\"><path d=\"M150 78 L138 92\" stroke=\"#17212c\" stroke-width=\"2\" stroke-dasharray=\"2 3\" fill=\"none\"/><path d=\"M138 92 L128 110 L140 135 L112 158\" stroke=\"#F5C431\" stroke-width=\"4\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\"/></svg></div>"+
    "<div class=\"mk m-hotel\" style=\"left:142px;top:70px\">⌂</div>"+
    "<div class=\"mk m-pin\" style=\"left:120px;top:102px\">1</div><div class=\"mk m-pin\" style=\"left:132px;top:127px\">2</div><div class=\"mk m-pin\" style=\"left:104px;top:150px\">3</div>"+
    "<div class=\"mk m-dot\" style=\"left:64px;top:126px;background:#C98A4B\"></div><div class=\"mk m-dot\" style=\"left:170px;top:116px;background:#5E97B5\"></div>"+
    "<div class=\"m-bubble\" style=\"top:104px\">Ralph's Coffee · 6 Min. zu Fuß</div>"+
    "<div class=\"mk m-bar\">"+bar+"</div>"+
    "<div class=\"mk m-trip\">New York <small>21.–27. Okt. ⌄</small></div>"+
    "<div class=\"mk m-btn m-srch\">"+dmSv(DMI.srch, 24, 2.4)+"</div><div class=\"mk m-btn m-add mx-own\">＋</div>"+
    "<div class=\"mk m-rail\"><b>2</b>So 25.</div>"+
    "<div class=\"mk m-cb m-ki\"><span>KI</span></div><div class=\"mk m-cb m-lay\"></div><div class=\"mk m-cb m-side\"></div><div class=\"mk m-cb m-loc\"></div>"+
    "<div class=\"mk m-sheet\"><span class=\"m-handle\"></span><div class=\"m-hf\"></div>"+
      "<div class=\"m-tabs\"><span class=\"tp\">Tagesplan</span><span class=\"tw\">Gemerkt</span></div>"+
      "<div class=\"m-rows m-plan\">"+
        "<div class=\"m-row\"><span class=\"g\">⋮⋮</span><span class=\"n\">1</span><span class=\"t\">Flatiron Building</span></div>"+
        "<div class=\"m-row\"><span class=\"g\">⋮⋮</span><span class=\"n\">2</span><span class=\"t\">Ralph's Coffee</span></div>"+
        "<div class=\"m-row\"><span class=\"g\">⋮⋮</span><span class=\"n\">3</span><span class=\"t\">Madison Square Park</span></div>"+
        "<div class=\"m-sf\" style=\"top:68px\"></div></div>"+
      "<div class=\"m-rows m-wish\">"+
        "<div class=\"m-row\" style=\"padding-left:6px\"><span class=\"c\" style=\"background:#5E97B5\"></span><span class=\"t\">Top of the Rock</span><span class=\"p\">+</span></div>"+
        "<div class=\"m-row\" style=\"padding-left:6px\"><span class=\"c\" style=\"background:#C98A4B\"></span><span class=\"t\">Joe's Pizza</span><span class=\"p\">+</span></div>"+
        "<div class=\"m-row\" style=\"padding-left:6px\"><span class=\"c\" style=\"background:#8C78AE\"></span><span class=\"t\">The Met</span><span class=\"p\">+</span></div></div>"+
    "</div>"+
    // Ort-Karte
    "<div class=\"ms ms-card\"><b>Joe's Pizza</b><small>Restaurant · Greenwich Village</small><div class=\"mc-ch\"><span>"+ic("friends", "ii")+" Freunde · 2</span><span>"+ic("globe", "ii")+" Öffentlich</span></div><div class=\"mc-op\">🚇 ÖPNV · Christopher St · 150 m</div>"+
      "<div class=\"mc-t\"><span class=\"mk mc-plan\">"+dmSv(DMI.plus, 20, 2)+"Zur Planung</span><span>"+dmSv(DMI.route, 20, 1.8)+"Route</span><span>"+ic("note")+"Details</span><span>"+dmSv(DMI.more, 20, 1.8)+"Mehr</span></div></div>"+
    dmPhotoHTML()+
    // Chat
    "<div class=\"ms ms-chat\"><div class=\"mh-h\"><span>‹</span><i style=\"background:#E5A100\">A</i><b>@anna</b></div>"+
      "<p class=\"l\">Wie war die Brücke?</p><div class=\"mk mh-card r\"><span class=\"th\"></span><span><b>Brooklyn Bridge</b><small>Foto · Tag 3</small></span></div><p class=\"r\">Unglaublich, schau mal 📸</p><p class=\"l\">Wow! Da will ich auch hin 😍</p>"+
      "<span class=\"mh-in\">Nachricht …</span></div>"+
    // Rückblick
    "<div class=\"ms ms-rc\"><div class=\"rd\"><span>2</span><span class=\"a\">3</span><span>4</span><span>5</span></div><div class=\"rk\">● RÜCKBLICK · NEW YORK</div><div class=\"rb\">Tag 3</div><div class=\"rt\">Samstag, 24. Oktober</div>"+
      "<div class=\"rs\"><span><b>6</b>besuchte Orte</span><span><b>9,4</b>km</span><span><b>12</b>Fotos</span></div><div class=\"rm\"><i></i><i></i><i></i></div><div class=\"rw\">‹ Vortag · wischen · nächster Tag ›</div></div>"+
    // Mitteilungen
    "<div class=\"ms ms-nt\"><div class=\"dh\">Mitteilungen</div><p class=\"mk mn-first\"><i style=\"background:#007AFF\">F</i><span><b>@Ferdinand</b> hat 4 neue Fotos hinzugefügt<small>vor 5 Min.</small></span></p><p><i style=\"background:#E5A100\">A</i><span><b>@anna</b> hat dein Foto kommentiert<small>vor 1 Std.</small></span></p><p><i style=\"background:#5E9970\">✓</i><span>Tag 3 ist abgeschlossen – Rückblick ansehen<small>gestern</small></span></p></div>"+
    // Mitreisende einladen
    "<div class=\"ms ms-sh\"><div class=\"dh\">Mitreisende & Beobachter</div><div class=\"vh\">Einladen als</div><div class=\"mk mx-seg\"><span class=\"a\">Mitreisende</span><span>Beobachter</span></div><div class=\"sx\">Mitreisende planen mit: Stopps, Gemerkt, Tagebuch, Fotos und Kommentare.</div>"+
      "<div class=\"vh\">Personen</div><p><i style=\"background:#007AFF\">F</i><span><b>@Ferdinand</b> (du)<small>Besitzer</small></span></p><p><i style=\"background:#E5A100\">A</i><span><b>@anna</b><small>Mitreisende</small></span></p><p><i style=\"background:#8C78AE\">M</i><span><b>@Mama</b><small>Beobachterin</small></span></p></div>"+
    dmScreensHTML()+
    "<div class=\"m-fing\"></div>";
}
var DM_ARR_L = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.3\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M19 12H5M11 6l-6 6 6 6\"/></svg>";
var DM_ARR_R = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.3\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 12h14M13 6l6 6-6 6\"/></svg>";
// Kapitel der aktuellen Rolle in Reihenfolge: [{c, from, n}]
function dmChapters(){ var out = []; DM_STEPS_NOW().forEach(function(s, i){ var l = out[out.length-1]; if(l && l.c===s.ch) l.n++; else out.push({c:s.ch, from:i, n:1}); }); return out; }
function dmShow(i){
  var el = $("demo"); if(!el) return;
  var L = DM_STEPS_NOW(), prev = dmI;
  dmI = Math.max(0, Math.min(L.length-1, i));
  var st = L[dmI], mock = el.querySelector(".dm-mock"), last = dmI===L.length-1;
  mock.classList.toggle("focus", !!st.on && !st.s);
  mock.setAttribute("data-r", dmRole); mock.setAttribute("data-s", st.s || "");
  mock.setAttribute("data-v", st.v || "plan"); mock.setAttribute("data-a", st.a || ""); mock.setAttribute("data-f", st.f ? (st.fm || "tap") : "");
  mock.classList.toggle("obsnote", !!st.obsNote);
  mock.querySelectorAll(".ms[data-sc]").forEach(function(m){ m.classList.toggle("cur", m.getAttribute("data-sc")===st.s); });
  if(st.f){ mock.style.setProperty("--fx", st.f[0]+"px"); mock.style.setProperty("--fy", st.f[1]+"px"); }
  mock.querySelectorAll(".mk, .ring, .on").forEach(function(m){ m.classList.remove("on", "ring"); });
  if(st.on) mock.querySelectorAll(st.on).forEach(function(m){ m.classList.add("on"); });
  if(st.ring) mock.querySelectorAll(st.ring).forEach(function(m){ m.classList.add("ring"); });
  mock.querySelector(".m-bubble").classList.toggle("show", !!st.b);
  var tp = mock.querySelector(".tp"), tw = mock.querySelector(".tw"); tp.classList.toggle("a", st.v!=="wish"); tw.classList.toggle("a", st.v==="wish");
  // Mini-Handy gleitet in Blätterrichtung herein
  var stg = el.querySelector(".dm-stage"); stg.classList.remove("in-l", "in-r"); void stg.offsetWidth; if(prev!==dmI) stg.classList.add(dmI > prev ? "in-r" : "in-l");
  var chs = dmChapters(), ci = chs.map(function(c){ return c.c; }).indexOf(st.ch), C = chs[ci];
  var tx = el.querySelector(".dm-txt"); tx.innerHTML = "<span class=\"dm-ey\">"+esc(DM_CH[st.ch]||"")+(C && C.n > 1 ? " · "+(dmI - C.from + 1)+" von "+C.n : "")+"</span><h3 id=\"dmT\">"+esc(st.t)+"</h3><p>"+esc(st.p)+"</p>"+
    (st.real ? "<button type=\"button\" class=\"dm-real\" data-dm=\"real\">"+ic("eye", "ii")+"In der App zeigen</button>" : "")+"<p class=\"dm-miss\" hidden></p>";
  tx.classList.remove("fade"); void tx.offsetWidth; tx.classList.add("fade");
  el.querySelector(".dm-cnt").textContent = (dmI+1)+" / "+L.length;
  el.querySelector(".dm-dots").innerHTML = chs.map(function(c, k){ var f = k < ci ? 1 : k > ci ? 0 : (dmI - c.from + 1)/c.n;
    return "<button type=\"button\" data-dm=\"ch\" data-i=\""+c.from+"\" class=\""+(k===ci ? "on" : "")+"\" style=\"flex-grow:"+c.n+"\" aria-label=\"Kapitel "+esc(DM_CH[c.c]||"")+"\"><i style=\"transform:scaleX("+f+")\"></i></button>"; }).join("");
  el.querySelectorAll(".dm-role button").forEach(function(b){ b.setAttribute("aria-selected", b.getAttribute("data-r")===dmRole); });
  el.querySelector(".dm-prev").disabled = dmI===0;
  var nx = el.querySelector(".dm-next");
  nx.classList.toggle("go", last);
  nx.innerHTML = last ? "Los geht’s" : DM_ARR_R;
  nx.setAttribute("aria-label", last ? "Einführung beenden" : "Weiter");
  el.querySelector(".dm-skip").style.visibility = last ? "hidden" : "";
}
function closeDemo(){ dmSpotOff(true); var el = $("demo"); if(el) el.remove(); document.removeEventListener("keydown", dmKey, true); }
function dmKey(e){
  if(!$("demo")) return;
  if($("dmSpot")){ if(e.key==="Escape" || e.key==="Enter"){ e.preventDefault(); e.stopPropagation(); dmBack(); } return; }
  if(e.key==="ArrowRight"){ e.preventDefault(); e.stopPropagation(); if(dmI < DM_STEPS_NOW().length-1) dmShow(dmI+1); }
  else if(e.key==="ArrowLeft"){ e.preventDefault(); e.stopPropagation(); dmShow(dmI-1); }
  else if(e.key==="Escape"){ e.preventDefault(); e.stopPropagation(); closeDemo(); }
}
/* „In der App zeigen“: Demo ausblenden, die passende Ansicht öffnen und das echte Bedienelement hervorheben.
   Ein Tipp bringt zurück zur Demo an dieselbe Stelle; die vorherige Ansicht wird wiederhergestellt. Daten werden nicht verändert. */
var dmPrev = null;
function dmPages(){ closeChPage(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); closeGsPage(); closeMenus(); }
function dmSheetUp(){ if(!desktop.matches && (sheetState==="min" || sheetState==="peek")) setSheet("mid"); }
var DM_VIEW = {
  map: function(){ dmPages(); },
  day: function(){ dmPages(); if(tab!=="day"){ tab = "day"; renderSheet(); } dmSheetUp(); },
  wish: function(){ dmPages(); if(tab!=="wish"){ tab = "wish"; renderSheet(); } dmSheetUp(); },
  stay: function(){ dmPages(); plOpen("stay"); scheduleOverlay(); },
  trip: function(){ dmPages(); if(!tdraft && tab!=="trip"){ tab = "trip"; renderSheet(); } dmSheetUp(); },
  tripset: function(){ dmPages(); plOpen("set"); },
  tripmenu: function(){ dmPages(); if(k2()) dmSheetUp(); $("tripMenu").hidden = false; $("tripBtn").setAttribute("aria-expanded", true); placeFloating(); },
  layers: function(){ dmPages(); if($("layers").hidden) $("layersBtn").click(); var g = $("lTrGrp"); if(g && g.hidden && $("lTrBtn")){ $("lTrBtn").click(); dmPrev.lgrp = true; } },
  photo: function(){ dmPages(); var ph = T().photos || {}, pid = Object.keys(ph).filter(function(k){ return P(k) && (ph[k]||[]).length; })[0]; if(pid) openJPop(pid, dayOf(pid), ph[pid][0]); },
  disc: function(){ openDcPage(); },
  friends: function(){ closeMenus(); accView = "friends"; unameMsg = ""; frTab = "fol"; frMain = "fol"; frFilt = ""; openSettings(); },
  prof: function(){ openProfile(); }
};
var K2DM = {"#rail":["#kvTop .kv-day", "min"], "#body .dkbs [data-act=recap]":["#kvTop .kv-day", "min"], "#body li.wi":["#body li.wi", "up"], "#tripBtn":["#kvTrip", "min"], "#srchBtn":["#kvSrch", "min"], "#camBtn":["#k2add", "min"], "#aiBtn":["#k2ai", "min"]}; // Kartenansicht V1: Reise/Tag oben, Suche unten
function dmGo(i){
  var st = DM_STEPS_NOW()[i], dm = $("demo"); if(!st || !st.real || !dm) return null;
  dmPrev = {i:i, prof:profOpen, dc:dcPage, ls:lsPage, ch:chPage, gs:gsPage, nt:ntPage, tab:tab, sheet:sheetState, lay:!$("layers").hidden, acc:!$("acctPop").hidden};
  dm.hidden = true;
  (DM_VIEW[st.real.v] || DM_VIEW.map)();
  var sel = st.real.el, km = k2() && K2DM[sel]; if(km){ sel = km[0]; if(km[1]==="up") dmSheetUp(); else if(km[1]==="min") setSheet("min"); } // Aufbau 2E: Bedienelemente sitzen woanders
  var t = document.querySelector(sel), lyA = t && t.closest && t.closest("#layers,#tripMenu,.bupop > .ag-card,.pop > .pop-card,.sh-card"); if(lyA && lyA.getAnimations) lyA.getAnimations().forEach(function(a){ try { a.finish(); } catch(e){} }); // Bereich von unten: Endlage messen, nicht mitten im Einfahren
  var r = t && t.getBoundingClientRect();
  if(t && r.width && r.height){ try { t.scrollIntoView({block:"nearest", inline:"nearest"}); } catch(e){} r = t.getBoundingClientRect(); }
  // Bereich von unten halb offen: sein Scrollbereich reicht unter den Bildschirmrand, „nearest“ scrollt dann nicht – selbst nachschieben
  if(t && r.height && r.bottom > innerHeight - 8){ var sc = t.parentElement; while(sc && sc!==document.body && !(sc.scrollHeight > sc.clientHeight + 2 && /auto|scroll/.test(getComputedStyle(sc).overflowY))) sc = sc.parentElement; if(sc && sc!==document.body){ sc.scrollTop += r.bottom - innerHeight + 60; r = t.getBoundingClientRect(); } }
  if(!t || !r.width || !r.height){ dmBack(); var m = dm.querySelector(".dm-miss"); if(m){ m.hidden = false; m.textContent = "Das erscheint in deiner App, sobald du eine Reise mit Orten und Fotos hast."; } return null; }
  var sp = document.createElement("div"); sp.id = "dmSpot"; sp.className = "dm-spot"; sp.setAttribute("role", "dialog"); sp.setAttribute("aria-label", st.t);
  var pad = 6, x = Math.max(4, r.left - pad), y = Math.max(4, r.top - pad), w = Math.min(innerWidth - 8, r.width + pad*2), h = Math.min(innerHeight - 8, r.height + pad*2), below = y + h + 130 < innerHeight, inside = !below && y < 130;
  sp.innerHTML = "<div class=\"dm-hole\" style=\"left:"+x+"px;top:"+y+"px;width:"+w+"px;height:"+h+"px\"></div>"+
    "<div class=\"dm-tip "+(below ? "b" : "a")+"\" style=\""+(below ? "top:"+(y + h + 12) : "bottom:"+(inside ? 28 : innerHeight - y + 12))+"px\"><b>"+esc(st.t)+"</b><small>Hier findest du es in der App.</small><button type=\"button\" data-dm=\"back\">Zurück zur Demo</button></div>";
  ["pointerdown", "touchstart", "mousedown", "touchend"].forEach(function(k){ sp.addEventListener(k, function(e){ e.stopPropagation(); }, {passive:true}); });
  sp.addEventListener("click", function(e){ e.stopPropagation(); e.preventDefault(); dmBack(); });
  document.body.appendChild(sp);
  return t;
}
function dmSpotOff(){ var s = $("dmSpot"); if(s) s.remove(); }
function dmBack(){
  dmSpotOff(); var p = dmPrev; dmPrev = null;
  if(p){
    if(jp) closeJPop();
    if(!p.acc && !$("acctPop").hidden) closeSettings();
    if(p.lgrp && $("lTrGrp") && !$("lTrGrp").hidden) $("lTrBtn").click();
    if(!p.lay && !$("layers").hidden) $("layersBtn").click();
    dmPages();
    if(tab!==p.tab){ tab = p.tab; renderSheet(); }
    if(sheetState!==p.sheet && !desktop.matches) setSheet(p.sheet);
    if(p.prof) openProfile(); else if(p.dc) openDcPage(); else if(p.ls) openLsPage(); else if(p.ch) openChPage(); else if(p.gs) openGsPage(); else if(p.nt) openNtPage();
  }
  var dm = $("demo"); if(dm){ dm.hidden = false; var b = dm.querySelector(".dm-real"); if(b) b.focus(); }
}
function openDemo(role){
  closeDemo();
  dmRole = role==="obs" || role==="trav" ? role : (acct.user && S && S.trips[S.cur] && isViewerOf(S.cur) ? "obs" : "trav");
  var el = document.createElement("div"); el.id = "demo"; el.className = "dm";
  el.innerHTML = "<div class=\"dm-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"dmT\">"+
    "<div class=\"dm-top\"><span class=\"dm-cnt\"></span><div class=\"dm-role\" role=\"tablist\" aria-label=\"Demo für\"><button type=\"button\" role=\"tab\" data-dm=\"role\" data-r=\"trav\">Reisende</button><button type=\"button\" role=\"tab\" data-dm=\"role\" data-r=\"obs\">Beobachter</button></div><button type=\"button\" class=\"dm-skip\" data-dm=\"close\">Überspringen</button></div>"+
    "<div class=\"dm-stage\"><div class=\"dm-mock\" aria-hidden=\"true\">"+dmMockHTML()+"</div></div>"+
    "<div class=\"dm-txt\" aria-live=\"polite\"></div>"+
    "<div class=\"dm-nav\"><button type=\"button\" class=\"dm-arrow dm-prev\" data-dm=\"prev\" aria-label=\"Zurück\">"+DM_ARR_L+"</button><div class=\"dm-dots dm-prog\"></div><button type=\"button\" class=\"dm-arrow dm-next\" data-dm=\"next\"></button></div></div>";
  // Eingaben bleiben in der Demo und erreichen die App darunter nicht
  ["pointerdown", "touchstart", "mousedown", "touchend"].forEach(function(t){ el.addEventListener(t, function(e){ e.stopPropagation(); }, {passive:true}); });
  var sx = null, sy = null;
  el.addEventListener("touchstart", function(e){ if(e.touches.length===1 && !(e.target.closest && e.target.closest(".dm-role,.dm-prog"))){ sx = e.touches[0].clientX; sy = e.touches[0].clientY; } }, {passive:true});
  el.addEventListener("touchend", function(e){ if(sx===null) return; var t = e.changedTouches[0], dx = t.clientX - sx, dy = t.clientY - sy; sx = null;
    if(Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(dy)*1.5){ if(dx < 0 && dmI < DM_STEPS_NOW().length-1) dmShow(dmI+1); else if(dx > 0) dmShow(dmI-1); } }, {passive:true});
  el.addEventListener("click", function(e){ e.stopPropagation(); var b = e.target.closest("[data-dm]"); if(!b) return; var a = b.getAttribute("data-dm");
    if(a==="close") closeDemo(); else if(a==="prev") dmShow(dmI-1);
    else if(a==="ch") dmShow(+b.getAttribute("data-i"));
    else if(a==="real") dmGo(dmI);
    else if(a==="role"){ var r = b.getAttribute("data-r"); if(r!==dmRole){ dmRole = r; dmI = 0; dmShow(0); } }
    else if(a==="next"){ if(dmI===DM_STEPS_NOW().length-1) closeDemo(); else dmShow(dmI+1); } });
  document.body.appendChild(el);
  document.addEventListener("keydown", dmKey, true);
  dmI = 0; dmShow(0);
}
// Neues Konto (höchstens 7 Tage alt): Demo einmal nach dem ersten Öffnen der App zeigen
function demoMaybe(u){
  if(!u || !u.uid) return;
  var k = "reiseplan-demo-"+u.uid; if(lsGet(k)) return;
  var ct = u.metadata && Date.parse(u.metadata.creationTime);
  if(!ct || Date.now() - ct > 7*864e5) return;
  lsSet(k, "1");
  var n = 0, go = function(){ if(!document.body.classList.contains("gated")) openDemo(); else if(++n < 30) setTimeout(go, 1000); }; setTimeout(go, 1200);
}
/* KI-Assistent: Chatfenster als Vorschau – die KI-Anbindung folgt in einer späteren Version */
var AI_SPARK = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><path d=\"M10 1.5c.4 3.9 2.6 6.1 6.5 6.5-3.9.4-6.1 2.6-6.5 6.5-.4-3.9-2.6-6.1-6.5-6.5 3.9-.4 6.1-2.6 6.5-6.5z\"/><path d=\"M15.5 12.5c.2 1.7 1.1 2.6 2.8 2.8-1.7.2-2.6 1.1-2.8 2.8-.2-1.7-1.1-2.6-2.8-2.8 1.7-.2 2.6-1.1 2.8-2.8z\" opacity=\".75\"/></svg>";
var AI_IC_HIST = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3.2 10a6.8 6.8 0 1 0 2-4.8\"/><path d=\"M3 3.2v3h3\"/><path d=\"M10 6.5V10l2.4 1.6\"/></svg>";
var AI_IC_NEW = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M9 3.5H5.5a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h9a2 2 0 0 0 2-2V11\"/><path d=\"M14.6 2.9a1.6 1.6 0 0 1 2.3 2.3L10.5 11.6 7.5 12.5l.9-3z\"/></svg>";
var AI_IC_BACK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12.5 4 6.5 10l6 6\"/></svg>";
var AI_IC_DEL = ic("del");
var AI_IC_MIC = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"7\" y=\"2.5\" width=\"6\" height=\"10\" rx=\"3\"/><path d=\"M4.5 9.5a5.5 5.5 0 0 0 11 0M10 15v2.5\"/></svg>";
var AI_IC_WAVE = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M3 8.5v3M6.5 5.5v9M10 3v14M13.5 6.5v7M17 8.5v3\"/></svg>";
/* Vorschläge je Lage (A1, Ferdinand 09.12.2026): zu Hause = Freunde/Creator/Reise anlegen, vor der Reise (≤ 14 Tage) = planen, auf Reise = vor Ort.
   Ein Vorschlag bekommt eine feste Musterantwort (als Beispiel gekennzeichnet, erfundene Musterfreunde/-orte), frei getippte Fragen nur „kommt bald“. */
function aiLage(){ var p = null; try { p = typeof stsPick==="function" ? stsPick() : null; } catch(e){} return p && p.mode==="tag" ? "tag" : p && p.mode==="reise" ? "reise" : "welt"; }
function aiEx(intro, items, tail){ return "<p class=\"ai-ex\">Beispiel</p><p>"+intro+"</p><ul>"+items.map(function(x){ return "<li>"+x+"</li>"; }).join("")+"</ul>"+(tail ? "<p>"+tail+"</p>" : "")+
  "<p class=\"ai-na\">So könnte die Antwort aussehen. Der KI-Assistent kommt bald.</p>"; }
var AI_SUGG_L = {
  welt:[
    ["Was haben meine Freunde in Lissabon gemacht?", aiEx("Zwei deiner Freunde waren schon in Lissabon:", ["<b>Hannah</b> (Mai 2025): Pastéis de Belém, Sonnenuntergang am Miradouro da Senhora do Monte – „Must Have“", "<b>Jonas</b> (Okt. 2024): Tram 28 früh morgens, Time Out Market, Ausflug nach Sintra"], "Soll ich dir ihre Lieblingsorte merken?")],
    ["Zeig mir Creator-Tipps für Rom", aiEx("Creators, denen du folgst, empfehlen in Rom:", ["<b>@reiselust.anna</b>: Trastevere am Abend, Supplì bei einem kleinen Imbiss", "<b>@citywalks</b>: Aventin-Schlüsselloch, Gianicolo-Hügel zum Sonnenaufgang"], "Ich kann daraus eine Liste „Rom“ in deinen gemerkten Orten anlegen.")],
    ["Leg mir eine Reise fürs Wochenende an", aiEx("Ein Entwurf für dein Wochenende:", ["<b>Ziel</b>: Kopenhagen, Fr–So", "<b>Tempo</b>: entspannt, 3–4 Orte am Tag", "<b>Start</b>: Nyhavn, Designmuseum, Streetfood auf Reffen"], "Du kannst alles ändern, bevor ich die Reise anlege.")],
    ["Mach aus meinen gemerkten Orten eine Reise", aiEx("Ich frage dich zuerst nach Tagen, Tempo und Anzahl der Orte. Dann schlage ich eine Auswahl vor:", ["<b>12 von 30</b> gemerkten Orten passen zu 3 Tagen", "Begründung je Ort, z. B. „liegt nah am Hotel“, „von Hannah empfohlen“", "Der Rest bleibt in „Gemerkt“"])],
    ["Erstell mir einen Rückblick meiner letzten Reise", aiEx("Aus Fotos und Orten deiner letzten Reise:", ["<b>Highlight</b>: Sonnenuntergang am Strand (14 Fotos)", "<b>Lieblingsort</b>: kleines Café am Markt, 2-mal besucht", "<b>Text-Entwurf</b> für deinen Rückblick zum Bearbeiten"])]],
  reise:[
    ["Schlag mir einen Tagesplan vor", aiEx("Ein Vorschlag für Tag 1:", ["<b>Vormittag</b>: Altstadt zu Fuß, Kaffee am Markt", "<b>Mittag</b>: Platzhalter „Mittagessen“ mit 3 Tipps deiner Freunde", "<b>Abend</b>: Aussichtspunkt zum Sonnenuntergang"], "Du entscheidest, was in den Plan übernommen wird.")],
    ["Füll meine Platzhalter mit Tipps von Freunden", aiEx("Für deine Platzhalter habe ich passende Tipps gefunden:", ["<b>Mittagessen Tag 2</b>: 2 Lokale, von Jonas empfohlen", "<b>Café Tag 3</b>: 1 Café aus Hannahs Reise"])],
    ["Welche gemerkten Orte passen in meine Reise?", aiEx("Von deinen gemerkten Orten liegen <b>8</b> im Reisegebiet:", ["<b>5</b> passen gut zu Tagen, an denen noch Zeit ist", "<b>3</b> liegen weiter weg – lieber fürs nächste Mal"])],
    ["Fass die Tipps zu meiner Ankündigung zusammen", aiEx("Zu deiner Ankündigung kamen 9 Tipps von 5 Freunden:", ["<b>Essen</b>: 4 Tipps, zweimal dasselbe Lokal", "<b>Sehenswertes</b>: 3 Tipps", "<b>Allgemein</b>: „Unbedingt früh los, sonst voll“"])],
    ["Wer von meinen Freunden war schon dort?", aiEx("Drei Freunde waren schon an deinem Ziel:", ["<b>Hannah</b> – 2025, 12 Orte bewertet", "<b>Jonas</b> – 2023, 5 Orte", "<b>Mia</b> – 2022, nur Fotos"], "Soll ich sie um Tipps fragen?")]],
  tag:[
    ["Was steht heute an?", aiEx("Dein Tag heute:", ["<b>10:00</b> Museum (gebucht)", "<b>13:00</b> Mittagessen – Platzhalter, 3 Tipps", "<b>17:30</b> Aussichtspunkt"], "Zwischen den Stopps sind es zusammen etwa 4 km zu Fuß.")],
    ["Was empfehlen Freunde hier in der Nähe?", aiEx("In deiner Nähe haben Freunde bewertet:", ["<b>Kleines Café</b> – Hannah: „Must Have“, 300 m", "<b>Buchladen mit Dachterrasse</b> – Jonas: „Very Good“, 650 m"])],
    ["Wie komme ich zum nächsten Stopp?", aiEx("Zum nächsten Stopp:", ["<b>Zu Fuß</b>: 18 Min.", "<b>ÖPNV</b>: 9 Min., Linie 2, 3 Stationen"])],
    ["Fass den Reisechat zusammen", aiEx("Nur auf deinen Wunsch, aus den letzten 40 Nachrichten:", ["Abendessen: Mehrheit für das Lokal am Hafen", "Treffpunkt morgen 9:30 am Hotel", "Offen: wer bucht die Bootstour?"])],
    ["Cafés in der Nähe, die Freunde mögen", aiEx("Drei Cafés in der Nähe, die Freunde gut bewertet haben:", ["<b>Café am Markt</b> – 2 Freunde, „Must Have“", "<b>Rösterei</b> – Hannah, „Very Good“", "<b>Bäckerei an der Ecke</b> – Jonas, „Nice“"])]]
};
function aiSugg(){ return aiCtx ? aiCtx.sugg : AI_SUGG_L[aiLage()]; }
function aiExFor(t){ var r = ""; Object.keys(AI_SUGG_L).forEach(function(k){ AI_SUGG_L[k].forEach(function(x){ if(!r && x[0]===t) r = x[1]; }); }); if(!r && aiCtx) aiCtx.sugg.forEach(function(x){ if(!r && x[0]===t) r = x[1]; }); return r; }
var AI_WELC_L = {
  welt:["Bald kenne ich die Reisen und Tipps deiner Freunde und der Creators, denen du folgst, und helfe dir, daraus eigene Reisen zu machen:",
    ["<b>Freunde fragen</b> – „Was haben meine Freunde in Lissabon gemacht?“", "<b>Creator-Tipps</b> – „Zeig mir Creator-Tipps für Rom“", "<b>Reisen anlegen</b> – „Leg mir eine Reise fürs Wochenende an“", "<b>Aus Gemerkt planen</b> – ich schlage eine begründete Auswahl vor", "<b>Erinnern</b> – Rückblick und Highlights aus Fotos und Orten"]],
  reise:["Deine nächste Reise steht bald an. Ich helfe dir beim Planen, mit Tipps deiner Freunde:",
    ["<b>Tagesplan</b> – „Schlag mir einen Tagesplan vor“", "<b>Platzhalter füllen</b> – mit Empfehlungen deiner Freunde", "<b>Gemerkt sortieren</b> – was passt in diese Reise?", "<b>Tipps bündeln</b> – aus deiner Ankündigung"]],
  tag:["Du bist unterwegs. Ich helfe dir vor Ort:",
    ["<b>Dein Tag</b> – „Was steht heute an?“", "<b>In der Nähe</b> – was Freunde hier empfehlen", "<b>Wege</b> – zum nächsten Stopp", "<b>Reisechat</b> – Zusammenfassung nur auf Abruf"]]
};
function aiWelcome(){ if(aiCtx) return tvWelcome(aiCtx); var w = AI_WELC_L[aiLage()];
  return "<p>Hallo, ich bin Tavi! "+w[0]+"</p><ul>"+w[1].map(function(x){ return "<li>"+x+"</li>"; }).join("")+"<li><b>Sprechen statt tippen</b> – per Diktat oder Sprachchat</li></ul>"+
    "<p>Ich sehe nur, was du selbst sehen darfst. Ich schlage vor, du entscheidest – meine Texte sind Entwürfe, die du vor dem Speichern bearbeitest.</p>"+
    "<p class=\"ai-na\">In der aktuellen Version bin ich noch nicht verfügbar. Tipp auf einen Vorschlag, um ein Beispiel zu sehen.</p>"; }
var AI_REPLY = "<p>Das kann ich in dieser Version leider noch nicht beantworten. Der KI-Assistent kommt mit einem der nächsten Updates – dann bekommst du hier direkt deine Antwort.</p>";
/* Tavi (A4, Ferdinand 09.12.2026): Figur des KI-Assistenten, überall plastisch; Zustände hört zu / denkt nach / freut sich, sonst ruhig. Bilder icons/tavi*.svg (Quelle Projektdateien ki-figur/quelle/figuren.js) */
var TAVI_IMG = "<img class=\"tavi-ic\" src=\"icons/tavi.png\" alt=\"\" draggable=\"false\">";
var aiFigT = null;
function aiFig(st){ var f = $("aiFig"); if(!f) return; clearTimeout(aiFigT); st = st || "main"; if(f.getAttribute("data-st")!==st){ f.setAttribute("data-st", st); f.src = "icons/tavi-"+st+".png"; }
  if(st==="happy") aiFigT = setTimeout(function(){ aiFig("main"); }, 1800); }
var AI_KEY = "reiseplan-ki-chats";
var aiCtx = null;   // Tavi aus einem Bereich geöffnet (28-tavi-bereiche.js): {k, v, sub, sugg, an}
var aiTimer = null, aiBusy = false, aiView = "chat";
var aiReduced = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;
/* Chats liegen vorerst nur auf diesem Gerät (localStorage); jeder Chat: id, Zeitpunkt, Nachrichten */
var aiChats = (function(){ try { var a = JSON.parse(localStorage.getItem(AI_KEY) || "[]"); return Array.isArray(a) ? a : []; } catch(e){ return []; } })();
var aiCur = aiNewChatObj();
function aiNewChatObj(){ return {id:"c"+Date.now().toString(36)+Math.random().toString(36).slice(2,6), ts:Date.now(), cx:!!aiCtx, msgs:[{who:"bot", html:aiWelcome(), done:false}]}; }
function aiHasUser(c){ return c.msgs.some(function(m){ return m.who==="me"; }); }
function aiTitle(c){ var u = c.msgs.find(function(m){ return m.who==="me"; }); var t = u ? u.text : "Neuer Chat"; return t.length > 46 ? t.slice(0,45)+"…" : t; }
function aiSave(){
  if(aiHasUser(aiCur)){
    aiCur.ts = Date.now();
    aiChats = aiChats.filter(function(c){ return c.id!==aiCur.id; });
    aiChats.unshift({id:aiCur.id, ts:aiCur.ts, msgs:aiCur.msgs.filter(function(m){ return m.who!=="typing"; }).map(function(m){ return m.who==="me" ? {who:"me", text:m.text} : {who:"bot", html:m.html, done:true}; })});
    aiChats = aiChats.slice(0, 50);
  }
  try { localStorage.setItem(AI_KEY, JSON.stringify(aiChats)); } catch(e){}
}
function aiWhen(ts){
  var d = new Date(ts), now = new Date(), y = new Date(now); y.setDate(now.getDate()-1);
  var hm = d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"});
  if(d.toDateString()===now.toDateString()) return "Heute, "+hm;
  if(d.toDateString()===y.toDateString()) return "Gestern, "+hm;
  return d.toLocaleDateString("de-DE", {day:"numeric", month:"short"})+", "+hm;
}
function aiRowHtml(m, i){
  if(m.who==="me") return "<div class=\"ai-row me\"><div class=\"ai-me\">"+esc(m.text)+"</div></div>";
  if(m.who==="typing") return "<div class=\"ai-row\"><span class=\"ai-av sm\">"+TAVI_IMG+"</span><span class=\"ai-typing\" aria-label=\"KI schreibt\"><i></i><i></i><i></i></span></div>";
  return "<div class=\"ai-row\"><span class=\"ai-av sm\">"+TAVI_IMG+"</span><div class=\"ai-bot\" data-i=\""+i+"\">"+(m.done ? m.html : "")+"</div></div>";
}
function aiRenderHead(){
  var h = $("aiHead"); if(!h) return;
  if(aiView==="voice"){ h.innerHTML = "<button type=\"button\" class=\"ai-ib\" data-ai=\"back\" aria-label=\"Zurück zum Chat\">"+AI_IC_BACK+"</button>"+
    "<div class=\"ai-tt\"><b id=\"aiT\">Sprachchat</b><small>Vorschau</small></div>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"close\" aria-label=\"Schließen\">✕</button>"; return; }
  if(aiView==="hist") h.innerHTML = "<button type=\"button\" class=\"ai-ib\" data-ai=\"back\" aria-label=\"Zurück zum Chat\">"+AI_IC_BACK+"</button>"+
    "<div class=\"ai-tt\"><b id=\"aiT\">Verlauf</b><small class=\"plain\">"+(aiChats.length ? aiChats.length+(aiChats.length===1?" Chat":" Chats")+" auf diesem Gerät" : "Noch keine Chats")+"</small></div>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"new\" aria-label=\"Neuer Chat\" title=\"Neuer Chat\">"+AI_IC_NEW+"</button>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"close\" aria-label=\"Schließen\">✕</button>";
  else h.innerHTML = "<span class=\"ai-av ai-fig\"><img id=\"aiFig\" src=\"icons/tavi-main.png\" data-st=\"main\" alt=\"\" draggable=\"false\"></span><div class=\"ai-tt\"><b id=\"aiT\">Tavi</b><small>"+(aiCtx ? "<span class=\"ai-cx\">"+esc(aiCtx.sub)+" · Vorschau</span>" : "KI-Assistent · Vorschau")+"</small></div>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"hist\" aria-label=\"Chat-Verlauf\" title=\"Verlauf\">"+AI_IC_HIST+"</button>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"new\" aria-label=\"Neuer Chat\" title=\"Neuer Chat\">"+AI_IC_NEW+"</button>"+
    "<button type=\"button\" class=\"ai-ib\" data-ai=\"close\" aria-label=\"Schließen\">✕</button>";
}
function aiRender(){
  aiRenderHead();
  var card = document.querySelector(".ai-chat"); if(card){ card.classList.toggle("hist", aiView==="hist"); card.classList.toggle("voice", aiView==="voice"); }
  var log = $("aiLogBox"); if(!log) return;
  if(aiView==="voice"){
    log.innerHTML = "<div class=\"ai-vs\"><div class=\"ai-orb\" aria-hidden=\"true\"><i></i><i></i><i></i></div>"+
      "<b>Sprich einfach mit der KI</b><p>Stell deine Fragen per Stimme – „Was ist das Flatiron Building?“ – und die KI antwortet dir laut, ganz ohne Tippen. Praktisch unterwegs, wenn du die Hände nicht frei hast.</p>"+
      "<p class=\"ai-na\">Der Sprachchat ist in der aktuellen Version noch nicht verfügbar.</p>"+
      "<button type=\"button\" class=\"ai-vend\" data-ai=\"back\">Zurück zum Chat</button></div>";
    return;
  }
  if(aiView==="hist"){
    log.innerHTML = aiChats.length ? "<div class=\"ai-hl\">"+aiChats.map(function(c){
      var cur = c.id===aiCur.id;
      return "<div class=\"ai-hi"+(cur?" cur":"")+"\"><button type=\"button\" class=\"ai-ho\" data-ai=\"open\" data-id=\""+c.id+"\"><b>"+esc(aiTitle(c))+"</b><small>"+aiWhen(c.ts)+(cur ? " · geöffnet" : "")+"</small></button>"+
        "<button type=\"button\" class=\"ai-ib sm\" data-ai=\"del\" data-id=\""+c.id+"\" aria-label=\"Chat löschen\">"+AI_IC_DEL+"</button></div>";
    }).join("")+"</div>" : "<div class=\"ai-empty\"><span class=\"ai-av\">"+TAVI_IMG+"</span><p>Noch keine Chats.<br>Deine Unterhaltungen mit der KI erscheinen hier.</p></div>";
    log.scrollTop = 0; return;
  }
  log.innerHTML = aiCur.msgs.map(aiRowHtml).join("");
  log.scrollTop = log.scrollHeight;
  var i = aiCur.msgs.findIndex(function(m){ return m.who==="bot" && !m.done; });
  if(i >= 0) aiStream(i);
  else if(aiCur.msgs.some(function(m){ return m.who==="typing"; })) aiFig("think");
}
/* Text Wort für Wort aufbauen: HTML in Tags und Wörter zerlegen, schrittweise einsetzen */
function aiStream(i){
  var chat = aiCur, m = chat.msgs[i], box = document.querySelector(".ai-bot[data-i=\""+i+"\"]"), log = $("aiLogBox");
  if(!box) return;
  aiBusy = true; aiSyncSend();
  if(aiReduced){ m.done = true; box.innerHTML = m.html; aiBusy = false; aiSyncSend(); aiSave(); return; }
  var toks = m.html.match(/<[^>]+>|[^<\s]+\s*|\s+/g) || [], n = 0, out = "";
  box.classList.add("streaming"); clearTimeout(aiTimer); if(i > 0) aiFig("think");
  var step = function(){
    if(!document.body.contains(box) || chat!==aiCur){ m.done = true; aiBusy = false; return; }
    var words = 0;
    while(n < toks.length && words < 2){ var t = toks[n++]; out += t; if(t.charAt(0)!=="<" && t.trim()) words++; }
    box.innerHTML = out;
    if(log.scrollHeight - log.scrollTop - log.clientHeight < 80) log.scrollTop = log.scrollHeight;
    if(n < toks.length) aiTimer = setTimeout(step, 28);
    else { m.done = true; box.classList.remove("streaming"); aiBusy = false; aiSyncSend(); aiSave(); aiFig(i > 0 ? "happy" : "main"); }
  };
  step();
}
function aiFinish(){ clearTimeout(aiTimer); aiCur.msgs = aiCur.msgs.filter(function(m){ return m.who!=="typing"; }); if(aiCur.msgs.length && aiCur.msgs[aiCur.msgs.length-1].who==="me") aiCur.msgs.push({who:"bot", html:AI_REPLY, done:true}); aiCur.msgs.forEach(function(m){ if(m.who==="bot") m.done = true; }); aiBusy = false; aiSave(); }
function aiSyncSend(){ var ta = $("aiTa"), sb = $("aiSendBtn"), f = $("aiForm"); if(ta && sb){ sb.disabled = aiBusy || !ta.value.trim(); if(f) f.classList.toggle("has-text", !!ta.value.trim()); } }
/* Diktieren: Spracherkennung des Geräts schreibt das Gesprochene ins Eingabefeld (keine KI nötig) */
var aiRec = null;
function aiDictStop(){ if(aiRec){ try { aiRec.stop(); } catch(e){} } }
function aiDictate(){
  var ta = $("aiTa"), mic = document.querySelector(".ai-mic"); if(!ta || !mic) return;
  if(aiRec){ aiDictStop(); return; }
  var SR = window.SpeechRecognition || window.webkitSpeechRecognition;
  if(!SR){ ta.placeholder = "Diktieren über das 🎤 der Tastatur"; ta.focus(); setTimeout(function(){ if($("aiTa")) $("aiTa").placeholder = "Frag die KI …"; }, 4000); return; }
  var base = ta.value.trim() ? ta.value.trim()+" " : "";
  var rec = new SR(); aiRec = rec;
  rec.lang = "de-DE"; rec.interimResults = true; rec.continuous = false;
  var setOn = function(on){ aiFig(on ? "listen" : "main"); var m = document.querySelector(".ai-mic"); if(m){ m.classList.toggle("on", on); m.setAttribute("aria-pressed", on); } var t = $("aiTa"); if(t) t.placeholder = on ? "Ich höre zu …" : "Frag die KI …"; };
  rec.onresult = function(ev){ var t = $("aiTa"); if(!t) return; var txt = ""; for(var i = 0; i < ev.results.length; i++) txt += ev.results[i][0].transcript; t.value = base + txt; t.dispatchEvent(new Event("input")); };
  rec.onerror = function(ev){ if(ev.error==="not-allowed" || ev.error==="service-not-allowed"){ var t = $("aiTa"); if(t){ t.placeholder = "Mikrofon nicht erlaubt – 🎤 der Tastatur nutzen"; t.focus(); } } };
  rec.onend = function(){ if(aiRec===rec) aiRec = null; setOn(false); var t = $("aiTa"); if(t && t.placeholder==="Ich höre zu …") t.placeholder = "Frag die KI …"; };
  try { rec.start(); setOn(true); } catch(e){ aiRec = null; setOn(false); ta.focus(); }
}
function aiSend(){
  aiDictStop();
  var ta = $("aiTa"); var t = ta.value.trim(); if(!t || aiBusy) return;
  aiBusy = true;
  aiCur.msgs.push({who:"me", text:t}); aiCur.msgs.push({who:"typing"});
  aiSave();
  ta.value = ""; ta.style.height = ""; aiSyncSend();
  aiRender();
  var chat = aiCur; clearTimeout(aiTimer);
  aiTimer = setTimeout(function(){
    if(chat!==aiCur) return;
    aiCur.msgs = aiCur.msgs.filter(function(m){ return m.who!=="typing"; });
    aiCur.msgs.push({who:"bot", html:aiExFor(t) || AI_REPLY, done:false});
    aiRender();
  }, aiReduced ? 0 : 750);
}
function aiAct(a, id){
  if(a==="dictate"){ aiDictate(); return; }
  aiDictStop();
  if(a==="hist"){ aiFinish(); aiView = "hist"; aiRender(); }
  else if(a==="voice"){ aiFinish(); aiView = "voice"; aiRender(); }
  else if(a==="back"){ aiView = "chat"; aiRender(); }
  else if(a==="new"){ aiFinish(); aiView = "chat"; if(aiHasUser(aiCur)) aiCur = aiNewChatObj(); else aiCur.msgs[0].done = false; aiRender(); var ta = $("aiTa"); if(ta) ta.focus(); }
  else if(a==="open"){ var c = aiChats.find(function(x){ return x.id===id; }); if(c){ aiCur = {id:c.id, ts:c.ts, msgs:c.msgs.map(function(m){ return Object.assign({}, m, {done:true}); })}; aiView = "chat"; aiRender(); } }
  else if(a==="del"){ aiChats = aiChats.filter(function(c){ return c.id!==id; }); if(aiCur.id===id) aiCur = aiNewChatObj(); try { localStorage.setItem(AI_KEY, JSON.stringify(aiChats)); } catch(e){} aiRender(); }
}
function openAiChat(ctx){
  ctx = ctx && ctx.k ? ctx : null;   // als Klick-Funktion bekommt sie ein Ereignis statt eines Bereichs
  if(ctx || aiCtx || aiCur.cx){ aiCtx = ctx; aiCur = aiNewChatObj(); }   // aus einem Bereich: eigener Chat mit Kontext; zurück zum allgemeinen Chat ebenso frisch
  var el = $("aiPop"); if(!el){ el = document.createElement("div"); el.id = "aiPop"; el.className = "pop"; document.body.appendChild(el); }
  el.classList.toggle("ai-ctx", !!ctx);
  el.innerHTML = "<div class=\"pop-card ai-chat\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"aiT\">"+
    "<div class=\"ai-top\" id=\"aiHead\"></div>"+
    "<div class=\"ai-log\" id=\"aiLogBox\" aria-live=\"polite\"></div>"+
    "<div class=\"ai-foot\"><div class=\"ai-sugg\">"+aiSugg().map(function(x){ var q = x[0]; return "<button type=\"button\" data-q=\""+esc(q)+"\">"+AI_SPARK+esc(q)+"</button>"; }).join("")+"</div>"+
    "<form class=\"ai-in\" id=\"aiForm\"><textarea id=\"aiTa\" rows=\"1\" placeholder=\"Frag die KI …\" aria-label=\"Nachricht an den KI-Assistenten\" enterkeyhint=\"send\"></textarea>"+
    "<button type=\"button\" class=\"ai-mic\" data-ai=\"dictate\" aria-label=\"Diktieren\" aria-pressed=\"false\" title=\"Diktieren\">"+AI_IC_MIC+"</button>"+
    "<button type=\"button\" class=\"ai-voice\" data-ai=\"voice\" aria-label=\"Sprachchat mit der KI\" title=\"Sprachchat\">"+AI_IC_WAVE+"</button>"+
    "<button type=\"submit\" class=\"ai-send\" id=\"aiSendBtn\" aria-label=\"Senden\" disabled><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.3\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 16V4M5 9l5-5 5 5\"/></svg></button></form></div></div>";
  el.hidden = false; shIn(el.firstElementChild);   // Bereich von unten: fährt einmal mit der Feder ein
  aiView = "chat"; aiBusy = false;
  aiRender();
  var ta = $("aiTa");
  ta.addEventListener("input", function(){ aiSyncSend(); ta.style.height = ""; ta.style.height = Math.min(110, ta.scrollHeight)+"px"; });
  ta.addEventListener("keydown", function(ev){ if(ev.key==="Enter" && !ev.shiftKey){ ev.preventDefault(); aiSend(); } });
  $("aiForm").addEventListener("submit", function(ev){ ev.preventDefault(); aiSend(); });
  var opener = ctx && document.activeElement && document.activeElement.closest ? document.activeElement.closest(".tavi-kn") : null;
  var close = function(){ aiDictStop(); aiFinish(); el.hidden = true; el.innerHTML = ""; el.classList.remove("ai-ctx"); document.removeEventListener("keydown", key, true); var fb = opener && opener.isConnected ? opener : $("aiBtn"); try { fb.focus({preventScroll:true}); } catch(e){} };
  var key = function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); if(aiView!=="chat") aiAct("back"); else close(); } };
  document.addEventListener("keydown", key, true);
  el.onclick = function(ev){ ev.stopPropagation(); var q, b;
    if(ev.target===el) close();
    else if((b = ev.target.closest("[data-ai=tvsheet]"))){ var cx = aiCtx; close(); if(cx) tvSheet(cx.k, cx.v); }
    else if((b = ev.target.closest("[data-ai]"))){ if(b.getAttribute("data-ai")==="close") close(); else aiAct(b.getAttribute("data-ai"), b.getAttribute("data-id")); }
    else if((q = ev.target.closest(".ai-sugg button"))){ ta.value = q.getAttribute("data-q"); aiSyncSend(); ta.focus(); }
  };
}
$("aiBtn").addEventListener("click", openAiChat);
$("ghostBtn").addEventListener("click", function(){ setGhost(!ghostOn()); });
document.addEventListener("click", function(){ if(watchId!==null && !compOn && !compDenied) startCompass(); }, true);
$("lPoi").addEventListener("change", function(){ poiOn = this.checked; lsSet("nyc-l-poi", poiOn?"1":"0"); applyPoi(); if(poiOn && map && map.getZoom() < 14.5) map.easeTo({zoom:14.5, duration: reduceMotion?0:500}); });
function drawMe(){
  if(!me) return "";
  var md = meDisp(), q = pt(md), r = Math.max(8, me.acc / V.m), s = "";   // während der Navigation: geglätteter Standort (meDisp), nie die rohe Ortung
  if(r > 9) s += "<circle cx=\""+f1(q[0])+"\" cy=\""+f1(q[1])+"\" r=\""+f1(Math.min(r, 400))+"\" fill=\"rgba(0,122,255,.12)\" stroke=\"rgba(0,122,255,.35)\" stroke-width=\"1\"/>";
  if(trail.length > 1){ var td = trail.concat([md]).map(function(t, j){ var z = pt(t); return (j?"L":"M")+f1(z[0])+" "+f1(z[1]); }).join(""); s = "<path d=\""+td+"\" stroke=\"#007AFF\" stroke-width=\"4\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".35\"/>" + s; }
  var pk = NAV ? navPuck(q) : ""; if(pk) return s + pk;   // Navigation: Pfeil im Kreis statt Punkt mit Fächer
  var hdg = meHeading();
  if(hdg!=null){ var rot = hdg + map.getBearing()*-1; s += "<g transform=\"translate("+f1(q[0])+" "+f1(q[1])+") rotate("+f1(rot)+")\"><path d=\"M0 0 L-17 -40 A44 44 0 0 1 17 -40 Z\" fill=\"url(#hdgGrad)\"/></g>"; }
  s += "<circle class=\"pulse\" cx=\""+f1(q[0])+"\" cy=\""+f1(q[1])+"\" r=\"9\" fill=\"#007AFF\" opacity=\".35\"/>";
  s += "<circle cx=\""+f1(q[0])+"\" cy=\""+f1(q[1])+"\" r=\"7.5\" fill=\"#007AFF\" stroke=\"#fff\" stroke-width=\"2.5\"/>";
  return s;
}

