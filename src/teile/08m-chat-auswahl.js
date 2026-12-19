/* ---------- Löschen im Chat wie auf Ferdinands Screenshots (19.12.2026, IMG_3528/IMG_3529) ----------
   Nachricht gedrückt halten › Löschen startet die Auswahl: Kreise links vor jeder Nachricht (gewählt = gefüllt mit Haken),
   oben rechts × beendet, unten eine Glasleiste mit Papierkorb und „N ausgewählt“. Der Papierkorb fragt als Bereich von unten
   „Nachricht löschen?“ (× rechts) mit den roten Zeilen „Für alle löschen“ (nur eigene Nachrichten) und „Für mich löschen“.
   Für mich = privat ausgeblendet (chcfg hide, wie bisher). Für alle = die eigene Nachricht wird zum Hinweis
   {from, at, del:true} (Inhalt weg, Fotos/Ton/PDF in Storage gelöscht) – Regeln erlauben dem Absender das Ändern seiner Nachricht. */
var CHSEL = null;   // {ids:{mid:true}} solange die Auswahl läuft
var CHSELBAR = "<div class=\"ch-selbar\" id=\"chSelBar\" hidden><button type=\"button\" class=\"csb-del\" data-act=\"chseldel\" aria-label=\"Ausgewählte löschen\">"+
  "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M4 6.5h16M9.5 6.5V4.8c0-.7.6-1.3 1.3-1.3h2.4c.7 0 1.3.6 1.3 1.3v1.7M6.2 6.5l.9 12.6c.1 1 .9 1.9 2 1.9h5.8c1.1 0 1.9-.9 2-1.9l.9-12.6M10 10.5v6.5M14 10.5v6.5\"/></svg></button>"+
  "<span class=\"csb-n\" aria-live=\"polite\">0 ausgewählt</span></div>";
var CHSELCK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M5.5 10.4l3 3 6-6.6\"/></svg>";
// wählbar: echte Nachrichten (keine wartenden/fehlgeschlagenen, keine Systemzeilen)
function chSelOk(m){ return !!(m && m.id && !m.sys && !m.pend && !m.fail); }
function chSelWrap(m, row){ var ok = chSelOk(m), on = ok && CHSEL && CHSEL.ids[m.id];
  return "<div class=\"ch-selr"+(on ? " on" : "")+(ok ? "" : " na")+"\""+(ok ? " data-sel=\""+esc(m.id)+"\" role=\"checkbox\" aria-checked=\""+(on ? "true" : "false")+"\" aria-label=\"Nachricht auswählen\"" : "")+">"+
    "<span class=\"ch-sck\" aria-hidden=\"true\">"+(ok ? CHSELCK : "")+"</span>"+row+"</div>"; }
// Kreis auf die Mitte der Blase (ohne Haken/Reaktionen darunter, sonst säße er bei eigenen Nachrichten zu tief)
function chSelAlign(box){ [].forEach.call(box.querySelectorAll(".ch-selr"), function(r){ var m = r.querySelector(".ch-msg"), k = r.querySelector(".ch-sck"); if(!m || !k) return;
  var t = m.getBoundingClientRect().top, b = t; [].forEach.call(m.children, function(c){ if(c.classList.contains("ch-tm") && !c.classList.contains("ch-tmk") || c.classList.contains("ch-rxs") || c.classList.contains("ch-failt")) return; var cr = c.getBoundingClientRect(); if(cr.height) b = Math.max(b, cr.bottom); });
  k.style.marginTop = Math.max(0, (b - t - 26) / 2).toFixed(1)+"px"; }); }
function chSelIds(){ if(!CHSEL) return []; return Object.keys(CHSEL.ids).filter(function(id){ return CHSEL.ids[id] && chMsgById(id); }); }
function chSelStart(id){ if(!chOpen) return; var i = $("chIn"); if(i && document.activeElement===i) try { i.blur(); } catch(e){}
  CHSEL = {ids:{}}; if(id) CHSEL.ids[id] = true; chSelUi("selin"); }
function chSelEnd(){ if(!CHSEL) return; CHSEL = null; chSelUi("selout"); }
// Wechsel: nur die Kreise gleiten herein und fremde Blasen gleiten um ihre Breite mit (0,25 s), nichts springt in der Höhe
function chSelUi(fx){ var cv = document.querySelector("#chView .ch-conv"); if(cv){ cv.classList.toggle("sel", !!CHSEL); cv.classList.remove("selin", "selout"); void cv.offsetWidth; cv.classList.add(fx);
    clearTimeout(chSelUi.t); chSelUi.t = setTimeout(function(){ cv.classList.remove("selin", "selout"); }, 320); }
  renderChMsgs(false); chSelBar(); }
function chSelBar(){ var b = $("chSelBar"); if(!b) return; var n = chSelIds().length; b.hidden = !CHSEL; if(!CHSEL) return;
  b.querySelector(".csb-n").textContent = n+" ausgewählt"; b.querySelector(".csb-del").disabled = !n; }
