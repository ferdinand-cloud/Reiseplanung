/* ---------- Messmodus (Ferdinand 11.12.2026, Thread „Leistung messen und Karte entlasten“) ----------
   Versteckt: ?messen in der Adresse oder 5× auf „Version“ in den Einstellungen (genauso wieder aus). Aus = nichts eingehängt, keine Kosten.
   Misst am iPhone ohne Mac, was Safari hergibt (vorher nachgelesen, Projektdateien leistung/vorschlag-messung-entlastung.md):
   - Bilder/s und lange Bilder > 50 ms über den Abstand zweier requestAnimationFrame (Safari kennt weder Long Tasks noch Long Animation Frames),
   - Reaktion auf Tippen über Event Timing (Safari ab 26.2, sonst „nicht verfügbar“),
   - Kartenbilder/s (render aller Karten), Overlay-Neubauten (drawOverlay), Bildanfragen und Zeitgeber der App je Sekunde (Aufwachen = Akku),
   - Speicher nur als Ersatzwerte (Safari hat kein performance.memory): Zeichenflächen in Megapixel, Fotos im DOM, Kartenbilder, Kacheln, DOM-Knoten,
   - GPS/Kompass/Navigation, Bildwiederholrate (30 Hz = Verdacht Stromsparmodus), Kartenschärfe (A/B-Schalter Gerät ⇄ 2).
   Ergebnisse bleiben auf dem Gerät (localStorage rp-messen-erg), Teilen/Kopieren als Text. Keine Bewegung: reine Diagnose wie ?kbdiag (BEWEGUNG.md Block 9).
   Die eigene Bildschleife des Messmodus zählt nicht mit; Zeitgeber zählen ab Einschalten (ist er beim Start an, ab App-Start, Haken in 01-grund.js). */
var MESSC;   // Zähler und Haken – bewusst ohne Startwert: messHooks() läuft schon aus 01-grund.js, bevor diese Zeile erreicht wird
var MESS = null, MESSD = null;
var MESSAB = [
  {k:"A", n:"Karte", s:50, ort:1, t:"Hauptkarte: 20 s schwenken, 20 s zoomen (Stadt ↔ Viertel), 10 s mit zwei Fingern drehen."},
  {k:"B", n:"Profil-Globus", s:30, t:"Profil öffnen, Globus drehen, rein- und rauszoomen."},
  {k:"C", n:"Suche", s:30, t:"Suche öffnen, „Café“ tippen, Tastatur Emoji ↔ Text wechseln, Ergebnisse scrollen."},
  {k:"D", n:"Planen", s:40, t:"Planungsmodus: 5 Stopps je zweimal verschieben."},
  {k:"E", n:"Reels", s:40, t:"Entdecken: 20 Reels hochwischen."},
  {k:"F", n:"Navigation", s:300, t:"Navigation zu Fuß starten und 5 Min. gehen (oder das iPhone liegen lassen)."},
  {k:"G", n:"Ruhe", s:60, ort:1, t:"Karte mit Bereich halbhoch und Standort an. Nicht berühren."},
  {k:"X", n:"Frei", s:0, t:"Misst, bis du Stopp tippst."}];
function messWanted(){ return /[?&]messen\b/.test(location.search) || lsGet("rp-messen")==="1"; }
// Zählhaken für Bildanfragen und Zeitgeber (läuft so früh wie möglich, damit auch Zeitgeber vom App-Start mitzählen)
function messHooks(){
  if(MESSC) return;
  var c = MESSC = {raf:0, tm:0, R0:window.requestAnimationFrame, T0:window.setTimeout, I0:window.setInterval};
  window.requestAnimationFrame = function(cb){ c.raf++; return c.R0.call(window, cb); };
  var wrap = function(o){ return function(fn){ var a = Array.prototype.slice.call(arguments); if(typeof fn==="function") a[0] = function(){ c.tm++; return fn.apply(this, arguments); }; return o.apply(window, a); }; };
  window.setTimeout = wrap(c.T0); window.setInterval = wrap(c.I0);
}
function messUnhook(){ var c = MESSC; if(!c) return; window.requestAnimationFrame = c.R0; window.setTimeout = c.T0; window.setInterval = c.I0; MESSC = null; }
function messMaps(){ var a = []; try { if(map) a.push(map); } catch(e){}
  [typeof PFMAP!=="undefined" && PFMAP, typeof PFOMAP!=="undefined" && PFOMAP, typeof RC!=="undefined" && RC && RC.map, typeof CHPLS!=="undefined" && CHPLS && CHPLS.map].forEach(function(m){ if(m && a.indexOf(m) < 0) a.push(m); });
  return a; }
