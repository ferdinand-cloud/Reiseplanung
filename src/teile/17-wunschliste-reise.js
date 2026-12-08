/* ---------- Inhalt: Wunschliste ---------- */
function inList(p, lid){ return p.c!=="hotel" && (p.list||"none")===lid; }
function openCount(lid){ return wishes().filter(function(w){ return inList(w, lid); }).length; }
function nbKeys(){ return Object.keys(nbSel); }
function nbMatch(p){ if(!zfOk(p)) return false; var k = nbKeys(); return !k.length || !!nbSel[nbOf(p)]; }
/* Roadtrip: Wunschliste nach Ziel filtern – ein Ort gehört zum nächstgelegenen Ziel der Reise (bis 100 km) */
var wZiel = "";
function zDated(t){ t = t || T(); return (t.orte||[]).filter(function(o){ return o && o.from && hasLoc(o); }).sort(function(a, b){ return a.from.localeCompare(b.from); }); }
function zielOfP(p){ if(!p || !hasLoc(p)) return null; var best = null, bd = 100000; zDated().forEach(function(o){ var d = dist(o, p); if(d < bd){ bd = d; best = o; } }); return best; }
function zfOn(){ if(wZiel && (!zMulti() || !zDated().some(function(o){ return o.id===wZiel; }))) wZiel = ""; return wZiel; }
function zfOk(p){ var z = zfOn(); if(!z) return true; var o = zielOfP(p); return !!o && o.id===z; }
function listPool(){ var t = T(); return activeList==="open" ? wishes() : Object.keys(t.places).map(P).filter(function(p){ return !p.of && p.k!=="slot" && !(p.park && !dayOf(p.id)) && inList(p, activeList); }); }
/* ---------- Listen per Link teilen: Orte stecken komprimiert im Link (#liste=…), nichts wird auf einem Server gespeichert ---------- */
var LKIN = null;
function b64u(bytes){ var s = ""; for(var i = 0; i < bytes.length; i += 8192) s += String.fromCharCode.apply(null, bytes.subarray(i, i + 8192)); return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
function unb64u(s){ s = s.replace(/-/g, "+").replace(/_/g, "/"); while(s.length % 4) s += "="; var b = atob(s), u = new Uint8Array(b.length); for(var i = 0; i < b.length; i++) u[i] = b.charCodeAt(i); return u; }
function lkPack(name, ps){
  var d = {v:1, n:String(name||"Liste").slice(0, 60), by:(PROF && PROF.name) || "", p:ps.filter(hasLoc).slice(0, 80).map(function(p){ return [String(p.n||"").slice(0, 80), p.c||"sight", +(+p.la).toFixed(5), +(+p.lo).toFixed(5), String(p.addr||"").slice(0, 100), String(p.note||"").slice(0, 200)]; })};
  var raw = new TextEncoder().encode(JSON.stringify(d));
  if(!window.CompressionStream) return Promise.resolve("j"+b64u(raw));
  var cs = new Blob([raw]).stream().pipeThrough(new CompressionStream("deflate-raw"));
  return new Response(cs).arrayBuffer().then(function(ab){ return "z"+b64u(new Uint8Array(ab)); });
}
function lkUnpack(s){
  var kind = s[0], u; try { u = unb64u(s.slice(1)); } catch(e){ return Promise.reject(e); }
  var txt = kind==="z" ? (window.DecompressionStream ? new Response(new Blob([u]).stream().pipeThrough(new DecompressionStream("deflate-raw"))).text() : Promise.reject(new Error("alt"))) : Promise.resolve(new TextDecoder().decode(u));
  return txt.then(function(t){ var d = JSON.parse(t); if(!d || d.v!==1 || !Array.isArray(d.p)) throw new Error("form");
    return {n:String(d.n||"Liste").slice(0, 60), by:String(d.by||"").slice(0, 20), p:d.p.slice(0, 80).map(function(r){ return {n:String(r[0]||"Ort").slice(0, 80), c:CATNAME[r[1]] ? r[1] : "sight", la:+r[2], lo:+r[3], addr:String(r[4]||"").slice(0, 100), note:String(r[5]||"").slice(0, 200)}; }).filter(function(p){ return isFinite(p.la) && isFinite(p.lo) && Math.abs(p.la) <= 90 && Math.abs(p.lo) <= 180; })}; });
}
function lkShare(name, ps){
  ps = ps.filter(hasLoc); if(!ps.length){ toast("Keine Orte mit Adresse zum Teilen", false); return; }
  lkPack(name, ps).then(function(code){
    var u = location.origin+location.pathname+"#liste="+code, txt = "„"+name+"“ – "+ps.length+(ps.length===1 ? " Ort" : " Orte")+" in Reiseplan";
    if(navigator.share) navigator.share({title:name, text:txt, url:u}).catch(function(){});
    else if(navigator.clipboard) navigator.clipboard.writeText(u).then(function(){ toast("Link zur Liste kopiert", false); }, function(){ toast("Kopieren nicht möglich", false); });
  }, function(){ toast("Link konnte nicht erstellt werden", false); });
}
function lkCheck(){
  var m = /^#liste=([A-Za-z0-9_-]+)$/.exec(location.hash);
  if(m){ lsSet("rp-lkin", m[1]); try { history.replaceState(null, "", location.pathname+location.search); } catch(e){} }
  var code = lsGet("rp-lkin"), g = $("gate"); if(!code || (g && !g.hidden)) return; // erst nach dem Anmelden zeigen
  try { localStorage.removeItem("rp-lkin"); } catch(e){}
  lkUnpack(code).then(function(d){ if(!d.p.length) throw 0; LKIN = d; renderLkIn(); }, function(){ toast("Der Link zur Liste ist unvollständig oder beschädigt.", false); });
}
function renderLkIn(){
  var d = LKIN; if(!d) return; var canW = !noTrip() && !isRO();
  var h = "<div class=\"pop-card lk-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Geteilte Liste\"><div class=\"pop-head\"><h4>"+esc(d.n)+"</h4><button type=\"button\" class=\"x\" data-act=\"lkclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">"+(d.by ? "Geteilt von "+esc(atn(d.by))+" · " : "")+d.p.length+(d.p.length===1 ? " Ort" : " Orte")+"</p><ul class=\"srlist lk-list\">"+
    d.p.map(function(p){ return "<li><span class=\"sric\" style=\"color:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"srt\"><b>"+esc(p.n)+"</b><small>"+esc([CATNAME[p.c], p.addr, p.note].filter(Boolean).join(" · "))+"</small></span></li>"; }).join("")+"</ul>"+
    "<div class=\"pf-acts\">"+(canW ? "<button type=\"button\" class=\"btn g\" data-act=\"lkwish\">In Wunschliste</button>" : "")+"<button type=\"button\" class=\"btn\" data-act=\"lkziel\">Als Ziel merken</button></div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function lkTake(asZiel){
  var d = LKIN; if(!d) return; LKIN = null; closeCatPop(); var n = 0;
  if(asZiel){
    var W = 180, S0 = 90, E = -180, N = -90; d.p.forEach(function(p){ W = Math.min(W, p.lo); E = Math.max(E, p.lo); S0 = Math.min(S0, p.la); N = Math.max(N, p.la); });
    var zid = zielNew(d.n, {id:uid("o"), n:d.n, la:+((S0 + N)/2).toFixed(5), lo:+((W + E)/2).toFixed(5), bb:[W, S0, E, N].map(function(x){ return +x.toFixed(4); })});
    d.p.forEach(function(p){ var q = Object.assign({}, p); if(d.by) q.rec = {by:"", name:d.by}; var r = zielAdd(zid, q); if(r && !r.dup) n++; });
    save(); dirty(); renderAll(); toast(n+(n===1 ? " Ort" : " Orte")+" im Ziel „"+d.n+"“ gemerkt", false); return;
  }
  var t = T(), lid = uid("l"); t.lists.push({id:lid, name:d.n.slice(0, 40)});
  d.p.forEach(function(p){ if(Object.keys(t.places).some(function(k){ return samePl(t.places[k], p); })) return; var id = uid("w"); t.places[id] = {id:id, n:p.n, c:p.c, la:p.la, lo:p.lo, addr:p.addr, note:p.note, list:lid}; if(d.by) t.places[id].rec = {by:"", name:d.by}; n++; });
  save(); dirty(); tab = "wish"; renderAll(); toast(n+(n===1 ? " Ort" : " Orte")+" in der Liste „"+d.n+"“", false);
}
/* ---------- Tagesvorschlag: angezeigte Wünsche nach Nähe auf die (verbleibenden) Reisetage verteilen ---------- */
var DSP = null;
function dsPool(){ return listPool().filter(function(p){ return !dayOf(p.id) && !p.of && !p.park && p.k!=="hotel" && p.c!=="hotel" && p.k!=="photo" && hasLoc(p) && catOk(p.c) && nbMatch(p) && grpOk(p) && qMatch(p); }); }
function dsPlan(ps){
  var tk = todayKeySafe(), ds = days().filter(function(d){ return !tk || d.key >= tk; });
  if(!ds.length || !ps.length) return null;
  var N = ps.length, ex = ds.map(function(d){ return ord(d.key).map(P).filter(function(p){ return p && hasLoc(p) && p.k!=="hotel"; }); });
  var tot = N + ex.reduce(function(a, e){ return a + e.length; }, 0), per = Math.ceil(tot/ds.length);
  var cap = ds.map(function(d, i){ var c = per - ex[i].length; if(d.hint) c = Math.ceil(c/2); return Math.max(0, c); });
  while(cap.reduce(function(a, b){ return a + b; }, 0) < N) cap = cap.map(function(c){ return c + 1; });
  var mid = function(a){ return a.length ? {la:a.reduce(function(s, p){ return s + +p.la; }, 0)/a.length, lo:a.reduce(function(s, p){ return s + +p.lo; }, 0)/a.length} : null; };
  // Startpunkte: vorhandene Stopps eines Tages, sonst möglichst weit auseinanderliegende Wünsche
  var ctr = ex.map(mid), all = mid(ps);
  ds.forEach(function(d, i){ if(ctr[i]) return; var best = null, bd = -1;
    ps.forEach(function(p){ var m = ctr.filter(Boolean).reduce(function(a, c){ return Math.min(a, dist(p, c)); }, ctr.some(Boolean) ? 1e12 : dist(p, all)); if(m > bd){ bd = m; best = p; } });
    ctr[i] = {la:+best.la, lo:+best.lo}; });
  var asg = [];
  for(var it = 0; it < 12; it++){
    var pairs = []; ps.forEach(function(p, a){ ctr.forEach(function(c, b){ pairs.push([dist(p, c), a, b]); }); });
    pairs.sort(function(x, y){ return x[0] - y[0]; });
    var left = cap.slice(), na = []; asg = ps.map(function(){ return -1; });
    pairs.forEach(function(x){ if(asg[x[1]] < 0 && left[x[2]] > 0){ asg[x[1]] = x[2]; left[x[2]]--; } });
    ctr = ds.map(function(d, i){ na = ex[i].concat(ps.filter(function(p, a){ return asg[a]===i; })); return mid(na) || ctr[i]; });
  }
  // je Tag in eine kurze Reihenfolge bringen (nächster Nachbar ab letztem Stopp bzw. Hotel)
  return ds.map(function(d, i){
    var rest = ps.filter(function(p, a){ return asg[a]===i; }), out = [], at = ex[i].length ? ex[i][ex[i].length-1] : d.hotel || null;
    while(rest.length){ var j = 0; if(at){ var bd = 1e12; rest.forEach(function(p, k){ var dd = dist(at, p); if(dd < bd){ bd = dd; j = k; } }); } at = rest[j]; out.push(rest.splice(j, 1)[0]); }
    return {d:d, ps:out, n0:ex[i].length};
  }).filter(function(x){ return x.ps.length; });
}
function openDaySug(){
  var ps = dsPool(); DSP = dsPlan(ps);
  var h = "<div class=\"pop-card ds-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Auf Tage verteilen\"><div class=\"pop-head\"><h4>Auf Tage verteilen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  if(!DSP) h += "<p class=\"note nt-empty\">"+(!ps.length ? "Keine offenen Wünsche mit Ort – die angezeigten Wünsche brauchen eine Adresse." : "Keine Reisetage mehr übrig.")+"</p>";
  else {
    h += "<p class=\"note\" style=\"margin:0 2px 10px\">"+ps.length+(ps.length===1 ? " Wunsch" : " Wünsche")+" nach Nähe gruppiert"+(listPool().filter(function(p){ return !dayOf(p.id) && hasLoc(p); }).length > ps.length ? " (nur die angezeigten)" : "")+". Bereits geplante Stopps bleiben.</p><div class=\"ds-list\">";
    DSP.forEach(function(x){ h += "<div class=\"ds-day\"><div class=\"ds-h\"><span class=\"b"+yel(x.d)+"\" style=\"background:"+dayColor(x.d)+"\">"+x.d.n+"</span><b>"+esc(x.d.lbl)+"</b><small>"+(x.n0 ? x.n0+" geplant + " : "")+x.ps.length+" neu</small></div><p>"+x.ps.map(function(p){ return "<span style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+esc(p.n)+"</span>"; }).join("")+"</p></div>"; });
    h += "</div><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"catclose\">Abbrechen</button><button type=\"button\" class=\"btn\" data-act=\"dsapply\">Übernehmen</button></div>";
  }
  h += "</div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function dsApply(){
  if(!DSP || isRO()) return; var n = 0, snap = snapshot();
  DSP.forEach(function(x){ x.ps.forEach(function(p){ if(P(p.id) && !dayOf(p.id)){ delete T().places[p.id].park; ord(x.d.key).splice(insertIdx(x.d.key), 0, p.id); n++; } }); });
  var nd = DSP.length; DSP = null; closeCatPop();
  save(); dirty(); renderAll(); undoSnap = snap; toast(n+(n===1 ? " Wunsch" : " Wünsche")+" auf "+nd+(nd===1 ? " Tag" : " Tage")+" verteilt", true);
}
function renderWish(){
  var t = T();
  var pool = listPool();
  var nbPool = pool.filter(function(p){ return catOk(p.c); });
  var catPool = pool.filter(nbMatch);
  var cc = {}; catPool.forEach(function(p){ cc[p.c] = (cc[p.c]||0)+1; });
  var keys = nbKeys();
  var nbLabel = !keys.length ? "Alle Bezirke" : keys.length===1 ? keys[0] : keys[0]+" + "+(keys.length-1);
  if(activeList==="stay") activeList = "open"; // früher eigene Liste, jetzt eigener Reiter
  var multi = true;

  // Kopf: Suche + Hinzufügen, darunter eine Zeile Filter-Chips; Details jeweils im Auswahlfenster
  var gs = groups();
  if(wView==="grp" && !gs.length) wView = "cat";
  var h = (k2() ? dayKbs(dayByKey(cur), "wish") : "")+"<div class=\"wtop\"><div class=\"search\" role=\"search\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" id=\"wSearch\" value=\""+esc(wishQuery)+"\" placeholder=\""+(k2() ? "In Gemerkt suchen …" : (activeList==="stay" ? "Unterkünfte" : "Wunschliste")+" durchsuchen …")+"\" aria-label=\"Wunschliste durchsuchen\" autocomplete=\"off\" enterkeyhint=\"search\">"+(wishQuery?"<button type=\"button\" data-act=\"sclear\" aria-label=\"Suche leeren\">×</button>":"")+"</div>"+
    "<button type=\"button\" class=\"wadd\" data-act=\"newwish\" aria-label=\""+(activeList==="stay" ? "Unterkunft" : "Wunsch")+" hinzufügen\" title=\""+(activeList==="stay" ? "Unterkunft" : "Wunsch")+" hinzufügen\">+</button></div>";
  var ck = catKeys();
  var catLbl = catFilter._none ? "Keine Kategorie" : !ck.length ? "Kategorie" : ck.length===1 ? CATNAME[ck[0]] : ck.length+" Kategorien";
  var grpLbl = !grpSel ? "Gruppe" : grpSel==="none" ? "Ohne Gruppe" : (grpName(grpSel) || "Gruppe");
  var sortLbl = wView==="grp" ? "Gruppe" : wView==="dist" ? (wDistDir==="asc" ? "Nächste zuerst" : "Weiteste zuerst") : "Kategorie";
  var chip = function(k, lbl, on){ return "<button type=\"button\" class=\"fchip"+(on?" on":"")+"\" data-act=\"wfilt\" data-k=\""+k+"\" aria-haspopup=\"dialog\">"+esc(lbl)+CHEV+"</button>"; };
  if(k2()) h += gmHead(); else h += "<div class=\"fchips\" role=\"group\" aria-label=\"Filter\">"+
    (multi ? chip("list", activeList==="open" ? "Liste" : activeList==="none" ? "Ohne Liste" : activeList==="stay" ? "Unterkünfte" : listName(activeList), activeList!=="open") : "")+
    (zMulti() ? chip("zf", zfOn() ? (zDated().filter(function(o){ return o.id===wZiel; })[0] || {}).n || "Ziel" : "Ziel", !!zfOn()) : "")+
    chip("nb", !keys.length ? "Bezirke" : keys.length===1 ? keys[0] : keys.length+" Bezirke", keys.length>0)+
    chip("cat", catLbl, ck.length>0)+
    (gs.length ? chip("grp", grpLbl, !!grpSel) : "")+
    "<button type=\"button\" class=\"fchip sort\" data-act=\"wfilt\" data-k=\"sort\" aria-haspopup=\"dialog\">"+ic("sort", "ii")+" Sortiert: "+esc(sortLbl)+CHEV+"</button>"+
    (!isRO() && days().length > 1 ? "<button type=\"button\" class=\"fchip dschip\" data-act=\"dsopen\" aria-haspopup=\"dialog\" title=\"Wünsche nach Nähe auf die Tage verteilen\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"3\" y=\"4.5\" width=\"14\" height=\"12\" rx=\"2\"/><path d=\"M3 8.5h14M7 3v3M13 3v3M7 12h2M11 12h2\"/></svg>Auf Tage verteilen</button>" : "")+
    "<button type=\"button\" class=\"fchip dschip\" data-act=\"lkshare\" title=\"Angezeigte Wünsche als Link teilen\" aria-label=\"Angezeigte Wünsche als Link teilen\">"+ic("share")+"Teilen</button></div>";
  var anyF = keys.length || ck.length || grpSel || activeList!=="open" || wishQuery.trim() || zfOn();
  if(anyF){
    var wAll = wishes().length, wShown = listPool().filter(function(p){ return !dayOf(p.id) && catOk(p.c) && nbMatch(p) && grpOk(p) && qMatch(p); }).length;
    h += "<div class=\"fstat\"><span><b>"+wShown+"</b> von "+wAll+" Wünschen</span><button type=\"button\" class=\"tf-link\" data-act=\"wreset\">Filter zurücksetzen</button>"+(keys.length ? "<button type=\"button\" class=\"tf-link\" data-act=\"nbfit\">Auf Karte</button>" : "")+"</div>";
  }

  if(newList.open){
    h += "<form class=\"f\" id=\"nlForm\"><label><span>Name der neuen Liste</span><input type=\"text\" id=\"nlName\" maxlength=\"40\" value=\""+esc(newList.name)+"\" placeholder=\"z. B. Rooftop-Bars\" autocomplete=\"off\"></label>"+
         "<div class=\"row\"><button class=\"btn\" type=\"submit\">Liste anlegen</button><button class=\"btn g\" type=\"button\" data-act=\"nlcancel\">Abbrechen</button></div></form>";
  }
  if(k2() && !isRO() && !anyF && !newList.open && gmStat==="open") h += gmCards(); // Gemerkt (Ferdinand 08.12.): was zum Tag passt, steht oben
  h += "<div id=\"wishRes\">"+wishResults()+"</div>";
  return h;
}
/* „Passt zu Do, 22. Okt“ – die früheren Vorschläge (Glühbirne) als erster Abschnitt in Gemerkt; „Einplanen“ plant am gewählten Tag ein */
function k2SugBlock(){
  var D = dayByKey(cur); if(!D || allOn()) return "";
  var sug = suggest(cur, 3), HD = D.hotel; if(!sug.length) return "";
  var h = "<div class=\"sec dsugs k2sugs\"><h5>Passt zu "+esc(k2DayLbl(D))+"</h5><div class=\"sugs\">";
  sug.forEach(function(x){
    var where = !x.near ? "" : (HD && x.near===HD) ? fmtDist(x.d)+" vom Hotel · " : (x.near.id && P(x.near.id)) ? fmtDist(x.d)+" von "+x.near.n+" · " : fmtDist(x.d)+" entfernt · ";
    h += "<div class=\"sug\" data-id=\""+x.w.id+"\">"+badge(x.w.c)+"<div class=\"m\"><button type=\"button\" class=\"nm\" data-act=\"focus\">"+esc(x.w.n)+"</button>"+
         "<div class=\"sub\">"+esc(where)+"+"+x.ins.extra+" Min. Umweg</div></div>"+
         "<button type=\"button\" class=\"btn s\" data-act=\"plan\">Tag "+D.n+"</button></div>";
  });
  return h+"</div><h5 class=\"k2all\">Alles Gemerkte</h5></div>";
}
/* ---------- Gemerkt (Telefon, Entwurf C2, Ferdinand 08.12.2026): Kategorien als runde Knöpfe (Mehrfachauswahl), leise Zeile
   mit Status-Menü (Offen/Eingeplant/Zurückgestellt/Aus Zielen) und Ordnen-Menü (Bezirk/Gruppe/Kategorie/Entfernung),
   „Passt zu …“ als Kärtchen-Leiste, Liste in Abschnitten, je Abschnitt nah am Tag zuerst ---------- */
var GMDD = null, gmStat = "open", gmView = /^(nb|grp|cat|dist)$/.test(lsGet("rp-gmview")||"") ? lsGet("rp-gmview") : "nb";
var GMV = {nb:"Bezirk", grp:"Gruppe", cat:"Kategorie", dist:"Entfernung"};
function gmFc(p){ return nbMatch(p) && qMatch(p) && grpOk(p); }
function gmAll(st){ var t = T(), lp = function(p){ return activeList==="open" || inList(p, activeList); };
  if(st==="planned") return Object.keys(t.places).map(P).filter(function(p){ return p && !p.of && p.k!=="slot" && dayOf(p.id) && lp(p); });
  if(st==="parked") return parkedWishes().filter(lp);
  return listPool().filter(function(p){ return !dayOf(p.id); }); }
function gmView0(){ if(gmView==="grp" && !groups().length) return "nb"; if(gmView==="nb" && !gmAll(gmStat).some(function(p){ return !!nbOf(p); })) return "cat"; return gmView; }
// Bezug „nah am Tag“: Stopps des gewählten Tags, sonst Hotel/Ort des Tags, sonst Standort/Hotel der Reise
function gmAnch(){ var D = dayByKey(cur), a = D ? ord(cur).map(P).filter(hasLoc) : [];
  if(!a.length && D && D.hotel && hasLoc(D.hotel)) a = [D.hotel]; if(!a.length && D && D.ort && hasLoc(D.ort)) a = [D.ort];
  if(!a.length){ var rf = distRef(); if(rf) a = [rf.p]; } return a; }
function gmD(p, A){ if(!hasLoc(p) || !A.length) return null; var m = Infinity; A.forEach(function(a){ var d = dist(a, p); if(d < m) m = d; }); return m; }
function gmHead(){
  var base = gmAll(gmStat).filter(gmFc), cc = {}; base.forEach(function(p){ cc[p.c] = (cc[p.c]||0)+1; });
  var ck = catKeys(), all = !ck.length;
  var b = function(act, v, on, ico, lbl, n){ return "<button type=\"button\" class=\"gmc\" data-act=\""+act+"\" data-cat=\""+v+"\" aria-pressed=\""+on+"\"><i>"+ico+"</i><span>"+esc(lbl)+"</span><small>"+n+"</small></button>"; };
  var h = "<div class=\"gm-cats\" role=\"group\" aria-label=\"Kategorien\">"+b("gmcat", "", all, ic("list"), "Alle", base.length);
  CATS.forEach(function(c){ if(cc[c[0]] || catFilter[c[0]]) h += b("gmcat", c[0], !!catFilter[c[0]], icon(c[0]), c[1].split(/ [&+] /)[0], cc[c[0]]||0); });
  var lbl = {open:"Offen", planned:"Schon eingeplant", parked:"Zurückgestellt"}[gmStat], n = gmAll(gmStat).filter(function(p){ return gmFc(p) && catOk(p.c); }).length;
  return h+"</div><div class=\"gm-line\"><button type=\"button\" class=\"gm-st\" data-act=\"gmstpick\" aria-haspopup=\"menu\"><b>"+lbl+" · "+n+"</b>"+CHEV+"</button>"+
    "<button type=\"button\" class=\"gm-so\" data-act=\"gmsortpick\" aria-haspopup=\"menu\">Nach <b>"+GMV[gmView0()]+"</b>"+CHEV+"</button></div>";
}
function gmStMenu(){
  var fc = function(p){ return gmFc(p) && catOk(p.c); }, zo = isRO() ? 0 : zOfferItems(S.cur).length;
  var r = function(v, t, n){ var on = gmStat===v; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"gmst\" data-v=\""+v+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+t+"</b></span><small class=\"gm-n\">"+n+"</small>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  return "<div class=\"vp-h\">Anzeigen</div>"+r("open", "Offen", gmAll("open").filter(fc).length)+r("planned", "Schon eingeplant", gmAll("planned").filter(fc).length)+r("parked", "Zurückgestellt", gmAll("parked").filter(fc).length)+
    (zo ? "<button type=\"button\" role=\"menuitem\" data-act=\"zoffer\"><span class=\"cm-t\"><b>Aus deinen Zielen übernehmen</b></span><small class=\"gm-n\">"+zo+"</small></button>" : "");
}
function gmSortMenu(){
  var v0 = gmView0(), r = function(v){ var on = v0===v; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"gmsort\" data-v=\""+v+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+GMV[v]+"</b></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  var f = function(act, k, t, val){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+act+"\""+(k ? " data-k=\""+k+"\"" : "")+"><span class=\"cm-t\"><b>"+t+"</b>"+(val ? "<small>"+esc(val)+"</small>" : "")+"</span></button>"; };
  var nk = nbKeys(), h = "<div class=\"vp-h\">Ordnen nach</div>"+r("nb")+(groups().length ? r("grp") : "")+r("cat")+r("dist");
  h += "<div class=\"vp-h\">Filter</div>"+f("wfilt", "nb", "Bezirke", nk.length ? nk.join(", ") : "Alle")+(groups().length ? f("wfilt", "grp", "Gruppe", !grpSel ? "Alle" : grpSel==="none" ? "Ohne Gruppe" : grpName(grpSel)) : "")+
    (T().lists.length ? f("wfilt", "list", "Liste", activeList==="open" ? "Alle" : activeList==="none" ? "Ohne Liste" : listName(activeList)) : "")+(zMulti() ? f("wfilt", "zf", "Ziel", zfOn() ? ((zDated().filter(function(o){ return o.id===wZiel; })[0] || {}).n || "") : "Alle") : "");
  if(!isRO()) h += "<div class=\"vp-h\">Aktionen</div>"+(days().length > 1 ? f("dsopen", "", "Auf Tage verteilen") : "")+f("lkshare", "", "Angezeigte teilen")+(groups().length ? f("grpmanage", "", "Gruppen bearbeiten") : "");
  return h;
}
function gmCards(){
  var D = dayByKey(cur); if(!D || allOn()) return "";
  var sug = suggest(cur, 6).filter(function(x){ return catOk(x.w.c) && gmFc(x.w); }).slice(0, 5); if(!sug.length) return "";
  return "<div class=\"gm-sug\"><h5>Passt zu "+esc(k2DayLbl(D))+"</h5><div class=\"gm-cards\">"+sug.map(function(x){
    return "<div class=\"gm-cd\" data-id=\""+x.w.id+"\"><span class=\"wic\">"+icon(x.w.c)+"</span><button type=\"button\" class=\"nm\" data-act=\"focus\">"+esc(x.w.n)+"</button>"+
      "<small>"+(x.near ? fmtDist(x.d)+" · " : "")+"+"+x.ins.extra+" Min.</small><button type=\"button\" class=\"gm-pl\" data-act=\"plan\">+ Tag "+D.n+"</button></div>"; }).join("")+"</div></div>";
}
function gmList(fc){
  var arr = gmAll(gmStat).filter(fc), v = gmView0(), A = gmAnch();
  if(!arr.length) return "<p class=\"empty\">"+(gmStat==="parked" ? "Nichts zurückgestellt." : gmStat==="planned" ? "Noch nichts eingeplant." : "Keine gemerkten Orte für diese Auswahl.")+"</p>";
  var dd = {}; arr.forEach(function(p){ dd[p.id] = gmD(p, A); });
  var byD = function(a, b){ var x = dd[a.id], y = dd[b.id]; if(x==null) return y==null ? a.n.localeCompare(b.n, "de") : 1; if(y==null) return -1; return x - y; };
  var secs = [];
  if(v==="dist") secs.push({t: A.length ? "Nah am Tag zuerst" : "Alle", ps: arr});
  else if(v==="cat") CATS.forEach(function(c){ var ps = arr.filter(function(p){ return p.c===c[0]; }); if(ps.length) secs.push({t:c[1], ps:ps, ic:icon(c[0], "ci")}); });
  else if(v==="grp"){ groups().forEach(function(g){ var ps = arr.filter(function(p){ return inGrp(p, g.id); }); if(ps.length) secs.push({t:g.n, ps:ps, ic:GRPICO}); });
    var r0 = arr.filter(function(p){ return !gidsOf(p).length; }); if(r0.length) secs.push({t:"Ohne Gruppe", ps:r0, last:1}); }
  else { var m = {}; arr.forEach(function(p){ var k = nbOf(p) || ""; (m[k] = m[k] || []).push(p); });
    Object.keys(m).forEach(function(k){ secs.push({t:k || "Ohne Bezirk", ps:m[k], last:!k}); }); }
  secs.forEach(function(s){ s.ps.sort(byD); s.d = dd[s.ps[0].id]; });
  if(v!=="cat") secs.sort(function(a, b){ if(a.last || b.last) return (a.last ? 1 : 0) - (b.last ? 1 : 0); if(a.d==null) return b.d==null ? 0 : 1; if(b.d==null) return -1; return a.d - b.d; });
  GMDD = dd; try { return secs.map(function(s){ return "<div class=\"sec gm-sec\"><h4>"+(s.ic||"")+"<span>"+esc(s.t)+" · "+s.ps.length+"</span>"+(s.d!=null && v!=="dist" ? "<small>"+fmtDist(s.d)+"</small>" : "")+"</h4><ul class=\"wl\">"+s.ps.map(wishRow).join("")+"</ul></div>"; }).join(""); } finally { GMDD = null; }
}
/* Filter der Wunschliste als Auswahlfenster */
var wfiltK = "";
function openWFilt(k){
  wfiltK = k; if(k==="nb"){ openNbPop(); return; }
  var pool = listPool().filter(function(p){ return !dayOf(p.id); }), titles = {cat:"Kategorie", grp:"Gruppe", list:"Liste", sort:"Sortieren nach", zf:"Ziel"};
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+titles[k]+"\"><div class=\"pop-head\"><h4>"+titles[k]+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list wfl\">";
  var row = function(act, attr, on, lbl, cnt, ic){ return "<button type=\"button\" data-act=\""+act+"\" "+attr+" aria-pressed=\""+on+"\">"+(ic||"<span class=\"box\"></span>")+"<span>"+lbl+"</span>"+(cnt!=null ? "<small>"+cnt+"</small>" : "")+"</button>"; };
  if(k==="zf"){
    var zb = pool.filter(function(p){ return catOk(p.c) && grpOk(p) && qMatch(p); }), zc = {}; zb.forEach(function(p){ var o = zielOfP(p); if(o) zc[o.id] = (zc[o.id]||0)+1; });
    h += row("wzf", "data-z=\"\"", !zfOn(), "Alle Ziele", zb.length);
    zDated().forEach(function(o){ h += row("wzf", "data-z=\""+esc(o.id)+"\"", wZiel===o.id, ic("pin", "ii")+" "+esc(o.n)+" <small class=\"zf-d\">"+esc(shortD(o.from)+(o.to ? "–"+shortD(o.to) : ""))+"</small>", zc[o.id]||0); });
    h += "</div></div>";
  } else if(k==="cat"){
    var base = pool.filter(function(p){ return nbMatch(p) && grpOk(p) && qMatch(p); }), cc = {}; base.forEach(function(p){ cc[p.c] = (cc[p.c]||0)+1; });
    h += row("wcat", "data-cat=\"\"", !catAny(), "Alle Kategorien", base.length);
    CATS.forEach(function(c){ if(cc[c[0]] || catFilter[c[0]]) h += row("wcat", "data-cat=\""+c[0]+"\"", !!catFilter[c[0]], icon(c[0],"ci")+" "+esc(c[1]), cc[c[0]]||0); });
    h += "</div><p class=\"note\" style=\"margin:8px 2px 0\">Mehrere möglich.</p><div class=\"row\" style=\"margin-top:8px\"><button type=\"button\" class=\"btn\" data-act=\"catclose\">Fertig</button></div></div>";
  } else if(k==="grp"){
    var base2 = pool.filter(function(p){ return catOk(p.c) && nbMatch(p) && qMatch(p); }), gc = {}; base2.forEach(function(p){ var gg = gidsOf(p); if(!gg.length) gg = ["none"]; gg.forEach(function(g){ gc[g] = (gc[g]||0)+1; }); });
    h += row("wgrp", "data-g=\"\"", !grpSel, "Alle Gruppen", base2.length);
    groups().forEach(function(g){ h += row("wgrp", "data-g=\""+g.id+"\"", grpSel===g.id, ic("group", "ii")+" "+esc(g.n), gc[g.id]||0); });
    h += row("wgrp", "data-g=\"none\"", grpSel==="none", "Ohne Gruppe", gc.none||0);
    h += "</div><div class=\"row\" style=\"margin-top:8px\"><button type=\"button\" class=\"btn g\" data-act=\"grpmanage\">Gruppen bearbeiten</button></div></div>";
  } else if(k==="list"){
    h += row("wlist", "data-l=\"open\"", activeList==="open", "Alle offenen Wünsche", wishes().length);
    T().lists.forEach(function(l){ h += row("wlist", "data-l=\""+l.id+"\"", activeList===l.id, esc(l.name), openCount(l.id)); });
    if(openCount("none") || activeList==="none") h += row("wlist", "data-l=\"none\"", activeList==="none", "Ohne Liste", openCount("none"));
    h += "</div></div>";
  } else {
    h += row("wsort", "data-v=\"cat\"", wView==="cat", "Kategorie");
    if(groups().length) h += row("wsort", "data-v=\"grp\"", wView==="grp", "Gruppe");
    h += row("wsort", "data-v=\"dist:asc\"", wView==="dist" && wDistDir==="asc", "Entfernung – nächste zuerst");
    h += row("wsort", "data-v=\"dist:desc\"", wView==="dist" && wDistDir==="desc", "Entfernung – weiteste zuerst");
    var rf = distRef(); h += "</div>"+(rf ? "<p class=\"note\" style=\"margin:8px 2px 0\">Entfernung ab "+esc(rf.lbl)+" (Luftlinie).</p>" : "")+"</div>";
  }
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
/* ---------- Eigene Gruppen (z. B. „Central Park“) ---------- */
var grpSel = "", wView = /^(grp|dist)$/.test(lsGet("rp-wview")||"") ? lsGet("rp-wview") : "cat";
function groups(){ var g = T().groups || {}; return Object.keys(g).map(function(k){ return {id:k, n:g[k].n}; }).sort(function(a, b){ return a.n.localeCompare(b.n, "de"); }); }
var GRPICO = ic("group");
function grpName(gid){ var g = (T().groups||{})[gid]; return g ? g.n : ""; }
// Ein Ort kann in mehreren Gruppen sein: p.g ist eine Gruppen-ID (ältere Daten, auch bei genau einer Gruppe) oder eine Liste von IDs
function gidsOf(p){ var g = p && p.g, gs = T().groups || {}; return (Array.isArray(g) ? g : g ? [g] : []).filter(function(x, i, a){ return typeof x==="string" && gs[x] && a.indexOf(x)===i; }).sort(function(a, b){ return gs[a].n.localeCompare(gs[b].n, "de"); }); }
function grpNames(p){ return gidsOf(p).map(grpName).join(", "); }
function inGrp(p, gid){ var g = p && p.g; return Array.isArray(g) ? g.indexOf(gid) > -1 : g===gid; }
function setGids(p, a){ if(!a.length) delete p.g; else p.g = a.length===1 ? a[0] : a; }
function grpOk(p){ if(grpSel && grpSel!=="none" && !grpName(grpSel)) grpSel = ""; return !grpSel || (grpSel==="none" ? !gidsOf(p).length : inGrp(p, grpSel)); }
var grpTarget = null, grpEdit = null;
function openGrpPop(pid){
  grpTarget = pid || null;
  var p = pid && P(pid), cur0 = p ? gidsOf(p) : null, gs = groups();
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppen\"><div class=\"pop-head\"><h4>"+(p ? "Gruppen für "+esc(p.n) : "Gruppen verwalten")+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list glist\">";
  if(p) h += "<button type=\"button\" data-act=\"grpset\" data-g=\"\" aria-pressed=\""+(!cur0.length)+"\"><span>Keine Gruppe</span></button>";
  gs.forEach(function(g){
    var cnt = Object.keys(T().places).filter(function(k){ return !T().places[k].of && inGrp(T().places[k], g.id); }).length;
    h += "<div class=\"grow\">"+(p ? "<button type=\"button\" data-act=\"grpset\" data-g=\""+g.id+"\" aria-pressed=\""+(cur0.indexOf(g.id) > -1)+"\"><span class=\"gtx\"><span>"+esc(g.n)+"</span><em class=\"gpr\">"+(grpIsOrt(g.id) ? "Ort" : "Thema")+(grpProgTxt(g.id) ? " · "+grpProgTxt(g.id) : "")+"</em></span><small>"+cnt+"</small></button>" : "<span class=\"gname\">"+esc(g.n)+" <small>"+cnt+"</small><em class=\"gpr\">"+(grpIsOrt(g.id) ? "Ort" : "Thema")+(grpProgTxt(g.id) ? " · "+grpProgTxt(g.id) : "")+"</em></span>")+
         "<button type=\"button\" class=\"gedbtn\" data-act=\"grpedit\" data-g=\""+g.id+"\" aria-label=\"Gruppe umbenennen oder löschen\">"+ic("edit", "ii")+"</button></div>";
  });
  h += gsMenuRows();
  if(!gs.length) h += "<p class=\"note\">Noch keine Gruppen. Lege unten die erste an, z. B. „Central Park“.</p>";
  else if(p) h += "<p class=\"note\">Mehrere Gruppen möglich.</p>";
  h += "</div><form class=\"gnew\" id=\"grpNew\"><input type=\"text\" id=\"grpNewIn\" maxlength=\"40\" placeholder=\"Neue Gruppe\" autocomplete=\"off\"><button type=\"submit\" class=\"btn s\">"+(p ? "Anlegen &amp; zuordnen" : "Anlegen")+"</button>"+grpKindSeg("grpnk", GRPNEWK, "")+"</form></div>";
  // „Gruppe bearbeiten“ (Stift): eigener Bereich von unten ÜBER dem Gruppen-Menü (Ferdinand 08.12.2026), nicht mehr als Formular in der Liste
  var ge = grpEdit && (T().groups||{})[grpEdit];
  if(ge){ var rin = $("grpRenIn"), nv = rin && rin.closest("[data-g=\""+grpEdit+"\"]") ? rin.value : ge.n, gp = grpProg(grpEdit);
    h += "<div class=\"ge-dim\" data-act=\"grpeditx\"></div><div class=\"pop-card ge-sh\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppe bearbeiten\"><div class=\"pop-head\"><h4>Gruppe bearbeiten</h4><button type=\"button\" class=\"x\" data-act=\"grpeditx\" aria-label=\"Schließen\">×</button></div>"+
      "<form class=\"ge-f\" id=\"grpRen\" data-g=\""+grpEdit+"\"><label class=\"ge-l\" for=\"grpRenIn\">Name</label><input type=\"text\" id=\"grpRenIn\" value=\""+esc(nv)+"\" maxlength=\"40\" autocomplete=\"off\">"+
      "<div class=\"ge-l\">Art</div>"+grpKindSeg("grpkind", grpIsOrt(grpEdit) ? "o" : "t", grpEdit)+
      "<p class=\"ge-n\">"+gp.n+(gp.n===1 ? " Ort" : " Orte")+(grpProgTxt(grpEdit) ? " · "+grpProgTxt(grpEdit) : "")+"</p>"+
      "<button type=\"submit\" class=\"btn ge-ok\">Sichern</button></form>"+
      "<button type=\"button\" class=\"btn deltrip ge-del\" data-act=\"grpdel\" data-g=\""+grpEdit+"\">"+ic("del")+"Gruppe löschen</button></div>"; }
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
// gid leer = aus allen Gruppen nehmen; sonst Gruppe an- oder abwählen (on: true = nur hinzufügen)
function setGroup(pid, gid, on){ var p = T().places[pid]; if(!p) return; var a = Array.isArray(p.g) ? p.g.slice() : p.g ? [p.g] : [], i = a.indexOf(gid);
  if(!gid) a = []; else if(i < 0) a.push(gid); else if(!on) a.splice(i, 1);
  setGids(p, a); save(); }
/* ---------- Gruppen am Tag (z. B. viele Fotospots an der Brooklyn Bridge): eine Reise-Gruppe gilt an einem Tag als zusammengehörig (T().dg[Tag] = {gid:1}).
   Tagesplan: Kopfzeile über den Spots, Tagebuch: ein aufklappbarer Eintrag. Karte, Route und Reihenfolge bleiben einzelne Orte. ---------- */
function dgOf(k){ var o = (T().dg||{})[k] || {}; return Object.keys(o).filter(function(g){ return o[g] && grpName(g); }).sort(function(a, b){ return grpName(a).localeCompare(grpName(b), "de"); }); }
function dgRoot(id){ return T().places[rootOf(id)] || P(id); } // Besuche (p.of) gehören zur Gruppe ihres Orts
function dgFor(k, id){ var gs = dgOf(k), p; if(!gs.length || isHStop(id) || !(p = dgRoot(id))) return ""; for(var i = 0; i < gs.length; i++) if(inGrp(p, gs[i])) return gs[i]; return ""; }
function dgMembers(k, gid){ return ord(k).filter(function(id){ return P(id) && dgFor(k, id)===gid; }); }
function dgSetIn(p, gid, on){ var a = Array.isArray(p.g) ? p.g.slice() : p.g ? [p.g] : [], i = a.indexOf(gid); if(on && i < 0) a.push(gid); else if(!on && i > -1) a.splice(i, 1); else return; setGids(p, a); }
function dgHead(k, gid, n){ var nm = esc(grpName(gid)), in0 = GRPICO+"<b>"+nm+"</b><small>"+n+(n===1 ? " Spot" : " Spots")+"</small>";
  return "<li class=\"dgh\">"+(isRO() ? "<span class=\"dgh-b\">"+in0+"</span>" : "<button type=\"button\" class=\"dgh-b\" data-act=\"dgedit\" data-day=\""+k+"\" data-g=\""+gid+"\" aria-label=\"Gruppe "+nm+" bearbeiten\">"+in0+ic("edit", "ii")+"</button>")+"</li>"; }
var DG = null;
function openDgPop(k, gid, pid){
  if(!dayByKey(k) || isRO()) return;
  var sel = {}, n = "";
  if(gid && grpName(gid)){ dgMembers(k, gid).forEach(function(x){ sel[x] = 1; }); n = grpName(gid); }
  else { gid = "";
    // Vorschlag: vorhandene Reise-Gruppe des Spots, sonst der Spot selbst
    var g0 = pid && dgRoot(pid) ? gidsOf(dgRoot(pid))[0] : "";
    if(g0){ n = grpName(g0); ord(k).forEach(function(x){ if(P(x) && !isHStop(x) && inGrp(dgRoot(x), g0)) sel[x] = 1; }); }
    if(pid) sel[pid] = 1; }
  DG = {k:k, gid:gid, sel:sel, n:n}; renderDgPop();
}
function renderDgPop(){
  if(!DG) return; var D = dayByKey(DG.k); if(!D){ DG = null; return; }
  var inp = $("dgName"); if(inp) DG.n = inp.value;
  var L = document.querySelector("#catPop .dg-list"), st = L ? L.scrollTop : 0;
  var ids = ord(DG.k).filter(function(id){ return P(id) && !isHStop(id); }), ns = ids.filter(function(id){ return DG.sel[id]; }).length;
  var h = "<div class=\"pop-card dg-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Spots gruppieren\"><div class=\"pop-head\"><h4>"+(DG.gid ? "Gruppe am Tag "+D.n : "Spots gruppieren · Tag "+D.n)+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<form class=\"gnew\" id=\"dgForm\"><input type=\"text\" id=\"dgName\" maxlength=\"40\" placeholder=\"Name, z. B. Brooklyn Bridge\" value=\""+esc(DG.n)+"\" autocomplete=\"off\" aria-label=\"Name der Gruppe\"></form>"+
    "<p class=\"note dg-hint\">Im Tagebuch stehen die Spots dann als ein aufklappbarer Eintrag. Auf der Karte bleiben sie einzeln.</p>"+
    "<div class=\"pop-list glist dg-list\">"+ids.map(function(id){ var p = P(id); return "<button type=\"button\" data-act=\"dgtog\" data-pid=\""+id+"\" aria-pressed=\""+!!DG.sel[id]+"\"><span class=\"cic\">"+icon(p.c)+"</span><span>"+esc(p.n)+"</span></button>"; }).join("")+"</div>"+
    "<button type=\"button\" class=\"btn dg-ok\" data-act=\"dgsave\""+(ns < 2 ? " aria-disabled=\"true\"" : "")+">"+(DG.gid ? "Speichern" : "Gruppieren")+(ns ? " · "+ns+(ns===1 ? " Spot" : " Spots") : "")+"</button>"+
    (DG.gid ? "<button type=\"button\" class=\"btn deltrip dg-del\" data-act=\"dgdel\">"+ic("del")+"Gruppe auflösen</button>" : "")+"</div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
  var L2 = document.querySelector("#catPop .dg-list"); if(L2 && st) L2.scrollTop = st;
}
function dgSave(){
  if(!DG) return; var t = T(), k = DG.k, inp = $("dgName"), nm = ((inp && inp.value) || "").trim().slice(0, 40);
  var sel = ord(k).filter(function(id){ return DG.sel[id] && P(id) && !isHStop(id); });
  if(sel.length < 2){ toast("Wähle mindestens zwei Spots", false); return; }
  if(!nm){ toast("Gib der Gruppe einen Namen", false); if(inp) inp.focus(); return; }
  t.groups = t.groups || {};
  var gid = DG.gid && t.groups[DG.gid] ? DG.gid : "";
  if(gid){ if(t.groups[gid].n!==nm) t.groups[gid] = Object.assign({}, t.groups[gid], {n:nm}); }
  else { var ex = groups().filter(function(g){ return g.n.toLowerCase()===nm.toLowerCase(); })[0]; gid = ex ? ex.id : uid("g"); if(!ex) t.groups[gid] = {n:nm, k:"o"}; }
  // Mitglieder = gewählte Spots des Tages; abgewählte Spots dieses Tages verlassen die Gruppe
  ord(k).forEach(function(id){ var p = P(id) && !isHStop(id) ? dgRoot(id) : null; if(p) dgSetIn(p, gid, sel.indexOf(id) > -1); });
  // die Spots rücken im Tagesplan zusammen, an die Stelle des ersten
  var o = ord(k), first = -1; o.forEach(function(id, i){ if(first < 0 && sel.indexOf(id) > -1) first = i; });
  var rest = o.filter(function(id){ return sel.indexOf(id) < 0; }), before = o.slice(0, first).filter(function(id){ return sel.indexOf(id) < 0; }).length;
  t.order[k] = rest.slice(0, before).concat(sel, rest.slice(before));
  t.dg = t.dg || {}; t.dg[k] = Object.assign({}, t.dg[k] || {}); t.dg[k][gid] = 1;
  DG = null; closeCatPop(); save(); renderSheet(); renderCard(); scheduleOverlay(); if(jp && !$("jPop").hidden) renderJPop();
  toast("„"+nm+"“: "+sel.length+" Spots gruppiert", false);
}
function dgDel(){
  if(!DG || !DG.gid) return; var k = DG.k, gid = DG.gid;
  askConfirm("Gruppe auflösen?", "Die Spots bleiben im Tagesplan und im Tagebuch, nur nicht mehr zusammengefasst.", "Auflösen", function(){
    var t = T(); if(t.dg && t.dg[k]){ var o = Object.assign({}, t.dg[k]); delete o[gid]; if(Object.keys(o).length) t.dg[k] = o; else delete t.dg[k]; }
    DG = null; closeCatPop(); save(); renderSheet(); renderCard(); toast("Gruppe aufgelöst", false); });
}
function norm(s){ return String(s||"").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"").replace(/[’']/g,"'"); }
function qMatch(p){
  if(!wishQuery.trim()) return true;
  var hay = norm([p.n, p.addr, p.note, CATNAME[p.c], nbOf(p), listName(p.list), grpNames(p)].join(" "));
  return norm(wishQuery).split(/\s+/).filter(Boolean).every(function(w){ return hay.indexOf(w) > -1; });
}
function hl(text){
  var q = norm(wishQuery).trim(); if(!q) return esc(text);
  var t = String(text||""), n = norm(t), out = "", i = 0, words = q.split(/\s+/).filter(Boolean);
  // einfache Markierung: längstes passendes Wort im Namen hervorheben
  var w = words.sort(function(a,b){ return b.length-a.length; })[0], k = n.indexOf(w);
  if(k < 0 || n.length !== t.length) return esc(t);
  return esc(t.slice(0,k))+"<mark>"+esc(t.slice(k,k+w.length))+"</mark>"+esc(t.slice(k+w.length));
}
function wishResults(){
  var pool = listPool(), keys = nbKeys(), q = wishQuery.trim();
  var fc = function(p){ return catOk(p.c) && nbMatch(p) && qMatch(p) && grpOk(p); };
  var byCat = function(arr){
    var out = "";
    if(wView==="dist"){
      var rf = distRef();
      if(!rf) return "<p class=\"note\">Für die Entfernung fehlt ein Bezugspunkt: Standort freigeben oder ein Hotel mit Lage eintragen.</p><ul class=\"wl\">"+arr.map(wishRow).join("")+"</ul>";
      var withD = arr.map(function(p){ return {p:p, d: hasLoc(p) ? dist(rf.p, p) : null}; });
      withD.sort(function(a, b){ if(a.d==null) return b.d==null ? 0 : 1; if(b.d==null) return -1; return wDistDir==="asc" ? a.d-b.d : b.d-a.d; });
      return "<p class=\"note wref\">Luftlinie ab "+esc(rf.lbl)+" · "+(wDistDir==="asc" ? "nächste zuerst" : "weiteste zuerst")+"</p><ul class=\"wl\">"+withD.map(function(x){ return wishRow(x.p); }).join("")+"</ul>";
    }
    if(wView==="grp"){
      groups().forEach(function(g){ var ws = arr.filter(function(p){ return inGrp(p, g.id); }); if(ws.length) out += "<div class=\"sec\">"+grpBar(g.id)+"<ul class=\"wl\">"+ws.map(wishRow).join("")+"</ul></div>"; });
      var rest = arr.filter(function(p){ return !gidsOf(p).length; });
      if(rest.length) out += "<div class=\"sec\"><h4>Ohne Gruppe · "+rest.length+"</h4><ul class=\"wl\">"+rest.map(wishRow).join("")+"</ul></div>";
      return out;
    }
    CATS.forEach(function(c){ var ws = arr.filter(function(p){ return p.c===c[0]; }); if(ws.length) out += "<div class=\"sec\"><h4>"+icon(c[0],"ci")+esc(c[1])+" · "+ws.length+"</h4><ul class=\"wl\">"+ws.map(wishRow).join("")+"</ul></div>"; });
    return out;
  };
  var h = grpSel && grpSel!=="none" && wView!=="grp" && grpName(grpSel) ? grpBar(grpSel) : "";
  if(k2() && !q) return h + gmList(fc);
  if(q){
    // Bei einer Suche auch schon eingeplante Orte finden
    var all = Object.keys(T().places).map(P).filter(function(p){ return !p.of && p.k!=="slot" && (activeList==="open" || inList(p, activeList)) && fc(p); });
    h += "<p class=\"note\">"+all.length+(all.length===1?" Treffer":" Treffer")+" für „"+esc(q)+"“</p>";
    return h + (all.length ? byCat(all) : "<p class=\"empty\">Nichts gefunden. Suche nach Name, Adresse, Bezirk, Kategorie oder einem Wort aus der Notiz.</p>");
  }
  // oben drei kleine Kacheln: gemerkte Orte aus den Zielen übernehmen („Erstmal nicht“ beim Anlegen), schon eingeplante (nochmal besuchen),
  // zurückgestellte; Eingeplant/Zurückgestellt klappen ihre Liste direkt unter den Kacheln auf
  var zo = isRO() ? -1 : zOfferItems(S.cur).length;
  var pl = activeList==="open" ? Object.keys(T().places).map(P).filter(function(p){ return !p.of && p.k!=="slot" && dayOf(p.id) && fc(p); }) : null;
  var pk = parkedWishes().filter(function(p){ return (activeList==="open" || inList(p, activeList)) && fc(p); });
  if(zo > 0 || (pl && pl.length) || pk.length){
    var tile = function(act, n, t, on, tip){ return "<button type=\"button\" class=\"wtile"+(on ? " on" : "")+"\" data-act=\""+act+"\""+(n ? "" : " disabled")+(on!=null ? " aria-pressed=\""+on+"\"" : "")+" title=\""+tip+"\"><b>"+n+"</b><span>"+t+"</span></button>"; };
    h += "<div class=\"wtiles\">"+(zo > -1 ? tile("zoffer", zo, "Im Ziel gemerkt", null, "Gemerkte Orte aus deinen Zielen übernehmen") : "")+
      (pl ? tile("wplanned", pl.length, "Eingeplant", wPlannedOpen && pl.length > 0, "Schon eingeplante Orte – nochmal besuchen") : "")+
      tile("wparked", pk.length, "Zurückgestellt", wParkedOpen && pk.length > 0, "Zurückgestellte Wünsche ein- oder ausblenden")+"</div>";
    if(pl && pl.length && wPlannedOpen) h += "<div class=\"sec\"><h4>Schon eingeplant · nochmal besuchen</h4><ul class=\"wl\">"+pl.map(wishRow).join("")+"</ul></div>";
    if(pk.length && wParkedOpen) h += "<div class=\"sec wpark\"><h4>Zurückgestellt</h4><ul class=\"wl\">"+pk.map(wishRow).join("")+"</ul></div>";
  }
  var open = pool.filter(function(p){ return !dayOf(p.id) && fc(p); });
  h += open.length ? byCat(open) : activeList==="stay" && !catAny() && !keys.length ? "<p class=\"empty\">Noch keine Unterkünfte. Sammle hier mögliche Unterkünfte mit „+“ oder über die Suche (Kategorie Unterkunft). Bewerten, Fotos und Empfehlen wie bei jedem Ort; die gewählte übernimmst du als Hotel der Reise.</p>" : "<p class=\"empty\">"+(catAny()||keys.length?"Keine offenen Wünsche für diesen Filter.":"Noch keine offenen Wünsche. Lege oben den ersten an.")+"</p>";
  if(activeList!=="open"){
    var planned = pool.filter(function(p){ return !p.of && p.k!=="slot" && dayOf(p.id) && fc(p); });
    if(planned.length) h += "<div class=\"sec\"><h4>Schon eingeplant · "+planned.length+"</h4><ul class=\"wl\">"+planned.map(wishRow).join("")+"</ul></div>";
    if(activeList!=="none" && activeList!=="stay") h += "<div class=\"row\">"+confirmBtn("dell:"+activeList, "Liste löschen", "Liste wirklich löschen? Wünsche bleiben erhalten.", "dellist")+"</div>";
  }
  return h;
}
function openNbPop(){
  if(DEST) destNeed("nb");
  var pool = listPool().filter(function(p){ return catOk(p.c); });
  var nc = {}; pool.forEach(function(p){ var n = nbOf(p); if(n) nc[n] = (nc[n]||0)+1; });
  var names = Object.keys(nc).sort(function(a,b){ return nc[b]-nc[a] || (a<b?-1:1); });
  nbKeys().forEach(function(n){ if(!nc[n]) names.push(n); });
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Bezirk wählen\"><div class=\"pop-head\"><h4>Bezirk wählen</h4><button type=\"button\" class=\"x\" data-act=\"nbdone\" aria-label=\"Schließen\">×</button></div>";
  h += "<p class=\"note\" style=\"margin:0 0 6px\">Mehrere möglich. Ausgewählte Bezirke leuchten auf der Karte.</p><div class=\"pop-list\">";
  names.forEach(function(n){ h += "<button type=\"button\" class=\"nbrow\" data-act=\"nbpick\" data-nb=\""+esc(n)+"\" aria-pressed=\""+(!!nbSel[n])+"\"><span class=\"box\"></span><span>"+esc(n)+"</span><small>"+(nc[n]||0)+"</small></button>"; });
  if(!names.length) h += "<p class=\"empty\">Keine Wünsche mit Ort für diesen Filter.</p>";
  h += "</div><div class=\"row\" style=\"margin-top:10px\"><button type=\"button\" class=\"btn\" data-act=\"nbdone\">Fertig</button>"+(nbKeys().length?"<button type=\"button\" class=\"btn g\" data-act=\"nbreset\">Alle Bezirke</button>":"")+"</div></div>";
  var st = $("catPop").querySelector(".pop-list"), top = st ? st.scrollTop : 0;
  $("catPop").innerHTML = h; $("catPop").hidden = false;
  var nl = $("catPop").querySelector(".pop-list"); if(nl) nl.scrollTop = top;
}
function fitNbs(ns){
  var pts = [];
  ns.forEach(function(n){ var i = nbByName(n); if(i<0) return; NBPTS[i].forEach(function(r){ r.forEach(function(q){ pts.push({la: LAT0 - q[1]/KM, lo: q[0]/(COS*KM) - 74}); }); }); });
  if(pts.length) fitPoints(pts, 1);
}
/* Ort löschen (Wischen und Menü): Ort samt allem, was an ihm hängt (Ferdinand 08.12.2026, Analyse Punkt 5).
   Sofort aus der Reise: Tag, erledigt, Zeiten, Bewertungen (alt + je Person), Overrated, Notizen, Privat-Merker, Foto-Liste,
   Bildunterschriften, Routen-Einstellungen der Wege zu/von dem Ort (Kopien mit of: sehen die Bewertung des gelöschten Hauptorts
   ohnehin nicht mehr, rootOf fällt auf die Kopie zurück). Die Fotos selbst (Gerät + Konto) erst, wenn „Rückgängig“ abgelaufen ist (undoLater). */
function placePurge(t, id){
  var ph = ((t.photos||{})[id]||[]).slice();
  delete t.places[id];
  Object.keys(t.order||{}).forEach(function(dk){ t.order[dk] = (t.order[dk]||[]).filter(function(x){ return x!==id; }); });
  ["done","times","photos","privP","rating","overrated","notes","privN"].forEach(function(k){ if(t[k]) delete t[k][id]; });
  ["rateU","overU"].forEach(function(k){ Object.keys(t[k]||{}).forEach(function(u){ if(t[k][u]) delete t[k][u][id]; }); });
  ["legMode","legAlt","legOpt","legLine","via"].forEach(function(k){ Object.keys(t[k]||{}).forEach(function(lk){ if(lk.split(/\|?>/).indexOf(id)>-1) delete t[k][lk]; }); });
  ph.forEach(function(x){ if(t.capt) delete t.capt[x]; if(t.privPh) delete t.privPh[x]; });
  if(t.cover && t.cover.ph && ph.indexOf(t.cover.ph)>-1) delete t.cover;
  return ph;
}
/* Fotos endgültig löschen: Gerät (Zwischenspeicher, IndexedDB) und Konto (Warteschlange → trips/{id}/photos) */
function phPurge(ids){
  if(!ids || !ids.length) return;
  var q = phQueue(); q.up = q.up.filter(function(x){ return ids.indexOf(x) < 0; });
  ids.forEach(function(id){ delete PHC[id]; idbDo("readwrite", function(st){ st.delete(id); }).catch(function(){}); if(q.del.indexOf(id) < 0) q.del.push(id); });
  phSaveQ(q); phFlush();
}
function deletePlace(id){
  var p = P(id); if(!p) return;
  undoSnap = snapshot();
  var ph = placePurge(T(), id);
  if(sel===id) sel = null; confirmKey = null;
  save(); toast(p.n+" gelöscht", true); undoLater(function(){ phPurge(ph); }); renderAll();
}
/* Wunschliste: nach links wischen zeigt „Löschen“, weit wischen löscht direkt */
(function(){
  var sw = null, openRow = null;
  function closeOpen(except){ if(openRow && openRow!==except){ var oc = openRow.querySelector(".swc,.stc"); if(oc) oc.style.transform = ""; openRow.classList.remove("open","swl-on","swr-on"); openRow = null; } }
  document.addEventListener("touchstart", function(e){
    if(isRO()){ sw = null; return; }
    var c = e.target.closest && (e.target.closest(".wi.sw .swc") || e.target.closest("li.st > .stc"));
    if(!c || e.target.closest(".grip,select,input,textarea") || (e.target.closest("ol.plan") && e.target.closest("ol.plan").classList.contains("sorting"))){ if(!(e.target.closest && e.target.closest(".swdel,.swl,.swr"))) closeOpen(null); sw = null; return; }
    var li = c.parentNode; closeOpen(li);
    var t = e.touches[0], two = li.classList.contains("st") && !li.classList.contains("done") && !li.classList.contains("plh"); // erledigt: nicht per Wisch zurück in die Wunschliste
    sw = {li:li, c:c, x:t.clientX, y:t.clientY, base: li.classList.contains("open") ? (li.classList.contains("swl-on") ? 88 : -88) : 0, mode:null, dx:0, w:li.offsetWidth, two:two};
  }, {passive:true});
  document.addEventListener("touchmove", function(e){
    if(!sw) return;
    if(sorting){ sw.c.style.transform = ""; sw = null; return; } // Ort wird gerade verschoben (2 s gehalten)
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = Math.abs(dx) > Math.abs(dy) ? "h" : "v"; if(sw.mode==="h") sw.c.style.transition = "none"; }
    if(sw.mode!=="h") return;
    e.preventDefault();
    sw.dx = Math.min(sw.two ? sw.w : 0, Math.max(-sw.w, sw.base + dx));
    sw.c.style.transform = "translateX("+sw.dx+"px)";
    sw.li.classList.toggle("far", Math.abs(sw.dx) > sw.w*0.55);
    // „Löschen“ rechts zeigt jede Zeile beim Wischen nach links – auch Platzhalter und erledigte Stopps (die nur nicht zurück in die Wunschliste können)
    sw.li.classList.toggle("swr-on", sw.dx < 0); if(sw.two) sw.li.classList.toggle("swl-on", sw.dx > 0);
  }, {passive:false});
  function end(){
    if(!sw) return; var s0 = sw; sw = null;
    if(s0.mode!=="h") return;
    s0.c.style.transition = "";
    s0.li.classList.remove("far");
    var pid0 = s0.li.getAttribute("data-id");
    if(s0.dx < -s0.w*0.55){ s0.c.style.transform = "translateX(-100%)"; setTimeout(function(){ deletePlace(pid0); }, 180); return; }
    if(s0.two && s0.dx > s0.w*0.55){ s0.c.style.transform = "translateX(100%)"; setTimeout(function(){ unplan(pid0); renderAll(); }, 180); return; }
    if(s0.dx < -50){ s0.c.style.transform = "translateX(-88px)"; s0.li.classList.add("open"); openRow = s0.li; }
    else if(s0.two && s0.dx > 50){ s0.c.style.transform = "translateX(88px)"; s0.li.classList.add("open"); openRow = s0.li; }
    else { s0.c.style.transform = ""; s0.li.classList.remove("open","swl-on","swr-on"); if(openRow===s0.li) openRow = null; }
    // ein Wisch soll keinen Klick auslösen
    var block = function(ev){ ev.stopPropagation(); ev.preventDefault(); document.removeEventListener("click", block, true); };
    document.addEventListener("click", block, true); setTimeout(function(){ document.removeEventListener("click", block, true); }, 350);
  }
  document.addEventListener("touchend", end); document.addEventListener("touchcancel", end);
})();
var wPlannedOpen = false;
var wDistDir = lsGet("rp-wdir")==="desc" ? "desc" : "asc";
function distRef(){
  if(me && hasLoc(me)) return {p:me, lbl:"deinem Standort"};
  var D = dayByKey(cur); if(D && D.hotel && hasLoc(D.hotel)) return {p:D.hotel, lbl:D.hotel.n || "dem Hotel"};
  var h = T().hotels.filter(hasLoc)[0]; if(h) return {p:h, lbl:h.n};
  var o = T().orte.filter(hasLoc)[0]; return o ? {p:o, lbl:o.n} : null;
}
function wishRow(p){
  var dk = dayOf(p.id), D = dayByKey(cur), dd = dk && dayByKey(dk);
  var vs = dk ? visitsOf(p.id) : [];
  var right = dd ? "<span class=\"vpills\">"+vs.map(function(v){ var d2 = dayByKey(v.k); return "<button type=\"button\" class=\"pill"+yel(d2)+"\" style=\"background:"+dayColor(d2)+"\" data-act=\"gotoday\" data-day=\""+v.k+"\">Tag "+d2.n+"</button>"; }).join("")+"<button type=\"button\" class=\"pill add\" data-act=\"revisit\" data-pid=\""+p.id+"\" aria-label=\"An einem weiteren Tag einplanen\">+ Tag</button></span>"
                 : (D ? "<button type=\"button\" class=\"wplan\" data-act=\"planpick\" data-pid=\""+p.id+"\" aria-label=\"Zu "+esc(D.lbl)+" hinzufügen\" title=\"Zu "+esc(D.lbl)+" hinzufügen\"><b>+</b><small>"+D.wd+"</small></button>" : "");
  var hs = p.c==="hotel" && stayHotel(p.id);
  if(p.c==="hotel" && !dk && !p.park && !hs && !isRO()) right = "<button type=\"button\" class=\"wunpark wstay\" data-act=\"stay2h\" data-pid=\""+p.id+"\" aria-label=\"Als Hotel der Reise übernehmen\" title=\"Als Hotel der Reise übernehmen\">"+ic("hotel")+"<small>Als Hotel</small></button>";
  if(p.park && !dk) right = "<button type=\"button\" class=\"wunpark\" data-act=\"wunpark\" aria-label=\"Wieder auf die Wunschliste\" title=\"Wieder auf die Wunschliste\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 10a6 6 0 1 0 2-4.5M4 4v3h3\"/></svg><small>Zurück</small></button>";
  var rf = distRef(), dm = GMDD && p.id in GMDD ? GMDD[p.id] : rf && hasLoc(p) ? dist(rf.p, p) : null; // Gemerkt: Abstand zum gewählten Tag
  var nfr = acct.user && hasLoc(p) && DC.items.length ? frWho(p).length : 0;
  var meta = [hs ? "<b class=\"wsel\">"+ic("hotel", "ii")+" Hotel der Reise"+(hs.from && hs.to ? " "+shortD(hs.from)+"–"+shortD(hs.to) : "")+"</b>" : "", nfr ? "<b class=\"wfr\" title=\""+nfr+(nfr===1 ? " Freund empfiehlt" : " Freunde empfehlen")+" das\">"+ic("friends", "ii")+" "+nfr+"</b>" : "", p.park && !dk ? "<b class=\"wpk\">zurückgestellt</b>" : "", dm!=null ? "<b class=\"wdist\">"+fmtDist(dm)+"</b>" : "", nbOf(p) && nbKeys().length!==1 && !(GMDD && gmView0()==="nb") ? esc(nbOf(p)) : "", p.addr ? esc(p.addr) : "", grpNames(p) ? ic("group", "ii")+" "+esc(grpNames(p)) : "", hasLoc(p) ? "" : "<b>ohne Ort</b>"].filter(Boolean).join(" · ");
  return "<li class=\"wi sw"+(dk?" planned":"")+(p.park && !dk ? " parked" : "")+"\" data-id=\""+p.id+"\"><button type=\"button\" class=\"swdel\" data-act=\"swdel\" tabindex=\"-1\">Löschen</button><div class=\"swc\" data-act=\"wopen\"><span class=\"wic\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><div class=\"m\"><button type=\"button\" class=\"nm\" data-act=\"wopen\">"+hl(p.n)+"</button>"+(meta ? "<div class=\"wmeta\">"+meta+"</div>" : "")+(p.note ? "<div class=\"wnote\">"+esc(p.note)+"</div>" : "")+"</div>"+right+"</div></li>";
}
function wishForm(){
  var lists = "<option value=\"\">Ohne Liste</option>" + T().lists.map(function(l){ return "<option value=\""+l.id+"\""+(draft.list===l.id?" selected":"")+">"+esc(l.name)+"</option>"; }).join("");
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"wTitle\"><div class=\"pop-head\"><h4 id=\"wTitle\">Neuer Wunsch</h4><button type=\"button\" class=\"x\" data-act=\"wcancel\" aria-label=\"Schließen\">×</button></div><form class=\"f\" id=\"wForm\">";
  h += "<label><span>Name</span><input type=\"text\" id=\"wName\" maxlength=\"80\" value=\""+esc(draft.n)+"\" placeholder=\"z. B. Joe’s Pizza\" autocomplete=\"off\"></label>";
  h += "<div><span class=\"lab\">Kategorie</span><button type=\"button\" class=\"catbtn\" data-act=\"catpop\" aria-haspopup=\"dialog\">"+badge(draft.c)+"<span>"+esc(CATNAME[draft.c])+"</span>"+CHEV+"</button></div>";
  h += "<label><span>Liste</span><select id=\"wList\">"+lists+"</select></label>";
  h += "<label><span>Adresse (optional, für die Navigation)</span><input type=\"text\" id=\"wAddr\" maxlength=\"120\" value=\""+esc(draft.addr||"")+"\" placeholder=\"z. B. 51 Grove St\" autocomplete=\"off\"></label>";
  h += "<div><label><span>Lage auf der Karte</span><input type=\"text\" id=\"wLoc\" value=\""+esc(draft.loc)+"\" placeholder=\"Google-Maps-Link oder 40.7580, -73.9855\" autocomplete=\"off\"></label>";
  h += "<div class=\"row\" style=\"margin-top:6px\"><button type=\"button\" class=\"btn g s\" data-act=\"pick\" data-target=\"wish\">Auf der Karte wählen</button></div></div>";
  h += "<label><span>Notiz (optional)</span><input type=\"text\" id=\"wNote\" maxlength=\"200\" value=\""+esc(draft.note)+"\" autocomplete=\"off\"></label>";
  if(draft.err) h += "<p class=\"err\" role=\"alert\">"+esc(draft.err)+"</p>";
  h += "<div class=\"row\"><button class=\"btn\" type=\"submit\">Wunsch speichern</button><button class=\"btn g\" type=\"button\" data-act=\"wcancel\">Abbrechen</button></div></form></div>";
  return h;
}
function parseLoc(s){
  if(s && typeof s==="object") return s;
  s = (s||"").trim(); if(!s) return null;
  var m = s.match(/!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)/) || s.match(/@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/) ||
          s.match(/[?&](?:q|query|destination|ll)=(-?\d+(?:\.\d+)?)(?:,|%2C)\s*(-?\d+(?:\.\d+)?)/i) ||
          s.match(/^(-?\d+(?:\.\d+)?)\s*[,;]\s*(-?\d+(?:\.\d+)?)$/);
  if(!m) return false;
  var la = parseFloat(m[1]), lo = parseFloat(m[2]);
  return (Math.abs(la)<=90 && Math.abs(lo)<=180) ? {la:la, lo:lo} : false;
}

/* ---------- Inhalt: Reise ---------- */
function locStr(p){ return hasLoc(p) ? p.la.toFixed(5)+", "+p.lo.toFixed(5) : ""; }
function tripToDraft(t, mode){
  return {mode:mode, opt:!!t.opt, name:t.name, start:t.start, end:t.end, arr:t.arr, dep:t.dep, err:"",
    hotels:t.hotels.map(function(h){ var o = {id:h.id, n:h.n, loc:locStr(h), from:h.from, to:h.to}; if(h.src) o.src = h.src; return o; }),
    orte:t.orte.map(function(o){ var q = {id:o.id, n:o.n, loc:locStr(o), from:o.from||"", to:o.to||""}; if(o.v) q.v = o.v; return q; }),
    flights:(t.flights||[]).map(function(f){ var B = flBk(f.id, t); return {id:f.id, a:f.a, b:f.b, dd:f.dd||"", dt:f.dt||"", ad:f.ad||"", at:f.at||"", no:f.no||"", bc:B.bc||"", seat:B.seat||""}; })};
}
function setPath(obj, path, v){ var p = path.split("."), o = obj; for(var i=0;i<p.length-1;i++) o = o[p[i]]; o[p[p.length-1]] = v; }
function fld(path, label, type, val, extra){
  return "<label><span>"+label+"</span><input type=\""+type+"\" data-f=\""+path+"\" value=\""+esc(val)+"\" autocomplete=\"off\""+(extra||"")+"></label>";
}
/* ---------- Flüge: Flughäfen aus OurAirports (gemeinfrei, airports.json: [Code, Name, Stadt, Land, Breite, Länge, Größe 3/2/1]) ---------- */
var APS = null, APP = null, apRes = {};
function apLoad(){ if(APS) return Promise.resolve(APS); if(!APP) APP = fetch("airports.json").then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){ APS = j; return j; }).catch(function(e){ APP = null; throw e; }); return APP; }
function apObj(r){ return {c:r[0], n:r[1], ci:r[2] || "", cc:r[3] || "", la:r[4], lo:r[5]}; }
function apFind(q){
  q = norm(q || "").trim(); if(q.length < 2 || !APS) return [];
  var U = q.toUpperCase(), out = [];
  APS.forEach(function(r){ var sc = 0, ci = norm(r[2] || ""), nm = norm(r[1]);
    if(r[0]===U) sc = 100; else if(ci===q) sc = 60; else if(ci.indexOf(q)===0) sc = 40; else if(nm.indexOf(q)===0) sc = 35; else if(nm.indexOf(q) > -1 || ci.indexOf(q) > -1) sc = 15;
    if(sc) out.push([sc + r[6]*3, r]); });
  return out.sort(function(a, b){ return b[0] - a[0]; }).slice(0, 6).map(function(x){ return apObj(x[1]); });
}
function apLbl(a){ return a ? a.c+" · "+(a.ci || a.n) : ""; }
function flOk(f){ var ok = function(a){ return a && typeof a.c==="string" && typeof a.la==="number" && typeof a.lo==="number"; }; return !!(f && typeof f.id==="string" && ok(f.a) && ok(f.b) && parseD(f.dd)); }
function flSub(f){ var t = shortD(f.dd)+(f.dt ? " · "+f.dt : "")+(f.at ? "–"+f.at+(f.ad && f.ad!==f.dd ? " (+"+Math.round((parseD(f.ad) - parseD(f.dd))/864e5)+")" : "") : ""); return t+(f.no ? " · "+f.no : ""); }
/* Buchungsdaten (Code, Sitz) privat in T().flB[id] – wie Unterkunfts-Buchungen nur im privaten Teil (pubOf entfernt flB) */
function flBk(id, t){ var o = (t || T()).flB; return (o && o[id]) || {}; }
function flSplitBk(t, fls){ var B = {}; fls.forEach(function(f){ if(f.bk) B[f.id] = f.bk; delete f.bk; }); if(Object.keys(B).length) t.flB = B; else delete t.flB; return fls; }
function flSort(a, b){ return (a.dd+(a.dt||"")).localeCompare(b.dd+(b.dt||"")); }
/* Flüge eines Tages (Abflug oder Ankunft); oben = Ankunft am Tag (Hinflug, Nachtflug), unten = Weiterflug/Rückflug am Tagesende */
function flOn(k, t){ t = t || T(); return ((t && t.flights) || []).filter(function(f){ return f.dd===k || f.ad===k; }); }
function flTop(f, k){ var t = T(); return (f.ad===k && f.dd < k) || (f.dd===k && t.flights[0]===f && f.dd <= t.start); }
function flBkLine(f){ if(isRO()) return ""; var B = flBk(f.id), a = [B.seat ? "Sitz "+B.seat : "", B.bc ? "Buchung "+B.bc : ""].filter(Boolean); return a.length ? "<small class=\"fl-bk\">"+ic("lock", "ii")+esc(a.join(" · "))+"</small>" : ""; }
function flRow(f, k, top){
  var H = top ? dayByKey(k) && dayByKey(k).hotel : null, land = f.ad===k && f.dd!==k;
  var tm = land ? "Landung"+(f.at ? " "+f.at : "") : (f.dt ? f.dt : "")+(f.at ? "–"+f.at+(f.ad!==f.dd ? " (+1)" : "") : "");
  return "<li class=\"ht fl\" data-fl=\""+esc(f.id)+"\"><span class=\"h fl-h\">"+ic("plane")+"</span><span class=\"fl-t\"><b>"+esc(f.a.c+" → "+f.b.c)+"</b> <span class=\"sub\">"+esc([tm, f.no].filter(Boolean).join(" · "))+"</span><small>"+esc((f.a.ci || f.a.n)+" → "+(f.b.ci || f.b.n))+"</small>"+(flOff(f, T().orte) ? "<small class=\"fl-off\">"+esc(flOff(f, T().orte))+"</small>" : "")+flBkLine(f)+"</span>"+
    (top && H && hasLoc(H) && !isRO() ? "<button type=\"button\" class=\"fl-go\" data-act=\"flhotel\" data-day=\""+k+"\" aria-label=\"Weg vom Flughafen zur Unterkunft\" title=\"Zur Unterkunft\">"+ic("route")+"</button>" : "")+"</li>";
}
/* ---------- Nächte je Ziel (ab 2 Zielen mit Termin): Reihenfolge = Liste, Von/Bis rechnet die App aus den Nächten.
   Reiseende bleibt fest; offene Nächte zeigt der Fortschritt „6/8 Nächte geplant“. ---------- */
function ortChainOn(d){ return !!d && !d.opt && !!parseD(d.start) && !!parseD(d.end) && d.end >= d.start && (d.orte||[]).length > 1; }
function ortTotal(d){ return Math.max(0, nCount(d.start, d.end)); }
function ortUsed(d){ return d.orte.reduce(function(s, o){ return s + (o.nn || 0); }, 0); }
/* Nächte aus den bisherigen Daten ableiten (einmalig): nach Ankunft sortiert, ohne Zeitraum = ganze Reise, Summe höchstens Reiselänge */
function ortInit(d, force){
  if(!d || d.opt || !parseD(d.start) || !parseD(d.end) || !(force || ortChainOn(d))) return;
  if(d.orte.every(function(o){ return o.nn!=null; })) return;
  var N = ortTotal(d), left = N;
  if(d.orte.every(function(o){ return !o.from && o.nn==null; })){ // neue Reise: Ziele vor dem Zeitraum eingetragen → Nächte gleichmäßig, Rest vorne
    var k = d.orte.length, q = Math.floor(N / k), r = N - q * k; d.orte.forEach(function(o, i){ o.nn = q + (i < r ? 1 : 0); }); ortChain(d); return; }
  d.orte = d.orte.map(function(o, i){ return {o:o, i:i}; }).sort(function(a, b){ return (a.o.from||"~").localeCompare(b.o.from||"~") || a.i - b.i; }).map(function(x){ return x.o; });
  d.orte.forEach(function(o){
    var n = o.nn!=null ? o.nn : (o.from && o.to ? Math.max(0, nCount(o.from, o.to)) : (o.from ? Math.max(0, nCount(o.from, d.end)) : left));
    n = Math.max(0, Math.min(n, left)); o.nn = n; left -= n;
  });
  ortChain(d);
}
function ortChain(d){
  if(!ortChainOn(d)) return; var N = ortTotal(d), k = d.start, left = N;
  d.orte.forEach(function(o){ if(o.nn==null) o.nn = 0; o.nn = Math.max(0, Math.min(o.nn, left)); left -= o.nn; o.from = k; o.to = addD(k, o.nn); k = o.to; });
}
function ortStep(i, dlt){
  var d = tdraft; if(!ortChainOn(d)) return; ortInit(d); var o = d.orte[i]; if(!o) return;
  if(dlt > 0 && ortUsed(d) >= ortTotal(d)){ toast("Alle Nächte sind vergeben. Erst bei einem anderen Ziel eine Nacht abziehen.", false); return; }
  o.nn = Math.max(0, (o.nn || 0) + dlt); d.nnMan = true; ortChain(d); renderSheet();
}
/* Datum am Ziel antippen: Ankunft verschiebt die Nächte des vorigen Ziels, Abreise setzt die eigenen */
function ortDates(i, from, to){
  var d = tdraft, o = d.orte[i]; if(!o) return; d.nnMan = true;
  if(i > 0 && from && from!==o.from){ var p = d.orte[i-1]; p.nn = Math.max(0, nCount(p.from, from)); }
  ortChain(d); if(to) o.nn = Math.max(0, nCount(o.from, to));
  var over = ortUsed(d) - ortTotal(d); if(over > 0){ o.nn = Math.max(0, o.nn - over); }
  ortChain(d);
}
/* Auswahl mit mehreren Knöpfen (untereinander), Abbrechen unten */
function askChoice(title, text, opts){
  var el = $("cfPop"); if(!el){ el = document.createElement("div"); el.id = "cfPop"; el.className = "cfpop"; document.body.appendChild(el); }
  el.innerHTML = "<div class=\"cf-card\" role=\"alertdialog\" aria-modal=\"true\" aria-labelledby=\"cfT\"><b id=\"cfT\">"+esc(title)+"</b>"+(text ? "<p>"+esc(text)+"</p>" : "")+
    "<div class=\"cf-row cf-col\">"+opts.map(function(o, i){ return "<button type=\"button\" class=\""+(i===0 ? "cf-ok" : "cf-alt")+(o.cls ? " "+o.cls : "")+"\" data-ci=\""+i+"\">"+esc(o.lbl)+(o.sub ? "<small>"+esc(o.sub)+"</small>" : "")+"</button>"; }).join("")+
    "<button type=\"button\" class=\"cf-no\">Abbrechen</button></div></div>";
  el.hidden = false;
  var close = function(){ el.hidden = true; el.innerHTML = ""; document.removeEventListener("keydown", key, true); };
  var key = function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); close(); } };
  document.addEventListener("keydown", key, true);
  el.onclick = function(ev){ ev.stopPropagation(); var b = ev.target.closest("[data-ci]"); if(ev.target===el || ev.target.closest(".cf-no")){ close(); return; } if(b){ close(); opts[+b.getAttribute("data-ci")].fn(); } };
  setTimeout(function(){ var b = el.querySelector(".cf-no"); if(b) b.focus(); }, 0);
}
/* weiteres Reiseziel: bekommt alle offenen Nächte; sind keine offen, wird gefragt (nie still eine Nacht wegnehmen) */
/* Anlegen: solange keine Nächte von Hand gesetzt wurden, werden sie gleichmäßig auf die Ziele verteilt (Rest vorne) */
function nwSplit(d){ if(!d || d.mode!=="new" || d.nnMan || d.opt || !parseD(d.start) || !parseD(d.end)) return false;
  d.orte.forEach(function(o){ delete o.nn; o.from = ""; o.to = ""; }); if(d.orte.length > 1) ortInit(d, true); return true; }
function ortAdd(){
  var d = tdraft, os = d.orte;
  var push = function(nn){ var o = {n:"", loc:"", from:"", to:""}; if(nn!=null) o.nn = nn; var at = d.insAt!=null && d.insAt <= d.orte.length ? d.insAt : d.orte.length; delete d.insAt; d.orte.splice(at, 0, o); d.ok = "orte."+at; ortChain(d); renderSheet(); };
  if(d.mode==="new" && !d.nnMan && os.length && (os[os.length - 1].n||"").trim()){ d.orte.push({n:"", loc:"", from:"", to:""}); d.ok = "orte."+(d.orte.length - 1); nwSplit(d); renderSheet(); return; }
  if(d.mode==="new" && os.length && !(os[os.length - 1].n||"").trim()){ d.ok = "orte."+(os.length - 1); renderSheet(); return; } // leeres Suchfeld steht schon da
  if(d.opt || !parseD(d.start) || !parseD(d.end) || d.end < d.start || !os.length){ push(); return; }
  ortInit(d, true); os = d.orte;
  var rest = ortTotal(d) - ortUsed(d); if(rest > 0){ push(rest); return; }
  var giver = null; for(var i = os.length - 1; i >= 0; i--) if((os[i].nn || 0) >= 1){ giver = os[i]; break; }
  var opts = [{lbl:"Reise um 1 Nacht verlängern", sub:"Abreise "+tfPillTxt("d", addD(d.end, 1)), fn:function(){ d.end = addD(d.end, 1); push(1); }}];
  if(giver) opts.push({lbl:(giver.n||"").trim() ? "1 Nacht von „"+giver.n.trim()+"“ abgeben" : "1 Nacht vom vorigen Ziel abgeben", fn:function(){ giver.nn--; push(1); }});
  opts.push({lbl:"Ohne Nächte anlegen", sub:"Tagesausflug, Nächte später mit + verteilen", fn:function(){ push(0); }});
  askChoice("Alle Nächte sind vergeben", "Woher soll die Nacht für das neue Ziel kommen?", opts);
}
/* Ziel am Griff (links) ziehen: Reihenfolge ändern, Nächte bleiben, Daten rechnen neu */
var ODRAG = null;
document.addEventListener("pointerdown", function(ev){
  var g = ev.target.closest && ev.target.closest(".tf-grip"), inPl = g && g.closest("#plView"); if(!g || (!tdraft && !inPl)) return;
  var it = g.closest(inPl ? ".pl-zb" : ".tf-item"), list = it && it.parentNode; if(!it || !list) return;
  ev.preventDefault();
  var items = [].slice.call(list.querySelectorAll(inPl ? ":scope > .pl-zb" : ":scope > .tf-item.zc"));
  ODRAG = {pl:!!inPl, id:ev.pointerId, it:it, items:items, from:items.indexOf(it), to:items.indexOf(it), y0:ev.clientY, mids:items.map(function(x){ var r = x.getBoundingClientRect(); return r.top + r.height/2; }), h:it.getBoundingClientRect().height};
  try{ g.setPointerCapture(ev.pointerId); }catch(e){}
  it.classList.add("drag");
}, true);
document.addEventListener("pointermove", function(ev){
  var D = ODRAG; if(!D || ev.pointerId!==D.id) return; ev.preventDefault();
  var dy = ev.clientY - D.y0, y = ev.clientY, to = 0;
  D.mids.forEach(function(m, j){ if(j!==D.from && y > m) to++; }); D.to = to;
  D.it.style.transform = "translateY("+dy+"px)";
  D.items.forEach(function(x, j){ if(j===D.from) return; var s = 0; if(D.from < D.to && j > D.from && j <= D.to) s = -D.h; if(D.from > D.to && j < D.from && j >= D.to) s = D.h; x.style.transform = s ? "translateY("+s+"px)" : ""; });
}, true);
function odragEnd(ev){
  var D = ODRAG; if(!D || (ev && ev.pointerId!==D.id)) return; ODRAG = null;
  D.items.forEach(function(x){ x.style.transform = ""; x.classList.remove("drag"); });
  if(D.pl){ if(D.to!==D.from) plEdit(function(d){ var o = d.orte.splice(D.from, 1)[0]; d.orte.splice(D.to, 0, o); ortChain(d); }); return; }
  if(D.to!==D.from && tdraft){ var os = tdraft.orte, o = os.splice(D.from, 1)[0]; os.splice(D.to, 0, o); tdraft.ok = ""; ortChain(tdraft); renderSheet(); }
}
document.addEventListener("pointerup", odragEnd, true);
document.addEventListener("pointercancel", odragEnd, true);
/* Speichern: Tagesplan und Unterkünfte wandern mit ihrem Ziel („Tag 2 Lissabon“ bleibt Tag 2 Lissabon).
   Tag gehört dem Ziel, in dem man übernachtet (from ≤ Tag < to); der Abreisetag der Reise dem letzten Ziel. */
function ortOwn(orte, start, end){
  var m = {}; orte.forEach(function(o){ if(!o.id || !o.from) return; for(var k = o.from; k < (o.to || end) && k <= end; k = addD(k, 1)) if(!m[k]) m[k] = o.id; });
  var last = orte.filter(function(o){ return o.id && o.from; }).slice(-1)[0]; if(last && !m[end] && (last.to || end)===end) m[end] = last.id;
  return m;
}
var DAYF = ["order", "journal", "hfree", "dg"];
function ortMovePlan(d){
  var t = T(); if(!d || d.mode!=="edit" || !t || t.opt || !ortChainOn(d)) return null;
  var old = t.orte.map(function(o){ return {id:o.id, from:o.from || t.start, to:o.to || t.end}; }).sort(function(a, b){ return a.from.localeCompare(b.from); });
  var nw = d.orte.filter(function(o){ return o.id; }).map(function(o){ return {id:o.id, from:o.from, to:o.to}; });
  var oOwn = ortOwn(old, t.start, t.end), nOwn = ortOwn(nw, d.start, d.end), byO = {}, byN = {}, M = {}, moved = false;
  old.forEach(function(o){ byO[o.id] = o; }); nw.forEach(function(o){ byN[o.id] = o; });
  Object.keys(oOwn).forEach(function(k){ var id = oOwn[k], a = byO[id], b = byN[id]; if(!b) return;
    var nk = addD(b.from, nCount(a.from, k)); if(nOwn[nk]===id){ M[k] = nk; if(nk!==k) moved = true; } });
  var tg = {}; Object.keys(M).forEach(function(k){ tg[M[k]] = 1; });
  var stays = function(k){ return !(k in M) && !tg[k] && k >= d.start && k <= d.end; };
  var lost = Object.keys(t.order||{}).filter(function(k){ return (t.order[k]||[]).length && !(k in M) && !stays(k); }).sort();
  // Unterkünfte, deren Nächte ganz in einem Ziel liegen, ziehen mit (auf die neuen Nächte des Ziels begrenzt)
  var hs = [];
  (t.hotels||[]).forEach(function(h){ if(!h.from || !h.to) return; var id = oOwn[h.from], ok = !!id;
    for(var k = h.from; k < h.to; k = addD(k, 1)) if(oOwn[k]!==id){ ok = false; break; }
    var a = byO[id], b = byN[id]; if(!ok || !a || !b) return;
    var f = addD(h.from, nCount(a.from, b.from)), to = addD(h.to, nCount(a.from, b.from)); if(f < b.from) f = b.from; if(to > b.to) to = b.to;
    if(to <= f || (f===h.from && to===h.to)) return; hs.push({id:h.id, n:h.n, from:f, to:to}); });
  if(!moved && !lost.length && !hs.length) return null;
  return {M:M, stays:stays, lost:lost, hs:hs};
}
function ortMoveApply(t, mp){
  DAYF.forEach(function(f){ var src = t[f]; if(!src) return; var out = {};
    Object.keys(src).forEach(function(k){ if(k in mp.M) out[mp.M[k]] = src[k]; else if(mp.stays(k)) out[k] = src[k];
      else if(f==="journal" && src[k] && src[k].text){ var ks = Object.keys(mp.M).filter(function(x){ return x < k; }).sort(), tk = ks.length ? mp.M[ks[ks.length-1]] : null; // Tagebuchtext nie verlieren
        if(tk){ var J = out[tk] = Object.assign({}, out[tk] || src[tk] || {}); J.text = (J.text ? J.text+"\n\n" : "")+src[k].text; } } });
    t[f] = out; });
  if(t.via){ var v2 = {}; Object.keys(t.via).forEach(function(k){ var p = k.indexOf("|"), dk = p > 0 ? k.slice(0, p) : k;
    if(dk in mp.M) v2[mp.M[dk]+k.slice(dk.length)] = t.via[k]; else if(mp.stays(dk)) v2[k] = t.via[k]; }); t.via = v2; }
  mp.hs.forEach(function(x){ var h = (t.hotels||[]).filter(function(y){ return y.id===x.id; })[0]; if(h){ h.from = x.from; h.to = x.to; } });
  if(cur in mp.M) cur = mp.M[cur];
}
function tfSubmit(){
  if(!tdraft) return;
  if(tdraft && tdraft.mode==="new" && tdraft.step===1){ var d1 = tdraft, e1 = ""; // Schritt 1 prüfen, dann zu Schritt 2 (Ziele, Mitreisende, Gemerktes)
    if(!(d1.name||"").trim()) e1 = "Bitte gib der Reise einen Namen.";
    else if(!d1.opt && (!parseD(d1.start) || !parseD(d1.end))) e1 = "Bitte wähle den Zeitraum – oder „Weiß ich noch nicht“.";
    else if(!d1.opt && d1.end < d1.start) e1 = "Die Abreise liegt vor der Anreise.";
    else if(!d1.opt && nCount(d1.start, d1.end) > 59) e1 = "Eine Reise kann im Prototyp höchstens 60 Tage haben.";
    d1.err = e1; if(!e1){ d1.step = 2; if(d1.zt==null) d1.zt = true; d1.orte.forEach(function(o){ delete o.nn; }); d1.ok = ""; /* Reiseziel erst über „+ Reiseziel hinzufügen“ (keine Tastatur beim Wechsel) */ }
    renderSheet(); var sc = document.querySelector("#tripPop .ag-card"); if(sc) sc.scrollTop = 0;
    if(!e1){ var g0 = document.querySelector("#tripPop [data-geo='orte.0']"); if(g0 && d1.ok) g0.focus(); }
    return; }
  var nwI = tdraft.mode==="new" ? (tdraft.inv||[]).slice() : [], nwZ = tdraft.mode==="new" && tdraft.step===2 && tdraft.zt;
  if(tdraft.mode==="new"){ var dn = tdraft, n0 = dn.orte.length; dn.orte = dn.orte.filter(function(o){ return (o.n||"").trim() || (o.loc||"").trim(); }); if(dn.orte.length < n0 && !nwSplit(dn)) ortChain(dn); }
  var d = tdraft, mp = d.mvOk ? d.mvP : ortMovePlan(d);
  if(mp && !d.mvOk && (mp.lost.length || mp.hs.length)){
    var tx = "Tagespläne wandern mit ihren Zielen.";
    if(mp.lost.length) tx += " An "+(mp.lost.length===1 ? "einem Tag" : mp.lost.length+" Tagen")+" ("+mp.lost.map(shortD).join(", ")+") fallen Pläne weg – die Orte kommen zurück in die Wunschliste.";
    if(mp.hs.length) tx += " "+(mp.hs.length===1 ? "Die Unterkunft" : "Die Unterkünfte")+" "+mp.hs.map(function(x){ return "„"+x.n+"“"; }).join(", ")+" "+(mp.hs.length===1 ? "zieht" : "ziehen")+" mit ("+mp.hs.map(function(x){ return shortD(x.from)+"–"+shortD(x.to); }).join(", ")+"). Deine echte Buchung ändert sich dadurch nicht.";
    askConfirm("Ziele verschoben", tx, "Speichern", function(){ if(tdraft===d){ d.mvOk = true; d.mvP = mp; tfSubmit(); } });
    return;
  }
  d.mv = mp;
  var err = saveTrip();
  if(err){ tdraft.err = err; delete tdraft.mvOk; delete tdraft.mvP; renderSheet(); return; }
  var wasNew = tdraft.mode==="new", zBk = wasNew && tdraft.back && Z(tdraft.back) && profOpen && $("zsView") && !$("zsView").hidden ? tdraft.back : "";
  tdraft = null; save(); dirty(); if(wasNew) setTripMode("edit");
  // aus der Zielseite angelegt: Profil bleibt, danach direkt auf die neue Reiseseite (Ferdinand 07.12.2026)
  if(wasNew && !zBk) closeProfile(); // angelegt: direkt zur Karte; Bearbeiten bleibt über der Ursprungsansicht
  if(wasNew || !dayByKey(cur)) pickDefaultDay();
  tab = "day"; activeList = "open"; catFilter = {}; sel = null;
  if(!desktop.matches && !zBk) setSheet("mid");
  renderAll(); fitDay(); toast(wasNew ? "Reise angelegt" : "Reise gespeichert", false);
  if(wasNew && nwI.length){ NEWINV[S.cur] = nwI.map(function(x){ return x.mail; }); }
  if(wasNew && nwZ){ var zi = zOfferItems(S.cur); if(zi.length) zTake(S.cur, zi); }
  else if(wasNew) setTimeout(function(){ zOfferHint(S.cur); }, 400);
  if(zBk){ zClosePop(); rspOpen(S.cur); }
  else if(wasNew) plOpen("plan"); // nach dem Anlegen direkt in den Planer
}
/* Neue Reise, Schritt 2: Mitreisende vormerken (Einladung geht beim ersten Hochladen der Reise mit) */
var NEWINV = {};
function nwInvHTML(d){
  if(!acct.user) return "";
  var h = "<div class=\"tf-lbl\">Mitreisende<small>optional</small></div><div class=\"tf-grp\">";
  (d.inv||[]).forEach(function(x){ h += "<div class=\"tf-row nw-inv\"><span class=\"mav\">"+esc((atn(x.name).replace("@","")[0]||"?").toUpperCase())+"</span><span class=\"tf-t\"><b>"+esc(atn(x.name))+"</b><small>Mitreisende · wird eingeladen</small></span><button type=\"button\" class=\"x\" data-act=\"nwinvdel\" data-mail=\""+esc(x.mail)+"\" aria-label=\"Nicht einladen\">×</button></div>"; });
  h += FR.friends.length ? "<button type=\"button\" class=\"tf-row tf-add\" data-act=\"nwinvpop\">+ Freunde einladen</button>" : "<p class=\"note tf-later\">Noch keine Freunde – einladen kannst du später unter Mitreisende.</p>";
  return h+"</div>";
}
/* gemerkte Orte aus Zielen, die zu den Reisezielen des Entwurfs passen */
function nwZItems(d){
  var orte = (d.orte||[]).map(function(o){ var L = parseLoc(o.loc||""); return L ? {n:o.n, la:L.la, lo:L.lo} : null; }).filter(Boolean);
  if(!orte.length) return [];
  var t = {orte:orte, hotels:[], places:{}}, out = [];
  zMatchTrip(t).forEach(function(zid){ var z = S.trips[zid]; Object.keys(z.places).forEach(function(pid){ var p = z.places[pid]; if(hasLoc(p) && !p.of && !zIsVis(zid, p)) out.push({zid:zid, p:p}); }); });
  return out;
}
function nwZHTML(d){
  var it = nwZItems(d); if(!it.length) return "";
  var by = {}; it.forEach(function(x){ var o = (d.orte||[]).filter(function(o){ var L = parseLoc(o.loc||""); return L && dist(L, x.p) < 40000; })[0]; var k = o ? (o.n||"Ziel") : S.trips[x.zid].name; by[k] = (by[k]||0)+1; });
  return "<div class=\"tf-lbl\">Gemerkte Orte</div><div class=\"tf-grp\"><button type=\"button\" class=\"tf-row nw-zt\" data-act=\"nwzt\" role=\"switch\" aria-checked=\""+!!d.zt+"\"><span class=\"tf-ic\">"+ic("save", "ii")+"</span><span class=\"tf-t\"><b>"+it.length+(it.length===1 ? " gemerkten Ort" : " gemerkte Orte")+" übernehmen</b><small>"+esc(Object.keys(by).map(function(k){ return by[k]+" in "+k; }).join(" · "))+"</small></span><i class=\"sw\" aria-hidden=\"true\"></i></button></div>";
}
/* Flug passt nicht zur Route: ein Flughafen nahe einem Ziel (≤ 250 km) muss zu einem Ziel an diesem Tag passen; Heimatflughäfen bleiben frei */
function flOff(f, orte){
  var os = (orte||[]).filter(function(o){ return o.la!=null && o.from; }); if(!os.length || !f) return "";
  var near = function(p){ return p && p.la!=null && os.some(function(o){ return dist(p, o) <= 250e3; }); };
  var fits = function(p, k){ return !k || os.some(function(o){ return o.from <= k && k <= (o.to || o.from) && dist(p, o) <= 250e3; }); };
  if(near(f.a) && !fits(f.a, f.dd)) return "Abflug passt nicht zur Reihenfolge der Ziele";
  if(near(f.b) && !fits(f.b, f.ad || f.dd)) return "Ankunft passt nicht zur Reihenfolge der Ziele";
  return "";
}
function flOffDraft(f, d){ return flOff(f, (d.orte||[]).map(function(o){ var L = parseLoc(o.loc||""); return L ? {la:L.la, lo:L.lo, from:o.from, to:o.to} : {}; })); }
/* Zeiträume der Ziele prüfen: Tage ohne Ziel und Überschneidungen (mehr als der Wechseltag) – Hinweis, kein Fehler */
function ortGaps(d){
  if(d.opt || !d.start || !d.end) return [];
  var os = d.orte.filter(function(o){ return o.from && (o.n||"").trim(); }).slice().sort(function(a, b){ return a.from.localeCompare(b.from); }), out = [];
  if(os.length < 2) return out;
  if(os[0].from > d.start) out.push("Bis "+shortD(os[0].from)+" kein Ziel");
  for(var i = 1; i < os.length; i++){ var a = os[i-1], b = os[i], at = a.to || d.end;
    if(b.from > addD(at, 1)) out.push("Lücke "+shortD(addD(at, 1))+(addD(at, 1) < addD(b.from, -1) ? "–"+shortD(addD(b.from, -1)) : "")+" zwischen "+a.n+" und "+b.n);
    else if(b.from < at) out.push(a.n+" und "+b.n+" überschneiden sich ("+shortD(b.from)+"–"+shortD(at)+")"); }
  var lt = os[os.length-1].to; if(lt && lt < d.end) out.push("Ab "+shortD(addD(lt, 1))+" kein Ziel");
  return out;
}
function flAdd(){ var fl = tdraft.flights = tdraft.flights || [], last = fl[fl.length - 1];
  fl.push({id:"", a:last ? last.b : null, b:null, dd:fl.length ? tdraft.end || "" : tdraft.start || "", dt:"", ad:"", at:"", no:""});
  tdraft.ok = "flights."+(fl.length - 1); renderSheet(); }
function apField(path, a, ph){
  if(a) return "<div class=\"ap-sel\"><b>"+esc(a.c)+"</b><span>"+esc(a.n)+(a.ci && a.n.indexOf(a.ci) < 0 ? ", "+esc(a.ci) : "")+"</span><button type=\"button\" class=\"tf-link\" data-act=\"apclr\" data-path=\""+path+"\">Ändern</button></div>";
  return "<div class=\"geo\"><input type=\"search\" data-apq=\""+path+"\" placeholder=\""+ph+"\" autocomplete=\"off\" autocapitalize=\"off\" enterkeyhint=\"search\" aria-label=\""+ph+"\"><div class=\"geores\" id=\"ap-"+path.replace(/\./g, "-")+"\"></div></div>";
}
function apInput(path, q){
  var box = $("ap-"+path.replace(/\./g, "-")); if(!box) return;
  apLoad().then(function(){ var res = apFind(q); apRes[path] = res;
    box.innerHTML = res.length ? res.map(function(a, i){ return "<button type=\"button\" data-act=\"appick\" data-path=\""+path+"\" data-i=\""+i+"\"><b>"+esc(a.c+" · "+a.n)+"</b><small>"+esc([a.ci, a.cc].filter(Boolean).join(", "))+"</small></button>"; }).join("") : (q.trim().length < 2 ? "" : "<p class=\"note\">Kein Flughafen gefunden. Versuch den Code (z. B. FRA) oder die Stadt.</p>"); })
  .catch(function(){ box.innerHTML = "<p class=\"note\">Flughafenliste gerade nicht ladbar (keine Verbindung?).</p>"; });
}
function apPick(path, i){ var a = (apRes[path]||[])[i]; if(!a || !tdraft) return; setPath(tdraft, path, a); apRes[path] = []; tdraft.err = ""; renderSheet(); }
function apClear(path){ if(!tdraft) return; setPath(tdraft, path, null); renderSheet(); setTimeout(function(){ var el = document.querySelector("[data-apq=\""+path+"\"]"); if(el) el.focus(); }, 30); }
function flFormBlk(d){
  var fl = d.flights = d.flights || [], out = "<div class=\"tf-lbl\">Flüge<small>optional</small></div><div class=\"tf-grp\">";
  fl.forEach(function(f, i){
    var k = "flights."+i, open = d.ok===k, t = f.a || f.b ? (f.a ? f.a.c : "?")+" → "+(f.b ? f.b.c : "?") : "Neuer Flug";
    out += "<div class=\"tf-item fl-it"+(open?" open":"")+"\"><button type=\"button\" class=\"tf-row tf-sum\" data-act=\"tfopen\" data-k=\""+k+"\" aria-expanded=\""+open+"\"><span class=\"tf-ic\">"+ic("plane")+"</span><span class=\"tf-t\"><b>"+esc(t)+"</b><small>"+esc(f.dd ? flSub(f) : "Datum fehlt")+(flOffDraft(f, d) ? " · <i class=\"miss fl-off\">"+esc(flOffDraft(f, d))+"</i>" : "")+"</small></span><em class=\"chev\">"+(open?"⌄":"›")+"</em></button>";
    if(open) out += "<div class=\"tf-body\"><div class=\"tf-f\"><span>Von</span>"+apField(k+".a", f.a, "Flughafen, Stadt oder Code")+"</div><div class=\"tf-f\"><span>Nach</span>"+apField(k+".b", f.b, "Flughafen, Stadt oder Code")+"</div>"+
      "<div class=\"tf-two\"><label class=\"tf-f\"><span>Abflug</span><input type=\"date\" data-f=\""+k+".dd\" value=\""+esc(f.dd)+"\"></label><label class=\"tf-f\"><span>Uhrzeit (Ortszeit)</span><input type=\"time\" data-f=\""+k+".dt\" value=\""+esc(f.dt)+"\"></label></div>"+
      "<div class=\"tf-two\"><label class=\"tf-f\"><span>Ankunft</span><input type=\"date\" data-f=\""+k+".ad\" value=\""+esc(f.ad)+"\"></label><label class=\"tf-f\"><span>Uhrzeit (Ortszeit)</span><input type=\"time\" data-f=\""+k+".at\" value=\""+esc(f.at)+"\"></label></div>"+
      "<label class=\"tf-f\"><span>Flugnummer</span><input type=\"text\" data-f=\""+k+".no\" value=\""+esc(f.no)+"\" maxlength=\"10\" placeholder=\"z. B. LH 400\" autocomplete=\"off\" autocapitalize=\"characters\"></label>"+
      "<div class=\"tf-two\"><label class=\"tf-f\"><span>Buchungscode</span><input type=\"text\" data-f=\""+k+".bc\" value=\""+esc(f.bc||"")+"\" maxlength=\"12\" autocomplete=\"off\" autocapitalize=\"characters\"></label><label class=\"tf-f\"><span>Sitzplatz</span><input type=\"text\" data-f=\""+k+".seat\" value=\""+esc(f.seat||"")+"\" maxlength=\"8\" autocomplete=\"off\" autocapitalize=\"characters\"></label></div>"+
      "<p class=\"note fl-priv\">"+ic("lock", "ii")+" Buchungscode und Sitzplatz sehen nur Mitreisende, nie Beobachter.</p>"+
      "<div class=\"tf-acts\"><button type=\"button\" class=\"tf-link warn\" data-act=\"tdel\" data-path=\"flights\" data-i=\""+i+"\">Entfernen</button></div></div>";
    out += "</div>";
  });
  return out+"<button type=\"button\" class=\"tf-row tf-add\" data-act=\"tadd\" data-path=\"flights\">+ Flug hinzufügen</button></div>";
}
/* Formular → gespeicherte Flüge; Text = Fehlermeldung */
function flFromDraft(d){
  var out = [], err = null;
  (d.flights||[]).forEach(function(f, i){
    if(err) return; if(!f.a && !f.b && !f.dd && !f.no) return;
    var w = "Flug "+(i+1)+": ";
    if(!f.a || !f.b){ err = w+"Bitte Abflug- und Zielflughafen wählen."; return; }
    if(f.a.c===f.b.c){ err = w+"Abflug- und Zielflughafen sind gleich."; return; }
    if(!parseD(f.dd)){ err = w+"Bitte das Abflugdatum eintragen."; return; }
    var ad = parseD(f.ad) ? f.ad : f.dd; if(ad < f.dd){ err = w+"Die Ankunft liegt vor dem Abflug."; return; }
    if(!parseD(f.ad) && f.dt && f.at && f.at < f.dt) ad = addD(f.dd, 1); // ohne Ankunftsdatum: Ankunft nach Mitternacht = Folgetag
    var o = {id:f.id || uid("f"), a:f.a, b:f.b, dd:f.dd, ad:ad}; if(f.dt) o.dt = f.dt; if(f.at) o.at = f.at;
    var no = (f.no||"").toUpperCase().replace(/\s+/g, " ").trim().slice(0, 10); if(no) o.no = no;
    var bc = (f.bc||"").toUpperCase().trim().slice(0, 12), se = (f.seat||"").toUpperCase().trim().slice(0, 8); if(bc || se){ o.bk = {}; if(bc) o.bk.bc = bc; if(se) o.bk.seat = se; }
    out.push(o);
  });
  return err || out.sort(flSort);
}
/* ---------- Orte suchen (Photon/OpenStreetMap, ohne Schlüssel) ---------- */
var geoRes = {}, geoTimer = null, geoSeq = 0;
function geoField(path, ph){
  return "<div class=\"geo\"><input type=\"search\" data-geo=\""+path+"\" placeholder=\""+ph+"\" autocomplete=\"off\" enterkeyhint=\"search\" aria-label=\""+ph+"\"><div class=\"geores\" id=\"geo-"+path.replace(".","-")+"\"></div></div>";
}
function geoLabel(p){
  var a = [];
  if(p.osm_key!=="place" && (p.street || p.city)) a.push((p.street||"")+(p.housenumber?" "+p.housenumber:""));
  if(p.city && p.city!==p.name) a.push(p.city);
  if(p.state && p.state!==p.name && p.state!==p.city) a.push(p.state);
  if(p.country && p.country!==p.name) a.push(p.country);
  return a.filter(Boolean).join(", ");
}
function geoSearch(path, q){
  var box = $("geo-"+path.replace(".","-")); if(!box) return;
  q = q.trim(); if(q.length < 2){ box.innerHTML = ""; return; }
  var isOrt = /^(orte|plz)/.test(path), my = ++geoSeq, bias = "";
  if(!isOrt && tdraft){ var o = tdraft.orte.map(function(x){ return parseLoc(x.loc); }).filter(function(l){ return l; })[0] || (map && {la:map.getCenter().lat, lo:map.getCenter().lng}); if(o) bias = "&lat="+o.la.toFixed(4)+"&lon="+o.lo.toFixed(4); }
  box.innerHTML = "<p class=\"note\">Suche …</p>";
  var u = "https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit=6&lang=de"+(isOrt ? "&osm_tag=place" : "")+bias;
  fetch(u).then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){
    if(my!==geoSeq) return;
    var res = (j.features||[]).map(function(f){ var p = f.properties||{}, c = f.geometry && f.geometry.coordinates; return c ? {n:p.name || q, sub:geoLabel(p), la:+c[1], lo:+c[0], kind:p.osm_value} : null; }).filter(Boolean);
    geoRes[path] = res;
    box.innerHTML = res.length ? res.map(function(r, i){ return "<button type=\"button\" data-act=\"geopick\" data-path=\""+path+"\" data-i=\""+i+"\"><b>"+esc(r.n)+"</b><small>"+esc(r.sub)+"</small></button>"; }).join("") : "<p class=\"note\">Nichts gefunden. Versuch es mit einem anderen Namen oder wähle den Ort auf der Karte.</p>";
  }).catch(function(){
    // Ersatz: Nominatim (ebenfalls OpenStreetMap)
    var u2 = "https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&accept-language=de&q="+encodeURIComponent(q)+(isOrt ? "&featuretype=settlement" : "");
    fetch(u2).then(function(r){ if(!r.ok) throw r.status; return r.json(); }).then(function(j){
      if(my!==geoSeq) return;
      var res = (j||[]).map(function(x){ var parts = (x.display_name||"").split(", "); return {n:x.name || parts[0] || q, sub:parts.slice(1, 4).join(", "), la:+x.lat, lo:+x.lon}; });
      geoRes[path] = res;
      box.innerHTML = res.length ? res.map(function(r, i){ return "<button type=\"button\" data-act=\"geopick\" data-path=\""+path+"\" data-i=\""+i+"\"><b>"+esc(r.n)+"</b><small>"+esc(r.sub)+"</small></button>"; }).join("") : "<p class=\"note\">Nichts gefunden.</p>";
    }).catch(function(){ if(my===geoSeq) box.innerHTML = "<p class=\"note\">Suche gerade nicht möglich (keine Verbindung?). Du kannst den Ort auch auf der Karte wählen.</p>"; });
  });
}
function geoPick(path, i){
  var r = (geoRes[path]||[])[i]; if(r && path.indexOf("plz")===0){ geoRes[path] = []; closeJpMore(); PL.add = null; plAddOrt(+path.split(".")[1], r); return; } if(!r || !tdraft) return;
  var pp = path.split("."), item = tdraft[pp[0]][+pp[1]];
  item.n = r.n; item.loc = r.la.toFixed(6)+", "+r.lo.toFixed(6);
  if(pp[0]==="orte" && !(tdraft.name||"").trim()) tdraft.name = r.n;
  if(pp[0]==="orte") tdraft.ok = ""; // Ziel gewählt: zuklappen, damit „+ Weiteres Reiseziel“ direkt darunter steht
  tdraft.err = ""; geoRes[path] = [];
  renderSheet();
  if(map) map.easeTo({center:[r.lo, r.la], zoom: pp[0]==="orte" ? 11 : 15, duration: reduceMotion?0:600});
}
/* Kopf eines Bereichs, der sich von unten öffnet (wie Polarsteps): Griff, × links, Titel mittig, Aktion rechts */
var SHX = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M5 5l10 10M15 5L5 15\"/></svg>";
var SHBACK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12.5 4.5 7 10l5.5 5.5\"/></svg>";
function shHead(left, title, sub, right){
  return "<div class=\"sh-head\"><i class=\"sh-grip\" aria-hidden=\"true\"></i>"+left+"<div class=\"sh-t\"><h2>"+title+"</h2>"+(sub ? "<p>"+sub+"</p>" : "")+"</div>"+(right || "<span class=\"sh-sp\"></span>")+"</div>";
}
function shBtn(act, back){ return "<button type=\"button\" class=\"sh-x\" data-act=\""+act+"\" aria-label=\""+(back ? "Zurück" : "Schließen")+"\">"+(back ? SHBACK : SHX)+"</button>"; }
function shGo(lbl){ return "<button type=\"submit\" class=\"sh-go\">"+lbl+"</button>"; }
/* Kalender direkt im Bereich „Neue Reise“: erster Tipp Anreise, zweiter Abreise (früher: eigenes Fenster) */
function nwCalHTML(d){
  var c = d.cm || (function(){ var b = new Date((d.start || rngKey(new Date()))+"T12:00"); return d.cm = {y:b.getFullYear(), m:b.getMonth()}; })();
  var first = new Date(c.y, c.m, 1, 12), lead = (first.getDay() + 6) % 7, nd = new Date(c.y, c.m + 1, 0, 12).getDate(), today = rngKey(new Date());
  var g = ["Mo","Di","Mi","Do","Fr","Sa","So"].map(function(w){ return "<i>"+w+"</i>"; }).join("");
  for(var i = 0; i < lead; i++) g += "<span></span>";
  for(var x = 1; x <= nd; x++){ var k = rngKey(new Date(c.y, c.m, x, 12)), cl = "nw-d";
    if(k===d.start) cl += " s"; if(k===d.end) cl += " e"; if(d.start && d.end && k > d.start && k < d.end) cl += " in";
    if(d.start && d.end && d.start!==d.end) cl += k===d.start ? " rs" : k===d.end ? " re" : ""; if(k===today) cl += " today";
    g += "<button type=\"button\" class=\""+cl+"\" data-act=\"nwday\" data-k=\""+k+"\" aria-pressed=\""+(k===d.start || k===d.end)+"\">"+x+"</button>"; }
  return "<div class=\"nw-cal\"><div class=\"nw-cm\"><b>"+esc(first.toLocaleDateString("de-DE", {month:"long", year:"numeric"}))+"</b><span><button type=\"button\" data-act=\"nwmon\" data-d=\"-1\" aria-label=\"Voriger Monat\">‹</button><button type=\"button\" data-act=\"nwmon\" data-d=\"1\" aria-label=\"Nächster Monat\">›</button></span></div><div class=\"nw-g\">"+g+"</div></div>";
}
function nwDay(k){ var d = tdraft; if(!d) return; d.err = "";
  if(!d.start || d.end){ d.start = k; d.end = ""; } else if(k < d.start) d.start = k; else d.end = k;
  renderSheet(); }
function renderTrip(){
  var t = T();
  if(!tdraft){
    var ro = acct.user && isViewerOf(S.cur);
    var h = "<div class=\"tf-head\"><h2>"+esc(t.name)+"</h2><p>"+tstatHTML(t)+esc(t.opt ? " · noch ohne Termin" : " · "+rangeLabel(t.start,t.end)+" · "+days().length+" Tage")+"</p></div>";
    h += "<div class=\"tf-grp ov\">";
    if(!t.opt) h += "<div class=\"tf-row\"><span>Anreise</span><b>"+esc(dayByKey(t.start) ? dayByKey(t.start).title : t.start)+(t.arr?" · "+esc(t.arr):"")+"</b></div>";
    if(!t.opt) h += "<div class=\"tf-row\"><span>Abreise</span><b>"+esc(dayByKey(t.end) ? dayByKey(t.end).title : t.end)+(t.dep?" · "+esc(t.dep):"")+"</b></div>";
    (t.hotels.length ? t.hotels : t.opt ? [] : [null]).forEach(function(x, i){ h += "<div class=\"tf-row\"><span>"+(i===0?(t.hotels.length>1?"Hotels":"Hotel"):"")+"</span><b>"+(x ? esc(x.n)+"<small>"+shortD(x.from)+"–"+shortD(x.to)+"</small>" : "noch keins")+"</b></div>"; });
    t.orte.forEach(function(x, i){ h += "<div class=\"tf-row\"><span>"+(i===0?(t.orte.length>1?"Orte":"Ort"):"")+"</span><b>"+esc(x.n)+(x.from?"<small>"+shortD(x.from)+"–"+shortD(x.to)+"</small>":"")+"</b></div>"; });
    (t.flights||[]).forEach(function(f, i){ h += "<div class=\"tf-row fl-ov\"><span>"+(i===0?(t.flights.length>1?"Flüge":"Flug"):"")+"</span><b>"+esc(f.a.c+" → "+f.b.c)+"<small>"+esc(flSub(f))+"</small></b></div>"; });
    if(!ro) h += finRO() ? "<button type=\"button\" class=\"tf-row tf-add\" data-act=\"finedit\">Bearbeitungsmodus</button>" : "<button type=\"button\" class=\"tf-row tf-add\" data-act=\"pfshare\" data-trip=\""+esc(S.cur)+"\">Reise-Einstellungen</button>";
    h += "</div>";
    h += shareBlock();
    if(!ro) h += offHTML();
    var jr = t.journal || {}, any = false, jh = "";
    days().forEach(function(d){
      var J = jr[d.key] || {}, done = (t.order[d.key]||[]).filter(function(id){ return t.done[id]; });
      if(!J.hl && !J.text && !done.length) return; any = true;
      jh += "<div class=\"jday\"><button type=\"button\" class=\"pill"+yel(d)+"\" style=\"background:"+dayColor(d)+"\" data-act=\"gotoday\" data-day=\""+d.key+"\">Tag "+d.n+" · "+esc(d.lbl)+"</button>";
      if(J.hl) jh += "<p class=\"jhl\"><span class=\"star\">★</span> "+esc(J.hl)+"</p>";
      if(done.length) jh += "<ul class=\"jlist\">"+jItems(done.filter(function(id){ return P(id); }), d.key)+"</ul>";
      if(J.text) jh += "<textarea class=\"jedit\" id=\"jText-"+d.key+"\" data-j=\"text\" data-jd=\""+d.key+"\" rows=\"3\" maxlength=\"5000\" aria-label=\"Weitere Notizen "+esc(d.lbl)+"\">"+esc(J.text)+"</textarea>";
      jh += "</div>";
    });
    h += "<div class=\"sec\"><h4>Reisetagebuch</h4>"+(any ? jh : "<p class=\"empty\">Noch keine Einträge. Schreib im Tagesplan unter „Tagebuch“, was ihr erlebt habt.</p>")+"</div>";
    h += "<div class=\"backup\"><button type=\"button\" class=\"btn g s\" data-act=\"export\">Plan als Datei sichern</button><label class=\"btn g s\" for=\"impFile\">Sicherung laden</label><input type=\"file\" id=\"impFile\" accept=\"application/json,.json\"></div>";
    return h;
  }
  var d = tdraft; ortInit(d);
  if(d.ok===undefined){ d.ok = d.mode==="new" ? "orte.0" : ""; d.hotels.forEach(function(x,i){ if(!d.ok && !x.tbd && (!(x.n||"").trim() || !(x.loc||"").trim())) d.ok = "hotels."+i; }); }
  var h2 = "<form class=\"tf\" id=\"tForm\" novalidate>"+shHead(shBtn("tcancel"), d.mode==="new" ? "Neue Reise" : "Reise bearbeiten", "", shGo(d.mode==="new" ? "Anlegen" : "Sichern"));
  // Option: Reise ohne Termin, nur Name und mindestens ein Ort
  h2 += "<div class=\"tf-grp tf-optg\"><button type=\"button\" class=\"tf-row tf-opt\" data-act=\"topt\" role=\"switch\" aria-checked=\""+!!d.opt+"\"><span class=\"tf-t\"><b>Option</b><small>"+(d.opt ? (d.mode==="edit" && T() && Object.keys(T().order||{}).some(function(k){ return (T().order[k]||[]).length; }) ? "Ohne Termin – geplante Tage wandern beim Speichern zurück in die Wunschliste" : "Ohne Termin – nur Name und Reiseziel nötig") : "Noch nicht fest? Ohne Termin anlegen")+"</small></span><span class=\"sw2\" aria-hidden=\"true\"></span></button></div>";
  // Reihenfolge (Ferdinand 06.12.): Name → Reiseziele (mehrere) → Zeitraum → Flüge → Unterkunft (optional); Name leer = vom ersten Ziel übernommen – in „Neue Reise“ und „Reise bearbeiten“ gleich
  var nameBlk = "<div class=\"tf-lbl\">Name</div><div class=\"tf-grp\"><label class=\"tf-row\"><span>Name</span><input type=\"text\" data-f=\"name\" value=\""+esc(d.name)+"\""+(d.mode==="edit" && !canManage(S.cur) ? " disabled" : "")+" maxlength=\"60\" placeholder=\"z. B. Portugal-Rundreise\" autocomplete=\"off\"></label></div>";
  function pill(f, typ, ph, al){ var v = d[f] || "";
    if(typ==="d") return "<button type=\"button\" class=\"tf-pill d"+(v?" on":"")+"\" data-act=\"rngopen\" data-f=\""+f+"\" aria-label=\""+al+(v ? ": "+esc(tfPillTxt("d", v)) : "")+"\" aria-haspopup=\"dialog\"><b>"+esc(v ? tfPillTxt("d", v) : ph)+"</b></button>"; return "<label class=\"tf-pill "+typ+(v?" on":"")+"\"><b data-ph=\""+ph+"\">"+esc(v ? tfPillTxt(typ, v) : ph)+"</b><input type=\""+(typ==="d"?"date":"time")+"\" data-f=\""+f+"\" value=\""+esc(v)+"\" aria-label=\""+al+"\"></label>"; }
  var zeitBlk = "";
  if(!d.opt) zeitBlk = "<div class=\"tf-lbl\">Zeitraum<small id=\"tfNights\">"+esc(tfNights(d))+"</small></div><div class=\"tf-grp\">"+
    "<div class=\"tf-row tf-span\"><span>Anreise</span>"+pill("start", "d", "Datum", "Anreisedatum")+pill("arr", "t", "Uhrzeit", "Ankunftszeit")+"</div>"+
    "<div class=\"tf-row tf-span\"><span>Abreise</span>"+pill("end", "d", "Datum", "Abreisedatum")+pill("dep", "t", "Uhrzeit", "Abflugzeit")+"</div></div>";
  function dbtn(f, v, ph){ return "<button type=\"button\" class=\"tf-pill d"+(v?" on":"")+"\" data-act=\"rngopen\" data-f=\""+f+"\" aria-haspopup=\"dialog\"><b>"+esc(v ? tfPillTxt("d", v) : ph)+"</b></button>"; }
  function items(kind, title, addLbl, searchPh, icon){
    var zc = kind==="orte" && ortChainOn(d);
    if(zc){ var nU = ortUsed(d), nT = ortTotal(d); title += "<small class=\"nn-prog"+(nU < nT ? " open" : "")+"\">"+nU+"/"+nT+" Nächte geplant</small>"; }
    var out = "<div class=\"tf-lbl\">"+title+"</div><div class=\"tf-grp\">", srchShown = false;
    d[kind].forEach(function(x, i){
      var k = kind+"."+i, open = d.ok===k, has = !!parseLoc(x.loc||""), nm = (x.n||"").trim();
      if(kind==="hotels" && x.tbd){
        // Hotel noch unklar: kein Fehler, später unter „Reise bearbeiten“ nachtragen
        out += "<div class=\"tf-item tbd"+(open?" open":"")+"\"><button type=\"button\" class=\"tf-row tf-sum\" data-act=\"tfopen\" data-k=\""+k+"\" aria-expanded=\""+open+"\"><span class=\"tf-ic\">"+icon+"</span><span class=\"tf-t\"><b>Hotel noch unklar</b><small>später nachtragen</small></span><em class=\"chev\">"+(open?"⌄":"›")+"</em></button>";
        if(open) out += "<div class=\"tf-body\"><div class=\"tf-acts\"><button type=\"button\" class=\"tf-link\" data-act=\"htbd\" data-i=\""+i+"\">Hotel jetzt eintragen</button><button type=\"button\" class=\"tf-link warn\" data-act=\"tdel\" data-path=\"hotels\" data-i=\""+i+"\">Entfernen</button></div></div>";
        out += "</div>"; return;
      }
      if(kind==="orte" && d.mode==="new" && !has && !nm){ // Anlegen: leeres Ziel nur als Suchfeld (Name, Daten, Lage erst nach der Auswahl)
        if(d.ok!==k) return; // erst nach „+ Reiseziel hinzufügen“ (Tastatur geht erst dann auf)
        srchShown = true;
        out += "<div class=\"tf-item nw-srch\"><div class=\"tf-body\">"+geoField(k, searchPh)+(d.orte.length > 1 ? "<div class=\"tf-acts\"><button type=\"button\" class=\"tf-link warn\" data-act=\"tdel\" data-path=\"orte\" data-i=\""+i+"\">Entfernen</button></div>" : "")+"</div></div>"; return; }
      var sub = d.opt ? "" : (x.from ? shortD(x.from)+"–"+shortD(x.to||x.from) : (kind==="orte" ? (d.orte.length > 1 ? "Nächte nach dem Zeitraum" : "ganze Reise") : "")) ;
      if(zc){ // Nächte je Ziel: Griff links, Zusammenfassung, −/+ rechts
        var nn = x.nn || 0, full = ortUsed(d) >= ortTotal(d);
        out += "<div class=\"tf-item zc"+(open?" open":"")+"\" data-i=\""+i+"\"><div class=\"tf-zh\"><span class=\"tf-grip\" role=\"button\" aria-label=\"Ziehen zum Umsortieren\" title=\"Ziehen zum Umsortieren\"><svg viewBox=\"0 0 20 20\" aria-hidden=\"true\"><path d=\"M4 6.5h12M4 10h12M4 13.5h12\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\"/></svg></span>"+
          "<button type=\"button\" class=\"tf-row tf-sum\" data-act=\"tfopen\" data-k=\""+k+"\" aria-expanded=\""+open+"\"><span class=\"tf-t\"><b>"+esc(nm || "Neuer Ort")+"</b><small>"+esc(nn ? shortD(x.from)+"–"+shortD(x.to) : "ohne Nacht · "+shortD(x.from))+(has ? "" : " · <i class=\"miss\">Lage fehlt</i>")+"</small></span></button>"+
          "<span class=\"nn-st\"><button type=\"button\" data-act=\"nnstep\" data-i=\""+i+"\" data-d=\"-1\" aria-label=\"Eine Nacht weniger\""+(nn ? "" : " disabled")+">−</button><b aria-live=\"polite\">"+nn+"<small>"+(nn===1 ? "Nacht" : "Nächte")+"</small></b><button type=\"button\" data-act=\"nnstep\" data-i=\""+i+"\" data-d=\"1\" aria-label=\"Eine Nacht mehr\""+(full ? " disabled" : "")+">+</button></span></div>";
      } else
      out += "<div class=\"tf-item"+(open?" open":"")+"\"><button type=\"button\" class=\"tf-row tf-sum\" data-act=\"tfopen\" data-k=\""+k+"\" aria-expanded=\""+open+"\"><span class=\"tf-ic\">"+icon+"</span><span class=\"tf-t\"><b>"+esc(nm || (kind==="hotels" ? "Neues Hotel" : "Neuer Ort"))+"</b><small>"+esc(sub)+(sub?" · ":"")+(has ? "<i class=\"ok\">Lage gesetzt</i>" : kind==="hotels" && !nm ? "<i class=\"opt\">optional</i>" : "<i class=\"miss\">Lage fehlt</i>")+"</small></span><em class=\"chev\">"+(open?"⌄":"›")+"</em></button>";
      if(open){
        out += "<div class=\"tf-body\">"+geoField(k, searchPh)+
          "<label class=\"tf-f\"><span>Name</span><input type=\"text\" data-f=\""+k+".n\" value=\""+esc(x.n)+"\" maxlength=\"80\" autocomplete=\"off\"></label>"+
          (d.opt ? "" : "<div class=\"tf-two\"><div class=\"tf-f\"><span>"+(kind==="hotels"?"Check-in":zc?"Ankunft":"Von")+"</span>"+dbtn(k+".from", x.from, kind==="hotels" ? "Datum" : "Reisebeginn")+"</div><div class=\"tf-f\"><span>"+(kind==="hotels"?"Check-out":zc?"Abreise":"Bis")+"</span>"+dbtn(k+".to", x.to, kind==="hotels" ? "Datum" : "Reiseende")+"</div></div>")+
          "<details class=\"tf-loc\""+(has?"":" open")+"><summary>Lage "+(has?"<small>"+esc(x.loc)+"</small>":"eingeben")+"</summary><input type=\"text\" data-f=\""+k+".loc\" value=\""+esc(x.loc)+"\" placeholder=\"Maps-Link oder Koordinaten, z. B. 40.7561, -73.9930\" autocomplete=\"off\"></details>"+
          "<div class=\"tf-acts\"><button type=\"button\" class=\"tf-link\" data-act=\"pick\" data-target=\""+k+".loc\">Auf der Karte wählen</button>"+(kind==="hotels" && !has ? "<button type=\"button\" class=\"tf-link\" data-act=\"htbd\" data-i=\""+i+"\">Noch unklar</button>" : "")+"<button type=\"button\" class=\"tf-link warn\" data-act=\"tdel\" data-path=\""+kind+"\" data-i=\""+i+"\">Entfernen</button></div></div>";
      }
      out += "</div>";
    });
    var srchOpen = srchShown; /* Knopf nur weglassen, wenn das Suchfeld wirklich dasteht – nie eine leere Gruppe */
    if(kind==="orte" && d.mode==="new" && !d.orte.some(function(o){ return (o.n||"").trim() || parseLoc(o.loc||""); })) addLbl = "Reiseziel hinzufügen";
    if(!srchOpen) out += "<button type=\"button\" class=\"tf-row tf-add\" data-act=\"tadd\" data-path=\""+kind+"\">+ "+addLbl+"</button>";
    out += "</div>";
    return out;
  }
  if(d.mode==="new" && d.step===2){ // Neue Reise, Schritt 2 (alles optional): Reiseziele mit Nächten, Mitreisende, gemerkte Orte übernehmen
    var h4 = "<form class=\"tf tf-new nw-a nw-a2\" id=\"tForm\" novalidate>"+shHead(shBtn("tback", true), "Neue Reise", "Schritt 2 von 2", shGo("Anlegen"))+"<div class=\"nw-steps\" aria-label=\"Schritt 2 von 2\"><i class=\"on\"></i><i class=\"on\"></i></div>";
    h4 += "<p class=\"tf-ctx\"><b>"+esc(d.name)+"</b><span>"+esc(d.opt ? "Option ohne Termin" : rangeLabel(d.start, d.end)+" · "+tfNights(d))+"</span></p>";
    h4 += items("orte", "Reiseziele"+(ortChainOn(d) ? "" : "<small>optional</small>"), "Weiteres Reiseziel", "Stadt suchen, z. B. Lissabon …", ic("pin", "ii"));
    h4 += nwInvHTML(d) + nwZHTML(d);
    if(d.err) h4 += "<p class=\"err\" role=\"alert\">"+esc(d.err)+"</p>";
    h4 += "</form>";
    return h4;
  }
  if(d.mode==="new" && d.step){ // Neue Reise, Schritt 1: großer Name, Termin-Umschalter, Kalender direkt im Bereich (zwei Tipps)
    var rg = !d.opt && d.start && d.end, h3 = "<form class=\"tf tf-new nw-a\" id=\"tForm\" novalidate>"+shHead(shBtn("tcancel"), "Neue Reise", "", shGo("Weiter"))+"<div class=\"nw-steps\" aria-label=\"Schritt 1 von 2\"><i class=\"on\"></i><i></i></div>";
    h3 += "<label class=\"nw-name nw-big\"><span class=\"nw-vh\">Name</span><input type=\"text\" data-f=\"name\" value=\""+esc(d.name)+"\" maxlength=\"60\" placeholder=\"Wie heißt die Reise?\" autocomplete=\"off\" enterkeyhint=\"done\"></label><p class=\"nw-hint\">z. B. Portugal im Dezember</p>";
    h3 += "<div class=\"nw-seg nw-chips\" role=\"radiogroup\" aria-label=\"Termin\"><button type=\"button\" role=\"radio\" data-act=\"tunk\" data-v=\"0\" aria-checked=\""+!d.opt+"\">Termin steht</button><button type=\"button\" role=\"radio\" data-act=\"tunk\" data-v=\"1\" aria-checked=\""+!!d.opt+"\">Weiß ich noch nicht</button></div>";
    if(d.opt) h3 += "<div class=\"nw-opt\">"+ic("cal", "ii")+"<p><b>Als Option anlegen</b><small>Sammle schon Orte. Den Termin trägst du später ein.</small></p></div>";
    else h3 += nwCalHTML(d)+"<p class=\"nw-n nw-sum\" id=\"tfNights\"><b>"+esc(d.start ? tfPillTxt("d", d.start)+" – "+(d.end ? tfPillTxt("d", d.end) : "…") : "Anreise antippen")+"</b><small>"+esc(rg ? tfNights(d) : d.start ? "Jetzt Abreise antippen" : "dann Abreise")+"</small></p>";
    if(d.err) h3 += "<p class=\"err\" role=\"alert\">"+esc(d.err)+"</p>";
    h3 += "</form>";
    return h3;
  }
  h2 += nameBlk;
  h2 += items("orte", d.orte.length > 1 ? "Reiseziele" : "Reiseziel", "Weiteres Reiseziel", "Stadt suchen, z. B. Lissabon …", ic("pin", "ii"));
  var og = ortChainOn(d) ? [] : ortGaps(d); if(og.length) h2 += "<p class=\"note tf-gap\" role=\"status\">"+og.map(esc).join("<br>")+"</p>";
  h2 += zeitBlk + (d.opt ? "" : flFormBlk(d));
  if(!d.opt) h2 += d.mode==="edit" ? tfStayRow() : items("hotels", "Unterkunft<small>optional</small>", "Unterkunft hinzufügen", "Hotel oder Adresse suchen …", "H");
  if(d.mode==="edit") h2 += "<div class=\"tf-lbl\">Teilen</div><div class=\"tf-grp\"><button type=\"button\" class=\"tf-row tf-sum\" data-act=\"shopen\"><span class=\"tf-ic\">"+"<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"7.5\" cy=\"7\" r=\"2.8\"/><path d=\"M2.5 16c.5-2.8 2.5-4.3 5-4.3s4.5 1.5 5 4.3M15 6.5v5M12.5 9h5\"/></svg>"+"</span><span class=\"tf-t\"><b>Mitreisende &amp; Beobachter</b><small>"+shSummary()+"</small></span><em class=\"chev\">›</em></button></div>";
  if(d.err) h2 += "<p class=\"err\" role=\"alert\">"+esc(d.err)+"</p>";
  h2 += "</form>";
  // Löschen immer ganz unten, über die volle Breite
  h2 += (d.mode==="edit" && canDelTrip(S.cur) ? "<div class=\"row tf-del\"><button type=\"button\" class=\"btn deltrip\" data-act=\"deltrip\">"+ic("del")+"Reise löschen</button></div>" : "");
  return h2;
}
// Reise bearbeiten: Unterkünfte nur noch als Verweis auf den eigenen Reiter (keine doppelte Eingabe)
function tfStayRow(){
  var hs = T().hotels || [], ns = stayNights(), nb = ns.filter(function(D){ return nightAny(D.key); }).length;
  return "<div class=\"tf-lbl\">Unterkünfte</div><div class=\"tf-grp\"><button type=\"button\" class=\"tf-row tf-sum\" data-act=\"tstay\"><span class=\"tf-ic\">"+icon("hotel", "ii")+"</span><span class=\"tf-t\"><b>"+(hs.length ? esc(hs.map(function(h){ return h.n; }).join(", ")) : "Noch keine Unterkunft")+"</b><small>"+nb+" von "+ns.length+" Nächten gebucht · im Reiter „Unterkünfte“</small></span><em class=\"chev\">›</em></button></div>";
}
function tfDirty(){ var d = tdraft, o = tripToDraft(T(), "edit"); if(!d) return false; var pick = function(x){ return JSON.stringify([x.name, x.start, x.end, x.arr||"", x.dep||"", !!x.opt, x.orte.map(function(q){ return [q.n, q.loc, q.from, q.to]; }), (x.flights||[]).map(function(f){ return [f.a && f.a.c, f.b && f.b.c, f.dd, f.dt, f.ad, f.at, f.no, f.bc||"", f.seat||""]; })]); }; return pick(d)!==pick(o); }
function tfToStay(){ if(tfDirty()){ toast("Erst speichern oder abbrechen, dann Unterkünfte planen", false); return; } tdraft = null; tab = "stay"; renderSheet(); scheduleOverlay(); if(sheetState==="peek" || sheetState==="min") setSheet("mid"); }
function saveTrip(){
  var d = tdraft, name = (d.name||"").trim();
  if(d.mode==="edit" && !canManage(S.cur)) name = T().name; // Name ändern nur Besitzer und Admins
  if(!name) return "Bitte gib der Reise einen Namen.";
  if(d.opt) return saveOptTrip(d, name);
  if(!parseD(d.start) || !parseD(d.end)) return "Bitte trage An- und Abreise ein.";
  if(d.end < d.start) return "Die Abreise liegt vor der Anreise.";
  tfClampItems();
  if((parseD(d.end)-parseD(d.start))/864e5 > 59) return "Eine Reise kann im Prototyp höchstens 60 Tage haben.";
  var hotels = [], orte = [], err = null;
  if(d.mode!=="edit") d.hotels.forEach(function(x,i){
    if(err) return; if(x.tbd || (!(x.n||"").trim() && !(x.loc||"").trim())) return; var loc = parseLoc(x.loc);
    if(!(x.n||"").trim()) { err = "Hotel "+(i+1)+": Bitte gib einen Namen ein."; return; }
    if(!loc){ err = "Hotel "+(i+1)+": Lage nicht erkannt. Füge einen langen Maps-Link oder Koordinaten ein oder wähle sie auf der Karte."; return; }
    var hh = {id:x.id||uid("h"), n:x.n.trim().slice(0,80), la:loc.la, lo:loc.lo, from:parseD(x.from)?x.from:d.start, to:parseD(x.to)?x.to:d.end};
    if(x.src && T().places[x.src] && (x.loc===locStr(T().places[x.src]))) hh.src = x.src; // Herkunft aus der Unterkunftsliste, solange die Lage stimmt
    hotels.push(hh);
  });
  d.orte.forEach(function(x,i){
    if(err) return; if(!(x.n||"").trim() && !(x.loc||"").trim()) return;
    var loc = parseLoc(x.loc);
    if(loc===false){ err = "Ort "+(i+1)+": Lage nicht erkannt."; return; }
    var o = {id:x.id||uid("o"), n:(x.n||"").trim().slice(0,60)||"Ort "+(i+1), from:parseD(x.from)?x.from:"", to:parseD(x.to)?x.to:""};
    if(loc){ o.la = loc.la; o.lo = loc.lo; } if(x.v) o.v = x.v;
    orte.push(o);
  });
  if(err) return err;
  var fls = flFromDraft(d); if(typeof fls==="string") return fls;
  if(d.mode==="new"){
    var t = newTripObj({name:name.slice(0,60), start:d.start, end:d.end, arr:d.arr, dep:d.dep, hotels:hotels, orte:orte});
    if(fls.length) t.flights = flSplitBk(t, fls);
    Object.keys(S.trips).forEach(function(k){ if(S.trips[k].starter && S.trips[k].seed) delete S.trips[k]; });
    S.trips[t.id] = t; S.cur = t.id;
  } else {
    var t2 = T();
    delete t2.opt; t2.name = name.slice(0,60); t2.start = d.start; t2.end = d.end; t2.arr = d.arr; t2.dep = d.dep; t2.orte = orte;
    if(d.mv) ortMoveApply(t2, d.mv); // Tagesplan und Unterkünfte ziehen mit ihrem Ziel
    if(fls.length || t2.flights) t2.flights = flSplitBk(t2, fls);
    t2.hotels.forEach(function(h){ if(h.from < d.start) h.from = d.start; if(h.to > d.end) h.to = d.end; }); // Unterkünfte bleiben, Nächte im neuen Zeitraum
    Object.keys(t2.order).forEach(function(k){ if(k < d.start || k > d.end) delete t2.order[k]; }); // Stopps außerhalb wandern zurück in die Wunschliste
  }
  return null;
}

// Option speichern: ohne Termin, Hotels bleiben unverändert, nur Orte mit Namen
function saveOptTrip(d, name){
  var orte = [], err = null;
  d.orte.forEach(function(x, i){
    if(err) return; var nm = (x.n||"").trim(); if(!nm && !(x.loc||"").trim()) return;
    var loc = parseLoc(x.loc); if(loc===false){ err = "Ort "+(i+1)+": Lage nicht erkannt."; return; }
    var o = {id:x.id||uid("o"), n:nm.slice(0,60)||"Ort "+(i+1), from:"", to:""}; if(loc){ o.la = loc.la; o.lo = loc.lo; } orte.push(o);
  });
  if(err) return err;
  if(!orte.length && d.mode!=="new") return "Bitte trage mindestens einen Ort ein."; // neue Option darf ohne Ort starten, Ziele kommen im Planer
  if(d.mode==="new"){
    var t = newTripObj({name:name.slice(0,60), start:"", end:"", hotels:[], orte:orte, opt:true});
    Object.keys(S.trips).forEach(function(k){ if(S.trips[k].starter && S.trips[k].seed) delete S.trips[k]; });
    S.trips[t.id] = t; S.cur = t.id;
  } else {
    var t2 = T(); t2.opt = true; t2.name = name.slice(0,60); t2.start = ""; t2.end = ""; t2.arr = ""; t2.dep = ""; t2.orte = orte;
    t2.order = {}; // ohne Tage: geplante Stopps zurück in die Wunschliste
  }
  return null;
}
function renderWishPop(){
  var el = $("wishPop");
  if(!draft.open || pick){ el.hidden = true; return; }
  var f = document.activeElement, fid = f && f.id;
  el.innerHTML = wishForm(); el.hidden = false;
  if(fid && $(fid) && el.contains($(fid))) $(fid).focus();
}
var sheetTab = "day";
/* aus einem Ziel geöffnet („Reise planen“): Schließen führt zurück zum Ziel-Pop-up im Profil */
function closeTrip(){ if(tab!=="trip") return; var back = tdraft && tdraft.back; tab = sheetTab; tdraft = null; renderSheet(); scheduleOverlay(); if(back==="prof") openProfile(); else if(back==="ls") openLsPage(); else if(back && Z(back)) openZiele(back); }
function wishTab(){
  var wAll = wishes().length, wPool = listPool().filter(function(p){ return !dayOf(p.id) && catOk(p.c) && nbMatch(p) && grpOk(p) && qMatch(p); }).length;
  var wFilt = wPool!==wAll || activeList!=="open";
  var sc = noTrip() ? 0 : stayCount(), st = $("tabStay"), sh = "Unterkünfte"+(sc ? "<small>"+sc+"</small>" : ""); if(st && st.innerHTML!==sh) st.innerHTML = sh;
  $("tabWish").innerHTML = "Wunschliste<small"+(wFilt?" class=\"filt\" title=\""+wPool+" von "+wAll+" (gefiltert)\"":"")+">"+wPool+(wFilt?"<i> / "+wAll+"</i>":"")+"</small>";
}
function renderSheet(){

  wishTab();
  if(sorting){ sheetPending = true; return; }
  var toStay = tab==="stay"; if(toStay) tab = "day"; // früherer Reiter Unterkünfte → Unterseite im Planer
  if(tab==="day" || tab==="wish") sheetTab = tab;
  document.body.classList.toggle("tabday", sheetTab==="day");
  $("tabDay").setAttribute("aria-selected", sheetTab==="day");
  $("tabWish").setAttribute("aria-selected", sheetTab==="wish");
  $("tabStay").setAttribute("aria-selected", sheetTab==="stay");
  var body = $("body"), st = body.scrollTop, ae = document.activeElement, fk = null;
  var tp = $("tripPop"), card = tp.querySelector(".ag-card"), tst = card ? card.scrollTop : 0;
  if(ae && (body.contains(ae) || tp.contains(ae)) && ae.id && /INPUT|TEXTAREA/.test(ae.tagName)){ fk = {id:ae.id, v:ae.value, a:ae.selectionStart, b:ae.selectionEnd}; }
  applyRO();
  var zsv = zsOn(); document.body.classList.toggle("zsel", !!zsv);
  body.innerHTML = zsv===BRW ? brwHTML() : zsv ? zsListHTML(zsv, "map") : noTrip() ? noTripHTML() : sheetTab==="wish" ? renderWish() : renderDay();
  body.scrollTop = st;
  fillPhotos(body);
  // Reise-Ansicht als eigenes Fenster
  if(tab==="trip" && !pick){
    var wasOpen = !tp.hidden;
    var inner = (tdraft ? "" : "<button type=\"button\" class=\"ag-x\" data-act=\"tripclose\" aria-label=\"Schließen\">×</button>")+renderTrip();
    // Bereich von unten: Karte bleibt beim Neuzeichnen stehen (fährt nur beim Öffnen ein, wie die Kartensuche)
    if(wasOpen && card && card.classList.contains("sh-card")===!!tdraft) card.innerHTML = inner;
    else tp.innerHTML = "<div class=\"ag-card"+(tdraft ? " sh-card" : "")+"\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reise\">"+inner+"</div>";
    if(tdraft && !(wasOpen && tp.classList.contains("sh-on"))) shIn(tp);
    tp.classList.toggle("sh-on", !!tdraft);
    tp.hidden = false; document.body.classList.add("glass");
    card = tp.querySelector(".ag-card"); if(wasOpen) card.scrollTop = tst;
    fillPhotos(tp);
  } else if(!tp.hidden){ tp.hidden = true; tp.innerHTML = ""; tp.classList.remove("sh-on"); if($("acctPop").hidden) document.body.classList.remove("glass"); }
  if(PL.open) plRenderSoon();
  if(fk){ var ne = $(fk.id); if(ne){ if(ne.value!==fk.v && /TEXTAREA|INPUT/.test(ne.tagName)) ne.value = fk.v; try { ne.focus({preventScroll:true}); ne.setSelectionRange(fk.a, fk.b); } catch(e){} } }
  renderWishPop(); shRender();
  if(toStay && !(PL.open && PL.v==="stay")){ plOpen("stay"); scheduleOverlay(); }
}
var RO_ACTS = {"gssave":1,"gsno":1,"grpaskyes":1,"grpplan":1,"gtsave":1,"chgrptake":1,"grpkind":1,"lpphoto":1,"placevis":1,"placevispick":1,"itemvis":1,"itemvispick":1,"vis":1,"rateover":1,"sugadd":1,"done":1,"plan":1,"planpick":1,"planend":1,"planins":1,"planinspick":1,"unplan":1,"swdel":1,"delplace":1,"wpark":1,"wunpark":1,"revisit":1,"revpick":1,"phmovepop":1,"phmoveto":1,"movepop":1,"movepick":1,"grppick":1,"grpset":1,"grpmanage":1,"grpdel":1,"grpedit":1,"newwish":1,"newlist":1,"dellist":1,"lmode":1,"legalt":1,"rate":1,"jphl":1,"jhl":1,"jins":1,"phdel":1,"tripedit":1,"deltrip":1,"lpday":1,"lpwish":1,"lphotel":1,"stay2h":1,"staymark":1,"stayadd":1,"staybook":1,"staygap":1,"staysave":1,"stayunbook":1,"poiadd":1,"undo":1,"tadd":1,"tdel":1,"pick":1,"arm":1,"move":1,"time":1}; // Details (jpedit) dürfen alle öffnen: ansehen und kommentieren
function isViewer(){ return !!(acct.user && S && isViewerOf(S.cur)); }
/* Abgeschlossene Reise: Ansicht wie für Beobachter, bis man „Reise bearbeiten“ wählt (gilt nur in dieser Sitzung und für diese Reise) */
/* Ansichts- und Bearbeitungsmodus eigener Reisen: abgeschlossene starten in der Ansicht, alle anderen im Bearbeiten.
   Umschalten oben im Reise-Menü (Auge/Stift); gilt für die gewählte Reise, bis eine andere gewählt wird. */
var finEd = "", finM = "";
function ownTrip(){ return !!(S && S.trips[S.cur] && !isViewerOf(S.cur) && !T().ziel); }
function tripMode(){ return finEd===S.cur && finM ? finM : tripStatus(T())==="done" ? "view" : "edit"; }
function setTripMode(m){ finEd = S.cur; finM = m; penEd = ""; }
function finRO(){ return ownTrip() && tripMode()==="view"; }
/* Stift im Ansichtsmodus (Ferdinand 07.12.): Besitzer, Admins und Mitreisende (nicht Beobachter) starten das Bearbeiten direkt dort,
   wo sie gerade sind – kleiner grauer Kreis links neben dem × bzw. ⋯; Antippen schaltet die Reise auf „Bearbeiten“, alles bleibt offen */
// nach dem Stift steht an derselben Stelle das Auge: zurück in die Ansicht (Ferdinand 07.12. 20:51); gilt, solange man über den Stift im Bearbeiten ist
var penEd = "";
// Tageskopf (Telefon k2 und Breitbild .dh2): einziger Wechsel Ansicht/Bearbeiten (Ferdinand 08.12.2026) – Stift in der Ansicht, Auge beim Bearbeiten
function edToggle(cls){ var p = edPen(cls); if(p) return p;
  return ownTrip() && !isViewer() && !zsOn() && tripMode()==="edit" ? "<button type=\"button\" class=\"edpen "+(cls||"")+" edeye\" data-act=\"roview\" aria-label=\"Zur Ansicht\" title=\"Ansicht\">"+ic("eye")+"</button>" : ""; }
function edPen(cls){
  var c = "edpen"+(cls ? " "+cls : "");
  if(finRO()) return "<button type=\"button\" class=\""+c+"\" data-act=\"roedit\" aria-label=\"Bearbeiten\" title=\"Bearbeiten\">"+ic("edit")+"</button>";
  if(penEd && penEd===S.cur && ownTrip() && tripMode()==="edit") return "<button type=\"button\" class=\""+c+" edeye\" data-act=\"roview\" aria-label=\"Zurück zur Ansicht\" title=\"Ansicht\">"+ic("eye")+"</button>";
  return "";
}
function finJ(){ return isRO() && !T().ziel && tripStatus(T())==="done"; } // abgeschlossen + Ansicht (eigene oder beobachtete): Tagesplan ist nur noch Tagebuch
// gewählte Reise bzw. gewähltes Ziel steht immer oben im Reise-Menü, mit Haken
function curTopHTML(ctx){
  var cur = scopeCur(ctx), t = cur && S.trips[cur]; if(!t) return "";
  var sub = t.ziel ? "Ziel" : null, ob = !t.ziel && isViewerOf(cur);
  if(ob) return "<button type=\"button\" class=\"tm-cur tm-obs\" data-act=\"tmcur\""+(ctx==="map" ? " aria-current=\"true\"" : " role=\"menuitemradio\" aria-checked=\"true\"")+"><span class=\"tm-oi\">"+ic("eye")+"</span><span class=\"tm-cn\"><b>"+esc(t.name||"Reise")+"</b><small>"+esc(obsSub(cur))+"</small><small>"+esc(lsTripSub(t))+"</small></span><i class=\"ck\">✓</i></button>";
  if(ctx==="map") return "<button type=\"button\" class=\"tm-cur\" data-act=\"tmcur\" aria-current=\"true\"><span class=\"tm-cn\"><b>"+esc(t.name||"Reise")+"</b><small>"+(sub || tstatHTML(t)+esc(t.opt ? "" : " · "+rangeLabel(t.start,t.end)))+"</small></span><i class=\"ck\">✓</i></button>";
  return "<button type=\"button\" class=\"tm-cur\" data-act=\"tmcur\" role=\"menuitemradio\" aria-checked=\"true\"><span class=\"ai\">"+(t.ziel ? "<span class=\"dc-tz\" style=\"--cc:"+tripColor(cur)+"\">"+ZBM+"</span>" : "<i class=\"dc-tdot\" style=\"--cc:"+tripColor(cur)+"\"></i>")+"</span><span>"+esc(t.name||"Reise")+"<small class=\"ls-tsub\">"+esc(sub || lsTripSub(t))+"</small></span><span class=\"ck\">✓</span></button>";
}
// Umschalter Ansicht (Auge) / Bearbeiten (Stift) direkt unter der gewählten Reise
function finRow(){
  if(!ownTrip() || zsOn()) return "";
  var m = tripMode(), b = function(v, ico, lbl){ return "<button type=\"button\" data-act=\"tripmode\" data-v=\""+v+"\" aria-pressed=\""+(m===v)+"\" title=\""+lbl+"smodus\">"+ic(ico, "ii")+"<span>"+lbl+"</span></button>"; };
  return "<div class=\"tm-mode\" role=\"group\" aria-label=\"Modus\">"+b("view", "eye", "Ansicht")+b("edit", "edit", "Bearbeiten")+"</div>";
}
function isRO(){ return isViewer() || finRO(); }
/* ÖPNV-Ebenen gesperrt (Beobachter, abgeschlossene Reise in der Ansicht) – nur für die Reise selbst, nicht in der Ziel-Ansicht (z. B. Paris öffnen, aktive Reise New York ist abgeschlossen) */
// ÖPNV gesperrt nur für Beobachter; die eigene abgeschlossene Reise zeigt in der Ansicht die Linien (Ferdinand 30.10.: nur Kartenebenen)
function trRO(){ return isViewer() && !zsOn(); }
var roWas = null;
function applyRO(){
  if(finEd && finEd!==S.cur){ finEd = ""; finM = ""; } // andere Reise gewählt: Modus wieder Standard
  var ro = isRO(), k = ro ? S.cur : "";
  document.body.classList.toggle("ro", ro); document.body.classList.toggle("tro", trRO());
  // Ansicht: keine Wunschliste; abgeschlossene Reise zeigt nur das Tagebuch und heißt auch so
  var dl = finJ() ? "Tagebuch" : "Tagesplan"; k2Bar();
  var tdy = $("tabDay"); if(tdy && tdy.textContent!==dl) tdy.textContent = dl;
  if(ro && tab==="wish") tab = "day";
  if(k===roWas) return; roWas = k;
  // Beobachter: 3D und farbige Karte sind für alle Standard (Knopf 2D/3D ab Zoom 15) – kein eigenes Kippen mehr
  if(mapReady) applyLayers();
}
/* Erledigte Stopps stehen vorn: wer abgehakt wird, rückt direkt hinter die bisher erledigten */
function doneMove(id, k){ k = k || dayOf(id); if(!k) return; var o = ord(k), i = o.indexOf(id); if(i < 0) return;
  if(hFree(k)) o.slice(0, i).forEach(function(x){ if(isHStop(x) && !T().done[x]) T().done[x] = true; }); // Start-Hotel davor: verlassen
  o.splice(i, 1);
  var j = -1; o.forEach(function(x, n){ if(T().done[x]) j = n; }); o.splice(j + 1, 0, id); }
function doneOrderFix(){
  var t = T(); if(!t || t.doneOrd || isRO()) return; var ch = false;
  Object.keys(t.order||{}).forEach(function(k){ var o = t.order[k]; if(!Array.isArray(o)) return; var d = o.filter(function(x){ return t.done[x]; }), u = o.filter(function(x){ return !t.done[x]; }), n = d.concat(u);
    if(n.join("|")!==o.join("|")){ t.order[k] = n; ch = true; } });
  t.doneOrd = 1; save(); if(ch) dirty();
}
function renderAll(){ if(ensureLive()){ save(); pickDefaultDay(); } destSync(); doneOrderFix(); if(acct.user && cmTrip!==S.cur) cmWatch(); else if(acct.user) cmShareAskSoon(); dirty(); applyNoTrip(); applyRO(); renderTop(); renderSheet(); renderCard(); scheduleOverlay(); placeFloating(); navAv(); if(profOpen) renderProfile(); if(lsPage) renderLs(); if(dcPage) renderDc(); if(PL.open) plRender(); }
function pickDefaultDay(){
  var ds = days(), tk = todayKey();
  cur = ds.length ? ((dayByKey(tk) && tk) || ds[0].key) : "";
}

/* ---------- Stopps per Ziehen umsortieren ---------- */
function moveStop(from, to){
  var a = ord(cur); if(from===to || from<0 || to<0 || to>=a.length) return;
  a.splice(to, 0, a.splice(from,1)[0]); save();
}
/* sichtbare Reihenfolge übernehmen; ausgeblendete Stopps behalten ihren Platz */
function applyVisibleOrder(vis){
  var a = ord(cur), set = {}; vis.forEach(function(id){ set[id] = 1; });
  var q = vis.slice(), out = a.map(function(id){ return set[id] ? q.shift() : id; });
  var changed = out.some(function(id, i){ return id!==a[i]; });
  if(changed){ T().order[cur] = out; save(); }
  return changed;
}
/* sichtbare Reihenfolge mit Start-/End-Hotel (@hs/@he): bleiben sie vorn und hinten, gilt die Vorlage;
   sonst werden beide zu normalen Hotel-Stopps im Plan (freier Tag) */
function applyOrderH(vis){
  var D = dayByKey(cur), H = D && D.hotel, HS = hStartOf(D), plain = vis.filter(function(x){ return x.charAt(0)!=="@"; }), s0 = vis.indexOf("@hs"), e0 = vis.indexOf("@he");
  if(!H || !HS || hFree(cur) || ((s0 < 1) && (e0 < 0 || e0===vis.length-1))) return applyVisibleOrder(plain) && (hFreeTidy(cur), true);
  var t = T(), a = ord(cur), set = {}; plain.forEach(function(id){ set[id] = 1; });
  var q = plain.slice(), out = a.map(function(id){ return set[id] ? q.shift() : id; });
  var mk = function(s){ var X = s ? HS : H, nid = uid("v"); t.places[nid] = {id:nid, of:X.id, k:"hotel", n:X.n, c:"hotel", la:X.la, lo:X.lo, addr:X.addr || ""}; return nid; };
  var res = {};
  vis.forEach(function(x, i){ if(x!=="@hs" && x!=="@he") return; var nid = res[x] = mk(x==="@hs");
    if(i===0) out.unshift(nid); else if(i===vis.length-1) out.push(nid); else { var pv = vis[i-1]; out.splice(out.indexOf(res[pv] || pv)+1, 0, nid); } });
  if(s0 < 0) out.unshift(mk(true));   // Start-Zeile war nicht zu sehen (heute ab Standort): Start bleibt vorn
  if(e0 < 0) out.push(mk());
  t.order[cur] = out; t.hfree = t.hfree || {}; t.hfree[cur] = 1; save(); return true;
}
/* freier Tag: Hotel wieder vorn und hinten (beide offen) → zurück zur Vorlage */
function hFreeTidy(k){
  if(!hFree(k)) return; var t = T(), o = ord(k), a = o[0], b = o[o.length-1];
  if(o.length < 2 || !isHStop(a) || !isHStop(b) || t.done[a] || t.done[b] || o.slice(1, -1).some(isHStop)) return;
  [a, b].forEach(function(x){ ["done","times","notes","photos","privP"].forEach(function(f){ if(t[f]) delete t[f][x]; }); delete t.places[x]; });
  t.order[k] = o.slice(1, -1); delete t.hfree[k]; save();
}
var sorting = false, sheetPending = false;
(function(){
  var d = null;
  function begin(g, y, pidv){
    var li = g.closest("li.st,li.hx"), ol = li && li.parentNode; if(!ol) return false;
    var before = li.getBoundingClientRect().top;
    ol.classList.add("sorting");
    var items = Array.prototype.slice.call(ol.querySelectorAll("li.st,li.hx"));
    var body = $("body");
    sorting = true;
    d = {ids:items.map(function(x){ return x.getAttribute("data-id"); }), ol:ol, li:li, items:items, from:items.indexOf(li), to:items.indexOf(li), y0:y, s0:body.scrollTop, body:body,
         rects:items.map(function(x){ var r = x.getBoundingClientRect(); return {top:r.top, h:r.height}; }), id:pidv};
    // Etappen werden beim Ziehen ausgeblendet: Eintrag bleibt unter dem Finger
    d.y0 = y - (before - li.getBoundingClientRect().top);
    d.cy = y; layout();
    li.classList.add("drag");
    return true;
  }
  /* Verschieben ohne sichtbaren Griff (Ferdinand 07.12.): Ort 1 s gedrückt halten, dann ziehen (vorher 2 s, Ferdinand: zu lang).
     Bewegt sich der Finger vorher (Scrollen, Wischen), startet nichts, bis er wieder gehoben wurde.
     Rückmeldung: Zeile wird beim Halten langsam dunkler und kleiner, beim Anheben kurze Vibration. */
  var LP_MS = 1000, lp = null, lpEat = 0;
  function lpRow(t){
    if(!t.closest || isRO()) return null;
    if(t.closest("input,select,textarea,label,.swl,.swr,.swdel,a[href]")) return null;
    var li = t.closest("#body ol.plan li.st, #body ol.plan li.hx");
    return li && li.querySelector(".grip") && !li.parentNode.classList.contains("sorting") ? li : null;
  }
  function lpStop(){ if(!lp) return; clearTimeout(lp.tm); lp.li.classList.remove("lp"); lp = null; }
  function lpStart(li, x, y, pid){
    lpStop();
    lp = {li:li, x:x, y:y, pid:pid, t0:Date.now(), s:($("body")||{}).scrollTop};
    li.classList.add("lp");
    lp.tm = setTimeout(function(){
      if(!lp || d) return; var L = lp; lpStop();
      if(Math.abs((($("body")||{}).scrollTop||0) - (L.s||0)) > 2) return;
      try { if(navigator.vibrate) navigator.vibrate(15); } catch(x){}
      lpEat = Date.now() + 600;
      begin(L.li.querySelector(".grip"), L.y, L.pid);
    }, LP_MS);
  }
  function lpMove(x, y){ if(lp && (Math.abs(x - lp.x) > 8 || Math.abs(y - lp.y) > 8)) lpStop(); }
  // Antippen nach dem Ziehen öffnet nichts
  document.addEventListener("click", function(e){ if(Date.now() < lpEat){ e.stopPropagation(); e.preventDefault(); } }, true);
  document.addEventListener("contextmenu", function(e){ if(lp || d) e.preventDefault(); });
  document.addEventListener("pointerdown", function(e){
    if(e.pointerType==="touch") return;
    var g = e.target.closest(".grip");
    if(g && e.button===0 && !g.closest(".ch-pollc")){ e.preventDefault(); if(begin(g, e.clientY, e.pointerId)){ try{ g.setPointerCapture(e.pointerId); }catch(_){} } return; }
    var li = e.button===0 && lpRow(e.target); if(li) lpStart(li, e.clientX, e.clientY, e.pointerId);
  });
  document.addEventListener("pointermove", function(e){ if(lp && e.pointerId===lp.pid) lpMove(e.clientX, e.clientY); });
  document.addEventListener("pointerup", function(){ if(lp && lp.pid!=="t"){ if(Date.now() - lp.t0 > 500) lpEat = Date.now() + 600; lpStop(); } });
  document.addEventListener("touchstart", function(e){
    var g = e.target.closest && e.target.closest(".grip");
    if(g && e.touches.length===1 && !d && g.closest(".ch-pollc")) return;
    if(e.touches.length!==1 || d){ lpStop(); return; }
    var li = lpRow(e.target); if(li) lpStart(li, e.touches[0].clientX, e.touches[0].clientY, "t");
  }, {passive:true});
  document.addEventListener("touchmove", function(e){ if(lp && lp.pid==="t") lpMove(e.touches[0].clientX, e.touches[0].clientY); }, {passive:true});
  function lpEnd(){ if(lp && lp.pid==="t"){ if(Date.now() - lp.t0 > 500) lpEat = Date.now() + 600; lpStop(); } } // lange gehalten, aber abgebrochen: öffnet nichts
  document.addEventListener("touchend", lpEnd); document.addEventListener("touchcancel", lpEnd);
  document.addEventListener("scroll", function(){ if(lp) lpStop(); }, true);
  document.addEventListener("touchmove", function(e){
    if(!d || d.id!=="t") return;
    e.preventDefault();
    moveTo(e.touches[0].clientY);
  }, {passive:false});
  function tEnd(){ if(d && d.id==="t") end({pointerId:"t"}); }
  document.addEventListener("touchend", tEnd); document.addEventListener("touchcancel", tEnd);
  document.addEventListener("pointermove", function(e){
    if(!d || e.pointerId!==d.id) return;
    moveTo(e.clientY);
  });
  var arf = 0;
  function moveTo(cy){
    if(!d) return;
    d.cy = cy;
    if(!d.timer) d.timer = setInterval(function(){ if(!d) return; var br = d.body.getBoundingClientRect(), edge = 60, lim = Math.min(br.bottom, window.innerHeight);
      if(d.cy < br.top+edge) d.body.scrollTop -= 10; else if(d.cy > lim-edge) d.body.scrollTop += 10; else return; layout(); }, 30);
    if(!arf) arf = requestAnimationFrame(function(){ arf = 0; layout(); });
  }
  function layout(){
    if(!d || d.cy==null) return;
    var e = {clientY:d.cy};
    var dy = e.clientY - d.y0 + (d.body.scrollTop - d.s0);
    d.li.style.transform = "translateY("+dy+"px)";
    var r = d.rects[d.from], mid = r.top + r.h/2 + dy, to = d.from;
    d.rects.forEach(function(q, j){ var c = q.top + q.h/2; if(j > d.from && mid > c) to = j; if(j < d.from && mid < c && to > j) to = j; });
    d.items.forEach(function(x, j){
      if(j===d.from) return;
      var shift = (d.from < to && j > d.from && j <= to) ? -r.h : (to < d.from && j >= to && j < d.from) ? r.h : 0;
      x.style.transform = shift ? "translateY("+shift+"px)" : "";
    });
    d.to = to;
  }
  function end(e){
    if(!d || (e && e.pointerId!==d.id)) return;
    if(d.timer) clearInterval(d.timer);
    var from = d.from, to = d.to, ids = d.ids.slice();
    d.items.forEach(function(x){ x.style.transform = ""; });
    d.ol.classList.remove("sorting"); d.li.classList.remove("drag");
    d = null; sorting = false;
    var moved = false;
    if(from!==to){ ids.splice(to, 0, ids.splice(from,1)[0]); undoSnap = snapshot(); moved = applyOrderH(ids); }
    if(moved || sheetPending){ sheetPending = false; legSel = -1; renderSheet(); scheduleOverlay(); }
    if(moved) toast("Reihenfolge geändert", true);
  }
  document.addEventListener("pointerup", end);
  document.addEventListener("pointercancel", end);
  // Tastatur: Pfeiltasten auf dem Griff
  document.addEventListener("keydown", function(e){
    var g = e.target.closest && e.target.closest(".grip"); if(!g || (e.key!=="ArrowUp" && e.key!=="ArrowDown") || g.closest(".ch-pollc")) return;
    e.preventDefault();
    var id = g.closest("li.st,li.hx").getAttribute("data-id"), a = Array.prototype.map.call(document.querySelectorAll("ol.plan li.st,ol.plan li.hx"), function(x){ return x.getAttribute("data-id"); }), i = a.indexOf(id), j = e.key==="ArrowUp" ? i-1 : i+1;
    if(j<0 || j>=a.length) return;
    a.splice(j, 0, a.splice(i,1)[0]); undoSnap = snapshot(); applyOrderH(a); renderSheet(); scheduleOverlay();
    var ng = document.querySelector("ol.plan li[data-id=\""+id+"\"] .grip"); if(ng) ng.focus();
  });
})();

