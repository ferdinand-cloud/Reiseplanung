/* ---------- Kontakt und Blockieren (Ferdinand 07.12.2026, Einstellungen › Privatsphäre) ----------
   profiles/{uid}.pv = {msg:'f'|'a', inv:'f'|'a'}: wer dir schreiben (Standard Freunde) bzw. dich zu Reisen einladen darf (Standard Alle).
   profiles/{uid}.hide = true: nicht in der Namenssuche (Einladungslink und Freunde finden dich weiter).
   blocks/{ich}_{person} = {by, to, at, name}: nur ich lese es; die Firestore-Regeln prüfen es beim Chat-Anlegen, bei Nachrichten,
   Freundschaftsanfragen, Abos und beim Öffnen des Profils. Blockieren beendet eine Freundschaft. Nachrichten prüft der Server,
   Einladungen und die Suche filtert die App (Einladungen kommen per E-Mail-Adresse). */
var BLK = {list:[], by:{}, got:false}, blkUn = null;
function blkWatch(){
  if(blkUn || !fbDb || !acct.user) return; var me = acct.user.uid;
  blkUn = fbDb.collection("blocks").where("by", "==", me).onSnapshot(function(qs){
    BLK.list = qs.docs.map(function(d){ return Object.assign({id:d.id}, d.data()); }).sort(function(a, b){ return (b.at||0) - (a.at||0); });
    BLK.by = {}; BLK.list.forEach(function(x){ BLK.by[x.to] = 1; }); BLK.got = true;
    if(accView==="s-blk" && !$("acctPop").hidden) refreshSettings();
    if(chPage && chOpen) chBlkUpd();
  }, function(){ BLK.got = true; });
}
function blkStop(){ if(blkUn){ blkUn(); blkUn = null; } BLK = {list:[], by:{}, got:false}; }
function isBlocked(u){ return !!(u && BLK.by[u]); }
function blkRef(u){ return fbDb.collection("blocks").doc(acct.user.uid+"_"+u); }
function blkSet(u, name, on, done, now){   // now: ohne Rückfrage (schon bestätigt, z. B. nach dem Melden)
  if(!fbDb || !acct.user || !u || u===acct.user.uid) return; var me = acct.user.uid, nm = atn(name || chName(u) || "");
  if(!on){ blkRef(u).delete().then(function(){ delete BLK.by[u]; BLK.list = BLK.list.filter(function(x){ return x.to!==u; }); toast(nm+" ist nicht mehr blockiert", false); if(done) done(); }, function(){ toast("Freigeben fehlgeschlagen", false); }); return; }
  var go = function(){
    var b = fbDb.batch(); b.set(blkRef(u), {by:me, to:u, at:Date.now(), name:String(name || chName(u) || "").slice(0, 60)});
    b.delete(folRef(me, u)); b.delete(folRef(u, me));
    b.commit().then(function(){ BLK.by[u] = 1; if(typeof aboOn==="function" && aboOn(u) && typeof aboSet==="function") aboSet(u, false); if(typeof frAfter==="function") frAfter(); toast(nm+" ist blockiert", false); if(done) done(); },
      function(e){ toast("Blockieren fehlgeschlagen"+(e && e.code==="permission-denied" ? " (Regeln noch nicht veröffentlicht?)" : ""), false); });
  };
  if(now){ go(); return; }
  askChoice(nm+" blockieren?", nm+" kann dir dann nicht mehr schreiben, dich nicht anfragen oder abonnieren und dein Profil nicht öffnen. Eine Freundschaft endet. Kommentare und Beiträge von "+nm+" siehst du nicht mehr. "+nm+" wird nicht benachrichtigt.", [{lbl:"Blockieren", cls:"del", fn:go}]);
}
function pvGet(k){ var v = PROF && PROF.pv && PROF.pv[k]; return v==="a" || v==="f" ? v : (k==="msg" ? "f" : "a"); }
function pvSet(k, v){
  if(!fbDb || !acct.user || !PROF) return; var pv = Object.assign({}, PROF.pv || {}); pv[k] = v==="a" ? "a" : "f";
  var old = PROF.pv; PROF = Object.assign({}, PROF, {pv:pv}); refreshSettings();
  fbDb.collection("profiles").doc(acct.user.uid).set({pv:pv}, {merge:true}).catch(function(){ PROF = Object.assign({}, PROF, {pv:old}); refreshSettings(); toast("Ändern fehlgeschlagen", false); });
}
function hideOn(){ return !!(PROF && PROF.hide===true); }
function hideSet(on){
  if(!fbDb || !acct.user || !PROF) return; var old = PROF.hide; PROF = Object.assign({}, PROF, {hide:!!on}); refreshSettings();
  fbDb.collection("profiles").doc(acct.user.uid).set({hide:!!on}, {merge:true}).catch(function(){ PROF = Object.assign({}, PROF, {hide:old}); refreshSettings(); toast("Ändern fehlgeschlagen", false); });
}
// Suche: Unauffindbare (außer Freunden) und Blockierte nicht zeigen
function srchOk(id, v){ return !(v && v.hide===true && frState(id)!=="friend") && !isBlocked(id); }
// Darf ich dieser Person schreiben? (Server prüft dasselbe)
function canMsg(u, prof){ if(isBlocked(u)) return false; if(frState(u)==="friend") return true; return !!(prof && prof.pv && prof.pv.msg==="a"); }
// Einladung anzeigen? Blockierte nie; „nur Freunde“ nur von Freunden
function invOk(owner){ if(isBlocked(owner)) return false; return pvGet("inv")==="a" || frState(owner)==="friend"; }
function blkPageHTML(){
  if(!BLK.got){ blkWatch(); return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-wait\"></span><span><b>Wird geladen …</b></span></div></div>"; }
  if(!BLK.list.length) return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-ic\">"+ic("ban")+"</span><span><b>Niemand blockiert</b><small>Blockieren geht auf dem Profil einer Person über „…“</small></span></div></div>";
  return "<div class=\"ag-grp\" id=\"blkList\">"+BLK.list.map(function(x){ return "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("ban")+"</span><span><b>"+esc(x.name ? atn(x.name) : "Unbekannt")+"</b><small>Blockiert seit "+esc(new Date(x.at||0).toLocaleDateString("de-DE"))+"</small></span><button type=\"button\" class=\"btn g s\" data-act=\"blkoff\" data-id=\""+esc(x.to)+"\">Freigeben</button></div>"; }).join("")+"</div>"+
    "<p class=\"ag-note\">Blockierte erfahren nichts davon. Gemeinsame Reisen bleiben, bis du sie dort entfernst.</p>";
}
