/* ---------- Löschen im Chat wie auf Ferdinands Screenshots (19.12.2026, IMG_3528/IMG_3529) ----------
   Nachricht gedrückt halten › Löschen startet die Auswahl: Kreise links vor jeder Nachricht (gewählt = gefüllt mit Haken),
   oben rechts × beendet, unten eine Glasleiste mit Papierkorb und „N ausgewählt“. Der Papierkorb fragt als Bereich von unten
   „Nachricht löschen?“ (× rechts) mit den roten Zeilen „Für alle löschen“ (nur eigene Nachrichten) und „Für mich löschen“.
   Für mich = privat ausgeblendet (chcfg hide, wie bisher). Für alle = die eigene Nachricht wird zum Hinweis
   {from, at, del:true} (Inhalt weg, Fotos/Ton/PDF in Storage gelöscht) – Regeln erlauben dem Absender das Ändern seiner Nachricht. */
var CHSEL = null;   // {ids:{mid:true}, art:"del"|"fwd"|"alle"} solange die Auswahl läuft
/* Weiterleiten wie Ferdinands Screenshot IMG_3579 (20.12.2026): dieselbe Auswahl, Glasleiste mit Weiterleiten links, „N ausgewählt“ mittig, Teilen rechts.
   Löschen (IMG_3580): Papierkorb links, „N ausgewählt“ rechts. ⋯ › Nachrichten auswählen: Papierkorb · Zahl · Weiterleiten. In jeder Art ist der Hintergrund unscharf. */
var CHSELTR = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 6.5h16M9.5 6.5V4.8c0-.7.6-1.3 1.3-1.3h2.4c.7 0 1.3.6 1.3 1.3v1.7M6.2 6.5l.9 12.6c.1 1 .9 1.9 2 1.9h5.8c1.1 0 1.9-.9 2-1.9l.9-12.6M10 10.5v6.5M14 10.5v6.5\"/></svg>";
var CHSELFW = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M13.6 4.8 20.5 11l-6.9 6.2v-3.6c-4.6-.2-7.8 1.2-10.1 4.6.5-5.4 3.4-9.1 10.1-9.7z\"/></svg>";
var CHSELSH = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12 14.5V3M8 6.8 12 3l4 3.8M8.5 9.5H6.8c-.9 0-1.6.7-1.6 1.6v8.3c0 .9.7 1.6 1.6 1.6h10.4c.9 0 1.6-.7 1.6-1.6v-8.3c0-.9-.7-1.6-1.6-1.6h-1.7\"/></svg>";
var CHSELBAR = "<div class=\"ch-selbar\" id=\"chSelBar\" hidden></div>";
function chSelBarHTML(art){ var b = function(cls, act, lbl, svg){ return "<button type=\"button\" class=\"csb-b "+cls+"\" data-act=\""+act+"\" aria-label=\""+lbl+"\">"+svg+"</button>"; }, n = "<span class=\"csb-n\" aria-live=\"polite\">0 ausgewählt</span>";
  if(art==="fwd") return b("csb-fwd", "chselfwd", "Ausgewählte weiterleiten", CHSELFW)+n+b("csb-sh", "chselshare", "Ausgewählte teilen", CHSELSH);
  if(art==="alle") return b("csb-del", "chseldel", "Ausgewählte löschen", CHSELTR)+n+b("csb-fwd", "chselfwd", "Ausgewählte weiterleiten", CHSELFW);
  return b("csb-del", "chseldel", "Ausgewählte löschen", CHSELTR)+n; }
