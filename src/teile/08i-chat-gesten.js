/* ---------- Chat-Übersicht wie WhatsApp (Punkt 7, Ferdinand 09.12.2026) ----------
   - Zeile nach rechts wischen: Knopf „Ungelesen“ (bei ungelesenen „Gelesen“); voller Wisch löst ihn direkt aus.
   - Zeile nach links wischen: Knöpfe „Mehr“ (grau) und „Archivieren“ (IMG_3398); voller Wisch archiviert.
     „Mehr“ öffnet einen Bereich von unten im Aufbau von IMG_3399: Kopf mit Profilbild, Name, × ; Insel Stumm · Info · Fixieren · Leeren;
     eigene Insel „Chat löschen“ (rot).
   - Gedrückt halten: große Vorschau des Chats oben (nicht als gelesen markiert), Menü darunter; Hochschieben des Menüs verkleinert die Vorschau.
   - Fixierte Chats (bis zu 3) stehen oben als runde Profilbilder in einer Reihe (wie Apple Nachrichten, etwas kleiner).
   - Archivierte Chats: Zeile „Archiviert“ oben, Liste kommt als Seite von rechts; neue Nachrichten holen sie nicht zurück.
   - Seitenwechsel auf der Übersicht geht auf Chat-Zeilen nur noch vom Bildschirmrand (21b-seitenwischen.js, Ferdinand 20:35).
   Gespeichert privat je Person in chcfg/{uid}/c/{chatId} (08f-chat-privat.js): arc (archiviert), pin (Zeitpunkt = Reihenfolge), unr (als ungelesen markiert). */
IC.arch = "<rect x=\"3\" y=\"4\" width=\"14\" height=\"4\" rx=\"1.2\"/><path d=\"M4.5 8v6.5A1.5 1.5 0 0 0 6 16h8a1.5 1.5 0 0 0 1.5-1.5V8M8.2 11h3.6\"/>";
IC.unrd = "<path d=\"M16.5 10.2c0 3.2-2.9 5.6-6.5 5.6-.9 0-1.8-.1-2.5-.4L4.2 16.5l1-2.6C4.1 12.9 3.5 11.6 3.5 10.2 3.5 7 6.4 4.5 10 4.5\"/><circle cx=\"15.2\" cy=\"5.2\" r=\"2.2\" fill=\"currentColor\" stroke=\"none\"/>";
IC.rdok = "<path d=\"M16.5 10.2c0 3.2-2.9 5.6-6.5 5.6-.9 0-1.8-.1-2.5-.4L4.2 16.5l1-2.6C4.1 12.9 3.5 11.6 3.5 10.2 3.5 7 6.4 4.5 10 4.5s6.5 2.5 6.5 5.7z\"/>";
IC.xc = "<circle cx=\"10\" cy=\"10\" r=\"7\"/><path d=\"M7.6 7.6l4.8 4.8M12.4 7.6l-4.8 4.8\"/>";
var CHPINMAX = 3, CHARC = false;
function chArc(c){ return !!cfgGet(c, "arc"); }
function chPinAt(c){ return cfgGet(c, "pin") || 0; }
function chUnrMk(c){ return !!cfgGet(c, "unr"); }
function chPinned(){ return CH.list.filter(function(c){ return chPinAt(c) && !chArc(c) && !chDelHid(c); }).sort(function(a, b){ return chPinAt(a) - chPinAt(b); }).slice(0, CHPINMAX); }
function chArcList(){ return CH.list.filter(function(c){ return chArc(c) && !chDelHid(c); }); }
// Als ungelesen markiert zählt wie ungelesen (Punkt, Zahl am Reiter); Öffnen des Chats nimmt die Markierung weg
(function(){ var u0 = chUnread; chUnread = function(c){ return u0(c) || (!!c && !!c.id && chUnrMk(c)); }; })();
(function(){ var o0 = chOpenConv; chOpenConv = function(cid){ var r = o0.apply(this, arguments); var c = CH.byId[cid]; if(c && chUnrMk(c)) chUnrSet(cid, false); return r; }; })();
function chFV(){ return window.firebase && window.firebase.firestore ? window.firebase.firestore.FieldValue.delete() : null; }
function chCfgDo(cid, o, fail){ var pr; try { pr = cfgSet(cid, o); } catch(e){ pr = Promise.reject(e); } cfgChanged(); if(pr && pr.catch) pr.catch(function(){ toast(fail || "Ändern fehlgeschlagen", false); cfgChanged(); }); }
function chUnrSet(cid, on){ var c = CH.byId[cid]; if(!c) return;
  if(on) chCfgDo(cid, {unr:true});
  else { if(chUnrMk(c)) chCfgDo(cid, {unr:chFV()}); var me = chMe(); if(me && ((c.last||{}).from||me)!==me && typeof chMarkRead==="function") chMarkRead(cid); }
  chBadge(); }
