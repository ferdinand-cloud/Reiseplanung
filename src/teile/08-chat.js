/* ---------- Chat mit Freunden (auch über Orte) ---------- */
var chNewOn = false, chNewQ = "", chMsgErr = false, chPage = false, chOpen = null, chDraft = null, chPickOn = false, chPickQ = "", chMsgs = [], chMsgUnsub = null, chStart = 0;
var CHPH = {}, CH = {list:[], byId:{}, got:false}, CHP = {}, CHPROF = {}, CHPL = {}, CHDY = {};
/* Nachrichten je Chat merken (CHMC): ein Chat geht erst auf, wenn sein Verlauf da ist – aus dem Speicher sofort, sonst nach dem Laden (höchstens 2,5 s) */
var CHMC = {}, CHPRE = {}, chPendId = null;
/* Lesekosten (Ferdinand 08.12.2026, Analyse Chat H2): geladen werden nur die letzten CHN Nachrichten; ältere beim Hochscrollen (chOlder),
   neue Nachrichten in nicht offenen Chats einzeln (chFresh) statt jedes Mal den ganzen Verlauf neu */
var CHN = 100, CHOLD = {}, chOldBusy = false;
function chMsgsCol(cid){ return fbDb.collection("chats").doc(cid).collection("msgs"); }
function chQ(cid){ return chMsgsCol(cid).orderBy("at").limitToLast(CHN); }
// Verlauf aus dem Fenster der letzten CHN (rows) mit schon geladenen älteren Nachrichten zusammenführen
// cache = Stand aus dem Gerätespeicher: kann unvollständig sein, sagt also nichts darüber, ob es ältere Nachrichten gibt.
// Mehr als CHN neue seit dem gemerkten Verlauf: dazwischen fehlten Nachrichten (Lücke) → Älteres verwerfen, chOlder holt es lückenlos nach
function chMerge(cid, rows, cache){ var f = rows[0], old = CHMC[cid] || [];
  if(cache && !f) return old;
  if(rows.length < CHN){ if(!cache) CHOLD[cid] = false; }
  else if(old.length){ var ol = old[old.length-1]; if((ol.at||0) < (f.at||0)){ old = []; delete CHOLD[cid]; } }
  return (f ? old.filter(function(m){ return (m.at||0) < (f.at||0); }) : []).concat(rows); }
// neue Nachricht in einem Chat, der gerade nicht offen ist: nur die neuen holen und an den gemerkten Verlauf hängen
function chFresh(cid){ var L = CHMC[cid]; if(!L || !fbDb) return; if(!L.length){ delete CHMC[cid]; return; } var last = L[L.length-1].at || 0;
  chMsgsCol(cid).orderBy("at").startAfter(last).limit(50).get().then(function(qs){ var cur = CHMC[cid]; if(!cur) return;
    if(qs.docs.length >= 50){ delete CHMC[cid]; return; }   // sehr viele neue: beim Öffnen frisch laden (keine Lücke)
    var have = {}; cur.forEach(function(m){ have[m.id] = 1; }); chRows(qs).forEach(function(m){ if(!have[m.id]) cur.push(m); }); }, function(){ delete CHMC[cid]; }); }
// ältere Nachrichten beim Hochscrollen an den Anfang (Analyse Chat M6)
function chOlder(){ var cid = chOpen; if(!cid || chNewOn || CHOLD[cid]===false || chOldBusy || !fbDb || !chMsgs.length || (chMsgs[0].at||0) <= chClrAt(CH.byId[cid])) return; chOldBusy = true;   // vor „Chat leeren“ liegt nichts Sichtbares
  var first = chMsgs[0], box = $("chMsgs"); if(box) box.classList.add("ch-oldld");
  chMsgsCol(cid).orderBy("at").endBefore(first.at || 0).limitToLast(CHN).get().then(function(qs){ chOldBusy = false; var b = $("chMsgs"); if(b) b.classList.remove("ch-oldld");
    var rows = chRows(qs); if(rows.length < CHN && !chAusCache(qs)) CHOLD[cid] = false; if(chOpen!==cid) return;
    var have = {}; chMsgs.forEach(function(m){ have[m.id] = 1; }); rows = rows.filter(function(m){ return !have[m.id]; }); if(!rows.length) return;
    chMsgs = CHMC[cid] = rows.concat(chMsgs); renderChMsgs(false); }, function(){ chOldBusy = false; var b = $("chMsgs"); if(b) b.classList.remove("ch-oldld"); }); }
document.addEventListener("scroll", function(e){ var b = e.target; if(b && b.id==="chMsgs" && b.scrollTop < 300) chOlder(); }, true);
function chAusCache(qs){ return !!(qs && qs.metadata && qs.metadata.fromCache); }
// Verlauf bis zu einer älteren, noch nicht geladenen Nachricht in einem Zug nachladen (Zitat, Fixiert, Stern, Hinweis); true = jetzt da
function chLoadTo(cid, id){ if(!cid || !fbDb || CHOLD[cid]===false || !chMsgs.length) return Promise.resolve(false); var first = chMsgs[0].at || 0;
  return chMsgsCol(cid).doc(id).get().then(function(d){ var at = d.exists && (d.data() || {}).at; if(!at || at > first || at <= chClrAt(CH.byId[cid])) return false;
    // dazu 30 davor, damit die Nachricht mittig stehen kann
    return Promise.all([chMsgsCol(cid).orderBy("at").endBefore(at).limitToLast(30).get(), chMsgsCol(cid).orderBy("at").startAt(at).endBefore(first).get()]).then(function(Q){ if(chOpen!==cid) return false;
      if(Q[0].docs.length < 30 && !chAusCache(Q[0])) CHOLD[cid] = false;
      var have = {}; chMsgs.forEach(function(m){ have[m.id] = 1; }); var rows = chRows(Q[0]).concat(chRows(Q[1])).filter(function(m){ return !have[m.id]; });
      chMsgs = CHMC[cid] = rows.concat(chMsgs); renderChMsgs(false); return !!chMsgById(id); }); }).catch(function(){ return false; }); }
function chRows(qs){ return qs.docs.map(function(d){ var m = d.data(); m.id = d.id; chNorm(m); chWartNeu(d, m); if(m.photo) CHPH[m.id] = m.photo; if(m.place) CHPL[m.id] = m.place; if(m.day) CHDY[m.id] = m.day; if(m.trip) CHTR[m.id] = m.trip; if(m.ct) CHCT[m.id] = m.ct; if(m.doc) CHDOC[m.id] = m.doc; return m; }); }
function chPre(cid){
  if(CHMC[cid] || !fbDb || !acct.user) return Promise.resolve(); if(CHPRE[cid]) return CHPRE[cid];
  return (CHPRE[cid] = new Promise(function(res){ var ok = false, fin = function(){ if(ok) return; ok = true; delete CHPRE[cid]; res(); };
    setTimeout(fin, 2500); chQ(cid).get().then(function(qs){ if(!CHMC[cid]){ var r = chRows(qs); if(r.length < CHN && !chAusCache(qs)) CHOLD[cid] = false; CHMC[cid] = r; } fin(); }, fin); }));
}
// Lade-Zeichen an der angetippten Chat-Zeile bzw. am Hinweis
function chLdMark(cid, on){ document.querySelectorAll("#chView [data-act=chopen]").forEach(function(b){ if(b.getAttribute("data-v")===cid) b.classList.toggle("ld", !!on); }); }
// Chat mit gelöschtem Konto: Verlauf bleibt lesbar, Schreiben geht nicht mehr
function chGone(u){ return !!(u && CHPROF[u] && CHPROF[u].deleted); }
function chId(a, b){ return [a, b].sort().join("_"); }
function chOther(c){ var me = acct.user && acct.user.uid; return (c.members||[]).filter(function(u){ return u!==me; })[0] || ""; }
function chName(u){ var f = FR.friends.filter(function(x){ return x.uid===u; })[0]; if(!f && u && !CHPROF[u]) chProf(u);
  var gn = ""; if(!f && !(CHPROF[u] && CHPROF[u].name)) CH.list.some(function(c){ return (gn = c.names && c.names[u]) ? true : false; });
  return (CHPROF[u] && CHPROF[u].name) || (f && f.name) || gn || "Freund"; }
// Profil (Name, Bild) der Person: live über pfWatch (08e-profil-live.js), nur solange sie angezeigt wird
function chProf(u){ if(!u || !fbDb) return; if(!CHPROF[u]) CHPROF[u] = {name:"", photo:""}; pfWatch(u); }
function chAv(u, cls){ var p = CHPROF[u], nm = chName(u); chProf(u);
  var da = " data-avu=\""+esc(u)+"\" data-avc=\""+esc(cls)+"\"";
  return p && p.photo ? "<img class=\""+cls+"\""+da+" src=\""+imgQ(p.photo)+"\" alt=\"\">" : "<span class=\""+cls+" init\""+da+" style=\"--avh:"+chHue(u)+"\">"+esc((nm[0]||"?").toUpperCase())+"</span>"; }
// Buchstaben-Kreis ohne Profilbild: je Person ein fester, gedämpfter Farbton
function chHue(u){ var h = 2166136261; String(u||"").split("").forEach(function(c){ h = Math.imul(h ^ c.charCodeAt(0), 16777619); }); return Math.round(((h >>> 0) % 997) * 137.508) % 360; }
function chTime(at, long){ if(!at) return ""; var d = new Date(at), n = new Date();
  if(d.toDateString()===n.toDateString()) return d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"});
  var y = new Date(n); y.setDate(n.getDate()-1); if(d.toDateString()===y.toDateString()) return "Gestern"+(long ? ", "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}) : "");
  return d.toLocaleDateString("de-DE", {day:"numeric", month:"short"})+(long ? ", "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}) : ""); }
function chUnread(c){ var me = acct.user && acct.user.uid, L = c.last || {}; if(chBlkLast(c)) return L.at > chMyRead(c) && chUnN(c) > 0;   // zuletzt schrieb ein Blockierter: nur zählen, was andere geschrieben haben
  return !!(L.at && L.from && L.from!==me && L.at > chMyRead(c)); }
var CHBN = -1;
function chBadge(){ var n = CH.list.filter(function(c){ return chUnread(c) && !chArc(c); }).length, b = $("chBadge"); if(n!==CHBN && CH.got){ if(CHBN > -1) bdgLog("B", CHBN+"→"+n+" "+CH.list.filter(chUnread).map(function(c){ return c.id.slice(0, 6); }).join(",")); CHBN = n; } if(b){ b.hidden = !n; b.textContent = n > 9 ? "9+" : n; } if(CH.got){ var U = CH.list.filter(function(c){ return chUnread(c) && !chMuted(c) && !chArc(c); }); pushAppBadge(U.length); pushBadgeSw(U.map(function(c){ return c.id; })); pushSweepSoon(); } }
/* Ein Firestore-Horcher ist nach einem Fehler tot und kommt nicht von selbst wieder: höchstens fünfmal mit wachsendem Abstand neu anmelden
   (15 s, 45 s, 2 min, 5 min, 5 min; Nachtprüfung 25.12.2026). Vorher standen Chat-Liste, Stumm/Ausgeblendet und Lesestellen bis zum Neuladen. */
var FBNEU = {};
function fbNeu(k, fn){ var u = acct.user && acct.user.uid, n = FBNEU[k] = (FBNEU[k] || 0) + 1; if(!u || n > 5) return;
  setTimeout(function(){ if(acct.user && acct.user.uid===u) fn(); }, Math.min(300000, 15000 * Math.pow(3, n - 1))); }
/* Horcher, der nach einem Fehler über fbNeu wiederkommt (31.12.2026): Kommentare, Freunde, eigenes Profil, private Reiseteile und der offene Chat blieben
   nach einer einzigen Ablehnung (Anmeldung abgelaufen, Regeln gerade getauscht) bis zum Neuladen stehen. k = Kennung für den Zähler, der erste Stand
   vom Server setzt ihn zurück. Gibt wie onSnapshot die Funktion zum Beenden zurück; danach kommt auch keine Wiederholung mehr. */
function fbHorch(k, q, da, bad){ var un = null, aus = false;
  (function an(){ if(aus) return;
    un = q.onSnapshot(function(s){ if(!(s && s.metadata && s.metadata.fromCache)) FBNEU[k] = 0; da(s); }, function(e){ un = null; if(aus) return; fbNeu(k, an); if(bad) bad(e); }); })();
  return function(){ aus = true; if(un) un(); un = null; }; }
/* Offener Chat gilt nur als gelesen, solange die App zu sehen ist (wie iPhone-App; Nachtprüfung 25.12.2026). Sonst bekam die andere Person blaue
   Haken und die eigene Zahl verschwand, obwohl niemand hingesehen hat. Beim Zurückkommen wird es nachgeholt. */
function chSeen(){ if(chPage && chOpen && document.visibilityState!=="hidden" && chUnread(CH.byId[chOpen] || {})) chMarkRead(chOpen); }
document.addEventListener("visibilitychange", chSeen);
// neu: nach einem Fehler neu anmelden, Liste bleibt dabei stehen
function chWatch(neu){
  if(!fbDb || !acct.user) return; var me = acct.user.uid; if(neu!==true) chStart = Date.now(); rdmeWatch(); cfgWatch(); presStart(); if(chUn){ chUn(); chUn = null; } if(neu!==true) CH = {list:[], byId:{}, got:false};
  if(!chUnReg){ chUnReg = true; frUnsub.push(function(){ if(chUn){ chUn(); chUn = null; } chUnReg = false; }); }
  chUn = (fbDb.collection("chats").where("members", "array-contains", me).onSnapshot(function(qs){
    var first = !CH.got;
    qs.docChanges().forEach(function(ch){
      var c = ch.doc.data(), L = c.last || {}; if(!first && ch.type!=="removed") chEvSeen(ch.doc.id, c, me);   // Reaktion/Stimme auf eigene Nachricht (08c-chat-hinweis.js)
      if(first || ch.type==="removed" || !L.at || L.from===me || L.at < chStart) return;
      if((CHTOAST[ch.doc.id]||0) < L.at) bdgLog("N", ch.doc.id.slice(0, 6)+(qs.metadata && qs.metadata.fromCache ? " cache" : ""));
      if(c.grp && isBlocked(L.from)) return;   // Blockierte in Gruppen: kein Hinweis (25.12.2026)
      if(chPage && chOpen===ch.doc.id) return; if(chArc(c) || (chMuted(c) && !erwNeu(c, L))) return;   // stumm: kein Hinweis, außer man wird mit @ erwähnt; archiviert: immer still (25.12.2026)
      if((CHTOAST[ch.doc.id]||0) >= L.at) return; CHTOAST[ch.doc.id] = L.at;   // Tippen, Reaktionen o. Ä. ändern den Chat, aber keine neue Nachricht
      chFresh(ch.doc.id); if(!ntOn("chat")) return;   // Einstellungen › Mitteilungen: Chat aus
      var cid0 = ch.doc.id; setTimeout(function(){ chBanShow(cid0, CH.byId[cid0] || Object.assign({id:cid0}, c), L); }, 200);   // Glas-Banner oben (08c-chat-hinweis.js)
    });
    CH.list = qs.docs.map(function(d){ var v = d.data(); v.id = d.id; return v; }).sort(function(a, b){ return (b.at||0) - (a.at||0); });
    CH.byId = {}; CH.list.forEach(function(c){ CH.byId[c.id] = c; }); CH.got = true;
    chSeen();
    rdMigrate(); rdDeliver(); rdMembersChanged(); chGrpAdmFix(); cfgMigrate();
    chBadge(); if(chPage && !chOpen) renderCh(); setTimeout(rcSyncAll, 0);
    qs.docChanges().forEach(function(ch){ if(ch.type==="removed") CHRAUS[ch.doc.id] = 1; else if(CHRAUS[ch.doc.id]){ delete CHRAUS[ch.doc.id]; chErrNeu(ch.doc.id); } });
    if(chPage && chOpen){ chMetaUpd(); chRausUpd(); }
  }, function(){ CH.got = true; chUn = null; chBadge(); fbNeu("chats", function(){ if(!chUn) chWatch(true); }); }));
}
var chUn = null, chUnReg = false, CHTOAST = {};
/* Aus der offenen Gruppe entfernt: Verlauf bleibt stehen, statt der Eingabe steht der Grund (wie iPhone); vorher tippte man weiter und bekam
   erst beim Senden „keine Berechtigung“ (25.12.2026) */
var CHRAUS = {};
function chBlkUpd(){ var cv = document.querySelector("#chView .ch-conv"), c = chOpen && CH.byId[chOpen]; if(cv) cv.classList.toggle("blk", !!(c && !c.grp && isBlocked(chOther(c)))); }   // selbst blockiert: Schreiben gesperrt, mit Grund (wie iPhone)
function chRausUpd(){ var cv = document.querySelector("#chView .ch-conv"), on = !!(chOpen && !chNewOn && CHRAUS[chOpen] && !CH.byId[chOpen]); if(!cv || cv.classList.contains("raus")===on) return;
  cv.classList.toggle("raus", on); if(on){ if(VR) vrStop(false); var i = $("chIn"); if(i && document.activeElement===i) i.blur(); chiClose(true); } }
/* Ziehen zum Aktualisieren (Chat-Liste und Gespräch) */
function chRefresh(){
  return new Promise(function(res){
    if(!acct.user || !fbDb){ res(); return; }
    if(chOpen){ var cid = chOpen;
      // nur den Verlauf neu holen – die gelesene Stelle bleibt stehen (kein Sprung zur neuesten Nachricht)
      var fin = false, done = function(){ if(!fin){ fin = true; res(); } }; setTimeout(done, 2500);
      chQ(cid).get({source:"server"}).then(function(qs){ if(chOpen===cid){ chMsgs = CHMC[cid] = chMerge(cid, chRows(qs)); chMsgErr = false; renderChMsgs(false); } done(); }, done);
      return; }
    // Übersicht kommt live (onSnapshot): nur neu verbinden, wenn die Verbindung fehlt. chWatch leert CH.list → Liste verschwand kurz und kam wieder (Zucken beim Ziehen, 09.12.)
    if(!chUn){ chWatch(CH.list.length > 0); renderCh(); }
    setTimeout(res, 300);
  });
}
// Herunterziehen zum Aktualisieren: gemeinsamer Kreisel ptrAdd (26-effekte.js, BEWEGUNG.md Block 6 Nr. 6)
function chStopAll(){ if(chMsgUnsub){ chMsgUnsub(); chMsgUnsub = null; } CH = {list:[], byId:{}, got:false}; CHMC = {}; CHPRE = {}; chPendId = null; chOpen = null; CHOLD = {}; CHFAIL = {}; CHPEND = {}; CHRAUS = {}; chLsPreAt = 0; chBadge(); }
function openChPage(cid, after, force){
  if(cid) pushClear(cid);
  // Chat mit unbekanntem Verlauf: erst laden, dann öffnen (kein leerer Chat, der sich danach füllt)
  // höchstens 2,5 s warten (chPre), danach öffnen, auch wenn der Verlauf noch fehlt – er kommt über chSubMsgs nach (sonst Endlosschleife, s. Fehlerprotokoll 07.12. v744)
  if(cid && !force && !CHMC[cid] && fbDb && acct.user){ chPendId = cid; chLdMark(cid, true);
    chPre(cid).then(function(){ chLdMark(cid, false); if(chPendId!==cid) return; chPendId = null; openChPage(cid, after, true); }); return; }
  chPendId = null; if(cid && CBN.cid===cid) chBanHide(); if(cid && CBN.cid2===cid) chBan2Hide();
  // Verlauf (Ferdinand 07.12.2026): Chat von außerhalb der Übersicht geöffnet → Zurück führt dorthin zurück, wo man herkam
  // Chat obenauf, auch wenn ein fremdes Profil oder die Konto-Seite offen ist (z. B. Tipp auf den Hinweis-Banner, Analyse Chat H1, Ferdinand 08.12.2026);
  // Zurück führt genau dorthin zurück
  var pv = $("pfoView"), ap = $("acctPop");
  if(cid && PFO && pv && !pv.hidden && !CHBK){ CHBK = {to:cid, uid:PFO.uid, prev:chPage && chOpen ? chOpen : null, info:!!CHI, pfo:PFO, html:pv.innerHTML, cls:pv.className, sc:pv.scrollTop};
    chiClose(true); pfoClose(true); }
  if(cid && !chPage && !CHBK) CHBK = pgFrom(cid);
  if(cid && ap && !ap.hidden){ var acs = ap.querySelector(":scope > .ag-pg, :scope > .ag-card");
    if(CHBK && CHBK.to===cid && CHBK.pg && !CHBK.acc){ CHBK.acc = {v:accView, stk:ACCSTK.slice(), sc:acs ? acs.scrollTop : 0}; CHBK.html = ""; }
    ap.classList.remove("acpg"); closeSettings(); }
  rspClose(true);
  chPage0(cid, force); if(after) after(); }
var chLsFx = false;   // Übersicht frisch geöffnet: Zeilen sanft nacheinander einblenden
function chPage0(cid, force){ closeMenus(); closeGsPage(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); if($("jPop") && !$("jPop").hidden) closeJPop(); chPage = true; $("chView").hidden = false; navActive(); if(cid) chOpenConv(cid, force); else { chCloseConv(); chLsQ = "";   /* Übersicht ohne Einblenden (Ferdinand 07.12.) */ renderCh(); } }
function closeChPage(){ CHBK = null; if(typeof CX!=="undefined" && CX.on) cxClose(true); if(!chPage) return; chPage = false; chCloseConv(); $("chView").hidden = true; chSideUpd(); presListSync(); closeJpMore(); navActive(); }
// Weit zurückgeblättert: beim nächsten Öffnen nur die neuesten (bzw. ab der ersten ungelesenen) behalten, Älteres lädt beim Hochscrollen nach.
// Sonst zeichnete der Chat bei jedem Öffnen und jeder Nachricht über tausend Blasen neu (Nachtprüfung 25.12.2026; iPhone: ChatLogik.beimOeffnen)
function chKurz(cid){ var L = CHMC[cid], c = CH.byId[cid]; if(!L || chOpen===cid || L.length <= CHN * 3) return;
  var n = L.length - CHN; if(c && chUnread(c)){ var ab = chMyRead(c), i = L.findIndex(function(m){ return (m.at || 0) > ab; }); if(i > -1) n = Math.min(n, Math.max(0, i - 10)); }
  if(n > 0){ CHMC[cid] = L.slice(n); delete CHOLD[cid]; } }
function chOpenConv(cid, force){
  chKurz(cid);
  if(!force && !CHMC[cid] && fbDb && acct.user){ if(chPendId===cid) return; chPendId = cid; chLdMark(cid, true);
    chPre(cid).then(function(){ chLdMark(cid, false); if(chPendId!==cid || !chPage) return; chPendId = null; chOpenConv(cid, true); }); return; }
  chPendId = null; if(CHBK && CHBK.to!==cid) CHBK = null; var bkIn = !!(CHBK && CHBK.to===cid && chOpen!==cid && !reduceMotion && !chWide()); chiClose(true); chsEnd(true);
  if(chMsgUnsub){ chMsgUnsub(); chMsgUnsub = null; }
  var cv = $("chView"); CHRET.sc = cv && chPage && !chOpen && !cv.classList.contains("conv") ? cv.scrollTop : CHRET.sc;
  // eigener Verlaufseintrag: Safaris Zurück (auch Wischen vom linken Rand) führt so genau zur Chat-Übersicht
  try { if(history.state && (history.state.rpch || history.state.rpx)) history.replaceState({rpch:cid}, ""); else history.pushState({rpch:cid}, ""); } catch(e){}
  // „Neue Nachrichten“: Trennlinie über der ersten ungelesenen fremden Nachricht, beim Öffnen dorthin springen
  var c0 = CH.byId[cid], me0 = acct.user && acct.user.uid; chNewMk = c0 && chUnread(c0) ? {cid:cid, at:chMyRead(c0), jump:true} : null;
  var fromList = !!(cv && chPage && !chOpen && !chNewOn && !cv.classList.contains("conv") && !reduceMotion && !chWide()), under = null;
  if(fromList){ under = document.createElement("div"); under.className = "ch-under ch-slund"; under.setAttribute("aria-hidden", "true"); under.innerHTML = chListHTML(); under.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); chUDim(under); }
  chNewOn = false; chNewQ = ""; CHSEL = null; chOpen = cid; chMsgs = (CHMC[cid] || []).slice(); chMsgErr = false; chPickOn = false; chRe = null; rdOthersWatch(cid); renderCh(true); chDrLoad(cid); presWatch();
  // Chat schiebt sich von rechts herein, die Übersicht bleibt darunter stehen (Ferdinand 07.12.2026)
  // aus dem Profil: der Chat schiebt sich über das Profil herein
  if(bkIn && !under && cv && cv.classList.contains("conv")){ chOpen = cid; under = chUnder(); under.classList.add("ch-slund"); cv.insertBefore(under, cv.firstChild); if(under.__pg) under.__pg.scrollTop = CHBK.sc || 0;
    var cvb = cv.querySelector(".ch-conv"), ub = under; if(cvb){ cvb.classList.add("ch-slin"); setTimeout(function(){ cvb.classList.remove("ch-slin"); ub.remove(); }, 540); } else ub.remove(); under = null; }
  if(under && cv.classList.contains("conv")){ var cvn = cv.querySelector(".ch-conv"); cv.insertBefore(under, cv.firstChild); under.scrollTop = CHRET.sc || 0; chTopCopy(under);
    if(cvn){ cvn.classList.add("ch-slin"); setTimeout(function(){ cvn.classList.remove("ch-slin"); under.remove(); }, 540); } else under.remove(); }
  chSubMsgs(cid);
}
function chSubMsgs(cid){
  var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  chMsgUnsub = fbHorch("msgs:"+cid, chQ(cid), function(qs){
    var L0 = chMsgs[chMsgs.length-1], had = chMsgs.length;
    chMsgs = CHMC[cid] = chMerge(cid, chRows(qs), chAusCache(qs)); chMsgErr = false; var L1 = chMsgs[chMsgs.length-1];
    // nach unten nur bei eigener neuer Nachricht oder beim ersten Verlauf; sonst nur, wenn man schon unten war
    if(chOpen===cid && L1 && L1.from===me && (!L0 || L1.id!==L0.id) && had) chNewMk = null;   // selbst geantwortet: Trennlinie weg
    if(chOpen===cid){ renderChMsgs(!had || (L1 && L1.from===me && (!L0 || L1.id!==L0.id)) ? true : undefined); chSeen(); }
  }, function(){ chMsgErr = true;   /* Verlauf bleibt stehen */ if(chOpen===cid) renderChMsgs(); });
}
// Treffer aus der Suche: Chat öffnen und zur gefundenen Nachricht springen (sie leuchtet kurz auf)
function chOpenAt(cid, mid){ chOpenConv(cid); var n = 0;
  (function w(){ var b = $("chMsgs"); if(chOpen===cid && b && b.querySelector(".ch-msg[data-mid=\""+mid+"\"]")){ setTimeout(function(){ if(chOpen===cid) chReJump(mid); }, 120); return; }
    if(chPage && ++n < 40) setTimeout(w, 100); })(); }
function chCloseConv(){ chiClose(true); chsEnd(true); chPendId = null; chTypStop(); if(VR) vrStop(false); vpStop(); if(chMsgUnsub){ chMsgUnsub(); chMsgUnsub = null; } /* Kein history.back(): das ließ einen Vorwärts-Eintrag {rpch} stehen – Safaris Wischen von rechts (Vorwärts) zeigte dann irgendwo in der App
     wieder den letzten Chat (Ferdinand 08.12.2026). Eintrag wird stattdessen umgeschrieben und beim nächsten Chat wiederverwendet. */
  if((chOpen || chNewOn) && !chPopping && history.state && history.state.rpch){ try { history.replaceState({rpx:1}, ""); } catch(e){} } chOpen = null; CHSEL = null; chNewOn = false; chNewQ = ""; chMsgs = []; chPickOn = false; chRe = null; rdOthersWatch(null); presWatch(); chActClose(true); chVV(); }
function chWith(u){ var me = acct.user && acct.user.uid; if(!me || !u) return null; return chId(me, u); }
function chMatch(pl){ var out = null; Object.keys(S.trips).some(function(tid){ var t = S.trips[tid]; if(t.ziel) return false; return Object.keys(t.places||{}).some(function(pid){ var p = t.places[pid]; if(p && !p.of && hasLoc(p) && dist(p, pl) < 120 && (p.n||"").toLowerCase().slice(0, 6)===(pl.n||"").toLowerCase().slice(0, 6)){ out = {tid:tid, pid:pid}; return true; } return false; }); }); return out; }
function chPhotoCard(ph, key, draft){
  var A = function(act){ return draft ? "" : " data-act=\""+act+"\" data-k=\""+key+"\" role=\"button\" tabindex=\"0\""; };
  return "<div class=\"ch-phc"+(draft?" dr":"")+"\">"+(ph.th ? "<img src=\""+imgQ(ph.th)+"\" alt=\"Foto ansehen\""+A("chphfull")+">" : ph.ph && !draft ? "<img class=\"ch-phlz\" data-ph=\""+esc(ph.ph)+"\" alt=\"Foto ansehen\""+A("chphfull")+">" : "<div class=\"ch-phph\""+A("chphfull")+">"+ic("camera", "ii")+"</div>")+
    "<div class=\"ch-phcap\""+A("chphopen")+"><span class=\"cic\" style=\"--cc:"+catCol(ph.c)+"\">"+icon(ph.c)+"</span><span><b>"+esc(ph.n||"Foto")+"</b><small>"+esc(ph.trip||"")+"</small></span>"+(draft ? "" : "<span class=\"ch-phgo\">"+MAPGO+"</span>")+"</div></div>";
}
function chPhotoFrom(ph){
  var tid = S.cur, t = T(), pid = phPlace(ph), p = pid && t.places[pid]; if(!p) return Promise.resolve(null);
  var o = {ph:ph, pid:pid, gid:gidFor(tid), n:p.n, c:p.c, trip:t.name||""};
  return recThumb(ph).then(function(th){ if(th) o.th = th; return o; }, function(){ return o; });
}
/* Freunde-Auswahl im Pop-up: Suchzeile oben, bleibt beim Scrollen sichtbar */
/* ---------- Freunde nach Tipps fragen: Nachricht im Chat an ausgewählte Freunde, Antworten (Orte) lassen sich im Chat direkt merken ---------- */
var ASK = null;
function chSendText(u, txt){
  var me = acct.user.uid, cid = chId(me, u), now = Date.now(), names = {}, read = {};
  names[me] = (PROF && PROF.name) || ""; names[u] = chName(u); read[me] = now;
  var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
  b.set(cref, {members:[me, u].sort(), names:names, at:now, last:{t:txt.slice(0, 140), from:me, at:now, place:"", ph:false}}, {merge:true});
  b.set(cref.collection("msgs").doc(), {from:me, t:txt, at:now});
  return b.commit();
}
function openAsk(name, zid){
  if(!acct.user){ toast("Melde dich an, um Freunde zu fragen", false); return; }
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  ASK = {name:name, zid:zid || "", sel:{}, grp:{}, aud:"all", q:"", txt:"Ich plane gerade „"+name+"“ – hast du Tipps für mich? Schick mir gern Orte hier im Chat, ich merke sie mir direkt. 🙏"};
  renderAsk(true);
}
/* „Tipps holen“ als Bereich von unten im Aufbau von „Reise ankündigen“ Entwurf B (Ferdinand 08.12.2026, Bild reise-seite/4+5):
   Zielkarte mit Titelbild, Nachricht, runde Knöpfe Alle Freunde · Gruppen · Auswahl, blauer Hauptknopf unten.
   Fährt ganz von unten ein (shIn/srup, Feder), deckend wie „Neue Reise“, wegwischbar (WEG in 15c-wegwischen.js) */
function askEl(){ var el = $("askPop"); if(!el){ el = document.createElement("div"); el.id = "askPop"; el.className = "acctpop trippop askpop"; el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", function(e){ if(e.target===el) askClose(); });
    el.addEventListener("input", function(e){ var t = e.target; if(!ASK || !t) return; if(t.id==="askT") ASK.txt = t.value; else if(t.id==="askQ"){ ASK.q = t.value; askFilter(); } }); } return el; }
