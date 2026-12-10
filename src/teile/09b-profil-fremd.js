/* ---------- Profilseite anderer Personen (Ferdinand 07.12.2026, Entwurf D1 „Symbol-Reiter“): Seite von rechts, Vollbild ohne Kopfleiste.
   Geöffnet aus Chat-Info › Profil (pfoOpen(uid)). Kopf: Bild links, Name daneben, darunter Zahlen
   (Freunde bzw. bei Creatorn Abonnenten · Reisen · Länder · Tipps), Knöpfe je Beziehung, Highlight-Kreise (nur selbst erstellte, 09c-highlights.js),
   fünf Symbol-Reiter: Reisen (Reisepass + Zeitleiste) · Tipps · Fotos · Karte · Gemeinsam (nur Freunde).
   Zeigt NUR Veröffentlichtes: Freunde → recs/{uid}/items (Sichtbarkeit Freunde + Alle), sonst → pub (by == uid, nur „Alle“).
   Nie: Privates, Wunschliste, Pläne/Routen, Abos, Freundesliste – diese Daten werden gar nicht geladen.
   Eine „Reise“ der Person = ihre veröffentlichten Orte mit demselben Reisenamen. Freunde-Zahl: jede Person schreibt ihre eigene
   Anzahl in profiles/{uid}.nFr (pfoMyCount), die Liste bleibt privat. ---------- */
// Überall, wo eine Person steht: Antippen öffnet ihr Profil (Ferdinand 07.12.2026). Liefert die Attribute für das antippbare Element.
function pfoA(u){ return u && u!=="_" && !chGone(u) ? " data-act=\"pfoopen\" data-uid=\""+esc(u)+"\"" : ""; }
var PFO = null;   // {uid, tab, trip:null|Name, cat, items:[], busy, err, src:"recs"|"pub", prof:{}, subs}
var PFOTABS = [["trips", "trip", "Reisen"], ["tips", "pin", "Tipps"], ["ph", "grid", "Fotos"], ["map", "globe", "Karte"], ["mit", "tagf", "Markiert"], ["gem", "friends", "Gemeinsam"]];
IC.grid = IC.grid || "<rect x=\"3\" y=\"3\" width=\"6\" height=\"6\" rx=\"1.2\"/><rect x=\"11\" y=\"3\" width=\"6\" height=\"6\" rx=\"1.2\"/><rect x=\"3\" y=\"11\" width=\"6\" height=\"6\" rx=\"1.2\"/><rect x=\"11\" y=\"11\" width=\"6\" height=\"6\" rx=\"1.2\"/>";
function pfoEl(){ var el = $("pfoView"); if(!el){ el = document.createElement("div"); el.id = "pfoView"; el.hidden = true; document.body.appendChild(el); } return el; }
function pfoOpen(u){ if(!u || !acct.user) return; if(u===acct.user.uid){ chiClose(true); closeChPage(); openProfile(); return; }
  var el = pfoEl(); if(document.activeElement && document.activeElement.blur) document.activeElement.blur(); closeCatPop();
  PFO = {uid:u, tab:"trips", trip:null, cat:"", items:[], busy:true, err:"", src:"", prof:CHPROF[u] || {}, subs:null};
  el.hidden = false; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Profil"); pfoRender(); el.scrollTop = 0;
  clearTimeout(el.__t); void el.offsetWidth; el.classList.add("on"); pfoLoad(); }
function pfoClose(now){ pfCardOff(); var el = $("pfoView"); pfoMapStop(); hlFUnwatch(); if(!PFO && (!el || el.hidden)) return; PFO = null; if(!el) return; el.classList.remove("on"); clearTimeout(el.__t);
  if(now || reduceMotion){ el.hidden = true; el.innerHTML = ""; return; } el.__t = setTimeout(function(){ if(!PFO){ el.hidden = true; el.innerHTML = ""; } }, 520); }
function pfoIsFriend(u){ return frState(u)==="friend"; }
function pfoCreator(){ var p = PFO && PFO.prof || {}; return !!(p.creator || (typeof CREATOR!=="undefined" && CREATOR[PFO.uid])); }
// eigene Freunde-Zahl ins Profil schreiben (nur wenn sie sich geändert hat); andere sehen nur die Zahl, nie die Namen
function pfoMyCount(ok){ if(!ok || !fbDb || !acct.user || !PROF) return; var n = FR.friends.length; if(PROF.nFr===n) return; PROF.nFr = n;
  fbDb.collection("profiles").doc(acct.user.uid).set({nFr:n}, {merge:true}).catch(function(){}); }