function chArcSet(cid, on){ if(!CH.byId[cid]) return; chCfgDo(cid, on ? {arc:true, pin:chFV()} : {arc:chFV()}); toast(on ? "Chat archiviert" : "Chat aus dem Archiv geholt", false); }
function chFixSet(cid, on){ var c = CH.byId[cid]; if(!c) return;
  if(on && chPinned().length >= CHPINMAX){ toast("Du kannst höchstens "+CHPINMAX+" Chats fixieren", false); return; }
  chCfgDo(cid, on ? {pin:Date.now(), arc:chFV()} : {pin:chFV()}); }
// Leeren / Löschen nur für mich (wie Chat-Info › chiClear, aber für jeden Chat der Übersicht)
function chClrDel(cid, del){ var me = chMe(), c = CH.byId[cid]; if(!me || !c) return;
  askConfirm(del ? "Chat löschen?" : "Chat leeren?", del ? "Der Chat verschwindet aus deiner Liste, alle Nachrichten nur für dich. Schreibt jemand neu, taucht er wieder auf." : "Alle bisherigen Nachrichten verschwinden nur für dich. Neue Nachrichten siehst du wie gewohnt.", del ? "Löschen" : "Leeren", function(){
    var now = Date.now(), o = {}, p = {clr:now}; o["clr."+me] = now; if(del){ o["del."+me] = now; p.del = now; p.pin = chFV(); }
    var pr; try { pr = cfgSet(cid, p, o); } catch(e){ pr = Promise.reject(e); } if(pr && pr.catch) pr.catch(function(){ toast(del ? "Löschen fehlgeschlagen" : "Leeren fehlgeschlagen", false); });
    cfgChanged(); toast(del ? "Chat gelöscht" : "Chat geleert", false); }); }
function chNm(c){ return c.grp ? chGrpName(c) : chName(chOther(c)); }
function chAvBig(c, cls){ return c.grp ? chGrpAv(c, cls) : chAv(chOther(c), cls); }

/* ---------- Übersicht: fixierte Chats oben, Zeile „Archiviert“ (aus chListBody in 08-chat.js) ---------- */
function chPinsHTML(){ var P = chPinned(); if(!P.length) return "";
  return "<div class=\"chf-row\" style=\"--n:"+P.length+"\">"+P.map(function(c){ var un = chUnread(c);
    return "<button type=\"button\" class=\"chf-it"+(un ? " un" : "")+"\" data-act=\"chopen\" data-v=\""+esc(c.id)+"\" data-chg=\""+esc(c.id)+"\">"+
      "<span class=\"chf-av\">"+chAvBig(c, "ch-av")+(un ? chUnHTML(c, "chf-dot") : "")+(c.grp ? "" : presDotHTML(chOther(c)))+(chMuted(c) ? "<i class=\"chf-mu\" aria-label=\"Stumm\">"+ic("mute")+"</i>" : "")+"</span>"+
      "<small>"+esc(chNm(c))+"</small></button>"; }).join("")+"</div>"; }
function chArcRowHTML(){ var A = chArcList(); if(!A.length) return ""; var un = A.filter(chUnread).length;
  return "<button type=\"button\" class=\"ch-arcrow\" data-act=\"charc\"><i>"+ic("arch")+"</i><b>Archiviert</b><small"+(un ? " class=\"un\"" : "")+">"+(un || A.length)+"</small></button>"; }
// Hauptliste ohne archivierte und fixierte Chats
function chMainList(){ var P = chPinned().map(function(c){ return c.id; }); return CH.list.filter(function(c){ return !chDelHid(c) && !chArc(c) && P.indexOf(c.id) < 0; }); }