var CHSELCK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5.5 10.4l3 3 6-6.6\"/></svg>";
// wählbar: echte Nachrichten (keine wartenden/fehlgeschlagenen, keine Systemzeilen)
function chSelOk(m){ return !!(m && m.id && !m.sys && !m.pend && !m.fail) && (!CHSEL || CHSEL.art!=="fwd" || chFwdOk(m)); }
// weiterleitbar: Text, Ort, Tag, Foto/Album, Kontakt, PDF, Reise „nur ansehen“ (Sprachnachrichten, Abstimmungen, Einladungen und gelöschte nicht).
// Vorher gingen Kontakt, PDF und Reise als leere Nachricht raus (25.12.2026)
function chFwdOk(m){ return !!(m && !m.del && !m.vo && !m.poll && !m.eo && !(m.trip && m.trip.role!=="view") && (m.t || m.photo || m.place || m.day || (m.al && m.al.length) || m.ct || m.doc || m.trip)); }
function chSelWrap(m, row){ var ok = chSelOk(m), on = ok && CHSEL && CHSEL.ids[m.id];
  return "<div class=\"ch-selr"+(on ? " on" : "")+(ok ? "" : " na")+"\""+(ok ? " data-sel=\""+esc(m.id)+"\" role=\"checkbox\" aria-checked=\""+(on ? "true" : "false")+"\" aria-label=\"Nachricht auswählen\"" : "")+">"+
    "<span class=\"ch-sck\" aria-hidden=\"true\">"+(ok ? CHSELCK : "")+"</span>"+row+"</div>"; }
// Kreis auf die Mitte der Blase (ohne Haken/Reaktionen darunter, sonst säße er bei eigenen Nachrichten zu tief)
function chSelAlign(box){ [].forEach.call(box.querySelectorAll(".ch-selr"), function(r){ var m = r.querySelector(".ch-msg"), k = r.querySelector(".ch-sck"); if(!m || !k) return;
  var t = m.getBoundingClientRect().top, b = t; [].forEach.call(m.children, function(c){ if(c.classList.contains("ch-tm") && !c.classList.contains("ch-tmk") || c.classList.contains("ch-rxs") || c.classList.contains("ch-failt")) return; var cr = c.getBoundingClientRect(); if(cr.height) b = Math.max(b, cr.bottom); });
  k.style.marginTop = Math.max(0, (b - t - 26) / 2).toFixed(1)+"px"; }); }
// gewählte Nachrichten in Chat-Reihenfolge (so werden sie auch weitergeleitet)
function chSelIds(){ if(!CHSEL) return []; return chMsgs.filter(function(m){ return m.id && CHSEL.ids[m.id] && chSelOk(m); }).map(function(m){ return m.id; }); }
function chSelStart(id, art){ if(!chOpen) return; var i = $("chIn"); if(i && document.activeElement===i) try { i.blur(); } catch(e){}
  CHSEL = {ids:{}, art:art || "del"}; if(id && chSelOk(chMsgById(id))) CHSEL.ids[id] = true;
  var b = $("chSelBar"); if(b){ b.innerHTML = chSelBarHTML(CHSEL.art); b.className = "ch-selbar art-"+CHSEL.art; } chSelUi("selin"); }
function chSelEnd(){ if(!CHSEL) return; CHSEL = null; chSelUi("selout"); }
// Wechsel: nur die Kreise gleiten herein und fremde Blasen gleiten um ihre Breite mit (0,25 s), nichts springt in der Höhe
function chSelUi(fx){ var cv = document.querySelector("#chView .ch-conv"); if(cv){ cv.classList.toggle("sel", !!CHSEL); cv.classList.remove("selin", "selout"); void cv.offsetWidth; cv.classList.add(fx);
    clearTimeout(chSelUi.t); chSelUi.t = setTimeout(function(){ cv.classList.remove("selin", "selout"); }, 320); }
  renderChMsgs(false); chSelBar(); }
function chSelBar(){ var b = $("chSelBar"); if(!b) return; var n = chSelIds().length; b.hidden = !CHSEL; if(!CHSEL) return;
  if(!b.firstChild){ b.innerHTML = chSelBarHTML(CHSEL.art); b.className = "ch-selbar art-"+CHSEL.art; }
  b.querySelector(".csb-n").textContent = n+" ausgewählt"; [].forEach.call(b.querySelectorAll(".csb-b"), function(x){ x.disabled = !n; }); }
function chSelTog(row){ var id = row.getAttribute("data-sel"); if(!CHSEL || !id) return; var on = !CHSEL.ids[id]; if(on) CHSEL.ids[id] = true; else delete CHSEL.ids[id];
  row.classList.toggle("on", on); row.setAttribute("aria-checked", on ? "true" : "false"); chSelBar();
  try { if(on && navigator.vibrate) navigator.vibrate(6); } catch(x){} }
