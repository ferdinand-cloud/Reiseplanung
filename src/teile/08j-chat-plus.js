/* ---------- Plus im Chat: Panel von unten wie WhatsApp (Ferdinand 09.12.2026, Entwürfe chat-plus-panel/final2-*.png) ----------
   Plus links neben dem Nachrichtenfeld → die Tastatur geht zu, ein abgerundetes Glas-Panel schiebt sich von unten hoch, Tippen außerhalb schließt.
   Drei Stufen: (1) Optionen als 4×2-Raster + darunter randlos die Vorschau (Fotos oder zuletzt gewählter Reiter), Nachrichtenfeld direkt
   über dem Panel; (2) hochgezogen bis ~40 % der Höhe: Optionen weichen einer Kopfzeile (Umschalter Fotos | Orte, × rechts), das Panel
   legt sich über das Nachrichtenfeld, noch kein Scrollen; (3) bis unter die Statusleiste, jetzt scrollbar, bei Orte mit Suche.
   Fotos = neueste Fotos aus den eigenen Yovamo-Reisen (die Mediathek darf eine Web-App nicht lesen), Orte = zuletzt angesehen + Gemerkt.
   Ein Tipp schickt Foto bzw. Ort sofort. Bewegung nach docs/BEWEGUNG.md: nur transform, 1050 px/s mit Apple-Kurve, Ziehen folgt dem Finger,
   Wisch-Schwelle wischGo. Das Nachrichtenfeld gleitet über chSetH (FLIP) auf das Panel, wie bei der Tastatur. */
var CX = {on:false, st:0, tab:"ph", q:"", h:[0, 0, 0, 0], y:0, drag:null, t:0, gap:8, oh:0, pr:0};   // gap = Abstand zum Rand links/rechts/unten (wie WhatsApp)
var CXIC = {
  ph:"<rect x=\"3\" y=\"4\" width=\"14\" height=\"12\" rx=\"2.2\"/><circle cx=\"7.4\" cy=\"8.2\" r=\"1.4\"/><path d=\"M3.5 14.2l4-3.6 3 2.6 2.4-2 3.6 3\"/>",
  live:"<circle cx=\"10\" cy=\"10\" r=\"1.6\"/><path d=\"M6.6 6.6a4.8 4.8 0 0 0 0 6.8M13.4 6.6a4.8 4.8 0 0 1 0 6.8M4.2 4.2a8.2 8.2 0 0 0 0 11.6M15.8 4.2a8.2 8.2 0 0 1 0 11.6\"/>",
  doc:"<path d=\"M5.5 2.8h6l3.5 3.6v10.2a.9.9 0 0 1-.9.9H5.5a.9.9 0 0 1-.9-.9V3.7a.9.9 0 0 1 .9-.9z\"/><path d=\"M11.4 2.9v3.7h3.5M7.5 10.5h5M7.5 13.5h5\"/>",
  contact:"<circle cx=\"10\" cy=\"10\" r=\"7.2\"/><circle cx=\"10\" cy=\"8.4\" r=\"2.4\"/><path d=\"M5.4 15.3c1-2 2.7-3 4.6-3s3.6 1 4.6 3\"/>"
};
function cxIc(k){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+(CXIC[k] || IC[k] || "")+"</svg>"; }
var CXOPT = [["ph", "Fotos", "ph"], ["cam", "Kamera", "camera"], ["pl", "Ort teilen", "pin"], ["live", "Live-Standort", "live"],
  ["poll", "Abstimmung", "poll"], ["trip", "Reise teilen", "trip"], ["contact", "Kontakt", "contact"], ["doc", "Dokument", "doc"]];
function cxEls(){ var p = $("chPlus"); if(p) return p;
  var d = document.createElement("div"); d.id = "cpDim"; d.className = "cp-dim"; d.hidden = true; document.body.appendChild(d);
  p = document.createElement("div"); p.id = "chPlus"; p.className = "cp"; p.hidden = true; p.setAttribute("role", "dialog"); p.setAttribute("aria-label", "Anhängen");
  p.innerHTML = "<div class=\"cp-grip\" aria-hidden=\"true\"></div>"+
    "<div class=\"cp-opts\" id=\"cpOpts\">"+CXOPT.map(function(o){ return "<button type=\"button\" class=\"cp-o\" data-cp=\""+o[0]+"\"><span class=\"cp-oc\">"+cxIc(o[2])+"</span><span class=\"cp-ot\">"+o[1]+"</span></button>"; }).join("")+"</div>"+
    "<div class=\"cp-head\" id=\"cpHead\"><div class=\"cp-seg\" role=\"tablist\"><button type=\"button\" role=\"tab\" data-cp=\"tab-ph\">Fotos</button><button type=\"button\" role=\"tab\" data-cp=\"tab-pl\">Orte</button><i aria-hidden=\"true\"></i></div>"+
      "<b class=\"cp-ttl\" id=\"cpTtl\">Reise teilen</b><button type=\"button\" class=\"cp-x\" data-cp=\"x\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"cp-body\" id=\"cpBody\"></div><input type=\"file\" id=\"cpCam\" accept=\"image/*\" capture=\"environment\" hidden><input type=\"file\" id=\"cpDoc\" accept=\"application/pdf,.pdf\" hidden>";
  // fester Rahmen (Abstand zum Rand wie WhatsApp, unten abgerundet): schneidet das Panel unten ab, das Panel gleitet darin nur per transform
  var cl = document.createElement("div"); cl.id = "cpClip"; cl.className = "cp-clip"; cl.appendChild(p); document.body.appendChild(cl);
  p.addEventListener("click", cxClick); d.addEventListener("click", cxDimTap);
  p.addEventListener("touchstart", cxTs, {passive:true}); p.addEventListener("touchmove", cxTm, {passive:false}); p.addEventListener("touchend", cxTe); p.addEventListener("touchcancel", cxTe);
  p.addEventListener("input", function(e){ if(e.target && e.target.id==="cpQ"){ CX.q = e.target.value; cxList(); } if(e.target && e.target.id==="cpCq"){ CX.cq = e.target.value; cxCtList(); } });
  p.addEventListener("focusin", function(e){ if(e.target && e.target.id==="cpCq" && CX.on && CX.st < 3) cxSet(3); });   // Suche mit Tastatur: ganz hoch, damit nichts verdeckt ist
  $("cpDoc").addEventListener("change", function(e){ var f = (e.target.files || [])[0]; e.target.value = ""; if(f){ cxClose(); cxDocSend(f); } });
  $("cpCam").addEventListener("change", function(e){ var fs = [].slice.call(e.target.files || []); e.target.value = ""; if(fs.length){ cxClose(); chAlPick(fs); } });
  return p; }
// Höhen der Stufen: 1 = Optionen + gut eine Reihe Vorschau, 2 = ab ~40 % der Bildschirmhöhe, 3 = bis unter die Statusleiste
function cxMeasure(){ var p = cxEls(), H = innerHeight, o = $("cpOpts"), sat = parseFloat(getComputedStyle(p).getPropertyValue("--cpsat")) || 0;
  var oh = o.offsetTop + o.offsetHeight, row = Math.round(p.clientWidth / 4);
  p.style.setProperty("--cpot", oh+"px"); CX.oh = oh; var g = CX.gap; CX.h = [0, Math.min(Math.round(oh + row * 1.45), H - 160 - g), Math.round(H * 0.6) - g, Math.round(H - sat - g)];
  p.style.height = CX.h[3]+"px"; }