/* ---------- Archiv: eigener Zustand der Übersicht (CHARC), kommt als Seite von rechts ----------
   Als Zustand von #chView (statt eigener Ebene): Zurück aus einem archivierten Chat führt so wieder ins Archiv (Regel Verlauf),
   die Übersicht unter dem Chat (chUnder) zeigt dann das Archiv. */
function chArcHead(){ return "<div class=\"ls-head dc-head ch-arch\"><div class=\"chi-top ch-arctop\"><button type=\"button\" class=\"chi-x\" data-act=\"charcx\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">Archiviert</b><span class=\"chi-sp\"></span></div></div>"; }
function chArcBody(){ var A = chArcList();
  return "<p class=\"ch-arcnote\">Archivierte Chats bleiben hier, auch wenn neue Nachrichten kommen.</p>"+
    (A.length ? "<div class=\"ls-list ch-list ch-arclist\">"+A.map(function(c, i){ return chListRow(c, i); }).join("")+"</div>" : "<div class=\"ch-none\"><b>Keine archivierten Chats</b></div>"); }
(function(){ var h0 = chListHead, b0 = chListBody;
  chListHead = function(){ return CHARC && !chLsQ ? chArcHead() : h0.apply(this, arguments); };
  chListBody = function(){ return CHARC && !chLsQ && acct.user ? chArcBody() : b0.apply(this, arguments); }; })();
// Wechsel Übersicht ⇄ Archiv: neue Ansicht schiebt sich von rechts herein (0,5 s, Apple-Kurve), die alte weicht 30 % nach links und wird dunkler.
// Beide Ebenen decken den ganzen Bildschirm (mit Rändern von #chView): der Geist ist ein bildschirmgroßer Rahmen mit dem alten Bild an derselben Stelle,
// die neue Seite bekommt beim Hereinfahren eine deckende Fläche dahinter (.ch-arcbg) – sonst scheint die alte Liste durch und verschwindet am Ende (FALLEN 3).
function chArcGo(on){ var v = $("chView"); if(CHARC===on || !v) return; chRowClose(true); var pg0 = v.querySelector(".ch-page"), sc0 = v.scrollTop, gh = null;
  if(pg0 && !reduceMotion){ gh = document.createElement("div"); gh.className = "ch-arcgh"; gh.style.padding = getComputedStyle(v).padding;
    var cl = pg0.cloneNode(true); cl.querySelectorAll("[id]").forEach(function(x){ x.removeAttribute("id"); }); cl.style.marginTop = (-sc0)+"px"; gh.appendChild(cl); }
  CHARC = on; if(on){ CHRET.arcSc = sc0; CHRET.arcMode = on; } renderCh(true); v.scrollTop = on ? 0 : (CHRET.arcSc || 0);
  var pg = v.querySelector(".ch-page"); if(!gh || !pg) return;
  var st = v.scrollTop, hh = v.clientHeight, lay = function(el, z){ el.style.top = st+"px"; el.style.height = hh+"px"; el.style.zIndex = z; v.appendChild(el); return el; };
  var dm = document.createElement("div"), bg = null; dm.className = "ch-arcdim";
  if(on){ lay(gh, "0"); lay(dm, "1"); bg = lay(Object.assign(document.createElement("div"), {className:"ch-arcbg"}), "2"); pg.style.position = "relative"; pg.style.zIndex = "3"; }
  else { lay(dm, "2"); lay(gh, "3"); }
  var o = {duration:500, easing:EASE.sheet}, top = on ? [pg, bg] : [gh], und = on ? [gh] : [pg];
  top.forEach(function(e){ e.animate(on ? [{transform:"translate3d(100%,0,0)"}, {transform:"none"}] : [{transform:"none"}, {transform:"translate3d(100%,0,0)"}], o); });
  und.forEach(function(e){ e.animate(on ? [{transform:"none"}, {transform:"translate3d(-30%,0,0)"}] : [{transform:"translate3d(-30%,0,0)"}, {transform:"none"}], o); });
  dm.animate(on ? [{opacity:0}, {opacity:.12}] : [{opacity:.12}, {opacity:0}], o);
  setTimeout(function(){ gh.remove(); dm.remove(); if(bg) bg.remove(); pg.style.position = pg.style.zIndex = ""; }, 520); }
