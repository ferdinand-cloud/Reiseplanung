/* ---------- Profile live (Ferdinand 07.12.2026: „Wenn jemand sein Profilbild ändert, soll es automatisch bei allen anderen neu angezeigt werden“)
   Statt einmaligem get hört die App auf profiles/{uid} – aber nur für Personen, die gerade irgendwo angezeigt werden
   (chAv/chName, Freundesliste, Abos, fremdes Profil). Höchstens PFL.max Zuhörer gleichzeitig; die am längsten nicht mehr
   angezeigten werden beendet und beim nächsten Anzeigen neu gestartet.
   Kosten: 1 Lesevorgang beim Start (wie get), danach nur bei echter Änderung eines Profils.
   Bei geändertem Bild werden alle Bild-Kreise der Person direkt ersetzt (data-avu, kein Neuzeichnen ganzer Seiten);
   bei geändertem Namen, gelöschtem Konto oder Creator-Status werden die offenen Ansichten einmal neu gezeichnet. ---------- */
var PFL = {s:{}, t:0, max:200, tm:0, cr:false};
function pfWatch(u){
  if(!u || u==="_" || typeof u!=="string" || !fbDb || !acct.user) return; var e = PFL.s[u]; if(e && !(e.err && Date.now() - e.err > 300000)){ e.at = ++PFL.t; return; }   // nach einem Lesefehler ist der Zuhörer tot: frühestens nach 5 min neu
  e = PFL.s[u] = {at:++PFL.t, un:null};
  pfReihe(function(frei){ if(PFL.s[u]!==e || !fbDb){ frei(); return; }
    try { e.un = fbDb.collection("profiles").doc(u).onSnapshot(function(d){ frei(); if(PFL.s[u]!==e) return; pfGot(u, d.exists ? d.data() : null); }, function(){ frei(); e.un = null; e.err = Date.now(); }); } catch(x){ e.un = null; frei(); } });
  pfTrim();
}
/* Bei vielen Chats (Prüfung 25.12.2026, 60 Chats) meldeten sich beim Öffnen der Übersicht 60 Profil- und 60 Online-Zuhörer auf einmal an;
   der danach geöffnete Chat stand hinten an und blieb so lange leer. Deshalb höchstens PFR.max unbeantwortete Anmeldungen gleichzeitig,
   die nächste folgt nach der Antwort (spätestens nach 5 s) – dazwischen kommt der geöffnete Chat dran. start(frei) ruft frei() nach der ersten Antwort. */
var PFR = {q:[], n:0, max:8};
function pfReihe(start){ PFR.q.push(start); pfWeiter(); }
function pfWeiter(){
  while(PFR.n < PFR.max && PFR.q.length) (function(start){ var fertig = false, t = 0, frei = function(){ if(fertig) return; fertig = true; clearTimeout(t); PFR.n--; setTimeout(pfWeiter, 0); };
    PFR.n++; t = setTimeout(frei, 5000); start(frei); })(PFR.q.shift());
}
function pfTrim(){ var K = Object.keys(PFL.s); if(K.length <= PFL.max) return;
  K.sort(function(a, b){ return PFL.s[a].at - PFL.s[b].at; }).slice(0, K.length - PFL.max).forEach(function(u){ var e = PFL.s[u]; delete PFL.s[u]; if(e && e.un) try { e.un(); } catch(x){} }); }
function pfStop(){ Object.keys(PFL.s).forEach(function(u){ var e = PFL.s[u]; if(e && e.un) try { e.un(); } catch(x){} }); PFL.s = {}; clearTimeout(PFL.tm); PFL.tm = 0; PFL.cr = false; }
// Profilbild: neu in Storage (photoSt = "st:profiles/{uid}/…", seit 13.12.2026), alt Base64 in photo; setzt photo im gelesenen Objekt
function pfPh(v){ if(v && v.photoSt) v.photo = v.photoSt; return (v && v.photo) || ""; }
// neuer Stand eines Profils (aus dem Zuhörer oder einem einmaligen Laden)
function pfGot(u, v){
  if(!u || !v) return;
  var o = CHPROF[u] || {}, n = {name:v.name||"", photo:pfPh(v), deleted:!!v.deleted}, cr = v.creator===true;
  var crCh = (CREATOR[u]===true)!==cr; CREATOR[u] = cr; if(crCh) PFL.cr = true;
  CHPROF[u] = n;
  if(v.name){ FRNAMES[u] = v.name; if(u in INVN) INVN[u] = v.name; if(u in OWNN) OWNN[u] = v.name; if(ntNames[u]) ntNames[u] = atn(v.name); }
  var pfo = typeof PFO!=="undefined" && PFO && PFO.uid===u; if(pfo) PFO.prof = v;
  if((o.photo||"")!==n.photo) pfAvPatch(u);
  if((o.name||"")!==n.name || !!o.deleted!==n.deleted || crCh || pfo) pfSoon();
}
// alle Bild-Kreise der Person (aus chAv) an Ort und Stelle austauschen
function pfAvPatch(u){
  document.querySelectorAll("[data-avu]").forEach(function(el){ if(el.getAttribute("data-avu")!==u) return;
    var t = document.createElement("template"); t.innerHTML = chAv(u, el.getAttribute("data-avc")||""); var nw = t.content.firstElementChild; if(nw) el.replaceWith(nw); });
}
function pfSoon(){ if(PFL.tm) return; PFL.tm = setTimeout(pfRefresh, 150); }
function pfRefresh(){
  PFL.tm = 0; var cr = PFL.cr; PFL.cr = false;
  if(typeof FRUPD==="function") FRUPD();   // Freundesliste (Namen), Einstellungen, eigenes Profil
  if(cr){ aboSync(); aboRefresh(); }
  if(chPage) renderCh();
  if(typeof pvCm!=="undefined" && pvCm && jp && jp.view) phMetaRefresh();
  scheduleOverlay(); stRowRender();
  if(typeof PFO!=="undefined" && PFO) pfoRender(true);
}
