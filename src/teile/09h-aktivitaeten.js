/* ---------- Letzte Aktivitäten auf Reise- und Zielseite (Ferdinand 08.12.2026) ----------
   Ereignisse: Ort hinzugefügt, Foto hinzugefügt, Kommentar, Bewertung, Besuch abgehakt, Beitritt.
   Eigene Änderungen werden beim Speichern erkannt (Vergleich mit dem letzten Serverstand BASE) und in t.akt
   abgelegt: {schlüssel: {t:"pl"|"ph"|"vs"|"rt"|"jn", by, at, p (Ort), ph (Foto), v (Bewertung)}}. Feste Schlüssel
   (z. B. "pl_<Ort>") → jedes Ereignis nur einmal. Kommentare kommen live aus trips/{id}/comments (+pcomments für Mitreisende).
   Sichtbarkeit: Mitreisende alles; Beobachter nur, was sie ohnehin sehen (pubOf entfernt Einträge zu Privatem,
   Einträge ohne sichtbaren Ort/Foto werden nicht angezeigt). Antippen führt zur Stelle. */
var AKMAX = 60, AKALL = {}, AKC = {}, akUn = null, akTid = "";
function akJoinGet(){ try { return JSON.parse(lsGet("rp-akjoin") || "{}") || {}; } catch(e){ return {}; } }
function akJoinMark(id){ var j = akJoinGet(); j[id] = 1; lsSet("rp-akjoin", JSON.stringify(j)); }
// beim Speichern: eigene, noch nicht übertragene Änderungen als Ereignisse festhalten
function aktScan(){
  if(!acct.user) return; var me = acct.user.uid, now = Date.now(), J = null;
  Object.keys(S.trips).forEach(function(id){ var t = S.trips[id], B = BASE[id]; if(!t || !B || t.arch || isViewerOf(id)) return;
    var add = {}, P0 = t.places || {}, PB = B.places || {}, put = function(k, e){ e.by = me; e.at = now; add[k] = e; };
    Object.keys(P0).forEach(function(pid){ var p = P0[pid]; if(p && p.k!=="hotel" && !PB[pid]) put("pl_"+pid, {t:"pl", p:pid}); });
    var PhB = {}; Object.keys(B.photos||{}).forEach(function(pid){ (B.photos[pid]||[]).forEach(function(x){ PhB[x] = 1; }); });
    Object.keys(t.photos||{}).forEach(function(pid){ (t.photos[pid]||[]).forEach(function(x){ if(!PhB[x]) put("ph_"+x, {t:"ph", p:pid, ph:x}); }); });
    Object.keys(t.done||{}).forEach(function(pid){ if(t.done[pid] && !(B.done||{})[pid] && P0[pid] && P0[pid].k!=="hotel") put("vs_"+pid, {t:"vs", p:pid}); });
    var RU = (t.rateU||{})[me] || {}, RB = (B.rateU||{})[me] || {};
    Object.keys(RU).forEach(function(pid){ if(RU[pid] && RU[pid]!==RB[pid] && P0[pid]) put("rt_"+me+"_"+pid, {t:"rt", p:pid, v:RU[pid]}); });
    if(!J) J = akJoinGet(); if(J[id]){ put("jn_"+me, {t:"jn"}); delete J[id]; lsSet("rp-akjoin", JSON.stringify(J)); }
    var ks = Object.keys(add).filter(function(k){ var o = (t.akt||{})[k]; return !o || (add[k].t==="rt" && o.v!==add[k].v); });
    if(!ks.length) return;
    t.akt = t.akt || {}; ks.forEach(function(k){ t.akt[k] = add[k]; });
    var all = Object.keys(t.akt); if(all.length > AKMAX) all.sort(function(a, b){ return (t.akt[b].at||0) - (t.akt[a].at||0); }).slice(AKMAX).forEach(function(k){ delete t.akt[k]; });
  });
}
// für Beobachter: Einträge zu privaten Orten/Fotos entfernen (aus pubOf)
function aktPub(c, S0, H0){ if(!c.akt) return; var hid = {}; Object.keys(H0||{}).forEach(function(x){ hid[x] = 1; }); S0.forEach(function(pid){ ((c.photos||{})[pid]||[]).forEach(function(x){ hid[x] = 1; }); });
  Object.keys(c.akt).forEach(function(k){ var e = c.akt[k]; if(!e || (e.p && S0.indexOf(e.p) > -1) || (e.ph && hid[e.ph])) delete c.akt[k]; }); }
