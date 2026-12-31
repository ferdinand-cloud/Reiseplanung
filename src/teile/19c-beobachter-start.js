/* ---------- Start für Beobachter einer Reise (Ferdinand 10.12.2026, Entwurf A „Lebenszeichen auf der Karte“) ----------
   Bericht und Entscheidungen: Projektdatei beobachter-start/bericht.md.
   Läuft eine beobachtete Reise und keine eigene (F1: eigene Reise in ≤ 14 Tagen steht dahinter, als kleine Zeile), zeigt die
   Startseite (19b, stsPick) statt der Planer-Kapsel einen Bereich mit der Person: „Hannah ist in New York“, Tag x von y,
   „vor 2 Std. aktiv“, Ortszeit + Wetter dort, „Neu seit deinem letzten Besuch“ mit Fotos, Knöpfe Ansehen · Herz · Kommentar · Nachricht.
   Davor (≤ 3 Tage): „Hannah reist in 3 Tagen“; danach (≤ 2 Tage): „Hannah ist wieder zurück“ mit Rückblick-Story (F6).
   „Zuletzt aktiv“ und „Ort von heute“ zeigt die App nur, wenn der Reisende es nicht abgeschaltet hat (t.obsV, F5, Standard an).
   Daten: nichts Neues auf dem Server – Zeitpunkte aus t.akt / Kennungen (aktList), Wetter und Ortszeit von Open-Meteo (ohne Schlüssel,
   nicht-kommerziell; für den kommerziellen Betrieb Schlüssel nötig), „zuletzt gesehen“ je Reise nur im Gerät (rp-obsseen). */
var OBS = {soon:3, back:2, wx:{}, sl:null};
function obsIds(){ return liveIds().filter(function(id){ return isViewerOf(id); }); }
function obsOwner(id){ return ((META[id]||{}).owner) || ""; }
function obsWho(id){ var n = ownerName(id); return n ? n.replace(/^@/, "") : "Jemand"; }
// Einstellungen des Reisenden, was Beobachter sehen (Standard: nur Erlebtes, Lebenszeichen an, Tageszusammenfassung an, Abend-Erinnerung an den Reisenden an)
function obsCfg(t){ var c = (t && t.obsV) || {}; return {plan:c.plan || "done", akt:c.akt!==false, ort:c.ort!==false, sum:c.sum!==false, erin:c.erin!==false}; }
/* „Nur Erlebtes“ (F3): Orte, die noch nicht erlebt sind (nicht erledigt, kein Foto, keine Bewertung), bekommen Beobachter nicht –
   sie laufen wie private Orte über privSet/pubOf (Mitreisende lesen den vollen Stand in priv/data). Die Menge hängt nicht vom Datum ab,
   damit privReadd sie immer zurückholt; „Erlebtes und heute“ lässt nur in pubOf die Stopps von heute (ohne Uhrzeit) stehen (obsKeep). */
function obsSeenP(t, pid){ if((t.done||{})[pid] || ((t.photos||{})[pid]||[]).length || (t.rating||{})[pid]) return true;
  return Object.keys(t.rateU||{}).some(function(u){ return t.rateU[u] && t.rateU[u][pid]; }); }
function obsHid(t){ if(!t || !t.places) return [];
  // Platzhalter (k "slot") sehen Beobachter nie, auch bei „Alles“ (Ferdinand 11.12.2026)
  var P0 = t.places, slots = Object.keys(P0).filter(function(pid){ return P0[pid] && P0[pid].k==="slot"; }); if(obsCfg(t).plan==="all") return slots;
  var vis = {}; Object.keys(P0).forEach(function(pid){ if(P0[pid] && P0[pid].k!=="slot" && obsSeenP(t, pid)){ vis[pid] = 1; if(P0[pid].of) vis[P0[pid].of] = 1; } });
  return Object.keys(P0).filter(function(pid){ return P0[pid] && !vis[pid]; }); }
function obsKeep(t){ var r = {}; if(!t || obsCfg(t).plan!=="today") return r; var P0 = t.privP || {};
  var hid = obsHid(t); ((t.order||{})[todayKey()]||[]).forEach(function(pid){ var q = t.places[pid]; if(q && hid.indexOf(pid)>-1 && !P0[pid] && !(q.of && P0[q.of]) && q.k!=="hotel") r[pid] = 1; });
  // Kopie eines Orts braucht den Ursprung
  Object.keys(r).forEach(function(pid){ var q = t.places[pid]; if(q.of && hid.indexOf(q.of)>-1 && !P0[q.of]) r[q.of] = 1; }); return r; }