function cxY(st){ return st ? CX.h[3] - CX.h[st] : CX.h[3] + CX.gap + 24; }   // Verschiebung des Panels nach unten (Panel ist immer so hoch wie Stufe 3)
// Öffnen/Schließen per Plus wie die Tastatur (Ferdinand 10.12.2026: „so erscheinen wie die Tastatur“): CHKBT (500 ms) mit der Tastaturkurve
var CXKB = "var(--kbease,cubic-bezier(.38,.7,.125,1))";
function cxPut(y, dur, ease){ var p = $("chPlus"); CX.y = y; p.style.transition = dur ? "transform "+dur+"ms "+(ease || EASE.sheet) : "none"; p.style.transform = "translate3d(0,"+y.toFixed(1)+"px,0)"; }
function cxDur(dist){ return Math.round(Math.max(180, Math.min(1400, Math.abs(dist) / 1050 * 1000))); }
function cxDimSet(st){ var d = $("cpDim"); if(d.hidden){ d.hidden = false; d.style.transition = "none"; d.style.opacity = String(CX.pr); } d.classList.toggle("dk", st >= 2); }
// Übergang Stufe 1 ⇄ 2 als Fortschritt pr (0 = Optionen, 1 = Kopfzeile): Optionen blenden aus, Kopfzeile ein, der Inhalt rückt per transform
// von unter den Optionen (--cpot) an die Kopfzeile (60 px). Beim Ziehen folgt pr dem Finger (keine Übergänge), sonst gleitet es mit dem Panel.
// (Vorher sprang der Aufbau erst beim Loslassen um – Ferdinand 09.12.2026: „hakelig beim Ziehen zwischen Stufe 1 und 2“.)
function cxPr(pr, dur){ var p = $("chPlus"), b = $("cpBody"), o = $("cpOpts"), hd = $("cpHead"), gr = p.querySelector(".cp-grip"), d = $("cpDim");
  pr = Math.max(0, Math.min(1, pr)); CX.pr = pr;
  var tr = dur ? "transform "+dur+"ms "+EASE.sheet+",opacity "+Math.min(dur, 260)+"ms ease" : "none", oo = String(Math.max(0, 1 - pr * 1.8)), ho = String(Math.max(0, (pr - .45) / .55));
  [b, o, hd, gr].forEach(function(e){ e.style.transition = tr; });
  b.style.transform = "translate3d(0,"+((1 - pr) * Math.max(0, CX.oh - 60)).toFixed(1)+"px,0)"; o.style.opacity = oo; gr.style.opacity = oo; hd.style.opacity = ho;
  if(d && !d.hidden){ d.style.transition = dur ? "opacity "+Math.max(dur, 200)+"ms ease" : "none"; d.style.opacity = String(pr); } }
function cxPrAt(y){ var h = CX.h, cur = h[3] - y; return (cur - h[1]) / Math.max(1, h[2] - h[1]); }
function cxLayout(st, dur){ var p = $("chPlus");
  p.classList.toggle("up", st >= 2); p.classList.toggle("st3", st===3);
  if(CX.tab==="pl" && !!$("cpQ")!==(st===3)) cxFill();
  cxPr(st >= 2 ? 1 : 0, reduceMotion ? 0 : dur); }
function cxSet(st, opt){ opt = opt || {}; var p = cxEls();
  if(opt.tab) CX.tab = opt.tab;
  if(!st){ cxClose(); return; }
  var from = CX.on ? CX.y : cxY(0), to = cxY(st), dur = opt.now ? 0 : cxDur(to - from);
  CX.st = st; if(opt.tab && opt.tab!==CX.ftab) cxFill(); cxLayout(st, dur);
  cxPut(to, dur); cxDimSet(st);
  if(st===3) $("cpBody").scrollTop = 0; }
function cxOpen(){ if(CX.on || !(chOpen || chNewOn)) return; var p = cxEls(), el = $("chView");
  if(chDraft && chDraft.al){ toast("Erst die gewählten Fotos schicken oder entfernen", false); return; }
  CX.q = ""; CX.tab = CX.tab==="pl" ? "pl" : "ph"; p.classList.remove("up", "st3"); cxFill(); p.hidden = false; cxMeasure(); cxPr(0, 0);
  var typ = chTyping(); CX.on = true; CX.st = 1; document.body.classList.add("cp-on");
  // Fährt wie die Tastatur hoch (CHKBT, --kbease). Tastatur offen: sie fährt zuerst runter, ist sie halb weg (CHKBT/2), startet das Panel
  // (Ferdinand 10.12.2026: „wenn die Tastatur zur Hälfte weg ist, fährt das + Menü los“, dann „ca. 30 % früher“ → 175 ms)
  cxPut(cxY(0), 0); void p.offsetWidth; clearTimeout(CX.kt);
  if(!typ || reduceMotion) cxPut(cxY(1), reduceMotion ? 0 : CHKBT, CXKB);
  else CX.kt = setTimeout(function(){ if(CX.on && CX.st===1 && !CX.drag) cxPut(cxY(1), CHKBT, CXKB); }, Math.round(CHKBT * 0.35));
  cxDimSet(1); var bt = el.querySelector(".ch-att"); if(bt){ bt.classList.add("on"); bt.setAttribute("aria-expanded", "true"); }
  if(typ){ try { document.activeElement.blur(); } catch(e){} }   // chVV fährt das Nachrichtenfeld beim Schließen der Tastatur aufs Panel (cpCompH)
  else cxComp(true, CHKBT, CXKB); }
// Nachrichtenfeld direkt über dem Panel (Stufe 1) bzw. zurück nach unten – gleitet per FLIP (chSetH), Höhe einmal gesetzt
function cxCompH(){ var el = $("chView"); return el.clientHeight - CX.h[1] - CX.gap; }
function cxComp(on, dur, ease){ var el = $("chView"); if(!el || !el.querySelector(".ch-conv")) return;
  if(on){ chSetH(el, cxCompH(), dur, null, function(){ el.classList.add("kbt"); el.style.setProperty("--cht", "0px"); }, ease || EASE.sheet); return; }
  if(!el.classList.contains("kbt") || CHKB.on) return;
  chSetH(el, el.clientHeight - chSafeB(), dur, function(){ if(CX.on || CHKB.on) return; el.classList.remove("kbt"); el.style.removeProperty("--chh"); el.style.removeProperty("--cht"); CHKB.cur = 0; }, null, ease || EASE.sheet); }
function cxClose(now, fling){ if(!CX.on) return; clearTimeout(CX.kt); var p = $("chPlus"), d = $("cpDim"), kb = !fling && CX.st===1, dur = now || reduceMotion ? 0 : kb ? CHKBT : cxDur(cxY(0) - CX.y);
  CX.on = false; CX.st = 0; CX.drag = null; document.body.classList.remove("cp-on"); d.hidden = true; d.classList.remove("dk"); d.style.opacity = "0";
  var bt = document.querySelector("#chView .ch-att"); if(bt){ bt.classList.remove("on"); bt.setAttribute("aria-expanded", "false"); }
  var ae = document.activeElement; if(ae && p.contains(ae)) try { ae.blur(); } catch(e){}
  cxPut(cxY(0), dur, kb ? CXKB : null); clearTimeout(CX.t); CX.t = setTimeout(function(){ if(!CX.on){ p.hidden = true; p.classList.remove("up", "st3"); } }, dur + 40);
  cxComp(false, kb ? CHKBT : Math.max(180, cxDur(CX.h[1])), kb ? CXKB : null); }
// Tipp außerhalb: schließt nur das Panel; Tipp aufs Nachrichtenfeld öffnet gleich die Tastatur (Stufe 1, das Feld ist sichtbar)
function cxDimTap(e){ var i = $("chIn"), r = i && i.getBoundingClientRect(), inF = CX.st===1 && r && e.clientY >= r.top - 6 && e.clientY <= r.bottom + 6 && e.clientX >= r.left && e.clientX <= r.right;
  e.stopPropagation(); cxClose(); if(inF) try { i.focus({preventScroll:true}); } catch(x){} }
