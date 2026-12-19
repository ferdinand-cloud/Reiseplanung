/* ---------- Lesebestätigungen wie WhatsApp (Ferdinand 07.12.2026) ----------
   Haken an eigenen Nachrichten: ✓ gesendet · ✓✓ grau zugestellt · ✓✓ blau gelesen. Gruppen: blau erst, wenn alle gelesen haben;
   wer was gelesen hat, steht in der Nachrichteninfo (gedrückt halten › Info).
   Datenmodell:
   - chread/{uid} = {m:{chatId: Zeitpunkt}}: eigene gelesene Stelle je Chat (Ungelesen-Punkt), nur ich lese es.
   - chats/{cid}/rd/{uid} = {r: Zeitpunkt}: gelesene Stelle für die anderen. Lesen dürfen andere Mitglieder sie laut Firestore-Regeln
     NUR, wenn beide (Besitzer und Lesende/r) Lesebestätigungen an haben – die Gegenseitigkeit hält also der Server.
   - chats/{cid}.dl.{uid} = Zeitpunkt der letzten angekommenen Nachricht („zugestellt“), offen für alle Mitglieder.
   - profiles/{uid}.pv.rd = false: Lesebestätigungen aus (Standard an).
   Früher stand die gelesene Stelle offen im Chat-Dokument (read.{uid}); sie wird beim ersten Laden nach chread übernommen und dort gelöscht,
   die Regeln erlauben in read nur noch Löschen. */
var RDME = {}, RDME_GOT = false, RDME_OK = false, rdmeUn = null, RDO = {cid:null, r:{}, un:[], ms:""}, DLW = {};
function rdOn(){ return !(PROF && PROF.pv && PROF.pv.rd===false); }
function rdSet(on){
  if(!fbDb || !acct.user || !PROF) return; var pv = Object.assign({}, PROF.pv || {}); pv.rd = !!on;
  var old = PROF.pv; PROF = Object.assign({}, PROF, {pv:pv}); refreshSettings(); rdOthersWatch(chOpen, true); if(chPage && chOpen && $("chMsgs")) renderChMsgs(false);
  fbDb.collection("profiles").doc(acct.user.uid).set({pv:pv}, {merge:true}).catch(function(){ PROF = Object.assign({}, PROF, {pv:old}); refreshSettings(); rdOthersWatch(chOpen, true); toast("Ändern fehlgeschlagen", false); });
}
// eigene gelesene Stelle: chread (neu) oder alter Eintrag im Chat-Dokument
/* Diagnose Zahl am Chat-Reiter (Punkt 6, Ferdinand 09.12.2026: „die 1 verschwindet, wenn die Mitteilung erscheint“, nur iPhone):
   merkt sich die letzten 40 Änderungen (Zahl, gelesen markiert, eigene Lesestelle vom Server) mit Aufrufer; „/zaehler“ im Chat senden zeigt sie. */
var BDGLOG = (function(){ try { return JSON.parse(localStorage.getItem("rp-bdglog") || "[]"); } catch(e){ return []; } })();
function bdgLog(k, txt){ var st = "";
  try { st = String(new Error().stack || "").split("\n").slice(2, 7).map(function(l){ var m = /at (?:Object\.)?([\w$.]+)/.exec(l) || /^([\w$.]+)@/.exec(l.trim()); return m ? m[1] : ""; }).filter(Boolean).join("<"); } catch(e){}
  var d = new Date(), z = function(n){ return (n < 10 ? "0" : "")+n; };
  BDGLOG.push(z(d.getHours())+":"+z(d.getMinutes())+":"+z(d.getSeconds())+"."+String(d.getMilliseconds()).padStart(3, "0")+" "+k+" "+txt+" ["+st+"] "+(chPage ? "chat:"+(chOpen ? chOpen.slice(0, 6) : "liste") : "seite")+(document.visibilityState==="hidden" ? " verdeckt" : ""));
  if(BDGLOG.length > 40) BDGLOG.splice(0, BDGLOG.length - 40); try { localStorage.setItem("rp-bdglog", JSON.stringify(BDGLOG)); } catch(e){} }
