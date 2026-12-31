/* ---------- Kommentare je Punkt (trips/{id}/comments) ---------- */
var CMTS = {}, cmUnsub = null, cmTrip = null;
function cmWatch(){
  if(!fbDb || !acct.user) return;
  if(cmTrip===S.cur && cmUnsub) return;
  if(cmUnsub){ cmUnsub(); cmUnsub = null; }
  cmTrip = S.cur; CMTS = {};
  if(!KNOWN[cmTrip]) return;
  var RAW = {comments:[], pcomments:[]}, uns = [];
  var onQs = function(col){ return function(qs){
    RAW[col] = qs.docs.map(function(d){ var v = d.data(); return {id:d.id, pid:v.pid, text:v.text, by:v.by, email:v.email, at:v.at, col:col, mentions:v.mentions||[], replyTo:v.replyTo||"", replyToUid:v.replyToUid||"", share:(v.share===true || v.share===false) ? v.share : undefined}; });
    CMTS = {};
    RAW.comments.concat(RAW.pcomments).sort(function(a, b){ return (a.at||0) - (b.at||0); }).forEach(function(c){ (CMTS[c.pid] = CMTS[c.pid] || []).push(c); });
    cmResyncSoon(); pubCmSyncSoon(); cmShareAskSoon();
    if(jp && jp.view && pvOpen()) phMetaRefresh();
    else if(jp && !$("jPop").hidden && !(document.activeElement && document.activeElement.id==="cmIn")) renderJPop(); else if(jp && !$("jPop").hidden) { var cl = $("cmList"); if(cl) cl.innerHTML = cmListHTML(jp.pid); }
    if(tab==="day" || tab==="trip") renderSheet();
  }; };
  uns.push(fbHorch("cm:"+cmTrip, tripRef(cmTrip).collection("comments").orderBy("at"), onQs("comments")));
  // private Kommentare (zu privaten Orten/Fotos) liegen getrennt und sind nur für Besitzer und Mitreisende lesbar
  if(!isViewerOf(cmTrip)) uns.push(fbHorch("pcm:"+cmTrip, tripRef(cmTrip).collection("pcomments").orderBy("at"), onQs("pcomments")));
  cmUnsub = function(){ uns.forEach(function(f){ try { f(); } catch(e){} }); };
}
/* in welchen Bereich ein Kommentar gehört: privat, wenn der Ort oder das Foto privat ist */
function cmCol(pid){ if(/^lc:/.test(pid||"")){ var pc = cmById(pid.slice(3)); return pc ? (pc.col || cmCol(pc.pid)) : "comments"; } var m = /^(ph|lk):(.+)$/.exec(pid||""); return (m ? isPrivPh(m[2]) : isPrivP(pid)) ? "pcomments" : "comments"; }
function cmRef(pid){ return tripRef(S.cur).collection(cmCol(pid)); }
// nach Änderungen der Privat-Markierung Kommentare in den richtigen Bereich verschieben
var cmRsT = null;
function cmResyncSoon(){ clearTimeout(cmRsT); cmRsT = setTimeout(cmResync, 800); }
function cmResync(){
  if(!fbDb || !acct.user || cmTrip!==S.cur || isViewer() || !KNOWN[S.cur]) return;
  Object.keys(CMTS).forEach(function(pid){ (CMTS[pid]||[]).forEach(function(c){
    var want = cmCol(c.pid); if(!c.col || c.col===want || c.moving) return; c.moving = true;
    var from = tripRef(S.cur).collection(c.col).doc(c.id), to = tripRef(S.cur).collection(want).doc(c.id);
    var ko = {pid:c.pid, text:c.text||"", by:c.by||"", email:c.email||"", at:c.at||Date.now(), mentions:c.mentions||[], replyTo:c.replyTo||"", replyToUid:c.replyToUid||"", share:c.share===undefined ? null : c.share};
    if(c.cby) ko.cby = c.cby; if(c.on) ko.on = c.on; // Herz am Kommentar: an wen und woran, sonst fehlt der Mitteilung der Bezug
    to.set(ko).then(function(){ return from.delete(); }).catch(function(){ c.moving = false; });
  }); });
}
/* ---------- Kommentare: @Erwähnungen von Mitreisenden, Antworten ---------- */
// Personen dieser Reise (ohne mich) mit Benutzernamen – nur sie können Kommentare lesen
function tripPeople(){
  var m = META[S.cur], me = acct.user && acct.user.uid, out = [];
  ((m && m.members) || []).forEach(function(uid0){ if(uid0===me) return; var nm = personName(uid0); if(nm) out.push({uid:uid0, name:nm}); });
  return out;
}
var PNASK = {};
function personName(uid0){
  if(acct.user && uid0===acct.user.uid) return PROF && PROF.name || "";
  var f = FR.friends.filter(function(x){ return x.uid===uid0; })[0]; if(f && f.name) return f.name;
  if(INVN[uid0]) return INVN[uid0];
  if(uid0 && !PNASK[uid0] && fbDb){ PNASK[uid0] = 1; fbDb.collection("profiles").doc(uid0).get().then(function(d){ var v = d.exists && d.data(); if(v && v.name){ INVN[uid0] = v.name; var af = document.activeElement; if(af && /^(cmIn|phcIn)$/.test(af.id)) mnUpdate(af); if(jp) { if(jp.view) phMetaRefresh(); else if(!$("jPop").hidden && !(document.activeElement && /^(cmIn|phcIn)$/.test(document.activeElement.id))) renderJPop(); } } }, function(){ delete PNASK[uid0]; }); }
  return "";
}
function mentionUids(text){
  var ppl = tripPeople(), out = [];
  (text.match(/@([A-Za-z0-9._-]{2,20})/g) || []).forEach(function(tok){ var n = tok.slice(1).toLowerCase(); ppl.forEach(function(x){ if(x.name.toLowerCase()===n && out.indexOf(x.uid)<0) out.push(x.uid); }); });
  return out;
}
function cmText(t){ return esc(t||"").replace(/@([A-Za-z0-9._-]{2,20})/g, "<b class=\"mn\">@$1</b>"); }
/* ---------- Kommentare zu für Freunde veröffentlichten Orten: jede/r entscheidet selbst, ob der eigene Kommentar mit veröffentlicht wird ---------- */
var CMSHARE = false, SHASK = {}, shAskT = null, pubCmT = null;
function isROc(){ return !acct.user; }
function cmShareable(c){ return !!c && c.col==="comments" && !/^(ph|lk):/.test(c.pid||"") && isPubP(c.pid); }
function cmById(cid){ var f = null; Object.keys(CMTS).some(function(k){ f = (CMTS[k]||[]).filter(function(c){ return c.id===cid; })[0] || null; return !!f; }); return f; }
function cmSetShare(list, v){
  if(!fbDb || !acct.user || cmTrip!==S.cur) return Promise.resolve();
  return Promise.all(list.map(function(c){ c.share = v; return tripRef(S.cur).collection(c.col||"comments").doc(c.id).update({share:v}); }))
    .then(function(){ pubCmSyncSoon(); }, function(e){ toast("Konnte nicht gespeichert werden: "+(e && e.message || e), false); })
    .then(function(){ if(jp && !$("jPop").hidden){ var cl = $("cmList"); if(cl) cl.innerHTML = cmListHTML(jp.pid); } });
}
// freigegebene Kommentare als Kopie am Ort ablegen – Freunde haben keinen Zugriff auf die Kommentare der Reise
function pubCmSyncSoon(){ clearTimeout(pubCmT); pubCmT = setTimeout(pubCmSync, 1200); }
function pubCmSync(){
  if(!acct.user || cmTrip!==S.cur || isViewer() || !KNOWN[S.cur]) return;
  var t = T(), want = {};
  Object.keys(CMTS).forEach(function(pid){ (CMTS[pid]||[]).forEach(function(c){
    if(c.share!==true || !cmShareable(c)) return; var r = rootOf(pid);
    (want[r] = want[r] || []).push({id:c.id, text:String(c.text||"").slice(0, 1000), at:c.at||0, by:c.by||"", name:personName(c.by)||""}); }); });
  Object.keys(want).forEach(function(r){ want[r].sort(function(a, b){ return a.at - b.at; }); });
  if(JSON.stringify(want)===JSON.stringify(t.pubCm||{})) return;
  t.pubCm = want; save();
}
// Meldung an alle, die zu einem inzwischen veröffentlichten Ort schon kommentiert haben und noch nicht gefragt wurden
function cmShareAskSoon(){ clearTimeout(shAskT); shAskT = setTimeout(cmShareAsk, 1500); }
function cmShareAsk(){
  if(!acct.user || cmTrip!==S.cur) return; var el0 = $("shAskPop"); if(el0 && !el0.hidden) return;
  var me0 = acct.user.uid, by = {};
  Object.keys(CMTS).forEach(function(pid){ (CMTS[pid]||[]).forEach(function(c){ if(c.by===me0 && c.share===undefined && cmShareable(c)){ var r = rootOf(pid); if(!SHASK[S.cur+"|"+r]) (by[r] = by[r] || []).push(c); } }); });
  var r = Object.keys(by)[0]; if(!r) return; var list = by[r], p = P(r);
  SHASK[S.cur+"|"+r] = 1;
  var el = el0; if(!el){ el = document.createElement("div"); el.id = "shAskPop"; el.className = "cfpop"; document.body.appendChild(el); }
  el.innerHTML = "<div class=\"cf-card pub-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"shT\"><b id=\"shT\">Kommentare für Freunde freigeben?</b>"+
    "<p>„"+esc(p ? p.n : "Ort")+"“ ist jetzt für Freunde veröffentlicht. Dürfen "+(list.length > 1 ? "deine "+list.length+" Kommentare" : "dein Kommentar")+" dort auch für Freunde sichtbar sein?</p>"+
    list.map(function(c){ return "<div class=\"pub-note on\" style=\"padding-left:12px\"><span><b>"+esc(String(c.text).slice(0, 160))+(String(c.text).length > 160 ? " …" : "")+"</b><small>"+(c.at ? new Date(c.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}) : "")+"</small></span></div>"; }).join("")+
    "<div class=\"cf-row\"><button type=\"button\" class=\"cf-no\" data-sh=\"0\">Nur Reise</button><button type=\"button\" class=\"cf-ok pub-ok\" data-sh=\"1\">Freigeben</button></div>"+
    "<button type=\"button\" class=\"btn g s\" data-sh=\"later\" style=\"margin:8px auto 0;display:block\">Später entscheiden</button></div>";
  el.onclick = function(ev){ ev.stopPropagation(); var b = ev.target.closest("[data-sh]"); if(!b) return; var v = b.getAttribute("data-sh");
    el.hidden = true; el.innerHTML = "";
    if(v!=="later") cmSetShare(list, v==="1").then(function(){ toast(v==="1" ? "Für Freunde freigegeben" : "Bleibt nur in der Reise", false); });
    setTimeout(cmShareAsk, 600); };
  el.hidden = false;
}
var REPLY = null;
function cmListHTML(pid){
  // wie die Kommentare in der Foto-Ansicht (Instagram): Bild, Name + Text, Zeit · Antworten, Herz rechts, Antworten eingerückt
  if(!(CMTS[pid] || []).length) return "<p class=\"note\">Noch keine Kommentare.</p>";
  return cmIgHTML(pid);
}
function cmListRefresh(){ if(!jp || jp.view || !$("jPop") || $("jPop").hidden) return; var cl = $("cmList"); if(cl) cl.innerHTML = cmListHTML(jp.pid); }
// Vorschlagsliste beim Tippen von @
function mnUpdate(inp){
  var form = inp.closest("form"); if(!form) return;
  var box = form.querySelector(".mnlist"); if(!box){ box = document.createElement("div"); box.className = "mnlist"; box.setAttribute("role", "listbox"); form.appendChild(box); }
  var pos = inp.selectionStart || inp.value.length, m = /(^|\s)@([A-Za-z0-9._-]{0,20})$/.exec(inp.value.slice(0, pos));
  if(!m){ box.hidden = true; return; }
  var q = m[2].toLowerCase(), ppl = tripPeople().filter(function(x){ return x.name.toLowerCase().indexOf(q)===0; });
  if(!ppl.length){ box.innerHTML = "<p class=\"note\">"+(((META[S.cur]||{}).members||[]).some(function(u){ return u!==(acct.user && acct.user.uid) && !personName(u); }) ? "Namen werden geladen …" : tripPeople().length ? "Niemand mit diesem Namen in der Reise." : "Erwähnen kannst du Mitreisende und Beobachter dieser Reise.")+"</p>"; box.hidden = false; return; }
  box.innerHTML = ppl.slice(0, 6).map(function(x){ return "<button type=\"button\" data-mn=\""+esc(x.name)+"\" role=\"option\">"+esc(atn(x.name))+"</button>"; }).join(""); box.hidden = false;
}
document.addEventListener("input", function(e){ if(e.target && /^(cmIn|phcIn)$/.test(e.target.id)) mnUpdate(e.target); });
document.addEventListener("pointerdown", function(e){
  var b = e.target.closest && e.target.closest(".mnlist [data-mn]"); if(!b) return;
  e.preventDefault();
  var form = b.closest("form"), inp = form && form.querySelector("input[type=text]"); if(!inp) return;
  var pos = inp.selectionStart || inp.value.length, before = inp.value.slice(0, pos).replace(/@([A-Za-z0-9._-]{0,20})$/, "@"+b.getAttribute("data-mn")+" "), after = inp.value.slice(pos);
  inp.value = before + after; inp.focus(); inp.setSelectionRange(before.length, before.length);
  b.closest(".mnlist").hidden = true;
}, true);
/* ---------- Mitteilungen: Kommentare, Freundschaften, Einladungen, Beitritte ---------- */
var NT = {items:[]}, ntUid = null, ntCm = {}, ntNames = {};
function ntKey(){ return "rp-notif-"+ntUid; }
function ntLoad(){ NT = {items:[]}; try { var v = JSON.parse(localStorage.getItem(ntKey())||"null"); if(v && v.items) NT = v; } catch(e){} }
function ntSave(){ if(ntUid){ NT.items = NT.items.slice(0, 100); lsSet(ntKey(), JSON.stringify(NT)); } }
function ntUnread(){ return NT.items.filter(function(x){ return !x.read; }).length; }
function ntBadge(){
  var b = $("bellBtn"); if(!b) return;
  var h0 = b.hidden; b.hidden = !acct.user; if(h0!==b.hidden) setTimeout(placeFloating, 0); var n = ntUnread(), e = $("bellN");
  e.hidden = !n; e.textContent = n > 9 ? "9+" : n;
  b.setAttribute("aria-label", "Mitteilungen"+(n ? ", "+n+" neu" : ""));
}
/* eine Mitteilung je Ereignis (id), neueste zuerst; optional sofort als antippbare Meldung */
/* Mitteilungen je Art (Einstellungen › Mitteilungen): Aus = kein Hinweis oben, der Eintrag bleibt in der Liste */
var NTK = [["chat", "comment", "Chat-Nachrichten", "Neue Nachrichten in Chats und Reisechats"], ["cmt", "note", "Kommentare und Erwähnungen", "Kommentare, Antworten, @Erwähnungen"], ["like", "like", "Gefällt mir", "Herzen für deine Fotos und Kommentare"], ["friend", "friends", "Freunde und Abos", "Neue Freunde, Anfragen, Abos"], ["trip", "plane", "Reisen", "Einladungen, Beitritte, Beobachter-Anfragen"], ["plan", "plane", "Reisepläne und Tipps", "Angekündigte Reisen von Freunden, Tipps für deine Reisen"], ["tag", "tag", "Markierungen", "Wenn dich jemand auf einem Foto oder in einer Story markiert"], ["reise", "eye", "Reisen, denen du folgst", "Losgereist, Tagesrückblick am Abend, wieder zurück"]];
function ntGrp(t){ return t==="comment" || t==="reply" || t==="mention" ? "cmt" : t==="like" ? "like" : t==="friend" ? "friend" : t==="invite" || t==="join" || t==="vreq" ? "trip" : t==="plan" || t==="tip" ? "plan" : t==="tag" ? "tag" : t || ""; }
function ntOff(){ try { return JSON.parse(lsGet("rp-ntoff") || "{}") || {}; } catch(e){ return {}; } }
function ntOn(k){ return !ntOff()[k]; }
function ntSetOn(k, on){ var o = ntOff(); if(on) delete o[k]; else o[k] = 1; lsSet("rp-ntoff", JSON.stringify(o)); }
/* Push je Art getrennt vom Hinweis in der App (Ferdinand 10.12.2026, Entwurf B „Eine Liste mit App/Push“).
   NTPK: Arten, für die der Server Push schickt (push/{uid}.off.chat|tag|reise|friend, seit 11.12.2026 auch cmt|like|trip|plan = alle). NTNOAPP: nur Push, kein Hinweis in der App.
   Bisher galt der App-Schalter auch für Push → ohne eigene Einstellung wird er übernommen. */
