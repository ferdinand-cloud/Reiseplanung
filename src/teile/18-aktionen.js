/* ---------- Aktionen ---------- */
function snapshot(){ return JSON.stringify(S); }
function frToast(msg, act, v){
  var da = " data-act=\""+(act||"openfriends")+"\""+(v?" data-v=\""+esc(v)+"\"":"");
  tShow({msg:msg, ic:"person", tap:da, btn:"<button type=\"button\" class=\"tgo\""+da+">Ansehen</button>", ms:7000});
}
/* ---------- Meldungen als Glasinsel unten (Ferdinand 09.12.2026, Entwurf B „Glasinsel unten“, Projektdateien meldungen-design/) ----------
   Eine Meldung erscheint unten über dem, was dort liegt (Suchleiste/Planungsreihe, Bereich von unten, Leiste, Chat-Eingabe), nie über der Kopfzeile.
   Links Symbol im grauen Kreis (Fehler gedämpft rot), Text bis zwei Zeilen (+ leise zweite Zeile), rechts eine Aktion in Blau,
   feiner Strich unten = Restzeit. Fährt von unten ein, nach unten wischen schließt. Kartenknöpfe rechts weichen solange nach oben aus.
   tShow({msg, sub, btn (HTML eines Knopfs mit data-act), ms, ic, tap (data-Attribute für Tipp auf den Text), end}) – alle Meldungen laufen hierüber. */
var TIC = {
  trash:'<path d="M4 6.5h16"/><path d="M9.5 6.5V4.8c0-.7.6-1.3 1.3-1.3h2.4c.7 0 1.3.6 1.3 1.3v1.7"/><path d="M6 6.5l.9 12.6c.1 1 .9 1.9 2 1.9h6.2c1.1 0 1.9-.9 2-1.9L18 6.5"/><path d="M10 10.5v6.5M14 10.5v6.5"/>',
  ok:'<circle cx="12" cy="12" r="9"/><path d="M8 12.3l2.7 2.7L16.2 9.5"/>',
  err:'<circle cx="12" cy="12" r="9"/><path d="M12 7.5v5.5"/><path d="M12 16.3v.2"/>',
  info:'<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5"/><path d="M12 7.7v.2"/>',
  person:'<circle cx="12" cy="8.5" r="3.8"/><path d="M4.8 20c.8-3.6 3.7-5.8 7.2-5.8s6.4 2.2 7.2 5.8"/>',
  mark:'<path d="M7 3.8h10c.6 0 1 .4 1 1v15.4l-6-4.2-6 4.2V4.8c0-.6.4-1 1-1z"/>',
  ask:'<circle cx="12" cy="12" r="9"/><path d="M9.6 9.4a2.5 2.5 0 0 1 4.8 1c0 1.7-2.4 2.1-2.4 3.6"/><path d="M12 16.9v.2"/>'
};
function tKind(msg){
  if(/fehlgeschlagen|nicht möglich|nicht gespeichert|nicht gesendet|nicht gelesen|beschädigt|konnte nicht|Fehler/i.test(msg)) return "err";
  if(/gelöscht|entfernt/i.test(msg)) return "trash";
  if(/gemerkt/i.test(msg)) return "mark";
  if(/gespeichert|eingeplant|hinzugefügt|gesendet|kopiert|angepasst|ist jetzt|verschoben|übernommen|eingeladen|aktualisiert|veröffentlicht|erstellt|angelegt|geteilt|verteilt/i.test(msg)) return "ok";
  return "info";
}
function tShow(o){
  var el = $("toast"), k = o.ic || tKind(o.msg), ms = o.ms || 5000;
  el.className = "toast tg"+(k==="err" ? " t-err" : "")+(o.btn || o.sub ? "" : " t-sm");
  el.innerHTML = "<span class=\"t-ic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\">"+TIC[k]+"</svg></span>"+
    "<span class=\"t-tx tmsg\""+(o.tap || "")+"><b>"+esc(o.msg)+"</b>"+(o.sub ? "<small>"+esc(o.sub)+"</small>" : "")+"</span>"+(o.btn || "")+
    (o.btn ? "<i class=\"t-pr\" style=\"animation-duration:"+ms+"ms\"></i>" : "");
  el.setAttribute("role", k==="err" ? "alert" : "status");
  el._t0 = Date.now(); el._ov = tOver(); el.hidden = false; el.style.translate = ""; tPlace(); requestAnimationFrame(tPlace); setTimeout(tPlace, 260); setTimeout(tPlace, 700); clearTimeout(toastTimer); // nach renderAll/Übergängen nochmals messen
  toastTimer = setTimeout(function(){ el.hidden = true; if(o.end) o.end(); }, ms);
}
/* Lage: über dem untersten Bedienstreifen. Kandidaten = sichtbare, breite (≥ 40 %) Flächen, die unten anliegen (Unterkante in der unteren Hälfte,
   Oberkante unterhalb von 40 % der Höhe); darauf gestapelte breite Teile (z. B. Umschalter Suche·Gemerkt·Plan über dem Bereich) zählen mit.
   Hohe Bereiche (fast Vollbild) zählen nicht – dann liegt die Meldung über der Leiste unten. Tastatur offen: über der Tastatur. */
var TBOT = ".ch-comp,.ag-card,.pop-card,.dp-sh,#k2dock,#kvSel,.cbn,#sheet,.nav-foot", TSKIP = "#toast,#attr,#nbEdge,#map,#chPtr,#stProbe,#sheetClip"; // #sheet liegt seit v952 im Rahmen #sheetClip (nicht mehr direkt unter body)
/* Bereich unten ändert die Höhe ohne DOM-Änderung (Schrift nachgeladen, Text bricht um, Übergang an der Höhe): Meldung rückt mit
   (Volllauf v1075: Meldung lag auf der Navigationsleiste unten). Beobachtet werden die Kandidaten aus TBOT, sobald eine Meldung sie misst. */
var TRO = window.ResizeObserver ? new ResizeObserver(function(){ var el = $("toast"); if(el && !el.hidden) requestAnimationFrame(tPlace); }) : null;
function tPlace(){
  var el = $("toast"); if(!el || el.hidden) return;
  var vv = window.visualViewport, kb = document.body.classList.contains("kb"), H = vv ? vv.height + vv.offsetTop : innerHeight, W = innerWidth;
  var base = H - (kb ? 0 : safeBottom()) - 8, all = [];
  [].slice.call(document.body.children).concat([].slice.call(document.querySelectorAll(TBOT))).forEach(function(e){
    if(e.hidden || e.matches(TSKIP) || e.closest("[hidden]")) return; var r = e.getBoundingClientRect(); if(r.width < W*0.4 || r.height < 8) return;
    var cs = getComputedStyle(e); if(cs.visibility==="hidden" || +cs.opacity < 0.05 || cs.display==="none") return;
    all.push(r); if(TRO && e.matches(TBOT) && !e.__tro){ e.__tro = 1; TRO.observe(e); } });
  var top = base;
  all.forEach(function(r){ if(r.bottom >= H*0.5 && r.top >= H*0.4 && r.top < top) top = r.top; });
  for(var i = 0; i < 4; i++) all.forEach(function(r){ if(r.top < top && r.bottom >= top - 24 && r.top >= H*0.3) top = r.top; });
  var nb = Math.round(innerHeight - top + 10), ob = parseFloat(el.style.bottom) || 0;
  el.style.top = "auto"; el.style.bottom = nb+"px";
  // Meldung steht schon: neue Lage weich ansteuern statt zu springen (Zucken, 09.12.); beim Erscheinen (tIn läuft) sofort richtig
  if(ob && Math.abs(nb - ob) > 2 && !reduceMotion && el.animate && !el.getAnimations().some(function(a){ return a.animationName==="tIn"; }))
    try { el.animate([{translate:"0 "+(nb - ob)+"px"}, {translate:"0 0"}], {duration:320, easing:"cubic-bezier(.32,.72,0,1)"}); } catch(e){}
  tCtrl();
}
var tTap = 0;
// sichtbare Ebenen über (fast) dem ganzen Bildschirm: Pop-ups, Menüs, Seiten
function tOver(){ var H = innerHeight, W = innerWidth;
  return [].filter.call(document.body.children, function(e){ if(e.hidden || e.id==="toast" || e.id==="map") return false; var r = e.getBoundingClientRect();
    if(r.height < H*0.9 || r.width < W*0.9) return false; var cs = getComputedStyle(e); return cs.display!=="none" && cs.visibility!=="hidden" && +cs.opacity > 0.05; }); }
// Kartenknöpfe rechts (Ebenen, Standort) rutschen nach oben, solange die Meldung sie verdecken würde
function tCtrl(){
  var c = $("ctrl"), el = $("toast"); if(!c) return;
  if(el.hidden){ c.style.translate = ""; return; }
  var cr = {width:c.offsetWidth, top:c.offsetTop, bottom:c.offsetTop + c.offsetHeight}, tb = innerHeight - (parseFloat(el.style.bottom) || 0), tt = tb - el.offsetHeight; // Endlage, nicht die Lage mitten im Einfahren
  c.style.translate = cr.width && cr.bottom > tt - 8 && cr.top < tb ? "0 "+(-Math.round(cr.bottom - tt + 10))+"px" : "";
}
(function(){
  var el = $("toast"); if(!el) return;
  new MutationObserver(function(){ if(el.hidden) tCtrl(); }).observe(el, {attributes:true, attributeFilter:["hidden"]});
  // geht unten etwas auf oder zu (Bereich, Auswahl, Tastatur), rückt die Meldung mit – nur solange sie zu sehen ist
  // nur was die Person selbst öffnet (Tippen nach der Meldung), nicht was die App von sich aus zeigt
  document.addEventListener("pointerdown", function(e){ if(!el.contains(e.target)) tTap = Date.now(); }, true);
  // öffnet sich danach etwas Neues über dem ganzen Bildschirm (Menü, Auswahl, Seite), ist die Meldung erledigt (wie bei iOS) – sie verdeckt sonst dessen Knöpfe
  var tNew = function(){ return tTap > (el._t0 || 0) && Date.now() - tTap < 1500 && tOver().some(function(e){ return (el._ov || []).indexOf(e) < 0; }); };
  var tq = 0; new MutationObserver(function(){ if(el.hidden || tq) return; tq = requestAnimationFrame(function(){ tq = 0; if(el.hidden) return;
      if(tNew()){ el.hidden = true; return; }
      tPlace(); }); })
    .observe(document.body, {subtree:true, childList:true, attributes:true, attributeFilter:["hidden","class"]});
  // Bereich/Auswahl unten angekommen (#sheet im Rahmen #sheetClip seit v952, #kvSel blendet ein): Meldung an die Endlage – während der Fahrt gemessen lag sie sonst falsch
  document.addEventListener("transitionend", function(e){ var x = e.target; if(el.hidden || !x || !x.matches || x===el) return;
    // Ebene blendet erst ein (z. B. Menü „Nachricht gedrückt halten“, opacity 0 → 1): beim Einfügen noch unsichtbar, jetzt erst prüfen, ob sie die Meldung erledigt
    if(x.parentNode===document.body && e.propertyName==="opacity" && tNew()){ el.hidden = true; return; }
    if(x.parentNode===document.body || x.matches(TBOT)) tPlace(); });
  window.addEventListener("resize", tPlace); if(window.visualViewport) visualViewport.addEventListener("resize", tPlace);
  // nach unten wischen schließt (folgt dem Finger, sonst zurückfedern)
  var y0 = null, dy = 0;
  el.addEventListener("touchstart", function(e){ if(e.target.closest("button")) return; y0 = e.touches[0].clientY; dy = 0; el.style.transition = "none"; }, {passive:true});
  el.addEventListener("touchmove", function(e){ if(y0==null) return; dy = Math.max(0, e.touches[0].clientY - y0); el.style.translate = "0 "+dy+"px"; if(dy > 4) e.preventDefault(); }, {passive:false});
  el.addEventListener("touchend", function(){ if(y0==null) return; y0 = null; el.style.transition = "";
    if(dy > 28){ el.style.transition = "translate .16s ease-in, opacity .16s"; el.style.translate = "0 "+(dy + 80)+"px"; el.style.opacity = "0";
      setTimeout(function(){ el.hidden = true; el.style.translate = ""; el.style.opacity = ""; el.style.transition = ""; }, 170); }
    else { el.style.transition = "translate .2s ease-out"; el.style.translate = ""; } });
})();
/* undoLater(fn): fn läuft erst, wenn „Rückgängig“ nicht mehr möglich ist (Hinweis abgelaufen oder vom nächsten ersetzt), bei Rückgängig nie */
var UNDOQ = [];
function undoCommit(){ var q = UNDOQ; UNDOQ = []; q.forEach(function(fn){ try { fn(); } catch(e){} }); }
function undoLater(fn){ UNDOQ.push(fn); }
/* Rückgängig nimmt nur die eigene Aktion zurück (31.12.2026): Was andere in den Sekunden dazwischen geändert haben, bleibt.
   Vorher kam der ganze alte Stand aller Reisen zurück und löschte ihre Änderungen auch bei ihnen. Vorgehen wie beim Abgleich (merge3):
   Ausgangspunkt = Stand nach der Aktion, eigene Seite = Stand davor, andere Seite = Stand jetzt. */
var undoAfter = null;
function undoRun(){
  var V = JSON.parse(undoSnap), A = undoAfter && JSON.parse(undoAfter), ids = {}; undoSnap = undoAfter = null;
  if(!A){ S = V; return; }
  [V, A].forEach(function(o){ Object.keys(o.trips||{}).forEach(function(id){ ids[id] = 1; }); });
  Object.keys(ids).forEach(function(id){ var v = V.trips[id], a = A.trips[id], n = S.trips[id];
    if(!v){ delete S.trips[id]; return; }              // durch die Aktion entstanden
    if(!a){ S.trips[id] = v; return; }                 // durch die Aktion entfernt
    if(!n || jeq(v, a)) return;                        // inzwischen von anderen entfernt bzw. gar nicht betroffen
    if(jeq(n, a)){ S.trips[id] = v; return; }
    v.updatedAt = Math.max(v.updatedAt||0, n.updatedAt||0) + 1; S.trips[id] = merge3(a, v, n); });
  if(S.trips[V.cur]) S.cur = V.cur;
}
function toast(msg, undo, sub){
  undoCommit(); undoAfter = null;
  if(undo && undoSnap) setTimeout(function(){ if(undoSnap) undoAfter = snapshot(); }, 0);   // Stand gleich nach der Aktion
  if(kvMute){ undoSnap = null; return; } // Ziehen in den Plan der Kartenansicht: keine Meldung (Aufleuchten reicht)
  tShow({msg:msg, sub:sub, btn:undo ? "<button type=\"button\" data-act=\"undo\">Rückgängig</button>" : "", ms:5000, end:function(){ undoSnap = undoAfter = null; undoCommit(); }});
}
function plan(id, k, at){
  var p = P(id); if(!p || dayOf(id) || !dayByKey(k)) return;
  undoSnap = snapshot(); if(T().places[id]) delete T().places[id].park;
  var idx = at!=null && at >= 0 && at <= ord(k).length ? at : insertIdx(k, p);
  ord(k).splice(idx, 0, id);
  var oe = ohInfo(p), ow = oe && ohCheck(oe.W, k, ""); if(!ohOf(p)){ OHNEW[id] = 1; ohWant(p); }
  save(); toast(p.n+" ist jetzt Stopp "+stopNo(id, k)+" am "+dayByKey(k).lbl+(ow && ow.closed ? " – laut "+oe.src+" an dem Tag geschlossen" : ""), true);
}
/* Einplanen von der Karte: ans Ende oder zwischen zwei Punkte des Tages */
var PLANCTX = null;
function planPick(btn){
  var D = dayByKey(cur); if(!D) return;
  var isLp = btn.getAttribute("data-lp")==="1";
  PLANCTX = {poi:btn.getAttribute("data-poi")==="1", lp:isLp && lpPt ? JSON.parse(JSON.stringify(lpPt)) : null, pid:btn.getAttribute("data-pid") || sel, name:btn.getAttribute("data-poi")==="1" ? (poiSel && poiSel.n) : isLp ? ((lpPt && (lpPt.n || lpPt.addr)) || "Markierter Ort") : (P(btn.getAttribute("data-pid") || sel) || {}).n};
  planAsk();
}
/* Nochmal besuchen: an einem weiteren Tag einplanen – mit derselben Frage „Ans Ende / Dazwischen“ */
function revisitAsk(id, k){
  var r = rootOf(id), p = P(r), D = dayByKey(k); if(!p || !D) return false;
  if(visitsOf(r).some(function(v){ return v.k===k; })){ toast(p.n+" ist am "+D.lbl+" schon eingeplant", false); return false; }
  // leerer Tag: nichts zu fragen
  if(!ord(k).length){ revisit(id, k); return false; }
  PLANCTX = {rev:r, k:k, pid:r, name:p.n}; planAsk(); return true;
}
function planAsk(){
  var c = PLANCTX, zf = !c.rev && zMulti() ? zielOfP(P(c.pid) || (c.lp && hasLoc(c.lp) ? c.lp : null)) : null;
  // Roadtrip: Ort liegt bei einem anderen Ziel als der Kartentag → ersten passenden Tag vorschlagen
  if(zf && !c.k && ortsOn(cur).indexOf(zf) < 0){ var fd = days().filter(function(d){ return ortsOn(d.key).indexOf(zf) > -1; })[0]; if(fd) c.k = fd.key; }
  var k = c.k || cur, D = dayByKey(k); if(!D){ PLANCTX = null; return; }
  var n = ord(k).filter(function(id){ return !T().done[id]; }).length, N = ord(k).filter(function(id){ var q = P(id); return !(q && q.k==="hotel"); }).length;
  var el = buPop("planPop", function(){ el.hidden = true; PLANCTX = null; }); // Bereich von unten (08.12.2026)
  // Tag wählbar (außer bei „Nochmal besuchen“, dort ist der Tag schon gewählt); Kartentag und heute gekennzeichnet
  var tk0 = todayKey(), dl = days(), chips = (!c.rev && dl.length > 1) ? "<div class=\"plan-days\" role=\"radiogroup\" aria-label=\"Tag\">"+dl.map(function(d){
      var on = d.key===k, tags = (d.key===cur ? "<em class=\"pd-map\">Karte</em>" : "")+(d.key===tk0 ? "<em class=\"pd-today\">Heute</em>" : ""), fit = zf && ortsOn(d.key).indexOf(zf) > -1;
      return "<button type=\"button\" role=\"radio\" aria-checked=\""+on+"\" class=\"pd"+(on ? " on" : "")+(fit ? " fit" : "")+"\""+(fit ? " title=\"Tag in "+esc(zf.n)+"\"" : "")+" data-act=\"plankday\" data-day=\""+d.key+"\" style=\"--dc:"+dayColor(d)+"\"><i>"+d.n+"</i><b>"+esc(d.lbl)+"</b>"+(tags ? "<span>"+tags+"</span>" : "")+"</button>"; }).join("")+"</div>" : "";
  buShow(el, "<div class=\"pop-card plan-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Einplanen\">"+buHead("„"+esc(PLANCTX.name || "Ort")+"“ einplanen", "data-act=\"plancancel\"")+"<p class=\"note plan-q\">"+(chips ? "Zu welchem Tag – und wohin im Tagesplan?" : "Zu "+esc(D.lbl)+" hinzufügen – wohin im Tagesplan?")+"</p>"+chips+
    "<button type=\"button\" class=\"plan-opt\" data-act=\"planend\"><span class=\"ai\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 5h9M4 9h9M4 13h5M15 11v6M12 14h6\"/></svg></span><span><b>Ans Ende</b><small>als Stopp "+(N+1)+"</small></span></button>"+
    // „Dazwischen“ steht immer da (bei leerem Tag ausgegraut), damit „Ans Ende“ beim Tageswechsel nicht verrutscht
    (n || chips ? "<button type=\"button\" class=\"plan-opt\""+(n ? " data-act=\"planins\"" : " disabled aria-disabled=\"true\"")+"><span class=\"ai\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 4h12M4 16h12M10 7v6M7 10h6\"/></svg></span><span><b>Dazwischen einschieben …</b><small>"+(n ? "zwischen zwei offene Punkte des Tages" : "an diesem Tag noch nichts offen")+"</small></span></button>" : "")+
    planSlotOpts(k)+"</div>");
  // nur die Tagesleiste scrollen – scrollIntoView verschiebt sonst das ganze Popup aus dem Bild
  var on0 = el.querySelector(".pd.on"), row0 = el.querySelector(".plan-days"); if(on0 && row0) row0.scrollLeft = Math.max(0, on0.offsetLeft - (row0.clientWidth - on0.offsetWidth)/2);
  el.scrollLeft = 0; el.scrollTop = 0;
}
/* „+ zur Planung“: Ort als Alternative zu einem offenen Platzhalter (Ferdinand 11.12.2026). Platzhalter des gewählten Tags zuerst, dann die übrigen mit Tag. */
function planSlotPid(){ var c = PLANCTX; if(!c || c.rev) return ""; if(c.poi){ var ex = poiSel && typeof poiExisting==="function" ? poiExisting(poiSel) : ""; return ex ? rootOf(ex) : ""; } if(c.lp) return ""; return P(c.pid) ? rootOf(c.pid) : ""; }
function planSlotOpts(k){
  var c = PLANCTX; if(!c || c.rev || typeof slotsOpen!=="function") return ""; var q0 = c.pid && !c.poi && !c.lp ? P(c.pid) : null; if(q0 && (q0.k==="slot" || q0.k==="hotel")) return "";
  // nur die Platzhalter des oben gewählten Tags (Ferdinand 11.12.2026, IMG_3443)
  var ss = slotsOpen().filter(function(x){ return x.k===k; }); if(!ss.length) return ""; var r = planSlotPid();
  return "<p class=\"note plan-q plan-sq\">Als Alternative für einen Platzhalter</p>"+ss.map(function(x){ var s = P(x.id), D = dayByKey(x.k), n = slotAlts(x.id).length, on = !!r && slotAlts(x.id).indexOf(r) > -1, tm = timeOf(x.id);
    var sub = (x.k!==k && D ? D.lbl+" · " : "")+(tm ? tm+" · " : "")+(on ? "schon Alternative" : n ? n+(n===1 ? " Alternative" : " Alternativen") : "noch keine Alternative");
    return "<button type=\"button\" class=\"plan-opt plan-slot\""+(on ? " disabled aria-disabled=\"true\"" : " data-act=\"planslot\" data-sid=\""+x.id+"\"")+" style=\"--dc:"+(D ? dayColor(D) : "var(--accent)")+"\"><span class=\"ai\">"+slotIco(s)+"</span><span><b>"+esc(s.n)+"</b><small>"+esc(sub)+"</small></span></button>"; }).join("");
}
function planSlotDo(sid){
  var c = PLANCTX; PLANCTX = null; var s = P(sid); if(!c || !s || s.k!=="slot" || isRO()) return;
  undoSnap = snapshot();
  if(c.poi){ SLOTADD = sid; SLOTQ = 1; poiAdd("wish", null, dayOf(sid)); return; } // Ort der Karte: merken, dann Alternative (slotAfterAdd)
  var pid = "";
  if(c.lp){ if(lpPt) lpClose(); var q0 = c.lp; pid = uid("w");
    T().places[pid] = {id:pid, own:1, n:(q0.n || q0.addr || "Markierter Ort").slice(0,80), c:"sight", list:(T().lists[0]||{}).id||null, note:"", addr:(q0.addr||"").slice(0,120), la:q0.la, lo:q0.lo}; }
  else pid = c.pid;
  if(!P(pid)) return; SLOTADD = sid; SLOTQ = 1; slotAfterAdd(pid);
}
function planPopClose(){ var el = $("planPop"); if(el) el.hidden = true; }
function planDo(at){
  var c = PLANCTX; PLANCTX = null; if(!c) return;
  if(c.rev){ revisit(c.rev, c.k, at); renderAll(); if(typeof jp!=="undefined" && jp && $("jPop") && !$("jPop").hidden){ if(jp.pid===c.rev && !jp.dk) jp.dk = dayOf(c.rev); renderJPop(); } return; }
  var k = c.k && dayByKey(c.k) ? c.k : cur;
  if(c.poi){ poiAdd("day", at, k); return; }
  if(c.lp){ if(lpPt) lpClose(); var q0 = c.lp, D0 = dayByKey(k); if(!D0) return; var npid = uid("w");
    T().places[npid] = {id:npid, own:1, n:(q0.n || q0.addr || "Markierter Ort").slice(0,80), c:"sight", list:(T().lists[0]||{}).id||null, note:"", addr:(q0.addr||"").slice(0,120), la:q0.la, lo:q0.lo};
    plan(npid, k, at); tab = "day"; renderAll(); select(npid); return; }
  var id = c.pid; if(!P(id)) return;
  if(dayOf(id) && dayOf(id)!==k) revisit(id, k, at); else plan(id, k, at);
  sel = id; renderAll();
  // Karte zeigt danach den ganzen Tag mit dem neuen Stopp – nicht nur den letzten Ort
  if(k===cur) setTimeout(fitDay, 60);
}
function planNodes(){
  var k = (PLANCTX && PLANCTX.k) || cur, D = dayByKey(k), H = D && hRim(D), HS = D && hRimS(D), o = ord(k), nodes = [];
  // heute mit bekanntem Standort: Start ist der aktuelle Ort, nicht das Hotel
  var live = k===todayKey() ? meAnchor() : null;
  nodes.push(live ? {n:"Mein Standort", h:true, me:true} : HS ? {n:HS.n, h:true} : {n:"Tagesbeginn", h:true, pseudo:true});
  o.forEach(function(id, i){ if(T().done[id]) return; var p = P(id); nodes.push({n:p ? p.n : "?", id:id, oi:i, no:stopNo(id, k) || i+1, hs:p && p.k==="hotel"}); });
  nodes.push(H ? {n:H.n, h:true} : {n:"Tagesende", h:true, pseudo:true});
  return nodes;
}
function openPlanIns(first){
  var c = PLANCTX; if(!c) return; c.first = first==null ? null : first;
  var nodes = planNodes(), D = dayByKey(c.k || cur), f = c.first;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Einschieben\"><div class=\"pop-head\"><h4>„"+esc(c.name || "Ort")+"“ einschieben</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">"+(f==null ? "Tippe auf die beiden Punkte, zwischen die der neue Stopp kommen soll." : "„"+esc(nodes[f].n)+"“ gewählt – jetzt den Punkt davor oder danach antippen.")+"</p><div class=\"pop-list addlist vm2\">";
  nodes.forEach(function(n, i){
    var on = f===i, near = f!=null && Math.abs(f - i)===1, off = f!=null && !on && !near;
    var badge = n.me ? "<span class=\"ai vm2-n\" style=\"background:#007AFF;color:#fff\">●</span>" : n.h ? "<span class=\"ai vm2-n hs\">"+(n.pseudo ? "•" : "H")+"</span>" : n.hs ? "<span class=\"ai vm2-n hs\">H</span>" : "<span class=\"ai vm2-n\" style=\"background:"+(n.done ? "var(--muted)" : D ? dayColor(D) : "var(--accent)")+"\">"+(n.done ? "✓" : n.no)+"</span>";
    h += "<button type=\"button\" data-act=\"planinspick\" data-i=\""+i+"\" class=\""+(on ? "vm2-on" : "")+(off ? " vm2-off" : "")+(near ? " vm2-near" : "")+"\">"+badge+"<span class=\"dt\"><b>"+esc(n.n)+"</b>"+(on ? "<small>erster Punkt</small>" : near ? "<small>antippen zum Einschieben</small>" : i===0 && n.me ? "<small>Aktueller Ort</small>" : i===0 && !n.pseudo ? "<small>Start</small>" : i===nodes.length-1 && !n.pseudo ? "<small>Ende</small>" : "")+"</span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>";
    if(i < nodes.length - 1) h += "<div class=\"vm2-leg"+(f!=null && (i===f || i===f-1) ? " hi" : "")+"\"></div>";
  });
  h += "</div></div>"; catKeep(h);
}
function catKeep(h){ var cp = $("catPop"), sv = []; if(!cp.hidden) cp.querySelectorAll("*").forEach(function(x){ if(x.scrollTop) sv.push([x.className, x.scrollTop]); }); var s0 = cp.scrollTop;
  cp.innerHTML = h; cp.hidden = false; cp.scrollTop = s0; sv.forEach(function(v){ var x = v[0] ? cp.getElementsByClassName(String(v[0]).split(" ")[0])[0] : null; if(x) x.scrollTop = v[1]; }); }