function messOn(){
  if(MESS) return; messHooks(); lsSet("rp-messen", "1");
  var M = MESS = {fr:0, last:0, gaps:[], hz:[], run:null, rend:0, dov:0, dovMs:0, dovMax:0, ev:[], hooked:[], ui:0, pr:+(lsGet("rp-messen-pr") || 0)};
  M.onRender = function(){ M.rend++; };
  // Overlay-Neubau zählen (drawOverlay wird überall per Namen gerufen; die Bindung ist im gemeinsamen Gültigkeitsbereich änderbar)
  M.dov0 = drawOverlay;
  drawOverlay = function(){ var t = performance.now(); try { return M.dov0.apply(this, arguments); } finally { var d = performance.now() - t; M.dov++; M.dovMs += d; if(d > M.dovMax) M.dovMax = d; } };
  try { if(window.PerformanceObserver && (PerformanceObserver.supportedEntryTypes || []).indexOf("event") > -1){
    M.po = new PerformanceObserver(function(l){ l.getEntries().forEach(function(e){ if(M.run && e.interactionId) M.ev.push(Math.round(e.duration)); }); });
    M.po.observe({type:"event", durationThreshold:16, buffered:false}); } } catch(e){ M.po = null; }
  var R0 = MESSC.R0;
  var tick = function(t){
    if(MESS!==M) return;
    if(M.last){ var g = t - M.last; if(g < 1000 && !document.hidden){ M.hz.push(g); if(M.hz.length > 120) M.hz.shift(); if(M.run){ M.run.gaps.push(g); M.fr++; } } }
    M.last = t;
    messMaps().forEach(function(m){ if(M.hooked.indexOf(m) < 0){ try { m.on("render", M.onRender); M.hooked.push(m); } catch(e){} } });
    if(M.pr && map && !M.prSet && mapReady){ try { map.setPixelRatio(M.pr); M.prSet = 1; } catch(e){} }
    if(M.run){ if(M.run.s && t - M.run.t0 >= M.run.s*1000) messStop(); else if(t - M.run.samp > 2000){ M.run.samp = t; messSample(M.run); } }
    if(t - M.ui > 500){ M.ui = t; messCap(); }
    R0.call(window, tick); };
  R0.call(window, tick);
  messCap();
}
function messOff(){
  var M = MESS; if(!M) return; if(M.run) messStop(true);
  MESS = null; lsSet("rp-messen", "0");
  drawOverlay = M.dov0; if(M.po) try { M.po.disconnect(); } catch(e){}
  M.hooked.forEach(function(m){ try { m.off("render", M.onRender); } catch(e){} });
  if(M.pr && map) try { map.setPixelRatio(window.devicePixelRatio || 1); } catch(e){}
  messUnhook(); ["messCap", "messBan", "messPan"].forEach(function(id){ var el = $(id); if(el) el.remove(); });
}
function messHzNow(g){ g = (g || (MESS && MESS.hz) || []).slice().sort(function(a, b){ return a - b; }); var m = g.length ? g[g.length >> 1] : 16.7; return Math.round(1000/m); }
function messCap(){
  var M = MESS; if(!M) return; var el = $("messCap");
  if(!el){ el = document.createElement("button"); el.type = "button"; el.id = "messCap"; el.setAttribute("aria-label", "Messmodus"); el.addEventListener("click", function(){ messPanel(); }); document.body.appendChild(el); }
  var r = M.run, tx;
  if(r){ var el2 = Math.round((performance.now() - r.t0)/1000); tx = r.ab.k+" · "+(r.s ? Math.max(0, r.s - el2)+" s" : el2+" s")+" · "+messHzNow(r.gaps.slice(-60))+" B/s"; }
  else tx = "Messen · "+messHzNow()+" Hz";
  if(el.textContent!==tx) el.textContent = tx;
  el.classList.toggle("run", !!r);
  var b = $("messBan"); if(b && r){ var w = Math.ceil((r.t0 - performance.now())/1000); var s = w > 0 ? "Start in "+w+" s · "+r.ab.t : r.ab.k+" "+r.ab.n+" läuft"; var sp = b.querySelector("span"); if(sp.textContent!==s) sp.textContent = s; }
}
// Ersatzwerte für Speicher (Safari liefert keinen Speicherwert)
function messSample(r){
  var cv = 0, gl = 0, im = 0, imp = 0, mi = 0, ti = 0;
  [].forEach.call(document.getElementsByTagName("canvas"), function(c){ cv += c.width*c.height; if(c.classList.contains("maplibregl-canvas")) gl++; });
  [].forEach.call(document.images, function(i){ if(i.complete && i.naturalWidth){ im++; imp += i.naturalWidth*i.naturalHeight; } });
  messMaps().forEach(function(m){ try { mi += m.listImages().length; } catch(e){}
    try { var sc = m.style && m.style.sourceCaches; if(sc) Object.keys(sc).forEach(function(k){ var s = sc[k]; ti += Object.keys(s._tiles || {}).length + (s._cache && s._cache.order ? s._cache.order.length : 0); }); } catch(e){} });
  var x = {cvMP:cv/1e6, gl:gl, img:im, imgMP:imp/1e6, mkImg:mi, tiles:ti, dom:document.getElementsByTagName("*").length};
  Object.keys(x).forEach(function(k){ if(!(r.mem[k] >= x[k])) r.mem[k] = x[k]; });
}
function messRun(k, dur){
  var M = MESS; if(!M) return; if(M.run) messStop(true);
  var ab = MESSAB.filter(function(a){ return a.k===k; })[0]; if(!ab) return;
  var o = lsGet("rp-messen-ort"); if(ab.ort && o && map) try { var v = JSON.parse(o); map.jumpTo({center:[v[0], v[1]], zoom:v[2], bearing:0, pitch:0}); } catch(e){}
  var pan = $("messPan"); if(pan) pan.remove();
  var wait = dur!=null ? 0 : 3000;   // 3 s Zeit, die Anleitung zu lesen und die Finger anzusetzen
  var r = M.run = {ab:ab, s:dur!=null ? dur : ab.s, t0:performance.now() + wait, samp:0, gaps:[], mem:{}, wall:Date.now() + wait};
  var b = $("messBan"); if(!b){ b = document.createElement("div"); b.id = "messBan"; b.innerHTML = "<span></span><button type=\"button\">Stopp</button>"; b.querySelector("button").addEventListener("click", function(){ messStop(); }); document.body.appendChild(b); }
  setTimeout(function(){ if(M.run!==r) return; r.gaps = []; M.fr = 0; M.rend = 0; M.dov = 0; M.dovMs = 0; M.dovMax = 0; M.ev = []; r.raf0 = MESSC ? MESSC.raf : 0; r.tm0 = MESSC ? MESSC.tm : 0; r.t0 = performance.now(); messSample(r); }, wait);
  messCap();
}
function messStop(silent){
  var M = MESS; if(!M || !M.run) return; var r = M.run; M.run = null;
  var b = $("messBan"); if(b) b.remove();
  var sec = (performance.now() - r.t0)/1000;
  if(sec < 0.5){ messCap(); if(!silent) messPanel(); return; }
  messSample(r);
  var g = r.gaps.slice().sort(function(a, b){ return a - b; }), med = g.length ? g[g.length >> 1] : 16.7, p99 = g.length ? g[Math.min(g.length - 1, Math.floor(g.length*.99))] : 0;
  var lang = r.gaps.filter(function(x){ return x > 50; }), lost = r.gaps.reduce(function(s, x){ return s + Math.max(0, x - med); }, 0);
  var ev = M.ev.slice().sort(function(a, b){ return a - b; }), ua = navigator.userAgent, ios = /OS (\d+)_(\d+)/.exec(ua);
  var hz = Math.round(1000/med);
  var e = {ab:r.ab.k, n:r.ab.n, v:(typeof ACCVER!=="undefined" && ACCVER) || ERR.v || "", at:r.wall, sec:Math.round(sec),
    fps:+(M.fr/sec).toFixed(1), hz:hz, p1:p99 ? Math.round(1000/p99) : 0, lang:lang.length, langMs:Math.round(lang.reduce(function(s, x){ return s + x; }, 0)), max:Math.round(g.length ? g[g.length - 1] : 0), last:Math.round(lost/(sec*10)),
    ev:ev.length, evMax:ev.length ? ev[ev.length - 1] : null, evOk:!!M.po,
    kb:+(M.rend/sec).toFixed(1), dov:M.dov, dovMs:M.dov ? +(M.dovMs/M.dov).toFixed(1) : 0, dovMax:Math.round(M.dovMax),
    raf:MESSC ? +((MESSC.raf - r.raf0)/sec).toFixed(1) : null, tm:MESSC ? +((MESSC.tm - r.tm0)/sec).toFixed(1) : null,
    mem:Object.keys(r.mem).reduce(function(o, k){ o[k] = Math.round(r.mem[k]*10)/10; return o; }, {}),
    gps:typeof watchId!=="undefined" && watchId!==null, kompass:typeof compOn!=="undefined" && !!compOn, nav:typeof NAV!=="undefined" && !!NAV,
    dpr:window.devicePixelRatio || 1, pr:map ? map.getPixelRatio() : null, ios:ios ? ios[1]+"."+ios[2] : "", geraet:screen.width+"×"+screen.height};
  var L = messList(); L.unshift(e); lsSet("rp-messen-erg", JSON.stringify(L.slice(0, 30)));
  messCap(); if(!silent) messPanel(e);
}
function messList(){ try { return JSON.parse(lsGet("rp-messen-erg") || "[]") || []; } catch(e){ return []; } }
function messNum(x){ return String(x).replace(".", ","); }
function messText(e){
  var d = new Date(e.at), dt = d.toLocaleDateString("de-DE")+" "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}), m = e.mem || {};
  return ["Jovamo Messung · "+e.ab+" "+e.n+" · "+e.v+" · "+dt+" · "+e.sec+" s",
    "Gerät: iOS "+(e.ios || "?")+" · "+e.geraet+" · Dichte "+e.dpr+" · Karte Schärfe "+(e.pr || "?")+" · "+e.hz+" Hz"+(e.hz <= 32 ? " (Stromsparmodus?)" : ""),
    "Bilder/s "+messNum(e.fps)+" (schlechteste 1 %: "+e.p1+") · lange Bilder > 50 ms: "+e.lang+" (zusammen "+e.langMs+" ms, längstes "+e.max+" ms) · verlorene Bildzeit "+e.last+" %",
    "Tippen: "+(e.evOk ? (e.ev ? "längste Reaktion "+e.evMax+" ms ("+e.ev+" gemessen)" : "keine Eingabe gemessen") : "nicht verfügbar (Safari < 26.2)"),
    "Karte: "+messNum(e.kb)+" Kartenbilder/s · Overlay "+e.dov+"× à "+messNum(e.dovMs)+" ms (längstes "+e.dovMax+" ms)",
    "Aufwachen: "+(e.raf==null ? "?" : messNum(e.raf))+" Bildanfragen/s · "+(e.tm==null ? "?" : messNum(e.tm))+" Zeitgeber/s",
    "Speicher-Ersatz: Zeichenflächen "+messNum(m.cvMP||0)+" MPx ("+(m.gl||0)+" Karten) · Fotos im DOM "+(m.img||0)+" ("+messNum(m.imgMP||0)+" MPx) · Kartenbilder "+(m.mkImg||0)+" · Kacheln "+(m.tiles||0)+" · DOM "+(m.dom||0),
    "GPS "+(e.gps ? "an" : "aus")+" · Kompass "+(e.kompass ? "an" : "aus")+" · Navigation "+(e.nav ? "an" : "aus")].join("\n");
}
function messShare(list){
  var tx = list.map(messText).join("\n\n")+"\n\n"+JSON.stringify(list);
  if(navigator.share) navigator.share({title:"Jovamo Messung", text:tx}).catch(function(){});
  else messCopy(tx);
}
function messCopy(tx){
  var ok = function(){ toast("Messung kopiert", false); };
  try { navigator.clipboard.writeText(tx).then(ok, function(){ toast("Kopieren nicht möglich", false); }); } catch(e){ toast("Kopieren nicht möglich", false); }
}
function messPr(v){ var M = MESS; if(!M) return; M.pr = v; M.prSet = 0; lsSet("rp-messen-pr", String(v)); if(map) try { map.setPixelRatio(v || window.devicePixelRatio || 1); } catch(e){} messPanel(); }
function messPanel(last){
  var M = MESS; if(!M) return; var p = $("messPan");
  if(!p){ p = document.createElement("div"); p.id = "messPan"; document.body.appendChild(p);
    p.addEventListener("click", function(ev){ var b = ev.target.closest("[data-m]"); if(!b) return; var a = b.getAttribute("data-m"), L = messList();
      if(a==="x") p.remove(); else if(a==="run") messRun(b.getAttribute("data-k")); else if(a==="pr") messPr(+b.getAttribute("data-v"));
      else if(a==="ort"){ if(map){ var c = map.getCenter(); lsSet("rp-messen-ort", JSON.stringify([+c.lng.toFixed(5), +c.lat.toFixed(5), +map.getZoom().toFixed(2)])); toast("Startausschnitt gemerkt", false); } }
      else if(a==="one"){ var i = +b.getAttribute("data-i"); if(L[i]) messShare([L[i]]); }
      else if(a==="all"){ if(L.length) messShare(L); } else if(a==="copy"){ if(L.length) messCopy(L.map(messText).join("\n\n")+"\n\n"+JSON.stringify(L)); }
      else if(a==="del"){ lsSet("rp-messen-erg", "[]"); messPanel(); } else if(a==="off") messOff(); }); }
  var L = messList(), dpr = window.devicePixelRatio || 1;
  var h = "<div class=\"ms-head\"><b>Messmodus</b><button type=\"button\" class=\"ms-x\" data-m=\"x\" aria-label=\"Schließen\">×</button></div>";
  if(last) h += "<pre class=\"ms-last\">"+esc(messText(last))+"</pre>";
  h += "<p class=\"ms-note\">Ablauf wählen, Anleitung lesen, nach 3 s geht es los. Bedingungen: Stromsparmodus aus, Akku über 30 %, jeden Ablauf 3-mal.</p><div class=\"ms-abs\">"+
    MESSAB.map(function(a){ return "<button type=\"button\" data-m=\"run\" data-k=\""+a.k+"\"><b>"+a.k+" "+esc(a.n)+"</b><small>"+(a.s ? (a.s >= 60 ? Math.round(a.s/60)+" Min." : a.s+" s") : "bis Stopp")+"</small></button>"; }).join("")+"</div>";
  h += "<div class=\"ms-row\"><span>Kartenschärfe</span><button type=\"button\" data-m=\"pr\" data-v=\"0\" aria-pressed=\""+!M.pr+"\">Gerät ("+dpr+")</button><button type=\"button\" data-m=\"pr\" data-v=\"2\" aria-pressed=\""+(M.pr===2)+"\">2</button></div>";
  h += "<div class=\"ms-row\"><button type=\"button\" data-m=\"ort\">Ausschnitt als Start für A und G merken</button></div>";
  h += "<div class=\"ms-res\"><b>Ergebnisse ("+L.length+")</b>"+L.map(function(e, i){ var d = new Date(e.at); return "<button type=\"button\" data-m=\"one\" data-i=\""+i+"\"><span>"+esc(e.ab+" "+e.n)+" · "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"})+"</span><small>"+messNum(e.fps)+" B/s · "+e.lang+" lang · Karte "+messNum(e.kb)+"/s</small></button>"; }).join("")+"</div>";
  if(L.length) h += "<div class=\"ms-row\"><button type=\"button\" data-m=\"all\">Alle teilen</button><button type=\"button\" data-m=\"copy\">Kopieren</button><button type=\"button\" data-m=\"del\" class=\"ms-del\">Löschen</button></div>";
  h += "<div class=\"ms-row\"><button type=\"button\" data-m=\"off\">Messmodus aus</button></div>";
  p.innerHTML = h; p.scrollTop = 0;
}
// 5× auf „Version“ (Einstellungen) innerhalb von 3 s schaltet den Messmodus ein bzw. aus
document.addEventListener("click", function(e){
  var row = e.target && e.target.closest && e.target.closest(".ag-row"); if(!row || !row.querySelector("#accVer")) return;
  var now = Date.now(), d = MESSD = MESSD && now - MESSD.t0 < 3000 ? MESSD : {t0:now, n:0}; d.n++;
  if(d.n >= 5){ MESSD = null; if(MESS){ messOff(); toast("Messmodus aus", false); } else { messOn(); toast("Messmodus an", false); } }
}, true);
if(messWanted()) messOn();
