/* ---------- Chat-Übersicht filtern (Ferdinand 19.12.2026, Entwurf B / Runde 2, Projektdateien chat-filter/runde-2.png) ----------
   - Kapseln unter der Suche wie in der iPhone-App: Alle · Ungelesen · Gruppen · Reisen (wischbar, scroll-snap).
   - Rechts daneben fest ein runder Filterknopf: kleine Glasliste am Knopf mit „Alle Chats“, „Favoriten“,
     Überschrift „Freundesgruppen“: „Enge Freunde“ (zuerst) und die eigenen Freundesgruppen, unten „Gruppen bearbeiten“.
   - Aktive Liste ersetzt die Kapsel „Alle“ durch „Name ×“ (× = zurück zu Alle); die anderen Kapseln grenzen zusätzlich ein.
   - Favoriten hängen NUR am Chat: privat in chcfg/{uid}/c/{chatId}.fav (08f-chat-privat.js, keine neue Regel).
     Markieren: Gedrückthalten auf der Zeile („Zu Favoriten“) und Chat-Info › „Zu Favoriten“. In der Liste kleiner grauer Stern.
   - Enge Freunde/Freundesgruppen hängen an der Person (users/{uid}/fgroups, „enge“ = feste ID, 05-export-offline.js);
     Filter zeigt die Zweier-Chats mit diesen Personen.
   Gefiltert: fixierte, normale und archivierte Chats in einer Liste, ohne Kreise und Archiv-Zeile (wie iPhone). */
var CHFC = "alle", CHFL = "";   // Kapsel (alle/unr/grp/trip) · Liste ("" | "fav" | "g:<Gruppen-ID>")
var CHF_CAPS = [["alle", "Alle"], ["unr", "Ungelesen"], ["grp", "Gruppen"], ["trip", "Reisen"]];
function chFav(c){ return !!cfgGet(c, "fav"); }
function chFavSet(cid, on){ if(!CH.byId[cid]) return; chCfgDo(cid, {fav:on ? true : chFV()}, "Favorit nicht gespeichert"); toast(on ? "Zu Favoriten hinzugefügt" : "Aus Favoriten entfernt", false); }
function chFlGroup(){ return CHFL.indexOf("g:")===0 ? fgGet(CHFL.slice(2)) : null; }
function chFlName(){ if(CHFL==="fav") return "Favoriten"; var g = chFlGroup(); return g ? g.n : ""; }
function chCapOk(c, k){ return k==="unr" ? chUnread(c) : k==="grp" ? !!c.grp && !c.trip : k==="trip" ? !!c.trip : true; }
function chListOk(c, l){ if(!l) return true; if(l==="fav") return chFav(c);
  var g = l.indexOf("g:")===0 ? fgGet(l.slice(2)) : null; if(!g || c.grp) return false; return fgMem(g).indexOf(chOther(c)) > -1; }
function chFiltOn(){ return CHFC!=="alle" || !!CHFL; }
function chFiltList(){ return CH.list.filter(function(c){ return !chDelHid(c) && chCapOk(c, CHFC) && chListOk(c, CHFL); })
  .sort(function(a, b){ return ((b.last||{}).at || b.at || 0) - ((a.last||{}).at || a.at || 0); }); }