function planInsPick(i){
  var c = PLANCTX; if(!c) return; var f = c.first;
  if(f==null || f===i){ openPlanIns(f===i ? null : i); return; }
  if(Math.abs(f - i)!==1){ openPlanIns(i); return; }
  var nodes = planNodes(), a = nodes[Math.min(f, i)], b = nodes[Math.max(f, i)];
  var at = b.oi!=null ? b.oi : a.oi!=null ? a.oi + 1 : ord(c.k || cur).length; closeCatPop(); planDo(at);
}
/* Stopp auf einen anderen Tag verschieben (an die Stelle, an die auch neue Stopps kommen) */
function moveToDay(id, to){
  var from = dayOf(id), p = P(id); if(!p || !from || from===to || !dayByKey(to)) return false;
  var r = rootOf(id);
  if(visitsOf(r).some(function(v){ return v.k===to && v.id!==id; })){ toast(p.n+" ist am "+dayByKey(to).lbl+" schon eingeplant", false); return false; }
  undoSnap = snapshot();
  T().order[from] = ord(from).filter(function(x){ return x!==id; });
  var idx = insertIdx(to, p); ord(to).splice(idx, 0, id);
  save(); toast(p.n+" verschoben auf "+dayByKey(to).lbl+" (Stopp "+(idx+1)+")", true);
  return true;
}
function unplan(id){
  var k = dayOf(id); if(!k) return;
  undoSnap = snapshot();
  T().order[k] = ord(k).filter(function(x){ return x!==id; });
  delete T().done[id];
  var p = P(id);
  if(p && p.of){ // weiterer Besuch: Kopie ganz entfernen
    var t = T(); delete t.places[id]; ["times","rating","notes","photos","legMode","legAlt","legOpt","legLine"].forEach(function(f){ if(t[f]) delete t[f][id]; });
    save(); toast(p.k==="hotel" ? "Zwischenstopp im Hotel entfernt" : "Weiterer Besuch von "+p.n+" entfernt", true); return;
  }
  save(); toast(P(id).n+" ist wieder gemerkt", true);
}
function openCatPop(){
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Kategorie wählen\"><div class=\"pop-head\"><h4>Kategorie wählen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list\">";
  CATS.forEach(function(c){ if(c[0]==="event") return; h += "<button type=\"button\" data-act=\"dcat\" data-cat=\""+c[0]+"\" aria-pressed=\""+(draft.c===c[0])+"\">"+badge(c[0])+"<span>"+esc(c[1])+"</span></button>"; });
  $("catPop").innerHTML = h + "</div></div>"; $("catPop").hidden = false;
  var b = $("catPop").querySelector("[aria-pressed=true]") || $("catPop").querySelector("[data-act=dcat]"); if(b) b.focus();
}
var dayPopFor = null, dayPopMove = false;
/* „Tag wählen“ als Bereich von unten, Entwurf C „Zeitleiste“ (Ferdinand 08.12.2026): Griff, × links, Titel mittig; oben runde Knöpfe
   „Alle Tage“/„Rückblick“, darunter die Tage an einer senkrechten Linie, Ziele als Abschnitte, rechts Balken „erledigt“ in Tagesfarbe.
   Fährt mit der Feder ein (srup), lässt sich nach unten wegwischen (WEG). Gleicher Aufbau beim Verschieben/Hinzufügen. */
function openDayPop(forId, mv){
  dayPopFor = forId || null; dayPopMove = !!(mv && dayPopFor && dayOf(dayPopFor));
  var mvFrom = dayPopMove ? dayOf(dayPopFor) : "";
  var rv = dayPopFor ? visitsOf(dayPopFor).map(function(v){ return v.k; }) : [];
  var tt = dayPopMove ? "Auf welchen Tag verschieben?" : dayPopFor ? (dayOf(rootOf(dayPopFor)) ? "An welchem Tag nochmal hin?" : "Zu welchem Tag hinzufügen?") : "Tag wählen";
  var tk = todayKey(), ao = allOn(), h = "<div class=\"pop-card dp-sh\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Tag wählen\">"+shHead(shBtn("catclose"), esc(tt), "", "")+"<div class=\"dp-b\">";
  if(!dayPopFor){
    h += "<div class=\"dp-acts\"><button type=\"button\" class=\"dayall\" data-act=\"dayall\" aria-pressed=\""+ao+"\"><span class=\"dp-rb\">"+ic("days")+"</span><span class=\"dp-l\">Alle Tage</span></button>";
    if(k2() && dayByKey(cur) && rcStops(cur).all.length){ var rcf = rcFut(cur); h += "<button type=\"button\" class=\"dprc"+(rcf ? " off" : "")+"\" data-act=\"recap\" data-day=\""+cur+"\""+(rcf ? " aria-disabled=\"true\"" : "")+" aria-label=\"Rückblick des Tages"+(rcf ? " – "+RCFUT : "")+"\"><span class=\"dp-rb\">"+ic("play")+"</span><span class=\"dp-l\">Rückblick</span></button>"; } // früher im ⋯ des Tages
    // Tag im Chat schicken: Kreiskachel rechts neben Vorschau (Ferdinand 08.12.: ⋯ entfällt, „Tag teilen“ hierher); Symbol = Teilen von Apple (Ferdinand 19.12.2026)
    if(k2() && acct.user && dayByKey(cur) && ord(cur).filter(function(x){ return !isHStop(x); }).length && !isViewerOf(S.cur)) h += "<button type=\"button\" class=\"dpsh\" data-act=\"dayshare\" data-day=\""+cur+"\" aria-label=\"Tag im Chat schicken\"><span class=\"dp-rb\">"+ic("share")+"</span><span class=\"dp-l\">Teilen</span></button>";
    h += "</div>";
  }
  var zl0 = null, zfit = dayPopFor && !dayPopMove && zMulti() ? zielOfP(P(dayPopFor)) : null, ds = days();
  if(zfit) h += "<p class=\"note dp-fit\">"+ic("pin", "ii")+"Passend: Tage in "+esc(zfit.n)+"</p>";
  h += "<div class=\"dp-tl\">";
  ds.forEach(function(d){
    var zl = ortLbl(d.key); if(zMulti() && zl!==zl0){ var zds = ds.filter(function(x){ return ortLbl(x.key)===zl; }), zn = zds.length;
      // Vorschlag 1 (Ferdinand 17:42): jedes Ziel als eigene Insel mit Name, Anzahl Tage und Zeitraum
      if(zl0!==null) h += "</div>"; h += "<div class=\"dp-isl\">";
      h += "<h5 class=\"dp-z\"><span class=\"dp-zp\">"+ic("pin", "ii")+"</span><b>"+esc(zl || "ohne Ziel")+"</b><small> · "+zn+(zn===1 ? " Tag" : " Tage")+(zn > 1 ? " · "+esc(rangeLabel(zds[0].key, zds[zn-1].key)) : "")+"</small></h5>"; zl0 = zl; }
    var ids = T().order[d.key]||[], dn = ids.filter(function(x){ return T().done[x]; }).length;
    var here = dayPopMove && d.key===mvFrom, already = rv.indexOf(d.key) > -1 && !here;
    var fit = zfit && ortsOn(d.key).indexOf(zfit) > -1, on = dayPopMove ? here : dayPopFor ? already : !ao && cur===d.key;
    h += "<button type=\"button\" class=\"dp-r"+(fit ? " dp-ok" : "")+(tk && d.key < tk ? " dp-past" : "")+"\" data-act=\""+(dayPopMove?"movepick":dayPopFor?"revpick":"daypick")+"\" data-day=\""+d.key+"\" aria-pressed=\""+on+"\""+(already?" disabled":"")+" style=\"--dc:"+dayColor(d)+"\">"+
      "<span class=\"b"+yel(d)+"\">"+d.n+"</span><span class=\"dt\"><b>"+esc(d.title)+(d.key===tk?" <em>Heute</em>":"")+"</b><small>"+(here ? "aktueller Tag · " : already ? "schon eingeplant · " : "")+(ids.length ? ids.length+(ids.length===1?" Stopp":" Stopps")+(dn?" · "+dn+" erledigt":"") : "noch leer")+(d.hint?" · "+esc(d.hint):"")+"</small></span>"+
      (ids.length ? "<span class=\"dp-bar\" aria-hidden=\"true\"><i style=\"width:"+Math.round(dn*100/ids.length)+"%\"></i></span>" : "")+"</button>";
  });
  if(zl0!==null) h += "</div>";
  var cp = $("catPop"); cp.innerHTML = h+"</div></div></div>"; cp.hidden = false;
  var b = cp.querySelector(".dp-r[aria-pressed=true]") || cp.querySelector("[aria-pressed=true]");
  if(b){ try { b.focus({preventScroll:true}); } catch(e){ b.focus(); }
    var sc = cp.querySelector(".dp-b"); if(sc && b.classList.contains("dp-r")){ var r = b.getBoundingClientRect(), rs = sc.getBoundingClientRect(); if(r.bottom > rs.bottom - 8) sc.scrollTop += r.top - rs.top - rs.height/3; } }
}
function closeCatPop(){ chPlsStop(); locMapOff(); ZI = null; $("catPop").hidden = true; locSt = null; }
function endPick(){ pick = null; $("pick").hidden = true; if(viaPick) endViaPick(); if(vmPick) endVmPick(); }
/* Wegpunkt per Karte einer Strecke zuordnen: die beiden Punkte antippen, zwischen denen er liegen soll */
var vmPick = null;
function vmNode(id){ var f = null; dayLegs(cur).some(function(pr){ if(pr[0].id===id){ f = pr[0]; return true; } if(pr[1].id===id){ f = pr[1]; return true; } return false; }); return f; }
function vmBanner(){ var b = $("pick"); if(!vmPick) return; var f = vmPick.first && vmNode(vmPick.first);
  b.querySelector("span").innerHTML = "<b>Wegpunkt zuordnen</b><br><small>"+(f ? "„"+esc(f.n || "Hotel")+"“ gewählt – tippe jetzt auf den Punkt davor oder danach." : "Tippe auf die beiden Punkte, zwischen denen der Wegpunkt liegen soll.")+"</small>";
  $("pickCancel").textContent = "Abbrechen"; b.hidden = false; }
function endVmPick(){ vmPick = null; $("pick").hidden = true; $("pick").querySelector("span").textContent = "Tippe auf die Karte, um den Ort zu setzen."; $("pickCancel").textContent = "Abbrechen"; scheduleOverlay(); }
function vmTap(x, y){
  var LG = dayLegs(cur), best = null, bd = 30;
  LG.forEach(function(pr){ [pr[0], pr[1]].forEach(function(n){ if(!n || !hasLoc(n) || n.id==="me") return; var z = pt(n), d = Math.hypot(z[0]-x, z[1]-y); if(d < bd){ bd = d; best = n.id; } }); });
  if(!best){ toast("Tippe direkt auf einen Punkt des Tagesplans.", false); return; }
  if(!vmPick.first || vmPick.first===best){ vmPick.first = best; if(navigator.vibrate) navigator.vibrate(8); vmBanner(); scheduleOverlay(); return; }
  var a = vmPick.first, b = best, to = -1;
  LG.forEach(function(pr, j){ if(to < 0 && pr[0].id && pr[1].id && ((pr[0].id===a && pr[1].id===b) || (pr[0].id===b && pr[1].id===a))) to = j; });
  if(to < 0){ toast("Diese beiden Punkte liegen im Tagesplan nicht direkt hintereinander.", false); vmPick.first = best; vmBanner(); scheduleOverlay(); return; }
  var from = LG[vmPick.li], dest = LG[to];
  if(to!==vmPick.li && from){ var mv = legVia(from[0], from[1]).slice(), mq = mv.splice(vmPick.vi, 1)[0]; if(mq){ setLegVia(from[0], from[1], mv); addVia(dest[0], dest[1], {la:mq[0], lo:mq[1]}); } }
  toast("Wegpunkt liegt jetzt zwischen „"+(dest[0].n || "Hotel")+"“ und „"+(dest[1].n || "Hotel")+"“", false);
  endVmPick(); renderSheet(); scheduleOverlay();
}
var viaPick = null;
function viaBanner(){ var lp = viaPick && dayLegs(cur)[viaPick.li]; if(!lp) return; var n = legVia(lp[0], lp[1]).length, b = $("pick");
  b.querySelector("span").innerHTML = "<b>Fußweg lenken</b> · "+esc(lp[0].n || "Start")+" → "+esc(lp[1].n || "Ziel")+"<br><small>Tippe auf die Karte, um einen Wegpunkt zu setzen"+(n ? ", auf einen Wegpunkt, um ihn zu löschen" : "")+".</small>";
  $("pickCancel").textContent = "Fertig"; b.hidden = false; }
function startViaPick(li){
  var lp = dayLegs(cur)[li]; if(!lp) return;
  pick = null; viaPick = {li:li}; legSel = li; layers.route = true; select(null); viaBanner();
  setSheet(desktop.matches ? sheetState : "min"); fitPoints([lp[0], lp[1]].concat(legVia(lp[0], lp[1]).map(function(q){ return {la:q[0], lo:q[1]}; })), 1); scheduleOverlay();
}
/* Wegpunkt erneut antippen (Ferdinand 20.12.2026): zwei Glas-Kreise wachsen aus dem Punkt und rahmen ihn ein, Mülleimer
   gedämpft rot links vom Punkt (löscht sofort), × rechts vom Punkt (schließt). Tipp daneben, Karte bewegen oder Esc schließt sie. */
function viaAskClose(){ var el = $("viaAsk"); if(el) el.remove(); document.removeEventListener("keydown", viaAskKey, true); }
function viaAskKey(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); viaAskClose(); } }
function viaAskOpen(m, li, q){
  viaAskClose(); if(!q) return;
  var r = map.getContainer().getBoundingClientRect(), x = r.left + m.x, y = r.top + m.y, H = 44, G = 14, W = 44 + 2*G + 44;
  // Punkt in der Mitte: Mülleimer links vom Punkt, × rechts davon (Ferdinand 20.12.2026, IMG_3570)
  var el = document.createElement("div"); el.id = "viaAsk"; el.setAttribute("role", "group"); el.setAttribute("aria-label", "Wegpunkt");
  el.style.left = Math.max(10, Math.min(innerWidth - W - 10, x - W/2))+"px"; el.style.top = Math.max(10, Math.min(innerHeight - H - 10, y - H/2))+"px";
  el.style.gap = (2*G)+"px"; el.style.transformOrigin = (x - Math.max(10, Math.min(innerWidth - W - 10, x - W/2)))+"px 50%";
  el.innerHTML = "<button type=\"button\" class=\"va-del\" aria-label=\"Wegpunkt löschen\">"+ic("del")+"</button><button type=\"button\" class=\"va-x\" aria-label=\"Abbrechen\">"+ic("close")+"</button>";
  el.addEventListener("click", function(ev){ ev.stopPropagation(); var b = ev.target.closest("button"); if(!b) return; viaAskClose();
    if(!b.classList.contains("va-del")) return;
    var l2 = dayLegs(cur)[li]; if(!l2) return; var vv0 = legVia(l2[0], l2[1]).slice(), j = vv0.findIndex(function(p){ return p===q || (p && p[0]===q[0] && p[1]===q[1]); }); if(j < 0) return;
    vv0.splice(j, 1); setLegVia(l2[0], l2[1], vv0); if(navigator.vibrate) navigator.vibrate(8); toast("Wegpunkt gelöscht", false);
    if(viaPick) viaBanner(); scheduleOverlay(); renderSheetSoon(); });
  document.body.appendChild(el); document.addEventListener("keydown", viaAskKey, true);
  if(!viaAskOpen.mv){ viaAskOpen.mv = true; map.on("movestart", function(e){ if(e && e.originalEvent) viaAskClose(); }); }   // nur wenn man die Karte selbst bewegt
}
function endViaPick(){ viaAskClose(); viaPick = null; legSel = -1; $("pick").hidden = true; $("pick").querySelector("span").textContent = "Tippe auf die Karte, um den Ort zu setzen."; $("pickCancel").textContent = "Abbrechen"; scheduleOverlay(); }

/* Tipp außerhalb eines offenen Menüs (⋯-Menüs/Auswahllisten #jpMenu, Reise-, Haupt-, Ebenen-, Plus-Menü) schließt nur das Menü:
   der ganze Tipp wird verschluckt (pointer/touch/mouse/click, auch der Fokus-Abfang der Tastaturlogik), erst der nächste wirkt darunter.
   Am window in der Capture-Phase – läuft damit vor allen document-Abfängen. Pop-ups mit eigenem Hintergrund fangen den Tipp selbst. */
(function(){
  var MENUS = "#jpMenu,#mainMenu,#tripMenu,#layers,#laySub,#addMenu,.wm-box.addon .wm-addm", ABOVE = "#dmSpot";   // ABOVE: Ebenen über dem Menü (Demo-Hinweis „Zurück zur Demo“)
  var on = false, ended = false, until = 0;
  function open(){ return [].slice.call(document.querySelectorAll(MENUS)).filter(function(m){ return !m.hidden && m.isConnected; }); }
  function eat(e){ e.stopImmediatePropagation(); if(e.cancelable && !/^(touchstart|pointerdown|touchmove|pointermove)$/.test(e.type)) e.preventDefault(); }   // Bewegen nicht verhindern: Wischen scrollt weiter
  function down(e){
    if(on && !ended){ eat(e); return; }                                       // gleiche Berührung (pointerdown → touchstart)
    on = false; if(e.type==="touchstart" && e.touches.length > 1) return;
    var ms = open(), t = e.target; if(!ms.length || !t || !t.closest) return;
    if(ms.some(function(m){ return m.contains(t); }) || t.closest(ABOVE)) return;
    on = true; ended = false; until = Infinity;
    if($("jpMenu")) closeJpMore();
    closeMenus();
    eat(e);
  }
  function up(e){ if(!on) return; eat(e); ended = true; until = Date.now() + 500; }
  function late(e){ if(!on) return; if(Date.now() > until){ on = false; return; } eat(e); }
  ["pointerdown", "touchstart"].forEach(function(n){ window.addEventListener(n, down, {capture:true, passive:false}); });
  ["pointerup", "touchend", "touchcancel"].forEach(function(n){ window.addEventListener(n, up, {capture:true, passive:false}); });
  ["pointermove", "touchmove", "mousedown", "mouseup", "click", "dblclick", "contextmenu"].forEach(function(n){ window.addEventListener(n, late, {capture:true, passive:false}); });
  // Sicherheitsnetz (iOS): bekommt ein Feld während des verschluckten Tipps trotzdem den Fokus, wieder lösen
  document.addEventListener("focusin", function(e){ if(on && Date.now() <= until && e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)){ try { e.target.blur(); } catch(x){} } }, true);
})();

/* Tipp daneben schließt ein Pop-up nur, wenn der Finger auch auf dem Hintergrund aufgesetzt hat
   (iOS verschiebt das Pop-up beim Antippen von Feldern; der Loslass-Punkt landet dann sonst auf dem Hintergrund) */
