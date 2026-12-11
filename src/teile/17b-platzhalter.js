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
  save();
  // laufende Abstimmung: neue Alternative steht automatisch darin (Stimmen hängen am Ort), Hinweis im Reisechat (Ferdinand 11.12.2026)
  if(i < 0 && s.vote && !s.pick && typeof rcSlotSys==="function"){ var V = slotVoteState(s); if(V && V.live) rcSlotSys({k:"slotalt", n:s.n, a:q.n}); }
  return i < 0;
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
function slotAltSub(sid, q, short){ var ref = slotRef(sid), m = ref && hasLoc(q) ? Math.max(1, Math.round(tmin(dist(ref, q)))) : 0;
  if(short) return m ? m+" Min. zu Fuß" : esc(CATNAME[q.c] || "");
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
function slotOpen(sid){ var s = P(sid); if(!s || s.k!=="slot" || slotHidden()) return; closeMenus(); SLOTUI = {mode:"edit", id:sid, k:dayOf(sid) || (s.pick && dayOf(s.pick)), wish:false, mu:true}; slotRender(); scheduleOverlay(); setTimeout(function(){ slotFit(sid); }, 60); }
function slotClose(){ var el = $("plhPop"), was = SLOTUI && SLOTUI.mode==="edit"; SLOTUI = null; slotTakeClose(); slotPvStop(); if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); if(was) scheduleOverlay(); }
/* Beobachter sehen Platzhalter gar nicht (Ferdinand 11.12.2026) */
function slotHidden(){ return !!(S.cur && isViewerOf(S.cur)); }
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
    var V = slotVoteState(s), tm = timeOf(pk || s.id), me = acct.user && acct.user.uid;
    if(s.vote) slotPvWatch(s);
    var sub = (pk ? "gewählt: "+esc(P(pk).n) : "Platzhalter")+(D ? " · "+esc(D.lbl) : "")+(tm ? " · "+esc(tm) : "");
    h += shHead("<button type=\"button\" class=\"sh-x\" data-act=\"slotclose\" aria-label=\"Schließen\">"+SHX+"</button>", esc(s.n), sub,
      RO ? "" : "<button type=\"button\" class=\"sh-x plh-more\" data-act=\"slotmore\" aria-label=\"Mehr\" aria-haspopup=\"menu\">"+ic("more")+"</button>");
    h += "<div class=\"plh-b plh-f\">";
    if(!RO && U.edit){
      h += "<label class=\"plh-fld\">"+slotSvg("edit")+"<input id=\"plhName\" type=\"text\" maxlength=\"60\" autocomplete=\"off\" value=\""+esc(s.n)+"\" aria-label=\"Name des Platzhalters\"></label>";
      if(open) h += "<label class=\"plh-fld\"><span>Uhrzeit</span><input id=\"plhTime\" type=\"time\" value=\""+esc(timeOf(s.id))+"\"></label>";
    }
    // Stand der Abstimmung (Entwurf F, Ferdinand 11.12.2026): Mitreisende, wer fehlt, Link in den Reisechat
    if(V){
      var miss = V.mates.filter(function(u){ return !V.voted[u]; });
      h += "<div class=\"plh-st\"><span class=\"plh-ppl\" aria-hidden=\"true\">"+V.mates.slice(0, 5).map(function(u){ return "<span class=\"plh-pp"+(V.voted[u] ? " ok" : " off")+"\">"+chAv(u, "ch-av xs"+(u===me ? " me" : ""))+"</span>"; }).join("")+"</span>"+
        "<span class=\"plh-stt\">"+(V.ended ? "<b>Abstimmung beendet</b>" : V.msg ? "<b>"+V.n+" von "+V.mates.length+"</b> haben abgestimmt" : "<b>Abstimmung im Reisechat</b>")+
        "<small>"+(V.ended ? (pk ? esc(P(pk).n)+" übernommen" : "Neue Abstimmung möglich") : !V.msg ? "Stand wird geladen …" : (miss.length ? esc(miss.map(function(u){ return u===me ? "Du" : chName(u); }).slice(0, 3).join(", "))+(miss.length===1 && miss[0]!==me ? " fehlt" : " fehlen") : "Alle haben abgestimmt")+(V.mu ? " · mehrere möglich" : " · eine Stimme"))+"</small></span>"+
        "<button type=\"button\" class=\"plh-chat\" data-act=\"slotchat\">"+ic("comment")+"Chat</button></div>";
    }
    var lead = V && V.lead ? V.lead : "";
    h += "<ul class=\"plh-isl plh-slim\">"+alts.map(function(a, i){ var q = P(a), chosen = pk && rootOf(pk)===a, w = V && V.who[a] || [];
      var right = "";
      if(V && V.msg) right += "<span class=\"plh-v\">"+(w.length ? "<span class=\"plh-avs\" aria-hidden=\"true\">"+w.slice(0, 3).map(function(u){ return chAv(u, "ch-av xs"+(u===me ? " me" : "")); }).join("")+"</span>" : "")+"<span class=\"plh-vn"+(w.length ? "" : " z")+"\">"+w.length+"</span></span>";
      if(chosen) right += "<span class=\"plh-on\">"+ic("ok")+"Gewählt</span>";
      else if(!RO && V && V.live) right += "<button type=\"button\" class=\"plh-vote"+(V.mine.indexOf(a) > -1 ? " on" : "")+"\" role=\"checkbox\" aria-checked=\""+(V.mine.indexOf(a) > -1)+"\" data-act=\"slotvote\" data-pid=\""+a+"\" aria-label=\"Für "+esc(q.n)+" stimmen\">"+(V.mine.indexOf(a) > -1 ? ic("ok") : "")+"</button>";
      if(!RO && !chosen && (!(V && V.live) || U.edit)) right += "<button type=\"button\" class=\"plh-rm\" data-act=\"slotrm\" data-pid=\""+a+"\" aria-label=\""+esc(q.n)+" entfernen\">"+SHX+"</button>";
      return "<li data-pid=\""+a+"\"><span class=\"plh-num"+(a===lead || chosen ? " ld" : "")+"\">"+(i + 1)+"</span><button type=\"button\" class=\"plh-at\" data-act=\"slotaltcard\" data-pid=\""+a+"\"><b>"+esc(q.n)+"</b><small>"+slotAltSub(s.id, q, 1)+"</small></button>"+right+"</li>"; }).join("")+
      (RO ? "" : "<li class=\"plh-addr\"><span class=\"plh-num plh-plus\" aria-hidden=\"true\">"+ic("plus")+"</span><button type=\"button\" class=\"plh-at plh-addt\" data-act=\"slotwish\" aria-pressed=\""+!!U.wish+"\"><b>Alternative hinzufügen</b></button>"+
        "<span class=\"plh-src\"><button type=\"button\" data-act=\"slotwish\" aria-label=\"Aus Gemerkt\""+(U.wish ? " class=\"on\"" : "")+">"+ic("save")+"</button><button type=\"button\" data-act=\"slotsearch\" aria-label=\"Suchen\">"+slotSvg("search")+"</button><button type=\"button\" data-act=\"slotmap\" aria-label=\"Auf der Karte\">"+ic("map")+"</button></span></li>")+"</ul>";
    if(!alts.length && !RO) h += "<p class=\"plh-note\">Gemerkte Orte ankreuzen, suchen oder auf der Karte antippen und im Menü „Als Alternative für …“ wählen.</p>";
    if(!RO && U.wish){ var cs2 = slotCands(s.id, U.k);
      h += "<h5 class=\"plh-h\">Aus Gemerkt</h5>"+(cs2.length ? "<ul class=\"plh-isl\">"+cs2.slice(0, 30).map(function(w){
        return slotLi(w, "<button type=\"button\" class=\"plh-tick\" role=\"checkbox\" aria-checked=\"false\" data-act=\"slotaddalt\" data-pid=\""+w.id+"\" aria-label=\""+esc(w.n)+" als Alternative\"></button>", slotAltSub(s.id, w)); }).join("")+"</ul>" : "<p class=\"plh-note\">Noch nichts gemerkt.</p>"); }
    var canVote = !RO && alts.length >= 2 && acct.user && rcMates(gidFor(S.cur)).length >= 2 && (!V || V.ended) && !pk;
    if(canVote) h += "<button type=\"button\" class=\"plh-sw\" data-act=\"slotmu\" role=\"switch\" aria-checked=\""+(U.mu!==false)+"\"><span><b>Mehrere Antworten erlauben</b><small>"+(U.mu!==false ? "Jede/r kann alles ankreuzen, was passt" : "Jede/r wählt eine Alternative")+"</small></span><em class=\"sw-mini"+(U.mu!==false ? " on" : "")+"\" aria-hidden=\"true\"></em></button>";
    h += "</div>";
    // Hauptaktion unten volle Breite
    if(!RO && alts.length){
      if(canVote) h += "<div class=\"plh-foot\"><button type=\"button\" class=\"plh-go\" data-act=\"slotvotestart\">"+ic("poll")+"Im Reisechat abstimmen</button><button type=\"button\" class=\"plh-lnk\" data-act=\"slottake\">Ohne Abstimmung auswählen</button></div>";
      else h += "<div class=\"plh-foot\"><button type=\"button\" class=\"plh-go\" data-act=\"slottake\">"+(pk ? "Anders auswählen" : "Auswählen und übernehmen")+"</button></div>";
    }
  }
  el.innerHTML = "<div class=\"ag-card sh-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Platzhalter\">"+h+"</div>";
  el.classList.add("sh-on"); el.classList.toggle("plh-fm", U.mode==="edit"); el.hidden = false; document.body.classList.add("glass");
  card = el.querySelector(".ag-card"); if(card) card.scrollTop = st0;
}
function slotTakeFields(){ var U = SLOTUI; if(!U) return; var n = $("plhName"), tm = $("plhTime");
  if(U.mode==="new"){ if(n) U.n = n.value.trim(); if(tm) U.tm = tm.value; return; }
  var s = P(U.id); if(!s || isRO()) return; var ch = false;
  if(n && n.value.trim() && n.value.trim()!==s.n){ s.n = n.value.trim().slice(0, 60); ch = true; }
  if(tm){ var t = T(); t.times = t.times || {}; if((t.times[s.id] || "")!==tm.value){ if(tm.value) t.times[s.id] = tm.value; else delete t.times[s.id]; ch = true; } }
  if(ch){ save(); renderSheet(); }
}
/* ---------- Abstimmung in der Platzhalter-Karte (Entwurf F, Ferdinand 11.12.2026) ----------
   Der Platzhalter merkt seine Abstimmung im Reisechat: s.vote = {m: Nachricht, c: Chat, at}. Die Karte liest die Nachricht live (SLOTPV),
   zeigt Stimmen je Alternative und wer fehlt; abstimmen geht hier wie im Chat (dieselben Stimmen pv.{uid} = Ort-IDs, poll.v 2).
   Beendet ist sie, sobald eine Alternative übernommen ist (oder der Ersteller sie im Chat beendet). */
