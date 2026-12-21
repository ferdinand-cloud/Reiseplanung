/* Ortskarte Mittel ⇄ Groß fingergeführt (Ferdinand 10.12.2026, Ablauf in Bildern bestätigt):
   Die Ortskarte (#card, Stufe Mittel) lässt sich weiter hochziehen und wächst dabei in die Ort-Details (#jPop, Stufe Groß) hinein –
   ohne neue Karte, Aufbau beider Stufen bleibt. Wie Apple Karten:
   - gemeinsame Teile (Kreis, Titel, Tag, Knöpfe, erstes Foto, Notiz, Freunde/Öffentlich, ÖPNV) gleiten von ihrer Mittel- an ihre Groß-Stelle,
   - nur in Mittel: blendet in der ersten Hälfte aus, nur in Groß: in der zweiten Hälfte ein,
   - Oberkante folgt dem Finger, Unterkante steht fest (fester Rahmen #jPop mit overflow:hidden, nie clip-path),
   - Loslassen rastet in die nähere Stufe (Wisch-Schwelle), rückwärts genauso (Groß oben am Anfang nach unten ziehen).
   Vorher einmal messen, danach nur transform/opacity (BEWEGUNG.md Block 1 Nr. 5, Block 2 Nr. 11). Einrasten per WAAPI mit gemeinsamer Dauer/Kurve. */
var OG = null;
// Paare [Mittel, Groß, Art]: same = gleiches Element (nur Groß sichtbar, gleitet + wächst), morph = überblenden auf dem Weg, photo = Foto (Rahmen + Bild gegenskaliert)
var OGPAIRS = [[".cic", ".jp-ic", "same"], [".cht h3", ".jp-ht b, .jp-ht .jp-name", "same"], [".x", ".jp-wrap > .ag-x", "same"],
  [".cht p", ".jp-ht small", "morph"], [".cchips .jp-day", ".jp-ql .jp-day", "morph"], [".cchips .cvis", ".jp-pls .jp-kv .jp-pvl, .jp-ql .jq-v", "morph"],
  [".ctiles [data-act=done]", ".jp-kl [data-act=done]", "morph"], [".ctiles [data-act=ratepick]", ".jp-kl .jq-r", "morph"], [".ctiles [data-act=go]", ".jp-kl [data-act=go]", "morph"],
  [".ctiles [data-act=cardmore]", ".jp-kl [data-act=jpmore]", "morph"], [".cphb .cpst.s1", ".jp-grid > button", "photo"], [".cphb.n0 .cphadd", ".jp-strip.n0 .jp-add", "morph"],
  [".cisl .cnote", ".jp-nsw .jp-isl", "morph"], [".cisl .rvchips .rvc:nth-child(1)", ".rvsec .rvc:nth-child(1)", "morph"], [".cisl .rvchips .rvc:nth-child(2)", ".rvsec .rvc:nth-child(2)", "morph"],
  [".cisl .rvk", ".rvsec .rv-isl", "morph"], [".cisl .rvchips.rv1 .rvc", ".rvsec .rv-pub", "morph"],
  [".cisl .trbox", ".jp-infs .trbox", "morph"]];
