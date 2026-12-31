/* ---------- Netz und Sicherung ---------- */
function setNet(on){ netUi(); if(on) spotGeo(); }
/* Hinweis oben: offline geht Plan, GPS und Fotospots weiter; wartende Fotos zählen */
function netUi(){
  // Kleine Glasinsel oben (Effekte R5-1, 09.12.2026): „Offline“, darunter klein, was weitergeht; zurück online kurz „Wieder online“
  var el = $("offline"); if(!el) return; var on = navigator.onLine; if(on){ netIsland(el, true); return; }
  var n = phQueue().up.length;
  netIsland(el, false, "GPS und Fotospots gehen weiter"+(n ? " · "+n+(n===1 ? " Foto wartet" : " Fotos warten") : ""));
}
/* offline gesetzte Fotospots bekommen ihre Adresse, sobald wieder Internet da ist */
var spotBusy = false;
function spotGeo(){
  if(spotBusy || !navigator.onLine) return; var t = T(); if(!t || !t.places) return;
  var ps = Object.keys(t.places).map(function(k){ return t.places[k]; }).filter(function(p){ return p && p.geo && hasLoc(p); }).slice(0, 20);
  if(!ps.length) return; spotBusy = true;
  ps.reduce(function(pr, p){ return pr.then(function(){
    return fetch("https://photon.komoot.io/reverse?lat="+p.la+"&lon="+p.lo+"&lang=de&limit=1").then(function(r){ return r.json(); }).then(function(j){
      var f = j && j.features && j.features[0], pr2 = f && f.properties || {}, str = [pr2.street, pr2.housenumber].filter(Boolean).join(" "), nm = pr2.name || str;
      if(!p.addr) p.addr = [str, pr2.city || pr2.district].filter(Boolean).join(", ").slice(0, 120);
      if(nm && /^Fotospot( |$)/.test(p.n||"") && p.n===p.geoN) p.n = ("Fotospot "+nm).slice(0, 80);
      delete p.geo; delete p.geoN; }); }).catch(function(){}); }, Promise.resolve()).then(function(){ spotBusy = false; save(); dirty(); renderAll(); });
}
window.addEventListener("online", function(){ setNet(true); });
window.addEventListener("offline", function(){ setNet(false); });
function exportPlan(){
  var blob = new Blob([JSON.stringify({app:"reiseplan", v:1, at:new Date().toISOString(), data:S}, null, 1)], {type:"application/json"});
  var a = document.createElement("a"); a.href = URL.createObjectURL(blob); a.download = "yovamo-"+todayKey()+".json";
  document.body.appendChild(a); a.click(); setTimeout(function(){ URL.revokeObjectURL(a.href); a.remove(); }, 1000);
}
function importPlan(file){
  var fr = new FileReader();
  fr.onload = function(){
    try {
      var j = JSON.parse(fr.result), d = j && j.data && j.data.trips ? j.data : j && j.trips ? j : null;
      if(!d) throw 0;
      // 31.12.2026: Eine Reise, die es im Konto nicht (mehr) gibt, wird als neue Reise angelegt. Mit der alten Kennung gehört sie auf dem Server
      // womöglich jemand anderem, der Abgleich schlug dann für immer fehl. Vorhandene Reisen ersetzt die Datei nur nach Rückfrage (gilt für alle Mitreisenden).
      var neu = [], alt = [], aus = 0;
      Object.keys(d.trips).forEach(function(k){ var t = normTrip(d.trips[k]); if(!t) return;
        if(!S.trips[t.id]) neu.push(t); else if(isViewerOf(t.id)) aus++; else if(JSON.stringify(S.trips[t.id])!==JSON.stringify(t)) alt.push(t); else aus++; });
      if(!neu.length && !alt.length && !aus) throw 0;
      if(!neu.length && !alt.length){ toast("Diese Reisen sind schon auf dem Stand der Datei", false); return; }
      var los = function(){ var n = neu.length + alt.length, wo = {}; undoSnap = snapshot();
        neu.forEach(function(t){ var o = t.id; if(acct.user){ t.id = uid(t.ziel ? "z" : "t"); ["photos", "capt", "privPh", "pubP", "pubA", "pubItem", "pubCm", "frei", "freiS", "akt"].forEach(function(f){ delete t[f]; }); if(t.cover && !t.cover.mo) delete t.cover; }   /* Fotos stecken nicht in der Datei; veröffentlicht wird nie ungefragt */ wo[o] = t.id; S.trips[t.id] = t; });
        alt.forEach(function(t){ wo[t.id] = t.id; S.trips[t.id] = t; });
        if(d.cur && wo[d.cur]) S.cur = wo[d.cur];
        save(); dirty(); pickDefaultDay(); renderAll(); fitDay(); toast(n+(n===1?" Reise":" Reisen")+" geladen", true); };
      if(!alt.length){ los(); return; }
      var mit = alt.some(function(t){ return ((META[t.id]||{}).members||[]).length > 1; });
      askConfirm(alt.length===1 ? "Reise „"+alt[0].name+"“ ersetzen?" : alt.length+" Reisen ersetzen?", "Der Stand aus der Datei"+(j.at && !isNaN(new Date(j.at)) ? " vom "+new Date(j.at).toLocaleDateString("de-DE") : "")+" ersetzt, was seitdem geändert wurde"+(mit ? ", auch die Änderungen deiner Mitreisenden" : "")+".", "Ersetzen", los);
    } catch(e){ toast("Die Datei ist keine Yovamo-Sicherung.", false); }
  };
  fr.readAsText(file);
}
document.addEventListener("change", function(e){ if(isRO() && (e.target.id==="phIn" || /^(move|time|rename)$/.test(e.target.getAttribute && e.target.getAttribute("data-act") || ""))){ e.stopImmediatePropagation(); renderSheet(); return; } if(e.target.id==="phIn" && jp){ addPhotos(jp.pid, e.target.files); return; } });
document.addEventListener("change", function(e){ if((e.target.id==="impFile" || e.target.id==="impFileG") && e.target.files[0]) { importPlan(e.target.files[0]); e.target.value = ""; } });

/* Reisename geht vor: passt nicht alles in die Leiste, wird der Zeitraum ausgeblendet */
function tripFit(){ var b = $("tripBtn"); if(!b) return; b.classList.remove("nod"); var n = b.querySelector("b"); if(n && n.scrollWidth > n.clientWidth) b.classList.add("nod"); }
window.addEventListener("resize", function(){ tripFit(); });
if(document.fonts && document.fonts.ready) document.fonts.ready.then(function(){ tripFit(); });
function closeMenus(){ document.querySelectorAll(".wm-box.addon").forEach(function(w){ w.classList.remove("addon"); var a = w.querySelector(".wm-add"); if(a) a.setAttribute("aria-expanded", "false"); }); if(typeof LF!=="undefined" && LF.k) lfClose(); closeAddMenu(); $("mainMenu").hidden = true; $("menuBtn").setAttribute("aria-expanded","false"); $("layers").hidden = true; $("layersBtn").setAttribute("aria-expanded","false"); $("tripMenu").hidden = true; $("tripBtn").setAttribute("aria-expanded","false"); if($("k2trip")) $("k2trip").setAttribute("aria-expanded","false"); document.body.classList.remove("k2tm", "k2lay"); var tmW = tmSq || tmQ || (tmTab && tmTab!==tmTabOf(scopeCur("map"))); tmPick = false; tmQ = ""; tmSq = false; if(tmW){ tmTab = ""; $("tripMenu").innerHTML = tmHTML(); tmPh(); } }

function tap(x, y){
  closeMenus();
  if(pick){
    var a = toW(x, y), la = LAT0 - a[1]/KM, lo = a[0]/(COS*KM) - 74, v = la.toFixed(5)+", "+lo.toFixed(5);
    if(pick==="wish"){ draft.loc = v; draft.err = ""; } else if(tdraft){ setPath(tdraft, pick, v); }
    endPick(); setSheet("mid"); renderSheet(); scheduleOverlay();
    return;
  }
  if(vmPick){ vmTap(x, y); return; }
  if(viaPick){
    var lp = dayLegs(cur)[viaPick.li]; if(!lp){ endViaPick(); return; }
    var hit = VIAMK.filter(function(m){ return m.li===viaPick.li && Math.hypot(m.x-x, m.y-y) < 16; })[0];
    // erneuter Tipp auf einen gesetzten Wegpunkt: daneben zwei Kreise, Mülleimer (rot) links, × rechts (Ferdinand 20.12.2026);
    // ein Tipp daneben schließt nur die Kreise
    if($("viaAsk")){ viaAskClose(); return; }
    if(hit){ viaAskOpen(hit, viaPick.li, legVia(lp[0], lp[1])[hit.vi]); return; }
    else { var ll = map.unproject([x, y]); addVia(lp[0], lp[1], {la:ll.lat, lo:ll.lng}); }
    viaBanner(); scheduleOverlay(); renderSheetSoon(); return;
  }
  if(NAV && navNearTap(x, y)) return; // Navigation: Lesezeichen am Weg (Gemerktes) antippen
  if(typeof frlTap==="function" && frlTap(x, y)) return; // Freunde (Profilbild) antippen → Liste von unten
  var lhit = LOCMK.filter(function(m){ return Math.hypot(m.x-x, m.y-y) < 20; })[0];
  if(!lhit && flTap(x, y)) return;
  if(lhit){ toast(lhit.alle && lhit.alle.length > 1 ? lhit.alle.map(atn).join(", ").replace(/, ([^,]*)$/, " und $1")+" sind hier" : atn(lhit.nm)+" war hier · "+locAgo(lhit.at), false); return; }
  if(TCMK.length && farTap(x, y)) return;
  if(CLMK.length && clTap(x, y)) return;
  var vhit = !isRO() && VIAMK.filter(function(m){ return Math.hypot(m.x-x, m.y-y) < 16; }).sort(function(a, b){ return Math.hypot(a.x-x, a.y-y) - Math.hypot(b.x-x, b.y-y); })[0];
  if(vhit){ openViaPop(vhit.li, vhit.vi); return; }
  // Ein- und Ausstieg einer ÖPNV-Etappe: Stationskarte mit „Navigieren“
  var rhit = !isRO() && RTMK.filter(function(m){ return Math.hypot(m.x-x, m.y-y) < 18; }).sort(function(a, b){ return Math.hypot(a.x-x, a.y-y) - Math.hypot(b.x-x, b.y-y); })[0];
  if(rhit){ rtStop(rhit.si, rhit.r); return; }
  var zsm = zsOn();
  if(zsm){ var zh = ZSMK.filter(function(m){ return Math.hypot(m.x-x, m.y-y) < 20; }).sort(function(a, b){ return Math.hypot(a.x-x, a.y-y) - Math.hypot(b.x-x, b.y-y); })[0];
    if(zh){ var zit = zsItems(zsm)[zh.i]; if(zit){ zsShow(zsm, zit); return; } } }
  var best = null, bd = 24, fz = farOn(), D = zsm || fz ? null : dayByKey(cur);
  function test(id, p, rad){ if(!hasLoc(p)) return; var q = pt(p), d = Math.hypot(q[0]-x, q[1]-y); if(d < Math.max(rad, bd) && (!best || d < bd)){ best = id; bd = d; } }
  if(D) mapDays().forEach(function(dk){ ord(dk).forEach(function(id){ test(id, P(id), 20); }); });
  if(!zsm && !fz) T().hotels.forEach(function(h){ test(h.id, h, 18); });
  if(!best && wishOn() && !isRO() && !zsm && !fz) mapWishes().forEach(function(w){ test(w.id, w, 16); });
  if(!best && D && !isRO() && tab==="day") slotAltsDay(cur).forEach(function(w){ test(w.id, w, 16); }); // Alternativen eines Platzhalters (Ringe)
  if(!best) PHMK.forEach(function(pid){ test(pid, P(pid), 14); });
  if(!best && layers.sub && !trRO()){ var sb = -1, sd = 16; TRANSIT.stations.forEach(function(st, si){ if(!stationOn(st)) return; var q = toS(st[1], st[2]), d = Math.hypot(q[0]-x, q[1]-y); if(d < sd){ sd = d; sb = si; } }); if(sb > -1){ select("sub:"+sb); return; } }
  if(!best && !trRO()){ var dh = dstAt(x, y); if(dh){ RTST = dh; select("rtst"); return; } }
  if(!best && layers.bike && map.getLayer("cb")){ var cbf = map.queryRenderedFeatures([[x-12, y-12], [x+12, y+12]], {layers:["cb"]})[0]; if(cbf){ select("cb:"+cbf.properties.id); cbLoad(); return; } }
  if(!best){ var pq = poiAt(x, y); if(pq){ poiSel = pq; sel = null; select("poi"); poiSel = pq; renderCard(); scheduleOverlay(); return; } }
  if(!best && (layers.nb || nbActive().length)){ var a = toW(x, y), n = nbAt(a[0], a[1]); if(n) best = "nb:"+n; }
  select(best);
  if(best && best.indexOf("nb:")!==0) revealPoint(P(best) || hotelById(best), 0, false);
}

/* ---------- Auswahl-Karte ---------- */
// Ort aus dem Tagesplan-Bereich (Plan/Gemerkt) geöffnet: Bereich klappt für die Ortskarte ein – Schließen führt genau dorthin zurück (Höhe, Reiter, Tag, Scrollstand; Regel VERLAUF, v806)
var SHRET = null;
function shRetSave(id){ SHRET = !desktop.matches && sheetState!=="min" ? Object.assign(mapSnap(), {lid:id}) : null; }
function shRetBack(){ var r = SHRET; SHRET = null; if(!r || desktop.matches || sheetState!=="min") return false;
  r.sel = null; select(null); mapRestore(r); return true; }
function select(id){
  // Platzhalter: eigene Platzhalter-Karte statt Ortskarte (Ferdinand 11.12.2026); von einer Alternative zurück in die Platzhalter-Karte
  if(id && typeof isSlot==="function" && isSlot(id)){ if(sel) select(null); slotOpen(id); return; }
  var sret = typeof SLOTRET!=="undefined" ? SLOTRET : ""; if(sret && (!id || (P(sret) && slotAlts(sret).indexOf(rootOf(id)) < 0))){ SLOTRET = ""; if(!id && P(sret)) setTimeout(function(){ if(!sel && !SLOTUI) slotOpen(sret); }, 0); }
  if(id && S.cur && T().places && T().places[id]) cxSeen(S.cur, id); if(EVRET && id!==EVRET.lid) EVRET = null; if(!id) SHRET = null; if(id!==sel) meRoute = false; if(id!=="poi") poiSel = null; poiRv = ""; sel = id; renderCard(); scheduleOverlay(); }
