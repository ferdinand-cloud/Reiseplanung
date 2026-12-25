/* ---------- Chat: Knopf „Nach unten“ (Ferdinand 08.12.2026, wie WhatsApp) ----------
   Nach CHDN.on px Hochscrollen erscheint unten rechts über der Eingabe ein runder Glas-Knopf mit Pfeil; Antippen springt ans Ende.
   Zähler (Akzent) = Nachrichten anderer, die unterhalb der sichtbaren Stelle liegen und noch nicht im Bild waren.
   iOS: Während Schwung-Scrollen ignoriert Safari gesetztes scrollTop (WebKit-Bug 187449) → Schwung erst anhalten (overflow kurz aus),
   dann selbst gleiten (rAF) mit einer weichen Kurve (chDnStelle, wie iPhone-App). Knopf nimmt der Eingabe den Fokus nicht (Tastatur bleibt). */
var CHDN = {on:320, off:120, vis:false, cid:null, seen:0, raf:0, q:false, ro:null, box:null};
function chDnBtn(){ return document.querySelector("#chView .ch-dn"); }
// sichtbare Nachrichten als gesehen merken (höchster Zeitstempel einer Nachricht, deren Oberkante im Bild ist)
// (in jedem Bild beim Rollen: unterste sichtbare per Halbierung suchen statt alle Nachrichten zu messen)
function chDnSeen(box){ var bb = box.getBoundingClientRect().bottom - 8, ms = box.getElementsByClassName("ch-msg"), lo = 0, hi = ms.length - 1, i = -1, mi;
  while(lo <= hi){ mi = (lo + hi) >> 1; if(ms[mi].getBoundingClientRect().top < bb){ i = mi; lo = mi + 1; } else hi = mi - 1; }
  while(i >= 0 && !ms[i].getAttribute("data-mid")) i--;
  if(i >= 0){ var m = chMsgById(ms[i].getAttribute("data-mid")); if(m && (m.at||0) > CHDN.seen) CHDN.seen = m.at || 0; } }
function chDnCount(){ var me = acct.user && acct.user.uid, hid = chHidden(), n = 0;
  chMsgs.forEach(function(m){ if(m.from && m.from!==me && !m.sys && !hid[m.id] && (m.at||0) > CHDN.seen) n++; }); return n; }
function chDnUpd(){ var box = $("chMsgs"), b = chDnBtn(); if(!box || !b || !chOpen){ if(b) b.classList.remove("on"); CHDN.vis = false; return; }
  if(CHDN.cid!==chOpen){ CHDN.cid = chOpen; CHDN.seen = 0; CHDN.vis = false; }
  if(CHDN.box!==box){ CHDN.box = box; if(CHDN.ro) CHDN.ro.disconnect(); if(window.ResizeObserver){ CHDN.ro = new ResizeObserver(function(){ chDnQ(); }); CHDN.ro.observe(box); } }
  var cv = b.parentNode, rest = box.scrollHeight - box.scrollTop - box.clientHeight;
  chDnSeen(box);
  CHDN.vis = CHDN.vis ? rest > CHDN.off : rest > CHDN.on;
  // Lage: 12 px über der Unterkante des Verlaufs (Eingabe, Antwort-/Entwurfsleiste und Tastatur werden so mit berücksichtigt)
  // Nur schreiben, was sich ändert: das hier läuft in jedem Bild beim Rollen. Neuer Text im Zähler rief sonst jedes Mal den Beobachter der
  // Leiste (nbSync) und eine volle Neuberechnung der Seite – bei 600 Nachrichten ruckelte das Rollen (Prüfung 25.12.2026).
  var unt = Math.max(0, cv.clientHeight - (box.offsetTop + box.offsetHeight)) + 12 + "px"; if(b.style.bottom!==unt) b.style.bottom = unt;
  var n = CHDN.vis ? chDnCount() : 0, z = b.querySelector(".ch-dnn");
  var zt = n > 99 ? "99+" : String(n), al = n ? "Nach unten, "+n+" neue Nachricht"+(n===1 ? "" : "en") : "Nach unten", ti = CHDN.vis ? 0 : -1;
  if(z.textContent!==zt) z.textContent = zt; if(z.hidden!==!n) z.hidden = !n; if(b.classList.contains("on")!==CHDN.vis) b.classList.toggle("on", CHDN.vis);
  if(b.getAttribute("aria-label")!==al) b.setAttribute("aria-label", al); if(b.tabIndex!==ti) b.tabIndex = ti; }