function chArcOpen(){ chArcGo(true); }
function chArcClose(now){ if(!CHARC) return; if(now){ CHARC = false; return; } chArcGo(false); }
(function(){ var c0 = closeChPage; closeChPage = function(){ CHARC = false; chRowClose(true); return c0.apply(this, arguments); }; })();
setTimeout(function(){ swbAdd({id:"charc", el:function(){ return $("chView"); }, on:function(){ return CHARC && chPage && !chOpen && !chNewOn; }, btn:"[data-act=charcx]",
  snap:function(){ var md = CHARC || true; return function(){ CHARC = md; renderCh(true); }; }}); }, 0);   // SWB entsteht erst in 21-zurueckwischen.js

/* ---------- Bereich „Mehr“ von unten (IMG_3399) ---------- */
function chMoreOpen(cid){ var c = CH.byId[cid]; if(!c) return; chRowClose(); var mu = chMuted(c), pn = !!chPinAt(c), grp = !!c.grp;
  var row = function(icn, t, act, cls){ return "<button type=\"button\" class=\"ag-row chm-row"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\" data-v=\""+esc(cid)+"\"><i>"+ic(icn)+"</i><span>"+esc(t)+"</span></button>"; };
  var cp = $("catPop"); cp.innerHTML = "<div class=\"pop-card chm-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(chNm(c))+"\">"+
    "<div class=\"pop-head chm-head\">"+chAvBig(c, "ch-av chm-av")+"<h4>"+esc(chNm(c))+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"ag-grp chm-grp\">"+row(mu ? "bell" : "mute", mu ? "Stumm aus" : "Stumm", "chmmute")+row("info", grp ? "Gruppeninfo" : "Kontaktinfo", "chminfo")+
      row("fix", pn ? "Lösen" : "Fixieren", "chmpin")+row("xc", "Chat leeren", "chmclr")+"</div>"+
    "<div class=\"ag-grp chm-grp\">"+row("del", "Chat löschen", "chmdel", "red")+"</div></div>";
  cp.hidden = false; }
function chInfoFor(cid){ closeCatPop(); chOpenConv(cid); setTimeout(function(){ if(chOpen===cid) chiOpen(); }, 60); }

/* ---------- Zeilen wischen ---------- */
var CHRW = null;   // offene Zeile {row, bg, x}
var CHRW_W = 76;   // Breite je Knopf
function chRowCid(r){ return r && (r.getAttribute("data-v") || ""); }
function chRowBg(row, side){ var list = row.parentNode, c = CH.byId[chRowCid(row)] || {}, un = chUnread(c), arcv = !!row.closest(".ch-arclist");
  var bg = document.createElement("div"); bg.className = "ch-swbg"; bg.style.top = row.offsetTop+"px"; bg.style.height = row.offsetHeight+"px";
  bg.innerHTML = "<div class=\"ch-swl\"><button type=\"button\" class=\"ch-swb unr\" data-act=\"chswunr\" data-v=\""+esc(c.id||"")+"\"><i>"+ic(un ? "rdok" : "unrd")+"</i><span>"+(un ? "Gelesen" : "Ungelesen")+"</span></button></div>"+
    "<div class=\"ch-swr\"><button type=\"button\" class=\"ch-swb more\" data-act=\"chswmore\" data-v=\""+esc(c.id||"")+"\"><i>"+ic("more")+"</i><span>Mehr</span></button>"+
    "<button type=\"button\" class=\"ch-swb arc\" data-act=\"chswarc\" data-v=\""+esc(c.id||"")+"\"><i>"+ic("arch")+"</i><span>"+(arcv ? "Zurückholen" : "Archivieren")+"</span></button></div>";
  list.insertBefore(bg, list.firstChild); return bg; }