// Antippen in der Auswahl wählt nur aus (Fotos, Orte, Links öffnen nicht)
document.addEventListener("click", function(e){ if(!CHSEL || !e.target.closest) return; var box = e.target.closest("#chMsgs"); if(!box) return;
  e.preventDefault(); e.stopPropagation(); var r = e.target.closest(".ch-selr[data-sel]"); if(r) chSelTog(r); }, true);
document.addEventListener("keydown", function(e){ if(e.key==="Escape" && CHSEL && $("catPop").hidden){ e.stopPropagation(); chSelEnd(); } }, true);

/* Rückfrage als Bereich von unten (catPop › .pop-card mit .pop-head = Bereich von unten, BEWEGUNG.md Block 2) */
var CHDEL = null;   // {ids, dann}
function chDelAsk(ids, dann){ var me = acct.user && acct.user.uid, L = ids.map(chMsgById).filter(chSelOk); if(!L.length || !me) return;
  var all = !chGone(chPartner(chOpen)) && L.every(function(m){ return m.from===me && !m.del; });
  CHDEL = {ids:L.map(function(m){ return m.id; }), dann:dann || null};
  var t = L.length===1 ? "Nachricht löschen?" : L.length+" Nachrichten löschen?";
  var row = function(act, txt){ return "<button type=\"button\" class=\"ag-row chm-row chdl-row red\" data-act=\""+act+"\"><span>"+txt+"</span></button>"; };
  var cp = $("catPop"); cp.innerHTML = "<div class=\"pop-card chdl-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(t)+"\"><div class=\"pop-head chdl-head\"><h4>"+esc(t)+"</h4>"+
    "<button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"ag-grp chm-grp chdl-grp\">"+(all ? row("chdlall", "Für alle löschen") : "")+row("chdlme", "Für mich löschen")+"</div></div>";
  cp.hidden = false; }
function chDelGo(alle){ var o = CHDEL; CHDEL = null; closeCatPop(); if(!o) return;
  if(alle) chDelAll(o.ids); else chHide(o.ids);
  if(CHSEL){ CHSEL = null; chSelUi("selout"); }
  if(o.dann) o.dann(); }
// Für alle löschen: eigene Nachricht durch den Hinweis ersetzen (sofort sichtbar, Server danach), Dateien in Storage mitlöschen
function chDelAll(ids){ var me = acct.user && acct.user.uid, cid = chOpen, c = CH.byId[cid]; if(!me || !cid || !fbDb) return;
  var ref = fbDb.collection("chats").doc(cid), last = null;
  ids.forEach(function(id){ var m = chMsgById(id); if(!m || m.from!==me) return;
    var files = [].concat((m.al || []).filter(function(x){ return x && x.st; }).map(function(x){ return "chats/"+cid+"/img/"+x.id; }),
      m.vo && m.vo.st ? ["chats/"+cid+"/vo/"+m.vo.id] : [], m.doc && m.doc.id ? ["chats/"+cid+"/docs/"+m.doc.id] : [], m.eo && m.eo.id ? ["chats/"+cid+"/eo/"+m.eo.id] : []);
    var tomb = {from:me, at:m.at || 0, del:true}, old = Object.assign({}, m);
    Object.keys(m).forEach(function(k){ if(k!=="id") delete m[k]; }); Object.assign(m, tomb);
    chGelSet(cid, id);
    ref.collection("msgs").doc(id).set(tomb).then(function(){
      files.forEach(function(p){ var r = typeof spRef==="function" ? spRef(p) : null; if(r) window.rpStorage.deleteObject(r).catch(function(){}); });
    }, function(){ Object.assign(m, old); delete m.del; chGelSet(cid, id, true); renderChMsgs(false); toast("Löschen für alle fehlgeschlagen", false); });
    if(c && c.last && c.last.from===me && c.last.at===m.at) last = m;
    if(c && c.pin && c.pin.id===id){ c.pin = null; ref.update({pin:null}).catch(function(){}); }
    if(chRe && chRe.id===id){ chRe = null; renderChRe(); } });
  // war es die letzte Nachricht: Übersicht zeigt „Nachricht gelöscht“
  if(last){ var L0 = {t:"Nachricht gelöscht", from:me, at:last.at, place:"", ph:false}; c.last = L0; ref.update({last:L0}).catch(function(){}); }
  renderChMsgs(false); chMetaUpd(); }
