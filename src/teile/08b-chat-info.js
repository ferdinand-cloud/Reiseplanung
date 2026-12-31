/* ---------- Chat-Info (Ferdinand 07.12.2026, Entwurf M2): Tipp auf Bild/Name im Chatkopf öffnet eine Seite von rechts.
   Oben weich unscharf das Profilbild, Bild + Name mittig, vier Kreise (Suchen, Profil bzw. Gruppe, Favorit an/aus – seit 20.12.2026 statt Orte-Karte, Stumm),
   darunter Inseln: Fotos · Orte · Links · Tage (je mit Anzahl → Seite „Geteilt“ mit Reitern), Gemeinsame Reisen + Abstimmungen,
   Chat leeren + Chat löschen. Gilt für Einzel- und Gruppenchats.
   Felder im Chat-Dokument (je Person, bestehende Regeln erlauben sie): mute.{uid} = true (keine Hinweise),
   clr.{uid} = Zeitpunkt (ältere Nachrichten nur für mich ausgeblendet), del.{uid} = Zeitpunkt (Chat aus meiner Liste, bis eine neue Nachricht kommt).
   Suche im Chat: Feld ersetzt den Kopf, Trefferliste (neueste zuerst); Antippen springt hin, unten „k von n“ mit Pfeilen. ---------- */
Object.assign(IC, {
  search:"<circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/>",
  user:"<circle cx=\"10\" cy=\"6.8\" r=\"3.2\"/><path d=\"M3.8 17c.7-3.2 3.2-5.2 6.2-5.2s5.5 2 6.2 5.2\"/>",
  mute:"<path d=\"M5 13.5V9.5a5 5 0 0 1 8-4M15 9.5v4l1.3 1.7H7\"/><path d=\"M8.3 17.3a1.8 1.8 0 0 0 3.4 0M3.5 3.5l13 13\"/>",
  bell:"<path d=\"M5 13.5V9.5a5 5 0 0 1 10 0v4l1.3 1.7H3.7z\"/><path d=\"M8.3 17.3a1.8 1.8 0 0 0 3.4 0\"/>",
  link:"<path d=\"M8.5 11.5a3.3 3.3 0 0 0 4.7 0l2.5-2.5a3.3 3.3 0 0 0-4.7-4.7l-.8.8\"/><path d=\"M11.5 8.5a3.3 3.3 0 0 0-4.7 0l-2.5 2.5a3.3 3.3 0 0 0 4.7 4.7l.8-.8\"/>",
  broom:"<path d=\"M12 3 8.3 9M6 9.5h6l2 7H4z\"/><path d=\"M7.5 13.5v3M10.5 13.5v3\"/>",
  up:"<path d=\"M5 12.5 10 7.5l5 5\"/>", down:"<path d=\"M5 7.5l5 5 5-5\"/>", list:"<path d=\"M7.5 5.5h9M7.5 10h9M7.5 14.5h9\"/><circle cx=\"3.8\" cy=\"5.5\" r=\".6\"/><circle cx=\"3.8\" cy=\"10\" r=\".6\"/><circle cx=\"3.8\" cy=\"14.5\" r=\".6\"/>",
  chev:"<path d=\"M8 5l5 5-5 5\"/>",
  calsrch:"<path d=\"M16 9V6.5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h4\"/><path d=\"M3 8.5h13M7 3v3M12 3v3\"/><circle cx=\"14.2\" cy=\"14.2\" r=\"2.6\"/><path d=\"m16.1 16.1 1.7 1.7\"/>"
});
var CHI = null;   // {cid, v:"info"|"shared"|"trips"|"polls", tab:"ph"|"pl"|"ln"|"dy"}
function chMe(){ return acct.user && acct.user.uid; }
// privat in chcfg (08f-chat-privat.js), bis zur Übernahme auch noch alte Einträge im Chat-Dokument
function chMuted(c){ var p = cfgGet(c, "mute"); return p!==undefined ? !!p : !!cfgOld(c, "mute"); }
function chClrAt(c){ return Math.max(cfgGet(c, "clr") || 0, cfgOld(c, "clr") || 0); }
function chDelHid(c){ var d = Math.max(cfgGet(c, "del") || 0, cfgOld(c, "del") || 0); return !!d && ((c.last||{}).at||0) <= d; }
function chiMsgs(){ var hid = chHidden(); return chMsgs.filter(function(m){ return !hid[m.id] && !m.sys; }); }
function chiWho(m){ return m.from===chMe() ? "von dir" : "von "+chName(m.from); }
function chiPhotos(){ var out = []; chiMsgs().forEach(function(m){
    if(m.al) m.al.forEach(function(it, i){ out.push({m:m, i:i, th:it.th}); });
    if(m.photo) out.push({m:m, ph:m.photo}); }); return out.reverse(); }
var CHURL = /https?:\/\/[^\s<>"']+/g;
function chiLinks(){ var out = []; chiMsgs().slice().reverse().forEach(function(m){ (String(m.t||"").match(CHURL) || []).forEach(function(u){ out.push({m:m, u:u.replace(/[.,;:!?)]+$/, "")}); }); }); return out; }
function chiDays(){ return chiMsgs().filter(function(m){ return m.day && m.day.st; }).reverse(); }
function chiPolls(){ return chiMsgs().filter(function(m){ return m.poll; }).reverse(); }
function chiMembers(c){ var me = chMe(); return c.grp ? (c.members||[]).filter(function(u){ return u!==me; }) : [chPartner(c.id)]; }
// Gemeinsame Reisen: alle anderen Mitglieder sind Mitreisende oder Beobachter derselben Reise (Reisechat: seine Reise)
function chiTrips(c){ if(c.trip){ var lid = rcLocal(c.trip); return lid ? [lid] : []; } var us = chiMembers(c).filter(Boolean); if(!us.length) return [];
  return Object.keys(S.trips).filter(function(id){ var t = S.trips[id]; if(!t || t.ziel || t.del) return false; var m = META[gidFor(id)] || {}, all = m.members || [];
    return us.every(function(u){ return all.indexOf(u) > -1; }); }); }
function chiDomain(u){ try { return new URL(u).hostname.replace(/^www\./, ""); } catch(e){ return u; } }
function chiRow(icn, label, val, act, attrs, cls){ return "<button type=\"button\" class=\"chi-row"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\""+(attrs||"")+"><span class=\"chi-ri\">"+ic(icn)+"</span><span class=\"chi-rt\">"+label+"</span>"+
  (cls==="del" ? "" : "<span class=\"chi-rv\">"+(val!=null ? esc(String(val)) : "")+ic("chev")+"</span>")+"</button>"; }
function chiBg(c){ var u = c.grp ? "" : chPartner(c.id), p = u && CHPROF[u], ph = p && p.photo ? spSrc(p.photo) : "";
  if(spIs(ph)){ spUrl(ph).then(function(){ if(CHI && CHI.cid===c.id && typeof chiRender==="function") chiRender(); }, function(){}); return ""; } return ph; }
