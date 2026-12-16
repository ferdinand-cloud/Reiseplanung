/* ---------- Reise ankündigen, Tipps sammeln (Ferdinand 07.12.2026, Entwürfe reise-ankuendigen/).
   Entscheidungen: Ankündigen aus einer eigenen Reise (Datum aus der Reise) oder einem Ziel (Datum optional) · Sichtbarkeit je Ankündigung
   (alle Freunde oder Auswahl aus Gruppen/Freunden, Creator zusätzlich Abonnenten) · Freunde sehen sie als Mitteilung, als Kreis im Profil
   und in Entdecken („Freunde planen“) · Tipp = Ort (eigene bewertete Orte zuerst, sonst Suche) mit Notiz oder reiner Text · Tipps kommen in
   einen eigenen Eingang (Merken in die Wunschliste bzw. ins Ziel, Ausblenden), nur der Reisende sieht sie · endet am letzten Reisetag, sonst von Hand.
   Speicher: eigene Ankündigung users/{uid}/plans/{id} (privat, mit Empfängerliste rcp) · je Empfänger eine Kopie planIn/{empfänger}/items/{uid}_{id}
   (nur Ziel, Zeitraum, Nachricht – nie Plan, Orte oder Mitreisende; niemand sieht, wer sie sonst bekommt) ·
   Tipps planTips/{reisender}/items/{id} (lesen nur Reisender und Absender; anlegen nur, wer die Ankündigung bekommen hat).
   Weiterleiten (Ferdinand 16.12.2026, Regeln 23): Schalter „Freunde dürfen teilen“ je Ankündigung (Standard an, fw:false = aus). Direkte Empfänger
   leiten an eigene Freunde weiter (Kopie mit via/vian, eine Stufe) oder teilen sie in ihrer Story (= an alle eigenen Freunde weiterleiten + Story).
   Verzeichnis planFw/{reisender}/items/{id}_{empfänger}; Tipps von Externen tragen via und zeigen „über Anna“, Eingang filtert Freunde/Extern. ---------- */
IC.bulb = "<path d=\"M7.5 13.5c0-2-2.5-3-2.5-6a5 5 0 0 1 10 0c0 3-2.5 4-2.5 6z\"/><path d=\"M8 16h4\"/>";
IC.anq = "<circle cx=\"9\" cy=\"9\" r=\"5.5\"/><path d=\"m13 13 4 4\"/>";
IC.txt = "<path d=\"M4 5.5h12M4 9.5h12M4 13.5h7\"/>";
NTIC.plan = IC.plane; NTIC.tip = IC.bulb;
var AN = {mine:[], inbox:[], tips:[], sent:{}, fw:[]}, anUns = [], ANED = null, ANS = null, ANT = null, ANF = null, anFirst = {};
function anMe(){ return acct.user && acct.user.uid; }
function anCol(k, u){ return k==="mine" ? fbDb.collection("users").doc(anMe()).collection("plans") : fbDb.collection(k==="in" ? "planIn" : k==="fw" ? "planFw" : "planTips").doc(u).collection("items"); }
function anFwOf(id){ return (AN.fw||[]).filter(function(f){ return f.pid===id; }); }
function anCanFw(x){ return !!x && x.fw!==false && !x.via; }
function anToday(){ return todayKey(); }
function anActive(x){ return !!x && !x.end && (!x.until || x.until >= anToday()); }
function anWhen(x){ return x.from && x.to ? rangeLabel(x.from, x.to) : x.from ? "ab "+shortD(x.from) : "ohne Datum"; }
function anFor(src){ return AN.mine.filter(function(x){ return x.src===src && !x.end; }).sort(function(a, b){ return b.at - a.at; })[0] || null; }
function anGet(id){ return AN.mine.filter(function(x){ return x.id===id; })[0] || null; }
function anIn(key){ return AN.inbox.filter(function(x){ return x.key===key; })[0] || null; }
function anTipsOf(id){ return AN.tips.filter(function(x){ return x.pid===id; }).sort(function(a, b){ return b.at - a.at; }); }
function anNewTips(id){ return anTipsOf(id).filter(function(x){ return !x.st; }).length; }
function anMyName(){ return (PROF && PROF.name) || (myMail().split("@")[0]) || "Jemand"; }
function anName(u, fb){ return frName(u) || (CHPROF[u] && CHPROF[u].name) || fb || "Jemand"; }
// sichtbare Ankündigungen anderer (nur aktive, nach Reisebeginn sortiert); fr: true = nur Freunde, false = nur Nicht-Freunde (Creator)
function anInboxList(fr){ return AN.inbox.filter(function(x){ return anActive(x) && (fr==null || (isFriendU(x.by) || !!x.via)===fr); }).sort(function(a, b){ return String(a.from||"9").localeCompare(String(b.from||"9")) || b.at - a.at; }); }
function anSig(){ return AN.inbox.map(function(x){ return x.key+":"+x.at+":"+anActive(x); }).join("|"); }

/* ---------- Beobachten: eigene Ankündigungen, Eingang, Tipps an mich ---------- */
function anWatch(){
  if(anUns.length || !fbDb || !acct.user) return; var me = anMe();
  ["mine", "in", "tips"].forEach(function(k){ anFirst[k] = true; });
  var since = function(k){ var K = "rp-an-"+k+"-"+me, v = +(lsGet(K)||0); if(!v){ v = Date.now() - 21*864e5; lsSet(K, String(v)); } return v; }; // erstes Mal: auch Ankündigungen der letzten 3 Wochen melden
  var sIn = since("in"), sTip = since("tip");
  anUns.push(anCol("mine").onSnapshot(function(qs){
    AN.mine = (qs.docs||[]).map(function(d){ var v = d.data()||{}; v.id = d.id; return v; });
    if(anFirst.mine){ anFirst.mine = false; setTimeout(anSync, 4000); }
    anRefresh();
  }, function(){}));
  anUns.push(anCol("in", me).onSnapshot(function(qs){
    AN.inbox = (qs.docs||[]).map(function(d){ var v = d.data()||{}; v.key = d.id; return v; });
    (qs.docChanges ? qs.docChanges() : []).forEach(function(ch){ if(ch.type!=="added") return; var v = ch.doc.data()||{};
      if((v.at||0) > sIn && anActive(v) && v.nt!==false) ntAdd({id:"an:"+ch.doc.id+":"+v.at, type:"plan", key:ch.doc.id, at:v.at, text:(v.via ? anName(v.via, v.vian)+" teilt: " : "")+anName(v.by, v.byn)+" fährt nach "+(v.z||"…"), sub:anWhen(v)+" · Hast du Tipps?"}); });
    anFirst["in"] = false; anRefresh();
  }, function(){}));
  anUns.push(anCol("tips", me).onSnapshot(function(qs){
    AN.tips = (qs.docs||[]).map(function(d){ var v = d.data()||{}; v.id = d.id; return v; });
    (qs.docChanges ? qs.docChanges() : []).forEach(function(ch){ if(ch.type!=="added") return; var v = ch.doc.data()||{}, p = anGet(v.pid);
      if((v.at||0) > sTip) ntAdd({id:"tip:"+ch.doc.id, type:"tip", pid:v.pid, at:v.at, text:anName(v.from, v.fromN)+" hat dir einen Tipp"+(p ? " für "+p.z : "")+" geschickt", sub:v.kind==="t" ? String(v.note||"").slice(0, 90) : (v.n||"")}); });
    anFirst.tips = false; anRefresh();
  }, function(){}));
  // (23) wer meine Ankündigungen weitergeleitet hat (für Aktualisieren/Beenden und „Geteilt von“)
  anUns.push(anCol("fw", me).onSnapshot(function(qs){ AN.fw = (qs.docs||[]).map(function(d){ var v = d.data()||{}; v.id = d.id; return v; }); anRefresh(); }, function(){}));
}
function anStop(){ anUns.forEach(function(f){ f(); }); anUns = []; AN = {mine:[], inbox:[], tips:[], sent:{}, fw:[]}; anClose(); }
// Konto löschen: eigene Ankündigungen samt Kopien bei den Empfängern, eigener Eingang und erhaltene Tipps
function anWipe(me, each){
  return Promise.all([
    each(anCol("mine"), function(d){ var v = d.data()||{}; return Promise.all((v.rcp||[]).map(function(u){ return anCol("in", u).doc(me+"_"+d.id).delete().catch(function(){}); })).then(function(){ return d.ref.delete(); }); }),
    each(anCol("in", me), function(d){ return d.ref.delete(); }),
    each(anCol("tips", me), function(d){ return d.ref.delete(); }),
    each(anCol("fw", me), function(d){ var v = d.data()||{}; return anCol("in", v.rcp).doc(me+"_"+v.pid).delete().catch(function(){}).then(function(){ return d.ref.delete(); }); })]);
}
function anRefresh(){
  if(ANT || ANED || ANS) anRender();
  if(profOpen && typeof renderProfile==="function") renderProfile();
  if(typeof PFO!=="undefined" && PFO && PFO.uid && typeof pfoRender==="function") pfoRender(true);
  if(dcPage) renderDc();
  // Reise- und Zielseite sofort neu zeichnen (Ferdinand 08.12.: nach Anlegen/Ändern/Beenden zeigten sie den alten Stand)
  if(typeof RSP!=="undefined" && RSP && typeof rspRender==="function") rspRender();
  if(typeof zOpen!=="undefined" && zOpen && $("zsView") && !$("zsView").hidden && typeof zRenderPop==="function") zRenderPop();
  if(typeof zOpen!=="undefined" && zOpen && typeof renderProfile==="function" && profOpen) renderProfile();
}
/* Empfänger nachführen: neue Freunde bekommen laufende „Alle Freunde“-Ankündigungen, beendete Freundschaften verlieren sie;
   abgelaufene Ankündigungen werden bei allen entfernt (der Reisende räumt beim Öffnen der App auf) */
