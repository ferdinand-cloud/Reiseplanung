/* ---------- Reise nachtragen (Paket B1–B3 + B6, Ferdinand 09.12.2026; Entwurf A2 „Ein Blatt“, Zeit je Stadt Variante 2) ----------
   Vergangene Reisen ohne viel Aufwand ergänzen – getrennt von „Neue Reise“ (kein Umschalter Geplant/War schon).
   Ein Bereich von unten #rnPop (wie „Tipps holen“: ganz von unten, deckend, wegwischbar über WEG):
   - main: 1. Name (einzige Pflicht), 2. besuchte Städte/Regionen/Länder (Photon, Kapseln), 3. Wann? Jahr-Kapseln + „Genauer“;
           mit Städten: EINE Insel – oben „Ganze Reise“ (kräftiger, aus den Städten berechnet oder von Hand), darunter die Städte eingerückt mit eigener Zeit.
   - time: Zeit für die ganze Reise oder eine Stadt: Jahr + Genauer (Jahreszeit · Monate (mehrere) · Zeitraum von–bis).
   - list: „Mehrere auf einmal“ – eine Zeile je Reise, feste Regeln (Jahr, Jahreszeit, Monat, Ort) → prev: Vorschau mit Haken.
   - done: „Reise angelegt“ – Wer sieht die Reise (Privat · Freunde · Alle, vorgewählt Privat), Jetzt füllen, Fertig.
   Datenmodell: Reise mit nach:1 + fin:true (Status abgeschlossen), ohne start/end (außer genauer Zeitraum ≤ 60 Tage),
   ungefähre Zeit pz {y, y2?, s?(fr|so|he|wi), m?[1–12], a?, b?(ISO), auto?}; je Stadt in orte[i].pz.
   Freigabe (B6): t.frei "f" | "a" gibt alle Orte frei (pubP/pubA), einzeln private Orte (privP) bleiben privat; später nachgetragene Orte folgen (rnFreiKeep in save). */
var RN = null;
var RN_S = {fr:"Frühling", so:"Sommer", he:"Herbst", wi:"Winter"}, RN_SM = {fr:[3, 4, 5], so:[6, 7, 8], he:[9, 10, 11], wi:[12, 1, 2]};
var RN_MS = ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"];
function rnNowY(){ return new Date().getFullYear(); }
function rnMa(m){ var n = MON[m-1] || ""; return n.length > 4 ? n.slice(0, 3)+"." : n; }
function rnIso(d){ return d.getUTCFullYear()+"-"+String(d.getUTCMonth()+1).padStart(2, "0")+"-"+String(d.getUTCDate()).padStart(2, "0"); }
function rnHas(z){ return !!(z && (z.y || z.s || (z.m && z.m.length) || (z.a && z.b))); }
/* Anzeige der ungefähren Zeit: „2015“, „Sommer 2015“, „Juli 2015“, „Juli – Aug. 2015“, „12.–19. Juli 2015“ */
function rnLbl(z){
  if(!z) return ""; var A = parseD(z.a), B = parseD(z.b);
  if(A && B){ var ya = A.getUTCFullYear(), yb = B.getUTCFullYear(), ma = A.getUTCMonth(), mb = B.getUTCMonth();
    if(ya!==yb) return A.getUTCDate()+"."+(ma+1)+"."+ya+" – "+B.getUTCDate()+"."+(mb+1)+"."+yb;
    if(ma===mb) return (A.getUTCDate()===B.getUTCDate() ? "" : A.getUTCDate()+".–")+B.getUTCDate()+". "+MON[mb]+" "+yb;
    return A.getUTCDate()+". "+rnMa(ma+1)+" – "+B.getUTCDate()+". "+rnMa(mb+1)+" "+yb; }
  var y = z.y ? String(z.y)+(z.y2 && z.y2!==z.y ? "–"+z.y2 : "") : "";
  if(z.s && RN_S[z.s]) return RN_S[z.s]+(y ? " "+y : "");
  var m = (z.m||[]).filter(function(x){ return x >= 1 && x <= 12; }).sort(function(a, b){ return a - b; });
  if(m.length===1) return MON[m[0]-1]+(y ? " "+y : "");
  if(m.length){ var run = m.every(function(x, i){ return !i || x===m[i-1]+1; });
    return (run ? rnMa(m[0])+" – "+rnMa(m[m.length-1]) : m.map(rnMa).join(", "))+(y ? " "+y : ""); }
  return y;
}
// Jahr zum Sortieren/Gruppieren (Profil-Zeitleiste): „2015-07“ aus ungefährer Zeit
function rnKey(t){ var z = t && t.pz; if(!z) return ""; if(z.a) return z.a; if(!z.y) return "";
  var m = z.m && z.m.length ? Math.min.apply(null, z.m) : z.s && RN_SM[z.s] ? RN_SM[z.s][0] : 0; return z.y+"-"+String(m || 0).padStart(2, "0")+"-00"; }
function rnTripLbl(t){ if(!t || !t.nach) return ""; var l = rnLbl(t.pz); return l ? "ca. "+l : "Nachgetragen"; }
// Monate einer Zeitangabe (für die Gesamtzeit aus den Städten)
function rnMonths(z){ if(!z) return null; var A = parseD(z.a), B = parseD(z.b);
  if(A && B){ var out = [], y = A.getUTCFullYear(), m = A.getUTCMonth(); for(var i=0;i<14;i++){ out.push(m+1); if(y===B.getUTCFullYear() && m===B.getUTCMonth()) break; m++; if(m > 11){ m = 0; y++; } } return out; }
  if(z.m && z.m.length) return z.m.slice(); if(z.s && RN_SM[z.s]) return RN_SM[z.s].slice(); return null; }