function chiInfoHTML(){ var c = CH.byId[CHI.cid] || {id:CHI.cid, members:[]}, grp = chIsGrp(CHI.cid), u = grp ? "" : chPartner(CHI.cid), nm = grp ? chGrpName(c) : chName(u);
  var trips = chiTrips(c), polls = chiPolls(), open = polls.filter(function(m){ return !m.poll.end; }).length, mu = chMuted(c), bg = chiBg(c);
  // Reisechat (Ferdinand 16.12.2026, Vorschlag A): Kreise Karte · Planer · Suchen · Stumm, Zeitraum im Untertitel, Reiseseite/Heute im Plan
  var rt = c.trip ? rcLocal(c.trip) : "", rtt = rt && S.trips[rt], rnow = rtt && tripStatus(rtt)==="now", nm0 = (c.members||[]).length;
  var sub = c.trip ? ["Reisechat", rtt ? rangeLabel(rtt.start, rtt.end) : "", nm0===1 ? "1 Mitreisender" : nm0+" Mitreisende"].filter(Boolean).join(" · ") : grp ? nm0+(nm0===1 ? " Mitglied" : " Mitglieder") : (trips.length ? trips.length+(trips.length===1 ? " gemeinsame Reise" : " gemeinsame Reisen") : frStLbl(frState(u)));
  var cir = function(icn, label, act, on){ return "<button type=\"button\" class=\"chi-c"+(on ? " on" : "")+"\" data-act=\""+act+"\"><span>"+ic(icn)+"</span>"+esc(label)+"</button>"; };
  return "<div class=\"chi-bg"+(bg ? "" : " none")+"\""+(bg ? " style=\"--chibg:url('"+imgQ(bg.replace(/'/g, "%27"))+"')\"" : " style=\"--avh:"+chHue(u || CHI.cid)+"\"")+" aria-hidden=\"true\"></div>"+
    "<div class=\"chi-top\"><button type=\"button\" class=\"chi-x\" data-act=\"chiback\" aria-label=\"Zurück zum Chat\">"+ic("back")+"</button></div>"+
    "<div class=\"chi-hd\">"+(grp ? "<span class=\"chi-gp\">"+chGrpAv(c, "chi-av")+"<button type=\"button\" class=\"chi-gpb\" data-act=\"chgrppic\" aria-label=\"Gruppenbild ändern\">"+ic("camera")+"</button></span>" : "<span class=\"pfo-lk\""+pfoA(u)+">"+chAv(u, "chi-av")+"</span>")+"<b class=\"chi-nm\">"+esc(nm)+"</b><small>"+esc(sub)+"</small></div>"+
    "<div class=\"chi-cs\">"+(rtt ? cir("map", "Karte", "chitripmap")+cir("cal", "Planer", "chitripplan") : "")+cir("search", "Suchen", "chisearch")+(grp ? "" : cir("user", "Profil", "chiprof"))+(c.trip ? "" : cir("star", "Favorit", "chifav", chFav(c)))+cir(mu ? "mute" : "bell", mu ? "Stumm" : "Stumm", "chimute", mu)+"</div>"+
    "<div class=\"chi-isl\">"+chiRow("camera", "Fotos", chiPhotos().length, "chishared", " data-tab=\"ph\"")+chiRow("pin", "Orte", chPlsList().length, "chishared", " data-tab=\"pl\"")+
      chiRow("link", "Links", chiLinks().length, "chishared", " data-tab=\"ln\"")+chiRow("cal", "Tage", chiDays().length, "chishared", " data-tab=\"dy\"")+chiRow("star", "Markierte Nachrichten", chiStarList().length, "chistar")+"</div>"+
    "<div class=\"chi-isl\">"+chiRow("brush", "Chat-Design", chLookName(chLook(CHI.cid)), "chilook")+"</div>"+
    (rtt ? "<div class=\"chi-isl\">"+chiRow("trip", "Reiseseite", rtt.name || "Reise", "chitrippage")+(rnow ? chiRow("sun", "Heute im Plan", null, "chitriptoday") : "")+"</div>" : "")+
    "<div class=\"chi-isl\">"+(c.trip ? "" : chiRow("trip", "Gemeinsame Reisen", trips.length, "chitrips"))+chiRow("poll", "Abstimmungen", open ? open+" offen" : polls.length, "chipolls")+"</div>"+
    (grp ? chiGrpHTML(c) : "")+
    // Gruppe: „Gruppe verlassen“ rot unten statt „Chat löschen“ (wie WhatsApp); Reisechat verlässt man mit der Reise
    "<div class=\"chi-isl\">"+chiRow("broom", "Chat leeren", null, "chiclear")+(grp && !c.trip ? chiRow("close", "Gruppe verlassen", null, "chgrpleave", "", "del") : chiRow("del", "Chat löschen", null, "chidel", "", "del"))+"</div>"; }
/* Gruppen-Info direkt auf der Info-Seite (Ferdinand 08.12.2026, statt eigenem Fenster „Gruppe“): Name ändern, Mitglieder (antippen = Profil),
   Admin fügt hinzu/entfernt. Verlässt der Admin die Gruppe, wird das am längsten dabei gewesene Mitglied Admin (chGrpLeave). */
function chiGrpHTML(c){ var me = chMe(), adm = !c.trip && c.admin===me, ms = (c.members||[]).slice().sort(function(a, b){ return (b===c.admin && !c.trip) - (a===c.admin && !c.trip) || (b===me) - (a===me) || String(chName(a)).localeCompare(chName(b)); });
  return "<div class=\"chi-isl chi-grpn\"><form class=\"ch-grpn\" id=\"chGrpRenF\"><input type=\"text\" id=\"chGrpRen\" class=\"poll-q\" maxlength=\"60\" placeholder=\""+esc(c.trip ? rcTripName(c) : "Name der Gruppe")+"\" value=\""+esc(c.name||"")+"\" aria-label=\"Name der Gruppe\" enterkeyhint=\"done\"><button type=\"button\" class=\"btn g s\" data-act=\"chgrpren\">Speichern</button></form></div>"+
    "<p class=\"chi-lbl\">"+ms.length+(c.trip ? " Mitreisende" : ms.length===1 ? " Mitglied" : " Mitglieder")+"</p><div class=\"chi-isl chi-mems\">"+
    (adm && ms.length < CHGMAX ? chiRow("useradd", "Mitglied hinzufügen", null, "chgrpadd", "", "add") : "")+
    ms.map(function(u){ return "<div class=\"chi-row chi-mem\""+(u===me ? "" : pfoA(u))+">"+chAv(u, "chi-ri chi-mav")+"<span class=\"chi-rt\">"+esc(u===me ? "Du" : chName(u))+(u===c.admin && !c.trip ? "<small>Admin</small>" : "")+"</span>"+
      (adm && u!==me ? "<button type=\"button\" class=\"ch-grprm\" data-act=\"chgrprm\" data-uid=\""+esc(u)+"\" aria-label=\""+esc(chName(u))+" entfernen\">"+ic("close")+"</button>" : "")+"</div>"; }).join("")+"</div>"+
    (c.trip ? "<p class=\"note rc-note chi-note\">Alle Mitreisenden von „"+esc(rcTripName(c))+"“ sind automatisch dabei. Wer die Reise verlässt, ist auch hier raus. Beobachter sind nicht im Reisechat.</p>" : ""); }
function chiSubHead(title){ return "<div class=\"chi-top\"><button type=\"button\" class=\"chi-x\" data-act=\"chiup\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">"+esc(title)+"</b><span class=\"chi-sp\"></span></div>"; }
function chiEmpty(t){ return "<p class=\"note chi-none\">"+esc(t)+"</p>"; }
function chiSharedHTML(){ var c = CH.byId[CHI.cid] || {id:CHI.cid}, grp = chIsGrp(CHI.cid), nm = grp ? chGrpName(c) : chName(chPartner(CHI.cid));
  var P0 = chiPhotos(), L = chPlsList(), K = chiLinks(), D = chiDays(), tab = CHI.tab || "ph", body = "";
  var seg = function(k, label, n){ return "<button type=\"button\" class=\"chi-sg"+(tab===k ? " on" : "")+"\" data-act=\"chitab\" data-tab=\""+k+"\" aria-pressed=\""+(tab===k)+"\">"+label+" "+n+"</button>"; };
  if(tab==="ph") body = P0.length ? "<div class=\"chi-grid\">"+P0.map(function(x){ var k = esc(x.m.id);
      if(x.th) return "<button type=\"button\" class=\"chi-gc\" data-act=\"chalv\" data-k=\""+k+"\" data-i=\""+x.i+"\" aria-label=\"Foto ansehen\"><img src=\""+imgQ(x.th)+"\" alt=\"\"></button>";
      return "<button type=\"button\" class=\"chi-gc\" data-act=\"chphfull\" data-k=\""+k+"\" aria-label=\"Foto ansehen\">"+(x.ph.th ? "<img src=\""+imgQ(x.ph.th)+"\" alt=\"\">" : x.ph.ph ? "<img data-ph=\""+esc(x.ph.ph)+"\" alt=\"\">" : ic("camera"))+"</button>"; }).join("")+"</div>" : chiEmpty("Noch keine Fotos geteilt.");
  else if(tab==="pl") body = L.length ? "<div class=\"chi-isl\">"+L.map(function(x, i){ var inT = chMatch(x.pl);
      return "<button type=\"button\" class=\"chi-row\" data-act=\"chplsgo\" data-k=\""+esc(x.key)+"\"><span class=\"chi-ri n\">"+(i+1)+"</span><span class=\"chi-rt\">"+esc(x.pl.n)+"<small>"+esc(chiWho({from:x.from})+" · "+chTime(x.at))+(inT ? " · in deiner Reise" : "")+"</small></span><span class=\"chi-rv\">"+ic("chev")+"</span></button>"; }).join("")+"</div>" : chiEmpty("Noch keine Orte geteilt.");
  else if(tab==="ln") body = K.length ? "<div class=\"chi-isl\">"+K.map(function(x){ return "<a class=\"chi-row\" href=\""+esc(x.u)+"\" target=\"_blank\" rel=\"noopener noreferrer\"><span class=\"chi-ri\">"+ic("link")+"</span><span class=\"chi-rt\">"+esc(chiDomain(x.u))+"<small>"+esc(chiWho(x.m)+" · "+chTime(x.m.at))+"</small></span><span class=\"chi-rv\">"+ic("ext")+"</span></a>"; }).join("")+"</div>" : chiEmpty("Noch keine Links geteilt.");
  else body = D.length ? "<div class=\"chi-isl\">"+D.map(function(m){ var d = m.day; return "<button type=\"button\" class=\"chi-row\" data-act=\"chijump\" data-k=\""+esc(m.id)+"\"><span class=\"chi-ri\">"+ic("cal")+"</span><span class=\"chi-rt\">Tag "+esc(String(d.dn||""))+(d.dt ? " · "+esc(d.dt) : "")+"<small>"+esc([d.trip, d.st.length+" Stopps", chiWho(m), chTime(m.at)].filter(Boolean).join(" · "))+"</small></span><span class=\"chi-rv\">"+ic("chev")+"</span></button>"; }).join("")+"</div>" : chiEmpty("Noch keine Tage geteilt.");
  // Kopf, Reiter und (bei Orte) Karte bleiben oben stehen, nur die Liste scrollt (Ferdinand 07.12.2026)
  return "<div class=\"chi-stick\">"+chiSubHead("Geteilt mit "+nm)+"<div class=\"chi-seg\">"+seg("ph", "Fotos", P0.length)+seg("pl", "Orte", L.length)+seg("ln", "Links", K.length)+seg("dy", "Tage", D.length)+"</div>"+
    (tab==="pl" && L.length ? "<div class=\"chi-map\" id=\"chiMap\"></div>" : "")+"</div>"+body; }
function chiTripsHTML(){ var c = CH.byId[CHI.cid] || {id:CHI.cid}, L = chiTrips(c);
  return chiSubHead("Gemeinsame Reisen")+(L.length ? "<div class=\"chi-isl\">"+L.map(function(id){ var t = S.trips[id];
    return "<button type=\"button\" class=\"chi-row\" data-act=\"chitrip\" data-trip=\""+esc(id)+"\"><span class=\"chi-ri\">"+ic("trip")+"</span><span class=\"chi-rt\">"+esc(t.name||"Reise")+"<small>"+esc([rangeLabel(t.start, t.end), isViewerOf(id) ? "beobachtet" : ""].filter(Boolean).join(" · "))+"</small></span><span class=\"chi-rv\">"+ic("chev")+"</span></button>"; }).join("")+"</div>"
    : chiEmpty("Ihr seid noch auf keiner gemeinsamen Reise.")); }
function chiPollsHTML(){ var L = chiPolls();
  return chiSubHead("Abstimmungen")+(L.length ? "<div class=\"chi-isl\">"+L.map(function(m){ var n = Object.keys(m.pv||{}).length;
    return "<button type=\"button\" class=\"chi-row\" data-act=\"chijump\" data-k=\""+esc(m.id)+"\"><span class=\"chi-ri\">"+ic("poll")+"</span><span class=\"chi-rt\">"+esc(m.poll.q||"Abstimmung")+"<small>"+esc([m.poll.end ? "beendet" : "offen", n===1 ? "1 Stimme" : n+" Stimmen", chTime(m.at)].join(" · "))+"</small></span><span class=\"chi-rv\">"+ic("chev")+"</span></button>"; }).join("")+"</div>"
    : chiEmpty("In diesem Chat gab es noch keine Abstimmung.")); }
function chiRender(){ var el = $("chInfo"); if(!el || !CHI) return; chPlsStop();
  el.className = "chi"+(CHI.v==="info" ? " main" : "")+(el.classList.contains("on") ? " on" : "");
  el.innerHTML = "<div class=\"chi-in\">"+(CHI.v==="rdinfo" ? rdInfoHTML(CHI.mid) : CHI.v==="shared" ? chiSharedHTML() : CHI.v==="star" ? chiStarHTML() : CHI.v==="look" ? chiLookHTML() : CHI.v==="trips" ? chiTripsHTML() : CHI.v==="polls" ? chiPollsHTML() : chiInfoHTML())+"</div>";
  fillPhotos(el); if(CHI.v==="shared" && CHI.tab==="pl") chiMap(); }
function chiMap(){ var el = $("chiMap"), L = chPlsList(); if(!el || !window.maplibregl || !L.length) return;
  var b = new maplibregl.LngLatBounds(); L.forEach(function(x){ b.extend([x.pl.lo, x.pl.la]); });
  try { var m = CHPLS.map = mapDarkOn(new maplibregl.Map({container:el, style:STYLE_URL, bounds:b, fitBoundsOptions:{padding:40, maxZoom:15}, attributionControl:false, dragRotate:false, touchPitch:false, pitchWithRotate:false, maxPitch:0, fadeDuration:0, maxTileCacheSize:40, pixelRatio:Math.min(2, window.devicePixelRatio || 1)}));
    L.forEach(function(x, i){ var e = document.createElement("button"); e.type = "button"; e.className = "ch-plsmk chi-mk"; e.textContent = i+1; e.setAttribute("aria-label", x.pl.n);
      e.addEventListener("click", function(ev){ ev.stopPropagation(); var r = document.querySelector("#chInfo [data-k=\""+x.key+"\"]"); if(r){ r.scrollIntoView({block:"nearest", behavior:reduceMotion ? "auto" : "smooth"}); r.classList.remove("hl"); void r.offsetWidth; r.classList.add("hl"); } });
      CHPLS.mks.push(new maplibregl.Marker({element:e}).setLngLat([x.pl.lo, x.pl.la]).addTo(m)); });
  } catch(e){ el.remove(); } }
function chiOpen(){ if(!chOpen || chNewOn) return; var el = $("chInfo"); if(!el){ el = document.createElement("div"); el.id = "chInfo"; document.body.appendChild(el); }
  if(document.activeElement && document.activeElement.blur) document.activeElement.blur();
  CHI = {cid:chOpen, v:"info", tab:"ph"}; el.hidden = false; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Chat-Info"); chiRender(); el.scrollTop = 0;
  clearTimeout(el.__t); void el.offsetWidth; el.classList.add("on"); }
function chiClose(now){ var el = $("chInfo"); chPlsStop(); if(!CHI && (!el || el.hidden)) return; CHI = null; if(!el) return; el.classList.remove("on"); clearTimeout(el.__t);
  if(now || reduceMotion) { el.hidden = true; el.innerHTML = ""; return; } el.__t = setTimeout(function(){ if(!CHI){ el.hidden = true; el.innerHTML = ""; } }, 520); }
// Unterseiten (Geteilt, Reisen, Abstimmungen) schieben sich wie ein Chat von rechts herein und beim Zurück nach rechts weg (Ferdinand 07.12.2026);
// Reiter innerhalb von „Geteilt“ wechseln ohne Bewegung. Die alte Seite liegt kurz als Kopie darunter bzw. darüber.
function chiGo(v, tab){ if(!CHI) return; var el = $("chInfo"), from = CHI.v, dir = !el || reduceMotion || from===v ? 0 : v==="info" ? -1 : from==="info" ? 1 : 0, gh = null;
  if(dir){ var old = el.querySelector(".chi-in"), sc = el.scrollTop; gh = document.createElement("div"); gh.className = "chi on chi-gh "+(dir > 0 ? "under" : "over"); gh.setAttribute("aria-hidden", "true");
    if(old){ old.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); gh.appendChild(old); } document.body.appendChild(gh); gh.scrollTop = sc; }
  CHI.v = v; if(tab) CHI.tab = tab; chiRender(); if(el) el.scrollTop = 0;
  if(gh){ el.classList.remove("chi-fwd"); void el.offsetWidth; if(dir > 0) el.classList.add("chi-fwd"); else gh.classList.add("out");
    clearTimeout(chiGo.t); chiGo.t = setTimeout(function(){ el.classList.remove("chi-fwd"); document.querySelectorAll(".chi-gh").forEach(function(g){ g.remove(); }); }, 540); } }
