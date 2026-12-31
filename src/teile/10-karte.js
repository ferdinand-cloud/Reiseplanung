/* ---------- Tage der Reise ---------- */
var DAYCACHE = null;
function days(){
  if(DAYCACHE) return DAYCACHE;
  var t = T(), out = [], k = t.start, i = 0;
  if(!parseD(t.start) || !parseD(t.end)) return (DAYCACHE = []);
  while(k <= t.end && i < 60){
    var d = parseD(k), last = k===t.end, first = i===0;
    var hint = [];
    var fd = flOn(k);
    fd.forEach(function(f){ if(f.ad===k && f.dd!==k) hint.push("Landung "+f.b.c+(f.at ? " "+f.at : "")); else if(f.dd===k) hint.push("Flug "+f.a.c+" → "+f.b.c+(f.dt ? " "+f.dt : "")); });
    if(first && t.arr && !fd.some(function(f){ return f.ad===k; })) hint.push("Ankunft "+t.arr);
    if(last && t.dep && !fd.some(function(f){ return f.dd===k; })) hint.push("Abreise "+t.dep);
    out.push({key:k, i:i, n:i+1, wd:WD[d.getUTCDay()], lbl:WD[d.getUTCDay()]+" "+shortD(k), title:WDL[d.getUTCDay()]+", "+d.getUTCDate()+". "+MON[d.getUTCMonth()], hint:hint.join(" · "), hotel:hotelFor(k), hotelS:hotelStart(k), ort:ortFor(k)});
    k = addD(k,1); i++;
  }
  return (DAYCACHE = out);
}
function dirty(){ DAYCACHE = null; }
function hotelFor(k){
  var hs = T().hotels.filter(hasLoc);
  return hs.filter(function(h){ return h.from<=k && k<h.to; })[0] || hs.filter(function(h){ return h.to===k; })[0] || hs.filter(function(h){ return h.from<=k && k<=h.to; })[0] || null;
}
/* Hotel als Start und Ende des Tages: Vorlage. Wird es verschoben, stehen Start und Ende als normale Hotel-Stopps im Plan (T().hfree[Tag]) */
/* Wechseltag: Start im Hotel der Vornacht (Check-out), Ende im Hotel der neuen Nacht (Check-in) */
function nightHotel(k){ return T().hotels.filter(hasLoc).filter(function(h){ return h.from<=k && k<h.to; })[0] || null; }
function hotelStart(k){ var d = parseD(k); if(!d) return null; var pk = new Date(d.getTime() - 864e5).toISOString().slice(0, 10); return pk >= T().start ? nightHotel(pk) : null; }
function hFree(k){ var f = T().hfree; return !!(f && f[k]); }
function hRim(k){ var D = typeof k==="object" ? k : dayByKey(k); return D && D.hotel && !hFree(D.key) ? D.hotel : null; }
/* Anreisetag (keine Unterkunft in der Vornacht, Ferdinand 11.12.2026): Der Tag startet NICHT im Hotel, sondern am Ankunftsflughafen
   (Landung an diesem Tag) oder beim ersten Ziel. „Im Hotel starten“ (Tag-Menü ⋯) setzt T().hsIn[Tag]=1. */
function arrDay(D){ return !!(D && D.hotel && !D.hotelS); }
function hsIn(k){ var f = T().hsIn; return !!(f && f[k]); }
var APTS = {};
function aptStart(D){
  var f = flOn(D.key).filter(function(x){ return x.ad===D.key && x.b && hasLoc(x.b); }).pop(); if(!f) return null;
  var b = f.b, key = f.id+"|"+b.la+"|"+b.lo, q = APTS[key];
  return q || (APTS[key] = {id:"apt:"+f.id, k:"apt", c:"airport", n:b.n || b.c || "Flughafen", la:+b.la, lo:+b.lo});
}
function hRimS(k){ var D = typeof k==="object" ? k : dayByKey(k); if(!D || hFree(D.key)) return null; return hStartOf(D) || (arrDay(D) ? aptStart(D) : null); }
function hStartOf(D){ return D ? D.hotelS || (arrDay(D) && !hsIn(D.key) ? null : D.hotel) || null : null; }
function isHStop(id){ var p = P(id); return !!(p && p.k==="hotel"); }
function ortFor(k){
  var os = T().orte.filter(hasLoc);
  return os.filter(function(o){ return (!o.from || o.from<=k) && (!o.to || k<=o.to); })[0] || os[0] || null;
}
/* mehrere Ziele (Roadtrip): Ziele mit Zeitraum; Wechseltag gehört zu beiden („New York → Boston“) */
function zMulti(t){ t = t || T(); return !!t && (t.orte||[]).filter(function(o){ return o && o.from; }).length > 1; }
function ortsOn(k, t){ t = t || T(); return (t.orte||[]).filter(function(o){ return o && o.from && o.from <= k && (!o.to || k <= o.to); }).sort(function(a, b){ return a.from.localeCompare(b.from); }); }
function ortLbl(k){ return zMulti() ? ortsOn(k).map(function(o){ return o.n; }).join(" → ") : ""; }
function dayByKey(k){ var ds = days(); for(var i=0;i<ds.length;i++) if(ds[i].key===k) return ds[i]; return null; }
/* Designsprache „Helles Glas, Pastell-Tage“ (07.12.2026): 7 Pastell-Tagesfarben, ab Tag 8 wiederholen; --c10 = kein Tag (grau) */
function dayColor(k){ var d = typeof k==="object" ? k : dayByKey(k); return d ? "var(--c"+((d.i%7)+1)+")" : "var(--c10)"; }
function yel(k){ return ""; } /* Pastell-Tage: Zahl immer weiß, keine dunkle Schrift auf Gelb mehr */
function ord(k){ var t = T(); if(!t.order[k]) t.order[k] = []; return t.order[k]; }
function dayOf(id){ var ds = days(); for(var i=0;i<ds.length;i++){ if((T().order[ds[i].key]||[]).indexOf(id)>-1) return ds[i].key; } return ""; }
/* Anzeigename einer Liste: die Hauptliste heißt in den Daten weiter „Wunschliste“, angezeigt wird „Gemerkt“ (Ferdinand 08.12.2026) */
function lstNm(l){ return l && l.id==="l_main" && l.name==="Wunschliste" ? "Gemerkt" : (l && l.name) || ""; }
function listName(id){ var ls = T().lists; for(var i=0;i<ls.length;i++){ if(ls[i].id===id) return lstNm(ls[i]); } return "Ohne Liste"; }
function timeOf(id){ return T().times[id] || ""; }
function P(id){ return T().places[id]; }
function wishes0(){ var t = T(); return Object.keys(t.places).filter(function(id){ return !t.places[id].of && !t.places[id].park && t.places[id].k!=="slot" && !dayOf(id); }).map(function(id){ return t.places[id]; }); }
// Unterkünfte stehen nicht in der Wunschliste, sondern im eigenen Reiter
function wishes(){ return wishes0().filter(function(p){ return p.c!=="hotel"; }); }
// Karte: im Reiter Unterkünfte die Kandidaten zeigen
function mapWishes(){ return stayView() ? (layers.wish ? wishes() : []).concat(stayCands()) : wishes(); }
function wishOn(){ return layers.wish || wishView() || stayView(); }
/* Zurückgestellte Wünsche: nicht gelöscht, aber aus Wunschliste, Karte und Vorschlägen heraus; lassen sich ein- und ausblenden */
function parkedWishes(){ var t = T(); return Object.keys(t.places).filter(function(id){ return !t.places[id].of && t.places[id].park && t.places[id].k!=="slot" && !dayOf(id); }).map(function(id){ return t.places[id]; }); }
var wParkedOpen = lsGet("rp-wpark")==="1";
function setPark(id, on){
  var p = T().places[id]; if(!p || isRO()) return;
  undoSnap = snapshot();
  if(on){ p.park = 1; if(sel===id) sel = null; } else delete p.park;
  save(); toast(on ? "„"+p.n+"“ zurückgestellt" : "„"+p.n+"“ ist wieder gemerkt", true); renderAll();
}
/* Mehrfach besuchen: weitere Besuche sind Kopien mit Verweis „of“ auf den Ursprungsort */
function rootOf(id){ var p = P(id); return p && p.of && P(p.of) ? p.of : id; }
function visitsOf(id){ var r = rootOf(id), t = T(), out = []; days().forEach(function(d){ (t.order[d.key]||[]).forEach(function(x){ if(x===r || (t.places[x] && t.places[x].of===r)) out.push({id:x, k:d.key}); }); }); return out; }
function revisit(id, k, at){
  var r = rootOf(id), p = P(r), D = dayByKey(k); if(!p || !D) return;
  if(visitsOf(r).some(function(v){ return v.k===k; })){ toast(p.n+" ist am "+D.lbl+" schon eingeplant", false); return; }
  if(!dayOf(r)){ plan(r, k, at); return; }
  undoSnap = snapshot();
  var nid = uid("v"), c = {id:nid, of:r};
  ["n","c","addr","la","lo","note","list","g","web","tel"].forEach(function(f){ if(p[f]!==undefined) c[f] = p[f]; });
  var o = ord(k), idx = at!=null && at >= 0 && at <= o.length ? at : insertIdx(k);
  T().places[nid] = c; o.splice(idx, 0, nid);
  save(); toast(p.n+" zusätzlich am "+D.lbl+" eingeplant (Stopp "+stopNo(nid, k)+")", true);
}

/* Zwischenstopp im Hotel: eigener Stopp mit Verweis auf das Hotel des Tages (wie ein weiterer Besuch, ohne Wunschliste) */
function hotelStop(k, after){
  var D = dayByKey(k), H = D && D.hotel; if(!H || !hasLoc(H)) { toast("Für diesen Tag ist kein Hotel mit Adresse hinterlegt.", false); return; }
  undoSnap = snapshot();
  var nid = uid("v"), o = ord(k), i = after ? o.indexOf(after) : -1;
  T().places[nid] = {id:nid, of:H.id, k:"hotel", n:H.n, c:"hotel", la:H.la, lo:H.lo, addr:H.addr || ""};
  if(i > -1) o.splice(i+1, 0, nid); else o.push(nid);
  save(); toast("Zwischenstopp im Hotel eingeplant"+(i > -1 ? " nach „"+P(after).n+"“" : " – zum Verschieben ziehen"), true);
}

/* ---------- Vorschläge ---------- */
function bestInsert(k, p){
  var o = ord(k), H = hRim(k), HS = hRimS(k), pts = [];
  o.forEach(function(id,i){ var q = P(id); if(hasLoc(q)) pts.push({i:i, q:q}); });
  if(!H && !HS && !pts.length) return {idx:o.length, extra:0};
  var best = {idx:o.length, extra:Infinity};
  for(var j=0; j<=pts.length; j++){
    var prev = j===0 ? HS : pts[j-1].q, next = j===pts.length ? H : pts[j].q;
    var extra = (prev ? tmin(dist(prev,p)) : 0) + (next ? tmin(dist(p,next)) : 0) - (prev && next ? tmin(dist(prev,next)) : 0);
    if(extra < best.extra){ best = {idx: j===pts.length ? o.length : pts[j].i, extra:extra}; }
  }
  best.extra = Math.max(0, Math.round(best.extra));
  return best;
}
/* neue Punkte kommen immer ans Ende des Tagesplans */
function insertIdx(k, p){ var o = ord(k), n = o.length; return hFree(k) && n > 1 && isHStop(o[n-1]) && !T().done[o[n-1]] ? n-1 : n; } // freier Tag: vor das End-Hotel
function dayHasCat(k, c){ return ord(k).some(function(id){ return P(id).c===c; }); }
function suggest(k, n){
  var D = dayByKey(k); if(!D) return [];
  var anchors = ord(k).map(P).filter(hasLoc);
  if(!anchors.length && D.hotel) anchors = [D.hotel];
  if(!anchors.length && D.ort) anchors = [D.ort];
  var out = [];
  wishes().forEach(function(w){
    if(!hasLoc(w)) return;
    var near = null, dmin = Infinity;
    anchors.forEach(function(a){ var d = dist(a,w); if(d<dmin){ dmin=d; near=a; } });
    var score = dmin;
    if(w.c==="essen" && !dayHasCat(k,"essen")) score *= 0.6;
    if(w.c==="bar" && !dayHasCat(k,"bar")) score *= 0.8;
    out.push({w:w, near:near, d:dmin, score:score, ins:bestInsert(k,w)});
  });
  out.sort(function(a,b){ return a.score-b.score; });
  return out.slice(0, n);
}

/* ---------- UI-Zustand ---------- */
var cur = "", tab = "day", activeList = "open", catFilter = {}, sel = null, pick = null;
/* Gesamtansicht „Alle Tage“: Karte zeigt die Stopps und Wege aller Tage (gilt für die Reise, in der sie gewählt wurde) */
var allD = "";
function allOn(){ if(allD && (!S || allD!==S.cur || !days().length)) allD = ""; return !!allD && !zsOn(); }
function mapDays(){ return allOn() ? days().map(function(d){ return d.key; }) : dayByKey(cur) ? [cur] : []; }
function allDc(){ var ds = days(), n = ds.length || 1; return ds.map(function(d, i){ return dayColor(d)+" "+(i*100/n).toFixed(1)+"% "+((i+1)*100/n).toFixed(1)+"%"; }).join(","); }
function catOk(c){ return !Object.keys(catFilter).length || !!catFilter[c]; }
function catAny(){ return Object.keys(catFilter).length > 0; }
function catKeys(){ return Object.keys(catFilter).filter(function(k){ return k!=="_none"; }); }
var sugOpen = lsGet("nyc-sug-open")==="1";
var layers = {sub: lsGet("nyc-l-sub")==="1", bus: lsGet("nyc-l-bus")==="1", ferry: lsGet("nyc-l-ferry")!=="0", wish: lsGet("nyc-l-wish")!=="0", nb: lsGet("nyc-l-nb")==="1", route: lsGet("nyc-l-route")!=="0", bike: lsGet("nyc-l-bike")==="1"};
var nbHi = {}; try { (JSON.parse(lsGet("nyc-nb-hi"))||[]).forEach(function(n){ nbHi[n] = 1; }); } catch(e){}
var nbSel = {}; Object.keys(nbHi).forEach(function(n){ nbSel[n] = 1; });
// Viertel-Filter der Karte in die Wunschliste übernehmen (dort danach frei änderbar)
function nbFromMap(){ nbSel = {}; Object.keys(nbHi).forEach(function(n){ nbSel[n] = 1; }); if(typeof renderSheet==="function" && $("body")) renderSheet(); }
var wishQuery = "";
var draft = {open:false, n:"", c:"essen", list:"", loc:"", note:"", err:""};
var tdraft = null; // Reise-Formular
var newList = {open:false, name:""};
var confirmKey = null, confirmTimer = null;
var undoSnap = null, toastTimer = null;
var sheetState = "peek", PEEK = 172, MIN = 30, sideOpen = true;
(function(){ try { var pr = document.createElement("div"); pr.style.cssText = "position:fixed;bottom:0;height:0;padding-bottom:var(--sab);visibility:hidden"; document.body.appendChild(pr); MIN = 26 + (parseFloat(getComputedStyle(pr).paddingBottom) || 0); pr.remove(); } catch(e){} })();
// Seitenleiste statt Blatt: breite Bildschirme und Telefone im Querformat
var desktop = window.matchMedia("(min-width: 900px), (orientation:landscape) and (max-height:500px)");
document.body.classList.toggle("k2e", !desktop.matches); // Aufbau 2E nur auf dem Telefon hoch (20-karte-aufbau.js)
desktop.addEventListener("change", function(){ document.body.classList.toggle("k2e", !desktop.matches); });
var quer = window.matchMedia("(orientation:landscape) and (max-height:500px)"); // Telefon quer

/* ---------- Karte: MapLibre mit OpenFreeMap-Kacheln (weltweit) ---------- */
var mapEl = $("map"), ov = $("ov");
var W = 0, H = 0, V = {m:8, r:0}, map = null, mapReady = false;
var STYLE_URL = "https://tiles.openfreemap.org/styles/positron";
function llW(x, y){ return {la: LAT0 - y/KM, lo: x/(COS*KM) - 74}; }
/* Globus: weit rausgezoomt ist die Erde rund (wie Apple Karten); MapLibre geht ab etwa Zoom 12 selbst in die flache Karte über.
   Eigene SVG-Punkte auf der Rückseite der Kugel (verdeckt) landen außerhalb des Bildes, damit sie nicht durch die Erde scheinen. */
var GLOBEZ = 12, SPACEZ = 7;
// Klicktests: Software-Grafik ohne GPU braucht für ein Globus-Bild der Weltansicht ~200 ms und bremst alle Tests → dort flach, außer der Globus-Test schaltet ihn ein (GLOBE = true; globeSet())
var GLOBE = !/[?&]rptest\b/.test(location.search);
function globeSet(){
  if(!map) return;
  try { map.setProjection({type: GLOBE ? "globe" : "mercator"}); } catch(e){}
  if(!GLOBE){ $("gl").classList.remove("space"); globeBg(); return; }
  // helles Design: kein heller Atmosphären-Schein, damit der weiche Schatten am Kugelrand sichtbar ist (Ferdinand 08.12.); dunkel wie bisher
  try { map.setSky({"atmosphere-blend": isDark() ? ["interpolate", ["linear"], ["zoom"], 0, 1, 5, 1, 7, 0] : 0}); } catch(e){}
  globeBg();
}
/* Weitestes Rauszoomen (Ferdinand 07.12.): Globus etwa 90 % so breit wie die kürzere Bildseite. Rechnung 512·2^z/π, MapLibre zeichnet die Kugel
   gemessen ~0,89-mal so groß → Faktor 1,02 statt 0,9 (Mindest-Zoom gleicht MapLibre selbst nach Breitengrad aus).
   Hell über Weltraum: liegt unten (Leiste, KI, +) fast nur noch dunkler Hintergrund, wird das Glas deckender (body.mapspace, nur helles Design über CSS). */
function globeMinZ(){ return GLOBE ? Math.max(0, Math.log2(1.02*Math.min(window.innerWidth, window.innerHeight)*Math.PI/512)) : 0; }
var globeMinSet = -1;
function globeBg(){
  if(!map) return;
  var z = map.getZoom(), mz = globeMinZ();
  if(Math.abs(mz - globeMinSet) > .01){ globeMinSet = mz; try { map.setMinZoom(mz); } catch(e){} }
  if(GLOBE) $("gl").classList.toggle("space", z < SPACEZ);
  globePad(z);
  if(GLOBE && z < SPACEZ) globeRand();
  var sp = GLOBE && z < Math.log2(window.innerHeight*Math.PI/512) + .2;
  if(document.body.classList.contains("mapspace")!==sp){ document.body.classList.toggle("mapspace", sp); if(typeof kvTopRender==="function") kvTopRender(); } // Weltansicht: Kapsel „Reise wählen“
}
/* Globus mittig in der FREIEN Fläche (Ferdinand 08.12.2026, IMG_3329): seit die Leiste unten liegt, ist oben nur noch die Statusleiste, unten aber
   Kapsel + Planungsleiste (bzw. der Tagesplan-Bereich). Weit rausgezoomt rückt die Kartenmitte per Kamera-Padding in die Mitte zwischen
   Statusleiste und Oberkante der unteren Bedienelemente; ab Zoom 4 läuft das bis Zoom 7 (SPACEZ) gleitend aus, nah dran bleibt alles wie bisher. */
var globePadV = "", globePadW = false;
function globePad(z, after){
  if(!map) return; var t = 0, b = 0;
  if(GLOBE && typeof nbOn==="function" && nbOn()){
    var k = Math.max(0, Math.min(1, (SPACEZ - z)/(SPACEZ - 4)));
    if(k > 0){ var H = window.innerHeight, dk = document.querySelector(".k2dock"), dr = dk && dk.offsetParent && document.body.classList.contains("sheetmin") ? dk.getBoundingClientRect() : null;
      // Suche (Kartenansicht V1) zählt wie der Bereich: sonst springt die Karte beim Umschalten Suche ⇄ Gemerkt/Plan (Ferdinand 08.12. 23:37)
      // Übergang wie Apple Karten (09.12.): solange Suche/Gemerkt/Plan offen ist, gilt immer die Oberkante „halbhoch“ → kein Versatz beim Hochziehen oder Umschalten
      var kvo = typeof kvWhich==="function" && kv() && kvWhich() ? Math.round(H - sheetMidH()) : 0, sst = !kvo && typeof kvSrchTop==="function" ? kvSrchTop() : 0;
      var bot = Math.min(H - nbLift(), kvo || sst || (dr ? dr.top - 8 - stsLift() : H - sheetVisible())), d = (topEdge() + bot)/2 - H/2;
      if(d < 0) b = Math.round(-2*d*k); else t = Math.round(2*d*k); } }
  // Vergleich mit dem tatsächlichen Versatz der Karte (nicht mit einem gemerkten Wert): eine abgebrochene Fahrt heilt sich so beim nächsten Aufruf selbst.
  var pc = map.getPadding(), same = Math.abs((pc.top||0) - t) < 1 && Math.abs((pc.bottom||0) - b) < 1; globePadV = t+"|"+b;
  if(same) return;
  // map.setPadding ist ein jumpTo und bricht JEDE laufende Kamerafahrt und Fingergeste ab. Zwischen Zoom 4 und 7 ändert sich der Versatz mit jedem Bild →
  // Tipp auf den Reise-Kreis zoomte nicht hinein, Ziehen/Zoomen hing (Fehlerprotokoll 08.12., v864). Deshalb: nur setzen, wenn die Karte ruht,
  // sonst nach dem Ende der Bewegung nachholen – dann als kurze, weiche Fahrt (after = Aufruf aus diesem Nachholen).
  if(map.isMoving()){ if(!globePadW){ globePadW = true; map.once("moveend", function(){ setTimeout(function(){ globePadW = false; if(map) globePad(map.getZoom(), true); }, 0); }); } return; }
  var pad = {top:t, bottom:b, left:0, right:0};
  try { if(after && !reduceMotion) map.easeTo({padding:pad, duration:220, essential:true}); else map.setPadding(pad); } catch(e){}
}

/* Heller Nebel mit Schatten hinter der Kugel (Ferdinand 08.12.): Mitte und Rand der Kugel auf dem Bildschirm als CSS-Werte --gx/--gy/--gr an #gl.
   Rand = letzter sichtbarer Punkt auf dem Großkreis nach Osten (Halbierungssuche über isLocationOccluded), gemessen in Bildschirm-Pixeln. */
var globeRandV = "";
function globeRand(){
  try {
    var C = map.getCenter(), c = map.project(C), R = Math.PI/180, f0 = C.lat*R, lo = 0, hi = 90;
    var at = function(t){ t *= R; var f = Math.asin(Math.sin(f0)*Math.cos(t)); return {lng: C.lng + Math.atan2(Math.sin(t)*Math.cos(f0), Math.cos(t) - Math.sin(f0)*Math.sin(f))/R, lat: f/R}; };
    for(var i = 0; i < 16; i++){ var m = (lo + hi)/2; if(map.transform.isLocationOccluded(at(m))) hi = m; else lo = m; }
    var p = map.project(at(lo)), r = Math.hypot(p.x - c.x, p.y - c.y);
    if(!(r > 20)) return;
    var v = Math.round(c.x)+"|"+Math.round(c.y)+"|"+Math.round(r);
    if(v === globeRandV) return; globeRandV = v;
    var g = $("gl").style; g.setProperty("--gx", Math.round(c.x)+"px"); g.setProperty("--gy", Math.round(c.y)+"px"); g.setProperty("--gr", Math.round(r)+"px");
  } catch(e){}
}
window.addEventListener("resize", function(){ globeBg(); });
function occl(lo, la){ if(!map || map.getZoom() >= GLOBEZ) return false; try { return map.transform.isLocationOccluded(new maplibregl.LngLat(lo, la)); } catch(e){ return false; } }
function prj(lo, la){ if(occl(lo, la)) return [-1e5, -1e5]; var q = map.project([lo, la]); return [q.x, q.y]; }
function toS(x, y){ var l = llW(x, y); return prj(l.lo, l.la); }
function toW(sx, sy){ var l = map.unproject([sx, sy]); return [wx(l.lng), wy(l.lat)]; }
function pt(p){ return prj(+p.lo, +p.la); }
function mppAt(z, lat){ return 78271.517 * Math.cos(lat*Math.PI/180) / Math.pow(2, z); }
function zoomFor(m, lat){ return Math.log(78271.517 * Math.cos(lat*Math.PI/180) / m) / Math.LN2; }
/* ÖPNV-Stil: gemeinsame Farben, Stärken und Zoomstufen für die ÖPNV-Ebene (New York, Linienkarte, Stadtpakete, Transitland) und die Route in der Planansicht.
   Werte nur hier ändern. Stärken als Zoom-Stützstellen [Zoom, Wert, Zoom, Wert …] → ovZ() macht daraus den MapLibre-Ausdruck. */