function chDelBub(m, mine, tm){ return "<div class=\"ch-bub ch-delm\">"+ic("ban", "ii")+"<i>"+(mine ? "Du hast diese Nachricht gelöscht." : "Diese Nachricht wurde gelöscht.")+"</i>"+tm+"</div>"; }

/* ---------- Weiterleiten/Teilen aus der Auswahl (Ferdinand 20.12.2026, IMG_3579) ----------
   Weiterleiten fragt „Weiterleiten an“ (Bereich von unten): letzte Chats samt Gruppen und Reisechats, darunter die übrigen Freunde. Mehrere wählbar,
   gesendet wird mit dem Knopf unten (Ferdinand 25.12.2026, Messenger-Punkt 4). Alle gewählten Nachrichten gehen in Chat-Reihenfolge als neue
   Nachrichten (fwd:true) in jeden Ziel-Chat; Fotos und PDFs werden kopiert (Ort nur bei eigenen Fotos mit). Teilen gibt Text und Fotos ans System-Teilen. */
var CHSELF = null, CHFWMAX = 10;   // CHSELF = {cid: Quelle, L: [Nachrichten], sel: {Ziel-Chat: 1}, q}, solange „Weiterleiten an“ offen ist
function chSelFwd(){ var ids = chSelIds(); if(ids.length) chFwdOpen(ids.map(chMsgById).filter(chFwdOk)); }
function chFwdOpen(L){ if(!L.length) return; if(!chFwdZiele("").n){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  CHSELF = {cid:chOpen, L:L, sel:{}, q:""}; var cp = $("catPop");
  cp.innerHTML = "<div class=\"pop-card nc-card fw-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Weiterleiten\">"+buHead(L.length===1 ? "Weiterleiten an" : L.length+" Nachrichten weiterleiten an", "data-act=\"catclose\"")+
    "<div class=\"nc-top\">"+ncSearchHTML("fwQ", "", "Personen und Gruppen")+"</div><div class=\"nc-res\" id=\"fwRes\">"+chFwdRes()+"</div>"+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" id=\"fwGo\" data-act=\"chfwdgo\" disabled>Senden</button></div></div>";
  cp.hidden = false; }
// Ziele: Chats neueste zuerst (ohne Anfragen, Blockierte, gelöschte Konten), dann Freunde ohne Chat; q = Suche im Namen, bei Gruppen auch in den Mitgliedern
function chFwdZiele(q){ var me = acct.user && acct.user.uid, da = {}, C = [];
  CH.list.forEach(function(c){ var u = c.grp ? "" : chOther(c); if(!c.grp && (!u || isBlocked(u) || chGone(u))) return; da[c.id] = 1; if(typeof anRq==="function" && anRq(c)) return;
    var hit = !q || norm(chNm(c)).replace(/^@/, "").indexOf(q) > -1 || (c.grp && (c.members || []).some(function(x){ return x!==me && ncHit(x, q); })); if(hit) C.push(c); });
  C.sort(function(a, b){ return ((b.last || {}).at || b.at || 0) - ((a.last || {}).at || a.at || 0); });
  var F = ncSort(ncFriends().map(function(f){ return f.uid; }).filter(function(u){ return !da[chId(me, u)] && (!q || ncHit(u, q)); }));
  return {C:C, F:F, n:C.length + F.length}; }
function chFwdRes(){ var o = CHSELF, q = ncQ(o ? o.q : ""), Z = chFwdZiele(q), me = acct.user.uid;
  var row = function(cid, bild, name, sub){ var on = !!(o && o.sel[cid]); return "<button type=\"button\" class=\"nc-row"+(on ? " on" : "")+"\" data-act=\"chfwdpick\" data-cid=\""+esc(cid)+"\" aria-pressed=\""+on+"\">"+bild+
    "<span class=\"nc-t\"><b>"+esc(name)+"</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</span><span class=\"nc-ck\">"+(on ? CHGCK : "")+"</span></button>"; };
  var h = (Z.C.length ? ncLbl("Letzte Chats")+ncIsl(Z.C.map(function(c){ return c.grp ? row(c.id, chGrpAv(c, "ch-av sm nc-gpav"), chGrpName(c), (c.members || []).filter(function(u){ return u!==me; }).map(function(u){ return chName(u); }).join(", ")) : row(c.id, chAv(chOther(c), "nc-av"), chNm(c)); })) : "")+
    (Z.F.length ? ncLbl("Freunde")+ncIsl(Z.F.map(function(u){ return row(chId(me, u), chAv(u, "nc-av"), chName(u)); })) : "");
  return h || "<p class=\"nc-note\">Niemand mit diesem Namen gefunden.</p>"; }
function chFwdPick(cid, b){ var o = CHSELF; if(!o || !cid) return; var n = Object.keys(o.sel).length;
  if(o.sel[cid]) delete o.sel[cid]; else { if(n >= CHFWMAX){ toast("Höchstens "+CHFWMAX+" Chats auf einmal", false); return; } o.sel[cid] = 1; }
  // nur diese Zeile und der Knopf: Liste, Scrollstand und Tastatur bleiben
  var on = !!o.sel[cid]; n = Object.keys(o.sel).length; b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); b.querySelector(".nc-ck").innerHTML = on ? CHGCK : "";
  var g = $("fwGo"); g.disabled = !n; g.textContent = n > 1 ? "An "+n+" Chats senden" : "Senden"; }