function pfoLoad(){ var u = PFO && PFO.uid; if(!u || !fbDb) return;
  fbDb.collection("profiles").doc(u).get().then(function(d){ if(!PFO || PFO.uid!==u) return; var v = d.exists && d.data(); if(!v) return;
    PFO.prof = v; pfGot(u, v);   // ersetzt auch veraltete Bild-Kreise überall
    // Creator: Abonnenten = Freunde (zählen automatisch mit) + nicht befreundete Abonnenten (Ferdinand 07.12.2026) → subCount
    var setN = function(n){ if(PFO && PFO.uid===u){ PFO.subs = n; pfoRender(true); } };
    if(v.creator===true){ if(typeof subCount==="function") subCount(u, setN);
      else fbDb.collection("subs").doc(u).get().then(function(s){ var x = s.exists ? s.data() : {}; setN((+x.n||0) + (+x.f||0)); }, function(){}); }
    pfoRender(); }, function(){});
  var mk = function(id, v, src){ v = Object.assign({}, v); v.id = id; v.src = src; v.key = "pfo:"+u+"/"+id; v.fname = v.name || chName(u); v.cm = v.cm || []; v.photos = v.photos || [];
      v.mit = src==="recs" && recFromMyTrip({key:u+"/"+id}); DC.byKey[v.key] = v; return v; };
  var done = function(list, src){ if(!PFO || PFO.uid!==u) return; list.sort(function(a, b){ return (b.at||0) - (a.at||0); }); PFO.items = list; PFO.src = src; PFO.busy = false; pfoRender(); };
  var pub = function(){ return pubCol().where("by", "==", u).limit(300).get().then(function(qs){ done(qs.docs.map(function(d){ return mk(d.id.slice(u.length+1), d.data(), "pub"); }), "pub"); }); };
  var fail = function(){ if(!PFO || PFO.uid!==u) return; PFO.busy = false; PFO.err = "Inhalte konnten nicht geladen werden."; pfoRender(); };
  if(pfoIsFriend(u)) recCol(u).orderBy("at", "desc").limit(300).get().then(function(qs){ done(qs.docs.map(function(d){ return mk(d.id, d.data(), "recs"); }), "recs"); }, function(){ pub().catch(fail); });
  else pub().catch(fail); }
// Eigenes Profil (D1, Ferdinand 07.12.2026): Tipps/Fotos = eigene veröffentlichte Orte (recs/{ich}), so wie Freunde sie sehen
var PFME = null; // {uid, items, cat, at, busy}
function pfmLoad(force){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  if(PFME && PFME.uid===me && (PFME.busy || !force && Date.now() - PFME.at < 60000)) return;
  var cat = PFME && PFME.uid===me ? PFME.cat : ""; PFME = {uid:me, items:PFME && PFME.uid===me ? PFME.items : null, cat:cat, at:Date.now(), busy:true};
  recCol(me).orderBy("at", "desc").limit(300).get().then(function(qs){ if(!PFME || PFME.uid!==me) return;
    PFME.items = qs.docs.map(function(d){ var v = Object.assign({}, d.data()); v.id = d.id; v.src = "recs"; v.key = "pfo:"+me+"/"+d.id; v.fname = v.name || (PROF && PROF.name) || ""; v.cm = v.cm || []; v.photos = v.photos || []; DC.byKey[v.key] = v; return v; });
    PFME.busy = false; PFME.at = Date.now(); if(profOpen) renderProfile(); },   // auch Reiter Reisen: Zahl „Tipps“ im Kopf
    function(){ if(PFME){ PFME.busy = false; PFME.items = PFME.items || []; PFME.err = true; } if(profOpen) renderProfile(); }); }
function pfmPubHTML(tab){ if(!PFME || !PFME.items) return fbDb ? skel(3) : chiEmpty("Ohne Verbindung lassen sich deine veröffentlichten Orte nicht laden.");
  if(!PFME.items.length) return chiEmpty(PFME.err ? "Inhalte konnten nicht geladen werden." : "Du hast noch keine Orte veröffentlicht. Veröffentlichte Orte (Freunde oder Alle) erscheinen hier so, wie andere sie sehen.");
  var keep = PFO; PFO = PFME; try { return "<div class=\"pfo-body\">"+(tab==="ph" ? pfoPhHTML() : pfoTipsHTML())+"</div>"; } finally { PFO = keep; } }
