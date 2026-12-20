/* ===== Filterbereich oben in Liste und Entdecken (Punkt 4, Ferdinand 09.12.2026) =====
   Eingeklappt (Entwurf E): nur ein feiner Griff mit dem Reisenamen in kleiner Schrift.
   Aufgeklappt (Entwurf O3 „Kompakt mit Kacheln“): Bereich von oben – Suchfeld + ×, Reiter Aktuell · Ziele · Vergangen · Beobachtet,
   Reisen als waagerechte Fotokacheln (Liste: + Stöbern), die vier Knöpfe wie im Reise-Menü der Karte
   (Planer · Einstellungen · Reisechat · Ankündigen) und darunter die Darstellung. Auswahl wirkt sofort, kein „Fertig“.
   Entdecken (Ferdinand 17.12.2026, Entwurf A + Kapsel A1): „Inspiration · aus aller Welt“ steht als Kapsel immer oben unter der Suche
   (nicht mehr als Kachel unter „Aktuell“); statt „Darstellung“ heißt es „Beiträge von“ mit drei runden Knöpfen Alle · Freunde · Abos.
   Bewegung: BEWEGUNG.md Block 2 Nr. 8 (von oben, 1050 px/s, Apple-Kurve, nach oben wegwischen). */
var FBR = {ctx:"", tab:"", q:"", busy:0};
var FBV = 1050, FBEASE = upEase(0);   // Feder wie Apple Karten (10.12.2026)
function fbName(ctx){
  if(ctx==="dc"){ var tg = dcTgt(); return tg ? dcTgtName(tg) : "Inspiration"; /* nur Reisename wie in der Liste, ohne „Für“ (Ferdinand 09.12.2026) */ }
  var zs = zsOn(); if(zs===BRW) return "Stöbern"; var z = zs && S.trips[zs]; if(z) return z.name || "Ziel";
  var t = S.trips[S.cur]; return t ? t.name || "Reise" : "Reise wählen"; }
function fbGripHTML(ctx){ var nm = fbName(ctx);
  return "<button type=\"button\" class=\"fb-grip\" data-act=\"fbopen\" data-ctx=\""+ctx+"\" aria-haspopup=\"dialog\" aria-expanded=\""+(FBR.ctx===ctx)+"\" aria-label=\"Reise und Darstellung: "+esc(nm)+"\">"+
    "<i class=\"fb-gb\" aria-hidden=\"true\"></i><span class=\"fb-gn\">"+esc(nm)+"</span></button>"; }
// Reise, auf die sich Kacheln und Knöpfe beziehen
function fbCur(ctx){ if(ctx==="dc"){ var tg = dcTgt(); return tg ? tg.id : "all"; } return zsOn() || S.cur; }
function fbLists(ctx){ var c = ctx==="dc" ? "dc" : "map"; return {now:scopeNow(c), z:zielIds(), past:scopePast(c), obs:scopeObs(c)}; }
function fbTabOf(ctx, id){ var L = fbLists(ctx); return ["z", "past", "obs"].filter(function(k){ return L[k].indexOf(id) > -1; })[0] || "now"; }
function fbTile(ctx, id, k, cur){
  var x = S.trips[id]; if(!x) return ""; var zz = k==="z" || x.ziel, on = id===cur || (ctx!=="dc" && id===S.cur && cur===S.cur);
  var sub = zz ? "Ziel" : k==="obs" ? obsSub(id) : TSTAT[tripStatus(x)]+(x.opt || !x.start ? "" : " · "+rangeLabel(x.start, x.end));
  var act = ctx==="dc" ? "data-act=\"dcscopeset\" data-v=\""+esc(id)+"\"" : zz ? "data-act=\"scopeset\" data-ctx=\"map\" data-v=\""+esc(id)+"\"" : "data-act=\"trip\" data-trip=\""+esc(id)+"\"";
  var cov = !zz && typeof tripCover==="function" ? tripCover(id) : null;
  return "<button type=\"button\" class=\"fb-tile"+(on ? " on" : "")+"\" "+act+" aria-current=\""+on+"\" style=\"--cc:"+tripColor(id)+"\">"+
    (cov ? "<img data-ph=\""+cov+"\" alt=\"\">" : "<span class=\"fb-ti\" aria-hidden=\"true\">"+(zz ? ZBM : k==="obs" ? ic("eye") : "<i>"+esc(tripInitials(x.name||"Reise"))+"</i>")+"</span>")+
    "<span class=\"fb-tn\"><b>"+esc(x.name || (zz ? "Ziel" : "Reise"))+"</b><small>"+esc(sub)+"</small></span>"+(on ? "<i class=\"fb-ck\" aria-hidden=\"true\">"+ic("ok")+"</i>" : "")+"</button>"; }
