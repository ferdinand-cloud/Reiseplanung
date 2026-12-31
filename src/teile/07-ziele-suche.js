/* ---------- Ziele: Orte für später merken, auch ohne geplante Reise ----------
   Ein Ziel ist ein Reise-Datensatz ohne Zeitraum (ziel:1) mit frei wählbarem Namen und Gebiet (orte: Mittelpunkt mit
   Umkreis r oder Rahmen bb = [W, S, O, N]). Speichern, Konto-Abgleich und Teilen laufen damit wie bei Reisen.
   Ein Ziel ist nie die aktive Reise. Besuche und Bewertungen werden nicht kopiert, sondern bei jeder Anzeige aus den
   Reisen gelesen (Verknüpfung zl = "Ziel/Ort" oder gleicher Name in der Nähe). */
var ZR = 30000, ZBM = ic("save");
var zOpen = "", zEdit = null, zLast = null, zFromNt = false; // zFromNt: Ziel aus einer Mitteilung geöffnet (Schließen → Mitteilungen)
function zielIds(){ return Object.keys(S.trips).filter(function(k){ var t = S.trips[k]; return t && t.ziel && !t.arch; }).sort(function(a, b){ return String(S.trips[a].name).localeCompare(S.trips[b].name); }); }
function Z(id){ var t = S.trips[id]; return t && t.ziel && !t.arch ? t : null; }
function zIn(o, p){
  if(!o || !hasLoc(p)) return false;
  if(o.bb){ var m = 0.02; return p.lo >= o.bb[0]-m && p.lo <= o.bb[2]+m && p.la >= o.bb[1]-m && p.la <= o.bb[3]+m; }
  return hasLoc(o) && dist(o, p) <= (o.r || ZR);
}
function zSize(o){ return o.bb ? Math.max(dist({la:o.bb[1], lo:o.bb[0]}, {la:o.bb[3], lo:o.bb[2]})/2, 1000) : (o.r || ZR); }
function zielHas(z, p){ return (z.orte||[]).some(function(o){ return zIn(o, p); }); }
// passendes Ziel für einen Punkt: das kleinste Gebiet, in dem er liegt
function zielFor(p){ var best = "", bs = Infinity; zielIds().forEach(function(id){ (S.trips[id].orte||[]).forEach(function(o){ if(zIn(o, p) && zSize(o) < bs){ bs = zSize(o); best = id; } }); }); return best; }
function zKey(n){ return norm(n).replace(/[^a-z0-9]/g, "").slice(0, 6); }
function samePl(a, b){ return hasLoc(a) && hasLoc(b) && dist(a, b) < 120 && zKey(a.n)===zKey(b.n); }
// schon gemerkt? → {zid, pid}
function zFind(q){ var out = null; zielIds().some(function(zid){ var z = S.trips[zid]; return Object.keys(z.places).some(function(pid){ if(samePl(z.places[pid], q)){ out = {zid:zid, pid:pid}; return true; } return false; }); }); return out; }
function zielNew(name, o){ var t = newTripObj({id:uid("z"), name:String(name||"Neues Ziel").trim().slice(0, 60) || "Neues Ziel", start:"", end:"", orte:o ? [o] : []}); t.ziel = 1; S.trips[t.id] = t; return t.id; }
function zielAdd(zid, q){
  var z = Z(zid); if(!z || !hasLoc(q)) return null;
  var ex = Object.keys(z.places).filter(function(k){ return samePl(z.places[k], q); })[0];
  if(ex) return {id:ex, dup:true};
  var id = uid("w"), p = {id:id, n:String(q.n||"Ort").slice(0, 80), c:CATNAME[q.c] ? q.c : "sight", la:+(+q.la).toFixed(6), lo:+(+q.lo).toFixed(6), addr:String(q.addr||"").slice(0, 120), note:String(q.note||"").slice(0, 400), list:(z.lists[0]||{}).id || null, at:Date.now()};
  if(q.rec) p.rec = q.rec; if(q.gid) p.gid = q.gid; if(q.src && /^https?:\/\//.test(q.src)) p.src = String(q.src).slice(0, 500); if(q.imp) p.imp = String(q.imp).slice(0, 80);
  if(acct.user){ p.by = acct.user.uid; if(PROF && PROF.name) p.byn = PROF.name; }
  z.places[id] = p; return {id:id};
}
// Ort aus einer Photon-Antwort als Gebiet: Rahmen, wenn bekannt, sonst Umkreis nach Art des Orts
function zOrt(f){
  var c = f.geometry.coordinates, pr = f.properties || {}, o = {id:uid("o"), n:pr.name || "", la:+(+c[1]).toFixed(5), lo:+(+c[0]).toFixed(5)};
  if(Array.isArray(pr.extent) && pr.extent.length===4) o.bb = [pr.extent[0], pr.extent[3], pr.extent[2], pr.extent[1]].map(function(x){ return +(+x).toFixed(4); });
  else o.r = {country:800000, state:200000, region:200000, county:60000, city:ZR, town:15000, village:6000}[pr.osm_value || pr.type] || ZR;
  return o;
}
// kein passendes Ziel: Stadt des Orts bestimmen (ohne Netz: Umkreis um den Ort)
function zGuess(q){
  var fb = {n:"", o:{id:uid("o"), n:"", la:+(+q.la).toFixed(5), lo:+(+q.lo).toFixed(5), r:ZR}};
  var a = String(q.addr||"").split(",").map(function(x){ return x.trim(); }).filter(Boolean); fb.n = a.length > 1 ? a[a.length-1] : "";
  if(!navigator.onLine) return Promise.resolve(fb);
  return fetch("https://photon.komoot.io/reverse?lat="+q.la+"&lon="+q.lo+"&lang=de&limit=1").then(function(r){ return r.json(); }).then(function(j){
    var pr = (j && j.features && j.features[0] || {}).properties || {}, city = pr.city || pr.county || pr.state || "";
    if(!city) return fb;
    fb.n = city; fb.o.n = city;
    return fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(city)+"&limit=3&lang=de&osm_tag=place&lat="+(+q.la).toFixed(3)+"&lon="+(+q.lo).toFixed(3)).then(function(r){ return r.json(); }).then(function(j2){
      var f = (j2 && j2.features || []).filter(function(x){ var c = x.geometry && x.geometry.coordinates; return c && dist({la:c[1], lo:c[0]}, q) < 80000; })[0];
      if(!f) return fb; var o = zOrt(f); if(!zIn(o, q)) return fb; return {n:city, o:o};
    }, function(){ return fb; });
  }).catch(function(){ return fb; });
}
/* Ort der Reise fürs nächste Mal merken (besucht oder Wunschliste): im passenden Ziel, Reise-Ort wird mit zl verknüpft */
function pZiel(pid){ var p = T().places[pid]; if(!p) return null;
  if(p.zl){ var a = p.zl.split("/"), z = Z(a[0]); if(z && z.places[a[1]]) return {zid:a[0], pid:a[1]}; }
  return hasLoc(p) ? zFind(p) : null; }
function pMerk(pid){ var p = T().places[pid]; closeJpMore(); if(!p) return; if(evLoc(p)){ pid = evLoc(p).id; p = evLoc(p); }
  merken({n:p.n, c:p.c, la:p.la, lo:p.lo, addr:p.addr||"", note:p.note||"", gid:p.gid, rec:p.rec, from:pid, tid:S.cur}); }
var zBusy = false;
function merken(q){
  if(!q || !hasLoc(q)){ toast("Dieser Ort hat keine Lage und kann nicht gemerkt werden.", false); return; }
  var ex = zFind(q); if(ex){ zToast("„"+q.n+"“ ist schon in „"+Z(ex.zid).name+"“ gemerkt", ex); return; }
  var zid = zielFor(q); if(zid){ zielMerk(zid, q, false); return; }
  if(zBusy) return; zBusy = true;
  zGuess(q).then(function(g){ zBusy = false; var n = g.n || q.n || "Neues Ziel"; if(!g.o.n) g.o.n = n; zielMerk(zielNew(n, g.o), q, true); });
}
function zielMerk(zid, q, neu){
  var r = zielAdd(zid, q); if(!r) return;
  var ft = q.from && S.trips[q.tid], fp = ft && ft.places[q.from]; if(fp && !isViewerOf(q.tid)) fp.zl = zid+"/"+r.id;
  var zp = Z(zid).places[r.id]; if(!r.dup){ var vb = zDoneN(zid, zp); if(vb) zp.vb = vb; else delete zp.vb; }
  save(); zLast = {zid:zid, pid:r.id};
  zToast("„"+q.n+"“ gemerkt in „"+Z(zid).name+"“"+(neu ? " · neues Ziel" : ""), zLast);
  if(profOpen) renderProfile(); if(dcPage) renderDc(); if(sel==="poi" && poiSel) renderCard(); if(chOpen) renderChMsgs(false);
}
function zToast(msg, ref){
  zLast = ref; tShow({msg:msg, ic:"mark", btn:"<button type=\"button\" data-act=\"zchg\">Ändern</button>", ms:6000});
}
// gemerkten Ort in ein anderes oder neues Ziel verschieben
function zChoose(){
  var L = zLast, z0 = L && Z(L.zid), p = z0 && z0.places[L.pid]; $("toast").hidden = true; if(!p) return;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Ziel wählen\"><div class=\"pop-head\"><h4>„"+esc(p.n)+"“ merken in …</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list\">";
  zielIds().forEach(function(zid){ var z = S.trips[zid]; h += "<button type=\"button\" data-act=\"zmove\" data-z=\""+esc(zid)+"\" aria-pressed=\""+(zid===L.zid)+"\"><span class=\"ls-th ico zic\" style=\"--cc:"+tripColor(zid)+"\">"+ZBM+"</span><span>"+esc(z.name)+"</span></button>"; });
  h += "<button type=\"button\" data-act=\"zmove\" data-z=\"\"><span class=\"ls-th ico zic\" style=\"--cc:var(--muted)\">＋</span><span>Neues Ziel …</span></button></div></div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
function zMove(to){
  var L = zLast, z0 = L && Z(L.zid), p = z0 && z0.places[L.pid]; closeCatPop(); if(!p || to===L.zid) return;
  var neu = !to; if(neu) to = zielNew(p.n, {id:uid("o"), n:p.n, la:p.la, lo:p.lo, r:ZR});
  var z1 = Z(to); if(!z1) return;
  delete z0.places[L.pid];
  var dup = Object.keys(z1.places).filter(function(k){ return samePl(z1.places[k], p); })[0];
  if(!dup) z1.places[p.id] = p;
  if(!zielHas(z1, p)) z1.orte.push({id:uid("o"), n:p.n, la:p.la, lo:p.lo, r:ZR});
  zLast = {zid:to, pid:dup || p.id};
  var oref = L.zid+"/"+L.pid, nref = to+"/"+(dup || p.id);
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(t && !t.ziel) Object.keys(t.places||{}).forEach(function(k){ if(t.places[k] && t.places[k].zl===oref) t.places[k].zl = nref; }); });
  save();
  if(neu){ zOpen = to; zEdit = zEditFrom(to); profTab = "ziele"; if(profOpen) renderProfile(); else openProfile(); zRenderEdit(true); toast("Neues Ziel angelegt: gib ihm einen Namen", false); return; }
  toast("„"+p.n+"“ liegt jetzt in „"+z1.name+"“", false); if(profOpen) renderProfile();
}
/* Stand eines gemerkten Orts in den Reisen: geplant, besucht, Bewertung */
function zVisits(t, k){ return [k].concat(Object.keys(t.places).filter(function(x){ return t.places[x] && t.places[x].of===k; })); }
function zPlanned(t, x){ return Object.keys(t.order||{}).some(function(dk){ return (t.order[dk]||[]).indexOf(x) > -1; }); }
// alle Vorkommen eines gemerkten Orts in den Reisen (je Reise einmal)
function zRefs(zid, p){
  var out = [], ref = zid+"/"+p.id;
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || t.arch || t.seed) return;
    Object.keys(t.places||{}).some(function(k){ var q = t.places[k]; if(!q || q.of) return false;
      if(q.zl!==ref && !samePl(q, p)) return false;
      var vs = zVisits(t, k); out.push({tid:tid, pid:k, done:vs.some(function(x){ return (t.done||{})[x]; }), planned:vs.some(function(x){ return zPlanned(t, x); }), rating:rateOfT(t, tid, k)});
      return true; }); });
  return out;
}
// Stand für die Anzeige: eine offene Planung vor einem früheren Besuch
function zStatus(zid, p){ var rs = zRefs(zid, p); return rs.filter(function(r){ return r.planned && !r.done; })[0] || rs.filter(function(r){ return r.done; })[0] || rs[0] || null; }
/* Gemerkt = noch nicht besucht. Besuche, die es beim Merken schon gab (vb), zählen nicht: wer einen besuchten Ort fürs nächste Mal
   merkt, sieht ihn unter „Gemerkt“, bis er ihn erneut besucht. Danach steht er unter „Besucht auf Reisen“, bleibt aber im Ziel. */
function zDoneN(zid, p){ return zRefs(zid, p).filter(function(r){ return r.done; }).length; }
function zIsVis(zid, p){ return zDoneN(zid, p) > (p.vb || 0); }
function zOpenPl(zid){ var z = Z(zid); return z ? Object.keys(z.places).map(function(k){ return z.places[k]; }).filter(function(p){ return !p.of && !zIsVis(zid, p); }) : []; }
// besuchte Orte aus Reisen im Gebiet des Ziels, die nicht gemerkt waren
function zVisited(zid){
  var z = Z(zid), out = []; if(!z) return out;
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || t.arch || t.seed) return;
    Object.keys(t.places||{}).forEach(function(k){ var q = t.places[k]; if(!q || q.of || q.k==="hotel" || !hasLoc(q) || !zielHas(z, q)) return;
      if(q.zl && q.zl.indexOf(zid+"/")===0 && z.places[q.zl.slice(zid.length+1)]) return;
      if(!zVisits(t, k).some(function(x){ return (t.done||{})[x]; })) return;
      if(Object.keys(z.places).some(function(x){ return samePl(z.places[x], q); })) return;
      out.push({tid:tid, p:q, rating:rateOfT(t, tid, k)}); }); });
  Object.keys(z.places).forEach(function(pid){ var p = z.places[pid]; if(p.of || !zIsVis(zid, p)) return;
    var r = zRefs(zid, p).filter(function(x){ return x.done; }).pop(), t = S.trips[r.tid]; out.push({tid:r.tid, p:t.places[r.pid], rating:r.rating, zp:pid}); });
  return out;
}
/* Reise angelegt: gemerkte Orte aus passenden Zielen anbieten (einmal fragen) */
function zMatchTrip(t){
  var pts = (t.orte||[]).concat(t.hotels||[]).filter(hasLoc);
  return zielIds().filter(function(zid){ var z = S.trips[zid]; return pts.some(function(p){ return zielHas(z, p) || (z.orte||[]).some(function(o){ return hasLoc(o) && dist(o, p) < 40000; }); }); });
}
function zLinked(t, zid, p){ var ref = zid+"/"+p.id; return Object.keys(t.places).some(function(k){ var q = t.places[k]; return q && (q.zl===ref || samePl(q, p)); }); }
function zOfferItems(tid){
  var t = S.trips[tid], out = []; if(!t || t.ziel) return out;
  zMatchTrip(t).forEach(function(zid){ var z = S.trips[zid]; Object.keys(z.places).forEach(function(pid){ var p = z.places[pid]; if(hasLoc(p) && !p.of && !zLinked(t, zid, p) && !zIsVis(zid, p)) out.push({zid:zid, p:p}); }); });
  return out;
}
function zOffer(tid){
  var it = zOfferItems(tid); if(!it.length) return;
  var zs = []; it.forEach(function(x){ if(zs.indexOf(x.zid) < 0) zs.push(x.zid); });
  askConfirm(it.length+(it.length===1 ? " gemerkter Ort" : " gemerkte Orte")+" aus "+zs.map(function(z){ return "„"+S.trips[z].name+"“"; }).join(", "),
    "In dieser Reise merken? Was du dort besuchst und bewertest, siehst du danach auch im Ziel.", "Übernehmen", function(){ zTake(tid, it); }, "Erstmal nicht", "(ist später noch möglich)");
}
/* direkt nach dem Anlegen: kein Dialog über der neuen Reise, sondern ein Hinweis unten mit „Übernehmen“ */
function zOfferHint(tid){
  var it = zOfferItems(tid); if(!it.length) return;
  var zs = []; it.forEach(function(x){ if(zs.indexOf(x.zid) < 0) zs.push(x.zid); });
  tShow({msg:it.length+(it.length===1 ? " gemerkter Ort" : " gemerkte Orte")+" aus "+zs.map(function(z){ return "„"+S.trips[z].name+"“"; }).join(", "), ic:"mark", btn:"<button type=\"button\" data-act=\"zofferhint\" data-tid=\""+esc(tid)+"\">Übernehmen</button>", ms:9000});
}
function zTake(tid, it){
  var t = S.trips[tid]; if(!t) return;
  it.forEach(function(x){ var p = x.p, id = uid("w"), q = {id:id, n:p.n, c:p.c, la:p.la, lo:p.lo, addr:p.addr||"", note:p.note||"", list:(t.lists[0]||{}).id || null, zl:x.zid+"/"+p.id};
    if(p.rec) q.rec = p.rec; if(p.gid) q.gid = p.gid; t.places[id] = q; });
  save(); dirty(); renderAll(); toast(it.length+(it.length===1 ? " Ort ist" : " Orte sind")+" jetzt gemerkt", false);
}
/* Ziel in Karte und Liste zeigen (zSel): statt der Reise die Orte des Ziels, „Gemerkt“ und „Besucht auf Reisen“.
   Die aktive Reise (S.cur) bleibt dabei unverändert; wechselt sie (anderswo geöffnet), endet die Ziel-Ansicht. */
var zSel = "", zSelCur = "", ZSMK = [];
(function(){ var a = String(lsGet("rp-zsel")||"").split("|"); zSel = a[0] || ""; zSelCur = a[1] || ""; })();
/* Stöbern: keine Reise gewählt, Karte frei verschiebbar (ÖPNV, Bezirke, Leihräder nach Kartenausschnitt). Läuft als Sonderfall der Ziel-Ansicht
   (zSel = BRW): Reise-Inhalte ausgeblendet, destNow() liefert nichts → ctxSync() nimmt nur die Kartenmitte. */
