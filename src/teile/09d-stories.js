/* ---------- Stories (Ferdinand 07.12.2026): Kreis-Leiste im Entdecken unter der Kopfzeile, wie Instagram.
   Entscheidungen: Erstellen aus Kamera/Mediathek (Ort optional) ODER aus eigenen Reise-Fotos (Ort kommt mit); Sichtbarkeit wie Highlights
   (normal Freunde, Creator Freunde + Abonnenten), je Story änderbar, auch auf eine Freundesgruppe; Ansehen mit Antwort (→ Chat), Herz, Ort;
   der Besitzer sieht, wer sie gesehen hat; Dauer 24 h oder 48 h (Standard 48 h, Kontoeinstellungen); danach privates Archiv,
   „Zu Highlight hinzufügen“ in der eigenen Story und im Archiv. Nur Fotos (Videos erst mit Foto-Speicher).
   Speicher (Firestore, kostenlos):
   - stories/{uid}/items/{sid} = {by, lv "f"|"a"|"g", to:[uids] (nur bei "g"), at, exp (Zeitstempel), th (kleines Bild), pl {n,c,la,lo}|null, tr, name}
   - stories/{uid}/items/{sid}/img/0 = {d} (großes Bild, erst beim Ansehen geladen)
   - stories/{uid}/items/{sid}/v/{viewer} = {at, name, lk} (Gesehen + Herz; liest nur der Besitzer)
   - stidx/{uid} = {l:[{s, exp, lv}]} Verzeichnis der laufenden Stories (lesen Freunde + Abonnenten); die Stories selbst gibt der Server
     nur bis Ablauf und nur an die gewählte Stufe heraus (Regel), danach nur dem Besitzer (Archiv).
   - users/{uid}/cfg/story = {dur: 24|48} ---------- */
var ST = {own:[], by:{}, at:0, busy:false}, stUnsub = null, STED = null, STV = null, STIMG = {}, STVW = null, STAR = false, STSP = {};   // STSP: Story-Bild liegt in Storage (st = 1, seit 13.12.2026)
var STSEEN = (function(){ try { return JSON.parse(lsGet("rp-stseen")||"{}") || {}; } catch(e){ return {}; } })();
function stCol(u){ return fbDb.collection("stories").doc(u).collection("items"); }
function stDur(){ var v = acct.user ? +lsGet("rp-stdur-"+acct.user.uid) : 0; return v===24 ? 24 : 48; }
function stDurSet(h){ if(!acct.user) return; h = +h===24 ? 24 : 48; lsSet("rp-stdur-"+acct.user.uid, String(h));
  if(fbDb) fbDb.collection("users").doc(acct.user.uid).collection("cfg").doc("story").set({dur:h}, {merge:true}).catch(function(){}); }
function stTs(ms){ var T = window.firebase && window.firebase.firestore && window.firebase.firestore.Timestamp; return T ? T.fromMillis(ms) : new Date(ms); }
function stMs(v){ return v && typeof v.toMillis==="function" ? v.toMillis() : v instanceof Date ? v.getTime() : +v || 0; }
function stRow1(d){ var v = d.data()||{}; if(v.st) STSP[d.id] = 1; return {id:d.id, tx:String(v.tx||"").slice(0, 200), by:v.by, lv:v.lv||"f", cf:!!v.cf, to:Array.isArray(v.to) ? v.to : [], at:+v.at||0, exp:stMs(v.exp), th:v.th||"", pl:v.pl||null, tr:v.tr||"", name:v.name||"", an:v.an && v.an.pid ? v.an : null, tg:Array.isArray(v.tg) ? v.tg.slice(0, 20) : [], fw:v.fw!==false, rp:v.rp && v.rp.o ? v.rp : null}; }
function stLive(x){ return x.exp > Date.now(); }
function stOwnLive(){ return ST.own.filter(stLive).sort(function(a, b){ return a.at - b.at; }); }
function stOwnGet(id){ return ST.own.filter(function(x){ return x.id===id; })[0]; }
function stWatch(){
  if(stUnsub || !fbDb || !acct.user) return; var me = acct.user.uid;
  fbDb.collection("users").doc(me).collection("cfg").doc("story").get().then(function(d){ var v = d.exists && (d.data()||{}).dur; if(v===24 || v===48) lsSet("rp-stdur-"+me, String(v)); }, function(){});
  stUnsub = stCol(me).orderBy("at", "desc").limit(120).onSnapshot(function(qs){
    ST.own = qs.docs.map(stRow1); ST.own.forEach(function(x){ if(x.th) CVTH[x.id] = x.th; }); stRowRender(); if(STAR) stArRender(); stLkWatch(); }, function(){});
}
/* Herz an eigener Story → Mitteilung „… gefällt deine Story“ (Ferdinand 16.12.2026). Je laufende eigene Story ein Beobachter auf
   v (Regeln: Besitzer liest v), nur Herzen seit dem ersten Start (rp-stlk-{uid}), beim Ablauf der Story wieder ab. */
var STLKW = {};
function stLkWatch(){ if(!fbDb || !acct.user) return; var me = acct.user.uid, SK = "rp-stlk-"+me, since = +(lsGet(SK)||0), want = {};
  if(!since){ since = Date.now(); lsSet(SK, String(since)); }
  ST.own.filter(stLive).forEach(function(x){ want[x.id] = 1; });
  Object.keys(STLKW).forEach(function(id){ if(!want[id]){ try { STLKW[id](); } catch(e){} delete STLKW[id]; } });
  Object.keys(want).forEach(function(id){ if(STLKW[id]) return;
    STLKW[id] = stCol(me).doc(id).collection("v").where("lk", "==", true).onSnapshot(function(qs){
      qs.docChanges().forEach(function(ch){ if(ch.type==="removed") return; var v = ch.doc.data()||{}, u = ch.doc.id; if(!v.lk || u===me || +v.at <= since) return;
        if(typeof isBlocked==="function" && isBlocked(u)) return;
        ntName(u, "", function(nm){ ntAdd({id:"stlk:"+id+":"+u, type:"like", st:id, at:+v.at || Date.now(), text:(nm || v.name || "Jemand")+" gefällt deine Story", sub:""}); }); }); }, function(){}); }); }
function stLkStop(){ Object.keys(STLKW).forEach(function(id){ try { STLKW[id](); } catch(e){} }); STLKW = {}; }
function stStop(){ if(stUnsub) stUnsub(); stUnsub = null; stUnwatch(); stLkStop(); STLK = {}; ST = {own:[], by:{}, at:0, busy:false}; STED = null; STIMG = {}; stClose(true); }
// Personen der Leiste: abonnierte Freunde + abonnierte Creator (Ferdinand: „abonniert oder befreundet“; still entabonnierte Freunde nicht)
function stPeople(){ var o = {}, L = []; aboFriends().forEach(function(f){ if(f.uid && !o[f.uid]){ o[f.uid] = 1; L.push(f.uid); } }); aboCreators().forEach(function(u){ if(u && !o[u]){ o[u] = 1; L.push(u); } }); return L; }
/* Stories der anderen live (Ferdinand 07.12.2026: neue Story ohne Neuladen): je Person ein Zuhörer auf stidx/{uid} (kleines Verzeichnis).
   Kosten: 1 Lesevorgang je Person beim Start, danach nur bei neuer/gelöschter Story; neue Einträge werden einzeln nachgeladen. */
