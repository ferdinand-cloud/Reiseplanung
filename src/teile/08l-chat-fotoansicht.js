/* ---------- Chat-Fotoansicht wie WhatsApp (Ferdinand 18.12.2026, Sprachanruf mit Screenshots; erst iPhone `ChatFotoVollbild`, dann Web) ----------
   Tipp auf ein Foto im Chat: Vollbild über ALLE Fotos des Chats (älteste zuerst, wie die iPhone-App). Ein Tipp blendet alle Leisten aus
   (Foto auf Schwarz), noch ein Tipp wieder ein (heller Grund). Oben ‹ · Absender + „TT.MM.JJ, HH:MM“ · ⋯ (Alle Medien, Zur Nachricht,
   Auf Karte zeigen – aus ohne Ort). Kein Stift. Unten „Antworten …“ + ❤️ 🙏 + weitere Reaktionen, Vorschauleiste aller Fotos,
   Knöpfe Teilen · Weiterleiten · Karte · Stern · Löschen. Teilen öffnet einen Bereich von unten (Kacheln Speichern/Teilen/Weiterleiten,
   Zeilen Story, Kopieren, Sticker, Reise-Zeilen). Wischen, Zoom und Herunterziehen kommen aus chGal (08-chat.js).
   Ort am Foto: al[i].la/lo (Aufnahmeort aus den Metadaten, 5 Stellen) nur, wenn der Absender beim Senden „Ort“ an hatte.
   Stern: privat in chcfg.star {msgId:true}, Chat-Info › Markierte Nachrichten. */
var CHFV_RX = ["❤️", "🙏"], CHFV_ORT = false;   // Startwert des Schalters „Ort“ beim Senden (Entscheidung offen, gebaut mit aus wie iPhone)
var CHFVT = null;   // Teilen-Bereich: {key, x (Eintrag), schritt, tid}
function chFvLage(la, lo){ la = +la; lo = +lo; if(!isFinite(la) || !isFinite(lo) || Math.abs(la) > 90 || Math.abs(lo) > 180 || (!la && !lo)) return null;
  return {la:Math.round(la * 1e5) / 1e5, lo:Math.round(lo * 1e5) / 1e5}; }
function chFvZeit(ms){ var d = new Date(ms || 0); return d.toLocaleDateString("de-DE", {day:"2-digit", month:"2-digit", year:"2-digit"})+", "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}); }
function chFvWer(m){ var me = acct.user && acct.user.uid; return m.from===me ? "Du" : chName(m.from); }
// alle Fotos des offenen Chats, älteste zuerst; ohne ausgeblendete, geleerte, Systemnachrichten und noch wartende
function chFvListe(){ var hid = chHidden(), cid = chOpen, out = [];
  chMsgs.filter(function(m){ return m.al && m.al.length && !hid[m.id] && !m.sys && !m.pend; }).sort(function(a, b){ return (a.at || 0) - (b.at || 0); })
    .forEach(function(m){ m.al.forEach(function(it, i){ out.push({key:"ca:"+cid+":"+it.id, m:m, i:i, it:it, ort:chFvLage(it.la, it.lo)}); }); });
  return out; }
function chFvOpen(mid, i){ if(!chOpen) return; i = i || 0; var L = chFvListe(), k = -1;
  L.forEach(function(x, j){ if(x.m.id===mid && x.i===i) k = j; });
  if(k < 0){ var m = chMsgById(mid); if(!m || !m.al) return; L = m.al.map(function(it, j){ return {key:"ca:"+chOpen+":"+it.id, m:m, i:j, it:it, ort:chFvLage(it.la, it.lo)}; }); k = Math.min(i, L.length - 1); }
  L.forEach(function(x){ if(x.it.st) CHALST[x.key] = 1; CHALT[x.key] = x.it.th; });
  document.body.classList.add("chfv-on");
  chGal(L.map(function(x){ return x.key; }), k, {fv:L, cid:chOpen, start:(L[k] || {m:{}}).m.id}); }