// Zeitpunkt aus der Kennung (uid(): Präfix + Date.now() zur Basis 36 + 4 Zeichen) – für Orte/Fotos von vor dieser Funktion
function akIdAt(id, pre){ if(!id || id.indexOf(pre)!==0) return 0; var n = parseInt(id.slice(pre.length, -4), 36); return n > 1.6e12 && n < Date.now() + 864e5 ? n : 0; }
// Kommentare live, solange Reise-/Zielseite offen ist
function aktWatch(id){ var gid = gidFor(id); if(akTid===gid && akUn) return; aktStop(); akTid = gid;
  if(!fbDb || !acct.user || !KNOWN[gid]) return; var R = {comments:[], pcomments:[]}, uns = [];
  var on = function(col){ return function(qs){ R[col] = qs.docs.map(function(d){ var v = d.data(); return {id:d.id, pid:v.pid||"", text:v.text||"", by:v.by||"", at:v.at||0, re:!!v.replyTo}; });
    AKC[gid] = R.comments.concat(R.pcomments); aktRefresh(id); }; };
  uns.push(tripRef(gid).collection("comments").orderBy("at", "desc").limit(20).onSnapshot(on("comments"), function(){}));
  if(!isViewerOf(id)) uns.push(tripRef(gid).collection("pcomments").orderBy("at", "desc").limit(20).onSnapshot(on("pcomments"), function(){}));
  akUn = function(){ uns.forEach(function(f){ try { f(); } catch(e){} }); }; }
function aktStop(){ if(akUn){ akUn(); akUn = null; } akTid = ""; }
function aktRefresh(id){ if(typeof RSP!=="undefined" && RSP && RSP.id===id) rspRender(); else if(zOpen===id && !zSetV) zRenderPop(); }
function akPhPlace(t, ph){ var r = ""; Object.keys(t.photos||{}).forEach(function(k){ if((t.photos[k]||[]).indexOf(ph) > -1) r = k; }); return r; }
// alle Einträge einer Reise/eines Ziels, neueste zuerst
function aktList(id){ var t = S.trips[id]; if(!t) return []; var P0 = t.places || {}, A = t.akt || {}, out = [], seen = {};
  Object.keys(A).forEach(function(k){ var e = A[k]; if(!e || !e.at) return; if(e.p && !P0[e.p]) return;
    if(e.t==="ph" && ((t.photos||{})[e.p]||[]).indexOf(e.ph) < 0) return; seen[k] = 1; out.push(Object.assign({k:k}, e)); });
  // ältere Orte/Fotos ohne Eintrag: Zeitpunkt aus at (Ziele) oder der Kennung, ohne Person (außer p.by)
  Object.keys(P0).forEach(function(pid){ var p = P0[pid]; if(!p || p.k==="hotel" || seen["pl_"+pid]) return; var at = p.at || akIdAt(pid, "p") || akIdAt(pid, "w");
    if(at) out.push({k:"pl_"+pid, t:"pl", p:pid, at:at, by:p.by||""}); });
  Object.keys(t.photos||{}).forEach(function(pid){ if(!P0[pid]) return; (t.photos[pid]||[]).forEach(function(x){ if(seen["ph_"+x]) return; var at = akIdAt(x, "ph"); if(at) out.push({k:"ph_"+x, t:"ph", p:pid, ph:x, at:at, by:""}); }); });
  (AKC[gidFor(id)] || []).forEach(function(c){ if(/^lc:/.test(c.pid) || !c.at) return; var m = /^ph:(.+)$/.exec(c.pid), pid = m ? akPhPlace(t, m[1]) : c.pid;
    if(!pid || !P0[pid]) return; out.push({k:"cm_"+c.id, t:"cm", p:pid, ph:m ? m[1] : "", at:c.at, by:c.by, x:c.text, re:c.re}); });
  out.sort(function(a, b){ return b.at - a.at; });
  // mehrere Fotos derselben Person zum selben Ort kurz hintereinander: ein Eintrag
  var res = []; out.forEach(function(e){ var l = res[res.length-1];
    if(l && e.t==="ph" && l.t==="ph" && l.p===e.p && l.by===e.by && l.at - e.at < 36e5){ l.n = (l.n||1) + 1; return; } res.push(e); });
  return res; }