function chRowPut(row, x, anim){ row.style.transition = anim ? "transform .3s "+EASE.std : ""; row.style.transform = x ? "translate3d("+x.toFixed(1)+"px,0,0)" : ""; }
function chRowClose(now){ var o = CHRW; CHRW = null; if(!o) return; var row = o.row, bg = o.bg;
  if(now || !row.isConnected){ chRowPut(row, 0); row.classList.remove("chsw"); if(bg.parentNode) bg.remove(); return; }
  chRowPut(row, 0, true); setTimeout(function(){ if(CHRW && CHRW.row===row) return; row.classList.remove("chsw"); row.style.transition = ""; if(bg.parentNode) bg.remove(); }, 320); }
function chRowFull(row, dir){ var cid = chRowCid(row), w = row.offsetWidth; chRowPut(row, dir * w, true);
  setTimeout(function(){ var o = CHRW; CHRW = null; if(o && o.bg.parentNode) o.bg.remove(); row.classList.remove("chsw"); row.style.transition = ""; row.style.transform = "";
    if(dir > 0) chUnrSet(cid, !chUnread(CH.byId[cid] || {})); else chArcSet(cid, !row.closest(".ch-arclist")); }, 300); }
(function(){ var s = null, lp = 0, lpDone = false, blockClick = 0;
  var rowAt = function(t){ var r = t && t.closest && t.closest(".ch-list:not(.ch-mlist) > .ls-row[data-act=chopen], .chf-row > .chf-it"); if(!r) return null;
    var v = r.closest("#chView"); if(!v || chOpen || chNewOn || chLsQ) return null; return r; };
  document.addEventListener("touchstart", function(e){ if(e.touches.length!==1){ s = null; return; } var t = e.touches[0], tg = e.target;
    if(CHRW && !(tg.closest && tg.closest(".ch-swb"))){ var same = CHRW.row===(tg.closest && tg.closest(".ls-row")); chRowClose(); if(!same){ blockClick = Date.now(); } s = null; return; }
    var r = rowAt(tg); if(!r){ s = null; return; }
    if(t.clientX < SWP_RAND || t.clientX > innerWidth - SWP_RAND){ s = null; return; }   // Rand: Seitenwechsel (21b)
    s = {r:r, x:t.clientX, y:t.clientY, mode:0, pin:r.classList.contains("chf-it"), v:[[e.timeStamp, t.clientX]]}; lpDone = false; clearTimeout(lp);
    lp = setTimeout(function(){ if(!s || s.mode) return; s.mode = -1; lpDone = true; blockClick = Date.now(); chPvOpen(chRowCid(s.r) || s.r.getAttribute("data-chg"), s.r); }, 450); }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ if(!s) return; var t = e.touches[0], dx = t.clientX - s.x, dy = t.clientY - s.y;
    // Fixierter Chat: nach dem Halten (Vorschau offen) Finger bewegen = umsortieren (wie Apple Nachrichten); bis dahin nichts verschieben
    if(s.mode===-1 && s.pin){ if(e.cancelable) e.preventDefault(); e.stopPropagation();
      if(Math.abs(dx) < CHFD_MIN && Math.abs(dy) < CHFD_MIN) return; s.mode = chFdStart(s.r, t.clientX, t.clientY, s.x, s.y) ? 2 : -2; return; }
    if(s.mode===2){ if(e.cancelable) e.preventDefault(); e.stopPropagation(); chFdMove(t.clientX, t.clientY); return; }
    if(!s.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; clearTimeout(lp);
      if(s.pin || Math.abs(dx) < Math.abs(dy) * 1.2 || !e.cancelable){ s = null; return; }
      s.mode = 1; s.x = t.clientX; dx = 0; s.bg = chRowBg(s.r); s.r.classList.add("chsw"); CHRW = {row:s.r, bg:s.bg, x:0}; }
    if(s.mode!==1) return; if(e.cancelable) e.preventDefault(); e.stopPropagation();
    s.v.push([e.timeStamp, t.clientX]); while(s.v.length > 2 && e.timeStamp - s.v[0][0] > 100) s.v.shift();
    var w = s.r.offsetWidth, x = dx; if(x > 0){ s.bg.classList.add("l"); s.bg.classList.remove("r"); } else if(x < 0){ s.bg.classList.add("r"); s.bg.classList.remove("l"); }
    var full = Math.abs(x) > w * .6; s.bg.classList.toggle("full", full);
    chRowPut(s.r, x); CHRW.x = x; }, {passive:false, capture:true});
  function end(cancel){ clearTimeout(lp); var o = s; s = null; if(o && o.mode===2){ blockClick = Date.now(); chFdEnd(cancel); return; }
    if(o && o.mode < 0){ blockClick = Date.now(); return; } if(!o || o.mode!==1) return; blockClick = Date.now(); var w = o.r.offsetWidth, x = CHRW ? CHRW.x : 0;
    var a = o.v[0], b = o.v[o.v.length - 1], dt = b[0] - a[0], v = !cancel && dt > 10 ? (b[1] - a[1]) / dt : 0;
    if(Math.abs(x) > w * .6){ chRowFull(o.r, x > 0 ? 1 : -1); return; }
    var open = x > 0 ? CHRW_W : -2 * CHRW_W, go = Math.abs(x) > Math.abs(open) * .5 || (Math.sign(v)===Math.sign(x) && Math.abs(v) > WISCH.flick && Math.abs(x) > WISCH.flickMin);
    if(go){ chRowPut(o.r, open, true); CHRW.x = open; } else chRowClose(); }
  document.addEventListener("touchend", function(){ end(false); }, {capture:true}); document.addEventListener("touchcancel", function(){ end(true); }, {capture:true});
  // nach Wischen / Gedrückthalten kein Öffnen des Chats
  // nach Gedrückthalten: das Loslassen landet auf der Vorschau → nichts auslösen (auch nicht die Vorschau selbst)
  document.addEventListener("click", function(e){ if(Date.now() - blockClick < 400 && e.target.closest && (lpDone || e.target.closest(".ch-list .ls-row, .chf-row .chf-it"))){ e.preventDefault(); e.stopPropagation(); } }, true);
  document.addEventListener("contextmenu", function(e){ if(rowAt(e.target)) e.preventDefault(); }, true);
})();

