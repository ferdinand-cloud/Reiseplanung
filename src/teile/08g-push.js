/* ---------- Push-Mitteilungen auf dem Sperrbildschirm (Ferdinand 08.12.2026) ----------
   Web-Push für die App auf dem Home-Bildschirm (iPhone ab iOS 16.4, im Safari-Tab nicht möglich). Kein Firebase-Messaging-SDK:
   Standard-Web-Push mit VAPID; der Server (functions/index.js, pushChat) schickt bei jeder neuen Chat-Nachricht.
   Daten (Regeln (15), nur die Person selbst):
   - push/{uid} = {off:{chat, reise, tag, friend, cmt, like, trip, plan: bool}, pv:"text"|"name", at}  → Chat-/Reise-Mitteilungen aus / Sperrbildschirm ohne Nachrichtentext
   - push/{uid}/subs/{sid} = {ep, k:{p256dh, auth}, at, ua} → ein Eintrag je Gerät (sid aus der Adresse des Abos)
   Öffentlicher Schlüssel in config/push.vapid (legt die GitHub Action an). Fehlt er: Zeile „noch nicht verfügbar“.
   Abmelden/Konto löschen entfernt das Gerät, damit an einem geteilten iPhone keine fremden Nachrichten ankommen.
   Sicherheitsprüfung: analyse-reifegrad/push-sicherheit-pruefung.md (Projektdateien). */
var PUSH = {vapid:"", cfg:false, busy:false, on:false, sid:""};
function pushKann(){ return "serviceWorker" in navigator && "PushManager" in window && "Notification" in window; }
// iPhone/iPad im Safari-Tab: Push erst nach „Zum Home-Bildschirm“
function pushBrauchtHome(){ var ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform==="MacIntel" && navigator.maxTouchPoints > 1);
  var sa = navigator.standalone===true || (window.matchMedia && matchMedia("(display-mode: standalone)").matches); return ios && !sa; }
function pushPv(){ return lsGet("rp-pushpv")==="name" ? "name" : "text"; }
function pushRef(){ return fbDb.collection("push").doc(acct.user.uid); }
// Kennung je Gerät aus der Abo-Adresse (kurz, ohne Sonderzeichen)
function pushSid(ep){ var h1 = 5381, h2 = 52711; for(var i = 0; i < ep.length; i++){ var c = ep.charCodeAt(i); h1 = (h1 * 33) ^ c; h2 = (h2 * 33) ^ c; }
  return "d"+(h1 >>> 0).toString(36)+(h2 >>> 0).toString(36); }
function pushKey(b64){ var p = (b64 + "===".slice((b64.length + 3) % 4)).replace(/-/g, "+").replace(/_/g, "/"), r = atob(p), a = new Uint8Array(r.length);
  for(var i = 0; i < r.length; i++) a[i] = r.charCodeAt(i); return a; }