// Reisen der Person: Orte nach Reisename gruppiert (öffentliche Orte ohne Reisenamen → eine Gruppe „Weitere Orte“)
function pfoTrips(){ var g = {}, out = []; (PFO.items||[]).forEach(function(r){ var n = r.trip || ""; if(!g[n]){ g[n] = {n:n, items:[], at:0, at0:Infinity, mit:false}; out.push(g[n]); }
    var x = g[n]; x.items.push(r); x.at = Math.max(x.at, r.at||0); x.at0 = Math.min(x.at0, r.at||Infinity); if(r.mit) x.mit = true; });
  out.sort(function(a, b){ return (!a.n) - (!b.n) || b.at - a.at; }); return out; }
function pfoPhotos(L){ return [].concat.apply([], (L||[]).map(function(r){ return (r.photos||[]).map(function(x, i){ return {r:r, i:i, u:x}; }); })); }
// Länder aus den Koordinaten (gleicher Zwischenspeicher wie die eigene Weltkarte); fehlende werden nachgeladen und die Seite neu gezeichnet
function pfoCountries(){ var C = {}, miss = 0; (PFO.items||[]).forEach(function(r){ if(!isFinite(r.la) || !isFinite(r.lo)) return; var c = wmCountry(r);
    if(!c){ miss++; return; } var k = c.cc || c.c; if(!C[k]) C[k] = {cc:c.cc, c:c.c, n:0}; C[k].n++; });
  if(miss && !pfoCountries.t) pfoCountries.t = setTimeout(function(){ pfoCountries.t = 0; if(PFO && !PFO.busy && (PFO.tab==="trips") && PFO.trip==null) pfoRender(true); }, 1600);
  return Object.keys(C).map(function(k){ return C[k]; }).sort(function(a, b){ return b.n - a.n; }); }
function pfoShared(u){ return Object.keys(S.trips).filter(function(id){ var t = S.trips[id]; if(!t || t.ziel || t.del || t.arch) return false; var m = META[gidFor(id)] || {}; return (m.members||[]).indexOf(u) > -1; }); }
function pfoMon(t){ if(!t || !isFinite(t)) return ""; var d = new Date(t); return MON[d.getMonth()].slice(0, 3)+(MON[d.getMonth()].length > 3 ? "." : ""); }
function pfoRate(r, cls){ var d = rateDef(r.rating); return d ? "<span class=\"pfo-rt"+(r.hl || r.rating===1 ? " hl" : "")+(cls ? " "+cls : "")+"\">"+esc(d[1])+"</span>" : r.hl ? "<span class=\"pfo-rt hl"+(cls ? " "+cls : "")+"\">Highlight</span>" : ""; }
function pfoPill(icn, label, act, cls, attrs){ return "<button type=\"button\" class=\"pfo-pl"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\""+(attrs||"")+(label ? "" : " aria-label=\""+esc(icn)+"\"")+">"+(icn ? ic(icn) : "")+(label ? "<span>"+esc(label)+"</span>" : "")+"</button>"; }
function pfoBtns(u, st){ if(chGone(u)) return ""; var cr = pfoCreator(), nm = esc(chName(u)||""), more = pfoPill("more", "", "pfomore", "ic", " aria-label=\"Mehr\"");
  if(st==="friend") return pfoPill("", "Freunde", "pfofr", "on", " aria-haspopup=\"menu\"")+pfoPill("comment", "Nachricht", "pfochat")+pfoPill("trip", "", "pfoinv", "ic", " aria-label=\"Zu einer Reise einladen\"");
  if(st==="inc") return pfoPill("ok", "Annehmen", "pfoacc", "on")+pfoPill("close", "Ablehnen", "pforej")+more;
  var sub = cr ? (typeof aboOn==="function" && aboOn(u) ? pfoPill("bell", "Abonniert", "pfosub") : pfoPill("bell", "Abonnieren", "pfosub", "on")) : "";
  if(st==="requested" || st==="following") return sub+pfoPill("useradd", "Angefragt", "pfounf", "dim")+(canMsg(u, PFO && PFO.prof) ? pfoPill("comment", "Nachricht", "pfochat") : cr ? "" : pfoPill("comment", "Nachricht", "pfochat", "off"))+more;
  return sub+pfoPill("useradd", cr ? "Freund +" : "Anfragen", "pfofol", cr ? "" : "on", " data-name=\""+nm+"\"")+(canMsg(u, PFO && PFO.prof) ? pfoPill("comment", "Nachricht", "pfochat") : cr ? "" : pfoPill("comment", "Nachricht", "pfochat", "off"))+more; }
