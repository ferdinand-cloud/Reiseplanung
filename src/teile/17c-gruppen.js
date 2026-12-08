/* ---------- Gruppen ausbauen (Ferdinand 08.12.2026) ----------
   Ortsgruppe (Orte liegen beieinander, z. B. „Little Italy“) oder Themengruppe (verstreut, z. B. „Strände“ auf dem Roadtrip).
   Art: automatisch nach Lage (alle Orte höchstens GRPNAH m vom Mittelpunkt), umstellbar über t.groups[gid].k = "o" | "t".
   - Ganze Gruppe auf einen Tag legen: Bereich von unten mit Tag-Auswahl und Häkchen-Liste (gtOpen). Noch nicht eingeplante Orte
     sind angehakt (Themengruppe: nur die nah am Tag), an anderem Tag eingeplante und auf dieser Reise schon besuchte nicht.
     Die Orte kommen in kurzer Laufreihenfolge auf den Tag; Ortsgruppe zusätzlich als Überschrift im Tagesplan (T().dg).
   - Fortschritt je Gruppe: „4 von 6 eingeplant · 2 besucht“.
   - Karte: beim Rauszoomen gehen die Orte in den Sammelkreisen auf (clPlan, Entwurf B); Gruppen filtert man im Reiter „Gemerkt“.
   - Teilen im Chat: msg.day mit gn (Gruppenname) statt dn; „Gruppe übernehmen“ legt Orte samt Gruppe in der Wunschliste an. */
var GRPNAH = 2000, GT = null, GRPNEWK = "o";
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

/* ---------- Zusammenfassen beim Rauszoomen: Sammelkreise wie Apple Karten (Ferdinand 08.12.2026, Entwurf B) ----------
   Vorher: Fotostapel, Gruppen-Kapseln und gestrichelte Vorschläge lagen übereinander (Fehlerprotokoll 08.12.). Jetzt EINE Bündelung
   für alles auf der Karte (Stopps aller gezeigten Tage, Gemerktes, Platzhalter-Alternativen, Hotels, Foto-Punkte):
   was sich berühren würde, wird ein Kreis mit Anzahl – so lange, bis sich nichts mehr berührt.
   - Ring = Anteile: Stopps in ihrer Tagesfarbe, alles andere grau. Hat ein Ort im Kreis ein eigenes Foto, steht es in der Mitte
     und die Anzahl als kleines graues Abzeichen oben rechts; sonst steht die Anzahl in der Mitte. Kein Schwarz, keine leeren Kreise.
   - Stufen nach Kartenmaßstab (clStage): 3 nah (V.m < 3,6 m/px) = alles einzeln · 2 Stadtteile = Stopps des gewählten Tages, Hotel,
     Alternativen und der gewählte Ort bleiben einzeln (pin), Sammelkreise weichen ihnen aus · 1 Stadt (ab CLZ1 m/px) = alles gebündelt,
     einzelne Alternativen sind aus.
   - Gezeichnet als Kartenbild auf der Grafikkarte (mkiClu, Ebene mk), nicht als SVG; beim Verschieben wird nichts neu gerechnet (v862).
   - Gruppen-Vorschläge („Name?“) stehen nicht mehr auf der Karte, nur noch im Gruppen-Menü (gsMenuRows).
   Tipp: Kreis zoomt hinein; liegen die Orte fast aufeinander → Liste von unten. */