// Geht der Übergang? Telefon, Ortskarte eines Orts offen (Stufe Mittel), keine Ort-Details offen
function ogCan(){ var c = $("card"); return !OG && !desktop.matches && !reduceMotion && c && !c.hidden && !c.classList.contains("cmini") && sel && sel!=="poi" && P(sel) && !hotelById(sel) && $("jPop").hidden && !!c.querySelector(":scope > .ch"); }
// Rückwärts: Groß, das aus der Ortskarte gewachsen ist (Karte liegt unsichtbar darunter)
function ogBackCan(){ var c = $("card"), w = document.querySelector("#jPop.jpsh:not([hidden]) .jp-wrap"); return !OG && !desktop.matches && !reduceMotion && c && !c.hidden && c.classList.contains("og-hid") && w && jp && !jp.view && jp.pid===sel; }
function ogL(a, b, t){ return a + (b - a) * t; }
function ogCl(v){ return v < 0 ? 0 : v > 1 ? 1 : v; }
// Behälter mit geteilten Kindern: Hintergrund als eigener „Geist“ dahinter, der blendet; der Rest blendet als Ganzes
function ogSplit(root, sh, layer, G){ var out = [], lr = layer.getBoundingClientRect();
  function has(e){ for(var i = 0; i < sh.length; i++) if(sh[i]!==e && e.contains(sh[i])) return true; return false; }
  (function walk(e){ [].forEach.call(e.children, function(ch){ if(sh.indexOf(ch) > -1 || ch.classList.contains("og-gh") || ch.classList.contains("fx-stkdim")) return;
    if(!has(ch)){ if(ch.getClientRects().length) out.push(ch); return; }
    var cs = getComputedStyle(ch);
    if(cs.backgroundColor!=="rgba(0, 0, 0, 0)" || cs.backgroundImage!=="none" || cs.boxShadow!=="none"){ var r = ch.getBoundingClientRect(), g = document.createElement("i");
      g.className = "og-gh"; g.setAttribute("aria-hidden", "true");
      g.style.cssText = "position:absolute;pointer-events:none;z-index:-1;left:"+(r.left - lr.left)+"px;top:"+(r.top - lr.top + layer.scrollTop)+"px;width:"+r.width+"px;height:"+r.height+"px;background:"+cs.background+";border-radius:"+cs.borderRadius+";box-shadow:"+cs.boxShadow;
      layer.appendChild(g); G.push(g); ch.classList.add("og-nobg"); ch.style.setProperty("background", "transparent", "important"); ch.style.setProperty("box-shadow", "none", "important"); out.push(g); }   // inline: schlägt auch !important-Regeln (IMG_3408)
    walk(ch); }); })(root);
  return out; }
function ogStart(p0){
  var back = p0===1; if(back ? !ogBackCan() : !ogCan()) return false;
  var C = $("card"), pop = $("jPop");
  try { var sl = getSelection(); if(sl && sl.rangeCount) sl.removeAllRanges(); } catch(e){}
  if(!back){ try { C.getAnimations().forEach(function(a){ a.finish(); }); } catch(e){} }
  C.classList.remove("og-hid");
  var rc = C.getBoundingClientRect(), topM = rc.top, botM = rc.bottom;
  if(!back){ pop.classList.add("jpg"); openJPop(sel, dayOf(sel) || ""); if(!jp || pop.hidden){ pop.classList.remove("jpg"); return false; } }
  else pop.classList.add("jpg");
  var W = pop.querySelector(".jp-wrap"); if(!W){ pop.classList.remove("jpg"); return false; }
  var body = W.querySelector(".jp-body"); if(body) body.scrollTop = 0;
  try { W.getAnimations().forEach(function(a){ a.finish(); }); } catch(e){}
  W.style.setProperty("animation", "none", "important");   // fährt nicht von unten ein (und löst keinen Stapel aus)
  // fester Rahmen: #jPop endet an der Unterkante der Ortskarte und schneidet ab
  var wr0 = W.getBoundingClientRect();
  W.style.setProperty("height", wr0.height+"px", "important"); W.style.setProperty("max-height", "none", "important"); W.style.flex = "none";   // Höhe wie in Ruhe (der Rahmen darf sie nicht ändern)
  pop.style.bottom = Math.max(0, innerHeight - botM)+"px"; pop.style.overflow = "hidden";
  var wb2 = W.getBoundingClientRect().bottom; if(Math.abs(wb2 - botM) > .5) W.style.setProperty("margin-bottom", (parseFloat(getComputedStyle(W).marginBottom) + (wb2 - botM))+"px", "important");
  var topG = W.getBoundingClientRect().top;
  if(topM - topG < 40){ ogClean(true); if(!back) closeJPop(); pop.classList.remove("jpg"); return false; }
  var dim = document.createElement("i"); dim.className = "og-dim"; dim.setAttribute("aria-hidden", "true"); document.body.appendChild(dim);
  var pr = [], shM = [], shG = [], ghosts = [];
  OGPAIRS.forEach(function(d){ var m = C.querySelector(d[0]), g = W.querySelector(d[1]); if(!m || !g || shM.indexOf(m) > -1 || shG.indexOf(g) > -1 || !m.getClientRects().length || !g.getClientRects().length) return;
    pr.push({m:m, g:g, k:d[2], rm:m.getBoundingClientRect(), rg:g.getBoundingClientRect()}); shM.push(m); shG.push(g); });
  var gbody = W.querySelector(".ag-card.jp"), lay = body || gbody;
  lay.classList.add("og-lay"); C.classList.add("og-on");
  var fM = ogSplit(C, shM, C, ghosts), fG = ogSplit(lay, shG, lay, ghosts);
  shM.concat(shG).forEach(function(e){ e.classList.add("og-sh"); if(getComputedStyle(e).position==="static") e.classList.add("og-rel"); });
  OG = {C:C, W:W, pop:pop, dim:dim, pr:pr, fM:fM, fG:fG, gh:ghosts, topM:topM, topG:topG, p:p0, ctrl:$("ctrl"), back:back};
  ogSet(p0); return true; }