function bdgShow(){ var el = document.createElement("div"); el.className = "bdgdiag"; el.setAttribute("role", "dialog");
  el.innerHTML = "<pre>"+esc(BDGLOG.slice().reverse().join("\n") || "noch nichts")+"</pre><small>Tippen schließt</small>"; el.addEventListener("click", function(){ el.remove(); }); document.body.appendChild(el);
  try { navigator.clipboard.writeText(BDGLOG.join("\n")).catch(function(){}); } catch(e){} }
function chMyRead(c){ var me = acct.user && acct.user.uid; if(!c) return 0; return Math.max(RDME[c.id] || 0, ((c.read || {})[me]) || 0); }
function rdmeWatch(){
  if(rdmeUn || !fbDb || !acct.user) return; var me = acct.user.uid;
  try { rdmeUn = fbDb.collection("chread").doc(me).onSnapshot(function(d){
    RDME_OK = true; var m = (d.exists && d.data().m) || {}; Object.keys(m).forEach(function(k){ if((m[k]||0) > (RDME[k]||0)){ if(RDME_GOT) bdgLog("S", k.slice(0, 6)+" "+(d.metadata && d.metadata.hasPendingWrites ? "lokal" : "server")); RDME[k] = m[k]; } }); RDME_GOT = true;
    if(typeof chBadge==="function") chBadge(); if(chPage && !chOpen) renderCh(); rdMigrate();
  }, function(){ RDME_GOT = true; }); } catch(e){ return; }
  if(typeof rdmeUn!=="function"){ rdmeUn = null; return; }
  frUnsub.push(function(){ if(rdmeUn){ rdmeUn(); rdmeUn = null; } RDME = {}; RDME_GOT = false; RDME_OK = false; DLW = {}; rdOthersWatch(null); });
}
// alte offene Einträge read.{ich} übernehmen und im Chat-Dokument löschen
var RDMIG = {};
function rdMigrate(){
  if(!RDME_OK || !CH.got || !fbDb || !acct.user) return; var me = acct.user.uid;
  CH.list.forEach(function(c){ var v = (c.read || {})[me]; if(v==null || RDMIG[c.id]) return; RDMIG[c.id] = 1;
    var o = {}; o[c.id] = Math.max(v || 0, RDME[c.id] || 0); RDME[c.id] = o[c.id];
    rdTry(function(){ return fbDb.collection("chread").doc(me).set({m:o}, {merge:true}).then(function(){
      rdShare(c.id, o[c.id]); var u = {}; u["read."+me] = window.firebase.firestore.FieldValue.delete(); return fbDb.collection("chats").doc(c.id).update(u);
    }).catch(function(){ delete RDMIG[c.id]; }); });
  });
}
function rdTry(f){ try { var p = f(); if(p && p.catch) p.catch(function(){}); } catch(e){} }
/* Lesezeiten und Zustellzeiten je Nachricht (Ferdinand 19.12.2026, docs/DATENMODELL.md):
   rd/{uid}.h = Zeitpunkte, zu denen die Person neue Nachrichten gelesen hat (letzte 50; Regeln 25), chats.dlh.{uid} = Zeitpunkte der letzten
   Zustellungen (letzte 20). Zeit einer Nachricht = kleinster Eintrag ab ihrer Sendezeit; fehlt er (ältere Nachricht, alte Version), ist sie nicht bekannt.
   RDH = eigene Liste je Chat (einmal geholt, dann angehängt). RDH_NO: Server verweigert h (Regeln noch nicht veröffentlicht) → nur r wie bisher. */
