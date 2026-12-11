/* ---------- Reiseseite für nachgetragene Reisen (Paket B9 mit B8 Vollständigkeit, B5 Bewerten, B4b Orte nachtragen) ----------
   Ferdinand 10.12.2026 23:42: Entwurf A „Checkliste“ (reise-nachtragen/b9/A-checkliste.png), Orte-Liste je Stadt gruppiert wie B.
   Gilt für eigene nachgetragene Reisen (t.nach, nicht Beobachter, canManage); andere sehen die gewohnte Reiseseite.
   - Kopf wie bisher (Titelbild, Name, „ca. Sommer 2015 · Lissabon, Porto“), darunter Kapsel „Nachgetragen“ und rechts die Sichtbarkeit (rnfreiopen).
   - Insel „Ergänzen · x von n vollständig“: je Lücke eine Zeile mit Sprung, darunter Erledigtes als ruhige Haken-Zeile (RNP_CRIT).
   - Tavi „Lücken füllen“ (Kommt bald).
   - „Orte“ je Stadt (Stadt + Zeit + Fotos), Bewertung als Kapsel rechts oder „Bewerten“; „+ Ort nachtragen“.
   - Bewerten (B5): Bereich von unten (#rnPop, Schritt "rate"): Skala als Kapseln, Tipp-Feld, „Sichern und weiter“, „Überspringen“.
   - Orte nachtragen (B4b): Bereich von unten (Schritt "pl"): Suche, Links einfügen (Google/Apple), Datei (Google Takeout, KML, GPX, CSV) → Vorschau mit Haken. */
var RNP_CRIT = ["staedte", "orte", "fotos"];   // Ferdinand 10.12. 23:57: nur Kern zählt; Zeit und Bewertungen bleiben freiwillig (eigene Insel „Freiwillig“)
function rnpOk(id){ var t = S.trips[id]; return !!(t && t.nach && !isViewerOf(id) && canManage(id)); }
// Orte der Reise ohne Unterkünfte, Unterorte und Sammel-Fotospots
function rnpPlaces(t){ return Object.keys(t.places||{}).map(function(k){ return t.places[k]; }).filter(function(p){ return p && p.k!=="hotel" && !(p.of && t.places[p.of]) && !(p.k==="photo" && p.rnc); }); }
function rnpCityOf(t, p){ if(p.rnc) return p.rnc==="*" ? "" : p.rnc; if(!hasLoc(p)) return "";
  var best = "", bd = Infinity; (t.orte||[]).forEach(function(o){ if(!hasLoc(o)) return; var r = o.ty==="Land" ? 900000 : /Region|Insel/.test(o.ty||"") ? 250000 : 60000, d = dist(o, p); if(d < r && d < bd){ bd = d; best = o.id; } }); return best; }
function rnpTimeOk(t){ var z = t.pz || {}; if(z.a || (z.m && z.m.length)) return true;
  var os = t.orte||[]; return os.length > 0 && os.every(function(o){ return o.pz && (o.pz.a || (o.pz.m && o.pz.m.length)); }); }
function rnpPhotoN(t){ var n = 0; Object.keys(t.photos||{}).forEach(function(k){ n += (t.photos[k]||[]).length; }); return n; }
// Stand der Vollständigkeit: [{k, ok, …}]
function rnpState(id){
  var all = rnpAll(id); return RNP_CRIT.map(function(k){ return all[k]; }).filter(Boolean); }
function rnpAll(id){ var t = S.trips[id], ps = rnpPlaces(t), nr = ps.filter(function(p){ return rateOfT(t, id, p.id); }).length, nph = rnpPhotoN(t), no = (t.orte||[]).length;
  return {zeit:{k:"zeit", ok:rnpTimeOk(t)}, staedte:{k:"staedte", ok:no > 0, n:no}, orte:{k:"orte", ok:ps.length > 0, n:ps.length}, fotos:{k:"fotos", ok:nph > 0, n:nph}, bew:{k:"bew", ok:ps.length > 0 && nr===ps.length, n:nr, of:ps.length}}; }