function pfoNum(n){ return typeof fmtCount==="function" ? fmtCount(n) : n >= 10000 ? (Math.round(n/100)/10).toLocaleString("de-DE")+" Tsd." : n.toLocaleString("de-DE"); }
function pfoHead(){ var u = PFO.uid, st = frState(u), p = PFO.prof || {}, nm = chName(u) || p.name || "", cr = pfoCreator(), G = pfoTrips().filter(function(g){ return g.n; }); // G: Anzahl Reisen im Kopf
  var cnt = function(n, l){ return "<span class=\"pfo-n\"><b data-roll=\"pfo:"+esc(u)+":"+l+"\">"+(n==null ? "–" : esc(String(n)))+"</b>"+l+"</span>"; };
  var nc = PFO.busy ? 0 : pfoCountries().length;
  var first = cr ? cnt(PFO.subs==null ? null : pfoNum(PFO.subs), "Abonnenten") : cnt(typeof p.nFr==="number" ? pfoNum(p.nFr) : null, "Freunde");
  var stl = st==="requested" || st==="following" ? "Anfrage gesendet" : st==="inc" ? "Möchte mit dir befreundet sein" : "";
  return "<div class=\"chi-top\"><button type=\"button\" class=\"chi-x\" data-act=\"pfoback\" aria-label=\"Zurück\">"+ic("back")+"</button><span class=\"chi-tt\"></span>"+
      (chGone(u) ? "<span class=\"chi-sp\"></span>" : "<button type=\"button\" class=\"chi-x\" data-act=\"pfomore\" aria-label=\"Mehr\">"+ic("more")+"</button>")+"</div>"+
    "<div class=\"pfo-hd\">"+chAv(u, "chi-av pfo-av")+"<div class=\"pfo-id\"><b class=\"pfo-nm\">"+esc(nm || "…")+"</b>"+
      "<small>"+esc([p.nameLower ? "@"+p.nameLower : "", cr ? "Creator" : "", stl].filter(Boolean).join(" · "))+"</small>"+
      (chGone(u) ? "" : "<div class=\"pfo-cnt\">"+first+cnt(PFO.busy ? null : G.length, "Reisen")+cnt(PFO.busy ? null : nc, "Länder")+cnt(PFO.busy ? null : PFO.items.length, "Tipps")+"</div>")+"</div></div>"+
    (p.bio ? "<p class=\"pfo-bio\">"+esc(p.bio)+"</p>" : "")+
    "<div class=\"pfo-pls\">"+pfoBtns(u, st)+"</div>"+
    // Kreis-Reihe: nur selbst erstellte Highlights der Person (Ferdinand 07.12.: keine automatischen aus Reisen), siehe 09c-highlights.js
    (typeof pfoHlRow==="function" ? pfoHlRow(PFO) : ""); }
function pfoTabs(){ var fr = pfoIsFriend(PFO.uid);
  return "<div class=\"pfo-tabs\" role=\"tablist\">"+PFOTABS.filter(function(x){ return (x[0]!=="gem" && x[0]!=="mit") || fr; }).map(function(x){ var on = PFO.tab===x[0];
    return "<button type=\"button\" role=\"tab\" class=\"pfo-tb"+(on ? " on" : "")+"\" data-act=\"pfotab\" data-v=\""+x[0]+"\" aria-selected=\""+on+"\" aria-label=\""+x[2]+"\">"+ic(x[1])+"</button>"; }).join("")+"</div>"; }
function pfoStrip(g){ var P = pfoPhotos(g.items); if(!P.length) return "";
  return "<span class=\"pfo-strip\">"+P.slice(0, 3).map(function(x){ return "<span><img src=\""+x.u+"\" alt=\"\"></span>"; }).join("")+(P.length > 3 ? "<span class=\"pl\">+"+(P.length-3)+"</span>" : "")+"</span>"; }
