// Etappen-Dauer: „12 Min.“, ab einer Stunde „5 Std. 43 Min.“ statt „343 Min.“ (Rundgang 21.12.2026, iPhone Navigation.dauer)
function legMin(m){ m = Math.max(1, Math.round(m)); return m < 60 ? m+" Min." : Math.floor(m/60)+" Std."+(m % 60 ? " "+(m % 60)+" Min." : ""); }
/* ---------- Inhalt: Tagesplan ---------- */
var legsList = lsGet("rp-legs")!=="0";
var VIAICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"4.5\" cy=\"15.5\" r=\"2\"/><circle cx=\"15.5\" cy=\"4.5\" r=\"2\"/><circle cx=\"11\" cy=\"12\" r=\"1.6\" fill=\"currentColor\"/><path d=\"M6 14c2-1 3.5-1.3 5-2M12.3 10.8c1-1.7 1.8-3.5 2.2-4.6\"/></svg>";
function viaBtn(i, v){ return isRO() ? "" : "<button type=\"button\" class=\"viab"+(v.length?" on":"")+"\" data-act=\"viaedit\" data-leg=\""+i+"\" title=\"Weg über Wegpunkte lenken\" aria-label=\"Wegpunkte setzen"+(v.length ? ", "+v.length+" gesetzt" : "")+"\">"+VIAICO+(v.length ? "<b>"+v.length+"</b>" : "")+"</button>"; }
var SUGICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M7.3 14.5h5.4M8 17h4M10 2.8a5 5 0 0 0-3 9c.6.5.9 1 .9 1.7v1h4.2v-1c0-.7.3-1.2.9-1.7a5 5 0 0 0-3-9z\"/></svg>";
var GRIPSVG = "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><circle cx=\"7\" cy=\"5\" r=\"1.6\"/><circle cx=\"13\" cy=\"5\" r=\"1.6\"/><circle cx=\"7\" cy=\"10\" r=\"1.6\"/><circle cx=\"13\" cy=\"10\" r=\"1.6\"/><circle cx=\"7\" cy=\"15\" r=\"1.6\"/><circle cx=\"13\" cy=\"15\" r=\"1.6\"/></svg>";
function renderAllDays(){
  var tk = todayKey(), tot = 0, dn = 0, body = "";
  days().forEach(function(d){
    var ids = ord(d.key).filter(function(x){ return !isHStop(x) && P(x); }), done = ids.filter(function(x){ return T().done[x]; }), J = (T().journal||{})[d.key] || {};
    tot += ids.length; dn += done.length;
    body += "<div class=\"sec adj\"><button type=\"button\" class=\"adh\" data-act=\"day\" data-day=\""+d.key+"\" aria-label=\""+esc(d.title)+" – Tag öffnen\"><span class=\"b"+yel(d)+"\" style=\"background:"+dayColor(d)+"\">"+d.n+"</span><span class=\"dt\"><b>"+esc(d.title)+(d.key===tk?" <em>Heute</em>":"")+"</b><small>"+(done.length ? done.length+" besucht" : ids.length ? "noch nichts besucht" : "noch leer")+(ids.length > done.length && !isRO() ? " · "+(ids.length-done.length)+" offen" : "")+(d.hint?" · "+esc(d.hint):"")+"</small></span>"+CHEV+"</button>";
    if(J.hl) body += "<p class=\"jhl\"><span class=\"star\">★</span> Highlight: <b>"+esc(J.hl)+"</b></p>";
    if(done.length) body += "<ul class=\"jlist\">"+jItems(done, d.key)+"</ul>";
    if(J.text) body += "<p class=\"note adtx\">"+esc(J.text)+"</p>";
    body += "</div>";
  });
  return "<div class=\"dh dhx\"><button type=\"button\" class=\"dhd\" data-act=\"daypop\" aria-label=\"Alle Tage – Tag wechseln\"><span class=\"dring\"><span class=\"b ab\" style=\"--dc:"+allDc()+"\"></span></span><span class=\"dht\"><h2>Alle Tage<svg class=\"dhchev\" viewBox=\"0 0 24 24\" aria-hidden=\"true\"><path d=\"m6 9 6 6 6-6\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg></h2><p>"+days().length+" Tage · "+tot+(tot===1?" Stopp":" Stopps")+(dn?" · "+dn+" besucht":"")+"</p></span></button></div>"+body;
}
/* Reise ohne Ziel (frisch angelegt): Hinweis im Planer, öffnet „Reise bearbeiten“ mit offenem Zielfeld */
function zielHint(){ var t = T(); if(isRO() || !t || (t.orte||[]).some(function(o){ return (o.n||"").trim(); })) return "";
  return "<button type=\"button\" class=\"zhint\" data-act=\"zieladd\">"+ic("pin", "ii")+"<span><b>Reiseziele eintragen</b><small>Städte mit Nächten, danach Flüge und Unterkünfte</small></span><em class=\"chev\">›</em></button>"; }
/* ---------- Planer: eigene Seite als Zeitleiste (Zeitraum, Ziele mit Nächten, Etappen, Flüge, Unterkünfte, Tage) und Einstellungen ---------- */
var PL = {open:false, v:"plan", leg:-1, from:"", days:{}, gm:{}, add:null, zo:{}};
var PLGEAR = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"3\"/><path d=\"M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z\"/></svg>";
var LMTRAIN = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"6\" y=\"3\" width=\"12\" height=\"14\" rx=\"3\"/><path d=\"M6 10h12M9 20.5l1.5-3.5M15 20.5l-1.5-3.5\"/><circle cx=\"9.3\" cy=\"13.6\" r=\".7\" fill=\"currentColor\"/><circle cx=\"14.7\" cy=\"13.6\" r=\".7\" fill=\"currentColor\"/></svg>";
var LMBUS = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"5\" y=\"3.5\" width=\"14\" height=\"14\" rx=\"2.5\"/><path d=\"M5 11h14M8 17.5V20M16 17.5V20M9 3.5v7.5\"/><circle cx=\"8.4\" cy=\"14.4\" r=\".7\" fill=\"currentColor\"/><circle cx=\"15.6\" cy=\"14.4\" r=\".7\" fill=\"currentColor\"/></svg>";
var PLMODES = [["car", "Auto"], ["train", "Zug"], ["bus", "Bus"], ["plane", "Flug"], ["ferry", "Fähre"]];
function plModeIc(m){ return m==="train" ? LMTRAIN : m==="bus" ? LMBUS : m==="plane" ? ic("plane") : m==="ferry" ? LMFERRY : LMCAR; }
function plModeName(m){ var r = PLMODES.filter(function(x){ return x[0]===m; })[0]; return r ? r[1] : "Auto"; }
function plLegMode(a, b){ return b.v || (hasLoc(a) && hasLoc(b) && dist(a, b) > 800e3 ? "plane" : "car"); }
/* grobe Dauer einer Etappe (keine Luftlinie gezeichnet, nur geschätzt): Straße/Schiene ≈ 1,2 × Entfernung */
function plDur(a, b, m){
  if(!hasLoc(a) || !hasLoc(b)) return ""; var km = dist(a, b) / 1000, h;
  if(m==="plane") h = 1.5 + km / 700; else h = km * 1.2 / ({train:110, bus:70, ferry:30}[m] || (km < 60 ? 50 : 95));
  if(h < 1) return Math.max(10, Math.round(h * 6) * 10)+" min";
  var r = Math.round(h * 2) / 2; return String(r).replace(".", ",")+" h";
}
function plOpen(v){
  var t = T(); if(!t || t.ziel || noTrip()) return;
  if(!PL.open) PL.ret = pgFrom();   // Verlauf: Schließen führt dorthin zurück, wo man herkam (z. B. Profil)
  rspClose(true); PL.dir = "";
  closeMenus(); closeChPage(); closeGsPage(); closeNtPage(); closeLsPage(); closeDcPage();
  if(profOpen){ profOpen = false; wmStop(); $("profView").hidden = true; }
  if(tab==="trip"){ tdraft = null; tab = sheetTab; renderSheet(); }
  PL.open = true; PL.v = v || "plan"; PL.from = v==="set" || v==="stay" ? "menu" : "plan"; PL.leg = -1;
  plRender(); var el = $("plView"); el.hidden = false; el.scrollTop = 0; document.body.classList.add("profopen"); navActive();
  setTimeout(plFit, 30);
}
/* Routenkarte des Planers = die Hauptkarte im Streifen über (Telefon) bzw. neben (Rechner) dem Planer: alle Ziele im Bild */
/* Telefon: der Planer deckt die Karte ganz zu (Vollbild) – dort bleibt die Karte unberührt stehen und muss beim Schließen nicht zurückfliegen
   (Ferdinand 09.12.2026: „Karte soll so stehen bleiben, wie sie war“ – vorher zoomte der Globus beim Schließen heraus und wieder hinein) */
var PLMAP = window.matchMedia("(min-width: 900px) and (min-height: 501px)");
function plFit(){
  if(!PL.open || !map || !PLMAP.matches) return; var t = T(), os = (t.orte||[]).filter(hasLoc); PL.fit = true;
  if(os.length > 1) return fitPoints(os, 1.6);
  if(os.length===1){ var c = os[0]; return fitPoints([{la:c.la+0.08, lo:c.lo+0.08}, {la:c.la-0.08, lo:c.lo-0.08}], 1.6); }
  fitDay();
}
function closePl(){ if(!PL.open) return; PL.open = false; PL.add = null; if(PL.fit){ PL.fit = false; if(!(PL.ret && PL.ret.pg==="map")) setTimeout(function(){ if(!PL.open) fitDay(); }, 0); } // Karte zeigt wieder den Tag statt aller Ziele (kam man von der Karte, stellt pgBack den alten Ausschnitt her)
  var el = $("plView"); el.hidden = true; el.innerHTML = ""; el.classList.remove("plb"); if(!ntPage && !profOpen) document.body.classList.remove("profopen"); navActive(); }
var plRT = 0;
function plRenderSoon(){ if(!PL.open || plRT) return; plRT = requestAnimationFrame(function(){ plRT = 0; var ae = document.activeElement; if(ae && $("plView").contains(ae) && /INPUT|TEXTAREA/.test(ae.tagName)) return; plRender(); }); }
function plRender(){
  var el = $("plView"); if(!el || !PL.open) return;
  if(PLHM || (PLH && PLH.d)){ PLHDIRTY = true; return; }   // Menü/Ziehen am Ziel liegt in #plView: erst danach neu zeichnen
  var t = T(); if(!t || t.ziel || noTrip()){ closePl(); return; }
  var ae = document.activeElement, gp = ae && el.contains(ae) && ae.getAttribute && ae.getAttribute("data-geo"), gv = gp ? ae.value : "", gr = gp && $("geo-"+gp.replace(".","-")) ? $("geo-"+gp.replace(".","-")).innerHTML : "";
  el.classList.toggle("plb", PL.v==="plan"); var st = el.scrollTop; el.innerHTML = "<div class=\"pf pl\">"+(/^set/.test(PL.v) ? plSetHTML(t) : PL.v==="stay" ? plStayHTML(t) : plHTML(t))+"</div>"; el.scrollTop = st; fillPhotos(el);
  if(gp){ var g2 = el.querySelector("[data-geo='"+gp+"']"); if(g2){ g2.value = gv; var r2 = $("geo-"+gp.replace(".","-")); if(r2) r2.innerHTML = gr; try { g2.focus({preventScroll:true}); } catch(e){ g2.focus(); } } }
}
function plHead(t, title, sub, gear){
  var back = PL.v!=="plan" && PL.from==="plan";
  // Kein Zahnrad mehr im Planer-Kopf (Ferdinand 20.12.2026): Reise-Einstellungen gehen über das Reise-Menü und die Reiseseite auf.
  return shHead(shBtn("plclose", back), esc(title), esc(sub), "");
}
/* Nächte eines Bereichs nach Unterkunft gruppieren: gebuchte Abschnitte und Lücken */
function plStaySegs(from, to){
  var out = [], g = null;
  for(var k = from; k < to; k = addD(k, 1)){ var h = nightAny(k), u = !h && nightWay(k), id = h ? h.id : u ? "~u" : "";
    if(g && g.id===id){ g.to = addD(k, 1); continue; } out.push(g = {id:id, h:h, u:u, from:k, to:addD(k, 1)}); }
  return out;
}
/* Unterkünfte als Unterseite des Planers (statt eigenem Reiter unten): Nächte-Leiste, Gebucht, Kandidaten */
function plStayHTML(t){ return plHead(t, "Unterkünfte", t.name || "Reise", false)+renderStay(); }
function plFlRow(f){ return "<div class=\"pl-fl\"><span class=\"pl-mi\">"+ic("plane")+"</span><span><b>"+esc(f.a.c+" → "+f.b.c)+(f.no ? " · "+esc(f.no) : "")+"</b><small>"+esc(dLbl(f.dd)+(f.dt ? " "+f.dt : "")+(f.at ? " → "+f.at : ""))+"</small></span></div>"; }
/* Planer „Reiseablauf zum Aufklappen“, Design „Reisefaden“ (Ferdinand 20.12.2026, Entwurf G · Variante 2; löst „Route und Tage“ vom 11.12. ab):
   EINE Liste in Reihenfolge der Reise. Links läuft eine Linie durch die Reise; jedes Ziel steht nur einmal da, als Karte mit nummeriertem Knoten
   (Name, Daten, Nächte − / +) und einer Zeile mit Angaben (Unterkunft offen / Name der Unterkunft · Tage · Stopps). Tipp auf die Angaben klappt
   das Ziel auf: darin „Unterkunft“ und „Tage“ mit eigener Überschrift. Zwischen den Karten die Fahrt (Verkehrsmittel, + Ziel dazwischen),
   vor dem ersten Ziel die Hinreise, nach dem letzten die Abreise (t.hinv / t.abv bzw. die eingetragenen Flüge). Kein runder Flug-Knopf mehr:
   Flugdaten trägt man über das Verkehrsmittel „Flug“ ein. Die Ziele bleiben .pl-zb unter .pl-tl (Halten/Ziehen: PLH), die Tage .pl-dw (SDRAG). */
function plZDef(t, o, n){ if(n < 2) return true; var k = todayKey(), f = o.from || t.start, e = o.to || t.end; return !t.opt && !!f && !!e && f <= k && k < e; }
function plZOpen(zk, def){ return zk in PL.zo ? !!PL.zo[zk] : def; }
function plHTML(t){
  var RO = isRO(), os = t.orte || [], n = os.length, chain = n > 1 && !t.opt && t.start && t.end, N = t.opt ? 0 : Math.max(0, nCount(t.start, t.end));
  var h = plHead(t, t.name || "Reise", "Planer", !isViewerOf(S.cur));
  var used = chain ? os.reduce(function(s, o){ return s + (o.from && o.to ? Math.max(0, nCount(o.from, o.to)) : 0); }, 0) : N;
  var ns = t.opt ? [] : stayNights(), nb = ns.filter(function(D){ return nightAny(D.key); }).length;
  var sub = t.opt ? "Termin noch offen" : [rangeLabel(t.start, t.end), nLbl(N)+(chain ? (used < N ? ", "+used+" von "+N+" verteilt" : ", alle verteilt") : "")].filter(Boolean).join(" · ");
  h += "<div class=\"pl-rh\"><b>Reiseablauf</b><span>"+esc(sub)+"</span></div>";
  if(!t.opt && N && chain && used < N) h += "<div class=\"pl-prog\" role=\"progressbar\" aria-valuemin=\"0\" aria-valuemax=\""+N+"\" aria-valuenow=\""+used+"\"><i style=\"width:"+Math.round(used/N*100)+"%\"></i></div>";
  // Flüge einordnen: vor dem ersten Ziel (Hinreise), am Wechseltag (statt Fahrt), im Ziel, nach dem letzten Ziel (Abreise)
  var fls = (t.flights||[]).slice().sort(flSort), top = [], bot = [], leg = {}, inZ = {};
  fls.forEach(function(f){
    if(!n){ top.push(f); return; }
    for(var i = 1; i < n; i++) if(os[i].from && f.dd===os[i].from){ (leg[i] = leg[i] || []).push(f); return; }
    var f0 = os[0].from || t.start, lt = os[n-1].to || t.end;
    if(f.dd <= f0) top.push(f); else if(f.dd >= lt) bot.push(f);
    else { var zi = 0; os.forEach(function(o, j){ if(o.from && o.from <= f.dd) zi = j; }); (inZ[zi] = inZ[zi] || []).push(f); }
  });
  var plus = function(i){ return RO ? "" : "<button type=\"button\" class=\"pl-plus\" data-act=\"pladd\" data-i=\""+i+"\" aria-label=\"Ziel dazwischen einfügen\">"+PLUSSVG+"</button>"; };
  var modes = function(key, m){ return "<div class=\"pl-modes\" role=\"group\" aria-label=\"Verkehrsmittel\">"+PLMODES.map(function(x){ return "<button type=\"button\" data-act=\"plmode\" data-i=\""+key+"\" data-v=\""+x[0]+"\" aria-pressed=\""+(x[0]===m)+"\"><i>"+plModeIc(x[0])+"</i><span>"+x[1]+"</span></button>"; }).join("")+"</div>"+
    (m==="plane" ? "<button type=\"button\" class=\"pl-flin\" data-act=\"plfl\">"+ic("plane", "ii")+"<span>Flugdaten eintragen</span><em class=\"chev\">›</em></button>" : ""); };
  // Hinreise / Abreise: eingetragene Flüge, sonst das gewählte Verkehrsmittel (oder „wählen“); Beobachter sehen nur, was eingetragen ist
  var ends = function(key, lbl, fl, m, tm){
    if(!n || (RO && !fl.length && !m)) return "";
    // Hinreise/Abreise als eigene Karte am Faden mit zartem Akzentton (Ferdinand 20.12.2026, Vorschlag 1 · Hintergrund C): Knoten am Anfang/Ende
    // der Linie, links die Beschriftung, daneben das Verkehrsmittel bzw. der eingetragene Flug; ohne Wahl gestrichelter Rahmen mit „wählen“.
    var o = "<div class=\"pl-li pl-legw pl-end"+(fl.length || m ? "" : " pl-end0")+"\" data-end=\""+key+"\">";
    if(fl.length) o += "<div class=\"pl-ecard\"><span class=\"pl-mi\">"+ic("plane")+"</span><small class=\"pl-el\">"+lbl+"</small><span class=\"pl-efl\">"+fl.map(plFlRow).join("")+"</span></div>";
    else o += "<button type=\"button\" class=\"pl-leg pl-ecard\" data-act=\"plleg\" data-i=\""+key+"\" aria-expanded=\""+(PL.leg===key)+"\" aria-label=\""+lbl+": "+(m ? plModeName(m) : "noch nicht gewählt")+"\""+(RO ? " disabled" : "")+"><span class=\"pl-mi"+(m ? "" : " pl-mi0")+"\">"+(m ? plModeIc(m) : ic("plus"))+"</span><small class=\"pl-el\">"+lbl+"</small><span>"+(m ? "<b>"+esc(plModeName(m))+"</b>" : "<u>wählen</u>")+(tm ? "<em> · "+esc(tm)+"</em>" : "")+(RO ? "" : "<i class=\"pl-lch\" aria-hidden=\"true\">"+CHEV+"</i>")+"</span></button>";
    o += "</div>"; if(PL.leg===key && !RO && !fl.length) o += modes(key, m || "");
    return o; };
  var full = chain && used >= N;
  var own = (!t.opt && n) ? ortOwn(os.map(function(o){ return {id:o.id, from:o.from || t.start, to:o.to || t.end}; }), t.start, t.end) : {};
  // ---- Reisefaden ----
  h += "<div class=\"pl-tl pl-rf"+(n ? "" : " pl-rf0")+"\">";
  if(!n) top.forEach(function(f){ h += "<div class=\"pl-li\">"+plFlRow(f)+"</div>"; });
  if(!n) h += RO ? "<p class=\"empty\">Noch keine Reiseziele.</p>" : PL.add===0 ? plAddIn(0) : "<button type=\"button\" class=\"pl-first\" data-act=\"pladd\" data-i=\"0\"><span class=\"pl-mi\">"+ic("pin", "ii")+"</span><span><b>Erstes Reiseziel eintragen</b><small>Stadt suchen, Nächte verteilen</small></span></button>";
  h += ends("hin", "Hinreise", top, t.hinv, t.arr ? "Ankunft "+t.arr : "");
  os.forEach(function(o, i){
    if(i > 0){ // Fahrt zwischen zwei Zielen
      var a = os[i-1];
      if(leg[i]) h += "<div class=\"pl-li pl-legw\">"+leg[i].map(plFlRow).join("")+plus(i)+"</div>";
      else { var m = plLegMode(a, o), du = plDur(a, o, m);
        h += "<div class=\"pl-li pl-legw\"><button type=\"button\" class=\"pl-leg\" data-act=\"plleg\" data-i=\""+i+"\" aria-expanded=\""+(PL.leg===i)+"\" aria-label=\""+esc((a.n||"")+" → "+(o.n||"")+": "+plModeName(m)+(du ? ", ca. "+du : ""))+"\""+(RO ? " disabled" : "")+"><span class=\"pl-mi\">"+plModeIc(m)+"</span><span><b>"+esc(plModeName(m))+"</b>"+(du ? " · ca. "+esc(du) : "")+(RO ? "" : "<i class=\"pl-lch\" aria-hidden=\"true\">"+CHEV+"</i>")+"</span></button>"+plus(i)+"</div>";
        if(PL.leg===i && !RO) h += modes(i, m); }
    }
    if(i > 0 && PL.add===i && !RO) h += plAddIn(i);
    var from = o.from || t.start, to = o.to || t.end, nn = t.opt ? 0 : Math.max(0, nCount(from, to));
    // Inhalt des Ziels: Unterkunft, dann Tage (mit Flügen im Ziel und Gemerkt)
    var zk = S.cur+":"+(o.id || o.n || i), zdays = days().filter(function(D){ return n===1 || own[D.key]===o.id; });
    var segs = !t.opt && nn ? plStaySegs(from, to) : [], zmiss = segs.filter(function(s){ return !s.h && !s.u; }).length, bu = "", bt = "";
    segs.forEach(function(s){
      var a1 = nCount(t.start, s.from) + 1, b1 = nCount(t.start, s.to);
      if(s.h) bu += "<button type=\"button\" class=\"pl-zr\" data-act=\"plstay\" data-zi=\""+i+"\" data-hid=\""+esc(s.h.id)+"\""+(RO ? " disabled" : "")+"><span class=\"pl-mi\">"+icon("hotel", "ii")+"</span><span><b>"+esc(s.h.n)+"</b><small>"+nLbl(nCount(s.from, s.to))+" gebucht</small></span>"+(RO ? "" : "<em class=\"chev\">›</em>")+"</button>";
      else if(s.u) bu += "<button type=\"button\" class=\"pl-zr way\" data-act=\"plstay\" data-zi=\""+i+"\""+(RO ? " disabled" : "")+"><span class=\"pl-mi\">"+ic("route", "ii")+"</span><span><b>Unterwegs</b><small>"+(a1===b1 ? "Nacht "+a1 : "Nacht "+a1+"–"+b1)+" · keine Unterkunft nötig</small></span>"+(RO ? "" : "<em class=\"chev\">›</em>")+"</button>";
      else if(!RO) bu += "<button type=\"button\" class=\"pl-zr miss\" data-act=\"plstay\" data-zi=\""+i+"\" data-f=\""+s.from+"\" data-t=\""+s.to+"\"><span class=\"pl-mi\">"+icon("hotel", "ii")+"</span><span><b>"+(a1===b1 ? "Nacht "+a1 : "Nacht "+a1+"–"+b1)+"</b><small>noch keine Unterkunft</small></span><em class=\"pl-such\">Suchen</em></button>";
    });
    (inZ[i]||[]).forEach(function(f){ bt += plFlRow(f); });
    if(!RO) bt += plGmHTML(o, i, os);
    zdays.forEach(function(D){ bt += plDayRow(t, D); });
    var has = !!(bu || bt), op = has && plZOpen(zk, plZDef(t, o, n));
    // Angaben am Ziel: Unterkunft (offen = Akzent, sonst Name) · Tage · Stopps
    var hn = segs.filter(function(s){ return s.h; }).map(function(s){ return s.h.n; }).filter(function(x, j, arr){ return arr.indexOf(x)===j; });
    var stops = zdays.reduce(function(sm, D){ return sm + (t.order[D.key]||[]).filter(function(id){ return P(id) && !isHStop(id); }).length; }, 0);
    var sm = (zmiss && !RO ? "<b>Unterkunft offen</b>" : hn.length ? "<i>"+esc(hn[0])+(hn.length > 1 ? " +"+(hn.length - 1) : "")+"</i>" : "");
    if(zdays.length) sm += (sm ? " · " : "")+zdays.length+(zdays.length===1 ? " Tag" : " Tage")+" · "+(stops ? stops+(stops===1 ? " Stopp" : " Stopps") : "noch leer");
    h += "<div class=\"pl-zb pl-zs"+(op ? " open" : "")+"\" data-i=\""+i+"\"><span class=\"pl-kno\" aria-hidden=\"true\">"+(i + 1)+"</span><div class=\"pl-zh\""+(chain && !RO ? " data-plh=\"1\" title=\"Gedrückt halten: Menü, dann ziehen zum Verschieben\"" : "")+">"+
      "<span class=\"pl-rn\"><b>"+esc(o.n || "Ziel")+"</b><small>"+esc(t.opt ? "Termin offen" : !chain ? "ganze Reise · "+dLbl(from)+" – "+dLbl(to) : dLbl(from)+" – "+dLbl(to))+"</small></span>"+
      (chain && !RO ? "<span class=\"nn-st\"><button type=\"button\" data-act=\"plnn\" data-i=\""+i+"\" data-d=\"-1\" aria-label=\"Eine Nacht weniger\""+(nn ? "" : " disabled")+">−</button><b aria-live=\"polite\">"+nn+"<small>"+(nn===1 ? "Nacht" : "Nächte")+"</small></b><button type=\"button\" data-act=\"plnn\" data-i=\""+i+"\" data-d=\"1\" aria-label=\"Eine Nacht mehr\""+(full ? " disabled" : "")+">+</button></span>" : (!t.opt ? "<span class=\"pl-nn\">"+nLbl(nn)+"</span>" : ""))+"</div>"+
      (has ? "<button type=\"button\" class=\"pl-zsum\" data-act=\"plzt\" data-k=\""+esc(zk)+"\" aria-expanded=\""+op+"\" title=\""+(op ? "Einklappen" : "Ausklappen")+"\"><span>"+sm+"</span><i class=\"pl-zch\" aria-hidden=\"true\">"+CHEV+"</i></button>" : "")+
      (op ? "<div class=\"pl-zi\">"+(bu ? "<div class=\"pl-gl\">Unterkunft</div>"+bu : "")+(bt ? "<div class=\"pl-gl\">Tage</div>"+bt : "")+"</div>" : "")+"</div>";
  });
  if(n && !RO && PL.add===n) h += plAddIn(n);
  h += ends("ab", "Abreise", bot, t.abv, t.dep ? "Abreise "+t.dep : "");
  h += "</div>";
  // ---- runde Knöpfe mit Text darunter (ohne Flug: der steht als Hinreise/Abreise/Fahrt am Reisefaden) ----
  var rk = function(cls, attrs, icn, lbl, bdg){ return "<button type=\"button\" class=\"pl-addz"+cls+"\" "+attrs+"><i class=\"pl-rk\">"+icn+"</i><span>"+lbl+"</span>"+(bdg ? "<em class=\"pl-bdg\" aria-hidden=\"true\">"+bdg+"</em>" : "")+"</button>"; };
  var sc = !t.opt && N && !RO ? stayCands().length : 0, stTx = nb+" von "+N+" gebucht"+(sc ? " · "+(sc===1 ? "1 Kandidat" : sc+" Kandidaten") : "");
  var ad = (RO ? "" : (n && PL.add!==n ? rk("", "data-act=\"pladd\" data-i=\""+n+"\" aria-label=\"Reiseziel hinzufügen\"", PLUSSVG, "Reiseziel") : "")+(n ? "" : rk(" g", "data-act=\"plfl\" aria-label=\"Flug eintragen\"", ic("plane", "ii"), "Flug")))+
    (!t.opt && N ? rk(" g", "data-act=\"plstays\" aria-label=\"Unterkünfte, "+esc(stTx)+"\" title=\""+esc(stTx)+"\"", icon("hotel", "ii"), "Unterkünfte", sc) : "")+
    (RO ? "" : rk(" g", "data-act=\"plrng\" aria-label=\""+(t.opt ? "Zeitraum wählen" : "Zeitraum ändern")+"\"", ic("cal", "ii"), "Zeitraum"));
  if(ad) h += "<div class=\"pl-adds\">"+ad+"</div>";
  var rest = n > 1 ? days().filter(function(D){ return !own[D.key]; }) : [];
  if(rest.length) h += "<div class=\"pl-rest\"><div class=\"pl-zn\"><b>Noch ohne Ziel · Nächte mit + bei einem Ziel verteilen</b></div><div class=\"pl-zi\">"+rest.map(function(D){ return plDayRow(t, D); }).join("")+"</div></div>";
  return h;
}
var PLUSSVG = "<svg viewBox=\"0 0 20 20\" aria-hidden=\"true\"><path d=\"M10 4v12M4 10h12\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\"/></svg>";
function plDayRow(t, D){
  var ids = (t.order[D.key]||[]).filter(function(id){ return P(id) && !isHStop(id); }), nm = ids.slice(0, 3).map(function(id){ return P(id).n; }).join(", "), op = !!PL.days[D.key], RO = isRO();
  var h = "<div class=\"pl-dw"+(op ? " open" : "")+"\" data-day=\""+D.key+"\"><button type=\"button\" class=\"pl-day\" data-act=\"pltog\" data-day=\""+D.key+"\" aria-expanded=\""+op+"\"><span class=\"b"+yel(D)+"\" style=\"background:"+dayColor(D)+"\">"+D.n+"</span><span><b>"+esc(D.wd+" "+shortD(D.key))+"</b><small"+(ids.length ? "" : " class=\"empty\"")+">"+esc(ids.length ? ids.length+(ids.length===1 ? " Stopp" : " Stopps")+(op ? "" : " · "+nm) : "noch leer")+"</small></span><em class=\"chev pl-dchev\">›</em></button>";
  if(op){
    h += "<div class=\"pl-sl\">"+ids.map(function(id){ var p = P(id), tm = timeOf(id), dn = t.done[id];
      return "<div class=\"pl-st"+(dn ? " done" : "")+"\" data-id=\""+esc(id)+"\">"+(RO ? "" : "<span class=\"pl-sg\" aria-label=\"Ziehen, um den Stopp zu verschieben\">"+GRIPSVG+"</span>")+"<span class=\"pl-si\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"pl-sn\"><b>"+esc(p.n)+"</b>"+(tm ? "<small>"+esc(tm)+"</small>" : "")+"</span></div>"; }).join("")+
      (ids.length ? "" : "<p class=\"pl-se\">Noch keine Stopps"+(RO ? "" : " – Stopps aus anderen Tagen hierher ziehen")+"</p>")+"</div>"+
      "<button type=\"button\" class=\"pl-dmap\" data-act=\"plday\" data-day=\""+D.key+"\">"+ic("pin", "ii")+"Tag auf der Karte planen<em class=\"chev\">›</em></button>";
  }
  return h+"</div>";
}
/* Gemerkt je Ziel: offene Wünsche gehören zum nächsten Ziel (≤ 100 km); bei nur einem Ziel alle */
function plGm(o, os){
  return wishes().filter(function(p){ if(os.length===1) return true; if(!hasLoc(p) || !hasLoc(o)) return false; var best = null, bd = 100000; os.forEach(function(x){ if(!hasLoc(x)) return; var d = dist(x, p); if(d < bd){ bd = d; best = x; } }); return best===o; });
}
function plGmHTML(o, i, os){
  var ws = plGm(o, os), key = o.id || "i"+i, op = !!PL.gm[key]; if(!ws.length) return "";
  var h = "<div class=\"pl-gmw"+(op ? " open" : "")+"\"><button type=\"button\" class=\"pl-zr pl-gm\" data-act=\"plgm\" data-k=\""+esc(key)+"\" aria-expanded=\""+op+"\"><span class=\"pl-mi\">"+ic("save", "ii")+"</span><span><b>Gemerkt · "+ws.length+"</b><small>"+(op ? "Am Griff auf einen Tag ziehen" : esc(ws.slice(0, 3).map(function(p){ return p.n; }).join(", ")))+"</small></span><em class=\"chev pl-dchev\">›</em></button>";
  if(op) h += "<div class=\"pl-sl pl-gml\">"+ws.map(function(p){ return "<div class=\"pl-st wish\" data-id=\""+esc(p.id)+"\"><span class=\"pl-sg\" aria-label=\"Auf einen Tag ziehen\">"+GRIPSVG+"</span><span class=\"pl-si\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><span class=\"pl-sn\"><b>"+esc(p.n)+"</b></span></div>"; }).join("")+"</div>";
  return h+"</div>";
}
/* Stopp im Planer verschieben: gleicher Tag = Reihenfolge, anderer Tag = moveToDay und dann an die gezogene Stelle */
function plMoveStop(id, to, idx){
  var from = dayOf(id); if(!dayByKey(to) || isRO() || !P(id)) return false;
  if(!from){ plan(id, to, idx >= 1e3 ? null : Math.min(idx, ord(to).length)); PL.days[to] = true; dirty(); renderAll(); return dayOf(id)===to; }
  if(from===to){ var a = ord(to), i0 = a.indexOf(id); a.splice(i0, 1); a.splice(Math.max(0, Math.min(idx, a.length)), 0, id); save(); }
  else { if(!moveToDay(id, to)) return false; var b = ord(to); b.splice(b.indexOf(id), 1); b.splice(Math.max(0, Math.min(idx, b.length)), 0, id); save(); PL.days[to] = true; }
  dirty(); renderAll(); return true;
}
/* Ziehen am Griff: schwebende Kopie folgt dem Finger, Ziel ist der Tag unter dem Finger (auch zugeklappt), Rand scrollt */
var SDRAG = null;
document.addEventListener("pointerdown", function(ev){
  var g = ev.target.closest && ev.target.closest("#plView .pl-sg"); if(!g) return; var row = g.closest(".pl-st"); if(!row) return;
  ev.preventDefault(); var r = row.getBoundingClientRect(), gh = row.cloneNode(true);
  gh.className = "pl-st pl-ghost"; gh.style.width = r.width+"px"; gh.style.left = r.left+"px"; gh.style.top = r.top+"px"; document.body.appendChild(gh);
  SDRAG = {id:row.getAttribute("data-id"), pid:ev.pointerId, row:row, gh:gh, dy:ev.clientY - r.top, tgt:null, idx:0};
  row.classList.add("ph"); try{ g.setPointerCapture(ev.pointerId); }catch(e){}
}, true);
document.addEventListener("pointermove", function(ev){
  var D = SDRAG; if(!D || ev.pointerId!==D.pid) return; ev.preventDefault();
  D.gh.style.top = (ev.clientY - D.dy)+"px";
  var pv = $("plView"), pr = pv.getBoundingClientRect(); if(ev.clientY < pr.top + 70) pv.scrollTop -= 10; else if(ev.clientY > pr.bottom - 70) pv.scrollTop += 10;
  D.gh.style.visibility = "hidden"; var el = document.elementFromPoint(ev.clientX, ev.clientY); D.gh.style.visibility = "";
  var dw = el && el.closest && el.closest("#plView .pl-dw");
  if(D.tgt && D.tgt!==dw) D.tgt.classList.remove("drop"); D.tgt = dw || null; if(!dw) return; dw.classList.add("drop");
  var rows = [].slice.call(dw.querySelectorAll(".pl-st:not(.ph)")), n = 0; rows.forEach(function(x){ var q = x.getBoundingClientRect(); if(ev.clientY > q.top + q.height/2) n++; });
  D.idx = dw.classList.contains("open") ? n : 1e3;
}, true);
function sdragEnd(ev){
  var D = SDRAG; if(!D || (ev && ev.pointerId!==D.pid)) return; SDRAG = null; D.gh.remove(); D.row.classList.remove("ph");
  if(D.tgt){ D.tgt.classList.remove("drop"); if(ev && ev.type==="pointerup") plMoveStop(D.id, D.tgt.getAttribute("data-day"), D.idx); }
}
document.addEventListener("pointerup", sdragEnd, true);
document.addEventListener("pointercancel", sdragEnd, true);
/* Reise-Einstellungen (Entwurf A, Ferdinand 07.12.): Übersicht mit Zeilen, Personen je Bereich auf eigener Seite, Einladen mit einem Feld */
function rsLi(act, attrs, left, title, sub, right){ return "<"+(act ? "button type=\"button\" data-act=\""+act+"\""+(attrs||"") : "div")+" class=\"rs-li\">"+left+"<span class=\"rs-tx\"><b>"+title+"</b>"+(sub ? "<small>"+sub+"</small>" : "")+"</span>"+(right||"")+"</"+(act ? "button" : "div")+">"; }
/* Was Beobachter sehen (Ferdinand 10.12.2026, F3/F5): Plan „Nur Erlebtes“ (Standard) · „Erlebtes und heute“ · „Ganzer Plan“, dazu
   „Zuletzt aktiv“ und „Ort von heute“ (Standard an). Gilt für alle Beobachter der Reise; Mitreisende sehen immer alles. */