// neu zeichnen, ohne dass Scrollstand oder ein gerade bearbeiteter Gruppenname verloren gehen
function chiUpd(){ var el = $("chInfo"); if(!(CHI && el && CHI.cid===chOpen && CHI.v!=="shared")) return; var f = document.activeElement; if(f && f.id==="chGrpRen" && el.contains(f)) return;
  var sc = el.scrollTop; chiRender(); el.scrollTop = sc; }
function chiJump(mid){ chiClose(true); setTimeout(function(){ chReJump(mid); }, 30); }
function chiTrip(id){ chiClose(true); closeChPage(); if(!S.trips[id]) return; if(id!==S.cur){ grpSel = ""; S.cur = id; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); } }
/* Reisechat-Info: Karte (laufend am heutigen Tag), Planer, Reiseseite, Heute im Plan – Chat und Info schließen, dann wie die Reiseseite (rspAct) */
function chiTripGo(how){ var c = CHI && CH.byId[CHI.cid], id = c && c.trip ? rcLocal(c.trip) : "", t = id && S.trips[id]; if(!t) return;
  var dk = how==="today" || (how==="map" && tripStatus(t)==="now") ? todayKey() : "";
  chiClose(true); closeChPage();
  if(how==="plan"){ tripSwitch(id); plOpen("plan"); return; }
  if(how==="page"){ rspOpen(id); return; }
  tripSwitch(id); if(dk && dayByKey(dk)){ cur = dk; tab = "day"; renderAll(); } fitDay(); }
