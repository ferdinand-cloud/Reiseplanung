/* ---------- Bewertungen an einem Ort: Freunde (Empfehlungen) und öffentlich (vorgesehen) ---------- */
var rvTab = "friends";
function friendRecs(p){
  if(!p || !hasLoc(p)) return [];
  if(acct.user && FR.friends.length && !DC.busy && Date.now() - DC.at > 300000) dcLoad();
  var nm = (p.n||"").toLowerCase().slice(0, 6);
  return tripRevs(p).concat(DC.items.filter(function(r){ if(!r.la || recFromMyTrip(r)) return false; var d = dist(p, r); return d < 40 || (d < 150 && (r.n||"").toLowerCase().slice(0, 6)===nm); }));
}
/* Bewertungen der Mitreisenden am selben Ort der offenen Reise (jeder bewertet selbst, siehe rateAll) – erscheinen unter „Freunde“ */
function tripRevs(p){
  var t = T(); if(!p || !t || !p.id || t.places[p.id]!==p) return [];
  var me = rateWho(S.cur), out = [];
  rateAll(t, S.cur, p.id).forEach(function(x){ if(x.uid===me || (x.uid===rateMe())) return;
    out.push({key:x.uid+"/trip", by:x.uid, fname:chName(x.uid), rating:x.v, ov:x.ov, trip:t.name||"", mit:1}); chProf(x.uid); });
  return out;
}
function rvChips(p, act){ act = act || "rvopen"; var tb = act==="rvtab";
  var fr = friendRecs(p), best = fr.reduce(function(m, r){ return r.rating && (!m || rateRank(r.rating) < rateRank(m)) ? r.rating : m; }, 0), RR = RATES.filter(function(x){ return x[0]===best; })[0];
  var gr = 0, nm0 = (p.n||"").toLowerCase().slice(0, 6), pn = PUB.items.filter(function(r){ var d = r.la ? dist(p, r) : 1e9; return !pubHidden()[r.pid] && (d < 40 || (d < 150 && (r.n||"").toLowerCase().slice(0, 6)===nm0)); });
  if(fr.length && !tb) return "<div class=\"rvchips rv1\"><button type=\"button\" class=\"rvc\" data-act=\"rvopen\" data-v=\"public\" aria-label=\"Öffentliche Bewertungen\" title=\"Öffentlich\"><span class=\"rvi\">"+ic("globe", "ii")+"</span><span><small>"+(pn.length ? pn.length+(pn.length===1 ? " Empfehlung" : " Empfehlungen") : gr ? "★ "+String(gr).replace(".", ",")+" (Google)" : "Öffentlich: bald")+"</small></span></button></div>";
  return "<div class=\"rvchips\"><button type=\"button\" class=\"rvc"+(fr.length?" on":"")+"\" data-act=\""+act+"\" data-v=\"friends\""+(tb ? " aria-pressed=\""+(rvTab==="friends" && fr.length > 0)+"\"" : "")+" aria-label=\"Bewertungen von Freunden\" title=\"Freunde\"><span class=\"rvi\">"+ic("friends", "ii")+"</span><span><small>"+(fr.length ? (RR ? fr.length+" · <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : fr.length+(fr.length===1?" Empfehlung":" Empfehlungen")) : "Freunde: keine")+"</small></span></button>"+
    "<button type=\"button\" class=\"rvc\" data-act=\""+act+"\" data-v=\""+(tb && rvTab==="public" ? "friends" : "public")+"\""+(tb ? " aria-pressed=\""+(rvTab==="public")+"\"" : "")+" aria-label=\"Öffentliche Bewertungen\" title=\"Öffentlich\"><span class=\"rvi\">"+ic("globe", "ii")+"</span><span><small>"+(pn.length ? pn.length+(pn.length===1 ? " Empfehlung" : " Empfehlungen") : gr ? "★ "+String(gr).replace(".", ",")+" (Google)" : "Öffentlich: bald")+"</small></span></button></div>";
}
/* „3 Freunde empfehlen das“: verschiedene Freunde mit guter Bewertung (ab „Nice“, Highlight oder ohne Bewertung veröffentlicht) */
function frWho(p){
  var seen = {}, out = [];
  friendRecs(p).forEach(function(r){ var u = r.by || r.key.split("/")[0]; if(seen[u]) return; if(r.rating && rateRank(r.rating) > 4 && !r.hl) return; seen[u] = 1; out.push({uid:u, name:r.fname || r.name || "Freund", rating:r.rating, hl:r.hl}); });
  return out;
}
/* ---------- Bewertungen von Freunden: Entwurf A „Überblick mit Balken“, Ortskarte A1 „Säulen mit Zahlen“ (Ferdinand 11.12.2026) ----------
   Ortskarte: Mittelwert + Säule je Stufe mit Zahl. Ort-Detail: Kopf, Balken je Stufe, höchstens 2 Tipps, „Alle … Bewertungen“ öffnet die Liste
   als Bereich von unten (#rvPop) mit Filter je Stufe. Stufen ohne Farbe (Designsprache: nur Tage sind farbig). */
var RVCH = "<svg class=\"rv-ch\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M8 5l5 5-5 5\"/></svg>";
var RVSTAR = "<svg class=\"rv-st\" viewBox=\"0 0 24 24\" fill=\"currentColor\" role=\"img\" aria-label=\"Highlight\"><path d=\"M12 3.5l2.6 5.3 5.8.8-4.2 4.1 1 5.8L12 16.8l-5.2 2.7 1-5.8-4.2-4.1 5.8-.8z\"/></svg>";
function rvUid(r){ return r.by || String(r.key||"").split("/")[0]; }
function rvLbl(v){ var R = RATES.filter(function(x){ return x[0]===v; })[0]; return R ? R[1] : ""; }
// Reihenfolge: Mitreisende zuerst, dann beste Stufe, mit Text vor ohne, neueste zuerst
function rvSorted(p){ return friendRecs(p).slice().sort(function(a, b){ return (b.mit?1:0) - (a.mit?1:0) || rateRank(a.rating) - rateRank(b.rating) || (b.note?1:0) - (a.note?1:0) || (b.at||0) - (a.at||0); }); }
// Zahlen je Stufe und Mittelwert: Durchschnitt der Rangplätze (1 = Outstanding … 7 = Bad), als Stufenname
function rvStat(fr){ var c = {}, max = 0, sum = 0, n = 0;
  fr.forEach(function(r){ var k = rateRank(r.rating); if(k > RATES.length) return; c[r.rating] = (c[r.rating]||0) + 1; if(c[r.rating] > max) max = c[r.rating]; sum += k; n++; });
  var avg = n ? sum/n : 0;
  return {c:c, max:max, n:n, avg:avg, avL:n ? RATES[Math.min(RATES.length, Math.max(1, Math.round(avg))) - 1][1] : "", hl:fr.filter(function(r){ return r.hl; }).length}; }
function rvFaces(list, n){ return "<span class=\"rv-faces\">"+list.slice(0, n).map(function(r){ return chAv(rvUid(r), "rv-av"); }).join("")+"</span>"; }
function rvSub(r){ return [r.mit ? "Mitreisend" : "", r.trip, r.at ? new Date(r.at).toLocaleDateString("de-DE", {month:"short", year:"numeric"}) : ""].filter(Boolean).join(" · "); }
function rvRow(r){ var l = rvLbl(r.rating), sub = rvSub(r);
  return "<div class=\"rv-row\">"+chAv(rvUid(r), "rv-av")+"<div class=\"rv-rt\"><div class=\"rv-r1\"><b>"+esc(atn(r.fname||"Freund"))+"</b><span>"+(r.hl ? RVSTAR : "")+esc(l)+(r.ov ? (l ? " · " : "")+"Overrated" : "")+"</span></div>"+
    (sub ? "<small>"+esc(sub)+"</small>" : "")+(r.note ? "<p>"+esc(r.note)+"</p>" : "")+recCmHTML(r, "rv-cm")+
    (r.photos && r.photos.length ? "<div class=\"rvph\">"+r.photos.map(function(u, i){ return "<button type=\"button\" class=\"rvph-b\" data-act=\"dcfull\" data-k=\""+esc(r.key)+"\" data-i=\""+i+"\" aria-label=\"Foto "+(i+1)+" ansehen\"><img src=\""+imgQ(u)+"\" alt=\"\" loading=\"lazy\"></button>"; }).join("")+"</div>" : "")+"</div></div>"; }
/* Ortskarte: ab 3 Bewertungen Mittelwert + Säulen (A1), darunter eine ruhige Zeile mit Namen */
function frLine(p){
  var fr = rvSorted(p); if(!fr.length) return "";
  var s = rvStat(fr), nF = fr.length+(fr.length===1 ? " Freund" : " Freunde");
  if(s.n < 3){ var nm = fr.slice(0, 2).map(function(r){ return atn(r.fname||"Freund"); });
    return "<button type=\"button\" class=\"rvk rvk-s\" data-act=\"rvopen\" data-v=\"friends\">"+rvFaces(fr, 3)+"<span class=\"rvk-t\"><b>"+(fr.length < 3 ? esc(nm.join(" und ")) : nF)+"</b>"+(s.n ? "<small>"+(s.n===1 && fr.length===1 ? "" : "Ø ")+esc(s.avL)+"</small>" : "<small>"+(fr.length===1 ? "empfiehlt das" : "empfehlen das")+"</small>")+"</span>"+RVCH+"</button>"; }
  return "<button type=\"button\" class=\"rvk\" data-act=\"rvopen\" data-v=\"friends\" aria-label=\""+nF+", im Schnitt "+esc(s.avL)+"\"><span class=\"rvk-top\"><span class=\"rvk-t\"><b>Ø "+esc(s.avL)+"</b><small>"+nF+"</small></span>"+RVCH+"</span>"+
    "<span class=\"rvk-cols\" aria-hidden=\"true\">"+RATES.map(function(R){ var n = s.c[R[0]]||0; return "<span"+(n ? "" : " class=\"z\"")+"><em>"+n+"</em><i style=\"height:"+Math.max(3, Math.round(30*n/s.max))+"px\"></i></span>"; }).join("")+"<u style=\"left:"+(100*(s.avg - .5)/RATES.length).toFixed(1)+"%\"></u></span>"+
    "<span class=\"rvk-ax\" aria-hidden=\"true\"><span>"+RATES[0][1]+"</span><span>"+RATES[RATES.length-1][1]+"</span></span></button>";
}
function rvPubVal(p){ var gr = 0, nm0 = (p.n||"").toLowerCase().slice(0, 6), pn = PUB.items.filter(function(r){ var d = r.la ? dist(p, r) : 1e9; return !pubHidden()[r.pid] && (d < 40 || (d < 150 && (r.n||"").toLowerCase().slice(0, 6)===nm0)); });
  return pn.length ? pn.length+(pn.length===1 ? " Empfehlung" : " Empfehlungen") : gr ? "★ "+String(gr).replace(".", ",")+" (Google)" : "bald"; }
function rvSection(p){
  var fr = rvSorted(p);
  if(!fr.length){ // ohne Freunde wie bisher: Freunde | Öffentlich nebeneinander in einer Insel
    var h0 = "<div class=\"jp-sec rvsec\"><div class=\"jp-isl rvisl\">"+rvChips(p, "rvtab");
    if(rvTab!=="friends"){ var gb0 = gBlock(p); h0 += gb0 || "<div class=\"rvsoon\"><p>Hier erscheinen künftig Bewertungen aller Nutzer zu diesem Ort – getrennt von denen deiner Freunde.</p></div>"; }
    return h0+"</div></div>"; }
  var s = rvStat(fr), few = fr.length <= 3, show = few ? fr : fr.filter(function(r){ return r.note; }).slice(0, 2);
  var h = "<div class=\"jp-sec rvsec rv\"><div class=\"jp-isl rv-isl\"><div class=\"rv-hd\">"+rvFaces(fr, 3)+"<div class=\"rv-ht\"><b>"+fr.length+(fr.length===1 ? " Freund" : " Freunde")+"</b>"+
    (s.n || s.hl ? "<small>"+[s.n ? (s.n > 1 ? "Ø " : "")+s.avL : "", s.hl ? s.hl+(s.hl===1 ? " Highlight" : " Highlights") : ""].filter(Boolean).join(" · ")+"</small>" : "")+"</div></div>";
  if(s.n >= 3) h += "<div class=\"rv-bars\">"+RATES.map(function(R){ var n = s.c[R[0]]||0;
    return "<button type=\"button\" class=\"rv-bar"+(n ? "" : " z")+"\""+(n ? " data-act=\"rvall\" data-v=\""+R[0]+"\"" : " disabled")+" aria-label=\""+R[1]+": "+n+"\"><span>"+R[1]+"</span><i><b style=\"width:"+Math.round(100*n/s.max)+"%\"></b></i><em>"+n+"</em></button>"; }).join("")+"</div>";
  h += show.map(rvRow).join("");
  if(!few) h += "<button type=\"button\" class=\"rv-all\" data-act=\"rvall\" data-v=\"0\"><span>Alle "+fr.length+" Bewertungen</span>"+RVCH+"</button>";
  var gb = gBlock(p);
  return h+"</div><div class=\"jp-isl rv-pub\"><div class=\"rv-pr\"><span class=\"rv-ic\">"+ic("globe", "ii")+"</span><span class=\"rv-pt\">Öffentlich</span><span class=\"rv-pv\">"+esc(rvPubVal(p))+"</span></div>"+(gb ? "<div class=\"rv-pg\">"+gb+"</div>" : "")+"</div></div>";
}
/* Alle Bewertungen eines Orts: Bereich von unten mit Filter je Stufe (feste Höhe, damit beim Filtern nichts springt) */
var RVA = null;
function rvAllP(){ return RVA ? (RVA.poi ? poiSel : P(RVA.pid)) : null; }
function rvAllOpen(v){ var poi = sel==="poi" && poiSel && !(jp && $("jPop") && !$("jPop").hidden), pid = poi ? "" : ((jp && jp.pid) || sel);
  if(!poi && !P(pid)) return; RVA = {pid:pid, poi:poi, f:+v || 0}; rvAllRender(); }
function rvAllClose(){ RVA = null; var el = $("rvPop"); if(el) el.hidden = true; }
function rvAllRender(){
  var p = rvAllP(); if(!p){ rvAllClose(); return; }
  var fr = rvSorted(p); if(!fr.length){ rvAllClose(); return; }
  var s = rvStat(fr); if(RVA.f && !s.c[RVA.f]) RVA.f = 0;
  var el = buPop("rvPop", rvAllClose);
  var list = RVA.f ? fr.filter(function(r){ return r.rating===RVA.f; }) : fr;
  var flt = "<div class=\"rv-flt\" role=\"tablist\" aria-label=\"Stufe\"><button type=\"button\" role=\"tab\" data-act=\"rvflt\" data-v=\"0\" aria-selected=\""+!RVA.f+"\">Alle<small>"+fr.length+"</small></button>"+
    RATES.map(function(R){ var n = s.c[R[0]]||0; return n ? "<button type=\"button\" role=\"tab\" data-act=\"rvflt\" data-v=\""+R[0]+"\" aria-selected=\""+(RVA.f===R[0])+"\">"+R[1]+"<small>"+n+"</small></button>" : ""; }).join("")+"</div>";
  var fx = el.querySelector(".rv-flt"), fl = fx && !el.hidden ? fx.scrollLeft : 0;
  buShow(el, "<div class=\"pop-card rv-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Bewertungen von Freunden\">"+buHead(fr.length+(fr.length===1 ? " Freund" : " Freunde")+" · "+esc(p.n||"Ort"), "data-act=\"rvallx\"")+
    (s.n ? flt : "")+"<div class=\"rv-list\"><div class=\"rv-isl\">"+list.map(rvRow).join("")+"</div></div></div>");
  var hd = el.querySelector(".pop-head"); if(hd) el.firstElementChild.style.setProperty("--rvh", hd.offsetHeight+"px");   // Filterzeile klebt direkt unter dem Kopf
  var nf = el.querySelector(".rv-flt"); if(nf){ nf.scrollLeft = fl; var on = nf.querySelector("[aria-selected=true]"); if(on && on.scrollIntoView && (on.offsetLeft < nf.scrollLeft || on.offsetLeft + on.offsetWidth > nf.scrollLeft + nf.clientWidth)) nf.scrollLeft = Math.max(0, on.offsetLeft - 16); }
}
/* ---------- Listenansicht: besuchte Orte, Highlights und Fotos einer Reise ---------- */
var lsPage = false, lsTab = "places", lsFilter = "all", lsVis = "all";
function openLsPage(){ closeMenus(); closeChPage(); closeGsPage(); closeProfile(); closeNtPage(); closeDcPage(); lsPage = true; renderLs(); $("lsView").hidden = false; navActive(); }
function closeLsPage(){ if(!lsPage) return; if(FBR.ctx==="ls") fbClose(true); lsPage = false; $("lsView").hidden = true; navActive(); }
function lsGoMap(pid){
  closeLsPage(); var p = P(pid); if(!p) return;
  var dk = dayOf(pid); if(dk) cur = dk; tab = dk ? "day" : "wish"; renderAll(); select(pid);
  // wie im Tagesplan: Planung ganz einklappen, Pop-up offen, Punkt mit Abstand darüber
  if(!desktop.matches && hasLoc(p)){ setSheet("min"); setTimeout(function(){ revealPoint(p, 16, true); }, 60); } else revealPoint(p, 16, true);
}
/* Reise-Auswahl der Liste: ein Dropdown statt Chips nebeneinander (bei 30+ Reisen sonst unübersichtlich), ab 6 Reisen mit Suche */
function lsTripIds(){ return liveIds().filter(function(id){ return !isViewerOf(id); }).sort(function(a, b){ var A = S.trips[a]||{}, B = S.trips[b]||{}; return nowFirst(A, B) || (B.opt?1:0) - (A.opt?1:0) || (B.start||"").localeCompare(A.start||""); }); }
function lsTripSub(t){ return TSTAT[tripStatus(t)]+(!t.opt && t.start && t.end ? " · "+shortD(t.start)+"–"+shortD(t.end)+(t.end.slice(0, 4) ? " "+t.end.slice(0, 4) : "") : ""); }
function lsTripDD(cur){ var t = cur && S.trips[cur], zz = t && t.ziel, sub = t ? (zz ? "Ziel" : t.opt || !t.start ? TSTAT[tripStatus(t)] : rangeLabel(t.start, t.end)) : "";
  return "<div class=\"ls-dds ls-tripdds\"><button type=\"button\" class=\"ls-dd ls-tripdd\" data-act=\"lstrippick\" aria-haspopup=\"menu\" aria-label=\"Reise wählen\">"+
    (t ? (zz ? "<span class=\"dc-tz\">"+ZBM+"</span>" : "")+"<span class=\"ls-ddg\"><span class=\"ls-ddn\">"+esc(t.name||"Reise")+"</span>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</span>" : "<span class=\"ls-ddn\">Reise wählen</span>")+CHEV+"</button></div>"; }
/* Reise-Auswahl der Liste wie im Reise-Menü (Entwurf C1, 07.12.2026): oben die gewählte Reise + Umschalter Ansicht/Bearbeiten,
   darunter Suche und Reiter Aktuell · Ziele · Vergangen (die Liste zeigt nur eigene Reisen, darum ohne „Beobachtet“) */
var lsTmTab = "now", lsTmQ = "";
function lsTmLists(){ return {now:scopeNow("ls"), z:zielIds(), past:scopePast("ls")}; }
function lsTmBody(){
  var L = lsTmLists(), cur = scopeCur("ls"), zz = lsTmTab==="z", ids = L[lsTmTab] || [], TB = [["now", "Aktuell"], ["z", "Ziele"], ["past", "Vergangen"]];
  var ph = zz ? "In Zielen suchen" : lsTmTab==="past" ? "In vergangenen Reisen suchen" : "In aktuellen Reisen suchen";
  var h = "<input type=\"search\" class=\"tm-q ls-tq fg-keep\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" value=\""+esc(lsTmQ)+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\">";
  h += "<div class=\"tm-tabs\" role=\"tablist\">"+TB.map(function(x){ return "<button type=\"button\" class=\"fg-keep\" role=\"tab\" data-act=\"lsttab\" data-k=\""+x[0]+"\" aria-selected=\""+(x[0]===lsTmTab)+"\">"+x[1]+"<small>"+(L[x[0]] || []).length+"</small></button>"; }).join("")+"</div>";
  var q = lsTmQ.trim().toLowerCase(), n = 0, rows = ids.map(function(id){ var x = S.trips[id]; if(!x) return "";
    var frn = ((x.name||"")+" "+(zz ? (x.orte||[]).map(function(o){ return o.n||""; }).join(" ") : (x.start||"").slice(0, 4))).toLowerCase(), hid = q && frn.indexOf(q) < 0; if(!hid) n++;
    var sb = zz ? esc([zOpenPl(id).length+" gemerkt", zVisited(id).length ? zVisited(id).length+" besucht" : ""].filter(Boolean).join(" · ")) : tstatHTML(x)+esc(x.opt ? "" : " · "+rangeLabel(x.start, x.end));
    return "<button type=\"button\" class=\"tm-row\" "+(zz ? "data-act=\"scopeset\" data-ctx=\"ls\" data-v=\""+esc(id)+"\"" : "data-act=\"lstrip\" data-trip=\""+esc(id)+"\"")+" data-frn=\""+esc(frn)+"\" aria-current=\""+(id===cur)+"\""+(hid ? " hidden" : "")+"><span class=\"sc-dot\">"+(zz ? ZBM : ic("trip"))+"</span><span class=\"tm-rn\"><b>"+esc(x.name || (zz ? "Ziel" : "Reise"))+"</b><small>"+sb+"</small></span>"+(id===cur ? "<i class=\"ck\">✓</i>" : "")+"</button>"; }).join("");
  var none = zz ? "Noch keine Ziele" : lsTmTab==="past" ? "Noch keine vergangenen Reisen" : "Keine aktuelle oder geplante Reise";
  return h+"<div class=\"tm-list\">"+rows+"<p class=\"tm-none\""+(n ? " hidden" : "")+">"+(ids.length ? "Nichts gefunden" : none)+"</p></div>"; }
function lsTripMenu(btn){
  var cur = scopeCur("ls"), L = lsTmLists(); lsTmQ = ""; lsTmTab = Z(cur) && L.z.indexOf(cur) > -1 ? "z" : L.past.indexOf(cur) > -1 ? "past" : "now";
  jpPopover("lst", btn, curTopHTML("ls")+finRow()+"<div class=\"ls-tmb\">"+lsTmBody()+"</div>", "lstrip"); }
function lsTmRefresh(){ var b = document.querySelector("#jpMenu .ls-tmb"); if(b) b.innerHTML = lsTmBody(); }
// Suche filtert nur die Zeilen (Tastatur bleibt offen)
document.addEventListener("input", function(e){ var q = e.target; if(!q.classList || !q.classList.contains("ls-tq")) return;
  lsTmQ = q.value; var v = lsTmQ.trim().toLowerCase(), m = q.closest("#jpMenu"), n = 0, all = 0; if(!m) return;
  m.querySelectorAll(".tm-list [data-frn]").forEach(function(b){ all++; var on = !v || b.getAttribute("data-frn").indexOf(v) > -1; b.hidden = !on; if(on) n++; });
  var e0 = m.querySelector(".tm-none"); if(e0){ e0.hidden = !!n; if(!n && all) e0.textContent = "Nichts gefunden"; } });
/* Filter der Liste in einem Menü: was angezeigt wird (alle besuchten / noch nicht bewertet) und Sichtbarkeit; bleibt beim Wählen offen */
function lsFiltMenu(){
  var it = function(act, v, lbl, n, on, ico){ return "<button type=\"button\" class=\"fg-keep\" role=\"menuitemradio\" data-act=\""+act+"\" data-v=\""+v+"\" aria-checked=\""+on+"\">"+(ico ? "<span class=\"ai vlc-"+v+"\">"+ico+"</span>" : "")+"<span class=\"cm-t\"><b>"+lbl+"</b></span>"+(n!=null ? "<small class=\"ls-n\">"+n+"</small>" : "")+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  var h = "<div class=\"vp-h\">Anzeigen</div>"+it("lsfilt", "all", "Alle besuchten", LSCNT.all, lsFilter==="all")+it("lsfilt", "unrated", "Noch nicht bewertet", LSCNT.unrated, lsFilter==="unrated");
  if(canPriv()) h += "<div class=\"vp-h ls-fh\">Sichtbarkeit</div>"+it("lsvis", "all", "Alle", null, lsVis==="all")+["priv","trip","pub"].map(function(v){ return it("lsvis", v, VISLBL[v], LSCNT.vis[v], lsVis===v, visIco(v)); }).join("");
  return h; }
function lsFiltRefresh(){ var m = $("jpMenu"), b = document.querySelector("#lsView [data-act=lsfiltpick]"); if(m && !m.hidden && b && !b.hidden){ m.innerHTML = lsFiltMenu(); } else closeJpMore(); }
/* Tage in der Liste ein- und ausklappen (Ferdinand 10.12.2026): Kopf antippen klappt den Tag zu bzw. auf, wie die Tage im Planer.
   Zustand je Reise und Gerät (rp-lsfold), bleibt beim Zurückkehren und Neuzeichnen. Klappen ohne Neuzeichnen: Inhalt ein-/ausblenden,
   alles darunter gleitet per transform von der alten Lage (0,3 s, Apple-Kurve, BEWEGUNG.md Block 9 Nr. 1). */
var LSFOLD = (function(){ try { return JSON.parse(lsGet("rp-lsfold")||"{}") || {}; } catch(e){ return {}; } })();
function lsShut(k){ var m = LSFOLD[S.cur]; return !!(m && m[k]); }
function lsDh(D, cnt, map){ var shut = lsShut(D.key);
  return "<div class=\"nt-sec ls-dh ls-fold\" data-act=\"lsfold\" data-day=\""+D.key+"\" role=\"button\" tabindex=\"0\" aria-expanded=\""+!shut+"\" aria-label=\"Tag "+D.n+" "+(shut ? "aufklappen" : "einklappen")+"\"><i class=\"ls-dn\" style=\"background:"+dayColor(D)+"\">"+D.n+"</i><span class=\"ls-dt\">Tag "+D.n+" <small>· "+esc(D.lbl)+"</small></span><small class=\"ls-dc\">"+cnt+"</small><em class=\"ls-dchev\" aria-hidden=\"true\">›</em>"+
    (map ? "<button type=\"button\" class=\"ls-dmap\" data-act=\"lsday\" data-day=\""+D.key+"\" aria-label=\"Tag "+D.n+" auf der Karte zeigen\">"+MAPGO+"</button>" : "")+"</div><div class=\"ls-db\" data-day=\""+D.key+"\""+(shut ? " hidden" : "")+">"; }
function lsFold(hd){ var k = hd.getAttribute("data-day"), b = hd.nextElementSibling; if(!k || !b || !b.classList.contains("ls-db")) return;
  var shut = !b.hidden, m = LSFOLD[S.cur] || (LSFOLD[S.cur] = {}); if(shut) m[k] = 1; else delete m[k]; if(!Object.keys(m).length) delete LSFOLD[S.cur]; lsSet("rp-lsfold", JSON.stringify(LSFOLD));
  if(lsSwOpen) lsSwClose();
  var sib = [], vh = innerHeight; for(var e = b.nextElementSibling; e; e = e.nextElementSibling) sib.push(e);
  var y0 = sib.map(function(x){ return x.getBoundingClientRect().top; });
  b.hidden = shut; hd.setAttribute("aria-expanded", !shut); hd.setAttribute("aria-label", hd.getAttribute("aria-label").replace(/ (aufklappen|einklappen)$/, shut ? " aufklappen" : " einklappen"));
  if(reduceMotion) return;
  sib.forEach(function(x, i){ var y1 = x.getBoundingClientRect().top, dy = y0[i] - y1; if(Math.abs(dy) < 1 || (y0[i] > vh && y1 > vh)) return;
    x.animate([{transform:"translateY("+dy+"px)"}, {transform:"none"}], {duration:300, easing:EASE.sheet}); });
  if(!shut) b.animate([{opacity:0}, {opacity:0, offset:.15}, {opacity:1}], {duration:300, easing:"ease"}); }
document.addEventListener("keydown", function(e){ var hd = e.target.closest && e.target.closest(".ls-fold"); if(!hd || (e.key!=="Enter" && e.key!==" ") || e.target!==hd) return; e.preventDefault(); lsFold(hd); });
function renderLs(){
  var el = $("lsView"); if(!el || (SWP.keep==="lsView" && el.firstChild)) return;   // Seitenwischen: schon vorgezeichnet
  var t = T(), ds = days(), ids = liveIds().filter(function(id){ return !isViewerOf(id); }); // nur eigene Reisen, keine beobachteten
  var h = "<div class=\"pf ls-page\"><div class=\"ls-head\">";
  if(!ids.length){ el.innerHTML = h+"</div><p class=\"note nt-empty\">„Besucht“ gibt es für deine eigenen Reisen. Du hast noch keine.</p></div>"; return; }
  if(zsOn() && !brwOn()){ h += fbGripHTML("ls"); el.innerHTML = h+"</div>"+zsListHTML(zSel, "ls")+"</div>"; return; }
  if(isViewerOf(S.cur)){
    h += fbGripHTML("ls");
    el.innerHTML = h+"</div><p class=\"note nt-empty\">„Besucht“ gibt es nur für deine eigenen Reisen. Wähle oben eine aus.</p></div>"; return;
  }
  // Kopf = nur der feine Griff mit dem Reisenamen (Punkt 4, Ferdinand 09.12.2026, Entwurf E); Reise und Darstellung im Bereich von oben (27-filterbereich.js)
  h += "<div class=\"ls-one fb-one\">"+fbGripHTML("ls");
  // besuchte Orte je Tag
  var visited = [], nPh = 0;
  ds.forEach(function(D){ (t.order[D.key]||[]).forEach(function(id){ var p = P(id); if(p && t.done[id] && p.k!=="hotel") visited.push({id:id, D:D}); }); });
  var hls = ds.map(function(D){ var J = (t.journal||{})[D.key] || {}; if(!J.hl) return null; var hid = (t.order[D.key]||[]).filter(function(id){ return P(id) && P(id).n===J.hl; })[0]; return {D:D, n:J.hl, id:hid}; }).filter(Boolean);
  var tops = visited.filter(function(v){ var r = rateOf(v.id); return r===1 || r===2; });
  var phs = []; ds.forEach(function(D){ (t.order[D.key]||[]).forEach(function(id){ (photosOf(id)||[]).forEach(function(ph){ phs.push({ph:ph, id:id, D:D}); }); }); });
  Object.keys(t.photos||{}).forEach(function(id){ if(!dayOf(id) && !isRO()) (t.photos[id]||[]).forEach(function(ph){ phs.push({ph:ph, id:id, D:null}); }); });
  var unr0 = visited.filter(function(v){ return !rateOf(v.id); });
  // Kopf in einer Zeile (Entwurf A1, Ferdinand 07.12.2026): Reise · was gezeigt wird (Orte/Highlights/Fotos) · Filter
  var LSART = {places:["Orte", visited.length, ic("pin", "ii")], hl:["Highlights", hls.length+tops.length, icf("star", "ii")], photos:["Fotos", phs.length, ic("camera", "ii")]};
  var vc = {priv:0, trip:0, pub:0}; (lsFilter==="unrated" ? unr0 : visited).forEach(function(v){ vc[visOf(v.id)]++; });
  LSCNT = {all:visited.length, unrated:unr0.length, vis:vc, art:LSART};
  var la = LSART[lsTab] || LSART.places, nF = (lsFilter!=="all" ? 1 : 0) + (canPriv() && lsVis!=="all" ? 1 : 0);
  h += edPen("ls-pen")+"</div>"; // Stift im Ansichtsmodus
  h += "</div>";
  // Zeile nach Designsprache: Foto oder graues Symbol, Bewertung grau, rechts nur ›; Karte und Sichtbarkeit durch Wischen nach links
  var row = function(id, sub, nosw){ var p = P(id), r = rateDef(rateOf(id)), ph = photosAll(id), v = privSee() && p.k!=="hotel" ? visOf4(id) : "trip";
    var b = "<button type=\"button\" class=\"ls-row\" data-act=\"lsopen\" data-pid=\""+id+"\">"+(ph.length ? "<img class=\"ls-th\" data-ph=\""+ph[ph.length-1]+"\" alt=\"\">" : "<span class=\"ls-th ico\">"+icon(p.c)+"</span>")+
      "<span class=\"ls-t\"><b>"+esc(p.n)+"</b><small>"+(v!=="trip" ? "<span class=\"ls-vi\" title=\"Sichtbarkeit: "+VISLBL[v]+"\" aria-label=\"Sichtbarkeit: "+VISLBL[v]+"\">"+visIco(v)+"</span>" : "")+"<span class=\"ls-st\">"+esc(sub || [timeOf(id), CATNAME[p.c]].filter(Boolean).join(" · "))+(r ? " · "+r[1] : "")+(ph.length ? " · "+ph.length+(ph.length===1?" Foto":" Fotos") : "")+"</span></small></span>"+
      "<span class=\"ls-chev\" aria-hidden=\"true\">›</span></button>";
    if(nosw) return b;
    var acts = (hasLoc(p) ? "<button type=\"button\" class=\"ls-sa\" data-act=\"lsgo\" data-pid=\""+id+"\" aria-label=\"Auf der Karte zeigen\"><i>"+MAPGO+"</i><span>Karte</span></button>" : "")+
      (canPriv() && privSee() && p.k!=="hotel" ? "<button type=\"button\" class=\"ls-sa\" data-act=\"placevispick\" data-pid=\""+id+"\" aria-haspopup=\"menu\" aria-label=\"Sichtbarkeit: "+VISLBL[visOf4(id)]+"\"><i>"+visIco(visOf4(id))+"</i><span>"+VISLBL[visOf4(id)]+"</span></button>" : "");
    return acts ? "<div class=\"ls-sw\" data-pid=\""+id+"\" style=\"--swn:"+(acts.split("class=\"ls-sa\"").length - 1)+"\"><span class=\"ls-swa\">"+acts+"</span>"+b+"</div>" : b; };
  if(lsTab==="all"){
    // „Alle“ (Punkt 4, Ferdinand 09.12.2026): je Tag besuchte Orte (Highlights markiert) und darunter die Fotos des Tages
    var hlIds = {}; hls.forEach(function(x){ if(x.id) hlIds[x.id] = 1; }); tops.forEach(function(v){ hlIds[v.id] = 1; });
    var nAll = 0, sec = function(D, vs, hx, ps){
      var n = vs.length + hx.length + (ps.length ? 1 : 0); if(!n) return ""; nAll += n;
      var o = D ? lsDh(D, n+(n===1 ? " Eintrag" : " Einträge"), vs.length) : "<div class=\"nt-sec\">Ohne Tag</div><div>";
      if(vs.length || hx.length) o += "<div class=\"ag-grp ls-list\">"+vs.map(function(v){ var p = P(v.id); return row(v.id, (hlIds[v.id] ? "Highlight · " : "")+[timeOf(v.id), CATNAME[p.c]].filter(Boolean).join(" · ")); }).join("")+
        hx.map(function(x){ return "<div class=\"ls-row\"><span class=\"ls-th ico\">"+icf("star")+"</span><span class=\"ls-t\"><b>"+esc(x.n)+"</b><small>Highlight des Tages</small></span></div>"; }).join("")+"</div>";
      if(ps.length) o += "<div class=\"ls-grid ls-all-ph\">"+ps.map(function(x){ return "<button type=\"button\" class=\"ls-ph\" data-act=\"lsph\" data-pid=\""+x.id+"\" data-ph=\""+x.ph+"\" aria-label=\"Foto von "+esc(P(x.id).n)+"\"><img data-ph=\""+x.ph+"\" alt=\"\"></button>"; }).join("")+"</div>";
      return o+"</div>"; };
    ds.forEach(function(D){ h += sec(D, visited.filter(function(v){ return v.D===D; }), hls.filter(function(x){ return x.D===D && !x.id; }), phs.filter(function(x){ return x.D===D; })); });
    h += sec(null, [], [], phs.filter(function(x){ return !x.D; }));
    if(!nAll) h += "<p class=\"note nt-empty\">"+emIc("pin")+"Noch nichts erlebt. Abgehakte Stopps, Highlights und Fotos erscheinen hier.</p>";
  } else if(lsTab==="places"){
    var unr = unr0;
    var shownV = lsFilter==="unrated" ? unr : visited, vOn = canPriv() && lsVis!=="all";
    if(vOn) shownV = shownV.filter(function(v){ return visOf(v.id)===lsVis; });
    if(!visited.length) h += "<p class=\"note nt-empty\">"+emIc("pin")+"Noch keine besuchten Orte. Abgehakte Stopps erscheinen hier.</p>";
    else if(vOn && !shownV.length) h += "<p class=\"note nt-empty\">Keine "+(lsFilter==="unrated" ? "unbewerteten " : "")+"Orte mit Sichtbarkeit „"+VISLBL[lsVis]+"“.</p>";
    else if(!shownV.length) h += "<p class=\"note nt-empty\">Alle besuchten Orte sind bewertet. 🎉</p>";
    var lastD = null;
    shownV.forEach(function(v){
      if(v.D!==lastD){ if(lastD) h += "</div></div>"; lastD = v.D; var nD = shownV.filter(function(x){ return x.D===v.D; }).length; h += lsDh(v.D, nD+(nD===1 ? " Ort" : " Orte"), true)+"<div class=\"ag-grp ls-list\">"; }
      if(lsFilter==="unrated" && !isRO()){
        var rh = row(v.id, "", true).replace('<button type="button" class="ls-row" data-act="lsgo"', '<button type="button" class="ls-row ls-in" data-act="lsgo"');
        h += "<div class=\"ls-wrap\" data-id=\""+v.id+"\">"+rh+"<button type=\"button\" class=\"ls-rate\" data-act=\"ratepick\" aria-haspopup=\"menu\">"+ic("star", "ii")+" Bewerten</button></div>";
      } else h += row(v.id);
    });
    if(lastD) h += "</div></div>";
  } else if(lsTab==="hl"){
    if(!hls.length && !tops.length) h += "<p class=\"note nt-empty\">Noch keine Highlights. Markiere in der Bewertung eines Ortes „★ Highlight des Tages“ oder bewerte Orte mit Outstanding oder Must Have.</p>";
    if(hls.length){ h += "<div class=\"nt-sec\">★ Highlights der Tage</div><div class=\"ag-grp ls-list\">"+hls.map(function(x){ return x.id ? row(x.id, "Tag "+x.D.n+" · "+x.D.lbl) : "<div class=\"ls-row\"><span class=\"ls-t\"><b>"+esc(x.n)+"</b><small>Tag "+x.D.n+" · "+esc(x.D.lbl)+"</small></span></div>"; }).join("")+"</div>"; }
    if(tops.length){ h += "<div class=\"nt-sec\">Bestbewertet</div><div class=\"ag-grp ls-list\">"+tops.sort(function(a, b){ return rateRank(rateOf(a.id)) - rateRank(rateOf(b.id)); }).map(function(v){ return row(v.id, "Tag "+v.D.n+" · "+v.D.lbl); }).join("")+"</div>"; }
  } else {
    if(!phs.length) h += "<p class=\"note nt-empty\">Noch keine Fotos in dieser Reise.</p>";
    var lastG = undefined;
    phs.forEach(function(x){
      var g = x.D ? x.D.key : "";
      if(g!==lastG){ if(lastG!==undefined) h += "</div></div>"; lastG = g; var nP = phs.filter(function(y){ return y.D===x.D; }).length; h += (x.D ? lsDh(x.D, nP+(nP===1 ? " Foto" : " Fotos"), false) : "<div class=\"nt-sec\">Ohne Tag</div><div>")+"<div class=\"ls-grid\">"; }
      h += "<button type=\"button\" class=\"ls-ph\" data-act=\"lsph\" data-pid=\""+x.id+"\" data-ph=\""+x.ph+"\" aria-label=\"Foto von "+esc(P(x.id).n)+"\"><img data-ph=\""+x.ph+"\" alt=\"\"></button>";
    });
    if(lastG!==undefined) h += "</div></div>";
  }
  lsSwOpen = null; el.innerHTML = h+"</div>"; fillPhotos(el);
}
/* Wischen auf einer Zeile der Liste (Entwurf A, 07.12.2026): nach links zieht die Zeile auf und zeigt „Karte“ und „Sichtbarkeit“.
   Offen bleibt immer nur eine Zeile; Tippen auf die offene Zeile oder Wischen nach rechts schließt sie wieder. */
var lsSwOpen = null;
function lsSwClose(w){ w = w || lsSwOpen; if(!w) return; var b = w.querySelector(".ls-row"); if(b){ b.style.transition = "transform .2s cubic-bezier(.2,.8,.2,1)"; b.style.transform = ""; } w.classList.remove("open"); if(lsSwOpen===w) lsSwOpen = null; }
function lsSwSet(w, open){ var b = w.querySelector(".ls-row"), W = w.querySelector(".ls-swa").offsetWidth; b.style.transition = "transform .2s cubic-bezier(.2,.8,.2,1)";
  if(open){ if(lsSwOpen && lsSwOpen!==w) lsSwClose(); b.style.transform = "translateX(-"+W+"px)"; w.classList.add("open"); lsSwOpen = w; } else lsSwClose(w); }
(function(){
  var sw = null;
  document.addEventListener("touchstart", function(e){
    sw = null; if(e.touches.length!==1) return;
    var b = e.target.closest && e.target.closest(".ls-sw > .ls-row");
    if(!b){ if(lsSwOpen && !(e.target.closest && e.target.closest(".ls-sw.open"))) lsSwClose(); return; }
    var t = e.touches[0]; if(t.clientX < 18 || t.clientX > innerWidth - 18) return;   // Ränder gehören iOS
    var w = b.parentNode; sw = {w:w, b:b, x:t.clientX, y:t.clientY, t:Date.now(), mode:null, dx:0, W:w.querySelector(".ls-swa").offsetWidth, o:w.classList.contains("open")};
  }, {passive:true});
  document.addEventListener("touchmove", function(e){
    if(!sw) return; if(e.touches.length!==1){ end(true); return; }
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = Math.abs(dx) > Math.abs(dy)*1.2 ? "h" : "v"; if(sw.mode==="h"){ sw.b.style.transition = "none"; sw.w.classList.add("sw-on"); if(lsSwOpen && lsSwOpen!==sw.w) lsSwClose(); } }
    if(sw.mode!=="h") return;
    if(e.cancelable) e.preventDefault();
    var x = (sw.o ? -sw.W : 0) + dx; if(x > 0) x = 0; if(x < -sw.W) x = -sw.W - Math.sqrt(-sw.W - x)*3; // über die Knöpfe hinaus nur zäh
    sw.dx = x; sw.b.style.transform = "translateX("+x+"px)";
  }, {passive:false});
  function end(cancel){
    var s0 = sw; sw = null; if(!s0 || s0.mode!=="h") return;
    var v = (s0.dx - (s0.o ? -s0.W : 0))/Math.max(1, Date.now() - s0.t), open = !cancel && (s0.dx < -s0.W/2 || v < -.5) && v < .5;
    s0.w.classList.remove("sw-on"); lsSwSet(s0.w, open);
    var block = function(ev){ ev.stopPropagation(); ev.preventDefault(); document.removeEventListener("click", block, true); };
    document.addEventListener("click", block, true); setTimeout(function(){ document.removeEventListener("click", block, true); }, 350);
  }
  document.addEventListener("touchend", function(){ end(false); }); document.addEventListener("touchcancel", function(){ end(true); });
  // offene Zeile antippen = nur schließen (nicht den Ort öffnen)
  document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest(".ls-sw.open > .ls-row"); if(!b) return; e.stopPropagation(); e.preventDefault(); lsSwClose(b.parentNode); }, true);
})();
var MAPICO = ic("map");
var MAPGO = ic("map");
/* Mitteilungen als eigene Seite, nach Art filterbar */
var ntPage = false, ntKind = "all";
var NTKINDS = [["all","Alle"],["mention","Erwähnungen"],["reply","Antworten"],["comment","Kommentare"],["like","Gefällt mir"],["friend","Freunde"],["invite","Einladungen"],["join","Mitreisende"]];
function openNtPage(){ closeMenus(); closeChPage(); closeGsPage(); closeProfile(); closeLsPage(); closeDcPage(); ntPage = true; renderNt(); $("ntView").hidden = false; document.body.classList.add("profopen"); navActive(); }
function closeNtPage(){ if(!ntPage) return; ntPage = false; $("ntView").hidden = true; if(!profOpen) document.body.classList.remove("profopen"); navActive(); }
function renderNt(){
  var el = $("ntView"); if(!el || (SWP.keep==="ntView" && el.firstChild)) return;
  var items = NT.items, cnt = {}; items.forEach(function(x){ if(!x.read){ cnt[x.type] = (cnt[x.type]||0) + 1; cnt.all = (cnt.all||0) + 1; } });
  var has = {}; items.forEach(function(x){ has[x.type] = 1; });
  var h = "<div class=\"pf nt-page\"><h2 class=\"nt-h\">Mitteilungen</h2>";
  // Filter-Chips erst, wenn es mindestens zwei Arten gibt – ein einzelnes „Alle“ wäre ohne Auswahl
  var kinds = NTKINDS.filter(function(k){ return k[0]!=="all" && has[k[0]]; });
  if(kinds.length < 2) ntKind = "all";
  else h += "<div class=\"nt-kinds\" role=\"tablist\">"+NTKINDS.filter(function(k){ return k[0]==="all" || has[k[0]]; }).map(function(k){
    return "<button type=\"button\" role=\"tab\" data-act=\"ntkind\" data-v=\""+k[0]+"\" aria-selected=\""+(ntKind===k[0])+"\">"+k[1]+(cnt[k[0]] ? " <b>"+cnt[k[0]]+"</b>" : "")+"</button>"; }).join("")+"</div>";
  var list = items.filter(function(x){ return ntKind==="all" || x.type===ntKind; });
  if(!list.length){
    h += "<p class=\"note nt-empty\">"+(items.length ? "Keine Mitteilungen dieser Art." : emIc("bell")+"Noch keine Mitteilungen. Hier erscheinen Kommentare und Likes in gemeinsamen Reisen, neue Freunde, Einladungen und neue Mitreisende.")+"</p>";
  } else {
    var today = new Date(); today.setHours(0,0,0,0); var t0 = today.getTime(), t1 = t0 - 86400000, t7 = t0 - 6*86400000, grp = "";
    list.forEach(function(x){
      var g = x.at >= t0 ? "Heute" : x.at >= t1 ? "Gestern" : x.at >= t7 ? "Diese Woche" : "Früher";
      if(g!==grp){ if(grp) h += "</div>"; grp = g; h += "<div class=\"nt-sec\">"+g+"</div><div class=\"ag-grp nt-list\">"; }
      h += ntRow(x, " nt-"+esc(x.type));
    });
    h += "</div>";
  }
  if(items.length) h += "<div class=\"pf-acts\">"+(ntUnread() ? "<button type=\"button\" class=\"btn g\" data-act=\"ntread\">Alle als gelesen markieren</button>" : "")+"<button type=\"button\" class=\"btn g\" data-act=\"ntclear\">Alle entfernen</button></div>";
  el.innerHTML = h+"</div>";
}
// Mitteilung antippen: Foto, Ort-Pop-up und Fenster öffnen ÜBER der aktuellen Seite (Mitteilungen bleiben darunter offen),
// Schließen/Wischen führt dorthin zurück. Nur echte Wechsel zur Karte (Mitreisende, Reise) schließen die Seite.
function ntOpen(id){
  var it = NT.items.filter(function(x){ return x.id===id; })[0];
  $("toast").hidden = true;
  if(!it){ accView = "notifs"; openSettings(); return; }
  it.read = true; ntSave(); ntBadge(); if(ntPage) renderNt();
  // offene Anfrage → Reiter Anfragen (dort Annehmen/Ablehnen), sonst das Profil der Person (Ferdinand 18.12.2026 „öffnet den Inhalt“)
  if(it.type==="friend"){ var fu = String(it.id||"").split(":")[1]; if(fu && !FR.inc.some(function(r){ return r.uid===fu; }) && typeof pfoOpen==="function"){ closeMenus(); closeSettings(); pfoOpen(fu); return; } frShow("req"); return; }
  if(it.type==="invite"){ closeMenus(); accView = "trips"; tripsTab = "req"; openSettings(); return; }
  // Ankündigung/Tipp öffnen als Bereich ÜBER den Mitteilungen: × führt dorthin zurück (Regel „zurück, wo man herkam“)
  if(it.type==="plan"){ closeMenus(); closeSettings(); anShow(it.key); return; }
  // Markierung: genau dieses Foto bzw. diese Story zeigen (über den Mitteilungen); nicht mehr da → Profil › Mit mir
  if(it.type==="tag"){ closeMenus(); closeSettings(); if(it.key && TGIN.L.some(function(x){ return x.id===it.key; })){ tgView(it.key); return; } if(typeof closeNtPage==="function") closeNtPage(); tgOpenMit(); return; }
  if(it.type==="tip"){ closeMenus(); closeSettings(); anTipsOpen(it.pid); return; }
  // Herz an eigener Story: die Story öffnen (solange sie läuft, sonst aus dem Archiv)
  if(it.st){ closeMenus(); closeSettings(); if(typeof closeNtPage==="function") closeNtPage(); if(typeof stOwnGet==="function" && stOwnGet(it.st)) stOpen(acct.user && acct.user.uid, it.st); else toast("Diese Story ist nicht mehr da", false); return; }
  if(it.type==="vreq"){ closeMenus(); closeSettings(); if(S.trips[it.trip]) shOpen(it.trip); else toast("Diese Reise ist nicht mehr verfügbar", false); return; }
  closeSettings(); closeMenus();
  // Ziele (Paris, Portugal …) sind keine Reisen: S.cur auf ein Ziel setzen ließ ensureLive() still auf die
  // früheste andere Reise springen (oft eine beobachtete) – Fehlerprotokoll 07.12.2026. Ziel daher im Profil öffnen.
  var nt0 = it.trip && S.trips[it.trip];
  if(nt0 && nt0.ziel){ closeNtPage(); openZiele(it.trip); zFromNt = true; return; } // × am Ziel → zurück zu den Mitteilungen
  if(nt0 && nt0.arch){ toast("„"+nt0.name+"“ liegt im Archiv", false); return; }
  if(it.trip && S.trips[it.trip] && S.cur!==it.trip){
    grpSel = ""; S.cur = it.trip; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay();
  }
  if(it.trip && !S.trips[it.trip]){ toast("Diese Reise ist nicht mehr verfügbar", false); renderAll(); return; }
  if((it.type==="comment" || it.type==="like" || it.type==="mention" || it.type==="reply") && P(it.pid)){
    var dk = dayOf(it.pid); if(dk) cur = dk;
    tab = dk ? "day" : "wish"; renderAll(); cmWatch(); select(it.pid); if(hasLoc(P(it.pid))) revealPoint(P(it.pid), 15, true);
    var nph = it.ph && photosOf(it.pid).indexOf(it.ph) > -1 ? it.ph : null;
    openJPop(it.pid, dk || "", nph); if(jp && nph) jp.ret = "nt"; // Foto zu (Wischen/×): ganz zurück, nicht zum Ort-Pop-up
    setTimeout(function(){ var c = $(it.ph ? "pvCm" : "cmList"); if(c) c.scrollIntoView({block:"center"}); }, 350);
    return;
  }
  if(it.type==="join"){ tab = "trip"; }
  closeNtPage(); renderAll(); fitDay();
}
var tlOpen = false, tlMsg = "", errOpen = false;
/* Einstellungen › Fehlerprotokoll: letzte Fehler auf diesem Gerät, Kopieren zum Melden, Schalter fürs automatische Senden */
function errText(l){ return l.map(function(e){ return new Date(e.at).toLocaleString("de-DE")+(e.v ? " · "+e.v : "")+"\n"+e.msg+(e.stack ? "\n"+e.stack : "")+(e.ctx ? "\n("+e.ctx+")" : ""); }).join("\n\n"); }
function errBlock(){
  var l = errList(), on = errSendOn();
  var h = "<div class=\"ag-lbl\">Fehlerprotokoll</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"errtoggle\" aria-expanded=\""+errOpen+"\"><span class=\"ag-ic\">"+ic("flag")+"</span><span><b>Letzte Fehler</b><small>"+(l.length ? l.length+(l.length===1 ? " Eintrag" : " Einträge")+" auf diesem Gerät" : "Keine Fehler aufgetreten")+"</small></span><em class=\"chev\">›</em></button>";
  if(errOpen && l.length) h += "<div class=\"ag-in err-log\">"+l.slice(0, 5).map(function(e){ return "<p class=\"note\"><b>"+esc(new Date(e.at).toLocaleString("de-DE"))+"</b> "+esc(e.msg)+"</p>"; }).join("")+
    "<div class=\"backup\"><button type=\"button\" class=\"btn g s\" data-act=\"errcopy\">Kopieren</button><button type=\"button\" class=\"btn g s\" data-act=\"errclear\">Leeren</button></div></div>";
  h += "<button type=\"button\" class=\"ag-row\" data-act=\"errsend\" role=\"switch\" aria-checked=\""+on+"\"><span class=\"ag-ic\">"+ic("send")+"</span><span><b>Fehler automatisch senden</b><small>Hilft, Abstürze schnell zu beheben. Gesendet werden nur Fehlermeldung, Ansicht und Gerätetyp, keine Inhalte.</small></span><em class=\"sw-mini"+(on?" on":"")+"\"></em></button></div>";
  return h;
}
function accMainHTML(){
  var u = acct.user, mail = u ? (u.email||"") : "", ini = (mail[0]||"?").toUpperCase();
  var st = !u ? ["off","Nicht angemeldet"] : acct.state==="sync" ? ["sync","Gleiche ab …"] : acct.state==="error" ? ["err","Abgleich fehlgeschlagen – wird erneut versucht"] : !navigator.onLine ? ["off","Offline – Änderungen folgen später"] : ["ok","Synchronisiert"+(acct.at ? " um "+new Date(acct.at).toLocaleTimeString("de-DE",{hour:"2-digit",minute:"2-digit"}) : "")];
  // Konto = eigene Seite von rechts (wie Chat-Info): Kopf mit Zurück-Pfeil und Titel
  var h = "<div class=\"ag-card ag-pg\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Mein Konto\">";
  h += "<div class=\"chi-top ag-pgtop\"><button type=\"button\" class=\"chi-x\" data-act=\"acctclose\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">Konto</b><span class=\"chi-sp\"></span></div>";
  h += "<div class=\"ag-head\"><span class=\"ag-av\">"+(PROF && PROF.photo ? "<img src=\""+imgQ(PROF.photo)+"\" alt=\"\">" : esc(PROF ? PROF.name[0].toUpperCase() : ini))+"</span><div><b class=\"ag-name\">"+(PROF ? esc(atn(PROF.name)) : esc(mail || "Mein Konto"))+"</b>"+(PROF ? "<span class=\"ag-sub\">"+esc(mail)+"</span>" : "")+"<span class=\"ag-st "+st[0]+"\" id=\"acctNote\"><i></i>"+esc(st[1])+(u ? "<button type=\"button\" class=\"ag-sync\" data-act=\"acsync\" aria-label=\"Jetzt abgleichen\" title=\"Jetzt abgleichen\">"+ic("sync", "ii")+"</button>" : "")+"</span></div></div>";

  if(u && !PROF) h += "<p class=\"note\">Tipp: Unter „Konto“ legst du einen Benutzernamen fest, damit dich andere finden.</p>";

  // Hauptseite kurz (Ferdinand 07.12., Entwurf B): je Bereich eine Zeile, Unterseite fährt von rechts herein
  var nav = function(v, i, sub){ return "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\""+v+"\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(ACCPG[v])+"</b><small>"+esc(sub)+"</small></span><em class=\"chev\">›</em></button>"; };
  var g1 = (u ? nav("s-konto", "user", "Profil, Passwort, Konto löschen")+nav("s-priv", "shield", "Sichtbarkeit, Standort, Kontakt")+nav("s-mitt", "bell", "Chat, Einladungen, Erinnerungen") : "");
  if(g1) h += "<div class=\"ag-grp ag-navg\">"+g1+"</div>";
  h += "<div class=\"ag-grp ag-navg\">"+nav("s-app", "phone", "Erscheinungsbild, Karte, Offline, Fotos")+nav("s-daten", "download", "Sicherung, herunterladen, Fehlerprotokoll")+nav("s-hilfe", "info", "App-Demo, Hilfe, Version")+"</div>";
  if(u) h += "<div class=\"ag-grp ag-out\"><button type=\"button\" class=\"ag-row\" data-act=\"acout\"><span><b>Abmelden</b></span></button></div>";
  return h+"</div>";
}
var ACCPG = {main:"Konto", "s-konto":"Konto", "s-priv":"Privatsphäre", "s-mitt":"Mitteilungen", "s-app":"App und Karte", "s-off":"Offline und Speicher", "s-geraet":"Gerätezugriff", "s-dsch":"Datenschutz", "s-fb":"Hilfe und Feedback", "s-fbin":"Eingegangenes Feedback", "s-blk":"Blockiert", "s-repin":"Meldungen", "s-uname":"Benutzername", "s-daten":"Daten", "s-muell":"Datenmüll prüfen", "s-hilfe":"Hilfe und Info"};
function accIsPg(v){ return !!ACCPG[v]; }
/* Einstellungen › App und Karte › Karte: dieselben Schalter wie auf der Karte bzw. in der Navigation (gleiche Speicher) */
var MAPSETS = [["v3d", "map", "3D beim Hineinzoomen", "Karte kippt nah ran und zeigt Gebäude"], ["nav3d", "route", "Navigation in 3D", "Schräge Sicht beim Navigieren"], ["navrot", "compass", "Karte in Fahrtrichtung drehen", "Beim Navigieren; aus = Norden oben"]];
function mapSetOn(k){ return k==="v3d" ? v3d : k==="nav3d" ? nav3d : k==="navrot" ? navRotOn : false; }
function mapSetTgl(k){
  if(k==="v3d"){ v3d = !v3d; v3dDone = false; lsSet("rp-3dv", v3d ? "1" : "0"); if(!v3d && map && !NAV && map.getPitch() > 1) map.easeTo({pitch:0, duration: reduceMotion?0:400}); return v3d; }
  // ohne laufende Navigation nur merken (kein Hinweis, der Schalter zeigt den Stand)
  if(k==="nav3d"){ if(NAV) nav3dToggle(); else { nav3d = !nav3d; lsSet("rp-nav-3d", nav3d ? "1" : "0"); } return nav3d; }
  if(k==="navrot"){ if(NAV) navRotToggle(); else { navRotOn = !navRotOn; lsSet("rp-nav-rot", navRotOn ? "1" : "0"); } return navRotOn; }
}
/* Einstellungen › Daten › Alle Daten herunterladen: alles, was zu dir gehört, als eine JSON-Datei (nur lesen, nichts wird verändert) */
var ACCDL = "";
function dlAllData(){
  if(ACCDL==="busy") return; var me = acct.user && acct.user.uid; if(!me) return;
  ACCDL = "busy"; refreshSettings(); var miss = [];
  var out = {app:"reiseplan", art:"alle-daten", v:1, at:new Date().toISOString(), konto:{uid:me, email:acct.user.email||""}, profil:PROF || null,
    reisen:S, freunde:(FR.friends||[]).map(function(f){ return {uid:f.uid, name:f.name||""}; }), mitteilungen:(NT.items||[]).slice(),
    einstellungen:{}, fotos:{}, chats:[]};
  for(var i = 0; i < localStorage.length; i++){ var k = localStorage.key(i); if(/^rp-/.test(k) && !/key|token|esricfg/i.test(k)) out.einstellungen[k] = localStorage.getItem(k); }
  var jobs = [];
  if(fbDb){
    Object.keys(S.trips||{}).forEach(function(id){ if(isViewerOf(id)) return;
      jobs.push(tripRef(id).collection("photos").where("by", "==", me).get().then(function(qs){ if(!qs.size) return;
        // Fotos in Storage (st) für die Sicherung mit laden
        return Promise.all(qs.docs.map(function(d){ var v = Object.assign({id:d.id}, d.data()); if(v.data || !v.st) return v;
          return fstLoad(id, d.id).then(function(x){ v.data = x; return v; }, function(){ miss.push("Foto "+d.id); return v; }); })).then(function(l){ out.fotos[id] = l; }); }, function(){ miss.push("Fotos „"+tripName(id)+"“"); })); });
    (typeof CH!=="undefined" ? CH.list : []).forEach(function(c){
      jobs.push(fbDb.collection("chats").doc(c.id).collection("msgs").orderBy("at").get().then(function(qs){
        out.chats.push({id:c.id, name:c.grp ? chGrpName(c) : atn(chName(chOther(c))), gruppe:!!c.grp, nachrichten:qs.docs.map(function(d){ return Object.assign({id:d.id}, d.data()); })}); }, function(){ miss.push("Chat"); })); });
    // Rest, der zu dir gehört (31.12.2026, Auskunft und Mitnahme nach DSGVO Art. 15/20): gleiche Schlüssel wie in der iPhone-App (DatenExport.swift)
    out.kommentare = {}; out.ausgaben = {}; out.weitere = {};
    var alle = function(q, was, fn){ jobs.push(q.get().then(function(qs){ if(qs.docs.length) fn(qs.docs.map(function(d){ return Object.assign({id:d.id}, d.data()); })); }, function(){ miss.push(was); })); };
    Object.keys(S.trips||{}).forEach(function(id){ var ref = tripRef(id), vw = isViewerOf(id); if(!META[gidFor(id)] && !META[id]) return;
      (vw ? ["comments"] : ["comments", "pcomments"]).forEach(function(c){ alle(ref.collection(c).where("by", "==", me), "Kommentare „"+tripName(id)+"“", function(l){ out.kommentare[id] = (out.kommentare[id] || []).concat(l); }); });
      if(!vw) alle(ref.collection("kosten").where("cr", "==", me), "Ausgaben „"+tripName(id)+"“", function(l){ out.ausgaben[id] = l; }); });
    var W = out.weitere, sub = function(p, n, was){ alle(fbDb.collection(p[0]).doc(me).collection(p[1]), was, function(l){ W[n] = l; }); }, eins = function(c, n, was){ jobs.push(fbDb.collection(c).doc(me).get().then(function(d){ if(d.exists) W[n] = d.data(); }, function(){ miss.push(was); })); };
    sub(["recs", "items"], "empfehlungen", "Empfehlungen"); sub(["stories", "items"], "stories", "Stories"); sub(["users", "hls"], "highlights", "Highlights"); sub(["users", "fgroups"], "freundesgruppen", "Freundesgruppen");
    sub(["users", "plans"], "ankuendigungen", "Ankündigungen"); sub(["planTips", "items"], "tipps", "Tipps"); sub(["tagIn", "items"], "fotosMitMir", "Fotos mit mir"); sub(["chcfg", "c"], "chatEinstellungen", "Chat-Einstellungen");
    alle(pubCol().where("by", "==", me), "Öffentliche Orte", function(l){ W.oeffentlich = l; }); alle(fbDb.collection("blocks").where("by", "==", me), "Blockierte", function(l){ W.blockiert = l; });
    ["from", "to"].forEach(function(k){ alle(fbDb.collection("follows").where(k, "==", me), "Freundschaften", function(l){ W[k==="from" ? "folgeIch" : "folgenMir"] = l; }); });
    eins("abos", "abos", "Abos"); eins("flcfg", "standortFreunde", "Standort-Einstellungen"); eins("push", "mitteilungsEinstellungen", "Mitteilungs-Einstellungen");
  }
  Promise.all(jobs).then(function(){
    if(miss.length) out.fehlt = miss;
    var blob = new Blob([JSON.stringify(out, null, 1)], {type:"application/json"}), a = document.createElement("a");
    a.href = URL.createObjectURL(blob); a.download = "yovamo-alle-daten-"+todayKey()+".json"; document.body.appendChild(a); a.click();
    setTimeout(function(){ URL.revokeObjectURL(a.href); a.remove(); }, 1500);
    ACCDL = "Heruntergeladen: "+accMB(blob.size)+(miss.length ? " · nicht alles erreichbar ("+miss.length+")" : ""); refreshSettings();
  });
}
/* Einstellungen › App und Karte › Gerätezugriff: Stand der Berechtigungen (nur anzeigen; ändern geht nur in den Geräte-Einstellungen) */
var ACCDEV = null;
function accDevLoad(){
  var q = function(n){ try { return navigator.permissions && navigator.permissions.query ? navigator.permissions.query({name:n}).then(function(r){ return r.state; }, function(){ return ""; }) : Promise.resolve(""); } catch(e){ return Promise.resolve(""); } };
  Promise.all([q("geolocation"), q("camera"), q("microphone")]).then(function(r){ ACCDEV = {geo:r[0], cam:r[1], mic:r[2]}; if(accView==="s-geraet" && !$("acctPop").hidden) refreshSettings(); });
}
function accDevHTML(){
  if(!ACCDEV){ accDevLoad(); return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-wait\"></span><span><b>Wird geprüft …</b></span></div></div>"; }
  var st = function(s){ return s==="granted" ? ["Erlaubt", "ok"] : s==="denied" ? ["Nicht erlaubt", "no"] : s==="prompt" ? ["Noch nicht gefragt", ""] : ["Bei Bedarf", ""]; };
  var row = function(i, t, use, s){ var x = st(s); return "<div class=\"ag-row ag-dev\" data-k=\""+s+"\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(t)+"</b><small>"+esc(use)+"</small></span><em class=\"ag-st"+(x[1] ? " "+x[1] : "")+"\">"+esc(x[0])+"</em></div>"; };
  var h = "<div class=\"ag-grp\" id=\"devList\">"+row("pin", "Standort", "Blauer Punkt, Navigation, „In der Nähe“", ACCDEV.geo)+row("camera", "Kamera", "Fotos direkt aufnehmen", ACCDEV.cam)+row("voice", "Mikrofon", "Sprachnachrichten, Diktieren", ACCDEV.mic)+
    "<div class=\"ag-row ag-dev\"><span class=\"ag-ic\">"+ic("camera")+"</span><span><b>Fotos</b><small>Du wählst beim Hinzufügen selbst aus – kein Zugriff auf die ganze Mediathek</small></span></div></div>";
  h += "<p class=\"ag-note\">Ändern kannst du das in den Einstellungen deines iPhones unter Safari (bzw. bei der App selbst). Die App fragt nur, wenn du die Funktion benutzt.</p>";
  return h;
}
/* Einstellungen › Hilfe und Info › Datenschutz: kurz und verständlich, wie die App mit Daten umgeht (keine vollständige Erklärung) */
function accDschHTML(){
  var it = function(i, t, x){ return "<div class=\"ag-row ag-txt\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(t)+"</b><small>"+esc(x)+"</small></span></div>"; };
  var h = "<div class=\"ag-lbl\">Was andere sehen</div><div class=\"ag-grp\">"+
    it("lock", "Privat ist privat", "Was du auf „Privat“ stellst, sehen nur du und deine Mitreisenden dieser Reise – keine Beobachter, keine Freunde. Das prüft der Server, nicht nur die App.")+
    it("eye", "Du wählst die Sichtbarkeit", "Privat (nur Mitreisende), Reise (auch Beobachter), Freunde oder Alle. „Alle“ nur nach Rückfrage. Ein Inhalt ist nie sichtbarer als sein Ort.")+
    it("share", "Veröffentlichen nur bewusst", "Orte erscheinen bei Freunden erst, wenn du sie selbst veröffentlichst. Private Notizen und Fotos nie.")+
    it("friends", "Beobachter sehen weniger", "Keine Routen, nichts Gemerktes, kein Bearbeiten, kein Herunterladen von Fotos.")+"</div>";
  h += "<div class=\"ag-lbl\">Was die App verwendet</div><div class=\"ag-grp\">"+
    it("pin", "Standort", "Für Karte und Navigation. Geteilt nur während einer laufenden gemeinsamen Reise – abschaltbar unter Privatsphäre.")+
    it("camera", "Fotos", "Nur die, die du auswählst. Der Ort eines Fotos kommt nur aus seinen eigenen Angaben.")+
    it("user", "Konto", "E-Mail und Passwort zur Anmeldung. Deine Daten liegen in einer Firebase-Datenbank (Google).")+
    it("map", "Karten und Suche", "Kartenausschnitte, Suchbegriffe und Routen gehen an die Kartendienste (z. B. OpenFreeMap, OpenStreetMap), ohne deinen Namen.")+
    it("send", "Fehlerberichte", "Nur wenn eingeschaltet: Fehlermeldung, Ansicht und Gerät – keine Inhalte. Unter Daten abschaltbar.")+"</div>";
  h += "<div class=\"ag-lbl\">Deine Rechte</div><div class=\"ag-grp\">"+
    "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-daten\"><span class=\"ag-ic\">"+ic("download")+"</span><span><b>Alle Daten herunterladen</b><small>Unter Daten</small></span><em class=\"chev\">›</em></button>"+
    "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-konto\"><span class=\"ag-ic\">"+ic("del")+"</span><span><b>Konto löschen</b><small>Unter Konto. Deine Beiträge erscheinen danach als „Gelöschter Nutzer“.</small></span><em class=\"chev\">›</em></button></div>";
  h += rechtHTML();
  return h;
}
/* Hilfe und Feedback (Ferdinand 07.12.): alle schicken Feedback, nur der Verwalter (Benutzername „ferdinand“) sieht es unter „Eingegangenes Feedback“.
   Firestore feedback/{id}: anlegen alle Angemeldeten, lesen/ändern (st)/löschen nur der Besitzer von usernames/ferdinand. */
var FB = {kind:"frage", txt:"", busy:false, msg:"", ok:false}, FBIN = null;
var FBKIND = [["frage", "Frage"], ["fehler", "Fehler"], ["idee", "Idee"]];
function fbKindName(k){ var o = FBKIND.filter(function(x){ return x[0]===k; })[0]; return o ? o[1] : "Feedback"; }
function fbFormHTML(){
  var h = "<div class=\"ag-grp\"><div class=\"ag-row ag-theme\"><span class=\"ag-ic\">"+ic("help")+"</span><span><b>Worum geht’s?</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Art\">"+FBKIND.map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"fbkind\" data-v=\""+o[0]+"\" aria-checked=\""+(FB.kind===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"+
    "<div class=\"ag-in\"><textarea id=\"fbTxt\" class=\"fb-ta\" rows=\"6\" maxlength=\"3000\" placeholder=\""+(FB.kind==="fehler" ? "Was ist passiert? Wo in der App?" : FB.kind==="idee" ? "Was wünschst du dir?" : "Deine Frage")+"\" aria-label=\"Nachricht\">"+esc(FB.txt)+"</textarea></div></div>";
  if(FB.msg) h += "<p class=\"ag-note"+(FB.ok ? " ok" : " err")+"\" id=\"fbMsg\">"+esc(FB.msg)+"</p>";
  h += "<button type=\"button\" class=\"btn fb-send\" data-act=\"fbsend\""+(FB.busy ? " disabled" : "")+">"+(FB.busy ? "Wird gesendet …" : "Senden")+"</button>";
  h += "<p class=\"ag-note\">Mitgeschickt werden dein Benutzername, die App-Version und das Gerät – damit wir antworten und Fehler finden können.</p>";
  return h;
}
function fbSend(){
  var ta = $("fbTxt"); if(ta) ta.blur(); var t = (ta ? ta.value : FB.txt).trim(); FB.txt = ta ? ta.value : FB.txt;
  if(!acct.user || !fbDb){ FB.msg = "Bitte erst anmelden."; FB.ok = false; refreshSettings(); return; }
  if(t.length < 3){ FB.msg = "Bitte schreib kurz, worum es geht."; FB.ok = false; refreshSettings(); return; }
  FB.busy = true; FB.msg = ""; refreshSettings();
  fbDb.collection("feedback").add({by:acct.user.uid, name:(PROF && PROF.name) || "", kind:FB.kind, text:t.slice(0, 3000), at:Date.now(), v:String(ACCVER || "").slice(0, 60), ua:navigator.userAgent.slice(0, 300), st:"neu"})
    .then(function(){ FB = {kind:FB.kind, txt:"", busy:false, msg:"Danke! Dein Feedback ist angekommen.", ok:true}; refreshSettings(); },
      function(e){ FB.busy = false; FB.ok = false; FB.msg = "Senden fehlgeschlagen"+(e && e.code==="permission-denied" ? " (keine Berechtigung)" : "")+" – bitte später nochmal."; refreshSettings(); });
}
function fbInLoad(){
  if(!fbDb){ FBIN = {err:"Nicht verbunden", items:[]}; return; }
  fbDb.collection("feedback").orderBy("at", "desc").limit(200).get().then(function(qs){ FBIN = {items:qs.docs.map(function(d){ return Object.assign({id:d.id}, d.data()); })}; if(accView==="s-fbin" && !$("acctPop").hidden) refreshSettings(); },
    function(e){ FBIN = {err:e && e.code==="permission-denied" ? "Keine Berechtigung – ist die neue Firestore-Regel veröffentlicht?" : "Laden fehlgeschlagen", items:[]}; if(accView==="s-fbin" && !$("acctPop").hidden) refreshSettings(); });
}
function fbInHTML(){
  if(!FBIN){ fbInLoad(); return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-wait\"></span><span><b>Wird geladen …</b></span></div></div>"; }
  if(FBIN.err) return "<p class=\"ag-note err\">"+esc(FBIN.err)+"</p>";
  if(!FBIN.items.length) return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-ic\">"+ic("mail")+"</span><span><b>Noch nichts eingegangen</b></span></div></div>";
  var neu = FBIN.items.filter(function(x){ return x.st!=="ok"; }), alt = FBIN.items.filter(function(x){ return x.st==="ok"; });
  var row = function(x){ var d = new Date(x.at || 0);
    return "<div class=\"ag-row ag-txt fb-it"+(x.st==="ok" ? " done" : "")+"\" data-id=\""+esc(x.id)+"\"><span class=\"ag-ic\">"+ic(x.kind==="fehler" ? "flag" : x.kind==="idee" ? "star" : "help")+"</span><span><b>"+esc(fbKindName(x.kind))+" · "+esc(x.name ? atn(x.name) : "Unbekannt")+"</b><small class=\"fb-meta\">"+esc(d.toLocaleDateString("de-DE")+" "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"})+(x.v ? " · "+x.v : ""))+"</small><span class=\"fb-tx\">"+esc(x.text||"")+"</span>"+
      "<span class=\"fb-acts\"><button type=\"button\" class=\"btn g s\" data-act=\"fbst\" data-id=\""+esc(x.id)+"\">"+(x.st==="ok" ? "Wieder offen" : "Erledigt")+"</button><button type=\"button\" class=\"btn g s fb-del\" data-act=\"fbdel\" data-id=\""+esc(x.id)+"\">Löschen</button></span></span></div>"; };
  var h = "<div class=\"ag-lbl\">Offen ("+neu.length+")</div><div class=\"ag-grp\" id=\"fbOpen\">"+(neu.length ? neu.map(row).join("") : "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("ok")+"</span><span><b>Alles erledigt</b></span></div>")+"</div>";
  if(alt.length) h += "<div class=\"ag-lbl\">Erledigt ("+alt.length+")</div><div class=\"ag-grp\">"+alt.map(row).join("")+"</div>";
  return h;
}
function fbSetSt(id){ var x = FBIN && FBIN.items.filter(function(i){ return i.id===id; })[0]; if(!x || !fbDb) return; var st = x.st==="ok" ? "neu" : "ok", old = x.st;
  x.st = st; refreshSettings(); fbDb.collection("feedback").doc(id).update({st:st}).catch(function(){ x.st = old; refreshSettings(); toast("Ändern fehlgeschlagen", false); }); }
function fbDel(id){ askChoice("Feedback löschen?", "Es ist danach weg.", [{lbl:"Löschen", cls:"del", fn:function(){ if(!fbDb) return;
  fbDb.collection("feedback").doc(id).delete().then(function(){ if(FBIN) FBIN.items = FBIN.items.filter(function(i){ return i.id!==id; }); refreshSettings(); }, function(){ toast("Löschen fehlgeschlagen", false); }); }}]); }
// geplante Einstellung (Ferdinand 07.12.: schon zeigen, grau mit „noch nicht verfügbar“)
function accSoon(i, t, sub){ return "<div class=\"ag-row ag-soon\" aria-disabled=\"true\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(t)+"</b><small>"+esc(sub ? sub+" · " : "")+"noch nicht verfügbar</small></span></div>"; }
function accSubHTML(v){
  var u = acct.user, h = "<div class=\"ag-card ag-pg\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(ACCPG[v])+"\">";
  h += "<div class=\"chi-top ag-pgtop\"><button type=\"button\" class=\"chi-x\" data-act=\"acctclose\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">"+esc(ACCPG[v])+"</b><span class=\"chi-sp\"></span></div>";
  if(v==="s-konto"){
    if(u) h += "<div class=\"ag-avtop\"><button type=\"button\" class=\"ag-avbtn\" data-act=\"avmenu\" aria-haspopup=\"dialog\" aria-label=\"Profilbild ändern\">"+avHTML("ag-avbig")+"</button><button type=\"button\" class=\"ag-avlnk\" data-act=\"avmenu\">"+(PROF && PROF.photo ? "Profilbild ändern" : "Profilbild hinzufügen")+"</button></div>";
    h += "<div class=\"ag-grp\">"+(u ? "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-uname\"><span class=\"ag-ic\">"+ic("user")+"</span><span><b>Benutzername</b><small>"+esc(PROF && PROF.name ? atn(PROF.name) : "Noch keiner – jetzt festlegen")+"</small></span><em class=\"chev\">›</em></button>" : "")+
      "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("mail")+"</span><span><b>E-Mail</b><small>"+esc(u ? u.email||"" : "")+"</small></span></div>"+
      "<button type=\"button\" class=\"ag-row\" data-act=\"pwopen\"><span class=\"ag-ic\">"+ic("lock")+"</span><span><b>Passwort ändern</b></span><em class=\"chev\">›</em></button>"+"</div>";
    if(u && PROF) h += "<div class=\"ag-lbl\">Creator</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"creatortgl\" role=\"switch\" aria-checked=\""+(PROF.creator===true)+"\"><span class=\"ag-ic\">"+ic("star")+"</span><span><b>Creator-Konto</b><small>Auch Leute, mit denen du nicht befreundet bist, können dich abonnieren und sehen deine öffentlichen Beiträge in Entdecken. Deine Abonnenten-Zahl ist dann für alle sichtbar.</small></span><em class=\"sw-mini"+(PROF.creator===true ? " on" : "")+"\"></em></button></div>";
    if(u) h += "<button type=\"button\" class=\"btn deltrip ag-kill\" data-act=\"acdel\">"+ic("del")+"Konto löschen</button>";
  } else if(v==="s-priv"){
    if(u) h += "<div class=\"ag-lbl\">Stories</div><div class=\"ag-grp\"><div class=\"ag-row ag-theme\"><span class=\"ag-ic\">"+ic("clock")+"</span><span><b>Stories sichtbar</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Stories sichtbar\">"+[[24, "24 h"], [48, "48 h"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"stdur\" data-v=\""+o[0]+"\" aria-checked=\""+(stDur()===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"+
      "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"staropen\"><span class=\"ag-ic\">"+ic("save")+"</span><span><b>Story-Archiv</b><small>Abgelaufene Stories, nur für dich</small></span><em class=\"chev\">›</em></button></div>";
    h += "<div class=\"ag-lbl\">Wer deine Inhalte sieht</div><div class=\"ag-grp\">"+(u ? "<div class=\"ag-row ag-theme\" id=\"defVis\"><span class=\"ag-ic\">"+ic("eye")+"</span><span><b>Neues startet als</b><small>Orte, Fotos, Notizen</small></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Standard-Sichtbarkeit\">"+[["trip","Reise"],["priv","Privat"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"defvis\" data-v=\""+o[0]+"\" aria-checked=\""+((lsGet("rp-defvis")==="priv" ? "priv" : "trip")===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>" : "");
  if(u) h += "<button type=\"button\" class=\"ag-row\" data-act=\"recshare\" role=\"switch\" aria-checked=\""+recShare+"\"><span class=\"ag-ic\">"+ic("share")+"</span><span><b>Veröffentlichte Orte teilen</b><small>Nur Orte, die du in den Details unter „Sichtbarkeit“ bewusst für Freunde veröffentlichst, erscheinen bei deinen Freunden unter „Entdecken“ und als Vorschlag – mit Bewertung, öffentlicher Notiz und Fotos. Private Notizen und Fotos nie.</small></span><em class=\"sw-mini"+(recShare?" on":"")+"\"></em></button>";
    h += (u ? "<button type=\"button\" class=\"ag-row\" data-act=\"locshareset\" role=\"switch\" aria-checked=\""+!ghostOn()+"\"><span class=\"ag-ic\">"+ic("pin")+"</span><span><b>Standort teilen</b><small>Nur während einer laufenden gemeinsamen Reise, mit Mitreisenden und Beobachtern. Aus = Privatsphäre-Modus.</small></span><em class=\"sw-mini"+(!ghostOn()?" on":"")+"\"></em></button>" : "")+(u ? "<button type=\"button\" class=\"ag-row\" data-act=\"hideset\" role=\"switch\" aria-checked=\""+!hideOn()+"\"><span class=\"ag-ic\">"+ic("compass")+"</span><span><b>In der Suche auffindbar</b><small>Andere finden dich über deinen Benutzernamen. Aus: nur noch über deinen Einladungslink; Freunde sehen dich weiter.</small></span><em class=\"sw-mini"+(!hideOn()?" on":"")+"\"></em></button>" : "")+"</div>";
    h += "<div class=\"ag-lbl\">Wer mit dir in Kontakt kommt</div><div class=\"ag-grp\">"+(u ? (function(k, i, t, sub){ var v = pvGet(k); return "<div class=\"ag-row ag-theme\" id=\"pv-"+k+"\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+t+"</b><small>"+sub+"</small></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\""+t+"\">"+[["f","Freunde"],["a","Alle"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"pvset\" data-k=\""+k+"\" data-v=\""+o[0]+"\" aria-checked=\""+(v===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"; })("msg", "comment", "Nachrichten", "Wer dir schreiben darf")+(function(k, i, t, sub){ var v = pvGet(k); return "<div class=\"ag-row ag-theme\" id=\"pv-"+k+"\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+t+"</b><small>"+sub+"</small></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\""+t+"\">"+[["f","Freunde"],["a","Alle"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"pvset\" data-k=\""+k+"\" data-v=\""+o[0]+"\" aria-checked=\""+(v===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"; })("inv", "plane", "Einladungen", "Wer dich zu Reisen einladen darf") : "")+"<div class=\"ag-row ag-txt\"><span class=\"ag-ic\">"+ic("note")+"</span><span><b>Kommentare</b><small>Kommentieren können nur Personen in deiner Reise (Mitreisende und Beobachter), die du selbst einlädst.</small></span></div>"+"</div>";
    if(u) h += "<div class=\"ag-lbl\">Chats</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" id=\"rdSet\" data-act=\"rdset\" role=\"switch\" aria-checked=\""+rdOn()+"\"><span class=\"ag-ic\">"+ic("ok")+"</span><span><b>Lesebestätigungen</b><small>Blaue Haken zeigen, dass eine Nachricht gelesen wurde. Aus gilt in beide Richtungen: Andere sehen es bei dir nicht, und du siehst es bei anderen nicht – auch in Gruppen. Zugestellt bleibt sichtbar.</small></span><em class=\"sw-mini"+(rdOn()?" on":"")+"\"></em></button>"+
      "<button type=\"button\" class=\"ag-row\" id=\"onSet\" data-act=\"onset\" role=\"switch\" aria-checked=\""+onOn()+"\"><span class=\"ag-ic\">"+ic("clock")+"</span><span><b>Online-Status</b><small>Im Chat steht „online“ oder „zuletzt online um …“. Aus gilt in beide Richtungen: Andere sehen deinen Status nicht, und du siehst ihren nicht.</small></span><em class=\"sw-mini"+(onOn()?" on":"")+"\"></em></button></div>";
    if(u) h += "<div class=\"ag-lbl\">Personen</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"accview\" data-v=\"friends\"><span class=\"ag-ic\">"+ic("friends")+"</span><span><b>Freunde und Gruppen</b><small>Freunde, Abos, deine Freundesgruppen</small></span><em class=\"chev\">›</em></button>"+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-blk\"><span class=\"ag-ic\">"+ic("ban")+"</span><span><b>Blockiert</b><small>"+(BLK.got ? (BLK.list.length ? BLK.list.length+(BLK.list.length===1 ? " Person" : " Personen") : "Niemand") : "Personen, die dich nicht erreichen")+"</small></span><em class=\"chev\">›</em></button>"+"</div>";
  } else if(v==="s-mitt"){
    if(u){ h += "<div class=\"ag-lbl\">Push</div>"+pushRowsHTML(); if(!PUSH.cfg) pushCfgLoad().then(refreshPushRows); }
    h += "<div class=\"ag-lbl\">Was du bekommst</div>"+ntKindsHTML();
    h += "<p class=\"ag-fn nt-leg\">"+ic("phone")+" Hinweis in der App · "+ic("bell")+" Push aufs iPhone. Tippe auf eine Art, um sie zu ändern. Unter „Mitteilungen“ im Profil steht alles weiterhin.</p>";
    var mu = (typeof CH!=="undefined" ? CH.list : []).filter(function(c){ return chMuted(c) && !chDelHid(c); });
    h += "<div class=\"ag-lbl\">Stummgeschaltet</div><div class=\"ag-grp\" id=\"ntMuted\">"+(mu.length ? mu.map(function(c){ var nm = c.grp ? chGrpName(c) : chName(chOther(c)); return "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic(c.grp ? "group" : "user")+"</span><span><b>"+esc(nm)+"</b><small>Chat stumm</small></span><button type=\"button\" class=\"btn g s\" data-act=\"ntunmute\" data-id=\""+esc(c.id)+"\">Wieder an</button></div>"; }).join("") : "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("mute")+"</span><span><b>Keine stummen Chats</b><small>Stumm schaltest du im Chat über den Namen oben</small></span></div>")+"</div>";
    h += "<div class=\"ag-grp\">"+accSoon("cal", "Reise-Erinnerungen", "Morgen geht’s los, Tagesplan am Morgen")+"</div>";
  } else if(v==="s-app"){
    h += "<div class=\"ag-grp\">"+"<div class=\"ag-row ag-theme\"><span class=\"ag-ic\">"+ic("sun")+"</span><span><b>Erscheinungsbild</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Erscheinungsbild\">"+[["auto","Auto"],["light","Hell"],["dark","Dunkel"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"theme\" data-v=\""+o[0]+"\" aria-checked=\""+(themeMode()===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"+"<div class=\"ag-row ag-theme\"><span class=\"ag-ic\">"+ic("ruler")+"</span><span><b>Entfernungen</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Entfernungen\">"+[["km","Kilometer"],["mi","Meilen"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"unit\" data-v=\""+o[0]+"\" aria-checked=\""+(uLbl()===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-off\"><span class=\"ag-ic\">"+ic("download")+"</span><span><b>Offline und Speicher</b><small>Offline-Karten, Stadtpakete, Kartenbereiche</small></span><em class=\"chev\">›</em></button>"+accSoon("camera", "Fotoqualität", "Beim Hochladen und im Mobilfunk")+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-geraet\"><span class=\"ag-ic\">"+ic("phone")+"</span><span><b>Gerätezugriff</b><small>Standort, Kamera, Fotos, Mikrofon</small></span><em class=\"chev\">›</em></button>"+"</div>";
    h += "<div class=\"ag-lbl\">Karte</div><div class=\"ag-grp\" id=\"mapSets\">"+MAPSETS.map(function(k){ var on = mapSetOn(k[0]); return "<button type=\"button\" class=\"ag-row\" data-act=\"mapset\" data-k=\""+k[0]+"\" role=\"switch\" aria-checked=\""+on+"\"><span class=\"ag-ic\">"+ic(k[1])+"</span><span><b>"+esc(k[2])+"</b><small>"+esc(k[3])+"</small></span><em class=\"sw-mini"+(on?" on":"")+"\"></em></button>"; }).join("")+"</div>";
    h += "<div class=\"ag-lbl\">Was du siehst</div><div class=\"ag-grp\">"+"<div class=\"ag-row ag-theme\" id=\"dcSet\"><span class=\"ag-ic\">"+ic("globe")+"</span><span><b>Entdecken zeigt</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Entdecken zeigt\">"+[["abos","Abos"],["friends","Freunde"],["all","Alle"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"dcsrcset\" data-v=\""+o[0]+"\" aria-checked=\""+(dcSrc===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>"+
      "<button type=\"button\" class=\"ag-row\" data-act=\"dcdemoset\" role=\"switch\" aria-checked=\""+dcDemoOn()+"\"><span class=\"ag-ic\">"+ic("star")+"</span><span><b>Beispiele in Entdecken</b><small>Beispiel-Orte, solange noch wenig von Freunden kommt</small></span><em class=\"sw-mini"+(dcDemoOn()?" on":"")+"\"></em></button>"+"</div>";
  // ÖPNV-Karte (Transitland): Schlüssel nur auf dem Gerät, nicht im öffentlichen Code
  var tk = lsGet("rp-tlkey") || "";
  // Gemeinsamer Schlüssel aktiv: Zeile nur für den Verwalter (Ferdinand) bzw. wenn auf dem Gerät ein eigener Schlüssel liegt
  if(tk || !TL.cfg || TL.bad || keyAdmin()){
  h += "<div class=\"ag-lbl\">ÖPNV-Karte</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"tltoggle\" aria-expanded=\""+tlOpen+"\"><span class=\"ag-ic\">"+ic("route")+"</span><span><b>Transitland-Schlüssel</b><small>"+(tk ? (TL.bad ? "Abgelehnt – ÖPNV aus OpenStreetMap" : "Eigener Schlüssel – nur auf diesem Gerät") : TL.cfg ? (TL.bad ? "Abgelehnt – ÖPNV aus OpenStreetMap" : "Aktiv – für alle eingerichtet") : "Nicht eingerichtet – ÖPNV aus OpenStreetMap")+"</small></span><em class=\"chev\">"+(tlOpen?"⌄":"›")+"</em></button>";
  if(tlOpen && (TL.bad || TL.cfgSt)) h += "<div class=\"ag-in\"><p class=\"note\">"+esc([TL.bad ? TL.why : "", TL.cfgSt || ""].filter(Boolean).join(" · "))+"</p></div>";
  if(tlOpen) h += "<div class=\"ag-in\"><div class=\"gkey\"><input type=\"password\" id=\"tlKeyIn\" autocomplete=\"off\" spellcheck=\"false\" autocapitalize=\"off\" placeholder=\""+(tk?"••••••••"+esc(tk.slice(-4)):"iwa_live_…")+"\" aria-label=\"Transitland-API-Schlüssel\"><button type=\"button\" class=\"btn s\" data-act=\"tlkeysave\">Speichern</button>"+(tk?"<button type=\"button\" class=\"btn g s\" data-act=\"tlkeydel\">Entfernen</button>":"")+"</div>"+(tlMsg?"<p class=\"note\">"+esc(tlMsg)+"</p>":"")+"</div>";
  h += "</div>";
  }
  // Events entfernt (Ferdinand 08.12.): kein Ticketmaster-Bereich mehr im Konto
  } else if(v==="s-daten"){
  // Sicherung
  h += "<div class=\"ag-lbl\">Sicherung</div><div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"export\"><span class=\"ag-ic\">"+ic("download")+"</span><span><b>Plan als Datei sichern</b></span><em class=\"chev\">›</em></button><label class=\"ag-row\" for=\"impFileG\"><span class=\"ag-ic\">"+ic("imp")+"</span><span><b>Sicherung laden</b></span><em class=\"chev\">›</em></label></div>";
    if(acct.user) h += "<div class=\"ag-grp ag-mt\"><button type=\"button\" class=\"ag-row\" data-act=\"dlall\""+(ACCDL==="busy" ? " disabled" : "")+"><span class=\"ag-ic\">"+ic("download")+"</span><span><b>Alle Daten herunterladen</b><small>"+(ACCDL==="busy" ? "Wird gesammelt …" : ACCDL ? esc(ACCDL) : "Reisen, eigene Fotos, Chats, Profil, Freunde, Mitteilungen als eine Datei")+"</small></span>"+(ACCDL==="busy" ? "<span class=\"ag-wait\"></span>" : "<em class=\"chev\">›</em>")+"</button></div>";
    if(acct.user) h += "<div class=\"ag-grp ag-mt\"><button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-muell\"><span class=\"ag-ic\">"+ic("search")+"</span><span><b>Datenmüll prüfen</b><small>Reste gelöschter Reisen und Orte zählen</small></span><em class=\"chev\">›</em></button></div>";
    h += errBlock();
  } else if(v==="s-muell"){
    h += muellHTML();
  } else if(v==="s-off"){
    h += accOffHTML();
  } else if(v==="s-uname"){
    h += "<form class=\"gnew ag-unf\" id=\"unForm\"><input type=\"text\" id=\"unIn\" maxlength=\"20\" value=\""+esc(PROF ? PROF.name : "")+"\" placeholder=\"z. B. ferdinand\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\" aria-label=\"Benutzername\"><button type=\"submit\" class=\"btn s\">Speichern</button></form>";
    h += "<p class=\"ag-note\" id=\"unMsg\">"+esc(unameMsg || "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich. Unter diesem Namen finden dich andere.")+"</p>";
  } else if(v==="s-blk"){
    h += blkPageHTML();
  } else if(v==="s-fb"){
    h += fbFormHTML();
  } else if(v==="s-fbin"){
    h += fbInHTML();
  } else if(v==="s-repin"){
    h += repInHTML();
  } else if(v==="s-dsch"){
    h += accDschHTML();
  } else if(v==="s-geraet"){
    h += accDevHTML();
  } else if(v==="s-hilfe"){
    h += "<div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"demo\"><span class=\"ag-ic\">"+ic("play")+"</span><span><b>App-Demo ansehen</b><small>Funktionen kurz gezeigt</small></span><em class=\"chev\">›</em></button>"+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-fb\"><span class=\"ag-ic\">"+ic("help")+"</span><span><b>Hilfe und Feedback</b><small>Frage stellen, Fehler melden, Idee schicken</small></span><em class=\"chev\">›</em></button>"+(keyAdmin() ? "<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-fbin\"><span class=\"ag-ic\">"+ic("mail")+"</span><span><b>Eingegangenes Feedback</b><small>Nur für dich sichtbar</small></span><em class=\"chev\">›</em></button>"+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-repin\"><span class=\"ag-ic\">"+ic("flag")+"</span><span><b>Meldungen</b><small>Gemeldete Inhalte und Personen, binnen 24 Std. prüfen</small></span><em class=\"chev\">›</em></button>" : "")+"<button type=\"button\" class=\"ag-row ag-nav\" data-act=\"accview\" data-v=\"s-dsch\"><span class=\"ag-ic\">"+ic("shield")+"</span><span><b>Datenschutz</b><small>Was privat bleibt, Datenschutzerklärung, Impressum</small></span><em class=\"chev\">›</em></button>"+
      "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("info")+"</span><span><b>Version</b><small id=\"accVer\">"+esc(ACCVER || "…")+"</small></span></div></div>";
    if(!ACCVER) try { caches.keys().then(function(ks){ ACCVER = ks.filter(function(k){ return /^reiseplan-v\d/.test(k); }).map(function(k){ return k.replace("reiseplan-", ""); }).join(", ") || "unbekannt"; var e = $("accVer"); if(e) e.textContent = ACCVER; }); } catch(e){ ACCVER = "unbekannt"; }
  }
  return h+"</div>";
}
var ACCVER = "";
/* Offline und Speicher (Einstellungen › App und Karte): was auf dem Gerät liegt, einzeln löschen */
var ACCOFF = null;
function accOffLoad(){ if(!window.caches){ ACCOFF = {na:true}; return; }
  var est = navigator.storage && navigator.storage.estimate ? navigator.storage.estimate().catch(function(){ return null; }) : Promise.resolve(null);
  var cnt = function(n){ return caches.has(n).then(function(h){ return h ? caches.open(n).then(function(c){ return c.keys(); }).then(function(k){ return k.length; }) : 0; }).catch(function(){ return 0; }); };
  Promise.all([est, cnt("reiseplan-tiles"), cnt("reiseplan-stadt"), caches.keys()]).then(function(r){
    var packs = (r[3]||[]).filter(function(k){ return k.indexOf("reiseplan-offline-")===0; }).map(function(k){ var tid = k.slice(18), m = offMeta(tid) || {}; return {tid:tid, cache:k, m:m}; });
    ACCOFF = {est:r[0], tiles:r[1], city:r[2], packs:packs}; if(accView==="s-off" && !$("acctPop").hidden) refreshSettings(); }); }
function accMB(b){ return b >= 1e9 ? String((b/1e9).toFixed(1)).replace(".", ",")+"\u00a0GB" : b < 1e6 ? "unter 1\u00a0MB" : Math.round(b/1e6)+"\u00a0MB"; }
function accOffHTML(){
  if(!ACCOFF){ accOffLoad(); return "<p class=\"note ag-wait\" role=\"status\"><i class=\"ldspin\" aria-hidden=\"true\"></i>Speicher wird geprüft …</p>"; }
  if(ACCOFF.na) return "<p class=\"note\">Dieser Browser speichert nichts für unterwegs.</p>";
  var A = ACCOFF, h = "", row = function(i, t, sub, act, v){ return "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(t)+"</b><small>"+esc(sub)+"</small></span>"+(act ? "<button type=\"button\" class=\"btn g s ag-del\" data-act=\""+act+"\""+(v ? " data-v=\""+esc(v)+"\"" : "")+">Löschen</button>" : "")+"</div>"; };
  if(A.est && A.est.usage!=null) h += "<div class=\"ag-grp\">"+row("download", "Belegt auf diesem Gerät", accMB(A.est.usage)+(A.est.quota ? " von "+accMB(A.est.quota)+" möglich" : ""))+"</div>";
  h += "<div class=\"ag-lbl\">Offline-Karten je Reise</div><div class=\"ag-grp\">";
  h += A.packs.length ? A.packs.map(function(p){ var t = S.trips[p.tid], m = p.m;
      return row("map", t && t.name || "Gelöschte Reise", (m.at ? "Gespeichert am "+new Date(m.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}) : "Gespeichert")+(m.mb ? " · "+String(m.mb).replace(".", ",")+"\u00a0MB" : m.n ? " · "+m.n+"\u00a0Kacheln" : ""), "offdelx", p.tid); }).join("")
    : "<div class=\"ag-row\"><span><small>Noch keine. Laden geht im Reise-Menü unter „Offline verfügbar“.</small></span></div>";
  h += "</div><div class=\"ag-lbl\">Zwischenspeicher</div><div class=\"ag-grp\">"+
    row("map", "Besuchte Kartenbereiche", A.tiles ? A.tiles+"\u00a0Kacheln · lädt bei Bedarf neu" : "Leer", A.tiles ? "offdelc" : "", "reiseplan-tiles")+
    row("route", "Stadtpakete (ÖPNV)", A.city ? A.city+"\u00a0Dateien · lädt bei Bedarf neu" : "Leer", A.city ? "offdelc" : "", "reiseplan-stadt")+"</div>";
  return h; }
function accOffDel(cache, tid, what){
  askChoice(what+" löschen?", tid ? "Die Karte dieser Reise ist dann ohne Netz nicht mehr da. Du kannst sie im Reise-Menü neu laden." : "Wird beim nächsten Ansehen wieder aus dem Netz geladen.", [{lbl:"Löschen", cls:"del", fn:function(){
    caches.delete(cache).then(function(){ if(tid) try { localStorage.removeItem(offKey(tid)); } catch(e){} ACCOFF = null; refreshSettings(); toast(what+" gelöscht", false); }); }}]); }
/* Erscheinungsbild (Einstellungen › App und Karte): Auto (wie das Gerät), Hell, Dunkel – nur auf diesem Gerät.
   Die Dunkel-Regeln stehen in @media (prefers-color-scheme: dark); bei fester Wahl wird deren Bedingung im CSSOM
   auf immer wahr/falsch gestellt (Reihenfolge der Regeln bleibt), dazu data-theme für die :root-Wächter. */
function themeMode(){ var m = lsGet("rp-theme"); return m==="light" || m==="dark" ? m : "auto"; }
function themeApply(){ var m = themeMode(), de = document.documentElement, was = typeof darkMQ!=="undefined" ? isDark() : null;
  if(m==="auto") de.removeAttribute("data-theme"); else de.setAttribute("data-theme", m);
  [].forEach.call(document.styleSheets, function(sh){ var rs; try { rs = sh.cssRules; } catch(e){ return; } if(!rs) return;
    [].forEach.call(rs, function(r){ if(!r.media || r.type!==4) return; if(r._th==null){ if(!/prefers-color-scheme/.test(r.media.mediaText)) return; r._th = r.media.mediaText; }
      var t = r._th; if(m!=="auto") t = t.replace(/\(\s*prefers-color-scheme\s*:\s*(dark|light)\s*\)/g, function(_, k){ return k===m ? "(min-width: 0px)" : "(max-width: 0px)"; });
      if(r.media.mediaText!==t) r.media.mediaText = t; }); });
  document.querySelectorAll("meta[name=theme-color]").forEach(function(mt){ if(mt._m==null) mt._m = mt.getAttribute("media") || ""; var d = /dark/.test(mt._m);
    if(m==="auto") mt.setAttribute("media", mt._m); else mt.setAttribute("media", (d ? m==="dark" : m==="light") ? "all" : "not all"); });
  if(was!==null && was!==isDark() && typeof map!=="undefined" && map && map.setStyle){ mapReady = false; map.setStyle(STYLE_URL, {diff:false}); } }
themeApply();
/* ---------- Konto löschen: mit Passwort bestätigen; Inhalte bleiben als „Gelöschter Nutzer“ ---------- */
function acdelOpen(msg, busy){
  var el = $("adPop"); if(!el){ el = document.createElement("div"); el.id = "adPop"; el.className = "cfpop"; document.body.appendChild(el); }
  var pw = $("adPw"), keep = pw ? pw.value : "";
  el.innerHTML = "<form class=\"cf-card ad-card\" id=\"adForm\" role=\"alertdialog\" aria-modal=\"true\" aria-labelledby=\"adT\"><b id=\"adT\">Konto endgültig löschen?</b>"+
    "<p>Dein Konto, dein Benutzername, dein Profilbild und deine Freundesliste werden gelöscht. Kommentare, Empfehlungen, Fotos und Chat-Nachrichten bleiben für andere sichtbar – als „"+DELN+"“.</p>"+
    "<p>Gemeinsame Reisen gehen an deine Mitreisenden über, Reisen nur für dich werden gelöscht. Das lässt sich nicht rückgängig machen.</p>"+
    "<input type=\"password\" id=\"adPw\" autocomplete=\"current-password\" placeholder=\"Passwort zur Bestätigung\" aria-label=\"Passwort zur Bestätigung\""+(busy ? " disabled" : "")+">"+
    (msg ? "<p class=\"ad-msg\" role=\"status\">"+esc(msg)+"</p>" : "")+
    "<div class=\"cf-row\"><button type=\"button\" class=\"cf-no\" data-act=\"adno\""+(busy ? " disabled" : "")+">Abbrechen</button><button type=\"submit\" class=\"cf-ok del\""+(busy ? " disabled" : "")+">"+(busy ? "Lösche …" : "Löschen")+"</button></div></form>";
  el.hidden = false; $("adPw").value = keep;
  el.onclick = function(ev){ ev.stopPropagation(); if(busy) return; if(ev.target===el || ev.target.closest("[data-act=adno]")) acdelClose(); };
  el.querySelector("form").onsubmit = function(ev){ ev.preventDefault(); if(!busy) acctDelete($("adPw").value); };
  if(!busy) setTimeout(function(){ var i = $("adPw"); if(i) i.focus(); }, 0);
}
function acdelClose(){ var el = $("adPop"); if(el){ el.hidden = true; el.innerHTML = ""; } }
document.addEventListener("keydown", function(ev){ var el = $("adPop"); if(ev.key==="Escape" && el && !el.hidden && !el.querySelector("[disabled]")){ ev.stopPropagation(); acdelClose(); } }, true);
// räumt ein Konto ab, ohne fremde Inhalte zu berühren: nur eigene Einträge ändern, die die Regeln schon erlauben
function acctWipe(me){
  var FV = window.firebase.firestore.FieldValue, quiet = function(p){ return p.catch(function(){}); }, low = PROF && PROF.nameLower;
  var each = function(q, fn){ return quiet(q.get().then(function(qs){ return Promise.all(qs.docs.map(function(d){ return quiet(fn(d)); })); })); };
  // Reisen: eigene Kommentare ohne E-Mail, Standort weg; danach übergeben, löschen oder verlassen
  var trips = quiet(myTrips().get().then(function(qs){ return Promise.all(qs.docs.map(function(d){
    var v = d.data() || {}, id = d.id, ref = tripRef(id), mem = (v.members||[]).filter(function(x){ return x!==me; }), vw = v.viewers||[];
    var prep = Promise.all(["comments", "pcomments"].map(function(c){ return each(ref.collection(c).where("by", "==", me), function(x){ return x.ref.update({email:FV.delete()}); }); }).concat([quiet(ref.collection("loc").doc(me).delete())]));
    return prep.then(function(){
      var up = {members:FV.arrayRemove(me), viewers:FV.arrayRemove(me)}; up["memberEmails."+me] = FV.delete();
      if((v.admins||[]).indexOf(me) > -1) up.admins = FV.arrayRemove(me);
      if(v.owner!==me) return quiet(ref.update(up));
      if(!mem.length) return quiet(ref.set({json:"", deleted:true, updatedAt:Date.now()}, {merge:true})).then(function(){ return quiet(privRef(id).delete()); });
      var next = mem.filter(function(x){ return vw.indexOf(x) < 0 && (v.admins||[]).indexOf(x) > -1; })[0] || mem.filter(function(x){ return vw.indexOf(x) < 0; })[0] || mem[0];
      if((v.admins||[]).indexOf(next) > -1) up.admins = (v.admins||[]).filter(function(x){ return x!==next && x!==me; }); // Admin wird Besitzer
      up.owner = next; up.members = mem; up.viewers = vw.filter(function(x){ return x!==me && x!==next; });
      return quiet(ref.update(up));
    });
  })); }));
  var inv = myMail() ? each(fbDb.collection("trips").where("invites", "array-contains", myMail()), function(d){ return d.ref.update({invites:FV.arrayRemove(myMail()), viewInvites:FV.arrayRemove(myMail())}); }) : Promise.resolve();
  var fol = Promise.all(["from", "to"].map(function(k){ return each(fbDb.collection("follows").where(k, "==", me), function(d){ return d.ref.delete(); }); }));
  var frq = Promise.all(["from", "to"].map(function(k){ return each(fbDb.collection("friendReqs").where(k, "==", me), function(d){ return d.ref.delete(); }); }));
  var pub = each(pubCol().where("by", "==", me), function(d){ return d.ref.update({name:DELN}); });
  // Abos: aus den Abonnenten-Zahlen austragen, eigene Abo-Liste löschen; Creator-Konto aus
  var abo = quiet(fbDb.collection("abos").doc(me).get().then(function(d){ var cnt = (d.exists && d.data().cnt) || [];
    return Promise.all(cnt.map(function(u){ var s = subRef(u), m = s.collection("by").doc(me);
      return quiet(fbDb.runTransaction(function(tx){ return tx.get(m).then(function(md){ return tx.get(s).then(function(sd){ if(md.exists){ tx.set(s, {n:Math.max(0, (sd.exists ? sd.data().n||0 : 0) - 1)}); tx.delete(m); } }); }); })); }));
  }).then(function(){ return fbDb.collection("abos").doc(me).delete(); }));
  var an = typeof anWipe==="function" ? quiet(anWipe(me, each)) : Promise.resolve(); // Ankündigungen, Eingang, erhaltene Tipps
  var frl = typeof frlWipe==="function" ? quiet(frlWipe(me)) : Promise.resolve(); // Standort bei Freunden + eigene Einstellungen
  var avf = avStPath() ? quiet(spDel(avStPath())) : Promise.resolve(); // Profilbild-Datei in Storage
  var onl = quiet(presWipe(me)); // „zuletzt online“
  return Promise.all([trips, inv, fol, frq, pub, abo, an, frl, avf, onl]).then(function(){
    // zuletzt Benutzername freigeben und Profil durch den Platzhalter ersetzen (ohne Foto, nicht mehr suchbar)
    return (low ? quiet(fbDb.collection("usernames").doc(low).delete()) : Promise.resolve()).then(function(){
      return fbDb.collection("profiles").doc(me).set({name:DELN, nameLower:DELN.toLowerCase(), deleted:true, at:Date.now()});
    });
  });
}
// Wie die iPhone-App: Der Server räumt ab (Function kontoLoeschen, auch Lesestände, Stories, Highlights, Blockierliste) und löscht die Anmeldung –
// läuft weiter, wenn die Seite zugeht. true = erledigt; Server nicht erreichbar oder abgelehnt → false, dann räumt die App wie bisher selbst ab
function acctServerWeg(u, me){
  if(typeof u.getIdToken!=="function") return Promise.resolve(false);
  var bild = avStPath() ? spDel(avStPath()).catch(function(){}) : Promise.resolve();   // Profilbild-Datei: der Server hat kein Recht auf Storage
  return Promise.all([bild, presWipe(me).catch(function(){})]).then(function(){ return u.getIdToken(true); }).then(function(tok){ authAbsicht(); return mailFn("kontoLoeschen", {bestaetigt:true}, tok, 125000); })
    .then(function(r){ return !!(r && r.ok); }, function(){ return false; });
}
function acctDelete(pw){
  var u = window.firebase.auth().currentUser;
  if(!u || !acct.user){ acdelOpen("Nicht angemeldet."); return; }
  if(!pw){ acdelOpen("Bitte dein Passwort eingeben."); return; }
  if(!navigator.onLine){ acdelOpen("Zum Löschen bitte online gehen."); return; }
  acdelOpen("", true);
  var me = u.uid, step = "auth";
  u.reauthenticateWithCredential(window.firebase.auth.EmailAuthProvider.credential(u.email, pw)).then(function(){
    step = "data"; return pushAllesWeg(me);
  }).then(function(){ return acctServerWeg(u, me); }).then(function(weg){
    if(weg) return; return acctWipe(me).then(function(){ step = "user"; authAbsicht(); return u.delete(); });
  }).then(function(){
    acdelClose(); closeSettings(); acctLocalClear("Dein Konto wurde gelöscht.");
  }, function(e){
    PRS.weg = false; var c = e && e.code || "";
    acdelOpen(step==="auth" ? (/wrong-password|invalid-credential|invalid-login/.test(c) ? "Das Passwort stimmt nicht." : /too-many/.test(c) ? "Zu viele Versuche – bitte später erneut." : acctErr(e))
      : "Löschen fehlgeschlagen: "+((e && e.message) || "unbekannter Fehler")+". Bitte erneut versuchen.");
  });
}
/* ---------- Passwort ändern (Einstellungen › Konto): aktuelles Passwort bestätigen, neues zweimal ---------- */
function pwOpen(msg, busy, ok){
  var el = buPop("pwPop"); // Bereich von unten (08.12.2026)
  var keep = ["pwOld", "pwNew", "pwNew2"].map(function(id){ var i = $(id); return i ? i.value : ""; }), h;
  if(ok){ h = "<div class=\"pop-card ad-card pw-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"pwT\">"+buHead("<span id=\"pwT\">Passwort geändert</span>", "data-act=\"pwno\"")+"<p class=\"note\">Ab jetzt meldest du dich mit dem neuen Passwort an.</p><div class=\"pop-foot\"><button type=\"button\" class=\"pf-go cf-ok\" data-act=\"pwno\">Fertig</button></div></div>"; }
  else h = "<form class=\"pop-card ad-card pw-card\" id=\"pwForm\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"pwT\">"+buHead("<span id=\"pwT\">Passwort ändern</span>", "data-act=\"pwno\""+(busy ? " disabled" : ""))+
    "<input type=\"password\" id=\"pwOld\" autocomplete=\"current-password\" placeholder=\"Aktuelles Passwort\" aria-label=\"Aktuelles Passwort\""+(busy ? " disabled" : "")+">"+
    "<input type=\"password\" id=\"pwNew\" autocomplete=\"new-password\" placeholder=\"Neues Passwort (mind. 6 Zeichen)\" aria-label=\"Neues Passwort\""+(busy ? " disabled" : "")+">"+
    "<input type=\"password\" id=\"pwNew2\" autocomplete=\"new-password\" placeholder=\"Neues Passwort wiederholen\" aria-label=\"Neues Passwort wiederholen\""+(busy ? " disabled" : "")+">"+
    (msg ? "<p class=\"ad-msg\" role=\"status\">"+esc(msg)+"</p>" : "")+
    "<div class=\"pop-foot\"><button type=\"submit\" class=\"pf-go cf-ok\""+(busy ? " disabled" : "")+">"+(busy ? "Ändere …" : "Ändern")+"</button></div></form>";
  buShow(el, h); ["pwOld", "pwNew", "pwNew2"].forEach(function(id, i){ var f = $(id); if(f) f.value = keep[i]; });
  el.onclick = function(ev){ ev.stopPropagation(); if(busy) return; if(ev.target===el || ev.target.closest("[data-act=pwno]")) pwClose(); };
  var fm = el.querySelector("form"); if(fm) fm.onsubmit = function(ev){ ev.preventDefault(); if(!busy) pwChange($("pwOld").value, $("pwNew").value, $("pwNew2").value); };
  if(!busy && !ok && !msg) setTimeout(function(){ var i = $("pwOld"); if(i) i.focus(); }, 0);
}
function pwClose(){ var el = $("pwPop"); if(el){ el.hidden = true; el.innerHTML = ""; } }
document.addEventListener("keydown", function(ev){ var el = $("pwPop"); if(ev.key==="Escape" && el && !el.hidden && !el.querySelector("[disabled]")){ ev.stopPropagation(); pwClose(); } }, true);
function pwChange(old, nw, nw2){
  var u = window.firebase.auth().currentUser;
  if(!u || !acct.user){ pwOpen("Nicht angemeldet."); return; }
  if(!old){ pwOpen("Bitte dein aktuelles Passwort eingeben."); return; }
  if((nw||"").length < 6){ pwOpen("Das neue Passwort braucht mindestens 6 Zeichen."); return; }
  if(nw!==nw2){ pwOpen("Die beiden neuen Passwörter sind nicht gleich."); return; }
  if(nw===old){ pwOpen("Das neue Passwort ist dasselbe wie das alte."); return; }
  if(!navigator.onLine){ pwOpen("Zum Ändern bitte online gehen."); return; }
  pwOpen("", true);
  var step = "auth";
  u.reauthenticateWithCredential(window.firebase.auth.EmailAuthProvider.credential(u.email, old)).then(function(){ step = "set"; return u.updatePassword(nw); }).then(function(){ pwOpen("", false, true); }, function(e){
    var c = e && e.code || "";
    pwOpen(/wrong-password|invalid-credential|invalid-login/.test(c) ? "Das aktuelle Passwort stimmt nicht." : /too-many/.test(c) ? "Zu viele Versuche – bitte später erneut." : /weak-password/.test(c) ? "Das neue Passwort ist zu schwach." : acctErr(e));
  });
}
/* Passwort vergessen (Ferdinand 10.12.2026, Entwurf A „Bereich von unten“): statt eines kleinen Texts unter der Anmeldung ein eigener Bereich.
   Schritt 1: Adresse (aus der Anmeldung übernommen) + „Link senden“. Schritt 2: Haken „Mail ist unterwegs“, Spam-Hinweis, nur der neueste Link gilt,
   „Erneut senden“ erst nach 60 s. Der Server schickt höchstens 3 Mails pro Stunde und Adresse (RESOURCE_EXHAUSTED → too-many); die App zählt
   die eigenen Sendungen je Adresse mit (localStorage rp-fgsent), um Nummer, Wartezeit und Grenze anzuzeigen. Versand bleibt sendReset. */
var PWF = null, FGWAIT = 60000, FGMAX = 3, FGHOUR = 3600000, fgTick = 0;
var FG_IC = {ok:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M6 12.5l4 4 8-9\"/></svg>",
  spam:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 13l2.5-7h11L20 13v5a1.5 1.5 0 01-1.5 1.5h-13A1.5 1.5 0 014 18z\"/><path d=\"M4 13h4.5l1 2h5l1-2H20\"/></svg>",
  link:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1\"/><path d=\"M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1\"/></svg>",
  clock:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.1\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"8.5\"/><path d=\"M12 7.5V12l3 2\"/></svg>"};
function fgSent(mail, add){
  var all = {}, now = Date.now(), k = String(mail || "").toLowerCase();
  try { all = JSON.parse(localStorage.getItem("rp-fgsent") || "{}") || {}; } catch(e){ all = {}; }
  Object.keys(all).forEach(function(m){ all[m] = (all[m] || []).filter(function(t){ return now - t < FGHOUR; }); if(!all[m].length) delete all[m]; });
  if(add) (all[k] = all[k] || []).push(add===true ? now : add);
  try { localStorage.setItem("rp-fgsent", JSON.stringify(all)); } catch(e){}
  return (all[k] || []).slice().sort();
}
// Zustand der Sendungen: Anzahl in der letzten Stunde, ab wann wieder gesendet werden darf (Wartezeit oder Grenze), Grenze erreicht?
function fgState(mail){ var l = fgSent(mail), n = l.length, last = n ? l[n-1] : 0, lim = n >= FGMAX || !!(PWF && PWF.lim);
  var at = lim ? (PWF && PWF.lim ? Math.max(PWF.lim, n >= FGMAX ? l[n-FGMAX] + FGHOUR : 0) : l[n-FGMAX] + FGHOUR) : last + FGWAIT;
  return {n:n, lim:lim, at:at}; }
function fgClock(t){ var d = new Date(t); return d.getHours()+":"+("0"+d.getMinutes()).slice(-2); }
function fgAgainTxt(){ if(!PWF) return ""; var s = fgState(PWF.mail), left = s.at - Date.now();
  if(left <= 0) return "Erneut senden"; if(s.lim) return "Erneut senden ab "+fgClock(s.at);
  var sec = Math.ceil(left/1000); return "Erneut senden in "+Math.floor(sec/60)+":"+("0"+(sec%60)).slice(-2); }
function fgOpen(){
  var m = $("acMail"), v = m ? m.value.trim() : "";
  PWF = {mail:v, step:"form", busy:false, msg:"", lim:0};
  // Schon in der letzten Minute an diese Adresse geschickt: gleich die Bestätigung zeigen (kein zweiter Versand aus Versehen)
  if(v && fgSent(v).length && fgState(v).at > Date.now()) PWF.step = "sent";
  if(m) m.blur();
  fgRender(); if(!v) setTimeout(function(){ var i = $("fgMail"); if(i) i.focus(); }, 0);
}
function fgRow(ic, t, s, warn){ return "<div class=\"fg-row"+(warn ? " warn" : "")+"\"><span class=\"fg-ci\">"+ic+"</span><div><b>"+t+"</b>"+s+"</div></div>"; }
function fgRender(){
  if(!PWF) return; var el = buPop("fgPop"), h;
  el.classList.add("fg-pop");
  if(PWF.step==="sent"){
    var s = fgState(PWF.mail), wait = s.at > Date.now();
    h = "<div class=\"pop-card fg-card fg-sent\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"fgH\">"+buHead("", "data-act=\"fgx\"")+
      "<div class=\"fg-ok\">"+FG_IC.ok+"</div><h3 class=\"fg-h\" id=\"fgH\">Mail ist unterwegs</h3>"+
      "<p class=\"fg-to\">an <b>"+esc(PWF.mail)+"</b>"+(s.n > 1 ? " · "+s.n+". Mail" : "")+"</p>"+
      "<div class=\"fg-isl\">"+fgRow(FG_IC.spam, "Nichts da?", "Schau auch im Spam-Ordner nach und prüfe die Adresse. Absender: Yovamo")+
      (s.lim ? fgRow(FG_IC.clock, "Erst einmal genug Mails", "Neue Mail wieder ab "+fgClock(s.at)+" möglich. Nimm den Link aus der neuesten Mail.", true)
             : fgRow(FG_IC.link, "Nur der neueste Link gilt", "Sendest du erneut, sind ältere Links ungültig."))+"</div>"+
      (PWF.msg ? "<p class=\"fg-err\" role=\"alert\">"+esc(PWF.msg)+"</p>" : "")+
      "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-act=\"fgback\">Zur Anmeldung</button>"+
      "<button type=\"button\" class=\"pf-alt\" id=\"fgAgain\" data-act=\"fgagain\""+(wait || PWF.busy ? " disabled" : "")+">"+(PWF.busy ? "Sende …" : fgAgainTxt())+"</button></div></div>";
  } else {
    h = "<form class=\"pop-card fg-card\" id=\"fgForm\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"fgT\" novalidate>"+buHead("<span id=\"fgT\">Passwort zurücksetzen</span>", "data-act=\"fgx\"")+
      "<p class=\"fg-tx\">Wir schicken dir einen Link, mit dem du ein neues Passwort festlegst.</p>"+
      "<label class=\"fg-fld\">"+GI_IC.mail+"<input type=\"email\" id=\"fgMail\" autocomplete=\"email\" inputmode=\"email\" placeholder=\"E-Mail\" aria-label=\"E-Mail\" value=\""+esc(PWF.mail)+"\""+(PWF.busy ? " disabled" : "")+"></label>"+
      (PWF.msg ? "<p class=\"fg-err\" role=\"alert\">"+esc(PWF.msg)+"</p>" : "")+
      "<div class=\"pop-foot\"><button type=\"submit\" class=\"pf-go\""+(PWF.busy ? " disabled" : "")+">"+(PWF.busy ? "Sende …" : "Link senden")+"</button></div></form>";
  }
  var fresh = el.hidden; buShow(el, h);
  if(PWF.step==="sent" && PWF.anim && !reduceMotion){ PWF.anim = false; var ok = el.querySelector(".fg-ok"); if(ok && typeof fxCheck==="function") fxCheck(ok); }
  var fm = $("fgForm"); if(fm) fm.onsubmit = function(ev){ ev.preventDefault(); fgSend($("fgMail").value); };
  el.onclick = function(ev){ ev.stopPropagation(); if(ev.target===el || ev.target.closest("[data-act=fgx]")){ if(!PWF || !PWF.busy) fgClose(); return; }
    if(ev.target.closest("[data-act=fgback]")) fgClose(true); else if(ev.target.closest("[data-act=fgagain]")) fgSend(PWF.mail); };
  clearInterval(fgTick); if(PWF.step==="sent") fgTick = setInterval(function(){ var b = $("fgAgain"); if(!PWF || !b){ clearInterval(fgTick); return; }
    if(PWF.busy) return; var t = fgAgainTxt(), on = t==="Erneut senden"; if(b.textContent!==t) b.textContent = t; b.disabled = !on; if(on) clearInterval(fgTick); }, 1000);
  return fresh;
}
function fgSend(mail){
  if(!PWF || PWF.busy) return; mail = String(mail || "").trim(); PWF.mail = mail;
  if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)){ PWF.msg = mail ? "Die E-Mail-Adresse ist ungültig." : "Bitte gib deine E-Mail ein."; PWF.step = "form"; fgRender(); var i = $("fgMail"); if(i){ if(typeof fxBad==="function") fxBad(i); i.focus(); } return; }
  if(!navigator.onLine){ PWF.msg = "Keine Verbindung. Versuch es gleich noch einmal."; fgRender(); return; }
  var s = fgState(mail); if(s.at > Date.now() && s.n){ PWF.step = "sent"; PWF.msg = ""; fgRender(); return; }
  var i = $("fgMail"); if(i) i.blur();
  PWF.busy = true; PWF.msg = ""; fgRender();
  sendReset(mail).then(function(){ if(!PWF) return; fgSent(mail, true); PWF.busy = false; PWF.anim = true; PWF.step = "sent"; fgRender(); }, function(e){ if(!PWF) return; PWF.busy = false;
    if(/too-many/.test(e && e.code || "")){ PWF.lim = Date.now() + FGHOUR; PWF.step = "sent"; fgRender(); return; }
    PWF.msg = acctErr(e); fgRender(); });
}
function fgClose(back){ clearInterval(fgTick); var m = PWF && PWF.mail; PWF = null; var el = $("fgPop"); if(el){ el.hidden = true; el.innerHTML = ""; }
  if(back && m){ var a = $("acMail"); if(a && !a.value.trim()) a.value = m; } }
document.addEventListener("keydown", function(ev){ var el = $("fgPop"); if(ev.key==="Escape" && el && !el.hidden && !(PWF && PWF.busy)){ ev.stopPropagation(); fgClose(); } }, true);
// lokale Kopie entfernen (Abmelden und Konto löschen)
/* Abmelden = Gerät freigeben (31.12.2026): Was vom Konto auf dem Gerät liegt, geht mit – Suchverlauf, Chat-Entwürfe, Reiseliste, Ordner, Highlights,
   Chat-Hintergründe, Fotos und (beim nächsten Start) der Zwischenspeicher der Datenbank. Geräte-Einstellungen (Hell/Dunkel, Einheiten …) bleiben.
   Noch nicht hochgeladene Fotos bleiben liegen, damit nichts verloren geht. */
var ACWEG = /^rp-(sr-hist|sr-loc|chdr|meta|likes|zsel|last|vlink|vlinf|obsseen)$|^rp-(fg|hl|chbg)-/;
function acctGeraetLeeren(){
  try { Object.keys(localStorage).forEach(function(k){ if(ACWEG.test(k)) localStorage.removeItem(k); }); } catch(e){}
  MYLK = null; SPOT = {};
  if(!phQueue().up.length) idbDo("readwrite", function(st){ return st.clear(); }).catch(function(){});
}
// vor dem Abmelden: Ist alles übertragen (höchstens 2,5 s warten), wird der Datenbank-Speicher beim nächsten Start geleert (acctStart)
function acctVorRaus(){
  if(!fbDb || typeof fbDb.waitForPendingWrites!=="function") return Promise.resolve();
  return Promise.race([fbDb.waitForPendingWrites().then(function(){ lsSet("rp-raus", "1"); }).catch(function(){}), new Promise(function(r){ setTimeout(r, 2500); })]);
}
function acctLocalClear(msg){ chVsLeeren(); acctGeraetLeeren();   // gemerkter Text für die Chat-Suche
 
  try { Object.keys(localStorage).forEach(function(k){ if(k===KEY || /^rp-(linked|pend)/.test(k)) localStorage.removeItem(k); }); } catch(e){}
  pend = {}; delPend = {}; S = fresh(); acctInitSigs(); pickDefaultDay(); renderAll(); acct.user = null; acct.msg = msg; renderGate();
}
/* ---------- Leiste oben & Profilseite ---------- */
var profOpen = false, profTab = "mine";
function setNavDot(on){ var a = $("menuBtn"); if(a) a.classList.toggle("dot", !!on); var b = $("tbProf"); if(b) b.classList.toggle("dot", !!on); }
function tbPillSync(){
  var bar = $("tabbar"), pill = $("tbPill"); if(!bar || !pill || bar.classList.contains("drag") || bar.classList.contains("swp")) return;
  var on = bar.querySelector(".tb.on"); if(!on || !on.offsetWidth){ pill.classList.remove("ready"); return; }
  pill.style.width = on.offsetWidth+"px"; pill.style.setProperty("--x", on.offsetLeft+"px");
  if(!pill.classList.contains("ready")) requestAnimationFrame(function(){ pill.classList.add("ready"); });
}
window.addEventListener("resize", function(){ tbPillSync(); });
try { new MutationObserver(function(){ setTimeout(tbPillSync, 30); }).observe(document.body, {attributes:true, attributeFilter:["class"]}); } catch(e){}
setTimeout(tbPillSync, 400); window.addEventListener("load", function(){ setTimeout(tbPillSync, 100); });
/* Leiste: mit dem Finger hin und her ziehen, beim Loslassen wechselt der Reiter */
(function(){
  var bar = $("tabbar"); if(!bar) return; var g = null, eat = 0;
  var tabs = function(){ return Array.prototype.filter.call(bar.querySelectorAll(".tb"), function(b){ return b.offsetWidth && getComputedStyle(b).visibility!=="hidden"; }); };
  var at = function(x){ var best = null, bd = 1e9; tabs().forEach(function(b){ var r = b.getBoundingClientRect(), d = Math.abs(r.left + r.width/2 - x); if(d < bd){ bd = d; best = b; } }); return best; };
  // Leiste kann per transform verkleinert sein (Telefon hoch, klein): Bildschirm-px in Leisten-px umrechnen
  var place = function(x){ var pill = $("tbPill"), br = bar.getBoundingClientRect(), bw = bar.offsetWidth || br.width, k = br.width / bw || 1, w = pill.offsetWidth || 44, L = Math.max(4, Math.min(bw - w - 4, (x - br.left) / k - w/2));
    pill.style.setProperty("--x", L+"px"); var h = at(x); tabs().forEach(function(b){ b.classList.toggle("hov", b===h); }); };
  bar.addEventListener("pointerdown", function(e){ if(e.button > 0) return; g = {x:e.clientX, id:e.pointerId, drag:false}; });
  bar.addEventListener("pointermove", function(e){ if(!g || e.pointerId!==g.id) return;
    if(!g.drag && Math.abs(e.clientX - g.x) > 8){ g.drag = true; bar.classList.add("drag"); try { bar.setPointerCapture(g.id); } catch(_){} if(navigator.vibrate) navigator.vibrate(5); }
    if(g.drag){ e.preventDefault(); place(e.clientX); } });
  var end = function(e, cancel){ if(!g || e.pointerId!==g.id) return; var G = g; g = null; if(!G.drag) return;
    bar.classList.remove("drag"); tabs().forEach(function(b){ b.classList.remove("hov"); }); eat = Date.now();
    var b = !cancel && at(e.clientX); if(b && !b.classList.contains("on")) b.click(); tbPillSync(); };
  bar.addEventListener("pointerup", function(e){ end(e, false); });
  bar.addEventListener("pointercancel", function(e){ end(e, true); });
  bar.addEventListener("click", function(e){ if(Date.now() - eat < 350 && e.isTrusted){ e.stopPropagation(); e.preventDefault(); } }, true);
})();
function navActive(){ if(typeof kvWart!=="undefined" && kvWart && !kvZu()) kvLoop(); var pm = profOpen, np = ntPage, lp = lsPage, dp = dcPage, gp = gsPage || chPage; $("tbChat").classList.toggle("on", chPage); $("tbSearch").classList.toggle("on", gsPage); $("tbMap").classList.toggle("on", !pm && !np && !lp && !dp && !gp); $("tbProf").classList.toggle("on", pm); $("bellBtn").classList.toggle("on", np); $("tbList").classList.toggle("on", lp); $("tbDisc").classList.toggle("on", dp);
  document.body.classList.toggle("profopen", pm || np || lp || dp || gp || PL.open);
  if(pm){ $("tbProf").setAttribute("aria-current", "page"); $("tbMap").removeAttribute("aria-current"); } else { $("tbMap").setAttribute("aria-current", "page"); $("tbProf").removeAttribute("aria-current"); }  tbPillSync(); swpSoon(); }
function avHTML(cls){ var ph = PROF && PROF.photo, nm = (PROF && PROF.name) || myMail() || "?";
  return ph ? "<img class=\""+cls+"\" src=\""+imgQ(ph)+"\" alt=\"\">" : "<span class=\""+cls+" init\">"+esc((nm[0]||"?").toUpperCase())+"</span>"; }
function navAv(){ var e = $("tbAv"); if(!e) return; e.innerHTML = acct.user ? avHTML("tbimg") : "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"9\"/><circle cx=\"12\" cy=\"10\" r=\"3\"/><path d=\"M6.2 18.4a7 7 0 0 1 11.6 0\"/></svg>"; }
// Erneutes Antippen eines Leisten-Knopfs: in der Seite bleiben, Seite und innere Listen (z. B. Entdecken) nach oben scrollen
function pageTop(id){ var v = $(id); if(!v) return; var l = [v].concat([].slice.call(v.querySelectorAll("*")));
  l.forEach(function(e){ if(e.scrollTop > 0 && e.scrollHeight > e.clientHeight){ try { e.scrollTo({top:0, behavior:"smooth"}); } catch(x){ e.scrollTop = 0; } } }); }
function openProfile(){ closeMenus(); closePl(); closeChPage(); closeGsPage(); closeNtPage(); closeLsPage(); closeDcPage(); profOpen = true; renderProfile(); $("profView").hidden = false; document.body.classList.add("profopen"); navActive(); }
function closeProfile(){ pfCardOff(); closePl(); rspClose(true); if(!profOpen) return; profOpen = false; wmStop(); zRenderPop(); $("profView").hidden = true; if(!ntPage) document.body.classList.remove("profopen"); navActive(); }
/* Titelbild einer Reise: gewähltes Foto, nur Buchstaben oder automatisch (neuestes Foto).
   Mitreisende speichern die Wahl in der Reise (für alle gleich), Beobachter nur auf ihrem Gerät. */
/* Titelbild-Farben in Pastell (Designsprache, Ferdinand 08.12.2026). Früher gespeicherte kräftige iOS-Farben werden nur in der Anzeige
   auf den Pastellton an derselben Stelle abgebildet (cvPastel) – die gespeicherten Daten bleiben unverändert. */
var CV_OLD = ["#0A84FF","#5E5CE6","#BF5AF2","#FF375F","#FF9F0A","#30B0C7","#34C759","#8E8E93"];
var CV_COLS = ["#8DA4D0","#9D9BCB","#AC98D0","#D69189","#D8A06C","#7FB0B4","#86B496","#A3A3A8"];
function cvPastel(c){ if(!c) return c; var i = CV_OLD.indexOf(String(c).toUpperCase()); return i > -1 ? CV_COLS[i] : /^(#[0-9a-f]{3,8}|var\(--[\w-]+\)|(rgb|hsl)a?\([\d\s.,%\/deg-]+\))$/i.test(c) ? c : ""; }
// Beobachter: eigene Wahl auf dem Gerät hat Vorrang, sonst gilt das Titelbild der Reisenden
function coverOwn(id){ if(!isViewerOf(id)) return null; try { return JSON.parse(lsGet("rp-cover-"+id)||"null"); } catch(e){ return null; } }
function coverSet(id){ var t = S.trips[id]; if(!t) return null; return coverOwn(id) || t.cover || null; }
function tripPhotos(id){ var t = S.trips[id], ps = (t && t.photos) || {}, out = []; Object.keys(ps).forEach(function(k){ (ps[k]||[]).forEach(function(x){ if(out.indexOf(x) < 0) out.push(x); }); }); return out; }
/* Titelbild-Quellen (Ferdinand 20.12.2026, Entwurf A „Eine Seite“): {mo} gezeichnetes Motiv (bilder/titel/<mo>.svg), {st} Foto aus der Mediathek
   (nur Titelbild, Storage trips/<id>/titel/<hash>), {img} Mediathek-Foto eines Beobachters (nur auf dem Gerät), {ph} Foto der Reise, {txt,col} Buchstaben.
   Ohne Wahl: neuestes Foto, ohne Foto das passende Motiv (tmoAuto, Ferdinand 21.12.2026). */
function coverSrc(id, c){ var all = tripPhotos(id); if(c && c.txt) return null; if(c && c.mo && TMO[c.mo]) return "mo:"+c.mo; if(c && spIs(c.st)) return c.st;
  if(c && typeof c.img==="string" && c.img.slice(0, 5)==="data:") return c.img; if(c && c.ph && all.indexOf(c.ph) > -1) return c.ph; if(all.length) return all[all.length-1]; var m = tmoAuto(id); return m ? "mo:"+m : null; }
function tripCover(id){ return coverSrc(id, coverSet(id)); }
function tripInitials(n){ var w = String(n||"?").trim().split(/[\s\-–]+/).filter(Boolean); return (w.length > 1 ? w[0][0]+w[1][0] : (w[0]||"?")[0]).toUpperCase(); }
function tripColor(id){ var c = coverSet(id); var fc = c && c.col ? cvPastel(c.col) : ""; if(fc) return fc; var h = 0; String(id).split("").forEach(function(ch){ h = (h*31 + ch.charCodeAt(0)) >>> 0; }); return CV_COLS[h % CV_COLS.length]; }
function coverSave(id, v){
  if(isViewerOf(id)){ if(v) lsSet("rp-cover-"+id, JSON.stringify(v)); else try { localStorage.removeItem("rp-cover-"+id); } catch(e){} }
  else { var t = S.trips[id]; if(!t) return; if(v) t.cover = v; else delete t.cover; save(); }
  fxXfade(function(){ if(profOpen) renderProfile();
    if(PL.open && /^set/.test(PL.v)) plRender(); }, 300);   // neues Titelbild blendet weich über (R4-7)
}
/* Gezeichnete Motive (Postkarte, Pastellflächen) – Dateien aus tools/titelmotive/erzeugen.mjs. Städte mit Suchwörtern (Reisename, Ziele). */
var TMO = {paris:{n:"Paris", w:["paris"]}, newyork:{n:"New York", w:["new york", "nyc", "manhattan", "brooklyn"]}, rom:{n:"Rom", w:["rom", "roma", "rome"]},
  london:{n:"London", w:["london"]}, barcelona:{n:"Barcelona", w:["barcelona"]}, lissabon:{n:"Lissabon", w:["lissabon", "lisboa", "lisbon"]},
  strand:{n:"Strand"}, stadt:{n:"Stadt"}, berge:{n:"Berge"}, roadtrip:{n:"Roadtrip"}, insel:{n:"Insel"}, winter:{n:"Winter"}};
var TMO_ALLG = ["strand", "stadt", "berge", "roadtrip", "insel", "winter"];
function tmoCities(){ return Object.keys(TMO).filter(function(k){ return TMO[k].w; }); }
function tmoFile(k){ return "bilder/titel/"+k+".svg"; }
// Landschafts-Motive nach Suchwörtern (gleiche Liste: Kern Titelmotive.landschaft), Reihenfolge = Vorrang
var TMO_LAND = [
  ["winter", ["ski", "skiurlaub", "skifahren", "skireise", "snowboard", "winterurlaub", "winterreise", "lappland"]],
  ["roadtrip", ["roadtrip", "road trip", "rundreise", "camper", "wohnmobil", "campervan", "vanlife", "route 66"]],
  ["insel", ["insel", "inseln", "mallorca", "menorca", "ibiza", "formentera", "kreta", "korfu", "rhodos", "kos", "santorini", "mykonos", "naxos", "sardinien", "sizilien", "korsika", "zypern", "malta", "madeira", "azoren", "kanaren", "teneriffa", "gran canaria", "lanzarote", "fuerteventura", "la palma", "bali", "lombok", "malediven", "mauritius", "seychellen", "hawaii", "maui", "karibik", "kuba", "jamaika", "sansibar", "sylt", "rügen", "usedom"]],
  ["strand", ["strand", "strandurlaub", "badeurlaub", "beach", "meer", "küste", "ostsee", "nordsee", "algarve", "riviera", "costa brava", "costa del sol", "adria", "amalfiküste", "rimini", "phuket"]],
  ["berge", ["berge", "gebirge", "alpen", "wandern", "wanderurlaub", "hüttentour", "dolomiten", "tirol", "südtirol", "allgäu", "zermatt", "garmisch", "zugspitze", "berchtesgaden", "schwarzwald", "harz", "pyrenäen", "himalaya", "patagonien"]]];
function tmoTxt(id){ var t = S.trips[id]; return " "+[t.name].concat((t.orte||[]).map(function(o){ return o && o.n; })).filter(Boolean).join(" ").toLowerCase().replace(/[^a-z0-9äöüß]+/g, " ")+" "; }
function tmoHit(txt, ws){ return ws.some(function(w){ return txt.indexOf(" "+w+" ") > -1; }); }
// passendes Stadt-Motiv zur Reise: Reisename und Ziele (orte) nach Suchwörtern durchsuchen
function tmoFor(id){ if(!S.trips[id]) return null; var txt = tmoTxt(id); return tmoCities().filter(function(k){ return tmoHit(txt, TMO[k].w); })[0] || null; }
// Motiv für Reisen ohne Foto und ohne eigene Wahl: Stadt, sonst Landschaft, sonst „Stadt“; Ziele (Wunschliste) behalten ihre Buchstaben
function tmoAuto(id){ var t = S.trips[id]; if(!t || t.ziel) return null; var c = tmoFor(id); if(c) return c; var txt = tmoTxt(id);
  return (TMO_LAND.filter(function(l){ return tmoHit(txt, l[1]); })[0] || ["stadt"])[0]; }
var CVP = null;
function openCoverPick(id){
  closeJpMore(); var t = S.trips[id]; if(!t) return; var c = coverSet(id);
  CVP = {id:id, v:"main", cur:c ? JSON.stringify(c) : "", sel:c ? JSON.parse(JSON.stringify(c)) : null, col:cvPastel(c && c.col) || tripColor(id), busy:false};
  if(CVP.sel && CVP.sel.txt) CVP.col = cvPastel(CVP.sel.col) || CVP.col;
  buPop("cvPop", cvClose); // Bereich von unten (08.12.2026)
  renderCoverPick();
}
function cvClose(){ var el = $("cvPop"); if(el) el.hidden = true; CVP = null; }
function cvSame(a, b){ return JSON.stringify(a || null)===JSON.stringify(b || null); }
// gewählt? je Art: auto (null), ph, mo, st/img (Mediathek), txt
function cvIs(k, v){ var s = CVP && CVP.sel; if(k==="auto") return !s; if(!s) return false; if(k==="lib") return !!(s.st || s.img); if(k==="txt") return !!s.txt; return s[k]===v; }
function cvTile(cls, act, attr, inner, on, lbl){ return "<button type=\"button\" class=\""+cls+(on ? " on" : "")+"\" data-act=\""+act+"\" "+attr+" aria-pressed=\""+!!on+"\""+(lbl ? " aria-label=\""+esc(lbl)+"\"" : "")+">"+inner+(on ? "<span class=\"cv-ck\">"+ic("ok")+"</span>" : "")+"</button>"; }
function cvMo(k, big){ return cvTile("cv-mo"+(big ? "" : " cv-mo-s"), "cvmo", "data-v=\""+k+"\"", "<img src=\""+tmoFile(k)+"\" alt=\"\" decoding=\"async\"><b>"+esc(TMO[k].n)+"</b>", cvIs("mo", k), TMO[k].n); }
function cvPh(x, cls){ return cvTile(cls, "cvph", "data-ph=\""+esc(x)+"\"", "<img data-cvth=\""+esc(x)+"\" alt=\"\">", cvIs("ph", x), "Foto der Reise"); }
function renderCoverPick(){
  var el = $("cvPop"); if(!el || !CVP) return; var id = CVP.id, t = S.trips[id]; if(!t){ cvClose(); return; }
  var sc = el.querySelector(".cv-card"), st = sc && !el.hidden && CVP.lv===CVP.v ? sc.scrollTop : 0; CVP.lv = CVP.v;
  var all = tripPhotos(id).slice().reverse(), sel = CVP.sel, src = coverSrc(id, sel), nm = t.name || "Reise", h = "";
  var back = CVP.v!=="main" ? "<button type=\"button\" class=\"cv-bk\" data-act=\"cvback\" aria-label=\"Zurück\">"+ic("back")+"</button>" : "";
  var title = CVP.v==="photos" ? "Fotos der Reise" : CVP.v==="letters" ? "Buchstaben" : "Titelbild";
  h += "<div class=\"pop-card cv-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Titelbild\"><div class=\"pop-head\">"+back+"<h4>"+title+"</h4><button type=\"button\" class=\"x\" data-act=\"cvclose\" aria-label=\"Schließen\">×</button></div><div class=\"cv-body\">";
  if(CVP.v==="photos"){
    h += "<div class=\"cv-grid\">"+all.map(function(x){ return cvPh(x, "cv-g"); }).join("")+"</div>";
  } else {
    // Vorschau wie die Reise-Kachel (zeigt die Wahl, bevor sie gespeichert ist)
    var when = t.start && t.end ? rangeLabel(t.start, t.end) : "", col = sel && sel.txt ? cvPastel(sel.col) || CVP.col : tripColor(id);
    h += "<div class=\"cv-hero"+(src ? "" : " lt")+"\" style=\"--cc:"+col+"\">"+(src ? "<img "+(src.slice(0, 3)==="mo:" ? "src=\""+tmoFile(src.slice(3))+"\"" : "data-ph=\""+esc(src)+"\"")+" alt=\"\">" : "<i>"+esc(tripInitials(nm))+"</i>")+
      "<div class=\"cv-tt\"><b>"+esc(nm)+"</b>"+(when ? "<small>"+esc(when)+"</small>" : "")+"</div></div>";
  }
  if(CVP.v==="letters"){
    h += "<div class=\"cv-cols\" role=\"radiogroup\" aria-label=\"Farbe\">"+CV_COLS.map(function(k){ return "<button type=\"button\" role=\"radio\" data-act=\"cvcol\" data-v=\""+k+"\" aria-checked=\""+(k===CVP.col)+"\" style=\"background:"+k+"\" aria-label=\"Farbe\"></button>"; }).join("")+"</div>"+
      "<p class=\"cv-note\">Die Anfangsbuchstaben der Reise auf einer Pastellfarbe.</p>";
  } else if(CVP.v==="main"){
    var vw = isViewerOf(id);
    h += "<div class=\"cv-isl\"><label class=\"cv-row cv-lib\"><span class=\"cv-ri\">"+ic("bild")+"</span><span class=\"cv-rt\"><b>Aus Mediathek wählen</b><small>"+(cvIs("lib") ? "Eigenes Foto gewählt" : vw ? "Eigenes Foto, nur auf diesem Gerät" : "Eigenes Foto vom iPhone")+"</small></span>"+
      (cvIs("lib") ? "<span class=\"cv-o on\">"+ic("ok")+"</span>" : "<span class=\"cv-ch\">"+ic("chev")+"</span>")+"<input type=\"file\" accept=\"image/*\" id=\"cvFile\" hidden></label></div>";
    if(all.length) h += "<div class=\"cv-sec\"><span>Fotos der Reise</span>"+(all.length > 4 ? "<button type=\"button\" data-act=\"cvall\">Alle "+all.length+ic("chev")+"</button>" : "")+"</div>"+
      "<div class=\"cv-hr\">"+all.slice(0, 12).map(function(x){ return cvPh(x, "cv-p"); }).join("")+"</div>";
    var m = tmoFor(id), mo = (m ? [m] : []).concat(TMO_ALLG);
    h += "<div class=\"cv-sec\"><span>Motive</span>"+(m ? "<em>"+esc(TMO[m].n)+" passt zum Reiseziel</em>" : "")+"</div><div class=\"cv-g2\">"+mo.map(function(k){ return cvMo(k, true); }).join("")+"</div>"+
      "<div class=\"cv-sec\"><span>Weitere Reiseziele</span></div><div class=\"cv-hr\">"+tmoCities().filter(function(k){ return k!==m; }).map(function(k){ return cvMo(k, false); }).join("")+"</div>";
    h += "<div class=\"cv-sec\"><span>Ohne Bild</span></div><div class=\"cv-isl\">"+
      "<button type=\"button\" class=\"cv-row\" data-act=\"cvauto\" aria-pressed=\""+cvIs("auto")+"\"><span class=\"cv-ri\">"+ic("sync")+"</span><span class=\"cv-rt\"><b>Automatisch</b><small>"+(t.ziel ? "Immer das neueste Foto" : "Neuestes Foto, sonst passendes Motiv")+"</small></span><span class=\"cv-o"+(cvIs("auto") ? " on" : "")+"\">"+(cvIs("auto") ? ic("ok") : "")+"</span></button>"+
      "<button type=\"button\" class=\"cv-row\" data-act=\"cvletters\"><span class=\"cv-ri cv-bu\" style=\"--cc:"+CVP.col+"\">"+esc(tripInitials(nm))+"</span><span class=\"cv-rt\"><b>Buchstaben</b><small>"+esc(tripInitials(nm))+" auf einer Pastellfarbe</small></span>"+
        (cvIs("txt") ? "<span class=\"cv-o on\">"+ic("ok")+"</span>" : "<span class=\"cv-ch\">"+ic("chev")+"</span>")+"</button></div>";
  }
  var same = cvSame(sel, CVP.cur ? JSON.parse(CVP.cur) : null);
  h += "</div><div class=\"cv-foot\"><button type=\"button\" class=\"cv-go\" data-act=\"cvok\""+(same || CVP.busy ? " disabled" : "")+">"+(CVP.busy ? "Wird hochgeladen …" : CVP.v==="photos" && !same ? "Übernehmen" : same ? "Ist eingestellt" : "Übernehmen")+"</button></div></div>";
  buShow(el, h); sc = el.querySelector(".cv-card"); if(sc) sc.scrollTop = st; cvThumbs(el); fillPhotos(el);
}
// Wahl übernehmen: Mediathek-Foto zuerst hochladen (nur Titelbild, kein Foto der Reise – Ferdinand 20.12.2026)
function cvSave(){
  if(!CVP || CVP.busy) return; var id = CVP.id, sel = CVP.sel;
  var done = function(v){ cvClose(); coverSave(id, v); toast(v ? "Titelbild gespeichert" : "Titelbild: automatisch", false); };
  if(!sel || !sel.img || isViewerOf(id)) return done(sel);
  if(!spOn() || !acct.user){ toast("Das Foto kann gerade nicht hochgeladen werden – bitte mit Internet und angemeldet erneut versuchen.", false); return; }
  CVP.busy = true; renderCoverPick(); var b = d2blob(sel.img), data = sel.img;
  spHash(b).then(function(hx){ var p = "trips/"+id+"/titel/"+hx; return spPut(p, b, {contentType:"image/jpeg", customMetadata:{by:acct.user.uid}}).then(function(){ SPU[p] = SPU[p] || URL.createObjectURL(b); PHC["st:"+p] = data; return "st:"+p; }); })
    .then(function(ref){ if(CVP && CVP.id===id) done({st:ref}); else coverSave(id, {st:ref}); },
      function(e){ if(CVP && CVP.id===id){ CVP.busy = false; renderCoverPick(); } toast("Hochladen fehlgeschlagen: "+(e && (e.code || e.message) || e), false); });
}
// Foto aus der Mediathek (Auswahl von iOS): verkleinern, als Vorschau zeigen; gespeichert wird erst mit „Übernehmen“
function cvFile(f){ if(!f || !CVP) return; var id = CVP.id;
  shrink(f).then(function(d){ if(!CVP || CVP.id!==id) return; CVP.sel = {img:d}; renderCoverPick(); }, function(e){ toast(e && e.message || "Bild konnte nicht gelesen werden", false); }); }
/* Vorschaubilder für die Titelbild-Auswahl: 200 px, höchstens zwei gleichzeitig, nur was sichtbar ist.
   Originalfotos, die nur dafür geladen wurden, werden gleich wieder aus dem Speicher genommen (sonst Absturz bei vielen Fotos). */
var CVTH = {}, cvQ = [], cvRun = 0, cvIO = null;
function cvThumb(ph){
  return new Promise(function(res){
    if(CVTH[ph]) return res(CVTH[ph]);
    var had = !!PHC[ph];
    (PHC[ph] ? Promise.resolve(PHC[ph]) : phGet(ph)).then(function(d){
      if(!d) return res(null);
      var im = new Image(); im.onerror = function(){ res(null); };
      im.onload = function(){ var z = 200, w = im.naturalWidth, h = im.naturalHeight, k = z/Math.min(w, h), c = document.createElement("canvas"); c.width = z; c.height = z;
        c.getContext("2d").drawImage(im, (z - w*k)/2, (z - h*k)/2, w*k, h*k); CVTH[ph] = c.toDataURL("image/jpeg", .8); c.width = c.height = 0; im.src = "";
        if(!had && ph!==(CVP && coverSet(CVP.id) || {}).ph) phWeg(ph);
        res(CVTH[ph]); };
      im.src = d;
    }, function(){ res(null); });
  });
}
function cvPump(){
  while(cvRun < 2 && cvQ.length){
    var img = cvQ.shift(); if(!img.isConnected || img.getAttribute("src")) continue;
    cvRun++;
    cvThumb(img.getAttribute("data-cvth")).then(function(img){ return function(u){ cvRun--; if(u && img.isConnected) img.src = u; else if(img.isConnected) img.classList.add("missing"); cvPump(); }; }(img));
  }
}
function cvThumbs(root){
  if(cvIO) cvIO.disconnect(); cvQ = [];
  var imgs = root.querySelectorAll("img[data-cvth]"), grid = root.querySelector(".cv-card") || root.querySelector(".cv-grid");
  imgs.forEach(function(im){ var u = CVTH[im.getAttribute("data-cvth")]; if(u) im.src = u; });
  if(!("IntersectionObserver" in window) || !grid){ imgs.forEach(function(im){ if(!im.getAttribute("src")) cvQ.push(im); }); cvPump(); return; }
  cvIO = new IntersectionObserver(function(es){ es.forEach(function(e){ if(e.isIntersecting && !e.target.getAttribute("src")){ cvQ.push(e.target); cvIO.unobserve(e.target); } }); cvPump(); }, {root:grid, rootMargin:"120px 0px"});
  imgs.forEach(function(im){ if(!im.getAttribute("src")) cvIO.observe(im); });
}
/* ---------- Weltkarte im Profil: besuchte Orte (abgehakt), Reiseorte, gemerkte Ziele; Länder über Photon (zwischengespeichert) ---------- */
var PFMAP = null, PFMAPEL = null, WMCC = null, WMQ = {};
function wmData(){
  var tk = todayKeySafe(), vis = [], cities = {}, trips = 0, plan = [], zs = [];
  Object.keys(S.trips).forEach(function(tid){
    var t = S.trips[tid]; if(!t || isViewerOf(tid) || t.arch || (t.starter && t.seed)) return; // gelöschte Reisen (unter „Gelöschte Reisen“) und Beispielreise nicht zeigen, auch nicht zählen
    if(t.ziel){ (t.orte||[]).filter(hasLoc).forEach(function(o){ zs.push({la:+o.la, lo:+o.lo, n:t.name, tid:tid}); }); return; }
    var past = t.nach || (t.start && (!tk || t.start <= tk)); // nachgetragene Reisen (09i) zählen als besucht
    Object.keys(t.places||{}).forEach(function(pid){ var p = t.places[pid]; if(!p || !(t.done||{})[pid]) return; var q = p.of ? t.places[p.of] || p : p; if(hasLoc(q) && q.k!=="photo") vis.push({la:+q.la, lo:+q.lo, n:q.n, tid:tid}); });
    var os = (t.orte||[]).filter(hasLoc).concat((t.hotels||[]).filter(hasLoc).slice(0, 1));
    if(past){ trips++; (t.orte||[]).filter(hasLoc).forEach(function(o){ cities[norm(o.n||t.name)] = {la:+o.la, lo:+o.lo, n:o.n||t.name, tid:tid}; }); if(!(t.orte||[]).some(hasLoc) && os[0]) cities[norm(t.name)] = {la:+os[0].la, lo:+os[0].lo, n:t.name, tid:tid}; }
    else os.slice(0, 1).forEach(function(o){ plan.push({la:+o.la, lo:+o.lo, n:t.name, tid:tid}); });
  });
  var fl = []; Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || isViewerOf(tid) || t.arch || (t.starter && t.seed)) return; (t.flights||[]).forEach(function(f){ fl.push({f:f, tid:tid}); }); });
  return {vis:vis, cities:Object.keys(cities).map(function(k){ return cities[k]; }), trips:trips, plan:plan, zs:zs, fl:fl};
}
/* Reise-Zahlen (Rückblick, Profil): nur aus vorhandenen Daten, nichts gespeichert. km = Luftlinie zwischen besuchten Stopps je Tag (geschätzt), Flüge als Großkreis */
function tripStats(t){
  var o = {days:0, places:0, photos:0, km:0, flights:0, flKm:0, favs:0, cities:0}; if(!t) return o;
  var a = parseD(t.start), b = parseD(t.end); if(a && b) o.days = Math.max(0, Math.round((b - a)/864e5) + 1);
  var pl = t.places||{}, dn = t.done||{}, rt = rateMap(t), seen = {}, ph = {};
  var root = function(id){ var p = pl[id]; return p && p.of && pl[p.of] ? p.of : id; };
  Object.keys(pl).forEach(function(id){ var p = pl[id]; if(!p || !dn[id] || p.k==="photo") return; var r = root(id); if(!seen[r] && hasLoc(pl[r] || p)){ seen[r] = 1; o.places++; } });
  Object.keys(t.photos||{}).forEach(function(id){ (t.photos[id]||[]).forEach(function(x){ ph[x] = 1; }); }); o.photos = Object.keys(ph).length;
  Object.keys(rt).forEach(function(id){ if((rt[id]===1 || rt[id]===2) && pl[id] && !pl[id].of) o.favs++; });
  var m = 0; Object.keys(t.order||{}).forEach(function(k){ var pts = (t.order[k]||[]).filter(function(id){ return pl[id] && dn[id] && hasLoc(pl[id]); }).map(function(id){ return pl[id]; });
    for(var i=0;i<pts.length-1;i++) m += dist({la:+pts[i].la, lo:+pts[i].lo}, {la:+pts[i+1].la, lo:+pts[i+1].lo}); });
  o.km = Math.round(m/1000);
  (t.flights||[]).forEach(function(f){ if(!f || !f.a || !f.b) return; o.flights++; if(hasLoc(f.a) && hasLoc(f.b)) o.flKm += Math.round(dist({la:+f.a.la, lo:+f.a.lo}, {la:+f.b.la, lo:+f.b.lo})/1000); });
  var cs = {}; (t.orte||[]).forEach(function(x){ if(x && (x.n || hasLoc(x))) cs[norm(x.n || "")] = 1; }); o.cities = Object.keys(cs).length;
  return o;
}
/* Summe über alle eigenen, begonnenen Reisen (wie die Weltkarte: ohne Beobachtete, Gelöschte, Ziele, Beispielreise) */
function allStats(){
  var tk = todayKeySafe(), o = {trips:0, days:0, km:0, flights:0, flKm:0, photos:0};
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || isViewerOf(tid) || t.arch || (t.starter && t.seed) || (!t.start && !t.nach) || (tk && t.start > tk)) return;
    var x = tripStats(t), d = x.days;
    if(tk && t.end && t.end > tk){ var a = parseD(t.start), b = parseD(tk); if(a && b) d = Math.max(0, Math.round((b - a)/864e5) + 1); } // laufende Reise: nur bisherige Tage
    o.trips++; o.days += d; o.km += x.km + x.flKm; o.flights += x.flights; o.flKm += x.flKm; o.photos += x.photos; });
  return o;
}
function fmtN(n){ return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, "."); }
function wmCC(){ if(!WMCC){ try { WMCC = JSON.parse(lsGet("rp-cc") || "{}") || {}; } catch(e){ WMCC = {}; } } return WMCC; }
function wmCKey(p){ return (+p.la).toFixed(1)+","+(+p.lo).toFixed(1); }
function wmCountry(p){
  var C = wmCC(), k = wmCKey(p); if(C[k]) return C[k];
  var pc = typeof wmPip==="function" ? wmPip(p) : ""; if(pc) return {c:wmCName(pc), cc:pc};   // lokal aus laender.json (09j), ohne Netz
  if(!WMLAND && typeof wmLandLoad==="function") wmLandLoad().then(function(){ if(profOpen){ clearTimeout(wmCountry.t); wmCountry.t = setTimeout(function(){ if(profOpen && !WMFULL) wmSoft(); }, 250); } }).catch(function(){});
  if(WMQ[k] || !navigator.onLine) return null; WMQ[k] = 1;
  fetch("https://photon.komoot.io/reverse?lat="+p.la+"&lon="+p.lo+"&lang=de&limit=1").then(function(r){ return r.json(); }).then(function(j){
    var pr = (j && j.features && j.features[0] || {}).properties || {}; if(!pr.country) return;
    C[k] = {c:pr.country, cc:String(pr.countrycode||"").toUpperCase().slice(0, 2)}; lsSet("rp-cc", JSON.stringify(C)); if(profOpen){ clearTimeout(wmCountry.t); wmCountry.t = setTimeout(function(){ if(profOpen && !WMFULL) wmSoft(); }, 250); }
  }).catch(function(){});
  return null;
}
function wmFlag(cc){ return /^[A-Z]{2}$/.test(cc||"") ? String.fromCodePoint(0x1F1E6 + cc.charCodeAt(0) - 65, 0x1F1E6 + cc.charCodeAt(1) - 65) : "🌍"; }
function wmHTML(){
  var D = wmData(), co = {};
  D.cities.forEach(function(c){ var x = wmCountry(c); if(x){ if(!co[x.c]) co[x.c] = {cc:x.cc, n:[]}; co[x.c].n.push(c.n); } });
  var cn = Object.keys(co).sort(function(a, b){ return co[b].n.length - co[a].n.length || a.localeCompare(b); });
  var FS = WMFULL ? "<path d=\"M8 3.5v4.5H3.5M12 3.5v4.5h4.5M8 16.5V12H3.5M12 16.5V12h4.5\"/>" : "<path d=\"M3.5 8V3.5H8M16.5 8V3.5H12M3.5 12v4.5H8M16.5 12v4.5H12\"/>";
  var h = "<div class=\"wm\"><div class=\"wm-box"+(WMFULL ? " full" : "")+"\"><div class=\"wm-map\" id=\"pfMap\" role=\"img\" aria-label=\"Weltkarte deiner Reisen\"></div>"+
    "<div class=\"wm-stats\"><div><b data-roll=\"wm:co\">"+(cn.length || "–")+"</b><span>"+(cn.length===1 ? "Land" : "Länder")+"</span></div><div><b data-roll=\"wm:ci\">"+D.cities.length+"</b><span>"+(D.cities.length===1 ? "Stadt" : "Städte")+"</span></div><div><b data-roll=\"wm:or\">"+D.vis.length+"</b><span>Orte</span></div></div>"+
    "<button type=\"button\" class=\"wm-fs\" data-act=\"wmfull\" aria-pressed=\""+WMFULL+"\" aria-label=\""+(WMFULL ? "Vollbild verlassen" : "Karte im Vollbild")+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+FS+"</svg></button>"+
    "<button type=\"button\" class=\"wm-add\" data-act=\"wmadd\" aria-haspopup=\"menu\" aria-expanded=\"false\" aria-label=\"Reise hinzufügen\">"+ic("plus")+"</button>"+
    "<div class=\"wm-addm\" role=\"menu\"><button type=\"button\" role=\"menuitem\" data-act=\"pfnew\">"+ic("plus")+"<span>Neue Reise</span></button><button type=\"button\" role=\"menuitem\" data-act=\"rnopen\" data-v=\"welt\">"+ic("again")+"<span>Vergangene Reise</span></button></div>"+
    "<div class=\"wm-leg\"><span><i class=\"wm-d v\"></i>bereist</span><span><i class=\"wm-d p wm-dp\"></i>geplant</span></div></div>";
  var AS = allStats(); if(AS.trips) h += "<div class=\"wm-nums\"><div><b>"+fmtN(AS.days)+"</b><span>"+(AS.days===1 ? "Tag" : "Tage")+" unterwegs</span></div><div><b>"+(AS.km ? "≈ "+kmN(AS.km) : "–")+"</b><span>"+uLbl()+"</span></div><div><b>"+AS.flights+"</b><span>"+(AS.flights===1 ? "Flug" : "Flüge")+"</span></div></div>";
  var YR = yrYear(); if(YR) h += "<button type=\"button\" class=\"wm-yr\" data-act=\"yrstory\" data-v=\""+YR+"\"><svg viewBox=\"0 0 12 12\" width=\"11\" height=\"11\" aria-hidden=\"true\"><path d=\"M2.5 1.2l8 4.8-8 4.8z\" fill=\"currentColor\"/></svg><span><b>Dein Reisejahr "+YR+"</b><small>Alle Reisen des Jahres als Story</small></span></button>";
  if(cn.length) h += "<div class=\"ag-grp ls-list wm-co\">"+cn.map(function(c){ return "<div class=\"ls-row\"><span class=\"ls-th wm-fl\">"+wmFlag(co[c].cc)+"</span><span class=\"ls-t\"><b>"+esc(c)+"</b><small>"+esc(co[c].n.join(", "))+"</small></span></div>"; }).join("")+"</div>";
  else if(!D.cities.length) h += "<p class=\"note pf-empty\">Noch keine Reise begonnen. Besuchte Orte erscheinen hier auf der Karte.</p>";
  return h+"</div>";
}
function wmGeo(list){ return {type:"FeatureCollection", features:list.map(function(p){ return {type:"Feature", properties:{n:p.n||"", tid:p.tid||""}, geometry:{type:"Point", coordinates:[p.lo, p.la]}}; })}; }
var WMFULL = false;
function wmFull(on){ WMFULL = on; var b = document.querySelector("#profView .wm-box"); if(!b) return;
  // #profView ist mattes Glas (backdrop-filter) und damit Bezug für position:fixed → im Vollbild nach oben, danach zurück an die alte Stelle
  var pv = $("profView"); if(pv){ if(on){ wmFull.sc = pv.scrollTop; pv.scrollTop = 0; } else setTimeout(function(){ pv.scrollTop = wmFull.sc || 0; }, 0); }
  b.classList.toggle("full", on); document.body.classList.toggle("wmfull", on);
  var fb = b.querySelector(".wm-fs"); if(fb){ fb.setAttribute("aria-pressed", on); fb.setAttribute("aria-label", on ? "Vollbild verlassen" : "Karte im Vollbild");
    fb.querySelector("svg").innerHTML = on ? "<path d=\"M8 3.5v4.5H3.5M12 3.5v4.5h4.5M8 16.5V12H3.5M12 16.5V12h4.5\"/>" : "<path d=\"M3.5 8V3.5H8M16.5 8V3.5H12M3.5 12v4.5H8M16.5 12v4.5H12\"/>"; }
  if(PFMAP) setTimeout(function(){ try { PFMAP.resize(); if(GLOBE){ var z = wmGlobeZ(PFMAP.getContainer()); PFMAP.setMinZoom(z); if(!on && PFMAP.getZoom() < z + .01) PFMAP.easeTo({zoom:z, duration:0}); } } catch(e){} }, 30); }
function wmStop(){ WMSEL = ""; if(WMFULL){ WMFULL = false; document.body.classList.remove("wmfull"); } if(PFMAP){ try { PFMAP.remove(); } catch(e){} } PFMAP = null; PFMAPEL = null; }
function wmMount(){
  var el = $("pfMap"); if(!el || !window.maplibregl) return;
  if(PFMAP && PFMAPEL){ el.replaceWith(PFMAPEL); try { PFMAP.resize(); } catch(e){} wmFill(); if(WMSEL) wmSel(S.trips[WMSEL] ? WMSEL : ""); return; } // Karte beim Neuzeichnen des Profils behalten (gewählte Reise bleibt gewählt)
  // Globus wie die Hauptkarte (Entwurf A Fotokreise, 09j-weltkarte.js); ganze Kugel im Rahmen, Mitte über den Reisen
  var L = wmTrips(), z0 = wmGlobeZ(el), c0 = wmCenter(L); WMSEL = "";
  try {
    PFMAP = new maplibregl.Map({container:el, style:STYLE_URL, center:c0, zoom:GLOBE ? z0 : Math.max(0, z0 - .6), minZoom:GLOBE ? z0 : 0, attributionControl:false, dragRotate:false, touchPitch:false, pitchWithRotate:false, maxPitch:0, renderWorldCopies:!GLOBE, fadeDuration:0, maxTileCacheSize:40, pixelRatio:Math.min(2, window.devicePixelRatio || 1)});
  } catch(e){ PFMAP = null; return; }
  PFMAPEL = el; var m = PFMAP; mapDarkOn(m);
  m.on("styleimagemissing", function(e){ wmMissing(m, e.id); });
  m.on("style.load", function(){ if(GLOBE){ try { m.setProjection({type:"globe"}); } catch(e){} try { m.setSky({"atmosphere-blend":isDark() ? .6 : 0}); } catch(e){} } });
  m.on("load", function(){ try { m.resize(); } catch(e){} wmFill(); });
  m.on("click", function(e){ wmTap(e.point); });
  WMLY.forEach(function(l){ m.on("mouseenter", l, function(){ m.getCanvas().style.cursor = "pointer"; }); m.on("mouseleave", l, function(){ m.getCanvas().style.cursor = ""; }); });
  if(!WMLAND) wmLandLoad().then(function(){ if(PFMAP===m) wmFill(); clearTimeout(wmCountry.t); wmCountry.t = setTimeout(function(){ if(profOpen && profTab==="welt" && !WMFULL) wmSoft(); }, 250); }).catch(function(){});
  setTimeout(function(){ if(PFMAP===m) try { m.resize(); } catch(e){} }, 60);
}
function wmFill(){
  var m = PFMAP; if(!m || !m.isStyleLoaded || !m.isStyleLoaded()) return; var D = wmData();
  if(!m.getSource("fl")) flAddLayers(m); var fsrc = m.getSource("fl"); if(fsrc) fsrc.setData(flGeo(D.fl, function(){ return true; }));
  wmLayers(m, D);
}
/* Punkt der Weltkarte antippen: kleines Pop-up am Punkt mit den Reisen dort; „Reise öffnen“ → Planungskarte, dorthin gezoomt */
var WMLY = ["wmc", "wmv", "wmz"];
function wmTap(pt){
  var m = PFMAP; if(!m) return; var fs = [];
  var hc = []; try { hc = m.queryRenderedFeatures([[pt.x - 6, pt.y - 6], [pt.x + 6, pt.y + 6]], {layers:["wmc"].filter(function(l){ return m.getLayer(l); })}); } catch(e){ hc = []; }
  if(hc.length){ var f0 = hc[0], pr = f0.properties || {};
    if(pr.cluster || pr.point_count){ var src = m.getSource("wmt"), cc = f0.geometry.coordinates; wmSel("");
      var go = function(z){ m.easeTo({center:cc, zoom:Math.min((z || m.getZoom() + 2) + .3, 14), duration:reduceMotion ? 0 : 650}); };
      try { var r = src.getClusterExpansionZoom(pr.cluster_id); if(r && r.then) r.then(go).catch(function(){ go(); }); else if(typeof r==="number") go(r); else src.getClusterExpansionZoom(pr.cluster_id, function(e, z){ go(e ? 0 : z); }); } catch(e){ go(); }
      return; }
    if(pr.tid){ closeJpMore(); wmSel(WMSEL===pr.tid ? "" : pr.tid); return; } }
  try { var hv = m.queryRenderedFeatures([[pt.x - 8, pt.y - 8], [pt.x + 8, pt.y + 8]], {layers:["wmv"].filter(function(l){ return m.getLayer(l); })}); if(hv.length && hv[0].properties.tid){ closeJpMore(); wmSel(hv[0].properties.tid); return; } } catch(e){}
  if(WMSEL){ wmSel(""); return; }
  var fpr = flAt(m, pt.x, pt.y), fx = fpr && S.trips[fpr.tid], ff = fx && (fx.flights||[]).filter(function(q){ return q.id===fpr.id; })[0];
  if(ff && !m.queryRenderedFeatures([[pt.x - 10, pt.y - 10], [pt.x + 10, pt.y + 10]], {layers:WMLY.filter(function(l){ return m.getLayer(l); })}).length){ flPop(ff, fpr.tid, pt.x, pt.y, m.getContainer()); return; }
  try { fs = m.queryRenderedFeatures([[pt.x - 14, pt.y - 14], [pt.x + 14, pt.y + 14]], {layers:WMLY.filter(function(l){ return m.getLayer(l); })}); } catch(e){ fs = []; }
  var seen = {}, rows = [], dd = function(f){ var q = m.project(f.geometry.coordinates); return Math.hypot(q.x - pt.x, q.y - pt.y); };
  fs.sort(function(a, b){ return dd(a) - dd(b); }); // je Reise der Punkt, der dem Finger am nächsten ist
  fs.forEach(function(f){ var tid = f.properties && f.properties.tid, t = tid && S.trips[tid]; if(!t || seen[tid]) return; seen[tid] = 1;
    var c = f.geometry.coordinates; rows.push({tid:tid, t:t, lo:c[0], la:c[1], ly:f.layer.id}); });
  if(!rows.length){ closeJpMore(); return; }
  rows = rows.filter(function(x){ return x.ly==="wmz"; }); if(!rows.length) return;   // Reisen öffnen die Glas-Karte (oben), hier nur gemerkte Ziele
  rows = rows.slice(0, 5);
  var r = m.getContainer().getBoundingClientRect(), a = $("wmAnc");
  if(!a){ a = document.createElement("i"); a.id = "wmAnc"; a.setAttribute("aria-hidden", "true"); a.style.cssText = "position:fixed;width:2px;height:2px;pointer-events:none;"; document.body.appendChild(a); }
  a.style.left = Math.round(r.left + pt.x - 1)+"px"; a.style.top = Math.round(r.top + pt.y - 1)+"px";
  var h = rows.map(function(x){ return wmCard(x); }).join("<i class=\"wmc-sep\" role=\"separator\"></i>");
  jpPopover("", a, h, "wmpt"); var mm = $("jpMenu"); if(mm) fillPhotos(mm);
}
/* Karte einer Reise im Pop-up: Kopf (Bild, Name, Status · Datum) nur zur Info; darunter eine gleichmäßige Reihe Aktionen (Symbol + kurzes Wort), „Öffnen“ zuerst und hervorgehoben – jede Aktion genau einmal */
function wmCard(x){
  var t = x.t, tid = x.tid, zz = !!t.ziel, cov = zz ? null : tripCover(tid), nm = t.name || (zz ? "Ziel" : "Reise");
  var sub = zz ? "Ziel · "+zOpenPl(tid).length+" gemerkt" : [TSTAT[tripStatus(t)], t.opt ? "ohne Termin" : t.start && t.end ? shortD(t.start)+"–"+shortD(t.end) : ""].filter(Boolean).join(" · ");
  var go = " data-trip=\""+esc(tid)+"\" data-la=\""+x.la+"\" data-lo=\""+x.lo+"\" data-z=\""+(x.ly==="wmv" ? 15 : 12)+"\"";
  var th = "<span class=\"wmc-th"+(zz ? " zic" : "")+"\" style=\"--cc:"+tripColor(tid)+"\">"+(zz ? ZBM : cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(nm))+"</i>")+"</span>";
  var b = function(act, icn, lbl, aria, more){ return "<button type=\"button\" data-act=\""+act+"\""+(more || " data-trip=\""+esc(tid)+"\"")+" aria-label=\""+aria+"\">"+ic(icn)+"<span>"+lbl+"</span></button>"; };
  var acts = [b("wmopen", "map", "Öffnen", (zz ? "Ziel" : "Reise")+" auf der Karte öffnen", go)];
  if(wmSharePl(tid).length) acts.push(b("wmshare", "share", "Teilen", "Orte als Link teilen"));
  if(!zz) acts.push(b("wmmates", "friends", "Personen", "Mitreisende &amp; Beobachter"), b("wmjour", "note", "Tagebuch", "Tagebuch &amp; Fotos"));
  return "<div class=\"wmc\"><div class=\"wmc-h\">"+th+"<span class=\"wmc-t\"><b>"+esc(nm)+"</b><small>"+esc(sub)+"</small></span></div>"+
    "<div class=\"wmc-a n"+acts.length+"\" role=\"group\" aria-label=\"Aktionen\">"+acts.join("")+"</div></div>";
}
// Orte der Reise (eingeplant oder besucht; beim Ziel alle) als Link teilen – private Orte nie
function wmShare(tid){ var t = S.trips[tid]; if(!t) return; closeJpMore(); lkShare(t.name || "Reise", wmSharePl(tid)); }
function wmSharePl(tid){
  var t = S.trips[tid]; if(!t) return [];
  var pl = t.places || {}, pv = t.privP || {}, inT = {};
  Object.keys(t.order||{}).forEach(function(k){ (t.order[k]||[]).forEach(function(id){ inT[id] = 1; }); }); Object.keys(t.done||{}).forEach(function(id){ inT[id] = 1; });
  var root = function(id){ var p = pl[id]; return p && p.of && pl[p.of] ? p.of : id; }, seen = {}, ps = [];
  Object.keys(pl).forEach(function(id){ if(!t.ziel && !inT[id]) return; var r = root(id), p = pl[r]; if(!p || seen[r] || p.k==="photo" || pv[r] || pv[id]) return; seen[r] = 1; if(hasLoc(p)) ps.push(p); });
  return ps;
}
function wmJour(tid){
  var t = S.trips[tid]; if(!t) return; wmOpen(tid);
  allD = tid; tab = "day"; sel = null; legSel = -1; renderAll(); fitAll();
  if(!desktop.matches && sheetState==="min") setSheet("mid");
}
function wmOpen(tid, la, lo, z){
  var t = S.trips[tid]; if(!t) return; closeJpMore(); closeProfile(); closeSettings();
  if(t.ziel){ zsSet(tid); closeMenus(); renderAll(); }
  else { zsSet(""); if(tid!==S.cur){ grpSel = ""; S.cur = tid; save(); activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); } closeMenus(); sel = null; tdraft = null; renderAll(); }
  if(map && isFinite(la) && isFinite(lo)){ var ins = insets(); // Punkt in die Mitte der freien Kartenfläche (nicht unter Blatt/Kopf)
    try { map.stop(); map.flyTo({center:[lo, la], zoom:z || 12, offset:[Math.round((ins.left - ins.right)/2), Math.round((ins.top - ins.bottom)/2)], duration:reduceMotion ? 0 : 900, essential:true}); } catch(e){ try { map.jumpTo({center:[lo, la], zoom:z || 12}); } catch(x){} } }
}
// Profil: nach Reise-Status filtern (Mehrfachauswahl, leer = alle)
var pfStat = {}, PFSTCNT = {}, PFSTK = ["now","plan","opt","done"];
function pfStatSel(){ return PFSTK.filter(function(k){ return pfStat[k]; }); }
function pfStatLbl(sel){ return !sel.length ? "Status: Alle" : sel.length===1 ? TSTAT[sel[0]] : sel.length+" Status"; }
function pfStatMenu(){ var sel = pfStatSel();
  return "<div class=\"vp-h\">Status</div><button type=\"button\" class=\"fg-keep\" role=\"menuitemcheckbox\" data-act=\"pfstat\" data-v=\"\" aria-checked=\""+!sel.length+"\"><span class=\"cm-t\"><b>Alle</b></span>"+(!sel.length ? "<b class=\"ck\">✓</b>" : "")+"</button>"+
    PFSTK.map(function(k){ var on = !!pfStat[k]; return "<button type=\"button\" class=\"fg-keep\" role=\"menuitemcheckbox\" data-act=\"pfstat\" data-v=\""+k+"\" aria-checked=\""+on+"\"><span class=\"ai\"><i class=\"pf-dot pfs-"+k+"\"></i></span><span class=\"cm-t\"><b>"+TSTAT[k]+"</b></span><small class=\"ls-n\">"+(PFSTCNT[k]||0)+"</small>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""); }
/* Reiter-Zeile bündig unter der schwebenden Leiste festhalten (Fehlerprotokoll 08.12.2026): Leistenunterkante minus Innenabstand oben der Seite,
   gemessen statt fest, weil Leiste und Abstand je Notch/Hoch-/Querformat verschieden sind. */
function pfStick(){ var el = $("profView"), tp = document.querySelector(".top"); if(!el || !tp) return;
  var pt = parseFloat(getComputedStyle(el).paddingTop) || 0, b = topEdge(); el.style.setProperty("--pf-stick", Math.min(0, Math.round(b - pt))+"px");
  if(!el._pfStk){ el._pfStk = 1; el.addEventListener("scroll", pfStuck, {passive:true}); } pfStuck(); }
/* Reiter-Zeile festgehalten → Klasse „stuck“: Fläche darüber bis zum oberen Rand deckend (Ferdinand 08.12.2026: nichts darf durchscheinen) */
function pfStuck(){ var el = $("profView"), t = el && el.querySelector(".pfo-tabs"), tp = document.querySelector(".top"); if(!t || !tp) return;
  var on = el.scrollTop > 0 && t.getBoundingClientRect().top <= topEdge() + 1; if(t.classList.contains("stuck")!==on) t.classList.toggle("stuck", on); }
addEventListener("resize", function(){ if(profOpen) pfStick(); });
/* Ansicht der eigenen Reisen: "tl" Zeitleiste (Standard, wie fremde Profile) oder "grid" Kacheln; gemerkt in rp-pfview */
function pfView(){ return lsGet("rp-pfview")==="grid" ? "grid" : "tl"; }
/* Umschalter Zeitleiste/Kacheln als Schiebeschalter (Ferdinand 10.12.2026): jeder Tipp darauf wechselt, der Knopf gleitet (segSlide, 26-effekte.js) */
function pfVwHTML(){ var v = pfView();
  return "<span class=\"pf-vw seg-sl\" data-sl=\"pfvw\" data-on=\""+(v==="grid" ? 1 : 0)+"\" role=\"group\" aria-label=\"Ansicht\" data-act=\"pfview\" data-v=\""+(v==="grid" ? "tl" : "grid")+"\"><i class=\"seg-k\" aria-hidden=\"true\"></i>"+
    [["tl", "tline", "Zeitleiste"], ["grid", "grid", "Kacheln"]].map(function(x){ var on = v===x[0]; return "<button type=\"button\" class=\"pf-vwb"+(on ? " on" : "")+"\" data-act=\"pfview\" data-v=\""+x[0]+"\" aria-pressed=\""+on+"\" aria-label=\""+x[2]+"\">"+ic(x[1])+"</button>"; }).join("")+"</span>"; }
IC.tline = IC.tline || "<path d=\"M5 3v14\"/><circle cx=\"5\" cy=\"5.5\" r=\"1.6\" fill=\"currentColor\"/><circle cx=\"5\" cy=\"14.5\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M9 5.5h8M9 14.5h8M9 8.5h5M9 17.5h5\"/>";
/* Länder der eigenen Reisen (wie die Weltkarte: Städte der eigenen Reisen, ohne Beobachtete/Gelöschte) – für Zahl im Kopf und Reisepass */
function pfCountries(){ var co = {}; try { wmData().cities.forEach(function(c){ var x = wmCountry(c); if(x){ var k = x.cc || x.c; if(!co[k]) co[k] = {cc:x.cc, c:x.c, n:0}; co[k].n++; } }); } catch(e){}
  return Object.keys(co).map(function(k){ return co[k]; }).sort(function(a, b){ return b.n - a.n; }); }
/* Reisepass „Stempelseite“ (Ferdinand 11.12.2026, Entwurf A): je Land ein Stempel (Land, Stadt, Monat/Jahr), neueste zuerst, als seitliche Leiste; blauer Zähler ab 2 Reisen.
   Form, Tinte und Drehung hängen am Länderkürzel, damit ein Land immer gleich aussieht. Eigenes und fremdes Profil (09b) nutzen dieselbe Darstellung.
   L = [{cc, c, sub (Zeile unter dem Land), lbl (Monat Jahr), n (Reisen)}] */
function pfMonY(key){ var m = /^(\d{4})(?:-(\d{2}))?/.exec(key || ""); if(!m) return ""; var i = +m[2] - 1, M = i >= 0 && i < 12 ? MON[i] : ""; return (M ? (M.length > 4 ? M.slice(0, 3) : M)+" " : "")+m[1]; }
function pfStamps(){ var tk = todayKeySafe(), co = {};
  try { Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || isViewerOf(tid) || t.arch || (t.starter && t.seed)) return;
    if(!(t.nach || (t.start && (!tk || t.start <= tk)))) return;
    var os = (t.orte||[]).filter(hasLoc); if(!os.length){ var h = (t.hotels||[]).filter(hasLoc)[0]; if(h) os = [{la:h.la, lo:h.lo, n:t.name}]; }
    var key = t.start || (typeof rnKey==="function" ? rnKey(t) : "") || "";
    os.forEach(function(o){ var x = wmCountry(o); if(!x) return; var k = x.cc || x.c, e = co[k] || (co[k] = {cc:x.cc, c:x.c, tr:{}, key:"", sub:""}); e.tr[tid] = 1;
      if(!e.sub || key > e.key){ e.key = key; e.sub = o.n || t.name || ""; } }); }); } catch(e){}
  return Object.keys(co).map(function(k){ var e = co[k]; return {cc:e.cc, c:e.c, sub:e.sub, lbl:pfMonY(e.key), key:e.key, n:Object.keys(e.tr).length}; }).sort(function(a, b){ return a.key < b.key ? 1 : a.key > b.key ? -1 : a.c.localeCompare(b.c); }); }
function pfStampSVG(c, uid){
  var cc = c.cc || String(c.c||"").slice(0, 3).toUpperCase(), N = String(c.c || cc).toUpperCase(), C = String(c.sub||"").toUpperCase(), D = String(c.lbl||"").toUpperCase(), hsh = 0, i;
  if(C.length > 18) C = C.slice(0, 17)+"…";
  for(i = 0; i < cc.length; i++) hsh = (hsh*31 + cc.charCodeAt(i)) % 9973;
  var k = N.length > 12 ? 0 : hsh % 4, id = "rps"+uid+cc.replace(/[^A-Z0-9]/gi, "");
  // Schrift so groß wie möglich, aber nie breiter als der Platz (kein textLength: auf Kreisbahnen in Safari unsicher)
  var fz = function(s, base, ls, max){ return Math.max(4.2, Math.min(base, (max/Math.max(1, s.length) - ls)/.68)).toFixed(1); };
  var t = function(x, y, base, w, s, ls, max){ return s ? "<text x=\""+x+"\" y=\""+y+"\" text-anchor=\"middle\" font-size=\""+fz(s, base, ls, max)+"\" font-weight=\""+w+"\" letter-spacing=\""+ls+"\">"+esc(s)+"</text>" : ""; };
  var arc = function(pid, d, base, w, s, ls, max){ return s ? "<path id=\""+pid+"\" d=\""+d+"\" fill=\"none\" stroke=\"none\"/><text font-size=\""+fz(s, base, ls, max)+"\" font-weight=\""+w+"\" letter-spacing=\""+ls+"\"><textPath href=\"#"+pid+"\" xlink:href=\"#"+pid+"\" startOffset=\"50%\" text-anchor=\"middle\">"+esc(s)+"</textPath></text>" : ""; };
  var l1 = "<g fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linejoin=\"round\">", l2 = "<g fill=\"none\" stroke=\"currentColor\" stroke-width=\".7\" stroke-linejoin=\"round\">", g;
  if(k===0) g = l1+"<circle cx=\"50\" cy=\"50\" r=\"46\"/></g>"+l2+"<circle cx=\"50\" cy=\"50\" r=\"41.5\"/><circle cx=\"50\" cy=\"50\" r=\"26\" stroke-dasharray=\"1.5 2.2\"/></g>"+
    arc(id+"a", "M 16 50 A 34 34 0 0 1 84 50", 10, 600, N, 1.2, 98)+arc(id+"b", "M 12.5 50 A 37.5 37.5 0 0 0 87.5 50", 7.6, 500, C, 1, 104)+t(50, D ? 49 : 55, 15, 600, cc, 1, 44)+t(50, 60, 6.6, 500, D, .6, 44);
  else if(k===1) g = l1+"<rect x=\"5\" y=\"17\" width=\"90\" height=\"66\" rx=\"9\"/></g>"+l2+"<rect x=\"9\" y=\"21\" width=\"82\" height=\"58\" rx=\"6\"/><path d=\"M16 43h68M16 65h68\"/></g>"+
    t(50, 37, 10.5, 600, N, 1.4, 72)+t(50, 58, 12.5, 600, D || cc, .8, 70)+t(50, 75, 7.4, 500, C, 1, 72);
  else if(k===2) g = l1+"<ellipse cx=\"50\" cy=\"50\" rx=\"47\" ry=\"34\"/></g>"+l2+"<ellipse cx=\"50\" cy=\"50\" rx=\"42.5\" ry=\"29.5\" stroke-dasharray=\"1.5 2.2\"/></g>"+
    t(50, 37, 9.5, 600, N, 1.2, 62)+t(50, 54, 15, 600, cc, 1.5, 60)+t(50, 66, 6.8, 500, [C, D].filter(Boolean).join(" · "), .5, 64);
  else g = l1+"<path d=\"M30 8h40l22 22v40L70 92H30L8 70V30z\"/></g>"+l2+"<path d=\"M32 13h36l19 19v36L68 87H32L13 68V32z\"/><path d=\"M24 39h52M24 63h52\"/></g>"+
    t(50, 33, 9.5, 600, N, 1.2, 60)+t(50, 56, 15, 600, cc, 1.5, 56)+t(50, 74, 6.8, 500, D || C, .6, 56);
  return "<svg class=\"rps-r"+(hsh % 6)+(hsh % 3===1 ? " rps-g" : "")+"\" viewBox=\"0 0 100 100\" aria-hidden=\"true\" fill=\"currentColor\">"+g+"</svg>"; }
function pfPassBox(L, cls, act, v, uid){ var lb = L.length+(L.length===1 ? " Land" : " Länder");
  return "<div class=\"pfo-pass rps"+(cls ? " "+cls : "")+"\"><div class=\"pfo-pl1\"><span>Reisepass</span><button type=\"button\" class=\"rps-all\" data-act=\""+act+"\" data-v=\""+v+"\" aria-label=\""+lb+", auf der Karte zeigen\">"+lb+"<svg viewBox=\"0 0 8 14\" aria-hidden=\"true\"><path d=\"M1 1l6 6-6 6\"/></svg></button></div><div class=\"rps-row\">"+
    L.map(function(c){ return "<button type=\"button\" class=\"pfo-stp rps-st\" data-act=\""+act+"\" data-v=\""+v+"\" data-cc=\""+esc(c.cc || c.c)+"\" aria-label=\""+esc([c.c, c.sub, c.lbl, c.n > 1 ? c.n+" Reisen" : ""].filter(Boolean).join(", "))+"\">"+pfStampSVG(c, uid || "")+(c.n > 1 ? "<i>"+c.n+"</i>" : "")+"</button>"; }).join("")+"</div></div>"; }
/* Eigenes Profil: Pass-Leiste mit Weltkugel (09q-reisepass-kugel.js, Ferdinand 21.12.2026) statt der Stempel je Land; pfPassBox bleibt fürs fremde Profil */
function pfPassHTML(){ return ppLeisteHTML(); }
function renderProfile(){
  var el = $("profView"); if(!el || (SWP.keep==="profView" && el.firstChild)) return; if(profTab!=="welt") wmStop();
  var h = "<div class=\"pf\">";
  if(!acct.user){
    h += "<div class=\"pf-head\">"+avHTML("pf-av")+"<div class=\"pf-id\"><b>Nicht angemeldet</b><small>Melde dich an, um ein Profil zu haben und Reisen zu teilen.</small></div></div>";
    h += "<button type=\"button\" class=\"btn\" data-act=\"openacct\">Anmelden</button></div>";
    el.innerHTML = h; return;
  }
  var ids = liveIds(), mine = ids.filter(function(id){ return !isViewerOf(id); }), obs = ids.filter(function(id){ return isViewerOf(id); });
  var cnt = function(n){ return " <small class=\"pf-n\">"+n+"</small>"; }, tb = function(v, l, n){ return "<button type=\"button\" role=\"tab\" class=\"pfo-chip"+(profTab===v ? " on" : "")+"\" data-act=\"pftab\" data-v=\""+v+"\" aria-selected=\""+(profTab===v)+"\">"+l+(n==null ? "" : cnt(n))+"</button>"; };
  if(PROF && PROF.creator===true) setTimeout(function(){ subCount(acct.user.uid, function(n){ var e = $("pfSubN"), l = $("pfSubL"); if(e) e.textContent = fmtCount(n); if(l) l.textContent = n===1 ? "Abonnent" : "Abonnenten"; }); }, 0);
  // Eigenes Profil im Aufbau der fremden Profilseite (Ferdinand 07.12.2026, D1): Bild links, Name, Zahlen, Knöpfe für den Inhaber,
  // eigene Highlights, Symbol-Reiter Reisen · Tipps · Fotos · Karte. Im Reiter Reisen nur für dich: alle Reisen, Beobachtet, Ziele. Tipps/Fotos = deine veröffentlichten Orte (wie andere sie sehen).
  var cr = PROF && PROF.creator===true, me = acct.user.uid, pfCo = pfCountries(); pfmLoad();
  if(!WMLAND) wmLandLoad().then(function(){ if(profOpen && profTab!=="welt") wmHdr(); }).catch(function(){});   // Länder ohne Netz (09j)
  var n1 = function(act, v, n, l, id){ return "<button type=\"button\" class=\"pfo-n\" data-act=\""+act+"\""+(v ? " data-v=\""+v+"\"" : "")+"><b data-roll=\"me:"+act+":"+(v || id || "")+"\""+(id ? " id=\""+id+"\"" : "")+">"+n+"</b><span"+(id ? " id=\"pfSubL\"" : "")+">"+l+"</span></button>"; };
  h += "<div class=\"pf-head pfo-hd pf-me\">"+avHTML("pf-av pfo-av")+
       "<div class=\"pf-side pfo-id\"><b class=\"pfo-nm\">"+(PROF && PROF.name ? esc(PROF.name) : "Kein Benutzername")+"</b>"+
       "<small>"+esc([PROF && PROF.nameLower ? "@"+PROF.nameLower : "", cr ? "Creator" : ""].filter(Boolean).join(" · "))+"</small>"+
       "<div class=\"pf-stats pfo-cnt\">"+(cr ? n1("sublist", "", SUBN[me] ? fmtCount(SUBN[me].n) : "–", SUBN[me] && SUBN[me].n===1 ? "Abonnent" : "Abonnenten", "pfSubN") : "")+
         (cr ? "" : n1("openfriends", "fol", FR.friends.length, FR.friends.length===1 ? "Freund" : "Freunde"))+n1("pftab", "mine", mine.length, mine.length===1 ? "Reise" : "Reisen")+
         n1("pftab", "welt", pfCo.length, pfCo.length===1 ? "Land" : "Länder")+n1("pftab", "tips", PFME && PFME.items ? PFME.items.length : "–", "Tipps")+"</div></div></div>"+
       "<div class=\"pfo-pls\"><button type=\"button\" class=\"pfo-pl\" data-act=\"editprof\"><span>Profil bearbeiten</span></button>"+
         "<button type=\"button\" class=\"pfo-pl\" data-act=\"invshare\"><span>Profil teilen</span></button>"+
         "<button type=\"button\" class=\"pfo-pl ic pf-gear\" data-act=\"openacct\" aria-label=\"Konto &amp; Einstellungen\" title=\"Konto &amp; Einstellungen\">"+"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"3\"/><path d=\"M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z\"/></svg>"+"</button></div>";
  h += hlOwnRow(); // eigene Highlights (09c-highlights.js)
  var RT = {mine:1, obs:1, ziele:1}, mt = function(v, i, l){ var on = v==="trips" ? !!RT[profTab] : profTab===v;
    return "<button type=\"button\" role=\"tab\" class=\"pfo-tb"+(on ? " on" : "")+"\" data-act=\"pftab\" data-v=\""+(v==="trips" ? "mine" : v)+"\" aria-selected=\""+on+"\" aria-label=\""+l+"\">"+ic(i)+"</button>"; };
  h += "<div class=\"pfo-tabs pf-tabs\" role=\"tablist\">"+mt("trips", "trip", "Reisen")+mt("tips", "pin", "Tipps")+mt("ph", "grid", "Fotos")+mt("welt", "globe", "Karte")+mt("mitmir", "tagf", "Mit mir")+"</div>";
  // Nur für dich (Ferdinand 08.12.2026): Auswahl als Kapseln wie die Kategorien im Reiter Tipps, darunter Reisepass + Zeitleiste wie auf fremden Profilen
  if(RT[profTab]){ var stSel0 = pfStatSel();
    h += "<div class=\"pfo-chips pf-chips\" role=\"tablist\">"+tb("mine", "Alle", mine.length)+tb("obs", "Beobachtet", obs.length || null)+tb("ziele", "Ziele")+
      (profTab==="mine" && (mine.length > 1 || stSel0.length) ? "<button type=\"button\" class=\"pfo-chip pf-stc"+(stSel0.length ? " on" : "")+"\" data-act=\"pfstatpick\" aria-haspopup=\"menu\" aria-label=\"Status\">"+(stSel0.length ? esc(pfStatLbl(stSel0))+CHEV : ic("filter"))+"</button>" : "")+"</div>";
    // Ansicht wählbar (Ferdinand 08.12.2026): Zeitleiste oder Kacheln, jederzeit umschaltbar, gemerkt auf dem Gerät
    // Zeile immer gleich hoch, auch bei „Ziele“ ohne Umschalter – sonst rutschen die Kapseln beim Antippen (Ferdinand 10.12.2026)
    h = h.replace(/<div class="pfo-chips pf-chips"[^>]*>[\s\S]*$/, function(row){ return "<div class=\"pf-chrow\">"+row+(profTab==="ziele" ? "" : pfVwHTML())+"</div>"; }); }
  if(profTab==="mitmir"){ h += tgMitHTML(); } else
  if(profTab==="tips" || profTab==="ph"){ h += pfmPubHTML(profTab); } else
  if(profTab==="ziele") h += "<div class=\"zl\">"+zielsHTML()+"</div>"; else if(profTab==="welt") h += wmHTML(); else {
  var list = profTab==="obs" ? obs : mine, all0 = list.length;
  // Zeitleiste: Unterwegs · Geplant (nächste zuerst) · Ohne Termin · vergangene Jahre (neueste zuerst)
  var grp = function(id){ var t = S.trips[id], st = tripStatus(t); return st==="now" ? 0 : st==="plan" && t.start ? 1 : st==="done" ? 3 : 2; },
      gLbl = function(id){ var g = grp(id), t = S.trips[id]; return g===0 ? "Unterwegs" : g===1 ? "Geplant" : g===2 ? "Ohne Termin" : String(t.start||t.end||rnKey(t)||"").slice(0, 4) || "Abgeschlossen"; };
  list.sort(function(a, b){ var ga = grp(a), gb = grp(b), sa = (S.trips[a]||{}).start||rnKey(S.trips[a])||"", sb = (S.trips[b]||{}).start||rnKey(S.trips[b])||""; return ga - gb || (ga===1 ? sa.localeCompare(sb) : sb.localeCompare(sa)); });
  PFSTCNT = {}; list.forEach(function(id){ var k = tripStatus(S.trips[id]); PFSTCNT[k] = (PFSTCNT[k]||0) + 1; });
  var stSel = profTab==="mine" ? pfStatSel() : [];
  if(stSel.length) list = list.filter(function(id){ return pfStat[tripStatus(S.trips[id])]; });
  if(profTab==="mine" && !stSel.length) h += pfPassHTML();
  if(all0 && !list.length) h += "<p class=\"note pf-empty\">Keine Reisen mit diesem Status.</p>";
  if(!all0) h += "<p class=\"note pf-empty\">"+(profTab==="obs" ? "Du beobachtest noch keine Reise. Wenn dich jemand als Beobachter einlädt, erscheint sie hier." : "Noch keine eigene Reise erstellt.")+"</p>"+(profTab!=="obs" ? "<div class=\"pf-acts\"><button type=\"button\" class=\"btn\" data-act=\"tripnew\">Erste Reise anlegen</button><button type=\"button\" class=\"btn g pf-nach0\" data-act=\"rnopen\">Vergangene Reise nachtragen</button></div>" : "");
  if(pfView()==="grid" && (list.length || (profTab==="mine" && all0))){
    h += "<div class=\"pf-grid\">";
    list.forEach(function(id){
      var t = S.trips[id], m = META[id], cov = tripCover(id), n = m ? (m.members||[]).length : 1, own = m && acct.user && m.owner===acct.user.uid, vw = isViewerOf(id);
      var role = vw ? "Beobachter" : own || !m ? (n > 1 ? "mit "+(n-1)+(n===2?" Person":" Personen") : "Privat") : "Mitreisende/r";
      h += "<div class=\"pf-tw\"><button type=\"button\" class=\"pf-trip"+(id===S.cur?" cur":"")+"\" data-act=\"pfopen\" data-trip=\""+esc(id)+"\">"+
           "<span class=\"pf-cov"+(cov ? "" : " lt")+"\" style=\"--cc:"+tripColor(id)+"\">"+(cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name))+"</i>")+"</span>"+
           "<span class=\"pf-bdg\"><em class=\"pf-st pfs-"+tripStatus(t)+"\">"+TSTAT[tripStatus(t)]+"</em>"+(id===S.cur ? "<em class=\"pf-act\">Aktiv</em>" : "")+"</span>"+
           "<span class=\"pf-tt\"><b>"+esc(t.name||"Reise")+"</b><small>"+esc([t.opt ? "ohne Termin" : t.nach && !t.start ? rnTripLbl(t) : t.start && t.end ? shortD(t.start)+"–"+shortD(t.end) : "", role].filter(Boolean).join(" · "))+"</small></span></button></div>";
    });
    if(profTab==="mine" && all0) h += "<div class=\"pf-tw\"><button type=\"button\" class=\"pf-new\" data-act=\"pfnew\"><span class=\"pf-plus\" aria-hidden=\"true\">＋</span><b>Neue Reise</b><small>Ziel, Zeitraum, Hotel</small></button></div><div class=\"pf-tw\"><button type=\"button\" class=\"pf-new pf-nach\" data-act=\"rnopen\"><span class=\"pf-plus\" aria-hidden=\"true\">"+ic("again")+"</span><b>Reise nachtragen</b><small>Vergangene Reise</small></button></div>";
    h += "</div>";
  } else if(list.length || (profTab==="mine" && all0)){ var yr = null;
    h += "<div class=\"pfo-tl pf-tl\">"+(profTab==="mine" ? "<div class=\"pf-newrow\"><button type=\"button\" class=\"pf-new pf-cap\" data-act=\"pfnew\">"+ic("plus")+"<b>Neue Reise</b></button><button type=\"button\" class=\"pf-cap pf-nach\" data-act=\"rnopen\">"+ic("again")+"<b>Reise nachtragen</b></button></div>" : "");
    list.forEach(function(id){
      var t = S.trips[id], m = META[id], n = m ? (m.members||[]).length : 1, own = m && acct.user && m.owner===acct.user.uid, vw = isViewerOf(id), st = tripStatus(t);
      var role = vw ? "Beobachter" : own || !m ? (n > 1 ? "mit "+(n-1)+(n===2?" Person":" Personen") : "Privat") : "Mitreisende/r";
      var y = gLbl(id);
      if(y!==yr){ h += "<div class=\"pfo-yr\">"+esc(y)+"</div>"; yr = y; }
      var P = tripPhotos(id), cov = tripCover(id); if(P.indexOf(cov) > -1){ P = P.filter(function(x){ return x!==cov; }); P.push(cov); }
      var strip = P.length ? "<span class=\"pfo-strip\">"+P.slice(-3).reverse().map(function(x){ return "<span><img data-ph=\""+esc(x)+"\" alt=\"\"></span>"; }).join("")+(P.length > 3 ? "<span class=\"pl\">+"+(P.length-3)+"</span>" : "")+"</span>" : "";
      h += "<button type=\"button\" class=\"pfo-ti pf-trip pft-"+st+(id===S.cur ? " cur" : "")+"\" data-act=\"pfopen\" data-trip=\""+esc(id)+"\"><b>"+esc(t.name||"Reise")+"</b>"+
           "<small>"+esc([t.opt ? "ohne Termin" : t.nach && !t.start ? rnTripLbl(t) : t.start && t.end ? shortD(t.start)+"–"+shortD(t.end) : "", role].filter(Boolean).join(" · "))+"</small>"+strip+"</button>";   // ⋯ entfällt: alles steht auf der Reiseseite (09g-reiseseite.js)
    });
    h += "</div>"; }
  var nArch = profTab==="mine" ? archIds().filter(canDelTrip).length : 0;
  if(nArch) h += "<button type=\"button\" class=\"pf-arch\" data-act=\"opentrips\" data-v=\"arch\">"+ic("del", "ii")+"<span>Gelöschte Reisen</span><small>"+nArch+"</small><em class=\"chev\">›</em></button>";
  }
  if(INVITES.length) h += "<button type=\"button\" class=\"pf-inv\" data-act=\"opentrips\" data-v=\"req\">"+ic("mail", "ii")+" "+INVITES.length+(INVITES.length===1 ? " Einladung zu einer Reise" : " Einladungen zu Reisen")+" ›</button>";
  var nfo = frUnread(); if(nfo) h += "<button type=\"button\" class=\"pf-inv\" data-act=\"openfriends\" data-v=\"req\">"+ic("useradd", "ii")+" "+nfo+(nfo===1 ? " Freundschaftsanfrage" : " Freundschaftsanfragen")+" ›</button>";
  h += "</div>";
  el.innerHTML = h; fillPhotos(el); ppLeisteFill(el); hlThumbs(el); if(profTab==="mitmir") tgFill(el); pfStick();
  if(profTab==="welt") wmMount();
  zRenderPop();
  if(profTab==="ziele") zLinkRender();
}
// Profilbild: nach der Auswahl runder Zuschneide-Rahmen (wie die Anzeige); ein Finger verschiebt, zwei Finger oder Mausrad zoomen
var AVZ = 480;
function setAvatar(file){
  if(!acct.user || !fbDb) return;
  if(!PROF || !PROF.name){ toast("Lege zuerst einen Benutzernamen fest (Profil bearbeiten).", false); return; }
  var url = URL.createObjectURL(file), im = new Image();
  im.onload = function(){ avSrcKeep(im); avCrop(im, url); };
  im.onerror = function(){ URL.revokeObjectURL(url); toast("Bild konnte nicht gelesen werden.", false); };
  im.src = url;
}
/* Profilbild unter Konto (Ferdinand 07.12.): Kreis antippen → Ausschnitt bearbeiten, austauschen, entfernen.
   Für „Ausschnitt bearbeiten“ merkt sich das Gerät das gewählte Bild verkleinert (rp-avsrc-<uid>); sonst dient das gespeicherte Profilbild. */
function avSrcKey(){ return "rp-avsrc-"+(acct.user ? acct.user.uid : ""); }
function avSrcKeep(im){ try { var k = Math.min(1, 900/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas"); c.width = Math.round(im.naturalWidth*k); c.height = Math.round(im.naturalHeight*k);
  c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); var d = c.toDataURL("image/jpeg", .82); c.width = c.height = 0; if(!lsSet(avSrcKey(), d)) localStorage.removeItem(avSrcKey()); } catch(e){} }
function avEdit(){ var src0 = lsGet(avSrcKey()) || (PROF && PROF.photo); if(!src0) return;
  spData(src0).then(function(src){ if(!src){ toast("Bild konnte nicht gelesen werden.", false); return; } var im = new Image();
    im.onload = function(){ avCrop(im, src); }; im.onerror = function(){ toast("Bild konnte nicht gelesen werden.", false); }; im.src = src; }); }
// Profilbild-Datei in Storage (photoSt = "st:profiles/{uid}/av_{hash}"), nur eigene; alte Datei nach dem Wechsel löschen
function avStPath(){ return PROF && spIs(PROF.photoSt) && PROF.photoSt.indexOf("st:profiles/"+acct.user.uid+"/")===0 ? PROF.photoSt.slice(3) : ""; }
function avDel(){ if(!acct.user || !fbDb) return; var FV = window.firebase.firestore.FieldValue, old = avStPath();
  fbDb.collection("profiles").doc(acct.user.uid).set({photo:FV.delete(), photoSt:FV.delete()}, {merge:true}).then(function(){ if(old) spDel(old).catch(function(){}); PROF = Object.assign({}, PROF); delete PROF.photo; delete PROF.photoSt; try { localStorage.removeItem(avSrcKey()); } catch(e){} navAv(); refreshSettings(); if(profOpen) renderProfile(); toast("Profilbild entfernt", false); }, function(){ toast("Entfernen fehlgeschlagen", false); }); }
function avMenu(){
  if(!PROF || !PROF.name){ toast("Lege zuerst einen Benutzernamen fest.", false); accGo("s-uname"); openSettings(); return; }
  var pick = function(){ var avi = $("avIn"); if(avi) avi.click(); };
  if(!PROF.photo){ pick(); return; }
  askChoice("Profilbild", "", [{lbl:"Ausschnitt bearbeiten", fn:avEdit}, {lbl:"Anderes Bild wählen", fn:pick}, {lbl:"Entfernen", cls:"del", fn:function(){ askConfirm("Profilbild entfernen?", "", "Entfernen", avDel); }}]);
}
function avSave(d){
  var me = acct.user.uid, old = avStPath(), FV = window.firebase.firestore.FieldValue, np = "";
  // seit 13.12.2026 nach Storage (Regeln (4)); ohne Storage wie früher als Base64 im Profil
  var up = !spOn() ? Promise.resolve({photo:d, photoSt:FV.delete()}) : (function(){ var b = d2blob(d); return spHash(b).then(function(h){ np = "profiles/"+me+"/av_"+h;
    return spPut(np, b, {contentType:"image/jpeg"}).then(function(){ SPU[np] = SPU[np] || URL.createObjectURL(b); return {photoSt:"st:"+np, photo:FV.delete()}; }); }); })();
  up.then(function(o){ return fbDb.collection("profiles").doc(me).set(o, {merge:true}); }).then(function(){
    if(old && old!==np) spDel(old).catch(function(){});
    PROF = Object.assign({}, PROF, {photo:np ? "st:"+np : d}); if(np) PROF.photoSt = "st:"+np; else delete PROF.photoSt; fxXfade(function(){ navAv(); refreshSettings(); if(profOpen) renderProfile(); }, 300); toast("Profilbild gespeichert", false); },
    function(e){ toast("Profilbild nicht gespeichert: "+(e && e.message), false); });
}
function avCrop(im, url, fertig){   // fertig(Bild): statt des eigenen Profilbilds (Gruppenbild, 08v)
  var el = $("avCrop"); if(!el){ el = document.createElement("div"); el.id = "avCrop"; el.className = "cfpop avc"; document.body.appendChild(el); }
  el.innerHTML = "<div class=\"cf-card avc-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"avcT\"><b id=\"avcT\">Ausschnitt wählen</b>"+
    "<div class=\"avc-st\" id=\"avcSt\"><img id=\"avcImg\" alt=\"\" draggable=\"false\"><i class=\"avc-m\" aria-hidden=\"true\"></i></div>"+
    "<p>Mit einem Finger verschieben, mit zwei Fingern zoomen.</p>"+
    "<div class=\"cf-row\"><button type=\"button\" class=\"cf-no\">Abbrechen</button><button type=\"button\" class=\"cf-ok\">Fertig</button></div></div>";
  el.hidden = false;
  var st = $("avcSt"), img = $("avcImg"), W = im.naturalWidth, H = im.naturalHeight, z = 0, s0 = 1, s = 1, x = 0, y = 0, P = {}, g = null;
  img.style.width = W+"px"; img.style.height = H+"px"; img.src = url;
  function fit(){ var z1 = st.clientWidth || 1, cx = z ? (z/2 - x)/s : W/2, cy = z ? (z/2 - y)/s : H/2, k = z ? s/s0 : 1;
    z = z1; s0 = z/Math.min(W, H); s = s0*k; x = z/2 - cx*s; y = z/2 - cy*s; draw(); }
  function zs(v){ return Math.max(s0, Math.min(v, s0*8)); }
  function draw(){ x = Math.min(0, Math.max(z - W*s, x)); y = Math.min(0, Math.max(z - H*s, y)); img.style.transform = "translate("+x+"px,"+y+"px) scale("+s+")"; }
  function pt(ev){ var r = st.getBoundingClientRect(); return [ev.clientX - r.left, ev.clientY - r.top]; }
  function two(){ var k = Object.keys(P), a = P[k[0]], b = P[k[1]] || a; return {n:k.length, mx:(a[0]+b[0])/2, my:(a[1]+b[1])/2, d:Math.hypot(a[0]-b[0], a[1]-b[1]) || 1}; }
  function base(){ g = Object.keys(P).length ? Object.assign(two(), {s:s, x:x, y:y}) : null; }
  st.onpointerdown = function(ev){ ev.preventDefault(); try { st.setPointerCapture(ev.pointerId); } catch(e){} P[ev.pointerId] = pt(ev); base(); };
  st.onpointermove = function(ev){ if(!P[ev.pointerId] || !g) return; ev.preventDefault(); P[ev.pointerId] = pt(ev); var c = two(), ns = zs(c.n > 1 && g.n > 1 ? g.s*c.d/g.d : g.s);
    x = c.mx - (g.mx - g.x)*ns/g.s; y = c.my - (g.my - g.y)*ns/g.s; s = ns; draw(); };
  st.onpointerup = st.onpointercancel = function(ev){ if(!P[ev.pointerId]) return; delete P[ev.pointerId]; base(); };
  st.onwheel = function(ev){ ev.preventDefault(); var p = pt(ev), ns = zs(s*Math.exp(-ev.deltaY/300)); x = p[0] - (p[0] - x)*ns/s; y = p[1] - (p[1] - y)*ns/s; s = ns; draw(); };
  var noG = function(ev){ ev.preventDefault(); };
  st.addEventListener("gesturestart", noG); st.addEventListener("gesturechange", noG);
  var close = function(){ el.hidden = true; el.innerHTML = ""; URL.revokeObjectURL(url); document.removeEventListener("keydown", key, true); window.removeEventListener("resize", fit); };
  var key = function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); close(); } };
  document.addEventListener("keydown", key, true); window.addEventListener("resize", fit);
  el.onclick = function(ev){ ev.stopPropagation(); if(ev.target===el || ev.target.closest(".cf-no")){ close(); return; }
    if(!ev.target.closest(".cf-ok")) return;
    var c = document.createElement("canvas"); c.width = AVZ; c.height = AVZ; var cx = c.getContext("2d"); cx.imageSmoothingQuality = "high";
    cx.drawImage(im, -x/s, -y/s, z/s, z/s, 0, 0, AVZ, AVZ); var d = c.toDataURL("image/jpeg", .82); close(); (fertig || avSave)(d); };
  fit();
}
// Profilbild antippen: im Vollbild ansehen (eigenes und das anderer); Ändern geht über den eigenen Knopf in „Profil bearbeiten“
var AVTAP = "img.pf-av, img.pfo-av, img.pe-img, .ag-av img, .ch-head img.ch-av:not([data-gpic]), #chInfo .chi-hd img.chi-av";   // Chat-Info: Profilbild antippen = groß (Ferdinand 07.12.2026), Profil über den Kreis „Profil“. Suche (.gsav): Bild antippen führt zum Profil, groß erst dort (Ferdinand 11.12.2026)
function avFull(src){
  var el = $("avFull"); if(!el){ el = document.createElement("div"); el.id = "avFull"; el.className = "avfull"; document.body.appendChild(el); }
  el.innerHTML = "<button type=\"button\" class=\"avf-x\" aria-label=\"Schließen\">×</button><div class=\"avf-lb\"><img src=\""+esc(src)+"\" alt=\"Profilbild\"></div>";
  el.hidden = false;
  var lb = el.querySelector(".avf-lb"), close = function(){ el.hidden = true; el.innerHTML = ""; document.removeEventListener("keydown", key, true); };
  dragDownClose(lb, function(){ return [el.querySelector(".avf-x")].filter(Boolean); }, close, function(){ return lb.querySelector("img"); });
  var key = function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); close(); } };
  document.addEventListener("keydown", key, true);
  el.onclick = function(ev){ ev.stopPropagation(); close(); };
}
document.addEventListener("click", function(e){ var t = e.target.closest && e.target.closest(AVTAP); if(!t || !t.getAttribute("src")) return; e.preventDefault(); e.stopPropagation(); avFull(t.getAttribute("src")); }, true);
document.addEventListener("change", function(e){ if(e.target.id==="avIn" && e.target.files && e.target.files[0]){ setAvatar(e.target.files[0]); e.target.value = ""; } });
// Neuaufbau bei offenem Fenster (z. B. neue Daten): gleiche Ansicht ohne erneutes Aufklappen und ohne Sprung nach oben
function accPageHTML(v){ return accTidy(v==="main" ? accMainHTML() : accSubHTML(v), v); }
/* Einstellungen im Entwurf A „Ruhige Inseln“ (Ferdinand 09.12.2026): großer Titel unter dem Zurück-Knopf (klein im Kopf erst beim Scrollen),
   kurze, gleich hohe Zeilen. Erklärungen von Schaltern, Auswahl und Unterseiten stehen als leise Fußnote unter der Insel (.ag-fn);
   kurze Werte (z. B. Benutzername) rechts in der Zeile (.ag-val). Hauptseite: Zeilen ohne Unterzeile. Nachbearbeitung des fertigen HTML,
   damit jede Unterseite automatisch passt – neue Zeilen brauchen nichts Eigenes. */
function accTidy(html, v){
  var t = document.createElement("template"); t.innerHTML = html; var c = t.content.querySelector(".ag-card.ag-pg"); if(!c) return html;
  var top = c.querySelector(":scope > .ag-pgtop"), tt = top && top.querySelector(".chi-tt"), nm = v==="main" ? "Einstellungen" : tt ? tt.textContent : "";
  if(tt){ tt.textContent = nm; var big = document.createElement("h2"); big.className = "ag-big"; big.textContent = nm; top.after(big); }
  [].forEach.call(c.querySelectorAll(".ag-grp:not(.ag-out)"), function(g){ accTidyGrp(g, v); });
  return t.innerHTML; }
function accTidyGrp(g, v){ var fn = [];
    [].forEach.call(g.querySelectorAll(":scope > .ag-row"), function(r){ var sm = r.querySelector(":scope > span:not(.ag-ic) > small"); if(!sm) return;
      var nav = r.classList.contains("ag-nav") || !!r.querySelector(":scope > .chev"), sw = r.getAttribute("role")==="switch" || !!r.querySelector(".ag-seg");
      if(!nav && !sw) return;
      if(nav && v==="main"){ sm.remove(); return; }
      var tx = sm.textContent.trim(), b = r.querySelector(":scope > span:not(.ag-ic) > b");
      if(nav && tx.length <= 22){ var val = document.createElement("span"); val.className = "ag-val"; val.textContent = tx; sm.remove(); var ch = r.querySelector(":scope > .chev"); if(ch) ch.before(val); else r.appendChild(val); return; }
      sm.remove(); if(tx) fn.push([b ? b.textContent.trim() : "", tx]); });
    if(fn.length){ var p = document.createElement("p"); p.className = "ag-fn";
      p.innerHTML = fn.map(function(f){ return fn.length > 1 && f[0] ? "<span><b>"+esc(f[0])+":</b> "+esc(f[1])+"</span>" : "<span>"+esc(f[1])+"</span>"; }).join("");
      g.after(p); g.classList.add("ag-hasfn"); } }
// Großer Titel → klein im Kopf, sobald er beim Scrollen unter dem Kopf verschwindet
document.addEventListener("scroll", function(e){ var c = e.target; if(!c || c.nodeType!==1 || !c.matches(".ag-card.ag-pg")) return; var on = c.scrollTop > 34; if(c.classList.contains("ag-scr")!==on) c.classList.toggle("ag-scr", on); }, {capture:true, passive:true});
// Kopie der Konto-Ebene für Übergänge (ohne IDs, nicht bedienbar, gleiche Scrollstelle)
function accGhost(el, cls){ var gh = el.cloneNode(true); gh.removeAttribute("id"); gh.removeAttribute("hidden"); gh.classList.remove("fx-in", "fx-fade"); gh.className += " acpg-gh "+cls; gh.setAttribute("aria-hidden", "true"); gh.inert = true;
  [].forEach.call(gh.querySelectorAll("[id],[for]"), function(n){ n.removeAttribute("id"); n.removeAttribute("for"); }); var oc = el.querySelector(":scope > .ag-card"), sc = oc ? oc.scrollTop : 0;
  document.body.appendChild(gh); var gc = gh.querySelector(":scope > .ag-card"); if(gc) gc.scrollTop = sc; return gh; }
function openSettings(){ if(accView==="profile") accView = "s-konto"; if($("acctPop").hidden) ACCSTK = []; var el = $("acctPop"), wasHid = el.hidden, prevV = el.getAttribute("data-v"), c0 = !el.hidden && prevV===accView && el.querySelector(":scope > .ag-card"), st = c0 ? c0.scrollTop : 0, fid = c0 && document.activeElement && document.activeElement.id==="frFilt";
  // Konto-Seiten (Hauptseite + Unterseiten): von rechts herein, zurück nach rechts weg. Andere Ansichten (z. B. Profil bearbeiten) als Fenster über der stehenbleibenden Seite
  var pg = accIsPg(accView), lastPg = ACCSTK.filter(accIsPg).pop(), pgBg = !pg && !!lastPg, gh = null, fwd = false;
  if(!wasHid && pg && accIsPg(prevV) && prevV!==accView && !reduceMotion && el.classList.contains("acpg")){ fwd = ACCSTK[ACCSTK.length-1]===prevV; gh = accGhost(el, fwd ? "under" : "over"); }
  el.innerHTML = (pgBg ? "<div class=\"acpg-bg\" aria-hidden=\"true\" inert>"+accPageHTML(lastPg)+"</div>" : "")+(pg ? accPageHTML(accView) : accView==="search" ? searchHTML() : accView==="friends" ? friendsPageHTML() : accView==="trips" ? tripsPageHTML() : accView==="notifs" ? notifsHTML() : accMainHTML());
  if(pgBg){ var bgw = el.querySelector(".acpg-bg"), bgc = bgw.querySelector(".ag-card"); [].forEach.call(bgw.querySelectorAll("[id],[for]"), function(n){ n.removeAttribute("id"); n.removeAttribute("for"); }); if(bgc) bgc.scrollTop = ACCSC[lastPg] || 0; }
  el.classList.toggle("acpg", pg); el.classList.toggle("acpg-sub", pgBg); var c1 = el.querySelector(":scope > .ag-card"); if(c0 && c1){ c1.style.animation = "none"; c1.scrollTop = st; } else if(pg && c1 && !wasHid) c1.scrollTop = fwd ? 0 : ACCSC[accView] || 0; if(c1 && c1.hasAttribute("data-fr")) c1.classList.toggle("fr-sc", c1.scrollTop > 4); if(fid && $("frFilt")){ var fi0 = $("frFilt"); fi0.focus(); try { fi0.setSelectionRange(fi0.value.length, fi0.value.length); } catch(e){} }
  if(gh){ if(fwd && c1) c1.classList.add("acpg-fwd"); else { void gh.offsetWidth; gh.classList.add("out"); }
    var rm = function(){ gh.remove(); if(c1) c1.classList.remove("acpg-fwd"); }; setTimeout(rm, (parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--slide")) || .5)*1000 + 80); }
  el.setAttribute("data-v", accView); el.classList.toggle("agtop", accView==="profile" || accView==="search"); el.hidden = false; document.body.classList.add("glass");
  // Freunde, Reisen, Leute suchen: Bereich von unten statt Pop-up in der Mitte (Ferdinand 08.12.2026); fährt nur beim Öffnen ein
  var BUV = /^(search|friends|trips)$/, bu = BUV.test(accView); el.classList.toggle("bupop", bu); if(bu && (wasHid || !BUV.test(prevV || "") || prevV===accView && !c0)) shIn(c1); }
/* REGEL TASTATUR-FLÜSSIG (Ferdinand 09.12.2026, docs/BEWEGUNG.md „Tastatur“) – gilt für ALLES, was sich mit der Tastatur bewegt
   (Bereiche von unten, Pop-ups, angedockte Eingaben, schwebende Menüs, Reise-Suche, Anmeldung; der Chat hat dieselbe Logik in chSetH):
   1. Endlage SOFORT einmal setzen (ein Layout – iOS misst das Feld dann gleich richtig), nie Höhe/Abstand Bild für Bild.
   2. Sichtbar nur per transform von der alten Lage auf 0 gleiten (FLIP), 0,5 s auf UND zu, Kurve wie die iPhone-Tastatur.
   3. Läuft schon eine Bewegung, geht es von der gerade sichtbaren Lage weiter (getBoundingClientRect enthält das laufende transform).
   4. Listen, die kürzer werden, bleiben bis zum Ende der Bewegung unten verlängert (sonst ginge über der noch fahrenden Tastatur eine
      Lücke auf); stand die Liste am Ende, fährt ihr Inhalt mit der Eingabe hoch. Erst danach wird die Verlängerung (unsichtbar) entfernt.
   kbFlip(Elemente, Änderung, {dur}) erledigt das für alle Stellen; Spätes (Verlängerung weg, endgültige Höhe) über kbLate(fn). */
var KBT = 500, KBEASE = "cubic-bezier(.38,.7,.125,1)", KBLATE = null, KBRUN = {late:[], t:0, n:0};
function kbLate(fn){ if(KBLATE) KBLATE.push(fn); else fn(); }
// Lage ohne transform (Layout): ändert sie sich nicht, bleibt eine laufende Bewegung unberührt
function kbLay(el){ var y = 0; for(var n = el; n; n = n.offsetParent) y += n.offsetTop; return Math.round(y)+"/"+el.offsetHeight; }
function kbScrollers(c){ var out = []; [].forEach.call(c.querySelectorAll("*"), function(n){ if(n.clientHeight < 60 || !n.firstElementChild) return; for(var i = 0; i < out.length; i++) if(out[i].contains(n)) return;
  var oy = getComputedStyle(n).overflowY; if(oy==="auto" || oy==="scroll") out.push(n); }); return out; }
// .kbnow = Übergänge kurz aus (die Endlage wird sofort gesetzt, nie per transition auf Höhe/Abstand)
// Läuft an einer Fläche gerade ein anderer Übergang (z. B. Suche halbhoch → hoch beim Antippen), bleibt er unberührt.
function kbNow(els, on){ els.forEach(function(el){ if(on && el.getAnimations && el.getAnimations().some(function(a){ return window.CSSTransition && a instanceof CSSTransition; })) return; el.classList.toggle("kbnow", on); }); }
function kbRunLate(){ clearTimeout(KBRUN.t); var l = KBRUN.late; KBRUN.late = []; if(!l.length) return; var e = KBRUN.els || []; kbNow(e, true); l.forEach(function(f){ try { f(); } catch(x){} }); void document.body.offsetHeight; kbNow(e, false); }
function kbFlip(list, change, o){ o = o || {};
  var b = document.body, els = [];
  (list || []).forEach(function(el){ if(el && el.isConnected && els.indexOf(el) < 0 && el.getClientRects().length) els.push(el); });
  var sc = []; els.forEach(function(el){ kbScrollers(el).forEach(function(s){ if(sc.indexOf(s) < 0 && els.indexOf(s) < 0) sc.push(s); }); });
  var rows = []; sc.forEach(function(s){ [].forEach.call(s.children, function(r){ rows.push(r); }); });
  var all = els.concat(rows), k0 = els.map(kbLay).concat(sc.map(function(s){ return s.clientHeight+"/"+s.scrollTop; }));
  var r0 = all.map(function(el){ return el.getBoundingClientRect().top; }), h0 = sc.map(function(s){ return s.clientHeight; });
  var end = sc.map(function(s){ return s.scrollHeight > s.clientHeight + 1 && s.scrollHeight - s.scrollTop - s.clientHeight < 40; });
  var now = els.concat(sc); kbNow(now, true); var late = KBLATE = [];
  try { change(); } finally { KBLATE = null; }
  var k1 = els.map(kbLay).concat(sc.map(function(s){ return s.clientHeight+"/"+s.scrollTop; }));
  var moved = k0.some(function(k, i){ return k!==k1[i]; });
  if(!moved){ void b.offsetHeight; kbNow(now, false); late.forEach(function(f){ f(); }); return false; }   // nichts geändert: laufende Bewegung läuft weiter
  kbRunLate(); kbNow(now, true);   // Verlängerungen der letzten Bewegung erst jetzt weg (sichtbare Lage ist schon gemessen)
  all.forEach(function(el){ if(el._kbA){ el._kbA.cancel(); el._kbA = null; } });
  // Bereich fährt noch ein (.sh-in, translateY(100%)) und wächst jetzt für die Tastatur: Einfahren hier beenden und von der sichtbaren Lage
  // (r0) in EINER Bewegung an die Endlage gleiten – sonst überdeckte die Tastatur-Bewegung das Einfahren, das danach am Ende sprang (FALLEN 2, 12.12.2026)
  els.forEach(function(el){ if(el.classList.contains("sh-in")) el.classList.remove("sh-in"); });
  var dur = o.dur==null ? KBT : o.dur; if(reduceMotion) dur = 0;
  // Listen, die kürzer werden: unten verlängern, bis die Tastatur angekommen ist; stand sie am Ende, Inhalt mit hochfahren
  if(dur) sc.forEach(function(s, i){ var d = h0[i] - s.clientHeight; if(d < 1) return; var k = els.map(kbLay).join(), mb = s.style.marginBottom, pb = s.style.paddingBottom, cpb = parseFloat(getComputedStyle(s).paddingBottom) || 0;
    s.style.marginBottom = (-d)+"px"; if(end[i]){ s.style.paddingBottom = (cpb + d)+"px"; s.scrollTop = s.scrollHeight; }
    if(els.map(kbLay).join()!==k || s.clientHeight < h0[i] - 1){ s.style.marginBottom = mb; s.style.paddingBottom = pb; if(end[i]) s.scrollTop = s.scrollHeight; return; }   // lässt sich nicht verlängern (keine flexible Höhe): wie es ist
    late.push(function(){ var st = s.scrollTop; s.style.marginBottom = mb; s.style.paddingBottom = pb; s.scrollTop = st; }); });
  else sc.forEach(function(s, i){ if(end[i]) s.scrollTop = s.scrollHeight; });
  var r1 = all.map(function(el){ return el.getBoundingClientRect().top; });
  void b.offsetHeight; kbNow(now, false);
  if(!dur){ late.forEach(function(f){ f(); }); return true; }
  KBRUN.late = KBRUN.late.concat(late); KBRUN.els = now; KBRUN.n++;
  var d = all.map(function(el, i){ return r0[i] - r1[i]; });
  all.forEach(function(el, i){ var di = d[i]; for(var p = el.parentElement; p; p = p.parentElement){ var j = all.indexOf(p); if(j > -1){ di -= d[j]; break; } }
    if(Math.abs(di) < 1 || !el.animate) return;
    var base = getComputedStyle(el).transform; base = base==="none" ? "" : " "+base;
    el._kbA = el.animate([{transform:"translate3d(0,"+di.toFixed(1)+"px,0)"+base}, {transform:"translate3d(0,0,0)"+base}], {duration:dur, easing:KBEASE});
    var a = el._kbA; a.onfinish = a.oncancel = function(){ if(el._kbA===a) el._kbA = null; }; });
  KBRUN.t = setTimeout(kbRunLate, dur + 30);
  return true; }
/* Tastatur: alles am sichtbaren Bereich ausrichten und das aktive Feld im Blick halten */
var KBSHUT = false;   // Tastatur geht gerade zu (Feld verlassen)
var KBPRED = /iP(hone|ad|od)/.test(navigator.userAgent) || (navigator.platform==="MacIntel" && navigator.maxTouchPoints > 1), KBVH = [0, 0], VVBASE = [0, 0];
// erwartete sichtbare Höhe bei offener Tastatur: vom letzten Öffnen, sonst vorsichtig geschätzt (lieber zu klein als zu groß)
var KBFLOAT = "#jpMenu, .addmenu, .tripmenu";
function kbPredH(){ var q = innerWidth > innerHeight ? 1 : 0; return KBVH[q] || Math.round(innerHeight * (q ? 0.4 : 0.5)); }
/* Inhalt eines Bereichs mit offener Tastatur ändern (Tippen filtert Treffer, Auswahl ändert Chips): Bereich nie kleiner werden lassen,
   sonst wandert das aktive Feld bei jedem Buchstaben nach unten (unten angedockt, Ferdinand 09.12.2026 „Neue Gruppe springt“). Die Höhe bleibt
   als min-height stehen, bis die Tastatur zugeht – das Zurücksetzen läuft im selben Schritt wie sh-kb (updNow), also gleitet es mit (kbFlip). */
function kbHold(el, fn){ var c = el && el.closest && el.closest(".pop-card.sh-kb,.sh-card.sh-kb"), h = c ? c.offsetHeight : 0; fn();
  if(c && c.isConnected && document.body.classList.contains("kb") && c.offsetHeight < h - 1){ c.style.minHeight = h+"px"; c.dataset.kbhold = "1"; } }
// Die App-Seite selbst scrollt nie. Schiebt iOS sie für die Tastatur hoch, sofort zurück – sonst rutschen Leiste und Köpfe aus dem Bild.
// Ausnahme KBFREE: Wechselt die Tastatur bei offenem Feld die Höhe (Emoji), scrollt iOS die Seite selbst ein Stück, um das Feld zu zeigen.
// Sofort zurücksetzen hieße gegen die laufende iOS-Bewegung arbeiten → iOS setzt neu an, die Seite schaukelt (?kbdiag IMG_3390:
// sY kurz 4–5, vT 11/16/5/11/8/14/4/5/0). Dann iOS ausrollen lassen; danach übernimmt der Chat die Lage ohne sichtbaren Rücksprung (chKbAdopt, seit v960 bleibt die Seite im Chat bis zum Schließen verschoben).
var KBRS = {n:0, v:0};
window.addEventListener("scroll", function(){ if(window.scrollY > 0 || window.pageYOffset > 0){ if(Date.now() < KBFREE) return; KBRS.n++; KBRS.v = window.scrollY; window.scrollTo(0, 0); } }, {passive:true});
function isTypeField(el){ if(!el || !el.tagName) return false; var tg = el.tagName; if(tg==="TEXTAREA" || tg==="SELECT") return true; if(tg!=="INPUT") return false; return !/^(checkbox|radio|button|submit|range|file|color|hidden)$/.test(el.type); }
/* Fokus ohne Fingertipp (BEWEGUNG.md Block 2 Nr. 7, FALLEN 5; Ferdinand 10.12.2026 „geht auf, dann zu weit nach oben und wieder runter“):
   iOS öffnet die Tastatur nur, wenn das Feld im selben Schritt wie ein Tippen/Klick/Tastendruck den Fokus bekommt. Ein Fokus per Zeitgeber
   (z. B. nach dem Einfahren eines Bereichs) bringt keine Tastatur – die App hob aber schon für die vorhergesagte Tastatur an (kbPin, Chat)
   und senkte wieder. Darum am iPhone/iPad: Fokus ohne Fingertipp bei geschlossener Tastatur sofort zurücknehmen, bevor irgendwer reagiert.
   Ist die Tastatur schon offen (Neuzeichnen, nächstes Feld), bleibt der Fokus. Am Rechner bleibt alles wie gebaut. */
var KBG = 0, KBUP = 0;   // KBG: läuft gerade ein Tippen/Klick/Tastendruck; KBUP: Zeitpunkt, bis zu dem die Tastatur noch offen sein kann
["touchstart", "touchend", "pointerdown", "pointerup", "mousedown", "mouseup", "click", "keydown"].forEach(function(t){
  window.addEventListener(t, function(){ KBG++; setTimeout(function(){ KBG--; }, 0); }, {capture:true, passive:true}); });
/* Fokus im selben Tipp, der einen Bereich von unten öffnet (z. B. Gemerkt › + „Ort merken“, 12.12.2026, Ferdinand „springt hin und her“):
   iOS öffnet dann die Tastatur mitten ins Einfahren – der Bereich wächst für sie, während er noch fährt, und springt am Ende der Fahrt.
   Gilt als Fokus ohne Fingertipp, außer der Finger lag auf dem Feld selbst (bzw. seinem label). */
var KBTGT = null;
window.addEventListener("pointerdown", function(e){ KBTGT = e.target; }, {capture:true, passive:true});
window.addEventListener("touchstart", function(e){ KBTGT = e.target; }, {capture:true, passive:true});
function kbOpening(el){ var c = el.closest && el.closest(".sh-in"); if(!c || !c.getAnimations) return false;
  var t = KBTGT, lb = el.closest("label"); if(t && t.nodeType===1 && (t===el || el.contains(t) || (lb && lb.contains(t)))) return false;
  return c.getAnimations().some(function(a){ return a.playState!=="finished"; }); }
function kbAutoFocus(el){ var b = document.body; if(!KBPRED || b.classList.contains("kb") || b.classList.contains("chkb")) return false;
  return !!((!KBG && Date.now() > KBUP) || kbOpening(el)); }
window.addEventListener("focusin", function(e){ var el = e.target; if(!isTypeField(el)) return;
  if(kbAutoFocus(el)){ e.stopImmediatePropagation(); try { el.blur(); } catch(x){} return; }
  KBUP = 1e15; }, true);
window.addEventListener("focusout", function(){ setTimeout(function(){ if(!isTypeField(document.activeElement) && KBUP > Date.now() + 864e5) KBUP = Date.now() + 600; }, 0); }, true);
function scrollParent(el){ for(var n = el.parentElement; n && n!==document.body; n = n.parentElement){ var oy = getComputedStyle(n).overflowY; if((oy==="auto" || oy==="scroll") && n.scrollHeight > n.clientHeight) return n; } return null; }
/* feste Kopf-/Fußleisten (position:sticky) im Scrollbereich – sie verdecken oben/unten einen Streifen (z. B. „Abbrechen · Reise anlegen“) */
function stickyInsets(c, el){ var r = {top:0, bot:0};
  [].forEach.call(c.querySelectorAll("*"), function(n){ if(n.contains(el) || !n.offsetHeight) return; var cs = getComputedStyle(n); if(cs.position!=="sticky") return;
    if(cs.bottom!=="auto") r.bot = Math.max(r.bot, n.offsetHeight); else if(cs.top!=="auto") r.top = Math.max(r.top, n.offsetHeight); });
  return r; }
function ensureVis(el){
  if(!el || !document.contains(el)) return;
  var vv = window.visualViewport, vt = vv ? vv.offsetTop : 0, vb = vv ? vv.offsetTop + vv.height : window.innerHeight;
  var c = scrollParent(el); if(!c) return;
  var si = stickyInsets(c, el), cr = c.getBoundingClientRect(), top = Math.max(cr.top + si.top, vt) + 12, bot = Math.min(cr.bottom - si.bot, vb) - 12, er = el.getBoundingClientRect();
  if(er.top >= top && er.bottom <= bot) return;
  var want = (er.top + Math.min(er.height, 140)/2) - (top + Math.min(bot-top, 400)/2), to = c.scrollTop + want;
  if(c.scrollTo && !(window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches)) c.scrollTo({top:to, behavior:"smooth"}); else c.scrollTop = to;
}
(function(){ var vv = window.visualViewport, de = document.documentElement, body = document.body;
  /* Tastaturhöhe (gegen die volle Höhe ohne Tastatur, wie in updNow) */
  /* Bei offener Tastatur lässt iOS die ganze Seite verschieben, sobald man auf einer Fläche ohne eigenes Scrollen zieht (z. B. Umschaltleiste
     Suche · Gemerkt · Plan); sie federt zurück, und der Wächter „Seite scrollt nie“ setzt dagegen → Zittern (Ferdinand 09.12.2026, Punkte 1+2).
     Darum: mit Tastatur wird jedes Ziehen abgefangen, das kein Inhalt selbst scrollen kann. Listen scrollen weiter, Textfelder bleiben bedienbar. */
  var KBPAN = null;
  function kbPanOpen(){ return isTypeField(document.activeElement) && kbHNow() > 120; }
  function kbPanCan(t, dy, dx){ for(var n = t; n && n.nodeType===1 && n!==document.body; n = n.parentElement){ var cs = getComputedStyle(n), oy = cs.overflowY;
      // waagerechter Zug in einer seitlichen Leiste: immer nativ scrollen lassen (sonst zählt ein Pixel Höhen-Überstand als senkrechter Scrollbereich)
      if(Math.abs(dx) > Math.abs(dy) && cs.overflowX!=="visible" && cs.overflowX!=="hidden" && n.scrollWidth > n.clientWidth + 1) return true;
      if((oy==="auto" || oy==="scroll") && n.scrollHeight > n.clientHeight + 1){ if(dy > 0 ? n.scrollTop > 0 : n.scrollTop + n.clientHeight < n.scrollHeight - 1) return true; return false; }
      if(cs.overflowX!=="visible" && cs.overflowX!=="hidden" && n.scrollWidth > n.clientWidth + 1) return true; } // seitliche Leisten
    return false; }
  document.addEventListener("touchstart", function(e){ KBPAN = e.touches.length===1 && kbPanOpen() ? {x:e.touches[0].clientX, y:e.touches[0].clientY, t:e.target} : null; }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ if(!KBPAN || !e.cancelable || e.defaultPrevented) return; if(e.touches.length!==1){ KBPAN = null; return; }
    var t = KBPAN.t, dy = e.touches[0].clientY - KBPAN.y, dx = e.touches[0].clientX - KBPAN.x;
    // im Textfeld (Ferdinand 09.12.2026 19:28): senkrechtes Ziehen verschiebt die Ansicht nie; waagerecht bleibt frei (langen Text im Feld bewegen, Cursor)
    if(t && t.tagName==="INPUT" && Math.abs(dx) > Math.abs(dy)) return;
    if(!dy) return; if(!kbPanCan(t, dy, dx)) e.preventDefault(); }, {passive:false});
  function kbHNow(){ if(!vv) return 0; var q = innerWidth > innerHeight ? 1 : 0, base = isTypeField(document.activeElement) && VVBASE[q] ? VVBASE[q] : Math.max(VVBASE[q], vv.height); return Math.max(0, Math.max(window.innerHeight, base) - vv.height); }
  /* Was sich mit der Tastatur bewegt (für kbFlip): Bereiche/Karten, ihre festen Fußzeilen, angedockte Eingaben, schwebende Menüs, Reise-Suche */
  function kbEls(ae){ var L = [], add = function(n){ if(n && L.indexOf(n) < 0) L.push(n); }, tf = ae && isTypeField(ae) && ae.closest;
    document.querySelectorAll(".sh-card.sh-kb,.pop-card.sh-kb,.kbfl").forEach(add);
    document.querySelectorAll(".kbpin").forEach(function(ov){ add(ov._kbc); });
    if(tf){ add(shKbCard(ae)); add(ae.closest(KBFLOAT)); var ov = ae.closest(".pop,.acctpop,.supop,.cfpop"); if(ov){ var c = ae; while(c.parentElement && c.parentElement!==ov) c = c.parentElement; if(c.parentElement===ov) add(c); } }
    if(body.classList.contains("kb-dock") || (tf && ae.closest(".kbdock"))) document.querySelectorAll(".kbdock,.pv-panel,.pv-panel .pv-quick,.pv-panel .pv-in").forEach(add);   // ganz hoher Kommentarbereich (max-height) bewegt sich nicht selbst, nur Emoji-Reihe und Feld darin
    var tm = document.getElementById("tripMenu"); if(tm && !tm.hidden && tm.querySelector(".tm-q")) add(tm);
    L.slice().forEach(function(c){ c.querySelectorAll(".sh-foot,.pop-foot,.ai-foot,.jp-cmf,.tf-foot").forEach(add); });
    return L; }
  /* Abgleich: Endlage einmal setzen, sichtbare Bewegung per transform (kbFlip). Wird die Tastatur bei offener Eingabe HÖHER (Emoji/Genmoji):
     sofort an die Endlage – sonst läge das Feld kurz unter der neuen Tastatur und iOS schöbe die Seite selbst (Zittern, Regel 5b). Während eines
     Höhenwechsels folgt die Lage 0,5 s lang nicht den Zwischenwerten, mit denen iOS die Seite kurz selbst verschiebt (offsetTop, Regel 5c). */
  var VT = 0, KBP = {h:0, ae:null, hc:0, t:0};
  function kbSettle(){ var sy = window.scrollY || window.pageYOffset || 0; if(sy < 1) return; var L = kbEls(document.activeElement); window.scrollTo(0, 0); if(reduceMotion) return;
    L.forEach(function(el){ for(var p = el.parentElement; p; p = p.parentElement) if(L.indexOf(p) > -1) return; if(el.animate) el.animate([{transform:"translate3d(0,"+(-sy).toFixed(1)+"px,0)"}, {transform:"translate3d(0,0,0)"}], {duration:250, easing:KBEASE}); }); }
  /* Angedockte Eingabe (.kbdock: Foto-Kommentare, Story-Antwort) beim Emoji-Wechsel wie im Chat (Regel 5 Nr. 4, v960; Ferdinand 11.12.2026:
     „Feld springt beim Wechsel zwischen Emoji- und Text-Tastatur“). Vorher: Endlage sofort, iOS schob die Seite zusätzlich hoch (Feld schoss um die
     Verschiebung über), nach 680 ms setzte kbSettle die Seite zurück → Feld ging hoch, wartete, ging runter. Jetzt: iOS-Verschiebung MITNUTZEN –
     die App rechnet die erwartete Verschiebung gleich ein (gemerkt je Gerät/Modus in rp-dkkbp, sonst die des Chats), gleitet nur den Rest, gleicht
     bei Ruhe einmal an und setzt die Seite erst zurück, wenn die Tastatur zu ist (iOS nimmt seine Verschiebung dabei selbst zurück). */
  var DKP = {pend:0, pt:0, tl:0, room:1e9, dl:0, ht:0, lv:"", on:false};
  function dkKey(){ var q = innerWidth > innerHeight ? 1 : 0; return (matchMedia("(display-mode: standalone)").matches || navigator.standalone ? "a" : "b")+Math.round(innerWidth)+"x"+Math.round(VVBASE[q] || innerHeight); }
  function dkPanGet(){ try { var v = JSON.parse(localStorage.getItem("rp-dkkbp") || "{}")[dkKey()]; if(typeof v==="number") return v; } catch(e){} return typeof chPanGet==="function" ? chPanGet() : null; }
  function dkPanSave(v){ try { var o = JSON.parse(localStorage.getItem("rp-dkkbp") || "{}"); o[dkKey()] = Math.round(v); localStorage.setItem("rp-dkkbp", JSON.stringify(o)); } catch(e){} }
  function dkWait(ms){ clearTimeout(DKP.ht); var n = Date.now(); DKP.ht = setTimeout(dkAdopt, n + ms > DKP.dl ? Math.max(0, DKP.dl - n) : ms); }
  function dkAdopt(){ clearTimeout(DKP.ht); var p = DKP.pend; if(!p) return; DKP.pend = 0; var ae = document.activeElement;
    if(!vv || !(isTypeField(ae) && ae.closest && ae.closest(".kbdock"))) return;
    var t = Math.max(0, vv.offsetTop || 0);
    if(p===1 && !(DKP.room < 1e9 && t - DKP.pt >= DKP.room - 1)) dkPanSave(Math.max(0, t - DKP.pt));   // durch den Seitenrand begrenzt: nichts lernen
    if(KBDLOG) KBDLOG("dkadopt", " t"+Math.round(t)+" vt"+Math.round(VT));
    DKP.tl = t; if(Math.abs(t - VT) >= 1){ VT = t; kbFlip(kbEls(ae), updNow, {dur:250}); } }
  function dkChange(grow, kbh, now){ clearTimeout(KBP.t); KBFREE = now + 864e5;   // iOS verschiebt selbst: nicht zurücksetzen, bis die Tastatur zugeht
    if(grow){ var pg = dkPanGet(), inc = pg===null ? Math.round((kbh - KBP.h) * 0.77) : pg, q = innerWidth > innerHeight ? 1 : 0, se = document.scrollingElement || de;
      // Home-Bildschirm-App: iOS scrollt die Seite selbst und kann nur so weit, wie sie noch Platz hat (FALLEN 5, v978)
      var room = innerHeight < (VVBASE[q] || innerHeight) - 120 ? Math.max(0, se.scrollHeight - innerHeight - (window.scrollY || 0)) : 1e9;
      DKP.pend = 1; DKP.pt = DKP.tl; DKP.room = room; VT = DKP.pt + Math.min(inc, room);
      if(KBDLOG) KBDLOG("dkemoji", " p"+Math.round(VT)+(pg===null ? "?" : "")+(room < 1e9 ? " r"+Math.round(room) : "")); }
    else { DKP.pend = DKP.pend || 2; VT = vv ? Math.max(0, vv.offsetTop || 0) : 0; }
    DKP.dl = now + 1100; }
  function upd(){ var ae = document.activeElement, kbh = kbHNow(), open = kbh > 120 && isTypeField(ae), now = Date.now();
    var same = open && KBP.ae===ae && KBP.h > 120, grow = same && kbh > KBP.h + 1;
    var dock = open && !!(ae.closest && ae.closest(".kbdock"));
    if(same && dock && Math.abs(kbh - KBP.h) >= 1){ dkChange(grow, kbh, now); KBP.h = kbh; DKP.on = true; dkWait(DKP.pend===1 ? 300 : 160); kbFlip(kbEls(ae), updNow, {dur:KBT}); return; }
    if(dock && DKP.pend){ KBP.h = kbh; dkWait(DKP.pend===1 ? 300 : 160); return; }   // iOS verschiebt gerade: Feld fährt mit, erst bei Ruhe angleichen
    if(!dock && DKP.on){ DKP.on = false; DKP.pend = 0; clearTimeout(DKP.ht);   // Tastatur zu (oder anderes Feld): iOS nimmt seine Verschiebung selbst zurück, danach Seite gerade
      if(!open){ KBFREE = now + KBT + 60; setTimeout(function(){ if(!isTypeField(document.activeElement) && Date.now() >= KBFREE){ KBFREE = 0; if(window.scrollY > 0 || window.pageYOffset > 0) window.scrollTo(0, 0); } }, KBT + 80); } else KBFREE = 0; }
    if(dock){ DKP.on = true; }
    // wie im Chat (v938): iOS scrollt beim Höhenwechsel die Seite kurz selbst – nicht dagegen arbeiten (KBFREE), danach einmal weich zurück
    // Chat hat eigene Logik (chVV/chKbAdopt in 08-chat.js): hier nicht eingreifen – sonst setzt dieser Zeitgeber mitten im Ausgleich des
    // Chats die Seite zurück und KBFREE auf 0 → Feld zuckt (v955, Ferdinand 09.12. 17:43)
    if(same && Math.abs(kbh - KBP.h) >= 1 && !(ae.closest && ae.closest("#chView"))){ KBP.hc = now; KBFREE = Math.max(KBFREE, now + 650); clearTimeout(KBP.t); KBP.t = setTimeout(function(){ KBFREE = 0; kbSettle(); upd(); }, 680); }
    VT = same && KBP.hc && now - KBP.hc < 660 ? VT : (vv ? vv.offsetTop : 0);
    if(dock) DKP.tl = Math.max(0, VT);
    KBP.h = open ? kbh : 0; KBP.ae = open ? ae : null;
    kbFlip(kbEls(ae), updNow, {dur:grow ? 0 : KBT}); }
  function updNow(){
    if(vv){ de.style.setProperty("--vvh", vv.height+"px"); de.style.setProperty("--vvt", vv.offsetTop+"px"); }
    // Tastaturhöhe gegen die volle Höhe ohne Tastatur messen. Nicht nur innerHeight: iOS verkleinert innerHeight teils mit,
    // dann wäre die Differenz 0 und die Tastatur bliebe unerkannt. Grundwert = größte sichtbare Höhe ohne aktives Feld (je Ausrichtung);
    // nur wachsen lassen, sonst würde er beim Schließen (Feld schon weg, Tastatur noch da) zu klein.
    var ae = document.activeElement, q = innerWidth > innerHeight ? 1 : 0;
    if(vv && (!isTypeField(ae) || !VVBASE[q])) VVBASE[q] = Math.max(VVBASE[q], vv.height);
    var kbh = vv ? Math.max(0, Math.max(window.innerHeight, VVBASE[q]) - vv.height) : 0;
    var kb = kbh > 120 && isTypeField(ae);
    // Tastatur geht zu (Feld verlassen, kein neues): alles fährt SOFORT mit ihr nach unten, nicht erst, wenn sie ganz weg ist (Ferdinand 08.12.2026, allgemeine Regel)
    if(!(kbh > 120) || isTypeField(ae)) KBSHUT = false;
    var kbo = kbh > 120 && !KBSHUT;
    body.classList.toggle("kb", kb); de.style.setProperty("--kbh", (kb ? Math.max(0, kbh - VT) : 0)+"px");
    if(kb && vv) KBVH[innerWidth > innerHeight ? 1 : 0] = vv.height;   // für die Vorhersage beim nächsten Antippen
    // iOS schiebt die ganze Seite hoch, wenn das Feld sonst unter der Tastatur läge: dann rutschen die Hauptleiste und Köpfe aus dem Bild.
    // Die App-Seite selbst scrollt nie – also sofort zurück; Pop-ups und Chat sitzen ohnehin über der Tastatur.
    if(kbh > 120 && (window.scrollY > 0 || window.pageYOffset > 0) && Date.now() >= KBFREE) window.scrollTo(0, 0);
    document.querySelectorAll(".kbpin").forEach(function(ov){
      var card = ov._kbc;
      // Feld verlassen: festhalten, bis die Tastatur wirklich zu ist – dann Lage und Größe in EINER Bewegung zurück
      var open = kbo, inOv = ae && ov.contains(ae) && isTypeField(ae), other = ae && isTypeField(ae) && !inOv;
      if(!card || card.parentElement!==ov || other || (!inOv && !open)){ kbMove(ov, card, function(){ ov.classList.remove("kbpin"); }); return; }
      if(kb) kbPlace(ov, card, VT, vv ? vv.height : window.innerHeight);
    });
    // Bereich von unten mit aktivem Feld: Zustand hier (wieder) setzen, nicht nur beim Antippen. iOS fährt die Tastatur langsamer aus, als der
    // erste Abgleich nach dem Fokus kommt (320 ms) – der sah noch keine Tastatur, nahm sh-kb wieder weg, und danach fand die Schleife unten
    // die Fläche nicht mehr: Eingabe der KI blieb unter der Tastatur (Fehler 08.12.2026).
    var sha = kb && shKbCard(ae); if(sha) sha.classList.add("sh-kb");
    document.querySelectorAll(".sh-card.sh-kb,.pop-card.sh-kb").forEach(function(c){
      if(kb && c.contains(ae)) c.style.setProperty("--shkb", shKbH(c, kbh)+"px");
      else if(!kbo){ c.classList.remove("sh-kb"); c.style.removeProperty("--shkb"); if(c.dataset.kbhold){ c.style.minHeight = ""; delete c.dataset.kbhold; } } });   // zu, sobald die Tastatur zugeht (gleitet mit ihr)
    // Schwebende Menüs mit Textfeld (z. B. „Anderen Ort suchen“ in der Suche): Feld und Vorschläge immer über der Tastatur (Ferdinand 07.12.2026, allgemeine Regel)
    var fm = ae && isTypeField(ae) && ae.closest && ae.closest(KBFLOAT);
    if(kb && fm) kbFloat(fm, VT, vv ? vv.height : window.innerHeight);
    document.querySelectorAll(".kbfl").forEach(function(m){ if(m!==fm && !(kbo && m.contains(ae))) kbFloatOff(m); });
    if(!kbo && fm && !kb) kbFloatOff(fm);
    // Eingabebereiche, die unten an einer Vollbild-Ebene kleben (.kbdock, z. B. Kommentare in der Foto-Ansicht): Unterkante an die Tastatur
    var dk = ae && isTypeField(ae) && ae.closest && ae.closest(".kbdock");
    if(kb && dk){ body.classList.add("kb-dock"); de.style.setProperty("--dkkb", Math.max(0, kbh - VT)+"px"); }
    else if((!dk && !kbo) || (ae && isTypeField(ae) && !dk)){ body.classList.remove("kb-dock"); de.style.removeProperty("--dkkb"); }   // sobald die Tastatur zugeht
    // Kartenansicht (kvcap): das Blatt bleibt in seiner hohen Stufe, nur der Inhalt bekommt unten Platz für die Tastatur (--kvkb) – kein Sprung unter die Statusleiste
    var kvs = kb && body.classList.contains("kvcap") && !!(ae && ae.closest && ae.closest(".sheet"));
    body.classList.toggle("kb-sheet", kb && !kvs && !!(ae && ae.closest && ae.closest(".sheet")));
    var kvkb = kvs ? Math.max(0, Math.round(window.innerHeight - (typeof sheetLift==="function" ? sheetLift() : 0) - ((vv ? VT + vv.height : window.innerHeight)))) + "px" : "";
    if(kvkb || !kbo){ if(de.style.getPropertyValue("--kvkb")!==kvkb){ if(kvkb) de.style.setProperty("--kvkb", kvkb); else de.style.removeProperty("--kvkb"); } }
    if(kb) setTimeout(function(){ ensureVis(document.activeElement); }, 60);
  }
  // Bereich von unten (angedockt), in dem ein Feld liegt – gleiche Auswahl beim Antippen (kbPin) und bei jedem Abgleich (upd)
  function shKbCard(el){ var ov = el && el.closest && el.closest(".pop,.acctpop,.supop,.cfpop"); if(!ov || !isTypeField(el)) return null;
    return (ov.classList.contains("sh-on") && el.closest(".sh-card")) || el.closest(".pop > .pop-card:has(> .pop-head),#aiPop > .ai-chat,.bupop > .ag-card"); }
  /* Wie weit die Fläche innen wachsen muss: von ihrer Unterkante (= Unterkante der Ebene) bis zur Unterkante des sichtbaren Bereichs. Gemessen statt
     angenommen: verkleinert iOS die Seite für die Tastatur selbst (fixe Ebenen enden dann schon über ihr), braucht es nichts mehr; sonst Tastaturhöhe
     abzüglich Verschiebung (offsetTop). */
  function shKbH(c, kbh){ var vt = VT, vb = vt + (vv ? vv.height : window.innerHeight), p = c.parentElement, est = Math.max(0, kbh - vt);
    if(!p) return est; var b = p.getBoundingClientRect().bottom - (parseFloat(getComputedStyle(p).paddingBottom) || 0);
    return Math.round(Math.max(0, Math.min(est, b - vb))); }
  if(vv){ vv.addEventListener("resize", upd); vv.addEventListener("scroll", upd);
    // Emoji-Wechsel meldet iOS nicht immer per Ereignis (wie im Chat, v374): solange in einer angedockten Eingabe getippt wird, alle 200 ms nachsehen
    setInterval(function(){ if(!DKP.on || DKP.pend) return; var k = Math.round(vv.height)+"/"+Math.round(vv.offsetTop); if(k===DKP.lv) return; DKP.lv = k; upd(); }, 200); }
  var satEl = null;
  function safeTop(){ if(!satEl){ satEl = document.createElement("div"); satEl.style.cssText = "position:fixed;top:0;left:0;width:0;height:env(safe-area-inset-top,0px);visibility:hidden;pointer-events:none"; body.appendChild(satEl); } return satEl.offsetHeight; }
  /* Schwebendes Menü (position:fixed, oben am Knopf) bei offener Tastatur: passt es an seiner Stelle über die Tastatur, bleibt es;
     sonst rückt es nach oben (höchstens bis unter die Statusleiste) und scrollt innen. Wächst der Inhalt (Vorschläge kommen), wird neu gerechnet. */
  function kbFloat(m, vt, vh){
    // Reise-Menü als Bereich von unten: Lage bei Tastatur regelt CSS (Suche fährt nach oben, Unterkante an der Tastatur, --kbh)
    if(m.id==="tripMenu" && body.classList.contains("k2e")) return;
    // Bereiche von unten mit Suchfeld (Ankunft teilen): Unterkante an der Tastatur per CSS (--kbh), kbFlip lässt sie gleiten
    if(m.classList.contains("lm-sheet")) return;
    if(!m.classList.contains("kbfl")){ m.classList.add("kbfl"); m.dataset.kbt0 = parseFloat(m.style.top) || m.getBoundingClientRect().top;
      if(window.ResizeObserver && !m._kbro){ m._kbro = new ResizeObserver(function(){ if(m.classList.contains("kbfl")) upd(); }); m._kbro.observe(m.firstElementChild || m); [].forEach.call(m.children, function(c){ m._kbro.observe(c); }); } }
    var t0 = +m.dataset.kbt0, bot = vt + vh - 10, minT = vt + safeTop() + 8, h0 = m.offsetHeight;
    m.style.maxHeight = ""; var need = m.scrollHeight;
    var top = Math.max(minT, Math.min(t0, bot - need)); m.style.top = Math.round(top)+"px"; m.style.maxHeight = Math.max(120, Math.round(bot - top))+"px"; m.style.overflowY = "auto";
    // Platz reicht nicht: Feld nach oben ins Menü holen, damit darunter möglichst viele Vorschläge sichtbar sind
    var f = document.activeElement; if(f && m.contains(f) && m.scrollHeight > m.clientHeight + 1){ var fr = f.getBoundingClientRect(), mr = m.getBoundingClientRect(), want = fr.top - mr.top - 8; if(Math.abs(want) > 2) m.scrollTop += want; }
    // wird das Menü kürzer: bis die Tastatur angekommen ist in alter Höhe lassen (unten läge sonst kurz eine Lücke über der fahrenden Tastatur)
    var mh = m.style.maxHeight; if(KBLATE && m.offsetHeight < h0 - 1){ var ext = h0+"px"; m.style.maxHeight = ext; kbLate(function(){ if(m.style.maxHeight===ext) m.style.maxHeight = mh; }); }
  }
  function kbFloatOff(m){ if(!m.classList.contains("kbfl")) return; m.classList.remove("kbfl"); if(m.dataset.kbt0) m.style.top = Math.round(+m.dataset.kbt0)+"px"; m.style.maxHeight = ""; m.style.overflowY = ""; delete m.dataset.kbt0; }
  // Karte an die neue Stelle: die sichtbare Bewegung macht kbFlip (transform, Tastatur-Tempo)
  function kbMove(ov, card, change){ change(); }
  /* Karte bei offener Tastatur platzieren. Alles in BILDSCHIRM-Koordinaten des sichtbaren Bereichs (visualViewport):
     iOS verschiebt die Seite beim Fokus oft um offsetTop nach oben – die Karte wird um genau diesen Betrag gegengerechnet.
     Regel: passt die Karte an ihrer bisherigen Stelle über die Tastatur, bleibt sie dort. Sonst sitzt ihre Unterkante knapp über
     der Tastatur und sie wächst nach oben, höchstens bis unter die Statusleiste; was dann nicht passt, scrollt innen. */
  function kbPlace(ov, card, vt, vh){
    var top0 = +ov.dataset.pin0 || 0, bot = vh - 10, need = card.scrollHeight + card.offsetHeight - card.clientHeight, minS = safeTop() + 8;
    var S = top0 + need <= bot ? top0 : Math.max(minS, Math.min(top0, bot - need));
    var pint = Math.round(S + vt), pmax = Math.max(80, Math.round(bot - S));
    if(Math.abs(pint - (parseFloat(ov.style.getPropertyValue("--pint")) || 0)) > 1 || Math.abs(pmax - (parseFloat(ov.style.getPropertyValue("--pmax")) || 0)) > 1){
      var h0 = card.offsetHeight; ov.style.setProperty("--pint", pint+"px"); ov.style.setProperty("--pmax", pmax+"px");
      // Karte wird kürzer: bis die Tastatur angekommen ist in alter Höhe lassen (keine Lücke über der fahrenden Tastatur)
      if(KBLATE && card.offsetHeight < h0 - 1){ var ext = h0+"px"; ov.style.setProperty("--pmax", ext); kbLate(function(){ if(ov.style.getPropertyValue("--pmax")===ext) ov.style.setProperty("--pmax", pmax+"px"); }); } }
    return pmax;
  }
  // Pop-up beim Antippen eines Felds an seiner jetzigen Stelle festhalten, damit es beim Öffnen der Tastatur nicht springt
  function kbPin(el){
    // angedockter Eingabebereich außerhalb der Pop-ups: schon beim Antippen über die (vorhergesagte) Tastatur, damit iOS nichts verschieben muss
    if(el.closest && el.closest(".kbdock")){ if(!body.classList.contains("kb-dock")){ body.classList.add("kb-dock");
      de.style.setProperty("--dkkb", (KBPRED && !body.classList.contains("kb") ? Math.max(0, window.innerHeight - kbPredH()) : 0)+"px"); } return; }
    var fm = el.closest && el.closest(KBFLOAT); if(fm){ if(KBPRED && !body.classList.contains("kb")) kbFloat(fm, 0, kbPredH()); return; }
    var ov = el.closest && el.closest(".pop,.acctpop,.supop,.cfpop"); if(!ov || ov.classList.contains("kbpin")) return;
    // Bereich von unten: bleibt angedockt, wächst nur um die (vorhergesagte) Tastaturhöhe – kein Hochspringen der ganzen Fläche
    var shc = shKbCard(el); if(shc){ shc.classList.add("sh-kb");
      if(KBPRED && !body.classList.contains("kb")) shc.style.setProperty("--shkb", Math.max(0, window.innerHeight - kbPredH())+"px"); return; }
    var card = el; while(card.parentElement && card.parentElement!==ov) card = card.parentElement; if(card.parentElement!==ov) return;
    var t = card.offsetTop;   // ohne laufende Einblend-Animation (transform)
    var vt = vv ? vv.offsetTop : 0, vh = vv ? vv.height : window.innerHeight;
    t = Math.max(0, Math.round(t)); ov.dataset.pin0 = t - vt; ov._kbc = card;
    ov.style.setProperty("--pint", t+"px"); ov.style.setProperty("--pmax", Math.max(80, Math.round(vh - (t - vt) - 10))+"px"); ov.classList.add("kbpin");
    // iOS: Tastatur kommt gleich. Karte schon jetzt dorthin, wo sie mit Tastatur hingehört – dann ist das Feld frei und iOS muss
    // die Seite nicht verschieben (das war der Doppelsprung). Höhe aus dem letzten Öffnen, sonst geschätzt; korrigiert wird beim echten resize.
    if(KBPRED && !body.classList.contains("kb")){
      var pmax = kbPlace(ov, card, vt, kbPredH());
      // Feld innerhalb der Karte gleich in den künftig sichtbaren Teil scrollen (Abstände relativ zur Karte, Animation egal)
      var rel = el.getBoundingClientRect().top - card.getBoundingClientRect().top, fh = Math.min(el.offsetHeight, 140);
      var si = stickyInsets(card, el), lo = pmax - 16 - si.bot, hi = 8 + si.top;
      if(rel + fh > lo) card.scrollTop += rel + fh - lo; else if(rel < hi) card.scrollTop += rel - hi; } }
  document.addEventListener("focusin", function(e){ if(!isTypeField(e.target)) return; KBSHUT = false; var el = e.target; kbFlip(kbEls(el), function(){ kbPin(el); }); setTimeout(function(){ upd(); ensureVis(el); }, 320); setTimeout(function(){ ensureVis(el); }, 700); });
  // Feld verlassen: steht danach kein Feld im Fokus (auch nicht beim Wechsel zum nächsten), geht die Tastatur zu – gleich mitfahren
  document.addEventListener("focusout", function(){ setTimeout(function(){ if(!isTypeField(document.activeElement)){ KBSHUT = true; } upd(); }, 0); });
  upd(); })();
/* Felder auf der Anmeldeseite und die Chat-Eingabe selbst fokussieren, ohne dass iOS die Seite verschiebt. Gemessen am iPhone
   (?kbdiag): beim Wechsel E-Mail → Passwort schob iOS die Seite um 48 pt hoch (innerHeight 714→666, offsetTop 48) und 30 ms später
   zurück, obwohl das Feld frei über der Tastatur lag – das war das Springen. Die Lage stimmt hier schon von selbst
   (Anmeldung: Karte oben; Chat: Eingabe über der Tastatur), also braucht es das Verschieben nicht. */
(function(){ var sx = 0, sy = 0, moved = false;
  // auch Textfelder in Pop-ups: deren Lage regelt kbPin/kbPlace (Karte knapp über der Tastatur), iOS muss nichts verschieben.
  // Nur Texteingaben – Auswahl- und Datumsfelder öffnen ihren iOS-Wähler nur beim echten Antippen.
  function textish(el){ return el.tagName==="TEXTAREA" || (el.tagName==="INPUT" && !/^(date|time|datetime-local|month|week|color|range|file|checkbox|radio|button|submit|hidden)$/.test(el.type)); }
  function mine(el){ return !!(el && isTypeField(el) && textish(el) && !el.disabled && !el.readOnly && (el.id==="chIn" || el.id==="chNewIn" || el.classList.contains("ch-sin") || el.id==="chsIn" || (el.closest && el.closest("#gate, .pop, .acctpop, .supop, .kbdock, #jpMenu, .addmenu, .tripmenu")) || (el.closest && el.closest("#sheet") && document.body.classList.contains("kvcap")))); }
  document.addEventListener("touchstart", function(e){ var t = e.touches[0]; sx = t.clientX; sy = t.clientY; moved = false; }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ var t = e.touches[0]; if(Math.abs(t.clientX - sx) > 10 || Math.abs(t.clientY - sy) > 10) moved = true; }, {passive:true, capture:true});
  document.addEventListener("touchend", function(e){ var el = e.target;
    if(moved || e.touches.length || !mine(el) || document.activeElement===el) return;   // schon aktiv: normal (Cursor setzen, Text markieren)
    e.preventDefault(); try { el.focus({preventScroll:true}); } catch(x){ el.focus(); } }, {passive:false, capture:true});
})();
/* Diagnose für echte iPhones: mit ?kbdiag in der Adresse zeigt die App oben links, was iOS beim Tippen meldet (Zeit seit Fokus,
   Fensterhöhe, sichtbare Höhe/Oberkante, Seiten-Scroll, Lage des aktiven Felds). Nur zum Fehlersuchen. */
if(/[?&]kbdiag/.test(location.search) || (function(){ try { return !!localStorage.getItem("rp-kbdiag"); } catch(e){ return false; } })()) (function(){ var vv = window.visualViewport, box = document.createElement("pre"), L = [], f0 = Date.now();
  box.style.cssText = "position:fixed;left:4px;top:calc(env(safe-area-inset-top,0px) + 64px);z-index:99999;margin:0;padding:4px 6px;max-width:72vw;font:10px/1.25 ui-monospace,Menlo,monospace;color:#fff;background:rgba(0,0,0,.72);border-radius:6px;pointer-events:none;white-space:pre";
  document.body.appendChild(box);
  function log(ev, x){ var ae = document.activeElement, r = ae && ae!==document.body && ae.getBoundingClientRect ? ae.getBoundingClientRect() : null, vt = vv ? vv.offsetTop : 0;
    if(ev==="focusin") f0 = Date.now();
    L.push(((Date.now() - f0)+"").padStart(5)+" "+ev.padEnd(8)+" iH"+innerHeight+" vH"+(vv ? Math.round(vv.height) : "-")+" vT"+Math.round(vt)+" sY"+Math.round(scrollY)+(r ? " f"+Math.round(r.top - vt)+"–"+Math.round(r.bottom - vt) : "")+(document.body.classList.contains("chkb") ? " c"+(document.documentElement.style.getPropertyValue("--chtop") || "-").replace("px","")+(typeof CHKB!=="undefined" && CHKB.rs ? " R"+CHKB.rs+"/"+Math.round(CHKB.rsv) : "") : "")+(KBRS.n ? " W"+KBRS.n+"/"+Math.round(KBRS.v) : "")+(Date.now() < KBFREE ? " F" : "")+(x || ""));
    if(L.length > 18) L.shift(); box.textContent = L.join("\n"); }
  KBDLOG = log;
  ["focusin", "focusout"].forEach(function(n){ document.addEventListener(n, function(){ log(n); }, true); });
  window.addEventListener("scroll", function(){ log("wscroll"); }, {passive:true});
  document.addEventListener("scroll", function(e){ if(e.target && e.target.id==="chView") log("chscr"); }, true);
  if(vv){ vv.addEventListener("resize", function(){ log("vresize"); }); vv.addEventListener("scroll", function(){ log("vscroll"); }); }
  window.addEventListener("resize", function(){ log("wresize"); });
  // ändert sich die sichtbare Höhe ohne Ereignis (z. B. Wechsel auf die Emoji-Tastatur), erscheint eine Zeile „poll“
  var lk = ""; setInterval(function(){ if(!vv) return; var k = Math.round(vv.height)+"/"+Math.round(vv.offsetTop)+"/"+innerHeight; if(k!==lk){ if(lk) log("poll"); lk = k; } }, 250);
  log("start"); })();
/* Unteransichten im Konto-Fenster (z. B. Follower → Leute suchen): × und Tipp daneben führen zur Ansicht zurück, aus der sie geöffnet wurden */
var ACCSTK = [];
var ACCSC = {};   // Scrollstelle je Konto-Seite, solange eine Unterseite/Ansicht darüber liegt
function accGo(v){ if(v==="s-off") ACCOFF = null; if(v==="s-muell") MUELL = null; if(v==="s-geraet") ACCDEV = null; if(v==="s-fbin") FBIN = null; if(v==="s-repin") REPIN = null; if(v==="s-fb" && FB.ok) FB.msg = ""; if(accIsPg(accView) && v!==accView){ var pc = $("acctPop").querySelector(":scope > .ag-pg"); ACCSC[accView] = pc ? pc.scrollTop : 0; } if(ACCSTK.length && ACCSTK[ACCSTK.length-1]===v) ACCSTK.pop(); else if(v!==accView && !$("acctPop").hidden) ACCSTK.push(accView); accView = v; }
function accBack(){ if(!ACCSTK.length){ closeSettings(); return; } accView = ACCSTK.pop(); unameMsg = ""; openSettings(); }
function closeSettings(){ var el = $("acctPop");
  // Konto-Seite fährt nach rechts weg (Kopie, damit die echte Ebene sofort frei ist)
  if(!el.hidden && el.classList.contains("acpg") && !reduceMotion){ var gh = accGhost(el, "over"); void gh.offsetWidth; gh.classList.add("out"); var rm = function(){ gh.remove(); }; gh.addEventListener("transitionend", function(e){ if(e.target===gh) rm(); }); setTimeout(rm, 1500); }
  ACCSTK = []; ACCSC = {}; accView = "main"; unameMsg = ""; el.hidden = true; el.classList.remove("acpg", "acpg-sub"); if($("tripPop").hidden) document.body.classList.remove("glass"); }
function refreshSettings(){
  if($("acctPop").hidden) return;
  var ae = document.activeElement;
  if(ae && ae.id==="fbTxt"){ FB.txt = ae.value; return; }   // nicht beim Schreiben neu zeichnen
  if(ae && (ae.id==="frQ" || ae.id==="unIn")){ renderFrRes(); var um = $("unMsg"); if(um && unameMsg) um.textContent = unameMsg; return; }
  openSettings();
}
/* Anmeldefenster vor der App */
/* Anmeldeseite (Entwurf N „Flugbahn + Ortskarte“, 08.12.2026; löst Entwurf E ab): oben sanfter Verlauf in den Logo-Farben mit
   Stadtplan-Linien, darauf Flugstrecke mit Reisebildern, Freunden, Bewertung („Must Have“) und einer empfohlenen Ortskarte; Logo mittig,
   Felder als Insel. Beim Antippen eines Felds BLEIBT das Bild stehen und wird nur so weit kleiner (#gate.gi-kb, --gi-kbart), dass
   Felder und Knopf über der Tastatur liegen; alles fährt gleichzeitig mit der Tastatur. */
var SPLOGO = "<svg viewBox=\"0 0 1024 1024\" aria-hidden=\"true\"><defs><linearGradient id=\"lgO\" x1=\"0\" y1=\"1\" x2=\"1\" y2=\"0\"><stop offset=\"0\" stop-color=\"#6FAE8B\"/><stop offset=\"1\" stop-color=\"#6F93CC\"/></linearGradient></defs><rect width=\"1024\" height=\"1024\" fill=\"url(#lgO)\"/><path d=\"M512 190c-160 0-285 122-285 278 0 196 285 386 285 386s285-190 285-386c0-156-125-278-285-278z\" fill=\"#fff\"/><path d=\"M372 470 660 345 560 620 505 510Z\" fill=\"#6F9DB5\"/><path d=\"M505 510 660 345\" fill=\"none\" stroke=\"#fff\" stroke-width=\"22\" stroke-linecap=\"round\"/></svg>";   // App-Logo (Startbild, Ladeanzeige, Anmeldung) – beim neuen Logo nur hier tauschen
var GI_IC = {mail:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"3\" y=\"5.5\" width=\"18\" height=\"13\" rx=\"3\"/><path d=\"M4 7.5l8 6 8-6\"/></svg>",
  lock:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"5\" y=\"10.5\" width=\"14\" height=\"10\" rx=\"2.5\"/><path d=\"M8 10.5V8a4 4 0 018 0v2.5\"/></svg>"};
var GI_SC = {
  // gezeichnete Reisebilder (Küste am Abend, Bergsee, Altstadt) – keine echten Fotos vor der Anmeldung
  kueste:"<rect width=\"390\" height=\"600\" fill=\"url(#giSky)\"/><circle cx=\"268\" cy=\"300\" r=\"110\" fill=\"url(#giSun)\"/><circle cx=\"268\" cy=\"300\" r=\"26\" fill=\"#FFF1DA\"/>"+
    "<path d=\"M0 300 C60 270 110 262 160 285 S260 270 390 292 V340 H0z\" fill=\"#A9A3B8\" opacity=\".55\"/><rect y=\"330\" width=\"390\" height=\"270\" fill=\"url(#giSea)\"/>"+
    "<path d=\"M200 335 h140 M220 350 h100 M240 368 h60\" stroke=\"#FCE3C6\" stroke-width=\"3\" opacity=\".6\" stroke-linecap=\"round\"/>"+
    "<path d=\"M-10 600 V410 C30 390 60 380 95 372 L120 360 L150 372 C180 380 200 400 215 430 C230 470 220 540 250 600z\" fill=\"#6F7E6A\"/>"+
    "<g fill=\"#F4ECE2\"><rect x=\"40\" y=\"380\" width=\"22\" height=\"20\" rx=\"2\"/><rect x=\"66\" y=\"372\" width=\"18\" height=\"28\" rx=\"2\"/><rect x=\"90\" y=\"368\" width=\"26\" height=\"22\" rx=\"2\"/><rect x=\"120\" y=\"376\" width=\"20\" height=\"24\" rx=\"2\"/><rect x=\"58\" y=\"404\" width=\"30\" height=\"22\" rx=\"2\"/><rect x=\"96\" y=\"398\" width=\"22\" height=\"26\" rx=\"2\"/><rect x=\"140\" y=\"400\" width=\"24\" height=\"22\" rx=\"2\"/></g>"+
    "<g fill=\"#D69189\"><path d=\"M38 380 l13-9 13 9z\"/><path d=\"M88 368 l15-10 15 10z\"/><path d=\"M56 404 l17-10 17 10z\"/><path d=\"M138 400 l14-9 14 9z\"/></g>"+
    "<rect x=\"104\" y=\"330\" width=\"8\" height=\"40\" fill=\"#EDE4D8\"/><path d=\"M100 332 l8-14 8 14z\" fill=\"#D8A06C\"/>",
  berg:"<rect width=\"390\" height=\"600\" fill=\"url(#giBs)\"/><ellipse cx=\"90\" cy=\"120\" rx=\"60\" ry=\"16\" fill=\"#fff\" opacity=\".7\"/><ellipse cx=\"290\" cy=\"80\" rx=\"46\" ry=\"12\" fill=\"#fff\" opacity=\".6\"/>"+
    "<path d=\"M-20 400 L90 190 L150 290 L230 150 L330 320 L410 240 V420 H-20z\" fill=\"#9AA7B8\"/><path d=\"M90 190 l-24 46 20-8 12 14 14-12 10 6z M230 150 l-28 50 22-10 14 16 16-14 14 8z\" fill=\"#fff\" opacity=\".92\"/>"+
    "<path d=\"M-20 420 C60 370 120 380 190 400 S320 370 410 400 V440 H-20z\" fill=\"#6E9478\"/><rect y=\"430\" width=\"390\" height=\"170\" fill=\"url(#giBl)\"/>"+
    "<path d=\"M60 470 h120 M210 500 h110 M100 530 h80\" stroke=\"#fff\" stroke-width=\"3\" opacity=\".35\" stroke-linecap=\"round\"/>"+
    "<g fill=\"#4E7358\"><path d=\"M40 430 l14-40 14 40z\"/><path d=\"M70 432 l12-34 12 34z\"/><path d=\"M320 426 l14-42 14 42z\"/><path d=\"M348 430 l11-32 11 32z\"/></g>",
  stadt:"<rect width=\"390\" height=\"600\" fill=\"url(#giCs)\"/><circle cx=\"200\" cy=\"250\" r=\"44\" fill=\"#FFF1DA\" opacity=\".9\"/>"+
    "<path d=\"M0 600 V200 L120 250 V600z\" fill=\"#E7C9A8\"/><path d=\"M390 600 V170 L260 240 V600z\" fill=\"#D9A98F\"/><path d=\"M120 600 V300 L175 320 V600z\" fill=\"#EAD9C2\"/><path d=\"M260 600 V290 L210 315 V600z\" fill=\"#C8B1C4\"/>"+
    "<g fill=\"#7C8FA8\" opacity=\".85\"><rect x=\"24\" y=\"270\" width=\"26\" height=\"40\" rx=\"3\"/><rect x=\"70\" y=\"290\" width=\"26\" height=\"38\" rx=\"3\"/><rect x=\"24\" y=\"350\" width=\"26\" height=\"40\" rx=\"3\"/><rect x=\"70\" y=\"366\" width=\"26\" height=\"38\" rx=\"3\"/><rect x=\"296\" y=\"268\" width=\"28\" height=\"40\" rx=\"3\"/><rect x=\"344\" y=\"244\" width=\"28\" height=\"42\" rx=\"3\"/><rect x=\"296\" y=\"350\" width=\"28\" height=\"40\" rx=\"3\"/><rect x=\"344\" y=\"332\" width=\"28\" height=\"42\" rx=\"3\"/></g>"+
    "<path d=\"M175 600 L195 380 H212 L260 600z\" fill=\"#BFAE9E\"/><path d=\"M120 300 Q190 330 260 290\" fill=\"none\" stroke=\"#7E8088\" stroke-width=\"1.5\"/>"+
    "<path d=\"M140 306 l8 14 8-12z\" fill=\"#D69189\"/><path d=\"M165 314 l8 14 8-13z\" fill=\"#86B496\"/><path d=\"M192 316 l8 14 8-14z\" fill=\"#D8A06C\"/><path d=\"M220 310 l8 14 8-15z\" fill=\"#8DA4D0\"/>"};
function giScene(x, y, w, h, rot, kind){
  var cx = x + w/2, cy = y + h/2, id = "gc"+Math.round(x)+"_"+Math.round(y);
  return "<g transform=\"rotate("+rot+" "+cx+" "+cy+")\"><rect x=\""+(x-3)+"\" y=\""+(y-3)+"\" width=\""+(w+6)+"\" height=\""+(h+6)+"\" rx=\"19\" class=\"gi-fr\" filter=\"url(#giSh)\"/>"+
    "<clipPath id=\""+id+"\"><rect x=\""+x+"\" y=\""+y+"\" width=\""+w+"\" height=\""+h+"\" rx=\"16\"/></clipPath><g clip-path=\"url(#"+id+")\">"+
    "<svg x=\""+x+"\" y=\""+y+"\" width=\""+w+"\" height=\""+h+"\" viewBox=\"0 0 390 600\" preserveAspectRatio=\"xMidYMid slice\">"+GI_SC[kind || "kueste"]+"</svg></g></g>";
}
var GI_STAR = "M12 3.2l2.7 5.5 6 .9-4.4 4.2 1.1 6L12 17l-5.4 2.8 1.1-6L3.3 9.6l6-.9z";
// Hintergrund oben: Verlauf in den Logo-Farben (CSS) + helle Stadtplan-Linien, läuft nach unten aus
function giMap(){
  return "<svg viewBox=\"0 0 390 420\" preserveAspectRatio=\"xMidYMin slice\" class=\"gi-map\"><g fill=\"none\" stroke-linecap=\"round\">"+
    "<g stroke-width=\"7\"><path d=\"M-220 180 C-100 160 -40 170 -20 150 C90 120 180 190 410 130 C480 112 560 140 620 120\"/><path d=\"M130 -20 C110 120 190 240 150 440\"/><path d=\"M-220 350 C-100 340 -40 345 -20 330 C120 300 250 350 410 300 C480 280 560 310 620 290\"/><path d=\"M300 -20 C280 100 340 220 310 440\"/></g>"+
    "<g stroke-width=\"2.5\"><path d=\"M-220 80 C-100 70 -40 70 -20 60 C100 40 220 90 410 50 C480 36 560 60 620 40\"/><path d=\"M-220 260 C-100 250 -40 250 -20 240 C100 215 240 270 410 220 C480 200 560 230 620 210\"/><path d=\"M40 -20 C30 140 70 260 50 440\"/><path d=\"M220 -20 C205 120 250 250 228 440\"/><path d=\"M370 -20 C355 120 392 250 376 440\"/><path d=\"M-110 -20 C-120 140 -84 260 -100 440\"/><path d=\"M500 -20 C486 120 524 250 506 440\"/>"+
    "<path d=\"M134 100 L226 140\"/><path d=\"M52 200 L140 232\"/><path d=\"M232 190 L308 160\"/><path d=\"M152 300 L226 262\"/><path d=\"M312 250 L376 270\"/><path d=\"M48 90 L128 62\"/></g></g></svg>";
}
function giArt(){
  var av = function(x, y, r, c, t){ return "<circle cx=\""+x+"\" cy=\""+y+"\" r=\""+r+"\" fill=\""+c+"\"/><circle cx=\""+x+"\" cy=\""+y+"\" r=\""+(r-2.5)+"\" class=\"gi-bg\"/><circle cx=\""+x+"\" cy=\""+y+"\" r=\""+(r-5)+"\" class=\"gi-av\"/><text x=\""+x+"\" y=\""+(y+r*.3)+"\" text-anchor=\"middle\" font-size=\""+Math.round(r*.72)+"\" font-weight=\"600\" class=\"gi-avt\">"+t+"</text>"; };
  var dot = function(x, y, c, n){ return "<circle cx=\""+x+"\" cy=\""+y+"\" r=\"13\" fill=\""+c+"\"/><text x=\""+x+"\" y=\""+(y+4.5)+"\" text-anchor=\"middle\" font-size=\"12.5\" font-weight=\"600\" fill=\"#fff\">"+n+"</text>"; };
  return "<svg viewBox=\"0 44 390 292\" preserveAspectRatio=\"xMidYMid meet\"><defs>"+
    "<linearGradient id=\"giSky\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#9DB4D6\"/><stop offset=\".55\" stop-color=\"#E9C7B5\"/><stop offset=\"1\" stop-color=\"#F3D9C2\"/></linearGradient>"+
    "<linearGradient id=\"giSea\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#7FA3C4\"/><stop offset=\"1\" stop-color=\"#4E7598\"/></linearGradient>"+
    "<radialGradient id=\"giSun\"><stop offset=\"0\" stop-color=\"#FFF4DE\"/><stop offset=\".5\" stop-color=\"#FBE2BE\" stop-opacity=\".8\"/><stop offset=\"1\" stop-color=\"#FBE2BE\" stop-opacity=\"0\"/></radialGradient>"+
    "<linearGradient id=\"giBs\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#8FB3D9\"/><stop offset=\"1\" stop-color=\"#DCE9F0\"/></linearGradient>"+
    "<linearGradient id=\"giBl\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#7FB0B4\"/><stop offset=\"1\" stop-color=\"#4F8A93\"/></linearGradient>"+
    "<linearGradient id=\"giCs\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#B7A6CF\"/><stop offset=\".6\" stop-color=\"#F0C3A8\"/><stop offset=\"1\" stop-color=\"#F6DDBE\"/></linearGradient>"+
    "<linearGradient id=\"giRt\" x1=\"0\" y1=\"1\" x2=\"1\" y2=\"0\"><stop offset=\"0\" stop-color=\"#5E9F7B\"/><stop offset=\"1\" stop-color=\"#5F85C2\"/></linearGradient>"+
    "<linearGradient id=\"giLg\" x1=\"0\" y1=\"1\" x2=\"1\" y2=\"0\"><stop offset=\"0\" stop-color=\"#6FAE8B\"/><stop offset=\"1\" stop-color=\"#6F93CC\"/></linearGradient>"+
    "<filter id=\"giSh\" x=\"-30%\" y=\"-30%\" width=\"160%\" height=\"160%\"><feDropShadow dx=\"0\" dy=\"8\" stdDeviation=\"10\" flood-color=\"#283C46\" flood-opacity=\".16\"/></filter></defs>"+
    "<path d=\"M34 282 C88 278 74 214 130 206 S214 262 262 200 S292 110 334 86\" class=\"gi-route\"/>"+dot(34, 282, "#D69189", 1)+dot(130, 206, "#86B496", 2)+dot(262, 200, "#D8A06C", 3)+
    giScene(30, 70, 112, 124, -6, "kueste")+giScene(152, 92, 96, 96, 3, "berg")+giScene(214, 214, 98, 84, -3, "stadt")+
    av(128, 254, 22, "#86B496", "L")+av(252, 170, 20, "#D8A06C", "M")+
    // Flieger am Ende der Strecke (Zeichen des Logos)
    "<g filter=\"url(#giSh)\"><circle cx=\"340\" cy=\"78\" r=\"24\" fill=\"url(#giLg)\"/></g><g transform=\"translate(339 79) scale(.085) translate(-520 -480)\"><path d=\"M372 470 660 345 560 620 505 510Z\" fill=\"#fff\" stroke=\"#fff\" stroke-width=\"14\" stroke-linejoin=\"round\"/><path d=\"M505 510 660 345\" fill=\"none\" stroke=\"#6F9DB5\" stroke-width=\"20\" stroke-linecap=\"round\"/></g>"+
    // Bewertung am Foto
    "<g class=\"gi-chip\"><rect x=\"20\" y=\"180\" width=\"101\" height=\"26\" rx=\"13\" class=\"gi-bub\" filter=\"url(#giSh)\"/><path d=\""+GI_STAR+"\" fill=\"#D8A06C\" transform=\"translate(27 186) scale(.583)\"/><text x=\"46\" y=\"197.5\" font-size=\"12.5\" font-weight=\"600\" class=\"gi-bubt\">Must Have</text></g>"+
    // empfohlener Ort mit Bewertung (Ortskarte)
    "<g class=\"gi-rec\"><rect x=\"62\" y=\"280\" width=\"274\" height=\"50\" rx=\"16\" class=\"gi-bub\" filter=\"url(#giSh)\"/><circle cx=\"87\" cy=\"305\" r=\"17\" class=\"gi-catc\"/>"+
    "<g transform=\"translate(78 296) scale(.75)\" class=\"gi-cat\"><path d=\"M5 9h11v5a5 5 0 01-5 5h-1a5 5 0 01-5-5z\"/><path d=\"M16 10h1.5a2.5 2.5 0 010 5H16\"/><path d=\"M8 5v1.5M11.5 5v1.5\"/></g>"+
    "<text x=\"114\" y=\"301\" font-size=\"14.5\" font-weight=\"600\" class=\"gi-bubt\">Café Lisboa</text><path d=\""+GI_STAR+"\" fill=\"#D8A06C\" transform=\"translate(113.5 308) scale(.5)\"/>"+
    "<text x=\"129\" y=\"318.5\" font-size=\"12.5\" class=\"gi-avt\">Very Good · von Max empfohlen</text></g></svg>";
}

// Ladeanzeige (Start und direkt nach der Anmeldung): gleiches Aussehen, damit nichts wechselt
/* gleiches Bild wie der Logo-Start #splash (Startbild 08.12.2026) */
var GATELOAD = "<div class=\"gate-card gate-load\" role=\"status\"><div class=\"sp-logo\">"+SPLOGO+"</div><h1>Yovamo</h1><p class=\"note\"><i class=\"ldspin\" aria-hidden=\"true\"></i>Lade deine Reisen …</p></div>", bootT = null, bootE = null;
// Fehler beim ersten Abruf (z. B. Anmelde-Token noch nicht bestätigt) beenden das Warten nicht – nur echte Daten oder spätestens 40 s
/* Diagnose Ladeablauf: mit ?bootdiag in der Adresse zeigt die App unten, was beim Anmelden passiert (Zeit, Abruf, Fehler, Anzahl Reisen) */
var BOOTDIAG = /[?&]bootdiag/.test(location.search), BL0 = Date.now(), BLOG = [], BLSHOW = BOOTDIAG;
// Protokoll läuft immer mit (letzte Anmeldung, im Gerät gespeichert, localStorage rp-bootlog); sichtbar nur mit ?bootdiag
function blog(t){ BLOG.push(((Date.now() - BL0)/1000).toFixed(1)+"s "+t); if(BLOG.length > 80) BLOG.shift(); lsSet("rp-bootlog", BLOG.join("\n")); if(BLSHOW) blShow(); }
function blShow(){ var b = $("bootDiag"); if(!b){ b = document.createElement("pre"); b.id = "bootDiag"; b.title = "Antippen schließt"; b.style.cssText = "position:fixed;left:6px;right:6px;bottom:90px;z-index:99999;max-height:45vh;overflow:auto;margin:0;padding:8px;font:11px/1.35 ui-monospace,monospace;background:rgba(0,0,0,.82);color:#fff;border-radius:10px;white-space:pre-wrap";
    b.addEventListener("click", function(){ BLSHOW = BOOTDIAG; b.remove(); }); document.body.appendChild(b); }
  b.textContent = "Ladeprotokoll (Antippen schließt)\n"+BLOG.join("\n"); b.scrollTop = b.scrollHeight; }
// Warten endet nur mit echten Reisen; ein neues Konto (jünger als 2 Tage) ohne Reisen sieht nach kurzem Nachwarten „Noch keine Reise“.
// Dauert es länger, bleibt nur die Ladeanzeige stehen – ohne Hinweis, Knopf oder Protokoll (Ferdinand 08.12.2026, IMG_3341).
// Ausweg ohne Anzeige: nach BOOTMAX endet das Warten still; Reisen erscheinen, sobald sie ankommen (acctApply zeichnet neu).
function bootWait(u){ var ct = u && u.metadata && Date.parse(u.metadata.creationTime); acct.bootNew = !!ct && Date.now() - ct < 2*864e5;
  blog("Warten auf Reisen"+(acct.bootNew ? " (neues Konto)" : "")); acct.boot = true; acct.bootSlow = false; clearTimeout(bootT); clearTimeout(bootE); clearTimeout(bootX); bootE = null; bootT = setTimeout(bootSlow, 12000); bootX = setTimeout(bootEnd, BOOTMAX); }
var BOOTMAX = 45000, bootX = null;
// nur Protokoll (sichtbar mit ?bootdiag), nichts auf dem Bildschirm
function bootSlow(){ if(!acct.boot) return; acct.bootSlow = true; blog("Dauert länger als 12 s");
  try { caches.keys().then(function(ks){ var v = ks.filter(function(k){ return /^reiseplan-v\d/.test(k); }).join(", "); blog("App-Stand: "+(v || "unbekannt")); }); } catch(e){} }
function bootEnd(){ if(!acct.boot) return; blog("Warten nach "+BOOTMAX/1000+" s still beendet"); bootDone(); }
function bootDone(quiet){ clearTimeout(bootT); clearTimeout(bootE); clearTimeout(bootX); bootE = null; if(!acct.boot) return; blog("Ladeanzeige weg, Reisen: "+liveIds(true).length+", noTrip "+noTrip()); acct.boot = false; if(!quiet) renderGate(); }
/* Links aus den Yovamo-Mails öffnen die App selbst (Ferdinand 10.12.2026, statt der Firebase-Seite auf firebaseapp.com):
   …/?mode=resetPassword|verifyEmail&oobCode=… (Server: functions/lib/mail-logik.js eigenerLink). Seite im Stil der Anmeldung/Mail,
   Passwort zweimal eingeben, muss gleich sein (Ferdinand 10.12. 11:58; Auge zeigt beide), danach direkt angemeldet. Bestätigen erst nach Tippen (Mail-Scanner rufen Links vorab auf).
   Läuft unabhängig vom Anmeldestand; die Adresse wird sofort bereinigt (Code nicht im Verlauf). */
var AKT = (function(){ var q; try { q = new URLSearchParams(location.search); } catch(e){ return null; }
  var m = q.get("mode"), c = q.get("oobCode"); if(!/^(resetPassword|verifyEmail)$/.test(m || "") || !c) return null;
  ["mode", "oobCode", "apiKey", "continueUrl", "lang"].forEach(function(k){ q.delete(k); }); var r = q.toString();
  try { history.replaceState(null, "", location.pathname+(r ? "?"+r : "")+location.hash); } catch(e){}
  return {mode:m, code:c, step:"load", email:"", msg:"", busy:false, started:false}; })();
function akAuth(){ return window.firebase && window.firebase.apps && window.firebase.apps.length ? window.firebase.auth() : null; }
function akBad(e){ return /expired-action-code|invalid-action-code|user-not-found|user-disabled/.test(e && e.code || ""); }
function akFail(e){ if(!AKT) return; AKT.busy = false;
  if(akBad(e)){ AKT.step = "bad"; AKT.msg = /user-/.test(e.code) ? "Dieses Konto gibt es nicht mehr." : ""; }
  else AKT.msg = acctErr(e);
  renderGate(true); }
function akStart(){ if(!AKT || AKT.started) return; var a = akAuth(); if(!a){ setTimeout(akStart, 150); return; } AKT.started = true;
  var p = AKT.mode==="resetPassword" ? a.verifyPasswordResetCode(AKT.code) : a.checkActionCode(AKT.code).then(function(i){ return i && i.data && i.data.email || ""; });
  p.then(function(m){ if(!AKT) return; AKT.email = m || ""; AKT.step = "form"; renderGate(true); }, akFail); }
function akDone(){ var u = akAuth() && akAuth().currentUser; AKT = null;
  if(u && acct.verify) verifyCheck(false); renderGate(true); }
function akSubmit(){ var a = akAuth(); if(!AKT || AKT.busy || !a || AKT.step!=="form") return;
  if(AKT.mode==="resetPassword"){
    var f = $("akPw"), pw = f ? f.value : "";
    if(pw.length < 8){ AKT.msg = "Das Passwort braucht mindestens 8 Zeichen."; akNote(); if(typeof fxBad==="function") fxBad(f); return; }
    var f2 = $("akPw2"); if(!f2 || f2.value!==pw){ AKT.msg = "Die beiden Passwörter sind nicht gleich."; akNote(); if(typeof fxBad==="function") fxBad(f2); return; }   // Tippfehler erkennen (Ferdinand 10.12. 11:58)
    AKT.busy = true; AKT.msg = ""; akNote(); try { f.blur(); f2.blur(); } catch(e){}
    a.confirmPasswordReset(AKT.code, pw).then(function(){ var m = AKT && AKT.email;
      return a.signInWithEmailAndPassword(m, pw).then(function(){ AKT = null; renderGate(true); toast("Passwort geändert – du bist angemeldet.", false); },
        function(){ if(!AKT) return; AKT.busy = false; AKT.step = "ok"; renderGate(true); }); }, akFail);
  } else {
    AKT.busy = true; AKT.msg = ""; akNote();
    a.applyActionCode(AKT.code).then(function(){ if(!AKT) return; AKT.busy = false; AKT.step = "ok"; renderGate(true); }, akFail);
  }
}
function akNote(){ var n = $("akNote"), b = $("akGo"); if(n) n.textContent = AKT && AKT.msg || "";
  if(b && AKT){ b.disabled = AKT.busy; b.textContent = AKT.busy ? (AKT.mode==="resetPassword" ? "Wird gespeichert …" : "Wird bestätigt …") : (AKT.mode==="resetPassword" ? "Passwort speichern" : "Bestätigen"); } }
function akRender(g, force){
  g.hidden = false; document.body.classList.add("gated"); akStart();
  if(!force && g.querySelector("#akForm")){ akNote(); return; }
  var R = AKT.mode==="resetPassword", st = AKT.step, em = AKT.email ? "<b>"+esc(AKT.email)+"</b>" : "", h1, sub, body = "";
  var zu = "<p class=\"gi-new\"><button type=\"button\" data-act=\"akzu\">Zur Anmeldung</button></p>";
  if(st==="load"){ h1 = R ? "Neues Passwort" : "E-Mail bestätigen"; sub = "Link wird geprüft …"; }
  else if(st==="bad"){ h1 = "Link nicht mehr gültig"; sub = AKT.msg || "Der Link ist abgelaufen oder wurde schon benutzt. Fordere einfach einen neuen an.";
    body = "<button type=\"button\" class=\"btn gi-go\" data-act=\"akzu\">Zur Anmeldung</button>"; }
  else if(st==="ok"){ h1 = R ? "Passwort geändert" : "E-Mail bestätigt"; sub = R ? "Melde dich jetzt mit deinem neuen Passwort an." : "Willkommen bei Yovamo! Dein Konto ist freigeschaltet.";
    body = "<button type=\"button\" class=\"btn gi-go\" data-act=\"akzu\">"+(R ? "Zur Anmeldung" : "Weiter")+"</button>"; }
  else if(R){ h1 = "Neues Passwort"; sub = em ? "für "+em : "Wähle ein neues Passwort.";
    body = "<form class=\"af\" id=\"akForm\" novalidate><input type=\"email\" autocomplete=\"username\" value=\""+esc(AKT.email)+"\" hidden>"+
      "<div class=\"gi-isl\"><label class=\"gi-row\">"+GI_IC.lock+"<input type=\"password\" id=\"akPw\" autocomplete=\"new-password\" minlength=\"8\" placeholder=\"Neues Passwort\" aria-label=\"Neues Passwort, mindestens 8 Zeichen\">"+
      "<button type=\"button\" class=\"gi-eye\" data-act=\"akeye\" aria-pressed=\"false\" aria-label=\"Passwort zeigen\">"+ic("eye")+"</button></label>"+
      "<label class=\"gi-row\">"+GI_IC.lock+"<input type=\"password\" id=\"akPw2\" autocomplete=\"new-password\" placeholder=\"Passwort wiederholen\" aria-label=\"Passwort wiederholen\"></label></div>"+
      "<button type=\"submit\" class=\"btn gi-go\" id=\"akGo\">Passwort speichern</button>"+zu+"</form>"; }
  else { h1 = "E-Mail bestätigen"; sub = em ? "Tippe auf „Bestätigen“, um "+em+" für Yovamo freizuschalten." : "Tippe auf „Bestätigen“, um dein Konto freizuschalten.";
    body = "<form class=\"af\" id=\"akForm\"><button type=\"submit\" class=\"btn gi-go\" id=\"akGo\">Bestätigen</button>"+zu+"</form>"; }
  g.classList.remove("gi-kb", "gi-kb0", "gi-kbh");
  g.innerHTML = "<div class=\"gi-bgd\" aria-hidden=\"true\">"+giMap()+"</div><div class=\"gate-card gate-in gate-ak\"><div class=\"gi-art\" aria-hidden=\"true\">"+giArt()+"</div>"+
    "<div class=\"gi-head\"><div class=\"gi-logo\">"+SPLOGO+"</div><div class=\"gi-ht\"><h1>"+esc(h1)+"</h1><p class=\"sub\">"+(st==="bad" ? esc(sub) : sub)+"</p></div></div>"+
    body+"<p class=\"note\" id=\"akNote\" role=\"status\">"+(st==="bad" ? "" : esc(AKT.msg || ""))+"</p></div>";
  akNote();
}
document.addEventListener("mousedown", function(e){ if(e.target && e.target.closest && e.target.closest(".gi-eye")) e.preventDefault(); });   // Feld behält den Fokus (Tastatur bleibt)
function renderGate(force){
  var g = $("gate"); if(!g) return; setTimeout(lkCheck, 400);
  if(AKT){ akRender(g, force); return; }
  if(acct.verify){
    g.hidden = false; document.body.classList.add("gated");
    g.innerHTML = "<div class=\"gate-card\"><h1>E-Mail bestätigen</h1><p class=\"sub\">Wir haben dir einen Bestätigungslink an <b>"+esc(acct.verify.email)+"</b> geschickt. Tippe auf den Link in der E-Mail – danach geht es hier automatisch weiter.</p>"+
      "<p class=\"note\">Keine E-Mail da? Schau auch im Spam-Ordner nach.</p>"+
      "<button type=\"button\" class=\"btn\" data-act=\"vcheck\">Ich habe bestätigt</button>"+
      "<div class=\"row\"><button type=\"button\" class=\"btn g s\" data-act=\"vresend\">E-Mail erneut senden</button><button type=\"button\" class=\"btn g s\" data-act=\"vout\">Abmelden</button></div>"+
      "<p class=\"note\" id=\"acctNote\" role=\"status\">"+esc(acct.vmsg||"")+"</p></div>";
    return;
  }
  if(acct.user && !acct.boot && !g.hidden) blog("Gate weg (noTrip "+noTrip()+")"); // Protokoll nur mit ?bootdiag sichtbar
  if(acct.user && acct.boot){ g.hidden = false; document.body.classList.add("gated"); if(!g.querySelector(".gate-load")) g.innerHTML = GATELOAD; return; }
  if(acct.state==="unconf" || acct.user){ g.hidden = true; document.body.classList.remove("gated"); return; }
  g.hidden = false; document.body.classList.add("gated");
  if(!acct.ready){ if(!g.querySelector(".gate-load")) g.innerHTML = GATELOAD; return; }
  if(g.querySelector("#acForm") && !force){ var n = $("acctNote"); if(n) n.innerHTML = acctNote(); return; }
  g.classList.remove("gi-kb", "gi-kb0", "gi-kbh");
  g.innerHTML = "<div class=\"gi-bgd\" aria-hidden=\"true\">"+giMap()+"</div><div class=\"gate-card gate-in\"><div class=\"gi-art\" aria-hidden=\"true\">"+giArt()+"</div>"+
    "<div class=\"gi-head\"><div class=\"gi-logo\">"+SPLOGO+"</div><div class=\"gi-ht\"><h1>Yovamo</h1><p class=\"sub"+(vlGateHint() ? " gi-inv" : "")+"\">"+(vlGateHint() || "Planen, empfehlen, bewerten – mit Freunden.")+"</p></div></div>"+
    "<form class=\"af\" id=\"acForm\"><div class=\"gi-isl\"><label class=\"gi-row\">"+GI_IC.mail+"<input type=\"email\" id=\"acMail\" autocomplete=\"email\" inputmode=\"email\" placeholder=\"E-Mail\" aria-label=\"E-Mail\" required></label>"+
    "<label class=\"gi-row\">"+GI_IC.lock+"<input type=\"password\" id=\"acPw\" autocomplete=\"current-password\" minlength=\"8\" placeholder=\"Passwort\" aria-label=\"Passwort\"><button type=\"button\" class=\"gi-fg\" data-act=\"acforgot\" aria-label=\"Passwort vergessen\">Vergessen?</button></label></div>"+
    "<button type=\"submit\" class=\"btn gi-go\">Anmelden</button><p class=\"gi-new\">Noch kein Konto? <button type=\"button\" data-act=\"acsignup\">Konto erstellen</button></p></form>"+
    "<p class=\"note\" id=\"acctNote\" role=\"status\">"+acctNote()+"</p></div>";
}
// Feld der Anmeldung aktiv: Bild bleibt stehen und wird nur so weit kleiner, dass Kopf, Felder und Knopf über der Tastatur liegen
// (Höhe aus der Tastatur-Vorhersage; reicht der Platz nicht für ein erkennbares Bild, klappt es ganz zu). Gleichzeitig mit der Tastatur (Dauer wie KBSHUT).
// Wenig Platz (z. B. Safari mit Leisten): erst weicht die Zeile mit Logo + Name (gi-kbh), das Bild bleibt; nur wenn selbst dann kein erkennbares Bild passt, klappt es zu (gi-kb0).
var GI_REST = 245, GI_REST0 = 197;   // Höhe unter dem Bild bei aktivem Feld: mit Kopfzeile (Logo + Name) / ohne
function giFit(vis, shrinkOnly){
  var g = $("gate"), c = g && g.querySelector(".gate-in"), art = g && g.querySelector(".gi-art"); if(!c || !art) return;
  var pad = parseFloat(getComputedStyle(c).paddingTop) || 0, full = parseFloat(g.dataset.giFull) || art.getBoundingClientRect().height;
  var a = Math.min(full, Math.floor(vis - pad - GI_REST)), noHead = false;
  if(a < 150){ a = Math.min(full, Math.floor(vis - pad - GI_REST0)); noHead = true; if(a < 90){ a = 0; noHead = false; } }
  var bot = pad + a + (noHead ? GI_REST0 : GI_REST);
  if(shrinkOnly && g.dataset.giBot!=null && bot >= +g.dataset.giBot) return;
  g.dataset.giBot = bot; g.style.setProperty("--gi-kbart", a+"px"); g.classList.toggle("gi-kb0", !a); g.classList.toggle("gi-kbh", noHead);
}
/* Anmeldung mit Tastatur (REGEL TASTATUR-FLÜSSIG): Endlage (kleineres Bild, Logo + Name als Zeile, Felder höher) wird sofort einmal gesetzt,
   sichtbar gleitet alles nur per transform aus der alten Lage – Bild und Hintergrund schrumpfen per scale von oben, Logo/Name/Felder per
   translate, 0,5 s, Kurve der iPhone-Tastatur. Keine Übergänge auf Höhe/Abstand mehr (die liefen Bild für Bild über das Layout).
   Der Name wird nur verschoben, nie skaliert; WAAPI hinterlässt keine Inline-Stile (am iPhone blieb der Name sonst angeschnitten stehen, v855). */
function giFlip(change, dur){
  var g = $("gate"), c = g && g.querySelector(".gate-in"); if(!c){ change(); return; }
  var art = c.querySelector(".gi-art"), bgd = g.querySelector(".gi-bgd"), head = c.querySelector(".gi-head");
  var els = [art, bgd, c.querySelector(".gi-logo"), c.querySelector(".gi-head h1"), c.querySelector(".gi-head .sub")].concat([].filter.call(c.children, function(n){ return n!==art && n!==head; })).filter(Boolean);
  var r0 = els.map(function(el){ return el.getBoundingClientRect(); }), k0 = els.map(kbLay).join(), now = els.concat(head ? [head] : []);
  kbNow(now, true); change(); var k1 = els.map(kbLay).join();
  if(k1===k0){ void g.offsetHeight; kbNow(now, false); return; }   // nichts geändert: laufende Bewegung läuft weiter
  els.forEach(function(el){ if(el._kbA){ el._kbA.cancel(); el._kbA = null; } });
  var r1 = els.map(function(el){ return el.getBoundingClientRect(); }); void g.offsetHeight; kbNow(now, false);
  if(dur==null) dur = KBT; if(reduceMotion || !dur) return;
  var lead = null;
  els.forEach(function(el, i){ var a = r0[i], z = r1[i]; if(!z.width || !el.animate) return;
    // erscheint erst jetzt (Untertitel, „Noch kein Konto?“): fährt mit dem Element davor mit und blendet dabei ein, statt fest an der Endlage zu stehen
    if(!a.width){ if(!lead) return; el._kbA = el.animate([{transform:"translate("+lead[0].toFixed(1)+"px,"+lead[1].toFixed(1)+"px)", opacity:0}, {transform:"translate(0,0)", opacity:1}], {duration:dur, easing:KBEASE}); return; }
    var dx = a.left - z.left, dy = a.top - z.top, sc = "", org = "0 0"; if(el!==art && el!==bgd) lead = [dx, dy];
    if(el===art || el===bgd){ if(!z.height || !a.height) return; var s = a.height/z.height; dx = 0; org = "50% 0"; sc = el===art ? " scale("+s.toFixed(4)+")" : " scaleY("+s.toFixed(4)+")"; if(Math.abs(s - 1) < .002) sc = ""; }
    else if(el.classList.contains("gi-logo") && z.height) sc = Math.abs(a.height/z.height - 1) < .002 ? "" : " scale("+(a.height/z.height).toFixed(4)+")";
    if(Math.abs(dx) < .5 && Math.abs(dy) < .5 && !sc) return;
    el._kbA = el.animate([{transform:"translate("+dx.toFixed(1)+"px,"+dy.toFixed(1)+"px)"+sc, transformOrigin:org}, {transform:"translate(0,0)", transformOrigin:org}], {duration:dur, easing:KBEASE}); });
}
function giKb(on){
  var g = $("gate"); if(!g || !g.querySelector(".gate-in") || g.classList.contains("gi-kb")===on) return;
  giFlip(function(){
    if(on){ g.dataset.giFull = g.querySelector(".gi-art").getBoundingClientRect().height; delete g.dataset.giBot; giFit(KBPRED || navigator.maxTouchPoints > 0 || (window.matchMedia && matchMedia("(pointer: coarse)").matches) ? kbPredH() : innerHeight); }
    g.classList.toggle("gi-kb", on); if(!on) g.classList.remove("gi-kb0", "gi-kbh"); });
}
document.addEventListener("focusin", function(e){ if(e.target && e.target.closest && e.target.closest("#acForm, #akForm") && isTypeField(e.target)) giKb(true); });
document.addEventListener("focusout", function(){ setTimeout(function(){ var a = document.activeElement; if(!(a && a.closest && a.closest("#acForm, #akForm") && isTypeField(a))) giKb(false); }, 0); });
// echte Tastatur höher als vorhergesagt: Bild weiter verkleinern (nie wieder vergrößern, solange das Feld aktiv ist – sonst springen die Felder)
if(window.visualViewport) visualViewport.addEventListener("resize", function(){ var g = $("gate"); if(g && g.classList.contains("gi-kb") && visualViewport.height < innerHeight - 100) giFlip(function(){ giFit(visualViewport.height, true); }, 0); });   // Tastatur höher als gedacht: sofort (Feld nie unter der Tastatur, Regel 5b)
/* Konto erstellen (Ferdinand 10.12.2026, Entwurf A „Bereich von unten“): wie „Passwort vergessen“ ein Bereich von unten über der Anmeldeseite.
   Alle vier Felder in EINER Insel mit Symbolen (wie die Anmeldung), darunter die Regeln (der Fehlertext ersetzt sie), Hauptaktion blau unten.
   Der Haken am Benutzernamen heißt nur „Format stimmt“ – ob der Name frei ist, prüft erst nameClaim beim Anlegen (usernames erst nach Anmeldung lesbar). */
var SU_IC = {at:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"3.6\"/><path d=\"M15.6 12v1.4a2.6 2.6 0 005.2 0V12A8.8 8.8 0 1017 19.3\"/></svg>",
  lock2:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"5\" y=\"10.5\" width=\"14\" height=\"10\" rx=\"2.5\"/><path d=\"M8 10.5V8a4 4 0 018 0v2.5\"/><path d=\"M9.5 15.6l1.8 1.7 3.2-3.4\"/></svg>",
  ok:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M7 12.5l3.2 3.2L17 9\"/></svg>"};
function openSignup(){
  if(!$("gate")) return; var old = $("suPop"); if(old) old.remove();
  var el = buPop("suPop"); el.classList.add("su-pop");
  var m = $("acMail"), mv = m ? m.value.trim() : ""; if(document.activeElement && document.activeElement.blur) document.activeElement.blur();
  buShow(el, "<form class=\"pop-card su-card\" id=\"suForm\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"suT\" novalidate>"+buHead("<span id=\"suT\">Konto erstellen</span>", "data-act=\"suclose\"")+
    "<div class=\"gi-isl su-isl\"><label class=\"gi-row\">"+GI_IC.mail+"<input type=\"email\" id=\"suMail\" autocomplete=\"email\" inputmode=\"email\" placeholder=\"E-Mail\" aria-label=\"E-Mail\" required value=\""+esc(mv)+"\"></label>"+
    "<label class=\"gi-row su-nm\">"+SU_IC.at+"<input type=\"text\" id=\"suName\" maxlength=\"20\" placeholder=\"Benutzername\" aria-label=\"Benutzername, 3–20 Zeichen\" aria-describedby=\"suHint\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\" required><span class=\"su-ok\" aria-hidden=\"true\">"+SU_IC.ok+"</span></label>"+
    "<label class=\"gi-row\">"+GI_IC.lock+"<input type=\"password\" id=\"suPw\" autocomplete=\"new-password\" minlength=\"8\" placeholder=\"Passwort\" aria-label=\"Passwort, mindestens 8 Zeichen\">"+
    "<button type=\"button\" class=\"gi-eye\" data-act=\"sueye\" aria-pressed=\"false\" aria-label=\"Passwort zeigen\">"+ic("eye")+"</button></label>"+
    "<label class=\"gi-row su-p2\">"+SU_IC.lock2+"<input type=\"password\" id=\"suPw2\" autocomplete=\"new-password\" minlength=\"8\" placeholder=\"Passwort bestätigen\" aria-label=\"Passwort bestätigen\"></label></div>"+
    "<p class=\"su-hint\" id=\"suHint\">Benutzername: 3–20 Zeichen aus a–z, 0–9 und . _ -<br>Passwort: mindestens 8 Zeichen</p><p class=\"su-err\" id=\"suErr\" role=\"alert\"></p>"+
    // Store-Pflicht (Apple 1.2): Zustimmung zu Nutzungsbedingungen mit „keine Toleranz“ vor dem Konto
    "<label class=\"su-tos\"><input type=\"checkbox\" id=\"suTos\"><span>Ich stimme den <a href=\""+rechtUrl("nutzungsbedingungen")+"\" target=\"_blank\" rel=\"noopener\">Nutzungsbedingungen</a> zu (keine Beleidigungen, Belästigung oder anstößigen Inhalte) und habe die <a href=\""+rechtUrl("datenschutz")+"\" target=\"_blank\" rel=\"noopener\">Datenschutzerklärung</a> gelesen.</span></label>"+
    "<div class=\"pop-foot\"><button type=\"submit\" class=\"pf-go\">Konto erstellen</button><p class=\"su-after\">Danach bestätigst du deine E-Mail über einen Link.</p></div></form>");
  // Kein Fokus von selbst (Ferdinand 10.12. 18:28, „geht zu weit nach oben und wieder runter“): ein Fokus ohne Fingertipp öffnet am iPhone keine Tastatur,
  // die App hob den Bereich aber schon für die vorhergesagte Tastatur an (KBPRED) und senkte ihn wieder. Die Tastatur kommt erst beim Antippen eines Felds.
}
function suNameMark(){ var i = $("suName"), r = i && i.closest(".gi-row"); if(r) r.classList.toggle("ok", validName(i.value.trim().replace(/^@/, ""))); }
// Konto erstellen: erst das Konto, dann sofort den Benutzernamen belegen. Ist der Name vergeben (oder klappt das Belegen nicht),
// wird das eben erstellte Konto wieder gelöscht – es gibt kein neues Konto ohne Benutzernamen. Solange bleibt das Formular stehen (acct.suBusy).
function suCreate(sm, sn, p1, sb){
  var fail = function(msg, nm){ sb.disabled = false; sb.textContent = "Konto erstellen"; suErr(msg); var i = $(nm ? "suName" : "suMail"); if(i && nm) i.focus(); };
  acct.suBusy = true;
  window.firebase.auth().createUserWithEmailAndPassword(sm, p1).then(function(cr){
    var u = cr && cr.user;
    return nameClaim(u.uid, sn, "").then(function(){
      acct.suBusy = false; closeSignup(); acct.msg = "";
      try { fbDb.collection("profiles").doc(u.uid).set({tos:TOSV, tosAt:Date.now()}, {merge:true}).catch(function(){}); } catch(x){}   // Zustimmung (Häkchen) festhalten
      return sendVerify(u).then(function(){ acct.vmsg = ""; }, function(er2){ acct.vmsg = "Bestätigungs-E-Mail konnte nicht gesendet werden: "+acctErr(er2); }).then(function(){ authApply(u); });
    }, function(e){
      var taken = e && e.message==="taken";
      return Promise.resolve().then(function(){ return u.delete(); }).catch(function(){}).then(function(){ acct.suBusy = false;
        fail(taken ? "Der Benutzername @"+sn+" ist schon vergeben. Bitte wähle einen anderen." : "Benutzername konnte nicht gespeichert werden ("+acctErr(e)+"). Bitte versuche es noch einmal.", true); });
    });
  }, function(er){ acct.suBusy = false; fail(acctErr(er)); });
}
function closeSignup(){ var d = $("suPop"); if(d) d.remove(); }   // sofort weg, ohne Ausblend-Kopie (BEWEGUNG.md Block 1 Nr. 4)
function suErr(msg){ var e = $("suErr"); if(e) e.textContent = msg || ""; }
function suCheck(final){
  var p1 = $("suPw").value, p2 = $("suPw2").value, b = $("suPw2");
  var bad = p2 && (final || p2.length >= p1.length) && p1!==p2;
  b.classList.toggle("bad", !!bad); suErr(bad ? "Die Passwörter stimmen nicht überein." : "");
  return !bad;
}
function acctCreds(){ var m = ($("acMail")||{}).value||"", p = ($("acPw")||{}).value||""; return {email:m.trim(), password:p}; }
function acctErr(e){ var c = e && e.code || "", m = e && e.message || String(e);
  if(/invalid-credential|wrong-password|user-not-found|invalid-login/.test(c)) return "E-Mail oder Passwort stimmt nicht.";
  if(/email-already-in-use/.test(c)) return "Für diese E-Mail gibt es schon ein Konto – melde dich an.";
  if(/weak-password/.test(c)) return "Das Passwort ist zu schwach (mindestens 8 Zeichen).";
  if(/invalid-email/.test(c)) return "Die E-Mail-Adresse ist ungültig.";
  if(/network-request-failed/.test(c)) return "Keine Verbindung. Versuch es gleich noch einmal.";
  if(/too-many-requests/.test(c)) return "Zu viele Versuche. Bitte kurz warten."; if(/Invalid login/i.test(m)) return "E-Mail oder Passwort stimmt nicht."; if(/not confirmed/i.test(m)) return "Bitte bestätige zuerst deine E-Mail-Adresse über den Link in der Mail."; if(/already registered/i.test(m)) return "Für diese E-Mail gibt es schon ein Konto – melde dich an."; if(/at least|Password should/i.test(m)) return "Das Passwort ist zu kurz (mindestens 8 Zeichen)."; return m; }
function appURL(){ return location.origin + location.pathname.replace(/index\.html$/, ""); }
/* Geprüfte Adressen: korrigiert gespeicherte Einträge, solange die alte Adresse noch unverändert drin steht */
var ADDR_FIX = {"a29": {"n": "Domino Park", "from": "River St, Williamsburg", "addr": "15 River St, Brooklyn", "la": 40.716628, "lo": -73.966468}, "e02": {"n": "Old Friend Photobooth", "from": "Allen St (145 laut deiner Liste, eine Quelle nennt 45)", "addr": "145 Allen St", "la": 40.720501, "lo": -73.9901}, "m02": {"n": "Fellini Cafe", "from": "7th Ave S, neben Fellini Cucina (176 7th Ave S)", "addr": "176 7th Ave S", "la": 40.735975, "lo": -74.001676, "note": "Coffee. Direkt neben Fellini Cucina. Weitere Filiale SoHo, 120 Thompson St."}, "m08": {"n": "Pantry (Madhappy)", "from": "Im Madhappy-Store, Nolita", "addr": "207 Mulberry St (im Madhappy-Store)", "la": 40.721769, "lo": -73.996407}, "m11": {"n": "Rok", "from": "unklar", "addr": "156 7th Ave S", "la": 40.735301, "lo": -74.002071}, "m12": {"n": "Cia Vagante", "from": "unklar", "addr": "Fort Greene Park, Washington Park & DeKalb Ave, Brooklyn", "la": 40.689631, "lo": -73.97313, "note": "Wohl „Ciao Vagante“: mobiler Kaffee aus einem Vintage-Fiat-Panda, kein fester Laden. Meist Sa 10–16 Uhr am Fort Greene Park (Brooklyn)."}, "r04": {"n": "Jupiter", "from": "1 Rockefeller Plaza", "addr": "20 W 50th St (Rink Level, Rockefeller Center)", "la": 40.758833, "lo": -73.97833}, "r33": {"n": "Jack's Wife Freda (Original)", "from": "224 Mulberry St", "addr": "226 Lafayette St", "la": 40.722256, "lo": -73.997464}, "r38": {"n": "From Lucie", "from": "64 Avenue B", "addr": "263 E 10th St", "la": 40.728508, "lo": -73.983279}, "s01": {"n": "Sephora Times Square", "from": "1500 Broadway", "addr": "1535 Broadway", "la": 40.758423, "lo": -73.985599}, "s02": {"n": "Sephora SoHo", "from": "555 Broadway", "addr": "557 Broadway", "la": 40.72396, "lo": -73.998229}, "s07": {"n": "Kujten Flagship", "from": "Madison Avenue", "addr": "831 Madison Ave", "la": 40.769949, "lo": -73.966512}, "m10": {"n": "Cafe Habit", "from": "unklar", "addr": "unklar", "note": "Coffee. Online kein New Yorker Café dieses Namens gefunden – bitte Ort bestätigen."}, "s04": {"n": "Kujten (SoHo)", "from": "92 Greene St", "addr": "92 Greene St", "note": "Cashmere (Paris). Stand Mitte Oktober 2026 noch nicht eröffnet (geplant Q4 2026) – vorher prüfen. Flagship: 831 Madison Ave."}}; // geprüft am 22.10.2026
function applyAddrFix(st){
  var n = 0;
  Object.keys(st.trips||{}).forEach(function(tk){
    var pl = st.trips[tk].places || {};
    Object.keys(ADDR_FIX).forEach(function(id){
      var f = ADDR_FIX[id], p = pl[id];
      if(!p || p.n!==f.n || (p.addr||"")!==f.from) return;
      var before = JSON.stringify([p.addr, p.la, p.lo, p.note]);
      p.addr = f.addr;
      if(typeof f.la==="number" && typeof f.lo==="number"){ p.la = f.la; p.lo = f.lo; }
      if(f.note!=null) p.note = f.note;
      if(JSON.stringify([p.addr, p.la, p.lo, p.note])!==before) n++;
    });
  });
  return n;
}

/* ---------- Dauerhaft speichern: gemeinsamer Speicher des Claude-Kontos ----------
   Jede Reise ist ein Dokument trips/<id>. Der Browser-Speicher bleibt als schneller Zwischenstand. */
var db = null, syncState = "local", pushTimer = null, lastPushed = {}, gotRemote = false;
function setSync(st){ syncState = st; var el = $("syncNote"); if(el) el.innerHTML = syncText(); }
function syncText(){
  return syncState==="ok" ? "<b>Gespeichert in deinem Claude-Konto.</b> Der Plan bleibt erhalten, auch auf anderen Geräten und für alle, mit denen du die Seite teilst."
       : syncState==="loading" ? "Gemeinsamer Speicher wird geladen …"
       : syncState==="readonly" ? "<b>Nur Lesezugriff.</b> Du siehst den gemeinsamen Plan, kannst ihn aber nicht ändern."
       : syncState==="error" ? "<b>Speichern fehlgeschlagen.</b> Deine Änderungen liegen vorerst nur in diesem Browser. Lade die Seite neu, um es erneut zu versuchen."
       : "<b>Gespeichert auf diesem Gerät.</b> Sichere den Plan ab und zu als Datei, damit nichts verloren geht, falls du Website-Daten löschst.";
}
function pushSoon(){ if(!db || !gotRemote || syncState==="readonly") return; clearTimeout(pushTimer); pushTimer = setTimeout(pushAll, 500); }
function pushAll(){
  Object.keys(S.trips).forEach(function(id){
    var body = JSON.stringify(S.trips[id]);
    if(lastPushed[id]===body) return;
    lastPushed[id] = body;
    db.doc("trips/"+id).set({trip: JSON.parse(body), at: Date.now()}).then(function(){ if(syncState!=="ok") setSync("ok"); }, onPushErr);
  });
  Object.keys(lastPushed).forEach(function(id){
    if(S.trips[id]) return;
    delete lastPushed[id];
    db.doc("trips/"+id).delete().catch(onPushErr);
  });
}
function onPushErr(e){
  if(e && e.code==="invalid_argument") setSync("readonly");
  else if(e && e.code==="unavailable"){ lastPushed = {}; setTimeout(pushAll, 1500); }
  else setSync("error");
}
function T(){ return S.trips[S.cur]; }
/* Archiv: gelöschte Reisen bleiben mit Zeitstempel „arch“ erhalten und lassen sich wiederherstellen */
function liveIds(all){ return Object.keys(S.trips).filter(function(k){ var t = S.trips[k]; return !t.arch && !t.ziel && (all || !(t.starter && t.seed)); }); }
function archIds(){ return Object.keys(S.trips).filter(function(k){ return !!S.trips[k].arch && !S.trips[k].ziel; }).sort(function(a,b){ return S.trips[b].arch - S.trips[a].arch; }); }
function canDelTrip(id){ if(acct.user && isViewerOf(id)) return false; var m = META[id]; return !acct.user || !m || !m.owner || m.owner===acct.user.uid; }
function ensureLive(){
  if(S.trips[S.cur] && !S.trips[S.cur].arch && !S.trips[S.cur].ziel) return false;
  var l = liveIds(true).sort(function(a,b){ return S.trips[a].start < S.trips[b].start ? -1 : 1; });
  if(l.length) S.cur = l[0]; else { var f = fresh(); Object.keys(f.trips).forEach(function(id){ S.trips[id] = f.trips[id]; }); S.cur = f.cur; }
  return true;
}