function rnpHTML(id, row){ var t = S.trips[id], st = rnpState(id), ok = st.filter(function(x){ return x.ok; }), miss = st.filter(function(x){ return !x.ok; }), fr = t.frei || "p";
  var h = "<div class=\"rsp-meta rnp-meta\"><span class=\"rnp-tag\">"+ic("clock")+"<span>Nachgetragen</span></span>"+
    "<span class=\"rnp-sp\"></span><button type=\"button\" class=\"rnp-map\" data-act=\"rspmap\" data-trip=\""+esc(id)+"\" aria-label=\"Auf der Karte\" title=\"Auf der Karte\">"+ic("map")+"</button><button type=\"button\" class=\"rnp-vis\" data-act=\"rnfreiopen\" data-trip=\""+esc(id)+"\" aria-label=\"Wer sieht die Reise\">"+ic(fr==="a" ? "globe" : fr==="f" ? "friends" : "lock")+"<span>"+(fr==="a" ? "Alle" : fr==="f" ? "Freunde" : "Privat")+"</span>"+ic("chev", "rnp-dn")+"</button></div>";
  // Ergänzen (B8)
  h += "<div class=\"rsp-hd rnp-hd\"><span>"+(miss.length ? "Ergänzen" : "Vollständig")+"</span><small>"+ok.length+" von "+st.length+" vollständig</small></div><div class=\"rsp-isl rnp-erg\">";
  miss.forEach(function(x){
    if(x.k==="bew") h += row("rnrate", ic("star"), "Orte bewerten", x.n+" von "+x.of+" bewertet", "");
    else if(x.k==="fotos") h += row("rnphopen", ic("camera"), "Fotos zuordnen", "nach Aufnahmezeit", "");
    else if(x.k==="zeit") h += row("rnpedit", ic("cal"), "Genaue Zeit", rnLbl(t.pz) ? "Bisher: ca. "+esc(rnLbl(t.pz)) : "Monat oder Zeitraum", "", " data-v=\"zeit\"");
    else if(x.k==="staedte") h += row("rnpedit", RNPIN, "Städte ergänzen", "Wo du warst – auch Regionen, Länder", "", " data-v=\"staedte\"");
    else if(x.k==="orte") h += row("rnplopen", ic("pin"), "Orte nachtragen", "Suchen, Links oder Google-Liste", ""); });
  // Erledigtes als ruhige Haken-Zeile; jeder Haken führt trotzdem zum Ändern/Ergänzen
  var chk = function(act, l, v){ return "<button type=\"button\" data-act=\""+act+"\" data-trip=\""+esc(id)+"\""+(v ? " data-v=\""+v+"\"" : "")+">"+ic("ok")+l+"</button>"; }, L = [];
  ok.forEach(function(x){ if(x.k==="staedte") L.push(chk("rnpedit", "<b>"+x.n+"</b> "+(x.n===1 ? "Stadt" : "Städte"), "staedte")); else if(x.k==="orte") L.push(chk("rnplopen", "<b>"+x.n+"</b> "+(x.n===1 ? "Ort" : "Orte"))); else if(x.k==="fotos") L.push(chk("rnphopen", "<b>"+x.n+"</b> "+(x.n===1 ? "Foto" : "Fotos")));
    else if(x.k==="zeit") L.push(chk("rnpedit", esc(rnLbl(t.pz) || "Zeit"), "zeit")); else if(x.k==="bew") L.push(chk("rnrate", "bewertet", "")); });
  if(L.length) h += "<div class=\"rnp-ok\">"+L.join("")+"</div>";
  h += "</div>";
  // Freiwillig (zählt nicht zur Vollständigkeit): genaue Zeit, Orte bewerten
  var al = rnpAll(id), fw = "";
  if(RNP_CRIT.indexOf("zeit") < 0 && !al.zeit.ok) fw += row("rnpedit", ic("cal"), "Genaue Zeit", rnLbl(t.pz) ? "Bisher: ca. "+esc(rnLbl(t.pz)) : "Monat oder Zeitraum", "", " data-v=\"zeit\"");
  if(RNP_CRIT.indexOf("bew") < 0 && al.bew.of && !al.bew.ok) fw += row("rnrate", ic("star"), "Orte bewerten", al.bew.n+" von "+al.bew.of+" bewertet", "");
  // B7 Mitreisende (Ferdinand 11.12. 00:12): Einladung „Warst du dabei?“ über den gewohnten Einladen-Weg als Mitreisende/r
  var ms = typeof rspMates==="function" ? rspMates(id) : [], mm = META[gidFor(id)] || META[id] || {}, ni = (mm.invites||[]).length;
  fw += row("rspgo", ic("friends"), "Mitreisende", ms.length ? "Du, "+ms.slice(0, 2).map(function(u){ return esc(rsName(gidFor(id), u)); }).join(", ")+(ms.length > 2 ? " +"+(ms.length-2) : "")+(ni ? " · "+ni+" gefragt" : "") : ni ? ni+(ni===1 ? " Person gefragt" : " Personen gefragt") : "Wer war dabei? Sie bekommen die Frage „Warst du dabei?“", "", " data-v=\"seti\"");
  if(fw) h += "<div class=\"rsp-hd rnp-hd\"><span>Freiwillig</span></div><div class=\"rsp-isl rnp-fw\">"+fw+"</div>";
  h += "<button type=\"button\" class=\"rsp-isl rnp-tavi\" data-act=\"rntavigap\">"+"<span class=\"rn-tv\">"+TAVI_IMG+"</span><b>Lücken füllen mit Tavi</b><em class=\"rn-soon\">Kommt bald</em></button>";
  // Orte je Stadt
  var ps = rnpPlaces(t), gs = (t.orte||[]).map(function(o){ return {o:o, l:[]}; }), rest = [];
  ps.forEach(function(p){ var c = rnpCityOf(t, p), g = gs.filter(function(x){ return x.o.id===c; })[0]; (g ? g.l : rest).push(p); });
  var phOf = function(cid){ var n = 0; Object.keys(t.places||{}).forEach(function(k){ var q = t.places[k]; if(q && rnpCityOf(t, q)===cid) n += ((t.photos||{})[k]||[]).length; }); return n; };
  h += "<div class=\"rsp-hd rnp-hd\"><span>Orte</span><button type=\"button\" class=\"rnp-add\" data-act=\"rnplopen\" data-trip=\""+esc(id)+"\">"+ic("plus")+"<span>Ort nachtragen</span></button></div>";
  var prow = function(p){ var v = rateOfT(t, id, p.id), d = v && rateDef(v), ph = ((t.photos||{})[p.id]||[]).slice(-1)[0];
    return "<button type=\"button\" class=\"rsp-row rnp-pl\" data-act=\"rnrate\" data-trip=\""+esc(id)+"\" data-v=\""+esc(p.id)+"\">"+(ph ? "<span class=\"rnp-th\"><img data-ph=\""+ph+"\" alt=\"\"></span>" : "<span class=\"rsp-ri\">"+icon(p.c)+"</span>")+
      "<span class=\"rsp-rt\"><b>"+esc(p.n||"Ort")+"</b><small>"+esc([CATNAME[p.c] || "", t.notes && t.notes[p.id] ? "„"+String(t.notes[p.id]).split("\n")[0].slice(0, 40)+"“" : ""].filter(Boolean).join(" · "))+"</small></span>"+
      (d ? "<span class=\"rnp-rt\">"+esc(d[1])+"</span>" : "<span class=\"rnp-rt rnp-rt0\">"+ic("star")+"Bewerten</span>")+"</button>"; };
  var any = false;
  gs.forEach(function(g){ var n = phOf(g.o.id); if(!g.l.length && !n) return; any = true; var z = g.o.pz && rnHas(g.o.pz) ? rnLbl(Object.assign({}, g.o.pz, {y:g.o.pz.y || (t.pz && t.pz.y)})) : "";
    h += "<div class=\"rnp-city\"><b>"+esc(g.o.n)+"</b>"+(z ? "<small>"+esc(z)+"</small>" : "")+"<em>"+(n ? n+(n===1 ? " Foto" : " Fotos") : "")+"</em></div>"+
      (g.l.length ? "<div class=\"rsp-isl\">"+g.l.map(prow).join("")+"</div>" : ""); });
  if(rest.length){ any = true; h += (gs.length ? "<div class=\"rnp-city\"><b>Weitere Orte</b></div>" : "")+"<div class=\"rsp-isl\">"+rest.map(prow).join("")+"</div>"; }
  if(!any) h += "<p class=\"rnp-empty\">Noch keine Orte. Trag ein, was du besucht hast – bewerten kannst du danach.</p>";
  return h; }

