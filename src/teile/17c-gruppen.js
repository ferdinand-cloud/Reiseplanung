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
// Punkte für das Zusammenfassen: sichtbare Wünsche (marks aus drawOverlay) + Stopps der gezeigten Tage (ohne Hotel, ohne gewählten Ort)
function clItems(marks){
  var out = [];
  marks.forEach(function(m){ if(sel!==m.w.id && hasLoc(m.w)) out.push({id:m.w.id, p:m.w, q:m.q, b:"w"}); });
  mapDays().forEach(function(dk){ var n = 0, col = dayColor(dk); ord(dk).forEach(function(id){ var p = P(id); if(p && p.k==="hotel") return; n++;
    if(!p || !hasLoc(p) || mapHid(id) || sel===id) return; out.push({id:id, p:p, q:pt(p), b:"s|"+dk, n:n, col:T().done[id] ? "#7d8a96" : col}); }); });
  return out;
}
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

/* ---------- Zusammenfassen beim Rauszoomen + Gruppen vorschlagen (Ferdinand 08.12.2026) ----------
   Gilt für ALLE Orte der Reise auf der Karte: Wünsche, Stopps (auch Fotospots). Reihenfolge:
   1. Ortsgruppe → Kapsel „Name · n“   2. Vorschlag für eine neue Ortsgruppe → gestrichelte Kapsel „Name? · n“
   3. sonst nahe Punkte → Kreis mit Zahl (Wünsche weiß „5“, Stopps in Tagesfarbe „2–4“; Route bleibt).
   Tipp: Kapsel filtert bzw. öffnet den Vorschlag; Kreis zoomt hinein, liegen die Orte fast aufeinander → Liste von unten. */
var CLSKIP = {}, CLMK = [], GSUGC = null, CLL = null, CLPN = 0;
// Bild für zusammengefasste Punkte (Ferdinand 08.12.: Foto statt grauer Kreis): erstes Foto der Orte, sonst Symbol der häufigsten Kategorie
function clThumb(ids){ for(var i = 0; i < ids.length; i++){ var t = firstThumb(ids[i]) || firstThumb(rootOf(ids[i])); if(t) return t; } return null; }
function clCat(ps){ var c = {}, b = ""; ps.forEach(function(p){ var k = CATNAME[p.c] ? p.c : "sight"; c[k] = (c[k]||0) + 1; if(!b || c[k] > c[b]) b = k; }); return b || "sight"; }
function clPic(x, y, r, ring, ids, ps, th){
  if(th===undefined) th = clThumb(ids); var id = "clp"+(++CLPN), s = "<circle class=\"clu-bg\" cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+f1(r + 2.5)+"\" style=\"fill:"+ring+"\"/>";
  if(th) return s+"<clipPath id=\""+id+"\"><circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+f1(r - .5)+"\"/></clipPath><circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+f1(r + .3)+"\" fill=\"#fff\"/>"+
    "<image href=\""+esc(th)+"\" x=\""+f1(x - r)+"\" y=\""+f1(y - r)+"\" width=\""+f1(2*r)+"\" height=\""+f1(2*r)+"\" preserveAspectRatio=\"xMidYMid slice\" clip-path=\"url(#"+id+")\"/>";
  var c = clCat(ps), sz = r*1.1;
  return s+"<circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+f1(r)+"\" fill=\"#fff\"/>"+icon(c).replace("<svg", "<svg x=\""+f1(x - sz/2)+"\" y=\""+f1(y - sz/2)+"\" width=\""+f1(sz)+"\" height=\""+f1(sz)+"\" style=\"color:"+catCol(c)+"\"");
}
/* Fotostapel (Ferdinand 08.12., Entwurf B): so viele Fotos aufgefächert, wie Orte dahinterstehen (2–5), Größe wächst mit Zahl der Orte und Fotos.
   Fehlt ein Foto, steht das Kategorie-Symbol des Orts im Kreis. Gibt {svg, x0, x1, y0, y1, r} zurück. */
