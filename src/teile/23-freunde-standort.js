/* ---------- Standort mit Freunden teilen (Ferdinand 08.12.2026, Bauauftrag Projektdatei standort-freunde/konzept.md) ----------
   Freunde erscheinen auf der HAUPTKARTE (keine eigene Seite): Knopf „Freunde“ in der Werkzeug-Zeile des Karten-Menüs (k2Tools),
   ⌄ öffnet den zweiten Bereich von unten (#laySub, LF.k = "frl") „Freunde auf der Karte“, zweite Seite „Mein Standort teilen“.
   Auf der Karte nur Profilbilder ohne Namen, nahe Personen gebündelt mit Zahl; Antippen öffnet die Liste als Bereich von unten (#frlPop).
   Daten „Briefkasten je Empfänger“ (Firestore-Regeln 16):
   - fl/{empfänger}/von/{absender} = {la, lo, g:'e'|'c', city, at (Serverzeit), ex (Ablauf +24 Std.)} – jede Person bekommt nur ihre eigene Kopie;
     bei „Stadt“ (g 'c') sind die Koordinaten auf 0,05° (~5 km) gerundet, der genaue Wert wird für diese Person nie gespeichert.
   - flcfg/{uid} = eigene Einstellungen {on, dur, bis, pause, nf, je:{uid:'e'|'c'|'off'}, show, hid:{uid:true}, at} – nur die Person selbst.
   - Nur wer teilt, sieht: Lesen von fl/{ich}/von erlauben die Regeln nur, solange flcfg/{ich}.on (und bis nicht abgelaufen).
   Web-App: Position nur, solange die App offen ist (Hintergrund später in der iPhone-App). Privatsphäre-Modus (#ghostBtn) ist Hauptschalter. */
var FRL = {cfg:{}, got:false, cu:null, lu:null, list:[], sent:{}, lastW:0, lastP:null, lastSig:"", geo:null, geoP:null, geoBusy:false, at:null, timer:null};
var FRL_DUR = [["1h", "1 Std."], ["heute", "Heute"], ["immer", "Immer"]], FRL_G = [["e", "Genau"], ["c", "Stadt"], ["off", "Aus"]];
function frlMe(){ return acct.user ? acct.user.uid : null; }
function frlTs(ms){ try { return window.firebase.firestore.Timestamp.fromMillis(ms); } catch(e){ return ms; } }
function frlMs(v){ return v && v.toMillis ? v.toMillis() : typeof v==="number" ? v : 0; }
function frlCfgRef(){ return fbDb.collection("flcfg").doc(frlMe()); }
function frlBox(to){ return fbDb.collection("fl").doc(to).collection("von"); }
/* eingeschaltet und Dauer nicht abgelaufen (wie die Regel flOn) */
function frlOn(){ var c = FRL.cfg; return !!(c.on && (!c.bis || frlMs(c.bis) > Date.now())); }
function frlPaused(){ var p = frlMs(FRL.cfg.pause); return p > Date.now() ? p : 0; }
function frlShow(){ return FRL.cfg.show!==false; }
function frlG(u){ var j = FRL.cfg.je || {}; return j[u] || FRL.cfg.nf || "off"; }
function frlTargets(){ return FR.friends.filter(function(f){ return frlG(f.uid)!=="off"; }); }
function frlHm(ms){ var d = new Date(ms); return d.getHours()+":"+("0"+d.getMinutes()).slice(-2); }
function frlSentKey(){ return "rp-frl-sent-"+(frlMe()||""); }
function frlSentSave(){ lsSet(frlSentKey(), JSON.stringify(FRL.sent)); }

/* ---------- Einstellungen laden/speichern ---------- */
function frlStart(){
  if(!FRL || !fbDb || !frlMe() || FRL.cu) return;
  try { FRL.sent = JSON.parse(lsGet(frlSentKey())||"{}") || {}; } catch(e){ FRL.sent = {}; }
  FRL.cu = frlCfgRef().onSnapshot(function(d){ FRL.cfg = d.exists ? d.data() || {} : {}; FRL.got = true; FRL.noRules = false; if(d.metadata && d.metadata.hasPendingWrites){ frlUi(); return; } frlCfgGot(); }, function(e){ FRL.got = true; FRL.noRules = /permission/i.test(e && (e.code || e.message) || ""); FRL.cu = null; frlUi(); });
  clearInterval(FRL.timer); FRL.timer = setInterval(function(){ if(document.visibilityState==="visible") frlTick(); }, 60000);
}
function frlStop(){
  if(!FRL) return;
  if(FRL.cu){ FRL.cu(); FRL.cu = null; } frlListen(false); clearInterval(FRL.timer); FRL.timer = null;
  FRL.cfg = {}; FRL.got = false; FRL.list = []; FRL.sent = {}; FRL.lastW = 0; FRL.lastSig = ""; scheduleOverlay();
}
function frlCfgGot(){
  frlListen(frlOn());
  // Wer teilt, braucht die Ortung: starten, sobald sie nicht ausdrücklich abgelehnt ist. Safari meldet bei erlaubter Ortung oft
  // „prompt“ statt „granted“ – dann startete sie nie und es wurde nichts gesendet (Testkonto, Ferdinand 16.12.2026, Fehlerprotokoll)
  if(frlOn() && !frlPaused() && !ghostOn() && watchId===null && "geolocation" in navigator){
    var go = function(){ if(watchId===null && frlOn()) startLocate(true); };
    if(navigator.permissions && navigator.permissions.query) navigator.permissions.query({name:"geolocation"}).then(function(r){ if(r.state!=="denied") go(); }, go);
    else go();
  }
  frlTick(); frlUi(); scheduleOverlay();
}
function frlSave(patch){
  if(!frlMe()) return Promise.resolve();
  // sofort anzeigen, Server bestätigt per onSnapshot; Karten (je, hid) werden wie beim Speichern mit merge zusammengeführt
  Object.keys(patch).forEach(function(k){ FRL.cfg[k] = (k==="je" || k==="hid") ? Object.assign({}, FRL.cfg[k] || {}, patch[k]) : patch[k]; });
  patch.at = Date.now();
  frlUi(); scheduleOverlay();
  if(!fbDb){ frlListen(frlOn()); frlTick(true); return Promise.resolve(); }
  if(!frlOn()) frlListen(false);
  // Lesen/Schreiben erst, wenn der Server die Einstellung hat – die Regeln prüfen flcfg.on (sonst „keine Berechtigung“, Fehlerprotokoll 08.12.)
  return frlCfgRef().set(patch, {merge:true}).then(function(){ frlListen(frlOn()); frlTick(true); }).catch(function(e){ toast("Speichern fehlgeschlagen – bitte erneut versuchen.", false); });
}
function frlBisFor(dur){ var n = Date.now(); if(dur==="1h") return frlTs(n + 3600e3); if(dur==="heute"){ var d = new Date(); d.setHours(23, 59, 59, 0); return frlTs(d.getTime()); } return null; }
function frlSetOn(on){
  if(!on){ frlSave({on:false, bis:null, pause:null}); return; }
  var go = function(){ lsSet("rp-frl-ok-"+frlMe(), "1"); var dur = FRL.cfg.dur || "immer"; frlSave({on:true, dur:dur, bis:frlBisFor(dur), pause:null}); if(watchId===null && !ghostOn()) startLocate(true); };
  if(lsGet("rp-frl-ok-"+frlMe())==="1"){ go(); return; }
  askConfirm("Standort mit Freunden teilen?", "Nur Freunde, die du auswählst, sehen dich – genau oder nur die Stadt, nie Abonnenten. Gespeichert wird nur deine letzte Position, kein Verlauf; nach 24 Std. ohne Aktualisierung wird sie gelöscht. Freunde siehst du nur, solange du selbst teilst. Du kannst es jederzeit ausschalten.", "Einschalten", go);
}