var OV = {
  col:{mode:{metro:"#C8102E", light:"#2A9D8F", tram:"#D99A00", sbahn:"#3F8A5A", reg:"#7A6A9B", long:"#9A3B3B", train:"#5B6B7A", funi:"#8A5A2B", ferry:"#08809A"},
    bus:"#2F6BC8", ferry:"#08809A", // Busblau wie Apple Karten: hell und dünn, die Bahn bleibt kräftig (= CSS --bus; Ferdinand 01.11.), Fähre fein in Petrolblau: hebt sich vom hellblauen Wasser ab, klar von Bus und U-Bahn (Ferdinand 02.11.); U-Bahn: offizielle Linienfarben aus den Daten
    "case":"#ffffff", caseD:"#0f1720", // heller Rand unter Bahn- und Fährlinien (dunkel im Dunkelmodus)
    grid:"#7d8996", gridD:"#8794a1", stop:"#ffffff", bike:"#0A6CDB",
    // Farbe je Verkehrsmittel für Stationen: Rand des Stationspunkts und Stationssymbol (x = Bahn/Zug und alles Übrige)
    sm:{metro:"#1D5FBF", tram:"#C8102E", light:"#2A9D8F", funi:"#8A5A2B", ferry:"#08809A", bus:"#2F6BC8", x:"#3B4A5A"}},
  z:{mode:{long:7, reg:8, train:8, sbahn:9, metro:9, light:10, ferry:11, tram:12, funi:12}, bus:13.5, busDot:14, busStop:15.5, grid:5, stop:11, stopIcon:14, stopName:12, lineBadge:13.5, busBadge:15, tl:9, tlBus:12},
  // Stärken wie Apple Karten: in der Stadtansicht fein, beim Hineinzoomen kräftiger (bis Zoom 18); Bus immer dünner als Bahn
  w:{rail:{10:{tram:.6, funi:.7, x:.8}, 12:{tram:.9, funi:1, x:1.2}, 14:{tram:1.5, funi:1.6, x:2}, 16:{tram:2.3, funi:2.4, x:3}, 18:{tram:3.4, funi:3.4, x:4.5}}, // Bahnlinien je Verkehrsmittel (x = alle übrigen)
    off:[8,.6, 10,1.2, 12,1.9, 14,3.1, 16,4.5, 18,6.4], // Versatz je Platz = Linienbreite (x) + Lücke (Zoom 12: .7, 14: 1.1, 16: 1.5, 18: 1.9 px): der weiße Rand scheint zwischen den Linien des Bündels durch wie bei Apple Karten (Ferdinand 01.11.)
    bus:[11,.4, 14,.8, 16,1.5, 18,2.4], busNyc:[11,.4, 14,.8, 16,1.5, 18,2.4], tlBus:[12,.4, 14,.8, 16,1.5, 18,2.4], ferry:[10,.5, 13,.8, 16,1.2, 18,1.7], tlFerry:[10,.5, 13,.8, 16,1.2, 18,1.7], grid:[5,.9, 8,1.3, 12,1.5, 16,2.4],
    "case":[10,.5, 12,.7, 14,.9, 16,1.2, 18,1.6], // Randbreite je Seite
    stop:[11,1.8, 13,3, 15,4.2, 17,5.5], busDot:[14,2.1, 15.5,2.9], busDotRim:[14,.8, 15.5,1], stopRim:[11,1, 14,1.6, 17,2.2], stopIcon:[14,.85, 16,1.05], stopX:1.4, stopIconX:1.25}, // Stationspunkt: weiß mit Rand in der Farbe des Verkehrsmittels, wächst mit dem Zoom
  op:{"case":.9, bus:.8, busNyc:.8, ferry:.85, tlFerry:.8, grid:[5,.85, 10,.75, 13,.5], stop:[11,.85, 13,1]},
  // Fähren: durchgezogen und fein, ohne Rand (Ferdinand 02.11.: „nicht dick gestrichelt, sondern fein in einem abgesetzten Blauton zum Wasser“)
  lay:{"line-cap":"round", "line-join":"round"}, // alle ÖPNV-Linien und Routenabschnitte: runde Enden und Ecken
  smooth:{cut:12, it:3}, // Ecken glätten (Chaikin): je Ecke höchstens cut Meter abschneiden, it Durchgänge → Abweichung von der Strecke < cut
  rt:{walk:3.5, foot:3, ride:5.5, car:4.5, bike:5, case:3.5, caseOp:.9, rideOp:.72, // eigene Route: Stärke je Verkehrsmittel (Fußwege im ÖPNV = foot), Rand = Stärke + case
    zf:[11,.7, 14,1, 16,1.15, 18,1.4]} // Faktor je Zoom: Route bleibt immer klar stärker als die ÖPNV-Ebene
};
function ovZ(a){ return ["interpolate",["linear"],["zoom"]].concat(a); }
var STX = ["==", ["coalesce", ["get","x"], 0], 1]; // Umstiegsstation (mehrere Linienfarben bzw. Verkehrsmittel)
function ovZx(a, f){ var b = a.slice(); for(var i = 1; i < b.length; i += 2) b[i] = ["case", STX, +(a[i]*f).toFixed(3), a[i]]; return ovZ(b); } // Zoomreihe, für Umstiegsstationen × f
function ovRtW(add){ var a = OV.rt.zf.slice(); for(var i = 1; i < a.length; i += 2) a[i] = ["*", add ? ["+", ["get","w"], add] : ["get","w"], a[i]]; return ovZ(a); } // Routenstärke × Zoomfaktor
function ovAt(a, z){ if(z <= a[0]) return a[1]; for(var i = 2; i < a.length; i += 2) if(z <= a[i]) return a[i-1] + (a[i+1]-a[i-1])*(z-a[i-2])/(a[i]-a[i-2]); return a[a.length-1]; }
function ovCaseW(w){ var o = w.slice(0, 3); for(var i = 3; i < w.length; i += 2) o.push(w[i], ["+", w[i+1], 2*ovAt(OV.w["case"], w[i])]); return o; } // Breite der Linie + Rand beidseitig
/* heller Rand (Casing) unter einer Linienebene: eigene Ebene „<id>-cs“ direkt darunter, gleiche Quelle/Filter/Versatz. Sichtbarkeit, Filter, Versatz und Breite
   folgen der Linie automatisch (setLayoutProperty/setFilter/setPaintProperty der Karte reichen sie weiter) */
function ovCase(id){
  if(!map.getLayer(id) || map.getLayer(id+"-cs")) return;
  if(!map.__ovcs){ map.__ovcs = 1; var sl = map.setLayoutProperty, sf = map.setFilter, sp = map.setPaintProperty;
    map.setLayoutProperty = function(l, k, v, o){ var r = sl.call(this, l, k, v, o); if(k==="visibility" && this.getLayer(l+"-cs")) sl.call(this, l+"-cs", k, v, o); return r; };
    map.setFilter = function(l, f, o){ var r = sf.call(this, l, f, o); if(this.getLayer(l+"-cs")) sf.call(this, l+"-cs", f, o); return r; };
    map.setPaintProperty = function(l, k, v, o){ var r = sp.call(this, l, k, v, o); if(this.getLayer(l+"-cs")){ if(k==="line-offset") sp.call(this, l+"-cs", k, v, o); else if(k==="line-width") sp.call(this, l+"-cs", k, ovCaseW(v), o); } return r; }; }
  var L = map.getLayer(id), spec = {id:id+"-cs", type:"line", source:L.source, layout:ovLay(map.getLayoutProperty(id, "visibility") || "visible"),
    paint:{"line-color":isDark() ? OV.col.caseD : OV.col["case"], "line-opacity":OV.op["case"], "line-width":ovCaseW(map.getPaintProperty(id, "line-width"))}};
  if(L.sourceLayer) spec["source-layer"] = L.sourceLayer; if(L.minzoom) spec.minzoom = L.minzoom;
  var off = map.getPaintProperty(id, "line-offset"); if(off!==undefined) spec.paint["line-offset"] = off;
  var f = map.getFilter(id); if(f) spec.filter = f;
  map.addLayer(spec, id);
}
/* Ebenen-Reihenfolge (unten → oben): Grundkarte mit Flächen, Straßen, 3D-Gebäuden · ÖPNV-Ränder und -Linien · eigene Route · Straßen- und Ortsnamen · Stationen/Marker.
   Später nachgeladene ÖPNV-Linien kommen deshalb unter die Route (sonst lägen sie darüber) */
function ovBelow(){ return map.getLayer("rt-case") ? "rt-case" : LBLB; }
function ovLay(vis, x){ return Object.assign({visibility:vis}, OV.lay, x || {}); }
/* Ecken glätten (Chaikin mit Höchstschnitt): L = [[lon, lat], …], Anfang und Ende bleiben exakt (Anschlüsse ohne Lücke) */
function ovSmooth(L){
  var K = Math.cos((L[0] ? L[0][1] : 40.7)*Math.PI/180)*111320, M = 110540, cut = OV.smooth.cut;
  for(var n = 0; n < OV.smooth.it; n++, cut /= 2){
    if(L.length < 3) return L;
    var o = [L[0]];
    for(var i = 1; i < L.length-1; i++){ var B = L[i];
      [L[i-1], L[i+1]].forEach(function(A){ var d = Math.hypot((A[0]-B[0])*K, (A[1]-B[1])*M), t = d ? Math.min(.25, cut/d) : 0; o.push([B[0]+(A[0]-B[0])*t, B[1]+(A[1]-B[1])*t]); }); } // Ecke B → zwei Punkte Richtung Vorgänger/Nachfolger
    o.push(L[L.length-1]); L = o;
  }
  return L.map(function(q){ return [+q[0].toFixed(6), +q[1].toFixed(6)]; });
}
/* mehrere Teilstücke einer Linie glätten: Enden, die vorher auf einem anderen Teilstück lagen (Abzweig), danach wieder exakt daraufsetzen */
function ovSmoothAll(Ls){
  var K = Math.cos((Ls[0] && Ls[0][0] ? Ls[0][0][1] : 40.7)*Math.PI/180)*111320, M = 110540;
  function foot(p, A, B){ var ax = A[0]*K, ay = A[1]*M, dx = B[0]*K-ax, dy = B[1]*M-ay, l = dx*dx+dy*dy, t = l ? Math.max(0, Math.min(1, ((p[0]*K-ax)*dx+(p[1]*M-ay)*dy)/l)) : 0; var q = [A[0]+(B[0]-A[0])*t, A[1]+(B[1]-A[1])*t]; return {d:Math.hypot((p[0]-q[0])*K, (p[1]-q[1])*M), q:q}; }
  function near(p, i, set){ var b = {d:1e9}; set.forEach(function(Q, k){ if(k===i) return; for(var m = 1; m < Q.length; m++){ var f = foot(p, Q[m-1], Q[m]); if(f.d < b.d) b = f; } }); return b; }
  var att = Ls.map(function(L, i){ return Ls.length > 1 ? [near(L[0], i, Ls).d < 1, near(L[L.length-1], i, Ls).d < 1] : [false, false]; });
  var S = Ls.map(ovSmooth);
  S.forEach(function(L, i){ if(att[i][0]) L[0] = near(L[0], i, S).q; if(att[i][1]) L[L.length-1] = near(L[L.length-1], i, S).q; });
  return S;
}
var LINECOL = {}; TRANSIT.subway.forEach(function(t){ LINECOL[t.r] = [t.c, t.tc]; });
function decPts(a){ var x=a[0], y=a[1], pts=[[x,y]]; for(var i=2;i<a.length;i+=2){ x+=a[i]; y+=a[i+1]; pts.push([x,y]); } return pts; }
function toLL(pts){ return pts.map(function(q){ var l = llW(q[0], q[1]); return [+l.lo.toFixed(6), +l.la.toFixed(6)]; }); }
var BUSLAB = TRANSIT.bus.map(function(b){
  var best = null;
  b.l.forEach(function(a){ var pts = decPts(a); if(!best || pts.length>best.length) best = pts; });
  var p = best[Math.floor(best.length/2)];
  return [b.r, p[0], p[1]];
});
/* Linien nebeneinander (New York): je Abschnitt die Linien, die dort dieselbe Strecke fahren (parallel, < 14 m) – auch über Farbgruppen hinweg (2/5 Nostrand Av,
   E/F/M/R Queens Blvd, D/N/R 4th Av). Jede Linie wird an den Stellen geteilt, wo sich die Gruppe ändert; Platz o = Rang in der Gruppe (Farbe, dann Name), mittig.
   Shuttles (S) bleiben allein in der Mitte. Abschnitte unter 250 m übernehmen die Gruppe davor (keine Sprünge an Weichen). */
function subShare(F){
  var KX = Math.cos(40.73*Math.PI/180)*111320, KY = 111320, C = 30;
  var colOrd = {}; F.forEach(function(f){ var c = f.properties.c; if(!(c in colOrd) || natCmp(f.properties.k, colOrd[c]) < 0) colOrd[c] = f.properties.k; });
  var COL = new Intl.Collator("de", {numeric:true}), key = function(k, c){ return [colOrd[c], k]; }, cmp = function(a, b){ return COL.compare(a[0], b[0]) || COL.compare(a[1], b[1]); };
  // Verlauf auf höchstens 40 m Punktabstand verdichten (lange Geraden haben sonst zu wenige Punkte für die Prüfung)
  var DL = F.map(function(f){ return f.geometry.coordinates.map(function(L){ var o = [L[0]]; for(var i = 1; i < L.length; i++){ var a = L[i-1], b = L[i], n = Math.ceil(Math.hypot((b[0]-a[0])*KX, (b[1]-a[1])*KY)/40);
    for(var j = 1; j < n; j++) o.push([+(a[0]+(b[0]-a[0])*j/n).toFixed(6), +(a[1]+(b[1]-a[1])*j/n).toFixed(6)]); o.push(b); } return o; }); });
  var P = DL.map(function(Ls){ return Ls.map(function(L){ return L.map(function(q){ return [q[0]*KX, q[1]*KY]; }); }); });
  // Rasterindex der Abschnitte (30-m-Felder, Zahlschlüssel; je Abschnitt: Linie, Start, Richtung, Länge², Teil, Index)
  var GK = function(x, y){ return x*1e6 + y; }, GM0 = new Map();
  P.forEach(function(Ls, fi){ if(F[fi].properties.k==="S") return; Ls.forEach(function(L, li){ for(var i = 1; i < L.length; i++){ var a = L[i-1], b = L[i], sg = [fi, a[0], a[1], b[0]-a[0], b[1]-a[1], 0, li, i]; sg[5] = sg[3]*sg[3] + sg[4]*sg[4]; if(!sg[5]) continue;
    var x0 = Math.floor(Math.min(a[0], b[0])/C), x1 = Math.floor(Math.max(a[0], b[0])/C), y0 = Math.floor(Math.min(a[1], b[1])/C), y1 = Math.floor(Math.max(a[1], b[1])/C);
    for(var x = x0; x <= x1; x++) for(var y = y0; y <= y1; y++){ var gk = GK(x, y), arr = GM0.get(gk); if(!arr) GM0.set(gk, arr = []); arr.push(sg); } } }); });
  var near = function(fi, p, dx, dy){ var hit = {}, gx = Math.floor(p[0]/C), gy = Math.floor(p[1]/C), dl = Math.hypot(dx, dy) || 1;
    for(var x = gx-1; x <= gx+1; x++) for(var y = gy-1; y <= gy+1; y++){ var arr = GM0.get(GK(x, y)); if(!arr) continue;
      for(var q = 0; q < arr.length; q++){ var sg = arr[q]; if(sg[0]===fi || hit[sg[0]]) continue; var ex = sg[3], ey = sg[4], L2 = sg[5];
        if(Math.abs(ex*dx + ey*dy) < .93*Math.sqrt(L2)*dl) continue; // nur gleich laufende Strecken, keine Kreuzungen
        var px = p[0]-sg[1], py = p[1]-sg[2], t = (px*ex + py*ey)/L2; t = t < 0 ? 0 : t > 1 ? 1 : t; var ux = px - t*ex, uy = py - t*ey;
        if(ux*ux + uy*uy < 196) hit[sg[0]] = [sg[6], t < .5 ? sg[7]-1 : sg[7]]; } } // < 14 m (gemeinsame Gleise; Nachbarstraßen wie Broadway/7th Av bleiben getrennt)
    return hit; }; // Linie → nächster Punkt [Teil, Index]
  // Gruppen über Punkt-Verknüpfung: jeder Punkt wird mit dem nächsten Punkt jeder gleich laufenden Nachbarlinie verbunden (Union-Find);
  // alle Punkte einer Verbindung tragen dieselbe Linienmenge – so bekommen Linien an derselben Stelle dieselbe Gruppe und verschiedene Plätze
  var VI = [], par = [], fnd = function(x){ while(par[x]!==x) x = par[x] = par[par[x]]; return x; };
  P.forEach(function(Ls, fi){ VI[fi] = Ls.map(function(L){ return L.map(function(){ par.push(par.length); return par.length - 1; }); }); });
  P.forEach(function(Ls, fi){ if(F[fi].properties.k==="S") return; Ls.forEach(function(L, li){ L.forEach(function(p, i){ var a = L[Math.max(0, i-1)], b = L[Math.min(L.length-1, i+1)], h = near(fi, p, b[0]-a[0], b[1]-a[1]);
    Object.keys(h).forEach(function(j){ par[fnd(VI[j][h[j][0]][h[j][1]])] = fnd(VI[fi][li][i]); }); }); }); });
  var CS = {}; P.forEach(function(Ls, fi){ Ls.forEach(function(L, li){ L.forEach(function(p, i){ var r = fnd(VI[fi][li][i]); (CS[r] = CS[r] || {})[fi] = 1; }); }); });
  var cellOf = function(fi, li, i){ return fnd(VI[fi][li][i]); };
  var out = [], GM = {}; // Plätze je Gruppe (einmal sortiert)
  F.forEach(function(f, fi){ var k = f.properties.k, c = f.properties.c;
    if(k==="S"){ f.geometry.coordinates.forEach(function(L){ out.push({k:k, c:c, L:L, o:L.map(function(){ return 0; })}); }); return; }
    P[fi].forEach(function(L, li){ var LL = DL[fi][li], sets = L.map(function(p, i){ var r = cellOf(fi, li, i), m = GM[r]; if(!m){ var g = Object.keys(CS[r] || {}).map(function(j){ return key(F[j].properties.k, F[j].properties.c); });
          g.sort(cmp); g = g.filter(function(x, j){ return !j || cmp(x, g[j-1]); }); m = GM[r] = {}; g.forEach(function(x, i0){ m[x[1]] = g.length <= 5 ? i0 - (g.length-1)/2 : (i0 % 5) - 2; }); }
        return m[k] === undefined ? 0 : m[k]; });
      // kurze Abschnitte glätten
      var run = [], d = [0]; for(var i = 1; i < L.length; i++) d.push(d[i-1] + Math.hypot(L[i][0]-L[i-1][0], L[i][1]-L[i-1][1]));
      for(var i = 0; i < L.length; ){ var j = i; while(j+1 < L.length && sets[j+1]===sets[i]) j++; run.push([i, j, sets[i]]); i = j+1; }
      for(var r = 0; r < run.length; r++){ var R = run[r], len = d[Math.min(R[1]+1, L.length-1)] - d[R[0]]; if(len < 250 && run.length > 1){ var v = r ? run[r-1][2] : run[r+1][2]; for(var i = R[0]; i <= R[1]; i++) sets[i] = v; R[2] = v; } }
      out.push({k:k, c:c, L:LL, o:sets}); }); });
  return subRamp(out);
}
/* Übergänge zwischen Plätzen: statt eines Sprungs gleitet die Linie über SUBH·2 Meter auf ihren neuen Platz (gleitendes Mittel der Plätze längs der Strecke);
   Zweige setzen an der Stammstrecke auf deren Platz an. Ergebnis: je Teilstück Punkte [lo, la] und Platz o je Punkt */
var SUBH = 40;
function subRamp(parts){
  var KX = Math.cos(40.73*Math.PI/180)*111320, KY = 111320, H = SUBH;
  var res = parts.map(function(q){ var L = q.L, n = L.length, d = [0]; for(var i = 1; i < n; i++) d.push(d[i-1] + Math.hypot((L[i][0]-L[i-1][0])*KX, (L[i][1]-L[i-1][1])*KY));
    var T = d[n-1], val = function(i){ return q.o[Math.min(i, n-2)]; }; // Platz je Abschnitt i → i+1
    // Mittel des Platzes über [x−H, x+H] (an den Enden kürzer)
    var avg = function(x){ var a = Math.max(0, x-H), b = Math.min(T, x+H); if(b <= a) return q.o[0]; var sum = 0, lo = 0, hi = n-2; while(lo < hi){ var md = (lo+hi+1) >> 1; if(d[md] <= a) lo = md; else hi = md-1; } var i = lo;
      for(; i < n-1 && d[i] < b; i++){ var s0 = Math.max(a, d[i]), s1 = Math.min(b, d[i+1]); if(s1 > s0) sum += (s1-s0)*val(i); } return sum/(b-a); };
    var oc = q.o.every(function(v){ return v===q.o[0]; });
    if(oc || n < 2) return {k:q.k, c:q.c, L:L.slice(), o:L.map(function(){ return q.o[0]; })};
    var oL = [L[0]], oo = [avg(0)];
    for(var i = 1; i < n; i++){ var a = oo[oo.length-1], b = avg(d[i]), m = Math.max(1, Math.ceil((d[i]-d[i-1])/10));
      if(Math.abs(b-a) > 1e-6 || Math.abs(avg((d[i-1]+d[i])/2) - b) > 1e-6) for(var j = 1; j < m; j++){ var t = j/m; oL.push([+(L[i-1][0]+(L[i][0]-L[i-1][0])*t).toFixed(6), +(L[i-1][1]+(L[i][1]-L[i-1][1])*t).toFixed(6)]); oo.push(avg(d[i-1]+(d[i]-d[i-1])*t)); }
      oL.push(L[i]); oo.push(b); }
    return {k:q.k, c:q.c, L:oL, o:oo}; });
  // Zweige: ein Ende, das auf einem anderen Teilstück derselben Linie liegt (< 2 m), übernimmt dort dessen Platz und gleitet über 2·H auf den eigenen
  var by = {}; res.forEach(function(q, i){ (by[q.k] = by[q.k] || []).push(i); });
  var at = function(p, j){ var Q = res[j], b = null, bd = 2; for(var m = 1; m < Q.L.length; m++){ var A = Q.L[m-1], B = Q.L[m], ex = (B[0]-A[0])*KX, ey = (B[1]-A[1])*KY, px = (p[0]-A[0])*KX, py = (p[1]-A[1])*KY, L2 = ex*ex+ey*ey, t = L2 ? Math.max(0, Math.min(1, (px*ex+py*ey)/L2)) : 0, dd = Math.hypot(px-t*ex, py-t*ey); if(dd < bd){ bd = dd; b = Q.o[m-1] + (Q.o[m]-Q.o[m-1])*t; } } return b; };
  res.forEach(function(q, i){ if(q.k==="S") return; [0, 1].forEach(function(e){ var n = q.L.length, p = q.L[e ? n-1 : 0], ot = null;
    by[q.k].forEach(function(j){ if(j!==i && ot===null) ot = at(p, j); }); if(ot===null) return;
    var o0 = q.o[e ? n-1 : 0]; if(Math.abs(o0 - ot) < 1e-6) return;
    // vom Ende her (Ende 1: umgedreht) über 2·H Meter angleichen, lange Abschnitte dabei in 10-m-Stücke teilen
    var L = q.L.slice(), O = q.o.slice(); if(e){ L.reverse(); O.reverse(); }
    var nL = [L[0]], nO = [ot], dd = 0;
    for(var s = 1; s < L.length; s++){ var A = L[s-1], B = L[s], sl = Math.hypot((B[0]-A[0])*KX, (B[1]-A[1])*KY), m = dd < 2*H ? Math.max(1, Math.ceil(sl/10)) : 1;
      for(var j = 1; j <= m; j++){ var t = j/m, x = dd + sl*t, ow = O[s-1] + (O[s]-O[s-1])*t; nL.push(j===m ? B : [+(A[0]+(B[0]-A[0])*t).toFixed(6), +(A[1]+(B[1]-A[1])*t).toFixed(6)]); nO.push(x < 2*H ? ot + (ow-ot)*(x/(2*H)) : ow); }
      dd += sl; }
    if(e){ nL.reverse(); nO.reverse(); } q.L = nL; q.o = nO; }); });
  return res;
}
/* Linien nebeneinander als Form: der Versatz (Platz o × Abstand je Zoom) wird in die Linienform gerechnet statt per line-offset der Karte.
   line-offset verschiebt jedes Teilstück für sich – an Platzwechseln entstanden Stufen und an Kachelrändern Knicke (abgeschnittene Enden) */