var NTPK = {chat:1, cmt:1, like:1, friend:1, trip:1, plan:1, tag:1, reise:1}, NTNOAPP = {reise:1};
function ntPushOff(){ var v = lsGet("rp-ntpush"); if(v){ try { return JSON.parse(v) || {}; } catch(e){} }
  var o = ntOff(), r = {}; Object.keys(NTPK).forEach(function(k){ if(o[k]) r[k] = 1; }); return r; }
function ntPushOn(k){ return !!NTPK[k] && !ntPushOff()[k]; }
function ntPushSet(k, on){ var o = ntPushOff(); if(on) delete o[k]; else o[k] = 1; lsSet("rp-ntpush", JSON.stringify(o)); }
function ntAdd(it, pop){
  if(!ntUid || NT.items.some(function(x){ return x.id===it.id; }) || (NT.del || []).indexOf(it.id) > -1) return;   // gelöschte kommen nicht wieder
  if(NT.items.length >= 100 && it.at && it.at < NT.items[NT.items.length-1].at) return;                             // älter als die 100 behaltenen
  it.at = it.at || Date.now(); it.read = false;
  NT.items.push(it); NT.items.sort(function(a, b){ return b.at - a.at; });
  ntSave(); ntBadge(); if(accView==="notifs" && !$("acctPop").hidden) openSettings(); if(ntPage) renderNt();
  if(pop !== false && ntOn(ntGrp(it.type))) setTimeout(function(){ frToast(it.text, "ntgo", it.id); }, 300);
}
function ntName(uid0, fb, cb){
  if(ntNames[uid0]) return cb(ntNames[uid0]);
  var f = FR.friends.filter(function(x){ return x.uid===uid0; })[0]; if(f && f.name){ ntNames[uid0] = atn(f.name); return cb(ntNames[uid0]); }
  fbDb.collection("profiles").doc(uid0).get().then(function(d){ var v = d.exists && d.data(); ntNames[uid0] = v && v.name ? atn(v.name) : (fb || "Jemand"); cb(ntNames[uid0]); }, function(){ cb(fb || "Jemand"); });
}
function tripName(id){ var t = S.trips[id]; return t ? t.name : "Reise"; }
/* Kommentare aller gemeinsamen Reisen beobachten – nur neue, von anderen */
function ntSyncTrips(){
  if(!ntUid || !fbDb) return;
  var want = {};
  Object.keys(META).forEach(function(id){ var m = META[id]; if(m && ((m.members||[]).length > 1 || (m.viewers||[]).length) && (m.members||[]).indexOf(ntUid) > -1) want[id] = 1; });
  Object.keys(ntCm).forEach(function(id){ if(!want[id]){ ntCm[id](); delete ntCm[id]; } });
  Object.keys(want).forEach(function(id){
    if(ntCm[id]) return;
    var SK = "rp-ntcm-"+ntUid+"-"+id, since = +(localStorage.getItem(SK)||0);
    if(!since){ since = Date.now(); lsSet(SK, String(since)); }
    // Merker mitziehen (31.12.2026): vorher blieb er für immer beim ersten Start stehen – jeder Start las alle Kommentare seither neu (Lesekosten).
    // Ein Tag Reserve, weil „at“ die Uhr des Absenders ist und ohne Netz Geschriebenes später ankommt; Doppelte erkennt ntAdd an der Kennung.
    var ntH = function(qs){
      if(!(qs.metadata && qs.metadata.fromCache)){ var mx = since; qs.docs.forEach(function(d){ var a = +(d.data()||{}).at || 0; if(a > mx && a <= Date.now()) mx = a; }); mx -= 864e5; if(mx > +(localStorage.getItem(SK)||0)) lsSet(SK, String(mx)); }
      qs.docChanges().forEach(function(ch){
        if(ch.type!=="added") return;
        var v = ch.doc.data(); if(!v || v.by===ntUid) return;
        if(/^lc:/.test(v.pid||"")){   // Herz an einem Kommentar: nur der Verfasser des Kommentars bekommt eine Mitteilung
          if(v.cby!==ntUid) return; var tr1 = S.trips[id] || {}, on = v.on || "", ph1 = /^ph:/.test(on) ? on.slice(3) : "", pp1 = ph1 ? "" : on;
          if(ph1) Object.keys(tr1.photos||{}).forEach(function(k){ if((tr1.photos[k]||[]).indexOf(ph1) > -1) pp1 = k; });
          ntName(v.by, v.email||"", function(nm){ ntAdd({id:"lc:"+ch.doc.id+":"+(v.at||0), type:"like", trip:id, pid:pp1, ph:ph1, at:v.at || Date.now(), text:nm+" gefällt dein Kommentar in „"+tripName(id)+"“", sub:""}); });
          return; }
        var tr0 = S.trips[id] || {}, kind = /^ph:/.test(v.pid||"") ? "phc" : /^lk:/.test(v.pid||"") ? "like" : "", phid = kind ? v.pid.slice(3) : "", ppid = v.pid;
        if(kind){ ppid = ""; Object.keys(tr0.photos||{}).forEach(function(k){ if((tr0.photos[k]||[]).indexOf(phid) > -1) ppid = k; }); }
        var p = (tr0.places || {})[ppid];
        if(kind){
          ntName(v.by, v.email||"", function(nm){
            var txt = (v.text||"").replace(/\s+/g, " ").trim();
            var men = kind!=="like" && (v.mentions||[]).indexOf(ntUid) > -1, rpl = kind!=="like" && v.replyToUid===ntUid;
            ntAdd({id:(kind==="like" ? "lk:" : "cm:")+ch.doc.id+(kind==="like" ? ":"+(v.at||0) : ""), type:kind==="like" ? "like" : men ? "mention" : rpl ? "reply" : "comment", trip:id, pid:ppid, ph:phid, at:v.at || Date.now(),
                   text:nm+(kind==="like" ? " gefällt ein Foto" : men ? " hat dich in einem Kommentar zu einem Foto erwähnt" : rpl ? " hat auf deinen Kommentar zu einem Foto geantwortet" : " hat ein Foto kommentiert")+(p ? " von „"+p.n+"“" : "")+" in „"+tripName(id)+"“",
                   sub:kind==="like" ? "" : (txt.length > 90 ? txt.slice(0, 88)+" …" : txt)});
          });
          return;
        }
        ntName(v.by, v.email||"", function(nm){
          var txt = (v.text||"").replace(/\s+/g, " ").trim();
          var men2 = (v.mentions||[]).indexOf(ntUid) > -1, rpl2 = v.replyToUid===ntUid;
          ntAdd({id:"cm:"+ch.doc.id, type:men2 ? "mention" : rpl2 ? "reply" : "comment", trip:id, pid:v.pid, at:v.at || Date.now(),
                 text:men2 ? nm+" hat dich bei „"+(p ? p.n : "einem Punkt")+"“ in „"+tripName(id)+"“ erwähnt" : rpl2 ? nm+" hat auf deinen Kommentar zu „"+(p ? p.n : "einem Punkt")+"“ geantwortet" : nm+" hat "+(p ? "„"+p.n+"“" : "einen Punkt")+" in „"+tripName(id)+"“ kommentiert",
                 sub:txt.length > 90 ? txt.slice(0, 88)+" …" : txt});
        });
      });
    };
    var u1 = tripRef(id).collection("comments").where("at", ">", since).onSnapshot(ntH, function(){ if(ntCm[id]){ ntCm[id](); delete ntCm[id]; } });
    var u2 = isViewerOf(id) ? null : tripRef(id).collection("pcomments").where("at", ">", since).onSnapshot(ntH, function(){});
    ntCm[id] = function(){ u1(); if(u2) u2(); };
  });
}
/* neue Mitreisende in meinen Reisen */
function ntMembers(){
  if(!ntUid) return;
  var SK = "rp-ntmem-"+ntUid, known = null; try { known = JSON.parse(localStorage.getItem(SK)||"null"); } catch(e){}
  var first = !known; known = known || {};
  Object.keys(META).forEach(function(id){
    var m = META[id], ms = (m && m.members) || [], k0 = known[id];
    if(k0 && m && m.owner===ntUid) ms.forEach(function(u){ if(u!==ntUid && k0.indexOf(u) < 0){
      var vw = (m.viewers||[]).indexOf(u) > -1;
      ntName(u, (m.memberEmails||{})[u]||"", function(nm){ ntAdd({id:"mem:"+id+":"+u, type:"join", trip:id, text:nm+" ist „"+tripName(id)+"“ beigetreten"+(vw ? " (als Beobachter)" : "")}); });
    } });
    known[id] = ms.slice();
  });
  lsSet(SK, JSON.stringify(known));
}
function ntStart(){ if(!acct.user) return; if(ntUid!==acct.user.uid){ ntStop(); ntUid = acct.user.uid; ntLoad(); } ntBadge(); ntSyncTrips(); }
function ntStop(){ Object.keys(ntCm).forEach(function(id){ ntCm[id](); }); ntCm = {}; ntUid = null; NT = {items:[]}; ntBadge(); }
function ntAgo(t){
  var d = Math.round((Date.now() - t)/60000);
  if(d < 1) return "gerade eben"; if(d < 60) return "vor "+d+" Min.";
  if(d < 1440) return "vor "+Math.round(d/60)+" Std.";
  return new Date(t).toLocaleDateString("de-DE", {day:"2-digit", month:"2-digit"})+" "+new Date(t).toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"});
}
var NTIC = {mention:"<circle cx=\"10\" cy=\"10\" r=\"3\"/><path d=\"M13 10v1.2a2.3 2.3 0 0 0 4.5 0V10a7.5 7.5 0 1 0-3 6\"/>",
  reply:IC.reply,
  comment:IC.comment,
  friend:IC.useradd,
  invite:IC.mail,
  like:IC.like,
  join:"<circle cx=\"7\" cy=\"7\" r=\"2.6\"/><circle cx=\"13.5\" cy=\"7.5\" r=\"2.2\"/><path d=\"M2 16c.5-2.6 2.4-4 5-4s4.5 1.4 5 4M12.5 12c2.3 0 4 1.1 4.5 3.5\"/>"};