var CLSKIP = {}, CLMK = [], GSUGC = null, CLL = null, CLZ1 = 14.5, CLC = null, CLIM = {};
function clStage(){ return V.m < 3.6 ? 3 : V.m < CLZ1 ? 2 : 1; }
function clThumb(ids){ for(var i = 0; i < ids.length; i++){ var t = firstThumb(ids[i]) || firstThumb(rootOf(ids[i])); if(t) return t; } return null; }
function clRad(n, ph){ return Math.round(Math.min(30, Math.max(ph ? 18 : 0, 13.5 + 2.6*Math.log2(n)))); }
// Punkte für das Bündeln: {id, p (Ort), col (Ringfarbe), g (grau = kein Stopp), r (Radius einzeln gezeichnet), th (hat Foto), pin (bleibt einzeln), alt}
// Ohne Bildschirmlage – die rechnet clPlan nur, wenn wirklich neu gebündelt wird (nicht bei jedem Bild beim Verschieben).
function clItems(marks, alts, pho, st){
  var out = [], seen = {}, G = isDark() ? "#6E6E76" : "#B9BBC2", selDay = st===2 && !allOn() && dayByKey(cur) ? cur : "";
  var add = function(o){ if(seen[o.id] || !hasLoc(o.p)) return; seen[o.id] = 1; if(sel===o.id){ o.pin = true; o.r = Math.max(o.r, 20); } o.th = !!(firstThumb(o.id) || firstThumb(rootOf(o.id))); out.push(o); };
  mapDays().forEach(function(dk){ var n = 0, col = dayColor(dk); ord(dk).forEach(function(id){ var p = P(id); if(p && p.k==="hotel") return; n++;
    if(!p || mapHid(id)) return; add({id:id, p:p, n:n, col:T().done[id] ? G : col, g:T().done[id] ? 1 : 0, r:firstThumb(id) ? 18 : 15.5, pin:dk===selDay}); }); });
  (alts||[]).forEach(function(w){ add({id:w.id, p:w, col:G, g:1, r:14, pin:st===2, alt:1}); });
  marks.forEach(function(m){ add({id:m.w.id, p:m.w, col:G, g:1, r:m.strong || firstThumb(m.w.id) ? 14.5 : 7}); });
  if(!zsOn()) T().hotels.forEach(function(h){ add({id:h.id, p:h, col:G, g:1, r:13.5, pin:st===2}); });
  (pho||[]).forEach(function(x){ add({id:x.id, p:x.p, col:x.dk ? dayColor(x.dk) : G, g:x.dk ? 0 : 1, r:13}); });
  return out;
}
// Anteile eines Sammelkreises: [{c:Farbe, g:grau, n:Anzahl}], Tage zuerst
function clParts(ms){ var parts = [], by = {}; ms.forEach(function(m){ if(by[m.col]==null){ by[m.col] = parts.length; parts.push({c:m.col, g:m.g, n:0}); } parts[by[m.col]].n++; });
  return parts.sort(function(a, b){ return a.g - b.g; }); }
/* Sammelkreis als Kartenbild auf der Grafikkarte (wie alle Punkte seit v455): weißer Kreis, Ring in Anteilen, Anzahl bzw. Foto in der Mitte.
   Vorher als SVG mit Schatten-Filter und eingebettetem Foto bei JEDEM Bild neu aufgebaut → Karte hing auf dem iPhone (Fehlerprotokoll 08.12.). */