function subForm(parts, z){
  var lat0 = 40.73, KX = Math.cos(lat0*Math.PI/180)*111320, KY = 111320, mpp = 40075016.686*Math.cos(lat0*Math.PI/180)/(512*Math.pow(2, z)), u = ovAt(OV.w.off, z)*mpp; // Meter je Platz
  return parts.map(function(q){ var L = q.L, n = L.length, out = [];
    for(var i = 0; i < n; i++){ var o = q.o[i]; if(!o){ out.push(L[i]); continue; }
      var A = L[Math.max(0, i-1)], B = L[i], C = L[Math.min(n-1, i+1)], n1 = null, n2 = null;
      if(i > 0){ var dx = (B[0]-A[0])*KX, dy = (B[1]-A[1])*KY, l = Math.hypot(dx, dy); if(l) n1 = [dy/l, -dx/l]; }
      if(i < n-1){ var dx2 = (C[0]-B[0])*KX, dy2 = (C[1]-B[1])*KY, l2 = Math.hypot(dx2, dy2); if(l2) n2 = [dy2/l2, -dx2/l2]; }
      var nn = n1 && n2 ? [n1[0]+n2[0], n1[1]+n2[1]] : (n1 || n2 || [0, 0]), nl = Math.hypot(nn[0], nn[1]) || 1; nn = [nn[0]/nl, nn[1]/nl];
      var sc = n1 && n2 ? 1/Math.max(.5, nn[0]*n1[0] + nn[1]*n1[1]) : 1, m = o*u*sc; // Gehrung: Abstand zur Mitte bleibt auch in Kurven gleich
      out.push([+(B[0] + nn[0]*m/KX).toFixed(6), +(B[1] + nn[1]*m/KY).toFixed(6)]); }
    return {type:"Feature", properties:{k:q.k, c:q.c}, geometry:{type:"LineString", coordinates:out}}; });
}
/* Platz o einer Linie an einem Punkt (nächstes Teilstück, < 40 m), für Tests und Fehlersuche */
function subOAt(k, lo, la){ var KX = Math.cos(40.73*Math.PI/180)*111320, b = null, bd = 40;
  GEO.parts.forEach(function(q){ if(q.k!==k) return; var L = q.L; for(var i = 1; i < L.length; i++){ var a = L[i-1], c = L[i], ex = (c[0]-a[0])*KX, ey = (c[1]-a[1])*111320, px = (lo-a[0])*KX, py = (la-a[1])*111320, L2 = ex*ex + ey*ey, t = L2 ? Math.max(0, Math.min(1, (px*ex + py*ey)/L2)) : 0, d = Math.hypot(px - t*ex, py - t*ey); if(d < bd){ bd = d; b = Math.round((q.o[i-1] + (q.o[i]-q.o[i-1])*t)*100)/100; } } });
  return b; }
var GEO = (function(){
  var sub = {type:"FeatureCollection", features:[]}, bus = {type:"FeatureCollection", features:[]}, nb = {type:"FeatureCollection", features:[]};
  TRANSIT.subway.forEach(function(t){ if(/X$/.test(t.r)) return; sub.features.push({type:"Feature", properties:{k:t.r.replace(/X$/,""), c:t.c}, geometry:{type:"MultiLineString", coordinates:ovSmoothAll(t.l.map(function(a){ return toLL(decPts(a)); }))}}); });
  TRANSIT.bus.forEach(function(b){ bus.features.push({type:"Feature", properties:{k:b.r}, geometry:{type:"MultiLineString", coordinates:ovSmoothAll(b.l.map(function(a){ return toLL(decPts(a)); }))}}); });
  NB.forEach(function(n){ nb.features.push({type:"Feature", properties:{n:n.n}, geometry:{type:"MultiPolygon", coordinates:n.r.map(function(a){ var r = toLL(decPts(a)); r.push(r[0]); return [r]; })}}); });
  // Linien nebeneinander, zuerst nur je Farbe (schnell beim Start); die genaue Aufteilung über Farben hinweg (subShare) folgt nach dem ersten Kartenbild
  // Linien gleicher Farbe fahren auf gemeinsamer Stammstrecke (A/C/E, N/Q/R/W …) → je Farbe eigene Plätze; Shuttles (S) allein
  var byC = {}; sub.features.forEach(function(f){ if(f.properties.k==="S") return; var a = byC[f.properties.c] = byC[f.properties.c] || []; if(a.indexOf(f.properties.k) < 0) a.push(f.properties.k); });
  sub.features.forEach(function(f){ if(f.properties.k==="S"){ f.properties.o = 0; return; } var a = byC[f.properties.c].slice().sort(natCmp), n = a.length, i = a.indexOf(f.properties.k); f.properties.o = n <= 5 ? i - (n-1)/2 : (i % 5) - 2; });
  // Grundlage (Mittellinie + Platz je Punkt), daraus die Form je Zoomstufe (subForm)
  var G = {sub:sub, bus:bus, nb:nb, z:-1, parts:[], shared:false};
  G.parts = sub.features.reduce(function(a, f){ return a.concat(f.geometry.coordinates.map(function(L){ return {k:f.properties.k, c:f.properties.c, L:L, o:L.map(function(){ return f.properties.o; })}; })); }, []);
  G.base = sub.features; G.form = function(z){ z = Math.round(z*4)/4; if(z===G.z) return false; G.z = z; sub.features = subForm(G.parts, z); return true; };
  G.form(13);
  G.share = function(){ if(G.shared) return; G.shared = true; G.parts = subShare(G.base); G.z = -1; G.form(map ? map.getZoom() : 13); var src = map && map.getSource("sub"); if(src) src.setData(sub); };
  // beim Zoomen die Form nachführen (Viertel-Zoomstufen, höchstens alle 120 ms)
  var zt = 0, zp = null; G.zoom = function(){ if(!map) return; var go = function(){ zt = Date.now(); zp = null; if(G.form(map.getZoom())){ var src = map.getSource("sub"); if(src) src.setData(sub); } };
    if(Date.now() - zt > 120) go(); else if(!zp) zp = setTimeout(go, 120); };
  return G;
})();
function token(n){ return getComputedStyle(document.documentElement).getPropertyValue(n).trim(); }
var darkMQ = window.matchMedia("(prefers-color-scheme: dark)");
function isDark(){ var t = document.documentElement.getAttribute("data-theme"); return t ? t==="dark" : darkMQ.matches; }
function darkenStyle(m){ m = m || map;
  m.getStyle().layers.forEach(function(l){
    var id = l.id;
    try {
      if(l.type==="background") m.setPaintProperty(id, "background-color", "#2C2B28");
      else if(l.type==="fill"){
        if(/water/.test(id)) m.setPaintProperty(id, "fill-color", "#1D2426");
        else if(/park|wood|grass|landcover/.test(id)) m.setPaintProperty(id, "fill-color", "#2F3529");
        else if(/building/.test(id)){ m.setPaintProperty(id, "fill-color", "#353430"); m.setPaintProperty(id, "fill-outline-color", "#45433E"); } /* Umriss blieb sonst fast weiß */
        else m.setPaintProperty(id, "fill-color", "#2C2B28");
      }
      else if(l.type==="line"){
        if(/water/.test(id)) m.setPaintProperty(id, "line-color", "#1D2426");
        else if(/boundary|admin/.test(id)) m.setPaintProperty(id, "line-color", "#4A4843");
        else m.setPaintProperty(id, "line-color", /casing/.test(id) ? "#2C2B28" : "#3F3E3A");
      }
      else if(l.type==="symbol"){ m.setPaintProperty(id, "text-color", "#A6A39A"); m.setPaintProperty(id, "text-halo-color", "#2C2B28"); }
    } catch(e){}
  });
}
/* Nebenkarten (Weltkarte im Profil, Karten im Chat, Standort, Rückblick) im Dunkelmodus wie die Hauptkarte abdunkeln (Rundgang 21.12.2026: Weltkarte war hell im dunklen Profil) */
function mapDarkOn(m){ m.on("style.load", function(){ if(isDark()) darkenStyle(m); }); return m; }
/* Farbige Karte im Design Papier: Land cremefarben, Wasser gedämpft graublau, Parks blassgrün (dunkel: warmes Anthrazit), dezente Töne für Strand, Kliniken, Schulen … (ähnlich Apple Karten) */
var colorOn = true; // farbige Karte ist Standard (kein Schalter mehr)
function colorStyle(){
  var dk = isDark(), C = dk
    ? {bg:"#2C2B28", water:"#1D2426", park:"#2F3529", wood:"#2C3327", grass:"#303629", sand:"#3A3629", wet:"#283230", hosp:"#3A2D2B", school:"#37332A", cem:"#2D3329", sport:"#2E3628", ind:"#2E2D2B", com:"#302F2C", bld:"#353430"}
    : {bg:"#EFEDE6", water:"#D5DEDF", park:"#DCE3CF", wood:"#D3DCC5", grass:"#E0E6D4", sand:"#EEE6CC", wet:"#D6E0D8", hosp:"#F0DDD8", school:"#EEE7D3", cem:"#DDE3D3", sport:"#D8E1CB", ind:"#E8E5E1", com:"#EFEAE2", bld:"#E6E3DA"};
  var set = function(id, k, v){ try { if(map.getLayer(id)) map.setPaintProperty(id, k, v); } catch(e){} };
  set("background", "background-color", C.bg);
  set("water", "fill-color", C.water); set("waterway", "line-color", C.water);
  set("park", "fill-color", C.park); set("park", "fill-opacity", 1);
  set("landcover_wood", "fill-color", C.wood); set("landcover_wood", "fill-opacity", 1);
  set("building", "fill-color", C.bld);
  set("landuse_residential", "fill-color", C.bg);
  var src = null, st = map.getStyle(); Object.keys(st.sources).forEach(function(k){ if(!src && st.sources[k].type==="vector") src = k; });
  if(!src || map.getLayer("c-landcover")) return;
  var below = map.getLayer("park") ? "park" : "water";
  map.addLayer({id:"c-landcover", type:"fill", source:src, "source-layer":"landcover", minzoom:9,
    paint:{"fill-color":["match", ["get","class"], "grass", C.grass, "wood", C.wood, "sand", C.sand, "wetland", C.wet, "farmland", C.grass, C.grass]},
    filter:["match", ["get","class"], ["grass","wood","sand","wetland","farmland"], true, false]}, below);
  map.addLayer({id:"c-landuse", type:"fill", source:src, "source-layer":"landuse", minzoom:11,
    paint:{"fill-color":["match", ["get","class"], "hospital", C.hosp, ["school","university","college","kindergarten","library"], C.school, "cemetery", C.cem,
             ["stadium","pitch","playground","track","zoo","theme_park"], C.sport, ["industrial","garages","railway","military"], C.ind, ["commercial","retail"], C.com, C.com]},
    filter:["match", ["get","class"], ["hospital","school","university","college","kindergarten","library","cemetery","stadium","pitch","playground","track","zoo","theme_park","industrial","garages","railway","military","commercial","retail"], true, false]}, below);
}
/* erste Beschriftungsebene der Grundkarte: ÖPNV-Linien liegen darunter, Straßen- und Ortsnamen bleiben lesbar (wie Apple Karten) */
var LBLB;
function addLayers(){
  if(isDark()) darkenStyle();
  if(colorOn) colorStyle();
  SATBASE = Object.keys(map.getStyle().sources);
  var SL = map.getStyle().layers, firstSym = (SL.filter(function(l){ return l.type==="symbol"; })[0] || {}).id;
  // nicht einfach die erste Beschriftung: Positron hat Wasser-Namen schon unter Straßen und Gebäuden (Linien wären verdeckt) –
  // erste Beschriftung nach der letzten Fläche/Linie der Grundkarte
  var lastG = -1; SL.forEach(function(l, i){ if(l.type!=="symbol") lastG = i; }); LBLB = SL[lastG+1] ? SL[lastG+1].id : undefined;
  cbAddLayer(); if(cbNeeded()) setTimeout(function(){ cbLoad(); }, 800);
  map.addSource("nb", {type:"geojson", data:GEO.nb});
  map.addSource("bus", {type:"geojson", data:GEO.bus});
  GEO.form(map.getZoom()); map.addSource("sub", {type:"geojson", data:GEO.sub}); map.once("idle", function(){ setTimeout(GEO.share, 30); }); // genaue Plätze nebeneinander nach dem ersten Bild
  map.on("zoom", GEO.zoom); map.on("zoomend", GEO.zoom); // Versatz steckt in der Form → je Zoomstufe neu
  map.addLayer({id:"nb-fill", type:"fill", source:"nb", paint:{"fill-color":token("--hi-fill")||"rgba(109,40,217,.13)"}, filter:["in", ["get","n"], ["literal", []]]}, firstSym);
  map.addLayer({id:"nb-line", type:"line", source:"nb", paint:{"line-color":token("--nb-line")||"rgba(23,33,44,.28)", "line-width":1.2, "line-dasharray":[4,3]}, layout:{visibility:"none"}}, firstSym);
  map.addLayer({id:"nb-hi", type:"line", source:"nb", paint:{"line-color":token("--hi")||"#6d28d9", "line-width":2.4}, filter:["in", ["get","n"], ["literal", []]]}, firstSym);
  map.addLayer({id:"bus", type:"line", source:"bus", minzoom:BUSZ, paint:{"line-color":token("--bus")||OV.col.bus, "line-width":ovZ(OV.w.busNyc), "line-opacity":OV.op.busNyc}, layout:ovLay("none")}, ovBelow());
  map.addLayer({id:"sub", type:"line", source:"sub", minzoom:MZ.metro, paint:{"line-color":["get","c"], "line-width":lnWidth("metro")}, layout:ovLay("none")}, ovBelow()); ovCase("sub"); // Versatz in der Form (subForm)
  addPoiLayers(); addFerryLayers(); dAddLayers(); dData(); rtAddLayers(); flAddLayers(map, LBLB);
  mapReady = true; globeSet();
  apply3d(true); applyPoi(); applyLayers(); applyLines(); applyNb(); satLbl = {}; satApply(); onMove();
}
/* ---------- Kartenart Satellit: Esri World Imagery als Rasterebene über der Grundkarte, unter allen eigenen Ebenen (ÖPNV, Route, Orte, Fotos) ----------
   Schlüssel (ArcGIS Location Platform, 2 Mio. Kacheln/Monat frei) kommt nicht ins öffentliche Repo: Firebase config/esri, Feld „key“ (nur für Angemeldete lesbar).
   Ohne (gültigen) Schlüssel: öffentlicher Esri-Dienst. Kacheln werden NICHT im Service Worker gespeichert (Esri-Bedingungen). Wahl gemerkt auf dem Gerät. */
/* Ferdinand 07.12.2026: Satellit vorerst AUS (sieht nicht gut aus), Auswahl „Kartenart“ ausgeblendet. Zum Wiedereinschalten SATAUS = false. */
var SATAUS = true;
if(document.body) document.body.classList.toggle("sataus", SATAUS);
var satOn = !SATAUS && lsGet("rp-sat")==="1", SAT = {cfg:lsGet("rp-esricfg") || "", bad:false}, satLbl = {};
var SATATTR = "Powered by Esri · Bilder: Esri, Maxar, Earthstar Geographics, GIS User Community";
function satKey(){ return SAT.bad ? "" : SAT.cfg; }
/* nur mit Schlüssel (ArcGIS Location Platform); der frühere Notweg über server.arcgisonline.com ohne Schlüssel ist nicht durch die Esri-Bedingungen gedeckt (Lizenzprüfung 12.12.2026) → ohne Schlüssel kein Satellit */
function satUrl(){ var k = satKey(); return k ? "https://ibasemaps-api.arcgis.com/arcgis/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}?token="+encodeURIComponent(k) : ""; }
var SATBASE = []; // Quellen der Grundkarte (vor den eigenen Ebenen gemerkt)
function satIsBase(l){ return !!l.source && SATBASE.indexOf(l.source) > -1; }
function satApply(){ var son = satOn && !!satKey();
  var b = document.querySelectorAll("[data-act=mapmode]"); for(var i = 0; i < b.length; i++) b[i].setAttribute("aria-pressed", String((b[i].getAttribute("data-m")==="sat")===satOn));
  document.body.classList.toggle("sat", son); document.body.classList.toggle("sataus", SATAUS); attrSync();
  if(!map || !mapReady) return;
  var st = map.getStyle(), url = satUrl();
  if(map.getSource("sat") && map.getSource("sat").tiles && map.getSource("sat").tiles[0]!==url){ if(map.getLayer("sat")) map.removeLayer("sat"); map.removeSource("sat"); }
  if(son && !map.getLayer("sat")){
    if(!map.getSource("sat")) map.addSource("sat", {type:"raster", tiles:[url], tileSize:256, maxzoom:19, attribution:SATATTR});
    // ganz unten über dem Hintergrund: alle eigenen Ebenen (Bezirke, ÖPNV, Route …) liegen darüber; Flächen/Linien der Grundkarte werden unten ausgeblendet
    var bef = (st.layers.filter(function(l){ return l.type!=="background"; })[0] || {}).id;
    map.addLayer({id:"sat", type:"raster", source:"sat", paint:{"raster-fade-duration":0}}, bef);
  }
  if(map.getLayer("sat")) map.setLayoutProperty("sat", "visibility", son ? "visible" : "none");
  if(map.getLayer("b3d")) map.setLayoutProperty("b3d", "visibility", son ? "none" : "visible"); // graue Klötze passen nicht aufs Luftbild
  st.layers.forEach(function(l){ if(l.type==="fill" && l["source-layer"]==="building") map.setLayoutProperty(l.id, "visibility", b3dOn || son ? "none" : "visible"); });
  // Flächen und Linien der Grundkarte aus (sonst lägen Straßen und Gebäude auf dem Bild); Gebäudeflächen regelt apply3d
  st.layers.forEach(function(l){ if(!satIsBase(l) || l.type==="symbol" || l.id==="b3d" || l["source-layer"]==="building") return;
    if(son){ if(!satLbl["v|"+l.id]){ satLbl["v|"+l.id] = map.getLayoutProperty(l.id, "visibility") || "visible"; map.setLayoutProperty(l.id, "visibility", "none"); } }
    else if(satLbl["v|"+l.id]){ map.setLayoutProperty(l.id, "visibility", satLbl["v|"+l.id]); delete satLbl["v|"+l.id]; } });
  // Straßen- und Ortsnamen der Grundkarte: hell mit dunklem Rand, lesbar auf dem Bild
  st.layers.forEach(function(l){ if(l.type!=="symbol" || !satIsBase(l)) return;
    var P = ["text-color","text-halo-color","text-halo-width"];
    if(son){ if(!satLbl[l.id]){ satLbl[l.id] = P.map(function(k){ return map.getPaintProperty(l.id, k); }); }
      map.setPaintProperty(l.id, "text-color", "#ffffff"); map.setPaintProperty(l.id, "text-halo-color", "rgba(0,0,0,.65)"); map.setPaintProperty(l.id, "text-halo-width", 1.3); }
    else if(satLbl[l.id]){ P.forEach(function(k, i){ map.setPaintProperty(l.id, k, satLbl[l.id][i]); }); delete satLbl[l.id]; } });
}
function satSet(on){ if(SATAUS) on = false; satOn = !!on; lsSet("rp-sat", satOn ? "1" : "0"); satApply(); }
/* abgelehnter Schlüssel (401/403/498/499): zurück zum öffentlichen Dienst */
function satError(e){ if(!e || e.sourceId!=="sat") return; var st = e.error && e.error.status;
  if(satKey() && (st===401 || st===403 || st===498 || st===499)){ SAT.bad = true; satApply(); } }
function satCfgLoad(){
  var db = fbDb; if(!db) return;
  db.collection("config").doc("esri").get().then(function(d){
    var o = d.exists ? d.data() || {} : {}, k = "";
    for(var f in o){ if(/^(esri_?)?(api_?)?key$/i.test(f.trim()) && String(o[f] || "").trim()){ k = String(o[f]).trim(); break; } }
    if(k===SAT.cfg) return;
    SAT.cfg = k; SAT.bad = false; if(k) lsSet("rp-esricfg", k); else { try { localStorage.removeItem("rp-esricfg"); } catch(e){} }
    satApply();
  }, function(){});
}
function onMove(){
  if(!map) return;
  var c = map.getCenter();
  V.m = mppAt(map.getZoom(), c.lat); V.r = -map.getBearing()*Math.PI/180;
  $("compass").querySelector("svg").style.transform = "rotate("+(V.r*180/Math.PI)+"deg)";
  v3dShow(); globeBg(); k2Rot();
  scheduleOverlay();
}
/* ---------- 3D-Gebäude: Höhen aus den OpenFreeMap-Kacheln, Karte mit zwei Fingern kippbar ---------- */
var b3dOn = true; // 3D-Gebäude sind Standard (kein Schalter mehr)
function apply3d(silent){
  if(!map) return;
  var can = b3dOn && !v3dLock; // 3D gesperrt (Schloss am Knopf „3D-Ansicht“): Karte bleibt flach, auch Zwei-Finger-Kippen aus
  map.setMaxPitch(can ? 60 : 0);
  if(can) map.touchPitch.enable(); else map.touchPitch.disable();
  if(!mapReady) return;
  var st = map.getStyle(), src = null;
  Object.keys(st.sources).forEach(function(k){ if(!src && st.sources[k].type==="vector") src = k; });
  // flache Gebäudeflächen ausblenden, solange die 3D-Gebäude sichtbar sind
  st.layers.forEach(function(l){ if(l.type==="fill" && l["source-layer"]==="building") try { map.setLayoutProperty(l.id, "visibility", b3dOn || satOn ? "none" : "visible"); } catch(e){} });
  if(map.getLayer("b3d")) map.removeLayer("b3d");
  if(b3dOn && src){
    // unter die erste Beschriftung, aber immer unter alle eigenen Ebenen (ÖPNV, Route, Bezirke …: eigene Quelle). Im dunklen Stil gibt es
    // keine frühe Beschriftung – dann lag b3d über den Linien und verdeckte Bündel abschnittsweise (Ferdinand 01.11.)
    var firstSym = (st.layers.filter(function(l){ return l.type==="symbol" || (l.source && l.source!==src && l.type!=="raster" && l.id!=="b3d"); })[0] || {}).id;
    var h = ["coalesce", ["get","render_height"], ["get","height"], 6], mh = ["coalesce", ["get","render_min_height"], ["get","min_height"], 0];
    map.addLayer({id:"b3d", type:"fill-extrusion", source:src, "source-layer":"building", minzoom:13.5,
      paint:{"fill-extrusion-color": isDark() ? "#2a3540" : "#dedcd6",
             "fill-extrusion-height":["interpolate",["linear"],["zoom"],13.5,0,15,h],
             "fill-extrusion-base":["interpolate",["linear"],["zoom"],13.5,0,15,mh],
             "fill-extrusion-opacity":.88, "fill-extrusion-vertical-gradient":true}, layout:{visibility: satOn ? "none" : "visible"}}, firstSym);
  }
  if(!silent){
    if(b3dOn && !v3dLock) map.easeTo({pitch:50, zoom:Math.max(map.getZoom(), 15.5), duration: reduceMotion?0:700});
    else map.easeTo({pitch:0, duration: reduceMotion?0:400});
  }
}
/* 3D-Ansicht (wie Apple Karten): Knopf erscheint erst ab Zoom 15, wo die Gebäude Höhe haben; Standard 3D,
   d. h. beim Hineinzoomen kippt die Karte einmal weich. Wahl 2D/3D gemerkt auf dem Gerät. */
var v3d = lsGet("rp-3dv")!=="0", V3DZ = 15, v3dDone = false, v3dT = 0, v3dFingers = 0;
/* 3D-Sperre (Ferdinand 08.12.2026): kleines Schloss am Knopf „3D-Ansicht“ im Karten-Menü. Gesperrt geht die Karte nie in 3D –
   kein Kippen beim Hineinzoomen, keine Zwei-Finger-Neigung, keine 3D-Navigation (MapLibre: maxPitch 0 klemmt jede Kamera-Neigung,
   touchPitch aus). Gemerkt auf dem Gerät wie die übrigen Karten-Einstellungen (rp-3dv, rp-nav-3d). */
