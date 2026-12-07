/* ---------- Hinweis bei neuer Chat-Nachricht: Glas-Banner oben (Entwurf A, Ferdinand 07.12.2026) ----------
   Profilbild links, Name oben daneben, darunter bis zu zwei Zeilen Text. Gruppe: Gruppenbild mit kleinem Absenderbild, Text „@Ludwig: …“.
   Antippen = Chat öffnen · nach oben wischen = schließen · nach unten ziehen = aufklappen mit Antwortfeld (Schnellantwort, wie Entwurf C).
   Zugeklappt verschwindet er nach 5 s; aufgeklappt bleibt er, bis gesendet, weggewischt oder 20 s nichts eingegeben wurde.
   Stumm geschaltete Chats und „Mitteilungen › Chat aus“ zeigen keinen Hinweis (geprüft in chWatch). Sitzt oben, die Tastatur verdeckt ihn nie;
   verschiebt iOS den sichtbaren Bereich, rückt er mit (visualViewport.offsetTop). */
var CBN = {cid:"", open:false, t:0, drag:null};
function cbnEl(){ return $("chBan"); }
function cbnText(c, L){ var t = L.t || "";
  if(!t && L.place) return "<i class=\"cbn-ti\">"+ic(L.ph ? "camera" : "pin")+"</i>"+(L.ph ? "Foto · " : "")+esc(L.place);
  if(!t && L.ph) return "<i class=\"cbn-ti\">"+ic("camera")+"</i>Foto";
  return esc(t || "Neue Nachricht"); }
function chBanShow(cid, c, L){
  var el = cbnEl(); if(!el || !c || !L) return;
  // gerade wird in einer aufgeklappten Schnellantwort getippt: nicht überschreiben
  var inp = $("cbnIn"); if(CBN.open && inp && inp.value.trim() && CBN.cid!==cid) return;
  var grp = !!c.grp, who = atn(chName(L.from)), gav = grp ? chGrpAv(c, "ch-av cbn-av") : "", av = grp ? "<span class=\"cbn-avw\">"+gav+(gav.indexOf("ch-gav")<0 ? chAv(L.from, "ch-av cbn-mini") : "")+"</span>" : "<span class=\"cbn-avw\">"+chAv(L.from, "ch-av cbn-av")+"</span>";
  var keep = CBN.cid===cid && CBN.open && inp ? inp.value : "";
  CBN.cid = cid;
  el.innerHTML = "<div class=\"cbn-top\">"+av+"<div class=\"cbn-b\"><div class=\"cbn-r1\"><b class=\"cbn-nm\">"+esc(grp ? chGrpName(c) : who)+"</b><span class=\"cbn-tm\">jetzt</span></div>"
    +"<div class=\"cbn-tx\">"+(grp ? "<b>"+esc(who)+":</b> " : "")+cbnText(c, L)+"</div></div></div>"
    +"<div class=\"cbn-rw\"><input id=\"cbnIn\" type=\"text\" enterkeyhint=\"send\" autocomplete=\"off\" placeholder=\"Antworten …\" aria-label=\"Antworten\" maxlength=\"4000\">"
    +"<button type=\"button\" class=\"cbn-snd\" data-act=\"cbnsend\" aria-label=\"Senden\" disabled>"+ic("send")+"</button></div>"
    +"<span class=\"cbn-grip\" aria-hidden=\"true\"></span>";
  var ni = $("cbnIn"); if(keep){ ni.value = keep; cbnUpd(); }
  el.classList.toggle("open", CBN.open); el.classList.remove("cbn-out"); el.style.transform = "";
  if(el.hidden){ el.hidden = false; el.classList.add("cbn-in"); void el.offsetWidth; el.classList.remove("cbn-in"); }
  cbnVV(); cbnTimer();
}
function cbnTimer(){ clearTimeout(CBN.t); var inp = $("cbnIn");
  CBN.t = setTimeout(function(){ var i = $("cbnIn"); if(CBN.open && i && (i.value.trim() || document.activeElement===i)){ cbnTimer(); return; } chBanHide(); }, CBN.open ? 20000 : 5000); }
function chBanHide(up){ var el = cbnEl(); clearTimeout(CBN.t); if(!el || el.hidden) return;
  var i = $("cbnIn"); if(i && document.activeElement===i) try { i.blur(); } catch(e){}
  CBN.open = false; CBN.drag = null; el.style.transition = ""; el.style.transform = ""; el.classList.add("cbn-out");
  setTimeout(function(){ if(!el.classList.contains("cbn-out")) return; el.hidden = true; el.classList.remove("cbn-out", "open"); el.innerHTML = ""; CBN.cid = ""; }, 260); }
