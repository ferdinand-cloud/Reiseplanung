/* ---------- Gruppen ausbauen (Ferdinand 08.12.2026) ----------
   Ortsgruppe (Orte liegen beieinander, z. B. „Little Italy“) oder Themengruppe (verstreut, z. B. „Strände“ auf dem Roadtrip).
   Art: automatisch nach Lage (alle Orte höchstens GRPNAH m vom Mittelpunkt), umstellbar über t.groups[gid].k = "o" | "t".
   - Ganze Gruppe auf einen Tag legen: Bereich von unten mit Tag-Auswahl und Häkchen-Liste (gtOpen). Noch nicht eingeplante Orte
     sind angehakt (Themengruppe: nur die nah am Tag), an anderem Tag eingeplante und auf dieser Reise schon besuchte nicht.
     Die Orte kommen in kurzer Laufreihenfolge auf den Tag; Ortsgruppe zusätzlich als Überschrift im Tagesplan (T().dg).
   - Fortschritt je Gruppe: „4 von 6 eingeplant · 2 besucht“.
   - Karte: beim Rauszoomen wird eine Ortsgruppe der Wunschliste zur Kapsel „Name · n“ (grpCaps in drawOverlay), Tipp filtert.
   - Teilen im Chat: msg.day mit gn (Gruppenname) statt dn; „Gruppe übernehmen“ legt Orte samt Gruppe in der Wunschliste an. */
var GRPNAH = 2000, GT = null, GCMK = [], GRPNEWK = "o";
// Umschalter Ort | Thema (beim Anlegen: act grpnk, beim Bearbeiten: act grpkind mit data-g)
function grpKindSeg(act, k, gid){ return "<span class=\"gkind\" role=\"radiogroup\" aria-label=\"Art der Gruppe\">"+[["o", "Ort", "pin"], ["t", "Thema", "group"]].map(function(x){ return "<button type=\"button\" role=\"radio\" aria-checked=\""+(k===x[0])+"\" data-act=\""+act+"\" data-k=\""+x[0]+"\""+(gid ? " data-g=\""+gid+"\"" : "")+">"+ic(x[2], "ii")+x[1]+"</button>"; }).join("")+"</span>"; }
function grpPlaces(gid){ var t = T(); return Object.keys(t.places||{}).map(function(k){ return t.places[k]; }).filter(function(p){ return p && !p.of && p.k!=="hotel" && p.c!=="hotel" && p.k!=="slot" && inGrp(p, gid); }); }
function grpVisited(id){ var d = T().done || {}; return visitsOf(id).some(function(v){ return d[v.id]; }); }
function grpCenter(ps){ ps = ps.filter(hasLoc); if(!ps.length) return null; var la = 0, lo = 0; ps.forEach(function(p){ la += +p.la; lo += +p.lo; }); return {la:la/ps.length, lo:lo/ps.length}; }
function grpAutoOrt(gid){ var ps = grpPlaces(gid).filter(hasLoc), c = grpCenter(ps); if(!c || ps.length < 2) return true; return ps.every(function(p){ return dist(p, c) <= GRPNAH; }); }
function grpIsOrt(gid){ var g = (T().groups||{})[gid]; if(g && g.k==="o") return true; if(g && g.k==="t") return false; return grpAutoOrt(gid); }
function grpProg(gid){ var a = grpPlaces(gid), pl = 0, vs = 0; a.forEach(function(p){ if(visitsOf(p.id).length) pl++; if(grpVisited(p.id)) vs++; }); return {n:a.length, pl:pl, vs:vs}; }
function grpProgTxt(gid){ var g = grpProg(gid); if(!g.n) return ""; return g.pl+" von "+g.n+" eingeplant"+(g.vs ? " · "+g.vs+" besucht" : ""); }
function grpKindSet(gid, k){ var t = T(); if(!t.groups || !t.groups[gid]) return; var g = Object.assign({}, t.groups[gid]); if(k==="o" || k==="t") g.k = k; else delete g.k; t.groups[gid] = g; save(); }