function fbSpecial(ctx, cur){
  var b = zsOn()===BRW; return "<button type=\"button\" class=\"fb-tile fb-sp"+(b ? " on" : "")+"\" data-act=\"brw\" aria-current=\""+b+"\"><span class=\"fb-ti\" aria-hidden=\"true\">"+ic("globe")+"</span><span class=\"fb-tn\"><b>Stöbern</b><small>ohne Reise</small></span>"+(b ? "<i class=\"fb-ck\" aria-hidden=\"true\">"+ic("ok")+"</i>" : "")+"</button>"; }
// Entdecken: Inspiration als Kapsel, immer sichtbar (auch bei Suche und in jedem Reiter); gewählt = blau gefüllt mit Haken
function fbInspHTML(){ var on = fbCur("dc")==="all";
  return "<button type=\"button\" class=\"fb-insp"+(on ? " on" : "")+"\" data-act=\"dcscopeset\" data-v=\"all\" aria-pressed=\""+on+"\" aria-label=\"Inspiration, aus aller Welt\">"+ic("compass")+"<b>Inspiration</b><span>· aus aller Welt</span>"+(on ? "<i class=\"fb-ick\" aria-hidden=\"true\">"+ic("ok")+"</i>" : "")+"</button>"; }
// Entdecken: Quelle der Beiträge als runde Knöpfe mit Text darunter (wie die Knöpfe der Reise)
function fbSrcHTML(){ var X = [["all", "Alle", "globe"], ["friends", "Freunde", "friends"], ["abos", "Abos", "abo"]];
  return "<div class=\"fb-src\" role=\"radiogroup\" aria-label=\"Beiträge von\">"+X.map(function(x){ var on = x[0]===dcSrc;
    return "<button type=\"button\" role=\"radio\" class=\"fb-sb"+(on ? " on" : "")+"\" data-act=\"dcsrc\" data-v=\""+x[0]+"\" aria-checked=\""+on+"\"><span class=\"k\" aria-hidden=\"true\">"+ic(x[2])+"</span><span class=\"l\">"+x[1]+"</span></button>"; }).join("")+"</div>"; }
function fbTilesHTML(ctx){
  var cur = fbCur(ctx), L = fbLists(ctx), q = FBR.q.trim().toLowerCase(), h = "";
  if(q){ var seen = {};
    ["now", "z", "past", "obs"].forEach(function(k){ (L[k]||[]).forEach(function(id){ if(seen[id] || !S.trips[id] || tmFrn(id, k).indexOf(q) < 0) return; seen[id] = 1; h += fbTile(ctx, id, k, cur); }); });
    return h || "<p class=\"fb-none\">Nichts gefunden</p>"; }
  var ids = L[FBR.tab] || [];
  h += ids.map(function(id){ return fbTile(ctx, id, FBR.tab, cur); }).join("");
  if(ctx!=="dc" && FBR.tab==="now" && k2()) h += fbSpecial(ctx, cur);
  return h || "<p class=\"fb-none\">"+(FBR.tab==="z" ? "Noch keine Ziele" : FBR.tab==="past" ? "Noch keine vergangenen Reisen" : FBR.tab==="obs" ? "Du beobachtest keine Reise" : "Keine aktuelle oder geplante Reise")+"</p>"; }
function fbSeg(act, items, val){ return "<div class=\"fb-seg\" role=\"radiogroup\">"+items.map(function(x){ var on = x[0]===val;
  return "<button type=\"button\" role=\"radio\" data-act=\""+act+"\" data-v=\""+x[0]+"\" aria-checked=\""+on+"\""+(on ? " class=\"on\"" : "")+">"+x[1]+"</button>"; }).join("")+"</div>"; }