var v3dLock = lsGet("rp-3dlock")==="1";
function v3dLockSet(on){
  v3dLock = !!on; lsSet("rp-3dlock", v3dLock ? "1" : "0"); v3dDone = false;
  if(!map) return;
  if(v3dLock){ map.stop(); map.jumpTo({pitch:0}); } // sofort flach, dann klemmen (sonst springt maxPitch mitten in eine Animation)
  apply3d(true); v3dShow();
  if(typeof k2Rot==="function") k2Rot();
  if(NAV && typeof navRender==="function"){ try { navRender(); } catch(e){} }
}
function v3dPlace(){
  var b = $("b3dBtn"), sb = $("srchBtn"); if(!b || b.hidden || !sb) return;
  if(getComputedStyle(b).position!=="absolute"){ b.style.top = b.style.left = ""; return; }
  var r = sb.getBoundingClientRect(), o = (b.offsetParent || document.body).getBoundingClientRect();
  b.style.top = (r.top - o.top)+"px"; b.style.left = (r.left - o.left - 8 - b.offsetWidth)+"px";
}
function v3dShow(){
  var b = $("b3dBtn"); if(!b || !map) return;
  var z = map.getZoom(), p = map.getPitch() > 1, vis = !b.hidden;
  var on = !v3dLock && (p || z >= V3DZ || (vis && z >= V3DZ - .4)); // kleine Hysterese: kein Flackern an der Grenze
  if(on !== vis){ b.hidden = !on; if(on) v3dPlace(); }
  if(b.classList.contains("on") !== p){ b.classList.toggle("on", p); b.textContent = p ? "3D" : "2D"; b.title = p ? "3D" : "2D";
    b.setAttribute("aria-pressed", p); b.setAttribute("aria-label", p ? "3D-Ansicht – tippen für 2D" : "2D-Ansicht – tippen für 3D"); }
}
function v3dMoveEnd(e){
  if(!map || !mapReady || NAV) return;
  var z = map.getZoom(), gesture = !!(e && e.originalEvent);
  if(z < V3DZ - .5) v3dDone = false;
  // Kippen erst nach dem Ereignis: ein easeTo direkt in moveend stört MapLibres Gesten-Verarbeitung (Karte ließ sich danach nicht mehr bewegen)
  clearTimeout(v3dT); v3dT = setTimeout(function(){
    if(!map || NAV || map.isMoving() || v3dFingers) return; // Finger noch auf der Karte: nicht dazwischenfunken (nächstes moveend holt es nach)
    var z2 = map.getZoom();
    if(z2 < 13.5 && map.getPitch() > 1){ map.easeTo({pitch:0, duration: reduceMotion?0:400}); return; } // Gebäude weg → wieder flach
    // nur nach eigener Geste kippen: Sprünge der App zu einem Punkt bleiben, wie sie sind (Punkt bleibt sichtbar)
    if(gesture && v3d && !v3dLock && !v3dDone && z2 >= V3DZ && map.getPitch() < 5){ v3dDone = true; map.easeTo({pitch:50, duration: reduceMotion?0:600}); }
  }, 60);
}
function v3dToggle(){
  if(!map) return;
  if(v3dLock){ toast("3D ist gesperrt – Schloss antippen zum Entsperren", false); return; }
  var to3 = map.getPitch() <= 1; v3d = to3; v3dDone = true; lsSet("rp-3dv", to3 ? "1" : "0");
  var o = {pitch: to3 ? 50 : 0, duration: reduceMotion?0:600}; if(to3) o.zoom = Math.max(map.getZoom(), V3DZ + .3);
  map.easeTo(o);
}
function initMap(){
  var c0 = null; try { c0 = destNow(); } catch(e){} // gleich bei der Reise starten: sonst kurz New-York-Daten (Citi Bike, Bezirke)
  var bv = brwOn() && brwView(); // Stöbern: dort weiter, wo man zuletzt war
  map = new maplibregl.Map({container:"gl", style:STYLE_URL, center:bv ? [bv.lo, bv.la] : c0 ? [c0.lo, c0.la] : [NYC.lo, NYC.la], zoom:bv ? bv.z : 12, attributionControl:false, pitchWithRotate:false, touchPitch:false, dragRotate:true, maxPitch:0, fadeDuration:0});
  map.touchZoomRotate.enableRotation(); fxMapPatch(map);   // Flug nach Entfernung, weiches Kippen (26-effekte.js)
  if(b3dOn && !v3dLock){ map.setMaxPitch(60); map.touchPitch.enable(); } // 3D gesperrt: flach ab dem ersten Bild
  map.on("style.load", addLayers);
  map.on("styleimagemissing", function(e){ if(!poiImg(e.id)) tpImg(e.id); }); // ÖPNV-Plaketten erst zeichnen, wenn die Karte sie braucht
  map.on("move", onMove);
  map.on("idle", ferryRetry); map.on("idle", warmSoon); map.on("idle", function(){ if(DSET.dstAll && lkOn()) dstPush(); });
  map.on("moveend", v3dMoveEnd); map.on("moveend", function(){ stFlip(); });
  map.on("moveend", function(){ if(brwOn()){ var c = map.getCenter(); lsSet("rp-brwv", [c.lat.toFixed(5), c.lng.toFixed(5), map.getZoom().toFixed(2)].join(",")); } });
  // ÖPNV nach Kartenausschnitt: nach kurzer Ruhe die sichtbaren Kacheln laden
  map.on("moveend", function(){ clearTimeout(VT.tm); VT.tm = setTimeout(vtView, VTWAIT); });
  ["touchstart","touchend","touchcancel"].forEach(function(ev){ $("gl").addEventListener(ev, function(e){ v3dFingers = e.touches ? e.touches.length : 0; if(!v3dFingers && ev!=="touchstart") v3dMoveEnd(); }, {passive:true, capture:true}); });
  map.on("click", function(e){ if(Date.now()-lpAt < 900) return; tap(e.point.x, e.point.y); });
  lpInit();
  map.on("error", function(e){ if(!navigator.onLine) setNet(false); tlError(e); satError(e); });
  map.on("sourcedata", function(e){ if((e.sourceId==="tl-r" || e.sourceId==="tl-s") && e.tile) TL.nst = 0; if(e.sourceId==="tl-r" && e.isSourceLoaded) tlSoon(); }); // geladene Kachel: Netzfehler zählen nur hintereinander (Funkloch ≠ blockiert)
  darkMQ.addEventListener && darkMQ.addEventListener("change", function(){ mapReady = false; map.setStyle(STYLE_URL, {diff:false}); }); // ohne diff:false gleicht MapLibre die gleiche Stil-Adresse nur ab: entfernt dabei alle eigenen Ebenen (Punkte, Wege, ÖPNV) und meldet kein style.load → Karte nach Hell/Dunkel-Wechsel leer
}

/* ---------- Allgemeine Suche: Plan, Wunschliste, Punkte auf der Karte, weitere Orte ---------- */
var srch = {q:"", res:[], web:[], busy:false, cat:""}, srchT = null;
/* Kategorien für die Suche: eigene Kategorie, passende OSM-Werte (Karte) und Photon-Filter (Web) */
var SRCAT = {essen:["amenity:restaurant","amenity:fast_food","amenity:food_court"], cafe:["amenity:cafe","shop:bakery","amenity:ice_cream","shop:confectionery"], bar:["amenity:bar","amenity:pub","amenity:biergarten","amenity:nightclub"],
  kultur:["tourism:museum","tourism:gallery","amenity:theatre","amenity:arts_centre","amenity:cinema"], aussicht:["tourism:viewpoint"], sight:["tourism:attraction","historic:monument","historic:memorial","amenity:place_of_worship","tourism:artwork"],
  park:["leisure:park","leisure:garden","tourism:zoo"], shop:["shop"], erlebnis:["leisure:sports_centre","leisure:fitness_centre","amenity:spa","leisure:water_park","tourism:theme_park","leisure:bowling_alley"], hotel:["tourism:hotel","tourism:hostel","tourism:guest_house","tourism:motel","tourism:apartment"]};
