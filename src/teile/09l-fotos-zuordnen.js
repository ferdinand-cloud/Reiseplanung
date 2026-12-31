/* ---------- Fotos zuordnen (Paket B4a, alte Reisen nachtragen) ----------
   Mehrere Fotos aus der Mediathek wählen → Aufnahmezeit/-ort aus den Metadaten lesen → je Stadt der Reise vorsortieren →
   Prüfansicht im Bereich „Reise nachtragen“ (#rnPop, Schritt "ph"): Gruppen je Stadt, Haken je Foto (antippen = an/aus),
   „Passt nicht zur Reise“ (Aufnahmezeit außerhalb der Reisezeit) ist abgewählt. Übernehmen legt die Fotos an:
   - mit Aufnahmeort: Fotospot am Aufnahmeort (gleicher Tag, < 75 m = ein Spot), wie „Aufnahmeort aus Metadaten“ (libApply);
   - ohne Aufnahmeort: ein Fotospot je Stadt (Stadtmitte, p.rnc = Stadt-Id), sonst einer für die ganze Reise (p.rnc = "*").
   iPhone: Safari gibt den Aufnahmeort beim Auswählen oft nicht weiter (WebKit 207088/257534) – zugeordnet wird daher vor allem über die Zeit.
   Speicher: Vorschaubilder 200 px, nacheinander erzeugt; die großen Bilder (1280 px) erst beim Übernehmen, eins nach dem anderen. */
var RNPH_MAX = 200;
function rnPhIn(){ var i = $("rnPhIn"); if(!i){ i = document.createElement("input"); i.type = "file"; i.id = "rnPhIn"; i.accept = "image/*"; i.multiple = true; i.hidden = true; i.setAttribute("aria-hidden", "true");
    i.addEventListener("change", function(){ var fs = Array.prototype.slice.call(i.files || []); try { i.value = ""; } catch(e){} if(fs.length) rnPhLoad(fs); });
    document.body.appendChild(i); } return i; }
// Öffnen (aus der Bestätigung „Reise angelegt“ oder von der Reiseseite): Auswahl muss im selben Fingertipp starten (iOS)
var RNPH_T = null;
function rnPhStart(tid){ var t = S.trips[tid]; if(!t || isViewerOf(tid)) return; RNPH_T = tid; rnPhIn().click(); }
// Metadaten schnell: erst der Dateianfang (JPEG nach iOS-Umwandlung), nur ohne Zeit die gründliche Suche (photoMeta)
function rnPhMeta(f){ var head = Math.min(f.size, 256*1024);
  return f.slice(0, head).arrayBuffer().then(function(buf){ var r = null; try { r = exifFromBuf(buf); } catch(e){} if(r && r.when) return r; return photoMeta(f); }).catch(function(){ return {}; }); }
function rnPhThumb(f){ return new Promise(function(res){ var url = URL.createObjectURL(f), im = new Image();
  im.onload = function(){ var m = 200, w = im.naturalWidth, h = im.naturalHeight, k = Math.min(1, m/Math.min(w, h)), c = document.createElement("canvas");
    c.width = Math.max(1, Math.round(w*k)); c.height = Math.max(1, Math.round(h*k)); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); URL.revokeObjectURL(url);
    var d = ""; try { d = c.toDataURL("image/jpeg", 0.7); } catch(e){} c.width = c.height = 0; res(d); };
  im.onerror = function(){ URL.revokeObjectURL(url); res(""); }; im.src = url; }); }
function rnPhLoad(fs){ var tid = RNPH_T; if(!tid || !S.trips[tid]) return;
  var first = !RN; if(first) RN = {step:"done", name:"", orte:[], pz:{}, man:false, q:"", res:[], txt:"", rows:[], back:"", edit:true, phOnly:true};
  RN.newId = tid;
  var cut = fs.length > RNPH_MAX; fs = fs.slice(0, RNPH_MAX);
  RN.ph = {n:fs.length, done:0, items:[], cut:cut}; RN.step = "phload"; rnRender(first);
  fs.reduce(function(pr, f, i){ return pr.then(function(){ if(!RN || !RN.ph) return;
    return rnPhMeta(f).then(function(m){ return rnPhThumb(f).then(function(th){ if(!RN || !RN.ph) return;
      RN.ph.items.push({i:i, f:f, th:th, when:m.when || null, gps:m.gps || null}); RN.ph.done++;
      var p = document.querySelector("#rnPop .rn-phprog"); if(p) p.textContent = RN.ph.done+" von "+RN.ph.n+" gelesen";
      var b = document.querySelector("#rnPop .rn-phbar i"); if(b) b.style.transform = "scaleX("+(RN.ph.done/RN.ph.n).toFixed(3)+")"; }); }); }); }, Promise.resolve())
  .then(function(){ if(!RN || !RN.ph || RN.newId!==tid) return; rnPhSort(S.trips[tid], RN.ph.items); RN.step = "ph"; rnRender(); }); }