/* Leiste über der gefilterten Wunschliste bzw. Kopf einer Gruppe in der Ansicht „Gruppe“ */
function grpBar(gid){
  if(!grpName(gid)) return ""; var o = grpIsOrt(gid), ro = isRO();
  return "<div class=\"gbar\" data-g=\""+gid+"\"><span class=\"gbar-i\">"+(o ? ic("pin", "ii") : GRPICO)+"</span><span class=\"gbar-t\"><b>"+esc(grpName(gid))+"</b><small>"+(o ? "Ortsgruppe" : "Themengruppe")+(grpProgTxt(gid) ? " · "+grpProgTxt(gid) : "")+"</small></span>"+
    (ro ? "" : "<button type=\"button\" class=\"gbar-b\" data-act=\"grpplan\" data-g=\""+gid+"\" aria-label=\"Gruppe auf einen Tag legen\">"+ic("cal", "ii")+"<span>Einplanen</span></button>")+
    (acct.user && !isViewerOf(S.cur) ? "<button type=\"button\" class=\"gbar-b gbar-s\" data-act=\"grpshare\" data-g=\""+gid+"\" aria-label=\"Gruppe im Chat schicken\">"+ic("send", "ii")+"</button>" : "")+"</div>";
}

/* ---------- Ganze Gruppe auf einen Tag legen ---------- */
function gtOpen(gid, k){
  if(isRO() || !grpName(gid)) return;
  if(!days().length){ toast("Die Reise hat noch keine Tage", false); return; }
  k = k && dayByKey(k) ? k : dayByKey(cur) ? cur : days()[0].key;
  GT = {gid:gid, k:k, sel:gtDefault(gid, k)}; gtRender();
}
// Tagesanker für Themengruppen: Ziele des Tages, sonst Hotel, sonst Mittelpunkt der Stopps
function gtNear(p, k){
  if(!hasLoc(p)) return false;
  if(zMulti()){ var z = zielOfP(p); return !!z && ortsOn(k).indexOf(z) > -1; }
  var D = dayByKey(k), a = D && (D.hotel || D.ort); if(a && hasLoc(a)) return dist(a, p) < 15000;
  var c = grpCenter(ord(k).map(P).filter(Boolean)); return !c || dist(c, p) < 15000;
}
function gtState(p, k){
  var vs = visitsOf(p.id), here = vs.filter(function(v){ return v.k===k; })[0];
  if(here) return {s:"here"};
  if(grpVisited(p.id)) return {s:"seen", k:(vs.filter(function(v){ return T().done[v.id]; })[0]||{}).k};
  if(vs.length) return {s:"other", k:vs[0].k};
  return {s:"free"};
}
function gtDefault(gid, k){ var sel = {}, ort = grpIsOrt(gid);
  grpPlaces(gid).forEach(function(p){ var st = gtState(p, k); if(st.s==="free" && (ort || gtNear(p, k))) sel[p.id] = 1; }); return sel; }