function obsSeenAll(){ try { return JSON.parse(lsGet("rp-obsseen") || "{}") || {}; } catch(e){ return {}; } }
function obsSeen(id){ return obsSeenAll()[id] || 0; }
function obsSeenSet(id, at){ var o = obsSeenAll(); o[id] = at || Date.now(); lsSet("rp-obsseen", JSON.stringify(o)); }
// seit wann gilt etwas als neu: letzter Besuch, beim ersten Mal die letzten 36 Stunden
function obsSince(id){ return obsSeen(id) || (Date.now() - 36*3600e3); }
// Fotos der Reise mit Zeitpunkt (aus t.akt oder der Kennung), neueste zuerst
function obsPhotos(id){ var t = S.trips[id] || {}, A = t.akt || {}, out = [];
  Object.keys(t.photos||{}).forEach(function(pid){ if(!(t.places||{})[pid]) return; (t.photos[pid]||[]).forEach(function(x){ var e = A["ph_"+x], at = (e && e.at) || akIdAt(x, "ph"); out.push({ph:x, pid:pid, at:at || 0}); }); });
  return out.sort(function(a, b){ return b.at - a.at; }); }
function obsNew(id){ var since = obsSince(id), t = S.trips[id] || {}, tk = todayKey(), sd = new Date(since), sk = sd.getFullYear()+"-"+String(sd.getMonth()+1).padStart(2, "0")+"-"+String(sd.getDate()).padStart(2, "0");
  var ph = obsPhotos(id).filter(function(x){ return x.at > since; });
  var jd = Object.keys(t.journal||{}).filter(function(dk){ var J = t.journal[dk]; return dk >= sk && dk <= tk && J && String(J.text||"").trim(); }).sort();
  return {ph:ph, jd:jd, n:ph.length + jd.length, first:!obsSeen(id)}; }
// zuletzt aktiv: jüngstes Ereignis eines anderen (Foto, Ort, Besuch, Bewertung, Kommentar)
function obsLast(id){ var me = acct.user && acct.user.uid, at = 0; aktList(id).forEach(function(e){ if(e.by!==me && e.at > at && e.at <= Date.now() + 6e4) at = e.at; }); return at; }
function obsAgo(at){ var m = Math.round((Date.now() - at)/60000); return m < 2 ? "gerade aktiv" : m < 60 ? "vor "+m+" Min. aktiv" : m < 48*60 ? "vor "+Math.round(m/60)+" Std. aktiv" : "vor "+Math.round(m/1440)+" Tagen aktiv"; }
// Ort von heute: Ziel, in dem heute liegt; sonst das Ziel am nächsten zum zuletzt Erlebten; sonst das erste Ziel
function obsZiel(id){ var t = S.trips[id] || {}, tk = todayKey(), zs = (t.orte||[]).filter(function(o){ return o && o.n; });
  var z = zs.filter(function(o){ return o.from && o.to && o.from <= tk && tk <= o.to; })[0]; if(z) return z;
  var last = obsPhotos(id)[0], p = last && (t.places||{})[last.pid];
  if(p && hasLoc(p) && zs.length > 1){ var best = null, bd = 1e9; zs.filter(hasLoc).forEach(function(o){ var d = Math.abs(o.la - p.la) + Math.abs(o.lo - p.lo); if(d < bd){ bd = d; best = o; } }); if(best) return best; }
  return zs[0] || null; }
function obsDays(id){ return stsWith(id, function(){ var ds = days(), D = dayByKey(todayKey()); return {n:ds.length, d:D ? D.n : 0}; }); }
/* Wetter und Ortszeit dort: Wetter von MET Norway (kommerziell frei, CC BY 4.0, Hinweis „Wetter: MET Norway“ sichtbar;
   Open-Meteo gratis ist nur nicht-kommerziell, Entscheidung Ferdinand 13.12.2026). Direkter Abruf als „einfache“ GET-Anfrage ohne eigene Kopfzeilen
   (MET erkennt die App am Origin/Referer); bei vielen Nutzern über eigenen Zwischenspeicher (Function) leiten.
   Ortszeit: Zeitzone aus Breite/Länge offline (tz-lookup.js, CC0, wird erst hier nachgeladen) + Intl. Je Ziel 30 Min. gemerkt */
