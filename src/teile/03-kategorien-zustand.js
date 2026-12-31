/* Designsprache „Helles Glas, Pastell-Tage“ (Ferdinand 07.12.2026): Kategorien IMMER grau – Farbe tragen nur die Tage. (Früher je Kategorie eine Farbe.) */
var CATG = "#8E8E93";
var CATCOL = {essen:CATG, cafe:CATG, bar:CATG, kultur:CATG, aussicht:CATG, sight:CATG, park:CATG, shop:CATG, erlebnis:CATG, event:CATG};
var CATS = [["essen","Restaurant"],["cafe","Café & Süßes"],["bar","Bar"],["kultur","Museum & Kunst"],["aussicht","Aussicht"],["sight","Sehenswürdigkeit"],["park","Park & Spaziergang"],["shop","Shopping & Markt"],["erlebnis","Erlebnis & Wellness"],["hotel","Unterkunft"],["event","Event"]];
var CATNAME = {}; CATS.forEach(function(c){ CATNAME[c[0]] = c[1]; });
CATCOL.hotel = CATG;
function icon(c, cls){ if(c==="hotel") return "<svg class=\""+(cls||"")+"\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M2.5 15.5v-10M2.5 12.5h15v3M17.5 12.5V10a2 2 0 0 0-2-2H9v4.5\"/><circle cx=\"5.8\" cy=\"9.6\" r=\"1.6\"/></svg>"; return "<svg class=\""+(cls||"")+"\" aria-hidden=\"true\"><use href=\"#i-"+(CATNAME[c]?c:"sight")+"\"/></svg>"; }
function badge(c, style){ return "<span class=\"ico\" style=\"--cc:"+catCol(c)+";"+(style||"")+"\" title=\""+esc(CATNAME[c]||"")+"\">"+icon(c)+"</span>"; }
var WD = ["So","Mo","Di","Mi","Do","Fr","Sa"], WDL = ["Sonntag","Montag","Dienstag","Mittwoch","Donnerstag","Freitag","Samstag"];
var MON = ["Januar","Februar","März","April","Mai","Juni","Juli","August","September","Oktober","November","Dezember"];
var NYC = {la:40.7420, lo:-73.9890};

// Punkte aus dem Reiseplan-Dokument
var SEED_LISTS = [["l_rest", "Restaurants"], ["l_cafe", "Cafés & Frühstück"], ["l_bar", "Bars"], ["l_akt", "Aktivitäten"], ["l_view", "Aussichtspunkte & Rooftops"], ["l_coffee", "Coffee & Matcha to go"], ["l_shop", "Shopping"], ["l_groc", "Grocery"], ["l_else", "Everything else"]];

