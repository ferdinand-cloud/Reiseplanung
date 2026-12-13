/* ---------- Melden, Meldungen-Eingang, Wortfilter, Nutzungsbedingungen (Store-Pflicht Apple 1.2 und 5.1.1, 13.12.2026) ----------
   reports/{ich}_{ziel} = {by, target, owner, reason, n, at, k, ref}  (Regeln (22), Test regeln-test-melden.mjs)
     k: 'pub' Entdecken-Beitrag (ältere Meldungen ohne k), 'user' Person, 'msg' Chat-Nachricht, 'cmt' Kommentar, 'story' Story
     target: pub = Beitrags-ID; user = "u~"+uid; msg = "m~"+chat+"~"+nachricht; cmt = "c~"+reise+"~"+kommentar; story = "s~"+besitzer+"~"+story
     ref: Pfad in Firestore, damit der Verwalter den Inhalt findet und entfernen kann.
   Lesen, erledigen, löschen nur der Verwalter (Benutzername „ferdinand“) unter Hilfe und Info › Meldungen. Apple erwartet Reaktion binnen 24 Std.
   Wortfilter ugcBad(): grobe Beleidigungen/Hetze in Kommentaren und Story-Texten werden vor dem Senden abgewiesen (Apple 1.2 „filtering“).
   Nutzungsbedingungen: Zustimmung bei der Registrierung (Häkchen) bzw. einmal nach dem Anmelden (profiles/{uid}.tos = TOSV). */
var REPWHY = ["Belästigung oder Beleidigung", "Anstößige oder unangemessene Inhalte", "Hass, Gewalt oder Gefahr", "Spam oder Betrug", "Persönliche Daten anderer", "Sonstiges"];
var REPK = {user:"Person", msg:"Nachricht", cmt:"Kommentar", story:"Story", pub:"Beitrag"};
var REPQ = null, REPIN = null, REPDONE = null;
var TOSV = 1, RECHT_URL = "https://ferdinand-cloud.github.io/Reiseplanung/recht/";
function repDone(){ if(!REPDONE){ try { REPDONE = JSON.parse(lsGet("rp-repdone") || "{}") || {}; } catch(e){ REPDONE = {}; } } return REPDONE; }
// o = {k, target, owner, name, n (Vorschau), ref}
function repOpen(o){
  if(!o || !o.target || !REPK[o.k]) return; if(!acct.user){ toast("Bitte erst anmelden", false); return; }
  if(repDone()[o.target]){ toast("Schon gemeldet – wir kümmern uns darum.", false); return; }
  REPQ = o; var what = REPK[o.k];
  var h = "<div class=\"pop-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(what)+" melden\"><div class=\"pop-head\"><h4>"+esc(what)+" melden</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<p class=\"note\" style=\"margin:0 2px 10px\">"+(o.n ? "„"+esc(String(o.n).slice(0, 80))+"“"+(o.name ? " von "+esc(atn(o.name)) : "")+". " : o.name && o.k==="user" ? esc(atn(o.name))+". " : "")+
    "Was stimmt nicht? Wir prüfen jede Meldung innerhalb von 24 Stunden. "+(o.owner ? "Die Person erfährt nicht, wer gemeldet hat." : "")+"</p><div class=\"pop-list\" id=\"repList\">"+
    REPWHY.map(function(x, i){ return "<button type=\"button\" data-act=\"repgo\" data-i=\""+i+"\">"+esc(x)+"</button>"; }).join("")+"</div></div>";
  var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false;
}
function repGo(i){
  var o = REPQ; REPQ = null; closeCatPop(); if(!o || !fbDb || !acct.user) return; var me = acct.user.uid;
  var d = {by:me, target:o.target, owner:String(o.owner || "").slice(0, 128), reason:REPWHY[i] || "Sonstiges", n:String(o.n || o.name || "").slice(0, 200), at:Date.now(), k:o.k};
  if(o.ref) d.ref = String(o.ref).slice(0, 300);
  fbDb.collection("reports").doc(me+"_"+o.target).set(d).then(function(){
    repDone()[o.target] = Date.now(); lsSet("rp-repdone", JSON.stringify(REPDONE));
    if(o.after) o.after();
    if(o.owner && o.owner!==me && !isBlocked(o.owner)) askChoice("Danke – gemeldet", "Wir prüfen das innerhalb von 24 Stunden. Möchtest du "+atn(o.name || chName(o.owner) || "diese Person")+" auch blockieren? Dann kann sie dir nicht mehr schreiben und dein Profil nicht öffnen.",
      [{lbl:"Auch blockieren", cls:"del", fn:function(){ blkSet(o.owner, o.name || chName(o.owner), true, null, true); }}, {lbl:"Nicht blockieren", fn:function(){}}]);
    else toast("Danke – gemeldet. Wir prüfen das innerhalb von 24 Stunden.", false);
  }, function(e){ toast("Meldung konnte nicht gesendet werden"+(e && e.code==="permission-denied" ? " (schon gemeldet oder Regeln noch nicht veröffentlicht)" : "")+".", false); });
}
// Bausteine für die einzelnen Stellen
function repUser(u, name){ if(!u) return; repOpen({k:"user", target:"u~"+u, owner:u, name:name || chName(u) || "", ref:"profiles/"+u}); }
function repMsg(cid, m){ if(!cid || !m || !m.id) return; repOpen({k:"msg", target:"m~"+cid+"~"+m.id, owner:m.from || "", name:chName(m.from) || "", n:m.t || (m.ph || m.img ? "Foto" : m.vo ? "Sprachnachricht" : "Nachricht"), ref:"chats/"+cid+"/msgs/"+m.id}); }
function repCmt(cid){ var c = typeof cmById==="function" ? cmById(cid) : null; if(!c || !S.cur) return;
  repOpen({k:"cmt", target:"c~"+S.cur+"~"+c.id, owner:c.by || "", name:(typeof personName==="function" && personName(c.by)) || (CHPROF[c.by] && CHPROF[c.by].name) || "", n:c.text || "", ref:"trips/"+S.cur+"/"+(c.col || "comments")+"/"+c.id}); }