function anSync(){
  if(!fbDb || !acct.user || !FRREADY) return;
  AN.mine.forEach(function(x){
    if(x.end && !(x.rcp||[]).length) return;
    if(!anActive(x)){ anWrite(x, [], {end:true}); return; }
    if(x.aud!=="fr") return;
    var want = anRcp(x, null);
    if(want.join()!==(x.rcp||[]).slice().sort().join()) anWrite(x, want, {});
  });
}
// Empfänger einer Ankündigung: alle Freunde oder Auswahl (Gruppen + einzelne Freunde, nur aktuelle Freunde), dazu ggf. Abonnenten
function anRcp(x, subs){
  var fr = FR.friends.map(function(f){ return f.uid; }), out = {};
  if(x.aud==="fr") fr.forEach(function(u){ out[u] = 1; });
  else {
    (x.sel||[]).forEach(function(u){ if(fr.indexOf(u) > -1) out[u] = 1; });
    (x.grp||[]).forEach(function(g){ var G = FG.filter(function(y){ return y.id===g; })[0]; ((G && G.m)||[]).forEach(function(u){ if(fr.indexOf(u) > -1) out[u] = 1; }); });
  }
  (subs || (x.subs ? (x.rcp||[]).filter(function(u){ return fr.indexOf(u) < 0; }) : [])).forEach(function(u){ out[u] = 1; });
  delete out[anMe()]; return Object.keys(out).sort();
}
function anPub(x){ var d = {by:anMe(), byn:anMyName(), pid:x.id, z:x.z, o:(x.o||[]).slice(0, 5), from:x.from||"", to:x.to||"", msg:x.msg||"", until:x.until||"", at:x.at}; if(x.nt===false) d.nt = false; if(x.fw===false) d.fw = false; return d; }
// speichert die Ankündigung und gleicht die Kopien bei den Empfängern ab (anlegen/aktualisieren/entfernen)
function anWrite(x, rcp, patch){
  var old = x.rcp || []; Object.assign(x, patch||{}); x.rcp = rcp;
  var i = AN.mine.indexOf(anGet(x.id)); if(i > -1) AN.mine[i] = x; else AN.mine.push(x);
  anRefresh();
  if(!fbDb || !acct.user) return Promise.resolve();
  var me = anMe(), d = anPub(x), dels = [], puts = [];
  // Löschen braucht in den Regeln keine Nachschlagungen → gesammelt; Anlegen prüft je Empfänger die Freundschaft (2–5 Dokumentzugriffe).
  // Firestore erlaubt je Sammel-Schreiben nur 20 solcher Zugriffe insgesamt → ab ~9 Freunden scheiterte alles (Fehler 08.12.): Kopien einzeln schreiben.
  old.filter(function(u){ return rcp.indexOf(u) < 0 || x.end; }).forEach(function(u){ dels.push(anCol("in", u).doc(me+"_"+x.id)); });
  if(!x.end) rcp.forEach(function(u){ puts.push(anCol("in", u).doc(me+"_"+x.id)); });
  // (23) weitergeleitete Kopien: mit aktualisieren, beim Beenden samt Verzeichnis entfernen
  var fws = anFwOf(x.id).filter(function(f){ return f.rcp && rcp.indexOf(f.rcp) < 0; }), fwP = Promise.all(fws.map(function(f){ var r = anCol("in", f.rcp).doc(me+"_"+x.id);
    return (x.end ? r.delete().then(function(){ return anCol("fw", me).doc(f.id).delete(); }) : r.set(Object.assign({}, d, {via:f.via, vian:f.vian||"", fw:false}))).catch(function(){ return null; }); }));
  var y = Object.assign({}, x); delete y.id;
  var chunks = []; for(var k = 0; k < dels.length; k += 400) chunks.push(dels.slice(k, k + 400));
  var delP = chunks.reduce(function(p, part){ return p.then(function(){ var bt = fbDb.batch(); part.forEach(function(r){ bt.delete(r); }); return bt.commit(); }); }, Promise.resolve());
  return anCol("mine").doc(x.id).set(y).then(function(){
    return Promise.all([delP.catch(function(){ return null; }).then(function(){ return fwP; })].concat(puts.map(function(r){ return r.set(d).then(function(){ return 1; }, function(e){ console.warn("Ankündigung an", r.parent.parent.id, e && e.code); return 0; }); })));
  }).then(function(res){ var ok = res.slice(1).reduce(function(a, v){ return a + v; }, 0), n = puts.length;
    return {ok:ok, n:n};
  }, function(e){ toast("Ankündigung konnte nicht gespeichert werden"+(e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : ""), false); });
}

/* Ankündigung als Story (Ferdinand 08.12.2026): erscheint in der Story-Leiste der Empfänger (Alle Freunde → lv f, mit Abonnenten → lv a,
   Auswahl → lv g mit genau diesen Empfängern), läuft so lange wie eigene Stories (24/48 h). Bild = verkleinertes Titelbild (th), sonst Farbfläche. */
function anThumb(src){ var ph = tripCover(src); if(!ph) return Promise.resolve("");
  return phGet(ph).then(function(u){ if(!u) return ""; return new Promise(function(res){ var im = new Image(); im.onload = function(){ var k = Math.min(1, 480/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas");
    c.width = Math.round(im.naturalWidth*k); c.height = Math.round(im.naturalHeight*k); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); try { res(c.toDataURL("image/jpeg", .72)); } catch(e){ res(""); } };
    im.onerror = function(){ res(""); }; im.src = u; }); }, function(){ return ""; }); }
function anStory(x, rcp){
  if(!fbDb || !acct.user || typeof stCol!=="function") return Promise.resolve(); var me = anMe();
  return anThumb(x.src).then(function(th){
    var now = Date.now(), exp = now + stDur()*3600000, ref = stCol(me).doc(), lv = x.aud==="sel" ? "g" : x.subs ? "a" : "f";
    var an = {pid:x.id, z:String(x.z||"").slice(0, 200), from:x.from||"", tt:x.to||"", msg:x.msg||""};
    var d = {by:me, lv:lv, at:now, tx:"", exp:stTs(exp), th:th||"", pl:null, tr:"", name:(PROF && PROF.name)||"", an:an};
    if(lv==="g") d.to = rcp.slice(0, 200);
    if(x.fw===false) d.fw = false;
    var y = {id:ref.id, tx:"", by:me, lv:lv, to:d.to||[], at:now, exp:exp, th:d.th, pl:null, tr:"", name:d.name, an:an};
    return ref.set(d).then(function(){ if(!stOwnGet(y.id)) ST.own.unshift(y); if(th) CVTH[y.id] = th; stIdxWrite(); stRowRender();
      x.stid = ref.id; var m = anGet(x.id); if(m) m.stid = ref.id; anCol("mine").doc(x.id).set({stid:ref.id}, {merge:true}).catch(function(){}); }, function(){});
  }); }
function anStoryDel(x){ var sid = x && x.stid; if(!sid || !fbDb || !acct.user || typeof stCol!=="function") return; var s0 = stOwnGet(sid); if(s0 && !stLive(s0)) return;
  stCol(anMe()).doc(sid).delete().catch(function(){}); ST.own = ST.own.filter(function(y){ return y.id!==sid; }); stIdxWrite(); stRowRender(); }
// Story-Inhalt einer Ankündigung (im Story-Vollbild): Ziel, Zeitraum, Nachricht, Knopf „Tipp schicken“ bzw. „Tipps ansehen“
function anStoryHTML(x, owner, mine){ var a = x.an || {}, when = a.from && a.tt ? rangeLabel(a.from, a.tt) : a.from ? "ab "+shortD(a.from) : "";
  var rp = a.by && a.by!==owner, trav = rp ? a.by : owner; if(rp) mine = mine && false;   // (23) geteilte Ankündigung: Reisender ist a.by, owner hat sie in seiner Story geteilt
  var key = trav+"_"+a.pid, inb = !mine && AN.inbox.filter(function(v){ return v.key===key && anActive(v); })[0], own = rp && trav===anMe();
  var who = rp ? (own ? "Deine Reise" : atn(anName(trav, a.byn))+" plant eine Reise")+" · geteilt von "+(acct.user && owner===anMe() ? "dir" : atn(x.name || chName(owner))) : mine ? "Deine Ankündigung" : (x.name ? atn(x.name) : chName(owner))+" plant eine Reise";
  if(own) mine = true;
  return "<div class=\"stv-an\"><span class=\"stv-an-ic\">"+ic("plane")+"</span><small>"+esc(who)+"</small>"+
    "<b>"+esc(a.z||"")+"</b>"+(when ? "<em>"+esc(when)+"</em>" : "")+(a.msg ? "<p>"+esc(a.msg)+"</p>" : "")+
    (mine ? "<button type=\"button\" class=\"stv-an-b\" data-sv=\"antips\" data-v=\""+esc(a.pid)+"\">"+ic("bulb")+"Tipps ansehen</button>"
      : inb ? "<button type=\"button\" class=\"stv-an-b\" data-sv=\"ansend\" data-v=\""+esc(key)+"\">"+ic("bulb")+"Tipp schicken</button>" : "")+"</div>"; }

/* ---------- Ankündigen (Bereich von unten) ---------- */
function anEl(){ var el = $("anPop"); if(!el){ el = document.createElement("div"); el.id = "anPop"; el.className = "acctpop trippop hlpop anpop"; el.hidden = true; document.body.appendChild(el); } return el; }
function anClose(){ var el = $("anPop"); ANED = null; ANS = null; ANT = null; ANF = null; if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden && (!$("hlPop") || $("hlPop").hidden)) document.body.classList.remove("glass"); }
function anSrcInfo(src){ var t = S.trips[src]; if(!t) return null; var z = !!t.ziel, os = (t.orte||[]).filter(function(o){ return hasLoc(o) || o.bb; });
  return {t:t, z:z, name:(os.map(function(o){ return o.n; }).filter(Boolean).slice(0, 3).join(" · ") || t.name || (z ? "Ziel" : "Reise")), o:os.map(function(o){ var r = {n:String(o.n||"").slice(0, 60), la:+o.la, lo:+o.lo}; if(o.bb) r.bb = o.bb; else r.r = o.r || ZR; return r; })}; }