/* ---------- Geometrie ---------- */
var LAT0 = 40.73, COS = Math.cos(LAT0*Math.PI/180), KM = 111320;
function wx(lo){ return (lo+74)*COS*KM; }
function wy(la){ return (LAT0-la)*KM; }
function hasLoc(p){ return !!p && typeof p.la==="number" && typeof p.lo==="number"; }
function dist(a,b){
  var R=6371000, r=Math.PI/180, dLa=(b.la-a.la)*r, dLo=(b.lo-a.lo)*r;
  var x=Math.sin(dLa/2)*Math.sin(dLa/2)+Math.cos(a.la*r)*Math.cos(b.la*r)*Math.sin(dLo/2)*Math.sin(dLo/2);
  return 2*R*Math.asin(Math.sqrt(x));
}
function tmin(d){ return d<1800 ? d*1.3/80 : 8 + d*1.3/1000*2.2; }
// Einheiten (Einstellungen › App und Karte): Kilometer oder Meilen, nur auf diesem Gerät
function miles(){ return lsGet("rp-unit")==="mi"; }
function uLbl(){ return miles() ? "mi" : "km"; }
function kmN(k){ return fmtN(miles() ? k*0.621371 : k); }
function fmtDist(m){ if(miles()){ var mi = m/1609.344; return mi<0.1 ? Math.round(m*3.28084/10)*10+" ft" : mi.toFixed(mi<10?1:0).replace(".",",")+" mi"; } return m<950 ? Math.round(m/10)*10+" m" : (m/1000).toFixed(m<10000?1:0).replace(".",",")+" km"; }
// gelöschte Konten: Profil bleibt als „Gelöschter Nutzer“ stehen, Inhalte zeigen diesen Namen ohne „@“
var DELN = "Gelöschter Nutzer";
function atn(n){ return n===DELN ? n : "@"+n; }
function esc(s){ return String(s==null?"":s).replace(/[&<>"']/g,function(c){return {"&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"}[c];}); }
// Bildadresse in src/href: Bilder stammen auch von anderen Personen (Profil, Chat, Entdecken, Stories). Fremde Internet-Adressen nie laden
// (sonst erfährt ein fremder Server, wer das Bild ansieht), Rest immer mit esc
function imgQ(u){ u = String(u==null ? "" : u); return /^\s*([a-z]+:)?[\/\\]{2}/i.test(u) || /^\s*https?:/i.test(u) ? SP_PX : esc(u); }
// Reise aus dem Netz oder einer Datei: Kennungen und Farben landen in HTML-Attributen – Anführungszeichen und spitze Klammern haben dort nichts zu suchen
var TRK = {id:1, of:1, zo:1, zid:1, col:1, hl:1, ph:1, slot:1, list:1};
function tripRein(o){ var bad = /["<>]/, weg = function(x){ return x.replace(/["<>]/g, ""); };
  if(Array.isArray(o)){ o.forEach(function(v, i){ if(typeof v==="string"){ if(bad.test(v)) o[i] = weg(v); } else if(v && typeof v==="object") tripRein(v); }); return o; }
  Object.keys(o).forEach(function(k){ var v = o[k], n = k; if(bad.test(k)){ delete o[k]; n = weg(k); if(!n || o[n]!==undefined) return; o[n] = v; }
    if(typeof v==="string"){ if(TRK[k] && bad.test(v)) o[n] = weg(v); } else if(v && typeof v==="object") tripRein(v); });
  return o; }
function $(id){ return document.getElementById(id); }
function lsGet(k){ try { return localStorage.getItem(k); } catch(e){ return null; } }
function lsSet(k,v){ try { localStorage.setItem(k,v); return true; } catch(e){ return false; } }
var NEWIDS = {};   // auf diesem Gerät neu angelegte Orte (für die Standard-Sichtbarkeit, defVisApply)
function uid(p){ var id = p + Date.now().toString(36) + Math.random().toString(36).slice(2,6); if(p==="w" || p==="p") NEWIDS[id] = 1; return id; }

/* ---------- Datum ---------- */
function parseD(s){ var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s||""); return m ? new Date(Date.UTC(+m[1], +m[2]-1, +m[3])) : null; }
function keyD(d){ return d.toISOString().slice(0,10); }
function addD(s, n){ var d = parseD(s); d.setUTCDate(d.getUTCDate()+n); return keyD(d); }
function shortD(s){ var d = parseD(s); return d ? d.getUTCDate()+"."+(d.getUTCMonth()+1)+"." : ""; }
function rangeLabel(a, b){
  var A = parseD(a), B = parseD(b); if(!A || !B) return "";
  if(A.getUTCMonth()===B.getUTCMonth() && A.getUTCFullYear()===B.getUTCFullYear()) return A.getUTCDate()+"."+(a===b ? "" : "–"+B.getUTCDate()+".")+" "+MON[B.getUTCMonth()].slice(0,3)+(B.getUTCMonth()===4 ? "" : ".");
  return shortD(a)+"–"+shortD(b);
}
/* Reise-Status: Option (ohne Termin) · In Planung · Aktuell · Abgeschlossen (Enddatum vorbei) */
var TSTAT = {opt:"Option", plan:"In Planung", now:"Aktuell", done:"Abgeschlossen"};
// fin: von Hand abgeschlossen (Profil › ⋯), gilt auch vor dem Enddatum als abgeschlossen, bleibt bearbeitbar
// reo: von Hand wieder geöffnet (Profil › ⋯), gilt trotz vergangenem Enddatum nicht als abgeschlossen
function tripStatus(t){ if(!t) return "plan"; if(t.fin) return "done"; if(t.opt) return "opt"; var tk = todayKey(); if(!parseD(t.start) || !parseD(t.end)) return "plan"; return t.end < tk && !t.reo ? "done" : t.start <= tk ? "now" : "plan"; }
function tstatHTML(t){ var k = tripStatus(t); return "<em class=\"tst tst-"+k+"\">"+TSTAT[k]+"</em>"; }
// Sortierung: Option-Reisen ans Ende
// laufende Reise (Status „Aktuell“) immer zuerst
function nowFirst(a, b){ return (tripStatus(b)==="now"?1:0) - (tripStatus(a)==="now"?1:0); }
function tripCmp(a, b){ return nowFirst(a, b) || (a.opt?1:0) - (b.opt?1:0) || String(a.start||"").localeCompare(String(b.start||"")); }
function todayKey(){ var n = new Date(); return n.getFullYear()+"-"+String(n.getMonth()+1).padStart(2,"0")+"-"+String(n.getDate()).padStart(2,"0"); }