function obsWxTxt(sc){ sc = String(sc || "").replace(/_(day|night|polartwilight)$/, "");
  return /thunder/.test(sc) ? "Gewitter" : /^clearsky$/.test(sc) ? "klar" : sc==="fair" ? "heiter" : sc==="partlycloudy" ? "leicht bewölkt" : sc==="cloudy" ? "bewölkt" : sc==="fog" ? "Nebel"
    : /sleet/.test(sc) ? "Schneeregen" : /snowshowers/.test(sc) ? "Schneeschauer" : /^heavysnow/.test(sc) ? "starker Schnee" : /snow/.test(sc) ? "Schnee"
    : /^heavyrainshowers/.test(sc) ? "starke Schauer" : /rainshowers/.test(sc) ? "Schauer" : /^heavyrain/.test(sc) ? "starker Regen" : /rain/.test(sc) ? "Regen" : ""; }
function obsTz(cb){ if(typeof tzlookup==="function") return cb(); if(OBS.tzq) return OBS.tzq.push(cb); OBS.tzq = [cb];
  var sc = document.createElement("script"); sc.src = "tz-lookup.js"; sc.onload = sc.onerror = function(){ var q = OBS.tzq; OBS.tzq = null; q.forEach(function(f){ f(); }); }; document.head.appendChild(sc); }
function obsOff(la, lo){ try { var o = {}; new Intl.DateTimeFormat("en-GB", {timeZone:tzlookup(la, lo), year:"numeric", month:"2-digit", day:"2-digit", hour:"2-digit", minute:"2-digit", second:"2-digit", hour12:false}).formatToParts(new Date()).forEach(function(x){ o[x.type] = +x.value; });
  var u = Date.UTC(o.year, o.month - 1, o.day, o.hour % 24, o.minute, o.second); return Math.round((u - Date.now())/60000)*60; } catch(e){ return null; } }
function obsWx(z, cb){ if(!z || !hasLoc(z)) return; var k = (+z.la).toFixed(2)+","+(+z.lo).toFixed(2), c = OBS.wx[k];
  if(c && Date.now() - c.at < 30*60e3){ if(c.ok) cb(c); return; }
  if(c && c.busy) return; OBS.wx[k] = {busy:true, at:Date.now()};
  var la = +(+z.la).toFixed(4), lo = +(+z.lo).toFixed(4); // MET: höchstens 4 Nachkommastellen
  obsTz(function(){ var off = typeof tzlookup==="function" ? obsOff(la, lo) : null;
    fetch("https://api.met.no/weatherapi/locationforecast/2.0/compact?lat="+la+"&lon="+lo).then(function(r){ return r.ok ? r.json() : null; }).catch(function(){ return null; }).then(function(j){
      var ts = j && j.properties && j.properties.timeseries, d = ts && ts[0] && ts[0].data, t = d && d.instant && d.instant.details && d.instant.details.air_temperature;
      var nx = d && (d.next_1_hours || d.next_6_hours), o = OBS.wx[k] = {at:Date.now(), ok:off!=null, off:off || 0, tp:typeof t==="number" ? Math.round(t) : null, wc:nx && nx.summary ? obsWxTxt(nx.summary.symbol_code) : ""};
      if(o.ok) cb(o); }); }); }
