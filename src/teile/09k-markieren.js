/* ---------- Personen auf Fotos markieren (Entwurf B, Ferdinand 10.12.2026) ----------
   Entscheidungen (Projektgedächtnis personen-markieren): markierbar Freunde und Mitreisende · sofort sichtbar, Markierte entfernen sich selbst ·
   Markierte sehen genau dieses Foto (auch ohne Mitglied der Reise) · Namen sieht jeder, der das Foto sieht · Profil-Reiter „Mit mir“,
   je Foto zeigen/verbergen (Start verborgen) · Mitteilung + Push · Reisefotos und Stories.
   Daten (Regeln (19), docs/DATENMODELL.md): Foto-Dokument trips/{reise}/photos/{foto}.tg = uid[] (≤ 20), Story stories/{owner}/items/{sid}.tg,
   Verzeichnis je markierter Person tagIn/{uid}/items/{reise}_{foto} bzw. s_{owner}_{sid} = {k 'p'|'s', t, p, by, byn, pl, at, sh}.
   Anzeige: Zeile „mit Hannah, Max und dir“ im Info-Text (Foto-Vollbild und Story), Tipp → Bereich von unten „Auf diesem Foto“. */
var TGD = {}, TGIN = {L:[], un:null, ok:false}, TGP = null, TGS = null, TGUNDO = null;
IC.tagf = IC.tagf || "<rect x=\"3\" y=\"3\" width=\"14\" height=\"14\" rx=\"3.4\"/><circle cx=\"10\" cy=\"8.4\" r=\"2.4\"/><path d=\"M6 15c.7-2 2.2-3.1 4-3.1s3.3 1.1 4 3.1\"/>";
IC.tag = IC.tag || "<circle cx=\"10\" cy=\"7\" r=\"2.9\"/><path d=\"M4.5 16.5c.7-3 2.9-4.7 5.5-4.7s4.8 1.7 5.5 4.7\"/>";
IC.eyeoff = IC.eyeoff || "<path d=\"M2.5 10s2.7-5 7.5-5 7.5 5 7.5 5-2.7 5-7.5 5-7.5-5-7.5-5z\"/><circle cx=\"10\" cy=\"10\" r=\"2.2\"/><path d=\"M3.5 3.5l13 13\"/>";
function tgMe(){ return acct.user ? acct.user.uid : ""; }
function tgK(k, a, b){ return k+"|"+a+"|"+b; }
function tgInId(k, a, b){ return k==="s" ? "s_"+a+"_"+b : a+"_"+b; }
function tgInCol(u){ return fbDb.collection("tagIn").doc(u).collection("items"); }
function tgDocRef(k, a, b){ return k==="s" ? stCol(a).doc(b) : phCol(a).doc(b); }
/* Markierte Personen eines Reisefotos (Foto-Dokument, einmal je Sitzung gelesen) bzw. einer Story (steht schon im Story-Eintrag) */
function tgList(k, a, b){
  if(k==="s"){ var x = tgStory(a, b); return x && Array.isArray(x.tg) ? x.tg : []; }
  var e = TGD[tgK(k, a, b)]; if(!e) tgLoad(a, b); return e && e.tg || [];
}
function tgStory(owner, sid){ if(owner===tgMe()) return stOwnGet(sid); var L = (ST.by && ST.by[owner]) || []; var x = L.filter(function(y){ return y.id===sid; })[0]; if(x) return x;
  var c = STV && STV.Q && STV.Q[STV.q]; return c && c.u===owner ? c.L.filter(function(y){ return y.id===sid; })[0] : null; }
function tgLoad(tid, ph, force){
  var K = tgK("p", tid, ph), e = TGD[K]; if(!fbDb || !acct.user || !tid || !ph || !KNOWN[tid]) return;
  if(e && (e.busy || (!force && Date.now() - e.at < 120000))) return;
  TGD[K] = {tg:e ? e.tg : [], at:Date.now(), busy:true};
  phCol(tid).doc(ph).get().then(function(d){ var v = d.exists ? d.data() : {}; TGD[K] = {tg:Array.isArray(v.tg) ? v.tg : [], at:Date.now(), priv:!!v.priv, ex:d.exists};
    if(jp && jp.view===ph && typeof phMetaRefresh==="function") phMetaRefresh(); if(TGS && TGS.k==="p" && TGS.b===ph) tgShowRender(); },
    function(){ TGD[K] = {tg:e ? e.tg : [], at:Date.now()}; });
}
function tgNameOf(u){ return u===tgMe() ? "dir" : atn(chName(u) || personName(u) || "Jemand"); }
function tgWhoTxt(L){ var me = tgMe(), o = L.filter(function(u){ return u!==me; }), mine = L.indexOf(me) > -1;
  var n = o.slice(0, 2).map(function(u){ return "<b>"+esc(tgNameOf(u))+"</b>"; }), rest = o.length - n.length;
  if(rest > 0) n.push(rest===1 ? "1 weiteren Person" : rest+" weiteren"); if(mine) n.push("dir");
  return n.length > 1 ? n.slice(0, -1).join(", ")+" und "+n[n.length-1] : n[0] || ""; }