/* Ganze Reise aus den Städten: Jahre (von–bis), Monate vereint, gleiche Jahreszeit bleibt Jahreszeit, alle genau → Zeitraum */
function rnDerive(orte, baseY){
  var zs = orte.map(function(o){ return o.pz && rnHas(o.pz) ? Object.assign({}, o.pz, {y:o.pz.y || (o.pz.a ? +o.pz.a.slice(0, 4) : baseY)}) : null; });
  if(!zs.some(Boolean)) return null;
  var ys = zs.filter(Boolean).map(function(z){ return z.y; }).filter(Boolean); if(baseY && zs.some(function(z){ return !z; })) ys.push(baseY);
  var r = {auto:1}; if(ys.length){ r.y = Math.min.apply(null, ys); var y2 = Math.max.apply(null, ys); if(y2!==r.y) r.y2 = y2; }
  if(zs.every(function(z){ return z && z.a && z.b; })){ r.a = zs.map(function(z){ return z.a; }).sort()[0]; r.b = zs.map(function(z){ return z.b; }).sort().pop(); r.y = +r.a.slice(0, 4); delete r.y2; return r; }
  if(r.y2) return r;
  if(zs.every(function(z){ return z && z.s; }) && zs.every(function(z){ return z.s===zs[0].s; })){ r.s = zs[0].s; return r; }
  if(zs.every(function(z){ return z && rnMonths(z); })){ var u = {}; zs.forEach(function(z){ rnMonths(z).forEach(function(m){ u[m] = 1; }); }); r.m = Object.keys(u).map(Number).sort(function(a, b){ return a - b; }); }
  return r;
}
function rnTripPz(){ if(!RN) return null; if(RN.man && rnHas(RN.pz)) return RN.pz; var d = rnDerive(RN.orte, RN.pz && RN.pz.y); if(d) return d; return RN.pz && RN.pz.y ? {y:RN.pz.y} : null; }

/* ---------- Bereich von unten ---------- */
function rnEl(){ var el = $("rnPop"); if(!el){ el = document.createElement("div"); el.id = "rnPop"; el.className = "acctpop trippop askpop rnpop"; el.hidden = true; document.body.appendChild(el);
    el.addEventListener("click", function(e){ if(e.target===el) rnClose(); });
    el.addEventListener("input", function(e){ var t = e.target; if(!RN || !t) return;
      if(t.id==="rnName") RN.name = t.value;
      else if(t.id==="rnQ"){ RN.q = t.value; rnSearch(); }
      else if(t.id==="rnpQ"){ RN.pq = t.value; rnpSearch(); }
      else if(t.id==="rnpTx"){ RN.ptx = t.value; var bx = el.querySelector("[data-act=rnpltx]"); if(bx) bx.disabled = !RN.ptx.trim(); }
      else if(t.id==="rnTip") RN.rt = t.value;
      else if(t.id==="rnL"){ RN.txt = t.value; var b = el.querySelector("[data-act=rnprev]"); if(b) b.disabled = !RN.txt.trim(); }
    });
    // Datum erst bei „change“ übernehmen (iOS: Neuzeichnen während der Auswahl würde den Kalender schließen)
    el.addEventListener("change", function(e){ var t = e.target; if(!RN || !RN.tz || !t || (t.id!=="rnA" && t.id!=="rnB")) return;
      var z = RN.tz; z[t.id==="rnA" ? "a" : "b"] = t.value; if(z.a && z.b && z.b < z.a){ var x = z.a; z.a = z.b; z.b = x; } if(z.a) z.y = +z.a.slice(0, 4); delete z.s; delete z.m; rnRender(); });
    el.addEventListener("keydown", function(e){ var t = e.target; if(!RN || !t || e.key!=="Enter") return;
      if(t.id==="rnQ"){ e.preventDefault(); var r = RN.res && RN.res[0]; if(r) rnPick(0); else if(RN.q.trim()){ RN.orte.push({n:RN.q.trim().slice(0, 60)}); RN.q = ""; RN.res = []; rnRender(); } }
      else if(t.id==="rnName"){ e.preventDefault(); var q = $("rnQ"); if(q) q.focus(); } }); } return el; }
function rnOpen(o){ o = o || {};
  RN = {step:"main", name:"", orte:[], pz:{}, man:false, q:"", res:[], txt:"", rows:[], back:o.back || ""};
  if(o.id && S.trips[o.id]){ RN.step = "done"; RN.newId = o.id; RN.edit = true; }
  rnRender(true);
  if(RN.step==="main") setTimeout(function(){ var n = $("rnName"); if(n && RN && RN.step==="main") try { n.focus({preventScroll:true}); } catch(e){} }, reduceMotion ? 0 : Math.round(upDur()*1000) + 40); }   // nur am Rechner: am iPhone nimmt kbAutoFocus (09-profil.js) einen Fokus ohne Fingertipp zurück, die Tastatur kommt erst beim Antippen (BEWEGUNG.md Block 2 Nr. 7)