var bgDown = null;
document.addEventListener("pointerdown", function(e){ bgDown = e.target; }, true);
document.addEventListener("click", function(e){
  if(e.target && e.target.id && /^(zPop|catPop|acctPop|suPop|tripPop|srchPop|jPop)$/.test(e.target.id) && bgDown && bgDown!==e.target) return;
  if(e.target.id==="zPop"){ zCloseUser(); return; }
  if(e.target.id==="catPop"){ if(lpPt){ if(Date.now()-lpAt > 900) lpClose(); } else if(!fgCancel()) closeCatPop(); return; }
  if(e.target.id==="acctPop"){ accBack(); return; }
  if(e.target.id==="suPop"){ closeSignup(); return; }
  if(e.target.id==="tripPop"){ if(!tdraft) closeTrip(); return; } // Formular: nur × oder Abbrechen schließen, ein Fehltipp verwirft keine Eingaben
  if(e.target.id==="srchPop"){ if(!KVSR) closeSearch(); return; }
  if(e.target.id==="jPop"){ closeJPop(); return; }
  var t = e.target.closest("[data-act],[data-tab]");
  if(!t) return;
  if(t.hasAttribute("data-tab") && !t.hasAttribute("data-act")){ tab = t.getAttribute("data-tab"); renderSheet(); scheduleOverlay(); if(sheetState==="peek") setSheet("mid"); return; }
  var act = t.getAttribute("data-act");
  if(RO_ACTS[act] && isRO() && !(t.closest && t.closest("#tForm")) && !((act==="lmode" || act==="legalt") && !isViewer())){ /* Unterwegs (eigene Reise): Verkehrsmittel/Route einer Etappe darf man unterwegs wechseln */ /* Reiseformular (neue Reise / Reise bearbeiten) gehört nicht zur gerade angezeigten, abgeschlossenen Reise */ e.preventDefault(); toast(isViewer() ? "Als Beobachter kannst du nur ansehen." : "Abgeschlossene Reise: zum Ändern „Reise bearbeiten“ antippen.", false); return; }
  // Löschen u. Ä. erst nach Bestätigung (Wischen hat stattdessen „Rückgängig“)
  var cf = CONFIRM[act];
  if(cf){
    var cfT = cf[0], cfTrip = act==="deltrip" ? S.trips[S.cur] : t.getAttribute("data-trip") ? S.trips[t.getAttribute("data-trip")] : null;
    if(cfTrip && /^(deltrip|pfdel|trippurge)$/.test(act)) cfT = "„"+(cfTrip.name||"Reise")+"“ "+(act==="trippurge" ? "endgültig löschen?" : "löschen?");
    if(t.getAttribute("data-ok")!=="1"){ e.preventDefault(); askConfirm(cfT, cf[1], cf[2], function(){ t.setAttribute("data-ok", "1"); if(document.body.contains(t)) t.click(); else { t.hidden = true; document.body.appendChild(t); t.click(); t.remove(); } }); return; }
    t.removeAttribute("data-ok");
  }
  var holder = t.closest("[data-id]"), id = holder ? holder.getAttribute("data-id") : null;
  switch(act){
    case "daypop": closeMenus(); openDayPop(); break;
    case "revpick": closeCatPop(); var rvId = dayPopFor; dayPopFor = null; if(revisitAsk(rvId, t.getAttribute("data-day"))) break; renderAll(); if(jp && !$("jPop").hidden){ if(jp.pid===rvId && !jp.dk) jp.dk = dayOf(rvId); renderJPop(); } break;
    case "movepop": closeMenus(); openDayPop(t.getAttribute("data-pid") || id || sel, true); break;
    case "movepick": closeCatPop(); var mvId = dayPopFor, mvTo = t.getAttribute("data-day"); dayPopFor = null; dayPopMove = false;
      if(mvTo!==dayOf(mvId) && moveToDay(mvId, mvTo)){ renderAll(); if(jp && jp.pid===mvId && !$("jPop").hidden){ jp.dk = mvTo; renderJPop(); } } break;
    case "hotelstopadd": closeAddMenu(); var hdone = ord(cur).filter(function(x){ return T().done[x]; }), hlast = hdone[hdone.length-1];
      hotelStop(cur, hlast); if(hotelById(sel)) sel = null; tab = "day"; renderAll(); break;
    case "hotelafter": var hpid = t.getAttribute("data-pid") || id; closeCatPop(); hotelStop(dayOf(hpid), hpid); renderAll(); break;
    case "revisit": closeMenus(); openDayPop(t.getAttribute("data-pid") || id || sel); break;
    case "wplanned": wPlannedOpen = !wPlannedOpen; renderSheet(); break;
    case "navai": openAiChat(); break;
    case "wparked": wParkedOpen = !wParkedOpen; lsSet("rp-wpark", wParkedOpen ? "1" : "0"); renderSheet(); break;
    case "wpark": setPark(t.getAttribute("data-pid") || id || sel, true); break;
    case "wunpark": setPark(t.getAttribute("data-pid") || id || sel, false); break;
    case "dayadd": srch.src = "neu"; lsSet("rp-sr-src", "neu"); closeAddMenu(); closeMenus();
      // aus dem aufgeklappten kompakten Plan: Plan erst zu (gab den Fokus ab, lag sonst über der Suche) – dann wie beim Plus der eingeklappten Linie (Ferdinand 09.12.2026, Punkt 1)
      if(typeof kvPlanClose==="function" && !$("kvPlan").hidden){ var kpa = document.activeElement; if(kpa && $("kvPlan").contains(kpa)) kpa.blur(); kvPlanClose(); }
      openSearch(true, cur); break;
    case "srslot": var sdk = srch.day || cur; closeSearch(); slotOpenNew(sdk); break; // Platzhalter aus „Ort hinzufügen“
    case "srchopen": if(!$("srchPop").hidden){ closeSearch(); break; } closeMenus(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); closeGsPage(); openSearch(); break;
    case "navmap": if(!profOpen && !ntPage && !lsPage && !dcPage && !gsPage && !chPage && !PL.open){ tbHome("map"); break; } closeChPage(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); closeGsPage(); closeMenus(); break;
    case "navchat": if(chPage && !chOpen && !chNewOn) tbHome("chView"); else openChPage(); break;
    case "cbnsend": chBanSend(); break;
    case "chopen": chOpenConv(t.getAttribute("data-v")); break;
    // Chat-Übersicht wie WhatsApp (08i-chat-gesten.js)
    case "charc": chArcOpen(); break;
    case "charcx": chArcClose(); break;
    case "chrq": chArcGo("rq"); break;
    case "chrqok": anRqAccept(t.getAttribute("data-v")); break;
    case "chrqblk": var rqc = CH.byId[t.getAttribute("data-v")]; if(rqc){ var rqu = chOther(rqc); blkSet(rqu, chName(rqu), true, function(){ renderCh(true); }); } break;
    case "chrqrep": var rqc2 = CH.byId[t.getAttribute("data-v")]; if(rqc2){ var rqu2 = chOther(rqc2); repUser(rqu2, chName(rqu2)); } break;
    case "chswunr": var cu = t.getAttribute("data-v"); chRowClose(); chUnrSet(cu, !chUnread(CH.byId[cu] || {})); break;
    case "chswmore": chMoreOpen(t.getAttribute("data-v")); break;
    case "chswarc": var ca = t.getAttribute("data-v"); chRowClose(); chArcSet(ca, !chArc(CH.byId[ca] || {})); break;
    case "chmmute": var cm = CH.byId[t.getAttribute("data-v")]; closeCatPop(); if(cm) chMuteSet(cm, null, cfgChanged); break;
    case "chminfo": chInfoFor(t.getAttribute("data-v")); break;
    case "chmpin": var cp1 = t.getAttribute("data-v"); closeCatPop(); chFixSet(cp1, !chPinAt(CH.byId[cp1] || {})); break;
    case "chmclr": var cc = t.getAttribute("data-v"); closeCatPop(); chClrDel(cc, false); break;
    case "chselx": chSelEnd(); break;
    case "chseldel": chDelAsk(chSelIds()); break;
    case "chselfwd": chSelFwd(); break;
    case "chselshare": chSelShare(); break;
    case "chfwdpick": chFwdPick(t.getAttribute("data-cid"), t); break;
    case "chfwdgo": chFwdGo(); break;
    case "chdlall": chDelGo(true); break;
    case "chdlme": chDelGo(false); break;
    case "chmdel": var cd0 = t.getAttribute("data-v"); closeCatPop(); chClrDel(cd0, true); break;
    case "chpvgo": var cg = t.getAttribute("data-v"); chPvClose(); chOpenConv(cg); break;
    case "chpvunr": var cpu = t.getAttribute("data-v"); chPvClose(); chUnrSet(cpu, !chUnread(CH.byId[cpu] || {})); break;
    case "chpvpin": var cpp = t.getAttribute("data-v"); chPvClose(); chFixSet(cpp, !chPinAt(CH.byId[cpp] || {})); break;
    case "chpvmute": var cpm = CH.byId[t.getAttribute("data-v")]; chPvClose(); if(cpm) chMuteSet(cpm, null, cfgChanged); break;
    case "chpvarc": var cpa = t.getAttribute("data-v"); chPvClose(); chArcSet(cpa, !chArc(CH.byId[cpa] || {})); break;
    case "chpvdel": var cpd = t.getAttribute("data-v"); chPvClose(); chClrDel(cpd, true); break;
    case "chpvfav": var cpf = t.getAttribute("data-v"); chPvClose(); chFavSet(cpf, !chFav(CH.byId[cpf] || {})); break;
    case "chifav": if(CHI && CH.byId[CHI.cid]){ chFavSet(CHI.cid, !chFav(CH.byId[CHI.cid])); chiRender(); } break;
    case "chfcap": chFiltSet(t.getAttribute("data-v"), null); break;
    case "chflx": chFiltSet(null, ""); break;
    case "chflist": chFiltSet(null, t.getAttribute("data-v") || ""); break;
    case "chfmenu": jpPopover("", t, chFiltMenuHTML(), "more"); var cfm = $("jpMenu"); if(cfm){ cfm.classList.add("chf-menu"); cfm.setAttribute("aria-label", "Chats filtern"); } break;
    case "chfgroups": chFiltGroups(); break;
    case "chopenm": chOpenAt(t.getAttribute("data-v"), t.getAttribute("data-m")); break;
    case "chlsx": var chsi = document.activeElement; if(chsi && chsi.classList.contains("ch-sin")) chsi.blur(); chLsSet(""); break;
    case "chnew": chNewPick(t.getAttribute("data-uid")); break;
    case "chnewtog": ncOpen(); break;   // Neuer Chat als Bereich von unten (19.12.2026, 08o-neuer-chat.js); alte Seite „An:“ (chNewStart) nur noch intern
    case "chback": chBackToList(); break;
    case "chsend": chSend(); break;
    case "chdown": chDnGo(); break;
    case "chpick": closeJpMore(); chPickOn = !chPickOn; chPickQ = ""; var chpk = $("chPick"); if(chpk){ chpk.hidden = !chPickOn; if(chPickOn){ $("chPickIn").value = ""; $("chPickRes").innerHTML = chPickHTML(); } } break;
    case "chpickp": chPickOn = false; $("chPick").hidden = true; chPlaceFrom(t.getAttribute("data-trip"), t.getAttribute("data-pid")).then(function(pl){ chDraft = pl; renderChDraft(); var ci = $("chIn"); if(ci) ci.focus(); }); break;
    case "chdrx": chDraft = null; renderChDraft(); break;
    case "chrex": chRe = null; renderChRe(); chDrSave(); break;
    case "chvospd": vpSpdNext(); break;
    case "chvoplay": vpToggle(t.getAttribute("data-k")); break;
    case "chvoseek": vpSeek(t, e.clientX); break;
    case "vrdel": vrStop(false); break;
    case "chrejump": chReJump(t.getAttribute("data-v")); break;
    case "chpinjump": chReJump(t.getAttribute("data-v")); break;
    case "chemo": chEmoTap(t); break;   // großes Emoji: Bewegung noch einmal
    case "chrxtap": var rxm = chMsgById(t.getAttribute("data-v")), rxme = acct.user && acct.user.uid; if(rxm && (rxm.rx||{})[rxme]) chReact(rxm.id, rxm.rx[rxme]); else if(rxm){ var rxe = document.querySelector('#chMsgs .ch-msg[data-mid="'+rxm.id+'"]'); if(rxe) chActOpen(rxe); } break;
    case "chdystop": var chds = CHDY[t.getAttribute("data-k")]; chShowPl(chds && chds.st[+t.getAttribute("data-i")]); break;
    case "chdytake": var chdk0 = t.getAttribute("data-k"); jpPopover("ch", t, "<div class=\"dc-dh\">Übernehmen am …</div>"+days().map(function(D){ return "<button type=\"button\" data-act=\"chdytk\" data-k=\""+esc(chdk0)+"\" data-day=\""+D.key+"\" role=\"menuitem\"><span class=\"ai\" style=\"background:"+dayColor(D)+";color:#fff;font-weight:700\">"+D.n+"</span><span>"+esc(D.lbl)+"</span></button>"; }).join(""), "chdytake"); break;
    case "chdytk": chDayTake(t.getAttribute("data-k"), t.getAttribute("data-day")); break;
    case "daymore": openDayMore(t.getAttribute("data-day") || cur, t); break;
    case "dayshare": var dsb = t.closest("#jpMenu") ? document.querySelector(".dh [data-act=daymore]") || t : t; var dsk = t.getAttribute("data-day"); if(t.closest("#catPop")){ dsb = document.querySelector("#k2h .k2day") || t; closeCatPop(); } closeJpMore(); setTimeout(function(){ chDayMenu(dsk, dsb); }, 20); break; // nach dem Schließen des ⋯-Menüs öffnen, sonst schließt dessen Klick die Freunde-Auswahl gleich wieder
    case "chdayto": chDayTo(t.getAttribute("data-uid"), t.getAttribute("data-day")); break;
    case "chmap": chShowPl(CHPL[t.getAttribute("data-k")]); break;
    case "cherw": erwPick(t.getAttribute("data-u")); break;
    case "chsugok": chSugOk(); break;
    case "chgrpnew": chGrpNew(); break;
    case "chgrppick": var gpu = t.getAttribute("data-uid"); if(CHGN){ chGrpKeep(); if(CHGN.sel[gpu]) delete CHGN.sel[gpu]; else CHGN.sel[gpu] = 1; chGrpNewRender(); } break;
    case "chgrpmk": chGrpCreate(); break;
    case "chgrptab": if(CHGN){ chGrpKeep(); CHGN.tab = t.getAttribute("data-t")==="g" ? "g" : "f"; chGrpNewRender(); } break;
    case "chgrpfg": var cfg = fgGet(t.getAttribute("data-g")); if(cfg && CHGN){ chGrpKeep(); var cfu = cfg.m.filter(function(u){ return FR.friends.some(function(f){ return f.uid===u; }); }), cfon = cfu.every(function(u){ return CHGN.sel[u]; }); cfu.forEach(function(u){ if(cfon) delete CHGN.sel[u]; else CHGN.sel[u] = 1; }); chGrpNewRender(); } break;
    case "chgrpinfo": chGrpInfo(); break;
    case "chinfo": chiOpen(); break;
    case "chkmenu": chkMenu(t); break;   // ⋯ im Chatkopf (08q-chat-kopfmenue.js)
    case "chksearch": case "chkmute": case "chkprof": case "chkinfo": case "chkfav": case "chksel": case "chkadd": chkAct(act); break;
    case "chiback": chiClose(); break;
    case "chiup": chiGo("info"); break;
    case "chishared": chiGo("shared", t.getAttribute("data-tab")); break;
    case "chitab": chiGo("shared", t.getAttribute("data-tab")); break;
    case "chiplaces": chiGo("shared", "pl"); break;
    case "chitrips": chiGo("trips"); break;
    case "chilook": chiGo("look"); break;
    case "chlook": var clo = {}; clo[t.getAttribute("data-f")] = t.getAttribute("data-k"); chLookSet(clo); break;
    case "chlookph": chLookPhoto(); break;
    case "chlooktg": var clf = t.getAttribute("data-f"), clt = {}; clt[clf] = !chLook(CHI && CHI.cid)[clf]; chLookSet(clt); break;
    case "chlookreset": chLookSet({bg:"", me:"", pat:false, big:false}); break;
    case "chipolls": chiGo("polls"); break;
    case "chitrip": chiTrip(t.getAttribute("data-trip")); break;
    case "chitripmap": chiTripGo("map"); break;
    case "chitripplan": chiTripGo("plan"); break;
    case "chitrippage": chiTripGo("page"); break;
    case "chitriptoday": chiTripGo("today"); break;
    case "chijump": chiJump(t.getAttribute("data-k")); break;
    case "chiprof": pfoOpen(chPartner(CHI && CHI.cid)); break;
    case "pfoopen": pfoOpen(t.getAttribute("data-uid")); break;
    case "tgshow": case "tgclose": case "tgpick": case "tgpclose": case "tgtog": case "tgsave": case "tgmeoff": case "tgundo": case "tgsh": case "tgitem": case "tgiclose": case "tgview": case "tgfview": case "tgioff": case "tgprof": closeJpMore(); tgAct(act, t); break;
    case "hlnew": case "hlopen": case "hlfopen": case "hlclose": case "hlback": case "hlnext": case "hlphotos": case "hlpick": case "hltop": case "hlcat": case "hltrippick": case "hltripset": case "hlcov": case "hlvis": case "hlsave": case "hldel": hlAct(act, t); break;
    case "anopen": case "annew": case "anclose": case "andate": case "anaud": case "ansel": case "anselback": case "angrp": case "anfr": case "ansubs": case "annt": case "anst": case "ansave": case "anedit": case "anend": case "antips": case "anhid": case "antipst": case "antipchat": case "anshow": case "ansend": case "antab": case "anpick": case "anhit": case "anpost": case "anfwok": case "anfw": case "anfwpick": case "anfwgo": case "anrepost": case "antipf": case "anchat": anAct(act, t); break;
    case "stnew": case "stopen": case "stclose": case "sttab": case "stpick": case "stunpick": case "sttrippick": case "stcam": case "stphpick": case "stsort": case "stsortset": case "sttripsel": case "sttripset": case "stday": case "sttxopen": case "stvisopen": case "stfs": case "sfx": case "sfok": case "sfadd": case "sfstk": case "sfstkadd": case "sfst": case "sfal": case "sfcol": case "sfpip": case "sfundo": case "sfmode": case "sfpc": case "sfpw": case "sfrot": case "sfflip": case "sffit": case "sfreset": case "sfflt": case "stplopen": case "stplset": case "stlv": case "stfw": case "stpost": case "sthladd": case "sthlnew": case "stdel": case "staropen": case "starclose": case "starshow": case "stdur": stAct(act, t); break;
    case "pfoback": case "pfoup": case "pfotab": case "pfocat": case "pfotrip": case "pfoitem": case "pfoph": case "pfomore": case "pfofr": case "pfochat": case "pfofol": case "pfoacc": case "pforej": case "pfounf": case "pfoblk": case "pfosub": case "pfomytrip": case "pfoinv": case "pfosoon": pfoAct(act, t); break;
    case "chimute": chiMute(); break;
    case "chiclear": chiClear(false); break;
    case "chidel": chiClear(true); break;
    case "chisearch": chsStart(); break;
    case "chsx": chsEnd(); break;
    case "chsnext": chsStep(+t.getAttribute("data-d")); break;
    case "rcopen": closeMenus(); rcOpen(t.getAttribute("data-trip") || S.cur); break;
    case "chgrpren": chGrpRename(); break;
    case "chgrppic": chGpMenue(); break;
    case "chgrpadd": chGrpAddOpen(); break;
    case "chgrpaddu": chGrpAddU(t.getAttribute("data-uid")); break;
    case "chgrprm": chGrpRemove(t.getAttribute("data-uid")); break;
    case "chgrpleave": chGrpLeave(); break;
    case "chplus": if(CX.on) cxClose(); else cxOpen(); break;   // Panel von unten wie WhatsApp (08j-chat-plus.js)
    case "rcslots": closeJpMore(); rcSlotPollMenu(t.closest("#jpMenu") ? document.querySelector("#chView [data-act=chplus]") : t); break;
    case "rcslotpoll": closeJpMore(); var rcc = CH.byId[chOpen]; if(rcc && rcc.trip) rcSlotPoll(rcLocal(rcc.trip), t.getAttribute("data-v"), chOpen); break;
    case "rcslottake": rcSlotTake(t.getAttribute("data-k"), +t.getAttribute("data-i")); break;
    case "rcslotfrom": rcSlotPollFrom(SLOTUI && SLOTUI.id); break;
    case "chphpick": closeJpMore(); var cpi = $("chPhIn"); if(cpi) cpi.click(); break;
    case "chpoll": closeJpMore(); chPollNew(); break;
    case "chpolladd": chPollKeep(); if(CHPOLL && CHPOLL.o.length < 6){ CHPOLL.o.push(""); chPollRender(false); } break;
    case "chpollsend": chPollSend(); break;
    case "chpollmu": if(CHPOLL){ chPollKeep(); CHPOLL.mu = !CHPOLL.mu; t.setAttribute("aria-checked", CHPOLL.mu); t.querySelector(".sw-mini").classList.toggle("on", CHPOLL.mu); t.querySelector("small").textContent = CHPOLL.mu ? "An – jeder kann mehrere Antworten wählen" : "Aus – jeder wählt eine Antwort"; } break;
    case "chretry": chRetry(t.getAttribute("data-v")); break;
    case "chvote": chVote(t.getAttribute("data-k"), +t.getAttribute("data-i")); break;
    case "chpollend": chPollEndAsk(t.getAttribute("data-k")); break;
    case "rctakeopen": rcTakeOpen(t.getAttribute("data-k")); break;
    case "chpollwho": chPollWho(t.getAttribute("data-k")); break;
    case "chalv": chAlView(t.getAttribute("data-k"), +t.getAttribute("data-i")); break;
    case "chaltxt": chTxtHinweis(); break;   // Nur-Text-Modus (Speicherkonzept, 08k)
    case "chalort": if(chDraft && chDraft.al){ chDraft.ort = !chDraft.ort; renderChDraft(); } break;   // Ort am Foto mitsenden (08l, 18.12.2026)
    case "chfvm": chFvMenu(t.getAttribute("data-v")); break;
    case "chfvrx": closeJpMore(); var fvx = chFvCur(); if(fvx){ chReact(fvx.m.id, t.getAttribute("data-e")); chFvUpd(); } break;
    case "chfvt": chFvTAkt(t.getAttribute("data-v")); break;
    case "chfvtreise": chFvTReise(t.getAttribute("data-v")); break;
    case "chfvtort": chFvTOrt(t.getAttribute("data-v")); break;
    case "chistarx": var stc = CHI && CHI.cid, sto = {}; if(stc){ sto[t.getAttribute("data-k")] = window.firebase.firestore.FieldValue.delete(); cfgSet(stc, {star:sto}).catch(function(){ toast("Stern nicht entfernt", false); }); chiUpd(); if(CHI && CHI.v==="star"){ var stel = $("chInfo"), sts = stel ? stel.scrollTop : 0; chiRender(); if(stel) stel.scrollTop = sts; } } break;
    case "chistar": chiGo("star"); break;
    case "chalx": if(chDraft && chDraft.al){ chDraft.al.splice(+t.getAttribute("data-i"), 1); if(!chDraft.al.length) chDraft = null; renderChDraft(); } break;
    case "chplaces": chPlsOpen(); break;
    case "chplsgo": var cpk = CHPL[t.getAttribute("data-k")]; closeCatPop(); chShowPl(cpk); break;
    case "chsugx": if(CHSUG.cur) CHSUG.off[CHSUG.cur.k] = 1; chSugSet(null); break;
    case "chwish": chAddPlace(t.getAttribute("data-k"), null); break;
    case "chplan": var chk0 = t.getAttribute("data-k"); jpPopover("ch", t, "<div class=\"dc-dh\">Einplanen am …</div>"+days().map(function(D){ return "<button type=\"button\" data-act=\"chday\" data-k=\""+esc(chk0)+"\" data-day=\""+D.key+"\" role=\"menuitem\"><span class=\"ai\" style=\"background:"+dayColor(D)+";color:#fff;font-weight:700\">"+D.n+"</span><span>"+esc(D.lbl)+"</span></button>"; }).join(""), "chplan"); break;
    case "chday": chAddPlace(t.getAttribute("data-k"), t.getAttribute("data-day")); break;
    case "chshare": var chsp = t.getAttribute("data-pid"); var chbtn = (!$("jPop").hidden && document.querySelector("#jPop [data-act=jpmore]")) || document.querySelector("#card [data-act=cardmore]") || t; closeJpMore(); if(chsp) setTimeout(function(){ chShareMenu(chsp, chbtn); }, 30); break;
    case "cphpick": $("cphIn").setAttribute("data-pid", t.getAttribute("data-pid")); break;
    case "phsend": chPhSendMenu(t.getAttribute("data-ph"), t); break;
    case "chphto": chPhSendTo(t.getAttribute("data-uid"), t.getAttribute("data-ph")); break;
    case "chphopen": chPhOpen(t.getAttribute("data-k")); break;
    case "chphfull": chPhFull(t.getAttribute("data-k")); break;
    case "chplph": chPlGal(t.getAttribute("data-k")); break;
    case "chshareto": chShareTo(t.getAttribute("data-uid"), t.getAttribute("data-pid")); break;
    case "navsrch": if(gsPage) tbHome("gsView"); else openGsPage(); break;
    case "gstrip": closeGsPage(); var gtr = t.getAttribute("data-trip"); if(S.trips[gtr] && gtr!==S.cur){ grpSel = ""; S.cur = gtr; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); } break;
    case "gsplace": closeGsPage(); closeProfile(); var gpt = t.getAttribute("data-trip"), gpp = t.getAttribute("data-pid");
      if(S.trips[gpt] && gpt!==S.cur){ grpSel = ""; S.cur = gpt; save(); tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); }
      if(P(gpp)){ var gdk = dayOf(gpp); if(gdk) cur = gdk; tab = gdk ? "day" : "wish"; renderAll(); select(gpp); revealPoint(P(gpp), 16, true); } break;
    case "gsrec": closeGsPage(); openDcPage(); break;
    case "rvopen": rvTab = t.getAttribute("data-v"); if(sel==="poi" && poiSel){ poiRv = poiRv===rvTab ? "" : rvTab; renderCard(); break; } if(sel && P(sel)){ openJPop(sel, dayOf(sel) || ""); setTimeout(function(){ var r = document.querySelector("#jPop .jp-rvs .jp-h") || document.querySelector("#jPop .rvsec"); if(r) r.scrollIntoView({block:"start", behavior: reduceMotion ? "auto" : "smooth"}); }, 120); } break;
    case "rvall": rvAllOpen(t.getAttribute("data-v")); break;
    case "rvallx": rvAllClose(); break;
    case "rvflt": if(RVA){ RVA.f = +t.getAttribute("data-v") || 0; rvAllRender(); } break;
    case "rvtab": rvTab = t.getAttribute("data-v"); if(sel==="poi" && poiSel && !(jp && $("jPop") && !$("jPop").hidden)){ poiRv = rvTab; renderCard(); break; } renderJPop(); setTimeout(function(){ var r = document.querySelector("#jPop .rvsec"); if(r) r.scrollIntoView({block:"nearest"}); }, 0); break;
    case "navdisc": if(dcPage) tbHome("dcView"); else openDcPage(); break;
    case "dcsrc": dcSrc = t.getAttribute("data-v"); lsSet("rp-dcsrc", dcSrc); closeJpMore(); renderDc(); break;
    case "dcsrcpick": dcSrcMenu(t); break;
    case "dcreport": dcReport(t.getAttribute("data-k")); break;
    case "dcrepgo": dcReportGo(t.getAttribute("data-k"), +t.getAttribute("data-i")); break;
    case "dcscope": dcScope = t.getAttribute("data-v"); renderDc(); break;
    case "dclike": spotLike(DC.byKey[t.getAttribute("data-k")]); break;
    case "dctake": dcTake(t.getAttribute("data-k")); break;
    case "dcx": dcToggleX(t.getAttribute("data-k")); break;
    case "dcdemo": lsSet("rp-dcdemo", dcDemoOn() ? "0" : "1"); DCSIG = ""; renderDc(); break;
    case "dcrate": dcRatings(t.getAttribute("data-k")); break;
    case "dcmore": dcMore(t.getAttribute("data-k"), t); break;
    case "dctgt": dcTgtMenu(t); break;
    case "dccatpick": jpPopover("dcc", t, dcCatMenu(), "dccat"); break;
    case "dccat": dcCatSet(t.getAttribute("data-v")); var dcf = $("dcFeed"); if(dcf) dcf.scrollTop = 0; renderDc(); var dcm = $("jpMenu"); if(dcm && dcm.getAttribute("data-kind")==="dccat") dcm.innerHTML = dcCatMenu(); break;
    case "dcscopeset": dcSetScope(t.getAttribute("data-v")); break;
    case "dcvtap": if(document.body.classList.contains("dcfull")) dcVidTap(t); else dcFs(true); break;   // kleiner Modus: Tipp öffnet erst das Vollbild (20.12.2026)
    case "dcfsin": if(!document.body.classList.contains("dcfull")) dcFs(true); break;
    case "dcvsnd": dcVidSnd(t); break;
    case "dcfs": dcFs(!document.body.classList.contains("dcfull")); break;
    case "dcplanm": var dpk = t.getAttribute("data-k"); setTimeout(function(){ var b = dcMoreBtn(dpk); if(b) jpPopover("dc", b, "<div class=\"dc-dh\">Einplanen am …</div>"+days().map(function(D){ return "<button type=\"button\" data-act=\"dcday\" data-k=\""+esc(dpk)+"\" data-day=\""+D.key+"\" role=\"menuitem\"><span class=\"ai\" style=\"background:"+dayColor(D)+";color:#fff;font-weight:700\">"+D.n+"</span><span>"+esc(D.lbl)+"</span></button>"; }).join(""), "dcplan"); }, 0); break;
    case "dcsend": var dsk = t.getAttribute("data-k"); setTimeout(function(){ dcSendMenu(dsk); }, 0); break;
    case "dcsendto": dcvSendTo(t.getAttribute("data-uid"), t.getAttribute("data-k")); break;
    case "zopen": closeGsPage(); closeDcPage(); closeChPage(); if(sel==="poi") select(null); openZiele(t.getAttribute("data-z")); break;
    case "znew": zEdit = zEditFrom(""); zRenderEdit(true); setTimeout(function(){ var zn = $("zName"); if(zn) zn.focus(); }, 0); break;
    case "zback": if(zEdit && t.closest("#catPop")){ zEdit = null; closeCatPop(); break; } zEdit = null; zCloseUser(); break;
    case "zedit": zEdit = zEditFrom(t.getAttribute("data-z")); zRenderEdit(true); break;
    case "zsave": zSaveEdit(); break;
    case "zsetopen": zSetV = true; var zse = $("zsView"); if(zse) zse.scrollTop = 0; zRenderPop(); break;
    case "zsetback": zSetV = false; zRenderPop(); var zsb = $("zsView"); if(zsb) zsb.scrollTop = 0; break;
    case "zmap": var zmz = t.getAttribute("data-z"); zClosePop(); wmOpen(zmz, NaN, NaN); break;
    case "zall": zAll = !zAll; zRenderPop(); break;
    case "zstrip": rspOpen(t.getAttribute("data-trip")); break;
    case "zdel": zDel(t.getAttribute("data-z")); break;
    case "zarea": var zf = zEdit && zEdit.res[+t.getAttribute("data-i")]; if(zf){ if($("zName")) zEdit.n = $("zName").value; zEdit.orte.push(zOrt(zf)); if(!zEdit.n.trim()) zEdit.n = (zf.properties||{}).name || ""; zEdit.q = ""; zEdit.res = []; zEdit.err = ""; zRenderEdit(); } break;
    case "zareadel": if(zEdit){ if($("zName")) zEdit.n = $("zName").value; zEdit.orte.splice(+t.getAttribute("data-i"), 1); zRenderEdit(); } break;
    case "aktgo": aktGo(t); break;
    case "aktall": var akid = t.getAttribute("data-trip"); AKALL[akid] = !AKALL[akid]; aktRefresh(akid); break;
    case "zshow": zShow(t.getAttribute("data-z"), t.getAttribute("data-pid")); break;
    case "zpldel": zDelPlace(t.getAttribute("data-z"), t.getAttribute("data-pid")); break;
    case "zplan": zPlanTrip(t.getAttribute("data-z")); break;
    case "zchg": zChoose(); break;
    case "zlkadd": zLinkAdd(+t.getAttribute("data-i")); break;
    case "zinvpop": { var zpz = t.getAttribute("data-z"); frsPopOpen("Freunde einladen", "zinv", function(){ var m = META[zpz] || {}, inv = m.invites||[];
        return {cand:FR.friends.filter(function(f){ return f.email && (m.members||[]).indexOf(f.uid) < 0 && inv.indexOf(f.email) < 0; }), act:"zinv", attrs:" data-z=\""+esc(zpz)+"\""}; }, "Alle Freunde sind schon eingeladen."); break; }
    case "invtrippop": invRole = t.getAttribute("data-role")==="viewer" ? "viewer" : "member"; if(invRole==="member" && !canManage(S.cur)) break;
      frsPopOpen(invRole==="viewer" ? "Beobachter einladen" : "Mitreisende einladen", "invtrip", function(){ var m = META[S.cur] || {};
        return {cand:FR.friends.filter(function(f){ return f.email && (m.members||[]).indexOf(f.uid)<0 && (m.invites||[]).indexOf(f.email)<0; }), act:"invfriend", attrs:""}; }, "Alle Freunde sind schon eingeladen."); break;
    case "zinv": t.disabled = true; zInvite(t.getAttribute("data-z"), t.getAttribute("data-mail"), t.getAttribute("data-name")); break;
    case "zinvdel": zInviteDel(t.getAttribute("data-z"), t.getAttribute("data-mail")); break;
    case "zmrem": zMemRemove(t.getAttribute("data-z"), t.getAttribute("data-uid")); break;
    case "zmove": zMove(t.getAttribute("data-z")); break;
    case "poimerk": closeJpMore(); if(poiSel) merken({n:poiSel.n, c:poiSel.c, la:poiSel.la, lo:poiSel.lo, addr:poiSel.addr||""}); break;
    case "lpmerk": var lq = lpPt; if(lq){ lpClose(); merken({n:lq.n || lq.addr || "Markierter Ort", c:"sight", la:lq.la, lo:lq.lo, addr:lq.addr||""}); } break;
    case "chmerk": var cmk = t.getAttribute("data-k"), cpl = evLocQ(CHPL[cmk]); if(cpl){ var cmm = chMsgs.filter(function(x){ return x.id===cmk; })[0], cby = cmm && cmm.from, cnm = cby ? chName(cby) : "Freund";
      merken({n:cpl.n, c:cpl.c, la:+cpl.la, lo:+cpl.lo, addr:cpl.addr||"", note:"Geteilt von @"+cnm+" im Chat", rec:{by:cby||"", name:cnm}}); } break;
    case "dcfull": dcFull(t.getAttribute("data-k"), t.getAttribute("data-i")); break;
    case "dcvclose": dcvClose(); break;
    case "dcvcm": if(DCV){ DCV.cm = !DCV.cm; dcvRefresh(); } break;
    case "dcvsend": dcvSendMenu(t); break;
    case "dcvto": dcvSendTo(t.getAttribute("data-uid")); break;
    case "rclbcm": rcLbFull(true); break;
    case "rclbopen": rcLbFull(false); break;
    case "rclbsend": var rph = rcLbPh(); if(rph) chPhSendMenu(rph, t); break;
    case "rclbsave": var rph2 = rcLbPh(); if(rph2) phSaveLib(rph2); break;
    case "dcvwish": if(DCV){ dcTake(DCV.key); dcvRefresh(); } break;
    case "dcvlike": if(DCV){ spotLike(DC.byKey[DCV.key]); dcvRefresh(); } break;
    case "dcvmap": if(DCV){ var dvk = DCV.key; dcvClose(); var dvb = document.createElement("button"); dvb.type = "button"; dvb.hidden = true; dvb.setAttribute("data-act", "dcmap"); dvb.setAttribute("data-k", dvk); document.body.appendChild(dvb); dvb.click(); dvb.remove(); } break;
    case "dcvreply": var dvr = DCV && DC.byKey[DCV.key]; if(dvr && dvr.by){ dcvSendTo(dvr.by); } break;
    case "dcplan": var dk0 = t.getAttribute("data-k"); jpPopover("dc", t, "<div class=\"dc-dh\">Einplanen am …</div>"+days().map(function(D){ return "<button type=\"button\" data-act=\"dcday\" data-k=\""+esc(dk0)+"\" data-day=\""+D.key+"\" role=\"menuitem\"><span class=\"ai\" style=\"background:"+dayColor(D)+";color:#fff;font-weight:700\">"+D.n+"</span><span>"+esc(D.lbl)+"</span></button>"; }).join(""), "dcplan"); break;
    case "dcday": dcAdd(t.getAttribute("data-k"), t.getAttribute("data-day")); break;
    case "dcmap": var dcr = DC.byKey[t.getAttribute("data-k")], dcS0 = fxPageSnap(); if(dcr){ closeDcPage(); fxPageAway(dcS0); poiSel = {n:dcr.n, cls:"", sub:"", c:dcr.c || "sight", la:dcr.la, lo:dcr.lo, addr:dcr.addr || ""}; sel = null; select("poi"); renderCard(); revealPoint({la:dcr.la, lo:dcr.lo}, 16, true); } break;
    case "dcreload": dcLoad(true); if(dcSrc==="all") pubLoad(true); if(dcSrc==="abos") abpLoad(true); break;
    case "dcsrcset": dcSrc = t.getAttribute("data-v"); lsSet("rp-dcsrc", dcSrc); DCSIG = ""; refreshSettings(); if(dcPage) renderDc(); break;
    case "dcdemoset": lsSet("rp-dcdemo", dcDemoOn() ? "0" : "1"); DCSIG = ""; refreshSettings(); if(dcPage) renderDc(); break;
    case "locshareset": setGhost(!ghostOn()); refreshSettings(); break;
    case "fbkind": var fbta = $("fbTxt"); if(fbta){ FB.txt = fbta.value; fbta.blur(); } FB.kind = t.getAttribute("data-v"); refreshSettings(); break;
    case "fbsend": fbSend(); break;
    case "fbst": fbSetSt(t.getAttribute("data-id")); break;
    case "fbdel": fbDel(t.getAttribute("data-id")); break;
    case "repgo": repGo(+t.getAttribute("data-i")); break;
    case "repst": repSetSt(t.getAttribute("data-id")); break;
    case "repdel": repDel(t.getAttribute("data-id")); break;
    case "repprof": closeSettings(); pfoOpen(t.getAttribute("data-id")); break;
    case "defvis": lsSet("rp-defvis", t.getAttribute("data-v")==="priv" ? "priv" : "trip"); NEWIDS = {}; refreshSettings(); break;
    case "pvset": pvSet(t.getAttribute("data-k"), t.getAttribute("data-v")); break;
    case "hideset": hideSet(!hideOn()); break;
    case "rdset": rdSet(!rdOn()); break;
    case "onset": onSet(!onOn()); break;
    case "blkoff": blkSet(t.getAttribute("data-id"), "", false, function(){ refreshSettings(); }); break;
    case "avmenu": avMenu(); break;
    case "editprof": closeMenus(); accView = "s-konto"; openSettings(); break;   // Zurück führt aufs Profil, woher man kam (nicht zur Konto-Hauptseite)
    case "dlall": dlAllData(); break;
    case "mapset": var msn = mapSetTgl(t.getAttribute("data-k")); t.setAttribute("aria-checked", String(!!msn)); var mssw = t.querySelector(".sw-mini"); if(mssw) mssw.classList.toggle("on", !!msn); break;
    case "pushset": if(PUSH.on) pushAus(); else pushEin(); break;
    case "pushpv": pushSetPv(t.getAttribute("data-v")); break;
    case "ntgrp": var ntk = t.getAttribute("data-k"), ntn = !ntOn(ntk); ntSetOn(ntk, ntn); t.setAttribute("aria-checked", String(ntn)); var ntsw = t.querySelector(".sw-mini"); if(ntsw) ntsw.classList.toggle("on", ntn); ntkSync(); break;
    case "ntpush": if(t.classList.contains("ag-dis")) break; var npk = t.getAttribute("data-k"), npn = !ntPushOn(npk); ntPushSet(npk, npn); pushPrefSave(); t.setAttribute("aria-checked", String(npn)); ntkSync(); break;   // Push je Art (Entwurf C2: Schalter im Bereich #ntkPop)
    case "ntkopen": ntkOpen(t.getAttribute("data-k")); break;
    case "ntkx": ntkClose(); break;
    case "ntunmute": chMuteSet(CH.byId[t.getAttribute("data-id")], false, function(){ if(accView==="s-mitt" && !$("acctPop").hidden) openSettings(); }); break;
    case "recshare": recShare = !recShare; lsSet("rp-recshare", recShare ? "1" : "0"); if(recShare) recSyncSoon(); else recWipe(); openSettings(); break;
    case "navlist": if(lsPage) tbHome("lsView"); else openLsPage(); break;
    case "lstrippick": if(k2() && $("tripMenu")){ var lsto = $("tripMenu").hidden; closeJpMore(); closeMenus(); if(lsto){ tmPick = false; tmQ = ""; $("tripMenu").innerHTML = tmHTML(); tmPh(); $("tripMenu").hidden = false; t.setAttribute("aria-expanded", "true"); placeFloating(); } } else lsTripMenu(t); break; // wie auf der Karte: dasselbe Reise-Menü als Bereich von unten (Ferdinand 07.12.)
    case "lsttab": lsTmTab = t.getAttribute("data-k"); lsTmQ = ""; lsTmRefresh(); break;
    case "scopepop": scopePop(t.getAttribute("data-k"), t.getAttribute("data-ctx")); break;
    case "scopeset": scopeSet(t.getAttribute("data-ctx"), t.getAttribute("data-v")); if(lsPage) renderLs(); break;
    case "zsgo": var zsg = zsOn(), zgi = zsg && zsItems(zsg)[+t.getAttribute("data-i")]; if(zgi) zsShow(zsg, zgi); break;
    case "zsclose": zsSet(""); renderAll(); fitDay(); destSync(); break;
    case "brw": closeCatPop(); closeJpMore(); zsSet(BRW); closeMenus(); renderAll(); destSync(); if(!desktop.matches) setSheet("peek"); break; // Karte bleibt, wo sie ist; Blatt klein, damit die Karte frei ist
    case "zsplan": var zpl = t.getAttribute("data-ctx")==="ls"; closeLsPage(); zPlanTrip(t.getAttribute("data-z")); if(tdraft) tdraft.back = zpl ? "ls" : ""; break;
    case "lstrip": closeJpMore(); var lst = t.getAttribute("data-trip"); if(zsOn() && S.trips[lst]){ scopeSet("ls", lst); renderLs(); break; } if(S.trips[lst] && lst!==S.cur){ grpSel = ""; S.cur = lst; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); } renderLs(); break;
    case "lstab": closeJpMore(); lsTab = t.getAttribute("data-v"); renderLs(); pageTop("lsView"); break;
    case "pfstatpick": jpPopover("pfs", t, pfStatMenu(), "pfstat"); break;
    case "pfstat": var psv = t.getAttribute("data-v"); if(!psv) pfStat = {}; else if(pfStat[psv]) delete pfStat[psv]; else pfStat[psv] = true;
      renderProfile(); var psm = $("jpMenu"), psb = document.querySelector("#profView [data-act=pfstatpick]"); if(psm && psb){ psm.innerHTML = pfStatMenu(); } else closeJpMore(); break;
    case "lsvis": lsVis = t.getAttribute("data-v"); renderLs(); lsFiltRefresh(); break;
    case "lsfilt": lsFilter = t.getAttribute("data-v"); renderLs(); lsFiltRefresh(); break;
    case "lsfiltpick": jpPopover("lsf", t, lsFiltMenu(), "lsf"); break;
    case "lsartpick": jpPopover("lsa", t, "<div class=\"vp-h\">Anzeigen</div>"+["places", "hl", "photos"].map(function(k){ var a = LSCNT.art && LSCNT.art[k] || ["", 0, ""], on = lsTab===k;
        return "<button type=\"button\" role=\"menuitemradio\" data-act=\"lstab\" data-v=\""+k+"\" aria-checked=\""+on+"\"><span class=\"ai\">"+a[2]+"</span><span class=\"cm-t\"><b>"+a[0]+"</b></span><small class=\"ls-n\">"+a[1]+"</small>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""), "lsa"); break;
    case "lsgo": lsGoMap(t.getAttribute("data-pid")); break;
    case "lsopen": var lop = t.getAttribute("data-pid"); if(P(lop)) openJPop(lop, dayOf(lop) || ""); break;
    case "lsfold": lsFold(t); break;
    case "lsday": closeLsPage(); var lsd = t.getAttribute("data-day"); if(dayByKey(lsd)){ cur = lsd; tab = "day"; renderAll(); fitDay(); } break;
    case "lsph": var lpid = t.getAttribute("data-pid"); if(P(lpid)){ openJPop(lpid, dayOf(lpid) || "", t.getAttribute("data-ph")); if(jp) jp.ret = "list"; } break;
    case "navprof": if(profOpen) tbHome("profView"); else openProfile(); break;
    case "navpick":
      var npT = null, npX = "";
      if(t.hasAttribute("data-sub")){ var nst = TRANSIT.stations[+t.getAttribute("data-sub")]; if(nst){ npT = subLL(nst); npT.n = nst[0]; npX = "nosub"; } }
      else if(t.hasAttribute("data-cb")){ var ncb = CB.byId[t.getAttribute("data-cb")]; if(ncb) npT = {la:ncb.la, lo:ncb.lo, n:cbSysOf(ncb).n+" · "+ncb.n}; }
      else if(t.hasAttribute("data-rt")){ if(RTST) npT = {la:RTST.la, lo:RTST.lo, n:RTST.n}; }
      else if(t.hasAttribute("data-poi")){ if(poiSel) npT = {la:poiSel.la, lo:poiSel.lo, n:poiSel.n}; }
      else if(t.hasAttribute("data-hotel")){ var nh = hotelById(t.getAttribute("data-hotel")); if(nh) npT = {la:nh.la, lo:nh.lo, n:nh.n}; }
      if(npT) navPick(npT, t, npX); break;
    case "navpvm": if(NAVPV){ NAVPV.mode = t.getAttribute("data-mode"); navPvUpd(); scheduleOverlay(); navPvFit(); } break;
    case "navlos": var nlv = NAVPV; NAVPV = null; closeJpMore(); if(nlv){ navSndUnlock(navSndLv(nlv.mode)); navStart(nlv.tgt.id && P(nlv.tgt.id) ? P(nlv.tgt.id) : nlv.tgt, nlv.mode, nlv.pref || undefined, (nlv.mode==="walk" || nlv.mode==="car") && nlv.rt[nlv.mode] ? nlv.rt[nlv.mode] : null); } break;
    case "navpva": navPvAlt(+t.getAttribute("data-i")); break;
    case "navpvo": navPvOpt(t.getAttribute("data-k")); break;
    case "rtgo": var rgp = t.getAttribute("data-pid"); navPreview(rgp && P(rgp) ? P(rgp) : {la:+t.getAttribute("data-la"), lo:+t.getAttribute("data-lo"), n:t.getAttribute("data-n")}, t.getAttribute("data-m")); break;
    case "navsub": var nsb = TRANSIT.stations[+t.getAttribute("data-sub")]; if(nsb){ var nq = subLL(nsb); nq.n = nsb[0]; navPreview(nq, "walk"); } break;
    case "navstart": if(goSt && P(goSt.id)) navPreview(P(goSt.id), t.getAttribute("data-mode")); break;
    case "navend": navEndAsk(); break;
    case "navendok": navEnd(); break;
    case "navsnd": navSndNext(); break;
    case "navvia": navViaToggle(t.getAttribute("data-id")); break;
    case "navsteps": navStOpen(); break;
    case "navshare": navShOpen(); break;
    case "navshto": navShTo(t.getAttribute("data-cid")); break;
    case "navshgo": navShGo(); break;
    case "navhide": if(NAV){ NAV.hidden = true; navRender(); scheduleOverlay(); } break;
    case "navshow": if(NAV){ NAV.hidden = false; NAV.follow = true; navRender(); scheduleOverlay(); navFollow(false); } break;
    case "navrot": navRotToggle(); break;
    case "nav3d": nav3dToggle(); break;
    case "navfollow": if(NAV){ NAV.follow = true; navRender(); navFollow(true); } break;
    case "navdone": if(NAV && NAV.tgt.id && P(NAV.tgt.id) && !T().done[NAV.tgt.id]){ var ndid = NAV.tgt.id; navNextStop(NAV); T().done[ndid] = true; doneMove(ndid); save(); renderSheet(); scheduleOverlay(); } if(NAV){ navNextStop(NAV); navRender(); } break;   // bleibt am Ziel stehen: „Weiter zu …“ oder × (10.12.2026)
    case "navnext": if(NAV){ var nnx = navNextStop(NAV), nfr = P(NAV.tgt.id) || NAV.tgt; if(nnx) navStart(nnx, legMode(nfr, nnx)); } break;
    case "cbrefresh": cbLoad(true); break;
    case "wmshare": wmShare(t.getAttribute("data-trip")); break;
    case "wmmates": closeJpMore(); shOpen(t.getAttribute("data-trip")); break;
    case "wmjour": wmJour(t.getAttribute("data-trip")); break;
    case "wmopen": wmOpen(t.getAttribute("data-trip"), +t.getAttribute("data-la"), +t.getAttribute("data-lo"), +t.getAttribute("data-z")); break;
    case "rspclose": rspClose(); break;
    case "rspmap": case "rspday": case "rspgo": case "rspls": case "rspchat": case "rspoff": rspAct(act, t); break;
    case "kstopen": case "kstx": case "kstadd": case "kstedit": case "kstedx": case "kstmode": case "kstpon": case "kstrest": case "kstsave": case "kstedel": case "kstbelx":
    case "kstbg": case "kstbgx": case "kstbgsel": case "kstpaid": case "kstzdel": case "kstsetopen": case "kstsetx": case "kstclose": case "kstreopen": kstAct(act, t); break;   // Abrechnung (09p-abrechnung.js)
    case "pffin": closeJpMore(); var pfid = t.getAttribute("data-trip"), pft = S.trips[pfid]; if(!pft || !canManage(pfid)) break;
      var pfNm = pft.name || "Reise", pfWas = tripStatus(pft)==="done";
      // Wechsel aktiv ↔ abgeschlossen nur nach Rückfrage (Ferdinand 20.12.2026)
      askConfirm(pfWas ? "Reise wieder öffnen?" : "Reise abschließen?",
        pfWas ? "„"+pfNm+"“ wird wieder aktiv und lässt sich weiter planen und bearbeiten." : "„"+pfNm+"“ kommt zu den vergangenen Reisen und öffnet sich in der Ansicht. Du kannst sie jederzeit wieder öffnen.",
        pfWas ? "Wieder öffnen" : "Abschließen", function(){
          if(!S.trips[pfid] || (tripStatus(pft)==="done")!==pfWas) return;
          delete pft.fin; delete pft.reo;
          if(!pfWas) pft.fin = 1; else if(tripStatus(pft)==="done") pft.reo = 1; // Enddatum vorbei: Wieder öffnen merkt sich das als reo
          if(finEd===pft.id){ finEd = ""; finM = ""; } // Ansicht/Bearbeiten folgt wieder dem neuen Status
          save(); renderAll();
          toast(pft.fin ? "„"+pfNm+"“ ist abgeschlossen und steht unter „Vergangene Reisen“" : "„"+pfNm+"“ ist wieder offen", false); });
      break;
    case "cvph": if(CVP){ CVP.sel = {ph:t.getAttribute("data-ph")}; renderCoverPick(); } break;
    case "cvmo": if(CVP){ CVP.sel = {mo:t.getAttribute("data-v")}; renderCoverPick(); } break;
    case "cvauto": if(CVP){ CVP.sel = null; renderCoverPick(); } break;
    case "cvletters": if(CVP){ CVP.v = "letters"; CVP.sel = {txt:1, col:CVP.col}; renderCoverPick(); } break;
    case "cvcol": if(CVP){ CVP.col = t.getAttribute("data-v"); CVP.sel = {txt:1, col:CVP.col}; renderCoverPick(); } break;
    case "cvall": if(CVP){ CVP.v = "photos"; renderCoverPick(); } break;
    case "cvback": if(CVP){ CVP.v = "main"; renderCoverPick(); } break;
    case "cvok": cvSave(); break;
    case "pfcvopen": closeJpMore(); openCoverPick(t.getAttribute("data-trip")); break;
    case "pfdel": closeJpMore(); var pdr = null; if(PL.open && /^set/.test(PL.v)){ pdr = PL.ret; closePl(); } var pdid = t.getAttribute("data-trip"), pdt = S.trips[pdid]; if(!pdt || !canDelTrip(pdid)) break;
      undoSnap = snapshot(); pdt.arch = Date.now(); if(pdid===S.cur){ ensureLive(); sel = null; tdraft = null; tab = "day"; pickDefaultDay(); }
      save(); dirty(); toast("Reise „"+pdt.name+"“ gelöscht – unten im Profil unter „Gelöschte Reisen“", true); renderAll(); if(profOpen) renderProfile(); if(pdid===S.cur || !S.trips[S.cur].arch) fitDay(); if(pdr) pgBack(pdr); break;
    case "pfshare": closeJpMore(); var pst = t.getAttribute("data-trip"); if(pst && pst!==S.cur) tripSwitch(pst); plOpen("set"); break;
    case "tavikn": case "tavihint": case "tavihx": case "tvx": case "tvchk": case "tvgo": case "tvchat": tvAct(act, t); break;
    case "pfrecap": closeJpMore(); var prt = t.getAttribute("data-trip"); if(S.trips[prt]){ wmOpen(prt, NaN, NaN); openTripRecap(); } break;
    case "shopen": shOpen(S.cur); break;
    case "shclose": shClose(); break;
    case "cvclose": cvClose(); break;
    case "ppopen": ppOpen(); break;   // Reisepass mit Weltkugel (09q)
    case "pftab": profTab = t.getAttribute("data-v"); renderProfile(); break;
    case "pfview": lsSet("rp-pfview", segFlip(t, pfView(), "tl", "grid")); renderProfile(); break;
    case "wmfull": wmFull(!WMFULL); break;
    case "rnopen": case "rnfreiopen": case "rnclose": case "rnback": case "rnodel": case "rnpick": case "rnyear": case "rntime": case "rntyear": case "rntab": case "rnseas": case "rnmon": case "rntok": case "rntdel": case "rnsave": case "rnlist": case "rnpaste": case "rntavi": case "rnprev": case "rnrow": case "rnryear": case "rnmulti": case "rnfrei": case "rnfill": case "rnagain": case "rnphopen": case "rnphtg": case "rnphok": case "rnphback": case "rnpedit": case "rnrate": case "rnratev": case "rnrateok": case "rnrateskip": case "rnplopen": case "rnpladd": case "rnpltx": case "rnplfile": case "rnpltog": case "rnplsave": case "rnplback": case "rntavigap": rnAct(act, t); break;
    case "wmselx": wmSel(""); break;
    case "pfwselx": pfwSel(""); break;
    case "pfwgo": var pwg = PFWG[+t.getAttribute("data-i")]; if(pwg && PFO){ pfwSel(""); pfoGo(pwg.n); } break;
    case "wmgo": var wgt = t.getAttribute("data-trip"); if(rspOk(wgt)){ wmSel(""); if(WMFULL) wmFull(false); rspOpen(wgt); } break;
    case "wmadd": var wa = t.closest(".wm-box"); if(wa) wa.classList.toggle("addon"); t.setAttribute("aria-expanded", wa && wa.classList.contains("addon") ? "true" : "false"); break;
    case "pfopen": var pfo2 = t.getAttribute("data-trip"); if(rspOk(pfo2)){ rspOpen(pfo2); break; } closeProfile(); var pft = t.getAttribute("data-trip"); if(S.trips[pft]){ closeSettings(); grpSel = ""; S.cur = pft; save(); closeMenus(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); } break;
    case "demo": openDemo(); break;
    case "pfnew": var tnb = document.createElement("button"); tnb.setAttribute("data-act", "tripnew"); tnb.hidden = true; document.body.appendChild(tnb); tnb.click(); tnb.remove(); if(tdraft) tdraft.back = "prof"; break;
    case "srchclose": closeSearch(); break;
    case "srcat": srCatToggle(t.getAttribute("data-v") || ""); srch.res = srchLocal(srch.q); srch.web = []; srch.webP = []; srch.webA = []; renderSearch(false); srchWeb(srch.q); var sb = t; setTimeout(function(){ try { sb.scrollIntoView({inline:"center", block:"nearest", behavior: reduceMotion ? "auto" : "smooth"}); } catch(e){} }, 0); break;
    case "srchgo": srchGo(+t.getAttribute("data-i")); break;
    case "wadrpick": wAdrPick(+t.getAttribute("data-i")); break;
    case "srhist": srHistGo(+t.getAttribute("data-i")); break;
    case "srsrc": srch.src = t.getAttribute("data-v") || ""; lsSet("rp-sr-src", srch.src); srSet(); break;
    case "dayall": closeCatPop(); allD = S.cur; sel = null; legSel = -1; if(tab==="trip") tab = "day"; renderAll(); fitAll(); break;
    case "daypick": closeCatPop(); allD = ""; cur = t.getAttribute("data-day"); sel = null; legSel = -1; if(tab==="trip") tab = "day"; renderAll(); fitDay(); break;
    case "day": allD = ""; cur = t.getAttribute("data-day"); sel = null; legSel = -1; if(tab==="trip") tab = "day"; renderAll(); fitDay(); break;
    case "gotoday": closeCatPop(); closeJpMore(); if(jp) closeJPop(); cur = t.getAttribute("data-day"); tab = "day"; renderAll(); fitDay(); break;
    case "trip": closeSettings(); zsSet(""); grpSel = ""; S.cur = t.getAttribute("data-trip"); save(); closeMenus(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); break;
    case "tmcur": closeMenus(); closeJpMore(); break;
    case "roedit": case "roview": // Stift im Ansichtsmodus: Bearbeiten an derselben Stelle starten (Karte, Details, Tag bleiben offen); Auge danach: zurück zur Ansicht
      var rov = act==="roview"; setTripMode(rov ? "view" : "edit"); if(!rov) penEd = S.cur; closeJpMore(); renderAll(); if(jp && (jp.view || !$("jPop").hidden)) renderJPop(); if(sel) renderCard(); if(lsPage) renderLs(); toast(rov ? "Ansicht an" : "Bearbeiten an"); break;
    case "tmabb": tmQ = ""; var tqa = $("tripMenu").querySelector(".tm-q"); if(tqa) tqa.blur(); tmRefresh(); break;
    case "tmall": case "tmback": tmPage(act==="tmall" ? "all" : ""); break;
    case "tmwelt": closeCatPop(); closeJpMore(); zsSet(BRW); closeMenus(); renderAll(); destSync(); if(!desktop.matches) setSheet("peek"); if(typeof stsGlobe==="function") stsGlobe(null, 1500); break; // Welt (früher Stöbern): Reise loslassen, über den Globus
    case "tmfr": var fu = t.getAttribute("data-uid"), ftr = t.getAttribute("data-trip"); closeMenus();
      // Freund antippen = auf der Karte zu ihm (Standort), sonst zu seiner laufenden Reise – nie das Profil (Ferdinand 10.12.2026)
      var fv = typeof frlVisible==="function" ? frlVisible(true).filter(function(v){ return v.uid===fu; })[0] : null;
      if(fv && map){ if(!desktop.matches && sheetState!=="min") setSheet("min"); map.flyTo({center:[fv.lo, fv.la], zoom:Math.max(map.getZoom(), fv.g==="c" ? 10 : 14), duration:900, essential:true}); break; }
      if(ftr && S.trips[ftr]){ zsSet(""); grpSel = ""; S.cur = ftr; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); }
      break;
    case "tripmode": case "finedit": // Moduswechsel: Menüs und Reise-Fenster schließen, damit nichts die Kopfzeile verdeckt
      var tmv = act==="finedit" ? "edit" : segFlip(t, tripMode(), "view", "edit"); if(tmv!==tripMode()) setTripMode(tmv);
      closeMenus(); closeJpMore(); if(tab==="trip"){ tdraft = null; tab = sheetTab; } renderAll(); break;
    case "zieladd": closeMenus(); tdraft = tripToDraft(T(), "edit"); if(!tdraft.orte.length) tdraft.orte.push({n:"", loc:"", from:"", to:""}); tdraft.ok = "orte.0"; tab = "trip"; renderSheet(); setTimeout(function(){ var g = document.querySelector("[data-geo='orte.0']"); if(g) g.focus(); }, 60); break;
    case "tripedit": closeMenus(); tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); break;
    case "tripnew": closeMenus(); closeSettings(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); var fn = document.querySelector("[data-geo='orte.0']") || document.querySelector("[data-f=name]"); if(fn) fn.focus(); break;
    case "topt": if(tdraft){ tdraft.opt = !tdraft.opt; tdraft.err = ""; if(tdraft.opt && /^hotels/.test(tdraft.ok||"")) tdraft.ok = ""; renderSheet(); } break;
    case "tcancel": if(noTrip() || (tdraft && (tdraft.mode==="new" || tdraft.back))){ closeTrip(); break; } tdraft = null; if(!desktop.matches) setSheet("mid"); renderSheet(); break;
    case "tadd": if(t.getAttribute("data-path")==="flights"){ flAdd(); break; } if(t.getAttribute("data-path")==="orte"){ ortAdd(); if(tdraft && tdraft.mode==="new" && tdraft.ok){ var gq = document.querySelector("#tripPop [data-geo=\""+tdraft.ok+"\"]"); if(gq) try{ gq.focus({preventScroll:true}); }catch(e){ gq.focus(); } } break; } var arr = tdraft[t.getAttribute("data-path")]; arr.push({n:"", loc:"", from:tdraft.start||"", to:tdraft.end||""}); tdraft.ok = t.getAttribute("data-path")+"."+(arr.length-1); renderSheet(); var gi = document.querySelector("#tripPop [data-geo=\""+tdraft.ok+"\"]"); if(gi) gi.focus(); break;
    case "tdel": tdraft[t.getAttribute("data-path")].splice(parseInt(t.getAttribute("data-i"),10),1); tdraft.ok = ""; if(t.getAttribute("data-path")==="orte" && nwSplit(tdraft)){} else if(t.getAttribute("data-path")==="orte"){ if(tdraft.orte.length < 2) tdraft.orte.forEach(function(o){ if(o.nn!=null){ delete o.nn; o.from = ""; o.to = ""; } }); else ortChain(tdraft); } renderSheet(); break;
    case "nwday": nwDay(t.getAttribute("data-k")); break;
    case "nwmon": var cm = tdraft && tdraft.cm; if(cm){ cm.m += +t.getAttribute("data-d"); if(cm.m < 0){ cm.m = 11; cm.y--; } if(cm.m > 11){ cm.m = 0; cm.y++; } renderSheet(); } break;
    case "tunk": tdraft.opt = t.getAttribute("data-v")==="1"; tdraft.err = ""; renderSheet(); break;
    case "plopen": closeMenus(); if(finRO()){ setTripMode("edit"); penEd = S.cur; renderAll(); } plOpen("plan"); break; // Menü gleich in Ansicht und Planung: Planer startet das Bearbeiten
    case "plsetopen": closeMenus(); plOpen("set"); break;
    case "tmrsp": closeMenus(); rspOpen(S.cur); break;   // „Übersicht“ im Reise-Menü = Reiseseite (wie Tipp auf die Reise-Kachel)
    case "plset": PL.v = "set"; PL.from = "plan"; plRender(); $("plView").scrollTop = 0; break;
    case "plstays": PL.v = "stay"; PL.from = "plan"; plRender(); $("plView").scrollTop = 0; scheduleOverlay(); break;
    case "plclose": if(PL.dir && PL.v===PL.dir) PL.v = "set";   // direkt aus der Reiseseite geöffnet: Zurück schließt
      else if(/^set[mvl]$/.test(PL.v)){ PL.v = "set"; PL.q = ""; plRender(); $("plView").scrollTop = 0; break; }
      if(PL.v!=="plan" && PL.from==="plan"){ if(PL.v==="stay") setTimeout(scheduleOverlay, 0); PL.v = "plan"; plRender(); $("plView").scrollTop = 0; } else { var plr = PL.ret; closePl(); if(!plr || plr.pg!=="map") fitDay(); if(plr) pgBack(plr); } break; // von der Karte: Ausschnitt bleibt, kein Raus-/Reinzoomen (09.12.2026)
    case "plrng": if(isRO()) break; tdraft = tripToDraft(T(), "edit"); tdraft.pl = 1; ortInit(tdraft); rngOpen("start"); break;
    case "plnn": var pi = +t.getAttribute("data-i"), pdl = +t.getAttribute("data-d"); plEdit(function(d){ var u0 = ortUsed(d); ortStep(pi, pdl); return ortUsed(d)!==u0 || pdl < 0 ? true : false; }); break;
    case "plleg": var li = t.getAttribute("data-i"); if(/^\d+$/.test(li)) li = +li; PL.leg = PL.leg===li ? -1 : li; plRender(); break;
    case "plmode": var mk = t.getAttribute("data-i"), mv = t.getAttribute("data-v"), mo = /^\d+$/.test(mk) ? T().orte[+mk] : null;   // Hinreise/Abreise: an der Reise (hinv/abv), sonst am Ziel (v)
      if(!isRO()){ if(mk==="hin" || mk==="ab"){ T()[mk==="hin" ? "hinv" : "abv"] = mv; save(); dirty(); } else if(mo){ mo.v = mv; save(); dirty(); } }
      if(mv==="plane" && !isRO()){ plRender(); break; }   // Flug: Wahl bleibt offen, darunter „Flugdaten eintragen“
      PL.leg = -1; plRender(); break;
    case "pladd": if(isRO()) break; plAddPop(t, +t.getAttribute("data-i")); break;
    case "pladdx": PL.add = null; plRender(); break;
    case "plzt": PL.zo[t.getAttribute("data-k")] = t.getAttribute("aria-expanded")!=="true"; plRender(); break;
    case "plfl": if(isRO()) break; tdraft = tripToDraft(T(), "edit"); tdraft.back = "pl"; tab = "trip"; renderSheet(); flAdd(); break;
    case "plstay": stayZOpen(+t.getAttribute("data-zi"), t.getAttribute("data-f")||"", t.getAttribute("data-t")||""); break;
    case "stayzn": stayZNight(t.getAttribute("data-k")); break;
    case "stayzpick": stayZAssign(t.getAttribute("data-h") ? {hid:t.getAttribute("data-h")} : {pid:t.getAttribute("data-pid")}); break;
    case "stayzway": stayZAssign("way"); break;
    case "stayznone": stayZAssign(null); break;
    case "stayzedit": stayZEdit(t.getAttribute("data-h")); break;
    case "stayzadd": stayZAdd(); break;
    case "plgm": var gk = t.getAttribute("data-k"); if(PL.gm[gk]) delete PL.gm[gk]; else PL.gm[gk] = true; plRender(); break;
    case "pltog": var dk = t.getAttribute("data-day"); if(PL.days[dk]) delete PL.days[dk]; else PL.days[dk] = true; plRender(); break;
    case "plday": closePl(); closeCatPop(); cur = t.getAttribute("data-day"); tab = "day"; if(!desktop.matches) setSheet("mid"); renderAll(); fitDay(); break;
    case "tback": tdraft.step = 1; tdraft.err = ""; renderSheet(); break;
    case "nwzt": tdraft.zt = !tdraft.zt; renderSheet(); break;
    case "nwinvdel": var nm0 = t.getAttribute("data-mail"); tdraft.inv = (tdraft.inv||[]).filter(function(x){ return x.mail!==nm0; }); renderSheet(); break;
    case "nwinvpop": frsPopOpen("Mitreisende einladen", "nwinv", function(){ var ms = (tdraft && tdraft.inv || []).map(function(x){ return x.mail; });
        return {cand:FR.friends.filter(function(f){ return f.email && ms.indexOf(f.email) < 0; }), act:"nwinvadd", attrs:""}; }, "Alle Freunde sind schon dabei."); break;
    case "nwinvadd": if(tdraft){ (tdraft.inv = tdraft.inv || []).push({mail:t.getAttribute("data-mail"), name:t.getAttribute("data-name")||""}); renderSheet(); frsPopRender(); } break;
    case "nnstep": ortStep(parseInt(t.getAttribute("data-i"), 10), parseInt(t.getAttribute("data-d"), 10)); break;
    case "tfopen": var tk2 = t.getAttribute("data-k"); tdraft.ok = tdraft.ok===tk2 ? "" : tk2; renderSheet(); break;
    case "close": if(!evLocBack() && !shRetBack()) select(null); break;
    // Handy: Planung ganz einklappen, auf den Punkt zoomen und dessen Pop-up zeigen – Punkt mit Abstand oberhalb des Pop-ups
    case "stopopen": shRetSave(id); select(id); if(desktop.matches){ openJPop(id, cur); revealPoint(P(id), 15, true); } else if(hasLoc(P(id))){ setSheet("min"); setTimeout(function(){ revealPoint(P(id), 16, true); }, 60); } else openJPop(id, cur); break;
    case "wopen": shRetSave(id); select(id); if(desktop.matches){ openJPop(id); revealPoint(P(id), 15, true); } else if(hasLoc(P(id))){ setSheet("min"); setTimeout(function(){ revealPoint(P(id), 16, true); }, 60); } else openJPop(id); break;
    case "poiph": if(poiSel && poiSel.rk) dcFull(poiSel.rk, 0); break;   // Fotos eines Orts aus dem Profil (Ortskarte über dem Profil)
    case "jpedit": var jep = t.getAttribute("data-pid") || sel; if(jep===sel && t.closest("#card") && ogStart(0)){ ogTo(1, 0); break; } openJPop(jep); break;   // Ortskarte wächst in Groß (Ferdinand 10.12.)
    case "focus": shRetSave(id); select(id); if(!desktop.matches) setSheet("min"); // Planung ganz einklappen, Punkt oberhalb des Pop-ups zeigen
      setTimeout(function(){ revealPoint(P(id), 16, true); }, desktop.matches ? 0 : 60); break;
    case "plan": plan(id, cur); sel = id; renderAll(); break;
    case "planpick": if(t.closest("#jpMenu")) closeJpMore(); planPick(t); break;
    case "plankday": if(PLANCTX){ PLANCTX.k = t.getAttribute("data-day"); planAsk(); } break;
    case "sugopen": SUG.cat = ""; openSug(parseInt(t.getAttribute("data-leg"), 10)); break;
    case "sugtab": SUG.tab = t.getAttribute("data-v"); renderSug(); if(SUG.tab==="pub") sugLoadPub(SUG.li); if(SUG.tab==="fr" && acct.user && FR.friends.length && !DC.busy && Date.now() - DC.at > 120000){ dcLoad(); setTimeout(function(){ if(!$("catPop").hidden && SUG.tab==="fr") renderSug(); }, 1500); } break;
    case "sugcat": SUG.cat = t.getAttribute("data-v") || ""; renderSug(); break;
    case "sugretry": SUG.pub[SUG.pubKey] = null; SUG.pubKey = ""; sugLoadPub(SUG.li); break;
    case "sugadd": sugAdd(parseInt(t.getAttribute("data-i"), 10)); break;
    case "sugmap": sugMap(parseInt(t.getAttribute("data-i"), 10)); break;
    case "planend": planPopClose(); planDo(null); break;
    case "planins": planPopClose(); if(PLANCTX && PLANCTX.lp && lpPt) lpClose(); setTimeout(function(){ openPlanIns(null); }, 30); break;
    case "planslot": planPopClose(); planSlotDo(t.getAttribute("data-sid")); break;
    case "plancancel": planPopClose(); PLANCTX = null; break;
    case "planinspick": planInsPick(parseInt(t.getAttribute("data-i"), 10)); break;
    case "unplan": closeCatPop(); closeJpMore(); unplan(id); renderAll(); if(jp && !$("jPop").hidden) renderJPop(); break;
    case "go": openGo(id || sel); break;
    case "poicat": var pc = t.getAttribute("data-cat"); if(poiOff[pc]) delete poiOff[pc]; else poiOff[pc] = 1; lsSet("nyc-poi-off", JSON.stringify(poiOff)); applyPoi(); break;
    case "poiadd": closeJpMore(); poiAdd(t.getAttribute("data-to"), null, null, t.getAttribute("data-list") || ""); break;
    case "poimore": openPoiMore(t); break;
    case "poistay": if(poiSel) stayOpen({poi:poiSel}); break;
    case "poiplan": closeJpMore(); var ppb = document.createElement("button"); ppb.setAttribute("data-poi", "1"); planPick(ppb); break;
    case "poigm": closeJpMore(); if(poiSel) window.open(gmInfoUrl(poiSel), "_blank", "noopener"); break;
    case "acctclose": accBack(); break;
    case "unit": lsSet("rp-unit", t.getAttribute("data-v")==="mi" ? "mi" : ""); refreshSettings(); renderAll && renderAll(); break;
    case "offdelx": var ot = t.getAttribute("data-v"); accOffDel(offCacheName(ot), ot, "Offline-Karte"); break;
    case "offdelc": accOffDel(t.getAttribute("data-v"), "", t.getAttribute("data-v")==="reiseplan-tiles" ? "Kartenbereiche" : "Stadtpakete"); break;
    case "theme": lsSet("rp-theme", t.getAttribute("data-v")==="auto" ? "" : t.getAttribute("data-v")); themeApply(); refreshSettings(); break;
    case "bell": closeMenus(); $("toast").hidden = true; if(ntPage) pageTop("ntView"); else openNtPage(); break;
    case "ntkind": ntKind = t.getAttribute("data-v"); renderNt(); break;
    case "ntgo": ntOpen(t.getAttribute("data-v")); break;
    case "ntundo": ntUndoDel(); break;
    case "ntread": NT.items.forEach(function(x){ x.read = true; }); ntSave(); ntBadge(); if(ntPage) renderNt(); else openSettings(); break;
    case "ntclear": NT.del = (NT.del || []).concat(NT.items.map(function(x){ return x.id; })).slice(-300); NT.items = []; ntSave(); ntBadge(); ntKind = "all"; if(ntPage) renderNt(); else openSettings(); break;
    case "muellscan": MUELL = null; muellScan(); break;
    case "muellclean": askConfirm("Reste entfernen?", "Gelöscht werden nur die gezählten Reste gelöschter Orte und Reisen. Das lässt sich nicht rückgängig machen.", "Entfernen", muellClean); break;
    case "accview": accGo(t.getAttribute("data-v")); unameMsg = ""; openSettings(); var fi = $(accView==="search" ? "frQ" : "unIn"); if(fi && accView!=="main") fi.focus(); break;
    case "folfol": folFollow(t.getAttribute("data-uid"), t.getAttribute("data-name")); if(gsPage) setTimeout(renderGs, 600); break;
    case "folunf": folUnfollow(t.getAttribute("data-uid")); break;
    case "frmenu": jpPopover("", t, frMenuHTML(t.getAttribute("data-uid")), "frmenu"); var frmm = $("jpMenu"); if(frmm) frmm.setAttribute("data-uid", t.getAttribute("data-uid")); break;
    case "abotgl": var abu = t.getAttribute("data-uid"); aboSet(abu, !aboOn(abu)); break;
    case "folacc": folAccept(t.getAttribute("data-uid")); break;
    case "folrej": folDecline(t.getAttribute("data-uid")); break;
    case "frmain": frMain = t.getAttribute("data-v")==="grp" ? "grp" : "fol"; frFilt = ""; refreshSettings(); var fmc = $("acctPop").querySelector(".ag-card"); if(fmc) fmc.scrollTop = 0; break;
    case "frtab": var ftv = t.getAttribute("data-v"); frTab = ftv==="ing" || ftv==="req" ? ftv : "fol"; frFilt = ""; if(frTab==="req") frMarkRead(); refreshSettings(); var fsc = t.closest(".ag-card"); if(fsc) fsc.scrollTop = 0; break;
    case "fgopen": openFgEd(t.getAttribute("data-g")); break;
    case "fgcancel": fgCancel(); break;
    case "fgnew": closeJpMore(); openFgEd("", t.getAttribute("data-uid")); break;
    case "fgtog": if(FGED){ var fgu = t.getAttribute("data-uid"); if(FGED.sel[fgu]) delete FGED.sel[fgu]; else FGED.sel[fgu] = 1; renderFgEd(); } break;
    case "fgsave": fgSave(); break;
    case "fgdel": fgDel(t.getAttribute("data-g")); break;
    case "gbadd": gbAddOpen(); break;
    case "gbaddx": gbAddClose(); break;
    case "gbasel": gbAddTog(t.getAttribute("data-uid")); break;
    case "gbaddok": gbAddOk(); break;
    case "fgfor": if(!FG.length){ openFgEd("", t.getAttribute("data-uid")); break; } jpPopover("", t, fgForHTML(t.getAttribute("data-uid")), "fgfor"); break;
    case "fgset": fgSet(t.getAttribute("data-g"), t.getAttribute("data-uid")); break;
    case "askgrp": askKeep(); askGrp(t.getAttribute("data-g")); break;
    case "fginv": fgInvite(t.getAttribute("data-g")); break;
    case "invfriend": t.disabled = true; if(PL.open && PL.v==="seti") invRole = PL.ir || "member"; var fe = t.getAttribute("data-mail"); tripRef(S.cur).update(invUpd(fe)).then(function(){ invLocal(fe); toast(atn(t.getAttribute("data-name"))+" eingeladen", false); shRefresh(); frsPopRender(); }, function(e2){ toast("Einladen fehlgeschlagen: "+(e2 && e2.message), false); }); break;
    case "vltoggle": vlSet(S.cur, !(META[S.cur] && META[S.cur].vlink)); break;
    case "vlnew": askConfirm("Neuen Link erstellen?", "Der bisherige Link funktioniert dann nicht mehr. Bestehende Beobachter bleiben.", "Neuer Link", function(){ vlSet(S.cur, true); }); break;
    case "vlshare": vlShare(S.cur); break;
    case "yrstory": openYearStory(+t.getAttribute("data-v")); break;
    case "vlyes": vlAnswer(t.getAttribute("data-id"), true); break;
    case "vlno": vlAnswer(t.getAttribute("data-id"), false); break;
    case "invacc": invAccept(t.getAttribute("data-trip")); break;
    case "invdec": invDecline(t.getAttribute("data-trip")); break;
    case "minvdel": closeJpMore(); tripRef(S.cur).update({invites:window.firebase.firestore.FieldValue.arrayRemove(t.getAttribute("data-mail")), viewInvites:window.firebase.firestore.FieldValue.arrayRemove(t.getAttribute("data-mail"))}).then(function(){ var m = META[S.cur]; if(m){ m.invites = m.invites.filter(function(x){ return x!==t.getAttribute("data-mail"); }); m.viewInvites = (m.viewInvites||[]).filter(function(x){ return x!==t.getAttribute("data-mail"); }); } shRefresh(); }, function(e4){ toast("Zurückziehen fehlgeschlagen: "+(e4 && e4.message), false); }); break;
    case "obsvplan": case "obsvsw": if(isViewerOf(S.cur)) break; var ov = Object.assign({}, T().obsV||{}), ok0 = t.getAttribute("data-v");
      if(act==="obsvplan") ov.plan = ok0; else ov[ok0] = !obsCfg(T())[ok0];
      T().obsV = ov; save(); plRender(); break;
    case "rsgo": PL.v = t.getAttribute("data-v"); plRender(); $("plView").scrollTop = 0; break;
    case "rsinv": var rsv = t.getAttribute("data-v")==="viewer" ? "viewer" : "member"; if(rsv==="member" ? !canManage(S.cur) : isViewerOf(S.cur)) break; invpOpen(rsv); break;
    case "invpx": invpClose(); break;
    case "invpsel": invpTog(t); break;
    case "invprole": invpRole(t.getAttribute("data-v")); break;
    case "invpsend": invpSend(); break;
    case "rsrole": rsRoleMenu(t.getAttribute("data-uid"), t); break;
    case "rsinvm": rsInvMenu(t.getAttribute("data-mail"), t); break;
    case "mremove": closeJpMore(); memberRemove(S.cur, t.getAttribute("data-uid")); break;
    case "madmin": closeJpMore(); memberAdmin(S.cur, t.getAttribute("data-uid"), t.getAttribute("data-v")==="admin"); break;
    case "mleave": closeJpMore(); leaveAsk(t.getAttribute("data-trip") || S.cur); break;
    case "deltrip": delTripNow(); break;
    case "cmshare": CMSHARE = t.getAttribute("data-v")==="1"; t.parentNode.querySelectorAll("[data-act=cmshare]").forEach(function(b){ b.setAttribute("aria-checked", String(b===t)); }); if(t.closest("#jpMenu")) closeJpMore(); var cshb = document.querySelector("#jPop .jp-cmsh"); if(cshb) cshb.innerHTML = cmshLbl(); break;
    case "cmshpick": openCmShare(t); break;
    case "jpvm": if(!jp) break; jp.vm = !jp.vm; renderJPop(); break;
    case "cmsharetog": var shc = cmById(t.getAttribute("data-cid")); if(shc) cmSetShare([shc], shc.share!==true); break;
    case "cmreply": var rcid = t.getAttribute("data-cid"), rby = t.getAttribute("data-by"), rnm = t.getAttribute("data-name") || personName(rby);
      var rin = $(jp && jp.view ? "phcIn" : "cmIn"); if(!rin) break;
      var rpid = ""; Object.keys(CMTS).forEach(function(k){ (CMTS[k]||[]).forEach(function(c){ if(c.id===rcid) rpid = c.pid; }); });
      REPLY = {cid:rcid, uid:rby, name:rnm, pid:rpid};
      var rself = acct.user && rby===acct.user.uid;
      if(rnm && !rself && rin.value.indexOf("@"+rnm)<0) rin.value = "@"+rnm+" "+rin.value.replace(/^\s+/, "");
      if(jp && jp.view){ var rrt = cmById(rcid), rlist = CMTS[rpid] || []; if(rrt) CMOPEN[cmRoot(rrt, rlist).id] = true; pvReBar(); }
      rin.focus(); rin.setSelectionRange(rin.value.length, rin.value.length); break;
    case "cmlike": cmLike(t.getAttribute("data-cid")); break;
    case "cmrep": repCmt(t.getAttribute("data-cid")); break;
    case "cmmore": var mcid = t.getAttribute("data-cid"); CMOPEN[mcid] = !CMOPEN[mcid]; phMetaRefresh(); cmListRefresh(); break;
    case "cmemoji": var ein = $("phcIn"); if(!ein) break; ein.value = ein.value.replace(/\s*$/, ein.value.trim() ? " " : "")+t.getAttribute("data-v"); try { ein.focus({preventScroll:true}); } catch(x){ ein.focus(); } ein.setSelectionRange(ein.value.length, ein.value.length); break;
    case "cmrecancel": if(REPLY && REPLY.name){ var cin = $("phcIn"); if(cin) cin.value = cin.value.replace("@"+REPLY.name+" ", ""); } REPLY = null; pvReBar(); break;
    case "cmdel": var cdid = t.getAttribute("data-cid"), ccol = "comments"; Object.keys(CMTS).forEach(function(k){ (CMTS[k]||[]).forEach(function(c){ if(c.id===cdid && c.col) ccol = c.col; }); });
      tripRef(S.cur).collection(ccol).doc(cdid).delete(); break;
    case "grppick": grpEdit = null; openGrpPop(id); break;
    case "grpplan": closeJpMore(); gtOpen(t.getAttribute("data-g")); break;
    case "clpick": closeCatPop(); var clp = t.getAttribute("data-pid"); if(dayOf(clp) && dayOf(clp)!==cur && !allOn()){ cur = dayOf(clp); renderAll(); } select(clp); if(P(clp)) centerOn(P(clp)); break;
    case "gsugopen": gsOpen(t.getAttribute("data-s")); break;
    case "gstog": if(GS){ var gsp = t.getAttribute("data-pid"); if(GS.sel[gsp]) delete GS.sel[gsp]; else GS.sel[gsp] = 1; gsRender(); } break;
    case "gskind": if(GS){ GS.k = t.getAttribute("data-k")==="t" ? "t" : "o"; gsRender(); } break;
    case "gssave": gsSave(); break;
    case "gsno": gsNo(); break;
    case "grpaskyes": var gap = t.getAttribute("data-pid"), gag = t.getAttribute("data-g"); if(P(gap) && grpName(gag)){ undoSnap = snapshot(); dgSetIn(T().places[gap] || P(gap), gag, true); save(); renderAll(); toast(P(gap).n+" ist jetzt in „"+grpName(gag)+"“", true); } break;
    case "gtday": gtDay(t.getAttribute("data-day")); break;
    case "gttog": gtTog(t.getAttribute("data-pid")); break;
    case "gtsave": gtSave(); break;
    case "grpshare": chGrpMenu(t.getAttribute("data-g"), t); break;
    case "chgrpto": chGrpTo(t.getAttribute("data-uid"), t.getAttribute("data-g")); break;
    case "chgrptake": chGrpTake(t.getAttribute("data-k")); break;
    case "grpnk": GRPNEWK = t.getAttribute("data-k")==="t" ? "t" : "o"; var gnv = $("grpNewIn") ? $("grpNewIn").value : ""; openGrpPop(grpTarget); if($("grpNewIn")) $("grpNewIn").value = gnv; break;
    case "grpkind": grpKindSet(t.getAttribute("data-g"), t.getAttribute("data-k")); openGrpPop(grpTarget); renderSheet(); scheduleOverlay(); break;
    case "grpmanage": grpEdit = null; openGrpPop(null); break;
    case "grpset": setGroup(grpTarget, t.getAttribute("data-g")); openGrpPop(grpTarget); renderSheet(); renderCard(); scheduleOverlay(); if(jp && !$("jPop").hidden) renderJPop(); break;
    case "grpedit": grpEdit = t.getAttribute("data-g"); openGrpPop(grpTarget); shIn(document.querySelector("#catPop .ge-sh")); break;
    case "grpeditx": grpEdit = null; openGrpPop(grpTarget); break;
    case "grpdel": var dg = t.getAttribute("data-g"), tg = T(); undoSnap = snapshot(); delete (tg.groups||{})[dg]; Object.keys(tg.places).forEach(function(k){ var q = tg.places[k]; if(inGrp(q, dg)) setGids(q, (Array.isArray(q.g) ? q.g : [q.g]).filter(function(x){ return x!==dg; })); }); if(grpSel===dg) grpSel = ""; grpEdit = null; save(); openGrpPop(grpTarget); renderSheet(); toast("Gruppe gelöscht – die Orte bleiben gemerkt", true); break;
    case "wzf": wZiel = t.getAttribute("data-z") || ""; renderSheet(); scheduleOverlay(); if(!$("catPop").hidden) closeCatPop(); break;
    case "wgrp": grpSel = t.getAttribute("data-g"); renderSheet(); scheduleOverlay(); if(wfiltK==="grp" && !$("catPop").hidden) closeCatPop(); break;
    case "wfilt": openWFilt(t.getAttribute("data-k")); break;
    case "askopen": { var az = t.getAttribute("data-z"); openAsk(az && Z(az) ? Z(az).name : (T().orte[0] && T().orte[0].n) || T().name || "meine Reise", az || ""); break; }
    case "askpick": askKeep(); if(ASK){ var au = t.getAttribute("data-uid"); if(ASK.sel[au]) delete ASK.sel[au]; else ASK.sel[au] = 1; renderAsk(); } break;
    case "askaud": askKeep(); if(ASK){ ASK.aud = t.getAttribute("data-v") || "all"; renderAsk(); } break;
    case "asksend": askSend(); break;
    case "askclose": askClose(); break;
    case "invshare": invShare(); break;
    case "lkshare": lkShare(activeList!=="open" && activeList!=="none" ? listName(activeList) : (T().name || "Gemerkt"), listPool().filter(function(p){ return !dayOf(p.id) && catOk(p.c) && nbMatch(p) && grpOk(p) && qMatch(p); }), function(p){ return isPrivP(p.id); }); break;
    case "lkzshare": { var lz = Z(t.getAttribute("data-z")); if(lz) lkShare(lz.name, Object.keys(lz.places).map(function(k){ return lz.places[k]; }).filter(function(p){ return !p.of; }), function(p){ return !!(lz.privP && lz.privP[p.id]); }); break; }
    case "lkclose": LKIN = null; closeCatPop(); break;
    case "lkwish": lkTake(false); break;
    case "lkziel": lkTake(true); break;
    case "offload": offStart(); break;
    case "offstop": offStop(); break;
    case "offtgl": offToggle(); break;
    case "wlist": activeList = t.getAttribute("data-l"); closeCatPop(); renderSheet(); scheduleOverlay(); break;
    case "wsort": var sv = t.getAttribute("data-v").split(":"); wView = sv[0]; if(sv[1]){ wDistDir = sv[1]; lsSet("rp-wdir", wDistDir); } lsSet("rp-wview", wView); closeCatPop(); renderSheet(); break;
    case "wreset": catFilter = {}; grpSel = ""; wZiel = ""; activeList = "open"; wishQuery = ""; nbSel = {}; applyNb(); renderSheet(); scheduleOverlay(); break;
    case "wview": var wv = t.getAttribute("data-v"); if(wv==="dist" && wView==="dist"){ wDistDir = wDistDir==="asc" ? "desc" : "asc"; lsSet("rp-wdir", wDistDir); } wView = wv; lsSet("rp-wview", wView); renderSheet(); break;
    case "dview": if(tab==="wish") tab = "day"; setDView(t.getAttribute("data-v")); renderSheet(); var bdv = $("body"); if(bdv) bdv.scrollTop = 0; break;
    case "recap": if(rcFut(t.getAttribute("data-day") || cur)){ rcFutHint(); break; } closeJpMore(); closeCatPop(); openRecap(t.getAttribute("data-day") || cur); break;
    case "jopen": var jop = t.getAttribute("data-pid"), jod = t.getAttribute("data-day");
      // Karte zum Punkt bewegen (bei einem anderen Tag auch dessen Tagesroute zeigen)
      if(jod && jod!==cur && dayByKey(jod)){ cur = jod; renderAll(); }
      if(P(jop)) select(jop);
      openJPop(jop, jod);
      if(P(jop) && hasLoc(P(jop))) revealPoint(P(jop), 16, true);
      break;
    case "jclose": closeJPop(); break;
    case "jphl": if(t.closest("#catPop")) closeCatPop();
      var hjp = jp && !$("jPop").hidden, hpid = hjp ? jp.pid : id, hdk = hjp ? jp.dk : dayOf(hpid); if(!P(hpid) || !hdk) break;
      var tj = T(); tj.journal = tj.journal || {}; var Jp = tj.journal[hdk] = tj.journal[hdk] || {}, pn = P(hpid).n; Jp.hl = Jp.hl===pn ? "" : pn; Jp.at = Date.now(); save();
      if(hjp) renderJPop(); else { renderCard(); renderSheet(); } break;
    case "phretry": phRetry(); phFlush(); break;
    case "phview": jp.view = t.getAttribute("data-ph"); renderJPop(); break;
    case "phback": if(jp && !!jp.ret){ closeJPop(); break; } jp.view = null; renderJPop(); if($("jPop").hidden || !$("jPop").innerHTML) closeJPop(); break;
    case "privp": if(t.closest("#catPop")) closeCatPop(); togglePriv("p", rootPid(jp ? jp.pid : id), function(){ if(jp) renderJPop(); renderSheet(); }); break;
    case "lpphoto": if(!lpPt || isRO()) break; var lq = lpPt; $("cphIn").setAttribute("data-pid", "new:"+lq.la+","+lq.lo+","+encodeURIComponent(lq.n||"")); setTimeout(lpClose, 60); break;
    case "privtopick": jpPopover("pt", t, privToHTML(t.getAttribute("data-k"), t.getAttribute("data-key")).replace("Trotzdem freigeben für", "Freigeben für (mehrere möglich)"), "privto"); break;
    case "privto": var ptOn = t.getAttribute("aria-checked")!=="true"; setPrivTo(t.getAttribute("data-k"), t.getAttribute("data-key"), t.getAttribute("data-uid"), ptOn);
      t.setAttribute("aria-checked", String(ptOn)); var ptc = t.querySelector(".ck,.pt-cb"); if(ptc) ptc.textContent = ptOn ? "✓" : "";
      toast(ptOn ? "Freigegeben für "+viewerName(t.getAttribute("data-uid")) : "Freigabe für "+viewerName(t.getAttribute("data-uid"))+" zurückgenommen", false);
      var ptb = document.querySelector("#jPop [data-act=privtopick]"); if(ptb){ var tmp0 = document.createElement("div"); tmp0.innerHTML = privToInline(ptb.getAttribute("data-k"), ptb.getAttribute("data-key")); if(tmp0.firstChild) ptb.innerHTML = tmp0.firstChild.innerHTML; }
      renderSheetSoon(); break;
    case "placevispick": openPlaceVis(t.getAttribute("data-pid"), t); break;
    case "placevis": if(t.classList.contains("dis")){ toast("Veröffentlichen geht, sobald du den Ort besucht hast", false); break; } closeJpMore(); setVis(t.getAttribute("data-pid"), t.getAttribute("data-v")); break;
    case "itemvispick": if(!jp) break; var ivk = t.getAttribute("data-k"), ivkey = t.getAttribute("data-key"); openItemVis(ivk, ivkey, ivk==="ph" ? (phPlace(ivkey) || jp.pid) : jp.pid, t); break;
    case "itemvis": if(!jp) break; if(t.classList.contains("dis")){ toast("Erst den Ort unter „Sichtbarkeit“ für Freunde veröffentlichen", false); break; } var iv2k = t.getAttribute("data-k"), iv2key = t.getAttribute("data-key"); closeJpMore(); setItemVis(iv2k, iv2key, iv2k==="ph" ? (phPlace(iv2key) || jp.pid) : jp.pid, t.getAttribute("data-v")); break;
    case "vis": setVis(jp ? jp.pid : id, t.getAttribute("data-v")); break;
    case "capedit": captPrompt([t.getAttribute("data-ph")], true); break;
    case "pvcm": pvCm = !pvCm; PVFULL = false; if(!pvCm) REPLY = null; phMetaRefresh(); break;
    case "phstep": phStep(+t.getAttribute("data-v")); break;
    case "phlike": phLike(t.getAttribute("data-ph")); break;
    case "phmap": var mp = t.getAttribute("data-pid"); if(!P(mp)) break;
      if(jp) jp.ret = null; closeJPop(); if(typeof closeRecap==="function") closeRecap(); closeLsPage(); closeDcPage(); closeGsPage(); closeChPage(); closeNtPage(); closeProfile(); closeMenus();
      var mdk = dayOf(mp); if(mdk) cur = mdk; tab = mdk ? "day" : "wish"; renderAll(); select(mp);
      if(!desktop.matches){ setSheet("min"); setTimeout(function(){ revealPoint(P(mp), 16, true); }, 60); } else revealPoint(P(mp), 16, true);
      break;
    case "phmore": openPhMore(t.getAttribute("data-ph"), t); break;
    case "phmovepop": openPhMove(t.getAttribute("data-ph")); break;
    case "phmoveto": phMoveTo(t.getAttribute("data-v")); if(jp && jp.list) RC.dirty = true; break;
    case "phsave": var sph = t.getAttribute("data-ph"); if(CAMF[sph]) CAMF[sph].saved = true; t.classList.remove("hot"); phSaveLib(sph); break;
    case "camshot": closeAddMenu(); closeCatPop(); camShot(); break;
    case "libpick": closeAddMenu(); closeCatPop(); libPick(); break;
    case "libcur": libApply(false); break;
    case "libexif": libApply(true); break;
    case "libcancel": LIBP = null; closeAddMenu(); closeCatPop(); break;
    case "addclose": closeAddMenu(); break;
    case "addpop": var wasOpen = !$("addMenu").hidden; closeMenus(); if(!wasOpen) openAddPop(); break;
    case "cardmore": moreDel = false; openCardMore(t); break;
    case "odweb": closeJpMore(); var odu = t.getAttribute("data-url"); if(/^https?:\/\//.test(odu||"")) window.open(odu, "_blank", "noopener"); break;
    case "odtel": closeJpMore(); var odt = t.getAttribute("data-tel"); if(odt) location.href = "tel:"+odt.replace(/[^\d+]/g, ""); break;
    case "gmopen": var gmp = P(id || sel); if(gmp) window.open(gmInfoUrl(gmp), "_blank", "noopener"); break;
    case "moredel": var mdId = id || sel; askConfirm("Ort löschen?", "„"+((P(mdId)||{}).n||"Ort")+"“ wird aus der Reise entfernt.", "Löschen", function(){ if(jp && jp.pid===mdId) closeJPop(); if(sel!==mdId) select(mdId); var tb = document.createElement("button"); tb.type = "button"; tb.setAttribute("data-act", "delplace"); tb.hidden = true; document.body.appendChild(tb); tb.click(); tb.remove(); }); break;
    case "locset": locStart(); break;
    case "kstquick": closeAddMenu(); kstQuick(S.cur); break;
    case "phdel": var dph = t.getAttribute("data-ph"), dsrc = jp.list || photosAll(jp.pid), rest = dsrc.filter(function(x){ return x!==dph; }), di = dsrc.indexOf(dph); if(jp.list){ jp.list = rest; RC.dirty = true; }
      delPhoto(phPlace(dph) || jp.pid, dph); jp.view = rest.length ? rest[Math.min(di, rest.length-1)] : null; if(jp.list && jp.view && phPlace(jp.view)) jp.pid = phPlace(jp.view); if(lsPage) renderLs(); if(!jp.view && !!jp.ret){ closeJPop(); break; } renderJPop(); break;
    case "tltoggle": tlOpen = !tlOpen; openSettings(); break;
    case "errtoggle": errOpen = !errOpen; openSettings(); break;
    case "sublist": subListOpen(); break;
    case "creatortgl": creatorSet(!(PROF && PROF.creator===true)); break;
    case "errsend": try { localStorage.setItem("rp-errsend", errSendOn() ? "0" : "1"); } catch(e){} openSettings(); break;
    case "errclear": try { localStorage.removeItem("rp-err"); } catch(e){} ERR.last = ""; openSettings(); break;
    case "errcopy": (function(){ var t = errText(errList()); try { navigator.clipboard.writeText(t).then(function(){ toast("Fehlerprotokoll kopiert", false); }, function(){ toast("Kopieren nicht möglich", false); }); } catch(e){ toast("Kopieren nicht möglich", false); } })(); break;
    case "tlkeysave":
      var tv = ($("tlKeyIn").value||"").trim(); if(!tv){ $("tlKeyIn").focus(); break; }
      tlMsg = "Prüfe Schlüssel …"; refreshSettings();
      fetch("https://transit.land/api/v2/tiles/routes/tiles/0/0/0.pbf?apikey="+encodeURIComponent(tv))
        .then(function(r){ if(r.status===401 || r.status===403) throw r.status; if(!r.ok) throw "net"; lsSet("rp-tlkey", tv); TL.bad = false; TL.nst = 0; TL.err = 0; TL.sig = ""; tlMsg = "Schlüssel funktioniert – der ÖPNV kommt jetzt von Transitland."; refreshSettings(); applyLayers(); })
        .catch(function(e){ tlMsg = e===401 || e===403 ? "Transitland lehnt den Schlüssel ab." : "Prüfung fehlgeschlagen (keine Verbindung oder vom Browser blockiert)."; refreshSettings(); });
      break;
    case "jpmore": openJpMore(jp ? jp.pid : id, t); break;
    case "ratepick": openRatePick(t.closest("#jPop") && jp ? jp.pid : id, t); break;
    case "cphopen": var cpp = sel; if(P(cpp)){ openJPop(cpp, dayOf(cpp) || "", t.getAttribute("data-ph")); if(jp) jp.ret = "card"; } break; // Foto aus der Ortskarte: beim Schließen zurück zur Karte
    case "rateover": if(t.closest("#catPop")) closeCatPop(); var tov = T(), ovOn = isOver(id); rateSet(tov, id, "overU", ovOn ? 0 : 1); save(); if(jp && !$("jPop").hidden) renderJPop(); else renderSheet(); if(sel===id) renderCard(); if(lsPage) setTimeout(renderLs, 0); break;
    case "rate": if(t.closest("#catPop")) closeCatPop(); var tr = T(), rv = +t.getAttribute("data-v"), rOld = rateOf(id); rateSet(tr, id, "rateU", rOld!==rv ? rv : 0); save(); if(jp && !$("jPop").hidden) renderJPop(); else renderSheet(); if(sel===id) renderCard(); if(lsPage) setTimeout(renderLs, 0); break;
    case "acsignup": openSignup(); break;
    case "suclose": closeSignup(); break;
    case "sueye": var sup = $("suPw"); if(sup){ var suz = sup.type==="password"; sup.type = suz ? "text" : "password"; if($("suPw2")) $("suPw2").type = sup.type; t.setAttribute("aria-pressed", suz ? "true" : "false"); t.setAttribute("aria-label", suz ? "Passwort verbergen" : "Passwort zeigen"); } break;
    case "lpclose": lpClose(); break;
    case "lpwish": lpToWish(); break;
    case "lpday": lpToDay(); break;
    case "lphotel": lpToHotel(); break;
    case "stay2h": stayToHotel(t.getAttribute("data-pid")); break;
    case "stayadd": stayAdd(); break;
    case "tstay": tfToStay(); break;
    case "staynight": var snk = t.getAttribute("data-k"), snh = nightAny(snk); if(isRO()){ if(snh) stayShow(snh.id); break; } if(snh) stayOpen({hid:snh.id}); else { var sng = stayGaps().filter(function(g){ return g.from<=snk && snk<g.to; })[0]; if(sng) stayGapOpen(sng.from, sng.to); } break;
    case "stayedit": if(isRO()) stayShow(t.getAttribute("data-h")); else stayOpen({hid:t.getAttribute("data-h")}); break;
    case "stayshow": stayShow(t.getAttribute("data-h")); break;
    case "staygap": stayGapOpen(t.getAttribute("data-f"), t.getAttribute("data-t")); break;
    case "staybook": stayOpen({pid:t.getAttribute("data-pid"), f:t.getAttribute("data-f")||"", t:t.getAttribute("data-t")||""}); break;
    case "stayclose": stayClose(); break;
    case "stayplace": var spp = t.getAttribute("data-pid"); stayClose(); if(P(spp)){ select(spp); openJPop(spp, ""); } break;
    case "staysort": staySort = t.getAttribute("data-v"); lsSet("rp-staysort", staySort); renderSheet(); break;
    case "staysave": staySave(); break;
    case "staybk": var bku = bkFor({h:t.getAttribute("data-h")||"", pid:t.getAttribute("data-pid")||""}); if(bku) window.open(bku, "_blank", "noopener"); break;
    case "staybkpop": if(STAY){ stayKeep(); var bkp = STAY.pid ? P(STAY.pid) : STAY.hid ? hotelById(STAY.hid) : {n:STAY.n, addr:STAY.pt && STAY.pt.addr}; if(bkp) window.open(bkUrl(bkp, STAY.from, STAY.to), "_blank", "noopener"); } break;
    case "stayunbook": stayUnbook(); break;
    case "stayzo": stayZo(t.getAttribute("data-v")); break;
    case "stayday": if(Date.now() - STAYDRAG > 400) stayDay(t.getAttribute("data-d")); break;
    case "stayrow": stayRow(); break;
    case "staymerk": stayMerk(); break;
    case "staymark": stayMark(t.getAttribute("data-pid")); break;
    case "pmerk": pMerk(t.getAttribute("data-pid")); break;
    case "pzopen": closeJpMore(); var pzz = t.getAttribute("data-z"); select(null); openZiele(pzz); break;
    case "lpvia": lpToVia(); break;
    case "tovia": var tvid = t.getAttribute("data-pid") || (jp && jp.pid) || sel; closeCatPop(); closeJpMore(); if(jp) closeJPop(); stopToVia(tvid); break;
    case "vcheck": acct.vmsg = "Prüfe …"; renderGate(true); verifyCheck(true); break;
    case "vresend": sendVerify().then(function(){ acct.vmsg = "Neue E-Mail ist unterwegs."; renderGate(true); }, function(e){ acct.vmsg = /too-many/.test(e && e.code || "") ? "Gerade erst gesendet – bitte ein paar Minuten warten." : acctErr(e); renderGate(true); }); break;
    case "vout": pushAusDann(function(){ acctVorRaus().then(function(){ chVsLeeren(); acctGeraetLeeren(); window.firebase.auth().signOut(); }); }); break;
    case "akzu": akDone(); break;
    case "akeye": var akp = $("akPw"); if(akp){ var akz = akp.type==="password"; akp.type = akz ? "text" : "password"; if($("akPw2")) $("akPw2").type = akp.type; t.setAttribute("aria-pressed", akz ? "true" : "false"); t.setAttribute("aria-label", akz ? "Passwort verbergen" : "Passwort zeigen"); } break;
    case "acforgot": fgOpen(); break;   // eigener Bereich von unten (Entwurf A, 10.12.2026) statt kleinem Text
    case "acout": closeSettings(); pushAusDann(function(){ acctVorRaus().then(function(){ return window.firebase.auth().signOut(); }).then(function(){
        // Gerät freigeben: lokale Kopie entfernen, sie liegt im Konto
        acctLocalClear("Abgemeldet.");
      }); }); break;
    case "acdel": acdelOpen(""); break;
    case "pwopen": pwOpen(""); break;
    case "openacct": closeMenus(); accView = "main"; openSettings(); break;
    case "opentrips": closeMenus(); $("toast").hidden = true; accView = "trips"; if(t.getAttribute("data-v")) tripsTab = t.getAttribute("data-v"); else tripsTab = isShared(S.cur) ? "shared" : "priv"; openSettings(); break;
    case "tripstab": tripsTab = t.getAttribute("data-v"); openSettings(); break;
    case "tripdetails": closeSettings(); tab = "trip"; renderSheet(); scheduleOverlay(); break;
    case "openfriends": closeMenus(); $("toast").hidden = true; accView = "friends"; unameMsg = ""; var frv = t.getAttribute("data-v"); frMain = "fol"; if(frv==="fol" || frv==="ing" || frv==="req"){ frTab = frv; frFilt = ""; if(frv==="req") frMarkRead(); } openSettings(); break;
    case "opentrip": closeMenus(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); closeSettings();
      var otr = t.getAttribute("data-trip"); if(otr && S.trips[otr] && otr!==S.cur){ grpSel = ""; S.cur = otr; save(); sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); fitDay(); }
      tab = "trip"; tdraft = isViewerOf(S.cur) ? null : tripToDraft(T(), "edit"); renderSheet(); scheduleOverlay();
      setTimeout(function(){ var sh = document.querySelector("#tripPop .share"); if(sh) sh.scrollIntoView({block:"start", behavior: reduceMotion ? "auto" : "smooth"}); }, 250); break;
    case "tripclose": closeTrip(); break;
    case "acsync": acctPull(); break;
    case "geopick": geoPick(t.getAttribute("data-path"), +t.getAttribute("data-i")); break;
    case "flday": closeJpMore(); var fdk = t.getAttribute("data-day"); if(dayByKey(fdk)){ allD = ""; cur = fdk; tab = "day"; renderAll(); if(!desktop.matches) setSheet("mid"); } break;
    case "flhotel": var fhD = dayByKey(t.getAttribute("data-day")); if(fhD && fhD.hotel) navPick(fhD.hotel, t, "noext"); break;
    case "appick": apPick(t.getAttribute("data-path"), +t.getAttribute("data-i")); break;
    case "apclr": apClear(t.getAttribute("data-path")); break;
    case "tropen": trOpen = !trOpen; renderCard(); if(jp && !jp.view && !$("jPop").hidden){ renderJPop(); if(trOpen) jpReveal(".jp-infs .trbox.open"); } break;
    case "htbd": var hx = tdraft && tdraft.hotels[+t.getAttribute("data-i")]; if(hx){ hx.tbd = !hx.tbd; tdraft.ok = hx.tbd ? "" : "hotels."+t.getAttribute("data-i"); tdraft.err = ""; renderSheet(); } break;
    case "zoffer": zOffer(S.cur); break;
    case "zofferhint": var zht = t.getAttribute("data-tid"); $("toast").hidden = true; clearTimeout(toastTimer); if(S.trips[zht]) zTake(zht, zOfferItems(zht)); break;
    case "rngopen": rngOpen(t.getAttribute("data-f")); break;
    case "ohopen": ohOpen = ohOpen===t.getAttribute("data-id") ? null : t.getAttribute("data-id"); renderCard(); if(jp && !jp.view && !$("jPop").hidden){ renderJPop(); if(ohOpen) jpReveal(".jp-infs .ohbox.open"); } break;
    case "depopen": var dsi = t.getAttribute("data-st"); depOpen[dsi] = !depOpen[dsi]; renderCard(); if(jp && !jp.view && !$("jPop").hidden){ renderJPop(); if(depOpen[dsi]) jpReveal(".jp-infs .trbox"); } break;
    case "jgtoggle": var jgk = t.getAttribute("data-k"); if(jgOpen[jgk]) delete jgOpen[jgk]; else jgOpen[jgk] = 1; lsSet("rp-jg", JSON.stringify(jgOpen)); renderSheet(); break;
    case "dgpick": closeJpMore(); openDgPop(t.getAttribute("data-day"), dgFor(t.getAttribute("data-day"), t.getAttribute("data-pid")), t.getAttribute("data-pid")); break;
    case "dgedit": openDgPop(t.getAttribute("data-day"), t.getAttribute("data-g")); break;
    case "dgtog": if(DG){ var dgp = t.getAttribute("data-pid"); if(DG.sel[dgp]) delete DG.sel[dgp]; else DG.sel[dgp] = 1; renderDgPop(); } break;
    case "dgsave": dgSave(); break;
    case "dgdel": dgDel(); break;
    case "jtoggle": jOpen = !jOpen; lsSet("nyc-j-open", jOpen?"1":"0"); renderSheet(); break;
    case "jins": jAppend([id], true); break;
    case "jhl": var trj = T(); trj.journal = trj.journal || {}; var Jh = trj.journal[cur] = trj.journal[cur] || {}; Jh.hl = Jh.hl===P(id).n ? "" : P(id).n; Jh.at = Date.now(); save(); renderSheet(); break;
    case "hidedone": if(k2() && !isRO()){ doneShow = !doneShow; legSel = -1; renderSheet(); scheduleOverlay(); break; }
      hideDone = !hideDone; lsSet("nyc-hide-done", hideDone?"1":"0"); legSel = -1; renderSheet(); scheduleOverlay(); break;
    case "poiall": poiOff = {}; lsSet("nyc-poi-off", "{}"); applyPoi(); break;
    case "poinone": poiOff = {}; POIGROUPS.forEach(function(g){ poiOff[g[0]] = 1; }); lsSet("nyc-poi-off", JSON.stringify(poiOff)); applyPoi(); break;
    case "tlkeydel": try { localStorage.removeItem("rp-tlkey"); } catch(e){} TL.sig = ""; tlMsg = "Schlüssel entfernt – ÖPNV wieder aus OpenStreetMap."; refreshSettings(); applyLayers(); break;
    case "gofrom": goSt.from = t.getAttribute("data-from"); renderGo(); break;
    case "gogo": var ga = t.getAttribute("data-app"); if(ga){ goApp = ga; lsSet("nyc-go-app", goApp); } setTimeout(closeCatPop, 300); break;
    case "goext": goSt.ext = true; renderGo(); break;
    case "goextclose": goSt.ext = false; renderGo(); break;
    case "sugtoggle": if(tab==="wish"){ tab = "day"; sugOpen = false; } sugOpen = !sugOpen; lsSet("nyc-sug-open", sugOpen?"1":"0"); renderSheet(); scheduleOverlay(); break;
    case "done": if(T().done[id]) delete T().done[id]; else { T().done[id] = true; doneMove(id); } save(); renderSheet(); if(sel===id) renderCard(); scheduleOverlay(); if(jp && jp.pid===id && !$("jPop").hidden) renderJPop(); break;
    case "list": activeList = t.getAttribute("data-list"); renderSheet(); scheduleOverlay(); break;
    case "lsub": var ln = t.getAttribute("data-line"); if(offSub[ln]) delete offSub[ln]; else offSub[ln] = 1; applyLines(); break;
    case "lsuball": offSub = {}; applyLines(); break;
    case "lsubnone": offSub = {}; SUBNAMES.forEach(function(n){ offSub[n] = 1; }); applyLines(); break;
    case "lbus": var bn = t.getAttribute("data-line"); if(offBus[bn]) delete offBus[bn]; else offBus[bn] = 1; applyLines(); break;
    case "lbusall": var qa = busQ.trim().toUpperCase(); BUSNAMES.forEach(function(n){ if(!qa || n.toUpperCase().indexOf(qa)>-1) delete offBus[n]; }); applyLines(); break;
    case "lbusnone": var qn = busQ.trim().toUpperCase(); BUSNAMES.forEach(function(n){ if(!qn || n.toUpperCase().indexOf(qn)>-1) offBus[n] = 1; }); applyLines(); break;
    case "meroute":
      meRoute = !meRoute; renderCard(); scheduleOverlay();
      var mtg = P(sel) || (sel==="poi" && poiSel); if(meRoute && me && mtg && hasLoc(mtg)){ var mr = transit(me, mtg, todayKey()), fp = [me, mtg]; mr.legs.forEach(function(l){ if(l.t==="ride") l.stops.forEach(function(si){ fp.push(stLL(si)); }); }); fitPoints(fp, 1); }
      break;
    case "export": exportPlan(); break;
    case "hsin": closeJpMore(); (function(){ var dk = t.getAttribute("data-day") || cur, t2 = T(); undoSnap = snapshot(); t2.hsIn = t2.hsIn || {}; if(t2.hsIn[dk]) delete t2.hsIn[dk]; else t2.hsIn[dk] = 1; save(); toast(t2.hsIn[dk] ? "Der Tag startet im Hotel" : "Der Tag startet nicht im Hotel", true); renderAll(); })(); break;
    case "legslist": closeJpMore(); legsList = !legsList; lsSet("rp-legs", legsList ? "1" : "0"); renderSheet(); break;
    case "rtoggle": // zentral: alle Etappen des Tages ein- oder ausblenden
      if(t.closest("#jpMenu")) closeJpMore();
      var showAll = !routeAnyVisible();
      dayLegs(cur).forEach(function(pr){ var k3 = legKey(pr[0], pr[1]); if(showAll) delete legHid[k3]; else legHid[k3] = 1; });
      layers.route = true; lsSet("nyc-l-route", "1"); saveLegHid(); applyLayers(); renderSheet(); scheduleOverlay(); break;
    case "lnpick": var lpl = parseInt(t.getAttribute("data-leg"),10);
      // aus dem Linien-Menü: erst nach dessen Schließen öffnen
      if(t.closest("#jpMenu")){ var lpb = document.querySelector("[data-act=lnmenu][data-leg=\""+lpl+"\"]"); setTimeout(function(){ openLinePick(lpl, lpb || document.body); }, 30); }
      else openLinePick(lpl, t);
      break;
    case "srlocpick": openSrLoc(t); break;
    case "srradpick": openSrRad(t); break;
    case "srcatpick": openSrCat(t); break;
    case "srcatset": srCatToggle(t.getAttribute("data-v") || ""); closeJpMore(); srSet(); if(t.getAttribute("data-v") && $("srCatBtn")) openSrCat($("srCatBtn")); break; // Mehrfachauswahl: Menü bleibt offen
    case "srsrcpick": openSrSrc(t); break;
    case "srlocset": var slc = srLocCands()[parseInt(t.getAttribute("data-i"),10)]; if(slc) setSrLoc({k:slc.k, n:slc.n, la:slc.la, lo:slc.lo}); break;
    case "srlocq": var slq = srLocHits[parseInt(t.getAttribute("data-i"),10)]; if(slq) setSrLoc({k:"q:"+slq.n, n:slq.n, sub:slq.sub, la:slq.la, lo:slq.lo}); break;
    case "srlockeep": closeJpMore(); break;
    case "srradset": srch.rad = parseInt(t.getAttribute("data-v"),10) || 0; lsSet("rp-sr-rad", String(srch.rad)); closeJpMore(); srSet(); break;
    case "lnmenu": openLineMenu(parseInt(t.getAttribute("data-leg"),10), parseInt(t.getAttribute("data-ri"),10), t); break;
    case "lineVshow": var lv3 = dayLegs(cur)[parseInt(t.getAttribute("data-leg"),10)]; if(lv3){ var r3 = legRoute(lv3[0], lv3[1], cur), l3 = r3 && r3.legs[parseInt(t.getAttribute("data-ri"),10)]; if(l3) showLine(l3, (function(v){ return /^y/.test(v) ? v : parseInt(v, 10); })(t.getAttribute("data-r"))); } break;
    case "lineVclose": endLine(); break;
    case "lnset": closeJpMore(); var ln2 = dayLegs(cur)[parseInt(t.getAttribute("data-leg"),10)]; if(ln2){ var lc2 = {}, lo2 = legGet("legLine", ln2[1]) || {}; for(var lk in lo2) lc2[lk] = lo2[lk]; var lv2 = t.getAttribute("data-v"); if(lv2) lc2[t.getAttribute("data-k")] = lv2; else delete lc2[t.getAttribute("data-k")]; legSet("legLine", ln2[1], Object.keys(lc2).length ? lc2 : null); renderSheet(); scheduleOverlay(); } break;
    case "legalt": var la2 = dayLegs(cur)[parseInt(t.getAttribute("data-leg"),10)];
      // nochmals auf die gewählte Verbindung tippen: Linie auswählen
      if(la2 && t.getAttribute("aria-pressed")==="true" && legHasChoice(legRoute(la2[0], la2[1], cur))){ openLinePick(parseInt(t.getAttribute("data-leg"),10), t); break; }
      if(la2){ legSet("legAlt", la2[1], parseInt(t.getAttribute("data-alt"),10)); renderSheet(); scheduleOverlay(); } break;
    case "lmpick": openLegModes(parseInt(t.getAttribute("data-leg"), 10), t); break;
    case "loptopen": var lsh = $("jpMenu") && $("jpMenu").classList.contains("lm-sheet"); if(!lsh) closeJpMore(); openLopt(parseInt(t.getAttribute("data-leg"),10), lsh); break;
    case "loptclose": loptBack(); break;
    case "evgo": closeCatPop(); setSheet("mid"); select(t.getAttribute("data-pid")); break;
    case "evloc": evLocOpen(t.getAttribute("data-pid")); break;
    case "loptt": loptKeepTime(); if(LOPT){ LOPT.t = t.getAttribute("data-v"); if(LOPT.t!=="now" && !LOPT.tm) LOPT.tm = loptDefTime(); renderLopt(); } break;
    case "loptp": loptKeepTime(); if(LOPT){ var lv = t.getAttribute("data-v"), lx = LOPT.p.indexOf(lv); if(lx > -1) LOPT.p.splice(lx, 1); else LOPT.p.push(lv); renderLopt(); } break;
    case "loptreset": if(LOPT){ LOPT.t = "now"; LOPT.tm = ""; LOPT.p = []; LOPT.av = ""; renderLopt(); } break;
    case "loptav": if(LOPT){ LOPT.av = t.getAttribute("data-v") || ""; renderLopt(); } break;
    case "loptsave": if(LOPT) loptSave(); break;
    case "lmode": var lmi = parseInt(t.getAttribute("data-leg"),10), lp = dayLegs(cur)[lmi]; if(lp){ var lmm = t.getAttribute("data-mode");
        // ÖPNV im Umschalter: bisherige Wahl U-Bahn & Bus / Fähre behalten
        if(t.getAttribute("data-seg") && lmm==="oepnv" && legMode(lp[0], lp[1])==="ferry") lmm = "ferry";
        setLegMode(lp[0], lp[1], lmm); renderSheet(); scheduleOverlay(); openLegModes(lmi, null, true); } else closeJpMore(); break;
    case "lmfrom": lmSetFrom(t.getAttribute("data-from")); openLegModes(parseInt(t.getAttribute("data-leg"),10), null, true); break;
    case "lmfromopen": lmFromMenu(); break;
    case "lmfromclose": lmFromMenu(false); break;
    case "lmnone": break;
    case "lmclose": closeJpMore(); break;
    case "legvis": var lp = dayLegs(cur)[+t.getAttribute("data-leg")]; if(lp){ var hk = legKey(lp[0], lp[1]); if(!layers.route){ dayLegs(cur).forEach(function(pr){ legHid[legKey(pr[0], pr[1])] = 1; }); layers.route = true; lsSet("nyc-l-route","1"); applyLayers(); }
      if(legHid[hk]) delete legHid[hk]; else legHid[hk] = 1; saveLegHid(); } renderSheet(); scheduleOverlay(); break;
    case "legopen": var lk = cur+"|"+t.getAttribute("data-leg"); legOpen[lk] = !legOpen[lk]; renderSheet(); break;
    case "legsel":
      var li2 = parseInt(t.getAttribute("data-leg"),10); legSel = legSel===li2 ? -1 : li2;
      sel = null; renderCard();
      if(legSel>-1){ var pr = dayLegs(cur)[legSel], tr2 = legRoute(pr[0], pr[1], cur), fp = [pr[0], pr[1]]; tr2.legs.forEach(function(l){ if(l.t==="ride") l.stops.forEach(function(si){ fp.push(stLL(si)); }); }); fitPoints(fp, 1); }
      else fitDay();
      renderSheet(); scheduleOverlay(); break;
    case "sclear": wishQuery = ""; renderSheet(); scheduleOverlay(); var ws = $("wSearch"); if(ws) ws.focus(); break;
    case "lnfold": var lnk = t.getAttribute("data-k"); lnOpen[lnk] = !lnOpen[lnk]; renderLineMenus(); placeFloating(); break;
    case "mapmode": satSet(t.getAttribute("data-m")==="sat"); break;
    case "trgrp": trOpen0 = !trOpen0; trSync(); placeFloating(); break;
    case "dfold": var dfm = t.getAttribute("data-m"); dOpen[dfm] = !dOpen[dfm]; if(dfm==="bus" && dOpen.bus) destNeed("bus"); destUi(); placeFloating(); break;
    case "dln": var dli = t.getAttribute("data-id"); if(DOFF[dli]) delete DOFF[dli]; else DOFF[dli] = 1; dSaveOff(); applyLayers(); break;
    case "dlnall": case "dlnnone": var dlm = t.getAttribute("data-m"), dlq = dlm==="bus" ? dQ.trim().toLowerCase() : "";
      dLines(dlm).forEach(function(l){ if(dlq && (l.k+" "+l.n).toLowerCase().indexOf(dlq) < 0) return; var id = l.m+":"+l.k; if(act==="dlnall") delete DOFF[id]; else DOFF[id] = 1; }); dSaveOff(); applyLayers(); break;
    case "dretry": if(tlOn() && t.getAttribute("data-p")!=="nb") tlRetry(); else destNeed(t.getAttribute("data-p"), true); break;
    case "lcattog": var lk = t.getAttribute("data-k"); lcatOpen[lk] = !lcatOpen[lk]; if(lk==="poi") renderPoiCats(); else renderWishCats(); break;
    case "lwcat": var lw = t.getAttribute("data-cat"); if(!lw) catFilter = {}; else { delete catFilter._none; if(catFilter[lw]){ delete catFilter[lw]; if(!catKeys().length) catFilter = {_none:1}; } else catFilter[lw] = 1; } renderWishCats(); dirty(); renderSheet(); scheduleOverlay(); break;
    case "lwnone": catFilter = {_none:1}; renderWishCats(); dirty(); renderSheet(); scheduleOverlay(); break;
    case "zcatpop": zCatPop(); break;
    case "zcat": var zc = t.getAttribute("data-cat"); if(!zc) zCat = {}; else if(zCat[zc]) delete zCat[zc]; else zCat[zc] = 1; zRenderPop(); zCatPop(); break;
    case "zcatreset": zCat = {}; zImpF = false; zRenderPop(); break;
    case "zimpf": zImpF = !zImpF; zRenderPop(); break;
    case "zimp": ZIpend = t.getAttribute("data-z") || ""; break;
    case "zitog": ziTog(+t.getAttribute("data-i")); break;
    case "ziall": ziAll(t.getAttribute("data-v")==="1"); break;
    case "zisave": ziSave(); break;
    case "zicancel": ziClose(); break;
    case "gmcat": var gc = t.getAttribute("data-cat"); delete catFilter._none; if(!gc) catFilter = {}; else if(catFilter[gc]) delete catFilter[gc]; else catFilter[gc] = 1; renderSheet(); scheduleOverlay(); renderWishCats(); break; // Gemerkt: Mehrfachauswahl, „Alle“ setzt zurück
    case "gmst": gmStat = t.getAttribute("data-v") || "open"; renderSheet(); break;
    case "gmsortpick": jpPopover("gmsort", t, gmSortMenu(), "gmsort"); break;
    case "gmsort": gmView = t.getAttribute("data-v") || "nb"; lsSet("rp-gmview", gmView); renderSheet(); break;
    case "wcat": var wc = t.getAttribute("data-cat"); if(!wc) catFilter = {}; else { delete catFilter._none; if(catFilter[wc]){ delete catFilter[wc]; if(!catKeys().length) catFilter = {_none:1}; } else catFilter[wc] = 1; } renderSheet(); scheduleOverlay(); renderWishCats(); if(wfiltK==="cat" && !$("catPop").hidden) openWFilt("cat"); break;
    case "nbrem": delete nbHi[t.getAttribute("data-nb")]; saveNb(); nbFromMap(); applyNb(); renderCard(); scheduleOverlay(); break;
    case "nbclear": nbHi = {}; saveNb(); nbFromMap(); applyNb(); renderCard(); scheduleOverlay(); break;
    case "nbtoggle": var tn = t.getAttribute("data-nb"); if(nbHi[tn]) delete nbHi[tn]; else nbHi[tn] = 1; saveNb(); nbFromMap(); applyNb(); renderCard(); scheduleOverlay(); break;
    case "nbshow": nbSel = {}; nbSel[t.getAttribute("data-nb")] = 1; catFilter = {}; activeList = "open"; tab = "wish"; select(null); if(!desktop.matches && (sheetState==="min" || sheetState==="peek")) setSheet("mid"); applyNb(); renderSheet(); fitNbs(nbKeys()); break;
    case "nbfit": fitNbs(nbKeys()); break;
    case "nbpick": var pn = t.getAttribute("data-nb"); if(nbSel[pn]) delete nbSel[pn]; else nbSel[pn] = 1; applyNb(); renderSheet(); scheduleOverlay(); openNbPop(); break;
    case "nbreset": nbSel = {}; applyNb(); renderSheet(); scheduleOverlay(); openNbPop(); break;
    case "nbdone": closeCatPop(); if(nbKeys().length) fitNbs(nbKeys()); break;
    case "newlist": newList = {open:true, name:""}; renderSheet(); var nl = $("nlName"); if(nl) nl.focus(); break;
    case "nlcancel": newList.open = false; renderSheet(); break;
    case "newwish": draft = {open:true, n:"", c:activeList==="stay" ? "hotel" : catKeys()[0]||"essen", list:(activeList!=="open"&&activeList!=="none"&&activeList!=="stay")?activeList:(T().lists[0]||{}).id||"", loc:"", note:"", err:""}; renderSheet(); var wn = $("wName"); if(wn) wn.focus(); break;
    case "wcancel": draft.open = false; closeCatPop(); renderWishPop(); scheduleOverlay(); break;
    case "catpop": openCatPop(); break;
    case "dcat": draft.c = t.getAttribute("data-cat"); closeCatPop(); renderSheet(); var cb = document.querySelector("[data-act=catpop]"); if(cb) cb.focus(); break;
    case "catclose": closeCatPop(); break;
    case "chtrip": chTripTap(t.getAttribute("data-k")); break;
    case "chdoc": chDocOpen(t.getAttribute("data-k")); break;
    case "cheo": chEoTap(t.getAttribute("data-k")); break;
    case "chdocshare": chDocShare(); break;
    case "chct": var cct = CHCT[t.getAttribute("data-k")]; if(cct) pfoOpen(cct.u); break;
    case "viaedit": closeCatPop(); startViaPick(parseInt(t.getAttribute("data-leg"), 10)); break;
    case "viaclear": closeCatPop(); var vlp = dayLegs(cur)[parseInt(t.getAttribute("data-leg"), 10)]; if(vlp){ setLegVia(vlp[0], vlp[1], []); renderSheet(); scheduleOverlay(); toast("Wegpunkte entfernt", false); } break;
    case "viamovepick": openViaMove2(parseInt(t.getAttribute("data-leg"), 10), parseInt(t.getAttribute("data-vi"), 10)); break;
    case "vm2pick": vm2Pick(parseInt(t.getAttribute("data-i"), 10)); break;
    case "viamove": closeCatPop(); var mLG = dayLegs(cur), mfi = parseInt(t.getAttribute("data-leg"), 10), mto = parseInt(t.getAttribute("data-to"), 10), mf = mLG[mfi], mt = mLG[mto];
      if(mf && mt && mfi!==mto){ var mv = legVia(mf[0], mf[1]).slice(), mq = mv.splice(parseInt(t.getAttribute("data-vi"), 10), 1)[0];
        if(mq){ setLegVia(mf[0], mf[1], mv); addVia(mt[0], mt[1], {la:mq[0], lo:mq[1]}); layers.route = true; renderSheet(); scheduleOverlay(); toast("Wegpunkt liegt jetzt zwischen „"+(mt[0].n || "Hotel")+"“ und „"+(mt[1].n || "Hotel")+"“", false); } } break;
    case "viadel": closeCatPop(); var dlp = dayLegs(cur)[parseInt(t.getAttribute("data-leg"), 10)]; if(dlp){ var dv = legVia(dlp[0], dlp[1]).slice(); dv.splice(parseInt(t.getAttribute("data-vi"), 10), 1); setLegVia(dlp[0], dlp[1], dv); renderSheet(); scheduleOverlay(); toast("Wegpunkt gelöscht", false); } break;
    case "pick": pick = t.getAttribute("data-target"); $("pick").hidden = false; select(null); renderSheet(); setSheet(desktop.matches ? sheetState : "min"); break;
    case "arm": arm(t.getAttribute("data-key")); break;
    case "swdel": deletePlace(id); break;
    case "delplace":
      if(!P(sel)) return; closeCatPop(); moreDel = false; deletePlace(sel); break;
    case "dellist":
      var lid = activeList; undoSnap = snapshot();
      Object.keys(T().places).forEach(function(k){ if(T().places[k].list===lid) T().places[k].list = null; });
      T().lists = T().lists.filter(function(l){ return l.id!==lid; });
      confirmKey = null; activeList = "open"; save(); toast("Liste gelöscht, Orte liegen jetzt unter „Ohne Liste“", true); renderAll(); break;
    case "triprestore":
      var rid = t.getAttribute("data-trip"), rt = S.trips[rid]; if(!rt || !canDelTrip(rid)) break;
      delete rt.arch; S.cur = rid; sel = null; tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb();
      save(); dirty(); pickDefaultDay(); toast("Reise „"+rt.name+"“ wiederhergestellt", false); renderAll(); fitDay(); if(accView==="trips") openSettings(); break;
    case "trippurge":
      var pid0 = t.getAttribute("data-trip"), pt = S.trips[pid0]; if(!pt || !pt.arch || !canDelTrip(pid0)) break;
      delete S.trips[pid0]; save(); dirty(); toast("Reise „"+pt.name+"“ endgültig gelöscht", false); renderAll(); if(accView==="trips") openSettings(); break;
    case "undo": UNDOQ = []; if(undoSnap){ undoRun(); save(); $("toast").hidden = true; dirty(); if(!dayByKey(cur)) pickDefaultDay(); renderAll(); if(PL.open) plRender(); } break;
  }
});
$("pickCancel").addEventListener("click", function(){ endPick(); setSheet("mid"); renderSheet(); });
$("edgeBtn").addEventListener("click", toggleSide);

