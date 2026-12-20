/* ---------- Reiseseite (Ferdinand 07.12.2026, Vorschlag reise-seite/1-reiseseite-aufbau.png) ----------
   Tipp auf eine Reise-Kachel im Profil öffnet diese Vollbildseite von rechts (statt sofort die Karte).
   Aufbau: Titelbild mit Zurück (‹) und Reise-Einstellungen (Zahnrad), Status + Mitreisende, runde Knöpfe
   (Hauptaktion blau: laufend Karte, geplant Planer, abgeschlossen Rückblick), Tage als Pastellkreise (→ Karte am Tag),
   „Heute“ mit den nächsten Stopps (nur laufend), Inseln Reise / Erinnerungen / Gemeinsam.
   Beobachter: nur Karte, Fotos, Rückblick. Das ⋯ an der Kachel entfällt (alles steht hier).
   Zurück (Pfeil/Wischen) → Profil. Seiten, die von hier aufgehen (Planer, Einstellungen, Chat), merken sich die Reiseseite
   über pgFrom().rs und öffnen sie beim Zurück wieder. */
var RSP = null;   // {id}
var RSPSPARK = "<path d=\"M8 2.5l1.3 3.7 3.7 1.3-3.7 1.3L8 12.5 6.7 8.8 3 7.5l3.7-1.3zM14.5 11l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z\"/>";
function rspEl(){ var el = $("rspView"); if(!el){ el = document.createElement("div"); el.id = "rspView"; el.hidden = true; document.body.appendChild(el); } return el; }
function rspOk(id){ var t = S.trips[id]; return !!(t && !t.arch && !t.ziel); }
function rspOpen(id){ if(!rspOk(id)) return; var el = rspEl(); if(document.activeElement && document.activeElement.blur) document.activeElement.blur(); closeJpMore();
  RSP = {id:id}; el.hidden = false; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Reise"); rspRender(); el.scrollTop = 0;
  clearTimeout(el.__t); void el.offsetWidth; el.classList.add("on"); }
function rspClose(now){ var el = $("rspView"); if(!RSP && (!el || el.hidden)) return; RSP = null; aktStop(); if(!el) return; el.classList.remove("on"); clearTimeout(el.__t);
  if(now || reduceMotion){ el.hidden = true; el.innerHTML = ""; return; } el.__t = setTimeout(function(){ if(!RSP){ el.hidden = true; el.innerHTML = ""; } }, 520); }
function rspSI(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; }
// Tage der Reise (ohne die gewählte Reise umzustellen)
function rspDays(t){ var out = [], k = t.start, i = 0; if(!parseD(t.start) || !parseD(t.end)) return out;
  while(k <= t.end && i < 60){ var d = parseD(k); out.push({key:k, i:i, n:i+1, lbl:WD[d.getUTCDay()]+" "+d.getUTCDate()+"."}); k = addD(k, 1); i++; } return out; }
function rspMates(id){ var m = META[gidFor(id)] || META[id]; if(!m || !acct.user) return []; var vw = m.viewers || [], me = acct.user.uid;
  return (m.members||[]).filter(function(u){ return vw.indexOf(u) < 0 && u!==me; }); }
/* Reisende als Gesichter-Stapel (Entwurf A, Ferdinand 20.12.2026; Bilder Projektdateien reisende-uebersicht/): eigenes Profilbild zuerst,
   dann die Mitreisenden, höchstens vier Gesichter, weitere als „+n“. Antippen öffnet wie bisher „Mitreisende & Beobachter“.
   Bilder kommen aus chAv (data-avu → pfAvPatch tauscht ein neues Profilbild ohne Neuzeichnen). */
function rspFaces(id, ms, who){ var n = ms.length + 1, show = n > 4 ? 3 : ms.length, g = gidFor(id);
  return "<button type=\"button\" class=\"rsp-who rsp-fs\" data-act=\"rspgo\" data-v=\"setm\" data-trip=\""+esc(id)+"\" aria-label=\"Reisende: Du, "+ms.map(function(u){ return esc(rsName(g, u)); }).join(", ")+"\" title=\""+who+"\">"+
    avHTML("ch-av rsp-fa")+ms.slice(0, show).map(function(u){ return chAv(u, "ch-av rsp-fa"); }).join("")+(ms.length > show ? "<span class=\"rsp-fa rsp-fm\">+"+(ms.length-show)+"</span>" : "")+"<em class=\"rsp-chev\">"+ic("chev")+"</em></button>"; }