/* ---------- Reise bearbeiten (Name, Städte, Zeit) im Bereich „Reise nachtragen“ ---------- */
function rnpEdit(id, v){ var t = S.trips[id]; if(!t) return; rnOpen({});
  RN.editId = id; RN.name = t.name || ""; RN.orte = (t.orte||[]).map(function(o){ var x = {id:o.id, n:o.n, ty:o.ty, cc:o.cc, land:o.land}; if(hasLoc(o)){ x.la = o.la; x.lo = o.lo; } if(o.pz) x.pz = JSON.parse(JSON.stringify(o.pz)); return x; });
  var z = JSON.parse(JSON.stringify(t.pz || {})); RN.pz = z; RN.man = !!(z.s || (z.m||[]).length || z.a);
  if(v==="zeit"){ rnTimeOpen(-1); return; } rnRender(); }
function rnpEditSave(){ var R = RN, t = S.trips[R.editId], name = (R.name||"").trim(); if(!t) return;
  if(!name){ toast("Bitte gib der Reise einen Namen.", false); return; }
  t.name = name.slice(0, 60); t.orte = rnMkOrte(R.orte, R.pz && R.pz.y);
  var pz = rnTripPz(); if(pz && rnHas(pz)){ t.pz = Object.assign({}, pz); delete t.pz.auto; } else delete t.pz;
  var A = t.pz && parseD(t.pz.a), B = t.pz && parseD(t.pz.b); if(A && B && (B - A)/864e5 <= 59){ t.start = t.pz.a; t.end = t.pz.b; } else { t.start = ""; t.end = ""; }
  save(); rnGeo(t.id); var id = t.id; rnClose(); toast("Reise gesichert", false); if(profOpen) renderProfile(); if(RSP && RSP.id===id) rspRender(); }