function pushB64(buf){ var s = "", a = new Uint8Array(buf); for(var i = 0; i < a.length; i++) s += String.fromCharCode(a[i]); return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
function pushCfgLoad(){ if(!fbDb || !acct.user) return Promise.resolve();
  var pr; try { pr = fbDb.collection("config").doc("push").get(); } catch(e){ pr = Promise.reject(e); }
  return Promise.resolve(pr).then(function(d){ var v = d && d.exists && d.data(); PUSH.vapid = v && v.on!==false && typeof v.vapid==="string" ? v.vapid : ""; PUSH.cfg = true; }, function(){ PUSH.cfg = true; }); }
function pushReg(){ return navigator.serviceWorker.ready; }
// Abo in Firestore schreiben (auch beim Start: Adresse kann sich ändern)
function pushSave(sub){ var j = sub.toJSON ? sub.toJSON() : {}, ep = sub.endpoint, k = j.keys || {};
  if(!k.p256dh && sub.getKey){ k = {p256dh:pushB64(sub.getKey("p256dh")), auth:pushB64(sub.getKey("auth"))}; }
  var sid = pushSid(ep), old = lsGet("rp-pushsid"), b = fbDb.batch();
  b.set(pushRef(), {off:{chat:!ntPushOn("chat")}, pv:pushPv(), at:Date.now()}, {merge:true});
  b.set(pushRef().collection("subs").doc(sid), {ep:ep, k:{p256dh:k.p256dh, auth:k.auth}, at:Date.now(), ua:String(navigator.userAgent).slice(0, 200)});
  if(old && old!==sid) b.delete(pushRef().collection("subs").doc(old));
  return b.commit().then(function(){ pushReiseSave(); lsSet("rp-pushsid", sid); lsSet("rp-pushuid", acct.user.uid); PUSH.sid = sid; PUSH.on = true; PUSHAKT.last = -1; pushAktBeat(); }); }
// nach der Anmeldung: vorhandenes Abo auffrischen; gehörte es einem anderen Konto, nicht übernehmen
function pushStart(){ if(!acct.user || !fbDb) return; pushCfgLoad().then(function(){
  if(!pushKann() || !PUSH.vapid || Notification.permission!=="granted") { PUSH.on = false; refreshPushRows(); return; }
  var r0; return pushReg().then(function(r){ r0 = r; return r.pushManager.getSubscription(); }).then(function(sub){
    // iOS löscht ein Abo still (z. B. nach 3 „stillen“ Pushes) und meldet das nie (kein pushsubscriptionchange) →
    // bei jedem Start prüfen; war Push an diesem Gerät an und ist die Erlaubnis noch da, still neu anmelden.
    if(!sub){ if(lsGet("rp-pushsid") && lsGet("rp-pushuid")===acct.user.uid) return r0.pushManager.subscribe({userVisibleOnly:true, applicationServerKey:pushKey(PUSH.vapid)}).then(pushSave, function(){ PUSH.on = false; });
      PUSH.on = false; return; }
    if(lsGet("rp-pushuid") && lsGet("rp-pushuid")!==acct.user.uid){ PUSH.on = false; return sub.unsubscribe(); }
    return pushSave(sub); }).catch(function(){}).then(refreshPushRows); }); }
function pushEin(){
  if(PUSH.busy || !acct.user) return;
  if(!pushKann()){ toast("Dieses Gerät kann keine Push-Mitteilungen", false); return; }
  if(pushBrauchtHome()){ toast("Erst über Teilen › „Zum Home-Bildschirm“ hinzufügen und die App von dort öffnen", false); return; }
  if(!PUSH.vapid){ toast("Push ist noch nicht verfügbar", false); return; }
  PUSH.busy = true; refreshPushRows();
  // Frage muss direkt auf den Tipp folgen (iOS), daher vor allem anderen
  Promise.resolve(Notification.requestPermission()).then(function(p){
    if(p!=="granted") throw new Error(p==="denied" ? "denied" : "dismissed");
    return pushReg(); }).then(function(r){
    return r.pushManager.getSubscription().then(function(s){ return s || r.pushManager.subscribe({userVisibleOnly:true, applicationServerKey:pushKey(PUSH.vapid)}); }); })
  .then(pushSave).then(function(){ toast("Push-Mitteilungen an", false); }, function(e){
    var m = e && e.message; toast(m==="denied" ? "Mitteilungen sind blockiert – in den iPhone-Einstellungen › Mitteilungen erlauben" : m==="dismissed" ? "Nicht erlaubt" : (e && e.code)==="permission-denied" ? "Push ist noch nicht freigeschaltet (Firestore-Regeln)" : "Push konnte nicht eingeschaltet werden", false); })
  .then(function(){ PUSH.busy = false; refreshPushRows(); });
}
// Gerät abmelden (Schalter aus, Abmelden, Konto löschen); Firestore zuerst, solange die Anmeldung noch gilt
function pushAus(){ var sid = lsGet("rp-pushsid"); if(PUSH.on) pushAktWrite(0); clearInterval(PUSHAKT.tm); PUSHAKT.tm = 0; PUSH.on = false;
  var del = acct.user && fbDb && sid ? pushRef().collection("subs").doc(sid).delete().catch(function(){}) : Promise.resolve();
  var un = pushKann() && navigator.serviceWorker.controller ? pushReg().then(function(r){ return r.pushManager.getSubscription(); }).then(function(s){ return s && s.unsubscribe(); }).catch(function(){}) : Promise.resolve();
  return Promise.all([del, un]).then(function(){ lsSet("rp-pushsid", ""); lsSet("rp-pushuid", ""); refreshPushRows(); }); }
// höchstens 3 s auf das Abmelden des Geräts warten, dann trotzdem weiter
function pushAusDann(fn){ authAbsicht(); var done = false, go = function(){ if(!done){ done = true; fn(); } }; pushAppBadge(0); pushBadgeSw([]); pushAus().then(go, go); setTimeout(go, 3000); }
// Konto löschen: alle Geräte und Einstellungen
function pushAllesWeg(uid){ if(!fbDb) return Promise.resolve(); var r = fbDb.collection("push").doc(uid);
  return r.collection("subs").get().then(function(qs){ return Promise.all(qs.docs.map(function(d){ return d.ref.delete(); })); }).then(function(){ return r.delete(); }).catch(function(){}).then(function(){ return pushAus(); }); }
// Einstellungen, die der Server braucht (Chat-Mitteilungen aus, Vorschau)
function pushPrefSave(){ if(!PUSH.on || !acct.user || !fbDb) return; pushRef().set({off:{chat:!ntPushOn("chat")}, pv:pushPv(), at:Date.now()}, {merge:true}).catch(function(){}); pushReiseSave(); }
// Reisen, denen du folgst (Regeln (18)): eigener Schreibvorgang, damit ältere Regeln den Chat-Teil nicht mit ablehnen
function pushReiseSave(){ if(!acct.user || !fbDb) return; try { pushRef().set({off:{reise:!ntPushOn("reise")}}, {merge:true}).catch(function(){}); } catch(e){} pushTagSave(); }
// Markierungen (Regeln (19)): ebenfalls eigener Schreibvorgang
function pushTagSave(){ if(!acct.user || !fbDb) return; try { pushRef().set({off:{tag:!ntPushOn("tag")}}, {merge:true}).catch(function(){}); } catch(e){} pushFriendSave(); }
// Freundschaften (Regeln (20)): ebenfalls eigener Schreibvorgang
function pushFriendSave(){ if(!acct.user || !fbDb) return; try { pushRef().set({off:{friend:!ntPushOn("friend")}}, {merge:true}).catch(function(){}); } catch(e){} pushArtSave(); }
// Kommentare, Gefällt mir, Reisen, Reisepläne und Tipps (Regeln (21), Ferdinand 11.12.2026 „Alle vier ergänzen“): eigener Schreibvorgang wie oben
function pushArtSave(){ if(!acct.user || !fbDb) return; try { pushRef().set({off:{cmt:!ntPushOn("cmt"), like:!ntPushOn("like"), trip:!ntPushOn("trip"), plan:!ntPushOn("plan")}}, {merge:true}).catch(function(){}); } catch(e){} }
function pushSetPv(v){ lsSet("rp-pushpv", v==="name" ? "name" : "text"); pushPrefSave(); refreshPushRows(); }
/* Einstellungen › Mitteilungen (Entwurf B, Ferdinand 10.12.2026): oben Hauptschalter „Push-Mitteilungen“ (fragt beim Einschalten
   die iPhone-Erlaubnis) und „Auf dem Sperrbildschirm“ = was dort steht (Mit Text / Nur Name; ob iOS überhaupt auf dem Sperrbildschirm
   zeigt, entscheiden die iPhone-Einstellungen). Darunter EINE Liste aller Arten mit Haken „App“ und „Push“ (ntKindsHTML). */
function pushRowsHTML(){
  var st, on = pushAn(), geht = pushKann() && !pushBrauchtHome();
  if(!pushKann()) st = "Auf diesem Gerät nicht möglich";
  else if(pushBrauchtHome()) st = "Erst über Teilen › „Zum Home-Bildschirm“ hinzufügen";
  else if(PUSH.cfg && !PUSH.vapid) return "<div class=\"ag-grp\" id=\"pushRows\">"+accSoon("bell", "Push-Mitteilungen", "Auf dem Sperrbildschirm, auch wenn die App zu ist")+"</div>";
  else if(Notification.permission==="denied") st = "Blockiert – in den iPhone-Einstellungen erlauben";
  else st = on ? "Auch wenn Yovamo geschlossen ist" : "Aus – das iPhone fragt beim Einschalten einmal";
  var h = "<div class=\"ag-grp\" id=\"pushRows\"><button type=\"button\" class=\"ag-row\" data-act=\"pushset\" role=\"switch\" aria-checked=\""+on+"\""+(PUSH.busy ? " aria-busy=\"true\"" : "")+"><span class=\"ag-ic\">"+ic("bell")+"</span><span><b>Push-Mitteilungen</b><small>"+esc(st)+"</small></span><em class=\"sw-mini"+(on?" on":"")+"\"></em></button>";
  if(geht) h += "<div class=\"ag-row ag-theme"+(on ? "" : " ag-dis")+"\" id=\"pushPv\"><span class=\"ag-ic\">"+ic("lock")+"</span><span><b>Auf dem Sperrbildschirm</b></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Auf dem Sperrbildschirm\">"+[["text","Mit Text"],["name","Nur Name"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"pushpv\" data-v=\""+o[0]+"\" aria-checked=\""+(pushPv()===o[0])+"\""+(on ? "" : " disabled")+">"+o[1]+"</button>"; }).join("")+"</span></div>";
  return h+"</div>";
}
function pushAn(){ return PUSH.on && pushKann() && Notification.permission==="granted"; }
// Liste „Was du bekommst“ (Ferdinand 11.12.2026, Entwurf C2): in der Liste nichts zum Umschalten (versehentliche Tipps beim Scrollen),
// rechts nur zwei Symbole als Stand (Handy = Hinweis in der App, Glocke = Push; blau = an, grau durchgestrichen = aus, leer = gibt es nicht).
// Tipp auf die Zeile öffnet je Art einen Bereich von unten (#ntkPop) mit zwei Schaltern und einer wischbaren Vorschau beider Arten.
var NTEX = {chat:["Hannah", "Wann treffen wir uns morgen?"], cmt:["Hannah hat dich erwähnt", "„Schau mal, der Blick vom Hotel!“"], like:["Hannah gefällt dein Foto", "In „Rom“"],
  friend:["Freundschaftsanfrage", "Hannah möchte mit dir befreundet sein"], trip:["Hannah lädt dich ein", "Zur Reise „Rom“"], plan:["Hannah fährt nach Lissabon", "Hast du Tipps?"],
  tag:["Hannah hat dich markiert", "Du bist auf einem Foto · Rom"], reise:["Hannah ist losgereist", "Rom · 5 Tage"]};
var NTINC = {cmt:"Erwähnungen, Antworten, Kommentare zu deinem Foto und Kommentare in deinen Reisen.", like:"Herzen für dein Foto oder deinen Kommentar.",
  trip:"Einladungen, neue Mitreisende und Beobachter, Anfragen zum Mitverfolgen.", plan:"Angekündigte Reisen von Freunden und Tipps für deine Reisen."};
function ntSym(k){ var s = function(on, n){ return "<i class=\"nt-s"+(on ? " on" : "")+"\">"+ic(n)+"</i>"; };
  return "<span class=\"nt-sym\" aria-hidden=\"true\">"+(NTNOAPP[k] ? "<i class=\"nt-s nt-0\"></i>" : s(ntOn(k), "phone"))+(NTPK[k] ? s(ntPushOn(k) && pushAn(), "bell") : "<i class=\"nt-s nt-0\"></i>")+"</span>"; }
function ntStand(k){ var a = !NTNOAPP[k] && ntOn(k), p = !!NTPK[k] && ntPushOn(k) && pushAn(); return a && p ? "In der App und als Push" : a ? "Nur in der App" : p ? "Als Push" : "Aus"; }
function ntKindsHTML(){
  return "<div class=\"ag-grp\" id=\"ntKinds\">"+NTK.map(function(k){
    return "<button type=\"button\" class=\"ag-row ag-nav nt-k\" data-act=\"ntkopen\" data-k=\""+k[0]+"\" aria-label=\""+esc(k[2]+": "+ntStand(k[0]))+"\"><span class=\"ag-ic\">"+ic(k[1])+"</span><span><b>"+esc(k[2])+"</b></span>"+ntSym(k[0])+"<em class=\"chev\">›</em></button>"; }).join("")+"</div>";
}
var NTKP = null;
function ntkOpen(k){ if(!NTK.some(function(x){ return x[0]===k; })) return; NTKP = {k:k, i:0}; ntkRender(); }
function ntkClose(){ NTKP = null; var el = $("ntkPop"); if(el) el.hidden = true; }
function ntkRender(){ if(!NTKP) return;
  var k = NTKP.k, K = NTK.filter(function(x){ return x[0]===k; })[0], ex = NTEX[k] || [K[2], ""], pOk = pushAn(), el = buPop("ntkPop", ntkClose);
  var sw = function(act, on, ico, t, sub, dis){ return "<button type=\"button\" class=\"ag-row"+(dis ? " ag-dis" : "")+"\" data-act=\""+act+"\" data-k=\""+k+"\" role=\"switch\" aria-checked=\""+on+"\"><span class=\"ag-ic\">"+ic(ico)+"</span><span><b>"+t+"</b><small>"+sub+"</small></span><em class=\"sw-mini"+(on ? " on" : "")+"\"></em></button>"; };
  var rows = (NTNOAPP[k] ? "" : sw("ntgrp", ntOn(k), "phone", "Hinweis in der App", "Oben, solange Yovamo offen ist"))+
    sw("ntpush", ntPushOn(k) && pOk, "bell", "Push aufs iPhone", pOk ? "Auch wenn die App geschlossen ist" : "Erst „Push-Mitteilungen“ oben einschalten", !pOk);
  var vApp = "<div class=\"ntk-v\"><div class=\"ntk-vl\">"+ic("phone")+" In der App</div><div class=\"ntk-app\"><div class=\"ntk-ban\"><span class=\"ntk-av\">L</span><span class=\"ntk-t\"><b>"+esc(ex[0])+"</b><p>"+esc(ex[1])+"</p></span></div><i></i><i class=\"s\"></i></div></div>";
  var vPush = "<div class=\"ntk-v\"><div class=\"ntk-vl\">"+ic("bell")+" Push aufs iPhone</div><div class=\"ntk-lock\"><div class=\"ntk-z\">Sperrbildschirm</div><div class=\"ntk-note\"><img src=\"icons/icon-192.png\" alt=\"\"><span class=\"ntk-t\"><span><b>"+esc(ex[0])+"</b><time>jetzt</time></span><p>"+esc(ex[1])+"</p></span></div></div></div>";
  var two = !NTNOAPP[k], vs = el.querySelector(".ntk-vs"), sl = vs && !el.hidden ? vs.scrollLeft : 0;
  buShow(el, "<div class=\"pop-card ntk-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(K[2])+"\">"+buHead(esc(K[2]), "data-act=\"ntkx\"")+
    "<div class=\"ag-grp ntk-sw\">"+rows+"</div><div class=\"ntk-lbl\">So sieht es aus</div>"+
    "<div class=\"ntk-vs"+(two ? "" : " one")+"\">"+(two ? vApp : "")+vPush+"</div>"+(two ? "<div class=\"ntk-dots\" aria-hidden=\"true\"><i class=\"on\"></i><i></i></div>" : "")+
    "<p class=\"ntk-inc\">"+esc(NTINC[k] || K[3])+"</p></div>");
  vs = el.querySelector(".ntk-vs"); if(vs){ vs.scrollLeft = sl; ntkDots(vs); vs.addEventListener("scroll", function(){ ntkDots(vs); }, {passive:true}); }
}
function ntkDots(vs){ var d = vs.parentNode.querySelectorAll(".ntk-dots i"); if(!d.length) return; var i = vs.scrollLeft > (vs.scrollWidth - vs.clientWidth) / 2 ? 1 : 0; d.forEach(function(x, j){ x.classList.toggle("on", j===i); }); }
// nach jeder Änderung: Bereich neu zeichnen (fährt nicht neu ein) und Symbole in der Liste angleichen
function ntkSync(){ if(NTKP && $("ntkPop") && !$("ntkPop").hidden) ntkRender(); var L = $("ntKinds"); if(L) L.outerHTML = ntKindsHTML(); }
function refreshPushRows(){ var el = $("pushRows"); if(!el) return; var fn = el.nextElementSibling; if(fn && fn.classList.contains("ag-fn")) fn.remove();
  el.outerHTML = pushRowsHTML(); el = $("pushRows"); if(el && el.closest(".ag-pg") && typeof accTidyGrp==="function") accTidyGrp(el, "s-mitt");   // Einstellungen Entwurf A: Erklärung als Fußnote
  ntkSync(); }
/* Tipp auf eine Mitteilung: der Service Worker meldet die Unterhaltung (offene App) oder öffnet …/?chat=ID */
function pushOpenChat(cid){ if(!/^[A-Za-z0-9_-]{1,80}$/.test(String(cid || ""))) return; var n = 0; AUTHZIEL.cid = cid;
  (function tryOpen(){ if(AUTHZIEL.cid!==cid) return; if(acct.user && typeof CH!=="undefined" && CH.got && CH.byId[cid]){ AUTHZIEL.cid = ""; openChPage(cid); return; } if(++n < 120) setTimeout(tryOpen, 250); else AUTHZIEL.cid = ""; })(); }
if("serviceWorker" in navigator) navigator.serviceWorker.addEventListener("message", function(e){ var d = e.data; if(d && d.rpPush && d.rpPush.cid) pushTapOpen({cid:d.rpPush.cid}); });
(function(){ var m = /[?&]chat=([A-Za-z0-9_-]{1,80})/.exec(location.search); if(!m) return;
  try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])chat=[^&#]*&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){}
  authLog("Start mit Chat aus Mitteilung"+(AUTHN.neu ? " (nach Neuladen)" : "")); pushOpenChat(m[1]); })();