var STW = {};
function stLoad(){ ST.live = true; stSync(); }
function stSync(){
  if(!ST.live || !fbDb || !acct.user) return; var P = stPeople(), o = {}, ch = false;
  P.forEach(function(u){ o[u] = 1; if(!STW[u]) stW1(u); });
  Object.keys(STW).forEach(function(u){ if(o[u]) return; var w = STW[u]; delete STW[u]; if(w.un) try { w.un(); } catch(x){} if(ST.by[u]){ delete ST.by[u]; ch = true; } });
  if(ch) stRowRender();
}
function stW1(u){
  var w = STW[u] = {un:null, sig:null};
  try { w.un = fbDb.collection("stidx").doc(u).onSnapshot(function(d){ if(STW[u]!==w) return;
    var now = Date.now(), l = (d.exists && Array.isArray((d.data()||{}).l)) ? d.data().l : [];
    l = l.filter(function(e){ return e && e.s && stMs(e.exp) > now; });
    var sg = l.map(function(e){ return e.s+":"+stMs(e.exp)+":"+(e.lv||""); }).join(","); if(sg===w.sig) return; w.sig = sg;
    var have = {}; (ST.by[u]||[]).forEach(function(x){ have[x.id] = x; });
    Promise.all(l.map(function(e){ return have[e.s] && have[e.s].exp===stMs(e.exp) ? have[e.s] : stCol(u).doc(e.s).get().then(function(x){ return x.exists ? stRow1(x) : null; }, function(){ return null; }); }))
      .then(function(L){ if(STW[u]!==w || w.sig!==sg) return; ST.by[u] = L.filter(function(x){ return x && stLive(x); }).sort(function(a, b){ return a.at - b.at; }); ST.at = Date.now(); stRowRender(); });
  }, function(){ if(STW[u]!==w) return; w.sig = ""; if(ST.by[u]){ delete ST.by[u]; stRowRender(); } }); } catch(x){ w.un = null; }
}
function stUnwatch(){ Object.keys(STW).forEach(function(u){ var w = STW[u]; if(w.un) try { w.un(); } catch(x){} }); STW = {}; }
function stSeenAll(L){ return L.every(function(x){ return STSEEN[x.id]; }); }
function stRowList(){ var P = stPeople().filter(function(u){ return (ST.by[u]||[]).filter(stLive).length; });
  return P.map(function(u){ var L = ST.by[u].filter(stLive); return {u:u, L:L, seen:stSeenAll(L), cf:L.some(function(x){ return x.lv==="g" && !STSEEN[x.id]; }), at:L[L.length-1].at}; })
    .sort(function(a, b){ return (a.seen - b.seen) || (b.at - a.at); }); }
function stRowHTML(){
  if(!acct.user) return ""; var own = stOwnLive(), ownSeen = stSeenAll(own);
  var h = "<div class=\"st-row\" role=\"list\" aria-label=\"Stories\"><div class=\"st-c st-me"+(own.length ? (ownSeen ? " has seen" : " has") : "")+"\" role=\"listitem\"><button type=\"button\" class=\"st-ring\" data-act=\""+(own.length ? "stopen" : "stnew")+"\" data-u=\""+esc(acct.user.uid)+"\" aria-label=\""+(own.length ? "Deine Story ansehen" : "Story erstellen")+"\"><em>"+avHTML("st-av")+"</em></button>"+
    "<button type=\"button\" class=\"st-plus\" data-act=\"stnew\" aria-label=\"Neue Story\">"+ic("plus")+"</button><i>"+(STUP ? "Wird geteilt" : "Deine Story")+"</i></div>";
  stRowList().forEach(function(x){ h += "<div class=\"st-c"+(x.seen ? " seen" : x.cf ? " cf" : "")+"\" role=\"listitem\"><button type=\"button\" class=\"st-ring\" data-act=\"stopen\" data-u=\""+esc(x.u)+"\" aria-label=\"Story von "+esc(chName(x.u))+(x.seen ? "" : ", neu")+"\"><em>"+chAv(x.u, "st-av")+"</em></button><i>"+esc(chName(x.u))+"</i></div>"; });
  return h+"</div>"; }