function tgStackHTML(L){ var me = tgMe(), o = L.filter(function(u){ return u!==me; }).slice(0, 3); if(L.indexOf(me) > -1) o = o.slice(0, 2).concat([me]);
  return "<span class=\"tg-stk\" aria-hidden=\"true\">"+o.map(function(u){ return u===me ? avHTML("tg-av") : chAv(u, "tg-av"); }).join("")+"</span>"; }
/* Zeile im Info-Text: „mit Hannah, Max und dir“ (Foto-Vollbild: phMetaHTML, Story: stShow) */
function tgLine(k, a, b, cls){
  if(!acct.user || !fbDb) return ""; var L = tgList(k, a, b); if(!L.length) return "";
  return "<button type=\"button\" class=\"tg-with"+(cls ? " "+cls : "")+"\" data-act=\"tgshow\" data-k=\""+k+"\" data-a=\""+esc(a)+"\" data-b=\""+esc(b)+"\" aria-label=\"Markierte Personen\">"+tgStackHTML(L)+"<span>mit "+tgWhoTxt(L)+"</span></button>";
}
/* Darf ich auf diesem Foto/dieser Story markieren? Reisefoto: Mitreisende einer geteilten (synchronisierten) Reise, Foto schon hochgeladen. */
function tgCan(k, a, b){
  if(!acct.user || !fbDb) return false; if(k==="s") return a===tgMe();
  return !!(KNOWN[a] && META[a] && !isViewerOf(a) && phQueue().up.indexOf(b) < 0);
}
/* ---------- Bereich „Auf diesem Foto“ ---------- */
function tgShow(k, a, b){ if(!acct.user) return; TGS = {k:k, a:a, b:b}; if(k==="p") tgLoad(a, b, true); if(k==="s" && STV) STV.pause = true; tgShowRender(true); }
function tgMine(k, a, b){ var id = tgInId(k, a, b); return TGIN.L.filter(function(x){ return x.id===id; })[0] || null; }
function tgShowRender(first){
  var U = TGS; if(!U) return; var cp = $("catPop"); if(!first && (cp.hidden || !cp.querySelector(".tg-card"))){ TGS = null; return; }
  var me = tgMe(), L = tgList(U.k, U.a, U.b), o = L.filter(function(u){ return u!==me; }), mine = L.indexOf(me) > -1, my = tgMine(U.k, U.a, U.b);
  var h = "<div class=\"pop-card tg-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Markierte Personen\"><div class=\"pop-head\"><h4>"+(U.k==="s" ? "In dieser Story" : "Auf diesem Foto")+"</h4><button type=\"button\" class=\"x\" data-act=\"tgclose\" aria-label=\"Schließen\">×</button></div>";
  if(o.length) h += "<div class=\"ag-grp tg-grp\">"+o.map(function(u){ return "<button type=\"button\" class=\"ag-row tg-row\" data-act=\""+(U.k==="s" ? "tgprof" : "pfoopen")+"\" data-uid=\""+esc(u)+"\">"+chAv(u, "tg-rav")+"<span class=\"fn\"><b>"+esc(atn(chName(u) || "Jemand"))+"</b><small>"+(isFriendU(u) ? "Freund" : META[U.a] && (META[U.a].members||[]).indexOf(u) > -1 ? "Mitreisende/r" : "markiert")+"</small></span><em class=\"chev\">›</em></button>"; }).join("")+"</div>";
  if(!L.length) h += "<p class=\"note tg-none\">Noch niemand markiert.</p>";
  if(mine){
    var sh = !!(my && my.sh);
    h += "<div class=\"ag-lbl\">Du</div><div class=\"ag-grp tg-grp\"><div class=\"ag-row tg-row\">"+avHTML("tg-rav")+"<span class=\"fn\"><b>"+esc((PROF && PROF.name) || "Du")+"</b><small>"+(my && my.byn ? "Markiert von "+esc(atn(my.byn)) : "Du bist markiert")+"</small></span></div>"+
      (my ? "<button type=\"button\" class=\"ag-row tg-row\" data-act=\"tgsh\" data-id=\""+esc(my.id)+"\" role=\"switch\" aria-checked=\""+sh+"\"><span class=\"ag-ic\">"+ic("tagf")+"</span><span class=\"fn\"><b>In meinem Profil zeigen</b><small>"+(sh ? "An: Freunde sehen es unter „Mit mir“" : "Aus: nur du siehst es unter „Mit mir“")+"</small></span><em class=\"sw-mini"+(sh ? " on" : "")+"\"></em></button>" : "")+"</div>";
  }
  var can = tgCan(U.k, U.a, U.b);
  if(can) h += "<div class=\"ag-grp tg-grp\"><button type=\"button\" class=\"ag-row tg-row\" data-act=\"tgpick\" data-k=\""+U.k+"\" data-a=\""+esc(U.a)+"\" data-b=\""+esc(U.b)+"\"><span class=\"ag-ic\">"+ic("tag")+"</span><span class=\"fn\"><b>"+(L.length ? "Markierungen ändern" : "Personen markieren")+"</b></span><em class=\"chev\">›</em></button></div>";
  if(mine) h += "<button type=\"button\" class=\"btn deltrip tg-off\" data-act=\"tgmeoff\">Mich entfernen</button>";
  h += "</div>";
  if(first){ cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
}
function tgClose(){ TGS = null; TGP = null; closeCatPop(); if(STV && !STVW) STV.pause = false; }
/* ---------- Markieren: Liste wie „Neue Gruppe“ (Mitreisende oben, Freunde darunter, Suche, runde Auswahl rechts, „Fertig“ blau unten) ---------- */
function tgCand(k, a){
  var me = tgMe(), seen = {}, mates = [], fr = [];
  var add = function(L, u, sub){ if(!u || seen[u] || (typeof chGone==="function" && chGone(u))) return; seen[u] = 1; L.push({uid:u, name:u===me ? ((PROF && PROF.name) || "Du") : atn(chName(u) || personName(u) || "Jemand"), sub:sub}); };
  add(mates, me, "Du");
  if(k==="p" && META[a]){ var m = META[a], vw = m.viewers || []; (m.members||[]).forEach(function(u){ if(vw.indexOf(u) < 0) add(mates, u, "Mitreisende/r"); }); }
  FR.friends.forEach(function(f){ if(f.uid) add(fr, f.uid, ""); });   // Name steht schon in der Zeile, Abschnitt sagt „Freunde“
  fr.sort(function(x, y){ return String(x.name).localeCompare(y.name); });
  return {mates:mates, fr:fr};
}
function tgPick(k, a, b, fromNew){
  if(!acct.user || !fbDb){ toast("Bitte anmelden", false); return; }
  if(k==="p" && !tgCan(k, a, b)){ toast(isViewerOf(a) ? "Als Beobachter kannst du niemanden markieren." : phQueue().up.indexOf(b) > -1 ? "Das Foto wird noch hochgeladen – gleich noch mal versuchen." : "Markieren geht in geteilten Reisen.", false); return; }
  var cur = k==="n" ? (STED && STED.tg || []) : tgList(k, a, b), sel = {}; cur.forEach(function(u){ sel[u] = 1; });
  TGP = {k:k, a:a, b:b, sel:sel, old:cur.slice(), q:"", back:!!TGS}; if(k==="s" && STV) STV.pause = true; tgPickRender(true);
}
function tgPickRows(L){ var q = norm((TGP.q||"").trim().replace(/^@/, ""));
  return L.filter(function(f){ return !q || norm(f.name).indexOf(q) > -1; }).map(function(f){ var on = !!TGP.sel[f.uid];
    return "<button type=\"button\" class=\"frs-row tg-prow"+(on ? " on" : "")+"\" data-act=\"tgtog\" data-uid=\""+esc(f.uid)+"\" aria-pressed=\""+on+"\">"+(f.uid===tgMe() ? avHTML("frs-av") : chAv(f.uid, "frs-av"))+"<b>"+esc(f.name)+(f.sub ? "<small>"+esc(f.sub)+"</small>" : "")+"</b><span class=\"chg-ck\">"+(on ? CHGCK : "")+"</span></button>"; }).join(""); }
function tgPickRender(first){
  var U = TGP; if(!U) return; var cp = $("catPop"); if(!first && (cp.hidden || !cp.querySelector(".tgp-card"))){ TGP = null; return; }
  var C = tgCand(U.k==="n" ? "s" : U.k, U.a), n = Object.keys(U.sel).length, res = cp.querySelector(".tgp-res"), st = res && !first ? res.scrollTop : 0;
  var body = "<div class=\"ag-lbl\">"+(U.k==="p" ? "Mitreisende" : "Du")+"</div><div class=\"frs-big tg-pl\">"+tgPickRows(C.mates)+"</div>"+
    (C.fr.length ? "<div class=\"ag-lbl\">Freunde</div><div class=\"frs-big tg-pl\">"+tgPickRows(C.fr)+"</div>" : "<p class=\"note\">Freunde kannst du markieren, sobald ihr befreundet seid.</p>");
  if(!first && res){ res.innerHTML = body; res.scrollTop = st; var go = cp.querySelector(".tgp-go"); if(go) go.textContent = n ? "Fertig · "+n+" markiert" : "Fertig"; return; }
  var h = "<div class=\"pop-card tgp-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Personen markieren\"><div class=\"pop-head\"><h4>Personen markieren</h4><button type=\"button\" class=\"x\" data-act=\"tgpclose\" aria-label=\"Schließen\">×</button></div>"+
    "<label class=\"frs-q tg-q\">"+FRSICO+"<input type=\"search\" id=\"tgQ\" value=\""+esc(U.q)+"\" placeholder=\"Suchen\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\" aria-label=\"Personen suchen\"></label>"+
    "<div class=\"tgp-res\">"+body+"</div><button type=\"button\" class=\"btn tgp-go\" data-act=\"tgsave\">"+(n ? "Fertig · "+n+" markiert" : "Fertig")+"</button></div>";
  cp.innerHTML = h; cp.hidden = false;
}
document.addEventListener("input", function(e){ if(!e.target || e.target.id!=="tgQ" || !TGP) return; TGP.q = e.target.value; var q = e.target; kbHold(q, function(){ tgPickRender(); }); });
function tgTog(u){ if(!TGP || !u) return; if(TGP.sel[u]) delete TGP.sel[u]; else { if(Object.keys(TGP.sel).length >= 20){ toast("Höchstens 20 Personen je Foto", false); return; } TGP.sel[u] = 1; } tgPickRender(); }
function tgPickBack(){ var U = TGP; TGP = null; if(U && U.back && U.k!=="n"){ TGS = {k:U.k, a:U.a, b:U.b}; tgShowRender(true); } else { closeCatPop(); if(STV && !STVW) STV.pause = false; if(U && U.k==="n" && typeof stRender==="function") stRender(); } }
function tgSave(){
  var U = TGP; if(!U || !acct.user || !fbDb) return; var me = tgMe(), now = U.k==="n" ? null : U.old, sel = Object.keys(U.sel);
  if(U.k==="n"){ var w = null; if(STED){ STED.tg = sel; w = sfUntag(U.old.filter(function(u){ return sel.indexOf(u) < 0; })); }
    if(w) w.then(function(){ if(TGP===U) tgPickBack(); else if(STED && !STED.fs) stRender(); }); else tgPickBack(); return; }   // neue Story: wird mit dem Teilen gespeichert (stPost)
  var add = sel.filter(function(u){ return now.indexOf(u) < 0; }), rem = now.filter(function(u){ return sel.indexOf(u) < 0; });
  if(!add.length && !rem.length){ tgPickBack(); return; }
  var go = function(){ tgWrite(U.k, U.a, U.b, sel, add, rem).then(function(){ tgPickBack(); toast(add.length && !rem.length ? (add.length===1 ? tgNameOf(add[0]).replace(/^dir$/, "Du")+" markiert" : add.length+" Personen markiert") : "Markierungen gespeichert", false); },
    function(e){ toast("Nicht gespeichert: "+((e && e.code)==="permission-denied" ? "keine Berechtigung (Firestore-Regeln)" : (e && e.message) || "Fehler"), false); }); };
  // privates Foto: Markierte außerhalb der Reise sehen es durch die Markierung trotzdem (Ferdinand 10.12.: vorher fragen)
  var m = META[U.a], out = U.k==="p" ? add.filter(function(u){ return !m || (m.members||[]).indexOf(u) < 0; }) : [], priv = U.k==="p" && ((TGD[tgK("p", U.a, U.b)] || {}).priv || (typeof isPrivPh==="function" && isPrivPh(U.b)));
  if(out.length && priv){ askConfirm("Privates Foto", (out.length===1 ? tgNameOf(out[0]) : out.length+" Personen")+" "+(out.length===1 ? "ist" : "sind")+" nicht in der Reise. Durch die Markierung "+(out.length===1 ? "sieht diese Person" : "sehen sie")+" genau dieses Foto, sonst nichts aus der Reise.", "Markieren", go); return; }
  go();
}
function tgPlaceName(k, a, b){ if(k==="s"){ var x = tgStory(a, b); return (x && x.pl && x.pl.n) || ""; } var pid = typeof phPlace==="function" ? phPlace(b) : "", t = S.trips[a], p = t && t.places && pid && t.places[pid]; return p ? p.n || "" : (t && t.name) || ""; }
function tgWrite(k, a, b, sel, add, rem){
  var me = tgMe(), bt = fbDb.batch(), at = Date.now(), byn = (PROF && PROF.name) || "", pl = String(tgPlaceName(k, a, b)).slice(0, 120);
  bt.set(tgDocRef(k, a, b), {tg:sel.slice(0, 20)}, {merge:true});
  add.forEach(function(u){ bt.set(tgInCol(u).doc(tgInId(k, a, b)), {k:k, t:a, p:b, by:me, byn:byn.slice(0, 60), pl:pl, at:at, sh:false}); });
  rem.forEach(function(u){ bt.delete(tgInCol(u).doc(tgInId(k, a, b))); });
  return bt.commit().then(function(){ if(k==="p") TGD[tgK(k, a, b)] = Object.assign(TGD[tgK(k, a, b)] || {}, {tg:sel.slice(0, 20), at:Date.now()}); else { var x = tgStory(a, b); if(x) x.tg = sel.slice(0, 20); if(x && typeof stTagSync==="function") stTagSync(x); }
    if(jp && jp.view===b && typeof phMetaRefresh==="function") phMetaRefresh(); if(k==="s" && STV) stShow(); });
}
/* ---------- Mich entfernen (ohne Rückfrage, 5 s Rückgängig; erst danach wird geschrieben) ---------- */
function tgMeOff(k, a, b){
  var me = tgMe(); if(!me) return; tgUndoFlush(); var L = tgList(k, a, b); if(L.indexOf(me) < 0) return;
  TGUNDO = {k:k, a:a, b:b, was:L.slice()};
  tgLocal(k, a, b, L.filter(function(u){ return u!==me; })); TGS = null; closeCatPop(); if(STV && !STVW) STV.pause = false;
  tShow({msg:"Du bist nicht mehr markiert", btn:"<button type=\"button\" data-act=\"tgundo\">Rückgängig</button>", ms:5000});
  clearTimeout(TGUNDO.t); TGUNDO.t = setTimeout(tgUndoFlush, 5000);
}
function tgLocal(k, a, b, L){ if(k==="p"){ var K = tgK(k, a, b); TGD[K] = Object.assign(TGD[K] || {}, {tg:L, at:Date.now()}); } else { var x = tgStory(a, b); if(x) x.tg = L; }
  if(jp && jp.view===b && typeof phMetaRefresh==="function") phMetaRefresh(); if(k==="s" && STV) stShow(); if(profOpen && profTab==="mitmir") renderProfile(); }
function tgUndo(){ var U = TGUNDO; if(!U) return; clearTimeout(U.t); TGUNDO = null; tgLocal(U.k, U.a, U.b, U.was); $("toast").hidden = true; }
function tgUndoFlush(){ var U = TGUNDO; if(!U) return; clearTimeout(U.t); TGUNDO = null; var me = tgMe(); if(!fbDb || !me) return;
  var FV = window.firebase && window.firebase.firestore && window.firebase.firestore.FieldValue;
  tgDocRef(U.k, U.a, U.b).update({tg:FV ? FV.arrayRemove(me) : U.was.filter(function(u){ return u!==me; })}).catch(function(e){ toast("Markierung nicht entfernt: "+((e && e.message) || "Fehler"), false); tgLocal(U.k, U.a, U.b, U.was); });
  tgInCol(me).doc(tgInId(U.k, U.a, U.b)).delete().catch(function(){});
  TGIN.L = TGIN.L.filter(function(x){ return x.id!==tgInId(U.k, U.a, U.b); }); }
addEventListener("pagehide", tgUndoFlush); document.addEventListener("visibilitychange", function(){ if(document.hidden) tgUndoFlush(); });
/* ---------- Mein Verzeichnis tagIn/{ich}: Profil „Mit mir“ + Mitteilungen ---------- */
function tgWatch(){
  tgStop(); if(!fbDb || !acct.user) return; var me = acct.user.uid, SK = "rp-tgsince-"+me, since = +(lsGet(SK)||0), first = true;
  if(!since){ since = Date.now(); lsSet(SK, String(since)); }
  TGIN.un = tgInCol(me).orderBy("at", "desc").limit(300).onSnapshot(function(qs){
    TGIN.L = qs.docs.map(function(d){ var v = d.data() || {}; return {id:d.id, k:v.k==="s" ? "s" : "p", t:v.t||"", p:v.p||"", by:v.by||"", byn:v.byn||"", pl:v.pl||"", at:+v.at||0, sh:v.sh===true}; });
    TGIN.ok = true; var mx = since;
    qs.docChanges().forEach(function(ch){ if(ch.type!=="added") return; var v = ch.doc.data() || {}; if(!(+v.at > since) || v.by===me) return; mx = Math.max(mx, +v.at);
      if(typeof ntAdd==="function") ntAdd({id:"tg:"+ch.doc.id+":"+v.at, type:"tag", key:ch.doc.id, at:+v.at, text:atn(v.byn || "Jemand")+" hat dich "+(v.k==="s" ? "in einer Story" : "auf einem Foto")+" markiert", sub:v.pl || ""}, !first); });
    if(mx > since){ since = mx; lsSet(SK, String(mx)); } first = false;
    if(profOpen && profTab==="mitmir") renderProfile(); if(TGS) tgShowRender();
  }, function(){ TGIN.ok = false; });
}
function tgStop(){ if(TGIN.un) try { TGIN.un(); } catch(e){} TGIN = {L:[], un:null, ok:false}; TGD = {}; TGP = null; TGS = null; }
function tgShSet(id, on){ var x = TGIN.L.filter(function(y){ return y.id===id; })[0]; if(!x || !fbDb || !acct.user) return; x.sh = !!on;
  tgInCol(acct.user.uid).doc(id).update({sh:!!on}).catch(function(e){ x.sh = !on; toast("Nicht gespeichert: "+((e && e.message) || "Fehler"), false); tgRefresh(); });
  tgRefresh(); toast(on ? "Wird in deinem Profil gezeigt" : "Im Profil verborgen", false); }
function tgRefresh(){ if(TGS) tgShowRender(); if(profOpen && profTab==="mitmir") renderProfile(); if(TGI) tgItemRender(); }
/* Bild eines Eintrags laden (Reisefoto: Foto-Dokument + Storage über die Regeln; Story: stImg) */
var TGIMG = {};
function tgImg(x){ var K = x.k+"|"+x.t+"|"+x.p; if(TGIMG[K]) return TGIMG[K];
  var pr = x.k==="s" ? stImg(x.t, x.p) : (PHC[x.p] ? Promise.resolve(PHC[x.p]) : phCol(x.t).doc(x.p).get().then(function(d){ var v = d.exists && d.data(); if(!v) return null; if(Array.isArray(v.tg)) TGD[tgK("p", x.t, x.p)] = {tg:v.tg, at:Date.now(), priv:!!v.priv};
    return v.data ? v.data : v.st ? fstLoad(x.t, x.p) : null; }));
  TGIMG[K] = pr.then(function(d){ if(!d) delete TGIMG[K]; return d || null; }, function(){ delete TGIMG[K]; return null; }); return TGIMG[K]; }
function tgFill(root){ if(!root) return; root.querySelectorAll("[data-tgimg]").forEach(function(el){ if(el.__tg) return; el.__tg = 1; var id = el.getAttribute("data-tgimg"), x = (el.getAttribute("data-u") ? (TGF.L || []) : TGIN.L).filter(function(y){ return y.id===id; })[0]; if(!x) return;
  tgImg(x).then(function(d){ if(d){ var im = document.createElement("img"); im.alt = ""; im.decoding = "async"; im.src = d; el.insertBefore(im, el.firstChild); } else el.classList.add("gone"); }); }); }
/* Profil › Mit mir (eigenes Profil): Raster, verborgene blass mit Symbol, nur du siehst sie */
function tgMitHTML(){
  var L = TGIN.L; if(!TGIN.ok && !L.length) return "<p class=\"note pf-empty\">Lädt …</p>";
  if(!L.length) return "<p class=\"note pf-empty tg-empty\">"+ic("tagf")+"<span>Noch keine Fotos mit dir. Wenn dich jemand auf einem Foto oder in einer Story markiert, erscheint es hier.</span></p>";
  return "<p class=\"note tg-note\">"+ic("eyeoff")+"<span>Verborgene Fotos siehst nur du. Antippen zum Zeigen.</span></p><div class=\"tg-g3\">"+L.map(function(x){
    return "<button type=\"button\" class=\"tg-th"+(x.sh ? "" : " hid")+"\" data-act=\"tgitem\" data-id=\""+esc(x.id)+"\" data-tgimg=\""+esc(x.id)+"\" aria-label=\""+esc((x.pl || (x.k==="s" ? "Story" : "Foto"))+", von "+atn(x.byn || "Jemand")+(x.sh ? "" : ", verborgen"))+"\">"+(x.sh ? "" : "<span class=\"tg-hid\">"+ic("eyeoff")+"</span>")+(x.k==="s" ? "<span class=\"tg-stb\">Story</span>" : "")+"</button>"; }).join("")+"</div>";
}
/* Eintrag antippen: Bereich von unten mit Bild, Schalter „In meinem Profil zeigen“, „Ansehen“, „Mich entfernen“ */
var TGI = null;
function tgItem(id){ var x = TGIN.L.filter(function(y){ return y.id===id; })[0]; if(!x) return; TGI = {id:id}; tgItemRender(true); }
function tgItemRender(first){
  var x = TGI && TGIN.L.filter(function(y){ return y.id===TGI.id; })[0], cp = $("catPop"); if(!x){ if(TGI && !first && cp.querySelector(".tgi-card")) closeCatPop(); TGI = null; return; }
  if(!first && (cp.hidden || !cp.querySelector(".tgi-card"))){ TGI = null; return; }
  var h = "<div class=\"pop-card tgi-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Foto mit dir\"><div class=\"pop-head\"><h4>"+(x.k==="s" ? "Story mit dir" : "Foto mit dir")+"</h4><button type=\"button\" class=\"x\" data-act=\"tgiclose\" aria-label=\"Schließen\">×</button></div>"+
    "<button type=\"button\" class=\"tgi-img\" data-act=\"tgview\" data-id=\""+esc(x.id)+"\" data-tgimg=\""+esc(x.id)+"\" aria-label=\"Ansehen\"></button>"+
    "<div class=\"ag-grp tg-grp\"><div class=\"ag-row tg-row\""+pfoA(x.by)+">"+chAv(x.by, "tg-rav")+"<span class=\"fn\"><b>"+esc(x.pl || (x.k==="s" ? "Story" : "Foto"))+"</b><small>von "+esc(atn(x.byn || chName(x.by) || "Jemand"))+" · "+esc(new Date(x.at).toLocaleDateString("de-DE", {day:"numeric", month:"short", year:"numeric"}))+"</small></span></div>"+
    "<button type=\"button\" class=\"ag-row tg-row\" data-act=\"tgsh\" data-id=\""+esc(x.id)+"\" role=\"switch\" aria-checked=\""+x.sh+"\"><span class=\"ag-ic\">"+ic("tagf")+"</span><span class=\"fn\"><b>In meinem Profil zeigen</b><small>"+(x.sh ? "An: Freunde sehen es unter „Mit mir“" : "Aus: nur du siehst es")+"</small></span><em class=\"sw-mini"+(x.sh ? " on" : "")+"\"></em></button></div>"+
    "<button type=\"button\" class=\"btn deltrip tg-off\" data-act=\"tgioff\" data-id=\""+esc(x.id)+"\">Mich entfernen</button></div>";
  if(first){ cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
  tgFill(cp);
}
function tgView(id, foreign){ var x = (foreign ? (TGF.L || []) : TGIN.L).filter(function(y){ return y.id===id; })[0]; if(!x) return;
  tgImg(x).then(function(d){ if(!d){ toast(x.k==="s" ? "Die Story ist abgelaufen." : "Das Foto ist nicht mehr verfügbar.", false); return; }
    closeCatPop(); TGI = null; hlStOpen({n:x.pl || (x.k==="s" ? "Story" : "Foto"), slides:[{u:d, n:x.pl || "", sub:"von "+atn(x.byn || "Jemand")}]}); }); }
function tgItemOff(id){ var x = TGIN.L.filter(function(y){ return y.id===id; })[0]; if(!x) return; TGI = null; closeCatPop();
  var K = tgK(x.k, x.t, x.p); if(x.k==="p" && !TGD[K]) TGD[K] = {tg:[tgMe()], at:Date.now()};
  TGIN.L = TGIN.L.filter(function(y){ return y!==x; }); var keep = x;
  tgUndoFlush(); TGUNDO = {k:x.k, a:x.t, b:x.p, was:(x.k==="p" ? TGD[K].tg : [tgMe()]).slice(), item:keep};
  if(profOpen && profTab==="mitmir") renderProfile();
  tShow({msg:"Du bist nicht mehr markiert", btn:"<button type=\"button\" data-act=\"tgundo\">Rückgängig</button>", ms:5000});
  TGUNDO.t = setTimeout(tgUndoFlush, 5000); }
/* fremdes Profil › Mit mir: nur, was die Person zeigt (sh) und du sehen darfst (Foto-Regeln) */
var TGF = {u:"", L:null, busy:false};
function tgFLoad(u){ if(!fbDb || !acct.user || !u) return; if(TGF.u===u && (TGF.L || TGF.busy)) return; TGF = {u:u, L:null, busy:true};
  tgInCol(u).where("sh", "==", true).limit(60).get().then(function(qs){ if(TGF.u!==u) return;
    TGF.L = qs.docs.map(function(d){ var v = d.data() || {}; return {id:d.id, k:v.k==="s" ? "s" : "p", t:v.t||"", p:v.p||"", by:v.by||"", byn:v.byn||"", pl:v.pl||"", at:+v.at||0, sh:true}; }).sort(function(a, b){ return b.at - a.at; });
    TGF.busy = false; if(PFO && PFO.uid===u && PFO.tab==="mit") pfoRender(true); },
    function(){ if(TGF.u!==u) return; TGF.L = []; TGF.busy = false; if(PFO && PFO.uid===u && PFO.tab==="mit") pfoRender(true); }); }
function tgFHTML(u){ tgFLoad(u); var L = TGF.u===u ? TGF.L : null; if(!L) return skel(2);
  if(!L.length) return chiEmpty((chName(u) || "Diese Person")+" zeigt noch keine Fotos, auf denen sie markiert ist.");
  return "<div class=\"tg-g3\">"+L.map(function(x){ return "<button type=\"button\" class=\"tg-th\" data-act=\"tgfview\" data-id=\""+esc(x.id)+"\" data-tgimg=\""+esc(x.id)+"\" data-u=\""+esc(u)+"\" aria-label=\""+esc((x.pl || "Foto")+", von "+atn(x.byn || "Jemand"))+"\"></button>"; }).join("")+"</div>"; }
/* Mitteilung / Push-Link ?mitmir=1 → Profil › Mit mir */
function tgOpenMit(){ if(!acct.user) return; profTab = "mitmir"; if(typeof openProfile==="function") openProfile(); else renderProfile(); }
var TGLINK = /[?&]mitmir=1/.test(location.search); if(TGLINK){ try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])mitmir=1&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){} }
function tgLinkGo(){ if(!TGLINK || !acct.user) return; TGLINK = false; setTimeout(tgOpenMit, 400); }
function tgAct(a, t){
  var k = t.getAttribute("data-k"), A = t.getAttribute("data-a"), B = t.getAttribute("data-b"), id = t.getAttribute("data-id");
  switch(a){
    case "tgshow": tgShow(k, A, B); break;
    case "tgclose": tgClose(); break;
    case "tgpick": tgPick(k, A, B); break;
    case "tgpclose": tgPickBack(); break;
    case "tgtog": tgTog(t.getAttribute("data-uid")); break;
    case "tgsave": tgSave(); break;
    case "tgmeoff": if(TGS) tgMeOff(TGS.k, TGS.a, TGS.b); break;
    case "tgundo": if(TGUNDO && TGUNDO.item){ TGIN.L.push(TGUNDO.item); TGIN.L.sort(function(x, y){ return y.at - x.at; }); } tgUndo(); if(profOpen && profTab==="mitmir") renderProfile(); break;
    case "tgsh": tgShSet(id, !(TGIN.L.filter(function(y){ return y.id===id; })[0] || {}).sh); break;
    case "tgitem": tgItem(id); break;
    case "tgiclose": TGI = null; closeCatPop(); break;
    case "tgview": tgView(id); break;
    case "tgfview": tgView(id, true); break;
    case "tgioff": tgItemOff(id); break;
    case "tgprof": TGS = null; closeCatPop(); if(typeof stClose==="function") stClose(true); pfoOpen(t.getAttribute("data-uid")); break;
  }
}
