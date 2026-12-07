/* ---------- Hinweis bei neuer Chat-Nachricht: Glas-Banner oben (Entwurf A, Ferdinand 07.12.2026) ----------
   Profilbild links, Name oben daneben, darunter bis zu zwei Zeilen Text. Gruppe: Gruppenbild mit kleinem Absenderbild, Text „@Ludwig: …“.
   Antippen = Chat öffnen · nach oben wischen = schließen · nach unten ziehen = aufklappen mit Antwortfeld (Schnellantwort, wie Entwurf C).
   Zugeklappt verschwindet er nach 5 s; aufgeklappt bleibt er, bis gesendet, weggewischt oder 20 s nichts eingegeben wurde.
   Stumm geschaltete Chats und „Mitteilungen › Chat aus“ zeigen keinen Hinweis (geprüft in chWatch). Sitzt oben, die Tastatur verdeckt ihn nie;
   verschiebt iOS den sichtbaren Bereich, rückt er mit (visualViewport.offsetTop).
   Kommt eine neue Nachricht, während die Schnellantwort aufgeklappt ist, erscheint sie als eigener Banner darüber (#chBan2);
   die Schnellantwort rutscht nach unten und bleibt unverändert (Text und Ziel-Chat). Der obere Banner: Tippen = Chat, hoch = weg, 5 s. */
var CBN = {cid:"", open:false, t:0, drag:null, cid2:"", t2:0, mid:"", mid2:""};
function cbnEl(){ return $("chBan"); }
function cbnEl2(){ return $("chBan2"); }
function cbnText(c, L){ var t = L.t || "", E = L.ev;
  if(E && E.k==="rx") return "hat mit "+esc(E.e || "")+" auf „"+esc(E.t || "deine Nachricht")+"“ reagiert";
  if(E && E.k==="pv") return "hat in „"+esc(E.t || "Abstimmung")+"“ abgestimmt"+(E.o ? ": "+esc(E.o) : "");
  if(!t && L.place) return "<i class=\"cbn-ti\">"+ic(L.ph ? "camera" : "pin")+"</i>"+(L.ph ? "Foto · " : "")+esc(L.place);
  if(!t && L.ph) return "<i class=\"cbn-ti\">"+ic("camera")+"</i>Foto";
  return esc(t || "Neue Nachricht"); }
function cbnTop(c, L){
  var grp = !!c.grp, who = atn(chName(L.from)), gav = grp ? chGrpAv(c, "ch-av cbn-av") : "", av = grp ? "<span class=\"cbn-avw\">"+gav+(gav.indexOf("ch-gav")<0 ? chAv(L.from, "ch-av cbn-mini") : "")+"</span>" : "<span class=\"cbn-avw\">"+chAv(L.from, "ch-av cbn-av")+"</span>";
  return "<div class=\"cbn-top\">"+av+"<div class=\"cbn-b\"><div class=\"cbn-r1\"><b class=\"cbn-nm\">"+esc(grp ? chGrpName(c) : who)+"</b><span class=\"cbn-tm\">jetzt</span></div>"
    +"<div class=\"cbn-tx\">"+(grp ? "<b>"+esc(who)+(L.ev ? "</b> " : ":</b> ") : "")+cbnText(c, L)+"</div></div></div>"; }