/* ---------- Tatsächliche Wege: Fußwege über OSM-Routing, U-Bahn entlang der Gleise ---------- */
var WALKC = {}, walkQ = [], walkBusy = 0;
try { WALKC = JSON.parse(lsGet("nyc-walk-cache")||"{}") || {}; } catch(e){ WALKC = {}; }
function wKey(a, b, v){ return (+a.la).toFixed(5)+","+(+a.lo).toFixed(5)+">"+(+b.la).toFixed(5)+","+(+b.lo).toFixed(5)+(v && v.length ? "|"+v.map(function(q){ return (+q[0]).toFixed(5)+","+(+q[1]).toFixed(5); }).join(";") : ""); }
/* Wegpunkte: gesetzte Punkte auf der Karte, die den Fußweg einer Etappe lenken (nicht im Tagesplan) */
// Wegpunkte einer ÖPNV-Etappe dem jeweils nächstgelegenen Fußweg (zur Station / von der Station) zuordnen
function viaForSegs(segs, vv){
  var out = segs.map(function(){ return []; });
  vv.forEach(function(q){ var p = {la:q[0], lo:q[1]}, best = -1, bc = Infinity;
    segs.forEach(function(sg, i){ var c = dist(sg[0], p) + dist(p, sg[1]) - dist(sg[0], sg[1]); if(c < bc){ bc = c; best = i; } });
    if(best > -1){ var a = segs[best][0], arr = out[best]; arr.push(q); arr.sort(function(x, y){ return dist(a, {la:x[0], lo:x[1]}) - dist(a, {la:y[0], lo:y[1]}); }); } });
  return out;
}
/* Wegpunkte hängen am Ziel der Etappe (Tag + Zielpunkt), nicht am Startpunkt: der Start wechselt
   (eigener Standort heute, erledigte Stopps werden übersprungen), die Wegpunkte sollen bleiben */
function viaKey(b){ return cur+"|>"+(b.id||"h"); }
function viaOld(V, b){ var pre = cur+"|", suf = ">"+(b.id||"h"); return Object.keys(V).filter(function(k){ return k.indexOf(pre)===0 && k.indexOf("|>")<0 && k.slice(-suf.length)===suf; }); }
function legVia(a, b){ var V = T().via || {}, v = V[viaKey(b)]; if(Array.isArray(v)) return v;
  var o = viaOld(V, b).filter(function(k){ return Array.isArray(V[k]) && V[k].length; })[0]; return o ? V[o] : []; }
/* Verkehrsmittel und gewählte Verbindung genauso am Ziel der Etappe speichern */
function legGet(f, b){ var V = T()[f] || {}, v = V[viaKey(b)]; if(v!==undefined) return v; var o = viaOld(V, b)[0]; return o ? V[o] : undefined; }
function legSet(f, b, v){ var t = T(); t[f] = t[f] || {}; viaOld(t[f], b).forEach(function(k){ delete t[f][k]; }); if(v===undefined || v===null) delete t[f][viaKey(b)]; else t[f][viaKey(b)] = v; save(); }
function setLegVia(a, b, v){ var t = T(); t.via = t.via || {}; viaOld(t.via, b).forEach(function(k){ delete t.via[k]; }); var k = viaKey(b); if(v && v.length) t.via[k] = v; else delete t.via[k]; save(); }
function addVia(a, b, q){
  var v = legVia(a, b).slice(), pts = [a].concat(v.map(function(x){ return {la:x[0], lo:x[1]}; }), [b]), best = 0, bc = Infinity;
  for(var i = 0; i < pts.length-1; i++){ var c = dist(pts[i], q) + dist(q, pts[i+1]) - dist(pts[i], pts[i+1]); if(c < bc){ bc = c; best = i; } }
  v.splice(best, 0, [+q.la.toFixed(6), +q.lo.toFixed(6)]); setLegVia(a, b, v);
}
function walkSave(){
  // nur feste Etappen dauerhaft merken (nicht die vom eigenen Standort), höchstens ca. 300 KB
  var keep = {}, size = 0, ks = Object.keys(WALKC).filter(function(k){ return WALKC[k] && WALKC[k].p && !WALKC[k].live; }).reverse();
  for(var i=0;i<ks.length;i++){ var v = JSON.stringify(WALKC[ks[i]]); if(size + v.length > 300000) break; size += v.length; keep[ks[i]] = WALKC[ks[i]]; }
  lsSet("nyc-walk-cache", JSON.stringify(keep));
}
function walkPump(){
  while(walkBusy < 2 && walkQ.length){
    var job = walkQ.shift(); walkBusy++;
    (function(job){
      // Weg mit Wegpunkten: jedes Teilstück einzeln berechnen (A→W1, W1→W2, …, Wn→B).
      // So darf der Weg am Wegpunkt umkehren, und jedes Teilstück wird für sich auf unsinnige Umwege geprüft.
      // Teilstücke werden einzeln gemerkt (wandert der eigene Standort, wird nur das erste neu berechnet).
      // Fehlt ein Teilstück (kein Weg, Dienst überlastet), wird nur dieses gerade gezeichnet – nicht die ganze Etappe.
      var pts = [job.a].concat((job.v||[]).map(function(q){ return {la:+q[0], lo:+q[1]}; }), [job.b]), parts = [];
      for(var i = 0; i < pts.length-1; i++) parts.push(segGet(pts[i], pts[i+1]).catch(function(){ return "ERR"; }));
      Promise.all(parts).then(function(rs){
        var out = [], d = 0, err = false, ok = 0;
        rs.forEach(function(rt, n){
          if(n) out.push([+(+pts[n].la).toFixed(5), +(+pts[n].lo).toFixed(5)]); // genau über den gesetzten Wegpunkt
          if(rt && rt!=="ERR"){ ok++; var c = rt.geometry.coordinates; for(var j=0;j<c.length;j++) out.push([+c[j][1].toFixed(5), +c[j][0].toFixed(5)]); d += rt.distance; }
          else { if(rt==="ERR") err = true; d += dist(pts[n], pts[n+1]); }
        });
        if(!ok && !err){ WALKC[job.k] = {p:null}; return; }
        if(!ok){ WALKC[job.k] = {fail:Date.now()}; return; }
        WALKC[job.k] = {p:out, d:Math.round(d), live:!!job.live, sv:3}; if(err) WALKC[job.k].retry = Date.now();
        LASTW[walkLastKey(job.b, job.v)] = {k:job.k, a:{la:+job.a.la, lo:+job.a.lo}};
        if(!job.live && !err) walkSave();
      }).catch(function(){ WALKC[job.k] = {fail:Date.now()}; })
        .then(function(){ walkBusy--; scheduleOverlay(); if(tab==="day") renderSheetSoon(); walkPump(); });
    })(job);
  }
}
var SEGW = {}, LASTW = {};
function walkLastKey(b, v){ return (+b.la).toFixed(5)+","+(+b.lo).toFixed(5)+"|"+(v||[]).map(function(q){ return (+q[0]).toFixed(5)+","+(+q[1]).toFixed(5); }).join(";"); }
function segGet(a, b){
  var k = [a.la, a.lo, b.la, b.lo].map(function(x){ return (+x).toFixed(5); }).join(","), c = SEGW[k];
  if(c) return Promise.resolve(c.rt || null);
  return walkRoute(a, b).then(function(rt){ SEGW[k] = rt ? {rt:{geometry:{coordinates:rt.geometry.coordinates}, distance:rt.distance}} : {none:1}; return rt; });
}
/* ein Teilstück zu Fuß; bei unsinnigem Umweg (ungünstig eingerastet, z. B. auf einem Parkweg ohne Zugang) andere Einrastpunkte probieren */
function walkRoute(a, b){
  if(dist(a, b) < 15) return Promise.resolve({geometry:{coordinates:[]}, distance:dist(a, b)});
  var u = OSRMF+"route/v1/driving/"+(+a.lo).toFixed(6)+","+(+a.la).toFixed(6)+";"+(+b.lo).toFixed(6)+","+(+b.la).toFixed(6)+"?overview=full&geometries=geojson&steps=true";
  return fetch(u).then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){
    var rt = j.routes && j.routes[0]; if(!rt || !rt.geometry) return null;
    // Punkt an einem Anleger rastet auf einer Fährlinie ein: der „Fußweg“ fährt dann mit der Fähre (z. B. Pier 79 → Battery Park City)
    if(ferryIn(rt)) return walkUnferry(a, b);
    if(walkAbsurd(a, b, rt.distance)) return walkResnap(a, b).then(function(r2){ return r2 && r2.distance < rt.distance ? r2 : rt; });
    return rt;
  });
}
function ferryIn(rt){ return (rt.legs||[]).some(function(l){ return (l.steps||[]).some(function(x){ return x.mode==="ferry" && x.distance > 0; }); }); }
// andere Einrastpunkte an beiden Enden probieren, kürzesten Weg ohne Fähre nehmen (keiner: gerade Linie statt Fährumweg)
function walkUnferry(a, b){
  function near(q){ return fetch(OSRMF+"nearest/v1/driving/"+(+q.lo).toFixed(6)+","+(+q.la).toFixed(6)+"?number=10").then(function(r){ return r.ok ? r.json() : null; })
    .then(function(j){ return (j && j.waypoints || []).filter(function(x){ return x.distance < 150; }).map(function(x){ return x.location; }).slice(1, 8); }).catch(function(){ return []; }); }
  function route(A, B){
    return fetch(OSRMF+"route/v1/driving/"+A[0].toFixed(6)+","+A[1].toFixed(6)+";"+B[0].toFixed(6)+","+B[1].toFixed(6)+"?overview=full&geometries=geojson&steps=true")
      .then(function(r){ return r.ok ? r.json() : null; }).then(function(j){ var rt = j && j.routes && j.routes[0]; if(!rt || ferryIn(rt)) return null;
        rt.distance += dist(a, {la:A[1], lo:A[0]}) + dist({la:B[1], lo:B[0]}, b); return rt; }).catch(function(){ return null; });
  }
  var A0 = [+a.lo, +a.la], B0 = [+b.lo, +b.la];
  // Anleger-Plattformen hängen oft nur über die Fähre am Wegenetz: auch Punkte 80/160 m Richtung Ziel probieren
  function toward(p, q, m){ var d = dist(p, q); if(d < m*1.5) return []; var t = m/d; return [[+p.lo + (q.lo - p.lo)*t, +p.la + (q.la - p.la)*t]]; }
  return Promise.all([near(a), near(b)]).then(function(ns){
    var ca = ns[0].concat(toward(a, b, 80), toward(a, b, 160)), cb = ns[1].concat(toward(b, a, 80), toward(b, a, 160));
    return Promise.all(ca.map(function(L){ return route(L, B0); }).concat(cb.map(function(L){ return route(A0, L); })));
  }).then(function(rs){ return rs.filter(Boolean).sort(function(x, y){ return x.distance - y.distance; })[0] || null; }).catch(function(){ return null; });
}
function walkAbsurd(a, b, d){ var s = dist(a, b); return d > 1.8*s + 300; }
var OSRMF = "https://routing.openstreetmap.de/routed-foot/";
function walkResnap(a, b){
  function near(q){ return fetch(OSRMF+"nearest/v1/driving/"+(+q.lo).toFixed(6)+","+(+q.la).toFixed(6)+"?number=4").then(function(r){ return r.ok ? r.json() : null; })
    .then(function(j){ var w = (j && j.waypoints || []).filter(function(x){ return x.distance < 120; }).map(function(x){ return x.location; }); return w.length ? w : [[q.lo, q.la]]; }).catch(function(){ return [[q.lo, q.la]]; }); }
  return Promise.all([near(a), near(b)]).then(function(ns){
    var jobs = [];
    ns[0].slice(0, 3).forEach(function(A){ ns[1].slice(0, 3).forEach(function(B){
      jobs.push(fetch(OSRMF+"route/v1/driving/"+A[0].toFixed(6)+","+A[1].toFixed(6)+";"+B[0].toFixed(6)+","+B[1].toFixed(6)+"?overview=full&geometries=geojson")
        .then(function(r){ return r.ok ? r.json() : null; }).then(function(j){ var rt = j && j.routes && j.routes[0]; if(!rt) return null;
          // Abstand vom eigentlichen Punkt zum Einrastpunkt mitzählen
          rt.distance += dist(a, {la:A[1], lo:A[0]}) + dist({la:B[1], lo:B[0]}, b); return rt; }).catch(function(){ return null; }));
    }); });
    return Promise.all(jobs);
  }).then(function(rs){ return rs.filter(Boolean).sort(function(x, y){ return x.distance - y.distance; })[0] || null; });
}
var rsTimer = null;
function renderSheetSoon(){ clearTimeout(rsTimer); rsTimer = setTimeout(function(){ var ae = document.activeElement; if(ae && /INPUT|TEXTAREA|SELECT/.test(ae.tagName)) return; var y = document.querySelector(".body"), st = y ? y.scrollTop : 0; renderSheet(); if(y){ var y2 = document.querySelector(".body"); if(y2) y2.scrollTop = st; } }, 400); }
/* Wegpunkte, an denen man heute schon vorbeigekommen ist (bis 45 m), zählen für den Weg ab dem eigenen Standort nicht mehr
   (sonst führt die Route zurück zu einem Wegpunkt hinter einem). Gemerkt je Tag auf dem Gerät. */