function gtRender(){
  if(!GT) return; var D = dayByKey(GT.k); if(!D || !grpName(GT.gid)){ GT = null; return; }
  var cp = $("catPop"), L = cp.querySelector(".gt-list"), st0 = L ? L.scrollTop : 0, R = cp.querySelector(".gt-days"), sl0 = R ? R.scrollLeft : -1;
  var ort = grpIsOrt(GT.gid), ps = grpPlaces(GT.gid).sort(function(a, b){ return a.n.localeCompare(b.n, "de"); }), tk = todayKey();
  var ns = ps.filter(function(p){ return GT.sel[p.id]; }).length;
  var h = "<div class=\"pop-card gt-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppe einplanen\"><div class=\"pop-head\"><h4>„"+esc(grpName(GT.gid))+"“ einplanen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"gt-days plan-days\" role=\"radiogroup\" aria-label=\"Tag\">"+days().map(function(d){ var on = d.key===GT.k;
      return "<button type=\"button\" role=\"radio\" aria-checked=\""+on+"\" class=\"pd"+(on ? " on" : "")+"\" data-act=\"gtday\" data-day=\""+d.key+"\" style=\"--dc:"+dayColor(d)+"\"><i>"+d.n+"</i><b>"+esc(d.lbl)+"</b>"+(d.key===tk ? "<span><em class=\"pd-today\">Heute</em></span>" : "")+"</button>"; }).join("")+"</div>"+
    "<p class=\"note gt-hint\">"+(ort ? "Angehakte Orte kommen in kurzer Laufreihenfolge auf "+esc(D.lbl)+", im Tagesplan unter der Überschrift „"+esc(grpName(GT.gid))+"“." : "Themengruppe: angehakt sind die Orte nah an "+esc(D.lbl)+". Sie kommen einzeln in den Tagesplan.")+"</p>"+
    "<div class=\"pop-list glist gt-list\">"+ps.map(function(p){ var s = gtState(p, GT.k), on = s.s==="here" || !!GT.sel[p.id], Ds = s.k && dayByKey(s.k);
      var sub = s.s==="here" ? "schon an diesem Tag" : s.s==="seen" ? "bereits besucht"+(Ds ? " · "+esc(Ds.lbl) : "")+(GT.sel[p.id] ? " · nochmal hin" : "") : s.s==="other" ? "eingeplant "+(Ds ? esc(Ds.lbl) : "")+(GT.sel[p.id] ? " · wird verschoben" : "") : !ort && !gtNear(p, GT.k) ? "weiter weg" : "noch nicht eingeplant";
      return "<button type=\"button\" data-act=\"gttog\" data-pid=\""+p.id+"\" aria-pressed=\""+on+"\""+(s.s==="here" ? " aria-disabled=\"true\"" : "")+" class=\"gt-r gt-"+s.s+"\"><span class=\"cic\">"+icon(p.c)+"</span><span class=\"gt-t\"><span>"+esc(p.n)+"</span><small>"+sub+"</small></span></button>"; }).join("")+"</div>"+
    "<button type=\"button\" class=\"btn gt-ok\" data-act=\"gtsave\""+(ns ? "" : " aria-disabled=\"true\"")+">"+(ns ? ns+(ns===1 ? " Ort" : " Orte")+" auf "+esc(D.lbl) : "Orte antippen")+"</button></div>";
  cp.innerHTML = h; cp.hidden = false;
  var L2 = cp.querySelector(".gt-list"); if(L2 && st0) L2.scrollTop = st0;
  var R2 = cp.querySelector(".gt-days"), on0 = R2 && R2.querySelector(".pd.on"); if(R2) R2.scrollLeft = sl0 > -1 ? sl0 : on0 ? Math.max(0, on0.offsetLeft - (R2.clientWidth - on0.offsetWidth)/2) : 0;
}
function gtTog(pid){ if(!GT) return; var p = P(pid); if(!p || gtState(p, GT.k).s==="here") return; if(GT.sel[pid]) delete GT.sel[pid]; else GT.sel[pid] = 1; gtRender(); }
function gtDay(k){ if(!GT || !dayByKey(k)) return; GT.k = k; GT.sel = gtDefault(GT.gid, k); gtRender(); }
// kürzeste Laufreihenfolge (nächster Nachbar) ab einem Startpunkt
function gtNN(ids, from){ var rest = ids.slice(), out = [], at = from && hasLoc(from) ? from : null;
  while(rest.length){ var bi = 0; if(at){ var bd = Infinity; rest.forEach(function(id, i){ var q = P(id); if(q && hasLoc(q)){ var d = dist(at, q); if(d < bd){ bd = d; bi = i; } } }); }
    var nx = rest.splice(bi, 1)[0]; out.push(nx); var q2 = P(nx); if(q2 && hasLoc(q2)) at = q2; }
  return out; }