var SLOTPV = {}, SLOTW = null;
function slotPvMsg(s){ var v = s && s.vote; if(!v || !v.m) return null; if(SLOTPV[v.m]) return SLOTPV[v.m];
  var L = chOpen===v.c ? chMsgs : (CHMC[v.c] || []); return (Array.isArray(L) ? L : []).filter(function(x){ return x && x.id===v.m; })[0] || null; }
function slotPvWatch(s){ var v = s && s.vote; if(!v || !v.m || !fbDb || !acct.user) return; if(SLOTW && SLOTW.m===v.m) return; slotPvStop();
  var W = SLOTW = {m:v.m, off:null};
  try { W.off = fbDb.collection("chats").doc(v.c).collection("msgs").doc(v.m).onSnapshot(function(d){ if(SLOTW!==W) return;
      SLOTPV[v.m] = d.exists ? Object.assign({id:d.id}, d.data()) : null; if(SLOTUI && SLOTUI.id===s.id) slotRender(); if(SLOTTK) slotTakeRender(); scheduleOverlay(); },
    function(){ if(SLOTW===W){ SLOTPV[v.m] = null; if(SLOTUI) slotRender(); } }); } catch(e){} }
function slotPvStop(){ var W = SLOTW; SLOTW = null; if(W && W.off) try { W.off(); } catch(e){} }
function slotVoteState(s){ var v = s && s.vote; if(!v || !v.m || v.end) return null; // end: ohne Übernahme beendet (Reisechat)
  var m = slotPvMsg(s), me = acct.user && acct.user.uid, mates = acct.user ? rcMates(gidFor(S.cur)) : [], pk = s.pick && dayOf(s.pick) ? s.pick : "";
  var R = {msg:m, mates:mates, who:{}, voted:{}, n:0, mine:[], lead:"", mu:true, ended:!!pk, live:false};
  if(!m || !m.poll) return R;
  var N = chPollNorm(m); R.mu = m.poll.mu!==false; R.ended = R.ended || !!m.poll.end;
  Object.keys(N.pv).forEach(function(u){ var a = N.pv[u]; if(!a.length) return; R.voted[u] = 1; R.n++; a.forEach(function(x){ (R.who[x] = R.who[x] || []).push(u); }); });
  R.mine = (N.pv[me] || []).slice();
  var best = 0, ties = 0; N.o.forEach(function(o){ var c = (R.who[o.key] || []).length; if(c > best){ best = c; R.lead = o.key; ties = 0; } else if(c && c===best) ties++; }); if(ties) R.lead = "";
  if(mates.length) R.n = mates.filter(function(u){ return R.voted[u]; }).length;
  R.live = !R.ended; return R; }