// Filter zurücksetzen (Reiter „Chats“ erneut antippen, Seite neu öffnen)
function chFiltReset(){ CHFC = "alle"; CHFL = ""; }
var CHFICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M3.5 6h13M6 10h8M8.5 14h3\"/></svg>";
function chFiltBarHTML(){ var nm = chFlName();
  var cap = function(k, t){ var on = k==="alle" ? (CHFC==="alle" && !nm) : CHFC===k;
    return "<button type=\"button\" class=\"chf-cap"+(on ? " on" : "")+"\" data-act=\"chfcap\" data-v=\""+k+"\" aria-pressed=\""+on+"\">"+esc(t)+"</button>"; };
  var first = nm ? "<button type=\"button\" class=\"chf-cap on chf-lst\" data-act=\"chflx\" aria-label=\""+esc(nm)+" – Filter aufheben\">"+(CHFL==="fav" ? icf("star", "chf-ci") : ic(CHFL==="g:enge" ? "engef" : "friends", "chf-ci"))+"<span>"+esc(nm)+"</span><i class=\"chf-x\">"+ic("close")+"</i></button>" : cap("alle", "Alle");
  return "<div class=\"chf-bar\"><div class=\"chf-caps\" role=\"group\" aria-label=\"Chats filtern\">"+first+CHF_CAPS.slice(1).map(function(x){ return cap(x[0], x[1]); }).join("")+"</div>"+
    "<button type=\"button\" class=\"chf-btn"+(CHFL ? " on" : "")+"\" data-act=\"chfmenu\" aria-haspopup=\"menu\" aria-label=\"Nach Favoriten oder Freundesgruppen filtern\">"+CHFICO+"</button></div>"; }
function chFiltMenuHTML(){ var me = chMe(); if(!me) return "";
  var cnt = function(l){ return CH.list.filter(function(c){ return !chDelHid(c) && chListOk(c, l); }).length; };
  var it = function(l, icn, t, fill){ var on = CHFL===l;
    return "<button type=\"button\" class=\"cfl-it\" data-act=\"chflist\" data-v=\""+esc(l)+"\" role=\"menuitemradio\" aria-checked=\""+on+"\"><span class=\"ai\">"+(fill ? icf(icn) : ic(icn))+"</span><span class=\"chf-t\">"+esc(t)+"</span>"+
      (on ? "<em class=\"chf-ok\">"+ic("ok")+"</em>" : l ? "<em class=\"chf-n\">"+cnt(l)+"</em>" : "")+"</button>"; };
  return it("", "comment", "Alle Chats")+it("fav", "star", "Favoriten")+
    "<div class=\"dc-dh chf-dh\">Freundesgruppen</div>"+fgAll().map(function(g){ return it("g:"+g.id, fgIsEnge(g) ? "engef" : "friends", g.n); }).join("")+
    "<button type=\"button\" class=\"cfl-it chf-ed\" data-act=\"chfgroups\" role=\"menuitem\"><span class=\"ai\">"+ic("edit")+"</span><span class=\"chf-t\">Gruppen bearbeiten</span></button>"; }
function chFiltBody(){ var L = chFiltList();
  if(!L.length){ var nm = chFlName(), t = CHFL==="fav" ? "Noch keine Favoriten" : CHFL==="g:enge" ? "Keine Chats mit engen Freunden" : nm ? "Keine Chats mit „"+nm+"“" : CHFC==="unr" ? "Alles gelesen" : CHFC==="grp" ? "Keine Gruppen" : "Keine Reisechats";
    var s = CHFL==="fav" ? "Halte einen Chat gedrückt und tippe auf „Zu Favoriten“." : CHFL==="g:enge" ? "Enge Freunde legst du im Profil einer Person fest." : "";
    return "<div class=\"ch-none chf-none\"><b>"+esc(t)+"</b>"+(s ? "<small>"+esc(s)+"</small>" : "")+"</div>"; }
  return "<div class=\"ls-list ch-list chf-list\">"+L.map(function(c, i){ return chListRow(c, i); }).join("")+"</div>"; }

// Kopf: Kapseln + Filterknopf unter der Suche (nur mit Chats, nicht auf Archiv/Anfragen; beim Suchen per CSS ausgeblendet, damit der Kopf gleich bleibt und das Feld den Fokus behält)
(function(){ var h0 = chListHead; chListHead = function(){ var h = h0.apply(this, arguments), me = chMe();
  if(!me || !CH.list.length || (CHARC && !chLsQ)) return h; var i = h.lastIndexOf("</div>"); return h.slice(0, i)+chFiltBarHTML()+h.slice(i); }; })();