function anOpen(src){
  if(!acct.user){ toast("Bitte anmelden", false); return; }
  var I0 = anSrcInfo(src); if(!I0) return; closeMenus();
  var ex = anFor(src); if(ex && anActive(ex)){ anTipsOpen(ex.id); return; }
  anEdit(src, null);
}
function anEdit(src, id){
  var I0 = anSrcInfo(src), x = id ? anGet(id) : null; if(!I0) return;
  var back = ANT && ANT.id || ""; // aus den Tipps geöffnet: × führt dorthin zurück (Regel „zurück, wo man herkam“)
  ANT = null; ANS = null; ANF = null;
  ANED = {id:x ? x.id : "", src:src, z:I0.z, name:I0.name, o:I0.o, tname:I0.t.name, d:x ? !!x.from : true, from:x ? x.from : (I0.z ? "" : I0.t.start||""), to:x ? x.to : (I0.z ? "" : I0.t.end||""),
          msg:x ? x.msg||"" : "", aud:x ? x.aud : "fr", sel:x ? (x.sel||[]).slice() : [], grp:x ? (x.grp||[]).slice() : [], subs:x ? !!x.subs : false, nt:x ? x.nt!==false : true, fw:x ? x.fw!==false : true, st:x ? !!(x.stid && typeof stOwnGet==="function" && stOwnGet(x.stid) && stLive(stOwnGet(x.stid))) : true, step:"main", q:"", back:back};
  if(!I0.z && !I0.t.start) ANED.d = false;
  anRender();
}
function anTgl(on){ return "<span class=\"an-tgl"+(on ? " on" : "")+"\" aria-hidden=\"true\"><i></i></span>"; }
function anRender(){
  var el = anEl(), card = el.querySelector(".ag-card"), st0 = card ? card.scrollTop : 0, h = "";
  if(ANED) h = anEdHTML(); else if(ANS) h = anSendHTML(); else if(ANT) h = anTipsHTML(); else if(ANF) h = anFwHTML(); else { anClose(); return; }
  var ae = document.activeElement, fid = ae && el.contains(ae) && ae.id ? ae.id : "", pos = fid ? ae.selectionStart : 0;
  el.innerHTML = "<div class=\"ag-card sh-card hl-card an-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+(ANED ? "Reise ankündigen" : ANS ? "Tipp schicken" : ANF ? "Weiterleiten" : "Tipps")+"\">"+h+"</div>";
  var was = !el.hidden; el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass"); if(!was) shIn(el); // ganz von unten einfahren wie „Tipps holen“
  card = el.querySelector(".ag-card"); if(card) card.scrollTop = st0; fillPhotos(el);
  if(fid && $(fid)){ var e2 = $(fid); e2.focus(); try { e2.setSelectionRange(pos, pos); } catch(e){} }
  anBind(el);
}
function anBind(el){
  var on = function(id, f){ var e = $(id); if(e) e.addEventListener("input", function(){ f(e.value); }); };
  on("anMsg", function(v){ if(ANED) ANED.msg = v; });
  on("anFrom", function(v){ if(ANED){ ANED.from = v; if(ANED.to && v && ANED.to < v) ANED.to = v; } });
  on("anTo", function(v){ if(ANED) ANED.to = v; });
  on("anSelQ", function(v){ if(ANED){ ANED.q = v; anSelList(); } });
  on("anTxt", function(v){ if(ANS){ ANS.txt = v; anSendBtn(); } });
  on("anQ", function(v){ if(ANS){ ANS.q = v; anSearch(v); } });
  on("anFwQ", function(v){ if(ANF){ ANF.q = v; var b = $("anFwList"); if(b) b.innerHTML = anFwRows(); } });
  el.querySelectorAll("textarea[data-note]").forEach(function(t){ t.addEventListener("input", function(){ var s = ANS && ANS.sel[t.getAttribute("data-note")]; if(s) s.note = t.value; }); });
}
function anEdHTML(){
  var E = ANED, me = PROF || {}, cr = me.creator===true;
  if(E.step==="sel") return anSelHTML();
  // Entwurf B (Ferdinand 08.12.): Reise-Karte mit Titelbild + Zeitraum-Schalter, Nachricht, runde Knöpfe „Wer sieht es“, blauer Hauptknopf
  var h = shHead(shBtn("anclose"), E.id ? "Ankündigung ändern" : "Reise ankündigen", "", "<span class=\"sh-sp\"></span>");
  var cv = tripCover(E.src), st = S.trips[E.src] || {}, nd = E.from && E.to ? Math.round((new Date(E.to) - new Date(E.from)) / 864e5) + 1 : 0;
  var when = E.z ? (E.d ? (E.from ? (E.to && E.to!==E.from ? rangeLabel(E.from, E.to) : shortD(E.from)) : "Datum wählen") : "ohne Datum") : (E.from ? rangeLabel(E.from, E.to) || shortD(E.from) : "noch ohne Termin");
  var canD = E.z || !!E.from;
  h += "<div class=\"an-hero\">"+(cv ? "<span class=\"an-im\"><img data-ph=\""+esc(cv)+"\" alt=\"\"></span>" : "<span class=\"an-im lt\" style=\"--cc:"+tripColor(E.src)+"\"><i>"+esc(tripInitials(st.name || E.name))+"</i></span>")+
    "<span class=\"an-ht\"><b>"+esc(E.name)+"</b><small>"+esc(when)+(nd > 1 && E.d ? " · "+nd+" Tage" : "")+"</small><small>"+(E.z ? "Datum mitschicken" : "Zeitraum mitschicken")+"</small></span>"+
    (canD ? "<button type=\"button\" class=\"an-htg\" data-act=\"andate\" aria-pressed=\""+E.d+"\" aria-label=\""+(E.z ? "Datum mitschicken" : "Zeitraum mitschicken")+"\">"+anTgl(E.d)+"</button>" : "")+"</div>";
  if(E.z && E.d) h += "<div class=\"an-dates\"><label><span>Von</span><input id=\"anFrom\" type=\"date\" value=\""+esc(E.from||"")+"\"></label><label><span>Bis</span><input id=\"anTo\" type=\"date\" value=\""+esc(E.to||"")+"\"></label></div>";
  h += "<div class=\"hl-lb\">Nachricht</div><label class=\"hl-fld an-ta\"><textarea id=\"anMsg\" rows=\"3\" maxlength=\"300\" placeholder=\"Wo soll ich unbedingt hin? Hast du Tipps?\" aria-label=\"Nachricht\">"+esc(E.msg)+"</textarea></label>";
  var nSel = anRcp({aud:"sel", sel:E.sel, grp:E.grp}, []).length, pk = E.aud==="sel" ? (E.pick || (E.grp.length && !E.sel.length ? "grp" : "sel")) : "";
  var rb = function(v, icn, lbl, on, act){ return "<button type=\"button\" class=\"an-rb"+(on ? " on" : "")+"\" data-act=\""+(act || "anaud")+"\" data-v=\""+v+"\" aria-pressed=\""+on+"\"><span>"+ic(icn)+"</span>"+lbl+"</button>"; };
  h += "<div class=\"hl-lb\">Wer sieht es</div><div class=\"an-rbs\" role=\"group\" aria-label=\"Wer sieht es\">"+rb("fr", "friends", "Alle Freunde", E.aud==="fr")+
    (FG.length ? rb("grp", "group", "Gruppen", pk==="grp") : "")+rb("sel", "useradd", "Auswahl", pk==="sel")+(cr ? rb("subs", "bell", "Abonnenten", E.subs, "ansubs") : "")+"</div>";
  if(E.aud==="sel") h += "<button type=\"button\" class=\"an-selsum\" data-act=\"ansel\">"+(nSel ? nSel+(nSel===1 ? " Freund" : " Freunde")+" gewählt" : "Noch niemand gewählt")+(anSelSum() ? " · "+esc(anSelSum()) : "")+ic("chev")+"</button>";
  var ok = E.aud==="fr" ? FR.friends.length > 0 || (cr && E.subs) : nSel > 0 || (cr && E.subs);
  // Ferdinand 08.12.: Mitteilung und Story wählbar (Standard: beides an)
  h += "<div class=\"ag-grp hl-isl an-opts\"><button type=\"button\" class=\"hl-row1 an-r\" data-act=\"annt\" aria-pressed=\""+E.nt+"\"><span class=\"hl-ri\">"+ic("bell")+"</span><span class=\"hl-rt\">Mitteilung senden<small>Bei ihnen unter Mitteilungen</small></span>"+anTgl(E.nt)+"</button>"+
    "<button type=\"button\" class=\"hl-row1 an-r\" data-act=\"anst\" aria-pressed=\""+E.st+"\"><span class=\"hl-ri\">"+ic("camera")+"</span><span class=\"hl-rt\">Als Story teilen<small>"+stDur()+" Std. in ihrer Story-Leiste</small></span>"+anTgl(E.st)+"</button>"+
    "<button type=\"button\" class=\"hl-row1 an-r\" data-act=\"anfwok\" aria-pressed=\""+E.fw+"\"><span class=\"hl-ri\">"+ic("share")+"</span><span class=\"hl-rt\">Freunde dürfen teilen<small>Weiterleiten oder in ihrer Story</small></span>"+anTgl(E.fw)+"</button></div>";
  h += "<button type=\"button\" class=\"an-main\" data-act=\"ansave\""+(ok ? "" : " disabled")+">"+ic("send")+"<span>"+(E.id ? "Speichern" : "Ankündigen")+"</span></button>";
  var until = E.z ? (E.d && (E.to || E.from)) || "" : E.to || "";
  h += "<p class=\"note an-end\">"+(until ? "Endet automatisch am "+esc(shortD(until)) : "Bleibt, bis du sie beendest")+" · Tipps siehst nur du</p>";
  if(!FR.friends.length && !cr) h += "<p class=\"note an-end\">Du hast noch keine Freunde, die es sehen könnten.</p>";
  return h;
}
function anSelSum(){ var E = ANED; if(!E) return ""; var g = E.grp.map(function(id){ var G = FG.filter(function(y){ return y.id===id; })[0]; return G ? G.n : ""; }).filter(Boolean);
  return g.concat(E.sel.length ? [E.sel.length+" einzeln"] : []).join(" · "); }