document.addEventListener("change", function(e){
  var t = e.target, act = t.getAttribute && t.getAttribute("data-act");
  if(t.id==="listSel"){ activeList = t.value; renderSheet(); scheduleOverlay(); return; }
  if(t.id==="nbAdd"){ if(t.value){ nbHi[t.value] = 1; saveNb(); nbFromMap(); applyNb(); scheduleOverlay(); fitNb(t.value); } return; }
  if(t.id==="wList"){ draft.list = t.value; return; }
  if(t.id==="cvFile"){ cvFile(t.files && t.files[0]); t.value = ""; return; }
  if(t.hasAttribute && t.hasAttribute("data-f") && tdraft){ setPath(tdraft, t.getAttribute("data-f"), t.value); tfPillSync(t); return; }
  if(!act) return;
  var holder = t.closest("[data-id]"), id = holder ? holder.getAttribute("data-id") : null;
  if(act==="move"){
    var to = t.value; if(to===cur || !dayByKey(to)) return;
    if(!moveToDay(id, to)) t.value = cur;
    renderAll();
  } else if(act==="rename"){ if(!canRename(P(id))){ if(P(id)) t.value = P(id).n; return; } var nn = (t.value||"").trim().slice(0,80); if(nn && P(id) && nn!==P(id).n){ P(id).n = nn; save(); renderSheet(); renderCard(); toast("Umbenannt in „"+nn+"“", false); } else if(!nn && P(id)) t.value = P(id).n;
  } else if(act==="time"){
    // iOS meldet beim Drehen des Uhrzeit-Rads jede Änderung; neu zeichnen würde das Rad schließen – erst beim Verlassen übernehmen
    if(document.activeElement===t){ if(!t._tb){ t._tb = 1; t.addEventListener("blur", function(){ t._tb = 0; timeSave(t, id); }, {once:true}); } return; }
    timeSave(t, id);
  }
});
function timeSave(t, id){
  if(!P(id)) return; var v = t.value || "", old = T().times[id] || "";
  if(v===old) return;
  if(v) T().times[id] = v; else delete T().times[id];
  save(); renderSheet(); if(jp && jp.pid===id && !$("jPop").hidden) renderJPop(); if(sel===id) renderCard();
  var ow = v && ohWarn(id); if(ow) toast(ow, false);
}
document.addEventListener("input", function(e){
  if(e.target && e.target.getAttribute && e.target.getAttribute("data-act")==="time" && e.target.closest("#jPop")){ var tsp = e.target.parentNode.querySelector("span"); if(tsp) tsp.textContent = e.target.value || "Uhrzeit"; e.target.parentNode.classList.toggle("set", !!e.target.value); }
  var t = e.target;
  if(t.hasAttribute && t.hasAttribute("data-f") && tdraft){ setPath(tdraft, t.getAttribute("data-f"), t.value); tfPillSync(t); return; }
  if(t.hasAttribute && t.hasAttribute("data-j") && dayByKey(t.getAttribute("data-jd") || cur)){
    var jk = t.getAttribute("data-jd") || cur, tr = T(); tr.journal = tr.journal || {}; var j = tr.journal[jk] = tr.journal[jk] || {};
    j[t.getAttribute("data-j")] = t.value; j.at = Date.now();
    clearTimeout(jTimer); jTimer = setTimeout(function(){ save(); var el = $("jSaved"); if(el) el.textContent = "Gespeichert "+new Date().toLocaleTimeString("de-DE",{hour:"2-digit",minute:"2-digit"}); }, 400);
    return;
  }
  if(t.id==="busQ"){ busQ = t.value; renderLineMenus(); return; }
  if(t.id==="dQ"){ dQ = t.value; destUi(); return; }
  if(t.id==="suName"){ suNameMark(); return; }
  if(t.id==="suPw2" || (t.id==="suPw" && $("suPw2").value)){ suCheck(false); return; }
  if(t.id==="srLocQ"){ srLocSearch(t.value); return; }
  if(t.id==="srchIn"){ srch.q = t.value; srch.res = srchLocal(t.value); if(!t.value.trim()){ srch.web = []; srch.webP = []; srch.webA = []; } renderSearch(false); srchWeb(t.value); return; } // Web-Treffer bleiben stehen, bis neue da sind (wie Apple Karten)
  if(t.id==="frQ"){ var fq = t.value; clearTimeout(frTimer); frTimer = setTimeout(function(){ frDoSearch(fq); }, 300); return; }
  if(t.hasAttribute && t.hasAttribute("data-note")){ var np = t.getAttribute("data-note"), tn = T(); tn.notes = tn.notes || {}; if(t.value) tn.notes[np] = t.value; else delete tn.notes[np]; clearTimeout(jTimer); jTimer = setTimeout(save, 400); return; }
  if(t.hasAttribute && t.hasAttribute("data-apq")){ apInput(t.getAttribute("data-apq"), t.value); return; }
  if(t.hasAttribute && t.hasAttribute("data-geo")){ var gp = t.getAttribute("data-geo"), gv = t.value; clearTimeout(geoTimer); geoTimer = setTimeout(function(){ geoSearch(gp, gv); }, 350); return; }
  if(t.id==="wSearch"){ wishQuery = t.value; var wr = $("wishRes"); if(wr) wr.innerHTML = wishResults(); wishTab(); var sb = t.parentNode.querySelector("button"); if(!!wishQuery !== !!sb){ if(sb) sb.remove(); else t.insertAdjacentHTML("afterend","<button type=\"button\" data-act=\"sclear\" aria-label=\"Suche leeren\">×</button>"); } scheduleOverlay(); return; }
  if(t.id==="wName") draft.n = t.value;
  else if(t.id==="wLoc"){ draft.loc = t.value; scheduleOverlay(); }
  else if(t.id==="wNote") draft.note = t.value;
  else if(t.id==="wAddr"){ draft.addr = t.value; wAdrSearch(t.value); }
  else if(t.id==="nlName") newList.name = t.value;
});
document.addEventListener("submit", function(e){
  e.preventDefault();
  var id = e.target.id;
  if(id==="unForm"){ setUsername($("unIn").value); return; }
  if(id==="chGrpRenF"){ chGrpRename(); return; }
  if(id==="invForm" || id==="invFormV"){
    invRole = id==="invFormV" ? "viewer" : "member"; if(invRole==="member" && !canManage(S.cur)) return;
    var im = ($(id==="invFormV" ? "invMailV" : "invMail").value||"").trim().toLowerCase(); if(!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(im)){ toast("Bitte eine gültige E-Mail eingeben", false); return; }
    if(im===myMail()){ toast("Das bist du selbst", false); return; }
    invSend(im);
    return;
  }
  if(id==="locForm"){ locSave(); return; }
  if(id==="phcForm"){
    var pt = ($("phcIn").value||"").trim(); if(!pt || !jp || !jp.view || ugcStop(pt)) return;
    $("phcIn").value = "";
    var pdoc = {pid:"ph:"+jp.view, text:pt.slice(0,1000), by:acct.user.uid, email:myMail(), at:Date.now(), mentions:mentionUids(pt)};
    // Antwort gilt, solange die Zeile „Antwort an …“ steht (auch auf eigene Kommentare, ohne @)
    if(REPLY && REPLY.pid==="ph:"+jp.view){ pdoc.replyTo = REPLY.cid; if(REPLY.uid!==acct.user.uid) pdoc.replyToUid = REPLY.uid; } REPLY = null; pvReBar();
    if(!pdoc.replyTo) setTimeout(function(){ var a = $("pvCm"); if(a) a.scrollTo({top:a.scrollHeight, behavior:"smooth"}); }, 120);
    cmRef("ph:"+jp.view).add(pdoc).catch(function(e2){ toast("Kommentar nicht gespeichert: "+(e2 && e2.message), false); });
    return;
  }
  if(id==="cmForm"){
    var ct = ($("cmIn").value||"").trim(); if(!ct || !jp || ugcStop(ct)) return;
    $("cmIn").value = "";
    var cdoc = {pid:jp.pid, text:ct.slice(0,1000), by:acct.user.uid, email:myMail(), at:Date.now(), mentions:mentionUids(ct)};
    if(isPubP(jp.pid) && !/^(ph|lk):/.test(jp.pid)) cdoc.share = !!CMSHARE;
    if(REPLY && REPLY.pid===jp.pid && ct.indexOf("@"+REPLY.name)>-1){ cdoc.replyTo = REPLY.cid; cdoc.replyToUid = REPLY.uid; } REPLY = null;
    cmRef(jp.pid).add(cdoc).catch(function(e2){ toast("Kommentar nicht gespeichert: "+(e2 && e2.message), false); });
    return;
  }
  if(id==="dgForm"){ dgSave(); return; }
  if(id==="gsForm"){ gsSave(); return; }
  if(id==="grpNew"){
    var gn = ($("grpNewIn").value||"").trim(); if(!gn){ $("grpNewIn").focus(); return; }
    var tg2 = T(); tg2.groups = tg2.groups || {};
    var ex = groups().filter(function(g){ return g.n.toLowerCase()===gn.toLowerCase(); })[0], gid = ex ? ex.id : uid("g");
    if(!ex) tg2.groups[gid] = {n:gn.slice(0,40), k:GRPNEWK};
    if(grpTarget){ setGroup(grpTarget, gid, true); openGrpPop(grpTarget); renderSheet(); renderCard(); toast(P(grpTarget).n+" ist jetzt in „"+gn+"“", false); } else { save(); openGrpPop(null); }
    renderSheet(); renderCard(); return;
  }
  if(id==="grpRen"){
    var rg = e.target.getAttribute("data-g"), rn = ($("grpRenIn").value||"").trim(); if(!rn) return;
    (T().groups||{})[rg] = Object.assign({}, (T().groups||{})[rg], {n:rn.slice(0,40)}); grpEdit = null; save(); openGrpPop(grpTarget); renderSheet(); renderCard(); return;
  }
  if(id==="suForm"){
    var sm = $("suMail").value.trim(), sn = $("suName").value.trim().replace(/^@/, ""), p1 = $("suPw").value, p2 = $("suPw2").value;
    if(!sm){ suErr("Bitte gib deine E-Mail-Adresse ein."); $("suMail").focus(); return; }
    if(!sn){ suErr("Bitte wähle einen Benutzernamen."); $("suName").focus(); return; }
    if(!validName(sn)){ suErr("Benutzername: 3–20 Zeichen, nur Buchstaben, Zahlen, Punkt, Minus oder Unterstrich."); $("suName").focus(); return; }
    if(p1.length < 8){ suErr("Das Passwort braucht mindestens 8 Zeichen."); $("suPw").focus(); return; }
    if(!p2){ suErr("Bitte bestätige dein Passwort."); $("suPw2").focus(); return; }
    if(!suCheck(true)){ $("suPw2").focus(); return; }
    if(!($("suTos") || {}).checked){ suErr("Bitte stimme den Nutzungsbedingungen zu."); return; }
    if(!window.firebase){ suErr("Konten sind gerade nicht verfügbar."); return; }
    var sb = e.target.querySelector("[type=submit]"); sb.disabled = true; sb.textContent = "Wird erstellt …"; suErr("");
    suCreate(sm, sn, p1, sb);
    return;
  }
  if(id==="akForm"){ akSubmit(); return; }
  if(id==="acForm" && !window.firebase){ return; }
  if(id==="acForm"){
    var cl = acctCreds(); if(!cl.email || !cl.password){ setAcct("off", "Bitte E-Mail und Passwort eingeben."); return; }
    setAcct("off", "Anmeldung …");
    window.firebase.auth().signInWithEmailAndPassword(cl.email, cl.password).then(function(){ acct.msg = ""; toast("Angemeldet", false); }, function(e){ setAcct("off", acctErr(e)); });
    return;
  }
  if(id==="tForm"){ tfSubmit(); return; }
  if(id==="nlForm"){
    var name = newList.name.trim(); if(!name){ var el = $("nlName"); if(el) el.focus(); return; }
    var lid = uid("l"); T().lists.push({id:lid, name:name.slice(0,40)}); newList.open = false; activeList = lid; save(); renderAll();
    if(!draft.open){ draft = {open:true, n:"", c:"essen", list:lid, loc:"", note:"", err:""}; renderSheet(); var wn2 = $("wName"); if(wn2) wn2.focus(); }
    return;
  }
  if(id==="wForm"){
    var n = draft.n.trim();
    if(!n){ draft.err = "Bitte gib einen Namen ein."; renderSheet(); return; }
    var loc = parseLoc(draft.loc);
    if(loc===false){ draft.err = "Ort nicht erkannt. Füge einen langen Google-Maps-Link oder Koordinaten ein, wähle den Ort auf der Karte oder lass das Feld leer."; renderSheet(); return; }
    var pid = uid("w"), p = {id:pid, own:1, n:n.slice(0,80), c:draft.c, list:draft.list||null, note:draft.note.trim().slice(0,200), addr:(draft.addr||"").trim().slice(0,120)};
    if(loc){ p.la = loc.la; p.lo = loc.lo; }
    T().places[pid] = p; save();
    draft.open = false; activeList = p.list || "none";
    toast(p.n+" ist gemerkt", false);
    renderAll(); if(loc) select(pid);
  }
});