/* ---------- Mitteilungen wegräumen + keine Push-Mitteilung, solange die App offen ist (Ferdinand 09.12.2026) ----------
   Recherche (Projektdatei push-mitteilungen/ios-regeln.md, Abschnitt „Offen und gelesen“):
   - Unterdrücken kann nur der SERVER: Der Service Worker muss auf iOS jeden Push anzeigen (sonst Abo weg nach 3 stillen Pushes).
     Bewährt (z. B. Slack, fleetyards #5518): Push zurückhalten, solange die Person die App aktiv nutzt. Die App setzt dazu
     push/{uid}.akt = Zeitpunkt (Lebenszeichen alle 40 s, solange sichtbar; 0 beim Verlassen); der Server schickt nicht, wenn akt
     jünger als 60 s ist. In der offenen App erscheint stattdessen der eigene Hinweis (Glas-Banner).
   - Wegräumen: Web-Push kann eine zugestellte Mitteilung nicht zurückholen; WebKit ignoriert tag beim Ersetzen und lehnt close()
     für Mitteilungen jünger als 30 s ab (WebKit 309940). Bewährt (your-attention #239, seance #131): beim Lesen/Öffnen per
     getNotifications() alle Mitteilungen gelesener Chats schließen und nach 31 s noch einmal nachfassen. */
