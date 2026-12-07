/* ---------- Stadtviertel ---------- */
var NBPTS = NB.map(function(nb){ return nb.r.map(function(a){ var x=a[0], y=a[1], pts=[[x,y]]; for(var i=2;i<a.length;i+=2){ x+=a[i]; y+=a[i+1]; pts.push([x,y]); } return pts; }); });
function inRing(x, y, pts){ var c = false; for(var i=0, j=pts.length-1; i<pts.length; j=i++){ var a=pts[i], b=pts[j]; if(((a[1]>y)!==(b[1]>y)) && (x < (b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0])) c = !c; } return c; }
function nbAt(x, y){ for(var i=0;i<NB.length;i++){ if(NBPTS[i].some(function(r){ return inRing(x, y, r); })) return NB[i].n; } return ""; }
var NBCACHE = {}, NBB = {}; NB.forEach(function(x){ NBB[x.n] = x.b; });
// Landmasse für Fußwege: kein Laufen übers Wasser (Manhattan ↔ Brooklyn/Queens)
function landB(b){ return b==="Manhattan" ? "M" : (b==="Brooklyn" || b==="Queens") ? "L" : ""; }
function landOf(p){
  var n = nbOf(p); if(n) return landB(NBB[n]);
  // Anleger/Ufer liegen oft knapp außerhalb der Viertel: Umgebung abtasten
  var cnt = {M:0, L:0}, dl = 0.0018;
  [[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1]].forEach(function(o){ var q = {la:+(p.la+o[0]*dl).toFixed(5), lo:+(p.lo+o[1]*dl*1.3).toFixed(5)}, l = landB(NBB[nbOf(q)]); if(l) cnt[l]++; });
  return cnt.M > cnt.L ? "M" : cnt.L > cnt.M ? "L" : "";
}
var STLAND = {};
function stLand(i){ if(!(i in STLAND)) STLAND[i] = landOf(stLL(i)); return STLAND[i]; }
function sameLand(la, lb){ return !la || !lb || la===lb; }
function nbOf(p){ if(!hasLoc(p)) return ""; var k = p.la+","+p.lo; if(!(k in NBCACHE)) NBCACHE[k] = nbAt(wx(p.lo), wy(p.la)); return NBCACHE[k]; }
function nbByName(n){ for(var i=0;i<NB.length;i++) if(NB[i].n===n) return i; return -1; }
function nbActive(){ var a = Object.keys(nbHi); Object.keys(nbSel).forEach(function(n){ if(!nbHi[n]) a.push(n); }); return a; }
function saveNb(){ lsSet(NBKEY, JSON.stringify(Object.keys(nbHi))); }
function applyNb(){
  var on = {}; nbActive().forEach(function(n){ on[n] = 1; });
  if(mapReady){ var f = ["in", ["get","n"], ["literal", Object.keys(on)]]; map.setFilter("nb-fill", f); map.setFilter("nb-hi", f); if(typeof applyPoi==="function") applyPoi(); }
  var d = typeof DEST!=="undefined" && DEST, opts = "<option value=\"\">"+(d && !d.nb ? (d.st.nb==="err" ? "Nicht geladen" : d.st.nb==="off" ? "Bezirke laden, sobald du online bist" : "Bezirke werden geladen …") : d && !NB.length ? "Keine Bezirke gefunden" : "Bezirk wählen …")+"</option>";
  var ne = $("nbErr"), nm = d && !d.nb && d.st.nb==="err";
  ne.hidden = !nm; ne.innerHTML = nm ? "Bezirke von "+esc(d.n || "diesem Ziel")+" kamen nicht an (Server ausgelastet oder zu viele Daten). <button type=\"button\" class=\"btn g s\" data-act=\"dretry\" data-p=\"nb\">Erneut versuchen</button>" : "";
  var grp = d ? NB.map(function(x){ return x.b; }).filter(function(b, i, a){ return a.indexOf(b)===i; }) : ["Manhattan","Brooklyn","Queens"];
  grp.forEach(function(b){
    var o = NB.filter(function(x){ return x.b===b; }).map(function(x){ return x.n; }).sort(natCmp).map(function(n){ return "<option value=\""+esc(n)+"\""+(nbHi[n]?" disabled":"")+">"+esc(n)+"</option>"; }).join("");
    opts += grp.length > 1 || !d ? "<optgroup label=\""+esc(b)+"\">"+o+"</optgroup>" : o;
  });
  $("nbAdd").innerHTML = opts;
  var keys = Object.keys(nbHi);
  $("nbList").innerHTML = keys.map(function(n){ return "<button type=\"button\" class=\"hlchip\" data-act=\"nbrem\" data-nb=\""+esc(n)+"\" aria-label=\""+esc(n)+" nicht mehr hervorheben\">"+esc(n)+" ×</button>"; }).join("") + (keys.length>1 ? "<button type=\"button\" class=\"btn g s\" data-act=\"nbclear\">Alle aufheben</button>" : "");
}
function fitNb(n){
  var i = nbByName(n); if(i<0) return;
  var pts = []; NBPTS[i].forEach(function(r){ r.forEach(function(q){ pts.push({la: LAT0 - q[1]/KM, lo: q[0]/(COS*KM) - 74}); }); });
  fitPoints(pts, 1);
}
/* ---------- Einzelne Linien ein-/ausblenden ---------- */
function lsList(k){ try { var a = JSON.parse(lsGet(k)); return Array.isArray(a) ? a : []; } catch(e){ return []; } }
var offSub = {}, offBus = {}, busQ = "";
lsList("nyc-off-sub").forEach(function(r){ offSub[r] = 1; });
lsList("nyc-off-bus").forEach(function(r){ offBus[r] = 1; });
function subKey(r){ return r.replace(/X$/,""); }
var SUBNAMES = []; TRANSIT.subway.forEach(function(t){ var k = subKey(t.r); if(SUBNAMES.indexOf(k)<0) SUBNAMES.push(k); });
var BUSNAMES = TRANSIT.bus.map(function(b){ return b.r; }).sort(function(a,b){ return a.localeCompare(b, "de", {numeric:true}); });
function lineOn(code){ return !offSub[code]; }
function stLines(st){ var x = String(st[3] || ""); return x.indexOf("·")>-1 ? x.split("·") : x.split(""); }
function stationOn(st){ return stLines(st).some(lineOn); }
function applyLines(){
  if(mapReady){
    map.setFilter("sub", ["!", ["in", ["get","k"], ["literal", Object.keys(offSub)]]]);
    map.setFilter("bus", ["!", ["in", ["get","k"], ["literal", Object.keys(offBus)]]]);
  }
  lsSet("nyc-off-sub", JSON.stringify(Object.keys(offSub))); lsSet("nyc-off-bus", JSON.stringify(Object.keys(offBus)));
  renderLineMenus(); scheduleOverlay();
}
var lnOpen = {sub:false, bus:false};
function renderLineMenus(){
  var sl = $("subLines"), bl = $("busLines");
  sl.hidden = !layers.sub || !lnOpen.sub; bl.hidden = !layers.bus || !lnOpen.bus;
  // Linienauswahl je Verkehrsmittel auf- und zuklappbar; zugeklappt zeigt die Zeile, ob ein Teil ausgeblendet ist
  [["sub", SUBNAMES.filter(lineOn).length, SUBNAMES.length], ["bus", BUSNAMES.filter(function(n){ return !offBus[n]; }).length, BUSNAMES.length]].forEach(function(x){
    var k = x[0], on = !!layers[k], b = $("lnBtn-"+k), n = $("lnN-"+k);
    b.hidden = !on; b.classList.toggle("open", on && lnOpen[k]); b.classList.toggle("act", on && x[1] < x[2]); b.setAttribute("aria-expanded", on && lnOpen[k]);
    n.textContent = on && x[1] < x[2] ? x[1]+" von "+x[2] : ""; });
  if(layers.sub){
    var on = SUBNAMES.filter(lineOn).length;
    sl.innerHTML = "<div class=\"lb\" role=\"group\" aria-label=\"U-Bahn-Linien\">"+SUBNAMES.map(function(n){ var c = LINECOL[n] || ["#808183","#fff"]; return "<button type=\"button\" data-act=\"lsub\" data-line=\""+esc(n)+"\" aria-pressed=\""+lineOn(n)+"\" aria-label=\"Linie "+esc(n)+"\"><span class=\"bul\" style=\"background:"+c[0]+";color:"+c[1]+"\">"+esc(n)+"</span></button>"; }).join("")+"</div>"+
      "<div class=\"la\"><span class=\"cnt\">"+on+" von "+SUBNAMES.length+" sichtbar</span><button type=\"button\" data-act=\"lsuball\">Alle</button><button type=\"button\" data-act=\"lsubnone\">Keine</button></div>";
  }
  if(layers.bus){
    var q = busQ.trim().toUpperCase(), shown = BUSNAMES.filter(function(n){ return !q || n.toUpperCase().indexOf(q)>-1; });
    var onb = BUSNAMES.filter(function(n){ return !offBus[n]; }).length;
    var f = document.activeElement && document.activeElement.id==="busQ";
    bl.innerHTML = "<div class=\"la\"><input type=\"search\" id=\"busQ\" value=\""+esc(busQ)+"\" placeholder=\"Linie suchen, z. B. M15\" aria-label=\"Buslinie suchen\" autocomplete=\"off\"><button type=\"button\" data-act=\"lbusall\">Alle</button><button type=\"button\" data-act=\"lbusnone\">Keine</button></div>"+
      "<div class=\"bb\" role=\"group\" aria-label=\"Buslinien\">"+shown.map(function(n){ return "<button type=\"button\" data-act=\"lbus\" data-line=\""+esc(n)+"\" aria-pressed=\""+(!offBus[n])+"\">"+esc(n)+"</button>"; }).join("")+"</div>"+
      "<span class=\"cnt\">"+onb+" von "+BUSNAMES.length+" Linien sichtbar (Manhattan und Brooklyn)</span>";
    if(f){ var bq = $("busQ"); bq.focus(); bq.setSelectionRange(bq.value.length, bq.value.length); }
  }
}
function applyLayers(){
  var ro = trRO();
  if(mapReady){
    map.setLayoutProperty("sub", "visibility", layers.sub && !ro && !DEST ? "visible" : "none");
    map.setLayoutProperty("bus", "visibility", layers.bus && !ro && !DEST ? "visible" : "none");
    map.setLayoutProperty("nb-line", "visibility", layers.nb ? "visible" : "none");
    ["ferry-line","ferry-term","ferry-lbl"].forEach(function(l){ if(map.getLayer(l)) map.setLayoutProperty(l, "visibility", layers.ferry && !ro && !DEST ? "visible" : "none"); });
  }
  $("lSub").checked = layers.sub; $("lBus").checked = layers.bus; $("lFerry").checked = layers.ferry; $("lWish").checked = layers.wish; $("lNb").checked = layers.nb; $("lRoute").checked = layers.route; $("lVis").checked = visOn(); $("lBike").checked = !!layers.bike;
  trSync();
  if(mapReady && map.getLayer("cb")) map.setLayoutProperty("cb", "visibility", layers.bike && (!DEST || CB.sys.length > 0) ? "visible" : "none");
  renderLineMenus(); dApplyMap(); destUi(); vtView();
}
/* ---------- Kartenebenen je Reiseziel ----------
   New York nutzt die eingebauten Daten (MTA, NYC Ferry, Citi Bike, Viertel). Liegt die Reise woanders, kommen ÖPNV-Linien,
   Stationen, Leihrad-Stationen und Bezirke aus OpenStreetMap (Overpass): je Ziel einmal geladen und auf dem Gerät gespeichert. */
var DMODES = [["metro","Metro / U-Bahn"],["light","Stadtbahn"],["tram","Tram"],["sbahn","S-Bahn"],["reg","Regionalverkehr"],["long","Fernverkehr"],["train","Sonstige Züge"],["funi","Seilbahnen"],["bus","Busse"],["ferry","Fähren"]];
var DMNAME = {}; DMODES.forEach(function(m){ DMNAME[m[0]] = m[1]; });
var DRMODE = {subway:"metro", light_rail:"light", monorail:"light", tram:"tram", train:"train", funicular:"funi", ferry:"ferry", bus:"bus", trolleybus:"bus", coach:"long"};
/* Fernbusse (FlixBus & Co.) gehören zum Fernverkehr, nicht zu den Bussen (Ferdinand 30.10.): GTFS-Typ 200–299 (Reisebus) oder bekannter Anbieter im Namen */
var COACHRE = /FLIX|BLABLA ?CAR|OUIBUS|REGIOJET|EUROLINES|MEGABUS|NATIONAL ?EXPRESS|ECOLINES|LEO ?EXPRESS|FERNBUS|IC ?BUS|INTERCITY ?BUS/i;
function coachOf(k, n, rt, op){ rt = +rt; return (rt >= 200 && rt < 300) || COACHRE.test([k || "", n || "", op || ""].join(" ")); }
/* Züge nach Art: GTFS-Erweiterungstyp (101 Hochgeschwindigkeit, 102 Fern, 103/106 Regional, 109 S-Bahn), OSM service, sonst Linienname (ICE, RE, S1 …) */
var RAILRT = {100:"", 101:"long", 102:"long", 105:"long", 103:"reg", 106:"reg", 107:"reg", 109:"sbahn"};
var RAILSV = {high_speed:"long", long_distance:"long", night:"long", regional:"reg", commuter:"sbahn"};
function railCls(k, rt, sv){
  var c = RAILRT[+rt] || RAILSV[sv || ""]; if(c) return c;
  var n = String(k || "").toUpperCase().trim();
  if(/^(ICE|ICD|IC|EC|ECE|EN|NJ|RJX?|TGV|THA|EST|FR|FA|FB|AVE|ALVIA|WB|FLX)(\s?\d|$)|FLIX|SLEEPER|EUROSTAR|NIGHTJET|INTERCITY|EUROCITY|OUIGO/.test(n)) return "long";
  if(/^S\s?\d|^S-?BAHN|^RER/.test(n)) return "sbahn";
  if(/^(RE|RB|IRE|RS|FEX|MEX|REX|IR|TER|RX|R)(\s?\d|$)|REGIO/.test(n)) return "reg";
  return "train";
}
function railFam(m){ return m==="train" || m==="sbahn" || m==="reg" || m==="long"; }
/* Linien nebeneinander: Platz je Linie (−2 … 2), Linien auf gemeinsamer Strecke liegen so versetzt statt übereinander */
function lnSlots(lines){ var by = {}, o = {};
  lines.forEach(function(l){ if(l.m!=="bus" && l.m!=="ferry") (by[l.m==="tram" ? "tram" : "rail"] = by[l.m==="tram" ? "tram" : "rail"] || []).push(l); }); // Bahnen teilen sich Gleise über ihre Art hinweg (S-Bahn + RE), Trams fahren auf der Straße
  Object.keys(by).forEach(function(m){ var a = by[m], n = a.length; a.forEach(function(l, i){ o[l.m+":"+l.k] = n <= 5 ? i - (n-1)/2 : (i % 5) - 2; }); });
  return o; }
/* Linien-Plakette an der Linie, aufrecht wie bei Apple Karten (Text = Nummer(n), Farbe = Linienfarbe) */
var BUSALL = 15; // ab hier alle Buslinien, darunter nur die Hauptbusse (dichtester Takt)
function BUSCE(){ var b = mkCol(token("--bus")||OV.col.bus); return ["case", ["!=", ["coalesce", ["get","bc"], ""], ""], ["get","bc"], b]; } // Busfarbe je Linie (kräftige Datenfarbe) sonst Busblau
function TPLINE(k, c){ return {visibility:"none", "symbol-placement":"line", "symbol-spacing":600, "icon-image":["concat", "tl|", k, "|", c], "icon-rotation-alignment":"viewport", "icon-keep-upright":true, "icon-padding":22}; }
/* dünne Linien, ab Zoom 12 nebeneinander; s = Ausdruck für den Platz */
function lnWidth(m){ var W = OV.w.rail, a = []; Object.keys(W).map(Number).sort(function(x, y){ return x - y; }).forEach(function(z){ a.push(z, ["match",m,"tram",W[z].tram,"funi",W[z].funi,"ferry",ovAt(OV.w.ferry, z),W[z].x]); }); return ovZ(a); } // Fähre fein wie in den Paket-Ebenen
function lnOffset(s){ var a = OV.w.off.slice(); for(var i = 1; i < a.length; i += 2) a[i] = ["*", s, a[i]]; return ovZ(a); } // auch weit draußen leicht nebeneinander: sonst liegen Bündel übereinander und die Farben mischen sich zufällig
var DSTMODE = {subway:"metro", light_rail:"light", monorail:"light", funicular:"funi", train:"train"};
var DCOL = OV.col.mode;
var DPAL = ["#C8102E","#0072CE","#E5A800","#00965E","#7D55C7","#E87722","#00A3AD","#A6192E","#5B7F95","#C6007E"];
var DRMAX = 10000; // Suchradius höchstens 10 km: in großen Städten sonst zu viele Daten für Overpass und das iPhone
/* ÖPNV nach Kartenausschnitt: Linien kommen nicht mehr aus einem Umkreis ums Ziel, sondern aus einem festen Kachelraster für das, was die Karte zeigt.
   a = Metro, S-Bahn, Züge, Fähren (ab Zoom 11, Kacheln 0,25°) · b = Tram, Seilbahnen, Stationen, Leihräder (ab Zoom 12, 0,1°) · c = Busse (ab Zoom 14, 0,05°, nur eingeschaltet)
   Darunter nur das graue Grundgerüst aus den Kartenkacheln: 0,5°-Kacheln waren in Berlin zu groß für Overpass (Zeitlimit, „Server ausgelastet“) */
var VTL = {a:{z:11, s:0.25, tol:0.00006}, b:{z:12, s:0.1, tol:0.00003}, c:{z:14, s:0.05, tol:0.00003}, k:{z:12, s:0.1, tol:0}}; // k = nur Leihrad-Stationen (wenn die Linien von Transitland kommen)
var VTV = 2, VTMAX = 400, VTMEM = 160, VTPAR = 2, VTWAIT = 400, VTBACK = [3000, 10000];
var VT = {mem:{}, st:{}, q:[], run:0, out:false, nyc:false, keys:[], sig:"", tm:0, fail:{}};
var VV = {tr:null, bus:null};
var OVP = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"];
var DEST = null, NB_NYC = NB, NBKEY = "nyc-nb-hi", DOFF = {}, dQ = "", dOpen = {}, dWant = false, DMEM = {};
lsList("rp-doff").forEach(function(id){ DOFF[id] = 1; }); // ausgeblendete Linien gelten überall, nicht je Ziel
var DL = (function(){ try { return JSON.parse(lsGet("rp-dl")||"{}") || {}; } catch(e){ return {}; } })();
if("train" in DL && !("sbahn" in DL)){ DL.sbahn = DL.reg = DL.long = DL.train; lsSet("rp-dl", JSON.stringify(DL)); } // Züge seit v442 nach Art getrennt
function inNYC(c){ return c.la > 40.45 && c.la < 41.0 && c.lo > -74.35 && c.lo < -73.6; }
function isDest(){ return !!DEST; }
/* Kartenebenen aus OpenStreetMap: Reise außerhalb New Yorks oder Karte zeigt gerade einen Ort außerhalb New Yorks */
function dynOn(){ return !!DEST || VT.out; }
/* Mittelpunkt des Ziels: Ort des aktuellen Tags (Reisen mit mehreren Städten), sonst Mitte der Reise */
function destNow(o0, trip){
  var zs = trip ? "" : zsOn(), t = zs ? Z(zs) : T(); if(!t) return null; // Ziel-Ansicht (z. B. Paris ohne Reise): Gebiet des Ziels, nicht der aktiven Reise
  var os = (t.orte||[]).filter(function(o){ return o && (hasLoc(o) || o.bb); }), o = o0 || null, C = null;
  if(!o0 && !zs && os.length > 1 && cur) o = os.filter(function(x){ return (!x.from || x.from <= cur) && (!x.to || x.to >= cur); })[0];
  o = o || (t.ziel || os.length > 1 ? os[0] : null);
  if(o) C = o.bb ? {la:(o.bb[1]+o.bb[3])/2, lo:(o.bb[0]+o.bb[2])/2} : {la:o.la, lo:o.lo};
  else C = tripCenter(t);
  if(!C || !hasLoc(C)) return null;
  var pts = (t.hotels||[]).concat(t.orte||[]).concat(Object.keys(t.places||{}).map(function(k){ return t.places[k]; })).filter(function(p){ return p && hasLoc(p) && dist(p, C) < 30000; }), r = 0;
  pts.forEach(function(p){ r = Math.max(r, dist(p, C)); });
  return {la:+C.la.toFixed(4), lo:+C.lo.toFixed(4), r:Math.round(Math.min(DRMAX, Math.max(5000, r + 2500))), n:String((o && o.n) || t.name || "").slice(0, 60), pts:pts.slice(0, 300).map(function(p){ return [p.la, p.lo]; })};
}
function destIdx(){ try { var a = JSON.parse(lsGet("rp-dest")||"[]"); return Array.isArray(a) ? a : []; } catch(e){ return []; } }
function destNear(e, C){ return dist(e, C) < Math.max(3000, e.r*0.4); }
/* ---------- Kartenort: eine Stelle entscheidet, wo die Karte ist und woher ÖPNV, Bezirke und Leihräder kommen ----------
   nah (ab Zoom 8, Paket-Stadt ab Zoom 6): Kartenmitte. New York = eingebaute Daten (MTA, Fähren, Citi Bike, Viertel);
   sonst das Gebiet um die Kartenmitte – solange die Karte im Gebiet der Reise (bzw. des offenen Ziels) ist, deren Gebiet.
   weit herausgezoomt oder Karte noch nicht da: Reise bzw. offenes Ziel.
   ÖPNV-Quelle (ctxSrc): nyc · cp:<Stadt> (Stadtpaket) · tl (Transitland) · osm (Overpass-Kacheln); beim Wechsel wird alles Alte verworfen (srcSync). */