var RDH = {}, RDH_NO = false, RDH_MAX = 50, DLH_MAX = 20;
function rdZeiten(alt, at, max){ var o = {}; (Array.isArray(alt) ? alt : []).forEach(function(x){ if(x > 0) o[x] = 1; }); if(at > 0) o[at] = 1;
  return Object.keys(o).map(Number).sort(function(a, b){ return a - b; }).slice(-max); }
function rdZeit(at, L){ var r = 0; (Array.isArray(L) ? L : []).forEach(function(x){ if(x >= at && (!r || x < r)) r = x; }); return r; }
/* Lesezeit einer Nachricht für Person u: genau, wenn ein Eintrag in h dazu passt. Fehlt er (vor dem 19.12.2026 gelesen oder alte App-Version beim
   Gegenüber), die späteste mögliche Zeit: die nächste eigene Nachricht dieser Person danach (wer antwortet, hat gelesen) bzw. ihre Lesestelle r.
   Immer der früheste dieser Zeitpunkte ab der Sendezeit – so bekommt eine alte Nachricht nie die Zeit eines viel späteren Lesens (Ferdinand 19.12.2026:
   neben den Haken steht immer eine Uhrzeit). */
function rdLesezeit(at, u, h, r){ var t = rdZeit(at, h), k = function(x){ if(x >= at && (!t || x < t)) t = x; };
  for(var i = 0; i < chMsgs.length; i++){ var m = chMsgs[i]; if(m && m.from===u && !m.sys && (m.at || 0) > at){ k(m.at); break; } }
  if(r > 0) k(r); return t; }