document.addEventListener("keydown", function(e){
  if(e.key==="Enter" && e.target && e.target.hasAttribute && e.target.hasAttribute("data-apq")){ e.preventDefault(); var apq = e.target.getAttribute("data-apq"); if((apRes[apq]||[]).length) apPick(apq, 0); else apInput(apq, e.target.value); return; }
  if(e.key==="Enter" && e.target && e.target.hasAttribute && e.target.hasAttribute("data-geo")){ e.preventDefault(); var gp = e.target.getAttribute("data-geo"); if((geoRes[gp]||[]).length) geoPick(gp, 0); else geoSearch(gp, e.target.value); }
});
/* Suche offen: Antippen in der oberen Leiste (Reiter, Reise-Auswahl, Plus …) schließt die Suche zuerst, die Aktion läuft dann normal weiter */
document.addEventListener("click", function(e){ var t = e.target; if($("srchPop").hidden || !t || !t.closest || !t.closest(".top")) return; if(t.closest("[data-act=srchopen]")) return; closeSearch(); }, true);
document.addEventListener("keydown", function(e){ if(e.key!=="Escape") return; if($("suPop")) closeSignup(); else if(!$("srchPop").hidden) closeSearch(); else if(tab==="trip" && $("jPop").hidden && $("acctPop").hidden && $("catPop").hidden) closeTrip(); else if(!$("jPop").hidden) closeJPop(); else if(!$("catPop").hidden){ if(!fgCancel()) closeCatPop(); } else if(!$("acctPop").hidden) accBack(); else if(draft.open){ draft.open = false; renderWishPop(); scheduleOverlay(); } });
/* Escape am Rechner: schließt das oberste Menü oder Fenster – wie ein Tipp daneben bzw. auf × (Formulare mit Eingaben bleiben offen) */
document.addEventListener("keydown", function(e){
  if(e.key!=="Escape" || e.defaultPrevented || e.isComposing) return;
  var vis = function(el){ return el && !el.hidden && el.getClientRects().length > 0; };
  var xBtn = function(el){ return el && el.querySelector(".chi-top > .chi-x, .ag-x, [data-act=close], [data-act$=close], .x"); };
  var done = true;
  if($("jpMenu")) closeJpMore();
  else if(vis($("planPop"))){ PLANCTX = null; planPopClose(); }
  else if(["tripMenu","addMenu","mainMenu","layers"].some(function(id){ return vis($(id)); })) closeMenus();
  else { var pop = ["rnPop","askPop","stayPop","rspView","zsView","srchPop","jPop","acctPop"].map($).filter(vis)[0], b = pop && xBtn(pop);
    if(b) b.click(); else if(vis($("card")) && xBtn($("card"))) xBtn($("card")).click(); else done = false; }
  if(done) e.preventDefault();
});
/* Rechner: Symbolknöpfe zeigen beim Darüberfahren ihren Namen (aus aria-label) */
document.addEventListener("mouseover", function(e){
  if(!document.body.classList.contains("mouse")) return;
  var b = e.target && e.target.closest && e.target.closest("button,[role=button],a"); if(!b || b.title) return;
  var al = b.getAttribute("aria-label"); if(al && (b.textContent||"").trim().length <= 3) b.title = al;
}, true);
/* Entdecken am Rechner: Mausrad/Trackpad und Pfeiltasten springen genau einen Beitrag weiter */
function dcStep(d){ var f = $("dcFeed"); if(!f || !f.getClientRects().length) return false; var h = Math.max(1, f.clientHeight), n = f.children.length, i = Math.max(0, Math.min(n - 1, Math.round(f.scrollTop / h) + d));
  f.scrollTo({top:i*h, behavior: reduceMotion ? "auto" : "smooth"}); return true; }