function pfoTripsHTML(){ var C = pfoCountries(), G = pfoTrips(), h = "";
  if(C.length) h += "<div class=\"pfo-pass\"><div class=\"pfo-pl1\"><span>Reisepass · "+C.length+(C.length===1 ? " Land" : " Länder")+"</span></div><div class=\"pfo-stps\">"+
    C.map(function(c){ return "<span class=\"pfo-stp\" title=\""+esc(c.c)+"\">"+esc(c.cc || c.c.slice(0, 3).toUpperCase())+"<small>"+c.n+"</small></span>"; }).join("")+"</div></div>";
  var yr = "";
  h += "<div class=\"pfo-tl\">"+G.map(function(g){ var y = g.at ? String(new Date(g.at).getFullYear()) : "", out = "";
    if(y && y!==yr){ out += "<div class=\"pfo-yr\">"+y+"</div>"; yr = y; }
    return out+"<button type=\"button\" class=\"pfo-ti\" data-act=\"pfotrip\" data-v=\""+esc(g.n)+"\"><b>"+esc(g.n || "Weitere Orte")+"</b><small>"+esc([pfoMon(g.at), g.items.length+(g.items.length===1 ? " Ort" : " Orte"), g.mit ? "mit dir" : ""].filter(Boolean).join(" · "))+"</small>"+pfoStrip(g)+"</button>"; }).join("")+"</div>";
  return h; }
function pfoCard(r){ var th = (r.photos||[])[r.photos.length-1];
  return "<button type=\"button\" class=\"pfo-tc\" data-act=\"pfoitem\" data-k=\""+esc(r.key)+"\"><span class=\"pfo-tcv\">"+(th ? "<img src=\""+th+"\" alt=\"\">" : icon(r.c||"sight"))+pfoRate(r)+"</span>"+
    "<span class=\"pfo-tct\"><b>"+esc(r.n||"Ort")+"</b><small>"+esc([r.trip||"", r.note ? "„"+r.note.slice(0, 60)+"“" : CATNAME[r.c]||""].filter(Boolean).join(" · "))+"</small></span></button>"; }
function pfoTipsHTML(){ var L = PFO.items, cs = {}; L.forEach(function(r){ if(r.c) cs[r.c] = (cs[r.c]||0) + 1; });
  var cats = CATS.map(function(c){ return c[0]; }).filter(function(k){ return cs[k]; }), cat = cs[PFO.cat] ? PFO.cat : "";
  var chip = function(k, l){ return "<button type=\"button\" class=\"pfo-chip"+(cat===k ? " on" : "")+"\" data-act=\"pfocat\" data-v=\""+k+"\">"+esc(l)+"</button>"; };
  return (cats.length > 1 ? "<div class=\"pfo-chips\">"+chip("", "Alle")+cats.map(function(k){ return chip(k, CATNAME[k]); }).join("")+"</div>" : "")+
    "<div class=\"pfo-tgrid\">"+L.filter(function(r){ return !cat || r.c===cat; }).map(pfoCard).join("")+"</div>"; }
function pfoPhHTML(){ var P = pfoPhotos(PFO.items);
  return P.length ? "<div class=\"pfo-g3\">"+P.map(function(x){ return "<button type=\"button\" class=\"pfo-g\" data-act=\"pfoph\" data-k=\""+esc(x.r.key)+"\" data-i=\""+x.i+"\" aria-label=\""+esc(x.r.n||"Foto")+"\"><img src=\""+x.u+"\" alt=\"\"></button>"; }).join("")+"</div>"
    : chiEmpty("Noch keine Fotos veröffentlicht."); }
function pfoGemHTML(){ var u = PFO.uid, T0 = pfoShared(u), B = PFO.items.filter(function(r){ return isFinite(r.la) && chMatch({n:r.n, la:r.la, lo:r.lo}); }), h = "";
  h += "<div class=\"chi-lb\">Gemeinsame Reisen</div>"+(T0.length ? "<div class=\"chi-isl\">"+T0.map(function(id){ var t = S.trips[id];
      return "<button type=\"button\" class=\"chi-row\" data-act=\"pfomytrip\" data-trip=\""+esc(id)+"\"><span class=\"chi-ri\">"+ic("trip")+"</span><span class=\"chi-rt\">"+esc(t.name||"Reise")+"<small>"+esc(rangeLabel(t.start, t.end) || "")+"</small></span><span class=\"chi-rv\">"+ic("chev")+"</span></button>"; }).join("")+"</div>"
    : "<p class=\"note pfo-none\">Ihr wart noch auf keiner gemeinsamen Reise.</p>");
  h += "<div class=\"chi-lb\">Ihr beide wart hier</div>"+(B.length ? "<div class=\"chi-isl\">"+B.map(function(r){ var th = (r.photos||[])[r.photos.length-1];
      return "<button type=\"button\" class=\"chi-row\" data-act=\"pfoitem\" data-k=\""+esc(r.key)+"\"><span class=\"pfo-th\">"+(th ? "<img src=\""+th+"\" alt=\"\">" : icon(r.c||"sight"))+"</span><span class=\"chi-rt\">"+esc(r.n||"Ort")+"<small>"+esc(r.trip||CATNAME[r.c]||"")+"</small></span>"+pfoRate(r)+"</button>"; }).join("")+"</div>"
    : "<p class=\"note pfo-none\">Noch kein Ort, an dem ihr beide wart.</p>");
  return h; }