function mkiClu(parts, n, r, th){
  var dk = isDark(), tid = ""; if(th){ tid = MKPH.get(th); if(!tid){ tid = "f"+(++MKPHN); MKPH.set(th, tid); } }
  var name = "cl|"+(dk ? "d" : "h")+"|"+r+"|"+parts.map(function(p){ return mkCol(p.c)+":"+p.n; }).join(",")+"|"+tid, sz = 2*(r + 12);
  CLIM[name] = 2;
  if(MKIM[name]) return name;
  var draw = function(img){ return function(g, x, y){
    mkS(g, x, y, r + 1.5); mkC(g, x, y, r + 1.5, dk ? "#2C2C2E" : "#fff");
    var rr = r - 2.4, a0 = -Math.PI/2; g.lineWidth = 3.6; g.lineCap = "round";
    parts.forEach(function(p){ var a1 = a0 + 2*Math.PI*p.n/n, gp = parts.length > 1 ? Math.min(.09, (a1 - a0)/4) : 0;
      g.beginPath(); g.arc(x, y, rr, a0 + gp, a1 - gp); g.strokeStyle = mkCol(p.c); g.stroke(); a0 = a1; });
    if(!th){ mkT(g, x, y + r*.26, String(n), Math.max(11.5, r*.72), dk ? "#F2F2F7" : "#1C1C1E", 600); return; }
    var ri = r - 5.6; g.save(); g.beginPath(); g.arc(x, y, ri, 0, 2*Math.PI); g.clip();
    if(img && img.naturalWidth){ var s = Math.max(2*ri/img.naturalWidth, 2*ri/img.naturalHeight), w = img.naturalWidth*s, hh = img.naturalHeight*s; g.drawImage(img, x - w/2, y - hh/2, w, hh); }
    else { g.fillStyle = dk ? "#48484A" : "#d9dee3"; g.fill(); }
    g.restore();
    var t = String(n), bw = Math.max(19, 9 + t.length*7), bx = x + r*.74, by = y - r*.74;
    g.beginPath(); g.roundRect(bx - bw/2, by - 9.5, bw, 19, 9.5); g.fillStyle = dk ? "#3A3A3C" : "#fff"; g.fill(); g.lineWidth = .8; g.strokeStyle = "rgba(60,60,67,.2)"; g.stroke();
    mkT(g, bx, by + 4, t, 11, dk ? "#D1D1D6" : "#5C5E66", 600); }; };
  mkImg(name, sz, sz, draw(null));
  if(th){ var im = new Image(); im.decoding = "async"; im.onload = function(){ if(!MKIM[name]) return; delete MKIM[name]; mkImg(name, sz, sz, draw(im)); map.triggerRepaint(); }; im.src = th; }
  return name;
}
// Kartenbilder alter Sammelkreise wieder freigeben (beim Zoomen entstehen laufend neue Zusammensetzungen)
function clImTrim(){ var ks = Object.keys(CLIM); if(ks.length < 80){ ks.forEach(function(k){ if(CLIM[k] > 1) CLIM[k] = 1; }); return; }
  ks.forEach(function(k){ if(CLIM[k] > 1){ CLIM[k] = 1; return; } delete CLIM[k]; delete MKIM[k]; try { if(map.hasImage(k)) map.removeImage(k); } catch(e){} }); }
/* Bündeln. Das Ergebnis hängt nur von Maßstab, Drehung und den Punkten ab, nicht vom Ausschnitt → beim Verschieben wird es wiederverwendet (CLC),
   neu gerechnet wird nur beim Zoomen/Drehen oder wenn sich Punkte ändern. */