function rspHTML(){
  var id = RSP.id, t = S.trips[id], st = tripStatus(t), vw = isViewerOf(id), tk = todayKey(), DS = rspDays(t), cov = tripCover(id);
  var di = DS.filter(function(d){ return d.key===tk; })[0], started = !!(t.start && t.start <= tk);
  var I = rspSI, chev = "<em class=\"rsp-chev\">"+ic("chev")+"</em>";
  var row = function(act, icn, tt, sub, val, extra){ return "<button type=\"button\" class=\"rsp-row\" data-act=\""+act+"\" data-trip=\""+esc(id)+"\""+(extra||"")+"><span class=\"rsp-ri\">"+icn+"</span><span class=\"rsp-rt\"><b>"+tt+"</b>"+(sub ? "<small>"+sub+"</small>" : "")+"</span>"+(val||"")+chev+"</button>"; };
  var btn = function(act, icn, l, on, bdg, extra){ return "<button type=\"button\" class=\"rsp-b"+(on ? " on" : "")+"\" data-act=\""+act+"\" data-trip=\""+esc(id)+"\""+(extra||"")+"><span>"+icn+(bdg ? "<i class=\"rsp-bdg\"></i>" : "")+"</span>"+l+"</button>"; };
  // Kopf: Titelbild (oder Buchstaben), Zurück, Zahnrad, Name, Zeitraum
  var when = [t.opt ? "ohne Termin" : t.nach && !t.start ? rnTripLbl(t) : t.start && t.end ? rangeLabel(t.start, t.end) : "", DS.length ? DS.length+(DS.length===1 ? " Tag" : " Tage") : "", t.nach ? (t.orte||[]).map(function(o){ return o.n; }).filter(Boolean).slice(0, 3).join(", ")+((t.orte||[]).length > 3 ? " …" : "") : ""].filter(Boolean).join(" · ");
  // Zurück und Zahnrad stehen VOR dem Titelbild und kleben oben (bleiben beim Scrollen sichtbar, Ferdinand 08.12.2026)
  var h = "<div class=\"chi-top rsp-top\"><button type=\"button\" class=\"chi-x\" data-act=\"rspclose\" aria-label=\"Zurück\">"+ic("back")+"</button><span class=\"chi-sp\" style=\"flex:1\"></span>"+tvKn("reise", id)+
    "<button type=\"button\" class=\"chi-x rsp-gear\" data-act=\"rspgo\" data-v=\"set\" data-trip=\""+esc(id)+"\" aria-label=\"Reise-Einstellungen\" title=\"Reise-Einstellungen\">"+PLGEAR+"</button></div>"+
    "<div class=\"rsp-hero"+(cov ? "" : " lt")+"\" style=\"--cc:"+tripColor(id)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name))+"</i>")+
    "<div class=\"rsp-tt\"><b>"+esc(t.name||"Reise")+"</b>"+(when ? "<small>"+esc(when)+"</small>" : "")+"</div></div>";
  // Status + Personen
  var inD = t.start && t.start > tk ? Math.round((parseD(t.start) - parseD(tk)) / 864e5) : 0, nR = function(n){ return "<b class=\"rsp-n\" data-roll=\"rsp:n\">"+n+"</b>"; };
  var stl = st==="now" && di ? "Läuft · Tag "+nR(di.n)+" von "+DS.length : st==="done" ? "Abgeschlossen" : st==="opt" ? "Option" : inD ? "Geplant · in "+nR(inD)+(inD===1 ? " Tag" : " Tagen") : esc(TSTAT[st]);
  // Fortschritt (R3-9): läuft = Tag x von n, geplant = Anteil geplanter Tage, abgeschlossen = voll
  var nPl = DS.filter(function(d){ return ((t.order||{})[d.key]||[]).some(function(p){ return t.places && t.places[p] && t.places[p].k!=="hotel"; }); }).length;
  var rk = st==="now" && di ? di.n / DS.length : st==="done" ? 1 : inD && DS.length ? nPl / DS.length : -1;
  var ms = rspMates(id), who = ms.length ? "Du, "+ms.slice(0, 2).map(function(u){ return esc(rsName(gidFor(id), u)); }).join(", ")+(ms.length > 2 ? " +"+(ms.length-2) : "") : "Nur du";
  var NP = !vw && typeof rnpOk==="function" && rnpOk(id);   // eigene nachgetragene Reise: Entwurf A „Checkliste“ (09m-reiseseite-nach.js)
  h += "<div class=\"rsp-in\">"; if(!NP) h += "<div class=\"rsp-meta\"><span class=\"rsp-st rsps-"+st+"\""+(inD && DS.length && !vw ? " title=\""+nPl+" von "+DS.length+" Tagen geplant\"" : "")+">"+(rk >= 0 ? rspRing(rk) : "<i></i>")+"<span>"+stl+"</span></span>"+
    (vw ? "<span class=\"rsp-st rsp-obs\">"+ic("eye")+"Beobachter</span>" : (ms.length ? rspFaces(id, ms, who) : "<button type=\"button\" class=\"rsp-who\" data-act=\"rspgo\" data-v=\"setm\" data-trip=\""+esc(id)+"\">"+ic("friends")+"<span>"+who+"</span></button>"))+"</div>";
  // Runde Knöpfe: Hauptaktion blau je nach Zeitpunkt
  var chat = !vw && acct.user && META[gidFor(id)] && rcMates(gidFor(id)).length > 1, rc = chat && rcFor(id), un = !!(rc && chUnread(rc));
  var B = [], recB = false;
  if(vw){ B.push(btn("rspmap", ic("map"), "Karte", true)); if(started){ B.push(btn("pfrecap", I(RSPSPARK), "Rückblick")); recB = true; } }
  else if(st==="done"){ if(started){ B.push(btn("pfrecap", I(RSPSPARK), "Rückblick", true)); recB = true; } B.push(btn("rspmap", ic("map"), "Karte", !started));
    if(chat) B.push(btn("rspchat", ic("comment"), "Reisechat", false, un)); }
  else { var pl = st!=="now"; B.push(btn("rspmap", ic("map"), "Karte", !pl)); B.push(btn("rspgo", ic("cal"), "Planer", pl, false, " data-v=\"plan\""));
    if(chat) B.push(btn("rspchat", ic("comment"), "Reisechat", false, un));
    B.push(btn("rspgo", ic("useradd"), "Einladen", false, false, " data-v=\"seti\"")); }
  if(!NP) h += "<div class=\"rsp-bs\">"+B.join("")+"</div>";
  // Nachgetragene Reise (09i): Freigabe je Reise – Privat · Freunde · Alle (B6)
  if(NP) h += rnpHTML(id, row);
  else if(!vw && t.nach && canManage(id)){ var fr = t.frei || "p"; h += "<div class=\"rsp-isl\">"+row("rnfreiopen", ic(fr==="a" ? "globe" : fr==="f" ? "friends" : "lock"), "Wer sieht die Reise", fr==="a" ? "Alle" : fr==="f" ? "Deine Freunde" : "Nur du", "")+
    row("rnphopen", ic("camera"), "Fotos zuordnen", (function(){ var n = tripPhotos(id).length; return n ? n+(n===1 ? " Foto" : " Fotos")+" · weitere nach Aufnahmezeit" : "nach Aufnahmezeit"; })(), "")+"</div>"; }
  // Geplant: Ankündigen oben
  if(!vw && st!=="done" && typeof anCanFor==="function" && anCanFor(id)){ var ab = anBtnInfo(id);
    h += "<div class=\"rsp-isl\">"+(ab.on || ab.old ? row("antips", ic("bulb"), ab.on ? "Tipps zu deiner Ankündigung" : "Tipps aus deiner Ankündigung", ab.n ? ab.n+(ab.n===1 ? " neuer Tipp" : " neue Tipps") : ab.on ? "Angekündigt" : "Ankündigung beendet", ab.n ? "<i class=\"rsp-dot\"></i>" : "", " data-v=\""+esc(ab.id)+"\"")
      : row("anopen", "<span class=\"rsp-ac\">"+ic("send")+"</span>", "Reise ankündigen", "Freunde schicken dir Tipps", "", " data-v=\""+esc(id)+"\""))+"</div>"; }
  // Tage
  if(DS.length) h += "<div class=\"rsp-hd\"><span>Tage</span></div><div class=\"rsp-days\">"+DS.map(function(d){
      return "<button type=\"button\" class=\"rsp-dy"+(d.key < tk && st==="now" ? " dn" : "")+(di && d.key===di.key ? " now" : "")+"\" data-act=\"rspday\" data-trip=\""+esc(id)+"\" data-day=\""+d.key+"\"><b style=\"background:var(--c"+((d.i%7)+1)+")\">"+d.n+"</b>"+esc(d.lbl)+"</button>"; }).join("")+"</div>";
  // Heute (nur laufend, nicht für Beobachter: deren Plan ist ohne Routen ohnehin knapp)
  if(di && st==="now"){ var od = (t.order && t.order[tk] || []).filter(function(p){ return t.places && t.places[p] && t.places[p].k!=="hotel"; }), dn = t.done || {};
    var nm = (t.orte && t.orte.filter(function(o){ return o && (!o.from || o.from <= tk) && (!o.to || tk <= o.to); })[0] || {}).n || "";
    h += "<button type=\"button\" class=\"rsp-isl rsp-today\" data-act=\"rspday\" data-trip=\""+esc(id)+"\" data-day=\""+tk+"\"><span class=\"rsp-tdh\"><i style=\"background:var(--c"+((di.i%7)+1)+")\">"+di.n+"</i><b>Heute"+(nm ? " · "+esc(nm) : "")+"</b><small>Tagesplan</small>"+chev+"</span>"+
      (od.length ? od.slice(0, 4).map(function(p){ return "<span class=\"rsp-stp"+(dn[p] ? " dn" : "")+"\"><u style=\"background:var(--c"+((di.i%7)+1)+")\"></u>"+esc(t.places[p].n||"Ort")+"</span>"; }).join("")+(od.length > 4 ? "<span class=\"rsp-stp more\">+"+(od.length-4)+" weitere</span>" : "")
        : "<span class=\"rsp-stp more\">Für heute ist noch nichts geplant</span>")+"</button>"; }
  // Reise
  var np = Object.keys(t.places||{}).filter(function(k){ return t.places[k] && t.places[k].k!=="hotel"; }).length, nh = (t.hotels||[]).length;
  if(!vw && !NP){ h += "<div class=\"rsp-hd\"><span>Reise</span></div><div class=\"rsp-isl\">"+row("rspls", ic("pin"), "Orte & Gemerkt", np ? np+(np===1 ? " Ort" : " Orte") : "Noch keine Orte", "", " data-v=\"places\"")+
      (st!=="done" ? row("rspgo", ic("hotel"), "Unterkünfte", nh ? nh+(nh===1 ? " Unterkunft" : " Unterkünfte") : "Noch keine Unterkunft", "", " data-v=\"stay\"") : "")+
      (st!=="done" && window.caches ? rspOffRow(id) : "")+
      (acct.user && kstOkTrip(id) ? row("kstopen", ic("wallet"), "Abrechnung", esc(kstRowSub(id)), "") : "")+"</div>"; }
  // Erinnerungen
  var phs = tripPhotos(id), rec = started ? row("pfrecap", I(RSPSPARK), "Rückblick", st==="done" ? "Zahlen, Tage, Lieblingsorte" : "Bisher: Tag 1"+(di && di.n > 1 ? "–"+di.n : "")) : "";
  if(phs.length || (rec && !recB)){ h += "<div class=\"rsp-hd\"><span>Erinnerungen</span></div>";
    if(phs.length) h += "<div class=\"rsp-isl\">"+row("rspls", ic("grid"), "Fotos", phs.length+(phs.length===1 ? " Foto" : " Fotos"), "", " data-v=\"photos\"")+
      "<div class=\"rsp-phs\">"+phs.slice(-4).reverse().map(function(p){ return "<span><img data-ph=\""+p+"\" alt=\"\"></span>"; }).join("")+(phs.length > 4 ? "<span class=\"more\">+"+(phs.length-4)+"</span>" : "")+"</div></div>";
    if(rec && !recB) h += "<div class=\"rsp-isl\">"+rec+"</div>"; }
  // Gemeinsam: Reisechat nur, wenn er nicht schon oben als Knopf steht (keine Doppelungen)
  // Letzte Aktivitäten (09h-aktivitaeten.js)
  h += aktHTML(id);
  return h+"</div>";
}
function rspRender(){ var el = $("rspView"); if(!el || !RSP) return; if(!rspOk(RSP.id)){ rspClose(true); return; } var sc = el.scrollTop;
  el.className = "chi rsp"+(el.classList.contains("on") ? " on" : ""); el.innerHTML = "<div class=\"chi-in\">"+rspHTML()+"</div>"; el.scrollTop = sc; fillPhotos(el); }