function fbChip(act, v, lbl, on, ico){ return "<button type=\"button\" class=\"fb-chip"+(on ? " on" : "")+"\" data-act=\""+act+"\" data-v=\""+v+"\" aria-pressed=\""+on+"\">"+(ico||"")+"<span>"+lbl+"</span></button>"; }
function fbViewHTML(ctx){
  var h = "<p class=\"fb-dh\">"+(ctx==="dc" ? "Beiträge von" : "Darstellung")+"</p>";
  if(ctx==="dc"){
    h += fbSrcHTML();
    var sel = dcCatSel(), all = acct.user ? dcList(true) : [], cc = {}; all.forEach(function(r){ var k = CATNAME[r.c] ? r.c : "sight"; cc[k] = 1; });
    var cs = CATS.filter(function(c){ return cc[c[0]] || dcCat[c[0]]; });
    if(cs.length) h += "<div class=\"fb-chips fb-cats\">"+fbChip("dccat", "", "Alle", !sel.length)+cs.map(function(c){ return fbChip("dccat", c[0], esc(c[1]), !!dcCat[c[0]], icon(c[0])); }).join("")+"</div>";
    return h; }
  h += fbSeg("lstab", [["all", "Alle"], ["places", "Orte"], ["hl", "Highlights"], ["photos", "Fotos"]], lsTab);
  if(lsTab==="places" && !zsOn()){
    h += "<div class=\"fb-chips\">"+fbChip("lsfilt", "all", "Alle besuchten", lsFilter==="all")+fbChip("lsfilt", "unrated", "Noch nicht bewertet", lsFilter==="unrated")+"</div>";
    if(canPriv()) h += "<div class=\"fb-chips\">"+fbChip("lsvis", "all", "Alle", lsVis==="all", visIco("all"))+["priv", "trip", "pub"].map(function(v){ return fbChip("lsvis", v, VISLBL[v], lsVis===v, visIco(v)); }).join("")+"</div>";
  }
  return h; }
function fbActsHTML(ctx){
  var cur = fbCur(ctx); if(!cur || cur==="all" || cur===BRW || !S.trips[cur] || S.trips[cur].ziel || cur!==S.cur || zsOn()) return "";
  var a = acct.user && isViewerOf(cur) ? tmRb("opentrip", "", ic("friends", "ii"), "Reise-Details") : tmRb("plopen", "", ic("cal", "ii"), "Planer")+tmRb("tmrsp", "", ic("trip", "ii"), "Übersicht")+tmChatBtn(cur);   // wie Reise-Menü (20.12.2026)
  return "<div class=\"fb-acts tm-acts\">"+a+"</div>"; }
function fbHTML(ctx){
  var L = fbLists(ctx), TB = [["now", "Aktuell"], ["z", "Ziele"], ["past", "Vergangen"], ["obs", "Beobachtet"]], ph = "Reisen und Ziele suchen";
  var SQ = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" aria-hidden=\"true\"><circle cx=\"9\" cy=\"9\" r=\"5.5\"/><path d=\"m13 13 4 4\"/></svg>";
  var acts = fbActsHTML(ctx);
  return "<div class=\"fb-in\"><div class=\"fb-sr\"><label class=\"fb-q\">"+SQ+"<input type=\"search\" class=\"fb-qi\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" value=\""+esc(FBR.q)+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>"+
    "<button type=\"button\" class=\"fb-x\" data-act=\"fbclose\" aria-label=\"Schließen\">"+SHX+"</button></div>"+(ctx==="dc" ? fbInspHTML() : "")+
    "<div class=\"fb-tabs\" role=\"tablist\""+(FBR.q.trim() ? " hidden" : "")+">"+TB.map(function(x){ return "<button type=\"button\" role=\"tab\" data-act=\"fbtab\" data-k=\""+x[0]+"\" aria-selected=\""+(x[0]===FBR.tab)+"\">"+x[1]+"<small>"+(L[x[0]]||[]).length+"</small></button>"; }).join("")+"</div>"+
    "<div class=\"fb-tiles\">"+fbTilesHTML(ctx)+"</div>"+(acts ? acts : "")+"<div class=\"fb-sep\" aria-hidden=\"true\"></div><div class=\"fb-view\">"+fbViewHTML(ctx)+"</div>"+
    "<i class=\"fb-pull\" aria-hidden=\"true\"></i></div>"; }