var CTX = {src:""};
/* Gebiet um die Kartenmitte: vier Punkte rundherum, damit die Bezirke der ganzen Stadt kommen, nicht nur eines Viertels */
function viewDest(c){ var a = 3000/111320, b = 3000/(111320*Math.cos(c.la*Math.PI/180));
  return {la:+c.la.toFixed(4), lo:+c.lo.toFixed(4), r:6000, n:"", pts:[[c.la+a, c.lo], [c.la-a, c.lo], [c.la, c.lo+b], [c.la, c.lo-b]]}; }
function destIn(d, c){ return !!d && dist(c, d) < Math.max(d.r, 5000)*1.2; }
function ctxSync(){
  var ready = !!(mapReady && map), z = ready ? map.getZoom() : 0, mc = ready ? map.getCenter() : null, c = mc ? {la:mc.lat, lo:mc.lng} : null;
  var cpc = ready && z >= 6 ? cpIn() : null, near = !!c && (z >= 8 || !!cpc);
  var nyc = near && inNYC(c), out = near && !nyc, cp = out && cpc ? cpc.id : "";
  var T0 = destNow(), D = DEST, P = null, trip = function(){ if(DEST && destNear(DEST, T0)) return DEST; P = T0.pts; return destOf(T0); };
  if(nyc) D = null;
  else if(!out) D = !T0 || inNYC(T0) ? null : trip();
  else if(DEST && destIn(DEST, c)) D = DEST;
  else if(T0 && !inNYC(T0) && destIn(T0, c)) D = trip();
  else { var V = viewDest(c); P = V.pts; D = destOf(V); }
  var ch = nyc!==VT.nyc || out!==VT.out || cp!==(VT.cp||"") || D!==DEST;
  VT.nyc = nyc; VT.out = out;
  if(cp!==(VT.cp||"")){ VT.cp = cp; if(cp) cpLoad(cp, "rail"); }
  if(D!==DEST) destSet(D, P);
  else if(D && T0 && destNear(D, T0)) D.pts = T0.pts;
  srcSync();
  return ch;
}
function destSync(){ if(ctxSync() && mapReady) applyLayers(); }
function ctxSrc(){ return !dynOn() ? "nyc" : cpView() ? "cp:"+VT.cp : tlOn() ? "tl" : "osm"; }
/* Quelle gewechselt: Linien der alten Quelle (andere Stadt) aus Menü und Karte nehmen, alle Signaturen neu */
function srcSync(){
  document.body.classList.toggle("dyn", dynOn());
  var s = ctxSrc(); if(s===CTX.src) return false;
  CTX.src = s; VV = {tr:null, bus:null}; VT.sig = null; TL.sig = ""; CPSIG = ""; dData(); attrSync();
  return true;
}
function destOf(C){ var hit = destIdx().filter(function(e){ return destNear(e, C); })[0];
  return hit ? {k:hit.k, la:hit.la, lo:hit.lo, r:Math.min(hit.r, DRMAX), n:hit.n} : {k:"d"+C.la.toFixed(3)+"_"+C.lo.toFixed(3), la:C.la, lo:C.lo, r:C.r, n:C.n}; }
/* alle Ziele der Reise außerhalb New Yorks (für den Offline-Download) */
function destAll(){
  var t = T(); if(!t) return [];
  var os = (t.orte||[]).filter(function(o){ return o && (hasLoc(o) || o.bb); }), out = [], ks = {};
  (os.length > 1 ? os.map(function(o){ return destNow(o, true); }) : [destNow(null, true)]).forEach(function(C){
    if(!C || inNYC(C)) return; var d = destOf(C); if(ks[d.k]) return; ks[d.k] = 1; d.pts = C.pts; out.push(d); });
  return out;
}
function destSet(d, pts){
  if(d){ d.pts = pts || []; d.st = {nb:""}; d.nb = null; }
  var cq = d && cpAt(d); if(cq) cpLoad(cq.id, "rail"); // Stadtpaket des Ziels schon laden (Routen, Karte beim Heranzoomen)
  DEST = d; dQ = ""; dOpen = {}; dWant = false;
  document.body.classList.toggle("dyn", dynOn());
  attrSync();
  CB.st = []; CB.byId = {}; CB.infoAt = 0; CB.statAt = 0; CB.err = ""; CB.errAt = 0; CB.sys = d ? [] : CBNYC; CB.dk = d ? null : ""; LMNAME.bike = cbName();
  if(!d){ nbUse(NB_NYC, "nyc-nb-hi"); destApply(); vtView(); if(cbNeeded()) cbLoad(); return; }
  lsList("rp-doff-"+d.k).forEach(function(id){ DOFF[id] = 1; }); // früher je Ziel gemerkt: übernehmen
  nbUse([], "rp-nb-hi-"+d.k);
  var ix = destIdx().filter(function(e){ return e.k!==d.k; }); ix.unshift({k:d.k, la:d.la, lo:d.lo, r:d.r, n:d.n}); lsSet("rp-dest", JSON.stringify(ix.slice(0, 20)));
  destApply(); vtView(); if(cbNeeded()) cbLoad();
  var PT = ["nb"]; d.rd = false;
  d.rdP = Promise.all(PT.map(function(p){ return destGet(d.k+":"+p); })).then(function(vs){
    d.rd = true; if(DEST!==d) return;
    vs.forEach(function(v, i){ var p = PT[i];
      if(v){ d[p] = v; destApply(p); if(Date.now() - v.at > 60*864e5) destNeed(p, true); }
      else if(destWanted(p)) destNeed(p); });
  });
}
function destWanted(part){ return part==="nb" && (layers.nb || !$("layers").hidden); }
/* Zwischenspeicher: im Speicher und im Gerätespeicher (IndexedDB) */
function destGet(id){ if(DMEM[id]) return Promise.resolve(DMEM[id]); return idbDo("readonly", function(st){ return st.get("dest:"+id); }).then(function(r){ var v = r && r.data && r.data.at ? r.data : null; if(v) DMEM[id] = v; return v; }).catch(function(){ return null; }); }
function destPut(id, v){ DMEM[id] = v; idbDo("readwrite", function(st){ st.put({id:"dest:"+id, data:v}); }).catch(function(){}); }
/* Overpass-Abfrage mit Zeitlimit: große Städte (z. B. Tokio) dürfen nicht endlos „laden“; Abbruch oder Serverfehler → Ersatzserver, dann Fehlermeldung.
   Eine abgebrochene Abfrage („runtime error“, „Query timed out“) liefert unvollständige Daten: als Fehler werten, nicht speichern */