/* ---------- Gedrückt halten: Vorschau + Menü (nicht als gelesen markiert) ---------- */
var CHPV = null;
function chPvMsgs(cid){ var c = CH.byId[cid] || {}, me = chMe(), clr = chClrAt(c), hid = chHideOf(c), L = (CHMC[cid] || []).filter(function(m){ return !hid[m.id] && !m.del && !m.sys && (m.at || 0) > clr; }).slice(-14);
  if(!L.length) return "<p class=\"chpv-none\">"+(CHMC[cid] ? "Noch keine Nachrichten" : "Wird geladen …")+"</p>";
  return L.map(function(m){ var t = m.t ? esc(m.t.length > 280 ? m.t.slice(0, 280)+"…" : m.t) : (ic(m.photo || m.al ? "camera" : m.vo ? "voice" : m.poll ? "poll" : m.trip ? "trip" : m.ct ? "user" : m.day ? "cal" : m.place ? "pin" : "comment", "ii")+esc(chReText(m)));
    return "<div class=\"chpv-b"+(m.from===me ? " me" : "")+"\">"+(c.grp && m.from!==me ? "<b>"+esc(chName(m.from))+"</b>" : "")+"<span>"+t+"</span></div>"; }).join(""); }
function chPvHTML(cid){ var c = CH.byId[cid] || {id:cid}, un = chUnread(c), pn = !!chPinAt(c), mu = chMuted(c), arc = chArc(c);
  var row = function(icn, t, act, cls){ return "<button type=\"button\" class=\"ag-row chm-row"+(cls ? " "+cls : "")+"\" data-act=\""+act+"\" data-v=\""+esc(cid)+"\"><span>"+esc(t)+"</span><i>"+ic(icn)+"</i></button>"; };
  return "<div class=\"chpv-sc\"><div class=\"chpv-card\" data-act=\"chpvgo\" data-v=\""+esc(cid)+"\"><div class=\"chpv-hd\">"+chAvBig(c, "ch-av chpv-av")+"<b>"+esc(chNm(c))+"</b></div><div class=\"chpv-msgs\">"+chPvMsgs(cid)+"</div></div>"+
    "<div class=\"ag-grp chpv-menu\">"+row(un ? "rdok" : "unrd", un ? "Als gelesen markieren" : "Als ungelesen markieren", "chpvunr")+row("fix", pn ? "Lösen" : "Fixieren", "chpvpin")+
      row(mu ? "bell" : "mute", mu ? "Stumm aus" : "Stumm", "chpvmute")+row("arch", arc ? "Aus dem Archiv holen" : "Archivieren", "chpvarc")+row("del", "Chat löschen", "chpvdel", "red")+"</div></div>"; }