var PASSV = (function(){ try { var o = JSON.parse(lsGet("rp-passv")||"{}") || {}; return o.day===todayKeySafe() ? o : {day:todayKeySafe(), v:{}}; } catch(e){ return {day:"", v:{}}; } })();
function todayKeySafe(){ return todayKey(); }   // bis 31.12.2026 Datum in New York: in Europa galt bis 6 Uhr früh noch der Vortag
function viaAhead(a, b, v){
  v = v || []; if(!v.length || !a || !(a.id==="me" || a===me)) return v;
  var k = todayKeySafe(); if(PASSV.day!==k) PASSV = {day:k, v:{}};
  var ch = false, last = -1;
  v.forEach(function(q, i){ var key = (+q[0]).toFixed(5)+","+(+q[1]).toFixed(5);
    if(!PASSV.v[key] && dist(a, {la:+q[0], lo:+q[1]}) < 45){ PASSV.v[key] = 1; ch = true; }
    if(PASSV.v[key]) last = i; });
  if(ch) try { lsSet("rp-passv", JSON.stringify(PASSV)); } catch(e){}
  return last > -1 ? v.slice(last + 1) : v;
}
function walkPath(a, b, v){
  v = viaAhead(a, b, v || []); var direct = [a].concat(v.map(function(q){ return {la:q[0], lo:q[1]}; }), [b]);
  if(!v.length && dist(a, b) < 40) return [a, b];
  var k = wKey(a, b, v), c = WALKC[k];
  // ältere gespeicherte Wege mit unsinnigem Umweg einmal neu berechnen (mit besserem Einrasten)
  // (sv 3: auch gemerkte Umwege über eine Fährlinie, s. walkUnferry)
  if(c && c.p && (c.sv||0) < 3 && ((!c.sv && v.length) || walkAbsurd(a, b, c.d || 0))){ c.sv = 3; walkQ.push({k:k, a:a, b:b, v:v, live:!!c.live}); setTimeout(walkPump, 0); }
  if(c && c.p && c.retry && Date.now() - c.retry > 45000){ c.retry = Date.now(); walkQ.push({k:k, a:a, b:b, v:v, live:!!c.live}); setTimeout(walkPump, 0); }
  if(c && c.p){ var pts = c.p.map(function(q){ return {la:q[0], lo:q[1]}; }); pts.unshift(a); pts.push(b); return pts; }
  // wird gerade neu berechnet (z. B. eigener Standort hat sich bewegt): letzten Weg zum selben Ziel zeigen statt Luftlinie –
  // nur wenn er fast am selben Punkt begann (sonst z. B. nach neuem Stopp davor ein Weg von ganz woanders)
  var lw = LASTW[walkLastKey(b, v)], lc = lw && lw.k!==k && dist(lw.a, a) < 300 && WALKC[lw.k];
  if(lc && lc.p && (!c || c.pend)){ if(!c){ WALKC[k] = {pend:1}; walkQ.push({k:k, a:a, b:b, v:v, live:a.id==="me" || b.id==="me" || a===me}); setTimeout(walkPump, 0); }
    var lp = lc.p.map(function(q){ return {la:q[0], lo:q[1]}; }); lp.unshift(a); lp.push(b); return lp; }
  if(c && (c.p===null || (c.fail && Date.now()-c.fail < 60000))) return direct;
  if(!c || c.fail){ WALKC[k] = {pend:1}; walkQ.push({k:k, a:a, b:b, v:v, live:a.id==="me" || b.id==="me" || a===me}); setTimeout(walkPump, 0); }
  return direct;
}
function walkDist(a, b, v){ var c = WALKC[wKey(a, b, viaAhead(a, b, v || []))]; return c && c.d ? c.d : null; }
var SHAPES = null, RIDEC = {};
function shapesFor(name){
  if(!SHAPES){ SHAPES = {}; TRANSIT.subway.forEach(function(t){ SHAPES[t.r] = (SHAPES[t.r]||[]).concat(t.l.map(decPts)); }); }
  return SHAPES[name] || SHAPES[name.replace(/X$/,"")] || [];
}
function ridePath(l){
  if(isExt(l.r)) return EXTGEO[l.r+":"+l.stops.join(",")] || l.stops.map(stLL);
  if(isFerry(l.r)) return ferryRidePath(l);
  var k = l.r+":"+l.stops.join(","); if(RIDEC[k]) return RIDEC[k];
  var straight = l.stops.map(stLL), A = NET.s[l.stops[0]], B = NET.s[l.stops[l.stops.length-1]], best = null;
  var sl = 0; for(var i=1;i<l.stops.length;i++){ var p1 = NET.s[l.stops[i-1]], p2 = NET.s[l.stops[i]]; sl += Math.hypot(p1[1]-p2[1], p1[2]-p2[2]); }
  function proj(sh, X, Y){
    var bd = 1e9, bi = -1, bt = 0;
    for(var j=0;j<sh.length-1;j++){
      var ax = sh[j][0], ay = sh[j][1], dx = sh[j+1][0]-ax, dy = sh[j+1][1]-ay, L = dx*dx+dy*dy, t = L ? Math.max(0, Math.min(1, ((X-ax)*dx+(Y-ay)*dy)/L)) : 0;
      var d = Math.hypot(ax+t*dx-X, ay+t*dy-Y); if(d < bd){ bd = d; bi = j; bt = t; }
    }
    return {d:bd, i:bi, t:bt, x: bi<0?0:sh[bi][0]+bt*(sh[bi+1][0]-sh[bi][0]), y: bi<0?0:sh[bi][1]+bt*(sh[bi+1][1]-sh[bi][1])};
  }
  shapesFor(NET.r[l.r][0]).forEach(function(sh){
    if(sh.length < 2) return;
    var pa = proj(sh, A[1], A[2]), pb = proj(sh, B[1], B[2]);
    if(pa.d > 200 || pb.d > 200 || (pa.i===pb.i && pa.t===pb.t)) return;
    var fwd = pa.i < pb.i || (pa.i===pb.i && pa.t < pb.t), seg = [[pa.x, pa.y]];
    if(fwd){ for(var j=pa.i+1;j<=pb.i;j++) seg.push(sh[j]); }
    else { for(var j2=pa.i;j2>pb.i;j2--) seg.push(sh[j2]); }
    seg.push([pb.x, pb.y]);
    var len = 0; for(var m=1;m<seg.length;m++) len += Math.hypot(seg[m][0]-seg[m-1][0], seg[m][1]-seg[m-1][1]);
    if(len > sl*1.8 + 300) return;
    var sc = pa.d + pb.d + Math.abs(len - sl)*.2;
    if(!best || sc < best.sc) best = {sc:sc, seg:seg};
  });
  var out = best ? best.seg.map(function(q){ return llW(q[0], q[1]); }) : straight;
  if(best){ out.unshift(straight[0]); out.push(straight[straight.length-1]); }
  RIDEC[k] = out; return out;
}
/* Fähren fahren übers Wasser: Weg entlang der Fährlinien aus den OpenStreetMap-Kacheln statt Luftlinie.
   Gefundene Wege werden auf dem Gerät gemerkt; fehlt einer noch, wird neu gesucht, sobald weitere Kacheln geladen sind. */
var FERRYP = (function(){ try { return JSON.parse(lsGet("rp-ferry-paths")||"{}") || {}; } catch(e){ return {}; } })(), ferryMiss = false, ferryNF = -1, FERRYG = null, ferrySaveT = null;
var ferryGeoSrc = function(){
  try {
    if(!map) return [];
    var srcs = map.getStyle().sources, src = null; Object.keys(srcs).forEach(function(k){ if(!src && srcs[k].type==="vector") src = k; });
    if(!src) return [];
    return map.querySourceFeatures(src, {sourceLayer:"transportation", filter:["==",["get","class"],"ferry"]}).map(function(f){ return f.geometry; });
  } catch(e){ return []; }
};
function hPush(h, it){ h.push(it); var i = h.length-1; while(i > 0){ var p = (i-1)>>1; if(h[p][0] <= h[i][0]) break; var t = h[p]; h[p] = h[i]; h[i] = t; i = p; } }
function hPop(h){ var top = h[0], last = h.pop(); if(h.length){ h[0] = last; var i = 0; for(;;){ var l = 2*i+1, r = l+1, m = i; if(l < h.length && h[l][0] < h[m][0]) m = l; if(r < h.length && h[r][0] < h[m][0]) m = r; if(m===i) break; var t = h[m]; h[m] = h[i]; h[i] = t; i = m; } } return top; }
function ferryGraph(){
  var gs = ferryGeoSrc(); if(FERRYG && FERRYG.n===gs.length) return FERRYG;
  var nodes = [], adj = [], grid = {}, G = 0.0004;
  function nid(lo, la){
    var gx = Math.floor(lo/G), gy = Math.floor(la/G), p = {la:la, lo:lo};
    for(var dx = -1; dx <= 1; dx++) for(var dy = -1; dy <= 1; dy++){ var c = grid[(gx+dx)+","+(gy+dy)]; if(c) for(var i = 0; i < c.length; i++) if(dist(nodes[c[i]], p) < 20) return c[i]; }
    var id = nodes.length; nodes.push(p); adj.push([]); (grid[gx+","+gy] = grid[gx+","+gy] || []).push(id); return id;
  }
  function line(cs){ var pv = -1; (cs||[]).forEach(function(c){ var n = nid(c[0], c[1]); if(pv > -1 && pv!==n){ var d = dist(nodes[pv], nodes[n]); adj[pv].push([n, d]); adj[n].push([pv, d]); } pv = n; }); }
  gs.forEach(function(g){ if(!g) return; if(g.type==="LineString") line(g.coordinates); else if(g.type==="MultiLineString") g.coordinates.forEach(line); });
  return (FERRYG = {n:gs.length, nodes:nodes, adj:adj});
}
function ferryWater(A, B){
  var G = ferryGraph(); if(G.nodes.length < 2) return null;
  var R = 700, best = {}, prev = {}, heap = [], endN = {}, eb = Infinity, ei = -1;
  G.nodes.forEach(function(q, i){ if(!G.adj[i].length) return; var da = dist(q, A), db = dist(q, B);
    if(da < R){ best[i] = da*3; prev[i] = -1; hPush(heap, [da*3, i]); } if(db < R) endN[i] = db*3; });
  while(heap.length){
    var it = hPop(heap), c = it[0], n = it[1]; if(c > best[n] || c >= eb) continue;
    if(endN[n]!==undefined && c + endN[n] < eb){ eb = c + endN[n]; ei = n; }
    G.adj[n].forEach(function(e){ var c2 = c + e[1]; if(best[e[0]]===undefined || c2 < best[e[0]]){ best[e[0]] = c2; prev[e[0]] = n; hPush(heap, [c2, e[0]]); } });
  }
  if(ei < 0 || eb > dist(A, B)*3 + 3000) return null;
  var out = []; for(var n2 = ei; n2!==-1; n2 = prev[n2]) out.push(G.nodes[n2]); out.reverse();
  return out;
}
function ferryRidePath(l){
  var k = l.r+":"+l.stops.join(","); if(RIDEC[k]) return RIDEC[k];
  var out = [stLL(l.stops[0])], miss = false;
  for(var i = 1; i < l.stops.length; i++){
    var A = stLL(l.stops[i-1]), B = stLL(l.stops[i]), na = NET.s[l.stops[i-1]][0], nb = NET.s[l.stops[i]][0], pk = na+">"+nb, p = FERRYP[pk];
    if(!p && FERRYP[nb+">"+na]) p = FERRYP[nb+">"+na].slice().reverse();
    if(!p){ var w = ferryWater(A, B); if(w){ p = FERRYP[pk] = w.map(function(q){ return [+q.la.toFixed(5), +q.lo.toFixed(5)]; });
      clearTimeout(ferrySaveT); ferrySaveT = setTimeout(function(){ try { lsSet("rp-ferry-paths", JSON.stringify(FERRYP)); } catch(e){} }, 1500); } }
    if(p) p.forEach(function(q){ out.push({la:q[0], lo:q[1]}); }); else miss = true;
    out.push(B);
  }
  if(miss) ferryMiss = true; else RIDEC[k] = out;
  return out;
}
function ferryRetry(){ if(!ferryMiss) return; var n = ferryGeoSrc().length; if(n===ferryNF) return; ferryNF = n; ferryMiss = false; scheduleOverlay(); }
// Weg vom Standort: ist es die nächste Etappe des Tages, die dort gewählte Verbindung verwenden
function meRouteFor(p){
  var pr = dayLegs(cur).filter(function(x){ return x[1]===p && x[0] && x[0].id==="me"; })[0];
  return pr ? legRoute(pr[0], p, cur) : transit(me, p, todayKey());
}
function drawMeRoute(){
  if(isRO()) return "";
  if(!meRoute || !me || !sel || !P(sel) || !hasLoc(P(sel))) return "";
  var p = P(sel);
  // Etappe ist schon Teil des Tagesplans: dort mit der gewählten Verbindung gezeichnet – keine zweite Route
  if(layers.route && dayLegs(cur).some(function(pr){ return pr[1]===p && (pr[0]===me || pr[0].id==="me"); })) return "";
  var r = meRouteFor(p), s = "", at = me;
  function seg(ll, color, dash, w){
    var dd = ll.map(function(q,j){ var z = pt(q); return (j?"L":"M")+f1(z[0])+" "+f1(z[1]); }).join("");
    s += "<path d=\""+dd+"\" stroke=\"var(--land)\" stroke-width=\""+(w+OV.rt.case)+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\"/>";
    s += "<path d=\""+dd+"\" stroke=\""+color+"\" stroke-width=\""+w+"\" stroke-linecap=\"round\" stroke-linejoin=\"round\" fill=\"none\""+(dash?" stroke-dasharray=\""+dash+"\"":"")+"/>";
  }
  r.legs.forEach(function(l){
    if(l.t==="walk"){ var to = l.to==="Ziel" ? p : stLL(l.st); seg(walkPath(at, to, l.vv), "#007AFF", "1 6", OV.rt.walk); at = to; }
    else if(l.t==="xfer"){ var tx = stLL(l.to); seg([at, tx], "#007AFF", "1 6", OV.rt.walk); at = tx; }
    else if(l.t==="ride"){ var ll = l.stops.map(stLL); seg(ridePath(l), NET.r[l.r][1], "", OV.rt.ride); at = ll[ll.length-1];
      var m = pt(ll[Math.floor(ll.length/2)]), rr = NET.r[l.r];
      s += lineBadge(m, l.r);
      [l.from, l.to].forEach(function(si){ var z = pt(stLL(si)); s += "<text class=\"stn\" x=\""+f1(z[0]+8)+"\" y=\""+f1(z[1]-8)+"\">"+esc(NET.s[si][0])+"</text>"; });
    }
  });
  return s;
}
function hotelById(id){ return T().hotels.filter(function(h){ return h.id===id; })[0]; }
function nearStation(p){
  var best = null;
  TRANSIT.stations.forEach(function(st){ var d = dist(p, {la:LAT0 - st[2]/KM, lo:st[1]/(COS*KM) - 74}); if(!best || d < best.d) best = {st:st, d:d}; });
  return best && best.d < 900 ? best : null;
}
function bullets(code){
  var lines = code.indexOf("·")>-1 ? code.split("·") : code.split("");
  return lines.map(function(r){ var c = LINECOL[r] || ["#808183","#fff"]; return "<span class=\"bul\" style=\"background:"+c[0]+";color:"+c[1]+"\">"+esc(r)+"</span>"; }).join("");
}
var JMNOTE = ic("edit", "jmi");
var JMPH = ic("camera", "jmi");
var TICSUB = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"5\" y=\"2.5\" width=\"10\" height=\"12\" rx=\"3\"/><path d=\"M5 9h10M7.5 17.5l1-3M12.5 17.5l-1-3\"/><circle cx=\"8\" cy=\"11.8\" r=\".7\" fill=\"currentColor\"/><circle cx=\"12\" cy=\"11.8\" r=\".7\" fill=\"currentColor\"/></svg>";
var TICBUS = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"4\" y=\"3\" width=\"12\" height=\"12\" rx=\"2.5\"/><path d=\"M4 9.5h12M6.5 17v-2M13.5 17v-2\"/><circle cx=\"7\" cy=\"12.3\" r=\".7\" fill=\"currentColor\"/><circle cx=\"13\" cy=\"12.3\" r=\".7\" fill=\"currentColor\"/></svg>";
/* ÖPNV in der Karte eines Ortes: eingeklappt nur eine Zeile, ausgeklappt Stationen, Linien und Abfahrten */
var trOpen = false, trFor = null;
function stationLine(p){
  if(isViewer()) return ""; // Beobachter: keine öffentlichen Verkehrsmittel; im eigenen Ansichtsmodus schon (Ferdinand 08.12.)
  var key = p.id || (p.la+","+p.lo); if(trFor!==key){ trFor = key; trOpen = false; }
  var full = stationLineFull(p); if(!full) return "";
  var x = nearStation(p);
  var sum = x ? esc(x.st[0])+" · "+fmtDist(x.d) : "Busse in der Nähe";
  return "<div class=\"trbox"+(trOpen?" open":"")+"\"><button type=\"button\" class=\"trsum\" data-act=\"tropen\" aria-expanded=\""+trOpen+"\"><span class=\"tic\">"+TICSUB+"</span><span class=\"trt\"><b>ÖPNV</b> · "+sum+"</span>"+CHEV+"</button>"+(trOpen ? "<div class=\"trbody\">"+full+"</div>" : "")+"</div>";
}
function stationLineFull(p){
  var x = nearStation(p); if(!x) return busLine(p);
  var sis = []; NET.s.forEach(function(s2, i){ if(Math.hypot(s2[1]-x.st[1], s2[2]-x.st[2]) < 150) sis.push(i); });
  var si = sis.join(","), open = !!depOpen[si], bd = sis.length ? 0 : 1e9, sti = TRANSIT.stations.indexOf(x.st);
  return "<p class=\"tline\"><span class=\"tic\" title=\"Nächste U-Bahn\" aria-label=\"Nächste U-Bahn\">"+TICSUB+"</span><span class=\"tlx\"><b>"+esc(x.st[0])+"</b> "+bullets(x.st[3])+" <span class=\"tdist\">· "+fmtDist(x.d)+"</span> <button type=\"button\" class=\"tdet\" data-act=\"depopen\" data-st=\""+si+"\" aria-expanded=\""+open+"\">"+(open?"Abfahrten ausblenden":"Abfahrten")+"</button>"+(sti > -1 ? " <button type=\"button\" class=\"tdet tnav\" data-act=\"navsub\" data-sub=\""+sti+"\">"+NAVGOICO+"Hinlaufen</button>" : "")+"</span></p>"+(open && sis.length ? stationDeps(sis) : "")+busLine(p);
}
function busLine(p){
  if(!hasLoc(p)) return "";
  if(!busReady){ if(inNYC(p)) nycNeed(); return ""; }
  var x0 = wx(p.lo), y0 = wy(p.la), near = [];
  for(var i=NS0;i<NET.s.length;i++){ var d = Math.hypot(NET.s[i][1]-x0, NET.s[i][2]-y0); if(d < 250) near.push([i, d]); }
  if(!near.length) return "";
  near.sort(function(a, b){ return a[1]-b[1]; });
  var sis = near.slice(0, 8).map(function(q){ return q[0]; }), key = "b"+sis.join(","), open = !!depOpen[key];
  var routes = {}; sis.forEach(function(si){ (NETOUT || (netInit(), NETOUT))[si].forEach(function(ei){ if(ei >= 0) routes[NET.e[ei][2]] = 1; }); });
  var rl = Object.keys(routes).map(Number).sort(function(a, b){ return NET.r[a][0] < NET.r[b][0] ? -1 : 1; });
  if(!rl.length) return "";
  return "<p class=\"tline\"><span class=\"tic\" title=\"Busse in der Nähe\" aria-label=\"Busse in der Nähe\">"+TICBUS+"</span><span class=\"tlx\">"+rl.slice(0, 8).map(lineBul).join(" ")+(rl.length>8?" …":"")+" <span class=\"tdist\">· "+fmtDist(near[0][1])+"</span> <button type=\"button\" class=\"tdet\" data-act=\"depopen\" data-st=\""+key+"\" aria-expanded=\""+open+"\">"+(open?"Abfahrten ausblenden":"Abfahrten")+"</button></span></p>"+(open ? stationDeps(sis) : "");
}
var depOpen = {};
/* ---------- Orte aus der Karte (OpenStreetMap) ---------- */
var POIGROUPS = [
  ["essen","Restaurants","#D08A45",["restaurant","fast_food","food_court"]],
  ["cafe","Cafés & Bäcker","#A07D5E",["cafe","bakery","ice_cream","confectionery","pastry"]],
  ["bar","Bars & Pubs","#B66C86",["bar","beer","pub","biergarten","nightclub"]],
  ["kultur","Museen & Kultur","#8C78AE",["museum","art_gallery","gallery","theatre","cinema","music","arts_centre","library"]],
  ["sight","Sehenswertes","#6F74A8",["attraction","monument","memorial","castle","viewpoint","place_of_worship","landmark"]],
  ["park","Parks","#5E9970",["park","garden","zoo","playground"]],
  ["food","Lebensmittel & Märkte","#4F948A",["grocery","supermarket","marketplace","convenience","greengrocer","deli","delicatessen","butcher","cheese","seafood","health_food","organic","farm","bakery_shop"]],
  ["shop","Shopping","#5B8DB8",["shop","clothing_store","books","jewelry","gift","shoes","department_store","mall","art","music_shop","fashion","boutique","chocolate","alcohol_shop","bag","toys","perfumery","cosmetics"]]
];
var POICLASS = {}; POIGROUPS.forEach(function(g){ g[3].forEach(function(c){ POICLASS[c] = g[0]==="food" ? "shop" : g[0]; }); });
var FOODSUB = POIGROUPS.filter(function(g){ return g[0]==="food"; })[0][3];
var POISUB = {supermarket:"Supermarkt",convenience:"Kleiner Laden / Bodega",greengrocer:"Obst & Gemüse",deli:"Feinkost / Deli",delicatessen:"Feinkost",butcher:"Metzgerei",cheese:"Käseladen",seafood:"Fischladen",health_food:"Bioladen",organic:"Bioladen",farm:"Hofladen",marketplace:"Markt",grocery:"Lebensmittel",restaurant:"Restaurant",fast_food:"Imbiss",food_court:"Food Court",cafe:"Café",bakery:"Bäckerei",ice_cream:"Eisdiele",confectionery:"Süßwaren",pastry:"Konditorei",bar:"Bar",pub:"Pub",biergarten:"Biergarten",nightclub:"Club",museum:"Museum",art_gallery:"Galerie",gallery:"Galerie",theatre:"Theater",cinema:"Kino",music:"Musik",arts_centre:"Kulturzentrum",library:"Bibliothek",attraction:"Sehenswürdigkeit",monument:"Denkmal",memorial:"Gedenkort",castle:"Burg",viewpoint:"Aussichtspunkt",place_of_worship:"Kirche/Gotteshaus",park:"Park",garden:"Garten",zoo:"Zoo",playground:"Spielplatz",clothing:"Mode",clothes:"Mode",grocery:"Lebensmittel",supermarket:"Supermarkt",books:"Buchladen",jewelry:"Schmuck",gift:"Geschenke",shoes:"Schuhe",department_store:"Kaufhaus",mall:"Einkaufszentrum",marketplace:"Markt",chocolate:"Schokolade",cosmetics:"Kosmetik",perfumery:"Parfümerie"};
var poiOn = lsGet("nyc-l-poi")==="1", poiOff = {}, poiSel = null;
try { poiOff = JSON.parse(lsGet("nyc-poi-off")||'{"shop":1}') || {}; } catch(e){ poiOff = {shop:1}; }
function poiClasses(){ var a = []; POIGROUPS.forEach(function(g){ if(!poiOff[g[0]]) a = a.concat(g[3]); }); return a; }
function nbGeom(){
  var on = {}; nbActive().forEach(function(n){ on[n] = 1; });
  var polys = [];
  GEO.nb.features.forEach(function(f){ if(on[f.properties.n]) polys = polys.concat(f.geometry.coordinates); });
  return polys.length ? {type:"Feature", properties:{}, geometry:{type:"MultiPolygon", coordinates:polys}} : null;
}
function poiFilter(grey){
  var c = poiClasses(), foodOn = !poiOff.food, g = nbGeom();
  // Lebensmittel stecken teils nur in der Unterklasse (z. B. class=shop, subclass=supermarket)
  var f = ["all", ["has","name"], ["any", ["in", ["get","class"], ["literal", c.length ? c : ["-"]]], foodOn ? ["in", ["coalesce",["get","subclass"],""], ["literal", FOODSUB]] : false]];
  if(!foodOn) f.push(["!", ["in", ["coalesce",["get","subclass"],""], ["literal", FOODSUB]]]);
  if(g) f.push(grey ? ["!", ["within", g]] : ["within", g]);
  else if(grey) f.push(false);
  return f;
}
/* Fähren: Linien und Anleger aus den OpenStreetMap-Kacheln */
var FERRYC = OV.col.ferry;
function addFerryLayers(){
  var srcs = map.getStyle().sources, src = null; Object.keys(srcs).forEach(function(k){ if(!src && srcs[k].type==="vector") src = k; });
  if(!src) return;
  var vis = layers.ferry && !trRO() ? "visible" : "none";
  try {
    map.addLayer({id:"ferry-line", type:"line", source:src, minzoom:MZ.ferry, "source-layer":"transportation", filter:["==",["get","class"],"ferry"],
      paint:{"line-color":FERRYC, "line-width":ovZ(OV.w.ferry), "line-opacity":OV.op.ferry}, layout:ovLay(vis)}, ovBelow());
    map.addLayer({id:"ferry-term", type:"circle", source:src, "source-layer":"poi", minzoom:11, filter:["any",["==",["get","class"],"ferry_terminal"],["==",["get","subclass"],"ferry_terminal"]],
      paint:{"circle-color":FERRYC, "circle-radius":["interpolate",["linear"],["zoom"],11,3,16,6], "circle-stroke-color":"#fff", "circle-stroke-width":1.5}, layout:{visibility:vis}});
    if(map.getStyle().glyphs) map.addLayer({id:"ferry-lbl", type:"symbol", source:src, "source-layer":"poi", minzoom:12.5, filter:["any",["==",["get","class"],"ferry_terminal"],["==",["get","subclass"],"ferry_terminal"]],
      layout:{visibility:vis, "text-field":["concat","⛴ ",["coalesce",["get","name:latin"],["get","name"]]], "text-font":["Noto Sans Regular"], "text-size":11, "text-anchor":"top", "text-offset":[0,.8], "text-max-width":9, "text-optional":true},
      paint:{"text-color":FERRYC, "text-halo-color":isDark()?"#2C2B28":"#ffffff", "text-halo-width":1.4}});
  } catch(e){}
}
/* Orte der Grundkarte wie Apple Karten: gedämpfter Kreis mit Kategorie-Symbol, Kollisionsprüfung statt Überdecken (Abstand je Zoom),
   weit draußen nur Sehenswertes/Museen/Parks, Name in Kategoriefarbe erst ab Zoom 16.
   Speicher (iPhone): nur ein Bild je Gruppe und Farbschema (pi|Gruppe|d/l|g, beim Anlegen gezeichnet) – Namen als Kartentext (Glyphen), NIE ein Bild je Ort
   (v524 zeichnete je Name ein Bild → Tausende Bilder beim Hineinzoomen, Absturz). */