function clStack(x, y, ids, ps, ring, big){
  var ph = 0, ths = [], seen = {};
  ids.forEach(function(id, i){ var a = ((T().photos||{})[id] || []).concat(id!==rootOf(id) ? ((T().photos||{})[rootOf(id)] || []) : []); ph += a.length;
    var t = firstThumb(id) || firstThumb(rootOf(id)); ths.push({t:t && !seen[t] ? t : null, p:ps[i]}); if(t) seen[t] = 1; });
  ths.sort(function(a, b){ return (b.t ? 1 : 0) - (a.t ? 1 : 0); }); // Fotos nach vorn
  var k = Math.min(5, ids.length), r = Math.min(big ? 32 : 28, (big ? 19 : 16) + 3.4*Math.log2(ids.length + ph/2)), dx = r*.6, w = 2*r + (k - 1)*dx, x0 = x - w/2, svg = "";
  for(var i = k - 1; i >= 0; i--){ var rr = r*(1 - .07*i), cx = x0 + r + i*dx, cy = y + (i%2 ? -3 : 1)*(i ? 1 : 0);
    svg += clPic(cx, cy, rr, ring, [], [ths[i].p], ths[i].t); }
  return {svg:svg, x0:x0 - 3, x1:x0 + w + 3, y0:y - r - 4, y1:y + r + 4, r:r};
}
// it: {id, p (Ort mit Lage), q (Bildschirm), b ("w" oder "s|Tag"), n (Stopp-Nr.), col}
function clPlan(items){
  CLSKIP = {}; CLMK = []; GCMK = []; CLPN = 0; var svg = "";
  var free = function(it){ return !CLSKIP[it.id]; }, grpOf = function(it){ return gidsOf(dgRoot(it.id)); };
  var cap = function(ms, lbl, extra, dashed){ var x = 0, y = 0; ms.forEach(function(m){ x += m.q[0]; y += m.q[1]; }); x /= ms.length; y /= ms.length;
    if(!ms.every(function(m){ return Math.hypot(m.q[0]-x, m.q[1]-y) < 70; })) return null;
    ms.forEach(function(m){ CLSKIP[m.id] = 1; }); if(!onScreen([x, y], 80)) return null;
    var t = lbl.length > 22 ? lbl.slice(0, 21)+"…" : lbl, st = clStack(x, y, ms.map(function(m){ return m.id; }), ms.map(function(m){ return m.p; }), "#fff", true), n = String(ms.length), bw = Math.max(22, 10 + n.length*7.4);
    svg += "<g class=\"gcap"+(dashed ? " gsug" : "")+"\">"+(dashed ? "<rect class=\"gsug-r\" x=\""+f1(st.x0 - 7)+"\" y=\""+f1(st.y0 - 5)+"\" width=\""+f1(st.x1 - st.x0 + 14)+"\" height=\""+f1(st.y1 - st.y0 + 10)+"\" rx=\""+f1((st.y1 - st.y0 + 10)/2)+"\"/>" : "")+st.svg+
      "<rect class=\"clu-b\" x=\""+f1(st.x1 - bw/2 - 2)+"\" y=\""+f1(st.y0 - 2)+"\" width=\""+f1(bw)+"\" height=\"22\" rx=\"11\"/><text class=\"clu-bt\" x=\""+f1(st.x1 - 2)+"\" y=\""+f1(st.y0 + 13.4)+"\" text-anchor=\"middle\">"+n+"</text>"+
      "<text class=\"gcap-l\" x=\""+f1(x)+"\" y=\""+f1(st.y1 + 18)+"\" text-anchor=\"middle\">"+esc(t)+(dashed ? "?" : "")+"</text></g>";
    var x0 = Math.min(st.x0, x - t.length*4), w = Math.max(st.x1, x + t.length*4) - x0, y0 = st.y0, hh = st.y1 + 24 - st.y0;
    var o = {x0:x0, y0:y0, x1:x0 + w, y1:y0 + hh, pts:ms.map(function(m){ return m.p; })}; Object.keys(extra).forEach(function(k){ o[k] = extra[k]; }); GCMK.push(o); return o; };
  // 1. Ortsgruppen (größte zuerst)
  var by = {}; items.forEach(function(it){ grpOf(it).forEach(function(g){ (by[g] = by[g] || []).push(it); }); });
  Object.keys(by).filter(function(g){ return by[g].length > 1 && grpIsOrt(g); }).sort(function(a, b){ return by[b].length - by[a].length; }).forEach(function(g){
    var ms = by[g].filter(free); if(ms.length > 1) cap(ms, grpName(g), {g:g}, false); });
  // 2. Vorschläge für neue Ortsgruppen
  if(!isRO()) grpSugs().filter(function(s){ return s.k==="o"; }).forEach(function(s){
    var ms = items.filter(function(it){ return free(it) && s.ids.indexOf(rootOf(it.id)) > -1; }); if(ms.length > 1) cap(ms, s.n, {sug:s.key}, true); });
  // 3. nahe Punkte je Art (Wünsche / Stopps eines Tages)
  items.forEach(function(a){ if(!free(a)) return;
    var ms = items.filter(function(b){ return free(b) && b.b===a.b && Math.hypot(b.q[0]-a.q[0], b.q[1]-a.q[1]) < 30; }); if(ms.length < 2) return;
    var x = 0, y = 0; ms.forEach(function(m){ x += m.q[0]; y += m.q[1]; CLSKIP[m.id] = 1; }); x /= ms.length; y /= ms.length;
    if(!onScreen([x, y], 40)) return;
    var st = a.b!=="w", ns = st ? ms.map(function(m){ return m.n; }).sort(function(u, v){ return u - v; }) : [], lbl = st ? (ns[0]===ns[ns.length-1] ? String(ns[0]) : ns[0]+"–"+ns[ns.length-1]) : String(ms.length);
    var ids0 = ms.map(function(m){ return m.id; }), ps0 = ms.map(function(m){ return m.p; }), ring = st ? a.col : "#fff", sk = clStack(x, y, ids0, ps0, ring, false), r = (sk.x1 - sk.x0)/2;
    // nicht über eine Gruppe legen: über bzw. unter sie ausweichen
    GCMK.forEach(function(k){ if(sk.x1 > k.x0 - 4 && sk.x0 < k.x1 + 4 && sk.y1 > k.y0 - 4 && sk.y0 < k.y1 + 4){ y = y <= (k.y0 + k.y1)/2 ? k.y0 - sk.r - 6 : k.y1 + sk.r + 6; sk = clStack(x, y, ids0, ps0, ring, false); } });
    var bw = Math.max(22, 10 + lbl.length*7.4), bx = sk.x1 - 2, by = sk.y0 + 9;
    svg += "<g class=\"clu"+(st ? " clu-s" : "")+"\">"+sk.svg+
      "<rect class=\"clu-b\" x=\""+f1(bx - bw/2)+"\" y=\""+f1(by - 11)+"\" width=\""+f1(bw)+"\" height=\"22\" rx=\"11\""+(st ? " style=\"fill:"+a.col+"\"" : "")+"/><text class=\"clu-bt\" x=\""+f1(bx)+"\" y=\""+f1(by + 4.4)+"\" text-anchor=\"middle\">"+esc(lbl)+"</text></g>";
    CLMK.push({x:x, y:y, r:r, ids:ms.map(function(m){ return m.id; }), pts:ms.map(function(m){ return m.p; })});
  });
  return svg;
}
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
function grpCapTap(x, y){
  var h = GCMK.filter(function(m){ return x >= m.x0 - 6 && x <= m.x1 + 6 && y >= m.y0 - 6 && y <= m.y1 + 6; })[0]; if(!h) return false;
  if(h.sug){ gsOpen(h.sug); return true; }
  grpSel = h.g; tab = "wish"; sel = null; renderAll(); fitPoints(h.pts, 1.6); return true;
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