/* ---------- Inhalt ---------- */
function cxFill(){ var p = $("chPlus"); if(!p) return;
  p.querySelectorAll(".cp-seg [role=tab]").forEach(function(b){ b.setAttribute("aria-selected", String(b.getAttribute("data-cp")==="tab-"+CX.tab)); });
  p.classList.toggle("tpl", CX.tab==="pl"); p.classList.toggle("ttr", CX.tab==="tr" || CX.tab==="ct"); $("cpTtl").textContent = CX.tab==="ct" ? "Kontakt teilen" : "Reise teilen";
  if(CX.tab==="tr"){ $("cpBody").innerHTML = cxTripsHTML(); CX.ftab = "tr"; cxThumbs(); return; }
  if(CX.tab==="ct"){ $("cpBody").innerHTML = cxCtBox(); CX.ftab = "ct"; cxCtList(); return; }
  $("cpBody").innerHTML = CX.tab==="pl" ? (p.classList.contains("st3") ? "<div class=\"cp-q\"><span class=\"gs-box\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" id=\"cpQ\" placeholder=\"Orte in deinen Reisen suchen\" autocomplete=\"off\" value=\""+esc(CX.q)+"\"></span></div>" : "")+"<div id=\"cpList\"></div>" : cxPhotosHTML();
  CX.ftab = CX.tab; if(CX.tab==="pl") cxList(); else cxThumbs(); }
// Fotos: nur laden, was im Panel sichtbar ist (bzw. gleich darunter), und erst nach dem Hochfahren; dekodiert wird abseits des
// Hauptfadens (decoding=async). Vorher: alle 160 Fotos sofort und bei jedem Stufenwechsel neu → Panel hakelig (Ferdinand 09.12.2026)
var cxIO = null;
function cxImg(im){ var id = im.getAttribute("data-cvth"); if(CVTH[id]){ im.src = CVTH[id]; return; }
  phGet(id).then(function(d){ if(d && im.isConnected) im.src = d; else if(im.isConnected) im.classList.add("missing"); }); }
function cxThumbs(){ var b = $("cpBody"); if(!b) return; if(cxIO) cxIO.disconnect();
  var imgs = b.querySelectorAll("img[data-cvth]");
  var go = function(){ if(!("IntersectionObserver" in window)){ imgs.forEach(cxImg); return; }
    cxIO = new IntersectionObserver(function(es){ es.forEach(function(e){ if(e.isIntersecting && !e.target.getAttribute("src")){ cxImg(e.target); cxIO.unobserve(e.target); } }); }, {root:b, rootMargin:"0px 0px 160px 0px"});
    imgs.forEach(function(im){ if(!im.getAttribute("src")) cxIO.observe(im); }); };
  clearTimeout(CX.tt); CX.tt = setTimeout(go, CX.on ? 60 : 420); }
// neueste Fotos aller eigenen Reisen (Foto-IDs tragen ihre Entstehungszeit: "ph" + Date.now() zur Basis 36); private Fotos/Orte nie anbieten
function cxPhotos(){ var L = [];
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || isViewerOf(tid)) return; var ps = t.photos || {};
    Object.keys(ps).forEach(function(pid){ var p = t.places && t.places[pid]; if(!p || (t.privP||{})[pid]) return;
      (ps[pid]||[]).forEach(function(ph){ if((t.privPh||{})[ph]) return; var at = parseInt(String(ph).slice(2, 10), 36) || 0; L.push({tid:tid, pid:pid, ph:ph, at:at}); }); }); });
  return L.sort(function(a, b){ return b.at - a.at; }).slice(0, 120); }
function cxPhotosHTML(){ var L = cxPhotos();
  if(!L.length) return "<p class=\"note cp-none\">Noch keine Fotos in deinen Reisen. Neue Fotos nimmst du mit der Kamera auf.</p>";
  return "<div class=\"cp-grid\">"+L.map(function(x){ return "<button type=\"button\" class=\"cp-ph\" data-cp=\"sendph\" data-trip=\""+esc(x.tid)+"\" data-ph=\""+esc(x.ph)+"\" aria-label=\"Foto schicken\"><img data-cvth=\""+esc(x.ph)+"\" alt=\"\" decoding=\"async\"></button>"; }).join("")+"</div>"; }
// zuletzt angesehene Orte (nur auf diesem Gerät): Ortskarte oder Ort-Detail geöffnet → vorne in die Liste
function cxSeen(tid, pid){ if(!tid || !pid) return; try { var L = JSON.parse(localStorage.getItem("rp-plseen") || "[]").filter(function(x){ return !(x.t===tid && x.p===pid); });
  L.unshift({t:tid, p:pid}); localStorage.setItem("rp-plseen", JSON.stringify(L.slice(0, 30))); } catch(e){} }
function cxOkP(tid, pid){ var t = S.trips[tid], p = t && t.places && t.places[pid]; return !!(p && !p.of && p.k!=="hotel" && p.k!=="slot" && hasLoc(p) && !(t.privP||{})[pid]) && p; }
function cxRow(tid, pid, gem){ var t = S.trips[tid], p = t.places[pid], phs = ((t.photos||{})[pid]||[]).filter(function(x){ return !(t.privPh||{})[x]; });
  return "<button type=\"button\" class=\"cp-pl\" data-cp=\"sendpl\" data-trip=\""+esc(tid)+"\" data-pid=\""+esc(pid)+"\">"+
    (phs.length ? "<span class=\"cp-pt\"><img data-ph=\""+esc(phs[phs.length-1])+"\" alt=\"\"></span>" : "<span class=\"cp-pt ico\">"+icon(p.c)+"</span>")+
    "<span class=\"cp-plt\"><b>"+esc(p.n)+"</b><small>"+esc([CATNAME[p.c], t.name].filter(Boolean).join(" · "))+"</small></span>"+(gem ? "<span class=\"cp-gem\" aria-label=\"Gemerkt\">"+ic("save", "", "currentColor")+"</span>" : "")+"</button>"; }
function cxList(){ var box = $("cpList"); if(!box) return; var q = norm((CX.q || "").trim()), h = "";
  if(q){ var all = []; Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; Object.keys(t.places||{}).forEach(function(pid){ var p = cxOkP(tid, pid);
      if(p && norm([p.n, p.addr, CATNAME[p.c], t.name].join(" ")).indexOf(q) > -1) all.push([tid, pid, tid===S.cur]); }); });
    all.sort(function(a, b){ return (b[2] - a[2]) || String(S.trips[a[0]].places[a[1]].n).localeCompare(S.trips[b[0]].places[b[1]].n); });
    h = all.length ? "<div class=\"cp-isl\">"+all.slice(0, 60).map(function(x){ return cxRow(x[0], x[1]); }).join("")+"</div>" : "<p class=\"note cp-none\">Keine Orte gefunden.</p>"; }
  else { var seen = []; try { seen = JSON.parse(localStorage.getItem("rp-plseen") || "[]"); } catch(e){}
    seen = seen.filter(function(x){ return cxOkP(x.t, x.p); }).slice(0, 12);
    var gem = S.cur && S.trips[S.cur] ? wishes().filter(function(p){ return cxOkP(S.cur, p.id); }).slice(0, 40) : [];
    if(seen.length) h += "<div class=\"cp-h\">Zuletzt angesehen</div><div class=\"cp-isl\">"+seen.map(function(x){ return cxRow(x.t, x.p); }).join("")+"</div>";
    if(gem.length) h += "<div class=\"cp-h\">Gemerkt</div><div class=\"cp-isl\">"+gem.map(function(p){ return cxRow(S.cur, p.id, true); }).join("")+"</div>";
    if(!h) h = "<p class=\"note cp-none\">Noch keine Orte angesehen oder gemerkt. Zieh das Panel hoch, um in deinen Reisen zu suchen.</p>"; }
  box.innerHTML = h; fillPhotos(box); }
/* ---------- Senden: Foto bzw. Ort sofort als eigene Nachricht (ohne den Text im Feld anzutasten) ---------- */
function cxSendObj(o){ if(!o) return; var inp = $("chIn"), txt = inp ? inp.value : "", dr = chDraft;
  if(inp) inp.value = ""; chDraft = o; chSend();
  if(chDraft===o) chDraft = dr; else chDraft = dr;   // chSend leert chDraft; der vorherige Entwurf (z. B. ein Ort) bleibt erhalten
  if(inp && txt){ inp.value = txt; chGrow(); } renderChDraft(); chCompUpd(); chDrSave(); }