function askClose(){ var el = $("askPop"); ASK = null; if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
function askFr(){ return FR.friends.filter(function(f){ return f.uid; }); }
function askGroups(){ var ok = {}; askFr().forEach(function(f){ ok[f.uid] = 1; });
  return FG.map(function(g){ return {g:g, u:g.m.filter(function(u){ return ok[u]; })}; }).filter(function(x){ return x.u.length; }); }
// Empfänger je nach Knopf: alle Freunde, Mitglieder der gewählten Gruppen oder einzeln gewählte Freunde
function askRcp(){ if(!ASK) return []; var r = {};
  if(ASK.aud==="all") askFr().forEach(function(f){ r[f.uid] = 1; });
  else if(ASK.aud==="grp") askGroups().forEach(function(x){ if(ASK.grp[x.g.id]) x.u.forEach(function(u){ r[u] = 1; }); });
  else Object.keys(ASK.sel).forEach(function(u){ r[u] = 1; });
  return Object.keys(r); }
function askFilter(){ var el = $("askPop"), q = norm((ASK && ASK.q || "").trim().replace(/^@/, "")); if(!el) return;
  el.querySelectorAll(".ak-li[data-n]").forEach(function(r){ r.hidden = !!q && r.getAttribute("data-n").indexOf(q) < 0; }); }
function askHTML(){
  var A = ASK, z = A.zid && S.trips[A.zid], cov = z ? tripCover(A.zid) : null, n = askRcp().length, gs = askGroups();
  var npl = z ? zOpenPl(A.zid).length : 0;
  var h = shHead(shBtn("askclose"), "Tipps holen", "", "<span class=\"sh-sp\"></span>");
  h += "<div class=\"ak-b\"><div class=\"ak-hero\">"+(cov ? "<span class=\"ak-im\"><img data-ph=\""+cov+"\" alt=\"\"></span>" : "<span class=\"ak-im ak-ini\" style=\"--cc:"+(z ? tripColor(A.zid) : "var(--accent)")+"\">"+esc(tripInitials(A.name))+"</span>")+
    "<span class=\"ak-ht\"><b>"+esc(A.name)+"</b>"+(z ? "<small>Ziel · "+npl+(npl===1 ? " Ort" : " Orte")+" gemerkt</small>" : "")+"<small>Antworten kommen in den Chat</small></span></div>";
  h += "<div class=\"ak-lb\">Nachricht</div><textarea id=\"askT\" rows=\"3\" maxlength=\"1000\" aria-label=\"Nachricht\">"+esc(A.txt)+"</textarea>";
  var rb = function(v, ico, t){ return "<button type=\"button\" class=\"ak-rb"+(A.aud===v ? " on" : "")+"\" role=\"radio\" aria-checked=\""+(A.aud===v)+"\" data-act=\"askaud\" data-v=\""+v+"\"><span>"+ic(ico)+"</span>"+t+"</button>"; };
  h += "<div class=\"ak-lb\">Wen fragen</div><div class=\"ak-rbs\" role=\"radiogroup\" aria-label=\"Wen fragen\">"+rb("all", "friends", "Alle Freunde")+(gs.length ? rb("grp", "group", "Gruppen") : "")+rb("sel", "useradd", "Auswahl")+"</div>";
  var ck = function(on){ return "<span class=\"ak-ck"+(on ? " on" : "")+"\" aria-hidden=\"true\">"+(on ? ic("ok") : "")+"</span>"; };
  if(A.aud==="grp") h += "<div class=\"ak-lst\">"+gs.map(function(x){ var on = !!A.grp[x.g.id];
      return "<button type=\"button\" class=\"ak-li\" data-act=\"askgrp\" data-g=\""+esc(x.g.id)+"\" aria-pressed=\""+on+"\"><span class=\"ak-av g\">"+ic("group")+"</span><b>"+esc(x.g.n)+"<small>"+x.u.length+(x.u.length===1 ? " Freund" : " Freunde")+"</small></b>"+ck(on)+"</button>"; }).join("")+"</div>";
  if(A.aud==="sel"){
    h += "<label class=\"ak-q\">"+FRSICO+"<input id=\"askQ\" type=\"search\" value=\""+esc(A.q)+"\" placeholder=\"Freunde suchen\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\" aria-label=\"Freunde suchen\"></label>";
    h += "<div class=\"ak-lst\">"+askFr().map(function(f){ return {uid:f.uid, n:chName(f.uid)}; }).sort(function(a, b){ return a.n.localeCompare(b.n); }).map(function(f){ var on = !!A.sel[f.uid];
      return "<button type=\"button\" class=\"ak-li\" data-act=\"askpick\" data-uid=\""+esc(f.uid)+"\" data-n=\""+esc(norm(f.n.replace(/^@/, "")))+"\" aria-pressed=\""+on+"\"><span class=\"ak-av\">"+esc((f.n.replace(/^@/, "")[0] || "?").toUpperCase())+"</span><b>"+esc(f.n)+"</b>"+ck(on)+"</button>"; }).join("")+"</div>";
  }
  h += "<button type=\"button\" class=\"an-main ak-main\" data-act=\"asksend\""+(n ? "" : " disabled")+">"+ic("send")+"<span>"+(n ? "An "+n+(n===1 ? " Freund" : " Freunde")+" senden" : A.aud==="grp" ? "Gruppe wählen" : "Freunde wählen")+"</span></button>";
  h += "<p class=\"note an-end\">Geht als Chatnachricht an jeden einzeln · Tipps siehst nur du</p></div>";
  return h;
}
function renderAsk(first){
  if(!ASK) return; var el = askEl(), card = el.querySelector(".ag-card"), st = card && !first ? card.scrollTop : 0, ae = document.activeElement, kf = !first && ae && ae.id && el.contains(ae) ? ae.id : "";
  var h = askHTML();
  if(card && !first) card.innerHTML = h; // Karte bleibt stehen → kein erneutes Einfahren beim Auswählen
  else el.innerHTML = "<div class=\"ag-card sh-card ask-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Freunde nach Tipps fragen\">"+h+"</div>";
  var was = !el.hidden; el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass"); if(!was) shIn(el);
  fillPhotos(el); askFilter();
  var c2 = el.querySelector(".ag-card"); if(c2) c2.scrollTop = st;
  if(kf && $(kf)) try { $(kf).focus({preventScroll:true}); } catch(e){}
}
function askKeep(){ var t = $("askT"); if(t && ASK) ASK.txt = t.value; }
function askSend(){
  askKeep(); if(!ASK || !fbDb || !acct.user) return; var us = askRcp(), txt = ASK.txt.trim().slice(0, 1000); if(!us.length || !txt) return;
  askClose(); var n = us.length;
  Promise.all(us.map(function(u){ return chSendText(u, txt).then(function(){ return 1; }, function(){ return 0; }); })).then(function(r){
    var ok = r.reduce(function(a, b){ return a + b; }, 0);
    toast(ok===n ? "Frage an "+n+(n===1 ? " Freund" : " Freunde")+" geschickt – Antworten kommen im Chat" : "Nur "+ok+" von "+n+" Nachrichten gesendet", false); });
  ASK = null;
}
/* Freunde per Suche auswählen (auch bei Hunderten Freunden): Suchfeld, Treffer antippen. Kandidaten je Feld in FRS[key] */
var FRS = {}, FRSICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"9\" cy=\"9\" r=\"5.5\"/><path d=\"M13.2 13.2L17 17\"/></svg>",
  FRSADD = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M10 4.5v11M4.5 10h11\"/></svg>";
// key: Name des Felds · cand: Freunde · act: Aktion beim Antippen · attrs: weitere data-Attribute · sel: ausgewählte uids (Häkchen)
function frSearchHTML(key, cand, act, attrs, sel, big){
  var o = FRS[key] = Object.assign(FRS[key] || {q:""}, {cand:cand, act:act, attrs:attrs || "", sel:sel || null, big:!!big});
  if(!FR.friends.length) return "<p class=\"note zhint\">Noch keine Freunde. Schick eine Freundschaftsanfrage über die Suche.</p>";
  return "<div class=\"frs\" data-frs=\""+key+"\"><label class=\"frs-q\">"+FRSICO+"<input type=\"search\" class=\"frs-in\" data-frs=\""+key+"\" value=\""+esc(o.q)+"\" placeholder=\"Freunde suchen ("+FR.friends.length+")\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label><div class=\"frs-res\">"+frSearchRes(key)+"</div></div>";
}
function frSearchRes(key){
  var o = FRS[key]; if(!o) return ""; var q = norm(o.q.trim().replace(/^@/, ""));
  if(!q && !o.big) return "";
  if(!o.cand.length) return "<p class=\"note frs-none\">"+(o.big && FRSP && FRSP.empty || "Keine Freunde mehr zum Hinzufügen.")+"</p>";
  var hit = o.cand.filter(function(f){ return norm(f.name||"").indexOf(q) > -1 || (f.email && f.email.toLowerCase().indexOf(q) === 0); });
  if(!hit.length) return "<p class=\"note frs-none\">Kein Freund mit diesem Namen.</p>";
  hit.sort(function(a, b){ var x = norm(a.name||"").indexOf(q), y = norm(b.name||"").indexOf(q); return (x===0 ? 0 : 1) - (y===0 ? 0 : 1) || String(a.name).localeCompare(b.name); });
  return "<div class=\""+(o.big ? "frs-big" : "frs-dd")+"\" role=\"listbox\">"+hit.map(function(f){ var on = o.sel && o.sel[f.uid];
    return "<button type=\"button\" class=\"frs-row"+(on ? " on" : "")+"\" data-act=\""+o.act+"\" data-uid=\""+esc(f.uid||"")+"\" data-mail=\""+esc(f.email||"")+"\" data-name=\""+esc(f.name||"")+"\""+o.attrs+" aria-pressed=\""+!!on+"\">"+(f.uid ? chAv(f.uid, "frs-av") : "<span class=\"frs-av\">"+esc((f.name||"?")[0].toUpperCase())+"</span>")+"<b>"+esc(f.name)+"</b>"+(o.ck ? "<span class=\"chg-ck\">"+(on ? CHGCK : "")+"</span>" : "<span class=\"frs-add\">"+(on ? "✓" : FRSADD)+"</span>")+"</button>"; }).join("")+
    "</div>";
}
document.addEventListener("input", function(e){ var q = e.target; if(!q.classList || !q.classList.contains("frs-in")) return;
  var k = q.getAttribute("data-frs"), o = FRS[k]; if(!o) return; o.q = q.value; var r = q.closest(".frs").querySelector(".frs-res"); if(r) kbHold(q, function(){ r.innerHTML = frSearchRes(k); }); });
function frSearchDone(key){ if(FRS[key]) FRS[key].q = ""; }
/* Freunde hinzufügen als eigenes Fenster: Suchfeld oben, darunter alle Treffer in einem hohen, scrollbaren Bereich.
   build() liefert jeweils aktuelle Kandidaten, damit Eingeladene nach dem Antippen verschwinden */
var FRSP = null;
function frsPopBtn(label, act, attrs){ return "<button type=\"button\" class=\"frs-open\" data-act=\""+act+"\""+(attrs||"")+">"+
  "<span class=\"frs-oic\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"7\" r=\"3\"/><path d=\"M2.8 16c.6-2.8 2.7-4.3 5.2-4.3s4.6 1.5 5.2 4.3M15.5 6.5v5M13 9h5\"/></svg></span><b>"+label+"</b><em class=\"chev\">›</em></button>"; }
function frsPopOpen(title, key, build, empty){ FRSP = {title:title, key:key, build:build, empty:empty||""}; if(FRS[key]) FRS[key].q = ""; frsPopRender(true); }
function frsPopRender(first){
  if(!FRSP) return; var b = FRSP.build(), cp = $("catPop");
  if(!first && (cp.hidden || !cp.querySelector(".frs-pop"))){ FRSP = null; return; }
  var res = cp.querySelector(".frs-big"), st = res && !first ? res.scrollTop : 0, ae = document.activeElement, kf = !first && ae && ae.classList && ae.classList.contains("frs-in");
  var h = "<div class=\"pop-card frs-pop\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(FRSP.title)+"\"><div class=\"pop-head\"><h4>"+esc(FRSP.title)+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    fgQuickHTML(b.cand, "fginv", null)+frSearchHTML(FRSP.key, b.cand, b.act, b.attrs, null, true)+"</div>";
  cp.innerHTML = h; cp.hidden = false;
  var r2 = cp.querySelector(".frs-big"); if(r2) r2.scrollTop = st;
  if(kf){ var i = cp.querySelector(".frs-in"); if(i) i.focus(); }
}
function frPickHead(title, ph, none){ ph = ph || "Freunde suchen"; return "<div class=\"frp-h\"><div class=\"dc-dh\">"+title+"</div><input type=\"search\" class=\"frp-q\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" data-none=\""+(none || "Keine Freunde gefunden")+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\"></div>"; }
document.addEventListener("input", function(e){ var q = e.target; if(!q.classList || !q.classList.contains("frp-q")) return;
  var m = q.closest(".jpmenu") || q.closest(".scpop"), v = q.value.trim().replace(/^@/, "").toLowerCase(), n = 0; if(!m) return; if(m.querySelector(".sc-list")) m = m.querySelector(".sc-list");
  m.querySelectorAll("[data-frn]").forEach(function(b){ var on = !v || b.getAttribute("data-frn").indexOf(v) > -1; b.hidden = !on; if(on) n++; });
  var e0 = m.querySelector(".frp-none"); if(!n){ if(!e0){ e0 = document.createElement("p"); e0.className = "frp-none"; e0.textContent = q.getAttribute("data-none") || "Keine Freunde gefunden"; m.appendChild(e0); } } else if(e0) e0.remove(); });
function chPhSendMenu(ph, btn){
  if(!acct.user){ toast("Melde dich an, um Fotos zu schicken", false); return; }
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover("ph", btn, frPickHead("Foto im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"chphto\" data-uid=\""+esc(f.uid)+"\" data-ph=\""+esc(ph)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(chName(f.uid))+"</span></button>"; }).join(""), "chph");
}
function chPhSendTo(u, ph){
  closeJpMore(); var cid = chWith(u); if(!cid) return;
  chPhotoFrom(ph).then(function(o){ if(!o){ toast("Foto nicht gefunden", false); return; } pvHide(); openChPage(cid, function(){ chDraft = o; renderChDraft(); setTimeout(function(){ var i = $("chIn"); if(i) i.focus(); }, 80); }); });
}
function chPhFull(key){ chPhOpen(key, true); }
/* Geteiltes Foto einer Reise zuordnen: zuerst die Reise aus der Nachricht (Ort über Kennung, Foto oder Namen),
   dann alle eigenen und geteilten Reisen über das Foto selbst (Foto-Kennungen sind eindeutig),
   zuletzt über die Orts-Kennung – in einer anderen Reise aber nur, wenn auch der Name passt.
   Orts-Kennungen sind nicht überall eindeutig (z. B. a01 … aus der alten New-York-Vorlage in vielen Konten);
   vorher gewann die gleiche Kennung in der gerade offenen Reise vor dem Foto → fremder Ort in falscher Reise (10.12.2026) */
function chFindPh(o){
  var ids = Object.keys(S.trips), own = function(id){ return id===o.gid || gidFor(id)===o.gid; }, seen = {},
      order = ids.filter(own).concat([S.cur], ids).filter(function(id){ if(!id || seen[id] || !S.trips[id] || !S.trips[id].places) return false; seen[id] = 1; return true; }),
      byPh = function(t){ var r = ""; if(o.ph) Object.keys(t.photos||{}).forEach(function(k){ if(!r && (t.photos[k]||[]).indexOf(o.ph) > -1 && t.places[k]) r = k; }); return r; },
      byN = function(t){ var r = ""; if(o.n) Object.keys(t.places).forEach(function(k){ var p = t.places[k]; if(!r && p && !p.of && norm(p.n||"")===norm(o.n)) r = k; }); return r; },
      i, id, t, pid;
  for(i = 0; i < order.length; i++){ id = order[i]; t = S.trips[id]; if(!own(id)) continue;
    pid = (o.pid && t.places[o.pid] ? o.pid : "") || byPh(t) || byN(t); if(pid) return {tid:id, pid:pid}; }
  for(i = 0; i < order.length; i++){ id = order[i]; t = S.trips[id]; pid = byPh(t); if(pid) return {tid:id, pid:pid}; }
  for(i = 0; i < order.length; i++){ id = order[i]; t = S.trips[id]; var p = o.pid && t.places[o.pid];
    if(p && o.n && norm(p.n||"")===norm(o.n)) return {tid:id, pid:o.pid}; }
  return null;
}
function chPhOpen(key, full){
  var o = CHPH[key]; if(!o) return;
  var f = chFindPh(o), tid = f && f.tid, acc = !!f;
  if(f) o = Object.assign({}, o, {pid:f.pid});
  if(acc && !full){
    closeChPage();
    if(tid!==S.cur){ grpSel = ""; S.cur = tid; save(); tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); }
    var dk = dayOf(o.pid); if(dk) cur = dk; tab = dk ? "day" : "wish"; renderAll(); select(o.pid); revealPoint(P(o.pid), 16, true);
    return;
  }
  if(!full){ toast("Den Ort gibt es in keiner deiner Reisen (mehr) – das Foto kannst du trotzdem ansehen.", false); return; }
  chGal([o.ph], 0, o);
}
/* Foto-Ansicht im Chat (Vollbild): ein Foto oder die Galerie eines Orts. Wie in Apple Fotos folgt das Bild beim Wischen nach
   links/rechts dem Finger (Nachbarfoto schon sichtbar) und rastet mit Schwung ein; nach unten ziehen schließt.
   Im DOM liegen nur drei Fotos (vorheriges, aktuelles, nächstes). Fotos lädt phGet – was der Empfänger nicht sehen darf
   (privat, nicht freigegeben), liefern die Firestore-Regeln nicht aus; solche Fotos fallen aus der Galerie heraus.
   o: {n, trip, th = Vorschaubild als Platzhalter, thPh = Foto, zu dem das Vorschaubild gehört} */
var CHGAL = null;
function chGal(list, i, o){
  var el = $("chPhView"); if(!el){ el = document.createElement("div"); el.id = "chPhView"; el.className = "chphview"; document.body.appendChild(el); var shut = function(){ if(CHGAL && CHGAL.o.fv) chFvSprung(); if(window.pvZoomReset) window.pvZoomReset(); el.hidden = true; el.innerHTML = ""; el.style.transform = ""; el.style.opacity = ""; el.classList.remove("fv", "fvaus"); document.body.classList.remove("chfv-on"); CHGAL = null; };
    // Antippen schließt – aber erst nach kurzer Pause, damit Doppeltippen zoomen kann; im Zoom schließt Antippen nicht
    var zoomed = function(){ var r = el.querySelector(".chpv-row"); return !!(r && r.classList.contains("zoomed")); };
    el.addEventListener("click", function(e){ if(e.target.closest && e.target.closest(".chfv-bar")){ chFvKlick(e); return; } var nb = e.target.closest && e.target.closest(".chpv-nav"); if(nb){ chGalGo(+nb.getAttribute("data-d")); return; } if(Date.now() - (el._sw||0) < 400) return;
      if(e.target.closest && e.target.closest(".chpv-x")){ shut(); return; }
      if(zoomed()) return; var t0 = Date.now(); clearTimeout(el._shT); el._shT = setTimeout(function(){ if((window.__pvDbl||0) >= t0 - 30 || zoomed()) return; if(CHGAL && CHGAL.o.fv) chFvLeisten(); else shut(); }, 300); });
    var sw = null, pull = phPull({el:function(){ return el.querySelectorAll(".chpv-sl")[1]; }, bg:el, a:1, fade:function(){ return [].slice.call(el.querySelectorAll(".chpv-x,.chpv-nav,.chpv-cap,.chfv-bar")); }, done:shut});
    el.addEventListener("touchstart", function(e){ var t = e.touches.length===1 && !zoomed() && !(e.target.closest && e.target.closest(".chfv-bar")) ? e.touches[0] : null; if(e.touches.length > 1 && sw){ if(sw.mode==="v") pull.cancel(); else if(sw.mode==="h") chGalPos(0, true, 200); } sw = t && !(CHGAL && CHGAL.anim) ? {x:t.clientX, y:t.clientY, t:Date.now(), mode:null, dx:0, lx:t.clientX, lt:Date.now(), v:0} : null; }, {passive:true});
    el.addEventListener("touchmove", function(e){ if(!sw) return; if(e.touches.length > 1){ sw = null; return; } var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y, now = Date.now();
      if(!sw.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = phPullMode(dx, dy)==="v" ? "v" : Math.abs(dx) > Math.abs(dy) && CHGAL && CHGAL.list.length > 1 ? "h" : null; if(sw.mode==="v" && !pull.begin(sw.x, sw.y)) sw.mode = null; if(!sw.mode){ sw = null; return; } }
      if(sw.mode==="h"){ var g = CHGAL, edge = (dx > 0 && g.i===0) || (dx < 0 && g.i===g.list.length-1); // am Rand gummiartig
        sw.dx = edge ? dx * 0.35 : dx; if(now > sw.lt){ sw.v = (t.clientX - sw.lx) / (now - sw.lt); sw.lx = t.clientX; sw.lt = now; } chGalPos(sw.dx, false); return; }
      pull.move(t.clientX, t.clientY); }, {passive:true});
    el.addEventListener("touchend", function(e){ if(!sw) return; var s0 = sw; sw = null; el._sw = Date.now();
      if(s0.mode==="h"){ var w = el.clientWidth || innerWidth, d = 0, g = CHGAL;
        if(s0.dx < -w*0.3 || (s0.v < -0.35 && s0.dx < -20)) d = 1; else if(s0.dx > w*0.3 || (s0.v > 0.35 && s0.dx > 20)) d = -1;
        if(g && (g.i + d < 0 || g.i + d >= g.list.length)) d = 0;
        chGalGo(d, s0.v); return; }
      if(s0.mode!=="v"){ el._sw = 0; return; }
      pull.end(); }); }
  CHGAL = {list:list.filter(Boolean), i:Math.max(0, i||0), o:o || {}, anim:false};
  if(CHGAL.i >= CHGAL.list.length) CHGAL.i = Math.max(0, CHGAL.list.length - 1);
  el.style.transform = ""; el.style.opacity = ""; el.hidden = false; el.classList.toggle("fv", !!CHGAL.o.fv); el.classList.remove("fvaus");
  chGalShow();
}
// Streifen mit drei Fotos verschieben: dx = Fingerweg, anim = mit Einrasten
function chGalPos(dx, anim, ms){ var r = document.querySelector("#chPhView .chpv-row"); if(!r) return;
  r.style.transition = anim ? "transform "+(ms||300)+"ms cubic-bezier(.2,.8,.25,1)" : "none"; r.style.transform = "translate3d(calc(-33.3333% + "+dx+"px),0,0)"; }
function chGalSlide(ph, cur){
  if(!ph && !cur) return "<div class=\"chpv-sl\"></div>";
  var g = CHGAL, o = g.o, th = !ph || g.list.length < 2 || !o.thPh || ph===o.thPh ? o.th : "", src = (ph && (PHC[ph] || CHALF[ph] || CHALT[ph])) || th || "";
  return "<div class=\"chpv-sl\""+(ph ? " data-ph=\""+esc(ph)+"\"" : "")+">"+(ph || th ? "<img alt=\"\""+(src ? " src=\""+imgQ(src)+"\"" : "")+">" : "")+"</div>";
}
function chGalLoad(sl){
  var g = CHGAL, ph = sl && sl.getAttribute("data-ph"); if(!g || !ph || PHC[ph] || CHALF[ph]) return;
  (ph.indexOf("ca:")===0 ? chAlGet(ph) : phGet(ph)).then(function(d){ if(CHGAL!==g) return; var im = sl.querySelector("img");
    if(d){ if(!im){ im = document.createElement("img"); im.alt = ""; sl.appendChild(im); } im.src = d; return; }
    var o = g.o, hasTh = !(g.list.length > 1 && o.thPh && ph!==o.thPh) && o.th;
    // nicht sichtbar für dich: aus der Galerie nehmen, solange noch andere Fotos da sind
    if(g.list.length > 1 && !hasTh){ var j = g.list.indexOf(ph); if(j > -1){ g.list.splice(j, 1); if(j < g.i || g.i >= g.list.length) g.i = Math.max(0, g.i - 1); } chGalShow(); return; }
    if(!hasTh && g.list[g.i]===ph){ var cp = document.querySelector("#chPhView .chpv-cap small"); if(cp) cp.textContent = (o.trip ? o.trip+" · " : "")+(PHERR[ph] || "Foto nicht verfügbar"); } }, function(){});
}
function chGalCap(){ var g = CHGAL, el = $("chPhView"); if(!g || !el) return; var n = g.list.length, o = g.o, c = el.querySelector(".chpv-cap small");
  if(c) c.textContent = (n > 1 ? (g.i+1)+" / "+n+(o.trip ? " · " : "") : "")+(o.trip||"");
  el.querySelectorAll(".chpv-sl img").forEach(function(im){ im.removeAttribute("id"); }); var cur = el.querySelectorAll(".chpv-sl")[1], ci = cur && cur.querySelector("img"); if(ci) ci.id = "chPvImg";
  var pb = el.querySelector(".chpv-nav.p"), nb = el.querySelector(".chpv-nav.n"); if(pb) pb.hidden = g.i===0; if(nb) nb.hidden = g.i===n-1; if(g.o.fv) chFvUpd(); }
function chGalShow(){
  var g = CHGAL, el = $("chPhView"); if(!g || !el) return;
  var n = g.list.length, L = g.list;
  el.innerHTML = "<div class=\"chpv-strip\"><div class=\"chpv-row\">"+chGalSlide(g.i > 0 ? L[g.i-1] : null)+chGalSlide(L[g.i] || null, true)+chGalSlide(g.i < n-1 ? L[g.i+1] : null)+"</div></div>"+
    (g.o.fv ? chFvChrome() : "<button type=\"button\" class=\"chpv-x\" aria-label=\"Schließen\">✕</button>"+
    (n > 1 ? "<button type=\"button\" class=\"chpv-nav p\" data-d=\"-1\" aria-label=\"Vorheriges Foto\">‹</button><button type=\"button\" class=\"chpv-nav n\" data-d=\"1\" aria-label=\"Nächstes Foto\">›</button>" : "")+
    "<div class=\"chpv-cap\"><b>"+esc(g.o.n||"Foto")+"</b><small></small></div>");
  var sl = el.querySelectorAll(".chpv-sl");
  if(!sl[1].querySelector("img")){ var im = document.createElement("img"); im.alt = ""; sl[1].appendChild(im); }
  chGalPos(0, false); chGalCap(); Array.prototype.forEach.call(sl, chGalLoad);
}
// zum Nachbarfoto gleiten (d = ±1) oder zurück einrasten (d = 0); danach die Fotos im Streifen weiterreichen
function chGalGo(d, v){
  var g = CHGAL, el = $("chPhView"); if(!g || !el || g.anim) return; if(d && window.pvZoomReset) window.pvZoomReset(); if(g.i + d < 0 || g.i + d >= g.list.length) d = 0;
  var w = el.clientWidth || innerWidth, ms = Math.max(180, Math.min(380, v ? Math.round(w / Math.max(1.2, Math.abs(v) * 1.6)) : 300));
  if(!d){ chGalPos(0, true, 260); return; }
  g.anim = true; chGalPos(-d * w, true, ms);
  setTimeout(function(){ if(CHGAL!==g) return; g.anim = false; g.i += d;
    var r = el.querySelector(".chpv-row"); if(!r) return; var sl = r.children;
    if(d > 0){ r.appendChild(sl[0]); var nx = g.i < g.list.length-1 ? g.list[g.i+1] : null, last = r.lastChild; last.outerHTML = chGalSlide(nx); }
    else { r.insertBefore(sl[2], sl[0]); var pv = g.i > 0 ? g.list[g.i-1] : null, first = r.firstChild; first.outerHTML = chGalSlide(pv); }
    chGalPos(0, false); chGalCap(); chGalLoad(d > 0 ? r.lastChild : r.firstChild);
  }, ms + 20);
}
/* Foto einer im Chat geschickten Ort-Karte antippen: Galerie des Orts. Liegt der Ort in einer eigenen oder geteilten Reise,
   gelten deren Fotos (so sichtbar, wie du die Reise siehst); sonst die mitgeschickten Kennungen, soweit die Regeln sie freigeben.
   Ohne beides bleibt das Vorschaubild der Karte. */