/* Zeitfenster: Monate je Jahr aus der ungefähren Zeit (pz); genauer Zeitraum ± 2 Tage. null = keine Zeit bekannt (alles passt) */
function rnPhWin(z, baseY){ if(!z || !rnHas(z)) return baseY ? {y:[baseY]} : null;
  var A = parseD(z.a), B = parseD(z.b); if(A && B) return {a:A.getTime() - 2*864e5, b:B.getTime() + 3*864e5};
  var y = z.y || baseY; if(!y) return null; var ys = []; for(var k = y; k <= (z.y2 || y); k++) ys.push(k);
  var ms = rnMonths(z), w = {y:ys}; if(ms){ w.m = ms; if(z.s==="wi") w.wi = 1; } return w; }
function rnPhFits(w, d){ if(!w) return true; if(!d) return null;
  if(w.a) return d.getTime() >= w.a && d.getTime() < w.b;
  var y = d.getFullYear(), m = d.getMonth()+1;
  if(w.wi && m <= 2) y -= 1;   // Winter 2015 = Dez. 2015 bis Feb. 2016
  if(w.y.indexOf(y) < 0) return false; return !w.m || w.m.indexOf(m) > -1; }
function rnPhNear(o, g){ if(!hasLoc(o) || !g) return Infinity; return dist({la:o.la, lo:o.lo}, g); }
function rnPhSort(t, items){ var orte = (t.orte||[]).slice(), baseY = t.pz && t.pz.y, tw = rnPhWin(t.pz, null);
  var ow = orte.map(function(o){ return rnPhWin(o.pz, baseY); });
  var R_ = function(o){ return o.ty==="Land" ? 900000 : /Region|Inseln|Insel/.test(o.ty||"") ? 250000 : 60000; };
  items.forEach(function(it){ var d = it.when, inT = rnPhFits(tw, d);
    // Stadt: Aufnahmeort in der Nähe (nächste), sonst über die Zeit der Stadt
    var best = -1, bd = Infinity; if(it.gps) orte.forEach(function(o, k){ var x = rnPhNear(o, it.gps); if(x < R_(o) && x < bd){ bd = x; best = k; } });
    if(best < 0 && d){ var hit = []; orte.forEach(function(o, k){ if(o.pz && rnHas(o.pz) && rnPhFits(ow[k], d)) hit.push(k); }); if(hit.length===1) best = hit[0]; }
    if(best < 0 && !it.gps && orte.length===1 && inT!==false) best = 0;
    if(best > -1 && inT===false && !it.gps) inT = rnPhFits(ow[best], d);
    it.g = inT===false && best < 0 ? "x" : best > -1 ? orte[best].id : "*";
    if(best > -1 && it.gps && inT===false) it.g = orte[best].id;   // am Ort, nur die Zeit weicht ab: trotzdem zur Stadt
    it.on = it.g!=="x"; });
  items.sort(function(a, b){ return (a.when ? a.when.getTime() : 9e15) - (b.when ? b.when.getTime() : 9e15) || a.i - b.i; }); }
function rnPhGroups(){ var t = S.trips[RN.newId], its = RN.ph.items, out = [];
  (t.orte||[]).forEach(function(o){ var l = its.filter(function(x){ return x.g===o.id; }); if(l.length) out.push({k:o.id, n:o.n, sub:o.pz && rnHas(o.pz) ? rnLbl(Object.assign({}, o.pz, {y:o.pz.y || (t.pz && t.pz.y)})) : "", l:l}); });
  var a = its.filter(function(x){ return x.g==="*"; }); if(a.length) out.push({k:"*", n:(t.orte||[]).length ? "Weitere Fotos der Reise" : "Fotos der Reise", sub:(t.orte||[]).length ? "keiner Stadt zugeordnet" : rnLbl(t.pz), l:a});
  var x = its.filter(function(x){ return x.g==="x"; }); if(x.length) out.push({k:"x", n:"Passt nicht zur Reise", sub:"Aufnahmezeit außerhalb der Reise – antippen übernimmt sie trotzdem", l:x});
  return out; }