function cxPhotoObj(tid, ph){ var t = S.trips[tid], pid = "", ps = (t && t.photos) || {}; Object.keys(ps).forEach(function(k){ if((ps[k]||[]).indexOf(ph) > -1) pid = k; });
  var p = pid && t.places[pid]; if(!p) return Promise.resolve(null);
  var o = {ph:ph, pid:pid, gid:gidFor(tid), n:p.n, c:p.c, trip:t.name||""};
  return recThumb(ph).then(function(th){ if(th) o.th = th; return o; }, function(){ return o; }); }
// Vorschaubild lädt noch: ein zweiter Tipp schickt nicht noch einmal, und nach einem Chatwechsel geht nichts in den falschen Chat (Nachtprüfung 25.12.2026)
function cxSendOnce(pr, none){ if(!chOpen || CX.snd===chOpen) return; var cid = CX.snd = chOpen, end = function(){ if(CX.snd===cid) CX.snd = ""; };
  pr.then(function(o){ end(); if(chOpen!==cid) return; if(!o){ toast(none, false); return; } cxClose(); cxSendObj(o); }, function(){ end(); if(chOpen===cid) toast(none, false); }); }
function cxClick(e){ var t = e.target.closest && e.target.closest("[data-cp]"); if(!t) return; var a = t.getAttribute("data-cp");
  if(a==="x"){ cxClose(); return; }
  if(a==="tab-ph" || a==="tab-pl"){ var k = a.slice(4); if(k!==CX.tab){ CX.tab = k; cxFill(); } return; }
  if(a==="cam" && chNurText()){ chTxtHinweis(); return; }   // Speicherkonzept 17.12.2026 (08k): Kamera-Fotos nur in der App
  if(a==="sendph"){ cxSendOnce(cxPhotoObj(t.getAttribute("data-trip"), t.getAttribute("data-ph")), "Foto nicht gefunden"); return; }
  if(a==="sendpl"){ var tid = t.getAttribute("data-trip"), pid = t.getAttribute("data-pid"); cxSendOnce(chPlaceFrom(tid, pid), "Ort nicht gefunden"); return; }
  if(a==="ph" || a==="pl"){ cxSet(2, {tab:a}); return; }
  if(a==="cam"){ $("cpCam").click(); return; }
  if(a==="poll"){ var rc = CH.byId[chOpen] && CH.byId[chOpen].trip; cxClose(); if(rc) rcSlotPollAsk(); else chPollNew(); return; }
  if(a==="live"){ cxClose(true); cxLive(); return; }
  if(a==="trip"){ cxSet(2, {tab:"tr"}); return; }
  if(a==="sendtr"){ cxTripAsk(t.getAttribute("data-trip")); return; }
  if(a==="contact"){ CX.cq = ""; CX.cres = []; CX.cqd = ""; CX.cbusy = false; cxSet(2, {tab:"ct"}); return; }
  if(a==="sendct"){ cxCtSend(t.getAttribute("data-u"), t.getAttribute("data-n")); return; }
  if(a==="doc"){ $("cpDoc").click(); return; } }
/* ---------- Reise teilen (Ferdinand 09.12.2026): alle Reisen, in denen ich mitreise; beim Teilen wählen: nur ansehen · als Beobachter · als Mitreisende einladen.
   Nur ansehen = Momentaufnahme ohne Privates (pubOf) in der Nachricht; Einladen nutzt die vorhandenen Einladungen (invites/viewInvites, Regeln wie in den
   Reise-Einstellungen: Beobachter darf jede Mitreisende einladen, Mitreisende nur Besitzer/Admins). */
function cxTrips(){ var me = acct.user && acct.user.uid;
  return Object.keys(S.trips).filter(function(id){ var t = S.trips[id], m = META[id]; return t && !t.ziel && !t.seed && !isViewerOf(id) && !(m && m.deleted) && !(m && me && (m.members||[]).indexOf(me) < 0); })
    .sort(function(a, b){ return (b===S.cur) - (a===S.cur) || String(S.trips[b].start||"").localeCompare(String(S.trips[a].start||"")); }); }
function cxTripSub(t){ return [parseD(t.start) && parseD(t.end) ? rangeLabel(t.start, t.end) : "", (t.orte||[]).map(function(o){ return o.n; }).slice(0, 3).join(", ")].filter(Boolean).join(" · "); }
function cxTripsHTML(){ var L = cxTrips();
  if(!L.length) return "<p class=\"note cp-none\">Noch keine Reise zum Teilen.</p>";
  return "<div class=\"cp-isl\">"+L.map(function(id){ var t = S.trips[id], cv = cxCoverPh(id);
    return "<button type=\"button\" class=\"cp-pl\" data-cp=\"sendtr\" data-trip=\""+esc(id)+"\">"+(cv ? "<span class=\"cp-pt\"><img data-cvth=\""+esc(cv)+"\" alt=\"\" decoding=\"async\"></span>" : "<span class=\"cp-pt ico\">"+ic("trip")+"</span>")+
      "<span class=\"cp-plt\"><b>"+esc(t.name || "Reise")+"</b><small>"+esc(cxTripSub(t) || "Ohne Datum")+"</small></span></button>"; }).join("")+"</div>"; }
// Titelbild nur, wenn es nicht privat ist
function cxCoverPh(id){ var t = S.trips[id], ph = tripCover(id); if(!ph || !t) return null; var pv = pubOf(t), ok = false;
  Object.keys(pv.photos||{}).forEach(function(k){ if((pv.photos[k]||[]).indexOf(ph) > -1) ok = true; }); return ok ? ph : null; }
// Empfänger des offenen Chats mit E-Mail (nur Freunde haben eine) – null, wenn einer fehlt
function cxRcpts(){ var me = acct.user && acct.user.uid, c = CH.byId[chOpen], us = c && c.members ? c.members : [chPartner(chOpen)];
  us = us.filter(function(u){ return u && u!==me; }); if(!us.length) return null;
  var out = us.map(function(u){ var f = (FR.friends||[]).filter(function(x){ return x.uid===u; })[0]; return f && f.email ? {uid:u, mail:String(f.email).toLowerCase()} : null; });
  return out.every(Boolean) ? out : null; }
/* Teilen-Bereich von unten (Ferdinand 11.12.2026, Entwurf A mit i-Knopf): Reise als Vorschau, drei Zeilen mit Kreis rechts, i-Knopf erklärt je Zeile,
   was die Person damit sieht und kann (Insel über dem Knopf), „Senden“ unten über die volle Breite. Gesperrte Zeilen bleiben grau mit Schloss sichtbar. */
var CXT = null;
function cxTripAsk(tid){ var t = S.trips[tid]; if(!t) return; var m = META[tid], me = acct.user && acct.user.uid, rc = cxRcpts();
  var ed = !!(m && me && !isViewerOf(tid)), adm = !!(m && me && (m.owner===me || isAdminOf(tid)));
  CXT = {tid:tid, sel:0, inf:-1, m:!!m, can:[true, !!(ed && rc), !!(adm && rc)],
    why:!m ? "" : !rc ? "Einladen geht nur, wenn alle in diesem Chat mit dir befreundet sind." : !adm ? "Als Mitreisende einladen können nur Admins der Reise." : ""};
  cxTripDraw(); }
function cxTripWho(){ var p = chOpen ? chPartner(chOpen) : ""; return p ? {n:chName(p) || "", one:true} : {n:"", one:false}; }
var CXT_OPT = [["eye", "Nur ansehen", "Titelbild, Daten, Ziele und Tagesplan, ohne Privates", "view"],
  ["comment", "Als Beobachter einladen", "Sieht die Reise und kann kommentieren", "viewer"],
  ["friends", "Als Mitreisende einladen", "Kann die Reise mitplanen", "member"]];