function gtSave(){
  if(!GT) return; var gid = GT.gid, k = GT.k, D = dayByKey(k), t = T(), ort = grpIsOrt(gid); if(!D) return;
  var pick = grpPlaces(gid).filter(function(p){ return GT.sel[p.id] && gtState(p, k).s!=="here"; });
  if(!pick.length){ toast("Tippe die Orte an, die auf "+D.lbl+" sollen", false); return; }
  undoSnap = snapshot();
  var nw = [], mv = 0, again = 0;
  pick.forEach(function(p){ var st = gtState(p, k);
    if(st.s==="seen"){ // auf dieser Reise schon besucht: weiterer Besuch an diesem Tag
      var nid = uid("v"), c = {id:nid, of:p.id}; ["n","c","addr","la","lo","note","list","g","web","tel"].forEach(function(f){ if(p[f]!==undefined) c[f] = p[f]; });
      t.places[nid] = c; nw.push(nid); again++; return; }
    if(st.s==="other"){ var v = visitsOf(p.id).filter(function(x){ return x.k!==k && !t.done[x.id]; })[0]; if(!v) return;
      t.order[v.k] = ord(v.k).filter(function(x){ return x!==v.id; }); nw.push(v.id); mv++; return; }
    nw.push(p.id); });
  // Block: schon vorhandene Gruppenorte des Tages + neue, in Laufreihenfolge, an der Stelle des ersten vorhandenen (sonst wo neue Stopps hinkommen)
  var o = ord(k), old = ort ? o.filter(function(id){ var q = P(id); return q && !isHStop(id) && inGrp(dgRoot(id), gid); }) : [];
  var pos = old.length ? o.indexOf(old[0]) : insertIdx(k), rest = o.filter(function(id){ return old.indexOf(id) < 0; });
  pos = Math.min(pos - o.slice(0, pos).filter(function(id){ return old.indexOf(id) > -1; }).length, rest.length);
  var prev = pos > 0 ? P(rest[pos-1]) : hRimS(D), blk = gtNN(old.concat(nw), prev);
  if(!ort){ blk = nw; pos = insertIdx(k); rest = o.slice(); pos = Math.min(pos, rest.length); blk = gtNN(nw, pos > 0 ? P(rest[pos-1]) : hRimS(D)); }
  t.order[k] = rest.slice(0, pos).concat(blk, rest.slice(pos));
  if(ort && old.length + nw.length > 1){ t.dg = t.dg || {}; t.dg[k] = Object.assign({}, t.dg[k] || {}); t.dg[k][gid] = 1; }
  var nm = grpName(gid); GT = null; closeCatPop(); save();
  allD = ""; cur = k; sel = null; legSel = -1; tab = "day"; renderAll(); setTimeout(fitDay, 60);
  toast("„"+nm+"“: "+nw.length+(nw.length===1 ? " Ort" : " Orte")+" auf "+D.lbl+(mv ? " ("+mv+" verschoben)" : "")+(again ? " ("+again+" nochmal)" : ""), true);
}

/* ---------- Karte: Ortsgruppe beim Rauszoomen als Kapsel ---------- */
// marks: [{w, q}] sichtbare Wunsch-Punkte; gibt {svg, skip:{id:1}} zurück und füllt GCMK (Tipp-Flächen)
function grpCaps(marks){
  GCMK = []; var out = {svg:"", skip:{}}; if(!marks.length || !groups().length) return out;
  var by = {}; marks.forEach(function(m){ if(sel===m.w.id) return; gidsOf(m.w).forEach(function(g){ (by[g] = by[g] || []).push(m); }); });
  Object.keys(by).filter(function(g){ return by[g].length > 1 && grpIsOrt(g); }).sort(function(a, b){ return by[b].length - by[a].length; }).forEach(function(g){
    var ms = by[g].filter(function(m){ return !out.skip[m.w.id]; }); if(ms.length < 2) return;
    var x = 0, y = 0; ms.forEach(function(m){ x += m.q[0]; y += m.q[1]; }); x /= ms.length; y /= ms.length;
    if(!ms.every(function(m){ return Math.hypot(m.q[0]-x, m.q[1]-y) < 70; })) return; // nur wenn die Punkte ohnehin zusammenfallen
    if(!onScreen([x, y], 80)) { ms.forEach(function(m){ out.skip[m.w.id] = 1; }); return; }
    ms.forEach(function(m){ out.skip[m.w.id] = 1; });
    var lbl = grpName(g), w = Math.min(190, Math.round(lbl.length*7.2 + String(ms.length).length*8 + 34)), hh = 30, x0 = x - w/2, y0 = y - hh/2;
    out.svg += "<g class=\"gcap\"><rect x=\""+f1(x0)+"\" y=\""+f1(y0)+"\" width=\""+w+"\" height=\""+hh+"\" rx=\"15\"/>"+
      "<text x=\""+f1(x0 + 14)+"\" y=\""+f1(y + 4.5)+"\"><tspan class=\"gcap-n\">"+esc(lbl.length > 20 ? lbl.slice(0, 19)+"…" : lbl)+"</tspan><tspan class=\"gcap-c\"> · "+ms.length+"</tspan></text></g>";
    GCMK.push({x0:x0, y0:y0, x1:x0 + w, y1:y0 + hh, g:g, pts:ms.map(function(m){ return m.w; })});
  });
  return out;
}
function grpCapTap(x, y){
  var h = GCMK.filter(function(m){ return x >= m.x0 - 6 && x <= m.x1 + 6 && y >= m.y0 - 6 && y <= m.y1 + 6; })[0]; if(!h) return false;
  grpSel = h.g; tab = "wish"; sel = null; renderAll(); fitPoints(h.pts, 1.6); return true;
}

