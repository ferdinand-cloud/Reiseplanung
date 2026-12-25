/* ---------- Online-Status im Chat (Ferdinand 07.12.2026, gegenseitig wie die Lesebestätigungen) ----------
   Im Kopf eines Zweier-Chats unter dem Namen: „online“ bzw. „zuletzt online heute um 21:30“.
   pres/{uid} = {t: letzter Lebenszeichen-Zeitpunkt, v: App gerade sichtbar}. Lebenszeichen alle 60 s, solange die App offen und sichtbar ist;
   beim Verlassen v:false. „online“ = v und t jünger als 90 s.
   Schalter Konto › Privatsphäre › Chats › „Online-Status“ = profiles.pv.on (false = aus, Standard an). Gegenseitig, der Server prüft es:
   pres/{x} lesen andere nur, wenn BEIDE den Status an haben, es einen Zweier-Chat zwischen ihnen gibt und niemand blockiert ist. */
var PRS = {tm:0, un:null, u:"", d:null, tick:0};
function onOn(){ return !(PROF && PROF.pv && PROF.pv.on===false); }
function onSet(on){
  if(!fbDb || !acct.user || !PROF) return; var pv = Object.assign({}, PROF.pv || {}); pv.on = !!on;
  var old = PROF.pv; PROF = Object.assign({}, PROF, {pv:pv}); refreshSettings(); presBeat(true); presWatch(true); presListSync();
  fbDb.collection("profiles").doc(acct.user.uid).set({pv:pv}, {merge:true}).catch(function(){ PROF = Object.assign({}, PROF, {pv:old}); refreshSettings(); presBeat(true); presWatch(true); toast("Ändern fehlgeschlagen", false); });
}
// eigenes Lebenszeichen
function presWrite(vis){ var me = acct.user && acct.user.uid; if(!me || !fbDb || PRS.weg) return;
  try { var p = fbDb.collection("pres").doc(me).set({t:Date.now(), v:!!vis}); if(p && p.catch) p.catch(function(){}); } catch(e){} }
// Konto wird gelöscht (acctWipe): Eintrag weg und keiner mehr danach (Ferdinand 25.12.2026)
function presWipe(me){ PRS.weg = true; clearInterval(PRS.tm); PRS.tm = 0; return fbDb.collection("pres").doc(me).delete(); }
function presBeat(now){
  clearInterval(PRS.tm); PRS.tm = 0; if(!acct.user || !fbDb) return;
  if(!onOn()){ if(now) presWrite(false); return; }
  if(document.visibilityState==="hidden") return;
  presWrite(true); PRS.tm = setInterval(function(){ if(!acct.user || !onOn() || document.visibilityState==="hidden"){ clearInterval(PRS.tm); PRS.tm = 0; return; } presWrite(true); }, 60000);
}
document.addEventListener("visibilitychange", function(){ if(!acct.user || !fbDb) return; if(document.visibilityState==="hidden"){ clearInterval(PRS.tm); PRS.tm = 0; if(onOn()) presWrite(false); } else presBeat(); });
window.addEventListener("pagehide", function(){ if(acct.user && fbDb && onOn()) presWrite(false); });
function presStart(){ if(PRS.started) return; PRS.started = true; PRS.weg = false; presBeat(); frUnsub.push(function(){ PRS.started = false; clearInterval(PRS.tm); PRS.tm = 0; presWatch(true, true); }); }
// Status der anderen Person im offenen Zweier-Chat
function presWatch(force, stop){
  var u = !stop && chPage && chOpen && !chNewOn && !chIsGrp(chOpen) ? chPartner(chOpen) : "";
  if(!force && u===PRS.u) return; if(u!==PRS.u) PRS.n = 0; clearTimeout(PRS.nt); if(PRS.un){ try { PRS.un(); } catch(e){} PRS.un = null; } PRS.u = u; PRS.d = null; clearInterval(PRS.tick); PRS.tick = 0; presShow();
  if(!u || !fbDb || !acct.user || !onOn()) return;
  try { PRS.un = fbDb.collection("pres").doc(u).onSnapshot(function(d){ if(PRS.u!==u) return; PRS.d = d.exists ? d.data() : null; presShow(); },
    function(){ if(PRS.u!==u) return; PRS.d = null; presShow();
      // Neuer Chat: der Server erlaubt das Lesen erst, wenn es den Chat gibt, und der Horcher ist nach dem Fehler tot → dreimal bald, danach alle 5 min neu
      PRS.n = (PRS.n || 0) + 1; PRS.nt = setTimeout(function(){ if(PRS.u===u) presWatch(true); }, presPause(PRS.n)); }); } catch(e){ PRS.un = null; }
  PRS.tick = setInterval(presShow, 30000);
}
function presPause(n){ return n <= 3 ? 5000*n : 300000; }
function presText(d){
  if(!d || !d.t) return ""; var now = Date.now();
  if(d.v && now - d.t < 90000) return "online";
  var t = new Date(d.t), n = new Date(now), hm = t.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}), y = new Date(n); y.setDate(n.getDate()-1);
  if(t.toDateString()===n.toDateString()) return "zuletzt online heute um "+hm;
  if(t.toDateString()===y.toDateString()) return "zuletzt online gestern um "+hm;
  return "zuletzt online am "+t.toLocaleDateString("de-DE", {day:"numeric", month:"short"})+(t.getFullYear()!==n.getFullYear() ? " "+t.getFullYear() : "")+" um "+hm;
}
function presShow(){
  var sp = document.querySelector("#chView .ch-conv .ch-head .ch-gh>span:last-child"); if(!sp) return; var el = sp.querySelector(".ch-ost");
  var tx = PRS.u && chOpen && chPartner(chOpen)===PRS.u && !chGone(PRS.u) ? presText(PRS.d) : "";
  if(!tx){ if(el) el.remove(); return; }
  if(!el){ el = document.createElement("small"); el.className = "ch-ost"; sp.appendChild(el); }
  if(el.textContent!==tx) el.textContent = tx; el.classList.toggle("on", tx==="online");
}
// für chHeadIn: Status gleich mitzeichnen (Kopf wird bei Änderungen neu gebaut)
function presHeadHTML(u){ var tx = u && PRS.u===u && !chGone(u) ? presText(PRS.d) : ""; return tx ? "<small class=\"ch-ost"+(tx==="online" ? " on" : "")+"\">"+esc(tx)+"</small>" : ""; }
/* Chat-Übersicht: grüner Punkt unten rechts am Profilbild, wer gerade online ist (Ferdinand 07.12.2026).
   Gleiche Regeln wie im Kopf: nur Zweier-Chats, nur wenn ich selbst den Status an habe (Server prüft die Gegenseitigkeit). */