function chPlGal(key){
  var pl = CHPL[key]; if(!pl) return;
  var f = pl.pid || pl.phs ? chFindPh({pid:pl.pid, ph:(pl.phs||[])[0], gid:pl.gid, n:pl.n}) : null;
  // gleiche Kennung in einer anderen Reise: nur gültig, wenn auch der Name passt
  if(f && f.tid!==pl.gid && gidFor(f.tid)!==pl.gid){ var fp = S.trips[f.tid].places[f.pid]; if(!fp || norm(fp.n||"")!==norm(pl.n||"")) f = null; }
  if(!f) f = chMatch(pl);
  var list = [];
  if(f){ var t = S.trips[f.tid], p = t && t.places[f.pid], r = p && p.of && t.places[p.of] ? p.of : f.pid, seen = {}, priv = (t && t.privPh) || {};
    if(t) Object.keys(t.places).forEach(function(k){ if(k!==r && !(t.places[k] && t.places[k].of===r)) return; ((t.photos||{})[k]||[]).forEach(function(x){ if(!seen[x] && !(isViewerOf(f.tid) && priv[x])){ seen[x] = 1; list.push(x); } }); }); }
  if(!list.length) list = (pl.phs||[]).slice();
  var thPh = pl.phs && pl.phs.length ? pl.phs[pl.phs.length-1] : "", i = thPh && list.indexOf(thPh) > -1 ? list.indexOf(thPh) : Math.max(0, list.length - 1);
  chGal(list, i, {n:pl.n, trip:pl.trip, th:pl.ph, thPh:thPh || list[i] || ""});
}
function chPlaceCard(pl, key, draft){
  var RR = RATES.filter(function(x){ return x[0]===pl.rating; })[0], inT = chMatch(pl);
  return "<div class=\"ch-pl\">"+(pl.ph ? "<img class=\"ch-plimg\" src=\""+imgQ(pl.ph)+"\""+(draft ? " alt=\"\"" : " alt=\"Fotos ansehen\" data-act=\"chplph\" data-k=\""+key+"\" role=\"button\" tabindex=\"0\"")+">" : "")+
    "<div class=\"ch-plb\"><div class=\"ch-pln\"><span class=\"cic\" style=\"--cc:"+catCol(pl.c)+"\">"+icon(pl.c)+"</span><b>"+esc(pl.n)+"</b></div>"+
    "<small>"+esc([CATNAME[pl.c], pl.addr].filter(Boolean).join(" · "))+(RR ? " · <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : "")+"</small>"+
    (draft ? "" : "<div class=\"ch-pla\">"+
      (inT ? "<span class=\"dc-in\">✓ In deiner Reise</span>" : (isRO() ? "" : "<button type=\"button\" class=\"btn g s\" data-act=\"chwish\" data-k=\""+key+"\">"+ic("save", "ii")+" Merken</button><button type=\"button\" class=\"btn s\" data-act=\"chplan\" data-k=\""+key+"\">Einplanen</button>"))+(hasLoc(pl) ? zMkBtn(pl, "chmerk", key, "dc-map ch-map") : "")+"<button type=\"button\" class=\"dc-map ch-map\" data-act=\"chmap\" data-k=\""+key+"\" aria-label=\"Auf der Karte zeigen\">"+MAPGO+"</button></div>")+
    "</div></div>";
}
var chNewMk = null;
function chMsgsHTML(){
  var me = acct.user && acct.user.uid, h = "", lastDay = "", mk = chNewMk && chNewMk.cid===chOpen ? chNewMk : null, grp = chIsGrp(chOpen);
  if(!chMsgs.length && !chFails().length && !chPend().length) return "<p class=\"note ch-empty\">"+emIc("comment")+"Noch keine Nachrichten. Schreib etwas oder teile einen Ort mit "+ic("pin", "ii")+".</p>";
  var hid = chHidden(), L = chTxtFilter(chMsgs).filter(function(m){ return !hid[m.id] && !chBlkMsg(grp, m); }).concat(chPend(), chFails());
  if(!L.length) return "<p class=\"note ch-empty\">Keine Nachrichten.</p>";
  L.forEach(function(m, i){
    var d = new Date(m.at||0).toDateString(); if(d!==lastDay){ lastDay = d; h += "<div class=\"ch-day\">"+esc(new Date(m.at||0).toLocaleDateString("de-DE", {weekday:"short", day:"numeric", month:"long"}))+"</div>"; }
    if(mk && m.from!==me && (m.at||0) > mk.at){ mk = null; h += "<div class=\"ch-new\" id=\"chNewMk\"><span>Neue Nachrichten</span></div>"; }
    if(m.sys){ h += "<div class=\"ch-sys\">"+esc(chSysText(m))+"</div>"; return; }
    var mine = m.from===me, nx = L[i+1], tail = !nx || nx.from!==m.from || nx.sys || (nx.at - m.at) > 300000 || new Date(nx.at||0).toDateString()!==d, pv0 = L[i-1];
    // „Weiche Folge“ (Ferdinand 25.12.2026): kopf = erste, tail = letzte Blase einer Folge; bfv/bfn = hat Vorgänger/Nachfolger in der Folge (kleine Ecke zur Absenderseite), bfe = eng an der nächsten Blase (beide ohne Karte)
    var kopf = !pv0 || pv0.from!==m.from || pv0.sys || (m.at - pv0.at) > 300000 || new Date(pv0.at||0).toDateString()!==d;
    if(grp && !mine && kopf) h += "<small class=\"ch-from\">"+esc(chName(m.from))+"</small>";
    // WhatsApp-Darstellung (Ferdinand 17.12.2026): Zitat, Fotos, Sprachnachricht und Text in EINER Blase, solange keine Karte
    // dabei ist; Uhrzeit in jeder Blase (Karte 17.12.: „Uhrzeit in jeder Blase“), Haken weiter unter der letzten Blase
    var one = chOne(m), tm = chBt(m), txt = m.t ? erwTxt(chLinkTxt(m.t), m) : "";
    // „Für alle gelöscht“ (08m-chat-auswahl.js): nur noch der Hinweis in der Blase, wie WhatsApp
    var emo = !m.del && one && chEmoOnly(m), body = m.del ? chDelBub(m, mine, tm) : emo ? chEmoBub(m, emo, tm) : one ? chOneBub(m, txt, tm) :
      chReQuote(m, true)+(m.sr ? chStoryRef(m) : "")+(m.al ? chAlHTML(m) : "")+(m.poll ? chPollHTML(m) : "")+(m.photo ? chPhotoCard(m.photo, esc(m.id)) : "")+(m.place ? chPlaceCard(m.place, esc(m.id)) : "")+(m.eta ? chEtaCard(m.eta) : "")+(m.day ? (m.day.gn ? chGrpCard : chDayCard)(m.day, esc(m.id)) : "")+(m.trip ? chTripCard(m.trip, esc(m.id)) : "")+(m.ct ? chCtCard(m.ct, esc(m.id)) : "")+(m.doc ? chDocCard(m.doc, esc(m.id), m.pend) : "")+(m.eo ? chEoCard(m, tm) : "")+(m.vo ? chVoHTML(m, tm) : "")+(txt ? "<div class=\"ch-bub\">"+txt+tm+"</div>" : (m.vo || m.eo ? "" : "<small class=\"ch-tm ch-tmk\">"+chPinMk(m)+(m.pend || chWart(m) ? chWartIc() : chTime(m.at, true))+chBtRd(m)+"</small>"));
    var row = "<div class=\"ch-msg"+(mine?" me":"")+(tail?" tail":" bfn"+(one && chOne(nx) ? " bfe" : ""))+(kopf?"":" bfv")+(m.fail?" fail":"")+(m.pend?" pend":"")+(m.del?" gone":"")+"\" data-mid=\""+esc(m.id)+"\">"+body+(m.del ? "" : chLinkCard(m)+
      chRxHTML(m))+(m.fail ? "<button type=\"button\" class=\"ch-fail\" data-act=\"chretry\" data-v=\""+esc(m.fail)+"\" aria-label=\"Nicht gesendet – antippen sendet erneut\">!</button><small class=\"ch-tm ch-failt\">Nicht gesendet</small>" : "")+"</div>";
    h += CHSEL ? chSelWrap(m, row) : row;   // Auswahl zum Löschen: Kreis links (08m-chat-auswahl.js)
  });
  return h;
}
// stick: true = ans Ende, false = gelesene Stelle halten, sonst ans Ende nur, wenn man schon unten war
// Lesestelle bleibt stehen, solange nicht gescrollt wurde – auch wenn sie keine 80 px vor dem Ende liegt (sonst springt der nächste Aufbau ans Ende)
var chJmpTop = -1;
function renderChMsgs(stick){
  var box = $("chMsgs"); if(!box) return; var atEnd = box.scrollHeight - box.scrollTop - box.clientHeight < 80, anc = null, off = 0;
  var keep = stick == null && chJmpTop >= 0 && Math.abs(box.scrollTop - chJmpTop) < 2; if(keep) atEnd = false; else chJmpTop = -1;
  if(stick !== true && !(stick == null && atEnd)){ var bt = box.getBoundingClientRect().top;
    [].some.call(box.querySelectorAll(".ch-msg"), function(m){ var r = m.getBoundingClientRect(); if(r.bottom > bt + 1){ anc = m.getAttribute("data-mid"); off = r.top - bt; return true; } return false; }); }
  box.innerHTML = chMsgsHTML();
  var nm = stick === true && chNewMk && chNewMk.jump && $("chNewMk");
  if(nm){ chNewMk.jump = false; var pt = parseFloat(getComputedStyle(box).paddingTop) || 0;   // Lesestelle: Trennlinie direkt unter dem Kopf
    box.scrollTop = Math.min(box.scrollHeight, box.scrollTop + nm.getBoundingClientRect().top - box.getBoundingClientRect().top - pt + 4);  chJmpTop = box.scrollTop; }
  else if(stick === true || (stick == null && atEnd)) box.scrollTop = box.scrollHeight;
  else if(anc){ var a = box.querySelector(".ch-msg[data-mid=\""+anc+"\"]"); if(a) box.scrollTop += a.getBoundingClientRect().top - box.getBoundingClientRect().top - off; }
  if(keep) chJmpTop = box.scrollTop;
  if(CHSEL) chSelAlign(box);
  if(CHS) chsMark();   // neue Nachricht während der Suche: gewählter Treffer bleibt markiert
  fillPhotos(box); vpUi(); chTypUpd(); chDnQ(); chEmoLive(box);
}
function chPickHTML(){
  var t = T(), q = norm(chPickQ.trim()), all = [];
  Object.keys(S.trips).forEach(function(tid){ var tt = S.trips[tid]; Object.keys(tt.places||{}).forEach(function(pid){ var p = tt.places[pid]; if(p && !p.of && p.k!=="hotel" && hasLoc(p) && !(tt.privP||{})[pid]) all.push({tid:tid, p:p, cur:tid===S.cur, done:!!(tt.done||{})[pid]}); }); });
  if(q) all = all.filter(function(x){ return norm([x.p.n, x.p.addr, CATNAME[x.p.c], S.trips[x.tid].name].join(" ")).indexOf(q) > -1; });
  all.sort(function(a, b){ return (b.cur - a.cur) || (b.done - a.done) || String(a.p.n).localeCompare(b.p.n); });
  return all.slice(0, 60).map(function(x){ return "<button type=\"button\" class=\"ls-row\" data-act=\"chpickp\" data-trip=\""+esc(x.tid)+"\" data-pid=\""+esc(x.p.id)+"\"><span class=\"ls-th ico\" style=\"--cc:"+catCol(x.p.c)+"\">"+icon(x.p.c)+"</span><span class=\"ls-t\"><b>"+esc(x.p.n)+"</b><small>"+esc([S.trips[x.tid].name, CATNAME[x.p.c], x.done ? "besucht" : ""].filter(Boolean).join(" · "))+"</small></span></button>"; }).join("") || "<p class=\"note nt-empty\">Keine Orte gefunden.</p>";
}
// Chat-Übersicht als HTML (auch für die Ansicht unter dem Chat beim Zurückwischen): Kopf (Titel, Plus, Suchfeld) und Liste getrennt,
// damit Tippen ins Suchfeld nur die Liste neu zeichnet (Feld behält Fokus und Tastatur)
var chLsQ = "", chLsPreOn = false;
function chListHead(){ var me = acct.user && acct.user.uid;
  return "<div class=\"ls-head dc-head\"><div class=\"dc-title ch-title\"><b>Chats</b>"+(me ? "<button type=\"button\" class=\"ch-plus\" data-act=\"chnewtog\" aria-label=\"Neuer Chat\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M10 4v12M4 10h12\"/></svg></button>" : "")+"</div>"+
    (me && (CH.list.length || chLsQ) ? "<div class=\"ch-stop\"><label class=\"ch-sfld\" data-noclr><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" class=\"ch-sin\" placeholder=\"Suchen\" aria-label=\"Chats und Nachrichten durchsuchen\" autocomplete=\"off\" autocorrect=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>"+
      "<button type=\"button\" class=\"ch-sx\" data-act=\"chlsx\" aria-label=\"Suche beenden\"><svg viewBox=\"0 0 20 20\" aria-hidden=\"true\"><circle cx=\"10\" cy=\"10\" r=\"8\" fill=\"currentColor\"/><path d=\"M7 7l6 6M13 7l-6 6\" stroke=\"var(--clrx-fg,#fff)\" stroke-width=\"1.8\" stroke-linecap=\"round\"/></svg></button></div>" : "")+"</div>"; }
function chListRow(c, i, pv0){ var me = acct.user && acct.user.uid, u = chOther(c), L = chLast(c), un = chUnread(c);
  var pre = L.from===me ? "Du: " : c.grp && L.from && (L.t || L.place) ? chName(L.from)+": " : "";
  var pv = pv0 != null ? pv0 : (L.t ? esc(L.t) : L.place ? chLastIc(L)+esc(L.place) : "");
  // Entwurf wie WhatsApp: statt der letzten Nachricht „Entwurf: …“
  var dr = pv0 == null && chDrGet(c.id); if(dr && dr.t && dr.t.trim()){ pre = ""; pv = "<span class=\"ch-drl\">Entwurf:</span> "+esc(dr.t.replace(/\s+/g, " ").trim().slice(0, 140)); }
  return "<button type=\"button\" class=\"ls-row"+(un?" un":"")+"\" style=\"--i:"+Math.min(i, 10)+"\" data-flip=\"ch:"+esc(c.id)+"\" data-act=\"chopen\" data-v=\""+esc(c.id)+"\">"+(c.grp ? chGrpAv(c, "ch-av") : "<span class=\"ch-avw\">"+chAv(u, "ch-av")+presDotHTML(u)+"</span>")+
    "<span class=\"ls-t\"><span class=\"ch-l1\"><b>"+esc(c.grp ? chGrpName(c) : chName(u))+"</b><small class=\"ch-when\">"+chTime(L.at)+"</small></span>"+
    "<span class=\"ch-l2\"><small class=\"ch-pv\">"+(pv0 == null && !(dr && dr.t && dr.t.trim()) && L.at && L.at <= chClrAt(c) ? "" : (pv0 != null || !pre ? "" : "<span class=\"ch-who\">"+esc(pre)+"</span>")+pv)+"</small>"+(chMuted(c) || un ? "<span class=\"ch-ind\">"+(chMuted(c) ? "<i class=\"ch-mu\" aria-label=\"Stumm\">"+ic("mute")+"</i>" : "")+(erwUn(c) ? "<i class=\"ch-erwm\" aria-label=\"Du wurdest erwähnt\">@</i>" : "")+(un ? chUnHTML(c, "ch-dot") : "")+"</span>" : "")+"</span></span></button>"; }
// Treffer im Text hervorheben (norm() ändert die Länge nicht, nur Akzente fallen weg) – langer Text: Ausschnitt um den Treffer
function chHl(t, q, cut){ t = String(t||""); var i = norm(t).indexOf(q); if(i < 0) return esc(t);
  var a = 0; if(cut && i > 24){ a = t.lastIndexOf(" ", i - 18); a = a < 0 || a < i - 40 ? i - 24 : a + 1; }
  return (a ? "…" : "")+esc(t.slice(a, i))+"<mark class=\"ch-hl\">"+esc(t.slice(i, i + q.length))+"</mark>"+esc(t.slice(i + q.length)); }
// Suche: Chats nach Name, Gruppenname und Mitgliedern; dazu Nachrichten mit dem Suchwort aus dem ganzen Verlauf jedes Chats (08s-chat-suche.js)
function chSearchHTML(q){ var me = acct.user && acct.user.uid, hits = [], msgs = [];
  CH.list.forEach(function(c){ var nm = c.grp ? chGrpName(c) : chName(chOther(c));
    var mem = (c.members||[]).filter(function(u){ return u!==me; }).map(function(u){ return chName(u); });
    if(norm(nm).indexOf(q) > -1) hits.push({c:c});
    else { var mm = mem.filter(function(n){ return norm(n).indexOf(q) > -1; }); if(mm.length) hits.push({c:c, pv:ic("group", "ii")+chHl(mm.join(", "), q)}); }
    chVsList(c).forEach(function(m){ if(chVsHit(m, q)) msgs.push({c:c, m:m, t:m.t}); }); });
  msgs.sort(function(a, b){ return (b.m.at||0) - (a.m.at||0); });
  var h = "";
  if(hits.length) h += "<p class=\"ch-slbl\">Chats</p><div class=\"ls-list ch-list\">"+hits.map(function(x, i){ return chListRow(x.c, i, x.pv); }).join("")+"</div>";
  if(msgs.length) h += "<p class=\"ch-slbl\">Nachrichten</p><div class=\"ls-list ch-list ch-mlist\">"+msgs.slice(0, 80).map(function(x){ var c = x.c, u = chOther(c);
    var who = x.m.from===me ? "Du: " : c.grp ? chName(x.m.from)+": " : "";
    return "<button type=\"button\" class=\"ls-row\" data-act=\"chopenm\" data-v=\""+esc(c.id)+"\" data-m=\""+esc(x.m.id)+"\">"+(c.grp ? chGrpAv(c, "ch-av") : chAv(u, "ch-av"))+
      "<span class=\"ls-t\"><span class=\"ch-l1\"><b>"+esc(c.grp ? chGrpName(c) : chName(u))+"</b><small class=\"ch-when\">"+chTime(x.m.at)+"</small></span>"+
      "<span class=\"ch-l2\"><small class=\"ch-pv ch-mpv\">"+(!x.m.i ? "" : x.m.i==="doc" ? cxIc("doc").replace("<svg", "<svg class=\"ii\"") : ic(x.m.i, "ii"))+esc(who)+chHl(x.t, q, true)+"</small></span></span></button>"; }).join("")+"</div>";
  var ld = chLsPreOn;
  if(!h) h = "<div class=\"ch-none ch-snone\"><b>Keine Treffer</b><small>"+(ld ? "Nachrichten werden noch geladen …" : "Kein Chat und keine Nachricht mit „"+esc(chLsQ.trim())+"“.")+"</small></div>";
  return h; }
function chListBody(){ var me = acct.user && acct.user.uid, h = "";
  if(!me) return "<p class=\"note nt-empty\">Melde dich an, um mit Freunden zu chatten.</p>";
  var q = norm(chLsQ.trim().replace(/^@/, "")); if(q) return chSearchHTML(q);
  if(CH.list.length){
    h += chPinsHTML()+chArcRowHTML()+"<div class=\"ls-list ch-list\">"+chMainList().map(function(c, i){ return chListRow(c, i); }).join("")+"</div>";   // fixiert/archiviert: 08i-chat-gesten.js
  } else if(CH.got) h += "<div class=\"ch-none\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M20.5 11.6c0 4.3-3.8 7.6-8.5 7.6-1.2 0-2.3-.2-3.3-.6L4 20l1.2-3.6C4.1 15 3.5 13.4 3.5 11.6 3.5 7.4 7.3 4 12 4s8.5 3.4 8.5 7.6z\"/></svg><b>Noch keine Chats</b><small>Tippe auf Plus, um mit einem Freund zu schreiben.</small></div>";
  if(!FR.friends.length) h += "<p class=\"note nt-empty\">Chatten kannst du mit Freunden.</p><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"openfriends\">Leute finden</button></div>";
  return h; }
function chListHTML(){ return "<div class=\"pf ch-page"+(chLsQ ? " sq" : "")+"\">"+chListHead()+"<div class=\"ch-res\">"+chListBody()+"</div></div>"; }
// Übersicht in einen Behälter schreiben: gleicher Kopf → nur die Liste tauschen (Suchfeld bleibt), sonst alles; Feldinhalt danach setzen
function chLsPut(el, force){ var hd = chListHead(), bd = chListBody(), pg = el.querySelector(".ch-page"), rs = pg && pg.querySelector(".ch-res");
  if(!force && rs && el.__hh===hd){ if(rs.__b!==bd){ rs.innerHTML = bd; rs.__b = bd; } else return false; }
  else { el.innerHTML = "<div class=\"pf ch-page\">"+hd+"<div class=\"ch-res\">"+bd+"</div></div>"; el.__hh = hd; pg = el.querySelector(".ch-page"); rs = pg.querySelector(".ch-res"); rs.__b = bd; }
  pg.classList.toggle("sq", !!chLsQ); var i = pg.querySelector(".ch-sin"); if(i && i.value!==chLsQ) i.value = chLsQ; return true; }
// Suche: beim Antippen den ganzen Verlauf aller Chats bereitlegen (vom Gerät, Fehlendes vom Server), damit auch Nachrichten gefunden werden
var chLsPreAt = 0;
function chLsPre(){ if(chLsPreOn || Date.now() - chLsPreAt < 60000) return; chLsPreOn = true; chLsPreAt = Date.now();
  chVsAlle().then(function(){ chLsPreOn = false; if(chPage && chLsQ) renderCh(); }); }
function chLsSet(v){ chLsQ = v; if(chLsQ) chLsPre(); renderCh(); var v0 = $("chView"); if(v0 && !chOpen && !chNewOn) v0.scrollTop = 0; }
/* Rechner ab 1100 px: Chatliste links (#chSide), offenes Gespräch rechts daneben – kein Hin und Her */
var CHWIDE = window.matchMedia ? matchMedia("(min-width:1100px) and (min-height:501px)") : {matches:false};
function chWide(){ return !!CHWIDE.matches && document.body.classList.contains("mouse"); }
function chSideUpd(){
  var s = $("chSide"); if(!s) return; var on = chPage && chWide();
  document.body.classList.toggle("chwide", on); s.hidden = !on; if(!on){ if(s.__hh){ s.innerHTML = ""; s.__hh = ""; } return; }
  chLsPut(s);
  s.querySelectorAll("[data-act=chopen]").forEach(function(b){ b.classList.toggle("cur", b.getAttribute("data-v")===chOpen); });
}
if(CHWIDE.addEventListener) CHWIDE.addEventListener("change", function(){ if(chPage){ $("chView").__hh = null; renderCh(true); } });
function renderCh(full){ renderCh0(full); chSideUpd(); presListSync(); }
function renderCh0(full){
  var el = $("chView"); if(!el || (SWP.keep==="chView" && el.firstChild && !chOpen && !chNewOn)) return; var me = acct.user && acct.user.uid;
  if(!chOpen && !chNewOn && chWide()){
    el.classList.remove("conv"); el.__hh = null;
    if(!el.querySelector(".ch-pick0")) el.innerHTML = "<div class=\"ch-pick0\">"+ic("comment")+"<b>Wähle links einen Chat</b><small>oder starte mit Plus einen neuen.</small></div>";
    return;
  }
  if(!chOpen && !chNewOn){
    var was = !el.classList.contains("conv"); el.classList.remove("conv"); chLookApply(); chLkPre(); chVV();
    // nichts geändert: nicht neu zeichnen (kein Zucken); nur die Liste geändert: Kopf mit Suchfeld bleibt stehen
    if(!chLsPut(el, !was || chLsFx)) return;
    el.classList.toggle("ch-fx", chLsFx); if(chLsFx){ chLsFx = false; clearTimeout(el.__fx); el.__fx = setTimeout(function(){ el.classList.remove("ch-fx"); }, 900); }
    return;
  }
  var u = chOpen ? chPartner(chOpen) : "";
  if(full || !$("chMsgs") || (chNewOn && !$("chNewIn"))){
    chsEnd(true); el.classList.add("conv");
    el.innerHTML = "<div class=\"ch-conv\"><div class=\"ch-head\">"+chHeadIn(u)+"</div>"+
      (chNewOn ? "<div class=\"ch-newres\" id=\"chNewRes\"></div>" : "")+
      "<div class=\"ch-msgs\" id=\"chMsgs\"></div>"+CHDNHTML+
      "<div class=\"ch-pick\" id=\"chPick\" hidden><div class=\"ch-pickh\"><div class=\"gs-box\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" id=\"chPickIn\" placeholder=\"Ort aus deinen Reisen teilen\" autocomplete=\"off\"></div><button type=\"button\" class=\"btn g s\" data-act=\"chpick\">Fertig</button></div><div class=\"ag-grp ls-list\" id=\"chPickRes\"></div></div>"+
      "<div class=\"ch-rebar\" id=\"chReBox\" hidden></div><div class=\"ch-sug\" id=\"chSugBox\" hidden></div><div class=\"ch-draft\" id=\"chDraftBox\"></div><div class=\"ch-erwb\" id=\"chErwBox\" hidden></div>"+
      "<div class=\"ch-comp\"><button type=\"button\" class=\"ch-att\" data-act=\"chplus\" aria-label=\"Anhängen: Ort, Fotos, Abstimmung\" title=\"Anhängen\" aria-haspopup=\"menu\">"+ic("plus")+"</button><input type=\"file\" id=\"chPhIn\" accept=\"image/*\" multiple hidden>"+
      "<textarea id=\"chIn\" aria-label=\"Nachricht\" rows=\"1\" placeholder=\"Nachricht\" enterkeyhint=\"send\"></textarea><button type=\"button\" class=\"ch-send\" data-act=\"chsend\" aria-label=\"Senden\">"+CHSENDIC+"</button>"+
      "<button type=\"button\" class=\"ch-rec\" aria-label=\"Sprachnachricht: gedrückt halten\" title=\"Sprachnachricht: gedrückt halten\">"+ic("voice", "vi")+CHSENDIC+"</button><span class=\"ch-vlk\" aria-hidden=\"true\">"+ic("lock")+"<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M6 12l4-4 4 4\"/></svg></span><div class=\"ch-vrec\" id=\"chVRec\" hidden></div>"+CHSELBAR+"</div></div>";
    chVV();
  }
  if(chNewOn) renderChNew();
  renderChMsgs(full ? true : undefined); renderChDraft(); renderChRe(); chCompUpd(); renderChPin();
  var cvg = el.querySelector(".ch-conv"); if(cvg){ cvg.classList.toggle("gone", chGone(u)); chRausUpd(); chBlkUpd(); cvg.classList.toggle("sel", !!CHSEL); } chSelBar(); chLookApply();
  var pk = $("chPick"); if(pk){ pk.hidden = !chPickOn; if(chPickOn) $("chPickRes").innerHTML = chPickHTML(); }
}
// Senden = Papierflieger (Ferdinand 07.12.2026, wie Schnellantwort und Story-Antwort), leicht nach links unten gerückt, damit er im Kreis mittig wirkt
var CHSENDIC = "<svg class=\"ch-plane\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M21 3.2 10.4 13.8\"/><path d=\"M21 3.2 14.3 20.8l-3.9-7L3.3 9.9z\"/></svg>";
var CHBACK = "<button type=\"button\" class=\"ch-back\" data-act=\"chback\" aria-label=\"Zurück zu den Chats\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12.5 4.5 7 10l5.5 5.5\"/></svg></button>";
function chPartner(cid){ var me = acct.user && acct.user.uid, c = CH.byId[cid]; if(chIsGrp(cid)) return ""; return c ? chOther(c) : String(cid).split("_").filter(function(x){ return x!==me; })[0]; }
// Kopf: im neuen Chat das Empfängerfeld („An:“), sonst Bild und Name
function chHeadIn(u){ return chHeadIn0(u)+"<button type=\"button\" class=\"ch-selx\" data-act=\"chselx\" aria-label=\"Auswahl beenden\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M5 5l10 10M15 5 5 15\"/></svg></button>"; }
function chHeadIn0(u){ var gc = !chNewOn && chOpen && chIsGrp(chOpen) ? (CH.byId[chOpen] || {id:chOpen, grp:true, members:[]}) : null;
  if(gc) return CHBACK+"<button type=\"button\" class=\"ch-gh\" data-act=\"chinfo\" aria-label=\"Chat-Info: Mitglieder, Geteiltes, Suche\">"+chGrpAv(gc, "ch-av sm")+"<span><b>"+esc(chGrpName(gc))+"</b><small>"+(gc.trip ? "Reisechat · " : "")+(gc.members||[]).length+((gc.members||[]).length===1 ? " Mitglied" : " Mitglieder")+"</small></span></button>"+CHKMORE;   // Tavi steht jetzt im ⋯-Menü (08q)
  return CHBACK+(chNewOn ? "<div class=\"ch-to\"><label for=\"chNewIn\">An:</label><input type=\"text\" id=\"chNewIn\" placeholder=\"Name\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\" enterkeyhint=\"next\" value=\""+esc(chNewQ)+"\"></div>" : "<button type=\"button\" class=\"ch-gh\" data-act=\"chinfo\" aria-label=\"Chat-Info: Geteiltes, Suche, Einstellungen\">"+chAv(u, "ch-av sm")+"<span><b>"+esc(chName(u))+"</b>"+presHeadHTML(u)+"</span></button>"+CHKMORE); }
/* Neuer Chat: wer infrage kommt – Freunde und alle, mit denen es schon einen Chat gibt */
function chCands(){ var seen = {}, out = [];
  FR.friends.forEach(function(f){ if(f.uid && !seen[f.uid]){ seen[f.uid] = 1; out.push(f.uid); } });
  CH.list.forEach(function(c){ if(c.grp) return; var u = chOther(c); if(u && !seen[u]){ seen[u] = 1; out.push(u); } });
  return out; }
// Name genau getroffen → dieser Chat (vorhandener Verlauf erscheint sofort, sonst beginnt er leer)
var chNewU = "";
function chNewMatch(){ var q = norm(chNewQ.trim().replace(/^@/, "")); if(!q) return "";
  if(chNewU && norm(chName(chNewU))===q) return chNewU;
  var hit = chCands().filter(function(u){ return norm(chName(u))===q; }); return hit.length===1 ? hit[0] : ""; }
function chNewSet(u){ var cid = u ? chWith(u) : null; if(cid===chOpen) return;
  if(chMsgUnsub){ chMsgUnsub(); chMsgUnsub = null; } chOpen = cid; chMsgs = cid && CHMC[cid] ? CHMC[cid].slice() : []; chMsgErr = false; chRe = null; renderChRe();
  if(cid) chSubMsgs(cid); }
function renderChNew(){
  var r = $("chNewRes"), box = $("chMsgs"); if(!r) return; var me = acct.user && acct.user.uid, q = norm(chNewQ.trim().replace(/^@/, ""));
  chNewSet(chNewMatch());
  if(chOpen){ r.hidden = true; if(box) box.hidden = false; renderChMsgs(true); return; }
  r.hidden = false; if(box) box.hidden = true;
  var cands = chCands(), fr = cands.filter(function(u){ return !q || norm(chName(u)).indexOf(q) > -1; });
  if(!cands.length){ r.innerHTML = "<p class=\"note ch-newnote\">Du hast noch keine Freunde. Chatten kannst du nur mit Freunden.</p><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"openfriends\">Leute finden</button></div>"; return; }
  var gb = FR.friends.length >= 2 ? "<button type=\"button\" class=\"ls-row ch-grpnew\" data-act=\"chgrpnew\"><span class=\"ch-av sm init gi\">"+ic("friends")+"</span><span class=\"ls-t\"><b>Neue Gruppe</b><small>Mit mehreren Freunden chatten</small></span></button>" : "";
  if(!q){ r.innerHTML = (gb ? "<div class=\"ag-grp ls-list ch-newlist\">"+gb+"</div>" : "")+"<p class=\"note ch-newnote\">Gib den Namen eines Freundes ein.</p>"; return; }
  r.innerHTML = fr.length ? "<div class=\"ag-grp ls-list ch-newlist\">"+fr.slice(0, 30).map(function(u){ var ex = CH.byId[chId(me, u)];
    return "<button type=\"button\" class=\"ls-row\" data-act=\"chnew\" data-uid=\""+esc(u)+"\">"+chAv(u, "ch-av sm")+"<span class=\"ls-t\"><b>"+esc(chName(u))+"</b><small>"+(ex ? "Chat öffnen" : "Neuer Chat")+"</small></span></button>"; }).join("")+"</div>"
    : "<p class=\"note ch-newnote\">Kein Freund mit diesem Namen. Chatten kannst du nur mit Freunden.</p>";
}
function chNewStart(){ var el = $("chView"); if(!el || !acct.user) return;
  CHRET.sc = chPage && !chOpen && !el.classList.contains("conv") ? el.scrollTop : CHRET.sc;
  try { if(history.state && (history.state.rpch || history.state.rpx)) history.replaceState({rpch:"new"}, ""); else history.pushState({rpch:"new"}, ""); } catch(e){}
  if(chMsgUnsub){ chMsgUnsub(); chMsgUnsub = null; } chOpen = null; chMsgs = []; chNewOn = true; chNewQ = ""; chNewU = ""; chDraft = null; chPickOn = false; chRe = null; renderCh(true);
  var i = $("chNewIn"); if(i) try { i.focus({preventScroll:true}); } catch(e){ i.focus(); } }
// Vorschlag angetippt: Name übernehmen, weiter zur Nachricht
function chNewPick(u){ var i = $("chNewIn"); chNewU = u; chNewQ = chName(u); if(i) i.value = chNewQ; renderChNew();
  var m = $("chIn"); if(m) try { m.focus({preventScroll:true}); } catch(e){ m.focus(); } }
function renderChDraft(){ var b = $("chDraftBox"); if(!b) return; if(chDraft) chSugSet(null); b.innerHTML = chDraft && chDraft.al ? chAlDraftHTML(chDraft) : chDraft ? "<div class=\"ch-dr\">"+(chIsPhoto(chDraft) ? chPhotoCard(chDraft, "", true) : chIsDay(chDraft) ? (chDraft.gn ? chGrpCard : chDayCard)(chDraft, "", true) : chPlaceCard(chDraft, "", true))+"<button type=\"button\" class=\"ch-drx\" data-act=\"chdrx\" aria-label=\"Ort entfernen\">✕</button></div>" : ""; b.hidden = !chDraft; chCompUpd(); }
/* Foto-Nachricht = geteiltes Foto (Kennung + Reise + Ort); ein Ort mit Vorschaubild hat in .ph Bilddaten und ist KEIN Foto */
// ältere Nachrichten: als Foto gespeicherte Orte (mit Vorschaubild) wieder als Ort behandeln
// Antwort auf eine Story: kleines Vorschaubild über der Nachricht
function chStoryRef(m){ var me = acct.user && acct.user.uid, s = m.sr || {}, mine = s.o===me;
  return "<div class=\"ch-sr\"><small>"+esc(m.from===me ? (mine ? "Antwort auf deine Story" : "Antwort auf "+chName(s.o)+"s Story") : (mine ? "Antwort auf deine Story" : "Antwort auf eine Story"))+"</small>"+(s.th ? "<img src=\""+esc(s.th)+"\" alt=\"Story\">" : "")+"</div>"; }
function chNorm(m){ if(m && m.photo && !chIsPhoto(m.photo)){ m.place = m.place || m.photo; delete m.photo; } return m; }
function chIsPhoto(o){ return !!(o && o.ph && typeof o.ph==="string" && o.ph.indexOf("data:")!==0 && o.ph.indexOf("http")!==0 && o.ph.indexOf("/")<0 && o.pid); }
function chPlaceFrom(tid, pid){
  var t = S.trips[tid], p = t && t.places[pid]; if(!p) return Promise.resolve(null);
  var pl = {n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||"", trip:t.name||""}, r = rateOfT(t, tid, pid); if(r) pl.rating = r;
  var phs = ((t.photos||{})[pid]||[]).filter(function(x){ return !(t.privPh||{})[x]; });
  pl.pid = pid; pl.gid = gidFor(tid); if(phs.length) pl.phs = phs.slice(-30); // Galerie beim Empfänger (Zugriff regeln die Firestore-Regeln)
  return phs.length ? recThumb(phs[phs.length-1]).then(function(th){ if(th) pl.ph = th; return pl; }, function(){ return pl; }) : Promise.resolve(pl);
}
/* „Tippt …“: beim Schreiben höchstens alle 4 s typ.{uid} = Zeitpunkt am Chat-Dokument; Anzeige, solange jünger als 7 s; Senden/Leeren/Schließen setzt 0 */
var CHTYP = {at:0, cid:"", tm:0};
function chTypPing(){ var me = acct.user && acct.user.uid, i = $("chIn"); if(!me || !chOpen || !fbDb || !CH.byId[chOpen]) return;
  var v = !!(i && i.value.trim()), now = Date.now();
  if(!v){ chTypStop(); return; }
  if(CHTYP.at && CHTYP.cid===chOpen && now - CHTYP.at < 4000) return;
  CHTYP.at = now; CHTYP.cid = chOpen; var o = {}; o["typ."+me] = now; fbDb.collection("chats").doc(chOpen).update(o).catch(function(){}); }
function chTypStop(){ var me = acct.user && acct.user.uid; if(!CHTYP.at || !me || !fbDb) { CHTYP.at = 0; return; } var o = {}; o["typ."+me] = 0; var cid = CHTYP.cid; CHTYP.at = 0; if(cid) fbDb.collection("chats").doc(cid).update(o).catch(function(){}); }
function chTypers(){ var me = acct.user && acct.user.uid, c = chOpen && CH.byId[chOpen], ty = (c && c.typ) || {}, now = Date.now();
  return Object.keys(ty).filter(function(u){ return u!==me && ty[u] && now - ty[u] < 7000 && now - ty[u] > -60000 && (c.members||[]).indexOf(u) > -1; }); }
function chTypUpd(){ var box = $("chMsgs"); if(!box) return; clearTimeout(CHTYP.tm); var who = chOpen ? chTypers() : [], el = box.querySelector(".ch-typ");
  if(!who.length){ if(el) el.remove(); return; }
  var c = CH.byId[chOpen], grp = c && (c.members||[]).length > 2, atEnd = box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  if(!el){ el = document.createElement("div"); el.className = "ch-msg ch-typ"; }
  el.innerHTML = (grp ? "<small class=\"ch-typn\">"+esc(who.map(function(u){ return chName(u); }).join(", "))+"</small>" : "")+"<div class=\"ch-bub\" aria-label=\"tippt\"><i></i><i></i><i></i></div>";
  if(el.parentNode!==box || box.lastElementChild!==el) box.appendChild(el);
  if(atEnd) box.scrollTop = box.scrollHeight;
  var ty = (c && c.typ) || {}, nx = Math.min.apply(null, who.map(function(u){ return 7000 - (Date.now() - ty[u]); }));
  CHTYP.tm = setTimeout(chTypUpd, Math.max(300, nx + 50)); }
/* ---------- Orte im Text erkennen ----------
   Beim Schreiben: Name eines Orts aus den eigenen Reisen oder ein Karten-Link (Google/Apple Maps) → Vorschlag über der Eingabe
   „als Ort-Karte anhängen“ (nur auf Antippen, × blendet ihn für diesen Ort aus). Kurz-Links (maps.app.goo.gl) lassen sich nicht auflösen:
   dann sucht die App den Namen aus der ersten Textzeile (Photon, nahe dem Reiseziel). Empfangene Links mit Koordinaten zeigen eine Ort-Karte. */
var CHSUG = {cur:null, off:{}, seq:0};
function chLinkPl(txt){ var out = null;
  (String(txt||"").match(/https?:\/\/[^\s<>"]+/g) || []).some(function(u){
    var dec = function(x){ try { return decodeURIComponent(String(x).replace(/\+/g, " ")).trim(); } catch(e){ return String(x); } };
    var num = function(re){ var m = u.match(re); return m ? [+m[1], +m[2]] : null; }, ok = function(c){ return c && Math.abs(c[0]) <= 90 && Math.abs(c[1]) <= 180 && (c[0] || c[1]); };
    var c = null, n = "";
    if(/(^https?:\/\/)?([a-z]+\.)?google\.[a-z.]+\/maps|maps\.google\./i.test(u)){
      var pm = u.match(/\/maps\/place\/([^\/@?#]+)/); if(pm) n = dec(pm[1]);
      c = num(/!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)/) || num(/@(-?\d+\.\d+),(-?\d+\.\d+)/) || num(/[?&](?:q|query|ll|destination)=(-?\d+\.\d+)(?:,|%2C)\s*(-?\d+\.\d+)/i);
      if(!n){ var qm = u.match(/[?&](?:q|query)=([^&#]+)/i); if(qm && !/^-?\d+\.\d+(,|%2C)/i.test(qm[1])) n = dec(qm[1]); }
    } else if(/maps\.apple\.com/i.test(u)){
      c = num(/[?&](?:ll|coordinate|sll)=(-?\d+\.\d+)(?:,|%2C)(-?\d+\.\d+)/i); var am = u.match(/[?&](?:q|name|address)=([^&#]+)/i); if(am) n = dec(am[1]);
    } else if(/maps\.app\.goo\.gl|goo\.gl\/maps/i.test(u)){
      n = String(txt).split(/\n/).map(function(x){ return x.trim(); }).filter(function(x){ return x && !/https?:\/\//.test(x); })[0] || "";
      if(n){ out = {q:n.slice(0, 80)}; return true; } return false;
    } else return false;
    if(ok(c)){ out = {n:(n || "Ort").slice(0, 80), c:"sight", la:c[0], lo:c[1], addr:""}; return true; }
    if(n){ out = {q:n.slice(0, 80)}; return true; }
    return false; });
  return out; }
// Name eines eigenen Orts im Text (ganzes Wort, mind. 4 Zeichen); längster Treffer, aktuelle Reise zuerst
function chNameHit(txt){ var q = " "+norm(txt).replace(/\s+/g, " ")+" ", best = null;
  Object.keys(S.trips).forEach(function(tid){ var tt = S.trips[tid]; Object.keys(tt.places||{}).forEach(function(pid){ var p = tt.places[pid]; if(!p || p.of || p.k==="hotel" || !hasLoc(p) || (tt.privP||{})[pid]) return;
    var nm = norm(p.n).trim(); if(nm.length < 4) return; var i = q.indexOf(nm); if(i < 0) return;
    var a = q.charAt(i-1), b = q.charAt(i+nm.length); if(/[a-z0-9ß]/.test(a) || /[a-z0-9ß]/.test(b)) return;
    var sc = nm.length*2 + (tid===S.cur ? 1 : 0); if(!best || sc > best.sc) best = {sc:sc, tid:tid, pid:pid, n:p.n, c:p.c, k:"p:"+tid+"/"+pid}; }); });
  return best; }
function chSugScan(){ clearTimeout(chSugScan.t); chSugScan.t = setTimeout(chSugRun, 250); }
function chSugRun(){ var i = $("chIn"), txt = i ? i.value : "", seq = ++CHSUG.seq;
  if(!(chOpen || chNewOn) || chDraft || !txt.trim()){ chSugSet(null); return; }
  var L = chLinkPl(txt);
  if(L && L.la!=null){ chSugSet({pl:L, n:L.n, c:L.c, k:"l:"+L.la+","+L.lo}); return; }
  if(L && L.q){ var k = "q:"+norm(L.q); if(CHSUG.off[k]){ chSugSet(null); return; }
    if(CHSUG.cache && CHSUG.cache.q===L.q){ chSugSet(CHSUG.cache.r); return; }
    var D = dayByKey(cur), o = (D && D.ort) || (T().orte||[]).filter(hasLoc)[0], bias = o ? "&lat="+(+o.la).toFixed(3)+"&lon="+(+o.lo).toFixed(3) : "";
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(L.q)+"&limit=1&lang=de"+bias).then(function(r){ return r.json(); }).then(function(j){
      var f = j && j.features && j.features[0], g = f && f.geometry && f.geometry.coordinates, pr = (f && f.properties) || {};
      var r = g ? {pl:{n:pr.name || L.q, c:"sight", la:+g[1], lo:+g[0], addr:[[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city].filter(Boolean).join(", ")}, n:pr.name || L.q, c:"sight", k:k} : null;
      CHSUG.cache = {q:L.q, r:r}; if(seq===CHSUG.seq) chSugSet(r); }, function(){});
    return; }
  chSugSet(chNameHit(txt)); }
function chSugSet(o){ if(o && CHSUG.off[o.k]) o = null; CHSUG.cur = o; var b = $("chSugBox"); if(!b) return; b.hidden = !o; if(!o){ b.innerHTML = ""; return; }
  b.innerHTML = "<button type=\"button\" class=\"ch-sugb\" data-act=\"chsugok\"><span class=\"cic\" style=\"--cc:"+catCol(o.c)+"\">"+icon(o.c)+"</span><span class=\"ch-sugt\"><b>"+esc(o.n)+"</b><small>"+(o.pl && o.pl.addr ? esc(o.pl.addr)+" · " : "")+"als Ort-Karte anhängen</small></span></button><button type=\"button\" class=\"ch-sugx\" data-act=\"chsugx\" aria-label=\"Vorschlag ausblenden\">✕</button>"; }
function chSugOk(){ var o = CHSUG.cur; if(!o) return; chSugSet(null);
  var put = function(pl){ if(!pl) return; chDraft = pl; renderChDraft(); var i = $("chIn"); if(i) try { i.focus({preventScroll:true}); } catch(e){} };
  if(o.pid) chPlaceFrom(o.tid, o.pid).then(put); else put(o.pl); }
// empfangene/gesendete Textnachricht mit Karten-Link (mit Koordinaten): Ort-Karte darunter
// Internetadressen im Text antippbar (Ferdinand 25.12.2026): http(s)://… und www.…; Satzzeichen am Ende gehören nicht dazu,
// eine schließende Klammer nur, wenn sie in der Adresse geöffnet wurde. Gleich im Kern der iPhone-App (ChatVerweise.swift).
var CHLNK = /(?:https?:\/\/|www\.)[^\s<>"']+/gi;
function chLinkEnde(u){ for(;;){ var c = u.slice(-1);
  if(/[.,;:!?*_“”„…]/.test(c) || (c===")" && u.split(")").length > u.split("(").length)) u = u.slice(0, -1); else return u; } }
function chLinkTxt(t){ var out = "", i = 0; t = String(t);
  t.replace(CHLNK, function(roh, o){ var vor = o ? t.charAt(o - 1) : ""; if(/[\wäöüß@./-]/i.test(vor)) return roh;   // mitten im Wort oder in einer E-Mail
    var u = chLinkEnde(roh), rest = u.replace(/^(https?:\/\/|www\.)/i, ""); if(!rest || (/^www\./i.test(u) && rest.indexOf(".") < 1)) return roh;
    out += esc(t.slice(i, o))+"<a class=\"ch-lnk\" href=\""+esc(/^www\./i.test(u) ? "https://"+u : u)+"\" target=\"_blank\" rel=\"noopener noreferrer nofollow\">"+esc(u)+"</a>"; i = o + u.length; return roh; });
  return (out + esc(t.slice(i))).replace(/\n/g, "<br>"); }
function chLinkCard(m){ if(!m.t || m.place || m.photo || m.day || m.t.indexOf("http") < 0) return ""; var L = chLinkPl(m.t); if(!L || L.la==null) return "";
  var key = m.id+"~l"; CHPL[key] = L; return chPlaceCard(L, esc(key)); }
/* ---------- Geteilte Orte eines Chats: alle Ort-Karten, Orte aus Links und Stopps geteilter Tage auf einer kleinen Karte mit Liste ---------- */
var CHPLS = {map:null, mks:[]};
function chPlsList(){ var out = [], hid = chHidden();
  var add = function(pl, key, m){ if(!pl || !hasLoc(pl)) return; if(out.some(function(x){ return dist(x.pl, pl) < 60 && norm(x.pl.n).slice(0, 6)===norm(pl.n).slice(0, 6); })) return; CHPL[key] = pl; out.push({pl:pl, key:key, from:m.from, at:m.at}); };
  chMsgs.slice().reverse().forEach(function(m){ if(hid[m.id]) return;
    if(m.place) add(m.place, m.id, m);
    if(m.day && m.day.st) m.day.st.forEach(function(st, i){ add(st, m.id+"~d"+i, m); });
    if(m.t && !m.place && m.t.indexOf("http") > -1){ var L = chLinkPl(m.t); if(L && L.la!=null) add(L, m.id+"~l", m); } });
  return out; }
function chPlsStop(){ CHPLS.mks.forEach(function(m){ m.remove(); }); CHPLS.mks = []; if(CHPLS.map){ try { CHPLS.map.remove(); } catch(e){} CHPLS.map = null; } }
function chPlsOpen(){ if(!chOpen) return; var L = chPlsList(), me = acct.user && acct.user.uid, cp = $("catPop");
  cp.innerHTML = "<div class=\"pop-card ch-pls\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Geteilte Orte\"><div class=\"pop-head\"><h4>Geteilte Orte"+(L.length ? " · "+L.length : "")+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    (L.length ? "<div class=\"ch-plsmap\" id=\"chPlsMap\"></div><div class=\"ls-list ch-plsl\">"+L.map(function(x, i){ var inT = chMatch(x.pl);
      return "<button type=\"button\" class=\"ls-row\" data-act=\"chplsgo\" data-k=\""+esc(x.key)+"\"><span class=\"ch-plsn\" style=\"--cc:"+catCol(x.pl.c)+"\">"+(i+1)+"</span><span class=\"ls-t\"><b>"+esc(x.pl.n)+"</b><small>"+esc((x.from===me ? "von dir" : "von "+chName(x.from))+" · "+chTime(x.at))+(inT ? " · ✓ in deiner Reise" : "")+"</small></span><span class=\"cic\" style=\"--cc:"+catCol(x.pl.c)+"\">"+icon(x.pl.c)+"</span></button>"; }).join("")+"</div>"
      : "<p class=\"note\">In diesem Chat wurden noch keine Orte geteilt. Teile einen Ort mit "+ic("pin", "ii")+" oder schick einen Karten-Link.</p>")+"</div>";
  cp.hidden = false; chPlsStop();
  var el = $("chPlsMap"); if(!el || !window.maplibregl) return;
  var b = new maplibregl.LngLatBounds(); L.forEach(function(x){ b.extend([x.pl.lo, x.pl.la]); });
  try {
    var m = CHPLS.map = mapDarkOn(new maplibregl.Map({container:el, style:STYLE_URL, bounds:b, fitBoundsOptions:{padding:40, maxZoom:15}, attributionControl:false, dragRotate:false, touchPitch:false, pitchWithRotate:false, maxPitch:0, fadeDuration:0, maxTileCacheSize:40, pixelRatio:Math.min(2, window.devicePixelRatio || 1)}));
    L.forEach(function(x, i){ var e = document.createElement("button"); e.type = "button"; e.className = "ch-plsmk"; e.style.setProperty("--cc", catCol(x.pl.c)); e.textContent = i+1; e.setAttribute("aria-label", x.pl.n);
      e.addEventListener("click", function(ev){ ev.stopPropagation(); var r = document.querySelector(".ch-plsl [data-k=\""+x.key+"\"]"); if(r){ r.scrollIntoView({block:"nearest", behavior:reduceMotion ? "auto" : "smooth"}); r.classList.remove("hl"); void r.offsetWidth; r.classList.add("hl"); } });
      CHPLS.mks.push(new maplibregl.Marker({element:e}).setLngLat([x.pl.lo, x.pl.la]).addTo(m)); });
  } catch(e){ el.remove(); }
}
/* ---------- Fotos vom Gerät im Chat (einzeln oder als Album bis 10) ----------
   Kostenlos in Firestore wie Sprachnachrichten: jedes Foto (max. 1600 px, JPEG) als eigenes Dokument chats/{cid}/msgs/{id} = {from, img}
   OHNE „at“ (die Verlaufsabfrage lädt es nie mit), geholt erst beim Ansehen. Die Nachricht trägt al = [{id, th (kleines Vorschaubild), w, h}].
   Bestehende msgs-Regeln genügen. */
var CHALMAX = 10, CHALT = {}, CHALF = {}, CHALST = {};   // CHALST: Foto liegt in Storage (al[i].st)
function chAlLbl(al){ var n = (al||[]).length; return n===1 ? "Foto" : n+" Fotos"; }
function chImgData(file, max, q, lim){ return new Promise(function(res, rej){ var url = URL.createObjectURL(file), im = new Image();
  im.onload = function(){ var k = Math.min(1, max/Math.max(im.naturalWidth, im.naturalHeight)), w = Math.max(1, Math.round(im.naturalWidth*k)), h = Math.max(1, Math.round(im.naturalHeight*k)), c = document.createElement("canvas");
    c.width = w; c.height = h; c.getContext("2d").drawImage(im, 0, 0, w, h); URL.revokeObjectURL(url);
    var qq = q, d = c.toDataURL("image/jpeg", qq); while(lim && d.length > lim && qq > 0.35){ qq -= 0.12; d = c.toDataURL("image/jpeg", qq); }
    if(lim && d.length > lim){ c.width = Math.round(w*0.7); c.height = Math.round(h*0.7); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); d = c.toDataURL("image/jpeg", 0.6); }
    res({d:d, w:w, h:h}); };
  im.onerror = function(){ URL.revokeObjectURL(url); rej(new Error("Bild")); }; im.src = url; }); }
function chAlPick(files){ if(!chOpen && !chNewOn) return; if(chNurText()){ chTxtHinweis(); return; }
  var cur0 = chDraft && chDraft.al ? chDraft.al : [], room = CHALMAX - cur0.length; if(room <= 0){ toast("Höchstens "+CHALMAX+" Fotos auf einmal", false); return; }
  if(files.length > room) toast("Höchstens "+CHALMAX+" Fotos auf einmal – "+room+" übernommen", false);
  Promise.all(files.slice(0, room).map(function(f){ return Promise.all([chImgData(f, 1600, 0.8, 900000), chImgData(f, 260, 0.6), photoMeta(f).catch(function(){ return {}; })]).then(function(r){ var o = {d:r[0].d, th:r[1].d, w:r[0].w, h:r[0].h}, lg = r[2] && r[2].gps && chFvLage(r[2].gps.la, r[2].gps.lo); if(lg){ o.la = lg.la; o.lo = lg.lo; } return o; }, function(){ return null; }); })).then(function(L){
    L = L.filter(Boolean); if(!L.length){ toast("Fotos konnten nicht gelesen werden", false); return; }
    chDraft = {al:(chDraft && chDraft.al ? chDraft.al : []).concat(L), ort:chDraft && chDraft.al ? !!chDraft.ort : CHFV_ORT}; renderChDraft(); var i = $("chIn"); if(i) try { i.focus({preventScroll:true}); } catch(e){} }); }
// „Ort“ nur, wenn ein Foto GPS-Metadaten hat: an = Aufnahmeort geht als Info am Foto mit (al[i].la/lo), keine eigene Standort-Nachricht
function chAlDraftHTML(o){ var ort = o.al.some(function(it){ return it.la!=null; });
  return "<div class=\"ch-alds\">"+o.al.map(function(it, i){ return "<span class=\"ch-ald\"><img src=\""+imgQ(it.th)+"\" alt=\"\"><button type=\"button\" class=\"ch-drx\" data-act=\"chalx\" data-i=\""+i+"\" aria-label=\"Foto entfernen\">✕</button></span>"; }).join("")+
    (ort ? "<button type=\"button\" class=\"ch-alort"+(o.ort ? " on" : "")+"\" id=\"chAlOrt\" data-act=\"chalort\" aria-pressed=\""+!!o.ort+"\" aria-label=\"Aufnahmeort mitsenden\">"+ic("pin", "ii")+" Ort</button>" : "")+"</div>"; }
// Fotos sofort wie WhatsApp (Ferdinand 17.12.2026): die Blase steht gleich im Verlauf (eigene Bilder, Ladekreis), die Dateien laden
// im Hintergrund hoch, dann wird die Nachricht mit vorher vergebener Kennung geschrieben und löst die wartende Blase ab
var CHPEND = {};
function chPend(){ var ids = {}; chMsgs.forEach(function(m){ ids[m.id] = 1; }); return (CHPEND[chOpen] || []).filter(function(m){ return !ids[m.id]; }); }
function chPendDel(cid, id){ CHPEND[cid] = (CHPEND[cid] || []).filter(function(m){ return m.id!==id; }); if(chOpen===cid) renderChMsgs(); }
function chAlSend(txt){ var me = acct.user.uid, cid = chOpen, L = chDraft.al.slice(), ort = !!chDraft.ort, inp = $("chIn");
  chNewDone(chPartner(cid)); var items = L.map(function(it){ var id = uid("al"); CHALF["ca:"+cid+":"+id] = it.d; var o = {id:id, th:it.th, w:it.w, h:it.h}; if(ort && it.la!=null){ o.la = it.la; o.lo = it.lo; } return o; });
  var msg = {from:me, t:txt, at:Date.now(), al:items}, re = chRe; if(re) msg.re = re; CHTYP.at = 0;
  chDraft = null; if(inp){ inp.value = ""; chGrow(); } renderChDraft(); chRe = null; renderChRe(); chSugSet(null); chDrSave();
  chAlGo(cid, msg, L); }
/* Hochladen und schreiben (auch für „erneut senden“). Der Zeitstempel entsteht erst beim Schreiben: mit der Zeit vom Tippen lag eine lange
   hochgeladene Nachricht vor der Lesestelle der anderen – sie bekamen keinen Ungelesen-Punkt, und die Übersicht sprang zurück (25.12.2026) */
function chAlGo(cid, msg, L){ var me = msg.from, items = msg.al, mref = chMsgsCol(cid), mdoc = mref.doc();
  (CHPEND[cid] = CHPEND[cid] || []).push(Object.assign({id:mdoc.id, pend:1}, msg)); if(chOpen===cid) renderChMsgs(true);
  // seit 13.12.2026: Bild als Datei chats/{cid}/img/{id} in Storage (al[i].st = 1, Regeln (4)); geht das nicht, wie früher als Dokument {from, img}
  var viaFs = function(){ return Promise.all(L.map(function(it, i){ delete items[i].st; return mref.doc(items[i].id).set({from:me, img:it.d}); })); };
  (spOn() ? Promise.all(L.map(function(it, i){ return items[i].st ? null : spPut("chats/"+cid+"/img/"+items[i].id, d2blob(it.d), {contentType:"image/jpeg", customMetadata:{by:me}}).then(function(){ items[i].st = 1; }); }))
    .catch(function(e){ errNote("Storage-Upload Chatfoto: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); return viaFs(); }) : viaFs()).then(function(){
    var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch(), typ = {}; typ[me] = 0; msg.at = Date.now();
    b.set(cref, chDocSet(cid, Object.assign({at:msg.at, last:{t:(msg.t||"").slice(0, 140), from:me, at:msg.at, place:chAlLbl(items), ph:true}, typ:typ}, erwSet(cid, msg))), {merge:true});
    b.set(mdoc, msg); return b.commit(); }).then(function(){ chPendDel(cid, mdoc.id); chErrNeu(cid); }, function(e){ chPendDel(cid, mdoc.id); chFailAdd(cid, msg, e, {al:L}); }); }
// Verlauf war nicht lesbar (z. B. neuer Chat): nach dem ersten Senden neu verbinden, Entwurf bleibt
function chErrNeu(cid){ if(!chMsgErr || chOpen!==cid) return; var dr = chDraft; chOpenConv(cid); chDraft = dr; renderChDraft(); }
// Raster wie bei Instagram/iMessage: 1 groß, 2 nebeneinander, 3 = eins groß + zwei, ab 4 ein 2×2-Raster mit „+n“
function chAlHTML(m, extra){ if(chNurText() && !m.pend) return chAlTxtHTML(m, extra);   // Speicherkonzept 17.12.2026 (08k)
  var al = m.al || [], n = al.length, k = esc(m.id), cid = chOpen; if(!n) return "";
  var show = al.slice(0, 4), cls = n===1 ? "n1" : n===2 ? "n2" : n===3 ? "n3" : "n4";
  al.forEach(function(it){ if(it.st) CHALST["ca:"+cid+":"+it.id] = 1; });
  return "<div class=\"ch-al "+cls+"\">"+show.map(function(it, i){ var key = "ca:"+cid+":"+it.id; CHALT[key] = it.th; var src = CHALF[key] || it.th;
    return "<button type=\"button\" class=\"ch-alc\" data-act=\"chalv\" data-k=\""+k+"\" data-i=\""+i+"\" aria-label=\"Foto "+(i+1)+" von "+n+" ansehen\""+(n===1 && it.w && it.h ? " style=\"aspect-ratio:"+Math.max(0.6, Math.min(1.8, it.w/it.h)).toFixed(3)+"\"" : "")+"><img src=\""+imgQ(src)+"\" alt=\"\">"+(i===3 && n > 4 ? "<b>+"+(n-4)+"</b>" : "")+"</button>"; }).join("")+(extra || "")+
    (m.pend ? "<span class=\"ch-up\" aria-label=\"Wird gesendet\"><i></i></span>" : "")+"</div>"; }
function chAlView(mid, i){ var m = chMsgById(mid); if(!m || !m.al) return; chFvOpen(mid, i); }   // Fotoansicht wie WhatsApp (08l, 18.12.2026)
/* Foto als data:-Adresse zum Weiterleiten, Teilen, Sichern … Aus Storage geladene Fotos liegen als blob:-Adresse vor, damit scheiterte das alles
   mit „atob …“, sobald man das Foto einmal angesehen hatte oder es nicht selbst geschickt hatte (seit 13.12., behoben 25.12.2026) */
function chAlDaten(key){ return chAlGet(key).then(function(u){ return u && u.slice(0, 5)==="blob:" ? fetch(u).then(function(r){ return r.blob(); }).then(blob2d) : u; }); }
function chAlGet(key){ if(CHALF[key]) return Promise.resolve(CHALF[key]); if(!fbDb) return Promise.resolve(null); var p = key.split(":");
  if(CHALST[key]) return spLoad("chats/"+p[1]+"/img/"+p[2]).then(function(u){ CHALF[key] = u; return u; }, function(){ return null; });
  return fbDb.collection("chats").doc(p[1]).collection("msgs").doc(p[2]).get().then(function(d){ var v = d.exists && d.data(); if(!v || typeof v.img!=="string") return null; CHALF[key] = v.img; return v.img; }, function(){ return null; }); }
/* Chat-Dokument beim Senden ergänzen: Zweier-Chat mit members/names (legt ihn bei Bedarf an), Gruppe nur at/last/read/typ (Mitglieder bleiben) */
function chIsGrp(cid){ var c = CH.byId[cid]; return !!(c && c.grp) || /^g[a-z0-9]+$/i.test(String(cid||"")) && String(cid).indexOf("_") < 0; }
function chDocSet(cid, o){ if(chIsGrp(cid)) return o; var me = acct.user.uid, u = chPartner(cid), names = {}; names[me] = (PROF && PROF.name) || ""; names[u] = chName(u);
  return Object.assign({members:[me, u].sort(), names:names}, o); }
/* ---------- Abstimmungen: Frage + 2–6 Antworten (Mehrfachauswahl wählbar); Stimmen als pv.{uid} = [Antwort-Nummern] an der Nachricht.
   Antworten mit Namen eines eigenen Orts tragen den Ort mit – übernommen wird nur von Hand (Einplanen/Karte), nie automatisch.
   Fremde Stimmen brauchen die Firestore-Regel „pv nur eigener Eintrag“ (wie Reaktionen). Der Ersteller kann die Abstimmung beenden (end). */
var CHPOLL = null;
function chPollNew(){ if(!chOpen || chGone(chPartner(chOpen))) { if(chNewOn) toast("Gib zuerst oben den Namen eines Freundes ein", false); return; }
  // halb ausgefüllt weggewischt oder geschlossen: beim nächsten Öffnen im selben Chat steht alles noch da, bis sie gesendet ist (Ferdinand 25.12.2026)
  if(!(CHPOLL && CHPOLL.cid===chOpen && CHPOLL.me===chMe() && (CHPOLL.q.trim() || CHPOLL.o.some(function(x){ return x.trim(); })))) CHPOLL = {q:"", o:["", ""], mu:false, cid:chOpen, me:chMe()};
  chPollRender(true); }
function chPollKeep(){ if(!CHPOLL) return; var q = $("pollQ"); if(q) CHPOLL.q = q.value; document.querySelectorAll("#catPop .poll-o").forEach(function(e, i){ CHPOLL.o[i] = e.value; }); }
function chPollOk(){ return CHPOLL && CHPOLL.q.trim() && CHPOLL.o.filter(function(x){ return x.trim(); }).length >= 2; }
// first: neu geöffnet (Frage fokussieren), sonst nach „Antwort hinzufügen“ die neue Antwort
function chPollRender(first, noFocus){ var focus = first; if(!CHPOLL) return; var cp = $("catPop"), P0 = CHPOLL;
  cp.innerHTML = "<div class=\"pop-card ch-pollc\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Abstimmung\"><div class=\"pop-head\"><h4>Abstimmung</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<label class=\"poll-lb\" for=\"pollQ\">Frage</label><input type=\"text\" id=\"pollQ\" class=\"poll-q\" maxlength=\"200\" placeholder=\"z. B. Wohin heute Abend?\" value=\""+esc(P0.q)+"\">"+
    "<div class=\"poll-lb\">Antworten</div><ol class=\"poll-ol\">"+P0.o.map(function(o, i){ return "<li><span class=\"poll-no\" aria-hidden=\"true\">"+(i+1)+"</span><input type=\"text\" class=\"poll-o\" maxlength=\"100\" aria-label=\"Antwort "+(i+1)+"\" placeholder=\"Text oder Name eines Orts\" value=\""+esc(o)+"\"><button type=\"button\" class=\"grip\" aria-label=\"Antwort "+(i+1)+" ziehen zum Verschieben (oder Pfeiltasten)\" title=\"Ziehen zum Verschieben\">"+GRIPSVG+"</button></li>"; }).join("")+
    (P0.o.length < 6 ? "<li><button type=\"button\" class=\"poll-add\" data-act=\"chpolladd\"><span class=\"poll-no\">"+ic("plus")+"</span>Antwort hinzufügen</button></li>" : "")+"</ol>"+
    "<button type=\"button\" class=\"poll-mu\" id=\"pollMu\" data-act=\"chpollmu\" role=\"switch\" aria-checked=\""+!!P0.mu+"\"><span><b>Mehrere Antworten erlauben</b><small>"+(P0.mu ? "An – jeder kann mehrere Antworten wählen" : "Aus – jeder wählt eine Antwort")+"</small></span><em class=\"sw-mini"+(P0.mu ? " on" : "")+"\" aria-hidden=\"true\"></em></button>"+
    "<div class=\"pf-acts\"><button type=\"button\" class=\"btn\" data-act=\"chpollsend\""+(chPollOk() ? "" : " disabled")+">Senden</button></div></div>";
  cp.hidden = false; if(noFocus) return; var f = focus ? $("pollQ") : cp.querySelectorAll(".poll-o")[P0.o.length-1]; if(f) try { f.focus({preventScroll:true}); } catch(e){} }
// Antworten beim Erstellen verschieben: Griff ziehen (wie im Tagesplan) oder Pfeiltasten
function chPollMove(from, to){ chPollKeep(); if(!CHPOLL || from===to || to<0 || to>=CHPOLL.o.length) return false; CHPOLL.o.splice(to, 0, CHPOLL.o.splice(from, 1)[0]); chPollRender(false, true);
  var g = document.querySelectorAll("#catPop .poll-ol .grip")[to]; if(g) try { g.focus({preventScroll:true}); } catch(e){} return true; }
(function(){ var d = null;
  function start(g, y, id){ var li = g.closest("li"), items = Array.prototype.slice.call(document.querySelectorAll("#catPop .poll-ol li")).filter(function(x){ return x.querySelector(".poll-o"); });
    var from = items.indexOf(li); if(from<0) return; chPollKeep(); var ae = document.activeElement; if(ae && ae.classList && ae.classList.contains("poll-o")) ae.blur();
    d = {id:id, y0:y, li:li, items:items, from:from, to:from, rects:items.map(function(x){ var r = x.getBoundingClientRect(); return {top:r.top, h:r.height}; })};
    li.parentNode.classList.add("sorting"); li.classList.add("drag"); }
  function move(y){ if(!d) return; var dy = y - d.y0, r = d.rects[d.from], mid = r.top + r.h/2 + dy, to = d.from;
    d.li.style.transform = "translateY("+dy+"px)";
    d.rects.forEach(function(q, j){ var c = q.top + q.h/2; if(j > d.from && mid > c) to = j; if(j < d.from && mid < c && to > j) to = j; });
    d.items.forEach(function(x, j){ if(j===d.from) return; var sh = (d.from < to && j > d.from && j <= to) ? -r.h : (to < d.from && j >= to && j < d.from) ? r.h : 0; x.style.transform = sh ? "translateY("+sh+"px)" : ""; });
    d.to = to; }
  function stop(id){ if(!d || id!==d.id) return; var from = d.from, to = d.to; d.items.forEach(function(x){ x.style.transform = ""; }); d.li.classList.remove("drag"); d.li.parentNode.classList.remove("sorting"); d = null; chPollMove(from, to); }
  function pg(e){ var g = e.target.closest && e.target.closest(".grip"); return g && g.closest(".ch-pollc .poll-ol") ? g : null; }
  document.addEventListener("pointerdown", function(e){ if(e.pointerType==="touch" || e.button>0) return; var g = pg(e); if(!g) return; e.preventDefault(); start(g, e.clientY, e.pointerId); try { g.setPointerCapture(e.pointerId); } catch(_){} });
  document.addEventListener("pointermove", function(e){ if(d && e.pointerId===d.id) move(e.clientY); });
  document.addEventListener("pointerup", function(e){ stop(e.pointerId); }); document.addEventListener("pointercancel", function(e){ stop(e.pointerId); });
  document.addEventListener("touchstart", function(e){ var g = pg(e); if(!g || e.touches.length!==1 || d) return; e.preventDefault(); start(g, e.touches[0].clientY, "t"); }, {passive:false});
  document.addEventListener("touchmove", function(e){ if(!d || d.id!=="t") return; e.preventDefault(); move(e.touches[0].clientY); }, {passive:false});
  document.addEventListener("touchend", function(){ stop("t"); }); document.addEventListener("touchcancel", function(){ stop("t"); });
  document.addEventListener("keydown", function(e){ var g = pg(e); if(!g || (e.key!=="ArrowUp" && e.key!=="ArrowDown")) return; e.preventDefault();
    var i = Array.prototype.indexOf.call(document.querySelectorAll("#catPop .poll-ol .grip"), g); chPollMove(i, e.key==="ArrowUp" ? i-1 : i+1); });
})();
document.addEventListener("input", function(e){ if(!CHPOLL || !e.target.closest || !e.target.closest(".ch-pollc")) return; chPollKeep(); var b = document.querySelector("#catPop [data-act=chpollsend]"); if(b) b.disabled = !chPollOk(); });
function chPollPl(txt){ var h = chNameHit(txt); if(!h || norm(h.n).trim()!==norm(txt).trim()) return null; var p = S.trips[h.tid].places[h.pid]; return {n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||""}; }
function chPollSend(){ chPollKeep(); if(!chPollOk() || !chOpen || !fbDb || !acct.user) return; var me = acct.user.uid, now = Date.now(), cid = chOpen;
  var o = CHPOLL.o.map(function(x){ return x.trim(); }).filter(Boolean).map(function(x){ var r = {t:x}, pl = chPollPl(x); if(pl) r.pl = pl; return r; });
  var poll = {q:CHPOLL.q.trim(), o:o, mu:!!CHPOLL.mu}; CHPOLL = null; closeCatPop(); chNewDone(chPartner(cid));
  var msg = {from:me, t:"", at:now, poll:poll};   // scheitert es, steht sie mit rotem ! im Chat und lässt sich erneut senden (25.12.2026)
  chCommit(cid, msg).catch(function(e){ chFailAdd(cid, msg, e); }); }
/* Abstimmung normalisiert: o = Antworten mit Schlüssel (alt: Index; Platzhalter-Abstimmung v2: Ort-ID, Antworten = Alternativen des Platzhalters,
   auch nachträglich hinzugefügte, Ferdinand 11.12.2026), pv = Stimmen je Person als Liste von Schlüsseln */
function chPollNorm(m){ var P0 = m.poll || {}, pv = m.pv || {}, out = {o:[], pv:{}};
  if(P0.v===2){ var have = {}, cur = rcSlotAltsOf(P0);
    (P0.o||[]).forEach(function(o){ if(!o || !o.pid || have[o.pid] || (cur && cur.ids.indexOf(o.pid) < 0)) return; have[o.pid] = 1; out.o.push(Object.assign({}, o, {key:o.pid})); });
    if(cur) cur.list.forEach(function(o){ if(!have[o.pid]){ have[o.pid] = 1; out.o.push(Object.assign({}, o, {key:o.pid})); } });
    Object.keys(pv).forEach(function(u){ if(Array.isArray(pv[u])) out.pv[u] = pv[u].filter(function(x){ return have[x]; }); });
  } else { (P0.o||[]).forEach(function(o, i){ out.o.push(Object.assign({}, typeof o==="object" ? o : {t:o}, {key:i})); }); Object.keys(pv).forEach(function(u){ if(Array.isArray(pv[u])) out.pv[u] = pv[u]; }); }
  return out; }
// aktuelle Alternativen des Platzhalters einer Abstimmung (null = Reise/Platzhalter hier nicht vorhanden)
function rcSlotAltsOf(P0){ var lid = P0.trip && rcLocal(P0.trip); if(!lid) return null;
  return rcWithTrip(lid, function(){ var s = P(P0.ph); if(!s || s.k!=="slot") return null; var ids = slotAlts(P0.ph);
    return {ids:ids, list:ids.map(function(a){ var q = P(a), r = {t:q.n, pid:a}; if(hasLoc(q)) r.pl = {n:q.n, c:q.c, la:+q.la, lo:+q.lo, addr:q.addr||""}; return r; })}; }) || null; }
function chPollHTML(m){ var P0 = m.poll, me = acct.user && acct.user.uid, N = chPollNorm(m), pv = N.pv, k = esc(m.id), cnt = N.o.map(function(){ return 0; }), who = N.o.map(function(){ return []; }), voters = 0;
  var ix = {}; N.o.forEach(function(o, i){ ix[o.key] = i; });
  Object.keys(pv).forEach(function(u){ var a = pv[u]; if(!a.length) return; voters++; a.forEach(function(x){ var i = ix[x]; if(i!=null){ cnt[i]++; who[i].push(u); } }); });
  var mine = pv[me] || [], max = cnt.length ? Math.max.apply(null, cnt) : 0, gone = chGone(chPartner(chOpen));
  var SL = P0.ph ? rcSlotState(P0) : undefined, cv = SL && (SL.vote || SL.vend), end = !!P0.end || !!(P0.v===2 && SL && (SL.pick || (cv && cv!==m.id) || SL.vend)), lead = -1, sv2 = !!(P0.ph && P0.v===2 && SL && !SL.ro && !end); if(SL && !SL.ro && max > 0 && cnt.filter(function(x){ return x===max; }).length===1) lead = cnt.indexOf(max);
  return "<div class=\"ch-poll"+(P0.ph ? " rc-poll" : "")+"\"><div class=\"ch-pollh\">"+ic("poll", "ii")+"<b>"+esc(P0.q)+"</b></div>"+(P0.ph ? "<small class=\"rc-pollk\">Platzhalter im Tagesplan · Übernehmen nur von Hand</small>" : "")+
    N.o.map(function(o, i){ var pc = voters ? Math.round(cnt[i]/voters*100) : 0, on = mine.indexOf(o.key) > -1, key = m.id+"~p"+i; if(o.pl) CHPL[key] = o.pl;
      return "<div class=\"ch-pollr"+(on ? " on" : "")+(end && cnt[i]===max && max ? " win" : "")+"\"><button type=\"button\" class=\"ch-pollb\""+(end || gone ? " disabled" : " data-act=\"chvote\" data-k=\""+k+"\" data-i=\""+esc(String(o.key))+"\"")+" aria-pressed=\""+on+"\" style=\"--p:"+pc+"%\"><span class=\"ch-pollck\">"+(on ? "✓" : "")+"</span><span class=\"ch-pollt\">"+(o.pl ? "<span class=\"cic\" style=\"--cc:"+catCol(o.pl.c)+"\">"+icon(o.pl.c)+"</span>" : "")+esc(o.t)+"</span>"+(who[i].length ? "<span class=\"ch-pollav\" aria-hidden=\"true\">"+who[i].slice(0, 3).map(function(u){ return u===me ? chAv(u, "ch-av xs me") : chAv(u, "ch-av xs"); }).join("")+"</span>" : "")+"<span class=\"ch-polln\" data-roll=\"poll:"+k+":"+i+"\">"+cnt[i]+"</span></button>"+
        (o.pl ? "<button type=\"button\" class=\"dc-map ch-map\" data-act=\"chmap\" data-k=\""+esc(key)+"\" aria-label=\"Auf der Karte zeigen\">"+MAPGO+"</button>"+(isRO() || P0.ph || chMatch(o.pl) ? "" : "<button type=\"button\" class=\"dc-map ch-map\" data-act=\"chplan\" data-k=\""+esc(key)+"\" aria-label=\""+esc(o.t)+" einplanen\" title=\"Einplanen\">"+ic("cal")+"</button>") : "")+
        (P0.ph && SL && SL.pick===o.pid ? "<span class=\"rc-took\">"+ic("ok")+"Übernommen</span>" : P0.ph && !sv2 && i===lead && SL.pick!==o.pid ? "<button type=\"button\" class=\"rc-take\" data-act=\"rcslottake\" data-k=\""+k+"\" data-i=\""+i+"\" >„"+esc(o.t)+"“ übernehmen</button>" : "")+
        "</div>"; }).join("")+
    "<div class=\"ch-pollf\"><small>"+voters+(voters===1 ? " Stimme" : " Stimmen")+(P0.mu ? " · Mehrfachauswahl" : "")+(end ? " · beendet" : "")+(P0.ph && SL===null ? " · Platzhalter nicht mehr da" : P0.ph && SL && !SL.ro && max > 0 && lead < 0 && !SL.pick ? " · Gleichstand" : "")+"</small>"+(voters ? "<button type=\"button\" class=\"tf-link\" data-act=\"chpollwho\" data-k=\""+k+"\">Stimmen ansehen</button>" : "")+(sv2 || (m.from===me && !end) ? "<button type=\"button\" class=\"tf-link\" data-act=\"chpollend\" data-k=\""+k+"\">Beenden</button>" : "")+"</div>"+
    // Platzhalter-Abstimmung: Übernehmen wie in der Platzhalter-Karte über die Auswahl-Seite, nie mit einem Tipp (Ferdinand 11.12.2026)
    (sv2 && !gone ? "<button type=\"button\" class=\"rc-takeall\" data-act=\"rctakeopen\" data-k=\""+k+"\">Auswählen und übernehmen</button>" : "")+"</div>"; }
// Übersicht: je Antwort, wer sie gewählt hat
function chPollWho(id){ var m = chMsgById(id); if(!m || !m.poll) return; var me = acct.user && acct.user.uid, pv = m.pv || {}, cp = $("catPop");
  var N = chPollNorm(m), ix = {}; N.o.forEach(function(o, i){ ix[o.key] = i; }); pv = N.pv;
  var who = N.o.map(function(){ return []; }); Object.keys(pv).forEach(function(u){ pv[u].forEach(function(x){ var i = ix[x]; if(i!=null) who[i].push(u); }); });
  cp.innerHTML = "<div class=\"pop-card ask-card ch-pollwho\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Stimmen\"><div class=\"pop-head\"><h4>Stimmen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"ch-pwq\">"+esc(m.poll.q)+"</p>"+N.o.map(function(o, i){ var L = who[i].sort(function(a, b){ return (b===me) - (a===me) || String(chName(a)).localeCompare(chName(b)); });
      return "<div class=\"ch-pws\"><div class=\"poll-lb\"><span>"+esc(o.t)+"</span><span>"+L.length+(L.length===1 ? " Stimme" : " Stimmen")+"</span></div>"+
        (L.length ? "<div class=\"ls-list ch-pwl\">"+L.map(function(u){ return "<div class=\"ls-row\""+pfoA(u)+">"+chAv(u, "ch-av sm")+"<span class=\"ls-t\"><b>"+esc(u===me ? "Du" : chName(u))+"</b></span></div>"; }).join("")+"</div>" : "<p class=\"note ch-pwn\">Noch niemand</p>")+"</div>"; }).join("")+"</div>";
  cp.hidden = false; }
function chVote(id, i){ var me = acct.user && acct.user.uid, m = chMsgById(id); if(!me || !m || !m.poll || m.poll.end || !chOpen || !fbDb) return;
  if(m.poll.v===2) i = String(i); else i = +i;
  var alt = m.pv, a = pollToggle(m, me, i); renderChMsgs(false);
  if(a.length && m.from && m.from!==me) chEvSend(chOpen, {k:"pv", to:m.from, mid:id, t:String(m.poll.q||"").slice(0, 80), o:pollNames(m, a)});
  var o = {}; o["pv."+me] = a; fbDb.collection("chats").doc(chOpen).collection("msgs").doc(id).update(o).catch(function(){ m.pv = alt; renderChMsgs(false); toast("Stimme nicht gespeichert", false); }); }
// Stimme umschalten (lokal), liefert die neue Liste; Mehrfachauswahl oder eine Stimme
function pollToggle(m, me, x){ var a = ((m.pv || {})[me] || []).slice(), j = a.indexOf(x);
  if(m.poll.mu){ if(j > -1) a.splice(j, 1); else a.push(x); a.sort(); } else a = j > -1 ? [] : [x];
  m.pv = Object.assign({}, m.pv); m.pv[me] = a; return a; }
function pollNames(m, a){ var N = chPollNorm(m); return a.map(function(k){ var x = N.o.filter(function(o){ return o.key===k; })[0]; return x ? x.t : ""; }).filter(Boolean).join(", ").slice(0, 80); }
/* Beenden nur mit Rückfrage; Platzhalter-Abstimmung: auswählen und übernehmen oder ohne Übernahme beenden – alle Mitreisenden (Ferdinand 11.12.2026) */
function chPollEndAsk(id){ var m = chMsgById(id); if(!m || !m.poll) return; var P0 = m.poll, SL = P0.ph && P0.v===2 ? rcSlotState(P0) : null;
  if(SL && !SL.ro) askChoice("Abstimmung beenden?", "Wählst du jetzt eine Alternative, wird sie in den Tagesplan übernommen. Ohne Auswahl bleibt der Platzhalter offen.", [
    {lbl:"Auswählen und übernehmen", fn:function(){ rcTakeOpen(id); }},
    {lbl:"Ohne Übernahme beenden", cls:"del", fn:function(){ rcPollStop(id); }}]);
  else askConfirm("Abstimmung beenden?", "Danach kann niemand mehr abstimmen.", "Beenden", function(){ chPollEnd(id); }); }
// Übernehmen-Seite der Platzhalter-Karte aus dem Reisechat (Reise darf eine andere als die gerade gewählte sein)
function rcTakeOpen(id){ var m = chMsgById(id); if(!m || !m.poll || !m.poll.ph) return; var P0 = m.poll, lid = rcLocal(P0.trip); if(!lid) return; SLOTPV[m.id] = m;
  var sel = rcWithTrip(lid, function(){ var s = P(P0.ph); if(!s || s.k!=="slot" || isRO()) return null; var V = slotVoteState(s), pk = s.pick && dayOf(s.pick) ? rootOf(s.pick) : ""; return (V && V.msg && V.lead) || pk || ""; });
  if(sel===null || sel===undefined){ toast("Platzhalter gibt es nicht mehr", false); return; }
  SLOTTK = {sid:P0.ph, lid:lid, sel:sel}; slotTakeRender(); }
// ohne Übernahme beenden: Platzhalter merkt das Ende (vote.end), Absender setzt zusätzlich poll.end, Notiz im Chat
function rcPollStop(id){ var m = chMsgById(id); if(!m || !m.poll || !m.poll.ph) return; var P0 = m.poll, lid = rcLocal(P0.trip); if(!lid) return; SLOTPV[m.id] = m;
  var n = rcWithTrip(lid, function(){ var s = P(P0.ph); if(!s || s.k!=="slot" || isRO() || !s.vote || s.vote.m!==id) return ""; s.vote = Object.assign({}, s.vote, {end:Date.now()}); return s.n; }, true);
  if(!n){ toast("Abstimmung nicht beendet", false); return; }
  rcWithTrip(lid, function(){ rcSlotSys({k:"pollend", n:n}, id); });
  if(m.from===(acct.user && acct.user.uid)) m.poll = Object.assign({}, m.poll, {end:true});
  renderAll(); renderChMsgs(false); }
function chPollEnd(id){ var m = chMsgById(id); if(!m || !m.poll || !chOpen || !fbDb) return; m.poll = Object.assign({}, m.poll, {end:true}); renderChMsgs(false);
  fbDb.collection("chats").doc(chOpen).collection("msgs").doc(id).update({"poll.end":true}).catch(function(){ toast("Beenden fehlgeschlagen", false); }); }
/* ---------- Gruppenchats (selbst erstellt, nie automatisch) ----------
   chats/{g…} = {grp:true, name, members, admin (Ersteller), names, at, last, read}. Kennung „g“ + Zufall ohne „_“ (Zweier-Chats: „uidA_uidB“).
   Mitglieder: nur Freunde des Erstellers (beim Erstellen/Hinzufügen), höchstens 32. Hinzufügen/Entfernen: Ersteller; Verlassen: jeder; Name: jedes Mitglied.
   Systemzeilen als Nachricht mit sys = {k:"new"|"add"|"rm"|"leave"|"ren", u:[…], n}. Braucht die neuen Firestore-Regeln (Gruppen). */
var CHGMAX = 32, CHGN = null;
function chGrpName(c){ if(c.name) return c.name; if(c.trip) return rcTripName(c); var me = acct.user && acct.user.uid; return (c.members||[]).filter(function(u){ return u!==me; }).slice(0, 3).map(function(u){ return chName(u); }).join(", ") || "Gruppe"; }
function chGrpAv(c, cls){ if(!c.pic || !c.id) return chGrpAv0(c, cls); var d = chGpBild(c); return d ? "<img class=\""+cls+"\" data-gpic src=\""+imgQ(d)+"\" alt=\"\">" :
  chGrpAv0(c, cls).replace("<span ", "<span data-gp=\""+esc(c.id+"|"+c.pic+"|"+cls)+"\" "); }   // eigenes Gruppenbild (08v), bis es geladen ist wie ohne
function chGrpAv0(c, cls){ var me = acct.user && acct.user.uid, us = (c.members||[]).filter(function(u){ return u!==me; }).slice(0, 2);
  if(c.trip) return "<span class=\""+cls+" init gi rc\">"+ic("trip")+"</span>";
  if(us.length < 2) return "<span class=\""+cls+" init gi\">"+ic("friends")+"</span>";
  return "<span class=\""+cls+" ch-gav\">"+chAv(us[0], "ch-gav1")+chAv(us[1], "ch-gav2")+"</span>"; }
function chSysText(m){ var s = m.sys || {}, me = acct.user && acct.user.uid, who = m.from===me ? "Du" : chName(m.from), us = (s.u||[]).map(function(u){ return u===me ? "dich" : chName(u); }).join(", ");
  return s.k==="slot" ? who+(m.from===me ? " hast" : " hat")+" „"+(s.a||"")+"“ für „"+(s.n||"")+"“ übernommen" : s.k==="pollend" ? who+(m.from===me ? " hast" : " hat")+" die Abstimmung zu „"+(s.n||"")+"“ ohne Übernahme beendet" : s.k==="slotalt" ? who+(m.from===me ? " hast" : " hat")+" „"+(s.a||"")+"“ als Alternative für „"+(s.n||"")+"“ hinzugefügt – steht in der Abstimmung" : s.k==="trip" ? who+(m.from===me ? " hast" : " hat")+" den Reisechat erstellt – alle Mitreisenden sind dabei" : s.k==="new" ? who+(m.from===me ? " hast" : " hat")+" die Gruppe „"+(s.n||"")+"“ erstellt" : s.k==="add" ? who+(m.from===me ? " hast " : " hat ")+us+" hinzugefügt" : s.k==="rm" ? who+(m.from===me ? " hast " : " hat ")+us+" entfernt" : s.k==="leave" ? who+(m.from===me ? " hast" : " hat")+" die Gruppe verlassen" : s.k==="ren" ? who+(m.from===me ? " hast" : " hat")+" die Gruppe in „"+(s.n||"")+"“ umbenannt" : s.k==="pic" ? who+(m.from===me ? " hast" : " hat")+(s.n ? " das Gruppenbild entfernt" : " das Gruppenbild geändert") : ""; }
function chGrpNew(){ if(!acct.user) return; if(FR.friends.length < 2){ toast("Für eine Gruppe brauchst du mindestens zwei Freunde", false); return; } CHGN = {n:"", sel:{}, tab:"f"}; if(FRS.grpn) FRS.grpn.q = ""; chGrpNewRender(true); }
function chGrpKeep(){ var i = $("grpN"); if(i && CHGN) CHGN.n = i.value; }
/* Entwurf B (Ferdinand 09.12.2026, Punkt 8): Gewählte als runde Profilbilder oben (× zum Entfernen, „n gewählt“), Umschalter Freunde | Gruppen,
   darunter eine Insel: Freunde mit Suche und Kreis-Häkchen, Gruppen mit Bildern, Mitgliedernamen und Kreis-Häkchen (ganze Gruppe an/ab). */
var CHGCK = "<svg viewBox=\"0 0 13 13\" aria-hidden=\"true\"><path d=\"M2.6 6.9l2.6 2.6 5.2-5.8\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>",
  CHGX = "<svg viewBox=\"0 0 9 9\" aria-hidden=\"true\"><path d=\"M1.2 1.2l6.6 6.6M7.8 1.2L1.2 7.8\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.4\" stroke-linecap=\"round\"/></svg>";
function chGrpGroups(){ var ok = {}; FR.friends.forEach(function(f){ if(f.uid) ok[f.uid] = 1; });
  return FG.map(function(g){ return {g:g, u:(g.m||[]).filter(function(u){ return ok[u]; })}; }).filter(function(x){ return x.u.length; }); }
function chGrpGroupsHTML(gs){ return "<div class=\"chg-isl chg-gl\" role=\"list\">"+gs.map(function(x){ var on = x.u.every(function(u){ return CHGN.sel[u]; }), k = x.u.length;
    return "<button type=\"button\" class=\"chg-row"+(on ? " on" : "")+"\" data-act=\"chgrpfg\" data-g=\""+esc(x.g.id)+"\" aria-pressed=\""+on+"\"><span class=\"chg-stk\">"+chAv(x.u[0], "chg-sav")+
      (k > 2 ? "<span class=\"chg-sav chg-more\">+"+(k-1)+"</span>" : k===2 ? chAv(x.u[1], "chg-sav") : "")+"</span><span class=\"chg-t\"><b>"+esc(x.g.n)+"</b><small>"+esc(x.u.map(function(u){ return chName(u); }).join(", "))+"</small></span><span class=\"chg-ck\">"+(on ? CHGCK : "")+"</span></button>"; }).join("")+"</div>"; }
function chGrpNewRender(first){ if(!CHGN) return; var us = Object.keys(CHGN.sel), n = us.length, ok = n >= 2 && n < CHGMAX, gs = chGrpGroups();
  if(!gs.length) CHGN.tab = "f";
  FRS.grpn = FRS.grpn || {q:""}; FRS.grpn.ck = 1;
  var h = "<div class=\"pop-card ask-card ch-grpc\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Neue Gruppe\"><div class=\"pop-head\"><h4>Neue Gruppe</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<input type=\"text\" id=\"grpN\" aria-label=\"Name der Gruppe\" class=\"poll-q\" maxlength=\"60\" placeholder=\"Name der Gruppe (optional)\" value=\""+esc(CHGN.n)+"\">"+
    (n ? "<div class=\"chg-avr\"><div class=\"chg-avs\">"+us.map(function(u){ return "<button type=\"button\" class=\"chg-avi\" data-act=\"chgrppick\" data-uid=\""+esc(u)+"\" aria-label=\""+esc(chName(u))+" entfernen\">"+chAv(u, "chg-av")+"<i>"+CHGX+"</i><em>"+esc(chName(u))+"</em></button>"; }).join("")+"</div><span class=\"chg-n\">"+n+" gewählt</span></div>" : "")+
    (gs.length ? "<div class=\"chg-seg\" role=\"tablist\"><button type=\"button\" role=\"tab\" data-act=\"chgrptab\" data-t=\"f\" class=\""+(CHGN.tab!=="g" ? "on" : "")+"\" aria-selected=\""+(CHGN.tab!=="g")+"\">Freunde</button><button type=\"button\" role=\"tab\" data-act=\"chgrptab\" data-t=\"g\" class=\""+(CHGN.tab==="g" ? "on" : "")+"\" aria-selected=\""+(CHGN.tab==="g")+"\">Gruppen</button></div>" : "")+
    (CHGN.tab==="g" ? chGrpGroupsHTML(gs) : frSearchHTML("grpn", FR.friends.filter(function(f){ return f.uid; }).map(function(f){ return {uid:f.uid, name:chName(f.uid), email:f.email}; }), "chgrppick", "", CHGN.sel, true))+
    "<div class=\"pf-acts\"><button type=\"button\" class=\"btn\" data-act=\"chgrpmk\""+(ok ? "" : " disabled")+">"+(n >= 2 ? "Gruppe mit "+n+" Freunden erstellen" : "Mindestens 2 Freunde auswählen")+"</button></div></div>";
  if(first){ var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false; } else chGrpPatch(h); }
/* Neu zeichnen ohne die Felder zu ersetzen (Ferdinand 09.12.2026, Punkt 9 „Neue Gruppe springt“): Name und Suchfeld bleiben dieselben Elemente,
   damit Fokus und Tastatur offen bleiben; nur Gruppen, Chips, Treffer und Knopf werden getauscht. Bereich wird mit Tastatur nie kleiner (kbHold). */
// Antippen von Freund, Gruppe oder Chip lässt die Tastatur offen (wie beim Senden im Chat): kein Fokuswechsel auf den Knopf
document.addEventListener("mousedown", function(e){ var b = e.target && e.target.closest && e.target.closest("#catPop .ch-grpc button:not(.x):not([data-act=chgrpmk])"), ae = document.activeElement;
  if(b && ae && isTypeField(ae) && b.closest(".ch-grpc").contains(ae)) e.preventDefault(); }, true);
function chGrpPatch(h){ var cp = $("catPop"), old = cp.querySelector(".ch-grpc"); if(!old){ catKeep(h); return; }
  var tmp = document.createElement("div"); tmp.innerHTML = h; var nw = tmp.firstChild, ae = document.activeElement;
  var fr0 = old.querySelector(":scope > .chg-seg") || old.querySelector(":scope > .frs"), y0 = fr0 ? fr0.getBoundingClientRect().top : 0;
  kbHold(ae && old.contains(ae) ? ae : old.querySelector("input"), function(){
    var rs = old.querySelector(".frs-big"), st = rs ? rs.scrollTop : 0;
    var nwFrs = !!nw.querySelector(":scope > .frs"), nwSeg = nw.querySelector(":scope > .chg-seg");
    [].slice.call(old.children).forEach(function(c){ if(c.id!=="grpN" && !(c.classList.contains("frs") && nwFrs) && !(c.classList.contains("chg-seg") && nwSeg) && !c.classList.contains("pop-head")) c.remove(); });
    // behaltene Knoten (Kopf, Name, Suche) nie verschieben – ein bewegtes Feld verliert den Fokus; Neues hinter dem jeweils letzten einsetzen
    var cur = null, keep = function(c){ return c.id==="grpN" ? old.querySelector("#grpN") : c.classList.contains("pop-head") ? old.querySelector(":scope > .pop-head") : c.classList.contains("frs") ? old.querySelector(":scope > .frs") : c.classList.contains("chg-seg") ? old.querySelector(":scope > .chg-seg") : null; };
    [].slice.call(nw.children).forEach(function(c){ var k = keep(c);
      if(k){ if(k.classList.contains("chg-seg")) k.innerHTML = c.innerHTML; if(k.classList.contains("frs")){ var r0 = k.querySelector(".frs-res"), r1 = c.querySelector(".frs-res"); if(r0 && r1) r0.innerHTML = r1.innerHTML; } cur = k; return; }
      if(cur) cur.after(c); else old.insertBefore(c, old.firstChild); cur = c; });
    var rs2 = old.querySelector(".frs-big"); if(rs2) rs2.scrollTop = st; });
  // Chips kommen dazu/gehen weg: Suche und Liste gleiten an die neue Stelle (0,3 s, Kurve Ruhig, nur transform), statt zu springen
  var dy = fr0 && fr0.isConnected ? y0 - fr0.getBoundingClientRect().top : 0;
  if(Math.abs(dy) > 1 && !reduceMotion) for(var n = fr0; n; n = n.nextElementSibling) n.animate([{transform:"translate3d(0,"+dy.toFixed(1)+"px,0)"}, {transform:"none"}], {duration:300, easing:EASE.std}); }
function chGrpCreate(){ chGrpKeep(); if(!CHGN || !fbDb || !acct.user) return; var me = acct.user.uid, us = Object.keys(CHGN.sel); if(us.length < 2) return;
  var cid = uid("g").toLowerCase().replace(/[^a-z0-9]/g, ""), now = Date.now(), members = [me].concat(us), names = {}, read = {}; read[me] = now;
  members.forEach(function(u){ names[u] = u===me ? ((PROF && PROF.name) || "") : chName(u); });
  var nm = CHGN.n.trim().slice(0, 60), doc = {grp:true, name:nm, members:members, admin:me, names:names, at:now, last:{t:"Gruppe erstellt", from:me, at:now, place:"", ph:false}};
  CHGN = null; closeCatPop();
  var cref = fbDb.collection("chats").doc(cid);
  // Regeln (24): Anlegen nur mit ich + 2 Freunden (je Schreibvorgang höchstens 10 Nachschlagungen); die übrigen nacheinander einzeln hinzufügen
  var first = {}, n0 = {}; Object.keys(doc).forEach(function(k){ first[k] = doc[k]; });
  first.members = members.slice(0, 3); first.members.forEach(function(u){ n0[u] = names[u]; }); first.names = n0;
  var p = cref.set(first), dabei = first.members.slice(), fehlt = [];
  // lässt sich jemand nicht hinzufügen (z. B. blockiert), entsteht die Gruppe trotzdem mit den übrigen – sonst stand sie halb fertig in der Liste und die Meldung sagte „nicht erstellt“
  members.slice(3).forEach(function(u){ p = p.then(function(){ var up = {members:dabei.concat([u])}; up["names."+u] = names[u]; return cref.update(up).then(function(){ dabei.push(u); }, function(){ fehlt.push(u); }); }); });
  p.then(function(){ return cref.collection("msgs").doc().set({from:me, t:"", at:now, sys:{k:"new", n:nm || "Gruppe"}}); }).then(function(){
    doc.members = dabei; if(fehlt.length) toast("Nicht hinzugefügt: "+fehlt.map(chName).join(", "), false);
    var c = Object.assign({id:cid}, doc); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); }
    CHMC[cid] = CHMC[cid] || []; chNewOn = false; chNewQ = ""; openChPage(cid); },
    function(e){ toast("Gruppe nicht erstellt: "+((e && e.code)==="permission-denied" ? "keine Berechtigung" : (e && e.message) || ""), false); }); }
function chGrpSys(cid, sys, upd){ var me = acct.user.uid, now = Date.now(), cref = fbDb.collection("chats").doc(cid), b = fbDb.batch(), read = {}; read[me] = now;
  b.set(cref, Object.assign({at:now, last:{t:chSysText({from:me, sys:sys}).replace(/^Du hast /, "").slice(0, 140), from:me, at:now, place:"", ph:false}}, upd || {}), {merge:true});
  b.set(cref.collection("msgs").doc(), {from:me, t:"", at:now, sys:sys}); return b.commit(); }
// Gruppen-Info steht seit 08.12.2026 direkt auf der Chat-Info-Seite (chiGrpHTML in 08b-chat-info.js) – das Fenster „Gruppe“ gibt es nicht mehr
function chGrpInfo(){ var c = CH.byId[chOpen]; if(!c || !c.grp) return; if(CHI && CHI.cid===chOpen){ if(CHI.v!=="info") chiGo("info"); else chiUpd(); return; } chiOpen(); }
function chGrpRename(){ var i = $("chGrpRen"), c = CH.byId[chOpen]; if(!i || !c || !fbDb) return; var n = i.value.trim().slice(0, 60); if(document.activeElement===i) i.blur(); if(n===(c.name||"")) return;
  c.name = n; chiUpd(); var hd = document.querySelector("#chView .ch-head"); if(hd) hd.innerHTML = chHeadIn("");
  chGrpSys(chOpen, {k:"ren", n:n || (c.trip ? rcTripName(c) : "Gruppe")}, {name:n}).catch(function(){ toast("Name nicht gespeichert", false); }); }
function chGrpAddOpen(){ var c = CH.byId[chOpen]; if(!c) return; var cand = FR.friends.filter(function(f){ return f.uid && (c.members||[]).indexOf(f.uid) < 0; }).map(function(f){ return {uid:f.uid, name:chName(f.uid), email:f.email}; });
  frsPopOpen("Zur Gruppe hinzufügen", "grpadd", function(){ var c2 = CH.byId[chOpen] || c; return {cand:cand.filter(function(f){ return (c2.members||[]).indexOf(f.uid) < 0; }), act:"chgrpaddu", attrs:""}; }, "Alle deine Freunde sind schon in der Gruppe."); }
function chGrpAddU(u){ var c = CH.byId[chOpen]; if(!c || !u || !fbDb || (c.members||[]).indexOf(u) > -1) return; if((c.members||[]).length >= CHGMAX){ toast("Höchstens "+CHGMAX+" Mitglieder", false); return; }
  var ms = c.members.concat([u]), nm = Object.assign({}, c.names); nm[u] = chName(u); c.members = ms; c.names = nm; frsPopRender(); chiUpd();
  chGrpSys(chOpen, {k:"add", u:[u]}, {members:ms, names:nm, jn:chJn([u])}).catch(function(e){ toast("Nicht hinzugefügt"+((e && e.code)==="permission-denied" ? " (keine Berechtigung)" : ""), false); }); }
function chGrpRemove(u){ var cid = chOpen; if(!CH.byId[cid]) return; askConfirm(chName(u)+" entfernen?", "Die Person sieht die Gruppe danach nicht mehr.", "Entfernen", function(){
  var c = CH.byId[cid]; if(!c) return;   // Stand von jetzt: während der Rückfrage kann jemand gegangen sein (Server lehnte die alte Liste ab)
  var ms = c.members.filter(function(x){ return x!==u; }); c.members = ms; chiUpd();
  chGrpSys(cid, {k:"rm", u:[u]}, {members:ms}).catch(function(){ toast("Nicht entfernt", false); }); }); }
// Gruppe ohne Admin (Ersteller ist früher ausgetreten): das am längsten dabei gewesene Mitglied übernimmt (Regeln: nur wenn der Admin kein Mitglied mehr ist)
var CHADM = {};
function chGrpAdmFix(){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  CH.list.forEach(function(c){ var ms = c.members || []; if(!c.grp || c.trip || !ms.length || ms.indexOf(c.admin) > -1 || ms[0]!==me || CHADM[c.id]) return; CHADM[c.id] = 1;
    c.admin = me; rdTry(function(){ return fbDb.collection("chats").doc(c.id).update({admin:me}).catch(function(){}); }); }); }
function chGrpLeave(){ var cid = chOpen, me = acct.user && acct.user.uid; if(!CH.byId[cid] || !me) return; askConfirm("Gruppe verlassen?", "Du siehst den Verlauf danach nicht mehr. Andere müssen dich neu hinzufügen.", "Verlassen", function(){
  var c = CH.byId[cid]; if(!c) return; var ms = c.members.filter(function(x){ return x!==me; }), up = {members:ms}; chiClose(true);
  // Admin geht: das am längsten dabei gewesene Mitglied (Reihenfolge in members) wird Admin, sonst kann niemand mehr hinzufügen/entfernen
  if(!c.trip && c.admin===me && ms.length) up.admin = ms[0];
  // erst die Systemzeile (noch als Mitglied), dann austreten
  chGrpSys(cid, {k:"leave"}).then(function(){ return fbDb.collection("chats").doc(cid).update(up); }).then(function(){
    delete CH.byId[cid]; CH.list = CH.list.filter(function(x){ return x.id!==cid; }); delete CHMC[cid]; chBackToList(); chBadge(); toast("Gruppe verlassen", false); },
    function(){ toast("Verlassen fehlgeschlagen", false); }); }); }
/* ---------- Reisechat (Ferdinand 07.12.2026) ----------
   Gruppenchat einer Reise mit allen Mitreisenden (ohne Beobachter), entsteht nur per Knopf (Reise-Einstellungen, Reise-Menü im Profil).
   chats/{"gt"+Reise-ID klein, nur a-z0-9} = Gruppe wie oben plus trip:<Reise-ID in Firestore>. Mitglieder folgen der Reise immer:
   jedes Mitglied gleicht beim Laden ab (neue Mitreisende rein, Ausgetretene/Beobachter raus) – kein eigenes Verlassen, kein Hinzufügen von Hand. */
function rcId(g){ return "gt"+String(g||"").toLowerCase().replace(/[^a-z0-9]/g, ""); }
function rcLocal(g){ return Object.keys(S.trips).filter(function(id){ return gidFor(id)===g; })[0] || ""; }
function rcMates(g){ var m = META[g] || {}, vw = m.viewers || []; return (m.members||[]).filter(function(u){ return vw.indexOf(u) < 0; }); }
function rcTripName(c){ var id = rcLocal(c.trip), t = id && S.trips[id]; return (t && t.name) || "Reise"; }
function rcFor(id){ var g = acct.user ? gidFor(id) : id; return CH.byId[rcId(g)] || null; }
function rcSub(id){ var g = gidFor(id), n = rcMates(g).length; if(n < 2) return "Lade zuerst Mitreisende ein"; return rcFor(id) ? "Mit allen "+n+" Mitreisenden" : "Erstellen – mit allen "+n+" Mitreisenden"; }
function rcOpen(id){
  if(!acct.user || !fbDb){ toast("Melde dich an, um zu chatten", false); return; }
  var g = gidFor(id), m = META[g], me = acct.user.uid, t = S.trips[id];
  if(!m || !t){ toast("Teile die Reise zuerst mit Mitreisenden", false); return; }
  if(isViewerOf(id) || isViewerOf(g)){ toast("Den Reisechat haben nur Mitreisende", false); return; }
  var ms = rcMates(g); if(ms.length < 2){ toast("Lade zuerst Mitreisende ein", false); return; }
  var cid = rcId(g), cref = fbDb.collection("chats").doc(cid), names = {};
  ms.forEach(function(u){ names[u] = u===me ? ((PROF && PROF.name) || "") : rsName(g, u); });
  if(CH.byId[cid]){ rcSync(CH.byId[cid]); closeAllForChat(); openChPage(cid, function(){ rcAfterOpen(cid); }); return; }
  var go = function(){ closeAllForChat(); chNewOn = false; chNewQ = ""; openChPage(cid, function(){ rcAfterOpen(cid); }); };
  cref.get().then(function(d){
    if(d.exists){ var c = Object.assign({id:cid}, d.data()); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } rcSync(c); go(); return; }
    var now = Date.now(), read = {}; read[me] = now;
    var doc = {grp:true, trip:g, name:"", members:ms, admin:me, names:names, at:now, last:{t:"Reisechat erstellt", from:me, at:now, place:"", ph:false}};
    return cref.set(doc).then(function(){ return cref.collection("msgs").doc().set({from:me, t:"", at:now, sys:{k:"trip", n:t.name||""}}); }).then(function(){
      var c = Object.assign({id:cid}, doc); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } CHMC[cid] = CHMC[cid] || []; go(); });
  }, function(e){
    // Chat gibt es schon, ich bin (noch) nicht drin: als Mitreisende/r selbst aufnehmen
    if((e && e.code)!=="permission-denied") throw e;
    var o = {members:window.firebase.firestore.FieldValue.arrayUnion(me)}; o["names."+me] = (PROF && PROF.name) || "";
    return cref.update(o).then(function(){ cref.update((function(){ var j = {}; j["jn."+me] = Date.now(); return j; })()).catch(function(){}); return cref.get(); }).then(function(d){ var c = Object.assign({id:cid}, d.data()); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } go(); });
  }).catch(function(e){ toast("Reisechat nicht geöffnet"+((e && e.code)==="permission-denied" ? ": keine Berechtigung" : ""), false); });
}
/* Reisechat sicherstellen, ohne ihn zu öffnen (Abstimmung aus der Platzhalter-Karte, man bleibt in der Karte) → Promise mit Chat-ID */
function rcEnsure(id){
  if(!acct.user || !fbDb) return Promise.reject(new Error("Melde dich an, um abzustimmen"));
  var g = gidFor(id), m = META[g], me = acct.user.uid, t = S.trips[id];
  if(!m || !t) return Promise.reject(new Error("Teile die Reise zuerst mit Mitreisenden"));
  if(isViewerOf(id) || isViewerOf(g)) return Promise.reject(new Error("Den Reisechat haben nur Mitreisende"));
  var ms = rcMates(g); if(ms.length < 2) return Promise.reject(new Error("Lade zuerst Mitreisende ein"));
  var cid = rcId(g), cref = fbDb.collection("chats").doc(cid), names = {};
  if(CH.byId[cid]){ rcSync(CH.byId[cid]); return Promise.resolve(cid); }
  ms.forEach(function(u){ names[u] = u===me ? ((PROF && PROF.name) || "") : rsName(g, u); });
  return cref.get().then(function(d){
    if(d.exists){ var c = Object.assign({id:cid}, d.data()); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } rcSync(c); return cid; }
    var now = Date.now(), doc = {grp:true, trip:g, name:"", members:ms, admin:me, names:names, at:now, last:{t:"Reisechat erstellt", from:me, at:now, place:"", ph:false}};
    return cref.set(doc).then(function(){ return cref.collection("msgs").doc().set({from:me, t:"", at:now, sys:{k:"trip", n:t.name||""}}); }).then(function(){
      var c = Object.assign({id:cid}, doc); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } CHMC[cid] = CHMC[cid] || []; return cid; });
  }, function(e){
    if((e && e.code)!=="permission-denied") throw e;
    var o = {members:window.firebase.firestore.FieldValue.arrayUnion(me)}; o["names."+me] = (PROF && PROF.name) || "";
    return cref.update(o).then(function(){ cref.update((function(){ var j = {}; j["jn."+me] = Date.now(); return j; })()).catch(function(){}); return cref.get(); }).then(function(d){ var c = Object.assign({id:cid}, d.data()); if(!CH.byId[cid]){ CH.byId[cid] = c; CH.list.unshift(c); } return cid; });
  }); }
/* Hinweis/Systemzeile im Reisechat zu einem Platzhalter (Alternative dazu, übernommen) */
function rcSlotSys(sys, endMid){ if(!fbDb || !acct.user) return; var me = acct.user.uid, cid = rcId(gidFor(S.cur)), now = Date.now(), cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
  b.set(cref, {at:now, last:{t:chSysText({from:me, sys:sys}).replace(/^Du hast /, "").slice(0, 140), from:me, at:now, place:"", ph:false}}, {merge:true});
  b.set(cref.collection("msgs").doc(), {from:me, t:"", at:now, sys:sys});
  var pm = endMid && typeof SLOTPV!=="undefined" && SLOTPV[endMid]; if(pm && pm.from===me && !(pm.poll||{}).end) b.update(cref.collection("msgs").doc(endMid), {"poll.end":true});
  b.commit().catch(function(){}); }
function closeAllForChat(){ if(PL.open) closePl(); if(typeof slotClose==="function" && SLOTUI) slotClose(); closeJpMore(); }
var RCSYNC = {};
function rcSync(c){
  if(!c || !c.trip || !fbDb || !acct.user) return; var me = acct.user.uid, m = META[c.trip]; if(!m) return;
  var want = rcMates(c.trip); if(want.indexOf(me) < 0 || !want.length || want.length > CHGMAX) return;
  var have = (c.members||[]).slice().sort().join(), sig = want.slice().sort().join(); if(have===sig || RCSYNC[c.id]===have+">"+sig) return; RCSYNC[c.id] = have+">"+sig;
  var nm = Object.assign({}, c.names); want.forEach(function(u){ if(!nm[u]) nm[u] = u===me ? ((PROF && PROF.name) || "") : rsName(c.trip, u); });
  var up = {members:want, names:nm}, jn = chJn(want.filter(function(u){ return (c.members || []).indexOf(u) < 0; })); Object.keys(jn).forEach(function(u){ up["jn."+u] = jn[u]; });
  fbDb.collection("chats").doc(c.id).update(up).catch(function(){ delete RCSYNC[c.id]; }); }
function rcSyncAll(){ if(!acct.user || !CH.got) return; CH.list.forEach(function(c){ if(c.trip) rcSync(c); }); }
/* ---------- Abstimmung über die Alternativen eines Platzhalters (nur im Reisechat) ----------
   poll = {q, o:[{t, pl, pid}], mu:false, trip:<gid>, ph:<Platzhalter-ID>}. Gewinner wird NIE automatisch übernommen:
   Mitreisende tippen „Übernehmen“ an der führenden Antwort → slotPick/slotSwap in der Reise (Modell aus 17b-platzhalter.js). */
function rcWithTrip(lid, fn, w){ if(!lid || !S.trips[lid]) return undefined; if(S.cur===lid) return fn(); var old = S.cur, r; S.cur = lid;
  try { r = fn(); } finally { S.cur = old; if(w) undoSnap = null; } if(w) save(); return r; }
function rcSlots(lid){ return rcWithTrip(lid, function(){ return slotsOpen().concat(Object.keys(T().places).filter(function(id){ var p = P(id); return p.k==="slot" && p.pick && dayOf(p.pick) && !T().done[p.pick]; }).map(function(id){ return {id:id, k:dayOf(P(id).pick)}; }))
  .filter(function(x){ return slotAlts(x.id).length >= 2; }).map(function(x){ var D = dayByKey(x.k); return {id:x.id, n:P(x.id).n, lbl:D ? D.lbl : ""}; }); }) || []; }
function rcSlotPollMenu(btn){ var c = CH.byId[chOpen], lid = c && c.trip && rcLocal(c.trip), L = lid ? rcSlots(lid) : [];
  if(!L.length){ toast("Kein Platzhalter mit mindestens zwei Alternativen", false); return; }
  jpPopover("rcslots", btn, L.map(function(x){ return "<button type=\"button\" role=\"menuitem\" data-act=\"rcslotpoll\" data-v=\""+esc(x.id)+"\"><span class=\"ai\">"+ic("poll")+"</span><span class=\"cm-t\"><b>"+esc(x.n)+"</b><small>"+esc(x.lbl)+"</small></span></button>"; }).join(""), "chplus"); }
function rcSlotPoll(lid, sid, cid, mu){
  if(!fbDb || !acct.user) return; var me = acct.user.uid, g = gidFor(lid);
  var d = rcWithTrip(lid, function(){ var s = P(sid); if(!s || s.k!=="slot") return null; var k = dayOf(sid) || (s.pick && dayOf(s.pick)), D = dayByKey(k);
    return {n:s.n, lbl:D ? D.lbl : "", o:slotAlts(sid).map(function(a){ var q = P(a), r = {t:q.n, pid:a}; if(hasLoc(q)) r.pl = {n:q.n, c:q.c, la:+q.la, lo:+q.lo, addr:q.addr||""}; return r; })}; });
  if(!d || d.o.length < 2){ toast("Der Platzhalter braucht mindestens zwei Alternativen", false); return; }
  // v2 (11.12.2026): Stimmen = Ort-IDs, später hinzugefügte Alternativen kommen in die laufende Abstimmung; Mehrfachauswahl wählbar (Standard an)
  var poll = {q:d.n+(d.lbl ? " · "+d.lbl : "")+": was nehmen wir?", o:d.o.slice(0, 12), mu:mu!==false, trip:g, ph:sid, v:2};
  var now = Date.now(), cref = fbDb.collection("chats").doc(cid), b = fbDb.batch(), read = {}; read[me] = now; var mref = cref.collection("msgs").doc();
  b.set(cref, {at:now, last:{t:"Abstimmung: "+poll.q.slice(0, 120), from:me, at:now, place:"", ph:false}}, {merge:true});
  b.set(mref, {from:me, t:"", at:now, poll:poll});
  // Platzhalter merkt seine Abstimmung (Karte zeigt Stand und lässt abstimmen)
  rcWithTrip(lid, function(){ var s = P(sid); if(s && s.k==="slot" && !isRO()){ s.vote = {m:mref.id, c:cid, at:now}; delete s.vmu; } }, true);
  if(typeof SLOTPV!=="undefined") SLOTPV[mref.id] = {id:mref.id, from:me, at:now, poll:poll, pv:{}};
  return b.commit().then(function(){ return mref.id; }).catch(function(e){ toast("Abstimmung nicht gesendet: "+((e && e.message) || ""), false); }); }
// Abstimmung aus dem Platzhalter-Bereich: Reisechat öffnen (oder erstellen) und Abstimmung hineinschicken
function rcSlotPollFrom(sid){ var lid = S.cur; RCPEND = {lid:lid, sid:sid}; rcOpen(lid); }
var RCPEND = null;
function rcAfterOpen(cid){ var R = RCPEND; RCPEND = null; if(R && rcId(gidFor(R.lid))===cid) rcSlotPoll(R.lid, R.sid, cid); }
// Stand des Platzhalters für die Abstimmung: gewählte Alternative (Wurzel-ID) oder "" / null = Platzhalter weg
function rcSlotState(P0){ var lid = rcLocal(P0.trip); if(!lid) return null;
  return rcWithTrip(lid, function(){ var s = P(P0.ph); if(!s || s.k!=="slot") return null; var pk = s.pick && dayOf(s.pick) ? s.pick : "";
    return {pick:pk ? rootOf(pk) : "", open:!pk && !!dayOf(P0.ph), ro:isRO(), vote:(s.vote && !s.vote.end && s.vote.m) || "", vend:(s.vote && s.vote.end && s.vote.m) || ""}; }); }
function rcSlotTake(id, i){ var m = chMsgById(id); if(!m || !m.poll || !m.poll.ph) return; var P0 = m.poll, o = chPollNorm(m).o[i], lid = rcLocal(P0.trip); if(!o || !lid) return;
  var sn = "";
  var ok = rcWithTrip(lid, function(){ var s = P(P0.ph); if(!s || s.k!=="slot" || isRO()) return false; sn = s.n;
    var cur0 = s.pick && dayOf(s.pick) ? s.pick : ""; return cur0 ? slotSwap(cur0, o.pid) : slotPick(P0.ph, o.pid); }, true);
  if(!ok){ toast("Nicht übernommen – Platzhalter oder Ort gibt es nicht mehr", false); return; }
  renderAll(); renderChMsgs(false); toast("„"+o.t+"“ für „"+sn+"“ übernommen", false);
  if(fbDb && acct.user && chOpen){ var me = acct.user.uid, now = Date.now(), cref = fbDb.collection("chats").doc(chOpen), b = fbDb.batch(), read = {}; read[me] = now; var sys = {k:"slot", n:sn, a:o.t};
    b.set(cref, {at:now, last:{t:chSysText({from:me, sys:sys}).replace(/^Du hast /, "").slice(0, 140), from:me, at:now, place:"", ph:false}}, {merge:true});
    b.set(cref.collection("msgs").doc(), {from:me, t:"", at:now, sys:sys});
    if(m.from===me && !P0.end) b.update(cref.collection("msgs").doc(id), {"poll.end":true});
    b.commit().catch(function(){}); } }
/* Antworten: chRe = markierte Nachricht {id, from, t (Kurztext)}; wird als re mit der Antwort gespeichert */
var chRe = null;
/* Entwurf je Chat (Ferdinand 07.12.2026): nicht abgeschickter Text (und Antwort-Bezug) bleibt auf dem Gerät erhalten – nach Verlassen und App-Neustart */
function chDrAll(){ try { return JSON.parse(localStorage.getItem("rp-chdr") || "{}") || {}; } catch(e){ return {}; } }
function chDrGet(cid){ var me = acct.user && acct.user.uid, o = chDrAll(); return me && cid && o[me] && o[me][cid] || null; }
function chDrSave(){ var me = acct.user && acct.user.uid, cid = chOpen, i = $("chIn"); if(!me || !cid || !i) return;
  var t = i.value, o = chDrAll(), m = o[me] || (o[me] = {});
  if(t.trim() || chRe) m[cid] = {t:t.slice(0, 4000), re:chRe || null, at:Date.now()}; else if(m[cid]) delete m[cid]; else return;
  if(!Object.keys(m).length) delete o[me]; try { localStorage.setItem("rp-chdr", JSON.stringify(o)); } catch(e){} }
function chDrLoad(cid){ var d = chDrGet(cid), i = $("chIn"); if(!d || !i || chOpen!==cid) return;
  if(!i.value && d.t){ i.value = d.t; chGrow(); }
  if(d.re && !chRe && !chGone(chPartner(cid))){ chRe = d.re; renderChRe(); } }
function chReText(m){ return ((m.t || "").replace(/\s+/g, " ").trim() || (m.eo ? CHEO_TXT : m.vo ? "Sprachnachricht · "+vrFmt(m.vo.d) : m.photo ? "Foto · "+(m.photo.n||"") : m.place ? "Ort · "+(m.place.n||"") : m.trip ? "Reise · "+(m.trip.n||"") : m.ct ? "Kontakt · "+(m.ct.n||"") : m.eta ? navShLast(m.eta) : m.doc ? "PDF · "+(m.doc.n||"") : m.day ? "Tag · "+(m.day.dt||"") : m.al ? chAlLbl(m.al) : m.poll ? "Abstimmung · "+(m.poll.q||"") : "Nachricht")).slice(0, 140); }
function chReWho(u, mine){ var me = acct.user && acct.user.uid; return u===me ? (mine ? "dir selbst" : "dir") : chName(u); }
function chReSet(id){ var m = chMsgs.filter(function(x){ return x.id===id; })[0]; if(!m || !chOpen || chGone(chPartner(chOpen))) return;
  var box = $("chMsgs"), atEnd = box && box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  chRe = {id:m.id, from:m.from||"", t:chReText(m)}; renderChRe(); chDrSave();
  // Leiste nimmt unten Platz weg: unten bleiben bzw. die markierte Nachricht sichtbar halten
  if(box){ if(atEnd) box.scrollTop = box.scrollHeight; else { var e = box.querySelector(".ch-msg[data-mid=\""+id+"\"]"), d = e ? e.getBoundingClientRect().bottom - box.getBoundingClientRect().bottom + 8 : 0; if(d > 0) box.scrollTop += d; } }
  var i = $("chIn"); if(i) try { i.focus({preventScroll:true}); } catch(e){ i.focus(); } }
function renderChRe(){ var b = $("chReBox"); if(!b) return; b.hidden = !chRe; if(!chRe){ b.innerHTML = ""; return; }
  b.innerHTML = ic("reply")+"<span class=\"ch-rebt\"><b>Antwort an "+esc(chRe.from===(acct.user && acct.user.uid) ? "dich selbst" : chName(chRe.from))+"</b><small>"+esc(chRe.t)+"</small></span><button type=\"button\" class=\"ch-rex\" data-act=\"chrex\" aria-label=\"Antworten abbrechen\">"+ic("close")+"</button>"; }
// Zitat über einer Antwort: wer wem geantwortet hat und der Anfang der Originalnachricht; Antippen springt dorthin
// Zitat wie WhatsApp IN der Blase (17.12.2026): farbiger Strich, „Du“ bzw. Name, Text, bei Fotos Vorschaubild rechts.
// solo = Nachricht mit Karte: Zitat steht als eigene kleine Blase darüber
function chReQuote(m, solo){ var r = m.re; if(!r || !r.id) return ""; var me = acct.user && acct.user.uid, mine = m.from===me;
  var nm = r.from===me ? "Du" : chName(r.from), om = chMsgById(r.id), weg = !!(om && om.del) || chGel(CH.byId[chOpen], r.id), th = !weg && om && om.al && om.al[0] ? (CHALF["ca:"+chOpen+":"+om.al[0].id] || om.al[0].th) : "";
  var lb = mine ? "Du hast "+chReWho(r.from, true)+" geantwortet" : chName(m.from)+" hat "+(r.from===m.from ? "sich selbst" : chReWho(r.from))+" geantwortet";
  return "<div class=\"ch-rq"+(solo ? " solo" : "")+"\" data-act=\"chrejump\" data-v=\""+esc(r.id)+"\" role=\"button\" tabindex=\"0\" aria-label=\""+esc(lb)+"\"><span class=\"ch-rqt\"><b>"+esc(nm)+"</b><span class=\"ch-rqs\">"+(th && /^(Foto|\d+ Fotos)$/.test(r.t||"") ? ic("camera", "ii")+" " : "")+esc(weg ? "Nachricht gelöscht" : r.t||"")+"</span></span>"+(th ? "<img class=\"ch-rqi\" src=\""+imgQ(th)+"\" alt=\"\">" : "")+"</div>"; }
// Uhrzeit in der Blase (unten rechts am Textende)
// Fixierte Nachricht im Verlauf erkennbar (Ferdinand 19.12.2026, wie WhatsApp): feine Stecknadel vor der Uhrzeit
function chPinMk(m){ var c = chOpen && CH.byId[chOpen]; return c && c.pin && c.pin.id===m.id ? "<i class=\"ch-btpin\" aria-label=\"Fixiert\">"+ic("fix")+"</i>" : ""; }
function chBt(m){ return "<span class=\"ch-bt\">"+chPinMk(m)+(m.pend || chWart(m) ? chWartIc() : chUhr(m.at))+chBtRd(m)+"</span>"; }
// nur Blase (Zitat, Fotos, Sprache, Text), keine Karte dabei
function chOne(m){ return !(m.poll || m.photo || m.place || m.eta || m.day || m.trip || m.ct || m.doc || m.sr || m.eo); }
// Häkchen in jeder eigenen Blase neben der Uhrzeit (Ferdinand 25.12.2026, Entwurf A „Weiche Folge“; vorher nur unter der letzten Blase einer Folge)
function chBtRd(m){ return m.pend || m.del || m.fail || chWart(m) ? "" : rdTickHTML(m); }
// „09:05“ ohne toLocaleTimeString: das kostete bei langen Verläufen ein Drittel des Aufbaus (einmal je Nachricht)
function chUhr(t){ var d = new Date(+t || 0), z = function(n){ return n < 10 ? "0"+n : ""+n; }; return z(d.getHours())+":"+z(d.getMinutes()); }
// Eine Blase: Zitat · Fotos · Sprachnachricht · Text
function chOneBub(m, txt, tm){ var q = chReQuote(m), box = q || m.al || m.vo;
  if(!box) return txt ? "<div class=\"ch-bub\">"+txt+tm+"</div>" : "";
  if(m.vo && !q && !txt) return chVoHTML(m, tm);
  // Fotos ohne Rahmen wie WhatsApp (Ferdinand 19.12.2026): nur Foto = ohne Blase (ch-fo), Foto + Text = Foto bündig oben (ch-fb)
  var fo = m.al && !q && !m.vo ? (txt ? " ch-fb" : " ch-fo") : "";
  return "<div class=\"ch-bub ch-box"+(m.al ? " ch-bal" : "")+fo+"\">"+q+(m.al ? chAlHTML(m, txt ? "" : "<span class=\"ch-bt ch-bto\">"+tm.replace(/^<span class="ch-bt">|<\/span>$/g, "")+"</span>") : "")+
    (m.vo ? chVoHTML(m, txt ? "" : tm, true) : "")+(txt ? "<div class=\"ch-cap\">"+txt+tm+"</div>" : "")+"</div>"; }
function chReJump(id, nachgeladen){ var box = $("chMsgs"), e = box && box.querySelector(".ch-msg[data-mid=\""+id+"\"]");
  if(!e){ var cid = chOpen, weg = function(){ toast("Die Nachricht ist nicht mehr im Verlauf", false); };   // nur älter als das Geladene? Dann nachladen und hinspringen
    if(nachgeladen || !box || chMsgById(id)){ weg(); return; }
    // Nachgeladenes liegt viele Bildschirme weiter oben: direkt dorthin springen statt zu gleiten; solange lädt das Hochscrollen nichts nach
    chOldBusy = true; var frei = function(){ chOldBusy = false; var b = $("chMsgs"); if(chOpen===cid && b && b.scrollTop < 300) chOlder(); };
    box.classList.add("ch-oldld"); chLoadTo(cid, id).then(function(da){ setTimeout(frei, da ? 400 : 0); var b = $("chMsgs"); if(b) b.classList.remove("ch-oldld"); if(chOpen!==cid) return; if(da) chReJump(id, true); else weg(); }); return; }
  // iOS: während Schwung-Scrollen verwirft Safari gesetzte Stellen (WebKit-Bug 187449, wie „Nach unten“ 08h) → Schwung erst
  // anhalten (overflow kurz aus), dann im nächsten Bild hingleiten – sonst wirkte der Tipp auf „Fixiert“ erst im Stillstand (19.12.2026)
  cancelAnimationFrame(CHDN.raf); box.style.overflowY = "hidden"; void box.offsetHeight;
  requestAnimationFrame(function(){ box.style.overflowY = "";
    var br = box.getBoundingClientRect(), r = e.getBoundingClientRect();
    var pt = parseFloat(getComputedStyle(box).paddingTop) || 0, vis = box.clientHeight - pt;   // Bereich unter dem Kopf
    box.scrollTo({top:Math.max(0, box.scrollTop + r.top - br.top - pt - (vis - Math.min(r.height, vis)) / 2), behavior:nachgeladen ? "auto" : "smooth"}); });
  e.classList.remove("rhl"); void e.offsetWidth; e.classList.add("rhl"); setTimeout(function(){ e.classList.remove("rhl"); }, 1500); }
/* ---------- Gedrückt halten auf einer Nachricht: Reaktionen (rx = {uid: Emoji}, für beide sichtbar) und Menü
   (Antworten, Kopieren, Weiterleiten, Fixieren, Für dich löschen). Fixiert und Ausgeblendet stehen im Chat-Dokument (pin, hide.uid.id). ---------- */
var CHRX = ["❤️", "😂", "😮", "😢", "😡", "👍"],
  CHRX2 = ["🔥", "🙏", "👏", "🥰", "😍", "🤩", "😎", "🤔", "😅", "🙌", "💯", "✨", "🎉", "😋", "🤤", "😱", "🥲", "😴", "🙈", "👀", "💪", "🤝", "✅", "❌", "📍", "🗽", "🍕", "☕", "🍷", "✈️"],
  chActM = null;
function chHideOf(c){ return Object.assign({}, cfgOld(c, "hide") || {}, cfgGet(c, "hide") || {}); }   // „Für mich löschen“
function chHidden(){ var c = chOpen && CH.byId[chOpen], h = chHideOf(c), clr = chClrAt(c); if(!clr) return h;
  var o = Object.assign({}, h); chMsgs.forEach(function(m){ if((m.at||0) <= clr) o[m.id] = true; }); return o; }   // „Chat leeren“: ältere Nachrichten nur für mich aus
function chMsgById(id){ return chMsgs.filter(function(x){ return x.id===id; })[0]; }
function chRxHTML(m){ var rx = m.rx || {}, me = acct.user && acct.user.uid, cnt = {}, n = 0, order = [];
  Object.keys(rx).forEach(function(u){ var e = rx[u]; if(!e) return; n++; if(!cnt[e]){ cnt[e] = 0; order.push(e); } cnt[e]++; });
  if(!n) return ""; order.sort(function(a, b){ return cnt[b] - cnt[a]; });
  return "<button type=\"button\" class=\"ch-rxs"+(rx[me] ? " mine" : "")+"\" data-act=\"chrxtap\" data-v=\""+esc(m.id)+"\" aria-label=\"Reaktionen: "+esc(order.join(" "))+(rx[me] ? " – antippen entfernt deine" : "")+"\">"+esc(order.slice(0, 3).join(""))+(n > 1 ? "<i>"+n+"</i>" : "")+"</button>"; }
// Reaktion setzen/ändern; gleiche Reaktion erneut = entfernen. Sofort sichtbar, Server bestätigt per Verlauf
function chReact(id, e){ var me = acct.user && acct.user.uid, m = chMsgById(id); if(!me || !m || !chOpen || !fbDb) return;
  var cur = (m.rx || {})[me] || "", nv = cur===e ? "" : e, old = Object.assign({}, m.rx || {}); m.rx = Object.assign({}, m.rx || {}); if(nv) m.rx[me] = nv; else delete m.rx[me];
  renderChMsgs(false); var o = {}; o["rx."+me] = nv;
  if(nv && m.from && m.from!==me) chEvSend(chOpen, {k:"rx", to:m.from, mid:id, e:nv, t:chEvSnip(m)});   // Hinweis für die Person, deren Nachricht es ist
  fbDb.collection("chats").doc(chOpen).collection("msgs").doc(id).update(o).catch(function(){ m.rx = old; renderChMsgs(false); toast("Reaktion nicht gespeichert", false); }); }
function chMetaUpd(){ var c = CH.byId[chOpen] || {}, sig = JSON.stringify(chHidden())+"|"+JSON.stringify(c.pin || null)+"|"+rdSig()+"|"+(c.grp ? (c.name||"")+(c.members||[]).join()+(c.pic||"") : "");
  chGelUpd(c); sig += "|"+chGelSig(c); chTypUpd(); if(sig===chMetaUpd.sig) return;
  if(c.grp && !chNewOn && !CHS){ var hd = document.querySelector("#chView .ch-head"); if(hd) hd.innerHTML = chHeadIn(""); } chMetaUpd.sig = sig; chiUpd(); renderChPin(); if($("chMsgs")) renderChMsgs(false); }
// Fixierte Nachricht: Leiste unter dem Kopf, Antippen springt hin
function renderChPin(){ var cv = document.querySelector("#chView .ch-conv"), hd = cv && cv.querySelector(".ch-head"); if(!hd) return;
  var b = $("chPinBox"), c = chOpen && CH.byId[chOpen], p = c && c.pin;
  if(!b){ b = document.createElement("button"); b.type = "button"; b.id = "chPinBox"; b.className = "ch-pin"; b.setAttribute("data-act", "chpinjump"); hd.insertAdjacentElement("afterend", b); }
  // für mich gelöscht oder vor „Chat leeren“ fixiert: Leiste nur bei mir aus, die Fixierung bleibt für die anderen (25.12.2026)
  b.hidden = !(p && p.id) || !!chHideOf(c)[p.id] || !!(p.at && p.at <= chClrAt(c)); cv.classList.toggle("haspin", !b.hidden); if(b.hidden) return; b.setAttribute("data-v", p.id);
  b.innerHTML = ic("fix")+"<span><b>Fixiert</b>"+esc(p.t || "")+"</span>"; }
function chPinSet(id){ var m = chMsgById(id), c = CH.byId[chOpen]; if(!chOpen || !fbDb) return; var cur = c && c.pin && c.pin.id===id;
  var pin = cur || !m ? null : {id:id, t:chReText(m), from:m.from || "", by:acct.user.uid, at:Date.now()};
  var alt = c && c.pin || null; if(c) c.pin = pin; chMetaUpd();
  fbDb.collection("chats").doc(chOpen).update({pin:pin}).catch(function(){ if(c && c.pin===pin){ c.pin = alt; chMetaUpd(); } toast("Fixieren fehlgeschlagen", false); });
  toast(pin ? "Nachricht fixiert" : "Fixierung gelöst", false); }
function chHide(ids){ var me = acct.user && acct.user.uid, c = CH.byId[chOpen]; if(!me || !chOpen || !fbDb) return; ids = [].concat(ids);
  // „Für mich löschen“ steht privat (chcfg, 08f-chat-privat.js); die Fixierung ist gemeinsam und bleibt für die anderen stehen (renderChPin blendet sie nur hier aus)
  var cid = chOpen, o = {}, h = {}; ids.forEach(function(id){ o["hide."+me+"."+id] = true; h[id] = true; }); if(chRe && h[chRe.id]){ chRe = null; renderChRe(); }
  var set = {hide:h}, hl = chHlNeu(c, h); if(hl) set.hl = hl;
  var pr = cfgSet(cid, set, o); chMetaUpd(); pr.catch(function(){ toast("Löschen fehlgeschlagen", false); }); }
var chActKbT = 0, chActRel = 0;   // chActRel: seit dem Loslassen nach dem Gedrückthalten keine neue Berührung (der Klick daraus schließt das Menü nicht)
function chActOpen(el){
  var id = el && el.getAttribute("data-mid"), m = id && chMsgById(id), me = acct.user && acct.user.uid; if(!m || !me) return; chActClose(true);
  // Tastatur offen (Ferdinand 07.12.2026, wie WhatsApp): Menü und Reaktionen kommen SOFORT, die Nachricht bleibt auf dem Bildschirm genau dort stehen;
  // danach darf die Tastatur zugehen (das Menü ist schon für den vollen Bildschirm angeordnet). Nach dem Schließen geht sie wieder auf.
  var kbF = chTyping() ? document.activeElement : null; clearTimeout(chActKbT); chActKbT = 0;
  if(CHSEL) return;   // Auswahl zum Löschen läuft: Antippen wählt nur aus
  var r = el.getBoundingClientRect(), W = innerWidth, H = innerHeight, mine = m.from===me, gone = chGone(chPartner(chOpen)) || !!m.del, c = CH.byId[chOpen], pinned = c && c.pin && c.pin.id===id;
  // sichtbarer Bereich (bei offener Tastatur nur der Teil darüber); Statusleiste/Home-Balken freihalten
  // in Bildschirm-Koordinaten rechnen und für den vollen Bildschirm anordnen (die Tastatur geht gleich zu); Versatz des sichtbaren Bereichs gleicht chActPos aus
  var vv = window.visualViewport, vT = vv ? vv.offsetTop : 0, top0 = 60, bot0 = 28; r = {top:r.top - vT, bottom:r.bottom - vT, left:r.left, right:r.right, width:r.width, height:r.height};
  var a = document.createElement("div"); a.id = "chAct"; a.setAttribute("role", "dialog"); a.setAttribute("aria-modal", "true"); a.setAttribute("aria-label", "Nachricht");
  var mm = el.cloneNode(true); mm.className = el.className.replace(/\b(rsw|rhl|tail|bfn|bfv|bfe)\b/g, "")+" cha-msg"; mm.removeAttribute("data-mid"); mm.style.transform = ""; mm.querySelectorAll("[data-act],.ch-reic,.ch-tm").forEach(function(x){ if(x.classList.contains("ch-reic") || x.classList.contains("ch-tm")) x.remove(); else x.removeAttribute("data-act"); });
  mm.style.left = r.left+"px"; mm.style.top = r.top+"px"; mm.style.width = r.width+"px";
  var my = (m.rx || {})[me] || "";
  var rx = document.createElement("div"); rx.className = "cha-rx"; rx.innerHTML = gone ? "" : CHRX.map(function(e){ return "<button type=\"button\" data-cha=\"rx\" data-e=\""+e+"\""+(my===e ? " class=\"sel\"" : "")+" aria-label=\"Reaktion "+e+"\">"+e+"</button>"; }).join("")+"<button type=\"button\" class=\"cha-more\" data-cha=\"more\" aria-label=\"Weitere Reaktionen\">"+ic("plus")+"</button>";
  var mn = document.createElement("div"); mn.className = "cha-menu"; mn.setAttribute("role", "menu");
  var it = function(k, icn, t, cls, extra){ return "<button type=\"button\" role=\"menuitem\" data-cha=\""+k+"\""+(cls ? " class=\""+cls+"\"" : "")+">"+ic(icn)+"<span>"+t+"</span>"+(extra || "")+"</button>"; };
  mn.innerHTML = "<small>"+esc(new Date(m.at || 0).toLocaleString("de-DE", {weekday:"short", day:"numeric", month:"short", hour:"2-digit", minute:"2-digit"}))+"</small>"+
    (m.del ? it("del", "del", "Löschen", "del") : (gone ? "" : it("reply", "reply", "Antworten"))+(m.t ? it("copy", "copy", "Kopieren") : "")+(m.eo ? "" : !chFwdOk(m) ? it("fwdna", "send", "Weiterleiten", "na", "<em>bald</em>") : it("fwd", "send", "Weiterleiten"))+(gone ? "" : it("pin", "fix", pinned ? "Fixierung lösen" : "Fixieren"))+
    (mine && !m.sys ? it("info", "info", "Info") : "")+(!mine && !m.sys && m.from ? it("report", "flag", "Melden", "del") : "")+it("del", "del", "Löschen", "del"));
  a.appendChild(mm); if(!gone) a.appendChild(rx); a.appendChild(mn); document.body.appendChild(a);
  chActM = {id:id, a:a, el:el, kb:kbF, dy:0};
  // Platz: Leiste über, Menü unter der Nachricht; passt es nicht, rückt alles zusammen ins Bild (Nachricht notfalls gekürzt)
  var rh = gone ? 0 : rx.offsetHeight, mh = mn.offsetHeight, rw = rx.offsetWidth, mw = mn.offsetWidth, ht = r.height;
  var lo = top0 + (rh ? rh + 10 : 0), hi = H - bot0 - mh - 10;
  if(hi - lo < ht){ ht = Math.max(60, hi - lo); mm.style.maxHeight = ht+"px"; }
  var y = Math.min(Math.max(r.top, lo), hi - ht);
  var cl = function(x, w){ return Math.max(12, Math.min(W - 12 - w, x)); };
  var ax = function(w){ return cl(mine ? r.right - w : r.left, w); };
  rx.style.left = ax(rw)+"px"; rx.style.top = (y - rh - 10)+"px"; rx.style.transformOrigin = (mine ? "right" : "left")+" bottom";
  mn.style.left = ax(mw)+"px"; mn.style.top = (y + ht + 10)+"px"; mn.style.transformOrigin = (mine ? "right" : "left")+" top";
  [mm, rx, mn].forEach(function(x){ x.__y = parseFloat(x.style.top) || 0; }); chActPos(); chActM.dy = y - r.top;
  if(vv){ chActM.vv = chActPos; vv.addEventListener("resize", chActPos); vv.addEventListener("scroll", chActPos); }
  el.style.visibility = "hidden"; document.body.classList.add("chact"); chNoSel();
  if(kbF){ requestAnimationFrame(function(){ if(chActM && chActM.kb===kbF) try { kbF.blur(); } catch(x){} }); }
  requestAnimationFrame(function(){ a.classList.add("on"); mm.style.transform = "translateY("+(y - r.top).toFixed(1)+"px)"; });
  try { if(navigator.vibrate) navigator.vibrate(10); } catch(x){}
  // Klick vom Loslassen derselben Berührung (z. B. Menü über contextmenu geöffnet) schließt nicht gleich wieder
  // Auf Touch-Geräten schließt nur ein NEUES Antippen des Hintergrunds (eine Berührung, die auf dem Menü begann) – nie der Klick vom Loslassen
  var aT = Date.now(), armed = !("ontouchstart" in window); a.addEventListener("touchstart", function(){ armed = true; }, {passive:true});
  a.addEventListener("click", function(ev){ ev.stopPropagation(); var b = ev.target.closest("[data-cha]"); if(!b){ if(armed && !chActRel && Date.now() - aT > 350) chActClose(); return; } chActDo(b.getAttribute("data-cha"), b); });
  a.addEventListener("touchmove", function(ev){ if(!ev.target.closest(".cha-rx.grid") && ev.cancelable) ev.preventDefault(); }, {passive:false});
}
document.addEventListener("keydown", function(e){ if(e.key==="Escape" && chActM){ e.stopPropagation(); chActClose(); } }, true);
function chNoSel(){ try { var sl = window.getSelection(); if(sl && sl.rangeCount && !(document.activeElement && /^(INPUT|TEXTAREA)$/.test(document.activeElement.tagName))) sl.removeAllRanges(); } catch(x){} }
// Auswahl gar nicht erst beginnen lassen (iOS startet sie beim langen Drücken trotz user-select teils doch)
document.addEventListener("selectstart", function(e){ var t = e.target && (e.target.nodeType===1 ? e.target : e.target.parentNode); if(t && t.closest && (chActM || t.closest("#chMsgs,#chAct"))) e.preventDefault(); }, true);
// Menü bleibt auf dem Bildschirm fest, auch wenn die Tastatur zugeht und der sichtbare Bereich sich verschiebt
function chActPos(){ var o = chActM; if(!o) return; var v = window.visualViewport, off = v ? v.offsetTop : 0;
  o.a.querySelectorAll(".cha-msg,.cha-rx,.cha-menu").forEach(function(x){ if(x.__y!=null) x.style.top = (x.__y + off)+"px"; }); }
function chActClose(now){ var o = chActM; chActM = null; if(!o) return; var a = o.a, el = o.el, v0 = window.visualViewport;
  if(o.vv && v0){ v0.removeEventListener("resize", o.vv); v0.removeEventListener("scroll", o.vv); }
  // war die Tastatur vorher offen: wieder öffnen (im selben Antippen, sonst lässt iOS sie zu)
  if(o.kb && o.kb.isConnected && chPage && chOpen && document.activeElement!==o.kb){ try { o.kb.focus({preventScroll:true}); } catch(x){} }
  var fin = function(){ if(a.parentNode) a.remove(); if(el) el.style.visibility = ""; if(!chActM) document.body.classList.remove("chact"); chNoSel(); };
  if(now){ fin(); return; } /* beim Ausblenden schon durchlässig: nächstes Antippen trifft den Chat */ a.style.pointerEvents = "none"; a.classList.remove("on"); var mm = a.querySelector(".cha-msg"); if(mm) mm.style.transform = ""; setTimeout(fin, 200); }
function chActDo(k, b){ var o = chActM; if(!o) return; var id = o.id, m = chMsgById(id);
  if(k==="rx"){ chActClose(); chReact(id, b.getAttribute("data-e")); return; }
  if(k==="more"){ var rx = o.a.querySelector(".cha-rx"), my = m && (m.rx || {})[acct.user.uid]; rx.classList.add("grid");
    rx.innerHTML = CHRX.concat(CHRX2).map(function(e){ return "<button type=\"button\" data-cha=\"rx\" data-e=\""+e+"\""+(my===e ? " class=\"sel\"" : "")+" aria-label=\"Reaktion "+e+"\">"+e+"</button>"; }).join("");
    var r = rx.getBoundingClientRect(), W = innerWidth; rx.style.left = Math.max(12, Math.min(W - 12 - r.width, r.left))+"px"; rx.style.top = Math.max(44, parseFloat(rx.style.top) - (r.height - 56))+"px";
    var vg = window.visualViewport; rx.__y = parseFloat(rx.style.top) - (vg ? vg.offsetTop : 0);
    var mn = o.a.querySelector(".cha-menu"); if(mn) mn.style.opacity = "0"; return; }
  if(k==="fwdna"){ toast((m && m.poll ? "Abstimmungen" : m && m.trip ? "Einladungen" : m && m.vo ? "Sprachnachrichten" : "Diese Nachricht")+" weiterleiten ist noch nicht verfügbar", false); return; }
  if(k==="fwd" || k==="del" || k==="report") o.kb = null;   // dort folgt ein eigenes Fenster: Tastatur nicht wieder öffnen
  // Löschen (Ferdinand 19.12.2026, IMG_3528): Menü sofort weg, die Nachricht bleibt an ihrem Platz (kein Zurückfliegen der Kopie,
  // FALLEN 9) und die Auswahl beginnt mit ihr; die Rückfrage kommt erst über den Papierkorb unten
  if(k==="del"){ chActClose(true); chSelStart(id, "del"); return; }
  // Weiterleiten wie WhatsApp (Ferdinand 20.12.2026, IMG_3579): dieselbe Auswahl, die gehaltene Nachricht ist schon gewählt
  if(k==="fwd"){ chActClose(true); chSelStart(id, "fwd"); return; }
  chActClose();
  if(k==="reply") chReSet(id);
  else if(k==="report") repMsg(chOpen, m);
  else if(k==="copy"){ var t = m && m.t || ""; try { navigator.clipboard.writeText(t).then(function(){ toast("Kopiert", false); }, function(){ toast("Kopieren nicht möglich", false); }); } catch(x){ toast("Kopieren nicht möglich", false); } }
  else if(k==="pin") chPinSet(id);
  else if(k==="info") rdInfoOpen(id);
}
function chSend(){
  var me = acct.user && acct.user.uid, inp = $("chIn"), txt = inp ? inp.value.trim().slice(0, 4000) : "";
  // Diagnose auch in der Home-Bildschirm-App (dort geht ?kbdiag nicht): „/kbdiag“ senden schaltet das Tastatur-Protokoll ein/aus, wird nicht verschickt
  if(txt==="/push"){ inp.value = ""; try { inp.blur(); } catch(e){} pushDiag(); return; }   // Diagnose Push (08g-push.js)
  if(txt==="/zaehler"){ inp.value = ""; try { inp.blur(); } catch(e){} bdgShow(); return; }   // Diagnose Zahl am Chat-Reiter (08c-lesen.js)
  if(txt==="/kbdiag"){ try { if(localStorage.getItem("rp-kbdiag")) localStorage.removeItem("rp-kbdiag"); else localStorage.setItem("rp-kbdiag", "1"); } catch(e){} inp.value = ""; location.reload(); return; }
  if(me && chNewOn && !chOpen && (txt || chDraft)){ toast("Gib zuerst oben den Namen eines Freundes ein", false); var ni = $("chNewIn"); if(ni) try { ni.focus({preventScroll:true}); } catch(e){} return; }
  if(!me || !chOpen || (!txt && !chDraft) || chGone(chPartner(chOpen))) return;
  if(chDraft && chDraft.al){ chAlSend(txt); return; }
  var u = chPartner(chOpen);
  // erste Nachricht im neuen Chat: Kopf wird zum normalen Chat-Kopf, Eingabe und Tastatur bleiben
  chNewDone(u);
  var now = Date.now(), msg = {from:me, t:txt, at:now}, pl = chDraft, isPh = chIsPhoto(pl); if(pl){ if(isPh) msg.photo = pl; else if(chIsDay(pl)) msg.day = pl; else msg.place = pl; }
  var re = chRe; if(re) msg.re = re;
  var cid0 = chOpen; CHTYP.at = 0; erwZu();
  if(inp){ inp.value = ""; chGrow(); } chDraft = null; chCompUpd(); renderChDraft(); chRe = null; renderChRe(); chSugSet(null); chDrSave();
  // nicht auf den Server warten: bei schlechtem Netz blieb Senden sonst in allen Chats gesperrt (25.12.2026)
  chCommit(cid0, msg).then(function(){ chErrNeu(cid0); }, function(e){ chFailAdd(cid0, msg, e); });
}
// Nachricht schreiben (Chat-Dokument + Verlauf in einem Schritt)
function chCommit(cid, msg, mdoc){ if(!fbDb) return Promise.reject({code:"unavailable"}); var me = msg.from, pl = msg.photo || msg.day || msg.place || msg.trip || msg.ct || msg.doc || null, isPh = !!msg.photo, read = {}, typ = {}; read[me] = msg.at; typ[me] = 0;
  var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
  b.set(cref, chDocSet(cid, Object.assign({at:msg.at, last:{t:msg.poll ? "Abstimmung: "+msg.poll.q.slice(0, 120) : (msg.t||"").slice(0, 140), from:me, at:msg.at, place:pl ? chLastPl(pl) : "", ph:isPh}, typ:typ}, erwSet(cid, msg))), {merge:true});
  var mref = mdoc || cref.collection("msgs").doc(); b.set(mref, msg);
  return b.commit().then(function(r){ chSpaet(cref, mref, msg); return r; }); }
/* Funkloch: Die Nachricht geht erst raus, wenn wieder Netz da ist, trug aber die Uhrzeit vom Tippen. Hatte die andere Person inzwischen
   gelesen, galt sie dort sofort als gelesen (kein Zähler, blaue Haken, obwohl niemand sie gesehen hat), und die Übersicht zeigte einen alten Stand.
   Kam die Bestätigung spät, zählt darum der Zeitpunkt des Rausgehens; mehrere behalten ihre Reihenfolge (25.12.2026, iPhone ebenso) */
var CHSPAET = 0;
function chSpaet(cref, mref, msg){ if(Date.now() - msg.at < 8000 || !fbDb) return;
  var at = CHSPAET = Math.max(Date.now(), CHSPAET + 1), b = fbDb.batch();
  try { b.update(mref, {at:at}); b.set(cref, Object.assign({at:at, last:{t:(msg.t||"").slice(0, 140), from:msg.from, at:at}}, msg.mn ? erwSet(cref.id, Object.assign({}, msg, {at:at})) : {}), {merge:true}); var p = b.commit(); if(p && p.catch) p.catch(function(){}); } catch(e){} }
/* Nicht gesendet (R5-2, wie iMessage): Blase bleibt blasser stehen, rotes ! daneben; Antippen sendet erneut. Nur für diese Sitzung. */
var CHFAIL = {};
// x = Anhang fürs erneute Senden: {al:[Fotos]} bzw. {vo:{bl}}
function chFailAdd(cid, msg, e, x){ if(!cid) return; (CHFAIL[cid] = CHFAIL[cid] || []).push({k:"f"+Date.now().toString(36)+Math.random().toString(36).slice(2, 6), msg:msg, x:x || null});
  if((e && e.code)==="permission-denied") toast("Nicht gesendet: keine Berechtigung", false);
  else if(chOpen!==cid) toast("Nachricht nicht gesendet – im Chat auf das rote ! tippen", false);
  if(chOpen===cid) renderChMsgs(true); }
function chFails(){ return (CHFAIL[chOpen] || []).map(function(f){ var m = Object.assign({}, f.msg); m.id = "fail-"+f.k; m.fail = f.k; return m; }); }
function chRetry(k){ var cid = chOpen, L = CHFAIL[cid] || [], f = L.filter(function(x){ return x.k===k; })[0]; if(!f || !acct.user) return;
  L.splice(L.indexOf(f), 1); var msg = Object.assign({}, f.msg, {at:Date.now()}); if(f.x && f.x.al){ chAlGo(cid, msg, f.x.al); return; } if(f.x && f.x.vo){ vrGo(cid, msg, f.x.vo); return; } if(f.x && f.x.doc){ cxDocGo(cid, msg, f.x.doc); return; } renderChMsgs(true);
  chCommit(cid, msg).catch(function(e){ chFailAdd(cid, msg, e); }); }
/* Höhe der Eingabe nach dem Text. „auto“ zum Nachmessen ändert kurz die Höhe des Verlaufs, der Browser rechnet dann alle Nachrichten neu
   (bei 700 Nachrichten je Buchstabe über 100 ms, Prüfung 25.12.2026). Deshalb nur nachmessen, wenn sich die Zeilenzahl ändern kann:
   Text passt nicht mehr, oder das Feld ist mehrzeilig und der Text wurde nicht bloß verlängert. */
function chGrow(){ var i = $("chIn"); if(!i) return; var v = i.value, alt = i._gv, h = i.offsetHeight;
  if(!i._ein){ var cs = getComputedStyle(i); i._ein = (parseFloat(cs.lineHeight) || 22) * 1.6 + (parseFloat(cs.paddingTop) || 0) + (parseFloat(cs.paddingBottom) || 0); }
  i._gv = v;
  if(!(i.style.height && alt!==undefined && i.scrollHeight <= h && (h < i._ein || v.indexOf(alt)===0))){ i.style.height = "auto"; i.style.height = Math.min(120, i.scrollHeight)+"px"; }
  chCompUpd(); }
function chNewDone(u){ if(!chNewOn) return; chNewOn = false; chNewQ = ""; var hd = document.querySelector("#chView .ch-head"); if(hd) hd.innerHTML = chHeadIn(u); var nr = $("chNewRes"); if(nr) nr.remove(); }
/* ---------- Sprachnachrichten ----------
   Ist nichts eingegeben, steht statt Senden der Aufnahme-Knopf (Symbol IC.voice = Mikrofon). Gedrückt halten = aufnehmen, loslassen = senden,
   nach links ziehen = verwerfen, nach oben ziehen = feststellen (freihändig; dann Verwerfen links, Senden rechts). Höchstens 2 Minuten.
   Speicher: kostenlos in Firestore (Storage bräuchte den Bezahltarif). Der Ton liegt als Daten-URL in eigenen Dokumenten
   chats/{cid}/msgs/{aid}, {aid}_1 … (je höchstens VRPART Zeichen) OHNE Feld „at“ – die Verlaufsabfrage (orderBy at) lädt sie daher
   nie mit; geholt wird erst beim Abspielen. Die Nachricht selbst trägt vo = {id, n (Teile), d (Sekunden), mt (Format), wv (Wellenform 0–9)}.
   Bestehende Regeln für msgs genügen (from = eigenes Konto). Aufnahme mit MediaRecorder (iPhone: audio/mp4 AAC), auch in Capacitor (WKWebView). */
var VR = null, VRMAX = 120, VRPART = 700000, CHAUD = {}, VP = {el:null, mid:"", ok:false, ld:false, raf:0, unl:false};
function vrOk(){ return !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia && window.MediaRecorder); }
function vrMime(){ var L = ["audio/mp4;codecs=mp4a.40.2", "audio/mp4", "audio/aac", "audio/webm;codecs=opus", "audio/webm", "audio/ogg;codecs=opus"];
  for(var i = 0; i < L.length; i++) try { if(MediaRecorder.isTypeSupported(L[i])) return L[i]; } catch(e){} return ""; }
function vrFmt(s){ s = Math.max(0, Math.round(+s || 0)); return Math.floor(s/60)+":"+String(s%60).padStart(2, "0"); }
// Text oder Anhang da → Senden, sonst Aufnahme-Knopf (ohne Aufnahme-Möglichkeit bleibt Senden)
function chCompUpd(){ var c = document.querySelector("#chView .ch-comp"), i = $("chIn"); if(!c) return; c.classList.toggle("has", !!((i && i.value.trim()) || chDraft) || !vrOk()); }
function vrDown(e, b){
  if(VR){ if(VR.st==="lock") vrStop(true); return; }   // festgestellt: Knopf ist jetzt Senden
  var me = acct.user && acct.user.uid; if(!me) return;
  if(chNewOn && !chOpen){ toast("Gib zuerst oben den Namen eines Freundes ein", false); return; }
  if(!chOpen || chGone(chPartner(chOpen))) return;
  if(chNurText()){ chTxtHinweis(); return; }
  if(!vrOk()){ toast("Sprachnachrichten kann dieser Browser nicht aufnehmen", false); return; }
  vpStop(); vpUnlock();
  // Ton-Analyse für die Wellenform: muss auf dem iPhone direkt beim Antippen entstehen
  var AC = window.AudioContext || window.webkitAudioContext, ctx = null; try { ctx = AC ? new AC() : null; } catch(x){ ctx = null; }
  var v = VR = {pid:e.pointerId, x0:e.clientX, y0:e.clientY, held:true, st:"wait", t0:Date.now(), ts:0, ctx:ctx, pk:[], cid:chOpen, dx:0, dy:0};
  b.classList.add("hold");
  navigator.mediaDevices.getUserMedia({audio:{echoCancellation:true, noiseSuppression:true, autoGainControl:true}}).then(function(st){
    if(VR!==v || !v.held){ st.getTracks().forEach(function(t){ t.stop(); }); if(VR===v){ VR = null; vrEnd(v); vrReset(); }
      if(VR!==v) toast(Date.now() - v.t0 > 700 ? "Mikrofon ist bereit – zum Aufnehmen gedrückt halten" : "Zum Aufnehmen gedrückt halten", false); return; }
    vrBegin(v, st);
  }, function(err){ if(VR===v){ VR = null; vrEnd(v); vrReset(); }
    toast(/NotAllowed|Permission|Security/i.test((err && (err.name || err.message)) || "") ? "Kein Zugriff aufs Mikrofon – bitte in den Einstellungen erlauben" : "Mikrofon nicht verfügbar", false); });
}
function vrBegin(v, st){
  var mt = vrMime(), mr = null;
  try { mr = new MediaRecorder(st, mt ? {mimeType:mt, audioBitsPerSecond:48000} : {audioBitsPerSecond:48000}); }
  catch(x){ try { mr = new MediaRecorder(st); } catch(y){ mr = null; } }
  v.stream = st; if(!mr){ VR = null; vrEnd(v); vrReset(); toast("Aufnahme nicht möglich", false); return; }
  v.st = "rec"; v.mr = mr; v.ch = []; v.mt = String(mr.mimeType || mt || "audio/mp4").split(";")[0]; v.ts = Date.now();
  mr.ondataavailable = function(ev){ if(ev.data && ev.data.size) v.ch.push(ev.data); };
  mr.onstop = function(){ v.aus = 1; vrHalt(v); };   // vom System beendet (Anruf, Mikrofon entzogen)
  mr.start(400);
  if(v.ctx) try { if(v.ctx.state==="suspended") v.ctx.resume(); var src = v.ctx.createMediaStreamSource(st); v.an = v.ctx.createAnalyser(); v.an.fftSize = 512; src.connect(v.an); v.buf = new Uint8Array(v.an.fftSize); } catch(x){ v.an = null; }
  v.iv = setInterval(function(){ vrTick(v); }, 80);
  vrUi();
}
function vrDur(v){ return v.ts ? ((v.halt || Date.now()) - v.ts) / 1000 : 0; }
/* Unterbrochen (Anruf, App im Hintergrund, Mikrofon weg): Aufnahme anhalten, Leiste bleibt stehen, Senden oder Verwerfen entscheidet die
   Person. Vorher lief die Uhr weiter und nach 2 Minuten ging die Aufnahme ungefragt raus (25.12.2026, iPhone-App ebenso) */
function vrHalt(v){
  if(!v || VR!==v || v.halt || (v.st!=="rec" && v.st!=="lock")) return;
  v.halt = Date.now(); clearInterval(v.iv);
  if(vrDur(v) < 0.7){ vrStop(false); return; }
  v.st = "lock"; v.dx = v.dy = 0;
  try { if(v.mr.state!=="inactive") v.mr.stop(); } catch(x){}
  if(v.stream) v.stream.getTracks().forEach(function(t){ t.stop(); });   // Mikrofon gleich freigeben
  var b = document.querySelector("#chView .ch-rec"), lk = document.querySelector("#chView .ch-vlk"); if(b) b.style.transform = ""; if(lk) lk.style.transform = "";
  vrUi();
}
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="hidden") vrHalt(VR); });
// alle 80 ms: Lautstärke-Spitze merken, Zeit und Live-Wellenform zeigen
function vrTick(v){
  if(VR!==v) return; var a = 0;
  if(v.an){ v.an.getByteTimeDomainData(v.buf); for(var i = 0; i < v.buf.length; i++){ var d = Math.abs(v.buf[i] - 128); if(d > a) a = d; } a /= 128; }
  v.pk.push(a);
  if(vrDur(v) >= VRMAX){ vrStop(true); toast("Höchstens 2 Minuten – Sprachnachricht gesendet", false); return; }
  vrUi();
}
function vrUi(){
  var v = VR, box = $("chVRec"), c = document.querySelector("#chView .ch-comp"); if(!box || !c || !v || v.st==="wait") return;
  c.classList.add("vrec"); c.classList.toggle("vlock", v.st==="lock"); c.classList.toggle("vhalt", !!v.halt);
  if(box.getAttribute("data-st")!==v.st){ box.setAttribute("data-st", v.st);
    box.innerHTML = (v.st==="lock" ? "<button type=\"button\" class=\"ch-vdel\" data-act=\"vrdel\" aria-label=\"Sprachnachricht verwerfen\">"+ic("del")+"</button>" : "")+
      "<i class=\"ch-vrdot\" aria-hidden=\"true\"></i><span class=\"ch-vtm\">0:00</span><span class=\"ch-vlive\" aria-hidden=\"true\"></span>"+
      (v.st==="lock" ? "" : "<span class=\"ch-vcan\">"+ic("back")+"Abbrechen</span>"); }
  box.hidden = false;
  box.querySelector(".ch-vtm").textContent = vrFmt(Math.floor(vrDur(v)));
  box.querySelector(".ch-vlive").innerHTML = v.pk.slice(-34).map(function(a){ return "<i style=\"height:"+Math.round(14 + Math.min(1, a * 2.4) * 86)+"%\"></i>"; }).join("");
  var cn = box.querySelector(".ch-vcan"); if(cn){ cn.style.opacity = String(Math.max(0.2, 1 + v.dx / 120)); cn.style.transform = "translateX("+Math.round(v.dx * 0.5)+"px)"; }
  var lk = c.querySelector(".ch-vlk"); if(lk) lk.style.transform = "translateY("+Math.round(v.dy * 0.5)+"px)";
}
// Finger ziehen: nach links verwerfen, nach oben feststellen; der Knopf folgt in die stärkere Richtung
function vrMove(e){
  var v = VR; if(!v || v.st==="lock") return; var b = document.querySelector("#chView .ch-rec");
  v.dx = Math.min(0, e.clientX - v.x0); v.dy = Math.min(0, e.clientY - v.y0);
  if(v.st==="rec" && v.dx < -110){ vrStop(false); return; }
  if(v.st==="rec" && v.dy < -70 && Math.abs(v.dy) > Math.abs(v.dx)){ v.st = "lock"; v.dx = v.dy = 0; if(b) b.style.transform = ""; var lk = document.querySelector("#chView .ch-vlk"); if(lk) lk.style.transform = ""; vrUi(); return; }
  if(b) b.style.transform = Math.abs(v.dx) > Math.abs(v.dy) ? "translateX("+Math.round(v.dx * 0.6)+"px)" : "translateY("+Math.round(v.dy * 0.6)+"px)";
  vrUi();
}
function vrUp(cancel){
  var v = VR; if(!v) return; v.held = false;
  if(v.st==="lock" || v.st==="wait") return;   // festgestellt läuft weiter; „wait“: Mikrofon-Freigabe läuft noch
  if(cancel){ vrStop(false); return; }
  if(Date.now() - v.ts < 700){ vrStop(false); toast("Zum Aufnehmen gedrückt halten", false); return; }
  vrStop(true);
}
function vrEnd(v){ clearInterval(v.iv); if(v.stream) v.stream.getTracks().forEach(function(t){ t.stop(); }); if(v.ctx) try { v.ctx.close(); } catch(x){} }
function vrReset(){ var c = document.querySelector("#chView .ch-comp"), box = $("chVRec"), b = document.querySelector("#chView .ch-rec"), lk = document.querySelector("#chView .ch-vlk");
  if(c) c.classList.remove("vrec", "vlock", "vhalt"); if(box){ box.hidden = true; box.innerHTML = ""; box.removeAttribute("data-st"); }
  if(b){ b.classList.remove("hold"); b.style.transform = ""; } if(lk) lk.style.transform = ""; }
// Aufnahme beenden; send = verschicken, sonst verwerfen
function vrStop(send){
  var v = VR; if(!v) return; VR = null; clearInterval(v.iv); vrReset();
  var dur = vrDur(v), mr = v.mr, done = false;
  if(!mr){ vrEnd(v); return; }
  var fin = function(){ if(done) return; done = true; vrEnd(v); if(!send) return;
    var bl = new Blob(v.ch, {type:v.mt}); if(!bl.size){ toast("Die Aufnahme ist leer", false); return; } vrSend(v.cid, bl, dur, v.pk); };
  mr.onstop = fin;
  try { if(mr.state!=="inactive") mr.stop(); else if(v.aus) fin(); else setTimeout(fin, 1000); } catch(x){ fin(); }
}
// Wellenform: n Balken (0–9), relativ zur lautesten Stelle; kurze Nachrichten bekommen weniger Balken
function vrWave(pk, dur){ var n = Math.max(18, Math.min(40, Math.round(12 + dur * 1.5))), mx = Math.max.apply(null, pk.concat([0.02])), out = "";
  for(var i = 0; i < n; i++){ var a = Math.floor(i * pk.length / n), z = Math.max(a + 1, Math.floor((i + 1) * pk.length / n)), m = 0;
    for(var j = a; j < z && j < pk.length; j++) if(pk[j] > m) m = pk[j]; out += Math.min(9, Math.round(m / mx * 9)); }
  return out; }
/* seit 13.12.2026: Ton als Datei chats/{cid}/vo/{id} in Storage (vo.st = 1, n = 0, Regeln (4)); geht das nicht, wie früher in Teilen als Base64 */
function vrSend(cid, bl, dur, pk){
  var me = acct.user && acct.user.uid; if(!me || !fbDb || !cid) return;
  if(bl.size >= 6*1024*1024 || (!spOn() && bl.size * 4 / 3 > VRPART * 8 - 100)){ toast("Die Sprachnachricht ist zu groß", false); return; }
  var aid = chMsgsCol(cid).doc().id || uid("vo"), msg = {from:me, t:"", at:Date.now(), vo:{id:aid, n:0, d:Math.round(dur * 10) / 10, mt:"", wv:vrWave(pk, dur)}};
  if(chRe && chOpen===cid){ msg.re = chRe; chRe = null; renderChRe(); chDrSave(); }
  if(chOpen===cid) chNewDone(chPartner(cid));
  CHAUD[aid] = URL.createObjectURL(bl);   // eigene Nachricht sofort abspielbar
  vrGo(cid, msg, {bl:bl}); }
/* Hochladen und schreiben (auch für „erneut senden“): die Blase steht sofort im Verlauf (Uhr-Symbol); scheitert es, bleibt sie mit rotem !
   stehen, die Aufnahme geht nicht mehr verloren (25.12.2026) */
function vrGo(cid, msg, x){ var me = msg.from, vo = msg.vo, bl = x.bl, mref = chMsgsCol(cid), mdoc = mref.doc(), teile = [], pfad = "chats/"+cid+"/vo/"+vo.id;
  (CHPEND[cid] = CHPEND[cid] || []).push(Object.assign({id:mdoc.id, pend:1}, msg)); if(chOpen===cid) renderChMsgs(true);
  var viaFs = function(){ return new Promise(function(res, rej){ var fr = new FileReader(); fr.onerror = function(){ rej(new Error("Aufnahme nicht lesbar")); };
      fr.onload = function(){ var data = String(fr.result || ""), n = Math.ceil(data.length / VRPART); if(n > 8){ rej(new Error("zu groß")); return; }
        delete vo.st; vo.n = n; vo.mt = bl.type || "audio/mp4"; teile = []; for(var i = 0; i < n; i++) teile.push({from:me, aud:data.slice(i * VRPART, (i + 1) * VRPART), i:i, n:n, mt:vo.mt}); res(); };
      fr.readAsDataURL(bl); }); };
  var mt = String(bl.type || "audio/mp4").split(";")[0].trim() || "audio/mp4";
  (spOn() ? spPut(pfad, bl, {contentType:mt, customMetadata:{by:me}}).then(function(){ vo.st = 1; vo.n = 0; vo.mt = mt; },
    function(e){ errNote("Storage-Upload Sprachnachricht: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); return viaFs(); }) : viaFs()).then(function(){
    var b = fbDb.batch(); msg.at = Date.now();
    b.set(fbDb.collection("chats").doc(cid), chDocSet(cid, {at:msg.at, last:{t:"Sprachnachricht · "+vrFmt(vo.d), from:me, at:msg.at, place:"", ph:false, vo:true}}), {merge:true});
    teile.forEach(function(p, i){ b.set(mref.doc(i ? vo.id+"_"+i : vo.id), p); });
    b.set(mdoc, msg); return b.commit(); }).then(function(){ chPendDel(cid, mdoc.id); chErrNeu(cid); }, function(e){
    if(vo.st){ delete vo.st; spDel(pfad).catch(function(){}); } chPendDel(cid, mdoc.id); chFailAdd(cid, msg, e, {vo:x}); }); }
/* Abspielen: ein gemeinsames Audio-Element. iOS erlaubt späteres Abspielen nur, wenn es einmal direkt beim Antippen gestartet wurde (vpUnlock). */
var VPSIL = "data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=";
function vpEl(){ if(VP.el) return VP.el; var a = VP.el = new Audio(); a.preload = "auto";
  a.addEventListener("ended", function(){ VP.mid = ""; VP.ok = false; vpUi(); });
  a.addEventListener("pause", vpUi); a.addEventListener("play", function(){ cancelAnimationFrame(VP.raf); (function lp(){ vpUi(); if(!a.paused && VP.mid) VP.raf = requestAnimationFrame(lp); })(); });
  return a; }
// Tempo 1× / 1,5× / 2× (Ferdinand 25.12.2026, Messenger-Punkt 7): gilt für alle Sprachnachrichten und bleibt auf dem Gerät gemerkt
var VPTEMPO = [1, 1.5, 2];
function vpSpd(){ var v = 1; try { v = +localStorage.getItem("rp-vospd") || 1; } catch(e){} return VPTEMPO.indexOf(v) > -1 ? v : 1; }
function vpSpdSet(a, v){ try { a.defaultPlaybackRate = v; a.playbackRate = v; } catch(e){} }   // default: sonst setzt eine neue src auf 1× zurück
function vpSpdTxt(v){ return String(v).replace(".", ",")+"×"; }
function vpSpdNext(){ var v = VPTEMPO[(VPTEMPO.indexOf(vpSpd()) + 1) % VPTEMPO.length]; try { localStorage.setItem("rp-vospd", v); } catch(e){} if(VP.el) vpSpdSet(VP.el, v); vpUi(); }
function vpUnlock(){ if(VP.unl) return; VP.unl = true; var a = vpEl(); try { a.src = VPSIL; var p = a.play(); if(p && p.catch) p.catch(function(){}); } catch(e){} }
function vpStop(){ if(VP.el && !VP.el.paused) try { VP.el.pause(); } catch(e){} VP.mid = ""; VP.ok = false; VP.ld = false; }
function vpLoad(vo, cid){
  if(CHAUD[vo.id]) return Promise.resolve(CHAUD[vo.id]);
  if(!fbDb) return Promise.reject(new Error("offline"));
  if(vo.st) return spLoad("chats/"+cid+"/vo/"+vo.id).then(function(u){ return (CHAUD[vo.id] = u); });
  var mref = fbDb.collection("chats").doc(cid).collection("msgs"), ids = [];
  for(var i = 0; i < (vo.n || 1); i++) ids.push(i ? vo.id+"_"+i : vo.id);
  return Promise.all(ids.map(function(id){ return mref.doc(id).get(); })).then(function(ds){
    var s = ds.map(function(d){ var v = d.exists && d.data(); if(!v || typeof v.aud!=="string") throw new Error("fehlt"); return v.aud; }).join("");
    var k = s.indexOf(","), bin = atob(s.slice(k + 1)), arr = new Uint8Array(bin.length); for(var j = 0; j < bin.length; j++) arr[j] = bin.charCodeAt(j);
    return (CHAUD[vo.id] = URL.createObjectURL(new Blob([arr], {type:vo.mt || s.slice(5, s.indexOf(";")) || "audio/mp4"})));
  });
}
function vpMsg(mid){ return chMsgs.filter(function(x){ return x.id===mid; })[0]; }
// f = Stelle 0…1 (Antippen der Wellenform), sonst Abspielen/Anhalten
function vpToggle(mid, f){
  var m = vpMsg(mid); if(!m || !m.vo) return; var a = vpEl();
  if(VP.mid===mid && VP.ok){ if(f!=null) a.currentTime = f * vpDur(m); if(a.paused || f!=null){ var p = a.play(); if(p && p.catch) p.catch(function(){}); } else a.pause(); vpUi(); return; }
  if(VP.mid===mid && VP.ld) return;
  if(!a.paused) a.pause(); vpUnlock();
  VP.mid = mid; VP.ok = false; VP.ld = true; vpUi();
  vpLoad(m.vo, chOpen).then(function(url){
    if(VP.mid!==mid) return; VP.ld = false; VP.ok = true;
    var go = function(){ if(f) try { a.currentTime = f * vpDur(m); } catch(e){} };
    a.src = url; vpSpdSet(a, vpSpd()); if(f) a.addEventListener("loadedmetadata", go, {once:true});
    var p = a.play(); if(p && p.catch) p.catch(function(){ VP.ok = false; VP.mid = ""; vpUi(); toast("Abspielen nicht möglich – bitte nochmal antippen", false); });
    vpUi();
  }, function(){ if(VP.mid===mid){ VP.mid = ""; VP.ld = false; vpUi(); } toast("Sprachnachricht konnte nicht geladen werden", false); });
}
function vpDur(m){ var a = VP.el; return a && VP.mid===m.id && isFinite(a.duration) && a.duration > 0 ? a.duration : +(m.vo && m.vo.d) || 0; }
function vpSeek(w, x){ var r = w.getBoundingClientRect(); if(!r.width) return; vpToggle(w.getAttribute("data-k"), Math.max(0, Math.min(0.99, (x - r.left) / r.width))); }
function vpUi(){
  var box = $("chMsgs"); if(!box) return; var a = VP.el;
  box.querySelectorAll(".ch-vo").forEach(function(el){
    var mid = el.getAttribute("data-mid"), cur = !!VP.mid && mid===VP.mid, on = cur && VP.ok && a && !a.paused;
    el.classList.toggle("pl", on); el.classList.toggle("ld", cur && VP.ld);
    // solange sie dran ist (auch angehalten), steht statt des Bildes der Tempo-Knopf (wie WhatsApp)
    var sp = el.querySelector(".ch-vsp"); if(sp && sp.hidden===cur){ sp.hidden = !cur; el.classList.toggle("cur", cur); }
    if(cur && sp){ var st = vpSpdTxt(vpSpd()); if(sp.textContent!==st){ sp.textContent = st; sp.setAttribute("aria-label", "Tempo "+st+", ändern"); } }
    var bt = el.querySelector(".ch-vp"); if(bt) bt.setAttribute("aria-label", on ? "Sprachnachricht anhalten" : "Sprachnachricht abspielen");
    var d = +el.getAttribute("data-d") || 0, t = cur && VP.ok && a ? a.currentTime : 0, dd = cur && a && isFinite(a.duration) && a.duration > 0 ? a.duration : d, p = dd ? Math.min(1, t / dd) : 0;
    var bars = el.querySelectorAll(".ch-vw i"), k = Math.round(p * bars.length);
    for(var i = 0; i < bars.length; i++) bars[i].classList.toggle("on", i < k);
    var dot = el.querySelector(".ch-vdot"); if(dot) dot.style.left = (p * 100).toFixed(1)+"%";
    var tl = el.querySelector(".ch-vt"); if(tl) tl.textContent = vrFmt(cur && t > 0 ? t : d);
  });
}
function chVoHTML(m, tm, inBox){ if(chNurText()) return chVoTxtHTML(m, tm);   // Speicherkonzept 17.12.2026 (08k)
  var v = m.vo, w = String(v.wv || "").replace(/[^0-9]/g, "") || "333333333333333333", k = esc(m.id);
  // wie WhatsApp (17.12.2026): Abspielen, Welle mit Punkt an der Abspielstelle, darunter Dauer und Uhrzeit, rechts Bild des Absenders
  return "<div class=\"ch-bub ch-vo"+(inBox ? " inbox" : "")+"\" data-mid=\""+k+"\" data-d=\""+(+v.d || 0)+"\"><button type=\"button\" class=\"ch-vp\" data-act=\"chvoplay\" data-k=\""+k+"\" aria-label=\"Sprachnachricht abspielen\">"+icf("play", "vpl")+icf("pause", "vpa")+"</button>"+
    "<span class=\"ch-vcol\"><span class=\"ch-vw\" data-act=\"chvoseek\" data-k=\""+k+"\" role=\"slider\" aria-label=\"Stelle wählen\" aria-valuemin=\"0\" aria-valuemax=\""+Math.round(+v.d || 0)+"\">"+w.split("").map(function(c){ return "<i style=\"height:"+Math.round(16 + (+c) * 9.3)+"%\"></i>"; }).join("")+"<b class=\"ch-vdot\"></b></span>"+
    "<span class=\"ch-vinfo\"><small class=\"ch-vt\">"+vrFmt(v.d)+"</small>"+(tm || "")+"</span></span>"+
    "<span class=\"ch-vav\">"+chAv(m.from, "ch-vavi")+"<i>"+ic("voice", "")+"</i><button type=\"button\" class=\"ch-vsp\" data-act=\"chvospd\" hidden></button></span></div>"; }
// Aufnahme-Knopf: Zeiger-Ereignisse (Finger, Maus); kein Scrollen, kein Lupen-/Kopiermenü, Tastatur bleibt, wie sie ist
document.addEventListener("pointerdown", function(e){ var b = e.target.closest && e.target.closest("#chView .ch-rec"); if(!b) return; e.preventDefault(); vrDown(e, b); }, true);
document.addEventListener("pointermove", function(e){ if(VR && VR.pid===e.pointerId) vrMove(e); }, true);
document.addEventListener("pointerup", function(e){ if(VR && VR.pid===e.pointerId) vrUp(false); }, true);
document.addEventListener("pointercancel", function(e){ if(VR && VR.pid===e.pointerId) vrUp(true); }, true);
document.addEventListener("touchstart", function(e){ if(e.target.closest && e.target.closest("#chView .ch-rec")) e.preventDefault(); }, {capture:true, passive:false});
document.addEventListener("contextmenu", function(e){ if(e.target.closest && e.target.closest("#chView .ch-rec")) e.preventDefault(); }, true);
/* Chat und Tastatur (iOS). Grundsatz: Die Chat-Fläche (#chView) deckt IMMER den ganzen Bildschirm ab – es kann nie die Karte
   durchscheinen. Nur der Inhalt (.ch-conv: Kopf, Verlauf, Eingabe) bekommt beim Tippen die Höhe des sichtbaren Bereichs
   (visualViewport.height) und sitzt an dessen Oberkante (offsetTop). Damit stimmt die Lage, egal ob iOS die Seite verschiebt,
   die Höhe des Layouts mitändert oder gar nichts meldet. Ob die Tastatur offen ist, wird NICHT aus innerHeight geschlossen
   (das war der Fehler: wenn iOS innerHeight mitverkleinert, blieb der Chat auf der geschätzten halben Höhe stehen).
   Beim Antippen sitzt die Eingabe sofort an der erwarteten Stelle über der Tastatur (Höhe vom letzten Mal, sonst vorsichtig
   geschätzt), damit iOS die Seite gar nicht erst verschiebt; sobald iOS die echte Höhe meldet, gilt nur noch die. */
var CHKB = {on:false, h0:0, got:false, t:0, cur:0, raf:0, closing:false, fb:1200};
function chKbKey(){ return (matchMedia("(display-mode: standalone)").matches || navigator.standalone ? "a" : "b")+Math.round(innerWidth)+"x"+Math.round(CHKB.h0); }
// erste Schätzung (noch nie gemessen): iPhone-Tastatur mit Wortvorschlägen und Formularleiste ist hochkant gut 380 pt hoch – lieber etwas zu viel
function chKbGuess(){ var v = 0; try { v = +(JSON.parse(localStorage.getItem("rp-chkb") || "{}")[chKbKey()] || 0); } catch(e){}
  var q = innerWidth > innerHeight; return v > 100 && v < CHKB.h0 - 100 ? v : Math.round(Math.max(CHKB.h0 * 0.35, CHKB.h0 - (q ? Math.min(300, CHKB.h0 * 0.6) : 400))); }
function chKbSave(h){ try { var o = JSON.parse(localStorage.getItem("rp-chkb") || "{}"); o[chKbKey()] = Math.round(h); localStorage.setItem("rp-chkb", JSON.stringify(o)); } catch(e){} }
var chSbEl = null;
function chSafeB(){ if(!chSbEl){ chSbEl = document.createElement("div"); chSbEl.style.cssText = "position:fixed;bottom:0;left:0;width:0;height:var(--sab);visibility:hidden;pointer-events:none"; document.body.appendChild(chSbEl); } return chSbEl.offsetHeight; }
function chTyping(){ var el = $("chView"), ae = document.activeElement; return !!(el && chPage && (chOpen || chNewOn) && ae && el.contains(ae) && isTypeField(ae)); }
/* Höhe des Chat-Inhalts setzen – gleitend wie die iOS-Tastatur, aber OHNE die Höhe Bild für Bild zu ändern (Ferdinand 09.12.2026:
   „ruckelt beim Öffnen/Schließen der Tastatur“). Ursache war: Höhe per rAF in jedem Bild neu → jedes Bild Neuaufbau des ganzen
   Verlaufs (Layout + Unschärfe-Kopf) und scrollTop – auf dem iPhone läuft das hinter der Tastatur her. REGEL TASTATUR-FLÜSSIG:
   Endlage SOFORT einmal setzen (Höhe, Ende des Verlaufs), dann nur per transform von der alten sichtbaren Lage gleiten (FLIP),
   Dauer/Kurve wie die Tastatur (--kbease). Läuft schon eine Bewegung, geht es von der gerade sichtbaren Lage weiter. */
// Dauer wie die iPhone-Tastatur: Kurve (.38,.7,.125,1) über 0,5 s (Apple-Entwicklerforum 48088: Tastatur-Kurve mit doppelter Dauer;
// Ferdinand 09.12.: mit 0,3/0,25 s lief der Chat der Tastatur auf beiden Wegen voraus)
var CHKBT = 500;
var KBFREE = 0;
var KBDLOG = null;   // ?kbdiag: Protokollzeile schreiben (09-profil.js)   // bis zu dieser Zeit darf iOS die Seite selbst scrollen (Tastatur wechselt die Höhe), siehe 09-profil.js
/* Tastatur wird bei offener Eingabe HÖHER (Wechsel auf Emoji/Genmoji). Wie bei WhatsApp soll das Feld EINMAL gleichmäßig über die neue
   Tastaturkante gleiten. iOS (WebKit) verschiebt dabei selbst den sichtbaren Bereich (visualViewport.offsetTop, ?kbdiag IMG_3394: 0→46 in
   ~150 ms), weil das Feld im Moment des Wechsels von der höheren Tastatur verdeckt wäre. Das entscheidet iOS, BEVOR die App etwas erfährt,
   und es läuft außerhalb von JavaScript (Quellen: mo4tech „iOS keyboard puzzles“: erzwungenes Scrollen lässt sich nicht verhindern;
   viewport-lock/README: scrollTo(0,0) dagegen flackert; wingo-ui: offsetTop gehört in die Rechnung). Gelernt am iPhone (IMG_3388–3395):
   - dagegen zurücksetzen → Seite schaukelt; danach angleichen → Feld geht hoch und wieder runter; live per JS ausgleichen → hinkt ein Bild nach, zuckt.
   Darum (v960): Die iOS-Verschiebung NICHT bekämpfen, sondern mitnutzen. Der Chat ist offsetTop + sichtbare Höhe hoch (--chh), die Eingabe
   fährt also mit der iOS-Verschiebung ohne JavaScript flüssig nach oben; nur der Kopf bleibt per --cht stehen. Die App ergänzt sofort
   per Gleiten nur den Rest (Tastatur-Zuwachs minus iOS-Verschiebung). Wie weit iOS verschiebt, merkt sich die App je Gerät/Modus
   (rp-chkbp) und rechnet beim nächsten Wechsel gleich damit; bei Ruhe einmal angleichen. Die Seite bleibt verschoben, bis die Tastatur zugeht. */
function chPanGet(){ try { var v = JSON.parse(localStorage.getItem("rp-chkbp") || "{}")[chKbKey()]; return typeof v==="number" ? v : null; } catch(e){ return null; } }
function chPanSave(v){ try { var o = JSON.parse(localStorage.getItem("rp-chkbp") || "{}"); o[chKbKey()] = Math.round(v); localStorage.setItem("rp-chkbp", JSON.stringify(o)); } catch(e){} }
function chKbWait(ms){ clearTimeout(CHKB.ht); CHKB.ht = setTimeout(chKbAdopt, Date.now() + ms > CHKB.pdl ? Math.max(0, CHKB.pdl - Date.now()) : ms); }
function chKbAdopt(){ clearTimeout(CHKB.ht); if(!CHKB.pend) return;
  var el = $("chView"), vv = window.visualViewport;
  if(!CHKB.on || !el || !vv || !chTyping()){ CHKB.pend = 0; return; }
  var t = Math.max(0, vv.offsetTop || 0), z = CHKB.hk + t;
  if(CHKB.pend===1 && !(CHKB.room < 1e9 && t - (CHKB.pt || 0) >= CHKB.room - 1)) chPanSave(Math.max(0, t - (CHKB.pt || 0)));   // durch den Seitenrand begrenzt: nichts lernen   // so weit hat iOS beim Wechsel zusätzlich verschoben   // so weit hat iOS beim Wechsel verschoben – nächstes Mal gleich so rechnen
  if(KBDLOG) KBDLOG("adopt", " t"+Math.round(t)+" p"+Math.round(CHKB.p || 0)+" d"+Math.round(z - CHKB.cur)+" w"+(Date.now() - CHKB.pt0));   // ?kbdiag
  CHKB.pend = 0; CHKB.p = t;
  if(Math.abs(z - CHKB.cur) >= 1) chSetH(el, z, 250); }
/* Kopf fest beim Emoji-Wechsel (Ferdinand 09.12.2026 21:11: „Kopfzeile rutscht kurz hoch und wieder runter“). iOS verschiebt den sichtbaren Bereich
   Bild für Bild (offsetTop), meldet das aber nicht zuverlässig per Ereignis, und die Abfrage alle 200 ms ruht während des Gleitens (CHKB.anim) →
   der Kopf fuhr mit der Seite hoch und kam erst bis zu 0,5 s später zurück. Darum liest die App während jedes Tastatur-Wechsels JEDES BILD
   (requestAnimationFrame, vor dem Zeichnen) die Verschiebung und setzt --cht/--chtop nur, wenn sie sich geändert hat (nur translate, kein Layout). */
function chHdLoop(ms){ CHKB.hdTill = Math.max(CHKB.hdTill || 0, Date.now() + ms); if(CHKB.hdRaf) return;
  var step = function(){ CHKB.hdRaf = 0; if(!CHKB.on || !CHKB.got || Date.now() > CHKB.hdTill) return;
    var el = $("chView"), vv = window.visualViewport;
    if(el && vv && el.classList.contains("kbt")){ var t = Math.max(0, Math.round(vv.offsetTop || 0)), v = t+"px";
      if(el.style.getPropertyValue("--cht")!==v){ el.style.setProperty("--cht", v); document.documentElement.style.setProperty("--chtop", v); CHKB.hdN = (CHKB.hdN || 0) + 1; } }
    CHKB.hdRaf = requestAnimationFrame(step); };
  CHKB.hdRaf = requestAnimationFrame(step); }
function chMvEls(conv, box){ var kids = [].slice.call(conv.children), i = kids.indexOf(box); return kids.slice(i + 1).filter(function(x){ return !x.hidden && x.getClientRects().length; }); }
function chSetH(el, h, dur, done, apply, ease){ cancelAnimationFrame(CHKB.raf); clearTimeout(CHKB.st); CHKB.shOn = false;
  var conv = el.querySelector(".ch-conv"), box = $("chMsgs"); if(box && !conv.contains(box)) box = null;
  var end = !!box && box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  var all = conv ? chMvEls(conv, box) : []; if(end) all.push(box);
  var vv = window.visualViewport, vt = function(){ return vv ? vv.offsetTop || 0 : 0; }, t0 = vt();
  var b0 = all.map(function(x){ return x.getBoundingClientRect().bottom - t0; });   // sichtbare Lage vorher (mit laufender Verschiebung, abzüglich iOS-Verschiebung)
  all.concat(box ? [box] : []).forEach(function(x){ x.style.transition = "none"; x.style.transform = ""; }); if(box) box.style.marginTop = "";
  if(apply) apply();   // Klassen/Verschiebung (offsetTop) erst NACH der Messung ändern
  CHKB.cur = h; el.style.setProperty("--chh", Math.round(h)+"px"); if(end) box.scrollTop = box.scrollHeight;   // Endlage: einmal Layout
  var fin = function(){ all.forEach(function(x){ x.style.transition = ""; x.style.transform = ""; });
    if(box && box.style.marginTop){ box.style.marginTop = ""; if(end) box.scrollTop = box.scrollHeight; } CHKB.anim = false; el.classList.remove("kbmv"); if(done) done(); };
  if(!conv || !dur || reduceMotion || !all.length){ fin(); return; }
  // gleiche Verschiebung vorher/nachher abziehen: ändert iOS offsetTop (z. B. Tastatur geht zu und iOS nimmt seine Verschiebung zurück), läuft das
  // außerhalb von JavaScript gleichzeitig mit – nie per scrollTo vorwegnehmen (Ferdinand 09.12. 18:58: Schließen aus Emoji blieb stehen, sprang dann)
  var t1 = t0, b1 = all.map(function(x){ return x.getBoundingClientRect().bottom - t1; });
  // Verlauf wird kürzer (Tastatur geht auf) und steht am Ende: oben vorübergehend verlängern, damit er mitgleiten kann, ohne oben eine Lücke zu zeigen
  if(end){ var db = b0[b0.length-1] - b1[b1.length-1]; if(db > 1){ box.style.marginTop = (-db).toFixed(1)+"px"; box.scrollTop = box.scrollHeight; b1[b1.length-1] = box.getBoundingClientRect().bottom - t1; } }
  var mv = false; all.forEach(function(x, k){ var d = b0[k] - b1[k]; if(Math.abs(d) >= 1) mv = true; x.style.transform = "translate3d(0,"+d.toFixed(1)+"px,0)"; });
  if(!mv){ fin(); return; }
  void conv.offsetWidth;
  all.forEach(function(x){ x.style.transition = "transform "+dur+"ms "+(ease || "var(--kbease,cubic-bezier(.38,.7,.125,1))"); x.style.transform = "translate3d(0,0,0)"; });
  // iOS zeichnet den Schreib-Strich (Caret) selbst an der Endlage und folgt keinem transform → während des Gleitens unsichtbar (Ferdinand 09.12. 18:59)
  el.classList.add("kbmv");
  CHKB.anim = true;   // „in Bewegung“ (Abfrage alle 200 ms wartet, Tests warten darauf)
  CHKB.st = setTimeout(fin, dur + 40); }
function chVV(){ var el = $("chView"); if(!el) return; var vv = window.visualViewport, de = document.documentElement;
  var typ = chTyping() && !!vv;
  if(!typ){ if(!CHKB.on) return; CHKB.on = false; clearTimeout(CHKB.t);
    CHKB.pend = 0; clearTimeout(CHKB.ht);   // KBFREE bleibt bis zum Ende: iOS nimmt seine Verschiebung beim Schließen selbst zurück
    var unt = function(){ de.style.removeProperty("--chtop"); document.body.classList.remove("chkb"); el.style.setProperty("--cht", "0px"); };
    var off = function(){ if(CHKB.on) return; KBFREE = 0; if(window.scrollY > 0 || window.pageYOffset > 0) window.scrollTo(0, 0); CHKB.cur = 0; CHKB.hk = 0; CHKB.p = 0; el.classList.remove("kbt"); el.style.removeProperty("--chh"); el.style.removeProperty("--cht"); };
    // Tastatur geht zu: Eingabe gleitet mit ihr nach unten
    // Ziel = volle Höhe minus unterem Sicherheitsrand: dann steht die Eingabe am Ende genau dort, wo sie ohne Tastatur steht (kein Nachrücken)
    // Plus-Panel geht auf (08j-chat-plus.js): Nachrichtenfeld fährt mit der Tastatur nur bis aufs Panel, bleibt also „oben“ (kbt, --chh)
    if(CX.on && chPage && (chOpen || chNewOn) && el.classList.contains("kbt")) chSetH(el, cxCompH(), CHKBT, function(){ KBFREE = 0; if(window.scrollY > 0 || window.pageYOffset > 0) window.scrollTo(0, 0); CHKB.hk = 0; CHKB.p = 0; if(!CX.on) cxComp(false, 250); }, function(){ unt(); el.classList.add("kbt"); });
    else if(chPage && (chOpen || chNewOn) && el.classList.contains("kbt")) chSetH(el, el.clientHeight - chSafeB(), CHKBT, off, unt); else { cancelAnimationFrame(CHKB.raf); clearTimeout(CHKB.st); unt(); off(); }
    return; }
  var first = !CHKB.on;
  if(first){ CHKB.on = true; CHKB.h0 = el.clientHeight || innerHeight; CHKB.got = vv.height < CHKB.h0 - 120; clearTimeout(CHKB.t);
    // kommt keine Tastatur (Hardware-Tastatur), gilt nach einer Weile einfach die sichtbare Höhe
    CHKB.t = setTimeout(function(){ if(CHKB.on && !CHKB.got){ CHKB.got = true; chVV(); } }, CHKB.fb); }
  if(!CHKB.got && vv.height < CHKB.h0 - 120){ CHKB.got = true; }
  var h = CHKB.got ? vv.height : Math.min(vv.height, chKbGuess()), t = CHKB.got ? Math.max(0, vv.offsetTop) : 0;
  // Höhe des Chats = iOS-Verschiebung + sichtbare Höhe (die Eingabe sitzt dann sichtbar genau über der Tastatur), Kopf um die Verschiebung zurück (--cht)
  var grow = !first && CHKB.hg && CHKB.hk && h < CHKB.hk - 1, shrink = !first && CHKB.hk && h > CHKB.hk + 1, panned = Date.now() < KBFREE, z = h + (CHKB.p || 0), inst = false;
  var wait = function(){ CHKB.pend = CHKB.pend || 2; CHKB.pt0 = Date.now(); CHKB.pdl = Date.now() + 1100; };
  if(grow){ var pg = chPanGet(); CHKB.pend = 1; wait(); KBFREE = Date.now() + 864e5;   // iOS verschiebt selbst: nicht zurücksetzen, bis die Tastatur zugeht
    // erwartete Verschiebung = schon bestehende + ZUWACHS (gemerkt, sonst Schätzung nach IMG_3394: 46 von 60). Beim zweiten Wechsel steht die Seite
    // noch vom ersten verschoben da (Ferdinand 09.12. 18:06: erster Wechsel perfekt, Text → Emoji erneut zuckte) – iOS schiebt von dort weiter.
    // Schiebt iOS die Seite selbst (Home-Bildschirm-App: innerHeight schrumpft mit, sY = offsetTop, ?kbdiag IMG_3397), kann es nur so weit, wie die
    // Seite noch Platz hat – steht sie schon ganz unten (schnelles Hin- und Herwechseln, sY 376), schiebt iOS gar nicht (Ferdinand 09.12. 19:09)
    var se = document.scrollingElement || de, room = innerHeight < CHKB.h0 - 120 ? Math.max(0, se.scrollHeight - innerHeight - (window.scrollY || 0)) : 1e9;
    var inc = pg===null ? Math.round((CHKB.hk - h) * 0.77) : pg; CHKB.room = room;
    CHKB.pt = CHKB.tl || 0; CHKB.p = CHKB.pt + Math.min(inc, room);
    z = h + CHKB.p; if(KBDLOG) KBDLOG("emoji", " p"+CHKB.p+(pg===null ? "?" : "")+(room < 1e9 ? " r"+Math.round(room) : "")); }
  else if(shrink){ CHKB.p = t; z = h + t; if(panned){ CHKB.pend = 2; wait(); } }   // Tastatur wird niedriger: gleiten, bei Ruhe angleichen
  else if(CHKB.pend===1) z = CHKB.cur;   // iOS verschiebt gerade: Eingabe fährt von selbst mit, nur der Kopf folgt
  else if(!first && Math.abs(t - (CHKB.p || 0)) >= 1){ if(panned){ CHKB.pend = 2; wait(); z = CHKB.cur; } else { CHKB.p = t; z = h + t; inst = true; } }
  else if(first) CHKB.p = t, z = h + t;
  if(CHKB.pend) chKbWait(CHKB.pend===1 ? 300 : 160);
  if(grow || shrink || CHKB.pend) chHdLoop(1500);   // Kopf je Bild an der iOS-Verschiebung halten, solange iOS schiebt   // iOS-Verschiebung läuft ~150 ms Bild für Bild: erst nach deutlicher Ruhe angleichen
  CHKB.hk = h; CHKB.hg = CHKB.got; CHKB.tl = t;
  if(CHKB.got && vv.height < CHKB.h0 - 120) chKbSave(vv.height);
  var put = function(){ el.classList.add("kbt"); document.body.classList.add("chkb");
    el.style.setProperty("--cht", Math.round(t)+"px"); de.style.setProperty("--chtop", Math.round(t)+"px"); };
  if(Math.abs((CHKB.cur || 0) - z) < 1) put();
  else if(inst && CHKB.anim){ put(); CHKB.cur = z; el.style.setProperty("--chh", Math.round(z)+"px"); }   // nur Verschiebung (ohne Höhenwechsel): sofort, wie bisher
  else chSetH(el, z, inst ? 0 : CHKBT, null, put);
  if(el.scrollTop) el.scrollTop = 0; }
/* Tastatur ändert bei offener Eingabe ihre Höhe (Emoji-/Genmoji-Tastatur, Wortvorschläge): läuft ebenfalls über chSetH (nur transform). */
// iOS scrollt beim Fokus auch Behälter mit overflow:hidden, um das Feld zu zeigen – die Chat-Fläche selbst bleibt immer oben
// und links (25.12.2026: nach Tippen und Sprung zum Zitat stand der ganze Chat 12 px zu weit links)
document.addEventListener("scroll", function(e){ var el = e.target; if(el && el.id==="chView" && el.classList.contains("conv")){ if(el.scrollLeft) el.scrollLeft = 0;
  if(el.scrollTop){ CHKB.rs = (CHKB.rs || 0) + 1; CHKB.rsv = el.scrollTop; el.scrollTop = 0; } } }, true);   // rs/rsv: ?kbdiag
if(window.visualViewport){ ["resize", "scroll"].forEach(function(n){ window.visualViewport.addEventListener(n, function(){ if(CHKB.on) chVV(); }); }); }
/* Tastaturwechsel (z. B. auf Emoji/Genmoji, die höher sind): iOS meldet die neue sichtbare Höhe nicht immer per Ereignis.
   Solange im Chat getippt wird, prüft die App deshalb zusätzlich regelmäßig die sichtbare Höhe und führt die Eingabe nach. */
window.addEventListener("resize", function(){ if(CHKB.on) chVV(); });
CHKB.lv = "";
setInterval(function(){ if(!CHKB.on || CHKB.anim) return; var vv = window.visualViewport; if(!vv) return;
  var k = Math.round(vv.height)+"/"+Math.round(vv.offsetTop); if(k===CHKB.lv) return; CHKB.lv = k; chVV(); }, 200);
document.addEventListener("focusin", function(e){ if(chPage && (chOpen || chNewOn) && e.target && isTypeField(e.target) && $("chView").contains(e.target)) chVV(); });
document.addEventListener("focusout", function(){ if(CHKB.on) setTimeout(chVV, 0); });
/* Tipp in den Verlauf schließt die Tastatur wie bei WhatsApp (Ferdinand 19.12.2026, BEWEGUNG.md Block 5 Nr. 9); die Blase reagiert trotzdem (Foto, Link …) */
/* in der Einfangphase und mit sofortigem chVV: das Schließen setzt seine Endlage, BEVOR die Blase reagiert – sonst stellte es den */
/* Verlauf danach ans Ende und hob z. B. den Sprung zur zitierten Nachricht wieder auf (Test „Zitat springt zur Originalnachricht“) */
document.addEventListener("click", function(e){ var i = $("chIn"); if(!i || document.activeElement!==i || !e.target || !e.target.closest || !e.target.closest("#chMsgs")) return; try { i.blur(); } catch(x){} chVV(); }, true);
// Senden-Knopf nimmt dem Feld den Fokus nicht – die Tastatur bleibt offen wie in Nachrichten-Apps
document.addEventListener("mousedown", function(e){ if(e.target && e.target.closest && e.target.closest("#chView .ch-send, #chView .ch-dn, #chView .ch-vrec, #chView .ch-vp, #chView .ch-vw, #chView .ch-rex, #chView .ch-rq, #chNewRes [data-act=chnew]") && chTyping()) e.preventDefault(); }, true);
document.addEventListener("change", function(e){ if(e.target && (e.target.id==="syCi" || e.target.id==="syCo") && STAY){ stayKeep(); STAY.err = ""; renderStayPop(); return; }
  if(e.target && e.target.id==="chPhIn"){ var fs = [].slice.call(e.target.files || []); e.target.value = ""; if(fs.length) chAlPick(fs); } });
document.addEventListener("input", function(e){ if(!e.target) return; if(e.target.classList && e.target.classList.contains("ch-sin")){ chLsSet(e.target.value); return; } if(e.target.id==="chIn"){ chGrow(); chTypPing(); chSugScan(); chDrSave(); } if(e.target.id==="chNewIn"){ chNewQ = e.target.value; renderChNew(); } if(e.target.id==="chPickIn"){ chPickQ = e.target.value; $("chPickRes").innerHTML = chPickHTML(); } });
document.addEventListener("keydown", function(e){
  // Empfängerfeld: Eingabetaste übernimmt den (einzigen) Vorschlag und springt zur Nachricht
  if(e.target && e.target.id==="chNewIn" && e.key==="Enter" && !e.isComposing){ e.preventDefault(); var rows = document.querySelectorAll("#chNewRes [data-act=chnew]"), m = $("chIn");
    if(chOpen){ if(m) try { m.focus({preventScroll:true}); } catch(x){} } else if(rows.length===1) chNewPick(rows[0].getAttribute("data-uid")); return; }
  if(e.target && e.target.id==="chIn" && e.key==="Enter" && !e.shiftKey && !e.isComposing && !("ontouchstart" in window)){ e.preventDefault(); chSend(); } });
/* Rückweg: Chat aus einem Profil geöffnet (pfoChat) → Zurück führt wieder auf das Profil, nicht in die Übersicht.
   CHBK = {to:Chat, uid, prev:Chat darunter, info:Chat-Info war offen, pfo:Profil-Zustand, html/cls/sc:Bild des Profils} */
var CHBK = null;
function chBkOn(){ return !!(CHBK && chOpen && CHBK.to===chOpen && !chNewOn); }
// Was beim Wischen/Hereinschieben unter dem Chat liegt: das Profil, aus dem man kam, sonst die Übersicht
/* Abdunkeln der Seite unter dem Chat als eigene Schicht statt filter: ein filter am Behälter schaltet die Glas-Unschärfe
   (backdrop-filter) von Kopf „Chats“ + Suche ab – dann schienen beim Öffnen/Zurückwischen die Chats durch den Kopf (Ferdinand 07.12.2026) */
function chUDim(u){ var d = document.createElement("div"); d.className = "ch-udim"; u.appendChild(d); return u; }
function chUnder(){ return chUDim(chUnder0()); }
function chUnder0(){ var u = document.createElement("div"); u.setAttribute("aria-hidden", "true");
  if(chBkOn() && CHBK.pg){ u.className = "ch-under ch-unpf"+(CHBK.html ? "" : " ch-unmap"); if(CHBK.html){ var pp = document.createElement("div"); pp.className = CHBK.cls; pp.innerHTML = CHBK.html;
      pp.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); u.appendChild(pp); u.__pg = pp; }
    chTopCopy(u); return u; }
  if(chBkOn()){ u.className = "ch-under ch-unpf"; var pg = document.createElement("div"); pg.className = CHBK.cls.replace(/\b(chi-gh|under|over|out)\b/g, "")+" on"; pg.innerHTML = CHBK.html;
    pg.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); u.appendChild(pg); u.__pg = pg; return u; }
  u.className = "ch-under"; u.innerHTML = chListHTML(); var usi = u.querySelector(".ch-sin"); if(usi){ usi.value = chLsQ; usi.tabIndex = -1; } return u; }
function chUnderPut(el, u){ el.insertBefore(u, el.firstChild); if(CHBK && CHBK.pg && chBkOn()){ if(u.__pg) u.__pg.scrollTop = CHBK.sc || 0; return; } if(u.__pg){ u.__pg.scrollTop = CHBK.sc || 0; return; } u.scrollTop = CHRET.sc || 0; chTopCopy(u); }
// sofort (ohne Bewegung) öffnen: Übergang kurz aus
function chNoTr(el){ if(!el) return; el.style.transition = "none"; void el.offsetWidth; requestAnimationFrame(function(){ requestAnimationFrame(function(){ el.style.transition = ""; }); }); }
function chBackToPfo(b, fromPop, noAnim){ var el = $("chView"), old = !fromPop && !noAnim && !reduceMotion && el.querySelector(".ch-conv"), r0 = old && el.getBoundingClientRect();
  if(document.activeElement && el.contains(document.activeElement)) document.activeElement.blur();
  if(old){ old.parentNode.removeChild(old); old.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); }
  if(b.prev && CH.byId[b.prev]){ chOpenConv(b.prev); if(b.info){ chiOpen(); chNoTr($("chInfo")); } }
  else { chCloseConv(); closeChPage(); }
  pfoOpen(b.uid); var pv = $("pfoView"); chNoTr(pv); if(b.pfo && PFO && PFO.uid===b.uid){ PFO.tab = b.pfo.tab; PFO.trip = b.pfo.trip; PFO.cat = b.pfo.cat;
    if(!b.pfo.busy && PFO.busy){ PFO.items = b.pfo.items; PFO.src = b.pfo.src; PFO.prof = b.pfo.prof; PFO.subs = b.pfo.subs; PFO.busy = false; } pfoRender(); }
  if(pv) pv.scrollTop = b.sc || 0;
  if(old){ var gh = document.createElement("div"); gh.className = "ch-ghost ch-ghtop"; gh.setAttribute("aria-hidden", "true"); gh.style.cssText = "left:"+r0.left+"px;top:"+r0.top+"px;width:"+r0.width+"px;height:"+r0.height+"px";
    gh.appendChild(old); document.body.appendChild(gh); void gh.offsetWidth; gh.classList.add("out"); setTimeout(function(){ gh.remove(); }, 540); } }
// zurück auf die Seite (oder Karte), von der aus der Chat geöffnet wurde; der Chat schiebt sich darüber nach rechts weg
function chBackToPg(b, fromPop, noAnim){ var el = $("chView"), old = !fromPop && !noAnim && !reduceMotion && el.querySelector(".ch-conv"), r0 = old && el.getBoundingClientRect();
  if(document.activeElement && el.contains(document.activeElement)) document.activeElement.blur();
  if(old){ old.parentNode.removeChild(old); old.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); }
  chCloseConv(); closeChPage(); pgBack(b);
  if(old){ var gh = document.createElement("div"); gh.className = "ch-ghost ch-ghtop"; gh.setAttribute("aria-hidden", "true"); gh.style.cssText = "left:"+r0.left+"px;top:"+r0.top+"px;width:"+r0.width+"px;height:"+r0.height+"px";
    gh.appendChild(old); document.body.appendChild(gh); void gh.offsetWidth; gh.classList.add("out"); setTimeout(function(){ gh.remove(); }, 540); } }
/* Obere Leiste als Kopie in die Übersicht unter dem Chat (Hereinschieben/Wischen): Sie liegt schon fest an ihrem Platz,
   statt erst nach dem Wischen aufzutauchen (Ferdinand 07.12.2026). Im Vollbild-Chat ist die echte Leiste ausgeblendet. */
function chTopCopy(u){ var t = document.querySelector("body > .top, .top"); if(!u || !t || chWide()) return;
  // ids bleiben (Gestaltung hängt daran); die Kopie steht im DOM hinter dem Original, getElementById findet weiter das Original
  var c = t.cloneNode(true); c.classList.add("ch-utop"); c.setAttribute("aria-hidden", "true"); c.inert = true;
  // Leiste unten (Telefon hoch): Kopie an derselben Stelle wie das Original
  c.style.top = ((u.scrollTop || 0) + (nbOn() ? Math.round(t.getBoundingClientRect().top - u.getBoundingClientRect().top) : 0))+"px"; c.style.bottom = "auto"; u.appendChild(c); }
/* Zurück zur Chat-Übersicht: dieselbe Scrollposition wie vorher, der Chat, aus dem man kommt, ist sichtbar und kurz markiert */
var CHRET = {sc:0}, chPopIgn = false, chPopping = false, chSwOn = false;
function chBackToList(fromPop, noAnim){ var el = $("chView"), nw = chNewOn, cid = nw ? null : chOpen; if(!el || !chPage || (!cid && !nw)) return;
  if(chBkOn()){ var bk = CHBK; CHBK = null; if(bk.pg) chBackToPg(bk, fromPop, noAnim); else chBackToPfo(bk, fromPop, noAnim); return; }
  chPopping = !!fromPop; if(document.activeElement && el.contains(document.activeElement)) document.activeElement.blur();
  // Zurück-Knopf: der Chat schiebt sich nach rechts weg, darunter steht schon die Übersicht (Wischen/Safari-Zurück animieren selbst); keine Markierung
  var old = !fromPop && !noAnim && !reduceMotion && el.querySelector(".ch-conv"), r0 = old && el.getBoundingClientRect();
  if(old){ old.parentNode.removeChild(old); old.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); }
  chCloseConv(); chPopping = false; renderCh();
  el.scrollTop = CHRET.sc || 0;
  if(old){ var gh = document.createElement("div"); gh.className = "ch-ghost"; gh.setAttribute("aria-hidden", "true"); gh.style.cssText = "left:"+r0.left+"px;top:"+r0.top+"px;width:"+r0.width+"px;height:"+r0.height+"px";
    gh.appendChild(old); document.body.appendChild(gh); void gh.offsetWidth; gh.classList.add("out"); setTimeout(function(){ gh.remove(); }, 540); }
  if(!cid) return;
  var row = el.querySelector("[data-act=chopen][data-v=\""+(window.CSS && CSS.escape ? CSS.escape(cid) : cid)+"\"]"); if(!row) return;
  var r = row.getBoundingClientRect(), top = parseFloat(getComputedStyle(el).paddingTop) || 0, bot = el.clientHeight - 12;
  if(r.top < top) el.scrollTop += r.top - top - 8; else if(r.bottom > bot) el.scrollTop += r.bottom - bot; }
window.addEventListener("popstate", function(e){ if(chPopIgn){ chPopIgn = false; return; } if(chPage && (chOpen || chNewOn) && !(e.state && e.state.rpch)) chBackToList(true); });
/* Im Chat von links nach rechts wischen = zurück. Der Chat folgt dem Finger, darunter liegt schon die Übersicht.
   Auch am äußersten linken Rand wischt die App selbst (Safaris Rand-Geste wird dort abgefangen, damit die Übersicht dahinter fest steht).
   Eine Nachricht nach rechts ziehen = Antworten (seit 19.12.2026 auch eigene, wie in der iPhone-App; Ferdinand per Karte): sie folgt dem Finger
   (ab der Schwelle gebremst), das Antwort-Symbol erscheint, beim Loslassen federt sie zurück. Zurück bleibt am Rand und neben den Blasen.
   Nach links wischen (BEWEGUNG.md Block 9 Nr. 18): eigene Nachricht = die Nachrichteninfo fährt als Seite von rechts mit dem Finger herein
   (rdInfoOpen), über die Wisch-Schwelle bleibt sie, sonst fährt sie zurück – in Gruppen (19.12.2026) und seit 25.12.2026 auch im Zweier-Chat
   (Ferdinand; ersetzt die Spalte mit Haken und Uhrzeit). Fremde Nachricht nach links: nichts. */
(function(){ var x0 = 0, y0 = 0, t0 = 0, dx = 0, mode = 0, conv = null, under = null, rm = null, rmine = false, ric = null, rhit = false, RTH = 56, lpT = 0, lpOn = false, lzM = null, riEl = null, rid = 0;
  // Nachrichteninfo mit dem Finger hereinziehen: Seite ohne Übergang an die Fingerstelle setzen, beim Loslassen übernimmt der normale Übergang
  function riEnd(cancel){ var el = riEl, w = innerWidth, v = rid / Math.max(1, Date.now() - t0), go = cancel ? rid > w * WISCH.half : wischGo(rid, w, v); riEl = null; mode = 0; chSwOn = false; if(!el) return;
    el.style.transition = ""; void el.offsetWidth;
    if(go){ el.style.transform = ""; el.classList.add("on"); }
    else { el.style.transform = ""; el.classList.remove("on"); chiClose(); } }
  // gedrückt halten (ohne Bewegung): Reaktionen + Menü
  function lpStop(){ clearTimeout(lpT); lpT = 0; }
  var standalone = function(){ return (window.matchMedia && matchMedia("(display-mode: standalone)").matches) || navigator.standalone; };
  function rEnd(){ var m = rm, i = ric, go = rhit; rm = ric = null; rhit = false; mode = 0; if(!m) return;
    m.style.transition = "transform .34s cubic-bezier(.3,1.35,.5,1)"; m.style.transform = "";
    if(i){ i.style.transition = "opacity .18s, transform .18s"; i.style.opacity = "0"; i.style.transform = "scale(.5)"; }
    setTimeout(function(){ m.style.transition = ""; m.classList.remove("rsw"); if(i) i.remove(); chSwOn = false; }, 350);
    if(go) chReSet(m.getAttribute("data-mid")); }
  function reset(){ chSwOn = false; mode = 0; if(conv){ conv.style.translate = ""; conv.style.transition = ""; conv.classList.remove("sw"); } if(under) under.remove(); conv = under = null; }
  document.addEventListener("touchstart", function(e){ chActRel = 0; mode = 0; var el = $("chView"), t = e.touches[0];
    if(e.touches.length!==1 || !chPage || !(chOpen || chNewOn) || !el || !el.classList.contains("conv") || !el.contains(e.target) || CHSEL) { mode = -1; return; }
    if(e.target.closest && e.target.closest(".ch-comp,.ch-pick,.ch-draft,textarea,input")){ mode = -1; return; }
    // iOS-Rand (IMG_3391, BEWEGUNG.md Block 3 Nr. 10): Öffnen des Chats legt einen Verlaufseintrag an – am linken Rand startete dann zusätzlich
    // die Zurück-Geste von iOS (Safari und Home-Bildschirm-App) und schob ihr Bild der Übersicht mit: zwei Gesten gleichzeitig, Übersicht doppelt.
    // Am Rand darum selbst wischen (außer auf Knöpfen, sonst ginge das Antippen verloren).
    if(t.clientX < 24 && e.cancelable && !e.target.closest("button,a,[data-act],[role=button]")) e.preventDefault();
    rm = null; var mm = chOpen && !chGone(chPartner(chOpen)) && e.target.closest && e.target.closest("#chMsgs .ch-msg[data-mid]");
    if(mm){ rmine = mm.classList.contains("me"); if(t.clientX >= 28) rm = mm; }
    lzM = e.target.closest && e.target.closest("#chMsgs") ? (mm || true) : null;
    lpStop(); lpOn = false; var lm = chOpen && e.target.closest && e.target.closest("#chMsgs .ch-msg[data-mid]");
    tgOn(mm || lm ? e.target : null);
    if(lm) lpT = setTimeout(function(){ lpT = 0; if(!lm.isConnected) lm = document.querySelector("#chMsgs .ch-msg[data-mid=\""+lm.getAttribute("data-mid")+"\"]") || lm; if(mode!==0 || !lm.isConnected) return; mode = -1; rm = null; lpOn = true; chActOpen(lm); }, 430);
    // Safari-Rand: Safaris eigenes Zurück-Wischen verschiebt auch die Übersicht dahinter (Ferdinand 07.12.2026: sie soll fest stehen).
    // Darum dort Safaris Geste abfangen und selbst wischen – außer auf Knöpfen/Links, deren Antippen sonst verloren ginge.
    if(!rm && !standalone() && t.clientX < 24 && e.cancelable && !(e.target.closest && e.target.closest("button,a,[data-act],[role=button]"))) e.preventDefault();
    x0 = t.clientX; y0 = t.clientY; t0 = Date.now(); dx = 0; }, {passive:false, capture:true});
  // Wird die berührte Nachricht neu gezeichnet, gehen weitere Touch-Ereignisse nur noch an das alte (losgelöste) Element –
  // daher hängen die Handler zusätzlich direkt am berührten Element (doppelte Ereignisse werden übersprungen)
  var tgEl = null;
  function tgOff(){ if(tgEl){ tgEl.removeEventListener("touchmove", onMove, {passive:false}); tgEl.removeEventListener("touchend", onEnd); tgEl.removeEventListener("touchcancel", onCancel); tgEl = null; } }
  function tgOn(el){ tgOff(); if(!el || !el.addEventListener) return; tgEl = el; el.addEventListener("touchmove", onMove, {passive:false}); el.addEventListener("touchend", onEnd); el.addEventListener("touchcancel", onCancel); }
  function onMove(e){ if(e.__chg) return; e.__chg = 1; if(lpT){ var t1 = e.touches[0]; if(Math.abs(t1.clientX - x0) > 8 || Math.abs(t1.clientY - y0) > 8) lpStop(); } if(mode < 0) return; var t = e.touches[0], ddx = t.clientX - x0, ddy = t.clientY - y0;
    if(!mode){ if(Math.abs(ddy) > 10 && Math.abs(ddy) > Math.abs(ddx)){ mode = -1; rm = null; return; }
      // nach links: eigene Nachricht = Nachrichteninfo (Gruppe und Zweier-Chat), fremde Nachricht: nichts
      if(lzM && ddx < -10 && Math.abs(ddx) > Math.abs(ddy) * 1.5 && chOpen && !chNewOn){
        if(lzM!==true && lzM.classList.contains("me")){ rm = null; rdInfoOpen(lzM.getAttribute("data-mid")); var ie = $("chInfo");
          if(ie && CHI && CHI.v==="rdinfo"){ mode = 4; chSwOn = true; x0 = t.clientX; t0 = Date.now(); rid = 0; riEl = ie; ie.classList.remove("on"); ie.style.transition = "none"; ie.style.transform = "translateX(100%)"; }
          else { mode = -1; return; } }
        else { mode = -1; rm = null; return; } }
      else if(rm && ddx > 10 && Math.abs(ddx) > Math.abs(ddy) * 1.5){ mode = 2; chSwOn = true; x0 = t.clientX; rhit = false;
        ric = document.createElement("span"); ric.className = "ch-reic"; ric.innerHTML = ic("reply"); rm.appendChild(ric); rm.classList.add("rsw"); }
    }
    if(mode===4){ if(e.cancelable) e.preventDefault(); rid = Math.max(0, x0 - t.clientX); if(riEl) riEl.style.transform = "translateX("+Math.max(0, innerWidth - rid).toFixed(1)+"px)"; return; }
    if(mode===2){ if(e.cancelable) e.preventDefault();
      // Verlauf neu gezeichnet (neue Nachricht, Lesebestätigung): Geste auf dem neuen Element fortsetzen
      if(!rm.isConnected){ var nm = document.querySelector("#chMsgs .ch-msg[data-mid=\""+rm.getAttribute("data-mid")+"\"]"); if(!nm){ mode = -1; rm = ric = null; chSwOn = false; return; }
        rm = nm; rm.classList.add("rsw"); ric = document.createElement("span"); ric.className = "ch-reic"+(rhit ? " on" : ""); ric.innerHTML = ic("reply"); rm.appendChild(ric); }
      var d = Math.max(0, t.clientX - x0), v = d < RTH ? d : RTH + (d - RTH) * 0.3, p = Math.min(1, d / RTH);
      rm.style.transform = "translate3d("+v.toFixed(1)+"px,0,0)";
      if(ric){ ric.style.opacity = p.toFixed(2); ric.style.transform = "scale("+(0.5 + 0.5 * p).toFixed(3)+")"; }
      if(d >= RTH && !rhit){ rhit = true; if(ric) ric.classList.add("on"); try { if(navigator.vibrate) navigator.vibrate(8); } catch(x){} }
      else if(d < RTH && rhit){ rhit = false; if(ric) ric.classList.remove("on"); }
      return; }
    if(!mode){
      if(ddx > 12 && ddx > Math.abs(ddy) * 1.5){ var el = $("chView"); mode = 1; chSwOn = true; x0 = t.clientX; conv = el.querySelector(".ch-conv");
        under = chUnder(); chUnderPut(el, under);
        if(conv) conv.classList.add("sw"); } else return; }
    if(e.cancelable) e.preventDefault();
    dx = Math.max(0, t.clientX - x0); if(conv) conv.style.translate = dx+"px 0";
    if(under) under.style.setProperty("--d", Math.max(0, 1 - dx / innerWidth).toFixed(3)); }
  document.addEventListener("touchmove", onMove, {passive:false, capture:true});
  function end(cancel){ if(mode===4){ riEnd(cancel); return; } if(mode===2){ if(cancel) rhit = false; rEnd(); return; } rm = null; if(mode!==1){ mode = 0; return; } mode = 0; var w = innerWidth, v = dx / Math.max(1, Date.now() - t0), go = cancel ? dx > w * WISCH.half : wischGo(dx, w, v);   // REGEL Wisch-Schwelle (BEWEGUNG.md Block 3 Nr. 3): halber Weg oder Schwung; touchcancel von iOS nach Weg (wie Seitenwischen, Punkt 2)
    var c = conv, u = under; if(!c){ reset(); return; }
    c.style.transition = "translate .22s cubic-bezier(.2,.8,.2,1)"; c.style.translate = (go ? w : 0)+"px 0"; if(u) u.style.setProperty("--d", go ? "0" : "1");
    setTimeout(function(){ if(go){ chSwOn = false; conv = under = null; chBackToList(false, true); } else reset(); }, 230); }
  function onEnd(e){ if(e.__chg) return; e.__chg = 1; tgOff(); lpStop(); if(lpOn){ lpOn = false; chActRel = Date.now(); if(e.cancelable) e.preventDefault(); } end(false); }
  function onCancel(e){ if(e.__chg) return; e.__chg = 1; tgOff(); lpStop(); lpOn = false; end(true); }
  document.addEventListener("touchend", onEnd, {capture:true, passive:false}); document.addEventListener("touchcancel", onCancel, {capture:true});
  document.addEventListener("contextmenu", function(e){ var m = chPage && chOpen && e.target.closest && e.target.closest("#chMsgs .ch-msg[data-mid]"); if(!m) return; e.preventDefault(); if(!chActM && !chActKbT && !CHSEL) chActOpen(m); }, true);
})();
/* Ort aus dem Ort-Fenster im Chat teilen: erst Freund wählen */
function chShareMenu(pid, btn){
  if(!acct.user){ toast("Melde dich an, um Orte zu teilen", false); return; }
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover(pid, btn, frPickHead("Im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"chshareto\" data-uid=\""+esc(f.uid)+"\" data-pid=\""+esc(pid)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(chName(f.uid))+"</span></button>"; }).join(""), "chshare");
}
function chShareTo(u, pid){
  closeJpMore(); var cid = chWith(u); if(!cid) return;
  chPlaceFrom(S.cur, pid).then(function(pl){ openChPage(cid, function(){ chDraft = pl; renderChDraft(); setTimeout(function(){ var i = $("chIn"); if(i) i.focus(); }, 80); }); });
}
function chAddPlace(key, dk){
  var pl = CHPL[key]; if(!pl || isRO()) return; closeJpMore();
  if(chMatch(pl)){ toast("„"+pl.n+"“ ist schon in deiner Reise", false); return; }
  var m = chMsgs.filter(function(x){ return x.id===String(key).split("~")[0]; })[0], by = m && m.from, nm = by ? chName(by) : "Freund";
  var t = T(), id = uid("w");
  t.places[id] = {id:id, n:pl.n, c:CATNAME[pl.c] ? pl.c : "sight", la:pl.la, lo:pl.lo, addr:pl.addr||"", note:"Geteilt von @"+nm+" im Chat", list:(t.lists && t.lists[0] || {}).id || null, rec:{by:by||"", name:nm}};
  save();
  if(dk && dayByKey(dk)) plan(id, dk); else toast("„"+pl.n+"“ ist jetzt gemerkt", true);
  dirty(); renderSheet(); scheduleOverlay(); renderChMsgs(false);
}
// Ort aus einer Chat-Karte auf der Karte zeigen: eigener Ort (auch in anderer Reise) oder als fremder Punkt
function chShowPl(chpl){ if(!chpl) return; var chm = chMatch(chpl); closeChPage();
      if(chm){ if(chm.tid!==S.cur){ grpSel = ""; S.cur = chm.tid; save(); tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); }
        if(P(chm.pid)){ var chdk = dayOf(chm.pid); if(chdk) cur = chdk; tab = chdk ? "day" : "wish"; renderAll(); select(chm.pid); revealPoint(P(chm.pid), 16, true); } }
      else { poiSel = {n:chpl.n, cls:"", sub:"", c:chpl.c || "sight", la:chpl.la, lo:chpl.lo, addr:chpl.addr || ""}; sel = null; select("poi"); renderCard(); revealPoint({la:chpl.la, lo:chpl.lo}, 16, true); } }