function clPlan(items, st){
  var key = map.getZoom().toFixed(3)+"|"+(map.getBearing ? map.getBearing().toFixed(1) : 0)+"|"+st+"|"+(isDark() ? 1 : 0)+"|"+items.map(function(o){ return o.id+(o.pin ? "!" : "")+(o.th ? "f" : "")+o.r+o.col+(+o.p.la).toFixed(5)+(+o.p.lo).toFixed(5); }).join(";");
  if(!CLC || CLC.key!==key){
    var skip = {}, out = [];
    var cl = items.map(function(it){ var q = pt(it.p); return {x:q[0], y:q[1], ms:[it], pin:it.pin, r:it.r, ph:it.th}; });
    var rad = function(c){ return c.ms.length > 1 ? clRad(c.ms.length, c.ph) : c.r; };
    // zusammenfassen, bis sich nichts mehr berührt (feste Punkte ausgenommen)
    for(var ch = true, pass = 0; ch && pass < 16; pass++){ ch = false;
      for(var i = 0; i < cl.length; i++){ var a = cl[i]; if(!a || a.pin) continue; var ra = rad(a);
        for(var j = 0; j < cl.length; j++){ var b = cl[j]; if(!b || b===a || b.pin) continue;
          var dx = a.x - b.x, dy = a.y - b.y, lim = ra + rad(b) + 4; if(dx > lim || dx < -lim || dy > lim || dy < -lim || dx*dx + dy*dy >= lim*lim) continue;
          var na = a.ms.length, nb = b.ms.length;
          a.x = (a.x*na + b.x*nb)/(na + nb); a.y = (a.y*na + b.y*nb)/(na + nb); a.ms = a.ms.concat(b.ms); a.ph = a.ph || b.ph; cl[j] = null; ch = true; ra = rad(a); } } }
    cl = cl.filter(Boolean);
    // Sammelkreise weichen den festen Punkten aus (gewählter Tag, Hotel, gewählter Ort)
    var pins = cl.filter(function(c){ return c.pin; });
    cl.forEach(function(c){ if(c.pin || c.ms.length < 2) return; var r = rad(c);
      pins.forEach(function(p){ var d = Math.hypot(c.x - p.x, c.y - p.y), need = r + p.r + 3; if(d >= need) return;
        var ux = d > .5 ? (c.x - p.x)/d : 0, uy = d > .5 ? (c.y - p.y)/d : -1; c.x = p.x + ux*need; c.y = p.y + uy*need; }); });
    cl.forEach(function(c){
      if(c.ms.length < 2){ var m = c.ms[0]; if(m.alt && st===1 && !m.pin) skip[m.id] = 1; return; } // Stadt-Stufe: einzelne Alternativen aus
      c.ms.forEach(function(m){ skip[m.id] = 1; });
      var ll = map.unproject([c.x, c.y]), ids = c.ms.map(function(m){ return m.id; });
      out.push({la:ll.lat, lo:ll.lng, r:rad(c), n:c.ms.length, parts:clParts(c.ms), th:clThumb(c.ms.filter(function(m){ return m.th; }).map(function(m){ return m.id; })), ids:ids, pts:c.ms.map(function(m){ return m.p; })});
    });
    CLC = {key:key, skip:skip, cl:out};
  }
  CLSKIP = CLC.skip; CLMK = [];
  CLC.cl.forEach(function(c){ c.img = mkiClu(c.parts, c.n, c.r, c.th); mkPt(c, c.img, 9);
    var q = pt(c); c.x = q[0]; c.y = q[1]; if(onScreen(q, c.r + 8)) CLMK.push(c); });
  clImTrim();
  return "";
}
// liegt die Stelle auf einem Sammelkreis? (SVG-Zeichen wie Linien-Plaketten und Ein-/Ausstiegspunkte liegen über der Grafikkarte und würden ihn verdecken)
function clHit(x, y, pad){ return CLMK.some(function(m){ return Math.hypot(m.x - x, m.y - y) < m.r + (pad||0); }); }
function clTap(x, y){
  var h = CLMK.filter(function(m){ return Math.hypot(m.x - x, m.y - y) < m.r + 6; })[0]; if(!h) return false;
  var c = grpCenter(h.pts), far = c && h.pts.some(function(p){ return dist(c, p) > 25; });
  if(far){ fitPoints(h.pts, 1.2); return true; }
  clList(h.ids); return true;
}
// Orte fast am selben Punkt (z. B. gleiches Gebäude): Liste von unten, Tipp öffnet den Ort
function clList(ids){
  var h = "<div class=\"pop-card cl-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Orte an dieser Stelle\"><div class=\"pop-head\"><h4>"+ids.length+" Orte an dieser Stelle</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list glist gt-list\">"+
    ids.map(function(id){ var p = P(id), dk = dayOf(id), D = dk && dayByKey(dk); return p ? "<button type=\"button\" data-act=\"clpick\" data-pid=\""+id+"\"><span class=\"cic\">"+icon(p.c)+"</span><span class=\"gt-t\"><span>"+esc(p.n)+"</span><small>"+(D ? "Stopp "+stopNo(id, dk)+" · "+esc(D.lbl) : "Gemerkt")+"</small></span></button>" : ""; }).join("")+"</div></div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
/* Vorschläge: Ortsgruppe = mind. 3 Orte ohne Gruppe innerhalb von 300 m (Name aus dem Viertel), Themengruppe = mind. 4 Orte
   gleicher Kategorie ohne Gruppe, weit verstreut (> 5 km). „Nein“ merkt sich der Vorschlag in t.gsugNo[key]. */
function grpSugs(){
  var t = T(); if(!t || !t.places) return [];
  var pool = Object.keys(t.places).map(function(k){ return t.places[k]; }).filter(function(p){ return p && !p.of && p.k!=="hotel" && p.c!=="hotel" && p.k!=="slot" && hasLoc(p) && !gidsOf(p).length; });
  var sig = S.cur+"|"+pool.map(function(p){ return p.id+(+p.la).toFixed(4)+(+p.lo).toFixed(4); }).join(",")+"|"+Object.keys(t.groups||{}).join()+"|"+Object.keys(t.gsugNo||{}).join();
  if(GSUGC && GSUGC.sig===sig) return GSUGC.out;
  var out = [], used = {}, no = t.gsugNo || {}, names = groups().map(function(g){ return g.n.toLowerCase(); });
  pool.forEach(function(p){ if(used[p.id]) return;
    var ms = pool.filter(function(q){ return !used[q.id] && dist(p, q) <= 300; }); if(ms.length < 3) return;
    var c = grpCenter(ms); ms = pool.filter(function(q){ return !used[q.id] && dist(c, q) <= 300; }); if(ms.length < 3) return;
    var cnt = {}, best = ""; ms.forEach(function(q){ var nb = nbOf(q); if(nb){ cnt[nb] = (cnt[nb]||0) + 1; if(!best || cnt[nb] > cnt[best]) best = nb; } });
    var n = best || "Bei „"+p.n.slice(0, 24)+"“", key = "o:"+n;
    ms.forEach(function(q){ used[q.id] = 1; });
    if(!no[key] && names.indexOf(n.toLowerCase()) < 0) out.push({k:"o", key:key, n:n, ids:ms.map(function(q){ return q.id; })});
  });
  var byC = {}; pool.forEach(function(p){ (byC[p.c] = byC[p.c] || []).push(p); });
  Object.keys(byC).forEach(function(c){ var ms = byC[c], ce = grpCenter(ms); if(ms.length < 4 || !CATNAME[c] || !ms.some(function(q){ return dist(ce, q) > 5000; })) return;
    var n = CATNAME[c], key = "t:"+c; if(!no[key] && names.indexOf(n.toLowerCase()) < 0) out.push({k:"t", key:key, n:n, ids:ms.map(function(q){ return q.id; })}); });
  GSUGC = {sig:sig, out:out}; return out;
}
var GS = null;
function gsOpen(key){
  var s = grpSugs().filter(function(x){ return x.key===key; })[0]; if(!s || isRO()) return;
  GS = {key:key, k:s.k, n:s.n, sel:{}}; s.ids.forEach(function(id){ GS.sel[id] = 1; }); GS.ids = s.ids.slice(); gsRender();
}
function gsRender(){
  if(!GS) return; var inp = $("gsName"); if(inp) GS.n = inp.value;
  var ns = GS.ids.filter(function(id){ return GS.sel[id]; }).length;
  var h = "<div class=\"pop-card gs-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppen-Vorschlag\"><div class=\"pop-head\"><h4>Vorschlag: neue Gruppe</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<form class=\"gnew\" id=\"gsForm\"><input type=\"text\" id=\"gsName\" maxlength=\"40\" value=\""+esc(GS.n)+"\" autocomplete=\"off\" aria-label=\"Name der Gruppe\">"+grpKindSeg("gskind", GS.k, "")+"</form>"+
    "<p class=\"note gt-hint\">"+(GS.k==="o" ? "Diese Orte liegen nah beieinander." : "Diese Orte haben dieselbe Kategorie.")+" Abgewählte Orte bleiben ohne Gruppe.</p>"+
    "<div class=\"pop-list glist gt-list\">"+GS.ids.map(function(id){ var p = P(id); return p ? "<button type=\"button\" data-act=\"gstog\" data-pid=\""+id+"\" aria-pressed=\""+!!GS.sel[id]+"\"><span class=\"cic\">"+icon(p.c)+"</span><span class=\"gt-t\"><span>"+esc(p.n)+"</span><small>"+(dayOf(id) ? "Stopp · "+esc(dayByKey(dayOf(id)).lbl) : "Gemerkt")+"</small></span></button>" : ""; }).join("")+"</div>"+
    "<button type=\"button\" class=\"btn gt-ok\" data-act=\"gssave\""+(ns > 1 ? "" : " aria-disabled=\"true\"")+">Als Gruppe übernehmen · "+ns+" Orte</button>"+
    "<button type=\"button\" class=\"btn g gs-no\" data-act=\"gsno\">Nein, nicht mehr vorschlagen</button></div>";
  catKeep(h);
}
function gsSave(){
  if(!GS) return; var inp = $("gsName"), nm = ((inp && inp.value) || GS.n || "").trim().slice(0, 40), ids = GS.ids.filter(function(id){ return GS.sel[id] && P(id); });
  if(ids.length < 2){ toast("Wähle mindestens zwei Orte", false); return; } if(!nm){ toast("Gib der Gruppe einen Namen", false); return; }
  var t = T(); undoSnap = snapshot(); t.groups = t.groups || {};
  var ex = groups().filter(function(g){ return g.n.toLowerCase()===nm.toLowerCase(); })[0], gid = ex ? ex.id : uid("g"); if(!ex) t.groups[gid] = {n:nm, k:GS.k};
  ids.forEach(function(id){ dgSetIn(t.places[id] || P(id), gid, true); });
  GS = null; GSUGC = null; closeCatPop(); save(); renderAll(); toast("Gruppe „"+nm+"“ mit "+ids.length+" Orten angelegt", true);
}
function gsNo(){ if(!GS) return; var t = T(); t.gsugNo = Object.assign({}, t.gsugNo || {}); t.gsugNo[GS.key] = 1; GS = null; GSUGC = null; closeCatPop(); save(); scheduleOverlay(); renderSheet(); toast("Vorschlag ausgeblendet", false); }
function gsMenuRows(){ if(isRO()) return ""; var a = grpSugs(); if(!a.length) return "";
  return "<p class=\"gs-h\">Vorschläge</p>"+a.map(function(s){ return "<button type=\"button\" class=\"gs-r\" data-act=\"gsugopen\" data-s=\""+esc(s.key)+"\"><span class=\"gtx\"><span>"+esc(s.n)+"?</span><em class=\"gpr\">"+(s.k==="o" ? "Ort" : "Thema")+" · "+s.ids.length+" Orte ohne Gruppe</em></span><small>"+ic("add", "ii")+"</small></button>"; }).join(""); }

/* Neuer Spot (Fotospot) im Gebiet einer Ortsgruppe: kurz nachfragen (Ferdinand 08.12.) */
function grpNearOf(p){ if(!p || !hasLoc(p) || gidsOf(p).length) return "";
  var best = "", bd = Infinity; groups().forEach(function(g){ if(!grpIsOrt(g.id)) return; var ps = grpPlaces(g.id).filter(function(q){ return hasLoc(q) && q.id!==p.id; }); if(!ps.length) return;
    var c = grpCenter(ps), r = Math.max(150, Math.min(GRPNAH, Math.max.apply(null, ps.map(function(q){ return dist(c, q); })) + 120)), d = dist(c, p); if(d <= r && d < bd){ bd = d; best = g.id; } });
  return best; }
function grpAskNear(pid){
  var p = P(pid), gid = grpNearOf(p); if(!gid || isRO()) return false;
  var el = $("toast"); el.innerHTML = "<span>"+esc(p.n)+" zu „"+esc(grpName(gid))+"“ hinzufügen?</span><button type=\"button\" data-act=\"grpaskyes\" data-g=\""+gid+"\" data-pid=\""+pid+"\">Ja</button>";
  el.hidden = false; clearTimeout(toastTimer); toastTimer = setTimeout(function(){ el.hidden = true; }, 7000); return true;
}
