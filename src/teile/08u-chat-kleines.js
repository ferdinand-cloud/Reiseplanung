/* ---------- Kleine Messenger-Punkte (Ferdinand 25.12.2026, „Alle bauen“) ----------
   Für alle Gelöschtes: gel.{Nachricht} = Zeit am Chat-Dokument (höchstens GELMAX, älteste fallen weg). Damit erfahren alle Geräte ohne weitere
   Abfrage davon, auch wenn die Nachricht älter ist als die 100 geladenen: Verlauf, Zitate, Suche und die Ablage der iPhone-App. */
var GELMAX = 200;
function chGel(c, id){ return !!(c && c.gel && c.gel[id]); }
function chGelSig(c){ var g = c && c.gel; return g ? Object.keys(g).length+":"+Object.keys(g).reduce(function(a, k){ return Math.max(a, g[k] || 0); }, 0) : ""; }
function chGelSet(cid, id, zurueck){ var c = CH.byId[cid], FV = window.firebase.firestore.FieldValue, up = {}, g = Object.assign({}, c && c.gel || {});
  if(zurueck){ up["gel."+id] = FV.delete(); delete g[id]; } else { up["gel."+id] = g[id] = Date.now();
    Object.keys(g).sort(function(a, b){ return g[b] - g[a]; }).slice(GELMAX).forEach(function(k){ up["gel."+k] = FV.delete(); delete g[k]; }); }
  if(c) c.gel = g; fbDb.collection("chats").doc(cid).update(up).catch(function(){}); }
// schon Geladenes nachziehen (ältere Nachrichten haben keinen Horcher)
function chGelUpd(c){ if(!c || !c.gel) return; chMsgs.forEach(function(m){ if(m.del || !c.gel[m.id]) return; Object.keys(m).forEach(function(k){ if(["id", "from", "at"].indexOf(k) < 0) delete m[k]; }); m.del = true; }); }
/* Nachrichten von Blockierten in Gruppen: im Verlauf, in der Übersicht, bei Zahl und Hinweis ausgeblendet, wie in der iPhone-App */
function chBlkMsg(grp, m){ return !!(grp && m && !m.sys && isBlocked(m.from)); }
function chBlkLast(c){ return !!(c && c.grp && c.last && isBlocked(c.last.from)); }
/* Letzte Nachricht für die Übersicht. Nach „Für mich löschen“ der letzten steht die davor (hl an chcfg, nur für mich; gilt, bis etwas Neues kommt) */
function chLast(c){ var L = c.last || {}, h = cfgGet(c, "hl"); if(h && h.at && h.at===L.at) return h.v || {at:L.at}; if(!chBlkLast(c)) return L;
  var m = chVorher(c, CHMC[c.id] || [], {}); return m ? chAlsLast(m) : {t:"Nachricht einer blockierten Person", at:L.at}; }
function chVorher(c, M, weg){ var hid = chHideOf(c), clr = chClrAt(c); for(var i = M.length - 1; i >= 0; i--){ var m = M[i]; if((m.at || 0) <= clr) return null; if(!hid[m.id] && !weg[m.id] && !chBlkMsg(c.grp, m)) return m; } return null; }
function chAlsLast(m){ return m.sys ? {t:chSysText(m).slice(0, 140), from:"", at:m.at, place:"", ph:false} : {t:(m.del ? "Nachricht gelöscht" : m.poll ? "Abstimmung: "+(m.poll.q || "") : chReText(m)).slice(0, 140), from:m.from || "", at:m.at || 0, place:"", ph:false}; }
function chHlNeu(c, h){ var M = chMsgs, l = M[M.length - 1], hid = Object.assign({}, chHideOf(c), h); if(!c || !l || !c.last || l.at!==c.last.at || !hid[l.id]) return null; var m = chVorher(c, M, h); return {at:l.at, v:m ? chAlsLast(m) : null}; }
/* Uhr statt Uhrzeit und Haken, solange eine eigene Nachricht ohne Netz auf dem Gerät wartet (WhatsApp). Erst nach 1,5 s, damit bei gutem Netz
   nichts flackert. Nur Nachrichten, die wartend neu dazukommen: eine Reaktion ohne Netz macht aus einer alten keine wartende. */
var CHWART = {}, CHWLAUF = false;
function chWart(m){ return !!CHWART[m.id] && Date.now() - CHWART[m.id] > 1500; }
function chWartIc(){ return ic("clock", "ii").replace("<svg", "<svg role=\"img\" aria-label=\"Wartet auf Netz\""); }
function chWartNeu(d, m){ if(!d.metadata || !d.metadata.hasPendingWrites || CHWART[m.id] || m.from!==(acct.user && acct.user.uid) || m.sys || typeof fbDb.waitForPendingWrites!=="function") return;
  for(var k in CHMC) if(CHMC[k].some(function(x){ return x.id===m.id; })) return;
  CHWART[m.id] = Date.now(); setTimeout(function(){ if(chOpen && CHWART[m.id]) renderChMsgs(); }, 1600); chWartLauf(); }
// wartet auf alles bis jetzt Geschriebene; kam inzwischen etwas dazu, noch einmal
function chWartLauf(){ if(CHWLAUF) return; CHWLAUF = true; var fertig = function(){ CHWLAUF = false; };
  setTimeout(function(){ var ids = Object.keys(CHWART); fbDb.waitForPendingWrites().then(function(){ var sicht = ids.some(function(i){ return chWart({id:i}); }); ids.forEach(function(i){ delete CHWART[i]; }); fertig();
    if(sicht && chOpen) renderChMsgs(); if(Object.keys(CHWART).length) chWartLauf(); }, function(){ CHWART = {}; fertig(); }); }, 0); }