// Was die Person mit der Wahl sieht und kann (nach den Rollen der App: docs/DATENMODELL.md, Beobachter ohne Routen/Gemerkt/ÖPNV)
var CXT_INF = [
  [[1, "Titelbild, Zeitraum und Ziele"], [1, "Tagesplan mit den Orten, Stand jetzt"], [0, "Spätere Änderungen an der Reise"], [0, "Fotos, private Orte und Notizen"], [0, "Kommentieren oder mitplanen"]],
  [[1, "Die Reise laufend, mit Tagesplan und Fotos"], [1, "Fotos und Orte kommentieren"], [0, "Routen, Gemerkt und ÖPNV"], [0, "Private Orte, Fotos und Notizen"], [0, "Etwas ändern oder Fotos laden"]],
  [[1, "Die ganze Reise, auch Routen und Gemerkt"], [1, "Orte, Tage und Fotos ändern, bewerten"], [1, "Reisechat und Beobachter einladen"], [0, "Andere Mitreisende einladen oder entfernen"], [0, "Die Reise löschen"]]];
function cxTripInfo(i){ var w = cxTripWho(), nm = esc(w.n);
  var h = i===0 ? (w.one ? "Was "+nm+" sieht" : "Was alle im Chat sehen") : (w.one ? "Was "+nm+" sieht und kann" : "Was alle im Chat sehen und können");
  var ft = i===0 ? "Eine Momentaufnahme in diesem Chat. "+(w.one ? nm+" muss" : "Niemand muss")+" nichts annehmen." : (w.one ? nm+" bekommt eine Einladung und kann sie annehmen oder ablehnen." : "Alle im Chat bekommen eine Einladung und können sie annehmen oder ablehnen.");
  return "<div class=\"ts-inf\" role=\"note\"><b>"+h+"</b>"+CXT_INF[i].map(function(x){ return "<div class=\"ts-li"+(x[0] ? " y" : "")+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\""+(x[0] ? "M4.5 10.5l3.6 3.6 7.4-8" : "M6 10h8")+"\"/></svg><span>"+esc(x[1])+"</span></div>"; }).join("")+
    "<small>"+ft+"</small></div>"; }
function cxTripDraw(){ var X = CXT; if(!X) return; var t = S.trips[X.tid]; if(!t){ cxTripClose(); return; }
  var el = buPop("tsPop", function(){ if(!(CXT && CXT.inf > -1)) cxTripClose(); }), w = cxTripWho(), cv = cxCoverPh(X.tid), pre = document.querySelector("#cpBody [data-trip=\""+X.tid+"\"] img"), src = pre && pre.getAttribute("src");
  var rows = CXT_OPT.map(function(o, i){ if(i && !X.m) return ""; var lk = !X.can[i], on = X.sel===i;
    return "<div class=\"ts-row"+(lk ? " ts-lk" : "")+(X.inf===i ? " inf" : "")+"\" role=\"radio\" tabindex=\""+(lk ? -1 : 0)+"\" aria-checked=\""+on+"\" data-ts=\"sel\" data-i=\""+i+"\">"+
      "<span class=\"ts-gc\">"+ic(o[0])+"</span><span class=\"ts-tx\"><b>"+o[1]+(lk ? "<i class=\"sr\"> (gesperrt)</i>" : "")+"</b><small>"+o[2]+"</small></span>"+
      "<button type=\"button\" class=\"ts-ib\" data-ts=\"inf\" data-i=\""+i+"\" aria-label=\"Was bedeutet „"+o[1]+"“?\" aria-expanded=\""+(X.inf===i)+"\">"+ic("info")+"</button>"+
      "<span class=\"ts-rad"+(on ? " on" : "")+"\">"+(lk ? ic("lock") : on ? ic("ok") : "")+"</span></div>"; }).join("");
  buShow(el, "<div class=\"pop-card ts-card"+(X.inf > -1 ? " inf-on" : "")+"\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reise teilen\">"+buHead("Reise teilen", "data-ts=\"x\"")+
    "<div class=\"ts-trip\"><span class=\"cp-pt"+(cv ? "" : " ico")+"\">"+(cv ? "<img "+(src ? "src=\""+esc(src)+"\"" : "data-cvth=\""+esc(cv)+"\"")+" alt=\"\" decoding=\"async\">" : ic("trip"))+"</span>"+
      "<span class=\"ts-tx\"><b>"+esc(t.name || "Reise")+"</b><small>"+esc(cxTripSub(t) || "Ohne Datum")+"</small></span></div>"+
    "<div class=\"ts-h\">"+(w.one ? esc(w.n)+" bekommt die Reise" : "Alle im Chat bekommen die Reise")+"</div><div class=\"ts-isl\" role=\"radiogroup\" aria-label=\"Wie teilen\">"+rows+"</div>"+
    (X.why ? "<p class=\"ts-why\">"+ic("lock")+"<span>"+esc(X.why)+"</span></p>" : "")+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-ts=\"go\">Senden</button></div></div>"+(X.inf > -1 ? cxTripInfo(X.inf) : ""));
  cxTripInfPos(el);
  var im = el.querySelector("img[data-cvth]"); if(im && typeof cxImg==="function") cxImg(im);
  el.onclick = cxTripClick; }
// Info-Insel über dem i-Knopf (liegt auf der Fläche, darf über den Bereich hinausragen; passt sie oben nicht, darunter); Spitze zeigt auf den Knopf
function cxTripInfPos(el){ var f = el.querySelector(":scope > .ts-inf"), ib = el.querySelector(".ts-row.inf .ts-ib"); if(!f || !ib) return;
  var br = ib.getBoundingClientRect(), h = f.offsetHeight, w = f.offsetWidth, vh = window.visualViewport ? visualViewport.height : innerHeight, st = safeTop ? safeTop() : 0;
  var up = br.top - h - 8 >= st + 8, top = up ? br.top - h - 6 : Math.min(br.bottom + 6, vh - h - 8), left = Math.max(12, Math.min(innerWidth - w - 12, br.left + br.width/2 - w + 30));
  f.style.top = top+"px"; f.style.left = left+"px"; f.classList.add(up ? "up" : "dn"); f.style.setProperty("--ax", (br.left + br.width/2 - left - 7)+"px"); }
function cxTripClick(e){ var X = CXT; if(!X) return; var b = e.target.closest("[data-ts]");
  if(X.inf > -1 && !e.target.closest(".ts-inf") && !(b && b.getAttribute("data-ts")==="x")){ X.inf = -1; cxTripDraw(); return; }   // Tipp irgendwo schließt nur die Info
  if(!b) return; var a = b.getAttribute("data-ts"), i = +b.getAttribute("data-i");
  if(a==="x"){ cxTripClose(); return; }
  if(a==="inf"){ e.stopPropagation(); X.inf = X.inf===i ? -1 : i; cxTripDraw(); return; }
  if(a==="sel"){ if(X.can[i]){ X.sel = i; cxTripDraw(); } return; }
  if(a==="go"){ var tid = X.tid, role = CXT_OPT[X.sel][3]; cxTripClose(); cxTripSend(tid, role); } }
function cxTripClose(){ CXT = null; var el = $("tsPop"); if(el){ el.hidden = true; el.innerHTML = ""; el.onclick = null; } }
// Momentaufnahme ohne Privates: Name, Zeitraum, Ziele, Tage mit Orten (nur bei „ansehen“), Titelbild klein
function cxTripObj(tid, role){ var t = S.trips[tid], pv = pubOf(t), o = {id:gidFor(tid), n:t.name || "Reise", role:role};
  if(parseD(t.start) && parseD(t.end)) o.rg = rangeLabel(t.start, t.end);
  o.ot = (t.orte||[]).map(function(x){ return x.n; }).filter(Boolean).slice(0, 8);
  var dy = [], k = t.start, i = 0;
  if(parseD(t.start) && parseD(t.end)) while(k <= t.end && i < 40){ var d = parseD(k), L = ((pv.order||{})[k] || []).map(function(pid){ return (pv.places||{})[pid]; }).filter(function(p){ return p && p.n; });
    dy.push({l:"Tag "+(i+1)+" · "+WD[d.getUTCDay()]+" "+shortD(k), p:L.slice(0, 15).map(function(p){ return {n:String(p.n).slice(0, 80), c:p.c || ""}; })}); k = addD(k, 1); i++; }
  o.nd = dy.length; o.np = Object.keys(pv.places||{}).filter(function(pid){ var p = pv.places[pid]; return p && p.k!=="hotel" && p.k!=="slot" && !p.of; }).length;
  if(role==="view") o.dy = dy.filter(function(x){ return x.p.length; });
  var cv = cxCoverPh(tid); return cv ? recThumb(cv).then(function(th){ if(th) o.th = th; return o; }, function(){ return o; }) : Promise.resolve(o); }
