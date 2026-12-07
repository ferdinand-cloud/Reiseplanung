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
  var old = PROF.pv; PROF = Object.assign({}, PROF, {pv:pv}); refreshSettings(); presBeat(true); presWatch(true);
  fbDb.collection("profiles").doc(acct.user.uid).set({pv:pv}, {merge:true}).catch(function(){ PROF = Object.assign({}, PROF, {pv:old}); refreshSettings(); presBeat(true); presWatch(true); toast("Ändern fehlgeschlagen", false); });
}
// eigenes Lebenszeichen
function presWrite(vis){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return;
  try { var p = fbDb.collection("pres").doc(me).set({t:Date.now(), v:!!vis}); if(p && p.catch) p.catch(function(){}); } catch(e){} }
function presBeat(now){
  clearInterval(PRS.tm); PRS.tm = 0; if(!acct.user || !fbDb) return;
  if(!onOn()){ if(now) presWrite(false); return; }
  if(document.visibilityState==="hidden") return;
  presWrite(true); PRS.tm = setInterval(function(){ if(!acct.user || !onOn() || document.visibilityState==="hidden"){ clearInterval(PRS.tm); PRS.tm = 0; return; } presWrite(true); }, 60000);
}
document.addEventListener("visibilitychange", function(){ if(!acct.user || !fbDb) return; if(document.visibilityState==="hidden"){ clearInterval(PRS.tm); PRS.tm = 0; if(onOn()) presWrite(false); } else presBeat(); });
window.addEventListener("pagehide", function(){ if(acct.user && fbDb && onOn()) presWrite(false); });
function presStart(){ if(PRS.started) return; PRS.started = true; presBeat(); frUnsub.push(function(){ PRS.started = false; clearInterval(PRS.tm); PRS.tm = 0; presWatch(true, true); }); }
// Status der anderen Person im offenen Zweier-Chat
function presWatch(force, stop){
  var u = !stop && chPage && chOpen && !chNewOn && !chIsGrp(chOpen) ? chPartner(chOpen) : "";
  if(!force && u===PRS.u) return; if(PRS.un){ try { PRS.un(); } catch(e){} PRS.un = null; } PRS.u = u; PRS.d = null; clearInterval(PRS.tick); PRS.tick = 0; presShow();
  if(!u || !fbDb || !acct.user || !onOn()) return;
  try { PRS.un = fbDb.collection("pres").doc(u).onSnapshot(function(d){ if(PRS.u!==u) return; PRS.d = d.exists ? d.data() : null; presShow(); },
    function(){ if(PRS.u===u){ PRS.d = null; presShow(); } }); } catch(e){ PRS.un = null; }
  PRS.tick = setInterval(presShow, 30000);
}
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
  var tx = PRS.u && chOpen && chPartner(chOpen)===PRS.u ? presText(PRS.d) : "";
  if(!tx){ if(el) el.remove(); return; }
  if(!el){ el = document.createElement("small"); el.className = "ch-ost"; sp.appendChild(el); }
  if(el.textContent!==tx) el.textContent = tx; el.classList.toggle("on", tx==="online");
}
// für chHeadIn: Status gleich mitzeichnen (Kopf wird bei Änderungen neu gebaut)
function presHeadHTML(u){ var tx = u && PRS.u===u ? presText(PRS.d) : ""; return tx ? "<small class=\"ch-ost"+(tx==="online" ? " on" : "")+"\">"+esc(tx)+"</small>" : ""; }
