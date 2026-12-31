/* ---------- „Neue Story“ Runde 3 (Ferdinand 19.12.2026, Entwurf story-neu/runde3, Entscheidungen Memory story-neu-fotoauswahl):
   Schritt 1 Fotoraster: Reiter „Kamera · Mediathek“ (Kamera-Kachel oben links, Mediathek-Kachel, darunter deine Fotos aus der App,
     Sortierung Zuletzt · Nach Tagen · Nach Tagen und Orten) und „Aus meinen Reisen“ (Reise wählen, Tageskapseln seitlich wischen).
     Web kennt kein Mediathek-Raster des iPhones: Kamera und Mediathek öffnen die Systemauswahl von iOS; Safari entfernt oft die Ortsdaten.
   Keine Mehrfachauswahl: ein Tipp aufs Foto macht es groß (Schritt 2: Vorschau wie bei Freunden, Ort, Unterschrift, Personen, Sichtbarkeit, „Teilen“ unten).
   Schritt 3 Vollbild (stFs): Foto füllt den Bildschirm, Textfelder (3 Stile, Ausrichtung, Farben + Pipette) und Sticker frei platzierbar,
     ein Finger verschiebt, zwei Finger drehen/vergrößern, zum Löschen auf den Papierkorb ziehen. „Fertig“ rechnet das Bild zusammen (SNOUT). ---------- */
IC.lib = "<rect x=\"3\" y=\"4\" width=\"14\" height=\"12\" rx=\"2\"/><circle cx=\"7.5\" cy=\"8.5\" r=\"1.4\"/><path d=\"M3.5 14.5l4.2-3.8 3 2.6 2.3-2 3.5 3\"/>";
IC.expand = "<path d=\"M12 3.5h4.5V8M8 16.5H3.5V12M16.5 3.5l-5 5M3.5 16.5l5-5\"/>";
IC.pipette = "<path d=\"M13.6 3.4a2 2 0 0 1 2.9 2.9l-1.8 1.8.9.9-1.4 1.4-4-4 1.4-1.4.9.9z\"/><path d=\"M10.6 7.6l-6.1 6.1-.9 2.7 2.7-.9 6.1-6.1\"/>";
IC.alc = "<path d=\"M4 5h12M6.5 10h7M4 15h12\"/>";
IC.all = "<path d=\"M4 5h12M4 10h7M4 15h12\"/>";
IC.alr = "<path d=\"M4 5h12M9 10h7M4 15h12\"/>";
var SNSORT = [["z", "Zuletzt", "Neueste zuerst"], ["d", "Nach Tagen", "Reisetage, danach ältere Fotos"], ["do", "Nach Tagen und Orten", "Zusätzlich der Ortsname im Foto"]];
var SFCOL = ["#FFFFFF", "#1C1C1E", "#4F74B3", "#E08A84", "#7FB58F", "#E3A35C"];
var SFFX = null;   // laufende Geste im Vollbild
// Aufnahmezeit eines App-Fotos aus seiner Kennung (uid("ph") = "ph" + Date.now() zur Basis 36); 0 = unbekannt
function snPhTime(ph){ var m = /^ph([0-9a-z]{8})/.exec(String(ph||"")); if(!m) return 0; var t = parseInt(m[1], 36); return t > 1.5e12 && t < 2.2e12 ? t : 0; }
// Tag eines Fotos in seiner Reise: Ort im Tagesplan, sonst Aufnahmezeit im Reisezeitraum
function snPhDay(t, x){ if(!t) return ""; var p = (t.places||{})[x.p], root = p && p.of ? p.of : x.p, o = t.order || {}, ks = Object.keys(o);
  for(var i = 0; i < ks.length; i++){ var L = o[ks[i]] || []; if(L.indexOf(x.p) > -1 || L.indexOf(root) > -1) return ks[i]; }
  var ms = snPhTime(x.ph); if(!ms || !t.start || !t.end) return ""; var k = dKey(new Date(ms)); return k >= t.start && k <= t.end ? k : ""; }
function snDayIdx(t, k){ var a = parseD(t && t.start), b = parseD(k); return a && b ? Math.round((b - a)/864e5) : 0; }
function snDayCol(i){ return "var(--c"+((Math.max(0, i)%7)+1)+")"; }
function snDayLbl(k){ var d = parseD(k); return d ? WD[d.getUTCDay()]+" "+d.getUTCDate()+"." : ""; }
function snDayLong(k){ var d = parseD(k); return d ? WD[d.getUTCDay()]+" "+d.getUTCDate()+". "+MON[d.getUTCMonth()].slice(0, 3) : ""; }
function snRel(k){ var td = todayKey(); if(k===td) return "Heute"; var d = parseD(td); if(d && k===new Date(d.getTime() - 864e5).toISOString().slice(0, 10)) return "Gestern"; return snDayLbl(k); }
// alle eigenen Fotos mit Zeit und Tag
function snPhotos(){ var A = hlAll(); A.forEach(function(x, i){ var t = S.trips[x.t]; x.ms = snPhTime(x.ph); x.dk = snPhDay(t, x); x.o = i; }); return A; }
// Reise für „Nach Tagen“ und „Aus meinen Reisen“: laufende Reise (die gewählte zuerst), sonst die zuletzt begonnene mit Fotos
function snRunning(t){ var td = todayKey(); return !!(t && t.start && t.end && t.start <= td && td <= t.end); }
function snTripDefault(A){ var ids = [], seen = {}; A.forEach(function(x){ if(!seen[x.t]){ seen[x.t] = 1; ids.push(x.t); } });
  var run = ids.filter(function(id){ return snRunning(S.trips[id]); }); return run.indexOf(S.cur) > -1 ? S.cur : run[0] || ids[0] || ""; }
function snTile(x, lbl){ return "<button type=\"button\" class=\"sn-ph\" data-act=\"stphpick\" data-k=\""+esc(hlKey(x))+"\" aria-label=\""+esc(x.n)+"\"><img data-cvth=\""+esc(x.ph)+"\" alt=\"\">"+(lbl ? "<small>"+esc(x.n)+"</small>" : "")+"</button>"; }
function snSec(t, k, n){ var i = snDayIdx(t, k), D = parseD(k), o = t && (t.orte||[]).filter(function(z){ return z && (!z.from || z.from <= k) && (!z.to || k <= z.to); })[0];
  return "<div class=\"sn-sec\"><i style=\"background:"+snDayCol(i)+"\">"+(i+1)+"</i><b>"+esc(snRel(k))+"</b><small>Tag "+(i+1)+(o && o.n ? " · "+esc(o.n) : t && t.name ? " · "+esc(t.name) : "")+"</small>"+(n ? "<em>"+n+(n===1 ? " Foto" : " Fotos")+"</em>" : "")+"</div>"; }