function slotVote(pid){ var s = SLOTUI && P(SLOTUI.id), V = s && slotVoteState(s), me = acct.user && acct.user.uid; if(!V || !V.live || !V.msg || !me || isRO()) return;
  var m = V.msg, a = pollToggle(m, me, pid); slotRender(); scheduleOverlay();
  if(!fbDb) return; var o = {}; o["pv."+me] = a;
  fbDb.collection("chats").doc(s.vote.c).collection("msgs").doc(s.vote.m).update(o).catch(function(e){ toast("Stimme nicht gespeichert"+((e && e.code)==="permission-denied" ? " – öffne einmal den Reisechat" : ""), false); });
  if(a.length && m.from && m.from!==me && typeof chEvSend==="function") chEvSend(s.vote.c, {k:"pv", to:m.from, mid:m.id, t:String(m.poll.q||"").slice(0, 80), o:pollNames(m, a)}); }
function slotVoteStart(){ var U = SLOTUI, s = U && P(U.id); if(!s || isRO()) return; var lid = S.cur, sid = s.id, mu = U.mu!==false;
  rcEnsure(lid).then(function(cid){ return rcSlotPoll(lid, sid, cid, mu); }).then(function(mid){ if(!mid) return;
    toast("Abstimmung im Reisechat gestartet", false); renderAll(); if(SLOTUI && SLOTUI.id===sid){ slotRender(); slotPvWatch(P(sid)); } scheduleOverlay(); })
  .catch(function(e){ toast((e && e.message) || "Abstimmung nicht gestartet", false); }); }