document.addEventListener("input", function(e){ if(!CHSELF || !e.target || e.target.id!=="fwQ") return; CHSELF.q = e.target.value; var r = $("fwRes"); kbHold(e.target, function(){ r.innerHTML = chFwdRes(); }); r.closest(".nc-card").scrollTop = 0; });
document.addEventListener("mousedown", function(e){ var ae = document.activeElement; if(ae && ae.id==="fwQ" && e.target.closest && e.target.closest("[data-act=chfwdpick]")) e.preventDefault(); }, true);
// Inhalt einer Nachricht zum Weiterleiten (ohne Antwort-Zitat, Reaktionen, Lesestand)
function chFwdMsg(m, me, at){ var o = {from:me, t:m.t || "", at:at, fwd:true}; if(m.photo) o.photo = m.photo; if(m.place) o.place = m.place; if(m.day) o.day = m.day; if(m.ct) o.ct = m.ct; if(m.trip) o.trip = m.trip; return o; }
// In EINEN Chat: Fotos und PDFs zuerst hochladen (Storage, sonst Firestore wie beim Senden), dann alle Nachrichten in EINEM Schreibvorgang, Zeitstempel in Chat-Reihenfolge
function chFwdIn(cid, src, L){ if(!cid || !fbDb || !acct.user) return Promise.reject(new Error("offline")); var me = acct.user.uid, cref = fbDb.collection("chats").doc(cid), mref = cref.collection("msgs");
  L = L.filter(chFwdOk); if(!L.length) return Promise.reject(new Error("nichts zu senden"));
  var copy = function(m, x){ var key = "ca:"+src+":"+x.id, id = uid("al"), it = {id:id, th:x.th, w:x.w, h:x.h}; if(m.from===me && x.la!=null){ it.la = x.la; it.lo = x.lo; }
    return chAlDaten(key).then(function(d){ d = d || x.th; if(!d) throw new Error("Foto nicht verfügbar"); CHALF["ca:"+cid+":"+id] = d;
      var viaFs = function(){ delete it.st; return mref.doc(id).set({from:me, img:d}); };
      return typeof spOn==="function" && spOn() ? spPut("chats/"+cid+"/img/"+id, d2blob(d), {contentType:"image/jpeg", customMetadata:{by:me}}).then(function(){ it.st = 1; }, viaFs) : viaFs(); }).then(function(){ return it; }); };
  // PDF: Datei in den Ordner des anderen Chats kopieren (nur dessen Mitglieder dürfen sie dort lesen)
  var copyDoc = function(d){ var id = "d"+Date.now().toString(36)+Math.random().toString(36).slice(2, 8), r = cxDocRef(cid, id); if(!r) return Promise.reject(new Error("offline"));
    return chDocLoad(src, d).then(function(bl){ return window.rpStorage.uploadBytes(r, bl, {contentType:"application/pdf", customMetadata:{by:me}}); }).then(function(){ return {id:id, n:d.n, sz:d.sz}; }); };
  var DL = []; return Promise.all(L.map(function(m, i){ return m.doc ? copyDoc(m.doc).then(function(d){ DL[i] = d; }) : null; })).then(function(){ return Promise.all(L.map(function(m){ return m.al && m.al.length ? Promise.all(m.al.map(function(x){ return copy(m, x); })) : null; })); }).then(function(AL){
    var t0 = Date.now(), b = fbDb.batch(), last = null;   // erst nach dem Hochladen: sonst läge die Nachricht vor der Lesestelle der anderen
    L.forEach(function(m, i){ var at = t0 + i, o = chFwdMsg(m, me, at), pl = m.photo || m.day || m.place || m.trip || m.ct || DL[i]; if(DL[i]) o.doc = DL[i];
      last = {t:(m.t || "").slice(0, 140), from:me, at:at, place:pl ? chLastPl(pl) : "", ph:!!m.photo};
      if(AL[i]){ o.al = AL[i]; last.place = last.place || (AL[i].length===1 ? "Foto" : AL[i].length+" Fotos"); last.ph = true; }
      b.set(mref.doc(), o); });
    b.set(cref, chDocSet(cid, {at:last.at, last:last}), {merge:true});
    return b.commit(); }); }