// Reiter „Kamera · Mediathek“
function snCamHTML(U){
  var A = snPhotos(), so = U.so || "z", h = "", tiles = "<button type=\"button\" class=\"sn-ph sn-cam\" data-act=\"stcam\" aria-label=\"Foto aufnehmen\">"+ic("camera")+"<span>Kamera</span></button>"+
    "<button type=\"button\" class=\"sn-ph sn-cam\" data-act=\"stpick\" aria-label=\"Foto aus der Mediathek wählen\">"+ic("lib")+"<span>Mediathek</span></button>";
  var cur = SNSORT.filter(function(s){ return s[0]===so; })[0] || SNSORT[0];
  h += "<div class=\"sn-bar\"><b>Deine Fotos</b><small>"+A.length+(A.length===1 ? " Foto" : " Fotos")+"</small><button type=\"button\" class=\"sn-sort\" data-act=\"stsort\" aria-haspopup=\"menu\">"+ic("sort")+"<span>"+cur[1]+"</span>"+ic("chev")+"</button></div>";
  if(so==="z"){ var Z = A.slice().sort(function(a, b){ return (b.ms - a.ms) || (a.o - b.o); });
    h += "<div class=\"sn-g\">"+tiles+Z.map(function(x){ return snTile(x, false); }).join("")+"</div>"; }
  else { var tid = snTripDefault(A), t = S.trips[tid], by = {}, rest = [];
    A.forEach(function(x){ if(x.t===tid && x.dk) (by[x.dk] = by[x.dk] || []).push(x); else rest.push(x); });
    var ks = Object.keys(by).sort().reverse(), first = true;
    ks.forEach(function(k){ var L = by[k].sort(function(a, b){ return (b.ms - a.ms) || (a.o - b.o); });
      h += snSec(t, k, 0)+"<div class=\"sn-g\">"+(first ? tiles : "")+L.map(function(x){ return snTile(x, so==="do"); }).join("")+"</div>"; first = false; });
    if(first) h += "<div class=\"sn-g\">"+tiles+"</div>";
    if(rest.length){ rest.sort(function(a, b){ return (b.ms - a.ms) || (a.o - b.o); }); h += "<div class=\"sn-sec sn-old\"><b>Ältere Fotos</b><small>"+(t ? "nicht von dieser Reise" : "")+"</small></div><div class=\"sn-g\">"+rest.map(function(x){ return snTile(x, so==="do"); }).join("")+"</div>"; }
  }
  if(!A.length) h += "<p class=\"note sn-hint\">Fotos aus deinen Reisen erscheinen hier. Mit Kamera oder Mediathek wählst du ein Foto vom iPhone.</p>";
  return h; }
// Reiter „Aus meinen Reisen“: Reise wählen, Tageskapseln
function snTripHTML(U){
  var A = snPhotos(); if(!A.length) return "<p class=\"note hl-empty\">"+emIc("camera")+"Noch keine Fotos in deinen Reisen.</p>";
  var ids = []; A.forEach(function(x){ if(ids.indexOf(x.t) < 0) ids.push(x.t); });
  if(!U.trip || ids.indexOf(U.trip) < 0){ U.trip = snTripDefault(A); U.day = ""; }
  var t = S.trips[U.trip] || {}, P = A.filter(function(x){ return x.t===U.trip; }), by = {}, none = [];
  P.forEach(function(x){ if(x.dk) (by[x.dk] = by[x.dk] || []).push(x); else none.push(x); });
  var ks = Object.keys(by).sort().reverse(); if(U.day && !by[U.day]) U.day = "";
  var h = "<div class=\"sn-trow\"><button type=\"button\" class=\"sn-trip\" data-act=\"sttripsel\" aria-haspopup=\"menu\"><b>"+esc(t.name || "Reise")+"</b>"+ic("chev")+"</button><small>"+(snRunning(t) ? "Laufende Reise · " : "")+esc(rangeLabel(t.start, t.end) || "")+"</small></div>";
  if(ks.length){ h += "<div class=\"sn-days\" role=\"tablist\" aria-label=\"Tag\"><button type=\"button\" role=\"tab\" class=\"sn-day"+(U.day ? "" : " on")+"\" aria-selected=\""+!U.day+"\" data-act=\"stday\" data-v=\"\"><span>Alle Tage</span></button>"+
    ks.map(function(k){ var i = snDayIdx(t, k), on = U.day===k; return "<button type=\"button\" role=\"tab\" class=\"sn-day"+(on ? " on" : "")+"\" aria-selected=\""+on+"\" data-act=\"stday\" data-v=\""+k+"\"><i style=\"background:"+snDayCol(i)+"\">"+(i+1)+"</i><span>"+esc(snDayLbl(k))+"</span></button>"; }).join("")+"</div>"; }
  var sec = function(k){ var L = by[k].slice().sort(function(a, b){ return (b.ms - a.ms) || (a.o - b.o); }), i = snDayIdx(t, k);
    return "<div class=\"sn-sec\"><i style=\"background:"+snDayCol(i)+"\">"+(i+1)+"</i><b>Tag "+(i+1)+"</b><small>"+esc(snDayLong(k))+"</small><em>"+L.length+(L.length===1 ? " Foto" : " Fotos")+"</em></div><div class=\"sn-g\">"+L.map(function(x){ return snTile(x, true); }).join("")+"</div>"; };
  if(U.day){ h += sec(U.day)+"<p class=\"note sn-all\">Alle "+by[U.day].length+(by[U.day].length===1 ? " Foto" : " Fotos")+" von Tag "+(snDayIdx(t, U.day)+1)+"</p>"; }
  else { ks.forEach(function(k){ h += sec(k); }); if(none.length) h += "<div class=\"sn-sec sn-old\"><b>Ohne Tag</b><small>nicht im Tagesplan</small></div><div class=\"sn-g\">"+none.map(function(x){ return snTile(x, true); }).join("")+"</div>"; }
  return h; }