function rnPhHTML(){ var P = RN.ph, t = S.trips[RN.newId];
  if(RN.step!=="ph"){ var sv = RN.step==="phsave", h0 = shHead(sv ? "<span class=\"sh-sp\"></span>" : shBtn("rnphback", true), sv ? "Fotos werden gespeichert" : "Fotos zuordnen", "", sv ? "<span class=\"sh-sp\"></span>" : shBtn("rnclose"));
    return h0+"<div class=\"rn-b\"><div class=\"rn-phwait\"><span class=\"rn-phbar\"><i style=\"transform:scaleX("+(P.n ? (P.done/P.n).toFixed(3) : 0)+")\"></i></span><p class=\"rn-phprog\">"+P.done+" von "+P.n+(sv ? " gespeichert" : " gelesen")+"</p><p class=\"rn-note\">"+(sv ? "Gleich fertig – die Fotos werden danach ins Konto hochgeladen." : "Aufnahmezeit und -ort werden aus den Fotos gelesen.")+"</p></div></div>"; }
  var on = P.items.filter(function(x){ return x.on; }).length, gps = P.items.filter(function(x){ return x.gps; }).length;
  var h = shHead(shBtn("rnphback", true), "Fotos zuordnen", esc(t ? t.name : ""), shBtn("rnclose"));
  h += "<div class=\"rn-b\">";
  rnPhGroups().forEach(function(g){
    h += rnLb(esc(g.n), g.l.length+(g.l.length===1 ? " Foto" : " Fotos"))+(g.sub ? "<p class=\"rn-phsub\">"+esc(g.sub)+"</p>" : "");
    h += "<div class=\"rn-phg"+(g.k==="x" ? " rn-phx" : "")+"\">"+g.l.map(function(x){ var k = P.items.indexOf(x);
      return "<button type=\"button\" class=\"rn-ph"+(x.on ? " on" : "")+"\" data-act=\"rnphtg\" data-i=\""+k+"\" aria-pressed=\""+x.on+"\" aria-label=\"Foto"+(x.when ? " vom "+x.when.toLocaleDateString("de-DE") : "")+(x.on ? ", ausgewählt" : "")+"\">"+
        (x.th ? "<img src=\""+imgQ(x.th)+"\" alt=\"\" decoding=\"async\" loading=\"lazy\">" : "<span class=\"rn-ph0\">"+ic("camera")+"</span>")+"<i class=\"rn-phck\" aria-hidden=\"true\">"+ic("ok")+"</i></button>"; }).join("")+"</div>"; });
  h += "<p class=\"rn-note\">"+(gps ? gps+" von "+P.items.length+" mit Aufnahmeort. " : "")+"Zugeordnet wird nach Aufnahmezeit"+(gps < P.items.length ? " – Safari gibt den Aufnahmeort beim Auswählen oft nicht weiter" : "")+". Antippen wählt ein Foto ab oder an."+(P.cut ? " Höchstens "+RNPH_MAX+" Fotos auf einmal." : "")+"</p>";
  h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnphok\""+(on ? "" : " disabled")+">"+(on===1 ? "1 Foto übernehmen" : on+" Fotos übernehmen")+"</button></div>";
  return h; }
// Fotospot je Stadt (ohne Aufnahmeort) – wiederverwenden, wenn es ihn schon gibt
function rnPhSpot(t, k, g){ var o = k==="*" ? null : (t.orte||[]).filter(function(x){ return x.id===k; })[0];
  var ex = Object.keys(t.places||{}).map(function(i){ return t.places[i]; }).filter(function(p){ return p && p.k==="photo" && p.rnc===k; })[0]; if(ex) return ex.id; g.neu = 1;
  var pid = uid("w"), p = {id:pid, k:"photo", rnc:k, n:o ? "Fotos aus "+o.n : "Fotos der Reise", c:"sight", list:(t.lists && t.lists[0] || {}).id || null, note:"", addr:""};
  if(o && hasLoc(o)){ p.la = +(+o.la).toFixed(6); p.lo = +(+o.lo).toFixed(6); }
  t.places[pid] = p; t.done = t.done || {}; t.done[pid] = true; return pid; }