/* Schließen (‹ oder nach unten ziehen): der Chat steht danach beim zuletzt gezeigten Foto, nicht beim zuerst geöffneten –
   nur wenn man zu einer anderen Nachricht geblättert hat, ohne Bewegung und ohne Markierung (wie WhatsApp, Ferdinand 19.12.2026) */
function chFvSprung(){ var x = chFvCur(), g = CHGAL; if(!x || !g || x.m.id===g.o.start) return;
  var box = $("chMsgs"), e = box && box.querySelector(".ch-msg[data-mid=\""+x.m.id+"\"]"); if(!e) return;
  var br = box.getBoundingClientRect(), r = e.getBoundingClientRect(), pt = parseFloat(getComputedStyle(box).paddingTop) || 0, vis = box.clientHeight - pt;
  box.scrollTop = Math.max(0, box.scrollTop + r.top - br.top - pt - (vis - Math.min(r.height, vis)) / 2); }
function chFvCur(){ var g = CHGAL; if(!g || !g.o.fv) return null; var k = g.list[g.i]; var x = g.o.fv.filter(function(y){ return y.key===k; })[0] || null, m = x && chOpen===g.o.cid && chMsgById(x.m.id);
  if(m) x.m = m;   // nach jedem Stand vom Server sind die Nachrichten neue Objekte: sonst blieb eine entfernte Reaktion markiert (25.12.2026)
  return x; }
function chFvStars(cid){ var c = CH.byId[cid || chOpen]; return (c && cfgGet(c, "star")) || {}; }
// Kopf und Fuß (in #chPhView, statt × und Bildunterschrift der Orts-Galerie)
function chFvChrome(){ var g = CHGAL, L = g.o.fv;
  var b = function(fv, icn, lbl, cls, id){ return "<button type=\"button\" class=\""+(cls || "chfv-k")+"\" data-fv=\""+fv+"\" aria-label=\""+lbl+"\""+(id ? " id=\""+id+"\"" : "")+">"+icn+"</button>"; };
  return "<div class=\"chfv-bar chfv-top\">"+b("zu", ic("back"), "Zurück")+"<div class=\"chfv-wer\" id=\"chFvWer\"><b></b><small></small></div>"+b("mehr", ic("more"), "Mehr", "", "chFvMehr")+"</div>"+
    "<div class=\"chfv-bar chfv-unten\"><div class=\"chfv-antw\"><button type=\"button\" class=\"chfv-aw\" data-fv=\"antw\">Antworten …</button>"+
      CHFV_RX.map(function(e){ return "<button type=\"button\" class=\"chfv-rx\" data-fv=\"rx\" data-e=\""+e+"\" aria-label=\"Mit "+e+" reagieren\">"+e+"</button>"; }).join("")+
      "<button type=\"button\" class=\"chfv-rx\" data-fv=\"rxmehr\" aria-label=\"Weitere Reaktionen\">"+ic("plus")+"</button></div>"+
    "<div class=\"chfv-leiste\" id=\"chFvLeiste\">"+L.map(function(x, j){ return "<button type=\"button\" class=\"chfv-th\" data-fv=\"th\" data-k=\""+esc(x.key)+"\" aria-label=\"Foto "+(j+1)+" von "+L.length+"\"><img src=\""+(CHALF[x.key] || x.it.th)+"\" alt=\"\"></button>"; }).join("")+"</div>"+
    "<div class=\"chfv-kn\">"+b("teilen", ic("share"), "Teilen", "chfv-k", "chFvTeilen")+
      "<div class=\"chfv-kap\">"+b("fwd", ic("send"), "Weiterleiten", "chfv-i")+b("karte", ic("map"), "Auf der Karte zeigen", "chfv-i", "chFvKarte")+b("stern", ic("star"), "Mit Stern markieren", "chfv-i", "chFvStern")+"</div>"+
      b("weg", ic("del"), "Löschen", "chfv-k del")+"</div></div>"; }
