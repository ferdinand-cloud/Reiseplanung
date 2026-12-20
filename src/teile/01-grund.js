/* Messmodus (29-messen.js): ist er eingeschaltet, zählen Bildanfragen und Zeitgeber schon ab App-Start (messHooks ist hochgezogen, hängt sonst nichts ein) */
if(/[?&]messen\b/.test(location.search) || (function(){ try { return localStorage.getItem("rp-messen")==="1"; } catch(e){ return false; } })()) messHooks();
/* ---------- Die App selbst zoomt nie (Ferdinand 11.12.2026) ----------
   iOS-Safari ignoriert seit iOS 10 user-scalable=no im Browser. Darum: Safaris eigene gesture*-Ereignisse (nur für den Seitenzoom, MapLibre und die Foto-Zooms nutzen touch/pointer)
   überall abfangen, dazu html{touch-action:pan-x pan-y} (app.css) gegen Zwei-Finger- und Doppeltipp-Zoom. Die Karte zoomt weiter nur sich selbst. */
var APPZOOM = function(e){ if(e.cancelable !== false) e.preventDefault(); };
["gesturestart", "gesturechange", "gestureend"].forEach(function(n){ document.addEventListener(n, APPZOOM, {passive:false, capture:true}); });
/* ---------- Fehlerfänger: unerwartete Fehler sichtbar machen ----------
   Jeder Fehler (auch abgelehnte Promises) kommt in einen Ringpuffer der letzten 20 auf dem Gerät (rp-err, Einstellungen › Fehlerprotokoll).
   Angemeldet und „Fehler automatisch senden“ an: gebündelt nach 10 s, höchstens 5 je Stunde, als errors/{id} in Firestore (nur anlegen, lesen nur in der Konsole). */
var ERR = {v:"", q:[], t:0, sent:[], last:""};
try { caches.keys().then(function(ks){ ks.forEach(function(k){ var m = /^reiseplan-(v\d+)$/.exec(k); if(m) ERR.v = m[1]; }); }).catch(function(){}); } catch(e){}
function errList(){ try { return JSON.parse(localStorage.getItem("rp-err") || "[]") || []; } catch(e){ return []; } }
function errSendOn(){ try { return localStorage.getItem("rp-errsend")!=="0"; } catch(e){ return true; } }
function errCtx(){ try { return [typeof S!=="undefined" && S ? "trip:"+(S.cur||"") : "", typeof accView!=="undefined" && $("acctPop") && !$("acctPop").hidden ? "acc:"+accView : "", document.body ? (document.body.className||"").slice(0, 120) : ""].filter(Boolean).join(" · "); } catch(e){ return ""; } }
function errNote(msg, stack, src){
  msg = String(msg || "Unbekannter Fehler").slice(0, 500); stack = String(stack || "").slice(0, 1000);
  var key = msg+"|"+stack.slice(0, 200); if(key===ERR.last) return; ERR.last = key; // dieselbe Meldung im Takt (z. B. je Bild) nur einmal
  var e = {at:Date.now(), v:ERR.v, msg:msg, stack:stack, src:src||"", ctx:errCtx()};
  // Firestore/IndexedDB nach dem Hintergrund tot (12.12.2026): einmal neu laden (fsNeuLaden in 04-konto-freunde.js)
  if(src!=="rp" && typeof fsKaputt==="function" && fsKaputt(msg)) setTimeout(function(){ fsNeuLaden("Fehler: "+msg.slice(0, 120)); }, 0);
  try { var l = errList(); l.unshift(e); localStorage.setItem("rp-err", JSON.stringify(l.slice(0, 20))); } catch(x){}
  if(/^Script error\.?$/.test(msg) || !errSendOn()) return;
  ERR.q.push(e); if(!ERR.t) ERR.t = setTimeout(errFlush, 10000);
}
function errFlush(){
  ERR.t = 0; var q = ERR.q; ERR.q = [];
  var u = typeof acct!=="undefined" && acct.user, db = typeof fbDb!=="undefined" && fbDb; if(!u || !db || !q.length) return;
  var now = Date.now(); try { ERR.sent = JSON.parse(localStorage.getItem("rp-errsent") || "[]").filter(function(t){ return now - t < 36e5; }); } catch(x){ ERR.sent = []; }
  q.slice(0, Math.max(0, 5 - ERR.sent.length)).forEach(function(e){ ERR.sent.push(now);
    db.collection("errors").add({by:u.uid, at:e.at, v:e.v || "", msg:e.msg, stack:e.stack, ctx:e.ctx.slice(0, 300), ua:String(navigator.userAgent||"").slice(0, 300)}).catch(function(){}); });
  try { localStorage.setItem("rp-errsent", JSON.stringify(ERR.sent)); } catch(x){}
}
window.addEventListener("error", function(ev){ if(ev && ev.target && ev.target!==window && !ev.error) return; // Lade-Fehler von Bildern/Skripten sind kein Programmfehler
  errNote(ev.message || (ev.error && ev.error.message), ev.error && ev.error.stack || (ev.filename ? ev.filename.split("/").pop()+":"+ev.lineno+":"+ev.colno : ""), "error"); });
window.addEventListener("unhandledrejection", function(ev){ var r = ev && ev.reason; if(r==null || r===0) return; // bewusst ohne Grund abgelehnt (z. B. throw 0 als Abbruch)
  errNote(r && r.message || (typeof r==="object" ? JSON.stringify(r).slice(0, 300) : String(r)), r && r.stack, "promise"); });