function chiMute(){ chMuteSet(CH.byId[CHI && CHI.cid], null, chiRender); }
/* Stumm an/aus (on = null: umschalten); done = Ansicht neu zeichnen */
function chMuteSet(c, on, done){ var me = chMe(); if(!me || !c || !fbDb) return; if(on == null) on = !chMuted(c);
  var o = {}; o["mute."+me] = on; if(c.mute && c.mute[me]!==undefined){ c.mute = Object.assign({}, c.mute); c.mute[me] = on; }
  var pr = cfgSet(c.id, {mute:on}, o); if(done) done();
  toast(on ? "Stumm: keine Hinweise mehr für diesen Chat" : "Hinweise für diesen Chat wieder an", false);
  pr.catch(function(){ var p = CFG[c.id]; if(p) p.mute = !on; if(c.mute && c.mute[me]!==undefined) c.mute[me] = !on; chiUpd(); if(done) done(); toast("Ändern fehlgeschlagen", false); }); }
function chiClear(del){ var me = chMe(), cid = CHI && CHI.cid, c = CH.byId[cid]; if(!me || !c || !fbDb) return;
  askConfirm(del ? "Chat löschen?" : "Chat leeren?", del ? "Der Chat verschwindet aus deiner Liste, alle Nachrichten nur für dich. Schreibt jemand neu, taucht er wieder auf." : "Alle bisherigen Nachrichten verschwinden nur für dich. Neue Nachrichten siehst du wie gewohnt.", del ? "Löschen" : "Leeren", function(){
    var now = Date.now(), o = {}, p = {clr:now}; o["clr."+me] = now;
    if(del){ o["del."+me] = now; p.del = now; }
    cfgSet(cid, p, o).catch(function(){ toast(del ? "Löschen fehlgeschlagen" : "Leeren fehlgeschlagen", false); });
    if(del){ chiClose(true); chBackToList(); renderCh(); toast("Chat gelöscht", false); }
    else { chMetaUpd.sig = ""; chMetaUpd(); chiRender(); toast("Chat geleert", false); } }); }