function anSelHTML(){
  var E = ANED, n = anRcp({aud:"sel", sel:E.sel, grp:E.grp}, []).length;
  var h = shHead(shBtn("anselback", true), "Wer sieht es", n ? n+(n===1 ? " Freund" : " Freunde") : "", "<button type=\"button\" class=\"sh-go\" data-act=\"anselback\">Fertig</button>");
  if(FG.length) h += "<div class=\"hl-lb\">Gruppen</div><div class=\"hl-chips an-chips\">"+FG.map(function(G){ var on = E.grp.indexOf(G.id) > -1; return "<button type=\"button\" class=\"hl-chip"+(on ? " on" : "")+"\" data-act=\"angrp\" data-v=\""+esc(G.id)+"\" aria-pressed=\""+on+"\">"+(on ? ic("ok") : "")+"<span>"+esc(G.n)+"</span></button>"; }).join("")+"</div>";
  h += "<label class=\"hl-fld an-q\">"+ic("anq")+"<input id=\"anSelQ\" type=\"search\" autocomplete=\"off\" placeholder=\"Freunde suchen\" value=\""+esc(E.q)+"\" aria-label=\"Freunde suchen\"></label>";
  h += "<div class=\"hl-lb\">Freunde</div><div class=\"ag-grp hl-isl an-list\" id=\"anSelList\">"+anSelRows()+"</div>";
  h += "<p class=\"note hl-foot\">Gruppen bleiben privat. Niemand sieht, wer die Ankündigung sonst bekommt.</p>";
  return h;
}
function anSelRows(){ var E = ANED, q = norm(E.q||""), inG = {};
  E.grp.forEach(function(id){ var G = FG.filter(function(y){ return y.id===id; })[0]; ((G && G.m)||[]).forEach(function(u){ inG[u] = 1; }); });
  var L = FR.friends.filter(function(f){ return !q || norm(f.name||"").indexOf(q) > -1; }).sort(function(a, b){ return String(a.name).localeCompare(b.name, "de"); });
  if(!L.length) return "<p class=\"note an-none\">"+(FR.friends.length ? "Niemand gefunden." : "Noch keine Freunde.")+"</p>";
  return L.map(function(f){ var on = E.sel.indexOf(f.uid) > -1 || !!inG[f.uid];
    return "<button type=\"button\" class=\"hl-row1 an-fr\" data-act=\"anfr\" data-v=\""+esc(f.uid)+"\" aria-pressed=\""+on+"\""+(inG[f.uid] ? " data-grp=\"1\"" : "")+">"+chAv(f.uid, "an-av")+"<span class=\"hl-rt\">"+esc(atn(f.name||""))+(inG[f.uid] ? "<small>über Gruppe</small>" : "")+"</span><span class=\"an-chk"+(on ? " on" : "")+"\">"+(on ? ic("ok") : "")+"</span></button>"; }).join(""); }
function anSelList(){ var b = $("anSelList"); if(b) b.innerHTML = anSelRows(); }
function anSave(){
  var E = ANED; if(!E || !acct.user) return;
  var me = PROF || {}, cr = me.creator===true;
  var src = S.trips[E.src]; if(!src) return;
  var x = E.id ? Object.assign({}, anGet(E.id)) : {id:uid("an"), at:Date.now(), rcp:[]};
  x.src = E.src; x.kind = E.z ? "z" : "t"; x.z = E.name; x.o = E.o; x.msg = String(E.msg||"").trim().slice(0, 300);
  x.from = E.d ? E.from||"" : ""; x.to = E.d ? (E.to || "") : "";
  if(E.z && x.from && !x.to) x.to = x.from;
  x.until = E.z ? x.to || "" : src.end || ""; x.aud = E.aud; x.sel = E.aud==="sel" ? E.sel.slice() : []; x.grp = E.aud==="sel" ? E.grp.slice() : []; x.subs = cr && E.subs; x.end = false; x.upd = Date.now(); x.nt = E.nt ? true : false; x.fw = E.fw ? true : false; var wantSt = !!E.st;
  var go = function(subs){ var rcp = anRcp(x, subs); var n = rcp.length;
    var s0 = x.stid && stOwnGet(x.stid), hasSt = !!(s0 && stLive(s0)); if(!wantSt && hasSt) anStoryDel(x);
    anWrite(x, rcp, {}).then(function(r){ if(wantSt && !hasSt && n && r && r.ok) anStory(x, rcp); if(r && r.n && r.ok < r.n) toast(r.ok ? "Ankündigung erreicht "+r.ok+" von "+r.n+" Personen" : "Ankündigung konnte nicht verschickt werden", false); }); ANED = null; toast(n ? "Angekündigt · "+n+(n===1 ? " Person sieht es" : " Personen sehen es") : "Angekündigt", false); anTipsOpen(x.id); };
  if(x.subs && fbDb) subRef(anMe()).collection("by").limit(5000).get().then(function(qs){ go(qs.docs.map(function(d){ return d.id; })); }, function(){ go([]); });
  else go(x.subs ? (typeof ANTSUBS!=="undefined" ? ANTSUBS : []) : []);
}
function anEnd(id){
  var x = anGet(id); if(!x) return;
  askConfirm("Ankündigung beenden?", "Freunde sehen sie danach nicht mehr und können keine Tipps mehr schicken. Erhaltene Tipps bleiben.", "Beenden", function(){
    anWrite(Object.assign({}, x), [], {end:true}); anStoryDel(x); toast("Ankündigung beendet", false); anRender(); });
}

/* ---------- Tipps-Eingang ---------- */
function anTipsOpen(id){ if(!anGet(id)) return; closeMenus(); ANED = null; ANS = null; ANF = null; ANT = {id:id, hid:false, f:""}; anRender(); }
function anTipsFor(src){ var L = AN.mine.filter(function(x){ return x.src===src; }).sort(function(a, b){ return b.at - a.at; }); return L[0] || null; }
function anTipsHTML(){
  var x = anGet(ANT.id); if(!x){ return shHead(shBtn("anclose"), "Tipps", "", "")+"<p class=\"note an-none\">Diese Ankündigung gibt es nicht mehr.</p>"; }
  var ext = function(t){ return !isFriendU(t.from); }, Lall = anTipsOf(x.id), nEx = Lall.filter(ext).length, f = nEx ? ANT.f||"" : "";
  var act = anActive(x), L = Lall.filter(function(t){ return !f || (f==="ex")===ext(t); }), hid = L.filter(function(t){ return t.st==="h"; }), vis = L.filter(function(t){ return t.st!=="h"; });
  var h = shHead(shBtn("anclose"), "Tipps · "+esc(x.z), "", tvKn("tips", x.id, "sh-x tvk-sh"));
  var who = x.aud==="fr" ? "Alle Freunde" : (x.rcp||[]).length+((x.rcp||[]).length===1 ? " Person" : " Personen");
  h += "<div class=\"ag-grp hl-isl an-isl\">"+(act ? "<button type=\"button\" class=\"hl-row1\" data-act=\"anedit\" data-v=\""+esc(x.id)+"\"><span class=\"hl-ri\">"+ic("eye")+"</span><span class=\"hl-rt\">Angekündigt"+(x.from ? " · "+esc(anWhen(x)) : "")+"<small>"+esc(who)+(x.subs ? " · Abonnenten" : "")+" · "+(x.until ? "endet am "+esc(shortD(x.until)) : "bis du sie beendest")+"</small></span>"+ic("chev")+"</button>"
    : "<div class=\"hl-row1\"><span class=\"hl-ri\">"+ic("eye")+"</span><span class=\"hl-rt\">Ankündigung beendet<small>Erhaltene Tipps bleiben hier</small></span></div>")+anFwSumRow(x)+"</div>";
  // Ferdinand 16.12.2026: Tipps unterscheiden nach eigenen Freunden und Externen (über Weiterleiten/Story)
  if(nEx){ var cp = function(v, l, n){ return "<button type=\"button\" class=\"hl-chip"+(f===v ? " on" : "")+"\" data-act=\"antipf\" data-v=\""+v+"\" aria-pressed=\""+(f===v)+"\"><span>"+l+(n!=null ? " · "+n : "")+"</span></button>"; };
    h += "<div class=\"hl-chips an-chips an-tf\" role=\"group\" aria-label=\"Tipps filtern\">"+cp("", "Alle", Lall.length)+cp("fr", "Freunde", Lall.length - nEx)+cp("ex", "Extern", nEx)+"</div>"; }
  if(!vis.length) h += "<p class=\"note an-none\">"+(L.length ? "Alle Tipps ausgeblendet." : emIc("bulb")+"Noch keine Tipps. Sobald dir jemand etwas schickt, steht es hier.")+"</p>";
  var by = {}, ord = [];
  vis.forEach(function(t){ if(!by[t.from]){ by[t.from] = []; ord.push(t.from); } by[t.from].push(t); });
  ord.forEach(function(u){ var T0 = by[u], n = T0.filter(function(t){ return !t.st; }).length;
    var via = T0.filter(function(t){ return t.via; })[0], ex = !isFriendU(u);
    h += "<div class=\"an-who\">"+chAv(u, "an-av s")+"<b>"+esc(atn(anName(u, T0[0].fromN)))+"</b>"+(ex ? "<em class=\"an-ex\">"+(via ? "über "+esc(atn(anName(via.via, anFwName(x.id, via.via)))) : "Extern")+"</em>" : "")+"<span>· "+esc(chTime(T0[0].at))+"</span>"+(n ? "<i class=\"an-cnt\">"+n+"</i>" : "")+"</div><div class=\"ag-grp hl-isl an-tips\">"+T0.map(anTipHTML).join("")+"</div>"; });
  if(hid.length) h += "<button type=\"button\" class=\"an-more\" data-act=\"anhid\">"+(ANT.hid ? "Ausgeblendete verbergen" : hid.length+" ausgeblendet · zeigen")+"</button>"+(ANT.hid ? "<div class=\"ag-grp hl-isl an-tips an-hidden\">"+hid.map(anTipHTML).join("")+"</div>" : "");
  if(act) h += "<button type=\"button\" class=\"hl-del\" data-act=\"anend\" data-v=\""+esc(x.id)+"\">Ankündigung beenden</button>";
  else if(S.trips[x.src]) h += "<button type=\"button\" class=\"an-main g\" data-act=\"annew\" data-v=\""+esc(x.src)+"\">"+ic("send")+"<span>Erneut ankündigen</span></button>";
  return h;
}
function anFwName(pid, u){ var f = (AN.fw||[]).filter(function(y){ return y.pid===pid && y.via===u; })[0]; return f ? f.vian : ""; }
// „Geteilt von Anna (3), Ben“ – wer die Ankündigung weitergeleitet bzw. in seiner Story geteilt hat
function anFwSumRow(x){ var F = anFwOf(x.id); if(!F.length) return ""; var by = {}, o = [];
  F.forEach(function(f){ if(!by[f.via]){ by[f.via] = {n:0, nm:f.vian}; o.push(f.via); } by[f.via].n++; });
  return "<div class=\"hl-row1 an-fwsum\"><span class=\"hl-ri\">"+ic("share")+"</span><span class=\"hl-rt\">Geteilt von "+esc(o.map(function(u){ return atn(anName(u, by[u].nm)); }).join(", "))+"<small>"+F.length+(F.length===1 ? " weitere Person erreicht" : " weitere Personen erreicht")+"</small></span></div>"; }