/* ---------- Lesen: ein Listener auf den eigenen Briefkasten (nur erlaubt, solange man selbst teilt) ---------- */
function frlListen(on){
  if(!on){ if(FRL.lu){ FRL.lu(); FRL.lu = null; } if(FRL.list.length){ FRL.list = []; scheduleOverlay(); frlUi(); } return; }
  if(FRL.lu || !fbDb || !frlMe()) return;
  FRL.lu = frlBox(frlMe()).onSnapshot(function(qs){
    FRL.lr = 0;
    FRL.list = qs.docs.map(function(d){ var v = d.data() || {}; return {uid:d.id, la:+v.la, lo:+v.lo, g:v.g, city:v.city||"", at:frlMs(v.at), ex:frlMs(v.ex)}; })
      .filter(function(v){ return isFinite(v.la) && isFinite(v.lo) && v.at; });
    FRL.list.forEach(function(v){ chProf(v.uid); });
    scheduleOverlay(); frlUi();
  }, function(){ FRL.lu = null; FRL.list = []; scheduleOverlay();
    if(frlOn() && (FRL.lr = (FRL.lr||0) + 1) <= 5) setTimeout(function(){ frlListen(frlOn()); }, 3000*FRL.lr); }); // Einstellung noch unterwegs: später erneut
}
/* sichtbare Freunde: noch befreundet, nicht abgelaufen, nicht ausgeblendet */
function frlVisible(all){
  var now = Date.now(), fr = {}; FR.friends.forEach(function(f){ fr[f.uid] = 1; });
  return FRL.list.filter(function(v){ return fr[v.uid] && (!v.ex || v.ex > now) && now - v.at < 864e5 && (all || !frlHid(v.uid)); });
}
/* Ausgeblendet (Ferdinand 20.12.2026: mit Dauer): flcfg.hid[uid] = true (bis man es ändert) oder Zahl = ausgeblendet bis zu diesem Zeitpunkt (ms).
   Abgelaufene Einträge zählen nicht mehr; die iPhone-App liest nur true (Zahl = dort sichtbar). */
function frlHid(u){ var h = (FRL.cfg.hid || {})[u]; return h===true || (typeof h==="number" && h > Date.now()); }
function frlHidBis(u){ var h = (FRL.cfg.hid || {})[u]; if(typeof h!=="number" || h <= Date.now()) return "";
  var d = new Date(h), t = new Date(); return d.toDateString()===t.toDateString() ? "bis "+frlHm(h) : "bis "+["So","Mo","Di","Mi","Do","Fr","Sa"][d.getDay()]+"., "+d.getDate()+"."+(d.getMonth()+1)+"."; }
var FRL_HID = [["1h", "1 Stunde"], ["heute", "Bis heute Abend"], ["woche", "1 Woche"], ["immer", "Bis ich es ändere"]], frlHidT = 0;
function frlHidSet(u, k){
  var n = Date.now(), v = true; if(k==="1h") v = n + 3600e3; else if(k==="woche") v = n + 7*864e5; else if(k==="heute"){ var d = new Date(); d.setHours(23, 59, 59, 0); v = d.getTime(); }
  var hd = {}; hd[u] = v; frlSave({hid:hd});
  // läuft die Zeit ab, erscheint die Person von selbst wieder (höchstens 24 Std. vormerken, sonst zeichnet der nächste Start neu)
  if(typeof v==="number" && v - n < 864e5){ clearTimeout(frlHidT); frlHidT = setTimeout(function(){ scheduleOverlay(); frlUi(); }, v - n + 500); }
  return v;
}