/* ---------- B5 Orte schnell bewerten ---------- */
function rnpRateOpen(id, pid){ var t = S.trips[id]; if(!t) return; var ps = rnpPlaces(t);
  var q = pid ? [pid] : ps.filter(function(p){ return !rateOfT(t, id, p.id); }).map(function(p){ return p.id; }); if(!q.length) q = ps.map(function(p){ return p.id; }); if(!q.length){ toast("Noch keine Orte zum Bewerten", false); return; }
  rnOpen({}); RN.rateId = id; RN.rq = q; RN.ri = 0; rnpRateLoad(); RN.step = "rate"; rnRender(true); }
function rnpRateLoad(){ var t = S.trips[RN.rateId], pid = RN.rq[RN.ri]; RN.rv = rateOfT(t, RN.rateId, pid) || 0; RN.rt = (t.notes||{})[pid] || ""; }
function rnpRateHTML(){ var id = RN.rateId, t = S.trips[id], pid = RN.rq[RN.ri], p = t && t.places[pid]; if(!p) return shHead("<span class=\"sh-sp\"></span>", "Bewerten", "", shBtn("rnclose"));
  var o = (t.orte||[]).filter(function(x){ return x.id===rnpCityOf(t, p); })[0], z = o && o.pz && rnHas(o.pz) ? rnLbl(Object.assign({}, o.pz, {y:o.pz.y || (t.pz && t.pz.y)})) : rnLbl(t.pz), many = RN.rq.length > 1;
  var h = shHead("<span class=\"sh-sp\"></span>", esc(p.n||"Ort"), esc([CATNAME[p.c] || "", o ? o.n : "", z].filter(Boolean).join(" · ")), shBtn("rnclose"));
  h += "<div class=\"rn-b\">"+rnLb("Wie war es?", "optional")+"<div class=\"rnp-sc\" role=\"radiogroup\" aria-label=\"Bewertung\">"+RATES.map(function(r){ var on = RN.rv===r[0];
      return "<button type=\"button\" role=\"radio\" class=\"rnp-sb"+(on ? " on" : "")+"\" aria-checked=\""+on+"\" data-act=\"rnratev\" data-v=\""+r[0]+"\">"+esc(r[1])+"</button>"; }).join("")+"</div>";
  h += rnLb("Dein Tipp", "optional")+"<label class=\"rn-f rnp-tip\">"+ic("edit")+"<textarea id=\"rnTip\" rows=\"2\" maxlength=\"400\" placeholder=\"Was sollte man wissen?\" aria-label=\"Dein Tipp\">"+esc(RN.rt)+"</textarea></label>";
  if(many) h += "<div class=\"rnp-dots\" aria-hidden=\"true\">"+RN.rq.map(function(x, i){ return "<i"+(i===RN.ri ? " class=\"on\"" : "")+"></i>"; }).join("")+"</div>";
  h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnrateok\">"+(many && RN.ri < RN.rq.length-1 ? "Sichern und weiter" : "Sichern")+"</button>"+
    (many ? "<button type=\"button\" class=\"rn-alt\" data-act=\"rnrateskip\"><span>Überspringen</span></button>" : "")+"</div>";
  return h; }
