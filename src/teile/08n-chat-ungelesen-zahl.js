/* ---------- Anzahl ungelesener Nachrichten je Chat (Ferdinand 19.12.2026, Vorbild WhatsApp) ----------
   Chat-Übersicht: Zahl im Kreis (Akzentfarbe) statt Punkt; fixierte Chats: Kreis mit Zahl oben links am Profilbild (unten rechts bleibt frei).
   Nur „als ungelesen markiert“ ohne neue Nachricht = gleicher Kreis ohne Zahl (wie WhatsApp). Ab 100: „99+“.
   Gezählt werden fremde Nachrichten nach der eigenen Lesestelle (bzw. nach „Chat leeren“), ohne eigene und Systemzeilen.
   Lesekosten: ist der Verlauf schon geladen (CHMC) und reicht bis zur Lesestelle zurück, wird dort gezählt (0 Lesevorgänge).
   Sonst werden nur die Nachrichten nach der Lesestelle geholt (je Nachricht ein Lesevorgang, höchstens CHUNMAX+1), danach je neue Nachricht
   nur diese eine (startAfter). Der Stand bleibt je Konto im Gerät (rp-chun), damit ein Neustart nichts erneut liest.
   Kein Zähler im Chat-Dokument: der wäre für alle Mitglieder lesbar und verriete trotz ausgeschalteter Lesebestätigung, ob man gelesen hat. */
var CHUN = null, CHUNMAX = 99, chUnT = 0;
function chUnStore(){ var me = chMe(); if(!me) return {}; if(CHUN && CHUN.__me===me) return CHUN;
  var o = {}; try { o = (JSON.parse(localStorage.getItem("rp-chun") || "{}") || {})[me] || {}; } catch(e){ o = {}; }
  Object.defineProperty(o, "__me", {value:me, enumerable:false}); return (CHUN = o); }
function chUnSave(){ clearTimeout(chUnT); chUnT = setTimeout(function(){ var me = chMe(); if(!me || !CHUN || CHUN.__me!==me) return; var o = {};
  CH.list.forEach(function(c){ var x = CHUN[c.id]; if(x && chUnread(c)) o[c.id] = {f:x.f, t:x.t, n:x.n, v:x.v ? 1 : 0}; });
  var a = {}; a[me] = o; try { localStorage.setItem("rp-chun", JSON.stringify(a)); } catch(e){} }, 400); }
function chUnFrom(c){ return Math.max(chMyRead(c), typeof chClrAt==="function" ? chClrAt(c) : 0); }
function chUnZaehlt(m, me, c){ return !!(m && m.from && m.from!==me && !m.sys && !chBlkMsg(c && c.grp, m)); }
// Zahl der ungelesenen Nachrichten; 0 = keine bekannt (nur markiert oder Zahl noch nicht da); 100 = „99+“
function chUnN(c){
  var me = chMe(), L = c && c.last || {}; if(!c || !c.id || !me) return 0;
  if(!(L.at && L.from && L.from!==me && L.at > chMyRead(c))) return 0;
  var from = chUnFrom(c), M = CHMC[c.id];
  if(M && M.length && (M[M.length-1].at || 0) >= L.at && (CHOLD[c.id]===false || (M[0].at || 0) <= from)){
    var n = 0; M.forEach(function(m){ if((m.at || 0) > from && chUnZaehlt(m, me, c)) n++; }); return Math.min(n, CHUNMAX + 1); }
  var S = chUnStore(), x = S[c.id];
  if(!x || x.f!==from){ x = S[c.id] = {f:from, t:from, n:0, v:false}; }
  if(x.n <= CHUNMAX && x.t < L.at) chUnGet(c.id, x);
  return x.v ? Math.min(x.n, CHUNMAX + 1) : 0;
}
function chUnGet(cid, x){
  if(x.busy || !fbDb || typeof fbDb.collection!=="function") return; var me = chMe(), k = CHUNMAX + 1 - x.n; if(k < 1) return; x.busy = true;
  var fail = function(){ x.busy = false; };
  try { chMsgsCol(cid).orderBy("at").startAfter(x.t).limit(k).get().then(function(qs){ x.busy = false; var S = chUnStore(); if(S[cid]!==x) return;
    var docs = (qs && qs.docs) || []; docs.forEach(function(d){ var m = d.data() || {}; if(chUnZaehlt(m, me, CH.byId[cid])) x.n++; if((m.at || 0) > x.t) x.t = m.at; });
    if(docs.length >= k) x.n = CHUNMAX + 1;   // mehr als 99: nicht weiter zählen
    var L = (CH.byId[cid] || {}).last || {}; if(!docs.length && L.at > x.t) x.t = L.at;   // nichts Neues gefunden (z. B. gelöscht): nicht erneut fragen
    x.v = true; chUnSave(); chUnDraw(cid); if(x.n && chBlkLast(CH.byId[cid])){ chBadge(); if(chPage && !chOpen) renderCh(); } }, fail); } catch(e){ fail(); }
}
function chUnTxt(n){ return n > CHUNMAX ? CHUNMAX+"+" : n ? String(n) : ""; }
function chUnLbl(n){ return n ? (n > CHUNMAX ? "mehr als "+CHUNMAX : n)+" ungelesen" : "Ungelesen"; }
// Kreis für Zeile (cls "ch-dot") bzw. fixierten Chat (cls "chf-dot")
function chUnHTML(c, cls){ var n = chUnN(c), t = chUnTxt(n);
  return "<i class=\""+cls+(t ? " n"+(t.length > 1 ? " w" : "") : "")+"\" aria-label=\""+chUnLbl(n)+"\">"+t+"</i>"; }
// Zahl nachtragen, ohne die Liste neu aufzubauen (nichts zuckt, Wischen/Halten läuft weiter)
function chUnDraw(cid){ var c = CH.byId[cid]; if(!c) return; var n = chUnN(c), t = chUnTxt(n);
  document.querySelectorAll("#chView [data-v=\""+cid+"\"], #chSide [data-v=\""+cid+"\"]").forEach(function(r){
    r.querySelectorAll(".ch-dot, .chf-dot").forEach(function(d){ if(d.textContent===t) return; d.textContent = t; d.classList.toggle("n", !!t); d.classList.toggle("w", t.length > 1); d.setAttribute("aria-label", chUnLbl(n)); }); }); }