function rnPhGpsSpot(t, g, when){ var pid = uid("w"), w = when, p = {id:pid, k:"photo", n:"Fotospot", c:"sight", list:(t.lists && t.lists[0] || {}).id || null,
    note:w ? "Foto vom "+w.toLocaleDateString("de-DE", {day:"numeric", month:"numeric", year:"numeric"})+", "+w.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"})+" Uhr" : "", addr:"", la:+g.la.toFixed(6), lo:+g.lo.toFixed(6)};
  var nb = ""; try { nb = nbOf(p); } catch(e){} if(nb) p.n = "Fotospot "+nb;
  t.places[pid] = p; t.done = t.done || {}; t.done[pid] = true; return pid; }
function rnPhApply(){ var P = RN && RN.ph, tid = RN && RN.newId, t = S.trips[tid]; if(!P || !t) return;
  var sel = P.items.filter(function(x){ return x.on; }); if(!sel.length) return;
  // Ziele festlegen: mit Aufnahmeort nach Tag + 75 m gebündelt, sonst Fotospot der Stadt
  var groups = [];
  sel.forEach(function(x){ if(x.gps){ var dk = x.when ? dKey(x.when) : "", g = groups.filter(function(q){ return q.gps && q.dk===dk && dist(q.gps, x.gps) < 75; })[0];
      if(g) g.l.push(x); else groups.push({gps:x.gps, dk:dk, l:[x]}); }
    else { var k = x.g==="x" ? "*" : x.g, g2 = groups.filter(function(q){ return !q.gps && q.k===k; })[0]; if(g2) g2.l.push(x); else groups.push({k:k, l:[x]}); } });
  groups.forEach(function(g){ if(g.gps) g.neu = 1; g.pid = g.gps ? rnPhGpsSpot(t, g.gps, g.l[0].when) : rnPhSpot(t, g.k, g); });
  RN.step = "phsave"; RN.ph.n = sel.length; RN.ph.done = 0; rnRender();
  var ok = 0, bad = 0, ids = [];
  groups.reduce(function(pr, g){ return g.l.reduce(function(p2, x){ return p2.then(function(){ return shrink(x.f).then(function(d){
      var id = uid("ph"); PHC[id] = d; PHMEM[id] = {id:id, data:d, place:g.pid, trip:tid};
      var add = function(){ var t2 = S.trips[tid]; if(!t2) return; t2.photos = t2.photos || {}; t2.photos[g.pid] = (t2.photos[g.pid]||[]).concat([id]);
        var q = phQueue(); q.up.push(id); phSaveQ(q); ok++; ids.push(id); };
      return idbDo("readwrite", function(st){ st.put({id:id, data:d, place:g.pid, trip:tid}); }).then(add, add);
    }, function(){ bad++; }).then(function(){ if(!RN || !RN.ph) return; RN.ph.done++; var p = document.querySelector("#rnPop .rn-phprog"); if(p) p.textContent = RN.ph.done+" von "+RN.ph.n+" gespeichert";
      var b = document.querySelector("#rnPop .rn-phbar i"); if(b) b.style.transform = "scaleX("+(RN.ph.done/RN.ph.n).toFixed(3)+")"; }); }); }, pr); }, Promise.resolve())
  .then(function(){
    // leere Fotospots (alle Fotos unlesbar) wieder weg
    var t3 = S.trips[tid]; if(t3) groups.forEach(function(g){ if(g.neu && !((t3.photos||{})[g.pid]||[]).length){ delete t3.places[g.pid]; if(t3.done) delete t3.done[g.pid]; } });
    var c0 = S.cur; S.cur = tid; save(); S.cur = c0; save(); phFlush();
    if(profOpen) renderProfile(); if(typeof RSP!=="undefined" && RSP && RSP.id===tid && typeof rspRender==="function") rspRender();
    toast(ok ? (ok===1 ? "1 Foto zugeordnet" : ok+" Fotos zugeordnet")+(bad ? ", "+bad+" nicht lesbar" : "") : "Fotos konnten nicht gelesen werden", false);
    if(!RN) return; RN.ph = null; if(RN.phOnly) rnClose(); else { RN.step = "done"; rnRender(); } }); }
function rnPhAct(a, el){ if(!RN) return false; var i = el ? +el.getAttribute("data-i") : -1;
  if(a==="rnphtg"){ var x = RN.ph && RN.ph.items[i]; if(!x) return true; x.on = !x.on; el.classList.toggle("on", x.on); el.setAttribute("aria-pressed", String(x.on));
    var n = RN.ph.items.filter(function(q){ return q.on; }).length, b = document.querySelector("#rnPop [data-act=rnphok]"); if(b){ b.disabled = !n; b.textContent = n===1 ? "1 Foto übernehmen" : n+" Fotos übernehmen"; } return true; }
  if(a==="rnphok"){ rnPhApply(); return true; }
  if(a==="rnphback"){ if(RN.step==="phsave") return true; RN.ph = null; if(RN.phOnly) rnClose(); else { RN.step = "done"; rnRender(); } return true; }
  return false; }