function fbEls(){
  if(!$("fbPanel")){
    var d = document.createElement("div"); d.className = "fb-dim"; d.id = "fbDim"; d.hidden = true; document.body.appendChild(d);
    var p = document.createElement("section"); p.className = "fb-panel"; p.id = "fbPanel"; p.hidden = true; p.setAttribute("role", "dialog"); p.setAttribute("aria-label", "Reise und Darstellung"); document.body.appendChild(p);
    d.addEventListener("click", function(e){ e.stopPropagation(); fbClose(); });
  }
  return {p:$("fbPanel"), d:$("fbDim")}; }
function fbDur(h){ return upDur(); }
function fbRender(keepScroll){
  var E = fbEls(), p = E.p; if(p.hidden || !FBR.ctx) return;
  var tl = p.querySelector(".fb-tiles"), sl = keepScroll && tl ? tl.scrollLeft : null;
  p.innerHTML = fbHTML(FBR.ctx); if(typeof fillPhotos==="function") fillPhotos(p);
  tl = p.querySelector(".fb-tiles");
  if(sl!=null) tl.scrollLeft = sl; else { var on = tl.querySelector(".fb-tile.on"); if(on) tl.scrollLeft = Math.max(0, on.offsetLeft - 16); }
  fbGripSync(); }
function fbGripSync(){ [].forEach.call(document.querySelectorAll(".fb-grip"), function(g){ g.setAttribute("aria-expanded", String(!!FBR.ctx && g.getAttribute("data-ctx")===FBR.ctx)); }); }
// Bereich oben außerhalb bereitlegen (gezeichnet, unsichtbar über dem Rand) – fürs Öffnen per Tippen und per Herunterwischen am Griff
function fbPrep(ctx){
  var E = fbEls(), p = E.p, d = E.d; clearTimeout(FBR.busy);
  closeJpMore(); FBR.ctx = ctx; FBR.q = ""; FBR.tab = fbTabOf(ctx, fbCur(ctx)); if(ctx==="dc" && fbCur(ctx)==="all") FBR.tab = "now";
  p.hidden = false; d.hidden = false; p.style.transition = "none"; d.style.transition = "none";
  fbRender(false);
  var h = p.offsetHeight; p.style.transform = "translate3d(0,"+(-h - 12)+"px,0)"; d.style.opacity = "0"; void p.offsetWidth; return h; }
