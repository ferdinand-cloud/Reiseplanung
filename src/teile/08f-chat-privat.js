/* ---------- Persönliche Chat-Einstellungen privat (Ferdinand 08.12.2026, Analyse Chat H3) ----------
   Früher im gemeinsamen Chat-Dokument und damit für alle Mitglieder lesbar: mute.{uid} (stumm), clr.{uid} (geleert), del.{uid} (gelöscht),
   hide.{uid}.{msgId} (für mich gelöscht), look.{uid} (Chat-Design).
   Jetzt: chcfg/{uid}/c/{chatId} = {mute:bool, clr:Zeit, del:Zeit, hide:{msgId:true}, look:{bg, me, pat, big}} – nur die Person selbst liest/schreibt.
   Alte Einträge werden einmal übernommen und dann im Chat-Dokument gelöscht (Regeln (13): dort nur noch das eigene Löschen erlaubt).
   Solange die Regeln (13) nicht veröffentlicht sind, scheitert chcfg → die App schreibt wie früher ins Chat-Dokument. */
var CFG = {}, CFG_OK = false, cfgUn = null, CFGMIG = {};
function cfgRef(cid){ return fbDb.collection("chcfg").doc(acct.user.uid).collection("c").doc(cid); }
function cfgWatch(){
  if(cfgUn || !fbDb || !acct.user) return; var me = acct.user.uid;
  try { cfgUn = fbDb.collection("chcfg").doc(me).collection("c").onSnapshot(function(qs){
    var n = {}; qs.docs.forEach(function(d){ n[d.id] = d.data(); }); CFG = n; CFG_OK = true; cfgMigrate(); cfgChanged();
  }, function(){ CFG_OK = false; cfgUn = null; fbNeu("chcfg", cfgWatch); }); } catch(e){ return; }
  if(typeof cfgUn!=="function"){ cfgUn = null; return; }
  frUnsub.push(function(){ if(cfgUn){ cfgUn(); cfgUn = null; } CFG = {}; CFG_OK = false; CFGMIG = {}; });
}
// Ansicht nachziehen (Übersicht: stumm/gelöscht/geleert; offener Chat: ausgeblendete Nachrichten, Design)
function cfgChanged(){ if(typeof chBadge==="function") chBadge(); if(!chPage) return;
  if(!chOpen){ renderCh(); return; } chMetaUpd(); chLookApply(); }
// alter Wert der Person im Chat-Dokument
function cfgOld(c, k){ var me = acct.user && acct.user.uid; return c && me && c[k] ? c[k][me] : undefined; }
function cfgGet(c, k){ var p = c && CFG[c.id]; return p && p[k]!=null ? p[k] : undefined; }
/* Ändern: privat speichern; Regeln (13) noch nicht online → wie früher im Chat-Dokument (old = Felder dort, z. B. {"mute.uid": true}) */
function cfgSet(cid, o, old){ var me = acct.user && acct.user.uid; if(!me || !fbDb) return Promise.reject(new Error("offline"));
  var cur = Object.assign({}, CFG[cid] || {}), FV = window.firebase.firestore.FieldValue;
  Object.keys(o).forEach(function(k){ var v = o[k];
    if(k==="hide"){ cur.hide = Object.assign({}, cur.hide || {}, v); return; }
    if(k==="star"){ var sv = Object.assign({}, cur.star || {}); Object.keys(v).forEach(function(id){ var x = v[id]; if(x && typeof x==="object" && x.isEqual && x.isEqual(FV.delete())) delete sv[id]; else sv[id] = x; }); cur.star = sv; return; }   // Stern (08l, 18.12.2026)
    if(v && typeof v==="object" && v.isEqual && v.isEqual(FV.delete())) delete cur[k]; else cur[k] = v; });
  CFG[cid] = cur;
  var pr; try { pr = cfgRef(cid).set(o, {merge:true}); } catch(e){ pr = Promise.reject(e); }
  return pr.catch(function(e){
    if(e && e.code==="permission-denied" && old) return fbDb.collection("chats").doc(cid).update(old);
    throw e; });
}
/* Einmal übernehmen: alte offene Einträge → chcfg, danach im Chat-Dokument löschen */
function cfgMigrate(){
  if(!CFG_OK || !CH.got || !fbDb || !acct.user) return; var me = acct.user.uid, FV = window.firebase.firestore.FieldValue;
  CH.list.forEach(function(c){ var ks = ["mute", "clr", "del", "hide", "look"].filter(function(k){ return c[k] && c[k][me]!==undefined; });
    if(!ks.length || CFGMIG[c.id]) return; CFGMIG[c.id] = 1;
    var p = CFG[c.id] || {}, o = {}, rm = {};
    ks.forEach(function(k){ var v = c[k][me]; rm[k+"."+me] = FV.delete();
      if(k==="mute"){ if(p.mute==null) o.mute = !!v; }
      else if(k==="clr" || k==="del"){ if((v||0) > (p[k]||0)) o[k] = v; }
      else if(k==="hide"){ if(v && typeof v==="object"){ var h = {}; Object.keys(v).forEach(function(id){ if(v[id] && !(p.hide||{})[id]) h[id] = true; }); if(Object.keys(h).length) o.hide = h; } }
      else if(k==="look"){ if(!p.look && v) o.look = v; } });
    if(Object.keys(o).length){ var cur = Object.assign({}, CFG[c.id] || {}); Object.keys(o).forEach(function(k){ cur[k] = k==="hide" ? Object.assign({}, cur.hide || {}, o.hide) : o[k]; }); CFG[c.id] = cur; }
    var st = Object.keys(o).length ? cfgRef(c.id).set(o, {merge:true}) : Promise.resolve();
    st.then(function(){ return fbDb.collection("chats").doc(c.id).update(rm); }).then(function(){
      ks.forEach(function(k){ if(c[k]){ c[k] = Object.assign({}, c[k]); delete c[k][me]; } }); }, function(){ delete CFGMIG[c.id]; });
  });
}