/* Arten mit Mehrfachauswahl (Ferdinand 08.12.2026): srch.cat = gewählte Arten mit Komma getrennt, "" = alle */
function srCats(){ return srch.cat ? srch.cat.split(",").filter(Boolean) : []; }
function srCatOn(c){ return srCats().indexOf(c) > -1; }
function srCatToggle(v){ if(!v){ srch.cat = ""; return; } var L = srCats(), i = L.indexOf(v); if(i > -1) L.splice(i, 1); else L.push(v); srch.cat = L.join(","); }
function srCatName(lang){ var L = srCats(); if(!L.length) return "Alle Arten"; if(L.length===1) return lang ? CATNAME[L[0]] : (SRSHORT[L[0]] || CATNAME[L[0]]).replace("\u00AD", ""); return lang ? L.map(function(c){ return CATNAME[c]; }).join(", ") : L.length+" Arten"; }
function srchCatOk(r){ var L = srCats(); return !L.length || r.kind==="web" || L.indexOf(r.c) > -1; }
/* Worin gesucht wird: Alle · Meine Reise (Plan & Wunschliste) · Neu entdecken (Karte & weitere Orte); gemerkt auf diesem Gerät */
srch.src = (function(){ var v = lsGet("rp-sr-src")||""; return v==="mine" || v==="neu" ? v : ""; })();
function srKindOk(r){ return srch.src==="mine" ? r.kind==="place" : srch.src==="neu" ? r.kind!=="place" : true; }
var SRSRC = function(){ return [["","Alle Orte","Plan, Gemerkt und neue Orte"],["mine", isRO() ? "Diese Reise" : "Meine Reise", isRO() ? "nur die Orte der Reise" : "nur Plan und Gemerkt"],["neu","Neu entdecken","nur Orte, die noch nicht in der Reise sind"]]; };
function openSrSrc(btn){
  jpPopover("srsrc", btn, "<div class=\"vp-h\">Suchen in</div>"+SRSRC().map(function(x){ var on = srch.src===x[0]; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"srsrc\" data-v=\""+x[0]+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+x[1]+"</b><small>"+x[2]+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "srsrc");
}
/* Lupe auf der Karte öffnet die Suche OHNE Tastatur (Ferdinand 07.12.2026: erst beim Antippen des Felds); „Ort hinzufügen“ fokussiert gleich (focus = true).
   Die obere Leiste bleibt dabei sichtbar und bedienbar (body.srch-open hebt .top über die Abdunklung). */
/* Kartenansicht (Telefon hoch, kvcap): Die Suche ist KEINE eigene Ebene mehr, sondern läuft im selben Bereich wie Gemerkt und Plan (#sheet) –
   Ferdinand 09.12.2026 („Suche auf Gemerkt-Grundlage neu bauen“): gleiche Höhen, gleiches Ziehen, gleiche Tastatur, gleiches Feld und ×.
   #srchPop wird dafür in #body eingehängt (KVSR) und dort per display:contents wie der Inhalt von Gemerkt angezeigt; sonst (Laptop, quer) wie bisher. */
var KVSR = false, KVSRHOME = null;
// nur wenn die Karte wirklich vorne liegt (keine Vollbildseite wie Planer/Ziele darüber) – sonst wie bisher als eigene Ebene über der Seite
function kvMapFree(){ var e = document.elementFromPoint(innerWidth/2, innerHeight*.3); return !e || !!e.closest("#map,#sheet,#kvTop,#kvSel,#kvLine,#ctrl,#kvBar,.k2dock,#k2ai,#srchPop"); }
function kvSrOn(){ return KVSR && typeof kvCapOn==="function" && kvCapOn(); }
function srMount(){ var el = $("srchPop"), b = $("body"); if(!el || !b) return; if(!KVSRHOME){ KVSRHOME = {p:el.parentNode, n:el.nextSibling}; } if(el.parentNode!==b){ b.innerHTML = ""; b.appendChild(el); b.scrollTop = 0; } }
function srUnmount(){ var el = $("srchPop"); KVSR = false; if(!el) return; el.classList.remove("kvsr"); if(KVSRHOME && el.parentNode!==KVSRHOME.p){ KVSRHOME.p.insertBefore(el, KVSRHOME.n && KVSRHOME.n.parentNode===KVSRHOME.p ? KVSRHOME.n : null); } }
function openSearch(focus, day){ srch.day = day || ""; var el = $("srchPop");
  if(typeof kvCapOn==="function" && kvCapOn() && (KVSR || kvMapFree())){ KVSR = true; el.classList.remove("sh-on", "kv-sw", "kv-hi"); el.classList.add("srsh", "kvsr"); el.hidden = false; el.innerHTML = ""; srMount(); renderSearch(false); renderSheet(); if(sheetState==="min" || sheetState==="peek") setSheet("mid"); if(typeof kvLoop==="function") kvLoop();
    if(focus){ var i = $("srchIn"); if(i){ try { i.focus({preventScroll:true}); } catch(e){ i.focus(); } } } return; }
  el.classList.add("sh-on", "srsh"); el.hidden = false; document.body.classList.add("glass", "srch-open"); renderSearch(!!focus); }
// keep: Umschalten auf Gemerkt/Plan – der Bereich bleibt offen und auf seiner Höhe
function closeSearch(keep){ var el = $("srchPop"), was = KVSR; el.hidden = true; el.classList.remove("kv-sw", "kv-hi"); el.innerHTML = "";
  if(was){ var a = document.activeElement; if(a && el.contains(a)) a.blur(); srUnmount(); if(keep!==true){ if(sheetState!=="min") setSheet("min"); } renderSheet(); }
  document.body.classList.remove("srch-open"); if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
/* Suchort und Umkreis: Kartenmitte, mein Standort, Hotel, Reiseziel oder ein anderer Ort; gemerkt auf diesem Gerät */
var SRRAD = [[500,"500 m"],[1000,"1 km"],[2000,"2 km"],[5000,"5 km"],[10000,"10 km"],[25000,"25 km"],[50000,"50 km"],[0,"Unbegrenzt"]];
srch.rad = (function(){ var v = parseInt(lsGet("rp-sr-rad")||"10000", 10); return SRRAD.some(function(x){ return x[0]===v; }) ? v : 10000; })();
srch.loc = (function(){ try { var o = JSON.parse(lsGet("rp-sr-loc")||"null"); return o && o.k ? o : {k:"map"}; } catch(e){ return {k:"map"}; } })();
function srLocCands(){
  var a = [{k:"map", n:"Kartenmitte", sub:"Mitte des aktuellen Kartenausschnitts"}, {k:"me", n:"Mein Standort", sub: me ? "aktuelle Position" : "wird bestimmt …"}];
  var D = dayByKey(cur), H = D && D.hotel && hasLoc(D.hotel) ? D.hotel : (T().hotels||[]).filter(hasLoc)[0];
  if(H) a.push({k:"hotel", n:H.n || "Hotel", sub:"Hotel", la:+H.la, lo:+H.lo});
  (T().orte||[]).filter(hasLoc).forEach(function(o){ a.push({k:"ort:"+o.n, n:o.n, sub:"Reiseziel", la:+o.la, lo:+o.lo}); });
  return a;
}
function srLocName(){
  var L = srch.loc; if(L.k==="map") return "Kartenmitte"; if(L.k==="me") return "Mein Standort";
  if(L.k==="hotel"){ var h = srLocCands().filter(function(x){ return x.k==="hotel"; })[0]; return h ? h.n : "Hotel"; }
  return L.n || "Ort";
}
function srchCenter(){
  var L = srch.loc;
  if(L.k==="me" && me) return {la:me.la, lo:me.lo};
  if(L.k==="hotel"){ var h = srLocCands().filter(function(x){ return x.k==="hotel"; })[0]; if(h) return h; }
  if(L.k!=="map" && L.k!=="me" && L.k!=="hotel" && L.la!=null) return {la:+L.la, lo:+L.lo};
  return srchMapCenter();
}
function srInRad(p, C){ return !srch.rad || !p || p.la==null || dist(C, p) <= srch.rad; }
function srSet(){ srch.res = srchLocal(srch.q); srch.web = []; srch.webP = []; srch.webA = []; renderSearch(false); srchWeb(srch.q); }
function openSrLoc(btn){
  var cs = srLocCands(), cur0 = srch.loc.k;
  var h = "<div class=\"vp-h\">Suchen bei</div>"+cs.map(function(c, i){ var on = c.k===cur0; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"srlocset\" data-i=\""+i+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+esc(c.n)+"</b><small>"+esc(c.sub)+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join("")+
    (srch.loc.k.indexOf("q:")===0 ? "<button type=\"button\" role=\"menuitemradio\" aria-checked=\"true\" data-act=\"srlockeep\"><span class=\"cm-t\"><b>"+esc(srch.loc.n)+"</b><small>"+esc(srch.loc.sub || "anderer Ort")+"</small></span><b class=\"ck\">✓</b></button>" : "")+
    "<div class=\"frp-h srl-q\"><input type=\"search\" id=\"srLocQ\" placeholder=\"Anderen Ort suchen (Stadt, Bezirk, Adresse)\" autocomplete=\"off\" enterkeyhint=\"search\"><div id=\"srLocRes\"></div></div>";
  jpPopover("srloc", btn, h, "srloc");
}
var srLocT = null, srLocHits = [];
function srLocSearch(q){
  clearTimeout(srLocT); var box = $("srLocRes"); if(!box) return;
  if(q.trim().length < 2){ box.innerHTML = ""; return; }
  srLocT = setTimeout(function(){ var C = srchMapCenter();
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit=6&lang=de&lat="+C.la.toFixed(3)+"&lon="+C.lo.toFixed(3)).then(function(r){ return r.json(); }).then(function(j){
      var b2 = $("srLocRes"); if(!b2 || $("srLocQ").value!==q) return;
      srLocHits = (j.features||[]).map(function(f){ var pr = f.properties||{}, co = f.geometry && f.geometry.coordinates; if(!co) return null;
        var nm = pr.name || [pr.street, pr.housenumber].filter(Boolean).join(" "); if(!nm) return null;
        return {n:nm, la:+co[1].toFixed(5), lo:+co[0].toFixed(5), sub:[pr.district || pr.locality, pr.city, pr.state, pr.country].filter(function(x, i, A){ return x && x!==nm && A.indexOf(x)===i; }).slice(0, 3).join(", ")}; }).filter(Boolean);
      b2.innerHTML = srLocHits.length ? srLocHits.map(function(x, i){ return "<button type=\"button\" role=\"menuitem\" data-act=\"srlocq\" data-i=\""+i+"\"><span class=\"cm-t\"><b>"+esc(x.n)+"</b><small>"+esc(x.sub)+"</small></span></button>"; }).join("") : "<p class=\"note\">Nichts gefunden.</p>";
    }).catch(function(){ var b3 = $("srLocRes"); if(b3) b3.innerHTML = "<p class=\"note\">Suche nicht erreichbar.</p>"; });
  }, 350);
}
function setSrLoc(o){ srch.loc = o; try { lsSet("rp-sr-loc", JSON.stringify(o)); } catch(e){} if(o.k==="me" && !me && watchId===null && "geolocation" in navigator) startLocate(); closeJpMore(); srSet(); }
function openSrRad(btn){
  jpPopover("srrad", btn, "<div class=\"vp-h\">Umkreis</div>"+SRRAD.map(function(x){ var on = srch.rad===x[0]; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"srradset\" data-v=\""+x[0]+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+x[1]+"</b></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "srrad");
}
/* Art als Menü in der Filterzeile – nur beim Tippen, wenn die Reihe der Arten-Knöpfe ausgeblendet ist (Ferdinand 07.12.2026) */
function openSrCat(btn){
  jpPopover("srcatm", btn, "<div class=\"vp-h\">Art</div>"+[["", "Alle Arten"]].concat(CATS.filter(function(c){ return c[0]!=="event"; })).map(function(c){ var on = c[0] ? srCatOn(c[0]) : !srch.cat;
    return "<button type=\"button\" role=\""+(c[0] ? "menuitemcheckbox" : "menuitemradio")+"\" data-act=\"srcatset\" data-v=\""+c[0]+"\" aria-checked=\""+on+"\"><span class=\"sr-mic\""+(c[0] ? " style=\"--cc:"+catCol(c[0])+"\"" : "")+">"+(c[0] ? icon(c[0]) : SRALL)+"</span><span class=\"cm-t\"><b>"+esc(c[1])+"</b></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "srcatm");
}
function srchMapCenter(){ if(map){ var c = map.getCenter(); return {la:c.lat, lo:c.lng}; } var h = T().hotels.filter(hasLoc)[0]; return h || {la:40.758, lo:-73.985}; }
function srchLocal(q){
  var w = norm(q).split(/\s+/).filter(Boolean), out = [], C = srchCenter(), seen = {};
  if(!w.length && !srch.cat) return out;
  var hit = function(txt){ var h = norm(txt); return w.every(function(x){ return h.indexOf(x) > -1; }); };
  Object.keys(T().places).map(P).forEach(function(p){
    if(p.of || p.k==="slot" || (isRO() && !visitsOf(p.id).length) || !hit([p.n, p.addr, p.note, CATNAME[p.c], nbOf(p), grpNames(p)].join(" "))) return;
    var vs = visitsOf(p.id);
    out.push({kind:"place", id:p.id, n:p.n, c:p.c, sub:(vs.length ? vs.map(function(v){ return "Tag "+dayByKey(v.k).n; }).join(", ") : "Gemerkt")+(p.addr ? " · "+p.addr : ""), d: hasLoc(p) ? dist(C, p) : null});
    if(hasLoc(p)) seen[norm(p.n).slice(0,10)+Math.round(p.la*2000)+","+Math.round(p.lo*2000)] = 1;
  });
  // Punkte aus den geladenen Kartenkacheln (auch ohne eingeschaltete Ebene)
  try {
    var srcs = map && map.getStyle() ? map.getStyle().sources : {}, src = null; Object.keys(srcs).forEach(function(k){ if(!src && srcs[k].type==="vector") src = k; });
    if(src){
      var feats = map.querySourceFeatures(src, {sourceLayer:"poi"}), pois = [];
      feats.forEach(function(f){
        var pr = f.properties || {}, nm = pr["name:latin"] || pr.name; if(!nm || !f.geometry || f.geometry.type!=="Point") return;
        if(!hit(nm+" "+(POISUB[pr.subclass]||pr.subclass||"")+" "+(pr["class"]||""))) return;
        var co = f.geometry.coordinates, la = +co[1].toFixed(6), lo = +co[0].toFixed(6), key = norm(nm).slice(0,10)+Math.round(la*2000)+","+Math.round(lo*2000);
        if(!srInRad({la:la, lo:lo}, C)) return;
        if(seen[key]) return; seen[key] = 1;
        var cls = pr["class"], sub = pr.subclass;
        pois.push({kind:"poi", n:nm, cls:cls, subc:sub, c: (sub==="viewpoint" || cls==="viewpoint") ? "aussicht" : FOODSUB.indexOf(sub)>-1 ? "shop" : (POICLASS[sub] || POICLASS[cls] || "sight"), la:la, lo:lo, sub:(POISUB[sub] || POISUB[cls] || (sub||cls||"").replace(/_/g," ")), d: dist(C, {la:la, lo:lo})});
      });
      pois.sort(function(a, b){ return a.d - b.d; });
      if(srch.cat) pois = pois.filter(srchCatOk);
      out = out.concat(pois.slice(0, srch.cat ? 40 : 25));
    }
  } catch(e){}
  if(srch.cat) out = out.filter(srchCatOk);
  if(!w.length) out.sort(function(a, b){ return (a.d==null ? 1e9 : a.d) - (b.d==null ? 1e9 : b.d); });
  return out;
}
/* Websuche beim Tippen wie Apple Karten (Ferdinand 11.12.2026, Weg A „Photon richtig nutzen“):
   - Treffer bleiben stehen, bis neue da sind (nie leeren pro Tastendruck); kurze Wartezeit, ältere Anfrage wird abgebrochen statt ihr Ergebnis wegzuwerfen.
   - Orte (POIs) wie bisher im gewählten Umkreis; Adressen und Straßen eigene Anfrage OHNE Umkreis-Grenze, Suchort nur als Vorrang (lat/lon + zoom).
   - Straße + Hausnummer: Fehlt die getippte Nummer in OpenStreetMap, bietet die Suche die Straße mit dieser Nummer „ungefähr“ an (Punkt auf der Straße).
   Grenzen von Photon (für späteren Wechsel auf MapKit): siehe docs/ADRESSSUCHE.md. */
var SRAC = null, SRWC = {};
function srPhoton(u, sig){ if(SRWC[u]) return Promise.resolve(SRWC[u]); return fetch(u, {signal:sig}).then(function(r){ if(r.ok===false) throw r.status; return r.json(); }).then(function(j){ var ks = Object.keys(SRWC); if(ks.length > 60) delete SRWC[ks[0]]; SRWC[u] = j; return j; }); }
// Adresse/Straße aus einem Photon-Treffer (layer house/street) – null bei allem anderen
function srAdrOf(f, C){
  var pr = f.properties||{}, co = f.geometry && f.geometry.coordinates; if(!co) return null;
  var isH = pr.type==="house" || (!!pr.housenumber && !pr.name), isS = pr.type==="street" || (pr.osm_key==="highway" && !!pr.name); if(!isH && !isS) return null;
  var str = isH ? [pr.street || pr.name, pr.housenumber].filter(Boolean).join(" ") : (pr.name || pr.street); if(!str) return null;
  if(isH && pr.name && pr.street) str = [pr.street, pr.housenumber].filter(Boolean).join(" ");
  var plc = [pr.postcode, pr.city || pr.town || pr.village || pr.locality].filter(Boolean).join(" "), more = [pr.district && pr.district!==pr.city ? pr.district : "", pr.country].filter(Boolean);
  return {kind:"adr", n:str, la:+co[1].toFixed(6), lo:+co[0].toFixed(6), addr:[str, plc].filter(Boolean).join(", "), sub:[plc].concat(more).filter(Boolean).slice(0, 2).join(", "), c:"adr", cls:"", house:isH, hn:pr.housenumber || "", street:isH ? (pr.street||"") : str, city:pr.city || "", d: C ? dist(C, {la:+co[1], lo:+co[0]}) : null};
}
// „Torstraße 12“, „Torstr. 12a“, auch „12 Torstraße“ → {s:"Torstraße", n:"12"}
function srHnSplit(q){ var m = q.trim().match(/^(.*?[^\d\s,])[\s,]+(\d{1,4}\s?[a-zA-Z]?)$/) || null; if(m) return {s:m[1].trim(), n:m[2].replace(/\s/g, "")};
  m = q.trim().match(/^(\d{1,4}[a-zA-Z]?)\s+(\D.*)$/); return m ? {s:m[2].trim(), n:m[1]} : null; }
// rad: Umkreis der Suche – Adressen außerhalb bleiben, stehen aber unten (wie Apple: Nähe = Vorrang, keine Grenze)
function srAdrMerge(adr, q, rad){
  var hs = srHnSplit(q), seen = {}, out = [];
  adr.forEach(function(a){ var k = norm(a.addr); if(seen[k]) return; seen[k] = 1; out.push(a); });
  if(hs){ var want = hs.n.toLowerCase();
    // Hausnummer wie bei Apple als Anfang ergänzen: „Torstraße 1“ zeigt 1, 10, 12 … zuerst die genaue
    out.sort(function(a, b){ var x = a.house && a.hn.toLowerCase()===want ? 0 : a.house && a.hn.toLowerCase().indexOf(want)===0 ? 1 : a.house ? 2 : 3, y = b.house && b.hn.toLowerCase()===want ? 0 : b.house && b.hn.toLowerCase().indexOf(want)===0 ? 1 : b.house ? 2 : 3; return x - y; });
    var exact = out.some(function(a){ return a.house && a.hn.toLowerCase()===want; });
    if(!exact){ var st = out.filter(function(a){ return !a.house; }).slice(0, 2);
      st.reverse().forEach(function(s){ var n2 = s.n+" "+hs.n; out.unshift({kind:"adr", n:n2, la:s.la, lo:s.lo, addr:[n2, s.sub.split(", ")[0]].filter(Boolean).join(", "), sub:"Lage ungefähr"+(s.sub ? " · "+s.sub : ""), c:"adr", cls:"", house:true, hn:hs.n, street:s.n, d:s.d, approx:true}); }); }
  }
  if(rad){ var inR = function(a){ return a.d==null || a.d <= rad ? 0 : 1; }; out = out.map(function(a, i){ return {a:a, i:i}; }).sort(function(x, y){ return inR(x.a) - inR(y.a) || x.i - y.i; }).map(function(x){ return x.a; }); }
  return out.slice(0, 8);
}
function srchWeb(q){
  clearTimeout(srchT);
  var qt = q.trim(), adrOk = !srch.cat && srch.src!=="mine" && qt.length >= 3, poiOk = qt.length >= 3 && srch.src!=="mine";
  if(!poiOk){ if(SRAC){ SRAC.abort(); SRAC = null; } srch.web = []; srch.webP = []; srch.webA = []; return; }
  srchT = setTimeout(function(){
    if(SRAC) SRAC.abort(); var ac = typeof AbortController==="function" ? new AbortController() : null, sig = ac ? ac.signal : undefined; SRAC = ac;
    var C = srchCenter(), qq = q, rad0 = srch.rad, bb = "", ll = "&lat="+C.la.toFixed(4)+"&lon="+C.lo.toFixed(4);
    if(rad0){ var dla = rad0/111320, dlo = rad0/(111320*Math.cos(C.la*Math.PI/180)); bb = "&bbox="+[(C.lo-dlo).toFixed(4), (C.la-dla).toFixed(4), (C.lo+dlo).toFixed(4), (C.la+dla).toFixed(4)].join(","); }
    var tagq = srCats().reduce(function(a, c){ return a.concat(SRCAT[c] || []); }, []).map(function(x){ return "&osm_tag="+encodeURIComponent(x); }).join(""), cat0 = srch.cat, cat1 = srCats().length===1 ? cat0 : "";
    var live = function(){ return srch.q===qq && srch.cat===cat0 && srch.rad===rad0 && (!ac || !ac.signal.aborted); };
    var put = function(){ srch.web = (srch.webA||[]).concat(srch.webP||[]); renderSearch(false); };
    var get = function(tq){ return srPhoton("https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit="+(tq ? 12 : 8)+"&lang=de"+ll+bb+tq, sig); };
    // Art „Hotel“ (auch „+“ bei Unterkünfte): eine Adresse kann eine Unterkunft sein (Ferienwohnung, Ferdinand 11.12.2026) → Adressen dazu
    var hotelOnly = cat0==="hotel";
    (hotelOnly ? Promise.all([get(tagq), get("").catch(function(){ return {}; })]).then(function(js){
      return {features:(js[0].features||[]).concat((js[1].features||[]).filter(function(f){ var pr = f.properties||{}; return pr.housenumber && (!pr.name || pr.osm_key==="building" || pr.osm_key==="place"); }).map(function(f){ f.properties.adr = 1; return f; }))}; }) : get(tagq)).then(function(j){
      if(!live()) return;
      var seen = {}; srch.res.forEach(function(r){ seen[norm(r.n)] = 1; });
      srch.webP = (j.features||[]).map(function(f){ var pr = f.properties||{}, co = f.geometry && f.geometry.coordinates; if(!co) return null;
        if(adrOk && srAdrOf(f)) return null; // Adressen/Straßen stehen unter „Adressen“
        var str = [pr.street, pr.housenumber].filter(Boolean).join(" "), nm = pr.name || str; if(!nm || seen[norm(nm)]) return null;
        if(!srInRad({la:co[1], lo:co[0]}, C)) return null; seen[norm(nm)] = 1;
        return {kind:"web", n:nm, la:+co[1].toFixed(6), lo:+co[0].toFixed(6), addr:[str, pr.city || pr.district].filter(Boolean).join(", "), sub:pr.adr ? ["Adresse", [str, pr.city].filter(Boolean).join(", ")].filter(Boolean).join(" · ") : [pr.osm_value ? (POISUB[pr.osm_value] || pr.osm_value.replace(/_/g," ")) : "", [str, pr.city].filter(Boolean).join(", ")].filter(Boolean).join(" · "), c: cat1 || (pr.osm_value==="viewpoint" ? "aussicht" : /^(hotel|hostel|guest_house|motel|apartment)$/.test(pr.osm_value||"") && pr.osm_key==="tourism" ? "hotel" : POICLASS[pr.osm_value] || (pr.osm_key==="shop" ? "shop" : pr.osm_key==="leisure" && pr.osm_value!=="park" ? "erlebnis" : "sight")), cls:pr.osm_value, d: dist(C, {la:+co[1], lo:+co[0]})};
      }).filter(Boolean);
      put();
    }).catch(function(){});
    if(!adrOk){ srch.webA = []; return; }
    // Adressen: Suchort nur als Vorrang (zoom ~ Stadtviertel) – kein Umkreis, wie bei Apple.
    // Zweite Anfrage OHNE Suchort (nach Bekanntheit): sonst verdrängen ähnlich klingende Treffer in der Nähe die gesuchte Adresse
    // weiter weg ganz aus den 8 Treffern (Ferdinand 12.12.2026, Umkreis 5 km: „Adressen außerhalb fehlen ganz“). Außerhalb des Umkreises steht unten.
    var hs = srHnSplit(q), au = function(x, near){ return "https://photon.komoot.io/api/?q="+encodeURIComponent(x)+"&limit=8&lang=de"+(near ? ll+"&zoom=14&location_bias_scale=0.2" : "")+"&layer=house&layer=street"; }, none = function(){ return {features:[]}; };
    Promise.all([srPhoton(au(q, true), sig).catch(none), srPhoton(au(q, false), sig).catch(none), hs ? srPhoton(au(hs.s, true), sig).catch(none) : Promise.resolve(none()), hs ? srPhoton(au(hs.s, false), sig).catch(none) : Promise.resolve(none())]).then(function(js){
      if(!live()) return;
      var adr = js.reduce(function(a, j){ return a.concat(j.features||[]); }, []).map(function(f){ return srAdrOf(f, C); }).filter(Boolean);
      srch.webA = srAdrMerge(adr, q, rad0); put();
    });
  }, 180);
}
var SRLUPE = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg>";
var SRCHEV = "<svg class=\"sr-chev\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M6 8l4 4 4-4\"/></svg>";
var SRCLOCK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"7\"/><path d=\"M10 6v4l2.5 2\"/></svg>";
var SRALL = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><circle cx=\"6\" cy=\"6\" r=\"2.2\"/><circle cx=\"14\" cy=\"6\" r=\"2.2\"/><circle cx=\"6\" cy=\"14\" r=\"2.2\"/><circle cx=\"14\" cy=\"14\" r=\"2.2\"/></svg>";
var SRSHORT = {essen:"Essen", cafe:"Café", bar:"Bar", kultur:"Kultur", aussicht:"Aussicht", sight:"Sehens\u00ADwert", park:"Natur", shop:"Shopping", erlebnis:"Erlebnis", hotel:"Hotel"};
function renderSearch(focus){
  var el = $("srchPop"), q = srch.q;
  // Bereich von unten im Design „Ruhig · Glas“ (Ferdinand 07.12.2026): kein Titel; Feld mit × daneben, Filter als leise Textzeile,
  // Arten als runde Knöpfe zum Wischen, ohne Suchbegriff „Zuletzt gesucht“. Kopf, Feld, Filter und Arten stehen fest, nur die Treffer scrollen.
  var head = "<div class=\"ag-card srch sh-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Suchen\"><i class=\"sh-grip\" aria-hidden=\"true\"></i>"+
    "<div class=\"sr-top\"><label class=\"sr-fld\">"+SRLUPE+"<input type=\"search\" id=\"srchIn\" class=\"frq\" placeholder=\"Orte, Adressen, Notizen\" autocomplete=\"off\" autocapitalize=\"off\" enterkeyhint=\"search\" value=\""+esc(q)+"\"></label>"+
    "<button type=\"button\" class=\"sh-x sr-x\" data-act=\"srchclose\" aria-label=\"Schließen\">"+SHX+"</button></div><div class=\"srloc\" id=\"srLoc\"></div><div class=\"srcats\" id=\"srCats\" role=\"tablist\" aria-label=\"Kategorie\"></div><div id=\"srchRes\"></div></div>";
  if(!el.querySelector("#srchIn")){ el.innerHTML = head; hsFix($("srCats")); }
  var sl = $("srLoc"); if(sl){ var rl = (SRRAD.filter(function(x){ return x[0]===srch.rad; })[0]||[0,"Unbegrenzt"])[1];
    var srn0 = SRSRC().filter(function(x){ return x[0]===srch.src; })[0], srn = srch.src==="neu" ? "Neu" : srch.src ? srn0[1] : "Überall"; // kurz in der Kapsel, ausführlich im Menü
    // „Suchen in“ als kleine Kapsel in derselben Zeile wie Ort und Umkreis (spart eine ganze Zeile); bei „Meine Reise“ spielen Ort und Umkreis keine Rolle
    sl.innerHTML = "<button type=\"button\" id=\"srSrc\" data-act=\"srsrcpick\" aria-haspopup=\"menu\" aria-label=\"Suchen in: "+esc(srn0[1])+"\">"+ic("filter")+"<span><b>"+esc(srn)+"</b></span>"+SRCHEV+"</button>"+(srch.src==="mine" ? "" : "<button type=\"button\" data-act=\"srlocpick\" aria-haspopup=\"menu\" aria-label=\"Suchen bei: "+esc(srLocName())+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 18s5.5-5.2 5.5-9.5a5.5 5.5 0 0 0-11 0C4.5 12.8 10 18 10 18z\"/><circle cx=\"10\" cy=\"8.5\" r=\"2\"/></svg><span><b>"+esc(srLocName())+"</b></span>"+SRCHEV+"</button>"+
      "<button type=\"button\" data-act=\"srradpick\" aria-haspopup=\"menu\" aria-label=\"Umkreis: "+rl+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"7\" stroke-dasharray=\"2.5 2.5\"/><circle cx=\"10\" cy=\"10\" r=\"1.6\" fill=\"currentColor\"/></svg><span><b>"+rl+"</b></span>"+SRCHEV+"</button>"+(srch.q.trim() ? "<button type=\"button\" id=\"srCatBtn\" data-act=\"srcatpick\" aria-haspopup=\"menu\" aria-label=\"Art: "+esc(srCatName(true))+"\"><span><b>"+esc(srCatName())+"</b></span>"+SRCHEV+"</button>" : "")+""); }
  var cats = $("srCats"); if(cats) cats.innerHTML = "<button type=\"button\" role=\"tab\" data-act=\"srcat\" data-v=\"\" aria-selected=\""+(!srch.cat)+"\" aria-label=\"Alle Arten\"><i>"+SRALL+"</i><span>Alle</span></button>"+CATS.filter(function(c){ return c[0]!=="event"; }).map(function(c){ return "<button type=\"button\" role=\"tab\" data-act=\"srcat\" data-v=\""+c[0]+"\" aria-selected=\""+srCatOn(c[0])+"\" aria-label=\""+esc(c[1])+"\" style=\"--cc:"+catCol(c[0])+"\"><i>"+icon(c[0])+"</i><span>"+esc(SRSHORT[c[0]] || c[1])+"</span></button>"; }).join("");
  // Beim Tippen brauchen die Treffer den Platz über der Tastatur (am iPhone liegen dort zusätzlich Safaris Leisten): Arten-Reihe ausblenden,
  // solange ein Suchbegriff steht; die Art ist dann als Menü in der Filterzeile wählbar (Ferdinand 07.12.2026: „Suchergebnisse werden nicht angezeigt“)
  var card0 = el.querySelector(".ag-card.srch"); if(card0) card0.classList.toggle("sr-typing", !!q.trim());
  // aus „Ort hinzufügen“ im Tagesplan: Platzhalter (z. B. Mittagessen) gleich oben anbieten (Ferdinand 08.12.2026)
  var slotRowS = srch.day && !isRO() && dayByKey(srch.day) && !q.trim() && !srch.cat ? "<ul class=\"srlist srslot\"><li><button type=\"button\" class=\"srow\" data-act=\"srslot\"><span class=\"sric\">"+ic("add")+"</span><span class=\"srt\"><b>Platzhalter</b><small>z. B. Mittagessen – Ort später wählen</small></span></button></li></ul>" : "";
  var all = srch.res.concat(srch.web), h = "";
  if(!q.trim() && srch.cat){ var near = all.map(function(r, i){ return {r:r, i:i}; }).filter(function(x){ return srKindOk(x.r); });
    h = near.length ? "<div class=\"srlbl\">"+esc(srCatName(true))+" in der Nähe · "+near.length+"</div><ul class=\"srlist\">"+near.map(function(x){ var r = x.r; return "<li><button type=\"button\" class=\"srow\" data-act=\"srchgo\" data-i=\""+x.i+"\"><span class=\"sric\" style=\"--cc:"+catCol(r.c || "sight")+"\">"+icon(r.c || "sight")+"</span><span class=\"srt\"><b>"+esc(r.n)+"</b><small>"+esc(r.sub||"")+"</small></span>"+(r.d!=null ? "<span class=\"srd\">"+fmtDist(r.d)+"</span>" : "")+"</button></li>"; }).join("")+"</ul>"
      : "<p class=\"note\">Keine "+esc(srCatName(true))+" im aktuellen Kartenausschnitt oder in deinem Plan. Gib einen Suchbegriff ein, um weiter zu suchen.</p>";
  }
  else if(!q.trim() && srHist().length) h = "<div class=\"srlbl\">Zuletzt gesucht</div><ul class=\"srlist\">"+srHist().map(function(r, i){ return "<li><button type=\"button\" class=\"srow\" data-act=\"srhist\" data-i=\""+i+"\"><span class=\"sric sr-clock\">"+SRCLOCK+"</span><span class=\"srt\"><b>"+esc(r.n)+"</b>"+(r.sub ? "<small>"+esc(r.sub)+"</small>" : "")+"</span>"+(r.la!=null ? "<span class=\"srd\">"+fmtDist(dist(srchCenter(), r))+"</span>" : "")+"</button></li>"; }).join("")+"</ul>";
  else if(!q.trim()) h = "<p class=\"note\">"+(srch.src==="mine" ? "Durchsucht nur "+(isRO() ? "die Orte der Reise" : "deinen Plan und deine gemerkten Orte")+"." : srch.src==="neu" ? "Findet neue Orte: die Punkte auf der Karte und weitere Orte – im gewählten Umkreis um „"+esc(srLocName())+"“." : "Durchsucht "+(isRO() ? "die Orte der Reise" : "deinen Plan, deine gemerkten Orte")+", die Punkte auf der Karte und weitere Orte – im gewählten Umkreis um „"+esc(srLocName())+"“.")+"</p>";
  else {
    var grp = function(kind, title){ var xs = all.map(function(r, i){ return {r:r, i:i}; }).filter(function(x){ return x.r.kind===kind && srKindOk(x.r); }); if(!xs.length) return "";
      return "<div class=\"srlbl\">"+title+" · "+xs.length+"</div><ul class=\"srlist\">"+xs.map(function(x){ var r = x.r; return "<li><button type=\"button\" class=\"srow\" data-act=\"srchgo\" data-i=\""+x.i+"\">"+(r.kind==="adr" ? "<span class=\"sric sr-adr\">"+ic("pin")+"</span>" : "<span class=\"sric\" style=\"--cc:"+catCol(r.c || "sight")+"\">"+icon(r.c || "sight")+"</span>")+"<span class=\"srt\"><b>"+hlq(r.n, q)+"</b><small>"+esc(r.sub||"")+"</small></span>"+(r.d!=null ? "<span class=\"srd\">"+fmtDist(r.d)+"</span>" : "")+"</button></li>"; }).join("")+"</ul>"; };
    var dig = /\d/.test(q); // mit Hausnummer stehen Adressen gleich unter dem eigenen Plan (wie Apple: bester Treffer oben)
    h = grp("place", isRO() ? "Orte der Reise" : "Dein Plan & Gemerkt") + (dig ? grp("adr", "Adressen") : "") + grp("poi", "Auf der Karte") + grp("web", "Weitere Orte") + (dig ? "" : grp("adr", "Adressen"));
    if(!h && srch.src==="mine") h = "<p class=\"note\">Nichts in "+(isRO() ? "dieser Reise" : "deinem Plan und deinen gemerkten Orten")+" gefunden.</p><button type=\"button\" class=\"btn g s\" data-act=\"srsrc\" data-v=\"neu\">Neu entdecken</button>";
    if(!h) h = "<p class=\"note\">"+(q.trim().length < 3 ? "Weiter tippen …" : "Suche läuft … (im Umkreis von "+esc((SRRAD.filter(function(x){ return x[0]===srch.rad; })[0]||[0,"–"])[1])+" um „"+esc(srLocName())+"“)")+"</p>";
  }
  $("srchRes").innerHTML = (slotRowS || "")+h;
  if(focus){ var i = $("srchIn"); if(i){ i.focus(); try { i.setSelectionRange(i.value.length, i.value.length); } catch(e){} } }
}
/* iOS: Eine waagrechte Leiste in einem Pop-up, das beim Öffnen gleich die Tastatur holt (Einblend-Animation + Verschieben über der
   Tastatur), nimmt das Wischen teils erst an, nachdem die Tastatur einmal zu war. Darum: Scrollbereich nach dem Einblenden neu anmelden.
   Gescrollt wird immer nativ (Schwung, Zurückfedern) wie bei allen seitlichen Leisten – nie selbst per scrollLeft nachbauen: das griff
   mitten in iOS' eigenes Scrollen ein (scrollLeft kommt auf iOS verzögert an) und ließ die Leiste ruckartig hängen (Ferdinand 09.12.2026). */
function hsFix(el){
  if(!el || el._hs) return; el._hs = 1;
  function renew(){ if(!document.contains(el)) return; el.style.overflowX = "hidden"; void el.offsetWidth; el.style.overflowX = ""; }
  setTimeout(renew, 450); setTimeout(renew, 900);
}
function hlq(txt, q){ var t = esc(txt), w = norm(q).split(/\s+/).filter(Boolean)[0]; if(!w) return t; var i = norm(txt).indexOf(w); if(i < 0) return t; return esc(txt.slice(0,i))+"<mark>"+esc(txt.slice(i, i+w.length))+"</mark>"+esc(txt.slice(i+w.length)); }
/* Zuletzt gesucht: die letzten 5 gewählten Treffer, nur auf diesem Gerät */
function srHist(){ try { var a = JSON.parse(lsGet("rp-sr-hist")||"[]"); return Array.isArray(a) ? a.filter(function(r){ return r && r.n && (r.kind!=="place" || P(r.id)); }).slice(0, 5) : []; } catch(e){ return []; } }
function srHistAdd(r){ var k = function(x){ return x.kind==="place" ? "p:"+x.id : norm(x.n)+"@"+x.la+","+x.lo; }, o = {}; ["kind","id","n","sub","la","lo","c","cls","subc","addr"].forEach(function(f){ if(r[f]!=null) o[f] = r[f]; });
  var a = [o].concat(srHist().filter(function(x){ return k(x)!==k(o); })).slice(0, 5); try { lsSet("rp-sr-hist", JSON.stringify(a)); } catch(e){} }
function srHistGo(i){ var r = srHist()[i]; if(r) srchGoR(r); }
function srchGo(i){ var r = srch.res.concat(srch.web)[i]; if(r) srchGoR(r); }
function srchGoR(r){
  srHistAdd(r);
  closeSearch(); if(document.activeElement) document.activeElement.blur();
  if(r.kind==="place"){ var vs = visitsOf(r.id); if(vs.length && vs.every(function(v){ return v.k!==cur; })){ cur = vs[0].k; } tab = vs.length ? "day" : "wish"; renderAll(); select(r.id); var p = P(r.id); if(hasLoc(p)) revealPoint(p, 15, true); return; }
  poiSel = {n:r.n, cls:r.cls || "", sub:r.kind==="adr" ? (r.approx ? "Adresse · Lage ungefähr" : "Adresse") : (r.subc || r.cls || ""), c:r.kind==="adr" ? "sight" : (r.c || "sight"), la:r.la, lo:r.lo, addr:r.addr || "", adr:r.kind==="adr" || undefined};
  sel = null; select("poi"); poiSel = poiSel || null;
  revealPoint({la:r.la, lo:r.lo}, 16, true);
  renderCard(); scheduleOverlay();
}

/* ---------- Langes Drücken (3 s) auf der Karte: Punkt markieren ---------- */
var LPCAM = ic("camera");
var LP_MS = 750, lp = null, lpAt = 0, lpMark = null, lpPt = null;
function lpInit(){
  var el = $("map");
  function xy(e){ var t = e.touches ? e.touches[0] : e; return t ? [t.clientX, t.clientY] : null; }
  function start(e){
    if(e.touches && e.touches.length > 1){ lpCancel(); return; }
    if(e.button > 0) return;
    var tg = e.target; if(!tg || !(tg.closest("#gl") || tg.id==="ov" || tg.closest("#ov"))) return;
    var p = xy(e); if(!p) return; lpCancel(); if(mv) return;
    var ring = document.createElement("div"); ring.className = "lpring"; ring.style.left = p[0]+"px"; ring.style.top = p[1]+"px"; document.body.appendChild(ring);
    lp = {x:p[0], y:p[1], ring:ring, mid:null, t:0}; // sofort merken: wirft unten etwas, räumt lpCancel den Ring trotzdem weg (sonst blieben Leuchtpunkte stehen, Ferdinand 09.12.2026)
    var mid = null; try { var gr = $("gl").getBoundingClientRect(); mid = movableAt(p[0] - gr.left, p[1] - gr.top); } catch(err){ mid = null; }
    if(mid) ring.classList.add("mvring");
    lp.mid = mid; lp.t = setTimeout(mid ? function(){ mvStart(mid); } : lpFire, mid ? (kv() ? 300 : 420) : LP_MS);
  }
  function endT(e){ if(e.__rpLp) return; e.__rpLp = 1; if(mv){ mvEnd(false); return; } lpCancel(); }
  function cancelT(e){ if(e.__rpLp) return; e.__rpLp = 1; if(mv){ mvEnd(true); return; } lpCancel(); }
  function move(e){ if(e.__rpLp) return; e.__rpLp = 1; if(mv){ var q = xy(e); if(q){ mvMove(q[0], q[1]); if(e.cancelable) e.preventDefault(); } return; } if(!lp) return; if(e.touches && e.touches.length > 1){ lpCancel(); return; } var p = xy(e); if(p && Math.hypot(p[0]-lp.x, p[1]-lp.y) > 12) lpCancel(); }
  el.addEventListener("touchstart", start, {passive:true}); el.addEventListener("touchmove", move, {passive:false});
  el.addEventListener("touchend", endT); el.addEventListener("touchcancel", cancelT);
  el.addEventListener("mousedown", start); window.addEventListener("mousemove", move); window.addEventListener("mouseup", function(){ if(mv){ mvEnd(false); return; } lpCancel(); });
  el.addEventListener("contextmenu", function(e){ if(lp || Date.now()-lpAt < 900) e.preventDefault(); });
}
/* ---------- Eigene Orte und Fotospots durch Gedrückthalten verschieben ---------- */
var mv = null;
/* Umbenennen nur bei selbst gesetzten Orten (Ferdinand 08.12.2026): eigener Pin/markierter Ort/eigener Wunsch (own), Fotospot (k photo),
   Standort (k spot), Platzhalter (k slot). Orte aus Suche, Karte (OSM), Empfehlungen, Chat oder Import behalten ihren Namen. Besuchskopien (of) zählen wie ihr Ursprung. */
function canRename(p){ if(!p || isRO()) return false; var r = (p.of && P(p.of)) || p; return !!(r.own || r.k==="photo" || r.k==="spot" || r.k==="slot"); }
function canMove(p){ return !!p && !isRO() && hasLoc(p) && (p.own || p.k==="photo" || p.k==="spot"); }
function movableAt(x, y){
  if(pick || vmPick || viaPick || isRO() || !map || zsOn()) return null;
  var best = null, bd = 26, D = dayByKey(cur);
  function test(id){ if(!hasLoc(P(id))) return; /* Platzhalter ohne Ort: nichts zu greifen (sonst wirft map.project) */ var r = rootOf(id), p = P(r), kp = kv() && kvCanPlan(id); if(!canMove(p) && !kp) return; /* Vorschlag 1: Punkte lassen sich in die Tageslinie ziehen (dann die Besuchs-id) */ var q = pt(P(id)), d = Math.hypot(q[0]-x, q[1]-y); if(d < bd){ best = kp ? id : r; bd = d; } }
  mapDays().forEach(function(dk){ ord(dk).forEach(test); });
  if(wishOn()) mapWishes().forEach(function(w){ test(w.id); });
  PHMK.forEach(test);
  if(!best && kv()) best = kvPoiAt(x, y); // Ort der Karte oder Suchtreffer: in die Tageslinie ziehen
  // Wegpunkte der Route (liegen über den Stopps nur, wenn sie näher sind)
  if(layers.route && D) VIAMK.forEach(function(m){ var d = Math.hypot(m.x-x, m.y-y); if(d < Math.min(bd, 22)){ best = "via:"+m.li+":"+m.vi; bd = d; } });
  return best;
}
function viaOfMv(id){ var a = String(id).split(":"), li = +a[1], vi = +a[2], lp2 = dayLegs(cur)[li], q = lp2 && legVia(lp2[0], lp2[1])[vi]; return q ? {li:li, vi:vi, lp:lp2, q:q} : null; }
function mvStart(id){
  var x = lp.x, y = lp.y; lpCancel(); lpAt = Date.now();
  var isVia = /^via:/.test(id), vo = isVia && viaOfMv(id), p = isVia ? null : id==="poi" ? kvPoi : P(id);
  var kvp = !isVia && kv() && kvCanPlan(id);
  if(isVia ? !vo || isRO() : !canMove(p) && !kvp) return;
  try { navigator.vibrate && navigator.vibrate(25); } catch(e){}
  var g = document.createElement("div"); g.className = "mvghost";
  var ph = isVia || id==="poi" ? null : photosOf(id)[0];
  g.innerHTML = isVia ? "<span class=\"mvpin\" style=\"--cc:"+dayColor(cur)+"\">"+VIAICO+"</span><b>Wegpunkt</b><i class=\"mvdot\"></i>"
    : "<span class=\"mvpin\" style=\"--cc:"+catCol(p.c)+"\">"+(ph ? "<img data-ph=\""+ph+"\" alt=\"\">" : icon(p.c))+"</span><b>"+esc(p.n)+"</b><i class=\"mvdot\"></i>";
  document.body.appendChild(g); fillPhotos(g);
  mv = {id:id, g:g, x:x, y:y};
  ["dragPan","touchZoomRotate","dragRotate","doubleClickZoom"].forEach(function(h){ try { map[h].disable(); } catch(e){} });
  document.body.classList.add("mving"); if(kvp) kvDragOn(true);
  mvMove(x, y);
  if(!kvp) toast("Verschieben: an die neue Stelle ziehen und loslassen", false); // beim Ziehen in die Linie zeigt die leuchtende Linie den Weg
}
function mvMove(x, y){ if(!mv) return; mv.x = x; mv.y = y; mv.g.style.transform = "translate3d("+x+"px,"+y+"px,0)"; if(kv()) kvDropHint(x, y, mv.id); }
function mvEnd(cancel){
  if(!mv) return; var m = mv; mv = null; lpAt = Date.now();
  ["dragPan","touchZoomRotate","dragRotate","doubleClickZoom"].forEach(function(h){ try { map[h].enable(); } catch(e){} });
  document.body.classList.remove("mving");
  m.g.classList.add("drop"); setTimeout(function(){ m.g.remove(); }, 220);
  var kvd = kv() && !cancel && kvDropAt(m.x, m.y, m.id); // in die Tageslinie gezogen: einplanen/verschieben
  if(kv()){ if(cancel) kvDropEnd(false); kvDropHint(-1, -1); document.body.classList.remove("kvdrag"); }
  if(cancel || kvd) return;
  if(m.id==="poi") return;
  if(!/^via:/.test(m.id)){ m.id = rootOf(m.id); if(!canMove(P(m.id))) return; }
  var gr = $("gl").getBoundingClientRect(), ll = map.unproject([m.x - gr.left, m.y - gr.top]);
  if(/^via:/.test(m.id)){ var vo = viaOfMv(m.id); if(!vo) return; undoSnap = snapshot();
    var vv = legVia(vo.lp[0], vo.lp[1]).slice(); vv.splice(vo.vi, 1); setLegVia(vo.lp[0], vo.lp[1], vv);
    addVia(vo.lp[0], vo.lp[1], {la:ll.lat, lo:ll.lng}); layers.route = true; dirty(); toast("Wegpunkt verschoben", true); renderAll(); return; }
  var p = P(m.id); if(!p) return;
  var la = +ll.lat.toFixed(6), lo = +ll.lng.toFixed(6); if(Math.abs(la - p.la) < 1e-6 && Math.abs(lo - p.lo) < 1e-6) return;
  undoSnap = snapshot();
  Object.keys(T().places).forEach(function(k){ var q = T().places[k]; if(k===m.id || q.of===m.id){ q.la = la; q.lo = lo; } });
  if(p.k==="photo"){ var nb = nbOf(p); if(nb && /^Fotospot( |$)/.test(p.n)) p.n = "Fotospot "+nb; }
  save(); dirty(); toast("„"+p.n+"“ verschoben", true); renderAll(); select(m.id);
}
/* Fotospot an einem markierten Punkt: heute (bzw. am offenen Tag) als besucht eingeplant */
function lpPhotoSpot(code){
  var a = code.slice(4).split(","), la = +a[0], lo = +a[1], nm = decodeURIComponent(a.slice(2).join(",") || ""), t = T(), pid = uid("w"), w = new Date(), tm = w.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"});
  var p = {id:pid, k:"photo", own:1, n:"Fotospot", c:"sight", list:(t.lists && t.lists[0] || {}).id || null, note:"", addr:"", la:+la.toFixed(6), lo:+lo.toFixed(6)};
  var nb = nbOf(p); p.n = nm ? "Fotospot "+nm : nb ? "Fotospot "+nb : "Fotospot"; p.n = p.n.slice(0, 80);
  if(!nm && !navigator.onLine){ p.geo = 1; p.geoN = p.n; }
  t.places[pid] = p; var dk = dayByKey(cur) ? cur : null;
  if(dk){ ord(dk).push(pid); t.done[pid] = true; doneMove(pid, dk); if(dk===todayKey()){ t.times = t.times || {}; t.times[pid] = tm; } }
  save(); dirty(); select(pid); renderAll(); setTimeout(function(){ if(P(pid)) grpAskNear(pid); }, 2500); return pid;
}
function lpCancel(){ document.querySelectorAll(".lpring").forEach(function(r){ if(!lp || r!==lp.ring) r.remove(); }); /* Reste früherer Fehler mit wegräumen */ if(!lp) return; clearTimeout(lp.t); if(lp.ring) lp.ring.remove(); lp = null; }
function lpFire(){
  var x = lp.x, y = lp.y; lpCancel(); lpAt = Date.now();
  try { navigator.vibrate && navigator.vibrate(30); } catch(e){}
  var r = $("gl").getBoundingClientRect(), ll = map.unproject([x - r.left, y - r.top]);
  lpShow({la:+ll.lat.toFixed(6), lo:+ll.lng.toFixed(6)});
}
function lpShow(pt){
  lpPt = {la:pt.la, lo:pt.lo, n:"", addr:"", busy:true};
  if(lpMark) lpMark.remove();
  var me2 = document.createElement("div"); me2.className = "lppin"; me2.innerHTML = "<i></i>";
  lpMark = new maplibregl.Marker({element:me2, anchor:"bottom"}).setLngLat([pt.lo, pt.la]).addTo(map);
  if(!navigator.onLine){ lpPt.busy = false; lpPt.off = true; lpRender(); return; }
  lpRender();
  fetch("https://photon.komoot.io/reverse?lat="+pt.la+"&lon="+pt.lo+"&lang=de&limit=1").then(function(r){ return r.json(); }).then(function(j){
    var f = j && j.features && j.features[0], pr = f && f.properties || {};
    if(!lpPt || lpPt.la!==pt.la) return;
    var str = [pr.street, pr.housenumber].filter(Boolean).join(" ");
    lpPt.n = pr.name || str || ""; lpPt.addr = [str, pr.city || pr.district].filter(Boolean).join(", "); lpPt.busy = false; lpRender();
  }).catch(function(){ if(lpPt){ lpPt.busy = false; lpRender(); } });
}
function lpRender(){
  if(!lpPt) return;
  var el = $("catPop"), ro = isRO();
  var h = "<div class=\"pop-card lpcard\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Markierter Punkt\"><div class=\"pop-head\"><h4>Markierter Punkt</h4><button type=\"button\" class=\"x\" data-act=\"lpclose\" aria-label=\"Schließen\">×</button></div>";
  h += "<div class=\"lpinfo\"><b>"+esc(lpPt.busy ? "Adresse wird gesucht …" : (lpPt.n || (lpPt.off ? "Offline – Adresse folgt mit Internet" : "Unbenannter Ort")))+"</b><small>"+esc((lpPt.addr && lpPt.addr!==lpPt.n ? lpPt.addr+" · " : "")+lpPt.la.toFixed(5)+", "+lpPt.lo.toFixed(5))+"</small></div>";
  if(noTrip()) h += "<div class=\"lpacts\"><button type=\"button\" class=\"btn lpphoto\" data-act=\"lpmerk\">"+ZBM+"Für später merken</button></div>";
  else if(ro) h += "<p class=\"note\">"+(isViewer() ? "Als Beobachter kannst du nichts übernehmen." : "Abgeschlossene Reise: Zum Übernehmen erst „Reise bearbeiten“ wählen.")+"</p>";
  else h += "<div class=\"lpacts\">"+(dayByKey(cur) ? "<button type=\"button\" class=\"btn\" data-act=\"planpick\" data-lp=\"1\">Zum Tagesplan "+esc(dayByKey(cur).lbl)+" hinzufügen</button>" : "")+(dayByKey(cur) && dayLegs(cur).length ? "<button type=\"button\" class=\"btn g\" data-act=\"lpvia\">Als Wegpunkt für die Gehroute</button>" : "")+"<button type=\"button\" class=\"btn"+(dayByKey(cur)?" g":"")+"\" data-act=\"lpwish\">Merken</button>"+(dayByKey(cur) ? "<label class=\"btn g lpphoto\" for=\"cphIn\" data-act=\"lpphoto\">"+LPCAM+"Als Fotospot – Fotos hinzufügen</label>" : "")+"<button type=\"button\" class=\"btn g\" data-act=\"lphotel\">Als Hotel übernehmen</button><button type=\"button\" class=\"btn g lpphoto\" data-act=\"lpmerk\">"+ZBM+"Für später merken</button></div>";
  if(lpPt.off && !ro) h += "<p class=\"note lpoff\">Offline: Fotospot und Fotos bleiben auf dem Gerät und werden hochgeladen, sobald du wieder Internet hast.</p>";
  el.innerHTML = h+"</div>"; el.hidden = false;
}
function lpClose(){ lpPt = null; if(lpMark){ lpMark.remove(); lpMark = null; } closeCatPop(); }
function lpToWish(){
  var p = lpPt; lpClose(); if(!p) return;
  draft = {open:true, n:p.n || "", c:catKeys()[0]||"essen", list:(T().lists[0]||{}).id||"", loc:locStr(p), note:"", addr:p.addr || "", err:""};
  tab = "wish"; renderSheet(); scheduleOverlay(); var wn = $("wName"); if(wn){ wn.focus(); try { wn.select(); } catch(e){} }
}
function lpToDay(){
  var p = lpPt, D = dayByKey(cur); lpClose(); if(!p || !D) return;
  var pid = uid("w"), q = {id:pid, own:1, n:(p.n || p.addr || "Markierter Ort").slice(0,80), c:"sight", list:(T().lists[0]||{}).id||null, note:"", addr:(p.addr||"").slice(0,120), la:p.la, lo:p.lo};
  T().places[pid] = q; plan(pid, cur); tab = "day"; renderAll(); select(pid);
}
// Etappe des Tages, für die ein Punkt den kleinsten Umweg bedeutet (dort ist er sinnvoller Zwischenpunkt)
function bestLegFor(q, k){
  var LG = dayLegs(k || cur), best = -1, bc = Infinity;
  LG.forEach(function(pr, i){ if(!hasLoc(pr[0]) || !hasLoc(pr[1])) return;
    var pts = [pr[0]].concat(legVia(pr[0], pr[1]).map(function(x){ return {la:x[0], lo:x[1]}; }), [pr[1]]), c = Infinity;
    for(var j = 0; j < pts.length-1; j++) c = Math.min(c, dist(pts[j], q) + dist(q, pts[j+1]) - dist(pts[j], pts[j+1]));
    if(c < bc){ bc = c; best = i; } });
  return best;
}
function viaAt(q, k){
  var li = bestLegFor(q, k); if(li < 0){ toast("Kein passender Weg an diesem Tag gefunden.", false); return false; }
  var lp = dayLegs(k || cur)[li];
  addVia(lp[0], lp[1], q); layers.route = true;
  toast("Wegpunkt zwischen „"+(lp[0].n || "Hotel")+"“ und „"+(lp[1].n || "Hotel")+"“ gesetzt · antippen zum Ändern", false);
  return true;
}
function openViaPop(li, vi){
  var lp = dayLegs(cur)[li]; if(!lp) return; var n = legVia(lp[0], lp[1]).length;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Wegpunkt\"><div class=\"pop-head\"><h4>Wegpunkt</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">Lenkt die Route ("+esc(LMNAME[legMode(lp[0], lp[1])] || "Zu Fuß")+") von „"+esc(lp[0].n || "Hotel")+"“ nach „"+esc(lp[1].n || "Hotel")+"“"+(legMode(lp[0], lp[1])==="bike" ? " (Radweg zwischen Abhol- und Abgabestation)" : legMode(lp[0], lp[1])==="walk" || legMode(lp[0], lp[1])==="car" ? "" : " – sie führt durch jeden Wegpunkt, mit eigener Verbindung je Abschnitt")+".</p><div class=\"pop-list addlist\">"+
    "<button type=\"button\" data-act=\"viadel\" data-leg=\""+li+"\" data-vi=\""+vi+"\" class=\"del\"><span class=\"ai warn\">"+ic("del")+"</span><span class=\"dt\"><b>Wegpunkt löschen</b></span></button>"+
    (n > 1 ? "<button type=\"button\" data-act=\"viaclear\" data-leg=\""+li+"\"><span class=\"ai\">"+VIAICO+"</span><span class=\"dt\"><b>Alle "+n+" Wegpunkte dieser Etappe löschen</b></span></button>" : "")+
    "<button type=\"button\" data-act=\"viamovepick\" data-leg=\""+li+"\" data-vi=\""+vi+"\"><span class=\"ai\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 7h11l-3-3M16 13H5l3 3\"/></svg></span><span class=\"dt\"><b>Andere Strecke zuordnen …</b><small>Die beiden Punkte aus dem Tagesplan wählen</small></span></button>"+
    "<button type=\"button\" data-act=\"viaedit\" data-leg=\""+li+"\"><span class=\"ai\">"+VIAICO+"</span><span class=\"dt\"><b>Wegpunkte bearbeiten</b><small>weitere setzen oder entfernen</small></span></button></div></div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
var VM2 = null;
/* Stoppnummer wie auf der Karte: Hotel-Zwischenstopps zählen nicht mit */
function stopNo(id, k){ var n = 0, r = 0; ord(k || cur).forEach(function(x){ var p = P(x); if(p && (p.k==="hotel" || p.k==="slot")) return; n++; if(x===id) r = n; }); return r; }
function openViaMove2(li, vi, first){
  var LG = dayLegs(cur); if(!LG[li]) return; VM2 = {li:li, vi:vi, first:first==null ? null : first};
  var nodes = [LG[0][0]].concat(LG.map(function(pr){ return pr[1]; })), D = dayByKey(cur), f = VM2.first;
  var cA = li, cB = li + 1;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Wegpunkt zuordnen\"><div class=\"pop-head\"><h4>Wegpunkt zuordnen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">"+(f==null ? "Tippe auf die beiden Punkte, zwischen denen der Wegpunkt liegen soll." : "„"+esc(nodes[f].n || "Hotel")+"“ gewählt – jetzt den Punkt davor oder danach antippen.")+"</p><div class=\"pop-list addlist vm2\">";
  nodes.forEach(function(n, i){
    var isH = n.id!=="me" && (!n.id || n.k==="hotel" || (T().hotels||[]).some(function(x){ return x.id===n.id; })), on = f===i, near = f!=null && Math.abs(f - i)===1, off = f!=null && !on && !near, curr = (i===cA || i===cB) && f==null;
    var badge = n.id==="me" ? "<span class=\"ai vm2-n vm2-me\"><svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><path d=\"M17.5 2.5 2.8 8.6l6.3 2.3 2.3 6.3z\"/></svg></span>" : isH ? "<span class=\"ai vm2-n hs\">H</span>" : "<span class=\"ai vm2-n\" style=\"background:"+(D ? dayColor(D) : "var(--accent)")+"\">"+(stopNo(n.id) || i)+"</span>";
    h += "<button type=\"button\" data-act=\"vm2pick\" data-i=\""+i+"\" class=\""+(on ? "vm2-on" : "")+(off ? " vm2-off" : "")+(near ? " vm2-near" : "")+"\""+(off ? " aria-disabled=\"true\"" : "")+">"+badge+"<span class=\"dt\"><b>"+esc(n.n || "Hotel")+"</b>"+(curr ? "<small>aktuell zugeordnet</small>" : on ? "<small>erster Punkt</small>" : near ? "<small>antippen zum Zuordnen</small>" : "")+"</span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>";
    if(i < nodes.length - 1) h += "<div class=\"vm2-leg"+((f==null && i===li) || (f!=null && (i===f || i===f-1)) ? " hi" : "")+"\"></div>";
  });
  h += "</div></div>"; catKeep(h);
}
function vm2Pick(i){
  if(!VM2) return; var LG = dayLegs(cur), f = VM2.first;
  if(f==null || f===i){ openViaMove2(VM2.li, VM2.vi, f===i ? null : i); return; }
  if(Math.abs(f - i)!==1){ openViaMove2(VM2.li, VM2.vi, i); return; }
  var to = Math.min(f, i), from = LG[VM2.li], dest = LG[to]; if(!dest){ closeCatPop(); return; }
  if(!hasLoc(dest[0]) || !hasLoc(dest[1])){ toast("Zwischen diesen Punkten gibt es keinen Fußweg.", false); return; }
  if(to!==VM2.li && from){ var mv = legVia(from[0], from[1]).slice(), mq = mv.splice(VM2.vi, 1)[0]; if(mq){ setLegVia(from[0], from[1], mv); addVia(dest[0], dest[1], {la:mq[0], lo:mq[1]}); } }
  closeCatPop(); VM2 = null; layers.route = true; renderSheet(); scheduleOverlay();
  toast("Wegpunkt liegt jetzt zwischen „"+(dest[0].n || "Hotel")+"“ und „"+(dest[1].n || "Hotel")+"“", false);
}
function lpToVia(){
  var p = lpPt; lpClose(); if(!p || !dayByKey(cur)) return;
  if(viaAt({la:p.la, lo:p.lo})){ tab = "day"; renderAll(); scheduleOverlay(); }
}
// geplanten Stopp in einen Wegpunkt umwandeln: verlässt den Tagesplan, lenkt nur noch den Fußweg
function stopToVia(id){
  var p = P(id), k = dayOf(id); if(!p || !k || !hasLoc(p)) return;
  undoSnap = snapshot();
  var t = T(), q = {la:p.la, lo:p.lo};
  t.order[k] = ord(k).filter(function(x){ return x!==id; }); delete t.done[id]; if(t.times) delete t.times[id];
  var bare = !noteOf(id) && !photosAll(id).length && !(CMTS[id]||[]).length && !rateOf(id);
  if(p.of || (bare && (p.k==="spot" || !p.note))){ delete t.places[id]; }
  if(k!==cur) cur = k; dirty();
  viaAt(q, k); sel = null; save(); renderAll(); scheduleOverlay();
}
function lpToHotel(){
  var p = lpPt; lpClose(); if(!p) return; toHotel(p);
}
/* Unterkunftsliste: gewählte Unterkunft wird Hotel der Reise (Zeitraum im Reise-Fenster prüfen) */
// „Als Unterkunft vormerken“ nur für Unterkünfte (Kategorie aus OSM tourism=hotel/hostel/…) und selbst gesetzte Orte (z. B. Ferienwohnung); bereits markierte bleiben umschaltbar
/* Auch eine Adresse kann eine Unterkunft sein (Ferdinand 11.12.2026): Adresse = eigener Punkt, ohne Ortsart (nur „Sehenswert“ ohne
   OSM-Klasse) oder Name mit Hausnummer. Parks, Lokale usw. bieten es weiterhin nicht an. */
function adrLike(q){ return !!q && hasLoc(q) && (!!q.own || (q.c==="sight" && !q.cls && !q.gid) || /\d/.test(q.n||"")); }
function canStay(p){ return !!p && p.k!=="photo" && p.k!=="slot" && !p.of && (p.c==="hotel" || !!p.own || adrLike(p)); }
function stayHotel(pid){ return (T().hotels||[]).filter(function(h){ return h.src===pid; })[0] || null; }
function stayToHotel(pid){ var p = P(pid); if(!p || !hasLoc(p)){ toast("Für diese Unterkunft fehlt die Lage auf der Karte", false); return; } closeJpMore(); closeJPop(); toHotel(p, pid); }
function stayMark(pid){ var p = T().places[pid]; if(!p) return; closeJpMore();
  if(p.c==="hotel"){ p.c = CATNAME[p.c0] && p.c0!=="hotel" ? p.c0 : "sight"; delete p.c0; } else { p.c0 = p.c; p.c = "hotel"; }
  save(); renderAll(); toast(p.c==="hotel" ? "„"+p.n+"“ steht jetzt in der Unterkunftsliste" : "„"+p.n+"“ ist keine Unterkunft mehr", false); }
/* ---------- Unterkünfte: eigener Reiter (Nächte, gebucht, Lücken, Kandidaten) ----------
   Gebucht = T().hotels (from = Check-in-Tag, to = Check-out-Tag, ci/co = Uhrzeit); Kandidaten = Orte mit Kategorie Unterkunft.
   Preis, Buchungsnummer und Link stehen in T().stayB[id] (privat: nur Besitzer und Mitreisende) */
var STAYCOL = ["#5B7FA8","#8A9A7A","#A8875B","#8A6FA8","#5B9AA8","#A86F7A"];
var staySort = /^(rate|price|dist)$/.test(lsGet("rp-staysort")||"") ? lsGet("rp-staysort") : "rate", STAY = null;
function stayTime(h, k){ return h && typeof h[k]==="string" && /^\d\d:\d\d$/.test(h[k]) ? h[k] : ""; }
function stayB(id){ var o = T().stayB; return (o && o[id]) || {}; }
function stayHotels(){ return (T().hotels||[]).slice().sort(function(a, b){ return (a.from||"").localeCompare(b.from||""); }); }
function stayCol(h){ var i = stayHotels().indexOf(h); return STAYCOL[(i < 0 ? 0 : i) % STAYCOL.length]; }
function stayNights(){ var ds = days(); return ds.slice(0, -1); } // Nacht k = von Tag k auf den nächsten
function nightAny(k){ return stayHotels().filter(function(h){ return h.from<=k && k<h.to; })[0] || null; }
function nCount(a, b){ var x = parseD(a), y = parseD(b); return x && y ? Math.round((y - x)/864e5) : 0; }
function nLbl(n){ return n+(n===1 ? " Nacht" : " Nächte"); }
function dLbl(k){ var D = dayByKey(k), d = parseD(k); return D ? D.wd+" "+shortD(k) : d ? WD[d.getUTCDay()]+" "+shortD(k) : k; }
function nextKey(k){ var d = parseD(k); return d ? new Date(d.getTime() + 864e5).toISOString().slice(0, 10) : k; }
function stayGaps(){ var out = [], g = null;
  stayNights().forEach(function(D){ if(nightAny(D.key) || nightWay(D.key)){ g = null; return; } if(g) g.to = nextKey(D.key); else out.push(g = {from:D.key, to:nextKey(D.key)}); });
  return out; }
function stayCands(){ var t = T(); return Object.keys(t.places).map(P).filter(function(p){ return p && p.c==="hotel" && !p.of && p.k!=="hotel" && !p.park && !stayHotel(p.id); }); }
/* Roadtrip (Ferdinand 11.12.2026): gemerkte Unterkunft gehört zu einem Ziel der Reise (p.zo = orte[].id). Beim Merken ist das
   nächstgelegene Ziel vorgewählt und änderbar; Planer › Unterkünfte gruppiert die Kandidaten nach Ziel, km zu diesem Ziel.
   Ohne zo (alte Kandidaten) gilt das nächstgelegene Ziel. Kommt ein Ziel hinzu, bleiben Gemerkte beim bisherigen Ziel (tripSave). */
function stayZNear(q){ var zs = zDated(), best = null, bd = Infinity; if(!zs.length) return null; if(!q || !hasLoc(q)) return zs[0];
  zs.forEach(function(o){ var d = dist(o, q); if(d < bd){ bd = d; best = o; } }); return best; }
function stayZOf(p){ if(!zMulti()) return null; var z = p && p.zo && zDated().filter(function(o){ return o.id===p.zo; })[0]; return z || stayZNear(p); }
function stayZSet(pid, zid){ var p = T().places[pid]; if(!p) return; if(zid) p.zo = zid; else if(!p.zo){ var o = (T().orte||[]).filter(function(x){ return x && x.id; })[0]; if(o) p.zo = o.id; } }
/* Nächte des Ziels (Check-in am ersten Tag, Check-out am Wechseltag), auf die Reise begrenzt */
function stayZRange(z){ var ns = stayNights(); if(!z || !ns.length) return null; var a = ns[0].key, b = nextKey(ns[ns.length-1].key);
  var f = z.from && z.from > a ? z.from : a, to = z.to && z.to < b ? z.to : b; return to > f ? {from:f, to:to} : null; }
function stayRef(){ var pts = []; days().forEach(function(D){ routePts(D.key).forEach(function(p){ if(p.k!=="hotel" && p.c!=="hotel") pts.push(p); }); });
  if(!pts.length) pts = (T().orte||[]).filter(hasLoc); if(!pts.length) return null;
  var la = 0, lo = 0; pts.forEach(function(p){ la += p.la; lo += p.lo; }); return {la:la/pts.length, lo:lo/pts.length}; }
function stayRateIdx(id){ var v = rateOf(id), i = -1; RATES.forEach(function(r, j){ if(r[0]===v) i = j; }); return i < 0 ? 99 : i; }
function stayPrice(id){ var v = parseFloat(String(stayB(id).pr||"").replace(",", ".")); return isFinite(v) && v > 0 ? v : 0; }
function stayCount(){ return (T().hotels||[]).length + stayCands().length; }
/* Booking.com: Suche nach Name + Ort mit Reisedaten und Personen (ohne Schnittstelle, Preise sieht man erst dort) */
function stayPers(){ var m = META[S.cur], vw = (m && m.viewers) || []; return Math.max(1, ((m && m.members) || []).filter(function(u){ return vw.indexOf(u) < 0; }).length); }
function bkUrl(x, f, to){ var a = String(x.addr||"").split(",").map(function(v){ return v.trim(); }).filter(Boolean), q = [String(x.n||"").trim()].concat(a.length > 1 ? [a[a.length-1]] : []).filter(Boolean).join(", ");
  var u = "https://www.booking.com/searchresults.html?ss="+encodeURIComponent(q);
  if(parseD(f) && parseD(to) && to > f) u += "&checkin="+f+"&checkout="+to;
  return u+"&group_adults="+stayPers()+"&no_rooms=1&group_children=0"; }
function bkFor(o){ var t = T(), g = stayGaps()[0];
  if(o.h){ var H = hotelById(o.h); return H ? bkUrl(H, H.from, H.to) : ""; }
  var p = o.pid && P(o.pid); if(!p) return "";
  return t.opt ? bkUrl(p, "", "") : bkUrl(p, g ? g.from : t.start, g ? g.to : t.end); }
function bkBtn(attr){ return "<button type=\"button\" class=\"sc-x\" data-act=\"staybk\" "+attr+" aria-label=\"Bei Booking.com ansehen\" title=\"Bei Booking.com ansehen\">"+ic("ext")+"</button>"; }
function renderStay(){
  var t = T(), RO = isRO(), ns = stayNights(), hs = stayHotels(), h = "<div class=\"stay\">";
  if(!RO) h += "<div class=\"wtop stay-top\"><div class=\"stay-tt\"><b>Unterkünfte</b><small>"+(t.opt ? "Option ohne Termin" : rangeLabel(t.start, t.end))+"</small></div><button type=\"button\" class=\"wadd\" data-act=\"stayadd\" aria-label=\"Unterkunft suchen\" title=\"Unterkunft suchen\">+</button></div>";
  if(ns.length){
    var nb = 0; h += "<div class=\"sn-bar\" role=\"list\" aria-label=\"Nächte\">"+ns.map(function(D){ var H = nightAny(D.key); if(H) nb++;
      return "<button type=\"button\" role=\"listitem\" class=\"sn"+(H ? "" : " gap")+"\" data-act=\"staynight\" data-k=\""+D.key+"\""+(H ? " style=\"--sc:"+stayCol(H)+"\"" : "")+" title=\""+esc(D.lbl+(H ? ": "+H.n : ": noch offen"))+"\"><i></i><small>"+esc(D.wd)+"</small></button>"; }).join("")+"</div>";
    var gs = stayGaps();
    h += "<p class=\"sn-leg\">"+nb+" von "+ns.length+(ns.length===1 ? " Nacht" : " Nächten")+" gebucht"+(gs.length ? " · "+gs.map(function(g){ return dLbl(g.from)+(nCount(g.from, g.to) > 1 ? "–"+dLbl(g.to) : ""); }).join(", ")+" noch offen" : "")+"</p>";
  }
  // Gebucht, dazwischen die offenen Nächte in zeitlicher Reihenfolge
  var rows = hs.map(function(x){ return {k:x.from||"", h:x}; }).concat(ns.length ? stayGaps().map(function(g){ return {k:g.from, g:g}; }) : []).sort(function(a, b){ return a.k.localeCompare(b.k) || (a.g ? 1 : -1); });
  h += "<div class=\"nt-sec\">Gebucht</div>";
  if(!rows.length) h += "<p class=\"note\">"+(t.opt ? "Sobald die Reise einen Termin hat, planst du hier die Nächte." : "Noch keine Unterkunft gebucht.")+"</p>";
  rows.forEach(function(r){
    if(r.g){ var n = nCount(r.g.from, r.g.to);
      h += "<div class=\"sgap\"><span>"+esc(dLbl(r.g.from)+" → "+dLbl(r.g.to))+": noch keine Unterkunft<small>"+nLbl(n)+"</small></span>"+(RO ? "" : "<button type=\"button\" class=\"btn g s\" data-act=\"staygap\" data-f=\""+r.g.from+"\" data-t=\""+r.g.to+"\">Wählen</button>")+"</div>"; return; }
    var x = r.h, n2 = nCount(x.from, x.to), ci = stayTime(x, "ci"), co = stayTime(x, "co"), b = RO ? {} : stayB(x.id), pr = !RO && stayPrice(x.id);
    var sub2 = [ci ? "Check-in "+ci : "", co ? "Check-out "+co : "", b.nr ? "Buchung "+b.nr : "", pr ? "ca. "+String(pr).replace(".", ",")+" € / Nacht" : ""].filter(Boolean).join(" · ");
    h += "<div class=\"scard\"><button type=\"button\" class=\"sc-m\" data-act=\"stayedit\" data-h=\""+esc(x.id)+"\"><span class=\"sc-ic\" style=\"--sc:"+stayCol(x)+"\">"+icon("hotel")+"</span><span class=\"sc-t\"><b>"+esc(x.n)+"</b><small>"+esc(dLbl(x.from)+" – "+dLbl(x.to)+" · "+nLbl(n2))+"</small>"+(sub2 ? "<small>"+esc(sub2)+"</small>" : "")+"</span></button>"+
      (RO ? "" : bkBtn("data-h=\""+esc(x.id)+"\""))+(hasLoc(x) ? "<button type=\"button\" class=\"sc-x\" data-act=\"stayshow\" data-h=\""+esc(x.id)+"\" aria-label=\"Auf der Karte zeigen\" title=\"Auf der Karte zeigen\">"+ic("map")+"</button>" : "")+"</div>";
  });
  if(!RO){
    var cs = stayCands(), ref = stayRef();
    h += "<div class=\"nt-sec\">Kandidaten</div>";
    if(cs.length > 1) h += "<div class=\"fchips stay-sort\" role=\"group\" aria-label=\"Sortieren\">"+[["rate","Bewertung"],["price","Preis"],["dist","Lage"]].filter(function(o){ return o[0]!=="dist" || ref; }).map(function(o){ return "<button type=\"button\" class=\"fchip"+(staySort===o[0]?" on":"")+"\" data-act=\"staysort\" data-v=\""+o[0]+"\" aria-pressed=\""+(staySort===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</div>";
    var zm = zMulti(), zs = zm ? zDated() : [], zOf = function(p){ return zm ? stayZOf(p) : null; }, rOf = function(p){ return zOf(p) || ref; };
    var key = function(p){ var r = rOf(p); return staySort==="price" ? (stayPrice(p.id) || 1e9) : staySort==="dist" && r && hasLoc(p) ? dist(p, r) : staySort==="dist" ? 1e12 : stayRateIdx(p.id); };
    var zi = function(p){ var z = zOf(p); return z ? zs.indexOf(z) : -1; };
    cs.sort(function(a, b){ return zi(a) - zi(b) || key(a) - key(b) || (a.n||"").localeCompare(b.n||"", "de"); });
    var zLast = null;
    if(!cs.length) h += "<p class=\"note\">Noch keine Kandidaten. Mit + suchst du eine Unterkunft; im Ort-Menü kannst du auch „Als Unterkunft vormerken“ wählen.</p>";
    cs.forEach(function(p){
      var z = zOf(p); if(zm && z && z!==zLast){ zLast = z; h += "<div class=\"stay-zh\" data-zo=\""+esc(z.id)+"\">"+esc(z.n)+"</div>"; }
      var r0 = rateDef(rateOf(p.id)), pr2 = stayPrice(p.id), sub = [r0 ? r0[1] : "", pr2 ? "ca. "+String(pr2).replace(".", ",")+" € / Nacht" : "", z && hasLoc(p) ? fmtDist(dist(p, z))+" zu "+z.n : ref && hasLoc(p) ? fmtDist(dist(p, ref))+" zu den Zielen" : ""].filter(Boolean).join(" · ");
      h += "<div class=\"scard cand\" data-pid=\""+p.id+"\"><button type=\"button\" class=\"sc-m\" data-act=\"stayplace\" data-pid=\""+p.id+"\"><span class=\"sc-ic\">"+icon("hotel")+"</span><span class=\"sc-t\"><b>"+esc(p.n)+"</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</span></button>"+bkBtn("data-pid=\""+p.id+"\"")+
        (ns.length ? "<button type=\"button\" class=\"btn s\" data-act=\"staybook\" data-pid=\""+p.id+"\">Einplanen</button>" : "")+"</div>";
    });
  }
  return h+"</div>";
}
/* Pop-up: einplanen bzw. Aufenthalt bearbeiten */
function stayOpen(o){
  var t = T(), ns = stayNights(); if(!ns.length) return; if(!$("catPop").hidden) closeCatPop(); closeJpMore();
  var g = stayGaps()[0], f0 = o.f || (g ? g.from : t.start), t0 = o.t || (g ? g.to : t.end);
  if(o.hid){ var H = (t.hotels||[]).filter(function(x){ return x.id===o.hid; })[0]; if(!H) return; var b = stayB(H.id);
    STAY = {hid:H.id, n:H.n, from:H.from, to:H.to, ci:H.ci||"", co:H.co||"", pr:b.pr||"", nr:b.nr||"", url:b.url||"", err:""}; }
  else if(o.pid){ var p = P(o.pid); if(!p || !hasLoc(p)){ toast("Für diese Unterkunft fehlt die Lage auf der Karte", false); return; } var b2 = stayB(p.id);
    STAY = {pid:p.id, n:p.n, from:f0, to:t0, ci:"", co:"", pr:b2.pr||"", nr:"", url:"", err:""}; }
  else if(o.poi){ var q = o.poi, ex = poiExisting(q); ex = ex && rootOf(ex);
    if(ex && P(ex) && hasLoc(P(ex))){ var eh = stayHotel(ex); if(eh){ stayOpen({hid:eh.id}); return; } stayOpen({pid:ex, f:o.f, t:o.t}); return; }
    STAY = {pt:{la:q.la, lo:q.lo, addr:q.addr||""}, poi:{n:q.n, c:q.c, la:q.la, lo:q.lo, addr:q.addr||"", zr:q.zr||"", gk:gK(q)}, n:q.n||"", from:f0, to:t0, ci:"", co:"", pr:"", nr:"", url:"", err:""}; }
  else if(o.pt){ STAY = {pt:{la:o.pt.la, lo:o.pt.lo, addr:o.pt.addr||""}, n:o.pt.n||"", from:f0, to:t0, ci:"", co:"", pr:"", nr:"", url:"", err:""}; }
  else return;
  if(!STAY.hid && zMulti()){ var zz = STAY.pid ? stayZOf(P(STAY.pid)) : stayZNear(STAY.pt); if(zz){ STAY.zo = zz.id;
      if(!o.f){ var zr = stayZRange(zz); if(zr){ STAY.from = zr.from; STAY.to = zr.to; } } } }
  if(STAY.to <= STAY.from) STAY.to = nextKey(STAY.from);
  renderStayPop(true);
}
var STAYF = [["ci","syCi","Check-in","time",5],["co","syCo","Check-out","time",5],["pr","syPr","€ pro Nacht","text",12],["nr","syNr","Buchungsnummer","text",80],["url","syUrl","Link","url",500]];
function stayKeep(){ if(!STAY || STAY.z!=null) return; var n = $("syN"); if(n) STAY.n = n.value; STAYF.forEach(function(x){ var e = $(x[1]); if(e) STAY[x[0]] = e.value; }); }
/* Unterkunft einplanen/bearbeiten als Bereich von unten – Entwurf B „Nächte als Leiste“ (Ferdinand 11.12.2026):
   Reisetage als Pastell-Tageskreise in einer Leiste, ein weißes Band zeigt die Nächte (Enden ziehen oder Tag antippen), andere Unterkünfte
   als grauer Strich darunter; Check-in/Check-out mit Uhrzeit-Kapsel; Buchungsdaten einklappbar; Hauptknopf „n Nächte einplanen“ unten
   über die volle Breite, darunter „Nur zur Auswahl merken“ (gemerkt = zur Auswahl, Kandidat der Reise). Danach zeigt derselbe Bereich
   die Liste „Zur Auswahl“. Griff, Titel mittig, × rechts; fährt mit der Feder ein, lässt sich nach unten wegwischen (WEG). */
function stayNum(v){ var n = parseFloat(String(v||"").replace(/\s/g, "").replace(",", ".")); return isFinite(n) && n > 0 ? n : 0; }
function stayEur(n){ return "€ "+(Math.round(n*100)/100).toLocaleString("de-DE", {maximumFractionDigits:2}); }
function stayMerkt(){ var s = STAY; if(!s || s.hid) return false; var p = s.pid && P(s.pid); return !!(p && p.c==="hotel" && !p.park); }
function stayListHTML(){
  var s = STAY, cs = stayCands(), ns = stayNights().length;
  var h = shHead(shBtn("stayclose"), "Zur Auswahl", cs.length===1 ? "1 Unterkunft · noch nicht eingeplant" : cs.length+" Unterkünfte · noch nicht eingeplant", "")+"<div class=\"plh-b stay-b\"><div class=\"ag-grp sy-cands\">";
  cs.sort(function(a, b){ return (b.id===s.pid) - (a.id===s.pid); }).forEach(function(p){ var pr = stayNum(stayB(p.id).pr), me = p.id===s.pid;
    h += "<div class=\"sy-cand"+(me ? " me" : "")+"\" data-pid=\""+p.id+"\"><span class=\"sy-ic\">"+icon("hotel")+"</span><span class=\"sy-ct\"><b>"+esc(p.n)+"</b><small>"+esc([me ? "Gerade gemerkt" : "", (stayZOf(p)||{}).n||"", pr ? stayEur(pr)+(me ? "" : " pro Nacht") : ""].filter(Boolean).join(" · ") || p.addr || "Unterkunft")+"</small></span>"+
      (me ? "<span class=\"sy-ok\" aria-label=\"Gemerkt\">"+ic("ok")+"</span>" : "")+
      (ns ? "<button type=\"button\" class=\"sy-cb\" data-act=\"staybook\" data-pid=\""+p.id+"\">Einplanen</button>" : "")+"</div>"; });
  h += "</div><p class=\"sy-note\">"+ic("info", "ii")+"<span>„Einplanen“ legt die Nächte fest. Die anderen bleiben zur Auswahl, bis du sie entfernst.</span></p></div>";
  return "<div class=\"ag-card sh-card staypop sylist\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Zur Auswahl\">"+h+"</div></div>";
}
function stayPopHTML(){
  var s = STAY; if(s.z!=null) return stayZHTML(); if(s.list) return stayListHTML();
  var ds = days(), ed = !!s.hid, n = nCount(s.from, s.to), pr = stayNum(s.pr);
  var go = "<button type=\"button\" class=\"sh-go\" data-act=\"staysave\">"+(ed ? "Speichern" : nLbl(n)+" einplanen")+"</button>"+
    (ed ? "<button type=\"button\" class=\"sy-sub warn\" data-act=\"stayunbook\">Nicht mehr gebucht</button>"
      : "<button type=\"button\" class=\"sy-sub\" data-act=\"staymerk\">"+ic("save", "ii")+"<span>Nur zur Auswahl merken</span></button>");
  var h = shHead(shBtn("stayclose"), ed ? "Aufenthalt" : "Unterkunft einplanen", s.pt && !s.poi ? "" : esc(s.n), go)+"<div class=\"plh-b stay-b\">";
  if(s.pt && !s.poi) h += "<div class=\"ag-grp zform\"><label class=\"tf-row\"><span>Name</span><input type=\"text\" id=\"syN\" value=\""+esc(s.n)+"\" maxlength=\"80\" placeholder=\"z. B. Ferienwohnung\" autocomplete=\"off\"></label></div>";
  if(!ed && s.zo && zMulti()) h += "<div class=\"nt-sec\">Ziel</div><div class=\"fchips sy-zo\" role=\"group\" aria-label=\"Ziel\">"+zDated().map(function(o){ var on = o.id===s.zo;
    return "<button type=\"button\" class=\"fchip"+(on ? " on" : "")+"\" data-act=\"stayzo\" data-v=\""+esc(o.id)+"\" aria-pressed=\""+on+"\">"+esc(o.n)+"</button>"; }).join("")+"</div>";
  // Nächte als Leiste: Tageskreise, Band = Nächte, Strich = andere Unterkunft
  var oth = (T().hotels||[]).filter(function(x){ return x.id!==s.hid; });
  h += "<div class=\"nt-sec sy-n\">Nächte · "+n+"<small> · Enden ziehen oder Tag antippen</small></div><div class=\"sy-strip\" role=\"group\" aria-label=\"Nächte wählen\">"+ds.map(function(D, i){
    var k = D.key, inR = k >= s.from && k <= s.to, end = k===s.from || k===s.to, busy = oth.some(function(x){ return x.from <= k && k < x.to; }),
      bl = inR && k!==s.from ? " bl" : "", br = inR && k!==s.to ? " br" : "";
    return "<button type=\"button\" class=\"sy-d"+(inR ? " in" : "")+(end ? " end" : "")+bl+br+(busy ? " busy" : "")+"\" data-act=\"stayday\" data-d=\""+k+"\" aria-pressed=\""+inR+"\" aria-label=\""+esc(dLbl(k))+(k===s.from ? ", Check-in" : k===s.to ? ", Check-out" : "")+"\">"+
      "<small>"+esc(D.wd)+"</small><i style=\"--dc:"+dayColor(D)+"\">"+(i+1)+"</i><small>"+esc(shortD(k))+"</small></button>"; }).join("")+"</div>";
  var ov = oth.filter(function(x){ return x.from < s.to && s.from < x.to; });
  h += ov.length ? "<p class=\"sy-note stay-ov\">"+ic("info", "ii")+"<span>"+esc(shortD(ov[0].from > s.from ? ov[0].from : s.from)+"–"+shortD(ov[0].to < s.to ? ov[0].to : s.to))+" ist schon „"+esc(ov[0].n)+"“ eingeplant.</span></p>"
    : oth.length ? "<p class=\"sy-note\">"+ic("ok", "ii")+"<span>Keine Überschneidung.</span></p>" : "";
  // Check-in / Check-out mit Uhrzeit-Kapsel (natives Uhrzeit-Rad)
  var tc = function(k, lbl, d){ var f = STAYF[k==="ci" ? 0 : 1], v = s[k]||"";
    return "<div class=\"sy-io\"><small>"+lbl+"</small><div><b>"+esc(dLbl(d))+"</b><label class=\"sy-tc"+(v ? " on" : "")+"\">"+ic("clock", "ii")+"<span>"+(v ? esc(v) : "Uhrzeit")+"</span>"+
      "<input type=\"time\" id=\""+f[1]+"\" value=\""+esc(v)+"\" aria-label=\""+lbl+"-Uhrzeit\"></label></div></div>"; };
  h += "<div class=\"ag-grp sy-ios\">"+tc("ci", "Check-in", s.from)+tc("co", "Check-out", s.to)+"</div>";
  // Buchungsdaten (einklappbar) + Booking.com
  var filled = [s.pr, s.nr, s.url].some(function(v){ return String(v||"").trim(); }), o = !!s.bk;
  h += "<div class=\"ag-grp sy-bkg\"><button type=\"button\" class=\"sy-row\" data-act=\"stayrow\" aria-expanded=\""+o+"\"><span class=\"sy-ic\">"+ic("lock")+"</span><span class=\"sy-rt\"><b>Buchungsdaten</b><small>Nur für Mitreisende · "+
    (pr && n ? esc(stayEur(pr*n))+" gesamt" : filled ? "eingetragen" : "noch leer")+"</small></span><em class=\"sy-chv"+(o ? " up" : "")+"\" aria-hidden=\"true\">"+ic("chev")+"</em></button>";
  if(o){ var fld = function(x, cls){ return "<label class=\"sy-f"+(cls||"")+"\"><span>"+x[2]+"</span><input type=\""+x[3]+"\" id=\""+x[1]+"\" value=\""+esc(s[x[0]]||"")+"\" maxlength=\""+x[4]+"\""+
      (x[0]==="pr" ? " inputmode=\"decimal\" placeholder=\"z. B. 240\"" : x[0]==="url" ? " placeholder=\"https://…\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"" : " placeholder=\"optional\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"")+" autocomplete=\"off\"></label>"; };
    h += "<div class=\"sy-bk\"><div class=\"sy-two\">"+fld(STAYF[2])+fld(STAYF[3])+"</div>"+fld(STAYF[4])+"</div>"; }
  h += "<button type=\"button\" class=\"sy-row\" data-act=\"staybkpop\"><span class=\"sy-ic\">"+ic("ext")+"</span><span class=\"sy-rt\"><b>Bei Booking.com ansehen</b></span><em class=\"chev\" aria-hidden=\"true\">›</em></button></div>";
  if(ed){ var H = hotelById(s.hid), src = H && H.src && T().places[H.src];
    if(src) h += "<div class=\"ag-grp sy-bkg\"><button type=\"button\" class=\"sy-row\" data-act=\"stayplace\" data-pid=\""+src.id+"\"><span class=\"sy-ic\">"+ic("camera")+"</span><span class=\"sy-rt\"><b>Fotos, Bewertung, Notiz</b></span><em class=\"chev\" aria-hidden=\"true\">›</em></button></div>"; }
  if(s.err) h += "<p class=\"err\" role=\"alert\">"+esc(s.err)+"</p>";
  return "<div class=\"ag-card sh-card staypop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Unterkunft\">"+h+"</div></div>";
}
function stayZo(id){ if(!STAY) return; stayKeep(); var z = zDated().filter(function(o){ return o.id===id; })[0]; if(!z) return; STAY.zo = z.id;
  var zr = stayZRange(z); if(zr){ STAY.from = zr.from; STAY.to = zr.to; } STAY.err = ""; renderStayPop(); }
function stayRow(){ if(!STAY) return; stayKeep(); STAY.bk = !STAY.bk; STAY.err = ""; renderStayPop(); }
/* Tag antippen: vor dem Check-in oder näher am Anfang → neuer Check-in, sonst neuer Check-out (mindestens eine Nacht) */
function stayDay(d){ if(!STAY) return; stayKeep(); var s = STAY, ds = days().map(function(D){ return D.key; }), last = ds[ds.length-1];
  var i = ds.indexOf(d), a = ds.indexOf(s.from), b = ds.indexOf(s.to); if(i < 0) return;
  if(i < a || (i <= b && i - a < b - i)) s.from = d; else s.to = d;
  if(s.to <= s.from){ if(s.from >= last){ s.from = ds[ds.length-2]; s.to = last; } else s.to = nextKey(s.from); }
  s.err = ""; renderStayPop(); }
function stayDayEnd(which, d){ if(!STAY) return; var s = STAY;
  if(which==="from"){ if(d >= s.to || d===s.from) return; s.from = d; } else { if(d <= s.from || d===s.to) return; s.to = d; }
  stayPaint(); }
/* Während des Ziehens nur Klassen und Texte anpassen, nicht neu zeichnen (der Finger bleibt auf seinem Element) */
function stayPaint(){ var s = STAY, el = $("stayPop"); if(!s || !el) return;
  el.querySelectorAll(".sy-d").forEach(function(b){ var k = b.getAttribute("data-d"), inR = k >= s.from && k <= s.to;
    b.classList.toggle("in", inR); b.classList.toggle("end", k===s.from || k===s.to); b.classList.toggle("bl", inR && k!==s.from); b.classList.toggle("br", inR && k!==s.to); b.setAttribute("aria-pressed", inR); });
  var n = nCount(s.from, s.to), sec = el.querySelector(".nt-sec.sy-n"), go = el.querySelector(".sh-go"), io = el.querySelectorAll(".sy-io b");
  if(sec && sec.firstChild) sec.firstChild.nodeValue = "Nächte · "+n; if(go && !s.hid) go.textContent = nLbl(n)+" einplanen";
  if(io[0]) io[0].textContent = dLbl(s.from); if(io[1]) io[1].textContent = dLbl(s.to); }
/* Enden des Bands ziehen: Finger auf Check-in/Check-out-Kreis, der Tag unter dem Finger wird das neue Ende (Leiste scrollt dabei nicht) */
document.addEventListener("pointerdown", function(e){
  var b = e.target.closest && e.target.closest("#stayPop .sy-d.end"); if(!b || !STAY) return; stayKeep();
  var which = b.getAttribute("data-d")===STAY.from ? "from" : "to", moved = false, x0 = e.clientX;
  function mv(ev){ if(Math.abs(ev.clientX - x0) > 6) moved = true; if(!moved) return; ev.preventDefault();
    var el = document.elementFromPoint(ev.clientX, ev.clientY), d = el && el.closest && el.closest("#stayPop .sy-d"); if(d) stayDayEnd(which, d.getAttribute("data-d")); }
  function up(){ document.removeEventListener("pointermove", mv); document.removeEventListener("pointerup", up); document.removeEventListener("pointercancel", up);
    if(moved){ STAYDRAG = Date.now(); renderStayPop(); } }
  document.addEventListener("pointermove", mv, {passive:false}); document.addEventListener("pointerup", up); document.addEventListener("pointercancel", up);
}, true);
var STAYDRAG = 0;
/* Merken = zur Auswahl: die Unterkunft wird Ort der Reise mit Kategorie Unterkunft (Kandidat), ohne Nächte (Ferdinand 11.12.2026) */
function stayMerk(){
  if(!STAY || STAY.hid) return; stayKeep(); var s = STAY, t = T();
  if(s.pid){ var p = t.places[s.pid]; if(!p) return; if(p.c!=="hotel"){ p.c0 = p.c; p.c = "hotel"; } if(p.park) delete p.park; }
  else if(s.poi){ s.pid = stayPoiPlace(s.poi); s.poi = null; s.pt = null; }
  else if(s.pt){ if(!(s.n||"").trim()){ s.err = "Bitte gib einen Namen ein."; renderStayPop(); return; }
    var nid = uid("p"); t.places[nid] = {id:nid, n:String(s.n).trim().slice(0, 80), c:"hotel", la:s.pt.la, lo:s.pt.lo, addr:s.pt.addr||"", list:(t.lists[0]||{}).id||null, note:""}; s.pid = nid; s.pt = null; }
  if(s.pid && stayNum(s.pr)) staySetB(s.pid, Object.assign({}, stayB(s.pid), {pr:s.pr}));
  if(s.pid) stayZSet(s.pid, s.zo);
  s.list = 1; s.err = ""; save(); dirty(); renderAll(); renderStayPop();
}
function stayEl(){ var el = $("stayPop"); if(!el){ el = document.createElement("div"); el.id = "stayPop"; el.className = "acctpop trippop plhpop staysh"; el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", function(e){ if(e.target===el) stayClose(); }); } return el; }
function stayClose(){ var bk = STAY && STAY.back!=null ? STAY.back : null; if(bk!==null && stayZInfo(bk) && !isRO()){ STAY = {z:bk, sel:{}}; renderStayPop(true); return; }
  var el = $("stayPop"); STAY = null; if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
function renderStayPop(first){ if(!STAY) return; var el = stayEl(), c0 = el.querySelector(".ag-card"), st = c0 && !first ? c0.scrollTop : 0;
  el.innerHTML = stayPopHTML(); el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass");
  var c1 = el.querySelector(".ag-card"); if(c1 && st) c1.scrollTop = st; }   // Neuzeichnen fährt nicht neu ein (nur .sh-in fährt, app.css)
function staySetB(id, o){ var t = T(), b = {}; ["pr","nr","url"].forEach(function(k){ var v = String(o[k]||"").trim(); if(v) b[k] = v; });
  t.stayB = t.stayB && typeof t.stayB==="object" ? t.stayB : {}; if(Object.keys(b).length) t.stayB[id] = b; else delete t.stayB[id]; }
function staySave(){
  if(!STAY) return; stayKeep(); var s = STAY, t = T();
  if(!parseD(s.from) || !parseD(s.to) || s.to <= s.from){ s.err = "Der Check-out muss nach dem Check-in liegen."; renderStayPop(); return; }
  if(s.pt && !(s.n||"").trim()){ s.err = "Bitte gib einen Namen ein."; renderStayPop(); return; }
  var u = String(s.url||"").trim(); if(u && !/^https?:\/\//i.test(u)) u = "https://"+u; if(u && !/^https?:\/\/[^\s.]+\.[^\s]+$/i.test(u)){ s.err = "Der Link sieht nicht gültig aus."; renderStayPop(); return; } s.url = u;
  var tm = function(v){ return /^\d\d:\d\d$/.test(v||"") ? v : ""; }, H;
  if(s.hid){ H = t.hotels.filter(function(x){ return x.id===s.hid; })[0]; if(!H){ stayClose(); return; } }
  else { if(s.poi){ s.pid = stayPoiPlace(s.poi); s.pt = null; } // Ort von der Karte: als Ort der Reise anlegen, damit Fotos/Bewertung/Notiz am Hotel hängen
    if(s.pid) stayZSet(s.pid, s.zo);
    var p = s.pid ? P(s.pid) : null, q = p || s.pt; H = {id:uid("h"), n:String(p ? p.n : s.n).trim().slice(0, 80), la:q.la, lo:q.lo}; if(q.addr) H.addr = q.addr; if(p) H.src = p.id; t.hotels.push(H); }
  H.from = s.from; H.to = s.to; if(tm(s.ci)) H.ci = s.ci; else delete H.ci; if(tm(s.co)) H.co = s.co; else delete H.co;
  staySetB(H.id, s); if(s.pid && s.pr){ var pb = Object.assign({}, stayB(s.pid), {pr:s.pr}); staySetB(s.pid, pb); }
  var nm = H.n, ed = !!s.hid; stayClose(); save(); dirty(); renderAll();
  toast(ed ? "Aufenthalt gespeichert" : "„"+nm+"“ eingeplant: "+dLbl(H.from)+" – "+dLbl(H.to), false);
}
function stayPoiPlace(q){
  var pid = uid("w"), p = {id:pid, n:String(q.n||"Unterkunft").slice(0,80), c:"hotel", list:(T().lists[0]||{}).id||null, note:"", addr:(q.addr||"").slice(0,120), la:q.la, lo:q.lo}, gq = gInfo[q.gk];
  if(q.c && q.c!=="hotel") p.c0 = q.c; if(gq && gq.st==="ok"){ p.gid = gq.d.id; gInfo[gK(p)] = gq; } if(q.zr) p.zl = q.zr;
  T().places[pid] = p; if(poiSel){ poiSel = null; sel = pid; } return pid;
}
function stayUnbook(){
  if(!STAY || !STAY.hid) return; var hid = STAY.hid, t = T(), H = t.hotels.filter(function(x){ return x.id===hid; })[0]; if(!H) return;
  askConfirm("Nicht mehr gebucht?", "„"+H.n+"“ wird aus den Nächten genommen und bleibt als Kandidat erhalten.", "Entfernen", function(){
    var t2 = T(); t2.hotels = t2.hotels.filter(function(x){ return x.id!==hid; });
    if(!(H.src && t2.places[H.src]) && hasLoc(H)){ var nid = uid("p"); t2.places[nid] = {id:nid, n:H.n, c:"hotel", la:H.la, lo:H.lo, addr:H.addr||"", list:(t2.lists[0]||{}).id||""};
      var b = stayB(hid); if(b.pr) staySetB(nid, {pr:b.pr}); }
    if(t2.stayB) delete t2.stayB[hid];
    stayClose(); save(); dirty(); renderAll(); toast("„"+H.n+"“ ist wieder Kandidat", false);
  });
}
// offene Nächte: Kandidaten zur Wahl, sonst gleich suchen
function stayGapOpen(f, to){
  var cs = stayCands().filter(hasLoc);
  if(!cs.length){ stayAdd(); return; }
  if(zMulti()){ var gz = zDated().filter(function(o){ return o.from <= f && (!o.to || f < o.to); }).pop(); if(gz) cs.sort(function(a, b){ return (stayZOf(b)===gz) - (stayZOf(a)===gz); }); }
  var h = "<div class=\"pop-card zpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Unterkunft wählen\"><div class=\"pop-head\"><h4>"+esc(dLbl(f)+" → "+dLbl(to))+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"ag-grp ls-list\">"+
    cs.map(function(p){ var r0 = rateDef(rateOf(p.id)); return "<button type=\"button\" class=\"ls-row\" data-act=\"staybook\" data-pid=\""+p.id+"\" data-f=\""+f+"\" data-t=\""+to+"\"><span class=\"ls-th ico\">"+icon("hotel")+"</span><span class=\"ls-t\"><b>"+esc(p.n)+"</b>"+(r0 ? "<small>"+esc(r0[1])+"</small>" : "")+"</span></button>"; }).join("")+
    "</div><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"stayadd\">"+ic("search", "ii")+" Andere Unterkunft suchen</button></div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function stayAdd(){ closeCatPop(); srch.cat = "hotel"; openSearch(true); }
function stayShow(hid){ var H = hotelById(hid); if(!H || !hasLoc(H)) return; select(H.id); if(desktop.matches) revealPoint(H, 16, true); else { setSheet("min"); setTimeout(function(){ revealPoint(H, 16, true); }, 60); } }
// Übernahme als Hotel (Ort-Menü, Langdruck auf der Karte): Nächte im Pop-up wählen
function toHotel(p, src){ if(src) stayOpen({pid:src}); else stayOpen({pt:p}); }
/* ---------- Unterkunft je Ziel „Nacht für Nacht“ (Ferdinand 20.12.2026, Entwurf C · Variante 3) ----------
   Im Planer öffnet die Unterkunft-Zeile eines Ziels einen Bereich von unten (#stayPop, STAY.z = Index des Ziels): jede Nacht des Ziels ist
   eine Zeile (Tageskreis, „Mo 14. → Di 15.“, Unterkunft / Unterwegs / noch offen) mit Auswahlkreis. Für die angewählten Nächte wählt man
   darunter die Unterkunft (gebuchte des Ziels und Kandidaten), „Unterwegs“ oder „Wieder offen“. So kann ein Ziel mehrere Unterkünfte haben.
   Ohne Auswahl stehen unten die Unterkünfte des Ziels (Tipp = Aufenthalt bearbeiten; dessen × führt hierher zurück, STAY.back).
   Nacht unterwegs: T().stayU[Nacht] = 1 (von Hand) oder ein eingetragener Flug, der erst an einem späteren Tag landet (dd ≤ Nacht < ad).
   Eine Unterkunft darf mehrere Abschnitte haben (mehrere Einträge in hotels mit gleichem src). */
function stayUFl(k){ return (T().flights||[]).filter(function(f){ return f.dd && f.ad && f.ad > f.dd && f.dd <= k && k < f.ad; })[0] || null; }
function stayUOn(k){ var u = T().stayU; return !!(u && u[k]); }
function nightWay(k){ return !nightAny(k) && (stayUOn(k) || !!stayUFl(k)); }
function stayZInfo(i){ var t = T(), o = (t.orte||[])[i]; if(!o || t.opt) return null;
  var f = o.from || t.start, e = o.to || t.end, ks = stayNights().map(function(D){ return D.key; }).filter(function(k){ return k >= f && k < e; });
  return ks.length ? {i:i, o:o, from:f, to:e, ks:ks} : null; }
function stayZOpen(i, f, to){ var z = stayZInfo(i); if(!z || isRO()) return; if(!$("catPop").hidden) closeCatPop(); closeJpMore();
  var sel = {}; if(f && to) z.ks.forEach(function(k){ if(k >= f && k < to && !nightAny(k) && !nightWay(k)) sel[k] = 1; });
  STAY = {z:i, sel:sel}; renderStayPop(true); }
function stayIdent(H){ return H.src ? "p:"+H.src : "h:"+H.id; }
function stayDShort(k){ return dLbl(k).replace(/(\d+)\.\d+\.$/, "$1."); }
function stayZHTML(){
  var s = STAY, z = stayZInfo(s.z); if(!z) return "";
  var sel = z.ks.filter(function(k){ return s.sel[k]; }), nb = z.ks.filter(function(k){ return nightAny(k); }).length, nw = z.ks.filter(nightWay).length, N = z.ks.length;
  var sub = rangeLabel(z.from, z.to)+" · "+(nb + nw)+" von "+N+(N===1 ? " Nacht" : " Nächten")+(nw ? " geklärt" : " gebucht");
  var h = shHead(shBtn("stayclose"), "Unterkunft in "+esc(z.o.n || "Ziel"), esc(sub), "")+"<div class=\"plh-b stay-b syz\">";
  h += "<div class=\"nt-sec\">Nächte<small> · "+(sel.length ? sel.length+" gewählt" : "antippen zum Ändern")+"</small></div><div class=\"ag-grp sy-ngs\" role=\"group\" aria-label=\"Nächte\">"+z.ks.map(function(k){
    var D = dayByKey(k), H = nightAny(k), fl = !H && stayUFl(k), way = !H && (fl || stayUOn(k)), on = !!s.sel[k];
    var tx = H ? H.n : fl ? "Unterwegs · Flug "+fl.a.c+" → "+fl.b.c : way ? "Unterwegs" : "noch offen";
    return "<button type=\"button\" class=\"sy-ng"+(on ? " on" : "")+"\" data-act=\"stayzn\" data-k=\""+k+"\" aria-pressed=\""+on+"\"><i style=\"--dc:"+dayColor(D)+"\">"+(D ? D.n : "")+"</i><span class=\"sy-ct\"><b>"+esc(stayDShort(k)+" → "+stayDShort(nextKey(k)))+"</b><small"+(H || way ? "" : " class=\"open\"")+">"+esc(tx)+"</small></span><span class=\"sy-wk\" aria-hidden=\"true\">"+ic("ok")+"</span></button>"; }).join("")+"</div>";
  var hs = stayHotels().filter(function(H){ return H.from < z.to && z.from < H.to; }), seen = {}, ids = [];
  hs.forEach(function(H){ var id = stayIdent(H); if(!seen[id]){ seen[id] = [H]; ids.push(id); } else seen[id].push(H); });
  var covers = function(id, k){ return seen[id].some(function(H){ return H.from <= k && k < H.to; }); };
  if(sel.length){
    var cs = stayCands().filter(function(p){ var zz = stayZOf(p); return !zz || zz===z.o; }), zl = hasLoc(z.o);
    cs.sort(function(a, b){ return (zl && hasLoc(a) ? dist(a, z.o) : 1e12) - (zl && hasLoc(b) ? dist(b, z.o) : 1e12) || (a.n||"").localeCompare(b.n||"", "de"); });
    h += "<div class=\"nt-sec\">Unterkunft für die "+(sel.length===1 ? "gewählte Nacht" : sel.length+" gewählten Nächte")+"</div><div class=\"ag-grp sy-cands\">";
    ids.forEach(function(id){ var H = seen[id][0], all = sel.every(function(k){ return covers(id, k); }), n = z.ks.filter(function(k){ return covers(id, k); }).length;
      h += "<div class=\"sy-cand\" data-h=\""+esc(H.id)+"\"><span class=\"sy-ic dk\">"+icon("hotel")+"</span><span class=\"sy-ct\"><b>"+esc(H.n)+"</b><small>"+esc("schon "+nLbl(n)+" hier gebucht")+"</small></span>"+
        (all ? "<span class=\"sy-ok\" aria-label=\"Gewählt\">"+ic("ok")+"</span>" : "<button type=\"button\" class=\"sy-cb\" data-act=\"stayzpick\" data-h=\""+esc(H.id)+"\">Wählen</button>")+"</div>"; });
    cs.forEach(function(p){ var pr = stayNum(stayB(p.id).pr), ok = hasLoc(p);
      h += "<div class=\"sy-cand\" data-pid=\""+p.id+"\"><span class=\"sy-ic\">"+icon("hotel")+"</span><span class=\"sy-ct\"><b>"+esc(p.n)+"</b><small>"+esc([ok && zl ? fmtDist(dist(p, z.o))+" zu "+z.o.n : "", pr ? stayEur(pr)+" pro Nacht" : "", ok ? "" : "Lage fehlt"].filter(Boolean).join(" · ") || p.addr || "Zur Auswahl gemerkt")+"</small></span>"+
        (ok ? "<button type=\"button\" class=\"sy-cb\" data-act=\"stayzpick\" data-pid=\""+p.id+"\">Wählen</button>" : "")+"</div>"; });
    h += "<button type=\"button\" class=\"sy-row\" data-act=\"stayzadd\"><span class=\"sy-ic\">"+ic("search")+"</span><span class=\"sy-rt\"><b>Unterkunft suchen</b></span><em class=\"chev\" aria-hidden=\"true\">›</em></button></div>";
    var anyWay = sel.some(function(k){ return !nightAny(k) && stayUOn(k); }), anySet = sel.some(function(k){ return nightAny(k) || stayUOn(k); }), allWay = sel.every(function(k){ return !nightAny(k) && (stayUOn(k) || stayUFl(k)); });
    h += "<div class=\"ag-grp sy-bkg\">"+(allWay ? "" : "<button type=\"button\" class=\"sy-row\" data-act=\"stayzway\"><span class=\"sy-ic\">"+ic("route")+"</span><span class=\"sy-rt\"><b>Unterwegs</b><small>Keine Unterkunft nötig</small></span></button>")+
      (anySet ? "<button type=\"button\" class=\"sy-row warn\" data-act=\"stayznone\"><span class=\"sy-ic\">"+ic("close")+"</span><span class=\"sy-rt\"><b>Wieder offen lassen</b><small>"+(anyWay && !sel.some(function(k){ return nightAny(k); }) ? "Nicht mehr unterwegs" : "Unterkunft aus diesen Nächten nehmen")+"</small></span></button>" : "")+"</div>";
  } else {
    h += "<div class=\"nt-sec\">Unterkünfte</div>";
    if(ids.length) h += "<div class=\"ag-grp sy-bkg syz-hs\">"+hs.map(function(H){ var ci = stayTime(H, "ci");
      return "<button type=\"button\" class=\"sy-row\" data-act=\"stayzedit\" data-h=\""+esc(H.id)+"\"><span class=\"sy-ic dk\">"+icon("hotel")+"</span><span class=\"sy-rt\"><b>"+esc(H.n)+"</b><small>"+esc(nLbl(nCount(H.from, H.to))+" · "+stayDShort(H.from)+" → "+stayDShort(H.to)+(ci ? " · Check-in "+ci : ""))+"</small></span><em class=\"chev\" aria-hidden=\"true\">›</em></button>"; }).join("")+"</div>";
    else h += "<p class=\"sy-note\">"+ic("info", "ii")+"<span>Noch keine Unterkunft. Tippe die Nächte an, für die du eine wählen möchtest.</span></p>";
  }
  return "<div class=\"ag-card sh-card staypop syzpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Unterkunft in "+esc(z.o.n || "Ziel")+"\">"+h+"</div></div>";
}
function stayZNight(k){ var s = STAY; if(!s || s.z==null) return; if(s.sel[k]) delete s.sel[k]; else s.sel[k] = 1; renderStayPop(); }
/* Angewählte Nächte neu belegen: tg = {pid} Kandidat, {hid} schon gebuchte Unterkunft, "way" unterwegs, null wieder offen.
   Betroffene Unterkünfte geben die Nächte ab; was übrig bleibt, wird in zusammenhängende Abschnitte geteilt (ein Eintrag je Abschnitt). */
function stayZAssign(tg){
  var s = STAY, z = s && s.z!=null ? stayZInfo(s.z) : null; if(!z) return; var t = T(), S0 = z.ks.filter(function(k){ return s.sel[k]; }); if(!S0.length) return;
  var all = stayNights().map(function(D){ return D.key; }), tid = "", tpl = null, nm = "";
  if(tg && tg.hid){ var H0 = hotelById(tg.hid); if(!H0) return; tid = stayIdent(H0); tpl = H0; }
  else if(tg && tg.pid){ var p = P(tg.pid); if(!p || !hasLoc(p)){ toast("Für diese Unterkunft fehlt die Lage auf der Karte", false); return; } tid = "p:"+p.id; tpl = {n:p.n, la:p.la, lo:p.lo, addr:p.addr||"", src:p.id}; }
  if(tpl) nm = tpl.n;
  undoSnap = snapshot();
  var groups = {}, order = []; (t.hotels||[]).forEach(function(H){ var id = stayIdent(H); if(!groups[id]){ groups[id] = []; order.push(id); } groups[id].push(H); });
  if(tid && !groups[tid]){ groups[tid] = []; order.push(tid); }
  var keep = [], gone = [];
  order.forEach(function(id){
    var recs = groups[id], hit = function(k){ return recs.some(function(H){ return H.from <= k && k < H.to; }); };
    if(id!==tid && !S0.some(hit)){ keep = keep.concat(recs); return; }
    var has = {}; all.forEach(function(k){ if(hit(k)) has[k] = 1; }); S0.forEach(function(k){ if(id===tid) has[k] = 1; else delete has[k]; });
    var runs = [], r = null; all.forEach(function(k){ if(!has[k]){ r = null; return; } if(r) r.to = nextKey(k); else runs.push(r = {from:k, to:nextKey(k)}); });
    var free = recs.slice(), base = recs[0] || tpl;
    runs.forEach(function(run){
      var best = -1, bo = 0; free.forEach(function(H, j){ var ov = Math.max(0, nCount(H.from > run.from ? H.from : run.from, H.to < run.to ? H.to : run.to)); if(ov > bo){ bo = ov; best = j; } });
      var H;
      if(best >= 0) H = free.splice(best, 1)[0];
      else { H = {id:uid("h"), n:String(base.n || "Unterkunft").trim().slice(0, 80), la:base.la, lo:base.lo}; if(base.addr) H.addr = base.addr; if(base.src) H.src = base.src;
        var pr = stayB(recs[0] ? recs[0].id : base.src || "").pr; if(pr) staySetB(H.id, {pr:pr}); }
      if(H.from!==run.from) delete H.ci; if(H.to!==run.to) delete H.co; H.from = run.from; H.to = run.to; keep.push(H);
    });
    gone = gone.concat(free.map(function(H){ return {H:H, left:runs.length}; }));
  });
  t.hotels = keep;
  gone.forEach(function(g){ var H = g.H, pr = stayB(H.id).pr; if(t.stayB) delete t.stayB[H.id];
    if(!g.left && !(H.src && t.places[H.src]) && hasLoc(H)){ var nid = uid("p"); t.places[nid] = {id:nid, n:H.n, c:"hotel", la:H.la, lo:H.lo, addr:H.addr||"", list:(t.lists[0]||{}).id||"", note:""}; if(z.o.id) t.places[nid].zo = z.o.id; if(pr) staySetB(nid, {pr:pr}); } });
  if(tg==="way"){ t.stayU = t.stayU && typeof t.stayU==="object" ? t.stayU : {}; S0.forEach(function(k){ t.stayU[k] = 1; }); }
  else if(t.stayU) S0.forEach(function(k){ delete t.stayU[k]; });
  if(tg && tg.pid) stayZSet(tg.pid, z.o.id);
  s.sel = {}; save(); dirty(); renderAll(); renderStayPop();
  toast(nm ? "„"+nm+"“ für "+nLbl(S0.length)+" eingeplant" : tg==="way" ? nLbl(S0.length)+" unterwegs" : nLbl(S0.length)+" wieder offen", true);
}
function stayZEdit(hid){ var s = STAY; if(!s || s.z==null) return; var zi = s.z; stayOpen({hid:hid}); if(STAY && STAY.hid===hid) STAY.back = zi; }
function stayZAdd(){ var s = STAY; if(s) delete s.back; STAY = null; stayClose(); stayAdd(); }