function rnClose(){ var el = $("rnPop"); RN = null; clearTimeout(rnSearch.t); if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden && (!$("askPop") || $("askPop").hidden)) document.body.classList.remove("glass"); }
function rnRender(first){
  if(!RN) return; var el = rnEl(), card = el.querySelector(".ag-card"), same = card && !first && card.getAttribute("data-st")===RN.step;
  var st = same ? card.scrollTop : 0, ae = document.activeElement, kf = same && ae && ae.id && el.contains(ae) ? ae.id : "", ss = kf && ae.selectionStart;
  var ysl = same ? [].map.call(card.querySelectorAll(".rn-yrs"), function(r){ return r.scrollLeft; }) : [];   // Jahr-Leisten springen beim Neuzeichnen nicht zurück
  var h = /^ph/.test(RN.step) ? rnPhHTML() : RN.step==="rate" ? rnpRateHTML() : /^pl/.test(RN.step) ? rnpPlHTML() : RN.step==="time" ? rnTimeHTML() : RN.step==="list" ? rnListHTML() : RN.step==="prev" ? rnPrevHTML() : RN.step==="done" ? rnDoneHTML() : rnMainHTML();
  if(card && !first){ card.innerHTML = h; card.setAttribute("data-st", RN.step); }
  else el.innerHTML = "<div class=\"ag-card sh-card ask-card rn-card\" data-st=\""+RN.step+"\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reise nachtragen\">"+h+"</div>";
  var was = !el.hidden; el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass"); if(!was) shIn(el);
  fillPhotos(el);
  var c2 = el.querySelector(".ag-card"); if(c2) c2.scrollTop = st;
  if(kf && $(kf)) try { $(kf).focus({preventScroll:true}); if(typeof ss==="number" && $(kf).setSelectionRange) $(kf).setSelectionRange(ss, ss); } catch(e){}
  [].forEach.call(el.querySelectorAll(".rn-yrs"), function(r, i){ if(same && ysl[i]!=null){ r.scrollLeft = ysl[i]; var b = r.querySelector(".on"); if(b){ var R = r.getBoundingClientRect(), B = b.getBoundingClientRect(); if(B.left < R.left) r.scrollLeft -= R.left - B.left + 6; else if(B.right > R.right) r.scrollLeft += B.right - R.right + 6; } } else { var on = r.querySelector(".on"); if(on) rnYrScroll(on); } });
}
function rnYrScroll(b){ var r = b.parentNode; if(r && r.scrollWidth > r.clientWidth) r.scrollLeft = Math.max(0, b.offsetLeft - (r.clientWidth - b.offsetWidth)/2); }
var RNPIN = ic("pin"), RNCAL = ic("cal"), RNLOCK = ic("lock");
function rnYears(sel, act, extra){ var h = "", y0 = rnNowY();
  for(var y=y0; y>=y0-60; y--) h += "<button type=\"button\" class=\"rn-yr"+(sel===y ? " on" : "")+"\" data-act=\""+act+"\" data-v=\""+y+"\""+(extra||"")+" aria-pressed=\""+(sel===y)+"\">"+y+"</button>";
  return "<div class=\"rn-yrs\" role=\"group\" aria-label=\"Jahr\">"+h+"</div>"; }
function rnLb(l, r){ return "<div class=\"rn-lb\"><span>"+l+"</span>"+(r ? "<small>"+r+"</small>" : "")+"</div>"; }
function rnPriv(){ return "<p class=\"rn-priv\">"+RNLOCK+"<span><b>Erst nur für dich sichtbar.</b> Freigeben kannst du später – je Reise.</span></p>"; }
function rnMainHTML(){
  var R = RN, h = shHead(shBtn("rnclose"), R.editId ? "Reise bearbeiten" : "Reise nachtragen", "", "<span class=\"sh-sp\"></span>"), y = R.pz && R.pz.y;
  h += "<div class=\"rn-b\">"+rnLb("Name der Reise", "z. B. Roadtrip USA 2024")+
    "<label class=\"rn-f\">"+ic("edit")+"<input id=\"rnName\" type=\"text\" maxlength=\"60\" value=\""+esc(R.name)+"\" placeholder=\"z. B. Roadtrip USA 2024\" autocomplete=\"off\" enterkeyhint=\"next\" aria-label=\"Name der Reise\"></label>";
  h += rnLb("Besuchte Städte", "optional · auch Regionen, Länder")+
    "<div class=\"rn-f rn-chips\">"+R.orte.map(function(o, i){ return "<span class=\"rn-chip\">"+esc(o.n)+"<button type=\"button\" data-act=\"rnodel\" data-i=\""+i+"\" aria-label=\""+esc(o.n)+" entfernen\">"+SHX+"</button></span>"; }).join("")+
    "<span class=\"rn-qw\">"+(R.orte.length ? "" : ic("compass"))+"<input id=\"rnQ\" type=\"search\" value=\""+esc(R.q)+"\" placeholder=\""+(R.orte.length ? "+ Stadt" : "Stadt, Region oder Land suchen")+"\" autocomplete=\"off\" autocapitalize=\"words\" spellcheck=\"false\" enterkeyhint=\"search\" aria-label=\"Stadt suchen\"></span></div>"+
    "<div class=\"rn-res\" id=\"rnRes\">"+rnResHTML()+"</div>";
  h += rnLb("Wann?", "optional · Jahr genügt")+rnYears(y, "rnyear");
  var tz = rnTripPz(), tl = rnLbl(tz);
  // Zeit: ohne Städte eine Zeile „Genauer“; mit Städten EINE Insel – Ganze Reise oben, Städte eingerückt darunter (Variante 2, Ferdinand 09.12.)
  if(!R.orte.length) h += "<div class=\"rn-isl\"><button type=\"button\" class=\"rn-row rn-all\" data-act=\"rntime\" data-i=\"-1\"><span class=\"rn-ri\">"+RNCAL+"</span><span class=\"rn-rt\"><b>Genauer</b><small>"+(R.man && rnHas(R.pz) && (R.pz.s || (R.pz.m||[]).length || R.pz.a) ? esc(tl) : "Jahreszeit, Monate oder Zeitraum")+"</small></span><em class=\"rn-chev\">"+ic("chev")+"</em></button></div>";
  else { h += "<div class=\"rn-isl rn-tree\"><button type=\"button\" class=\"rn-row rn-all\" data-act=\"rntime\" data-i=\"-1\"><span class=\"rn-ri\">"+RNCAL+"</span><span class=\"rn-rt\"><b>Ganze Reise</b><small>"+(R.man ? "von Hand" : tz && tz.auto ? "aus den Städten" : y ? String(y) : "Zeit wählen")+"</small></span><span class=\"rn-v\">"+(tl && (R.man || (tz && tz.auto)) ? esc(tl) : "Genauer")+"</span><em class=\"rn-chev\">"+ic("chev")+"</em></button>";
    h += "<div class=\"rn-sub\">"+R.orte.map(function(o, i){ var l = o.pz && rnHas(o.pz) ? rnLbl(Object.assign({}, o.pz, {y:o.pz.y || (o.pz.a ? 0 : y)})) : "";
      return "<button type=\"button\" class=\"rn-row rn-city\" data-act=\"rntime\" data-i=\""+i+"\"><i class=\"rn-dot\" aria-hidden=\"true\"></i><span class=\"rn-rt\"><b>"+esc(o.n)+"</b>"+(o.sub ? "<small>"+esc(o.sub)+"</small>" : "")+"</span><span class=\"rn-v"+(l ? "" : " lo")+"\">"+(l ? esc(l) : "Zeit wählen")+"</span><em class=\"rn-chev\">"+ic("chev")+"</em></button>"; }).join("")+"</div></div>"; }
  if(R.editId) h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnsave\">Sichern</button></div>";
  else h += rnPriv()+"<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnsave\">Reise anlegen</button>"+
    "<button type=\"button\" class=\"rn-alt\" data-act=\"rnlist\">"+ic("stops")+"<span>Mehrere auf einmal</span></button></div>";
  return h;
}
function rnResHTML(){ if(!RN || !RN.q.trim()) return ""; if(!RN.res.length) return RN.busy ? "<p class=\"rn-hint\">Suche …</p>" : "<p class=\"rn-hint\">Nichts gefunden – mit Eingabe übernehmen</p>";
  return "<div class=\"rn-isl\">"+RN.res.map(function(r, i){ return "<button type=\"button\" class=\"rn-row rn-hit\" data-act=\"rnpick\" data-i=\""+i+"\"><span class=\"rn-ri\">"+(r.ty==="Land" ? ic("globe") : RNPIN)+"</span><span class=\"rn-rt\"><b>"+esc(r.n)+"</b><small>"+esc(r.sub)+"</small></span></button>"; }).join("")+"</div>"; }