/* ---------- Bedien-Symbole: eine Funktion = ein Symbol, überall gleich (Linien, 20er-Raster) ---------- */
var IC = {
  wallet:"<path d=\"M3.5 6.5A2 2 0 0 1 5.5 4.5h9v2\"/><rect x=\"3.5\" y=\"6.5\" width=\"13\" height=\"9.5\" rx=\"2\"/><path d=\"M16.5 9.5h-3a1.75 1.75 0 0 0 0 3.5h3\"/>", // Abrechnung (19.12.2026)
  ruler:"<rect x=\"2\" y=\"6.5\" width=\"16\" height=\"7\" rx=\"1.5\"/><path d=\"M5.5 6.5v2.5M9 6.5v3.5M12.5 6.5v2.5M16 6.5v3.5\"/>", // Einheiten
  bell:"<path d=\"M5 13.5V9a5 5 0 0 1 10 0v4.5l1.5 1.5h-13z\"/><path d=\"M8.5 17.5h3\"/>", // Mitteilungen
  mute:"<path d=\"M5 13.5V9a5 5 0 0 1 7.5-4.3M15 9v4.5l1.5 1.5H7\"/><path d=\"M3 3l14 14\"/>", // Stummgeschaltet
  ban:"<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M4.7 4.7l10.6 10.6\"/>", // Blockiert
  sun:"<circle cx=\"10\" cy=\"10\" r=\"3.2\"/><path d=\"M10 2v2M10 16v2M2 10h2M16 10h2M4.3 4.3l1.4 1.4M14.3 14.3l1.4 1.4M4.3 15.7l1.4-1.4M14.3 5.7l1.4-1.4\"/>", // Erscheinungsbild
  help:"<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M8 8a2 2 0 0 1 4 0c0 1.3-2 1.7-2 3.3M10 14h.01\"/>", // Hilfe
  user:"<circle cx=\"10\" cy=\"7\" r=\"3.2\"/><path d=\"M3.5 17c1.2-3.3 3.6-4.5 6.5-4.5s5.3 1.2 6.5 4.5\"/>", // Konto
  shield:"<path d=\"M10 2.5l6 2.3v4.7c0 4-2.7 6.6-6 7.5-3.3-.9-6-3.5-6-7.5V4.8z\"/>", // Privatsphäre
  phone:"<rect x=\"6\" y=\"2\" width=\"8\" height=\"16\" rx=\"2\"/><path d=\"M9 15h2\"/>", // App und Karte
  call:"<path d=\"M6.3 3H4.5A1.5 1.5 0 0 0 3 4.6C3.3 11 9 16.7 15.4 17a1.5 1.5 0 0 0 1.6-1.5v-1.8a1 1 0 0 0-.7-1l-2.6-.9a1 1 0 0 0-1 .3l-1.1 1.2a10.5 10.5 0 0 1-4.9-4.9L7.9 7.3a1 1 0 0 0 .3-1l-.9-2.6a1 1 0 0 0-1-.7z\"/>", // Anrufen (Ortsdaten)
  info:"<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M10 9v5M10 6.3h.01\"/>", // Hilfe und Info
  send:"<path d=\"M17.5 2.5 9 11M17.5 2.5l-5 15-3.5-6.5-6.5-3.5z\"/>", // Im Chat schicken
  map:"<path d=\"M7.5 3.5 3 5.2v11.3l4.5-1.7 5 1.7 4.5-1.7V3.5l-4.5 1.7z\"/><path d=\"M7.5 3.5v11.3M12.5 5.2v11.3\"/>", // Auf der Karte zeigen
  pin:"<path d=\"M10 17.5s-5.5-5-5.5-9a5.5 5.5 0 0 1 11 0c0 4-5.5 9-5.5 9z\"/><circle cx=\"10\" cy=\"8.5\" r=\"2\"/>", // Ort, Ort zuordnen
  comment:"<path d=\"M4 4.5h12v8.5H9l-3.5 3v-3H4z\"/>", // Kommentare
  like:"<path d=\"M10 17s-6.5-4-6.5-8.6A3.6 3.6 0 0 1 10 6.3a3.6 3.6 0 0 1 6.5 2.1C16.5 13 10 17 10 17z\"/>", // Gefällt mir
  save:"<path d=\"M6.8 3h6.4A1.8 1.8 0 0 1 15 4.8v11.1a.8.8 0 0 1-1.3.6L10 13.4l-3.7 3.1a.8.8 0 0 1-1.3-.6V4.8A1.8 1.8 0 0 1 6.8 3z\"/>", // Merken/Gemerkt (abgerundetes Lesezeichen mit Kerbe, Ferdinand 08.12.2026), Ziel
  friends:"<circle cx=\"7.5\" cy=\"7\" r=\"2.6\"/><circle cx=\"13.6\" cy=\"7.8\" r=\"2.1\"/><path d=\"M2.6 16c.5-2.7 2.4-4.1 4.9-4.1s4.4 1.4 4.9 4.1M12.6 11.9c2.4-.3 4.3.9 4.8 3.4\"/>", // Freunde
  abo:"<circle cx=\"7.5\" cy=\"7\" r=\"2.8\"/><path d=\"M2.5 16c.5-2.8 2.5-4.3 5-4.3s4.500 1.500 5 4.300M12.400 9.300l1.900 1.900 3.300-3.800\"/>", // Abos (abonnierte Creator), Entdecken-Menü von oben
  useradd:"<circle cx=\"7.5\" cy=\"7\" r=\"2.8\"/><path d=\"M2.5 16c.5-2.8 2.5-4.3 5-4.3s4.5 1.5 5 4.3M15 6.5v5M12.5 9h5\"/>", // Einladen, Freundschaftsanfrage
  trip:"<rect x=\"3\" y=\"6.5\" width=\"14\" height=\"10\" rx=\"2\"/><path d=\"M7.5 6.5V5A1.5 1.5 0 0 1 9 3.5h2A1.5 1.5 0 0 1 12.5 5v1.5M3 11h14\"/>", // Reise (Sichtbarkeit)
  globe:"<circle cx=\"10\" cy=\"10\" r=\"7.2\"/><path d=\"M2.8 10h14.4M10 2.8c2 2.1 2.9 4.5 2.9 7.2s-.9 5.1-2.9 7.2c-2-2.1-2.9-4.5-2.9-7.2s.9-5.1 2.9-7.2z\"/>", // Alle, öffentlich
  lock:"<rect x=\"4.5\" y=\"9\" width=\"11\" height=\"8\" rx=\"2\"/><path d=\"M7 9V6.5a3 3 0 0 1 6 0V9\"/>", // Privat
  clock:"<circle cx=\"10\" cy=\"10\" r=\"7.2\"/><path d=\"M10 6v4.3l2.8 1.7\"/>", // Dauer, Uhrzeit
  chev:"<path d=\"M8 5l5 5-5 5\"/>", // Weiter (Pfeil rechts)
  eye:"<path d=\"M1.5 10s3-6 8.5-6 8.5 6 8.5 6-3 6-8.5 6-8.5-6-8.5-6z\"/><circle cx=\"10\" cy=\"10\" r=\"2.5\"/>", // Beobachten, Anzeigen
  cal:"<rect x=\"3\" y=\"4.5\" width=\"14\" height=\"12\" rx=\"2\"/><path d=\"M3 8.5h14M7 3v3M13 3v3\"/>", // Einplanen, Tag
  add:"<path d=\"M10 4.5v11M4.5 10h11\"/>", // Hinzufügen, zur Planung
  ok:"<path d=\"M4.5 10.5l3.6 3.6 7.4-8\"/>", // Gewählt
  route:"<path d=\"M17 3L3 9.2l6 1.8 1.8 6z\"/>", // Route, Navigieren
  edit:"<path d=\"M13.5 3.5l3 3L7 16H4v-3z\"/>", // Bearbeiten
  stops:"<circle cx=\"5\" cy=\"4.5\" r=\"1.8\"/><circle cx=\"5\" cy=\"15.5\" r=\"1.8\"/><path d=\"M5 6.5v7M9.5 4.5h7M9.5 15.5h7M9.5 10h5\"/>", // Tagesplan (Stopps des Tages)
  walk:"<circle cx=\"11\" cy=\"3.8\" r=\"1.5\"/><path d=\"M8 18l2-5 2 2v3M10 13l1-5-3 1-1.5 3M11 8l2 3h2.5\"/>", // Wege zu Fuß zwischen den Stopps
  note:"<path d=\"M5.5 2.5h6l3 3v12h-9z\"/><path d=\"M11.5 2.5v3h3M8 10h4.5M8 13h4.5\"/>", // Details, Notizen
  del:"<path d=\"M4.5 6h11M8 6V4h4v2M6 6l.8 10h6.4L14 6\"/>", // Löschen
  close:"<path d=\"M5 5l10 10M15 5L5 15\"/>", // Schließen
  reply:"<path d=\"M8 5 3.5 9.5 8 14\"/><path d=\"M3.5 9.5H12a4.5 4.5 0 0 1 4.5 4.5v1.5\"/>", // Antworten
  fix:"<path d=\"M12.5 3 17 7.5l-2.2.6-3.4 3.4.2 3.3-1.4 1.4-6.5-6.5 1.4-1.4 3.3.2 3.4-3.4z\"/><path d=\"M6.8 13.2 3 17\"/>", // Fixieren (Nachricht oben anheften)
  plus:"<path d=\"M10 4.5v11M4.5 10h11\"/>", // Mehr/Hinzufügen
  copy:"<rect x=\"7\" y=\"7\" width=\"10\" height=\"10\" rx=\"2\"/><path d=\"M13 7V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h2\"/>", // Kopieren
  sticker:"<path d=\"M16.5 10.5V6a2.5 2.5 0 0 0-2.5-2.5H6A2.5 2.5 0 0 0 3.5 6v8A2.5 2.5 0 0 0 6 16.5h4.5z\"/><path d=\"M16.5 10.5h-3.5a2.5 2.5 0 0 0-2.5 2.5v3.5\"/><path d=\"M7.5 8.5h.01M12 8.5h.01\"/>", // Sticker
  more:"<circle cx=\"5\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"10\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/><circle cx=\"15\" cy=\"10\" r=\"1.3\" fill=\"currentColor\"/>", // Mehr
  days:"<circle cx=\"6.2\" cy=\"6.2\" r=\"3\"/><circle cx=\"13.8\" cy=\"6.2\" r=\"3\"/><circle cx=\"6.2\" cy=\"13.8\" r=\"3\"/><circle cx=\"13.8\" cy=\"13.8\" r=\"3\"/>", // Alle Tage (vier Tageskreise, Ferdinand 19.12.2026)
  group:"<rect x=\"3\" y=\"3\" width=\"6\" height=\"6\" rx=\"1.5\"/><rect x=\"11\" y=\"3\" width=\"6\" height=\"6\" rx=\"1.5\"/><rect x=\"3\" y=\"11\" width=\"6\" height=\"6\" rx=\"1.5\"/><rect x=\"11\" y=\"11\" width=\"6\" height=\"6\" rx=\"1.5\"/>", // Gruppe
  share:"<path d=\"M10 12.5V3M6.5 6.5L10 3l3.5 3.5\"/><path d=\"M5 9.5H4.5v7h11v-7H15\"/>", // Als Link teilen
  download:"<path d=\"M10 3.5v9M6.5 9l3.5 3.5L13.5 9M4 15.5h12\"/>", // In Fotos sichern
  imp:"<path d=\"M10 3v8.5M6.5 8l3.5 3.5L13.5 8\"/><path d=\"M3.5 11.5v4.5h13v-4.5\"/>", // Liste importieren (Datei → Ziel)
  ext:"<path d=\"M11 4h5v5M16 4l-7 7M14 11v5H4V6h5\"/>", // In Google Maps / extern öffnen
  flag:"<path d=\"M5 17.5V3.5M5 4h9.5l-2 3.5 2 3.5H5\"/>", // Melden
  star:"<path d=\"M10 3.2l2 4.2 4.6.6-3.4 3.2.9 4.5L10 13.5l-4.1 2.2.9-4.5L3.4 8l4.6-.6z\"/>", // Bewerten
  roam:"<path d=\"M10 2.5v15M2.5 10h15M7.8 4.7 10 2.5l2.2 2.2M7.8 15.3l2.2 2.2 2.2-2.2M4.7 7.8 2.5 10l2.2 2.2M15.3 7.8l2.2 2.2-2.2 2.2\"/>", // Stöbern: Karte frei, ohne Reise
  compass:"<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"m13 7-1.8 4.2L7 13l1.8-4.2z\"/>", // Entdecken, Inspiration
  mail:"<rect x=\"2.5\" y=\"4.5\" width=\"15\" height=\"11\" rx=\"2\"/><path d=\"M2.5 6l7.5 5 7.5-5\"/>", // Einladung
  bild:"<rect x=\"3\" y=\"4.5\" width=\"14\" height=\"11\" rx=\"2.2\"/><circle cx=\"7.4\" cy=\"8.4\" r=\"1.3\"/><path d=\"M3.4 14l4-3.6 2.9 2.4 2.6-2.2 3.8 3.2\"/>", // Foto aus der Mediathek
  sync:"<path d=\"M16 10a6 6 0 1 1-1.8-4.3M16 3.5v3.2h-3.2\"/>", // Abgleichen
  sort:"<path d=\"M6.5 16.5v-13M3.5 6.5l3-3 3 3M13.5 3.5v13M10.5 13.5l3 3 3-3\"/>", // Sortieren
  filter:"<path d=\"M3 5h14M5.5 10h9M8 15h4\"/>", // Filtern (Kategorien)
  camera:"<path d=\"M3 6.5h3l1.5-2h5l1.5 2h3v9.5H3z\"/><circle cx=\"10\" cy=\"11\" r=\"3\"/>", // Foto
  again:"<path d=\"M4 10a6 6 0 1 0 2-4.5M4 4v3h3\"/>", // Nochmal besuchen, wieder aufnehmen
  back:"<path d=\"M12 5l-5 5 5 5\"/>", // Zurück (in die Wunschliste)
  park:"<rect x=\"3\" y=\"4\" width=\"14\" height=\"4\" rx=\"1\"/><path d=\"M4.5 8v7.5h11V8M8 11h4\"/>", // Zurückstellen
  hotel:"<path d=\"M2.5 15.5v-10M2.5 12.5h15v3M17.5 12.5V10a2 2 0 0 0-2-2H9v4.5\"/><circle cx=\"5.8\" cy=\"9.6\" r=\"1.6\"/>", // Hotel
  event:"<rect x=\"3\" y=\"4.5\" width=\"14\" height=\"12\" rx=\"2\"/><path d=\"M7 3v3M13 3v3M10 8.6l1.1 2.2 2.4.3-1.8 1.6.5 2.4-2.2-1.2-2.2 1.2.5-2.4-1.8-1.6 2.4-.3z\"/>", // Events (Konzerte, Sport, Theater)
  voice:"<rect x=\"7\" y=\"2.5\" width=\"6\" height=\"10\" rx=\"3\"/><path d=\"M4.5 9.5a5.5 5.5 0 0 0 11 0M10 15v2.5\"/>", // Sprachnachricht aufnehmen (Mikrofon; im Chat gibt es kein Diktieren, Wellen = Sprach-KI)
  play:"<path d=\"M6.5 4.3v11.4l9.3-5.7z\"/>", // Abspielen (gefüllt per icf)
  poll:"<path d=\"M4.5 16.5v-6M10 16.5v-13M15.5 16.5v-9\"/>", // Abstimmung
  pause:"<path d=\"M5.8 4.5h2.8v11H5.8zM11.4 4.5h2.8v11h-2.8z\"/>", // Anhalten (gefüllt per icf)
  plane:"<path d=\"M17.2 3.2c-.7-.7-1.9-.6-2.6.1l-3 3-7.1-2-1.4 1.4 5.8 3.5-2.9 3-2.3-.4-1.1 1.1 2.9 1.7 1.7 2.9 1.1-1.1-.4-2.3 3-2.9 3.5 5.8 1.4-1.4-2-7.1 3-3c.7-.7.8-1.9.1-2.6z\"/>" // Flug
};
// ic("send") – Linie; icf("like") – gefüllt (aktiv); cls z. B. "ii" für Symbole im Fließtext
function ic(n, cls, fill){ return "<svg"+(cls ? " class=\""+cls+"\"" : "")+" viewBox=\"0 0 20 20\" fill=\""+(fill||"none")+"\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+IC[n]+"</svg>"; }
function icf(n, cls){ return ic(n, cls, "currentColor"); }

/* ---------- Bewegung: Pop-ups gehen am angetippten Knopf auf (und schließen sofort), Seiten der Leiste kommen aus der
   Richtung des Reiters. Reine Darstellung: der Zustand (hidden) wechselt sofort wie bisher; beim Schließen einer Seite blendet
   nur ihre leere Fläche aus (Kopie ohne Inhalt und IDs). Bei „Bewegung reduzieren“ (iOS-Einstellung) entfällt alles. ---------- */
var FX = (function(){
  var RM = window.matchMedia ? matchMedia("(prefers-reduced-motion: reduce)") : {matches:false};
  var tap = {x:0, y:0, t:0};
  document.addEventListener("pointerdown", function(e){ tap = {x:e.clientX, y:e.clientY, t:Date.now(), el:e.target && e.target.closest ? e.target.closest("button,[role=button],[data-act]") : null}; }, true);
  // Seiten der Leiste → Reiter (für die Richtung beim Wechsel)
  var PAGES = {lsView:"tbList", dcView:"tbDisc", gsView:"tbSearch", chView:"tbChat", ntView:"bellBtn", profView:"tbProf"};
  var hold = 0;   // > 0: Übergänge kurz aus (Zurückwischen stellt Seiten ohne Bewegung um, siehe swbQuiet)
  function off(){ return RM.matches || hold > 0; }
  function kind(el){ var c = el.classList; if(!c) return "";
    if(c.contains("acpg-gh") || c.contains("swb-gh")) return "";   // Kopie für Seitenübergänge (Konto): nie selbst einblenden, sonst blitzt der Hintergrund durch
    if(c.contains("nc-over")) return "";   // Neuer Chat: Seiten von rechts schieben sich selbst herein (08o-neuer-chat.js), nicht von unten
    if(c.contains("pop") || c.contains("acctpop") || c.contains("supop") || c.contains("cfpop")) return "ov";
    if(c.contains("tripmenu") || c.contains("addmenu") || c.contains("layers")) return "menu";
    if(PAGES[el.id]) return "page";
    if(el.id==="pvLayer") return "photo";
    return ""; }
  function layer(){ var l = document.getElementById("fxL"); if(!l){ l = document.createElement("div"); l.id = "fxL"; l.setAttribute("aria-hidden", "true"); l.inert = true; document.body.appendChild(l); } return l; }
  function tabTap(){ return Date.now() - tap.t < 700 && !!(tap.el && tap.el.closest && tap.el.closest(".tabbar,#tabbar")); }
  function later(el, cls, ms){ clearTimeout(el["_fx"+cls]); el["_fx"+cls] = setTimeout(function(){ settle(el, cls); }, ms); }
  /* Einblend-Klasse entfernen, ohne dass eine andere Animation neu startet (Ferdinand 09.12.: „zuckt beim Öffnen“): .fx-in überschreibt die
     Grund-Animation (z. B. .addmenu → amin). Fällt die Klasse weg, wechselt animation-name zurück und der Browser spielt die Grund-Animation
     ein zweites Mal ab – das Menü blendete nach 0,38 s erneut ein. Daher: wechselt der Name beim Entfernen, bleibt das Element ruhig
     (animation:none), bis es das nächste Mal geöffnet wird (unrest). */
  function anOf(n){ return getComputedStyle(n).animationName; }
  function settle(el, cls){ if(!el.classList.contains(cls)) return; var L = [el].concat(Array.prototype.slice.call(el.children, 0, 6)), b = L.map(anOf);
    el.classList.remove(cls);
    L.forEach(function(n, i){ var a = anOf(n); if(a!=="none" && a!==b[i]){ n.style.setProperty("animation", "none", "important"); n.setAttribute("data-fxrest", ""); } }); }
  function unrest(el){ if(!el || !el.querySelectorAll) return; [el].concat(Array.prototype.slice.call(el.querySelectorAll(":scope > [data-fxrest]"))).forEach(function(n){ if(n.hasAttribute("data-fxrest") && !n.hasAttribute("data-fxstill")){ /* data-fxstill: steht ruhig da (fxStill, Rückkehr) */ n.style.removeProperty("animation"); n.removeAttribute("data-fxrest"); } }); }
  // Kopie zum Ausblenden: Eingaben, Haken und Scrollstellen wie im Original, keine IDs (sonst fände $() die Kopie)
  function ghost(el, deep){
    var g = el.cloneNode(deep), all = deep ? el.querySelectorAll("*") : [];
    if(all.length > 2500 || (deep && el.getElementsByTagName("img").length > 30)) return null;   // sehr große Listen: lieber ohne Kopie
    g.removeAttribute("id"); g.removeAttribute("hidden"); g.classList.remove("fx-in", "fx-pg", "fx-pgc");
    var gal = deep ? g.querySelectorAll("*") : [], sc = [];
    for(var i = 0; i < all.length && i < gal.length; i++){ var o = all[i], n = gal[i];
      if(n.id) n.removeAttribute("id");
      if(o.scrollTop || o.scrollLeft) sc.push([n, o.scrollTop, o.scrollLeft]);
      if(o.tagName==="INPUT" || o.tagName==="TEXTAREA" || o.tagName==="SELECT"){ try { if(o.type==="checkbox" || o.type==="radio") n.checked = o.checked; else if(o.type!=="file") n.value = o.value; } catch(e){} } }
    var cs = getComputedStyle(el); g.style.zIndex = cs.zIndex;
    layer().appendChild(g); g.scrollTop = el.scrollTop;
    sc.forEach(function(s){ s[0].scrollTop = s[1]; s[0].scrollLeft = s[2]; });
    return g;
  }
  function done(g, ms){ setTimeout(function(){ if(g.parentNode) g.parentNode.removeChild(g); }, ms); }
  var prevPg = {i:-1, t:0};
  function tbIdx(id){ return Array.prototype.indexOf.call(document.querySelectorAll("#tabbar .tb"), document.getElementById(id)); }
  function out(el, k){
    if(k==="page") prevPg = {i:tbIdx(PAGES[el.id]), t:Date.now()};
    if(off() || !el.isConnected || !el.offsetWidth || !el.animate) return;
    if(k==="page" && tabTap()) return;   // R6-1: Reiterwechsel sofort, ohne ausblendende Fläche
    if(k==="page"){   // nur die leere Fläche blendet aus, darunter erscheint die Karte (folgt gleich eine andere Seite, entfällt sie)
      var p = ghost(el, false); if(!p) return; p.classList.add("fx-pgbg"); prevPg.g = p;
      p.animate([{opacity:1}, {opacity:0}], {duration:240, easing:"ease-out", fill:"forwards"}); done(p, 260); return; }
    // Pop-ups und Menüs schließen sofort: eine ausblendende Kopie tauchte auf dem iPhone nach dem Verschwinden kurz wieder auf
    // (Zucken – neue Ebene, Bilder neu dekodiert, Stile über IDs fehlten). Ferdinand, 27.10.2026.
  }
  function from(card, menu){   // Startpunkt der Öffnung: der gerade angetippte Knopf (sonst leicht von unten)
    var s = card.style;
    if(Date.now() - tap.t > 900){ s.setProperty("--fxdx", "0px"); s.setProperty("--fxdy", "14px"); s.setProperty("--fxs", ".94"); return; }
    var r = card.getBoundingClientRect();
    if(!menu){ var dx = tap.x - (r.left + r.width/2), dy = tap.y - (r.top + r.height/2);
      s.setProperty("--fxdx", Math.round(dx*.42)+"px"); s.setProperty("--fxdy", Math.round(dy*.42)+"px"); s.setProperty("--fxs", ".78"); return; }
    // R3-10: kleine Menüs wachsen als Ganzes federnd aus dem Knopf (Ursprung = Tippunkt, kein Versatz)
    var b = tap.el && tap.el.isConnected ? tap.el.getBoundingClientRect() : null, x = b && b.width ? b.left + b.width/2 : tap.x, y = b && b.height ? b.top + b.height/2 : tap.y;
    var L = getComputedStyle(card).position==="fixed" ? card.offsetLeft : r.left, T0 = getComputedStyle(card).position==="fixed" ? card.offsetTop : r.top;   // ohne laufende Verwandlung messen
    s.transformOrigin = Math.round(x - L)+"px "+Math.round(y - T0)+"px";
    s.setProperty("--fxdx", "0px"); s.setProperty("--fxdy", "0px"); s.setProperty("--fxs", ".42");
  }
  function into(el, k){
    unrest(el);
    if(off()) return;
    if(k==="page"){
      // R6-1 (Ferdinand 09.12.): Reiter in der Leiste antippen = SOFORT wie iOS, nur die Auswahl gleitet (Schieben nur beim Wischen)
      if(tabTap()){ if(prevPg.g && prevPg.g.parentNode) prevPg.g.parentNode.removeChild(prevPg.g); prevPg.g = null; return; }
      // vorher offene Seite (wurde gerade geschlossen) oder sonst der aktive Reiter, meist die Karte
      var a = Date.now() - prevPg.t < 120 ? prevPg.i : Array.prototype.indexOf.call(document.querySelectorAll("#tabbar .tb"), document.querySelector("#tabbar .tb.on")),
          b = tbIdx(PAGES[el.id]), dir = a < 0 || b < 0 || a===b ? 0 : (b > a ? 1 : -1);
      el.style.setProperty("--fxx", (dir*28)+"px");
      // von Seite zu Seite: Fläche bleibt stehen, nur der Inhalt gleitet; von der Karte: die ganze Seite blendet ein
      if(Date.now() - prevPg.t < 120 && prevPg.g){ if(prevPg.g.parentNode) prevPg.g.parentNode.removeChild(prevPg.g); prevPg.g = null; el.classList.add("fx-pgc"); later(el, "fx-pgc", 420); }
      else { el.classList.add("fx-pg"); later(el, "fx-pg", 420); }
      return; }
    if(k==="menu"){ if(UPANIM[getComputedStyle(el).animationName]){ upPre(el); return; }   // Menü als Bereich von unten (Reise-Menü, Werkzeuge, Etappen-Menü): fährt selbst von unten ein (Feder ab dem ersten Bild), nicht zusätzlich aus dem Knopf
      from(el, true); el.classList.add("fx-in"); later(el, "fx-in", 380); return; }
    var c = el.firstElementChild;
    if(c && k==="ov") Promise.resolve().then(function(){ upPre(el.firstElementChild); });   // nach dem Aufbau des Inhalts, vor dem ersten Bild
    // EIN Weg für jeden Bereich von unten (BEWEGUNG.md Block 2, 10.12.2026): fährt einmal beim Öffnen mit der Feder ein, nicht bei jedem Neuzeichnen
    if(c && buIs(el, c)){ shIn(c); return; }
    if(c) from(c); else { el.style.setProperty("--fxdx", "0px"); el.style.setProperty("--fxdy", "14px"); }
    el.classList.add("fx-in"); later(el, "fx-in", 460);
  }
  /* Foto-Vollbild: das Foto fliegt aus dem angetippten Vorschaubild auf volle Größe (Ecken und Ausschnitt gleiten mit)
     und beim Schließen – auch nach dem Herunterziehen – zurück an seinen Platz. Ohne passendes Vorschaubild: weich ein/aus. */
  var EASE = "cubic-bezier(.2,.9,.24,1)";
  function contain(r, ar){ var w = r.width, h = r.height; if(!ar || !w || !h) return r; if(w/h > ar) w = h*ar; else h = w/ar;
    return {left:r.left + (r.width - w)/2, top:r.top + (r.height - h)/2, width:w, height:h}; }
  function onScreen(el){ if(!el || !el.isConnected || el.closest("#pvLayer,#fxL,[hidden]")) return null; var r = el.getBoundingClientRect();
    if(r.width < 8 || r.height < 8 || r.bottom < 0 || r.top > innerHeight || r.right < 0 || r.left > innerWidth) return null;
    var cs = getComputedStyle(el); if(cs.visibility==="hidden" || +cs.opacity===0) return null; return r; }
  // Vorschaubild desselben Fotos (gleiche ID oder Adresse), bevorzugt das zuletzt angetippte
  function thumbOf(key, src){
    var best = null, bd = 1e9, near = Date.now() - tap.t < 1500;
    Array.prototype.forEach.call(document.getElementsByTagName("img"), function(im){
      if(!im.getAttribute("src") || !(im.getAttribute("data-ph")===key || (src && im.getAttribute("src")===src))) return;
      var r = onScreen(im); if(!r) return;
      var d = near ? Math.abs(r.left + r.width/2 - tap.x) + Math.abs(r.top + r.height/2 - tap.y) : 0; if(d < bd){ bd = d; best = im; } });
    return best;
  }
  function cur(L){ var tr = L.querySelector(".pv-track"); if(!tr || !tr.children.length) return null;
    var s = tr.children[Math.max(0, Math.min(tr.children.length - 1, Math.round(tr.scrollLeft / Math.max(1, tr.clientWidth))))], im = s && s.querySelector("img");
    return im ? {slide:s, img:im, key:s.getAttribute("data-v") || "", src:im.getAttribute("src") || ""} : null; }
  function flyEl(src, r, rad){ var f = document.createElement("div"); f.className = "fx-fly";
    f.style.cssText = "left:"+r.left+"px;top:"+r.top+"px;width:"+r.width+"px;height:"+r.height+"px;border-radius:"+(rad||"0px");
    var i = document.createElement("img"); i.src = src; i.alt = ""; f.appendChild(i); return f; }
  function frame(r, rad){ return {left:r.left+"px", top:r.top+"px", width:r.width+"px", height:r.height+"px", borderRadius:rad||"0px"}; }
  function amb(L){ var a = L.querySelector(".pv-amb"), c = cur(L); if(!a || !c) return; var s = c.img.getAttribute("src") || "";
    if(!s){ a.removeAttribute("src"); return; } if(a.getAttribute("src")===s) return;
    if(off() || !a.getAttribute("src")){ a.src = s; return; }
    a.style.opacity = "0"; setTimeout(function(){ a.src = s; a.style.opacity = ""; }, 160); }
  function phIn(L){
    if(off()) { requestAnimationFrame(function(){ amb(L); }); return; }
    L.classList.add("fx-flying"); var t0 = Date.now();
    var go = function(n){
      if(L.hidden) { L.classList.remove("fx-flying"); return; }
      var c = cur(L);
      // Bild kommt gleich aus dem Fotospeicher: kurz warten (höchstens ~250 ms), dann ohne Flug einblenden
      if(c && !c.img.naturalWidth && n < 15){ requestAnimationFrame(function(){ go(n+1); }); return; }
      amb(L);
      var th = c && thumbOf(c.key, c.src), tr = th && th.getBoundingClientRect();
      var chrome = L.querySelectorAll(".pv-wrap > :not(.pv-track), .pv-amb");
      if(!th || !c.img.naturalWidth || Date.now() - t0 > 600){
        L.classList.remove("fx-flying");
        L.animate([{opacity:0}, {opacity:1}], {duration:200, easing:"ease-out"});
        var w = L.querySelector(".pv-wrap"); if(w) w.animate([{transform:"scale(.94)"}, {transform:"none"}], {duration:260, easing:EASE});
        return; }
      var rad = getComputedStyle(th).borderRadius, to = contain(c.slide.getBoundingClientRect(), c.img.naturalWidth / c.img.naturalHeight);
      var f = flyEl(th.currentSrc || th.src, tr, rad); L.insertBefore(f, L.querySelector(".pv-wrap"));
      th.style.visibility = "hidden";
      L.animate([{backgroundColor:"rgba(0,0,0,0)"}, {backgroundColor:"#000"}], {duration:320, easing:"ease-out"});
      Array.prototype.forEach.call(chrome, function(e){ e.animate([{opacity:0}, {opacity:0, offset:.45}, {opacity:1}], {duration:380, easing:"ease-out"}); });
      api.last = {d:"in", from:Math.round(tr.width), to:Math.round(to.width)};
      var a = f.animate([frame(tr, rad), frame(to, "0px")], {duration:380, easing:EASE, fill:"forwards"});
      var end = function(){ th.style.visibility = ""; L.classList.remove("fx-flying"); if(f.parentNode) f.parentNode.removeChild(f); };
      a.onfinish = end; setTimeout(end, 700);
    };
    requestAnimationFrame(function(){ go(0); });
  }
  function phOut(L){
    var c = cur(L), bg = L.style.background, m = /rgba?\([^)]*,\s*([\d.]+)\)/.exec(bg || ""), a0 = m ? +m[1] : 1;
    L.style.background = ""; L.classList.remove("fx-flying");
    if(off() || !c || !c.img.naturalWidth || !L.offsetWidth){ api.last = {d:"skip", why:off() ? "off" : !c ? "nocur" : !c.img.naturalWidth ? "noimg" : "nolayer"}; return; }
    var from = contain(c.img.getBoundingClientRect(), c.img.naturalWidth / c.img.naturalHeight);
    var bd = document.createElement("div"); bd.className = "fx-pvbg"; var am = L.querySelector(".pv-amb");
    if(am && am.getAttribute("src")){ var ac = am.cloneNode(false); ac.removeAttribute("id"); bd.appendChild(ac); }
    var f = flyEl(c.img.currentSrc || c.img.src, from, "0px"); layer().appendChild(bd); layer().appendChild(f);
    var fin = function(){ [bd, f].forEach(function(e){ if(e.parentNode) e.parentNode.removeChild(e); }); };
    // Ziel erst nach dem Schließen suchen: dann ist die Ansicht darunter (Ortskarte, Liste, Rückblick) wieder aufgebaut
    requestAnimationFrame(function(){
      var th = thumbOf(c.key, c.src), tr = th && th.getBoundingClientRect();
      bd.animate([{opacity:a0}, {opacity:0}], {duration:th ? 340 : 220, easing:"ease-out", fill:"forwards"});
      api.last = {d:"out", from:Math.round(from.width), to:th ? Math.round(tr.width) : 0};
      if(th){ var rad = getComputedStyle(th).borderRadius; th.style.visibility = "hidden";
        var an = f.animate([frame(from, "0px"), frame(tr, rad)], {duration:340, easing:EASE, fill:"forwards"});
        var end = function(){ th.style.visibility = ""; fin(); }; an.onfinish = end; setTimeout(end, 650); }
      else { f.animate([{opacity:1, transform:"none"}, {opacity:0, transform:a0 < 1 ? "translateY(60px) scale(.9)" : "scale(.92)"}], {duration:220, easing:"ease-in", fill:"forwards"}); setTimeout(fin, 260); }
    });
  }
  document.addEventListener("scroll", function(e){ var t = e.target; if(!t || t.id!=="pvTrack") return; clearTimeout(t._fxa); t._fxa = setTimeout(function(){ var L = document.getElementById("pvLayer"); if(L && !L.hidden) amb(L); }, 120); }, true);
  /* Reiter (Reisen · Beobachtet · Ziele …, Orte · Highlights · Fotos, Follower · Gefolgt …): waagerecht wischen wechselt zum
     Nachbar-Reiter, der Inhalt folgt dem Finger. Beim Wechsel – gewischt oder angetippt – gleitet der neue Inhalt aus der Richtung
     des Reiters herein. Gilt auf den Seiten der Leiste und in Pop-ups mit Reitern; nicht im Tagesplan (dort wischen Zeilen). */
  var BOX = ".profview,.pop-card,.ag-card";
  function tabsIn(box){ var ls = box.querySelectorAll("[role=tablist]");
    for(var i = 0; i < ls.length; i++){ var t = ls[i].querySelectorAll("[role=tab][data-act]"); if(t.length > 1 && ls[i].offsetWidth && !ls[i].closest("[hidden]")) return {list:ls[i], tabs:Array.prototype.slice.call(t)}; }
    return null; }
  function selIdx(T){ for(var i = 0; i < T.tabs.length; i++) if(T.tabs[i].getAttribute("aria-selected")==="true") return i; return -1; }
  // was unter den Reitern steht: die folgenden Geschwister des Reiter-Blocks (auf Ebene der Seite/Karte)
  function below(box, T){ var a = T.list; while(a.parentElement && a.parentElement!==box) a = a.parentElement; var out = [];
    if(a.parentElement!==box) return out; for(var n = a.nextElementSibling; n; n = n.nextElementSibling) if(!/^(SCRIPT|STYLE)$/.test(n.tagName) && getComputedStyle(n).position!=="fixed") out.push(n); return out; }
  function boxOf(el){ var b = el && el.closest && el.closest(BOX); if(!b) return null; if(b.closest("#chView.conv,#sheet,#pvLayer,#fxL")) return null; return b; }
  // Effekte R6-6: neuer Inhalt schiebt sich aus der Richtung des Reiters herein (nach einem Wisch von dort, wo er neben dem alten lag)
  var slide0 = null;
  // Freunde-Bereich (Ferdinand 10.12.2026): Inhalt wechselt sofort, ohne Bewegung; nur die Kapsel gleitet
  function still(box){ return box.matches("[data-fr]"); }
  function slideIn(box, dir){ if(off() || !dir || still(box)) return; var T = tabsIn(box); if(!T) return; var x0 = slide0!=null ? slide0 : dir * Math.min(innerWidth, 520) * .45; slide0 = null;
    below(box, T).forEach(function(n){ n.animate([{transform:"translateX("+x0.toFixed(1)+"px)", opacity:.35}, {transform:"none", opacity:1}], {duration:360, easing:"cubic-bezier(.32,.72,0,1)"}); }); }
  // angetippt oder gewischt: nach dem Neuzeichnen hereingleiten lassen
  document.addEventListener("click", function(e){ var b = e.target.closest && e.target.closest("[role=tab][data-act]"), box = b && boxOf(b); if(!box) return;
    var T = tabsIn(box); if(!T || T.tabs.indexOf(b) < 0) return; var a = selIdx(T), n = T.tabs.indexOf(b); if(a < 0 || a===n) return;
    var dir = n > a ? 1 : -1, act = b.getAttribute("data-act"), lr = T.list.getBoundingClientRect(), or = T.tabs[a].getBoundingClientRect();
    var rel = {x:or.left - lr.left, y:or.top - lr.top, w:or.width, h:or.height};
    setTimeout(function(){ var nb = document.querySelector("[role=tab][aria-selected=true][data-act=\""+act+"\"]"), bx = box.isConnected ? box : boxOf(nb);
      if(bx) slideIn(bx, dir); if(nb) pill(nb.closest("[role=tablist]"), nb, rel); }, 0); }, true);
  // Auswahl im Reiter gleitet vom alten zum neuen Reiter (statt umzuspringen)
  function pill(list, sel, r0){ if(off() || !list || !sel.animate) return;
    var cs = getComputedStyle(sel); if(!cs.backgroundColor || cs.backgroundColor==="rgba(0, 0, 0, 0)" || cs.backgroundColor==="transparent") return;
    var lr = list.getBoundingClientRect(), nr = sel.getBoundingClientRect(), p = document.createElement("i"); p.className = "fx-pill"; p.setAttribute("aria-hidden", "true");
    p.style.cssText = "left:"+(nr.left - lr.left - list.clientLeft)+"px;top:"+(nr.top - lr.top - list.clientTop)+"px;width:"+nr.width+"px;height:"+nr.height+"px;background:"+cs.backgroundColor+";border-radius:"+cs.borderRadius+";box-shadow:"+cs.boxShadow;
    list.classList.add("fx-seg"); list.insertBefore(p, list.firstChild);
    var a = p.animate([{transform:"translate("+(r0.x - (nr.left - lr.left))+"px,"+(r0.y - (nr.top - lr.top))+"px)", width:r0.w+"px", height:r0.h+"px"}, {transform:"none", width:nr.width+"px", height:nr.height+"px"}], {duration:300, easing:"cubic-bezier(.3,1.25,.4,1)"});
    var end = function(){ if(p.parentNode) p.parentNode.removeChild(p); list.classList.remove("fx-seg"); }; a.onfinish = end; setTimeout(end, 500); }
  // horizontal scrollbare Bereiche, Eingaben, Karten und Zeilen mit eigener Wischgeste bleiben unberührt
  function blocked(t, box){ if(t.closest("input,textarea,select,[contenteditable],canvas,.maplibregl-map,.wm-box,.swc,.stc,.nt-sw,.ls-sw,.grip,.pv-track,[role=tablist],[role=slider],.dc-reel")) return true;
    for(var n = t; n && n!==box; n = n.parentElement){ if(n.scrollWidth > n.clientWidth + 2){ var ox = getComputedStyle(n).overflowX; if(ox==="auto" || ox==="scroll") return true; } } return false; }
  var sg = null;
  document.addEventListener("touchstart", function(e){ sg = null; if(e.touches.length!==1) return; var t = e.touches[0], box = boxOf(e.target); if(!box || blocked(e.target, box)) return;
    if(t.clientX < 18 || t.clientX > innerWidth - 18) return;   // Ränder gehören iOS (Zurück-Geste in Safari)
    var T = tabsIn(box); if(!T || selIdx(T) < 0 || t.clientY < T.list.getBoundingClientRect().bottom) return;   // nur der Inhalt unter den Reitern
    sg = {x:t.clientX, y:t.clientY, t:Date.now(), box:box, T:T, i:selIdx(T), mode:0, dx:0, els:null, v:[]}; }, {passive:true});
  document.addEventListener("touchmove", function(e){ if(!sg) return; if(e.touches.length!==1){ swEnd(true); return; }
    var t = e.touches[0], dx = t.clientX - sg.x, dy = t.clientY - sg.y;
    if(!sg.mode){ if(Math.abs(dx) < 10 && Math.abs(dy) < 10) return; sg.mode = Math.abs(dx) > Math.abs(dy)*1.4 ? 1 : -1; if(sg.mode < 0){ sg = null; return; }
      sg.els = below(sg.box, sg.T); }
    if(e.cancelable) e.preventDefault();
    var nxt = sg.i + (dx < 0 ? 1 : -1), edge = nxt < 0 || nxt >= sg.T.tabs.length;
    sg.dx = edge ? dx*.18 : dx;   // folgt dem Finger 1:1 (Effekte R6-6); am Rand nur ein kleiner Gummiband-Zug
    var now = Date.now(); sg.v.push([now, dx]); while(sg.v.length > 2 && now - sg.v[0][0] > 100) sg.v.shift();
    if(!off() && !still(sg.box)) sg.els.forEach(function(n){ n.style.transition = "none"; n.style.transform = "translateX("+sg.dx+"px)"; n.style.opacity = String(1 - Math.min(.35, Math.abs(sg.dx)/innerWidth*.6)); });
  }, {passive:false});
  function swEnd(cancel){ var g = sg; sg = null; if(!g || g.mode!==1) return;
    var dx = g.dx, nxt = g.i + (dx < 0 ? 1 : -1), a = g.v[0], z = g.v[g.v.length - 1], v = a && z && z[0] > a[0] && Date.now() - z[0] < 120 ? Math.abs(z[1] - a[1]) / (z[0] - a[0]) * (((z[1] - a[1]) < 0) === (dx < 0) ? 1 : -1) : 0;
    var go = !cancel && nxt >= 0 && nxt < g.T.tabs.length && wischGo(Math.abs(dx), innerWidth, v);   // REGEL Wisch-Schwelle (R6-4)
    (g.els || []).forEach(function(n){ n.style.transition = go ? "" : "transform .25s cubic-bezier(.2,.8,.2,1), opacity .25s ease"; n.style.transform = ""; n.style.opacity = "";
      if(!go) setTimeout(function(){ n.style.transition = ""; }, 260); });
    if(go){ slide0 = (dx < 0 ? 1 : -1) * innerWidth + dx; eatClick = Date.now(); g.T.tabs[nxt].click(); if(navigator.vibrate) navigator.vibrate(5); } }
  var eatClick = 0;
  document.addEventListener("touchend", function(){ swEnd(false); }, {passive:true});
  document.addEventListener("touchcancel", function(){ swEnd(true); }, {passive:true});
  // nach einem Wisch kein versehentlicher Klick auf das, was unter dem Finger lag
  document.addEventListener("click", function(e){ if(Date.now() - eatClick < 350 && e.isTrusted){ e.stopPropagation(); e.preventDefault(); } }, true);
  // Fokus in ein gerade aufgehendes Pop-up (Suchfeld u. ä.): sofort an die Endposition und nur einblenden, damit iOS das Feld
  // nicht an der Zwischenposition der Animation sucht und die Seite verschiebt (siehe kbPin)
  document.addEventListener("focusin", function(e){ var t = e.target, ov = t && t.closest && /^(INPUT|TEXTAREA)$/.test(t.tagName) && !/^(button|submit|checkbox|radio|range|file|color)$/.test(t.type) && t.closest(".fx-in"); if(ov) ov.classList.add("fx-fade"), later(ov, "fx-fade", 460); }, true);
  // hidden abfangen: vor dem Verstecken die Kopie anlegen, nach dem Zeigen die Einblendung starten
  var HD = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "hidden");
  if(HD && HD.set && HD.configurable) Object.defineProperty(HTMLElement.prototype, "hidden", {configurable:true, enumerable:HD.enumerable, get:HD.get, set:function(v){
    var was = !!HD.get.call(this), k = !!v!==was && this.isConnected ? kind(this) : "";
    if(k && v){ try { if(k==="photo") phOut(this); else out(this, k); } catch(e){} }
    HD.set.call(this, v);
    if(k && !v){ try { if(k==="photo") phIn(this); else into(this, k); } catch(e){} }
  }});
  // neu angelegte Pop-ups (beim ersten Öffnen ohne hidden-Wechsel, z. B. Rückfrage, Einplanen, Konto erstellen)
  try { new MutationObserver(function(ms){ ms.forEach(function(m){ Array.prototype.forEach.call(m.addedNodes, function(n){
    if(n.nodeType!==1 || n.hidden || n.parentNode!==document.body) return; upPre(n); var k = kind(n);   // Bereich von unten (z. B. Etappen-Menü .lm-sheet): Feder vor dem ersten Bild
    if(k==="ov") into(n, "ov");
    else if(k==="menu" && Date.now() - tap.t < 600) into(n, "menu"); /* R3-10: neu angelegte Menüs am Knopf (jpMenu …) wachsen aus dem Knopf */ }); }); }).observe(document.body || document.documentElement, {childList:true}); } catch(e){}
  var api = {
    out:function(el){ try { var k = kind(el) || (el.classList && el.classList.contains("addmenu") ? "menu" : "ov"); out(el, k); } catch(e){} },   // vor remove() aufrufen
    into:function(el){ try { into(el, kind(el) || "ov"); } catch(e){} },
    off:off, last:null, unrest:unrest,
    hold:function(d){ hold = Math.max(0, hold + d); },
    // Reiter-Wischen und Zurückwischen (swb): nach rechts gewischt und links gibt es noch einen Reiter → der Reiter gewinnt; sonst Zurück
    tabPrev:function(){ return !!(sg && sg.i > 0); },
    tabStop:function(){ if(sg) swEnd(true); },
    // Seitenwischen (21b): gibt es in Wischrichtung (1 = nächster, -1 = voriger) noch einen Reiter? Dann gewinnt der Reiter
    tabCan:function(dir){ if(!sg) return false; var n = sg.i + dir; return n >= 0 && n < sg.T.tabs.length; }
  };
  return api;
})();

