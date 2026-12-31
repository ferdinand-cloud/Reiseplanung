/* ---------- Speicherkonzept (Ferdinand 17.12.2026): Web-App zeigt im Chat nur Text der letzten 30 Tage ----------
   Chat-Fotos und Sprachnachrichten leben dauerhaft auf den iPhones (wie WhatsApp); der Server hält sie nur 30 Tage.
   Die Web-App zeigt Chat-Fotos daher nur unscharf (Blurhash `al[i].bh`, sonst die kleine Vorschau `th` weichgezeichnet)
   mit „In der App öffnen · 30 Tage verfügbar“; Fotos und Sprachnachrichten senden nur in der App.
   Eingeschaltet erst mit dem Wechsel der iPhone-App auf TestFlight (Entscheidungskarte); bis dahin aus.
   Zum Prüfen: localStorage rp-chtxt = "1". Übersicht: docs/SPEICHERKONZEPT.md */
var CHTXT_AN = false, CHTXT_TAGE = 30;
function chNurText(){ if(CHTXT_AN) return true; try { return localStorage.getItem("rp-chtxt")==="1"; } catch(e){ return false; } }
function chTxtGrenze(){ return Date.now() - CHTXT_TAGE*864e5; }
/* Nachrichten älter als 30 Tage ausblenden (Nur-Text-Modus) */
function chTxtFilter(L){ if(!chNurText()) return L; var g = chTxtGrenze(); return L.filter(function(m){ return !m.at || m.at >= g; }); }
function chTxtHinweis(){ toast("Fotos und Sprachnachrichten gibt es im Chat nur in der App", false); }
/* Blurhash → kleines Bild (data-URL, 32 px), zwischengespeichert. Algorithmus woltapp/blurhash (MIT). */
var BH_CH = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#$%*+,-.:;=?@[]^_{|}~", BHC = {};
function bh83(s){ var v = 0; for(var i = 0; i < s.length; i++){ var d = BH_CH.indexOf(s[i]); if(d < 0) return NaN; v = v*83 + d; } return v; }
function bhLin(v){ v /= 255; return v <= 0.04045 ? v/12.92 : Math.pow((v + 0.055)/1.055, 2.4); }
function bhSrgb(v){ v = Math.max(0, Math.min(1, v)); return v <= 0.0031308 ? Math.round(v*12.92*255) : Math.round((1.055*Math.pow(v, 1/2.4) - 0.055)*255); }
function bhPow(v, e){ return v < 0 ? -Math.pow(-v, e) : Math.pow(v, e); }
function bhBild(hash, w, h){ var key = hash+"|"+w+"|"+h; if(BHC[key]) return BHC[key];
  if(typeof hash!=="string" || hash.length < 6) return "";
  var sz = bh83(hash[0]), nx = sz % 9 + 1, ny = Math.floor(sz/9) + 1; if(hash.length !== 4 + 2*nx*ny) return "";
  var mx = (bh83(hash[1]) + 1)/166, col = [], i, j;
  for(i = 0; i < nx*ny; i++){ if(i===0){ var v = bh83(hash.slice(2, 6)); col.push([bhLin(v >> 16), bhLin((v >> 8) & 255), bhLin(v & 255)]); }
    else { var q = bh83(hash.slice(4 + i*2, 6 + i*2)); col.push([bhPow((Math.floor(q/361) - 9)/9, 2)*mx, bhPow((Math.floor(q/19) % 19 - 9)/9, 2)*mx, bhPow((q % 19 - 9)/9, 2)*mx]); } }
  var c = document.createElement("canvas"); c.width = w; c.height = h; var x = c.getContext("2d"); if(!x) return ""; var img = x.createImageData(w, h);
  for(var py = 0; py < h; py++) for(var px = 0; px < w; px++){ var r = 0, g = 0, b = 0;
    for(j = 0; j < ny; j++) for(i = 0; i < nx; i++){ var bs = Math.cos(Math.PI*px*i/w)*Math.cos(Math.PI*py*j/h), f = col[i + j*nx]; r += f[0]*bs; g += f[1]*bs; b += f[2]*bs; }
    var o = 4*(px + py*w); img.data[o] = bhSrgb(r); img.data[o+1] = bhSrgb(g); img.data[o+2] = bhSrgb(b); img.data[o+3] = 255; }
  x.putImageData(img, 0, 0); return (BHC[key] = c.toDataURL("image/png")); }
/* Fotoalbum im Nur-Text-Modus: unscharf, Antippen zeigt den Hinweis statt der Galerie */
function chAlTxtHTML(m, extra){ var al = m.al || [], n = al.length; if(!n) return "";
  var show = al.slice(0, 4), cls = n===1 ? "n1" : n===2 ? "n2" : n===3 ? "n3" : "n4";
  return "<div class=\"ch-al ch-alb "+cls+"\">"+show.map(function(it, i){ var r = it.w && it.h ? it.w/it.h : 1, bw = r >= 1 ? 32 : Math.max(8, Math.round(32*r)), bhh = r >= 1 ? Math.max(8, Math.round(32/r)) : 32, src = it.bh ? bhBild(it.bh, bw, bhh) : "";
    return "<button type=\"button\" class=\"ch-alc\" data-act=\"chaltxt\" aria-label=\"Foto – in der App öffnen\""+(n===1 && it.w && it.h ? " style=\"aspect-ratio:"+Math.max(0.6, Math.min(1.8, it.w/it.h)).toFixed(3)+"\"" : "")+">"+
      (src ? "<img src=\""+imgQ(src)+"\" alt=\"\">" : it.th ? "<img class=\"ch-blur\" src=\""+esc(it.th)+"\" alt=\"\">" : "")+(i===3 && n > 4 ? "<b>+"+(n-4)+"</b>" : "")+"</button>"; }).join("")+
    "<span class=\"ch-alhint\">"+ic("phone", "ii")+"In der App öffnen · 30 Tage verfügbar</span>"+(extra || "")+"</div>"; }
/* Sprachnachricht im Nur-Text-Modus */
function chVoTxtHTML(m, tm){ return "<div class=\"ch-bub ch-votxt\"><button type=\"button\" class=\"ch-votb\" data-act=\"chaltxt\">"+ic("mic", "ii")+"Sprachnachricht · in der App anhören</button>"+(tm || "")+"</div>"; }