var RN_TY = {country:"Land", state:"Region", county:"Region", region:"Region", province:"Region", city:"Stadt", town:"Stadt", village:"Ort", hamlet:"Ort", locality:"Ort", district:"Stadtteil", island:"Insel", archipelago:"Inseln"};
function rnSearch(){ clearTimeout(rnSearch.t); var q = RN && RN.q.trim(); var box = $("rnRes");
  if(!q || q.length < 2){ if(RN) RN.res = []; if(box) box.innerHTML = rnResHTML(); return; }
  RN.busy = true; if(box && !RN.res.length) box.innerHTML = rnResHTML();
  rnSearch.t = setTimeout(function(){ var qq = q;
    // Städte, Regionen und Länder (Ferdinand 09.12.2026): Photon-Ebenen statt nur osm_tag=place
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(qq)+"&limit=6&lang=de&layer=city&layer=locality&layer=district&layer=county&layer=state&layer=country&layer=other").then(function(r){ return r.ok ? r.json() : fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(qq)+"&limit=6&lang=de&osm_tag=place").then(function(x){ return x.json(); }); }).then(function(j){
      if(!RN || RN.q.trim()!==qq) return; var seen = {};
      RN.res = ((j && j.features) || []).map(function(f){ var p = f.properties || {}, c = f.geometry && f.geometry.coordinates;
        var ty = RN_TY[p.type] || RN_TY[p.osm_value] || "Ort", n = p.name || ""; if(!n || !c) return null;
        var sub = [ty, ty==="Land" ? "" : p.country].filter(Boolean).join(" · "), k = n+"|"+sub; if(seen[k]) return null; seen[k] = 1;
        return {n:n, sub:sub, ty:ty, la:+c[1], lo:+c[0], cc:String(p.countrycode||"").toUpperCase().slice(0, 2), land:p.country || ""}; }).filter(Boolean);
      RN.busy = false; var b = $("rnRes"); if(b) b.innerHTML = rnResHTML();
    }).catch(function(){ if(!RN) return; RN.busy = false; var b = $("rnRes"); if(b) b.innerHTML = navigator.onLine ? rnResHTML() : "<p class=\"rn-hint\">Offline – mit Eingabe übernehmen</p>"; });
  }, 280); }
function rnPick(i){ var r = RN && RN.res[i]; if(!r) return; RN.orte.push({n:r.n, sub:r.sub.replace(/^[^·]+· /, r.ty==="Stadt" ? "" : r.ty+" · ").replace(/^Stadt$/, ""), ty:r.ty, la:r.la, lo:r.lo, cc:r.cc, land:r.land}); RN.q = ""; RN.res = []; rnRender();
  var q = $("rnQ"); if(q) try { q.focus({preventScroll:true}); } catch(e){} }