/* Einfahr-Animationen der Bereiche von unten (alle ganz von unten, translateY(100%)). Früher je Bereich eigenes Tempo (UPV 1050 px/s, shup 40 %
   mit Einblenden) – seit 10.12.2026 nur noch die Feder (UPSPR), ein Weg für alle (BEWEGUNG.md Block 2). */
var UPANIM = {lmUp:1, srup:1, cardup:1};
/* Ist das ein Bereich von unten auf eigener Fläche? Pop-up mit Kopf (.pop-head/.sh-head), .sh-on mit .sh-card, .bupop (Freunde, Mitreisende …) */
function buIs(el, c){ if(!el || !c || !c.classList) return false; var L = el.classList;
  return (c.classList.contains("pop-card") && !!c.querySelector(":scope > .pop-head, :scope > .sh-head")) || (L.contains("sh-on") && c.classList.contains("sh-card")) || (L.contains("bupop") && c.classList.contains("ag-card")) || (el.id==="cfPop" && c.classList.contains("cfc")); }
/* FAHRPROFIL WIE APPLE KARTEN (Ferdinand 10.12.2026, ersetzt 1050 px/s): Bereiche von unten (und der Bereich von oben) fahren mit einer Feder
   ohne Nachschwingen (kritisch gedämpft, Ansprechzeit UPSPR.r), fast gleiche Dauer (UPSPR.T) egal wie weit, weicher Start, langer sanfter Auslauf.
   Beim Loslassen übernimmt die Feder das Fingertempo (upEase(v) mit v = Anteil der Reststrecke je Sekunde), höchstens so viel, dass nichts überschießt.
   Als CSS-Kurve linear(…) (Safari ab 17.2); ohne Unterstützung bleibt die Apple-Kurve. */