// Kurztext für die Chat-Liste (last.place)
// Symbol zur letzten Nachricht ohne Text (Übersicht, Hinweis): vorher stand bei Kontakt, PDF, Reise und Sprachnachricht die Ortsnadel (25.12.2026)
function chLastIc(L){ var p = L.place || ""; return L.ph ? ic("camera", "ii") : /^PDF · /.test(p) ? cxIc("doc").replace("<svg", "<svg class=\"ii\"") : ic(/^Sprachnachricht/.test(p) ? "voice" : /^Kontakt · /.test(p) ? "user" : /^Reise · /.test(p) ? "trip" : /^(Tag|Gruppe) .*· /.test(p) ? "cal" : "pin", "ii"); }
function chLastPl(pl){ return pl && pl.role && pl.id ? "Reise · "+pl.n : pl && pl.u && !pl.id ? "Kontakt · "+pl.n : pl && pl.sz && pl.id ? "PDF · "+pl.n : chIsPhoto(pl) ? "Foto · "+pl.n : chIsDay(pl) ? (pl.gn ? "Gruppe · "+pl.gn : "Tag "+pl.dn+" · "+pl.dt) : pl.n; }
/* ---------- Tag im Chat teilen: Tagesplan als Karte (day = {dn, dt, trip, km, st:[Stopps]}); Empfänger übernimmt ihn auf einen eigenen Tag ---------- */
function chIsDay(o){ return !!(o && o.st && o.st.length); }
// gleicher Ort in der aktuellen Reise (wie chMatch, aber nur hier)
function chMatchCur(pl){ var t = T(), out = ""; Object.keys(t.places||{}).some(function(pid){ var p = t.places[pid]; if(p && !p.of && p.k!=="hotel" && hasLoc(p) && dist(p, pl) < 120 && (p.n||"").toLowerCase().slice(0, 6)===(pl.n||"").toLowerCase().slice(0, 6)){ out = pid; return true; } return false; }); return out; }
function chDayFrom(dk){
  var D = dayByKey(dk), t = T(); if(!D) return null;
  var st = ord(dk).filter(function(id){ var p = P(id); return p && !isHStop(id) && hasLoc(p) && !(t.privP||{})[id]; }).slice(0, 25).map(function(id){ var p = P(id), o = {n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||""}, g = dgFor(dk, id); if(g) o.g = grpName(g); return o; });
  st.forEach(function(s, i){ if(s.g && (st[i-1]||{}).g!==s.g && (st[i+1]||{}).g!==s.g) delete s.g; }); // Gruppe nur ab zwei Spots hintereinander
  if(!st.length) return null; var km = 0; for(var i = 0; i < st.length-1; i++) km += dist(st[i], st[i+1]);
  return {dn:D.n, dt:D.title, trip:t.name||"", km:Math.round(km), st:st};
}
function chDayCard(d, key, draft){
  var n = d.st.length, show = draft ? d.st.slice(0, 3) : d.st;
  return "<div class=\"ch-pl ch-dy\"><div class=\"ch-plb\"><div class=\"ch-pln\"><span class=\"ch-dyb\" style=\"background:var(--c"+(((+d.dn||1)-1)%7+1)+")\">"+esc(d.dn)+"</span><b>"+esc(d.dt)+"</b></div>"+
    "<small>"+esc([d.trip, n+(n===1 ? " Stopp" : " Stopps"), d.km ? fmtDist(d.km) : ""].filter(Boolean).join(" · "))+"</small>"+
    "<ol class=\"ch-dyl\">"+show.map(function(s, i){ return (s.g && (i===0 || d.st[i-1].g!==s.g) ? "<li class=\"ch-dyg\">"+GRPICO+"<b>"+esc(s.g)+"</b><small>"+(function(){ var c = 0; for(var j = i; j < d.st.length && d.st[j].g===s.g; j++) c++; return c+" Spots"; })()+"</small></li>" : "")+"<li><button type=\"button\" class=\"ch-dys\""+(draft ? " tabindex=\"-1\"" : " data-act=\"chdystop\" data-k=\""+key+"\" data-i=\""+i+"\"")+"><i>"+(i+1)+"</i><span class=\"cic\" style=\"--cc:"+catCol(s.c)+"\">"+icon(s.c)+"</span><span class=\"ch-dyn\">"+esc(s.n)+"</span></button></li>"; }).join("")+(draft && n > 3 ? "<li class=\"ch-dym\">+ "+(n-3)+" weitere</li>" : "")+"</ol>"+
    (draft || isRO() || !days().length ? "" : "<div class=\"ch-pla\"><button type=\"button\" class=\"btn s\" data-act=\"chdytake\" data-k=\""+key+"\">"+ic("cal", "ii")+" Tag übernehmen</button></div>")+
    "</div></div>";
}
function dayMoreItems(dk, nStops){
  var a = [];
  if(!isRO() && nStops) a.push(["legslist", "walk", legsList ? "Wege ausblenden" : "Wege zwischen den Orten zeigen"]); // früher Schalter „Wege“ im Kopf der Route
  var DM = dayByKey(dk); if(!isRO() && arrDay(DM) && !hFree(dk)) a.push(["hsin", "hotel", hsIn(dk) ? "Nicht im Hotel starten" : "Im Hotel starten"]); // Anreisetag: Start im Hotel nur auf Wunsch
  if(!isRO()) a.push(["slotnew", "add", "Platzhalter hinzufügen"]); // z. B. Mittagessen – Orte als Alternativen sammeln
  // Events entfernt (Ferdinand 08.12.): kein Menüpunkt „Events in der Nähe“ mehr
  if(acct.user && nStops && !isViewerOf(S.cur)) a.push(["dayshare", "send", "Tag im Chat schicken"]);
  if(k2()){ // Aufbau 2E, Kopf C: Karte und Rückblick sind keine eigenen Knöpfe mehr
    var rc = dayByKey(dk) ? rcStops(dk) : {all:[]};
    if(!isRO() && tab!=="wish" && dViewOf()!=="j" && nStops) a.unshift(["rtoggle", "eye", routeAnyVisible() ? "Route auf der Karte ausblenden" : "Route auf der Karte zeigen"]);
    if(rc.all.length && !rcFut(dk)) a.unshift(["recap", "play", "Rückblick des Tages"]);
  }
  return a;
}
function openDayMore(dk, btn){
  var D = dayByKey(dk), n = D ? ord(dk).filter(function(x){ return !isHStop(x); }).length : 0;
  jpPopover("day", btn, dayMoreItems(dk, n).map(function(x){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+x[0]+"\" data-day=\""+dk+"\"><span class=\"ai\">"+ic(x[1])+"</span><span>"+x[2]+"</span></button>"; }).join(""), "daymore");
}
function chDayMenu(dk, btn){
  if(!acct.user){ toast("Melde dich an, um Tage zu teilen", false); return; }
  if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  if(!chDayFrom(dk)){ toast("An diesem Tag gibt es noch keine Stopps zum Teilen", false); return; }
  var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover("day", btn, frPickHead("Tag im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"chdayto\" data-uid=\""+esc(f.uid)+"\" data-day=\""+esc(dk)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(chName(f.uid))+"</span></button>"; }).join(""), "chdayshare");
}
function chDayTo(u, dk){ closeJpMore(); var cid = chWith(u), o = chDayFrom(dk); if(!cid || !o) return;
  openChPage(cid, function(){ chDraft = o; renderChDraft(); setTimeout(function(){ var i = $("chIn"); if(i) i.focus(); }, 80); }); }