// Lage aller Teile bei Fortschritt p (0 = Mittel, 1 = Groß)
function ogStyles(p){ var o = OG, L = [], T = ogL(o.topM, o.topG, p), dG = T - o.topG, dM = T - o.topM, fm = ogCl(1 - 2 * p), fg = ogCl(2 * p - 1), xf = ogCl((p - .38) / .24);
  L.push([o.W, "translateY("+dG.toFixed(2)+"px)", null]); L.push([o.C, "translateY("+dM.toFixed(2)+"px)", null]); L.push([o.dim, null, p]);
  if(o.ctrl && !o.ctrl.hidden) L.push([o.ctrl, null, ogCl(1 - 2 * p)]);
  o.fM.forEach(function(e){ L.push([e, null, e.classList.contains("og-gh") ? ogCl(1 - 5 * p) : fm]); });   // Hintergrund der Knopfleiste/Insel weicht sofort (Ferdinand 10.12., IMG_3408)
  o.fG.forEach(function(e){ L.push([e, null, fg]); });
  o.pr.forEach(function(x){ var m = x.m, g = x.g, rm = x.rm, rg = x.rg, ym = rm.top - o.topM, yg = rg.top - o.topG, xm = rm.left, xg = rg.left;
    if(x.k==="photo"){ var sxG = ogL(rm.width / rg.width, 1, p), syG = ogL(rm.height / rg.height, 1, p), sxM = ogL(1, rg.width / rm.width, p), syM = ogL(1, rg.height / rm.height, p);
      L.push([g, "translate("+ogL(xm - xg, 0, p).toFixed(2)+"px,"+ogL(ym - yg, 0, p).toFixed(2)+"px) scale("+sxG.toFixed(4)+","+syG.toFixed(4)+")", xf]);
      L.push([m, "translate("+ogL(0, xg - xm, p).toFixed(2)+"px,"+ogL(0, yg - ym, p).toFixed(2)+"px) scale("+sxM.toFixed(4)+","+syM.toFixed(4)+")", 1 - xf]);
      var ig = g.querySelector("img"), im = m.querySelector("img"), cg = Math.max(sxG, syG), cm = Math.max(sxM, syM);
      if(ig) L.push([ig, "scale("+(cg / sxG).toFixed(4)+","+(cg / syG).toFixed(4)+")", null]); if(im) L.push([im, "scale("+(cm / sxM).toFixed(4)+","+(cm / syM).toFixed(4)+")", null]); return; }
    var txt = x.k==="morph" && !m.matches("button,label,a") || m.matches(".cvis"), u = x.k==="same" ? rm.height / rg.height : txt ? 1 : Math.min(rm.height / rg.height, rm.width / rg.width);
    var al = x.k==="same" || txt, dx = al ? xm - xg : xm + rm.width / 2 - xg - rg.width / 2, dy = al ? ym - yg : ym + rm.height / 2 - yg - rg.height / 2;
    L.push([g, "translate("+ogL(dx, 0, p).toFixed(2)+"px,"+ogL(dy, 0, p).toFixed(2)+"px) scale("+ogL(u, 1, p).toFixed(4)+")", x.k==="same" ? 1 : xf]);
    L.push([m, "translate("+ogL(0, -dx, p).toFixed(2)+"px,"+ogL(0, -dy, p).toFixed(2)+"px) scale("+ogL(1, 1 / u, p).toFixed(4)+")", x.k==="same" ? 0 : 1 - xf]);
    if(!m.__og){ m.__og = 1; m.style.transformOrigin = g.style.transformOrigin = al ? "0 0" : "50% 50%"; } });
  return L; }