// Aktionen der Reiseseite (aus 18-aktionen.js aufgerufen)
function rspAct(a, t){ var id = t.getAttribute("data-trip"), v = t.getAttribute("data-v"); if(!rspOk(id)) return;
  if(a==="rspmap" || a==="rspday"){ var dk = t.getAttribute("data-day"), rS0 = fxPageSnap(); rspClose(true); closeProfile(); closeSettings(); fxPageAway(rS0); grpSel = ""; S.cur = id; save(); closeMenus(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay();
    if(dk && dayByKey(dk)){ cur = dk; tab = "day"; } renderAll(); fitDay(); return; }
  if(a==="rspgo" && v==="seti"){ tripSwitch(id); invpOpen(canManage(id) ? "member" : "viewer"); return; }
  if(a==="rspgo"){ tripSwitch(id); var pv = v==="plan" ? "plan" : v==="stay" ? "stay" : "set"; plOpen(pv); if(!PL.open) return;
    if(v==="stay"){ PL.from = "menu"; }
    if(v==="setm"){ PL.v = "setm"; PL.dir = "setm"; plRender(); }
    $("plView").scrollTop = 0; return; }
  if(a==="rspls"){ tripSwitch(id); rspClose(true); lsTab = v==="photos" ? "photos" : "places"; openLsPage(); pageTop("lsView"); return; }
  if(a==="rspchat"){ rcOpen(id); return; }
  if(a==="rspoff"){ tripSwitch(id); offToggle(); return; }   // Schalter mit Rückfrage wie in den Reise-Einstellungen (20.12.2026)
}