function pfoBody(){ var u = PFO.uid, L = PFO.items || [], tab = PFO.tab, h = "";
  if(chGone(u)) return chiEmpty("Dieses Konto wurde gelöscht.");
  if(tab==="gem" && !pfoIsFriend(u)) tab = PFO.tab = "trips";
  h += pfoTabs();
  if(PFO.busy) return h+skel(3);
  if(PFO.err) return h+chiEmpty(PFO.err);
  var hint = PFO.src==="pub" ? "<p class=\"note pfo-hint\">"+ic("globe")+"<span>Nur öffentliche Orte."+(pfoIsFriend(u) ? "" : " Werdet Freunde, um mehr zu sehen.")+"</span></p>" : "";
  if(tab==="gem") return h+"<div class=\"pfo-body\">"+pfoGemHTML()+"</div>";
  if(tab==="mit") return h+"<div class=\"pfo-body\">"+(pfoIsFriend(u) ? tgFHTML(u) : chiEmpty("Fotos, auf denen jemand markiert ist, sehen nur Freunde."))+"</div>";
  if(!L.length) return h+chiEmpty((chName(u) || "Diese Person")+" hat noch keine Orte veröffentlicht.")+hint;
  h += "<div class=\"pfo-body\">"+(tab==="trips" ? pfoTripsHTML() : tab==="tips" ? pfoTipsHTML() : tab==="ph" ? pfoPhHTML() : "<div class=\"chi-map pfo-map\" id=\"pfoMap\"></div>")+"</div>";
  return h+hint; }
function pfoTripHTML(){ var g = pfoTrips().filter(function(x){ return x.n===PFO.trip; })[0] || {n:PFO.trip, items:[]};
  return "<div class=\"chi-top\"><button type=\"button\" class=\"chi-x\" data-act=\"pfoup\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">"+esc(g.n || "Weitere Orte")+"</b><span class=\"chi-sp\"></span></div>"+
    "<div class=\"chi-lb\">"+esc([g.items.length+(g.items.length===1 ? " Ort" : " Orte"), g.mit ? "gemeinsame Reise" : ""].filter(Boolean).join(" · "))+"</div><div class=\"pfo-tgrid\">"+g.items.map(pfoCard).join("")+"</div>"; }
function pfoRender(keep){ var el = $("pfoView"); if(!el || !PFO) return; var sc = el.scrollTop; pfoMapStop();
  el.className = "chi pfo"+(PFO.trip==null ? " main" : "")+(el.classList.contains("on") ? " on" : "");
  el.innerHTML = "<div class=\"chi-in\">"+(PFO.trip!=null ? pfoTripHTML() : pfoHead()+pfoBody())+"</div>";
  if(keep) el.scrollTop = sc;
  if(PFO.tab==="mit") tgFill(el);
  if(PFO.trip==null && PFO.tab==="map" && !PFO.busy) pfoMap(); }
// Unterseite (eine Reise): von rechts herein, zurück nach rechts weg – wie die Chat-Info
function pfoGo(trip){ if(!PFO) return; var el = $("pfoView"), dir = reduceMotion ? 0 : trip!=null ? 1 : -1, gh = null, sc = el.scrollTop;
  if(dir){ var old = el.querySelector(".chi-in"); gh = document.createElement("div"); gh.className = "chi pfo on chi-gh "+(dir > 0 ? "under" : "over"); gh.setAttribute("aria-hidden", "true");
    if(old){ old.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); gh.appendChild(old); } document.body.appendChild(gh); gh.scrollTop = sc; }
  if(trip!=null) PFO.sc = sc; PFO.trip = trip; pfoRender(); el.scrollTop = trip!=null ? 0 : (PFO.sc || 0);
  if(gh){ el.classList.remove("chi-fwd"); void el.offsetWidth; if(dir > 0) el.classList.add("chi-fwd"); else gh.classList.add("out");
    clearTimeout(pfoGo.t); pfoGo.t = setTimeout(function(){ el.classList.remove("chi-fwd"); document.querySelectorAll(".pfo.chi-gh").forEach(function(g){ g.remove(); }); }, 540); } }
