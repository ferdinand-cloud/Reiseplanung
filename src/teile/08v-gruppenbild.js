/* ---------- Eigenes Gruppenbild (Ferdinand 25.12.2026, Messenger-Punkt 9) ----------
   In der Gruppen-Info am Bild wählen, wie das Profilbild rund zuschneiden. Ändern darf jedes Mitglied, wie den Namen. Ohne Bild wie bisher.
   Das Bild (480 px) liegt als eigenes Dokument {from, img} bei den Nachrichten des Chats – ohne Zeit, darum nie im Verlauf –, am Chat steht nur
   pic = dessen Kennung. Direkt am Chat würde es bei jedem „tippt“ an alle Mitglieder neu übertragen. Jedes Bild hat eine eigene Kennung und
   ändert sich nie: einmal geladen, kommt es aus dem Gerätespeicher. */
var CHGP = {}, CHGPL = {};
function chGpBild(c){ var k = c.id+"|"+c.pic; if(CHGP[k]) return CHGP[k]; if(CHGPL[k] || !fbDb) return ""; CHGPL[k] = 1;
  var ref = chMsgsCol(c.id).doc(c.pic), lies = function(d){ var v = d && d.exists && d.data(); if(!v || !/^data:image\//.test(v.img || "")) throw new Error("kein Bild"); return v.img; };
  Promise.resolve().then(function(){ return ref.get({source:"cache"}); }).then(lies).catch(function(){ return ref.get().then(lies); })
    .then(function(d){ CHGP[k] = d; chGpZeig(k, d); }, function(){ setTimeout(function(){ delete CHGPL[k]; }, 60000); }); return ""; }
// überall austauschen, wo noch der Ersatz steht (Übersicht, Kopf, Info, Hinweis) – ohne die Liste neu aufzubauen
function chGpZeig(k, d){ document.querySelectorAll("[data-gp]").forEach(function(e){ var a = e.getAttribute("data-gp"); if(a.indexOf(k+"|")!==0) return;
  var i = document.createElement("img"); i.className = a.slice(k.length + 1); i.alt = ""; i.setAttribute("data-gpic", ""); i.src = d; e.replaceWith(i); }); }
function chGpMenue(){ var c = CHI && CH.byId[CHI.cid]; if(!c || !c.grp || !fbDb) return; var w = function(){ $("chGpIn").click(); };
  if(!c.pic){ w(); return; }
  askChoice("Gruppenbild", "", [{lbl:"Anderes Bild wählen", fn:w}, {lbl:"Entfernen", cls:"del", fn:function(){ chGpSetzen(c.id, ""); }}]); }
function chGpDatei(f){ var c = CHI && CH.byId[CHI.cid], url = URL.createObjectURL(f), im = new Image(); if(!c) return;
  im.onload = function(){ avCrop(im, url, function(d){ chGpSetzen(c.id, d); }); }; im.onerror = function(){ URL.revokeObjectURL(url); toast("Bild konnte nicht gelesen werden.", false); }; im.src = url; }
document.addEventListener("change", function(e){ if(e.target.id!=="chGpIn" || !e.target.files || !e.target.files[0]) return; var f = e.target.files[0]; e.target.value = ""; chGpDatei(f); });
function chGpNeu(){ chiUpd(); var hd = document.querySelector("#chView .ch-head"); if(hd && chOpen && !CHS) hd.innerHTML = chHeadIn(""); }
function chGpSetzen(cid, d){ var c = CH.byId[cid], me = acct.user && acct.user.uid, FV = window.firebase.firestore.FieldValue; if(!c || !me || !fbDb) return;
  var alt = c.pic || "", id = d ? uid("gp") : ""; if(d) CHGP[cid+"|"+id] = d; c.pic = id; chGpNeu();
  (d ? chMsgsCol(cid).doc(id).set({from:me, img:d}) : Promise.resolve()).then(function(){ return chGrpSys(cid, d ? {k:"pic"} : {k:"pic", n:"weg"}, {pic:d ? id : FV.delete()}); })
    .catch(function(){ var x = CH.byId[cid]; if(x && x.pic===id) x.pic = alt; chGpNeu(); toast("Gruppenbild nicht gespeichert", false); }); }
