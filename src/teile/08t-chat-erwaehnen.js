/* ---------- @-Erwähnung in Gruppen (Ferdinand 25.12.2026, Messenger-Punkt 8), Web und iPhone gleich (Kern ChatErwaehnung.swift) ----------
   „@“ tippen → Liste der Mitglieder über der Eingabe, antippen setzt „@Name “ ein. Beim Senden zählt nur der Text: Steht „@Name“ eines
   Mitglieds darin (auch von Hand getippt oder aus dem Entwurf), bekommt die Nachricht mn = {uid: Name} und das Chat-Dokument
   mnt.{uid} = Zeitpunkt. Die erwähnte Person bekommt die Mitteilung auch bei stummer Gruppe (Functions: push-logik.js stumm/erwaehnt),
   in der Übersicht steht bis zum Lesen ein „@“. Archivierte Chats bleiben still. */
var CHERW = {L:[], i:0, von:-1};
function erwNm(u){ return chName(u).replace(/^@/, ""); }
function erwLeute(c){ var me = acct.user && acct.user.uid; return ((c && c.grp && c.members) || []).filter(function(u){ return u!==me && !isBlocked(u) && !chGone(u); }); }
function erwWort(ch){ return !!ch && /[0-9A-Za-zÀ-ɏ_]/.test(ch); }
// Welche Mitglieder nennt der Text? {uid: Name} oder null; längste Namen zuerst („@Anna Lena“ ist nicht „@Anna“)
function erwIn(cid, txt){ var c = CH.byId[cid], t = String(txt || ""), out = {}, n = 0; if(!c || !c.grp || t.indexOf("@") < 0) return null;
  erwLeute(c).map(function(u){ return {u:u, n:erwNm(u)}; }).filter(function(x){ return x.n; }).sort(function(a, b){ return b.n.length - a.n.length; }).forEach(function(x){ var s = "@"+x.n, k = -1;
    while((k = t.toLowerCase().indexOf(s.toLowerCase(), k + 1)) > -1){ if(erwWort(t.charAt(k - 1)) || erwWort(t.charAt(k + s.length))) continue;
      if(!out[x.u] && n < 32){ out[x.u] = t.substr(k + 1, x.n.length); n++; } t = t.slice(0, k)+Array(s.length + 1).join(" ")+t.slice(k + s.length); } });
  return n ? out : null; }
// vor dem Schreiben: Nachricht ergänzen; Rückgabe = Feld fürs Chat-Dokument
function erwSet(cid, msg){ var mn = msg.mn || erwIn(cid, msg.t); if(!mn) return {}; msg.mn = mn; var o = {}; Object.keys(mn).forEach(function(u){ o[u] = msg.at; }); return {mnt:o}; }
// Anzeige: „@Name“ hervorheben, nie in einem Link (html = Ausgabe von chLinkTxt)
function erwTxt(html, m){ if(!m.mn || typeof m.mn!=="object") return html; var L = Object.keys(m.mn).map(function(u){ return "@"+esc(String(m.mn[u] || "")); }).filter(function(s){ return s.length > 1; }).sort(function(a, b){ return b.length - a.length; });
  if(!L.length) return html; var re = new RegExp("("+L.map(function(s){ return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }).join("|")+")", "g"), inA = false;
  return html.split(/(<[^>]+>)/).map(function(s){ if(s.charAt(0)==="<"){ if(/^<a\b/i.test(s)) inA = true; else if(/^<\/a/i.test(s)) inA = false; return s; } return inA ? s : s.replace(re, "<b class=\"ch-mn\">$1</b>"); }).join(""); }
function erwNeu(c, L){ var me = acct.user && acct.user.uid; return !!(c && c.grp && L && L.at && c.mnt && c.mnt[me]===L.at); }
function erwUn(c){ var me = acct.user && acct.user.uid; return !!(c && c.grp && c.mnt && chUnread(c) && c.mnt[me] > chMyRead(c)); }
/* Liste über der Eingabe: liegt über dem Verlauf (nichts rückt), folgt jedem Buchstaben */
function erwScan(){ var i = $("chIn"), c = CH.byId[chOpen], bis = i ? i.selectionStart : 0, m = i && c && c.grp && i.selectionEnd===bis ? /(?:^|[\s(])@([^\s@]{0,30})$/.exec(i.value.slice(0, bis)) : null; if(!m){ erwZu(); return; }
  var q = ncQ(m[1]), L = erwLeute(c).map(function(u){ var n = norm(erwNm(u)); return {u:u, k:n.indexOf(q)}; }).filter(function(x){ return x.k > -1; });
  L.sort(function(a, b){ return (a.k ? 1 : 0) - (b.k ? 1 : 0) || erwNm(a.u).localeCompare(erwNm(b.u), "de"); });
  if(!L.length){ erwZu(); return; } CHERW = {L:L.map(function(x){ return x.u; }), i:0, von:bis - m[1].length - 1}; erwDraw(); }
function erwDraw(){ var b = $("chErwBox"); if(!b) return; b.innerHTML = "<div class=\"ch-erw\" role=\"listbox\" aria-label=\"Mitglied erwähnen\">"+CHERW.L.map(function(u, i){
    return "<button type=\"button\" role=\"option\" aria-selected=\""+(i===CHERW.i)+"\" class=\"ch-erwr"+(i===CHERW.i ? " on" : "")+"\" data-act=\"cherw\" data-u=\""+esc(u)+"\">"+chAv(u, "ch-av")+"<span class=\"ch-erwn\">"+esc(erwNm(u))+"</span></button>"; }).join("")+"</div>"; b.hidden = false; }
function erwZu(){ CHERW = {L:[], i:0, von:-1}; var b = $("chErwBox"); if(b && !b.hidden){ b.hidden = true; b.innerHTML = ""; } }
function erwPick(u){ var i = $("chIn"), von = CHERW.von; if(!i || von < 0 || !u) return; var bis = i.selectionStart, s = "@"+erwNm(u)+" "; i.value = i.value.slice(0, von)+s+i.value.slice(bis).replace(/^ /, "");
  erwZu(); try { i.focus({preventScroll:true}); i.setSelectionRange(von + s.length, von + s.length); } catch(e){} chGrow(); chCompUpd(); chDrSave(); }
document.addEventListener("input", function(e){ if(e.target && e.target.id==="chIn") erwScan(); });
document.addEventListener("focusout", function(e){ if(e.target && e.target.id==="chIn") setTimeout(function(){ var i = $("chIn"); if(document.activeElement!==i) erwZu(); }, 150); });
document.addEventListener("mousedown", function(e){ if(e.target && e.target.closest && e.target.closest(".ch-erw")) e.preventDefault(); }, true);   // Tastatur bleibt offen
document.addEventListener("keydown", function(e){ if(!CHERW.L.length || !e.target || e.target.id!=="chIn" || e.isComposing) return; var n = CHERW.L.length;
  if(e.key==="ArrowDown" || e.key==="ArrowUp"){ CHERW.i = (CHERW.i + (e.key==="ArrowDown" ? 1 : n - 1)) % n; erwDraw(); var o = document.querySelector(".ch-erwr.on"); if(o) o.scrollIntoView({block:"nearest"}); }
  else if(e.key==="Enter" || e.key==="Tab") erwPick(CHERW.L[CHERW.i]); else if(e.key==="Escape") erwZu(); else return;
  e.preventDefault(); e.stopImmediatePropagation(); }, true);
