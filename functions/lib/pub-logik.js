// ERZEUGT von tools/pub-logik/erzeugen.mjs aus src/teile – nicht von Hand ändern (sonst schlägt der Test fehl).
// Privatsphäre-Filter: öffentliche Fassung einer Reise für Beobachter (wie die App sie schreibt).
/* eslint-disable */
function jclone(o){ return o===undefined ? undefined : JSON.parse(JSON.stringify(o)); }
function privOf(t){ return !!(t && (["privP","privN","privPh","tickets","stayB","flB"].some(function(k){ return t[k] && Object.keys(t[k]).length; }) || obsHid(t).length)); }
function privSet(t){ var P0 = t.privP || {}, out = Object.keys(P0).filter(function(id){ return t.places && t.places[id]; });
  Object.keys(t.places||{}).forEach(function(id){ var q = t.places[id]; if(q && q.of && P0[q.of] && out.indexOf(id)<0) out.push(id); });
  obsHid(t).forEach(function(id){ if(out.indexOf(id)<0) out.push(id); }); return out; }
function pubOf(M){
  var c = jclone(M);
  if(privOf(M)){
    var KP = obsKeep(M), S0 = privSet(M).filter(function(pid){ return !KP[pid]; }), N0 = M.privN || {}, H0 = M.privPh || {};
    Object.keys(KP).forEach(function(pid){ if(c.times) delete c.times[pid]; }); // „Erlebtes und heute“: Stopps von heute ohne Uhrzeit
    if(c.capt){ var hid0 = Object.keys(H0); S0.forEach(function(pid){ hid0 = hid0.concat((M.photos||{})[pid] || []); }); hid0.forEach(function(x){ delete c.capt[x]; }); }
    S0.forEach(function(pid){
      var nm = (c.places[pid]||{}).n || "";
      delete c.places[pid];
      ["done","times","rating","notes","photos"].forEach(function(k){ if(c[k]) delete c[k][pid]; });
      ["rateU","overU"].forEach(function(k){ Object.keys(c[k]||{}).forEach(function(u){ if(c[k][u]) delete c[k][u][pid]; }); });
      Object.keys(c.order||{}).forEach(function(dk){ c.order[dk] = c.order[dk].filter(function(x){ return x!==pid; }); });
      ["legMode","legAlt","legOpt","legLine","via"].forEach(function(k){ Object.keys(c[k]||{}).forEach(function(lk){ if(lk.indexOf(pid)>-1) delete c[k][lk]; }); });
      if(nm) Object.keys(c.journal||{}).forEach(function(dk){ var J = c.journal[dk]; if(!J) return; if(J.hl===nm) delete J.hl;
        if(typeof J.text==="string") J.text = J.text.split("\n").filter(function(l){ return l.indexOf("• "+nm)!==0; }).join("\n"); });
    });
    Object.keys(N0).forEach(function(pid){ if(c.notes) delete c.notes[pid]; });
    aktPub(c, S0, H0); // Letzte Aktivitäten: nichts zu Privatem für Beobachter
    Object.keys(c.photos||{}).forEach(function(pid){ c.photos[pid] = (c.photos[pid]||[]).filter(function(x){ return !H0[x]; }); if(!c.photos[pid].length) delete c.photos[pid]; });
  }
  // Titelbild nur weitergeben, wenn das Foto für Beobachter sichtbar ist (sonst sehen sie das automatische)
  if(c.cover && c.cover.ph){ var cvok = false; Object.keys(c.photos||{}).forEach(function(pid){ if((c.photos[pid]||[]).indexOf(c.cover.ph)>-1) cvok = true; }); if(!cvok) delete c.cover; }
  delete c.privP; delete c.privN; delete c.privPh; delete c.privTo; delete c.tickets; delete c.stayB; delete c.flB; // Tickets und Buchungsdaten (Unterkünfte, Flüge) nur für Mitreisende
  return c;
}
function aktPub(c, S0, H0){ if(!c.akt) return; var hid = {}; Object.keys(H0||{}).forEach(function(x){ hid[x] = 1; }); S0.forEach(function(pid){ ((c.photos||{})[pid]||[]).forEach(function(x){ hid[x] = 1; }); });
  Object.keys(c.akt).forEach(function(k){ var e = c.akt[k]; if(!e || (e.p && S0.indexOf(e.p) > -1) || (e.ph && hid[e.ph])) delete c.akt[k]; }); }
function obsCfg(t){ var c = (t && t.obsV) || {}; return {plan:c.plan || "done", akt:c.akt!==false, ort:c.ort!==false, sum:c.sum!==false}; }
function obsSeenP(t, pid){ if((t.done||{})[pid] || ((t.photos||{})[pid]||[]).length || (t.rating||{})[pid]) return true;
  return Object.keys(t.rateU||{}).some(function(u){ return t.rateU[u] && t.rateU[u][pid]; }); }
function obsHid(t){ if(!t || !t.places) return [];
  // Platzhalter (k "slot") sehen Beobachter nie, auch bei „Alles“ (Ferdinand 11.12.2026)
  var P0 = t.places, slots = Object.keys(P0).filter(function(pid){ return P0[pid] && P0[pid].k==="slot"; }); if(obsCfg(t).plan==="all") return slots;
  var vis = {}; Object.keys(P0).forEach(function(pid){ if(P0[pid] && P0[pid].k!=="slot" && obsSeenP(t, pid)){ vis[pid] = 1; if(P0[pid].of) vis[P0[pid].of] = 1; } });
  return Object.keys(P0).filter(function(pid){ return P0[pid] && !vis[pid]; }); }
function obsKeep(t){ var r = {}; if(!t || obsCfg(t).plan!=="today") return r; var P0 = t.privP || {};
  var hid = obsHid(t); ((t.order||{})[todayKey()]||[]).forEach(function(pid){ var q = t.places[pid]; if(q && hid.indexOf(pid)>-1 && !P0[pid] && !(q.of && P0[q.of]) && q.k!=="hotel") r[pid] = 1; });
  // Kopie eines Orts braucht den Ursprung
  Object.keys(r).forEach(function(pid){ var q = t.places[pid]; if(q.of && hid.indexOf(q.of)>-1 && !P0[q.of]) r[q.of] = 1; }); return r; }
function todayKeyGeraet(){ var n = new Date(); return n.getFullYear()+"-"+String(n.getMonth()+1).padStart(2,"0")+"-"+String(n.getDate()).padStart(2,"0"); }
var HEUTE = null;
function todayKey(){ return HEUTE || todayKeyGeraet(); }
function mitHeute(tag, fn){ HEUTE = tag; try { return fn(); } finally { HEUTE = null; } }
export { pubOf, privOf, privSet, mitHeute };