function rnpRateSave(){ var id = RN.rateId, t = S.trips[id], pid = RN.rq[RN.ri]; if(!t || !t.places[pid]) return;
  var tx = ($("rnTip") ? $("rnTip").value : RN.rt).trim();
  if(RN.rv && RN.rv!==rateOfT(t, id, pid)) rateSet(t, pid, "rateU", RN.rv);
  t.notes = t.notes || {}; if(tx) t.notes[pid] = tx.slice(0, 400); else delete t.notes[pid];
  save(); }
function rnpRateNext(skip){ if(!skip) rnpRateSave(); if(RN.ri < RN.rq.length-1){ RN.ri++; rnpRateLoad(); rnRender(); var c = document.querySelector("#rnPop .ag-card"); if(c) c.scrollTop = 0; return; }
  var id = RN.rateId; rnClose(); if(!skip) toast("Gesichert", false); if(RSP && RSP.id===id) rspRender(); }

/* ---------- B4b Orte nachtragen: Suche, Links, Datei → Vorschau ---------- */
function rnpPlOpen(id){ var t = S.trips[id]; if(!t) return; rnOpen({}); RN.plId = id; RN.pq = ""; RN.pres = []; RN.pl = null; RN.ptx = ""; RN.step = "pl"; rnRender(true); }
function rnpBias(t){ var c = (t.orte||[]).filter(hasLoc)[0]; return c ? "&lat="+(+c.la).toFixed(3)+"&lon="+(+c.lo).toFixed(3) : ""; }
function rnpCat(pr){ var v = pr.osm_value || ""; return /restaurant|fast_food|biergarten/.test(v) ? "essen" : /cafe|ice_cream/.test(v) ? "cafe" : /bar|pub/.test(v) ? "bar" : (CATNAME[POICLASS[v]] ? POICLASS[v] : "sight"); }
function rnpHit(f){ var pr = f.properties || {}, c = f.geometry && f.geometry.coordinates; if(!c) return null;
  return {n:pr.name || "", c:rnpCat(pr), la:+(+c[1]).toFixed(6), lo:+(+c[0]).toFixed(6), addr:[[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city].filter(Boolean).join(", "), sub:[pr.city || pr.county, pr.country].filter(Boolean).join(", ")}; }
function rnpSearch(){ clearTimeout(rnpSearch.t); var q = RN && RN.pq.trim(), box = $("rnpRes"); if(!q || q.length < 2){ if(RN) RN.pres = []; if(box) box.innerHTML = rnpResHTML(); return; }
  RN.pbusy = true; if(box && !RN.pres.length) box.innerHTML = rnpResHTML();
  rnpSearch.t = setTimeout(function(){ var t = S.trips[RN && RN.plId]; if(!t) return;
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit=6&lang=de"+rnpBias(t)).then(function(r){ return r.json(); }).then(function(j){ if(!RN || RN.pq.trim()!==q) return;
      RN.pres = ((j && j.features) || []).map(rnpHit).filter(function(x){ return x && x.n; }); RN.pbusy = false; var b = $("rnpRes"); if(b) b.innerHTML = rnpResHTML(); })
    .catch(function(){ if(!RN) return; RN.pbusy = false; var b = $("rnpRes"); if(b) b.innerHTML = "<p class=\"rn-hint\">Suche gerade nicht möglich (offline?)</p>"; }); }, 280); }
