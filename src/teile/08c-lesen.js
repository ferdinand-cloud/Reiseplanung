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
function rdShare(cid, at){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return; rdTry(function(){ return fbDb.collection("chats").doc(cid).collection("rd").doc(me).set({r:at}); }); }
// Chat gelesen: eigene Stelle (privat) + geteilte Stelle (sehen andere nur, wenn beide Lesebestätigungen an haben)
function chMarkRead(cid){
  var me = acct.user && acct.user.uid, c = CH.byId[cid]; if(!me || !c || !fbDb) return;
  var at = Math.max(Date.now(), (c.last || {}).at || 0); if(at <= (RDME[cid] || 0)) return; RDME[cid] = at; bdgLog("R", cid.slice(0, 6));
  var o = {}; o[cid] = at;
  // Regeln (10) noch nicht veröffentlicht: alte Stelle im Chat-Dokument weiter nutzen, sonst wäre der Chat nach dem Neuladen wieder ungelesen
  rdTry(function(){ return fbDb.collection("chread").doc(me).set({m:o}, {merge:true}).catch(function(e){ if(e && e.code==="permission-denied"){ var u = {}; u["read."+me] = at; return fbDb.collection("chats").doc(cid).update(u); } }); });
  rdShare(cid, at);
  if(c.read && c.read[me]!=null && RDME_OK){ var u = {}; rdTry(function(){ u["read."+me] = window.firebase.firestore.FieldValue.delete(); return fbDb.collection("chats").doc(cid).update(u); }); }
  chBadge();
}
// zugestellt: neue fremde Nachricht ist in der App angekommen
function rdDeliver(){
  var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  CH.list.forEach(function(c){ var L = c.last || {}; if(!L.at || !L.from || L.from===me) return; var cur = Math.max((c.dl || {})[me] || 0, DLW[c.id] || 0); if(L.at <= cur) return;
    DLW[c.id] = L.at; var o = {}; o["dl."+me] = L.at; rdTry(function(){ return fbDb.collection("chats").doc(c.id).update(o).catch(function(){ delete DLW[c.id]; }); }); });
}
// gelesene Stellen der anderen im offenen Chat beobachten (nur wenn ich selbst Lesebestätigungen an habe)
function rdOthersWatch(cid, force){
  if(!force && RDO.cid===cid) return; RDO.un.forEach(function(f){ try { f(); } catch(e){} }); var c = cid && CH.byId[cid]; RDO = {cid:cid, r:{}, un:[], ms:c ? (c.members || []).join() : ""};
  var me = acct.user && acct.user.uid; if(!cid || !me || !fbDb || !rdOn()) return;
  var ms = c ? (c.members || []) : (cid.indexOf("_") > -1 ? cid.split("_") : []);
  ms.forEach(function(u){ if(u===me) return;
    try { RDO.un.push(fbDb.collection("chats").doc(cid).collection("rd").doc(u).onSnapshot(function(d){
      if(RDO.cid!==cid) return; RDO.r[u] = d.exists ? (d.data().r || 0) : 0; if(chOpen===cid && typeof chMetaUpd==="function") chMetaUpd();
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
var RDTICK1 = "<svg viewBox=\"0 0 16 11\" aria-hidden=\"true\"><path d=\"M1.5 5.8l3.1 3.1 6.4-7.4\"/></svg>",
    RDTICK2 = "<svg viewBox=\"0 0 16 11\" aria-hidden=\"true\"><path d=\"M1 5.6l3.3 3.3 6.6-7.4\"/><path d=\"M6.6 7.7l1.2 1.2 6.6-7.4\"/></svg>";
function rdTickHTML(m){ var s = rdState(m); if(!s) return "";
  return "<i class=\"ch-rd s"+s+"\" aria-label=\""+(s===3 ? "Gelesen" : s===2 ? "Zugestellt" : "Gesendet")+"\">"+(s===1 ? RDTICK1 : RDTICK2)+"</i>"; }
// Nachrichteninfo: wer hat gelesen, wem zugestellt
function rdInfoOpen(id){
  var m = chMsgById(id), c = CH.byId[chOpen], me = acct.user && acct.user.uid; if(!m || !c || !me) return; var at = m.at || 0;
  var us = (c.members || []).filter(function(u){ return u!==me; }), dl = c.dl || {}, rd = rdOn() && RDO.cid===chOpen ? RDO.r : {};
  var gel = us.filter(function(u){ return (rd[u] || 0) >= at; }), zu = us.filter(function(u){ return gel.indexOf(u) < 0 && (dl[u] || 0) >= at; }), aus = us.filter(function(u){ return gel.indexOf(u) < 0 && zu.indexOf(u) < 0; });
  var row = function(u){ return "<div class=\"ag-row\">"+chAv(u, "rdi-av")+"<span><b>"+esc(chName(u))+"</b></span></div>"; };
  var sec = function(t, tick, l){ return l.length ? "<div class=\"ag-lbl rdi-lbl\">"+tick+t+"</div><div class=\"ag-grp\">"+l.map(row).join("")+"</div>" : ""; };
  var pv = m.t ? "<div class=\"rdi-msg\">"+esc(m.t.length > 160 ? m.t.slice(0, 160)+"…" : m.t)+"</div>" : "";
  var note = !rdOn() ? "Deine Lesebestätigungen sind aus. Darum siehst du auch bei anderen nicht, ob sie gelesen haben. Ändern: Konto › Privatsphäre."
    : "Wer Lesebestätigungen ausgeschaltet hat, erscheint nur unter „Zugestellt“.";
  var cp = $("catPop"); cp.innerHTML = "<div class=\"pop-card ask-card rdi-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Nachrichteninfo\"><div class=\"pop-head\"><h4>Nachrichteninfo</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    pv+"<small class=\"rdi-at\">Gesendet "+esc(new Date(at).toLocaleString("de-DE", {weekday:"short", day:"numeric", month:"short", hour:"2-digit", minute:"2-digit"}))+"</small>"+
    sec("Gelesen", "<i class=\"ch-rd s3\">"+RDTICK2+"</i>", gel)+sec("Zugestellt", "<i class=\"ch-rd s2\">"+RDTICK2+"</i>", zu)+sec("Noch nicht zugestellt", "<i class=\"ch-rd s1\">"+RDTICK1+"</i>", aus)+
    "<p class=\"ag-note\">"+esc(note)+"</p></div>";
  cp.hidden = false;
}