function anTipHTML(t){
  var chat = "<button type=\"button\" class=\"an-pill g ic\" data-act=\"antipchat\" data-v=\""+esc(t.from)+"\" data-p=\""+esc(t.pid)+"\" aria-label=\"Im Chat antworten\">"+ic("comment")+"</button>";
  var acts = t.st==="m" ? "<span class=\"an-pill ok\">"+ic("ok")+"<span>"+(t.kind==="t" ? "Behalten" : "Gemerkt")+"</span></span>" :
    t.st==="h" ? "<button type=\"button\" class=\"an-pill g\" data-act=\"antipst\" data-v=\""+esc(t.id)+"\" data-st=\"\">Wieder zeigen</button>" :
    "<button type=\"button\" class=\"an-pill p\" data-act=\"antipst\" data-v=\""+esc(t.id)+"\" data-st=\"m\">"+ic("save")+"<span>"+(t.kind==="t" ? "Behalten" : "Merken")+"</span></button><button type=\"button\" class=\"an-pill g\" data-act=\"antipst\" data-v=\""+esc(t.id)+"\" data-st=\"h\">Ausblenden</button>";
  var top = t.kind==="t" ? "<div class=\"an-t1\"><span class=\"hl-ri\">"+ic("txt")+"</span><span class=\"an-tx\">"+esc(t.note||"")+"</span></div>" :
    "<div class=\"an-t1\"><span class=\"hl-ri\">"+icon(CATNAME[t.c] ? t.c : "sight")+"</span><span class=\"hl-rt\">"+esc(t.n||"Ort")+"<small>"+esc([CATNAME[t.c] || "", t.addr||""].filter(Boolean).join(" · "))+"</small></span>"+(t.rate ? "<span class=\"an-rate\">"+esc(t.rate)+"</span>" : "")+"</div>"+(t.note ? "<q class=\"an-q2\">"+esc(t.note)+"</q>" : "");
  return "<div class=\"an-tip"+(t.st ? " st-"+t.st : "")+"\" data-tip=\""+esc(t.id)+"\">"+top+"<div class=\"an-bb\">"+acts+chat+"</div></div>";
}
function anTipSt(id, st){
  var t = AN.tips.filter(function(x){ return x.id===id; })[0]; if(!t) return;
  var x = anGet(t.pid);
  if(st==="m" && t.kind!=="t"){
    var tr = x && S.trips[x.src], q = {n:t.n, c:CATNAME[t.c] ? t.c : "sight", la:+t.la, lo:+t.lo, addr:t.addr||"", note:"Tipp von "+atn(anName(t.from, t.fromN))+(t.note ? ": "+String(t.note).slice(0, 300) : ""), rec:{by:t.from, name:anName(t.from, t.fromN)}};
    if(!hasLoc(q)){ toast("Dieser Tipp hat keine Lage.", false); return; }
    if(tr && tr.ziel && !tr.arch){ var a = zielAdd(x.src, q); if(a){ save(); toast(a.dup ? "„"+t.n+"“ war schon in „"+tr.name+"“" : "„"+t.n+"“ gemerkt in „"+tr.name+"“", false); } }
    else if(tr && !tr.arch && !isViewerOf(x.src)){
      if(dcInT(tr, q)) toast("„"+t.n+"“ ist schon in „"+tr.name+"“", false);
      else { var pid = uid("w"); tr.places[pid] = {id:pid, n:String(q.n).slice(0, 80), c:q.c, la:q.la, lo:q.lo, addr:q.addr, note:q.note, list:(tr.lists && tr.lists[0] || {}).id || null, rec:q.rec}; save(); toast("„"+t.n+"“ ist jetzt gemerkt in „"+tr.name+"“", false); if(x.src===S.cur){ dirty(); renderSheet(); scheduleOverlay(); } }
    } else merken(q);
  }
  t.st = st; anRender();
  if(fbDb && acct.user) anCol("tips", anMe()).doc(id).update({st:st}).catch(function(){});
}

/* ---------- Ankündigung anderer ansehen (Pop-up) und Tipp schicken ---------- */
function anShow(key){
  var x = anIn(key); if(!x || !anActive(x)){ toast("Diese Ankündigung ist beendet", false); return; }
  anSentLoad(x);
  var n = AN.sent[key] || 0, h = "<div class=\"pop-card an-show\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Ankündigung\">"+buHead("Reise-Ankündigung", "data-act=\"catclose\"")+"<div class=\"an-sh\">"+chAv(x.by, "an-av l")+"<div><b>Fährt nach "+esc(x.z)+"</b><small>"+esc(atn(anName(x.by, x.byn)))+" · "+esc(anWhen(x))+"</small>"+(x.via ? "<small class=\"an-via\">"+ic("share", "ii")+" Geteilt von "+esc(atn(anName(x.via, x.vian)))+"</small>" : "")+"</div></div>"+
    (x.msg ? "<p class=\"an-msg\">„"+esc(x.msg)+"“</p>" : "")+(n ? "<p class=\"note an-sent\">"+ic("ok", "ii")+" Du hast schon "+n+(n===1 ? " Tipp" : " Tipps")+" geschickt</p>" : "")+
    "<div class=\"an-shr\"><button type=\"button\" class=\"an-pill g\" data-act=\"anchat\" data-v=\""+esc(key)+"\">"+ic("comment")+"<span>Schreiben</span></button>"+
    (anCanFw(x) ? "<button type=\"button\" class=\"an-pill g\" data-act=\"anfw\" data-v=\""+esc(key)+"\">"+ic("share")+"<span>Weiterleiten</span></button><button type=\"button\" class=\"an-pill g\" data-act=\"anrepost\" data-v=\""+esc(key)+"\">"+ic("again")+"<span>In meiner Story teilen</span></button>" : "")+"</div>"+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go an-main\" data-act=\"ansend\" data-v=\""+esc(key)+"\">"+ic("bulb")+"<span>Tipp schicken</span></button></div></div>";
  $("catPop").innerHTML = h; $("catPop").hidden = false;
}
function anSentLoad(x){ if(!fbDb || !acct.user || AN.sent[x.key]!=null) return; AN.sent[x.key] = 0;
  anCol("tips", x.by).where("from", "==", anMe()).where("pid", "==", x.pid).get().then(function(qs){ AN.sent[x.key] = qs.size; if(!$("catPop").hidden && $("catPop").querySelector(".an-show")) anShow(x.key); }, function(){}); }