function obsClock(off){ var d = new Date(Date.now() + off*1000); return String(d.getUTCHours()).padStart(2, "0")+":"+String(d.getUTCMinutes()).padStart(2, "0"); }
/* ---------- Bausteine ---------- */
var OBSI = {
  play:"<svg viewBox=\"0 0 24 24\" fill=\"currentColor\" aria-hidden=\"true\"><path d=\"M8 5.5v13l10.5-6.5z\"/></svg>",
  heart:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12 20.2s-7.6-4.5-7.6-10.3a4.4 4.4 0 0 1 7.6-3 4.4 4.4 0 0 1 7.6 3c0 5.8-7.6 10.3-7.6 10.3z\"/></svg>",
  cmt:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4.5 5.5h15v10.5H10l-5.5 4z\"/></svg>",
  msg:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M21 3 10 14M21 3l-7 18-4-7-7-4z\"/></svg>",
  map:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3.5 6.5 9 4.5l6 2 5.5-2v13L15 19.5l-6-2-5.5 2z\"/><path d=\"M9 4.5v13M15 6.5v13\"/></svg>",
  bulb:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M9 18h6M10 21h4M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2.1h5c0-.9.4-1.6 1-2.1A6 6 0 0 0 12 3z\"/></svg>",
  clock:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"8.5\"/><path d=\"M12 7.5V12l3 2\"/></svg>",
  sun:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"4\"/><path d=\"M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4\"/></svg>",
  home:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 11 12 4l8 7v9H4z\"/></svg>",
  next:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"m9 6 6 6-6 6\"/></svg>"
};
function obsRb(act, ic0, label, on, extra){ return "<button type=\"button\" class=\"obs-rb"+(on ? " ac" : "")+(/aria-pressed="true"/.test(extra||"") ? " on" : "")+"\" data-sts=\""+act+"\""+(extra||"")+"><b>"+ic0+"</b><span>"+label+"</span></button>"; }
// Profilbild des Reisenden (chAv lädt es nach); ohne Bild der Anfangsbuchstabe des Namens (chName kennt Nicht-Freunde nicht)
function obsAv(id){ var u = obsOwner(id), a = u ? chAv(u, "obs-img") : "", ini = esc((obsWho(id)[0] || "?").toUpperCase());
  if(!/^<img/.test(a)) a = "<span class=\"obs-img init\""+(u ? " style=\"--avh:"+chHue(u)+"\"" : "")+">"+ini+"</span>";
  return "<span class=\"obs-ring\">"+a+"</span>"; }
function obsHead(id, ti, su){ return "<div class=\"obs-hd\">"+obsAv(id)+"<span class=\"sts-tx\"><b>"+ti+"</b>"+(su ? "<small>"+su+"</small>" : "")+"</span></div><button type=\"button\" class=\"sts-x\" data-sts=\"x\" aria-label=\"Schließen\">"+STS_X+"</button>"; }
function obsLiked(ph){ var me = acct.user && acct.user.uid; return !!(me && ph && phLikes(ph).some(function(c){ return c.by===me; })); }
// eigene Reise, die bald beginnt (F1): kleine Zeile unter dem Bereich
function obsOwnRow(oid){ var t = oid && S.trips[oid]; if(!t) return ""; var w = stsDays(todayKey(), t.start), zs = stsZiele(t);
  return "<button type=\"button\" class=\"obs-own\" data-sts=\"own\" data-id=\""+esc(oid)+"\"><span>"+(w===1 ? "Morgen geht deine Reise los" : "Noch "+w+" Tage bis "+esc(zs.length ? zs[0].n : (t.name || "zu deiner Reise")))+"</span>"+OBSI.next+"</button>"; }