function ogSet(p){ if(!OG) return; OG.p = p; ogStyles(p).forEach(function(s){ var e = s[0]; if(s[1]!==null) e.style.setProperty("transform", s[1], "important"); if(s[2]!==null) e.style.setProperty("opacity", s[2].toFixed(3), "important"); }); }
function ogDist(){ return OG ? OG.topM - OG.topG : 1; }
function ogMove(p){ if(!OG) return; ogSet(p < 0 ? 0 : p > 1 ? 1 : p); }
// Loslassen: nähere Stufe (Wisch-Schwelle: halber Weg oder Schwung). v in px/ms, + = nach unten
function ogEnd(v){ if(!OG) return; var p = OG.p, to = v < -WISCH.flick ? 1 : v > WISCH.flick ? 0 : p >= .5 ? 1 : 0; ogTo(to, to===1 ? -v : v); }
function ogTo(to, v){ if(!OG) return; var o = OG, p0 = o.p, du = fxFling(Math.abs(to - p0) * ogDist(), v || 0);
  if(!du || Math.abs(to - p0) < .002){ ogDone(to); return; }
  var ez = fxEase(Math.abs(to - p0) * ogDist(), v || 0), N = 10, steps = []; for(var i = 0; i <= N; i++) steps.push(ogStyles(p0 + (to - p0) * i / N));
  var A = []; steps[0].forEach(function(s, j){ var kf = steps.map(function(st, i){ var f = {offset:i / N}; if(st[j][1]!==null) f.transform = st[j][1]; if(st[j][2]!==null) f.opacity = String(st[j][2]); return f; });
    try { A.push(s[0].animate(kf, {duration:du * 1000, easing:ez, fill:"forwards"})); } catch(e){} });
  ogSet(to); o.anim = A; var done = false, fin = function(){ if(done) return; done = true; ogDone(to); };
  if(A.length) A[0].finished.then(fin, fin); setTimeout(fin, du * 1000 + 120); }
function ogClean(keepPop){ var o = OG; if(!o) return;
  (o.anim || []).forEach(function(a){ try { a.cancel(); } catch(e){} });
  var all = [o.W, o.C, o.ctrl].concat(o.fM, o.fG); o.pr.forEach(function(x){ all.push(x.m, x.g, x.m.querySelector("img"), x.g.querySelector("img")); });
  all.forEach(function(e){ if(!e) return; e.style.removeProperty("transform"); e.style.removeProperty("opacity"); e.style.removeProperty("transform-origin"); delete e.__og; e.classList.remove("og-sh", "og-rel"); });
  o.gh.forEach(function(g){ g.remove(); }); document.querySelectorAll(".og-nobg").forEach(function(e){ e.classList.remove("og-nobg"); e.style.removeProperty("background"); e.style.removeProperty("box-shadow"); });
  o.dim.remove(); o.C.classList.remove("og-on"); o.W.style.removeProperty("margin-bottom"); o.W.style.removeProperty("height"); o.W.style.removeProperty("max-height"); o.W.style.removeProperty("flex");
  var lay = o.W.querySelector(".og-lay"); if(lay) lay.classList.remove("og-lay");
  o.pop.style.removeProperty("bottom"); o.pop.style.removeProperty("overflow"); o.pop.classList.remove("jpg"); OG = null; }
function ogDone(to){ var o = OG; if(!o) return; ogClean();
  if(to===1){ o.C.classList.add("og-hid"); if(nbOn()) placeFloating(); }   // Groß steht: Ortskarte liegt unsichtbar darunter (für den Rückweg)
  else { closeJPop(); o.C.classList.remove("og-hid"); placeFloating(); } }
// Groß zu (×, Wischen, anderer Ort): Ortskarte wieder zeigen
function ogUnhide(){ var c = $("card"); if(c) c.classList.remove("og-hid"); }