var dcWheelLast = 0;
document.addEventListener("wheel", function(e){
  var f = $("dcFeed"); if(!f || !f.contains(e.target) || Math.abs(e.deltaY) <= Math.abs(e.deltaX) || e.ctrlKey) return;
  if(e.target.closest && e.target.closest(".dc-more-txt,textarea,[data-scroll]")) return;
  e.preventDefault(); var now = Date.now(), fresh = now - dcWheelLast > 260; dcWheelLast = now;
  if(fresh && Math.abs(e.deltaY) >= 2) dcStep(e.deltaY > 0 ? 1 : -1);
}, {passive:false});
document.addEventListener("keydown", function(e){
  if(e.defaultPrevented || e.altKey || e.ctrlKey || e.metaKey) return;
  var ae = document.activeElement; if(ae && (/INPUT|TEXTAREA|SELECT/.test(ae.tagName) || ae.isContentEditable)) return;
  var d = e.key==="ArrowDown" || e.key==="PageDown" ? 1 : e.key==="ArrowUp" || e.key==="PageUp" ? -1 : 0;
  if(d && !$("jpMenu") && dcStep(d)) e.preventDefault();
});
/* Maus und Tastatur (Rechner): eigene Klasse, damit Bedienung und Layout darauf eingehen können */
var mouseMQ = window.matchMedia("(hover:hover) and (pointer:fine)");
function syncMouse(){ document.body.classList.toggle("mouse", mouseMQ.matches); }
syncMouse(); if(mouseMQ.addEventListener) mouseMQ.addEventListener("change", function(){ syncMouse(); resize(); });
desktop.addEventListener("change", function(){ syncSide(); resize(); setTimeout(fitDay, 120); });
// Drehen: iOS meldet die neuen Maße teils erst nach dem resize-Ereignis, daher kurz danach noch einmal alles neu setzen
quer.addEventListener("change", function(){ resize(); tbPillSync(); });
window.addEventListener("orientationchange", function(){ [350, 900].forEach(function(t){ setTimeout(function(){ resize(); tbPillSync(); }, t); }); });
// Kopfleiste ändert ihre Höhe beim Drehen (quer eine Zeile, hochkant zwei): sobald das wirklich passiert ist, Knöpfe, Tagesleiste usw. neu setzen.
// Als App vom Home-Bildschirm meldet iOS die neuen Maße teils erst nach resize/orientationchange.
if(window.ResizeObserver){ (function(){ var t = document.querySelector(".top"), lh = 0; new ResizeObserver(function(){ var h = Math.round(t.getBoundingClientRect().height); if(h===lh) return; lh = h; placeFloating(); tbPillSync(); }).observe(t, {box:"border-box"}); })(); }
window.addEventListener("resize", resize);
// Kartenfläche ändert sich auch ohne window-resize (Safari-Leiste, Tastatur, Seitenwechsel): sonst bleibt das Overlay auf der alten Fläche und Punkte verrutschen beim Zoomen
if(window.ResizeObserver) new ResizeObserver(function(){ var r = mapEl.getBoundingClientRect(); if(r.width && (r.width!==W || r.height!==H)) requestAnimationFrame(resize); }).observe(mapEl);