var POIR = 9.5, POIMIN = 14, POIFAM = {sight:1, kultur:1, park:1};
function poiGrp(){ // Ausdruck: Kartenklasse → Gruppe
  var m = ["match", ["get","class"]]; POIGROUPS.forEach(function(g){ if(g[0]!=="food") m.push(g[3], g[0]); }); m.push("sight");
  return ["case", ["in", ["coalesce",["get","subclass"],""], ["literal", FOODSUB]], "food", m];
}
var POIRK = ["coalesce", ["to-number", ["get","rank"]], 99];
function poiZoomF(base){ // weit draußen nur Sehenswertes/Museen/Parks (ohne Kirchen), ab z14 alle – wie viele, regelt die Kollisionsprüfung
  return zStep(base, [[13, ["all", ["in", poiGrp(), ["literal", Object.keys(POIFAM)]], ["!=", ["get","subclass"], "place_of_worship"]]], [POIMIN, null]]);
}
function poiCol(grp){ var g = POIGROUPS.filter(function(x){ return x[0]===grp; })[0]; return g ? g[2] : "#8a949e"; }
function poiImg(id){
  if(!/^pi\|/.test(id)) return false;
  var p = id.split("|"), grp = p[1], dark = p[2]==="d", grey = p[3]==="g", col = grey ? (dark ? "#55626e" : "#aab3bb") : poiCol(grp), R = POIR;
  mkImg(id, 2*R + 4, 2*R + 5, function(g, x, cy){ cy -= .5;
    g.save(); g.globalAlpha = .28; g.beginPath(); g.arc(x, cy + .9, R + .6, 0, 7); g.fillStyle = "#06090d"; g.fill(); g.restore();
    g.beginPath(); g.arc(x, cy, R + .9, 0, 7); g.fillStyle = dark ? "rgba(20,28,36,.9)" : "#fff"; g.fill();
    g.beginPath(); g.arc(x, cy, R, 0, 7); g.fillStyle = mkCol(col); g.fill();
    mkIcon(g, grp==="food" ? "shop" : grp, x, cy, R*1.12, "#fff"); });
  return true;
}
function poiTxt(){ // Name als Kartentext (Glyphen der Grundkarte) erst ab Zoom 16, optional: hat er keinen Platz, bleibt das Symbol
  return {"text-field":["step", ["zoom"], "", 16, ["coalesce",["get","name:latin"],["get","name"],""]], "text-font":["Noto Sans Bold"], "text-size":11,
    "text-anchor":"left", "text-offset":[1.05, 0], "text-justify":"left", "text-max-width":9, "text-optional":true, "text-padding":2}; }
function addPoiLayers(){
  var srcs = map.getStyle().sources, src = null;
  Object.keys(srcs).forEach(function(k){ if(!src && srcs[k].type==="vector") src = k; });
  if(!src) return;
  var d = isDark() ? "d" : "l", gl = !!map.getStyle().glyphs;
  POIGROUPS.forEach(function(g){ poiImg("pi|"+g[0]+"|"+d+"|"); poiImg("pi|"+g[0]+"|"+d+"|g"); }); // alle Bilder vorab (≤ 16 Stück)
  var tcol = ["match", poiGrp()]; POIGROUPS.forEach(function(g){ tcol.push(g[0], g[2]); }); tcol.push("#8a949e");
  var lay = function(grey){ var o = {visibility: poiOn ? "visible" : "none", "icon-image":["concat", "pi|", poiGrp(), "|"+d+"|"+(grey ? "g" : "")],
    "icon-size":["interpolate", ["linear"], ["zoom"], 13, .82, 15, .92, 16, 1], "icon-allow-overlap":false, "icon-padding":["step", ["zoom"], 26, 14, 20, 15, 12, 16, 4],
    "symbol-sort-key":["+", POIRK, ["case", ["==", ["get","subclass"], "place_of_worship"], 300, ["in", poiGrp(), ["literal", Object.keys(POIFAM)]], 0, 20]],
    "icon-rotation-alignment":"viewport", "icon-pitch-alignment":"viewport"};
    if(gl) Object.assign(o, poiTxt());
    return o; };
  var paint = function(grey){ return {"text-color": grey ? (isDark() ? "#7d8994" : "#8d969e") : tcol, "text-halo-color": isDark() ? "rgba(17,26,34,.9)" : "rgba(255,255,255,.95)", "text-halo-width":1.4}; };
  map.addLayer({id:"poi-dot-g", type:"symbol", source:src, "source-layer":"poi", minzoom:13, filter:poiZoomF(poiFilter(true)), layout:lay(true), paint:gl ? paint(true) : {}});
  map.addLayer({id:"poi-dot", type:"symbol", source:src, "source-layer":"poi", minzoom:13, filter:poiZoomF(poiFilter()), layout:lay(false), paint:gl ? paint(false) : {}});
}
function applyPoi(){
  $("lPoi").checked = poiOn; renderPoiCats(); renderWishCats();
  if(!mapReady || !map.getLayer("poi-dot")) return;
  ["poi-dot","poi-lbl","poi-dot-g","poi-lbl-g"].forEach(function(l){ if(!map.getLayer(l)) return; map.setLayoutProperty(l, "visibility", poiOn ? "visible" : "none"); map.setFilter(l, poiZoomF(poiFilter(/-g$/.test(l)))); });
}
var lcatOpen = {wish:false, poi:false};
var IFILT = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3 5h14l-5.5 6.5V16l-3 1.5v-6z\"/></svg>";
/* Filter-Knopf rechts in der Ebenen-Zeile (statt Zeile darunter); Punkt zeigt aktiven Filter */
function lcatHead(k, txt, active){
  var lab = $(k==="wish" ? "lWish" : "lPoi"); lab = lab && lab.parentNode; if(!lab) return "";
  // Knopf außerhalb des Labels (sonst schaltet ein Tipp auf iOS die Ebene um): Zeile umschließen
  var row = lab.parentNode.classList.contains("lrow") ? lab.parentNode : null;
  if(!row){ row = document.createElement("div"); row.className = "lrow"; lab.parentNode.insertBefore(row, lab); row.appendChild(lab); }
  var b = row.querySelector(".lfbtn"); if(!b){ b = document.createElement("button"); b.type = "button"; b.className = "lfbtn"; b.setAttribute("data-act", "lcattog"); b.setAttribute("data-k", k); row.appendChild(b); }
  b.classList.toggle("act", !!active); b.classList.toggle("open", !!lcatOpen[k]); b.setAttribute("aria-expanded", !!lcatOpen[k]); b.setAttribute("aria-label", "Kategorien filtern"+(active ? " – Filter aktiv: "+txt : "")); b.title = active ? "Filter aktiv: "+txt : "Kategorien filtern";
  b.innerHTML = IFILT+(active ? "<i class=\"lcat-dot\"></i>" : "");
  return ""; }