function snSortMenu(){ var so = (STED && STED.so) || "z";
  return SNSORT.map(function(s){ var on = s[0]===so; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"stsortset\" data-v=\""+s[0]+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+s[1]+"</b><small>"+s[2]+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""); }
function snTripMenu(){ var A = snPhotos(), ids = []; A.forEach(function(x){ if(ids.indexOf(x.t) < 0) ids.push(x.t); });
  return ids.map(function(id){ var t = S.trips[id] || {}, on = STED && STED.trip===id; return "<button type=\"button\" role=\"menuitemradio\" data-act=\"sttripset\" data-v=\""+esc(id)+"\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+esc(t.name || "Reise")+"</b><small>"+esc(rangeLabel(t.start, t.end) || "")+"</small></span>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join(""); }
// Foto vom iPhone: Ort aus den Metadaten, wenn ein eigener Ort in der Nähe liegt (≤ 150 m)
function snMetaPlace(f){ if(typeof photoMeta!=="function") return; photoMeta(f).then(function(m){ if(!STED || STED.pl || !m || !m.gps) return;
  var best = null, bd = 151; stPlaces("").forEach(function(p){ var d = dist(m.gps, p); if(d < bd){ bd = d; best = p; } }); if(best && STED && !STED.pl){ STED.pl = best; stRender(); } }, function(){}); }
// Schritt 2: Vorschau + Einstellungen
function snPrevHTML(U){
  var nm = (PROF && PROF.name) || "Du", src = U.out || U.img;
  return "<div class=\"st-prev sn-prev\" data-act=\"stfs\" role=\"button\" tabindex=\"0\" aria-label=\"Vollbild öffnen\"><img src=\""+imgQ(src)+"\" alt=\"Vorschau\">"+
    "<div class=\"sn-pv-top\"><span class=\"sn-pv-av\">"+avHTML("st-av")+"</span><b>"+esc(nm)+"</b><small>jetzt</small></div>"+
    "<span class=\"sn-fsb\" aria-hidden=\"true\">"+ic("expand")+"</span>"+
    "<div class=\"sn-pc\">"+(U.pl ? "<span class=\"sn-pl\">"+ic("pin")+"<b>"+esc(U.pl.n)+"</b></span>" : "")+(U.tx ? "<span class=\"st-ptx\">"+esc(U.tx)+"</span>" : "")+"</div></div>"+
    "<p class=\"sn-pvh\">So sehen es deine Freunde · Tippen für Vollbild</p>"; }
function snSetHTML(U){
  var me = acct.user && acct.user.uid, tgn = (U.tg || []).length;
  var vis = U.lv==="g" ? ((FG||[]).filter(function(g){ return g.id===U.g; })[0]||{}).n || "Gruppe" : U.lv==="a" ? "Freunde + Abonnenten" : "Freunde";
  var row = function(act, icn, t, v, open){ return "<button type=\"button\" class=\"sn-row\" data-act=\""+act+"\""+(open===undefined ? "" : " aria-expanded=\""+open+"\"")+"><span class=\"sn-ri\">"+ic(icn)+"</span><span class=\"sn-rt\">"+t+"</span><small>"+esc(v)+"</small>"+ic("chev")+"</button>"; };
  var h = "<div class=\"ag-grp hl-isl st-isl sn-isl\">"+row("stplopen", "pin", "Ort anheften", U.pl ? U.pl.n : "Optional", !!U.plOpen);
  if(U.plOpen) h += "<div class=\"st-plbox\"><input id=\"stPlQ\" type=\"search\" autocomplete=\"off\" placeholder=\"Ort aus deinen Reisen suchen\" value=\""+esc(U.plq)+"\" aria-label=\"Ort suchen\"><div id=\"stPlRes\">"+stPlResHTML()+"</div></div>";
  h += "<button type=\"button\" class=\"sn-row\" data-act=\"sttxopen\" aria-expanded=\""+!!U.txOpen+"\"><span class=\"sn-ri sn-aa\">Aa</span><span class=\"sn-rt\">Unterschrift</span><small id=\"stTxV\">"+esc(U.tx || "Optional")+"</small>"+ic("chev")+"</button>";
  if(U.txOpen) h += "<label class=\"hl-fld st-txf\"><textarea id=\"stTx\" rows=\"1\" maxlength=\"200\" placeholder=\"Steht unten links unter dem Ort\" aria-label=\"Unterschrift\">"+esc(U.tx||"")+"</textarea></label>";
  h += "<button type=\"button\" class=\"sn-row\" data-act=\"tgpick\" data-k=\"n\" data-a=\"\" data-b=\"\"><span class=\"sn-ri\">"+ic("tag")+"</span><span class=\"sn-rt\">Personen markieren</span><small>"+(tgn ? esc((U.tg || []).map(function(u){ return u===me ? "Du" : chName(u) || "Jemand"; }).join(", ")) : "Optional")+"</small>"+ic("chev")+"</button>";
  h += row("stvisopen", "friends", "Sichtbar für", vis, !!U.visOpen);
  if(U.visOpen) h += "<div class=\"st-vopts\" role=\"radiogroup\" aria-label=\"Wer sieht die Story\">"+
    "<button type=\"button\" role=\"radio\" class=\"hl-chip"+(U.lv==="f" ? " on" : "")+"\" aria-checked=\""+(U.lv==="f")+"\" data-act=\"stlv\" data-v=\"f\"><span>Freunde</span></button>"+
    (stCreator() ? "<button type=\"button\" role=\"radio\" class=\"hl-chip"+(U.lv==="a" ? " on" : "")+"\" aria-checked=\""+(U.lv==="a")+"\" data-act=\"stlv\" data-v=\"a\"><span>Freunde + Abonnenten</span></button>" : "")+
    (Array.isArray(FG) ? FG : []).filter(function(g){ return g.m && g.m.length; }).map(function(g){ var on = U.lv==="g" && U.g===g.id; return "<button type=\"button\" role=\"radio\" class=\"hl-chip"+(on ? " on" : "")+"\" aria-checked=\""+on+"\" data-act=\"stlv\" data-v=\"g\" data-g=\""+esc(g.id)+"\"><span>"+esc(g.n)+"</span></button>"; }).join("")+"</div>";
  h += "</div><div class=\"ag-grp hl-isl st-isl sn-isl\"><button type=\"button\" class=\"hl-row1 an-r\" data-act=\"stfw\" aria-pressed=\""+(U.fw!==false)+"\"><span class=\"hl-ri\">"+ic("share")+"</span><span class=\"hl-rt\">Freunde dürfen teilen<small>In ihrer eigenen Story zeigen</small></span>"+anTgl(U.fw!==false)+"</button>"+
    "<div class=\"hl-row1\"><span class=\"hl-ri\">"+ic("clock")+"</span><span class=\"hl-rt\">Sichtbar "+stDur()+" h<small>Danach nur in deinem Archiv · Dauer in Konto › Privatsphäre</small></span></div></div>";
  return h; }

/* ---------- Vollbild mit Bearbeitung ----------
   Werkzeuge rechts: Text · Sticker · Ausschnitt · Licht · Zeichnen · Unscharf. Das Foto liegt auf einer Zeichenfläche (.sf-cv),
   Textfelder/Sticker als Elemente darüber. Alle Lagen in Bruchteilen des Vollbilds (x/W, y/H), damit „Fertig“ sie auf 1080 × 1920 überträgt. */
IC.crop = "<path d=\"M5.5 2.5v12h12\"/><path d=\"M2.5 5.5h12v12\"/>";
IC.flip = "<path d=\"M10 3v14\"/><path d=\"M7.5 6L3 14h4.5z\"/><path d=\"M12.5 6l4.5 8h-4.5z\"/>";
IC.undo = "<path d=\"M7.5 5.5L4 9l3.5 3.5\"/><path d=\"M4.5 9H12a4 4 0 0 1 0 8h-2\"/>";
IC.blur = "<circle cx=\"10\" cy=\"10\" r=\"6.5\" stroke-dasharray=\"2 2.2\"/><circle cx=\"10\" cy=\"10\" r=\"2.5\"/>";
var SFFLT = [["", "Original", {}], ["hell", "Hell", {br:.1, ct:-.05}], ["warm", "Warm", {wm:.3, ct:.05}], ["kuehl", "Kühl", {wm:-.3}], ["sw", "S/W", {sa:-1, ct:.1}], ["blass", "Verblasst", {ct:-.25, br:.06, sa:-.35}]];
var SFW = [3, 7, 14];   // Stiftstärken (px im Vollbild)
var SFSRC = null;       // Foto als Zeichenfläche: {src, base, small, a (angepasst), key, top, bot}
function sfEl(){ var el = $("stFs"); if(!el){ el = document.createElement("div"); el.id = "stFs"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Story bearbeiten"); el.hidden = true; document.body.appendChild(el); } return el; }
function sfEdNew(){ return {items:[], bg:{z:1, px:0, py:0, q:0, fl:false, fit:""}, adj:{br:0, ct:0, wm:0}, flt:"", ln:[]}; }
function sfEdFix(ed){ var n = sfEdNew(); ed = ed || n; Object.keys(n).forEach(function(k){ if(ed[k]===undefined) ed[k] = n[k]; }); return ed; }
// Foto laden, verkleinern (max. 1440 bzw. 640 px), Anpassungen anwenden
function sfSrc(src){ if(SFSRC && SFSRC.src===src && SFSRC.base) return Promise.resolve(SFSRC);
  return new Promise(function(res){ var im = new Image(); im.onload = function(){ var mk = function(m){ var k = Math.min(1, m/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas"); c.width = Math.max(1, Math.round(im.naturalWidth*k)); c.height = Math.max(1, Math.round(im.naturalHeight*k)); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); return c; };
      SFSRC = {src:src, base:mk(1440), small:mk(640), a:null, key:""}; res(SFSRC); }; im.onerror = function(){ res(null); }; im.src = src; }); }
function sfAdjOf(ed){ var f = (SFFLT.filter(function(x){ return x[0]===(ed.flt||""); })[0] || SFFLT[0])[2], a = ed.adj || {};
  return {br:(f.br||0) + (a.br||0), ct:(f.ct||0) + (a.ct||0), wm:(f.wm||0) + (a.wm||0), sa:f.sa||0}; }
function sfAdjust(ed, small){ var S0 = SFSRC; if(!S0) return null; var A = sfAdjOf(ed), key = JSON.stringify(A)+(small ? "s" : "b");
  if(S0.a && S0.key===key) return S0.a; var src = small ? S0.small : S0.base;
  var c = document.createElement("canvas"); c.width = src.width; c.height = src.height; var g = c.getContext("2d"); g.drawImage(src, 0, 0);
  if(A.br || A.ct || A.wm || A.sa){ var D = g.getImageData(0, 0, c.width, c.height), d = D.data, f = 1 + A.ct, b = A.br*80, w = A.wm*28, s = 1 + A.sa;
    for(var i = 0; i < d.length; i += 4){ var r = (d[i] - 128)*f + 128 + b + w, gg = (d[i+1] - 128)*f + 128 + b + w*.2, bb = (d[i+2] - 128)*f + 128 + b - w;
      if(s!==1){ var l = .299*r + .587*gg + .114*bb; r = l + (r - l)*s; gg = l + (gg - l)*s; bb = l + (bb - l)*s; } d[i] = r; d[i+1] = gg; d[i+2] = bb; }
    g.putImageData(D, 0, 0); }
  // Farbverlauf-Rand: mittlere Farbe oben und unten
  var avg = function(y0){ var h = Math.max(1, Math.round(c.height*.12)), D2 = g.getImageData(0, y0 ? c.height - h : 0, c.width, h).data, r = 0, gg = 0, bb = 0, n = 0; for(var i = 0; i < D2.length; i += 16){ r += D2[i]; gg += D2[i+1]; bb += D2[i+2]; n++; } return "rgb("+Math.round(r/n*.85)+","+Math.round(gg/n*.85)+","+Math.round(bb/n*.85)+")"; };
  S0.top = avg(0); S0.bot = avg(1); S0.a = c; S0.key = key; return c; }
function sfLand(ed, src){ var q = (ed.bg.q||0)%2; return q ? src.height > src.width : src.width > src.height; }
// Szene ohne Textfelder: Farbverlauf, Foto (Ausschnitt, Drehen, Spiegeln, Licht), Unscharf, Zeichnen. Vollbild W × H → Fläche CW × CH (cover, mittig)
function sfScene(g, ed, W, H, CW, CH){ var src = SFSRC && (SFSRC.a || sfAdjust(ed)); if(!src) return;
  var kk = Math.min(CW/W, CH/H), ox = (CW - W*kk)/2, oy = (CH - H*kk)/2, bg = ed.bg, gr = g.createLinearGradient(0, 0, 0, CH);
  gr.addColorStop(0, SFSRC.top || "#222"); gr.addColorStop(1, SFSRC.bot || "#111"); g.fillStyle = gr; g.fillRect(0, 0, CW, CH);
  g.save(); g.translate(ox, oy); g.scale(kk, kk);
  var iw = src.width, ih = src.height, q = bg.q||0, rw = q%2 ? ih : iw, rh = q%2 ? iw : ih, fit = bg.fit || (sfLand(ed, src) ? "contain" : "cover");
  var base = fit==="contain" ? Math.min(W/rw, H/rh) : Math.max(W/rw, H/rh), s = base*(bg.z||1);
  var photo = function(gc){ gc.save(); gc.translate(W/2 + (bg.px||0)*W, H/2 + (bg.py||0)*H); gc.rotate(q*Math.PI/2); gc.scale(bg.fl ? -s : s, s); gc.drawImage(src, -iw/2, -ih/2, iw, ih); gc.restore(); };
  photo(g); g.restore();
  var L = ed.ln || [], blur = L.filter(function(x){ return x.m==="b"; }), pen = L.filter(function(x){ return x.m!=="b"; });
  var path = function(gc, x){ gc.beginPath(); x.p.forEach(function(p, i){ var X = p[0]*W, Y = p[1]*H; if(i) gc.lineTo(X, Y); else gc.moveTo(X, Y); }); if(x.p.length===1) gc.lineTo(x.p[0][0]*W + .1, x.p[0][1]*H); };
  if(blur.length){ var sm = document.createElement("canvas"), k2 = 1/22; sm.width = Math.max(1, Math.round(CW*k2)); sm.height = Math.max(1, Math.round(CH*k2)); var sg = sm.getContext("2d"); sg.imageSmoothingQuality = "low"; sg.drawImage(g.canvas, 0, 0, sm.width, sm.height);
    var mk = document.createElement("canvas"); mk.width = CW; mk.height = CH; var mg = mk.getContext("2d"); mg.save(); mg.translate(ox, oy); mg.scale(kk, kk); mg.lineCap = mg.lineJoin = "round"; mg.strokeStyle = "#fff";
    blur.forEach(function(x){ mg.lineWidth = x.w; path(mg, x); mg.stroke(); }); mg.restore(); mg.globalCompositeOperation = "source-in"; mg.imageSmoothingEnabled = true; mg.drawImage(sm, 0, 0, CW, CH); g.drawImage(mk, 0, 0); }
  if(pen.length){ g.save(); g.translate(ox, oy); g.scale(kk, kk); g.lineCap = g.lineJoin = "round"; pen.forEach(function(x){ g.strokeStyle = x.c; g.lineWidth = x.w; path(g, x); g.stroke(); }); g.restore(); } }
function sfEdited(ed, src){ if(!ed) return false; var b = ed.bg || {};
  return !!((ed.items||[]).length || (ed.ln||[]).length || ed.flt || (ed.adj && (ed.adj.br || ed.adj.ct || ed.adj.wm)) || b.z!==1 || b.px || b.py || b.q || b.fl || b.fit || (src && sfLand(ed, src))); }
function sfPaint(){ var U = STED, el = $("stFs"), cv = el && el.querySelector(".sf-cv"); if(!U || !U.fs || !cv || !SFSRC) return;
  var W = el.clientWidth, H = el.clientHeight, r = Math.min(2, window.devicePixelRatio || 1); if(cv.width!==Math.round(W*r)){ cv.width = Math.round(W*r); cv.height = Math.round(H*r); }
  sfScene(cv.getContext("2d"), U.ed, W, H, cv.width, cv.height); }
var SFRAF = 0;
function sfPaintSoon(){ if(SFRAF) return; SFRAF = requestAnimationFrame(function(){ SFRAF = 0; sfPaint(); }); }
function sfHist(){ var F = STED && STED.fs; if(!F) return; F.hist.push(JSON.stringify(STED.ed)); if(F.hist.length > 40) F.hist.shift(); }
function sfOpen(){ var U = STED; if(!U || !U.img) return; U.ed = sfEdFix(U.ed);
  U.fs = {snap:JSON.stringify(U.ed), sel:-1, edit:-1, pip:false, stk:false, hint:false, mode:"", hist:[], pw:1, pc:"#FFFFFF"};
  sfSrc(U.img).then(function(){ if(!STED || !STED.fs) return; SFSRC.a = null; sfAdjust(STED.ed); sfRender(true); }); }
function sfClose(keep){ var U = STED, el = $("stFs"); if(U && U.fs){ if(!keep) U.ed = JSON.parse(U.fs.snap); U.fs = null; } SFFX = null; if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("on"); } }
function sfItemHTML(it, i, sel){
  var tf = "translate(-50%,-50%) rotate("+(it.r||0)+"rad) scale("+(it.s||1)+")", pos = "left:"+(it.x*100)+"%;top:"+(it.y*100)+"%;transform:"+tf;
  if(it.k==="s") return "<div class=\"sf-it sf-stk"+(sel ? " sel" : "")+"\" data-i=\""+i+"\" style=\""+pos+"\"><span>"+ic(it.ic || "pin")+"<b>"+esc(it.tx)+"</b></span></div>";
  return "<div class=\"sf-it sf-tx sfs"+(it.st||0)+" sfa-"+(it.al||"c")+(sel ? " sel" : "")+"\" data-i=\""+i+"\" style=\""+pos+";--sfc:"+(it.col||"#fff")+";--sfk:"+sfContra(it.col)+"\"><span>"+esc(it.tx).replace(/\n/g, "<br>")+"</span>"+(sel ? "<i class=\"sf-k k1\"></i><i class=\"sf-k k2\"></i><i class=\"sf-k k3\"></i><i class=\"sf-k k4\"></i>" : "")+"</div>"; }
function sfContra(c){ var m = /^#?([0-9a-f]{6})$/i.exec(c||"#fff"); if(!m) return "#000"; var n = parseInt(m[1], 16), l = (0.299*(n>>16) + 0.587*((n>>8)&255) + 0.114*(n&255))/255; return l > .6 ? "rgba(0,0,0,.85)" : "#fff"; }
function sfColRow(cur, act){ cur = (cur||"#FFFFFF").toUpperCase(); var F = STED.fs;
  return "<div class=\"sf-bar\"><button type=\"button\" class=\"sf-pip"+(F.pip ? " on" : "")+"\" data-act=\"sfpip\" aria-pressed=\""+!!F.pip+"\" aria-label=\"Pipette: Farbe aus dem Foto\">"+ic("pipette")+"</button>"+
    SFCOL.map(function(c){ var on = cur===c; return "<button type=\"button\" class=\"sf-col"+(on ? " on" : "")+"\" data-act=\""+act+"\" data-v=\""+c+"\" style=\"--c:"+c+"\" aria-pressed=\""+on+"\" aria-label=\"Farbe\"></button>"; }).join("")+
    (SFCOL.indexOf(cur) < 0 ? "<button type=\"button\" class=\"sf-col on\" style=\"--c:"+cur+"\" aria-pressed=\"true\" aria-label=\"Farbe aus dem Foto\"></button>" : "")+"</div>"; }
var SFMODES = [["crop", "crop", "Ausschnitt"], ["light", "sun", "Licht"], ["draw", "edit", "Zeichnen"], ["blur", "blur", "Unscharf"]];
function sfRender(first){
  var U = STED, F = U && U.fs, el = sfEl(); if(!F){ sfClose(true); return; }
  var it = F.mode ? null : U.ed.items[F.sel], txt = it && it.k==="t", md = SFMODES.filter(function(m){ return m[0]===F.mode; })[0];
  var title = F.edit > -1 ? "Text" : md ? md[2] : F.stk ? "Sticker" : txt ? "Text" : it ? "Sticker" : "Bearbeiten";
  var h = "<div class=\"sf-stage\"><canvas class=\"sf-cv\" aria-hidden=\"true\"></canvas><div class=\"sf-items\">"+U.ed.items.map(function(x, i){ return i===F.edit ? "" : sfItemHTML(x, i, i===F.sel && !F.mode); }).join("")+"</div>"+
    "<div class=\"sf-pc\">"+(U.pl ? "<span class=\"sn-pl\">"+ic("pin")+"<b>"+esc(U.pl.n)+"</b></span>" : "")+(U.tx ? "<span class=\"sf-cap\">"+esc(U.tx)+"</span>" : "")+"</div></div>"+
    "<div class=\"sf-top\"><span class=\"sf-tl\"><button type=\"button\" class=\"sf-b\" data-act=\"sfx\" aria-label=\""+(F.edit > -1 ? "Text fertig" : "Verwerfen")+"\">"+ic("close")+"</button>"+(F.hist.length && F.edit < 0 ? "<button type=\"button\" class=\"sf-b\" data-act=\"sfundo\" aria-label=\"Rückgängig\">"+ic("undo")+"</button>" : "")+"</span><b>"+title+"</b><button type=\"button\" class=\"sf-ok\" data-act=\"sfok\">Fertig</button></div>";
  if(txt || F.edit > -1){ var e = F.edit > -1 ? U.ed.items[F.edit] : it;
    h += "<div class=\"sf-bars\"><div class=\"sf-bar\">"+["Aa", "Aa", "Aa"].map(function(a, s){ var on = (e.st||0)===s; return "<button type=\"button\" class=\"sf-st sfs"+s+(on ? " on" : "")+"\" data-act=\"sfst\" data-v=\""+s+"\" aria-pressed=\""+on+"\" aria-label=\""+["Klar", "Serif kursiv", "Kontur"][s]+"\">"+a+"</button>"; }).join("")+
      "<i class=\"sf-sep\"></i><button type=\"button\" class=\"sf-st\" data-act=\"sfal\" aria-label=\"Ausrichtung: "+({l:"links", c:"mittig", r:"rechts"})[e.al||"c"]+"\">"+ic({l:"all", c:"alc", r:"alr"}[e.al||"c"])+"</button></div>"+sfColRow(e.col, "sfcol")+"</div>"; }
  if(F.mode==="draw") h += "<div class=\"sf-bars\"><div class=\"sf-bar\">"+SFW.map(function(w, i){ var on = F.pw===i; return "<button type=\"button\" class=\"sf-st sf-pw"+(on ? " on" : "")+"\" data-act=\"sfpw\" data-v=\""+i+"\" aria-pressed=\""+on+"\" aria-label=\""+["Fein", "Mittel", "Kräftig"][i]+"\"><i style=\"width:"+(w+3)+"px;height:"+(w+3)+"px\"></i></button>"; }).join("")+"</div>"+sfColRow(F.pc, "sfpc")+"</div>";
  if(F.edit < 0) h += "<div class=\"sf-tools\"><button type=\"button\" class=\"sf-tool"+(txt ? " on" : "")+"\" data-act=\"sfadd\"><span class=\"sf-aa\">Aa</span><small>Text</small></button>"+
    "<button type=\"button\" class=\"sf-tool"+(F.stk ? " on" : "")+"\" data-act=\"sfstk\">"+ic("sticker")+"<small>Sticker</small></button>"+
    SFMODES.map(function(m){ var on = F.mode===m[0]; return "<button type=\"button\" class=\"sf-tool"+(on ? " on" : "")+"\" data-act=\"sfmode\" data-v=\""+m[0]+"\" aria-pressed=\""+on+"\">"+ic(m[1])+"<small>"+m[2]+"</small></button>"; }).join("")+"</div>";
  if(F.stk) h += "<div class=\"sf-stkp\" role=\"menu\" aria-label=\"Sticker\">"+sfStickers().map(function(s, i){ return "<button type=\"button\" role=\"menuitem\" data-act=\"sfstkadd\" data-v=\""+i+"\">"+ic(s.ic)+"<span>"+esc(s.tx)+"</span></button>"; }).join("")+"</div>";
  if(F.mode==="crop"){ var fit = U.ed.bg.fit || (SFSRC && sfLand(U.ed, SFSRC.base) ? "contain" : "cover");
    h += "<div class=\"sf-panel\"><p>Ein Finger verschiebt, zwei Finger zoomen</p><div class=\"sf-row\"><button type=\"button\" data-act=\"sfrot\">"+ic("again")+"<span>Drehen</span></button><button type=\"button\" data-act=\"sfflip\""+(U.ed.bg.fl ? " class=\"on\"" : "")+">"+ic("flip")+"<span>Spiegeln</span></button>"+
      "<button type=\"button\" data-act=\"sffit\">"+ic("expand")+"<span>"+(fit==="contain" ? "Füllen" : "Ganzes Foto")+"</span></button><button type=\"button\" data-act=\"sfreset\">"+ic("sync")+"<span>Zurücksetzen</span></button></div></div>"; }
  if(F.mode==="light"){ var a = U.ed.adj;
    h += "<div class=\"sf-panel\"><div class=\"sf-flt\" role=\"radiogroup\" aria-label=\"Filter\">"+SFFLT.map(function(f){ var on = (U.ed.flt||"")===f[0]; return "<button type=\"button\" role=\"radio\" aria-checked=\""+on+"\" class=\""+(on ? "on" : "")+"\" data-act=\"sfflt\" data-v=\""+f[0]+"\">"+f[1]+"</button>"; }).join("")+"</div>"+
      [["br", "Helligkeit"], ["ct", "Kontrast"], ["wm", "Wärme"]].map(function(r){ return "<label class=\"sf-sl\"><span>"+r[1]+"</span><input type=\"range\" min=\"-100\" max=\"100\" step=\"1\" value=\""+Math.round((a[r[0]]||0)*100)+"\" data-k=\""+r[0]+"\" aria-label=\""+r[1]+"\"></label>"; }).join("")+"</div>"; }
  if(F.mode==="blur") h += "<div class=\"sf-panel\"><p>Mit dem Finger über Gesichter oder Kennzeichen malen, sie werden unscharf.</p></div>";
  if(F.edit > -1){ var ed = U.ed.items[F.edit]; h += "<div class=\"sf-edit\"><div class=\"sf-edbox sfs"+(ed.st||0)+" sfa-"+(ed.al||"c")+"\" style=\"--sfc:"+(ed.col||"#fff")+";--sfk:"+sfContra(ed.col)+"\"><textarea id=\"sfTa\" rows=\"1\" maxlength=\"120\" aria-label=\"Text auf dem Foto\" placeholder=\"Text …\">"+esc(ed.tx||"")+"</textarea></div></div>"; }
  h += "<div class=\"sf-trash\" aria-hidden=\"true\">"+ic("del")+"<span>Zum Löschen hierher ziehen</span></div>";
  if(F.hint) h += "<div class=\"sf-hint\">Zwei Finger: verschieben, drehen, vergrößern</div>";
  if(F.pip) h += "<div class=\"sf-hint sf-piph\">Tippe ins Foto, um die Farbe zu übernehmen</div>";
  el.innerHTML = h; el.classList.toggle("editing", F.edit > -1); el.setAttribute("data-mode", F.mode || "");
  if(first){ el.hidden = false; if(reduceMotion) el.classList.add("on"); else { void el.offsetWidth; requestAnimationFrame(function(){ el.classList.add("on"); }); } }
  sfPaint();
  var ta = $("sfTa"); if(ta){ var grow = function(){ ta.style.height = "auto"; ta.style.height = ta.scrollHeight+"px"; }; grow();
    ta.addEventListener("input", function(){ if(STED && STED.fs && STED.fs.edit > -1){ STED.ed.items[STED.fs.edit].tx = ta.value; grow(); } }); }
  // Knöpfe der Leisten nehmen dem Textfeld den Fokus nicht (Tastatur bleibt offen)
  el.querySelectorAll(".sf-bars button").forEach(function(b){ b.addEventListener("mousedown", function(e){ e.preventDefault(); }); });
  // Regler Licht: beim Ziehen kleines Bild (flüssig), beim Loslassen volle Größe
  el.querySelectorAll(".sf-sl input").forEach(function(r){ var k = r.getAttribute("data-k"), started = false;
    r.addEventListener("input", function(){ if(!STED || !STED.fs) return; if(!started){ started = true; sfHist(); } STED.ed.adj[k] = (+r.value)/100; SFSRC.a = null; sfAdjust(STED.ed, true); sfPaintSoon(); });
    r.addEventListener("change", function(){ started = false; if(!STED || !STED.fs) return; SFSRC.a = null; sfAdjust(STED.ed); sfPaintSoon(); var u = el.querySelector("[data-act=sfundo]"); if(!u) sfRender(); }); });
  sfBind(el); }
function sfStickers(){ var U = STED, L = [], now = new Date();
  if(U && U.pl) L.push({ic:"pin", tx:U.pl.n});
  var t = U && U.src && S.trips[U.src.t], dk = U && U.src && t ? snPhDay(t, U.src) : "";
  if(dk){ L.push({ic:"cal", tx:"Tag "+(snDayIdx(t, dk)+1)+(t.name ? " · "+t.name : "")}); } else if(t && t.name) L.push({ic:"trip", tx:t.name});
  L.push({ic:"clock", tx:String(now.getHours()).padStart(2, "0")+":"+String(now.getMinutes()).padStart(2, "0")});
  (U && U.tg || []).forEach(function(u){ if(acct.user && u!==acct.user.uid) L.push({ic:"user", tx:atn(chName(u) || "Jemand"), u:u}); });
  return L; }
function sfNewText(){ var U = STED, F = U && U.fs; if(!F) return; sfEditEnd(); sfHist();
  U.ed.items.push({k:"t", tx:"", st:0, al:"c", col:"#FFFFFF", x:.5, y:.42, s:1, r:0}); F.sel = U.ed.items.length - 1; F.edit = F.sel; F.stk = false; F.pip = false; F.mode = ""; sfRender();
  var ta = $("sfTa"); if(ta) ta.focus(); }
function sfEditEnd(){ var U = STED, F = U && U.fs; if(!F || F.edit < 0) return; var it = U.ed.items[F.edit], ta = $("sfTa"); if(ta) it.tx = ta.value; if(ta) ta.blur();
  it.tx = String(it.tx||"").replace(/\s+$/, ""); if(!it.tx){ U.ed.items.splice(F.edit, 1); F.sel = -1; } else { F.sel = F.edit; if(!F.hinted){ F.hinted = true; F.hint = true; setTimeout(function(){ if(STED && STED.fs){ STED.fs.hint = false; var hh = document.querySelector("#stFs .sf-hint:not(.sf-piph)"); if(hh) hh.remove(); } }, 2600); } }
  F.edit = -1; }
// Pipette: Farbe der Zeichenfläche an der Stelle
function sfSample(px, py){ var el = $("stFs"), cv = el && el.querySelector(".sf-cv"); if(!cv) return null; var r = cv.width/el.clientWidth;
  try { var d = cv.getContext("2d").getImageData(Math.max(0, Math.min(cv.width - 1, Math.round(px*r))), Math.max(0, Math.min(cv.height - 1, Math.round(py*r))), 1, 1).data;
    return "#"+[d[0], d[1], d[2]].map(function(v){ return ("0"+v.toString(16)).slice(-2); }).join("").toUpperCase(); } catch(e){ return null; } }
function sfBind(el){
  var stage = el.querySelector(".sf-stage"); if(!stage || stage.__b) return; stage.__b = 1;
  var P = {}, pid = function(e){ return e.pointerId; };
  stage.addEventListener("pointerdown", function(e){ var U = STED, F = U && U.fs; if(!F) return; e.preventDefault();
    if(F.edit > -1){ sfEditEnd(); sfRender(); return; }
    var r0 = el.getBoundingClientRect(), W = el.clientWidth, H = el.clientHeight;
    if(F.pip){ var c = sfSample(e.clientX - r0.left, e.clientY - r0.top); if(c){ sfHist(); if(F.mode==="draw") F.pc = c; else { var it0 = U.ed.items[F.sel]; if(it0) it0.col = c; } } F.pip = false; sfRender(); return; }
    if(F.stk){ F.stk = false; sfRender(); return; }
    P[pid(e)] = {x:e.clientX, y:e.clientY}; try { stage.setPointerCapture(e.pointerId); } catch(x){}
    var ids = Object.keys(P);
    if(F.mode==="draw" || F.mode==="blur"){ if(ids.length===1){ sfHist(); var ln = {m:F.mode==="blur" ? "b" : "p", c:F.pc, w:F.mode==="blur" ? 30 : SFW[F.pw], p:[[(e.clientX - r0.left)/W, (e.clientY - r0.top)/H]]}; U.ed.ln.push(ln); SFFX = {ln:ln}; sfPaintSoon(); } return; }
    if(F.mode==="crop"){ var b0 = Object.assign({}, U.ed.bg);
      if(ids.length===1) SFFX = {crop:true, x0:e.clientX, y0:e.clientY, b0:b0, h:false};
      else if(ids.length===2){ var a1 = P[ids[0]], b1 = P[ids[1]]; SFFX = {crop:true, two:true, d0:Math.hypot(b1.x - a1.x, b1.y - a1.y) || 1, m0:{x:(a1.x + b1.x)/2, y:(a1.y + b1.y)/2}, b0:b0, h:SFFX && SFFX.h}; }
      return; }
    if(F.mode) return;
    if(ids.length===1){ var t = e.target.closest && e.target.closest(".sf-it"), i = t ? +t.getAttribute("data-i") : -1;
      SFFX = {i:i, x0:e.clientX, y0:e.clientY, it0:i > -1 ? Object.assign({}, U.ed.items[i]) : null, moved:false, was:F.sel===i}; if(i > -1 && F.sel!==i){ F.sel = i; sfRender(); } }
    else if(ids.length===2 && SFFX){ var a = P[ids[0]], b = P[ids[1]], i2 = SFFX.i > -1 ? SFFX.i : F.sel; if(i2 < 0) return; if(!SFFX.moved) sfHist();
      SFFX = {i:i2, two:true, d0:Math.hypot(b.x - a.x, b.y - a.y) || 1, a0:Math.atan2(b.y - a.y, b.x - a.x), m0:{x:(a.x + b.x)/2, y:(a.y + b.y)/2}, it0:Object.assign({}, U.ed.items[i2]), moved:true}; } });
  stage.addEventListener("pointermove", function(e){ var U = STED, F = U && U.fs; if(!F || !P[pid(e)] || !SFFX) return; P[pid(e)] = {x:e.clientX, y:e.clientY};
    var W = el.clientWidth, H = el.clientHeight, r0 = el.getBoundingClientRect(), ids = Object.keys(P);
    if(SFFX.ln){ SFFX.ln.p.push([(e.clientX - r0.left)/W, (e.clientY - r0.top)/H]); sfPaintSoon(); return; }
    if(SFFX.crop){ var bg = U.ed.bg; if(!SFFX.h){ SFFX.h = true; sfHist(); }
      if(SFFX.two){ if(ids.length < 2) return; var a1 = P[ids[0]], b1 = P[ids[1]], m1 = {x:(a1.x + b1.x)/2, y:(a1.y + b1.y)/2};
        bg.z = Math.max(.4, Math.min(6, SFFX.b0.z * Math.hypot(b1.x - a1.x, b1.y - a1.y)/SFFX.d0)); bg.px = SFFX.b0.px + (m1.x - SFFX.m0.x)/W; bg.py = SFFX.b0.py + (m1.y - SFFX.m0.y)/H; }
      else { bg.px = SFFX.b0.px + (e.clientX - SFFX.x0)/W; bg.py = SFFX.b0.py + (e.clientY - SFFX.y0)/H; }
      sfPaintSoon(); return; }
    var it = SFFX.i > -1 && U.ed.items[SFFX.i]; if(!it) return;
    if(SFFX.two){ if(ids.length < 2) return; var a = P[ids[0]], b = P[ids[1]], m = {x:(a.x + b.x)/2, y:(a.y + b.y)/2};
      it.s = Math.max(.3, Math.min(6, SFFX.it0.s * Math.hypot(b.x - a.x, b.y - a.y)/SFFX.d0)); it.r = SFFX.it0.r + Math.atan2(b.y - a.y, b.x - a.x) - SFFX.a0;
      it.x = SFFX.it0.x + (m.x - SFFX.m0.x)/W; it.y = SFFX.it0.y + (m.y - SFFX.m0.y)/H; }
    else { var dx = e.clientX - SFFX.x0, dy = e.clientY - SFFX.y0; if(!SFFX.moved && Math.hypot(dx, dy) < 6) return; if(!SFFX.moved) sfHist(); SFFX.moved = true; el.classList.add("dragging");
      it.x = SFFX.it0.x + dx/W; it.y = SFFX.it0.y + dy/H; var tr = el.querySelector(".sf-trash"), rr = tr && tr.getBoundingClientRect(), over = !!(rr && e.clientY > rr.top - 24 && e.clientX > rr.left - 30 && e.clientX < rr.right + 30);
      el.classList.toggle("over", over); SFFX.over = over; }
    var d = el.querySelector(".sf-it[data-i=\""+SFFX.i+"\"]"); if(d){ d.style.left = (it.x*100)+"%"; d.style.top = (it.y*100)+"%"; d.style.transform = "translate(-50%,-50%) rotate("+it.r+"rad) scale("+(SFFX.over ? it.s*.5 : it.s)+")"; d.style.opacity = SFFX.over ? ".6" : ""; } });
  var up = function(e){ var U = STED, F = U && U.fs; delete P[pid(e)]; if(!F || !SFFX) return;
    if(Object.keys(P).length){ if(SFFX.two && !SFFX.crop) SFFX = null; else if(SFFX.two && SFFX.crop){ var k = Object.keys(P)[0]; SFFX = {crop:true, x0:P[k].x, y0:P[k].y, b0:Object.assign({}, U.ed.bg), h:true}; } return; }
    var g = SFFX; SFFX = null; el.classList.remove("dragging", "over");
    if(g.ln || g.crop){ if(!el.querySelector("[data-act=sfundo]") && F.hist.length) sfRender(); return; }
    if(g.over && g.i > -1){ U.ed.items.splice(g.i, 1); F.sel = -1; sfRender(); return; }
    if(!g.moved){ if(g.i < 0){ if(F.sel > -1){ F.sel = -1; sfRender(); } return; }
      var it = U.ed.items[g.i]; if(g.was && it.k==="t"){ F.edit = g.i; sfRender(); var ta = $("sfTa"); if(ta){ ta.focus(); var n = ta.value.length; try { ta.setSelectionRange(n, n); } catch(x){} } } return; }
    if(!el.querySelector("[data-act=sfundo]")) sfRender(); };
  stage.addEventListener("pointerup", up); stage.addEventListener("pointercancel", up);
  if(typeof noPinch==="function") noPinch(el); }
// Bild zusammenrechnen auf 1080 × 1920 (wie die iPhone-App). Das Vollbild zeigt, was ein Betrachter mit gleichem Bildschirm sieht
// (Story-Ansicht = cover): Bildschirmpunkt → Bildpunkt über k = min(1080/W, 1920/H), mittig.
function sfCompose(U){ U = U || STED; if(!U || !U.img) return Promise.resolve(null); U.ed = sfEdFix(U.ed);
  var el = $("stFs"), W = (el && !el.hidden && el.clientWidth) || innerWidth, H = (el && !el.hidden && el.clientHeight) || innerHeight, CW = 1080, CH = 1920;
  var fam = getComputedStyle(document.body).fontFamily || "sans-serif";
  return sfSrc(U.img).then(function(S0){ if(!S0) return null; S0.a = null; sfAdjust(U.ed);
    var c = document.createElement("canvas"); c.width = CW; c.height = CH; var g = c.getContext("2d"); sfScene(g, U.ed, W, H, CW, CH);
    var kk = Math.min(CW/W, CH/H), ox = (CW - W*kk)/2, oy = (CH - H*kk)/2, icons = [];
    U.ed.items.forEach(function(it){ if(it.k==="s") icons.push(sfIcon(it.ic)); });
    return Promise.all(icons).then(function(ims){ var n = 0;
      U.ed.items.forEach(function(it){ g.save(); g.translate(ox + it.x*W*kk, oy + it.y*H*kk); g.rotate(it.r||0); g.scale((it.s||1)*kk, (it.s||1)*kk);
        if(it.k==="s"){ sfDrawStk(g, it, ims[n++], fam); } else sfDrawTx(g, it, fam); g.restore(); });
      // Größe wie bisherige Story-Fotos (≤ ~650 KB als Text, passt auch in den alten Weg img/0)
      var q = .86, d = c.toDataURL("image/jpeg", q); while(d.length > 880000 && q > .5){ q -= .08; d = c.toDataURL("image/jpeg", q); }
      var t = document.createElement("canvas"), k = 220/CH; t.width = Math.round(CW*k); t.height = 220; t.getContext("2d").drawImage(c, 0, 0, t.width, t.height);
      return {d:d, th:t.toDataURL("image/jpeg", .62)}; }); }); }
// Person im Menü abgewählt: ihre Sticker verschwinden auch vom Foto (wie Instagram: Sticker = Markierung), Bild neu rechnen (25.12.2026)
function sfUntag(rem){ var U = STED, ed = U && U.ed, L = ed && ed.items || [], keep = L.filter(function(it){ return !it.u || rem.indexOf(it.u) < 0; });
  if(keep.length===L.length) return null; ed.items = keep;
  return sfSrc(U.img).then(function(S0){ return S0 && sfEdited(ed, S0.base) ? sfCompose(U) : null; }).catch(function(){ return null; }).then(function(r){ U.out = r ? r.d : ""; U.oth = r ? r.th : ""; }); }
// Querformat ohne Bearbeitung: gleich mit Farbverlauf-Rand zusammenrechnen, damit Vorschau und Story übereinstimmen
function sfAuto(){ var U = STED; if(!U || !U.img) return; var img = U.img;
  sfSrc(img).then(function(S0){ if(!S0 || !STED || STED.img!==img || STED.out) return; STED.ed = sfEdFix(STED.ed); if(!sfEdited(STED.ed, S0.base)) return;
    sfCompose().then(function(r){ if(r && STED && STED.img===img && !STED.out && !STED.fs){ STED.out = r.d; STED.oth = r.th; stRender(); } }); }); }
function sfIcon(n){ return new Promise(function(res){ var s = ic(n).replace("<svg", "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"40\" height=\"40\"").replace(/currentColor/g, "#1C1C1E"), im = new Image();
  im.onload = function(){ res(im); }; im.onerror = function(){ res(null); }; im.src = "data:image/svg+xml;charset=utf-8,"+encodeURIComponent(s); }); }
var SFFONT = ["600 30px ", "italic 500 32px ui-serif,\"New York\",Georgia,serif", "800 30px "];
function sfFont(st, fam){ return st===1 ? SFFONT[1] : SFFONT[st||0]+fam; }
function sfDrawTx(g, it, fam){ var L = String(it.tx||"").split("\n"), lh = 36; g.font = sfFont(it.st, fam); g.textBaseline = "middle";
  var mw = Math.max.apply(null, L.map(function(l){ return g.measureText(l).width; })), al = it.al || "c", x = al==="l" ? -mw/2 : al==="r" ? mw/2 : 0;
  g.textAlign = al==="l" ? "left" : al==="r" ? "right" : "center";
  L.forEach(function(l, i){ var y = (i - (L.length - 1)/2)*lh;
    if(it.st===2){ g.lineJoin = "round"; g.lineWidth = 6; g.strokeStyle = sfContra(it.col); g.strokeText(l, x, y); }
    else { g.shadowColor = "rgba(0,0,0,.45)"; g.shadowBlur = 14; g.shadowOffsetY = 1; }
    g.fillStyle = it.col || "#fff"; g.fillText(l, x, y); g.shadowColor = "transparent"; }); }
function sfDrawStk(g, it, im, fam){ g.font = "600 17px "+fam; var tw = g.measureText(it.tx).width, w = tw + 22 + 24, h = 38, r = 19;
  g.fillStyle = "rgba(255,255,255,.94)"; g.shadowColor = "rgba(0,0,0,.18)"; g.shadowBlur = 10; g.beginPath();
  if(g.roundRect) g.roundRect(-w/2, -h/2, w, h, r); else g.rect(-w/2, -h/2, w, h); g.fill(); g.shadowColor = "transparent";
  if(im) g.drawImage(im, -w/2 + 11, -9, 18, 18); g.fillStyle = "#1C1C1E"; g.textBaseline = "middle"; g.textAlign = "left"; g.fillText(it.tx, -w/2 + 33, 1); }
function sfDone(){ var U = STED, F = U && U.fs; if(!F || F.busy) return; if(F.edit > -1){ sfEditEnd(); sfRender(); return; }
  if(!sfEdited(U.ed, SFSRC && SFSRC.base)){ U.out = ""; U.oth = ""; sfClose(true); stRender(); return; }
  F.busy = true; sfCompose().then(function(r){ if(!STED || !STED.fs) return; if(r){ STED.out = r.d; STED.oth = r.th; } sfClose(true); stRender(); }); }
function sfAct(a, t){ var U = STED, F = U && U.fs; if(!F) return;
  var it = U.ed.items[F.edit > -1 ? F.edit : F.sel], bg = U.ed.bg, v = t.getAttribute("data-v");
  switch(a){
    case "sfx": if(F.edit > -1){ sfEditEnd(); sfRender(); } else sfClose(false); break;
    case "sfok": sfDone(); break;
    case "sfundo": if(F.hist.length){ U.ed = JSON.parse(F.hist.pop()); F.sel = -1; SFSRC.a = null; sfAdjust(U.ed); sfRender(); } break;
    case "sfadd": sfNewText(); break;
    case "sfstk": sfEditEnd(); F.stk = !F.stk; F.pip = false; F.mode = ""; sfRender(); break;
    case "sfstkadd": var s = sfStickers()[+v]; if(s){ sfHist(); var ns = {k:"s", tx:s.tx, ic:s.ic, x:.5, y:.55, s:1.2, r:-.05}; if(s.u) ns.u = s.u; U.ed.items.push(ns); F.sel = U.ed.items.length - 1; } F.stk = false; sfRender(); break;
    case "sfmode": sfEditEnd(); F.mode = F.mode===v ? "" : v; F.sel = -1; F.stk = false; F.pip = false; sfRender(); break;
    case "sfst": if(it){ sfHist(); it.st = +v; sfKeep(); } break;
    case "sfal": if(it){ sfHist(); it.al = {c:"l", l:"r", r:"c"}[it.al||"c"]; sfKeep(); } break;
    case "sfcol": if(it){ sfHist(); it.col = v; F.pip = false; sfKeep(); } break;
    case "sfpc": F.pc = v; F.pip = false; sfRender(); break;
    case "sfpw": F.pw = +v; sfRender(); break;
    case "sfpip": F.pip = !F.pip; if(F.edit > -1){ sfEditEnd(); F.sel = U.ed.items.indexOf(it); } sfRender(); break;
    case "sfrot": sfHist(); bg.q = ((bg.q||0) + 3)%4; sfRender(); break;
    case "sfflip": sfHist(); bg.fl = !bg.fl; sfRender(); break;
    case "sffit": sfHist(); var cur = bg.fit || (sfLand(U.ed, SFSRC.base) ? "contain" : "cover"); bg.fit = cur==="contain" ? "cover" : "contain"; bg.z = 1; bg.px = 0; bg.py = 0; sfRender(); break;
    case "sfreset": sfHist(); U.ed.bg = sfEdNew().bg; sfRender(); break;
    case "sfflt": sfHist(); U.ed.flt = v || ""; SFSRC.a = null; sfAdjust(U.ed); sfRender(); break;
  } }
// Stil/Farbe ändern, ohne das Textfeld zu verlassen (Tastatur bleibt offen): nur Klassen der Leisten und des Felds umstellen
function sfKeep(){ var F = STED && STED.fs; if(!F) return; if(F.edit < 0){ sfRender(); return; } var e = STED.ed.items[F.edit], el = $("stFs"); if(!el) return;
  var box = el.querySelector(".sf-edbox"); if(box){ box.className = "sf-edbox sfs"+(e.st||0)+" sfa-"+(e.al||"c"); box.style.setProperty("--sfc", e.col||"#fff"); box.style.setProperty("--sfk", sfContra(e.col)); }
  el.querySelectorAll(".sf-st[data-act=sfst]").forEach(function(b){ var on = +b.getAttribute("data-v")===(e.st||0); b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); });
  var ab = el.querySelector("[data-act=sfal]"); if(ab) ab.innerHTML = ic({l:"all", c:"alc", r:"alr"}[e.al||"c"]);
  el.querySelectorAll(".sf-col[data-act=sfcol]").forEach(function(b){ var on = b.getAttribute("data-v")===(e.col||"#FFFFFF").toUpperCase(); b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); });
  var ta = $("sfTa"); if(ta && document.activeElement!==ta) ta.focus(); }