var UPSPR = {r:.55, T:.65}, UPLIN = (function(){ try { return !!(window.CSS && CSS.supports("transition-timing-function", "linear(0, 1)")); } catch(e){ return false; } })();
function upEase(vf){ if(!UPLIN) return "cubic-bezier(.32,.72,0,1)"; var w = 2 * Math.PI / UPSPR.r, v = Math.max(0, Math.min(+vf || 0, w)), T = UPSPR.T, N = 26, pts = [];
  var x = function(t){ return 1 - (1 + (w - v) * t) * Math.exp(-w * t); }, xe = x(T);
  for(var i = 0; i <= N; i++){ var u = i / N, tt = T * u * u; pts.push((x(tt) / xe).toFixed(4)+" "+(u * u * 100).toFixed(2)+"%"); }   // dichter am Anfang (dort ändert sich am meisten)
  return "linear("+pts.join(", ")+")"; }
function upDur(){ return UPSPR.T; }
/* Nachgeschärft 09.12. (Zucken): Dauer und Apple-Kurve schon setzen, bevor das erste Bild gemalt ist – dann läuft der Bereich von Anfang an
   gleichmäßig statt im ersten Bild mit der steilen CSS-Kurve vorzuschnellen und danach umzuschalten. */
function upPre(el){ if(!el || reduceMotion || !el.isConnected) return; if(!UPANIM[getComputedStyle(el).animationName]) return; var h = el.offsetHeight; if(!(h > 0)) return;
  el.style.setProperty("animation-duration", upDur().toFixed(3)+"s", "important");
  el.style.setProperty("animation-timing-function", upEase(0), "important"); el.__upk = el.style.animationTimingFunction; }