/* Tipp auf eine Alternative: Ortskarte darüber; Schließen führt zurück in die Platzhalter-Karte (SLOTRET in select) */
var SLOTRET = "";
function slotAltCard(pid){ var U = SLOTUI; if(!U || !P(pid)) return; slotTakeFields(); var sid = U.id; slotClose(); SLOTRET = sid; select(pid);
  // wie aus Gemerkt: Karte fährt zum Ort und zeigt ihn über der Ortskarte (Ferdinand 11.12.2026)
  var q = P(pid); if(q && hasLoc(q)) setTimeout(function(){ if(sel===pid) revealPoint(P(pid), 16, true); }, 60); }
function slotMoreMenu(btn){ var U = SLOTUI, s = U && P(U.id); if(!s) return; var pk = s.pick && dayOf(s.pick) ? s.pick : "";
  var h = "<button type=\"button\" role=\"menuitem\" data-act=\"slotedit\"><span class=\"ai\">"+ic("edit")+"</span><span class=\"cm-t\"><b>"+(U.edit ? "Bearbeiten beenden" : "Name, Uhrzeit, Alternativen")+"</b></span></button>"+
    (pk ? "<button type=\"button\" role=\"menuitem\" data-act=\"slotback\" data-pid=\""+pk+"\"><span class=\"ai\">"+slotSvg("swap")+"</span><span class=\"cm-t\"><b>Zurück zum Platzhalter</b></span></button>" : "")+
    (s.vote ? "<button type=\"button\" role=\"menuitem\" data-act=\"slotchat\"><span class=\"ai\">"+ic("comment")+"</span><span class=\"cm-t\"><b>Abstimmung im Reisechat</b></span></button>" : "")+
    "<button type=\"button\" role=\"menuitem\" class=\"del\" data-act=\"slotdel\"><span class=\"ai\">"+ic("del")+"</span><span class=\"cm-t\"><b>Platzhalter löschen</b></span></button>";
  jpPopover(s.id, btn, h, "slotmore"); }