/* ---------- Suche im Chat ---------- */
var CHS = null;   // {q, hits:[Nachricht, neueste zuerst], i}
/* Suche im Chat wie WhatsApp (Ferdinand 20.12.2026, IMG_3564): kein eigenes Fenster/keine Trefferliste. Oben Suchfeld + × statt Kopf,
   unten über der Tastatur ↑/↓-Kapsel (älterer/neuerer Treffer) und Kalender (zum Tag springen). Suchen-Taste springt zum neuesten Treffer. */
function chsText(m){ return [m.t, m.poll && m.poll.q, m.poll && m.poll.o.map(function(o){ return o.t; }).join(" "), m.place && m.place.n, m.photo && m.photo.n, m.day && m.day.st.map(function(s){ return s.n; }).join(" "), m.doc && m.doc.n, m.ct && m.ct.n, m.trip && m.trip.n].filter(Boolean).join(" · "); }
function chsStart(){ if(!chOpen) return; chiClose(true); CHS = {q:"", hits:[], i:-1};
  var hd = document.querySelector("#chView .ch-head"); if(!hd) return; hd.classList.add("srch");
  hd.innerHTML = "<label class=\"chs-f\">"+ic("search")+"<input type=\"text\" id=\"chsIn\" class=\"chs-in\" placeholder=\"Suchen\" aria-label=\"Im Chat suchen\" autocomplete=\"off\" autocorrect=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label><button type=\"button\" class=\"chs-x\" data-act=\"chsx\" aria-label=\"Suche beenden\">"+ic("close")+"</button>";
  var cv = document.querySelector("#chView .ch-conv"); if(cv) cv.classList.add("chs-on");
  chsBar(); var i = $("chsIn"); if(i){ i.addEventListener("input", function(){ chsSet(i.value); });
    i.addEventListener("keydown", function(e){ if(e.key==="Enter"){ e.preventDefault(); chsBlur(i); if(CHS && CHS.hits.length) chsGo(0); } });
    try { i.focus({preventScroll:true}); } catch(e){ i.focus(); } }
  // ältere Nachrichten vom Gerät bzw. Server dazunehmen; ein schon gewählter Treffer bleibt gewählt (Ältere kommen nur hinten dazu)
  var cid = chOpen; chVsLoad(cid).then(function(){ if(!CHS || chOpen!==cid || !CHS.q.trim()) return; var h = CHS.hits[CHS.i], i = CHS.i, L = chsHits(CHS.q); CHS.hits = L; CHS.i = h && L[i] && L[i].id===h.id ? i : -1; chsBar(); }); }
// Treffer im ganzen Verlauf des offenen Chats, neueste zuerst
function chsHits(v){ var q = norm(v.trim()); return q ? chVsList(CH.byId[chOpen] || {id:chOpen}, chMsgs).filter(function(x){ return chVsHit(x, q); }).reverse() : []; }
/* Tastatur schließen, BEVOR der Verlauf springt: chVV setzt beim Schließen die Endlage und hob den Sprung sonst wieder auf – die Suchen-Taste
   blieb am Ende des Chats stehen (25.12.2026, wie beim Zitat) */
function chsBlur(i){ if(!i) return; try { i.blur(); } catch(x){} if(typeof chVV==="function") chVV(); }
function chsSet(v){ if(!CHS) return; CHS.q = v; CHS.hits = chsHits(v); CHS.i = -1; chsMarkOff(); chsBar(); }
function chsMarkOff(){ var box = $("chMsgs"); if(!box) return; box.querySelectorAll(".ch-msg.chs-cur").forEach(function(e){ e.classList.remove("chs-cur"); });
  box.querySelectorAll("mark.ch-hl").forEach(function(k){ var p = k.parentNode; while(k.firstChild) p.insertBefore(k.firstChild, k); p.removeChild(k); p.normalize(); }); }
/* Treffer zeigen: Rahmen um die Blase, Suchwort markieren – nur im Text, Foto, Zitat und Uhrzeit bleiben unberührt (vorher wurde der ganze
   Inhalt der Blase durch den Text ersetzt, seit alles in einer Blase steht verschwand dabei das Foto; 25.12.2026) */
function chsMark(){ var m = CHS && CHS.hits[CHS.i], q = CHS ? norm(CHS.q.trim()) : "", e = m && document.querySelector("#chMsgs .ch-msg[data-mid=\""+m.id+"\"]"); if(!e) return;
  e.classList.add("chs-cur"); if(!q) return;
  var w = document.createTreeWalker(e, NodeFilter.SHOW_TEXT), L = [], n; while((n = w.nextNode())) if(!n.parentNode.closest(".ch-rq,small,.ch-bt,svg")) L.push(n);
  L.forEach(function(x){ var i = norm(x.data).indexOf(q); if(i < 0 || i + q.length > x.data.length) return;
    var t = x.splitText(i); t.splitText(q.length); var k = document.createElement("mark"); k.className = "ch-hl"; t.parentNode.replaceChild(k, t); k.appendChild(t); }); }