// Kopf, Stern, Karte und Vorschauleiste an das gezeigte Foto anpassen
function chFvUpd(){ var x = chFvCur(), el = $("chPhView"); if(!x || !el) return;
  var w = $("chFvWer"); if(w){ w.querySelector("b").textContent = chFvWer(x.m); w.querySelector("small").textContent = chFvZeit(x.m.at); }
  var st = !!chFvStars()[x.m.id], sb = $("chFvStern"); if(sb){ sb.classList.toggle("on", st); sb.setAttribute("aria-label", st ? "Stern entfernen" : "Mit Stern markieren"); sb.setAttribute("aria-pressed", st); sb.innerHTML = ic("star", "", st ? "currentColor" : ""); }
  var kb = $("chFvKarte"); if(kb) kb.disabled = !x.ort;
  var me = acct.user && acct.user.uid; el.querySelectorAll(".chfv-rx[data-e]").forEach(function(r){ r.classList.toggle("on", (x.m.rx || {})[me]===r.getAttribute("data-e")); });
  var lst = $("chFvLeiste"); if(lst){ var on = null; lst.querySelectorAll(".chfv-th").forEach(function(t){ var a = t.getAttribute("data-k")===x.key; t.classList.toggle("on", a); if(a) on = t; });
    if(on){ var r = on.getBoundingClientRect(), lr = lst.getBoundingClientRect(), l = lst.scrollLeft + r.left - lr.left + 29 - lst.clientWidth / 2;   // 29 = halbe Breite des gewählten (58 px, Übergang läuft noch)
      try { lst.scrollTo({left:Math.max(0, l), behavior:reduceMotion || !lst.__ok ? "auto" : "smooth"}); } catch(e){ lst.scrollLeft = l; } lst.__ok = 1; } } }
function chFvLeisten(){ var el = $("chPhView"); if(el) el.classList.toggle("fvaus"); }
function chFvZu(){ var el = $("chPhView"); document.body.classList.remove("chfv-on"); closeJpMore(); if(!el || el.hidden) return;
  if(window.pvZoomReset) window.pvZoomReset(); el.hidden = true; el.innerHTML = ""; el.style.transform = ""; el.style.opacity = ""; el.classList.remove("fv", "fvaus"); CHGAL = null; }
// erst schließen, dann im Chat weiter (Antworten, Zur Nachricht …)
function chFvDann(fn){ chFvZu(); setTimeout(fn, 40); }
function chFvKlick(e){ var t = e.target.closest && e.target.closest("[data-fv]"); if(!t || t.disabled) return; var k = t.getAttribute("data-fv"), x = chFvCur(); if(!x && k!=="zu") return;
  switch(k){
    case "zu": chFvSprung(); chFvZu(); break;
    case "mehr": jpPopover("chfv", t, "<button type=\"button\" data-act=\"chfvm\" data-v=\"medien\" role=\"menuitem\"><span class=\"ai\">"+ic("camera")+"</span><span>Alle Medien</span></button>"+
        "<button type=\"button\" data-act=\"chfvm\" data-v=\"nachricht\" role=\"menuitem\"><span class=\"ai\">"+ic("reply")+"</span><span>Zur Nachricht</span></button>"+
        "<button type=\"button\" data-act=\"chfvm\" data-v=\"karte\" role=\"menuitem\""+(x.ort ? "" : " disabled")+"><span class=\"ai\">"+ic("map")+"</span><span>Auf Karte zeigen</span></button>", "more"); break;
    case "antw": chFvDann(function(){ chReSet(x.m.id); }); break;
    case "rx": chReact(x.m.id, t.getAttribute("data-e")); chFvUpd(); break;
    case "rxmehr": jpPopover("chfv", t, "<div class=\"chfv-emo\">"+CHRX.concat(CHRX2).map(function(e){ return "<button type=\"button\" data-act=\"chfvrx\" data-e=\""+e+"\" aria-label=\""+e+"\">"+e+"</button>"; }).join("")+"</div>", "rx"); break;
    case "th": var j = CHGAL.list.indexOf(t.getAttribute("data-k")); if(j > -1 && j!==CHGAL.i){ if(window.pvZoomReset) window.pvZoomReset(); CHGAL.i = j; chGalShow(); } break;
    case "teilen": chFvTeilen(); break;
    case "fwd": chFvFwd(); break;
    case "karte": chFvKarte(x); break;
    case "stern": chFvStern(x.m.id); break;
    case "weg": chDelAsk([x.m.id], chFvZu); break;   // gleiche Rückfrage wie im Chat (08m-chat-auswahl.js)
  } }