function chPvOpen(cid, row){ if(!cid || !CH.byId[cid]) return; chRowClose(true); try { if(navigator.vibrate) navigator.vibrate(8); } catch(e){}
  var el = $("chPv"); if(!el){ el = document.createElement("div"); el.id = "chPv"; el.setAttribute("role", "dialog"); el.setAttribute("aria-label", "Vorschau"); document.body.appendChild(el);
    el.addEventListener("click", function(e){ if(e.target===el || e.target.classList.contains("chpv-sc")) chPvClose(); });
    el.addEventListener("scroll", chPvScroll, true); }
  CHPV = {cid:cid}; el.innerHTML = chPvHTML(cid); el.hidden = false; void el.offsetWidth; el.classList.add("on"); chPvScroll();
  if(!CHMC[cid] && typeof chPre==="function") chPre(cid).then(function(){ if(CHPV && CHPV.cid===cid){ var b = el.querySelector(".chpv-msgs"); if(b){ b.innerHTML = chPvMsgs(cid); b.scrollTop = b.scrollHeight; } } });
  var b = el.querySelector(".chpv-msgs"); if(b) b.scrollTop = b.scrollHeight; }
// Menü hochschieben: Vorschau wird gleichmäßig kleiner (nur transform)
function chPvScroll(){ var el = $("chPv"), sc = el && el.querySelector(".chpv-sc"), cd = el && el.querySelector(".chpv-card"); if(!sc || !cd) return;
  var p = Math.min(1, Math.max(0, sc.scrollTop / Math.max(1, cd.offsetHeight * .8))); cd.style.transform = "scale("+(1 - .45 * p).toFixed(4)+")"; cd.style.opacity = (1 - .25 * p).toFixed(3); }
function chPvClose(now){ var el = $("chPv"); CHPV = null; if(!el || el.hidden) return; el.classList.remove("on"); clearTimeout(el.__t);
  if(now){ el.hidden = true; el.innerHTML = ""; return; }   // sofort (Ziehen fixierter Chats beginnt, Regel 1 Nr. 4)
  el.__t = setTimeout(function(){ if(!CHPV){ el.hidden = true; el.innerHTML = ""; } }, reduceMotion ? 0 : 260); }

/* ---------- Fixierte Chats umsortieren wie Apple Nachrichten (Entwurf A, Ferdinand 10.12.2026) ----------
   Gedrückt halten zeigt wie gewohnt die Vorschau. Bewegt sich der Finger danach ohne Loslassen um mehr als 10 px,
   verschwinden Vorschau und Menü sofort, der Kreis hebt sich (112 %, Schatten) und hängt 1:1 am Finger.
   Die anderen Kreise gleiten beiseite (0,3 s, Apple-Kurve, Ruhezone gegen Hin und Her); Loslassen: Kreis gleitet in die Lücke,
   die neue Reihenfolge wird privat gespeichert (chcfg pin = Zeitstempel, dieselben Werte neu verteilt). Nur transform/opacity. */
var CHFD = null;   // laufendes Ziehen {it, ids, slots, from, to, lift, dx0, dy0}
var CHFD_MIN = 10;
function chFdStart(it, x, y, x0, y0){ var row = it.parentNode, items = [].slice.call(row.querySelectorAll(".chf-it")); if(items.length < 2) return false;
  chPvClose(true);
  var ids = items.map(function(e){ return e.getAttribute("data-v"); }), from = items.indexOf(it), r = it.getBoundingClientRect();
  var lift = it.cloneNode(true); lift.removeAttribute("data-act"); lift.classList.add("chf-lift"); lift.setAttribute("aria-hidden", "true");
  lift.style.left = r.left+"px"; lift.style.top = r.top+"px"; lift.style.width = r.width+"px"; lift.style.height = r.height+"px";
  document.body.appendChild(lift); it.classList.add("chf-gap"); document.body.classList.add("chfdrag");
  CHFD = {it:it, row:row, items:items, ids:ids, slots:items.map(function(e){ var b = e.getBoundingClientRect(); return b.left + b.width / 2; }), w:r.width, from:from, to:from,
    lift:lift, x0:x0, y0:y0, r:r};   // Bezug = Stelle des ersten Fingerdrucks: der Kreis bleibt unter dem Finger
  var av = lift.querySelector(".chf-av"); if(av && !reduceMotion) av.animate([{transform:"scale(1)"}, {transform:"scale(1.12)"}], {duration:300, easing:EASE.spring, fill:"forwards"});
  else if(av) av.style.transform = "scale(1.12)";
  chFdMove(x, y); return true; }