/* ---------- Zustand (Prototyp: nur dieses Gerät) ---------- */
var KEY = "nyc-karte-proto-v4";
var S; // {trips:{id:trip}, cur:tripId}
function newTripObj(o){
  return Object.assign({id:o.id||uid("t"), name:o.name, start:o.start, end:o.end, arr:o.arr||"", dep:o.dep||"",
          hotels:o.hotels||[], orte:o.orte||[], journal:{}, places:{}, lists:[{id:"l_main", name:"Wunschliste"}], order:{}, done:{}, times:{}}, o.opt ? {opt:true} : {});
}
// Leere Ausgangsreise für neue Konten (ohne Wunschliste und Tagespläne)
function starterTrip(){
  var d0 = todayKey(), d = new Date(d0+"T12:00:00"); d.setDate(d.getDate()+6);
  var d1 = d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0");
  var t = newTripObj({id:"t_start_"+Math.random().toString(36).slice(2,9), name:"Meine Reise", start:d0, end:d1});
  t.starter = true; return t;
}
// Noch keine echte Reise (neues Konto): nur der unsichtbare Platzhalter ist da
function tripHasContent(t){ if(!t) return false; var J = t.journal || {}; return !!(Object.keys(t.places||{}).length || (t.hotels||[]).length || (t.orte||[]).length || Object.keys(t.photos||{}).length || Object.keys(J).some(function(k){ return J[k] && (J[k].text || J[k].hl); })); }
function noTrip(){ var ks = S && S.trips ? Object.keys(S.trips).filter(function(k){ return !S.trips[k].arch && !S.trips[k].ziel; }) : []; return !ks.length || ks.every(function(k){ var t = S.trips[k]; return t.starter && t.seed; }); }
function noTripHTML(){
  return "<div class=\"notrip\"><div class=\"nt-ic\" aria-hidden=\"true\">🧳</div><h2>Noch keine eigene Reise erstellt</h2><p>Lege deine erste Reise an – mit Reiseziel, Zeitraum und Hotel. Danach merkst du dir Orte und planst die Tage.</p>"+
    "<button type=\"button\" class=\"btn\" data-act=\"tripnew\">Erste Reise anlegen</button>"+
    (INVITES.length ? "<button type=\"button\" class=\"btn g\" data-act=\"opentrips\" data-v=\"req\">"+INVITES.length+(INVITES.length===1?" Einladung":" Einladungen")+" ansehen</button>" : "<p class=\"note\">Hat dich jemand zu einer Reise eingeladen? Die Einladung erscheint bei den Mitteilungen und oben im Profil.</p>")+"</div>";
}
var wasNoTrip = false;
function applyNoTrip(){
  var nt = noTrip(); document.body.classList.toggle("notrip", nt);
  if(nt && !wasNoTrip && acct.user) blog("„Noch keine Reise“ angezeigt: Reisen im Speicher "+Object.keys(S.trips||{}).length+", Gate "+(document.body.classList.contains("gated") ? "an" : "aus")+", warten "+!!acct.boot);
  if(nt && !wasNoTrip){ if(map){ try { map.jumpTo({center:[0, 25], zoom:1.2}); } catch(e){} } if(!desktop.matches && typeof setSheet==="function" && sheetState!=="mid") setTimeout(function(){ setSheet("mid"); }, 0); }
  wasNoTrip = nt;
}
function fresh(){
  var t = starterTrip(), s = {trips:{}, cur:t.id};
  t.seed = true; // unveränderter Ausgangsplan: wird nicht ins Konto hochgeladen
  s.trips[t.id] = t;
  return s;
}
// Eine Reise prüfen und bereinigen (auch für Daten aus dem gemeinsamen Speicher)
/* Tagebuch: früheren gemeinsamen Tagestext („• Ort: …“) auf die einzelnen Punkte verteilen */
function migrateJournal(t){
  if(!t.journal) return;
  t.notes = t.notes && typeof t.notes==="object" ? t.notes : {};
  Object.keys(t.journal).forEach(function(dk){
    var J = t.journal[dk]; if(!J || !J.text) return;
    var ids = (t.order||{})[dk] || [], rest = [], cur = null;
    J.text.split("\n").forEach(function(line){
      var m = line.match(/^•\s*(.+?)(?:\s*\(\d{1,2}:\d{2}\))?:\s?(.*)$/), hit = null;
      if(m) ids.forEach(function(id){ var p = t.places[id]; if(p && p.n===m[1].trim()) hit = id; });
      if(hit){ cur = hit; if(m[2].trim()) t.notes[hit] = (t.notes[hit] ? t.notes[hit]+"\n" : "") + m[2].trim(); }
      else { cur = null; rest.push(line); }
    });
    J.text = rest.join("\n").trim();
  });
}
function normTrip(t){
  if(!t || typeof t!=="object" || typeof t.id!=="string" || typeof t.name!=="string") return null;
  tripRein(t);
  var obj = function(o){ return o && typeof o==="object" && !Array.isArray(o) ? o : {}; };
  t.places = obj(t.places); t.order = obj(t.order); t.done = obj(t.done); t.times = obj(t.times); t.journal = obj(t.journal);
  Object.keys(t.places).forEach(function(id){ var p = t.places[id]; if(!p || typeof p.n!=="string") delete t.places[id]; else { p.id = id; if(!CATNAME[p.c]) p.c = "sight"; if(typeof p.la!=="number" || typeof p.lo!=="number"){ delete p.la; delete p.lo; } } });
  t.lists = Array.isArray(t.lists) && t.lists.length ? t.lists.filter(function(l){ return l && typeof l.id==="string" && typeof l.name==="string"; }) : [{id:"l_main", name:"Wunschliste"}];
  if(!t.lists.length) t.lists = [{id:"l_main", name:"Wunschliste"}];
  t.hotels = Array.isArray(t.hotels) ? t.hotels.filter(function(x){ return x && typeof x.n==="string"; }) : [];
  t.orte = Array.isArray(t.orte) ? t.orte.filter(function(x){ return x && typeof x.n==="string"; }) : [];
  if(t.flights!==undefined) t.flights = Array.isArray(t.flights) ? t.flights.filter(flOk) : [];
  // Abschnitts-Listen aus dem PDF (doppelten die Kategorien) zu einer Liste zusammenführen
  var SECT = {}; SEED_LISTS.forEach(function(l){ SECT[l[0]] = 1; });
  if(t.lists.some(function(l){ return SECT[l.id]; })){
    Object.keys(t.places).forEach(function(id){ if(SECT[t.places[id].list]) t.places[id].list = "l_main"; });
    t.lists = [{id:"l_main", name:"Wunschliste"}].concat(t.lists.filter(function(l){ return !SECT[l.id] && l.id!=="l_main"; }));
  }
  var seen = {};
  Object.keys(t.order).forEach(function(dk){ t.order[dk] = (Array.isArray(t.order[dk]) ? t.order[dk] : []).filter(function(id){ if(typeof id!=="string" || !t.places[id] || seen[id]) return false; seen[id]=1; return true; }); });
  if(t.rating && typeof t.rating==="object") Object.keys(t.rating).forEach(function(id){ if(t.rating[id]===5){ t.overrated = t.overrated && typeof t.overrated==="object" ? t.overrated : {}; t.overrated[id] = 1; delete t.rating[id]; } });
  Object.keys(t.places).forEach(function(k){ var q = t.places[k], ro = q && q.of; if(!ro || !t.places[ro]) return;
    if(t.rating && t.rating[k]){ if(!t.rating[ro]) t.rating[ro] = t.rating[k]; delete t.rating[k]; }
    if(t.overrated && t.overrated[k]){ t.overrated[ro] = 1; delete t.overrated[k]; }
    if(t.notes && t.notes[k]){ var a0 = t.notes[ro] || ""; if(a0.indexOf(t.notes[k]) < 0) t.notes[ro] = a0 ? a0+"\n\n"+t.notes[k] : t.notes[k]; delete t.notes[k]; }
    if(t.privN && t.privN[k]){ t.privN[ro] = 1; delete t.privN[k]; } });
  migrateJournal(t); evMigrate(t);
  return t;
}
function load(){
  var s = null;
  try { s = JSON.parse(lsGet(KEY)); } catch(e){ s = null; }
  if(!s || !s.trips || !Object.keys(s.trips).length) return fresh();
  Object.keys(s.trips).forEach(function(k){ if(!normTrip(s.trips[k])) delete s.trips[k]; });
  if(!Object.keys(s.trips).length) return fresh();
  if(!s.trips[s.cur]) s.cur = Object.keys(s.trips)[0];
  return s;
}
var saveWarned = false;
function isViewerOf(id){ var m = META[id]; return !!(acct.user && m && (m.viewers||[]).indexOf(acct.user.uid) > -1); }
/* Rollen einer gemeinsamen Reise: Besitzer · Admin (verwaltet Personen, Name, Status; löscht nicht) · Mitreisende/r · Beobachter */
function isOwnerOf(id){ var m = META[id]; return !!(acct.user && m && m.owner===acct.user.uid); }
function isAdminOf(id){ var m = META[id]; return !!(acct.user && m && !isViewerOf(id) && (m.admins||[]).indexOf(acct.user.uid) > -1); }
// Name, Status, Mitreisende einladen, Rollen: Besitzer und Admins (eigene Reise ohne Konto/Abgleich: immer)
function canManage(id){ var m = META[id]; if(!acct.user || !m || !m.owner) return !(acct.user && isViewerOf(id)); return isOwnerOf(id) || isAdminOf(id); }
// Person u entfernen/Rolle ändern: Besitzer alle außer sich; Admins nur normale Mitreisende und Beobachter
function canManageUid(id, u){ var m = META[id]; if(!acct.user || !m || u===acct.user.uid || u===m.owner) return false; if(isOwnerOf(id)) return true; return isAdminOf(id) && (m.admins||[]).indexOf(u) < 0; }
function roleOf(id, u){ var m = META[id] || {}; return u===m.owner ? "owner" : (m.viewers||[]).indexOf(u) > -1 ? "viewer" : (m.admins||[]).indexOf(u) > -1 ? "admin" : "member"; }
function save(){
  // Beobachter dürfen nichts ändern: eigene Änderung an der Reise zurücknehmen
  if(acct.user && isViewerOf(S.cur) && BASE[S.cur] && tripSig(S.trips[S.cur]||{})!==tripSig(BASE[S.cur])){
    S.trips[S.cur] = JSON.parse(JSON.stringify(BASE[S.cur])); lastLocal[S.cur] = tripSig(S.trips[S.cur]); delete pend[S.cur];
    toast("Du bist Beobachter dieser Reise und kannst nur ansehen und kommentieren.", false);
    setTimeout(function(){ dirty(); renderAll(); }, 0);
  }
  defVisApply();
  rnFreiKeep(); // Reise nachtragen/Freigabe (09i-nachtragen.js)
  aktScan(); // Letzte Aktivitäten (09h-aktivitaeten.js)
  var js = JSON.stringify(S);
  if(!lsSet(KEY, js)){
    // Speicher voll: Zwischengespeichertes opfern, das sich wieder laden lässt (Fußwege, ÖPNV-Routen, Öffnungszeiten, Fährwege – die letzten drei seit 31.12.2026), der Plan hat Vorrang
    var frei = ["nyc-walk-cache", "rp-ext", "rp-oh", "rp-ferry-paths"].some(function(k){ try { localStorage.removeItem(k); } catch(e){} return lsSet(KEY, js); });
    if(!frei && !saveWarned){ saveWarned = true; toast("Speichern fehlgeschlagen: Gerätespeicher voll. Sichere den Plan unter „Reise“ als Datei.", false); }
  }
  pushSoon();
  acctTrack();
  recSyncSoon();
}