var PUSHAKT = {tm:0, last:-1};
function pushAktWrite(t){ if(!PUSH.on || !acct.user || !fbDb) return; if(t===PUSHAKT.last && t===0) return; PUSHAKT.last = t;
  try { var p = pushRef().set({akt:t}, {merge:true}); if(p && p.catch) p.catch(function(){}); } catch(e){} }
function pushAktBeat(){ clearInterval(PUSHAKT.tm); PUSHAKT.tm = 0; if(!PUSH.on || !acct.user) return;
  if(document.visibilityState==="hidden"){ pushAktWrite(0); return; }
  pushAktWrite(Date.now()); PUSHAKT.tm = setInterval(function(){ if(!PUSH.on || !acct.user || document.visibilityState==="hidden"){ clearInterval(PUSHAKT.tm); PUSHAKT.tm = 0; return; } pushAktWrite(Date.now()); }, 40000); }
/* Tipp auf eine Mitteilung, während die App im Hintergrund läuft (Fehler 10.12.2026): iOS holt die App dann nur nach vorn, ohne
   notificationclick oder navigate (bekannter iOS-Fehler). Der Service Worker merkt sich jede gezeigte Mitteilung (sw.js pushMerken);
   beim Zurückkommen gilt: seit dem Verlassen gezeigt + jetzt nicht mehr in der Mitteilungszentrale + kein anderer Hinweis desselben
   Chats mehr da + Chat noch ungelesen = angetippt → Chat (bzw. Ziel) öffnen. Erst danach räumt pushSweep auf. */