function obsvHTML(t){ var c = obsCfg(t);
  var rd = function(v, ti, su){ return rsLi("obsvplan", " data-v=\""+v+"\" role=\"radio\" aria-checked=\""+(c.plan===v)+"\"", "", ti, su, "<span class=\"frl-ck\"></span>"); };
  var sw = function(k, ti, su){ return "<div class=\"rs-li\"><span class=\"rs-tx\"><b>"+ti+"</b><small>"+su+"</small></span>"+frlSw("obsvsw\" data-v=\""+k, c[k], ti)+"</div>"; };
  return "<div class=\"ag-lbl rs-lbl\">Was Beobachter sehen</div><div class=\"rs-isl obsv\" role=\"radiogroup\" aria-label=\"Plan für Beobachter\">"+
    rd("done", "Nur Erlebtes", "Besuchte Orte, Fotos und Tagebuch. Kommende Stopps bleiben verborgen.")+
    rd("today", "Erlebtes und heute", "Dazu die Stopps von heute, ohne Uhrzeit.")+
    rd("all", "Ganzer Plan", "Auch alle kommenden Tage.")+"</div>"+
    "<div class=\"rs-isl obsv\">"+sw("akt", "Zuletzt aktiv", "z. B. „vor 2 Std. aktiv“")+sw("ort", "Ort von heute", "Stadt aus Besuchen und Fotos")+sw("erin", "Abends erinnern", "Um 19 Uhr Ortszeit, wenn Beobachter heute noch nichts sehen")+"</div>"+
    "<p class=\"note\">Private Orte und Fotos sehen Beobachter nie. Mitreisende sehen immer den ganzen Plan.</p>"; }
function rsIc(n){ return "<span class=\"rs-ic\">"+ic(n)+"</span>"; }
var RSCH = "<em class=\"rs-ch\" aria-hidden=\"true\">›</em>";
function rsName(id, u){ var m = META[id] || {}, f = FR.friends.filter(function(x){ return x.uid===u; })[0]; if(f && f.name) return atn(f.name); if(INVN[u]) return atn(INVN[u]);
  if(u && !(u in INVN) && fbDb){ INVN[u] = ""; fbDb.collection("profiles").doc(u).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ INVN[u] = pv.name; shRefresh(); } }, function(){}); }
  return (m.memberEmails||{})[u] || "Unbekannt"; }
function rsAv(nm){ return "<span class=\"rs-av\">"+esc((String(nm).replace("@","")[0]||"?").toUpperCase())+"</span>"; }
function rsPeople(id){ var m = META[id] || {}, vw = m.viewers||[], vi = m.viewInvites||[], ord = {owner:0, admin:1, member:2};
  return {mates:(m.members||[]).filter(function(u){ return vw.indexOf(u) < 0; }).sort(function(a, b){ return ord[roleOf(id, a)] - ord[roleOf(id, b)]; }),
    obs:(m.members||[]).filter(function(u){ return vw.indexOf(u) > -1; }),
    invM:(m.invites||[]).filter(function(e){ return vi.indexOf(e) < 0; }), invV:(m.invites||[]).filter(function(e){ return vi.indexOf(e) > -1; })}; }
function rsCount(n, k){ return (n===1 ? "1 Person" : n+" Personen")+(k ? " · "+k+" eingeladen" : ""); }
function plSetHTML(t){
  var id = S.cur, m = META[id], RO = isViewerOf(id), man = canManage(id), share = !!(acct.user && m);
  var back = shBtn("plclose", true), sub = esc(t.name || "Reise");
  var P = share ? rsPeople(id) : {mates:[], obs:[], invM:[], invV:[]};
  var stack = function(us){ return us.length ? "<span class=\"rs-stack\">"+us.slice(0, 3).map(function(u){ return rsAv(rsName(id, u)); }).join("")+"</span>" : ""; };
  if(PL.v==="setm" || PL.v==="setv"){
    var mv = PL.v==="setm", us = mv ? P.mates : P.obs, inv = mv ? P.invM : P.invV, canInv = share && (mv ? man : !RO);
    var h = shHead(back, mv ? "Mitreisende" : "Beobachter", sub, canInv ? "<button type=\"button\" class=\"sh-x rs-plus\" data-act=\"rsinv\" data-v=\""+(mv ? "member" : "viewer")+"\" aria-label=\""+(mv ? "Mitreisende" : "Beobachter")+" einladen\">"+ic("plus")+"</button>" : "");
    var RL = {owner:"Besitzer", admin:"Admin", member:"Mitreisend", viewer:""};
    var rows = us.map(function(u){ var nm = rsName(id, u), mg = canManageUid(id, u), r = roleOf(id, u);
      return rsLi(mg ? "rsrole" : "", mg ? " data-uid=\""+esc(u)+"\"" : "", rsAv(nm), esc(nm)+(u===acct.user.uid ? " <small class=\"rs-du\">(du)</small>" : ""), "", (RL[r] ? "<span class=\"rs-v\">"+RL[r]+"</span>" : "")+(mg ? RSCH : "")); })
      .concat(inv.map(function(em){ var f = FR.friends.filter(function(x){ return x.email===em; })[0], can = mv ? man : !RO;
        return rsLi(can ? "rsinvm" : "", can ? " data-mail=\""+esc(em)+"\"" : "", rsIc("mail"), esc(f ? atn(f.name) : em), "eingeladen", can ? RSCH : ""); }));
    h += rows.length ? "<div class=\"rs-isl rs-list\">"+rows.join("")+"</div>" : "<p class=\"note rs-none\">"+(mv ? "Noch keine Mitreisenden." : "Noch keine Beobachter.")+(canInv ? " Mit + lädst du jemanden ein." : "")+"</p>";
    h += "<p class=\"note\">"+(mv ? "Mitreisende planen mit. Admins verwalten zusätzlich Personen, Name und Status. Löschen kann nur der Besitzer." : "Beobachter sehen die Reise und können kommentieren, aber nichts ändern.")+"</p>";
    if(!mv && !RO) h += obsvHTML(t);
    return h;
  }
  if(PL.v==="setl"){ return shHead(back, "Link zum Mitverfolgen", sub, "")+(m && isOwnerOf(id) ? vlBlock(id, m) : ""); }
  // Übersicht
  var h3 = shHead(shBtn("plclose", PL.from==="plan"), "Reise-Einstellungen", sub, "");
  // Titelbild groß über dem Namen, „Ändern“ als Glas-Kapsel im Bild (Ferdinand 07.12.)
  var cvp = tripCover(id);
  h3 += "<div class=\"rs-hero"+(cvp ? "" : " lt")+"\" style=\"--cc:"+tripColor(id)+"\">"+(cvp ? "<img data-ph=\""+esc(cvp)+"\" alt=\"\">" : "<i>"+esc(tripInitials(t.name))+"</i>")+
    "<button type=\"button\" class=\"rs-cvchg\" data-act=\"pfcvopen\" data-trip=\""+esc(id)+"\" aria-label=\"Titelbild ändern\">"+ic("camera")+"<span>Ändern</span></button></div>";
  h3 += "<div class=\"ag-lbl rs-lbl\">Name</div><label class=\"nw-name pl-nm\"><input type=\"text\" data-plname=\"1\" value=\""+esc(t.name)+"\" maxlength=\"60\" autocomplete=\"off\" enterkeyhint=\"done\" aria-label=\"Name der Reise\""+(man ? "" : " disabled")+"></label>";
  // Status direkt unter Bild und Name, als Statuszeile mit Knopf; Wechsel nur nach Rückfrage (Ferdinand 20.12.2026)
  var stn = tripStatus(t), dn = stn==="done";
  h3 += "<div class=\"ag-lbl rs-lbl\">Status</div><div class=\"rs-isl rs-st\"><div class=\"rs-li\"><span class=\"rs-ic rs-sti"+(dn ? "" : " on")+"\">"+ic(dn ? "ok" : "plane")+"</span>"+
    "<span class=\"rs-tx\"><b>"+(dn ? "Abgeschlossen" : "Aktiv")+"</b><small>"+(dn ? "Bei den vergangenen Reisen" : stn==="now" ? "Läuft gerade" : TSTAT[stn] || "Aktuell")+"</small></span>"+
    (man ? "<button type=\"button\" class=\"rs-stbtn\" data-act=\"pffin\" data-trip=\""+esc(id)+"\">"+(dn ? "Wieder öffnen" : "Abschließen")+"</button>" : "")+"</div></div>";
  if(!man && !RO) h3 += "<p class=\"note\">Name und Status ändern nur Admins und der Besitzer.</p>";
  h3 += "<div class=\"ag-lbl rs-lbl\">Personen</div><div class=\"rs-isl\">"+
    rsLi("rsgo", " data-v=\"setm\"", rsIc("friends"), "Mitreisende", share ? rsCount(P.mates.length, P.invM.length) : "Melde dich an, um Reisen zu teilen", stack(P.mates)+RSCH)+
    rsLi("rsgo", " data-v=\"setv\"", rsIc("eye"), "Beobachter", share ? (P.obs.length || P.invV.length ? rsCount(P.obs.length, P.invV.length) : "Noch niemand") : "Sehen mit, ändern nichts", stack(P.obs)+RSCH)+"</div>";
  if(share && !RO && !t.ziel) h3 += "<div class=\"ag-lbl rs-lbl\">Chat</div><div class=\"rs-isl\">"+rsLi("rcopen", " data-trip=\""+esc(id)+"\"", rsIc("comment"), "Reisechat", rcSub(id), RSCH)+"</div>";
  if(RO) h3 += "<p class=\"note\">Du bist <b>Beobachter</b>: Du siehst Plan, Tagebuch und Fotos und kannst kommentieren, aber nichts ändern.</p>";
  if(share && isOwnerOf(id)){ var nrq = VL.req.filter(function(r){ return r.trip===id; }).length;
    h3 += "<div class=\"ag-lbl rs-lbl\">Teilen</div><div class=\"rs-isl\">"+rsLi("rsgo", " data-v=\"setl\"", rsIc("share"), "Link zum Mitverfolgen", m.vlink ? "An"+(nrq ? " · "+nrq+(nrq===1 ? " Anfrage" : " Anfragen") : "") : "Aus", RSCH)+"</div>"; }
  // Offline-Paket (früher in der alten Reise-Detailkarte, die am 08.12.2026 entfiel)
  if(!RO && id===S.cur) h3 += "<div class=\"ag-lbl rs-lbl\">Offline</div>"+offHTML();
  if(canDelTrip(id)) h3 += "<div class=\"row tf-del pl-del\"><button type=\"button\" class=\"btn deltrip\" data-act=\"pfdel\" data-trip=\""+esc(id)+"\">"+ic("del")+"Reise löschen</button></div>";
  else if(share && m.owner && !isOwnerOf(id)) h3 += "<div class=\"row tf-del pl-del\"><button type=\"button\" class=\"btn deltrip\" data-act=\"mleave\" data-trip=\""+esc(id)+"\">Reise verlassen</button></div>";
  return h3;
}
/* Menü an einer Person: Rolle (nur Mitreisende) und Entfernen */
function rsRoleMenu(u, btn){
  var id = S.cur, m = META[id] || {}, r = roleOf(id, u), it = function(act, lbl, on, x){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+act+"\" data-uid=\""+esc(u)+"\""+(x||"")+"><span class=\"cm-t\"><b>"+lbl+"</b></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  var h = r==="viewer" ? "" : it("madmin", "Admin", r==="admin", " data-v=\"admin\"")+it("madmin", "Mitreisend", r==="member", " data-v=\"member\"");
  h += it("mremove", "Aus der Reise entfernen", false);
  jpPopover(id, btn, h, "rsrole");
}
function rsInvMenu(mail, btn){ jpPopover(S.cur, btn, "<button type=\"button\" role=\"menuitem\" data-act=\"minvdel\" data-mail=\""+esc(mail)+"\"><span class=\"cm-t\"><b>Einladung zurückziehen</b></span></button>", "rsinv"); }
/* Einladen als Bereich von unten (Entwurf B, Ferdinand 20.12.2026): Umschalter Mitreisende/Beobachter, Suche nach Name oder E-Mail,
   Personen antippen = auswählen (mehrere), Abschnitt „Ausgewählt“ bleibt auch beim Suchen oben, „Einladung senden“ lädt alle auf einmal ein.
   Schon Beteiligte und Eingeladene erscheinen nicht. Normale Mitreisende laden nur Beobachter ein (F2, 07.12.). */
var INVP = null, IVPMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
function invpOpen(role){ var id = S.cur; if(!META[id] || isViewerOf(id)) return; var t = T();
  INVP = {id:id, role:role==="viewer" || !canManage(id) ? "viewer" : "member", sel:{}, ord:[], q:"", nach:!!(t && t.nach)}; if(INVP.nach) INVP.role = "member"; invpRender(true); }
function invpClose(){ INVP = null; var el = $("invPop"); if(el) el.hidden = true; }
function invpTaken(mail, uid){ var m = META[INVP.id] || {}; return mail===myMail() || (m.invites||[]).indexOf(mail) > -1 || !!uid && ((m.members||[]).indexOf(uid) > -1 || (m.viewers||[]).indexOf(uid) > -1 || m.owner===uid); }
function invpCand(){ return FR.friends.filter(function(f){ return f.email && !invpTaken(f.email, f.uid); }).map(function(f){ return {mail:f.email, uid:f.uid||"", name:f.name||f.email}; })
  .sort(function(a, b){ return a.name.localeCompare(b.name); }); }
function invpRow(p){ var on = !!INVP.sel[p.mail];
  return "<button type=\"button\" class=\"ivp-row"+(on ? " on" : "")+"\" data-act=\"invpsel\" data-mail=\""+esc(p.mail)+"\" data-name=\""+esc(p.name)+"\" data-uid=\""+esc(p.uid||"")+"\" aria-pressed=\""+on+"\">"+
    (p.uid ? chAv(p.uid, "frs-av ivp-av") : "<span class=\"ivp-av ivp-mail\">"+ic("mail")+"</span>")+"<span class=\"ivp-tx\"><b>"+esc(p.name)+"</b>"+(p.sub ? "<small>"+p.sub+"</small>" : "")+"</span><span class=\"chg-ck\">"+(on ? CHGCK : "")+"</span></button>"; }
function invpRes(){ if(!INVP) return ""; var q = INVP.q.trim().toLowerCase().replace(/^@/, ""), h = "";
  if(INVP.ord.length) h += "<div class=\"ag-lbl ivp-lbl\"><span>Ausgewählt</span><span>"+INVP.ord.length+"</span></div><div class=\"ivp-isl ivp-sel\">"+INVP.ord.map(function(k){ return invpRow(INVP.sel[k]); }).join("")+"</div>";
  var all = invpCand(), hit = all.filter(function(p){ return !INVP.sel[p.mail] && (!q || norm(p.name).indexOf(norm(q)) > -1 || p.mail.indexOf(q) > -1); });
  if(IVPMAIL.test(q) && !INVP.sel[q] && !all.some(function(p){ return p.mail===q; })){
    var tk = invpTaken(q, "");
    h += "<div class=\"ag-lbl ivp-lbl\"><span>E-Mail-Adresse</span></div><div class=\"ivp-isl\">"+(tk ? "<div class=\"ivp-row ivp-off\"><span class=\"ivp-av ivp-mail\">"+ic("mail")+"</span><span class=\"ivp-tx\"><b>"+esc(q)+"</b><small>"+(q===myMail() ? "Das bist du selbst" : "Schon eingeladen")+"</small></span></div>"
      : invpRow({mail:q, uid:"", name:q, sub:"Noch nicht in deinen Freunden"}))+"</div>"; }
  if(hit.length) h += "<div class=\"ag-lbl ivp-lbl\"><span>Freunde</span>"+(q ? "<span>"+hit.length+(hit.length===1 ? " Treffer" : " Treffer")+"</span>" : "")+"</div><div class=\"ivp-isl ivp-fr\">"+hit.map(invpRow).join("")+"</div>";
  else if(q && !IVPMAIL.test(q)) h += "<p class=\"note ivp-none\">Kein Freund passt zu dieser Eingabe. Du kannst auch eine E-Mail-Adresse eintippen.</p>";
  else if(!q && !all.length) h += "<p class=\"note ivp-none\">"+(FR.friends.length ? "Alle deine Freunde sind schon dabei oder eingeladen." : "Noch keine Freunde.")+" Tippe oben eine E-Mail-Adresse ein.</p>";
  return h+"<p class=\"note ivp-hint\">Wer schon dabei oder eingeladen ist, erscheint hier nicht. Es wird keine E-Mail verschickt: Die Einladung erscheint in der App bei den Mitteilungen und oben im Profil.</p>"; }
function invpFoot(){ var n = INVP ? INVP.ord.length : 0, vw = INVP && INVP.role==="viewer";
  return "<div class=\"pop-foot ivp-foot\"><small class=\"ivp-sum\">"+(n ? (n===1 ? "1 Person" : n+" Personen")+(INVP.nach ? "" : " als "+(vw ? "Beobachter" : "Mitreisende")) : "")+"</small>"+
    "<button type=\"button\" class=\"pf-go\" data-act=\"invpsend\""+(n && !INVP.busy ? "" : " disabled")+">"+(INVP && INVP.nach ? "Fragen senden" : "Einladung senden")+"</button></div>"; }
function invpRender(first){
  if(!INVP) return; var el = buPop("invPop", invpClose), man = canManage(INVP.id), vw = INVP.role==="viewer", ttl = INVP.nach ? "Wer war dabei?" : "Einladen";
  var sb = function(v, lbl){ var on = INVP.role===v, lk = v==="member" && !man;
    return "<button type=\"button\" class=\"pl-stb"+(lk ? " ivp-lk" : "")+"\" data-act=\"invprole\" data-v=\""+v+"\" aria-pressed=\""+on+"\""+(lk ? " disabled" : "")+"><b>"+(lk ? ic("lock") : "")+lbl+"</b></button>"; };
  var h = "<div class=\"pop-card ivp-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+ttl+"\">"+buHead(ttl, "data-act=\"invpx\"")+
    (INVP.nach ? "" : "<div class=\"pl-stseg ivp-seg\" role=\"group\" aria-label=\"Einladen als\">"+sb("member", "Mitreisende")+sb("viewer", "Beobachter")+"</div>"+
      (man ? "" : "<p class=\"note ivp-why\">Mitreisende können nur Admins einladen.</p>"))+
    "<label class=\"frs-q ivp-q\">"+FRSICO+"<input type=\"search\" id=\"ivpQ\" value=\""+esc(INVP.q)+"\" placeholder=\"Name oder E-Mail-Adresse\" aria-label=\"Name oder E-Mail-Adresse\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>"+
    "<div class=\"ivp-res\">"+invpRes()+"</div>"+invpFoot()+"</div>";
  if(first || el.hidden) buShow(el, h);
  else { var r = el.querySelector(".ivp-res"), st = r ? r.scrollTop : 0; el.innerHTML = h; var r2 = el.querySelector(".ivp-res"); if(r2) r2.scrollTop = st; }
}
/* Nur Liste und Fuß neu (Suchfeld behält Fokus und Tastatur) */
function invpUpd(){ var el = $("invPop"); if(!el || !INVP) return; var r = el.querySelector(".ivp-res"), f = el.querySelector(".ivp-foot"), q = $("ivpQ");
  var go = function(){ if(r){ var st = r.scrollTop; r.innerHTML = invpRes(); r.scrollTop = st; } if(f) f.outerHTML = invpFoot(); };
  if(q && document.activeElement===q) kbHold(q, go); else go(); }
function invpTog(t){ if(!INVP) return; var k = t.getAttribute("data-mail"); if(!k) return;
  if(INVP.sel[k]){ delete INVP.sel[k]; INVP.ord = INVP.ord.filter(function(x){ return x!==k; }); }
  else { INVP.sel[k] = {mail:k, uid:t.getAttribute("data-uid")||"", name:t.getAttribute("data-name")||k, sub:t.getAttribute("data-uid") ? "" : "Noch nicht in deinen Freunden"}; INVP.ord.push(k);
    if(!t.getAttribute("data-uid") && INVP.q.trim().toLowerCase()===k){ INVP.q = ""; var q = $("ivpQ"); if(q) q.value = ""; } }
  invpUpd(); }
function invpRole(v){ if(!INVP || INVP.nach) return; if(v==="member" && !canManage(INVP.id)) return; INVP.role = v==="viewer" ? "viewer" : "member";
  var el = $("invPop"); if(!el) return; [].forEach.call(el.querySelectorAll("[data-act=invprole]"), function(b){ b.setAttribute("aria-pressed", b.getAttribute("data-v")===INVP.role); }); invpUpd(); }
function invpSend(){ if(!INVP || INVP.busy || !INVP.ord.length) return; var P = INVP, ms = P.ord.slice(), FV = window.firebase.firestore.FieldValue;
  var u = {invites:FV.arrayUnion.apply(FV, ms)}; u.viewInvites = P.role==="viewer" ? FV.arrayUnion.apply(FV, ms) : FV.arrayRemove.apply(FV, ms);
  P.busy = 1; invpUpd();
  tripRef(P.id).update(u).then(function(){ invRole = P.role; ms.forEach(invLocal); var n = ms.length;
    toast(n===1 ? P.sel[ms[0]].name+(P.nach ? " gefragt" : " eingeladen") : n+" Personen "+(P.nach ? "gefragt" : "eingeladen"), false); invpClose(); shRefresh(); },
    function(e2){ P.busy = 0; invpUpd(); toast("Einladen fehlgeschlagen"+(e2 && e2.message ? ": "+e2.message : ""), false); }); }
document.addEventListener("input", function(e){ if(e.target && e.target.id==="ivpQ" && INVP){ INVP.q = e.target.value; invpUpd(); } });
/* Änderung im Planer: Entwurf aus der Reise, ändern, wie „Speichern“ übernehmen (Tagespläne/Unterkünfte wandern mit, vorher Rückfrage) */
function plEdit(fn){
  var t = T(); if(!t || isRO()) return; var d = tripToDraft(t, "edit"); ortInit(d);
  var keep = tdraft; tdraft = d; var r = fn(d); tdraft = keep; if(r===false){ plRender(); return; } plCommit(d);
}
function plMoveText(mp){
  var tx = "Tagespläne wandern mit ihren Zielen.";
  if(mp.lost.length) tx += " An "+(mp.lost.length===1 ? "einem Tag" : mp.lost.length+" Tagen")+" ("+mp.lost.map(shortD).join(", ")+") fallen Pläne weg – die Orte kommen zurück zu Gemerkt.";
  if(mp.hs.length) tx += " "+(mp.hs.length===1 ? "Die Unterkunft" : "Die Unterkünfte")+" "+mp.hs.map(function(x){ return "„"+x.n+"“"; }).join(", ")+" "+(mp.hs.length===1 ? "zieht" : "ziehen")+" mit ("+mp.hs.map(function(x){ return shortD(x.from)+"–"+shortD(x.to); }).join(", ")+"). Deine echte Buchung ändert sich dadurch nicht.";
  return tx;
}
function plCommit(d){
  var mp = d.mvOk ? d.mvP : ortMovePlan(d);
  if(mp && !d.mvOk && (mp.lost.length || mp.hs.length)){ plRender(); askConfirm("Ziele verschoben", plMoveText(mp), "Übernehmen", function(){ d.mvOk = true; d.mvP = mp; plCommit(d); }); return; }
  d.mv = mp; var keep = tdraft; tdraft = d; var err = saveTrip(); tdraft = keep;
  if(err){ toast(err, false); plRender(); return; }
  save(); dirty(); if(!dayByKey(cur)) pickDefaultDay(); renderAll(); plRender(); setTimeout(plFit, 30);
  if(d.done) d.done();   // z. B. „Rückgängig“ nach Verschieben/Entfernen (erst nach einer evtl. Rückfrage)
}
/* Ziel im Planer einfügen: kleines Suchfeld am Knopf; Stadt wählen = sofort an Position i speichern.
   Nächte: offene Nächte gehen ans neue Ziel, sonst Rückfrage (verlängern · vom vorigen Ziel abgeben · ohne Nächte) */