function rnpResHTML(){ if(!RN || !RN.pq.trim()) return ""; if(!RN.pres.length) return "<p class=\"rn-hint\">"+(RN.pbusy ? "Suche …" : "Nichts gefunden")+"</p>";
  return "<div class=\"rn-isl\">"+RN.pres.map(function(r, i){ return "<button type=\"button\" class=\"rn-row rn-hit\" data-act=\"rnpladd\" data-i=\""+i+"\"><span class=\"rn-ri\">"+icon(r.c)+"</span><span class=\"rn-rt\"><b>"+esc(r.n)+"</b><small>"+esc(r.sub)+"</small></span><em class=\"rn-chev\">"+ic("plus")+"</em></button>"; }).join("")+"</div>"; }
function rnpPlHTML(){ var t = S.trips[RN.plId];
  if(RN.step==="plprev") return rnpPrevHTML();
  var h = shHead(shBtn("rnclose"), "Orte nachtragen", esc(t ? t.name : ""), "<span class=\"sh-sp\"></span>");
  h += "<div class=\"rn-b\">"+rnLb("Suchen", "Café, Museum, Strand …")+"<label class=\"rn-f\">"+ic("compass")+"<input id=\"rnpQ\" type=\"search\" value=\""+esc(RN.pq)+"\" placeholder=\"Ort suchen\" autocomplete=\"off\" spellcheck=\"false\" enterkeyhint=\"search\" aria-label=\"Ort suchen\"></label><div id=\"rnpRes\">"+rnpResHTML()+"</div>";
  h += rnLb("Links oder Namen", "eine Zeile je Ort")+"<textarea id=\"rnpTx\" class=\"rnp-tx\" rows=\"3\" maxlength=\"20000\" placeholder=\"Link aus Google Maps oder Apple Karten&#10;oder einfach der Name\" aria-label=\"Links oder Namen, eine Zeile je Ort\">"+esc(RN.ptx)+"</textarea>"+
    "<button type=\"button\" class=\"rn-pill\" data-act=\"rnpltx\""+(RN.ptx.trim() ? "" : " disabled")+">"+ic("ok")+"<span>Erkennen</span></button>";
  h += rnLb("Liste aus einer Datei")+"<div class=\"rn-isl\"><button type=\"button\" class=\"rn-row\" data-act=\"rnplfile\"><span class=\"rn-ri\">"+ic("imp")+"</span><span class=\"rn-rt\"><b>Datei wählen</b><small>Google Takeout (Listen, markierte Orte), KML, GPX, CSV</small></span><em class=\"rn-chev\">"+ic("chev")+"</em></button></div>"+
    "<p class=\"rn-note\">Apple Karten bietet keinen Export. Einzelne Orte: in Apple Karten „Teilen“ › „Kopieren“ und oben einfügen.</p></div>";
  return h; }