function stRowRender(){ var el = $("stRowBox"); if(el) el.innerHTML = stRowHTML(); }
function stAgo(at){ var m = Math.max(1, Math.round((Date.now() - at)/60000)); return m < 60 ? "vor "+m+" Min." : "vor "+Math.round(m/60)+" Std."; }
function stLeft(exp){ var m = Math.round((exp - Date.now())/60000); if(m <= 0) return "abgelaufen"; return m < 60 ? "noch "+m+" Min." : "noch "+Math.round(m/60)+" Std."; }
// Markierte geändert: Story-Datei in Storage mit neuen Metadaten (tg) erneut hochladen – die Storage-Regel liest die Sichtbarkeit dort
function stTagSync(x){ var me = acct.user && acct.user.uid; if(!me || !x || x.by!==me || !STSP[x.id] || !stLive(x)) return;
  var p = "stories/"+me+"/"+x.id, md = {by:me, lv:x.lv, exp:String(x.exp)}; if(x.to && x.to.length) md.to = x.to.join(","); if(x.tg && x.tg.length) md.tg = x.tg.join(",");
  spLoad(p).then(function(u){ return fetch(u).then(function(r){ return r.blob(); }); }).then(function(bl){ return spPut(p, bl, {contentType:"image/jpeg", customMetadata:md}); })
    .catch(function(e){ errNote("Story-Markierte in Storage: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); }); }
// Bild: neu Datei stories/{besitzer}/{sid} in Storage (Story st = 1), alt Base64 in img/0; unbekannt (z. B. „Fotos mit mir“): erst img/0, sonst Storage
function stImgSt(owner, sid){ return spLoad("stories/"+owner+"/"+sid).then(function(u){ STIMG[sid] = u; return u; }, function(){ return null; }); }
function stImg(owner, sid){ if(STIMG[sid]) return Promise.resolve(STIMG[sid]); if(STSP[sid]) return stImgSt(owner, sid);
  return stCol(owner).doc(sid).collection("img").doc("0").get().then(function(d){ var v = d.exists && (d.data()||{}).d; if(v){ STIMG[sid] = v; return v; } return stImgSt(owner, sid); }, function(){ return stImgSt(owner, sid); }); }
// Vorschaubild 560 px für veröffentlichte Highlights
function stThumb(sid){ return stImg(acct.user.uid, sid).then(function(d){ if(!d) return null; return new Promise(function(res){ var im = new Image(); im.onload = function(){ var k = Math.min(1, 560/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas");
  c.width = Math.round(im.naturalWidth*k); c.height = Math.round(im.naturalHeight*k); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); res(c.toDataURL("image/jpeg", .72)); }; im.onerror = function(){ res(null); }; im.src = d; }); }); }
/* ---------- Ansehen: Vollbild, 5 s je Foto; Tipp links/rechts, Halten = Pause, nach unten wischen = schließen; danach die nächste Person ---------- */
var STDUR = 5000;
function stOpen(u, only){ // only = eine bestimmte Story (Archiv)
  if(!acct.user) return; var me = acct.user.uid, Q;
  if(only){ var o = stOwnGet(only); if(!o) return; Q = [{u:me, L:[o]}]; }
  else if(u===me){ Q = [{u:me, L:stOwnLive()}]; }
  else { var R = stRowList(), i = R.map(function(x){ return x.u; }).indexOf(u); if(i < 0) return; Q = R.slice(i).filter(function(x, k){ return k===0 || !x.seen; }).map(function(x){ return {u:x.u, L:x.L}; }); }
  if(!Q.length || !Q[0].L.length) return;
  var el = $("stV"); if(!el){ el = document.createElement("div"); el.id = "stV"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.hidden = true; document.body.appendChild(el); stBind(el); noPinch(el); }
  STV = {Q:Q, q:0, i:0, el:0, t0:0, pause:false, raf:0, seq:0, arch:!!only};
  var L0 = Q[0].L, f = 0; if(Q[0].u!==me && !only){ for(var k = 0; k < L0.length; k++){ if(!STSEEN[L0[k].id]){ f = k; break; } } } STV.i = f;
  el.hidden = false; void el.offsetWidth; el.classList.add("on"); document.body.classList.add("st-open"); stShow(); }
function stCur(){ return STV && STV.Q[STV.q] && STV.Q[STV.q].L[STV.i]; }
function stMine(){ return !!(STV && acct.user && STV.Q[STV.q].u===acct.user.uid); }
function stShow(){
  var el = $("stV"), x = stCur(); if(!el || !x) return; var P = STV.Q[STV.q], mine = stMine(), seq = (STV.seq += 1), fr = !mine && isFriendU(P.u), me = acct.user.uid;
  var canRp = fr && stCanRepost(P.u, x);
  STV.el = 0; STV.t0 = performance.now(); STV.pause = false; STVW = null;
  el.setAttribute("aria-label", mine ? "Deine Story" : "Story von "+chName(P.u));
  el.innerHTML = "<div class=\"stv-img\">"+(x.th ? "<img class=\"stv-th\" src=\""+imgQ(x.th)+"\" alt=\"\">" : "")+"</div><div class=\"stv-bars\">"+P.L.map(function(){ return "<i><b></b></i>"; }).join("")+"</div>"+
    "<div class=\"stv-top\"><span class=\"stv-av\">"+(mine ? avHTML("st-av") : chAv(P.u, "st-av"))+"</span><span class=\"stv-n\"><b>"+esc(mine ? "Deine Story" : chName(P.u))+"</b><small>"+esc(mine ? stLeft(x.exp) : stAgo(x.at))+(x.lv==="g" ? (x.cf ? " · Enge Freunde" : " · Gruppe") : "")+(x.rp ? " · geteilt von "+(x.rp.o===me ? "dir" : atn(x.rp.n || chName(x.rp.o))) : "")+"</small></span>"+
    (mine ? "" : "<button type=\"button\" class=\"stv-b stv-rep\" data-sv=\"report\" aria-label=\"Story melden\">"+ic("flag")+"</button>")+
    "<button type=\"button\" class=\"stv-b\" data-sv=\"close\" aria-label=\"Story schließen\">"+ic("close")+"</button></div>"+
    "<div class=\"stv-sh\"></div>"+(x.an && typeof anStoryHTML==="function" ? anStoryHTML(x, P.u, mine) : "")+// Runde 3 (19.12.2026): unten links Ort, darunter die Unterschrift (ohne Kasten)
    "<div class=\"stv-pc\">"+(typeof tgLine==="function" ? tgLine("s", P.u, x.id, "stv-tg") : "")+
    (x.pl && x.pl.n ? "<button type=\"button\" class=\"stv-pl\" data-sv=\"place\">"+ic("pin")+"<span>"+esc(x.pl.n)+(x.tr ? " · "+esc(x.tr) : "")+"</span>"+ic("chev")+"</button>" : "")+
    (x.tx ? "<div class=\"stv-tx\">"+esc(x.tx).replace(/\n/g, "<br>")+"</div>" : "")+"</div>"+
    (mine ? "<div class=\"stv-own\"><button type=\"button\" data-sv=\"views\"><span>"+ic("eye")+"</span>Gesehen</button><button type=\"button\" data-sv=\"hl\"><span>"+ic("plus")+"</span>Zu Highlight</button><button type=\"button\" data-sv=\"del\" class=\"del\"><span>"+ic("del")+"</span>Löschen</button></div>"
      : "<div class=\"stv-rp kbdock\">"+(fr ? "<input id=\"stRe\" type=\"text\" maxlength=\"500\" autocomplete=\"off\" enterkeyhint=\"send\" placeholder=\"Antworten …\" aria-label=\"Auf die Story antworten\">" : "<span class=\"stv-sp\"></span>")+
        "<button type=\"button\" class=\"stv-b stv-lk"+(STV.lk && STV.lk[x.id] ? " on" : "")+"\" data-sv=\"like\" aria-pressed=\""+!!(STV.lk && STV.lk[x.id])+"\" aria-label=\"Gefällt mir\">"+(STV.lk && STV.lk[x.id] ? icf("like") : ic("like"))+"</button>"+(canRp ? "<button type=\"button\" class=\"stv-b\" data-sv=\"repost\" aria-label=\"In meiner Story teilen\">"+ic("again")+"</button>" : "")+(fr ? "<button type=\"button\" class=\"stv-b\" data-sv=\"send\" aria-label=\"Antwort senden\">"+ic("send")+"</button>" : "")+"</div>");
  el.querySelectorAll(".stv-bars b").forEach(function(b, k){ b.style.width = k < STV.i ? "100%" : "0%"; });
  var box = el.querySelector(".stv-img");
  stImg(P.u, x.id).then(function(u){ if(!STV || STV.seq!==seq || !u) return; box.innerHTML = "<img src=\""+imgQ(u)+"\" alt=\""+esc((x.pl && x.pl.n) || "Story")+"\">"; });
  var nx = P.L[STV.i+1]; if(nx) stImg(P.u, nx.id);
  var inp = $("stRe"); if(inp){ inp.addEventListener("focus", function(){ if(STV) STV.pause = true; }); inp.addEventListener("blur", function(){ if(STV && !STVW) STV.pause = false; });
    inp.addEventListener("keydown", function(e){ if(e.key==="Enter"){ e.preventDefault(); stReply(); } }); }
  if(!mine){ stMarkSeen(P.u, x); stLkLoad(P.u, x); }
  cancelAnimationFrame(STV.raf);
  var tick = function(now){ if(!STV || STV.seq!==seq) return; if(!STV.pause) STV.el += now - STV.t0; STV.t0 = now;
    var b = el.querySelectorAll(".stv-bars b")[STV.i]; if(b) b.style.width = Math.min(100, STV.el/STDUR*100)+"%";
    if(STV.el >= STDUR){ stStep(1); return; } STV.raf = requestAnimationFrame(tick); };
  STV.raf = requestAnimationFrame(tick); }
function stStep(d){ if(!STV) return; var P = STV.Q[STV.q], i = STV.i + d;
  if(i < 0){ if(STV.q > 0){ STV.q--; STV.i = STV.Q[STV.q].L.length - 1; } else STV.i = 0; stShow(); return; }
  if(i >= P.L.length){ if(STV.q < STV.Q.length - 1){ STV.q++; STV.i = 0; stShow(); } else stClose(); return; }
  STV.i = i; stShow(); }
function stClose(now){ var el = $("stV"); if(STV) cancelAnimationFrame(STV.raf); STV = null; STVW = null; document.body.classList.remove("st-open"); stRowRender();
  if(!el || el.hidden) return; el.classList.remove("on"); el.style.transform = "";
  if(now || reduceMotion){ el.hidden = true; el.innerHTML = ""; return; } setTimeout(function(){ if(!STV){ el.hidden = true; el.innerHTML = ""; } }, 280); }
function stBind(el){
  var y0 = null, x0 = 0, dy = 0;
  // Wischen nach unten schließt (gemeinsame Funktion pullDown: Bild folgt dem Finger, wird kleiner, Hintergrund blendet aus)
  pullDown(el, {mover:function(){ return el.querySelector(".stv-img"); }, fade:function(){ return [].slice.call(el.querySelectorAll(".stv-bars,.stv-top,.stv-sh,.stv-own,.stv-rp,.stv-tx,.stv-pl,.stv-an,.stv-tg")); },
    skip:function(e){ return !!STVW || !!(e.target.closest && e.target.closest("input,textarea,.stv-vw")); }, begin:function(){ if(STV) STV.pause = true; }, cancel:function(){ if(STV && !STVW) STV.pause = false; },
    done:function(){ stClose(true); }});
  el.addEventListener("pointerdown", function(e){ if(e.target.closest("input,button,.stv-vw")) return; y0 = e.clientY; x0 = e.clientX; dy = 0; if(STV) STV.pause = true; });
  // kein „Foto sichern/teilen“ beim langen Drücken (iOS-Menü), kein Rechtsklick-Speichern
  el.addEventListener("contextmenu", function(e){ e.preventDefault(); });
  el.addEventListener("dragstart", function(e){ e.preventDefault(); });
  el.addEventListener("pointermove", function(e){ if(y0==null) return; dy = Math.max(dy, Math.hypot(e.clientX - x0, e.clientY - y0)); });
  var up = function(e){ if(y0==null) return; var moved = dy; y0 = null; if(STV && !STVW) STV.pause = false; if(pulledRecently(el)) return;
    if(STVW){ if(moved > 8 || e.type==="pointercancel") return; stViewsClose(); return; } // offener Bereich: Tipp aufs Bild schließt nur ihn
    if(moved > 8 || !STV || e.type==="pointercancel") return;
    var a = document.activeElement; if(a && a.id==="stRe"){ a.blur(); return; }
    var r = el.getBoundingClientRect(); stStep(e.clientX - r.left < r.width/3 ? -1 : 1); };
  el.addEventListener("pointerup", up); el.addEventListener("pointercancel", up);
  el.addEventListener("click", function(e){ var b = e.target.closest("[data-sv]"); if(!b) return; e.stopPropagation(); var a = b.getAttribute("data-sv"), x = stCur();
    if(a==="close") stClose(); else if(a==="report"){ var ow = STV && STV.Q[STV.q].u; stClose(true); repStory(ow, x); } else if(a==="like") stLike(); else if(a==="send") stReply(); else if(a==="place") stPlace(x);
    else if(a==="views") stViews(); else if(a==="vwclose") stViewsClose(); else if(a==="hl") stHlPanel(); else if(a==="hladd") stHlAdd(x && x.id, b.getAttribute("data-v")); else if(a==="hlnew") stHlNew(x && x.id);
    else if(a==="del") stDel(x && x.id);
    else if(a==="repost"){ var ow2 = STV && STV.Q[STV.q].u; stRepost(ow2, x); }
    else if(a==="ansend"){ var k = b.getAttribute("data-v"); stClose(true); if(typeof closeDcPage==="function") closeDcPage(); anSendOpen(k); }
    else if(a==="antips"){ var pid = b.getAttribute("data-v"); stClose(true); anTipsOpen(pid); } });
}
/* Story teilen (Repost, Ferdinand 16.12.2026, Regeln 23): fremde Story eines Freundes in der eigenen Story zeigen, wenn der Besitzer Teilen
   erlaubt (fw nicht false). Nur eine Stufe (der Repost selbst hat fw:false). Ankündigungs-Story → anRepost (Weiterleiten an alle Freunde + Story). */
function stCanRepost(owner, x){ if(!x || x.fw===false || x.rp) return false;
  if(x.an){ var k = (x.an.by || owner)+"_"+x.an.pid, v = typeof anIn==="function" && anIn(k); return !!(v && typeof anCanFw==="function" && anCanFw(v) && (x.an.by || owner)!==acct.user.uid); }
  return true; }
function stRepost(owner, x){ if(!x || !acct.user || !stCanRepost(owner, x)) return;
  if(x.an){ stClose(true); anRepost((x.an.by || owner)+"_"+x.an.pid); return; }
  { var me = acct.user.uid, now = Date.now(), exp = now + stDur()*3600000;
    if(!fbDb){ ST.own.unshift({id:"rp"+now, tx:x.tx||"", by:me, lv:"f", to:[], at:now, exp:exp, th:x.th||"", pl:x.pl||null, tr:x.tr||"", name:(PROF && PROF.name)||"", rp:{o:owner, s:x.id, n:x.name||""}, fw:false}); stRowRender(); toast("In deiner Story geteilt", false); return; }
    var ref = stCol(me).doc(), rp = {o:owner, s:x.id, n:String(x.name || chName(owner) || "").slice(0, 60)};
    var d = {by:me, lv:"f", at:now, tx:String(x.tx||"").slice(0, 200), exp:stTs(exp), th:x.th||"", pl:x.pl||null, tr:x.tr||"", name:(PROF && PROF.name)||"", rp:rp, fw:false};
    var y = {id:ref.id, tx:d.tx, by:me, lv:"f", to:[], at:now, exp:exp, th:d.th, pl:d.pl, tr:d.tr, name:d.name, rp:rp, fw:false};
    stImg(owner, x.id).then(function(u){ if(!u) throw 0; return fetch(u).then(function(r){ return r.blob(); }); }).then(function(bl){
      var md = {by:me, lv:"f", exp:String(exp)};
      return (spOn() ? spPut("stories/"+me+"/"+ref.id, bl, {contentType:"image/jpeg", customMetadata:md}).then(function(){ return true; }, function(){ return false; }) : Promise.resolve(false)).then(function(viaSt){
        var b = fbDb.batch(); if(viaSt){ d.st = 1; STSP[ref.id] = 1; b.set(ref, d); return b.commit(); }
        return chImgData(bl, 1440, 0.82, 650000).then(function(r){ b.set(ref, d); b.set(ref.collection("img").doc("0"), {d:r.d}); return b.commit(); }); }); })
      .then(function(){ if(!stOwnGet(y.id)) ST.own.unshift(y); if(y.th) CVTH[y.id] = y.th; stIdxWrite(); stRowRender(); toast("In deiner Story geteilt", false); },
        function(e){ toast("Story konnte nicht geteilt werden"+((e && e.code)==="permission-denied" ? " (Teilen nicht erlaubt)" : ""), false); })
; } }
function stMarkSeen(u, x){ if(STSEEN[x.id]) return; STSEEN[x.id] = Date.now();
  var now = Date.now(); Object.keys(STSEEN).forEach(function(k){ if(now - STSEEN[k] > 3*86400000) delete STSEEN[k]; }); lsSet("rp-stseen", JSON.stringify(STSEEN));
  if(fbDb && acct.user) stCol(u).doc(x.id).collection("v").doc(acct.user.uid).set({at:now, name:(PROF && PROF.name)||""}, {merge:true}).catch(function(){}); }
// Eigenes Herz an fremder Story vom Server holen (v/{ich}.lk), damit es nach Schließen/Öffnen bleibt (Ferdinand 16.12.2026)
var STLK = {};
function stLkSet(id, on){ STLK[id] = on; if(STV){ STV.lk = STV.lk || {}; STV.lk[id] = on; } var x = stCur(), b = document.querySelector("#stV .stv-lk");
  if(b && x && x.id===id){ b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); b.innerHTML = on ? icf("like") : ic("like"); } }
function stLkLoad(u, x){ if(!fbDb || !acct.user || !x) return; if(STLK[x.id]!==undefined){ stLkSet(x.id, STLK[x.id]); return; }
  stCol(u).doc(x.id).collection("v").doc(acct.user.uid).get().then(function(d){ var on = !!(d.exists && (d.data()||{}).lk); if(STLK[x.id]===undefined || on) stLkSet(x.id, on); }, function(){}); }
function stLike(){ var x = stCur(); if(!x || stMine() || !acct.user) return; STV.lk = STV.lk || {}; var on = !STV.lk[x.id]; STV.lk[x.id] = on;
  var b = document.querySelector("#stV .stv-lk"); if(b){ b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); b.innerHTML = on ? icf("like") : ic("like"); }
  STLK[x.id] = on;
  stCol(STV.Q[STV.q].u).doc(x.id).collection("v").doc(acct.user.uid).set({at:Date.now(), name:(PROF && PROF.name)||"", lk:on}, {merge:true}).catch(function(){}); }
// Antwort landet im Chat mit Vorschaubild der Story (nur Freunde – Chats gibt es nur unter Freunden)
function stReply(){ var inp = $("stRe"), x = stCur(); if(!inp || !x || !acct.user || !fbDb) return; var t = inp.value.trim().slice(0, 500); if(!t) return;
  var me = acct.user.uid, u = STV.Q[STV.q].u, cid = chId(me, u), now = Date.now(), msg = {from:me, t:t, at:now, sr:{o:u, s:x.id, th:x.th||"", n:(x.pl && x.pl.n)||""}};
  var read = {}; read[me] = now; var cref = fbDb.collection("chats").doc(cid), b = fbDb.batch();
  b.set(cref, chDocSet(cid, {at:now, last:{t:t.slice(0, 140), from:me, at:now, place:"", ph:false}}), {merge:true});
  b.set(cref.collection("msgs").doc(), msg);
  inp.value = ""; inp.blur(); if(STV) STV.pause = false;
  b.commit().then(function(){ toast("Antwort gesendet", false); }, function(e){ toast("Senden fehlgeschlagen: "+((e && e.code)==="permission-denied" ? "keine Berechtigung" : (e && e.message) || "Fehler"), false); }); }
function stPlace(x){ var p = x && x.pl; if(!p || !isFinite(p.la) || !isFinite(p.lo)) return; stClose(true); if(typeof closeDcPage==="function") closeDcPage();
  poiSel = {n:p.n, cls:"", sub:x.tr || "", c:p.c || "sight", la:p.la, lo:p.lo, addr:p.addr || ""}; sel = null; select("poi"); renderCard(); revealPoint({la:p.la, lo:p.lo}, 16, true); }
// Wer hat gesehen (nur Besitzer): Bereich von unten in der Story
function stPanelBox(){ var el = $("stV"), box = el && el.querySelector(".stv-vw"); if(el && !box){ box = document.createElement("div"); box.className = "stv-vw"; el.appendChild(box); } return box; }
function stViews(){ var x = stCur(), el = $("stV"); if(!x || !el || !stMine()) return; STV.pause = true; STVW = {id:x.id, L:null, k:"views"};
  var bx = stPanelBox(); stViewsRender(); upPre(bx);
  stCol(acct.user.uid).doc(x.id).collection("v").get().then(function(qs){ if(!STVW || STVW.id!==x.id) return;
    STVW.L = qs.docs.map(function(d){ var v = d.data()||{}; return {u:d.id, at:+v.at||0, n:v.name||"", lk:!!v.lk}; }).sort(function(a, b){ return b.at - a.at; }); stViewsRender(); }, function(){ if(STVW){ STVW.L = []; stViewsRender(); } }); }
function stViewsRender(){ var box = document.querySelector("#stV .stv-vw"); if(!box || !STVW) return; if(STVW.k==="hl"){ stHlRender(); return; } var L = STVW.L;
  box.innerHTML = "<div class=\"stv-gr\"></div><div class=\"stv-vh\"><button type=\"button\" class=\"stv-x\" data-sv=\"vwclose\" aria-label=\"Schließen\">"+ic("close")+"</button><b>"+ic("eye")+(L ? L.length+" gesehen" : "Gesehen")+"</b><button type=\"button\" class=\"stv-x ac\" data-sv=\"hl\" aria-label=\"Zu Highlight hinzufügen\">"+ic("plus")+"</button></div>"+
    (!L ? skel(3) : !L.length ? "<p class=\"note\">Noch hat niemand deine Story gesehen.</p>" :
      "<div class=\"ag-grp hl-isl st-vl\">"+L.map(function(v){ return "<div class=\"hl-row1\"><span class=\"hl-ri\">"+chAv(v.u, "st-av")+"</span><span class=\"hl-rt\">"+esc(v.n || chName(v.u))+"<small>"+esc(stAgo(v.at))+"</small></span>"+(v.lk ? "<em class=\"st-lk\">"+icf("like")+"</em>" : "")+"</div>"; }).join("")+"</div>"); }
function stViewsClose(){ var b = document.querySelector("#stV .stv-vw"); if(b) b.remove(); STVW = null; if(STV) STV.pause = false; }
// Zu Highlight hinzufügen: vorhandenes Highlight wählen oder neues anlegen (Story-Einträge im Highlight: {t:"st", p:sid, ph:sid})
function stHlPanel(){ var x = stCur(); if(!x || !stMine()) return; STV.pause = true; STVW = Object.assign(STVW || {id:x.id, L:null}, {k:"hl"}); var bx = stPanelBox(); stHlRender(); upPre(bx); }
function stHlRender(){ var box = document.querySelector("#stV .stv-vw"), x = stCur(); if(!box || !x) return;
  box.innerHTML = "<div class=\"stv-gr\"></div><div class=\"stv-vh\"><button type=\"button\" class=\"stv-x\" data-sv=\"vwclose\" aria-label=\"Schließen\">"+ic("close")+"</button><b>Zu Highlight hinzufügen</b><span class=\"stv-x0\"></span></div>"+
    "<div class=\"ag-grp hl-isl st-vl\"><button type=\"button\" class=\"hl-row1\" data-sv=\"hlnew\"><span class=\"hl-ri\">"+ic("plus")+"</span><span class=\"hl-rt\">Neues Highlight</span></button>"+
    HL.map(function(h){ var has = h.it.some(function(y){ return y.t==="st" && y.p===x.id; }), c = h.it.filter(hlOk), cv = c.filter(function(y){ return y.ph===h.cov; })[0] || c[0], u = cv && CVTH[cv.ph];
      return "<button type=\"button\" class=\"hl-row1\" data-sv=\"hladd\" data-v=\""+esc(h.id)+"\" aria-pressed=\""+has+"\"><span class=\"hl-ri\">"+(u ? "<img src=\""+imgQ(u)+"\" alt=\"\">" : ic("star"))+"</span><span class=\"hl-rt\">"+esc(h.n)+"<small>"+c.length+(c.length===1 ? " Foto" : " Fotos")+"</small></span>"+(has ? "<em class=\"st-ck\">"+ic("ok")+"</em>" : "")+"</button>"; }).join("")+"</div>"; }
function stHlAdd(sid, hid){ var h = hlGet(hid), x = stOwnGet(sid); if(!h || !x) return;
  if(!h.it.some(function(y){ return y.t==="st" && y.p===sid; })){ h.it.push({t:"st", p:sid, ph:sid}); h.upd = Date.now();
    lsSet("rp-hl-"+acct.user.uid, JSON.stringify(HL)); hlCol().doc(h.id).set({n:h.n, it:h.it, cov:h.cov, vis:h.vis, at:h.at, upd:h.upd}).catch(function(){}); hlPub(h); }
  toast("Zu „"+h.n+"“ hinzugefügt", false); if(STVW && STVW.k==="hl") stHlRender(); hlRefresh(); }
// Neues Highlight aus der Story/dem Archiv: Fertig/× führt dorthin zurück (Story an derselben Stelle bzw. Archiv) – Regel „zurück, wo man herkam“
function stHlNew(sid){ if(!stOwnGet(sid)) return; var fr = {sv:STV ? sid : "", one:!!(STV && STV.arch), ar:!!STAR}; stClose(true); stArClose(); hlNew(); if(HLED){ HLED.from = fr; HLED.sel = ["st|"+sid+"|"+sid]; HLED.step = 2; HLED.cov = sid; hlRender(); } }
function stBackTo(fr){ if(!fr || !acct.user) return; var me = acct.user.uid; if(fr.ar) stArOpen();
  if(fr.sv && stOwnGet(fr.sv)){ if(fr.one) stOpen(me, fr.sv); else { stOpen(me); if(STV){ var k = STV.Q[0].L.map(function(x){ return x.id; }).indexOf(fr.sv); if(k > 0){ STV.i = k; stShow(); } } } } }
function stDel(sid){ var x = stOwnGet(sid); if(!x) return; if(STV) STV.pause = true;
  askConfirm("Story löschen?", "Sie verschwindet sofort für alle und aus deinem Archiv.", "Löschen", function(){
    var me = acct.user.uid, c = stCol(me).doc(sid);
    c.collection("img").doc("0").delete().catch(function(){}); c.delete().catch(function(){}); spDel("stories/"+me+"/"+sid).catch(function(){});
    ST.own = ST.own.filter(function(y){ return y.id!==sid; }); stIdxWrite(); HL.forEach(function(h){ var n = h.it.length; h.it = h.it.filter(function(y){ return !(y.t==="st" && y.p===sid); });
      if(h.it.length!==n){ hlCol().doc(h.id).set({n:h.n, it:h.it, cov:h.cov, vis:h.vis, at:h.at, upd:Date.now()}).catch(function(){}); hlPub(h); } });
    stClose(); stRowRender(); if(STAR) stArRender(); toast("Story gelöscht", false); }, null); }
// Verzeichnis der laufenden eigenen Stories neu schreiben (abgelaufene fallen heraus)
function stIdxWrite(extra){ if(!fbDb || !acct.user) return Promise.resolve(); var L = stOwnLive().concat(extra || []).map(function(x){ return {s:x.id, exp:stTs(x.exp), lv:x.lv}; });
  return fbDb.collection("stidx").doc(acct.user.uid).set({l:L}).catch(function(){}); }
/* ---------- Erstellen: Bereich von unten, Reiter Kamera/Mediathek · Aus meinen Reisen ---------- */
function stEl(){ var el = $("stPop"); if(!el){ el = document.createElement("div"); el.id = "stPop"; el.className = "stpg"; el.setAttribute("role", "dialog"); el.setAttribute("aria-modal", "true"); el.setAttribute("aria-label", "Neue Story"); el.hidden = true; document.body.appendChild(el); } return el; }
function stCreator(){ return !!(PROF && PROF.creator===true); }
function stNew(){ if(!acct.user){ toast("Bitte anmelden", false); return; } if(STED && STED.busy && STED.sid){ toast("Deine Story wird noch geteilt", false); return; } closeMenus(); closeJpMore();
  STED = {tab:"cam", so:lsGet("rp-stso") || "z", trip:"", day:"", tx:"", img:"", file:null, ph:null, src:null, pl:null, tr:"", lv:stCreator() ? "a" : "f", g:"", plq:"", plOpen:false, txOpen:false, visOpen:false, busy:false, ed:null, out:"", oth:""}; stRender(); }
function stEdClose(now){ var el = $("stPop"); if(STED && STED.fs) sfClose(true); STED = null; if(!el || el.hidden) return; el.classList.remove("on");
  if(now || reduceMotion){ el.hidden = true; el.innerHTML = ""; return; } clearTimeout(el.__t); el.__t = setTimeout(function(){ if(!STED){ el.hidden = true; el.innerHTML = ""; } }, 520); }
function stPlaces(q){ var out = [], seen = {}; q = norm(q||"");
  hlMine().forEach(function(tid){ var t = S.trips[tid]; Object.keys(t.places||{}).forEach(function(pid){ var p = t.places[pid]; if(!p || p.of || !p.n || !isFinite(p.la) || p.k==="hotel") return;
    var k = p.n+"|"+Math.round(p.la*1e3); if(seen[k] || (q && norm(p.n).indexOf(q) < 0)) return; seen[k] = 1; out.push({n:p.n, c:p.c||"sight", la:p.la, lo:p.lo, addr:p.addr||"", tr:t.name||""}); }); });
  return out.slice(0, 40); }
function stRender(){
  var U = STED, el = stEl(); if(!U){ stEdClose(); return; }
  var card = el.querySelector(".stpg-body"), st0 = card ? card.scrollTop : 0, h = "", has = !!U.img;
  if(U.pick !== has){ st0 = has ? 0 : (U.gridTop || 0); U.pick = has; }
  // Runde 3 (19.12.2026): ohne Foto Raster mit Reitern, mit Foto Vorschau + Einstellungen, „Teilen“ unten über die volle Breite
  var top = "<div class=\"stpg-top\"><button type=\"button\" class=\"stpg-x\" data-act=\""+(has ? "stunpick" : "stclose")+"\" aria-label=\"Zurück\">"+SHBACK+"</button><b>Neue Story</b><span class=\"stpg-sp\"></span></div>";
  if(!has){
    h += "<div class=\"hl-seg st-tabs\" role=\"tablist\" aria-label=\"Quelle\">"+[["cam", "lib", "Kamera · Mediathek"], ["trip", "trip", "Aus meinen Reisen"]].map(function(v){ var on = U.tab===v[0];
      return "<button type=\"button\" role=\"tab\" aria-selected=\""+on+"\" class=\""+(on ? "on" : "")+"\" data-act=\"sttab\" data-v=\""+v[0]+"\">"+ic(v[1])+"<span>"+v[2]+"</span></button>"; }).join("")+"</div>";
    h += U.busy ? "<p class=\"note sn-hint\">Foto wird geladen …</p>" : U.tab==="trip" ? snTripHTML(U) : snCamHTML(U);
  } else h += snPrevHTML(U)+snSetHTML(U);
  var foot = has ? "<div class=\"sn-foot\">"+(U.err ? "<p class=\"sn-err\" role=\"alert\">"+esc(U.err)+"</p>" : "")+"<button type=\"button\" class=\"sn-go\" data-act=\"stpost\""+(U.busy ? " disabled" : "")+">"+(U.busy ? "Teilt …" : U.err ? "Erneut versuchen" : "Teilen")+"</button></div>" : "";
  var first = el.hidden; el.innerHTML = top+"<div class=\"stpg-body st-card"+(has ? " sn-step2" : " sn-step1")+"\">"+h+"</div>"+foot+"<input id=\"stFile\" type=\"file\" accept=\"image/*\" hidden><input id=\"stCam\" type=\"file\" accept=\"image/*\" capture=\"environment\" hidden>";
  if(first){ clearTimeout(el.__t); el.hidden = false; if(reduceMotion) el.classList.add("on"); else { void el.offsetWidth; requestAnimationFrame(function(){ el.classList.add("on"); }); } }
  card = el.querySelector(".stpg-body"); if(card){ card.scrollTop = st0; if(!has) card.addEventListener("scroll", function(){ if(STED && !STED.img) STED.gridTop = card.scrollTop; }, {passive:true}); }
  var tx = $("stTx"); if(tx){ var grow = function(){ tx.style.height = "auto"; tx.style.height = Math.min(120, tx.scrollHeight)+"px"; }; grow(); tx.addEventListener("input", function(){ if(!STED) return; STED.tx = tx.value; grow();
    var pc = el.querySelector(".sn-pc"), pt = el.querySelector(".st-ptx"), v = $("stTxV"); if(v) v.textContent = STED.tx || "Optional";
    if(STED.tx && !pt && pc){ pt = document.createElement("span"); pt.className = "st-ptx"; pc.appendChild(pt); } if(pt){ if(STED.tx) pt.textContent = STED.tx; else pt.remove(); } }); }
  ["stFile", "stCam"].forEach(function(id){ var fi = $(id); fi.addEventListener("change", function(){ var f = fi.files && fi.files[0]; if(f) stFile(f); }); });
  var q = $("stPlQ"); if(q) q.addEventListener("input", function(){ if(!STED) return; STED.plq = q.value; var r = $("stPlRes"); if(r) r.innerHTML = stPlResHTML(); });
  // Vorschaubilder erst nach dem Hereinfahren laden (Dekodieren hielt die Seite sonst am Rand fest, Block 2 Nr. 10 „Fotos laden erst nach dem Hochfahren“)
  if(first && !reduceMotion){ clearTimeout(el.__th); el.__th = setTimeout(function(){ if(STED && !el.hidden) hlThumbs(el); }, 540); } else hlThumbs(el); }
function stPlResHTML(){ var U = STED; if(!U) return ""; var L = stPlaces(U.plq);
  return (U.pl ? "<button type=\"button\" class=\"st-plr\" data-act=\"stplset\" data-v=\"\">"+ic("close")+"<span>Keinen Ort anheften</span></button>" : "")+
    (L.length ? L.map(function(p, i){ return "<button type=\"button\" class=\"st-plr\" data-act=\"stplset\" data-v=\""+i+"\"><span class=\"cic\">"+icon(p.c)+"</span><span><b>"+esc(p.n)+"</b><small>"+esc(p.tr)+"</small></span></button>"; }).join("") : "<p class=\"note\">Kein Ort gefunden.</p>"); }
function stFile(f){ if(!STED) return; STED.busy = true; STED.src = null; STED.ed = null; STED.out = ""; STED.oth = ""; stRender();
  Promise.all([chImgData(f, 1440, 0.82, 650000), chImgData(f, 220, 0.62)]).then(function(r){ if(!STED) return; STED.img = r[0].d; STED.th = r[1].d; STED.busy = false; stRender(); snMetaPlace(f); sfAuto(); },
    function(){ if(STED){ STED.busy = false; stRender(); } toast("Foto konnte nicht gelesen werden", false); }); }
function stTripPick(k){ var x = hlUnkey(k); if(!STED || !hlOk(x)) return; STED.busy = true; STED.src = x; STED.ed = null; STED.out = ""; STED.oth = ""; stRender();
  phGet(x.ph).then(function(d){ if(!d) throw 0; return fetch(d).then(function(r){ return r.blob(); }); }).then(function(b){
    return Promise.all([chImgData(b, 1440, 0.82, 650000), chImgData(b, 220, 0.62)]); }).then(function(r){ if(!STED) return;
    var p = hlPlace(x), t = S.trips[x.t] || {}; STED.img = r[0].d; STED.th = r[1].d; STED.busy = false;
    STED.pl = isFinite(p.la) ? {n:p.n||"Ort", c:p.c||"sight", la:p.la, lo:p.lo, addr:p.addr||"", tr:t.name||""} : null; STED.tr = t.name || ""; stRender(); sfAuto(); },
    function(){ if(STED){ STED.busy = false; stRender(); } toast("Foto konnte nicht geladen werden", false); }); }
// Kennung wie Firestore (20 Zeichen). Sie steht je Entwurf fest: ein erneuter Versuch trifft dieselbe Story, nie eine zweite (Ferdinand 25.12.2026)
function stSid(){ var A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789", r = crypto.getRandomValues(new Uint8Array(20)), s = ""; r.forEach(function(n){ s += A[n % 62]; }); return s; }
var ST_MAXMS = 60000;   // ohne Antwort so lange, dann „nicht geteilt“ (Storage versucht es sonst 10 Minuten still weiter)
function stFail(U, msg){ if(STED!==U){ toast("Story nicht geteilt: "+msg, false); return; } U.busy = false; U.err = "Nicht geteilt: "+msg; stRender(); }
function stPost(){ var U = STED; if(!U || !U.img || U.busy || !fbDb || !acct.user) return;
  // Bearbeitet (oder Querformat mit Farbverlauf-Rand), aber noch nicht zusammengerechnet: erst rechnen, dann teilen
  if(!U.out && U.ed && sfEdited(U.ed, SFSRC && SFSRC.src===U.img ? SFSRC.base : null)){ U.busy = true; stRender(); sfCompose().then(function(r){ if(STED!==U) return; U.busy = false; if(r){ U.out = r.d; U.oth = r.th; } stPost(); }); return; }
  var IMG = U.out || U.img, TH = U.out ? (U.oth || U.th) : U.th;
  var me = acct.user.uid, now = Date.now(), exp = now + stDur()*3600000, g = U.lv==="g" ? ((Array.isArray(FG) ? FG : []).filter(function(x){ return x.id===U.g; })[0]) : null;
  if(U.lv==="g" && !g){ toast("Wähle eine Gruppe", false); return; }
  var pl = U.pl ? {n:U.pl.n, c:U.pl.c, la:U.pl.la, lo:U.pl.lo, addr:U.pl.addr||""} : null;
  var tx = String(U.tx||"").trim().slice(0, 200); if(ugcStop(tx)) return;
  if(!navigator.onLine){ stFail(U, "kein Internet. Dein Entwurf bleibt hier."); return; }
  if(!U.sid) U.sid = stSid();
  var ref = stCol(me).doc(U.sid), sid = U.sid, d = {by:me, lv:U.lv, at:now, tx:tx, exp:stTs(exp), th:TH||"", pl:pl, tr:(U.pl && U.pl.tr) || U.tr || "", name:(PROF && PROF.name)||""};
  if(U.fw===false) d.fw = false;
  if(g) d.to = g.m.slice(0, 200);
  if(g && g.id==="enge") d.cf = true;   // Enge Freunde (19.12.2026): Merkmal für die Anzeige „Enge Freunde“, gelesen wird weiter über lv "g" + to
  var tgs = (U.tg || []).slice(0, 20); if(tgs.length) d.tg = tgs;
  var x = {id:sid, tx:tx, by:me, lv:U.lv, cf:!!d.cf, to:d.to||[], at:now, exp:exp, th:d.th, pl:pl, tr:d.tr, name:d.name, tg:tgs};
  U.busy = true; U.err = ""; stRender();
  // seit 13.12.2026: Bild als Datei stories/{ich}/{sid} in Storage; Sichtbarkeit zusätzlich in den Metadaten (Storage-Regeln (4) lesen höchstens 2 Dokumente)
  var md = {by:me, lv:U.lv, exp:String(exp)}; if(d.to) md.to = d.to.join(","); if(tgs.length) md.tg = tgs.join(",");
  var over = false, clock = setTimeout(function(){ if(over) return; over = true; stFail(U, "keine Antwort vom Server."); }, ST_MAXMS);
  (spOn() ? spPut("stories/"+me+"/"+sid, d2blob(IMG), {contentType:"image/jpeg", customMetadata:md}).then(function(){ return true; },
    function(e){ errNote("Storage-Upload Story: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); return false; }) : Promise.resolve(false)).then(function(viaSt){
    if(viaSt) d.st = 1;
    // Transaktion statt Batch: scheitert ohne Netz sofort (ein Batch wartete still und kam später doch an = doppelte Story)
    // und legt nichts an, wenn ein früherer Versuch schon angekommen ist
    return fbDb.runTransaction(function(t){ var idx = fbDb.collection("stidx").doc(me);
      return t.get(ref).then(function(old){ if(old.exists) return old.data() || {};
        return t.get(idx).then(function(ix){ var L = ix.exists && Array.isArray((ix.data()||{}).l) ? ix.data().l.filter(function(e){ return e && e.s!==sid && stMs(e.exp) > now; }) : [];
          t.set(ref, d); if(!viaSt) t.set(ref.collection("img").doc("0"), {d:IMG});
          t.set(idx, {l:L.concat([{s:sid, exp:stTs(exp), lv:U.lv}])});
          return null; }); }); });
  }).then(function(old){ clearTimeout(clock); over = true;
    // Markierte (Regeln (19)): Eintrag in ihrem Verzeichnis tagIn (Mitteilung + Push „hat dich in einer Story markiert“), je Person einzeln
    // (die Regeln schlagen je Person nach, ein gemeinsames Schreiben stößt an die Grenze von 20 Zugriffen, Fehler 08.12.); feste Kennung = nie doppelt
    tgs.forEach(function(u){ fbDb.collection("tagIn").doc(u).collection("items").doc("s_"+me+"_"+sid).set({k:"s", t:me, p:sid, by:me, byn:String(d.name||"").slice(0, 60), pl:String((pl && pl.n) || "").slice(0, 120), at:now, sh:false}).catch(function(){}); });
    if(old ? old.st : d.st) STSP[sid] = 1; if(old){ x.at = +old.at || x.at; x.exp = stMs(old.exp) || x.exp; }
    STIMG[sid] = IMG; CVTH[sid] = d.th;
    if(!stOwnGet(sid)) ST.own.unshift(x); if(STED===U) stEdClose(); stRowRender(); toast("Story geteilt · "+stDur()+" h sichtbar", false); },
  function(e){ clearTimeout(clock); if(over) return; over = true;   // Bild bleibt liegen: der nächste Versuch überschreibt dieselbe Datei
    stFail(U, (e && e.code)==="permission-denied" ? "keine Berechtigung." : "keine Verbindung zum Server."); }); }
/* ---------- Archiv (nur für dich): alle eigenen Stories, auch abgelaufene ---------- */
function stArOpen(){ if(!acct.user) return; STAR = true; stArRender(); }
function stArClose(){ STAR = false; var el = $("stArPop"); if(el){ el.hidden = true; el.innerHTML = ""; el.classList.remove("sh-on"); } if($("acctPop").hidden && $("tripPop").hidden) document.body.classList.remove("glass"); }
function stArRender(){ var el = $("stArPop"); if(!el){ el = document.createElement("div"); el.id = "stArPop"; el.className = "acctpop trippop hlpop stpop"; document.body.appendChild(el); }
  var L = ST.own.slice().sort(function(a, b){ return b.at - a.at; });
  var h = shHead(shBtn("starclose"), "Story-Archiv", "Nur für dich sichtbar", "")+
    (!L.length ? "<p class=\"note hl-empty\">"+emIc("camera")+"Noch keine Stories. Neue Stories erstellst du im Entdecken über „Deine Story“.</p>" :
      "<div class=\"hl-g3 st-ar\">"+L.map(function(x){ return "<button type=\"button\" class=\"hl-ph\" data-act=\"starshow\" data-v=\""+esc(x.id)+"\" aria-label=\"Story vom "+esc(new Date(x.at).toLocaleDateString("de-DE"))+"\">"+(x.th ? "<img src=\""+imgQ(x.th)+"\" alt=\"\">" : "")+"<small>"+esc(new Date(x.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}))+(stLive(x) ? " · läuft" : "")+"</small></button>"; }).join("")+"</div>");
  el.innerHTML = "<div class=\"ag-card sh-card hl-card st-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Story-Archiv\">"+h+"</div>";
  el.classList.add("sh-on"); el.hidden = false; document.body.classList.add("glass"); }
function stAct(a, t){
  switch(a){
    case "stnew": stNew(); break;
    case "stopen": stOpen(t.getAttribute("data-u")); break;
    case "stclose": stEdClose(); break;
    case "sttab": if(STED){ STED.tab = t.getAttribute("data-v"); if(STED.tab==="trip" && STED.img && !STED.pl){ STED.img = ""; } stRender(); } break;
    case "stpick": var fi = $("stFile"); if(fi) fi.click(); break;
    case "stunpick": if(STED){ STED.img = ""; STED.sid = ""; STED.err = ""; STED.pl = null; STED.tr = ""; STED.src = null; STED.ed = null; STED.out = ""; STED.oth = ""; STED.plOpen = STED.txOpen = STED.visOpen = false; stRender(); } break;
    case "stcam": var fc = $("stCam"); if(fc) fc.click(); break;
    case "stphpick": stTripPick(t.getAttribute("data-k")); break;
    case "stsort": jpPopover("stsort", t, snSortMenu(), "stsort"); break;
    case "stsortset": closeJpMore(); if(STED){ STED.so = t.getAttribute("data-v") || "z"; lsSet("rp-stso", STED.so); STED.gridTop = 0; stRender(); } break;
    case "sttripsel": jpPopover("sttrip", t, snTripMenu(), "sttrip"); break;
    case "sttripset": closeJpMore(); if(STED){ STED.trip = t.getAttribute("data-v"); STED.day = ""; STED.gridTop = 0; stRender(); } break;
    case "stday": if(STED){ STED.day = t.getAttribute("data-v") || ""; var dsc = document.querySelector("#stPop .sn-days"), dl = dsc ? dsc.scrollLeft : 0; stRender(); dsc = document.querySelector("#stPop .sn-days"); if(dsc) dsc.scrollLeft = dl; } break;
    case "sttxopen": if(STED){ STED.txOpen = !STED.txOpen; stRender(); if(STED.txOpen){ var ta = $("stTx"); if(ta) ta.focus(); } } break;
    case "stvisopen": if(STED){ STED.visOpen = !STED.visOpen; stRender(); } break;
    case "stfs": sfOpen(); break;
    case "sfx": case "sfok": case "sfadd": case "sfstk": case "sfstkadd": case "sfst": case "sfal": case "sfcol": case "sfpip": case "sfundo": case "sfmode": case "sfpc": case "sfpw": case "sfrot": case "sfflip": case "sffit": case "sfreset": case "sfflt": sfAct(a, t); break;
    case "sttrippick": stTripPick(t.getAttribute("data-k")); break;
    case "stplopen": if(STED){ STED.plOpen = !STED.plOpen; stRender(); } break;
    case "stplset": if(STED){ var v = t.getAttribute("data-v"); STED.pl = v==="" ? null : stPlaces(STED.plq)[+v] || null; STED.plOpen = false; stRender(); } break;
    case "stfw": if(STED){ STED.fw = STED.fw===false; stRender(); } break;
    case "stlv": if(STED){ STED.lv = t.getAttribute("data-v"); STED.g = t.getAttribute("data-g") || ""; stRender(); } break;
    case "stpost": stPost(); break;
    case "sthladd": stHlAdd(t.getAttribute("data-s"), t.getAttribute("data-v")); break;
    case "sthlnew": stHlNew(t.getAttribute("data-s")); break;
    case "stdel": stDel(t.getAttribute("data-s")); break;
    case "staropen": stArOpen(); break;
    case "starclose": stArClose(); break;
    case "starshow": stOpen(null, t.getAttribute("data-v")); break;
    case "stdur": stDurSet(t.getAttribute("data-v")); refreshSettings(); break;
  }
}
document.addEventListener("keydown", function(e){ if(e.key!=="Escape" || e.defaultPrevented) return;
  if(STV){ e.stopPropagation(); if(STVW) stViewsClose(); else stClose(); return; } if(STED && !$("jpMenu")){ e.stopPropagation(); stEdClose(); return; } if(STAR){ e.stopPropagation(); stArClose(); } }, true);