var BRW = "~brw";
function brwOn(){ return zsOn()===BRW; }
function brwView(){ var a = String(lsGet("rp-brwv")||"").split(",").map(Number); return a.length===3 && a.every(isFinite) ? {la:a[0], lo:a[1], z:a[2]} : null; }
function brwHTML(){
  return "<div class=\"zs-list brw\"><div class=\"zs-head\"><span class=\"ls-th ico zic\" style=\"--cc:#5b6b7a\">"+ic("globe")+"</span><span class=\"zs-t\"><b>Welt</b><small>Keine Reise gewählt</small></span>"+
    "<button type=\"button\" class=\"x zx\" data-act=\"zsclose\" aria-label=\"Welt verlassen\">×</button></div>"+
    "<p class=\"note\">Verschiebe die Karte frei. ÖPNV, Bezirke und Leihräder schaltest du über die Kartenebenen ein – die Linien erscheinen, sobald du näher heranzoomst.</p></div>";
}
function zsOn(){ if(zSel && (!S || (zSel!==BRW && !Z(zSel)) || zSelCur!==S.cur)){ zSel = ""; lsSet("rp-zsel", ""); } return zSel; }
function zsSet(zid){ zSel = zid || ""; zSelCur = S.cur; lsSet("rp-zsel", zSel ? zSel+"|"+S.cur : ""); sel = null; poiSel = null; }
// Orte des Ziels: k "m" = gemerkt (pid im Ziel), k "v" = besucht auf einer Reise (tid/pid, zp = gemerkter Ort im Ziel)
function zsItems(zid){
  var out = [];
  zOpenPl(zid).sort(function(a, b){ return (b.at||0) - (a.at||0) || String(a.n).localeCompare(b.n); }).forEach(function(p){ out.push({k:"m", p:p, pid:p.id}); });
  zVisited(zid).forEach(function(x){ out.push({k:"v", p:x.p, pid:x.p.id, tid:x.tid, rating:x.rating, zp:x.zp || ""}); });
  return out;
}
function zsQ(zid, it){ var p = it.p, q = {n:p.n, c:p.c, la:p.la, lo:p.lo, addr:p.addr||""}; if(it.k==="m") q.zr = zid+"/"+it.pid; else if(it.zp) q.zr = zid+"/"+it.zp; return q; }
function zsShow(zid, it){
  var q = zsQ(zid, it); if(!hasLoc(q)) return;
  closeLsPage(); closeProfile(); closeGsPage(); closeDcPage();
  poiSel = q; sel = null; select("poi");
  if(!desktop.matches) setSheet("min");
  if(map) setTimeout(function(){ revealPoint(q, 15, true); }, 60);
}
function zsFit(zid){
  var z = Z(zid); if(!z || !map) return;
  var pts = zsItems(zid).map(function(x){ return x.p; }).filter(hasLoc);
  if(!pts.length) (z.orte||[]).forEach(function(o){ if(o.bb) pts.push({la:o.bb[1], lo:o.bb[0]}, {la:o.bb[3], lo:o.bb[2]}); else if(hasLoc(o)){ var d = (o.r || ZR)/111000; pts.push({la:o.la-d, lo:o.lo-d}, {la:o.la+d, lo:o.lo+d}); } });
  if(pts.length===1) pts.push({la:pts[0].la+0.008, lo:pts[0].lo+0.008}, {la:pts[0].la-0.008, lo:pts[0].lo-0.008});
  if(pts.length) fitPoints(pts, 1.6);
}
// Liste der Ziel-Orte (im Blatt der Karte und auf der Seite „Liste“)
function zsListHTML(zid, ctx){
  var z = Z(zid); if(!z) return "";
  var it = zsItems(zid), m = it.filter(function(x){ return x.k==="m"; }), v = it.filter(function(x){ return x.k==="v"; });
  var row = function(x, i){ var p = x.p, st = x.k==="m" ? zStatusText(zStatus(zid, p)) : "", RR = x.k==="v" && RATES.filter(function(r){ return r[0]===x.rating; })[0];
    var sub = x.k==="m" ? [st || esc(CATNAME[p.c]||""), p.rec && p.rec.name ? "von "+esc(atn(p.rec.name)) : ""] : [esc((S.trips[x.tid]||{}).name || "Reise"), RR ? "<i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : ""];
    return "<button type=\"button\" class=\"ls-row\" data-act=\"zsgo\" data-i=\""+i+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"ls-t\"><b>"+esc(p.n)+"</b><small>"+sub.filter(Boolean).join(" · ")+"</small></span>"+(hasLoc(p) ? "<span class=\"ls-go\">"+MAPGO+"</span>" : "")+"</button>"; };
  var h = "<div class=\"zs-head\"><span class=\"ls-th ico zic\" style=\"--cc:"+tripColor(zid)+"\">"+ZBM+"</span><span class=\"zs-t\"><b>"+esc(z.name)+"</b><small>Ziel · "+m.length+" gemerkt"+(v.length ? " · "+v.length+" besucht" : "")+"</small></span>"+
    "<button type=\"button\" class=\"zh-ed\" data-act=\"zsplan\" data-z=\""+esc(zid)+"\" data-ctx=\""+ctx+"\" aria-label=\"Reise hierhin planen\">"+ic("cal")+"</button>"+
    (ctx==="map" ? "<button type=\"button\" class=\"x zx\" data-act=\"zsclose\" aria-label=\"Ziel schließen\">×</button>" : "")+"</div>";
  h += "<div class=\"nt-sec\">Gemerkt · "+m.length+"</div>"+(m.length ? "<div class=\"ag-grp ls-list\">"+m.map(function(x){ return row(x, it.indexOf(x)); }).join("")+"</div>" : "<p class=\"note\">Noch nichts gemerkt. Tippe auf der Karte, in Entdecken oder im Chat auf das Merken-Zeichen.</p>");
  if(v.length) h += "<div class=\"nt-sec\">Besucht auf Reisen · "+v.length+"</div><div class=\"ag-grp ls-list\">"+v.map(function(x){ return row(x, it.indexOf(x)); }).join("")+"</div>";
  return "<div class=\"zs-list\">"+h+"</div>";
}
/* Auswahl in Karte, Liste und Entdecken: laufende und kommende Reisen direkt (laufende zuerst),
   Ziele und vergangene Reisen über je einen Knopf mit eigenem Pop-up (Suche, scrollbare Liste). ctx: "map" | "ls" | "dc" */
function tripOpenSt(id){ return tripStatus(S.trips[id])!=="done"; }
function scopeAll(ctx){ return ctx==="ls" ? lsTripIds() : ctx==="dc" && noTrip() ? [] : liveIds(); }
function scopeNow(ctx){ return scopeAll(ctx).filter(function(id){ return tripOpenSt(id) && !isViewerOf(id); }).sort(function(a, b){ return tripCmp(S.trips[a], S.trips[b]); }); }
function scopePast(ctx){ return scopeAll(ctx).filter(function(id){ return !tripOpenSt(id) && !isViewerOf(id); }).sort(function(a, b){ return String(S.trips[b].end||"").localeCompare(String(S.trips[a].end||"")); }); }
// beobachtete Reisen (fremde, nur ansehen) eigener Knopf – sehen nicht aus wie eigene Reisen
function scopeObs(ctx){ return scopeAll(ctx).filter(isViewerOf).sort(function(a, b){ return nowFirst(S.trips[a], S.trips[b]) || String(S.trips[b].start||"").localeCompare(String(S.trips[a].start||"")); }); }
// Name des Besitzers einer fremden Reise („@name“), lädt das Profil einmal nach
var OWNN = {};
function ownerName(id){ var m = META[id], u = m && m.owner; if(!u) return "";
  var f = FR.friends.filter(function(x){ return x.uid===u; })[0]; if(f && f.name) return atn(f.name); if(INVN[u]) return atn(INVN[u]); if(OWNN[u]) return atn(OWNN[u]);
  if(!(u in OWNN) && typeof fbDb!=="undefined" && fbDb){ OWNN[u] = ""; fbDb.collection("profiles").doc(u).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ OWNN[u] = pv.name; renderTop(); stsRedo(); } }, function(){}); }
  return ""; }