function plAddIn(i){ // Suchfeld entsteht an der Stelle des Knopfs (Ferdinand 07.12.: kein Pop-up)
  return "<div class=\"pl-addin\" data-i=\""+i+"\">"+geoField("plz."+i, i ? "Stadt suchen, z. B. Porto" : "Stadt suchen, z. B. Lissabon")+"<button type=\"button\" class=\"pl-addx\" data-act=\"pladdx\">Abbrechen</button></div>";
}
function plAddPop(btn, i){
  PL.add = i; plRender();
  var g = document.querySelector("#plView [data-geo='plz."+i+"']"); if(g){ try { g.focus({preventScroll:true}); } catch(e){ g.focus(); } var b = g.closest(".pl-addin"); if(b && b.scrollIntoView) b.scrollIntoView({block:"nearest"}); }
}
function plAddOrt(i, r){
  var t = T(); if(!t || isRO()) return; var d = tripToDraft(t, "edit"); d.orte = d.orte.filter(function(o){ return (o.n||"").trim(); }); ortInit(d, true);
  var at = Math.max(0, Math.min(i, d.orte.length)), o = {n:r.n, loc:r.la.toFixed(6)+", "+r.lo.toFixed(6), from:"", to:""};
  var put = function(nn){ if(nn!=null) o.nn = nn; d.orte.splice(at, 0, o); ortChain(d); plCommit(d); };
  if(d.opt || !parseD(d.start) || !parseD(d.end) || d.end < d.start || !d.orte.length){ put(); return; }
  var rest = ortTotal(d) - ortUsed(d); if(rest > 0){ put(rest); return; }
  var giver = d.orte[at - 1] && (d.orte[at - 1].nn||0) >= 1 ? d.orte[at - 1] : null;
  if(!giver) for(var k = d.orte.length - 1; k >= 0; k--) if((d.orte[k].nn || 0) >= 1){ giver = d.orte[k]; break; }
  var opts = [{lbl:"Reise um 1 Nacht verlängern", sub:"Abreise "+tfPillTxt("d", addD(d.end, 1)), fn:function(){ d.end = addD(d.end, 1); put(1); }}];
  if(giver) opts.push({lbl:"1 Nacht von „"+giver.n.trim()+"“ abgeben", fn:function(){ giver.nn--; put(1); }});
  opts.push({lbl:"Ohne Nächte anlegen", sub:"Tagesausflug, Nächte später mit + verteilen", fn:function(){ put(0); }});
  askChoice("Alle Nächte sind vergeben", "Woher soll die Nacht für „"+r.n+"“ kommen?", opts);
}
document.addEventListener("change", function(e){ var i = e.target; if(!i || !i.matches || !i.matches("#plView [data-plname]")) return; if(!canManage(S.cur)){ i.value = T().name; return; }
  var v = (i.value||"").trim().slice(0, 60); if(!v){ i.value = T().name; return; } if(v===T().name) return; T().name = v; save(); dirty(); renderAll(); toast("Name gespeichert", false); });
/* Runde Knöpfe des Tages (Entwurf S2): Plan, Tagebuch, Wunschliste, Vorschläge, Karte, Rückblick – auf dem Telefon (Aufbau 2E) auch in der Wunschliste,
   dort führen Plan/Tagebuch/Vorschläge zurück in den Tagesplan; „Mehr“ (⋯ des Tages) ist dort ein eigener runder Knopf */
function dayKbs(D, where){
  var inW = where==="wish", ids = D ? ord(D.key) : [], sIds = ids.filter(function(x){ return !isHStop(x); }), HD = D && D.hotel;
  var dv = dViewOf(), RO = isRO(), sug = RO || !D ? [] : suggest(D.key, 3), sugT = ids.length ? "Passt zu diesem Tag" : (HD ? "Nah am Hotel" : "Vorschläge");
  var kb = function(attrs, on, ico, lbl, extra){ return "<button type=\"button\" class=\"dkb"+(on ? " on" : "")+"\" "+attrs+"><span class=\"dkc\">"+ico+(extra||"")+"</span><span class=\"dkl\">"+lbl+"</span></button>"; };
  if(k2() && RO && !inW) return ""; // Ansicht (Ferdinand 07.12.): kein Umschalter Plan/Tagebuch mehr – es gibt nur den Tagesablauf
  if(k2()){ // Planungsmodus „Reiter oben“ (Ferdinand 08.12.2026): nur noch Plan | Gemerkt – Tagebuch am Stopp, Vorschläge oben in Gemerkt, Hinzufügen unten im Plan
    var sg = function(attrs, on, lbl){ return "<button type=\"button\" class=\"dkb"+(on ? " on" : "")+"\" "+attrs+"><span class=\"dkl\">"+lbl+"</span></button>"; };
    var nW = wishes().length;
    return "<div class=\"dkbs k2row k2pg\" role=\"group\" aria-label=\"Plan oder Gemerkt\"><div class=\"k2seg\">"+
      sg("data-act=\"dview\" data-v=\"p\" aria-pressed=\""+!inW+"\"", !inW, "Plan")+
      sg("data-tab=\"wish\" aria-label=\"Gemerkt: "+nW+"\" aria-pressed=\""+inW+"\"", inW, "Gemerkt"+(nW ? " · <span data-roll=\"gm:n\">"+nW+"</span>" : ""))+"</div></div>";
  }
  var rcs = D ? rcStops(D.key) : {all:[]}, k2m = k2() && D && !inW && dayMoreItems(D.key, sIds.length).length;
  return "<div class=\"dkbs\" role=\"group\" aria-label=\"Funktionen des Tages\">"+
    (RO ? "" : kb("data-act=\"dview\" data-v=\"p\" aria-pressed=\""+(!inW && dv==="p")+"\"", !inW && dv==="p", ic("stops"), "Plan")+
    kb("data-act=\"dview\" data-v=\"j\" aria-pressed=\""+(!inW && dv==="j")+"\"", !inW && dv==="j", ic("note"), "Tagebuch"))+
    (RO ? "" : kb("data-tab=\"wish\" aria-label=\"Gemerkt\" aria-pressed=\""+inW+"\"", inW, ic("save"), "Gemerkt"))+
    (RO || !D ? "" : kb("data-act=\"sugtoggle\" aria-expanded=\""+(!inW && sugOpen)+"\" title=\""+sugT+"\" aria-label=\""+sugT+": "+sug.length+" Vorschläge\"", !inW && sugOpen, SUGICO, "Vorschläge", sug.length ? "<b class=\"dkn\">"+sug.length+"</b>" : ""))+
    (RO || inW || dv==="j" ? "" : kb("data-act=\"rtoggle\" role=\"switch\" aria-checked=\""+routeAnyVisible()+"\" aria-label=\"Alle Etappen auf der Karte ein- oder ausblenden\"", false, routeAnyVisible() ? EYE : EYEOFF, "Karte"))+
    (!inW && rcs.all.length ? kb("data-act=\"recap\" data-day=\""+D.key+"\""+(rcFut(D.key) ? " aria-disabled=\"true\"" : ""), false, ic("play"), "Rückblick") : "")+
    (k2m ? kb("data-act=\"daymore\" data-day=\""+D.key+"\" aria-haspopup=\"menu\" aria-label=\"Mehr zu diesem Tag\"", false, ic("more"), "Mehr") : "")+
    "</div>";
}
function renderDay(){
  if(allOn()) return renderAllDays();
  var D = dayByKey(cur);
  if(!D && T().opt) return zielHint()+"<p class=\"empty\">Option ohne Termin: Sammle Orte unter Gemerkt. Für Tagespläne unter „Reise bearbeiten“ die Option ausschalten und An- und Abreise eintragen.</p>";
  if(!D) return "<p class=\"empty\">Diese Reise hat noch keine gültigen Daten. Trage im Reiter „Reise“ An- und Abreise ein.</p>";
  var ids = ord(cur), pts = routePts(cur), HT = hRim(D), HS = hRimS(D), HD = D.hotel, km = 0;
  if(pts.length){ var all = (HS?[HS]:[]).concat(pts, HT?[HT]:[]); for(var i=0;i<all.length-1;i++) km += dist(all[i],all[i+1]); }
  var sIds = ids.filter(function(x){ return !isHStop(x) && !isSlot(x); }); // Hotel-Stopps zählen nicht als Stopp
  var meta = [sIds.length ? sIds.length+(sIds.length===1?" Stopp":" Stopps") : "noch leer"];
  var nDone = sIds.filter(function(x){ return T().done[x]; }).length;
  if(sIds.length && !isViewer()) meta.push(nDone+"/"+sIds.length+" erledigt");
  if(pts.length) meta.push(fmtDist(km));
  var zl = ortLbl(D.key); if(zl) meta.unshift(zl);
  if(D.hint) meta.push(D.hint);
  // Tageskopf (Entwurf S2 „Runde Knöpfe“ im Stil der Suche, Ferdinand 07.12.2026): Tag als graues Feld (antippen = Tag wechseln) + rundes ⋯,
  // darunter die Funktionen des Tages als runde Knöpfe mit Beschriftung (Plan, Tagebuch, Vorschläge, Wunschliste, Karte, Rückblick)
  var dd = parseD(D.key), dv = dViewOf(), RO = isRO(), sug = RO ? [] : suggest(cur, 3), sugT = ids.length ? "Passt zu diesem Tag" : (HD ? "Nah am Hotel" : "Vorschläge");
  var mshort = zl ? [zl] : []; mshort = mshort.concat([sIds.length ? (dv==="j" || RO ? sIds.length+(sIds.length===1 ? " Ort" : " Orte") : nDone+"/"+sIds.length+" erledigt") : "noch leer"]); if(pts.length && !zl) mshort.push(fmtDist(km));
  var h = zielHint()+"<div class=\"dh dhx dh2\"><button type=\"button\" class=\"dhd\" data-act=\"daypop\" aria-label=\""+esc(D.title)+" – Tag wechseln\" title=\""+esc(meta.join(" · "))+"\"><h2>"+esc(D.wd+", "+dd.getUTCDate()+". "+MON[dd.getUTCMonth()].slice(0,3))+"<svg class=\"dhchev\" viewBox=\"0 0 24 24\" aria-hidden=\"true\"><path d=\"m6 9 6 6 6-6\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg></h2><p>"+esc(mshort.join(" · "))+"</p></button>";
  h += edToggle("dhi dpen");
  if(!k2() && dayMoreItems(cur, sIds.length).length) h += "<button type=\"button\" class=\"dhi dmore\" data-act=\"daymore\" data-day=\""+cur+"\" aria-haspopup=\"menu\" title=\"Mehr\" aria-label=\"Mehr zu diesem Tag\">"+ic("more")+"</button>";
  h += "</div>";
  h += dayKbs(D, "day");
  if(isViewerOf(S.cur) && !k2()) h += "<p class=\"note rolenote\">"+   // Telefon: in der ersten Zeile neben dem × (dayFlow), hier läge es unter Griff und ×
    ic("eye", "ii")+" Du beobachtest diese Reise – ansehen und kommentieren, aber nichts ändern.</p>";
  if(RO) return h + dayFlow(D); // Ansicht: ein Tagesablauf statt Plan/Tagebuch
  if(dv==="j") return h + journalBlock(D, true); // Ansicht Tagebuch: nur die Einträge, immer offen
  var K2P = k2() && !RO; // Telefon beim Bearbeiten: Planungsmodus „Reiter oben“
  if(!RO && sugOpen && !K2P){ // Beobachter sehen keine Wunschliste und keine Vorschläge daraus
    h += "<div class=\"sec dsugs\"><h5>"+sugT+"</h5>";
    if(!sug.length){ h += "<p class=\"empty\">Keine offenen gemerkten Orte mit Adresse. Unter Gemerkt kannst du neue Orte anlegen.</p>"; }
    else {
      h += "<div class=\"sugs\">";
      sug.forEach(function(x){
        var where = !x.near ? "" : (HD && x.near===HD) ? fmtDist(x.d)+" vom Hotel · " : (x.near.id && P(x.near.id)) ? fmtDist(x.d)+" von "+x.near.n+" · " : fmtDist(x.d)+" entfernt · ";
        h += "<div class=\"sug\" data-id=\""+x.w.id+"\">"+badge(x.w.c)+"<div class=\"m\"><button type=\"button\" class=\"nm\" data-act=\"focus\">"+esc(x.w.n)+"</button>"+
             "<div class=\"sub\">"+esc(where)+"+"+x.ins.extra+" Min. Umweg · "+esc(CATNAME[x.w.c])+"</div></div>"+
             "<button type=\"button\" class=\"btn s\" data-act=\"plan\">Hinzufügen</button></div>";
      });
      h += "</div>";
    }
    h += "</div>";
  }

  var hn = HT ? esc(HT.n) : "", hnS = HS ? esc(HS.n) : "";
  var nDoneAll = ids.filter(function(x){ return T().done[x] && !isHStop(x); }).length;
  if(K2P){ // eine leise Zeile statt Überschrift „Route“; Erledigte klappen von selbst ein (Ferdinand 08.12.): Zeile „N erledigt · zeigen“ oben im Plan
    h += "<div class=\"sec k2plan\"><p class=\"k2meta\"><span>"+esc((sIds.length ? sIds.length+(sIds.length===1 ? " Stopp" : " Stopps") : "Noch leer")+(pts.length ? " · "+fmtDist(km) : ""))+"</span>"+(sIds.length ? "<span>"+nDone+" von "+sIds.length+" erledigt</span>" : "")+"</p><ol class=\"plan\">";
    if(nDoneAll) h += "<li class=\"leg k2dn\"><button type=\"button\" class=\"tdet\" data-act=\"hidedone\" aria-expanded=\""+doneShow+"\">"+ic("ok", "ii")+(doneShow ? "Erledigte einklappen" : nDoneAll+" erledigt · zeigen")+"</button></li>";
  }
  else h += "<div class=\"sec\"><div class=\"rhead\" style=\"--dc:"+dayColor(D)+"\"><h4>"+(isRO() ? "Stopps" : "Route")+"</h4></div>"+(!isViewer() && ids.some(function(x){ return T().done[x]; }) ? "<label class=\"hdrow\"><input type=\"checkbox\" data-act=\"hidedone\""+(hideDone?" checked":"")+"> Erledigte ausblenden</label>" : "")+"<ol class=\"plan\">";
  var LG = isRO() ? [] : dayLegs(cur); // Beobachter sehen keine Etappen und Verbindungen
  var legLi0 = function(a, b, i){
    var m = legMode(a, b);
    var pre = a.id==="me" ? "<li class=\"ht me\"><span class=\"h\" style=\"background:#007AFF\">●</span><span><b>Mein Standort</b> <span class=\"sub\">Start zum nächsten Ziel</span></span></li>"
            : (a.id && T().done[a.id]) ? "<li class=\"leg\"><span class=\"sub\">ab "+esc(a.n)+" (zuletzt erledigt)</span></li>" : "";
    var lh = legHidden(a, b), ev = "<button type=\"button\" class=\"leye\" data-act=\"legvis\" data-leg=\""+i+"\" aria-pressed=\""+!lh+"\" title=\""+(lh?"Etappe auf der Karte einblenden":"Etappe auf der Karte ausblenden")+"\" aria-label=\"Etappe auf der Karte zeigen\">"+(lh?EYEOFF:EYE)+"</button>";
    var sw = "<span class=\"lm one\"><button type=\"button\" data-act=\"lmpick\" data-leg=\""+i+"\" aria-haspopup=\"menu\" aria-pressed=\"true\" title=\"Unterwegs: "+LMNAME[m]+" – tippen zum Wechseln\" aria-label=\"Unterwegs: "+LMNAME[m]+", ändern\">"+(m==="bike" ? LMBIKE : m==="walk" ? LMWALK : m==="ferry" ? LMFERRY : m==="car" ? LMCAR : LMSUB)+"</button></span>";
    if(m==="bike"){ var br = bikeRoute(a, b), bsum;
      if(br.wait) bsum = "<b>"+esc(cbName())+"</b> · "+(CB.err ? esc(CB.err) : "Stationen werden geladen …");
      else if(br.nosys) bsum = "<b>Kein Leihrad</b> · hier ist kein System mit Live-Daten bekannt – besser zu Fuß";
      else if(br.none) bsum = "<b>Kein "+esc(cbName())+"</b> · "+(!br.s1 ? "keine Station mit freien Rädern in der Nähe" : !br.s2 ? "keine Station mit freien Plätzen am Ziel" : "Start und Ziel an derselben Station")+" – besser zu Fuß";
      else bsum = "<b>"+legMin(br.secs/60)+"</b> · "+fmtDist(br.rideD)+(br.exact ? " mit dem Rad" : " (ca.) · Radweg wird berechnet …")+(br.via ? " · über "+br.via+(br.via===1 ? " Wegpunkt" : " Wegpunkte") : "");
      return pre+"<li class=\"leg tleg lbk"+(legSel===i?" sel":"")+"\"><div class=\"tl\">"+sw+"<button type=\"button\" class=\"tsum\" data-act=\"legsel\" data-leg=\""+i+"\" aria-label=\"Etappe auf der Karte zeigen\">"+bsum+"</button>"+viaBtn(i, legVia(a, b))+ev+"</div>"+
        (br.s1 && br.s2 && !br.none ? "<div class=\"cb-leg\"><p><i class=\"cb-dot\"></i><span>Rad holen: <b>"+esc(br.s1.s.n)+"</b> · "+fmtDist(br.s1.d)+" zu Fuß<small>"+cbAvail(br.s1.s)+"</small></span></p><p><i class=\"cb-dot\"></i><span>Rad abgeben: <b>"+esc(br.s2.s.n)+"</b> · dann "+fmtDist(br.s2.d)+" zu Fuß<small>"+cbAvail(br.s2.s)+"</small></span></p></div>" : "")+"</li>"; }
    if(m==="car"){ var lvc = legVia(a, b), cp = carPath(a, b, lvc), ce = cp || carEst(a, b, lvc);
      return pre+"<li class=\"leg tleg lw lcar"+(legSel===i?" sel":"")+"\"><div class=\"tl\">"+sw+"<button type=\"button\" class=\"tsum\" data-act=\"legsel\" data-leg=\""+i+"\" aria-label=\"Etappe auf der Karte zeigen\"><b>"+(cp ? "" : "ca. ")+mins(ce.secs)+" Min.</b> · "+fmtDist(ce.d)+(cp ? " mit dem Auto" : " · Weg wird berechnet …")+"</button>"+viaBtn(i, lvc)+ev+"</div></li>"; }
    if(m==="walk"){ var lv = legVia(a, b); walkPath(a, b, lv); var wd = walkDist(a, b, lv) || dist(a, b)*1.25;
      return pre+"<li class=\"leg tleg lw"+(legSel===i?" sel":"")+"\"><div class=\"tl\">"+sw+"<button type=\"button\" class=\"tsum\" data-act=\"legsel\" data-leg=\""+i+"\" aria-label=\"Etappe auf der Karte zeigen\"><b>"+legMin(wd/1.33/60)+"</b> · "+fmtDist(wd)+(walkDist(a, b)?"":" (ca.)")+"</button>"+sugBtn(i)+viaBtn(i, lv)+ev+"</div></li>"; }
    var alts = legAlts(a, b, cur), r = legRoute(a, b, cur), open = !!legOpen[cur+"|"+i], ai = Math.min(legGet("legAlt", b) || 0, alts.length-1);
    var fr = !r.walk && r.legs.filter(function(l){ return l.t==="ride"; })[0], lc = fr ? NET.r[fr.r][1] : "";
    return pre+"<li class=\"leg tleg "+(r.walk ? "lw" : "lt")+(legSel===i?" sel":"")+"\""+(lc ? " style=\"--lc:"+lc+"\"" : "")+"><div class=\"tl\">"+sw+"<button type=\"button\" class=\"tsum\" data-act=\"legsel\" data-leg=\""+i+"\" aria-label=\"Etappe auf der Karte zeigen\">"+(m==="ferry" && !hasFerry(r) ? "<span class=\"tw\">"+(busReady ? "Keine Fähre" : "Fähre lädt …")+"</span> · " : "")+transitSummary(r, true)+"</button>"+
      (r.walk ? legDeps(r, a, b) : "<button type=\"button\" class=\"ldet\" data-act=\"legopen\" data-leg=\""+i+"\" aria-expanded=\""+open+"\" aria-label=\""+(open?"Wegbeschreibung zuklappen":"Wegbeschreibung zeigen")+"\">"+legDeps(r, a, b)+CHEV+"</button>")+viaBtn(i, legVia(a, b))+ev+"</div>"+
      (open && alts.length > 1 ? "<div class=\"alts2\" role=\"group\" aria-label=\"Andere Verbindungen\"><span class=\"alts-l\">Verbindung</span>"+alts.map(function(x, j){ return "<button type=\"button\" data-act=\"legalt\" data-leg=\""+i+"\" data-alt=\""+j+"\" aria-pressed=\""+(j===ai)+"\""+(j===ai && legHasChoice(r) ? " title=\"Nochmals tippen: Linie wählen\"" : "")+">"+transitSummary(j===ai ? r : x)+"</button>"; }).join("")+"</div>" : "")+
      (open && !r.walk ? transitSteps(r, a, b, (function(c){ c.li = i; return c; })(legCtx(a, b, r))) : "")+"</li>";
  };
  // Wege zwischen den Stopps im Tagesplan ausgeblendet: nur die Stopps zeigen (Startzeile „Mein Standort“ bleibt)
  var legLi = function(a, b, i){ if(legsList || K2P) return legLi0(a, b, i); return a.id==="me" ? "<li class=\"ht me\"><span class=\"h\" style=\"background:#007AFF\">●</span><span><b>Mein Standort</b></span></li>" : ""; };
  // Start- und End-Hotel der Vorlage lassen sich wie Stopps ziehen (data-id @hs/@he)
  var hRow = function(tok, lbl){ var hs = tok==="@hs", sub = lbl+(hs && HS!==HT ? " · Check-out" : !hs && HS!==HT ? " · Check-in" : ""), tm = stayTime(hs ? HS : HT, hs ? "co" : "ci"); return "<li class=\"ht hx\" data-id=\""+tok+"\"><span class=\"h\">H</span><span><b>"+(hs ? hnS : hn)+"</b> <span class=\"sub\">"+sub+(tm ? " "+esc(tm) : "")+"</span></span>"+(isRO() ? "" : "<button type=\"button\" class=\"grip\" aria-label=\"Hotel ziehen zum Verschieben (oder Pfeiltasten)\" title=\"Ziehen zum Verschieben – Ziele können auch nach dem Hotel stehen\">"+GRIPSVG+"</button>")+"</li>"; };
  var FD = flOn(cur), FT = FD.filter(function(f){ return flTop(f, cur); }), FB = FD.filter(function(f){ return FT.indexOf(f) < 0; });
  FT.forEach(function(f){ h += flRow(f, cur, true); });
  // Planungsmodus (Ferdinand 08.12.): Hotel als leise Zeile; ist kein Stopp zu sehen und Start = Ziel, steht es nur einmal da
  var hOne = K2P && HS && HT && (HS.id || HS.n)===(HT.id || HT.n) && !ids.some(function(x){ return P(x) && !hid(x) && !isHStop(x); });
  if(HS && HS.k!=="apt" && !hOne && (!LG.length || LG[0][0]===HS)) h += hRow("@hs", "Start"); // Anreisetag: Start am Flughafen = Flugzeile oben
  var prev = HS, n = 0;
  var nHid = 0, shown = 0, dgPrev = "";
  ids.forEach(function(id, i){
    var p = P(id), isH = p.k==="hotel";
    if(p.k==="slot" && slotHidden()) return; // Beobachter: keine Platzhalter
    if(p.k==="slot"){ shown++; dgPrev = ""; h += slotRow(p, D); return; } // Platzhalter (Mittagessen …): eigene Zeile, kein Stopp, kein Weg
    if(!isH) n++;
    if(hid(id)){ nHid++; return; }
    shown++;
    var li0 = -1; LG.forEach(function(pr, j){ if(pr[1]===p) li0 = j; });
    if(li0 > -1) h += legLi(LG[li0][0], p, li0);
    else if(!hasLoc(p) && (i>0 || HS)) h += "<li class=\"leg\">Strecke unbekannt</li>";
    var opts = days().map(function(d){ return "<option value=\""+d.key+"\""+(d.key===cur?" selected":"")+">"+d.lbl+"</option>"; }).join("");
    var dgi = dgFor(cur, id);
    if(dgi && dgi!==dgPrev){ var dgn = 0; for(var q = i; q < ids.length && dgFor(cur, ids[q])===dgi; q++) if(!hid(ids[q])) dgn++; h += dgHead(cur, dgi, dgn); }
    dgPrev = dgi;
    h += "<li class=\"st"+(T().done[id]?" done":"")+(dgi?" dgm":"")+"\" data-id=\""+id+"\" style=\"--dc:"+dayColor(D)+"\"><button type=\"button\" class=\"swl\" data-act=\"unplan\" tabindex=\"-1\">"+(p.of ? "Besuch entfernen" : "← Gemerkt")+"</button><button type=\"button\" class=\"swr\" data-act=\"swdel\" tabindex=\"-1\">Löschen</button><div class=\"stc\">"+
      "<div class=\"lcol\">"+(isH ? "<button type=\"button\" class=\"no hs\" data-act=\"stopopen\" aria-label=\"Details öffnen\">"+(T().done[id]?"✓":"H")+"</button>"
            : "<button type=\"button\" class=\"no"+yel(D)+"\" data-act=\"stopopen\" style=\"background:"+dayColor(D)+"\" aria-label=\"Details öffnen\">"+(T().done[id]?"✓":n)+"</button>")+"<button type=\"button\" class=\"grip\" aria-label=\"Ziehen zum Verschieben (oder Pfeiltasten)\" title=\"Ziehen zum Verschieben\">"+GRIPSVG+"</button>"+"</div>"+
      "<div class=\"m\" data-act=\"stopopen\"><button type=\"button\" class=\"nm\" data-act=\"stopopen\"><span class=\"cic\">"+icon(p.c)+"</span>"+esc(p.n)+(canPriv() && isPrivP(id) ? "<span class=\"privmk\" title=\"Privat – nur Mitreisende\">"+ILOCK+"privat</span>" : "")+(canPriv() && isPubP(id) ? "<span class=\"pubmk\" title=\"Für Freunde veröffentlicht\">"+VISPUB+"</span>" : "")+"</button><div class=\"sub\">"+(timeOf(id)?"<b class=\"stime\">"+esc(timeOf(id))+"</b> · ":"")+ohRowMark(id)+esc(p.k==="hotel" ? (hFree(cur) && i===0 ? "Start im Hotel" : hFree(cur) && i===ids.length-1 ? "Zurück ins Hotel" : "Zwischenstopp im Hotel") : evLoc(p) || p.nl ? "" : CATNAME[p.c])+(evLoc(p) ? evInBtn(p) : evNlBtn(p))+(function(){ var gn = grpNames(P(rootOf(id))||p); return gn ? " · <span class=\"sgrp\" title=\"Gruppe\">"+GRPICO+esc(gn)+"</span>" : ""; })()+(p.note?" · "+esc(p.note):"")+(noteOf(id)||photosOf(id).length ? " · <span class=\"jmark\">"+(noteOf(id)?JMNOTE:"")+(photosOf(id).length?JMPH+photosOf(id).length:"")+"</span>" : "")+"</div>"+slotChip(id)+
      "<div class=\"acts\"><button type=\"button\" class=\"ck\" data-act=\"done\" aria-pressed=\""+!!T().done[id]+"\"><i>"+(T().done[id]?"✓":"")+"</i>"+(T().done[id]?"Erledigt":"Abhaken")+"</button>"+(!isRO() && (hasLoc(p)||p.addr)?"<button type=\"button\" class=\"go\" data-act=\"go\">"+GOICO+"Route</button>":"")+
      "<label class=\"mvday\" title=\"Auf anderen Tag verschieben\">"+ic("cal")+"<select data-act=\"move\" aria-label=\"Auf anderen Tag verschieben\">"+opts+"</select></label></div></div>"+
      "</div></li>";
  });
  var lastL = LG[LG.length-1], homeLeg = HT && lastL && lastL[1]===HT && lastL[0]!==HT;
  var hidLi = nHid && !K2P ? "<li class=\"leg\"><button type=\"button\" class=\"tdet\" data-act=\"hidedone\">"+nHid+(nHid===1?" erledigter Stopp":" erledigte Stopps")+" ausgeblendet · Einblenden</button></li>" : "";
  // Weg zum Hotel auch dann mit Details (Linien, Verkehrsmittel), wenn alle Stopps erledigt und ausgeblendet sind
  if(shown){ if(homeLeg) h += legLi(lastL[0], HT, LG.length-1); h += hidLi; }
  else { h += hidLi; if(homeLeg) h += legLi(lastL[0], HT, LG.length-1); }
  if(!ids.length) h += isRO() ? "<li class=\"leg\">Noch keine Stopps.</li>" : K2P ? "<li class=\"leg dempty\"><p>"+emIc("pin")+"Noch keine Stopps an diesem Tag.</p></li>" : "<li class=\"leg dempty\"><p>"+emIc("pin")+"Noch keine Stopps an diesem Tag.</p><div class=\"dempty-b\"><button type=\"button\" class=\"btn s\" data-act=\"dayadd\">"+ic("plus","ii")+" Ort hinzufügen</button><button type=\"button\" class=\"btn g s\" data-act=\"slotnew\" data-day=\""+cur+"\">"+ic("plus","ii")+" Platzhalter</button>"+(wishes().length ? "<button type=\"button\" class=\"btn g s\" data-tab=\"wish\">"+ic("save","ii")+" Aus Gemerkt</button>" : "")+"</div></li>";
  if(HT) h += hRow("@he", hOne ? "Start und Ziel" : "Ziel");
  FB.forEach(function(f){ h += flRow(f, cur, false); });
  h += "</ol>"+(K2P ? "<button type=\"button\" class=\"k2add\" data-act=\"dayadd\">"+ic("plus")+"Ort hinzufügen</button>" : "")+"</div>";
  return h;
}
var jOpen = lsGet("nyc-j-open")!=="0", LSCNT = {all:0, unrated:0, vis:{priv:0, trip:0, pub:0}};
/* Bewertung besuchter Orte */
// Gespeicherte Werte bleiben stabil (1–5 wie bisher); neue Stufen haben neue Werte und werden über die Reihenfolge einsortiert
var RATES = [[1,"Outstanding","#b8860b"],[2,"Must Have","#5E9970"],[6,"Very Good","#2E9E9A"],[3,"Nice","#007AFF"],[4,"Okay","#6b7785"],[7,"Not So Good","#E8853A"],[8,"Bad","#FF3B30"]];
// „Overrated“ ist keine Stufe mehr, sondern wie „Highlight des Tages“ eine eigene Markierung (T().overrated); alter Wert 5 nur noch zur Anzeige fremder Empfehlungen
var RATE_OLD = [5,"Overrated","#C2185B"];
function rateDef(v){ return RATES.filter(function(x){ return x[0]===v; })[0] || (v===5 ? RATE_OLD : null); }
function rateRank(v){ for(var i=0;i<RATES.length;i++) if(RATES[i][0]===v) return i+1; return 99; }
/* Bewertung je Person (seit v608): jeder Mitreisende bewertet selbst, die anderen sehen es unter „Freunde“.
   t.rateU[uid][Ort] = Stufe (0 = bewusst keine), t.overU[uid][Ort] = 1/0 (Overrated). Eine Bewertung je Ort, auch bei mehreren Besuchen.
   Die alte gemeinsame Bewertung (t.rating, t.overrated) bleibt unverändert liegen und gehört dem, der den Ort veröffentlicht hat
   (pubP-uid), sonst dem Besitzer der Reise. Beobachter sehen in der Reise die Bewertung des Besitzers. */