/* „Hannah ist in New York“ – Reise läuft */
function obsFolgeHTML(id, oid){
  var t = S.trips[id] || {}, cf = obsCfg(t), who = esc(obsWho(id)), z = cf.ort ? obsZiel(id) : null, dd = obsDays(id), nw = obsNew(id), last = cf.akt ? obsLast(id) : 0, all = obsPhotos(id), top = all[0];
  var ti = z ? who+" ist in "+esc(z.n) : who+" ist unterwegs";
  var su = [dd.d ? "Tag "+dd.d+" von "+dd.n : "", last ? "<i class=\"obs-live"+(Date.now() - last < 3*3600e3 ? " on" : "")+"\"></i>"+obsAgo(last) : ""].filter(Boolean).join(" · ");
  var b = parseD(t.end), meta = "<span class=\"obs-wx\" hidden></span>"+(b ? "<span>"+OBSI.home+"zurück "+WD[b.getUTCDay()]+".</span>" : "");
  var h = "<div class=\"sts-card obs-card m-folge\">"+obsHead(id, ti, su)+"<div class=\"obs-meta\">"+meta+"</div>";
  if(nw.n){ var parts = [nw.ph.length ? nw.ph.length+(nw.ph.length===1 ? " Foto" : " Fotos") : "", nw.jd.length ? nw.jd.length+(nw.jd.length===1 ? " Tagebucheintrag" : " Tagebucheinträge") : ""].filter(Boolean).join(", ");
    h += "<div class=\"obs-nh\">"+(nw.first ? "Neu seit gestern" : "Neu seit deinem letzten Besuch")+" · "+parts+"</div>";
    if(nw.ph.length){ var sh = nw.ph.slice(0, 5), more = nw.ph.length - sh.length;
      h += "<div class=\"obs-th\">"+sh.map(function(x, i){ return "<button type=\"button\" class=\"obs-tp\" data-sts=\"ph\" data-ph=\""+esc(x.ph)+"\" data-pid=\""+esc(x.pid)+"\" aria-label=\"Foto ansehen\"><img data-ph=\""+esc(x.ph)+"\" alt=\"\">"+(i===sh.length - 1 && more > 0 ? "<i>+"+more+"</i>" : "")+"</button>"; }).join("")+"</div>"; } }
  else h += "<div class=\"obs-nh lo\">"+(nw.first ? "Noch keine Fotos und kein Tagebuch seit gestern" : "Nichts Neues seit deinem letzten Besuch")+"</div>";
  h += "<div class=\"obs-rbs\">"+obsRb("view", OBSI.play, "Ansehen", true)+
    (top ? obsRb("like", OBSI.heart, "Herz", false, " data-ph=\""+esc(top.ph)+"\""+(obsLiked(top.ph) ? " aria-pressed=\"true\"" : "")) + obsRb("cm", OBSI.cmt, "Kommentar", false, " data-ph=\""+esc(top.ph)+"\" data-pid=\""+esc(top.pid)+"\"") : "")+
    (isFriendU(obsOwner(id)) ? obsRb("chat", OBSI.msg, "Nachricht") : "")+"</div></div>";
  return h + obsOwnRow(oid);
}
/* „Hannah reist in 3 Tagen“ – vor der Reise */
function obsBaldHTML(id){
  var t = S.trips[id] || {}, w = stsDays(todayKey(), t.start), zs = stsZiele(t), who = esc(obsWho(id)), dd = obsDays(id), an = obsAn(id);
  var ti = w===1 ? who+" reist morgen los" : who+" reist in "+w+" Tagen";
  var su = [zs.length ? "nach "+esc(zs[0].n) : "", stsRange(t), dd.n ? dd.n+(dd.n===1 ? " Tag" : " Tage") : ""].filter(Boolean).join(" · ");
  return "<div class=\"sts-card obs-card m-bald\">"+obsHead(id, ti, su)+"<div class=\"obs-rbs\">"+
    (an ? obsRb("tip", OBSI.bulb, "Tipp schicken", true, " data-k=\""+esc(an.key)+"\"") : "")+obsRb("route", OBSI.map, "Reise ansehen", !an)+
    (isFriendU(obsOwner(id)) ? obsRb("chat", OBSI.msg, "Nachricht") : "")+"</div></div>";
}
/* „Hannah ist wieder zurück“ – bis 2 Tage nach der Reise */
function obsZurueckHTML(id){
  var t = S.trips[id] || {}, x = tripStats(t), zs = stsZiele(t), who = esc(obsWho(id)), top = obsPhotos(id)[0], cv = tripCover(id);
  var su = [x.days ? x.days+(x.days===1 ? " Tag" : " Tage")+(zs.length ? " "+esc(zs[0].n) : "") : "", x.places ? x.places+" Orte" : "", x.photos ? x.photos+" Fotos" : ""].filter(Boolean).join(" · ");
  return "<div class=\"sts-card obs-card m-zurueck\">"+obsHead(id, who+" ist wieder zurück", su)+
    "<button type=\"button\" class=\"obs-rc\" data-sts=\"view\" style=\"--tc:"+esc(tripColor(id))+"\">"+(cv ? "<img data-ph=\""+esc(cv)+"\" alt=\"\">" : "")+"<span>"+OBSI.play+"Rückblick ansehen</span></button>"+
    "<div class=\"obs-rbs\">"+(top ? obsRb("like", OBSI.heart, "Herz", false, " data-ph=\""+esc(top.ph)+"\""+(obsLiked(top.ph) ? " aria-pressed=\"true\"" : "")) + obsRb("cm", OBSI.cmt, "Kommentar", false, " data-ph=\""+esc(top.ph)+"\" data-pid=\""+esc(top.pid)+"\"") : "")+
    (isFriendU(obsOwner(id)) ? obsRb("chat", OBSI.msg, "Nachricht") : "")+"</div></div>";
}
// angekündigte Reise derselben Person (für „Tipp schicken“)
function obsAn(id){ if(typeof AN==="undefined" || !AN.inbox) return null; var u = obsOwner(id), g = typeof gidFor==="function" ? gidFor(id) : id;
  return AN.inbox.filter(function(x){ return x.by===u && anActive(x) && (x.pid===id || x.pid===g); })[0] || null; }