function obsSub(id){ var o = ownerName(id); return "Beobachtet"+(o ? " · von "+o : ""); }
function scopeCur(ctx){ if(ctx==="dc"){ var tg = dcTgt(); return tg ? tg.id : ""; } if(ctx==="ls" && brwOn()) return S.cur; return zsOn() || S.cur; }
function scopeBtns(ctx){
  var nz = zielIds().length, np = scopePast(ctx).length, no = scopeObs(ctx).length, cur = scopeCur(ctx), b = function(k, ico, lbl, n, on){
    return "<button type=\"button\" class=\"sc-b"+(on ? " on" : "")+"\" data-act=\"scopepop\" data-k=\""+k+"\" data-ctx=\""+ctx+"\" aria-haspopup=\"dialog\"><span class=\"sc-i\">"+ico+"</span><span class=\"sc-l\">"+lbl+"</span><small"+(on && ctx==="dc" && cur && S.trips[cur] ? " class=\"sc-cur\">"+esc(S.trips[cur].name||"") : ">"+n)+"</small></button>"; };
  if(ctx==="map") return "<div class=\"sc-btns\">"+b("brw", ic("roam"), "Welt", "", cur===BRW).replace("data-act=\"scopepop\"", "data-act=\"brw\"").replace(" aria-haspopup=\"dialog\"", "")+
    (nz ? b("z", ZBM, "Ziele", nz, false) : "")+(np ? b("past", ic("trip"), "Vergangene Reisen", np, false) : "")+(no ? b("obs", ic("eye"), "Beobachtete Reisen", no, false) : "")+"</div>";
  if(!nz && !np && !no) return "";
  return "<div class=\"sc-btns\">"+(nz ? b("z", ZBM, "Ziele", nz, ctx==="dc" && !!Z(cur)) : "")+(np ? b("past", ic("trip"), "Vergangene Reisen", np, ctx==="dc" && !!cur && scopePast(ctx).indexOf(cur) > -1) : "")+
    (no ? b("obs", ic("eye"), "Beobachtete Reisen", no, ctx==="dc" && !!cur && scopeObs(ctx).indexOf(cur) > -1) : "")+"</div>";
}
function scopePop(k, ctx){
  var zz = k==="z", ob = k==="obs", ids = zz ? zielIds() : ob ? scopeObs(ctx) : scopePast(ctx), cur = scopeCur(ctx), ttl = zz ? "Ziele" : ob ? "Beobachtete Reisen" : "Vergangene Reisen";
  var h = "<div class=\"pop-card zpop scpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+ttl+"\"><div class=\"pop-head\"><h4>"+ttl+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<input type=\"search\" class=\"frp-q sc-q\" placeholder=\""+(zz ? "Ziel suchen" : "Reise suchen")+"\" aria-label=\""+(zz ? "Ziel suchen" : "Reise suchen")+"\" data-none=\""+(zz ? "Kein Ziel gefunden" : "Keine Reise gefunden")+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\"><div class=\"pop-list sc-list\">";
  ids.forEach(function(id){ var t = S.trips[id], sub = zz ? [zOpenPl(id).length+" gemerkt", zVisited(id).length ? zVisited(id).length+" besucht" : ""].filter(Boolean).join(" · ") : lsTripSub(t)+(ob ? " · "+obsSub(id) : "");
    h += "<button type=\"button\" data-act=\"scopeset\" data-ctx=\""+ctx+"\" data-v=\""+esc(id)+"\" data-frn=\""+esc(((t.name||"")+" "+(zz ? (t.orte||[]).map(function(o){ return o.n||""; }).join(" ") : (t.start||"").slice(0, 4))).toLowerCase())+"\" aria-pressed=\""+(id===cur)+"\">"+
      (zz ? "<span class=\"ls-th ico zic\" style=\"--cc:"+tripColor(id)+"\">"+ZBM+"</span>" : ob ? "<span class=\"sc-dot sc-obs\">"+ic("eye")+"</span>" : "<span class=\"sc-dot\"><i class=\"dc-tdot\" style=\"--cc:"+tripColor(id)+"\"></i></span>")+"<span class=\"sc-n\">"+esc(t.name || (zz ? "Ziel" : "Reise"))+"<small>"+esc(sub)+"</small></span></button>"; });
  h += "</div></div>";
  closeJpMore(); closeMenus(); $("catPop").innerHTML = h; $("catPop").hidden = false;
}
function scopeSet(ctx, v){
  closeCatPop(); closeJpMore();
  if(ctx==="dc"){ dcSetScope(v); return; }
  if(Z(v)){ zsSet(v); closeMenus(); renderAll(); if(ctx==="map") zsFit(v); return; }
  if(!S.trips[v]) return;
  zsSet("");
  if(v!==S.cur){ grpSel = ""; S.cur = v; save(); tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); }
  closeMenus(); renderAll(); fitDay();
}
/* gemerkten Ort auf der Karte zeigen (wie ein neuer Ort: in die aktuelle Reise übernehmen, Route …) */
function zShow(zid, pid){
  var z = Z(zid), p = z && z.places[pid]; if(!p || !hasLoc(p)) return;
  closeProfile(); closeGsPage(); closeDcPage();
  poiSel = {n:p.n, c:p.c, la:p.la, lo:p.lo, addr:p.addr||"", zr:zid+"/"+pid}; sel = null; select("poi");
  if(map) revealPoint(poiSel, 15, true);
}
/* Reise eines anderen Eintrags zur aktuellen machen (wie „Reise öffnen“), ohne Ansichten zu schließen */
function tripSwitch(id){ if(!S.trips[id] || id===S.cur) return; grpSel = ""; S.cur = id; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); }
/* Mitreisende & Beobachter als eigenes Pop-up (aus dem ⋯-Menü der Kachel und aus „Reise bearbeiten“) */
var shIsOpen = false;
function shOpen(id){ if(id && id!==S.cur) tripSwitch(id); shIsOpen = true; shRender(); }
function shClose(){ shIsOpen = false; var el = $("shPop"); if(el){ el.hidden = true; el.innerHTML = ""; } }
function shSummary(){ var m = META[S.cur]; if(!acct.user || !m) return "Freunde einladen"; var n = (m.members||[]).length - 1, iv = (m.invites||[]).length; return n > 0 ? n+(n===1 ? " Person" : " Personen")+(iv ? " · "+iv+" eingeladen" : "") : iv ? iv+" eingeladen" : "Freunde einladen, Rollen verwalten"; }
function shRender(){
  if(!shIsOpen) return; var el = $("shPop");
  if(!el){ el = document.createElement("div"); el.id = "shPop"; el.className = "acctpop shpop"; el.hidden = true; document.body.appendChild(el);   // versteckt anlegen: beim ersten Öffnen fuhr der Bereich sonst nicht ein (Messung 10.12.2026)
    el.addEventListener("click", function(e){ if(e.target===el) shClose(); }); }
  var card = el.querySelector(".ag-card"), st = card ? card.scrollTop : 0;
  el.innerHTML = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Mitreisende und Beobachter\"><button type=\"button\" class=\"ag-x\" data-act=\"shclose\" aria-label=\"Schließen\">×</button><div class=\"sh-t\"><b>Mitreisende &amp; Beobachter</b><small>"+esc(T().name||"Reise")+"</small></div>"+shareBlock()+"</div>";
  var was = el.hidden; el.classList.add("bupop"); el.hidden = false; card = el.querySelector(".ag-card"); if(card) card.scrollTop = st; if(was) shIn(card);   // Bereich von unten (08.12.2026)
}
/* Zeitraum-Kalender: erster Tipp Anreise, zweiter Tipp Abreise, dazwischen markiert */
var rng = null;
function rngKey(dt){ return dt.getFullYear()+"-"+String(dt.getMonth()+1).padStart(2,"0")+"-"+String(dt.getDate()).padStart(2,"0"); }
/* which: "start"/"end" (Reise) oder "hotels.0.from"/"orte.1.to" (Hotel/Ort im Formular) */
function rngGet(k){ var o = tdraft; k.split(".").forEach(function(x){ o = o == null ? o : o[x]; }); return o || ""; }
function rngOpen(which){
  if(!tdraft) return; var it = /^(hotels|orte)\.\d+\.(from|to)$/.test(which) ? which.replace(/\.(from|to)$/, "") : "";
  var fs = it ? it+".from" : "start", fe = it ? it+".to" : "end", s = rngGet(fs), e = rngGet(fe); which = /(end|to)$/.test(which) ? "end" : "start";
  if(it && !s && !e && tdraft.start){ var base0 = tdraft.start; }
  var base = new Date(((which==="end" && e) || s || e || base0 || rngKey(new Date()))+"T12:00");
  rng = {s:s, e:e, fs:fs, fe:fe, it:it, y:base.getFullYear(), m:base.getMonth(), ph:(which==="end" && s) ? "end" : "start",
    lo:it ? tdraft.start || "" : "", hi:it ? tdraft.end || "" : ""}; // Hotel/Ort: nur innerhalb der Reise
  var el = $("rngPop"); if(!el){ el = document.createElement("div"); el.id = "rngPop"; el.className = "pop bu-top rngpop"; document.body.appendChild(el);
    el.onclick = function(ev){ ev.stopPropagation(); var b = ev.target.closest("[data-r]");
      if(ev.target===el) return rngClose(true);
      if(!b) return; var r = b.getAttribute("data-r");
      if(r==="prev" || r==="next"){ rng.m += r==="prev" ? -1 : 1; if(rng.m < 0){ rng.m = 11; rng.y--; } if(rng.m > 11){ rng.m = 0; rng.y++; } rngRender(); }
      else if(r==="ok") rngClose(true);
      else if(r==="clear"){ rng.s = ""; rng.e = ""; rng.ph = "start"; rngRender(); }
      else rngPick(r);
    };
    document.addEventListener("keydown", function(ev){ if(ev.key==="Escape" && rng){ ev.stopPropagation(); rngClose(true); } }, true);
  }
  var was = el.hidden; el.hidden = false; rngRender(); if(was) shIn(el.firstElementChild);   // Bereich von unten (08.12.2026)
}
function rngPick(k){
  if((rng.lo && k < rng.lo) || (rng.hi && k > rng.hi)) return;
  if(rng.ph==="start" || !rng.s){ rng.s = k; rng.e = ""; rng.ph = "end"; rngRender(); return; }
  if(k < rng.s){ rng.s = k; rngRender(); return; }
  rng.e = k; rngRender(); setTimeout(function(){ if(rng) rngClose(true); }, 260);
}
function rngClose(apply){
  var el = $("rngPop"); if(el){ el.hidden = true; el.innerHTML = ""; }
  var zm = apply && rng && tdraft && /^orte\.(\d+)$/.exec(rng.it);
  if(zm && ortChainOn(tdraft)){ ortDates(+zm[1], rng.s, rng.e); renderSheet(); }
  else if(apply && rng && tdraft){ var oe = rngGet(rng.fe); setPath(tdraft, rng.fs, rng.s); setPath(tdraft, rng.fe, rng.e || (rng.s && oe && oe >= rng.s ? oe : ""));
    if(!rng.it && ortChainOn(tdraft) && tdraft.orte.every(function(o){ return o.nn!=null; })){ ortChain(tdraft); if(tfClampItemsK("hotels")) toast("Zeiträume von Hotels an die Reise angepasst", false); }
    else if(!rng.it && tfClampItems()) toast("Zeiträume von Hotels/Orten an die Reise angepasst", false);
    renderSheet(); }
  rng = null;
  if(tdraft && tdraft.pl){ var pd = tdraft; tdraft = null; // Zeitraum im Planer: sofort übernehmen
    if(apply && parseD(pd.start) && parseD(pd.end)){ if(pd.opt){ pd.opt = false; pd.orte.forEach(function(o){ delete o.nn; o.from = ""; o.to = ""; }); ortInit(pd, true); } plCommit(pd); } else plRender(); }
}
/* Von/Bis von Hotels und Orten in den Reisezeitraum ziehen; ganz außerhalb: leeren (= ganze Reise) */
function tfClampItems(){ return tfClampItemsK("hotels", "orte"); }
function tfClampItemsK(){
  var d = tdraft, a = d && d.start, b = d && d.end, ch = false; if(!a || !b) return false;
  [].slice.call(arguments).forEach(function(kind){ (d[kind]||[]).forEach(function(x){
    var f = x.from || "", t = x.to || "", f2 = f, t2 = t;
    if((f && f > b) || (t && t < a)){ f2 = ""; t2 = ""; }
    else { if(f && f < a) f2 = a; if(t && t > b) t2 = b; }
    if(f2!==f || t2!==t){ x.from = f2; x.to = t2; ch = true; }
  }); });
  return ch;
}
function rngRender(){
  var el = $("rngPop"); if(!el || !rng) return;
  var first = new Date(rng.y, rng.m, 1, 12), lead = (first.getDay() + 6) % 7, nd = new Date(rng.y, rng.m + 1, 0, 12).getDate(), today = rngKey(new Date());
  var g = ["Mo","Di","Mi","Do","Fr","Sa","So"].map(function(w){ return "<i>"+w+"</i>"; }).join("");
  for(var i = 0; i < lead; i++) g += "<span></span>";
  for(var d = 1; d <= nd; d++){
    var k = rngKey(new Date(rng.y, rng.m, d, 12)), c = "rng-d";
    if(k===rng.s) c += " s"; if(k===rng.e) c += " e"; if(rng.s && rng.e && k > rng.s && k < rng.e) c += " in";
    if(rng.s && rng.e && rng.s!==rng.e) c += k===rng.s ? " rs" : k===rng.e ? " re" : "";
    if(k===today) c += " today";
    var off = (rng.lo && k < rng.lo) || (rng.hi && k > rng.hi); if(off) c += " off";
    g += "<button type=\"button\" class=\""+c+"\" data-r=\""+k+"\" aria-pressed=\""+(k===rng.s || k===rng.e)+"\""+(off ? " disabled" : "")+">"+d+"</button>";
  }
  var mt = first.toLocaleDateString("de-DE", {month:"long", year:"numeric"});
  var isH = rng.it.indexOf("hotels")===0, l1 = rng.it ? (isH ? "Check-in" : "Von") : "Anreise", l2 = rng.it ? (isH ? "Check-out" : "Bis") : "Abreise";
  var sum = rng.s ? tfPillTxt("d", rng.s)+" – "+(rng.e ? tfPillTxt("d", rng.e) : "…") : l1+" wählen";
  var n = tfNights({start:rng.s, end:rng.e});
  el.innerHTML = "<div class=\"pop-card rng\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Zeitraum wählen\">"+buHead("Zeitraum wählen", "data-r=\"ok\"")+
    "<div class=\"rng-top\"><b>"+esc(sum)+"</b><small>"+esc(n || (rng.ph==="end" ? "Jetzt "+l2+" wählen" : "Erst "+l1+", dann "+l2+" antippen"))+"</small></div>"+
    "<div class=\"rng-nav\"><button type=\"button\" data-r=\"prev\" aria-label=\"Voriger Monat\">‹</button><span>"+esc(mt)+"</span><button type=\"button\" data-r=\"next\" aria-label=\"Nächster Monat\">›</button></div>"+
    "<div class=\"rng-g\">"+g+"</div>"+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go rng-ok\" data-r=\"ok\">Fertig</button>"+(rng.s ? "<button type=\"button\" class=\"pf-alt\" data-r=\"clear\">Leeren</button>" : "")+"</div></div>";
}
/* Zeitraum im Reiseformular: kompakte Felder mit lesbarem Datum, Nächte als Hinweis */
function tfPillTxt(typ, v){
  if(typ!=="d") return v;
  var dt = new Date(v+"T12:00"); if(isNaN(dt)) return v;
  var o = {weekday:"short", day:"numeric", month:"short"}; if(dt.getFullYear()!==new Date().getFullYear()) o.year = "2-digit";
  return dt.toLocaleDateString("de-DE", o).replace(/^(\w+)\.,/, "$1,");
}
function tfNights(d){
  if(!d.start || !d.end) return ""; var n = Math.round((new Date(d.end+"T12:00") - new Date(d.start+"T12:00"))/864e5);
  return n>0 ? n+(n===1?" Nacht":" Nächte") : (n===0 ? "Tagesausflug" : "");
}
function tfPillSync(t){
  var p = t.closest && t.closest(".tf-pill"); if(!p) return; var b = p.querySelector("b"), typ = p.classList.contains("d") ? "d" : "t";
  b.textContent = t.value ? tfPillTxt(typ, t.value) : b.getAttribute("data-ph"); p.classList.toggle("on", !!t.value);
  var n = $("tfNights"); if(n && tdraft) n.textContent = tfNights(tdraft);
}
function zPlanTrip(zid){
  // aus der Zielseite: Bereich „Neue Reise“ kommt von unten über der Zielseite, Schließen bleibt dort (Ferdinand 07.12.2026)
  var z = Z(zid); if(!z) return; var onZs = profOpen && zOpen===zid && $("zsView") && !$("zsView").hidden; if(!onZs) closeProfile();
  var o = (z.orte||[]).filter(hasLoc).map(function(x){ return {n:x.n || z.name, loc:locStr(x), from:"", to:""}; });
  tdraft = {mode:"new", name:z.name, start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:o.length ? o : [{n:"", loc:"", from:"", to:""}], err:"", back:zid, step:1};
  closeMenus(); closeSettings(); tab = "trip"; renderSheet(); if(!onZs && !desktop.matches) setSheet("mid");
  /* kein Fokus aufs Datumsfeld: iOS öffnet sonst sofort den Datumswähler */
}
/* Ziel anlegen und bearbeiten: Name frei, Gebiet über die Ortssuche */
function zEditFrom(zid){ var z = zid && Z(zid); return {zid:zid || "", n:z ? z.name : "", orte:z ? jclone(z.orte||[]) : [], q:"", res:[], busy:false}; }
var zSearchT = null;
function zSearch(q){
  zEdit.q = q; clearTimeout(zSearchT);
  if(q.trim().length < 2){ zEdit.res = []; zRenderRes(); return; }
  zSearchT = setTimeout(function(){
    zEdit.busy = true; zRenderRes();
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(q.trim())+"&limit=6&lang=de&osm_tag=place").then(function(r){ return r.json(); }).then(function(j){
      if(!zEdit || zEdit.q!==q) return;
      zEdit.res = (j && j.features || []).filter(function(f){ return f.geometry && f.geometry.coordinates; }).slice(0, 6); zEdit.busy = false; zRenderRes();
    }).catch(function(){ if(zEdit){ zEdit.busy = false; zEdit.res = []; zRenderRes(); } });
  }, 300);
}
function zResLabel(f){ var pr = f.properties || {}; return [pr.state && pr.state!==pr.name ? pr.state : "", pr.country && pr.country!==pr.name ? pr.country : ""].filter(Boolean).join(", "); }
function zRenderRes(){
  var el = document.querySelector("#catPop .zres"); if(!el || !zEdit) return;
  el.innerHTML = zEdit.busy ? "<p class=\"note\">Suche …</p>" : zEdit.res.map(function(f, i){ return "<button type=\"button\" class=\"ls-row\" data-act=\"zarea\" data-i=\""+i+"\"><span class=\"ls-t\"><b>"+esc((f.properties||{}).name || "Ort")+"</b><small>"+esc(zResLabel(f))+"</small></span><span class=\"ls-go\">＋</span></button>"; }).join("");
}
function zEditHTML(){
  var e = zEdit;
  var h = "<div class=\"pop-card zpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+(e.zid ? "Ziel bearbeiten" : "Neues Ziel")+"\"><div class=\"pop-head\"><h4>"+(e.zid ? "Ziel bearbeiten" : "Neues Ziel")+"</h4><button type=\"button\" class=\"x\" data-act=\"zback\" aria-label=\"Schließen\">×</button></div>";
  h += "<div class=\"ag-grp zform\"><label class=\"tf-row\"><span>Name</span><input type=\"text\" id=\"zName\" value=\""+esc(e.n)+"\" maxlength=\"60\" placeholder=\"z. B. Toskana-Roadtrip\" autocomplete=\"off\"></label></div>";
  h += "<div class=\"nt-sec\">Gebiet</div><p class=\"note zhint\">Gemerkte Orte in diesem Gebiet landen automatisch hier. Mehrere Orte sind möglich, etwa Florenz und Siena.</p>";
  h += "<div class=\"ag-grp ls-list\">"+e.orte.map(function(o, i){ return "<div class=\"ls-row\"><span class=\"ls-t\"><b>"+esc(o.n || (o.la ? o.la.toFixed(3)+", "+o.lo.toFixed(3) : "Ort"))+"</b><small>"+(o.bb ? "ganzer Ort" : "Umkreis "+fmtDist(o.r || ZR))+"</small></span><button type=\"button\" class=\"btn g s\" data-act=\"zareadel\" data-i=\""+i+"\" aria-label=\"Gebiet entfernen\">Entfernen</button></div>"; }).join("")+
    "<label class=\"ls-row zq\"><input type=\"search\" id=\"zQ\" value=\""+esc(e.q)+"\" placeholder=\"Stadt, Region oder Land suchen …\" autocomplete=\"off\" enterkeyhint=\"search\"></label><div class=\"zres\"></div></div>";
  if(e.err) h += "<p class=\"err\" role=\"alert\">"+esc(e.err)+"</p>";
  h += "<div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"zback\">Abbrechen</button><button type=\"button\" class=\"btn\" data-act=\"zsave\">"+(e.zid ? "Speichern" : "Ziel anlegen")+"</button></div>";
  // Ziel löschen/verlassen steht in den Ziel-Einstellungen (Zielseite › Zahnrad), nicht mehr hier
  return h+"</div>";
}
/* Ziel anlegen/bearbeiten als zentriertes Fenster über dem Profil */
function zRenderEdit(first){
  if(!zEdit) return; var cp = $("catPop"), ae = document.activeElement, fid = ae && (ae.id==="zName" || ae.id==="zQ") ? ae.id : "";
  if(first || cp.hidden){ cp.innerHTML = zEditHTML(); cp.hidden = false; } else catKeep(zEditHTML());
  zRenderRes(); if(fid && $(fid)){ var i = $(fid); i.focus(); try { i.setSelectionRange(i.value.length, i.value.length); } catch(x){} }
}
function zSaveEdit(){
  var e = zEdit, n = ($("zName") ? $("zName").value : e.n).trim();
  if(!n){ e.err = "Bitte gib dem Ziel einen Namen."; zRenderEdit(); return; }
  if(!e.orte.length){ e.err = "Bitte wähle mindestens einen Ort für das Gebiet."; e.n = n; zRenderEdit(); return; }
  var zid = e.zid;
  if(zid && Z(zid)){ S.trips[zid].name = n.slice(0, 60); S.trips[zid].orte = e.orte; }
  else zid = zielNew(n, null), S.trips[zid].orte = e.orte;
  save(); zEdit = null; zOpen = zid; closeCatPop(); renderProfile(); toast(e.zid ? "Ziel gespeichert" : "Ziel „"+n+"“ angelegt", false);
}
function zDel(zid){
  var z = Z(zid); if(!z) return;
  var m = META[zid], leave = !!(acct.user && m && m.owner && m.owner!==acct.user.uid);
  askConfirm(leave ? "Ziel verlassen?" : "Ziel löschen?", leave ? "„"+z.name+"“ verschwindet bei dir. Für die anderen bleibt es erhalten." : "„"+z.name+"“ und "+Object.keys(z.places).length+" gemerkte Orte werden entfernt"+(m && (m.members||[]).length > 1 ? ", auch für alle, mit denen du es teilst" : "")+". Deine Reisen bleiben unverändert.", leave ? "Verlassen" : "Löschen", function(){
    delete S.trips[zid]; save(); if(zEdit){ zEdit = null; closeCatPop(); } zOpen = ""; renderProfile(); toast("Ziel gelöscht", false); });
}
function zDelPlace(zid, pid){
  var z = Z(zid), p = z && z.places[pid]; if(!p) return;
  askConfirm("„"+p.n+"“ entfernen?", "Der Ort wird aus „"+z.name+"“ entfernt. In Reisen bleibt er erhalten.", "Entfernen", function(){ delete z.places[pid]; save(); renderProfile(); });
}
function zStatusText(st){
  if(!st) return "";
  var RR = RATES.filter(function(x){ return x[0]===st.rating; })[0], tn = (S.trips[st.tid]||{}).name || "Reise";
  return st.done ? "✓ besucht"+(RR ? " · <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : "") : (st.planned ? "eingeplant in „"+esc(tn)+"“" : "gemerkt in „"+esc(tn)+"“");
}
function zielsHTML(){
  var zo = !!(zOpen && Z(zOpen)); if(!zo){ zOpen = ""; zLk.zid = ""; }
  var ids = zielIds(), h = zLinkHTML(zo)+"<div class=\"pf-grid\">";
  ids.forEach(function(zid){ var z = S.trips[zid], n = zOpenPl(zid).length, v = zVisited(zid).length;
    h += "<div class=\"pf-tw\"><button type=\"button\" class=\"pf-trip zt\" data-act=\"zopen\" data-z=\""+esc(zid)+"\"><span class=\"pf-cov lt\" style=\"--cc:"+tripColor(zid)+"\"><i>"+esc(tripInitials(z.name))+"</i></span>"+
      "<span class=\"pf-tt\"><b>"+esc(z.name)+"</b><small>"+esc([n+" gemerkt", v ? v+" besucht" : "", META[zid] && (META[zid].members||[]).length > 1 ? "geteilt" : ""].filter(Boolean).join(" · "))+"</small></span></button></div>"; });
  h += "<div class=\"pf-tw\"><button type=\"button\" class=\"pf-new\" data-act=\"znew\"><span class=\"pf-plus\" aria-hidden=\"true\">＋</span><b>Neues Ziel</b><small>Stadt, Region oder Land</small></button></div>"+
    "<div class=\"pf-tw\"><label class=\"pf-new\" for=\"ziFile\" data-act=\"zimp\" data-z=\"\"><span class=\"pf-plus\" aria-hidden=\"true\">"+ic("imp")+"</span><b>Liste importieren</b><small>Google Maps, KML, GPX, CSV</small></label></div></div>";
  if(!ids.length) h += "<p class=\"note pf-empty\">"+emIc("save")+"Merke dir Orte für später, auch ohne geplante Reise: Tippe auf der Karte, in Entdecken oder im Chat auf das Merken-Zeichen. Der Ort landet automatisch im passenden Ziel. Legst du später eine Reise dorthin an, bietet die App die gemerkten Orte an.</p>";
  return h;
}
function zRow(zid, p, st){
  return "<div class=\"ls-row zrow\"><button type=\"button\" class=\"zrow-main\" data-act=\"zshow\" data-z=\""+esc(zid)+"\" data-pid=\""+esc(p.id)+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"ls-t\"><b>"+esc(p.n)+"</b><small>"+
    [zStatusText(st) || esc(CATNAME[p.c]||""), p.rec && p.rec.name ? "von "+esc(atn(p.rec.name)) : (p.by && acct.user && p.by!==acct.user.uid && p.byn ? "Tipp von "+esc(atn(p.byn)) : (p.imp ? "aus "+esc(p.imp.split(" · ")[0]) : ""))].filter(Boolean).join(" · ")+"</small></span></button>"+
    (/^https?:\/\//i.test(p.src || "") ? "<a class=\"zrow-x zsrc\" href=\""+esc(p.src)+"\" target=\"_blank\" rel=\"noopener\" aria-label=\"Quelle öffnen\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M8.5 11.5l3-3M7 9.5l-1.5 1.5a2.5 2.5 0 0 0 3.5 3.5L10.5 13M13 10.5l1.5-1.5a2.5 2.5 0 0 0-3.5-3.5L9.5 7\"/></svg></a>" : "")+
    "<button type=\"button\" class=\"zrow-x\" data-act=\"zpldel\" data-z=\""+esc(zid)+"\" data-pid=\""+esc(p.id)+"\" aria-label=\"„"+esc(p.n)+"“ entfernen\">×</button></div>";
}
/* Kategorie-Filter der Ziel-Ansicht (wie in der Wunschliste, mehrere möglich): wirkt auf „Gemerkt“ und „Besucht auf Reisen“ */
var zCat = {}, zCatZ = "", zImpF = false;
function zCatOk(c){ return !Object.keys(zCat).length || !!zCat[c]; }
function zCatPop(){
  var zid = zOpen, cc = {}, all = zOpenPl(zid).concat(zVisited(zid).map(function(x){ return x.p; }));
  all.forEach(function(p){ cc[p.c] = (cc[p.c]||0)+1; });
  var row = function(c, on, lbl, n){ return "<button type=\"button\" data-act=\"zcat\" data-cat=\""+c+"\" aria-pressed=\""+on+"\"><span class=\"box\"></span><span>"+lbl+"</span><small>"+n+"</small></button>"; };
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Kategorie\"><div class=\"pop-head\"><h4>Kategorie</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list wfl\">"+
    row("", !Object.keys(zCat).length, "Alle Kategorien", all.length);
  CATS.forEach(function(c){ if(cc[c[0]] || zCat[c[0]]) h += row(c[0], !!zCat[c[0]], icon(c[0],"ci")+" "+esc(c[1]), cc[c[0]]||0); });
  h += "</div><p class=\"note\" style=\"margin:8px 2px 0\">Mehrere möglich.</p><div class=\"row\" style=\"margin-top:8px\"><button type=\"button\" class=\"btn\" data-act=\"catclose\">Fertig</button></div></div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
// Ziel ankündigen bzw. Tipps-Eingang (09e-ankuendigen.js)
/* ---------- Zielseite (Ferdinand 07.12.2026, Vorschlag reise-seite/3-zielseite-aufbau.png) ----------
   Tipp auf eine Ziel-Kachel öffnet eine Vollbildseite von rechts (#zsView, gleicher Aufbau wie die Reiseseite 09g) statt des Pop-ups.
   Titelbild mit ‹ und Zahnrad (Ziel-Einstellungen als Unterseite: Titelbild, Name/Gebiet, Teilen mit Freunden, Löschen),
   Knöpfe Karte (blau) · Reise planen · Tipps holen · Teilen, Feld „Link oder Name einfügen“, Gemerkt (4 neueste, „Alle anzeigen“ klappt auf),
   Reisen hierhin (→ Reiseseite), Besucht auf Reisen, Liste importieren. Zustand: zOpen (Ziel), zSetV (Unterseite Einstellungen), zAll (ganze Liste). */
var zSetV = false, zAll = false;
function zTripsIn(zid){ var z = Z(zid); if(!z) return [];
  return liveIds().filter(function(tid){ var t = S.trips[tid]; return t && (t.orte||[]).some(function(o){ return hasLoc(o) && zielHas(z, o); }); })
    .sort(function(a, b){ return ((S.trips[b]||{}).start||"").localeCompare((S.trips[a]||{}).start||""); }); }
function zHero(zid, back, gear, sub){ var z = S.trips[zid], cov = tripCover(zid);
  return "<div class=\"chi-top rsp-top\"><button type=\"button\" class=\"chi-x\" data-act=\""+back+"\" aria-label=\"Zurück\">"+ic("back")+"</button><span class=\"chi-sp\" style=\"flex:1\"></span>"+gear+"</div>"+
    "<div class=\"rsp-hero"+(cov ? "" : " lt")+"\" style=\"--cc:"+tripColor(zid)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(z.name))+"</i>")+
    "<div class=\"rsp-tt\"><b>"+esc(z.name)+"</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</div></div>"; }
function zDetailHTML(zid){
  if(zCatZ!==zid){ zCat = {}; zCatZ = zid; zImpF = false; zAll = false; }
  var z = S.trips[zid], ps0 = zOpenPl(zid), hasImp = ps0.some(function(p){ return p.imp; }); if(!hasImp) zImpF = false;
  var ps = ps0.filter(function(p){ return zCatOk(p.c) && (!zImpF || p.imp); });
  ps.sort(function(a, b){ return (b.at||0) - (a.at||0) || String(a.n).localeCompare(b.n); });
  var vis0 = zVisited(zid), vis = vis0.filter(function(x){ return zCatOk(x.p.c); }), area = (z.orte||[]).map(function(o){ return o.n; }).filter(Boolean).join(", ");
  if(zLk.zid!==zid) zLk = {q:"", res:[], msg:"", src:"", busy:false, zid:zid};
  var I = function(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  var chev = "<em class=\"rsp-chev\">"+ic("chev")+"</em>", zd = " data-z=\""+esc(zid)+"\"";
  var h = zHero(zid, "zback", tvKn("ziel", zid)+"<button type=\"button\" class=\"chi-x rsp-gear\" data-act=\"zsetopen\""+zd+" aria-label=\"Ziel-Einstellungen\" title=\"Ziel-Einstellungen\">"+PLGEAR+"</button>", area || "Gebiet noch nicht festgelegt");
  // Status + geteilt mit
  var m = META[zid], me = acct.user && acct.user.uid, mem = m ? (m.members||[]).filter(function(u){ return u!==me; }) : [];
  h += "<div class=\"rsp-in\"><div class=\"rsp-meta\"><span class=\"rsp-st\"><i></i>Ziel · "+ps0.length+" gemerkt</span>"+
    (acct.user ? "<button type=\"button\" class=\"rsp-who\" data-act=\"zsetopen\""+zd+">"+ic("friends")+"<span>"+(mem.length ? "mit "+esc(mem.slice(0, 2).map(function(u){ return zMemName(m, u); }).join(", "))+(mem.length > 2 ? " +"+(mem.length-2) : "") : "Nur du")+"</span></button>" : "")+"</div>";
  // Knöpfe
  var B = "<button type=\"button\" class=\"rsp-b on\" data-act=\"zmap\""+zd+"><span>"+ic("map")+"</span>Karte</button>"+
    "<button type=\"button\" class=\"rsp-b\" data-act=\"zplan\""+zd+"><span>"+I(IC.cal)+"</span>Reise planen</button>";
  if(acct.user && FR.friends.length) B += "<button type=\"button\" class=\"rsp-b\" data-act=\"askopen\""+zd+"><span>"+ic("bulb")+"</span>Tipps holen</button>";
  if(Object.keys(z.places).some(function(k){ return hasLoc(z.places[k]); })) B += "<button type=\"button\" class=\"rsp-b\" data-act=\"lkzshare\""+zd+"><span>"+I(IC.share)+"</span>Teilen</button>";
  h += "<div class=\"rsp-bs\">"+B+"</div>";
  // Ankündigen bzw. Tipps-Eingang
  if(typeof anCanFor==="function" && anCanFor(zid)){ var ab = anBtnInfo(zid);
    h += "<div class=\"rsp-isl\">"+(ab.on || ab.old ? "<button type=\"button\" class=\"rsp-row\" data-act=\"antips\" data-v=\""+esc(ab.id)+"\"><span class=\"rsp-ri\">"+ic("bulb")+"</span><span class=\"rsp-rt\"><b>Tipps aus deiner Ankündigung</b><small>"+(ab.n ? ab.n+(ab.n===1 ? " neuer Tipp" : " neue Tipps") : ab.on ? "Angekündigt" : "Ankündigung beendet")+"</small></span>"+(ab.n ? "<i class=\"rsp-dot\"></i>" : "")+chev+"</button>"
      : "<button type=\"button\" class=\"rsp-row\" data-act=\"anopen\" data-v=\""+esc(zid)+"\"><span class=\"rsp-ac\">"+ic("send")+"</span><span class=\"rsp-rt\"><b>Ziel ankündigen</b><small>Freunde schicken dir Tipps</small></span>"+chev+"</button>")+"</div>"; }
  // Link oder Name einfügen
  h += zLinkHTML();
  // Gemerkt
  var zck = Object.keys(zCat), zcl = !zck.length ? "Alle Kategorien" : zck.length===1 ? CATNAME[zck[0]] : zck.length+" Kategorien";
  var flt = ps0.length + vis0.length > 1 ? "<span class=\"zs-flt\"><button type=\"button\" class=\"zs-fl"+(zck.length ? " on" : "")+"\" data-act=\"zcatpop\" aria-haspopup=\"dialog\">"+esc(zcl)+CHEV+"</button>"+
    (hasImp ? "<button type=\"button\" class=\"zs-fl"+(zImpF ? " on" : "")+"\" data-act=\"zimpf\" aria-pressed=\""+zImpF+"\">Importiert</button>" : "")+
    (zck.length || zImpF ? "<button type=\"button\" class=\"zs-fl\" data-act=\"zcatreset\">Zurücksetzen</button>" : "")+"</span>" : "";
  var shown = zAll ? ps : ps.slice(0, 4);
  h += "<div class=\"rsp-hd zs-hd\"><span>Gemerkt · "+ps.length+(zck.length || zImpF ? " von "+ps0.length : "")+"</span>"+flt+"</div>";
  h += ps.length ? "<div class=\"ag-grp ls-list zs-list\">"+shown.map(function(p){ return zRow(zid, p, zStatus(zid, p)); }).join("")+
      (ps.length > 4 ? "<button type=\"button\" class=\"zs-more\" data-act=\"zall\">"+(zAll ? "Weniger anzeigen" : "Alle "+ps.length+" anzeigen")+"</button>" : "")+"</div>"
    : "<p class=\"note\">"+(ps0.length ? "Keine gemerkten Orte in dieser Auswahl." : "Noch nichts gemerkt. Füge oben einen Link oder Namen ein oder tippe auf der Karte, in Entdecken oder im Chat auf das Merken-Zeichen.")+"</p>";
  // Reisen hierhin
  var tr = zTripsIn(zid);
  if(tr.length) h += "<div class=\"rsp-hd\"><span>Reisen hierhin</span></div><div class=\"zs-trips\">"+tr.map(function(tid){ var t = S.trips[tid], cov = tripCover(tid), st = tripStatus(t);
      return "<button type=\"button\" class=\"zs-trip\" data-act=\"zstrip\" data-trip=\""+esc(tid)+"\"><span class=\"pf-cov"+(cov ? "" : " lt")+"\" style=\"--cc:"+tripColor(tid)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name))+"</i>")+"</span>"+
        "<b>"+esc(t.name||"Reise")+"</b><small>"+esc([t.start ? MON[(parseD(t.start)||new Date()).getUTCMonth()]+" "+t.start.slice(0, 4) : "", TSTAT[st]].filter(Boolean).join(" · "))+"</small></button>"; }).join("")+"</div>";
  // Besucht auf Reisen
  if(vis0.length) h += "<div class=\"rsp-hd\"><span>Besucht auf Reisen · "+vis.length+(zck.length ? " von "+vis0.length : "")+"</span></div><div class=\"ag-grp ls-list zs-list\">"+vis.map(function(x){ var RR = RATES.filter(function(r){ return r[0]===x.rating; })[0];
    return "<button type=\"button\" class=\"ls-row\" data-act=\"gsplace\" data-trip=\""+esc(x.tid)+"\" data-pid=\""+esc(x.p.id)+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(x.p.c)+"\">"+icon(x.p.c)+"</span><span class=\"ls-t\"><b>"+esc(x.p.n)+"</b><small>"+[esc(S.trips[x.tid].name), RR ? "<i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : ""].filter(Boolean).join(" · ")+"</small></span><span class=\"ls-go\">"+MAPGO+"</span></button>"; }).join("")+"</div>";
  // Mehr
  h += "<div class=\"rsp-hd\"><span>Mehr</span></div><div class=\"rsp-isl\"><label class=\"rsp-row\" for=\"ziFile\" data-act=\"zimp\""+zd+"><span class=\"rsp-ri\">"+I(IC.imp)+"</span><span class=\"rsp-rt\"><b>Liste importieren</b><small>Google Maps, KML, GPX, CSV</small></span>"+chev+"</label></div>";
  h += aktHTML(zid); // Letzte Aktivitäten (09h-aktivitaeten.js)
  return h+"</div>";
}
// Ziel-Einstellungen (Unterseite der Zielseite): Titelbild, Name und Gebiet, Mit Freunden teilen, Löschen/Verlassen
function zSetHTML(zid){ var z = S.trips[zid], zd = " data-z=\""+esc(zid)+"\"", chev = "<em class=\"rsp-chev\">"+ic("chev")+"</em>", m = META[zid], leave = !!(acct.user && m && m.owner && m.owner!==acct.user.uid);
  var area = (z.orte||[]).map(function(o){ return o.n; }).filter(Boolean).join(", ");
  var h = zHero(zid, "zsetback", "", "Ziel-Einstellungen");
  h += "<button type=\"button\" class=\"rs-cvchg zs-cvchg\" data-act=\"pfcvopen\" data-trip=\""+esc(zid)+"\">"+ic("camera")+"<span>Titelbild ändern</span></button>";
  h += "<div class=\"rsp-in\"><div class=\"rsp-isl\"><button type=\"button\" class=\"rsp-row\" data-act=\"zedit\""+zd+"><span class=\"rsp-ri\">"+ic("edit")+"</span><span class=\"rsp-rt\"><b>Name und Gebiet</b><small>"+esc([z.name, area].filter(Boolean).join(" · "))+"</small></span>"+chev+"</button></div>";
  h += zShareHTML(zid);
  h += "<div class=\"row tf-del pl-del zs-del\"><button type=\"button\" class=\"btn deltrip\" data-act=\"zdel\""+zd+">"+(leave ? "" : ic("del"))+(leave ? "Ziel verlassen" : "Ziel löschen")+"</button></div>";
  return h+"</div>"; }