// Leiste unten: ↑ älter · ↓ neuer in einer Kapsel, Mitte leise „2 von 5“, rechts Kalender (verstecktes Datumsfeld)
function chsBar(){ var cv = document.querySelector("#chView .ch-conv"), bar = $("chsBar"); if(!CHS || !cv) return;
  if(!bar){ bar = document.createElement("div"); bar.id = "chsBar"; bar.className = "chs-bar";
    bar.innerHTML = "<div class=\"chs-ud\"><button type=\"button\" class=\"chs-b\" data-act=\"chsnext\" data-d=\"1\" aria-label=\"Älterer Treffer\">"+ic("up")+"</button><button type=\"button\" class=\"chs-b\" data-act=\"chsnext\" data-d=\"-1\" aria-label=\"Neuerer Treffer\">"+ic("down")+"</button></div><span class=\"chs-n\"></span>"+
      "<label class=\"chs-cal\" aria-label=\"Nach Datum suchen\">"+ic("calsrch")+"<input type=\"date\" id=\"chsDate\" tabindex=\"-1\"></label>";
    cv.appendChild(bar); var d = bar.querySelector("#chsDate"); d.addEventListener("change", function(){ var v = d.value; if(!v) return; d.value = ""; chsDay(v); });   // danach leer: derselbe Tag springt beim zweiten Mal wieder (25.12.2026)
    // Kalender: Datumsauswahl direkt öffnen (Safari ab 16.4: showPicker), sonst wirkt der Tipp aufs unsichtbare Feld darüber
    bar.querySelector(".chs-cal").addEventListener("click", function(e){ if(e.target===d) return; e.preventDefault(); try { d.showPicker(); } catch(x){ d.focus(); d.click(); } }); }
  var n = CHS.hits.length, i = CHS.i, q = CHS.q.trim(), bs = bar.querySelectorAll(".chs-b");
  bs[0].disabled = !n || i >= n-1; bs[1].disabled = i <= 0;
  bar.querySelector(".chs-n").textContent = !q ? "" : !n ? "Keine Treffer" : i < 0 ? n+" Treffer" : (i+1)+" von "+n; }
function chsGo(i){ if(!CHS || !CHS.hits[i]) return; CHS.i = i;
  var m = CHS.hits[i]; chsMarkOff(); chReJump(m.id); chsMark();
  chsBar(); }
// Tipp in den Chat beendet die Suche (wie die Tastatur beim Schreiben, Ferdinand 20.12.2026); Blasen reagieren trotzdem
document.addEventListener("click", function(e){ if(!CHS || !e.target || !e.target.closest || !e.target.closest("#chMsgs")) return; chsEnd(); }, true);
// ↑ ohne gewählten Treffer = neuester Treffer
function chsStep(d){ if(!CHS || !CHS.hits.length) return; chsGo(CHS.i < 0 ? 0 : CHS.i + d); }
// Kalender: erste Nachricht ab diesem Tag (sonst die letzte davor)
function chsDay(v){ if(!v) return; var p = v.split("-"), t = new Date(+p[0], +p[1]-1, +p[2]).getTime(), L = chVsList(CH.byId[chOpen] || {id:chOpen}, chMsgs); if(!L.length) return;
  var m = null; for(var k = 0; k < L.length; k++){ if((L[k].at||0) >= t){ m = L[k]; break; } }
  if(!m){ m = L[L.length-1]; toast("Keine Nachrichten ab diesem Tag", false); }
  chsBlur($("chsIn")); chsMarkOff(); if(CHS) CHS.i = -1; chsBar(); chReJump(m.id); }
function chsEnd(silent){ if(!CHS) return;
  // erst die Tastatur wie beim Schreiben weich wegnehmen (chVV gleitet mit), dann Kopf/Leiste tauschen – sonst fiel der Chat
  // verspätet und ruckartig nach unten, weil das entfernte Feld die Tastatur erst später schloss (Ferdinand 20.12.2026)
  var si = $("chsIn"); if(si && document.activeElement===si){ try { si.blur(); } catch(x){} if(typeof chVV==="function") chVV(); }
  CHS = null; chsMarkOff(); var bar = $("chsBar"); if(bar) bar.remove();
  var cv = document.querySelector("#chView .ch-conv"); if(cv) cv.classList.remove("chs-on");
  if(silent) return; var hd = document.querySelector("#chView .ch-head"); if(hd){ hd.classList.remove("srch"); hd.innerHTML = chHeadIn(chOpen ? chPartner(chOpen) : ""); } }
/* Herunterziehen am oberen Rand (iOS federt die Seite nach): die ganze Seite darf mitgehen, die Kopfzeile mit Zurück-Knopf bleibt
   aber an ihrem Platz (Ferdinand 07.12.2026). Klebende Köpfe ganz oben im Inhalt werden um die negative Scrollhöhe gegengeschoben.
   Gilt für alle Seiten mit solchen Köpfen (Chat-Info, Profilseiten, Unterseiten, Bereiche mit .sh-head/.rc-bar …). */
var OVSTK = ".chi-top,.chi-stick,.rc-bar,.fr-head,.frp-h,.ls-head,.sh-head,.pl-head,.zhead";
/* Fehlerprotokoll 08.12.2026 „Kopfzeile wackelt beim Überscrollen“: Das Gegenschieben unten läuft im Skript, iOS bewegt den Inhalt beim
   Nachfedern aber schon vorher (Scrollen läuft außerhalb des Skripts) → der Kopf zuckte Bild für Bild hinterher. Darum federt ein
   Behälter mit festem Kopf oben gar nicht mehr nach (overscroll-behavior-y:none, Klasse ov-fest; die bekannten Seiten schon per CSS).
   Hier allgemein für alle weiteren: beim ersten Berühren wird der scrollende Behälter mit festem Kopf markiert. Das Gegenschieben bleibt
   nur als Rückfall für Geräte ohne overscroll-behavior (iOS < 16). */
function ovMark(c){ if(!c || c.nodeType!==1 || c.classList.contains("ov-fest") || c===document.body || c===document.documentElement) return;
  var cs = getComputedStyle(c); if(cs.overflowY!=="auto" && cs.overflowY!=="scroll") return;
  var cr = c.getBoundingClientRect(), st = Math.max(0, c.scrollTop);
  if([].some.call(c.querySelectorAll(OVSTK), function(x){ var p = getComputedStyle(x).position; if(p!=="sticky" && !(p==="absolute" && x.classList.contains("chi-top"))) return false; return x.getBoundingClientRect().top - cr.top + st < 6; })) c.classList.add("ov-fest"); }
document.addEventListener("touchstart", function(e){ for(var n = e.target; n && n.nodeType===1 && n!==document.body; n = n.parentElement) ovMark(n); }, {capture:true, passive:true});
document.addEventListener("scroll", function(e){ var c = e.target; if(!c || c.nodeType!==1) return; var st = c.scrollTop;
  if(st >= 0){ if(c.__ovs){ c.__ovs.forEach(function(x){ x.style.transform = x.__ovt || ""; }); c.__ovs = null; } return; }
  if(!c.__ovs){ var cr = c.getBoundingClientRect();
    c.__ovs = [].filter.call(c.querySelectorAll(OVSTK), function(x){ if(x.parentElement && x.parentElement.closest(".chi-stick") && x.classList.contains("chi-top")) return false;
      var cs = getComputedStyle(x); if(cs.position!=="sticky" && !(cs.position==="absolute" && x.classList.contains("chi-top"))) return false;   /* Reise-/Zielseite: Kopf liegt absolut im Titelbild */ var y = x.getBoundingClientRect().top - cr.top + st; return y < 6; });
    c.__ovs.forEach(function(x){ x.__ovt = x.style.transform || ""; }); }
  c.__ovs.forEach(function(x){ x.style.transform = "translate3d(0,"+st+"px,0)"; }); }, true);