/* Zeit wählen (ganze Reise: i = -1, sonst Stadt i) */
function rnTimeHTML(){
  var R = RN, i = R.ti, o = i >= 0 ? R.orte[i] : null, z = R.tz, baseY = R.pz && R.pz.y, y = z.y || (i >= 0 ? baseY : null), tab = R.tk;
  var h = shHead(shBtn("rnback", true), o ? esc(o.n) : "Ganze Reise", o ? "Wann warst du dort?" : "Wann war die Reise?", shBtn("rnclose"));
  h += "<div class=\"rn-b\">"+rnLb("Jahr")+rnYears(y, "rntyear");
  h += rnLb("Genauer", "optional"+(tab==="m" ? " · mehrere möglich" : ""))+"<div class=\"rn-seg\" role=\"tablist\">"+[["s", "Jahreszeit"], ["m", "Monate"], ["z", "Zeitraum"]].map(function(x){
    return "<button type=\"button\" role=\"tab\" class=\""+(tab===x[0] ? "on" : "")+"\" aria-selected=\""+(tab===x[0])+"\" data-act=\"rntab\" data-v=\""+x[0]+"\">"+x[1]+"</button>"; }).join("")+"</div>";
  if(tab==="s") h += "<div class=\"rn-grid g4\">"+Object.keys(RN_S).map(function(k){ var on = z.s===k; return "<button type=\"button\" class=\"rn-gb"+(on ? " on" : "")+"\" aria-pressed=\""+on+"\" data-act=\"rnseas\" data-v=\""+k+"\">"+RN_S[k]+"</button>"; }).join("")+"</div>";
  else if(tab==="m") h += "<div class=\"rn-grid g4\">"+RN_MS.map(function(l, k){ var on = (z.m||[]).indexOf(k+1) > -1; return "<button type=\"button\" class=\"rn-gb"+(on ? " on" : "")+"\" aria-pressed=\""+on+"\" data-act=\"rnmon\" data-v=\""+(k+1)+"\">"+l+"</button>"; }).join("")+"</div>";
  else { var yy = y || rnNowY(); h += "<div class=\"rn-dts\"><label><small>Von</small><input id=\"rnA\" type=\"date\" value=\""+esc(z.a||"")+"\" min=\""+(yy-1)+"-01-01\" max=\""+(yy+1)+"-12-31\"></label><label><small>Bis</small><input id=\"rnB\" type=\"date\" value=\""+esc(z.b||"")+"\" min=\""+esc(z.a || (yy-1)+"-01-01")+"\" max=\""+(yy+1)+"-12-31\"></label></div>"; }
  var l = rnLbl(Object.assign({}, z, {y:y})); h += "<p class=\"rn-sum\">"+(o ? esc(o.n)+" · " : "")+"<b>"+(l ? esc(l) : "Noch keine Zeit")+"</b></p>";
  h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rntok\">Übernehmen</button>"+
    (rnHas(i >= 0 ? o.pz : (R.man ? R.pz : null)) ? "<button type=\"button\" class=\"rn-alt rn-del\" data-act=\"rntdel\">Zeit entfernen</button>" : "")+"</div>";
  return h;
}
function rnTimeOpen(i){ var R = RN; R.ti = i; var src = i >= 0 ? R.orte[i].pz : R.man ? R.pz : (rnTripPz() || R.pz);
  R.tz = JSON.parse(JSON.stringify(src || {})); delete R.tz.auto; if(i < 0 && !R.tz.y && R.pz.y) R.tz.y = R.pz.y;
  R.tk = R.tz.a ? "z" : R.tz.s ? "s" : "m"; R.step = "time"; rnRender(); }
function rnTimeOk(){ var R = RN, z = R.tz, i = R.ti; Object.keys(z).forEach(function(k){ if(z[k]==null || z[k]==="" || (Array.isArray(z[k]) && !z[k].length)) delete z[k]; });
  if(z.a && !z.b) z.b = z.a; if(z.b && !z.a) z.a = z.b;
  // Jahreszeit/Monat ohne Jahr nicht übernehmen, sondern melden (Ferdinand 11.12.); bei einer Stadt gilt das Jahr der Reise
  if((z.s || (z.m||[]).length) && !z.a && !z.y && !(i >= 0 && R.pz && R.pz.y)){ var yr = document.querySelector("#rnPop .rn-yrs");
    if(yr){ yr.classList.remove("rn-err"); void yr.offsetWidth; yr.classList.add("rn-err"); } toast("Bitte wähle noch ein Jahr – ohne Jahr lässt sich "+(z.s ? "die Jahreszeit" : (z.m.length > 1 ? "die Monate" : "der Monat"))+" nicht übernehmen.", false); return; }
  if(i >= 0){ if(z.y && z.y===R.pz.y && !z.a) delete z.y; if(rnHas(z)) R.orte[i].pz = z; else delete R.orte[i].pz; }
  else { if(rnHas(z) && (z.s || (z.m||[]).length || z.a || !R.orte.length || R.orte.every(function(o){ return !o.pz; }))){ R.pz = z; R.man = !!(z.s || (z.m||[]).length || z.a); } else { R.pz = {y:z.y}; R.man = false; } }
  R.step = "main"; rnRender(); }

/* Anlegen */
function rnMkOrte(list, base){ return list.map(function(o){ var x = {id:o.id || uid("o"), n:String(o.n||"").slice(0, 60), from:"", to:""};
  if(hasLoc(o)){ x.la = o.la; x.lo = o.lo; } if(o.cc) x.cc = o.cc; if(o.land) x.land = o.land; if(o.ty && o.ty!=="Stadt" && o.ty!=="Ort") x.ty = o.ty;
  if(o.pz && rnHas(o.pz)){ x.pz = Object.assign({}, o.pz); if(!x.pz.y && !x.pz.a && base) x.pz.y = base; if(x.pz.a && x.pz.b){ x.from = x.pz.a; x.to = x.pz.b; } }
  return x; }); }
function rnMake(name, orte, pz){
  var t = newTripObj({name:name.slice(0, 60), start:"", end:"", hotels:[], orte:orte});
  t.fin = true; t.nach = 1; if(pz && rnHas(pz)){ t.pz = Object.assign({}, pz); delete t.pz.auto; }
  var A = pz && parseD(pz.a), B = pz && parseD(pz.b); if(A && B && (B - A)/864e5 <= 59){ t.start = pz.a; t.end = pz.b; }
  var curGone = false; Object.keys(S.trips).forEach(function(k){ if(S.trips[k].starter && S.trips[k].seed){ if(k===S.cur) curGone = true; delete S.trips[k]; } });
  S.trips[t.id] = t; if(curGone || !S.trips[S.cur]) S.cur = t.id;
  return t; }
