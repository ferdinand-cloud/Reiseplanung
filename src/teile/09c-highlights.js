/* ---------- Eigene Highlights (Ferdinand 07.12.2026): frei erstellbare Kreise wie Instagram-Story-Highlights, z. B. „Food“
   mit selbst gewählten Fotos aus beliebigen eigenen Reisen. Entscheidungen: alle eigenen Fotos wählbar; nur selbst erstellte
   Highlights (keine automatischen aus Reisen), neueste links; Standard-Sichtbarkeit Freunde, bei Creatorn Alle; Antippen = Story.
   Speicher: Besitzer users/{uid}/hls/{id} {n, it:[{t,p,ph}], cov, vis:"me"|"fr"|"all", at, upd}.
   Veröffentlicht (Vorschaubilder, nur was im Original mindestens so sichtbar ist): hls/{uid}/items/{id}_f (lv "f", Freunde)
   und {id}_a (lv "a", alle angemeldeten Nutzer, nur bei vis "all"). Ein Foto wird so nie sichtbarer als im Original. ---------- */
var HL = [], hlUnsub = null, HLED = null, HLST = null, HLF = {}, hlIO = null;
var HLVIS = [["me", "Nur ich", "lock"], ["fr", "Freunde", "friends"], ["all", "Alle", "globe"]];
function hlCol(){ return fbDb.collection("users").doc(acct.user.uid).collection("hls"); }
function hlPubCol(u){ return fbDb.collection("hls").doc(u).collection("items"); }
function hlWatch(){
  if(hlUnsub || !fbDb || !acct.user) return; var k = "rp-hl-"+acct.user.uid;
  try { HL = JSON.parse(lsGet(k)||"[]") || []; } catch(e){ HL = []; }
  hlUnsub = hlCol().onSnapshot(function(qs){
    HL = qs.docs.map(function(d){ var v = d.data()||{}; return {id:d.id, n:String(v.n||""), it:Array.isArray(v.it) ? v.it : [], cov:v.cov||"", vis:v.vis||"fr", at:+v.at||0, upd:+v.upd||+v.at||0}; });
    lsSet(k, JSON.stringify(HL)); hlRefresh();
  }, function(){});
}
function hlStop(){ if(hlUnsub) hlUnsub(); hlUnsub = null; hlFUnwatch(); HL = []; HLED = null; HLF = {}; }
function hlRefresh(){ if(profOpen && typeof renderProfile==="function") renderProfile(); }
function hlGet(id){ return HL.filter(function(h){ return h.id===id; })[0]; }
function hlCreator(){ return !!(PROF && PROF.creator===true); }
// Sichtbarkeit eines Fotos im Original: 0 privat (nur ich) · 1 Freunde · 2 Alle – dieselben Bedingungen wie bei den Empfehlungen (recCollect)
function hlLv(tid, pid, ph){
  if(tid==="st"){ var so = stOwnGet(pid); return !so || so.lv==="g" ? 0 : so.lv==="a" ? 2 : 1; }
  var t = S.trips[tid]; if(!t || !t.places) return 0; var p = t.places[pid]; if(!p) return 0; var root = p.of || pid, q = t.places[root] || p;
  if((t.privPh||{})[ph] || !(t.pubItem||{})["ph:"+ph]) return 0;
  if((t.privP||{})[root] || (t.privP||{})[pid] || !(t.pubP||{})[root] || q.k==="hotel") return 0;
  if(!pubMine(tid, t.pubP[root], acct.user && acct.user.uid)) return 0;
  var vs = [root].concat(Object.keys(t.places).filter(function(k){ return t.places[k] && t.places[k].of===root; }));
  if(!vs.some(function(k){ return (t.done||{})[k]; })) return 0;
  return (t.pubA||{})[root] ? 2 : 1;
}
function hlKey(x){ return x.t+"|"+x.p+"|"+x.ph; }
function hlUnkey(k){ var a = String(k).split("|"); return {t:a[0], p:a[1], ph:a.slice(2).join("|")}; }
function hlOk(x){ if(x.t==="st") return !!stOwnGet(x.p); var t = S.trips[x.t]; return !!(t && !t.arch && t.photos && (t.photos[x.p]||[]).indexOf(x.ph) > -1); }
function hlPlace(x){ if(x.t==="st"){ var so = stOwnGet(x.p); return (so && so.pl) || {}; } var t = S.trips[x.t], p = t && t.places && t.places[x.p]; if(p && p.of && t.places[p.of]) p = t.places[p.of]; return p || {}; }
function hlMine(){ return liveIds().filter(function(id){ return !isViewerOf(id); }); }
function hlTripTime(t){ var d = (t && (t.start || t.end)) ? new Date((t.start || t.end)+"T12:00").getTime() : 0; return isFinite(d) ? d : 0; }
// Kreis-Reihe im eigenen Profil: „Neu“ + eigene Highlights, die neueste links
function hlOwnRow(){
  if(!acct.user) return "";
  var L = HL.map(function(h){ var it = h.it.filter(hlOk); return {k:"h", id:h.id, n:h.n, cov:it.some(function(x){ return x.ph===h.cov; }) ? h.cov : (it[0]||{}).ph, ts:h.upd||h.at, vis:h.vis}; });
  L.sort(function(a, b){ return b.ts - a.ts; });
  return "<div class=\"pfo-hls hl-row\" role=\"list\" aria-label=\"Highlights\"><button type=\"button\" class=\"pfo-hc hl-new\" data-act=\"hlnew\" role=\"listitem\"><span>"+ic("plus")+"</span><i>Neu</i></button>"+(typeof anOwnCircles==="function" ? anOwnCircles() : "")+
    L.map(function(x){ return "<button type=\"button\" class=\"pfo-hc\" role=\"listitem\" data-act=\"hlopen\" data-v=\""+esc(x.id)+"\"><span>"+(x.cov ? "<img data-cvth=\""+esc(x.cov)+"\" alt=\"\">" : ic("trip"))+"</span><i>"+esc(x.n)+"</i></button>"; }).join("")+"</div>";
}
function hlThumbs(root){ if(!root) return; var imgs = root.querySelectorAll("img[data-cvth]");
  imgs.forEach(function(im){ var u = CVTH[im.getAttribute("data-cvth")]; if(u) im.src = u; });
  var sc = root.querySelector(".ag-card") || null;
  if(!("IntersectionObserver" in window)){ imgs.forEach(function(im){ if(!im.getAttribute("src")) cvQ.push(im); }); cvPump(); return; }
  if(hlIO) hlIO.disconnect();
  hlIO = new IntersectionObserver(function(es){ es.forEach(function(e){ if(e.isIntersecting && !e.target.getAttribute("src")){ cvQ.push(e.target); hlIO.unobserve(e.target); } }); cvPump(); }, {root:sc, rootMargin:"200px 0px"});
  imgs.forEach(function(im){ if(!im.getAttribute("src")) hlIO.observe(im); }); }