function zsEl(){ var el = $("zsView"); if(!el){ el = document.createElement("div"); el.id = "zsView"; el.hidden = true; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Ziel"); document.body.appendChild(el);
    // Tastatur-Regel: Feld „Link oder Name“ samt Vorschlägen nie verdeckt – beim Antippen rückt es nach oben (Platz für Treffer darunter)
    el.addEventListener("focusin", function(e){ if(!e.target || e.target.id!=="zLink") return; var f = e.target.closest(".zlk") || e.target;
      setTimeout(function(){ var d = f.getBoundingClientRect().top - el.getBoundingClientRect().top - 70; if(Math.abs(d) > 4){ el.style.paddingBottom = "70vh"; el.scrollTop += d; } }, 30); });
    el.addEventListener("focusout", function(e){ if(e.target && e.target.id==="zLink") setTimeout(function(){ if(!el.contains(document.activeElement)) el.style.paddingBottom = ""; }, 200); }); }
  return el; }
/* Zielseite zeichnen: Scrollstand und Eingabe im Linkfeld bleiben beim Neuzeichnen erhalten (Name zRenderPop bleibt für alle Aufrufer) */
function zRenderPop(){
  var el = $("zsView");
  if(!(profOpen && profTab==="ziele" && zOpen && Z(zOpen))){ if(el && !el.hidden){ el.classList.remove("on"); el.hidden = true; el.innerHTML = ""; } zSetV = false; return; }
  el = zsEl(); var fresh = el.hidden, st = fresh ? 0 : el.scrollTop, ae = document.activeElement, kf = ae && ae.id==="zLink" && el.contains(ae), ss = kf ? ae.selectionStart : 0;
  el.className = "chi rsp zsp"+(el.classList.contains("on") ? " on" : "");
  el.innerHTML = "<div class=\"chi-in\">"+(zSetV ? zSetHTML(zOpen) : zDetailHTML(zOpen))+"</div>"; el.hidden = false; el.scrollTop = st; fillPhotos(el);
  if(fresh){ clearTimeout(el.__t); void el.offsetWidth; el.classList.add("on"); }
  if(kf && $("zLink")){ var i = $("zLink"); i.focus(); try { i.setSelectionRange(ss, ss); } catch(x){} }
}
function zClosePop(){ aktStop(); zOpen = ""; zLk.zid = ""; zSetV = false; zAll = false; var el = $("zsView");
  if(el && !el.hidden){ var g = el.cloneNode(true); g.removeAttribute("id"); g.classList.add("on"); g.setAttribute("aria-hidden", "true"); el.hidden = true; el.innerHTML = ""; el.classList.remove("on");
    if(!reduceMotion){ document.body.appendChild(g); void g.offsetWidth; g.classList.remove("on"); setTimeout(function(){ g.remove(); }, 520); } }
  zFromNt = false; if(profOpen) renderProfile(); }