function rdShare(cid, at, neu){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  var ref = fbDb.collection("chats").doc(cid).collection("rd").doc(me), nurR = function(){ rdTry(function(){ return ref.set({r:at}); }); };
  if(RDH_NO || typeof ref.get!=="function"){ nurR(); return; }
  var go = function(){ if(neu) RDH[cid] = rdZeiten(RDH[cid], at, RDH_MAX);
    rdTry(function(){ return ref.set({r:at, h:RDH[cid]}).catch(function(e){ if(e && e.code==="permission-denied"){ RDH_NO = true; return ref.set({r:at}); } }); });
    if(chOpen===cid && typeof chMetaUpd==="function") chMetaUpd(); };
  if(RDH[cid]) go();
  else rdTry(function(){ return ref.get().then(function(d){ var h = d && d.exists && d.data().h; if(!RDH[cid]) RDH[cid] = rdZeiten(h, 0, RDH_MAX); go(); }, nurR); });
}
// Chat gelesen: eigene Stelle (privat) + geteilte Stelle (sehen andere nur, wenn beide Lesebestätigungen an haben)
function chMarkRead(cid){
  var me = acct.user && acct.user.uid, c = CH.byId[cid]; if(!me || !c || !fbDb) return;
  var at = Math.max(Date.now(), (c.last || {}).at || 0); if(at <= (RDME[cid] || 0)) return;
  // neue fremde Nachricht gelesen? Nur dann zählt dieser Zeitpunkt als Lesezeit (sonst bekäme längst Gelesenes eine spätere Zeit)
  var neu = !!(c.last && c.last.at > (RDME[cid] || 0) && c.last.from && c.last.from!==me);
  RDME[cid] = at; bdgLog("R", cid.slice(0, 6));
  var o = {}; o[cid] = at;
  // Regeln (10) noch nicht veröffentlicht: alte Stelle im Chat-Dokument weiter nutzen, sonst wäre der Chat nach dem Neuladen wieder ungelesen
  rdTry(function(){ return fbDb.collection("chread").doc(me).set({m:o}, {merge:true}).catch(function(e){ if(e && e.code==="permission-denied"){ var u = {}; u["read."+me] = at; return fbDb.collection("chats").doc(cid).update(u); } }); });
  rdShare(cid, at, neu);
  if(c.read && c.read[me]!=null && RDME_OK){ var u = {}; rdTry(function(){ u["read."+me] = window.firebase.firestore.FieldValue.delete(); return fbDb.collection("chats").doc(cid).update(u); }); }
  chBadge();
}
// zugestellt: neue fremde Nachricht ist in der App angekommen
function rdDeliver(){
  var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  CH.list.forEach(function(c){ var L = c.last || {}; if(!L.at || !L.from || L.from===me) return; var cur = Math.max((c.dl || {})[me] || 0, DLW[c.id] || 0); if(L.at <= cur) return;
    DLW[c.id] = L.at; var o = {}; o["dl."+me] = L.at; o["dlh."+me] = rdZeiten((c.dlh || {})[me], Math.max(Date.now(), L.at), DLH_MAX); rdTry(function(){ return fbDb.collection("chats").doc(c.id).update(o).catch(function(){ delete DLW[c.id]; }); }); });
}
// gelesene Stellen der anderen im offenen Chat beobachten (nur wenn ich selbst Lesebestätigungen an habe)
function rdOthersWatch(cid, force){
  if(!force && RDO.cid===cid) return; RDO.un.forEach(function(f){ try { f(); } catch(e){} }); var c = cid && CH.byId[cid]; RDO = {cid:cid, r:{}, h:{}, un:[], ms:c ? (c.members || []).join() : ""};
  var me = acct.user && acct.user.uid; if(!cid || !me || !fbDb || !rdOn()) return;
  var ms = c ? (c.members || []) : (cid.indexOf("_") > -1 ? cid.split("_") : []);
  ms.forEach(function(u){ if(u===me) return;
    try { RDO.un.push(fbDb.collection("chats").doc(cid).collection("rd").doc(u).onSnapshot(function(d){
      if(RDO.cid!==cid) return; RDO.r[u] = d.exists ? (d.data().r || 0) : 0; RDO.h[u] = d.exists && Array.isArray(d.data().h) ? d.data().h : [];
      if(chOpen===cid && typeof chMetaUpd==="function") chMetaUpd(); if(typeof CHI!=="undefined" && CHI && CHI.v==="rdinfo") chiRender();
    }, function(){ if(RDO.cid===cid){ RDO.r[u] = -1; } })); } catch(e){}   // -1 = Person hat Lesebestätigungen aus (Server verweigert)
  });
}
function rdMembersChanged(){ var c = chOpen && CH.byId[chOpen]; if(!c || RDO.cid!==chOpen) return; if((c.members || []).join()!==RDO.ms) rdOthersWatch(chOpen, true); }
// Zustand einer eigenen Nachricht: 1 gesendet, 2 zugestellt, 3 gelesen (alle anderen)
function rdState(m){
  var me = acct.user && acct.user.uid, c = CH.byId[chOpen]; if(!c || !m || m.from!==me) return 0; var at = m.at || 0;
  var us = (c.members || []).filter(function(u){ return u!==me; }); if(!us.length) return 1;
  var dl = c.dl || {}, rd = rdOn() && RDO.cid===chOpen ? RDO.r : {};
  if(us.every(function(u){ return (rd[u] || 0) >= at; })) return 3;
  if(us.every(function(u){ return (rd[u] || 0) >= at || (dl[u] || 0) >= at; })) return 2;
  return 1;
}
function rdSig(){ var c = CH.byId[chOpen] || {}; return JSON.stringify(c.dl || {})+JSON.stringify(RDO.cid===chOpen ? RDO.r : {})+rdOn(); }
/* Lesemarke im Zweier-Chat (Wischen nach links, Ferdinand 19.12.2026): eigene Nachricht gelesen = s 3 (zwei blaue Haken) + Lesezeit des Gegenübers,
   nur zugestellt = s 2 (zwei graue) + Zustellzeit, sonst nichts; fremde Nachricht = eigene Lesezeit ohne Haken. t = 0: Zeit nicht bekannt
   (nur noch bei „zugestellt“ ohne Zustellzeit; gelesen hat über rdLesezeit immer eine Zeit). */