var OVTO = 45000;
function ovq(q, i){
  i = i || 0;
  var ac = typeof AbortController==="function" ? new AbortController() : null, to = setTimeout(function(){ if(ac) ac.abort(); }, OVTO);
  return fetch(OVP[i], {method:"POST", body:"data="+encodeURIComponent(q), headers:{"Content-Type":"application/x-www-form-urlencoded"}, signal:ac ? ac.signal : undefined})
    .then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); })
    .then(function(j){ clearTimeout(to); if(j && j.remark && /error|timed out|out of memory/i.test(j.remark)) throw new Error("zu viele Daten"); return j; },
      function(e){ clearTimeout(to); throw e; })
    .catch(function(e){ if(i+1 < OVP.length) return ovq(q, i+1); throw e; });
}
function destBB(d){ var a = d.r/111320, b = d.r/(111320*Math.cos(d.la*Math.PI/180)); return [(d.la-a).toFixed(4), (d.lo-b).toFixed(4), (d.la+a).toFixed(4), (d.lo+b).toFixed(4)].join(","); }
/* bei Bedarf laden: nb = Bezirke (ÖPNV kommt aus dem Kachelraster, siehe vtView) */
function destNeed(part, force){
  if(part!=="nb"){ if(force) vtRetry(); else vtView(); return; }
  var d = DEST; if(!d) return;
  if(!d.rd){ d.rdP.then(function(){ destNeed(part, force); }); return; }
  if(d.st[part]==="load" || (d[part] && !force)) return;
  if(!navigator.onLine){ if(!d[part]){ d.st[part] = "off"; destUi(); if(part==="nb") applyNb(); } return; }
  d.st[part] = "load"; destUi(); if(part==="nb") applyNb();
  nbFetch(d).then(function(v){
    destPut(d.k+":"+part, v);
    if(DEST!==d) return;
    d[part] = v; d.st[part] = ""; destApply(part);
  }, function(){ if(DEST!==d) return; d.st[part] = d[part] ? "" : "err"; destUi(); if(part==="nb") applyNb(); });
}
function okCol(c){ c = String(c||"").trim(); if(/^#?[0-9a-f]{6}$/i.test(c)) return (c.charAt(0)==="#" ? c : "#"+c).toUpperCase(); if(/^#[0-9a-f]{3}$/i.test(c)) return c.toUpperCase(); return ""; }
function txtCol(c){ var h = c.replace("#",""); if(h.length===3) h = h.replace(/./g, function(x){ return x+x; }); var n = parseInt(h, 16), l = 0.299*(n>>16) + 0.587*(n>>8&255) + 0.114*(n&255); return l > 165 ? "#111111" : "#FFFFFF"; }
function natCmp(a, b){ return String(a).localeCompare(String(b), "de", {numeric:true}); }
/* Kachelraster: Schlüssel „Ebene:x_y“, Kachel = Rechteck aus ganzen Vielfachen der Kachelgröße (Grad) */
function vtBB(k){ var lv = k.charAt(0), s = VTL[lv].s, xy = k.slice(2).split("_").map(Number);
  return [xy[1]*s, xy[0]*s, (xy[1]+1)*s, (xy[0]+1)*s].map(function(v){ return v.toFixed(4); }).join(","); }
function vtCover(lv, s0, w0, n0, e0){
  var s = VTL[lv].s, out = [], x0 = Math.floor(w0/s), x1 = Math.floor(e0/s), y0 = Math.floor(s0/s), y1 = Math.floor(n0/s);
  for(var x = x0; x <= x1; x++) for(var y = y0; y <= y1; y++) out.push(lv+":"+x+"_"+y);
  return out;
}
/* sichtbare Kacheln einer Ebene (Kartenausschnitt plus etwas Rand) */
function vtKeys(lv){
  var b = map.getBounds(), dla = (b.getNorth() - b.getSouth())*0.1, dlo = (b.getEast() - b.getWest())*0.1;
  var ks = vtCover(lv, b.getSouth()-dla, b.getWest()-dlo, b.getNorth()+dla, b.getEast()+dlo);
  // New York hat eingebaute Daten: keine Kacheln mitten in der Stadt (auch nicht kurz beim Wechsel der Reise, bevor die Karte hinfliegt)
  ks = ks.filter(function(k){ var bb = vtBB(k).split(",").map(Number); return !inNYC({la:(bb[0]+bb[2])/2, lo:(bb[1]+bb[3])/2}); });
  return ks.length > 40 ? [] : ks;
}
function vtQuery(lv, bb){
  if(lv==="k") return "[out:json][timeout:25];node[amenity=bicycle_rental]("+bb+");out;";
  if(lv==="a") return "[out:json][timeout:25];(rel[type=route][route~\"^(subway|light_rail|monorail|ferry)$\"]("+bb+");rel[type=route][route=train][service!~\"^(long_distance|high_speed|night|car_shuttle)$\"]("+bb+");)->.r;.r out body;way(r.r)("+bb+");out skel geom;";
  if(lv==="b") return "[out:json][timeout:25];rel[type=route][route~\"^(tram|funicular)$\"]("+bb+")->.r;.r out body;way(r.r)("+bb+");out skel geom;"+
    "(way[railway=funicular]("+bb+");way[aerialway~\"^(cable_car|gondola)$\"]("+bb+"););out geom;node[railway=station][name]("+bb+");out;node[amenity=bicycle_rental]("+bb+");out;"+
    "rel[type=route][route~\"^(bus|trolleybus)$\"]("+bb+");out count;";
  return "[out:json][timeout:25];rel[type=route][route~\"^(bus|trolleybus)$\"]("+bb+")->.r;.r out body;way(r.r)("+bb+");out skel geom;";
}
/* eine Kachel laden; zu viele Daten (große Städte, große Kacheln) → in vier Teile zerlegen */
function vtFetch(k){
  var lv = k.charAt(0), bb = vtBB(k);
  return ovq(vtQuery(lv, bb)).catch(function(e){
    if(lv!=="a" || !e || e.message!=="zu viele Daten") throw e;
    var c = bb.split(",").map(Number), ms = (c[0]+c[2])/2, mw = (c[1]+c[3])/2, parts = [[c[0],c[1],ms,mw],[c[0],mw,ms,c[3]],[ms,c[1],c[2],mw],[ms,mw,c[2],c[3]]], els = [];
    return parts.reduce(function(pr, q){ return pr.then(function(){ return ovq(vtQuery(lv, q.map(function(v){ return v.toFixed(4); }).join(","))).then(function(j){ els = els.concat(j.elements||[]); }); }); }, Promise.resolve())
      .then(function(){ return {elements:els}; });
  }).then(function(j){ return vtParse(j, VTL[lv].tol); });
}
/* Kachel zerlegen: Linien (Verkehrsmittel:Name), ihre Wege, Stationen, Leihrad-Stationen, Zahl der Buslinien */
function vtParse(j, tol){
  var W = {}, used = {}, ln = {}, lw = {}, st = [], bk = [], nbus = 0;
  (j.elements||[]).forEach(function(e){
    var tg = e.tags || {};
    if(e.type==="way" && e.geometry){ if(!W[e.id]) W[e.id] = {g:simp(e.geometry.filter(Boolean).map(function(p){ return [+p.lon.toFixed(5), +p.lat.toFixed(5)]; }), tol), t:tg}; else if(e.tags) W[e.id].t = tg; }
    else if(e.type==="node" && tg.amenity==="bicycle_rental"){ if(!tg.shop && tg.bicycle_rental!=="shop") bk.push([+e.lon.toFixed(5), +e.lat.toFixed(5), String(tg.name || tg.network || "").slice(0, 60)]); }
    else if(e.type==="node" && tg.railway==="station" && tg.name) st.push([+e.lon.toFixed(5), +e.lat.toFixed(5), String(tg.name).slice(0, 60), DSTMODE[tg.station] || "train"]);
    else if(e.type==="count") nbus += +(tg.relations || tg.total || 0);
  });
  var add = function(m, k, n, c, ws){ var id = m+":"+k, l = ln[id] || (ln[id] = {m:m, k:k, n:"", c:""}), a = lw[id] || (lw[id] = []);
    if(c && !l.c) l.c = c; if(n && (!l.n || n.length < l.n.length)) l.n = n;
    ws.forEach(function(w){ used[w] = 1; if(W[w] && W[w].g.length > 1 && a.indexOf(w) < 0) a.push(w); }); };
  (j.elements||[]).forEach(function(r){
    var tg = r.tags || {}; if(r.type!=="relation" || tg.type!=="route") return;
    var m = DRMODE[tg.route], k = String(tg.ref || tg.name || "").trim().slice(0, 40); if(!m || !k) return;
    if(m==="train") m = railCls(k, 0, tg.service);
    if(m==="bus" && (tg.bus==="coach" || coachOf(k, tg.name, 0, [tg.network, tg.operator, tg.brand].join(" ")))) m = "long";
    add(m, k, String(tg.name || "").slice(0, 80), okCol(tg.colour || tg.color), (r.members||[]).filter(function(mb){ return mb.type==="way"; }).map(function(mb){ return mb.ref; }));
  });
  // Standseil- und Seilbahnen ohne Linien-Relation (z. B. die Elevadores in Lissabon)
  Object.keys(W).forEach(function(id){ var t = W[id].t; if(used[id] || !(t.railway==="funicular" || /^(cable_car|gondola)$/.test(t.aerialway||""))) return;
    var k = String(t.name || (t.aerialway ? "Seilbahn" : "Standseilbahn")).slice(0, 40); add("funi", k, k, "", [+id]); });
  var w = {}; Object.keys(lw).forEach(function(id){ if(!lw[id].length){ delete lw[id]; delete ln[id]; return; } lw[id].forEach(function(x){ w[x] = W[x].g; }); });
  return {at:Date.now(), v:VTV, ln:ln, lw:lw, w:w, st:st, bike:bk.slice(0, 3000), nbus:nbus};
}
/* feste Farbe je Linie ohne eigene Farbe in OpenStreetMap (gleich in jeder Kachel) */
function vtCol(m, k){ if(!/^(metro|light|tram)$/.test(m)) return DCOL[m] || "#5B6B7A"; var h = 0; for(var i = 0; i < k.length; i++) h = (h*31 + k.charCodeAt(i))|0; return DPAL[Math.abs(h) % DPAL.length]; }
/* sichtbare Kacheln zu einer Linienliste zusammensetzen: dieselbe Linie über mehrere Kacheln = eine Linie */
function vtAgg(keys){
  var L = {}, order = [], st = [], bk = [], seen = {}, nbus = 0, any = false;
  keys.forEach(function(k){ var t = VT.mem[k]; if(!t) return; any = true; nbus = Math.max(nbus, t.nbus || 0);
    Object.keys(t.ln).forEach(function(id){ var l = t.ln[id], o = L[id];
      if(!o){ o = L[id] = {m:l.m, k:l.k, n:l.n, c:l.c, w:{}, g:[]}; order.push(id); }
      if(!o.c && l.c) o.c = l.c; if(l.n && (!o.n || l.n.length < o.n.length)) o.n = l.n;
      (t.lw[id]||[]).forEach(function(w){ if(o.w[w] || !t.w[w]) return; o.w[w] = 1; o.g.push(t.w[w]); }); });
    t.st.forEach(function(s){ var x = "s"+s[0]+","+s[1]; if(!seen[x]){ seen[x] = 1; st.push(s); } });
    t.bike.forEach(function(s){ var x = "b"+s[0]+","+s[1]; if(!seen[x]){ seen[x] = 1; bk.push(s); } });
  });
  if(!any) return {tr:null, bus:null};
  var mk = function(bus){ var lines = [], feats = [];
    order.filter(function(id){ return (L[id].m==="bus")===bus; }).sort(function(a, b){ return natCmp(L[a].k, L[b].k); }).forEach(function(id){
      var l = L[id]; if(!l.g.length) return; if(!l.c) l.c = vtCol(l.m, l.k);
      lines.push({m:l.m, k:l.k, n:l.n, c:l.c});
      feats.push({type:"Feature", properties:{m:l.m, id:id, k:l.k, c:l.c}, geometry:{type:"MultiLineString", coordinates:l.g}}); });
    var sl = lnSlots(lines); feats.forEach(function(f){ f.properties.o = sl[f.properties.id] || 0; });
    return {lines:lines, geo:{type:"FeatureCollection", features:feats}}; };
  var tr = mk(false), bs = mk(true), has = {}; tr.lines.forEach(function(l){ has[l.m] = 1; });
  tr.st = st.filter(function(s){ return has[s[3]] || (s[3]==="train" && (has.sbahn || has.reg || has.long)); }); tr.bike = bk.slice(0, 3000); tr.nbus = nbus;
  var hasC = keys.some(function(k){ return k.charAt(0)==="c" && VT.mem[k]; });
  return {tr:tr, bus:hasC ? bs : null};
}
/* Gerätespeicher je Kachel (IndexedDB), älteste fliegen ab VTMAX Kacheln raus */
function vtGet(k){ return idbDo("readonly", function(st){ return st.get("vt:"+k); }).then(function(r){ return r && r.data && r.data.at && r.data.v===VTV ? r.data : null; }).catch(function(){ return null; }); }
function vtPut(k, v){
  idbDo("readwrite", function(st){ st.put({id:"vt:"+k, data:v}); }).catch(function(){});
  var ix = []; try { ix = JSON.parse(lsGet("rp-vt")||"[]"); } catch(e){} if(!Array.isArray(ix)) ix = [];
  ix = ix.filter(function(x){ return x!==k; }); ix.push(k);
  var old = ix.length > VTMAX ? ix.splice(0, ix.length - VTMAX) : [];
  lsSet("rp-vt", JSON.stringify(ix));
  if(old.length) idbDo("readwrite", function(st){ old.forEach(function(x){ st.delete("vt:"+x); }); }).catch(function(){});
}
/* welche Ebenen gebraucht werden: Verkehrsmittel eingeschaltet oder Ebenen-Menü offen */
function vtWant(){
  if(!dynOn()) return {};
  if(tlOn() || cpView()) return {k:!!layers.bike}; // Linien kommen aus dem Stadtpaket oder von Transitland, aus OpenStreetMap nur noch Leihrad-Stationen
  var open = !$("layers").hidden && !trRO(), rail = DMODES.some(function(m){ return m[0]!=="bus" && dOn(m[0]); }) || dWant;
  return {a:rail || open, b:rail || open || layers.bike, c:dOn("bus") || (open && !!dOpen.bus && !trRO())};
}
/* Karte bewegt, Ebene geschaltet: sichtbare Kacheln bestimmen, fehlende laden, Linien neu zusammensetzen */
function vtView(){
  if(!mapReady || !map) return;
  if(ctxSync()){ applyLayers(); return; } // Kartenort oder Quelle gewechselt; applyLayers ruft vtView erneut
  var z = map.getZoom(), w = vtWant(), keys = [];
  Object.keys(VTL).forEach(function(lv){ if(w[lv] && z >= VTL[lv].z) keys = keys.concat(vtKeys(lv)); });
  VT.keys = keys; VT.q = VT.q.filter(function(k){ return keys.indexOf(k) > -1; });
  keys.forEach(function(k){ if(VT.mem[k] || VT.st[k]) return; vtLoad(k); });
  vtApply(); vtPump();
}
function vtLoad(k){
  VT.st[k] = "load";
  vtGet(k).then(function(v){
    if(v){ VT.mem[k] = v; VT.st[k] = ""; if(Date.now() - v.at > 60*864e5 && navigator.onLine){ VT.st[k] = "old"; VT.q.push(k); vtPump(); } vtApply(); return; }
    if(!navigator.onLine){ VT.st[k] = "off"; vtApply(); return; }
    if(VT.keys.indexOf(k) < 0){ delete VT.st[k]; return; }
    VT.q.push(k); vtPump();
  });
}
/* höchstens VTPAR Abfragen gleichzeitig (Overpass); weggeschobene Kacheln fallen aus der Warteschlange */
function vtPump(){
  // zuerst Bahnen, dann die Kacheln nahe der Kartenmitte
  if(VT.q.length > 1 && mapReady){ var c = map.getCenter(), sc = function(k){ var b = vtBB(k).split(",").map(Number); return (k.charAt(0)==="a" ? 0 : k.charAt(0)==="b" ? 1 : 2)*100 + Math.abs((b[0]+b[2])/2 - c.lat) + Math.abs((b[1]+b[3])/2 - c.lng); };
    VT.q.sort(function(a, b){ return sc(a) - sc(b); }); }
  while(VT.run < VTPAR && VT.q.length){
    var k = VT.q.shift(); if(VT.keys.indexOf(k) < 0){ if(VT.st[k]==="load") delete VT.st[k]; continue; }
    VT.run++; VT.st[k] = VT.st[k] || "load";
    (function(k){ vtFetch(k).then(function(v){ VT.mem[k] = v; VT.st[k] = ""; delete VT.fail[k]; vtPut(k, v); },
      function(){
        // Overpass ausgelastet: zweimal mit Pause neu versuchen, erst dann Fehler zeigen
        var n = VT.fail[k] = (VT.fail[k]||0) + 1;
        if(VT.mem[k]){ VT.st[k] = ""; return; }
        if(n <= VTBACK.length && navigator.onLine){ VT.st[k] = "wait"; setTimeout(function(){ if(VT.st[k]!=="wait") return; VT.st[k] = "load"; VT.q.push(k); vtPump(); }, VTBACK[n-1]); }
        else VT.st[k] = "err"; })
      .then(function(){ VT.run--; vtApply(); vtPump(); }); })(k);
  }
  vtBusy();
}
function vtRetry(){ Object.keys(VT.st).forEach(function(k){ if(VT.st[k]==="err" || VT.st[k]==="off"){ delete VT.st[k]; delete VT.fail[k]; } }); vtView(); }
function vtStat(){ var s = {load:0, err:0, off:0, ok:0}; VT.keys.forEach(function(k){ var x = VT.st[k]; if(VT.mem[k]) s.ok++; else if(x==="err") s.err++; else if(x==="off") s.off++; else s.load++; }); return s; }
function vtBusy(){} // kein Ladekreis am Ebenen-Knopf (lief als Strich durch die Knopfleiste); der Stand steht im Ebenen-Menü
function vtApply(){
  srcSync(); // Paket geladen/fehlgeschlagen, Transitland abgelehnt: Quelle neu bestimmen
  // Arbeitsspeicher: nur sichtbare Kacheln und die zuletzt gesehenen behalten
  var mk = Object.keys(VT.mem);
  if(mk.length > VTMEM) mk.filter(function(k){ return VT.keys.indexOf(k) < 0; }).sort(function(a, b){ return VT.mem[a].at - VT.mem[b].at; }).slice(0, mk.length - VTMEM).forEach(function(k){ delete VT.mem[k]; delete VT.st[k]; });
  var sig = VT.keys.filter(function(k){ return VT.mem[k]; }).map(function(k){ return k+"@"+VT.mem[k].at; }).join("|");
  if(cpView()){ if(sig!==VT.sig){ VT.sig = sig; var ag0 = vtAgg(VT.keys); CPBIKE = ag0.tr ? ag0.tr.bike : []; CPSIG = ""; } cpList(); scheduleOverlay(); return; }
  if(tlOn()){ if(sig!==VT.sig){ VT.sig = sig; var ag = vtAgg(VT.keys); TL.bike = ag.tr ? ag.tr.bike : []; } tlList(); vtBusy(); dApplyMap(); scheduleOverlay(); return; }
  if(sig!==VT.sig){ VT.sig = sig; VV = vtAgg(VT.keys);
    if(dWant && VV.tr){ var ms = dModes().filter(function(m){ return m!=="bus"; }); if(ms.length){ dWant = false; if(!ms.some(dOn)){ DL[ms[0]] = 1; lsSet("rp-dl", JSON.stringify(DL)); } } }
    dData(); }
  vtBusy(); dApplyMap(); destUi(); scheduleOverlay();
}
/* ---------- ÖPNV aus Transitland ----------
   Fertige Vektorkacheln mit Linien und Haltestellen aus den offiziellen Fahrplänen (GTFS) – wie Apple Karten: nichts wird live
   zusammengesucht, die Karte zeichnet nur fertige Stücke. Ersetzt die Overpass-Abfragen für Linien; ohne (gültigen) Schlüssel bleibt das Kachelraster oben.
   Kostenlos nur nicht kommerziell (Tarif „Explorer“, faire Nutzung); Linien ab Zoom 9, Busse ab Zoom 12. */
var TLKEY = ""; // Schlüssel kommt nicht ins öffentliche Repo: wird auf dem Gerät eingetragen (Menü → Einstellungen, rp-tlkey)
var TL = {bad:false, err:0, tm:0, bike:[], msg:false, cfg:lsGet("rp-tlcfg") || ""};
var TLZ = OV.z.tl, TLZB = OV.z.tlBus;
/* Schlüssel: eigener auf dem Gerät (Einstellungen) vor dem gemeinsamen aus Firebase (config/transit, nur für Angemeldete lesbar) */
function tlKey(){ return TL.bad ? "" : (lsGet("rp-tlkey") || TL.cfg || TLKEY); }
function tlCfgLoad(){
  var db = fbDb; if(!db) return;
  // Schlüsselfeld tolerant lesen (tlkey, auch tikey/TLKey vertippt)
  function keyOf(o){ o = o || {}; for(var f in o){ if(/^t[il]_?key$/i.test(f.trim()) && String(o[f] || "").trim()) return String(o[f]).trim(); } return ""; }
  function done(k, st){
    TL.cfgSt = st; refreshSettings();
    if(k===TL.cfg) return;
    TL.cfg = k; if(k) lsSet("rp-tlcfg", k); else { try { localStorage.removeItem("rp-tlcfg"); } catch(e){} }
    TL.bad = false; TL.nst = 0; TL.sig = ""; applyLayers(); refreshSettings();
  }
  function fail(e){ TL.cfgSt = "Lesen aus Firebase fehlgeschlagen ("+((e && e.code) || "Fehler")+")"; refreshSettings(); }
  db.collection("config").doc("transit").get().then(function(d){
    var k = d.exists ? keyOf(d.data()) : "";
    if(k) return done(k, "");
    // Dokument mit anderer ID (z. B. automatische ID): ganze Sammlung durchsuchen
    db.collection("config").limit(20).get().then(function(q){
      var hit = "", ids = [];
      q.forEach(function(x){ ids.push(x.id); if(!hit) hit = keyOf(x.data()); });
      done(hit, hit ? "" : !ids.length ? "Sammlung config ist leer" : d.exists ? "Feld tlkey fehlt oder ist leer" : "Kein Dokument mit Feld tlkey (gefunden: "+ids.join(", ")+")");
    }, fail);
  }, fail);
}
function keyAdmin(){ return !!(PROF && String(PROF.nameLower || PROF.name || "").toLowerCase()==="ferdinand"); }
function tlOn(){ return !!tlKey() && dynOn() && !cpView(); }
function tlUrl(l){ return "https://transit.land/api/v2/tiles/"+l+"/tiles/{z}/{x}/{y}.pbf?apikey="+encodeURIComponent(tlKey()); }
/* GTFS-Grundtyp → Verkehrsmittel der App (S-Bahn und Regionalzüge sind in GTFS „Bahn“) */
var TLMODE = {0:"tram", 1:"metro", 2:"train", 3:"bus", 11:"bus", 4:"ferry", 5:"tram", 6:"funi", 7:"funi", 12:"light"};
/* manche Verbünde liefern erweiterte GTFS-Typen (Bremen/VBN: 700 Bus, 900 Tram) – ohne Zuordnung wurden Busse als Züge gezeichnet */
var TLEXT = [[100, 200, 2], [200, 300, 3], [400, 405, 1], [405, 406, 12], [700, 800, 3], [800, 900, 11], [900, 1000, 0], [1000, 1100, 4], [1200, 1300, 4], [1300, 1500, 6]];
function tlBasic(t){ t = +t; for(var i = 0; i < TLEXT.length; i++) if(t >= TLEXT[i][0] && t < TLEXT[i][1]) return TLEXT[i][2]; return t; }
function tlMode(t){ return TLMODE[tlBasic(t)] || "train"; }
var TLK = ["to-string", ["coalesce", ["get","route_short_name"], ["get","route_long_name"], ""]];
/* Bahn-Art je Linienname (TLCLS, aus den geladenen Kacheln per railCls): Kartenausdrücke kennen keine regulären Ausdrücke, daher eine Liste je Art */
var TLCLS = {}, TLBUS = {}, TLSL = {}, TLM, TLID, TLC, TLO; // TLBUS: Fernbus-Linien (als Fernverkehr gezeichnet)
function tlExprs(){
  var g = {}, rail = "train";
  Object.keys(TLCLS).forEach(function(k){ var c = TLCLS[k]; if(c!=="train" && k) (g[c] = g[c] || []).push(k); });
  var cs = Object.keys(g); if(cs.length){ rail = ["match", TLK]; cs.forEach(function(c){ rail.push(g[c], c); }); rail.push("train"); }
  var rt = ["to-number", ["get","route_type"], 0], bk = Object.keys(TLBUS).filter(Boolean);
  var bus = ["case", ["all", [">=", rt, 200], ["<", rt, 300]], "long"].concat(bk.length ? [["match", TLK, bk, "long", "bus"]] : ["bus"]);
  var tb = ["to-number", ["get","route_type_basic"], -1], ext = ["case"]; TLEXT.forEach(function(e){ ext.push(["all", [">=", tb, e[0]], ["<", tb, e[1]]], e[2]); }); ext.push(tb);
  TLM = ["match", ext, 0,"tram", 1,"metro", 2,rail, 3,bus, 11,"bus", 4,"ferry", 5,"tram", 6,"funi", 7,"funi", 12,"light", rail];
  TLID = ["concat", TLM, ":", TLK];
  var sg = {}; Object.keys(TLSL).forEach(function(id){ var v = TLSL[id]; if(v) (sg[v] = sg[v] || []).push(id); });
  // Transitland: kein Versatz. Jede Linie (oft je Richtung) hat ihren eigenen, grob vereinfachten Verlauf; versetzt kreuzten sich die
  // Linien und spiegelten sich in der Gegenrichtung (Ferdinand 30.10., Bremen/München). Ohne Versatz liegen gemeinsame Strecken deckungsgleich.
  // Sauber nebeneinander nur mit gemeinsamen Gleisen (Stadtpakete). sg bleibt für das Menü.
  TLO = 0;
  TLC = ["case", ["==", ["length", ["to-string", ["get","route_color"]]], 7], ["to-string", ["get","route_color"]],
    ["match", TLM, "metro", DCOL.metro, "light", DCOL.light, "tram", DCOL.tram, "funi", DCOL.funi, "ferry", DCOL.ferry, "sbahn", DCOL.sbahn, "reg", DCOL.reg, "long", DCOL.long, "bus", OV.col.bus, DCOL.train]];
}
tlExprs();
function TLLBL(){ return ["concat", "tb|", TLK, "|", ["case", ["==", TLM, "bus"], mkCol(token("--bus")||OV.col.bus), TLC], "||", isDark() ? "d" : "l"]; }
function tlWidth(){ return lnWidth(TLM); }
/* neue Linien-Arten bekannt: Ausdrücke neu setzen */
function tlRestyle(){
  tlExprs(); if(!mapReady || !map.getLayer("tl-rail")) return;
  map.setPaintProperty("tl-rail", "line-color", TLC); map.setPaintProperty("tl-rail", "line-width", tlWidth()); map.setPaintProperty("tl-rail", "line-offset", lnOffset(TLO));
  map.setPaintProperty("tl-ferry", "line-color", OV.col.ferry); if(map.getLayer("tl-lbl")) map.setLayoutProperty("tl-lbl", "icon-image", TLLBL());
}
// Haltestelle mit Bahn (Tram, Metro, Zug; auch erweiterte GTFS-Typen): ganze Zahlen in der Liste prüfen, sonst steckt „0“ auch in „700“ (Bus)
var TLRAIL = ["any"].concat([0, 1, 2, 12, 100, 101, 102, 103, 105, 106, 109, 400, 401, 402, 900].reduce(function(a, n){
  return a.concat(["[", ","].reduce(function(b, p){ return b.concat(["]", ","].map(function(q){ return ["in", p+n+q, ["to-string", ["get","route_types_basic"]]]; })); }, [])); }, []));
/* Haltestellen: kleine weiße Punkte mit dunklem Rand, schon ab Zoom 11 erkennbar */
function ovSm(me){ var c = OV.col.sm, e = ["match", me]; Object.keys(c).forEach(function(k){ if(k!=="x") e.push(k, c[k]); }); e.push(c.x); return e; } // Farbe je Verkehrsmittel als Ausdruck
// Umstiegsstation wie bei Apple Karten: größerer weißer Punkt mit dunklem Rand (statt der Farbe eines Verkehrsmittels)
function STPAINT(me){ return {"circle-color":OV.col.stop, "circle-stroke-color":["case", STX, OV.col.sm.x, ovSm(me || ["get","m"])], "circle-stroke-width":ovZ(OV.w.stopRim),
  "circle-radius":ovZx(OV.w.stop, OV.w.stopX), "circle-opacity":ovZ(OV.op.stop)}; }
function tlSetup(){
  if(!mapReady || !tlKey()) return;
  if(map.getSource("tl-r")){ if(TL.k!==tlKey()){ TL.k = tlKey(); ["tl-r","tl-s"].forEach(function(s){ var src = map.getSource(s); if(src && src.setTiles) src.setTiles([tlUrl(s==="tl-r" ? "routes" : "stops")]); }); } return; }
  TL.k = tlKey();
  var gl = !!map.getStyle().glyphs, halo = isDark() ? "#2C2B28" : "#ffffff", none = ovLay("none"), bef = map.getLayer("dtr") ? "dtr" : undefined;
  map.addSource("tl-r", {type:"vector", tiles:[tlUrl("routes")], minzoom:0, maxzoom:14, attribution:"ÖPNV: Transitland"});
  map.addSource("tl-s", {type:"vector", tiles:[tlUrl("stops")], minzoom:0, maxzoom:14});
  // unsichtbare Linie: lädt die Kacheln, damit das Menü die Linien im Ausschnitt kennt, auch wenn noch nichts eingeschaltet ist
  map.addLayer({id:"tl-probe", type:"line", source:"tl-r", "source-layer":"routes", minzoom:TLZ, paint:{"line-opacity":0, "line-width":1}, layout:{visibility:"none"}}, bef);
  map.addLayer({id:"tl-bus", type:"line", source:"tl-r", "source-layer":"routes", minzoom:Math.max(TLZB, BUSZ), paint:{"line-color":token("--bus")||OV.col.bus, "line-width":ovZ(OV.w.tlBus), "line-opacity":OV.op.bus}, layout:none}, bef);
  map.addLayer({id:"tl-rail", type:"line", source:"tl-r", "source-layer":"routes", minzoom:TLZ, paint:{"line-color":TLC,
    "line-width":tlWidth(), "line-offset":lnOffset(TLO)}, layout:none}, bef); ovCase("tl-rail");
  map.addLayer({id:"tl-ferry", type:"line", source:"tl-r", "source-layer":"routes", minzoom:TLZ, paint:{"line-color":OV.col.ferry, "line-width":ovZ(OV.w.tlFerry), "line-opacity":OV.op.tlFerry}, layout:ovLay("none")}, bef);
  map.addLayer({id:"tl-st", type:"circle", source:"tl-s", "source-layer":"stops", minzoom:11,
    filter:["any", ["all", ["==", ["get","location_type"], 1], ["any", ["==", ["to-string", ["get","route_types_basic"]], "[]"], TLRAIL]], ["all", ["==", ["get","location_type"], 0], ["!", ["has","parent_station"]], TLRAIL]],
    paint:STPAINT("x"), layout:{visibility:"none"}});
  map.addLayer({id:"tl-bst", type:"circle", source:"tl-s", "source-layer":"stops", minzoom:15, filter:["all", ["==", ["get","location_type"], 0], ["in", "3", ["to-string", ["get","route_types_basic"]]]],
    paint:STPAINT("bus"), layout:{visibility:"none"}});
  map.addLayer({id:"tl-lbl", type:"symbol", source:"tl-r", "source-layer":"routes", minzoom:13.5, layout:Object.assign(TPLINE(TLK, TLC), {"icon-image":TLLBL(), "symbol-spacing":420, "icon-padding":10})}); // Plakette in der Farbe der eigenen Linie (Bus: Busblau) statt Text in der Datenfarbe: rote Expressbus-Nummern wirkten wie Beschriftung der Red Line
  if(!gl) return; // nur noch der Stationsname braucht die Schrift der Karte; Linien-Plaketten sind Bilder
  map.addLayer({id:"tl-st-lbl", type:"symbol", source:"tl-s", "source-layer":"stops", minzoom:14, filter:["==", ["get","location_type"], 1], layout:{visibility:"none", "text-field":["to-string", ["get","stop_name"]], "text-font":["Noto Sans Regular"], "text-size":11, "text-anchor":"top", "text-offset":[0,.7], "text-max-width":9, "text-optional":true},
    paint:{"text-color":isDark() ? "#d5dde5" : "#17212c", "text-halo-color":halo, "text-halo-width":1.4}});
}
/* Sichtbarkeit und Filter: eingeschaltete Verkehrsmittel, ausgeblendete Linien */
function tlApply(){
  tlSetup(); attrSync();
  if(!mapReady || !map.getLayer("tl-rail")){ lkApply(); return; }
  var on = tlOn() && !trRO(), ms = on ? DMODES.map(function(m){ return m[0]; }).filter(dOn) : [], rail = ms.filter(function(m){ return m!=="bus"; });
  var off = ["!", ["in", TLID, ["literal", Object.keys(DOFF)]]], vis = function(l, v){ if(map.getLayer(l)) map.setLayoutProperty(l, "visibility", v ? "visible" : "none"); };
  vis("tl-probe", on && (ms.length || !$("layers").hidden || dWant));
  vis("tl-rail", rail.length); vis("tl-ferry", rail.indexOf("ferry") > -1); vis("tl-lbl", ms.length); vis("tl-st", false); vis("tl-st-lbl", false); // Haltestellen zeichnet dst (Symbol, Name, Linien), nicht mehr als Kreis
  vis("tl-bus", ms.indexOf("bus") > -1); vis("tl-bst", false);
  map.setFilter("tl-rail", lnZ(["all", ["!=", TLM, "ferry"], ["!=", TLM, "bus"], ["in", TLM, ["literal", rail]], off], TLM));
  map.setFilter("tl-ferry", lnZ(["all", ["==", TLM, "ferry"], off], TLM));
  map.setFilter("tl-bus", ["all", ["==", TLM, "bus"], off]);
  if(map.getLayer("tl-lbl")) map.setFilter("tl-lbl", ["all", ["in", TLM, ["literal", ms]], off]);
  lkApply();
}
/* ---------- Linienkarte: ÖPNV-Linien je Land aus OpenStreetMap (GitHub Action „Linienkarte“, Zweig linienkarte) ----------
   Ersetzt außerhalb der Stadtpakete die Linien von Transitland/Overpass auf der Karte: echte Gleise, Kurven rund, Linien auf
   gemeinsamer Strecke sauber nebeneinander (je Gleis-Abschnitt ein fester Platz o je Linie). Eine PMTiles-Datei je Land,
   gelesen per Range-Anfrage. Menü, Haltestellen und Busse kommen weiter von Transitland bzw. OpenStreetMap. */
var LKURL = "https://raw.githubusercontent.com/ferdinand-cloud/Reiseplanung/linienkarte/", LK = {l:null, st:"", add:{}};
function lkIndex(){
  if(LK.st) return; LK.st = "load";
  try { var c = JSON.parse(lsGet("rp-lk") || "null"); if(c && Date.now() - c.t < 864e5){ LK.l = c.l; LK.st = "ok"; return; } } catch(e){}
  fetch(LKURL + "index.json").then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){ LK.l = (j && j.l) || []; LK.st = "ok"; lsSet("rp-lk", JSON.stringify({t:Date.now(), l:LK.l})); dApplyMap(); })
    .catch(function(){ LK.l = []; LK.st = "err"; setTimeout(function(){ LK.st = ""; }, 120000); });
}
if(typeof pmtiles!=="undefined" && typeof maplibregl!=="undefined" && maplibregl.addProtocol){ try { maplibregl.addProtocol("pmtiles", new pmtiles.Protocol().tile); } catch(e){} }
/* Länder der Linienkarte im Ausschnitt (ab Zoom 5) */
function lkHere(){
  if(!mapReady || !LK.l || map.getZoom() < 5) return [];
  var b = map.getBounds(), w = b.getWest(), e = b.getEast(), s = b.getSouth(), n = b.getNorth();
  return LK.l.filter(function(x){ var q = x.bb; return q && !(q[0] > e || q[2] < w || q[1] > n || q[3] < s); });
}
/* zeigt die Karte gerade Linien aus der Linienkarte? (außerhalb New York; auch in Stadtpaket-Städten – das Paket liefert dort Menü, Haltestellen und Routen,
   die Linienkarte zeichnet die Linien: echte Gleise, gerundet, gleiche Farbe = ein Strich. Ohne Netz zeichnet das Paket selbst) */