function chBanOpen(){ var el = cbnEl(); if(!el || el.hidden) return; CBN.open = true; el.classList.add("open"); cbnTimer(); }
function cbnUpd(){ var i = $("cbnIn"), b = cbnEl() && cbnEl().querySelector(".cbn-snd"); if(b) b.disabled = !(i && i.value.trim()); }
function cbnGo(){ var cid = CBN.cid; chBanHide(); if(cid) openChPage(cid); }
/* Schnellantwort: Text direkt in den Chat schicken, ohne ihn zu öffnen (gleiche Felder wie chSend) */
function chBanSend(){
  var i = $("cbnIn"), txt = i ? i.value.trim().slice(0, 4000) : "", cid = CBN.cid, me = acct.user && acct.user.uid;
  if(!txt || !cid || !me || !fbDb) return; var u = chIsGrp(cid) ? "" : chPartner(cid); if(u && chGone(u)) return;
  var now = Date.now(), typ = {}; typ[me] = 0;   // keine gelesene Stelle im Chat-Dokument (read.{uid} seit Regeln Stand 10 verboten) – dafür chMarkRead
  var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
  b.set(cref, chDocSet(cid, {at:now, last:{t:txt.slice(0, 140), from:me, at:now, place:"", ph:false}, typ:typ}), {merge:true});
  b.set(cref.collection("msgs").doc(), {from:me, t:txt, at:now});
  chBanHide();
  b.commit().then(function(){ if(typeof chMarkRead==="function") chMarkRead(cid); toast("Gesendet", false); }, function(e){ toast("Senden fehlgeschlagen: "+((e && e.code)==="permission-denied" ? "keine Berechtigung" : (e && e.message) || ""), false); });
}
/* iOS verschiebt beim Tippen manchmal den sichtbaren Bereich: Banner bleibt an dessen Oberkante */
function cbnVV(){ var el = cbnEl(), vv = window.visualViewport; if(el) el.style.setProperty("--cbn-vt", (vv ? Math.max(0, vv.offsetTop) : 0)+"px"); }
if(window.visualViewport){ ["resize", "scroll"].forEach(function(n){ window.visualViewport.addEventListener(n, function(){ var el = cbnEl(); if(el && !el.hidden) cbnVV(); }); }); }
/* Gesten: folgt dem Finger; nach oben = schließen, nach unten = aufklappen, kurzes Tippen = Chat öffnen */
(function(){
  function el(){ return cbnEl(); }
  document.addEventListener("pointerdown", function(e){ var b = el(); if(!b || b.hidden || !b.contains(e.target)) return;
    if(e.target.closest("#cbnIn, .cbn-snd")) return;
    CBN.drag = {y:e.clientY, x:e.clientX, t:Date.now(), dy:0, mv:false, id:e.pointerId}; clearTimeout(CBN.t); }, true);
  document.addEventListener("pointermove", function(e){ var d = CBN.drag, b = el(); if(!d || !b || e.pointerId!==d.id) return;
    d.dy = e.clientY - d.y; if(!d.mv && Math.abs(d.dy) < 8 && Math.abs(e.clientX - d.x) < 8) return; d.mv = true;
    b.style.transition = "none"; b.style.transform = "translateY("+(d.dy < 0 ? d.dy : Math.min(40, d.dy*0.35))+"px)";
    if(d.dy > 36 && !CBN.open) chBanOpen(); }, true);
  function end(e){ var d = CBN.drag, b = el(); if(!d || !b) return; CBN.drag = null; b.style.transition = ""; b.style.transform = "";
    if(!d.mv){ if(e.type==="pointerup") cbnGo(); else cbnTimer(); return; }
    var v = d.dy / Math.max(1, Date.now() - d.t);
    if(d.dy < -30 || v < -0.5){ chBanHide(true); return; }
    if(d.dy > 36 && !CBN.open) chBanOpen();
    cbnTimer(); }
  document.addEventListener("pointerup", end, true); document.addEventListener("pointercancel", end, true);
  document.addEventListener("input", function(e){ if(e.target && e.target.id==="cbnIn"){ cbnUpd(); cbnTimer(); } }, true);
  document.addEventListener("keydown", function(e){ if(e.target && e.target.id==="cbnIn" && e.key==="Enter" && !e.isComposing){ e.preventDefault(); chBanSend(); } }, true);
})();
