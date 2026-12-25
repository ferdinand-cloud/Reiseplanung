/* ---------- Suche im ganzen Verlauf (Ferdinand 25.12.2026, Messenger-Punkt 3: „immer alles“) ----------
   Geladen sind je Chat nur die letzten 100 Nachrichten. Für die Suche (Übersicht und im Chat) holt die App beim ersten Suchen den ganzen Verlauf
   einmal und merkt sich je Nachricht nur Text, Absender und Zeit – im Speicher und auf dem Gerät (IndexedDB „yovamo-suche“, je Konto).
   Danach werden nur noch neue Nachrichten geladen (Lesekosten: jede Nachricht einmal je Gerät). Beim Abmelden wird alles gelöscht.
   Was offen im Verlauf steht (CHMC), gilt immer vor dem Gemerkten: dort ist es neuer (gelöscht, geändert). */
var CHVS = {u:"", m:{}, p:{}, db:null}, CHVSN = 500;
function chVsDb(){ if(CHVS.db) return CHVS.db;
  return (CHVS.db = new Promise(function(res){ var to = setTimeout(function(){ res(null); }, 2000), fin = function(d){ clearTimeout(to); res(d); };
    try { var r = indexedDB.open("yovamo-suche", 1); r.onupgradeneeded = function(){ r.result.createObjectStore("c", {keyPath:"k"}); };
      r.onsuccess = function(){ var d = r.result; d.onversionchange = d.onclose = function(){ try { d.close(); } catch(e){} CHVS.db = null; }; fin(d); }; r.onerror = r.onblocked = function(){ fin(null); }; } catch(e){ fin(null); } })); }
// ohne Gerätespeicher (privater Modus) bleibt es beim Arbeitsspeicher
function chVsTx(mode, fn){ return chVsDb().then(function(d){ if(!d) return null; return new Promise(function(res){ try { var q = fn(d.transaction("c", mode).objectStore("c")); q.onsuccess = function(){ res(q.result); }; q.onerror = function(){ res(null); }; } catch(e){ res(null); } }); }); }
function chVsLeeren(){ var d = CHVS.db; CHVS = {u:"", m:{}, p:{}, db:null}; var weg = function(){ try { indexedDB.deleteDatabase("yovamo-suche"); } catch(e){} };
  if(d) d.then(function(x){ if(x) x.close(); weg(); }); else weg(); }
function chsIc(m){ return m.photo ? "camera" : m.poll ? "poll" : m.doc ? "doc" : m.ct ? "user" : m.trip ? "trip" : "pin"; }
// Verlauf eines Chats bis zur neuesten Nachricht merken; danach steht er in CHVS.m[cid]
function chVsLoad(cid){ var me = acct.user && acct.user.uid; if(!me || !fbDb || !cid) return Promise.resolve(); if(CHVS.u!==me){ CHVS.u = me; CHVS.m = {}; CHVS.p = {}; }
  if(CHVS.p[cid]) return CHVS.p[cid]; var V = CHVS, k = me+"|"+cid, c = CH.byId[cid], neu = Math.max((c && c.last && c.last.at) || 0, (c && c.at) || 0);
  var da = V.m[cid] ? Promise.resolve(V.m[cid]) : chVsTx("readonly", function(s){ return s.get(k); }).then(function(r){ return {bis:(r && r.bis) || 0, L:(r && r.L) || []}; });
  var p = V.p[cid] = da.then(function(o){ V.m[cid] = o; var n0 = o.L.length; o.L = o.L.filter(function(x){ return !chGel(c, x.id); });   // für alle Gelöschtes auch aus dem Gemerkten nehmen
    var alt = o.L.length < n0 ? -1 : o.bis;
    var seite = function(){ return chMsgsCol(cid).orderBy("at").startAfter(o.bis).limit(CHVSN).get().then(function(qs){ if(chAusCache(qs)) return;   // Gerätespeicher ist unvollständig: nichts davon als vollständig merken
      qs.docs.forEach(function(d){ var m = d.data(); m.id = d.id; if(!m.at) return; o.bis = Math.max(o.bis, m.at); if(m.del || m.sys) return; chNorm(m); o.L.push({id:m.id, from:m.from, at:m.at, t:chsText(m), i:m.t ? "" : chsIc(m)}); });
      if(qs.docs.length >= CHVSN && CHVS===V) return seite(); }); };
    return (o.bis && neu <= o.bis ? Promise.resolve() : seite()).then(function(){ if(o.bis!==alt && CHVS===V) chVsTx("readwrite", function(s){ return s.put({k:k, bis:o.bis, L:o.L.map(function(x){ return {id:x.id, from:x.from, at:x.at, t:x.t, i:x.i}; })}); }); }); })
  .catch(function(){}).then(function(){ delete V.p[cid]; });
  return p; }
// alle Chats, höchstens vier gleichzeitig; true = es kam etwas dazu
function chVsAlle(){ var Q = CH.list.map(function(c){ return c.id; }), n0 = chVsSum(), lauf = function(){ var cid = Q.shift(); return cid ? chVsLoad(cid).then(lauf) : null; };
  return Promise.all([lauf(), lauf(), lauf(), lauf()]).then(function(){ return chVsSum()!==n0; }); }
function chVsSum(){ return Object.keys(CHVS.m).reduce(function(a, k){ return a + CHVS.m[k].L.length; }, 0); }
// alle durchsuchbaren Nachrichten eines Chats, älteste zuerst: {id, from, at, t, i}; ohne Ausgeblendetes, Geleertes, Gelöschtes und Blockierte in Gruppen
function chVsList(c, geladen){ if(!c) return []; var hid = chHideOf(c), clr = chClrAt(c), da = {}, ok = function(x){ return !hid[x.id] && !chGel(c, x.id) && (x.at || 0) > clr && !(c.grp && isBlocked(x.from)); };
  var G = (geladen || CHMC[c.id] || []).map(function(m){ da[m.id] = 1; return m; }).filter(function(m){ return !m.del && !m.sys && ok(m); }).map(function(m){ return {id:m.id, from:m.from, at:m.at, t:chsText(m), i:m.t ? "" : chsIc(m)}; });
  var o = CHVS.u===(acct.user && acct.user.uid) && CHVS.m[c.id]; if(!o) return G;
  return o.L.filter(function(x){ return !da[x.id] && ok(x); }).concat(G).sort(function(a, b){ return (a.at || 0) - (b.at || 0); }); }
function chVsHit(x, q){ if(!x.t) return false; if(x.n===undefined) x.n = norm(x.t); return x.n.indexOf(q) > -1; }