// eigene bewertete, besuchte Orte im Gebiet der Ankündigung (nur eigene Reisen, nicht als Beobachter)
function anOwnPlaces(x){
  var out = [], seen = {}, me = rateMe(), os = x.o || [];
  Object.keys(S.trips).forEach(function(tid){ var t = S.trips[tid]; if(!t || t.ziel || t.arch || isViewerOf(tid) || !t.places) return;
    Object.keys(t.places).forEach(function(id){ var p = t.places[id]; if(!p || p.of || p.k==="hotel" || !hasLoc(p)) return;
      if(!(t.done||{})[id]) return; if(!os.some(function(o){ return zIn(o, p); })) return;
      var r = rateOfT(t, tid, id, me), k = zKey(p.n)+"@"+(+p.la).toFixed(3); if(seen[k]) return; seen[k] = 1;
      out.push({k:"o:"+tid+":"+id, n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||"", r:r, rate:r && rateDef(r) ? rateDef(r)[1] : ""}); }); });
  return out.sort(function(a, b){ return rateRank(a.r) - rateRank(b.r) || String(a.n).localeCompare(b.n); });
}
function anSendOpen(key){
  var x = anIn(key); if(!x) return; closeCatPop(); closeMenus();
  ANED = null; ANT = null; ANF = null; ANS = {key:key, tab:"p", sel:{}, ord:[], q:"", hits:[], txt:"", own:anOwnPlaces(x)}; anRender();
}
function anSendHTML(){
  var A = ANS, x = anIn(A.key); if(!x) return shHead(shBtn("anclose"), "Tipp", "", "")+"<p class=\"note an-none\">Diese Ankündigung ist beendet.</p>";
  var nm = anName(x.by, x.byn), h = shHead(shBtn("anclose"), "Tipp für "+esc(atn(nm)), esc(x.z), "<span class=\"sh-sp\"></span>");
  h += "<div class=\"hl-seg an-tab\" role=\"tablist\"><button type=\"button\" role=\"tab\" aria-selected=\""+(A.tab==="p")+"\" class=\""+(A.tab==="p" ? "on" : "")+"\" data-act=\"antab\" data-v=\"p\">"+ic("pin")+"<span>Ort</span></button><button type=\"button\" role=\"tab\" aria-selected=\""+(A.tab==="t")+"\" class=\""+(A.tab==="t" ? "on" : "")+"\" data-act=\"antab\" data-v=\"t\">"+ic("txt")+"<span>Text</span></button></div>";
  if(A.tab==="t"){
    h += "<label class=\"hl-fld an-ta big\"><textarea id=\"anTxt\" rows=\"5\" maxlength=\"600\" placeholder=\"z. B. Anreise, Tickets, Wetter, was man wissen sollte …\" aria-label=\"Tipp\">"+esc(A.txt)+"</textarea></label>";
    h += "<p class=\"note hl-foot\">Allgemeine Hinweise ohne Ort. Nur "+esc(atn(nm))+" sieht deinen Tipp.</p>";
  } else {
    h += "<label class=\"hl-fld an-q\">"+ic("anq")+"<input id=\"anQ\" type=\"search\" autocomplete=\"off\" placeholder=\"Ort in "+esc((x.o && x.o[0] && x.o[0].n) || x.z)+" suchen\" value=\""+esc(A.q)+"\" aria-label=\"Ort suchen\"></label>";
    h += "<div id=\"anHits\">"+anHitsHTML()+"</div>";
    var extra = A.ord.filter(function(k){ return !/^o:/.test(k); });
    if(extra.length) h += "<div class=\"hl-lb\">Ausgewählt</div><div class=\"ag-grp hl-isl an-list\">"+extra.map(function(k){ return anPlRow(A.sel[k], true); }).join("")+"</div>";
    h += "<div class=\"hl-lb\">Deine Orte"+(x.o && x.o[0] && x.o[0].n ? " in "+esc(x.o[0].n) : "")+"</div>";
    h += A.own.length ? "<div class=\"ag-grp hl-isl an-list\">"+A.own.map(function(p){ return anPlRow(A.sel[p.k] || p, !!A.sel[p.k]); }).join("")+"</div>" : "<p class=\"note an-none\">Du warst hier noch nicht. Suche oben nach Orten, die du empfehlen willst.</p>";
    h += "<p class=\"note hl-foot\">"+ic("lock", "ii")+" Nur "+esc(atn(nm))+" sieht deine Tipps.</p>";
  }
  h += "<button type=\"button\" class=\"an-main\" id=\"anSendBtn\" data-act=\"anpost\">"+ic("send")+"<span></span></button>";
  setTimeout(anSendBtn, 0);
  return h;
}
function anPlRow(p, on){ return "<div class=\"an-pl"+(on ? " on" : "")+"\"><button type=\"button\" class=\"hl-row1\" data-act=\"anpick\" data-v=\""+esc(p.k)+"\" aria-pressed=\""+on+"\"><span class=\"hl-ri\">"+icon(CATNAME[p.c] ? p.c : "sight")+"</span><span class=\"hl-rt\">"+esc(p.n)+"<small>"+esc([CATNAME[p.c]||"", p.addr||""].filter(Boolean).join(" · "))+"</small></span>"+(p.rate ? "<span class=\"an-rate\">"+esc(p.rate)+"</span>" : "")+"<span class=\"an-chk"+(on ? " on" : "")+"\">"+(on ? ic("ok") : "")+"</span></button>"+
  (on ? "<label class=\"an-note\"><textarea rows=\"2\" maxlength=\"400\" data-note=\""+esc(p.k)+"\" placeholder=\"Notiz (optional)\" aria-label=\"Notiz zu "+esc(p.n)+"\">"+esc(p.note||"")+"</textarea></label>" : "")+"</div>"; }
function anHitsHTML(){ var A = ANS; if(!A || !A.q || A.q.trim().length < 2) return "";
  if(A.busy && !A.hits.length) return "<p class=\"note an-none\">Sucht …</p>";
  if(!A.hits.length) return "<p class=\"note an-none\">Nichts gefunden.</p>";
  return "<div class=\"ag-grp hl-isl an-list an-hits\">"+A.hits.map(function(r, i){ return "<button type=\"button\" class=\"hl-row1\" data-act=\"anhit\" data-v=\""+i+"\"><span class=\"hl-ri\">"+icon(r.c)+"</span><span class=\"hl-rt\">"+esc(r.n)+"<small>"+esc(r.addr)+"</small></span>"+ic("plus")+"</button>"; }).join("")+"</div>"; }
var anSrT = null;
function anSearch(q){
  clearTimeout(anSrT); var A = ANS, x = A && anIn(A.key); if(!x) return;
  if(q.trim().length < 2){ A.hits = []; var b0 = $("anHits"); if(b0) b0.innerHTML = ""; return; }
  A.busy = true;
  anSrT = setTimeout(function(){ var o = (x.o||[])[0] || {}, bias = hasLoc(o) ? "&lat="+(+o.la).toFixed(3)+"&lon="+(+o.lo).toFixed(3) : "";
    fetch("https://photon.komoot.io/api/?q="+encodeURIComponent(q)+"&limit=6&lang=de"+bias).then(function(r){ return r.json(); }).then(function(j){
      if(!ANS || ANS.q!==q) return;
      ANS.hits = (j.features||[]).map(function(f){ var pr = f.properties||{}, co = f.geometry && f.geometry.coordinates; if(!co || !pr.name) return null; var v = pr.osm_value || "";
        return {n:String(pr.name).slice(0, 80), c:/restaurant|fast_food|biergarten/.test(v) ? "essen" : /cafe|ice_cream/.test(v) ? "cafe" : /bar|pub/.test(v) ? "bar" : (CATNAME[POICLASS[v]] ? POICLASS[v] : "sight"), la:+(+co[1]).toFixed(6), lo:+(+co[0]).toFixed(6), addr:[[pr.street, pr.housenumber].filter(Boolean).join(" "), pr.city || pr.district].filter(Boolean).join(", ").slice(0, 120)}; }).filter(Boolean);
      ANS.busy = false; var b = $("anHits"); if(b) b.innerHTML = anHitsHTML();
    }).catch(function(){ if(ANS){ ANS.busy = false; ANS.hits = []; var b2 = $("anHits"); if(b2) b2.innerHTML = "<p class=\"note an-none\">Suche nicht erreichbar.</p>"; } });
  }, 350);
}
function anPick(k){ var A = ANS; if(!A) return;
  if(A.sel[k]){ delete A.sel[k]; A.ord = A.ord.filter(function(y){ return y!==k; }); }
  else { var p = A.own.filter(function(y){ return y.k===k; })[0]; if(!p) return; A.sel[k] = Object.assign({note:""}, p); A.ord.push(k); }
  anRender(); }
function anHit(i){ var A = ANS, r = A && A.hits[i]; if(!r) return; var k = "s:"+zKey(r.n)+"@"+r.la.toFixed(4)+","+r.lo.toFixed(4);
  if(!A.sel[k]){ A.sel[k] = Object.assign({k:k, note:"", rate:""}, r); A.ord.push(k); }
  A.q = ""; A.hits = []; anRender(); }
function anSendN(){ var A = ANS; if(!A) return 0; return A.tab==="t" ? (A.txt.trim() ? 1 : 0) : A.ord.length; }
function anSendBtn(){ var b = $("anSendBtn"); if(!b) return; var n = anSendN(); b.disabled = !n; b.querySelector("span").textContent = n > 1 ? n+" Tipps schicken" : "Tipp schicken"; }
function anPost(){
  var A = ANS, x = A && anIn(A.key); if(!x || !acct.user) return; var n = anSendN(); if(!n) return;
  var me = anMe(), base = {from:me, fromN:anMyName(), pid:x.pid, at:Date.now(), st:""}; if(x.via) base.via = x.via;
  var docs = A.tab==="t" ? [Object.assign({kind:"t", note:A.txt.trim().slice(0, 600)}, base)] :
    A.ord.map(function(k){ var p = A.sel[k]; return Object.assign({kind:"p", n:String(p.n).slice(0, 80), c:CATNAME[p.c] ? p.c : "sight", la:+p.la, lo:+p.lo, addr:String(p.addr||"").slice(0, 120), rate:p.rate||"", note:String(p.note||"").trim().slice(0, 400)}, base); });
  var nm = anName(x.by, x.byn), done = function(){ AN.sent[A.key] = (AN.sent[A.key]||0) + docs.length; anClose(); toast(docs.length+(docs.length===1 ? " Tipp" : " Tipps")+" an "+atn(nm)+" geschickt", false); };
  if(!fbDb){ AN.sentDocs = (AN.sentDocs||[]).concat(docs); done(); return; }
  var b = fbDb.batch(); docs.forEach(function(d){ b.set(anCol("tips", x.by).doc(), d); });
  b.commit().then(done, function(e){ toast("Tipp konnte nicht gesendet werden"+(e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : ""), false); });
}