/* ---------- Schreiben: eigene Position in die Briefkästen der Freunde (nur bei offener App) ---------- */
function frlWant(){ return frlOn() && !frlPaused() && !ghostOn() && !!acct.user && !!fbDb; }
function frlWipeOut(){
  var me0 = frlMe(); if(!me0 || !fbDb) return;
  Object.keys(FRL.sent).forEach(function(u){ frlBox(u).doc(me0).delete().catch(function(){}); });
  FRL.sent = {}; frlSentSave(); FRL.lastSig = ""; FRL.lastW = 0;
}
function frlCity(p){
  // Ort nur neu bestimmen, wenn man sich gut 1,5 km bewegt hat
  if(FRL.geo && FRL.geoP && dist(FRL.geoP, p) < 1500) return Promise.resolve(FRL.geo);
  if(!navigator.onLine || FRL.geoBusy) return Promise.resolve(FRL.geo || {c:"", d:""});
  FRL.geoBusy = true;
  return fetch("https://photon.komoot.io/reverse?lat="+p.la.toFixed(4)+"&lon="+p.lo.toFixed(4)+"&lang=de&limit=1").then(function(r){ return r.json(); }).then(function(j){
    var pr = (j && j.features && j.features[0] || {}).properties || {};
    FRL.geo = {c:String(pr.city || pr.town || pr.village || pr.county || pr.state || "").slice(0, 60), d:String(pr.district || pr.locality || pr.suburb || "").slice(0, 40)}; FRL.geoP = {la:p.la, lo:p.lo};
    FRL.geoBusy = false; return FRL.geo;
  }).catch(function(){ FRL.geoBusy = false; return FRL.geo || {c:"", d:""}; });
}
function frlRound(x){ return Math.round(x*20)/20; }
function frlTick(force){
  if(!FRL || !acct.user || !fbDb || !FRL.got) return;
  if(!frlWant()){ if(Object.keys(FRL.sent).length) frlWipeOut(); return; }
  var me0 = frlMe(), tg = frlTargets(), want = {};
  tg.forEach(function(f){ want[f.uid] = frlG(f.uid); });
  // nicht mehr gewünschte Empfänger (Aus, Freundschaft beendet): Kopie sofort löschen
  var drop = Object.keys(FRL.sent).filter(function(u){ return !want[u]; });
  drop.forEach(function(u){ frlBox(u).doc(me0).delete().catch(function(){}); delete FRL.sent[u]; });
  if(drop.length) frlSentSave();
  // Sendestand für die Anzeige in „Mein Standort teilen“ (16.12.2026: sehen, ob wirklich gesendet wird)
  var noPos0 = !!FRL.noPos; FRL.noPos = !me && tg.length > 0; if(noPos0!==FRL.noPos) frlUi();
  if(!me || !tg.length) return;
  var now = Date.now(), sig = JSON.stringify(want), cell = frlRound(me.la)+","+frlRound(me.lo);
  var changed = sig!==FRL.lastSig, moved = !FRL.lastP || dist(FRL.lastP, me) > 300, cellCh = !FRL.lastP || cell!==frlRound(FRL.lastP.la)+","+frlRound(FRL.lastP.lo);
  var hasE = tg.some(function(f){ return want[f.uid]==="e"; });
  // höchstens alle 2 Min.; sonst bei Bewegung > 300 m (genau) bzw. Stadtwechsel (Stadt), spätestens alle 15 Min.
  if(!changed && !force && now - FRL.lastW < 120e3) return;
  if(!changed && !(hasE ? moved : cellCh) && now - FRL.lastW < 15*60e3) return;
  FRL.lastW = now; FRL.lastSig = sig; FRL.lastP = {la:me.la, lo:me.lo};
  var p = {la:me.la, lo:me.lo};
  frlCity(p).then(function(geo){
    if(!frlWant()) return;
    var FV = window.firebase.firestore.FieldValue, ex = frlTs(Date.now() + 864e5);
    tg.forEach(function(f){ var g = want[f.uid];
      var d = g==="e" ? {la:+p.la.toFixed(5), lo:+p.lo.toFixed(5), g:"e", city:[geo.c, geo.d].filter(Boolean).join(", ")} : {la:frlRound(p.la), lo:frlRound(p.lo), g:"c", city:geo.c};
      d.at = FV.serverTimestamp(); d.ex = ex;
      frlBox(f.uid).doc(me0).set(d).then(function(){ FRL.sent[f.uid] = g; frlSentSave(); FRL.okAt = Date.now(); FRL.okN = Object.keys(want).length; FRL.err = ""; frlUi(); },
        function(e){ FRL.lastSig = ""; FRL.lastW = 0; FRL.err = (e && (e.code || e.message)) || "unbekannt"; frlUi(); }); // fehlgeschlagen: beim nächsten Mal erneut
      FRL.sent[f.uid] = g; });
    frlSentSave();
  });
}
/* Konto löschen / Abmelden: eigene Kopien bei allen Freunden entfernen */
function frlWipe(me0){
  var ps = []; try { var s = JSON.parse(lsGet("rp-frl-sent-"+me0)||"{}") || {}; Object.keys(s).forEach(function(u){ ps.push(frlBox(u).doc(me0).delete().catch(function(){})); }); } catch(e){}
  FR.friends.forEach(function(f){ ps.push(frlBox(f.uid).doc(me0).delete().catch(function(){})); });
  ps.push(fbDb.collection("flcfg").doc(me0).delete().catch(function(){}));
  return Promise.all(ps);
}
function frlFriends(){ if(FRL && FRL.got){ frlTick(); frlUi(); } }