/* Bereich von unten: nur beim Öffnen ganz von unten einfahren (srup mit der Feder), nicht bei jedem Neuzeichnen */
function shIn(el){ if(!el || reduceMotion) return; if(el.hasAttribute("data-fxrest")) FX.unrest(el.parentNode); el.classList.add("sh-in"); upPre(el); [].forEach.call(el.children, upPre); clearTimeout(el.__shi);   // auch an der Hülle aufgerufen (#rnPop, #askPop …): Feder am fahrenden Kind schon vor dem ersten Bild setzen (FALLEN 2, 10.12.)
  if(!el.__shiL){ el.__shiL = 1; el.addEventListener("animationend", function(e){ if(e.animationName==="srup"){ el.classList.remove("sh-in"); } }); }
  el.__shi = setTimeout(function(){ el.classList.remove("sh-in"); }, 1700); }
/* Frühere Pop-ups in der Mitte als Bereich von unten (Ferdinand 08.12.2026, Analyse Punkt 7). Eigene Fläche .pop.bu-top (liegt wie cfPop
   über allem, Rückfragen in cfPop darüber); Inhalt .pop-card mit .pop-head → es gilt die Regel v789 (Glas, Griff, × rechts, Wegwischen, Tastatur).
   Die Hauptaktion steht in .pop-foot unten über die volle Breite. Fährt nur beim Öffnen von unten ein. */