var PFOMAP = null;
function pfoMapStop(){ if(PFOMAP){ try { PFOMAP.remove(); } catch(e){} PFOMAP = null; } }
function pfoMap(){ var el = $("pfoMap"), L = (PFO.items||[]).filter(function(r){ return isFinite(r.la) && isFinite(r.lo); }); if(!el || !window.maplibregl || !L.length) return;
  var b = new maplibregl.LngLatBounds(); L.forEach(function(r){ b.extend([r.lo, r.la]); });
  try { var m = PFOMAP = new maplibregl.Map({container:el, style:STYLE_URL, bounds:b, fitBoundsOptions:{padding:40, maxZoom:14}, attributionControl:false, dragRotate:false, touchPitch:false, pitchWithRotate:false, maxPitch:0, fadeDuration:0, maxTileCacheSize:40, pixelRatio:Math.min(2, window.devicePixelRatio || 1)});
    L.forEach(function(r){ var e = document.createElement("button"); e.type = "button"; e.className = "pfo-mk"; e.setAttribute("aria-label", r.n || "Ort");
      e.addEventListener("click", function(ev){ ev.stopPropagation(); pfoItem(r.key); });
      new maplibregl.Marker({element:e}).setLngLat([r.lo, r.la]).addTo(m); });
  } catch(e){ el.remove(); } }
// Ort antippen (Ferdinand 10.12.2026): Ortskarte in Stufe Mittel über der Profilseite – man bleibt auf dem Profil, keine Kartenansicht.
// Fotos stehen in der Karte (Antippen = Vollbild wie bisher), × / Wegwischen / Tipp daneben schließt nur die Karte.
// Ort aus einer eigenen Reise (auch als Mitreisende): dieselbe Ortskarte wie auf der Karte (Ferdinand 10.12.2026, IMG_3409/3410)
function pfoOwn(r){ var k = String((r && r.id) || ""); if(!k) return null; var hit = null;
  Object.keys(S.trips).some(function(tid){ var c = tid.replace(/[^A-Za-z0-9_-]/g, ""), t = S.trips[tid], pid = c && k.indexOf(c+"_")===0 ? k.slice(c.length+1) : "";
    if(pid && t && t.places && t.places[pid]){ hit = {tid:tid, pid:pid}; return true; } return false; }); return hit; }
function pfoItem(k){ var r = DC.byKey[k]; if(!r) return;
  var own = pfoOwn(r);
  if(own){ if(own.tid!==S.cur) tripSwitch(own.tid); document.body.classList.add("pfcard"); select(own.pid); return; }
  poiSel = {n:r.n, cls:"", sub:"", c:r.c || "sight", la:r.la, lo:r.lo, addr:r.addr || "", rk:k, ph:(r.photos || []).slice()};
  document.body.classList.add("pfcard"); sel = null; select("poi"); }
// Karte über dem Profil schließen (Profil zu, Seitenwechsel)
function pfCardOff(){ if(!document.body.classList.contains("pfcard")) return; document.body.classList.remove("pfcard"); if(sel){ if(jp && !$("jPop").hidden) closeJPop(); sel = null; poiSel = null; renderCard(); } }
// Tipp auf das Profil daneben schließt nur die Karte (BEWEGUNG.md Block 4 Nr. 3)
document.addEventListener("click", function(e){ if(!document.body.classList.contains("pfcard") || !e.target.closest || !e.target.closest("#profView,#pfoView")) return;
  var c = $("card"); if(!c || c.hidden) return; e.stopPropagation(); e.preventDefault(); wegAct(c, "close"); }, true);
