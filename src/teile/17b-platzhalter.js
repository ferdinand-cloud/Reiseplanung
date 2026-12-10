/* ---------- Platzhalter im Tagesplan (Ferdinand 07.12.2026, Entwurf C) ----------
   Ein Platzhalter (z. B. Mittagessen) steht wie ein Stopp im Tagesplan, hat aber keinen Ort. Orte der Reise lassen sich ihm als Alternativen
   zuordnen; wählt man eine, wird der Platzhalter im Plan zu diesem Ort.
   Daten: T().places[id] = {id, k:"slot", n, st (Vorlage oder ""), c (Kategorie für Symbol und Vorschläge), alt:[Ort-IDs], pick (gewählter Stopp)}.
   - Offen steht die ID in T().order[Tag]; ohne Koordinaten überspringen Route, Karte und Wege ihn von selbst (hasLoc).
   - Alternativen sind normale Orte (meist Wunschliste) und bleiben dort; auf der Karte als gestrichelter Ring in Tagesfarbe.
   - slotPick(Platzhalter, Ort): Ort ersetzt den Platzhalter im Plan (Zeit wandert mit), Ort bekommt phx = Platzhalter, Platzhalter merkt pick.
     Steht der Ort schon an einem anderen Tag, wird ein weiterer Besuch (Kopie mit of) angelegt.
   - slotBack(Stopp): zurück zum Platzhalter; slotPick mit anderem Ort = tauschen. Ist der gewählte Ort erledigt, gilt der Platzhalter
     als abgeschlossen: kein Tauschen mehr, die übrigen Alternativen sind einfach wieder Wunschliste (Ferdinand).
   Für den Reisechat (Abstimmung): slotPick(slotId, altId) liefert true/false, slotAlts(slotId) die Alternativen. */