function lkOn(){ return dynOn() && !trRO() && navigator.onLine!==false && lkHere().length > 0; }
function lkApply(){
  if(!mapReady) return;
  lkIndex();
  var on = lkOn(), ms = on ? DMODES.map(function(m){ return m[0]; }).filter(dOn) : [], rail = ms.filter(function(m){ return m!=="bus"; }), here = on ? lkHere() : [];
  var off = ["!", ["in", ["concat", ["get","m"], ":", ["get","k"]], ["literal", Object.keys(DOFF)]]];
  if(typeof pmtiles!=="undefined") here.forEach(function(x){ if(LK.add[x.id]) return; LK.add[x.id] = 1; var id = "lk-"+x.id; if(map.getSource(id)) return;
    map.addSource(id, {type:"vector", url:"pmtiles://"+LKURL+x.id+".pmtiles", attribution:"ÖPNV-Linien © OpenStreetMap"});
    map.addLayer({id:id+"-ln", type:"line", source:id, "source-layer":"lines", paint:{"line-color":["case", ["==", ["get","m"], "ferry"], OV.col.ferry, ["==", ["length", ["get","c"]], 7], ["get","c"], ["match", ["get","m"], "metro", DCOL.metro, "light", DCOL.light, "tram", DCOL.tram, "funi", DCOL.funi, "ferry", DCOL.ferry, "sbahn", DCOL.sbahn, "reg", DCOL.reg, "long", DCOL.long, DCOL.train]],
      "line-width":lnWidth(["get","m"]), "line-offset":lnOffset(["get","o"])}, layout:ovLay("none", {"line-sort-key":["get","o"]})}, ovBelow()); ovCase(id+"-ln");
    map.addLayer({id:id+"-lbl", type:"symbol", source:id, "source-layer":"lines", minzoom:OV.z.lineBadge, layout:TPLINE(["coalesce", ["get","ks"], ["get","k"]], ["case", ["==", ["length", ["get","c"]], 7], ["get","c"], ["match", ["get","m"], "metro", DCOL.metro, "light", DCOL.light, "tram", DCOL.tram, "funi", DCOL.funi, "ferry", DCOL.ferry, "sbahn", DCOL.sbahn, "reg", DCOL.reg, "long", DCOL.long, DCOL.train]])}, map.getLayer("dst-lbl") ? "dst-lbl" : map.getLayer("dst-ic") ? "dst-ic" : undefined); }); // unter den Stationen: Stationsnamen haben Vorrang vor Linien-Plaketten
  Object.keys(LK.add).forEach(function(cc){ var vis = on && rail.length && here.some(function(x){ return x.id===cc; }), f = ["all", ["in", ["get","m"], ["literal", rail]], off];
    ["-ln", "-lbl"].forEach(function(x){ var l = "lk-"+cc+x; if(!map.getLayer(l)) return;
      map.setLayoutProperty(l, "visibility", vis ? "visible" : "none");
      if(vis) map.setFilter(l, x==="-ln" ? lnZ(f) : f); }); });
  // Linien von Transitland und Overpass ausblenden, solange die Linienkarte sie zeichnet
  if(on){ ["tl-rail","tl-ferry","tl-lbl","dtr","dtr-f","dtr-lbl"].forEach(function(l){ if(map.getLayer(l)) map.setLayoutProperty(l, "visibility", "none"); }); }
}
/* Kachel-Inhalt (eigene Funktion, damit Tests Linien vorgeben können) */
function tlFeats(){ try { return map.getSource("tl-r") ? map.querySourceFeatures("tl-r", {sourceLayer:"routes"}) : []; } catch(e){ return []; } }
/* eine Transitland-Linie → {m, k, c} (Verkehrsmittel der App, Nummer, Farbe) */
function tlLineOf(p){
  var m = tlMode(p.route_type_basic), k = String(p.route_short_name || p.route_long_name || "").trim().slice(0, 40); if(!k) return null;
  if(m==="bus" && (k in TLBUS || coachOf(k, p.route_long_name, p.route_type, p.agency_name))) m = "long";
  if(m==="train") m = TLCLS[k] || (railCls(k, p.route_type)==="train" && p.route_long_name ? railCls(p.route_long_name, p.route_type) : railCls(k, p.route_type));
  return {m:m, k:k, c:okCol(p.route_color) || vtCol(m, k)};
}
function tlStopFeats(){ try { return map.getSource("tl-s") ? map.querySourceFeatures("tl-s", {sourceLayer:"stops"}) : []; } catch(e){ return []; } }
/* Haltestellen wie Apple Karten (Ferdinand 01.11.): Transitland-Haltestellen tragen keine Linien – Linien sind die Verläufe, die an der Haltestelle
   vorbeiführen (Bus ≤ 30 m, Bahnhof ≤ 120 m). Ergebnis im Format der übrigen Haltestellen [lo, la, Name, Verkehrsmittel, Bedeutung, Plaketten],
   gezeichnet über dst (Symbol je Verkehrsmittel, Name, Linien) statt als Kreis */
var TLSTMAX = 600;
function tlStopsOf(b){
  var R = {rail:[], bus:[], sig:""}, W = b.getWest(), E = b.getEast(), S = b.getSouth(), N = b.getNorth(), cs = .002, G = {}, kx = Math.cos((S+N)/2*Math.PI/180);
  var en = {}; DMODES.forEach(function(m){ if(dOn(m[0])) en[m[0]] = 1; }); if(en.train || en.sbahn || en.reg || en.long) en.train = 1;
  tlFeats().forEach(function(f){ var p = f.properties || {}, g = f.geometry; if(p.clustered || !g) return; var L = tlLineOf(p); if(!L || DOFF[L.m+":"+L.k]) return;
    (g.type==="LineString" ? [g.coordinates] : g.type==="MultiLineString" ? g.coordinates : []).forEach(function(c){
      for(var i = 1; i < c.length; i++){ var a = c[i-1], d = c[i];
        if(Math.max(a[0], d[0]) < W - .003 || Math.min(a[0], d[0]) > E + .003 || Math.max(a[1], d[1]) < S - .002 || Math.min(a[1], d[1]) > N + .002) continue;
        var x0 = Math.floor(Math.min(a[0], d[0])/cs), x1 = Math.floor(Math.max(a[0], d[0])/cs), y0 = Math.floor(Math.min(a[1], d[1])/cs), y1 = Math.floor(Math.max(a[1], d[1])/cs);
        if((x1-x0+1)*(y1-y0+1) > 900) continue;
        for(var x = x0; x <= x1; x++) for(var y = y0; y <= y1; y++) (G[x+":"+y] = G[x+":"+y] || []).push([a, d, L]); } }); });
  var segD = function(q, a, d){ var ax = (d[0]-a[0])*kx, ay = d[1]-a[1], px = (q[0]-a[0])*kx, py = q[1]-a[1], l = ax*ax + ay*ay, t = l ? Math.max(0, Math.min(1, (px*ax + py*ay)/l)) : 0; return Math.hypot(px - t*ax, py - t*ay)*111320; };
  var seen = {}, n = 0;
  tlStopFeats().forEach(function(f){ if(n >= TLSTMAX) return; var p = f.properties || {}, g = f.geometry; if(!g || g.type!=="Point") return; var q = g.coordinates;
    if(q[0] < W || q[0] > E || q[1] < S || q[1] > N) return;
    var lt = +p.location_type || 0, ty = (String(p.route_types_basic || "").match(/\d+/g) || []).map(function(t){ return tlMode(t); }), busOnly = ty.length > 0 && ty.every(function(m){ return m==="bus"; });
    if(lt > 1 || (lt===0 && p.parent_station && !busOnly)) return; // Bahnsteige gehören zum Bahnhof
    var key = String(p.onestop_id || p.stop_id || "")+"|"+String(p.stop_name || "")+"|"+q[0].toFixed(4)+","+q[1].toFixed(4); if(seen[key]) return; seen[key] = 1;
    var rad = lt===1 ? 120 : 30, ls = {}, cx = Math.floor(q[0]/cs), cy = Math.floor(q[1]/cs);
    for(var x = cx-1; x <= cx+1; x++) for(var y = cy-1; y <= cy+1; y++) (G[x+":"+y] || []).forEach(function(sg){ var L = sg[2], id = L.m+":"+L.k; if(ls[id] || segD(q, sg[0], sg[1]) > (L.m==="bus" ? 30 : rad)) return; ls[id] = L; });
    var all = Object.keys(ls).map(function(id){ return ls[id]; }).filter(function(L){ return en[L.m] || (L.m!=="bus" && en.train && railFam(L.m)); });
    var rl = all.filter(function(L){ return L.m!=="bus"; }), bl = all.filter(function(L){ return L.m==="bus"; });
    var lb = function(a){ var u = {}; return a.sort(function(x, y){ return natCmp(x.k, y.k); }).filter(function(L){ if(u[L.k]) return false; u[L.k] = 1; return true; }).slice(0, 12).map(function(L){ return L.k+","+L.c; }).join(";"); };
    var nm = String(p.stop_name || "").slice(0, 60);
    var rm = rl.length ? DMODES.map(function(x){ return x[0]; }).filter(function(m){ return rl.some(function(L){ return L.m===m; }); })[0] : ty.filter(function(m){ return m!=="bus"; })[0];
    if(rm && (rl.length || !busOnly) && (en[rm] || (railFam(rm) && en.train))){ var nc = {}; rl.forEach(function(L){ nc[L.c] = 1; });
      R.rail.push([q[0], q[1], nm, rm, lt===1 ? (Object.keys(nc).length > 1 ? 3 : 2) : 1, lb(rl)]); n++; }
    if(bl.length || (busOnly && en.bus)){ if(!en.bus) return; R.bus.push([q[0], q[1], nm, "bus", 1, lb(bl)]); n++; } });
  R.sig = R.rail.length+":"+R.bus.length+":"+R.rail.concat(R.bus).map(function(x){ return x[2].length+x[5].length; }).reduce(function(a, b2){ return (a*31 + b2) % 1e9; }, 7)+":"+Object.keys(en).join(",")+":"+Object.keys(DOFF).length;
  return R;
}
/* Linien im Kartenausschnitt fürs Menü: Verkehrsmittel → einzelne Linien */
function tlList(){
  if(!tlOn() || !mapReady) return;
  var z = map.getZoom(), b = map.getBounds(), L = {}, ids = [], nc = 0;
  if(z >= TLZ) tlFeats().forEach(function(f){
    var p = f.properties || {}; if(p.clustered) return;
    var m = tlMode(p.route_type_basic), k = String(p.route_short_name || p.route_long_name || "").trim().slice(0, 40); if(!k) return;
    if(m==="bus" && (k in TLBUS || coachOf(k, p.route_long_name, p.route_type, p.agency_name))){ if(!(k in TLBUS)){ TLBUS[k] = 1; nc++; } m = "long"; }
    if(m==="train"){ if(!(k in TLCLS)){ if(nc > 3000) TLCLS = {}; TLCLS[k] = railCls(k, p.route_type) === "train" && p.route_long_name ? railCls(p.route_long_name, p.route_type) : railCls(k, p.route_type); nc++; } m = TLCLS[k]; }
    var bb = null; try { bb = JSON.parse(p.bbox || "null"); } catch(e){}
    if(bb && (bb[0] > b.getEast() || bb[2] < b.getWest() || bb[1] > b.getNorth() || bb[3] < b.getSouth())) return;
    var id = m+":"+k, c = okCol(p.route_color);
    if(!L[id]){ L[id] = {m:m, k:k, n:String(p.route_long_name || "").slice(0, 80), c:c}; ids.push(id); } else if(!L[id].c && c) L[id].c = c;
  });
  var mk = function(bus){ return ids.filter(function(id){ return (L[id].m==="bus")===bus; }).sort(function(a, b2){ return natCmp(L[a].k, L[b2].k); })
    .map(function(id){ var l = L[id]; if(!l.c) l.c = vtCol(l.m, l.k); return l; }); };
  if(nc){ tlRestyle(); tlApply(); }
  var ST = z >= OV.z.stop + 1 ? tlStopsOf(b) : {rail:[], bus:[], sig:""};
  var E = {type:"FeatureCollection", features:[]}, tr = mk(false), bs = mk(true), sig = ids.join("|")+"#"+TL.bike.length+"#"+(z >= TLZ)+"#"+ST.sig;
  var sl = lnSlots(tr); if(JSON.stringify(sl)!==JSON.stringify(TLSL)){ TLSL = sl; tlRestyle(); }
  if(sig===TL.sig){ destUi(); return; }
  TL.sig = sig;
  VV = z < TLZ ? {tr:null, bus:null} : {tr:{lines:tr, geo:E, st:ST.rail, bike:TL.bike, nbus:bs.length}, bus:{lines:bs, geo:E, st:ST.bus}};
  if(dWant && VV.tr){ var ms = dModes().filter(function(m){ return m!=="bus"; }); if(ms.length){ dWant = false; if(!ms.some(dOn)){ DL[ms[0]] = 1; lsSet("rp-dl", JSON.stringify(DL)); } } }
  dData(); dApplyMap(); destUi(); trSync();
}
/* Quellenangabe: Transitland verlangt den Namen mit Link zu den Nutzungsbedingungen, sichtbar für alle */
function attrSync(){ var el = $("attr"); if(!el) return;
  var h = "© OpenFreeMap · © OpenMapTiles · © OpenStreetMap-Mitwirkende" + (cpView() && cpView().rail ? " · ÖPNV: "+esc(cpView().rail.meta.src)+(cpView().rail.meta.lic ? " ("+esc(cpView().rail.meta.lic)+")" : "") : tlOn() ? " · ÖPNV: <a href=\"https://www.transit.land/terms\" target=\"_blank\" rel=\"noopener\">Transitland</a>" : DEST || VT.out ? "" : " · ÖPNV: MTA");
  if(typeof satOn!=="undefined" && satOn) h = SATATTR+" · "+h;
  if(el.innerHTML!==h) el.innerHTML = h; }
function tlSoon(){ clearTimeout(TL.tm); TL.tm = setTimeout(tlList, 250); }
/* Fehler der Transitland-Kacheln: Schlüssel ungültig → zurück zu OpenStreetMap; Kontingent/Server → Hinweis im Menü */
function tlError(e){
  if(!e || (e.sourceId!=="tl-r" && e.sourceId!=="tl-s")) return;
  var st = e.error && e.error.status;
  // ohne Status (z. B. vom Browser blockiert) mehrmals hintereinander: wie ungültiger Schlüssel behandeln, damit der ÖPNV nicht ganz fehlt
  if(!st && navigator.onLine) TL.nst = (TL.nst||0) + 1;
  if(st===401 || st===403 || TL.nst >= 4){ TL.why = st ? "Transitland lehnt den Schlüssel ab ("+st+")" : "Transitland nicht erreichbar (vom Browser blockiert?)"; TL.bad = true; TL.sig = ""; ["tl-probe","tl-bus","tl-rail","tl-ferry","tl-st","tl-bst","tl-lbl","tl-st-lbl"].forEach(function(l){ if(map.getLayer(l)) map.setLayoutProperty(l, "visibility", "none"); });
    if(!TL.msg){ TL.msg = true; toast(st ? "Transitland-Schlüssel ungültig – ÖPNV kommt wieder aus OpenStreetMap." : "Transitland nicht erreichbar – ÖPNV kommt wieder aus OpenStreetMap.", false); } applyLayers(); return; }
  TL.err = st || 1; destUi();
}
function tlRetry(){ TL.err = 0; TL.sig = ""; ["tl-r","tl-s"].forEach(function(s){ var src = map.getSource(s); if(src && src.setTiles) src.setTiles([tlUrl(s==="tl-r" ? "routes" : "stops")]); }); tlSoon(); destUi(); }
/* Offline-Paket: Linien- und Haltestellen-Kacheln des Reisegebiets bis Zoom 14 */
function offTl(b){
  if(!tlKey()) return [];
  var out = [];
  for(var z = 10; z <= 14; z++){ var r = offRange(b, z); if(r.n > 400) break;
    for(var x = r.x0; x <= r.x1; x++) for(var y = r.y0; y <= r.y1; y++) ["routes","stops"].forEach(function(l){ out.push(tlUrl(l).replace("{z}", z).replace("{x}", x).replace("{y}", y)); }); }
  return out;
}
/* ---------- Stadtpakete: ÖPNV aus den offiziellen Fahrplänen (Berlin VBB, Paris IDFM, London TfL) ----------
   Wie die eingebauten New-York-Daten: alle Linien mit genauen Farben und Streckenverläufen, Stationen, Fahrzeiten und Takte – Routen auch ohne Netz.
   Aufbereitet von der GitHub Action „Stadtpakete“ (Zweig stadtpakete), geladen erst, wenn die Karte die Stadt zeigt oder dort eine Route gesucht wird.
   Haben Vorrang vor Transitland und OpenStreetMap; Busse sind eine eigene Datei und kommen erst, wenn sie gebraucht werden. */