var PUSHTAP = {weg:Date.now(), last:"", lt:0};
function pushTapOpen(x){ var k = x.cid || x.go || ""; if(!k || (k===PUSHTAP.last && Date.now() - PUSHTAP.lt < 4000)) return; PUSHTAP.last = k; PUSHTAP.lt = Date.now();
  authLog("Tipp auf Mitteilung erkannt ("+(acct.user ? "angemeldet" : "NICHT angemeldet")+")");
  if(x.cid) pushOpenChat(x.cid); else pushGoUrl(x.go); }
function pushTapCheck(seit){ if(!pushSwda() || !("caches" in window)) return Promise.resolve(null);
  var L0 = null;
  return caches.open("reiseplan-badge").then(function(c){ return c.match("./__pushoffen"); }).then(function(r){ return r ? r.json() : []; }).then(function(L){
    L0 = (Array.isArray(L) ? L : []).filter(function(x){ return x && x.tag && x.t >= seit; }); if(!L0.length) return null;
    return Promise.race([pushReg().then(function(r){ return r.getNotifications ? r.getNotifications() : null; }), new Promise(function(r){ setTimeout(function(){ r(null); }, 1500); })]);
  }).then(function(N){ if(!N || !L0 || !L0.length) return null;
    var da = {}, dc = {}; N.forEach(function(n){ da[n.tag] = 1; var c = pushNtCid(n); if(c) dc[c] = 1; });
    var tap = L0.filter(function(x){ if(da[x.tag]) return false; if(x.cid){ if(dc[x.cid]) return false;
      if(typeof CH!=="undefined" && CH.got && CH.byId[x.cid] && !chUnread(CH.byId[x.cid])) return false; } return true; });
    var x = tap.length ? tap[tap.length - 1] : null; if(x) pushTapOpen(x); return x;
  }).catch(function(){ return null; }); }