var SLOTT = [["fr", "Frühstück", "cafe", "sun"], ["mi", "Mittagessen", "essen", "essen"], ["ka", "Kaffee", "cafe", "cafe"], ["ab", "Abendessen", "essen", "moon"], ["pr", "Abendprogramm", "event", "star"]];
var SLOTI = {
  sun:"<path d=\"M3 14.5h14M6 14.5a4 4 0 0 1 8 0M10 4v2.2M4.6 7.6l1.4 1.2M15.4 7.6 14 8.8\"/>",
  moon:"<path d=\"M15.5 12.2A6 6 0 0 1 7.8 4.5a6 6 0 1 0 7.7 7.7z\"/>",
  star:"<path d=\"m10 3 2.1 4.4 4.8.6-3.5 3.3.9 4.7L10 13.7 5.7 16l.9-4.7L3.1 8l4.8-.6z\"/>",
  own:"<path d=\"M5 16.5V4M5 4.5h9l-2 3 2 3H5\"/>",
  swap:"<path d=\"M4 7h11l-3-3M16 13H5l3 3\"/>",
  dash:"<circle cx=\"10\" cy=\"10\" r=\"6.5\" stroke-dasharray=\"2.6 2.4\"/>",
  search:"<circle cx=\"9\" cy=\"9\" r=\"5.5\"/><path d=\"m13 13 4 4\"/>"
};
function slotSvg(k){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+(SLOTI[k] || IC[k] || "")+"</svg>"; }
function slotTpl(st){ return SLOTT.filter(function(x){ return x[0]===st; })[0] || null; }
function slotIco(p){ var t = p && slotTpl(p.st); return t ? (SLOTI[t[3]] ? slotSvg(t[3]) : icon(t[3])) : slotSvg("own"); }
function isSlot(id){ var p = P(id); return !!(p && p.k==="slot"); }
function slotAlts(sid){ var s = P(sid); return s && s.k==="slot" && Array.isArray(s.alt) ? s.alt.filter(function(a){ var q = P(a); return !!q && q.k!=="slot" && !q.of; }) : []; }
/* offene Platzhalter der Reise (im Plan), nach Tagen */
function slotsOpen(){ var out = []; days().forEach(function(d){ (T().order[d.key]||[]).forEach(function(x){ if(isSlot(x)) out.push({id:x, k:d.key}); }); }); return out; }
/* Platzhalter, für den dieser Stopp gewählt wurde (nur solange er noch nicht erledigt ist) */
function slotOf(pid){ var p = P(pid), s = p && p.phx && P(p.phx); return s && s.k==="slot" && s.pick===pid && !T().done[pid] && dayOf(pid) ? s : null; }
function slotNew(k, o){
  if(!dayByKey(k) || isRO()) return "";
  undoSnap = snapshot();
  var t = slotTpl(o.st), sid = uid("s"), s = {id:sid, k:"slot", n:(o.n || (t ? t[1] : "Platzhalter")).slice(0, 60), st:t ? t[0] : "", c:t ? t[2] : "sight", alt:(o.alts||[]).filter(function(a){ return !!P(a); })};
  T().places[sid] = s;
  var od = ord(k), at = o.at!=null && o.at >= 0 && o.at <= od.length ? o.at : insertIdx(k, s); od.splice(at, 0, sid);
  if(o.tm){ T().times = T().times || {}; T().times[sid] = o.tm; }
  save(); return sid;
}
function slotToggleAlt(sid, pid){
  var s = P(sid), r = rootOf(pid), q = P(r); if(!s || s.k!=="slot" || !q || q.k==="slot" || isRO()) return false;
  s.alt = slotAlts(sid); var i = s.alt.indexOf(r);
  if(i > -1) s.alt.splice(i, 1); else s.alt.push(r);
  save(); return i < 0;
}
function slotPick(sid, aid){
  var s = P(sid), k = dayOf(sid), r = rootOf(aid), q = P(r); if(!s || s.k!=="slot" || !k || !q || isRO()) return false;
  undoSnap = snapshot();
  var t = T(), use = r;
  if(dayOf(r)){ // steht schon an einem Tag: weiterer Besuch
    use = uid("v"); var c = {id:use, of:r}; ["n","c","addr","la","lo","note","list","g","web","tel"].forEach(function(f){ if(q[f]!==undefined) c[f] = q[f]; }); t.places[use] = c;
  }
  delete q.park; if(s.alt.indexOf(r) < 0) s.alt.push(r);
  var od = ord(k), i = od.indexOf(sid); od[i] = use;
  if(t.times && t.times[sid]){ t.times[use] = t.times[sid]; delete t.times[sid]; }
  t.places[use].phx = sid; s.pick = use;
  save(); return true;
}
function slotBack(pid){
  var s = slotOf(pid), k = dayOf(pid), t = T(); if(!s || !k || isRO()) return false;
  undoSnap = snapshot();
  var od = ord(k), i = od.indexOf(pid); od[i] = s.id; delete s.pick;
  if(t.times && t.times[pid]){ t.times[s.id] = t.times[pid]; delete t.times[pid]; }
  var p = P(pid); if(p.of){ delete t.places[pid]; ["rating","notes","photos","legMode","legAlt","legOpt","legLine"].forEach(function(f){ if(t[f]) delete t[f][pid]; }); } else delete p.phx;
  save(); return s.id;
}
function slotSwap(pid, aid){ var sid = slotBack(pid); return sid ? slotPick(sid, aid) : false; }
function slotDel(sid){
  var s = P(sid), k = dayOf(sid), t = T(); if(!s || s.k!=="slot" || isRO()) return;
  undoSnap = snapshot();
  if(k) t.order[k] = ord(k).filter(function(x){ return x!==sid; });
  delete t.places[sid]; if(t.times) delete t.times[sid];
  save(); toast("„"+s.n+"“ gelöscht", true);
}
/* Wunschliste-Orte für einen Platzhalter: passende Kategorie zuerst, dann nah am Stopp davor */
function slotCands(sid, k){
  var s = P(sid), od = ord(k), i = sid ? od.indexOf(sid) : od.length, ref = null, D = dayByKey(k);
  for(var j = i - 1; j >= 0 && !ref; j--){ var q = P(od[j]); if(hasLoc(q)) ref = q; }
  if(!ref && D) ref = hRimS(D) || D.hotel || null;
  var c = s ? s.c : "", cats = c==="essen" || c==="cafe" ? ["essen","cafe","bar"] : c==="event" ? ["event","bar","erlebnis","kultur"] : [c];
  var have = sid ? slotAlts(sid) : [];
  return wishes().filter(function(w){ return have.indexOf(w.id) < 0 && w.k!=="slot"; }).map(function(w){
    return {w:w, m:cats.indexOf(w.c) > -1 ? 0 : 1, d:ref && hasLoc(w) ? dist(ref, w) : 1e9}; }).sort(function(a, b){ return a.m - b.m || a.d - b.d; }).map(function(x){ return x.w; });
}
function slotRef(sid){ var k = dayOf(sid), od = ord(k), i = od.indexOf(sid), D = dayByKey(k); for(var j = i - 1; j >= 0; j--){ var q = P(od[j]); if(hasLoc(q)) return q; } return D ? (hRimS(D) || D.hotel || null) : null; }
function slotAltSub(sid, q){ var ref = slotRef(sid), m = ref && hasLoc(q) ? Math.max(1, Math.round(tmin(dist(ref, q)))) : 0;
  return m ? m+" Min. "+(ref.k==="hotel" || ref===((dayByKey(dayOf(sid))||{}).hotel) ? "vom Hotel" : "von "+esc(ref.n)) : esc(CATNAME[q.c] || ""); }