function rnpAddPlace(t, r, src){ var pid = uid("w"), p = {id:pid, n:String(r.n||"Ort").slice(0, 80), c:r.c || "sight", addr:r.addr || "", list:(t.lists && t.lists[0] || {}).id || null};
  if(hasLoc(r)){ p.la = r.la; p.lo = r.lo; } if(r.src) p.src = r.src; if(src) p.imp = src; t.places[pid] = p; t.done = t.done || {}; t.done[pid] = true;
  if(r.note){ t.notes = t.notes || {}; t.notes[pid] = r.note; } return pid; }
function rnpDup(t, r){ return rnpPlaces(t).some(function(p){ return norm(p.n||"")===norm(r.n||"") && (!hasLoc(p) || !hasLoc(r) || dist(p, r) < 300); }); }
function rnpAddHit(i){ var r = RN.pres[i], t = S.trips[RN.plId]; if(!r || !t) return; if(rnpDup(t, r)){ toast("„"+r.n+"“ ist schon in der Reise", false); return; }
  rnpAddPlace(t, r, ""); save(); RN.pq = ""; RN.pres = []; toast("„"+r.n+"“ nachgetragen", false); rnRender(); if(RSP && RSP.id===RN.plId) rspRender();
  var q = $("rnpQ"); if(q) try { q.focus({preventScroll:true}); } catch(e){} }
// Zeilen (Links/Namen) und Dateien → Vorschau; Orte ohne Lage per Suche nahe der Städte der Reise
function rnpPrevStart(items, src){ var t = S.trips[RN.plId]; if(!items.length){ toast("Keine Orte erkannt", false); return; }
  items.forEach(function(it){ if(it.st==="ok" && rnpDup(t, it)){ it.dup = 1; it.on = false; } });
  RN.pl = {src:src || "", items:items.slice(0, 300)}; RN.step = "plprev"; rnRender(); rnpFind(); }
function rnpFind(){ var P = RN && RN.pl; if(!P) return; var it = P.items.filter(function(x){ return x.st==="find"; })[0]; if(!it){ rnRender(); return; }
  var t = S.trips[RN.plId]; it.st = "busy";
  fetch("https://photon.komoot.io/api/?q="+encodeURIComponent([it.n, it.addr].filter(Boolean).join(", "))+"&limit=3&lang=de"+rnpBias(t)).then(function(r){ return r.json(); }).then(function(j){ if(!RN || RN.pl!==P) return;
    var h = ((j && j.features) || []).map(rnpHit).filter(Boolean)[0];
    if(h){ it.la = h.la; it.lo = h.lo; it.sub = h.sub; if(!it.addr) it.addr = h.addr; if(it.c==="sight") it.c = h.c; it.st = "ok"; if(rnpDup(t, it)){ it.dup = 1; it.on = false; } } else { it.st = "miss"; it.on = false; }
    rnRender(); setTimeout(rnpFind, 120); })
  .catch(function(){ if(!RN || RN.pl!==P) return; P.items.forEach(function(x){ if(x.st==="find" || x.st==="busy"){ x.st = "miss"; x.on = false; } }); P.off = 1; rnRender(); }); }
function rnpTxItems(txt){ return String(txt||"").split(/\n+/).map(function(l){ return l.trim(); }).filter(Boolean).slice(0, 300).map(function(l){ var r = zLinkParse(l);
  return ziItem({n:r.n, url:r.src, la:r.la, lo:r.lo}); }).filter(Boolean); }