var CPURL = "https://raw.githubusercontent.com/ferdinand-cloud/Reiseplanung/stadtpakete/";
var CPS = [{id:"berlin", n:"Berlin", bb:[12.88, 52.29, 13.82, 52.71]}, {id:"paris", n:"Paris", bb:[1.95, 48.62, 2.82, 49.08]}, {id:"london", n:"London", bb:[-0.62, 51.28, 0.34, 51.72]},
  // weitere Städte (Ferdinand 30.10.): fehlt ein Paket noch (404), gilt wie bisher Transitland/OpenStreetMap
  {id:"amsterdam", n:"Amsterdam", bb:[4.72, 52.27, 5.08, 52.43]}, {id:"wien", n:"Wien", bb:[16.18, 48.11, 16.58, 48.33]}, {id:"muenchen", n:"München", bb:[11.36, 48.06, 11.72, 48.25]},
  {id:"hamburg", n:"Hamburg", bb:[9.73, 53.39, 10.33, 53.74]}, {id:"rom", n:"Rom", bb:[12.35, 41.79, 12.62, 41.99]}, {id:"madrid", n:"Madrid", bb:[-3.83, 40.31, -3.52, 40.56]},
  {id:"barcelona", n:"Barcelona", bb:[2.05, 41.32, 2.25, 41.47]}, {id:"lissabon", n:"Lissabon", bb:[-9.25, 38.68, -9.08, 38.80]}, {id:"prag", n:"Prag", bb:[14.25, 49.98, 14.65, 50.15]},
  {id:"kopenhagen", n:"Kopenhagen", bb:[12.45, 55.60, 12.70, 55.75]}, {id:"bremen", n:"Bremen", bb:[8.65, 53.01, 8.99, 53.23]}, {id:"chicago", n:"Chicago", bb:[-87.94, 41.64, -87.52, 42.07]}];
var CP = {}, CPSIG = "", CPBIKE = [], CPTO = [30000, 90000]; // Zeitlimit Bahn-/Bus-Datei
var CPMODE = {metro:"SUBWAY", light:"SUBWAY", tram:"TRAM", sbahn:"SUBURBAN", reg:"REGIONAL_RAIL", long:"LONG_DISTANCE", train:"RAIL", funi:"FUNICULAR", ferry:"FERRY", bus:"BUS"};
function cpAt(p){ if(!p || !hasLoc(p)) return null; for(var i = 0; i < CPS.length; i++){ var b = CPS[i].bb; if(p.lo >= b[0] && p.lo <= b[2] && p.la >= b[1] && p.la <= b[3]) return CPS[i]; } return null; }
/* Stadt, die die Karte zeigt: Kartenmitte in der Stadt, sonst die Stadt, die den sichtbaren Ausschnitt am meisten füllt (das Blatt unten verdeckt einen Teil der Karte) */
function cpIn(){
  if(!mapReady || !map) return null;
  var c = map.getCenter(), hit = cpAt({la:c.lat, lo:c.lng}); if(hit) return hit;
  var b = map.getBounds(), w = b.getWest(), e = b.getEast(), s = b.getSouth(), n = b.getNorth(), best = null, ba = 0;
  CPS.forEach(function(x){ var q = x.bb, iw = Math.min(e, q[2]) - Math.max(w, q[0]), ih = Math.min(n, q[3]) - Math.max(s, q[1]);
    if(iw <= 0 || ih <= 0) return; var a = iw*ih/((e-w)*(n-s)); if(a > ba){ ba = a; best = x; } });
  return ba >= 0.12 ? best : null; // Globus zeigt bei gleicher Zoomstufe etwas mehr Umland als die flache Karte
}
function cpGet(id){ return CP[id] || (CP[id] = {id:id, st:{}, rail:null, bus:null}); }
/* Stadt, deren Paket die Karte gerade zeigt (geladen oder unterwegs); ohne Paket (Fehler, nicht vorhanden): Transitland/OpenStreetMap */
function cpView(){ if(!VT.cp) return null; var s = cpGet(VT.cp).st.rail; return s==="ok" || s==="load" ? cpGet(VT.cp) : null; }
function cpLoad(id, part){
  var c = cpGet(id), s = c.st[part];
  if(s==="load" || s==="ok" || s==="none" || (s==="err" && Date.now() - (c.errAt||0) < 60000)) return;
  c.st[part] = "load";
  // Zeitlimit: solange das Paket „lädt“, zeigt die Karte weder Transitland noch OpenStreetMap
  var ac = typeof AbortController==="function" ? new AbortController() : null, to = setTimeout(function(){ if(ac) ac.abort(); }, CPTO[part==="bus" ? 1 : 0]);
  fetch(CPURL + id + (part==="bus" ? "-bus" : "") + ".json", {signal:ac ? ac.signal : undefined}).then(function(r){ if(r.status===404) throw 404; if(!r.ok) throw r.status; return r.json(); })
    .then(function(j){ if(!j || !j.S || !j.E) throw 0; c[part] = cpPrep(j); c.st[part] = "ok";
      // Busdatei schon in den Speicher des Service Workers holen (nicht auswerten): Busse sind sofort da, wenn man sie einschaltet
      if(part==="rail" && !c.st.bus && navigator.serviceWorker && navigator.serviceWorker.controller) setTimeout(function(){ if(!c.st.bus) fetch(CPURL + id + "-bus.json").then(function(r){ return r.blob(); }).catch(function(){}); }, 5000); }, // Busse erst, wenn sie gebraucht werden (eingeschaltet, Linienliste offen, Route ohne Netz): große Datei, iPhone
      function(e){ c.st[part] = e===404 ? "none" : "err"; c.errAt = Date.now(); })
    .then(function(){ clearTimeout(to); if(part==="bus" && c.vv) c.vv.bus = null; else c.vv = null; c.net = null; c.rc = {}; CPSIG = ""; ALTCACHE = {}; TRCACHE = {};
      if(VT.cp===id){ document.body.classList.toggle("dyn", dynOn()); applyLayers(); }
      renderSheet(); renderCard(); scheduleOverlay(); });
}
function cpPrep(j){
  return {meta:{n:j.n, src:j.src || "", lic:j.lic || "", at:j.at || "", url:j.url || ""}, L:j.L, H:j.H || [], W:j.W || [], G:j.G || [], GD:j.GD || null, O:j.O || null, D:j.D || [], E:j.E, // GD: Fahrbahnseite je Busstück (OSM)
    S:j.S.map(function(s){ return {n:s[0], la:s[1]/1e5, lo:s[2]/1e5}; })};
}
function cpLineCol(l){ return okCol(l[3]) || vtCol(l[0], l[1]); }
/* Karte und Menü: Linien (mit Rechteck fürs Menü), Streckenverläufe, Stationen */
/* Ecken einer Linie zu Bögen runden (höchstens 25 m, wie die Linienkarte): Paket-Verläufe (v. a. Busse) sind grob und wirken sonst kantig */
function lnRund(g){
  if(g.length < 3) return g;
  var out = [g[0]];
  for(var i = 1; i < g.length - 1; i++){
    var a = g[i-1], p = g[i], b = g[i+1], k = Math.cos(p[1]*Math.PI/180);
    var ax = (p[0]-a[0])*k, ay = p[1]-a[1], bx = (b[0]-p[0])*k, by = b[1]-p[1], la = Math.hypot(ax, ay)*111320, lb = Math.hypot(bx, by)*111320;
    if(!la || !lb){ out.push(p); continue; }
    var cs = (ax*bx + ay*by)/(la*lb)*111320*111320;
    if(cs > 0.99){ out.push(p); continue; } // unter 8°: nichts zu runden
    var d = Math.min(25, .45*la, .45*lb), s = [p[0]-(p[0]-a[0])*d/la, p[1]-(p[1]-a[1])*d/la], e = [p[0]+(b[0]-p[0])*d/lb, p[1]+(b[1]-p[1])*d/lb];
    for(var j = 0; j <= 4; j++){ var t = j/4, u = 1-t; out.push([u*u*s[0]+2*u*t*p[0]+t*t*e[0], u*u*s[1]+2*u*t*p[1]+t*t*e[1]]); }
  }
  out.push(g[g.length-1]);
  return out;
}
/* Busse immer in Busblau wie Apple Karten: die Datenfarben taugen nicht (Chicago: Grau #99999C, Schwarz, Expressbusse rot wie die Red Line) – die Linie erkennt man an Plakette und Name */
function busCol(){ return ""; }
/* Verlauf einer Linie aufräumen: Stücke mit gemeinsamem Endpunkt (< 3 m) zu einem Strich verbinden, kurze Stücke mit losem Ende (Wendeschleifen-Haken, Stummel in Depots/Kreuzungen) bis minM weglassen */
function lnClean(g, minM, keep){
  var K = function(q){ return Math.round(q[0]*3e4)+","+Math.round(q[1]*3e4); }, len = function(r){ var d = 0; for(var i = 1; i < r.length; i++){ var k = Math.cos(r[i][1]*Math.PI/180); d += Math.hypot((r[i][0]-r[i-1][0])*k, r[i][1]-r[i-1][1])*111320; } return d; };
  // Spitzen im Verlauf (Abstecher in eine Haltebucht, Wende über die Kreuzung: hin und sofort zurück) glätten: Knick über 140° mit kurzem Schenkel weg
  var P = g.map(function(r){ var o = [r[0]]; // Stapel: nach dem Entfernen wird der vorige Punkt erneut geprüft
    for(var i = 1; i < r.length; i++){ var b = r[i];
      while(o.length >= 2){ var a = o[o.length-2], p = o[o.length-1], k = Math.cos(p[1]*Math.PI/180), ax = (p[0]-a[0])*k, ay = p[1]-a[1], bx = (b[0]-p[0])*k, by = b[1]-p[1], la = Math.hypot(ax, ay)*111320, lb = Math.hypot(bx, by)*111320;
        if(la && lb && !((ax*bx + ay*by)*111320*111320/(la*lb) < -.77 && Math.min(la, lb) < 45)) break;
        o.pop(); }
      if(!o.length || o[o.length-1][0]!==b[0] || o[o.length-1][1]!==b[1]) o.push(b); }
    return o; }).filter(function(r){ return r.length > 1; });
  for(var pass = 0; pass < 3; pass++){
    var deg = {}; P.forEach(function(r){ [K(r[0]), K(r[r.length-1])].forEach(function(k){ deg[k] = (deg[k]||0) + 1; }); });
    var n = P.length; P = P.filter(function(r){ return !(len(r) < minM && (deg[K(r[0])]===1 || deg[K(r[r.length-1])]===1) && P.length > 1); });
    if(P.length===n) break; }
  // verbinden: Endpunkt mit genau zwei Stücken
  var go = true;
  while(go){ go = false; var E = {};
    P.forEach(function(r, i){ [[K(r[0]), 0], [K(r[r.length-1]), 1]].forEach(function(e){ (E[e[0]] = E[e[0]] || []).push([i, e[1]]); }); });
    for(var k in E){ var a = E[k]; if(a.length!==2 || a[0][0]===a[1][0] || (keep && a[0][1]===a[1][1])) continue; // keep: Richtung bleibt (Bündel aus dem Paket: Versatz hängt an der Zeichenrichtung) → nur Ende an Anfang
      var A = P[a[0][0]], B = P[a[1][0]]; if(keep && a[0][1]===0){ var T = A; A = B; B = T; } else { if(a[0][1]===0) A = A.slice().reverse(); if(a[1][1]===1) B = B.slice().reverse(); }
      P[a[0][0]] = A.concat(B.slice(1)); P.splice(a[1][0], 1); go = true; break; } }
  return P;
}
/* Stationen wie Apple Karten: auf jeder Linie des Bündels ein Punkt in der Linienfarbe, genau auf dem versetzten Strich.
   Je Station und Linie der nächste Punkt der Linie (≤ 80 m), Richtung des Abschnitts → Drehung; der Versatz (Platz o × OV.w.off) steckt im Bild und wächst mit icon-size wie line-offset mit dem Zoom.
   Ergebnis: {geo, st:{Stationsindex:1}} */
function lnDots(geo, st){
  var out = {type:"FeatureCollection", features:[]}, has = {}; if(!geo || !st || !st.length) return {geo:out, st:has};
  var G = {}, C = .002;
  geo.features.forEach(function(f, fi){ var m = f.properties.m; if(m==="bus" || m==="ferry") return;
    var cs = f.geometry.type==="LineString" ? [f.geometry.coordinates] : f.geometry.coordinates;
    cs.forEach(function(r){ for(var i = 0; i + 1 < r.length; i++){ var a = r[i], b = r[i+1];
      var x0 = Math.floor(Math.min(a[0], b[0])/C), x1 = Math.floor(Math.max(a[0], b[0])/C), y0 = Math.floor(Math.min(a[1], b[1])/C), y1 = Math.floor(Math.max(a[1], b[1])/C);
      if((x1-x0+1)*(y1-y0+1) > 100) continue;
      for(var gx = x0; gx <= x1; gx++) for(var gy = y0; gy <= y1; gy++){ var k = gx+"|"+gy; (G[k] = G[k] || []).push([a, b, fi]); } } }); });
  st.forEach(function(x, si){ if(x[3]==="bus") return;
    var keys = {}; String(x[5]||"").split(";").forEach(function(t){ var i = t.lastIndexOf(","); if(i > 0) keys[t.slice(0, i)] = 1; });
    var kx = Math.floor(x[0]/C), ky = Math.floor(x[1]/C), cx = Math.cos(x[1]*Math.PI/180), best = {};
    for(var dx = -1; dx <= 1; dx++) for(var dy = -1; dy <= 1; dy++) (G[(kx+dx)+"|"+(ky+dy)] || []).forEach(function(sg){
      var f = geo.features[sg[2]], p = f.properties;
      if(x[3]==="train" ? !railFam(p.m) : (p.m!==x[3] || (Object.keys(keys).length && !keys[p.k]))) return; // Bahnhof: alle Züge; Metro/Tram: nur die Linien der Station
      var ax = (sg[0][0]-x[0])*cx, ay = sg[0][1]-x[1], bx = (sg[1][0]-x[0])*cx, by = sg[1][1]-x[1], vx = bx-ax, vy = by-ay, L = vx*vx + vy*vy, t = L ? Math.max(0, Math.min(1, -(ax*vx + ay*vy)/L)) : 0, px = ax + t*vx, py = ay + t*vy, d = Math.sqrt(px*px + py*py)*111320;
      if(d > 80 || !L || (best[sg[2]] && best[sg[2]].d <= d)) return;
      best[sg[2]] = {d:d, lo:x[0] + px/cx, la:x[1] + py, br:Math.atan2(vx, vy)*180/Math.PI}; });
    Object.keys(best).forEach(function(fi){ var b = best[fi], p = geo.features[fi].properties, o = +p.o || 0, a = Math.round(Math.abs(o)*2)/2;
      has[si] = 1;
      out.features.push({type:"Feature", properties:{m:p.m, id:p.id, n:x[2], r:x[4]===undefined ? 1 : x[4], img:"pd|"+p.c+"|"+a, rot:b.br + (o >= 0 ? 90 : -90)}, geometry:{type:"Point", coordinates:[b.lo, b.la]}}); }); });
  return {geo:out, st:has};
}
/* Haltestellen aus den Kanten eines Pakets: je Station und Verkehrsmittel ein Eintrag [lo, la, Name, Art, Bedeutung, Linienreihe] */
function cpStops(P, nl, want){
  if(!nl){ nl = {}; for(var k = 0; k < P.E.length; k += 6){ [P.E[k], P.E[k+1]].forEach(function(x){ (nl[x] = nl[x] || {})[P.E[k+2]] = 1; }); } }
  var out = [];
  Object.keys(nl).forEach(function(si){ var s = P.S[si], by = {}; if(!s) return;
    Object.keys(nl[si]).forEach(function(i){ var l = P.L[i]; if(l && want(l[0])) (by[l[0]] = by[l[0]] || {})[l[1]] = l[0]==="bus" ? busCol(l[3]) || OV.col.bus : cpLineCol(l); }); // Busse ohne eigene Farbe blau wie bei Apple Karten
    Object.keys(by).forEach(function(m){ var ks = Object.keys(by[m]).sort(natCmp);
      out.push([s.lo, s.la, s.n, m, m==="bus" ? -1 : ks.length >= 2 ? 1 : 0, ks.slice(0, m==="bus" ? 6 : 14).map(function(k){ return k.replace(/[,;|@]/g, " ")+","+by[m][k]; }).join(";")]); }); });
  return out;
}
/* Haltestelle auf ihre Linie setzen: Fahrplan-Koordinaten sind oft der Mittelpunkt der ganzen Station (Bremen Schüsselkorb ~100 m neben dem Gleis).
   Nächster Punkt auf einem Verlauf desselben Verkehrsmittels bis maxM Meter; Bahnhöfe bleiben (Gebäude). Raster 0,002° für schnelle Suche */
function stSnap(st, geo, maxM){
  if(!geo) return st; var G = {}, C = .002;
  geo.features.forEach(function(f){ var m = f.properties.m; f.geometry.coordinates.forEach(function(r){ for(var i = 0; i + 1 < r.length; i++){ var a = r[i], b = r[i+1];
    var x0 = Math.floor(Math.min(a[0], b[0])/C), x1 = Math.floor(Math.max(a[0], b[0])/C), y0 = Math.floor(Math.min(a[1], b[1])/C), y1 = Math.floor(Math.max(a[1], b[1])/C); // lange Abschnitte in allen Feldern ihres Rahmens
    if((x1-x0+1)*(y1-y0+1) > 400) continue;
    for(var gx = x0; gx <= x1; gx++) for(var gy = y0; gy <= y1; gy++){ var k = m+"|"+gx+"|"+gy; (G[k] = G[k] || []).push([a, b]); } } }); });
  return st.map(function(x){ if(x[3]==="train") return x;
    var kx = Math.floor(x[0]/C), ky = Math.floor(x[1]/C), cx = Math.cos(x[1]*Math.PI/180), best = null, bd = Infinity, done = new Set();
    for(var dx = -1; dx <= 1; dx++) for(var dy = -1; dy <= 1; dy++) (G[x[3]+"|"+(kx+dx)+"|"+(ky+dy)] || []).forEach(function(sg){ if(done.has(sg)) return; done.add(sg);
      var ax = (sg[0][0]-x[0])*cx, ay = sg[0][1]-x[1], bx = (sg[1][0]-x[0])*cx, by = sg[1][1]-x[1], vx = bx-ax, vy = by-ay, L = vx*vx + vy*vy, t = L ? Math.max(0, Math.min(1, -(ax*vx + ay*vy)/L)) : 0, px = ax + t*vx, py = ay + t*vy, d = px*px + py*py;
      if(d < bd){ bd = d; best = [x[0] + px/cx, x[1] + py]; } });
    if(!best || Math.sqrt(bd)*111320 > maxM) return x; x = x.slice(); x[0] = best[0]; x[1] = best[1]; return x; });
}
/* Wie Apple Karten: jeder Bahnsteig/Mast mit seinem Symbol und seinen Linien, der Name aber nur einmal je Haltestelle (gleicher Name, gleiche Art, bis 200 m);
   Bahnsteige ohne eigene Linien (gegenüberliegende Seite, gleiche Linien) fallen weg; Bushaltestellen ohne Namen (der steht an der Haltestelle der Bahn) */