function rateMe(){ return acct.user ? acct.user.uid : "_"; }
function rateTid(t){ if(t===S.trips[S.cur]) return S.cur; var r = ""; Object.keys(S.trips).some(function(k){ return S.trips[k]===t && (r = k); }); return r; }
function rateOwner(tid){ var m = META[tid]; return (m && m.owner) || rateMe(); }
function rateOldBy(tid, t, ro){ var pb = (t.pubP||{})[ro]; return typeof pb==="string" ? pb : rateOwner(tid); }
function rateRootT(t, id){ var q = (t.places||{})[id]; return q && q.of && t.places[q.of] ? q.of : id; }
function rateWho(tid){ return tid && isViewerOf(tid) ? rateOwner(tid) : rateMe(); }
function rpGet(t, tid, id, uid, nk, ok){
  var ro = rateRootT(t, id), U = t[nk] || {}, u = U[uid];
  if((!u || u[ro]===undefined) && uid===rateMe() && uid!=="_") u = U._; // vor der Anmeldung gesetzt
  if(u && u[ro]!==undefined) return u[ro] || 0;
  var o = t[ok] || {}, v = o[ro] || o[id] || 0; return v && (uid==="_" || rateOldBy(tid, t, ro)===uid) ? v : 0; } // abgemeldet: alles lokal ist die eigene Bewertung
function rateOfT(t, tid, id, uid){ return t ? rpGet(t, tid, id, uid || rateWho(tid), "rateU", "rating") : 0; }
function overOfT(t, tid, id, uid){ return !!(t && rpGet(t, tid, id, uid || rateWho(tid), "overU", "overrated")); }
function rateOf(id){ return rateOfT(T(), S.cur, id); }
function isOver(id){ return overOfT(T(), S.cur, id); }
function rateSet(t, id, nk, v){ var me = rateMe(), M = t[nk] = t[nk] || {}, u = M[me] = Object.assign({}, M[me]||{}); u[rateRootT(t, id)] = v; }
// eigene Bewertungen einer Reise als {Ort: Stufe} (nur Hauptorte)
function rateMap(t, tid){ var out = {}; if(!t) return out; tid = tid || rateTid(t);
  Object.keys(t.places||{}).forEach(function(id){ var q = t.places[id]; if(!q || (q.of && t.places[q.of])) return; var v = rateOfT(t, tid, id); if(v) out[id] = v; }); return out; }
// Bewertungen aller Personen der Reise an einem Ort: [{uid, v, ov}]
function rateAll(t, tid, id){ var ro = rateRootT(t, id), seen = {}, out = [];
  var us = Object.keys(t.rateU||{}).concat(Object.keys(t.overU||{}));
  if((t.rating||{})[ro] || (t.overrated||{})[ro]) us.push(rateOldBy(tid, t, ro));
  us.forEach(function(u){ if(u==="_" || seen[u]) return; seen[u] = 1; var v = rpGet(t, tid, ro, u, "rateU", "rating"), ov = !!rpGet(t, tid, ro, u, "overU", "overrated"); if(v || ov) out.push({uid:u, v:v, ov:ov}); });
  return out; }
function closeJpMore(){ var m = $("jpMenu"), sr = $("lmScrim"); if(m && m.getAttribute("data-kind")==="navpv" && typeof NAVPV!=="undefined" && NAVPV){ NAVPV = null; scheduleOverlay(); } if(sr) sr.remove(); if(m){ FX.out(m); m.remove(); } document.removeEventListener("click", jpMoreOut, true); }
function jpMoreOut(e){ var m = $("jpMenu"); if(!m) return; if(m.contains(e.target) && e.target.closest && e.target.closest(".frp-h,.fg-keep")) return; if(m.contains(e.target)){ setTimeout(closeJpMore, 0); return; } if(e.target.closest && e.target.closest("[data-act=jpmore],[data-act=chkmenu],[data-act=cardmore],[data-act=chfmenu],[data-act=daymore],[data-act=navpick],[data-act=lmpick],[data-act=legalt],[data-act=lnpick],[data-act=lnmenu],[data-act=srlocpick],[data-act=lsfiltpick],[data-act=lsartpick],[data-act=lstrippick],[data-act=lsvispick],[data-act=pfstatpick],[data-act=privtopick],[data-act=srradpick],[data-act=srsrcpick],[data-act=pfmore],[data-act=phmore],[data-act=poimore],[data-act=dcvsend],[data-act=dcmore],[data-act=dctgt],[data-act=rclbsend],[data-act=ratepick],[data-act=itemvispick],[data-act=placevispick],[data-act=dcplan],[data-act=chplan],[data-act=phsend],[data-act=fgfor]")) return;
  if(/^(fgfor|frmenu)$/.test(m.getAttribute("data-kind"))){ e.stopPropagation(); e.preventDefault(); }   // Tipp daneben schließt nur die Auswahl, nicht die Follower-Seite darunter
  closeJpMore(); }
/* REGEL Menüs ganz im Bildschirm (BEWEGUNG.md Block 4 Nr. 9, Ferdinand 11.12.2026 „Ausweichen wie iOS“):
   Rahmen = unter der Statusleiste bis über die Leiste unten (bzw. Tastatur / Home-Balken), je 8 px Abstand.
   Reihenfolge wie Floating UI flip → shift → size: unter dem Knopf, sonst darüber, sonst ins Bild geschoben (darf den Knopf
   verdecken, Seite mit mehr Platz); nur wenn das Menü höher als der ganze Rahmen ist, wird es gekürzt und scrollt innen. */
function menuFrame(){ var vv = window.visualViewport, ot = vv ? vv.offsetTop : 0, H = vv ? ot + vv.height : innerHeight, kb = document.body.classList.contains("kb");
  return {t: ot + safeTop() + 8, b: H - (kb ? 0 : Math.max(nbLift(), safeBottom())) - 8}; }
function menuFit(m, r, g){ g = g==null ? 6 : g; var F = menuFrame(), av = Math.max(80, F.b - F.t);
  if(m.style.maxHeight && m.dataset.mfit){ m.style.maxHeight = ""; m.style.overflowY = ""; delete m.dataset.mfit; }
  var mh = m.offsetHeight; if(mh > av){ m.style.maxHeight = Math.floor(av)+"px"; m.style.overflowY = "auto"; m.style.overscrollBehavior = "contain"; m.dataset.mfit = "1"; mh = av; }
  var top, up = false;
  if(r.bottom + g + mh <= F.b) top = r.bottom + g;
  else if(r.top - g - mh >= F.t){ top = r.top - g - mh; up = true; }
  else { up = r.top - F.t > F.b - r.bottom; top = up ? F.t : F.b - mh; }
  top = Math.max(F.t, Math.min(F.b - mh, top));
  m.style.top = Math.round(top)+"px"; m.style.bottom = "auto";
  return {top:top, h:mh, up:up, oy: Math.round(Math.max(0, Math.min(mh, up ? r.top - top : r.bottom - top)))}; }
/* Menü wächst nachträglich (Inhalt neu gezeichnet, Schrift geladen): erneut einpassen, solange es offen ist; nie bei Tastatur-Lage (kbfl) */
var MFRO = window.ResizeObserver ? new ResizeObserver(function(L){ if(KBSHUT) return;   // Tastatur fährt noch zu: sichtbare Höhe ist noch klein, das Menü passt gleich wieder (sonst springt es, 31.12.2026)
  L.forEach(function(e){ var m = e.target; if(!m.isConnected || m.classList.contains("kbfl") || !m.__mr) return;
  var b = m.getBoundingClientRect(), F = menuFrame(); if(b.top < F.t - 1 || b.bottom > F.b + 1) menuFit(m, m.__mr); }); }) : null;
function menuWatch(m, r){ m.__mr = {top:r.top, bottom:r.bottom, left:r.left, width:r.width}; if(MFRO) MFRO.observe(m); }
/* Menüs mit eigener Lage (oben/unten/rechts gesetzt): danach nur noch ins Bild holen */
function menuKeep(m){ if(!m || m.hidden || m.classList.contains("kbfl")) return; var b = m.getBoundingClientRect(); if(!b.height) return; var F = menuFrame();
  if(b.top >= F.t && b.bottom <= F.b) return; menuFit(m, {top:b.top, bottom:b.top, left:b.left, width:b.width}, 0); }
function jpPopover(id, btn, html, kind){
  var was = $("jpMenu"), same = was && was.getAttribute("data-kind")===kind; closeJpMore(); if(same) return;
  var m = document.createElement("div"); m.id = "jpMenu"; m.className = "addmenu jpmenu"; m.setAttribute("role", "menu"); m.setAttribute("data-id", id); m.setAttribute("data-kind", kind);
  m.innerHTML = html; document.body.appendChild(m);
  var r = btn.getBoundingClientRect(), mw = m.offsetWidth, W = window.innerWidth;
  var left = kind==="more" || kind==="chkm" ? r.right - mw : r.left + r.width/2 - mw/2; left = Math.max(10, Math.min(W - mw - 10, left));
  m.style.left = Math.round(left)+"px"; m.style.right = "auto";
  var f = menuFit(m, r); m.style.transformOrigin = Math.round(r.left + r.width/2 - left)+"px "+f.oy+"px";
  menuWatch(m, r);
  setTimeout(function(){ document.addEventListener("click", jpMoreOut, true); }, 0);
}
function openJpMore(id, btn){ openCardMore(btn, id, "more"); }
function openRatePick(id, btn){
  var v = rateOf(id), dkx = jp && jp.pid===id ? jp.dk : dayOf(id), J = (T().journal||{})[dkx] || {}, hl = !!(P(id) && J.hl===P(id).n);
  var h = "<div class=\"rp-tgs\" role=\"group\" aria-label=\"Markierungen\"><button type=\"button\" data-act=\"jphl\" role=\"menuitemcheckbox\" aria-checked=\""+hl+"\" class=\"rp-hl"+(hl?" sel":"")+"\"><span class=\"ai hlst\">★</span><span>Highlight des Tages</span>"+(hl ? "<b class=\"ck\">✓</b>" : "")+"</button>";
  var ov = isOver(id);
  h += "<button type=\"button\" data-act=\"rateover\" role=\"menuitemcheckbox\" aria-checked=\""+ov+"\" class=\"rp-hl rp-ov"+(ov?" sel":"")+"\"><span class=\"ai\" style=\"color:"+RATE_OLD[2]+";font-weight:800\">↯</span><span>Overrated</span>"+(ov ? "<b class=\"ck\">✓</b>" : "")+"</button></div><div class=\"rp-sep\" role=\"separator\"></div>";
  RATES.forEach(function(r){ h += "<button type=\"button\" data-act=\"rate\" data-v=\""+r[0]+"\" role=\"menuitemradio\" aria-checked=\""+(v===r[0])+"\" class=\"rp"+(v===r[0]?" sel":"")+"\" style=\"--rc:"+r[2]+"\"><span class=\"ai\"><i class=\"dot\"></i></span><span>"+r[1]+"</span>"+(v===r[0] ? "<b class=\"ck\">✓</b>" : "")+"</button>"; });
  jpPopover(id, btn, h, "rate");
}
function rateBadge(id){ var ov = isOver(id) ? " <span class=\"rbadge\" style=\"--rc:"+RATE_OLD[2]+"\">Overrated</span>" : "", v = rateOf(id); if(!v) return ov; var r = rateDef(v); if(!r) return ov; return rateBadge0(r)+ov; }
function rateBadge0(r){ return " <span class=\"rbadge\" style=\"--rc:"+r[2]+"\">"+r[1]+"</span>"; }
function jLine(id){ var p = P(id); return "• "+p.n+(timeOf(id)?" ("+timeOf(id)+")":"")+": "; }
function jHas(J, id){ var p = P(id); return !!(J.text && J.text.indexOf("• "+p.n)>-1); }
function noteOf(id){ var n = T().notes||{}; return n[rootOf(id)] || n[id] || ""; } // eine Notiz je Ort, auch bei mehreren Besuchen
function photosOf(id){ return ((T().photos||{})[id]) || []; }
function visitIds(id){ var r = rootOf(id), t = T(), out = [r]; Object.keys(t.places).forEach(function(k){ if(t.places[k] && t.places[k].of===r) out.push(k); }); return out; }
/* alle Fotos des Orts über alle Besuche – erst der Tag, der gerade offen ist, dann die übrigen nach Datum */
function photosAll(id){ var ids = visitIds(id), seen = {}, out = [];
  ids.sort(function(a, b){ if(a===id) return -1; if(b===id) return 1; return (dayOf(a)||"~") < (dayOf(b)||"~") ? -1 : 1; });
  ids.forEach(function(k){ photosOf(k).forEach(function(ph){ if(!seen[ph]){ seen[ph] = 1; out.push(ph); } }); }); return out; }
function jItem(id, dk){
  var p = P(id), J = (T().journal||{})[dk] || {}, nt = noteOf(id), ph = photosOf(id), isHl = J.hl===p.n;
  return "<li><button type=\"button\" class=\"jcard\" data-act=\"jopen\" data-pid=\""+id+"\" data-day=\""+dk+"\">"+badge(p.c,"width:26px;height:26px")+
    "<span class=\"jc-m\"><b>"+esc(p.n)+(isHl?" <span class=\"star\">★</span>":"")+rateBadge(id)+((CMTS[id]||[]).length?" <span class=\"cmc\">"+ic("comment", "ii")+" "+CMTS[id].length+"</span>":"")+"</b>"+(function(){ var sm = (timeOf(id)?timeOf(id)+" · ":"")+(evLoc(p) ? "in "+esc(evLoc(p).n)+" · " : p.nl ? "Ort fehlt · " : "")+(rateOf(id) || isViewer() ?"":"noch nicht bewertet"); sm = sm.replace(/ · $/, ""); return sm ? "<small>"+sm+"</small>" : ""; })()+
    (nt ? "<span class=\"jc-t\">"+esc(nt)+"</span>" : isRO() ? "" : "<span class=\"jc-t empty\">Tippen, um Notizen und Fotos hinzuzufügen</span>")+
    (ph.length ? "<span class=\"jc-ph\">"+ph.slice(0,4).map(function(x){ return "<img data-ph=\""+x+"\" alt=\"\">"; }).join("")+(ph.length>4?"<i>+"+(ph.length-4)+"</i>":"")+"</span>" : "")+
    "</span></button></li>";
}
// Tagebuch-Einträge: Spots einer Gruppe am Tag (ab zwei besuchten) als ein aufklappbarer Eintrag an der Stelle des ersten
var jgOpen = {}; try { jgOpen = JSON.parse(lsGet("rp-jg")||"{}") || {}; } catch(e){ jgOpen = {}; }
function jItems(ids, dk){ var seen = {}, out = "";
  ids.forEach(function(id){ var g = dgFor(dk, id), mem = g ? ids.filter(function(x){ return dgFor(dk, x)===g; }) : [];
    if(mem.length < 2){ out += jItem(id, dk); return; }
    if(!seen[g]){ seen[g] = 1; out += jGroup(dk, g, mem); } });
  return out; }
function jGroup(dk, g, mem){
  var key = dk+"|"+g, op = !!jgOpen[key], J = (T().journal||{})[dk] || {}, ph = [], hl = false, nc = 0;
  mem.forEach(function(id){ ph = ph.concat(photosOf(id)); if(J.hl && J.hl===P(id).n) hl = true; nc += (CMTS[id]||[]).length; });
  return "<li class=\"jgrp\"><button type=\"button\" class=\"jcard jg-h\" data-act=\"jgtoggle\" data-k=\""+esc(key)+"\" aria-expanded=\""+op+"\">"+
    "<span class=\"jg-ic\">"+GRPICO+"</span><span class=\"jc-m\"><b>"+esc(grpName(g))+(hl ? " <span class=\"star\">★</span>" : "")+(nc ? " <span class=\"cmc\">"+ic("comment", "ii")+" "+nc+"</span>" : "")+"</b>"+
    "<small>"+mem.length+" Spots"+(ph.length ? " · "+ph.length+(ph.length===1 ? " Foto" : " Fotos") : "")+"</small>"+
    (!op && ph.length ? "<span class=\"jc-ph\">"+ph.slice(0,4).map(function(x){ return "<img data-ph=\""+x+"\" alt=\"\">"; }).join("")+(ph.length>4 ? "<i>+"+(ph.length-4)+"</i>" : "")+"</span>" : "")+
    "</span>"+CHEV+"</button>"+(op ? "<ul class=\"jlist jg-l\">"+mem.map(function(id){ return jItem(id, dk); }).join("")+"</ul>" : "")+"</li>";
}
/* Ansicht (Ferdinand 07.12.2026): keine Unterscheidung Plan/Tagebuch mehr. Der Tag läuft von oben nach unten in seiner Reihenfolge
   (Start-Hotel, Stopps, Hotel, Ziel); jeder Stopp zeigt seine Tagebuch-Inhalte (Uhrzeit, Bewertung, Notiz, Fotos). Platzhalter fallen weg; „Erledigte ausblenden“ gilt auch hier. */
function dayFlow(D){
  var dk = D.key, J = (T().journal||{})[dk] || {}, HS = hRimS(D), HT = hRim(D), run = [];
  var ids = ord(dk).filter(function(id){ var p = P(id); return p && p.k!=="slot"; });
  var hrow = function(hh, lbl){ return hh ? "<li><div class=\"jcard jht\"><span class=\"jg-ic\">H</span><span class=\"jc-m\"><b>"+esc(hh.n)+"</b><small>"+lbl+"</small></span></div></li>" : ""; };
  var h = "<div class=\"sec jsolo jflow\">";
  // Telefon (Kartenansicht V1, Entwurf A 08.12.2026): erste Zeile neben dem × – Stopps und erledigt, wie im Plan
  if(k2()){ var jst = ids.filter(function(x){ return P(x).k!=="hotel"; }), jdn = jst.filter(function(x){ return T().done[x]; }).length;
    h += "<p class=\"k2meta\"><span>"+(jst.length ? jst.length+(jst.length===1 ? " Stopp" : " Stopps") : "Noch leer")+"</span>"+(jst.length && !isViewer() ? "<span>"+jdn+" von "+jst.length+" erledigt</span>" : isViewer() ? "<span>Nur ansehen und kommentieren</span>" : "")+"</p>"; }
  flOn(dk).forEach(function(f){ if(f.ad===dk && f.dd!==dk) return; h += "<p class=\"jfl\">"+ic("plane", "ii")+"<b>"+esc((f.a.ci || f.a.c)+" → "+(f.b.ci || f.b.c))+"</b><span class=\"sub\">"+esc(flSub(f))+"</span></p>"; });
  if(J.hl) h += "<p class=\"jhl\"><span class=\"star\">★</span> Highlight: <b>"+esc(J.hl)+"</b></p>";
  var flush = function(){ if(run.length) h += jItems(run, dk); run = []; };
  // „Erledigte ausblenden“ bleibt auch in der Ansicht (Ferdinand 07.12. 21:21)
  if(!isViewer() && ids.some(function(x){ return T().done[x]; })) h += "<label class=\"hdrow\"><input type=\"checkbox\" data-act=\"hidedone\""+(hideDone?" checked":"")+"> Erledigte ausblenden</label>";
  var nHid = 0;
  h += "<ul class=\"jlist\">"+hrow(HS && HS.k!=="apt" ? HS : null, "Start");
  ids.forEach(function(id){ if(hid(id)){ nHid++; return; } if(P(id).k==="hotel"){ flush(); h += hrow(P(id), "Hotel"); } else run.push(id); });
  flush();
  if(nHid) h += "<li><button type=\"button\" class=\"jcard jhid\" data-act=\"hidedone\">"+nHid+(nHid===1?" erledigter Stopp":" erledigte Stopps")+" ausgeblendet · Einblenden</button></li>";
  h += hrow(HT, "Ziel")+"</ul>";
  if(!ids.length) h += "<p class=\"note\">Für diesen Tag ist nichts eingetragen.</p>";
  if(J.text) h += "<div class=\"jtxt\"><h5>Notizen zum Tag</h5><p>"+esc(J.text)+"</p></div>";
  return h+"</div>";
}
/* Ansicht des Tages: Plan oder Tagebuch (Umschalter im Tageskopf). Standard: abgeschlossene Reise in der Ansicht = Tagebuch, sonst Plan */
var dView = {t:"", v:""}; // gilt nur für die Reise, in der umgeschaltet wurde
function dViewOf(){ if(k2() && !isRO()) return "p"; return (dView.t===S.cur && dView.v) || (finJ() ? "j" : "p"); } // Telefon beim Bearbeiten: nur der Plan (Tagebuch am Stopp)
function setDView(v){ dView = {t:S.cur, v:v==="j" ? "j" : "p"}; }
function journalBlock(D, solo){
  var J = (T().journal||{})[D.key] || {}, done = ord(D.key).filter(function(id){ return T().done[id] && P(id); });
  var nNotes = done.filter(function(id){ return noteOf(id) || photosOf(id).length; }).length;
  var info = done.length ? done.length+" besucht"+(nNotes?" · "+nNotes+" mit Notiz/Foto":"") : "leer";
  var h = solo ? "<div class=\"sec jsolo\">" : "<div class=\"sec\"><button type=\"button\" class=\"fold\" data-act=\"jtoggle\" aria-expanded=\""+jOpen+"\"><h4>Tagebuch · "+esc(D.lbl)+"</h4><span class=\"cnt\">"+info+"</span>"+CHEV+"</button>";
  if(!solo && !jOpen) return h+"</div>";
  h += "<div class=\"jr\">";
  flOn(D.key).forEach(function(f){ if(f.ad===D.key && f.dd!==D.key) return; h += "<p class=\"jfl\">"+ic("plane", "ii")+"<b>"+esc((f.a.ci || f.a.c)+" → "+(f.b.ci || f.b.c))+"</b><span class=\"sub\">"+esc(flSub(f))+"</span></p>"; });
  if(J.hl) h += "<p class=\"jhl\"><span class=\"star\">★</span> Highlight: <b>"+esc(J.hl)+"</b></p>";
  h += done.length ? "<ul class=\"jlist\">"+jItems(done, D.key)+"</ul>"
                   : "<p class=\"note\">Hake Stopps im Tagesplan ab. Dann erscheinen sie hier, und du kannst zu jedem Notizen und Fotos festhalten.</p>";
  if(J.text) h += "<label><span>Weitere Notizen zum Tag</span><textarea id=\"jText\" data-j=\"text\" rows=\"3\" maxlength=\"5000\">"+esc(J.text)+"</textarea></label>";
  h += "</div></div>";
  return h;
}
/* Pop-up je Punkt: Bewertung, Notiz, Fotos */
var jp = null;
function openJPop(pid, dk, view){
  if(pid && S.cur) cxSeen(S.cur, pid);   // „Zuletzt angesehen“ im Plus-Panel des Chats
  jp = {pid:pid, dk:dk || dayOf(pid) || "", view:view||null};
  var pq = P(pid); if(pq && !pq.nl) odPrefetch(pq);
  renderJPop();
}
// Story-Balken statt Zähler (Ferdinand 07.12.2026): ein Strich je Foto, gesehene hell, aktuelles weiß; bei vielen Fotos ein Fenster aus PVBMAX Strichen
var PVBMAX = 20;
function pvBarsIn(i, n){ var m = Math.min(n, PVBMAX), s = Math.max(0, Math.min(n - m, i - (m >> 1))), h = "";
  for(var j = s; j < s + m; j++) h += "<i"+(j < i ? " class=\"seen\"" : j===i ? " class=\"cur\"" : "")+"></i>"; return h; }