// Tag übernehmen: Stopps in Reihenfolge an den gewählten Tag hängen; schon vorhandene Orte werden eingeplant, schon eingeplante übersprungen
function chDayTake(key, dk){
  var d = CHDY[key]; if(!chIsDay(d) || isRO() || !dayByKey(dk)) return; closeJpMore();
  var t = T(), m = chMsgById(key), by = m && m.from, nm = by ? chName(by) : "Freund", n = 0, skip = 0;
  undoSnap = snapshot();
  d.st.forEach(function(s){ var id = chMatchCur(s);
    if(id){ if(dayOf(id)){ skip++; return; } }
    else { id = uid("w"); t.places[id] = {id:id, n:s.n, c:CATNAME[s.c] ? s.c : "sight", la:s.la, lo:s.lo, addr:s.addr||"", note:"Aus dem Tag von @"+nm+" im Chat", list:(t.lists && t.lists[0] || {}).id || null, rec:{by:by||"", name:nm}}; }
    ord(dk).splice(insertIdx(dk, P(id)), 0, id); n++; });
  save(); dirty(); renderSheet(); scheduleOverlay(); renderChMsgs(false);
  toast(n ? n+(n===1 ? " Stopp" : " Stopps")+" am "+dayByKey(dk).lbl+" eingeplant"+(skip ? " ("+skip+" schon eingeplant)" : "") : "Alle Stopps sind schon eingeplant", !!n);
}
