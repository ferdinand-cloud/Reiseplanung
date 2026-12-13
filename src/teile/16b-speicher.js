/* ---------- Restliche Bilder und Töne in Cloud Storage (13.12.2026, Storage-Regeln (4), Plan „Fotos nach Storage“ S1–S7) ----------
   Wie die Reisefotos: laden NUR per getBlob über die Regeln, nie getDownloadURL (das wäre ein dauerhaft öffentlicher Link).
   Pfade: chats/{chat}/img/{id} (Chat-Fotos, Nachricht al[i].st = 1), chats/{chat}/vo/{id} (Sprachnachricht, vo.st = 1),
   stories/{besitzer}/{sid} (Story-Dokument st = 1; Sichtbarkeit in den Metadaten der Datei), recs|pub/{uid}/{name} (Empfehlungen),
   profiles/{uid}/{name} (Profilbild, Feld photoSt). Felder mit Bild-Text tragen dann den Verweis "st:<pfad>" statt "data:…".
   Ein <img src="st:…"> irgendwo in der App wird automatisch nachgeladen (stWatchImgs): bereits geladene Bilder sofort, sonst nach getBlob.
   Alte Daten (Base64 in Firestore) liest die App weiter. */
var SPU = {}, SPUP = {}, SPBAD = {}, SP_PX = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7";
function spIs(u){ return typeof u==="string" && u.slice(0, 3)==="st:"; }
function spRef(path){ var s = typeof fstGet==="function" ? fstGet() : null; return s && path ? window.rpStorage.ref(s, path) : null; }
// Pfad → Objekt-URL (zwischengespeichert, gleichzeitige Anfragen teilen sich ein getBlob)
function spLoad(path, max){
  if(SPU[path]) return Promise.resolve(SPU[path]); if(SPUP[path]) return SPUP[path];
  var r = spRef(path); if(!r) return Promise.reject(new Error("Storage nicht verfügbar"));
  return (SPUP[path] = window.rpStorage.getBlob(r, max || 8*1024*1024).then(function(b){ delete SPUP[path]; delete SPBAD[path]; return (SPU[path] = URL.createObjectURL(b)); },
    function(e){ delete SPUP[path]; SPBAD[path] = Date.now(); throw e; })); }
// Bild-Text (data:… oder st:…) → anzeigbare Adresse; sofort, wenn schon geladen
function spSrc(u){ return spIs(u) ? (SPU[u.slice(3)] || u) : u; }
function spUrl(u){ return spIs(u) ? spLoad(u.slice(3)) : Promise.resolve(u || null); }
// Bild-Text → data:-Adresse (für Zeichenflächen/Weitergabe, wo eine Objekt-URL nicht reicht)
function spData(u){ if(!spIs(u)) return Promise.resolve(u || null); var r = spRef(u.slice(3)); if(!r) return Promise.resolve(null);
  return window.rpStorage.getBlob(r, 8*1024*1024).then(blob2d, function(){ return null; }); }
function spPut(path, blob, meta){ var r = spRef(path); if(!r) return Promise.reject(new Error("Storage nicht verfügbar")); return window.rpStorage.uploadBytes(r, blob, meta || {contentType:"image/jpeg"}); }
function spDel(path){ var r = spRef(path); if(!r) return Promise.resolve(); return window.rpStorage.deleteObject(r).then(function(){ var u = SPU[path]; delete SPU[path]; if(u) try { URL.revokeObjectURL(u); } catch(e){} },
  function(e){ if(e && e.code==="storage/object-not-found") return; throw e; }); }
function spOn(){ return ST_ON && !!(typeof fstGet==="function" && fstGet()); }
// Dateiname aus dem Inhalt (SHA-256, 32 Zeichen): gleiches Bild = gleiche Datei, kein doppeltes Hochladen
function spHash(blob){ return blob.arrayBuffer().then(function(a){ return crypto.subtle.digest("SHA-256", a); }).then(function(h){
  return Array.prototype.map.call(new Uint8Array(h).slice(0, 16), function(x){ return ("0"+x.toString(16)).slice(-2); }).join(""); }); }
// Bild-Kreise/Fotos mit src="st:…" nachladen. Läuft als MutationObserver (Mikroaufgabe, vor dem nächsten Zeichnen),
// ein schon geladenes Bild erscheint daher ohne Flackern; sonst zuerst ein leerer Platzhalter.
function spFixImg(im){
  var s = im.getAttribute("src"); if(!spIs(s)) return; var p = s.slice(3);
  if(SPU[p]){ im.src = SPU[p]; return; }
  im.setAttribute("data-st", p); im.src = SP_PX; im.classList.add("st-ld");
  spLoad(p).then(function(u){ if(im.getAttribute("data-st")!==p) return; im.removeAttribute("data-st"); im.classList.remove("st-ld"); im.src = u; },
    function(){ if(im.getAttribute("data-st")!==p) return; im.classList.remove("st-ld"); im.classList.add("st-x"); }); }
function spScan(n){ if(!n || n.nodeType!==1) return; if(n.tagName==="IMG"){ spFixImg(n); return; }
  if(n.firstElementChild){ var L = n.querySelectorAll("img[src^='st:']"); for(var i = 0; i < L.length; i++) spFixImg(L[i]); } }
(function spWatchImgs(){
  if(typeof MutationObserver!=="function") return;
  new MutationObserver(function(ms){ for(var i = 0; i < ms.length; i++){ var m = ms[i];
    if(m.type==="attributes"){ if(m.target.tagName==="IMG") spFixImg(m.target); continue; }
    for(var j = 0; j < m.addedNodes.length; j++) spScan(m.addedNodes[j]); } })
    .observe(document.documentElement, {subtree:true, childList:true, attributes:true, attributeFilter:["src"]});
})();