function repStory(owner, x){ if(!owner || !x) return; repOpen({k:"story", target:"s~"+owner+"~"+x.id, owner:owner, name:chName(owner) || x.name || "", n:x.tx || "Story", ref:"stories/"+owner+"/items/"+x.id}); }

/* Wortfilter: bewusst kurz (grobe Beleidigungen, Hetze, Drohungen), Wortgrenzen, Zahlen-Ersatz (3→e, 1→i …) wird zurückgerechnet.
   Kein Ersatz für Melden/Prüfen, nur die erste Hürde. Liste bei Bedarf erweitern (auch Englisch). */
var UGC_BAD = ["arschloch", "wichser", "hurensohn", "huso", "fotze", "missgeburt", "spast", "spasti", "schlampe", "nutte", "drecksau", "kanake", "kanacke", "neger", "nigger", "nigga",
  "judensau", "untermensch", "sieg heil", "heil hitler", "vergasen", "ich bring dich um", "ich töte dich", "kill yourself", "kys", "faggot", "retard", "cunt", "motherfucker", "whore", "slut", "tranny"];
function ugcNorm(t){ return " "+String(t || "").toLowerCase().replace(/[0134578@$]/g, function(c){ return {"0":"o", "1":"i", "3":"e", "4":"a", "5":"s", "7":"t", "8":"b", "@":"a", "$":"s"}[c]; })
  .replace(/[^a-zäöüß ]+/g, " ").replace(/(.)\1{2,}/g, "$1$1").replace(/\s+/g, " ")+" "; }