/* eine Zeile; dahinter liegen die Wisch-Flächen: nach rechts = gelesen/ungelesen, nach links = löschen (mit Rückgängig) */
function ntRow(x, cls){
  return "<div class=\"nt-sw\" data-id=\""+esc(x.id)+"\" data-flip=\"nt:"+esc(x.id)+"\"><span class=\"nt-swl\" aria-hidden=\"true\">"+(x.read ? "<i class=\"nt-swdot\"></i>" : ic("ok"))+"</span><span class=\"nt-swr\" aria-hidden=\"true\">"+ic("del")+"</span>"+
    "<button type=\"button\" class=\"ag-row nt"+cls+(x.read ? "" : " new")+"\" data-act=\"ntgo\" data-v=\""+esc(x.id)+"\"><span class=\"nt-ic\"><svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\">"+(NTIC[x.type]||NTIC.comment)+"</svg></span>"+
    "<span class=\"nt-t\"><b>"+esc(x.text)+"</b>"+(x.sub ? "<q>"+esc(x.sub)+"</q>" : "")+"<small>"+ntAgo(x.at)+"</small></span>"+(x.read ? "" : "<i class=\"nt-dot\" aria-label=\"neu\"></i>")+"</button></div>";
}
function ntRefresh(){ ntBadge(); if(ntPage) renderNt(); if(accView==="notifs" && $("acctPop") && !$("acctPop").hidden) openSettings(); }
function ntSetRead(id, v){ var it = NT.items.filter(function(x){ return x.id===id; })[0]; if(!it) return; it.read = !!v; ntSave(); ntRefresh(); }
var ntUndo = null, ntUndoT = null;
function ntDel(id){
  var i = -1; NT.items.forEach(function(x, k){ if(x.id===id) i = k; }); if(i < 0) return;
  ntUndo = {it:NT.items[i], i:i}; NT.items.splice(i, 1); NT.del = (NT.del || []).concat([id]).slice(-300); ntSave(); ntRefresh();
  clearTimeout(ntUndoT); tShow({msg:"Mitteilung gelöscht", btn:"<button type=\"button\" data-act=\"ntundo\">Rückgängig</button>", ms:5000, end:function(){ ntUndo = null; }});
}
function ntUndoDel(){
  var u = ntUndo; ntUndo = null; $("toast").hidden = true; if(!u || NT.items.some(function(x){ return x.id===u.it.id; })) return;
  NT.del = (NT.del || []).filter(function(x){ return x!==u.it.id; }); NT.items.splice(Math.min(u.i, NT.items.length), 0, u.it); NT.items.sort(function(a, b){ return b.at - a.at; }); ntSave(); ntRefresh();
}
/* Wischen auf einer Mitteilung: Zeile folgt dem Finger, ab 40 % Breite (oder schnellem Wisch) löst die Aktion aus */
(function(){
  var sw = null;
  document.addEventListener("touchstart", function(e){
    sw = null; if(e.touches.length!==1) return;
    var b = e.target.closest && e.target.closest(".nt-sw > .ag-row.nt"); if(!b) return;
    var t = e.touches[0]; if(t.clientX < 18 || t.clientX > innerWidth - 18) return;   // Ränder gehören iOS
    sw = {w:b.parentNode, b:b, x:t.clientX, y:t.clientY, t:Date.now(), mode:null, dx:0, W:b.offsetWidth};
  }, {passive:true});
  document.addEventListener("touchmove", function(e){
    if(!sw) return; if(e.touches.length!==1){ end(true); return; }
    var t = e.touches[0], dx = t.clientX - sw.x, dy = t.clientY - sw.y;
    if(!sw.mode){ if(Math.abs(dx) < 8 && Math.abs(dy) < 8) return; sw.mode = Math.abs(dx) > Math.abs(dy)*1.2 ? "h" : "v"; if(sw.mode==="h"){ sw.b.style.transition = "none"; sw.w.classList.add("sw-on"); } }
    if(sw.mode!=="h") return;
    if(e.cancelable) e.preventDefault();
    sw.dx = Math.max(-sw.W, Math.min(sw.W, dx));
    sw.b.style.transform = "translateX("+sw.dx+"px)";
    sw.w.classList.toggle("swl-on", sw.dx > 0); sw.w.classList.toggle("swr-on", sw.dx < 0);
    var far = Math.abs(sw.dx) > sw.W*.4; if(far!==sw.w.classList.contains("far")){ sw.w.classList.toggle("far", far); if(far && navigator.vibrate) navigator.vibrate(5); }
  }, {passive:false});
  function end(cancel){
    var s0 = sw; sw = null; if(!s0 || s0.mode!=="h") return;
    var id = s0.w.getAttribute("data-id"), fast = Math.abs(s0.dx) > 60 && Math.abs(s0.dx)/Math.max(1, Date.now() - s0.t) > .5;
    var go = !cancel && (Math.abs(s0.dx) > s0.W*.4 || fast);
    s0.b.style.transition = "transform .2s cubic-bezier(.2,.8,.2,1)";
    if(go && s0.dx < 0){
      s0.b.style.transform = "translateX(-100%)";
      setTimeout(function(){ var h = s0.w.offsetHeight; s0.w.style.height = h+"px"; s0.w.offsetHeight; s0.w.style.transition = "height .18s ease"; s0.w.style.height = "0px"; }, 170);
      setTimeout(function(){ ntDel(id); }, 360);
    } else {
      s0.b.style.transform = "";
      setTimeout(function(){ s0.w.classList.remove("sw-on", "swl-on", "swr-on", "far"); s0.b.style.transition = ""; if(go) ntSetRead(id, s0.w.querySelector(".nt-swdot") ? false : true); }, 210);
    }
    // ein Wisch soll keinen Klick auslösen
    var block = function(ev){ ev.stopPropagation(); ev.preventDefault(); document.removeEventListener("click", block, true); };
    document.addEventListener("click", block, true); setTimeout(function(){ document.removeEventListener("click", block, true); }, 350);
  }
  document.addEventListener("touchend", function(){ end(false); }); document.addEventListener("touchcancel", function(){ end(true); });
})();
function notifsHTML(){
  var h = "<div class=\"ag-card nt-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Mitteilungen\"><button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button><h3 class=\"ag-title\">Mitteilungen</h3>";
  if(!NT.items.length) return h+"<p class=\"note nt-empty\">"+emIc("bell")+"Noch keine Mitteilungen. Hier erscheinen Kommentare und Likes in gemeinsamen Reisen, neue Freunde, Einladungen und neue Mitreisende.</p></div>";
  h += "<div class=\"ag-grp nt-list\">";
  NT.items.forEach(function(x){ h += ntRow(x, ""); });
  h += "</div><div class=\"nt-foot\">"+(ntUnread() ? "<button type=\"button\" class=\"btn g s\" data-act=\"ntread\">Alle als gelesen markieren</button>" : "")+"<button type=\"button\" class=\"btn g s\" data-act=\"ntclear\">Alle entfernen</button></div></div>";
  return h;
}
/* ---------- Empfehlungen: eigene gut bewertete Orte für Freunde veröffentlichen (recs/{uid}/items) ---------- */
var recShare = lsGet("rp-recshare")!=="0", recT = null, recBusy = false;
function recSyncSoon(){ if(!recShare) return; clearTimeout(recT); recT = setTimeout(recSync, 4000); }
/* Offen gebliebener Abgleich der Empfehlungen (31.12.2026): Wer ohne Netz oder während des Hochladens „Zurücknehmen“ wählt, dessen Ort blieb
   sonst öffentlich bis zur nächsten Änderung. Merker je Konto auf dem Gerät, abgearbeitet nach dem laufenden Abgleich, bei Netz und beim Start. */
function recOffen(v){ var u = acct.user && acct.user.uid; if(!u) return false; var k = "rp-recoffen-"+u; if(v===undefined) return lsGet(k)==="1"; if(v) lsSet(k, "1"); else { try { localStorage.removeItem(k); } catch(e){} } return !!v; }
function recNach(){ if(!acct.user || !fbDb || recBusy || !navigator.onLine || !recOffen()) return; if(recShare) recSyncSoon(); else recWipe(); }
function recCol(uid0){ return fbDb.collection("recs").doc(uid0).collection("items"); }
function recThumb(ph){ return phGet(ph).then(function(d){ if(!d) return null; return new Promise(function(res){ var im = new Image(); im.onload = function(){ var m = 560, k = Math.min(1, m/Math.max(im.naturalWidth, im.naturalHeight)), c = document.createElement("canvas");
  c.width = Math.round(im.naturalWidth*k); c.height = Math.round(im.naturalHeight*k); c.getContext("2d").drawImage(im, 0, 0, c.width, c.height); res(c.toDataURL("image/jpeg", .72)); }; im.onerror = function(){ res(null); }; im.src = d; }); }).catch(function(){ return null; }); }
// Wer hat den Ort veröffentlicht? uid (neu) oder 1 (alt: dann gilt der Besitzer der Reise)
// Empfehlung stammt aus einer eigenen (gemeinsamen) Reise? Schlüssel = uid/{Reise}_{Ort}. Dann ist es dieselbe Reise-Bewertung
// mit denselben Fotos, keine eigene Meinung der Mitreisenden → nicht als „Freund empfiehlt“ zeigen.
function recFromMyTrip(r){ var k = String((r && r.key) || "").split("/")[1] || ""; if(!k) return false;
  return Object.keys(S.trips).some(function(tid){ var c = tid.replace(/[^A-Za-z0-9_-]/g, ""); return !!c && k.indexOf(c+"_")===0; }); }
function pubMine(tid, pb, me){ if(typeof pb==="string") return pb===me; var m = META[tid]; return !m || !m.owner || m.owner===me; }
function recCollect(){
  var out = {}, me = acct.user && acct.user.uid;
  Object.keys(S.trips).forEach(function(tid){
    if(isViewerOf(tid) || !KNOWN[tid] || S.trips[tid].ziel) return; var t = S.trips[tid], hl = {};
    Object.keys(t.journal||{}).forEach(function(dk){ var J = t.journal[dk]; if(J && J.hl) hl[J.hl] = 1; });
    var isP = function(pid){ var q = t.places[pid]; return !!(t.privP && (t.privP[pid] || (q && q.of && t.privP[q.of]))); };
    Object.keys(t.places).forEach(function(pid){
      var p = t.places[pid]; if(!p || p.of || p.k==="hotel" || !p.la || p.nl || isP(pid)) return; // je Ort einmal, Besuche zusammengefasst
      var vs = [pid].concat(Object.keys(t.places).filter(function(k){ return t.places[k] && t.places[k].of===pid; }));
      if(!vs.some(function(k){ return t.done[k]; })) return;
      if(!(t.pubP && t.pubP[pid])) return; // nur bewusst veröffentlichte Orte
      if(!pubMine(tid, t.pubP[pid], me)) return; // nur selbst veröffentlichte Orte, nicht die der Mitreisenden
      var r = rateOfT(t, tid, pid, me || "_"), isHl = !!hl[p.n];
      var note = (!(t.privN||{})[pid] && (t.pubItem||{})["n:"+pid]) ? ((t.notes||{})[pid] || "") : "";
      var phs = [].concat.apply([], vs.map(function(k){ return (t.photos||{})[k] || []; })).filter(function(x){ return !(t.privPh||{})[x] && (t.pubItem||{})["ph:"+x]; }).slice(-12);
      var key = tid.replace(/[^A-Za-z0-9_-]/g, "")+"_"+pid;
      var cm = ((t.pubCm||{})[pid] || []).map(function(c){ return {text:c.text, at:c.at||0, name:c.name||""}; }).slice(0, 20);
      out[key] = {by:me, n:p.n, c:p.c, la:+p.la, lo:+p.lo, addr:p.addr||"", rating:r, hl:isHl, note:note.slice(0, 3000), cm:cm, trip:t.name||"", ph:phs, at:(t.updatedAt||Date.now()), all:!!(t.pubA && t.pubA[pid])};
    });
  });
  return out;
}
function recCmHTML(r, cls){ return (r.cm||[]).map(function(c){ return "<p"+(cls ? " class=\""+cls+"\"" : "")+">"+ic("comment", "ii")+" "+(c.name ? "<b>"+esc(atn(c.name))+"</b> " : "")+esc(c.text)+"</p>"; }).join(""); }
// "st" in der Signatur: mit Storage einmal alle Empfehlungen neu schreiben (Bilder wandern dabei aus Firestore in Dateien, 13.12.2026)
function recSig(r){ return JSON.stringify([r.n, r.c, r.la, r.lo, r.rating, r.hl, r.note, r.cm, r.trip, r.ph, !!r.all, spOn() ? "st" : ""]); }
// Bilder einer Empfehlung nach Storage: recs/{ich}/… (lesen Freunde) bzw. pub/{ich}/… (öffentliche Orte, lesen alle Angemeldeten). Ergebnis: ["st:pfad", …];
// geht das nicht, bleiben es data:-Bilder wie früher. Dateiname = Schlüssel + Inhalts-Prüfsumme (gleiches Bild = gleiche Datei).
function recStUp(me, k, all, th){ if(!spOn() || !th.length) return Promise.resolve(th);
  var dir = (all ? "pub/" : "recs/")+me+"/"+String(k).replace(/[^A-Za-z0-9_-]/g, "").slice(0, 80)+"_";
  return Promise.all(th.map(function(d){ var b = d2blob(d); return spHash(b).then(function(h){ var p = dir+h; return spPut(p, b, {contentType:"image/jpeg"}).then(function(){ return "st:"+p; }); }); }))
    .catch(function(e){ errNote("Storage-Upload Empfehlung: "+((e && (e.code||e.message))||e), e && e.stack, "storage"); return th; }); }