function cbnSlideIn(el){ el.classList.remove("cbn-out"); el.style.transform = ""; if(el.hidden){ el.hidden = false; el.classList.add("cbn-in"); void el.offsetWidth; el.classList.remove("cbn-in"); } }
function chBanShow(cid, c, L){
  var el = cbnEl(); if(!el || !c || !L) return;
  // Schnellantwort ist aufgeklappt: neue Nachricht als eigener Banner darüber, die Schnellantwort bleibt unverändert
  if(CBN.open && !el.hidden && !el.classList.contains("cbn-out")){ chBan2Show(cid, c, L); return; }
  chBan2Hide(); CBN.cid = cid; CBN.mid = (L.ev && L.ev.mid) || ""; CBN.open = false;
  el.innerHTML = cbnTop(c, L)
    +"<div class=\"cbn-rw\"><input id=\"cbnIn\" type=\"text\" enterkeyhint=\"send\" autocomplete=\"off\" placeholder=\"Antworten …\" aria-label=\"Antworten\" maxlength=\"4000\">"
    +"<button type=\"button\" class=\"cbn-snd\" data-act=\"cbnsend\" aria-label=\"Senden\" disabled>"+ic("send")+"</button></div>"
    +"<span class=\"cbn-grip\" aria-hidden=\"true\"></span>";
  el.classList.remove("open"); cbnSlideIn(el); cbnVV(); cbnTimer();
}
function chBan2Show(cid, c, L){
  var el = cbnEl2(); if(!el) return; CBN.cid2 = cid; CBN.mid2 = (L.ev && L.ev.mid) || "";
  el.innerHTML = cbnTop(c, L)+"<span class=\"cbn-grip\" aria-hidden=\"true\"></span>";
  cbnSlideIn(el); cbnVV(); cbnPush(); clearTimeout(CBN.t2); CBN.t2 = setTimeout(function(){ chBan2Hide(); }, 5000);
}
function chBan2Hide(){ var el = cbnEl2(); clearTimeout(CBN.t2); if(!el || el.hidden) return; el.style.transform = ""; el.classList.add("cbn-out"); CBN.cid2 = ""; cbnPush();
  setTimeout(function(){ if(!el.classList.contains("cbn-out")) return; el.hidden = true; el.classList.remove("cbn-out"); el.innerHTML = ""; }, 260); }
// Schnellantwort unter dem oberen Banner: um dessen Höhe nach unten rücken
function cbnPush(){ var el = cbnEl(), e2 = cbnEl2(); if(!el) return; var on = e2 && !e2.hidden && !e2.classList.contains("cbn-out");
  el.style.setProperty("--cbn-push", on ? (e2.offsetHeight + 8)+"px" : "0px"); }
function cbnTimer(){ clearTimeout(CBN.t); var inp = $("cbnIn");
  CBN.t = setTimeout(function(){ var i = $("cbnIn"); if(CBN.open && i && (i.value.trim() || document.activeElement===i)){ cbnTimer(); return; } chBanHide(); }, CBN.open ? 20000 : 5000); }
function chBanHide(up){ var el = cbnEl(); clearTimeout(CBN.t); if(!el || el.hidden) return;
  var i = $("cbnIn"); if(i && document.activeElement===i) try { i.blur(); } catch(e){}
  CBN.open = false; CBN.drag = null; el.style.transition = ""; el.style.transform = ""; el.classList.add("cbn-out");
  setTimeout(function(){ if(!el.classList.contains("cbn-out")) return; el.hidden = true; el.classList.remove("cbn-out", "open"); el.innerHTML = ""; CBN.cid = ""; }, 260); }
function chBanOpen(){ var el = cbnEl(); if(!el || el.hidden) return; CBN.open = true; el.classList.add("open"); cbnTimer(); }
function cbnUpd(){ var i = $("cbnIn"), b = cbnEl() && cbnEl().querySelector(".cbn-snd"); if(b) b.disabled = !(i && i.value.trim()); }
// Chat öffnen; bei Reaktion/Stimme an die betreffende Nachricht springen
function cbnOpen(cid, mid){ if(cid) openChPage(cid, mid ? function(){ setTimeout(function(){ chReJump(mid); }, 120); } : null); }
function cbnGo(){ var cid = CBN.cid, mid = CBN.mid; chBan2Hide(); chBanHide(); cbnOpen(cid, mid); }
function cbnGo2(){ var cid = CBN.cid2, mid = CBN.mid2; chBan2Hide(); chBanHide(); cbnOpen(cid, mid); }
/* Reaktionen und Stimmen ändern nur die Nachricht (msgs/…), nicht das Chat-Dokument, das alle beobachten. Daher schreibt die reagierende
   Person zusätzlich ev = {k:"rx"|"pv", from, to (Verfasser/in der Nachricht), at, mid, e (Emoji) | t (Ausschnitt/Frage), o (Antworten)}
   ins Chat-Dokument; die Regeln erlauben Mitgliedern dieses Feld bereits. Nur „to“ bekommt den Hinweis – wie bei WhatsApp.
   Stumm geschaltete Chats und „Mitteilungen › Chat aus“: kein Hinweis. */