function chFvMenu(v){ var x = chFvCur(); closeJpMore(); if(!x) return;
  if(v==="medien") chFvDann(function(){ chiOpen(); chiGo("shared", "ph"); });
  else if(v==="nachricht") chFvDann(function(){ chReJump(x.m.id); });
  else if(v==="karte") chFvKarte(x); }
function chFvKarte(x){ if(!x || !x.ort) return; var n = "Foto von "+(x.m.from===acct.user.uid ? "dir" : chName(x.m.from));
  chFvDann(function(){ chShowPl({n:n, c:"sight", la:x.ort.la, lo:x.ort.lo, addr:""}); }); }
function chFvStern(mid){ var cid = chOpen, an = !chFvStars(cid)[mid], o = {}; if(!cid) return;
  o[mid] = an ? true : window.firebase.firestore.FieldValue.delete();
  cfgSet(cid, {star:o}).catch(function(){ toast("Stern nicht gespeichert", false); });
  chFvUpd(); chiUpd(); toast(an ? "Mit Stern markiert" : "Stern entfernt", false); }
/* ---------- Foto holen (Daten-URL) und als Datei ---------- */
function chFvDaten(x){ return CHALF[x.key] ? Promise.resolve(CHALF[x.key]) : chAlGet(x.key).then(function(d){ return d || x.it.th; }); }
function chFvDatei(x){ return chFvDaten(x).then(function(d){ if(!d) throw new Error("Foto"); return new File([d2blob(d)], "jovamo-foto.jpg", {type:"image/jpeg"}); }); }
/* ---------- Weiterleiten: ein einzelnes Foto an einen Freund (Ort nur bei eigenen Fotos mit) ---------- */
var CHFVW = null;
function chFvFwd(x){ x = x || chFvCur(); if(!x) return; if(!FR.friends.length){ toast("Werdet zuerst Freunde (Freundschaftsanfrage)", false); return; }
  CHFVW = x; var cp = $("catPop"); cp.innerHTML = "<div class=\"pop-card ask-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Weiterleiten\"><div class=\"pop-head\"><h4>Weiterleiten an</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    frSearchHTML("fwd", FR.friends.filter(function(f){ return f.uid; }).map(function(f){ return {uid:f.uid, name:chName(f.uid), email:f.email}; }), "chfvfwdto", "", null, true)+"</div>";
  cp.hidden = false; }
function chFvFwdTo(u){ var x = CHFVW; CHFVW = null; closeCatPop(); if(!x || !u || !fbDb || !acct.user) return;
  var me = acct.user.uid, cid = chId(me, u), id = uid("al"), it = {id:id, th:x.it.th, w:x.it.w, h:x.it.h}, now = Date.now();
  if(x.ort && x.m.from===me){ it.la = x.ort.la; it.lo = x.ort.lo; }
  chFvDaten(x).then(function(d){ if(!d) throw new Error("Foto nicht verfügbar"); CHALF["ca:"+cid+":"+id] = d;
    var viaFs = function(){ delete it.st; return fbDb.collection("chats").doc(cid).collection("msgs").doc(id).set({from:me, img:d}); };
    return (spOn() ? spPut("chats/"+cid+"/img/"+id, d2blob(d), {contentType:"image/jpeg", customMetadata:{by:me}}).then(function(){ it.st = 1; }, viaFs) : viaFs()); })
  .then(function(){ now = Date.now(); var names = {}; names[me] = (PROF && PROF.name) || ""; names[u] = chName(u); var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
    b.set(cref, {members:[me, u].sort(), names:names, at:now, last:{t:"", from:me, at:now, place:"Foto", ph:true}}, {merge:true});
    b.set(cref.collection("msgs").doc(), {from:me, t:"", at:now, fwd:true, al:[it]}); return b.commit(); })
  .then(function(){ toast("An "+chName(u)+" weitergeleitet", false); }, function(e){ toast("Weiterleiten fehlgeschlagen"+(e && e.message ? ": "+e.message : ""), false); }); }