// Orte ohne Lage (aus der Liste) im Hintergrund über Photon finden
function rnGeo(tid){ var t = S.trips[tid]; if(!t || !navigator.onLine) return;
  (t.orte||[]).filter(function(o){ return !hasLoc(o) && o.n; }).forEach(function(o){
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(o.n)+"&limit=1&lang=de&layer=city&layer=locality&layer=state&layer=country").then(function(r){ return r.json(); }).then(function(j){
      var f = j && j.features && j.features[0], c = f && f.geometry && f.geometry.coordinates, t2 = S.trips[tid]; if(!c || !t2) return;
      var x = (t2.orte||[]).filter(function(q){ return q.id===o.id; })[0]; if(!x || hasLoc(x)) return; x.la = +c[1]; x.lo = +c[0];
      var p = f.properties || {}; if(p.countrycode) x.cc = String(p.countrycode).toUpperCase().slice(0, 2); if(p.country) x.land = p.country;
      save(); if(profOpen) renderProfile(); }).catch(function(){}); }); }
function rnSave(){ var R = RN, name = (R.name||"").trim(); if(R.editId){ rnpEditSave(); return; }
  if(!name){ var f = $("rnName"); if(f){ f.parentNode.classList.remove("rn-err"); void f.offsetWidth; f.parentNode.classList.add("rn-err"); try { f.focus(); } catch(e){} } toast("Bitte gib der Reise einen Namen.", false); return; }
  var t = rnMake(name, rnMkOrte(R.orte, R.pz && R.pz.y), rnTripPz()); save(); rnGeo(t.id);
  R.step = "done"; R.newId = t.id; R.edit = false; rnRender(); if(profOpen) renderProfile(); }

/* Mehrere auf einmal: eine Zeile je Reise, feste Regeln */
var RN_SW = {"frühling":"fr", "frühjahr":"fr", "sommer":"so", "herbst":"he", "winter":"wi"};
function rnParse(txt){
  var mon = {}; MON.forEach(function(m, i){ mon[norm(m)] = i+1; mon[norm(m.slice(0, 3))] = i+1; }); mon["sept"] = 9;
  var y0 = rnNowY();
  return String(txt||"").split(/\n+/).map(function(l){ return l.replace(/^[\s\-•*–\d.)]+(?=\D)/, "").trim(); }).filter(Boolean).slice(0, 50).map(function(line){
    var r = {name:line.slice(0, 60), place:"", on:true}, rest = [];
    line.replace(/[,;()]/g, " ").split(/\s+/).forEach(function(w){ var n = norm(w).replace(/[.:]$/, "");
      var ym = /^(19[5-9]\d|20\d\d)$/.exec(n); if(ym && +n <= y0){ r.y = +n; return; }
      if(RN_SW[n]){ r.s = RN_SW[n]; return; } if(mon[n]){ (r.m = r.m || []).push(mon[n]); return; } rest.push(w); });
    var cut = rest.join(" ").split(/\s+(?:mit|und|bei|zu)\s+/i)[0].replace(/^(?:in|nach|im|auf|am)\s+/i, "").trim();   // „Porto mit Anna“ → Porto
    var wd = cut ? cut.split(/\s+/) : [];
    if(wd.length && wd.length <= 3 && !/\b(roadtrip|trip|reise|urlaub|ferien|tour|rundreise|kurztrip|wochenende|städtetrip|staedtetrip)\b/i.test(norm(cut)) && /^[A-ZÄÖÜ]/.test(cut)) r.place = cut;
    if(!r.y) r.on = false; if(r.s && r.m) delete r.s;
    return r; }); }
function rnRowSub(r){ var z = rnLbl({y:r.y, s:r.s, m:r.m}); return r.y ? (r.place || "Nur Name")+" · "+z : (r.place || "Nur Name")+" · Jahr fehlt – bitte wählen"; }
function rnListHTML(){
  var h = shHead(shBtn("rnback", true), "Mehrere Reisen", "Eine Zeile je Reise. Der Name genügt – Stadt und Jahr werden erkannt.", shBtn("rnclose"));
  h += "<div class=\"rn-b\"><textarea id=\"rnL\" rows=\"6\" maxlength=\"4000\" placeholder=\"Lissabon 2015&#10;Sommer 2018 Kroatien&#10;Roadtrip USA 2024\" aria-label=\"Eine Zeile je Reise\">"+esc(RN.txt)+"</textarea>"+
    "<button type=\"button\" class=\"rn-pill\" data-act=\"rnpaste\">"+ic("copy")+"<span>Einfügen</span></button>"+
    "<button type=\"button\" class=\"rn-isl rn-row rn-tavi\" data-act=\"rntavi\"><span class=\"rn-tv\">"+TAVI_IMG+"</span><span class=\"rn-rt\"><b>Einfach erzählen</b><small>„2015 mit Anna in Porto …“</small></span><em class=\"rn-soon\">Kommt bald</em></button>"+
    "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnprev\""+(RN.txt.trim() ? "" : " disabled")+">Vorschau</button></div>";
  return h; }
function rnPrevHTML(){
  var rows = RN.rows, n = rows.filter(function(r){ return r.on; }).length;
  var h = shHead(shBtn("rnback", true), rows.length+(rows.length===1 ? " Zeile" : " Zeilen")+" gelesen", "Antippen zum Ändern. Ohne Haken wird nichts angelegt.", shBtn("rnclose"));
  h += "<div class=\"rn-b\"><div class=\"rn-isl rn-prev\">"+rows.map(function(r, i){
    return "<div class=\"rn-pr\"><button type=\"button\" class=\"rn-row\" data-act=\"rnrow\" data-i=\""+i+"\" aria-pressed=\""+r.on+"\"><span class=\"rn-ini\" style=\"--cc:"+CV_COLS[i % CV_COLS.length]+"\">"+esc(tripInitials(r.place || r.name))+"</span><span class=\"rn-rt\"><b>"+esc(r.name)+"</b><small"+(r.y ? "" : " class=\"warn\"")+">"+esc(rnRowSub(r))+"</small></span><span class=\"ak-ck"+(r.on ? " on" : "")+"\" aria-hidden=\"true\">"+(r.on ? ic("ok") : "")+"</span></button>"+
      (r.y && !r.pick ? "" : rnYears(r.y, "rnryear", " data-i=\""+i+"\""))+"</div>"; }).join("")+"</div>"+
    rnPriv()+"<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnmulti\""+(n ? "" : " disabled")+">"+(n===1 ? "1 Reise anlegen" : n+" Reisen anlegen")+"</button></div>";
  return h; }