// auch als Wortteil (z. B. „Riesenarschloch“) nur diese eindeutigen; alle anderen nur als ganzes Wort (sonst träfe „spast“ auch „spastisch“)
var UGC_SUB = ["arschloch", "wichser", "hurensohn", "missgeburt", "drecksau", "judensau", "untermensch", "motherfucker", "nigger"];
function ugcBad(t){ var s = ugcNorm(t); return UGC_BAD.some(function(w){ return s.indexOf(" "+w+" ") > -1; }) || UGC_SUB.some(function(w){ return s.indexOf(w) > -1; }); }
function ugcStop(t){ if(!ugcBad(t)) return false; toast("Das können wir so nicht veröffentlichen – bitte ohne Beleidigungen oder Hetze (Nutzungsbedingungen).", false); return true; }

/* Verwalter: Hilfe und Info › Meldungen (wie „Eingegangenes Feedback“) */
function repInLoad(){
  if(!fbDb){ REPIN = {err:"Nicht verbunden", items:[]}; return; }
  fbDb.collection("reports").orderBy("at", "desc").limit(200).get().then(function(qs){ REPIN = {items:qs.docs.map(function(d){ return Object.assign({id:d.id}, d.data()); })}; if(accView==="s-repin" && !$("acctPop").hidden) refreshSettings(); },
    function(e){ REPIN = {err:e && e.code==="permission-denied" ? "Keine Berechtigung – ist die Firestore-Regel (22) veröffentlicht?" : "Laden fehlgeschlagen", items:[]}; if(accView==="s-repin" && !$("acctPop").hidden) refreshSettings(); });
}
function repInHTML(){
  if(!REPIN){ repInLoad(); return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-wait\"></span><span><b>Wird geladen …</b></span></div></div>"; }
  if(REPIN.err) return "<p class=\"ag-note err\">"+esc(REPIN.err)+"</p>";
  if(!REPIN.items.length) return "<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-ic\">"+ic("flag")+"</span><span><b>Keine Meldungen</b></span></div></div>";
  var neu = REPIN.items.filter(function(x){ return x.st!=="ok"; }), alt = REPIN.items.filter(function(x){ return x.st==="ok"; });
  var row = function(x){ var d = new Date(x.at || 0), late = x.st!=="ok" && Date.now() - (x.at || 0) > 864e5, who = x.owner ? (chName(x.owner) || x.owner) : "";
    return "<div class=\"ag-row ag-txt fb-it"+(x.st==="ok" ? " done" : "")+"\" data-id=\""+esc(x.id)+"\"><span class=\"ag-ic\">"+ic("flag")+"</span><span><b>"+esc(REPK[x.k || "pub"] || "Beitrag")+" · "+esc(x.reason || "")+"</b>"+
      "<small class=\"fb-meta\">"+esc(d.toLocaleDateString("de-DE")+" "+d.toLocaleTimeString("de-DE", {hour:"2-digit", minute:"2-digit"}))+(late ? " · älter als 24 Std." : "")+(who ? " · gemeldet: "+esc(atn(who)) : "")+"</small>"+
      (x.n ? "<small class=\"fb-txt\">„"+esc(x.n)+"“</small>" : "")+(x.ref || x.target ? "<small class=\"fb-meta\">"+esc(x.ref || ("pub/"+x.target))+"</small>" : "")+
      "<span class=\"fb-acts\">"+(x.owner ? "<button type=\"button\" class=\"btn g s\" data-act=\"repprof\" data-id=\""+esc(x.owner)+"\">Profil</button>" : "")+
      "<button type=\"button\" class=\"btn g s\" data-act=\"repst\" data-id=\""+esc(x.id)+"\">"+(x.st==="ok" ? "Wieder offen" : "Erledigt")+"</button><button type=\"button\" class=\"btn g s fb-del\" data-act=\"repdel\" data-id=\""+esc(x.id)+"\">Löschen</button></span></span></div>"; };
  var h = "<p class=\"ag-note\">Apple verlangt: innerhalb von 24 Stunden prüfen, anstößige Inhalte entfernen und wer sie verbreitet, sperren. Entfernen geht vorerst in der Firebase-Konsole über den angezeigten Pfad.</p>"+
    "<div class=\"ag-lbl\">Offen ("+neu.length+")</div><div class=\"ag-grp\" id=\"repOpenL\">"+(neu.length ? neu.map(row).join("") : "<div class=\"ag-row\"><span class=\"ag-ic\">"+ic("ok")+"</span><span><b>Alles erledigt</b></span></div>")+"</div>";
  if(alt.length) h += "<div class=\"ag-lbl\">Erledigt ("+alt.length+")</div><div class=\"ag-grp\">"+alt.map(row).join("")+"</div>";
  return h;
}
function repSetSt(id){ var x = REPIN && REPIN.items.filter(function(i){ return i.id===id; })[0]; if(!x || !fbDb) return; var st = x.st==="ok" ? "neu" : "ok", old = x.st;
  x.st = st; refreshSettings(); fbDb.collection("reports").doc(id).update({st:st}).catch(function(){ x.st = old; refreshSettings(); toast("Ändern fehlgeschlagen", false); }); }