/* ---------- Karte: Profilbilder (ohne Namen), nahe Personen gebündelt ---------- */
var FRLMK = [];
function frlAvSvg(x, y, r, u, op){
  var p = CHPROF[u] || {}, nm = chName(u), id = "fq"+u.replace(/[^A-Za-z0-9]/g, "")+Math.round(x)+"_"+Math.round(y);
  var s = "<g opacity=\""+op+"\"><circle cx=\""+f1(x)+"\" cy=\""+f1(y+1.5)+"\" r=\""+(r+2.5)+"\" fill=\"#000\" opacity=\".16\"/><circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+(r+2.5)+"\" fill=\"#fff\"/>";
  if(p.photo) s += "<clipPath id=\""+id+"\"><circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+r+"\"/></clipPath><image href=\""+imgQ(p.photo)+"\" x=\""+f1(x-r)+"\" y=\""+f1(y-r)+"\" width=\""+2*r+"\" height=\""+2*r+"\" clip-path=\"url(#"+id+")\" preserveAspectRatio=\"xMidYMid slice\"/>";
  else s += "<circle cx=\""+f1(x)+"\" cy=\""+f1(y)+"\" r=\""+r+"\" fill=\"hsl("+chHue(u)+" 28% 62%)\"/><text x=\""+f1(x)+"\" y=\""+f1(y+r*.36)+"\" text-anchor=\"middle\" font-size=\""+Math.round(r*1.05)+"\" font-weight=\"600\" fill=\"#fff\" font-family=\"Inter,-apple-system,system-ui,sans-serif\">"+esc((nm[0]||"?").toUpperCase())+"</text>";
  return s+"</g>";
}
function frlDraw(){
  if(!FRL) return ""; FRLMK = [];
  if(!frlShow() || !FRL.list.length) return "";
  var now = Date.now(), pts = [];   // wer auch Mitreisender ist, zeichnet drawLocs nicht (nie doppelt, Freunde werden gebündelt)
  frlVisible().forEach(function(v){ var q = pt(frlGlide(v)); if(!onScreen(q, 30)) return; pts.push({v:v, x:q[0], y:q[1]}); });   // neue Position: gleitet ~1 s (R2-15, 26-effekte.js)
  pts.sort(function(a, b){ return b.v.at - a.v.at; });
  var cl = [];
  pts.forEach(function(p){ var c = cl.filter(function(c){ return Math.hypot(c.x - p.x, c.y - p.y) < 40; })[0];
    if(c) c.m.push(p.v); else cl.push({x:p.x, y:p.y, m:[p.v]}); });
  var s = "";
  cl.forEach(function(c){
    var r = 17, a = c.m[0], op = now - a.at > 3600e3 ? .6 : 1;
    // Mitreisende direkt daneben zählen mit (drawLocs › LOCNEAR), damit man sieht, dass dort mehrere sind
    var ex = (typeof LOCNEAR!=="undefined" ? LOCNEAR : []).filter(function(m){ return Math.hypot(m.x - c.x, m.y - c.y) < 40; }), n = c.m.length + ex.length;
    if(c.m.length > 1) s += frlAvSvg(c.x - 11, c.y - 5, r - 2, c.m[1].uid, op*.95);
    else if(ex.length) s += frlAvSvg(c.x - 11, c.y - 5, r - 2, ex[0].uid, op*.95);
    s += frlAvSvg(c.x, c.y, r, a.uid, op);
    if(n > 1) s += "<g><circle cx=\""+f1(c.x+15)+"\" cy=\""+f1(c.y-15)+"\" r=\"9.5\" fill=\"var(--accent,#467B95)\" stroke=\"#fff\" stroke-width=\"2\"/><text x=\""+f1(c.x+15)+"\" y=\""+f1(c.y-11.3)+"\" text-anchor=\"middle\" font-size=\"11\" font-weight=\"600\" fill=\"#fff\" font-family=\"Inter,-apple-system,system-ui,sans-serif\">"+n+"</text></g>";
    FRLMK.push({x:c.x, y:c.y, uids:c.m.map(function(v){ return v.uid; }), ex:ex.map(function(m){ return m.nm; })});
  });
  return s;
}
function frlTap(x, y){
  if(!FRLMK) return false; var h = FRLMK.filter(function(m){ return Math.hypot(m.x - x, m.y - y) < 24; }).sort(function(a, b){ return Math.hypot(a.x-x, a.y-y) - Math.hypot(b.x-x, b.y-y); })[0];
  if(!h) return false;
  // am Globus erst hineinzoomen wie bei Reisen (Ferdinand 16.12.2026), danach öffnet ein Tipp die Liste
  if(map && document.body.classList.contains("mapspace")){ var by = {}; frlVisible().forEach(function(v){ by[v.uid] = v; }); var v = by[h.uids[0]];
    if(v){ map.flyTo({center:[v.lo, v.la], zoom:v.g==="c" ? 9 : 11, duration:1200}); return true; } }
  FRLEX = h.ex || []; frlListOpen(h.uids); return true;
}