function rnMulti(){ var made = []; RN.rows.forEach(function(r){ if(!r.on) return;
    var pz = {y:r.y}; if(r.s) pz.s = r.s; if(r.m) pz.m = r.m; if(!r.y) pz = r.s || r.m ? pz : null;
    var t = rnMake(r.name, r.place ? [{id:uid("o"), n:r.place.slice(0, 60), from:"", to:""}] : [], pz); made.push(t.id); });
  if(!made.length) return; save(); made.forEach(rnGeo); rnClose(); if(!profOpen) openProfile(); else renderProfile();
  toast(made.length===1 ? "1 Reise nachgetragen – nur für dich sichtbar" : made.length+" Reisen nachgetragen – nur für dich sichtbar", false); }

/* Bestätigung + Freigabe (B6) */
function rnDoneHTML(){
  var id = RN.newId, t = S.trips[id]; if(!t) return shHead(shBtn("rnclose"), "Reise", "", "")+"<p class=\"note\">Diese Reise gibt es nicht mehr.</p>";
  var cov = tripCover(id), fr = t.frei || "p", no = (t.orte||[]).length, l = rnLbl(t.pz);
  var h = shHead(shBtn("rnclose"), RN.edit ? "Wer sieht die Reise" : "Reise angelegt", "", "<span class=\"sh-sp\"></span>");
  h += "<div class=\"rn-b\"><div class=\"ak-hero rn-hero\">"+(cov ? "<span class=\"ak-im\"><img data-ph=\""+cov+"\" alt=\"\"></span>" : "<span class=\"ak-im ak-ini\" style=\"--cc:"+tripColor(id)+"\">"+esc(tripInitials(t.name))+"</span>")+
    "<span class=\"ak-ht\"><b>"+esc(t.name)+"</b><small>"+esc([l, no ? no+(no===1 ? " Ort" : " Orte") : ""].filter(Boolean).join(" · ") || "Nachgetragen")+"</small><small>"+(fr==="a" ? "Für alle sichtbar" : fr==="f" ? "Für deine Freunde sichtbar" : "Nur für dich")+"</small></span></div>";
  h += rnLb("Wer sieht die Reise")+"<div class=\"rn-seg rn-frei\" role=\"radiogroup\" aria-label=\"Wer sieht die Reise\">"+[["p", "lock", "Privat"], ["f", "friends", "Freunde"], ["a", "globe", "Alle"]].map(function(x){
    return "<button type=\"button\" role=\"radio\" class=\""+(fr===x[0] ? "on" : "")+"\" aria-checked=\""+(fr===x[0])+"\" data-act=\"rnfrei\" data-v=\""+x[0]+"\">"+ic(x[1])+x[2]+"</button>"; }).join("")+"</div>"+
    "<p class=\"rn-note\">Freigabe zeigt die ganze Reise. Einzelne Orte und Fotos können privat bleiben.</p>";
  if(!RN.edit){ h += rnLb("Jetzt füllen", "geht auch später")+"<div class=\"rn-isl\">"+
      "<button type=\"button\" class=\"rn-row\" data-act=\"rnfill\" data-v=\"ph\"><span class=\"rn-ri\">"+ic("camera")+"</span><span class=\"rn-rt\"><b>Fotos zuordnen</b><small>"+(function(n){ return n ? n+(n===1 ? " Foto" : " Fotos")+" zugeordnet · weitere wählen" : esc(l ? "Bilder aus "+l : "Bilder der Reise"); })(tripPhotos(id).length)+"</small></span><em class=\"rn-chev\">"+ic("chev")+"</em></button>"+
      "<button type=\"button\" class=\"rn-row\" data-act=\"rnfill\" data-v=\"pl\"><span class=\"rn-ri\">"+RNPIN+"</span><span class=\"rn-rt\"><b>Orte nachtragen</b><small>Was du dort besucht hast</small></span><em class=\"rn-chev\">"+ic("chev")+"</em></button></div>";
    h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnclose\">Fertig</button><button type=\"button\" class=\"rn-alt\" data-act=\"rnagain\">"+ic("plus")+"<span>Noch eine nachtragen</span></button>"; }
  else h += "<button type=\"button\" class=\"an-main rn-main\" data-act=\"rnclose\">Fertig</button>";
  return h+"</div>"; }
function rnFreiApply(t, v){ var pb = (acct.user && acct.user.uid) || 1, pr = t.privP || {}; t.pubP = t.pubP || {}; t.pubA = t.pubA || {}; t.freiS = t.freiS || {};
  Object.keys(t.places||{}).forEach(function(k){ var p = t.places[k]; if(!p || p.of || p.k==="hotel") return; t.freiS[k] = 1;
    if(v==="p"){ delete t.pubP[k]; delete t.pubA[k]; return; }
    if(pr[k] || (!t.nach && !(t.done||{})[k])) return;   // privat bleibt privat; geplante Reisen: veröffentlichen erst nach Besuch
    if(!t.pubP[k]) t.pubP[k] = pb; if(v==="a") t.pubA[k] = 1; else delete t.pubA[k]; });
  if(v==="p") delete t.frei; else t.frei = v; }