/* ---------- Weiterleiten (Ferdinand 16.12.2026): an ausgewählte eigene Freunde oder per Story an alle ---------- */
function anFwOpen(key){ var x = anIn(key); if(!anCanFw(x)){ toast("Diese Ankündigung kann nicht geteilt werden", false); return; }
  closeCatPop(); closeMenus(); ANED = null; ANS = null; ANT = null; ANF = {key:key, sel:[], q:"", done:AN.fwDone && AN.fwDone[key] || {}}; anRender(); }
function anFwCands(x){ return FR.friends.filter(function(f){ return f.uid && f.uid!==x.by && !(typeof isBlocked==="function" && isBlocked(f.uid)); }); }
function anFwHTML(){
  var F = ANF, x = anIn(F.key); if(!x) return shHead(shBtn("anclose"), "Weiterleiten", "", "")+"<p class=\"note an-none\">Diese Ankündigung ist beendet.</p>";
  var nm = anName(x.by, x.byn), n = F.sel.length, h = shHead(shBtn("anclose"), "Weiterleiten", esc(x.z), "<span class=\"sh-sp\"></span>");
  h += "<div class=\"an-sh an-fwh\">"+chAv(x.by, "an-av")+"<div><b>"+esc(atn(nm))+" fährt nach "+esc(x.z)+"</b><small>"+esc(anWhen(x))+"</small></div></div>";
  h += "<label class=\"hl-fld an-q\">"+ic("anq")+"<input id=\"anFwQ\" type=\"search\" autocomplete=\"off\" placeholder=\"Freunde suchen\" value=\""+esc(F.q)+"\" aria-label=\"Freunde suchen\"></label>";
  h += "<div class=\"hl-lb\">Deine Freunde</div><div class=\"ag-grp hl-isl an-list\" id=\"anFwList\">"+anFwRows()+"</div>";
  h += "<p class=\"note hl-foot\">"+ic("lock", "ii")+" Sie sehen nur Ziel, Zeitraum und Nachricht und können "+esc(atn(nm))+" Tipps schicken. "+esc(atn(nm))+" sieht, dass es über dich kam.</p>";
  h += "<button type=\"button\" class=\"an-main\" id=\"anFwBtn\" data-act=\"anfwgo\""+(n ? "" : " disabled")+">"+ic("share")+"<span>"+(n ? "An "+n+(n===1 ? " Freund" : " Freunde")+" weiterleiten" : "Freunde wählen")+"</span></button>";
  return h;
}
function anFwRows(){ var F = ANF, x = F && anIn(F.key); if(!x) return ""; var q = norm(F.q||"");
  var L = anFwCands(x).filter(function(f){ return !q || norm(f.name||"").indexOf(q) > -1; }).sort(function(a, b){ return String(a.name).localeCompare(b.name, "de"); });
  if(!L.length) return "<p class=\"note an-none\">"+(FR.friends.length ? "Niemand gefunden." : "Noch keine Freunde.")+"</p>";
  return L.map(function(f){ var dn = !!F.done[f.uid], on = dn || F.sel.indexOf(f.uid) > -1;
    return "<button type=\"button\" class=\"hl-row1 an-fr\" data-act=\"anfwpick\" data-v=\""+esc(f.uid)+"\" aria-pressed=\""+on+"\""+(dn ? " disabled" : "")+">"+chAv(f.uid, "an-av")+"<span class=\"hl-rt\">"+esc(atn(f.name||""))+(dn ? "<small>weitergeleitet</small>" : "")+"</span><span class=\"an-chk"+(on ? " on" : "")+"\">"+(on ? ic("ok") : "")+"</span></button>"; }).join(""); }
function anFwPick(u){ var F = ANF; if(!F || F.done[u]) return; var i = F.sel.indexOf(u); if(i > -1) F.sel.splice(i, 1); else F.sel.push(u);
  var b = $("anFwList"); if(b) b.innerHTML = anFwRows(); var g = $("anFwBtn"), n = F.sel.length; if(g){ g.disabled = !n; g.querySelector("span").textContent = n ? "An "+n+(n===1 ? " Freund" : " Freunde")+" weiterleiten" : "Freunde wählen"; } }
// Kopie für einen Freund: Inhalt unverändert (Regel prüft gegen die eigene Kopie), dazu via/vian, fw:false (nur eine Stufe)
function anFwDoc(x){ var d = {}; ["by", "byn", "pid", "z", "o", "from", "to", "msg", "until", "at", "nt"].forEach(function(k){ if(x[k]!==undefined) d[k] = x[k]; }); d.via = anMe(); d.vian = anMyName().slice(0, 80); d.fw = false; return d; }
function anFwSend(x, L){
  var me = anMe(), d = anFwDoc(x); AN.fwDone = AN.fwDone || {}; var dn = AN.fwDone[x.key] = AN.fwDone[x.key] || {};
  if(!fbDb){ L.forEach(function(u){ dn[u] = 1; }); AN.fwSent = (AN.fwSent||[]).concat(L.map(function(u){ return {rcp:u, key:x.key}; })); return Promise.resolve({ok:L.length, n:L.length}); }
  // einzeln schreiben (je Kopie mehrere Regel-Nachschlagungen, siehe Fehler 08.12. zum Sammel-Schreiben); vorhandene Kopie = hatte es schon
  return Promise.all(L.map(function(u){ var b = fbDb.batch();
    b.set(anCol("in", u).doc(x.key), d); b.set(anCol("fw", x.by).doc(x.pid+"_"+u), {via:me, vian:d.vian, rcp:u, pid:x.pid, at:Date.now()});
    return b.commit().then(function(){ dn[u] = 1; return 1; }, function(){ dn[u] = 1; return 0; }); }))
    .then(function(r){ return {ok:r.reduce(function(a, v){ return a + v; }, 0), n:L.length}; });
}
function anFwGo(){ var F = ANF, x = F && anIn(F.key); if(!x || !F.sel.length) return; var L = F.sel.slice();
  anFwSend(x, L).then(function(r){ toast(r.ok ? "An "+r.ok+(r.ok===1 ? " Freund" : " Freunde")+" weitergeleitet"+(r.ok < r.n ? " · "+(r.n - r.ok)+" hatten sie schon" : "") : "Die gewählten Freunde haben sie schon", false); });
  anClose(); }
// In meiner Story teilen: an alle eigenen Freunde weiterleiten (damit sie Tipps schicken können) + eigene Story mit der Ankündigung
function anRepost(key){ var x = anIn(key); if(!anCanFw(x) || !acct.user){ toast("Diese Ankündigung kann nicht geteilt werden", false); return; }
  closeCatPop(); var L = anFwCands(x).map(function(f){ return f.uid; });
  anFwSend(x, L).then(function(){ });
  if(!fbDb || typeof stCol!=="function"){ AN.repost = (AN.repost||[]).concat([key]); toast("In deiner Story geteilt", false); return; }
  var me = anMe(), now = Date.now(), exp = now + stDur()*3600000, ref = stCol(me).doc();
  var an = {pid:x.pid, z:String(x.z||"").slice(0, 200), from:x.from||"", tt:x.to||"", msg:x.msg||"", by:x.by, byn:String(x.byn||"").slice(0, 80)};
  var d = {by:me, lv:"f", at:now, tx:"", exp:stTs(exp), th:"", pl:null, tr:"", name:(PROF && PROF.name)||"", an:an, fw:false};
  var y = {id:ref.id, tx:"", by:me, lv:"f", to:[], at:now, exp:exp, th:"", pl:null, tr:"", name:d.name, an:an, fw:false};
  ref.set(d).then(function(){ if(!stOwnGet(y.id)) ST.own.unshift(y); stIdxWrite(); stRowRender(); toast("In deiner Story geteilt · deine Freunde können Tipps schicken", false); },
    function(){ toast("Story konnte nicht geteilt werden", false); });
}

/* ---------- Anzeige an anderen Stellen: Profil-Kreise, Entdecken-Leiste, Knöpfe an Reise und Ziel ---------- */
function anHc(act, v, img, label, cnt){ return "<button type=\"button\" class=\"pfo-hc mit an-hc\" data-act=\""+act+"\" data-v=\""+esc(v)+"\"><span>"+img+"<em class=\"an-cal\">"+ic("cal")+"</em>"+(cnt ? "<b class=\"an-n\">"+cnt+"</b>" : "")+"</span><i>"+esc(label)+"</i></button>"; }
function anCityPh(){ return "<i class=\"an-ph\">"+ic("plane")+"</i>"; }
function anOwnCircles(){ return AN.mine.filter(anActive).sort(function(a, b){ return b.at - a.at; }).map(function(x){ return anHc("antips", x.id, anCityPh(), (x.o && x.o[0] && x.o[0].n) || x.z, anNewTips(x.id)); }).join(""); }
function anFriendCircles(u){ return anInboxList(null).filter(function(x){ return x.by===u; }).map(function(x){ return anHc("anshow", x.key, anCityPh(), (x.o && x.o[0] && x.o[0].n) || x.z); }).join(""); }
function anDcHTML(src){
  if(!acct.user || src==="all") return ""; var L = anInboxList(src==="friends");
  if(!L.length) return "";
  return "<section class=\"an-dc\" aria-label=\"Freunde planen\"><div class=\"an-dch\"><b>"+(src==="friends" ? "Freunde planen" : "Geplant")+"</b><span>"+L.length+"</span></div><div class=\"an-dcr\">"+L.map(function(x){
    return "<div class=\"an-dcc\"><button type=\"button\" class=\"an-dct\" data-act=\"anshow\" data-v=\""+esc(x.key)+"\">"+chAv(x.by, "an-av")+"<b>"+esc(x.z)+"</b><small>"+esc(anName(x.by, x.byn))+" · "+esc(anWhen(x))+"</small></button>"+
      "<button type=\"button\" class=\"an-pill ok\" data-act=\"ansend\" data-v=\""+esc(x.key)+"\">"+ic("bulb")+"<span>Tipp schicken</span></button></div>"; }).join("")+"</div></section>";
}
// Knopf im Reise-Menü bzw. am Ziel: „Ankündigen“ oder „Tipps“ (mit Zahl neuer Tipps)
function anBtnInfo(src){ var x = anFor(src), last = anTipsFor(src); if(x && anActive(x)) return {on:true, n:anNewTips(x.id), id:x.id}; if(last && anTipsOf(last.id).length) return {on:false, n:anNewTips(last.id), id:last.id, old:true}; return {on:false, n:0, id:""}; }
function anCanFor(src){ var t = S.trips[src]; return !!(acct.user && t && !t.arch && !isViewerOf(src) && (t.ziel || tripStatus(t)!=="done")); }