function chSelTog(row){ var id = row.getAttribute("data-sel"); if(!CHSEL || !id) return; var on = !CHSEL.ids[id]; if(on) CHSEL.ids[id] = true; else delete CHSEL.ids[id];
  row.classList.toggle("on", on); row.setAttribute("aria-checked", on ? "true" : "false"); chSelBar();
  try { if(on && navigator.vibrate) navigator.vibrate(6); } catch(x){} }
// Antippen in der Auswahl wählt nur aus (Fotos, Orte, Links öffnen nicht)
document.addEventListener("click", function(e){ if(!CHSEL || !e.target.closest) return; var box = e.target.closest("#chMsgs"); if(!box) return;
  e.preventDefault(); e.stopPropagation(); var r = e.target.closest(".ch-selr[data-sel]"); if(r) chSelTog(r); }, true);
document.addEventListener("keydown", function(e){ if(e.key==="Escape" && CHSEL && $("catPop").hidden){ e.stopPropagation(); chSelEnd(); } }, true);

/* Rückfrage als Bereich von unten (catPop › .pop-card mit .pop-head = Bereich von unten, BEWEGUNG.md Block 2) */
var CHDEL = null;   // {ids, dann}
function chDelAsk(ids, dann){ var me = acct.user && acct.user.uid, L = ids.map(chMsgById).filter(chSelOk); if(!L.length || !me) return;
  var all = !chGone(chPartner(chOpen)) && L.every(function(m){ return m.from===me && !m.del; });
  CHDEL = {ids:L.map(function(m){ return m.id; }), dann:dann || null};
  var t = L.length===1 ? "Nachricht löschen?" : L.length+" Nachrichten löschen?";
  var row = function(act, txt){ return "<button type=\"button\" class=\"ag-row chm-row chdl-row red\" data-act=\""+act+"\"><span>"+txt+"</span></button>"; };
  var cp = $("catPop"); cp.innerHTML = "<div class=\"pop-card chdl-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(t)+"\"><div class=\"pop-head chdl-head\"><h4>"+esc(t)+"</h4>"+
    "<button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"ag-grp chm-grp chdl-grp\">"+(all ? row("chdlall", "Für alle löschen") : "")+row("chdlme", "Für mich löschen")+"</div></div>";
  cp.hidden = false; }
function chDelGo(alle){ var o = CHDEL; CHDEL = null; closeCatPop(); if(!o) return;
  if(alle) chDelAll(o.ids); else chHide(o.ids);
  if(CHSEL){ CHSEL = null; chSelUi("selout"); }
  if(o.dann) o.dann(); }
// Für alle löschen: eigene Nachricht durch den Hinweis ersetzen (sofort sichtbar, Server danach), Dateien in Storage mitlöschen
function chDelAll(ids){ var me = acct.user && acct.user.uid, cid = chOpen, c = CH.byId[cid]; if(!me || !cid || !fbDb) return;
  var ref = fbDb.collection("chats").doc(cid), last = null;
  ids.forEach(function(id){ var m = chMsgById(id); if(!m || m.from!==me) return;
    var files = [].concat((m.al || []).filter(function(x){ return x && x.st; }).map(function(x){ return "chats/"+cid+"/img/"+x.id; }),
      m.vo && m.vo.st ? ["chats/"+cid+"/vo/"+m.vo.id] : [], m.doc && m.doc.id ? ["chats/"+cid+"/docs/"+m.doc.id] : []);
    var tomb = {from:me, at:m.at || 0, del:true}, old = Object.assign({}, m);
    Object.keys(m).forEach(function(k){ if(k!=="id") delete m[k]; }); Object.assign(m, tomb);
    ref.collection("msgs").doc(id).set(tomb).then(function(){
      files.forEach(function(p){ var r = typeof spRef==="function" ? spRef(p) : null; if(r) window.rpStorage.deleteObject(r).catch(function(){}); });
    }, function(){ Object.assign(m, old); delete m.del; renderChMsgs(false); toast("Löschen für alle fehlgeschlagen", false); });
    if(c && c.last && c.last.from===me && c.last.at===m.at) last = m;
    if(c && c.pin && c.pin.id===id){ c.pin = null; ref.update({pin:null}).catch(function(){}); }
    if(chRe && chRe.id===id){ chRe = null; renderChRe(); } });
  // war es die letzte Nachricht: Übersicht zeigt „Nachricht gelöscht“
  if(last){ var L0 = {t:"Nachricht gelöscht", from:me, at:last.at, place:"", ph:false}; c.last = L0; ref.update({last:L0}).catch(function(){}); }
  renderChMsgs(false); chMetaUpd(); }
function chDelBub(m, mine, tm){ return "<div class=\"ch-bub ch-delm\">"+ic("ban", "ii")+"<i>"+(mine ? "Du hast diese Nachricht gelöscht." : "Diese Nachricht wurde gelöscht.")+"</i>"+tm+"</div>"; }