/* ---------- Chat-Design je Chat (Ferdinand 08.12.2026, Entwurf A, „nur für mich“): Chat-Info › Chat-Design öffnet eine Seite von rechts
   mit Vorschau oben, Hintergrund (gedämpfte Pastelltöne, Nacht, eigenes Foto), Farbe der eigenen Sprechblasen, Muster, größere Schrift.
   Gespeichert je Person im Chat-Dokument: look.{uid} = {bg, me, pat, big} (bestehende Regeln erlauben eigene Felder wie mute.{uid}),
   zusätzlich lokal (rp-chlook) für sofortige Anzeige. Eigenes Foto nur auf diesem Gerät (rp-chbg-{Chat}), zu groß fürs Chat-Dokument. ---------- */
Object.assign(IC, { brush:"<path d=\"M16.5 3.5 9 11l1.8 1.8 7.5-7.5a1.3 1.3 0 0 0-1.8-1.8z\"/><path d=\"M8.3 12.2c-1.8 0-3 1.2-3 3 0 1-.6 1.6-1.8 1.8 1 .8 2.3 1 3.5 1 2 0 3.4-1.4 3.4-3.3z\"/>" });
var CHLBG = [{k:"", n:"Standard"}, {k:"meer", n:"Meer", c:"#E6EEF7"}, {k:"himmel", n:"Himmel", c:"#E1F0F6"}, {k:"minze", n:"Minze", c:"#E0F1EC"}, {k:"wald", n:"Wald", c:"#E5F0E8"}, {k:"zitrone", n:"Zitrone", c:"#F5F1DA"},
  {k:"sand", n:"Sand", c:"#F3ECE2"}, {k:"pfirsich", n:"Pfirsich", c:"#F8E6DB"}, {k:"rose", n:"Rosé", c:"#F6E3E4"}, {k:"abend", n:"Abend", c:"#F2E6EE"}, {k:"lavendel", n:"Lavendel", c:"#EAE6F5"}, {k:"stein", n:"Stein", c:"#ECEBE8"},
  {k:"nacht", n:"Nacht", c:"#2B2F38", dk:1}, {k:"schiefer", n:"Schiefer", c:"#34404F", dk:1}, {k:"tanne", n:"Tanne", c:"#25332D", dk:1}, {k:"foto", n:"Eigenes Foto"}];
var CHLME = [{k:"", n:"Blau", c:""}, {k:"meer", n:"Taubenblau", c:"#4E78B3"}, {k:"indigo", n:"Indigo", c:"#6470BE"}, {k:"petrol", n:"Petrol", c:"#398185"}, {k:"wald", n:"Salbei", c:"#557F6A"}, {k:"oliv", n:"Oliv", c:"#707B45"},
  {k:"senf", n:"Senf", c:"#917131"}, {k:"sand", n:"Terrakotta", c:"#9C6B49"}, {k:"koralle", n:"Koralle", c:"#B15F51"}, {k:"rose", n:"Rosé", c:"#A4637E"}, {k:"abend", n:"Flieder", c:"#8F6899"}, {k:"pflaume", n:"Pflaume", c:"#86557F"},
  {k:"grau", n:"Grau", c:"#73767E"}, {k:"graphit", n:"Graphit", c:"#3A3B40"}];
function chLkLoc(){ try { return JSON.parse(lsGet("rp-chlook") || "{}") || {}; } catch(e){ return {}; } }
function chLook(cid){ var c = CH.byId[cid] || {id:cid}, d = cfgGet(c, "look") || cfgOld(c, "look"), l = chLkLoc()[cid]; var o = d || l || {};
  return {bg:o.bg || "", me:o.me || "", pat:!!o.pat, big:!!o.big}; }
function chLkFind(L, k){ for(var i = 0; i < L.length; i++) if(L[i].k===k) return L[i]; return L[0]; }
/* Eigenes Foto: zusätzlich privat im Konto (chcfg/{uid}/c/{Chat}.bgph), weil es nur im localStorage nach dem Neuladen auf dem iPhone
   immer wieder fehlte (Ferdinand 08.12.2026). Konto zuerst, dann Gerät. Altes, nur lokales Foto wird einmal ins Konto übernommen. */
var CHLKUP = {}, CHLKMAX = 420000;
function chLkPhoto(cid){ var p = cid && CFG[cid]; return (p && p.bgph) || lsGet("rp-chbg-"+cid) || ""; }
function chLkPhUp(cid, d){ if(!cid || !d || !acct.user || !fbDb || CHLKUP[cid]===d) return Promise.resolve(); CHLKUP[cid] = d;
  return cfgSet(cid, {bgph:d}).catch(function(e){ delete CHLKUP[cid]; throw e; }); }
function chLkPhSync(cid){ if(!CFG_OK || !cid || CHLKUP[cid]) return; var p = CFG[cid] || {}, d = lsGet("rp-chbg-"+cid);
  if(d && !p.bgph && chLook(cid).bg==="foto") chLkPhUp(cid, d).catch(function(){}); }