function obsHTML(p){ return p.mode==="folge" ? obsFolgeHTML(p.id, p.own) : p.mode==="bald" ? obsBaldHTML(p.id) : obsZurueckHTML(p.id); }
// nach dem Einsetzen: Wetter/Ortszeit nachtragen (nur „Ort von heute“ an)
function obsAfter(p, el){ if(p.mode!=="folge") return; var t = S.trips[p.id]; if(!obsCfg(t).ort) return; obsWx(obsZiel(p.id), function(o){
  var w = el.querySelector(".obs-wx"); if(!w || STS.mode!=="folge" || STS.id!==p.id) return;
  w.innerHTML = "<span>"+OBSI.clock+"dort "+obsClock(o.off)+"</span>"+(o.tp!=null ? "<span>"+OBSI.sun+o.tp+"°"+(o.wc ? ", "+esc(o.wc) : "")+"</span><span class=\"obs-src\">Wetter: <a href=\"https://www.met.no/en/free-meteorological-data/Licensing-and-crediting\" target=\"_blank\" rel=\"noopener\">MET Norway</a></span>" : ""); w.hidden = false; }); }
/* „Neu seit deinem Besuch“ als Story (Folien wie im Rückblick: Tag, dann Fotos) */
function obsSlides(id){ var nw = obsNew(id), out = [], byDay = {}, ds = days();
  var dOf = function(pid){ var dk = dayOf(pid); return dk ? dayByKey(dk) : null; };
  nw.ph.slice().reverse().forEach(function(x){ var D = dOf(x.pid) || dayByKey(todayKey()) || ds[ds.length - 1]; if(!D) return; (byDay[D.key] = byDay[D.key] || {D:D, ph:[]}).ph.push(x); });
  nw.jd.forEach(function(dk){ var D = dayByKey(dk); if(D && !byDay[dk]) byDay[dk] = {D:D, ph:[]}; });
  Object.keys(byDay).sort().forEach(function(dk){ var g = byDay[dk]; out.push({k:"day", du:5000, D:g.D, ph:g.ph[0] && g.ph[0].ph}); g.ph.forEach(function(x){ out.push({k:"photo", du:4000, D:g.D, ph:x.ph, id:x.pid}); }); });
  return out; }
var trsSlides0 = trsSlides; trsSlides = function(){ if(OBS.sl){ var s = OBS.sl; OBS.sl = null; return s; } return trsSlides0.apply(this, arguments); };
// sl vorher berechnen: das Schließen des Bereichs merkt „gesehen“, danach wäre nichts mehr neu
function obsView(id, sl){ if(id!==S.cur && S.trips[id]) tripSwitch(id);
  obsSeenSet(id); if(sl && sl.length){ OBS.sl = sl; openStory(); var n = $("trs") && $("trs").querySelector(".trs-n"); if(n) n.textContent = "Neu von "+obsWho(id); } else openStory(); }
/* Klicks im Bereich (aus stsWire in 19b) */
function obsAct(a, b){ var id = STS.id, ph = b.getAttribute("data-ph"), pid = b.getAttribute("data-pid");
  if(a==="view"){ var sl = STS.mode==="zurueck" ? null : stsWith(id, function(){ return obsSlides(id); }); stsOff(); obsView(id, sl); return true; }
  if(a==="ph" || a==="cm"){ stsOff(); if(id!==S.cur) tripSwitch(id); if(P(pid)){ openJPop(pid, dayOf(pid) || "", ph); if(jp) jp.ret = "nt"; } return true; }
  if(a==="like"){ if(id!==S.cur) tripSwitch(id); phLike(ph); var on = obsLiked(ph); b.classList.toggle("on", on); b.setAttribute("aria-pressed", on ? "true" : "false"); return true; }
  if(a==="chat"){ var cid = chWith(obsOwner(id)); stsOff(); if(cid) chOpenConv(cid); return true; }
  if(a==="tip"){ var k = b.getAttribute("data-k"); stsOff(); if(k) anSendOpen(k); return true; }
  if(a==="route"){ stsOff(); if(id!==S.cur) tripSwitch(id); sel = null; renderAll(); try { fitAll(); } catch(e){} return true; }
  if(a==="own"){ var oid = b.getAttribute("data-id"); stsOff(); if(S.trips[oid]){ tripSwitch(oid); stsApply({mode:"reise", id:oid}); } return true; }
  return false; }