function pvBarsHTML(i, n){ return n > 1 ? "<div class=\"pv-fsn pv-bars\" id=\"pvFsN\" role=\"img\" aria-label=\"Foto "+(i+1)+" von "+n+"\">"+pvBarsIn(i, n)+"</div>" : ""; }
function pvBarsSet(i, n){ var f = $("pvFsN"); if(!f || n < 2) return; f.innerHTML = pvBarsIn(i, n); f.setAttribute("aria-label", "Foto "+(i+1)+" von "+n); }
// Symbole der Knopfspalte im Foto-Vollbild (Ferdinand 07.12.2026: schöner, ohne Beschriftung; Zahlen bei Herz/Kommentar bleiben). Eigene Zeichnung, 24er-Raster, runde Enden.
var PVIC = {
  like:"<path d=\"M12 20.2s-7.6-4.5-7.6-10.3a4.4 4.4 0 0 1 7.6-3 4.4 4.4 0 0 1 7.6 3c0 5.8-7.6 10.3-7.6 10.3z\"/>",
  cm:"<path d=\"M20.6 11.8a8.6 8.6 0 0 1-12.4 7.7L3.6 20.6l1.2-4.3a8.6 8.6 0 1 1 15.8-4.5z\"/>",
  map:"<path d=\"M12 21.2s-6.8-6.1-6.8-11.4a6.8 6.8 0 0 1 13.6 0c0 5.3-6.8 11.4-6.8 11.4z\"/><circle cx=\"12\" cy=\"9.8\" r=\"2.5\"/>",
  send:"<path d=\"M21 3.2 10.4 13.8\"/><path d=\"M21 3.2 14.3 20.8l-3.9-7L3.3 9.9z\"/>",
  save:"<path d=\"M6.4 4.6c0-.6.5-1.1 1.1-1.1h9c.6 0 1.1.5 1.1 1.1v16l-5.6-3.9-5.6 3.9z\"/>",
  more:"<circle cx=\"5.5\" cy=\"12\" r=\"1.6\" fill=\"currentColor\" stroke=\"none\"/><circle cx=\"12\" cy=\"12\" r=\"1.6\" fill=\"currentColor\" stroke=\"none\"/><circle cx=\"18.5\" cy=\"12\" r=\"1.6\" fill=\"currentColor\" stroke=\"none\"/>"
};
function pvSV(k, fill){ return "<svg viewBox=\"0 0 24 24\" fill=\""+(fill||"none")+"\" stroke=\"currentColor\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+PVIC[k]+"</svg>"; }
function renderJPop(){
  var el = $("jPop"); if(!jp || !P(jp.pid)){ el.hidden = true; return; }
  var p = P(jp.pid), J = (T().journal||{})[jp.dk] || {}, isHl = J.hl===p.n, ph = photosAll(jp.pid), D = dayByKey(jp.dk);
  var h = "<div class=\"ag-card jp sh-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(p.n)+"\" data-id=\""+jp.pid+"\"><button type=\"button\" class=\"ag-x\" data-act=\"jclose\" aria-label=\"Schließen\">×</button>"+edPen("jpen");
  if(jp.view){
    if(jp.list && jp.list.length) ph = jp.list.slice();
    if(ph.indexOf(jp.view) < 0) ph = [jp.view];
    var vi = ph.indexOf(jp.view), Lr = pvLayer();
    Lr.innerHTML = "<img class=\"pv-amb\" alt=\"\" aria-hidden=\"true\"><div class=\"pv-wrap full\" id=\"pvWrap\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Foto\"><div class=\"pv-track\" id=\"pvTrack\">"+ph.map(function(x){ return "<div class=\"pv-slide\" data-v=\""+x+"\"><img data-lz=\""+x+"\" alt=\"Foto\" draggable=\"false\"></div>"; }).join("")+"</div>"+
      (ph.length > 1 ? "<button type=\"button\" class=\"pv-arr l\" data-act=\"phstep\" data-v=\"-1\" aria-label=\"Vorheriges Foto\">‹</button><button type=\"button\" class=\"pv-arr r\" data-act=\"phstep\" data-v=\"1\" aria-label=\"Nächstes Foto\">›</button>" : "")+
      "<div class=\"pv-head\"><span class=\"pv-ttl\" id=\"pvTtl\">"+esc(p.n)+"</span>"+edPen("pv-fs pvpen")+"<button type=\"button\" class=\"pv-fs\" data-act=\"phback\" aria-label=\"Vollbild schließen\">"+PVX+"</button></div>"+
      pvBarsHTML(vi, ph.length)+
      "<div id=\"pvMeta\">"+phMetaHTML(jp.view)+"</div></div>";
    Lr.hidden = false; document.body.classList.add("pvfull"); pvWindow(vi); fillPhotos(Lr); pvInit(vi); return;
  }
  pvHide();
  var planned = !!dayOf(jp.pid), dn = !!T().done[jp.pid], tm = timeOf(jp.pid), shared = !!(META[S.cur] && ((META[S.cur].members||[]).length > 1 || (META[S.cur].viewers||[]).length)); // auch Reise nur mit Beobachtern: Kommentare
  // Entwurf 1 „Ruhig wie die Ortsleiste“ (Ferdinand 07.12.2026): Bereich von unten im Glas der Kartensuche – Kopf, leise Zeile (Tag · Uhrzeit · Gruppe),
  // Knopfleiste wie an der Ortskarte, Fotos mit Kachel „Foto“ rechts, EINE Insel mit Kurztext/Öffnungszeiten und ganzer Notiz,
  // Freunde | Öffentlich nebeneinander, Kommentare wie in der Foto-Ansicht, Kommentarfeld fest unten. Sichtbarkeit des Orts als Glas-Menü am Knopf.
  h += "<div class=\"jp-body\">";
  h += "<div class=\"jp-head\"><span class=\"jp-ic\" style=\"--cc:"+catCol(p.c)+"\">"+icon(p.c)+"</span><div class=\"jp-ht\">"+(!canRename(p) ? "<b>"+esc(p.n)+"</b>" : "<input type=\"text\" class=\"jp-name\" data-act=\"rename\" value=\""+esc(p.n)+"\" maxlength=\"80\" aria-label=\"Name\" autocomplete=\"off\">")+"<small>"+(p.nl ? esc(CATNAME[p.c])+" · "+evNlBtn(p) : evLoc(p) ? esc(CATNAME[p.c])+" · "+evInBtn(p) : esc([CATNAME[p.c], p.addr || nbOf(p) || ""].filter(Boolean).join(" · ")))+"</small></div></div>";
  var I = function(d){ return "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  var rv0 = rateOf(jp.pid), rr = RATES.filter(function(r){ return r[0]===rv0; })[0], pv0 = canPriv() && isPrivP(jp.pid);
  // leise Zeile: Tag (antippen = anderer Tag), Uhrzeit, Gruppe
  h += "<div class=\"jp-ql\">"+dayChip(jp.pid, planned, true);
  // Einheitlicher Aufbau A (Ferdinand 21.12.2026): beim Bearbeiten stehen Uhrzeit und Sichtbarkeit als Zeilen in der Insel „Planung“ (.jp-pls), in der Ansicht leise hier
  var CLK = I("<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M10 6v4l2.6 1.8\"/>");
  if(planned && isRO() && tm) h += "<span class=\"jq jq-t on\">"+CLK+esc(tm)+"</span>";
  if(p.k!=="hotel" && !canPriv() && privSee()){ var vr = visOf4(jp.pid); h += "<span class=\"jq jq-v jp-pv vis-ro vlv-"+vr+"\" role=\"img\" aria-label=\"Sichtbarkeit: "+VISLBL[vr]+"\">"+visIco(vr)+"<span>"+VISLBL[vr]+"</span></span>"; }
  if(!isRO() && grpNames(p)) h += "<button type=\"button\" class=\"jq jq-g\" data-act=\"grppick\" data-id=\""+jp.pid+"\">"+ic("group", "ii")+"<span>"+esc(grpNames(p))+"</span></button>";
  h += "</div>";
  // Knopfleiste: gleich breite Felder in EINER Glaskapsel, Symbol über Text
  var kl = "";
  if(planned && !isRO()) kl += "<button type=\"button\" class=\"jp-k jp-kd"+(dn?" on":"")+"\""+(isRO() ? " disabled" : " data-act=\"done\"")+" aria-pressed=\""+dn+"\">"+I(dn ? "<circle cx=\"10\" cy=\"10\" r=\"7.5\"/><path d=\"M6.5 10.2l2.4 2.4 4.6-4.9\"/>" : "<circle cx=\"10\" cy=\"10\" r=\"7.5\"/>")+"<span>"+(dn ? "Erledigt" : "Abhaken")+"</span></button>";
  if(isRO() ? rr : (planned || dn || rr)) kl += "<button type=\"button\" class=\"jp-k jq-r"+(rr?" set":"")+(isHl?" hl":"")+"\""+(rr ? " style=\"--rc:"+rr[2]+"\"" : "")+(isRO() ? " disabled" : " data-act=\"ratepick\"")+" aria-haspopup=\"menu\" aria-label=\"Bewertung"+(rr ? ": "+rr[1] : "")+(isHl ? ", Highlight des Tages" : "")+"\">"+
       "<svg viewBox=\"0 0 20 20\" fill=\""+(rr ? "currentColor" : "none")+"\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 3.2l2 4.2 4.6.6-3.4 3.2.9 4.5L10 13.5l-4.1 2.2.9-4.5L3.4 8l4.6-.6z\"/></svg><span class=\"jq-rt\">"+(rr ? esc(rr[1]) : "Bewerten")+(isHl ? " ★" : "")+"</span></button>";
  if(!isViewer() && (hasLoc(p) || p.addr)) kl += "<button type=\"button\" class=\"jp-k\" data-act=\"go\">"+I(IC.route)+"<span>Route</span></button>";
  kl += "<button type=\"button\" class=\"jp-k"+(grpNames(p)?" grp":"")+"\" data-act=\"jpmore\" aria-haspopup=\"dialog\" aria-label=\"Mehr\">"+(p.k==="hotel" && pv0 ? ILOCK : I(IC.more))+"<span>Mehr</span></button>";
  // dieselbe weiße Knopfleiste wie an der kleinen Ortskarte (Ferdinand 21.12.2026, ersetzt die runden Einzelknöpfe vom 08.12.)
  h += "<div class=\"jp-kl\">"+kl+"</div>";
  // Fotos als Raster (Entwurf A): erstes groß, zwei klein, beim dritten „+N“; Antippen öffnet alle zum Wischen. „Hinzufügen“ rechts in der Überschrift
  var qn = (function(){ var q = phQueue(); return ph.filter(function(x){ return q.up.indexOf(x) > -1; }).length; })();
  var padd = isRO() ? "" : "<label class=\"jp-add\" for=\"phIn\" aria-label=\"Fotos hinzufügen\">"+I("<path d=\"M2.5 7h2.6l1.4-2h4\"/><path d=\"M12.5 9.8V15.5H2.5V7\"/><circle cx=\"7.5\" cy=\"10.8\" r=\"2.3\"/><path d=\"M15.5 3v6M12.5 6h6\"/>")+"<span>"+(ph.length ? "Foto" : "Foto hinzufügen")+"</span></label>";
  var phB = function(x, more){ var own = phPlace(x), od = own && own!==jp.pid ? dayByKey(dayOf(own)) : null; return "<button type=\"button\" data-act=\"phview\" data-ph=\""+x+"\""+(privSee() && isPrivPh(x, own || jp.pid) ? " class=\"pv-lk\"" : "")+"><img data-ph=\""+x+"\" alt=\"Foto\">"+(privSee() && isPrivPh(x, own || jp.pid) ? "<i>"+ILOCK+"</i>" : privSee() && itemVis("ph", x, own || jp.pid)==="pub" ? "<i class=\"vp\">"+VISPUB+"</i>" : "")+(od ? "<em class=\"phday\" style=\"background:"+dayColor(od)+"\">"+esc(shortD(od.key))+"</em>" : "")+(more ? "<b class=\"jp-gm\">+"+more+"</b>" : "")+"</button>"; };
  if(ph.length) h += "<div class=\"jp-sec jp-phs\"><div class=\"jp-h\"><span>Fotos · "+ph.length+"</span></div><div class=\"jp-grid g"+Math.min(ph.length, 3)+(padd ? " gadd" : "")+"\">"+
       ph.slice(0, 3).map(function(x, k){ return phB(x, k===2 && ph.length > 3 ? ph.length - 3 : 0); }).join("")+padd+"</div>"+
       (qn ? "<p class=\"note jp-phq\">"+qn+(qn===1 ? " Foto" : " Fotos")+" noch nicht hochgeladen</p>" : "")+"</div>";
  else if(padd) h += "<div class=\"jp-sec jp-phs\"><div class=\"jp-strip n0\">"+padd+"</div></div>";
  h += "<input type=\"file\" id=\"phIn\" accept=\"image/*,image/heic,image/heif\" multiple hidden><p class=\"note pherr\" id=\"jpPhErr\" hidden><span></span> <button type=\"button\" class=\"tf-link\" data-act=\"phretry\">Erneut laden</button></p>";
  // Bewertungen: jede Person der Reise, darunter Freunde | Öffentlich
  var me = rateMe(), ra = rateAll(T(), S.cur, jp.pid); if(rv0 && !isViewerOf(S.cur) && !ra.some(function(x){ return x.uid===me; })) ra.unshift({uid:me, v:rv0});
  // Mitreisende, die schon unter „Freunde“ stehen (mit Bewertung), nicht doppelt zeigen
  var frU = {}; if(hasLoc(p)) friendRecs(p).forEach(function(r){ frU[r.by || String(r.key||"").split("/")[0]] = 1; });
  ra = ra.filter(function(x){ return x.uid===me || !frU[x.uid]; });
  ra.sort(function(a, b){ return (b.uid===me) - (a.uid===me); });
  var rws = ra.map(function(x){ var R = RATES.filter(function(r){ return r[0]===x.v; })[0];
    return "<div class=\"jp-row\">"+(x.uid==="_" ? "<span class=\"jp-av\"></span>" : cmAv(x.uid, "jp-av"))+"<span class=\"jp-rt\"><b>"+(x.uid===me ? "Du" : esc(atn(personName(x.uid) || "Mitreisende")))+"</b></span><span class=\"jp-rv\">"+(R ? esc(R[1]) : "")+(x.ov ? (R ? " · " : "")+"Overrated" : "")+"</span></div>"; }).join("");
  if(rws || hasLoc(p)) h += "<div class=\"jp-sec jp-rvs\"><div class=\"jp-h\"><span>Bewertungen</span></div>"+(rws ? "<div class=\"jp-isl jp-rows\">"+rws+"</div>" : "")+(hasLoc(p) ? rvSection(p) : "")+"</div>";
  // Infos: Kurztext, Öffnungszeiten (aufklappbar, ganze Woche), Adresse/Google Maps, ÖPNV
  var inf = "", gUrl = (hasLoc(p) || p.addr) && !p.nl ? gmInfoUrl(p) : "", CH = "<svg class=\"jp-chev\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M8 5l5 5-5 5\"/></svg>";
  if(p.note) inf += "<div class=\"jp-info\"><p class=\"note\">"+esc(p.note)+"</p></div>";
  if(hasLoc(p) && !p.nl) inf += ohLine(p, jp.dk || dayOf(jp.pid));
  if(hasLoc(p) && !p.nl) inf += odJpRows(p, CH);
  if(gUrl) inf += "<a class=\"jp-row jp-gm\" href=\""+esc(gUrl)+"\" target=\"_blank\" rel=\"noopener\">"+ic("pin", "jp-ri")+"<span class=\"jp-rt\"><b>"+esc(p.addr || "Adresse")+"</b><small>In Google Maps öffnen</small></span>"+CH+"</a>";
  if(hasLoc(p) && !p.nl) inf += stationLine(p);
  if(inf) h += "<div class=\"jp-sec jp-infs\"><div class=\"jp-h\"><span>Infos</span></div><div class=\"jp-isl jp-rows\">"+inf+"</div></div>";
  // Planung (nur beim Bearbeiten): Uhrzeit und Sichtbarkeit des Orts als Zeilen einer Insel
  var pls = "";
  if(planned && !isRO()) pls += "<label class=\"jp-row jp-pt"+(tm?" on":"")+"\">"+CLK.replace("<svg ", "<svg class=\"jp-ri\" ")+"<span class=\"jp-rt\"><b>Uhrzeit</b></span><span class=\"jp-pvl\">"+(tm ? esc(tm) : "Keine")+"</span>"+CH+"<input type=\"time\" data-act=\"time\" value=\""+esc(tm)+"\" aria-label=\"Uhrzeit\"></label>";
  if(p.k!=="hotel" && canPriv()){ var vk = visOf4(jp.pid);
    pls += "<button type=\"button\" class=\"jp-row jp-kv vlv-"+vk+(jp.vm ? " open" : "")+"\" data-act=\"jpvm\" aria-haspopup=\"menu\" aria-expanded=\""+!!jp.vm+"\" aria-label=\"Sichtbarkeit: "+VISLBL[vk]+"\"><i class=\"jp-ri\">"+visIco(vk)+"</i><span class=\"jp-rt\"><b>Sichtbar für</b></span><span class=\"jp-pvl\">"+VISLBL[vk]+"</span>"+CH+"</button>"; }
  if(pls) h += "<div class=\"jp-sec jp-pls\"><div class=\"jp-isl jp-rows\">"+pls+"</div></div>";
  // Abschnitte mit Überschrift: Notiz (wächst mit, nie abgeschnitten) → Bewertungen → Infos → Besuche → Kommentare
  var ntx = noteOf(jp.pid), isl = "";
  var nvb = "";
  if(!canPriv() && privSee() && ntx){ var nv0 = isPrivP(jp.pid) ? "priv" : itemVis("n", rootOf(jp.pid), jp.pid); nvb = "<span class=\"jp-pv vis-ro vlv-"+nv0+(nv0==="priv" ? " on" : "")+"\">"+visIco(nv0)+VISLBL[nv0]+"</span>"; }
  if(canPriv()) nvb = isPrivP(jp.pid) ? "<span class=\"jp-pv on\">"+ILOCK+"privat</span>" : (function(){ var nv = itemVis("n", rootOf(jp.pid), jp.pid); return "<button type=\"button\" class=\"jp-pv vlv-"+nv+"\" data-act=\"itemvispick\" data-k=\"n\" data-key=\""+rootOf(jp.pid)+"\" aria-haspopup=\"menu\" aria-label=\"Sichtbarkeit der Notiz: "+VISLBL[nv]+"\">"+IEYE+VISLBL[nv]+"</button>"; })();
  isl += "<div class=\"jp-nsec\">"+(isRO() && !ntx ? "<p class=\"note jp-nonote\">Noch keine Notiz.</p>" : "<textarea id=\"nText\" aria-label=\"Notiz zum Ort\" class=\"jp-t\" data-note=\""+rootOf(jp.pid)+"\" rows=\"1\" maxlength=\"5000\""+(isRO() ? " readonly" : "")+" placeholder=\""+(isRO() ? "Noch keine Notiz." : dn ? "Was hast du hier erlebt?" : "Was willst du hier machen, probieren oder kaufen?")+"\">"+esc(ntx)+"</textarea>")+"</div>";
  h += "<div class=\"jp-sec jp-nsw\"><div class=\"jp-h\"><span>Notiz</span>"+nvb+"</div><div class=\"jp-isl\">"+isl+"</div></div>";
  // Besuche: erst ab zwei Besuchen (einer steht schon in der Zeile oben); Antippen öffnet den Tag
  var vs = visitsOf(jp.pid);
  if(vs.length > 1) h += "<div class=\"jp-sec jp-vis\"><div class=\"jp-h\"><span>Besuche</span></div><div class=\"jp-isl jp-rows\">"+vs.map(function(v){ var Dv = dayByKey(v.k), tv = timeOf(v.id), dv = !!T().done[v.id];
    return Dv ? "<button type=\"button\" class=\"jp-row\" data-act=\"gotoday\" data-day=\""+esc(v.k)+"\"><span class=\"b jp-db"+yel(Dv)+"\" style=\"background:"+dayColor(Dv)+"\">"+Dv.n+"</span><span class=\"jp-rt\"><b>"+esc(Dv.lbl)+(tv ? " · "+esc(tv) : "")+"</b>"+(dv ? "<small>erledigt</small>" : "")+"</span>"+(dv ? ic("ok", "jp-ok") : CH)+"</button>" : ""; }).join("")+"</div></div>";
  var cmOn = acct.user && KNOWN[S.cur] && shared;
  if(cmOn) h += "<div class=\"jp-sec jp-cms\"><div class=\"jp-h\"><span>Kommentare</span></div><div id=\"cmList\" class=\"cmlist\">"+cmListHTML(jp.pid)+"</div></div>";
  h += "<p class=\"note\" id=\"jpNote\" hidden></p></div>";
  // Kommentarfeld fest unten; Sichtbarkeit des Kommentars als leise Zeile darüber (Menü statt zwei großer Knöpfe)
  if(cmOn) h += "<form class=\"jp-cmf\" id=\"cmForm\">"+(isPubP(jp.pid) && !/^(ph|lk):/.test(jp.pid) ? "<button type=\"button\" class=\"jp-cmsh\" data-act=\"cmshpick\" aria-haspopup=\"menu\">"+cmshLbl()+"</button>" : "")+
    "<div class=\"jp-cmr\">"+cmAv(acct.user.uid, "cmav")+"<input type=\"text\" id=\"cmIn\" maxlength=\"1000\" placeholder=\"Kommentieren …\" aria-label=\"Kommentieren, mit @ Mitreisende erwähnen\" autocomplete=\"off\"><button type=\"submit\" class=\"jp-snd\" aria-label=\"Senden\">"+I("<path d=\"M10 16V4M5 9l5-5 5 5\"/>")+"</button></div></form>";
  h += "</div>";
  el.classList.add("sh-on", "jpsh");
  // Neuaufbau bei offenem Fenster (Menü, Bewertung, neue Daten): nicht erneut einfliegen lassen, Scrollstand bleibt
  var was = !el.hidden && el.querySelector(".ag-card.jp .jp-body"), st0 = was ? was.scrollTop : 0;
  el.innerHTML = h; el.hidden = false; document.body.classList.add("glass"); fillPhotos(el);
  if(was){ var jc0 = el.querySelector(".ag-card"), jb = el.querySelector(".jp-body"); if(jc0) jc0.style.animation = "none"; if(jb) jb.scrollTop = st0; }
  jpGrow($("nText"));
  // × außerhalb der scrollenden Fläche: sitzt fest oben rechts
  var jcd = el.querySelector(".ag-card.jp"), jx = jcd && jcd.querySelector(":scope > .ag-x"); if(jx){ var jw = document.createElement("div"); jw.className = "jp-wrap"; el.insertBefore(jw, jcd); jw.appendChild(jcd); jw.appendChild(jx); var jpn = jcd.querySelector(":scope > .edpen"); if(jpn) jw.appendChild(jpn);
    // die ganze Hülle (Karte + × + Stift/Auge) fährt ein und wird gewischt – sonst blieben × und Stift stehen (Ferdinand 08.12.2026)
    if(was) jw.style.setProperty("animation", "none", "important"); }
  // Scrollstand NACH dem Einhängen in die Hülle setzen: Verschieben im DOM setzt scrollTop auf 0 (Sprung nach oben beim Aufklappen, Ferdinand 08.12.)
  if(was){ var jb2 = el.querySelector(".jp-body"); if(jb2) jb2.scrollTop = st0; }
  if(nbOn()) jpGrow($("nText")); // Leiste unten: in der Hülle 8 px Rand je Seite → Notiz neu messen
  if(jp.vm && canPriv() && p.k!=="hotel") jpVisMenu(el.querySelector(".jp-wrap"));
  if(nbOn()) placeFloating(); // Kartenknöpfe über die Detailansicht (oder ausblenden)
}
/* REGEL Aufklappen (Ferdinand 08.12.): nie wegspringen – der aufgeklappte Inhalt wird ganz sichtbar (nur so weit scrollen wie nötig) */
function jpReveal(sel){ var el = $("jPop"); if(!el || el.hidden) return; var b = el.querySelector(".jp-body"), x = el.querySelector(sel); if(!b || !x) return;
  var br = b.getBoundingClientRect(), xr = x.getBoundingClientRect(), pad = 12;
  if(xr.bottom > br.bottom - pad) b.scrollTop += Math.min(xr.bottom - br.bottom + pad, xr.top - br.top - pad); }
/* Notiz wächst mit dem Text – nie abgeschnitten (Ferdinand 07.12.) */
function jpGrow(t){ if(!t || t.tagName!=="TEXTAREA") return; t.style.height = "auto"; t.style.height = (t.scrollHeight + 2)+"px"; }
document.addEventListener("input", function(e){ if(e.target && e.target.id==="nText") jpGrow(e.target); });
/* Sichtbarkeit des Kommentars: leise Zeile über dem Feld */
function cmshLbl(){ return (CMSHARE ? ic("friends", "ii")+"<span>Auch für Freunde sichtbar</span>" : ic("trip", "ii")+"<span>Sichtbar nur für die Reise</span>")+CHEV; }
function openCmShare(btn){
  var row = function(v, ico, t, s){ var on = CMSHARE===(v==="1"); return "<button type=\"button\" role=\"menuitemradio\" data-act=\"cmshare\" data-v=\""+v+"\" aria-checked=\""+on+"\"><span class=\"ai\">"+ico+"</span><span class=\"cm-t\"><b>"+t+"</b><small>"+s+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  jpPopover(jp ? jp.pid : "", btn, "<div class=\"vp-h\">Kommentar sichtbar für</div>"+row("0", ic("trip"), "Nur die Reise", "Mitreisende und Beobachter")+row("1", ic("friends"), "Auch für Freunde", "Freunde sehen ihn beim veröffentlichten Ort"), "cmsh");
}
/* Sichtbarkeit des Orts als Glas-Menü am Knopf der Knopfleiste (statt drei Kapseln + Schalter im Fenster) */
function jpVisMenu(wrap){
  if(!wrap || !jp) return; var vv = visOf(jp.pid), vis1 = wasVisited(jp.pid);
  var m = document.createElement("div"); m.className = "jp-vmenu"; m.setAttribute("role", "menu"); m.setAttribute("aria-label", "Sichtbarkeit");
  m.innerHTML = "<div class=\"vp-h\">Ort sichtbar für</div><div class=\"vis-seg\" role=\"radiogroup\" aria-label=\"Sichtbarkeit\">"+
    [["priv", ILOCK, "Privat", "Nur Mitreisende"], ["trip", VISTRIP, "Reise", "Mitreisende und Beobachter"], ["pub", VISPUB, "Freunde", vis1 ? "Veröffentlicht, Freunde sehen Ort und Bewertung" : "Erst nach dem Besuch"]].map(function(o){
      return "<button type=\"button\" role=\"radio\" data-act=\"vis\" data-v=\""+o[0]+"\" aria-checked=\""+(vv===o[0])+"\" class=\"vs-"+o[0]+(o[0]==="pub" && !vis1 ? " off" : "")+"\"><span class=\"ai vlc-"+o[0]+"\">"+o[1]+"</span><span class=\"cm-t\"><b>"+o[2]+"</b><small>"+o[3]+"</small></span>"+(vv===o[0] ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join("")+"</div>"+
    (vv==="priv" ? privToInline("p", jp.pid) : "")+
    (vv==="pub" ? "<button type=\"button\" class=\"vis-all"+(isPubA(jp.pid) ? " on" : "")+"\" data-act=\"vis\" data-v=\""+(isPubA(jp.pid) ? "pub" : "all")+"\" role=\"switch\" aria-checked=\""+isPubA(jp.pid)+"\"><span class=\"ai\">"+VISALL+"</span><span class=\"cm-t\"><b>Auch öffentlich</b><small>"+(isPubA(jp.pid) ? "An – alle Nutzer sehen den Ort in Entdecken" : "Aus – bisher sehen ihn nur Freunde")+"</small></span><em class=\"sw-mini"+(isPubA(jp.pid) ? " on" : "")+"\" aria-hidden=\"true\"></em></button>" : "")+
    (vv!=="priv" ? "<p class=\"note vis-hint\">"+(vv==="pub" ? "Notiz und Fotos gibst du einzeln über das Auge frei." : "Notiz und Fotos stellst du über das Auge einzeln auf Privat oder Reise.")+"</p>" : "")+
    (vv==="pub" && !recShare ? "<p class=\"note vis-hint\">Teilen mit Freunden ist in den Einstellungen ausgeschaltet – der Ort wird erst geteilt, wenn du es wieder einschaltest.</p>" : "");
  wrap.appendChild(m);
  var b = wrap.querySelector(".jp-kv"); if(!b) return;
  var wr = wrap.getBoundingClientRect(), br = b.getBoundingClientRect(), mw = m.offsetWidth, mh = m.offsetHeight;
  var left = Math.max(12, Math.min(wr.width - mw - 12, br.left - wr.left + br.width/2 - mw/2));
  m.style.left = Math.round(left)+"px"; menuFit(m, br); m.style.top = Math.round(parseFloat(m.style.top) - wr.top)+"px";   // Lage im Bildschirm, absolut im Bereich
}
// Tipp in der Fläche außerhalb des Menüs schließt es (Tipp wird nicht verschluckt)
document.addEventListener("pointerdown", function(e){
  if(!jp || !jp.vm || !e.target.closest) return; var el = $("jPop"); if(!el || el.hidden || !el.contains(e.target)) return;
  if(e.target.closest(".jp-vmenu, [data-act=jpvm]")) return;
  jp.vm = false; var m = el.querySelector(".jp-vmenu"); if(m) m.remove(); var b = el.querySelector(".jp-kv"); if(b){ b.classList.remove("open"); b.setAttribute("aria-expanded", "false"); }
}, true);
/* Tag-Chip: zeigt den zugeordneten Tag; Antippen ordnet den Punkt einem anderen Tag zu */
function dayChip(pid, noTime, short){
  var k = dayOf(pid), D = k && dayByKey(k);
  var cal = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><path d=\"M4 6l4 4 4-4\"/></svg>";
  if(!D) return isRO() ? "" : "<button type=\"button\" class=\"jp-day none\" data-act=\"revisit\" data-pid=\""+pid+"\" aria-haspopup=\"dialog\">Keinem Tag zugeordnet"+cal+"</button>";
  var inner = "<span class=\"b"+yel(D)+"\" style=\"background:"+dayColor(D)+"\">"+D.n+"</span><span>"+esc(short ? (D.lbl.split(" ")[1] || D.lbl) : D.lbl)+(timeOf(pid) && !noTime ? " · "+esc(timeOf(pid)) : "")+"</span>";
  if(isRO()) return "<span class=\"jp-day\">"+inner+"</span>";
  return "<button type=\"button\" class=\"jp-day\" data-act=\"movepop\" data-pid=\""+pid+"\" aria-haspopup=\"dialog\" aria-label=\"Tag "+D.n+", "+esc(D.lbl)+" – anderem Tag zuordnen\">"+inner+cal+"</button>";
}
/* ---------- Foto-Ansicht: wischen, liken, kommentieren (Kommentare mit pid "ph:<Foto>", Likes "lk:<Foto>") ---------- */
function phSocial(){ return !!(acct.user && fbDb && KNOWN[S.cur] && META[S.cur] && ((META[S.cur].members||[]).length > 1 || (META[S.cur].viewers||[]).length)); }
function phLikes(ph){ return (CMTS["lk:"+ph] || []).filter(function(c, i, a){ return a.findIndex(function(y){ return y.by===c.by; })===i; }); }
function phWho(c){ var f = FR.friends.filter(function(x){ return x.uid===c.by; })[0], pn = f && f.name ? "" : personName(c.by); return f && f.name ? atn(f.name) : pn ? atn(pn) : c.email || "Jemand"; }
function phMetaHTML(ph){
  // unten links: Ort, Fototext, Tag und Sichtbarkeit (Entwurf 2 „rechts wie Reels“, weicher Schatten statt Kasten)
  var cap = captOf(ph), ipid = phPlace(ph) || (jp && jp.pid), ip = P(ipid), idk = ipid && dayOf(ipid), iD = idk && dayByKey(idk), vH = "";
  if(jp && !canPriv() && privSee()){ var phr = isPrivPh(ph, ipid) ? "priv" : itemVis("ph", ph, ipid); vH = "<span class=\"pv-iv vlv-"+phr+"\">"+visIco(phr)+VISLBL[phr]+"</span>"; }
  if(jp && canPriv()){ var phv = itemVis("ph", ph, ipid); vH = "<button type=\"button\" class=\"pv-iv vlv-"+phv+"\" data-act=\"itemvispick\" data-k=\"ph\" data-key=\""+ph+"\" aria-haspopup=\"menu\" aria-label=\"Sichtbarkeit des Fotos: "+VISLBL[phv]+"\">"+visIco(phv)+VISLBL[phv]+"</button>"; }
  var mt = [iD ? "<span class=\"pv-id\"><i class=\""+yel(iD).trim()+"\" style=\"background:"+dayColor(iD)+"\">"+iD.n+"</i>"+esc(iD.lbl)+"</span>" : ""].filter(Boolean);
  var capH = "<div class=\"pv-cap pv-info\">"+(ip ? "<b class=\"pv-pn\">"+esc(ip.n)+"</b>" : "")+
    (cap ? "<p"+(isRO() ? "" : " data-act=\"capedit\" data-ph=\""+ph+"\" role=\"button\" tabindex=\"0\"")+">"+esc(cap)+"</p>" : (isRO() ? "" : "<button type=\"button\" class=\"pv-capadd\" data-act=\"capedit\" data-ph=\""+ph+"\">＋ Text zum Foto</button>"))+
    (typeof tgLine==="function" ? tgLine("p", S.cur, ph, "pv-tg") : "")+
    (mt.length || vH ? "<div class=\"pv-mt\">"+mt.join("")+(mt.length && vH ? "<span class=\"pv-dot\">·</span>" : "")+vH+"</div>" : "")+"</div>";
  var soc = phSocial(), h = capH+"<div class=\"pv-side\">", SV = function(d, fill){ return "<svg viewBox=\"0 0 20 20\" fill=\""+(fill||"none")+"\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg>"; };
  var L = soc ? phLikes(ph) : [], mine = soc && L.some(function(c){ return c.by===acct.user.uid; }), C = soc ? (CMTS["ph:"+ph] || []) : [];
  if(soc){
    h += "<button type=\"button\" class=\"pvi pv-like"+(mine?" on":"")+"\" data-act=\"phlike\" data-ph=\""+ph+"\" aria-pressed=\""+mine+"\" aria-label=\""+(mine?"Gefällt mir nicht mehr":"Gefällt mir")+"\">"+pvSV("like", mine ? "currentColor" : "none")+"<span>"+(L.length || "")+"</span></button>";
    h += "<button type=\"button\" class=\"pvi"+(pvCm?" on":"")+"\" data-act=\"pvcm\" aria-expanded=\""+pvCm+"\" aria-label=\"Kommentare\">"+pvSV("cm")+"<span>"+(C.length || "")+"</span></button>";
  }
  var mpid = phPlace(ph) || (jp && jp.pid); if(mpid && P(mpid) && hasLoc(P(mpid))) h += "<button type=\"button\" class=\"pvi\" data-act=\"phmap\" data-pid=\""+mpid+"\" aria-label=\"Auf der Karte zeigen\">"+pvSV("map")+"</button>";
  if(acct.user) h += "<button type=\"button\" class=\"pvi\" data-act=\"phsend\" data-ph=\""+ph+"\" aria-label=\"Im Chat schicken\">"+pvSV("send")+"</button>";
  if(!isRO()) h += "<button type=\"button\" class=\"pvi"+(CAMF[ph] && !CAMF[ph].saved ? " pv-save hot" : "")+"\" data-act=\"phmore\" data-ph=\""+ph+"\" aria-haspopup=\"menu\" aria-label=\"Mehr: Zuordnen, Sichern, Löschen\">"+pvSV("more")+"</button>";
  h += "</div>";
  if(soc && pvCm){
    var others = L.filter(function(c){ return c.by!==acct.user.uid; });
    var who = mine ? (others.length ? "dir und "+(others.length===1 ? phWho(others[0]) : others.length+" anderen") : "dir") : others.length===1 ? phWho(others[0]) : others.length ? others.length+" Personen" : "";
    var stk = L.slice().sort(function(x, y){ return (y.by===acct.user.uid) - (x.by===acct.user.uid); }).slice(0, 3);
    h += "<div class=\"pv-panel kbdock"+(PVFULL ? " full" : "")+"\" role=\"dialog\" aria-label=\"Kommentare\"><div class=\"pv-grip\" aria-hidden=\"true\"></div>"+
         "<div class=\"pv-ph\"><button type=\"button\" class=\"x\" data-act=\"pvcm\" aria-label=\"Kommentare schließen\">"+PVX+"</button><b>Kommentare</b><span class=\"pv-sp\"></span></div>"+
         (who ? "<p class=\"pv-who\"><span class=\"pv-stk\">"+stk.map(function(c){ return "<span class=\"pfo-lk\""+pfoA(c.by)+">"+cmAv(c.by, "cmav s")+"</span>"; }).join("")+"</span><span"+(!mine && others.length===1 ? pfoA(others[0].by) : "")+">Gefällt "+esc(who)+"</span></p>" : "")+
         "<div id=\"pvCm\" class=\"cmlist ig\">"+(C.length ? cmIgHTML("ph:"+ph) : "<p class=\"note pv-none\"><b>Noch keine Kommentare</b>Schreib den ersten.</p>")+"</div>"+
         "<div class=\"pv-quick\" role=\"group\" aria-label=\"Emoji einfügen\">"+PVEMO.map(function(e){ return "<button type=\"button\" data-act=\"cmemoji\" data-v=\""+e+"\" aria-label=\"Emoji "+e+" einfügen\">"+e+"</button>"; }).join("")+"</div>"+
         "<form class=\"pv-in\" id=\"phcForm\"><div class=\"pv-re\" id=\"pvRe\""+(REPLY && REPLY.pid==="ph:"+ph ? "" : " hidden")+">"+(REPLY && REPLY.pid==="ph:"+ph ? pvReTxt() : "")+"</div><div class=\"pv-inr\">"+cmAv(acct.user.uid, "cmav")+
         "<input type=\"text\" id=\"phcIn\" maxlength=\"1000\" placeholder=\"Kommentieren …\" autocomplete=\"off\" enterkeyhint=\"send\" aria-label=\"Kommentar\">"+
         "<button type=\"submit\" class=\"pv-send\" aria-label=\"Senden\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M10 16V4M5 9l5-5 5 5\"/></svg></button></div></form></div>";
  }
  return h;
}
/* ---------- Kommentare im Foto wie Instagram: Herz je Kommentar ("lc:<Kommentar>"), Antworten eingerückt unter dem ersten Kommentar ---------- */
var PVEMO = ["❤️", "😍", "😋", "🔥", "👏", "😮"], CMOPEN = {}, PVFULL = false;
function cmAv(u, cls){ if(acct.user && u===acct.user.uid) return avHTML(cls); return chAv(u, cls); }
function cmLikes(cid){ return (CMTS["lc:"+cid] || []).filter(function(c, i, a){ return a.findIndex(function(y){ return y.by===c.by; })===i; }); }
function cmAgo(at){ if(!at) return ""; var m = Math.max(0, Math.round((Date.now() - at) / 60000));
  if(m < 1) return "Jetzt"; if(m < 60) return m+" Min."; if(m < 1440) return Math.round(m/60)+" Std."; if(m < 10080) return Math.round(m/1440)+" T.";
  return new Date(at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}); }
// Wurzel eines Antwort-Fadens: der erste Kommentar, auf den (über Antworten) geantwortet wurde
function cmRoot(c, list){ var seen = {}, cur = c; while(cur && cur.replyTo && !seen[cur.id]){ seen[cur.id] = 1; var up = list.filter(function(x){ return x.id===cur.replyTo; })[0]; if(!up) break; cur = up; } return cur; }
function cmIgOne(c, re){
  var me = acct.user && acct.user.uid, mine = c.by===me, nm = personName(c.by) || (CHPROF[c.by] && CHPROF[c.by].name) || "", who = nm || c.email || "Jemand";
  var L = cmLikes(c.id), on = L.some(function(x){ return x.by===me; });
  var HP = "<path d=\"M10 17s-6.5-4-6.5-8.6A3.6 3.6 0 0 1 10 6.3a3.6 3.6 0 0 1 6.5 2.1C16.5 13 10 17 10 17z\"/>";
  return "<div class=\"cm ig"+(re ? " re" : "")+(mine ? " mine" : "")+"\" data-cid=\""+esc(c.id)+"\"><span class=\"pfo-lk\""+pfoA(c.by)+">"+cmAv(c.by, re ? "cmav s" : "cmav")+"</span>"+
    "<div class=\"cm-b\"><p><b"+pfoA(c.by)+">"+esc(who)+"</b> "+cmText(c.text)+"</p><div class=\"cm-m\"><span>"+cmAgo(c.at)+"</span>"+(L.length ? "<span>"+L.length+" „Gefällt mir“</span>" : "")+
    (me ? "<button type=\"button\" data-act=\"cmreply\" data-cid=\""+esc(c.id)+"\" data-by=\""+esc(c.by||"")+"\" data-name=\""+esc(nm)+"\">Antworten</button>" : "")+
    (mine ? "<button type=\"button\" class=\"cm-del\" data-act=\"cmdel\" data-cid=\""+esc(c.id)+"\">Löschen</button>" : me && c.by ? "<button type=\"button\" class=\"cm-rep\" data-act=\"cmrep\" data-cid=\""+esc(c.id)+"\">Melden</button>" : "")+
    (cmShareable(c) ? (mine && !isROc() ? "<button type=\"button\" class=\"cmsh"+(c.share===true?" on":"")+"\" data-act=\"cmsharetog\" data-cid=\""+esc(c.id)+"\" aria-pressed=\""+(c.share===true)+"\">"+(c.share===true ? "Auch für Freunde" : "Nur Reise")+"</button>" : (c.share===true ? "<span class=\"cmsh on\">Auch für Freunde</span>" : "")) : "")+"</div></div>"+
    (me ? "<button type=\"button\" class=\"cm-hrt"+(on ? " on" : "")+"\" data-act=\"cmlike\" data-cid=\""+esc(c.id)+"\" aria-pressed=\""+on+"\" aria-label=\""+(on ? "Gefällt mir nicht mehr" : "Gefällt mir")+"\"><svg viewBox=\"0 0 20 20\" fill=\""+(on ? "currentColor" : "none")+"\" stroke=\"currentColor\" stroke-width=\"1.8\" aria-hidden=\"true\">"+HP+"</svg><span>"+(L.length || "")+"</span></button>" : "")+"</div>";
}
function cmIgHTML(pid){
  var list = (CMTS[pid] || []).filter(function(c){ return !isBlocked(c.by); }), tops = [], kids = {};   // Blockierte: Kommentare ausgeblendet (Apple 1.2)
  list.forEach(function(c){ var r = cmRoot(c, list); if(r===c) tops.push(c); else (kids[r.id] = kids[r.id] || []).push(c); });
  // Antworten zugeklappt wie bei Instagram (Ferdinand 11.12.2026): der Kommentar steht immer, seine Antworten erst nach „N Antworten ansehen“,
  // „Antworten ausblenden“ schon ab der ersten Antwort. Wer selbst antwortet, klappt den Faden auf (cmreply → CMOPEN).
  // Ausnahme (Ferdinand 11.12.2026, nach v1067): Stammt die ERSTE Antwort von der Person, die das Foto gepostet hat, bleibt sie auch zugeklappt stehen.
  var own = /^ph:/.test(pid) ? phByGet(pid.slice(3)) : "";
  return tops.map(function(c){ var k = (kids[c.id] || []).slice().sort(function(a, b){ return (a.at || 0) - (b.at || 0); }), open = !!CMOPEN[c.id] && k.length > 0;
    var keep = own && k.length && k[0].by===own ? 1 : 0, shown = open ? k : k.slice(0, keep), rest = k.length - keep;
    return "<div class=\"cm-th\">"+cmIgOne(c, false)+shown.map(function(x){ return cmIgOne(x, true); }).join("")+
      (rest > 0 ? "<button type=\"button\" class=\"cm-more\" data-act=\"cmmore\" data-cid=\""+esc(c.id)+"\" aria-expanded=\""+open+"\">"+(open ? "Antworten ausblenden" : keep ? (rest===1 ? "1 weitere Antwort ansehen" : rest+" weitere Antworten ansehen") : rest===1 ? "1 Antwort ansehen" : rest+" Antworten ansehen")+"</button>" : "")+"</div>"; }).join("");
}
/* Wer hat das Foto gepostet (photos/{id}.by)? Steht nur im Foto-Dokument: beim Laden merken, sonst einmal nachlesen und die Kommentare neu zeichnen. */
var PHBY = {};
function phByGet(ph){ if(PHBY[ph]!=null) return PHBY[ph] || "";
  var q = typeof phQueue==="function" ? phQueue() : null; if(q && q.up && q.up.indexOf(ph) > -1 && acct.user){ PHBY[ph] = acct.user.uid; return PHBY[ph]; }   // noch nicht hochgeladen = eigenes
  if(!fbDb || !S.cur) return ""; PHBY[ph] = "";
  phCol(S.cur).doc(ph).get().then(function(d){ var v = d.exists && d.data(), by = v && v.by || ""; PHBY[ph] = by; if(by && jp && jp.view===ph) phMetaRefresh(); }).catch(function(){});
  return ""; }
function pvReTxt(){ var me = acct.user && REPLY && REPLY.uid===acct.user.uid; return "<span>"+(me ? "Antwort auf deinen Kommentar" : "Antwort an "+esc(REPLY && REPLY.name || "Kommentar"))+"</span><button type=\"button\" data-act=\"cmrecancel\" aria-label=\"Antwort abbrechen\">"+PVX+"</button>"; }
function pvReBar(){ var b = $("pvRe"); if(!b) return; var on = !!(REPLY && jp && jp.view && REPLY.pid==="ph:"+jp.view); b.hidden = !on; b.innerHTML = on ? pvReTxt() : ""; }
function cmLike(cid){
  var c = cmById(cid); if(!c || !acct.user || !fbDb) return;
  var me = acct.user.uid, key = "lc:"+cid, mine = cmLikes(cid).some(function(x){ return x.by===me; }), ref = tripRef(S.cur).collection(c.col || cmCol(c.pid)).doc("lc_"+cid+"_"+me);
  var L = CMTS[key] = (CMTS[key] || []).filter(function(x){ return x.by!==me; });
  if(!mine) L.push({id:"lc_"+cid+"_"+me, pid:key, by:me, at:Date.now(), text:"❤", col:c.col});
  phMetaRefresh(); cmListRefresh(); if(!mine && !FX.off()){ var hb = document.querySelector("#pvCm .cm[data-cid=\""+esc(cid)+"\"] .cm-hrt svg, #cmList .cm[data-cid=\""+esc(cid)+"\"] .cm-hrt svg"); if(hb && hb.animate) hb.animate([{transform:"scale(1)"}, {transform:"scale(1.35)"}, {transform:"scale(1)"}], {duration:320, easing:"cubic-bezier(.2,.9,.3,1.3)"}); }
  (mine ? ref.delete() : ref.set({pid:key, text:"❤", by:me, email:myMail(), at:Date.now(), cby:c.by||"", on:c.pid||""})).catch(function(e){ toast("Gefällt mir nicht gespeichert: "+(e && e.message), false); });
}
// Griff/Kopf des Kommentarbereichs ziehen: runter = schließen. Nur EINE Höhe, darin scrollen (Ferdinand 21.12.2026: „keine zwei Größen“)
(function(){ var y0 = null, pnl = null, dy = 0;
  function start(e){ var t = e.target.closest && e.target.closest(".pv-panel .pv-grip, .pv-panel .pv-ph"); if(!t || e.target.closest(".x")) return;
    pnl = t.closest(".pv-panel"); y0 = (e.touches ? e.touches[0] : e).clientY; dy = 0; pnl.style.transition = "none"; }
  function move(e){ if(y0===null || !pnl) return; dy = (e.touches ? e.touches[0] : e).clientY - y0; pnl.style.transform = dy > 0 ? "translateY("+dy+"px)" : ""; if(e.cancelable) e.preventDefault(); }
  function end(){ if(y0===null || !pnl) return; var d = dy, p0 = pnl; y0 = null; pnl = null; p0.style.transition = ""; p0.style.transform = "";
    if(Math.abs(d) < 6){ return; }
    if(d > 60){ pvCm = false; REPLY = null; var ae = document.activeElement; if(ae && ae.id==="phcIn") ae.blur(); }
    phMetaRefresh(); }
  document.addEventListener("touchstart", start, {passive:true}); document.addEventListener("touchmove", move, {passive:false}); document.addEventListener("touchend", end, {passive:true});
  document.addEventListener("mousedown", start); document.addEventListener("mousemove", function(e){ if(y0!==null) move(e); }); document.addEventListener("mouseup", end);
})();
/* „Mehr“ in der Foto-Ansicht: Zuordnen, Sichern, Löschen */
function openPhMore(ph, btn){
  var own = phPlace(ph) || (jp && jp.pid), op = P(own), I = function(d, cls){ return "<span class=\"ai"+(cls?" "+cls:"")+"\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+d+"</svg></span>"; };
  var row = function(act, ic, tx, sub, extra){ return "<button type=\"button\" role=\"menuitem\" data-act=\""+act+"\" data-ph=\""+ph+"\""+(extra||"")+">"+ic+"<span class=\"cm-t\"><b>"+tx+"</b>"+(sub?"<small>"+sub+"</small>":"")+"</span></button>"; };
  var h = row("phmovepop", I(IC.pin), "Foto zuordnen", op ? "Jetzt: "+esc(op.n) : "");
  if(typeof tgCan==="function" && acct.user && KNOWN[S.cur] && META[S.cur] && !isViewerOf(S.cur)){ var tgn = tgList("p", S.cur, ph).length; h += "<button type=\"button\" role=\"menuitem\" data-act=\"tgpick\" data-k=\"p\" data-a=\""+esc(S.cur)+"\" data-b=\""+ph+"\">"+I(IC.tag)+"<span class=\"cm-t\"><b>Personen markieren</b>"+(tgn ? "<small>"+tgn+" markiert</small>" : "")+"</span></button>"; }
  h += row("phsave", I(IC.download), "In Fotos sichern", CAMF[ph] && !CAMF[ph].saved ? "Noch nicht in deiner Mediathek" : "");
  h += row("phdel", I(IC.del, "warn"), "Foto löschen", "", " class=\"del\"");
  jpPopover("ph", btn, h, "phmore");
}
/* Foto nachträglich einem anderen Ort zuordnen (nächste Orte zuerst) */
var phMv = null;
function openPhMove(ph){
  if(!jp) return; var from0 = phPlace(ph) || jp.pid; phMv = {ph:ph, from:from0};
  var src = P(from0), t = T(), list = Object.keys(t.places).map(P).filter(function(p){ return p && !p.of && p.k!=="slot" && p.id!==from0; });
  if(hasLoc(src)) list.sort(function(a, b){ return (hasLoc(a) ? dist(src, a) : 1e9) - (hasLoc(b) ? dist(src, b) : 1e9); });
  else list.sort(function(a, b){ return a.n.localeCompare(b.n); });
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Foto zuordnen\"><div class=\"pop-head\"><h4>Foto zuordnen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div><div class=\"pop-list addlist\">";
  if(src){ var sdk = dayOf(src.id), sD = sdk && dayByKey(sdk);
    h += "<div class=\"phmv-lbl\">Aktuell zugeordnet</div><div class=\"phmv-cur\"><span class=\"ai\" style=\"--cc:"+catCol(src.c)+";color:var(--cc)\">"+icon(src.c)+"</span><span class=\"dt\"><b>"+esc(src.n)+"</b><small>"+esc(sD ? sD.lbl : "Gemerkt")+"</small></span><b class=\"ck\">✓</b></div><div class=\"phmv-lbl\">Anderem Ort zuordnen</div>"; }
  list.slice(0, 12).forEach(function(p){
    var dk = dayOf(p.id), D = dk && dayByKey(dk), d = hasLoc(src) && hasLoc(p) ? dist(src, p) : null;
    h += "<button type=\"button\" data-act=\"phmoveto\" data-v=\""+p.id+"\"><span class=\"ai\" style=\"--cc:"+catCol(p.c)+";color:var(--cc)\">"+icon(p.c)+"</span><span class=\"dt\"><b>"+esc(p.n)+"</b><small>"+esc([d!=null ? fmtDist(d) : "", D ? D.lbl : "Gemerkt"].filter(Boolean).join(" · "))+"</small></span></button>";
  });
  if(!list.length) h += "<p class=\"note\">Noch keine anderen Orte in dieser Reise.</p>";
  $("catPop").innerHTML = h+"</div></div>"; $("catPop").hidden = false;
}
function phMoveTo(toPid){
  if(!phMv || !P(toPid)) return;
  var t = T(), ph = phMv.ph, from = phMv.from, fp = P(from), tp = P(toPid);
  undoSnap = snapshot();
  t.photos = t.photos || {};
  t.photos[from] = (t.photos[from]||[]).filter(function(x){ return x!==ph; }); if(!t.photos[from].length) delete t.photos[from];
  t.photos[toPid] = (t.photos[toPid]||[]).concat([ph]);
  // leerer automatischer Fotospot wird aufgeräumt
  var removed = false;
  if(fp && fp.k==="photo" && !(t.photos[from]||[]).length && !noteOf(from) && !(CMTS[from]||[]).length){
    var k0 = dayOf(from); if(k0) t.order[k0] = ord(k0).filter(function(x){ return x!==from; });
    delete t.places[from]; ["done","times","notes","rating"].forEach(function(f2){ if(t[f2]) delete t[f2][from]; }); removed = true;
  }
  save(); closeCatPop(); phMv = null;
  var dk = dayOf(toPid); if(dk) cur = dk;
  var keepL = jp && jp.list ? {list:jp.list, ret:jp.ret} : null;
  renderAll(); select(toPid); openJPop(toPid, dk || "", ph);
  if(keepL && jp){ jp.list = keepL.list; jp.ret = keepL.ret; RC.dirty = true; renderJPop(); }
  toast("Foto zu „"+tp.n+"“ verschoben"+(removed ? ", Fotospot entfernt" : ""), true);
}
function phMetaRefresh(){
  var m = $("pvMeta"); if(!m || !jp || !jp.view) return;
  var tmp = document.createElement("div"); tmp.innerHTML = phMetaHTML(jp.view);
  // Kommentarbereich schon offen und bleibt offen: nur Liste, Gefällt-Zeile und Knöpfe tauschen – Eingabe, Fokus und Scrollstand bleiben
  var op = m.querySelector(".pv-panel"), np = tmp.querySelector(".pv-panel");
  if(op && np){
    var oc = $("pvCm"), nc = np.querySelector("#pvCm"), st = oc ? oc.scrollTop : 0; if(oc && nc){ oc.innerHTML = nc.innerHTML; oc.scrollTop = st; }
    var ow = op.querySelector(".pv-who"), nw = np.querySelector(".pv-who"); if(ow && nw) ow.innerHTML = nw.innerHTML; else if(ow) ow.remove(); else if(nw) op.insertBefore(nw, oc);
    op.classList.toggle("full", np.classList.contains("full"));
    [".pv-side", ".pv-cap"].forEach(function(q){ var o = m.querySelector(":scope > "+q), n = tmp.querySelector(":scope > "+q); if(o && n) o.replaceWith(n); });
    var oav = op.querySelector(".pv-inr > .cmav"), nav = np.querySelector(".pv-inr > .cmav"); if(oav && nav) oav.replaceWith(nav);
    pvReBar(); return; }
  m.innerHTML = ""; while(tmp.firstChild) m.appendChild(tmp.firstChild);
  upPre(m.querySelector(".pv-panel"));   // Kommentare von unten: Feder schon vor dem ersten Bild (BEWEGUNG.md Block 2)
}
/* nur aktuelles Foto ±2 im Speicher halten – bei vielen Fotos (Rückblick) sonst Absturz durch Speichermangel */
function pvWindow(i){
  var tr = $("pvTrack"); if(!tr) return;
  Array.prototype.forEach.call(tr.children, function(sl, j){ var im = sl.querySelector("img"); if(!im) return;
    if(Math.abs(j - i) <= 2){ var lz = im.getAttribute("data-lz"); if(lz){ im.setAttribute("data-ph", lz); im.removeAttribute("data-lz"); } }
    else { var d = im.getAttribute("data-ph"); if(d){ im.setAttribute("data-lz", d); im.removeAttribute("data-ph"); im.removeAttribute("src"); } } });
  fillPhotos(tr);
}
function pvInit(vi){
  var tr = $("pvTrack"); if(!tr) return;
  tr.scrollLeft = vi * tr.clientWidth; requestAnimationFrame(function(){ tr.scrollLeft = vi * tr.clientWidth; });
  var tmr = 0, wi = vi;
  tr.addEventListener("scroll", function(){
    var i0 = Math.round(tr.scrollLeft / Math.max(1, tr.clientWidth)); if(i0!==wi){ wi = i0; pvWindow(i0); }
    clearTimeout(tmr);
    tmr = setTimeout(function(){
      var i = Math.round(tr.scrollLeft / Math.max(1, tr.clientWidth)), sl = tr.children[i]; if(!sl || !jp) return;
      var v = sl.getAttribute("data-v"); if(v===jp.view) return;
      jp.view = v; var n = tr.children.length;
      if(jp.list){ var npid = phPlace(v); if(npid && P(npid)){ jp.pid = npid; var tt = $("pvTtl"); if(tt) tt.textContent = P(npid).n; } }
      pvBarsSet(i, n);
      var d = $("pvDots"); if(d) Array.prototype.forEach.call(d.children, function(x, j){ x.classList.toggle("on", j===i); });
      if(document.activeElement && document.activeElement.id==="phcIn") document.activeElement.blur();
      phMetaRefresh();
    }, 90);
  }, {passive:true});
}
/* Foto-Ansicht: mit zwei Fingern nur das Foto zoomen (nicht die Seite), verschieben, Doppeltippen zum Zoomen/Zurücksetzen */
(function(){
  var Z = null, lastTap = 0;
  // gilt auch für Fotos aus dem Chat (#chPhView, Ferdinand 07.12.2026: dort ließ sich nicht zoomen)
  function slideOf(t){ return t && t.closest ? t.closest(".pv-slide, #chPhView .chpv-sl") : null; }
  // R5-5: an der Grenze gebremst (Gummiband wie die Fotos-App), beim Loslassen weich zurück (Apple-Kurve, kein Nachschwingen)
  function rb(x, d){ return (1 - 1 / (Math.abs(x) * .55 / d + 1)) * d * (x < 0 ? -1 : 1); }
  function soft(z){ var mx = z.w*(Math.max(1, z.s)-1)/2, my = z.h*(Math.max(1, z.s)-1)/2;
    if(z.tx > mx) z.tx = mx + rb(z.tx - mx, z.w); else if(z.tx < -mx) z.tx = -mx + rb(z.tx + mx, z.w);
    if(z.ty > my) z.ty = my + rb(z.ty - my, z.h); else if(z.ty < -my) z.ty = -my + rb(z.ty + my, z.h); }
  function apply(z, anim){ z.img.style.transition = anim ? "transform .42s cubic-bezier(.32,.72,0,1)" : "none"; z.img.style.transform = Math.abs(z.s - 1) > .001 || z.tx || z.ty ? "translate("+z.tx+"px,"+z.ty+"px) scale("+z.s+")" : ""; z.track.classList.toggle("zoomed", z.s > 1.001); }
  function clamp(z){ var mx = z.w*(z.s-1)/2, my = z.h*(z.s-1)/2; z.tx = Math.max(-mx, Math.min(mx, z.tx)); z.ty = Math.max(-my, Math.min(my, z.ty)); }
  function rel(z, x, y){ return [x - (z.r.left + z.w/2), y - (z.r.top + z.h/2)]; }
  function ctx(sl){
    var img = sl.querySelector("img"); if(!img) return null;
    if(Z && Z.img===img) return Z;
    if(Z) reset(false);
    var r = sl.getBoundingClientRect(); return {sl:sl, img:img, track:sl.parentNode, r:r, w:r.width, h:r.height, s:1, tx:0, ty:0};
  }
  function reset(anim){ if(!Z) return; Z.s = 1; Z.tx = 0; Z.ty = 0; apply(Z, anim); Z = null; }
  document.addEventListener("touchstart", function(e){
    var sl = slideOf(e.target); if(!sl) return;
    var z = ctx(sl); if(!z) return; z.r = sl.getBoundingClientRect();
    if(e.touches.length===2){
      e.preventDefault(); Z = z;
      var a = e.touches[0], b = e.touches[1];
      z.p = {d:Math.hypot(a.clientX-b.clientX, a.clientY-b.clientY) || 1, c:rel(z, (a.clientX+b.clientX)/2, (a.clientY+b.clientY)/2), s:z.s, tx:z.tx, ty:z.ty}; z.pan = null;
    } else if(e.touches.length===1){
      var t = e.touches[0], now = Date.now();
      if(now - lastTap < 280){ // Doppeltippen
        e.preventDefault(); lastTap = 0; window.__pvDbl = now;   // Chat-Galerie: Antippen-zum-Schließen abbrechen
        if(z.s > 1.001){ Z = z; reset(true); }
        else { Z = z; var c = rel(z, t.clientX, t.clientY); z.s = 2.5; z.tx = -c[0]*1.5; z.ty = -c[1]*1.5; clamp(z); apply(z, true); }
        return;
      }
      lastTap = now;
      if(z.s > 1.001){ Z = z; z.pan = {x:t.clientX, y:t.clientY, tx:z.tx, ty:z.ty}; z.p = null; }
    }
  }, {passive:false});
  document.addEventListener("touchmove", function(e){
    if(!Z || !slideOf(e.target)) return;
    var z = Z;
    if(z.p && e.touches.length===2){
      e.preventDefault();
      var a = e.touches[0], b = e.touches[1], d = Math.hypot(a.clientX-b.clientX, a.clientY-b.clientY), c = rel(z, (a.clientX+b.clientX)/2, (a.clientY+b.clientY)/2);
      var raw = z.p.s * d / z.p.d, s2 = raw < 1 ? 1 - rb(1 - raw, 1.2) * .5 : raw > 5 ? 5 + rb(raw - 5, 6) * .5 : raw, k = s2 / z.p.s;
      z.s = s2; z.tx = c[0] - (z.p.c[0] - z.p.tx)*k; z.ty = c[1] - (z.p.c[1] - z.p.ty)*k; if(s2 >= 1) soft(z); apply(z, false);
    } else if(z.pan && e.touches.length===1 && z.s > 1.001){
      e.preventDefault();
      var t = e.touches[0]; z.tx = z.pan.tx + t.clientX - z.pan.x; z.ty = z.pan.ty + t.clientY - z.pan.y; soft(z); apply(z, false);
    }
  }, {passive:false});
  function end(e){
    if(!Z) return;
    if(e.touches && e.touches.length===1 && Z.p){ var t = e.touches[0]; Z.p = null; Z.pan = {x:t.clientX, y:t.clientY, tx:Z.tx, ty:Z.ty}; }
    if(!e.touches || !e.touches.length){ Z.p = null; Z.pan = null; if(Z.s < 1.05){ reset(true); return; }
      var s0 = Z.s, x0 = Z.tx, y0 = Z.ty; if(Z.s > 5){ var k5 = 5 / Z.s; Z.s = 5; Z.tx *= k5; Z.ty *= k5; } clamp(Z);
      if(Z.s!==s0 || Z.tx!==x0 || Z.ty!==y0){ if(typeof fxLog==="function") fxLog("zoom-back"); apply(Z, true); } }
  }
  document.addEventListener("touchend", end); document.addEventListener("touchcancel", end);
  // Safari: Seitenzoom per Geste über dem Foto unterbinden
  ["gesturestart","gesturechange"].forEach(function(n){ document.addEventListener(n, function(e){ if(slideOf(e.target)) e.preventDefault(); }, {passive:false}); });
  // beim Wechsel des Fotos oder Schließen den Zoom zurücksetzen
  document.addEventListener("scroll", function(e){ if(Z && e.target===Z.track && Z.s <= 1.001) Z = null; }, true);
  window.pvZoomReset = function(){ reset(false); };
})();
/* Foto-Ansicht immer im Vollbild: eigene Ebene über allem; ✕ oder Escape führt zurück */
var pvCm = false;
var PVX = ic("close");
function pvLayer(){ var L = $("pvLayer"); if(!L){ L = document.createElement("div"); L.id = "pvLayer"; L.hidden = true; document.body.appendChild(L); } return L; }
function pvHide(){ var L = $("pvLayer"); if(window.pvZoomReset) window.pvZoomReset(); document.body.classList.remove("pvfull"); pvCm = false; if(L && !L.hidden){ L.hidden = true; L.innerHTML = ""; } }
/* Vollbild: nach unten ziehen schließt das Foto (nicht im Zoom, nicht im Kommentarfeld) – Foto folgt dem Finger (phPull),
   beim Schließen fliegt es von dort zurück an sein Vorschaubild (FX) */
(function(){
  var sw = null, pull = phPull({el:function(){ return $("pvTrack"); }, bg:pvLayer, a:1,
    fade:function(){ var L = $("pvLayer"); return L ? [].slice.call(L.querySelectorAll(".pv-wrap > :not(.pv-track), .pv-amb")) : []; },
    close:function(){ if(FX.off()) return false; closeView(); return true; }, done:function(){ closeView(); }});
  function closeView(){ if(DCV){ dcvClose(); return; } if(!jp) return; if(!!jp.ret){ closeJPop(); return; } jp.view = null; renderJPop(); if($("jPop").hidden || !$("jPop").innerHTML) closeJPop(); }
  document.addEventListener("touchstart", function(e){
    var L = $("pvLayer"); sw = null;
    if(!L || L.hidden || e.touches.length!==1 || !L.contains(e.target)) return;
    if(e.target.closest(".pv-panel,.pv-side,.pv-head,.pv-cap,button,a,input,textarea")) return;
    var tr = $("pvTrack"); if(tr && tr.classList.contains("zoomed")) return;
    var t = e.touches[0]; sw = {x:t.clientX, y:t.clientY, mode:null};
  }, {passive:true});
  document.addEventListener("touchmove", function(e){
    if(!sw) return;
    if(e.touches.length!==1){ pull.cancel(); sw = null; return; }
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(dy > 0 && dy >= Math.abs(dx)) e.preventDefault(); if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = phPullMode(dx, dy); if(sw.mode==="v" && !pull.begin(sw.x, sw.y)) sw.mode = "x"; }
    if(sw.mode!=="v") return;
    e.preventDefault(); pull.move(t.clientX, t.clientY);
  }, {passive:false});
  function end(){ if(!sw) return; var s0 = sw; sw = null; if(s0.mode==="v") pull.end(); }
  document.addEventListener("touchend", end); document.addEventListener("touchcancel", end);
})();
function pvOpen(){ var L = $("pvLayer"); return !!(L && !L.hidden); }
// Tipp aufs Foto außerhalb des Kommentar-Bereichs schließt die Kommentare (Ferdinand 07.12.2026, wie Instagram). Knöpfe behalten ihre Wirkung.
document.addEventListener("click", function(e){
  if(!pvOpen()) return; var t = e.target, L = $("pvLayer");
  if(!t || !t.closest || !L.contains(t) || t.closest(".pv-panel, button, a, input, textarea, [data-act]")) return;
  if(DCV && DCV.cm){ DCV.cm = false; dcvRefresh(); }
  else if(jp && pvCm){ pvCm = false; PVFULL = false; REPLY = null; var ae = document.activeElement; if(ae && ae.blur && L.contains(ae)) ae.blur(); phMetaRefresh(); }
  else return;
  e.stopPropagation(); e.preventDefault();
}, true);
document.addEventListener("keydown", function(e){ if(e.key==="Escape" && pvOpen() && DCV){ e.stopPropagation(); e.preventDefault(); if(DCV.cm){ DCV.cm = false; dcvRefresh(); return; } dcvClose(); return; } if(e.key==="Escape" && pvOpen() && jp){ e.stopPropagation(); e.preventDefault(); if(pvCm){ pvCm = false; phMetaRefresh(); return; } if(!!jp.ret){ closeJPop(); return; } jp.view = null; renderJPop(); } }, true);
function phStep(dir){ var tr = $("pvTrack"); if(!tr) return; var i = Math.round(tr.scrollLeft / Math.max(1, tr.clientWidth)) + dir; if(i < 0 || i >= tr.children.length) return; tr.scrollTo({left:i*tr.clientWidth, behavior:"smooth"}); }
function phLike(ph){
  if(!phSocial()) return;
  var me = acct.user.uid, ref = cmRef("lk:"+ph).doc("lk_"+ph+"_"+me), mine = phLikes(ph).some(function(c){ return c.by===me; });
  var L = CMTS["lk:"+ph] = (CMTS["lk:"+ph] || []).filter(function(c){ return c.by!==me; });
  if(!mine) L.push({id:"lk_"+ph+"_"+me, by:me, email:myMail(), at:Date.now(), text:"❤"});
  phMetaRefresh();
  (mine ? ref.delete() : ref.set({pid:"lk:"+ph, text:"❤", by:me, email:myMail(), at:Date.now()})).catch(function(e){ toast("Gefällt mir nicht gespeichert: "+(e && e.message), false); });
}
function closeJPop(){ if(OG) ogClean(); ogUnhide(); var rcph = jp && jp.ret==="recap" ? jp.view : null; closeJpMore(); pvHide(); jp = null; $("jPop").hidden = true; if(nbOn()) placeFloating(); document.body.classList.remove("glass"); renderSheet();
  // Fenster zu: Punkt neu prüfen, damit die Karte des Ortes ihn nicht verdeckt
  if(sel && sel!=="poi" && P(sel) && hasLoc(P(sel)) && map) revealPoint(P(sel), 0, false);
  if(rcph && $("rc") && !$("rc").hidden){ if(RC.dirty){ RC.dirty = false; var rlf = RC.lbFrom; renderRecap(RC.key); RC.lbFrom = rlf; } rcGoToPh(rcph); } }

/* ---------- Fotos: verkleinert, lokal in IndexedDB, mit Konto in Firestore ---------- */
var PHC = {}, phDB = null;
// Fotospeicher auf dem Gerät. iOS verliert die Verbindung gelegentlich (App-Wechsel) oder öffnet sie gar nicht:
// dann neu verbinden, mit Zeitlimit, und notfalls ohne Gerätespeicher weiterarbeiten
var idbDown = 0;
function idb(){
  if(phDB) return phDB;
  if(Date.now() < idbDown) return Promise.reject(new Error("Gerätespeicher gerade nicht verfügbar"));
  phDB = new Promise(function(res, rej){
    var done = false, to = setTimeout(function(){ if(!done){ done = true; idbDown = Date.now() + 60000; rej(new Error("Gerätespeicher antwortet nicht")); } }, 2500);
    try {
      var r = indexedDB.open("reiseplan", 1);
      r.onupgradeneeded = function(){ r.result.createObjectStore("photos", {keyPath:"id"}); };
      r.onsuccess = function(){ var db = r.result; db.onclose = function(){ phDB = null; }; db.onversionchange = function(){ try { db.close(); } catch(e){} phDB = null; };
        if(done){ try { db.close(); } catch(e){} return; } done = true; clearTimeout(to); res(db); };
      r.onerror = function(){ if(done) return; done = true; clearTimeout(to); rej(r.error); };
      r.onblocked = function(){ if(done) return; done = true; clearTimeout(to); rej(new Error("Gerätespeicher blockiert")); };
    } catch(e){ done = true; clearTimeout(to); rej(e); }
  });
  phDB.catch(function(){ phDB = null; });
  return phDB;
}
function idbDo1(mode, fn){ return idb().then(function(db){ return new Promise(function(res, rej){ var tx; try { tx = db.transaction("photos", mode); } catch(e){ phDB = null; rej(e); return; } var st = tx.objectStore("photos"), out = fn(st); tx.oncomplete = function(){ res(out && out.result); }; tx.onerror = function(){ rej(tx.error); }; tx.onabort = function(){ rej(tx.error || new Error("abgebrochen")); }; }); }); }
function idbDo(mode, fn){ return idbDo1(mode, fn).catch(function(e){ phDB = null; if(Date.now() < idbDown) throw e; return idbDo1(mode, fn); }); }
function phQueue(){ try { return JSON.parse(lsGet("rp-ph-q")||'{"up":[],"del":[]}'); } catch(e){ return {up:[], del:[]}; } }
function phSaveQ(q){ lsSet("rp-ph-q", JSON.stringify(q)); netUi(); }
function phCol(tid){ return tripRef(tid || S.cur).collection("photos"); }
/* ---------- Fotos in Firebase Storage (09.12.2026, docs Plan „Fotos nach Storage“) ----------
   Datei: trips/{reise}/fotos/{fotoId} (JPEG). Foto-Dokument trägt dann st:1 statt data.
   Laden NUR über getBlob (Storage-Regeln prüfen Rolle in der Reise und privat/shareTo),
   NIE Download-Links (getDownload…URL): solche Links sind öffentlich und gelten dauerhaft.
   ST_ON schaltet das Hochladen neuer Fotos nach Storage ein; Lesen von st-Fotos geht immer. */
var ST_ON = true, fstInst = null; // an seit 09.12.2026 (Storage us-central1, Regeln (1), CORS eingerichtet)
function fstGet(){
  if(fstInst) return fstInst;
  if(!fb || !window.rpStorage) return null;
  try { fstInst = window.rpStorage.getStorage(fb._delegate || fb); } catch(e){ fstInst = null; }
  return fstInst;
}
function fstRef(tid, id){ var s = fstGet(); return s && tid && id ? window.rpStorage.ref(s, "trips/"+tid+"/fotos/"+id) : null; }
function d2blob(d){ var i = d.indexOf(","), b = atob(d.slice(i+1)), u = new Uint8Array(b.length); for(var k = 0; k < b.length; k++) u[k] = b.charCodeAt(k); return new Blob([u], {type:"image/jpeg"}); }
function blob2d(b){ return new Promise(function(res, rej){ var r = new FileReader(); r.onload = function(){ res(String(r.result).replace(/^data:[^;,]*/, "data:image/jpeg")); }; r.onerror = function(){ rej(r.error); }; r.readAsDataURL(b); }); }
function fstUp(tid, id, d){ var r = fstRef(tid, id); if(!r) return Promise.reject(new Error("Storage nicht verfügbar")); return window.rpStorage.uploadBytes(r, d2blob(d), {contentType:"image/jpeg"}); }
function fstLoad(tid, id){ var r = fstRef(tid, id); if(!r) return Promise.reject(new Error("Storage nicht verfügbar")); return window.rpStorage.getBlob(r, 4*1024*1024).then(blob2d); }
function fstDel(tid, id){ var r = fstRef(tid, id); if(!r) return Promise.resolve(); return window.rpStorage.deleteObject(r).catch(function(e){ if(e && e.code==="storage/object-not-found") return; throw e; }); }
var PHERR = {}, PHMEM = {};
/* Arbeitsspeicher für Fotos begrenzen (31.12.2026): PHC hielt jedes je gezeigte Foto bis zum Neuladen (rund 0,3 MB je Foto) – iOS beendet die Seite
   bei zu viel Speicher. Über ~48 MB weicht das am längsten nicht gebrauchte; es liegt weiter im Gerätespeicher (IndexedDB). Nur dort gesicherte
   Fotos werden gezählt – frisch aufgenommene (PHMEM) und solche ohne Gerätespeicher bleiben. */
var PHLRU = {l:[], n:0, max:48e6}, PHBUSY = {};
function phMerk(id){
  var d = PHC[id], i = PHLRU.l.indexOf(id); if(!d || PHMEM[id]) return;
  if(i > -1) PHLRU.l.splice(i, 1); else PHLRU.n += d.length;
  PHLRU.l.push(id);
  while(PHLRU.n > PHLRU.max && PHLRU.l.length > 1){ var x = PHLRU.l.shift(); PHLRU.n -= (PHC[x] || "").length; delete PHC[x]; }
}
function phWeg(id){ var i = PHLRU.l.indexOf(id); if(i > -1){ PHLRU.l.splice(i, 1); PHLRU.n -= (PHC[id] || "").length; } delete PHC[id]; }
// Reisen, in denen das Foto liegen kann: zuerst die, die es nennen – jede vergebliche Suche kostet einen Datenbankzugriff
function phReisen(id){
  var hat = function(k){ var t = S.trips[k]; return !!t && Object.keys(t.photos||{}).some(function(p){ return (t.photos[p]||[]).indexOf(id) > -1; }); };
  var l = [S.cur].concat(Object.keys(S.trips).filter(function(k){ return k!==S.cur && KNOWN[k]; }));
  return l.filter(hat).concat(l.filter(function(k){ return !hat(k); }));
}
function phGet(id){
  if(PHC[id]){ if(PHLRU.l.indexOf(id) > -1) phMerk(id); return Promise.resolve(PHC[id]); }
  if(PHBUSY[id]) return PHBUSY[id];   // dasselbe Foto lädt schon (mehrere Bilder auf der Seite)
  var p = PHBUSY[id] = phGet0(id); p.then(function(){ delete PHBUSY[id]; }, function(){ delete PHBUSY[id]; }); return p;
}
function phGet0(id){
  // Titelbilder (20.12.2026): gezeichnetes Motiv, Mediathek-Foto in Storage oder nur auf dem Gerät (Beobachter) – keine Fotos der Reise
  if(typeof id==="string" && id.slice(0, 3)==="mo:") return Promise.resolve(PHC[id] = "bilder/titel/"+id.slice(3).replace(/[^a-z]/g, "")+".svg");
  if(typeof id==="string" && id.slice(0, 5)==="data:") return Promise.resolve(id);
  if(typeof id==="string" && id.slice(0, 3)==="st:") return spData(id).then(function(d){ if(d) PHC[id] = d; else PHERR[id] = "Titelbild konnte nicht geladen werden."; return d; });
  return idbDo("readonly", function(st){ return st.get(id); }).catch(function(){ return null; }).then(function(r){
    if(r && r.data){ PHC[id] = r.data; phMerk(id); delete PHERR[id]; return r.data; }
    if(!fbDb || !acct.user){ PHERR[id] = "Nicht angemeldet."; return null; }
    if(!navigator.onLine){ PHERR[id] = "Offline – das Foto wird geladen, sobald du wieder Internet hast."; return null; }
    // in der aktuellen Reise suchen, sonst in den anderen Reisen des Kontos
    var tids = phReisen(id);
    var denied = false;
    var tryAt = function(i){
      if(i >= tids.length){ if(phSpaeter(id)){ PHERR[id] = "Das Foto wird gerade hochgeladen."; return null; } PHERR[id] = denied ? "Kein Zugriff auf das Foto (Anmeldung/Regeln prüfen)." : "Das Foto ist nicht im Konto – es liegt nur auf dem Gerät, auf dem es aufgenommen wurde, und wurde noch nicht hochgeladen."; return null; }
      var miss = function(e){ if(/permission|unauthorized/i.test((e && (e.code||e.message))||"")) denied = true; return tryAt(i+1); };
      return phCol(tids[i]).doc(id).get().then(function(d){ var v = d.exists && d.data(); if(!v || (!v.data && !v.st)) return tryAt(i+1);
        // st = Datei liegt in Storage (Laden über die Regeln, kein öffentlicher Link)
        return (v.data ? Promise.resolve(v.data) : fstLoad(d.ref.parent.parent.id, id)).then(function(data){
          PHC[id] = data; if(v.by) PHBY[id] = v.by; delete PHERR[id]; idbDo("readwrite", function(st){ st.put({id:id, data:data, place:v.place, trip:v.trip}); }).then(function(){ phMerk(id); }, function(){}); return data; }, miss); },
        miss);
    };
    return tryAt(0);
  }).catch(function(e){ PHERR[id] = "Fehler: "+(e && e.message || e); return null; });
}
function fillPhotos(root){ (root||document).querySelectorAll("img[data-ph]").forEach(function(im){ if(im.getAttribute("src")) return; var id = im.getAttribute("data-ph"); im.classList.add("loading"); phGet(id).then(function(d){ im.classList.remove("loading"); if(d){ im.src = d; im.classList.remove("missing"); } else { im.classList.add("missing"); im.title = PHERR[id] || ""; var jn = $("jpPhErr"); if(jn && root && root.id==="jPop"){ jn.hidden = false; jn.querySelector("span").textContent = PHERR[id] || "Foto konnte nicht geladen werden."; } }
    var jb = $("jpPhErr"); if(d && jb && !jb.hidden && !document.querySelector("#jPop img.missing[data-ph]")) jb.hidden = true; }); }); }
/* Fotos anderer (31.12.2026): Die Reise nennt ein neues Foto schon, während es noch hochlädt oder beim anderen der Bereich „Text zu den Fotos“ offen ist.
   Dann einige Male selbst nachsehen (5 s bis 1 min Abstand, rund 5 min lang) statt ein kaputtes Bild stehen zu lassen. */
var PHSP = {}, phSpT = null, phSpR = 0, PHSPW = [5, 10, 20, 40, 60, 60, 60, 60];
function phSpaeter(id){
  var at = akIdAt(id, "ph"); if(!at || Date.now() - at > 864e5) return false;   // ältere fehlende Fotos nicht ständig neu anfragen; „Kein Zugriff“ meldet der Server Beobachtern auch, solange das Foto noch fehlt
  var q = PHSP[id] = PHSP[id] || {n:0, r:-1}; if(q.r!==phSpR){ q.n++; q.r = phSpR; }   // dasselbe Foto steht oft mehrfach auf der Seite: je Runde einmal zählen
  if(q.n > PHSPW.length) return false;
  var lauf = function(){ if(document.hidden){ phSpT = setTimeout(lauf, 15000); return; } phSpT = null; phSpR++; phRetry(); };
  if(!phSpT) phSpT = setTimeout(lauf, PHSPW[q.n-1]*1000);
  return true;
}
/* Änderungen anderer im offenen Bereich eines Orts zeigen (Fotos, erledigt, Notiz, Uhrzeit), nicht mitten in eine Eingabe oder ein offenes Menü hinein */
var jpFrT = null;
function jpFremd(){
  clearTimeout(jpFrT); jpFrT = null;
  if(!jp || $("jPop").hidden || jp.view) return;
  var a = document.activeElement, ci = $("cmIn");
  if((a && $("jPop").contains(a) && /^(INPUT|TEXTAREA)$/.test(a.tagName)) || $("jpMenu") || !$("catPop").hidden || ($("capPop") && !$("capPop").hidden) || OG || REPLY){ jpFrT = setTimeout(jpFremd, 1500); return; }
  var tx = ci && ci.value; renderJPop(); if(tx && $("cmIn")) $("cmIn").value = tx;
}
function phRetry(){ Object.keys(PHERR).forEach(function(k){ delete PHERR[k]; }); document.querySelectorAll("img.missing[data-ph]").forEach(function(im){ im.classList.remove("missing"); im.removeAttribute("src"); }); fillPhotos(document); }
function shrink(file){
  return new Promise(function(res, rej){
    var url = URL.createObjectURL(file), im = new Image();
    im.onload = function(){ var m = 1280, w = im.naturalWidth, h = im.naturalHeight, k = Math.min(1, m/Math.max(w, h)), c = document.createElement("canvas");
      c.width = Math.round(w*k); c.height = Math.round(h*k); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); URL.revokeObjectURL(url);
      var d = c.toDataURL("image/jpeg", 0.8); if(d.length > 900000) d = c.toDataURL("image/jpeg", 0.6); res(d); };
    im.onerror = function(){ URL.revokeObjectURL(url); rej(new Error("Bild konnte nicht gelesen werden")); };
    im.src = url;
  });
}
function addPhotos(pid, files){
  if(isViewerOf(S.cur)){ toast("Als Beobachter kannst du keine Fotos hinzufügen.", false); return; }
  var list = Array.prototype.slice.call(files||[]); if(!list.length) return;
  toast(list.length===1 ? "Foto wird hinzugefügt …" : list.length+" Fotos werden hinzugefügt …", false);
  var tid = S.cur, ok = 0, bad = 0, noDev = 0, ids = [];
  return list.reduce(function(pr, f){ return pr.then(function(){ return shrink(f).then(function(d){
    var id = uid("ph"); PHC[id] = d; PHMEM[id] = {id:id, data:d, place:pid, trip:tid};
    var add = function(){ var t = S.trips[tid]; if(!t) return; /* Reise inzwischen gewechselt: Foto bleibt in seiner Reise */ t.photos = t.photos || {}; t.photos[pid] = (t.photos[pid]||[]).concat([id]); if(defVisPriv()){ t.privPh = t.privPh || {}; t.privPh[id] = 1; } var q = phQueue(); q.up.push(id); phSaveQ(q); ok++; ids.push(id); if(list.length===1 && CAMF.pending===f){ CAMF[id] = f; CAMF.pending = null; } };
    return idbDo("readwrite", function(st){ st.put({id:id, data:d, place:pid, trip:tid}); }).then(add, function(){ noDev++; add(); });
  }, function(){ bad++; }); }); }, Promise.resolve()).then(function(){
    save(); if(jp && !$("jPop").hidden) renderJPop(); renderSheet();
    if(bad && !ok) toast("Foto konnte nicht gelesen werden. Bitte ein anderes Foto wählen.", false);
    else if(noDev) toast((ok===1?"Foto":"Fotos")+" hinzugefügt – wird ins Konto hochgeladen (Gerätespeicher gerade nicht verfügbar).", false);
    else toast(ok===1 ? "Foto hinzugefügt" : ok+" Fotos hinzugefügt"+(bad ? ", "+bad+" nicht lesbar" : ""), false);
    if(ids.length) captPrompt(ids, false, phFlush); else phFlush();
    return ids;
  }).finally(function(){ var inp = $("phIn"); if(inp) try { inp.value = ""; } catch(e){} });
}
/* ---------- Kamera: Foto aufnehmen, dem Ort zuordnen, an dem man gerade ist ---------- */
var CAMF = {pending:null}, camLoc = null, camWait = [];
function camLocate(){
  camLoc = me && me.acc < 100 ? {la:me.la, lo:me.lo, acc:me.acc} : null; camWait = [];
  if(!("geolocation" in navigator)) return;
  navigator.geolocation.getCurrentPosition(function(pos){ camLoc = {la:pos.coords.latitude, lo:pos.coords.longitude, acc:pos.coords.accuracy}; camWait.splice(0).forEach(function(f){ f(); }); },
    function(){ camLoc = camLoc || (me ? {la:me.la, lo:me.lo, acc:me.acc} : false); camWait.splice(0).forEach(function(f){ f(); }); },
    {enableHighAccuracy:true, timeout:15000, maximumAge:3000});
}
function camWhere(){ return new Promise(function(res){ if(camLoc!==null) return res(camLoc); var done = false, fin = function(){ if(!done){ done = true; res(camLoc || (me ? {la:me.la, lo:me.lo, acc:me.acc} : null)); } }; camWait.push(fin); setTimeout(fin, 10000); }); }
function camShot(){
  if(isViewerOf(S.cur)){ toast("Als Beobachter kannst du keine Fotos hinzufügen.", false); return; }
  camLocate();
  var inp = $("camIn"); try { inp.value = ""; } catch(e){}
  inp.click();
}
/* Foto(s) aus der Fotomediathek: ebenfalls als Fotospot am aktuellen Standort */
function libPick(){
  if(isViewerOf(S.cur)){ toast("Als Beobachter kannst du keine Fotos hinzufügen.", false); return; }
  camLocate();
  var inp = $("libIn"); try { inp.value = ""; } catch(e){}
  inp.click();
}
function dKey(d){ return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0"); }
/* EXIF lesen: Aufnahmeort (GPS) und Aufnahmezeit. Funktioniert für JPEG und HEIC (sucht den Exif-Block im Dateianfang). */
function exifFromBuf(buf){
    var u = new Uint8Array(buf), dv = new DataView(buf), T0 = -1;
    for(var i = 0; i < u.length - 10; i++){
      if(u[i]===0x45 && u[i+1]===0x78 && u[i+2]===0x69 && u[i+3]===0x66 && u[i+4]===0 && u[i+5]===0 &&
         ((u[i+6]===0x49 && u[i+7]===0x49 && u[i+8]===0x2A) || (u[i+6]===0x4D && u[i+7]===0x4D && u[i+9]===0x2A))){ T0 = i+6; break; }
    }
    if(T0 < 0) return null;
    var le = u[T0]===0x49, g16 = function(o){ return dv.getUint16(T0+o, le); }, g32 = function(o){ return dv.getUint32(T0+o, le); };
    var ifd = function(off){ var r = {}, n = g16(off); for(var k = 0; k < n; k++){ var e = off+2+k*12; r[g16(e)] = {t:g16(e+2), c:g32(e+4), v:e+8}; } return r; };
    var str = function(en){ var o = en.c > 4 ? g32(en.v) : en.v, s = ""; for(var k = 0; k < en.c; k++){ var ch = u[T0+o+k]; if(!ch) break; s += String.fromCharCode(ch); } return s; };
    var rat = function(en, k){ var o = g32(en.v) + k*8, d = g32(o+4); return d ? g32(o)/d : 0; };
    var out = {}, I0 = ifd(g32(4));
    try { out.dbg = {n0:Object.keys(I0).length, gp:!!I0[0x8825], sw:I0[0x0131] ? str(I0[0x0131]).slice(0, 24) : "", mk:I0[0x010F] ? str(I0[0x010F]).slice(0, 12) : ""}; if(I0[0x8825]){ var Gd = ifd(g32(I0[0x8825].v)); out.dbg.g = Object.keys(Gd).join("/"); } } catch(e){ out.dbg = {err:String(e && e.message || e)}; }
    try {
      if(I0[0x8825]){ var G = ifd(g32(I0[0x8825].v)), la, lo;
        if(G[2] && G[4]){
          la = rat(G[2],0) + rat(G[2],1)/60 + rat(G[2],2)/3600; lo = rat(G[4],0) + rat(G[4],1)/60 + rat(G[4],2)/3600;
          if(G[1] && /S/i.test(str(G[1]))) la = -la; if(G[3] && /W/i.test(str(G[3]))) lo = -lo;
          if(Math.abs(la) <= 90 && Math.abs(lo) <= 180 && (la || lo)) out.gps = {la:la, lo:lo};
        }
      }
    } catch(e){}
    try {
      var X = I0[0x8769] ? ifd(g32(I0[0x8769].v)) : {}, dt = X[0x9003] || X[0x9004] || I0[0x0132];
      var m = dt && /^(\d{4}):(\d\d):(\d\d) (\d\d):(\d\d)/.exec(str(dt));
      if(m){ var d = new Date(+m[1], +m[2]-1, +m[3], +m[4], +m[5]); if(!isNaN(d)) out.when = d; }
    } catch(e){}
    return out;
}
/* HEIC/HEIF: Exif-Block über die Item-Tabelle (iinf/iloc) finden – er liegt oft am Dateiende */
function heifExifRange(buf){
  var dv = new DataView(buf), n = buf.byteLength, u8 = new Uint8Array(buf);
  var t4 = function(o){ return String.fromCharCode(u8[o], u8[o+1], u8[o+2], u8[o+3]); };
  var rd = function(o, sz){ return sz===0 ? 0 : sz===2 ? dv.getUint16(o) : sz===4 ? dv.getUint32(o) : sz===8 ? dv.getUint32(o)*4294967296 + dv.getUint32(o+4) : 0; };
  var boxes = function(o, e, fn){ while(o + 8 <= e){ var sz = dv.getUint32(o), ty = t4(o+4), h = 8; if(sz===1){ sz = rd(o+8, 8); h = 16; } else if(sz===0) sz = e - o; if(sz < h) break; fn(ty, o+h, o+sz); o += sz; } };
  var meta = null; boxes(0, n, function(ty, b, e){ if(ty==="meta" && !meta) meta = [b+4, e]; });
  if(!meta) return null;
  var exifId = -1, loc = {};
  boxes(meta[0], Math.min(meta[1], n), function(ty, b, e){
    if(ty==="iinf"){ var v = u8[b], c = v===0 ? 6 : 8; boxes(b+c, e, function(t2, b2){ if(t2!=="infe") return; var v2 = u8[b2], id, typ; if(v2 < 2) return; if(v2===2){ id = dv.getUint16(b2+4); typ = t4(b2+8); } else { id = dv.getUint32(b2+4); typ = t4(b2+10); } if(typ==="Exif") exifId = id; }); }
    if(ty==="iloc"){ var v = u8[b], o = b+4, a = u8[o], c2 = u8[o+1], offS = a>>4, lenS = a&15, baseS = c2>>4, idxS = (v===1||v===2) ? c2&15 : 0; o += 2;
      var cnt = v < 2 ? dv.getUint16(o) : dv.getUint32(o); o += v < 2 ? 2 : 4;
      for(var i = 0; i < cnt && o < e; i++){ var id = v < 2 ? dv.getUint16(o) : dv.getUint32(o); o += v < 2 ? 2 : 4; if(v===1||v===2) o += 2; o += 2; var base = rd(o, baseS); o += baseS; var ec = dv.getUint16(o); o += 2;
        for(var j = 0; j < ec; j++){ o += idxS; var eo = rd(o, offS); o += offS; var el = rd(o, lenS); o += lenS; if(j===0) loc[id] = [base + eo, el]; } } }
  });
  return exifId > -1 && loc[exifId] ? loc[exifId] : null;
}
/* alle Exif-Blöcke im Puffer prüfen (manche Dateien haben mehrere) */
function exifAll(buf){ var u = new Uint8Array(buf), best = null;
  for(var i = 0; i < u.length - 10; i++){
    if(u[i]===0x45 && u[i+1]===0x78 && u[i+2]===0x69 && u[i+3]===0x66 && u[i+4]===0 && u[i+5]===0){
      var r = null; try { r = exifFromBuf(buf.slice(i)); } catch(e){}
      if(r){ if(r.gps) return r; if(!best) best = r; } } }
  return best; }
/* XMP (Text) als Rückfall: exif:GPSLatitude="40,43.34N" */
function xmpGps(buf){ var u = new Uint8Array(buf), s = "", CH = 65536;
  for(var i = 0; i < u.length; i += CH) s += String.fromCharCode.apply(null, u.subarray(i, Math.min(u.length, i+CH)));
  var a = /GPSLatitude[="'>\s]+([\d.]+),([\d.]+)([NS])/.exec(s), b = /GPSLongitude[="'>\s]+([\d.]+),([\d.]+)([EW])/.exec(s);
  if(!a || !b) return null; var la = +a[1] + a[2]/60, lo = +b[1] + b[2]/60; if(a[3]==="S") la = -la; if(b[3]==="W") lo = -lo;
  return isFinite(la) && isFinite(lo) ? {la:la, lo:lo} : null; }
function photoMeta(file){
  var head = Math.min(file.size, 1024*1024), diag = {type:file.type || "?", size:file.size, exif:false, gps:false, heif:false};
  var fin = function(r){ r = r || {}; diag.exif = diag.exif || !!r.when || !!r.gps || !!r.dbg; diag.gps = !!r.gps; if(r.dbg) diag.dbg = r.dbg; r.diag = diag; return r; };
  return file.slice(0, head).arrayBuffer().then(function(buf){
    var r = exifFromBuf(buf); if(r){ diag.exif = true; if(r.gps) return fin(r); }
    var rg = null; try { rg = heifExifRange(buf); } catch(e){} diag.heif = !!rg;
    var pr = rg && rg[1] > 0 && rg[0] < file.size ? file.slice(rg[0], rg[0] + Math.min(rg[1], 512*1024)).arrayBuffer().then(exifFromBuf) : Promise.resolve(null);
    return pr.then(function(r2){ if(r2){ diag.exif = true; if(r2.gps) return fin(r2); }
      // ganze Datei durchsuchen (bis 40 MB): alle Exif-Blöcke und XMP
      if(file.size > 40*1024*1024) return fin(r2 || r);
      return file.arrayBuffer().then(function(all){ var r3 = exifAll(all); if(r3){ diag.exif = true; if(r3.gps) return fin(r3); }
        var x = xmpGps(all), base = r3 || r2 || r || {}; if(x){ base.gps = x; diag.xmp = true; } return fin(base); });
    });
  }).catch(function(e){ diag.err = String(e && e.message || e); return fin({}); });
}
try { localStorage.removeItem("rp-loclog"); } catch(e){}
/* Fotos aus der Mediathek: nach der Auswahl fragen – aktueller Standort oder Aufnahmeort aus den Metadaten */
var LIBP = null;
function libImport(fs){
  Promise.all(fs.map(function(f){ return photoMeta(f).then(function(m){ m.f = f; return m; }); })).then(function(ms){
    LIBP = ms; var n = ms.length, g = ms.filter(function(m){ return m.gps; }).length;
    // Bereich von unten (#catPop mit .pop-head) statt altem Pop-up am + (Ferdinand 08.12. 23:10)
    closeAddMenu(); closeMenus();
    $("catPop").innerHTML = "<div class=\"pop-card lib-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Fotos einordnen\"><div class=\"pop-head\"><h4>"+(n===1 ? "Foto einordnen" : n+" Fotos einordnen")+"</h4><button type=\"button\" class=\"x\" data-act=\"libcancel\" aria-label=\"Abbrechen\">×</button></div><div class=\"pop-list glist gt-list\">"+
      "<button type=\"button\" data-act=\"libcur\"><span class=\"cic\">"+IPIN+"</span><span class=\"gt-t\"><span>Aktueller Standort</span><small>"+(n===1 ? "Fotospot" : "Ein Fotospot")+" hier, im Plan von heute</small></span></button>"+
      "<button type=\"button\" data-act=\"libexif\""+(g ? "" : " disabled")+"><span class=\"cic\">"+ILIB+"</span><span class=\"gt-t\"><span>Aufnahmeort aus Metadaten</span><small>"+
        (g ? (n===1 ? "Ort und Zeit aus dem Foto" : g+" von "+n+" mit Ortsdaten"+(g<n ? ", Rest an deinen Standort" : "")) : "Keine Ortsdaten im Foto – Safari gibt sie derzeit nicht an Web-Apps weiter")+"</small></span></button></div></div>";
    $("catPop").hidden = false;
  });
}
function libApply(useExif){
  var ms = LIBP; LIBP = null; closeAddMenu(); closeCatPop(); if(!ms || !ms.length) return;
  toast((ms.length > 1 ? "Fotos werden" : "Foto wird")+" eingeordnet …", false);
  var groups = [], noGps = [];
  ms.forEach(function(m){
    if(!useExif || !m.gps){ noGps.push(m); return; }
    var dk = m.when ? dKey(m.when) : "", g = groups.filter(function(x){ return x.dk===dk && dist(x.gps, m.gps) < 75; })[0];
    if(g) g.items.push(m); else groups.push({gps:m.gps, dk:dk, items:[m]});
  });
  var withLoc = groups.length;
  var go = noGps.length ? camWhere().then(function(loc){ groups.push({gps:loc || null, cur:true, items:noGps}); }) : Promise.resolve();
  go.then(function(){
    var first = null;
    return groups.reduce(function(pr, g){ return pr.then(function(){
      var w = g.cur ? null : g.items.map(function(m){ return m.when; }).filter(Boolean).sort(function(a, b){ return a - b; })[0];
      var tg = camTarget(g.gps, true, w);
      return addPhotos(tg.pid, g.items.map(function(m){ return m.f; })).then(function(ids){ if(!first && ids && ids.length) first = {tg:tg, ph:ids[0]}; });
    }); }, Promise.resolve()).then(function(){
      if(!first) return;
      var p = P(first.tg.pid), dk = dayOf(first.tg.pid); if(dk) cur = dk;
      tab = dk ? "day" : "wish"; renderAll(); select(first.tg.pid); if(hasLoc(p)) revealPoint(p, 16, true);
      openJPop(first.tg.pid, dk, first.ph);
      var msg;
      if(!useExif) msg = "Neuer Fotospot"+(dk ? " im Plan von heute" : " gemerkt");
      else {
        msg = withLoc ? (withLoc===1 ? "Fotospot am Aufnahmeort angelegt" : withLoc+" Fotospots an den Aufnahmeorten angelegt") : "";
        if(noGps.length) msg += (msg ? " · " : "")+(noGps.length===1 ? "1 Foto" : noGps.length+" Fotos")+" ohne Ortsdaten am aktuellen Standort";
      }
      toast(msg, false);
    });
  });
}
/* eigener Fotospot am aktuellen Standort (heute im Plan als besucht) */
function camTarget(loc, lib, when){
  var t = T(); // Foto über das Plus: immer ein eigener Fotopunkt, nie an einen bestehenden Ort gehängt
  var w = when || new Date(), tk = dKey(w), D = dayByKey(tk), pid = uid("w"), tm = w.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"});
  var p = {id:pid, k:"photo", n:"Fotospot", c:"sight", list:(t.lists && t.lists[0] || {}).id || null,
           note: when ? "Foto vom "+w.toLocaleDateString("de-DE", {day:"numeric", month:"numeric"})+", "+tm+" Uhr" : (lib ? "Foto hinzugefügt um " : "Foto aufgenommen um ")+tm, addr:""};
  if(loc){ p.la = +loc.la.toFixed(6); p.lo = +loc.lo.toFixed(6); var nb = nbOf(p); if(nb) p.n = "Fotospot "+nb; }
  t.places[pid] = p;
  if(D){ ord(tk).push(pid); t.done[pid] = true; doneMove(pid, tk); t.times = t.times || {}; t.times[pid] = tm; }
  if(loc) setTimeout(function(){ if(P(pid)) grpAskNear(pid); }, 2500); // im Gebiet einer Ortsgruppe: kurz nachfragen
  return {pid:pid, neu:true, day:D ? tk : ""};
}
document.addEventListener("change", function(e){
  if(e.target.id==="cphIn"){ var cfs = e.target.files ? Array.prototype.slice.call(e.target.files) : [], csel = e.target.getAttribute("data-pid") || sel;
    if(/^new:/.test(csel)){ e.target.removeAttribute("data-pid"); if(!cfs.length || isRO()) return; csel = lpPhotoSpot(csel); } if(cfs.length && P(csel) && !isRO()) addPhotos(csel, cfs).then(function(){ try { e.target.value = ""; } catch(_){} renderCard(); scheduleOverlay(); }); return; }
  var lib = e.target.id==="libIn";
  if((e.target.id!=="camIn" && !lib) || !e.target.files || !e.target.files[0]) return;
  var fs = Array.prototype.slice.call(e.target.files), f = fs[0]; if(lib){ libImport(fs); return; } CAMF.pending = f;
  toast((fs.length > 1 ? "Fotos werden" : "Foto wird")+" dem Ort zugeordnet …", false);
  camWhere().then(function(loc){
    var tg = camTarget(loc, lib), p = P(tg.pid);
    return addPhotos(tg.pid, lib ? fs : [f]).then(function(ids){
      if(!ids || !ids.length) return;
      var dk = dayOf(tg.pid); if(dk) cur = dk;
      tab = dk ? "day" : "wish"; renderAll(); select(tg.pid); if(hasLoc(p)) revealPoint(p, 16, true);
      openJPop(tg.pid, dk, ids[0]);
      toast("Neuer Fotospot"+(tg.day ? " im Plan von heute" : " gemerkt")+(!loc ? " (ohne Standort)" : ""), false);
    });
  });
});
/* ---------- Plus: Foto aufnehmen, aus Mediathek oder Standort setzen ---------- */
var locSt = null;
var ICAM = ic("camera");
var ILIB = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><rect x=\"3\" y=\"4\" width=\"14\" height=\"12\" rx=\"2\"/><circle cx=\"7.5\" cy=\"8.5\" r=\"1.4\"/><path d=\"M3.5 14l4-4 3 3 2-2 4 4\"/></svg>";
var IPIN = ic("pin");
function closeAddMenu(){ var m = $("addMenu"); if(m && !m.hidden){ m.hidden = true; locSt = null; } if(typeof kvFanOff==="function") kvFanOff(); var b = $("camBtn"); if(b) b.setAttribute("aria-expanded", "false"); }
function placeAddMenu(){ placeAddMenu0(); menuKeep($("addMenu")); }   // danach ganz ins Bild (Regel Menüs ganz im Bildschirm)
function placeAddMenu0(){
  var nv = document.body.classList.contains("navon") && $("navAdd") && $("navAdd").offsetParent, m = $("addMenu"), b = (nv ? $("navAdd") : $("camBtn")).getBoundingClientRect();
  // während der Navigation klappt das Menü neben der linken Leiste auf
  if(nv && quer.matches){ m.style.top = Math.round(b.top)+"px"; m.style.left = "auto"; m.style.right = Math.round(window.innerWidth - b.left + 8)+"px"; return; } // quer: Leiste steht rechts
  if(nv){ m.style.bottom = ""; m.style.top = Math.round(b.top)+"px"; m.style.left = Math.round(b.right + 8)+"px"; m.style.right = "auto"; return; }
  m.style.bottom = "";
  if(k2() && !nv){ var k = $("k2add").getBoundingClientRect(); m.style.left = ""; if(k.height){ m.style.top = "auto"; m.style.bottom = Math.round(window.innerHeight - k.top + 8)+"px"; m.style.right = Math.max(12, Math.round(window.innerWidth - k.right))+"px"; return; }
    m.style.top = Math.round(topEdge() + 8)+"px"; m.style.right = "max(12px, env(safe-area-inset-right, 0px))"; return; } // Bereich offen: unter der Leiste oben rechts // Aufbau 2E: über dem + unten rechts
  m.style.left = ""; m.style.top = Math.round(b.bottom + 8)+"px"; m.style.right = Math.max(12, Math.round(window.innerWidth - b.right))+"px";
}
function openAddPop(){
  if(isViewerOf(S.cur)){ toast("Als Beobachter kannst du nichts hinzufügen.", false); return; }
  var m = $("addMenu"); if(!m.hidden){ closeAddMenu(); return; }
  locSt = null;
  m.innerHTML = "<button type=\"button\" data-act=\"dayadd\"><span class=\"ai\">"+ic("plus")+"</span><span>Ort hinzufügen</span></button>"+
    "<button type=\"button\" data-act=\"camshot\"><span class=\"ai\">"+ICAM+"</span><span>Foto aufnehmen</span></button>"+
    "<button type=\"button\" data-act=\"libpick\"><span class=\"ai\">"+ILIB+"</span><span>Foto aus Mediathek</span></button>"+
    "<button type=\"button\" data-act=\"locset\"><span class=\"ai\">"+IPIN+"</span><span>Standort setzen</span></button>"+
    // Ausgabe direkt von der Karte erfassen (Ferdinand 20.12.2026, IMG_3598): öffnet die Abrechnung mit „Ausgabe hinzufügen“ darüber
    (acct.user && typeof kstOkTrip==="function" && kstOkTrip(S.cur) ? "<button type=\"button\" data-act=\"kstquick\"><span class=\"ai\">"+ic("wallet")+"</span><span>Ausgabe hinzufügen</span></button>" : "");
  m.classList.remove("wide"); placeAddMenu(); m.hidden = false; menuKeep(m); $("camBtn").setAttribute("aria-expanded", "true");
  if(typeof kvFan==="function" && kv() && !document.body.classList.contains("navon")) kvFan(); // Vorschlag 1: Fächer am + mit zurücktretendem Hintergrund
}
/* Standort setzen als Bereich von unten (#catPop mit .pop-head, Ferdinand 08.12. 23:10: nicht mehr das alte schwebende Pop-up am +) */
function locStart(){
  closeAddMenu(); closeMenus();
  locSt = {loc:null, err:"", name:"", note:""};
  renderLocPop();
  camLocate();
  camWhere().then(function(loc){
    if(!locSt) return;
    if(!loc){ locSt.err = "Standort nicht verfügbar. Erlaube den Zugriff unter Einstellungen › Datenschutz › Ortungsdienste."; }
    else { locSt.loc = loc; var nb = nbOf({la:loc.la, lo:loc.lo}); locSt.def = nb ? "Standort "+nb : "Mein Standort"; }
    renderLocPop(true);
  });
}
/* „Standort setzen“ im Design Entwurf A „Kartenausschnitt“ (Ferdinand 09.12.2026, Punkt 3): kleine Karte mit Punkt und Genauigkeitskreis,
   darauf Glas-Schildchen „Standort gefunden“ und Viertel · ±m; Felder als graue Kapseln; Knopf mit Tageskreis. Mit Tastatur (sh-kb) wird die Karte ein Streifen. */
var LOCMAP = null;
function locMapOff(){ if(LOCMAP){ try { LOCMAP.remove(); } catch(e){} LOCMAP = null; } }
function locMapOn(){ var L = locSt && locSt.loc, el = $("locMap"); if(!L || !el || !window.maplibregl) return; locMapOff();
  try { LOCMAP = mapDarkOn(new maplibregl.Map({container:el, style:STYLE_URL, center:[L.lo, L.la], zoom:16, interactive:false, attributionControl:false, fadeDuration:0, maxTileCacheSize:24})); } catch(e){ LOCMAP = null; } }
function locAccR(L){ var mpp = 156543.03 * Math.cos(L.la * Math.PI / 180) / Math.pow(2, 16); return Math.round(Math.max(14, Math.min(58, (L.acc || 15) / mpp))); }
function locStHtml(){
  var L = locSt.loc, nb = L && nbOf({la:L.la, lo:L.lo}), CHK = "<svg viewBox=\"0 0 16 16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M3.5 8.5l3 3 6-7\"/></svg>";
  if(locSt.err) return "<p class=\"note loc-err\">"+esc(locSt.err)+"</p>";
  if(!L) return "<div class=\"loc-map wait\"><p class=\"loc-st loc-chip\"><i class=\"spin\"></i><span>Standort wird bestimmt …</span></p></div>";
  return "<div class=\"loc-map\"><div class=\"loc-gl\" id=\"locMap\" aria-hidden=\"true\"></div><i class=\"loc-acc\" style=\"--r:"+locAccR(L)+"px\" aria-hidden=\"true\"></i><i class=\"loc-dot\" aria-hidden=\"true\"></i>"+
    "<p class=\"loc-st ok loc-okc\">"+CHK+"<span>Standort gefunden</span></p>"+
    "<p class=\"loc-chip loc-where\">"+IPIN+"<b>"+esc(nb || "Mein Standort")+"</b>"+(L.acc ? "<i>· ±"+Math.round(L.acc)+" m</i>" : "")+"</p></div>";
}
function renderLocPop(keep){
  if(!locSt) return;
  var D = dayByKey(todayKey()), L = locSt.loc, card = $("locCard");
  // Aktualisieren (Standort gefunden): nur Zeile und Knopf tauschen – Eingaben, Fokus und Bereich bleiben stehen, nichts fährt neu ein
  if(keep && card && !$("catPop").hidden){
    locMapOff(); $("locStat").innerHTML = locStHtml(); locMapOn();
    var ni = $("locName"); if(ni) ni.placeholder = locSt.def || "Mein Standort";
    var sb = card.querySelector("button[type=submit]"); if(sb) sb.disabled = !L;
    return;
  }
  var h = "<div class=\"pop-card loc-card\" id=\"locCard\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Standort setzen\"><div class=\"pop-head\"><h4>Standort setzen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div id=\"locStat\">"+locStHtml()+"</div>"+
    "<form id=\"locForm\" class=\"locform\"><label><span>Name</span><input type=\"text\" id=\"locName\" maxlength=\"80\" autocomplete=\"off\" placeholder=\""+esc(locSt.def || "Mein Standort")+"\" value=\""+esc(locSt.name||"")+"\"></label>"+
    "<label><span>Kommentar</span><textarea id=\"locNote\" rows=\"2\" maxlength=\"5000\" placeholder=\"Was ist hier? Woran willst du dich erinnern?\">"+esc(locSt.note||"")+"</textarea></label>"+
    "<button type=\"submit\" class=\"btn\""+(L ? "" : " disabled")+">"+(D ? "<span class=\"loc-db\" style=\"background:"+dayColor(D)+"\">"+D.n+"</span>Zu "+esc(D.lbl)+" hinzufügen" : "Merken")+"</button></form></div>";
  locMapOff(); $("catPop").innerHTML = h; $("catPop").hidden = false; locMapOn();
}
function locSave(){
  if(!locSt || !locSt.loc) return;
  var L = locSt.loc, t = T(), tk = todayKey(), D = dayByKey(tk), pid = uid("w");
  var nm = (($("locName")||{}).value||"").trim().slice(0,80) || locSt.def || "Mein Standort", note = (($("locNote")||{}).value||"").trim();
  undoSnap = snapshot();
  t.places[pid] = {id:pid, k:"spot", n:nm, c:"sight", list:(t.lists && t.lists[0] || {}).id || null, note:"", addr:"", la:+L.la.toFixed(6), lo:+L.lo.toFixed(6)};
  if(note){ t.notes = t.notes || {}; t.notes[pid] = note.slice(0,5000); }
  if(D){ ord(tk).splice(insertIdx(tk), 0, pid); t.times = t.times || {}; t.times[pid] = new Date().toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}); }
  save(); closeCatPop();
  if(D) cur = tk; tab = D ? "day" : "wish"; renderAll(); select(pid); revealPoint(P(pid), 16, true); openJPop(pid, D ? tk : "");
  toast("„"+nm+"“ "+(D ? "im Plan von "+D.lbl : "gemerkt"), true);
}
/* Foto in die Fotomediathek: über das Teilen-Menü („Bild sichern“); Originalaufnahme, wenn vorhanden */
function phFile(ph){
  if(CAMF[ph]) return Promise.resolve(CAMF[ph]);
  return phGet(ph).then(function(d){ if(!d) throw new Error("Foto nicht geladen"); return fetch(d).then(function(r){ return r.blob(); }).then(function(b){ return new File([b], "Yovamo-"+ph+".jpg", {type:b.type || "image/jpeg"}); }); });
}
function phSaveLib(ph){
  if(isViewer()){ toast("Fotos herunterladen können nur Mitreisende.", false); return; }
  phFile(ph).then(function(file){
    if(navigator.canShare && navigator.canShare({files:[file]})){
      return navigator.share({files:[file]}).then(function(){ var b = document.querySelector(".pv-save"); if(b) b.classList.remove("hot"); }, function(){});
    }
    var a = document.createElement("a"); a.href = URL.createObjectURL(file); a.download = file.name; document.body.appendChild(a); a.click(); setTimeout(function(){ URL.revokeObjectURL(a.href); a.remove(); }, 1000);
  }).catch(function(e){ toast("Sichern nicht möglich: "+(e && e.message || e), false); });
}
function delPhoto(pid, id){
  var t = T(); t.photos = t.photos || {}; t.photos[pid] = (t.photos[pid]||[]).filter(function(x){ return x!==id; });
  if(!t.photos[pid].length) delete t.photos[pid];
  if(t.capt) delete t.capt[id];
  phWeg(id); idbDo("readwrite", function(st){ st.delete(id); });
  var q = phQueue(); q.up = q.up.filter(function(x){ return x!==id; }); q.del.push(id); phSaveQ(q);
  save(); phFlush();
}
var phBusy = false;
function phFlush(){
  if(phBusy || !fbDb || !acct.user || !navigator.onLine) return;
  var q = phQueue(); if(!q.up.length && !q.del.length) return;
  phBusy = true;
  var ups = q.up.filter(function(id){ return CAPQ.indexOf(id) < 0; }), dels = q.del.slice();
  if(!ups.length && !dels.length){ phBusy = false; return; }
  Promise.all(ups.map(function(id){ return idbDo("readonly", function(st){ return st.get(id); }).catch(function(){ return null; }).then(function(r){ r = r || PHMEM[id]; if(!r) return; var tid = gidFor(r.trip||S.cur); if(!KNOWN[tid]) throw new Error("Reise noch nicht im Konto"); var meta = {place:r.place||"", trip:tid, by:acct.user.uid, at:Date.now(), shareTo:phShareTo(id), priv:isPrivPh(id, r.place)};
      // neu: erst die Datei nach Storage, dann das Dokument mit st:1; geht Storage nicht, wie bisher mit data im Dokument
      var viaSt = ST_ON && fstGet() ? fstUp(tid, id, r.data).then(function(){ return true; }, function(e){ errNote("Storage-Upload: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); return false; }) : Promise.resolve(false);
      return viaSt.then(function(ok){ return phCol(tid).doc(id).set(Object.assign(ok ? {st:1} : {data:r.data}, meta)); }); }).then(function(){ var q2 = phQueue(); q2.up = q2.up.filter(function(x){ return x!==id; }); phSaveQ(q2); }); })
    .concat(dels.map(function(id){ return phCol(S.cur).doc(id).delete().then(function(){ return fstDel(S.cur, id).catch(function(){}); }).then(function(){ var q2 = phQueue(); q2.del = q2.del.filter(function(x){ return x!==id; }); phSaveQ(q2); }); })))
    .then(function(){ phBusy = false; }, function(){ phBusy = false; setTimeout(phFlush, 20000); });
}
function jAppend(ids, focus){
  var tr = T(); tr.journal = tr.journal || {}; var J = tr.journal[cur] = tr.journal[cur] || {};
  var add = ids.filter(function(id){ return !jHas(J, id); }).map(jLine);
  if(!add.length) return;
  var t = J.text || ""; if(t && !/\n$/.test(t)) t += "\n";
  J.text = (t + add.join("\n")).slice(0, 5000); J.at = Date.now(); save(); renderSheet();
  var ta = $("jText"); if(ta && focus){ ta.focus(); var L = ta.value.length; try{ ta.setSelectionRange(L, L); }catch(e){} }
}
var jTimer = null;


/* ---------- Ziele im Planer: Gedrückt halten → Menü, danach Finger bewegen → verschieben (Ferdinand 12.12.2026) ----------
   Wie das Kontextmenü von iOS mit Ziehen (Mail, Erinnerungen, fixierte Chats): Die drei Striche sind weg, weil man sie beim Scrollen erwischte.
   Halten (0,45 s) hebt die Zeile an, darunter federt das Menü (Auf der Karte zeigen · Nach oben · Nach unten · Ziel entfernen).
   Bewegt sich der Finger danach ohne Loslassen um mehr als 10 px, verschwindet das Menü sofort, die Zeile hängt 1:1 am Finger (nur senkrecht),
   die anderen Ziele gleiten beiseite (0,3 s, Ruhezone), am oberen/unteren Rand scrollt die Seite mit. Loslassen: Zeile gleitet in die Lücke,
   gespeichert wird wie bisher (plEdit, Nächte bleiben am Ziel, Daten rechnen neu); Etappen, deren Nachbar wechselt, verlieren ihr gewähltes
   Verkehrsmittel und werden neu geschätzt; danach „Rückgängig“. Vor dem Halten bewegt = normales Scrollen. Nur transform/opacity. */
var PLH = null, PLHM = null, PLH_MIN = 10, PLH_T = 450, PLHDIRTY = false;
function plhFlush(){ if(PLHDIRTY && !PLHM && !(PLH && PLH.d)){ PLHDIRTY = false; plRender(); } }
function plhRows(){ return [].slice.call(document.querySelectorAll("#plView .pl-tl > .pl-zb")); }
function plhMenuClose(now){ var m = PLHM; PLHM = null; if(!m) return; document.removeEventListener("keydown", m.key, true); if(m.zb) m.zb.classList.remove("plh-src");
  if(now || reduceMotion){ m.el.remove(); plhFlush(); return; } m.el.classList.add("out"); setTimeout(function(){ m.el.remove(); plhFlush(); }, 180); }
function plhMenu(zb){
  plhMenuClose(true); var t = T(), os = (t && t.orte) || [], i = +zb.getAttribute("data-i"), o = os[i], zh = zb.querySelector(".pl-zh"); if(!o || !zh) return;
  var rr = zh.getBoundingClientRect(), el = document.createElement("div"); el.id = "plhM"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "„"+(o.n || "Ziel")+"“");
  var it = function(k, txt, icn, cls){ return "<button type=\"button\" role=\"menuitem\" class=\"kvrm-i"+(cls ? " "+cls : "")+"\" data-k=\""+k+"\"><span>"+esc(txt)+"</span>"+ic(icn)+"</button>"; };
  el.innerHTML = "<div class=\"kvrm-dim\"></div><div class=\"kvrm-lift plh-lift\" aria-hidden=\"true\"></div><div class=\"kvrm-m\" role=\"menu\">"+
    (hasLoc(o) ? it("map", "Auf der Karte zeigen", "map") : "")+(i > 0 ? it("up", "Nach oben", "up") : "")+(i < os.length - 1 ? it("down", "Nach unten", "down") : "")+
    "<i class=\"kvrm-sep\"></i>"+it("del", "Ziel entfernen", "del", "del")+"</div>";
  var lf = el.querySelector(".kvrm-lift"), cl = zh.cloneNode(true); cl.removeAttribute("data-plh"); [].forEach.call(cl.querySelectorAll("button"), function(b){ b.setAttribute("tabindex", "-1"); }); lf.appendChild(cl);
  lf.style.left = Math.round(rr.left)+"px"; lf.style.top = Math.round(rr.top)+"px"; lf.style.width = Math.round(rr.width)+"px";
  $("plView").appendChild(el); zb.classList.add("plh-src");   // in #plView, damit die Kopie der Zeile dieselbe Gestaltung hat
  var m = el.querySelector(".kvrm-m"), mw = m.offsetWidth;
  m.style.left = Math.round(Math.max(10, Math.min(innerWidth - mw - 10, rr.left + 8)))+"px";
  if(menuFit(m, {top:rr.top, bottom:rr.bottom, left:rr.left, width:rr.width}, 10).up) m.classList.add("up");   // Regel Menüs ganz im Bildschirm
  PLHM = {el:el, zb:zb, i:i, key:function(ev){ if(ev.key==="Escape"){ ev.stopPropagation(); plhMenuClose(); } }};
  document.addEventListener("keydown", PLHM.key, true);
  el.addEventListener("click", function(ev){ ev.stopPropagation(); var b = ev.target.closest(".kvrm-i"), k = b && b.getAttribute("data-k");
    if(!b && ev.target.closest(".kvrm-m")) return; plhMenuClose(!!k); if(k) plhDo(k, i); });
  try { if(navigator.vibrate) navigator.vibrate(8); } catch(e){}
}
// Reihenfolge ändern (Ziehen und Nach oben/unten): Etappen, deren Vorgänger wechselt, werden neu geschätzt; danach „Rückgängig“
function plhMove(from, to){ var t = T(); if(!t || from===to || isRO()) return; var snap = snapshot(), nm = (t.orte[from] || {}).n || "Ziel";
  plEdit(function(d){ var prev = d.orte.map(function(o, j){ return j ? (d.orte[j - 1].id || d.orte[j - 1].n) : ""; }), ids = d.orte.map(function(o){ return o.id || o.n; });
    var o = d.orte.splice(from, 1)[0]; d.orte.splice(to, 0, o);
    d.orte.forEach(function(x, j){ var was = prev[ids.indexOf(x.id || x.n)], now = j ? (d.orte[j - 1].id || d.orte[j - 1].n) : ""; if(was!==now) delete x.v; });
    ortChain(d); d.done = function(){ undoSnap = snap; toast("„"+nm+"“ verschoben", true); }; }); }
function plhDo(k, i){ var t = T(), o = t && t.orte[i]; if(!o) return;
  if(k==="up") plhMove(i, i - 1); else if(k==="down") plhMove(i, i + 1);
  else if(k==="map"){ var go = {la:o.la, lo:o.lo}, plr = PL.ret; closePl(); closeChPage(); closeProfile(); closeNtPage(); closeLsPage(); closeDcPage(); closeGsPage(); closeMenus();
    setTimeout(function(){ revealPoint(go, 11, true); }, 60); }
  else if(k==="del") askConfirm("„"+(o.n || "Ziel")+"“ entfernen?", "Die Nächte werden wieder frei. Tagespläne dieses Ziels kommen zurück zu Gemerkt.", "Entfernen", function(){ var snap = snapshot(), nm = o.n || "Ziel";
    plEdit(function(d){ d.orte.splice(i, 1); if(d.orte[i]) delete d.orte[i].v; if(d.orte.length < 2) d.orte.forEach(function(x){ delete x.nn; }); else ortChain(d); d.done = function(){ undoSnap = snap; toast("„"+nm+"“ entfernt", true); }; }); }); }
// Ziehen nach dem Halten
function plhDragStart(zb, x, y){ plhMenuClose(true); var D0, rows = plhRows(), from = rows.indexOf(zb), sc = $("plView"); if(from < 0 || rows.length < 2) return false;
  var r = zb.getBoundingClientRect(), st = sc.scrollTop, lift = zb.cloneNode(true); lift.classList.add("plh-drag"); lift.setAttribute("aria-hidden", "true"); lift.removeAttribute("data-i");
  lift.style.left = r.left+"px"; lift.style.top = r.top+"px"; lift.style.width = r.width+"px"; $("plView").appendChild(lift);
  zb.classList.add("plh-gap"); document.body.classList.add("plhdrag");
  PLH.d = {zb:zb, rows:rows, from:from, to:from, lift:lift, r:r, h:r.height, sc:sc, st0:st,
    tops:rows.map(function(e){ return e.getBoundingClientRect().top + st; }), hs:rows.map(function(e){ return e.getBoundingClientRect().height; }), y:y, raf:0};
  // Karten sind verschieden hoch (aufgeklappte Ziele): am Finger hängt nur der Kopf der Karte; Platz des Ziels = seine Höhe samt Fahrt-Zeile
  D0 = PLH.d; D0.lh = lift.getBoundingClientRect().height; D0.slot = from < rows.length - 1 ? D0.tops[from + 1] - D0.tops[from] : from > 0 ? D0.tops[from] - (D0.tops[from - 1] + D0.hs[from - 1]) + D0.hs[from] : D0.hs[from];
  var inn = lift.querySelector(".pl-zh"); if(inn && !reduceMotion) inn.animate([{transform:"scale(1)"}, {transform:"scale(1.03)"}], {duration:300, easing:EASE.spring, fill:"forwards"});
  plhDragMove(y); plhEdge(); return true; }
function plhDragMove(y){ var D = PLH && PLH.d; if(!D) return; D.y = y; var ds = D.sc.scrollTop - D.st0, dy = y - PLH.y0;
  D.lift.style.transform = "translate3d(0,"+dy.toFixed(1)+"px,0)";
  var cy = y + D.sc.scrollTop, best = 0;   // Finger in Inhalts-Koordinaten; neuer Platz = Zahl der anderen Ziele, deren Mitte über dem Finger liegt
  D.tops.forEach(function(tp, j){ if(j!==D.from && tp + D.hs[j] / 2 < cy) best++; });
  if(best!==D.to){ D.to = best; plhLay(); } }
function plhLay(){ var D = PLH && PLH.d; if(!D) return;
  D.rows.forEach(function(e, j){ if(j===D.from) return; var sh = D.from < D.to && j > D.from && j <= D.to ? -D.slot : D.from > D.to && j < D.from && j >= D.to ? D.slot : 0; e.style.transition = reduceMotion ? "none" : "transform .3s "+EASE.sheet; e.style.transform = sh ? "translate3d(0,"+sh.toFixed(1)+"px,0)" : ""; }); }
// Rand: Seite scrollt mit (je Bild, schneller je näher am Rand)
function plhEdge(){ var D = PLH && PLH.d; if(!D) return; var b = D.sc.getBoundingClientRect(), top = Math.max(b.top, 0) + 90, bot = Math.min(b.bottom, innerHeight) - 90, v = 0;
  if(D.y < top) v = -Math.min(14, (top - D.y) / 5); else if(D.y > bot) v = Math.min(14, (D.y - bot) / 5);
  if(v){ var s0 = D.sc.scrollTop; D.sc.scrollTop = s0 + v; if(D.sc.scrollTop!==s0) plhDragMove(D.y); }
  D.raf = requestAnimationFrame(plhEdge); }
function plhDragEnd(cancel){ var D = PLH && PLH.d; if(!D){ PLH = null; return; } PLH = {d:D, mode:3};   // bis die Zeile eingeglitten ist, nicht neu zeichnen cancelAnimationFrame(D.raf); if(cancel) { D.to = D.from; plhLay(); }
  var ds = D.sc.scrollTop - D.st0, ty = (D.to > D.from ? D.tops[D.to] + D.hs[D.to] - D.hs[D.from] : D.tops[D.to]) - D.tops[D.from] - ds;
  var fin = function(){ if(PLH && PLH.d===D) PLH = null; D.lift.remove(); document.body.classList.remove("plhdrag"); D.zb.classList.remove("plh-gap");
    D.rows.forEach(function(e){ e.style.transition = ""; e.style.transform = ""; }); if(D.to!==D.from) plhMove(D.from, D.to); else plhFlush(); };
  if(reduceMotion){ fin(); return; }
  D.lift.style.transition = "transform .3s "+EASE.sheet; D.lift.style.transform = "translate3d(0,"+ty.toFixed(1)+"px,0)";
  var inn = D.lift.querySelector(".pl-zh"); if(inn) inn.animate([{transform:"scale(1.03)"}, {transform:"scale(1)"}], {duration:300, easing:EASE.sheet, fill:"forwards"});
  setTimeout(fin, 310); }
(function(){ var eat = 0;
  var rowAt = function(tg){ var zh = tg && tg.closest && tg.closest("#plView .pl-zh[data-plh]"); if(!zh || tg.closest(".nn-st") || !PL.open || isRO()) return null; return zh.closest(".pl-zb"); };
  var start = function(tg, x, y, id){ var zb = rowAt(tg); PLH = null; if(!zb || x < SWP_RAND) return;   // linker Rand: Zurückwischen
    PLH = {zb:zb, x0:x, y0:y, id:id, mode:0, t:setTimeout(function(){ if(!PLH || PLH.mode) return; PLH.mode = 1; eat = Date.now(); plhMenu(PLH.zb); }, PLH_T)}; };
  // true = Bewegung gehört dem Ziehen (Seite nicht scrollen)
  var move = function(x, y){ if(!PLH) return false; var dx = x - PLH.x0, dy = y - PLH.y0;
    if(PLH.mode===0){ if(Math.abs(dx) > 8 || Math.abs(dy) > 8){ clearTimeout(PLH.t); PLH = null; } return false; }   // vor dem Halten bewegt = Scrollen
    if(PLH.mode===1){ if(Math.abs(dx) < PLH_MIN && Math.abs(dy) < PLH_MIN) return true; PLH.mode = plhDragStart(PLH.zb, x, y) ? 2 : -1; return true; }
    if(PLH.mode===2){ plhDragMove(y); return true; } return PLH.mode < 0; };
  var end = function(cancel){ if(!PLH) return; clearTimeout(PLH.t); if(PLH.mode===2){ eat = Date.now(); plhDragEnd(cancel); return; } if(PLH.mode) eat = Date.now(); PLH = null; };
  document.addEventListener("touchstart", function(e){ if(e.touches.length!==1){ end(true); return; } var t = e.touches[0]; start(e.target, t.clientX, t.clientY, "t"); }, {passive:true, capture:true});
  document.addEventListener("touchmove", function(e){ if(!PLH || PLH.id!=="t") return; var t = e.touches[0]; if(move(t.clientX, t.clientY)){ if(e.cancelable) e.preventDefault(); e.stopPropagation(); } }, {passive:false, capture:true});
  document.addEventListener("touchend", function(){ if(PLH && PLH.id==="t") end(false); }, {capture:true});
  document.addEventListener("touchcancel", function(){ if(PLH && PLH.id==="t") end(true); }, {capture:true});
  // Maus (Laptop): gleiches Verhalten
  document.addEventListener("pointerdown", function(e){ if(e.pointerType!=="mouse" || e.button) return; start(e.target, e.clientX, e.clientY, "m"); }, true);
  document.addEventListener("pointermove", function(e){ if(!PLH || PLH.id!=="m") return; if(move(e.clientX, e.clientY)) e.preventDefault(); }, true);
  document.addEventListener("pointerup", function(e){ if(PLH && PLH.id==="m") end(false); }, true);
  // nach Halten/Ziehen kein Tipp auf die Zeile (Nächte, Menü-Eintrag unter dem Finger)
  document.addEventListener("click", function(e){ if(Date.now() - eat < 400 && e.target.closest && (e.target.closest("#plView .pl-zb") || e.target.closest("#plhM"))){ e.preventDefault(); e.stopPropagation(); } }, true);
  document.addEventListener("contextmenu", function(e){ if(rowAt(e.target)) e.preventDefault(); }, true);
  document.addEventListener("selectstart", function(e){ if(PLH && PLH.mode) e.preventDefault(); }, true);
  // Seite scrollt (auch Schwung nach dem Loslassen): Halten zählt nicht
  document.addEventListener("scroll", function(e){ if(PLH && PLH.mode===0 && e.target && e.target.id==="plView"){ clearTimeout(PLH.t); PLH = null; } }, true);
})();