function renderPoiCats(){
  var el = $("poiCats"); el.hidden = !poiOn; var fb0 = $("lPoi").closest(".lrow"); fb0 = fb0 && fb0.querySelector(".lfbtn"); if(fb0) fb0.hidden = !poiOn; if(!poiOn) return;
  var on = POIGROUPS.filter(function(g){ return !poiOff[g[0]]; }).length, act = on < POIGROUPS.length;
  el.classList.add("lcats"); el.classList.toggle("shut", !lcatOpen.poi);
  el.innerHTML = lcatHead("poi", act ? on+" von "+POIGROUPS.length : "Alle", act)+(lcatOpen.poi ? "<div class=\"la\"><button type=\"button\" data-act=\"poiall\">Alle</button><button type=\"button\" data-act=\"poinone\">Keine</button></div><div class=\"pc\">"+
    POIGROUPS.map(function(g){ return "<button type=\"button\" data-act=\"poicat\" data-cat=\""+g[0]+"\" aria-pressed=\""+!poiOff[g[0]]+"\"><i style=\"background:"+g[2]+"\"></i>"+esc(g[1])+"</button>"; }).join("")+"</div>" : "");
}
function renderWishCats(){
  var el = $("wishCats"); if(!el) return; var show = !!(layers.wish || isRO()) && !isRO(); el.hidden = !show; var fb1 = $("lWish").closest(".lrow"); fb1 = fb1 && fb1.querySelector(".lfbtn"); if(fb1) fb1.hidden = !show; if(!show) return; el.classList.toggle("shut", !lcatOpen.wish);
  var ks = catKeys(), none = !!catFilter._none, act = none || ks.length > 0, cc = {}; wishes().forEach(function(p){ cc[p.c] = (cc[p.c]||0) + 1; });
  el.innerHTML = lcatHead("wish", none ? "Keine" : act ? ks.map(function(k){ return CATNAME[k]; }).slice(0, 2).join(", ")+(ks.length > 2 ? " +"+(ks.length-2) : "") : "Alle", act)+
    (lcatOpen.wish ? "<div class=\"la\"><button type=\"button\" data-act=\"lwcat\" data-cat=\"\">Alle</button><button type=\"button\" data-act=\"lwnone\">Keine</button><span class=\"cnt\">wirkt auch auf Gemerkt</span></div><div class=\"pc\">"+
      CATS.filter(function(c){ return cc[c[0]] || catFilter[c[0]]; }).map(function(c){ var on = !act || !!catFilter[c[0]]; return "<button type=\"button\" data-act=\"lwcat\" data-cat=\""+c[0]+"\" aria-pressed=\""+on+"\"><i style=\"background:"+catCol(c[0])+"\"></i>"+esc(c[1])+" <small>"+(cc[c[0]]||0)+"</small></button>"; }).join("")+"</div>" : "");
}
function poiAt(x, y){
  if(!poiOn || !mapReady || !map.getLayer("poi-dot")) return null;
  var fs = map.queryRenderedFeatures([[x-14,y-14],[x+14,y+14]], {layers:["poi-dot","poi-lbl","poi-dot-g","poi-lbl-g"].filter(function(l){ return map.getLayer(l); })}), best = null, bd = 1e9;
  fs.forEach(function(f){
    if(!f.geometry || f.geometry.type!=="Point") return;
    var c = f.geometry.coordinates, q = map.project(c), d = Math.hypot(q.x-x, q.y-y);
    if(d < bd){ bd = d; best = {n: f.properties["name:latin"] || f.properties.name, cls: f.properties["class"], sub: f.properties.subclass, c: STAYCLS.test(f.properties["class"]||"") || STAYCLS.test(f.properties.subclass||"") ? "hotel" : FOODSUB.indexOf(f.properties.subclass)>-1 ? "shop" : (POICLASS[f.properties["class"]] || "sight"), la: +c[1].toFixed(6), lo: +c[0].toFixed(6)}; }
  });
  return best;
}
function poiExisting(q){
  var hit = null;
  Object.keys(T().places).forEach(function(id){ var p = P(id); if(!hit && hasLoc(p) && dist(p, q) < 80 && p.n.toLowerCase().replace(/[^a-z0-9]/g,"").slice(0,8)===q.n.toLowerCase().replace(/[^a-z0-9]/g,"").slice(0,8)) hit = id; });
  return hit;
}
var poiRv = "";
function poiCard(){
  var q = poiSel, D = dayByKey(cur), sub = POISUB[q.sub] || POISUB[q.cls] || (q.sub||q.cls||"").replace(/_/g," "), cc = catCol(q.c);
  var I = function(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  var c = "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button>";
  c += "<div class=\"ch\"><span class=\"cic\" style=\"--cc:"+cc+"\">"+icon(q.c)+"</span><div class=\"cht\"><h3>"+esc(q.n)+"</h3><p>"+esc([sub ? sub.charAt(0).toUpperCase()+sub.slice(1) : CATNAME[q.c], nbOf(q)].filter(Boolean).join(" · "))+"</p></div></div>";
  // Ort aus einem Profil mit Fotos (Ferdinand 10.12.2026): Aufbau wie die Ortskarte Mittel – Knopfleiste, dann Foto-Rahmen links neben der Info-Insel
  var qph = q.ph && q.ph.length && q.rk ? q.ph : null, inf = ""; odPrefetch(q);
  if(q.addr) inf += "<p class=\"cnote\">"+esc(q.addr)+"</p>";
  // unabhängig vom Planungsstand: Bewertungen (Freunde / Öffentlich), ÖPNV
  if(hasLoc(q)) inf += frLine(q)+rvChips(q);
  if(poiRv && hasLoc(q)) inf += rvSection(q);
  if(hasLoc(q)) inf += stationLine(q);
  if(!qph) c += inf;
  var zr0 = q.zr ? {zid:q.zr.split("/")[0]} : (hasLoc(q) ? zFind(q) : null);
  if(zr0 && Z(zr0.zid)) c += "<button type=\"button\" class=\"zgem\" data-act=\"zopen\" data-z=\""+esc(zr0.zid)+"\">"+ZBM+"<span>Gemerkt in „"+esc(Z(zr0.zid).name)+"“</span></button>";
  c += "<div class=\"jp-tiles ctiles\">";
  // Unterkunft (Hotel, Hostel …): Hauptknopf „Unterkunft“ öffnet die Nächte-Wahl; „Zum Tagesplan“ steht dann unter „Mehr“ (Ferdinand 07.12.)
  if(poiStayOk(q)) c += "<button type=\"button\" class=\"jp-tile pri\" data-act=\"poistay\">"+I(IC.hotel)+"<span>Unterkunft</span></button>";
  else if(D && !isRO() && !noTrip()) c += "<button type=\"button\" class=\"jp-tile pri\" data-act=\"planpick\" data-poi=\"1\">"+I(IC.add)+"<span>Zur Planung</span></button>";
  var zr = q.zr ? {zid:q.zr.split("/")[0]} : (hasLoc(q) ? zFind(q) : null), zz = zr && Z(zr.zid), TC = tripCenter(), far = hasLoc(q) && (noTrip() || !TC || dist(TC, q) > 60000);
  if(far && !zz) c += "<button type=\"button\" class=\"jp-tile\" data-act=\"poimerk\">"+ZBM+"<span>Merken</span></button>";
  else if(!isRO()) c += "<button type=\"button\" class=\"jp-tile\" data-act=\"poiadd\" data-to=\"wish\">"+I(IC.save)+"<span>Merken</span></button>";
  if(hasLoc(q)) c += "<button type=\"button\" class=\"jp-tile\" data-act=\"navpick\" data-poi=\"1\">"+I(IC.route)+"<span>Route</span></button>";
  c += "<button type=\"button\" class=\"jp-tile\" data-act=\"poimore\" aria-haspopup=\"dialog\">"+I(IC.more)+"<span>Mehr</span></button>";
  c += "</div>";
  if(qph){ var stk = function(u, k){ return "<span class=\"cpst s"+k+"\"><img src=\""+esc(u)+"\" alt=\"\" decoding=\"async\"></span>"; };
    c += "<div class=\"cpw\"><div class=\"cphb"+(qph.length>1 ? " more" : "")+"\"><button type=\"button\" class=\"cphi\" data-act=\"poiph\" aria-label=\""+(qph.length===1 ? "Foto ansehen" : qph.length+" Fotos ansehen")+"\">"+
      (qph.length>2 ? stk(qph[2], 3) : "")+(qph.length>1 ? stk(qph[1], 2) : "")+stk(qph[0], 1)+
      (qph.length>1 ? "<b class=\"cphn\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"4\" y=\"6\" width=\"13\" height=\"13\" rx=\"2\"/><path d=\"M8 3h11a2 2 0 0 1 2 2v11\"/></svg>"+qph.length+"</b>" : "")+"</button></div>"+
      (inf ? "<div class=\"cisl\">"+inf+"</div>" : "")+"</div>"; }
  return c;
}
// Unterkunft erkennen: Kategorie Hotel oder OSM-Klasse/Unterklasse einer Unterkunft
var STAYCLS = /^(hotel|hostel|motel|guest_house|apartment|chalet|lodging|camp_site|alpine_hut)$/;
function poiIsStay(q){ return !!q && (q.c==="hotel" || STAYCLS.test(q.cls||"") || STAYCLS.test(q.sub||"")); }
function poiStayOk(q){ return poiIsStay(q) && hasLoc(q) && !isRO() && !noTrip() && stayNights().length > 0; }
/* „Mehr“ für noch nicht gespeicherte Orte: Liste wählen, Google Maps */
function openPoiMore(btn){
  var q = poiSel; if(!q) return;
  var I = function(d){ return "<span class=\"ai\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg></span>"; };
  var row = function(act, ic, t, sub, extra){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+act+"\""+(extra||"")+">"+ic+"<span class=\"cm-t\"><b>"+t+"</b>"+(sub?"<small>"+sub+"</small>":"")+"</span></button>"; };
  var h = "", lists = T().lists;
  if(poiStayOk(q) && dayByKey(cur)) h += row("poiplan", I(IC.add), "Zum Tagesplan", "Als Stopp an einem Tag einplanen");
  if(!isRO() && lists.length > 1) lists.forEach(function(l){ h += row("poiadd", I("<path d=\"M4 5h12M4 10h12M4 15h7\"/>"), "In „"+esc(lstNm(l))+"“ speichern", "In dieser Liste merken", " data-to=\"wish\" data-list=\""+l.id+"\""); });
  if(!poiIsStay(q) && adrLike(q) && !isRO() && !noTrip() && stayNights().length) h += row("poistay", I(IC.hotel), "Als Unterkunft", "Nächte wählen oder zur Auswahl merken"); // auch Adressen (Ferdinand 11.12.2026)
  if(hasLoc(q) && !q.zr && !zFind(q)) h += row("poimerk", I(IC.save), "Für später merken", "Im passenden Ziel, auch ohne Reise");
  h += odMenuRows(q, function(a, i, t, v, sub, x){ return row(a, i, t+(v ? " · "+v : ""), sub, x); }, I);
  h += row("poigm", I(IC.ext), "In Google Maps öffnen", "Öffnungszeiten, Bewertungen, Fotos");
  jpPopover("poi", btn, h, "poimore");
}
function poiAdd(to, at, k, lsel){
  var q = poiSel; if(!q) return; k = k || cur; poiRv = "";
  var ex = poiExisting(q);
  if(ex){
    ex = rootOf(ex);
    if(to==="day" && !dayOf(ex)){ plan(ex, k, at); }
    else if(to==="day" && !visitsOf(ex).some(function(v){ return v.k===k; })){ revisit(ex, k, at); }
    else toast(q.n+" ist schon "+(dayOf(ex) ? "am "+dayByKey(dayOf(ex)).lbl+" geplant" : "gemerkt"), false);
    poiSel = null; renderAll(); select(ex); if(SLOTADD && to!=="day") slotAfterAdd(ex); return;
  }
  var lid = lsel ? lsel : ((activeList && T().lists.some(function(l){ return l.id===activeList; })) ? activeList : (T().lists[0]||{}).id || null);
  var pid = uid("w"), p = {id:pid, n:q.n.slice(0,80), c:poiIsStay(q) ? "hotel" : q.c, list:lid||null, note:"", addr:(q.addr||"").slice(0,120), la:q.la, lo:q.lo}, gq = gInfo[gK(q)];
  if(gq && gq.st==="ok"){ p.gid = gq.d.id; gInfo[gK(p)] = gq; }
  if(q.zr) p.zl = q.zr;
  T().places[pid] = p;   // Unterkunft gemerkt = zur Auswahl (Kandidat der Reise, Ferdinand 11.12.2026)
  if(to==="day") plan(pid, k, at); else { save(); toast(p.n+(p.c==="hotel" ? " steht zur Auswahl" : " ist gemerkt"), false); }
  poiSel = null; renderAll(); select(pid);
  if(SLOTADD && to!=="day") slotAfterAdd(pid); // aus dem Platzhalter gesucht: gleich als Alternative
}
/* ---------- Google: nur noch Link „In Google Maps öffnen“ ----------
   Google-Bewertungen/-Fotos (Places API) entfernt 13.12.2026: die EU-Bedingungen von Google verbieten Places-Inhalte
   auf/neben einer Nicht-Google-Karte (Ortskarte über MapLibre). Ersatz: offene Ortsdaten (Overture) + Link (Entscheidung Ferdinand E5).
   Gespeicherte place_id (p.gid) darf bleiben und macht den Link genauer. gInfo bleibt leer (Altbezüge). */
var gInfo = {};
try { localStorage.removeItem("nyc-gkey"); } catch(e){}
function gK(q){ return q.gid || (q.n+"@"+(+q.la).toFixed(4)+","+(+q.lo).toFixed(4)); }
function gmInfoUrl(q){
  var where = q.addr || nbOf(q) || "", qs = q.n+(where ? ", "+where : "");
  if(!q.gid && hasLoc(q)) return "https://www.google.com/maps/search/?api=1&query="+encodeURIComponent(qs || ((+q.la).toFixed(6)+","+(+q.lo).toFixed(6)));
  return "https://www.google.com/maps/search/?api=1&query="+encodeURIComponent(qs)+(q.gid ? "&query_place_id="+encodeURIComponent(q.gid) : "");
}
function gBlock(){ return ""; }
/* ---------- Ortsdaten (Overture Maps, Thema places): Webseite und Telefon ----------
   Offene, kommerziell nutzbare Ortsdaten statt Google (Entscheidung E5, 13.12.2026). Gebaut von der Action „Ortsdaten“
   (tools/ortsdaten/build.py) für die Städte der App, Zweig ortsdaten, Kacheln 0,01° (c/<floor(lo·100)>_<floor(la·100)>.json, P = [Name, Breite, Länge, Kategorie, Webseite, Telefon]).
   Erst laden, dann zeigen (BEWEGUNG.md 8 Nr. 1): die Kachel wird beim Öffnen von Ortskarte/Detail vorab geholt; angezeigt wird nur, was schon da ist –
   in Menüs (Mehr) und im Detail –, nie nachträglich in eine offene Karte geschoben (sonst springt die Höhe). */
var ODURL = "https://raw.githubusercontent.com/ferdinand-cloud/Reiseplanung/ortsdaten/c/", OD = {c:{}};
var ODSRC = "Ortsdaten: Overture Maps";
function odKeys(q){ var ks = {}; [[-0.0012, -0.0018], [-0.0012, 0.0018], [0.0012, -0.0018], [0.0012, 0.0018], [0, 0]].forEach(function(d){ ks[Math.floor((+q.lo + d[1])*100)+"_"+Math.floor((+q.la + d[0])*100)] = 1; }); return Object.keys(ks); }
function odLoad(k){ var c = OD.c[k]; if(c && (c.st!=="err" || Date.now() - c.at < 60000)) return;
  OD.c[k] = {st:"load"};
  fetch(ODURL+k+".json").then(function(r){ return r.ok ? r.json() : r.status===404 ? {P:[]} : null; }).catch(function(){ return null; })
    .then(function(j){ OD.c[k] = j && Array.isArray(j.P) ? {st:"ok", P:j.P} : {st:"err", at:Date.now()}; }); }
function odPrefetch(q){ if(!q || !hasLoc(q) || !q.n || !navigator.onLine) return; odKeys(q).forEach(odLoad); }
/* passender Eintrag: gleicher oder enthaltener Name bis 150 m, gleicher Namensanfang bis 60 m; null = keiner, undefined = noch nicht geladen */
function odNm(s){ return norm(s).replace(/'s\b/g, "").replace(/[^a-z0-9]+/g, " ").trim(); }
function odFor(q){ if(!q || !hasLoc(q) || !q.n) return null; var ks = odKeys(q), n1 = odNm(q.n), w1 = n1.split(" ")[0], best = null, bs = 0, bd = 1e9;
  for(var i = 0; i < ks.length; i++){ var c = OD.c[ks[i]]; if(!c || c.st==="load") return undefined; if(c.st!=="ok") continue;
    c.P.forEach(function(p){ var d = dist({la:p[1], lo:p[2]}, q); if(d > 150) return; var n2 = odNm(p[0]); if(!n2) return;
      var s = n1===n2 ? 3 : (n1.length >= 4 && n2.length >= 4 && (n1.indexOf(n2) > -1 || n2.indexOf(n1) > -1)) ? 2 : ((n1.slice(0, 6)===n2.slice(0, 6) && n1.length >= 6) || (w1.length >= 4 && w1===n2.split(" ")[0])) && d <= 40 ? 1 : 0;
      if(s > bs || (s===bs && s && d < bd)){ bs = s; bd = d; best = p; } }); }
  return best ? {n:best[0], cat:best[3], web:best[4], tel:best[5]} : null; }
function odHost(u){ return String(u||"").replace(/^https?:\/\//, "").replace(/^www\./, "").replace(/\/$/, ""); }
/* Zeilen für Mehr-Menüs (Infos) */
function odMenuRows(q, row6, I){ var o = odFor(q); if(!o) return ""; var h = "";
  if(o.web) h += row6("odweb", I(IC.globe), "Webseite", esc(odHost(o.web).slice(0, 40)), ODSRC, " data-url=\""+esc(o.web)+"\"");
  if(o.tel) h += row6("odtel", I(IC.call), "Anrufen", esc(o.tel), ODSRC, " data-tel=\""+esc(o.tel)+"\"");
  return h; }
/* Zeilen im Ort-Detail (Insel „Infos“), nur wenn die Kachel beim Öffnen schon da ist */
function odJpRows(p, CH){ var o = odFor(p); if(!o) return ""; var h = "";
  if(o.web) h += "<a class=\"jp-row jp-od\" href=\""+esc(o.web)+"\" target=\"_blank\" rel=\"noopener\">"+ic("globe", "jp-ri")+"<span class=\"jp-rt\"><b>"+esc(odHost(o.web))+"</b><small>Webseite · Overture Maps</small></span>"+CH+"</a>";
  if(o.tel) h += "<a class=\"jp-row jp-od\" href=\"tel:"+esc(o.tel.replace(/[^\d+]/g, ""))+"\">"+ic("call", "jp-ri")+"<span class=\"jp-rt\"><b>"+esc(o.tel)+"</b><small>Anrufen · Overture Maps</small></span>"+CH+"</a>";
  return h; }
var GOICO = ic("route");
var goSt = null, goApp = lsGet("nyc-go-app") || (/iPhone|iPad|Macintosh/.test(navigator.userAgent) ? "apple" : "google");
function goLoc(p){ return hasLoc(p) ? (+p.la).toFixed(6)+","+(+p.lo).toFixed(6) : p.n+", "+(p.addr ? p.addr+(/Brooklyn|Queens|Bronx|NY|New York/.test(p.addr)?"":", New York, NY") : "New York, NY"); }
function goPrev(id){
  var k = dayOf(id), D = k && dayByKey(k), prev = D ? hRimS(D) : null, ids = k ? ord(k) : [];
  for(var i=0;i<ids.length && ids[i]!==id;i++){ var q = P(ids[i]); if(q && hasLoc(q)) prev = q; }
  return prev && hasLoc(prev) ? prev : null;
}
function goUrl(mode, from, to, app){
  var d = encodeURIComponent(goLoc(to)), o = from && from!=="me" ? encodeURIComponent(goLoc(from)) : "";
  if(app==="apple") return "https://maps.apple.com/directions?"+(o?"source="+o+"&":"")+"destination="+d+(mode ? "&mode="+mode : "");
  var gm = {walking:"walking", transit:"transit", cycling:"bicycling", driving:"driving"}[mode];
  return "https://www.google.com/maps/dir/?api=1"+(o?"&origin="+o:"")+"&destination="+d+(gm ? "&travelmode="+gm+(o?"":"&dir_action=navigate") : "");
}
function openGo(id){
  var p = P(id); if(!p) return;
  var prev = goPrev(id);
  goSt = {html:"", id:id, from: (me || !prev || dayOf(id)===todayKey()) ? "me" : "prev"};
  if(!me && watchId===null && "geolocation" in navigator) startLocate();
  renderGo();
}
function renderGo(live){
  var p = P(goSt.id); if(!p){ closeCatPop(); return; }
  var prev = goPrev(goSt.id), D = dayByKey(dayOf(goSt.id)||"");
  if(goSt.from==="prev" && !prev) goSt.from = "me";
  var from = goSt.from==="prev" ? prev : "me", a = from==="me" ? me : prev;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Route starten\"><div class=\"pop-head\"><h4>Route zu "+esc(p.n)+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  h += "<div class=\"gp-lbl\">Start</div><div class=\"gp-from\" role=\"group\" aria-label=\"Start\"><button type=\"button\" data-act=\"gofrom\" data-from=\"me\" aria-pressed=\""+(goSt.from==="me")+"\">Mein Standort</button>";
  if(prev) h += "<button type=\"button\" data-act=\"gofrom\" data-from=\"prev\" aria-pressed=\""+(goSt.from==="prev")+"\">"+(D && (prev===D.hotel || prev===D.hotelS) ? "Hotel" : prev.k==="apt" ? "Flughafen" : "Vorheriger Stopp")+": "+esc(prev.n)+"</button>";
  h += "</div><div class=\"gp-lbl\">In der App navigieren</div><div class=\"gp-nav\" role=\"group\" aria-label=\"In der App navigieren\">"+
    [["walk", LMWALK, "Zu Fuß"], ["bike", LMBIKE, esc(cbName())], ["oepnv", LMSUB, "U-Bahn & Bus"], ["ferry", LMFERRY, "Fähre"], ["car", LMCAR, "Auto"]].map(function(m){ return "<button type=\"button\" data-act=\"navstart\" data-mode=\""+m[0]+"\"><span class=\"gp-rb\">"+m[1]+"</span><b>"+m[2]+"</b></button>"; }).join("")+"</div>";
  // andere Karten-App: ein Knopf, dann Auswahl Apple Karten / Google Maps – das Verkehrsmittel wählt man dort
  h += "<button type=\"button\" class=\"btn g gp-ext\" data-act=\"goext\" aria-haspopup=\"dialog\" aria-expanded=\""+!!goSt.ext+"\">"+NAVGOICO+"In anderer App navigieren</button>";
  if(from==="me" && !me) h += "<p class=\"gp-note\">Dein Standort wird in der Karten-App bestimmt.</p>";
  h += "</div>";
  if(goSt.ext) h += "<div class=\"gp-sheet\" role=\"dialog\" aria-modal=\"true\" aria-label=\"In anderer App navigieren\"><div class=\"gp-sh-bd\" data-act=\"goextclose\"></div><div class=\"gp-sh\"><div class=\"gp-sh-g\"><div class=\"gp-sh-t\">Navigieren mit</div>"+
    [["apple","Apple Karten"],["google","Google Maps"]].map(function(x){ return "<a href=\""+esc(goUrl(null, from, p, x[0]))+"\" target=\"_blank\" rel=\"noopener\" data-act=\"gogo\" data-app=\""+x[0]+"\">"+x[1]+"</a>"; }).join("")+
    "</div><button type=\"button\" class=\"gp-sh-x\" data-act=\"goextclose\">Abbrechen</button></div></div>";
  // Standort-Updates: nur neu aufbauen, wenn sich wirklich etwas geändert hat – dann ohne Einblend-Animation und mit gleicher Scroll-Position (sonst „zuckt“ das Pop-up)
  var cp = $("catPop"), open = !cp.hidden && !!cp.querySelector("[data-act=gofrom]");
  if(open && goSt.html===h) return;
  var oc = open ? cp.querySelector(".pop-card") : null, st = oc ? oc.scrollTop : 0;
  goSt.html = h; cp.innerHTML = h; cp.hidden = false;
  if(open){ var nc = cp.querySelector(".pop-card"); if(nc){ nc.style.setProperty("animation", "none", "important"); nc.scrollTop = st; } }
}
/* × und Stift der Ortskarte liegen in einer klebenden Kopfzeile (.ctop) IN der Karte, damit sie beim Einfahren und Herunterziehen
   mit der Karte mitfahren – auf dem iPhone blieben absolut gesetzte Knöpfe sonst stehen (Ferdinand 08.12.2026) */
function renderCard(){ renderCardIn(); try { renderCardBt(); } finally { cardMiniSync(); } }
function renderCardBt(){ var el = $("card"); if(!el || el.hidden) return;
  var bs = [].filter.call(el.children, function(c){ return c.matches(".x,.edpen,.tavi-kn"); }); if(!bs.length) return;
  // mit Titelzeile (.ch): Knöpfe als normale Elemente am Ende der Titelzeile – ohne eigene Ebene (iOS verschob absolut/klebend gesetzte nicht mit)
  var ch = [].filter.call(el.children, function(c){ return c.classList.contains("ch"); })[0], w = document.createElement(ch ? "span" : "div");
  w.className = ch ? "cbt" : "ctop"; if(ch) ch.appendChild(w); else el.insertBefore(w, el.firstChild); bs.sort(function(a, b){ return (a.classList.contains("x") ? 1 : 0) - (b.classList.contains("x") ? 1 : 0); }).forEach(function(b){ w.appendChild(b); }); } // Stift/Auge links, × rechts
function renderCardIn(){
  var el = $("card");
  if(!sel) document.body.classList.remove("pfcard");   // Karte über dem Profil (09b) ist zu
  if(!sel){ var was = !el.hidden; el.hidden = true; if(was) placeFloating(); return; }
  if(sel==="poi" && poiSel){ el.innerHTML = poiCard(); el.hidden = false; placeFloating(); return; }
  if(sel.indexOf("cb:")===0){ el.innerHTML = cbCard(sel.slice(3)); el.hidden = false; placeFloating(); return; }
  if(sel.indexOf("sub:")===0){ el.innerHTML = subCard(+sel.slice(4)); el.hidden = false; placeFloating(); return; }
  if(sel==="rtst" && RTST){ el.innerHTML = rtCard(); el.hidden = false; placeFloating(); return; }
  var x = "<button class=\"x\" type=\"button\" data-act=\"close\" aria-label=\"Schließen\">×</button>";
  var xp = x+edPen("cpen");
  if(sel.indexOf("nb:")===0){
    var nn = sel.slice(3), i = nbByName(nn), all = Object.keys(T().places).map(P).filter(function(p){ return !p.of && nbOf(p)===nn; });
    var open = all.filter(function(p){ return !dayOf(p.id); }).length;
    var cc = {}; all.forEach(function(p){ cc[p.c] = (cc[p.c]||0)+1; });
    var ro = isRO(); // Ansicht/Beobachter: keine Wunschliste, also auch keine Wünsche im Bezirk
    var c0 = x+"<h3>"+esc(nn)+"</h3><p>"+esc(NB[i].b)+(ro ? "" : " · "+all.length+(all.length===1?" Ort":" Orte")+" gemerkt, davon "+open+" offen")+"</p>";
    if(all.length && !ro) c0 += "<p>"+CATS.filter(function(c){ return cc[c[0]]; }).map(function(c){ return "<span class=\"cat\">"+icon(c[0])+cc[c[0]]+"</span>"; }).join(" &nbsp;")+"</p>";
    c0 += "<div class=\"row\">"+(all.length && !ro?"<button class=\"btn\" type=\"button\" data-act=\"nbshow\" data-nb=\""+esc(nn)+"\">Gemerkte hier zeigen</button>":"")+
          "<button class=\"btn g\" type=\"button\" data-act=\"nbtoggle\" data-nb=\""+esc(nn)+"\">"+(nbHi[nn]?"Hervorhebung aufheben":"Hervorheben")+"</button></div>";
    el.innerHTML = c0; el.hidden = false; placeFloating(); return;
  }
  var h = hotelById(sel);
  if(h){
    el.innerHTML = xp+"<h3>"+esc(h.n)+"</h3><p>Hotel · "+shortD(h.from)+"–"+shortD(h.to)+"</p>"+stationLine(h)+(hasLoc(h) && !isRO() ? "<div class=\"jp-tiles ctiles\"><button type=\"button\" class=\"jp-tile pri\" data-act=\"navpick\" data-hotel=\""+esc(h.id)+"\">"+NAVGOICO+"<span>Navigieren</span></button>"+
      (dayByKey(cur) && dayByKey(cur).hotel && dayByKey(cur).hotel.id===h.id ? "<button type=\"button\" class=\"jp-tile\" data-act=\"hotelstopadd\" title=\"Als Zwischenstopp am "+esc(dayByKey(cur).lbl)+" einplanen\">"+HSICO+"<span>Zwischenstopp</span></button>" : "")+"</div>" : "");
    el.hidden = false; placeFloating(); return;
  }
  var p = P(sel); if(!p){ sel = null; el.hidden = true; return; }
  if(!p.nl) odPrefetch(p);
  var dk = dayOf(sel), D = dayByKey(cur), cc = catCol(p.c);
  var c = tvKn("ort", sel, "tvk-c")+xp+"<div class=\"ch\"><span class=\"cic\" style=\"--cc:"+cc+"\">"+icon(p.c)+"</span><div class=\"cht\"><h3>"+esc(p.n)+"</h3><p>"+esc([CATNAME[p.c], evLoc(p) ? "in "+evLoc(p).n : p.nl ? "Ort fehlt" : nbOf(p), dk ? (visitsOf(sel).length>1 ? visitsOf(sel).length+" Besuche geplant" : "") : p.c==="hotel" && stayHotel(sel) ? "Gebucht" : p.c==="hotel" ? "Kandidat" : "Gemerkt in „"+listName(p.list)+"“"].filter(Boolean).join(" · "))+"</p></div></div>";
  var cph = photosAll(sel);
  var cadd = isRO() ? "" : "<label class=\"cphadd"+(cph.length?" sm":"")+"\" for=\"cphIn\" data-act=\"cphpick\" data-pid=\""+sel+"\" title=\"Fotos hinzufügen\" aria-label=\"Fotos hinzufügen\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M2.5 7h2.6l1.4-2h4\"/><path d=\"M12.5 9.8V15.5H2.5V7\"/><circle cx=\"7.5\" cy=\"10.8\" r=\"2.3\"/><path d=\"M15.5 3v6M12.5 6h6\"/></svg><span>"+(cph.length ? "Foto" : "Foto hinzufügen")+"</span></label>";
  // Aufbau wie die Kartensuche (Ferdinand 07.12., Entwurf K): Kopf, leise Zeile (Tag · Reise), runde Knöpfe, Fotos mit Kachel „Foto“ rechts daneben, dann Infos als helle Inseln
  c += "<div class=\"cchips\">"+(p.c==="hotel" && !dk ? "" : dayChip(sel))+(evLoc(p) ? "<button type=\"button\" class=\"gtag evat\" data-act=\"evloc\" data-pid=\""+esc(evLoc(p).id)+"\" aria-label=\"Location öffnen: "+esc(evLoc(p).n)+"\">"+ic("pin", "ii")+" "+esc(evLoc(p).n)+"</button>" : "")+visBtn(sel, "cvis", true)+(grpNames(p) ? "<button type=\"button\" class=\"gtag on\" data-act=\"grppick\" data-id=\""+sel+"\">"+ic("group", "ii")+" "+esc(grpNames(p))+"</button>" : "")+"</div>";
  var I = function(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  var dn = !!T().done[sel], ph = photosAll(sel).length, nc = (CMTS[sel]||[]).length;
  var tl = "<div class=\"jp-tiles ctiles\" data-id=\""+sel+"\">";
  if(dk) tl += "<button type=\"button\" class=\"jp-tile"+(dn?" on":"")+"\" data-act=\"done\" aria-pressed=\""+dn+"\">"+I(dn ? "<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M6.5 10.2l2.4 2.4 4.6-4.9\"/>" : "<circle cx=\"10\" cy=\"10\" r=\"7.5\"/>")+"<span>"+(dn?"Erledigt":"Abhaken")+"</span></button>";
  else if(p.c==="hotel" && !p.of && p.k!=="hotel" && hasLoc(p) && !isRO() && !noTrip() && stayNights().length){ var shH = stayHotel(sel); // Unterkunft: Nächte wählen statt Tagesplan
    tl += shH ? "<button type=\"button\" class=\"jp-tile pri\" data-act=\"stayedit\" data-h=\""+esc(shH.id)+"\">"+I(IC.hotel)+"<span>"+esc(shortD(shH.from)+"–"+shortD(shH.to))+"</span></button>"
      : "<button type=\"button\" class=\"jp-tile pri\" data-act=\"stay2h\" data-pid=\""+sel+"\">"+I(IC.hotel)+"<span>Unterkunft</span></button>"; }
  else if(D) tl += "<button type=\"button\" class=\"jp-tile pri\" data-act=\"planpick\" data-pid=\""+sel+"\">"+I(IC.add)+"<span>Zur Planung</span></button>";
  else tl += "<button type=\"button\" class=\"jp-tile\" data-act=\"revisit\" data-pid=\""+sel+"\">"+I(IC.cal)+"<span>Einplanen</span></button>";
  if(dk){ var crv = rateOf(sel), crr = RATES.filter(function(r){ return r[0]===crv; })[0];
    tl += "<button type=\"button\" class=\"jp-tile crate"+(crr?" set":"")+"\""+(crr ? " style=\"--rc:"+crr[2]+"\"" : "")+(isRO() ? " disabled" : " data-act=\"ratepick\"")+" aria-haspopup=\"menu\">"+
         "<svg viewBox=\"0 0 20 20\" fill=\""+(crr ? "currentColor" : "none")+"\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 3.2l2 4.2 4.6.6-3.4 3.2.9 4.5L10 13.5l-4.1 2.2.9-4.5L3.4 8l4.6-.6z\"/></svg><span>"+(crr ? crr[1] : "Bewerten")+"</span></button>"; }
  if(!isViewer() && !p.nl && (hasLoc(p) || p.addr)) tl += "<button type=\"button\" class=\"jp-tile\" data-act=\"go\">"+I(IC.route)+"<span>Route</span></button>";
  tl += "<button type=\"button\" class=\"jp-tile\" data-act=\"jpedit\" data-pid=\""+sel+"\">"+I(IC.note)+"<span>Details</span>"+(ph+nc ? "<i class=\"tbadge\">"+(ph+nc)+"</i>" : "")+"</button>";
  tl += "<button type=\"button\" class=\"jp-tile\" data-act=\"cardmore\" aria-haspopup=\"dialog\">"+I(IC.more)+"<span>Mehr</span></button>";
  tl += "</div>";
  c += tl;
  // Fotos: Entwurf B (Ferdinand 07.12.) – Hochformat-Rahmen links neben der Info-Insel, mehrere als Stapel mit Zahl; Antippen öffnet alle Fotos zum Wischen; „Foto hinzufügen“ gehört zum Rahmen
  var cphb = "";
  if(cph.length){ var stk = function(x, k){ return "<span class=\"cpst s"+k+"\"><img data-ph=\""+x+"\" alt=\"\"></span>"; };
    cphb = "<div class=\"cphb"+(cph.length>1 ? " more" : "")+"\"><button type=\"button\" class=\"cphi\" data-act=\"cphopen\" data-ph=\""+cph[0]+"\" aria-label=\""+(cph.length===1 ? "Foto ansehen" : cph.length+" Fotos ansehen")+"\">"+
      (cph.length>2 ? stk(cph[2], 3) : "")+(cph.length>1 ? stk(cph[1], 2) : "")+stk(cph[0], 1)+
      (cph.length>1 ? "<b class=\"cphn\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"4\" y=\"6\" width=\"13\" height=\"13\" rx=\"2\"/><path d=\"M8 3h11a2 2 0 0 1 2 2v11\"/></svg>"+cph.length+"</b>" : "")+"</button>"+cadd+"</div>"; }
  else if(cadd) cphb = "<div class=\"cphb n0\">"+cadd+"</div>";
  // Adresse/Notiz, Öffnungszeiten, Freunde/Öffentlich und ÖPNV in EINER hellen Insel (platzsparend, Entwurf 1 · Knopfleiste)
  var inf = "";
  var cad = evLoc(p) ? (evLoc(p).addr||"") : p.addr;
  if(cad || p.note || noteOf(sel)) inf += "<p class=\"cnote\">"+[cad ? esc(cad) : "", p.note ? esc(p.note) : "", noteOf(sel) ? "<span class=\"cmine\">"+esc(noteOf(sel).length > 140 ? noteOf(sel).slice(0,138)+" …" : noteOf(sel))+"</span>" : ""].filter(Boolean).join("<br>")+"</p>";
  if(hasLoc(p) && !p.nl) inf += ohLine(p, dk);
  if(hasLoc(p) && !p.nl) inf += frLine(p)+rvChips(p);
  if(hasLoc(p) && !p.nl) inf += stationLine(p);
  if(cphb) c += "<div class=\"cpw\">"+cphb+(inf ? "<div class=\"cisl\">"+inf+"</div>" : "")+"</div>";
  else if(inf) c += "<div class=\"cisl\">"+inf+"</div>";
  el.innerHTML = c; el.hidden = false; fillPhotos(el); placeFloating();
}
/* weitere Aktionen zu einem Ort als Pop-up-Menü – dasselbe Menü für „Mehr“ an der Ortskarte und „⋯“ im Detail-Fenster:
   thematische Gruppen (Planen · Zuordnen · Teilen · Infos), je Zeile ein kurzer Titel,
   rechts höchstens ein Wert (Hotel, Gruppe, Anzahl); Löschen abgesetzt ganz unten in voller Breite (nicht für Beobachter) */
var moreDel = false;
function openCardMore(btn, id, kind){
  id = id || sel; var p = P(id); if(!p) return;
  var dk = dayOf(id), I = function(d, cls){ return "<span class=\"ai"+(cls?" "+cls:"")+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg></span>"; };
  // t = Titel, v = kurzer Wert rechts, tip = Erklärung (nur als Tooltip/Vorlesetext, damit die Zeile einzeilig bleibt)
  var row = function(act, ic, t, v, tip, extra){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+act+"\""+(tip ? " title=\""+tip+"\"" : "")+(extra||"")+">"+ic+"<span class=\"cm-t\"><b>"+t+"</b></span>"+(v ? "<small class=\"cm-v\">"+v+"</small>" : "")+"</button>"; };
  var hdk = dk && dayByKey(dk), isHs = p.k==="hotel", dn = !!T().done[id]; // erledigte Punkte: kein Hotel danach, kein Wegpunkt, nicht zurück zu Gemerkt
  var pl = "", as = "", inf = "";
  if(hdk && hdk.hotel && !isHs && !dn) pl += row("hotelafter", I(IC.hotel), "Danach ins Hotel", esc(hdk.hotel.n), "Zwischenstopp im Hotel einplanen", " data-pid=\""+id+"\"");
  if(!dk && !isHs && !p.of && p.c==="hotel" && dayByKey(cur) && !isRO()) pl += row("planpick", I(IC.add), "Zum Tagesplan", "", "Als Stopp an einem Tag einplanen", " data-pid=\""+id+"\"");
  if(dk && !isHs) pl += row("revisit", I(IC.again), "Nochmal besuchen", "", "Zusätzlich an einem weiteren Tag einplanen", " data-pid=\""+id+"\"");
  if(dk && dk!==cur) pl += row("gotoday", I(IC.cal), "Tag "+dayByKey(dk).n+" öffnen", esc(dayByKey(dk).lbl), "", " data-day=\""+dk+"\"");
  if(dk && !dn && !isRO() && p.k!=="hotel" && hasLoc(p)) pl += row("tovia", "<span class=\"ai\">"+VIAICO+"</span>", "Nur als Wegpunkt", "", "Aus dem Tagesplan nehmen, Gehroute führt hier vorbei", " data-pid=\""+id+"\"");
  if(dk===cur && !dn) pl += row("unplan", I(IC.back), isHs ? "Zwischenstopp entfernen" : p.of ? "Diesen Besuch entfernen" : "Zurück zu Gemerkt", "", "Aus dem Tagesplan nehmen");
  if(!dk && !isHs && !p.of && !isRO()) pl += p.park ? row("wunpark", I(IC.again), "Wieder zu Gemerkt", "", "Zurückstellen aufheben", " data-pid=\""+id+"\"")
    : row("wpark", I(IC.park), "Zurückstellen", "", "Aus Gemerkt nehmen, ohne zu löschen", " data-pid=\""+id+"\"");
  if(dk && !isHs && !isRO()){ var dg0 = dgFor(dk, id); as += row("dgpick", I(IC.group), dg0 ? "Gruppe am Tag" : "Am Tag gruppieren", dg0 ? esc(grpName(dg0)) : "", "Mehrere Spots dieses Tages zusammenfassen – im Tagebuch ein Eintrag, auf der Karte einzeln", " data-pid=\""+id+"\" data-day=\""+dk+"\""); }
  if(!isHs && !isRO() && p.k!=="slot" && hasLoc(p) && slotsOpen().length){ var nsl = slotsOpen().filter(function(x){ return slotAlts(x.id).indexOf(rootOf(id)) > -1; }).length;
    as += row("slotformenu", "<span class=\"ai\">"+slotSvg("dash")+"</span>", "Als Alternative für …", nsl ? String(nsl) : "", "Einem Platzhalter (z. B. Mittagessen) als Alternative zuordnen", " data-pid=\""+id+"\""); }
  if(!isHs && !isRO()) as += row("grppick", I(IC.group), gidsOf(p).length > 1 ? "Gruppen" : gidsOf(p).length ? "Gruppe" : "Zu Gruppe hinzufügen", esc(grpNames(p)));
  if(!isHs && !p.of && p.k!=="photo" && !isRO()){
    if(p.c==="hotel" && !stayHotel(id) && hasLoc(p)) as += row("stay2h", I(IC.hotel), "Als Hotel übernehmen", "", "Als Hotel der Reise übernehmen, Zeitraum im Reise-Fenster prüfen", " data-pid=\""+id+"\"");
    if(canStay(p)) as += row("staymark", I(IC.hotel), p.c==="hotel" ? "Keine Unterkunft" : "Als Unterkunft vormerken", "", p.c==="hotel" ? "Aus der Unterkunftsliste nehmen" : "In die Unterkunftsliste der Reise", " data-pid=\""+id+"\"");
  }
  if(!isHs && hasLoc(p) && !p.nl){ var zg = pZiel(evLoc(p) ? evLoc(p).id : p.of || id);
    as += zg ? row("pzopen", "<span class=\"ai\">"+ZBM+"</span>", "Gemerkt", esc(Z(zg.zid).name), "Liegt fürs nächste Mal im Ziel bereit", " data-z=\""+esc(zg.zid)+"\"")
      : row("pmerk", "<span class=\"ai\">"+ZBM+"</span>", "Fürs nächste Mal merken", "", "Im Ziel merken, damit der Ort bei der nächsten Reise dorthin bereitliegt", " data-pid=\""+(p.of || id)+"\""); }
  var sh = "";
  if(hasLoc(p) && !isHs && acct.user) sh += row("chshare", I(IC.send), "Im Chat schicken", "", "Einem Freund im Chat schicken", " data-pid=\""+id+"\"");
  // Privat/Reise/Freunde steht bei Orten unter „Sichtbarkeit“ im Detail-Fenster – nur das Hotel hat dieses Feld nicht
  if(isHs && canPriv()){ var pv = isPrivP(id); sh += row("privp", "<span class=\"ai"+(pv?" on":"")+"\">"+ILOCK+"</span>", pv ? "Privat – wieder für alle" : "Als privat markieren", "", "", " aria-checked=\""+pv+"\""); }
  // Events entfernt (Ferdinand 08.12.): kein Menüpunkt „Events“ mehr am Ort
  if(evLoc(p)) inf += row("evloc", I(IC.pin), "Location", esc(evLoc(p).n), "Ort des Events öffnen", " data-pid=\""+esc(evLoc(p).id)+"\"");
  // alte Event-Einträge bleiben sichtbar, lassen sich aber nicht mehr als Event bearbeiten
  if(hasLoc(p) && !p.nl) inf += odMenuRows(p, row, I);
  inf += row("gmopen", I(IC.ext), "In Google Maps öffnen", "", "Öffnungszeiten, Bewertungen, Fotos");
  var sec = function(t, x){ return x ? "<div class=\"vp-h cm-h\">"+t+"</div>"+x : ""; };
  var h = sec("Planen", pl)+sec("Zuordnen", as)+sec("Teilen", sh)+sec("Infos", inf)+
    (isRO() ? "" : "<button type=\"button\" role=\"menuitem\" data-act=\"moredel\" class=\"del cm-del\" title=\"Punkt aus der Reise entfernen\">"+ic("del")+"<b>Löschen</b></button>");
  jpPopover(id, btn || document.querySelector("#card [data-act=cardmore]"), h, kind || "cardmore");
}
/* ---------- Bildunterschriften: je Foto ein Text, erscheint unten am Foto ---------- */
function captOf(ph){ return ((T().capt||{})[ph]) || ""; }
var CAPQ = [];
var CAPPV = {}, CAPDONE = [], CAPPID = {};
var capEditFlag = false;
function captPrompt(ids, edit, after){ capEditFlag = edit;
  var el = buPop("capPop"); // Bereich von unten (08.12.2026)
  var capSL = el.querySelector && el.querySelector(".cap-list"), capST = capSL ? capSL.scrollTop : 0;
  var keep = {}; el.querySelectorAll && el.querySelectorAll("textarea[data-cap]").forEach(function(x){ keep[x.getAttribute("data-cap")] = x.value; });
  if(after) CAPDONE.push(after);
  ids.forEach(function(x){ if(CAPQ.indexOf(x)<0){ CAPQ.push(x); CAPPV[x] = !!((T().privPh||{})[x]); } });
  var n = CAPQ.length, pv = canPriv(), placeP = function(x){ return isPrivP(phPlace(x)); };
  var lockBtn = function(x){ var on = CAPPV[x] || placeP(x);
    return "<button type=\"button\" class=\"cap-lk"+(on?" on":"")+"\" data-cappv=\""+x+"\" aria-pressed=\""+on+"\""+(placeP(x) ? " disabled title=\"Der Ort ist privat\"" : "")+" aria-label=\""+(on ? "Privat – nur Mitreisende" : "Für alle sichtbar")+"\">"+ILOCK+"</button>"; };
  var allOn = CAPQ.every(function(x){ return CAPPV[x] || placeP(x); });
  var capH = "<div class=\"pop-card cap-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Bildunterschrift\">"+buHead(edit ? "Bildunterschrift" : n===1 ? "Text zum Foto" : "Text zu den Fotos", "data-capx=\"1\"").replace("class=\"x\"", "class=\"x cf-no\"")+(edit ? "" : "<p>Optional – erscheint unten am Foto."+(pv ? " Mit dem Schloss machst du ein Foto privat." : "")+"</p>")+
    (pv && n > 1 ? "<button type=\"button\" class=\"cap-all"+(allOn?" on":"")+"\" data-capall=\"1\" aria-pressed=\""+allOn+"\">"+ILOCK+"<span>"+(allOn ? "Alle privat" : "Alle privat machen")+"</span></button>" : "")+
    "<div class=\"cap-list\">"+CAPQ.map(function(x){ var v = keep[x]!==undefined ? keep[x] : captOf(x);
      return "<div class=\"cap-row\"><div class=\"cap-im\"><img data-ph=\""+x+"\" alt=\"\">"+(pv ? lockBtn(x) : "")+"</div><textarea data-cap=\""+x+"\" rows=\"2\" maxlength=\"500\" placeholder=\"Text zum Foto …\">"+esc(v)+"</textarea></div>"; }).join("")+"</div>"+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go cap-ok\">Speichern</button>"+(edit ? "" : "<button type=\"button\" class=\"pf-alt cf-no\">Überspringen</button>")+
    (CAPDONE.length ? "<button type=\"button\" class=\"pf-alt cap-cancel\">Abbrechen – "+(n===1 ? "Foto nicht hinzufügen" : "Fotos nicht hinzufügen")+"</button>" : "")+"</div></div>";
  buShow(el, capH);
  fillPhotos(el);
  // nach dem Neuaufbau (z. B. Schloss angetippt) an derselben Stelle der Liste bleiben
  var capL2 = el.querySelector(".cap-list"); if(capL2 && capST) capL2.scrollTop = capST;
  // Textfeld wächst mit dem Text (bis etwa ein Drittel des sichtbaren Bereichs), danach scrollt es
  var capFit = function(ta){ var vh = window.visualViewport ? window.visualViewport.height : window.innerHeight, mx = Math.max(110, Math.min(240, Math.round(vh*0.38)));
    ta.style.height = "auto"; ta.style.height = Math.min(mx, ta.scrollHeight + 2)+"px"; };
  el.querySelectorAll("textarea[data-cap]").forEach(function(ta){ capFit(ta); ta.addEventListener("input", function(){ capFit(ta); }); ta.addEventListener("focus", function(){ setTimeout(function(){ capFit(ta); }, 300); }); });
  if(capL2 && capST) capL2.scrollTop = capST;
  var applyPv = function(){
    if(!pv) return; var t = T(), ch = []; t.privPh = t.privPh || {};
    CAPQ.forEach(function(x){ var was = !!t.privPh[x]; if(CAPPV[x] && !was){ t.privPh[x] = 1; ch.push(x); } else if(!CAPPV[x] && was){ delete t.privPh[x]; ch.push(x); } });
    if(ch.length){ phPrivSync(ch); cmResync(); }
    return ch.length;
  };
  var close = function(){ el.hidden = true; el.innerHTML = ""; CAPQ = []; CAPPV = {}; var fs = CAPDONE; CAPDONE = []; fs.forEach(function(f){ try { f(); } catch(e){} }); };
  el.onclick = function(ev){ ev.stopPropagation();
    var lk = ev.target.closest("[data-cappv]"), all = ev.target.closest("[data-capall]");
    if(lk || all){
      if(lk){ var k0 = lk.getAttribute("data-cappv");
        if(CAPPV[k0]){ askConfirm("Foto öffentlich machen?", "Beobachter sehen das Foto dann.", "Öffentlich machen", function(){ CAPPV[k0] = false; captPrompt([], edit); }); return; }
        CAPPV[k0] = true; }
      else { var to = !CAPQ.every(function(x){ return CAPPV[x] || placeP(x); });
        if(!to && CAPQ.some(function(x){ return CAPPV[x]; })){ askConfirm("Alle Fotos öffentlich machen?", "Beobachter sehen die Fotos dann.", "Öffentlich machen", function(){ CAPQ.forEach(function(x){ CAPPV[x] = false; }); captPrompt([], edit); }); return; }
        CAPQ.forEach(function(x){ CAPPV[x] = to; }); }
      captPrompt([], edit); return;
    }
    if(ev.target.closest(".cap-cancel")){
      var gone = CAPQ.slice(), t0 = T(); el.hidden = true; el.innerHTML = ""; CAPQ = []; CAPPV = {}; CAPDONE = [];
      gone.forEach(function(x){ var pid = phPlace(x); CAPPID[x] = pid; if(t0.privPh) delete t0.privPh[x]; delete PHMEM[x]; if(pid) delPhoto(pid, x); else { phWeg(x); idbDo("readwrite", function(st){ st.delete(x); }); var q = phQueue(); q.up = q.up.filter(function(y){ return y!==x; }); phSaveQ(q); } });
      var pids = {}; gone.forEach(function(x){ var pp = CAPPID[x]; if(pp) pids[pp] = 1; });
      Object.keys(pids).forEach(function(pp){ var q0 = t0.places[pp]; if(q0 && q0.k==="photo" && !((t0.photos||{})[pp]||[]).length){ var k0 = dayOf(pp); if(k0) t0.order[k0] = ord(k0).filter(function(y){ return y!==pp; }); delete t0.places[pp]; delete t0.done[pp]; if(t0.times) delete t0.times[pp]; if(sel===pp) sel = null; if(jp && jp.pid===pp) closeJPop(); } });
      save(); if(jp && !$("jPop").hidden) renderJPop(); renderAll();
      toast(gone.length===1 ? "Foto nicht hinzugefügt" : gone.length+" Fotos nicht hinzugefügt", false); return;
    }
    if(ev.target===el || ev.target.closest(".cf-no")){ if(!edit && applyPv()){ save(); if(jp && !$("jPop").hidden) renderJPop(); } close(); }
    else if(ev.target.closest(".cap-ok")){
      var t = T(); t.capt = t.capt || {};
      el.querySelectorAll("textarea[data-cap]").forEach(function(x){ var k = x.getAttribute("data-cap"), v = x.value.trim().slice(0,500); if(v) t.capt[k] = v; else delete t.capt[k]; });
      var npv = applyPv(); close(); save(); if(jp && jp.view) phMetaRefresh(); else if(jp && !$("jPop").hidden) renderJPop();
      if(npv) toast(npv===1 ? "Privatsphäre des Fotos geändert" : "Privatsphäre von "+npv+" Fotos geändert", false);
    } };
  if(edit && !capSL) setTimeout(function(){ var ta = el.querySelector("textarea"); if(ta){ ta.focus(); ta.setSelectionRange(ta.value.length, ta.value.length); } }, 50);
}
var CONFIRM = {
  phdel:["Foto löschen?", "Das Foto wird aus der Reise entfernt, auch für alle Mitreisenden.", "Löschen"],
  cmdel:["Kommentar löschen?", "", "Löschen"],
  deltrip:["Reise löschen?", "Die Reise kommt unter „Gelöschte Reisen“ (unten im Profil) und kann dort wiederhergestellt werden. Bei gemeinsamen Reisen verschwindet sie auch für alle Mitreisenden und Beobachter.", "Löschen"],
  pfdel:["Reise löschen?", "Die Reise kommt unter „Gelöschte Reisen“ (unten im Profil) und kann dort wiederhergestellt werden. Bei gemeinsamen Reisen verschwindet sie auch für alle Mitreisenden und Beobachter.", "Löschen"],
  trippurge:["Endgültig löschen?", "Die Reise wird mit allen Orten, Notizen und Fotos dauerhaft entfernt – auch für alle Mitreisenden. Das kann nicht rückgängig gemacht werden.", "Endgültig löschen"],
  minvdel:["Einladung zurückziehen?", "", "Zurückziehen"],
  fgdel:["Gruppe löschen?", "Die Gruppe wird entfernt. Deine Freunde bleiben, wie sie sind.", "Gruppe löschen"],
  tlkeydel:["Transitland-Schlüssel entfernen?", "Der ÖPNV kommt dann wieder aus OpenStreetMap.", "Entfernen"],
  evkeydel:["Ticketmaster-Schlüssel entfernen?", "Events lassen sich dann erst nach erneutem Eintragen wieder laden.", "Entfernen"]
};
/* Rückfrage „Schwebende Glasinseln“ (Entwurf C, Ferdinand 11.12.2026, BEWEGUNG.md Block 2 Nr. 16): zwei Inseln unten mit 8 px Rand –
   oben Symbol, Titel, Text und die Aktion(en) über die volle Breite, darunter eigene Insel „Abbrechen“. Fährt mit der Feder von unten ein
   (shIn wie jeder Bereich von unten), Wegwischen nach unten oder Tipp daneben = Abbrechen. Gilt für askConfirm und askChoice. */
function cfIc(s){ s = String(s || "");
  return /lösch|entfern/i.test(s) ? "del" : /verlass|beend|zurückzieh|ablehn|auflös/i.test(s) ? "ban" : /offline/i.test(s) ? "download" : /privat/i.test(s) ? "lock" : /standort/i.test(s) ? "pin" : /öffentlich|sichtbar|alle|link/i.test(s) ? "globe" : "info"; }
function cfShow(title, text, acts, no, noHint, icKey){
  var el = $("cfPop"); if(!el){ el = document.createElement("div"); el.id = "cfPop"; el.className = "cfpop"; document.body.appendChild(el); }
  var red = /del|ban/.test(icKey);
  el.innerHTML = "<div class=\"cf-card cfc\" role=\"alertdialog\" aria-modal=\"true\" aria-labelledby=\"cfT\"><div class=\"cfc-i1\"><div class=\"cfc-hd"+((text||"").length > 60 ? " long" : "")+"\">"+
    "<span class=\"cfc-ic"+(red ? " del" : "")+"\">"+ic(icKey)+"</span><div class=\"cfc-tx\"><b id=\"cfT\">"+esc(title)+"</b>"+(text ? "<p>"+esc(text)+"</p>" : "")+"</div></div>"+acts+"</div>"+
    "<button type=\"button\" class=\"cf-no cfc-i2\">"+esc(no || "Abbrechen")+(noHint ? "<small>"+esc(noHint)+"</small>" : "")+"</button></div>";
  var was = el.hidden; el.hidden = false; if(was) shIn(el.firstElementChild);
  var close = function(){ el.hidden = true; el.innerHTML = ""; document.removeEventListener("keydown", key, true); };
  var key = function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); close(); } };
  document.addEventListener("keydown", key, true);
  if(window.matchMedia && matchMedia("(hover: hover)").matches) setTimeout(function(){ var b = el.querySelector(".cf-no"); if(b) b.focus({preventScroll:true}); }, 0);   // Tastatur/Laptop: Esc/Enter; am iPhone kein Fokusrahmen
  return {el:el, close:close};
}
function askConfirm(title, text, ok, fn, no, noHint){
  var del = /lösch|entfern|verlass|beend/i.test(ok);
  var d = cfShow(title, text, "<div class=\"cf-row\"><button type=\"button\" class=\"cf-ok"+(del ? " del" : "")+"\">"+esc(ok)+"</button></div>", no, noHint, cfIc(del ? ok : title+" "+ok));
  d.el.onclick = function(ev){ ev.stopPropagation(); if(ev.target===d.el || ev.target.closest(".cf-no")) d.close(); else if(ev.target.closest(".cf-ok")){ d.close(); fn(); } };
}
function confirmBtn(key, label, sure, act){
  var armed = confirmKey===key;
  return "<button class=\"btn g s"+(armed?" warn":"")+"\" type=\"button\" data-act=\""+(armed?act:"arm")+"\" data-key=\""+key+"\">"+(armed?sure:label)+"</button>";
}
function arm(key){ confirmKey = key; clearTimeout(confirmTimer); confirmTimer = setTimeout(function(){ confirmKey = null; renderSheet(); renderCard(); }, 3500); renderSheet(); renderCard(); }