var CHEVT = {};
function chEvSnip(m){ var t = m.t || (m.poll && m.poll.q) || (m.photo || m.al ? "Foto" : m.place ? (m.place.n || "Ort") : m.vo ? "Sprachnachricht" : ""); return String(t).replace(/\s+/g, " ").slice(0, 80); }
function chEvSend(cid, ev){ var me = acct.user && acct.user.uid; if(!me || !fbDb || !cid) return; ev.from = me; ev.at = Date.now();
  try { var p = fbDb.collection("chats").doc(cid).update({ev:ev}); if(p && p.catch) p.catch(function(){}); } catch(e){} }
function chEvSeen(cid, c, me){ var E = c && c.ev; if(!E || !E.at || E.to!==me || E.from===me || E.at < chStart || (CHEVT[cid]||0) >= E.at) return; CHEVT[cid] = E.at;
  if(chPage && chOpen===cid) return; if(chMuted(c) || !ntOn("chat")) return;
  setTimeout(function(){ chBanShow(cid, CH.byId[cid] || Object.assign({id:cid}, c), {from:E.from, at:E.at, ev:E}); }, 200); }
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
function cbnVV(){ var vv = window.visualViewport, t = (vv ? Math.max(0, vv.offsetTop) : 0)+"px"; [cbnEl(), cbnEl2()].forEach(function(el){ if(el) el.style.setProperty("--cbn-vt", t); }); }
if(window.visualViewport){ ["resize", "scroll"].forEach(function(n){ window.visualViewport.addEventListener(n, function(){ var el = cbnEl(), e2 = cbnEl2(); if((el && !el.hidden) || (e2 && !e2.hidden)) cbnVV(); }); }); }
/* Gesten: folgt dem Finger; nach oben = schließen, nach unten = aufklappen (nur Schnellantwort-Banner), kurzes Tippen = Chat öffnen */
(function(){
  document.addEventListener("pointerdown", function(e){ var b = e.target && e.target.closest && e.target.closest("#chBan, #chBan2"); if(!b || b.hidden) return;
    if(e.target.closest("#cbnIn, .cbn-snd")) return; var two = b.id==="chBan2";
    CBN.drag = {el:b, two:two, y:e.clientY, x:e.clientX, t:Date.now(), dy:0, mv:false, id:e.pointerId}; clearTimeout(two ? CBN.t2 : CBN.t); }, true);
  document.addEventListener("pointermove", function(e){ var d = CBN.drag; if(!d || e.pointerId!==d.id) return; var b = d.el;
    d.dy = e.clientY - d.y; if(!d.mv && Math.abs(d.dy) < 8 && Math.abs(e.clientX - d.x) < 8) return; d.mv = true;
    b.style.transition = "none"; b.style.transform = "translateY("+(d.dy < 0 ? d.dy : Math.min(40, d.dy*0.35))+"px)";
    if(!d.two && d.dy > 36 && !CBN.open) chBanOpen(); }, true);
  function end(e){ var d = CBN.drag; if(!d) return; var b = d.el; CBN.drag = null; b.style.transition = ""; b.style.transform = "";
    var re = function(){ if(d.two){ clearTimeout(CBN.t2); CBN.t2 = setTimeout(chBan2Hide, 5000); } else cbnTimer(); };
    if(!d.mv){ if(e.type==="pointerup"){ if(d.two) cbnGo2(); else cbnGo(); } else re(); return; }
    var v = d.dy / Math.max(1, Date.now() - d.t);
    if(d.dy < -30 || v < -0.5){ if(d.two) chBan2Hide(); else chBanHide(true); return; }
    if(!d.two && d.dy > 36 && !CBN.open) chBanOpen();
    re(); }
  document.addEventListener("pointerup", end, true); document.addEventListener("pointercancel", end, true);
  document.addEventListener("input", function(e){ if(e.target && e.target.id==="cbnIn"){ cbnUpd(); cbnTimer(); } }, true);
  document.addEventListener("keydown", function(e){ if(e.target && e.target.id==="cbnIn" && e.key==="Enter" && !e.isComposing){ e.preventDefault(); chBanSend(); } }, true);
})();