var PRL = {}, PRLT = 0, PRLMAX = 30;
function presOnline(u){ var x = u && PRL[u]; return !!(x && x.d && x.d.v && !chGone(u) && Date.now() - (x.d.t || 0) < 90000); }
function presDotHTML(u){ return presOnline(u) ? "<i class=\"ch-ondot\" aria-label=\"online\"></i>" : ""; }
function presListSync(){
  var want = {}, me = acct.user && acct.user.uid;
  // nur fixierte und die 30 neuesten Zweier-Chats (Ferdinand 25.12.2026): jeder Horcher kostet Lesezugriffe, weiter unten ist selten jemand gerade online
  var n30 = 0; if(chPage && me && fbDb && onOn()) CH.list.forEach(function(c){ if(c.grp || chDelHid(c)) return; var u = chOther(c); if(!u || chGone(u) || isBlocked(u)) return; if(n30 < PRLMAX || chPinAt(c)){ want[u] = 1; n30++; } });
  Object.keys(PRL).forEach(function(u){ if(!want[u]){ try { if(PRL[u].un) PRL[u].un(); } catch(e){} delete PRL[u]; } });
  Object.keys(want).forEach(function(u){ var n = PRL[u] && PRL[u].n || 0;
    if(PRL[u] && !(PRL[u].err && Date.now() - PRL[u].err > presPause(n))) return;   // nach einem Lesefehler ist der Horcher tot: bald neu, dann alle 5 min
    var x = PRL[u] = {d:null, un:null, n:n};
    pfReihe(function(frei){ if(PRL[u]!==x || !fbDb){ frei(); return; }
    try { x.un = fbDb.collection("pres").doc(u).onSnapshot(function(d){ frei(); if(PRL[u]!==x) return; var was = presOnline(u); x.d = d.exists ? d.data() : null; if(was!==presOnline(u)) presListRedraw(); },
      function(){ frei(); if(PRL[u]===x){ x.d = null; x.err = Date.now(); x.n++; presListRedraw(); } }); } catch(e){ x.un = null; frei(); } }); });
  presListRedraw(); clearInterval(PRLT); PRLT = Object.keys(PRL).length ? setInterval(function(){ if(!chPage){ presListSync(); return; } presListRedraw(); }, 30000) : 0;
}
// nur die Punkte tauschen, die Liste nicht neu aufbauen (kein Zucken)
function presListRedraw(){
  // Zeilen und fixierte Kreise oben (Ferdinand 19.12.2026: Online-Punkt auch bei fixierten Chats, unten rechts)
  document.querySelectorAll("#chView .ls-row[data-v], #chSide .ls-row[data-v], #chView .chf-it[data-v], #chSide .chf-it[data-v]").forEach(function(r){ var c = CH.byId[r.getAttribute("data-v")]; if(!c || c.grp) return;
    var w = r.querySelector(".ch-avw, .chf-av"); if(!w) return; var on = presOnline(chOther(c)), d = w.querySelector(".ch-ondot");
    if(on && !d) w.insertAdjacentHTML("beforeend", presDotHTML(chOther(c))); else if(!on && d) d.remove(); });
}