function rdMark(m){
  var me = acct.user && acct.user.uid, c = CH.byId[chOpen]; if(!c || !m || !me || m.sys || c.grp) return {s:0, t:0}; var at = m.at || 0;
  if(m.from!==me) return {s:0, t:rdLesezeit(at, me, RDH[chOpen], 0)};
  var u = (c.members || []).filter(function(x){ return x!==me; })[0]; if(!u) return {s:0, t:0};
  var on = rdOn() && RDO.cid===chOpen, r = on ? (RDO.r[u] || 0) : 0;
  if(r >= at) return {s:3, t:rdLesezeit(at, u, RDO.h[u], r)};
  if(((c.dl || {})[u] || 0) >= at) return {s:2, t:rdZeit(at, (c.dlh || {})[u])};
  return {s:0, t:0};
}
function rdUhr(t){ return new Date(t).toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}); }
// am Sendetag nur „21:55“, sonst mit Wochentag („Sa 07:12“)
function rdMarkTxt(t, sent){ var d = new Date(t); return (d.toDateString()===new Date(sent).toDateString() ? "" : d.toLocaleDateString("de-DE", {weekday:"short"})+" ")+rdUhr(t); }
function rdMarkHTML(m){ var k = rdMark(m); if(!k.s && !k.t) return "";
  return "<span class=\"ch-lz"+(k.s===2 ? " z" : "")+"\" aria-hidden=\"true\">"+(k.s ? "<i class=\"ch-rd s"+k.s+"\">"+RDTICK2+"</i>" : "")+(k.t ? "<b>"+esc(rdMarkTxt(k.t, m.at || 0))+"</b>" : "")+"</span>"; }
// Zeit auf der Nachrichteninfo wie WhatsApp: heute nur die Uhrzeit, sonst „gestern“ bzw. Datum davor
function rdInfoZeit(t){ if(!t) return ""; var d = new Date(t), n = new Date(), y = new Date(n); y.setDate(n.getDate() - 1);
  var tag = d.toDateString()===n.toDateString() ? "" : d.toDateString()===y.toDateString() ? "gestern" : d.toLocaleDateString("de-DE", {day:"2-digit", month:"2-digit", year:"2-digit"});
  return "<time class=\"rdi-t\">"+(tag ? "<s>"+tag+"</s>" : "")+rdUhr(t)+"</time>"; }
var RDTICK1 = "<svg viewBox=\"0 0 16 11\" aria-hidden=\"true\"><path d=\"M1.5 5.8l3.1 3.1 6.4-7.4\"/></svg>",
    RDTICK2 = "<svg viewBox=\"0 0 16 11\" aria-hidden=\"true\"><path d=\"M1 5.6l3.3 3.3 6.6-7.4\"/><path d=\"M6.6 7.7l1.2 1.2 6.6-7.4\"/></svg>";
function rdTickHTML(m){ var s = rdState(m); if(!s) return "";
  return "<i class=\"ch-rd s"+s+"\" aria-label=\""+(s===3 ? "Gelesen" : s===2 ? "Zugestellt" : "Gesendet")+"\">"+(s===1 ? RDTICK1 : RDTICK2)+"</i>"; }
/* Nachrichteninfo als eigene Seite von rechts (Entwurf A „wie WhatsApp“, Ferdinand 19.12.2026, Bild Projektdateien lesezeit-wischen/):
   oben ‹ und Titel, die Nachricht auf zartem Chat-Grund, darunter Inseln „Gelesen von“ (mit Lesezeit), „Zugestellt an“ (mit Zustellzeit),
   „Noch nicht zugestellt“. Liegt als Ansicht "rdinfo" in der Chat-Info-Seite (#chInfo): gleiche Bewegung, Zurückwischen und ‹ wie dort. */