// an alle gewählten nacheinander (nicht alle Fotos gleichzeitig hochladen); scheitert einer, gehen die übrigen trotzdem raus
function chFwdGo(){ var o = CHSELF; CHSELF = null; closeCatPop(); if(!o) return Promise.resolve(); var Z = Object.keys(o.sel), n = o.L.length, ab = []; if(!Z.length) return Promise.resolve();
  if(CHSEL) chSelEnd(); var nm = function(cid){ var c = CH.byId[cid]; return c ? chNm(c) : chName(chPartner(cid)); };
  return Z.reduce(function(p, cid){ return p.then(function(){ return chFwdIn(cid, o.cid, o.L).catch(function(){ ab.push(cid); }); }); }, Promise.resolve()).then(function(){
    var was = n===1 ? "An " : n+" Nachrichten an ";
    if(!ab.length) toast(was+(Z.length===1 ? nm(Z[0]) : Z.length+" Chats")+" weitergeleitet", false);
    else toast(ab.length===Z.length ? "Weiterleiten fehlgeschlagen" : "Nicht weitergeleitet an "+ab.map(nm).join(", "), false); }); }
// Teilen: Texte (Ort/Tag als Name) und Fotos als Dateien ans iOS-Teilen; ohne Teilen-Funktion in die Zwischenablage
function chSelShare(){ var ids = chSelIds(), cid = chOpen; if(!ids.length) return; var L = ids.map(chMsgById);
  var txt = L.map(function(m){ var pl = m.photo || m.day || m.place; return [m.t || "", pl ? chLastPl(pl) : ""].filter(Boolean).join("\n"); }).filter(Boolean).join("\n\n");
  var keys = []; L.forEach(function(m){ (m.al || []).forEach(function(x){ keys.push({k:"ca:"+cid+":"+x.id, th:x.th}); }); });
  var done = function(){ chSelEnd(); }, viaText = function(){
    if(navigator.share) return navigator.share({text:txt}).then(done, function(){});
    try { navigator.clipboard.writeText(txt).then(function(){ toast("Kopiert", false); done(); }, function(){ toast("Teilen nicht möglich", false); }); } catch(x){ toast("Teilen nicht möglich", false); } };
  if(!keys.length || !navigator.share || !navigator.canShare) return viaText();
  Promise.all(keys.map(function(x, i){ return chAlDaten(x.k).then(function(d){ d = d || x.th; return d ? new File([d2blob(d)], "yovamo-foto-"+(i+1)+".jpg", {type:"image/jpeg"}) : null; }); }))
  .then(function(F){ F = F.filter(Boolean); var o = {files:F}; if(txt) o.text = txt; if(!F.length || !navigator.canShare(o)) return viaText(); return navigator.share(o).then(done, function(){}); }); }