function stDedup(st){
  var seen = {}, out = [];
  st.slice().sort(function(a, b){ return b[5].split(";").length - a[5].split(";").length; }).forEach(function(x){
    var key = x[3]+"|"+x[2], arr = seen[key] = seen[key] || [], o = arr.find(function(y){ return dist({la:y[1], lo:y[0]}, {la:x[1], lo:x[0]}) < 200; });
    if(o){ var own = x[5].split(";").filter(function(q){ return o[5].split(";").indexOf(q) < 0; }); if(!own.length) return; x = x.slice(); x[2] = ""; }
    else { arr.push(x); if(x[3]==="bus"){ x = x.slice(); x[6] = x[2]; x[2] = ""; } }
    out.push(x); });
  return out;
}
/* Bus je Fahrtrichtung in der Mitte seiner Fahrbahnseite (wie Apple Karten, Ferdinand 01.11.): gerichtete Stücke (sd = 1) liegen BUSM Meter rechts der
   Straßenachse (Rechtsverkehr). line-offset rechnet in Pixeln → Meter je Pixel aus Zoom und Breitengrad (512er-Kacheln), exponentiell über den Zoom */
var BUSM = 3.5, BUSLA = null;
function busSide(la){ var c = Math.cos((la || 45)*Math.PI/180), px = function(z){ return +(BUSM*Math.pow(2, z)/(78271.517*c)).toFixed(3); };
  return ["interpolate", ["exponential", 2], ["zoom"], 10, ["*", ["coalesce", ["get","sd"], 0], px(10)], 22, ["*", ["coalesce", ["get","sd"], 0], px(22)]]; }
function cpGeo(c, wantBus){
  if(c.vv){ if(wantBus && c.bus && !c.vv.bus){ c.vv.bus = c.vv.mk(c.bus, true); c.vv.bus.st = stDedup(stSnap(cpStops(c.bus, null, function(m){ return m==="bus"; }), c.vv.bus.geo, 80)); } return c.vv; }
  var mk = function(P, bus){ if(!P) return null; var lines = [], feats = [];
    // Hauptbusse (Übersicht wie Apple Karten): das dichteste Drittel nach Takt werktags; die übrigen erst ab Zoom 15
    var wt = bus ? (P.W || []).map(function(w){ return w && w[0] || 0; }) : [], ws = wt.filter(Boolean).sort(function(a, b){ return a - b; }), cut = ws.length ? ws[Math.floor(ws.length*.33)] : 0;
    P.L.forEach(function(l, i){
      var gd = bus && P.GD && Array.isArray(P.GD[i]) ? P.GD[i] : null, g1 = []; // Bus aus OpenStreetMap: GD = 1 → gerichtetes Stück, rechts der Straßenachse (Mitte der Fahrbahnseite)
      var g = (P.G[i]||[]).map(function(s, j){ var r = polyDec(s, 5).map(function(q){ return [q[1], q[0]]; }); if(gd && gd[j] && r.length > 1){ g1.push(lnRund(r)); return []; } return r; }).filter(function(x){ return x.length > 1; });
      g = lnClean(g, bus ? 60 : 25, !bus && Array.isArray(P.O)).map(lnRund); // Haken/lose Enden weg, Stücke zu durchgehenden Strichen (runde Ecken statt Kappen an jeder Kreuzung); gerichtete Stücke nicht (Richtung = Seite)
      if(!g.length && !g1.length) return;
      var gall = g.concat(g1);
      var bb = [180, 90, -180, -90]; gall.forEach(function(r){ r.forEach(function(q){ if(q[0] < bb[0]) bb[0] = q[0]; if(q[1] < bb[1]) bb[1] = q[1]; if(q[0] > bb[2]) bb[2] = q[0]; if(q[1] > bb[3]) bb[3] = q[1]; }); });
      var o = {m:l[0], k:l[1], n:l[2] || "", c:bus ? busCol(l[3]) || OV.col.bus : cpLineCol(l), bb:bb}; lines.push(o);
      var pr = {m:o.m, id:o.m+":"+o.k, k:o.k, c:o.c, li:i};
      if(bus){ pr.n = String(o.n).replace(/[|]/g, "/").slice(0, 28); pr.f = !cut || !wt[i] || wt[i] <= cut ? 1 : 0; } // Bus: Name für die Plakette „20 Madison“, f = Hauptbus
      if(g.length) feats.push({type:"Feature", properties:pr, geometry:{type:"MultiLineString", coordinates:g}});
      if(g1.length) feats.push({type:"Feature", properties:Object.assign({}, pr, {sd:1}), geometry:{type:"MultiLineString", coordinates:g1}}); });
    // Plätze im Bündel: aus dem Paket (O, je Linie; gemeinsame Grundlinie und Plätze berechnet der Bau, tools/stadtpakete/buendel.mjs), ältere Pakete wie bisher
    var sl = bus ? null : Array.isArray(P.O) ? null : lnSlots(lines); feats.forEach(function(f){ var i = f.properties.li; delete f.properties.li; if(!bus) f.properties.o = sl ? sl[f.properties.id] || 0 : +P.O[i] || 0; });
    lines.sort(function(a, b){ return natCmp(a.k, b.k); });
    return {lines:lines, geo:{type:"FeatureCollection", features:feats}}; };
  var tr = mk(c.rail, false), st = [], nl = {}, E = c.rail.E;
  // Bedeutung einer Station: Zahl der Linien (Kanten des Netzes), Fern-/Regionalbahnhof, Umstieg zwischen Verkehrsmitteln
  for(var k = 0; k < E.length; k += 6){ [E[k], E[k+1]].forEach(function(x){ (nl[x] = nl[x] || {})[E[k+2]] = 1; }); }
  // Stationen je Verkehrsmittel (Bahnhöfe kennen nur „Zug“, wie bei OpenStreetMap)
  c.rail.D.forEach(function(d){ var s = c.rail.S[d[0]], ms = {}, raw = d.slice(1), n = Object.keys(nl[d[0]] || {}).length;
    raw.forEach(function(m){ ms[railFam(m) ? "train" : m] = 1; });
    var r = raw.some(function(m){ return m==="long" || m==="reg"; }) || n >= 4 ? 3 : n >= 2 || Object.keys(ms).length > 1 ? 2 : raw.every(function(m){ return m==="tram"; }) ? 0 : 1;
    // Linien der Station als Plakettenreihe unter dem Namen (Bahnhof: Züge, Haltestelle: ihre Tram/Metro)
    var ls = {}; Object.keys(nl[d[0]] || {}).forEach(function(i){ var l = c.rail.L[i]; if(l) (ls[railFam(l[0]) ? "train" : l[0]] = ls[railFam(l[0]) ? "train" : l[0]] || {})[l[1]] = cpLineCol(l); });
    // Bahnhof: nicht jeden Zug aufzählen, sondern nach Klasse (Fernverkehr, Regionalverkehr, S-Bahn) als Symbol wie Apple Karten; Tram/Metro mit Liniennummern
    var cls = {}; Object.keys(nl[d[0]] || {}).forEach(function(i){ var l = c.rail.L[i]; if(l && railFam(l[0])) cls[l[0]==="train" ? "reg" : l[0]] = 1; });
    var lb = function(m){ if(m==="train") return ["long", "reg", "sbahn"].filter(function(x){ return cls[x]; }).map(function(x){ return "@"+x+",-"; }).join(";");
      var o = ls[m] || {}; return Object.keys(o).sort(natCmp).slice(0, 14).map(function(k){ return k.replace(/[,;|@]/g, " ")+","+o[k]; }).join(";"); };
    Object.keys(ms).forEach(function(m){ st.push([s.lo, s.la, s.n, m, m==="tram" ? Math.min(r, 1) : r, lb(m)]); }); });
  // Haltestellen ohne Bahnhofseintrag (Tram, Fähre …: das Paket führt sie nicht in D) aus den Kanten, mit ihren Linien
  var had = {}; st.forEach(function(x){ had[x[2]+"|"+x[3]+"|"+x[0].toFixed(4)+"|"+x[1].toFixed(4)] = 1; });
  st = st.concat(cpStops(c.rail, nl, function(m){ return !railFam(m) && m!=="bus"; }).filter(function(x){ return !had[x[2]+"|"+x[3]+"|"+x[0].toFixed(4)+"|"+x[1].toFixed(4)]; }));
  // Ein Bahnhof = ein Name: Bahnhofsteile unter verschiedenen Namen (z. B. „Bremen Hbf“ / „Bremen Hauptbahnhof“) bis 350 m zusammenfassen, der mit mehr Klassen bleibt
  var trs = st.filter(function(x){ return x[3]==="train"; }).sort(function(a, b){ return b[5].split(";").length - a[5].split(";").length || b[4] - a[4]; }), keep = [];
  trs.forEach(function(x){ var o = keep.find(function(y){ return dist({la:y[1], lo:y[0]}, {la:x[1], lo:x[0]}) < 350; });
    if(!o){ keep.push(x); return; } x.drop = 1; var have = o[5] ? o[5].split(";") : []; (x[5] ? x[5].split(";") : []).forEach(function(q){ if(have.indexOf(q) < 0) have.push(q); });
    o[5] = ["long", "reg", "sbahn"].map(function(k){ return "@"+k+",-"; }).filter(function(q){ return have.indexOf(q) >= 0; }).join(";"); o[4] = Math.max(o[4], x[4]); });
  tr.st = stDedup(stSnap(st.filter(function(x){ return !x.drop; }), tr.geo, 150));
  var bus = wantBus ? mk(c.bus, true) : null; if(bus) bus.st = stDedup(stSnap(cpStops(c.bus, null, function(m){ return m==="bus"; }), bus.geo, 80));
  return (c.vv = {tr:tr, bus:bus, mk:mk}); // Busse (Hunderte Linien) nur dekodieren, wenn sie gebraucht werden
}
/* Linien im Kartenausschnitt fürs Menü; Karte zeichnet immer die ganze Stadt */
function cpList(){
  var c = cpView(); if(!c || !mapReady) return;
  if(c.st.rail!=="ok"){ if(VV.tr || VV.bus){ VV = {tr:null, bus:null}; dData(); } dApplyMap(); destUi(); return; }
  var wantBus = dOn("bus") || !!dOpen.bus; if(wantBus || !$("layers").hidden) cpLoad(c.id, "bus"); // Ebenen-Menü offen: Busdatei holen, damit „Busse“ angeboten wird
  var g = cpGeo(c, wantBus), b = map.getBounds(), w = b.getWest(), e = b.getEast(), s = b.getSouth(), n = b.getNorth();
  var inV = function(l){ return !(l.bb[0] > e || l.bb[2] < w || l.bb[1] > n || l.bb[3] < s); };
  var tr = g.tr.lines.filter(inV), bs = g.bus ? g.bus.lines.filter(inV) : [];
  var sig = c.id+"#"+tr.map(function(l){ return l.k; }).join(",")+"#"+(g.bus ? bs.map(function(l){ return l.k; }).join(",") : c.st.bus || "-")+"#"+CPBIKE.length;
  if(sig!==CPSIG){ CPSIG = sig;
    VV = {tr:{lines:tr, geo:g.tr.geo, st:g.tr.st, bike:CPBIKE, nbus:g.bus ? bs.length : c.bus && c.bus.L.length ? 1 : 0}, bus:g.bus ? {lines:bs, geo:g.bus.geo, st:g.bus.st || []} : null};
    // ÖPNV eingeschaltet, bevor die Linien da waren: im Stadtpaket alle Bahnen (Metro, RER, Tram …), nicht nur die erste Art
    if(dWant && VV.tr){ var ms = dModes().filter(function(m){ return m!=="bus"; }); if(ms.length){ dWant = false; if(!ms.some(dOn)){ ms.forEach(function(m){ DL[m] = 1; }); lsSet("rp-dl", JSON.stringify(DL)); } } }
    dData(); }
  dApplyMap(); destUi(); trSync();
}
/* ---------- Routen aus dem Stadtpaket (ohne Netz, mittlere Fahrzeiten und Takte) ---------- */
function cpNet(c){
  if(c.net) return c.net;
  var R = c.rail, B = c.st.bus==="ok" ? c.bus : null, S = R.S.slice(), L = R.L.slice(), H = R.H.slice(), Wt = R.W.slice(), G = R.G.slice(), E = R.E.slice(), nr = S.length;
  if(B){ var s0 = S.length, l0 = L.length, h0 = H.length;
    S = S.concat(B.S); L = L.concat(B.L); H = H.concat(B.H); Wt = Wt.concat(B.W); G = G.concat(B.G);
    for(var i = 0; i < B.E.length; i += 6) E.push(B.E[i]+s0, B.E[i+1]+s0, B.E[i+2]+l0, B.E[i+3]+h0, B.E[i+4], B.E[i+5]); }
  var out = S.map(function(){ return []; }), xf = S.map(function(){ return []; }), grid = {}, cell = 0.004;
  for(var k = 0; k < E.length; k += 6) out[E[k]].push(k);
  var gk = function(la, lo){ return Math.floor(la/cell)+"|"+Math.floor(lo/cell); };
  S.forEach(function(s, i){ var q = gk(s.la, s.lo); (grid[q] = grid[q] || []).push(i); });
  // Umstiege zu Fuß zwischen benachbarten Stationen: Bahn ↔ Bahn bis 300 m, mit Bus bis 200 m, Bus ↔ Bus bis 100 m
  S.forEach(function(s, i){ var gy = Math.floor(s.la/cell), gx = Math.floor(s.lo/cell);
    for(var dy = -1; dy <= 1; dy++) for(var dx = -1; dx <= 1; dx++) (grid[(gy+dy)+"|"+(gx+dx)]||[]).forEach(function(j){
      if(j <= i) return; var d = dist(s, S[j]), lim = i < nr && j < nr ? 300 : i < nr || j < nr ? 200 : 100;
      if(d < lim){ var cst = Math.round(d/WALK + 90); xf[i].push([j, cst]); xf[j].push([i, cst]); } }); });
  return (c.net = {S:S, L:L, H:H, W:Wt, G:G, E:E, out:out, xf:xf, grid:grid, cell:cell, nr:nr, gd:{}});
}
function cpNear(N, p, r){
  var out = [], cy = Math.floor(p.la/N.cell), cx = Math.floor(p.lo/N.cell), ny = Math.ceil(r/111000/N.cell), nx = Math.ceil(r/(111000*Math.cos(p.la*Math.PI/180))/N.cell);
  for(var dy = -ny; dy <= ny; dy++) for(var dx = -nx; dx <= nx; dx++) (N.grid[(cy+dy)+"|"+(cx+dx)]||[]).forEach(function(i){ var d = dist(p, N.S[i]); if(d < r) out.push([i, d]); });
  return out;
}
function cpCore(N, a, b, mask, opt){
  var ban = opt.ban || {}, xp = opt.xp || 0, di = mask===4 ? 2 : mask===2 ? 1 : 0;
  var n0 = N.S.length, idOf = {}, nodes = [], best = {}, prev = {}, heap = [];
  function ride(s, l, h){ var k = s+"|"+l+"|"+h; if(idOf[k]===undefined){ idOf[k] = n0 + nodes.length; nodes.push([s, l, h]); } return idOf[k]; }
  function push(x, c){ heap.push([c, x]); var i = heap.length-1; while(i > 0){ var p = (i-1)>>1; if(heap[p][0] <= heap[i][0]) break; var t = heap[p]; heap[p] = heap[i]; heap[i] = t; i = p; } }
  function pop(){ var top = heap[0], last = heap.pop(); if(heap.length){ heap[0] = last; var i = 0; for(;;){ var l = 2*i+1, r = l+1, m = i; if(l < heap.length && heap[l][0] < heap[m][0]) m = l; if(r < heap.length && heap[r][0] < heap[m][0]) m = r; if(m===i) break; var t = heap[m]; heap[m] = heap[i]; heap[i] = t; i = m; } } return top; }
  function relax(x, c, from, how){ if(best[x]===undefined || c < best[x]){ best[x] = c; prev[x] = [from, how]; push(x, c); } }
  var START = -1, endBest = Infinity, endPrev = null, exits = {};
  cpNear(N, a, 1200).forEach(function(q){ relax(q[0], q[1]/WALK, START, ["walk", q[1]]); });
  cpNear(N, b, 1200).forEach(function(q){ exits[q[0]] = q[1]; });
  while(heap.length){
    var it = pop(), c = it[0], x = it[1];
    if(c > best[x] || c >= endBest) continue;
    if(x < n0){
      if(exits[x]!==undefined && c + exits[x]/WALK < endBest){ endBest = c + exits[x]/WALK; endPrev = [x, exits[x]]; }
      N.out[x].forEach(function(k){ var e = N.E; if(!(e[k+5] & mask)) return; var l = e[k+2], wt = (N.W[l] && N.W[l][di]) || 900;
        relax(ride(x, l, e[k+3]), c + wt + (ban[l] ? 1800 : 0) + xp, x, ["board", wt]); });
      N.xf[x].forEach(function(t){ relax(t[0], c + t[1], x, ["xfer", t[1]]); });
    } else {
      var nd = nodes[x-n0];
      relax(nd[0], c + 60, x, ["alight"]);
      N.out[nd[0]].forEach(function(k){ var e = N.E; if(e[k+2]===nd[1] && e[k+3]===nd[2] && (e[k+5] & mask)) relax(ride(e[k+1], nd[1], nd[2]), c + e[k+4], x, ["ride", e[k+4]]); });
    }
  }
  if(!endPrev) return null;
  var steps = [["walkEnd", endPrev[1], endPrev[0]]], cu = endPrev[0];
  while(cu!==START){ var pv = prev[cu]; steps.push([pv[1][0], pv[1][1], cu, pv[0]]); cu = pv[0]; }
  steps.reverse();
  return {steps:steps, nodes:nodes, n0:n0};
}
/* Streckenverlauf einer Fahrt: Stück der Linie zwischen Ein- und Ausstieg (Projektion auf die Polylinien) */
function cpPath(N, l, A, B){
  var ps = N.gd[l] || (N.gd[l] = (N.G[l]||[]).map(function(s){ return polyDec(s, 5); }));
  var near = function(P, p){ var bi = -1, bt = 0, bd = Infinity, kx = Math.cos(p.la*Math.PI/180);
    for(var i = 0; i + 1 < P.length; i++){ var ax = P[i][1]*kx, ay = P[i][0], dx = P[i+1][1]*kx - ax, dy = P[i+1][0] - ay, L2 = dx*dx + dy*dy, t = L2 ? ((p.lo*kx - ax)*dx + (p.la - ay)*dy)/L2 : 0; t = Math.max(0, Math.min(1, t));
      var ex = ax + t*dx - p.lo*kx, ey = ay + t*dy - p.la, d = Math.sqrt(ex*ex + ey*ey)*111000; if(d < bd){ bd = d; bi = i; bt = t; } }
    return {i:bi, t:bt, d:bd, pt:bi < 0 ? null : [P[bi][0] + (P[bi+1][0]-P[bi][0])*bt, P[bi][1] + (P[bi+1][1]-P[bi][1])*bt]}; };
  var best = null;
  ps.forEach(function(P){ if(P.length < 2) return; var x = near(P, A), y = near(P, B); if(x.d > 300 || y.d > 300) return;
    var sc = x.d + y.d; if(!best || sc < best.sc) best = {sc:sc, P:P, x:x, y:y}; });
  if(!best) return null;
  var P = best.P, x = best.x, y = best.y, rev = x.i > y.i || (x.i===y.i && x.t > y.t), out = [x.pt];
  if(!rev) for(var i = x.i+1; i <= y.i; i++) out.push(P[i]); else for(var j = x.i; j > y.i; j--) out.push(P[j]);
  out.push(y.pt);
  return out.map(function(q){ return {la:q[0], lo:q[1]}; });
}
/* in Etappen-Verbindungen der App umwandeln (wie extBuild): Linien und Halte unter „x…“/„y…“ wie bei Transitous */
function cpLegs(c, N, R, a, b){
  var legs = [], lis = [], open = null, real = 0, S = N.S, nm = c.rail.meta.src;
  var stop = function(i){ return extStop(S[i].n || "Halt", S[i].la, S[i].lo); };
  R.steps.forEach(function(s){
    var kind = s[0];
    if(kind==="walk"){ legs.push({t:"walk", secs:s[1]/WALK, d:s[1], to:S[s[2]].n, st:stop(s[2])}); real += s[1]/WALK; }
    else if(kind==="board"){ var nd = R.nodes[s[2]-R.n0], L = N.L[nd[1]];
      var r = extLine(String(L[1]).length > 16 ? String(L[1]).slice(0, 15)+"…" : L[1], cpLineCol(L), okCol(L[4]) || txtCol(cpLineCol(L)), CPMODE[L[0]] || "RAIL");
      open = {t:"ride", r:r, li:nd[1], hd:N.H[nd[2]] || "", from:stop(nd[0]), si:[nd[0]], stops:[stop(nd[0])], secs:0, ext:1, ag:nm, dep:null, arr:null, tk:2*s[1]};
      real += s[1]; legs.push(open); }
    else if(kind==="ride"){ var nd2 = R.nodes[s[2]-R.n0]; open.si.push(nd2[0]); open.stops.push(stop(nd2[0])); open.secs += s[1]; real += s[1]; }
    else if(kind==="alight"){ open.to = stop(s[2]); real += 60;
      var g = cpPath(N, open.li, S[open.si[0]], S[open.si[open.si.length-1]]); if(g && g.length > 1) EXTGEO[open.r+":"+open.stops.join(",")] = g;
      lis.push(open.li); delete open.si; delete open.li; open = null; }
    else if(kind==="xfer"){ legs.push({t:"xfer", secs:s[1], from:stop(s[3]), to:stop(s[2])}); real += s[1]; }
    else if(kind==="walkEnd"){ legs.push({t:"walk", secs:s[1]/WALK, d:s[1], to:"Ziel"}); real += s[1]/WALK; }
  });
  return {walk:false, secs:Math.round(real), d:dist(a, b), legs:legs, ext:1, cp:c.id, li:lis};
}
/* bis zu drei Verbindungen (schnellste, andere Linien, weniger Umstiege); null = kein Paket zuständig oder noch nicht geladen */
function cpAlts(a, b, k){
  var C = cpAt(a), C2 = cpAt(b); if(!C || !C2 || C.id!==C2.id) return null;
  var c = cpGet(C.id);
  if(c.st.rail!=="ok"){ cpLoad(C.id, "rail"); return null; }
  if(!c.st.bus) cpLoad(C.id, "bus");
  var mask = dayMask(k), key = [a.la, a.lo, b.la, b.lo, mask, c.st.bus].join(",");
  c.rc = c.rc || {}; if(c.rc[key]) return c.rc[key];
  var N = cpNet(c), direct = dist(a, b), walkT = direct/WALK, out = [], sigs = {};
  var sig = function(r){ return r.legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return l.from+">"+l.to; }).join("|"); }; // gleiche Ein-/Ausstiege mit Parallellinie (S3/S5) = eine Verbindung
  var add = function(R){ if(!R) return null; var r = cpLegs(c, N, R, a, b), g = sig(r); if(!g || sigs[g]) return r; sigs[g] = 1; out.push(r); return r; };
  var r1 = add(cpCore(N, a, b, mask, {}));
  if(r1){ var ban = {}; r1.li.forEach(function(i){ ban[i] = 1; });
    add(cpCore(N, a, b, mask, {ban:ban})); add(cpCore(N, a, b, mask, {xp:600})); }
  out = out.filter(function(r){ return r.secs <= (out[0] ? out[0].secs : 0) + 1200; }).sort(function(x, y){ return x.secs - y.secs; }).slice(0, 3);
  if(!out.length || out[0].secs > walkT - 120) out = [{walk:true, secs:walkT, d:direct, legs:[{t:"walk", secs:walkT, d:direct, to:"Ziel"}], cp:c.id}];
  return (c.rc[key] = out);
}
/* Offline-Paket: Stadtpakete der Reiseziele mitnehmen (der Service Worker legt sie ab) */
function cpOffJobs(d, alt){ var C = cpAt(d); if(!C || cpGet(C.id).st.rail==="none") return [];
  var get = function(x){ return fetch(CPURL + C.id + x + ".json").then(function(r){ if(!r.ok && r.status!==404) throw 0; return r.status; }); };
  return [function(){ return get("").then(function(st){ if(st!==404) return get("-bus");
    cpGet(C.id).st.rail = "none"; return alt().reduce(function(p, f){ return p.then(f); }, Promise.resolve()); }); }]; }