/* Ziel vom Nutzer geschlossen (×, Tippen daneben, Wegwischen): kam es aus einer Mitteilung, zurück zu den Mitteilungen */
function zCloseUser(){ var nt = zFromNt; zClosePop(); if(nt && profOpen){ closeProfile(); openNtPage(); } }
/* Link oder Name einfügen: Google Maps, Apple Maps, Instagram/TikTok oder einfach ein Name */
var zLk = {q:"", res:[], msg:"", src:"", busy:false, zid:""}, zLkT = null;
function zLinkParse(txt){
  var t = String(txt||"").trim(), um = t.match(/https?:\/\/[^\s<>"]+/i), url = um ? um[0] : "", out = {src:url, n:"", la:null, lo:null, msg:""};
  var rest = (url ? t.replace(url, " ") : t).replace(/\s+/g, " ").trim();
  if(!url){ out.n = t.slice(0, 120); return out; }
  var u = null; try { u = new URL(url); } catch(e){}
  var host = u ? u.hostname.replace(/^www\./, "") : "", dec = function(x){ try { return decodeURIComponent(String(x).replace(/\+/g, " ")); } catch(e){ return String(x); } };
  var ll = parseLoc(url); if(ll){ out.la = ll.la; out.lo = ll.lo; }
  if(/(^|\.)google\.[a-z.]+$/.test(host) || /^maps\.google\./.test(host)){
    var pm = u.pathname.match(/\/maps\/place\/([^/@]+)/); if(pm) out.n = dec(pm[1]);
    var qq = u.searchParams.get("q") || u.searchParams.get("query") || u.searchParams.get("destination");
    if(!out.n && qq && !/^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$/.test(qq)) out.n = qq;
  } else if(/^maps\.apple\.com$/.test(host)){
    var ac = u.searchParams.get("ll") || u.searchParams.get("coordinate") || u.searchParams.get("sll"), al = ac && parseLoc(ac);
    if(al){ out.la = al.la; out.lo = al.lo; }
    out.n = u.searchParams.get("q") || u.searchParams.get("name") || u.searchParams.get("address") || "";
  } else if(/^(maps\.app\.goo\.gl|goo\.gl|maps\.apple)$/.test(host)){
    out.msg = "Kurzlinks kann die App nicht öffnen. Öffne den Link in Maps, kopiere dort den langen Link oder gib den Namen ein.";
  } else if(/(^|\.)(instagram\.com|tiktok\.com|facebook\.com|youtube\.com|youtu\.be)$/.test(host)){
    out.msg = "Aus "+(/instagram/.test(host) ? "Instagram" : /tiktok/.test(host) ? "TikTok" : "diesem Dienst")+" kann die App den Ort nicht lesen. Gib den Namen des Orts ein, der Link wird als Quelle gespeichert.";
  }
  if(!out.n && rest) out.n = rest.slice(0, 120);
  out.n = out.n.trim().slice(0, 120);
  return out;
}
function zLinkInput(v){
  clearTimeout(zLkT); zLk.q = v;
  if(!v.trim()){ zLk.res = []; zLk.msg = ""; zLk.src = ""; zLinkRender(); return; }
  zLkT = setTimeout(function(){ zLinkRun(v); }, 350);
}
function zLinkRun(v){
  var r = zLinkParse(v); zLk.src = r.src || zLk.src; zLk.msg = r.msg; zLk.res = [];
  if(r.la!=null){ zLk.res = [{n:r.n || "Ort aus dem Link", c:"sight", la:r.la, lo:r.lo, addr:"", sub:r.n ? "aus dem Link" : "Lage aus dem Link"}]; zLinkRender(); return; }
  if(!r.n || r.n.length < 2){ zLinkRender(); return; }
  var z = zLk.zid && Z(zLk.zid), c = z && (z.orte||[]).filter(hasLoc)[0], bias = c ? "&lat="+c.la.toFixed(3)+"&lon="+c.lo.toFixed(3) : "";
  zLk.busy = true; zLinkRender();
  fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(r.n)+"&limit=6&lang=de"+bias).then(function(x){ return x.json(); }).then(function(j){
    if(zLk.q!==v) return; zLk.busy = false;
    zLk.res = (j && j.features || []).filter(function(f){ return f.geometry && f.geometry.coordinates; }).slice(0, 6).map(function(f){ var pr = f.properties || {}, c2 = f.geometry.coordinates;
      return {n:pr.name || r.n, c:(/restaurant|cafe|bar|pub|fast_food|ice_cream|biergarten/.test(pr.osm_value||"") ? "essen" : (CATNAME[POICLASS[pr.osm_value]] ? POICLASS[pr.osm_value] : "sight")), la:+(+c2[1]).toFixed(6), lo:+(+c2[0]).toFixed(6), addr:[[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city].filter(Boolean).join(", "), sub:[pr.city, pr.country].filter(Boolean).join(", ")}; });
    var zz = zLk.zid && Z(zLk.zid), inA = zz ? zLk.res.filter(function(x){ return zielHas(zz, x); }) : []; if(inA.length) zLk.res = inA;
    if(!zLk.res.length && !zLk.msg) zLk.msg = "Nichts gefunden. Versuche es mit einem anderen Namen.";
    zLinkRender();
  }).catch(function(){ zLk.busy = false; zLk.msg = "Suche gerade nicht möglich (offline?)."; zLinkRender(); });
}
function zLinkHTML(bg){
  return "<div class=\"ag-grp ls-list zlk\"><label class=\"ls-row zq\"><span class=\"zlk-ic\" aria-hidden=\"true\">"+ZBM+"</span><input type=\"search\" "+(bg ? "tabindex=\"-1\" readonly" : "id=\"zLink\"")+" value=\""+(bg ? "" : esc(zLk.q))+"\" placeholder=\"Link oder Name einfügen …\" autocomplete=\"off\" enterkeyhint=\"search\" aria-label=\"Ort über Link oder Name merken\"></label><div class=\"zlres\"></div></div>";
}
function zLinkRender(){
  var el = document.querySelector(zOpen && $("zsView") && !$("zsView").hidden ? "#zsView .zlres" : "#profView .zlres"); if(!el) return;
  var h = zLk.msg ? "<p class=\"note zlk-msg\">"+esc(zLk.msg)+"</p>" : "";
  if(zLk.busy) h += "<p class=\"note zlk-msg\">Suche …</p>";
  else h += zLk.res.map(function(r, i){ var f = zFind(r);
    return "<div class=\"ls-row\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(r.c)+"\">"+icon(r.c)+"</span><span class=\"ls-t\"><b>"+esc(r.n)+"</b><small>"+esc(f ? "schon gemerkt in „"+Z(f.zid).name+"“" : (r.sub || r.addr || ""))+"</small></span>"+
      (f ? "" : "<button type=\"button\" class=\"btn s\" data-act=\"zlkadd\" data-i=\""+i+"\">Merken</button>")+"</div>"; }).join("");
  el.innerHTML = h;
}
function zLinkAdd(i){
  var r = zLk.res[i]; if(!r) return;
  var q = {n:r.n, c:r.c, la:r.la, lo:r.lo, addr:r.addr||""}; if(zLk.src) q.src = zLk.src;
  zLk = {q:"", res:[], msg:"", src:"", busy:false, zid:zLk.zid};
  if(zLk.zid && Z(zLk.zid)) zielMerk(zLk.zid, q, false); else merken(q);
  if(profOpen) renderProfile();
}
document.addEventListener("input", function(e){ if(e.target && e.target.id==="zLink") zLinkInput(e.target.value); });
/* Liste importieren (Ziele): Google Maps (Takeout: Listen als CSV ohne Lage, „Markierte Orte“ als GeoJSON), KML (z. B. My Maps), GPX, CSV.
   Orte ohne Lage werden per Name gesucht (im Ziel nahe dessen Gebiet), die Vorschau zeigt jeden Treffer mit Haken.
   Gemerkte Orte tragen die Quelle in p.imp (Filter „Importiert“ im Ziel); ein Google-Link der Zeile wird wie beim Linkfeld p.src. */
var ZI = null, ZIpend = "", ZIMAX = 1000;
function ziCsvRows(txt){
  var head = txt.split(/\r?\n/)[0] || "", d = (head.match(/;/g)||[]).length > (head.match(/,/g)||[]).length ? ";" : (head.indexOf("\t") > -1 && head.indexOf(",") < 0 ? "\t" : ",");
  var rows = [], row = [], f = "", q = false;
  for(var i = 0; i < txt.length; i++){ var ch = txt[i];
    if(q){ if(ch==='"'){ if(txt[i+1]==='"'){ f += '"'; i++; } else q = false; } else f += ch; }
    else if(ch==='"') q = true; else if(ch===d){ row.push(f); f = ""; }
    else if(ch==="\n" || ch==="\r"){ if(ch==="\r" && txt[i+1]==="\n") i++; row.push(f); rows.push(row); row = []; f = ""; }
    else f += ch; }
  if(f || row.length){ row.push(f); rows.push(row); }
  return rows.filter(function(r){ return r.some(function(x){ return String(x).trim(); }); });
}
// Lage aus einem Kartenlink, auch „…/maps/search/40.7,-73.9“ (gesetzte Stecknadel in Takeout-Listen)
function ziLoc(url){ var s = String(url||""), m = s.match(/\/maps\/search\/\+?(-?\d+\.\d+),\s*\+?(-?\d+\.\d+)/); if(m){ var la = +m[1], lo = +m[2]; if(Math.abs(la)<=90 && Math.abs(lo)<=180) return {la:la, lo:lo}; } return s ? parseLoc(s) || null : null; }
function ziCat(v){ v = norm(String(v||"")); if(!v) return ""; var c = CATS.filter(function(x){ return norm(x[0])===v || norm(x[1])===v; })[0]; return c ? c[0] : (/hotel|hostel|unterkunft|lodging/.test(v) ? "hotel" : /restaurant|essen|food/.test(v) ? "essen" : /cafe|coffee/.test(v) ? "cafe" : /bar|pub/.test(v) ? "bar" : /museum|galerie|gallery/.test(v) ? "kultur" : /park/.test(v) ? "park" : ""); }
function ziItem(o){
  var src = /^https?:\/\//.test(o.url||"") ? String(o.url) : "", ll = hasLoc(o) ? o : ziLoc(src), n = String(o.n||"").replace(/\s+/g, " ").trim();
  if(!n && src) n = zLinkParse(src).n || "";
  if(!n && o.addr) n = String(o.addr).split(",")[0].trim();
  if(!n && !ll) return null;
  var it = {n:(n || "Ort").slice(0, 80), addr:String(o.addr||"").trim().slice(0, 120), note:String(o.note||"").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim().slice(0, 400), c:ziCat(o.c) || "sight", on:true};
  if(src) it.src = src.slice(0, 500);
  if(ll && !(Math.abs(ll.la) < 1e-6 && Math.abs(ll.lo) < 1e-6)){ it.la = +(+ll.la).toFixed(6); it.lo = +(+ll.lo).toFixed(6); it.st = "ok"; } else { it.st = "find"; it.need = 1; }
  return it;
}
function ziParse(name, txt){
  var ext = (String(name).toLowerCase().match(/\.([a-z0-9]+)$/) || [])[1] || "", base = String(name).replace(/\.[^.]+$/, "").trim(), t = String(txt||"").replace(/^﻿/, "").trim(), out = [], src = "";
  if(ext==="kmz" || t.slice(0, 2)==="PK") return {err:"KMZ-Dateien kann die App nicht lesen. Exportiere die Karte als KML (in Google My Maps: „Als KML exportieren“)."};
  if(!t) return {err:"Die Datei ist leer."};
  if(t[0]==="{" || t[0]==="["){
    var j; try { j = JSON.parse(t); } catch(e){ return {err:"Die Datei ist kein gültiges GeoJSON."}; }
    var fs = Array.isArray(j) ? j : j.type==="Feature" ? [j] : (j.features || []);
    if(!fs.length && (j.trips || j.places)) return {err:"Das ist eine Sicherung der App. Lade sie im Konto unter „Sicherung laden“."};
    fs.forEach(function(f){ var g = f && f.geometry, pr = (f && f.properties) || {}, lo = pr.location || pr.Location || {}, c = g && g.type==="Point" && g.coordinates;
      var it = ziItem({n:pr.name || pr.Title || pr.title || lo.name || lo["Business Name"] || lo.business_name || "", addr:lo.address || lo.Address || pr.address || "", url:pr.google_maps_url || pr["Google Maps URL"] || pr.url || "",
        note:pr.Comment || pr.comment || pr.description || pr.note || "", c:pr.category || pr.Kategorie || "", la:c ? +c[1] : null, lo:c ? +c[0] : null});
      if(it) out.push(it); });
    src = fs.some(function(f){ var pr = (f && f.properties) || {}; return pr.google_maps_url || pr["Google Maps URL"] || pr.location; }) ? "Google Maps · "+base : "GeoJSON · "+base;
  } else if(t[0]==="<"){
    var doc = new DOMParser().parseFromString(t, "application/xml");
    if(doc.getElementsByTagName("parsererror").length) return {err:"Die Datei ist kein gültiges KML oder GPX."};
    var kid = function(el, tag){ var x = el.getElementsByTagName(tag)[0]; return x ? x.textContent.trim() : ""; };
    var pms = doc.getElementsByTagName("Placemark"), wps = doc.getElementsByTagName("wpt");
    for(var i = 0; i < pms.length; i++){ var pt = pms[i].getElementsByTagName("Point")[0], cs = pt ? kid(pt, "coordinates").split(",") : null;
      if(!cs || cs.length < 2) continue;
      var it = ziItem({n:kid(pms[i], "name"), note:kid(pms[i], "description"), addr:kid(pms[i], "address"), la:+cs[1], lo:+cs[0]}); if(it) out.push(it); }
    for(var k = 0; k < wps.length; k++){ var w = wps[k], it2 = ziItem({n:kid(w, "name"), note:kid(w, "desc") || kid(w, "cmt"), c:kid(w, "type"), la:+w.getAttribute("lat"), lo:+w.getAttribute("lon")}); if(it2) out.push(it2); }
    var dn = pms.length && doc.getElementsByTagName("Document")[0], dnm = dn ? (Array.prototype.filter.call(dn.children, function(x){ return x.tagName==="name"; })[0] || {}).textContent : "";
    src = (pms.length ? "KML · " : "GPX · ")+(String(dnm||"").trim() || base);
    if(!out.length) return {err:"In der Datei sind keine einzelnen Orte (nur Linien oder Strecken)."};
  } else {
    var rows = ziCsvRows(t); if(rows.length < 2) return {err:"In der Datei stehen keine Orte."};
    var hd = rows[0].map(function(x){ return norm(String(x)).replace(/[^a-z]/g, ""); }), col = function(re){ for(var c = 0; c < hd.length; c++) if(re.test(hd[c])) return c; return -1; };
    var cN = col(/^(title|titel|name|ort|place|bezeichnung)$/), cU = col(/^(url|link|googlemapsurl|maps)$/), cNo = col(/^(note|notiz|notes|notizen|beschreibung|description|desc)$/), cCo = col(/^(comment|kommentar)$/),
        cLa = col(/^(lat|latitude|breite|breitengrad|y)$/), cLo = col(/^(lon|lng|long|longitude|laenge|lange|langengrad|laengengrad|x)$/), cA = col(/^(address|adresse|anschrift)$/), cC = col(/^(category|kategorie|type|typ)$/);
    if(cN < 0 && cU < 0 && (cLa < 0 || cLo < 0)) return {err:"Die Tabelle braucht eine Spalte für den Namen (z. B. „Title“ oder „Name“), einen Link oder Breite/Länge."};
    var v = function(r, c){ return c > -1 ? String(r[c]||"").trim() : ""; }, num = function(s){ s = String(s).replace(",", "."); return s && isFinite(+s) ? +s : null; };
    rows.slice(1).forEach(function(r){ var la = num(v(r, cLa)), lo = num(v(r, cLo));
      var it = ziItem({n:v(r, cN), url:v(r, cU), addr:v(r, cA), c:v(r, cC), note:[v(r, cNo), v(r, cCo)].filter(Boolean).join(" · "), la:la!=null && lo!=null ? la : null, lo:la!=null && lo!=null ? lo : null}); if(it) out.push(it); });
    src = (cU > -1 && out.some(function(x){ return /google\./.test(x.src||""); }) ? "Google Maps · " : "Tabelle · ")+base;
  }
  if(!out.length) return {err:"In der Datei wurden keine Orte erkannt."};
  var cut = out.length > ZIMAX; out = out.slice(0, ZIMAX);
  out.forEach(function(it){ if(it.st==="ok" && zFind(it)){ it.dup = 1; it.on = false; } });
  return {src:src.slice(0, 80), items:out, cut:cut};
}
function ziLoad(name, txt, zid){
  var r = ziParse(name, txt); if(r.err){ toast(r.err, false); return; }
  ZI = {zid:zid && Z(zid) ? zid : "", f:String(name), src:r.src, items:r.items, cut:r.cut, run:0, saving:false};
  ziPop(); ziFind();
}
// Orte ohne Lage nacheinander suchen (Photon, schonend: eine Anfrage nach der anderen)
function ziFind(){
  var Zi = ZI; if(!Zi) return; var i = Zi.items.findIndex(function(x){ return x.st==="find"; }); if(i < 0){ ziPop(); return; }
  var it = Zi.items[i], z = Zi.zid && Z(Zi.zid), c = z && (z.orte||[]).filter(hasLoc)[0], bias = c ? "&lat="+c.la.toFixed(3)+"&lon="+c.lo.toFixed(3) : "";
  it.st = "busy"; if(!(Zi.run++ % 5)) ziPop();
  fetch("https://photon.komoot.io/api/?q="+encodeURIComponent([it.n, it.addr].filter(Boolean).join(", "))+"&limit=5&lang=de"+bias).then(function(x){ return x.json(); }).then(function(j){
    if(ZI!==Zi) return;
    var fs = (j && j.features || []).filter(function(f){ return f.geometry && f.geometry.coordinates; }).map(function(f){ var g = f.geometry.coordinates; return {f:f, la:+g[1], lo:+g[0]}; });
    if(z) fs = fs.filter(function(x){ return zielHas(z, x); }).concat(fs.filter(function(x){ return !zielHas(z, x) && c && dist(c, x) < 80000; }));
    var b = fs[0];
    if(!b){ it.st = "miss"; it.on = false; }
    else { var pr = b.f.properties || {}; it.la = +b.la.toFixed(6); it.lo = +b.lo.toFixed(6); it.st = "ok"; it.sub = [pr.city || pr.county, pr.country].filter(Boolean).join(", ");
      if(!it.addr) it.addr = [[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city].filter(Boolean).join(", ");
      if(it.c==="sight" && pr.osm_value) it.c = /restaurant|fast_food|biergarten/.test(pr.osm_value) ? "essen" : /cafe|ice_cream/.test(pr.osm_value) ? "cafe" : /bar|pub/.test(pr.osm_value) ? "bar" : (CATNAME[POICLASS[pr.osm_value]] ? POICLASS[pr.osm_value] : "sight");
      if(zFind(it)){ it.dup = 1; it.on = false; } }
    setTimeout(ziFind, 120);
  }).catch(function(){ if(ZI!==Zi) return; Zi.items.forEach(function(x){ if(x.st==="find" || x.st==="busy"){ x.st = "miss"; x.on = false; } }); Zi.off = 1; ziPop(); });
}
function ziPop(){
  var Zi = ZI, cp = $("catPop"); if(!Zi) return;
  var oc = cp.querySelector(".zipop .pop-list"), st = oc && !cp.hidden ? oc.scrollTop : 0;
  var its = Zi.items, nOn = its.filter(function(x){ return x.on && x.st==="ok"; }).length, nF = its.filter(function(x){ return x.st==="find" || x.st==="busy"; }).length, nM = its.filter(function(x){ return x.st==="miss"; }).length, nD = its.filter(function(x){ return x.dup; }).length;
  var h = "<div class=\"pop-card zpop zipop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Liste importieren\"><div class=\"pop-head\"><h4>Importieren</h4><button type=\"button\" class=\"x\" data-act=\"zicancel\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note zi-src\"><b>"+esc(Zi.src)+"</b> · "+its.length+(its.length===1 ? " Ort" : " Orte")+(Zi.cut ? " (nur die ersten "+ZIMAX+")" : "")+"</p>"+
    "<p class=\"note zi-dest\">"+(Zi.zid ? "Ins Ziel „"+esc(Z(Zi.zid).name)+"“" : "Jeder Ort landet im passenden Ziel, sonst in einem neuen Ziel nach Stadt.")+"</p>";
  if(nF){ var nNd = its.filter(function(x){ return x.need; }).length; h += "<p class=\"note zi-prog\">Lage wird gesucht … "+(nNd - nF)+" von "+nNd+"</p>"; }
  if(!nF && (nM || nD)) h += "<p class=\"note zi-prog\">"+[nM ? nM+" ohne Treffer"+(Zi.off ? " (offline?)" : "") : "", nD ? nD+" schon gemerkt" : ""].filter(Boolean).join(" · ")+"</p>";
  h += "<div class=\"zi-bar\"><button type=\"button\" class=\"tf-link\" data-act=\"ziall\" data-v=\"1\">Alle</button><button type=\"button\" class=\"tf-link\" data-act=\"ziall\" data-v=\"0\">Keine</button></div><div class=\"pop-list wfl zi-list\">";
  its.forEach(function(it, i){ var dis = it.st!=="ok" || it.dup;
    var sub = it.dup ? "schon gemerkt" : it.st==="miss" ? "nicht gefunden" : (it.st==="find" || it.st==="busy") ? "Lage wird gesucht …" : (it.sub || it.addr || CATNAME[it.c] || "");
    h += "<button type=\"button\" class=\"nbrow zi-row\" data-act=\"zitog\" data-i=\""+i+"\" aria-pressed=\""+(!!it.on)+"\""+(dis ? " disabled" : "")+"><span class=\"box\"></span>"+badge(it.c)+"<span class=\"ls-t\"><b>"+esc(it.n)+"</b><small>"+esc(sub)+"</small></span></button>"; });
  h += "</div><div class=\"row\" style=\"margin-top:10px\"><button type=\"button\" class=\"btn\" data-act=\"zisave\""+(nOn && !Zi.saving ? "" : " disabled")+">"+(Zi.saving ? "Wird gemerkt …" : nOn ? nOn+(nOn===1 ? " Ort merken" : " Orte merken") : "Nichts ausgewählt")+"</button></div></div>";
  cp.innerHTML = h; cp.hidden = false;
  var nc = cp.querySelector(".zipop .pop-list"); if(nc) nc.scrollTop = st;
}
function ziTog(i){ var it = ZI && ZI.items[i]; if(!it || it.st!=="ok" || it.dup) return; it.on = !it.on; ziPop(); }
function ziAll(v){ if(!ZI) return; ZI.items.forEach(function(it){ if(it.st==="ok" && !it.dup) it.on = !!v; }); ziPop(); }
function ziClose(){ ZI = null; closeCatPop(); }
function ziSave(){
  var Zi = ZI; if(!Zi || Zi.saving) return;
  var its = Zi.items.filter(function(x){ return x.on && x.st==="ok"; }); if(!its.length) return;
  Zi.saving = true; ziPop();
  var add = 0, dup = 0, zs = {}, q = function(it){ var o = {n:it.n, c:it.c, la:it.la, lo:it.lo, addr:it.addr, note:it.note, imp:Zi.src}; if(it.src) o.src = it.src; return o; };
  var put = function(zid, it){ var r = zielAdd(zid, q(it)); if(!r) return; if(r.dup) dup++; else { add++; zs[zid] = 1; } };
  var done = function(){
    save(); ZI = null; closeCatPop();
    var zn = Object.keys(zs); toast(add+(add===1 ? " Ort" : " Orte")+" gemerkt"+(zn.length===1 ? " in „"+Z(zn[0]).name+"“" : zn.length ? " in "+zn.length+" Zielen" : "")+(dup ? " · "+dup+" schon vorhanden" : ""), false);
    if(profOpen){ renderProfile(); zRenderPop(); }
  };
  if(Zi.zid && Z(Zi.zid)){ its.forEach(function(it){ put(Zi.zid, it); }); done(); return; }
  // ohne Ziel: wie „Merken“ – passendes Ziel, sonst neues Ziel nach Stadt (nacheinander, damit Orte derselben Stadt ins selbe neue Ziel kommen)
  var i = 0, next = function(){
    if(i >= its.length){ done(); return; }
    var it = its[i++]; if(zFind(it)){ dup++; next(); return; }
    var zid = zielFor(it); if(zid){ put(zid, it); next(); return; }
    zGuess(it).then(function(g){ var n = g.n || it.n || "Neues Ziel"; if(!g.o.n) g.o.n = n; put(zielNew(n, g.o), it); next(); });
  };
  next();
}
document.addEventListener("change", function(e){ var f = e.target && e.target.id==="ziFile" && e.target.files[0]; if(!f) return; var zid = ZIpend; e.target.value = "";
  if(f.size > 15e6){ toast("Die Datei ist zu groß (höchstens 15 MB).", false); return; }
  f.text().then(function(txt){ ziLoad(f.name, txt, zid); }, function(){ toast("Die Datei lässt sich nicht lesen.", false); }); });
/* Ziel mit Freunden teilen: Eingeladene werden Mitglied (wie Mitreisende) und legen Tipps direkt ins Ziel */
function zMemName(m, u){ var f = FR.friends.filter(function(x){ return x.uid===u; })[0]; return f && f.name ? atn(f.name) : INVN[u] ? atn(INVN[u]) : ((m.memberEmails||{})[u] || "Freund"); }
function zShareHTML(zid){
  if(!acct.user) return "";
  var m = META[zid], h = "<div class=\"nt-sec\">Mit Freunden teilen</div>";
  if(!m) return h+"<p class=\"note zhint\">Das Ziel wird gerade ins Konto übertragen. Gleich kannst du Freunde einladen.</p>";
  var me = acct.user.uid, own = m.owner===me, mem = (m.members||[]).filter(function(u){ return u!==me; }), inv = m.invites||[];
  h += "<p class=\"note zhint\">Eingeladene Freunde sehen dieses Ziel und legen Tipps direkt hinein. Deine Reisen sehen sie nicht.</p>";
  var rows = mem.map(function(u){ return "<div class=\"ls-row\"><span class=\"ls-th gsav\">"+esc((zMemName(m, u).replace("@", "")[0]||"?").toUpperCase())+"</span><span class=\"ls-t\"><b>"+esc(zMemName(m, u))+"</b><small>"+(u===m.owner ? "hat das Ziel angelegt" : "kann Tipps hineinlegen")+"</small></span>"+
      (own ? "<button type=\"button\" class=\"btn g s\" data-act=\"zmrem\" data-z=\""+esc(zid)+"\" data-uid=\""+esc(u)+"\">Entfernen</button>" : "")+"</div>"; })
    .concat(inv.map(function(em){ var f = FR.friends.filter(function(x){ return x.email===em; })[0];
      return "<div class=\"ls-row\"><span class=\"ls-th gsav\">"+ic("mail", "ii")+"</span><span class=\"ls-t\"><b>"+esc(f ? atn(f.name) : em)+"</b><small>eingeladen</small></span><button type=\"button\" class=\"btn g s\" data-act=\"zinvdel\" data-z=\""+esc(zid)+"\" data-mail=\""+esc(em)+"\">Zurückziehen</button></div>"; }));
  if(rows.length) h += "<div class=\"ag-grp ls-list\">"+rows.join("")+"</div>";
  var cand = FR.friends.filter(function(f){ return f.email && (m.members||[]).indexOf(f.uid) < 0 && inv.indexOf(f.email) < 0; });
  if(FR.friends.length) h += "<div class=\"ag-grp ls-list\">"+frsPopBtn("Freunde einladen", "zinvpop", " data-z=\""+esc(zid)+"\"")+"</div>";
  else h += "<p class=\"note zhint\">Noch keine Freunde. Ziele teilst du mit Freunden.</p>";
  return h;
}
function zInvite(zid, mail, name){
  var FV = window.firebase.firestore.FieldValue;
  tripRef(zid).update({invites:FV.arrayUnion(mail), viewInvites:FV.arrayRemove(mail)}).then(function(){
    var m = META[zid]; if(m){ m.invites = m.invites || []; if(m.invites.indexOf(mail) < 0) m.invites.push(mail); }
    toast(atn(name)+" zum Ziel eingeladen", false); if(profOpen) renderProfile(); frsPopRender();
  }, function(e){ toast("Einladen fehlgeschlagen: "+(e && e.message), false); });
}
function zInviteDel(zid, mail){
  var FV = window.firebase.firestore.FieldValue;
  tripRef(zid).update({invites:FV.arrayRemove(mail), viewInvites:FV.arrayRemove(mail)}).then(function(){ var m = META[zid]; if(m) m.invites = (m.invites||[]).filter(function(x){ return x!==mail; }); if(profOpen) renderProfile(); }, function(){});
}
function zMemRemove(zid, u){
  var m = META[zid]; if(!m) return;
  askConfirm(zMemName(m, u)+" entfernen?", "Die Person sieht das Ziel danach nicht mehr. Ihre Tipps bleiben im Ziel.", "Entfernen", function(){
    var FV = window.firebase.firestore.FieldValue, up = {members:FV.arrayRemove(u), viewers:FV.arrayRemove(u)}; up["memberEmails."+u] = FV.delete();
    tripRef(zid).update(up).then(function(){ m.members = (m.members||[]).filter(function(x){ return x!==u; }); toast("Entfernt", false); if(profOpen) renderProfile(); }, function(e){ toast("Entfernen fehlgeschlagen: "+(e && e.message), false); });
  });
}
function openZiele(zid){ zFromNt = false; zEdit = null; zOpen = zid || ""; profTab = "ziele"; if(profOpen) renderProfile(); else openProfile(); }
// Merken-Knopf (Lesezeichen): gefüllt, wenn der Ort schon gemerkt ist – dann öffnet er das Ziel
function zMkBtn(q, act, key, cls){
  var f = hasLoc(q) && zFind(q), z = f && Z(f.zid);
  return z ? "<button type=\"button\" class=\""+cls+" zmk on\" data-act=\"zopen\" data-z=\""+esc(f.zid)+"\" aria-label=\"Gemerkt in „"+esc(z.name)+"“\" title=\"Gemerkt in „"+esc(z.name)+"“\">"+ZBM+"</button>"
           : "<button type=\"button\" class=\""+cls+" zmk\" data-act=\""+act+"\" data-k=\""+esc(key)+"\" aria-label=\"Für später merken\" title=\"Für später merken\">"+ZBM+"</button>";
}
document.addEventListener("input", function(e){ if(!zEdit || !e.target) return; if(e.target.id==="zQ") zSearch(e.target.value); else if(e.target.id==="zName") zEdit.n = e.target.value; });
/* ---------- Vollbild für Fotos aus „Entdecken“: wischen durch alle Fotos des Spots, Optionen links ---------- */
var DCV = null;
function dcvMeta(){
  var r = DCV && DC.byKey[DCV.key]; if(!r) return "";
  var cm = r.cm || [], inT = dcHas(r, dcTgt()), h = "<div class=\"pv-side\">";
  // Gefällt mir und Merken wie im Entdecken-Reel (Ferdinand 16.12.2026, Profil-Foto Vorschlag B)
  if(r.la){ var s = spotOf(r); h += "<button type=\"button\" class=\"pvi dcv-lk"+(s.me ? " on" : "")+"\" data-act=\"dcvlike\" aria-pressed=\""+!!s.me+"\" aria-label=\"Gefällt mir\">"+pvSV("like", s.me ? "currentColor" : "")+"<span>"+(s.likes ? dcCnt(s.likes) : "")+"</span></button>"; }
  h += "<button type=\"button\" class=\"pvi"+(DCV.cm?" on":"")+"\" data-act=\"dcvcm\" aria-expanded=\""+DCV.cm+"\" aria-label=\"Kommentare\">"+pvSV("cm")+"<span>"+(cm.length || "")+"</span></button>";
  if(acct.user) h += "<button type=\"button\" class=\"pvi\" data-act=\"dcvsend\" aria-label=\"Im Chat schicken\">"+pvSV("send")+"</button>";
  if(!isRO()) h += "<button type=\"button\" class=\"pvi"+(inT ? " on" : "")+"\" data-act=\"dcvwish\" aria-pressed=\""+!!inT+"\" aria-label=\""+(inT ? "Gemerkt – tippen zum Entfernen" : "Merken")+"\">"+pvSV("save", inT ? "currentColor" : "")+"</button>";
  if(r.la) h += "<button type=\"button\" class=\"pvi\" data-act=\"dcvmap\" aria-label=\"Auf der Karte zeigen\">"+pvSV("map")+"</button>";
  h += "</div>";
  if(DCV.cm){
    var RR = RATES.filter(function(x){ return x[0]===r.rating; })[0];
    h += "<div class=\"pv-panel\"><div class=\"pv-ph\"><b>Kommentare"+(cm.length ? " · "+cm.length : "")+"</b><button type=\"button\" class=\"x\" data-act=\"dcvcm\" aria-label=\"Kommentare schließen\">"+PVX+"</button></div>"+
      "<div class=\"cmlist dcv-cm\">"+(r.note ? "<p><b>"+esc(atn(r.fname||"Freund"))+"</b>"+(RR ? " <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : "")+"<br>„"+esc(r.note)+"“</p>" : "")+
      (cm.length ? recCmHTML(r, "") : (r.note ? "" : "<p class=\"note\">Noch keine Kommentare zu diesem Ort.</p>"))+"</div>"+
      (acct.user && r.by && r.by!==acct.user.uid ? "<button type=\"button\" class=\"btn s\" data-act=\"dcvreply\">"+esc(atn(r.fname||"Freund"))+" im Chat antworten</button>" : "")+"</div>";
  }
  return h;
}
function dcvRefresh(){ var m = $("dcvMeta"); if(m) m.innerHTML = dcvMeta(); }
function dcFull(key, i){
  var r = DC.byKey[key]; if(!r || !(r.photos||[]).length) return;
  i = Math.max(0, Math.min(r.photos.length-1, +i || 0)); DCV = {key:key, i:i, cm:false};
  var n = r.photos.length, L = pvLayer();
  L.innerHTML = "<img class=\"pv-amb\" alt=\"\" aria-hidden=\"true\"><div class=\"pv-wrap full\" id=\"pvWrap\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Foto\"><div class=\"pv-track\" id=\"pvTrack\">"+
    r.photos.map(function(u){ return "<div class=\"pv-slide\"><img src=\""+imgQ(u)+"\" alt=\"Foto\" draggable=\"false\"></div>"; }).join("")+"</div>"+
    (n > 1 ? "<button type=\"button\" class=\"pv-arr l\" data-act=\"phstep\" data-v=\"-1\" aria-label=\"Vorheriges Foto\">‹</button><button type=\"button\" class=\"pv-arr r\" data-act=\"phstep\" data-v=\"1\" aria-label=\"Nächstes Foto\">›</button>" : "")+
    "<div class=\"pv-head\"><span class=\"pv-ttl\">"+esc(r.n)+"<small class=\"dcv-by\""+pfoA(r.by)+">"+esc(atn(r.fname||"Freund"))+"</small></span><button type=\"button\" class=\"pv-fs\" data-act=\"dcvclose\" aria-label=\"Vollbild schließen\">"+PVX+"</button></div>"+
    pvBarsHTML(i, n)+"<div id=\"dcvMeta\">"+dcvMeta()+"</div></div>";
  L.hidden = false; document.body.classList.add("pvfull");
  var tr = $("pvTrack"), tmr = 0;
  tr.scrollLeft = i * tr.clientWidth; requestAnimationFrame(function(){ tr.scrollLeft = i * tr.clientWidth; });
  tr.addEventListener("scroll", function(){ clearTimeout(tmr); tmr = setTimeout(function(){ if(!DCV) return; var j = Math.round(tr.scrollLeft / Math.max(1, tr.clientWidth)); if(j===DCV.i) return; DCV.i = j; pvBarsSet(j, n); }, 90); }, {passive:true});
}
function dcvClose(){ DCV = null; closeJpMore(); pvHide(); }
function dcvSendMenu(btn){
  var r = DCV && DC.byKey[DCV.key]; if(!r) return;
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover("dcv", btn, frPickHead("Im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"dcvto\" data-uid=\""+esc(f.uid)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(atn(chName(f.uid)))+"</span></button>"; }).join(""), "dcvsend");
}
function dcvSendTo(u, key){
  var r = DC.byKey[key || (DCV && DCV.key)]; closeJpMore(); if(!r) return; var cid = chWith(u); if(!cid) return;
  var pl = {n:r.n, c:r.c, la:+r.la, lo:+r.lo, addr:r.addr||"", trip:r.trip||""}; if(r.rating) pl.rating = r.rating; var u0 = (r.photos||[])[DCV ? DCV.i : 0];
  // Bild aus Storage (st:…) als kleines Bild mitschicken: Empfänger dürfen die Datei evtl. nicht lesen (Empfehlungen nur für Freunde)
  (spIs(u0) ? spData(u0) : Promise.resolve(u0)).then(function(d){ if(d) pl.ph = d;
    dcvClose(); closeDcPage(); openChPage(cid, function(){ chDraft = pl; renderChDraft(); setTimeout(function(){ var i = $("chIn"); if(i) i.focus(); }, 80); }); });
}
function dcAdd(key, dk, tid){
  closeJpMore(); tid = tid || S.cur;
  var r = DC.byKey[key], t = S.trips[tid]; if(!r || !t || isViewerOf(tid)) return;
  if(dcInT(t, r)){ toast("„"+r.n+"“ ist schon in "+(tid===S.cur ? "deiner Reise" : "„"+t.name+"“"), false); return; }
  var id = uid("w");
  t.places[id] = {id:id, n:r.n, c:CATNAME[r.c] ? r.c : "sight", la:r.la, lo:r.lo, addr:r.addr||"", note:"Empfehlung von @"+(r.fname||"Freund")+(r.note ? ": "+r.note.slice(0, 200) : ""), list:(t.lists && t.lists[0] || {}).id || null, rec:{by:r.by, name:r.fname||""}};
  save(); spotAdd(r);
  if(tid!==S.cur){ toast("„"+r.n+"“ ist jetzt gemerkt in „"+t.name+"“", false); renderDc(); return; }
  if(dk && dayByKey(dk)){ plan(id, dk); } else toast("„"+r.n+"“ ist jetzt gemerkt", true);
  dirty(); renderSheet(); scheduleOverlay(); renderDc();
}
/* ---------- Suche (Leiste oben): Personen, Reisen, Orte aus allen Reisen, Empfehlungen ---------- */
var gsPage = false, gsQ = "", gsPeople = [], gsT = null, gsBusy = false;
function openGsPage(){ closeMenus(); closeChPage(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); gsPage = true; renderGs(true); $("gsView").hidden = false; navActive(); if(acct.user && FR.friends.length && Date.now() - DC.at > 300000) dcLoad(); if(!SWP.quiet) setTimeout(function(){ var i = $("gsIn"); if(i) i.focus(); }, 60); }   // beim Hereinwischen keine Tastatur
function closeGsPage(){ if(!gsPage) return; gsPage = false; $("gsView").hidden = true; navActive(); }
function gsPeopleSearch(q){
  clearTimeout(gsT); q = q.replace(/^@/, "").toLowerCase();
  if(q.length < 2 || !fbDb || !acct.user){ gsPeople = []; gsBusy = false; return; }
  gsBusy = true;
  gsT = setTimeout(function(){
    fbDb.collection("profiles").where("nameLower", ">=", q).where("nameLower", "<=", q+"\uf8ff").orderBy("nameLower").limit(8).get().then(function(qs){
      if(gsQ.replace(/^@/, "").toLowerCase()!==q) return;
      gsPeople = qs.docs.filter(function(d){ return d.id!==acct.user.uid && !d.data().deleted && srchOk(d.id, d.data()); }).map(function(d){ var v = d.data(); CREATOR[d.id] = v.creator===true; if(v.creator===true) subCount(d.id, function(){ if(gsPage) renderGs(); }); return {uid:d.id, name:v.name, photo:pfPh(v)}; }); gsBusy = false; renderGs();
    }, function(){ gsBusy = false; gsPeople = []; renderGs(); });
  }, 280);
}
function renderGs(full){
  var el = $("gsView"); if(!el || (SWP.keep==="gsView" && el.firstChild)) return;
  var q = gsQ.trim(), w = norm(q).split(/\s+/).filter(Boolean), hit = function(txt){ var h = norm(txt||""); return w.length && w.every(function(x){ return h.indexOf(x) > -1; }); };
  var res = "";
  if(!q){ res = "<p class=\"note nt-empty\">Suche nach Personen, deinen Reisen, Orten aus allen Reisen und Empfehlungen deiner Freunde.</p>"; }
  else {
    var ppl = gsPeople.slice(0, 8), trips = liveIds().filter(function(id){ return hit(S.trips[id].name); });
    var places = [], zpl = [], zls = zielIds().filter(function(id){ return hit(S.trips[id].name); }); Object.keys(S.trips).forEach(function(id){ var t = S.trips[id]; if(t.ziel){ if(!t.arch) Object.keys(t.places||{}).forEach(function(pid){ var p = t.places[pid]; if(p && !p.of && hit([p.n, p.addr, p.note, CATNAME[p.c]].join(" "))) zpl.push({zid:id, p:p}); }); return; } Object.keys(t.places||{}).forEach(function(pid){ var p = t.places[pid]; if(p && !p.of && p.k!=="hotel" && hit([p.n, p.addr, p.note, CATNAME[p.c]].join(" "))) places.push({tid:id, p:p, done:!!(t.done||{})[pid]}); }); });
    var recs = DC.items.filter(function(r){ return hit([r.n, r.addr, r.note, r.fname, r.trip, CATNAME[r.c]].join(" ")); });
    var sec = function(title, n, body){ return n ? "<div class=\"nt-sec\">"+title+" · "+n+"</div><div class=\"ag-grp ls-list\">"+body+"</div>" : ""; };
    res += sec("Personen", ppl.length, ppl.map(function(x){ var st = frState(x.uid);
      return "<div class=\"ls-row\" data-act=\"pfoopen\" data-uid=\""+esc(x.uid)+"\"><span class=\"ls-th gsav\">"+(x.photo ? "<img src=\""+imgQ(x.photo)+"\" alt=\"\">" : esc((x.name[0]||"?").toUpperCase()))+"</span><span class=\"ls-t\"><b>"+esc(atn(x.name))+"</b><small>"+esc([frStLbl(st, x.uid), CREATOR[x.uid] && SUBN[x.uid] ? fmtCount(SUBN[x.uid].n)+(SUBN[x.uid].n===1 ? " Abonnent" : " Abonnenten") : ""].filter(Boolean).join(" · "))+"</small></span>"+folBtn(st, x.uid, x.name)+"</div>"; }).join(""));
    res += sec("Reisen", trips.length, trips.map(function(id){ var t = S.trips[id], cov = tripCover(id);
      return "<button type=\"button\" class=\"ls-row\" data-act=\"gstrip\" data-trip=\""+esc(id)+"\">"+(cov ? "<img class=\"ls-th\" data-ph=\""+cov+"\" alt=\"\">" : "<span class=\"ls-th gsav\">"+esc(((t.name||"?")[0]).toUpperCase())+"</span>")+"<span class=\"ls-t\"><b>"+esc(t.name)+"</b><small>"+esc([rangeLabel(t.start, t.end), isViewerOf(id) ? "beobachtet" : ""].filter(Boolean).join(" · "))+"</small></span></button>"; }).join(""));
    res += sec("Ziele", zls.length, zls.map(function(id){ var z = S.trips[id]; return "<button type=\"button\" class=\"ls-row\" data-act=\"zopen\" data-z=\""+esc(id)+"\"><span class=\"ls-th ico zic\" style=\"--cc:"+tripColor(id)+"\">"+ZBM+"</span><span class=\"ls-t\"><b>"+esc(z.name)+"</b><small>"+zOpenPl(id).length+" gemerkt</small></span></button>"; }).join(""));
    res += sec("Gemerkte Orte", zpl.length, zpl.slice(0, 40).map(function(x){ var p = x.p; return "<button type=\"button\" class=\"ls-row\" data-act=\"zshow\" data-z=\""+esc(x.zid)+"\" data-pid=\""+esc(p.id)+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"ls-t\"><b>"+esc(p.n)+"</b><small>"+esc(["gemerkt in „"+S.trips[x.zid].name+"“", CATNAME[p.c]].join(" · "))+"</small></span><span class=\"ls-go\">"+MAPGO+"</span></button>"; }).join(""));
    res += sec("Orte in deinen Reisen", places.length, places.slice(0, 40).map(function(x){ var p = x.p, ph = ((S.trips[x.tid].photos||{})[p.id]||[]);
      return "<button type=\"button\" class=\"ls-row\" data-act=\"gsplace\" data-trip=\""+esc(x.tid)+"\" data-pid=\""+esc(p.id)+"\">"+(ph.length ? "<img class=\"ls-th\" data-ph=\""+ph[ph.length-1]+"\" alt=\"\">" : "<span class=\"ls-th ico\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span>")+
        "<span class=\"ls-t\"><b>"+esc(p.n)+"</b><small>"+esc([S.trips[x.tid].name, CATNAME[p.c], x.done ? "besucht" : ""].filter(Boolean).join(" · "))+"</small></span><span class=\"ls-go\">"+MAPGO+"</span></button>"; }).join(""));
    res += sec("Empfehlungen von Freunden", recs.length, recs.slice(0, 30).map(function(r){ var RR = RATES.filter(function(x){ return x[0]===r.rating; })[0];
      return "<button type=\"button\" class=\"ls-row\" data-act=\"gsrec\">"+(r.photos && r.photos.length ? "<img class=\"ls-th\" src=\""+imgQ(r.photos[0])+"\" alt=\"\">" : "<span class=\"ls-th ico\" style=\"--cc:"+catCol(r.c)+"\">"+icon(r.c)+"</span>")+
        "<span class=\"ls-t\"><b>"+esc(r.n)+"</b><small>"+esc(atn(r.fname||""))+(RR ? " · <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : "")+(r.trip ? " · "+esc(r.trip) : "")+"</small></span></button>"; }).join(""));
    if(!res) res = "<p class=\"note nt-empty\">"+(gsBusy ? "Suche …" : "Nichts gefunden.")+"</p>";
  }
  if(full || !$("gsRes")){
    el.innerHTML = "<div class=\"pf gs-page\"><div class=\"ls-head\"><div class=\"gs-box\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" id=\"gsIn\" aria-label=\"Suche\" placeholder=\"Personen, Reisen, Orte, Empfehlungen\" autocomplete=\"off\" autocapitalize=\"off\" value=\""+esc(gsQ)+"\"></div></div><div id=\"gsRes\"></div></div>";
  }
  $("gsRes").innerHTML = res; fillPhotos($("gsRes"));
}
document.addEventListener("input", function(e){ if(e.target && e.target.id==="gsIn"){ gsQ = e.target.value; gsPeopleSearch(gsQ.trim()); renderGs(); } });
// Suchfeld der Suchseite (Ferdinand 20.12.2026, BEWEGUNG.md Block 6 Nr. 13): steht oben fest; beim Runterscrollen der Treffer
// gleitet es weg, beim Hochscrollen sofort wieder herein (auch weit unten). Oben (innerhalb der Feldhöhe) und mit Tastatur bleibt es.
// Umschalten erst nach 10 px in einer Richtung (Zittern); Zurückfedern am Ende zählt nicht (Lage auf das Ende begrenzt). Wie iPhone Kern SuchfeldScrollen.
var GSF = {y:0, a:0};
function gsfScroll(v){ var h = v.querySelector(".gs-page>.ls-head"); if(!h) return;
  var weg = h.classList.contains("gs-weg"), y = Math.min(v.scrollTop, Math.max(0, v.scrollHeight - v.clientHeight));
  if(document.activeElement===$("gsIn") || y <= h.offsetHeight){ if(weg) h.classList.remove("gs-weg"); GSF.a = GSF.y = y; return; }
  var d = y - GSF.y; if(!d) return;
  if((d > 0) !== (GSF.y > GSF.a) || GSF.y===GSF.a) GSF.a = GSF.y;
  if(!weg && y - GSF.a > 10){ h.classList.add("gs-weg"); GSF.a = y; } else if(weg && GSF.a - y > 10){ h.classList.remove("gs-weg"); GSF.a = y; }
  GSF.y = y; }
document.addEventListener("scroll", function(e){ if(e.target && e.target.id==="gsView") gsfScroll(e.target); }, true);
document.addEventListener("focusin", function(e){ if(e.target && e.target.id==="gsIn"){ var h = e.target.closest(".ls-head"); if(h) h.classList.remove("gs-weg"); } });
/* ---------- Standort teilen: Mitreisende und Beobachter sehen, wo man gerade ist (außer im Privatsphäre-Modus) ---------- */
var LOC = {tid:null, unsub:null, list:[]}, LOCMK = [], locLastW = 0, locLastP = null, locAutoTried = false;
function ghostKey(){ return "rp-ghost-"+(acct.user ? acct.user.uid : ""); }
function ghostOn(){ return lsGet(ghostKey())==="1"; }
function locTargets(){
  if(!acct.user || !fbDb) return [];
  var tk = todayKey();
  return Object.keys(S.trips).filter(function(tid){
    var g = gidFor(tid), m = META[g] || META[tid], t = S.trips[tid]; if(!m || !t || t.ziel || isViewerOf(tid)) return false;
    if(!((m.members||[]).length > 1 || (m.viewers||[]).length > 0)) return false;
    if(t.start && t.end){ var d0 = new Date(t.start+"T00:00"), d1 = new Date(t.end+"T23:59"), n = new Date(); if(n < d0.getTime() - 864e5 || n > d1.getTime() + 864e5) return false; }
    return true; }).map(gidFor);
}
function locCol(g){ return fbDb.collection("trips").doc(g).collection("loc"); }
function locShare(force){
  if(!me || !acct.user || !fbDb || ghostOn() || !navigator.onLine) return;
  var now = Date.now(); if(!force && now - locLastW < 20000 && locLastP && dist(locLastP, me) < 25) return;
  if(!force && now - locLastW < 8000) return;
  var ts = locTargets(); if(!ts.length) return;
  locLastW = now; locLastP = {la:me.la, lo:me.lo};
  var d = {la:+me.la.toFixed(5), lo:+me.lo.toFixed(5), acc:Math.round(me.acc||0), at:now, name:(PROF && PROF.name) || ""};
  ts.forEach(function(g){ locCol(g).doc(acct.user.uid).set(d).catch(function(){}); });
}
// Abschalten löscht den letzten Punkt in ALLEN geteilten Reisen, auch in beendeten und beobachteten – locTargets() kennt nur die laufenden (31.12.2026)
function locWipe(){ if(!acct.user || !fbDb) return; var me0 = acct.user.uid, gs = {};
  locTargets().forEach(function(g){ gs[g] = 1; });
  Object.keys(META).forEach(function(id){ var m = META[id] || {}; if((m.members||[]).length > 1 || (m.viewers||[]).length) gs[id==="t_nyc" ? gidFor(id) : id] = 1; });
  Object.keys(gs).forEach(function(g){ locWeg(g, me0); }); locLastW = 0; }
// eigener (oder als Besitzer: fremder) Standort-Eintrag einer Reise weg; muss vor dem Austragen laufen, danach fehlt das Recht
function locWeg(g, u){ try { return Promise.resolve(locCol(g).doc(u).delete()).catch(function(){}); } catch(e){ return Promise.resolve(); } }
function setGhost(on){
  lsSet(ghostKey(), on ? "1" : "0"); ghostBtn();
  if(on){ locWipe(); toast("Privatsphäre-Modus an – dein Standort wird nicht geteilt", false); }
  if(typeof frlTick==="function") frlTick(true); // Privatsphäre-Modus = Hauptschalter auch für „Standort mit Freunden teilen“
  if(!on){ locShare(true); toast(locTargets().length ? "Dein Standort wird wieder mit Mitreisenden und Beobachtern geteilt" : "Privatsphäre-Modus aus", false); if(!me && watchId===null) startLocate(true); }
  scheduleOverlay();
}
function ghostBtn(){ var b = $("ghostBtn"); if(!b) return; var on = ghostOn(); b.hidden = !acct.user; /* eigener Standort ist in jedem Modus sichtbar → Privatsphäre immer bedienbar (nicht an isRO koppeln) */ b.classList.toggle("on", on); b.setAttribute("aria-pressed", on);
  b.setAttribute("aria-label", on ? "Privatsphäre-Modus an: Standort wird nicht geteilt" : "Privatsphäre-Modus aus: Standort wird geteilt"); b.title = on ? "Privatsphäre-Modus an" : "Standort wird geteilt"; }
/* Standorte der anderen in der aktuellen Reise beobachten */
function locSync(){
  var g = acct.user && fbDb && S.cur && S.trips[S.cur] ? gidFor(S.cur) : null;
  if(g===LOC.tid) return;
  if(LOC.unsub){ LOC.unsub(); LOC.unsub = null; } LOC.tid = g; LOC.list = [];
  if(!g) return;
  LOC.unsub = locCol(g).onSnapshot(function(qs){ var me0 = acct.user && acct.user.uid;
    LOC.list = qs.docs.filter(function(d){ return d.id!==me0; }).map(function(d){ var v = d.data(); v.uid = d.id; chProf(d.id); return v; }); scheduleOverlay(); },
    function(){ LOC.list = []; });
  if(!locAutoTried && locTargets().length && !ghostOn() && watchId===null && navigator.permissions && navigator.permissions.query){
    locAutoTried = true; navigator.permissions.query({name:"geolocation"}).then(function(r){ if(r.state==="granted" && watchId===null) startLocate(true); }, function(){});
  }
}
function locAgo(at){ var m = Math.round((Date.now() - at)/60000); return m < 1 ? "gerade eben" : m < 60 ? "vor "+m+" Min." : "vor "+Math.round(m/60)+" Std."; }
/* Mitreisende auf der Karte. Mehrere Personen an einer Stelle (Ferdinand 16.12.2026): nie still übereinander –
   wer auch als Freund teilt, erscheint nur als Freund (Profilbild, gebündelt); Mitreisende nahe einem Freund zählen in dessen
   Plakette mit (LOCNEAR), nahe Mitreisende untereinander werden ein Kreis mit Zahl und „Anna +1“. */
var LOCNEAR = [];
function drawLocs(){
  LOCMK = []; LOCNEAR = []; locSync(); var s = "", now = Date.now();
  var fr = {}, fp = [];
  if(typeof FRL!=="undefined" && FRL && typeof frlShow==="function" && frlShow()) frlVisible().forEach(function(v){ fr[v.uid] = 1; var q = pt(frlGlide(v)); fp.push(q); });
  var cl = [];
  LOC.list.forEach(function(v){
    if(!v.la || !v.at || now - v.at > 45*60000 || fr[v.uid]) return;
    var z = pt({la:v.la, lo:v.lo}); if(!onScreen(z, 40)) return;
    var nm = (CHPROF[v.uid] && CHPROF[v.uid].name) || v.name || "?";
    if(fp.some(function(q){ return Math.hypot(q[0] - z[0], q[1] - z[1]) < 40; })){ LOCNEAR.push({x:z[0], y:z[1], uid:v.uid, nm:nm, at:v.at}); return; }
    var c = cl.filter(function(c){ return Math.hypot(c.x - z[0], c.y - z[1]) < 40; })[0];
    if(c) c.m.push({v:v, nm:nm}); else cl.push({x:z[0], y:z[1], m:[{v:v, nm:nm}]});
  });
  cl.forEach(function(c){
    c.m.sort(function(a, b){ return b.v.at - a.v.at; });
    var v = c.m[0].v, nm = c.m[0].nm, z = [c.x, c.y], ph = CHPROF[v.uid] && CHPROF[v.uid].photo, old = now - v.at > 10*60000, cid = "lc"+v.uid.replace(/[^A-Za-z0-9]/g, ""), n = c.m.length;
    s += "<g class=\"locmk\" opacity=\""+(old ? .6 : 1)+"\"><circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"17\" fill=\"#AF52DE\" opacity=\".18\"/>"+
      "<circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"13\" fill=\"#AF52DE\" stroke=\"#fff\" stroke-width=\"2.5\"/>"+
      (ph ? "<clipPath id=\""+cid+"\"><circle cx=\""+f1(z[0])+"\" cy=\""+f1(z[1])+"\" r=\"10.5\"/></clipPath><image href=\""+imgQ(ph)+"\" x=\""+f1(z[0]-10.5)+"\" y=\""+f1(z[1]-10.5)+"\" width=\"21\" height=\"21\" clip-path=\"url(#"+cid+")\" preserveAspectRatio=\"xMidYMid slice\"/>"
          : "<text x=\""+f1(z[0])+"\" y=\""+f1(z[1]+4.5)+"\" text-anchor=\"middle\" font-size=\"13\" font-weight=\"700\" fill=\"#fff\" font-family=\"-apple-system,system-ui,sans-serif\">"+esc((nm[0]||"?").toUpperCase())+"</text>")+
      (n > 1 ? "<circle cx=\""+f1(z[0]+13)+"\" cy=\""+f1(z[1]-13)+"\" r=\"9\" fill=\"var(--accent,#467B95)\" stroke=\"#fff\" stroke-width=\"2\"/><text x=\""+f1(z[0]+13)+"\" y=\""+f1(z[1]-9.3)+"\" text-anchor=\"middle\" font-size=\"11\" font-weight=\"600\" fill=\"#fff\" font-family=\"Inter,-apple-system,system-ui,sans-serif\">"+n+"</text>" : "")+"</g>";
    mkLabel(z[0] + 19, z[1], atn(nm)+(n > 1 ? " +"+(n - 1) : ""), true, 3);
    LOCMK.push({x:z[0], y:z[1], uid:v.uid, nm:nm, at:v.at, alle:c.m.map(function(x){ return x.nm; })});
  });
  return s;
}

/* ---------- Suchfelder: kleines X rechts löscht den ganzen Text (nur Suche, nicht Chat/Notizen) ---------- */
(function(){
  var btn = document.createElement("button"); btn.type = "button"; btn.id = "clrX"; btn.setAttribute("aria-label", "Text löschen"); btn.tabIndex = -1; btn.hidden = true;
  btn.innerHTML = "<svg viewBox=\"0 0 20 20\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"8\" fill=\"currentColor\"/><path d=\"M7 7l6 6M13 7l-6 6\" stroke=\"var(--clrx-fg,#fff)\" stroke-width=\"1.8\" stroke-linecap=\"round\"/></svg>";
  document.body.appendChild(btn);
  var cur = null;
  var ok = function(el){ return el && el.tagName==="INPUT" && (el.getAttribute("type")||"").toLowerCase()==="search" && !el.readOnly && !el.disabled && !el.closest("[data-noclr]"); };
  var place = function(){
    if(!cur || !document.contains(cur) || !cur.value){ btn.hidden = true; if(cur && !cur.value) cur.classList.remove("hasclr"); return; }
    cur.classList.add("hasclr");
    var r = cur.getBoundingClientRect(); if(!r.width || !cur.offsetParent){ btn.hidden = true; return; }
    var top = document.elementFromPoint(Math.round(r.right - 16), Math.round(r.top + r.height/2)); if(top && top!==cur && top!==btn && !btn.contains(top) && !cur.contains(top)){ btn.hidden = true; return; }
    // direkt neben dem Feld im selben Container, nicht fest am Bildschirm: so verrutscht das X nicht, wenn iOS die Seite für die Tastatur verschiebt
    if(cur.nextSibling!==btn) cur.after(btn);
    btn.hidden = false; var op = btn.offsetParent, ox = window.scrollX, oy = window.scrollY;
    if(op && op!==document.body){ var o = op.getBoundingClientRect(); ox = op.scrollLeft - o.left - op.clientLeft; oy = op.scrollTop - o.top - op.clientTop; }
    btn.style.left = Math.round(r.right - 30 + ox)+"px"; btn.style.top = Math.round(r.top + r.height/2 - 14 + oy)+"px";
  };
  document.addEventListener("focusin", function(e){ if(ok(e.target)){ cur = e.target; place(); } });
  document.addEventListener("input", function(e){ if(ok(e.target)){ cur = e.target; place(); } });
  document.addEventListener("focusout", function(e){ if(e.target===cur) setTimeout(place, 120); });
  window.addEventListener("resize", place); document.addEventListener("scroll", place, true);
  document.addEventListener("click", function(){ setTimeout(place, 60); }, true); setInterval(function(){ if(cur) place(); }, 700);
  if(window.visualViewport) window.visualViewport.addEventListener("resize", place);
  var clear = function(e){ e.preventDefault(); e.stopPropagation(); if(!cur) return; var el = cur; el.value = ""; el.dispatchEvent(new Event("input", {bubbles:true})); el.dispatchEvent(new Event("change", {bubbles:true})); el.focus(); place(); };
  btn.addEventListener("pointerdown", function(e){ e.preventDefault(); });
  btn.addEventListener("mousedown", function(e){ e.preventDefault(); });
  btn.addEventListener("click", clear);
})();
/* ---------- Öffnungszeiten (OpenStreetMap): beim Einplanen prüfen, ob der Ort an diesem Tag geöffnet hat ---------- */
var OHC = null, OHQ = {}, OHT = null, OHFAIL = 0, OHNEW = {}, OHWD = ["Mo","Tu","We","Th","Fr","Sa","Su"];
function ohCache(){ if(!OHC){ try { OHC = JSON.parse(lsGet("rp-oh") || "{}") || {}; } catch(e){ OHC = {}; } } return OHC; }
function ohKey(p){ return norm(p.n||"").slice(0, 24)+"|"+(+p.la).toFixed(4)+","+(+p.lo).toFixed(4); }
function ohOf(p){ if(!p || !hasLoc(p) || !p.n || p.k==="hotel") return null; var e = ohCache()[ohKey(p)]; return e ? e : null; }
/* fehlende Öffnungszeiten gesammelt nachladen (eine Overpass-Abfrage für mehrere Orte) */
function ohWant(p){
  if(!p || !hasLoc(p) || !p.n || p.k==="hotel" || p.k==="photo") return;
  var e = ohCache()[ohKey(p)]; if(e && Date.now() - e.at < 14*864e5) return;
  OHQ[ohKey(p)] = p; clearTimeout(OHT); OHT = setTimeout(ohLoad, 700);
}
function ohLoad(){
  var ps = Object.keys(OHQ).map(function(k){ return OHQ[k]; }).slice(0, 25); OHQ = {};
  if(!ps.length || !navigator.onLine || Date.now() - OHFAIL < 300000) return;
  var q = "[out:json][timeout:20];("+ps.map(function(p){ return "nwr(around:80,"+(+p.la).toFixed(5)+","+(+p.lo).toFixed(5)+")[name][opening_hours];"; }).join("")+");out tags center 300;";
  fetch("https://overpass-api.de/api/interpreter", {method:"POST", body:"data="+encodeURIComponent(q), headers:{"Content-Type":"application/x-www-form-urlencoded"}})
    .then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); })
    .then(function(j){
      var els = (j.elements||[]).map(function(e){ var tg = e.tags||{}; return {n:norm(tg.name||""), o:tg.opening_hours, la:e.lat!=null ? e.lat : e.center && e.center.lat, lo:e.lon!=null ? e.lon : e.center && e.center.lon}; }).filter(function(e){ return e.la!=null && e.o; });
      var C = ohCache(), now = Date.now(), warn = [];
      ps.forEach(function(p){
        var nm = norm(p.n), best = null, bd = 1e9;
        els.forEach(function(e){ var a = nm.slice(0, 8), b = e.n.slice(0, 8); if(!a || !b || (e.n.indexOf(a)!==0 && nm.indexOf(b)!==0)) return; var d = dist(p, e); if(d < 100 && d < bd){ bd = d; best = e; } });
        C[ohKey(p)] = {o:best ? best.o.slice(0, 200) : "", at:now};
        if(best && p.id && OHNEW[p.id] && T().places[p.id]){ delete OHNEW[p.id]; var k = dayOf(p.id), w = k && ohCheck(best.o, k, timeOf(p.id)); if(w && w.closed) warn.push(p.n+" ("+dayByKey(k).wd+")"); }
      });
      var keys = Object.keys(C); if(keys.length > 400) keys.sort(function(a, b){ return C[a].at - C[b].at; }).slice(0, keys.length - 400).forEach(function(k){ delete C[k]; });
      lsSet("rp-oh", JSON.stringify(C));
      renderSheetSoon(); if(sel && sel!=="poi") renderCard();
      if(warn.length) toast("Laut OpenStreetMap geschlossen: "+warn.join(", "), false);
    }, function(){ OHFAIL = Date.now(); });
}
/* Öffnungszeiten eines Orts: nur aus den Online-Daten (OpenStreetMap), nie aus der Notiz */
function ohInfo(p){
  if(!p || p.k==="hotel") return null;
  var e = ohOf(p); return e && e.o ? {o:e.o, W:e.o, src:"OpenStreetMap"} : null;
}
/* Warnung, wenn ein eingeplanter Ort zur gewählten Zeit (oder am Tag) geschlossen hat */
function ohWarn(id){
  var p = P(id), k = dayOf(id), i = p && k && ohInfo(p), w = i && ohCheck(i.W, k, timeOf(id)); if(!w) return "";
  return w.closed ? p.n+" hat am "+dayByKey(k).wd+" laut "+i.src+" geschlossen" : w.late ? p.n+" hat um "+timeOf(id)+" laut "+i.src+" zu (geöffnet "+w.txt+")" : "";
}
/* einfache opening_hours-Regeln lesen: „Mo-Fr 09:00-17:00; Sa 10:00-14:00; Su off“, „24/7“ – sonst null (dann nur den Text zeigen) */
function ohParse(s){
  s = String(s||"").trim(); if(!s) return null;
  var W = [[], [], [], [], [], [], []], seen = [0,0,0,0,0,0,0];
  if(/^24\/7$/.test(s)) return W.map(function(){ return [[0, 1440]]; });
  var rules = s.split(/\s*;\s*|\s*,\s*(?=(?:Mo|Tu|We|Th|Fr|Sa|Su|PH)\b)/), ok = true;
  rules.forEach(function(r){ if(!ok || !r) return;
    var m = /^((?:(?:Mo|Tu|We|Th|Fr|Sa|Su|PH|SH)(?:-(?:Mo|Tu|We|Th|Fr|Sa|Su))?)(?:\s*,\s*(?:(?:Mo|Tu|We|Th|Fr|Sa|Su|PH|SH)(?:-(?:Mo|Tu|We|Th|Fr|Sa|Su))?))*)?\s*(.*)$/.exec(r);
    var ds = [], sel = m[1], rest = m[2].trim();
    if(sel){ sel.split(/\s*,\s*/).forEach(function(x){ var ab = x.split("-"), a = OHWD.indexOf(ab[0]), b = ab[1] ? OHWD.indexOf(ab[1]) : a; if(a < 0) return; for(var i = a, n = 0; n < 7; i = (i+1)%7, n++){ ds.push(i); if(i===b) break; } }); if(!ds.length) return; }
    else ds = [0,1,2,3,4,5,6];
    var iv = [];
    if(/^(off|closed)$/i.test(rest)) iv = [];
    else if(/^24\/7$/.test(rest)) iv = [[0, 1440]];
    else { rest.split(/\s*,\s*/).forEach(function(t){ var q = /^(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})\+?$/.exec(t), q2 = /^(\d{1,2}):(\d{2})\+$/.exec(t);
      if(q){ var a = +q[1]*60 + +q[2], b = +q[3]*60 + +q[4]; if(b <= a) b += 1440; iv.push([a, b]); } else if(q2) iv.push([+q2[1]*60 + +q2[2], 1440]); else ok = false; }); }
    ds.forEach(function(d){ W[d] = iv.slice(); seen[d] = 1; });
  });
  return ok && seen.some(Boolean) ? W : null; // nicht genannte Tage gelten in OSM als geschlossen
}
function ohFmt(m){ m = m % 1440; return String(Math.floor(m/60)).padStart(2, "0")+":"+String(m%60).padStart(2, "0"); }
/* Ergebnis für einen Tag (und optional eine Uhrzeit): {closed}, {late}, {txt} oder null wenn unbekannt */
function ohCheck(o, k, tm){
  var W = Array.isArray(o) ? o : ohParse(o), d = parseD(k); if(!W || !d) return null;
  var iv = W[(d.getUTCDay() + 6) % 7]; if(!iv) return null;
  if(!iv.length) return {closed:true, txt:"geschlossen"};
  var txt = iv.map(function(x){ return ohFmt(x[0])+"–"+(x[1]===1440 ? "24:00" : ohFmt(x[1])); }).join(", ");
  var q = /^(\d{1,2}):(\d{2})$/.exec(tm||"");
  if(q){ var t = +q[1]*60 + +q[2]; if(!iv.some(function(x){ return t >= x[0] && t < x[1]; })) return {late:true, txt:txt}; }
  return {txt:txt};
}
/* kleine Warnung im Tagesplan */
function ohRowMark(id){
  var p = P(id), k = dayOf(id); if(!p || !k) return ""; ohWant(p);
  var e = ohInfo(p), w = e && ohCheck(e.W, k, timeOf(id)); if(!w) return "";
  return w.closed ? "<span class=\"ohx\" title=\"Laut "+e.src+": "+esc(e.o)+"\">geschlossen</span> · " : w.late ? "<span class=\"ohx\" title=\"Geöffnet "+esc(w.txt)+"\">um "+esc(timeOf(id))+" zu</span> · " : "";
}
/* Zeile in der Ortskarte: nur der geplante Tag, die ganze Woche zum Aufklappen (Detailansicht: immer alles) */
var ohOpen = null;
function ohLine(p, k, full){
  if(!p) return ""; ohWant(p); var e = ohInfo(p); if(!e) return "";
  var w = k && ohCheck(e.W, k, k ? timeOf(p.id) : ""), D = k && dayByKey(k);
  var head = w && D ? (w.closed ? "<b class=\"ohx\">Am "+esc(D.wd)+" geschlossen</b>" : w.late ? "<b class=\"ohx\">Um "+esc(timeOf(p.id))+" geschlossen</b> · "+esc(D.wd)+" "+esc(w.txt) : "Am "+esc(D.wd)+" geöffnet "+esc(w.txt)) : "";
  var ic = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M10 5.5V10l3 2\"/></svg>";
  var week = e.o.split(/;\s*/).map(esc).join("<br>");
  if(full) return "<p class=\"ohl\">"+ic+"<span>"+(head ? head+"<small>"+week+"</small>" : "Öffnungszeiten<small>"+week+"</small>")+"</span></p>";
  var open = ohOpen===p.id;
  return "<div class=\"ohl ohbox"+(open?" open":"")+"\"><button type=\"button\" class=\"ohsum\" data-act=\"ohopen\" data-id=\""+esc(p.id)+"\" aria-expanded=\""+open+"\">"+ic+"<span>"+(head || "Öffnungszeiten")+"</span>"+CHEV+"</button>"+(open ? "<small>"+week+"</small>" : "")+"</div>";
}
/* ---------- Vorschläge entlang einer Gehroute: aus der Wunschliste und öffentliche Orte (OpenStreetMap) ---------- */
var SUG = {li:-1, tab:"wish", cat:"", pub:{}, busy:false, err:""}, SUGR = 250;
function sugBtn(i){ if(isRO()) return ""; var n = sugCount(i); return "<button type=\"button\" class=\"viab sugb\" data-act=\"sugopen\" data-leg=\""+i+"\" title=\"Vorschläge auf dem Weg\" aria-label=\"Vorschläge auf diesem Weg"+(n ? ": "+n+" in der Nähe" : "")+"\">"+(n ? "<b>"+(n > 9 ? "9+" : n)+"</b>" : "")+"<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 2.5l1.6 4.1 4.4.3-3.4 2.8 1.1 4.3L10 11.6 6.3 14l1.1-4.3L4 6.9l4.4-.3z\"/><path d=\"M15.5 13.5l.6 1.5 1.5.6-1.5.6-.6 1.5-.6-1.5-1.5-.6 1.5-.6z\"/></svg></button>"; }
function sugPath(pr){ var p = walkPath(pr[0], pr[1], legVia(pr[0], pr[1])); return p && p.length > 1 ? p : [pr[0], pr[1]]; }
function sugDist(q, path){
  var k = 111320, cs = Math.cos(q.la*Math.PI/180), best = Infinity;
  for(var i = 0; i < path.length - 1; i++){
    var ax = (path[i].lo - q.lo)*k*cs, ay = (path[i].la - q.la)*k, bx = (path[i+1].lo - q.lo)*k*cs, by = (path[i+1].la - q.la)*k;
    var dx = bx - ax, dy = by - ay, L = dx*dx + dy*dy, t = L ? Math.max(0, Math.min(1, -(ax*dx + ay*dy)/L)) : 0, x = ax + t*dx, y = ay + t*dy;
    best = Math.min(best, Math.sqrt(x*x + y*y));
  }
  return best;
}
function sugInsertIdx(pr){ var o = ord(cur), bi = pr[1].id ? o.indexOf(pr[1].id) : -1; if(bi > -1) return bi; var ai = pr[0].id ? o.indexOf(pr[0].id) : -1; return ai > -1 ? ai + 1 : o.length; }
function sugOsmCat(tg){
  var a = tg.amenity, t = tg.tourism, s = tg.shop, l = tg.leisure, h = tg.historic;
  if(/^(restaurant|fast_food|food_court)$/.test(a)) return "essen";
  if(/^(cafe|ice_cream)$/.test(a) || /^(bakery|confectionery|chocolate|pastry)$/.test(s)) return "cafe";
  if(/^(bar|pub|biergarten|nightclub)$/.test(a)) return "bar";
  if(/^(museum|gallery)$/.test(t) || /^(theatre|arts_centre|cinema)$/.test(a)) return "kultur";
  if(t==="viewpoint") return "aussicht";
  if(/^(park|garden)$/.test(l) || t==="zoo") return "park";
  if(/^(attraction|artwork)$/.test(t) || h || a==="place_of_worship") return "sight";
  if(s) return "shop";
  if(/^(spa)$/.test(a) || /^(sports_centre|fitness_centre|water_park|bowling_alley)$/.test(l) || t==="theme_park") return "erlebnis";
  return "sight";
}
function sugLoadPub(li){
  var LG = dayLegs(cur), pr = LG[li]; if(!pr) return;
  var path = sugPath(pr), step = Math.max(1, Math.ceil(path.length/40)), pts = [];
  for(var i = 0; i < path.length; i += step) pts.push(path[i]); pts.push(path[path.length-1]);
  var key = cur+"|"+li+"|"+pts.map(function(p){ return (+p.la).toFixed(4)+","+(+p.lo).toFixed(4); }).join(";");
  if(SUG.pub[key]){ SUG.pubKey = key; return; }
  SUG.pubKey = key; SUG.busy = true; SUG.err = ""; renderSug();
  var ll = pts.map(function(p){ return (+p.la).toFixed(5)+","+(+p.lo).toFixed(5); }).join(","), A = "(around:"+SUGR+","+ll+")";
  var q = "[out:json][timeout:20];(" +
    "nwr"+A+"[amenity~\"^(restaurant|fast_food|cafe|ice_cream|bar|pub|biergarten|theatre|arts_centre|place_of_worship|spa)$\"][name];" +
    "nwr"+A+"[tourism~\"^(museum|gallery|attraction|viewpoint|artwork|zoo|theme_park)$\"][name];" +
    "nwr"+A+"[shop~\"^(bakery|confectionery|chocolate|pastry|deli|books|clothes|department_store|gift|boutique|jewelry|shoes)$\"][name];" +
    "nwr"+A+"[leisure~\"^(park|garden)$\"][name];" +
    "nwr"+A+"[historic~\"^(monument|memorial|building|castle)$\"][name];" +
    ");out center 200;";
  fetch("https://overpass-api.de/api/interpreter", {method:"POST", body:"data="+encodeURIComponent(q), headers:{"Content-Type":"application/x-www-form-urlencoded"}})
    .then(function(r){ if(!r.ok) throw new Error("HTTP "+r.status); return r.json(); })
    .then(function(j){
      var seen = {}, out = [];
      (j.elements||[]).forEach(function(e){ var tg = e.tags || {}, la = e.lat!=null ? e.lat : e.center && e.center.lat, lo = e.lon!=null ? e.lon : e.center && e.center.lon; if(la==null || !tg.name) return;
        var k2 = norm(tg.name).slice(0, 14); if(seen[k2]) return; seen[k2] = 1;
        var addr = [tg["addr:housenumber"], tg["addr:street"]].filter(Boolean).join(" ");
        out.push({n:tg.name, la:+la.toFixed(6), lo:+lo.toFixed(6), c:sugOsmCat(tg), addr:addr, kind:tg.cuisine ? tg.cuisine.split(";")[0].replace(/_/g, " ") : (tg.amenity || tg.tourism || tg.shop || tg.leisure || tg.historic || "").replace(/_/g, " ")});
      });
      SUG.pub[key] = out; SUG.busy = false; renderSug();
    }, function(e){ SUG.busy = false; SUG.err = "Öffentliche Vorschläge konnten nicht geladen werden ("+(e && e.message || "Netz")+")."; renderSug(); });
}
function openSug(li){ SUG.li = li; SUG.tab = SUG.tab || "wish"; SUG.sc = 0;
  var pr = dayLegs(cur)[li]; if(pr && SUG.tab!=="pub"){ var path = sugPath(pr), has = function(tb){ return sugItems(tb, path).some(function(r){ return !r.inT; }); };
    if(!has(SUG.tab)) SUG.tab = ["wish", "zl", "fr"].filter(has)[0] || SUG.tab; } // gleich den Reiter mit Treffern zeigen
  renderSug(true); if(SUG.tab==="pub") sugLoadPub(li); }
/* Kandidaten eines Wegs: Wunschliste, gemerkte Orte aus Zielen, Empfehlungen von Freunden, öffentliche Orte */
function sugItems(tb, path){
  var list = [], R = SUGR*1.6;
  if(tb==="wish"){
    wishes().forEach(function(p){ if(!hasLoc(p) || p.k==="hotel") return; var d = sugDist(p, path); if(d <= R) list.push({id:p.id, n:p.n, c:p.c, la:p.la, lo:p.lo, d:d, sub:p.addr || listName(p.list)}); });
  } else if(tb==="zl"){
    zielIds().forEach(function(zid){ var z = S.trips[zid]; Object.keys(z.places||{}).forEach(function(pid){ var p = z.places[pid]; if(!p || p.of || !hasLoc(p)) return; var d = sugDist(p, path); if(d > R) return;
      list.push({n:p.n, c:CATNAME[p.c] ? p.c : "sight", la:p.la, lo:p.lo, d:d, addr:p.addr, zp:p, zr:zid+"/"+pid, sub:"gemerkt in „"+z.name+"“"+(p.rec && p.rec.name ? " · von @"+p.rec.name : ""), inT:zLinked(T(), zid, p)}); }); });
  } else if(tb==="fr"){
    DC.items.forEach(function(r){ if(!r.la) return; var d = sugDist(r, path); if(d <= R){ var RR = RATES.filter(function(x){ return x[0]===r.rating; })[0];
      list.push({n:r.n, c:CATNAME[r.c] ? r.c : "sight", la:r.la, lo:r.lo, d:d, addr:r.addr, fr:r, sub:atn((r.fname||"Freund"))+(RR ? " · "+RR[1] : "")+(r.hl ? " · ★ Highlight" : ""), inT:sugInTrip(r)}); } });
  } else {
    (SUG.pub[SUG.pubKey] || []).forEach(function(r){ var d = sugDist(r, path); if(d <= SUGR) list.push({n:r.n, c:r.c, la:r.la, lo:r.lo, d:d, addr:r.addr, sub:[r.kind, r.addr].filter(Boolean).join(" · "), pub:1, inT:sugInTrip(r)}); });
  }
  return list;
}
/* Zahl am Stern-Knopf: Wünsche, gemerkte Orte und Freundes-Empfehlungen nah an diesem Weg (noch nicht in der Reise) */
function sugCount(i){
  var pr = dayLegs(cur)[i]; if(!pr) return 0; var path = sugPath(pr);
  return ["wish", "zl", "fr"].reduce(function(n, tb){ return n + sugItems(tb, path).filter(function(r){ return !r.inT; }).length; }, 0);
}
function sugInTrip(r){ var t = T(), nm = norm(r.n).slice(0, 6); return Object.keys(t.places).some(function(id){ var p = t.places[id]; return p && hasLoc(p) && dist(p, r) < 80 && norm(p.n).slice(0, 6)===nm; }); }
function renderSug(first){
  var LG = dayLegs(cur), pr = LG[SUG.li]; if(!pr){ closeCatPop(); return; }
  var path = sugPath(pr), list = sugItems(SUG.tab, path);
  var counts = {}; list.forEach(function(r){ counts[r.c] = (counts[r.c]||0) + 1; });
  if(SUG.cat) list = list.filter(function(r){ return r.c===SUG.cat; });
  list.sort(function(a, b){ return a.d - b.d; });
  SUG.list = list;
  var h = "<div class=\"pop-card sug-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Vorschläge auf dem Weg\"><div class=\"pop-head\"><h4>Vorschläge auf dem Weg</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">"+esc(pr[0].n || "Hotel")+" → "+esc(pr[1].n || "Hotel")+" · bis "+(SUG.tab!=="pub" ? Math.round(SUGR*1.6) : SUGR)+" m vom Weg</p>"+
    "<div class=\"pf-seg\" role=\"tablist\"><button type=\"button\" role=\"tab\" data-act=\"sugtab\" data-v=\"wish\" aria-selected=\""+(SUG.tab==="wish")+"\">Gemerkt</button><button type=\"button\" role=\"tab\" data-act=\"sugtab\" data-v=\"zl\" aria-selected=\""+(SUG.tab==="zl")+"\">Gemerkt</button><button type=\"button\" role=\"tab\" data-act=\"sugtab\" data-v=\"fr\" aria-selected=\""+(SUG.tab==="fr")+"\">Freunde</button><button type=\"button\" role=\"tab\" data-act=\"sugtab\" data-v=\"pub\" aria-selected=\""+(SUG.tab==="pub")+"\">Öffentlich</button></div>"+
    "<div class=\"srcats sugcats\" role=\"tablist\" aria-label=\"Kategorie\"><button type=\"button\" role=\"tab\" data-act=\"sugcat\" data-v=\"\" aria-selected=\""+(!SUG.cat)+"\">Alle</button>"+
      CATS.filter(function(c){ return c[0]!=="event"; }).map(function(c){ return "<button type=\"button\" role=\"tab\" data-act=\"sugcat\" data-v=\""+c[0]+"\" aria-selected=\""+(SUG.cat===c[0])+"\" style=\"--cc:"+catCol(c[0])+"\">"+icon(c[0])+"<span>"+esc(c[1])+(counts[c[0]] ? " · "+counts[c[0]] : "")+"</span></button>"; }).join("")+"</div><div class=\"sug-list\">";
  if(SUG.tab==="pub" && SUG.busy) h += "<p class=\"note nt-empty\">Suche Orte entlang des Wegs …</p>";
  else if(SUG.tab==="pub" && SUG.err) h += "<p class=\"note nt-empty\">"+esc(SUG.err)+"</p><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"sugretry\">Nochmal versuchen</button></div>";
  else if(SUG.tab==="fr" && !acct.user) h += "<p class=\"note nt-empty\">Melde dich an, um Empfehlungen deiner Freunde zu sehen.</p>";
  else if(SUG.tab==="fr" && !FR.friends.length) h += "<p class=\"note nt-empty\">Schick Freundschaftsanfragen – die besuchten und gut bewerteten Orte deiner Freunde erscheinen dann hier.</p>";
  else if(SUG.tab==="fr" && DC.busy && !DC.items.length) h += skel(3);
  else if(!list.length) h += "<p class=\"note nt-empty\">"+(SUG.tab==="fr" ? "Deine Freunde haben entlang dieses Wegs noch nichts empfohlen." : SUG.tab==="wish" ? "Keine gemerkten Orte"+(SUG.cat ? " dieser Kategorie" : "")+" in der Nähe dieses Wegs." : SUG.tab==="zl" ? "Keine gemerkten Orte"+(SUG.cat ? " dieser Kategorie" : "")+" in der Nähe dieses Wegs." : "Keine öffentlichen Orte"+(SUG.cat ? " dieser Kategorie" : "")+" direkt am Weg gefunden.")+"</p>";
  else h += "<ul class=\"srlist\">"+list.slice(0, 60).map(function(r, i){
      return "<li class=\"sug-row\"><button type=\"button\" class=\"srow\" data-act=\"sugmap\" data-i=\""+i+"\"><span class=\"sric\" style=\"color:"+catCol(r.c)+"\">"+icon(r.c)+"</span><span class=\"srt\"><b>"+esc(r.n)+"</b><small>"+esc([Math.round(r.d/10)*10+" m vom Weg", CATNAME[r.c], r.sub].filter(Boolean).join(" · "))+"</small></span></button>"+
        (r.inT ? "<span class=\"dc-in sug-in\">✓ In Reise</span>" : "<button type=\"button\" class=\"btn s sug-add\" data-act=\"sugadd\" data-i=\""+i+"\">Einschieben</button>")+"</li>"; }).join("")+"</ul>";
  h += "</div></div>";
  if(first) { var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
}
function sugAdd(i){
  var r = SUG.list && SUG.list[i], LG = dayLegs(cur), pr = LG[SUG.li]; if(!r || !pr || isRO()) return;
  var at = sugInsertIdx(pr), id = r.id;
  if(!id){ id = uid("w"); T().places[id] = {id:id, n:r.n.slice(0, 80), c:r.c, list:(T().lists[0]||{}).id || null, note:r.fr ? "Empfehlung von @"+(r.fr.fname||"Freund")+(r.fr.note ? ": "+r.fr.note.slice(0, 200) : "") : "", addr:(r.addr||"").slice(0, 120), la:r.la, lo:r.lo}; if(r.fr) T().places[id].rec = {by:r.fr.by, name:r.fr.fname||""};
    if(r.zp){ var q = T().places[id]; q.note = r.zp.note || ""; q.zl = r.zr; if(r.zp.rec) q.rec = r.zp.rec; if(r.zp.gid) q.gid = r.zp.gid; } }
  closeCatPop(); plan(id, cur, at); tab = "day"; renderAll(); select(id);
}
function sugMap(i){
  var r = SUG.list && SUG.list[i]; if(!r) return; closeCatPop();
  if(r.id){ select(r.id); revealPoint(P(r.id), 16, true); return; }
  poiSel = {n:r.n, cls:"", sub:"", c:r.c, la:r.la, lo:r.lo, addr:r.addr || ""}; sel = null; select("poi"); poiSel = poiSel || null;
  renderCard(); scheduleOverlay(); revealPoint({la:r.la, lo:r.lo}, 16, true);
}