/* Zeile im Tagesplan (kompakt; Antippen öffnet den Bereich von unten) */
function slotRow(p, D){
  var n = slotAlts(p.id).length, tm = timeOf(p.id);
  return "<li class=\"st plh\" data-id=\""+p.id+"\" style=\"--dc:"+dayColor(D)+"\"><button type=\"button\" class=\"swr\" data-act=\"slotdelsw\" tabindex=\"-1\">Löschen</button><div class=\"stc\">"+
    "<div class=\"lcol\"><button type=\"button\" class=\"no plhc\" data-act=\"slotopen\" aria-label=\"Platzhalter öffnen\">"+slotIco(p)+"</button><button type=\"button\" class=\"grip\" aria-label=\"Ziehen zum Verschieben (oder Pfeiltasten)\" title=\"Ziehen zum Verschieben\">"+GRIPSVG+"</button></div>"+
    "<div class=\"m\" data-act=\"slotopen\"><button type=\"button\" class=\"nm\" data-act=\"slotopen\">"+esc(p.n)+"</button><div class=\"sub\">"+(tm ? "<b class=\"stime\">"+esc(tm)+"</b> · " : "")+"Platzhalter · "+(n ? n+(n===1 ? " Alternative" : " Alternativen") : "noch keine Alternative")+"</div></div>"+
    "<span class=\"plh-chev\" aria-hidden=\"true\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M8 5l5 5-5 5\"/></svg></span></div></li>";
}
/* Kapsel unter einem gewählten Ort: „⇄ 2 Alternativen“ */
function slotChip(pid){ var s = slotOf(pid); if(!s || isRO()) return ""; var n = slotAlts(s.id).filter(function(a){ return a!==rootOf(pid); }).length;
  return "<button type=\"button\" class=\"plh-swap\" data-act=\"slotswapopen\" aria-label=\"Statt "+esc(s.n)+": Alternativen\">"+slotSvg("swap")+esc(s.n)+(n ? " · "+n+(n===1 ? " Alternative" : " Alternativen") : "")+"</button>"; }