function anAct(a, t){
  var v = t.getAttribute("data-v");
  switch(a){
    case "anopen": anOpen(v); break;
    case "annew": anEdit(v, null); break;
    case "anclose": if(ANED && ANED.back && ANED.step==="main" && anGet(ANED.back)) anTipsOpen(ANED.back); else anClose(); break;
    case "andate": if(ANED){ ANED.d = !ANED.d; anRender(); } break;
    case "anaud": if(ANED){ if(v==="fr"){ ANED.aud = "fr"; ANED.pick = ""; } else { ANED.aud = "sel"; ANED.pick = v; ANED.step = "sel"; ANED.q = ""; } anRender(); } break;
    case "ansel": if(ANED){ ANED.step = "sel"; ANED.q = ""; anRender(); } break;
    case "anselback": if(ANED){ ANED.step = "main"; anRender(); } break;
    case "angrp": if(ANED){ var i = ANED.grp.indexOf(v); if(i > -1) ANED.grp.splice(i, 1); else ANED.grp.push(v); anRender(); } break;
    case "anfr": if(ANED){ if(t.getAttribute("data-grp")){ toast("Über eine gewählte Gruppe dabei", false); break; } var j = ANED.sel.indexOf(v); if(j > -1) ANED.sel.splice(j, 1); else ANED.sel.push(v); anRender(); } break;
    case "ansubs": if(ANED){ ANED.subs = !ANED.subs; anRender(); } break;
    case "annt": if(ANED){ ANED.nt = !ANED.nt; anRender(); } break;
    case "anst": if(ANED){ ANED.st = !ANED.st; anRender(); } break;
    case "anfwok": if(ANED){ ANED.fw = !ANED.fw; anRender(); } break;
    case "anfw": anFwOpen(v); break;
    case "anfwpick": anFwPick(v); break;
    case "anfwgo": anFwGo(); break;
    case "anrepost": anRepost(v); break;
    case "antipf": if(ANT){ ANT.f = v; anRender(); } break;
    case "ansave": anSave(); break;
    case "anedit": var x = anGet(v); if(x) anEdit(x.src, x.id); break;
    case "anend": anEnd(v); break;
    case "antips": anTipsOpen(v); break;
    case "anhid": if(ANT){ ANT.hid = !ANT.hid; anRender(); } break;
    case "antipst": anTipSt(v, t.getAttribute("data-st")||""); break;
    case "antipchat": var tp = anGet(t.getAttribute("data-p")); anChat(v, t.getAttribute("data-p"), tp && tp.z, "", ""); break;
    case "anchat": anChatKey(v); break;
    case "anshow": anShow(v); break;
    case "ansend": anSendOpen(v); break;
    case "antab": if(ANS){ ANS.tab = v; anRender(); } break;
    case "anpick": anPick(v); break;
    case "anhit": anHit(+v); break;
    case "anpost": anPost(); break;
  }
}

/* ---------- Chat als Anfrage (Ferdinand 16.12.2026, Regeln 23): Externe (über Weiterleiten/Story) schreiben dem Reisenden zu einer Ankündigung.
   Chat-Dokument mit rq = {by: Absender, p: Ankündigung, z, via}. Beim Empfänger steht der Chat unter „Anfragen“ (Zustand CHARC = "rq" der
   Übersicht, wie das Archiv), bis er annimmt oder antwortet (rq entfernen); Blockieren und Melden direkt im Chat. ---------- */
function anRq(c){ var me = anMe(); return !!(c && c.rq && c.rq.by && me && c.rq.by!==me); }
function chRqList(){ return CH.list.filter(function(c){ return anRq(c) && !chDelHid(c); }); }
(function(){
  var m0 = chMainList, p0 = chPinned, a0 = chArcRowHTML, h0 = chArcHead, b0 = chArcBody, g0 = chMsgsHTML, s0 = chSend;
  chMainList = function(){ return m0.apply(this, arguments).filter(function(c){ return !anRq(c); }); };
  chPinned = function(){ return p0.apply(this, arguments).filter(function(c){ return !anRq(c); }); };
  chArcRowHTML = function(){ var R = chRqList(), un = R.filter(chUnread).length;
    return (R.length ? "<button type=\"button\" class=\"ch-arcrow ch-rqrow\" data-act=\"chrq\"><i>"+ic("mail")+"</i><b>Anfragen</b><small"+(un ? " class=\"un\"" : "")+">"+(un || R.length)+"</small></button>" : "")+a0.apply(this, arguments); };
  chArcHead = function(){ return CHARC==="rq" ? "<div class=\"ls-head dc-head ch-arch\"><div class=\"chi-top ch-arctop\"><button type=\"button\" class=\"chi-x\" data-act=\"charcx\" aria-label=\"Zurück\">"+ic("back")+"</button><b class=\"chi-tt\">Anfragen</b><span class=\"chi-sp\"></span></div></div>" : h0.apply(this, arguments); };
  chArcBody = function(){ if(CHARC!=="rq") return b0.apply(this, arguments); var R = chRqList();
    return "<p class=\"ch-arcnote\">Nachrichten von Leuten, die deine Reise über Freunde gesehen haben. Sie sehen nicht, ob du sie gelesen hast.</p>"+
      (R.length ? "<div class=\"ls-list ch-list ch-arclist\">"+R.map(function(c, i){ return chListRow(c, i); }).join("")+"</div>" : "<div class=\"ch-none\"><b>Keine Anfragen</b></div>"); };
  chMsgsHTML = function(){ var h = g0.apply(this, arguments), c = chOpen && CH.byId[chOpen]; if(!c || !c.rq || !c.rq.by) return h; return anRqBanner(c)+h; };
  chSend = function(){ var c = chOpen && CH.byId[chOpen], r = s0.apply(this, arguments); if(anRq(c)) anRqAccept(c.id, true); return r; };
})();
function anRqBanner(c){ var u = chOther(c), q = c.rq || {}, nm = atn(chName(u) || "Jemand");
  var what = q.z ? " zu deiner Reise nach "+esc(q.z) : " zu deiner Reise", via = q.via ? " · über "+esc(atn(anName(q.via, q.vian))) : "";
  if(!anRq(c)) return "<div class=\"ch-rqb out\">"+ic("mail", "ii")+"<span>Anfrage gesendet. "+esc(nm)+" sieht deine Nachrichten unter „Anfragen“, bis er oder sie antwortet.</span></div>";
  return "<div class=\"ch-rqb\"><b>"+esc(nm)+" möchte dir schreiben</b><small>Tipps"+what+via+"</small>"+
    "<div class=\"ch-rqa\"><button type=\"button\" class=\"an-pill p\" data-act=\"chrqok\" data-v=\""+esc(c.id)+"\">"+ic("ok")+"<span>Annehmen</span></button>"+
    "<button type=\"button\" class=\"an-pill g\" data-act=\"chrqblk\" data-v=\""+esc(c.id)+"\">"+ic("ban")+"<span>Blockieren</span></button>"+
    "<button type=\"button\" class=\"an-pill g\" data-act=\"chrqrep\" data-v=\""+esc(c.id)+"\">"+ic("flag")+"<span>Melden</span></button></div></div>"; }
function anRqAccept(cid, quiet){ var c = CH.byId[cid]; if(!anRq(c)) return; delete c.rq;
  if(fbDb && acct.user){ var fv = window.firebase && window.firebase.firestore ? window.firebase.firestore.FieldValue.delete() : null; if(fv) fbDb.collection("chats").doc(cid).update({rq:fv}).catch(function(){}); }
  if(!quiet) toast("Angenommen · der Chat steht jetzt in deiner Liste", false); if(typeof renderCh==="function") renderCh(true); }
// Schreiben zu einer Ankündigung: Freunde (oder wer Nachrichten von allen zulässt) normal, sonst als Anfrage. key = Ankündigung im Eingang
// ODER (Reisender → externer Tippgeber) pid + Person.
function anChat(u, pid, z, via, vian){ if(!acct.user || !u) return; if(typeof isBlocked==="function" && isBlocked(u)){ toast("Du hast diese Person blockiert.", false); return; }
  var cid = chWith(u); if(!cid) return; anClose(); closeCatPop();
  if(CH.byId[cid] || isFriendU(u) || !fbDb){ openChPage(cid); return; }
  var me = anMe(), names = {}; names[me] = (PROF && PROF.name) || ""; names[u] = chName(u) || anName(u, "");
  var rq = {by:me, p:pid, z:String(z||"").slice(0, 120)}; if(via){ rq.via = via; rq.vian = String(vian||"").slice(0, 80); }
  fbDb.collection("chats").doc(cid).set({members:[me, u].sort(), names:names, at:Date.now(), rq:rq}).then(function(){ openChPage(cid); },
    function(){ toast("Schreiben geht hier nicht. Schick einen Tipp über die Ankündigung.", false); }); }
function anChatKey(key){ var x = anIn(key); if(x) anChat(x.by, x.pid, x.z, x.via, x.vian); }
