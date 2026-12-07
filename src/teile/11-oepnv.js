/* ---------- ÖPNV-Routing (U-Bahn, offline aus dem Fahrplan) ---------- */
var WALK = 1.33/1.3;        // Gehgeschwindigkeit in m/s inkl. Umwegfaktor
var WAIT = 300, WAITBUS = 420;             // mittlere Wartezeit beim Einsteigen (s)
var NETOUT = null;
function netInit(){
  if(NETOUT) return;
  NETOUT = NET.s.map(function(){ return []; });
  NET.e.forEach(function(e, i){ NETOUT[e[0]].push(i); });
  NET.t.forEach(function(t, i){ NETOUT[t[0]].push(-1 - i); });
}
/* ---------- Busse (MTA Manhattan + Brooklyn): werden nachgeladen und ins Netz eingefügt ---------- */
var NS0 = NET.s.length, NR0 = NET.r.length, busReady = false, busLoading = false;
function isBus(ri){ return ri >= NR0 && NET.r[ri][3]!=="ferry"; }
function isFerry(ri){ return ri >= NR0 && NET.r[ri][3]==="ferry"; }
function lineKind(ri){ return isFerry(ri) ? "ferry" : isBus(ri) ? "bus" : "sub"; }
var WAITFERRY = 900;
function waitOf(ri){ return ri < NR0 ? WAIT : isFerry(ri) ? WAITFERRY : WAITBUS; }
function isBusStop(si){ return si >= NS0; }
/* Busse/Fähren (bus.json, 1,6 MB) und U-Bahn-Fahrplan (nyc-sched.json, 300 KB) nur laden, wenn New York gebraucht wird: Route im NYC-Netz, Ort in NYC, Reise mit NYC-Ziel (beim Start) */
function nycNeed(){ loadBus(); }
function tripInNYC(){ var t = T(); if(!t) return false; var os = (t.orte||[]).filter(function(o){ return o && (hasLoc(o) || o.bb); });
  var cs = os.length > 1 ? os.map(function(o){ return destNow(o, true); }) : [destNow(null, true)]; return cs.some(function(C){ return C && inNYC(C); }); }
function loadBus(){
  if(busReady || busLoading) return; busLoading = true;
  var get = function(f){ return fetch(f).then(function(r){ if(!r.ok) throw r.status; return r.json(); }); };
  Promise.all([get("bus.json"), SCHED ? SCHED : get("nyc-sched.json")]).then(function(x){ SCHED = x[1]; mergeBus(x[0]); }).catch(function(){ busLoading = false; setTimeout(loadBus, 30000); });
}
function mergeBus(B){
  var SB = NET.s.length, RB = NET.r.length, HB = NET.h.length, n = B.net;
  n.s.forEach(function(x){ NET.s.push(x); });
  n.r.forEach(function(x){ NET.r.push([x[0], x[1], x[2], x[3] || "bus"]); });
  n.h.forEach(function(x){ NET.h.push(x); });
  n.e.forEach(function(e){ NET.e.push([e[0]+SB, e[1]+SB, e[2]+RB, e[3]+HB, e[4], e[5]]); });
  // Umstiege zu Fuß: Bus ↔ U-Bahn bis 200 m, Bus ↔ Bus bis 100 m (Rasterverfahren)
  var cell = 200, grid = {};
  NET.s.forEach(function(x, i){ var k = Math.floor(x[1]/cell)+"|"+Math.floor(x[2]/cell); (grid[k] = grid[k] || []).push(i); });
  for(var i=SB;i<NET.s.length;i++){
    var x = NET.s[i], gx = Math.floor(x[1]/cell), gy = Math.floor(x[2]/cell);
    for(var dx=-1;dx<=1;dx++) for(var dy=-1;dy<=1;dy++){
      (grid[(gx+dx)+"|"+(gy+dy)]||[]).forEach(function(j){
        if(j===i) return; var y = NET.s[j], d = Math.hypot(x[1]-y[1], x[2]-y[2]);
        if(j < SB){ if(d < 200){ var c = Math.round(d/WALK + 60); NET.t.push([i, j, c]); NET.t.push([j, i, c]); } }
        else if(j > i && d < 100){ var c2 = Math.round(d/WALK + 20); NET.t.push([i, j, c2]); NET.t.push([j, i, c2]); }
      });
    }
  }
  // Fähranleger liegen oft weiter weg: Fußwege bis 700 m zu U-Bahn und Bus
  var ferryStops = {}; NET.e.forEach(function(e){ if(e[2] >= RB && n.r[e[2]-RB] && n.r[e[2]-RB][3]==="ferry"){ ferryStops[e[0]] = 1; ferryStops[e[1]] = 1; } });
  Object.keys(ferryStops).forEach(function(k){ var i = +k, x = NET.s[i];
    for(var j=0;j<NET.s.length;j++){ if(j===i || ferryStops[j]) continue; var y = NET.s[j], d = Math.hypot(x[1]-y[1], x[2]-y[2]);
      if(d >= 100 && d < 700 && sameLand(stLand(i), stLand(j))){ var c3 = Math.round(d/WALK + 60); NET.t.push([i, j, c3]); NET.t.push([j, i, c3]); } }
  });
  BUSSCHED = {base:SB, rbase:RB, hbase:HB, g:B.sched.p};
  NETOUT = null; TRCACHE = {}; ALTCACHE = {}; SCH = null; RIDEC = {}; busReady = true; busLoading = false;
  renderSheet(); renderCard(); scheduleOverlay();
}
var BUSSCHED = null;
function stLL(i){ var s = NET.s[i]; return {la: LAT0 - s[2]/KM, lo: s[1]/(COS*KM) - 74}; }
function lineBadge(m, ri){
  var rr = NET.r[ri], nm = lineName(ri);
  if(ri < NR0) return "<circle cx=\""+f1(m[0])+"\" cy=\""+f1(m[1])+"\" r=\"10\" fill=\""+rr[1]+"\" stroke=\"var(--land)\" stroke-width=\"2\"/><text x=\""+f1(m[0])+"\" y=\""+f1(m[1]+4)+"\" text-anchor=\"middle\" font-size=\"12\" font-weight=\"700\" fill=\""+rr[2]+"\">"+esc(nm)+"</text>";
  var w = 10 + nm.length*6.6;
  return "<rect x=\""+f1(m[0]-w/2)+"\" y=\""+f1(m[1]-9)+"\" width=\""+f1(w)+"\" height=\"18\" rx=\"5\" fill=\""+rr[1]+"\" stroke=\"var(--land)\" stroke-width=\"2\"/><text x=\""+f1(m[0])+"\" y=\""+f1(m[1]+4)+"\" text-anchor=\"middle\" font-size=\"11\" font-weight=\"700\" fill=\""+rr[2]+"\">"+esc(nm)+"</text>";
}
function lineName(ri){ var n = NET.r[ri][0]; return isExt(ri) || ri >= NR0 || n==="SIR" ? n : n.replace(/X$/,""); }
function lineBul(ri){ var r = NET.r[ri]; return "<span class=\"bul"+(isFerry(ri)?" bus ferry":isBus(ri)?" bus":isExt(ri)?" bus ext":"")+"\" style=\"background:"+r[1]+";color:"+r[2]+"\">"+esc(lineName(ri))+"</span>"; }
function dayMask(k){ var d = parseD(k); if(!d) return 1; var w = d.getUTCDay(); return w===0 ? 4 : w===6 ? 2 : 1; }
var TRCACHE = {};
function transit(a, b, k, xq){ var X = extAlts(a, b, k, xq); return X ? X[0] : transitCore(a, b, k, null); }
function transitCore(a, b, k, opt){
  nycNeed(); // Routing im NYC-Netz: Busse/Fähren nachladen (Ergebnis wird nach dem Laden neu berechnet)
  var ban = opt && opt.ban || {}, xp = opt && opt.xp || 0, pf = opt && opt.pf || 0, pref = opt && opt.pref || "", force = !!(opt && opt.force);
  var mask = dayMask(k), key = [a.la,a.lo,b.la,b.lo,mask, Object.keys(ban).join("."), xp, pf, force?1:0, pref].join(",");
  if(TRCACHE[key]) return TRCACHE[key];
  netInit();
  var direct = dist(a,b), walkT = direct/WALK;
  var res = {walk:true, secs:walkT, d:direct, legs:[{t:"walk", secs:walkT, d:direct, to:"Ziel"}]};
  if(direct < (force ? 350 : 700)){ TRCACHE[key] = res; return res; }
  // Dijkstra über Bahnsteig-Knoten (0..N-1) und Fahr-Knoten (Station × Linie × Richtung)
  var N = NET.s.length, idOf = {}, nodes = [], best = {}, prev = {};
  function ride(s, r, hd){ var k2 = s+"|"+r+"|"+hd; if(idOf[k2]===undefined){ idOf[k2] = N + nodes.length; nodes.push([s,r,hd]); } return idOf[k2]; }
  var heap = [];
  function push(n, c){ heap.push([c,n]); var i = heap.length-1; while(i>0){ var p2 = (i-1)>>1; if(heap[p2][0] <= heap[i][0]) break; var t2 = heap[p2]; heap[p2] = heap[i]; heap[i] = t2; i = p2; } }
  function pop(){ var top = heap[0], last = heap.pop(); if(heap.length){ heap[0] = last; var i = 0; for(;;){ var l = 2*i+1, r2 = l+1, m = i; if(l<heap.length && heap[l][0]<heap[m][0]) m = l; if(r2<heap.length && heap[r2][0]<heap[m][0]) m = r2; if(m===i) break; var t3 = heap[m]; heap[m] = heap[i]; heap[i] = t3; i = m; } } return top; }
  function relax(n, c, from, how){ if(best[n]===undefined || c < best[n]){ best[n] = c; prev[n] = [from, how]; push(n, c); } }
  var START = -1, END = -2, endBest = Infinity, endPrev = null;
  var aL = landOf(a), bL = landOf(b);
  NET.s.forEach(function(s, i){ var d = dist(a, stLL(i)); if(d < 1300 && (d < 250 || sameLand(aL, stLand(i)))) relax(i, d/WALK, START, ["walk", d]); });
  var exits = {}; NET.s.forEach(function(s, i){ var d = dist(stLL(i), b); if(d < 1300 && (d < 250 || sameLand(bL, stLand(i)))) exits[i] = d; });
  while(heap.length){
    var it = pop(), c = it[0], n = it[1];
    if(c > best[n] || c >= endBest) continue;
    if(n < N){
      if(exits[n]!==undefined){ var ce = c + exits[n]/WALK; if(ce < endBest){ endBest = ce; endPrev = [n, ["walk", exits[n]]]; } }
      NETOUT[n].forEach(function(ei){
        if(ei >= 0){ var e = NET.e[ei]; if(!(e[5] & mask)) return;
          var wt = waitOf(e[2]);
          if(pf) wt = isFerry(e[2]) ? 240 : wt + (pf > 1 ? 2400 : 900);
          // Routenoptionen: nicht bevorzugte Verkehrsmittel kosten einen Aufschlag, bevorzugte Fähren werden nicht durch die lange Wartezeit benachteiligt
          if(pref){ var kd = lineKind(e[2]); if(pref.indexOf(kd) < 0) wt += 900; else if(kd==="ferry") wt = Math.min(wt, 240); }
          relax(ride(n, e[2], e[3]), c + wt + (ban[e[2]] ? 1800 : 0) + xp, n, ["board"]); }
        else { var t = NET.t[-1-ei]; relax(t[1], c + t[2], n, ["xfer", t[2]]); }
      });
    } else {
      var st = nodes[n-N];
      relax(st[0], c + 60, n, ["alight"]);
      NETOUT[st[0]].forEach(function(ei){ if(ei < 0) return; var e = NET.e[ei]; if(e[2]===st[1] && e[3]===st[2] && (e[5] & mask)) relax(ride(e[1], st[1], st[2]), c + e[4], n, ["ride", e[4]]); });
    }
  }
  if(!endPrev || (!force && endBest > walkT - 120)){ TRCACHE[key] = res; return res; }
  // Weg rekonstruieren
  var steps = [["walkEnd", endPrev[1][1], endPrev[0]]], cur2 = endPrev[0];
  while(cur2 !== START){ var pv = prev[cur2]; steps.push([pv[1][0], pv[1][1], cur2, pv[0]]); cur2 = pv[0]; }
  steps.reverse();
  var legs = [], open = null;
  steps.forEach(function(s){
    var kind = s[0];
    if(kind==="walk") legs.push({t:"walk", secs:s[1]/WALK, d:s[1], to:NET.s[s[2]][0], st:s[2]});
    else if(kind==="board"){ var nd = nodes[s[2]-N]; open = {t:"ride", r:nd[1], hd:NET.h[nd[2]], from:nd[0], stops:[nd[0]], secs:0}; legs.push(open); }
    else if(kind==="ride"){ var nd2 = nodes[s[2]-N]; open.stops.push(nd2[0]); open.secs += s[1]; }
    else if(kind==="alight"){ open.to = s[2]; open = null; }
    else if(kind==="xfer") legs.push({t:"xfer", secs:s[1], from:s[3], to:s[2]});
    else if(kind==="walkEnd") legs.push({t:"walk", secs:s[1]/WALK, d:s[1], to:"Ziel", st:s[2]});
  });
  // tatsächliche Dauer ohne Strafzuschläge; parallele Linien je Fahrt ergänzen
  var real = 0;
  legs.forEach(function(l){ if(l.t==="ride"){ real += l.secs + 60 + waitOf(l.r); l.alt = parallelLines(l, mask); } else real += l.secs; });
  res = {walk:false, secs:real, d:direct, legs:legs};
  if(real > walkT - 120){ if(force) res.walkSecs = walkT; else res = {walk:true, secs:walkT, d:direct, legs:[{t:"walk", secs:walkT, d:direct, to:"Ziel"}]}; }
  TRCACHE[key] = res; return res;
}
/* ---------- ÖPNV über New York hinaus (Transitous / MOTIS): Flughafen Newark, NJ Transit, PATH, LIRR, Metro-North, andere Reiseziele ----------
   Ist Start oder Ziel nicht am eingebauten NYC-Netz (oder liegt das Reiseziel außerhalb New Yorks), kommt die Verbindung von
   api.transitous.org (offene Fahrplandaten weltweit). Haltestellen und Linien werden unter Schlüsseln "x…" bzw. "y…" in NET.s/NET.r
   abgelegt – außerhalb der Zahlenindizes, damit das NYC-Routing sie nicht sieht, Anzeige und Karte sie aber wie NYC-Linien nutzen.
   Fahrten tragen echte Zeiten (l.dep/l.arr, Sekunden ab Mitternacht vor Ort) und echte Streckenverläufe (EXTGEO). */