/* Karte: Alternativen der offenen Platzhalter-Karte als nummerierte Schilder (Name | Stimmen, führende blau) und alle ins Bild */
function slotMapAlts(){ var U = SLOTUI, s = U && U.mode==="edit" && P(U.id); if(!s || s.k!=="slot") return null;
  var V = slotVoteState(s), list = [], lab = {}; slotAlts(s.id).forEach(function(a, i){ var q = P(a); if(!hasLoc(q)) return; list.push(q);
    lab[a] = {n:i + 1, v:V && V.msg ? (V.who[a] || []).length : null, ld:!!(V && V.lead===a) || !!(s.pick && rootOf(s.pick)===a)}; });
  return {list:list, lab:lab}; }
function slotPill(L, name){ var dk = isDark(), t = String(name || ""), key = "slp|"+(dk ? "d" : "h")+"|"+L.n+"|"+(L.v==null ? "" : L.v)+"|"+(L.ld ? 1 : 0)+"|"+t;
  if(MKIM[key]) return key;
  var cv = document.createElement("canvas").getContext("2d"), f = mkFont(600, 12.5, "--f-body"); cv.font = f;
  var tw = Math.ceil(cv.measureText(t).width), vs = L.v==null ? "" : String(L.v), vw = vs ? Math.ceil(cv.measureText(vs).width) + 15 : 0, H = 28, w = 4 + 22 + 7 + tw + (vw ? 7 + vw : 10) + 2;
  return mkImg(key, w + 4, H + 8, function(g){ var acc = mkCol(token("--accent") || "#4F74B3"), bg = L.ld ? acc : (dk ? "#2C2C2E" : "#fff"), ink = L.ld ? "#fff" : (dk ? "#F2F2F7" : "#1C1C1E");
    g.save(); g.shadowColor = "rgba(0,0,0,.18)"; g.shadowBlur = 6; g.shadowOffsetY = 1.5; g.fillStyle = bg; g.beginPath(); g.roundRect(2, 3, w, H, H/2); g.fill(); g.restore();
    g.fillStyle = L.ld ? "rgba(255,255,255,.24)" : (dk ? "rgba(118,118,128,.3)" : "rgba(118,118,128,.14)"); g.beginPath(); g.arc(2 + 4 + 11, 3 + H/2, 11, 0, 2*Math.PI); g.fill();
    g.font = mkFont(600, 12, "--f-body"); g.textAlign = "center"; g.textBaseline = "middle"; g.fillStyle = L.ld ? "#fff" : (dk ? "#C7C7CC" : "#6b6b70"); g.fillText(String(L.n), 2 + 4 + 11, 3 + H/2 + .5);
    g.font = f; g.textAlign = "left"; g.fillStyle = ink; g.fillText(t, 2 + 4 + 22 + 7, 3 + H/2 + .5);
    if(vw){ var x = 2 + 4 + 22 + 7 + tw + 7; g.fillStyle = L.ld ? "rgba(255,255,255,.4)" : "rgba(60,60,67,.2)"; g.fillRect(x, 3 + H/2 - 8, .8, 16);
      g.fillStyle = L.ld ? "#fff" : L.v ? ink : "#b0b0b5"; g.fillText(vs, x + 8, 3 + H/2 + .5); } }); }