/* ---------- Bereich von unten ---------- */
var SLOTUI = null; // {mode:"new"|"edit", k, at, st, n, tm, sel:{}, id, wish}
function slotEl(){ var el = $("plhPop"); if(!el){ el = document.createElement("div"); el.id = "plhPop"; el.className = "acctpop trippop plhpop"; el.hidden = true; document.body.appendChild(el); } return el; }
function slotOpenNew(k, at){ if(isRO() || !dayByKey(k)) return; closeMenus(); SLOTUI = {mode:"new", k:k, at:at, st:"mi", n:"", tm:"", sel:{}}; slotRender(); }
function slotOpen(sid){ var s = P(sid); if(!s) return; closeMenus(); SLOTUI = {mode:"edit", id:sid, k:dayOf(sid), wish:false}; slotRender(); }
function slotClose(){ var el = $("plhPop"); SLOTUI = null; if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
function slotLi(q, right, sub){ return "<li data-pid=\""+q.id+"\"><span class=\"plh-ai\">"+icon(CATNAME[q.c] ? q.c : "sight")+"</span><span class=\"plh-at\"><b>"+esc(q.n)+"</b><small>"+sub+"</small></span>"+right+"</li>"; }
function slotRender(){
  var U = SLOTUI, el = slotEl(); if(!U){ slotClose(); return; }
  var card = el.querySelector(".ag-card"), st0 = card ? card.scrollTop : 0, h = "", RO = isRO(), D = dayByKey(U.k);
  if(U.mode==="new"){
    var tp = slotTpl(U.st);
    h += shHead("<button type=\"button\" class=\"sh-x\" data-act=\"slotclose\" aria-label=\"Schließen\">"+SHX+"</button>", "Platzhalter", D ? esc(D.lbl) : "", "<button type=\"button\" class=\"sh-go\" data-act=\"slotcreate\">Hinzufügen</button>");
    h += "<div class=\"plh-b\"><div class=\"plh-kbs\" role=\"radiogroup\" aria-label=\"Vorlage\">"+SLOTT.map(function(x){ var on = U.st===x[0];
      return "<button type=\"button\" class=\"plh-kb"+(on ? " on" : "")+"\" role=\"radio\" aria-checked=\""+on+"\" data-act=\"slottpl\" data-st=\""+x[0]+"\"><span class=\"plh-kc\">"+(SLOTI[x[3]] ? slotSvg(x[3]) : icon(x[3]))+"</span><span class=\"plh-kl\">"+x[1].replace("essen", "&shy;essen").replace("programm", "&shy;programm")+"</span></button>"; }).join("")+"</div>";
    h += "<label class=\"plh-fld\">"+slotSvg("edit")+"<input id=\"plhName\" type=\"text\" maxlength=\"60\" autocomplete=\"off\" placeholder=\""+(tp ? esc(tp[1])+" – oder eigener Name" : "Eigener Name …")+"\" value=\""+esc(U.n)+"\"></label>";
    h += "<label class=\"plh-fld\"><span>Uhrzeit</span><input id=\"plhTime\" type=\"time\" value=\""+esc(U.tm)+"\"></label>";
    var cs = slotCands("", U.k).filter(function(w){ return !tp || [tp[2]].concat(tp[2]==="event" ? ["bar","erlebnis","kultur"] : ["essen","cafe","bar"]).indexOf(w.c) > -1; }).slice(0, 8);
    if(cs.length) h += "<h5 class=\"plh-h\">Gleich Alternativen aus Gemerkt wählen</h5><ul class=\"plh-isl\">"+cs.map(function(w){ var on = !!U.sel[w.id];
      return slotLi(w, "<button type=\"button\" class=\"plh-tick"+(on ? " on" : "")+"\" role=\"checkbox\" aria-checked=\""+on+"\" data-act=\"slotseltog\" data-pid=\""+w.id+"\" aria-label=\""+esc(w.n)+" als Alternative\">"+(on ? ic("ok") : "")+"</button>", esc(CATNAME[w.c] || "")); }).join("")+"</ul>";
    h += "</div>";
  } else {
    var s = P(U.id); if(!s || s.k!=="slot"){ slotClose(); return; }
    var alts = slotAlts(s.id), pk = s.pick && dayOf(s.pick) && ord(dayOf(s.pick)).indexOf(s.pick) > -1 ? s.pick : "", open = !pk && ord(U.k).indexOf(s.id) > -1;
    h += shHead("<button type=\"button\" class=\"sh-x\" data-act=\"slotclose\" aria-label=\"Schließen\">"+SHX+"</button>", esc(s.n), (pk ? "gewählt: "+esc(P(pk).n) : "Platzhalter")+(D ? " · "+esc(D.lbl) : ""), "");
    h += "<div class=\"plh-b\">";
    if(!RO && open){
      h += "<label class=\"plh-fld\">"+slotSvg("edit")+"<input id=\"plhName\" type=\"text\" maxlength=\"60\" autocomplete=\"off\" value=\""+esc(s.n)+"\" aria-label=\"Name des Platzhalters\"></label>";
      h += "<label class=\"plh-fld\"><span>Uhrzeit</span><input id=\"plhTime\" type=\"time\" value=\""+esc(timeOf(s.id))+"\"></label>";
    }
    if(!RO) h += "<div class=\"plh-kbs plh-add\" role=\"group\" aria-label=\"Alternative hinzufügen\">"+
      "<button type=\"button\" class=\"plh-kb"+(U.wish ? " on" : "")+"\" data-act=\"slotwish\" aria-pressed=\""+!!U.wish+"\"><span class=\"plh-kc\">"+ic("save")+"</span><span class=\"plh-kl\">Gemerkt</span></button>"+
      "<button type=\"button\" class=\"plh-kb\" data-act=\"slotsearch\"><span class=\"plh-kc\">"+slotSvg("search")+"</span><span class=\"plh-kl\">Suchen</span></button>"+
      "<button type=\"button\" class=\"plh-kb\" data-act=\"slotmap\"><span class=\"plh-kc\">"+ic("map")+"</span><span class=\"plh-kl\">Karte</span></button></div>";
    h += "<h5 class=\"plh-h\">"+(alts.length ? alts.length+(alts.length===1 ? " Alternative" : " Alternativen") : "Noch keine Alternative")+"</h5>";
    if(alts.length) h += "<ul class=\"plh-isl\">"+alts.map(function(a){ var q = P(a), chosen = pk && rootOf(pk)===a;
      var right = RO ? "" : chosen ? "<span class=\"plh-on\">"+ic("ok")+"Gewählt</span>"
        : "<button type=\"button\" class=\"plh-pick\" data-act=\"slotpick\" data-pid=\""+a+"\">Wählen</button><button type=\"button\" class=\"plh-rm\" data-act=\"slotrm\" data-pid=\""+a+"\" aria-label=\""+esc(q.n)+" entfernen\">"+SHX+"</button>";
      return slotLi(q, right, slotAltSub(s.id, q)); }).join("")+"</ul>";
    else if(!RO) h += "<p class=\"plh-note\">Gemerkte Orte ankreuzen, suchen oder auf der Karte antippen und im Menü „Als Alternative für …“ wählen.</p>";
    if(!RO && U.wish){ var cs2 = slotCands(s.id, U.k);
      h += "<h5 class=\"plh-h\">Aus Gemerkt</h5>"+(cs2.length ? "<ul class=\"plh-isl\">"+cs2.slice(0, 30).map(function(w){
        return slotLi(w, "<button type=\"button\" class=\"plh-tick\" role=\"checkbox\" aria-checked=\"false\" data-act=\"slotaddalt\" data-pid=\""+w.id+"\" aria-label=\""+esc(w.n)+" als Alternative\"></button>", slotAltSub(s.id, w)); }).join("")+"</ul>" : "<p class=\"plh-note\">Noch nichts gemerkt.</p>"); }
    if(!RO && alts.length >= 2 && acct.user && rcMates(gidFor(S.cur)).length >= 2) h += "<button type=\"button\" class=\"plh-back rc-vote\" data-act=\"rcslotfrom\">"+ic("poll")+"Im Reisechat abstimmen</button>";
    if(!RO && pk) h += "<button type=\"button\" class=\"plh-back\" data-act=\"slotback\" data-pid=\""+pk+"\">"+slotSvg("swap")+"Zurück zum Platzhalter</button>";
    if(!RO) h += "<button type=\"button\" class=\"plh-del\" data-act=\"slotdel\">Platzhalter löschen</button>";
    h += "</div>";
  }
  el.innerHTML = "<div class=\"ag-card sh-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Platzhalter\">"+h+"</div>";
  el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass");
  card = el.querySelector(".ag-card"); if(card) card.scrollTop = st0;
}
function slotTakeFields(){ var U = SLOTUI; if(!U) return; var n = $("plhName"), tm = $("plhTime");
  if(U.mode==="new"){ if(n) U.n = n.value.trim(); if(tm) U.tm = tm.value; return; }
  var s = P(U.id); if(!s || isRO()) return; var ch = false;
  if(n && n.value.trim() && n.value.trim()!==s.n){ s.n = n.value.trim().slice(0, 60); ch = true; }
  if(tm){ var t = T(); t.times = t.times || {}; if((t.times[s.id] || "")!==tm.value){ if(tm.value) t.times[s.id] = tm.value; else delete t.times[s.id]; ch = true; } }
  if(ch){ save(); renderSheet(); }
}
/* Suche/Karte: neu gemerkter Ort wird gleich Alternative */
var SLOTADD = "", SLOTQ = 0; // SLOTQ: aus „+ zur Planung“/Ziehen – nur Hinweis, Platzhalter-Bereich nicht öffnen (man bleibt, wo man war)
function slotAfterAdd(pid){ var sid = SLOTADD, q = SLOTQ; SLOTQ = 0; if(!sid || !P(sid) || !P(pid)) return; SLOTADD = ""; var s = P(sid), D = dayByKey(dayOf(sid));
  if(slotAlts(sid).indexOf(rootOf(pid)) < 0) slotToggleAlt(sid, pid); toast(P(pid).n+" ist Alternative für „"+s.n+"“"+(q && D ? " ("+D.lbl+")" : ""), !!q);
  if(q){ renderAll(); if(typeof scheduleOverlay==="function") scheduleOverlay(); return; }
  setTimeout(function(){ if(typeof closeSearch==="function" && !$("srchPop").hidden) closeSearch(); renderAll(); slotOpen(sid); }, 350); }
/* Ort-Menü „Als Alternative für …“ */
function slotForMenu(btn, pid){
  var r = rootOf(pid), ss = slotsOpen(); if(!ss.length) return;
  var h = "<div class=\"vp-h cm-h\">Als Alternative für …</div>"+ss.map(function(x){ var s = P(x.id), on = slotAlts(x.id).indexOf(r) > -1, D = dayByKey(x.k);
    return "<button type=\"button\" role=\"menuitemcheckbox\" aria-checked=\""+on+"\" data-act=\"slotfor\" data-sid=\""+x.id+"\" data-pid=\""+r+"\"><span class=\"ai\">"+slotIco(s)+"</span><span class=\"cm-t\"><b>"+esc(s.n)+"</b></span><small class=\"cm-v\">"+esc(D ? D.lbl : "")+"</small>"+(on ? "<span class=\"cm-ck\">"+ic("ok")+"</span>" : "")+"</button>"; }).join("");
  jpPopover(r, btn, h, "slotfor");
}
/* Karte: Alternativen offener Platzhalter des Tages als gestrichelter Ring in Tagesfarbe */
function slotAltsDay(k){ var out = [], seen = {}; ord(k).forEach(function(x){ if(isSlot(x)) slotAlts(x).forEach(function(a){ var q = P(a); if(!seen[a] && hasLoc(q) && !dayOf(a)){ seen[a] = 1; out.push(q); } }); }); return out; }
function mkiAlt(cat, ring){
  return mkImg("alt|"+cat+"|"+mkCol(ring)+"|"+(isDark() ? "d" : "h"), 36, 40, function(g, x, y){ var r = 12;
    mkS(g, x, y, r); mkC(g, x, y, r + 1.4, isDark() ? "#2C2C2E" : "#fff");
    g.save(); g.setLineDash([3.2, 2.6]); g.lineWidth = 2.2; g.strokeStyle = mkCol(ring); g.beginPath(); g.arc(x, y, r - .6, 0, 2*Math.PI); g.stroke(); g.restore();
    mkIcon(g, cat, x, y, r*1.05, "#7E8088"); });
}

document.addEventListener("click", function(e){
  var el = $("plhPop");
  if(el && e.target===el){ slotTakeFields(); slotClose(); return; }
  var t = e.target.closest && e.target.closest("[data-act]"); if(!t) return;
  var act = t.getAttribute("data-act"); if(!/^slot/.test(act)) return;
  var U = SLOTUI, pid = t.getAttribute("data-pid"), row = t.closest("[data-id]"), rid = row ? row.getAttribute("data-id") : "";
  if(isRO() && !/^(slotopen|slotclose)$/.test(act)) return;
  switch(act){
    case "slotnew": closeJpMore(); slotOpenNew(t.getAttribute("data-day") || cur); break;
    case "slotopen": slotOpen(rid); break;
    case "slotswapopen": var so = slotOf(rid); if(so) slotOpen(so.id); break;
    case "slotclose": slotTakeFields(); slotClose(); break;
    case "slottpl": slotTakeFields(); U.st = t.getAttribute("data-st"); U.sel = {}; slotRender(); break;
    case "slotseltog": slotTakeFields(); if(U.sel[pid]) delete U.sel[pid]; else U.sel[pid] = 1; slotRender(); break;
    case "slotcreate": slotTakeFields(); var sid = slotNew(U.k, {st:U.n ? "" : U.st, n:U.n || "", tm:U.tm, at:U.at, alts:Object.keys(U.sel)});
      if(U.n){ var tp0 = slotTpl(U.st); if(tp0 && P(sid)){ P(sid).st = tp0[0]; P(sid).c = tp0[2]; save(); } } // eigener Name behält Symbol der gewählten Vorlage
      slotClose(); renderAll(); if(sid) toast("„"+P(sid).n+"“ eingeplant – Alternativen sammeln und eine wählen", true); break;
    case "slotwish": slotTakeFields(); U.wish = !U.wish; slotRender(); break;
    case "slotaddalt": slotTakeFields(); slotToggleAlt(U.id, pid); renderSheet(); scheduleOverlay(); slotRender(); break;
    case "slotrm": slotToggleAlt(U.id, pid); renderSheet(); scheduleOverlay(); slotRender(); break;
    case "slotpick": slotTakeFields(); var sp = P(U.id), cur0 = sp && sp.pick && dayOf(sp.pick) ? sp.pick : "", ok = cur0 ? slotSwap(cur0, pid) : slotPick(U.id, pid);
      if(ok){ toast(P(pid).n+" statt „"+sp.n+"“ eingeplant", true); slotClose(); renderAll(); } break;
    case "slotback": var bk = slotBack(pid); if(bk){ toast("Wieder Platzhalter „"+P(bk).n+"“", true); renderAll(); slotRender(); } break;
    case "slotdel": var dn = U.id; askConfirm("„"+P(dn).n+"“ löschen?", "Die Orte bleiben gemerkt.", "Löschen", function(){ slotDel(dn); slotClose(); renderAll(); }); break;
    case "slotdelsw": slotDel(rid); renderAll(); break;
    case "slotsearch": slotTakeFields(); SLOTADD = U.id; slotClose(); srch.src = "neu"; lsSet("rp-sr-src", "neu"); openSearch(true); toast("Ort suchen und „Merken“ tippen – er wird Alternative", false); break;
    case "slotmap": slotTakeFields(); SLOTADD = ""; slotClose(); setSheet("min"); if(!layers.wish){ layers.wish = true; } scheduleOverlay(); toast("Ort auf der Karte antippen, dann im Menü „Als Alternative für …“", false); break;
    case "slotfor": slotToggleAlt(t.getAttribute("data-sid"), pid); closeJpMore(); renderSheet(); scheduleOverlay();
      toast(slotAlts(t.getAttribute("data-sid")).indexOf(pid) > -1 ? P(pid).n+" ist Alternative für „"+P(t.getAttribute("data-sid")).n+"“" : P(pid).n+" ist keine Alternative mehr", false); break;
    case "slotformenu": // Ort-Menü schließt sich nach dem Tipp – Auswahl danach an derselben Stelle öffnen
      var rr = t.getBoundingClientRect(), fp = pid || sel; setTimeout(function(){ slotForMenu({getBoundingClientRect:function(){ return rr; }}, fp); }, 30); break;
  }
});