function akWho(id, u){ if(!u) return ""; if(acct.user && u===acct.user.uid) return "Du"; var n = chName(u); return n && n!=="Freund" ? atn(n) : rsName(gidFor(id), u); }
function aktRowHTML(id, e){ var t = S.trips[id], p = (t.places||{})[e.p] || {}, who = akWho(id, e.by), du = who==="Du", on = "„"+esc(p.n||"Ort")+"“", txt;
  var hat = du ? " hast " : " hat ", w = who ? "<b>"+esc(who)+"</b>" : "";
  if(e.t==="pl") txt = w ? w+hat+on+" hinzugefügt" : on+" hinzugefügt";
  else if(e.t==="ph"){ var f = e.n > 1 ? e.n+" Fotos" : "ein Foto"; txt = w ? w+hat+f+" zu "+on+" hinzugefügt" : (e.n > 1 ? e.n+" Fotos" : "Foto")+" zu "+on+" hinzugefügt"; }
  else if(e.t==="vs") txt = w+(du ? " warst bei " : " war bei ")+on;
  else if(e.t==="rt"){ var RR = RATES.filter(function(r){ return r[0]===e.v; })[0]; txt = w+hat+on+" bewertet"+(RR ? ": <i style=\"color:"+RR[2]+"\">"+RR[1]+"</i>" : ""); }
  else if(e.t==="jn") txt = w+(du ? " bist der " : " ist der ")+(t.ziel ? "Liste beigetreten" : "Reise beigetreten");
  else txt = w+(e.re ? (du ? " hast " : " hat ")+"bei "+on+" geantwortet" : hat+(e.ph ? "ein Foto von "+on : on)+" kommentiert")+(e.x ? ": <q>"+esc(String(e.x).slice(0, 90))+"</q>" : "");
  var ico = {pl:"pin", ph:"camera", vs:"ok", rt:"star", jn:"friends", cm:"comment"}[e.t] || "pin";
  var lead = du ? avHTML("akt-av") : e.by ? chAv(e.by, "akt-av") : "<span class=\"akt-av ico\">"+ic(ico)+"</span>";
  var th = e.t==="ph" ? "<span class=\"akt-th\"><img data-ph=\""+esc(e.ph)+"\" alt=\"\"></span>" : "";
  var go = e.t==="jn" ? "" : " data-act=\"aktgo\" data-trip=\""+esc(id)+"\" data-pid=\""+esc(e.p||"")+"\" data-ph=\""+esc(e.ph||"")+"\"";
  return "<"+(go ? "button type=\"button\"" : "div")+" class=\"akt-row akt-"+esc(e.t)+"\""+go+">"+lead+"<span class=\"akt-tx\"><span>"+txt+"</span><small>"+esc(cmAgo(e.at))+"</small></span>"+th+(go ? "</button>" : "</div>"); }
// Abschnitt unten auf Reise- und Zielseite
function aktHTML(id){ aktWatch(id); var L = aktList(id); if(!L.length) return "";
  var n = AKALL[id] ? 30 : 5;
  return "<div class=\"rsp-hd\"><span>Letzte Aktivitäten</span></div><div class=\"rsp-isl akt-list\">"+L.slice(0, n).map(function(e){ return aktRowHTML(id, e); }).join("")+
    (L.length > 5 ? "<button type=\"button\" class=\"zs-more akt-more\" data-act=\"aktall\" data-trip=\""+esc(id)+"\">"+(AKALL[id] ? "Weniger anzeigen" : "Alle anzeigen")+"</button>" : "")+"</div>"; }
// Antippen: Reise → Ort (bzw. Foto) im Detail über der Reiseseite; Ziel → Ort auf der Karte
function aktGo(t){ var id = t.getAttribute("data-trip"), pid = t.getAttribute("data-pid"), ph = t.getAttribute("data-ph"), tr = S.trips[id]; if(!tr || !pid || !(tr.places||{})[pid]) return;
  if(tr.ziel){ zShow(id, pid); return; }
  tripSwitch(id); if(!P(pid)) return; openJPop(pid, dayOf(pid) || "", ph || null); }