function chLkVars(lk, cid){ var b = chLkFind(CHLBG, lk.bg), m = chLkFind(CHLME, lk.me), ph = lk.bg==="foto" ? chLkPhoto(cid) : "", st = "";
  if(b.c) st += "--chlbg:"+b.c+";"; if(ph) st += "--chlph:url('"+imgQ(ph.replace(/'/g, "%27"))+"');"; if(m.c) st += "--chlme:"+m.c+";"; return st; }
function chLkCls(lk, cid){ var ph = lk.bg==="foto" && chLkPhoto(cid);
  return [lk.bg && (lk.bg!=="foto" || ph) ? "chlk-bg" : "", chLkFind(CHLBG, lk.bg).dk ? "chlk-dk" : "", ph ? "chlk-ph" : "", lk.me ? "chlk-me" : "", lk.pat ? "chlk-pat" : "", lk.big ? "chlk-big" : ""].filter(Boolean); }
/* Eigenes Foto vorab dekodieren (beim Zeichnen der Übersicht), damit es beim Öffnen des Chats sofort im ersten Bild steht */
var CHLKIMG = {};
function chLkPre(){ (CH.list || []).forEach(function(c){ var lk = chLook(c.id), ph = lk.bg==="foto" ? chLkPhoto(c.id) : ""; if(ph) chLkPhSync(c.id);
  if(!ph){ delete CHLKIMG[c.id]; return; } if(CHLKIMG[c.id] && CHLKIMG[c.id].__s===ph.length) return;
  var im = new Image(); im.__s = ph.length; im.src = ph; if(im.decode) im.decode().catch(function(){}); CHLKIMG[c.id] = im; }); }
var CHLKC = ["chlk-bg", "chlk-dk", "chlk-ph", "chlk-me", "chlk-pat", "chlk-big"];
/* Auf den offenen Chat anwenden (nach jedem Neuaufbau und bei Änderung) */
function chLookApply(){ var el = $("chView"); if(!el) return; CHLKC.forEach(function(k){ el.classList.remove(k); }); ["--chlbg", "--chlph", "--chlme"].forEach(function(k){ el.style.removeProperty(k); });
  if(!chOpen || chNewOn || !el.classList.contains("conv")) return; var lk = chLook(chOpen); if(lk.bg==="foto") chLkPhSync(chOpen);
  chLkCls(lk, chOpen).forEach(function(k){ el.classList.add(k); }); var b = chLkFind(CHLBG, lk.bg), m = chLkFind(CHLME, lk.me), ph = lk.bg==="foto" ? chLkPhoto(chOpen) : "";
  if(b.c) el.style.setProperty("--chlbg", b.c); if(ph) el.style.setProperty("--chlph", "url('"+imgQ(ph.replace(/'/g, "%27"))+"')"); if(m.c) el.style.setProperty("--chlme", m.c); }
function chLookSet(patch){ var me = chMe(), cid = CHI && CHI.cid; if(!cid) return; var lk = Object.assign(chLook(cid), patch), def = !lk.bg && !lk.me && !lk.pat && !lk.big;
  var L = chLkLoc(); if(def) delete L[cid]; else L[cid] = lk; lsSet("rp-chlook", JSON.stringify(L));
  var c = CH.byId[cid]; if(c && me && c.look && c.look[me]!==undefined){ c.look = Object.assign({}, c.look); if(def) delete c.look[me]; else c.look[me] = lk; }
  if(c && me && fbDb){ var dv = def ? window.firebase.firestore.FieldValue.delete() : lk, o = {}; o["look."+me] = dv;
    cfgSet(cid, {look:dv}, o).catch(function(){ toast("Chat-Design nur auf diesem Gerät gespeichert", false); }); }
  chLookApply(); chiLookUpd(); }
function chLookName(lk){ var b = chLkFind(CHLBG, lk.bg); return lk.bg || lk.me || lk.pat || lk.big ? (lk.bg ? b.n : "Angepasst") : "Standard"; }
function chiLookHTML(){ var cid = CHI.cid, lk = chLook(cid), ph = chLkPhoto(cid);
  var sw = function(L, key){ return "<div class=\"chl-sw\" role=\"radiogroup\">"+L.map(function(x){ var on = lk[key]===x.k, isPh = key==="bg" && x.k==="foto";
    return "<button type=\"button\" class=\"chl-s"+(on ? " on" : "")+(isPh ? " ph" : "")+(x.k ? "" : " std")+"\" data-act=\""+(isPh ? "chlookph" : "chlook")+"\" data-f=\""+key+"\" data-k=\""+x.k+"\" role=\"radio\" aria-checked=\""+on+"\" aria-label=\""+esc(x.n)+"\" title=\""+esc(x.n)+"\""+
      " style=\""+(isPh && ph ? "background-image:url('"+imgQ(ph.replace(/'/g, "%27"))+"')" : x.c ? "background:"+x.c : key==="me" ? "background:var(--accent)" : "")+"\">"+(isPh && !ph ? ic("camera") : "")+"</button>"; }).join("")+"</div>"; };
  var tg = function(key, label){ return "<button type=\"button\" class=\"chi-row\" data-act=\"chlooktg\" data-f=\""+key+"\" role=\"switch\" aria-checked=\""+lk[key]+"\"><span class=\"chi-rt\">"+label+"</span><em class=\"sw-mini"+(lk[key] ? " on" : "")+"\" aria-hidden=\"true\"></em></button>"; };
  var cls = chLkCls(lk, cid).join(" "), st = chLkVars(lk, cid);
  return chiSubHead("Chat-Design")+
    "<div class=\"chl-pv "+cls+"\" style=\""+st+"\" aria-hidden=\"true\"><div class=\"ch-msg tail\"><div class=\"ch-bub\">Treffen wir uns am Hafen?</div></div><div class=\"ch-msg me tail\"><div class=\"ch-bub\">Ja, um 18 Uhr</div></div><div class=\"ch-msg tail\"><div class=\"ch-bub\">Perfekt, ich bring Pastéis mit</div></div></div>"+
    "<div class=\"chi-lb\">Hintergrund</div><div class=\"chi-isl chl-isl\">"+sw(CHLBG, "bg")+"</div><input type=\"file\" id=\"chlPhIn\" accept=\"image/*\" hidden>"+
    "<div class=\"chi-lb\">Meine Sprechblasen</div><div class=\"chi-isl chl-isl\">"+sw(CHLME, "me")+"</div>"+
    "<div class=\"chi-isl\">"+tg("pat", "Muster (leise)")+tg("big", "Größere Schrift")+"</div>"+
    "<p class=\"note chl-note\">Gilt nur für dich und nur für diesen Chat.</p>"+
    (lk.bg || lk.me || lk.pat || lk.big ? "<div class=\"chi-isl\"><button type=\"button\" class=\"chi-row del\" data-act=\"chlookreset\"><span class=\"chi-rt\">Auf Standard zurücksetzen</span></button></div>" : ""); }
function chiLookUpd(){ if(!CHI || CHI.v!=="look") return; var el = $("chInfo"), sc = el ? el.scrollTop : 0; chiRender(); if(el) el.scrollTop = sc; }
function chLookPhoto(){ var i = $("chlPhIn"); if(!i) return; var cid = CHI && CHI.cid;
  if(chLkPhoto(cid) && chLook(cid).bg!=="foto"){ chLookSet({bg:"foto"}); return; }
  i.onchange = function(){ var f = i.files && i.files[0]; if(!f) return; var r = new FileReader(); r.onload = function(){ var im = new Image(); im.onload = function(){
      var k = Math.min(1, 1100/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas"); c.width = Math.round(im.naturalWidth*k); c.height = Math.round(im.naturalHeight*k);
      c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); var d = c.toDataURL("image/jpeg", .74);
      // fürs Konto klein halten (Firestore-Dokument höchstens 1 MB, wird bei jeder Änderung der Chat-Einstellungen mitgeladen)
      for(var n = 0; d.length > CHLKMAX && n < 6; n++){ var w = Math.round(c.width*.82), h = Math.round(c.height*.82), c2 = document.createElement("canvas"); c2.width = w; c2.height = h;
        c2.getContext("2d").drawImage(c, 0, 0, w, h); c.width = c.height = 0; c = c2; d = c.toDataURL("image/jpeg", .7); }
      c.width = c.height = 0;
      var loc = lsSet("rp-chbg-"+cid, d); if(!loc) try { localStorage.removeItem("rp-chbg-"+cid); } catch(e){}
      chLkPhUp(cid, d).then(function(){}, function(){ if(!loc) toast("Foto konnte nicht gespeichert werden", false); else toast("Foto nur auf diesem Gerät gespeichert", false); });
      if(!loc && !acct.user){ toast("Foto zu groß für den Speicher", false); return; } chLookSet({bg:"foto"}); }; im.onerror = function(){ toast("Foto ließ sich nicht laden", false); }; im.src = r.result; }; r.readAsDataURL(f); };
  i.value = ""; i.click(); }