/* ---------- Liste beim Antippen: Bereich von unten „Freunde“ (Hier · N, Weitere) ---------- */
var FRLEX = [], FRLHERE = null, FRLCH = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M20.5 11.6c0 4.3-3.8 7.6-8.5 7.6-1.2 0-2.3-.2-3.3-.6L4 20l1.2-3.6C4.1 15 3.5 13.4 3.5 11.6 3.5 7.4 7.3 4 12 4s8.5 3.4 8.5 7.6z\"/></svg>"; // wie Chat in der Leiste
function frlAgo(at){ var m = Math.round((Date.now() - at)/60000); return m < 1 ? "gerade eben" : m < 60 ? "vor "+m+" Min." : m < 24*60 ? "vor "+Math.round(m/60)+" Std." : "gestern"; }
function frlKm(v){ if(!me) return ""; var d = dist(me, v)/1000; return d < 1 ? "< 1 "+uLbl() : kmN(d < 10 ? Math.round(d*10)/10 : Math.round(d))+" "+uLbl(); }
function frlRow(v){
  return "<div class=\"frl-r\" role=\"listitem\"><button type=\"button\" class=\"frl-rm\" data-act=\"frlgo\" data-uid=\""+esc(v.uid)+"\" aria-label=\""+esc(chName(v.uid))+" auf der Karte zeigen\">"+chAv(v.uid, "frl-av")+
    "<span class=\"frl-t\"><b>"+esc(chName(v.uid))+"</b><small>"+esc([v.city || (v.g==="c" ? "Ungefährer Ort" : ""), frlAgo(v.at)].filter(Boolean).join(" · "))+"</small></span>"+
    "<span class=\"frl-km\">"+esc(frlKm(v))+"</span></button>"+
    "<button type=\"button\" class=\"frl-ch\" data-act=\"frlchat\" data-uid=\""+esc(v.uid)+"\" aria-label=\"Nachricht an "+esc(chName(v.uid))+"\">"+FRLCH+"</button></div>";
}
function frlListOpen(here){
  FRLHERE = here || FRLHERE || [];
  var vis = frlVisible(), by = {}; vis.forEach(function(v){ by[v.uid] = v; });
  var h1 = FRLHERE.map(function(u){ return by[u]; }).filter(Boolean), hs = {}; h1.forEach(function(v){ hs[v.uid] = 1; });
  var rest = vis.filter(function(v){ return !hs[v.uid]; }).sort(function(a, b){ return me ? dist(me, a) - dist(me, b) : b.at - a.at; });
  var el = buPop("frlPop", frlListClose);
  // Ein Freund angetippt: Menü „Kompakt“ (Ferdinand 20.12.2026, Entwurf 3) – Kopf mit Bild/Name/Ort, Kapsel „Du teilst: …“, vier Kreise, „Gerade auf Reise“
  var one = h1.length===1 ? h1[0] : null;
  var body = one ? frlOneHtml(one) : "";
  if(!one) body = (h1.length ? "<div class=\"frl-h\">Hier · "+h1.length+"</div><div class=\"frl-isl\" role=\"list\">"+h1.map(frlRow).join("")+"</div>" : "")+
    (rest.length ? "<div class=\"frl-h\">"+(h1.length ? "Weitere" : "Freunde")+"</div><div class=\"frl-isl\" role=\"list\">"+rest.map(frlRow).join("")+"</div>" : "")+
    (!h1.length && !rest.length ? "<p class=\"note\">Gerade teilt niemand seinen Standort mit dir.</p>" : "");
  buShow(el, "<div class=\"pop-card frl-card"+(one ? " frl-k" : "")+"\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"frlT\">"+(one ? frlOneHead(one) : buHead("<span id=\"frlT\">Freunde</span>", "data-act=\"frlx\""))+"<div class=\"frl-body\">"+body+"</div></div>");
  if(one && typeof fillPhotos==="function") fillPhotos(el);   // Titelbild der Reise
  el.onclick = function(ev){ var t = ev.target.closest && ev.target.closest("[data-act]"); if(!t) return; ev.stopPropagation(); var a = t.getAttribute("data-act"), u = t.getAttribute("data-uid");
    var jm = $("jpMenu"); if(jm && /^frl/.test(jm.getAttribute("data-kind") || "")){ var same = jm.getAttribute("data-kind")===a; closeJpMore(); if(same || !/^frl(share|hide)$/.test(a)) return; }   // offenes Menü am Knopf: Tipp daneben schließt nur das Menü
    if(a==="frlx") frlListClose();
    else if(a==="frlshare") frlShareMenu(u, t);
    else if(a==="frlhide") jpPopover("frlh", t, "<div class=\"vp-h\">"+esc(chName(u))+" ausblenden für</div>"+FRL_HID.map(function(o){ return "<button type=\"button\" role=\"menuitem\" data-act=\"frlmhid\" data-v=\""+o[0]+"\" data-uid=\""+esc(u)+"\"><span>"+o[1]+"</span></button>"; }).join(""), "frlhide");
    else if(a==="frlroute"){ var rv = by[u]; if(!rv) return; if(rv.g!=="e"){ toast(chName(u)+" teilt nur die Stadt – eine Route geht nur zum genauen Standort", false); return; } frlListClose(); navPreview({la:rv.la, lo:rv.lo, n:chName(u)}); }
    else if(a==="frltrip"){ var tid = t.getAttribute("data-trip"); if(!tid || !S.trips[tid]) return; frlListClose(); zsSet(""); grpSel = ""; S.cur = tid; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); }
    else if(a==="frlgo"){ var v = by[u]; if(v && map) map.flyTo({center:[v.lo, v.la], zoom:Math.max(map.getZoom(), v.g==="c" ? 10 : 14), duration:900}); }
    else if(a==="frlprof"){ frlListClose(); pfoOpen(u); }
    else if(a==="frlchat"){ var cid = chWith(u); if(!cid) return; frlListClose(); openChPage(cid); } };
}
/* Menü für eine Person: Kopf (Profilbild öffnet das Profil), Kapsel mit dem eigenen Teilen, vier Kreise, laufende Reise */
var FRLUD = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5 6.3 8 3.5l3 2.8M5 9.7l3 2.800 3-2.800\"/></svg>";
var FRLEYE = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 4l16 16M9.900 5.800A9 9 0 0 1 12 5.500c5 0 8.500 4.500 9.500 6.500-.4.900-1.300 2.200-2.600 3.400M6.300 7.700C4.400 9 3.100 10.800 2.500 12c1 2 4.500 6.500 9.500 6.500 1.500 0 2.800-.4 4-1\"/><path d=\"M9.900 10a3 3 0 0 0 4.100 4.100\"/></svg>";
var FRLRT = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"6\" cy=\"18.500\" r=\"2.200\"/><circle cx=\"18\" cy=\"5.500\" r=\"2.200\"/><path d=\"M8.200 18.500H15a3.300 3.300 0 0 0 0-6.600H9a3.200 3.200 0 0 1 0-6.400h6.800\"/></svg>";
function frlTripOf(u){ return Object.keys(S.trips || {}).filter(function(id){ var t = S.trips[id], m = META[id]; return t && m && !t.ziel && (m.members || []).indexOf(u) > -1 && tripStatus(t)==="now"; })[0] || null; }
function frlTripSub(id){ var t = S.trips[id], a = parseD(t.start), b = parseD(t.end), nm = t.name || "Reise"; if(!a || !b) return nm;
  var n = Math.round((b - a)/864e5) + 1, d = Math.min(n, Math.max(1, Math.round((parseD(todayKey()) - a)/864e5) + 1)); return nm+" · Tag "+d+" von "+n; }