/* ---------- Gruppe im Chat teilen ---------- */
function chGrpFrom(gid){
  var t = T(), ps = grpPlaces(gid).filter(function(p){ return hasLoc(p) && !(t.privP||{})[p.id]; }); if(!ps.length) return null;
  var c = grpCenter(ps), ids = gtNN(ps.map(function(p){ return p.id; }), c).slice(0, 25);
  return {gn:grpName(gid), trip:t.name||"", st:ids.map(function(id){ var p = P(id); return {n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||""}; })};
}
function chGrpMenu(gid, btn){
  if(!acct.user){ toast("Melde dich an, um Gruppen zu teilen", false); return; }
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  if(!chGrpFrom(gid)){ toast("Die Gruppe hat noch keine Orte zum Teilen", false); return; }
  var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover("grp", btn, frPickHead("Gruppe im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"chgrpto\" data-uid=\""+esc(f.uid)+"\" data-g=\""+esc(gid)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(atn(chName(f.uid)))+"</span></button>"; }).join(""), "chdayshare");
}
function chGrpTo(u, gid){ closeJpMore(); var cid = chWith(u), o = chGrpFrom(gid); if(!cid || !o) return;
  openChPage(cid, function(){ chDraft = o; renderChDraft(); setTimeout(function(){ var i = $("chIn"); if(i) i.focus(); }, 80); }); }
function chGrpCard(d, key, draft){
  var n = d.st.length, show = draft ? d.st.slice(0, 3) : d.st;
  return "<div class=\"ch-pl ch-dy ch-gr\"><div class=\"ch-plb\"><div class=\"ch-pln\"><span class=\"ch-dyb ch-grb\">"+GRPICO+"</span><b>"+esc(d.gn)+"</b></div>"+
    "<small>"+esc([d.trip, n+(n===1 ? " Ort" : " Orte")].filter(Boolean).join(" · "))+"</small>"+
    "<ol class=\"ch-dyl\">"+show.map(function(s, i){ return "<li><button type=\"button\" class=\"ch-dys\""+(draft ? " tabindex=\"-1\"" : " data-act=\"chdystop\" data-k=\""+key+"\" data-i=\""+i+"\"")+"><span class=\"cic\" style=\"--cc:"+catCol(s.c)+"\">"+icon(s.c)+"</span><span class=\"ch-dyn\">"+esc(s.n)+"</span></button></li>"; }).join("")+(draft && n > 3 ? "<li class=\"ch-dym\">+ "+(n-3)+" weitere</li>" : "")+"</ol>"+
    (draft || isRO() || noTrip() ? "" : "<div class=\"ch-pla\"><button type=\"button\" class=\"btn s\" data-act=\"chgrptake\" data-k=\""+key+"\">"+GRPICO+" Gruppe übernehmen</button></div>")+
    "</div></div>";
}
// Übernehmen: vorhandene Orte der aktuellen Reise bekommen die Gruppe, fehlende kommen in die Wunschliste
function chGrpTake(key){
  var d = CHDY[key]; if(!d || !d.gn || !chIsDay(d) || isRO() || noTrip()) return;
  var t = T(), m = chMsgById(key), by = m && m.from, nm = by ? chName(by) : "Freund", gn = String(d.gn).slice(0, 40), nn = 0, ex = 0;
  undoSnap = snapshot(); t.groups = t.groups || {};
  var g0 = groups().filter(function(g){ return g.n.toLowerCase()===gn.toLowerCase(); })[0], gid = g0 ? g0.id : uid("g"); if(!g0) t.groups[gid] = {n:gn};
  d.st.forEach(function(s){ var id = chMatchCur(s);
    if(id) ex++; else { id = uid("w"); nn++; t.places[id] = {id:id, n:s.n, c:CATNAME[s.c] ? s.c : "sight", la:s.la, lo:s.lo, addr:s.addr||"", note:"Aus der Gruppe von @"+nm+" im Chat", list:(t.lists && t.lists[0] || {}).id || null, rec:{by:by||"", name:nm}}; }
    dgSetIn(t.places[id], gid, true); });
  save(); dirty(); renderSheet(); scheduleOverlay(); renderChMsgs(false);
  toast("„"+gn+"“ übernommen: "+nn+(nn===1 ? " neuer Ort" : " neue Orte")+(ex ? ", "+ex+" schon vorhanden" : ""), true);
}