function slotFit(sid){ var U = SLOTUI; if(!U || U.id!==sid || !map) return; var pts = slotAlts(sid).map(P).filter(hasLoc), ref = slotRef(sid); if(ref && hasLoc(ref)) pts.push(ref);
  if(!pts.length) return; if(desktop.matches){ fitPoints(pts, 1.2); return; }
  // eigene Ränder: oben unter Kopfleiste, unten über der Karte; rechts Platz für die Schilder (Name | Stimmen)
  var ins = insets(), Hh = map.getContainer().clientHeight, kt = $("kvTop"), ktb = kt && kt.getClientRects().length ? kt.getBoundingClientRect().bottom : 0, top = Math.max(ins.top, ktb) + 26, bot = ins.bottom + 26; if(Hh - top - bot < 110) bot = Math.max(ins.bottom, Hh - top - 110);
  var mnLa = 90, mxLa = -90, mnLo = 180, mxLo = -180; pts.forEach(function(p){ mnLa = Math.min(mnLa, +p.la); mxLa = Math.max(mxLa, +p.la); mnLo = Math.min(mnLo, +p.lo); mxLo = Math.max(mxLo, +p.lo); });
  try { map.fitBounds([[mnLo, mnLa], [mxLo, mxLa]], {padding:{top:top, bottom:bot, left:ins.left + 24, right:Math.max(ins.right, 150)}, maxZoom:zoomFor(1.2, (mnLa + mxLa)/2), bearing:map.getBearing(), duration:reduceMotion ? 0 : 600}); } catch(e){} }
/* ---------- Übernehmen-Seite (Variante 1 „Kompakte Auswahl“, Ferdinand 11.12.2026): zweiter Bereich von unten über der Karte ----------
   Alternativen nach Stimmen sortiert (meiste oben, Zahl sichtbar), führende vorausgewählt (Gleichstand: keine), Hinweis wer fehlt. */
var SLOTTK = null; // {sid, sel}
function slotTakeOpen(){ var U = SLOTUI, s = U && P(U.id); if(!s || isRO()) return; slotTakeFields(); var V = slotVoteState(s), pk = s.pick && dayOf(s.pick) ? rootOf(s.pick) : "";
  SLOTTK = {sid:s.id, sel:(V && V.msg && V.lead) || pk || ""}; slotTakeRender(); }