function frlShareLbl(u){ var g = frlG(u); if(!frlOn() || g==="off") return {on:false, t:"Du teilst nicht"};
  var stop = frlPaused() || ghostOn(); return {on:!stop, t:"Du teilst: "+(g==="e" ? "Genau" : "Stadt")+(stop ? " · pausiert" : "")}; }
function frlOneHead(v){ var u = esc(v.uid), nm = esc(chName(v.uid));
  return "<div class=\"pop-head frl-kh\"><button type=\"button\" class=\"frl-oav\" data-act=\"frlprof\" data-uid=\""+u+"\" aria-label=\"Profil von "+nm+"\">"+chAv(v.uid, "frl-av frl-avk")+"</button>"+
    "<div class=\"frl-kt\"><h4 id=\"frlT\">"+nm+"</h4><small>"+esc([v.city || (v.g==="c" ? "Ungefährer Ort" : ""), frlAgo(v.at), frlKm(v)].filter(Boolean).join(" · "))+"</small></div>"+
    "<button type=\"button\" class=\"x\" data-act=\"frlx\" aria-label=\"Schließen\">×</button></div>"; }
function frlOneHtml(v){ var u = esc(v.uid), nm = esc(chName(v.uid)), sh = frlShareLbl(v.uid), tid = frlTripOf(v.uid);
  var kr = function(act, ico, lbl, cls){ return "<button type=\"button\" class=\"rsp-b"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\" data-uid=\""+u+"\"><span>"+ico+"</span>"+lbl+"</button>"; };
  return "<div class=\"frl-kc\"><button type=\"button\" class=\"frl-tk"+(sh.on ? " on" : "")+"\" data-act=\"frlshare\" data-uid=\""+u+"\" aria-haspopup=\"menu\" aria-label=\""+esc(sh.t)+", ändern\"><i aria-hidden=\"true\"></i>"+esc(sh.t)+FRLUD+"</button></div>"+
    (FRLEX.length ? "<small class=\"frl-ex\">Auch hier: "+esc(FRLEX.map(atn).join(", "))+"</small>" : "")+
    "<div class=\"rsp-bs frl-bs\">"+kr("frlchat", FRLCH, "Nachricht", "frl-main")+kr("frlprof", ic("user"), "Profil")+kr("frlroute", FRLRT, "Route", v.g==="e" ? "" : "frl-dis")+kr("frlhide", FRLEYE, "Ausblenden")+"</div>"+
    (tid ? "<div class=\"frl-isl frl-trip\"><button type=\"button\" class=\"frl-li\" data-act=\"frltrip\" data-trip=\""+esc(tid)+"\">"+tmThumb(tid)+"<span class=\"frl-lt\"><small>Gerade auf Reise</small><b>"+esc(frlTripSub(tid))+"</b></span><span class=\"frl-go\" aria-hidden=\"true\">›</span></button></div>" : ""); }