function rnFrei(id, v){ var t = S.trips[id]; if(!t || (t.frei || "p")===v) return;
  var go = function(){ rnFreiApply(t, v); save(); if(typeof recSyncSoon==="function") recSyncSoon(); if(typeof pubCmSyncSoon==="function") pubCmSyncSoon();
    toast(v==="a" ? "Alle sehen die Reise – private Orte bleiben privat" : v==="f" ? "Deine Freunde sehen die Reise – private Orte bleiben privat" : "Nur noch für dich sichtbar", false); rnRender(); if(profOpen) renderProfile(); if(typeof rspRender==="function" && typeof RSP!=="undefined" && RSP && RSP.id===id) rspRender(); };
  if(v==="a") askConfirm("Für alle sichtbar?", "Alle Nutzer der App sehen die Orte dieser Reise mit deinen Bewertungen. Einzeln private Orte und Fotos bleiben privat. Du kannst das jederzeit zurücknehmen.", "Für alle", go);
  else go(); }
/* in save(): neue Orte einer freigegebenen Reise folgen der Freigabe; nachgetragene Reisen: neue Orte gelten als besucht */
function rnFreiKeep(){ var t = S && S.trips[S.cur]; if(!t || isViewerOf(S.cur)) return;
  if(t.nach) Object.keys(t.places||{}).forEach(function(k){ var p = t.places[k]; if(p && !p.of && p.k!=="hotel" && !(t.freiS||{})[k] && !(t.done||{})[k]){ t.done = t.done || {}; t.done[k] = true; } });
  if(!t.frei){ if(t.nach){ t.freiS = t.freiS || {}; Object.keys(t.places||{}).forEach(function(k){ t.freiS[k] = 1; }); } return; }
  var pb = (acct.user && acct.user.uid) || 1, pr = t.privP || {}; t.freiS = t.freiS || {}; t.pubP = t.pubP || {}; t.pubA = t.pubA || {};
  Object.keys(t.places||{}).forEach(function(k){ var p = t.places[k]; if(!p || t.freiS[k]) return; t.freiS[k] = 1; if(p.of || p.k==="hotel" || pr[k]) return;
    if(!t.pubP[k]) t.pubP[k] = pb; if(t.frei==="a") t.pubA[k] = 1; }); }

function rnAct(a, el){
  if(a==="rnopen"){ rnOpen({back:el && el.getAttribute("data-v") || ""}); return; }
  if(a==="rnfreiopen"){ rnOpen({id:el.getAttribute("data-trip")}); return; }
  if(a==="rnphopen"){ rnPhStart(el.getAttribute("data-trip")); return; }
  if(a.indexOf("rnph")===0){ rnPhAct(a, el); return; }
  if(rnpAct(a, el)) return;
  if(!RN) return; var i = el ? +el.getAttribute("data-i") : -1, v = el ? el.getAttribute("data-v") : "";
  switch(a){
    case "rnclose": rnClose(); break;
    case "rnback": if(RN.step==="prev") RN.step = "list"; else RN.step = "main"; rnRender(); break;
    case "rnodel": RN.orte.splice(i, 1); rnRender(); break;
    case "rnpick": rnPick(i); break;
    case "rnyear": var y = +v; if(RN.pz.y===y){ delete RN.pz.y; } else { RN.pz.y = y; if(RN.man && RN.pz.a){ RN.pz = {y:y}; RN.man = false; } } rnRender(); break;
    case "rntime": rnTimeOpen(i); break;
    case "rntyear": var ty = +v, z = RN.tz; z.y = z.y===ty ? null : ty; if(z.a){ delete z.a; delete z.b; } rnRender(); break;
    case "rntab": RN.tk = v; rnRender(); break;
    case "rnseas": RN.tz.s = RN.tz.s===v ? null : v; delete RN.tz.m; delete RN.tz.a; delete RN.tz.b; rnRender(); break;
    case "rnmon": var m = +v, ms = (RN.tz.m||[]).slice(), k = ms.indexOf(m); if(k > -1) ms.splice(k, 1); else ms.push(m); RN.tz.m = ms.sort(function(a1, b1){ return a1 - b1; }); delete RN.tz.s; delete RN.tz.a; delete RN.tz.b; rnRender(); break;
    case "rntok": rnTimeOk(); break;
    case "rntdel": if(RN.ti >= 0) delete RN.orte[RN.ti].pz; else { RN.pz = {y:RN.pz.y}; RN.man = false; } RN.step = "main"; rnRender(); break;
    case "rnsave": rnSave(); break;
    case "rnlist": RN.step = "list"; rnRender(); setTimeout(function(){ var l = $("rnL"); if(l && RN && RN.step==="list") try { l.focus({preventScroll:true}); } catch(e){} }, 60); break;
    case "rnpaste": if(navigator.clipboard && navigator.clipboard.readText) navigator.clipboard.readText().then(function(x){ if(!RN || !x) return; RN.txt = (RN.txt.trim() ? RN.txt.replace(/\s*$/, "\n") : "")+x.trim(); rnRender(); }).catch(function(){ toast("Einfügen nicht erlaubt – lange ins Feld tippen und „Einsetzen“ wählen", false); });
      else toast("Lange ins Feld tippen und „Einsetzen“ wählen", false); break;
    case "rntavi": toast("Kommt bald: Tavi liest deine Erzählung und schlägt die Reisen vor – du bestätigst.", false); break;
    case "rnprev": RN.rows = rnParse(RN.txt); if(!RN.rows.length) return; RN.step = "prev"; rnRender(); break;
    case "rnrow": var r = RN.rows[i]; if(!r) break; if(!r.y && !r.on){ r.pick = true; } r.on = !r.on; rnRender(); break;
    case "rnryear": var r2 = RN.rows[i]; if(!r2) break; r2.y = +v; r2.on = true; r2.pick = true; rnRender(); break;
    case "rnmulti": rnMulti(); break;
    case "rnfrei": rnFrei(RN.newId, v); break;
    case "rnfill": if(v==="ph"){ rnPhStart(RN.newId); break; }
      var tid = RN.newId; rnClose(); if(!profOpen) openProfile(); if(rspOk(tid)) rspOpen(tid); break;
    case "rnagain": rnOpen({back:RN.back}); break;
  }
}