function repDel(id){ askChoice("Meldung löschen?", "Sie ist danach weg.", [{lbl:"Löschen", cls:"del", fn:function(){ if(!fbDb) return;
  fbDb.collection("reports").doc(id).delete().then(function(){ if(REPIN) REPIN.items = REPIN.items.filter(function(i){ return i.id!==id; }); refreshSettings(); }, function(){ toast("Löschen fehlgeschlagen", false); }); }}]); }

/* Rechtliches: eigene Seiten unter recht/ (auch als Adresse für App Store Connect) */
function rechtUrl(f){ return RECHT_URL+f+".html"; }
function rechtHTML(){ var a = function(f, i, t, s){ return "<a class=\"ag-row ag-nav\" href=\""+rechtUrl(f)+"\" target=\"_blank\" rel=\"noopener\"><span class=\"ag-ic\">"+ic(i)+"</span><span><b>"+esc(t)+"</b><small>"+esc(s)+"</small></span><em class=\"chev\">›</em></a>"; };
  return "<div class=\"ag-lbl\">Rechtliches</div><div class=\"ag-grp\" id=\"rechtL\">"+a("nutzungsbedingungen", "info", "Nutzungsbedingungen", "Regeln für alle, keine Toleranz für Belästigung")+a("datenschutz", "shield", "Datenschutzerklärung", "Welche Daten, wofür, deine Rechte")+a("impressum", "mail", "Impressum und Kontakt", "Wer die App anbietet")+"</div>"; }
// Einmal nach dem Anmelden (ältere Konten): Nutzungsbedingungen bestätigen
function tosCheck(){
  if(!fbDb || !acct.user || !PROF || !PROF.name || (+PROF.tos || 0) >= TOSV || document.querySelector("#cfPop:not([hidden])")) return;
  askChoice("Nutzungsbedingungen", "Damit sich alle wohlfühlen: Keine Beleidigungen, Belästigung, Hass, Gewalt oder anstößigen Inhalte – wer dagegen verstößt, wird entfernt. Inhalte kannst du melden, Personen blockieren. Nachzulesen unter Einstellungen › Hilfe und Info › Rechtliches.",
    [{lbl:"Zustimmen", fn:tosAccept}, {lbl:"Bedingungen lesen", fn:function(){ try { window.open(rechtUrl("nutzungsbedingungen"), "_blank", "noopener"); } catch(e){} }}]);
}
function tosAccept(){ if(!fbDb || !acct.user) return; PROF = Object.assign({}, PROF || {}, {tos:TOSV});
  fbDb.collection("profiles").doc(acct.user.uid).set({tos:TOSV, tosAt:Date.now()}, {merge:true}).catch(function(){}); }