/* Ziele aus Mitteilungen ohne Chat bei offener App ({rpPush:{go}}): Markierungen (?mitmir=1), Freundschaften (?freunde=1),
   Einladungen/Ankündigungen/Tipps (?mitteilungen=1 → Mitteilungen im Profil); Reisen (?reise=) in 19c */
function pushGoUrl(u){ u = String(u || ""); if(ntZielUrl(u)) return true; if(/[?&]mitmir=1/.test(u)){ if(typeof tgOpenMit==="function") tgOpenMit(); return true; }
  if(/[?&]mitteilungen=1/.test(u)){ ntOpenLink(); return true; }
  if(/[?&]freunde=1/.test(u)){ frOpenReq(); return true; } return typeof obsGoUrl==="function" ? obsGoUrl(u) : false; }
function frOpenReq(){ var n = 0; (function f(){ if(acct.user && typeof FRREADY!=="undefined" && FRREADY){ frShow(FR.inc.length ? "req" : "fol"); return; } if(++n < 120) setTimeout(f, 250); })(); }
if("serviceWorker" in navigator) navigator.serviceWorker.addEventListener("message", function(e){ var d = e.data; if(d && d.rpPush && typeof d.rpPush.go==="string" && !/[?&]reise=/.test(d.rpPush.go)) pushGoUrl(d.rpPush.go); });
/* Tipp auf eine Push-Mitteilung öffnet den Inhalt selbst (Ferdinand 18.12.2026), Ziel vom Server (functions/lib/mitteilung-logik.js ziel):
   ?story= eigene Story · ?markiert= Foto/Story mit dir (tagIn) · ?ankuendigung= Ankündigung (planIn) · ?tipp= Tipps zu meiner Ankündigung
   · ?anfrage= Reise mit Beobachter-Anfrage · ?einladungen=1 Reisen › Anfragen. Die Daten kommen nach dem Start erst an:
   höchstens 30 s warten, dann (Inhalt weg) Hinweis und die Mitteilungen öffnen. Die passende Mitteilung gilt als gelesen. */