/* Tipp auf eine Reise-Mitteilung (Server: functions/index.js beobachterAbend / antwortPush): …/?reise=ID(&ort=Ort oder ph:Foto)
   oder bei offener App Nachricht {rpPush:{go}} vom Service Worker. Beobachter: das Neue als Story; Antwort: der Ort/das Foto mit Kommentaren. */
function obsGoNow(tid, pid){ stsOff(); var t = S.trips[tid], ph = "";
  if(pid && pid.indexOf("ph:")===0){ ph = pid.slice(3); pid = ""; Object.keys(t.photos||{}).forEach(function(k){ if((t.photos[k]||[]).indexOf(ph) > -1) pid = k; }); }
  if(pid){ if(tid!==S.cur) tripSwitch(tid); if(P(pid)){ openJPop(pid, dayOf(pid) || "", ph || undefined); return; } }
  if(isViewerOf(tid)) obsView(tid, stsWith(tid, function(){ return obsSlides(tid); })); else if(tid!==S.cur) tripSwitch(tid); }
function obsGo(tid, pid){ if(!/^[A-Za-z0-9_-]{1,80}$/.test(String(tid || ""))) return; pid = /^[A-Za-z0-9_:-]{1,80}$/.test(String(pid || "")) ? pid : ""; STS.auto = false; var n = 0;
  (function f(){ if(acct.user && S.trips[tid] && META[tid]){ obsGoNow(tid, pid); return; } if(++n < 120) setTimeout(f, 250); })(); }
function obsGoUrl(u){ var m = /[?&]reise=([A-Za-z0-9_-]{1,80})/.exec(u || ""), o = /[?&]ort=([^&#]{1,120})/.exec(u || ""); if(!m) return false;
  var pid = ""; try { pid = o ? decodeURIComponent(o[1]) : ""; } catch(e){} obsGo(m[1], pid); return true; }
if("serviceWorker" in navigator) navigator.serviceWorker.addEventListener("message", function(e){ var d = e.data; if(d && d.rpPush && typeof d.rpPush.go==="string") obsGoUrl(d.rpPush.go); });
(function(){ if(!/[?&]reise=/.test(location.search)) return; var s = location.search;
  try { var q = new URLSearchParams(s); q.delete("reise"); q.delete("ort"); var r = q.toString(); history.replaceState(null, "", location.pathname+(r ? "?"+r : "")+location.hash); } catch(e){}
  obsGoUrl(s); })();
/* Schritt nach dem Beobachten (S2): einmal je Reise fragen, ob man Bescheid bekommen will. Auf dem iPhone im Safari-Tab geht Push
   nur aus der App auf dem Home-Bildschirm (iOS 16.4+) – dann zuerst diese Anleitung, die Erlaubnis erst dort (nur nach einem Tipp). */
function obsAsk(id){ if(!acct.user || !id || !isViewerOf(id) || typeof pushKann!=="function" || !pushKann()) return false;
  var asked = {}; try { asked = JSON.parse(lsGet("rp-obsask") || "{}") || {}; } catch(e){}
  if(asked[id] || (PUSH.on && Notification.permission==="granted" && ntPushOn("reise")) || Notification.permission==="denied" || (PUSH.cfg && !PUSH.vapid) || ($("cfPop") && !$("cfPop").hidden)) return false;
  asked[id] = Date.now(); lsSet("rp-obsask", JSON.stringify(asked));
  var w = obsWho(id), T0 = "Bescheid bekommen, wenn "+w+" Neues teilt?";
  if(pushBrauchtHome()) askConfirm(T0, "Auf dem iPhone geht das nur aus der App auf dem Home-Bildschirm: unten auf Teilen tippen, dann „Zum Home-Bildschirm“. Die App dort öffnen und Mitteilungen erlauben – dann kommt abends ein kurzer Tagesrückblick.", "Verstanden", function(){}, "Später");
  else askConfirm(T0, "Eine Mitteilung, wenn es losgeht, abends ein kurzer Tagesrückblick und wenn "+w+" wieder zurück ist.", "Mitteilungen erlauben", function(){ ntPushSet("reise", true); if(PUSH.on && Notification.permission==="granted") pushPrefSave(); else pushEin(); }, "Später");
  return true; }
