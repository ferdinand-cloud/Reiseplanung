/* ---------- Chat: Knopf „Nach unten“ (Ferdinand 08.12.2026, wie WhatsApp) ----------
   Nach CHDN.on px Hochscrollen erscheint unten rechts über der Eingabe ein runder Glas-Knopf mit Pfeil; Antippen springt ans Ende.
   Zähler (Akzent) = Nachrichten anderer, die unterhalb der sichtbaren Stelle liegen und noch nicht im Bild waren.
   iOS: Während Schwung-Scrollen ignoriert Safari gesetztes scrollTop (WebKit-Bug 187449) → Schwung erst anhalten (overflow kurz aus),
   dann selbst gleiten (rAF), weite Strecken springen zuerst bis eine Bildschirmhöhe vor das Ende. Knopf nimmt der Eingabe den Fokus nicht (Tastatur bleibt). */
var CHDN = {on:320, off:120, vis:false, cid:null, seen:0, raf:0, q:false, ro:null, box:null};
function chDnBtn(){ return document.querySelector("#chView .ch-dn"); }
// sichtbare Nachrichten als gesehen merken (höchster Zeitstempel einer Nachricht, deren Oberkante im Bild ist)
function chDnSeen(box){ var bb = box.getBoundingClientRect().bottom, ms = box.querySelectorAll(".ch-msg[data-mid]");
  for(var i = ms.length - 1; i >= 0; i--){ if(ms[i].getBoundingClientRect().top < bb - 8){ var m = chMsgById(ms[i].getAttribute("data-mid")); if(m && (m.at||0) > CHDN.seen) CHDN.seen = m.at || 0; return; } } }
function chDnCount(){ var me = acct.user && acct.user.uid, hid = chHidden(), n = 0;
  chMsgs.forEach(function(m){ if(m.from && m.from!==me && !m.sys && !hid[m.id] && (m.at||0) > CHDN.seen) n++; }); return n; }
function chDnUpd(){ var box = $("chMsgs"), b = chDnBtn(); if(!box || !b || !chOpen){ if(b) b.classList.remove("on"); CHDN.vis = false; return; }
  if(CHDN.cid!==chOpen){ CHDN.cid = chOpen; CHDN.seen = 0; CHDN.vis = false; }
  if(CHDN.box!==box){ CHDN.box = box; if(CHDN.ro) CHDN.ro.disconnect(); if(window.ResizeObserver){ CHDN.ro = new ResizeObserver(function(){ chDnQ(); }); CHDN.ro.observe(box); } }
  var cv = b.parentNode, rest = box.scrollHeight - box.scrollTop - box.clientHeight;
  chDnSeen(box);
  CHDN.vis = CHDN.vis ? rest > CHDN.off : rest > CHDN.on;
  // Lage: 12 px über der Unterkante des Verlaufs (Eingabe, Antwort-/Entwurfsleiste und Tastatur werden so mit berücksichtigt)
  b.style.bottom = Math.max(0, cv.clientHeight - (box.offsetTop + box.offsetHeight)) + 12 + "px";
  var n = CHDN.vis ? chDnCount() : 0, z = b.querySelector(".ch-dnn");
  z.textContent = n > 99 ? "99+" : n; z.hidden = !n; b.classList.toggle("on", CHDN.vis);
  b.setAttribute("aria-label", n ? "Nach unten, "+n+" neue Nachricht"+(n===1 ? "" : "en") : "Nach unten");
  b.tabIndex = CHDN.vis ? 0 : -1; }
function chDnQ(){ if(CHDN.q) return; CHDN.q = true; requestAnimationFrame(function(){ CHDN.q = false; chDnUpd(); }); }
document.addEventListener("scroll", function(e){ if(e.target && e.target.id==="chMsgs") chDnQ(); }, true);
function chDnGo(){ var box = $("chMsgs"); if(!box) return; cancelAnimationFrame(CHDN.raf);
  box.style.overflowY = "hidden"; void box.offsetHeight;   // Schwung anhalten (iOS)
  requestAnimationFrame(function(){ box.style.overflowY = "";
    var end = function(){ return box.scrollHeight - box.clientHeight; }, far = box.clientHeight * 1.5;
    if(end() - box.scrollTop > far) box.scrollTop = end() - far;
    var from = box.scrollTop, t0 = performance.now(), D = 320;
    (function st(now){ var k = Math.min(1, (now - t0) / D), e = 1 - Math.pow(1 - k, 3);
      box.scrollTop = from + (end() - from) * e; if(k < 1) CHDN.raf = requestAnimationFrame(st); else { box.scrollTop = end(); chDnQ(); } })(t0); }); }
var CHDNHTML = "<button type=\"button\" class=\"ch-dn\" data-act=\"chdown\" aria-label=\"Nach unten\" tabindex=\"-1\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.1\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5.5 8l4.5 4.5L14.5 8\"/></svg><span class=\"ch-dnn\" hidden></span></button>";
