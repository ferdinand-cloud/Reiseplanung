/* ---------- Konto & Abgleich (Firebase: Anmeldung + Firestore) ----------
   Öffentliche Web-Konfiguration; der Zugriff ist über Firestore-Regeln pro Benutzer abgesichert. */
var FB_CFG = {apiKey:"AIzaSyB_s5aiUlwGJXDbte2-ZvvjbhdN1m5BwY0", authDomain:"reiseplan-849ef.firebaseapp.com", projectId:"reiseplan-849ef", storageBucket:"reiseplan-849ef.firebasestorage.app", messagingSenderId:"300621654307", appId:"1:300621654307:web:d62bdc04a06e981bde4496"};
var fb = null, fbDb = null, acct = {user:null, state:"off", msg:"", at:0}, lastLocal = {}, pend = {}, delPend = {}, pushT = null, fbUnsub = null, fbFirst = false;
function tripSig(t){ var c = {}; Object.keys(t).forEach(function(k){ if(k!=="updatedAt") c[k] = t[k]; }); return JSON.stringify(c); }
function acctInitSigs(){ lastLocal = {}; Object.keys(S.trips).forEach(function(id){ lastLocal[id] = tripSig(S.trips[id]); }); }
function acctTrack(){
  if(!S) return;
  var now = Date.now(), changed = false;
  Object.keys(S.trips).forEach(function(id){ var t = S.trips[id], sg = tripSig(t); if(lastLocal[id]!==sg){ if(t.seed && tripHasContent(t)){ delete t.seed; sg = tripSig(t); } lastLocal[id] = sg; t.updatedAt = now; if(!t.seed){ pend[id] = 1; delete delPend[id]; } changed = true; } });
  Object.keys(lastLocal).forEach(function(id){ if(!S.trips[id]){ delete lastLocal[id]; if(KNOWN[id]) delPend[id] = now; delete pend[id]; changed = true; } });
  if(changed){ lsSet(KEY, JSON.stringify(S)); lsSet("rp-pend", JSON.stringify({p:pend, d:delPend})); acctPushSoon(); }
}
function acctPushSoon(){ if(!acct.user) return; clearTimeout(pushT); pushT = setTimeout(acctPush, 600); }
/* Geteilte Reisen: trips/{id} mit Mitgliedern; jedes Mitglied darf lesen und bearbeiten */
function tripRef(id){ return fbDb.collection("trips").doc(id); }
var META = {}, KNOWN = {}, INVITES = [], invUnsub = null;
try { META = JSON.parse(lsGet("rp-meta")||"{}") || {}; } catch(e){ META = {}; } // letzter bekannter Stand (Mitglieder, Rollen), bis der Server antwortet
try { KNOWN = JSON.parse(lsGet("rp-known")||"{}") || {}; } catch(e){ KNOWN = {}; }
function saveKnown(){ lsSet("rp-known", JSON.stringify(KNOWN)); }
function myMail(){ return ((acct.user && acct.user.email) || "").toLowerCase(); }
function gidFor(id){ return id==="t_nyc" ? "t_nyc_"+acct.user.uid.slice(0, 10) : id; }
function renameLocal(){
  Object.keys(S.trips).forEach(function(id){
    var nid = gidFor(id); if(nid===id) return;
    var t = S.trips[id]; delete S.trips[id];
    if(S.trips[nid]) return; // schon vorhanden (z. B. vom Konto)
    t.id = nid; S.trips[nid] = t;
    if(S.cur===id) S.cur = nid;
    [lastLocal, pend, BASE].forEach(function(o){ if(o[id]!==undefined){ o[nid] = o[id]; delete o[id]; } });
  });
  saveBase(); lsSet(KEY, JSON.stringify(S)); lsSet("rp-pend", JSON.stringify({p:pend, d:delPend}));
}
/* Zusammenführen: Basis = letzter gemeinsamer Stand; Änderungen beider Seiten bleiben erhalten */
var BASE = {}; try { BASE = JSON.parse(lsGet("rp-base")||"{}") || {}; } catch(e){ BASE = {}; }
function saveBase(){ lsSet("rp-base", JSON.stringify(BASE)); }
function setBase(id, t){ if(t) BASE[id] = JSON.parse(JSON.stringify(t)); else delete BASE[id]; saveBase(); }
var MAPK = ["hfree","hsIn","dg","places","done","times","journal","order","legMode","legAlt","legOpt","legLine","via","rating","rateU","overU","notes","photos","groups","privP","privN","privPh","privTo","capt","tickets","stayB","stayU","flB","akt"];
/* ---------- Privat: Orte, Notizen und Fotos, die Beobachter nicht bekommen ----------
   Mitreisende lesen und schreiben die vollständige Reise in trips/{id}/priv/data;
   das Reise-Dokument selbst (für Beobachter lesbar) enthält nur den öffentlichen Teil. */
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
// private Teile aus „full“ in einen öffentlichen Stand zurückholen (falls jemand nur den öffentlichen Teil geschrieben hat)
function privReadd(pub, full){
  var r = jclone(pub);
  if(!full || !privOf(full)) return r;
  ["privP","privN","privPh","privTo","tickets","stayB","flB"].forEach(function(k){ if(full[k]) r[k] = Object.assign({}, full[k], r[k]||{}); });
  r.places = r.places || {}; r.order = r.order || {};
  privSet(full).forEach(function(pid){
    if(r.places[pid] && full.times && full.times[pid]!==undefined && !(r.times && r.times[pid]!==undefined)){ r.times = r.times || {}; r.times[pid] = jclone(full.times[pid]); } // „Erlebtes und heute“ ohne Uhrzeit
    if(!full.places[pid] || r.places[pid]) return;
    r.places[pid] = jclone(full.places[pid]);
    ["done","times","rating","notes","photos"].forEach(function(k){ if(full[k] && full[k][pid]!==undefined){ r[k] = r[k] || {}; r[k][pid] = jclone(full[k][pid]); } });
    ["rateU","overU"].forEach(function(k){ Object.keys(full[k]||{}).forEach(function(u){ var fv = full[k][u]; if(!fv || fv[pid]===undefined) return; r[k] = r[k] || {}; r[k][u] = r[k][u] || {}; r[k][u][pid] = fv[pid]; }); });
    Object.keys(full.order||{}).forEach(function(dk){ var fo = full.order[dk], i = fo.indexOf(pid); if(i<0) return; var ro = r.order[dk] = r.order[dk] || []; if(ro.indexOf(pid)>-1) return;
      var j = i-1; while(j>=0 && ro.indexOf(fo[j])<0) j--; ro.splice(j<0 ? 0 : ro.indexOf(fo[j])+1, 0, pid); });
  });
  var pn = {}; privSet(full).forEach(function(pid){ if(full.places[pid]) pn[full.places[pid].n] = 1; });
  Object.keys(full.journal||{}).forEach(function(dk){ var F = full.journal[dk]; if(!F) return; r.journal = r.journal || {}; var J = r.journal[dk] = r.journal[dk] || {};
    if(F.hl && pn[F.hl] && !J.hl) J.hl = F.hl;
    if(typeof F.text==="string"){ var miss = F.text.split("\n").filter(function(l){ return Object.keys(pn).some(function(n){ return l.indexOf("• "+n)===0; }) && (J.text||"").indexOf(l)<0; }); if(miss.length) J.text = (J.text ? J.text+"\n" : "")+miss.join("\n"); } });
  Object.keys(full.privN||{}).forEach(function(pid){ if(full.notes && full.notes[pid]!=null && r.places[pid] && (!r.notes || r.notes[pid]==null)){ r.notes = r.notes || {}; r.notes[pid] = full.notes[pid]; } });
  if(full.capt){ var sp = {}; privSet(full).forEach(function(pid){ ((full.photos||{})[pid]||[]).forEach(function(x){ sp[x] = 1; }); }); Object.keys(full.privPh||{}).forEach(function(x){ sp[x] = 1; });
    Object.keys(sp).forEach(function(x){ if(full.capt[x] && !(r.capt && r.capt[x])){ r.capt = r.capt || {}; r.capt[x] = full.capt[x]; } }); }
  Object.keys(full.photos||{}).forEach(function(pid){ var add = (full.photos[pid]||[]).filter(function(x){ return (full.privPh||{})[x]; }); if(!add.length || !r.places[pid]) return;
    r.photos = r.photos || {}; var a = r.photos[pid] = (r.photos[pid]||[]).slice(); add.forEach(function(x){ if(a.indexOf(x)<0) a.push(x); }); });
  return r;
}
// Stand für Mitreisende: privater Komplettstand, wenn er zum öffentlichen passt, sonst öffentlich + private Teile
function pvCombine(pub, pubUpd, pv, local){
  if(!pub) return pub;
  if(pv && pv.exists && pv.data){ return (pv.updatedAt||0) >= (pubUpd||0) ? jclone(pv.data) : privReadd(pub, pv.data); }
  if(local && privOf(local)) return privReadd(pub, local);
  return pub;
}
var VISTRIP = ic("trip");
var VISPUB = ic("friends");
var ILOCK = ic("lock", "lk");
function rootPid(pid){ var q = T().places[pid]; return q && q.of && T().places[q.of] ? q.of : pid; }
function isPrivP(pid){ var t = T(); return !!(t.privP && (t.privP[pid] || t.privP[rootPid(pid)])); }
function phPlace(ph){ var ps = T().photos || {}, r = ""; Object.keys(ps).forEach(function(k){ if((ps[k]||[]).indexOf(ph)>-1) r = k; }); return r; }
function isPrivPh(ph, pid){ return !!((T().privPh||{})[ph]) || isPrivP(pid || phPlace(ph)); }
function canPriv(){ return !!acct.user && !isRO(); }
// Sichtbarkeit sehen (nicht ändern): Besitzer und Mitreisende, auch im Ansichtsmodus abgeschlossener Reisen
function privSee(){ return !!acct.user && !isViewer(); }
/* Sichtbarkeit eines Orts in drei Stufen:
   privat (nur Mitreisende) · Reise (Standard: Mitreisende und Beobachter) · veröffentlicht (zusätzlich alle Freunde, wird ihnen vorgeschlagen)
   Privat und Veröffentlichen sind beide bewusste Schritte; ein Ort ist nie beides zugleich. */
function isPubP(pid){ return !!((T().pubP||{})[rootOf(pid)]); }
// zusätzlich öffentlich (alle Nutzer, in Entdecken): nur zusammen mit „Freunde“
function isPubA(pid){ return isPubP(pid) && !!((T().pubA||{})[rootOf(pid)]); }
function visOf4(pid){ return isPubA(pid) ? "all" : visOf(pid); }
function wasVisited(pid){ var t = T(); return visitIds(pid).some(function(k){ return !!t.done[k]; }); }
function visOf(pid){ return isPrivP(pid) ? "priv" : isPubP(pid) ? "pub" : "trip"; }
var VRANK = {priv:0, trip:1, pub:2};
/* Inhalte (Notiz "n", Foto "ph") haben eine eigene Stufe, nie höher als die des Orts. Standard ist „Reise“;
   „Freunde“ (pubItem) muss man bewusst wählen und geht nur, wenn der Ort selbst veröffentlicht ist. */
function itemVisRaw(kind, key){ var t = T(); if(kind==="n" ? (t.privN||{})[key] : (t.privPh||{})[key]) return "priv"; if((t.pubItem||{})[kind+":"+key]) return "pub"; return "trip"; }
function itemVis(kind, key, pid){ var a = itemVisRaw(kind, key), b = visOf(pid); return VRANK[a] < VRANK[b] ? a : b; }
var VISLBL = {priv:"Privat", trip:"Reise", pub:"Freunde", all:"Alle"};
var VISALL = ic("globe");
var IEYE = ic("eye");
function visIco(v){ return v==="priv" ? ILOCK : v==="trip" ? VISTRIP : v==="all" ? VISALL : VISPUB; }
function setItemVis(kind, key, pid, v){
  var t = T(), was = itemVis(kind, key, pid), pk = kind==="n" ? "privN" : "privPh";
  if(VRANK[v] > VRANK[visOf(pid)]){ toast(v==="pub" ? "Erst den Ort unter „Sichtbarkeit“ für Freunde veröffentlichen" : "Der ganze Ort ist privat", false); return; }
  var apply = function(){
    t[pk] = t[pk] || {}; t.pubItem = t.pubItem || {};
    if(v==="priv") t[pk][key] = 1; else delete t[pk][key];
    if(v==="pub") t.pubItem[kind+":"+key] = 1; else delete t.pubItem[kind+":"+key];
    if(typeof CAPPV!=="undefined" && kind==="ph" && CAPQ.indexOf(key) > -1){ CAPPV[key] = v==="priv"; if($("capPop") && !$("capPop").hidden) captPrompt([], capEditFlag); }
    save(); if(kind==="ph") phPrivSync([key]); cmResync();
    toast((kind==="n" ? "Notiz" : "Foto")+": "+(v==="priv" ? "privat – nur Mitreisende" : v==="trip" ? "Reise – Mitreisende und Beobachter" : "auch für Freunde sichtbar"), false);
    if(jp && !$("jPop").hidden) renderJPop(); if(typeof phMetaRefresh==="function" && pvOpen && pvOpen()) phMetaRefresh();
  };
  if(was==="priv" && v!=="priv"){ askConfirm("Privat aufheben?", (kind==="n" ? "Die Notiz" : "Das Foto")+" ist dann für "+(v==="pub" ? "Beobachter und Freunde" : "Beobachter der Reise")+" sichtbar.", "Aufheben", apply); return; }
  apply();
}
/* Veröffentlichen: in einem Schritt auswählen, welche Fotos (und ob die Notiz) Freunde sehen */
function pubPrompt(ro, cur0, apply, toAll){
  var t = T(), phs = photosAll(ro).filter(function(x){ return !(t.privPh||{})[x]; }), note = noteOf(ro) && !(t.privN||{})[ro];
  var sel0 = {}; phs.forEach(function(x){ if((t.pubItem||{})["ph:"+x]) sel0[x] = 1; }); var noteOn = !!(t.pubItem||{})["n:"+ro];
  // eigene Kommentare zum Ort (alle Besuche); Kommentare von Mitreisenden bleiben in der Reise
  var me0 = acct.user && acct.user.uid, vids = [ro].concat(Object.keys(t.places).filter(function(k){ return t.places[k] && t.places[k].of===ro; }));
  var cms = [].concat.apply([], vids.map(function(k){ return CMTS[k] || []; })).filter(function(c){ return c.by===me0 && (c.text||"").trim() && c.col==="comments"; });
  var cmSel = {}; cms.forEach(function(c){ if(c.share===true) cmSel[c.id] = 1; });
  var el = $("pubPop"); if(!el){ el = document.createElement("div"); el.id = "pubPop"; el.className = "cfpop"; document.body.appendChild(el); }
  var draw = function(){
    var n = Object.keys(sel0).length, all = phs.length && n===phs.length;
    el.innerHTML = "<div class=\"cf-card pub-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"pubT\"><b id=\"pubT\">"+(toAll ? "Öffentlich teilen" : "Für Freunde veröffentlichen")+"</b>"+
      "<p>"+(toAll ? "Alle Nutzer der App sehen den Ort mit deiner Bewertung in „Entdecken“ – nicht nur deine Freunde." : "Deine Freunde sehen den Ort mit deiner Bewertung und bekommen ihn vorgeschlagen, wenn sie in der Nähe planen.")+(cur0==="priv" ? " Der Ort ist dann nicht mehr privat." : "")+"</p>"+
      (phs.length ? "<div class=\"pub-h\"><span>Welche Fotos sollen "+(toAll ? "alle" : "Freunde")+" sehen?</span><button type=\"button\" data-pub=\"all\">"+(all ? "Keine" : "Alle")+"</button></div><div class=\"pub-grid\">"+
        phs.map(function(x){ var on = !!sel0[x]; return "<button type=\"button\" data-pubph=\""+x+"\" aria-pressed=\""+on+"\" class=\""+(on?"on":"")+"\"><img data-ph=\""+x+"\" alt=\"\"><i>"+(on ? "✓" : "")+"</i></button>"; }).join("")+"</div>"+
        "<small class=\"pub-n\">"+(n ? n+" von "+phs.length+" Fotos ausgewählt" : "Keine Fotos ausgewählt – Freunde sehen nur Ort und Bewertung")+(photosAll(ro).length > phs.length ? " · private Fotos sind ausgeblendet" : "")+"</small>" : "")+
      (note ? "<button type=\"button\" class=\"pub-note"+(noteOn?" on":"")+"\" data-pub=\"note\" aria-pressed=\""+noteOn+"\"><i>"+(noteOn ? "✓" : "")+"</i><span><b>Notiz auch zeigen</b><small>"+esc(noteOf(ro).slice(0, 80))+(noteOf(ro).length > 80 ? " …" : "")+"</small></span></button>" : "")+
      (cms.length ? "<div class=\"pub-h\"><span>Welche Kommentare sollen Freunde sehen?</span>"+(cms.length > 1 ? "<button type=\"button\" data-pub=\"cmall\">"+(cms.every(function(c){ return cmSel[c.id]; }) ? "Keine" : "Alle")+"</button>" : "")+"</div>"+
        cms.map(function(c){ var on = !!cmSel[c.id]; return "<button type=\"button\" class=\"pub-note pub-cm"+(on?" on":"")+"\" data-pubcm=\""+esc(c.id)+"\" aria-pressed=\""+on+"\"><i>"+(on ? "✓" : "")+"</i><span><b>"+esc(c.text.slice(0, 120))+(c.text.length > 120 ? " …" : "")+"</b><small>"+(c.at ? new Date(c.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}) : "")+"</small></span></button>"; }).join("")+
        "<small class=\"pub-n\">Deine eigenen Kommentare. Wer sonst schon kommentiert hat, wird beim nächsten Öffnen der Reise selbst gefragt.</small>" : "")+
      "<div class=\"cf-row\"><button type=\"button\" class=\"cf-no\">Abbrechen</button><button type=\"button\" class=\"cf-ok pub-ok\">Veröffentlichen</button></div></div>";
    fillPhotos(el);
  };
  var close = function(){ el.hidden = true; el.innerHTML = ""; };
  el.onclick = function(ev){ ev.stopPropagation();
    var ph = ev.target.closest("[data-pubph]"), pb = ev.target.closest("[data-pub]");
    if(ph){ var k = ph.getAttribute("data-pubph"); if(sel0[k]) delete sel0[k]; else sel0[k] = 1; draw(); return; }
    if(pb && pb.getAttribute("data-pub")==="all"){ if(Object.keys(sel0).length===phs.length) sel0 = {}; else phs.forEach(function(x){ sel0[x] = 1; }); draw(); return; }
    if(pb && pb.getAttribute("data-pub")==="note"){ noteOn = !noteOn; draw(); return; }
    var pc = ev.target.closest("[data-pubcm]"); if(pc){ var ck = pc.getAttribute("data-pubcm"); if(cmSel[ck]) delete cmSel[ck]; else cmSel[ck] = 1; draw(); return; }
    if(pb && pb.getAttribute("data-pub")==="cmall"){ var allOn = cms.every(function(c){ return cmSel[c.id]; }); cmSel = {}; if(!allOn) cms.forEach(function(c){ cmSel[c.id] = 1; }); draw(); return; }
    if(ev.target===el || ev.target.closest(".cf-no")){ close(); return; }
    if(ev.target.closest(".pub-ok")){
      t.pubItem = t.pubItem || {};
      phs.forEach(function(x){ if(sel0[x]) t.pubItem["ph:"+x] = 1; else delete t.pubItem["ph:"+x]; });
      if(note){ if(noteOn) t.pubItem["n:"+ro] = 1; else delete t.pubItem["n:"+ro]; }
      // eigene Kommentare: Auswahl am Kommentar speichern (die Kopie für Freunde entsteht daraus); andere werden selbst gefragt
      var shOn = cms.filter(function(c){ return cmSel[c.id] && c.share!==true; }), shOff = cms.filter(function(c){ return !cmSel[c.id] && c.share!==false; });
      if(shOn.length) cmSetShare(shOn, true); if(shOff.length) cmSetShare(shOff, false);
      close(); apply();
    }
  };
  el.hidden = false; draw();
}
function visBtn(pid, cls, label){ if(!privSee() || !P(pid) || P(pid).k==="hotel") return ""; var v = visOf4(pid), ro = !canPriv();
  return "<"+(ro ? "span role=\"img\"" : cls==="ls-vis" ? "span role=\"button\" tabindex=\"0\"" : "button type=\"button\"")+" class=\""+cls+" vlv-"+v+(ro ? " vis-ro" : "")+"\""+(ro ? "" : " data-act=\"placevispick\" data-pid=\""+pid+"\" aria-haspopup=\"menu\"")+" aria-label=\"Sichtbarkeit: "+VISLBL[v]+"\" title=\"Sichtbarkeit: "+VISLBL[v]+"\">"+visIco(v)+(label ? "<span>"+VISLBL[v]+(v==="priv" && privToOf("p", pid).length ? " · "+privToOf("p", pid).length+" Beob." : "")+"</span>" : "")+"</"+(ro || cls==="ls-vis" ? "span" : "button")+">"; }