/* ---------- Erstellen / Bearbeiten: Bereich von unten, Schritt 1 Fotos wählen, Schritt 2 Titel · Titelbild · Sichtbarkeit ---------- */
function hlEl(){ var el = $("hlPop"); if(!el){ el = document.createElement("div"); el.id = "hlPop"; el.className = "acctpop trippop hlpop"; el.hidden = true; document.body.appendChild(el); } return el; }
function hlNew(){ if(!acct.user){ toast("Bitte anmelden", false); return; } closeMenus(); HLED = {step:1, id:"", sel:[], trip:"", cat:"", top:false, n:"", cov:"", vis:hlCreator() ? "all" : "fr"}; hlRender(); }
function hlEdit(id, from){ var h = hlGet(id); if(!h) return; closeMenus(); HLED = {from:from||null, step:2, id:id, sel:h.it.filter(hlOk).map(hlKey), trip:"", cat:"", top:false, n:h.n, cov:h.cov, vis:h.vis}; hlRender(); }
// Schließen/Fertig führt dorthin zurück, wo man herkam (Ferdinand 07.12.): aus der Story geöffnet → wieder in die Story, an dasselbe Foto
function hlClose(noRet){ var el = $("hlPop"), fr = HLED && HLED.from; HLED = null; if(fr && !noRet){ if(fr.st && hlGet(fr.st)) setTimeout(function(){ hlStOwn(fr.st, fr.i); }, 0); else if((fr.sv || fr.ar) && typeof stBackTo==="function") setTimeout(function(){ stBackTo(fr); }, 0); } if(hlIO){ hlIO.disconnect(); hlIO = null; } if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
// alle eigenen Fotos (neueste Reise zuerst), gefiltert nach Reise, Kategorie, Top-Bewertung
function hlAll(){ var me = acct.user && acct.user.uid, out = [];
  hlMine().sort(function(a, b){ return hlTripTime(S.trips[b]) - hlTripTime(S.trips[a]); }).forEach(function(tid){ var t = S.trips[tid], hlN = {};
    Object.keys(t.journal||{}).forEach(function(dk){ var J = t.journal[dk]; if(J && J.hl) hlN[J.hl] = 1; });
    Object.keys(t.photos||{}).forEach(function(pid){ var p = (t.places||{})[pid]; if(!p) return; var root = p.of && t.places[p.of] ? p.of : pid, q = t.places[root];
      var r = rateOfT(t, tid, root, me || "_");
      (t.photos[pid]||[]).forEach(function(ph){ out.push({t:tid, p:pid, ph:ph, c:q.c||"sight", n:q.n||"Ort", top:r===1 || r===2 || !!hlN[q.n], tn:t.name||"Reise"}); }); }); });
  return out; }
function hlCatChips(A){ var cs = {}; A.forEach(function(x){ cs[x.c] = 1; }); return CATS.map(function(c){ return c[0]; }).filter(function(k){ return cs[k] && k!=="hotel"; }); }
function hlRender(){
  var U = HLED, el = hlEl(); if(!U){ hlClose(); return; }
  var card = el.querySelector(".ag-card"), st0 = card ? card.scrollTop : 0, h = "";
  if(U.step===1){
    var A = hlAll(), cats = hlCatChips(A), trips = [], seen = {};
    A.forEach(function(x){ if(!seen[x.t]){ seen[x.t] = 1; trips.push(x.t); } });
    var F = A.filter(function(x){ return (!U.trip || x.t===U.trip) && (!U.cat || x.c===U.cat) && (!U.top || x.top); });
    h += shHead(shBtn("hlclose"), "Fotos wählen", U.sel.length ? U.sel.length+(U.sel.length===1 ? " Foto" : " Fotos")+" gewählt" : "aus allen deinen Reisen", "<button type=\"button\" class=\"sh-go\" data-act=\"hlnext\""+(U.sel.length ? "" : " disabled")+">Weiter</button>");
    h += "<div class=\"hl-chips\" role=\"group\" aria-label=\"Filter\"><button type=\"button\" class=\"hl-chip"+(U.trip ? " on" : "")+"\" data-act=\"hltrippick\" aria-haspopup=\"menu\">"+ic("trip")+"<span>"+esc(U.trip ? (S.trips[U.trip]||{}).name || "Reise" : "Alle Reisen")+"</span>"+CHEV+"</button>"+
      "<button type=\"button\" class=\"hl-chip"+(U.top ? " on" : "")+"\" data-act=\"hltop\" aria-pressed=\""+U.top+"\">"+icf("star")+"<span>Top</span></button>"+
      cats.map(function(k){ return "<button type=\"button\" class=\"hl-chip"+(U.cat===k ? " on" : "")+"\" data-act=\"hlcat\" data-v=\""+k+"\" aria-pressed=\""+(U.cat===k)+"\"><span>"+esc(CATNAME[k])+"</span></button>"; }).join("")+"</div>";
    if(!A.length) h += "<p class=\"note hl-empty\">"+emIc("camera")+"Noch keine Fotos in deinen Reisen. Füge Orten Fotos hinzu, dann kannst du sie hier zu Highlights sammeln.</p>";
    else if(!F.length) h += "<p class=\"note hl-empty\">Keine Fotos für diesen Filter.</p>";
    var cur = "", priv = false;
    F.forEach(function(x){ var k = hlKey(x), i = U.sel.indexOf(k), lv = hlLv(x.t, x.p, x.ph);
      if(x.t!==cur){ if(cur) h += "</div>"; cur = x.t; var t = S.trips[x.t];
        h += "<div class=\"hl-sec\"><b>"+esc(x.tn)+"</b><small>"+esc(rangeLabel(t.start, t.end) || "")+"</small></div><div class=\"hl-g3\">"; }
      if(!lv) priv = true;
      h += "<button type=\"button\" class=\"hl-ph"+(i > -1 ? " on" : "")+"\" data-act=\"hlpick\" data-k=\""+esc(k)+"\" aria-pressed=\""+(i > -1)+"\" aria-label=\""+esc(x.n)+(lv ? "" : ", privat")+"\"><img data-cvth=\""+esc(x.ph)+"\" alt=\"\"><i class=\"hl-sel\">"+(i > -1 ? i+1 : "")+"</i>"+(lv ? "" : "<em class=\"hl-lk\">"+ic("lock")+"</em>")+"<small>"+esc(x.n)+"</small></button>"; });
    if(cur) h += "</div>";
    if(priv) h += "<p class=\"note hl-foot\">"+ic("lock", "ii")+" Privates Foto: bleibt im Highlight nur für dich sichtbar.</p>";
  } else {
    var S0 = U.sel.map(hlUnkey).filter(hlOk), cov = S0.some(function(x){ return x.ph===U.cov; }) ? U.cov : (S0[0]||{}).ph || "";
    var nF = S0.filter(function(x){ return hlLv(x.t, x.p, x.ph) >= 1; }).length, nA = S0.filter(function(x){ return hlLv(x.t, x.p, x.ph)===2; }).length, nT = {};
    S0.forEach(function(x){ nT[x.t] = 1; });
    h += shHead(U.id ? shBtn("hlclose") : shBtn("hlback", true), U.id ? "Highlight bearbeiten" : "Neues Highlight", "", "<button type=\"button\" class=\"sh-go\" data-act=\"hlsave\""+(S0.length ? "" : " disabled")+">Fertig</button>");
    h += "<div class=\"hl-big\">"+(cov ? "<img data-cvth=\""+esc(cov)+"\" alt=\"\">" : ic("star"))+"</div>";
    h += "<label class=\"hl-fld\"><input id=\"hlName\" type=\"text\" maxlength=\"40\" autocomplete=\"off\" placeholder=\"Name, z. B. Food\" value=\""+esc(U.n)+"\" aria-label=\"Name des Highlights\"></label>";
    if(S0.length > 1) h += "<div class=\"hl-lb\">Titelbild</div><div class=\"hl-strip\">"+S0.map(function(x){ return "<button type=\"button\" class=\""+(x.ph===cov ? "on" : "")+"\" data-act=\"hlcov\" data-v=\""+esc(x.ph)+"\" aria-pressed=\""+(x.ph===cov)+"\" aria-label=\"Als Titelbild\"><img data-cvth=\""+esc(x.ph)+"\" alt=\"\"></button>"; }).join("")+"</div>";
    h += "<div class=\"hl-lb\">Wer sieht es</div><div class=\"hl-seg\" role=\"radiogroup\" aria-label=\"Sichtbarkeit\">"+HLVIS.map(function(v){ var on = U.vis===v[0];
      return "<button type=\"button\" role=\"radio\" aria-checked=\""+on+"\" class=\""+(on ? "on" : "")+"\" data-act=\"hlvis\" data-v=\""+v[0]+"\">"+ic(v[2])+"<span>"+v[1]+"</span></button>"; }).join("")+"</div>";
    var nTot = S0.length, see = U.vis==="me" ? "Nur du siehst dieses Highlight." : U.vis==="fr" ? "Freunde sehen "+nF+" von "+nTot+(nTot===1 ? " Foto" : " Fotos")+"." : "Freunde sehen "+nF+", alle anderen "+nA+" von "+nTot+(nTot===1 ? " Foto" : " Fotos")+".";
    h += "<p class=\"note hl-foot\">"+esc(see)+(U.vis!=="me" && nF < nTot ? " Kein Foto wird sichtbarer als im Original: private oder nicht veröffentlichte Fotos siehst nur du." : "")+"</p>";
    h += "<div class=\"ag-grp hl-isl\"><button type=\"button\" class=\"hl-row1\" data-act=\"hlphotos\"><span class=\"hl-ri\">"+ic("camera")+"</span><span class=\"hl-rt\">"+nTot+(nTot===1 ? " Foto" : " Fotos")+"<small>aus "+Object.keys(nT).length+(Object.keys(nT).length===1 ? " Reise" : " Reisen")+" · ändern</small></span>"+ic("chev")+"</button></div>";
    if(U.id) h += "<button type=\"button\" class=\"hl-del\" data-act=\"hldel\">Highlight löschen</button>";
  }
  el.innerHTML = "<div class=\"ag-card sh-card hl-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Highlight\">"+h+"</div>";
  el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass");
  card = el.querySelector(".ag-card"); if(card) card.scrollTop = st0;
  var inp = $("hlName"); if(inp) inp.addEventListener("input", function(){ if(HLED) HLED.n = inp.value; });
  hlThumbs(el);
}
function hlTripMenu(btn){ var U = HLED; if(!U) return; var seen = {}, ids = [];
  hlAll().forEach(function(x){ if(!seen[x.t]){ seen[x.t] = 1; ids.push(x.t); } });
  jpPopover("hltrip", btn, "<button type=\"button\" role=\"menuitemradio\" aria-checked=\""+!U.trip+"\" data-act=\"hltripset\" data-v=\"\"><span class=\"cm-t\"><b>Alle Reisen</b></span>"+(!U.trip ? "<b class=\"ck\">✓</b>" : "")+"</button>"+
    ids.map(function(id){ var on = U.trip===id; return "<button type=\"button\" role=\"menuitemradio\" aria-checked=\""+on+"\" data-act=\"hltripset\" data-v=\""+esc(id)+"\"><span class=\"cm-t\"><b>"+esc(S.trips[id].name||"Reise")+"</b></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "hltrip"); }
function hlSave(){ var U = HLED; if(!U || !acct.user) return;
  var it = U.sel.map(hlUnkey).filter(hlOk); if(!it.length){ toast("Wähle mindestens ein Foto", false); return; }
  var n = (U.n||"").trim() || "Highlight", cov = it.some(function(x){ return x.ph===U.cov; }) ? U.cov : it[0].ph, now = Date.now(), old = U.id && hlGet(U.id);
  var h = {id:U.id || uid("hl"), n:n.slice(0, 40), it:it, cov:cov, vis:U.vis, at:old ? old.at : now, upd:now};
  var i = HL.map(function(x){ return x.id; }).indexOf(h.id); if(i > -1) HL[i] = h; else HL.push(h);
  lsSet("rp-hl-"+acct.user.uid, JSON.stringify(HL));
  if(fbDb) hlCol().doc(h.id).set({n:h.n, it:h.it, cov:h.cov, vis:h.vis, at:h.at, upd:h.upd}).catch(function(e){ toast("Highlight nicht gespeichert: "+(e && e.message), false); });
  hlPub(h); hlRefresh(); hlClose(); toast(old ? "Highlight gespeichert" : "Highlight „"+h.n+"“ erstellt", false); }
function hlDel(id){ var h = hlGet(id); if(!h) return;
  askConfirm("Highlight „"+h.n+"“ löschen?", "Die Fotos bleiben in deinen Reisen.", "Löschen", function(){
    HL = HL.filter(function(x){ return x.id!==id; }); if(acct.user) lsSet("rp-hl-"+acct.user.uid, JSON.stringify(HL));
    if(fbDb && acct.user){ hlCol().doc(id).delete().catch(function(){}); hlPubCol(acct.user.uid).doc(id+"_f").delete().catch(function(){}); hlPubCol(acct.user.uid).doc(id+"_a").delete().catch(function(){}); }
    hlClose(true); hlStClose(); hlRefresh(); toast("Highlight gelöscht", false); }); }
// Veröffentlichen: Vorschaubilder je Stufe; was im Original nicht so sichtbar ist, kommt gar nicht erst auf den Server
function hlPub(h){ if(!fbDb || !acct.user) return; var me = acct.user.uid, C = hlPubCol(me);
  var put = function(lv, L){ var id = h.id+"_"+lv; if(!L.length) return C.doc(id).delete().catch(function(){});
    return Promise.all(L.map(function(x){ return (x.t==="st" ? stThumb(x.p) : recThumb(x.ph)).then(function(u){ var p = hlPlace(x); return u ? {u:u, n:p.n||"", c:p.c||"", tr:x.t==="st" ? (stOwnGet(x.p)||{}).tr||"" : (S.trips[x.t]||{}).name||"", cov:x.ph===h.cov} : null; }); })).then(function(P){
      P = P.filter(Boolean); var tot = P.reduce(function(a, x){ return a + x.u.length; }, 0); while(P.length > 1 && tot > 850000){ tot -= P.pop().u.length; }
      if(!P.length) return C.doc(id).delete().catch(function(){});
      return C.doc(id).set({by:me, lv:lv, n:h.n, ph:P, at:h.at, upd:h.upd, name:(PROF && PROF.name)||""}); }).catch(function(){}); };
  var F = h.vis==="me" ? [] : h.it.filter(function(x){ return hlOk(x) && hlLv(x.t, x.p, x.ph) >= 1; }), A = h.vis==="all" ? h.it.filter(function(x){ return hlOk(x) && hlLv(x.t, x.p, x.ph)===2; }) : [];
  put("f", F); put("a", A); }
/* ---------- Highlights anderer Personen (fremde Profilseite): Freunde lesen lv "f", alle anderen lv "a" ---------- */
function hlFKey(u){ return u+"|"+(frState(u)==="friend" ? "f" : "a"); }
// live, solange die Profilseite offen ist (Ferdinand 07.12.2026: neue Inhalte ohne Neuladen); nur ein Zuhörer gleichzeitig
var HLFW = {k:"", un:null};
function hlFLoad(u){ var K = hlFKey(u); if(!fbDb || !acct.user || !u) return; if(HLFW.k===K && HLF[K]) return;
  hlFUnwatch(); HLFW.k = K; if(!HLF[K]) HLF[K] = {busy:true, list:[]};
  var lv = K.slice(-1);
  try { HLFW.un = hlPubCol(u).where("lv", "==", lv).onSnapshot(function(qs){ if(HLFW.k!==K) return; HLF[K] = {busy:false, list:qs.docs.map(function(d){ var v = d.data()||{}; return {id:d.id, n:v.n||"", ph:Array.isArray(v.ph) ? v.ph : [], upd:+v.upd||+v.at||0}; }).filter(function(x){ return x.ph.length; })};
    if(typeof PFO!=="undefined" && PFO && PFO.uid===u && typeof pfoRender==="function") pfoRender(true); }, function(){ if(HLFW.k===K){ HLF[K] = {busy:false, list:[]}; HLFW.un = null; } }); } catch(x){ HLF[K] = {busy:false, list:[]}; } }
function hlFUnwatch(){ if(HLFW.un) try { HLFW.un(); } catch(x){} HLFW = {k:"", un:null}; }
// Kreis-Reihe der fremden Profilseite: nur selbst erstellte Highlights der Person, neueste links (Ferdinand 07.12.: keine automatischen aus Reisen)
function pfoHlRow(P){ var u = P && P.uid; if(!u) return ""; hlFLoad(u); var F = (HLF[hlFKey(u)] && HLF[hlFKey(u)].list) || [];
  var L = F.map(function(x){ var c = x.ph.filter(function(p){ return p.cov; })[0] || x.ph[0]; return {k:"h", ts:x.upd, h:"<button type=\"button\" class=\"pfo-hc\" data-act=\"hlfopen\" data-u=\""+esc(u)+"\" data-v=\""+esc(x.id)+"\"><span><img src=\""+imgQ(c.u)+"\" alt=\"\"></span><i>"+esc(x.n)+"</i></button>"}; });
  var an = typeof anFriendCircles==="function" ? anFriendCircles(u) : "";
  if(!L.length && !an) return ""; L.sort(function(a, b){ return b.ts - a.ts; });
  return "<div class=\"pfo-hls\">"+an+L.map(function(x){ return x.h; }).join("")+"</div>"; }
/* ---------- Story im Vollbild: Fotos laufen nacheinander durch (5 s), Tipp links = zurück, rechts = weiter ---------- */
var HLDUR = 5000;
/* Kein Zwei-Finger-Zoom in Stories/Highlights (Ferdinand 07.12.: Zoomen ließ Safari die ganze Seite zoomen → verzogen, Absturz).
   Wie bei Instagram-Stories: Zwei Finger halten die Story nur an. Safari-Seitenzoom (gesture*) und Mehrfinger-Bewegungen werden abgefangen. */
function noPinch(el){ if(!el || el.__np) return; el.__np = 1;
  ["gesturestart","gesturechange","gestureend"].forEach(function(n){ el.addEventListener(n, function(e){ e.preventDefault(); }, {passive:false}); });
  ["touchstart","touchmove"].forEach(function(n){ el.addEventListener(n, function(e){ if(e.touches && e.touches.length > 1) e.preventDefault(); }, {passive:false}); });
  el.addEventListener("dblclick", function(e){ e.preventDefault(); }); }
function hlStOpen(o){ // o = {n, slides:[{ph|u, n, sub}], own:id|""}
  if(!o || !o.slides.length) return; hlStClose(true);
  var el = $("hlSt"); if(!el){ el = document.createElement("div"); el.id = "hlSt"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); document.body.appendChild(el); noPinch(el);
    // Wischen nach unten schließt (gemeinsame Funktion pullDown, 19-start-rueckblick.js)
    pullDown(el, {mover:function(){ return el.querySelector(".hls-img"); }, fade:function(){ return [].slice.call(el.querySelectorAll(".hls-bars,.hls-top,.hls-cap")); },
      begin:function(){ hlStPause(true); }, cancel:function(){ hlStPause(false); }, done:function(){ hlStClose(true); }});
    el.addEventListener("click", function(e){ if(pulledRecently(el)) return; var b = e.target.closest("[data-hls]"); if(b){ e.stopPropagation(); var a = b.getAttribute("data-hls");
        if(a==="close") hlStClose(); else if(a==="edit"){ var id = HLST && HLST.own, si = HLST ? HLST.i : 0; hlStClose(true); hlEdit(id, {st:id, i:si}); } else if(a==="del"){ var d = HLST && HLST.own; hlStClose(true); hlDel(d); } return; }
      if(!HLST) return; var r = el.getBoundingClientRect(); hlStGo(HLST.i + (e.clientX - r.left < r.width/3 ? -1 : 1)); });
    el.addEventListener("contextmenu", function(e){ e.preventDefault(); }); el.addEventListener("dragstart", function(e){ e.preventDefault(); });
    el.addEventListener("pointerdown", function(){ hlStPause(true); }); el.addEventListener("pointerup", function(){ if(!pulledRecently(el)) hlStPause(false); }); el.addEventListener("pointercancel", function(){ hlStPause(false); }); }
  el.setAttribute("aria-label", "Highlight "+o.n);
  el.innerHTML = "<div class=\"hls-img\"></div><div class=\"hls-bars\">"+o.slides.map(function(){ return "<i><b></b></i>"; }).join("")+"</div>"+
    "<div class=\"hls-top\"><span class=\"hls-n\">"+esc(o.n)+"</span>"+(o.own ? "<button type=\"button\" class=\"hls-b\" data-hls=\"edit\" aria-label=\"Highlight bearbeiten\">"+ic("edit")+"</button><button type=\"button\" class=\"hls-b\" data-hls=\"del\" aria-label=\"Highlight löschen\">"+ic("del")+"</button>" : "")+
    "<button type=\"button\" class=\"hls-b\" data-hls=\"close\" aria-label=\"Story schließen\">"+ic("close")+"</button></div><div class=\"hls-cap\"></div>";
  HLST = {o:o, own:o.own||"", i:0, t0:0, el:0, pause:false, raf:0};
  el.hidden = false; void el.offsetWidth; el.classList.add("on"); hlStGo(Math.min(o.slides.length-1, Math.max(0, +o.i||0))); }
function hlStGo(i){ var S1 = HLST, el = $("hlSt"); if(!S1 || !el) return; var n = S1.o.slides.length;
  if(i < 0) i = 0; if(i >= n){ hlStClose(); return; } S1.i = i; S1.el = 0; S1.t0 = performance.now();
  var x = S1.o.slides[i], box = el.querySelector(".hls-img"), seq = (S1.seq = (S1.seq||0) + 1);
  box.innerHTML = "";
  // Ferdinand 07.12.: schwarzer Bildschirm, wenn das Foto nicht kam. Jetzt: Ersatz-Vorschaubild, sonst sichtbarer Hinweis mit Grund (und Fehlerbericht);
  // sehr große Fotos werden fürs Vollbild verkleinert (Speichergrenze iOS).
  var stale = function(){ return !HLST || HLST.seq!==seq; }, done = false;
  var fail = function(why){ if(stale() || done) return; var th = x.st ? (stOwnGet(x.st)||{}).th || CVTH[x.st] : x.ph ? CVTH[x.ph] : "";
    if(th && !fail.th){ fail.th = 1; put(th, true); return; } done = true;
    box.innerHTML = "<p class=\"hls-miss\">"+ic("camera")+"<b>Foto konnte nicht geladen werden</b>"+(why ? "<small>"+esc(why)+"</small>" : "")+"</p>";
    try { errNote("Highlight-Foto fehlt: "+(why||"?"), (x.st ? "st:"+x.st : "ph:"+(x.ph||"")+" "+(PHERR[x.ph]||"")), "hl"); } catch(e){} };
  var put = function(u, isTh){ if(stale() || done) return; var im = new Image();
    im.onload = function(){ if(stale() || done) return; var w = im.naturalWidth, h = im.naturalHeight; if(!w || !h){ fail("Bild leer"); return; } done = true; var src = u;
      if(Math.max(w, h) > 2400){ try { var k = 2048/Math.max(w, h), c = document.createElement("canvas"); c.width = Math.round(w*k); c.height = Math.round(h*k); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); src = c.toDataURL("image/jpeg", .86); c.width = c.height = 0; } catch(e){} }
      box.innerHTML = "<img src=\""+imgQ(src)+"\" alt=\""+esc(x.n||"Foto")+"\""+(isTh ? " class=\"th\"" : "")+">"; };
    im.onerror = function(){ fail("Bild lässt sich nicht anzeigen"); }; im.src = u; };
  var show = function(u){ if(stale()) return; if(!u){ fail(x.ph && PHERR[x.ph] || "Foto nicht gefunden"); return; } put(u); };
  setTimeout(function(){ if(!done && !stale() && !box.querySelector("img")) fail("Zeitüberschreitung beim Laden"); }, 9000);
  if(x.u) show(x.u); else if(x.st) stImg(acct.user.uid, x.st).then(show, function(){ fail("Story-Foto nicht erreichbar"); }); else phGet(x.ph).then(show, function(){ fail("Foto nicht erreichbar"); });
  var nx = S1.o.slides[i+1]; if(nx && nx.ph && !PHC[nx.ph]) phGet(nx.ph);
  el.querySelector(".hls-cap").innerHTML = (x.n ? "<b>"+esc(x.n)+"</b>" : "")+(x.sub ? "<small>"+esc(x.sub)+"</small>" : "");
  el.querySelectorAll(".hls-bars b").forEach(function(b, k){ b.style.width = k < i ? "100%" : "0%"; });
  cancelAnimationFrame(S1.raf); var tick = function(now){ if(!HLST || HLST.seq!==seq) return; if(!HLST.pause){ HLST.el += now - HLST.t0; } HLST.t0 = now;
    var b = el.querySelectorAll(".hls-bars b")[i]; if(b) b.style.width = Math.min(100, HLST.el/HLDUR*100)+"%";
    if(HLST.el >= HLDUR){ hlStGo(i+1); return; } HLST.raf = requestAnimationFrame(tick); };
  S1.raf = requestAnimationFrame(tick); }
function hlStPause(on){ if(HLST) HLST.pause = !!on; }
function hlStClose(now){ var el = $("hlSt"); if(HLST) cancelAnimationFrame(HLST.raf); HLST = null; if(!el || el.hidden) return; el.classList.remove("on");
  if(now || reduceMotion){ el.hidden = true; el.innerHTML = ""; return; } setTimeout(function(){ if(!HLST){ el.hidden = true; el.innerHTML = ""; } }, 300); }
function hlStOwn(id, i0){ var h = hlGet(id); if(!h) return; var it = h.it.filter(hlOk); if(!it.length){ toast("Keine Fotos mehr in diesem Highlight", false); hlEdit(id); return; }
  hlStOpen({n:h.n, own:id, i:i0||0, slides:it.map(function(x){ var p = hlPlace(x); return x.t==="st" ? {st:x.p, n:p.n||"", sub:(stOwnGet(x.p)||{}).tr||"Story"} : {ph:x.ph, n:p.n||"", sub:(S.trips[x.t]||{}).name||""}; })}); }
function hlStForeign(u, id){ var x = ((HLF[hlFKey(u)]||{}).list||[]).filter(function(h){ return h.id===id; })[0]; if(!x) return;
  hlStOpen({n:x.n, slides:x.ph.map(function(p){ return {u:p.u, n:p.n, sub:p.tr}; })}); }
function hlAct(a, t){
  switch(a){
    case "hlnew": hlNew(); break;
    case "hlopen": hlStOwn(t.getAttribute("data-v")); break;
    case "hlfopen": hlStForeign(t.getAttribute("data-u"), t.getAttribute("data-v")); break;
    case "hlclose": hlClose(); break;
    case "hlback": if(HLED){ HLED.step = 1; hlRender(); } break;
    case "hlnext": case "hlphotos": if(HLED){ if(a==="hlnext" && !HLED.sel.length) return; HLED.step = a==="hlnext" ? 2 : 1; hlRender(); } break;
    case "hlpick": if(HLED){ var k = t.getAttribute("data-k"), i = HLED.sel.indexOf(k); if(i > -1) HLED.sel.splice(i, 1); else HLED.sel.push(k); hlRender(); } break;
    case "hltop": if(HLED){ HLED.top = !HLED.top; hlRender(); } break;
    case "hlcat": if(HLED){ var c = t.getAttribute("data-v"); HLED.cat = HLED.cat===c ? "" : c; hlRender(); } break;
    case "hltrippick": hlTripMenu(t); break;
    case "hltripset": closeJpMore(); if(HLED){ HLED.trip = t.getAttribute("data-v"); hlRender(); } break;
    case "hlcov": if(HLED){ HLED.cov = t.getAttribute("data-v"); hlRender(); } break;
    case "hlvis": if(HLED){ HLED.vis = t.getAttribute("data-v"); hlRender(); } break;
    case "hlsave": hlSave(); break;
    case "hldel": if(HLED && HLED.id) hlDel(HLED.id); break;
  }
}
document.addEventListener("keydown", function(e){ if(e.key!=="Escape" || e.defaultPrevented) return; if($("cfPop") && !$("cfPop").hidden) return;
  if(HLST){ e.stopPropagation(); hlStClose(); return; } if(HLED && !$("jpMenu")){ e.stopPropagation(); hlClose(); } }, true);