function rnpPrevHTML(){ var P = RN.pl, its = P.items, nOn = its.filter(function(x){ return x.on && x.st==="ok"; }).length, nF = its.filter(function(x){ return x.st==="find" || x.st==="busy"; }).length;
  var h = shHead(shBtn("rnplback", true), its.length+(its.length===1 ? " Ort erkannt" : " Orte erkannt"), esc(P.src || "Antippen zum An- oder Abwählen"), shBtn("rnclose"));
  h += "<div class=\"rn-b\">"+(nF ? "<p class=\"rn-hint\">Lage wird gesucht … noch "+nF+"</p>" : "")+"<div class=\"rn-isl rn-prev\">"+its.map(function(it, i){ var dis = it.st!=="ok" || it.dup;
    var sub = it.dup ? "schon in der Reise" : it.st==="miss" ? "nicht gefunden"+(P.off ? " (offline?)" : "") : it.st==="ok" ? (it.sub || it.addr || CATNAME[it.c] || "") : "Lage wird gesucht …";
    return "<button type=\"button\" class=\"rn-row\" data-act=\"rnpltog\" data-i=\""+i+"\" aria-pressed=\""+!!it.on+"\""+(dis ? " disabled" : "")+"><span class=\"rn-ri\">"+icon(it.c)+"</span><span class=\"rn-rt\"><b>"+esc(it.n)+"</b><small>"+esc(sub)+"</small></span><span class=\"ak-ck"+(it.on ? " on" : "")+"\" aria-hidden=\"true\">"+(it.on ? ic("ok") : "")+"</span></button>"; }).join("")+"</div>";
  h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnplsave\""+(nOn ? "" : " disabled")+">"+(nOn===1 ? "1 Ort nachtragen" : nOn ? nOn+" Orte nachtragen" : "Nichts ausgewählt")+"</button></div>";
  return h; }
function rnpPlSave(){ var P = RN.pl, t = S.trips[RN.plId]; if(!P || !t) return; var n = 0;
  P.items.forEach(function(it){ if(it.on && it.st==="ok" && !it.dup){ rnpAddPlace(t, it, P.src); n++; } }); if(!n) return;
  var id = RN.plId; save(); rnClose(); toast(n===1 ? "1 Ort nachgetragen" : n+" Orte nachgetragen", false); if(RSP && RSP.id===id) rspRender(); if(profOpen) renderProfile(); }
function rnpFileIn(){ var i = $("rnpFile"); if(!i){ i = document.createElement("input"); i.type = "file"; i.id = "rnpFile"; i.hidden = true; i.accept = ".csv,.json,.geojson,.kml,.gpx,.txt,text/csv,application/json,application/geo+json,application/vnd.google-earth.kml+xml,application/gpx+xml";
    i.addEventListener("change", function(){ var f = i.files && i.files[0]; try { i.value = ""; } catch(e){} if(!f || !RN || !RN.plId) return;
      f.text().then(function(txt){ var r = ziParse(f.name, txt); if(r.err){ toast(r.err, false); return; } r.items.forEach(function(it){ it.dup = 0; it.on = it.st==="ok" || it.st==="find"; }); rnpPrevStart(r.items, r.src); }); });
    document.body.appendChild(i); } return i; }

function rnpAct(a, el){ var id = el && el.getAttribute("data-trip"), v = el ? el.getAttribute("data-v") : "", i = el ? +el.getAttribute("data-i") : -1;
  switch(a){
    case "rnpedit": rnpEdit(id, v); return true;
    case "rnrate": rnpRateOpen(id || (RN && RN.rateId), v || ""); return true;
    case "rnratev": if(!RN) return true; var tx = $("rnTip"); if(tx) RN.rt = tx.value; RN.rv = RN.rv===+v ? 0 : +v; rnRender(); return true;
    case "rnrateok": if(RN) rnpRateNext(false); return true;
    case "rnrateskip": if(RN) rnpRateNext(true); return true;
    case "rnplopen": rnpPlOpen(id); return true;
    case "rnpladd": rnpAddHit(i); return true;
    case "rnpltx": if(!RN) return true; var tx2 = $("rnpTx"); if(tx2) RN.ptx = tx2.value; rnpPrevStart(rnpTxItems(RN.ptx), ""); return true;
    case "rnplfile": rnpFileIn().click(); return true;
    case "rnpltog": var it = RN && RN.pl && RN.pl.items[i]; if(it && it.st==="ok" && !it.dup){ it.on = !it.on; rnRender(); } return true;
    case "rnplsave": rnpPlSave(); return true;
    case "rnplback": if(RN){ RN.pl = null; RN.step = "pl"; rnRender(); } return true;
    case "rntavigap": toast("Kommt bald: Tavi schaut, was der Reise noch fehlt, und fragt nach – du bestätigst.", false); return true;
  }
  return false; }