function slotTakeClose(){ SLOTTK = null; var el = $("plhTake"); if(el){ el.hidden = true; el.innerHTML = ""; } }
function slotTakeRows(s, V){ return slotAlts(s.id).map(function(a, i){ return {id:a, i:i, c:V && V.msg ? (V.who[a] || []).length : 0}; }).sort(function(x, y){ return y.c - x.c || x.i - y.i; }); }
// aus dem Reisechat: Seite gehört evtl. zu einer anderen Reise als der gewählten (K.lid)
function slotTakeRender(){ var K = SLOTTK; if(K && K.lid && K.lid!==S.cur && typeof rcWithTrip==="function"){ if(!S.trips[K.lid]) slotTakeClose(); else rcWithTrip(K.lid, slotTakeRender0); } else slotTakeRender0(); }
function slotTakeRender0(){ var K = SLOTTK, s = K && P(K.sid); if(!s || s.k!=="slot"){ slotTakeClose(); return; }
  var V = slotVoteState(s), me = acct.user && acct.user.uid, D = dayByKey(dayOf(s.id) || (s.pick && dayOf(s.pick))), tm = timeOf((s.pick && dayOf(s.pick)) ? s.pick : s.id), rows = slotTakeRows(s, V), vs = !!(V && V.msg);
  var el = buPop("plhTake", slotTakeClose), miss = vs ? V.mates.filter(function(u){ return !V.voted[u]; }) : [];
  var h = "<div class=\"pop-card plh-tk\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Übernehmen\">"+buHead("Übernehmen", "data-act=\"slottakex\"")+
    "<p class=\"plh-tks\">"+esc(s.n)+(D ? " · "+esc(D.lbl) : "")+(tm ? " · "+esc(tm) : "")+"</p><ul class=\"plh-isl plh-tkl\" role=\"radiogroup\" aria-label=\"Alternative\">"+rows.map(function(r){ var q = P(r.id), on = K.sel===r.id, w = vs ? V.who[r.id] || [] : [];
      return "<li><button type=\"button\" class=\"plh-tkr\" role=\"radio\" aria-checked=\""+on+"\" data-act=\"slottakesel\" data-pid=\""+r.id+"\"><span class=\"plh-tkt\"><b>"+esc(q.n)+(vs && V.lead===r.id ? "<em class=\"plh-best\">Meiste Stimmen</em>" : "")+"</b><small>"+(vs ? (r.c ? r.c+(r.c===1 ? " Stimme" : " Stimmen") : "Keine Stimme")+" · " : "")+slotAltSub(s.id, q, 1)+"</small></span>"+
        (w.length ? "<span class=\"plh-avs\" aria-hidden=\"true\">"+w.slice(0, 3).map(function(u){ return chAv(u, "ch-av xs"+(u===me ? " me" : "")); }).join("")+"</span>" : "")+"<span class=\"plh-tick"+(on ? " on" : "")+"\" aria-hidden=\"true\">"+(on ? ic("ok") : "")+"</span></button></li>"; }).join("")+"</ul>"+
    (vs && V.live ? "<p class=\"plh-tkn\">"+ic("info")+"<span>"+(miss.length ? esc(miss.map(function(u){ return u===me ? "Du" : chName(u); }).join(", "))+(miss.length===1 && miss[0]!==me ? " hat" : " haben")+" noch nicht abgestimmt. " : "")+"Übernehmen beendet die Abstimmung, im Reisechat erscheint eine Notiz.</span></p>" : "")+
    "<div class=\"plh-foot\"><button type=\"button\" class=\"plh-go\" data-act=\"slottakedo\""+(K.sel ? "" : " disabled")+">"+(K.sel ? "„"+esc(P(K.sel).n)+"“ übernehmen" : "Alternative wählen")+"</button></div></div>";
  buShow(el, h); }
function slotTakeDo(){ var K = SLOTTK; if(!K) return; var far = K.lid && K.lid!==S.cur && typeof rcWithTrip==="function";
  var r = far ? rcWithTrip(K.lid, slotTakeCore, true) : slotTakeCore(); if(!r) return;
  if(r.same){ slotTakeClose(); return; }
  if(!r.ok){ toast("Nicht übernommen", false); return; }
  toast(r.a+" statt „"+r.n+"“ eingeplant", !far); slotTakeClose(); if(SLOTUI) slotClose(); renderAll(); if(typeof chOpen!=="undefined" && chOpen && typeof renderChMsgs==="function") renderChMsgs(false); }