var EXTAPI = "https://api.transitous.org/api/v5/plan", EXT = {}, EXTK = {}, EXTN = 0, EXTGEO = {}, EXTNEAR = {};
var EXTMODE = {RAIL:"Zug", HIGHSPEED_RAIL:"Zug", LONG_DISTANCE:"Zug", NIGHT_RAIL:"Nachtzug", REGIONAL_RAIL:"Zug", REGIONAL_FAST_RAIL:"Zug", SUBURBAN:"S-Bahn", SUBWAY:"U-Bahn", METRO:"U-Bahn", TRAM:"Tram", BUS:"Bus", COACH:"Fernbus", FERRY:"Fähre", FUNICULAR:"Standseilbahn", AERIAL_LIFT:"Seilbahn", CABLE_CAR:"Seilbahn", AIRPLANE:"Flug", ODM:"Rufbus", OTHER:""};
var EXTCOL = {BUS:"#5E7FA8", COACH:"#5E7FA8", FERRY:"#2E86AB", TRAM:"#B0563A", SUBWAY:"#3D6E9E", METRO:"#3D6E9E", SUBURBAN:"#2F7D5B"};
function isExt(ri){ return typeof ri==="string"; }
function extKind(ri){ return isExt(ri) && NET.r[ri] ? EXTMODE[NET.r[ri][4]] || "" : ""; }
function extStop(n, la, lo){
  var k = n+"@"+la.toFixed(4)+","+lo.toFixed(4);
  if(!EXTK[k]){ EXTK[k] = "x"+(EXTN++); NET.s[EXTK[k]] = [n, (lo+74)*COS*KM, (LAT0-la)*KM]; }
  return EXTK[k];
}
function extLine(n, c, tc, m){
  var k = "r|"+n+"|"+c+"|"+m;
  if(!EXTK[k]){ EXTK[k] = "y"+(EXTN++); NET.r[EXTK[k]] = [n, c, tc, "ext", m]; }
  return EXTK[k];
}
// liegt ein Punkt am eingebauten NYC-Netz (U-Bahn-Station in Gehweite)?
function nycNear(p){
  var k = p.la.toFixed(3)+","+p.lo.toFixed(3); if(k in EXTNEAR) return EXTNEAR[k];
  var o = false; for(var i = 0; i < NS0 && !o; i++){ if(dist(p, stLL(i)) < 1300) o = true; }
  return (EXTNEAR[k] = o);
}
// nur nach den Punkten der Etappe: DEST hängt von Ziel-Ansicht und Kartenausschnitt ab (Ziel Paris offen → New-Yorker Etappen liefen sonst über Transitous)
function extWanted(a, b){ return dist(a, b) >= 1500 && (!nycNear(a) || !nycNear(b)); }
function polyDec(s, pr){
  var f = Math.pow(10, pr || 6), i = 0, la = 0, lo = 0, out = [];
  while(i < s.length){
    var v = [0, 0];
    for(var j = 0; j < 2; j++){ var sh = 0, r = 0, b; do { b = s.charCodeAt(i++) - 63; r |= (b & 31) << sh; sh += 5; } while(b >= 32); v[j] = r & 1 ? ~(r >> 1) : r >> 1; }
    la += v[0]; lo += v[1]; out.push([la/f, lo/f]);
  }
  return out;
}
// Ortszeit (Sekunden ab Mitternacht) eines Zeitpunkts in einer Zeitzone
function tzSecs(ms, tz){
  try { var o = {}; new Intl.DateTimeFormat("en-GB", {timeZone:tz || "America/New_York", hour:"2-digit", minute:"2-digit", second:"2-digit", hour12:false}).formatToParts(new Date(ms)).forEach(function(x){ o[x.type] = x.value; });
    return (+o.hour%24)*3600 + (+o.minute)*60 + (+o.second); } catch(e){ var d = new Date(ms); return d.getHours()*3600 + d.getMinutes()*60 + d.getSeconds(); }
}
// Abfragezeitpunkt (UTC-ms) für Tag k und Ortszeit tm ("HH:MM"); Zeitzone: New York in der Region, sonst grob nach Längengrad
function extWhen(k, tm, p){
  var q = tm.split(":"), base = Date.UTC(+k.slice(0,4), +k.slice(5,7)-1, +k.slice(8,10), +q[0], +q[1]);
  var nyc = p.lo > -76.5 && p.lo < -71.5 && p.la > 39 && p.la < 42.5;
  if(!nyc) return base - Math.round(p.lo/15)*3600000;
  var off = (tzSecs(base, "America/New_York") - (base/1000 % 86400) + 86400*1.5) % 86400 - 43200; // Abstand Ortszeit – UTC
  return base - off*1000;
}
// Fahrplan-Auskunft je Etappe: Ergebnis gemerkt (Speicher + Gerät), solange es lädt: null
function extFor(a, b, k, xq){
  var now = k===nyNow().key || k===todayKey(), tm = xq && xq.tm || (now ? "" : "09:00"), arr = !!(xq && xq.arr && xq.tm);
  var ms = tm ? extWhen(k, tm, a) : Math.floor(Date.now()/600000)*600000;
  var key = [a.la.toFixed(4), a.lo.toFixed(4), b.la.toFixed(4), b.lo.toFixed(4), tm ? k+" "+tm : "jetzt"+ms, arr?1:0].join(",");
  var e = EXT[key];
  if(!e){ var st = extStore()[key]; if(st && Date.now() - st.at < 7*86400000) e = EXT[key] = {st:"ok", raw:st.it}; }
  if(e){ if(e.st==="ok" && !e.alts) e.alts = extBuild(e.raw, a, b); return e; }
  e = EXT[key] = {st:"load"};
  var u = EXTAPI+"?fromPlace="+a.la.toFixed(6)+","+a.lo.toFixed(6)+"&toPlace="+b.la.toFixed(6)+","+b.lo.toFixed(6)+"&time="+new Date(ms).toISOString()+(arr ? "&arriveBy=true" : "")+"&numItineraries=5&language=de";
  fetch(u).then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){
    e.raw = extSlim(j && j.itineraries || []); e.st = "ok"; e.alts = null;
    var S0 = extStore(); S0[key] = {at:Date.now(), it:e.raw};
    var ks = Object.keys(S0).sort(function(x, y){ return S0[y].at - S0[x].at; }).slice(0, 25), S1 = {}; ks.forEach(function(x){ S1[x] = S0[x]; });
    try { lsSet("rp-ext", JSON.stringify(S1)); } catch(er){}
  }).catch(function(){ e.st = "err"; setTimeout(function(){ if(EXT[key]===e) delete EXT[key]; }, 60000); })
  .then(function(){ ALTCACHE = {}; TRCACHE = {}; renderSheet(); renderCard(); scheduleOverlay(); });
  return e;
}
var EXTSTORE = null;
function extStore(){ if(!EXTSTORE){ try { EXTSTORE = JSON.parse(lsGet("rp-ext")||"{}") || {}; } catch(e){ EXTSTORE = {}; } } return EXTSTORE; }
// Antwort verkleinern (Gerätespeicher): je Abschnitt Verkehrsmittel, Linie, Halte mit Zeiten und ausgedünnter Streckenverlauf
function extSlim(its){
  var pl = function(p){ return {n:p.name || "", la:+(+p.lat).toFixed(6), lo:+(+p.lon).toFixed(6), t:Date.parse(p.departure || p.arrival || "") || 0, tz:p.tz || ""}; };
  return its.slice(0, 6).map(function(it){
    return {dur:it.duration, s:Date.parse(it.startTime), e:Date.parse(it.endTime), legs:(it.legs||[]).map(function(l){
      var g = l.legGeometry && l.legGeometry.points ? polyDec(l.legGeometry.points, l.legGeometry.precision || 6) : [], g2 = [];
      g.forEach(function(q, i){ if(!i || i===g.length-1 || dist({la:q[0], lo:q[1]}, {la:g2[g2.length-1][0], lo:g2[g2.length-1][1]}) > 25) g2.push([+q[0].toFixed(5), +q[1].toFixed(5)]); });
      var tr = l.mode!=="WALK" && l.mode!=="BIKE" && l.mode!=="CAR" && l.mode!=="RENTAL";
      return {m:l.mode, secs:l.duration || Math.round((Date.parse(l.endTime) - Date.parse(l.startTime))/1000), d:l.distance || 0,
        n:tr ? (l.routeShortName || l.displayName || l.routeLongName || l.tripShortName || EXTMODE[l.mode] || "") : "", c:l.routeColor || "", tc:l.routeTextColor || "", hd:l.headsign || "", ag:l.agencyName || "",
        f:pl(Object.assign({}, l.from, {departure:l.startTime})), to:pl(Object.assign({}, l.to, {arrival:l.endTime})),
        s:tr ? (l.intermediateStops||[]).map(function(p){ return [p.name || "", +(+p.lat).toFixed(5), +(+p.lon).toFixed(5)]; }) : [], g:g2};
    })};
  });
}
// in Etappen-Verbindungen der App umwandeln (wie transitCore), bis zu drei verschiedene
function extBuild(raw, a, b){
  var direct = dist(a, b), out = [], sig = {};
  (raw||[]).forEach(function(it){
    var legs = [], rides = 0, prevSt = null;
    it.legs.forEach(function(l, i){
      if(l.m==="WALK" || !l.n && !EXTMODE.hasOwnProperty(l.m)){
        var last = i===it.legs.length-1, st = last ? null : extStop(l.to.n || "Haltestelle", l.to.la, l.to.lo);
        if(prevSt && !last && l.d < 400) legs.push({t:"xfer", secs:l.secs, from:prevSt, to:st});
        else legs.push(last ? {t:"walk", secs:l.secs, d:l.d || dist(l.f, l.to), to:"Ziel"} : {t:"walk", secs:l.secs, d:l.d || dist(l.f, l.to), to:l.to.n, st:st});
        return;
      }
      var name = String(l.n).length > 16 ? String(l.n).slice(0, 15)+"…" : String(l.n);
      var c = /^[0-9a-f]{6}$/i.test(l.c) ? "#"+l.c : EXTCOL[l.m] || "#6E6E73", tc = /^[0-9a-f]{6}$/i.test(l.tc) ? "#"+l.tc : "#fff";
      var r = extLine(name, c, tc, l.m), f = extStop(l.f.n || "Halt", l.f.la, l.f.lo), t = extStop(l.to.n || "Halt", l.to.la, l.to.lo);
      var stops = [f].concat(l.s.map(function(p){ return extStop(p[0] || "Halt", p[1], p[2]); }), [t]);
      if(l.g.length > 1) EXTGEO[r+":"+stops.join(",")] = l.g.map(function(q){ return {la:q[0], lo:q[1]}; });
      legs.push({t:"ride", r:r, hd:l.hd || l.to.n, from:f, to:t, stops:stops, secs:l.secs, ext:1, ag:l.ag,
        dep:l.f.t ? tzSecs(l.f.t, l.f.tz) : null, arr:l.to.t ? tzSecs(l.to.t, l.to.tz || l.f.tz) : null});
      rides++; prevSt = t;
    });
    if(!rides) return;
    var g = legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return NET.r[l.r][0]+"@"+NET.s[l.from][0]; }).join("|");
    if(sig[g]) return; sig[g] = 1;
    out.push({walk:false, secs:it.dur || Math.round((it.e - it.s)/1000), d:direct, legs:legs, ext:1, arrAt:it.e});
  });
  // früheste Ankunft zuerst, dann kürzere Fahrzeit
  out.sort(function(x, y){ return (x.arrAt - y.arrAt) || (x.secs - y.secs); });
  return out.slice(0, 3);
}
// Platzhalter, solange gesucht wird bzw. wenn nichts gefunden wurde (kein Fußweg über viele Kilometer)
function extStub(e, a, b){ var d = dist(a, b); return {walk:true, secs:d/WALK, d:d, legs:[], load:e.st==="load", none:e.st==="ok", err:e.st==="err"}; }
// Verbindungen über Transitous, falls nötig: null = nicht zuständig (NYC-Netz), sonst Liste (ggf. mit Platzhalter)
function extAlts(a, b, k, xq){
  if(!extWanted(a, b)) return null;
  // Stadtpaket (Berlin, Paris, London): ohne Netz sofort, sonst wenn Transitous nichts liefert; mit Netz zuerst Transitous (echte Abfahrtszeiten)
  // (Paket erst rechnen, wenn es gebraucht wird: je Etappe drei Suchen im ganzen Netz – auf dem iPhone spürbar)
  if(!navigator.onLine){ var c0 = cpAlts(a, b, k); if(c0) return c0; }
  var e = extFor(a, b, k, xq);
  if(e.alts && e.alts.length) return e.alts;
  var cr = e.st!=="load" ? cpAlts(a, b, k) : null;
  if(cr) return cr;
  return [extStub(e, a, b)];
}
/* Linien, die dieselbe Ein- und Ausstiegsstation in gleicher Richtung bedienen (z. B. A und C) */
function parallelLines(l, mask){
  var S2 = schInit(), cnt = {}, dt = mask===4 ? 2 : mask===2 ? 1 : 0;
  (S2.by[l.from]||[]).forEach(function(e){
    var pt = S2.p[e[0]]; if(isBus(pt.r)!==isBus(l.r) || isFerry(pt.r)!==isFerry(l.r)) return;
    if(pt.st.indexOf(l.to, e[1]+1) < 0) return;
    // nur Linien, die hier tagsüber (7–22 Uhr) regelmäßig so fahren
    var o = pt.off[e[1]], n = 0; pt.days[dt].forEach(function(t0){ var t = t0+o; if(t >= 25200 && t <= 79200) n++; });
    cnt[pt.r] = (cnt[pt.r]||0) + n;
  });
  var names = {}, out = [l.r]; names[lineName(l.r)] = 1;
  Object.keys(cnt).map(Number).filter(function(r){ return cnt[r] >= 6; }).sort(function(x, y){ return cnt[y]-cnt[x]; }).forEach(function(r){ var nm = lineName(r); if(names[nm]) return; names[nm] = 1; out.push(r); });
  return out;
}
function hasFerry(r){ return !!(r && !r.walk && r.legs.some(function(l){ return l.t==="ride" && isFerry(l.r); })); }
/* Verbindungen mit Fähre (Verkehrsmittel „Fähre“ einer Etappe): null, solange die Fahrpläne laden, [] wenn keine Fähre sinnvoll ist */
function ferryAlts(a, b, k){
  if(!busReady){ loadBus(); return null; }
  var key = "ferry|"+[a.la,a.lo,b.la,b.lo,dayMask(k)].join(",");
  if(ALTCACHE[key]) return ALTCACHE[key];
  // Fähre nur, wenn sie nicht unsinnig länger dauert als U-Bahn & Bus (z. B. Umweg über eine andere Fährlinie)
  var base = transitCore(a, b, k, {force:true}), lim = base.secs*1.6 + 600;
  var r1 = transitCore(a, b, k, {pf:2, force:true}), out = [];
  if(hasFerry(r1) && r1.secs <= lim){
    out.push(r1);
    var ban = {}; r1.legs.forEach(function(l){ if(l.t==="ride" && isFerry(l.r)) ban[l.r] = 1; });
    var r2 = transitCore(a, b, k, {pf:2, force:true, ban:ban});
    var sig = function(r){ return r.legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return l.r+"@"+l.from+">"+l.to; }).join("|"); };
    if(hasFerry(r2) && sig(r2)!==sig(r1) && r2.secs < r1.secs + 1800 && r2.secs <= lim) out.push(r2);
    out.sort(function(x, y){ return x.secs - y.secs; });
  }
  return (ALTCACHE[key] = out);
}
/* bis zu drei sinnvolle Verbindungen: schnellste, andere Linien, weniger Umstiege */
var ALTCACHE = {};
function transitAlts(a, b, k, force, pref, xq){
  var X = extAlts(a, b, k, xq); if(X) return X;
  pref = pref || "";
  var key = [a.la,a.lo,b.la,b.lo,dayMask(k),force?1:0,pref].join(",");
  if(ALTCACHE[key]) return ALTCACHE[key];
  var fo2 = function(o){ if(force) o.force = true; if(pref) o.pref = pref; return o; };
  var best = transitCore(a, b, k, fo2({}));
  if(best.walk) return (ALTCACHE[key] = [best]);
  var used = {}; best.legs.forEach(function(l){ if(l.t==="ride") (l.alt||[l.r]).forEach(function(r){ used[r] = 1; }); });
  var cands = [best, transitCore(a, b, k, fo2({ban:used})), transitCore(a, b, k, fo2({xp:600}))];
  var fr = busReady ? transitCore(a, b, k, fo2({pf:1})) : null, hasF = hasFerry;
  if(hasF(fr) && !cands.some(hasF)) cands.push(fr);
  var sigs = {}, out = [];
  cands.forEach(function(r){
    if(!r || r.walk && r!==best) return;
    var sig = r.legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return (l.alt||[l.r]).slice().sort().join("/")+"@"+l.from+">"+l.to; }).join("|");
    if(sigs[sig] || r.secs > best.secs + (hasF(r) || pref ? 2400 : 900)) return;
    // unsinnig: umsteigen, obwohl eine Linie beide Fahrten abdeckt
    var rides = r.legs.filter(function(l){ return l.t==="ride"; });
    for(var q=1;q<rides.length;q++){ var A1 = rides[q-1].alt||[rides[q-1].r], B1 = rides[q].alt||[rides[q].r]; if(A1.some(function(x){ return B1.some(function(y){ return lineName(x)===lineName(y); }); })) return; }
    sigs[sig] = 1; out.push(r);
  });
  out.sort(function(x, y){ return x.secs - y.secs; });
  var top = out.slice(0, 3), fo = out.filter(hasF)[0];
  if(fo && top.indexOf(fo) < 0) top = out.slice(0, 2).concat([fo]); // Fähre als Option behalten
  return (ALTCACHE[key] = top);
}
/* Verbindungen einer Etappe. Mit Wegpunkten: die Route führt durch alle Wegpunkte (je Abschnitt eigene Verbindung) */
function legAlts(a, b, k){
  var lm = legGet("legMode", b), force = lm==="oepnv" || lm==="ferry", v = viaAhead(a, b, legVia(a, b)), pref = legPref(b), xq = legXq(a, b);
  // Fähre: Verbindungen mit Fähre, sonst (noch nicht geladen / keine sinnvoll) die üblichen Verbindungen
  var alts = function(S, E){ if(lm==="ferry"){ var f = ferryAlts(S, E, k); if(f && f.length) return f; } return transitAlts(S, E, k, force, pref, xq); };
  if(!v.length) return alts(a, b);
  var key = "via|"+[a.la,a.lo,b.la,b.lo,dayMask(k),lm==="ferry"?2:force?1:0,busReady?1:0,pref,xq?xq.tm+(xq.arr?"a":""):""].join(",")+"|"+v.map(function(q){ return q[0]+","+q[1]; }).join(";");
  if(ALTCACHE[key]) return ALTCACHE[key];
  // Die Route führt durch jeden Wegpunkt: je Abschnitt (Start → Wegpunkt 1 → … → Ziel) die passende Verbindung
  // mit dem gewählten Verkehrsmittel; so lassen sich auch U-Bahn, Bus und Fähre über Wegpunkte steuern.
  var pts = [a].concat(v.map(function(q){ return {la:q[0], lo:q[1]}; }), [b]), segs = [];
  for(var s0 = 0; s0 < pts.length - 1; s0++) segs.push(alts(pts[s0], pts[s0+1]));
  function build(pick){
    var legs = [], secs = 0, d = 0, any = false, ws = 0;
    segs.forEach(function(al, si){
      var r = al[Math.min(pick[si]||0, al.length-1)];
      r.legs.forEach(function(l){ var c = {}; for(var x in l) c[x] = l[x];
        if(c.t==="walk"){ c.vv = []; if(c.to==="Ziel" && si < segs.length - 1){ c.to = "Wegpunkt "+(si+1); c.wp = si + 1; c.pt = pts[si+1]; } }
        legs.push(c); });
      secs += r.secs; d += r.walk ? r.d : 0; if(!r.walk) any = true; ws += r.walk ? r.secs : (r.walkSecs || 0);
    });
    if(!any) return {walk:true, secs:secs, d:d, legs:[{t:"walk", secs:secs, d:d, to:"Ziel", vv:v}]};
    return {walk:false, secs:secs, d:dist(a, b), legs:legs, via:true};
  }
  var cands = [build([])];
  segs.forEach(function(al, si){ for(var q = 1; q < al.length && q < 3; q++){ var pk = []; pk[si] = q; cands.push(build(pk)); } });
  var sig = {}, out = [];
  cands.forEach(function(r){ var g = r.walk ? "walk" : r.legs.filter(function(l){ return l.t==="ride"; }).map(function(l){ return (l.alt||[l.r]).slice().sort().join("/")+"@"+l.from+">"+l.to; }).join("|"); if(sig[g]) return; sig[g] = 1; out.push(r); });
  out.sort(function(x, y){ return x.secs - y.secs; });
  return (ALTCACHE[key] = out.slice(0, 3));
}
// Zeitpunkt für die Fahrplan-Auskunft außerhalb NYC: Routenoption (Abfahrt/Ankunft) oder geplante Uhrzeit am Start
function legXq(a, b){
  var o = b && legOptOf(b); if(o && o.tm && (o.t==="dep" || o.t==="arr")) return {tm:o.tm, arr:o.t==="arr"};
  var tm = a && a.id && timeOf(a.id); return tm ? {tm:tm} : null;
}
function legRoute(a, b, k){
  var alts = legAlts(a, b, k), i = legGet("legAlt", b) || 0;
  return pickLines(alts[Math.min(i, alts.length-1)], b);
}
/* Gewählte Linie je Fahrt (z. B. nur die E statt A/C/E): gespeichert je Etappe nach Ein- und Ausstiegsstation */
function legLineKey(l){ return NET.s[l.from][0]+">"+NET.s[l.to][0]; }
function pickLines(r, b){
  var ch = legGet("legLine", b); if(!r || r.walk || !ch) return r;
  var used = false, legs = r.legs.map(function(l){
    if(l.t!=="ride" || !l.alt || l.alt.length < 2) return l;
    var nm = ch[legLineKey(l)], hit = nm ? l.alt.filter(function(x){ return lineName(x)===nm; })[0] : undefined; if(hit===undefined) return l;
    var c = {}; for(var k in l) c[k] = l[k]; c.lines0 = l.alt; c.r = hit; c.alt = [hit]; used = true; return c; });
  if(!used) return r;
  var o = {}; for(var y in r) o[y] = r[y]; o.legs = legs; return o;
}
/* ---------- Ganze Linie auf der Karte: von Endstation zu Endstation, mit allen Stationen ---------- */
var LINEV = null;
function fullLine(l, ri){
  var S2 = schInit(), c = [];
  (S2.by[l.from]||[]).forEach(function(e){ var p = S2.p[e[0]]; if(p.r!==ri || p.st.indexOf(l.to, e[1]+1) < 0) return;
    c.push({p:p, n:p.days[0].length + p.days[1].length + p.days[2].length}); });
  if(!c.length) return null;
  // längstes Fahrmuster, das regelmäßig fährt (seltene Sonderfahrten nicht)
  var mx = Math.max.apply(null, c.map(function(x){ return x.n; }));
  c = c.filter(function(x){ return x.n >= mx*0.2; }).sort(function(x, y){ return y.p.st.length - x.p.st.length || y.n - x.n; });
  return {r:ri, st:c[0].p.st, h:c[0].p.h};
}
function showLine(l, ri){
  var f = fullLine(l, ri);
  if(!f) f = {r:ri, st:l.stops, h:l.hd};
  LINEV = {r:ri, st:f.st, h:f.h || l.hd || "", from:l.from, to:l.to};
  renderLineBanner(); closeJpMore();
  if(!desktop.matches) setSheet("min");
  fitPoints(ridePath({r:ri, stops:f.st}), 1); scheduleOverlay();
}
function endLine(){ LINEV = null; var b = $("lineV"); if(b) b.remove(); scheduleOverlay(); }
function renderLineBanner(){
  var b = $("lineV"); if(!LINEV){ if(b) b.remove(); return; }
  if(!b){ b = document.createElement("div"); b.id = "lineV"; b.className = "banner"; b.setAttribute("role", "status"); document.body.appendChild(b); }
  var st = LINEV.st, n = st.length, fe = isFerry(LINEV.r), nm = function(si){ return NET.s[si][0].replace(/\s*\(Fähre\)$/, ""); };
  b.innerHTML = lineBul(LINEV.r)+"<span class=\"lv-t\"><b>"+esc(nm(st[0]))+" → "+esc(nm(st[n-1]))+"</b><small>"+(isExt(LINEV.r) ? "Fahrt" : "Ganze Linie")+" · "+n+(fe ? " Anleger" : isBus(LINEV.r) ? " Haltestellen" : " Stationen")+"</small></span><button type=\"button\" data-act=\"lineVclose\" aria-label=\"Ganze Linie ausblenden\">×</button>";
}
function lineVSvg(){
  if(!LINEV) return "";
  var c = NET.r[LINEV.r][1], st = LINEV.st, P = ridePath({r:LINEV.r, stops:st}), i0 = st.indexOf(LINEV.from), i1 = st.indexOf(LINEV.to, i0 + 1);
  var d = function(ps){ return ps.map(function(q, j){ var z = pt(q); return (j?"L":"M")+f1(z[0])+" "+f1(z[1]); }).join(""); };
  var o = "<g class=\"lv\"><path d=\""+d(P)+"\" stroke=\"var(--land)\" stroke-width=\"10\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".9\"/>"+
          "<path d=\""+d(P)+"\" stroke=\""+c+"\" stroke-width=\"5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\" opacity=\".55\"/>";
  if(i0 > -1 && i1 > i0) o += "<path d=\""+d(ridePath({r:LINEV.r, stops:st.slice(i0, i1 + 1)}))+"\" stroke=\""+c+"\" stroke-width=\"7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\"/>";
  var lbl = st.length <= 14 || V.m < 1.2;
  st.forEach(function(si, k){
    var z = pt(stLL(si)), key = k===0 || k===st.length-1 || k===i0 || k===i1, nm = NET.s[si][0].replace(/\s*\(Fähre\)$/, "");
    if(!onScreen(z, 40)) return;
    o += "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\""+(key ? 6.5 : 4)+"\" fill=\"#fff\" stroke=\""+c+"\" stroke-width=\""+(key ? 3.5 : 2.5)+"\"/>";
    if(key || lbl) o += "<text class=\"lvl"+(key ? " k" : "")+"\" x=\""+f1(z[0] + 10)+"\" y=\""+f1(z[1] + 4)+"\">"+esc(nm)+"</text>";
  });
  return o+"</g>";
}
/* Menü an den Linien einer Fahrt: ganze Linie zeigen, ggf. Linie wählen */
function openLineMenu(li, rix, btn){
  var lp = dayLegs(cur)[li]; if(!lp) return; var r = legRoute(lp[0], lp[1], cur), l = r && r.legs[rix]; if(!l || l.t!=="ride") return;
  var rs = l.alt || [l.r], h = "<div class=\"vp-h\">"+esc(NET.s[l.from][0])+" → "+esc(NET.s[l.to][0])+"</div>";
  rs.forEach(function(x){ h += "<button type=\"button\" role=\"menuitem\" data-act=\"lineVshow\" data-leg=\""+li+"\" data-ri=\""+rix+"\" data-r=\""+x+"\"><span class=\"ln-buls\">"+lineBul(x)+"</span><span class=\"cm-t\">"+(isExt(x) ? "<b>Fahrt "+esc(lineName(x))+" zeigen</b><small>vom Einstieg bis zum Ausstieg auf der Karte</small>" : "<b>Ganze Linie "+esc(isFerry(x) ? (FERRYNAME[lineName(x)] || lineName(x)) : lineName(x))+" zeigen</b><small>von Endstation zu Endstation auf der Karte</small>")+"</span></button>"; });
  if((l.lines0 || rs).length > 1) h += "<button type=\"button\" role=\"menuitem\" data-act=\"lnpick\" data-leg=\""+li+"\"><span class=\"ln-buls\">"+(l.lines0 || rs).map(lineBul).join("")+"</span><span class=\"cm-t\"><b>"+(l.lines0 ? "Linie ändern" : "Linie wählen")+"</b><small>bestimmte Linie für diese Fahrt festlegen</small></span></button>";
  jpPopover("lm"+li+"_"+rix, btn, h, "linemenu");
}
function legHasChoice(r){ return !!(r && !r.walk && r.legs.some(function(l){ return l.t==="ride" && (l.lines0 || l.alt || []).length > 1; })); }
/* Auswahl der Linie: je Fahrt mit mehreren möglichen Linien, mit der nächsten Abfahrt je Linie */
function openLinePick(li, btn){
  var lp = dayLegs(cur)[li]; if(!lp) return; var a = lp[0], b = lp[1], r = legRoute(a, b, cur); if(!legHasChoice(r)) return;
  var ch = legGet("legLine", b) || {}, ctx = legCtx(a, b, r), now = nyNow(), t = ctx.base!=null ? ctx.base : (cur===now.key ? now.secs : null), h = "<div class=\"vp-h\">Linie wählen</div>";
  r.legs.forEach(function(l){
    if(l.t!=="ride"){ if(t!=null) t += l.secs||0; return; }
    var all = l.lines0 || l.alt || [l.r], key = legLineKey(l);
    if(all.length > 1){
      var cho = ch[key] || "";
      h += "<div class=\"ln-h\">"+esc(NET.s[l.from][0])+" → "+esc(NET.s[l.to][0])+"</div>";
      h += "<button type=\"button\" role=\"menuitemradio\" data-act=\"lnset\" data-leg=\""+li+"\" data-k=\""+esc(key)+"\" data-v=\"\" aria-checked=\""+!cho+"\"><span class=\"ln-buls\">"+all.map(lineBul).join("")+"</span><span class=\"cm-t\"><b>Jede dieser Linien</b><small>die nächste, die kommt</small></span>"+(!cho ? "<b class=\"ck\">✓</b>" : "")+"</button>";
      all.forEach(function(x){ var nm = lineName(x), on = cho===nm, d = t!=null ? departures(l.from, cur, t, 1, [x], l.to) : [];
        h += "<button type=\"button\" role=\"menuitemradio\" data-act=\"lnset\" data-leg=\""+li+"\" data-k=\""+esc(key)+"\" data-v=\""+esc(nm)+"\" aria-checked=\""+on+"\"><span class=\"ln-buls\">"+lineBul(x)+"</span><span class=\"cm-t\"><b>Nur "+esc(nm)+"</b><small>"+(d.length ? "nächste Abfahrt "+hhmm(d[0].t) : t!=null ? "keine Abfahrt mehr" : "Richtung "+esc(l.hd||""))+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; });
    }
    if(t!=null){ var dd = departures(l.from, cur, t, 1, l.alt || [l.r], l.to); t = (dd.length ? dd[0].t : t) + l.secs; }
  });
  jpPopover("ln"+li, btn, h, "linepick");
}
function mins(s){ return Math.max(1, Math.round(s/60)); }
function gmapsTransit(a, b){ return "https://www.google.com/maps/dir/?api=1&origin="+a.la+","+a.lo+"&destination="+b.la+","+b.lo+"&travelmode=transit"; }
function transitSummary(r, short){
  if(r.load) return "<span class=\"tw\">ÖPNV-Verbindung wird gesucht …</span>";
  if(r.none || r.err) return "<span class=\"tw\">"+(r.err ? "Fahrplan-Auskunft nicht erreichbar" : "Keine ÖPNV-Verbindung gefunden")+"</span> · "+fmtDist(r.d);
  if(r.walk) return "<span class=\"tw\">Zu Fuß</span> "+mins(r.secs)+" Min. · "+fmtDist(r.d);
  var rides = r.legs.filter(function(l){ return l.t==="ride"; });
  return rides.map(function(l){ return (l.alt||[l.r]).map(lineBul).join("<span class=\"or\">/</span>"); }).join("<span class=\"arr\">›</span>")+" <b>"+mins(r.secs)+" Min.</b>"+(rides.length>1 && !short?" · "+(rides.length-1)+"× umsteigen":"")+(r.walkSecs && !short ? " · zu Fuß "+mins(r.walkSecs)+" Min." : "");
}
/* ---------- Fahrplan (MTA GTFS, Stand Okt. 2026): planmäßige Abfahrten je Station ---------- */
var SCHED = null; // Fahrplan U-Bahn (nyc-sched.json, ~300 KB) kommt mit den Busdaten bei Bedarf (loadBus)
var SCH = null;
function schInit(){
  if(SCH) return SCH;
  if(!SCHED){ nycNeed(); return {p:[], by:{}}; } // Fahrplan lädt noch: vorerst ohne Abfahrten/Parallellinien, nach dem Laden wird neu gezeichnet
  var P2 = SCHED.p.map(function(q){
    var st = [], x = 0; q[2].forEach(function(d){ x += d; st.push(x); });
    var off = [0], o = 0; q[3].forEach(function(d){ o += d; off.push(o*30); });
    var days = [4,5,6].map(function(k){ var a = [], t = 0; q[k].forEach(function(d){ t += d; a.push(t*30); }); return a; });
    return {r:q[0], h:SCHED.h[q[1]], st:st, off:off, days:days};
  });
  if(BUSSCHED){ var B2 = BUSSCHED; B2.g.forEach(function(g){
    var st = [], x = 0; g[2].forEach(function(d){ x += d; st.push(x + B2.base); });
    g[3].forEach(function(cl){
      var off = [0], o = 0; cl[0].forEach(function(d){ o += d; off.push(o*30); });
      var days = [1,2,3].map(function(k){ var a = [], t = 0; cl[k].forEach(function(d){ t += d; a.push(t*30); }); return a; });
      P2.push({r:g[0]+B2.rbase, h:NET.h[g[1]+B2.hbase], st:st, off:off, days:days});
    });
  }); }
  var by = {};
  P2.forEach(function(pt, pi){ pt.st.forEach(function(si, pos){ if(pos < pt.st.length-1) (by[si] = by[si] || []).push([pi, pos]); }); });
  SCH = {p:P2, by:by}; return SCH;
}
function nyNow(){
  try {
    var f = new Intl.DateTimeFormat("en-CA", {timeZone:"America/New_York", year:"numeric", month:"2-digit", day:"2-digit", hour:"2-digit", minute:"2-digit", second:"2-digit", hour12:false}).formatToParts(new Date()), o = {};
    f.forEach(function(x){ o[x.type] = x.value; });
    return {key:o.year+"-"+o.month+"-"+o.day, secs:(+o.hour%24)*3600 + (+o.minute)*60 + (+o.second)};
  } catch(e){ var n = new Date(); return {key:todayKey(), secs:n.getHours()*3600+n.getMinutes()*60+n.getSeconds()}; }
}
function dayType(key){ var d = new Date(key+"T12:00:00").getDay(); return d===0 ? 2 : d===6 ? 1 : 0; }
function prevKey(key){ var d = new Date(key+"T12:00:00"); d.setDate(d.getDate()-1); return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0"); }
/* Abfahrten an Station si ab Sekunde 'from' des Tages 'key'; optional nur Linie r und Richtung über Folgestation nx */
function departures(si, key, from, n, r, nx){
  var S2 = schInit(), out = [], dt = dayType(key), dtp = dayType(prevKey(key));
  (S2.by[si]||[]).forEach(function(e){
    var pt = S2.p[e[0]], pos = e[1];
    if(r!=null && (Array.isArray(r) ? r.indexOf(pt.r)<0 : pt.r!==r)) return;
    if(nx!=null && pt.st.indexOf(nx, pos+1)<0) return;
    var o = pt.off[pos];
    pt.days[dt].forEach(function(t0){ var t = t0+o; if(t >= from) out.push({t:t, r:pt.r, h:pt.h}); });
    pt.days[dtp].forEach(function(t0){ var t = t0+o-86400; if(t >= from) out.push({t:t, r:pt.r, h:pt.h}); });
  });
  out.sort(function(a, b){ return a.t - b.t; });
  var seen = {}, res = [];
  for(var i=0;i<out.length && res.length<n;i++){ var k = out[i].r+"|"+out[i].h+"|"+out[i].t; if(seen[k]) continue; seen[k] = 1; res.push(out[i]); }
  return res;
}
function hhmm(t){ t = ((t % 86400) + 86400) % 86400; return String(Math.floor(t/3600)).padStart(2,"0")+":"+String(Math.floor(t/60)%60).padStart(2,"0"); }
function headway(si, key, r, nx){
  var d = departures(si, key, 10*3600, 40, r, nx).filter(function(x){ return x.t < 16*3600; });
  if(d.length < 2) return null;
  return Math.round((d[d.length-1].t - d[0].t) / (d.length-1) / 60);
}
/* Text für eine Fahrt im Plan: nächste Abfahrten (heute) oder Takt */
function rideTimes(l, ctx){
  if(l.ext) return l.dep!=null ? "<div class=\"deps\"><span class=\"dl\">Abfahrt:</span> <b>"+hhmm(l.dep)+"</b></div>" : l.tk ? "<div class=\"deps\"><span class=\"dl\">Takt:</span> <b>alle "+Math.max(1, Math.round(l.tk/60))+" Min.</b></div>" : "";
  var nx = l.to!=null ? l.to : l.stops[l.stops.length-1], key = ctx && ctx.day || nyNow().key, now = nyNow(), rs = l.alt || [l.r], multi = rs.length > 1;
  var base = ctx && ctx.base!=null ? ctx.base : (key===now.key ? now.secs + (ctx && ctx.walk || 0) : null);
  if(base!=null){
    var d = departures(l.from, key, base, 3, rs, nx);
    if(d.length) return "<div class=\"deps\"><span class=\"dl\">Abfahrt"+(ctx && ctx.base!=null ? " ab "+hhmm(base) : "")+":</span> "+d.map(function(x, i){ var m = key===now.key && ctx && ctx.base==null ? Math.max(0, Math.round((x.t-now.secs)/60)) : null; return "<b>"+hhmm(x.t)+"</b>"+(multi ? " "+lineBul(x.r) : "")+(m!=null && i===0 ? " <small>(in "+m+" Min.)</small>" : ""); }).join(" · ")+"</div>";
    return "<div class=\"deps\">Laut Fahrplan heute keine weitere Abfahrt.</div>";
  }
  var hw = headway(l.from, key, rs, nx);
  return hw ? "<div class=\"deps\">fährt etwa alle <b>"+hw+" Min.</b></div>" : "";
}
/* Kartenkarte: nächste Abfahrten an der nächsten Station, je Linie und Richtung */
function stationDeps(sis){
  var now = nyNow(), d = [], groups = {}, order = [];
  var taken = {};
  sis.forEach(function(si){ // nur die nächstgelegene Haltestelle je Linie und Richtung
    var mine = departures(si, now.key, now.secs, 80).filter(function(x){ var k = x.r+"|"+x.h; if(taken[k] && taken[k]!==si) return false; taken[k] = si; return true; });
    d = d.concat(mine);
  });
  d.sort(function(a, b){ return a.t - b.t; });
  d.forEach(function(x){ var k = x.r+"|"+x.h; if(!groups[k]){ groups[k] = []; order.push(k); } if(groups[k].length < 3) groups[k].push(x.t); });
  if(!order.length) return "";
  order.sort(function(a, b){ var ra = NET.r[+a.split("|")[0]][0], rb = NET.r[+b.split("|")[0]][0]; return ra < rb ? -1 : ra > rb ? 1 : a < b ? -1 : 1; });
  return "<div class=\"sdeps\">"+order.slice(0, 10).map(function(k){ var r = +k.split("|")[0], h = k.split("|").slice(1).join("|"), ts = groups[k];
    var m = Math.max(0, Math.round((ts[0]-now.secs)/60));
    return "<div class=\"sd\">"+lineBul(r)+"<span class=\"sh\">→ "+esc(h)+"</span><span class=\"st\"><b>"+(m===0?"jetzt":m+" Min.")+"</b> · "+ts.map(hhmm).join(", ")+"</span></div>"; }).join("")+
    "<p class=\"note\">Planmäßige Zeiten (MTA-Fahrplan), keine Live-Daten.</p></div>";
}
/* Wegbeschreibung als Zeitachse wie in Apple Karten: Uhrzeit · Linie · Schritt */
function transitSteps(r, a, b, ctx){
  var WI = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><circle cx=\"11\" cy=\"3.6\" r=\"1.6\"/><path d=\"M9.5 7.5l-2 4.5 2.5 2 1 4.5M9.5 7.5l3 1.5 1.5 3M8 12l-2.5 5.5\"/></svg>";
  var now = nyNow(), day = (ctx && ctx.day) || cur, t = ctx && ctx.base!=null ? ctx.base : (day===now.key ? now.secs : null);
  var T0 = function(x){ return x==null ? "" : hhmm(x); };
  var nm = function(p){ return p && p.n ? p.n : (p && p.id==="me" ? "Mein Standort" : "Start"); };
  // Knopf je Teilschritt: Navigation bis zum Ende dieses Schritts (Station, Wegpunkt, Ziel) starten
  var go = function(q, n, m, pid){ if(!q || !hasLoc(q) || isRO()) return ""; var how = m==="walk" ? "zu Fuß" : m==="ferry" ? "mit der Fähre" : "mit U-Bahn & Bus";
    return "<button type=\"button\" class=\"rt-go\" data-act=\"rtgo\" data-la=\""+(+q.la).toFixed(6)+"\" data-lo=\""+(+q.lo).toFixed(6)+"\" data-n=\""+esc(n)+"\" data-m=\""+m+"\""+(pid ? " data-pid=\""+esc(pid)+"\"" : "")+" aria-label=\"Route "+how+" zu „"+esc(n)+"“ starten\" title=\"Route "+how+" starten\">"+ic("route")+"</button>"; };
  var h = "<ol class=\"rt\">";
  h += "<li class=\"rt-pt end\"><span class=\"rt-t\">"+T0(t)+"</span><span class=\"rt-d\"></span><span class=\"rt-x\"><b>"+esc(nm(a))+"</b></span></li>";
  r.legs.forEach(function(l, lix){
    if(l.t==="walk" || l.t==="xfer"){
      var lbl = l.t==="xfer" ? "Umsteigen" : "Gehen";
      var wq = l.t==="xfer" ? stLL(l.to) : l.pt ? l.pt : l.to==="Ziel" ? b : l.st!=null ? stLL(l.st) : null;
      var wn = l.t==="xfer" ? NET.s[l.to][0] : l.wp ? "Wegpunkt "+l.wp : l.to==="Ziel" ? nm(b) : l.st!=null ? NET.s[l.st][0] : "";
      h += "<li class=\"rt-walk\"><span class=\"rt-t\"></span><span class=\"rt-d\"></span><span class=\"rt-x\"><span class=\"rt-ic\">"+WI+"</span>"+lbl+" · "+mins(l.secs)+" Min."+(l.d ? "<small>"+fmtDist(l.d)+"</small>" : "")+"</span>"+go(wq, wn, "walk", l.to==="Ziel" && !l.wp && b && b.id && P(b.id) ? b.id : "")+"</li>";
      if(t!=null) t += l.secs||0;
      if(l.wp) h += "<li class=\"rt-pt rt-wp\"><span class=\"rt-t\">"+T0(t)+"</span><span class=\"rt-d\"></span><span class=\"rt-x\"><b>Wegpunkt "+l.wp+"</b></span></li>";
    } else if(l.t==="ride"){
      var rs = l.alt||[l.r], n = l.stops.length-1, mid = l.stops.slice(1,-1).map(function(s2){ return NET.s[s2][0]; });
      var dep = null; if(l.ext) dep = l.dep; else if(t!=null){ var dd = departures(l.from, day, t, 1, rs, l.to); if(dd.length) dep = dd[0].t; }
      var arr = l.ext && l.arr!=null ? l.arr : dep!=null ? dep + l.secs : (t!=null ? t + l.secs : null);
      var kind = l.ext ? extKind(l.r) : isFerry(l.r) ? "Fähre" : isBus(l.r) ? "Bus" : "";
      var nLbl = n+(isFerry(l.r) ? " Anleger" : isBus(l.r) ? (n===1?" Haltestelle":" Haltestellen") : (n===1?" Station":" Stationen"));
      h += "<li class=\"rt-pt\" style=\"--lc:"+NET.r[l.r][1]+"\"><span class=\"rt-t\">"+T0(dep!=null ? dep : t)+"</span><span class=\"rt-d\"></span><span class=\"rt-x\"><b>"+esc(NET.s[l.from][0])+"</b><small>einsteigen</small></span></li>";
      h += "<li class=\"rt-ride\" style=\"--lc:"+NET.r[l.r][1]+"\"><span class=\"rt-t\"></span><span class=\"rt-d\"></span><span class=\"rt-x\">"+(ctx && ctx.li!=null ? "<button type=\"button\" class=\"rt-lines rt-lpick\" data-act=\"lnmenu\" data-leg=\""+ctx.li+"\" data-ri=\""+lix+"\" aria-haspopup=\"menu\" aria-label=\"Linie: ganze Strecke zeigen"+((l.lines0 || rs).length > 1 ? " oder Linie wählen" : "")+"\">"+rs.map(lineBul).join("")+"<span class=\"rt-lw\">"+((l.lines0 || rs).length > 1 ? (l.lines0 ? "Linie ändern" : "Linie wählen") : l.ext ? "Strecke" : "Ganze Linie")+"</span></button>" : "<span class=\"rt-lines\">"+rs.map(lineBul).join("")+"</span>")+
           "<span class=\"rt-dir\">"+(kind ? kind+" " : "")+"Richtung "+esc(l.hd)+"</span>"+
           (mid.length ? "<details class=\"rt-mid\"><summary>"+nLbl+" · "+mins(l.secs)+" Min.</summary><span>"+mid.map(esc).join("<br>")+"</span></details>" : "<small>"+nLbl+" · "+mins(l.secs)+" Min.</small>")+"</span>"+go(stLL(l.to), NET.s[l.to][0], isFerry(l.r) ? "ferry" : "oepnv")+"</li>";
      h += "<li class=\"rt-pt\" style=\"--lc:"+NET.r[l.r][1]+"\"><span class=\"rt-t\">"+T0(arr)+"</span><span class=\"rt-d\"></span><span class=\"rt-x\"><b>"+esc(NET.s[l.to][0])+"</b><small>aussteigen</small></span></li>";
      if(t!=null) t = arr;
    }
  });
  h += "<li class=\"rt-pt end\"><span class=\"rt-t\">"+T0(t)+"</span><span class=\"rt-d\"></span><span class=\"rt-x\"><b>"+esc(nm(b))+"</b></span></li>";
  h += "</ol><p class=\"rt-note\">"+(r.cp ? "Fahrplan: "+esc((cpGet(r.cp).rail||{meta:{}}).meta.src || "")+" (mittlere Fahrzeiten und Takte, ohne Netz)" : r.ext ? "Fahrplan: <a href=\"https://transitous.org/sources/\" target=\"_blank\" rel=\"noopener\">Transitous</a>" : "Planmäßige MTA-Zeiten")+" · <a href=\""+gmapsTransit(a,b)+"\" target=\"_blank\" rel=\"noopener\">Live in Google Maps</a></p>";
  return h;
}
// Nächste und übernächste Abfahrt der ersten Fahrt einer Etappe (heute ab jetzt, sonst ab eingetragener Uhrzeit)
function legDeps(r, a, b){
  if(!r || r.walk) return "";
  var ctx = legCtx(a, b, r), now = nyNow(), w = 0, first = null;
  r.legs.forEach(function(l){ if(first) return; if(l.t==="ride") first = l; else w += l.secs||0; });
  if(!first) return "";
  var base = ctx.base!=null ? ctx.base + w : (cur===now.key ? now.secs + w : null);
  if(first.ext){ if(first.dep==null) return ""; var me2 = cur===now.key && ctx.base==null ? Math.round((first.dep - now.secs)/60) : null;
    return "<span class=\"ndep\" title=\"Abfahrt an "+esc(NET.s[first.from][0])+" (Fahrplan)\"><b>"+hhmm(first.dep)+"</b>"+(me2!=null && me2 >= 0 ? "<small>in "+me2+" Min.</small>" : "")+"</span>"; }
  if(base==null) return "";
  var d = departures(first.from, cur, base, 2, first.alt || [first.r], first.to);
  if(!d.length) return "<span class=\"ndep\">keine Abfahrt mehr</span>";
  var m = ctx.base==null ? Math.max(0, Math.round((d[0].t - now.secs)/60)) : null;
  return "<span class=\"ndep\" title=\"Abfahrt an "+esc(NET.s[first.from][0])+" (planmäßig)"+(d[1] ? ", danach "+hhmm(d[1].t) : "")+"\"><b>"+hhmm(d[0].t)+"</b>"+
    (m!=null ? "<small>in "+m+" Min.</small>" : d[1] ? "<i>dann "+hhmm(d[1].t)+"</i>" : "")+"</span>";
}
function legCtx(a, b, r){
  var now = nyNow(), o = b && legOptOf(b);
  if(o && o.tm && (o.t==="dep" || o.t==="arr")){
    var q = o.tm.split(":"), t = (+q[0])*3600 + (+q[1])*60;
    if(o.t==="dep") return {day:cur, base:t};
    return {day:cur, base:r && !r.walk ? arrBase(r, t) : t - (r ? r.secs : 0), arr:t};
  }
  if(cur===now.key) return {day:cur};
  var tm = a && a.id && timeOf(a.id); if(tm){ var q = tm.split(":"); return {day:cur, base:(+q[0])*3600+(+q[1])*60}; }
  return {day:cur};
}
/* Späteste Abfahrt der ersten Fahrt, mit der man bis tArr ankommt (Fahrplan der ersten Fahrt, Rest geschätzt) */
function arrBase(r, tArr){
  var w = 0, first = null; r.legs.forEach(function(l){ if(first) return; if(l.t==="ride") first = l; else w += l.secs||0; });
  if(!first) return tArr - r.secs;
  var tail = r.secs - w - waitOf(first.r), ok = null;
  departures(first.from, cur, tArr - r.secs - 1800, 14, first.alt || [first.r], first.to).forEach(function(x){ if(x.t + tail <= tArr) ok = x.t; });
  return ok!=null ? ok - w : tArr - r.secs;
}
/* ---------- Routenoptionen je Etappe (wie Apple Karten): Zeit und bevorzugte Verkehrsmittel ---------- */
var LOICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\"><path d=\"M3 6h8M15 6h2M3 14h2M9 14h8\"/><circle cx=\"13\" cy=\"6\" r=\"2\"/><circle cx=\"7\" cy=\"14\" r=\"2\"/></svg>";
var LMBUS = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><rect x=\"4\" y=\"3\" width=\"16\" height=\"15\" rx=\"3\"/><path d=\"M4 11h16M7 18v2.5M17 18v2.5\"/><circle cx=\"8\" cy=\"14.5\" r=\".6\" fill=\"currentColor\"/><circle cx=\"16\" cy=\"14.5\" r=\".6\" fill=\"currentColor\"/></svg>";
var LOKINDS = [["bus", "Bus"], ["sub", "U-Bahn"], ["ferry", "Fähre"]];
function legOptOf(b){ var o = legGet("legOpt", b); return o && typeof o==="object" ? o : {}; }
function legPref(b){ var o = legOptOf(b); return o.p && o.p.length ? o.p.slice().sort().join(",") : ""; }
function loptSum(o, m){
  if(m==="car"){ var av = o.av==="toll" ? "Mautstraßen meiden" : o.av==="motorway" ? "Autobahnen meiden" : "Schnellster Weg"; return "Optionen: "+av; }
  var t = o.t==="dep" && o.tm ? "Abfahrt "+o.tm : o.t==="arr" && o.tm ? "Ankunft bis "+o.tm : (cur===nyNow().key ? "Abfahrt jetzt" : "Abfahrt wie geplant");
  var p = (o.p||[]).map(function(k){ return (LOKINDS.filter(function(x){ return x[0]===k; })[0]||[,k])[1]; });
  return "Optionen: "+t+(p.length ? " · "+p.join(", ")+" bevorzugt" : "");
}
var LOPT = null;
function openLopt(li){
  var lp = dayLegs(cur)[li]; if(!lp) return; var o = legOptOf(lp[1]);
  LOPT = {li:li, m:legMode(lp[0], lp[1])==="car" ? "car" : "oepnv", av:carAvoid(lp[1]), t:o.t || "now", tm:o.tm || "", p:(o.p||[]).slice()};
  renderLopt();
}
function loptDefTime(){
  var lp = dayLegs(cur)[LOPT.li], tm = lp && lp[0] && lp[0].id && timeOf(lp[0].id); if(tm) return tm;
  var n = nyNow(), t = Math.ceil((n.secs + 300)/300)*300; return hhmm(t);
}
function renderLopt(){
  if(!LOPT) return; var lp = dayLegs(cur)[LOPT.li]; if(!lp){ closeCatPop(); return; }
  if(LOPT.m==="car") return renderLoptCar(lp);
  var today = cur===nyNow().key;
  var seg = [["now", today ? "Abfahrt jetzt" : "Wie geplant"], ["dep", "Abfahrt"], ["arr", "Ankunft"]].map(function(x){ return "<button type=\"button\" role=\"radio\" data-act=\"loptt\" data-v=\""+x[0]+"\" aria-checked=\""+(LOPT.t===x[0])+"\">"+x[1]+"</button>"; }).join("");
  var icons = {bus:LMBUS, sub:LMSUB, ferry:LMFERRY};
  var h = "<div class=\"pop-card lopt\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Routenoptionen\">"+
    "<div class=\"lo-head\"><button type=\"button\" class=\"lo-rb\" data-act=\"loptclose\" aria-label=\"Abbrechen\">×</button><h4>Optionen</h4><button type=\"button\" class=\"lo-rb lo-ok\" data-act=\"loptsave\" aria-label=\"Übernehmen\">✓</button></div>"+
    "<p class=\"lo-leg\">"+esc(lp[0].n || "Start")+" → "+esc(lp[1].n || "Ziel")+"</p>"+
    "<div class=\"lo-lbl\">Zeit</div><div class=\"lo-seg\" role=\"radiogroup\" aria-label=\"Zeit\">"+seg+"</div>"+
    (LOPT.t!=="now" ? "<label class=\"lo-time\"><span>"+(LOPT.t==="dep" ? "Abfahrt um" : "Ankunft bis")+"</span><input type=\"time\" id=\"loTm\" value=\""+esc(LOPT.tm || loptDefTime())+"\"></label>" : "")+
    "<div class=\"lo-lbl\">Bevorzugen</div><div class=\"lo-list\">"+LOKINDS.map(function(k){ var on = LOPT.p.indexOf(k[0]) > -1;
      return "<button type=\"button\" role=\"switch\" data-act=\"loptp\" data-v=\""+k[0]+"\" aria-checked=\""+on+"\"><span class=\"lo-ic\">"+icons[k[0]]+"</span><span class=\"lo-n\">"+k[1]+"</span><span class=\"sw2\" aria-hidden=\"true\"></span></button>"; }).join("")+"</div>"+
    "<p class=\"lo-note\">Gilt für U-Bahn & Bus auf dieser Etappe. Ohne Auswahl wird die schnellste Verbindung gesucht.</p>"+
    "<button type=\"button\" class=\"lo-reset\" data-act=\"loptreset\">Zurücksetzen</button></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function renderLoptCar(lp){
  var h = "<div class=\"pop-card lopt\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Routenoptionen\">"+
    "<div class=\"lo-head\"><button type=\"button\" class=\"lo-rb\" data-act=\"loptclose\" aria-label=\"Abbrechen\">×</button><h4>Optionen</h4><button type=\"button\" class=\"lo-rb lo-ok\" data-act=\"loptsave\" aria-label=\"Übernehmen\">✓</button></div>"+
    "<p class=\"lo-leg\">"+esc(lp[0].n || "Start")+" → "+esc(lp[1].n || "Ziel")+"</p>"+
    "<div class=\"lo-lbl\">Meiden</div><div class=\"lo-seg\" role=\"radiogroup\" aria-label=\"Meiden\">"+CARAV.map(function(x){ return "<button type=\"button\" role=\"radio\" data-act=\"loptav\" data-v=\""+x[0]+"\" aria-checked=\""+(LOPT.av===x[0])+"\">"+x[1]+"</button>"; }).join("")+"</div>"+
    "<p class=\"lo-note\">Gilt für das Auto auf dieser Etappe. Der Routendienst kann Mautstraßen oder Autobahnen meiden, nicht beides zugleich.</p>"+
    "<button type=\"button\" class=\"lo-reset\" data-act=\"loptreset\">Zurücksetzen</button></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function loptKeepTime(){ var i = $("loTm"); if(i && LOPT) LOPT.tm = i.value; }
function loptSave(){
  loptKeepTime(); var lp = dayLegs(cur)[LOPT.li]; if(!lp){ closeCatPop(); LOPT = null; return; }
  // die Optionen der anderen Routenart bleiben erhalten
  var o = Object.assign({}, legOptOf(lp[1]));
  if(LOPT.m==="car"){ delete o.av; if(LOPT.av) o.av = LOPT.av; }
  else { delete o.t; delete o.tm; delete o.p; if(LOPT.t!=="now" && LOPT.tm){ o.t = LOPT.t; o.tm = LOPT.tm; } if(LOPT.p.length) o.p = LOPT.p.slice(); }
  legSet("legOpt", lp[1], Object.keys(o).length ? o : null);
  if(o.p && legMode(lp[0], lp[1])==="walk") setLegMode(lp[0], lp[1], "oepnv");
  legSet("legAlt", lp[1], null);
  ALTCACHE = {}; LOPT = null; closeCatPop(); renderSheet(); scheduleOverlay();
}
/* ---------- Tickets (Vorbereitung): Fahrkarten je Etappe, Eintritt/Events je Ort hinterlegen; Buchen in der App folgt ----------
   T().tickets[id] = {on:"l:<Tag>|><Ziel>" oder "p:<Ort>", k:"transit"|"event", n, prov, d, tm, code, url, price, note, st:"plan"|"ok", at}
   Tickets enthalten Buchungsnummern: nur für Mitreisende (privater Teil der Reise, pubOf entfernt sie) */
var TKST = [["plan", "Geplant"], ["ok", "Gebucht"]];
function tkAll(){ var o = T().tickets; return o && typeof o==="object" ? o : {}; }
function tkOn(on){ var A = tkAll();
  return Object.keys(A).filter(function(id){ return A[id] && A[id].on===on; }).map(function(id){ return Object.assign({}, A[id], {id:id}); })
    .sort(function(a, b){ return ((a.d||"9")+(a.tm||"")).localeCompare((b.d||"9")+(b.tm||"")) || (a.at||0) - (b.at||0); }); }
function tkLegOn(b){ return "l:"+viaKey(b); }
function tkPlaceOn(pid){ return "p:"+rootOf(pid); }
function tkUrl(u){ u = String(u||"").trim(); if(!u) return ""; if(!/^https?:\/\//i.test(u)) u = "https://"+u.replace(/^\/+/, ""); return /^https?:\/\/[^\s\/]+\.[^\s]+$/i.test(u) ? u.slice(0, 500) : ""; }
// Anbieter-Links nur, wo es sie wirklich gibt (New York); keine Anbieter-Schnittstellen, nur Weiterleitung
function tkBook(k, m){
  if(k==="transit" && DEST && m==="bike"){ var sy = CB.sys[0]; return sy && sy.web ? [[sy.n, "Ausleihe über die App oder Website des Anbieters", sy.web]] : []; }
  if(k!=="transit" || DEST) return [];
  if(m==="ferry") return [["NYC Ferry", "Tickets in der NYC-Ferry-App oder am Automaten am Anleger", "https://www.ferry.nyc/"]];
  if(m==="bike") return [["Citi Bike", "Einzelfahrt oder Tagespass in der Citi-Bike-App", "https://citibikenyc.com/pricing"]];
  return [["OMNY", "U-Bahn & Bus: kontaktlos mit Karte oder Handy zahlen, kein Ticket nötig", "https://omny.info/"]];
}
var TK = null;
function tkLegOpen(li){ var lp = dayLegs(cur)[li]; if(!lp) return;
  TK = {on:tkLegOn(lp[1]), k:"transit", title:(lp[0].n||"Start")+" → "+(lp[1].n||"Ziel"), m:legMode(lp[0], lp[1]), d0:cur, ed:null}; renderTk(true); }
function tkPlaceOpen(pid){ var p = P(pid); if(!p) return;
  TK = {on:tkPlaceOn(pid), k:"event", title:p.n, m:"", d0:dayOf(pid)||"", ed:null}; renderTk(true); }
var TKF = [["n", "tkN", "Name", "text", 80], ["prov", "tkP", "Anbieter", "text", 60], ["d", "tkD", "Datum", "date", 10], ["tm", "tkT", "Uhrzeit", "time", 5],
  ["code", "tkC", "Code", "text", 80], ["url", "tkU", "Link", "url", 500], ["price", "tkPr", "Preis", "text", 30], ["note", "tkNo", "Notiz", "text", 200]];
function tkKeep(){ if(!TK || !TK.ed) return; TKF.forEach(function(f){ var i = $(f[1]); if(i) TK.ed[f[0]] = i.value; }); }
function tkHTML(){
  var e = TK, I = function(n){ return "<span class=\"ls-th ico tkic\">"+ic(n)+"</span>"; };
  var h = "<div class=\"pop-card zpop tkpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Tickets\">";
  if(e.ed){ var f = e.ed, ev = e.k==="event";
    var ph = {n:ev ? "z. B. Eintritt, Konzert" : "z. B. 7-Tage-Pass", prov:ev ? "z. B. Ticketmaster" : "z. B. MTA, NYC Ferry", code:"Buchungsnummer", url:"https://…", price:"z. B. 34 $", note:"z. B. Einlass ab 19 Uhr"};
    h += "<div class=\"pop-head\"><h4>"+(f.id ? "Ticket bearbeiten" : "Ticket hinterlegen")+"</h4><button type=\"button\" class=\"x\" data-act=\"tkback\" aria-label=\"Abbrechen\">×</button></div>";
    h += "<p class=\"lo-leg\">"+esc(e.title)+"</p>";
    h += "<div class=\"lo-seg tk-seg\" role=\"radiogroup\" aria-label=\"Status\">"+TKST.map(function(s){ return "<button type=\"button\" role=\"radio\" data-act=\"tkst\" data-v=\""+s[0]+"\" aria-checked=\""+(f.st===s[0])+"\">"+s[1]+"</button>"; }).join("")+"</div>";
    h += "<div class=\"ag-grp zform tkform\">"+TKF.map(function(x){ return "<label class=\"tf-row\"><span>"+x[2]+"</span><input type=\""+x[3]+"\" id=\""+x[1]+"\" value=\""+esc(f[x[0]]||"")+"\" maxlength=\""+x[4]+"\""+(ph[x[0]] ? " placeholder=\""+esc(ph[x[0]])+"\"" : "")+" autocomplete=\"off\""+(x[3]==="url" || x[0]==="code" ? " autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"" : "")+"></label>"; }).join("")+"</div>";
    if(f.err) h += "<p class=\"err\" role=\"alert\">"+esc(f.err)+"</p>";
    h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"tkback\">Abbrechen</button><button type=\"button\" class=\"btn\" data-act=\"tksave\">Speichern</button></div>";
    if(f.id) h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn g warn\" data-act=\"tkdel\">Ticket löschen</button></div>";
    return h+"</div>";
  }
  var L = tkOn(e.on), bk = tkBook(e.k, e.m);
  h += "<div class=\"pop-head\"><h4>Tickets</h4><button type=\"button\" class=\"x\" data-act=\"tkclose\" aria-label=\"Schließen\">×</button></div>";
  h += "<p class=\"lo-leg\">"+esc(e.title)+"</p>";
  h += "<div class=\"nt-sec\">Buchen</div><div class=\"ag-grp ls-list\">"+bk.map(function(b){
      return "<a class=\"ls-row tkbook\" href=\""+esc(b[2])+"\" target=\"_blank\" rel=\"noopener\">"+I("ext")+"<span class=\"ls-t\"><b>"+esc(b[0])+"</b><small>"+esc(b[1])+"</small></span></a>"; }).join("")+
    "<button type=\"button\" class=\"ls-row tkna\" data-act=\"tkna\">"+I("ticket")+"<span class=\"ls-t\"><b>"+(e.k==="event" ? "Tickets in der App buchen" : "Fahrkarte in der App buchen")+"</b><small>Noch nicht verfügbar</small></span></button></div>";
  h += "<div class=\"nt-sec\">Meine Tickets</div>";
  if(!L.length) h += "<p class=\"note tkempty\">Noch nichts hinterlegt. Name, Code oder Link zum Ticket speichern – sichtbar nur für Mitreisende.</p>";
  else h += "<div class=\"ag-grp ls-list tklist\">"+L.map(function(t){
      var st = (TKST.filter(function(s){ return s[0]===t.st; })[0]||TKST[0])[1], u = tkUrl(t.url);
      var sub = [st, t.d ? shortD(t.d) : "", t.tm || "", t.prov || "", t.code ? "Code "+t.code : "", t.price || ""].filter(Boolean).join(" · ");
      return "<div class=\"ls-row zrow tkrow"+(t.st==="ok" ? " ok" : "")+"\"><button type=\"button\" class=\"zrow-main\" data-act=\"tkedit\" data-tk=\""+esc(t.id)+"\">"+I("ticket")+"<span class=\"ls-t\"><b>"+esc(t.n||"Ticket")+"</b><small>"+esc(sub)+"</small></span></button>"+
        (u ? "<a class=\"zrow-x tkopen\" href=\""+esc(u)+"\" target=\"_blank\" rel=\"noopener\" aria-label=\"Ticket öffnen\">"+ic("ext")+"</a>" : "")+"</div>"; }).join("")+"</div>";
  h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn\" data-act=\"tknew\">"+ic("add", "ii")+" Ticket hinterlegen</button></div>";
  return h+"</div>";
}
function renderTk(first){
  if(!TK) return; var cp = $("catPop"), ae = document.activeElement, fid = ae && ae.id && /^tk/.test(ae.id) ? ae.id : "";
  if(first || cp.hidden){ cp.innerHTML = tkHTML(); cp.hidden = false; } else catKeep(tkHTML());
  if(fid && $(fid)) $(fid).focus();
}
function tkEdit(id){ if(!TK) return; var A = tkAll(), t = id && A[id];
  TK.ed = t ? Object.assign({}, t, {id:id}) : {st:"plan", d:parseD(TK.d0) ? TK.d0 : "", n:"", prov:""}; renderTk(); }
function tkSave(){
  if(!TK || !TK.ed) return; tkKeep(); var f = TK.ed, o = {on:TK.on, k:TK.k, st:f.st==="ok" ? "ok" : "plan", at:f.at || Date.now()};
  TKF.forEach(function(x){ var v = String(f[x[0]]||"").trim().slice(0, x[4]); if(v) o[x[0]] = v; });
  if(f.ev) o.ev = String(f.ev);
  if(o.url){ var u = tkUrl(o.url); if(!u){ f.err = "Der Link sieht nicht gültig aus."; renderTk(); return; } o.url = u; }
  if(o.d && !parseD(o.d)) delete o.d;
  if(!o.n && !o.code && !o.url){ f.err = "Bitte mindestens Name, Code oder Link angeben."; renderTk(); return; }
  var t = T(); t.tickets = t.tickets && typeof t.tickets==="object" ? t.tickets : {}; t.tickets[f.id || uid("tk")] = o;
  save(); TK.ed = null; renderTk(); renderSheet(); renderCard();
}
function tkDel(){
  if(!TK || !TK.ed || !TK.ed.id) return; var id = TK.ed.id, nm = TK.ed.n || "Ticket";
  askConfirm("Ticket löschen?", "„"+nm+"“ wird entfernt.", "Löschen", function(){ var t = T(); if(t.tickets) delete t.tickets[id]; save(); if(TK){ TK.ed = null; renderTk(); } renderSheet(); renderCard(); });
}
/* ---------- Events (Ticketmaster Discovery API; Schlüssel nur auf diesem Gerät, wie bei Google) ----------
   Ort → „Mehr“ → Events: Termine an diesem Ort im Reisezeitraum. Tageskopf → Events: rund um Hotel/Ort des Tages.
   Einplanen: Veranstaltungsort in den Tagesplan (vorhandener Ort wird genutzt), Uhrzeit = Beginn, Event als geplantes Ticket (k:"event", ev:<Event-ID>).
   Nur echte Daten aus der Schnittstelle, nichts ergänzt. Antworten 6 h im Speicher, um das Tageslimit (5.000) zu schonen. */
var tmKey = lsGet("rp-tmkey") || "", EVC = {}, EV = null;
var EVSEG = {"Music":"Musik", "Sports":"Sport", "Arts & Theatre":"Kunst & Theater", "Family":"Familie", "Film":"Film", "Miscellaneous":"Sonstiges"};
function evTime(s){ var t = s && s.localTime; if(typeof t==="string") return t.slice(0, 5);
  if(t && t.hourOfDay!=null){ var p = function(n){ return (n < 10 ? "0" : "")+n; }; return p(+t.hourOfDay)+":"+p(+(t.minuteOfHour||0)); } return ""; }
function evParse(e){
  var s = (e.dates && e.dates.start) || {}, v = ((e._embedded && e._embedded.venues) || [])[0] || {}, L = v.location || {}, cl = (e.classifications || [])[0] || {};
  var pr = (e.priceRanges || [])[0], seg = cl.segment && cl.segment.name, gen = cl.genre && cl.genre.name;
  return {id:String(e.id||""), n:String(e.name||"").slice(0, 120), d:s.localDate || "", tm:s.timeTBA || s.noSpecificTime ? "" : evTime(s), url:tkUrl(e.url||""),
    seg:EVSEG[seg] || "", gen:gen && gen!=="Undefined" && gen!=="Other" ? gen : "", vn:String(v.name||"").slice(0, 80),
    addr:[v.address && v.address.line1, v.city && v.city.name].filter(Boolean).join(", ").slice(0, 120), la:+L.latitude, lo:+L.longitude,
    pr:pr && pr.min!=null && isFinite(+pr.min) ? "ab "+(+pr.min % 1 ? (+pr.min).toFixed(2).replace(".", ",") : +pr.min)+" "+(pr.currency||"") : "", off:!!(e.dates && e.dates.status && /cancel|postpon/i.test(e.dates.status.code||""))};
}
function evAnchor(o){ if(o.pid){ var p = P(rootOf(o.pid)); return hasLoc(p) ? p : null; } var D = dayByKey(o.k); if(!D) return null;
  var a = hasLoc(D.hotel) ? D.hotel : ortFor(o.k); return hasLoc(a) ? a : null; }
function evLoad(){
  var e = EV; if(!e) return; var a = evAnchor(e), ds = days(); if(!a || !ds.length){ e.st = "none"; e.list = []; return; }
  var d0 = e.k || ds[0].key, d1 = e.k || ds[ds.length-1].key;
  var q = "geoPoint="+geohash(+a.la, +a.lo, 9)+"&radius="+(e.pid ? 1 : 5)+"&unit=km&size=100&sort=date,asc&locale=*"+
    "&startDateTime="+addD(d0, -1)+"T00:00:00Z&endDateTime="+addD(d1, 1)+"T23:59:59Z";
  var c = EVC[q], fit = function(L){
    return L.filter(function(x){ if(!x.d || x.d < d0 || x.d > d1) return false; if(!e.pid) return true;
      var near = hasLoc(x) && dist(x, a) < 250, nm = zKey(x.vn) && zKey(x.vn)===zKey(a.n); return near || nm; }); };
  if(c && Date.now() - c.at < 6*3600e3){ e.st = "ok"; e.list = fit(c.list); return; }
  if(!navigator.onLine){ e.st = "err"; e.err = "Offline – Events brauchen eine Verbindung."; return; }
  e.st = "load"; var my = e;
  fetch("https://app.ticketmaster.com/discovery/v2/events.json?apikey="+encodeURIComponent(tmKey)+"&"+q)
    .then(function(r){ if(!r.ok) throw r.status; return r.json(); })
    .then(function(j){ var L = ((j._embedded && j._embedded.events) || []).map(evParse).filter(function(x){ return x.id && x.n; });
      EVC[q] = {at:Date.now(), list:L}; if(EV!==my) return; my.st = "ok"; my.list = fit(L); renderEv(); })
    .catch(function(s){ if(EV!==my) return; my.st = "err";
      my.err = s===401 || s===403 ? "Ticketmaster lehnt den Schlüssel ab. Bitte den „Consumer Key“ aus deinem Ticketmaster-Konto eintragen." : s===429 ? "Tageslimit von Ticketmaster erreicht – morgen wieder." : "Events konnten nicht geladen werden (keine Verbindung?)."; renderEv(); });
}
/* Eigene Events: ein Event ist ein eigener Eintrag der Reise (c:"event") mit Verweis auf seine Location (loc = Ort-ID).
   Bewertung, Notiz und Fotos hängen am Event (wie bei jedem Ort), die Location behält ihre eigenen – nichts fließt hinüber.
   Lage = Lage der Location; addr = „in <Location> · <Adresse>“ (so verstehen es auch Empfehlungen, Chat und ältere App-Stände).
   Datum = Tag im Tagesplan, Beginn = T().times, Ende p.te, Link p.url, Ticketmaster-Kennung p.ev. */
function isEv(p){ return !!(p && p.c==="event"); }
function evLoc(p){ var l = isEv(p) && p.loc && P(p.loc); return l && !isEv(l) ? l : null; }
function evInBtn(p){ var l = evLoc(p); return l ? "<button type=\"button\" class=\"evin\" data-act=\"evloc\" data-pid=\""+esc(l.id)+"\" aria-label=\"Location öffnen: "+esc(l.n)+"\">in "+esc(l.n)+"</button>" : ""; }
// Location aus einem Event öffnen: normale Ort-Karte wie beim Antippen auf der Karte; Schließen führt zurück zum Event (Karte bzw. Detail-Fenster)
var EVRET = null;
function evLocOpen(lid){
  var l = P(lid); if(!l) return;
  var r = {lid:lid, sel:sel, sheet:sheetState, jp:jp && !$("jPop").hidden ? {pid:jp.pid, dk:jp.dk} : null};
  closeJpMore(); if(!$("catPop").hidden) closeCatPop(); if(r.jp) closeJPop();
  EVRET = r; select(lid);
  if(hasLoc(l)){ if(!desktop.matches) setSheet("min"); setTimeout(function(){ revealPoint(l, 16, true); }, desktop.matches ? 0 : 60); }
}
function evLocBack(){
  var r = EVRET; EVRET = null; if(!r || sel!==r.lid) return false;
  if(r.sheet && r.sheet!==sheetState) setSheet(r.sheet);
  select(r.sel && (r.sel==="poi" || P(r.sel)) ? r.sel : null);
  if(r.jp && P(r.jp.pid)) openJPop(r.jp.pid, r.jp.dk);
  else if(r.sel && P(r.sel) && hasLoc(P(r.sel)) && map) revealPoint(P(r.sel), 0, false);
  return true;
}
// Event ohne Ort („noch unklar“): Punkt beim Hotel bzw. Ort des Tages, gekennzeichnet (nl), nicht in Route und Empfehlungen
function evNoLoc(p, k){ var D = dayByKey(k), a = D && (hasLoc(D.hotel) ? D.hotel : ortFor(k)); p.nl = 1; delete p.loc; p.addr = "";
  if(hasLoc(a)){ p.la = +a.la; p.lo = +a.lo; } else { delete p.la; delete p.lo; } }
function evSetLoc(eid, lid){ var p = P(eid), l = P(lid); if(!isEv(p) || !l || !hasLoc(l)) return false;
  p.loc = rootOf(lid); p.addr = evAddr(l); p.la = +l.la; p.lo = +l.lo; delete p.nl; return true; }
function evNlBtn(p){ return p && p.nl && !isRO() ? "<button type=\"button\" class=\"evnl\" data-act=\"evsetloc\" data-pid=\""+esc(p.id)+"\">"+ic("pin", "ii")+" Ort fehlt – eintragen</button>" : p && p.nl ? "<span class=\"evnl\">Ort fehlt</span>" : ""; }
function evAddr(l){ return ("in "+l.n+(l.addr ? " · "+l.addr : "")).slice(0, 120); }
function evsAt(lid){ var r = rootOf(lid); return Object.keys(T().places).map(P).filter(function(q){ return isEv(q) && q.loc===r; })
  .sort(function(a, b){ return ((dayOf(a.id)||"~")+timeOf(a.id)).localeCompare((dayOf(b.id)||"~")+timeOf(b.id)); }); }
// Merken/Übernehmen eines Events (auch aus Empfehlungen und Chat): gemeint ist die Location, ein vergangener Termin hilft niemandem
function evLocQ(q){ if(!q || q.c!=="event") return q; var m = /^in (.+?)(?: · (.*))?$/.exec(q.addr||""); if(!m) return Object.assign({}, q, {c:"erlebnis"});
  return Object.assign({}, q, {n:m[1], c:"erlebnis", addr:m[2]||""}); }
function evNew(o){ // o: {n, loc ("?" = noch unklar), d, tm, te, url, ev}
  var l = o.loc!=="?" && P(o.loc); if((o.loc!=="?" && (!l || !hasLoc(l))) || !dayByKey(o.d)) return "";
  var eid = uid("e"), lid = (T().lists[0]||{}).id || null, p = {id:eid, n:String(o.n).slice(0, 80), c:"event", list:lid, note:""};
  if(l){ p.loc = rootOf(o.loc); p.addr = evAddr(l); p.la = +l.la; p.lo = +l.lo; } else evNoLoc(p, o.d);
  if(o.te) p.te = o.te; if(o.url) p.url = o.url; if(o.ev) p.ev = o.ev;
  T().places[eid] = p;
  var od = ord(o.d), at = null; if(o.tm) for(var j = 0; j < od.length; j++){ if(timeOf(od[j]) && timeOf(od[j]) > o.tm){ at = j; break; } }
  plan(eid, o.d, at);
  if(o.tm){ var t = T(); t.times = t.times || {}; t.times[eid] = o.tm; }
  return eid;
}
// v388 hat Ticketmaster-Events als Uhrzeit + Ticket an der Location gespeichert: einmalig zu Event-Einträgen machen (feste Kennung, damit Geräte nicht doppelt anlegen)
function evMigrate(t){
  var A = t.tickets; if(!A || typeof A!=="object") return;
  Object.keys(A).forEach(function(tid){ var k = A[tid], m = k && k.ev && /^p:(.+)$/.exec(k.on||""), L = m && t.places[m[1]]; if(!L || L.c==="event") return;
    if(Object.keys(t.places).some(function(id){ return t.places[id].ev===k.ev; })) return;
    var eid = "e_"+tid, p = {id:eid, n:String(k.n||"Event").slice(0, 80), c:"event", loc:m[1], list:L.list||null, note:"", addr:("in "+L.n+(L.addr ? " · "+L.addr : "")).slice(0, 120), ev:k.ev};
    if(typeof L.la==="number"){ p.la = L.la; p.lo = L.lo; } if(k.url) p.url = k.url;
    t.places[eid] = p; k.on = "p:"+eid;
    var o = k.d && t.order[k.d]; if(!Array.isArray(o)) return;
    var i = o.findIndex(function(x){ return x===m[1] || (t.places[x] && t.places[x].of===m[1]); });
    if(i < 0){ o.push(eid); if(k.tm) t.times[eid] = k.tm; return; }
    var v = o[i]; o[i] = eid; t.times[eid] = t.times[v] || k.tm || ""; if(!t.times[eid]) delete t.times[eid]; delete t.times[v];
    if(v!==m[1]) delete t.places[v];
  });
}
function evOpen(o){ EV = {pid:o.pid ? rootOf(o.pid) : "", k:o.k || "", st:"", list:[], err:"", msg:"", f:null}; if(tmKey) evLoad(); renderEv(true); }
function evPlanned(x){ var A = tkAll(); return Object.keys(T().places).some(function(id){ return T().places[id].ev===x.id; }) || Object.keys(A).some(function(id){ return A[id] && A[id].ev===x.id; }); }
function evFormHTML(){
  var e = EV, f = e.f, l = f.loc==="web" ? f.wsel : f.loc && f.loc!=="?" && P(f.loc);
  var h = "<div class=\"pop-head\"><h4>"+(f.eid ? "Location eintragen" : "Eigenes Event")+"</h4><button type=\"button\" class=\"x\" data-act=\"evfback\" aria-label=\"Abbrechen\">×</button></div>";
  if(f.eid) h += "<p class=\"lo-leg\">"+esc((P(f.eid)||{}).n||"")+"</p>";
  else h += "<div class=\"ag-grp zform tkform evform\">"+
    "<label class=\"tf-row\"><span>Name</span><input type=\"text\" id=\"evfN\" maxlength=\"80\" value=\""+esc(f.n||"")+"\" placeholder=\"z. B. Jazzabend, Lesung\" autocomplete=\"off\"></label>"+
    "<label class=\"tf-row\"><span>Tag</span><select id=\"evfD\">"+days().map(function(d){ return "<option value=\""+d.key+"\""+(d.key===f.d ? " selected" : "")+">Tag "+d.n+" · "+esc(d.lbl)+"</option>"; }).join("")+"</select></label>"+
    "<label class=\"tf-row\"><span>Beginn</span><input type=\"time\" id=\"evfT\" value=\""+esc(f.tm||"")+"\"></label>"+
    "<label class=\"tf-row\"><span>Ende</span><input type=\"time\" id=\"evfE\" value=\""+esc(f.te||"")+"\"></label>"+
    "<label class=\"tf-row\"><span>Link</span><input type=\"url\" id=\"evfU\" maxlength=\"500\" value=\""+esc(f.url||"")+"\" placeholder=\"https://…\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"></label></div>";
  h += "<div class=\"nt-sec\">Location</div>";
  var row = function(q, act, extra){ return "<span class=\"ls-th ico\" style=\"--cc:"+catCol(q.c)+"\">"+icon(q.c)+"</span><span class=\"ls-t\"><b>"+esc(q.n)+"</b><small>"+esc(q.addr||CATNAME[q.c]||"")+"</small></span>"; };
  // gewählt: deutlich abgesetzt mit Häkchen und „Ändern“; sonst Suche nach dem Ort des Events (überall, Orte der Reise zuerst als Vorschläge)
  if(f.loc==="?" || l) h += "<div class=\"ag-grp ls-list\"><div class=\"ls-row evsel\">"+(l ? row(l) : "<span class=\"ls-th ico evq\">?</span><span class=\"ls-t\"><b>Noch unklar</b><small>Später eintragen – das Event steht trotzdem im Tagesplan</small></span>")+
      "<span class=\"evck\" aria-label=\"Gewählt\">"+ic("ok")+"</span><button type=\"button\" class=\"btn g s\" data-act=\"evfchg\">Ändern</button></div></div>";
  else {
    var L = Object.keys(T().places).map(P).filter(function(q){ return !q.of && !isEv(q) && q.k!=="photo" && hasLoc(q); }).sort(function(a, b){ return a.n.localeCompare(b.n, "de"); });
    h += "<input type=\"search\" id=\"evLocQ\" class=\"evlq\" placeholder=\"Ort des Events suchen (Name, Adresse)\" autocomplete=\"off\" enterkeyhint=\"search\" value=\""+esc(f.q||"")+"\" aria-label=\"Ort des Events suchen\">"+
      "<p class=\"note evpick\">Noch keine Location gewählt – suchen oder unten antippen.</p>"+
      "<div class=\"ag-grp ls-list\"><button type=\"button\" class=\"ls-row evloc evlater\" data-act=\"evfloc\" data-pid=\"?\"><span class=\"ls-th ico evq\">?</span><span class=\"ls-t\"><b>Noch unklar</b><small>Später eintragen</small></span></button></div>"+
      "<div id=\"evWeb\">"+evWebHTML()+"</div>"+
      (L.length ? "<div class=\"nt-sec evsub evsugh\">Vorschläge aus deiner Reise</div>"+
        "<div class=\"ag-grp ls-list evlocs\">"+L.map(function(q){ return "<button type=\"button\" class=\"ls-row evloc\" data-act=\"evfloc\" data-pid=\""+esc(q.id)+"\" data-q=\""+esc(norm(q.n+" "+(q.addr||"")))+"\">"+row(q)+"<span class=\"evrad\" aria-hidden=\"true\"></span></button>"; }).join("")+"</div>" : "");
  }
  if(f.err) h += "<p class=\"err\" role=\"alert\">"+esc(f.err)+"</p>";
  h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"evfback\">Abbrechen</button><button type=\"button\" class=\"btn\" data-act=\"evfsave\">"+(f.eid ? "Speichern" : "Einplanen")+"</button></div>";
  return h;
}
function evKeep(){ var f = EV && EV.f; if(!f) return; [["n","evfN"],["d","evfD"],["tm","evfT"],["te","evfE"],["url","evfU"],["q","evLocQ"]].forEach(function(x){ var i = $(x[1]); if(i) f[x[0]] = i.value; }); }
function evLocFilter(){ var i = $("evLocQ"), q = norm(i ? i.value : ""), n = 0; document.querySelectorAll("#catPop .evlocs .evloc").forEach(function(b){ b.hidden = !!q && (b.getAttribute("data-q")||"").indexOf(q) < 0; if(!b.hidden) n++; });
  var hh = document.querySelector("#catPop .evsugh"); if(hh) hh.hidden = !n; }
// Ort des Events überall suchen (Photon, Umkreis um Hotel/Ort des Tages); Treffer werden erst beim Speichern als Ort angelegt
var evWebT = null;
function evWebHTML(){ var f = EV && EV.f; if(!f || !f.q || f.q.trim().length < 2) return "";
  if(f.wst==="load") return "<p class=\"loc-st\"><i class=\"spin\"></i><span>Suche …</span></p>";
  if(f.wst==="err") return "<p class=\"note\">Suche nicht erreichbar – Ort aus den Vorschlägen wählen oder „Noch unklar“.</p>";
  var H = f.hits || []; if(!H.length) return f.wst==="ok" ? "<p class=\"note\">Nichts gefunden.</p>" : "";
  return "<div class=\"nt-sec evsub\">Gefunden</div><div class=\"ag-grp ls-list evwebl\">"+H.map(function(x, i){ return "<button type=\"button\" class=\"ls-row evloc evwebr\" data-act=\"evfweb\" data-i=\""+i+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(x.c)+"\">"+icon(x.c)+"</span><span class=\"ls-t\"><b>"+esc(x.n)+"</b><small>"+esc(x.addr||"")+"</small></span><span class=\"evrad\" aria-hidden=\"true\"></span></button>"; }).join("")+"</div>"; }
function evWebPaint(){ var b = $("evWeb"); if(b) b.innerHTML = evWebHTML(); }
var EVWEBC = {theatre:"kultur", arts_centre:"kultur", museum:"kultur", gallery:"kultur", cinema:"erlebnis", nightclub:"bar", bar:"bar", pub:"bar", restaurant:"essen", cafe:"cafe", park:"park", stadium:"erlebnis"};
function evWeb(){
  var f = EV && EV.f; if(!f) return; var i = $("evLocQ"), q = (i ? i.value : f.q || "").trim(); f.q = q; clearTimeout(evWebT);
  if(q.length < 2){ f.hits = []; f.wst = ""; evWebPaint(); return; }
  f.wst = "load"; evWebPaint();
  evWebT = setTimeout(function(){ var a = evAnchor({k:f.d || cur}) || srchMapCenter(), my = f;
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit=6&lang=de&lat="+(+a.la).toFixed(3)+"&lon="+(+a.lo).toFixed(3)).then(function(r){ return r.json(); }).then(function(j){
      if(!EV || EV.f!==my || my.q!==q) return;
      my.hits = (j.features||[]).map(function(ft){ var pr = ft.properties||{}, co = ft.geometry && ft.geometry.coordinates; if(!co) return null;
        var nm = pr.name || [pr.street, pr.housenumber].filter(Boolean).join(" "); if(!nm) return null;
        var ad = [[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city || pr.locality || pr.district].filter(function(x){ return x && x!==nm; }).join(", ");
        return {n:nm.slice(0, 80), la:+(+co[1]).toFixed(6), lo:+(+co[0]).toFixed(6), addr:ad.slice(0, 120), c:EVWEBC[pr.osm_value] || "erlebnis"}; }).filter(Boolean);
      my.wst = "ok"; evWebPaint(); })
    .catch(function(){ if(!EV || EV.f!==my) return; my.wst = "err"; evWebPaint(); });
  }, 350);
}
// gewählter Suchtreffer → Ort der Reise (vorhandenen gleichen Ort nutzen, sonst als Wunsch anlegen)
function evWebPlace(x){
  var hit = ""; Object.keys(T().places).forEach(function(id){ var q = P(id); if(!hit && !q.of && !isEv(q) && hasLoc(q) && dist(q, x) < 80 && zKey(q.n)===zKey(x.n)) hit = id; });
  if(hit) return hit; var pid = uid("w"); T().places[pid] = {id:pid, n:x.n, c:x.c, list:(T().lists[0]||{}).id || null, note:"", addr:x.addr||"", la:x.la, lo:x.lo}; return pid; }
function evSetLocOpen(eid){ var p = P(eid); if(!isEv(p) || isRO()) return; closeJpMore();
  EV = {pid:"", k:"", st:"", list:[], err:"", msg:"", f:{eid:eid, loc:"", q:""}}; renderEv(true); }
function evFormOpen(){ if(!EV || isRO()) return; var ds = days(); if(!ds.length) return;
  EV.f = {n:"", d:EV.k || (dayByKey(cur) ? cur : ds[0].key), tm:"", te:"", url:"", loc:EV.pid || "", q:""}; renderEv(); }
function evFormSave(){
  var f = EV && EV.f; if(!f) return; evKeep(); f.err = "";
  var n = String(f.n||"").trim(), u = f.url ? tkUrl(f.url) : "", snap0 = snapshot();
  var web = function(){ if(f.loc==="web" && f.wsel){ f.loc = evWebPlace(f.wsel); f.wsel = null; } };
  if(f.eid){ if(!f.loc || f.loc==="?" || (f.loc==="web" ? !f.wsel : !P(f.loc))){ f.err = "Bitte eine Location antippen."; renderEv(); return; }
    web(); var sn = snap0; if(!evSetLoc(f.eid, f.loc)){ f.err = "Die Location ließ sich nicht eintragen."; renderEv(); return; }
    save(); undoSnap = sn; var en = P(f.eid).n, ln = P(f.loc).n; closeCatPop(); renderAll(); toast("„"+en+"“ findet in "+ln+" statt", true); return; }
  if(!n) f.err = "Bitte einen Namen angeben."; else if(!f.loc || (f.loc==="web" ? !f.wsel : f.loc!=="?" && !P(f.loc))) f.err = "Bitte eine Location antippen oder „Noch unklar“ wählen."; else if(f.url && !u) f.err = "Der Link sieht nicht gültig aus.";
  if(f.err){ renderEv(); return; }
  web(); var snap = snap0, eid = evNew({n:n, loc:f.loc, d:f.d, tm:f.tm, te:f.te && f.te!==f.tm ? f.te : "", url:u});
  if(!eid){ S = JSON.parse(snap); f.err = "Das Event ließ sich nicht einplanen."; renderEv(); return; }
  save(); undoSnap = snap; renderAll(); var D = dayByKey(f.d);
  toast("„"+n+"“ am "+D.lbl+(f.tm ? " um "+f.tm : "")+" eingeplant", true);
  EV.f = null; renderEv();
}
function evHTML(){
  var e = EV, D = e.k && dayByKey(e.k), p = e.pid && P(e.pid), RO = isRO();
  var h = "<div class=\"pop-card zpop evpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Events\">";
  if(e.f) return h+evFormHTML()+"</div>";
  h += "<div class=\"pop-head\"><h4>Events</h4><button type=\"button\" class=\"x\" data-act=\"evclose\" aria-label=\"Schließen\">×</button></div>";
  h += "<p class=\"lo-leg\">"+(p ? esc(p.n)+" · im Reisezeitraum" : D ? "Tag "+D.n+" · "+esc(D.lbl)+" · im Umkreis von 5 km" : "")+"</p>";
  // eigene (und eingeplante) Events an dieser Location
  var mine = p ? evsAt(p.id) : [];
  if(mine.length) h += "<div class=\"nt-sec\">Deine Events hier</div><div class=\"ag-grp ls-list evmine\">"+mine.map(function(q){ var dk = dayOf(q.id), dd = dk && dayByKey(dk), r = rateOf(q.id), rr = r && RATES.filter(function(x){ return x[0]===r; })[0];
      return "<button type=\"button\" class=\"ls-row evrow ok\" data-act=\"evgo\" data-pid=\""+esc(q.id)+"\"><span class=\"ls-th ico tkic\">"+ic("event")+"</span><span class=\"ls-t\"><b>"+esc(q.n)+"</b><small>"+
        esc([dd ? "Tag "+dd.n+" · "+dd.lbl : "nicht eingeplant", timeOf(q.id) ? timeOf(q.id)+(q.te ? "–"+q.te : "") : "", rr ? rr[1] : ""].filter(Boolean).join(" · "))+"</small></span></button>"; }).join("")+"</div>";
  if(!RO && days().length) h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"evnew\">"+ic("add", "ii")+" Eigenes Event</button></div>";
  h += "<div class=\"nt-sec\">Ticketmaster</div>";
  if(!tmKey){
    h += "<p class=\"note\">Konzerte, Sport, Theater und Familie von Ticketmaster: dafür einen kostenlosen Schlüssel auf developer.ticketmaster.com holen und den „Consumer Key“ hier eintragen. Er bleibt nur auf diesem Gerät.</p>"+
      "<div class=\"gkey\"><input type=\"password\" id=\"evKeyIn\" autocomplete=\"off\" spellcheck=\"false\" autocapitalize=\"off\" placeholder=\"Consumer Key\" aria-label=\"Ticketmaster-Schlüssel\"><button type=\"button\" class=\"btn s\" data-act=\"evkeysave\">Speichern</button></div>"+
      (e.msg ? "<p class=\"note\" role=\"status\">"+esc(e.msg)+"</p>" : "")+
      "<div class=\"pf-acts\"><a class=\"btn g\" href=\"https://developer.ticketmaster.com/\" target=\"_blank\" rel=\"noopener\">"+ic("ext", "ii")+" Schlüssel holen</a></div>";
    return h+"</div>";
  }
  if(e.st==="load") h += "<p class=\"loc-st\"><i class=\"spin\"></i><span>Events werden geladen …</span></p>";
  else if(e.st==="err") h += "<p class=\"note everr\" role=\"alert\">"+esc(e.err)+"</p>";
  else if(!e.list.length) h += "<p class=\"note evempty\">"+(p ? "Ticketmaster kennt hier im Reisezeitraum keine Events." : "Ticketmaster kennt an diesem Tag in der Nähe keine Events.")+"</p>";
  else {
    var last = "";
    h += "<div class=\"evlist\">"+(D ? "<div class=\"ag-grp ls-list\">" : "")+e.list.map(function(x, i){
      var on = evPlanned(x), sub = [!D ? "" : x.tm, D ? x.vn : "", x.seg, x.gen, x.pr].filter(Boolean).join(" · "), sec = "";
      if(!D && x.d!==last){ var dd = dayByKey(x.d); sec = (last ? "</div>" : "")+"<div class=\"nt-sec\">"+(dd ? "Tag "+dd.n+" · "+esc(dd.lbl) : esc(shortD(x.d)))+"</div><div class=\"ag-grp ls-list\">"; last = x.d; }
      return sec+"<div class=\"ls-row zrow evrow tmrow"+(on ? " ok" : "")+(x.off ? " off" : "")+"\"><span class=\"ls-th ico tkic\">"+ic("event")+"</span><span class=\"ls-t\"><b>"+esc(x.n)+"</b><small>"+
        (!D && x.tm ? esc(x.tm)+" · " : "")+esc(sub)+(x.off ? " · abgesagt/verschoben" : "")+"</small></span>"+
        (RO || x.off ? "" : "<button type=\"button\" class=\"zrow-x evplan\" data-act=\"evplan\" data-i=\""+i+"\" aria-pressed=\""+on+"\" aria-label=\""+(on ? "Eingeplant" : "Einplanen")+"\">"+ic("cal")+"</button>")+
        (x.url ? "<a class=\"zrow-x tkopen\" href=\""+esc(x.url)+"\" target=\"_blank\" rel=\"noopener\" aria-label=\"Bei Ticketmaster öffnen\">"+ic("ext")+"</a>" : "")+"</div>"; }).join("")+"</div></div>";
  }
  h += "<p class=\"note evsrc\">Quelle: Ticketmaster</p>";
  return h+"</div>";
}
function renderEv(first){
  if(!EV) return; var cp = $("catPop"), ae = document.activeElement, fid = ae && ae.id && /^ev(f|LocQ)/.test(ae.id) ? ae.id : "";
  if(first || cp.hidden){ cp.innerHTML = evHTML(); cp.hidden = false; } else catKeep(evHTML());
  if(EV.f) evLocFilter();
  if(fid && $(fid)) $(fid).focus({preventScroll:true});
}
document.addEventListener("input", function(e){ if(e.target && e.target.id==="evLocQ"){ evLocFilter(); evWeb(); } });
// Location zum Ticketmaster-Veranstaltungsort: passender Ort der Reise (nah und gleicher Name), sonst neuer Ort aus den Ticketmaster-Angaben (als Wunsch, nicht eingeplant)
function evPlace(x){
  if(EV && EV.pid && P(EV.pid)) return EV.pid;
  var hit = ""; Object.keys(T().places).forEach(function(id){ var q = P(id); if(!hit && !q.of && !isEv(q) && q.k!=="hotel" && q.k!=="photo" && hasLoc(q) && hasLoc(x) && dist(q, x) < 150 && zKey(q.n)===zKey(x.vn)) hit = id; });
  if(hit || !hasLoc(x)) return hit;
  var pid = uid("w"), lid = (T().lists[0]||{}).id || null;
  T().places[pid] = {id:pid, n:(x.vn || x.n).slice(0, 80), c:x.seg==="Kunst & Theater" ? "kultur" : "erlebnis", list:lid, note:"", addr:x.addr, la:+x.la, lo:+x.lo};
  return pid;
}
function evPlan(i){
  var x = EV && EV.list[i]; if(!x || isRO()) return;
  if(evPlanned(x)){ toast("„"+x.n+"“ ist schon eingeplant", false); return; }
  var D = dayByKey(x.d); if(!D){ toast("Der Termin liegt außerhalb der Reise", false); return; }
  var snap = snapshot(), k = x.d, pid = evPlace(x); if(!pid){ toast("Für dieses Event fehlt der Ort", false); return; }
  var eid = evNew({n:x.n, loc:pid, d:k, tm:x.tm, url:x.url, ev:x.id});
  if(!eid){ S = JSON.parse(snap); save(); renderAll(); return; }
  var t = T(); t.tickets = t.tickets && typeof t.tickets==="object" ? t.tickets : {};
  var tk = {on:"p:"+eid, k:"event", n:x.n, prov:"Ticketmaster", d:k, st:"plan", ev:x.id, at:Date.now()}; if(x.tm) tk.tm = x.tm; if(x.url) tk.url = x.url; if(x.pr) tk.price = x.pr.slice(0, 30);
  t.tickets[uid("tk")] = tk;
  save(); undoSnap = snap; renderAll();
  toast("„"+x.n+"“ am "+D.lbl+(x.tm ? " um "+x.tm : "")+" eingeplant", true);
  renderEv();
}
function evKeySave(){
  var i = $("evKeyIn"), v = (i && i.value || "").trim(); if(!v){ if(i) i.focus(); return; }
  EV.msg = "Prüfe Schlüssel …"; renderEv();
  fetch("https://app.ticketmaster.com/discovery/v2/events.json?size=1&apikey="+encodeURIComponent(v))
    .then(function(r){ if(!r.ok) throw r.status; tmKey = v; lsSet("rp-tmkey", v); if(EV){ EV.msg = ""; evLoad(); renderEv(); } refreshSettings(); })
    .catch(function(s){ if(!EV) return; EV.msg = s===401 || s===403 ? "Ticketmaster lehnt den Schlüssel ab." : "Prüfung fehlgeschlagen (keine Verbindung?)."; renderEv(); });
}
var routeMode = "walk"; // nicht mehr global; jede Etappe hat ihre eigene Wahl
function legKey(a, b){ return (a.id||((+a.la).toFixed(4)+","+(+a.lo).toFixed(4)))+">"+(b.id||((+b.la).toFixed(4)+","+(+b.lo).toFixed(4))); }
function legMode(a, b){ var m = legGet("legMode", b); if(m) return m; if(dist(a, b) < 1100) return "walk"; if(dist(a, b) > 40000) return "car"; /* Fahrt zwischen zwei Zielen (Roadtrip): Auto vorgeschlagen, ÖPNV/Zug wählbar */ var tr = transit(a, b, cur, legXq(a, b)); return tr.walk && !((tr.load || tr.none || tr.err) && dist(a, b) > 3000) ? "walk" : "oepnv"; }
function setLegMode(a, b, m){ legSet("legMode", b, m); }
var legOpen = {}, legSel = -1;
/* Einzelne Etappen auf der Karte ein-/ausblenden (pro Tag, gemerkt auf diesem Gerät) */
var legHid = (function(){ try { return JSON.parse(lsGet("nyc-leg-hid")||"{}") || {}; } catch(e){ return {}; } })();
function legKey(a, b){ return viaKey(b); }
function legHidden(a, b){ return !!legHid[legKey(a, b)]; }
function routeAnyVisible(){ return !!layers.route && dayLegs(cur).some(function(pr){ return !legHidden(pr[0], pr[1]); }); }
function saveLegHid(){ lsSet("nyc-leg-hid", JSON.stringify(legHid)); }
var meA = null;
var meHoldBusy = false, meHoldM = null, meHoldA = null, meHoldK = false;
function meAnchor(){
  if(!me) return null; if(meHoldBusy) return meA;
  if(meA && dist(meA, me) > 40){
    // je Standortmeldung nur einmal prüfen (meAnchor läuft bei jedem Zeichnen oft)
    if(meHoldM!==me || meHoldA!==meA){ meHoldBusy = true; meHoldM = me; meHoldA = meA; meHoldK = false; try { meHoldK = meRideHold(meA); } catch(e){} meHoldBusy = false; }
    if(meHoldK) return meA; }
  if(!meA || dist(meA, me) > 40) meA = {la:+me.la.toFixed(5), lo:+me.lo.toFixed(5), id:"me", n:"Mein Standort", t:Date.now()};
  return meA;
}
/* Unterwegs mit U-Bahn, Bus oder Fähre: die Etappe ab „Mein Standort“ nicht vom neuen Standort aus neu berechnen, solange man auf der
   gewählten Verbindung ist (Weg zur Haltestelle oder in der Bahn) – sonst gingen Linie und Ausstieg verloren. Erst nach dem Ausstieg
   oder bei echtem Abweichen (> 400 m von der Verbindung) zählt wieder der aktuelle Standort. */
function meRideHold(a){
  var k = todayKey(); if(cur!==k || (a.t && Date.now() - a.t > 4*3600000)) return false;
  var lg = dayLegs(k).filter(function(x){ return x[0]===a; })[0]; if(!lg) return false;
  var md = legMode(a, lg[1]); if(md!=="oepnv" && md!=="ferry") return false;
  var r = legRoute(a, lg[1], k); if(!r || r.walk || !r.legs) return false;
  var pts = [a], lastRide = -1;
  r.legs.forEach(function(l){
    if(l.t==="ride"){ (ridePath(l) || []).forEach(function(q){ pts.push(q); }); lastRide = pts.length - 1; }
    else if(l.t==="xfer") pts.push(stLL(l.to));
    else if(l.t==="walk" && l.st!=null) pts.push(stLL(l.st));
  });
  if(lastRide < 1) return false; pts.push(lg[1]);
  var bd = 1e9, bi = -1; for(var i = 0; i < pts.length - 1; i++){ var d = navSegD(pts[i], pts[i+1]); if(d < bd){ bd = d; bi = i; } }
  // nach dem Ausstieg (Ende der letzten Fahrt erreicht): wieder vom Standort aus
  if(bi >= lastRide || (bi===lastRide - 1 && dist(me, pts[lastRide]) < 120)) return false;
  return bd < 400 + 2*(me.acc||0);
}
function dayLegs(k){
  var D = dayByKey(k); if(!D) return [];
  // Route nur über offene Ziele: Start am Standort (heute) bzw. am vorherigen Ziel im Plan, zuletzt zurück zum Hotel
  var HT = hRim(D), HS = hRimS(D), out = [], live = k===todayKey() ? meAnchor() : null, prevOpen = null, lastAny = HS, lead = !HS;
  ord(k).forEach(function(id){
    var p = P(id); if(!hasLoc(p) || p.nl) return;
    if(T().done[id]){ lastAny = p; lead = false; return; }
    // freier Tag, heute mit Standort: Start-Hotel vor dem ersten Ziel gilt als verlassen
    if(lead && live && p.k==="hotel") return;
    lead = false;
    var from = prevOpen || live || lastAny;
    if(from) out.push([from, p]);
    prevOpen = p; lastAny = p;
  });
  if(HT && prevOpen) out.push([prevOpen, HT]);
  // Wechseltag ohne Stopps (Roadtrip): Fahrt von der alten zur neuen Unterkunft
  else if(HT && HS && HS!==HT && !live && dist(HS, HT) > 1100 && !ord(k).some(function(id){ var p = P(id); return hasLoc(p) && !p.nl; })) out.push([HS, HT]);
  // heute alles erledigt: Weg zurück zum Hotel (vom Standort, sonst vom letzten Ziel) weiter anzeigen
  else if(HT && !prevOpen && k===todayKey() && lastAny && lastAny!==HT){ var home = live || lastAny; if(dist(home, HT) > 60) out.push([home, HT]); }
  // Flug an diesem Tag: lange Bodenstrecken (über 150 km) entfallen – der Flug steht als eigene Zeile im Plan, der Bogen auf der Karte
  if(flOn(k).some(function(f){ return f.dd===k; })) out = out.filter(function(pr){ return dist(pr[0], pr[1]) < 150000; });
  return out;
}