/* Bezirke: die kleinste Verwaltungseinheit, die (fast) alle Orte der Reise enthält, und deren nächste Unterteilung */
function nbFetch(d){
  var pts = d.pts && d.pts.length ? d.pts : [[d.la, d.lo]];
  return ovq("[out:json][timeout:25];is_in("+d.la+","+d.lo+")->.a;rel(pivot.a)[boundary=administrative][admin_level];out tags bb;").then(function(j){
    var cs = (j.elements||[]).filter(function(e){ var b = e.bounds, lv = +((e.tags||{}).admin_level); if(!b || !(lv >= 4 && lv <= 10)) return false;
      var n = pts.filter(function(p){ return p[0] >= b.minlat && p[0] <= b.maxlat && p[1] >= b.minlon && p[1] <= b.maxlon; }).length;
      return n >= pts.length*0.9 && dist({la:b.minlat, lo:b.minlon}, {la:b.maxlat, lo:b.maxlon}) > 4000; })
      .sort(function(a, b){ return b.tags.admin_level - a.tags.admin_level; });
    var tryC = function(i){
      if(i >= Math.min(cs.length, 3)) return {at:Date.now(), city:"", nb:[]};
      var c = cs[i], lv = +c.tags.admin_level, b = c.bounds, tol = 0.003, lvs = []; for(var x = lv+1; x <= 10; x++) lvs.push(x);
      // nur Bezirke rund um die Reise (Suchgebiet), nicht die ganze Verwaltungseinheit (Tokio reicht bis zu den Ogasawara-Inseln)
      var sb = destBB({la:d.la, lo:d.lo, r:d.r*1.3}).split(",").map(Number), qb = [Math.max(sb[0], b.minlat), Math.max(sb[1], b.minlon), Math.min(sb[2], b.maxlat), Math.min(sb[3], b.maxlon)].map(function(v){ return v.toFixed(4); }).join(",");
      return ovq("[out:json][timeout:30];rel[boundary=administrative][admin_level~\"^("+lvs.join("|")+")$\"][name]("+qb+");out tags bb;").then(function(j2){
        var by = {};
        (j2.elements||[]).forEach(function(e){ var o = e.bounds; if(!o || e.id===c.id) return;
          if(o.minlat < b.minlat - tol || o.maxlat > b.maxlat + tol || o.minlon < b.minlon - tol || o.maxlon > b.maxlon + tol) return;
          (by[e.tags.admin_level] = by[e.tags.admin_level] || []).push(e.id); });
        var lk = Object.keys(by).map(Number).sort(function(a, b){ return a - b; }).filter(function(l){ return by[l].length >= 3 && by[l].length <= 120; })[0];
        if(!lk) return tryC(i+1);
        return ovq("[out:json][timeout:40];rel(id:"+by[lk].join(",")+");out geom;").then(function(j3){ return nbParse(j3, String(c.tags.name || d.n || "").slice(0, 60)); });
      });
    };
    return tryC(0);
  });
}
function same(a, b){ return a[0]===b[0] && a[1]===b[1]; }
function joinRings(segs){
  var out = []; segs = segs.filter(function(s){ return s.length > 1; });
  while(segs.length){
    var r = segs.shift().slice(), guard = 0;
    while(!same(r[0], r[r.length-1]) && guard++ < 5000){
      var hit = false;
      for(var i = 0; i < segs.length; i++){
        var s = segs[i], e = r[r.length-1];
        if(same(e, s[0])) r = r.concat(s.slice(1));
        else if(same(e, s[s.length-1])) r = r.concat(s.slice().reverse().slice(1));
        else if(same(r[0], s[s.length-1])) r = s.concat(r.slice(1));
        else if(same(r[0], s[0])) r = s.slice().reverse().concat(r.slice(1));
        else continue;
        segs.splice(i, 1); hit = true; break;
      }
      if(!hit) break;
    }
    if(r.length >= 4) out.push(r);
  }
  return out;
}
function simp(pts, tol){
  if(pts.length < 5) return pts;
  var keep = new Uint8Array(pts.length), st = [[0, pts.length-1]]; keep[0] = keep[pts.length-1] = 1;
  while(st.length){
    var s = st.pop(), a = pts[s[0]], b = pts[s[1]], dx = b[0]-a[0], dy = b[1]-a[1], L2 = dx*dx + dy*dy, md = 0, mi = -1;
    for(var i = s[0]+1; i < s[1]; i++){ var p = pts[i], t = L2 ? Math.max(0, Math.min(1, ((p[0]-a[0])*dx + (p[1]-a[1])*dy)/L2)) : 0, ex = a[0]+t*dx-p[0], ey = a[1]+t*dy-p[1], dd = ex*ex + ey*ey; if(dd > md){ md = dd; mi = i; } }
    if(mi > -1 && md > tol*tol){ keep[mi] = 1; st.push([s[0], mi], [mi, s[1]]); }
  }
  return pts.filter(function(p, i){ return keep[i]; });
}
function ringArea(r){ var a = 0; for(var i = 0, j = r.length-1; i < r.length; j = i++) a += (r[j][0]+r[i][0])*(r[j][1]-r[i][1]); return a/2; }
function ringCen(r){
  var a = 0, x = 0, y = 0;
  for(var i = 0, j = r.length-1; i < r.length; j = i++){ var f = r[j][0]*r[i][1] - r[i][0]*r[j][1]; a += f; x += (r[j][0]+r[i][0])*f; y += (r[j][1]+r[i][1])*f; }
  if(Math.abs(a) > 1e-6){ var c = [x/(3*a), y/(3*a)]; if(inRing(c[0], c[1], r)) return c; }
  var mx = 0, my = 0; r.forEach(function(p){ mx += p[0]; my += p[1]; }); return [mx/r.length, my/r.length];
}
function encRing(r){ var o = [], px = 0, py = 0; r.forEach(function(p, i){ var x = Math.round(p[0]), y = Math.round(p[1]); if(!i) o.push(x, y); else o.push(x-px, y-py); px = x; py = y; }); return o; }
function nbParse(j, city){
  var out = [], seen = {};
  (j.elements||[]).forEach(function(e){
    if(e.type!=="relation" || !e.tags || !e.tags.name) return;
    var n = String(e.tags.name).slice(0, 60); if(seen[n]) return;
    var rings = joinRings((e.members||[]).filter(function(m){ return m.type==="way" && m.role!=="inner" && m.geometry; })
      .map(function(m){ return m.geometry.filter(Boolean).map(function(p){ return [wx(p.lon), wy(p.lat)]; }); }))
      .map(function(r){ r = simp(r, 12); return r.slice(0, -1); }).filter(function(r){ return r.length >= 3; });
    if(!rings.length) return;
    var big = rings.reduce(function(a, r){ return Math.abs(ringArea(r)) > Math.abs(ringArea(a)) ? r : a; }), c = ringCen(big);
    seen[n] = 1; out.push({n:n, b:city, r:rings.map(encRing), c:[Math.round(c[0]), Math.round(c[1])]});
  });
  return {at:Date.now(), city:city, nb:out.sort(function(a, b){ return natCmp(a.n, b.n); })};
}
/* Bezirke tauschen: NB (New York eingebaut) ↔ Bezirke des Ziels */
function nbGeo(){ return {type:"FeatureCollection", features:NB.map(function(n){ return {type:"Feature", properties:{n:n.n}, geometry:{type:"MultiPolygon", coordinates:n.r.map(function(a){ var r = toLL(decPts(a)); r.push(r[0]); return [r]; })}}; })}; }
function nbUse(list, key){
  if(NB===list && NBKEY===key) return;
  NB = list; NBPTS = NB.map(function(nb){ return nb.r.map(decPts); }); NBCACHE = {}; NBB = {}; NB.forEach(function(x){ NBB[x.n] = x.b; });
  GEO.nb = nbGeo(); if(mapReady && map.getSource("nb")) map.getSource("nb").setData(GEO.nb);
  NBKEY = key; nbHi = {}; lsList(key).forEach(function(n){ if(nbByName(n) > -1) nbHi[n] = 1; });
  if(!list.length) lsList(key).forEach(function(n){ nbHi[n] = 1; }); // gemerkte Auswahl behalten, bis die Bezirke geladen sind
  nbSel = {}; applyNb(); scheduleOverlay();
}
function dOn(m){ return !!DL[m] && (!trRO() || m==="bike"); }
function dModes(){ var has = {}; if(!dynOn()) return [];
  ((VV.tr && VV.tr.lines) || []).forEach(function(l){ has[l.m] = 1; }); if((VV.tr && VV.tr.nbus) || (VV.bus && VV.bus.lines.length)) has.bus = 1;
  if(dOn("bus")) has.bus = 1; // eingeschaltete Busse bleiben im Menü, auch wenn der Ausschnitt gerade keine zeigt
  return DMODES.map(function(m){ return m[0]; }).filter(function(m){ return has[m]; }); }
function dLines(m){ if(!dynOn()) return []; return ((m==="bus" ? VV.bus && VV.bus.lines : VV.tr && VV.tr.lines) || []).filter(function(l){ return l.m===m; }); }
function dBike(){ return (dynOn() && VV.tr && VV.tr.bike) || []; }
function dSaveOff(){ lsSet("rp-doff", JSON.stringify(Object.keys(DOFF))); }
/* Daten in Karte und Menü übernehmen */
function destApply(part){
  if(DEST && part==="nb") nbUse(DEST.nb.nb, NBKEY);
  dData(); applyLayers(); scheduleOverlay();
}
var DSET = {};
function dBikeData(){ if(map.getSource("dbike")) map.getSource("dbike").setData({type:"FeatureCollection", features:dBike().map(function(s){ return {type:"Feature", properties:{n:s[2]}, geometry:{type:"Point", coordinates:[s[0], s[1]]}}; })}); }
function dData(){
  if(map && map.getSource("dtr")){
    var e = {type:"FeatureCollection", features:[]}, d = VV;
    var put = function(id, g){ var src = map.getSource(id); if(!src || (g && DSET[id]===g)) return; DSET[id] = g; src.setData(g || e); };
    put("dtr", d.tr ? d.tr.geo : null); put("dbus", d.bus ? d.bus.geo : null);
    if(d.tr && !d.tr._dots) d.tr._dots = lnDots(d.tr.geo, d.tr.st); put("ddot", d.tr ? d.tr._dots.geo : null); DSET.dotSt = d.tr ? d.tr._dots.st : {};
    var bst = d.bus && d.bus.st || null; if(d.tr && DSET.dstA===d.tr.st && DSET.dstB===bst) return dBikeData(); DSET.dstA = d.tr ? d.tr.st : null; DSET.dstB = bst;
    // Bushaltestelle am selben Punkt wie eine Tram-/Metro-Haltestelle (Pakete führen oft eine Haltestelle für alle): Buslinien als zweite Reihe unter deren Linien
    var ts = d.tr ? d.tr.st : [], add = {}, bs = (bst || []).filter(function(b){ var o = ts.find(function(x){ return x[2] && x[3]!=="train" && Math.abs(x[1]-b[1]) < .0004 && Math.abs(x[0]-b[0]) < .0006 && dist({la:x[1], lo:x[0]}, {la:b[1], lo:b[0]}) < 40; });
      if(!o) return true; add[ts.indexOf(o)] = (add[ts.indexOf(o)] ? add[ts.indexOf(o)]+";" : "")+b[5]; return false; });
    DSET.dstAll = [ts, bs, add]; DSET.lkSig = ""; dstPush();
    if(map.getSource("dbike")) map.getSource("dbike").setData({type:"FeatureCollection", features:dBike().map(function(s){ return {type:"Feature", properties:{n:s[2]}, geometry:{type:"Point", coordinates:[s[0], s[1]]}}; })});
  }
}
/* Linienkarte gezeichnet: Haltestellen auf deren Gleise setzen (Fahrplan-Punkt kann ~100 m daneben liegen, Paket-Verlauf läuft durch ihn hindurch);
   nur geladene Kacheln, daher nach jedem Laden (idle) neu, wenn sich die Linien geändert haben */
function lkGeo(){
  if(!lkOn()) return null; var F = [];
  Object.keys(LK.add).forEach(function(cc){ var id = "lk-"+cc; if(!map.getSource(id)) return;
    try { map.querySourceFeatures(id, {sourceLayer:"lines"}).forEach(function(f){ var g = f.geometry; if(!g) return;
      F.push({properties:{m:f.properties.m}, geometry:{coordinates:g.type==="LineString" ? [g.coordinates] : g.type==="MultiLineString" ? g.coordinates : []}}); }); } catch(e){} });
  return F.length ? {features:F} : null;
}
/* Umstiegsstation: Linien in mindestens zwei Farben (Plaketten „Nummer,Farbe;…“; Bahnhofsklassen „@reg,-“ zählen je Klasse) */
function stXOf(lb){ var k = {}; String(lb||"").split(";").forEach(function(x){ var i = x.lastIndexOf(","); if(i > 0) k[x.slice(i+1)==="-" ? x.slice(0, i) : x.slice(i+1).toLowerCase()] = 1; }); return Object.keys(k).length > 1 ? 1 : 0; }
function dstPush(){
  var A = DSET.dstAll; if(!A || !map.getSource("dst")) return;
  var lg = map.getZoom() >= 13 ? lkGeo() : null, sig = lg ? lg.features.length+"|"+Math.round(map.getZoom()) : "-"; if(sig===DSET.lkSig) return; DSET.lkSig = sig;
  var ts = lg ? stSnap(A[0], lg, 150) : A[0], bs = A[1], add = A[2];
  {
    if(map.getSource("dst")) map.getSource("dst").setData({type:"FeatureCollection", features:ts.concat(bs).map(function(s, i){ var lb = s[5] || ""; return {type:"Feature", properties:{n:s[2], m:s[3], r:s[4]===undefined ? 1 : s[4], lb:lb, x:stXOf(lb), lbb:add[i] ? "#"+s[3]+",-;"+lb+";/,-;#bus,-;"+add[i] : lb, dd:i < ts.length && DSET.dotSt && DSET.dotSt[i] ? 1 : 0}, geometry:{type:"Point", coordinates:[s[0], s[1]]}}; })});
  }
}
/* Zoomstufen wie Apple Karten: je weiter weg, desto weniger – erst Fern-/Regionalbahn, dann S-Bahn/Metro, dann Tram, Busse erst auf Straßenebene;
   Stationen nach Bedeutung (Umstiegsknoten zuerst), Namen der wichtigen Stationen zuerst */