function chDnQ(){ if(CHDN.q) return; CHDN.q = true; requestAnimationFrame(function(){ CHDN.q = false; chDnUpd(); }); }
document.addEventListener("scroll", function(e){ if(e.target && e.target.id==="chMsgs") chDnQ(); }, true);
/* Bewegung wie in der Claude-App (Ferdinand 20.12.2026: „noch nicht flüssig genug“): EINE weiche Kurve, gleich wie die iPhone-App
   (Kern ChatNachUntenKurve). Apples Standardkurve (cubic-bezier .25,.1,.25,1), Dauer 0,26–0,5 s je nach Strecke. Lange Strecken
   (über 3 Bildschirme) zeigen nur 3 Bildschirme Weg: das erste Drittel ab Start, der Rest endet am Ende, übersprungen wird mitten
   in der schnellsten Phase (vorher: sichtbarer Sprung VOR dem Gleiten). Das Ende wird je Bild neu gelesen, kein Neuansatz. */
var CHDNK = {w:3, sp:.33};
function chDnKurve(t){ if(t <= 0) return 0; if(t >= 1) return 1;
  var bx = function(s){ return 3*(1-s)*(1-s)*s*.25 + 3*(1-s)*s*s*.25 + s*s*s; }, by = function(s){ return 3*(1-s)*(1-s)*s*.1 + 3*(1-s)*s*s + s*s*s; },
    lo = 0, hi = 1, m = t;
  for(var i = 0; i < 30; i++){ m = (lo + hi) / 2; if(bx(m) < t) lo = m; else hi = m; }
  return by((lo + hi) / 2); }
function chDnDauer(weg, h){ return h > 0 ? Math.min(.5, Math.max(.26, .22 + .08 * Math.min(Math.abs(weg) / h, CHDNK.w))) : .3; }
function chDnStelle(a, e, h, t){ var p = chDnKurve(t); if(p >= 1) return e;
  var weg = e - a, d = weg < 0 ? -1 : 1, sicht = CHDNK.w * Math.max(h, 1);
  if(Math.abs(weg) <= sicht) return a + weg * p;
  var v = sicht * p; return v < sicht * CHDNK.sp ? a + d * v : e - d * (sicht - v); }
function chDnStop(){ cancelAnimationFrame(CHDN.raf); CHDN.raf = 0; }
function chDnGo(){ var box = $("chMsgs"); if(!box) return; chDnStop();
  box.style.overflowY = "hidden"; void box.offsetHeight;   // Schwung anhalten (iOS, WebKit 187449)
  CHDN.raf = requestAnimationFrame(function(t0){ box.style.overflowY = "";
    var end = function(){ return box.scrollHeight - box.clientHeight; }, from = box.scrollTop, h = box.clientHeight,
      D = chDnDauer(end() - from, h) * 1000;
    // Finger oder Mausrad greift ein: Bewegung sofort beenden
    if(!box.__dnStop){ box.__dnStop = true; ["touchstart", "wheel"].forEach(function(n){ box.addEventListener(n, chDnStop, {passive:true}); }); }
    // Uhr der Bewegung: je Bild höchstens 34 ms weiter. Bleibt ein Bild hängen (langsames Gerät, Aufbau vieler Zeilen),
    // fährt die Bewegung danach dort weiter, statt einen großen Satz zu machen (Klicktests 20.12.2026: erstes Bild sprang 4725 px)
    var vt = 0, last = t0;
    (function st(now){ vt += Math.min(34, Math.max(0, now - last)); last = now; var k = vt / D;
      box.scrollTop = chDnStelle(from, end(), h, k);
      if(k < 1) CHDN.raf = requestAnimationFrame(st); else { CHDN.raf = 0; box.scrollTop = end(); chDnQ(); } })(t0); }); }
var CHDNHTML = "<button type=\"button\" class=\"ch-dn\" data-act=\"chdown\" aria-label=\"Nach unten\" tabindex=\"-1\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5.5 8l4.5 4.5L14.5 8\"/></svg><span class=\"ch-dnn\" hidden></span></button>";