function openPlaceVis(pid, btn){
  var cur0 = visOf4(pid), vis1 = wasVisited(pid);
  var pb = (T().pubP||{})[rootOf(pid)], me = acct.user && acct.user.uid;
  var who = (cur0==="pub" || cur0==="all") && typeof pb==="string" ? (pb===me ? "Von dir veröffentlicht" : "Veröffentlicht von "+atn(chName(pb)||"Mitreisende/r")) : "";
  var h = "<div class=\"vp-h\">Ort sichtbar für</div>"+(who ? "<div class=\"vp-who\">"+esc(who)+"</div>" : "")+["priv","trip","pub","all"].map(function(v){
    var dis = (v==="pub" || v==="all") && !vis1, sub = v==="priv" ? "nur Mitreisende" : v==="trip" ? "Mitreisende + Beobachter" : dis ? "erst nach dem Besuch" : v==="all" ? "+ alle Nutzer, öffentlich" : "+ Freunde, als Vorschlag";
    return "<button type=\"button\" role=\"menuitemradio\" data-act=\"placevis\" data-pid=\""+pid+"\" data-v=\""+v+"\" aria-checked=\""+(cur0===v)+"\""+(dis ? " class=\"dis\"" : "")+"><span class=\"ai vlc-"+v+"\">"+visIco(v)+"</span><span class=\"cm-t\"><b>"+VISLBL[v]+"</b><small>"+sub+"</small></span>"+(cur0===v ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join("")+(cur0==="priv" ? privToHTML("p", pid) : "");
  jpPopover(pid, btn, h, "vis-place");
}
function openItemVis(kind, key, pid, btn){
  var cur0 = itemVis(kind, key, pid), top = visOf(pid);
  var h = "<div class=\"vp-h\">"+(kind==="n" ? "Notiz" : "Foto")+" sichtbar für</div>"+["priv","trip","pub"].map(function(v){
    var dis = VRANK[v] > VRANK[top], sub = v==="priv" ? "nur Mitreisende" : v==="trip" ? "Mitreisende + Beobachter" : (dis ? "Ort ist nicht veröffentlicht" : "+ Freunde");
    return "<button type=\"button\" role=\"menuitemradio\" data-act=\"itemvis\" data-k=\""+kind+"\" data-key=\""+esc(key)+"\" data-v=\""+v+"\" aria-checked=\""+(cur0===v)+"\""+(dis ? " class=\"dis\"" : "")+"><span class=\"ai\">"+visIco(v)+"</span><span class=\"cm-t\"><b>"+VISLBL[v]+"</b><small>"+sub+"</small></span>"+(cur0===v ? "<b class=\"ck\">✓</b>" : "")+"</button>"; }).join("")+(itemVisRaw(kind, key)==="priv" && !isPrivP(pid) ? privToHTML(kind, key) : "");
  jpPopover(pid, btn, h, "vis-"+kind);
}
/* Standard-Sichtbarkeit (Einstellungen › Privatsphäre, Ferdinand 07.12.: wählbar „Reise“ oder „Privat“, nie automatisch Freunde).
   „Privat“: neu angelegte Orte (NEWIDS) und neue Fotos (addPhotos) starten privat; Notizen folgen dem Ort. */
function defVisPriv(){ return lsGet("rp-defvis")==="priv" && canPriv(); }
function defVisApply(){
  var ids = Object.keys(NEWIDS); if(!ids.length) return; var t = S.trips[S.cur];
  if(!defVisPriv() || !t || isViewerOf(S.cur)){ NEWIDS = {}; return; }
  ids.forEach(function(id){ var q = t.places && t.places[id]; if(!q) return; delete NEWIDS[id];
    if(q.of || q.k || (t.pubP||{})[id]) return; t.privP = t.privP || {}; t.privP[id] = 1; });
  if(ids.length > 200) NEWIDS = {};
}
function setVis(pid, v){
  var t = T(), ro = rootOf(pid), cur0 = visOf4(pid); if(v===cur0) return;
  var apply = function(){
    t.privP = t.privP || {}; t.pubP = t.pubP || {}; t.pubA = t.pubA || {};
    visitIds(ro).forEach(function(k){ delete t.privP[k]; delete t.pubP[k]; delete t.pubA[k]; });
    // pubP merkt sich, wer veröffentlicht hat: nur dessen Gerät gibt den Ort als Empfehlung weiter (nicht jeder Mitreisende)
    var pb = (acct.user && acct.user.uid) || 1;
    if(v==="priv") t.privP[ro] = 1; else if(v==="pub") t.pubP[ro] = pb; else if(v==="all"){ t.pubP[ro] = pb; t.pubA[ro] = 1; }
    save(); phPrivSync(photosAll(ro)); cmResync(); pubCmSyncSoon(); recSyncSoon();
    toast(v==="priv" ? "Privat – nur Mitreisende sehen den Ort" : v==="all" ? "Öffentlich – alle Nutzer sehen den Ort in Entdecken" : v==="pub" ? "Veröffentlicht – deine Freunde sehen den Ort mit Bewertung" : "Nur für diese Reise sichtbar (Mitreisende und Beobachter)", false);
    if(jp && !$("jPop").hidden) renderJPop(); renderSheet(); if(sel) renderCard(); if(lsPage) renderLs();
  };
  if(v==="pub" || v==="all"){
    if(!wasVisited(ro)){ toast("Veröffentlichen geht, sobald du den Ort besucht hast", false); return; }
    if(v==="all" && cur0==="pub"){ askConfirm("Öffentlich zeigen?", "Alle Nutzer der App sehen den Ort dann mit deiner Bewertung und den für Freunde freigegebenen Notizen und Fotos. Du kannst das jederzeit zurücknehmen.", "Öffentlich zeigen", apply); return; }
    if(v==="pub" && cur0==="all"){ askConfirm("Nicht mehr öffentlich?", "Nur noch deine Freunde sehen den Ort.", "Nur Freunde", apply); return; }
    pubPrompt(ro, cur0, apply, v==="all"); return;
  }
  if(cur0==="all"){ askConfirm(v==="priv" ? "Privat machen?" : "Veröffentlichung zurücknehmen?", "Weder deine Freunde noch andere Nutzer sehen den Ort dann.", v==="priv" ? "Privat machen" : "Zurücknehmen", apply); return; }
  if(cur0==="pub"){ askConfirm(v==="priv" ? "Privat machen?" : "Veröffentlichung zurücknehmen?", "Deine Freunde sehen den Ort dann nicht mehr.", v==="priv" ? "Privat machen" : "Zurücknehmen", apply); return; }
  if(cur0==="priv"){ askConfirm("Privat aufheben?", "Beobachter der Reise sehen den Ort dann mit Notizen, Fotos und Kommentaren.", "Aufheben", apply); return; }
  apply();
}
// Sichtbarkeit bereits hochgeladener Fotos im Konto nachziehen
function phPrivSync(ids){
  if(!fbDb || !acct.user) return; var q = phQueue(), tid = gidFor(S.cur); if(!KNOWN[tid]) return;
  ids.forEach(function(ph){ if(q.up.indexOf(ph)>-1) return; phCol(tid).doc(ph).set({priv:isPrivPh(ph), shareTo:phShareTo(ph)}, {merge:true}).catch(function(){}); });
}
function togglePriv(kind, key, after){
  var t0 = T(), k0 = kind==="p" ? "privP" : kind==="n" ? "privN" : "privPh";
  if(t0[k0] && t0[k0][key]){
    var what = kind==="p" ? ["Privat aufheben?", "Beobachter der Reise sehen den Ort dann mit allen Notizen, Fotos und Kommentaren."] : kind==="n" ? ["Privat aufheben?", "Beobachter der Reise können die Notiz dann lesen."] : ["Foto öffentlich machen?", "Beobachter sehen das Foto dann samt Kommentaren und Likes."];
    askConfirm(what[0], what[1], "Aufheben", function(){ togglePrivDo(kind, key); if(after) after(); });
    return;
  }
  togglePrivDo(kind, key); if(after) after();
}
function togglePrivDo(kind, key){
  var t = T(), k = kind==="p" ? "privP" : kind==="n" ? "privN" : "privPh"; t[k] = t[k] || {};
  var on = !t[k][key]; if(on) t[k][key] = 1; else delete t[k][key];
  if(on && kind==="p" && t.pubP) delete t.pubP[rootOf(key)];
  save();
  if(kind==="p") phPrivSync(photosOf(key)); else if(kind==="ph") phPrivSync([key]);
  if(kind!=="n") cmResync();
  toast(on ? (kind==="p" ? "Ort ist jetzt privat – Beobachter sehen ihn nicht" : kind==="n" ? "Notiz ist jetzt privat" : "Foto ist jetzt privat")
           : (kind==="p" ? "Ort ist wieder für die Reise sichtbar" : kind==="n" ? "Notiz ist wieder für die Reise sichtbar" : "Foto ist wieder für die Reise sichtbar"), false);
}
function privRef(id){ return tripRef(id).collection("priv").doc("data"); }
/* ---------- Private Inhalte für einzelne Beobachter freigeben ----------
   T().privTo = {"p:<Ort>":[uid…], "n:<Ort>":[uid…], "ph:<Foto>":[uid…]} (nur im privaten Stand).
   Für jeden Beobachter schreiben Besitzer/Mitreisende ein eigenes Dokument trips/{id}/share/{uid} mit genau den
   freigegebenen Inhalten; laut Regeln liest jeder Beobachter nur sein eigenes. Fotos erhalten die Liste shareTo. */
function shareRef(id, u){ return tripRef(id).collection("share").doc(u); }
function privToKey(kind, key){ return (kind==="p" ? "p:"+rootOf(key) : kind==="n" ? "n:"+key : "ph:"+key); }
function privToOf(kind, key){ var a = (T().privTo||{})[privToKey(kind, key)]; return Array.isArray(a) ? a : []; }
function tripViewers(){ var m = META[gidFor(S.cur)] || META[S.cur]; return (m && m.viewers || []).filter(function(u){ return !acct.user || u!==acct.user.uid; }); }
function viewerName(u){ var m = META[gidFor(S.cur)] || META[S.cur] || {}, f = FR.friends.filter(function(x){ return x.uid===u; })[0], e = (m.memberEmails||{})[u];
  return (CHPROF[u] && CHPROF[u].name) ? atn(CHPROF[u].name) : f && f.name ? atn(f.name) : e || "Beobachter"; }
function setPrivTo(kind, key, u, on){
  var t = T(), k = privToKey(kind, key); t.privTo = t.privTo || {}; var a = (t.privTo[k]||[]).filter(function(x){ return x!==u; });
  if(on) a.push(u); if(a.length) t.privTo[k] = a; else delete t.privTo[k];
  save(); phPrivSync(kind==="p" ? photosAll(rootOf(key)) : kind==="ph" ? [key] : []);
}
function phShareTo(ph){ var t = T(), pt = t.privTo || {}, pid = phPlace(ph);
  if((t.privPh||{})[ph]) return (pt["ph:"+ph] || []).slice();
  if(pid && isPrivP(pid)) return (pt["p:"+rootPid(pid)] || []).slice();
  return []; }
function privToHTML(kind, key){
  var vs = tripViewers(); if(!vs.length || isRO() || !canPriv()) return "";
  var on = privToOf(kind, key);
  return "<div class=\"frp-h vp-share\"><div class=\"vp-h\">Trotzdem freigeben für</div>"+vs.map(function(u){ var c = on.indexOf(u) > -1;
    return "<button type=\"button\" role=\"menuitemcheckbox\" data-act=\"privto\" data-k=\""+kind+"\" data-key=\""+esc(key)+"\" data-uid=\""+esc(u)+"\" aria-checked=\""+c+"\"><span class=\"pt-cb\" aria-hidden=\"true\">"+(c ? "✓" : "")+"</span>"+chAv(u, "ch-av xs")+"<span class=\"pt-n\">"+esc(viewerName(u))+"</span></button>"; }).join("")+
    "<p class=\"vp-note\">Nur die Ausgewählten sehen "+(kind==="p" ? "den Ort mit Notiz und Fotos" : kind==="n" ? "die Notiz" : "das Foto")+".</p></div>";
}
// im Orts-Fenster: eine Zeile „Freigeben für …“, Auswahl als Dropdown mit Mehrfachauswahl
function privToInline(kind, key){
  if(isRO() || !canPriv()) return "";
  var vs = tripViewers(); if(!vs.length) return "";
  var on = privToOf(kind, key).filter(function(u){ return vs.indexOf(u) > -1; });
  var lbl = !on.length ? "niemandem" : on.length===1 ? viewerName(on[0]) : on.length+" Beobachtern";
  return "<button type=\"button\" class=\"pt-dd\" data-act=\"privtopick\" data-k=\""+kind+"\" data-key=\""+esc(key)+"\" aria-haspopup=\"menu\"><span class=\"pt-l\">Freigegeben für</span><b>"+esc(lbl)+"</b>"+CHEV+"</button>";
}
// Ausschnitt für einen Beobachter: freigegebene private Orte (mit Notiz, Fotos, Bewertung), Notizen und Fotos
function shareFor(M, u){
  var PT = M.privTo || {}, has = function(k){ return (PT[k]||[]).indexOf(u) > -1; }, H = M.privPh || {}, NN = M.privN || {}, n = 0;
  var out = {places:{}, notes:{}, photos:{}, capt:{}, done:{}, times:{}, rating:{}, order:{}};
  var rootM = function(pid){ var q = M.places[pid]; return q && q.of && M.places[q.of] ? q.of : pid; };
  privSet(M).forEach(function(pid){ var ro = rootM(pid); if(!has("p:"+ro)) return;
    out.places[pid] = jclone(M.places[pid]); n++;
    ["done","times","rating"].forEach(function(k){ if(M[k] && M[k][pid]!=null) out[k][pid] = jclone(M[k][pid]); });
    ["rateU","overU"].forEach(function(k){ Object.keys(M[k]||{}).forEach(function(u){ var mv = M[k][u]; if(!mv || mv[pid]==null) return; out[k] = out[k] || {}; (out[k][u] = out[k][u] || {})[pid] = mv[pid]; }); });
    if(M.notes && M.notes[pid]!=null && (!(NN[pid] || NN[ro]) || has("n:"+ro) || has("n:"+pid))) out.notes[pid] = M.notes[pid];
    var ph = ((M.photos||{})[pid]||[]).filter(function(x){ return !H[x] || has("ph:"+x); }); if(ph.length) out.photos[pid] = ph;
  });
  Object.keys(NN).forEach(function(k){ if(!has("n:"+k) || !M.notes) return; [k].concat(Object.keys(M.places||{}).filter(function(x){ return M.places[x] && M.places[x].of===k; })).forEach(function(pid){
    if(out.places[pid] || M.notes[pid]==null || (M.privP||{})[rootM(pid)]) return; out.notes[pid] = M.notes[pid]; n++; }); });
  Object.keys(H).forEach(function(x){ if(!has("ph:"+x)) return; var pid = ""; Object.keys(M.photos||{}).forEach(function(k){ if(!pid && (M.photos[k]||[]).indexOf(x) > -1) pid = k; });
    if(!pid || out.places[pid] || (M.privP||{})[rootM(pid)]) return; (out.photos[pid] = out.photos[pid] || []).push(x); n++; });
  Object.keys(out.photos).forEach(function(pid){ out.photos[pid].forEach(function(x){ if(M.capt && M.capt[x]) out.capt[x] = M.capt[x]; }); });
  if(!n) return null;
  var pub = pubOf(M);
  Object.keys(M.order||{}).forEach(function(dk){ var o = M.order[dk] || []; if(!o.some(function(id){ return out.places[id]; })) return;
    out.order[dk] = o.filter(function(id){ return out.places[id] || (pub.places && pub.places[id]); }); });
  return out;
}
function shareMerge(pub, sh){
  if(!pub || !sh) return pub; var r = jclone(pub);
  ["places","notes","capt","done","times","rating"].forEach(function(k){ Object.keys(sh[k]||{}).forEach(function(x){ r[k] = r[k] || {}; if(r[k][x]==null) r[k][x] = jclone(sh[k][x]); }); });
  ["rateU","overU"].forEach(function(k){ Object.keys(sh[k]||{}).forEach(function(u){ r[k] = r[k] || {}; var ru = r[k][u] = Object.assign({}, r[k][u]||{}); Object.keys(sh[k][u]||{}).forEach(function(x){ if(ru[x]==null) ru[x] = sh[k][u][x]; }); }); });
  Object.keys(sh.photos||{}).forEach(function(pid){ if(!r.places || !r.places[pid]) return; r.photos = r.photos || {}; var a = r.photos[pid] = (r.photos[pid]||[]).slice(); sh.photos[pid].forEach(function(x){ if(a.indexOf(x) < 0) a.push(x); }); });
  Object.keys(sh.order||{}).forEach(function(dk){ r.order = r.order || {}; var o = sh.order[dk].filter(function(id){ return r.places[id]; }); (r.order[dk]||[]).forEach(function(id){ if(o.indexOf(id) < 0) o.push(id); }); r.order[dk] = o; });
  r.sharedMe = Object.keys(sh.places||{}).concat(Object.keys(sh.notes||{}));
  return r;
}
var SHW = (function(){ try { return JSON.parse(lsGet("rp-shw")||"{}") || {}; } catch(e){ return {}; } })();
function shareSync(id, M){
  if(!fbDb || !acct.user || !M) return; var m = META[id]; if(!m || isViewerOf(id)) return;
  (m.viewers||[]).forEach(function(u){
    var sh = shareFor(M, u), js = sh ? JSON.stringify(sh) : "", k = id+"|"+u;
    if(SHW[k]===js || (SHW[k]===undefined && !js)) return;
    shareRef(id, u).set({json:js, updatedAt:Date.now()}).then(function(){ SHW[k] = js; try { lsSet("rp-shw", JSON.stringify(SHW)); } catch(e){} }, function(){});
  });
}
var SHD = {}, shUnsub = {}, shWait = {};
function shWatch(id){
  if(shWait[id]) return shWait[id];
  shWait[id] = new Promise(function(res){
    var first = true, done = function(){ if(first){ first = false; res(); } else if(pvLastQs) pvApply(pvLastQs); };
    setTimeout(function(){ if(first){ first = false; res(); } }, 6000);
    try {
      shUnsub[id] = shareRef(id, acct.user.uid).onSnapshot(function(sn){ var v = sn.exists ? sn.data() : null, d = null; try { d = v && v.json ? JSON.parse(v.json) : null; } catch(e){} SHD[id] = d; done(); },
        function(){ SHD[id] = null; if(first){ first = false; res(); } });
    } catch(e){ SHD[id] = null; first = false; res(); }
  });
  return shWait[id];
}
var PVD = {}, pvUnsub = {}, pvWait = {}, pvLastQs = null, pvSeq = 0;
function pvRow(snap){ var v = snap && snap.exists ? snap.data() : null, d = null; try { d = v && v.json ? JSON.parse(v.json) : null; } catch(e){} return {exists:!!(v && d), data:d, updatedAt:(v && v.updatedAt)||0, ready:true}; }
function pvWatch(id){
  if(pvWait[id]) return pvWait[id];
  pvWait[id] = new Promise(function(res){
    var first = true, done = function(){ if(first){ first = false; res(); } else if(pvLastQs) pvApply(pvLastQs); };
    setTimeout(function(){ if(first){ PVD[id] = PVD[id] || {exists:false, ready:true, err:true}; first = false; res(); } }, 8000);
    try {
      pvUnsub[id] = fbHorch("priv:"+id, privRef(id), function(sn){ if(sn.metadata && sn.metadata.hasPendingWrites) return; PVD[id] = pvRow(sn); done(); },
        function(){ PVD[id] = {exists:false, ready:true, err:true}; if(first){ first = false; res(); } });
    } catch(e){ PVD[id] = {exists:false, ready:true, err:true}; first = false; res(); }
  });
  return pvWait[id];
}
function pvStopAll(){ Object.keys(pvUnsub).forEach(function(k){ try { pvUnsub[k](); } catch(e){} }); pvUnsub = {}; pvWait = {}; PVD = {}; pvLastQs = null;
  Object.keys(shUnsub).forEach(function(k){ try { shUnsub[k](); } catch(e){} }); shUnsub = {}; shWait = {}; SHD = {}; }
// vor dem Übernehmen eines Server-Stands die privaten Teile aller Reisen abwarten, in denen ich mitplane
function pvGate(qs){
  var me = acct.user && acct.user.uid;
  var ids = qs.docs.filter(function(d){ var v = d.data()||{}; return me && (v.members||[]).indexOf(me)>-1 && (v.viewers||[]).indexOf(me)<0 && !v.deleted; }).map(function(d){ return d.id; });
  // Beobachter: das eigene Freigabe-Dokument abwarten
  var vids = qs.docs.filter(function(d){ var v = d.data()||{}; return me && (v.viewers||[]).indexOf(me)>-1 && !v.deleted; }).map(function(d){ return d.id; });
  return Promise.all(ids.map(pvWatch).concat(vids.map(shWatch)));
}
function pvApply(qs){ pvLastQs = qs; var seq = ++pvSeq; blog("Warte auf private Teile ("+qs.size+")"); pvGate(qs).then(function(){ blog("Private Teile da"+(seq===pvSeq ? "" : " (veraltet)")); if(seq===pvSeq) acctApply(fbRows(qs)); }); }
function jeq(a, b){ return JSON.stringify(a===undefined?null:a) === JSON.stringify(b===undefined?null:b); }
function mergeOrder(b, l, r, preferLocal){
  b = b||[]; l = l||[]; r = r||[];
  var win = (preferLocal ? l : r).slice(), oth = preferLocal ? r : l;
  oth.forEach(function(id){ if(b.indexOf(id)<0 && win.indexOf(id)<0) win.push(id); });            // dort neu hinzugefügt
  return win.filter(function(id){ return !(b.indexOf(id)>-1 && oth.indexOf(id)<0); });              // dort entfernt
}
/* Feld für Feld statt ganzer Eintrag (31.12.2026): Eine Person ändert die Adresse, die andere gleichzeitig die Art desselben Orts, oder
   eine schreibt ins Tagebuch und die andere wählt das Highlight des Tages: Beides bleibt. Vorher gewann der spätere Eintrag ganz. */
var FELDK = ["places","journal","dg","rateU","overU","stayB","flB"], MAPX = ["pubP","pubA","pubCm","overrated","obsV"], LISTK = ["hotels","flights","lists"];
function plainO(o){ return !!o && typeof o==="object" && !Array.isArray(o); }
function mergeFeld(b, l, r, pl){ if(!plainO(l) || !plainO(r)) return pl ? l : r; b = plainO(b) ? b : {};
  var m = {}, sk = {}; [b, l, r].forEach(function(o){ Object.keys(o).forEach(function(x){ sk[x] = 1; }); });
  Object.keys(sk).forEach(function(x){ var v = jeq(l[x], b[x]) ? r[x] : jeq(r[x], b[x]) ? l[x] : (pl ? l[x] : r[x]); if(v!==undefined) m[x] = v; }); return m; }
// Listen mit Kennung (Unterkünfte, Flüge, Listen): zwei gleichzeitig angelegte Einträge bleiben beide; null = so nicht zusammenführbar
function mergeListe(b, l, r, pl){ var ix = function(a){ var o = {}; return Array.isArray(a) && a.every(function(x){ return plainO(x) && x.id && !o[x.id] && (o[x.id] = x); }) ? o : null; };
  var B0 = ix(b || []), L0 = ix(l), R0 = ix(r); if(!B0 || !L0 || !R0) return null;
  var ids = (pl ? l : r).map(function(x){ return x.id; }); (pl ? r : l).forEach(function(x){ if(ids.indexOf(x.id) < 0) ids.push(x.id); });
  return ids.map(function(id){ var bv = B0[id], lv = L0[id], rv = R0[id];
    return jeq(lv, bv) ? rv : jeq(rv, bv) ? lv : lv && rv ? mergeFeld(bv, lv, rv, pl) : (pl ? lv : rv); }).filter(Boolean); }
function pubItemM(b, l, r, pl){ var m = {}; ["n","ph"].concat(Object.keys(l), Object.keys(r)).forEach(function(x){ if(!(x in m) && (l[x] || r[x])) m[x] = mergeFeld((b||{})[x], l[x] || {}, r[x] || {}, pl); }); return m; }
function merge3(B, L, R){
  var out = {}, preferLocal = (L.updatedAt||0) >= (R.updatedAt||0);
  var keys = {}; [B, L, R].forEach(function(o){ Object.keys(o||{}).forEach(function(k){ keys[k] = 1; }); });
  Object.keys(keys).forEach(function(k){
    if(k==="updatedAt") return;
    var b = B[k], l = L[k], r = R[k];
    if(MAPK.indexOf(k) > -1 || MAPX.indexOf(k) > -1){
      if(b===undefined && l===undefined && r===undefined) return;
      var m = {}, sk = {}; [b, l, r].forEach(function(o){ Object.keys(o||{}).forEach(function(x){ sk[x] = 1; }); });
      Object.keys(sk).forEach(function(x){
        var bv = (b||{})[x], lv = (l||{})[x], rv = (r||{})[x], v;
        if(jeq(lv, bv)) v = rv; else if(jeq(rv, bv)) v = lv; else if(jeq(lv, rv)) v = lv;
        else if(k==="photos" && (L.places||{})[x] && (R.places||{})[x]){ v = mergeOrder(bv, lv, rv, preferLocal); if(!v.length) v = undefined; } // zwei fügen am selben Ort Fotos hinzu: beide bleiben, Gelöschtes bleibt weg (31.12.2026)
        else v = k==="order" ? mergeOrder(bv, lv, rv, preferLocal) : lv && rv && FELDK.indexOf(k) > -1 ? mergeFeld(bv, lv, rv, preferLocal) : (preferLocal ? lv : rv);
        if(v!==undefined) m[x] = v;
      });
      out[k] = m;
    } else {
      var v2 = jeq(l, b) ? r : jeq(r, b) ? l : (LISTK.indexOf(k) > -1 && mergeListe(b, l, r, preferLocal)) || (k==="pubItem" && plainO(l) && plainO(r) ? pubItemM(b, l, r, preferLocal) : preferLocal ? l : r);
      if(v2!==undefined) out[k] = v2;
    }
  });
  out.updatedAt = Math.max(L.updatedAt||0, R.updatedAt||0);
  return normTrip(out) || L;
}
function rowTrip(snap){ var v = snap && snap.exists ? snap.data() : null; if(!v) return {exists:false}; var d = null; try { d = v.json ? JSON.parse(v.json) : null; } catch(e){} return {exists:true, deleted:!!v.deleted || !d, data:d, updatedAt:v.updatedAt||0}; }
var pushing = false;
/* Größe einer Reise (Ferdinand 19.12.2026, D1): Firestore nimmt höchstens 1 MiB je Dokument. Ab 700 KB einmal je Start ein Hinweis, ab 950 KB wird
   nicht mehr hochgeladen, sondern klar gemeldet; die Reise bleibt vollständig auf dem Gerät. Fotos zählen nicht mit (eigene Dateien). */
var TRG_WARN = 700000, TRG_MAX = 950000, TRGSAG = {};
function byteLen(s){ try { return new TextEncoder().encode(s).length; } catch(e){ return unescape(encodeURIComponent(s)).length; } }
function tripGross(id, name, texte){
  var n = Math.max.apply(null, texte.map(byteLen)), stufe = n > TRG_MAX ? 2 : n > TRG_WARN ? 1 : 0, nm = "„"+(name || "Reise")+"“"; if(!stufe){ delete TRGSAG[id]; return; }
  if((TRGSAG[id]||0) < stufe){ TRGSAG[id] = stufe; errNote("Reise groß: "+Math.round(n/1000)+" KB (Grenze "+TRG_MAX/1000+")", "", "sync");
    if(stufe===1) toast(nm+" wird sehr groß.", false, "Bald lässt sie sich nicht mehr speichern. Lange Notizen kürzen oder die Reise aufteilen."); }
  if(stufe===2){ var e = new Error(nm+" ist zu groß zum Speichern. Bitte lange Notizen kürzen oder die Reise aufteilen. Auf diesem Gerät bleibt alles erhalten."); e.code = "reise-zu-gross"; throw e; }
}
// Abgleich-Fehler auch ins Fehlerprotokoll (Einstellungen › Daten), mit Code und Reise – sonst war nur „fehlgeschlagen“ zu sehen
function syncErr(e, wo){ if(!navigator.onLine) return; try { errNote("Abgleich: "+(e && (e.code || e.message) || e)+(wo ? " ("+wo+")" : ""), e && e.stack, "sync"); } catch(x){} }
/* Aus einer Reise entfernt, während hier noch eine Änderung wartete (31.12.2026): Der Server lehnt sie für immer ab, die Reise blieb trotzdem stehen und der
   Abgleich meldete dauerhaft „fehlgeschlagen“. Fehlt sie in der Liste des Servers und lehnt er das Schreiben ab, geht sie auch hier weg. */
var acctSeen = null;
function acctRaus(id, e){ if(!e || e.code!=="permission-denied" || !KNOWN[id] || !acctSeen || acctSeen[id] || !S.trips[id]) return false;
  var nm = S.trips[id].name || "Reise", offen = S.cur===id;
  if(offen && jp && !$("jPop").hidden) closeJPop();   // braucht die Reise noch
  delete S.trips[id]; delete lastLocal[id]; delete pend[id]; setBase(id, null); delete KNOWN[id]; delete META[id]; saveKnown();
  if(!Object.keys(S.trips).length){ var f = fresh(); Object.keys(f.trips).forEach(function(k){ S.trips[k] = f.trips[k]; lastLocal[k] = tripSig(f.trips[k]); }); }
  if(offen){ S.cur = liveIds(true)[0] || Object.keys(S.trips)[0]; }
  toast("Du gehörst nicht mehr zur Reise „"+nm+"“", false); return true; }
function acctPush(){
  if(!fbDb || !acct.user || pushing || !navigator.onLine) return;
  Object.keys(pend).forEach(function(id){ if(isViewerOf(id) || (S.trips[id] && S.trips[id].seed)) delete pend[id]; }); // Platzhalter nie ins Konto
  var ids = Object.keys(pend), dels = Object.keys(delPend); if(!ids.length && !dels.length) return;
  pushing = true; setAcct("sync");
  var changedLocal = false, Lsnap = {}, pvLater = {};
  // je Reise eine Transaktion: Server-Stand lesen, mit eigener Änderung zusammenführen, schreiben
  var jobs = ids.map(function(id){
    var usePv = !!S.trips[id] && (privOf(S.trips[id]) || privOf(BASE[id]) || !!(PVD[id] && PVD[id].exists));
    return fbDb.runTransaction(function(tx){
      var ref = tripRef(id); delete pvLater[id];
      // erst die Reise lesen: priv/data einer noch nicht angelegten Reise lehnen die Regeln ab (tripEditor() liest die Reise
      // VOR der Transaktion) – neue Reise mit privaten Teilen daher in zwei Schritten: erst die Reise, im nächsten Durchgang priv/data.
      // Vorher scheiterte jeder Abgleich dauerhaft („Abgleich fehlgeschlagen“, Ferdinand 11.12.2026, FEHLERPROTOKOLL).
      return tx.get(ref).then(function(snap){ return (usePv && snap.exists ? tx.get(privRef(id)) : Promise.resolve(null)).then(function(psnap){
        var L = S.trips[id]; if(!L) return null;
        Lsnap[id] = JSON.parse(JSON.stringify(L));
        var R = rowTrip(snap), B = BASE[id], M = Lsnap[id], isNew = !R.exists;
        if(usePv && R.exists && !R.deleted && R.data) R.data = pvCombine(R.data, R.updatedAt, psnap ? pvRow(psnap) : null, L);
        if(R.exists && !R.deleted && B && tripSig(R.data)!==tripSig(B)) M = merge3(B, L, R.data);
        else if(R.exists && !R.deleted && !B && (R.updatedAt||0) > (L.updatedAt||0)) M = merge3({}, L, R.data);
        M.updatedAt = Math.max(Date.now(), (R.updatedAt||0)+1);
        // Ortszeit der Reisenden für Mitteilungen an Beobachter (Tageszusammenfassung abends, functions/lib/beobachter-logik.js)
        var tk0 = todayKey(), tz0 = -new Date().getTimezoneOffset(); if(M.start && M.end && M.start <= tk0 && tk0 <= M.end && M.tzo!==tz0){ if(M===Lsnap[id]) M = Object.assign({}, M); M.tzo = tz0; } // Kopie: sonst sah der Stand vor dem Hochladen „geändert“ aus und alles lief ein zweites Mal
        var doc = {json:JSON.stringify(pubOf(M)), deleted:false, updatedAt:M.updatedAt, name:M.name||""};
        tripGross(id, M.name, usePv ? [doc.json, JSON.stringify(M)] : [doc.json]);
        if(isNew){ doc.owner = acct.user.uid; doc.members = [acct.user.uid]; doc.memberEmails = {}; doc.memberEmails[acct.user.uid] = myMail(); doc.invites = (NEWINV[id]||[]).slice(); }
        tx.set(ref, doc, {merge:true});
        if(usePv && isNew) pvLater[id] = 1;
        else if(usePv){ tx.set(privRef(id), {json:JSON.stringify(M), updatedAt:M.updatedAt}); }
        if(isNew){ META[id] = {owner:acct.user.uid, members:[acct.user.uid], memberEmails:doc.memberEmails, invites:doc.invites.slice(), viewers:[], viewInvites:[], admins:[]}; delete NEWINV[id]; }
        return M;
      }); });
    }).then(function(M){
      if(!M) return;
      if(usePv && !pvLater[id]) PVD[id] = {exists:true, data:jclone(M), updatedAt:M.updatedAt, ready:true};
      shareSync(id, M);
      KNOWN[id] = 1; saveKnown();
      var C = S.trips[id], Ls = Lsnap[id];
      setBase(id, M);
      if(!C){ return; }
      if(tripSig(C)===tripSig(Ls)){
        // während des Hochladens nichts geändert: Ergebnis übernehmen
        if(tripSig(M)!==tripSig(C)){ S.trips[id] = M; changedLocal = true; } else C.updatedAt = M.updatedAt;
        lastLocal[id] = tripSig(S.trips[id]); delete pend[id];
      } else {
        // inzwischen weiter bearbeitet (z. B. beim Tippen): neue Eingaben behalten und erneut hochladen
        var N = merge3(Ls, C, M); N.updatedAt = Math.max(C.updatedAt||0, M.updatedAt);
        if(tripSig(N)!==tripSig(C)){ S.trips[id] = N; changedLocal = true; }
        lastLocal[id] = tripSig(S.trips[id]); pend[id] = 1;
      }
      if(pvLater[id]) pend[id] = 1; // private Teile im nächsten Durchgang (Reise ist jetzt angelegt)
    }, function(e){ if(acctRaus(id, e)){ changedLocal = true; return; } if(e && e.code==="reise-zu-gross"){ if(TRGSAG[id]!==3){ TRGSAG[id] = 3; toast("Nicht gespeichert: Reise zu groß", false, e.message); } } else syncErr(e, "Reise "+id); throw e; });
  }).concat(dels.map(function(id){
    var m = META[id], FV = window.firebase.firestore.FieldValue;
    // Besitzer löscht die Reise für alle; Mitreisende verlassen sie nur
    var job = (!m || m.owner===acct.user.uid) ? tripRef(id).set({json:"", deleted:true, updatedAt:delPend[id]}, {merge:true})
            : (locWeg(id, acct.user.uid), tripRef(id)).update((function(){ var u = {members:FV.arrayRemove(acct.user.uid), viewers:FV.arrayRemove(acct.user.uid)}; u["memberEmails."+acct.user.uid] = FV.delete(); if(m && (m.admins||[]).indexOf(acct.user.uid) > -1) u.admins = FV.arrayRemove(acct.user.uid); return u; })());
    if(!m || m.owner===acct.user.uid){ privRef(id).delete().catch(function(){}); job = job.then(function(){ tripPurgeSubs(id); }); }
    return job.then(function(){ delete delPend[id]; delete KNOWN[id]; saveKnown(); setBase(id, null); }, function(e){ syncErr(e, "Löschen "+id); throw e; });
  }));
  // Jede Reise für sich (31.12.2026): scheitert eine, werden die anderen trotzdem übernommen, gespeichert und gezeigt; erst wenn alle fertig sind,
  // beginnt der nächste Durchgang (sonst liefen zwei Abgleiche derselben Reise nebeneinander)
  var err = null;
  Promise.all(jobs.map(function(j){ return j.then(null, function(e){ err = err || e || new Error("unbekannt"); }); })).then(function(){
    pushing = false; lsSet("rp-pend", JSON.stringify({p:pend, d:delPend})); lsSet(KEY, JSON.stringify(S));
    if(changedLocal){ dirty(); if(!dayByKey(cur)) pickDefaultDay(); renderAll(); }
    if(err){ setAcct("error", navigator.onLine ? (err.message || err.code) : "offline"); acctRetry(); return; }
    acctRetryN = 0; clearTimeout(acctRetryT); acct.at = Date.now(); setAcct("ok");
    if(Object.keys(pend).length || Object.keys(delPend).length) acctPushSoon();
  });
}
// Wiederholung nach Fehler: genau EIN Zeitgeber, Abstand 15 s, 30 s, 1 min … höchstens 5 min. Vorher startete jeder Fehlschlag eine eigene
// 15-Sekunden-Kette, jede weitere Eingabe eine zusätzliche (Akku, Lesekosten, 31.12.2026)
var acctRetryT = null, acctRetryN = 0;
function acctRetry(){ clearTimeout(acctRetryT); acctRetryT = setTimeout(acctPush, Math.min(300000, 15000 * Math.pow(2, acctRetryN++))); }
/* Reise endgültig gelöscht (Besitzer): Unter-Sammlungen mitlöschen – Firestore löscht sie nicht von selbst (Ferdinand 08.12.2026, Analyse Punkt 5).
   Fotos, Kommentare, private Kommentare und Live-Standorte; je 50 Dokumente, bis leer. Fremde Standorte nur mit Regel (13). Läuft im Hintergrund. */
function tripPurgeSubs(id){
  var ref = tripRef(id), n = 0;
  function wipe(c){ return ref.collection(c).limit(50).get().then(function(qs){
    if(!qs.size) return;
    return Promise.all(qs.docs.map(function(d){ // Fotos in Storage zuerst (solange die Reise noch da ist, prüfen die Regeln die Rolle)
      return (c==="photos" && d.data && (d.data()||{}).st ? fstDel(id, d.id) : Promise.resolve()).then(function(){ return d.ref.delete(); }).then(function(){ n++; }, function(){ return "x"; }); })).then(function(r){ if(r.indexOf("x") < 0 && qs.size===50) return wipe(c); });
  }, function(){}); }
  return ["photos", "comments", "pcomments", "loc", "share"].reduce(function(pr, c){ return pr.then(function(){ return wipe(c); }); }, Promise.resolve()).then(function(){ return n; });
}
function fbRows(qs){ setTimeout(function(){ lsSet("rp-meta", JSON.stringify(META)); if(ntUid){ ntMembers(); ntSyncTrips(); } }, 0); return qs.docs.map(function(d){ var v = d.data()||{}, data = null; try { data = v.json ? JSON.parse(v.json) : null; } catch(e){}
  META[d.id] = {owner:v.owner, members:v.members||[], memberEmails:v.memberEmails||{}, invites:v.invites||[], viewers:v.viewers||[], viewInvites:v.viewInvites||[], admins:v.admins||[], vlink:v.vlink||""};
  if(data && !v.deleted && !isViewerOf(d.id)) data = pvCombine(data, v.updatedAt||0, PVD[d.id], S.trips[d.id]);
  else if(data && !v.deleted && SHD[d.id]) data = shareMerge(data, SHD[d.id]);
  return {id:d.id, data:data, deleted:!!v.deleted || !data, updated_at:new Date(v.updatedAt||0).toISOString()}; }); }
var metaSig = "";
function acctApply(rows){
  blog("Übernehme "+rows.length+" Reisen ("+rows.filter(function(r){ return !r.deleted; }).length+" gültig)");
  var lk = "rp-linked-"+acct.user.uid, first = lsGet(lk)!=="1";
  var m = acctMerge(rows, first); acctSeen = m.seen;
  var cloud = rows.filter(function(r){ return !r.deleted; }).length;
  Object.keys(S.trips).forEach(function(id){
    if(m.seen[id]) { KNOWN[id] = 1; return; }
    var t = S.trips[id];
    if(KNOWN[id] && !pend[id]){ if(S.cur===id && !acct.boot) toast("Du gehörst nicht mehr zur Reise „"+(t.name||"Reise")+"“", false); delete S.trips[id]; delete lastLocal[id]; setBase(id, null); delete KNOWN[id]; m.changed = true; return; } // nicht mehr Mitglied oder entfernt
    if(t.seed){ if(cloud){ delete S.trips[id]; delete lastLocal[id]; m.changed = true; } return; }       // unveränderter Ausgangsplan
    pend[id] = 1;
  });
  saveKnown();
  if(first) lsSet(lk, "1");
  cmWatch();
  var cleaned = false;
  Object.keys(S.trips).forEach(function(id){ var t = S.trips[id], mm = META[id];
    if(!t || !t.starter || t.seed || tripHasContent(t) || t.name!=="Meine Reise") return;
    if(mm && ((mm.owner && mm.owner!==acct.user.uid) || (mm.members||[]).length > 1 || (mm.viewers||[]).length || (mm.invites||[]).length || (mm.viewInvites||[]).length)) return;
    delete S.trips[id]; cleaned = true; m.changed = true; });
  if(!Object.keys(S.trips).length){ var f = fresh(); Object.keys(f.trips).forEach(function(id){ S.trips[id] = f.trips[id]; lastLocal[id] = tripSig(f.trips[id]); }); }
  if(!S.trips[S.cur]){ var lv = liveIds(true); S.cur = lv.filter(function(k){ return !S.trips[k].seed; })[0] || lv[0] || Object.keys(S.trips)[0]; }
  if(cleaned) acctTrack();
  lsSet(KEY, JSON.stringify(S));
  if(m.changed){ dirty(); if(!dayByKey(cur)) pickDefaultDay(); renderAll(); jpFremd(); }
  else { var ms = JSON.stringify(META); if(ms!==metaSig){ metaSig = ms; renderAll(); rcSyncAll(); } } // Mitglieder/Rollen geändert: auch Reise-Menü, Modus und Leseschutz neu
  acct.at = Date.now(); setAcct("ok"); acctPush(); if(VL.fehlt && VL.neu) VL.neu(); recNach();
  // Ladeanzeige erst weg, wenn Reisen da sind; meldet der Server (noch) keine, kurz auf einen weiteren Stand warten (neues Konto: dann „Noch keine Reise“)
  if(acct.boot){ if(!noTrip()) bootDone(); else if(acct.bootNew && !bootE) bootE = setTimeout(function(){ bootDone(); }, 4000); else blog("Server meldet keine Reise – warte weiter"); }
  if(Object.keys(PHERR).length && Date.now() - (window.__phR||0) > 30000){ window.__phR = Date.now(); phRetry(); }
  refreshSettings(); // z. B. „Reisen“: privat/gemeinsam nach neuem Stand
}
function acctPull(){
  if(!fbDb || !acct.user) return; blog("Neuabruf vom Server");
  setAcct("sync");
  myTrips().get({source:"server"}).then(function(qs){ var seq = ++pvSeq; return pvGate(qs).then(function(){ if(seq===pvSeq) acctApply(fbRows(qs)); }); }, function(e){ setAcct("error", navigator.onLine ? (e && e.message) : "offline"); });
}
function myTrips(){ return fbDb.collection("trips").where("members", "array-contains", acct.user.uid); }
/* einmalig: Reisen aus dem früheren Speicherort (users/{uid}/trips) übernehmen */
function acctMigrate(){
  var mk = "rp-mig2-"+acct.user.uid; blog("Übernahme alter Speicher "+(lsGet(mk)==="1" ? "erledigt" : "läuft"));
  if(lsGet(mk)==="1") return Promise.resolve();
  return fbDb.collection("users").doc(acct.user.uid).collection("trips").get().then(function(qs){
    var jobs = [];
    qs.docs.forEach(function(d){
      var v = d.data()||{}; if(v.deleted || !v.json) return;
      var nid = gidFor(d.id), t; try { t = JSON.parse(v.json); } catch(e){ return; }
      t.id = nid;
      var doc = {json:JSON.stringify(t), deleted:false, updatedAt:v.updatedAt||Date.now(), name:t.name||"", owner:acct.user.uid, members:[acct.user.uid], memberEmails:{}, invites:[]};
      doc.memberEmails[acct.user.uid] = myMail();
      jobs.push(fbDb.runTransaction(function(tx){ return tx.get(tripRef(nid)).then(function(sn){ if(!sn.exists) tx.set(tripRef(nid), doc); }); }).catch(function(){}));
    });
    return Promise.all(jobs);
  }).then(function(){ lsSet(mk, "1"); }, function(){ lsSet(mk, "1"); });
}
var liveTry = 0;
function acctLive(){
  if(fbUnsub || !fbDb || !acct.user) return;
  var firstServer = false;
  renameLocal();
  invWatch(); vlWatch(); blkWatch();
  blog("Abruf Reisen startet");
  // includeMetadataChanges: bestätigt der Server nur den gespeicherten Stand (keine Datenänderung), meldet Firestore sonst nichts –
  // dann kam der „echte“ Stand erst mit der nächsten Änderung (bei Ferdinand über eine Minute Ladeanzeige)
  var cacheUsed = false;
  fbUnsub = myTrips().onSnapshot({includeMetadataChanges:true}, function(qs){
    var meta = !qs.docChanges().length;
    if(!meta || !firstServer) blog("Stand: "+qs.size+" Reisen, Cache "+qs.metadata.fromCache+", offen "+qs.metadata.hasPendingWrites);
    if(qs.metadata.hasPendingWrites) return;
    if(qs.metadata.fromCache && !firstServer){
      // beim Anmelden: Reisen aus dem Gerätespeicher sofort zeigen, der Serverstand wird danach abgeglichen
      if(acct.boot && qs.size && !cacheUsed){ cacheUsed = true; pvApply(qs); }
      return; }
    if(firstServer && meta) return; // nur Verbindungsstatus geändert
    firstServer = true; liveTry = 0; pvApply(qs);
  }, function(e){
    // Verbindung abgelehnt (z. B. veraltetes Anmelde-Token): Token erneuern und neu verbinden
    setAcct("error", e && e.message); fbUnsub = null; blog("Fehler: "+(e && (e.code || e.message)));
    var u = window.firebase && window.firebase.auth().currentUser, wait = Math.min(60000, 2000 * Math.pow(2, liveTry++));
    var again = function(){ setTimeout(function(){ if(acct.user && !fbUnsub) acctLive(); }, wait); };
    if(u) u.getIdToken(true).then(again, again); else again();
  });
}
function acctMerge(rows, first){
  var changed = false, seen = {};
  rows.forEach(function(r){
    seen[r.id] = 1;
    var L = S.trips[r.id], B = BASE[r.id], ru = Date.parse(r.updated_at) || 0;
    if(r.deleted){
      if(L && (first || !B || tripSig(L)===tripSig(B))){ delete S.trips[r.id]; delete lastLocal[r.id]; delete pend[r.id]; changed = true; }
      setBase(r.id, null); return;
    }
    var R = normTrip(JSON.parse(JSON.stringify(r.data))); if(!R) return; R.updatedAt = ru;
    var take = function(t){ S.trips[r.id] = t; lastLocal[r.id] = tripSig(t); changed = true; };
    if(!L || first){ take(R); setBase(r.id, R); delete pend[r.id]; return; }
    if(B && tripSig(R)===tripSig(B)){ if(tripSig(L)!==tripSig(B)) pend[r.id] = 1; return; } // nur hier geändert
    if(tripSig(L)===tripSig(R)){ setBase(r.id, R); delete pend[r.id]; return; }
    if(B && tripSig(L)===tripSig(B)){ take(R); setBase(r.id, R); delete pend[r.id]; return; } // nur dort geändert
    // beide Seiten geändert: zusammenführen und das Ergebnis hochladen
    // priv/data hinkt kurz hinterher: Ein Ort, der gerade nicht mehr „erlebt“ oder jetzt privat ist, fehlt dann im Stand und sähe gelöscht aus, die eigene
    // Änderung daran ginge verloren. Dann erst in acctPush zusammenführen, dort werden beide Teile gemeinsam gelesen (31.12.2026)
    var pv0 = PVD[r.id]; if(B && pv0 && pv0.exists && pv0.data && (pv0.updatedAt||0) < ru){ pend[r.id] = 1; return; }
    var M = merge3(B || {}, L, R); take(M); setBase(r.id, R); pend[r.id] = 1;
  });
  // Neue Reise mit geplanten oder privaten Orten geht in zwei Schritten ins Konto (erst die Reise, dann priv/data, siehe acctPush). Der Stand nach Schritt 1
  // sieht hier schon gleich aus und strich Schritt 2: Auf anderen Geräten und bei Mitreisenden fehlten alle noch nicht besuchten Orte (31.12.2026).
  // Fehlt priv/data auf dem Server, obwohl es private Teile gibt: nachholen (heilt auch ältere Reisen, solange dieses Gerät sie noch vollständig hat).
  Object.keys(seen).forEach(function(id){ var pv = PVD[id]; if(S.trips[id] && !isViewerOf(id) && pv && pv.ready && !pv.exists && !pv.err && privOf(S.trips[id])) pend[id] = 1; });
  return {changed:changed, seen:seen};
}
// Abgleich-Status steht nur in „Mein Konto“ – andere offene Ansichten (Freunde, Reisen …) nicht bei jedem Abgleich neu aufbauen
function setAcct(st, msg){ acct.state = st; if(msg!=null) acct.msg = msg; if(!$("acctPop").hidden){ if(accView==="main") openSettings(); return; } var el = $("acctNote"); if(el) el.innerHTML = acctNote(); }
function acctNote(){
  if(!acct.user) return acct.msg ? esc(acct.msg) : "";
  return acct.state==="sync" ? "Gleiche ab …" : acct.state==="error" ? "<b>Abgleich fehlgeschlagen:</b> "+esc(acct.msg||"")+" – wird erneut versucht." :
    !navigator.onLine ? "Offline – Änderungen werden später hochgeladen." :
    "Synchronisiert"+(acct.at ? " um "+new Date(acct.at).toLocaleTimeString("de-DE",{hour:"2-digit",minute:"2-digit"}) : "")+". Deine Reisen sind auf allen Geräten gleich.";
}
function fbLoad(cb){
  if(window.firebase && window.firebase.firestore) return cb();
  var sc = document.createElement("script"); sc.src = "firebase.js"; sc.onload = cb; sc.onerror = function(){ setAcct("error", "Konto-Modul konnte nicht geladen werden."); }; document.head.appendChild(sc);
}
/* App Check (Schritt 3 Backend-Plan, 10.12.2026): Firebase nimmt Anfragen nur aus der echten App an. Anbieter reCAPTCHA Enterprise
   (unsichtbar, ohne Rätsel). Schlüssel-ID ist öffentlich; leer = aus. Nur auf der echten Adresse: Der Schlüssel gilt nur für diese Domain,
   lokal/in Tests gäbe es nur Fehlversuche. Solange in der Konsole nicht „Erzwingen“ gewählt ist, zählt Firebase nur mit (beobachten). */
var APPCHECK_KEY = "6LfaI0QuAAAAAAmoS0EaHcK3a2xP8srx3DvG7SYz", APPCHECK_HOST = "ferdinand-cloud.github.io", AC = null;
function acStart(){
  if(AC || !APPCHECK_KEY || location.hostname!==APPCHECK_HOST || !window.rpAppCheck || !fb) return;
  try { AC = window.rpAppCheck.initializeAppCheck(fb._delegate || fb, {provider:new window.rpAppCheck.ReCaptchaEnterpriseProvider(APPCHECK_KEY), isTokenAutoRefreshEnabled:true}); }
  catch(e){ AC = null; blog("App Check nicht gestartet: "+(e && e.message)); }
}
// Kopfzeile für eigene Aufrufe an Firebase per fetch (REST, Functions), damit sie auch nach dem Erzwingen durchgehen
function acHdr(h){
  h = h || {}; if(!AC) return Promise.resolve(h);
  return window.rpAppCheck.getToken(AC, false).then(function(r){ if(r && r.token) h["X-Firebase-AppCheck"] = r.token; return h; }, function(){ return h; });
}
// Nach dem Abmelden (Merker rp-raus): Zwischenspeicher der Datenbank einmal leeren, geht nur vor dem ersten Zugriff. Höchstens 3 s, sonst normal weiter
function fsNachRaus(){
  var jetzt = {then:function(f){ f(); return jetzt; }};   // ohne Merker sofort und ohne Verzögerung weiter wie bisher
  if(!lsGet("rp-raus")) return jetzt; try { localStorage.removeItem("rp-raus"); } catch(e){}
  if(typeof fbDb.clearPersistence!=="function") return jetzt;
  return Promise.race([fbDb.clearPersistence().catch(function(e){ blog("Speicher nicht geleert: "+(e && e.code)); }), new Promise(function(r){ setTimeout(r, 3000); })]);
}
function acctStart(){
  if(!FB_CFG){ acct.state = "unconf"; renderGate(); return; }
  renderGate();
  try { var pp = JSON.parse(lsGet("rp-pend")||"{}"); pend = pp.p || {}; delPend = pp.d || {}; } catch(e){}
  fbLoad(function(){
    fb = window.firebase.initializeApp(FB_CFG);
    acStart(); // vor dem ersten Firestore-/Storage-Zugriff
    fbDb = window.firebase.firestore();
    // Safari 26.4+ (iPhone, Mac): Firestore-Antworten bleiben über den Fetch-Stream bis ~30 s hängen (firebase-js-sdk 9789: WebKit hält
    // die fertige Antwort bis zum nächsten Keep-Alive zurück). Beleg Ferdinand 12.12. 16:58: nach Start aus der Mitteilung hing die
    // Prüfabfrage 2 × 8 s, nach dem Neuladen 9 ms. Firebase-Team (dlarocque, Issue 9789): „As a temporary workaround, I recommend
    // setting useFetchStreams: false in Safari“; Nutzer dort: experimentalForceLongPolling behebt es vollständig → beides, nur WebKit/Safari,
    // muss vor dem ersten Zugriff stehen. Betroffen Safari/iOS 26.4–26.6+, WebKit-Fehler 322545.
    FSK.lp = fsWebkit(); if(FSK.lp){ try { fbDb.settings(FSSAFARI); } catch(e){ FSK.lp = false; blog("Long-Polling nicht gesetzt: "+(e && e.message)); } }
    // Ein Fenster genügt (Home-Bildschirm-App hat nur eines): ohne Tab-Abgleich. Mit synchronizeTabs holt nur das „führende“ Fenster
    // Daten; bleibt ein altes, eingefrorenes Fenster führend (Neustart über eine Mitteilung, 12.12.2026), bekommt das neue nichts
    // (firebase-js-sdk 2555). Zweites Fenster am Rechner: Firestore läuft dort ohne Gerätespeicher weiter.
    fsNachRaus().then(function(){
    try { FSK.pers = "?"; fbDb.enablePersistence({synchronizeTabs:false}).then(function(){ FSK.pers = "ok"; }, function(e){ FSK.pers = (e && e.code) || "fehler"; }); } catch(e){ FSK.pers = "wirft"; }
    window.firebase.auth().onAuthStateChanged(authApply);
    });
  });
}
/* Gestaltete E-Mails von noreply@yovamo.com (Ferdinand 09.12.2026, Entwurf A, Versand über Brevo): die Server-Funktion
   (functions/index.js mailBestaetigen/mailPasswort, aufgerufen nach dem Callable-Protokoll) erzeugt den echten Firebase-Link
   und verschickt die Mail. Ist sie noch nicht eingerichtet oder nicht erreichbar, nimmt die App wie bisher die Firebase-Mail.
   Nur „zu viele“ (Ratenbremse) wird nicht umgangen. */
var MAILFN = "https://europe-west1-reiseplan-849ef.cloudfunctions.net/";
function mailFn(name, data, tok, warte){
  var h = {"Content-Type":"application/json"}; if(tok) h.Authorization = "Bearer "+tok;
  var ctl = window.AbortController ? new AbortController() : null, tm = ctl ? setTimeout(function(){ ctl.abort(); }, warte || 15000) : 0;
  return acHdr(h).then(function(h2){ return fetch(MAILFN+name, {method:"POST", headers:h2, body:JSON.stringify({data:data||{}}), signal: ctl ? ctl.signal : undefined}); }).then(function(r){
    clearTimeout(tm);
    return r.json().catch(function(){ return {}; }).then(function(j){
      if(r.ok && j && j.result) return j.result;
      var e = new Error((j && j.error && j.error.message) || ("HTTP "+r.status)); e.code = (j && j.error && j.error.status) || ("http-"+r.status); throw e;
    });
  }, function(e){ clearTimeout(tm); throw e; });
}
function mailZuViel(e){ if(e && e.code==="RESOURCE_EXHAUSTED"){ var x = new Error("too-many"); x.code = "auth/too-many-requests"; throw x; } }
// E-Mail muss bestätigt sein, bevor das Konto genutzt wird
function sendVerify(u){
  u = u || window.firebase.auth().currentUser; if(!u) return Promise.reject(new Error("no user"));
  var alt = function(){ return u.sendEmailVerification({url: appURL()}).catch(function(e){ if(/continue-uri|unauthorized/.test(e && e.code || "")) return u.sendEmailVerification(); throw e; }); };
  return Promise.resolve().then(function(){ return u.getIdToken(); }).then(function(tok){ return mailFn("mailBestaetigen", {url: appURL()}, tok); }).then(function(){}, function(e){ mailZuViel(e); return alt(); });
}
function sendReset(mail){
  var alt = function(){ return window.firebase.auth().sendPasswordResetEmail(mail); };
  return mailFn("mailPasswort", {email: mail, url: appURL()}).then(function(){}, function(e){ mailZuViel(e); return alt(); });
}
var verifyTimer = null;
function verifyCheck(manual){
  var u = window.firebase && window.firebase.auth().currentUser; if(!u || !acct.verify) return;
  u.reload().then(function(){ var u2 = window.firebase.auth().currentUser;
    if(u2 && u2.emailVerified){ toast("E-Mail bestätigt – willkommen!", false); u2.getIdToken(true).then(function(){ authApply(u2); }, function(){ authApply(u2); }); }
    else if(manual){ acct.vmsg = "Noch nicht bestätigt. Tippe zuerst auf den Link in der E-Mail."; renderGate(true); } }, function(e){ if(manual){ acct.vmsg = acctErr(e); renderGate(true); } });
}
/* Unerwartet abgemeldet (Fehler 12.12.2026, Ferdinand: Tipp auf Push, App lief im Hintergrund → App zeigt Anmeldung):
   Recherche: iOS beendet im Hintergrund den Speicher-Prozess (WebKit 277615/309386 „Connection to Indexed Database server lost.
   Refresh the page to try again“). Firebase Auth liest die Anmeldung aus IndexedDB; ist sie nicht lesbar, meldet Firebase
   „niemand angemeldet“, obwohl die Anmeldung auf dem Gerät noch liegt – Neustart der App stellt sie wieder her (Discourse-Bericht).
   Darum: Meldet Firebase „abgemeldet“, ohne dass die Person sich abgemeldet hat (Merker rp-angem bzw. eben noch angemeldet),
   nicht die Anmeldung zeigen, sondern kurz warten und die Seite EINMAL neu laden (?rpneu=1, Ziel ?chat= bleibt erhalten).
   Erst wenn sie danach immer noch abgemeldet ist (z. B. Passwort woanders geändert), erscheint die Anmeldung.
   Jeder Fall steht im Protokoll rp-authlog („/push“ im Chat zeigt es). Echtes Abmelden/Löschen ruft vorher authAbsicht(). */
var AUTHN = {ok:false, tm:0, neu:/[?&]rpneu=1(&|$)/.test(location.search), laden:function(u){ location.replace(u); }};
if(AUTHN.neu){ try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])rpneu=1(&|$)/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){} }
function authLog(t){ try { errNote("Anmeldung/Datenbank: "+t, "", "rp"); } catch(e){} var L = String(lsGet("rp-authlog") || "").split("\n").filter(Boolean); var d = new Date(), p = function(n){ return (n < 10 ? "0" : "")+n; };
  L.push(p(d.getDate())+"."+p(d.getMonth()+1)+". "+p(d.getHours())+":"+p(d.getMinutes())+":"+p(d.getSeconds())+" "+t); lsSet("rp-authlog", L.slice(-15).join("\n")); }