var BSTZ = OV.z.busStop, DBUSLB = "lb", MZ = OV.z.mode, BUSZ = OV.z.bus;
function zStep(base, st){ var f = ["step", ["zoom"], false]; st.forEach(function(x){ f.push(x[0], x[1] ? ["all", base, x[1]] : base); }); return f; }
function lnZ(base, me){ me = me || ["get","m"];
  var zs = []; Object.keys(MZ).forEach(function(m){ if(zs.indexOf(MZ[m]) < 0) zs.push(MZ[m]); }); zs.sort(function(a, b){ return a - b; });
  return zStep(base, zs.map(function(z){ var later = Object.keys(MZ).filter(function(m){ return MZ[m] > z; }); return [z, later.length ? ["!", ["in", me, ["literal", later]]] : null]; }));
}
var SR = ["coalesce", ["get","r"], 1];
function stZ(base){ return zStep(base, [[11, [">=", SR, 3]], [12, [">=", SR, 2]], [13, [">=", SR, 1]], [14, null]]); }
function stLblZ(base){ return zStep(base, [[12, [">=", SR, 3]], [13, [">=", SR, 2]], [14, [">=", SR, 1]], [15, null]]); }
/* Name + Linien; ab BSTZ mit eingeschalteten Bussen (p = "lbb") die Buslinien derselben Haltestelle als zweite Reihe */
// Bushaltestellen wie Apple Karten nur Symbol + Linien, ohne Namen (Namen stehen im Pop-up; sonst verdrängen sich gegenüberliegende Haltestellen)
function dstImg(p){ var dl = isDark() ? "d" : "l", n = ["case", ["==", ["get","m"], "bus"], "", ["get","n"]]; return ["step", ["zoom"], ["concat", "tn|", n, "||", dl], 14.5, ["concat", "tn|", n, "|", ["get","lb"], "|", dl], BSTZ, ["concat", "tn|", n, "|", ["coalesce", ["get", p], ["get","lb"]], "|", dl]]; }
function dAddLayers(){
  var e = {type:"FeatureCollection", features:[]}, gl = !!map.getStyle().glyphs, halo = isDark() ? "#2C2B28" : "#ffffff";
  DSET = {}; ["dtr","dbus","dst","dbike","ddot"].forEach(function(s){ if(!map.getSource(s)) map.addSource(s, {type:"geojson", data:e}); });
  var W = function(a, b){ return ["interpolate",["linear"],["zoom"],10,["match",["get","m"],"tram",1,"funi",1.4,a],16,["match",["get","m"],"tram",3,"funi",3.5,b]]; };
  // Grundgerüst: Gleise aus den Kartenkacheln (überall, ohne Abfrage, offline mit dem Kartenpaket), grau unter den farbigen Linien
  var srcs = map.getStyle().sources, vs = null; Object.keys(srcs).forEach(function(k){ if(!vs && srcs[k].type==="vector") vs = k; });
  if(vs) try { map.addLayer({id:"vt-rail", type:"line", source:vs, "source-layer":"transportation", minzoom:OV.z.grid,
    filter:["any", ["==",["get","class"],"rail"], ["==",["get","class"],"transit"]],
    paint:{"line-color":isDark() ? OV.col.gridD : OV.col.grid, "line-opacity":ovZ(OV.op.grid), "line-width":ovZ(OV.w.grid)}, layout:ovLay("none")}, ovBelow()); } catch(e){}
  map.addLayer({id:"dbus", type:"line", source:"dbus", minzoom:BUSZ, paint:{"line-color":BUSCE(), "line-width":ovZ(OV.w.bus), "line-opacity":OV.op.bus, "line-offset":busSide(map.getCenter().lat)}, layout:ovLay("none")}, ovBelow()); BUSLA = Math.round(map.getCenter().lat);
  map.addLayer({id:"dtr", type:"line", source:"dtr", filter:["!=",["get","m"],"ferry"], paint:{"line-color":["get","c"], "line-width":lnWidth(["get","m"]), "line-offset":lnOffset(["coalesce", ["get","o"], 0])}, layout:ovLay("none")}, ovBelow());
  map.addLayer({id:"dtr-f", type:"line", source:"dtr", filter:["==",["get","m"],"ferry"], paint:{"line-color":OV.col.ferry, "line-width":ovZ(OV.w.ferry), "line-opacity":OV.op.ferry}, layout:ovLay("none")}, ovBelow()); ovCase("dtr");
  // Punkt je Linie an der Station (wie Apple Karten), Größe und Versatz wachsen wie line-offset (Bezug Zoom 16 = 1)
  var dz = OV.w.off.slice(); for(var di = 1; di < dz.length; di += 2) dz[di] = +(dz[di]/ovAt(OV.w.off, 16)).toFixed(3);
  map.addLayer({id:"ddot", type:"symbol", source:"ddot", minzoom:OV.z.stop, layout:{visibility:"none", "icon-image":["get","img"], "icon-rotate":["get","rot"], "icon-rotation-alignment":"map", "icon-pitch-alignment":"map", "icon-size":ovZ(dz), "icon-allow-overlap":true, "icon-ignore-placement":true}});
  map.addLayer({id:"dst", type:"circle", source:"dst", minzoom:OV.z.stop, maxzoom:OV.z.stopIcon, paint:STPAINT(), layout:{visibility:"none"}});
  // Bushaltestellen vor dem Symbol (Zoom 14 bis BSTZ) als kleiner Punkt in Busblau wie Apple Karten – sonst sah man beim Rauszoomen nicht, wo Busse halten (Ferdinand 01.11.)
  map.addLayer({id:"dbst", type:"circle", source:"dst", minzoom:OV.z.busDot, maxzoom:BSTZ, filter:["==", ["get","m"], "bus"], paint:{"circle-radius":ovZ(OV.w.busDot), "circle-color":BUSCE(), "circle-stroke-color":isDark() ? OV.col.caseD : "#ffffff", "circle-stroke-width":ovZ(OV.w.busDotRim)}, layout:{visibility:"none"}});
  // ab Zoom 14 Stationssymbol (Wagen in der Farbe des Verkehrsmittels) statt Punkt
  map.addLayer({id:"dst-ic", type:"symbol", source:"dst", minzoom:OV.z.stopIcon, layout:{visibility:"none", "icon-image":["concat", "ts|", ["get","m"]], "icon-size":ovZx(OV.w.stopIcon, OV.w.stopIconX), "icon-allow-overlap":true, "icon-ignore-placement":true, "symbol-sort-key":["-", 0, SR]}});
  // Stationsname fett rechts neben dem Symbol, ab Zoom 14,5 darunter die Linien als farbige Plaketten (wie Apple Karten) – als Bild in der Systemschrift
  map.addLayer({id:"dst-lbl", type:"symbol", source:"dst", minzoom:OV.z.stopName, layout:{visibility:"none", "symbol-sort-key":["-", 0, SR],
    "icon-image":dstImg(DBUSLB = "lb"),
    "icon-anchor":"top-left", "icon-offset":["step", ["zoom"], ["literal", [6, -10]], 14, ["literal", [13, -10]]], "icon-padding":2}}, "dst-ic"); // unter dem Symbol (Symbol bleibt sichtbar); Namen weichen einander aus, Symbole sperren nichts – sonst fiele z. B. Times Sq-42 St weg
  map.addLayer({id:"dbike", type:"circle", source:"dbike", minzoom:12, paint:{"circle-color":CBCOL, "circle-stroke-color":"#ffffff", "circle-stroke-width":["interpolate",["linear"],["zoom"],12,.7,16,1.4], "circle-opacity":.85, "circle-radius":["interpolate",["linear"],["zoom"],12,1.8,14,2.8,16,4.5]}, layout:{visibility:"none"}}, LBLB); // Leihräder dezent und unter der Kartenschrift
  map.addLayer({id:"dtr-lbl", type:"symbol", source:"dtr", minzoom:OV.z.lineBadge, layout:TPLINE(["get","k"], ["get","c"])}, "dst-lbl"); // unter den Namen: Stationsnamen haben Vorrang vor Linien-Plaketten
  // Bus wie Apple Karten: Plakette mit der Nummer, daneben der Name in der Linienfarbe („20 Madison“); auf langen Strecken wiederholt, Abstand wächst nicht mit dem Zoom (dünnt sich beim Herauszoomen selbst aus)
  map.addLayer({id:"dbus-lbl", type:"symbol", source:"dbus", minzoom:OV.z.busBadge, layout:Object.assign(TPLINE(["get","k"], BUSCE()), {"icon-image":["concat", "tb|", ["get","k"], "|", BUSCE(), "|", ["coalesce", ["get","n"], ""], "|", isDark() ? "d" : "l"], "symbol-spacing":420, "icon-padding":10})}, "dst-lbl");

}
function dApplyMap(){
  if(!mapReady || !map.getLayer("dtr")) return;
  var dy = dynOn(), on = dy ? DMODES.map(function(m){ return m[0]; }).filter(dOn) : [], off = ["!", ["in", ["get","id"], ["literal", Object.keys(DOFF)]]];
  var vis = function(l, v){ if(map.getLayer(l)) map.setLayoutProperty(l, "visibility", v ? "visible" : "none"); };
  var rail = on.filter(function(m){ return m!=="bus"; });
  ["dtr","dtr-f","dtr-lbl","ddot"].forEach(function(l){ vis(l, dy && rail.length && !lkOn()); });
  if(map.getLayer("ddot")) map.setFilter("ddot", stZ(["all", ["in", ["get","m"], ["literal", rail]], off])); // Stationen nach Bedeutung wie der Kreis: weit weg nur Umstiegsknoten // Linienkarte zeichnet die Linien, wenn sie da ist
  if(map.getLayer("dtr-lbl")) map.setFilter("dtr-lbl", ["all", ["in", ["get","m"], ["literal", rail]], off]);
  map.setFilter("dtr", lnZ(["all", ["!=",["get","m"],"ferry"], ["in", ["get","m"], ["literal", rail]], off]));
  map.setFilter("dtr-f", lnZ(["all", ["==",["get","m"],"ferry"], ["in", ["get","m"], ["literal", rail]], off]));
  vis("dbus", dy && dOn("bus")); vis("dbus-lbl", dy && dOn("bus")); var bz = ["step", ["zoom"], ["all", off, ["==", ["coalesce", ["get","f"], 1], 1]], BUSALL, off]; // Übersicht: nur Hauptbusse, nah alle
  map.setFilter("dbus", bz); var bla = Math.round(map.getCenter().lat); if(bla!==BUSLA){ BUSLA = bla; map.setPaintProperty("dbus", "line-offset", busSide(bla)); } if(map.getLayer("dbus-lbl")) map.setFilter("dbus-lbl", bz);
  var bOn = dy && dOn("bus"), sOn = dy && (rail.length || bOn);
  if((bOn ? "lbb" : "lb")!==DBUSLB && map.getLayer("dst-lbl")){ DBUSLB = bOn ? "lbb" : "lb"; map.setLayoutProperty("dst-lbl", "icon-image", dstImg(DBUSLB)); } // Buslinien nur bei eingeschalteten Bussen
  vis("dst", dy && rail.length); vis("dst-ic", sOn); vis("dst-lbl", sOn); vis("dbst", bOn);
  var srail = rail.some(railFam) ? rail.concat(["train"]) : rail; // Bahnhöfe kennen nur „Zug“, nicht die Art
  // Bushaltestellen (Symbol + Linien) erst ab Zoom 15,5, wie bei Apple Karten erst beim näheren Hinsehen
  var inS = ["in", ["get","m"], ["literal", srail]], nd = lkOn() ? true : ["!=", ["coalesce", ["get","dd"], 0], 1]; // Station mit Punkten auf den Linien: kein Symbol darüber (wie Apple), Name bleibt
  var wB = bOn ? ["step", ["zoom"], ["all", inS, nd], BSTZ, ["all", ["in", ["get","m"], ["literal", srail.concat(["bus"])]], nd]] : ["all", inS, nd];
  map.setFilter("dst", stZ(["all", inS, lkOn() ? true : ["!=", ["coalesce", ["get","dd"], 0], 1]])); /* mit Punkten auf den Linien kein Kreis in der Mitte */ if(map.getLayer("dst-ic")) map.setFilter("dst-ic", wB); if(map.getLayer("dst-lbl")) map.setFilter("dst-lbl", bOn ? stLblZ(inS).concat([BSTZ, ["in", ["get","m"], ["literal", srail.concat(["bus"])]]]) : stLblZ(inS));
  vis("dbike", dy && layers.bike && !(DEST && CB.sys.length)); // OpenStreetMap-Stationen nur, solange kein Leihrad-System mit Live-Daten bekannt ist
  if(map.getLayer("vt-rail")) map.setFilter("vt-rail", ["all", dy ? ["in", ["get","class"], ["literal", ["rail","transit"]]] : ["==", ["get","class"], "rail"], ["!", ["in", ["coalesce", ["get","service"], ""], ["literal", ["yard","siding","spur","crossover"]]]]]); // U-Bahn in NYC kommt farbig aus den eigenen Daten
  vis("vt-rail", ((dy && rail.length) || (!dy && !DEST && (layers.sub || layers.bus))) && !trRO()); // auch in New York und beim Rauszoomen: Fernverkehr zwischen den Städten // graues Grundgerüst aus den Kartenkacheln: sofort da, bis die Linien geladen sind
  tlApply();
}
/* Menü: ÖPNV → Verkehrsmittel des Ziels → einzelne Linien (wie U-Bahn/Bus in New York) */
var DCHEV = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 6l4 4 4-4\"/></svg>";
function destUi(){
  var el = $("lTrDyn"); if(!el) return;
  var dy = dynOn(), br = $("lBike").closest("label");
  if(br) br.style.display = dy && !dBike().length && !(DEST && CB.sys.length) ? "none" : "";
  if(!dy){ el.innerHTML = ""; trSync(); return; }
  var h = "", ms = dModes(), ro = trRO(), vs = vtStat(), z = mapReady ? map.getZoom() : 12, retry = " <button type=\"button\" class=\"btn g s\" data-act=\"dretry\" data-p=\"tr\">Erneut versuchen</button>";
  var tl = tlOn(), cpv = cpView(), zmin = cpv ? 6 : tl ? TLZ : VTL.a.z;
  if(cpv) vs = {load:cpv.st.rail==="load" ? 1 : 0, err:0, off:0, ok:1};
  if(tl && TL.err) h += "<p class=\"note dnote\">Transitland antwortet gerade nicht ("+(TL.err===429 ? "Kontingent erreicht" : "Server")+")."+retry+"</p>";
  if(z < zmin) h += "<p class=\"note dnote\">Näher heranzoomen, um den ÖPNV in diesem Kartenausschnitt zu sehen.</p>";
  else if(!VV.tr || !ms.length) h += "<p class=\"note dnote\">"+(vs.load ? "ÖPNV in diesem Kartenausschnitt wird geladen …" : vs.err ? "ÖPNV in diesem Kartenausschnitt kam nicht an (Server ausgelastet oder zu viele Daten)."+retry
    : vs.off ? "Offline: ÖPNV in diesem Kartenausschnitt lädt, sobald du wieder Internet hast." : VV.tr ? "Keine ÖPNV-Linien in diesem Kartenausschnitt"+(cpv ? "." : " (OpenStreetMap).") : "ÖPNV in diesem Kartenausschnitt wird geladen …")+"</p>";
  else if(vs.err) h += "<p class=\"note dnote\">Ein Teil des Kartenausschnitts kam nicht an."+retry+"</p>";
  if(!ro) ms.forEach(function(m){
    var ls = dLines(m), on = dOn(m), n = ls.filter(function(l){ return !DOFF[l.m+":"+l.k]; }).length, open = on && !!dOpen[m];
    var cs = m==="bus" ? ["var(--bus)"] : ls.slice(0, 4).map(function(l){ return l.c; }), sw = cs.length > 1 ? "linear-gradient(90deg,"+cs.map(function(c, i){ return c+" "+(i*100/cs.length)+"% "+((i+1)*100/cs.length)+"%"; }).join(",")+")" : (cs[0] || DCOL[m]);
    h += "<div class=\"lrow\"><label><input type=\"checkbox\" id=\"ld-"+m+"\" data-dm=\""+m+"\""+(on ? " checked" : "")+"><span class=\"sw\" style=\"background:"+sw+"\"></span>"+DMNAME[m]+" <small class=\"ltr-n\">"+(on && ls.length && n < ls.length ? n+" von "+ls.length : "")+"</small></label>"+
      "<button type=\"button\" class=\"lfbtn lchev"+(open ? " open" : "")+(on && n < ls.length ? " act" : "")+"\" data-act=\"dfold\" data-m=\""+m+"\" aria-expanded=\""+open+"\" aria-label=\""+DMNAME[m]+": Linien auswählen\""+(on ? "" : " hidden")+">"+DCHEV+"</button></div>";
    if(!open) return;
    h += "<div class=\"lines\" id=\"dLines-"+m+"\">";
    if(m==="bus" && z < (cpv ? BUSZ : tl ? TLZB : VTL.c.z)) h += "<span class=\"cnt\">Busse erscheinen beim Heranzoomen auf Straßenebene.</span>";
    else if(m==="bus" && !VV.bus) h += "<span class=\"cnt\">"+(vs.err || (cpv && cpv.st.bus==="err") ? "Buslinien konnten nicht geladen werden. <button type=\"button\" class=\"btn g s\" data-act=\"dretry\" data-p=\"bus\">Erneut versuchen</button>" : "Buslinien werden geladen …")+"</span>";
    else {
      var short = ls.every(function(l){ return l.k.length <= 4; }), q = m==="bus" ? dQ.trim().toLowerCase() : "", sh = ls.filter(function(l){ return !q || (l.k+" "+l.n).toLowerCase().indexOf(q) > -1; });
      var btn = function(l){ var id = l.m+":"+l.k, pr = !DOFF[id], t = l.n && l.n!==l.k ? " title=\""+esc(l.n)+"\"" : "";
        if(short && m!=="bus") return "<button type=\"button\" data-act=\"dln\" data-id=\""+esc(id)+"\" aria-pressed=\""+pr+"\" aria-label=\"Linie "+esc(l.k)+"\""+t+"><span class=\"bul"+(l.k.length > 2 ? " bus" : "")+"\" style=\"background:"+l.c+";color:"+txtCol(l.c)+"\">"+esc(l.k)+"</span></button>";
        return "<button type=\"button\" data-act=\"dln\" data-id=\""+esc(id)+"\" aria-pressed=\""+pr+"\""+t+(m==="bus" || !pr ? "" : " style=\"background:"+l.c+";border-color:"+l.c+";color:"+txtCol(l.c)+"\"")+">"+esc(l.k)+"</button>"; };
      if(m==="bus" || ls.length > 30) h += "<div class=\"la\"><input type=\"search\" id=\"dQ\" data-m=\""+m+"\" value=\""+esc(dQ)+"\" placeholder=\"Linie suchen\" aria-label=\"Linie suchen\" autocomplete=\"off\"><button type=\"button\" data-act=\"dlnall\" data-m=\""+m+"\">Alle</button><button type=\"button\" data-act=\"dlnnone\" data-m=\""+m+"\">Keine</button></div>";
      h += "<div class=\""+(short && m!=="bus" ? "lb" : "bb")+"\" role=\"group\" aria-label=\""+DMNAME[m]+"\">"+sh.slice(0, 400).map(btn).join("")+"</div>";
      if(!(m==="bus" || ls.length > 30)) h += "<div class=\"la\"><span class=\"cnt\">"+n+" von "+ls.length+" sichtbar</span><button type=\"button\" data-act=\"dlnall\" data-m=\""+m+"\">Alle</button><button type=\"button\" data-act=\"dlnnone\" data-m=\""+m+"\">Keine</button></div>";
      else h += "<span class=\"cnt\">"+n+" von "+ls.length+" Linien sichtbar</span>";
    }
    h += "</div>";
  });
  var f = document.activeElement && document.activeElement.id==="dQ";
  el.innerHTML = h;
  if(f){ var qi = $("dQ"); if(qi){ qi.focus(); qi.setSelectionRange(qi.value.length, qi.value.length); } }
  trSync();
}
function dToggle(m, v){
  DL[m] = v ? 1 : 0; lsSet("rp-dl", JSON.stringify(DL));
  applyLayers(); scheduleOverlay();
}
function trDynOn(){ return DMODES.some(function(m){ return m[0]!=="bike" && dOn(m[0]); }) || $("lBike").checked; }
function trIds(){ if(!dynOn()) return TRIDS; var ids = dModes().map(function(m){ return "ld-"+m; }); if(dBike().length) ids.push("lBike"); return ids; }
var ovPending = false;
function scheduleOverlay(){ if(ovPending) return; ovPending = true; requestAnimationFrame(function(){ ovPending = false; drawOverlay(); }); }
function routePts(k){ return ord(k).map(P).filter(function(p){ return hasLoc(p) && !p.nl; }); }
var hideDone = lsGet("nyc-hide-done")==="1";
// Telefon beim Bearbeiten (Ferdinand 08.12.2026): Erledigte klappen von selbst ein, „N erledigt · zeigen“ holt sie für diese Sitzung zurück
var doneShow = false;
function hid(id){ return (k2() && !isRO() ? !doneShow : hideDone) && !!T().done[id]; }
/* Kartenfilter „Besuchte Orte & Fotospots“: standardmäßig an; Beobachter haben eine eigene Einstellung */
function visKey(){ return isRO() ? "nyc-l-vis-ro" : "nyc-l-vis"; }
function visOn(){ return lsGet(visKey())!=="0"; }
/* Kartenfilter „Alle Orte der Reise“: standardmäßig aus – mit gewähltem Tag zeigt die Karte nur dessen Orte */
function allPOn(){ return lsGet("rp-l-allp")==="1"; }
// „Erledigte ausblenden“ gilt nur für die Liste; auf der Karte entscheidet der Filter „Besuchte Orte & Fotospots“
function mapHid(id){ return !visOn() && !!T().done[id]; }
function onScreen(q, pad){ return q[0]>-pad && q[0]<W+pad && q[1]>-pad && q[1]<H+pad; }
function upright(deg){ deg = ((deg%360)+540)%360-180; if(deg>90) deg-=180; if(deg<-90) deg+=180; return deg; }
function f1(n){ return n.toFixed(1); }