function cxTripSend(tid, role){ var m = META[tid], me = acct.user && acct.user.uid, cid = chOpen; if(!me || !cid) return;
  var inv = Promise.resolve();
  if(role!=="view"){ var rc = cxRcpts() || [], mails = rc.filter(function(r){ return !m || (m.members||[]).indexOf(r.uid) < 0; }).map(function(r){ return r.mail; });
    if(mails.length && window.firebase && window.firebase.firestore){ var FV = window.firebase.firestore.FieldValue, u = {invites:FV.arrayUnion.apply(FV, mails)};
      u.viewInvites = role==="viewer" ? FV.arrayUnion.apply(FV, mails) : FV.arrayRemove.apply(FV, mails);
      inv = tripRef(gidFor(tid)).update(u).then(function(){ if(m){ m.invites = (m.invites||[]).concat(mails.filter(function(x){ return (m.invites||[]).indexOf(x) < 0; }));
        m.viewInvites = (m.viewInvites||[]).filter(function(x){ return mails.indexOf(x) < 0; }).concat(role==="viewer" ? mails : []); } }); } }
  inv.then(function(){ return cxTripObj(tid, role); }).then(function(o){ cxClose(); var msg = {from:me, t:"", at:Date.now(), trip:o};
    chCommit(cid, msg).catch(function(e){ chFailAdd(cid, msg, e); }); },
    function(e){ toast("Einladen fehlgeschlagen: "+((e && e.message) || "keine Berechtigung"), false); }); }
/* Karte im Chat + Antippen */
var CHTR = {};
function chTripCard(tr, key){ var me = acct.user && acct.user.uid, lid = chTripLocal(tr), inv = tr.role==="viewer" || tr.role==="member";
  var lbl = lid && !(inv && chTripInv(tr)) ? "Öffnen" : inv ? "Einladung ansehen" : "Ansehen";
  return "<div class=\"ch-pl ch-tr\">"+(tr.th ? "<img class=\"ch-plimg\" src=\""+esc(tr.th)+"\" alt=\"\">" : "")+
    "<div class=\"ch-plb\"><div class=\"ch-pln\"><span class=\"cic\">"+ic("trip")+"</span><b>"+esc(tr.n || "Reise")+"</b></div>"+
    "<small>"+esc([tr.rg, tr.nd ? tr.nd+(tr.nd===1 ? " Tag" : " Tage") : "", (tr.ot||[]).slice(0, 3).join(", ")].filter(Boolean).join(" · "))+"</small>"+
    (inv ? "<small class=\"ch-trr\">"+(tr.role==="member" ? "Einladung zum Mitplanen" : "Einladung als Beobachter")+"</small>" : "")+
    "<div class=\"ch-pla\"><button type=\"button\" class=\"btn s\" data-act=\"chtrip\" data-k=\""+key+"\">"+lbl+"</button></div></div></div>"; }
function chTripLocal(tr){ return Object.keys(S.trips).filter(function(id){ return id===tr.id || gidFor(id)===tr.id; })[0] || ""; }
function chTripInv(tr){ return (typeof INVITES!=="undefined" ? INVITES : []).filter(function(x){ return x.id===tr.id; })[0] || null; }
function chTripTap(k){ var tr = CHTR[k]; if(!tr) return; var lid = chTripLocal(tr), iv = chTripInv(tr);
  if(iv && tr.role!=="view"){ askChoice("Einladung zu „"+(tr.n || "Reise")+"“", iv.viewer ? "Als Beobachter siehst du die Reise und kannst kommentieren." : "Als Mitreisende planst du die Reise mit.",
    [{lbl:"Annehmen", fn:function(){ invAccept(tr.id); }}, {lbl:"Ablehnen", cls:"cf-del", fn:function(){ invDecline(tr.id); }}]); return; }
  if(lid){ chiTrip(lid); return; }
  if(tr.dy || tr.role==="view"){ chTripView(tr); return; }
  toast("Diese Einladung gilt nicht mehr", false); }
// „Nur ansehen“: Bereich von unten mit der Momentaufnahme
function chTripView(tr){ var cp = $("catPop");
  cp.innerHTML = "<div class=\"pop-card ch-trv\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reise\"><div class=\"pop-head\"><h4>"+esc(tr.n || "Reise")+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    (tr.th ? "<img class=\"ch-trvimg\" src=\""+esc(tr.th)+"\" alt=\"\">" : "")+
    "<p class=\"ch-trvm\">"+esc([tr.rg, tr.nd ? tr.nd+(tr.nd===1 ? " Tag" : " Tage") : "", tr.np ? tr.np+(tr.np===1 ? " Ort" : " Orte") : ""].filter(Boolean).join(" · "))+"</p>"+
    ((tr.ot||[]).length ? "<p class=\"ch-trvz\">"+esc(tr.ot.join(" · "))+"</p>" : "")+
    ((tr.dy||[]).length ? (tr.dy).map(function(d){ return "<div class=\"ch-trvd\"><b>"+esc(d.l)+"</b><ol>"+d.p.map(function(p){ return "<li><span class=\"cic\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span>"+esc(p.n)+"</li>"; }).join("")+"</ol></div>"; }).join("") : "<p class=\"note\">Noch keine Orte im Tagesplan.</p>")+
    "</div>";
  cp.hidden = false; }
/* ---------- Kontakt teilen (Ferdinand 09.12.2026): eigene Freunde, dazu Suche nach allen Yovamo-Namen; die Karte im Chat öffnet das Profil ---------- */
function cxCtBox(){ return "<div class=\"cp-q\"><span class=\"gs-box\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"8.5\" cy=\"8.5\" r=\"5.5\"/><path d=\"M13 13l4.5 4.5\"/></svg><input type=\"search\" id=\"cpCq\" placeholder=\"Name oder @Benutzername\" autocomplete=\"off\" value=\""+esc(CX.cq || "")+"\"></span></div><div id=\"cpCl\"></div>"; }
function cxCtRow(u, n, sub){ return "<button type=\"button\" class=\"cp-pl cp-ct\" data-cp=\"sendct\" data-u=\""+esc(u)+"\" data-n=\""+esc(n)+"\">"+chAv(u, "ch-av sm")+"<span class=\"cp-plt\"><b>"+esc(n)+"</b><small>"+esc(sub)+"</small></span></button>"; }
// Suche über alle Profile (gleiche Abfrage wie „Leute suchen“), versteckte und blockierte bleiben draußen
function cxCtQuery(q){ if(!fbDb || !acct.user) return Promise.resolve([]);
  return fbDb.collection("profiles").where("nameLower", ">=", q).where("nameLower", "<=", q+"").orderBy("nameLower").limit(8).get().then(function(qs){
    return qs.docs.filter(function(d){ return d.id!==acct.user.uid && !d.data().deleted && srchOk(d.id, d.data()); }).map(function(d){ return {uid:d.id, name:d.data().name || d.data().nameLower}; }); }, function(){ return []; }); }