function authAbsicht(){ AUTHN.ok = true; try { localStorage.removeItem("rp-angem"); } catch(e){} }
// Ziel, das nach dem Neuladen noch geöffnet werden soll (Chat aus einer Mitteilung)
var AUTHZIEL = {cid:""};
function authNeuUrl(){ var s = location.search.replace(/([?&])(rpneu|chat)=[^&#]*&?/g, "$1").replace(/[?&]$/, "");
  var cid = AUTHZIEL.cid || (typeof chPage!=="undefined" && chPage && chOpen ? chOpen : "");   // offenen Chat nach dem Neuladen wieder öffnen
  var add = "rpneu=1"+(cid ? "&chat="+encodeURIComponent(cid) : "");
  return location.pathname+(s ? s+"&" : "?")+add+location.hash; }
function authZweifel(was){
  if(AUTHN.ok) return false;
  var m = lsGet("rp-angem"); if(!m && !was) return false;
  if(AUTHN.neu){ authLog("nach Neuladen weiter abgemeldet → Anmeldung"+(m ? "" : " (ohne Merker)")); authAbsicht(); return false; }
  if(AUTHN.tm) return true;
  authLog("abgemeldet ohne Abmelden ("+(was ? "lief" : "Start")+", "+document.visibilityState+") → warte, dann neu laden");
  AUTHN.tm = setTimeout(function(){ AUTHN.tm = 0; var u = window.firebase && window.firebase.auth().currentUser;
    if(u){ authLog("Anmeldung von selbst zurück"); authApply(u); return; }
    authLog("neu laden"); try { AUTHN.laden(authNeuUrl()); } catch(e){ authAbsicht(); authApply(null); } }, 1200);
  return true;
}
/* Datenbank nach dem Hintergrund tot (Ferdinand 12.12.2026 12:22, Runde 2 mit v1116: nach Push-Tipp angemeldet, aber Profil
   „Kein Benutzername“, 0 Freunde, Chat leer; Reisen aus dem Gerät da). Gleiche Ursache wie oben, diesmal trifft es Firestore:
   Firestore speichert mit enablePersistence in IndexedDB; ist der Speicher-Prozess weg, scheitert Firestore dauerhaft
   („INTERNAL ASSERTION FAILED: AsyncQueue is already failed: An internal error was encountered in the Indexed Database server“,
   Ionic-Forum 170916, firebase-js-sdk 1533) oder Abfragen bleiben stumm hängen; nur Neuladen hilft (WebKit 277615).
   Darum: (1) solche Fehler im Fehlerfänger (01-grund.js) → einmal neu laden; (2) nach > 30 s im Hintergrund beim Zurückkommen
   eine kleine Abfrage am Server (eigenes Profil); scheitert sie mit Speicherfehler oder hängt sie zweimal 8 s trotz Netz → neu laden.
   Neuladen höchstens alle 2 Min. (keine Schleife). Alles im Protokoll rp-authlog und im Fehlerprotokoll (Einstellungen › Daten). */
var FSK = {weg:0, prf:0, pers:"–", lp:false};
// AutoDetect muss ausdrücklich aus sein, sonst wirft settings() („cannot be used together“, v1122 vor dem Push bemerkt)
var FSSAFARI = {useFetchStreams:false, experimentalForceLongPolling:true, experimentalAutoDetectLongPolling:false, merge:true};
function fsWebkit(){ var u = navigator.userAgent || ""; return /iP(hone|ad|od)/.test(u) || (/Safari\//.test(u) && /AppleWebKit/.test(u) && !/Chrome|Chromium|Edg|Android/.test(u)); }
function fsKaputt(m){ return /AsyncQueue is already failed|Indexed Database server|INTERNAL ASSERTION FAILED|database connection is closing|Connection to Indexed Database/i.test(String(m || "")); }
function fsNeuLaden(grund){
  var t = 0; try { t = +sessionStorage.getItem("rp-rl") || 0; } catch(e){}
  if(Date.now() - t < 120e3 || (AUTHN.neu && performance.now() < 60e3)){ authLog("Datenbank: "+grund+" (kein erneutes Neuladen)"); return false; }
  try { sessionStorage.setItem("rp-rl", String(Date.now())); } catch(e){}
  authLog("Datenbank: "+grund+" → neu laden"); try { AUTHN.laden(authNeuUrl()); } catch(e){} return true;
}
function fsPruef(n, wo){
  if(!acct.user || !fbDb || !navigator.onLine || document.visibilityState!=="visible") return;
  var id = ++FSK.prf, fertig = false, t0 = Date.now();
  var tm = setTimeout(function(){ if(fertig || id!==FSK.prf) return; fertig = true;
    if(!navigator.onLine || document.visibilityState!=="visible") return;
    if(n) fsNeuLaden("Abfrage hängt zweimal 8 s"+(wo ? " ("+wo+")" : "")); else { authLog("Datenbank: Abfrage hängt 8 s"+(wo ? " ("+wo+")" : "")+", Speicher "+FSK.pers+(FSK.lp ? ", Long-Polling" : "")+", prüfe erneut"); fsPruef(1, wo); } }, 8000);
  try {
    fbDb.collection("profiles").doc(acct.user.uid).get({source:"server"}).then(function(){ fertig = true; clearTimeout(tm);
      // Diagnose (Ferdinand 12.12. 12:34: nach Neustart über die Mitteilung wieder leer, ohne Fehlermeldung): Antwortzeit mitschreiben
      if(wo || n || Date.now() - t0 > 3000) authLog("Datenbank antwortet nach "+(Date.now() - t0)+" ms ("+(wo || "zurück")+(n ? ", 2. Versuch" : "")+", Speicher "+FSK.pers+(FSK.lp ? ", Long-Polling" : "")+")"); },
      function(e){ fertig = true; clearTimeout(tm); var m = (e && (e.code+" "+e.message)) || String(e);
        if(fsKaputt(m) || /internal|failed-precondition/.test(e && e.code || "")) fsNeuLaden("Abfrage scheitert: "+m.slice(0, 120)); });
  } catch(e){ fertig = true; clearTimeout(tm); if(fsKaputt(e && e.message)) fsNeuLaden("Abfrage wirft: "+String(e && e.message).slice(0, 120)); }
}
document.addEventListener("visibilitychange", function(){
  if(document.visibilityState==="hidden"){ FSK.weg = Date.now(); return; }
  if(FSK.weg && Date.now() - FSK.weg > 30e3) fsPruef(0); FSK.weg = 0; });
function authApply(u){
    if(!u && authZweifel(acct.user && acct.user.uid)) return;
    if(u && AUTHN.tm){ clearTimeout(AUTHN.tm); AUTHN.tm = 0; authLog("Anmeldung von selbst zurück"); }
    if(u && !u.emailVerified && acct.suBusy) return; // Konto wird gerade erstellt: erst Benutzername belegen (suCreate)
    if(u && !u.emailVerified){
      acct.verify = {email:u.email}; acct.ready = true; renderGate(true);
      clearInterval(verifyTimer); verifyTimer = setInterval(function(){ if(document.visibilityState==="visible") verifyCheck(false); }, 5000);
      return;
    }
    clearInterval(verifyTimer); acct.verify = null; acct.vmsg = "";
    if(u){ lsSet("rp-angem", "1"); AUTHN.ok = false; if(AUTHN.neu){ AUTHN.neu = false; authLog("nach Neuladen wieder angemeldet"); } }
    // Anmelde-Token kann noch „unbestätigt“ enthalten: dann erneuern, sonst blockieren die Regeln den Zugriff
    if(u && u.getIdTokenResult){ u.getIdTokenResult().then(function(r){ if(r && r.claims && r.claims.email_verified===false) return u.getIdToken(true).then(function(){ acctPull(); phRetry(); phFlush(); }); }).catch(function(){}); }
    (function(){
      var was = acct.user && acct.user.uid;
      acct.user = u ? {uid:u.uid, id:u.uid, email:u.email} : null;
      if(u && was!==u.uid) demoMaybe(u);
      // Neu angemeldet und noch keine Reise auf dem Gerät: Ladeanzeige statt „Noch keine Reise“, bis der Serverstand da ist
      if(u && was!==u.uid){ BL0 = Date.now(); BLOG = []; }
      // Start über eine Mitteilung: Datenbank nach 3 s prüfen (Diagnose + einmal neu laden, falls sie hängt)
      if(u && was!==u.uid && (AUTHZIEL.cid || AUTHN.neu)) setTimeout(function(){ fsPruef(0, AUTHN.neu ? "nach Neuladen" : "Start aus Mitteilung"); }, 3000);
      blog("Anmeldung: "+(u ? "ja" : "nein")+", vorher "+(was ? "angemeldet" : "nicht")+", noTrip "+noTrip());
      if(u && was!==u.uid && noTrip()) bootWait(u); else if(!u) bootDone(true);
      if(u){ tlCfgLoad(); satCfgLoad(); pushStart(); } // bei jedem Start, nicht nur bei neuer Anmeldung (die Anmeldung bleibt über Neustarts bestehen)
      // Reisen sofort abrufen; die einmalige Übernahme des alten Speicherorts läuft daneben (neue Reisen meldet acctLive von selbst) – spart beim ersten Start einen Serverabruf
      if(u && was!==u.uid){ acctMigrate(); acctLive(); setTimeout(phFlush, 1500); cmWatch(); frWatch(); ntStart(); if(typeof frlStart==="function") frlStart(); }
      if(!u){ pvStopAll(); if(fbUnsub){ fbUnsub(); fbUnsub = null; } if(invUnsub){ invUnsub(); invUnsub = null; } if(VL.unsub){ VL.unsub(); VL.unsub = null; VL.req = []; } if(cmUnsub){ cmUnsub(); cmUnsub = null; } frStop(); ntStop(); if(typeof frlStop==="function") frlStop(); acct.state = "off"; INVITES = []; invBadge(); }
      acct.ready = true; renderGate(); refreshSettings();
    })();
}
document.addEventListener("visibilitychange", function(){ if(document.visibilityState==="visible" && acct.verify) verifyCheck(false); });
/* ---------- Benutzername & Freunde ---------- */
/* ---------- Folgen: follows/{von}_{an} = {from, to, at, fromEmail?, mig?}. Wer mir folgt = Follower, wem ich folge = Gefolgt.
   Freunde = ihr folgt euch gegenseitig (nur sie sehen „Freunde“-Inhalte, chatten, werden eingeladen, kommen in Gruppen).
   Die E-Mail steht nur im eigenen Folgen-Dokument und nur, solange ihr euch gegenseitig folgt.
   Die frühere Umwandlung alter Freundschaftsanfragen (friendReqs → follows, Merker fmig) ist abgeschlossen und seit 08.12.2026 entfernt. ---------- */
var FRUPD = null, FRIN = {}, FROUT = {}, FRREADY = false, PROF = null, FR = {inc:[], out:[], followers:[], following:[], friends:[]}, frUnsub = [], frSearch = {q:"", res:[], busy:false}, unameEdit = false, unameMsg = "", FRNAMES = {}, frSig = "";
function folRef(a, b){ return fbDb.collection("follows").doc(a+"_"+b); }
function frWatch(){
  if(!fbDb || !acct.user || frUnsub.length) return;
  var uid0 = acct.user.uid;
  // eigenes Profil live: Änderungen von einem anderen Gerät (Bild, Name, Einstellungen) erscheinen ohne Neuladen
  var meFirst = true, meSig = null;
  frUnsub.push(fbHorch("profil", fbDb.collection("profiles").doc(uid0), function(d){ var v = d.exists ? d.data() : null, sg = JSON.stringify(v);
    if(!meFirst && sg===meSig) return; meSig = sg; pfPh(v); PROF = v; refreshSettings(); navAv(); if(profOpen) renderProfile(); if(!meFirst) stRowRender();
    if(meFirst){ meFirst = false; setTimeout(invCheck, 1200); setTimeout(vlCheck, 1500); setTimeout(tosCheck, 2600); } }));
  var FI = [], FO = [], NAMES = FRNAMES, gotI = false, gotO = false, folOk = null, mailDone = {};
  var nameOf = function(u, alt){ if(u) pfWatch(u); return NAMES[u] || alt || ""; };   // Name/Creator kommen live über pfGot, danach FRUPD
  var upd = function(){
    // Freunde = beide Dokumente angenommen (st fehlt oder "ok"). Jedes einseitige Dokument (st "req" oder früheres
    // einseitiges Folgen) ist eine offene Freundschaftsanfrage an die andere Person.
    var oi = {}, oo = {}; FI.forEach(function(r){ if(r.st!=="req") oi[r.from] = 1; }); FO.forEach(function(r){ if(r.st!=="req") oo[r.to] = 1; });
    FR.friends = FI.filter(function(r){ return oi[r.from] && oo[r.from]; }).map(function(r){ return {uid:r.from, name:nameOf(r.from), email:r.fromEmail||"", at:r.at||0, id:r.id, mutual:true}; });
    FR.inc = FI.filter(function(r){ return !(oi[r.from] && oo[r.from]); }).map(function(r){ return {uid:r.from, name:nameOf(r.from), at:r.at||0, id:r.id+":"+(r.at||0)}; });
    var incU = {}; FR.inc.forEach(function(r){ incU[r.uid] = 1; });
    FR.out = FO.filter(function(r){ return !(oi[r.to] && oo[r.to]) && !incU[r.to]; }).map(function(r){ return {uid:r.to, name:nameOf(r.to), at:r.at||0, id:r.id}; });
    FR.friends.sort(function(a, b){ return String(a.name).localeCompare(b.name, "de", {sensitivity:"base"}); });
    FR.followers = FR.friends; FR.following = FR.friends;
    FR.inc.sort(function(a, b){ return b.at - a.at; });
    FRIN = {}; FI.forEach(function(r){ FRIN[r.from] = r.st||"ok"; }); FROUT = {}; FO.forEach(function(r){ FROUT[r.to] = r.st||"ok"; });
    FRREADY = gotI && gotO; folMail(); aboSync(); stSync(); if(DC.live) dcLoad(); if(FRREADY && typeof anSync==="function") setTimeout(anSync, 1500);
    setNavDot(INVITES.length > 0 || frUnread() > 0);
    var fb = $("frBadge"), un = frUnread(); if(fb){ fb.hidden = !un; fb.textContent = un; }
    frNotify(); stsRedo(); pfoMyCount(folOk!==false); pfoFrUpd(); if(typeof frlFriends==="function") frlFriends();
    refreshSettings(); if(FRPOP==="req") frPopRender(); if(tab==="trip") renderSheet();
    var sig = [FR.friends.length, ABO.c.length, un].join(); if(profOpen && sig!==frSig) renderProfile(); frSig = sig;
  };
  FRUPD = upd;
  // E-Mail nur im eigenen Folgen-Dokument und nur bei gegenseitigem Folgen (für Einladungen zu Reisen)
  var folMail = function(){
    var mm = myMail(), fi = {}; FI.forEach(function(r){ if(r.st!=="req") fi[r.from] = 1; });
    FO.forEach(function(r){ if(r.st==="req") return; var want = fi[r.to] ? mm : "", k = r.id+":"+want; if((r.fromEmail||"")===want || mailDone[k]) return; mailDone[k] = 1;
      folRef(uid0, r.to).update({fromEmail:want || firebase.firestore.FieldValue.delete()}).catch(function(){}); });
  };
  // Meldungen: neue Anfrage zum Folgen an mich / meine Anfrage wurde angenommen – je Anfrage nur einmal
  var SK = "rp-folseen2-"+uid0, seen = null; try { seen = JSON.parse(localStorage.getItem(SK)||"null"); } catch(e){}
  var first = !seen; seen = seen || {};
  var frNotify = function(){
    if(!gotI || !gotO || folOk===false) return;
    var msgs = [];
    FI.forEach(function(r){ if(r.st!=="req") return; var k = "r:"+r.from+":"+(r.at||0); if(seen[k]) return; seen[k] = 1; msgs.push({u:r.from, at:r.at, t:" möchte mit dir befreundet sein"}); });
    FO.forEach(function(r){ var k = "p:"+r.to; if(r.st==="req"){ seen[k] = 1; return; } if(!seen[k]) return; delete seen[k]; if(!first) msgs.push({u:r.to, at:Date.now(), t:" hat deine Freundschaftsanfrage angenommen – ihr seid jetzt Freunde"}); });
    Object.keys(seen).forEach(function(k){ if(k.indexOf("p:")===0 && !FO.some(function(r){ return "p:"+r.to===k; })) delete seen[k]; });
    first = false; lsSet(SK, JSON.stringify(seen));
    msgs.forEach(function(m, i){ setTimeout(function(){ var show = function(nm){ ntAdd({id:"fol:"+m.u+":"+(m.at||0)+":"+m.t.length, type:"friend", text:atn(nm)+m.t, at:m.at}); };
      if(NAMES[m.u]) show(NAMES[m.u]); else fbDb.collection("profiles").doc(m.u).get().then(function(d){ var v = d.exists && d.data(); show(v && v.name || "?"); }, function(){ show("?"); }); }, i*5200); });
  };
  var rows = function(qs){ return qs.docs.map(function(d){ var v = d.data(); v.id = d.id; return v; }); };
  var bad = function(){ if(folOk!==true){ folOk = false; upd(); } };
  frUnsub.push(fbHorch("folg-an", fbDb.collection("follows").where("to", "==", uid0), function(qs){ folOk = true; FI = rows(qs); gotI = true; upd(); }, bad));
  frUnsub.push(fbHorch("folg-von", fbDb.collection("follows").where("from", "==", uid0), function(qs){ folOk = true; FO = rows(qs); gotO = true; upd(); }, bad));
  chWatch(); fgWatch(); aboWatch(); hlWatch(); stWatch(); anWatch(); tgWatch(); tgLinkGo();
}
function frStop(){ frUnsub.forEach(function(f){ f(); }); frUnsub = []; FRUPD = null; pfStop(); lqStopAll(); FRREADY = false; blkStop(); FRIN = {}; FROUT = {}; aboStop(); fgStop(); hlStop(); stStop(); anStop(); tgStop(); chStopAll(); if(chPage) closeChPage(); PROF = null; FR = {inc:[], out:[], followers:[], following:[], friends:[]}; navAv(); }
function validName(n){ return /^[a-zA-Z0-9._-]{3,20}$/.test(n); }
// Benutzernamen belegen (usernames/{klein} = {uid}) und ins Profil schreiben – in einer Transaktion, damit kein Name doppelt vergeben wird
function nameClaim(uid0, n, old){
  var low = n.toLowerCase();
  return fbDb.runTransaction(function(tx){
    var ref = fbDb.collection("usernames").doc(low);
    return tx.get(ref).then(function(sn){
      if(sn.exists && sn.data().uid!==uid0) throw new Error("taken");
      if(!sn.exists) tx.set(ref, {uid:uid0});
      if(old && old!==low) tx.delete(fbDb.collection("usernames").doc(old));
      tx.set(fbDb.collection("profiles").doc(uid0), {name:n, nameLower:low}, {merge:true});
    });
  });
}
function setUsername(n){
  n = (n||"").trim().replace(/^@/, "");
  if(!validName(n)){ unameMsg = "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich."; refreshSettings(); return; }
  var low = n.toLowerCase(), uid0 = acct.user.uid, old = PROF && PROF.nameLower;
  unameMsg = "Wird gespeichert …"; refreshSettings();
  nameClaim(uid0, n, old).then(function(){ PROF = Object.assign({}, PROF||{}, {name:n, nameLower:low}); navAv(); setTimeout(invCheck, 800); if(profOpen) renderProfile(); unameEdit = false; unameMsg = ""; if(accView!=="search") accView = "main"; if(document.activeElement) document.activeElement.blur(); refreshSettings(); toast("Benutzername @"+n+" gespeichert", false); },
    function(e){ unameMsg = e && e.message==="taken" ? "@"+n+" ist schon vergeben." : "Speichern fehlgeschlagen."; refreshSettings(); });
}
var frTimer = null;
function frDoSearch(q){
  q = (q||"").trim().replace(/^@/, "").toLowerCase(); frSearch.q = q;
  if(q.length < 2){ frSearch.res = []; renderFrRes(); return; }
  frSearch.busy = true; renderFrRes();
  fbDb.collection("profiles").where("nameLower", ">=", q).where("nameLower", "<=", q+"").orderBy("nameLower").limit(8).get().then(function(qs){
    if(frSearch.q!==q) return;
    frSearch.res = qs.docs.filter(function(d){ return d.id!==acct.user.uid && !d.data().deleted && srchOk(d.id, d.data()); }).map(function(d){ var v = d.data(); CREATOR[d.id] = v.creator===true; return {uid:d.id, name:v.name}; });
    frSearch.busy = false; renderFrRes();
  }, function(){ frSearch.busy = false; frSearch.res = []; renderFrRes(); });
}
function frState(uid1){
  var has = function(l){ return (l||[]).some(function(f){ return f.uid===uid1; }); };
  return has(FR.friends) ? "friend" : has(FR.inc) ? "inc" : has(FR.out) ? "requested" : "";
}
function frStLbl(st, uid1){
  var cr = uid1 && CREATOR[uid1], ab = uid1 && st!=="friend" && aboOn(uid1);
  var t = st==="friend" ? "Freund" : st==="requested" ? "Anfrage gesendet" : st==="inc" ? "möchte mit dir befreundet sein" : "";
  if(cr && st!=="friend") t = [ab ? "Abonniert" : "Creator", t].filter(Boolean).join(" · ");
  return t;
}
// Knopf Freundschaft: Freund → Menü (Abonniert an/aus, Freundschaft beenden); sonst Anfrage senden/zurückziehen/annehmen
function folBtn(st, uid1, name1){
  return (st==="friend" ? "<button type=\"button\" class=\"btn g s\" data-act=\"frmenu\" data-uid=\""+esc(uid1)+"\" aria-haspopup=\"menu\">Freunde</button>"
    : st==="requested" ? "<button type=\"button\" class=\"btn g s\" data-act=\"folunf\" data-uid=\""+esc(uid1)+"\">Angefragt</button>"
    : st==="inc" ? "<button type=\"button\" class=\"btn s\" data-act=\"folacc\" data-uid=\""+esc(uid1)+"\">Annehmen</button>"
    : CREATOR[uid1] ? "<button type=\"button\" class=\"btn g s fr-addi\" data-act=\"folfol\" data-uid=\""+esc(uid1)+"\" data-name=\""+esc(name1||"")+"\" aria-label=\"Freundschaftsanfrage senden\" title=\"Freundschaftsanfrage senden\">"+ic("useradd")+"</button>"
    : "<button type=\"button\" class=\"btn s\" data-act=\"folfol\" data-uid=\""+esc(uid1)+"\" data-name=\""+esc(name1||"")+"\">Freund +</button>")+(st==="friend" ? "" : aboBtn(uid1));
}
// Abonnieren ohne Freundschaft: nur bei Creator-Konten
function aboBtn(uid1){
  if(!uid1 || !CREATOR[uid1] || frState(uid1)==="friend") return "";
  var on = aboOn(uid1);
  return "<button type=\"button\" class=\"btn s"+(on ? " g" : "")+" abo-b\" data-act=\"abotgl\" data-uid=\""+esc(uid1)+"\" aria-pressed=\""+on+"\">"+(on ? "Abonniert" : "Abonnieren")+"</button>";
}
function frMenuHTML(uid1){
  var on = aboOn(uid1);
  return "<div class=\"dc-dh\">"+esc(atn(chName(uid1) || frName(uid1)))+"</div>"+
    "<button type=\"button\" class=\"fg-keep\" data-act=\"abotgl\" data-uid=\""+esc(uid1)+"\" role=\"menuitemcheckbox\" aria-checked=\""+on+"\"><span class=\"ai"+(on ? " on" : "")+"\">"+(on ? "✓" : "")+"</span><span>Abonniert<small class=\"frm-s\">Beiträge in Entdecken – nur du siehst das</small></span></button>"+
    // Enge Freunde (Ferdinand 19.12.2026): hängt an der Person, gilt überall (Chat-Filter, Stories, Auswahlen) – nur du siehst das
    (function(){ var en = typeof fgEngeHas==="function" && fgEngeHas(uid1);
      return "<button type=\"button\" class=\"fg-keep\" data-act=\"fgset\" data-g=\"enge\" data-uid=\""+esc(uid1)+"\" role=\"menuitemcheckbox\" aria-checked=\""+en+"\"><span class=\"ai"+(en ? " on" : "")+"\">"+(en ? "✓" : "")+"</span><span>Enger Freund<small class=\"frm-s\">Chat-Filter und Stories für enge Freunde – nur du siehst das</small></span></button>"; })()+
    "<button type=\"button\" data-act=\"folunf\" data-uid=\""+esc(uid1)+"\" role=\"menuitem\" class=\"frm-end\"><span class=\"ai\">"+FRRMICO+"</span><span>Freundschaft beenden</span></button>";
}
function frResHTML(){
  if(frSearch.busy) return "<p class=\"note\">Suche …</p>";
  if(frSearch.q.length >= 2 && !frSearch.res.length) return "<p class=\"note\">Niemand mit diesem Namen gefunden.</p>";
  return frSearch.res.map(function(r){ var st = frState(r.uid), lb = frStLbl(st, r.uid);
    return "<div class=\"ag-row\" data-act=\"pfoopen\" data-uid=\""+esc(r.uid)+"\"><span class=\"mav\">"+esc(r.name[0].toUpperCase())+"</span><span class=\"fn\"><b>"+esc(atn(r.name))+"</b>"+(lb ? "<small>"+esc(lb)+"</small>" : "")+"</span>"+folBtn(st, r.uid, r.name)+"</div>"; }).join("");
}
function renderFrRes(){ var el = $("frRes"); if(el) el.innerHTML = frResHTML(); }
function frName(uid1){ var f = FR.friends.concat(FR.inc, FR.out).filter(function(x){ return x.uid===uid1; })[0]; return (f && f.name) || FRNAMES[uid1] || ""; }
function frAfter(){ renderFrRes(); if(typeof gsPage!=="undefined" && gsPage) renderGs(); refreshSettings(); if(profOpen) renderProfile(); }
function folFollow(uid1, name1){
  if(!PROF){ toast("Lege zuerst einen Benutzernamen fest", false); return; }
  if(!uid1 || uid1===acct.user.uid) return; name1 = name1 || frName(uid1); if(name1) FRNAMES[uid1] = name1;
  if(frState(uid1)==="inc"){ folAccept(uid1); return; }
  folRef(acct.user.uid, uid1).set({from:acct.user.uid, to:uid1, at:Date.now(), st:"req"})
    .then(function(){ toast("Freundschaftsanfrage an @"+name1+" gesendet", false); frAfter(); }, function(e){ toast("Anfrage fehlgeschlagen: "+(e && e.message), false); });
}
// Annehmen: Anfrage der anderen Person auf "ok" und eigenes Dokument "ok" – ab dann seid ihr Freunde (neue Freunde sind abonniert)
function folAccept(uid1){
  var nm = frName(uid1), me = acct.user.uid, b = fbDb.batch();
  if(FRIN[uid1]==="req") b.update(folRef(uid1, me), {st:"ok"});
  if(FROUT[uid1]) b.update(folRef(me, uid1), {st:"ok", at:Date.now()}); else b.set(folRef(me, uid1), {from:me, to:uid1, at:Date.now(), st:"ok"});
  b.commit().then(function(){ if(ABO.off.indexOf(uid1) > -1){ ABO.off = ABO.off.filter(function(u){ return u!==uid1; }); aboSave(); } toast(nm ? "Du und "+atn(nm)+" seid jetzt Freunde" : "Ihr seid jetzt Freunde", false); frAfter(); }, function(e){ toast("Fehlgeschlagen: "+(e && e.message), false); });
}
function folDecline(uid1){
  var nm = frName(uid1);
  askConfirm("Anfrage von "+atn(nm)+" ablehnen?", atn(nm)+" erfährt davon nichts.", "Ablehnen", function(){
    folRef(uid1, acct.user.uid).delete().then(function(){ toast("Anfrage abgelehnt", false); frAfter(); }, function(e){ toast("Fehlgeschlagen: "+(e && e.message), false); }); });
}
// Zurückziehen (eigene Anfrage) oder Freundschaft beenden (beide Dokumente löschen, sonst bliebe eine Anfrage übrig)
function folUnfollow(uid1){
  var nm = frName(uid1), st0 = frState(uid1), me = acct.user.uid; closeJpMore();
  if(st0==="requested"){ askConfirm("Anfrage an @"+nm+" zurückziehen?", "", "Zurückziehen", function(){ folRef(me, uid1).delete().then(function(){ toast("Anfrage zurückgezogen", false); frAfter(); }, function(){ toast("Zurückziehen fehlgeschlagen", false); }); }); return; }
  if(st0!=="friend") return;
  askConfirm("Freundschaft mit "+atn(nm)+" beenden?", "Kein Chat, keine Einladungen und keine „Freunde“-Inhalte mehr. Gemeinsame Reisen bleiben. "+atn(nm)+" wird nicht benachrichtigt.", "Beenden", function(){
    var b = fbDb.batch(); b.delete(folRef(me, uid1)); b.delete(folRef(uid1, me));
    b.commit().then(function(){ toast("Freundschaft mit @"+nm+" beendet", false); frAfter(); }, function(e){ toast("Fehlgeschlagen: "+(e && e.message), false); }); });
}

/* ---------- Abonnieren (privat): abos/{uid} = {c: abonnierte Creator (keine Freunde), off: Freunde, die ich NICHT abonniert habe,
   cnt: Creator, bei denen ich in der Abonnenten-Zahl mitgezählt bin}. Nur ich kann das Dokument lesen.
   Abonnenten-Zahl: subs/{Creator} = {n}, Merker subs/{Creator}/by/{uid} (nur für mich lesbar), Zahl und Merker nur gemeinsam ±1.
   Freunde sind standardmäßig abonniert; Nicht-Freunde lassen sich nur abonnieren, wenn sie ein Creator-Konto haben.
   Abonnenten-Zahl eines Creators = Freunde (subs.f, schreibt der Creator) + Abonnenten ohne Freundschaft (subs.n). ---------- */
var ABO = {c:[], off:[], cnt:[]}, aboUnsub = null, aboReady = false, CREATOR = {}, SUBN = {}, aboBusy = {};
function aboKey(){ return "rp-abo-"+(acct.user ? acct.user.uid : ""); }
function aboNorm(v){ v = v || {}; var l = function(x){ return Array.isArray(x) ? x.filter(function(u){ return typeof u==="string" && u; }) : []; }; return {c:l(v.c), off:l(v.off), cnt:l(v.cnt)}; }
function aboRef(){ return fbDb.collection("abos").doc(acct.user.uid); }
function aboWatch(){
  if(aboUnsub || !fbDb || !acct.user) return;
  try { ABO = aboNorm(JSON.parse(lsGet(aboKey())||"null")); } catch(e){ ABO = aboNorm(); }
  aboUnsub = aboRef().onSnapshot(function(d){ ABO = aboNorm(d.exists ? d.data() : null); aboReady = true; lsSet(aboKey(), JSON.stringify(ABO)); aboProfiles(); aboSync(); aboRefresh(); }, function(){ aboReady = false; });
}
function aboStop(){ if(aboUnsub) aboUnsub(); aboUnsub = null; aboReady = false; ABO = {c:[], off:[], cnt:[]}; }
function aboSave(){ if(!acct.user) return; lsSet(aboKey(), JSON.stringify(ABO)); if(fbDb) aboRef().set({c:ABO.c, off:ABO.off, cnt:ABO.cnt, at:Date.now()}).catch(function(e){ toast("Abo nicht gespeichert: "+(e && e.message), false); }); }
function isFriendU(u){ return FR.friends.some(function(f){ return f.uid===u; }); }
function aboOn(u){ return isFriendU(u) ? ABO.off.indexOf(u) < 0 : ABO.c.indexOf(u) > -1; }
// abonnierte Freunde / abonnierte Creator (ohne Freunde)
function aboFriends(){ return FR.friends.filter(function(f){ return f.uid && ABO.off.indexOf(f.uid) < 0; }); }
function aboCreators(){ return ABO.c.filter(function(u){ return !isFriendU(u); }); }
function aboSet(u, on){
  if(!acct.user || !u || u===acct.user.uid) return;
  if(isFriendU(u)){ ABO.off = ABO.off.filter(function(x){ return x!==u; }); if(!on) ABO.off.push(u); }
  else { if(on && !CREATOR[u]){ toast("Abonnieren geht nur bei Creator-Konten – oder werdet Freunde", false); return; } ABO.c = ABO.c.filter(function(x){ return x!==u; }); if(on) ABO.c.push(u); }
  aboSave(); aboSync(); aboRefresh(); if(typeof DC!=="undefined"){ DC.at = 0; ABP.at = 0; }
}
function aboRefresh(){
  stSync();   // Story-Leiste: neue/entfernte Abos bekommen bzw. verlieren ihren Zuhörer
  var mm = $("jpMenu"); if(mm && mm.getAttribute("data-kind")==="frmenu" && mm.getAttribute("data-uid")) mm.innerHTML = frMenuHTML(mm.getAttribute("data-uid"));
  renderFrRes(); refreshSettings(); if(typeof gsPage!=="undefined" && gsPage) renderGs(); if(typeof dcPage!=="undefined" && dcPage) renderDc(); if(profOpen) renderProfile();
}
// Profile der Abonnierten nachladen (Name, Creator-Kennzeichen)
var aboAsked = {};
function aboProfiles(){
  if(!fbDb) return; ABO.c.concat(ABO.cnt).forEach(function(u){ if(aboAsked[u]) return; aboAsked[u] = 1;
    pfWatch(u); });   // Creator-Status/Name live (pfGot → aboSync/aboRefresh bei Änderung)
}
// Abonnenten-Zahl abgleichen: bei jedem abonnierten Creator genau einmal mitgezählt
function aboSync(){
  if(!fbDb || !acct.user || !aboReady || !FRREADY) return; var me = acct.user.uid;
  // gezählt werden nur Abos ohne Freundschaft – Freunde eines Creators gelten immer als Abonnenten (Zahl = Freunde + n)
  var cand = {}; aboCreators().forEach(function(u){ cand[u] = 1; });
  Object.keys(cand).forEach(function(u){ if(CREATOR[u]===true && ABO.cnt.indexOf(u) < 0) subStep(u, 1); });
  ABO.cnt.forEach(function(u){ if(!cand[u]) subStep(u, -1); });
  subFriendsSync();
}
// Creator: Anzahl Freunde in subs/{ich}.f, damit andere die ganze Abonnenten-Zahl sehen
var subFSent = -1;
function subFriendsSync(){
  if(!fbDb || !acct.user || !FRREADY || !PROF || PROF.creator!==true) return; var f = FR.friends.length; if(f===subFSent) return; subFSent = f;
  subRef(acct.user.uid).set({f:f}, {merge:true}).then(function(){ delete SUBN[acct.user.uid]; }, function(){ subFSent = -1; });
}
function subRef(u){ return fbDb.collection("subs").doc(u); }
function subStep(u, d){
  if(aboBusy[u]) return; aboBusy[u] = 1; var me = acct.user.uid, s = subRef(u), m = s.collection("by").doc(me);
  fbDb.runTransaction(function(tx){
    return tx.get(m).then(function(md){ return tx.get(s).then(function(sd){ var n = sd.exists ? (sd.data().n||0) : 0;
      if(d > 0 && !md.exists){ tx.set(s, {n:n + 1}, {merge:true}); tx.set(m, {at:Date.now()}); }
      if(d < 0 && md.exists){ tx.set(s, {n:Math.max(0, n - 1)}, {merge:true}); tx.delete(m); } }); });
  }).then(function(){ aboBusy[u] = 0; ABO.cnt = ABO.cnt.filter(function(x){ return x!==u; }); if(d > 0) ABO.cnt.push(u); delete SUBN[u]; aboSave(); }, function(){ aboBusy[u] = 0; });
}
// Abonnenten-Zahl lesen (nur bei Creator-Konten angezeigt): Abonnenten ohne Freundschaft (n) + Freunde (f; bei mir selbst live)
function subCount(u, cb){
  if(!fbDb || !u) return; if(SUBN[u] && Date.now() - SUBN[u].at < 60000){ if(cb) cb(SUBN[u].n); return; }
  subRef(u).get().then(function(d){ var v = d.exists ? d.data() : {}, me = acct.user && u===acct.user.uid; SUBN[u] = {n:(v.n||0) + (me ? FR.friends.length : (v.f||0)), at:Date.now()}; if(cb) cb(SUBN[u].n); }, function(){});
}
// Abonnenten-Liste: nur der Creator selbst darf subs/{ich}/by lesen; Freunde + Abonnenten ohne Freundschaft (Ferdinand 07.12.)
var SUBL = {busy:false, list:[], err:""};
function subListOpen(){
  if(!fbDb || !acct.user) return; var me = acct.user.uid; SUBL.busy = true; SUBL.err = ""; subListRender(true);
  subRef(me).collection("by").orderBy("at", "desc").limit(500).get().then(function(qs){
    // Freunde stehen immer in der Liste (gelten als abonniert), dazu alle Abonnenten ohne Freundschaft
    var us = FR.friends.map(function(f){ return f.uid; }).concat(qs.docs.map(function(d){ return d.id; }).filter(function(u){ return !isFriendU(u); }));
    return Promise.all(us.map(function(u){ var nm0 = frName(u); return nm0 ? Promise.resolve({uid:u, name:nm0}) : fbDb.collection("profiles").doc(u).get().then(function(d){ var v = d.exists && d.data() || {}; if(v.name) FRNAMES[u] = v.name; CREATOR[u] = v.creator===true; return {uid:u, name:v.name || "", del:!!v.deleted}; }, function(){ return {uid:u, name:""}; }); }));
  }).then(function(l){ SUBL.list = l.filter(function(x){ return x.name && !x.del; }); SUBL.busy = false; subListRender(); }, function(e){ SUBL.busy = false; SUBL.err = "Liste konnte nicht geladen werden"+(e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : "")+"."; subListRender(); });
}
function subListRender(first){
  var cp = $("catPop"); if(!first && (cp.hidden || !cp.querySelector(".sub-pop"))) return;
  var n = SUBN[acct.user.uid] ? SUBN[acct.user.uid].n : null;
  var h = "<div class=\"pop-card fr-pop sub-pop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Abonnenten\"><div class=\"pop-head\"><h4>Abonnenten"+(n!=null ? " · "+fmtCount(n) : "")+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  if(SUBL.busy && !SUBL.list.length) h += skel(4);
  else if(SUBL.err) h += "<p class=\"note\">"+esc(SUBL.err)+"</p>";
  else if(!SUBL.list.length) h += "<p class=\"note\">Noch niemand hat dich abonniert.</p>";
  else h += "<div class=\"ag-grp\">"+SUBL.list.map(function(r){ var st = frState(r.uid);
    return "<div class=\"ag-row\" data-act=\"pfoopen\" data-uid=\""+esc(r.uid)+"\"><span class=\"mav\">"+esc((r.name||"?")[0].toUpperCase())+"</span><span class=\"fn\"><b>"+esc(atn(r.name))+"</b>"+(st ? "<small>"+esc(frStLbl(st, r.uid))+"</small>" : "")+"</span>"+(st==="friend" ? "" : folBtn(st, r.uid, r.name))+"</div>"; }).join("")+"</div>";
  h += "<p class=\"note\">Nur du siehst, wer dich abonniert hat.</p></div>";
  cp.innerHTML = h; cp.hidden = false;
}
function fmtCount(n){ n = +n || 0; if(n < 1000) return String(n); if(n < 1000000) return (Math.round(n/100)/10).toLocaleString("de-DE")+" Tsd."; return (Math.round(n/100000)/10).toLocaleString("de-DE")+" Mio."; }
function creatorSet(on){
  if(!fbDb || !acct.user || !PROF){ toast("Lege zuerst einen Benutzernamen fest", false); return; }
  fbDb.collection("profiles").doc(acct.user.uid).set({creator:!!on}, {merge:true}).then(function(){ PROF = Object.assign({}, PROF, {creator:!!on}); subFSent = -1; subFriendsSync(); refreshSettings(); if(profOpen) renderProfile();
    toast(on ? "Creator-Konto an – andere können dich abonnieren, deine Abonnenten-Zahl ist sichtbar" : "Creator-Konto aus", false); }, function(e){ toast("Fehlgeschlagen: "+(e && e.message), false); });
}
/* ---------- Einladungslink: …/?freund=name öffnet nach dem Anmelden die Frage, ob man der Person folgen will ---------- */
var INVFR = (function(){ var m = /[?&]freund=([^&#]+)/.exec(location.search), v = "";
  if(m){ try { v = decodeURIComponent(m[1]).replace(/^@/, "").toLowerCase(); } catch(e){} if(validName(v)) lsSet("rp-invfr", v); else v = "";
    try { history.replaceState(null, "", location.pathname+location.search.replace(/([?&])freund=[^&#]*&?/, "$1").replace(/[?&]$/, "")+location.hash); } catch(e){} }
  return v || lsGet("rp-invfr") || ""; })();
function invLink(){ return location.origin+location.pathname+"?freund="+encodeURIComponent((PROF && PROF.nameLower) || ""); }
function invShare(){
  if(!PROF || !PROF.nameLower){ toast("Lege zuerst einen Benutzernamen fest", false); return; }
  var u = invLink(), txt = "Lass uns in Yovamo Freunde sein – dann sehen wir unsere Empfehlungen und können Reisen zusammen planen.";
  if(navigator.share) navigator.share({title:"Yovamo", text:txt, url:u}).catch(function(){});
  else if(navigator.clipboard) navigator.clipboard.writeText(u).then(function(){ toast("Einladungslink kopiert", false); }, function(){ toast(u, false); });
  else toast(u, false);
}
function invCheck(){
  var v = INVFR; if(!v || !acct.user || !fbDb || !PROF) return;
  INVFR = ""; try { localStorage.removeItem("rp-invfr"); } catch(e){}
  if(v===PROF.nameLower) return;
  fbDb.collection("usernames").doc(v).get().then(function(d){
    var u = d.exists && d.data().uid; if(!u){ toast("@"+v+" wurde nicht gefunden", false); return; }
    return fbDb.collection("profiles").doc(u).get().then(function(p){ var nm = (p.exists && p.data().name) || v, st = frState(u);
      if(st==="friend") toast("Ihr seid schon Freunde", false);
      else if(st==="requested") toast("Anfrage an @"+nm+" ist schon gesendet", false);
      else if(st==="inc") askConfirm("Mit "+atn(nm)+" befreundet sein?", atn(nm)+" hat dir schon eine Anfrage geschickt.", "Annehmen", function(){ folAccept(u); });
      else askConfirm("Mit "+atn(nm)+" befreundet sein?", "Du hast den Einladungslink von "+atn(nm)+" geöffnet. Nimmt "+atn(nm)+" deine Anfrage an, seid ihr Freunde: Ihr seht eure Empfehlungen, könnt euch schreiben und Reisen zusammen planen.", "Anfrage senden", function(){ folFollow(u, nm); });
    });
  }).catch(function(){ toast("Einladung konnte nicht geöffnet werden", false); });
}
/* ---------- Mitverfolgen per Link (nur mit Konto): Besitzer teilt …/?reise=<Schlüssel>; wer ihn angemeldet öffnet, fragt an;
   der Besitzer bestätigt jede Person, erst dann ist sie Beobachter. vlinks/{Schlüssel} = {trip, owner, name}, vreqs/{Reise}_{Person} = Anfrage ---------- */
var VL = {req:[], unsub:null};
/* Link-Schlüssel (vlKey: 16 Zeichen) vs. Reise-ID im Mitteilungsziel (?reise=<ID>&ort=…, 19c obsGoUrl).
   Fehler bis v1140: beide hießen ?reise=; dieser Teil läuft zuerst, hielt die Reise-ID für einen Schlüssel und entfernte sie aus der
   Adresse → Tipp auf eine Beobachter-Mitteilung bei geschlossener App öffnete die Reise nicht, nach der Anmeldung „Dieser Link gilt
   nicht mehr“. Neue Links: ?folgen=<Schlüssel>; alte ?reise=-Links nur, wenn genau ein Schlüssel (16 Zeichen, Alphabet von vlKey). */
var VLRE = /^[a-km-np-z2-9]{16}$/;
function vlFromUrl(q){ var m = /[?&]folgen=([A-Za-z0-9]{8,40})/.exec(q || ""); if(m) return {k:m[1], p:"folgen"};
  m = /[?&]reise=([^&#]*)/.exec(q || ""); return m && VLRE.test(m[1]) ? {k:m[1], p:"reise"} : null; }
/* Anmeldeseite zeigt beim Link, wer zu welcher Reise einlädt (Ferdinand 16.12.2026). Name und Reise stehen nur als Anzeige im Link
   (vlinks ist ohne Anmeldung nicht lesbar); nach der Anmeldung zählt allein der Schlüssel, die Rückfrage nennt den echten Besitzer. */
function vlPar(q, k){ var m = new RegExp("[?&]"+k+"=([^&#]*)").exec(q || ""); if(!m) return ""; try { return decodeURIComponent(m[1].replace(/\+/g, " ")).replace(/[\u0000-\u001f<>]/g, "").trim().slice(0, 60); } catch(e){ return ""; } }
var VLINF = null;
var VLIN = (function(){ var q = location.search, f = vlFromUrl(q), v = "";
  if(f){ v = f.k; lsSet("rp-vlink", v); VLINF = {von:vlPar(q, "von"), n:vlPar(q, "n")}; lsSet("rp-vlinf", JSON.stringify(VLINF));
    try { var r = location.search; [f.p, "von", "n"].forEach(function(p){ r = r.replace(new RegExp("([?&])"+p+"=[^&#]*&?"), "$1"); }); history.replaceState(null, "", location.pathname+r.replace(/[?&]$/, "")+location.hash); } catch(e){} }
  else { try { VLINF = lsGet("rp-vlink") ? JSON.parse(lsGet("rp-vlinf") || "null") : null; } catch(e){ VLINF = null; } }
  return v || lsGet("rp-vlink") || ""; })();
function vlUrl(k, von, n){ var c = function(x){ return encodeURIComponent(String(x || "").replace(/^@/, "").slice(0, 60)); };
  return location.origin+location.pathname+"?folgen="+encodeURIComponent(k)+(von ? "&von="+c(von) : "")+(n ? "&n="+c(n) : ""); }
/* Satz für die Anmeldeseite, solange ein Link wartet */
function vlGateHint(){ if(!VLIN || !VLINF || (!VLINF.von && !VLINF.n)) return "";
  return "<b>"+esc(VLINF.von || "Jemand")+"</b> lädt dich ein, "+(VLINF.n ? "„"+esc(VLINF.n)+"“" : "eine Reise")+" mitzuverfolgen. Melde dich an oder erstelle ein Konto."; }
function vlKey(){ var a = new Uint8Array(16), o = ""; (window.crypto || window.msCrypto).getRandomValues(a); for(var i=0;i<a.length;i++) o += "abcdefghijkmnpqrstuvwxyz23456789".charAt(a[i] % 32); return o; }
function vlFV(){ return window.firebase && window.firebase.firestore && window.firebase.firestore.FieldValue; }
function vlBlock(id, m){
  var on = !!m.vlink, rq = VL.req.filter(function(r){ return r.trip===id; });
  var h = "<div class=\"ag-lbl invlbl\">Mitverfolgen per Link</div><div class=\"ag-grp vl-grp\">"+
    "<button type=\"button\" class=\"ag-row vl-row\" data-act=\"vltoggle\" role=\"switch\" aria-checked=\""+on+"\"><span><b>Link zum Mitverfolgen</b><small>Wer den Link öffnet, braucht ein Konto und fragt an. Du bestätigst jede Person, erst dann ist sie Beobachter.</small></span><em class=\"sw-mini"+(on ? " on" : "")+"\" aria-hidden=\"true\"></em></button>"+
    (on ? "<div class=\"vl-acts\"><button type=\"button\" class=\"btn g s\" data-act=\"vlshare\">Link teilen</button><button type=\"button\" class=\"btn g s\" data-act=\"vlnew\">Neuer Link</button></div>" : "")+"</div>";
  if(rq.length) h += "<div class=\"ag-lbl invlbl\">Anfragen <span class=\"vl-n\">"+rq.length+"</span></div><div class=\"ag-grp ls-list\">"+rq.map(function(r){ var nm = r.name ? atn(r.name) : (r.email || "Unbekannt");
    return "<div class=\"ls-row vl-rq\"><span class=\"mav\">"+esc((nm.replace("@","")[0]||"?").toUpperCase())+"</span><span class=\"ls-t\"><b>"+esc(nm)+"</b><small>fragt über den Link an</small></span>"+
      "<button type=\"button\" class=\"vl-no\" data-act=\"vlno\" data-id=\""+esc(r.id)+"\" aria-label=\"Ablehnen\">✕</button><button type=\"button\" class=\"vl-ok\" data-act=\"vlyes\" data-id=\""+esc(r.id)+"\" aria-label=\"Annehmen\">✓</button></div>"; }).join("")+"</div>";
  return h;
}
function vlRedraw(){ if(typeof shIsOpen!=="undefined" && shIsOpen) shRender(); if(tab==="trip") renderSheet(); }
function vlSet(id, on){
  var m = META[id], t = S.trips[id]; if(!m || !t || !fbDb || !acct.user || m.owner!==acct.user.uid) return Promise.resolve();
  var old = m.vlink, jobs = [];
  if(old) jobs.push(fbDb.collection("vlinks").doc(old).delete().catch(function(){}));
  var k = on ? vlKey() : "";
  return Promise.all(jobs).then(function(){ return on ? fbDb.collection("vlinks").doc(k).set({trip:id, owner:acct.user.uid, name:t.name||"Reise", at:Date.now()}) : null; })
    .then(function(){ return tripRef(id).update({vlink:k}); })
    .then(function(){ m.vlink = k; vlRedraw(); if(on && old) toast("Neuer Link erstellt – der alte gilt nicht mehr", false); else if(!on) toast("Link ausgeschaltet – bestehende Beobachter bleiben", false); },
      function(e){ toast("Link konnte nicht geändert werden"+(e && e.message ? ": "+e.message : ""), false); });
}
function vlShare(id){ var m = META[id], t = S.trips[id]; if(!m || !m.vlink) return;
  var u = vlUrl(m.vlink, (PROF && PROF.name) || "", t && t.name || ""), txt = "Verfolge meine Reise „"+(t && t.name || "Reise")+"“ in Yovamo.";
  if(navigator.share) navigator.share({title:"Yovamo", text:txt, url:u}).catch(function(){});
  else if(navigator.clipboard) navigator.clipboard.writeText(u).then(function(){ toast("Link kopiert", false); }, function(){ toast(u, false); });
  else toast(u, false); }
function vlWatch(){
  if(VL.unsub || !fbDb || !acct.user) return; var me = acct.user.uid, first = true;
  // Anfragen merken und auswerten; sind die Reisen noch nicht geladen (neues Gerät), nach dem Übernehmen der Reisen noch einmal (31.12.2026)
  VL.neu = function(){ if(VL.qs) VL.lesen(VL.qs); };
  VL.unsub = fbDb.collection("vreqs").where("owner", "==", me).onSnapshot(VL.lesen = function(qs){ VL.qs = qs;
    var was = {}; VL.req.forEach(function(r){ was[r.id] = 1; });
    VL.req = qs.docs.map(function(d){ var v = d.data() || {}; return {id:d.id, trip:v.trip, from:v.from, name:v.name||"", email:v.email||"", tname:v.tname||"", at:v.at||0}; }).filter(function(r){ return r.trip && r.from && S.trips[r.trip]; }); VL.fehlt = VL.req.length < qs.docs.length;
    VL.req.forEach(function(r){ if(!was[r.id] && typeof ntAdd==="function") ntAdd({id:"vreq:"+r.id, type:"vreq", trip:r.trip, text:(r.name ? atn(r.name) : "Jemand")+" möchte „"+(r.tname || tripName(r.trip))+"“ mitverfolgen"}, !first); });
    first = false; vlRedraw();
  }, function(){ VL.unsub = null; });
}
function vlAnswer(rid, yes){
  var r = VL.req.filter(function(x){ return x.id===rid; })[0]; if(!r || !fbDb) return; var m = META[r.trip] || {};
  var done = function(){ return fbDb.collection("vreqs").doc(rid).delete().then(function(){ VL.req = VL.req.filter(function(x){ return x.id!==rid; }); vlRedraw(); }); };
  if(!yes){ askConfirm("Anfrage ablehnen?", (r.name ? atn(r.name) : "Die Person")+" sieht die Reise dann nicht.", "Ablehnen", function(){ done().catch(function(){ toast("Ablehnen fehlgeschlagen", false); }); }); return; }
  var FV = vlFV(), u = {}; u.members = FV ? FV.arrayUnion(r.from) : (m.members||[]).concat([r.from]); u.viewers = FV ? FV.arrayUnion(r.from) : (m.viewers||[]).concat([r.from]); if(r.email) u["memberEmails."+r.from] = r.email;
  tripRef(r.trip).update(u).then(function(){ if((m.members||[]).indexOf(r.from) < 0){ m.members = (m.members||[]).concat([r.from]); m.viewers = (m.viewers||[]).concat([r.from]); } if(r.name) INVN[r.from] = r.name; return done(); })
    .then(function(){ toast((r.name ? atn(r.name) : "Die Person")+" ist jetzt Beobachter", false); }, function(e){ toast("Annehmen fehlgeschlagen"+(e && e.message ? ": "+e.message : ""), false); });
}
/* Empfänger: nach der Anmeldung einmal fragen */
function vlCheck(){
  var k = VLIN; if(!k || !acct.user || !fbDb) return;
  VLIN = ""; VLINF = null; try { localStorage.removeItem("rp-vlink"); localStorage.removeItem("rp-vlinf"); } catch(e){}
  fbDb.collection("vlinks").doc(k).get().then(function(d){
    var v = d.exists && d.data(); if(!v || !v.trip){ toast("Dieser Link gilt nicht mehr – frag nach einem neuen", false); return; }
    if(v.owner===acct.user.uid) return;
    if(S.trips[v.trip]){ toast("Du verfolgst „"+(v.name||"die Reise")+"“ schon", false); return; }
    var ask = function(on){ askConfirm("Reise „"+(v.name||"Reise")+"“ mitverfolgen?", on+" hat dir einen Link geschickt. Nach deiner Anfrage entscheidet "+on.replace(/^Der /, "der ")+", ob du die Reise als Beobachter sehen kannst.", "Anfragen", function(){
      fbDb.collection("vreqs").doc(v.trip+"_"+acct.user.uid).set({trip:v.trip, owner:v.owner, from:acct.user.uid, key:k, name:(PROF && PROF.name) || "", email:myMail(), tname:v.name||"", at:Date.now()})
        .then(function(){ toast("Anfrage gesendet – du siehst die Reise, sobald "+on.replace(/^Der /, "der ")+" bestätigt", false); }, function(e){
          // Eine offene Anfrage lässt sich nicht überschreiben (Regel: nur anlegen) – dann freundlich sagen, dass sie schon da ist (31.12.2026)
          fbDb.collection("vreqs").doc(v.trip+"_"+acct.user.uid).get().then(function(x){ return !!x.exists; }, function(){ return false; }).then(function(da){
            if(da) toast("Deine Anfrage ist schon da. "+on.replace(/^der /, "Der ")+" muss sie noch bestätigen.", false); else toast("Anfrage fehlgeschlagen. Versuch es später noch einmal.", false, e && e.message); }); }); }); };
    fbDb.collection("profiles").doc(v.owner).get().then(function(p){ var pv = p.exists && p.data(); ask(pv && pv.name ? atn(pv.name) : "Der Besitzer"); }, function(){ ask("Der Besitzer"); });
  }).catch(function(){ toast("Link konnte nicht geöffnet werden", false); });
}
