/* ---------- Push-Mitteilungen auf dem Sperrbildschirm (Ferdinand 08.12.2026) ----------
   Web-Push für die App auf dem Home-Bildschirm (iPhone ab iOS 16.4, im Safari-Tab nicht möglich). Kein Firebase-Messaging-SDK:
   Standard-Web-Push mit VAPID; der Server (functions/index.js, pushChat) schickt bei jeder neuen Chat-Nachricht.
   Daten (Regeln (15), nur die Person selbst):
   - push/{uid} = {off:{chat:bool}, pv:"text"|"name", at}  → Chat-Mitteilungen aus / Sperrbildschirm ohne Nachrichtentext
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
  b.set(pushRef(), {off:{chat:!ntOn("chat")}, pv:pushPv(), at:Date.now()}, {merge:true});
  b.set(pushRef().collection("subs").doc(sid), {ep:ep, k:{p256dh:k.p256dh, auth:k.auth}, at:Date.now(), ua:String(navigator.userAgent).slice(0, 200)});
  if(old && old!==sid) b.delete(pushRef().collection("subs").doc(old));
  return b.commit().then(function(){ lsSet("rp-pushsid", sid); lsSet("rp-pushuid", acct.user.uid); PUSH.sid = sid; PUSH.on = true; }); }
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
function pushAus(){ var sid = lsGet("rp-pushsid"); PUSH.on = false;
  var del = acct.user && fbDb && sid ? pushRef().collection("subs").doc(sid).delete().catch(function(){}) : Promise.resolve();
  var un = pushKann() && navigator.serviceWorker.controller ? pushReg().then(function(r){ return r.pushManager.getSubscription(); }).then(function(s){ return s && s.unsubscribe(); }).catch(function(){}) : Promise.resolve();
  return Promise.all([del, un]).then(function(){ lsSet("rp-pushsid", ""); lsSet("rp-pushuid", ""); refreshPushRows(); }); }
// höchstens 3 s auf das Abmelden des Geräts warten, dann trotzdem weiter
function pushAusDann(fn){ var done = false, go = function(){ if(!done){ done = true; fn(); } }; pushAppBadge(0); pushAus().then(go, go); setTimeout(go, 3000); }
// Konto löschen: alle Geräte und Einstellungen
function pushAllesWeg(uid){ if(!fbDb) return Promise.resolve(); var r = fbDb.collection("push").doc(uid);
  return r.collection("subs").get().then(function(qs){ return Promise.all(qs.docs.map(function(d){ return d.ref.delete(); })); }).then(function(){ return r.delete(); }).catch(function(){}).then(function(){ return pushAus(); }); }
// Einstellungen, die der Server braucht (Chat-Mitteilungen aus, Vorschau)
function pushPrefSave(){ if(!PUSH.on || !acct.user || !fbDb) return; pushRef().set({off:{chat:!ntOn("chat")}, pv:pushPv(), at:Date.now()}, {merge:true}).catch(function(){}); }
function pushSetPv(v){ lsSet("rp-pushpv", v==="name" ? "name" : "text"); pushPrefSave(); refreshPushRows(); }
/* Einstellungen › Mitteilungen: oberste Gruppe */
function pushRowsHTML(){
  var st, on = PUSH.on && pushKann() && Notification.permission==="granted";
  if(!pushKann()) st = "Auf diesem Gerät nicht möglich";
  else if(pushBrauchtHome()) st = "Erst über Teilen › „Zum Home-Bildschirm“ hinzufügen";
  else if(PUSH.cfg && !PUSH.vapid) return "<div class=\"ag-grp\" id=\"pushRows\">"+accSoon("bell", "Auf dem Sperrbildschirm", "Push bei neuen Nachrichten")+"</div>";
  else if(Notification.permission==="denied") st = "Blockiert – in den iPhone-Einstellungen erlauben";
  else st = on ? "Neue Chat-Nachrichten auch bei geschlossener App" : "Bei neuen Chat-Nachrichten, auch bei geschlossener App";
  var h = "<div class=\"ag-grp\" id=\"pushRows\"><button type=\"button\" class=\"ag-row\" data-act=\"pushset\" role=\"switch\" aria-checked=\""+on+"\""+(PUSH.busy ? " aria-busy=\"true\"" : "")+"><span class=\"ag-ic\">"+ic("bell")+"</span><span><b>Auf dem Sperrbildschirm</b><small>"+esc(st)+"</small></span><em class=\"sw-mini"+(on?" on":"")+"\"></em></button>";
  if(on) h += "<div class=\"ag-row ag-theme\" id=\"pushPv\"><span class=\"ag-ic\">"+ic("eye")+"</span><span><b>Vorschau</b><small>Was auf dem Sperrbildschirm steht</small></span><span class=\"ag-seg\" role=\"radiogroup\" aria-label=\"Vorschau\">"+[["text","Text"],["name","Nur Name"]].map(function(o){ return "<button type=\"button\" role=\"radio\" data-act=\"pushpv\" data-v=\""+o[0]+"\" aria-checked=\""+(pushPv()===o[0])+"\">"+o[1]+"</button>"; }).join("")+"</span></div>";
  return h+"</div>";
}
function refreshPushRows(){ var el = $("pushRows"); if(el) el.outerHTML = pushRowsHTML(); }
/* Tipp auf eine Mitteilung: der Service Worker meldet die Unterhaltung (offene App) oder öffnet …/?chat=ID */
function pushOpenChat(cid){ if(!/^[A-Za-z0-9_-]{1,80}$/.test(String(cid || ""))) return; var n = 0;
  (function tryOpen(){ if(acct.user && typeof CH!=="undefined" && CH.got && CH.byId[cid]){ openChPage(cid); return; } if(++n < 120) setTimeout(tryOpen, 250); })(); }
if("serviceWorker" in navigator) navigator.serviceWorker.addEventListener("message", function(e){ var d = e.data; if(d && d.rpPush && d.rpPush.cid) pushOpenChat(d.rpPush.cid); });
(function(){ var m = /[?&]chat=([A-Za-z0-9_-]{1,80})/.exec(location.search); if(!m) return;
  try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])chat=[^&#]*&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){}
  pushOpenChat(m[1]); })();
// offene Mitteilungen einer Unterhaltung wegräumen, sobald sie in der App gelesen wird
function pushClear(cid){ if(!pushKann() || !navigator.serviceWorker.controller) return; pushReg().then(function(r){ return r.getNotifications ? r.getNotifications() : []; }).then(function(L){ (L || []).forEach(function(n){ if(n.data && n.data.cid===cid) n.close(); }); }).catch(function(){}); }
// Zahl am App-Symbol (Ferdinand 08.12.2026): ungelesene Chats, ohne stumme; aus chBadge() bei jeder Änderung der Chat-Liste.
// Nur Home-Bildschirm-App mit erlaubten Mitteilungen zeigt sie; sonst tut der Aufruf nichts.
var PUSHBADGE = -1;
function pushAppBadge(n){ n = Math.max(0, n|0); if(n===PUSHBADGE) return; PUSHBADGE = n;
  try { if(!navigator.setAppBadge) return; (n ? navigator.setAppBadge(n) : navigator.clearAppBadge()).catch(function(){}); } catch(e){} }