var NTZ_RE = /[?&](story|markiert|ankuendigung|tipp|anfrage|einladungen)=([A-Za-z0-9_-]{1,120})/;
function ntZielUrl(u){ var m = NTZ_RE.exec(String(u || "")); if(!m) return false; ntZiel(m[1], m[2]); return true; }
function ntZiel(k, v){ var n = 0; (function f(){ var r = ntZielJetzt(k, v, n >= 120); if(r || ++n > 120) return; setTimeout(f, 250); })(); }
function ntZielGelesen(fn){ if(typeof NT==="undefined" || !ntUid) return; var w = false; NT.items.forEach(function(x){ if(!x.read && fn(x)){ x.read = true; w = true; } }); if(w){ ntSave(); ntRefresh(); } }
function ntZielJetzt(k, v, last){
  if(!acct.user || !ntUid) return false;
  var weg = function(msg){ toast(msg, false); openNtPage(); return true; };
  if(k==="einladungen"){ closeMenus(); accView = "trips"; tripsTab = "req"; openSettings(); ntZielGelesen(function(x){ return x.type==="invite"; }); return true; }
  if(k==="story"){ if(typeof stOwnGet==="function" && stOwnGet(v)){ closeNtPage(); stOpen(acct.user.uid, v); ntZielGelesen(function(x){ return x.st===v; }); return true; }
    return last ? weg("Diese Story ist nicht mehr da") : false; }
  if(k==="markiert"){ if(typeof TGIN==="undefined" || !TGIN.ok) return last ? weg("Das Foto ist nicht mehr verfügbar.") : false;
    ntZielGelesen(function(x){ return x.type==="tag" && x.key===v; });
    if(TGIN.L.some(function(x){ return x.id===v; })) tgView(v); else tgOpenMit(); return true; }
  if(k==="ankuendigung"){ if(typeof anIn==="function" && anIn(v)){ closeMenus(); closeSettings(); anShow(v); ntZielGelesen(function(x){ return x.type==="plan" && x.key===v; }); return true; }
    return last ? weg("Diese Ankündigung ist beendet") : false; }
  if(k==="tipp"){ if(typeof anGet==="function" && anGet(v)){ closeMenus(); closeSettings(); anTipsOpen(v); ntZielGelesen(function(x){ return x.type==="tip" && x.pid===v; }); return true; }
    return last ? weg("Diese Ankündigung gibt es nicht mehr") : false; }
  if(k==="anfrage"){ if(S.trips[v]){ closeMenus(); closeSettings(); closeNtPage(); shOpen(v); ntZielGelesen(function(x){ return x.type==="vreq" && x.trip===v; }); return true; }
    return last ? weg("Diese Reise ist nicht mehr verfügbar") : false; }
  return true; }
(function(){ var m = NTZ_RE.exec(location.search); if(!m) return;
  try { history.replaceState(null, "", location.pathname+location.search.replace(new RegExp("([?&])"+m[1]+"="+m[2]+"&?"), "$1").replace(/[?&]$/, "")+location.hash); } catch(e){}
  ntZiel(m[1], m[2]); })();
function ntOpenLink(){ var n = 0; (function f(){ if(acct.user && typeof openNtPage==="function" && ntUid){ openNtPage(); return; } if(++n < 120) setTimeout(f, 250); })(); }
(function(){ if(!/[?&]mitteilungen=1/.test(location.search)) return;
  try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])mitteilungen=1&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){}
  ntOpenLink(); })();
(function(){ if(!/[?&]freunde=1/.test(location.search)) return;
  try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])freunde=1&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){}
  frOpenReq(); })();
document.addEventListener("visibilitychange", function(){ pushAktBeat();
  if(document.visibilityState==="hidden"){ PUSHTAP.weg = Date.now(); return; }
  var seit = PUSHTAP.weg; pushTapCheck(seit).then(function(){ pushSweep(); }); });
window.addEventListener("pagehide", function(){ clearInterval(PUSHAKT.tm); PUSHAKT.tm = 0; pushAktWrite(0); });
// gehört die Mitteilung zu Chat cid? (tag „chat-ID-…“ bleibt auf iOS erhalten, data zur Sicherheit auch)
function pushNtCid(n){ var d = n && n.data, m = /^chat-([A-Za-z0-9_-]{1,80})-[a-z0-9]+$/.exec(String(n && n.tag || "")); return (d && d.cid) || (m ? m[1] : ""); }
// Mitteilungen schließen, deren Chat gelesen ist (cid: diesen Chat sicher schließen); nach 31 s nachfassen (iOS: close() erst ab 30 s)
var PUSHSW = 0;
function pushSwda(){ return pushKann() && !!navigator.serviceWorker.controller; }
function pushSweep(cid, nach){ if(!pushSwda()) return;
  pushReg().then(function(r){ return r.getNotifications ? r.getNotifications() : []; }).then(function(L){
    var rest = 0;
    (L || []).forEach(function(n){ var c = pushNtCid(n); if(!c) return;
      var weg = c===cid || (typeof CH!=="undefined" && CH.got && (!CH.byId[c] || !chUnread(CH.byId[c])));
      if(weg){ try { n.close(); } catch(e){} rest++; } });
    if(rest && !nach){ clearTimeout(PUSHSW); PUSHSW = setTimeout(function(){ pushSweep(cid, true); }, 31000); }
  }).catch(function(){}); }