function slotTakeCore(){ var K = SLOTTK, s = K && P(K.sid); if(!s || s.k!=="slot" || !K.sel || !P(K.sel) || isRO()) return null; var aid = K.sel, V = slotVoteState(s), cur0 = s.pick && dayOf(s.pick) ? s.pick : "";
  if(cur0 && rootOf(cur0)===aid) return {same:true};
  var ok = cur0 ? slotSwap(cur0, aid) : slotPick(s.id, aid); if(!ok) return {ok:false};
  if(V && V.live && typeof rcSlotSys==="function") rcSlotSys({k:"slot", n:s.n, a:P(aid).n}, s.vote.m);
  return {ok:true, a:P(aid).n, n:s.n}; }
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
  if(isRO() && !/^(slotopen|slotclose|slotaltcard|slotchat|slottakex)$/.test(act) && !(SLOTTK && SLOTTK.lid && /^slottake(sel|do)$/.test(act))) return;
  switch(act){
    case "slotnew": closeJpMore(); slotOpenNew(t.getAttribute("data-day") || cur); break;
    case "slotopen": slotOpen(rid); break;
    case "slotswapopen": var so = slotOf(rid); if(so) slotOpen(so.id); break;
    case "slotclose": slotTakeFields(); slotClose(); break;
    case "slotmore": slotTakeFields(); slotMoreMenu(t); break;
    case "slotedit": closeJpMore(); slotTakeFields(); if(SLOTUI){ SLOTUI.edit = !SLOTUI.edit; slotRender(); } break;
    case "slotchat": closeJpMore(); slotTakeFields(); slotClose(); rcOpen(S.cur); break;
    case "slotvote": slotVote(pid); break;
    case "slotaltcard": slotAltCard(pid); break;
    case "slotmu": if(U){ U.mu = U.mu===false; slotRender(); } break;
    case "slotvotestart": slotTakeFields(); slotVoteStart(); break;
    case "slottake": slotTakeOpen(); break;
    case "slottakex": slotTakeClose(); break;
    case "slottakesel": if(SLOTTK){ SLOTTK.sel = pid; slotTakeRender(); } break;
    case "slottakedo": slotTakeDo(); break;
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
    case "slotback": closeJpMore(); var bk = slotBack(pid); if(bk){ toast("Wieder Platzhalter „"+P(bk).n+"“", true); renderAll(); slotRender(); } break;
    case "slotdel": closeJpMore(); var dn = U.id; askConfirm("„"+P(dn).n+"“ löschen?", "Die Orte bleiben gemerkt.", "Löschen", function(){ slotDel(dn); slotClose(); renderAll(); }); break;
    case "slotdelsw": slotDel(rid); renderAll(); break;
    case "slotsearch": slotTakeFields(); SLOTADD = U.id; slotClose(); srch.src = "neu"; lsSet("rp-sr-src", "neu"); openSearch(true); toast("Ort suchen und „Merken“ tippen – er wird Alternative", false); break;
    case "slotmap": slotTakeFields(); SLOTADD = ""; slotClose(); setSheet("min"); if(!layers.wish){ layers.wish = true; } scheduleOverlay(); toast("Ort auf der Karte antippen, dann im Menü „Als Alternative für …“", false); break;
    case "slotfor": slotToggleAlt(t.getAttribute("data-sid"), pid); closeJpMore(); renderSheet(); scheduleOverlay();
      toast(slotAlts(t.getAttribute("data-sid")).indexOf(pid) > -1 ? P(pid).n+" ist Alternative für „"+P(t.getAttribute("data-sid")).n+"“" : P(pid).n+" ist keine Alternative mehr", false); break;
    case "slotformenu": // Ort-Menü schließt sich nach dem Tipp – Auswahl danach an derselben Stelle öffnen
      var rr = t.getBoundingClientRect(), fp = pid || sel; setTimeout(function(){ slotForMenu({getBoundingClientRect:function(){ return rr; }}, fp); }, 30); break;
  }
});