function buPop(id, onBg){ var el = $(id); if(!el){ el = document.createElement("div"); el.id = id; el.className = "pop bu-top"; el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", function(e){ if(e.target===el && onBg) onBg(); }); } return el; }
function buShow(el, html){ var was = el.hidden; el.innerHTML = html; el.hidden = false; if(was) shIn(el.firstElementChild); }
function buHead(title, closeAttr){ return "<div class=\"pop-head\"><h4>"+title+"</h4><button type=\"button\" class=\"x\" "+closeAttr+" aria-label=\"Schließen\">×</button></div>"; }
/* Kurven-Rechner für cubic-bezier (wie im Browser): Wert y zu Zeitanteil x und umgekehrt (Zeitanteil zu gegebenem Wert) */
var BZK = {"linear":[0,0,1,1], "ease":[.25,.1,.25,1], "ease-in":[.42,0,1,1], "ease-out":[0,0,.58,1], "ease-in-out":[.42,0,.58,1]};
function bzOf(s){ s = String(s || "ease").trim(); if(BZK[s]) return BZK[s]; var m = /cubic-bezier\(([^)]+)\)/.exec(s); if(!m) return null; var v = m[1].split(",").map(parseFloat); return v.length===4 && v.every(isFinite) ? v : null; }
function bzAt(b, x){ if(x <= 0) return 0; if(x >= 1) return 1; var lo = 0, hi = 1, t = x;
  for(var i = 0; i < 30; i++){ t = (lo + hi)/2; var bx = 3*b[0]*t*(1-t)*(1-t) + 3*b[2]*t*t*(1-t) + t*t*t; if(bx < x) lo = t; else hi = t; }
  return 3*b[1]*t*(1-t)*(1-t) + 3*b[3]*t*t*(1-t) + t*t*t; }
function bzInv(b, y){ if(y <= 0) return 0; if(y >= 1) return 1; var lo = 0, hi = 1, x = y; for(var i = 0; i < 30; i++){ x = (lo + hi)/2; if(bzAt(b, x) < y) lo = x; else hi = x; } return x; }
document.addEventListener("animationstart", function(e){
  var el = e.target, nm = e.animationName; if(!UPANIM[nm] || !el || !el.getBoundingClientRect) return;
  // Höhe kann im ersten Bild noch 0 sein (Inhalt wird gerade aufgebaut) → bis zu 30 Bilder später messen
  // schon vor dem ersten Bild mit der Feder gestartet (upPre): nichts umstellen – sonst sprang der Bereich im zweiten Bild (Messung 10.12.2026)
  if(el.__upk && el.style.animationTimingFunction===el.__upk && parseFloat(el.style.animationDuration)===+upDur().toFixed(3)) return;
  (function set(n){ var h = el.getBoundingClientRect().height;
    if(!(h > 0)){ if(n < 30) requestAnimationFrame(function(){ set(n + 1); }); return; }
    // Nachgeschärft 09.12. (Zucken): Die Animation läuft schon (mit Dauer/Kurve aus dem CSS). Dauer und Kurve jetzt umzustellen, ließ den
    // Bereich im zweiten Bild zurück- oder vorspringen. Darum die laufende Stelle merken und nach dem Umstellen genau dort weiterfahren.
    var an = null; try { an = el.getAnimations().filter(function(a){ return a.animationName===nm; })[0] || null; } catch(err){}
    var tm0 = an && an.effect ? an.effect.getComputedTiming() : null, d0 = tm0 ? +tm0.duration : 0, c0 = an ? +an.currentTime : 0, b0 = an ? bzOf(an.effect.getTiming().easing==="linear" ? getComputedStyle(el).animationTimingFunction : an.effect.getTiming().easing) : null;
    var dur = upDur();
    el.style.setProperty("animation-duration", dur.toFixed(3)+"s", "important");
    // Effekte (09.12.2026): ganz von unten immer mit der Apple-Kurve – schnell los, weich ankommen, nie über die Unterkante federn
    el.style.setProperty("animation-timing-function", upEase(0), "important");
    if(an && d0 > 0 && c0 > 0 && c0 < d0){ try { getComputedStyle(el).animationDuration;
      var b1 = [.32,.72,0,1], y = b0 ? bzAt(b0, c0/d0) : c0/d0, x1 = b1 ? bzInv(b1, y) : c0/d0;
      an.currentTime = x1 * dur * 1000; } catch(err){} } })(0);
}, true);
/* iOS-Fehler beim Fortsetzen der Home-Bildschirm-App (Ferdinand 08.12.2026, IMG_3353): Holt man die App aus dem Multitasking zurück, legt iOS
   (26/27) die Seite manchmal so an, als gäbe es kein viewport-fit=cover – die Webansicht beginnt erst unter der Statusleiste und alle
   Sicherheitsränder melden 0 (oben UND unten). Folge: alles rutscht um die Statusleiste nach unten, Eingaben/Leisten liegen auf dem
   Home-Balken. Erst ein Tastatur-Fokus bringt iOS dazu, die Seite wieder richtig anzulegen.
   Abhilfe: Ränder im richtigen Zustand merken (rp-sa). Melden sie beim Fortsetzen/Größenwechsel plötzlich 0, (1) Viewport-Angabe kurz
   ohne und wieder mit viewport-fit=cover setzen – iOS legt die Seite dann neu an; (2) hilft das nicht, unteren Rand aus dem gemerkten
   Wert ersetzen (--sabfix → --sab in app.css), damit nichts auf dem Home-Balken liegt. Kommt der richtige Zustand zurück, entfällt der Ersatz. */
var SAF = {probe:null, heal:0, t:0, log:[]};
function saMeasure(){ var p = SAF.el; if(!p){ p = SAF.el = document.createElement("div"); p.style.cssText = "position:fixed;top:0;left:0;width:0;height:0;visibility:hidden;pointer-events:none;padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)"; document.body.appendChild(p); }
  if(SAF.probe) return SAF.probe(); var cs = getComputedStyle(p); return {t: parseFloat(cs.paddingTop) || 0, b: parseFloat(cs.paddingBottom) || 0}; }
function saApp(){ return SAF.force || navigator.standalone===true || (window.matchMedia && matchMedia("(display-mode: standalone)").matches); }
function saTyping(){ var a = document.activeElement; return !!(a && (a.tagName==="INPUT" || a.tagName==="TEXTAREA" || a.isContentEditable)); }
function saSaved(){ try { return JSON.parse(localStorage.getItem("rp-sa") || "null"); } catch(e){ return null; } }
function saFix(px){ var de = document.documentElement; if(px > 0){ de.style.setProperty("--sabfix", px+"px"); de.classList.add("sa-lost"); } else { de.style.removeProperty("--sabfix"); de.classList.remove("sa-lost"); } }
function saCheck(why){ if(!document.body || !saApp()) return; var m = saMeasure(), quer = innerWidth > innerHeight, sv = saSaved();
  SAF.log.push((why || "")+" t"+m.t+" b"+m.b+" h"+innerHeight); if(SAF.log.length > 20) SAF.log.shift();
  if(m.t > 0 && !quer){ SAF.heal = 0; saFix(0); if(m.b > 0 && (!sv || sv.t!==m.t || sv.b!==m.b)) try { localStorage.setItem("rp-sa", JSON.stringify({t: m.t, b: m.b})); } catch(e){} return; }
  if(quer || !sv || !(sv.t > 0) || m.t > 0 || m.b > 0 || saTyping()) return;   // Querformat/Tastatur: Ränder sind dort zu Recht anders
  if(SAF.heal < 2){ SAF.heal++; saKick(); clearTimeout(SAF.t); SAF.t = setTimeout(function(){ saCheck("nach"); }, 450); return; }
  saFix(sv.b); }
// Viewport-Angabe neu setzen: iOS legt die Webansicht danach mit viewport-fit=cover neu an (Inhalt der Angabe bleibt am Ende gleich)
function saKick(){ var mv = document.querySelector('meta[name="viewport"]'); if(!mv) return; var c = mv.getAttribute("content") || "";
  SAF.kicks = (SAF.kicks || 0) + 1; mv.setAttribute("content", c.replace(/,\s*viewport-fit=cover/, ""));
  requestAnimationFrame(function(){ requestAnimationFrame(function(){ mv.setAttribute("content", c); try { window.scrollTo(0, 0); } catch(e){} }); }); }
function saSoon(why){ clearTimeout(SAF.s); SAF.s = setTimeout(function(){ saCheck(why); }, 120); }
window.addEventListener("pageshow", function(){ SAF.heal = 0; saSoon("pageshow"); });
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="visible"){ SAF.heal = 0; saSoon("sichtbar"); setTimeout(function(){ saCheck("sichtbar2"); }, 700); } });
window.addEventListener("resize", function(){ saSoon("resize"); });
window.addEventListener("orientationchange", function(){ setTimeout(function(){ saCheck("drehen"); }, 400); });
document.addEventListener("focusout", function(){ setTimeout(function(){ saCheck("focusout"); }, 600); });
setTimeout(function(){ saCheck("start"); }, 300);
