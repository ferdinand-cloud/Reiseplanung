/* ---------- REGEL Symbole filigran (Ferdinand 08.12.2026, regel-symbole-filigran):
   Linien-Symbole haben eine feste Strichstärke in echten Bildschirm-Pixeln, egal wie groß das Symbol ist und welches Raster (viewBox 20/24) es hat:
   im Text (≤ 16 px) 1,0 · Listen (≤ 21 px) 1,1 · alles Größere (Leiste, Kartenknöpfe, runde Knöpfe, Plus-Fächer) 1,25 px.
   Gewählt (aktiver Reiter) = gefüllt statt kräftiger (CSS). Ausnahme: weiße Symbole auf Fotos/Stories bleiben 1,8 px.
   Umsetzung: für jedes Symbol (svg mit stroke="currentColor", auch <use> auf <symbol>) wird die Stärke in Rastereinheiten als --sw gesetzt
   (px × Raster / Breite). Kein vector-effect (auf iOS unzuverlässig). Neue/eingeblendete Symbole erfasst der MutationObserver vor dem Zeichnen,
   die Breite kommt aus dem berechneten Stil (Animationen mit transform verfälschen sie nicht). ---------- */
var SYM_PX = {t:1, l:1.1, g:1.25, f:1.8};
// Fotos, Stories, Highlights, Entdecken-Vollbild: weiße Symbole mit Schatten bleiben kräftiger
var SYM_FOTO = "#pvLayer,#stV,#hlSt,.dcv,.dc-side,.pv-iv,.dhi.ph,.ms-b";
// immer „größer“, auch wenn die Leiste klein wird (kleine Kapsel, Symbole 19 px)
var SYM_G = ".tabbar";
// keine Bedien-Symbole: Navigation unterwegs (Abbiegepfeile), Demo-Bilder
var SYM_AUS = ".nav-ui,.nh-ring,.nh-ap,.no-arr,.nav-pi,.dm-mock,.mzh-map,.mzl-map,.gi-map,#ov,#base";
function symIs(s){
  if(s._symNo) return false;
  if(!(s.getAttribute("stroke")==="currentColor" || s.querySelector("[stroke=currentColor],use"))){ s._symNo = 1; return false; }
  if(s.closest(SYM_AUS) || s.parentNode && s.parentNode.closest && s.parentNode.closest("svg")){ s._symNo = 1; return false; }
  return true;
}
function symVb(s){
  if(s._symVb) return s._symVb;
  var vb = s.viewBox && s.viewBox.baseVal, w = vb && vb.width;
  if(!w){ var u = s.querySelector("use"), id = u && (u.getAttribute("href") || u.getAttribute("xlink:href") || ""), sy = id.charAt(0)==="#" && document.getElementById(id.slice(1));
    var v2 = sy && sy.viewBox && sy.viewBox.baseVal; w = v2 && v2.width; }
  return (s._symVb = w || 0);
}
function symFoto(s){
  if(s.closest(SYM_FOTO)) return true;
  // allgemein: weißes Symbol mit Schlagschatten (liegt auf einem Bild)
  var c = getComputedStyle(s).color; if(!/^rgba?\(25[0-5], 25[0-5], 25[0-5]/.test(c)) return false;
  for(var e = s, i = 0; e && i < 3; e = e.parentElement, i++){ if(/drop-shadow/.test(getComputedStyle(e).filter)) return true; }
  return false;
}
function symOne(s){
  if(!symIs(s)) return;
  var cs = getComputedStyle(s), w = parseFloat(cs.width), h = parseFloat(cs.height);
  if(!(w > 0)) return;                                       // ausgeblendet: später, wenn sichtbar
  var vb = symVb(s); if(!vb) return;
  var z = Math.max(w, h || 0), k = symFoto(s) ? "f" : s.closest(SYM_G) ? "g" : z <= 16 ? "t" : z <= 21 ? "l" : "g";
  var sw = (SYM_PX[k] * vb / w).toFixed(3);
  if(s._symSw===sw) return;
  s._symSw = sw; s.setAttribute("data-sw", k); s.style.setProperty("--sw", sw);
  if(!s._symRo && symRo){ s._symRo = 1; symRo.observe(s); }
}
// Größe ändert sich ohne Änderung im DOM (Übergänge, kleine Kapsel): neu rechnen. Entfernte Symbole melden Größe 0 → nicht mehr beobachten.
var symRo = window.ResizeObserver ? new ResizeObserver(function(es){
  for(var i = 0; i < es.length; i++){ var s = es[i].target;
    if(!s.isConnected){ symRo.unobserve(s); s._symRo = 0; continue; }
    symOne(s); }
}) : null;
// neu = nur noch nicht erfasste Symbole (Stil-Änderungen laufen bei Animationen je Bild – dort nicht alles neu messen)
function symScan(root, neu){
  if(!root || root.nodeType!==1) return;
  if(root.tagName==="svg" || root.tagName==="SVG"){ if(!neu || !root._symSw) symOne(root); return; }
  var l = root.getElementsByTagName("svg");
  for(var i = 0; i < l.length; i++){ if(!neu || !l[i]._symSw) symOne(l[i]); }
}
var symMo = new MutationObserver(function(ms){
  var all = false, set = [], neu = [];
  for(var i = 0; i < ms.length && !all; i++){ var m = ms[i], t = m.target;
    if(m.type==="attributes"){ if(t._symSw && m.attributeName==="style") continue;   // eigenes --sw
      if(t===document.body || t===document.documentElement) all = true; else (m.attributeName==="style" ? neu : set).push(t); }
    else for(var j = 0; j < m.addedNodes.length; j++){ var n = m.addedNodes[j]; if(n.nodeType===1) set.push(n.closest && n.closest("svg") || n); }
  }
  if(all){ symScan(document.body); return; }
  for(var q = 0; q < set.length; q++) symScan(set[q]);
  for(var r = 0; r < neu.length; r++) symScan(neu[r], true);
});
symMo.observe(document.documentElement, {childList:true, subtree:true, attributes:true, attributeFilter:["hidden","class","style","open"]});
window.addEventListener("resize", function(){ symScan(document.body); });
symScan(document.body);