function pfoMore(){ if(!PFO) return; var u = PFO.uid, st = frState(u), nm = atn(chName(u) || ""), cr = pfoCreator();
  var soon = function(t){ return "<button type=\"button\" class=\"pfo-soon\" data-act=\"pfosoon\" aria-disabled=\"true\"><span>"+esc(t)+"</span><small>noch nicht verfügbar</small></button>"; };
  var sub = (st==="friend" || cr) && typeof aboOn==="function" ? "<button type=\"button\" data-act=\"pfosub\"><span>"+(aboOn(u) ? "Abonniert" : "Abonnieren")+"</span>"+(aboOn(u) ? ic("ok") : "")+"</button>" : "";
  var h = "<div class=\"pop-card pfo-menu\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Mehr\"><div class=\"pop-head\"><h4>"+esc(nm)+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list\">"+
    sub+soon("Profil teilen")+
    (st==="friend" ? "<button type=\"button\" class=\"del\" data-act=\"pfounf\">Freundschaft beenden</button>" : st==="requested" || st==="following" ? "<button type=\"button\" data-act=\"pfounf\">Anfrage zurückziehen</button>" : "")+
    "<button type=\"button\" class=\"del\" data-act=\"pfoblk\">"+(isBlocked(u) ? "Nicht mehr blockieren" : "Blockieren")+"</button>"+soon("Melden")+"</div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false; }
function pfoChat(){ if(!PFO) return; var u = PFO.uid; if(!canMsg(u, PFO.prof)){ toast(isBlocked(u) ? "Du hast diese Person blockiert." : "Chatten könnt ihr, sobald ihr befreundet seid.", false); return; }
  var cid = chWith(u); if(!cid) return;
  // Zurück aus diesem Chat führt wieder auf dieses Profil (Ferdinand 07.12.2026), samt Chat und Chat-Info darunter
  var el = $("pfoView"), bk = {to:cid, uid:u, prev:chOpen || null, info:!!CHI, pfo:PFO, html:el ? el.innerHTML : "", cls:el ? el.className : "chi pfo on", sc:el ? el.scrollTop : 0};
  if(CHI && CHI.cid===cid && chOpen===cid){ pfoClose(); chiClose(); CHBK = bk; return; }   // derselbe Chat liegt schon darunter: Profil und Info schieben sich weg
  CHBK = bk; pfoClose(true); chiClose(true); openChPage(cid); }
function pfoUnf(){ var u = PFO && PFO.uid, st = u && frState(u); if(!u) return; closeCatPop();
  if(st==="friend") askConfirm("Freundschaft mit "+atn(chName(u))+" beenden?", "Kein Chat, keine Einladungen und keine „Freunde“-Inhalte mehr. Gemeinsame Reisen bleiben.", "Beenden", function(){ folUnfollow(u); pfoLater(u); });
  else { folUnfollow(u); pfoLater(u); } }
function pfoLater(u){ [700, 1800].forEach(function(ms){ setTimeout(function(){ if(PFO && PFO.uid===u){ var want = pfoIsFriend(u) ? "recs" : "pub"; if(!PFO.busy && PFO.src && PFO.src!==want){ PFO.busy = true; pfoLoad(); } pfoRender(true); } }, ms); }); }
function pfoAct(a, t){ var u = PFO && PFO.uid;
  if(!u){ // eigenes Profil (Reiter Tipps/Fotos nutzen dieselben Bausteine)
    if(a==="pfocat" && PFME){ PFME.cat = t.getAttribute("data-v"); renderProfile(); }
    else if(a==="pfoph") dcFull(t.getAttribute("data-k"), t.getAttribute("data-i"));
    else if(a==="pfoitem") pfoItem(t.getAttribute("data-k"));
    return; }
  switch(a){
    case "pfoback": pfoClose(); break;
    case "pfoup": pfoGo(null); break;
    case "pfotab": PFO.tab = t.getAttribute("data-v"); pfoRender(true); break;
    case "pfocat": PFO.cat = t.getAttribute("data-v"); pfoRender(true); break;
    case "pfotrip": pfoGo(t.getAttribute("data-v")); break;
    case "pfoitem": pfoItem(t.getAttribute("data-k")); break;
    case "pfoph": dcFull(t.getAttribute("data-k"), t.getAttribute("data-i")); break;
    case "pfomore": case "pfofr": pfoMore(); break;
    case "pfochat": pfoChat(); break;
    case "pfofol": folFollow(u, chName(u)); pfoLater(u); break;
    case "pfoacc": folAccept(u); pfoLater(u); break;
    case "pforej": folDecline(u); pfoLater(u); break;
    case "pfounf": pfoUnf(); break;
    case "pfoblk": closeCatPop(); blkSet(u, chName(u), !isBlocked(u), function(){ pfoLater(u); }); break;
    case "pfosub": closeCatPop(); if(typeof aboSet==="function" && typeof aboOn==="function"){ var on = !aboOn(u); aboSet(u, on); pfoLater(u); } else toast("Noch nicht verfügbar", false); break;
    case "pfomytrip": var tid = t.getAttribute("data-trip"); pfoClose(true); chiClose(true); closeChPage(); if(S.trips[tid] && tid!==S.cur){ grpSel = ""; S.cur = tid; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); } break;
    case "pfoinv": case "pfosoon": toast("Noch nicht verfügbar", false); break;
  }
}