function fbOpen(ctx){
  var E = fbEls(), p = E.p, d = E.d; if(FBR.ctx===ctx && !p.hidden) return;
  var h = fbPrep(ctx), rm = matchMedia("(prefers-reduced-motion: reduce)").matches;
  if(rm){ p.style.transform = ""; d.style.opacity = ""; return; }
  requestAnimationFrame(function(){ p.style.transition = "transform "+fbDur(h)+"s "+FBEASE; d.style.transition = "opacity .4s ease"; p.style.transform = "translate3d(0,0,0)"; d.style.opacity = "1"; });
}
function fbClose(now){
  var E = fbEls(), p = E.p, d = E.d; if(p.hidden){ FBR.ctx = ""; return; }
  var a = document.activeElement; if(a && p.contains(a)) a.blur();
  FBR.ctx = ""; FBR.q = ""; fbGripSync(); clearTimeout(FBR.busy);
  if(now || matchMedia("(prefers-reduced-motion: reduce)").matches){ p.hidden = true; d.hidden = true; p.style.transform = ""; d.style.opacity = ""; return; }
  var r = p.getBoundingClientRect(), dist = r.bottom + 12;   // von der laufenden Lage aus (Block 1 Nr. 6)
  p.style.transition = "transform "+fbDur(dist)+"s "+FBEASE; d.style.transition = "opacity .4s ease";
  p.style.transform = "translate3d(0,"+(-p.offsetHeight - 12)+"px,0)"; d.style.opacity = "0";
  FBR.busy = setTimeout(function(){ if(FBR.ctx) return; p.hidden = true; d.hidden = true; p.style.transition = "none"; p.style.transform = ""; }, fbDur(dist)*1000 + 30);
}
// Knöpfe, die eine andere Ebene öffnen (Planer, Einstellungen, Chat, Ankündigen, Stöbern): Bereich vorher ohne Bewegung zu
var FB_AWAY = {plopen:1, plsetopen:1, rcopen:1, anopen:1, antips:1, opentrip:1, brw:1, roedit:1, roview:1};
document.addEventListener("click", function(e){
  var t = e.target && e.target.closest && e.target.closest("[data-act]"); if(!t) return;
  var a = t.getAttribute("data-act");
  if(a==="fbopen"){ e.stopPropagation(); fbOpen(t.getAttribute("data-ctx")); return; }
  var p = $("fbPanel"); if(!p || p.hidden || !p.contains(t)) return;
  if(a==="fbclose"){ e.stopPropagation(); fbClose(); return; }
  if(a==="fbtab"){ e.stopPropagation(); FBR.tab = t.getAttribute("data-k"); var tl = p.querySelector(".fb-tiles"); tl.innerHTML = fbTilesHTML(FBR.ctx); tl.scrollLeft = 0; if(typeof fillPhotos==="function") fillPhotos(tl);
    [].forEach.call(p.querySelectorAll("[data-act=fbtab]"), function(b){ b.setAttribute("aria-selected", String(b===t)); }); return; }
  if(FB_AWAY[a]){ fbClose(true); return; }
  // Auswahl wirkt sofort; danach Inhalt des offenen Bereichs neu (Liste/Entdecken darunter zeichnen die Aktionen selbst)
  var ctx = FBR.ctx; setTimeout(function(){ if(FBR.ctx!==ctx) return; if(ctx==="ls" && lsPage) renderLs(); fbRender(true); }, 0);
}, true);
document.addEventListener("input", function(e){ var q = e.target; if(!q.classList || !q.classList.contains("fb-qi")) return;
  FBR.q = q.value; var p = $("fbPanel"), tl = p.querySelector(".fb-tiles"), tb = p.querySelector(".fb-tabs");
  tl.innerHTML = fbTilesHTML(FBR.ctx); tl.scrollLeft = 0; if(tb) tb.hidden = !!FBR.q.trim(); if(typeof fillPhotos==="function") fillPhotos(tl); });