function cxCtList(){ var box = $("cpCl"); if(!box) return; var q = norm((CX.cq || "").trim().replace(/^@/, "")), fr = (FR.friends || []).slice().sort(function(a, b){ return String(a.name).localeCompare(b.name); });
  var fl = q ? fr.filter(function(f){ return norm(f.name || "").indexOf(q) > -1; }) : fr, h = "";
  if(fl.length) h += "<div class=\"cp-h\">Freunde</div><div class=\"cp-isl\">"+fl.map(function(f){ return cxCtRow(f.uid, f.name || "?", "Freund"); }).join("")+"</div>";
  var more = (CX.cres || []).filter(function(r){ return !fr.some(function(f){ return f.uid===r.uid; }); });
  if(q.length >= 2 && more.length) h += "<div class=\"cp-h\">Auf Yovamo</div><div class=\"cp-isl\">"+more.map(function(r){ return cxCtRow(r.uid, r.name, "@"+r.name); }).join("")+"</div>";
  if(!h) h = "<p class=\"note cp-none\">"+(q.length >= 2 ? (CX.cbusy ? "Suche …" : "Niemand gefunden.") : "Noch keine Freunde. Such oben nach einem Namen.")+"</p>";
  box.innerHTML = h;
  if(q.length >= 2 && CX.cqd!==q){ CX.cqd = q; CX.cbusy = true; clearTimeout(CX.ct); CX.ct = setTimeout(function(){ cxCtQuery(q).then(function(L){ if(CX.cqd!==q) return; CX.cres = L; CX.cbusy = false; cxCtList(); }); }, 250); } }
function cxCtSend(u, n){ var me = acct.user && acct.user.uid, cid = chOpen; if(!me || !cid || !u) return; cxClose();
  var msg = {from:me, t:"", at:Date.now(), ct:{u:u, n:String(n || "").slice(0, 80)}}; chCommit(cid, msg).catch(function(e){ chFailAdd(cid, msg, e); }); }
var CHCT = {};
// Ganze Karte antippbar (Ferdinand 20.12.2026: Tipp auf die Nachricht öffnet das Profil, wie die PDF-Karte; kein eigener Knopf mehr)
function chCtCard(ct, key){ return "<button type=\"button\" class=\"ch-pl ch-ct\" data-act=\"chct\" data-k=\""+key+"\" aria-label=\"Profil von "+esc(ct.n || chName(ct.u))+" öffnen\">"+chAv(ct.u, "ch-av sm")+
  "<span class=\"ch-plb\"><b>"+esc(ct.n || chName(ct.u))+"</b><small>Yovamo-Profil</small></span><span class=\"ch-ctgo\" aria-hidden=\"true\">"+ic("chev")+"</span></button>"; }
/* ---------- Dokument (Ferdinand 10.12.2026: nur PDF bis 10 MB). Datei liegt in Storage chats/{chatId}/docs/{id} (Regeln Stand 2: nur Mitglieder,
   nur PDF, metadata.by = eigene uid), die Nachricht trägt msg.doc {id, n, sz}. Anzeige in der App mit PDF.js (pdfjs/, erst beim Öffnen geladen),
   weil iOS in der Home-Bildschirm-App ein geöffnetes PDF ohne Zurück zeigt (WebKit-Fehler 290847). ---------- */
var CXDOC_MAX = 10 * 1024 * 1024;
function cxDocRef(cid, id){ var s = typeof fstGet==="function" ? fstGet() : null; return s && cid && id ? window.rpStorage.ref(s, "chats/"+cid+"/docs/"+id) : null; }
function cxDocSend(f){ var me = acct.user && acct.user.uid, cid = chOpen; if(!me || !cid) return;
  var pdf = f.type==="application/pdf" || /\.pdf$/i.test(f.name || "");
  if(!pdf){ toast("Nur PDF-Dateien können geschickt werden", false); return; }
  if(f.size > CXDOC_MAX - 1){ toast("Das PDF ist größer als 10 MB", false); return; }
  var id = "d"+Date.now().toString(36)+Math.random().toString(36).slice(2, 8), r = cxDocRef(cid, id);
  if(!r){ toast("Dokumente gehen nur mit Anmeldung und Internet", false); return; }
  cxDocGo(cid, {from:me, t:"", at:Date.now(), doc:{id:id, n:String(f.name || "Dokument.pdf").slice(0, 120), sz:f.size}}, {f:f}); }
/* Hochladen und schreiben, auch für „erneut senden“ (x = {f:Datei, up:1 wenn schon oben}). Solange steht die Karte mit Ladekreis im Chat wie bei
   Fotos; scheitert es, bleibt sie mit rotem ! stehen (Ferdinand 25.12.2026) */
function cxDocGo(cid, msg, x){ var r = cxDocRef(cid, msg.doc.id), mdoc = fbDb ? chMsgsCol(cid).doc() : null, pid = mdoc ? mdoc.id : "p-"+msg.doc.id;
  if(!r){ chFailAdd(cid, msg, null, {doc:x}); return; }
  (CHPEND[cid] = CHPEND[cid] || []).push(Object.assign({id:pid, pend:1}, msg)); if(chOpen===cid) renderChMsgs(true);
  (x.up ? Promise.resolve() : window.rpStorage.uploadBytes(r, x.f, {contentType:"application/pdf", customMetadata:{by:msg.from}}).then(function(){ x.up = 1; }))
    .then(function(){ msg.at = Date.now(); return chCommit(cid, msg, mdoc); })
    .then(function(){ chPendDel(cid, pid); }, function(e){ chPendDel(cid, pid); chFailAdd(cid, msg, e && e.code==="storage/unauthorized" ? {code:"permission-denied"} : e, {doc:x}); }); }
function cxSize(b){ return b >= 1048576 ? (b / 1048576).toFixed(1).replace(".", ",")+" MB" : Math.max(1, Math.round(b / 1024))+" KB"; }
var CHDOC = {};
function chDocCard(d, key, pend){ return "<button type=\"button\" class=\"ch-pl ch-doc\" data-act=\"chdoc\" data-k=\""+key+"\"><span class=\"ch-doci\">"+cxIc("doc")+"<em>PDF</em>"+(pend ? "<span class=\"ch-up\" aria-label=\"Wird gesendet\"><i></i></span>" : "")+"</span>"+
  "<span class=\"ch-plb\"><b>"+esc(d.n || "Dokument.pdf")+"</b><small>PDF · "+cxSize(d.sz || 0)+"</small></span></button>"; }