// Liste: gefiltert statt Kreise/Archiv/Hauptliste
(function(){ var b0 = chListBody; chListBody = function(){ if(chMe() && !chLsQ && !CHARC && CH.list.length && chFiltOn()) return chFiltBody(); return b0.apply(this, arguments); }; })();
// Favorit an fixierten Kreisen (Ferdinand 20.12.2026): Stern klein vor dem Namen unter dem Kreis – nie am Kreis selbst
// (oben links Ungelesen-Zahl, unten rechts Online/Stumm) und vor dem Namen, damit er bei langen Namen nicht abgeschnitten wird
(function(){ var p0 = chPinsHTML; chPinsHTML = function(){ var h = p0.apply(this, arguments); if(!h) return h;
  return h.replace(/(data-v="([^"]*)"[^>]*>[\s\S]*?)<small>/g, function(m, pre, id){ var c = CH.byId[id.replace(/&amp;/g, "&")];
    return c && chFav(c) ? pre+"<small class=\"chf-fv\"><i class=\"chf-star\" aria-label=\"Favorit\">"+icf("star")+"</i>" : m; }); }; })();
// Favorit in der Zeile: kleiner grauer Stern hinter dem Namen
(function(){ var r0 = chListRow; chListRow = function(c){ var h = r0.apply(this, arguments); if(!c || !chFav(c)) return h;
  return h.replace("</b><small class=\"ch-when\">", "<i class=\"chf-star\" aria-label=\"Favorit\">"+icf("star")+"</i></b><small class=\"ch-when\">"); }; })();
// Gedrückt halten: „Zu Favoriten“ als erster Punkt
(function(){ var p0 = chPvHTML; chPvHTML = function(cid){ var h = p0.apply(this, arguments), c = CH.byId[cid] || {id:cid}, f = chFav(c);
  var row = "<button type=\"button\" class=\"ag-row chm-row\" data-act=\"chpvfav\" data-v=\""+esc(cid)+"\"><span>"+(f ? "Aus Favoriten entfernen" : "Zu Favoriten")+"</span><i>"+(f ? icf("star") : ic("star"))+"</i></button>";
  return h.replace("<div class=\"ag-grp chpv-menu\">", "<div class=\"ag-grp chpv-menu\">"+row); }; })();
// Chat-Info: Zeile „Zu Favoriten“ in der Insel mit Chat-Design (das Chat-Menü des geöffneten Chats)
(function(){ var i0 = chiInfoHTML; chiInfoHTML = function(){ var h = i0.apply(this, arguments), c = CH.byId[CHI.cid]; if(!c) return h; var f = chFav(c);
  var row = "<button type=\"button\" class=\"chi-row chi-fav\" data-act=\"chifav\"><span class=\"chi-ri\">"+(f ? icf("star") : ic("star"))+"</span><span class=\"chi-rt\">"+(f ? "Aus Favoriten entfernen" : "Zu Favoriten")+"</span></button>";
  var k = "<div class=\"chi-isl\"><button type=\"button\" class=\"chi-row\" data-act=\"chilook\""; var j = h.indexOf(k); if(j < 0) return h;
  return h.slice(0, j)+"<div class=\"chi-isl\">"+row+h.slice(j + "<div class=\"chi-isl\">".length); }; })();
// Seite neu öffnen: Filter zurück auf „Alle“
(function(){ var c0 = closeChPage; closeChPage = function(){ chFiltReset(); return c0.apply(this, arguments); }; })();
function chFiltSet(cap, lst){ if(cap!=null) CHFC = cap; if(lst!=null) CHFL = lst; closeJpMore(); renderCh(); var v = $("chView"); if(v && !chOpen && !chNewOn) v.scrollTop = 0; }
// Gruppen bearbeiten: Freunde-Seite auf „Gruppen“
function chFiltGroups(){ closeJpMore(); frShow("fol"); frMain = "grp"; refreshSettings(); }