// Kapsel „Du teilst: …“: kleine Auswahl am Knopf (Genau · Stadt · Aus); ist das Teilen ganz aus, führt der Tipp in die Einstellungen
function frlShareMenu(u, btn){
  if(!frlOn()){ frlListClose(); if(typeof lfOpen==="function"){ lfOpen("frl"); LF.pg = {kind:"frl", k:"frl-teilen", t:"Mein Standort teilen"}; $("lsB")._frl = ""; frlUi(); $("laySub").scrollTop = 0; } return; }
  var g = frlG(u), sub = {e:"genauer Standort", c:"nur die Stadt", off:"sieht dich nicht"};
  jpPopover("frls", btn, "<div class=\"vp-h\">"+esc(chName(u))+" sieht deinen Standort</div>"+FRL_G.map(function(o){ return "<button type=\"button\" role=\"menuitemradio\" aria-checked=\""+(g===o[0])+"\" data-act=\"frlmje\" data-v=\""+o[0]+"\" data-uid=\""+esc(u)+"\"><span class=\"cm-t\"><b>"+o[1]+"</b><small>"+sub[o[0]]+"</small></span>"+(g===o[0] ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "frlshare");
}
// Auswahl in den beiden kleinen Menüs (liegen als #jpMenu über dem Bereich)
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("#jpMenu [data-act^=frlm]"); if(!t) return;
  e.stopPropagation(); e.preventDefault();
  var a = t.getAttribute("data-act"), v = t.getAttribute("data-v"), u = t.getAttribute("data-uid"); closeJpMore();
  if(a==="frlmje"){ var je = {}; je[u] = v; frlSave({je:je}); if(FRLHERE && $("frlPop") && !$("frlPop").hidden) frlListOpen(); }
  else if(a==="frlmhid"){ frlHidSet(u, v); var hb = frlHidBis(u); frlListClose(); toast(chName(u)+" ausgeblendet"+(hb ? " "+hb : ""), false, "Wieder zeigen: Karten-Menü › Freunde"); }
}, true);
function frlListClose(){ var jm = $("jpMenu"); if(jm && /^frl/.test(jm.getAttribute("data-kind") || "")) closeJpMore(); var el = $("frlPop"); if(el){ el.hidden = true; el.innerHTML = ""; } FRLHERE = null; FRLEX = []; }

/* ---------- Karten-Menü: Knopf „Freunde“ (Werkzeug-Zeile) und Bereich „Freunde auf der Karte“ ---------- */
var FRLICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+IC.friends+"</svg>";
function frlToolBtn(){
  if(!FRL || !acct.user) return "";
  var on = frlOn() && frlShow(), sub = LF.k==="frl";
  return "<div class=\"lt-w\"><button type=\"button\" class=\"lt-k\" data-act=\"k2frl\" role=\"switch\" aria-checked=\""+on+"\" aria-label=\"Freunde auf der Karte "+(on ? "an" : "aus")+"\"><span class=\"lt-c\">"+FRLICO+"</span><span class=\"lt-t\">Freunde</span></button>"+
    "<button type=\"button\" class=\"lt-s"+(sub ? " open" : "")+"\" data-act=\"k2frlsub\" aria-expanded=\""+sub+"\" aria-label=\"Freunde auf der Karte einstellen\"><svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.4\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 6l4 4 4-4\"/></svg></button></div>";
}
function frlSw(act, on, lbl){ return "<button type=\"button\" class=\"frl-sw\" data-act=\""+act+"\" role=\"switch\" aria-checked=\""+on+"\" aria-label=\""+esc(lbl)+"\"><i></i></button>"; }
function frlSeg(act, opts, val, lbl, uid){ return "<div class=\"frl-seg\" role=\"radiogroup\" aria-label=\""+esc(lbl)+"\">"+opts.map(function(o){ return "<button type=\"button\" role=\"radio\" aria-checked=\""+(o[0]===val)+"\" data-act=\""+act+"\" data-v=\""+o[0]+"\""+(uid ? " data-uid=\""+esc(uid)+"\"" : "")+">"+o[1]+"</button>"; }).join("")+"</div>"; }
function frlShareSub(){
  if(!frlOn()) return "Aus";
  var p = frlPaused(); if(p) return "Pausiert bis "+frlHm(p);
  var n = frlTargets().length, c = FRL.cfg, b = frlMs(c.bis);
  return ["An", n===1 ? "1 Freund" : n+" Freunde", !b ? "immer" : c.dur==="heute" ? "bis heute Abend" : "bis "+frlHm(b)].join(" · ");
}
function frlMainHtml(){
  var on = frlOn(), vis = frlVisible(true).sort(function(a, b){ return chName(a.uid).localeCompare(chName(b.uid), "de"); });
  var h = "<div class=\"frl-isl\"><div class=\"frl-li\"><span class=\"frl-lt\"><b>Freunde zeigen</b></span>"+frlSw("frlshow", frlShow(), "Freunde zeigen")+"</div></div>";
  if(!on) h += "<p class=\"frl-note\">Freunde siehst du nur, solange du selbst deinen Standort teilst.</p>";
  else {
    h += "<div class=\"frl-h\">Wen du auf der Karte siehst</div>";
    h += vis.length ? "<div class=\"frl-isl\" role=\"list\">"+vis.map(function(v){ var sh = !frlHid(v.uid), hb = frlHidBis(v.uid);
      return "<button type=\"button\" class=\"frl-li\" role=\"checkbox\" aria-checked=\""+sh+"\" data-act=\"frlhid\" data-uid=\""+esc(v.uid)+"\">"+chAv(v.uid, "frl-av")+"<span class=\"frl-lt\"><b>"+esc(chName(v.uid))+"</b><small>"+esc([v.city, frlAgo(v.at), hb ? "ausgeblendet "+hb : ""].filter(Boolean).join(" · "))+"</small></span><span class=\"frl-ck\" aria-hidden=\"true\"></span></button>"; }).join("")+"</div>"
      : "<p class=\"frl-note\">Gerade teilt noch niemand seinen Standort mit dir.</p>";
    h += "<p class=\"frl-note\">Ändert nur, was du siehst. Ob jemand dich sieht, stellst du unten ein.</p>";
  }
  h += "<div class=\"frl-isl\"><button type=\"button\" class=\"frl-li\" data-act=\"frlpg\"><span class=\"frl-ic\">"+ic("eye")+"</span><span class=\"frl-lt\"><b>Mein Standort teilen</b><small>"+esc(frlShareSub())+"</small></span><span class=\"frl-go\" aria-hidden=\"true\">›</span></button></div>";
  return h;
}
function frlStText(){
  if(!frlTargets().length) return "Noch niemand sieht dich: oben bei einer Person einschalten.";
  if(FRL.err) return "Senden fehlgeschlagen ("+FRL.err+"). Wird gleich erneut versucht.";
  if(FRL.noPos) return watchId===null ? "Dein Standort ist noch nicht bestimmt – ohne Standort sieht dich niemand." : "Standort wird bestimmt … Ohne Freigabe der Ortung sieht dich niemand.";
  if(FRL.okAt) return "Zuletzt gesendet um "+frlHm(FRL.okAt)+(FRL.okN===1 ? " an 1 Freund" : " an "+FRL.okN+" Freunde")+".";
  return "Wird gesendet, sobald dein Standort da ist …";
}
function frlQHit(nm, q){ q = (q || "").trim().toLowerCase(); return !q || String(nm || "").toLowerCase().indexOf(q) >= 0; }
function frlPageHtml(){
  var on = frlOn(), c = FRL.cfg, p = frlPaused();
  if(FRL.noRules) return "<p class=\"frl-note\">Standort teilen ist noch nicht freigeschaltet (Firestore-Regeln 16 werden gerade veröffentlicht). Bitte später noch einmal versuchen.</p>";
  var h = "<div class=\"frl-isl\"><div class=\"frl-li\"><span class=\"frl-lt\"><b>Standort teilen</b><small>Nur Freunde, nie Abonnenten</small></span>"+frlSw("frlon", on, "Standort teilen")+"</div>"+
    "<div class=\"frl-li\"><span class=\"frl-lt\"><b>Wie lange</b></span>"+frlSeg("frldur", FRL_DUR, c.dur || "immer", "Wie lange")+"</div>"+
    "<div class=\"frl-li\"><span class=\"frl-lt\"><b>Neue Freunde</b><small>Was Freunde ohne eigene Auswahl sehen</small></span>"+frlSeg("frlnf", [["c", "Stadt"], ["off", "Aus"]], c.nf==="c" ? "c" : "off", "Neue Freunde")+"</div></div>";
  if(ghostOn()) h += "<p class=\"frl-note\">Privatsphäre-Modus ist an: Dein Standort wird gerade mit niemandem geteilt.</p>";
  h += "<div class=\"frl-h\">Wer dich sieht · wie genau</div>";
  // je Freund Schalter Ein/Aus, daneben Genau/Stadt; Suche über der Liste (Ferdinand 16.12.2026, wie iPhone-App)
  var q = FRL.q || "";
  h += FR.friends.length ? (FR.friends.length > 1 ? "<label class=\"frl-q\"><input id=\"frlQ\" type=\"search\" enterkeyhint=\"search\" autocomplete=\"off\" placeholder=\"Freunde suchen\" aria-label=\"Freunde suchen\" value=\""+esc(q)+"\"></label>" : "")+
    "<div class=\"frl-isl\" role=\"list\">"+FR.friends.map(function(f){ var g = frlG(f.uid), on = g!=="off", nm = chName(f.uid);
      return "<div class=\"frl-li\" role=\"listitem\" data-q=\""+esc(nm.toLowerCase())+"\""+(frlQHit(nm, q) ? "" : " hidden")+">"+chAv(f.uid, "frl-av")+"<span class=\"frl-lt\"><b>"+esc(nm)+"</b></span>"+
        (on ? frlSeg("frlje", FRL_G.slice(0, 2), g, "Wie genau sieht "+nm+" dich", f.uid) : "")+
        frlSw("frlja", on, nm+" sieht dich").replace("<button ", "<button data-uid=\""+esc(f.uid)+"\" ")+"</div>"; }).join("")+
    "<p class=\"frl-none\""+(FR.friends.some(function(f){ return frlQHit(chName(f.uid), q); }) ? " hidden" : "")+">Niemand gefunden</p></div>"
    : "<p class=\"frl-note\">Du hast noch keine Freunde. Teilen geht nur mit Freunden.</p>";
  h += "<p class=\"frl-note\">Gespeichert wird nur deine letzte Position, kein Verlauf. Nach 24 Std. ohne Aktualisierung wird sie gelöscht. Aktualisiert wird, solange die App offen ist.</p>";
  if(on && !p && !ghostOn()) h += "<p class=\"frl-note frl-st\">"+esc(frlStText())+"</p>"+
    // Ortung startet nach dem Neuladen nur, wenn sie schon erlaubt ist – sonst hier per Tipp erfragen (16.12.2026, Testkonto sendete nie)
    (FRL.noPos && watchId===null ? "<div class=\"frl-foot\"><button type=\"button\" class=\"frl-pause\" data-act=\"frlloc\">Standort jetzt bestimmen</button></div>" : "");
  if(on) h += "<div class=\"frl-foot\"><button type=\"button\" class=\"frl-pause\" data-act=\"frlpause\">"+(p ? "Wieder teilen" : "Für 1 Stunde pausieren")+"</button></div>";
  return h;
}
// Suche: nur Zeilen ein-/ausblenden (kein Neuzeichnen, Feld behält Fokus und Tastatur)
document.addEventListener("input", function(e){
  if(!e.target || e.target.id!=="frlQ") return;
  FRL.q = e.target.value; var any = false;
  document.querySelectorAll("#lsB .frl-li[data-q]").forEach(function(r){ var hit = frlQHit(r.getAttribute("data-q"), FRL.q); r.hidden = !hit; if(hit) any = true; });
  var n = document.querySelector("#lsB .frl-none"); if(n) n.hidden = any;
  var b = $("lsB"); if(b) b._frl = frlPageHtml();
});
function frlUi(){
  if(typeof LF==="undefined") return;
  if(LF.k==="frl"){ var b = $("lsB"), st = $("laySub").scrollTop, h = LF.pg ? frlPageHtml() : frlMainHtml(); if(b._frl!==h){ b._frl = h; b.innerHTML = h; $("laySub").scrollTop = st; } lfHead(); }
  if(!$("layers").hidden) k2Tools();
}
document.addEventListener("click", function(e){
  var t = e.target.closest && e.target.closest("#laySub [data-act^=frl]"); if(!t) return;
  e.stopPropagation(); e.preventDefault();
  var a = t.getAttribute("data-act"), v = t.getAttribute("data-v"), u = t.getAttribute("data-uid");
  if(a==="frlshow") frlSave({show:!frlShow()});
  else if(a==="frlpg"){ LF.pg = {kind:"frl", k:"frl-teilen", t:"Mein Standort teilen"}; $("lsB")._frl = ""; frlUi(); $("laySub").scrollTop = 0; }
  else if(a==="frlon") frlSetOn(!frlOn());
  else if(a==="frlloc"){ startLocate(true); setTimeout(frlUi, 300); }
  else if(a==="frldur"){ var pt0 = {dur:v}; if(frlOn()) pt0.bis = frlBisFor(v); frlSave(pt0); }
  else if(a==="frlnf") frlSave({nf:v});
  else if(a==="frlje"){ var je = {}; je[u] = v; frlSave({je:je}); }
  else if(a==="frlja"){ var ja = {}; ja[u] = frlG(u)==="off" ? "c" : "off"; frlSave({je:ja}); }   // Einschalten beginnt mit „Stadt“
  else if(a==="frlhid"){ var hd = {}; hd[u] = !frlHid(u); frlSave({hid:hd}); }
  else if(a==="frlpause"){ if(frlPaused()) frlSave({pause:null}); else { frlSave({pause:frlTs(Date.now() + 3600e3)}); toast("Pausiert bis "+frlHm(Date.now() + 3600e3), false); } }
}, true);