function rdInfoOpen(id){
  var m = chMsgById(id); if(!m || !chOpen || chNewOn) return; var el = $("chInfo"); if(!el){ el = document.createElement("div"); el.id = "chInfo"; document.body.appendChild(el); }
  if(document.activeElement && document.activeElement.blur) document.activeElement.blur();
  CHI = {cid:chOpen, v:"rdinfo", mid:id, tab:"ph"}; el.hidden = false; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Nachrichteninfo"); chiRender(); el.scrollTop = 0;
  clearTimeout(el.__t); void el.offsetWidth; el.classList.add("on");
}
function rdInfoHTML(id){
  var m = chMsgById(id), c = CH.byId[chOpen], me = acct.user && acct.user.uid; if(!m || !c || !me) return ""; var at = m.at || 0;
  var us = (c.members || []).filter(function(u){ return u!==me; }), dl = c.dl || {}, dlh = c.dlh || {}, on = rdOn() && RDO.cid===chOpen, rd = on ? RDO.r : {}, rh = on ? RDO.h : {};
  var gel = us.filter(function(u){ return (rd[u] || 0) >= at; }), zu = us.filter(function(u){ return gel.indexOf(u) < 0 && (dl[u] || 0) >= at; }), aus = us.filter(function(u){ return gel.indexOf(u) < 0 && zu.indexOf(u) < 0; });
  // nach Zeit, Unbekannte hinten
  var ord = function(L, zt){ return L.map(function(u, i){ return {u:u, t:zt(u), i:i}; }).sort(function(a, b){ return a.t && b.t ? (a.t - b.t || a.i - b.i) : a.t ? -1 : b.t ? 1 : a.i - b.i; }); };
  var row = function(x){ return "<div class=\"rdi-row\">"+chAv(x.u, "rdi-av")+"<b>"+esc(chName(x.u))+"</b>"+rdInfoZeit(x.t)+"</div>"; };
  var sec = function(t, tick, L){ return L.length ? "<div class=\"rdi-lbl\">"+tick+t+"</div><div class=\"rdi-grp\">"+L.map(row).join("")+"</div>" : ""; };
  var txt = m.t || (m.al || m.img || m.photo ? "Foto" : m.vo ? "Sprachnachricht" : m.place ? (m.place.n || "Ort") : m.poll ? (m.poll.q || "Abstimmung") : m.doc ? (m.doc.n || "Dokument") : "Nachricht");
  var note = !rdOn() ? "Deine Lesebestätigungen sind aus. Darum siehst du auch bei anderen nicht, ob sie gelesen haben. Ändern: Konto › Privatsphäre."
    : "Wer Lesebestätigungen ausgeschaltet hat, erscheint nur unter „Zugestellt“.";
  return "<div class=\"chi-top\"><button type=\"button\" class=\"chi-x\" data-act=\"chiback\" aria-label=\"Zurück zum Chat\">"+ic("back")+"</button><b class=\"chi-tt\">Nachrichteninfo</b><span class=\"chi-sp\"></span></div>"+
    "<div class=\"rdi-stage\"><span class=\"rdi-day\">"+esc(new Date(at).toLocaleDateString("de-DE", {weekday:"short", day:"numeric", month:"long"}))+"</span>"+
      "<div class=\"rdi-msg"+(m.from===me ? " me" : "")+"\">"+esc(txt.length > 160 ? txt.slice(0, 160)+"…" : txt)+"<small>"+esc(rdUhr(at))+(m.from===me ? rdTickHTML(m) : "")+"</small></div></div>"+
    sec("Gelesen von", "<i class=\"ch-rd s3\">"+RDTICK2+"</i>", ord(gel, function(u){ return rdLesezeit(at, u, rh[u], rd[u] || 0); }))+
    sec("Zugestellt an", "<i class=\"ch-rd s2\">"+RDTICK2+"</i>", ord(zu, function(u){ return rdZeit(at, dlh[u]); }))+
    sec("Noch nicht zugestellt", "<i class=\"ch-rd s1\">"+RDTICK1+"</i>", ord(aus, function(){ return 0; }))+
    "<p class=\"rdi-note\">"+esc(note)+"</p>";
}