// Nach oben wegwischen (wie Wegwischen nach unten, Block 2 Nr. 3 gespiegelt): folgt dem Finger, Schwelle oder Schwung schließt, sonst zurückfedern
(function(){
  var g = null;
  document.addEventListener("touchstart", function(e){ g = null; var p = $("fbPanel"); if(!p || p.hidden || e.touches.length!==1 || !p.contains(e.target)) return;
    if(e.target.closest("input,.fb-tiles,.fb-chips.fb-cats")) return;   // Eingabe und waagerecht wischbare Leisten
    var t = e.touches[0]; g = {y:t.clientY, x:t.clientX, t:Date.now(), dy:0, on:false, h:p.offsetHeight, p:p}; }, {passive:true});
  document.addEventListener("touchmove", function(e){ if(!g) return; var t = e.touches[0], dy = t.clientY - g.y, dx = t.clientX - g.x;
    if(!g.on){ if(Math.abs(dy) < 8) return; if(Math.abs(dx) > Math.abs(dy)){ g = null; return; } g.on = true; g.p.style.transition = "none"; }
    if(e.cancelable) e.preventDefault();
    g.dy = dy < 0 ? dy : Math.sqrt(dy)*3;   // nach unten nur zäh (Gummiband)
    g.p.style.transform = "translate3d(0,"+g.dy+"px,0)"; $("fbDim").style.opacity = String(Math.max(0, 1 + Math.min(0, g.dy)/g.h)); }, {passive:false});
  function end(){ var s = g; g = null; if(!s || !s.on) return; var v = s.dy/Math.max(1, Date.now() - s.t);
    if(s.dy < -s.h/2 || v < -.35) fbClose();
    else { s.p.style.transition = "transform "+upDur()+"s "+FBEASE; s.p.style.transform = "translate3d(0,0,0)"; $("fbDim").style.transition = "opacity .35s ease"; $("fbDim").style.opacity = "1"; }
    var block = function(ev){ if(!s.p.contains(ev.target)) return; ev.stopPropagation(); ev.preventDefault(); document.removeEventListener("click", block, true); };   // nur der Klick aus dem Wischen selbst
    document.addEventListener("click", block, true); setTimeout(function(){ document.removeEventListener("click", block, true); }, 350); }
  document.addEventListener("touchend", end); document.addEventListener("touchcancel", end);
})();
// Herunterwischen am Griff öffnet (Ferdinand 09.12.2026, Punkt 4): Bereich folgt dem Finger 1:1 von oben, Schwelle (Hälfte) oder Schwung
// (> 0,35 px/ms, letzte 100 ms) öffnet ganz, sonst fährt er zurück nach oben (Block 3 Nr. 3). Nur senkrecht nach unten; seitlich bleibt Seitenwischen.
var FBG = null;
(function(){
  document.addEventListener("touchstart", function(e){ FBG = null; var g = e.target && e.target.closest && e.target.closest(".fb-grip"), p = $("fbPanel");
    if(!g || e.touches.length!==1 || (p && !p.hidden && FBR.ctx)) return; var t = e.touches[0];
    FBG = {ctx:g.getAttribute("data-ctx"), x:t.clientX, y:t.clientY, dy:0, on:false, h:0, S:[[e.timeStamp, t.clientY]]}; }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ var s = FBG; if(!s) return; var t = e.touches[0], dy = t.clientY - s.y, dx = t.clientX - s.x;
    if(!s.on){ if(Math.abs(dy) < 8 && Math.abs(dx) < 8) return; if(dy <= 0 || Math.abs(dx) > Math.abs(dy)){ FBG = null; return; }
      s.on = true; s.y0 = t.clientY; s.h = fbPrep(s.ctx) + 12; fbGripSync(); }
    if(e.cancelable) e.preventDefault(); e.stopPropagation();
    s.dy = Math.max(0, Math.min(s.h, t.clientY - s.y0)); s.S.push([e.timeStamp, t.clientY]); if(s.S.length > 8) s.S.shift();
    $("fbPanel").style.transform = "translate3d(0,"+(s.dy - s.h).toFixed(1)+"px,0)"; $("fbDim").style.opacity = (s.dy / s.h).toFixed(3); }, {passive:false, capture:true});
  function end(e){ var s = FBG; FBG = null; if(!s || !s.on) return; var p = $("fbPanel"), d = $("fbDim");
    var S = s.S.filter(function(x){ return e.timeStamp - x[0] <= 100; }), v = S.length > 1 ? (S[S.length-1][1] - S[0][1]) / Math.max(1, S[S.length-1][0] - S[0][0]) : 0;
    var open = s.dy > s.h/2 || v > .35, rest = open ? s.h - s.dy : s.dy;
    p.style.transition = "transform "+fbDur(Math.max(1, rest))+"s "+FBEASE; d.style.transition = "opacity .4s ease";
    if(open){ p.style.transform = "translate3d(0,0,0)"; d.style.opacity = "1"; }
    else { p.style.transform = "translate3d(0,"+(-s.h)+"px,0)"; d.style.opacity = "0"; FBR.ctx = ""; fbGripSync();
      FBR.busy = setTimeout(function(){ if(FBR.ctx) return; p.hidden = true; d.hidden = true; p.style.transition = "none"; p.style.transform = ""; }, fbDur(Math.max(1, rest))*1000 + 30); }
    var block = function(ev){ if(!(ev.target.closest && ev.target.closest(".fb-grip,#fbPanel"))) return; ev.stopPropagation(); ev.preventDefault(); document.removeEventListener("click", block, true); };   // nur der Klick aus dem Wischen selbst (öffnet sonst noch einmal)
    document.addEventListener("click", block, true); setTimeout(function(){ document.removeEventListener("click", block, true); }, 350); }
  document.addEventListener("touchend", end, true); document.addEventListener("touchcancel", end, true);
})();