// eigene Dateien, auf die eine Empfehlung nicht mehr zeigt, löschen
function recStGone(old, now){ var keep = {}; (now||[]).forEach(function(u){ keep[u] = 1; }); (old||[]).forEach(function(u){ if(spIs(u) && !keep[u] && /^st:(recs|pub)\//.test(u)) spDel(u.slice(3)).catch(function(){}); }); }
/* Öffentliche Empfehlungen: pub/{uid}_{Schlüssel}, mit Geohash (gh) für die Suche nach Gebiet */
var GH32 = "0123456789bcdefghjkmnpqrstuvwxyz";
function geohash(la, lo, prec){
  var bits = 0, bit = 0, ch = 0, even = true, out = "", lat = [-90, 90], lon = [-180, 180];
  while(out.length < (prec || 7)){
    var r = even ? lon : lat, v = even ? lo : la, mid = (r[0] + r[1])/2;
    if(v >= mid){ ch = ch*2 + 1; r[0] = mid; } else { ch = ch*2; r[1] = mid; }
    even = !even; if(++bit===5){ out += GH32[ch]; bit = 0; ch = 0; }
  }
  return out;
}
function pubCol(){ return fbDb.collection("pub"); }
function pubDoc(r, th){
  var ph = th.slice(-4), tot = ph.reduce(function(a, x){ return a + x.length; }, 0); while(ph.length > 1 && tot > 420000){ tot -= ph.shift().length; }
  return {by:r.by, name:(PROF && PROF.name)||"", n:r.n, c:r.c, la:r.la, lo:r.lo, gh:geohash(r.la, r.lo, 7), addr:r.addr, rating:r.rating, hl:r.hl, note:r.note, photos:ph, at:Date.now()};
}
function recSync(){
  if(!recShare || !fbDb || !acct.user) return;
  if(recBusy || !navigator.onLine){ recOffen(true); return; }
  recBusy = true; recOffen(false);
  var me = acct.user.uid, want = recCollect(), SK = "rp-recs-"+me, prev = {}; try { prev = JSON.parse(lsGet(SK)||"{}") || {}; } catch(e){}
  var jobs = [], next = {};
  Object.keys(want).forEach(function(k){
    var r = want[k], sg = recSig(r); next[k] = sg; if(prev[k]===sg) return;
    jobs.push(Promise.all(r.ph.map(recThumb)).then(function(th){
      // Dokumentgröße begrenzen: so viele Fotos wie hineinpassen (neueste zuerst behalten)
      th = th.filter(Boolean); var tot = th.reduce(function(a, x){ return a + x.length; }, 0); while(th.length > 1 && tot > 850000){ tot -= th.shift().length; }
      var old = [];
      return recCol(me).doc(k).get().then(function(d){ old = (d.exists && d.data().photos) || []; }, function(){}).then(function(){ return recStUp(me, k, r.all, th); }).then(function(ph){
      var doc = {by:me, n:r.n, c:r.c, la:r.la, lo:r.lo, addr:r.addr, rating:r.rating, hl:r.hl, note:r.note, cm:r.cm||[], trip:r.trip, photos:ph.filter(Boolean), at:Date.now(), name:(PROF && PROF.name)||""};
      // Storage noch nicht erreichbar (z. B. Regeln nicht veröffentlicht): Base64 wie früher, beim nächsten Abgleich erneut versuchen
      if(spOn() && doc.photos.some(function(u){ return !spIs(u); })) delete next[k];
      return recCol(me).doc(k).set(doc).then(function(){ recStGone(old, doc.photos);
        // öffentlich: zusätzlich in pub (nicht öffentlich: dort entfernen, falls vorhanden)
        return r.all ? pubCol().doc(me+"_"+k).set(pubDoc(r, doc.photos)) : pubCol().doc(me+"_"+k).delete().catch(function(){});
      }); });
    }).catch(function(){ delete next[k]; }));
  });
  Object.keys(prev).forEach(function(k){ if(!want[k]) jobs.push(recCol(me).doc(k).get().then(function(d){ recStGone((d.exists && d.data().photos) || [], []); }, function(){}).then(function(){ return recCol(me).doc(k).delete(); }).then(function(){ return pubCol().doc(me+"_"+k).delete().catch(function(){}); }).catch(function(){ next[k] = prev[k]; })); });
  Promise.all(jobs).then(function(){ if(acct.user && acct.user.uid===me) lsSet(SK, JSON.stringify(next)); recBusy = false; recNach(); }, function(){ recBusy = false; recNach(); });
}
function recWipe(){ if(!fbDb || !acct.user) return; var me = acct.user.uid;
  recOffen(true);   // erst weg, wenn wirklich gelöscht
  if(recBusy || !navigator.onLine){ if(!navigator.onLine) toast("Ohne Internet: Deine Empfehlungen verschwinden, sobald du wieder online bist.", false); return; }
  recBusy = true; var weg = function(d){ recStGone((d.data()||{}).photos || [], []); return d.ref.delete(); };
  Promise.all([pubCol().where("by", "==", me).get(), recCol(me).get()]).then(function(R){ return Promise.all(R[0].docs.concat(R[1].docs).map(weg)); })
    .then(function(){ recBusy = false; if(recShare){ recOffen(false); lsSet("rp-recs-"+me, "{}"); recSyncSoon(); return; } recOffen(false); lsSet("rp-recs-"+me, "{}"); toast("Deine Empfehlungen sind nicht mehr für andere sichtbar.", false); },
      function(){ recBusy = false; toast("Deine Empfehlungen konnten noch nicht entfernt werden. Yovamo versucht es beim nächsten Start noch einmal.", false); }); }

/* ---------- Entdecken: Empfehlungen von Freunden am Reiseziel ---------- */
var dcPage = false, dcScope = lsGet("rp-dcscope") || "here", dcSrc = /^(abos|friends|all)$/.test(lsGet("rp-dcsrc") || "") ? lsGet("rp-dcsrc") : "all", dcCat = dcCatLoad(), DC = {items:[], byKey:{}, at:0, busy:false, err:""};
function openDcPage(){ closeMenus(); closeChPage(); closeGsPage(); closeProfile(); closeNtPage(); closeLsPage(); dcPage = true; renderDc(); $("dcView").hidden = false; navActive(); dcLoad(); dcVidSync(); }
function closeDcPage(){ if(!dcPage) return; if(FBR.ctx==="dc") fbClose(true); if(document.body.classList.contains("dcfull")) dcFs(false, true); dcPage = false; $("dcView").hidden = true; dcVidSync(); closeJpMore(); navActive(); }
/* Entdecken live (Ferdinand 07.12.2026: Hochgeladenes ist ohne Neuladen für alle da): Abfragen bleiben als Zuhörer offen statt
   alle 2 Minuten neu zu laden. LQ[name] = {key, un, res}. Kosten: Start wie get, danach nur geänderte/neue Beiträge.
   Ist der Feed gerade nach unten gescrollt, wird erst neu gezeichnet, wenn man wieder oben ist (nichts springt beim Ansehen). */
var LQ = {};
function lqOn(name, key, queries, cb, err){ var o = LQ[name]; if(o && o.key===key) return false; lqOff(name);
  o = LQ[name] = {key:key, un:[], res:new Array(queries.length), got:0, n:queries.length};
  queries.forEach(function(q, i){ try { o.un.push(q.onSnapshot(function(qs){ if(LQ[name]!==o) return; if(!o.res[i]) o.got++; o.res[i] = qs; if(o.got===o.n) cb(o.res); },
    function(e){ if(LQ[name]!==o) return; if(!o.res[i]){ o.got++; o.res[i] = {docs:[]}; } if(err) err(e); else if(o.got===o.n) cb(o.res); })); } catch(x){ if(!o.res[i]){ o.got++; o.res[i] = {docs:[]}; } } });
  if(o.got===o.n) cb(o.res);
  return true; }
function lqOff(name){ var o = LQ[name]; if(!o) return; o.un.forEach(function(f){ try { f(); } catch(x){} }); delete LQ[name]; }
function lqStopAll(){ Object.keys(LQ).forEach(lqOff); DC.live = false; }
function dcLive(){ if(!dcPage) return; var f = $("dcFeed"); if(f && f.scrollTop > 40){ DC.pend = true; return; } DC.pend = false; renderDc(); }
document.addEventListener("scroll", function(e){ if(DC.pend && dcPage && e.target && e.target.id==="dcFeed" && e.target.scrollTop <= 40){ DC.pend = false; renderDc(); } }, true);
function dcLoad(force){
  if(!fbDb || !acct.user){ renderDc(); return; }
  DC.live = true; var fr = FR.friends.filter(function(f){ return f.uid; }), on = {}, ch = false;
  if(force) Object.keys(LQ).forEach(function(n){ if(n.indexOf("dcf:")===0) lqOff(n); });
  fr.forEach(function(f){ var n = "dcf:"+f.uid; on[n] = 1; if(LQ[n]) return; ch = true; lqOn(n, "1", [recCol(f.uid).orderBy("at", "desc").limit(150)], dcMerge); });
  Object.keys(LQ).forEach(function(n){ if(n.indexOf("dcf:")===0 && !on[n]){ lqOff(n); ch = true; } });
  if(ch && !DC.at){ DC.busy = true; DC.err = ""; renderDc(); }
  if(ch) dcMerge();
}
// Beiträge aller Freunde zusammenführen, sobald jeder Freund einmal geantwortet hat
function dcMerge(){
  var fr = FR.friends.filter(function(f){ return f.uid; });
  if(fr.some(function(f){ var o = LQ["dcf:"+f.uid]; return !o || o.got < o.n; })) return;
  DC.items = [].concat.apply([], fr.map(function(f){ return LQ["dcf:"+f.uid].res[0].docs.map(function(d){ var v = d.data(); v.key = f.uid+"/"+d.id; v.fname = FRNAMES[f.uid] || f.name || v.name || ""; return v; }).filter(function(v){ return !recFromMyTrip(v); }); }));
  DC.byKey = {}; DC.items.concat(PUB.items, ABP.items).forEach(function(r){ if(!DC.byKey[r.key]) DC.byKey[r.key] = r; }); DC.at = Date.now(); DC.busy = false; dcLive();
  if(SUG.tab==="fr" && $("catPop") && !$("catPop").hidden && $("catPop").querySelector(".sug-card")) renderSug();
  if(sel) renderCard(); if(jp && !jp.view && !$("jPop").hidden && !(document.activeElement && /^(cmIn|nText)$/.test(document.activeElement.id))) renderJPop();
}
/* Öffentliche Empfehlungen laden: rund um die Reise über Geohash-Zellen (9 Abfragen), sonst die neuesten */
/* PUB.lim: „Inspiration“ lädt die neuesten 100, kurz vor dem Ende des Feeds je 100 weitere (dcNachladen, Ferdinand 24.12.2026: 200+ Yovamo-Empfehlungen zum Durchscrollen) */
var PUB = {items:[], key:"", busy:false, err:"", at:0, lim:100}, PUBHIDE = null;
function pubHidden(){ if(!PUBHIDE){ try { PUBHIDE = JSON.parse(lsGet("rp-pubhide") || "{}") || {}; } catch(e){ PUBHIDE = {}; } } return PUBHIDE; }
function pubCells(C){ var out = {}; [-1, 0, 1].forEach(function(dy){ [-1, 0, 1].forEach(function(dx){ out[geohash(C.la + dy*0.176, C.lo + dx*0.352, 4)] = 1; }); }); return Object.keys(out); }
function pubLoad(force){
  if(!fbDb || !acct.user) return; var tg = dcTgt(), C = tg && !tg.wide && tg.C, here = !!C, key = here ? pubCells(C).join(",") : "neu";
  if(!here) key = "neu:"+PUB.lim;
  if(force) lqOff("pub"); if(LQ.pub && LQ.pub.key===key) return;
  PUB.key = key; PUB.busy = true; PUB.err = ""; var me = acct.user.uid;
  var qs = here ? pubCells(C).map(function(c){ return pubCol().where("gh", ">=", c).where("gh", "<", c+"~").limit(80); }) : [pubCol().orderBy("at", "desc").limit(PUB.lim)];
  lqOn("pub", key, qs, function(res){
    if(PUB.key!==key) return; var seen = {}, out = [];
    res.forEach(function(q){ q.docs.forEach(function(d){ var v = d.data(); if(!v || !v.by || v.by===me || seen[d.id]) return; seen[d.id] = 1;
      v.pid = d.id; v.key = v.by+"/"+d.id.slice(v.by.length + 1); v.fname = v.name || ""; v.pub = 1; v.cm = v.cm || []; if(!recFromMyTrip(v)) out.push(v); }); });
    PUB.items = out; PUB.at = Date.now(); PUB.busy = false; PUB.err = ""; out.forEach(function(r){ DC.byKey[r.key] = DC.byKey[r.key] && !DC.byKey[r.key].pub ? DC.byKey[r.key] : r; }); dcLive();
  }, function(e){ if(PUB.key!==key) return; PUB.busy = false; PUB.err = "Öffentliche Empfehlungen konnten nicht geladen werden"+(e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : "")+"."; dcLive(); });
}
/* Abos in Entdecken: öffentliche Beiträge (pub) der abonnierten Creator, mit denen man nicht befreundet ist */
var ABP = {items:[], key:"", busy:false, err:"", at:0};
function abpLoad(force){
  if(!fbDb || !acct.user) return; var us = aboCreators().slice().sort(), key = us.join(",");
  if(!us.length){ lqOff("abp"); ABP.items = []; ABP.key = key; ABP.busy = false; return; }
  if(force) lqOff("abp"); if(LQ.abp && LQ.abp.key===key) return;
  ABP.key = key; ABP.busy = true; ABP.err = ""; var parts = []; for(var i = 0; i < us.length; i += 30) parts.push(us.slice(i, i + 30));
  lqOn("abp", key, parts.map(function(p){ return pubCol().where("by", "in", p).limit(150); }), function(res){
    if(ABP.key!==key) return; var out = [];
    res.forEach(function(q){ q.docs.forEach(function(d){ var v = d.data(); if(!v || !v.by) return; v.pid = d.id; v.key = v.by+"/"+d.id.slice(v.by.length + 1); v.fname = FRNAMES[v.by] || v.name || ""; v.pub = 1; v.cm = v.cm || []; if(!recFromMyTrip(v)) out.push(v); }); });
    ABP.items = out; ABP.at = Date.now(); ABP.busy = false; ABP.err = ""; out.forEach(function(r){ DC.byKey[r.key] = DC.byKey[r.key] && !DC.byKey[r.key].pub ? DC.byKey[r.key] : r; }); dcLive();
  }, function(e){ if(ABP.key!==key) return; ABP.busy = false; ABP.err = "Abos konnten nicht geladen werden"+(e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : "")+"."; dcLive(); });
}
// Wessen Beitrag? (Schlüssel beginnt mit der Konto-ID) – nicht abonnierte Freunde erscheinen in Entdecken nirgends
function dcBy(r){ return r.by || String(r.key||"").split("/")[0]; }
function dcShowFriend(r){ var u = dcBy(r); return !isBlocked(u) && (!isFriendU(u) || aboOn(u)); }   // Blockierte nie (Apple 1.2)
var DCREP = ["Unangemessen oder beleidigend", "Werbung oder Spam", "Falscher Ort oder falsche Angaben", "Persönliche Daten anderer"];
function dcReport(k){
  var r = DC.byKey[k]; if(!r || !r.pub) return;
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Beitrag melden\"><div class=\"pop-head\"><h4>Beitrag melden</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">„"+esc(r.n)+"“ von "+esc(atn(r.fname||"?"))+". Was stimmt nicht? Der Beitrag wird für dich sofort ausgeblendet und geprüft.</p><div class=\"pop-list\">"+
    DCREP.map(function(x, i){ return "<button type=\"button\" data-act=\"dcrepgo\" data-k=\""+esc(k)+"\" data-i=\""+i+"\">"+esc(x)+"</button>"; }).join("")+"</div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function dcReportGo(k, i){
  var r = DC.byKey[k]; closeCatPop(); if(!r || !r.pub || !fbDb || !acct.user) return; var me = acct.user.uid;
  pubHidden()[r.pid] = Date.now(); lsSet("rp-pubhide", JSON.stringify(PUBHIDE)); renderDc();
  fbDb.collection("reports").doc(me+"_"+r.pid).set({by:me, target:r.pid, owner:r.by, reason:DCREP[i] || "Sonstiges", n:String(r.n||"").slice(0, 80), at:Date.now()})
    .then(function(){ toast("Danke – gemeldet. Der Beitrag ist für dich ausgeblendet.", false); }, function(){ toast("Ausgeblendet. Die Meldung konnte nicht gesendet werden.", false); });
}
function tripCenter(t){
  t = t || T(); if(!t) return null;
  // mehrere Ziele (Roadtrip): nicht der Durchschnitt (läge irgendwo dazwischen), sondern das aktuelle – vorher das erste, danach das letzte
  if(!t.ziel && zMulti(t)){ var tk = todayKeySafe(), zs = (t.orte||[]).filter(function(o){ return o && o.from && hasLoc(o); }).sort(function(a, b){ return a.from.localeCompare(b.from); });
    var zo = zs.filter(function(o){ return o.from <= tk && (!o.to || tk <= o.to); }).pop() || (tk && tk > (t.end||"") ? zs[zs.length-1] : zs[0]); if(zo) return {la:zo.la, lo:zo.lo}; } var pts = (t.hotels||[]).filter(hasLoc).concat((t.orte||[]).filter(hasLoc));
  if(!pts.length) pts = Object.keys(t.places).map(function(k){ return t.places[k]; }).filter(function(p){ return p && hasLoc(p); });
  if(!pts.length) return null;
  return {la: pts.reduce(function(a, p){ return a + p.la; }, 0)/pts.length, lo: pts.reduce(function(a, p){ return a + p.lo; }, 0)/pts.length};
}
function dcInT(t, r){ return !!t && Object.keys(t.places).some(function(id){ var p = t.places[id]; return p && hasLoc(p) && dist(p, r) < 120 && (p.n||"").toLowerCase().slice(0, 6)===(r.n||"").toLowerCase().slice(0, 6); }); }
function dcInTrip(r){ return dcInT(T(), r); }
/* Auswahl in Entdecken: Reise oder Ziel (Vorschläge in deren Gebiet) oder „Inspiration“ (ortsunabhängig, dcScope = "all") */
function dcTgt(){
  if(dcScope==="all") return null;
  var id = dcScope==="here" ? S.cur : dcScope, t = S.trips[id];
  if(!t || t.arch){ id = S.cur; t = S.trips[id]; dcScope = "here"; }
  if(!t || (!t.ziel && noTrip())) return null;
  var o = t.ziel && (t.orte||[])[0], C = t.ziel ? (o ? (o.bb ? {la:(o.bb[1]+o.bb[3])/2, lo:(o.bb[0]+o.bb[2])/2} : {la:o.la, lo:o.lo}) : null) : tripCenter(t);
  return {id:id, t:t, z:!!t.ziel, C:C && hasLoc(C) ? C : null, wide:!!t.ziel && ((t.orte||[]).length > 1 || (o && zSize(o) > 60000))};
}
function dcHas(r, tg){ var q = {n:r.n, la:+r.la, lo:+r.lo}; if(!tg) return !!zFind(q) || dcInTrip(q); if(tg.z) return Object.keys(tg.t.places).some(function(k){ return samePl(tg.t.places[k], q); }); return dcInT(tg.t, q); }
function dcTgtName(tg){ return tg ? tg.t.name || (tg.z ? "Ziel" : "Reise") : "Inspiration"; }
function dcQ(r){ r = evLocQ(r); return {n:r.n, c:r.c, la:+r.la, lo:+r.lo, addr:r.addr||"", note:"Empfehlung von @"+(r.fname||"Freund")+(r.note ? ": "+r.note.slice(0, 200) : ""), rec:{by:r.by||"", name:r.fname||""}}; }
// Vorschlag übernehmen: in die Wunschliste der gewählten Reise oder ins gewählte Ziel; bei „Inspiration“ merken (passendes oder neues Ziel)
function dcTake(key){
  var r = DC.byKey[key]; if(!r || !r.la) return; var tg = dcTgt();
  if(dcHas(r, tg)){ dcUntake(r, tg); return; }
  if(tg && tg.z){ var a = zielAdd(tg.id, dcQ(r)); if(!a) return; save(); zLast = {zid:tg.id, pid:a.id}; zToast("„"+r.n+"“ übernommen in „"+dcTgtName(tg)+"“", zLast); spotAdd(r); }
  else if(tg){ if(isViewerOf(tg.id)){ toast("Diese Reise kannst du nur ansehen.", false); return; } dcAdd(key, null, tg.id); }
  else { merken(dcQ(r)); spotAdd(r); }
  dcReelRefresh(key);
}
// erneutes Tippen nimmt den Vorschlag wieder heraus – aber nur, solange er nur auf der Wunschliste bzw. im Ziel liegt
function dcUntake(r, tg){
  var q = {n:r.n, la:+r.la, lo:+r.lo}, t = null, pid = "";
  var inT = function(t0){ return Object.keys(t0.places).filter(function(id){ var p = t0.places[id]; return p && hasLoc(p) && dist(p, q) < 120 && (p.n||"").toLowerCase().slice(0, 6)===(q.n||"").toLowerCase().slice(0, 6); })[0] || ""; };
  if(tg){ t = tg.t; pid = tg.z ? Object.keys(t.places).filter(function(k){ return samePl(t.places[k], q); })[0] || "" : inT(t); }
  else { var f = zFind(q); if(f){ t = S.trips[f.zid]; pid = f.pid; } else if(dcInTrip(q)){ t = T(); pid = inT(t); } }
  if(!t || !pid) return;
  if(!t.ziel){
    if(isViewerOf(t.id)){ toast("Diese Reise kannst du nur ansehen.", false); return; }
    var busy = (t.done||{})[pid] || Object.keys(t.order||{}).some(function(k){ return (t.order[k]||[]).indexOf(pid) > -1; }) || Object.keys(t.places).some(function(k){ return t.places[k] && t.places[k].of===pid; });
    if(busy){ toast("„"+r.n+"“ ist schon eingeplant oder besucht – entfernen kannst du ihn in der Reise.", false); return; }
  }
  if(t.id===S.cur) undoSnap = snapshot();
  delete t.places[pid]; save(); spotUnadd(r);
  if(t.id===S.cur){ dirty(); renderSheet(); scheduleOverlay(); }
  toast("„"+r.n+"“ wieder entfernt aus „"+(t.name||"Reise")+"“", t.id===S.cur);
  dcReelRefresh(r.key);
}
/* Likes und Übernahmen je Ort (über alle Empfehlungen desselben Orts): spots/{id} mit Zählern, je Konto ein Merker in likes/{uid} bzw. adds/{uid}.
   Die Kennung ist ein Hash aus Gebiet und Name – sie verrät weder Ort noch Empfehlende. */
var SPOT = {}, MYLK = null;
function hash53(s){ var h1 = 0xdeadbeef, h2 = 0x41c6ce57; for(var i = 0; i < s.length; i++){ var c = s.charCodeAt(i); h1 = Math.imul(h1 ^ c, 2654435761); h2 = Math.imul(h2 ^ c, 1597334677); }
  h1 = Math.imul(h1 ^ (h1>>>16), 2246822507) ^ Math.imul(h2 ^ (h2>>>13), 3266489909); h2 = Math.imul(h2 ^ (h2>>>16), 2246822507) ^ Math.imul(h1 ^ (h1>>>13), 3266489909);
  return (4294967296*(2097151 & h2) + (h1>>>0)).toString(36); }
function spotId(r){ return "s"+hash53(geohash(+r.la, +r.lo, 6)+"|"+zKey(r.n)); }
function myLikes(){ if(!MYLK){ try { MYLK = JSON.parse(lsGet("rp-likes") || "{}") || {}; } catch(e){ MYLK = {}; } } return MYLK; }
function setMyLike(id, on){ var m = myLikes(); if(on) m[id] = 1; else delete m[id]; lsSet("rp-likes", JSON.stringify(m)); }
function spotOf(r){ var id = (r.demo ? "d" : "")+spotId(r); return SPOT[id] || (SPOT[id] = r.demo ? {id:id, likes:r.dl||0, adds:r.da||0, me:false, meAdd:false, at:Date.now(), demo:1} : {id:id, likes:null, adds:null, me:!!myLikes()[id], meAdd:false, at:0}); }
function spotRef(id){ return fbDb.collection("spots").doc(id); }
function spotLoad(r){
  if(!fbDb || !acct.user || !r || !r.la || r.demo) return; var s = spotOf(r);
  if(s.busy || s.load || Date.now() - s.at < 90000) return; s.load = true; var me = acct.user.uid, ref = spotRef(s.id);
  Promise.all([ref.get(), ref.collection("likes").doc(me).get(), ref.collection("adds").doc(me).get()]).then(function(a){
    s.load = false; s.at = Date.now(); if(s.busy) return; var d = a[0] && a[0].exists ? a[0].data() || {} : {};
    s.likes = +d.likes || 0; s.adds = +d.adds || 0; s.me = !!(a[1] && a[1].exists); s.meAdd = !!(a[2] && a[2].exists); setMyLike(s.id, s.me); dcReelRefresh(r.key);
  }, function(){ s.load = false; s.at = Date.now(); });
}
function spotErr(e){ return e && e.code==="permission-denied" ? " (Regeln noch nicht aktiv?)" : ""; }
function spotLike(r){
  if(!r || !r.la) return; var s = spotOf(r);
  if(s.demo){ s.me = !s.me; s.likes += s.me ? 1 : -1; dcReelRefresh(r.key); return; }
  if(!fbDb || !acct.user){ toast("Melde dich an, um Vorschläge zu liken.", false); return; }
  if(s.busy) return;
  var on = !s.me, me = acct.user.uid, FV = window.firebase.firestore.FieldValue, ref = spotRef(s.id), b = fbDb.batch();
  s.me = on; s.likes = Math.max(0, (s.likes||0) + (on ? 1 : -1)); s.busy = true; setMyLike(s.id, on); dcReelRefresh(r.key);
  if(on) b.set(ref.collection("likes").doc(me), {at:Date.now()}); else b.delete(ref.collection("likes").doc(me));
  b.set(ref, {likes:FV.increment(on ? 1 : -1)}, {merge:true});
  b.commit().then(function(){ s.busy = false; }, function(e){ s.busy = false; s.me = !on; s.likes = Math.max(0, s.likes + (on ? -1 : 1)); setMyLike(s.id, !on); dcReelRefresh(r.key); toast("Like konnte nicht gespeichert werden"+spotErr(e)+".", false); });
}
function spotUnadd(r){
  if(!r || !r.la) return; var s = spotOf(r); if(!s.meAdd) return; s.meAdd = false; s.adds = Math.max(0, (s.adds||0) - 1);
  if(s.demo || !fbDb || !acct.user) return;
  var me = acct.user.uid, FV = window.firebase.firestore.FieldValue, ref = spotRef(s.id), b = fbDb.batch();
  b.delete(ref.collection("adds").doc(me)); b.set(ref, {adds:FV.increment(-1)}, {merge:true});
  b.commit().then(function(){}, function(){ s.meAdd = true; s.adds++; dcReelRefresh(r.key); });
}
// Übernahme zählen: je Konto und Ort einmal
function spotAdd(r){
  if(!r || !r.la) return; var s = spotOf(r); if(s.meAdd) return;
  if(s.demo){ s.meAdd = true; s.adds++; return; } if(!fbDb || !acct.user) return;
  var me = acct.user.uid, FV = window.firebase.firestore.FieldValue, ref = spotRef(s.id), b = fbDb.batch();
  s.meAdd = true; s.adds = (s.adds||0) + 1;
  b.set(ref.collection("adds").doc(me), {at:Date.now()}); b.set(ref, {adds:FV.increment(1)}, {merge:true});
  b.commit().then(function(){}, function(){ s.adds = Math.max(0, s.adds - 1); dcReelRefresh(r.key); });
}
/* Bewertungen: Skala als Punkte (Outstanding 7 … Bad 1), Durchschnitt als nächstliegende Stufe */
function dcRevs(r){ return [r].concat(r.also||[]); }
function dcAvg(r){ var v = dcRevs(r).filter(function(x){ return rateRank(x.rating) < 99; }); if(!v.length) return null;
  var a = v.reduce(function(s, x){ return s + 8 - rateRank(x.rating); }, 0)/v.length; return {avg:a, n:v.length, R:RATES[Math.max(0, Math.min(6, 7 - Math.round(a)))]}; }
function dcCmN(r){ return dcRevs(r).reduce(function(s, x){ return s + (x.note ? 1 : 0) + (x.cm||[]).length; }, 0); }
/* Beispiel-Vorschläge zum Ausprobieren von Entdecken: nur lokal, deutlich als „Beispiel“ markiert, nichts davon geht an den Server */
var DCDEMO = null;
function dcDemoOn(){ return lsGet("rp-dcdemo")!=="0"; }
// Titel im Beispielfoto: höchstens 2 Zeilen à ~15 Zeichen, danach „…“ – das Foto wird am iPhone links/rechts beschnitten
function dcDemoLines(t){
  var w = String(t).split(/\s+/), L = [""];
  w.forEach(function(x){ var c = L[L.length-1]; if(!c || (c+" "+x).length <= 15) L[L.length-1] = c ? c+" "+x : x; else L.push(x); });
  if(L.length > 2){ L = L.slice(0, 2); L[1] = L[1].replace(/\s*\S*$/, function(m){ return (L[1].length + 2 > 15 ? "" : m); })+" …"; }
  return L.map(function(l){ return l.length > 17 ? l.slice(0, 16)+"…" : l; });
}
function dcDemoPh(t, a, b){ return "data:image/svg+xml;charset=utf-8,"+encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='540' height='960'><defs><linearGradient id='g' x1='0' y1='0' x2='1' y2='1'><stop offset='0' stop-color='"+a+"'/><stop offset='1' stop-color='"+b+"'/></linearGradient></defs><rect width='540' height='960' fill='url(#g)'/>"+dcDemoLines(t).map(function(l, i, L){ return "<text x='270' y='"+(430 - (L.length - 1)*24 + i*48)+"' font-family='-apple-system,Helvetica,sans-serif' font-size='38' font-weight='700' fill='rgba(255,255,255,.9)' text-anchor='middle'>"+l+"</text>"; }).join("")+"<text x='270' y='500' font-family='-apple-system,Helvetica,sans-serif' font-size='26' fill='rgba(255,255,255,.7)' text-anchor='middle'>Beispielfoto</text></svg>"); }
function dcDemo(){
  if(DCDEMO) return DCDEMO;
  var now = Date.now(), D = 86400000, P = [
    // [Name, Kategorie, la, lo, Adresse, Farben, Fotos, Likes, Übernahmen, [[Person, Bewertung, Notiz, öffentlich, Kommentare]]]
    ["Joe's Pizza", "essen", 40.7306, -74.0021, "Carmine St 7", ["#E8853A", "#8a2be2"], 2, 128, 41, [["Hannah", 2, "Der beste Slice in Manhattan – nicht anstehen lassen, geht schnell.", 1, [["Tom", "Plain Cheese reicht völlig!"]]], ["Tom", 1, "Kultstatus zu Recht.", 0], ["Mira", 3, "Gut, aber überlaufen.", 1]]],
    ["The High Line", "sight", 40.7480, -74.0048, "Gansevoort St bis 34th St", ["#5E9970", "#2E9E9A"], 3, 342, 97, [["Mira", 1, "Am besten früh morgens oder zum Sonnenuntergang.", 1], ["Jonas", 6, "Schön, am Wochenende sehr voll.", 1, [["Hannah", "Unten am Chelsea Market weiter."]]]]],
    ["Russ & Daughters Café", "essen", 40.7197, -73.9881, "Orchard St 127", ["#007AFF", "#00c6ff"], 1, 87, 23, [["Tom", 2, "Bagel mit Lachs – unbedingt.", 0], ["Hannah", 6, "", 1]]],
    ["Brooklyn Bridge Walk", "sight", 40.7061, -73.9969, "Brooklyn Bridge", ["#6b7785", "#1c1c1e"], 2, 410, 156, [["Jonas", 1, "Von Brooklyn nach Manhattan laufen – dann hat man die Skyline vor sich.", 1]]],
    ["Smorgasburg", "essen", 40.7215, -73.9620, "Williamsburg, East River", ["#FF3B30", "#E8853A"], 0, 64, 12, [["Mira", 6, "Nur samstags. Hungrig hingehen!", 1], ["Tom", 4, "Teuer für Streetfood.", 1]]],
    ["Overrated Rooftop Bar", "bar", 40.7580, -73.9855, "Times Square", ["#8a2be2", "#FF3B30"], 0, 9, 2, [["Hannah", 7, "Teuer, laut, Aussicht okay.", 1], ["Jonas", 8, "Nicht empfehlenswert.", 0]]],
    ["Time Out Market Lisboa", "essen", 38.7069, -9.1459, "Av. 24 de Julho 49", ["#C9A227", "#E8853A"], 2, 201, 66, [["Jonas", 2, "Viele kleine Stände, ideal zum Probieren.", 1]]],
    ["Miradouro da Senhora do Monte", "sight", 38.7192, -9.1328, "Graça, Lissabon", ["#2E9E9A", "#007AFF"], 1, 155, 48, [["Mira", 1, "Schönster Blick über Lissabon.", 1, [["Jonas", "Zum Sonnenuntergang!"]]], ["Hannah", 6, "", 1]]],
    ["Fushimi Inari", "sight", 34.9671, 135.7727, "Kyoto, Japan", ["#FF3B30", "#C9A227"], 2, 512, 203, [["Tom", 1, "Ganz nach oben laufen – oben ist es leer.", 1]]],
    ["Trastevere Abendspaziergang", "sight", 41.8897, 12.4707, "Rom, Italien", ["#E8853A", "#5E9970"], 1, 230, 71, [["Hannah", 2, "Abends durch die Gassen, danach Supplì.", 1]]],
    ["Café Sacher", "cafe", 48.2038, 16.3693, "Philharmoniker Str. 4, Wien", ["#8B4513", "#C9A227"], 0, 98, 19, [["Jonas", 4, "Torte gut, Wartezeit lang.", 1], ["Mira", 3, "", 1]]],
    ["Tegallalang Reisterrassen", "sight", -8.4335, 115.2790, "Bali, Indonesien", ["#5E9970", "#C9A227"], 2, 377, 140, [["Mira", 1, "Früh hin, bevor die Busse kommen.", 1]]]
  ];
  var out = [];
  P.forEach(function(p, i){
    var ph = []; for(var j = 0; j < p[6]; j++) ph.push(dcDemoPh(p[0].replace(/[&'<>]/g, " ")+(p[6] > 1 ? " · "+(j+1) : ""), p[5][j % 2], p[5][(j+1) % 2]));
    p[9].forEach(function(v, k){
      var by = "demo_"+v[0].toLowerCase(), cm = (v[4]||[]).map(function(c){ return {name:"Beispiel_"+c[0], text:c[1], at:now}; });
      out.push({key:by+"/d"+i, by:by, fname:"Beispiel_"+v[0], n:p[0], c:p[1], la:p[2], lo:p[3], addr:p[4], rating:v[1], hl:v[1]===1 && k===0, note:v[2], cm:cm, trip:"Beispiel", photos:k===0 ? ph : [], video:k===0 && i===3 ? "beispiel/video-1.mp4" : "", at:now - (i*3 + k)*D, pub:v[3] ? 1 : 0, demo:1, dl:p[7], da:p[8]});
    });
  });
  return (DCDEMO = out);
}
/* Entdecken nach Kategorien filtern (Mehrfachauswahl, leer = alle); kombinierbar mit Reise/Ziel/Inspiration und Alle/Freunde */
function dcCatLoad(){ var o = {}; (lsGet("rp-dccat") || "").split(",").forEach(function(k){ if(CATNAME[k]) o[k] = 1; }); return o; }
function dcCatSel(){ return CATS.map(function(c){ return c[0]; }).filter(function(k){ return dcCat[k]; }); }
function dcCatOk(c){ var s = dcCatSel(); return !s.length || !!dcCat[CATNAME[c] ? c : "sight"]; }
function dcCatSet(k){ if(!k) dcCat = {}; else if(dcCat[k]) delete dcCat[k]; else dcCat[k] = 1; lsSet("rp-dccat", dcCatSel().join(",")); }
function dcCatMenu(){
  var sel = dcCatSel(), all = dcList(true), cc = {}; all.forEach(function(r){ var k = CATNAME[r.c] ? r.c : "sight"; cc[k] = (cc[k]||0) + 1; });
  var row = function(v, ico, n, cnt, on){ return "<button type=\"button\" class=\"fg-keep\" role=\"menuitemcheckbox\" data-act=\"dccat\" data-v=\""+v+"\" aria-checked=\""+on+"\"><span class=\"ai\">"+ico+"</span><span class=\"cm-t\"><b>"+esc(n)+"</b></span><small class=\"ls-n\">"+cnt+"</small>"+(on ? "<b class=\"ck\">✓</b>" : "")+"</button>"; };
  return "<div class=\"vp-h\">Kategorien</div>"+row("", ic("filter"), "Alle Kategorien", all.length, !sel.length)+
    CATS.filter(function(c){ return cc[c[0]] || dcCat[c[0]]; }).map(function(c){ return row(c[0], "<span style=\"display:grid;color:"+catCol(c[0])+"\">"+icon(c[0])+"</span>", c[1], cc[c[0]]||0, !!dcCat[c[0]]); }).join("");
}
function dcList(allCats){
  var tg = dcTgt(), hid = pubHidden(), list = dcSrc==="abos" ? ABP.items.filter(function(r){ return !hid[r.pid] && !isFriendU(r.by) && !isBlocked(r.by); }) : DC.items.filter(dcShowFriend);
  if(dcSrc==="all") PUB.items.forEach(function(r){ if(!hid[r.pid] && dcShowFriend(r) && !list.some(function(x){ return x.key===r.key; })) list.push(r); });
  // lokale Beispiele nur, solange keine Demo-Konten (pub.demo) oder offiziellen Yovamo-Empfehlungen (pub.off) geladen sind – sonst stünde dasselbe doppelt da
  if(dcDemoOn() && !PUB.items.concat(ABP.items).some(function(r){ return r.demo || r.off; })) dcDemo().forEach(function(r){ DC.byKey[r.key] = r; if(dcSrc==="all" || (dcSrc==="friends" && !r.pub)) list.push(r); });
  if(tg && tg.z) list = list.filter(function(r){ return r.la && zielHas(tg.t, {la:+r.la, lo:+r.lo}); });
  else if(tg && tg.C) list = list.filter(function(r){ return r.la && dist(tg.C, r) < 40000; });
  if(!allCats) list = list.filter(function(r){ return dcCatOk(r.c); });
  list.sort(function(a, b){ var ra = a.hl ? 0 : (a.rating ? rateRank(a.rating) : 99), rb = b.hl ? 0 : (b.rating ? rateRank(b.rating) : 99); return ra - rb || (b.at||0) - (a.at||0); });
  // derselbe Ort von mehreren: ein Vorschlag, „auch empfohlen von …“
  var kept = []; list.forEach(function(r){ var k = r.la ? kept.filter(function(x){ return x.la && samePl(x, r); })[0] : null; if(k){ if(k.by!==r.by && !k.also.some(function(a){ return a.by===r.by; })) k.also.push(r); } else { r.also = []; kept.push(r); } });
  return kept;
}
var DCSIG = "", DCL = [], DCI = 0;
/* Vollbild im Entdecken (Punkt 7, Ferdinand 09.12.2026): Knopf oben rechts auf dem Foto. Im Vollbild verschwinden Griff, Stories und Leiste unten,
   Foto und Aktionen bleiben; man scrollt weiter durch die Beiträge. Verlassen nur über denselben Knopf (kein Wischen), zurück an denselben Beitrag.
   20.12.2026 (Ferdinand): Symbol = zwei diagonale Pfeile (nach oben links / unten rechts, wie SF Symbol arrow.up.left.and.arrow.down.right im iPhone), im Vollbild ein größeres × (44 px) zum Schließen;
   ein Tipp auf den Beitrag im kleinen Modus öffnet das Vollbild (data-act="dcfsin" an .dc-rc, Knöpfe darin gehen vor). */
var DCFSB = "<button type=\"button\" class=\"dc-fs\" data-act=\"dcfs\" aria-label=\"Vollbild\"><svg class=\"fs-in\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M8.5 3.5h-5v5M3.5 3.5L9 9M11.5 16.5h5v-5M16.5 16.5L11 11\"/></svg><svg class=\"fs-out\" viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M5 5l10 10M15 5L5 15\"/></svg></button>";
function dcFs(on, now){
  var f = $("dcFeed"), b = document.body; if(!!on===b.classList.contains("dcfull")) return;
  var i = DCI, y0 = f ? f.getBoundingClientRect().top : 0;
  b.classList.toggle("dcfull", !!on);
  [].forEach.call(document.querySelectorAll("#dcView .dc-fs"), function(x){ x.setAttribute("aria-label", on ? "Vollbild schließen" : "Vollbild"); });
  if(!f) return;
  f.scrollTop = i * f.clientHeight; DCI = i;   // derselbe Beitrag bleibt stehen
  dcVidPlace();
  var d = y0 - f.getBoundingClientRect().top;
  if(now || !d || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  // Feed gleitet von seiner alten Lage an die neue (nur transform, BEWEGUNG.md Block 1 Nr. 5)
  f.style.transition = "none"; f.style.transform = "translate3d(0,"+d+"px,0)"; void f.offsetWidth;
  f.style.transition = "transform .35s cubic-bezier(.32,.72,0,1)"; f.style.transform = "";
  setTimeout(function(){ f.style.transition = ""; }, 400);
}
function dcCnt(n){ return n==null ? "" : n >= 10000 ? Math.round(n/1000)+"k" : n >= 1000 ? (n/1000).toFixed(1).replace(".", ",")+"k" : String(n); }
function dcSideHTML(r){
  var s = spotOf(r), k = esc(r.key), tg = dcTgt(), has = dcHas(r, tg), nr = dcRevs(r).length, cmn = dcCmN(r);
  return "<button type=\"button\" class=\"dc-sb dc-like"+(s.me ? " on" : "")+"\" data-act=\"dclike\" data-k=\""+k+"\" aria-pressed=\""+s.me+"\" aria-label=\"Gefällt mir\">"+ic("like", "", s.me ? "currentColor" : "none")+"<span>"+dcCnt(s.likes)+"</span></button>"+
    "<button type=\"button\" class=\"dc-sb dc-take"+(has ? " on" : "")+"\" data-act=\"dctake\" data-k=\""+k+"\" aria-label=\""+(has ? "Übernommen – tippen zum Entfernen" : esc(tg ? "Merken in „"+dcTgtName(tg)+"“" : "Merken – passendes oder neues Ziel"))+"\" title=\""+(s.adds ? s.adds+"× gemerkt" : "Merken")+"\">"+ic("save", "", has ? "currentColor" : "none")+"<span>"+dcCnt(s.adds)+"</span></button>"+
    "<button type=\"button\" class=\"dc-sb\" data-act=\"dcrate\" data-k=\""+k+"\" aria-label=\"Bewertungen und Kommentare\">"+ic("comment")+"<span>"+(nr + cmn > 1 || cmn ? dcCnt(Math.max(nr, cmn)) : "")+"</span></button>"+
    "<button type=\"button\" class=\"dc-sb\" data-act=\"dcmore\" data-k=\""+k+"\" aria-label=\"Mehr\">"+ic("more")+"</button>";
}
function dcInfoHTML(r){
  /* „Nur Schrift“ (Ferdinand 20.12.2026, Entwurf 1, IMG_3569: Kapseln und Kästchen auf dem Foto gefielen nicht): großer Ortsname,
     eine Zeile Bewertung · Art · Adresse, Zitat, Person klein darunter (mit „Beispielkonto“ als Text), Foto-Nachweis leise. Keine Flächen hinter Text. */
  var tg = dcTgt(), A = dcAvg(r), RR = RATES.filter(function(x){ return x[0]===r.rating; })[0], dd = tg && tg.C && r.la ? dist(tg.C, r) : null;
  var sub = [CATNAME[r.c], r.addr, dd!=null && dd > 2000 && !tg.z ? fmtDist(dd)+" vom Reiseziel" : ""].filter(Boolean).join(" · ");
  var wer = r.off ? [r.trip].filter(Boolean).join("") : [r.pub ? "öffentlich" : "Freund", r.demo ? "" : r.trip, r.at ? new Date(r.at).toLocaleDateString("de-DE", {month:"short", year:"numeric"}) : ""].filter(Boolean).join(" · ");
  return "<div class=\"dc-name\"><b>"+esc(r.n)+"</b></div>"+
    "<div class=\"dc-l2\">"+(A ? "<button type=\"button\" class=\"dc-avg\" data-act=\"dcrate\" data-k=\""+esc(r.key)+"\" aria-label=\"Bewertung "+A.R[1]+(A.n > 1 ? ", "+A.n+" Bewertungen" : "")+"\"><i>"+A.R[1]+"</i>"+(A.n > 1 ? "<small>("+A.n+")</small>" : "")+"</button>" : RR ? "<i class=\"dc-rt\">"+RR[1]+"</i>" : "")+
    (sub ? "<small class=\"dc-sub\">"+esc(sub)+"</small>" : "")+"</div>"+
    dcTxtHTML(r)+
    "<div class=\"dc-who\""+pfoA(r.by)+"><span class=\"dc-av\">"+esc(((r.fname||"?")[0]||"?").toUpperCase())+"</span><b>"+esc(atn(r.fname||"Freund"))+"</b><small>"+
      (r.off ? "<span class=\"dc-demo dc-off\">Offiziell</span> · " : r.demo ? "<span class=\"dc-demo\">"+(r.pid ? "Beispielkonto" : "Beispiel – nur zum Ausprobieren")+"</span> · " : "")+esc(wer)+(r.hl ? " · <span class=\"dc-hl\" aria-label=\"Highlight\">★</span>" : "")+"</small></div>"+
    dcCrHTML(r);
}
// Urheber und Lizenz der Fotos (Demo-Konten mit Wikimedia-Fotos, Feld cr je Foto; CC BY/BY-SA verlangen die Nennung)
function dcCrHTML(r){ var c = (Array.isArray(r.cr) ? r.cr : []).filter(function(x, i, a){ return x && a.indexOf(x)===i; }); return c.length ? "<small class=\"dc-cr\">"+esc(c.join(" / "))+"</small>" : ""; }
// Text am Vorschlag: eingeklappt bleiben die ersten 2 Zeilen sichtbar, „mehr anzeigen“ klappt auf
var DCX = {};
function dcLong(r){ return !!((r.cm||[]).length || r.also.some(function(a){ return a.note || (a.cm||[]).length; })); }
// eingeklappt: Notiz und „empfehlen das“ in einem Absatz, höchstens 2 Zeilen; aufgeklappt: alles samt Notizen der anderen und Kommentaren
function dcTxtHTML(r){
  var open = !!DCX[r.key], also = r.also.length ? ic("friends", "ii")+" <b>"+(r.also.length+1)+" empfehlen das</b> · auch "+r.also.map(function(a){ return esc(atn(a.fname||"Freund")); }).join(", ") : "";
  var h = "<div class=\"dc-txt\">";
  if(!open) h += (r.note || also) ? "<p class=\"dc-note\">"+(r.note ? "„"+esc(r.note)+"“" : "")+(r.note && also ? "<br>" : "")+(also ? "<span class=\"dc-also\">"+also+"</span>" : "")+"</p>" : "";
  else {
    h += (r.note ? "<p class=\"dc-note\">„"+esc(r.note)+"“</p>" : "")+recCmHTML(r, "dc-cm")+(also ? "<p class=\"dc-also\">"+also+"</p>" : "");
    r.also.forEach(function(a){ var R = RATES.filter(function(x){ return x[0]===a.rating; })[0]; if(!a.note && !(a.cm||[]).length) return;
      h += "<p class=\"dc-cm\"><b>"+esc(atn(a.fname||"Freund"))+"</b>"+(R ? " <i style=\"--rc:"+R[2]+"\">"+R[1]+"</i>" : "")+(a.note ? " „"+esc(a.note)+"“" : "")+"</p>"+recCmHTML(a, "dc-cm"); });
  }
  return h+"</div><button type=\"button\" class=\"dc-more\" data-act=\"dcx\" data-k=\""+esc(r.key)+"\" aria-expanded=\""+open+"\""+(open || dcLong(r) ? "" : " hidden")+">"+(open ? "weniger anzeigen" : "mehr anzeigen")+"</button>";
}
// „mehr anzeigen“ auch dann, wenn der Text auf dem Gerät über 2 Zeilen hinausgeht
function dcClampChk(el){ var n = el && el.querySelector(".dc-info:not(.open) .dc-note"), b = el && el.querySelector(".dc-more"); if(n && b && b.hidden && n.scrollHeight > n.clientHeight + 2) b.hidden = false; }
function dcToggleX(key){ DCX[key] = !DCX[key]; var el = dcReelEl(key); if(el) el.querySelector(".dc-info").classList.toggle("open", !!DCX[key]); dcReelRefresh(key); }
function dcPhHTML(r){ return (r.video ? dcVidHTML(r) : "")+(r.photos||[]).slice(r.video ? -5 : -6).map(function(u, i, a){ return "<img src=\""+imgQ(u)+"\" alt=\"\" decoding=\"async\" draggable=\"false\">"; }).join(""); }
/* Videos im Entdecken (Punkt 8, Ferdinand 09.12.2026): Tippen pausiert/startet, in der Mitte kurz ein dezentes Play-/Pause-Symbol,
   darunter der Ton-Knopf. iOS: nur stumm + playsinline startet von selbst; Ton erst nach Tippen auf den Knopf (Nutzergeste), gilt dann für alle Videos.
   Nur das Video des sichtbaren Beitrags läuft (dcVidSync), alle anderen stehen; weit entfernte Beiträge tragen gar kein Video (dcFill). */
var DCSND = false, DCVP = {};
var DCVI = {play:"<svg viewBox=\"0 0 24 24\" aria-hidden=\"true\"><path d=\"M8 5.5v13l10.5-6.5z\" fill=\"currentColor\"/></svg>",
  pause:"<svg viewBox=\"0 0 24 24\" aria-hidden=\"true\"><path d=\"M7.5 5.5h3v13h-3zM13.5 5.5h3v13h-3z\" fill=\"currentColor\"/></svg>",
  on:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 9.5h3.5L12 5.5v13l-4.5-4H4z\"/><path d=\"M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11\"/></svg>",
  off:"<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 9.5h3.5L12 5.5v13l-4.5-4H4z\"/><path d=\"M16 9.5l5 5M21 9.5l-5 5\"/></svg>"};
function dcVidHTML(r){ return "<div class=\"dc-vid\" data-act=\"dcvtap\"><video src=\""+esc(r.video)+"\" muted playsinline webkit-playsinline loop preload=\"metadata\" disablepictureinpicture></video>"+
  "<span class=\"dc-vsym\" aria-hidden=\"true\"></span><button type=\"button\" class=\"dc-vsnd\" data-act=\"dcvsnd\" aria-label=\""+(DCSND ? "Ton aus" : "Ton an")+"\">"+(DCSND ? DCVI.on : DCVI.off)+"</button></div>"; }
function dcVidSync(){
  var f = $("dcFeed"); if(!f) return; var vis = dcPage && !document.hidden && !!f.getClientRects().length;
  f.querySelectorAll(".dc-reel").forEach(function(el, i){ var w = el.querySelector(".dc-vid"); if(!w) return; var v = w.querySelector("video"), ph = w.parentNode, k = el.getAttribute("data-k");
    var on = vis && i===DCI && Math.round(ph.scrollLeft / Math.max(1, ph.clientWidth))===0 && !DCVP[k];
    v.muted = !DCSND;
    if(on && v.paused){ var p = v.play(); if(p && p.catch) p.catch(function(){}); }
    else if(!on && !v.paused) v.pause(); });
}
// Symbol + Ton-Knopf mittig in der FREIEN Fotofläche (zwischen Oberkante und Text unten), nicht in der Mitte der ganzen Karte – sonst liegt der Knopf auf dem Text
function dcVidPlace(){ var f = $("dcFeed"); if(!f) return; f.querySelectorAll(".dc-vid").forEach(function(w){ var inf = w.closest(".dc-rc").querySelector(".dc-info"), a = w.getBoundingClientRect(); if(!inf || !a.height) return;
  var free = Math.min(a.height, inf.getBoundingClientRect().top - a.top); w.style.setProperty("--vy", Math.max(44, Math.round(free/2 - 22))+"px"); }); }
function dcVidSym(w, kind){ var s = w.querySelector(".dc-vsym"); s.innerHTML = DCVI[kind]; s.classList.remove("show"); void s.offsetWidth; s.classList.add("show"); }
function dcVidTap(w){ var el = w.closest(".dc-reel"), k = el && el.getAttribute("data-k"), v = w.querySelector("video"); if(!k) return;
  if(v.paused){ DCVP[k] = 0; v.muted = !DCSND; var p = v.play(); if(p && p.catch) p.catch(function(){}); dcVidSym(w, "play"); }
  else { DCVP[k] = 1; v.pause(); dcVidSym(w, "pause"); } }
function dcVidSnd(b){ DCSND = !DCSND; var f = $("dcFeed"); if(f) f.querySelectorAll(".dc-vsnd").forEach(function(x){ x.innerHTML = DCSND ? DCVI.on : DCVI.off; x.setAttribute("aria-label", DCSND ? "Ton aus" : "Ton an"); });
  var w = b.closest(".dc-vid"), v = w && w.querySelector("video"); if(v){ v.muted = !DCSND; if(DCSND && v.paused && !DCVP[w.closest(".dc-reel").getAttribute("data-k")]){ var p = v.play(); if(p && p.catch) p.catch(function(){}); } } }
document.addEventListener("visibilitychange", function(){ if(typeof dcVidSync==="function") dcVidSync(); });
function dcReelEl(key){ var f = $("dcFeed"); if(!f) return null; var a = f.querySelectorAll(".dc-reel"); for(var i = 0; i < a.length; i++) if(a[i].getAttribute("data-k")===key) return a[i]; return null; }
function dcReelRefresh(key){ if(!dcPage) return; var el = dcReelEl(key), r = DCL.filter(function(x){ return x.key===key; })[0]; if(!el || !r) return;
  el.querySelector(".dc-side").innerHTML = dcSideHTML(r); var inf = el.querySelector(".dc-info"); inf.innerHTML = dcInfoHTML(r); inf.classList.toggle("open", !!DCX[key]); dcClampChk(el); if(el.querySelector(".dc-vid")) dcVidPlace(); }
// nur der sichtbare Vorschlag und seine Nachbarn tragen Fotos (Speicher auf dem iPhone)
function dcFill(){
  var f = $("dcFeed"); if(!f) return; var h = Math.max(1, f.clientHeight), idx = Math.round(f.scrollTop / h); DCI = idx;
  f.querySelectorAll(".dc-reel").forEach(function(el, i){ var ph = el.querySelector(".dc-ph"), r = DCL[i]; if(!ph || !r) return; var near = Math.abs(i - idx) <= 1;
    if(near && !ph.hasAttribute("data-on")){ ph.innerHTML = dcPhHTML(r); ph.setAttribute("data-on", ""); var c = el.querySelector(".dc-pn"); if(c) c.textContent = "1/"+ph.children.length; }
    else if(!near && ph.hasAttribute("data-on")){ ph.innerHTML = ""; ph.removeAttribute("data-on"); } });
  f.querySelectorAll(".dc-reel").forEach(function(el, i){ if(Math.abs(i - idx) <= 1) dcClampChk(el); });
  [idx, idx+1].forEach(function(i){ if(DCL[i]) spotLoad(DCL[i]); });
  dcNachladen(idx);
  dcVidPlace(); dcVidSync();
}
// Inspiration: 5 Beiträge vor dem Ende die nächsten 100 öffentlichen nachladen (nur wenn die letzte Abfrage voll war)
function dcNachladen(idx){ if(dcSrc!=="all" || PUB.busy || !LQ.pub || String(PUB.key).indexOf("neu:")!==0 || idx < DCL.length - 5 || PUB.items.length < PUB.lim - 5 || PUB.lim >= 1000) return;
  PUB.lim += 100; pubLoad(); }
function renderDc(){
  var el = $("dcView"); if(!el || (SWP.keep==="dcView" && el.firstChild)) return;
  var tg = dcTgt(), tc = tg ? tripColor(tg.id) : "var(--accent)";
  /* Kopf = nur der feine Griff „Für <Reise>“ (Punkt 4, Ferdinand 09.12.2026, Entwurf E). Reise, Quelle und Kategorien im Bereich von oben (27-filterbereich.js) */
  var head = "<div class=\"dc-bar fb-one\">"+fbGripHTML("dc")+"</div>";
  if(!acct.user){ DCSIG = ""; el.innerHTML = "<div class=\"dc-page\">"+head+"<p class=\"note nt-empty\">Melde dich an, um Vorschläge zu sehen.</p></div>"; return; }
  if(dcSrc==="all") pubLoad(); if(dcSrc==="abos") abpLoad(); stLoad();
  var list = dcList(), busy = dcSrc==="abos" ? ABP.busy : DC.busy || (dcSrc==="all" && PUB.busy), err = dcSrc==="all" ? PUB.err : dcSrc==="abos" ? ABP.err : "";
  var sig = [dcSrc, dcScope, tg && tg.id, dcCatSel().join(","), list.map(function(r){ return r.key+":"+r.also.length; }).join("|"), !list.length && busy, err, FR.friends.length, aboFriends().length, aboCreators().length, typeof anSig==="function" ? anSig() : ""].join("#"), f = $("dcFeed");
  DCL = list;
  if(f && sig===DCSIG){ list.forEach(function(r){ dcReelRefresh(r.key); }); return; }
  var keep = f && DCSIG.split("#").slice(0, 4).join("#")===sig.split("#").slice(0, 4).join("#") ? f.scrollTop : 0;
  DCSIG = sig;
  var h = "<div class=\"dc-page\">"+head+"<div id=\"stRowBox\">"+stRowHTML()+"</div><div class=\"dc-feed\" id=\"dcFeed\">"+(typeof anDcHTML==="function" ? anDcHTML(dcSrc) : "");
  list.forEach(function(r){
    var n = Math.min(6, (r.photos||[]).length + (r.video ? 1 : 0));
    h += "<article class=\"dc-card dc-reel\" data-k=\""+esc(r.key)+"\"><div class=\"dc-rc"+(n ? "" : " noph")+"\" data-act=\"dcfsin\" style=\"--cc:"+catCol(r.c)+"\">"+
      (n ? "<div class=\"dc-ph\"></div>"+(n > 1 ? "<span class=\"dc-pn\">1/"+n+"</span>" : "") : "<div class=\"dc-big\">"+icon(r.c)+"</div>")+DCFSB+
      "<div class=\"dc-grad\"></div><div class=\"dc-info"+(DCX[r.key] ? " open" : "")+"\">"+dcInfoHTML(r)+"</div><div class=\"dc-side\">"+dcSideHTML(r)+"</div></div></article>";
  });
  var cf = dcCatSel().length > 0;
  var msg = busy && !list.length ? "Lädt Vorschläge …" : !list.length && cf ? "Keine Vorschläge in "+(dcCatSel().length===1 ? "der Kategorie „"+CATNAME[dcCatSel()[0]]+"“" : "diesen Kategorien")+(tg ? " für „"+dcTgtName(tg)+"“" : "")+"." : !list.length ? (dcSrc==="abos" && !aboCreators().length ? "Noch keine Abos. Creator findest du über die Suche – abonnierst du sie, erscheinen ihre öffentlichen Beiträge hier." : dcSrc==="friends" && !FR.friends.length ? "Noch keine Freunde. Schick eine Freundschaftsanfrage – dann erscheinen ihre veröffentlichten Orte hier." : dcSrc==="friends" && !aboFriends().length ? "Du hast keine Freunde abonniert. Im Menü eines Freundes schaltest du „Abonniert“ ein." : tg ? "Für „"+dcTgtName(tg)+"“ gibt es noch keine Vorschläge"+(dcSrc==="friends" ? " von Freunden" : dcSrc==="abos" ? " aus deinen Abos" : "")+". Schau unter „Inspiration“." : "Noch keine Vorschläge.") : "Das war’s"+(tg ? " für „"+dcTgtName(tg)+"“" : "")+".";
  h += "<div class=\"dc-end\"><p class=\"note\">"+esc(msg)+(err ? "<br>"+esc(err) : "")+"</p><div class=\"pf-acts\">"+
    (cf ? "<button type=\"button\" class=\"btn g\" data-act=\"dccat\" data-v=\"\">"+ic("filter", "ii")+" Alle Kategorien</button>" : "")+
    ((dcSrc==="friends" && !FR.friends.length) || (dcSrc==="abos" && !aboCreators().length) ? "<button type=\"button\" class=\"btn g\" data-act=\"openfriends\""+(dcSrc==="abos" ? " data-v=\"ing\"" : "")+">Leute finden</button>" : "")+
    (tg ? "<button type=\"button\" class=\"btn g\" data-act=\"dcscopeset\" data-v=\"all\">"+ic("compass", "ii")+" Inspiration</button>" : "")+
    (tg && FR.friends.length ? "<button type=\"button\" class=\"btn g\" data-act=\"askopen\""+(tg.z ? " data-z=\""+esc(tg.id)+"\"" : "")+">Freunde nach Tipps fragen</button>" : "")+
    (list.length ? "<button type=\"button\" class=\"btn g\" data-act=\"dcreload\">Aktualisieren</button>" : "")+
    "<button type=\"button\" class=\"btn g\" data-act=\"dcdemo\">"+(dcDemoOn() ? "Beispiele ausblenden" : "Beispiele einblenden")+"</button></div></div></div></div>";
  el.innerHTML = h; f = $("dcFeed");
  if(keep) f.scrollTop = keep;
  var tmr = 0; f.addEventListener("scroll", function(){ clearTimeout(tmr); tmr = setTimeout(dcFill, 70); }, {passive:true});
  // Fotozähler beim seitlichen Wischen
  f.addEventListener("scroll", function(e){ var ph = e.target; if(!ph.classList || !ph.classList.contains("dc-ph")) return; var c = ph.parentNode.querySelector(".dc-pn"); if(c) c.textContent = (Math.round(ph.scrollLeft / Math.max(1, ph.clientWidth)) + 1)+"/"+ph.children.length; if(ph.querySelector(".dc-vid")) dcVidSync(); }, {capture:true, passive:true});
  dcFill();
}
function dcTgtMenu(btn){
  var cur = dcTgt(), row = function(v, ic, n, on){ return "<button type=\"button\" data-act=\"dcscopeset\" data-v=\""+esc(v)+"\" role=\"menuitemradio\" aria-checked=\""+on+"\"><span class=\"ai\">"+ic+"</span><span>"+esc(n)+"</span>"+(on ? "<span class=\"ck\">✓</span>" : "")+"</button>"; };
  var tr = scopeNow("dc");
  var h = row("all", ic("compass"), "Inspiration – aus aller Welt", !cur);
  if(tr.length) h += "<div class=\"dc-dh\">Reisen</div>"+tr.map(function(id){ return row(id, "<i class=\"dc-tdot\" style=\"--cc:"+tripColor(id)+"\"></i>", S.trips[id].name || "Reise", !!cur && cur.id===id); }).join("");
  h += scopeBtns("dc");
  jpPopover("dct", btn, h, "dctgt");
}
// Quelle (Abos · Freunde · Alle) als kleine Glasliste am Knopf „Alle ⌄“
function dcSrcMenu(btn){
  jpPopover("dcs", btn, "<div class=\"vp-h\">Vorschläge von</div>"+[["abos", "Abos", "Creator, die du abonnierst"], ["friends", "Freunde", "Tipps deiner Freunde"], ["all", "Alle", "Freunde und öffentliche Tipps"]].map(function(x){ var on = dcSrc===x[0];
    return "<button type=\"button\" data-act=\"dcsrc\" data-v=\""+x[0]+"\" role=\"menuitemradio\" aria-checked=\""+on+"\"><span class=\"cm-t\"><b>"+x[1]+"</b><small>"+x[2]+"</small></span>"+(on ? "<span class=\"ck\">✓</span>" : "")+"</button>"; }).join(""), "dcsrcm");
}
function dcSetScope(v){ dcScope = v==="all" ? "all" : v===S.cur ? "here" : (S.trips[v] ? v : "here"); lsSet("rp-dcscope", dcScope); var f = $("dcFeed"); if(f) f.scrollTop = 0; renderDc(); }
function dcMore(key, btn){
  var r = DC.byKey[key]; if(!r) return; var tg = dcTgt(), C = tripCenter(), cur = !isRO() && !noTrip() && days().length && (tg ? tg.id===S.cur : C && dist(C, r) < 40000);
  var it = function(act, ic, n, cls){ return "<button type=\"button\" data-act=\""+act+"\" data-k=\""+esc(key)+"\" role=\"menuitem\""+(cls ? " class=\""+cls+"\"" : "")+"><span class=\"ai\">"+ic+"</span><span>"+n+"</span></button>"; };
  jpPopover("dcm", btn, (r.la ? it("dcmap", MAPGO, "Auf der Karte zeigen") : "")+(cur && !dcInTrip(r) ? it("dcplanm", ic("cal"), "Einplanen am …") : "")+
    (FR.friends.length ? it("dcsend", ic("send"), "Im Chat schicken") : "")+(r.pub && !r.demo ? it("dcreport", ic("flag"), "Beitrag melden", "del") : ""), "dcmore");
}
function dcMoreBtn(key){ var el = dcReelEl(key); return el && el.querySelector("[data-act=dcmore]"); }
// Bewertungen und Kommentare zu einem Vorschlag: Durchschnitt, Verteilung, jede Einzelbewertung mit Notiz und Kommentaren
function dcRatings(key){
  var r0 = DC.byKey[key], r = DCL.filter(function(x){ return x.key===key; })[0] || r0; if(!r) return; if(!r.also) r.also = [];
  var A = dcAvg(r), revs = dcRevs(r), s = spotOf(r), cnt = {};
  revs.forEach(function(x){ if(rateRank(x.rating) < 99) cnt[x.rating] = (cnt[x.rating]||0) + 1; });
  var h = "<div class=\"pop-card zpop dc-rpop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Bewertungen\"><div class=\"pop-head\"><h4>"+esc(r.n)+"</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  h += "<div class=\"dc-rsum\">"+(A ? "<div class=\"dc-ravg\"><small>Durchschnitt</small><b style=\"color:"+A.R[2]+"\">Ø "+A.R[1]+"</b><small>"+A.n+" "+(A.n===1 ? "Bewertung" : "Bewertungen")+"</small></div>" : "<div class=\"dc-ravg\"><small>Noch keine Bewertung</small></div>")+
    "<div class=\"dc-rbars\">"+RATES.map(function(R){ var c = cnt[R[0]]||0, w = A ? Math.round(100*c/A.n) : 0; return "<div class=\"dc-rbar\"><span>"+R[1]+"</span><i><em style=\"width:"+w+"%;background:"+R[2]+"\"></em></i><small>"+(c||"")+"</small></div>"; }).join("")+"</div></div>";
  h += "<p class=\"dc-rstat\">"+icf("like", "ii")+" "+(s.likes||0)+" · "+icf("save", "ii")+" "+(s.adds||0)+"× gemerkt</p><div class=\"dc-rlist\">";
  revs.forEach(function(x){ var R = RATES.filter(function(y){ return y[0]===x.rating; })[0];
    h += "<div class=\"dc-rv\"><div class=\"dc-rvh\""+pfoA(x.by)+"><span class=\"dc-av\">"+esc(((x.fname||"?")[0]||"?").toUpperCase())+"</span><b>"+esc(atn(x.fname||"Freund"))+"</b>"+(R ? "<i style=\"color:"+R[2]+"\">"+R[1]+"</i>" : "<i class=\"mu\">ohne Bewertung</i>")+(x.hl ? "<span class=\"dc-hl\">★</span>" : "")+"</div>"+
      "<small>"+esc([x.pub ? "öffentlich" : "Freund", x.trip, x.at ? new Date(x.at).toLocaleDateString("de-DE", {month:"short", year:"numeric"}) : ""].filter(Boolean).join(" · "))+"</small>"+
      (x.note ? "<p>„"+esc(x.note)+"“</p>" : "")+recCmHTML(x, "dc-rcm")+"</div>"; });
  h += "</div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function dcSendMenu(key){ var btn = dcMoreBtn(key); if(!btn || !FR.friends.length) return; var me = acct.user.uid, fr = FR.friends.slice().sort(function(a, b){ var ca = CH.byId[chId(me, a.uid)], cb = CH.byId[chId(me, b.uid)]; return ((cb && cb.at)||0) - ((ca && ca.at)||0); });
  jpPopover("dcs", btn, frPickHead("Im Chat schicken an …")+fr.map(function(f){ return "<button type=\"button\" data-frn=\""+esc((chName(f.uid)||"").toLowerCase())+"\" data-act=\"dcsendto\" data-k=\""+esc(key)+"\" data-uid=\""+esc(f.uid)+"\" role=\"menuitem\"><span class=\"ai\">"+chAv(f.uid, "ch-av xs")+"</span><span>"+esc(atn(chName(f.uid)))+"</span></button>"; }).join(""), "dcsend"); }