/* ---------- Teilen-Bereich (von unten, Design wie WhatsApp) ---------- */
function chFvTeilen(){ var x = chFvCur(); if(!x) return; CHFVT = {x:x, schritt:"", tid:""}; chFvTRender(); $("catPop").hidden = false; }
function chFvTRender(){ var T0 = CHFVT; if(!T0) return; var x = T0.x, cp = $("catPop"), ort = x.ort, body = "";
  var kach = function(v, icn, lbl){ return "<button type=\"button\" class=\"chfv-ka\" data-act=\"chfvt\" data-v=\""+v+"\"><span>"+ic(icn)+"</span>"+lbl+"</button>"; };
  var zeile = function(v, icn, lbl, aus, sub){ return "<button type=\"button\" class=\"chi-row\" data-act=\"chfvt\" data-v=\""+v+"\""+(aus ? " disabled" : "")+"><span class=\"chi-ri\">"+ic(icn)+"</span><span class=\"chi-rt\">"+lbl+(sub ? "<small>"+sub+"</small>" : "")+"</span></button>"; };
  var zur = "<button type=\"button\" class=\"chfv-tz\" data-act=\"chfvt\" data-v=\"zurueck\" aria-label=\"Zurück\">"+ic("back")+"</button>";
  if(!T0.schritt){
    body = "<div class=\"chfv-kas\">"+kach("speichern", "download", "Speichern")+kach("teilen", "share", "Teilen")+kach("fwd", "send", "Weiterleiten")+"</div>"+
      "<div class=\"chi-isl\">"+zeile("story", "plus", "Als Story posten")+"</div>"+
      "<div class=\"chi-isl\">"+zeile("kopieren", "copy", "Kopieren")+zeile("sticker", "sticker", "Sticker erstellen", true, "noch nicht verfügbar")+"</div>"+
      "<div class=\"chi-isl\">"+zeile("reise", "trip", "Zur Reise hinzufügen", false, ort ? "Neuer Fotospot am Aufnahmeort" : "Neuer Fotospot")+zeile("ort", "pin", "Zu Ort hinzufügen")+
        zeile("titel", "camera", "Als Titelbild der Reise")+zeile("ziel", "save", "Ort als Ziel übernehmen", !ort, ort ? "" : "Das Foto hat keinen Aufnahmeort")+"</div>";
  } else if(T0.schritt==="ort" && T0.tid){ var t = S.trips[T0.tid] || {places:{}}, ps = Object.keys(t.places || {}).map(function(k){ return t.places[k]; }).filter(function(p){ return p && !p.of && p.n && p.k!=="hotel"; });
    if(ort) ps.sort(function(a, b){ return (hasLoc(a) ? dist(a, ort) : 1e9) - (hasLoc(b) ? dist(b, ort) : 1e9); }); else ps.sort(function(a, b){ return String(a.n).localeCompare(String(b.n), "de"); });
    body = "<div class=\"chfv-tk\">"+zur+"<b>Ort in „"+esc(t.name || "Reise")+"“</b></div><div class=\"chi-isl\">"+(ps.length ? ps.slice(0, 80).map(function(p){
      return "<button type=\"button\" class=\"chi-row\" data-act=\"chfvtort\" data-v=\""+esc(p.id)+"\"><span class=\"cic\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"chi-rt\">"+esc(p.n)+(ort && hasLoc(p) ? "<small>"+esc(fmtDist(dist(p, ort)))+"</small>" : "")+"</span></button>"; }).join("") : "<p class=\"note\">Diese Reise hat noch keine Orte.</p>")+"</div>";
  } else { var ids = hlMine().sort(function(a, b){ return String((S.trips[b] || {}).start || "").localeCompare(String((S.trips[a] || {}).start || "")); });
    body = "<div class=\"chfv-tk\">"+zur+"<b>"+({reise:"Zur Reise hinzufügen", ort:"Zu Ort hinzufügen", titel:"Als Titelbild der Reise"})[T0.schritt]+"</b></div><div class=\"chi-isl\">"+(ids.length ? ids.map(function(id){ var t = S.trips[id];
      return "<button type=\"button\" class=\"chi-row\" data-act=\"chfvtreise\" data-v=\""+esc(id)+"\"><span class=\"chi-ri\">"+ic("trip")+"</span><span class=\"chi-rt\">"+esc(t.name || "Reise")+"<small>"+esc(rangeLabel(t.start, t.end) || "")+"</small></span></button>"; }).join("") : "<p class=\"note\">Du hast noch keine eigene Reise.</p>")+"</div>"; }
  cp.innerHTML = "<div class=\"pop-card chfv-tl\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Foto teilen\"><div class=\"pop-head chfv-th0\"><img src=\""+(CHALF[x.key] || x.it.th)+"\" alt=\"\"><span><b>"+esc(chFvWer(x.m))+"</b><small>"+esc(chFvZeit(x.m.at))+"</small></span>"+
    "<button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+body+"</div>"; }
function chFvTAkt(v){ var T0 = CHFVT; if(!T0) return; var x = T0.x;
  if(v==="zurueck"){ T0.schritt = T0.schritt==="ort" && T0.tid ? "ort" : ""; if(T0.schritt==="ort") T0.tid = ""; chFvTRender(); return; }
  if(v==="reise" || v==="ort" || v==="titel"){ T0.schritt = v; T0.tid = ""; chFvTRender(); return; }
  if(v==="fwd"){ closeCatPop(); CHFVT = null; chFvFwd(x); return; }
  if(v==="speichern"){ chFvDaten(x).then(function(d){ if(!d) throw 0; var a = document.createElement("a"); a.href = d; a.download = "jovamo-foto.jpg"; document.body.appendChild(a); a.click(); a.remove(); }).catch(function(){ toast("Foto nicht verfügbar", false); }); return; }
  if(v==="teilen"){ chFvDatei(x).then(function(f){ if(navigator.canShare && navigator.canShare({files:[f]})) return navigator.share({files:[f]}); throw new Error("x"); })
      .catch(function(e){ if(e && e.name==="AbortError") return; toast("Teilen ist in diesem Browser nicht möglich – nutze „Speichern“", false); }); return; }
  if(v==="kopieren"){ chFvKopieren(x); return; }
  if(v==="story"){ closeCatPop(); CHFVT = null; chFvDatei(x).then(function(f){ chFvZu(); closeChPage(); stNew(); stFile(f); }, function(){ toast("Foto nicht verfügbar", false); }); return; }
  if(v==="ziel"){ if(!x.ort) return; closeCatPop(); CHFVT = null; var p = {la:x.ort.la, lo:x.ort.lo}, nb = nbOf(p); merken({n:"Fotoort"+(nb ? " "+nb : ""), c:"sight", la:x.ort.la, lo:x.ort.lo, addr:""}); return; } }
// Bild als PNG in die Zwischenablage (Safari verlangt das Versprechen innerhalb des Tipps)
function chFvKopieren(x){ var png = chFvDaten(x).then(function(d){ return new Promise(function(res, rej){ var im = new Image(); im.onload = function(){ var c = document.createElement("canvas"); c.width = im.naturalWidth; c.height = im.naturalHeight; c.getContext("2d").drawImage(im, 0, 0); c.toBlob(function(b){ if(b) res(b); else rej(); }, "image/png"); }; im.onerror = rej; im.src = d; }); });
  try { if(!window.ClipboardItem || !navigator.clipboard || !navigator.clipboard.write) throw 0;
    navigator.clipboard.write([new ClipboardItem({"image/png":png})]).then(function(){ toast("Foto kopiert", false); }, function(){ toast("Kopieren nicht möglich", false); });
  } catch(e){ toast("Kopieren ist in diesem Browser nicht möglich", false); } }
// Reise gewählt: Zur Reise (Fotospot) · Als Titelbild (Fotospot, dann Titelbild) · Zu Ort (erst Ort wählen)
function chFvTReise(tid){ var T0 = CHFVT; if(!T0 || !S.trips[tid]) return; if(T0.schritt==="ort"){ T0.tid = tid; chFvTRender(); return; }
  chFvInReise(tid, "", T0.schritt==="titel"); }
function chFvTOrt(pid){ var T0 = CHFVT; if(!T0 || !T0.tid) return; chFvInReise(T0.tid, pid, false); }
function chFvInReise(tid, pid, titel){ var T0 = CHFVT, x = T0 && T0.x; if(!x) return; CHFVT = null; closeCatPop();
  chFvDatei(x).then(function(f){ chFvZu(); closeChPage();
    if(tid!==S.cur){ grpSel = ""; S.cur = tid; save(); tdraft = null; activeList = "open"; catFilter = {}; nbSel = {}; applyNb(); dirty(); pickDefaultDay(); renderAll(); }
    var tg = pid && P(pid) ? {pid:pid} : camTarget(x.ort, true, new Date(x.m.at || Date.now()));
    return addPhotos(tg.pid, [f]).then(function(ids){ if(!ids || !ids.length) return;
      if(titel) coverSave(tid, {ph:ids[0]});
      var dk = dayOf(tg.pid), p = P(tg.pid); if(dk) cur = dk; tab = dk ? "day" : "wish"; renderAll(); select(tg.pid); if(hasLoc(p)) revealPoint(p, 16, true);
      if(titel) toast("Titelbild der Reise gesetzt", false); }); }, function(){ toast("Foto nicht verfügbar", false); }); }
/* ---------- Chat-Info › Markierte Nachrichten ---------- */
function chiStarList(){ var s = chFvStars(CHI && CHI.cid); return chiMsgs().filter(function(m){ return s[m.id]; }).reverse(); }
function chiStarHTML(){ var L = chiStarList();
  return "<div class=\"chi-stick\">"+chiSubHead("Markierte Nachrichten")+"</div>"+(L.length ? "<div class=\"chi-isl\">"+L.map(function(m){ var th = m.al && m.al[0] ? (CHALF["ca:"+CHI.cid+":"+m.al[0].id] || m.al[0].th) : "";
    return "<div class=\"chi-row chi-star\"><button type=\"button\" class=\"chi-stg\" data-act=\"chijump\" data-k=\""+esc(m.id)+"\">"+(th ? "<img class=\"chi-stth\" src=\""+th+"\" alt=\"\">" : "<span class=\"chi-ri\">"+ic("comment")+"</span>")+
      "<span class=\"chi-rt\">"+esc(chFvWer(m))+"<small>"+esc(chReText(m)+" · "+chTime(m.at))+"</small></span></button>"+
      "<button type=\"button\" class=\"chi-stx\" data-act=\"chistarx\" data-k=\""+esc(m.id)+"\" aria-label=\"Stern entfernen\">"+ic("star", "", "currentColor")+"</button></div>"; }).join("")+"</div>"
    : chiEmpty("Noch keine markierten Nachrichten. Tippe in einem Foto auf den Stern, um es hier wiederzufinden.")); }