// Anzeige: Bereich von unten (fast Vollbild), Seiten als Bilder, nur sichtbare werden gezeichnet; Teilen-Knopf links neben × (Sichern in Dateien usw.)
var CXPDF = {lib:null, doc:null, blob:null, n:"", io:null};
function cxPdfBase(){ return location.href.replace(/[?#].*$/, "").replace(/[^/]*$/, ""); }
function cxPdfLib(){ if(CXPDF.lib) return Promise.resolve(CXPDF.lib); var base = cxPdfBase();
  return import(/* @vite-ignore */ base+"pdfjs/pdf.min.js").then(function(m){ m.GlobalWorkerOptions.workerSrc = base+"pdfjs/pdf.worker.min.js"; CXPDF.lib = m; return m; }); }
function chDocLoad(cid, d){ var r = cxDocRef(cid, d.id); if(!r) return Promise.reject(new Error("offline")); return window.rpStorage.getBlob(r, CXDOC_MAX); }
function chDocOpen(k){ var d = CHDOC[k], cid = chOpen; if(!d || !cid) return; var cp = $("catPop");
  cp.innerHTML = "<div class=\"pop-card ch-pdf\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Dokument\"><div class=\"pop-head\"><button type=\"button\" class=\"ch-pdfsh\" data-act=\"chdocshare\" aria-label=\"Teilen oder sichern\" disabled>"+ic("share")+"</button><h4>"+esc(d.n || "Dokument")+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"ch-pdfb\" id=\"chPdfB\"><p class=\"note cp-none\">PDF wird geladen …</p></div></div>";
  cp.hidden = false; CXPDF.n = d.n || "Dokument.pdf"; CXPDF.blob = null;
  // schon geschlossen oder inzwischen ein anderes PDF offen: spätes Ergebnis verwerfen, sonst zeigte und teilte der Bereich das falsche Dokument
  var karte = cp.firstElementChild, weg = function(){ return cp.hidden || cp.firstElementChild!==karte; };
  Promise.all([chDocLoad(cid, d), cxPdfLib()]).then(function(a){ if(weg()) return null; CXPDF.blob = a[0]; var sb = cp.querySelector(".ch-pdfsh"); if(sb) sb.disabled = false;
    return a[0].arrayBuffer().then(function(buf){ return a[1].getDocument({data:new Uint8Array(buf), isEvalSupported:false, standardFontDataUrl:cxPdfBase()+"pdfjs/standard_fonts/", cMapUrl:cxPdfBase()+"pdfjs/cmaps/", cMapPacked:true}).promise; }); }).then(function(pdf){ if(!pdf || weg()) return; CXPDF.doc = pdf; cxPdfPages(pdf); },
    function(e){ if(weg()) return; var b = $("chPdfB"); if(b) b.innerHTML = "<p class=\"note cp-none\">Das PDF konnte nicht geladen werden"+((e && e.code)==="storage/object-not-found" ? " (gelöscht)" : "")+".</p>"; }); }
function cxPdfPages(pdf){ var b = $("chPdfB"); if(!b) return; var w = Math.min(b.clientWidth || innerWidth, 900), h = "";
  for(var i = 1; i <= pdf.numPages; i++) h += "<div class=\"ch-pdfp\" data-pg=\""+i+"\" style=\"aspect-ratio:1/1.414\"><canvas></canvas></div>";
  b.innerHTML = h; if(CXPDF.io) CXPDF.io.disconnect();
  var draw = function(el){ var n = +el.getAttribute("data-pg"); if(el.__d) return; el.__d = 1;
    pdf.getPage(n).then(function(pg){ var v1 = pg.getViewport({scale:1}), sc = w / v1.width, dpr = Math.min(2, window.devicePixelRatio || 1), v = pg.getViewport({scale:sc * dpr}), c = el.querySelector("canvas");
      el.style.aspectRatio = v1.width+"/"+v1.height; c.width = Math.round(v.width); c.height = Math.round(v.height);
      return pg.render({canvasContext:c.getContext("2d"), viewport:v}).promise; }).catch(function(){}); };
  if(!("IntersectionObserver" in window)){ b.querySelectorAll(".ch-pdfp").forEach(draw); return; }
  CXPDF.io = new IntersectionObserver(function(es){ es.forEach(function(e){ if(e.isIntersecting) draw(e.target); }); }, {root:b, rootMargin:"400px 0px"});
  b.querySelectorAll(".ch-pdfp").forEach(function(el){ CXPDF.io.observe(el); }); }
function chDocShare(){ if(!CXPDF.blob) return; var f = null; try { f = new File([CXPDF.blob], CXPDF.n, {type:"application/pdf"}); } catch(e){}
  if(f && navigator.canShare && navigator.canShare({files:[f]})){ navigator.share({files:[f], title:CXPDF.n}).catch(function(){}); return; }
  var u = URL.createObjectURL(CXPDF.blob), a = document.createElement("a"); a.href = u; a.download = CXPDF.n; document.body.appendChild(a); a.click(); a.remove(); setTimeout(function(){ URL.revokeObjectURL(u); }, 60000); }
// Reisechat: Abstimmung über eine Frage oder über die Alternativen eines Platzhalters
function rcSlotPollAsk(){ var b = document.querySelector("#chView .ch-att"); jpPopover("chplus", b, "<button type=\"button\" data-act=\"chpoll\" role=\"menuitem\"><span class=\"ai\">"+ic("poll")+"</span><span>Neue Abstimmung</span></button><button type=\"button\" data-act=\"rcslots\" role=\"menuitem\"><span class=\"ai\">"+ic("poll")+"</span><span>Platzhalter abstimmen</span></button>", "chplus"); }
// Live-Standort: in die Kartenansicht, Karten-Menü mit „Freunde auf der Karte“ › „Mein Standort teilen“ (Funktion seit v839)
function cxLive(){ var tm = $("tbMap"); if(tm) tm.click();
  setTimeout(function(){ if(!FRL || !acct.user){ toast("Melde dich an, um deinen Standort zu teilen", false); return; }
    if($("layers").hidden) $("layersBtn").click();
    lfOpen("frl"); LF.pg = {kind:"frl", k:"frl-teilen", t:"Mein Standort teilen"}; $("lsB")._frl = ""; frlUi(); $("laySub").scrollTop = 0; }, 380); }
/* ---------- Ziehen: folgt dem Finger 1:1, Einrasten auf die nächste Stufe (Wisch-Schwelle wie überall), ganz runter = schließen ---------- */
function cxTs(e){ if(!CX.on || e.touches.length!==1) return; var b = $("cpBody"), inB = b.contains(e.target), tg = e.target;
  if(tg && tg.closest && tg.closest("input")) return;
  CX.drag = {y0:e.touches[0].clientY, x0:e.touches[0].clientX, b:CX.y, t:Date.now(), v:0, ly:e.touches[0].clientY, lt:Date.now(), go:false, inB:inB, sc:inB && CX.st===3 ? b.scrollTop : 0}; }
function cxTm(e){ var d = CX.drag; if(!d) return; var y = e.touches[0].clientY, dy = y - d.y0, now = Date.now();
  if(!d.go){ if(Math.abs(dy) < 6) return; if(Math.abs(e.touches[0].clientX - d.x0) > Math.abs(dy)){ CX.drag = null; return; }
    // Stufe 3: Inhalt scrollt, solange er nicht oben am Anfang steht oder nach oben gewischt wird
    if(d.inB && CX.st===3 && (d.sc > 0 || dy < 0)){ CX.drag = null; return; }
    d.go = true; d.y0 = y; dy = 0; $("chPlus").classList.add("drag"); }
  e.preventDefault();
  var y1 = d.b + dy, top = 0; if(y1 < top) y1 = top - Math.min(28, (top - y1) * 0.25);   // über Stufe 3 hinaus: Gummiband
  if(now > d.lt){ d.v = (y - d.ly) / (now - d.lt) * 0.6 + d.v * 0.4; } d.ly = y; d.lt = now;
  cxPut(y1, 0); if(CX.st < 3 || cxPrAt(y1) < 1) cxPr(cxPrAt(y1), 0); }
function cxTe(){ var d = CX.drag; CX.drag = null; if(!d || !d.go) return; $("chPlus").classList.remove("drag");
  var y = CX.y, hs = CX.h, cur = CX.h[3] - y, v = -d.v;   // v > 0 = nach oben
  var st = [1, 2, 3].reduce(function(b, s){ return Math.abs(hs[s] - cur) < Math.abs(hs[b] - cur) ? s : b; }, 1);
  if(Math.abs(v) > (typeof WISCH!=="undefined" ? WISCH.flick : .35)){ var from = CX.st; st = v > 0 ? Math.min(3, Math.max(from, [1, 2, 3].filter(function(s){ return hs[s] > cur + 4; })[0] || 3)) : ([3, 2, 1].filter(function(s){ return hs[s] < cur - 4; })[0] || 0); }
  else if(cur < hs[1] * 0.5) st = 0;   // unter die halbe Höhe von Stufe 1 gezogen: schließen
  if(!st){ cxClose(false, true); return; }
  cxSet(st); }
/* Anbindung: Plus nimmt dem Feld den Fokus nicht selbst (sonst schließt die Tastatur, bevor das Panel weiß, dass es aufgeht) */
document.addEventListener("mousedown", function(e){ if(e.target && e.target.closest && e.target.closest("#chView .ch-att") && chTyping()) e.preventDefault(); }, true);
window.addEventListener("resize", function(){ if(CX.on && !CX.drag && !CHKB.on){ cxMeasure(); cxPut(cxY(CX.st), 0); } });