function pushClear(cid){ pushSweep(cid); }
// Chat-Liste ändert sich oft (Tippen, Reaktionen) → höchstens alle 2 s aufräumen
var PUSHSS = 0;
function pushSweepSoon(){ if(PUSHSS) return; PUSHSS = setTimeout(function(){ PUSHSS = 0; if(document.visibilityState!=="hidden") pushSweep(); }, 2000); }
// Zahl am App-Symbol (Ferdinand 08.12.2026): ungelesene Chats, ohne stumme; aus chBadge() bei jeder Änderung der Chat-Liste.
// Nur Home-Bildschirm-App mit erlaubten Mitteilungen zeigt sie; sonst tut der Aufruf nichts.
var PUSHBADGE = -1, PUSHBSW = null;
// Liste ungelesener Chats an den Service Worker: ein Push zählt dort seinen Chat dazu statt neu zu zählen (sw.js pushBadge, Punkt 6, 09.12.2026)
function pushBadgeSw(ids){ var k = ids.slice().sort().join(","); if(k===PUSHBSW) return; PUSHBSW = k;
  try { if(!("serviceWorker" in navigator)) return; var m = {rpBadge:ids.slice(0, 500)}, c = navigator.serviceWorker.controller;
    if(c) c.postMessage(m); else navigator.serviceWorker.ready.then(function(r){ if(r.active) r.active.postMessage(m); }, function(){}); } catch(e){} }
function pushAppBadge(n){ n = Math.max(0, n|0); if(n===PUSHBADGE) return; PUSHBADGE = n;
  try { if(!navigator.setAppBadge) return; (n ? navigator.setAppBadge(n) : navigator.clearAppBadge()).catch(function(){}); } catch(e){} }
/* Diagnose Push (Fehler 10.12.2026: Push bei Apple angenommen, Zahl am Symbol stieg, aber keine Mitteilung sichtbar):
   „/push“ im Chat senden zeigt Zustand dieses Geräts (Erlaubnis, Abo, gespeicherte Kennung) und das Protokoll des
   Service Workers (sw.js pushLog: letzte 20 push-Ereignisse mit Weg und Fehlern). Text wird zusätzlich kopiert. */
function pushDiag(){
  var z = function(t){ var d = new Date(t), p = function(n){ return (n < 10 ? "0" : "")+n; }; return p(d.getDate())+"."+p(d.getMonth()+1)+". "+p(d.getHours())+":"+p(d.getMinutes())+":"+p(d.getSeconds()); };
  var L = ["Erlaubnis: "+(("Notification" in window) ? Notification.permission : "–")+" · Home-Bildschirm: "+(pushBrauchtHome() ? "nein" : "ja")+" · Schalter: "+(PUSH.on ? "an" : "aus")+" · Schlüssel: "+(PUSH.vapid ? "da" : "fehlt"),
           "Gespeicherte Kennung: "+(lsGet("rp-pushsid") || "–")];
  var sw = pushKann() && navigator.serviceWorker.controller;
  L.push("Service Worker: "+(sw ? "aktiv" : "keiner"));
  // ohne aktiven Service Worker wird navigator.serviceWorker.ready nie fertig → höchstens 1,5 s warten
  var abo = !pushKann() ? Promise.resolve(null) : Promise.race([pushReg().then(function(r){ return r.pushManager.getSubscription(); }).catch(function(){ return null; }), new Promise(function(r){ setTimeout(function(){ r(null); }, 1500); })]);
  var log = !window.caches ? Promise.resolve([]) : caches.open("reiseplan-badge").then(function(c){ return c.match("./__pushlog"); }).then(function(r){ return r ? r.json() : []; }).catch(function(){ return []; });
  var fertig = false, zeigen = function(abo, P){ if(fertig) return; fertig = true;
    L.push("Abo: "+(abo ? String(abo.endpoint).split("/")[2]+" · Kennung "+pushSid(abo.endpoint)+(pushSid(abo.endpoint)===lsGet("rp-pushsid") ? " (gleich)" : " (ANDERS)") : "keins"));
    L.push(""); L.push("Letzte Push-Ereignisse auf diesem Gerät:");
    (Array.isArray(P) ? P : []).slice().reverse().forEach(function(e){ L.push(z(e.t)+" "+(e.v || "")+" chat "+(e.cid || "–")+" · decl "+(e.dn ? 1 : 0)+" data "+(e.dd ? 1 : 0)+" · vor "+(e.vor==null ? "?" : e.vor)+" alt "+(e.alt==null ? "?" : e.alt)+" nach "+(e.nach==null ? "?" : e.nach)+" · "+(e.weg || []).join(" · ")); });
    if(!P || !P.length) L.push("noch keins (seit v1044)");
    L.push(""); L.push("Anmeldung auf diesem Gerät (seit v1116):"); L.push(lsGet("rp-authlog") || "nichts Auffälliges");
    var el = document.createElement("div"); el.className = "bdgdiag"; el.id = "pushDiag"; el.setAttribute("role", "dialog");
    el.innerHTML = "<pre>"+esc(L.join("\n"))+"</pre><small>Tippen schließt · Text ist kopiert</small>"; el.addEventListener("click", function(){ el.remove(); }); document.body.appendChild(el);
    try { navigator.clipboard.writeText(L.join("\n")).catch(function(){}); } catch(e){} };
  Promise.all([abo, log]).then(function(r){ zeigen(r[0], r[1]); }, function(){ zeigen(null, []); });
  setTimeout(function(){ zeigen(null, []); }, 3000);
}