function chFdMove(x, y){ var o = CHFD; if(!o) return; var dx = x - o.x0, dy = y - o.y0;
  o.lift.style.transform = "translate3d("+dx.toFixed(1)+"px,"+dy.toFixed(1)+"px,0)";
  // Zielplatz: nächster Platz zur Kreismitte, Wechsel erst, wenn die Mitte klar im neuen Platz liegt (Ruhezone)
  var cx = o.r.left + o.r.width / 2 + dx, best = o.to, bd = Math.abs(cx - o.slots[o.to]);
  o.slots.forEach(function(s, i){ var d = Math.abs(cx - s); if(d < bd && d < o.w * .4){ best = i; bd = d; } });
  if(best===o.to) return; o.to = best; chFdLay(true); }
// Andere Kreise gleiten an ihren neuen Platz; die Lücke (unsichtbarer Kreis) steht ohne Bewegung am Ziel
function chFdLay(anim){ var o = CHFD; if(!o) return; var ord = o.ids.slice(); ord.splice(o.from, 1); ord.splice(o.to, 0, o.ids[o.from]);
  o.items.forEach(function(e, i){ var ni = ord.indexOf(o.ids[i]), sh = o.slots[ni] - o.slots[i], gap = i===o.from;
    e.style.transition = anim && !gap && !reduceMotion ? "transform .3s "+EASE.sheet : "none"; e.style.transform = sh ? "translate3d("+sh.toFixed(1)+"px,0,0)" : ""; });
  return ord; }
function chFdEnd(cancel){ var o = CHFD; if(!o) return; if(cancel) o.to = o.from; var ord = chFdLay(true);
  var fin = function(){ if(CHFD!==o) return; CHFD = null; o.lift.remove(); document.body.classList.remove("chfdrag");
    o.items.forEach(function(e){ e.style.transition = ""; e.style.transform = ""; e.classList.remove("chf-gap"); });
    if(o.to!==o.from) chFdSave(ord); else if(o.dirty) renderCh(); };
  var tx = o.slots[o.to] - o.slots[o.from];
  if(reduceMotion){ fin(); return; }
  o.lift.style.transition = "transform .3s "+EASE.sheet; o.lift.style.transform = "translate3d("+tx.toFixed(1)+"px,0,0)";
  var av = o.lift.querySelector(".chf-av"); if(av) av.animate([{transform:"scale(1.12)"}, {transform:"scale(1)"}], {duration:300, easing:EASE.sheet, fill:"forwards"});
  setTimeout(fin, 310); }
// Reihenfolge speichern: die vorhandenen Zeitstempel in neuer Reihenfolge verteilen (nur geänderte schreiben)
function chFdSave(ord){ var ts = ord.map(function(id){ return chPinAt(CH.byId[id] || {}); }).sort(function(a, b){ return a - b; });
  if(ts.some(function(v, i){ return i && v===ts[i - 1]; })) ts = ts.map(function(v, i){ return ts[0] + i; });   // gleiche Zeitstempel: eindeutig machen
  ord.forEach(function(id, i){ var c = CH.byId[id]; if(c && chPinAt(c)!==ts[i]) chCfgDo(id, {pin:ts[i]}, "Reihenfolge nicht gespeichert"); }); }
document.addEventListener("selectstart", function(e){ if(CHFD) e.preventDefault(); }, true);
// Während des Ziehens die Übersicht nicht neu zeichnen (neue Nachricht o. ä.), danach einmal nachholen
(function(){ var r0 = renderCh; renderCh = function(){ if(CHFD && !chOpen){ CHFD.dirty = true; return; } return r0.apply(this, arguments); }; })();
