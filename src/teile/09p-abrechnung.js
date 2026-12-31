/* ---------- Abrechnung je Reise (Ferdinand 19.12.2026, Entwurf A „Ruhige Inseln“, Konzept Projektdateien abrechnung/konzept.md) ----------
   Mitreisende erfassen Ausgaben (mehrere Währungen, fester Kurs je Reise), teilen sie gleich, nach Beträgen, Prozent oder Anteilen auf
   und sehen Salden und „wer zahlt wem“. Die App bewegt kein Geld: Begleichen = abhaken (Zahlung art 'z'), optional PayPal.me-Link.
   Daten: trips/{reise}/kosten/{id} und kosten/_cfg (Regeln (26), docs/DATENMODELL.md › „Abrechnung rechnen“), Belege in Storage
   trips/{reise}/belege/{id}_{n}. Beobachter sehen nichts. Ändern/Löschen: Ersteller, Admins, Besitzer. Abgeschlossen (zu) = gesperrt.
   Bereiche von unten: #kstPop (Übersicht), #kstEd (Ausgabe), #kstBg (Begleichen), #kstSet (Einstellungen) – alle über buPop (Block 2 Nr. 7). */
var KST = null;           // {id, g, L:{docId: daten}, cfg:{}, un, ok}
var KSTMEM = {};          // ohne Firestore (Tests, abgemeldet): Daten im Speicher je Reise
var KSTED = null;         // Ausgabe im Bearbeiten
var KSTBG = null;         // Begleichen: {sel:{"wer|an wen|Cent":true}} – nicht nach Zeilennummer, die Liste ändert sich mit jeder Zahlung
var KSTW = ["EUR","USD","GBP","CHF","DKK","SEK","NOK","PLN","CZK","HUF","JPY","THB","AUD","CAD","TRY","MXN","ISK"];
var KSTSYM = {EUR:"€", USD:"$", GBP:"£", JPY:"¥", CHF:"CHF", THB:"฿", TRY:"₺"};
var KSTMODE = [["g","Gleich"],["b","Beträge"],["p","Prozent"],["a","Anteile"]];
function kstMe(){ return acct.user ? acct.user.uid : "ich"; }
function kstOkTrip(id){ var t = S.trips[id]; return !!(t && !t.arch && !t.ziel && !isViewerOf(gidFor(id)) && !isViewerOf(id)); }
function kstMoney(c, w){ var neg = c < 0, v = Math.abs(c) / 100, s = v.toLocaleString("de-DE", {minimumFractionDigits:w==="JPY" ? 0 : 2, maximumFractionDigits:w==="JPY" ? 0 : 2});
  return (neg ? "−" : "")+s+"\u00a0"+(KSTSYM[w] || w); }
// Betragsfeld: „12+8,50“, „1.234,5“ → Cent (oder NaN)
function kstParse(s){ s = String(s || "").replace(/\s/g, "").replace(/[€$£¥]/g, ""); if(!s) return NaN;
  var parts = s.split(/(?=[+-])/), sum = 0;
  for(var i = 0; i < parts.length; i++){ var p = parts[i], sg = 1; if(p[0]==="+"){ p = p.slice(1); } else if(p[0]==="-"){ sg = -1; p = p.slice(1); }
    if(/,/.test(p)) p = p.replace(/\./g, "").replace(",", "."); else if(/^\d{1,3}(\.\d{3})+$/.test(p)) p = p.replace(/\./g, "");
    if(!/^\d*\.?\d+$/.test(p) && !/^\d+\.$/.test(p)) return NaN; sum += sg * parseFloat(p); }
  return Math.round(sum * 100); }
function kstNum(s){ s = String(s == null ? "" : s).trim().replace(",", "."); return s==="" || !isFinite(+s) ? NaN : +s; }

/* ---------- Personen ---------- */
function kstPeople(){ if(!KST) return []; var g = KST.g, m = META[g] || META[KST.id], vw = m ? (m.viewers || []) : [], me = kstMe();
  var us = m && m.members ? m.members.filter(function(u){ return vw.indexOf(u) < 0; }) : [me]; if(us.indexOf(me) < 0) us.unshift(me);
  var gs = Object.keys(KST.cfg.g || {}).sort().map(function(k){ return k; });
  return us.concat(gs); }
function kstName(p){ if(p===kstMe()) return "Du"; var gg = KST && KST.cfg.g && KST.cfg.g[p]; if(gg) return gg.n || "Gast"; return rsName(KST.g, p) || "Mitreisende/r"; }
function kstInit(p){ var n = p===kstMe() ? ((typeof PROF==="object" && PROF && PROF.name) || (acct.user && acct.user.email) || "Ich") : kstName(p); return esc(String(n || "?").trim().replace(/^@/, "").charAt(0).toUpperCase() || "?"); }
function kstAv(p){ return "<span class=\"kst-av"+(p===kstMe() ? " me" : "")+(/^g_/.test(p) ? " gast" : "")+"\">"+kstInit(p)+"</span>"; }
function kstAdmin(){ var g = KST.g; return typeof isOwnerOf==="function" && (isOwnerOf(g) || isOwnerOf(KST.id)) || typeof isAdminOf==="function" && (isAdminOf(g) || isAdminOf(KST.id)) || !META[g]; }
function kstCanEdit(e){ return !KST.cfg.zu && (!e || e.cr===kstMe() || kstAdmin()); }

/* ---------- Rechnen (gleich in der iPhone-App, docs/DATENMODELL.md) ---------- */
// Reihenfolge für den Cent-Rest: Zahler zuerst, dann nach Name
function kstOrder(parts, payer){ return parts.slice().sort(function(a, b){ if(a===payer) return -1; if(b===payer) return 1; return kstName(a).localeCompare(kstName(b), "de"); }); }
function kstEven(rest, ps, out){ var n = ps.length; if(!n) return rest; var base = Math.floor(rest / n), r = rest - base * n;
  ps.forEach(function(p, i){ out[p] = (out[p] || 0) + base + (i < r ? 1 : 0); }); return 0; }
// b Cent, parts = Teilnehmer, m Art, v Eingaben fixierter Personen → {s:{p: Cent}, offen}
function kstShares(b, parts, m, v, payer){ var s = {}, ps = kstOrder(parts, payer), fx = [], fr = [];
  v = v || {}; if(!ps.length || !(b > 0)) return {s:s, offen:b || 0};
  if(m==="g"){ kstEven(b, ps, s); return {s:s, offen:0}; }
  if(m==="a"){ var tot = 0, w = {}; ps.forEach(function(p){ w[p] = v[p] != null && v[p] >= 0 ? v[p] : 1; tot += w[p]; });
    if(!(tot > 0)) return {s:s, offen:b}; var used = 0; ps.forEach(function(p){ s[p] = Math.floor(b * w[p] / tot); used += s[p]; });
    var r = b - used, wp = ps.filter(function(p){ return w[p] > 0; }); for(var i = 0; r > 0 && wp.length; i++, r--) s[wp[i % wp.length]]++;
    ps.forEach(function(p){ if(!s[p]) delete s[p]; }); return {s:s, offen:0}; }
  ps.forEach(function(p){ if(v[p] != null && isFinite(v[p])) fx.push(p); else fr.push(p); });
  var sum = 0; fx.forEach(function(p){ var c = m==="p" ? Math.round(b * v[p] / 10000) : Math.round(v[p]); s[p] = c; sum += c; });
  var rest = b - sum;
  if(fr.length && rest >= 0){ kstEven(rest, fr, s); rest = 0; }
  else if(!fr.length && m==="p" && fx.reduce(function(a, p){ return a + v[p]; }, 0)===10000 && rest !== 0){   // 100 %: Rundungsrest in Reihenfolge
    var st = rest > 0 ? 1 : -1; for(var j = 0; rest !== 0; j++){ s[fx[j % fx.length]] += st; rest -= st; } }
  Object.keys(s).forEach(function(p){ if(!s[p]) delete s[p]; });
  return {s:s, offen:rest}; }
function kstRate(w){ var kw = KST.cfg.kw || "EUR"; if(w===kw) return 1; var r = (KST.cfg.ku || {})[w]; return r > 0 ? r : 0; }
function kstEntries(){ return Object.keys(KST.L).filter(function(k){ return k!=="_cfg"; }).map(function(k){ var e = KST.L[k]; e.__id = k; return e; }); }
// Salden in Cent der Reisewährung: + bekommt, − schuldet
function kstBal(){ var B = {}, tot = 0, mine = 0, me = kstMe(), add = function(p, c){ B[p] = (B[p] || 0) + c; };
  kstPeople().forEach(function(p){ B[p] = 0; });
  kstEntries().forEach(function(e){ var r = kstRate(e.w); if(!r) return;
    if(e.art==="z"){ var c = Math.round(e.b * r); add(e.p, c); add(e.an, -c); return; }
    var sum = 0; Object.keys(e.s || {}).forEach(function(p){ var c = Math.round(e.s[p] * r); add(p, -c); sum += c; if(p===me) mine += c; });
    add(e.p, sum); tot += sum; });
  return {B:B, tot:tot, mine:mine}; }
// wer zahlt wem: größter Schuldner an größten Gläubiger
function kstSettle(B){ var d = [], c = [], out = [];
  Object.keys(B).forEach(function(p){ if(B[p] < 0) d.push([p, -B[p]]); else if(B[p] > 0) c.push([p, B[p]]); });
  for(var n = 0; n < 200 && d.length && c.length; n++){ d.sort(function(a, b){ return b[1]-a[1]; }); c.sort(function(a, b){ return b[1]-a[1]; });
    var x = Math.min(d[0][1], c[0][1]); out.push({p:d[0][0], an:c[0][0], b:x}); d[0][1] -= x; c[0][1] -= x;
    if(!d[0][1]) d.shift(); if(!c[0][1]) c.shift(); }
  return out; }
function kstMissingRates(){ var m = {}; kstEntries().forEach(function(e){ if(!kstRate(e.w)) m[e.w] = 1; }); return Object.keys(m); }

/* ---------- Daten ---------- */
function kstCol(){ return fbDb && acct.user ? fbDb.collection("trips").doc(KST.g).collection("kosten") : null; }
// Einträge anderer: Währung nur als drei Großbuchstaben, Reisetag nur als ganze Zahl (beides steht ungeprüft in der Anzeige)
function kstRein(e){ e = e || {}; ["w", "kw"].forEach(function(k){ if(e[k]!==undefined && !/^[A-Z]{3}$/.test(e[k])) e[k] = "EUR"; }); if(e.tag!==undefined && !(e.tag > 0 && e.tag===Math.floor(e.tag))) delete e.tag; return e; }
function kstWatch(){ var col = kstCol();
  if(!col){ var M = KSTMEM[KST.g] || (KSTMEM[KST.g] = {}); KST.L = M; KST.cfg = M._cfg || {kw:"EUR"}; KST.ok = true; return; }
  KST.un = col.onSnapshot(function(q){ if(!KST) return; var L = {}; q.forEach(function(d){ L[d.id] = kstRein(d.data()); }); KST.L = L; KST.cfg = L._cfg || {kw:"EUR"}; KST.ok = true; kstRenderAll(); },
    function(e){ if(KST){ KST.err = (e && e.message) || "Fehler"; KST.ok = true; kstRenderAll(); } }); }
function kstSet(id, d){ var col = kstCol(); if(!col){ KST.L[id] = d; if(id==="_cfg") KST.cfg = d; kstRenderAll(); return Promise.resolve(); }
  return kstWeiter(col.doc(id).set(d).catch(function(e){ toast("Nicht gespeichert: "+((e && e.message) || "Fehler"), false); throw e; })); }
// Ohne (gutes) Netz antwortet der Server erst später; der Eintrag steht aber schon in der Warteschlange und in der Anzeige → nicht darauf warten (31.12.2026)
function kstWeiter(p){ return Promise.race([p, new Promise(function(res){ setTimeout(res, navigator.onLine ? 2500 : 0); })]); }
function kstSpaeter(t){ return navigator.onLine ? t : t+", wird gesendet, sobald du wieder Internet hast"; }
function kstDelDoc(id){ var col = kstCol(); if(!col){ delete KST.L[id]; kstRenderAll(); return Promise.resolve(); }
  return kstWeiter(col.doc(id).delete().catch(function(e){ toast("Nicht gelöscht: "+((e && e.message) || "Fehler"), false); })); }
function kstCfgPatch(p){ var c = Object.assign({}, KST.cfg, p); if(!c.kw) c.kw = "EUR"; Object.keys(c).forEach(function(k){ if(c[k]===undefined) delete c[k]; });
  // nur das Geänderte schreiben: Kurs, Gast und PayPal-Name, die zwei gleichzeitig eintragen, bleiben beide (31.12.2026)
  var alt = KST.cfg, col = kstCol(), weg = col && window.firebase && window.firebase.firestore && window.firebase.firestore.FieldValue.delete, d = {kw:c.kw};
  KST.cfg = c; if(!col || !weg) return kstSet("_cfg", c);
  Object.keys(p).forEach(function(k){ var n = c[k], o = alt[k]; if(n===undefined){ if(o!==undefined) d[k] = weg(); return; }
    if(!n || typeof n!=="object"){ d[k] = n; return; } o = o || {}; var m = {}, any = false;
    Object.keys(n).forEach(function(x){ if(JSON.stringify(n[x])!==JSON.stringify(o[x])){ m[x] = n[x]; any = true; } }); Object.keys(o).forEach(function(x){ if(!(x in n)){ m[x] = weg(); any = true; } });
    if(any) d[k] = m; });
  return kstWeiter(col.doc("_cfg").set(d, {merge:true}).catch(function(e){ toast("Nicht gespeichert: "+((e && e.message) || "Fehler"), false); throw e; })); }
function kstNewId(){ return "k"+Date.now().toString(36)+Math.random().toString(36).slice(2, 7); }

/* ---------- Übersicht ---------- */
function kstOpen(id){ if(!kstOkTrip(id)) return; if(KST && KST.id!==id) kstClose();
  if(!KST){ KST = {id:id, g:acct.user ? gidFor(id) : id, L:{}, cfg:{kw:"EUR"}, ok:false}; kstWatch(); } kstRender(); }
/* Plus auf der Karte › „Ausgabe hinzufügen“ (Ferdinand 20.12.2026): Abrechnung öffnen und gleich die neue Ausgabe darüber, sobald Kurse/Gäste geladen sind */
function kstQuick(id){ if(!kstOkTrip(id)) return; kstOpen(id); var n = 0;
  (function go(){ if(!KST || KST.id!==id) return; if(KST.ok || KST.err || ++n > 50){ if(!KST.cfg.zu && !KST.err) kstEdOpen(""); return; } setTimeout(go, 100); })(); }
function kstClose(){ if(KST && KST.un) KST.un(); KST = null; KSTED = null; KSTBG = null; ["kstPop","kstEd","kstBg","kstSet"].forEach(function(x){ var el = $(x); if(el) el.hidden = true; }); }
function kstRenderAll(){ if(!KST) return; kstRender(); if(KSTBG && $("kstBg") && !$("kstBg").hidden) kstBgRender(); if($("kstSet") && !$("kstSet").hidden){ var af = document.activeElement;
    if(af && af.tagName==="INPUT" && $("kstSet").contains(af)){ if(!KST.w8){ KST.w8 = 1; af.addEventListener("blur", function(){ setTimeout(function(){ if(KST){ KST.w8 = 0; kstRenderAll(); } }, 60); }, {once:true}); } }   // nicht mitten in eine Eingabe hinein neu zeichnen
    else kstSetRender(); } }
function kstRender(){ if(!KST) return; var t = S.trips[KST.id]; if(!t){ kstClose(); return; }
  var el = buPop("kstPop", kstClose), kw = KST.cfg.kw || "EUR", es = kstEntries(), A = es.filter(function(e){ return e.art==="a"; }), me = kstMe();
  var bal = kstBal(), mb = bal.B[me] || 0, sc = el.querySelector(".pop-card"), st = sc && !el.hidden ? sc.scrollTop : 0;
  var h = "<div class=\"pop-card kst-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Abrechnung\">"+
    "<div class=\"pop-head\"><h4>Abrechnung<small>"+esc(t.name || "Reise")+" · "+A.length+(A.length===1 ? " Ausgabe" : " Ausgaben")+"</small></h4>"+
    "<button type=\"button\" class=\"x\" data-act=\"kstx\" aria-label=\"Schließen\">×</button></div>";
  if(!KST.ok) h += "<p class=\"kst-leer\">Lädt …</p>";
  else if(KST.err) h += "<p class=\"kst-leer\">Abrechnung konnte nicht geladen werden.</p>";
  else {
    if(KST.cfg.zu) h += "<div class=\"kst-zu\">"+ic("lock")+"<span><b>Abgeschlossen</b><small>Alles ist beglichen. Änderungen sind gesperrt.</small></span>"+(kstAdmin() ? "<button type=\"button\" data-act=\"kstreopen\">Wieder öffnen</button>" : "")+"</div>";
    var miss = kstMissingRates(); if(miss.length) h += "<button type=\"button\" class=\"kst-warn\" data-act=\"kstsetopen\">Kurs fehlt für "+esc(miss.join(", "))+" – jetzt eintragen ›</button>";
    h += "<div class=\"kst-isl kst-sum\"><div><small>Gesamtkosten</small><b data-kst=\"tot\">"+kstMoney(bal.tot, kw)+"</b><em>dein Anteil "+kstMoney(bal.mine, kw)+"</em></div>"+
      "<div><small>"+(mb > 0 ? "Du bekommst" : mb < 0 ? "Du schuldest" : "Dein Saldo")+"</small><b class=\""+(mb > 0 ? "pos" : mb < 0 ? "neg" : "")+"\" data-kst=\"me\">"+kstMoney(Math.abs(mb), kw)+"</b><em>"+(mb ? "" : "ausgeglichen")+"</em></div></div>";
    var ps = kstPeople().filter(function(p){ return p!==me; });
    if(ps.length){ h += "<div class=\"kst-lbl\"><span>Salden</span><button type=\"button\" data-act=\"kstbg\">Begleichen ›</button></div><div class=\"kst-isl\">"+ps.map(function(p){ var b = bal.B[p] || 0;
        return "<div class=\"kst-row\">"+kstAv(p)+"<span class=\"kst-rt\"><b>"+esc(kstName(p))+"</b></span><span class=\"kst-rv\">"+(b > 0 ? "bekommt <b class=\"pos\">"+kstMoney(b, kw)+"</b>" : b < 0 ? "schuldet <b>"+kstMoney(-b, kw)+"</b>" : "<span class=\"kst-leise\">ausgeglichen</span>")+"</span></div>"; }).join("")+"</div>"; }
    // Ausgaben nach Tag (neueste zuerst), Zahlungen unter „Bezahlt“
    if(!A.length) h += "<p class=\"kst-leer\">Noch keine Ausgaben. Trag ein, was jemand für die Gruppe bezahlt hat – die App rechnet aus, wer wem was schuldet.</p>";
    var grp = {}; A.forEach(function(e){ var k = e.tag ? "t"+String(e.tag).padStart(3, "0") : "d"+(e.d || 0); (grp[k] = grp[k] || []).push(e); });
    Object.keys(grp).sort(function(a, b){ return (grp[b][0].tag || 0) - (grp[a][0].tag || 0) || (grp[b][0].d || 0) - (grp[a][0].d || 0); }).forEach(function(k){ var L = grp[k].sort(function(a, b){ return (b.d || 0) - (a.d || 0) || (b.at || 0) - (a.at || 0); }), e0 = L[0];
      var dsum = L.reduce(function(a, e){ return a + Math.round(e.b * (kstRate(e.w) || 0)); }, 0);
      h += "<div class=\"kst-dh\">"+(e0.tag ? "<i style=\"background:var(--c"+(((e0.tag-1)%7)+1)+")\">"+e0.tag+"</i>" : "")+"<b>"+esc(kstDay(e0.d))+"</b>"+(e0.tag ? "<span>Tag "+e0.tag+"</span>" : "")+"<em>"+kstMoney(dsum, kw)+"</em></div><div class=\"kst-isl\">"+
        L.map(function(e){ var my = (e.s || {})[me] || 0, r = kstRate(e.w), cv = r ? Math.round(e.b * r) : 0, ung = e.m!=="g";
          return "<button type=\"button\" class=\"kst-row kst-e\" data-act=\"kstedit\" data-k=\""+esc(e.__id)+"\"><span class=\"kst-ci\">"+kstCatIc(e.cat)+"</span><span class=\"kst-rt\"><b>"+esc(e.t || "Ausgabe")+"</b><small>"+(e.p===me ? "Du hast bezahlt" : esc(kstName(e.p))+" hat bezahlt")+(ung ? " · ungleich" : "")+((e.bel || []).length ? " · Beleg" : "")+"</small></span>"+
            "<span class=\"kst-rv\">"+(e.w!==kw ? "<small class=\"kst-orig\">"+kstMoney(e.b, e.w)+"</small> " : "")+"<b>"+(r ? kstMoney(cv, kw) : kstMoney(e.b, e.w))+"</b><small>"+(my ? "Dein Anteil "+kstMoney(r ? Math.round(my * r) : my, r ? kw : e.w) : "ohne dich")+"</small></span></button>"; }).join("")+"</div>"; });
    var Z = es.filter(function(e){ return e.art==="z"; }).sort(function(a, b){ return (b.d || 0) - (a.d || 0); });
    if(Z.length) h += "<div class=\"kst-lbl\"><span>Bezahlt</span></div><div class=\"kst-isl\">"+Z.map(function(z){ var can = kstCanEdit(z);
        return "<div class=\"kst-row\">"+kstAv(z.p)+"<span class=\"kst-rt\"><b>"+esc(kstName(z.p))+" → "+esc(kstName(z.an))+"</b><small>"+esc(kstDay(z.d))+"</small></span><span class=\"kst-rv\"><b>"+kstMoney(z.b, z.w)+"</b></span>"+
          (can ? "<button type=\"button\" class=\"kst-zx\" data-act=\"kstzdel\" data-k=\""+esc(z.__id)+"\" aria-label=\"Zahlung entfernen\">"+ic("close")+"</button>" : "")+"</div>"; }).join("")+"</div>";
    h += "<div class=\"kst-lbl\"><span>Einstellungen</span></div><div class=\"kst-isl\"><button type=\"button\" class=\"kst-row\" data-act=\"kstsetopen\"><span class=\"kst-ci\">"+ic("globe")+"</span><span class=\"kst-rt\"><b>Währung, Kurse, Gäste</b><small>"+esc(kw)+(Object.keys(KST.cfg.ku || {}).length ? " · "+Object.keys(KST.cfg.ku).join(", ") : "")+(Object.keys(KST.cfg.g || {}).length ? " · "+Object.keys(KST.cfg.g).length+(Object.keys(KST.cfg.g).length===1 ? " Gast" : " Gäste") : "")+"</small></span><em class=\"chev\">›</em></button></div>";
    h += "<p class=\"kst-hint\">"+ic("info")+"Die App bewegt kein Geld. Sie rechnet nur und merkt sich, was bezahlt ist.</p>";
  }
  if(KST.ok && !KST.err && !KST.cfg.zu) h += "<div class=\"kst-foot\"><button type=\"button\" class=\"kst-go\" data-act=\"kstadd\">"+ic("plus")+"Ausgabe hinzufügen</button></div>";
  buShow(el, h+"</div>"); sc = el.querySelector(".pop-card"); if(sc) sc.scrollTop = st; }
function kstDay(d){ if(!d) return ""; var x = new Date(d); return x.toLocaleDateString("de-DE", {weekday:"short", day:"numeric", month:"short"}); }
function kstCatIc(c){ var m = {essen:"comment", cafe:"comment", bar:"comment", hotel:"hotel", kultur:"trip", sight:"trip", shop:"save", erlebnis:"star", event:"event", fahrt:"route", sonst:"note"}; return ic(m[c] || "note"); }
var KSTCAT = [["essen","Essen & Trinken"],["hotel","Unterkunft"],["fahrt","Fahrt & Transport"],["kultur","Eintritt & Kultur"],["shop","Einkauf"],["erlebnis","Erlebnis"],["sonst","Sonstiges"]];

/* ---------- Ausgabe hinzufügen / bearbeiten ---------- */
function kstTagOf(d){ var t = S.trips[KST.id]; if(!t || !parseD(t.start)) return 0; var k = keyD(new Date(Date.UTC(new Date(d).getFullYear(), new Date(d).getMonth(), new Date(d).getDate())));
  if(k < t.start || (t.end && k > t.end)) return 0; return Math.round((parseD(k) - parseD(t.start)) / 864e5) + 1; }
function kstToday(){ var n = new Date(); return new Date(n.getFullYear(), n.getMonth(), n.getDate(), 12).getTime(); }
function kstEdOpen(kid){ if(!KST) return; var e = kid ? KST.L[kid] : null, me = kstMe();
  if(e){ KSTED = {k:kid, t:e.t || "", amt:(e.b / 100).toLocaleString("de-DE", {minimumFractionDigits:2, maximumFractionDigits:2}).replace(/\./g, ""), b:e.b, w:e.w, p:e.p, d:e.d || kstToday(), cat:e.cat || "", m:e.m || "g",
      v:Object.assign({}, e.v || {}), on:{}, bel:(e.bel || []).slice(), neu:[], cr:e.cr, at:e.at};
    Object.keys(e.s || {}).forEach(function(p){ KSTED.on[p] = true; }); if(e.m==="a") Object.keys(e.v || {}).forEach(function(p){ KSTED.on[p] = e.v[p] > 0; }); }
  else { KSTED = {k:"", t:"", amt:"", b:NaN, w:KST.cfg.kw || "EUR", p:me, d:kstToday(), cat:"", m:"g", v:{}, on:{}, bel:[], neu:[]};
    kstPeople().forEach(function(p){ KSTED.on[p] = true; }); }
  kstEdRender(); }
function kstEdClose(){ KSTED = null; var el = $("kstEd"); if(el) el.hidden = true; }
function kstEdParts(){ return kstPeople().filter(function(p){ return KSTED.on[p]; }).concat(Object.keys(KSTED.on).filter(function(p){ return KSTED.on[p] && kstPeople().indexOf(p) < 0; })); }
function kstEdCalc(){ var E = KSTED, parts = kstEdParts(), v = {};
  if(E.m!=="g") parts.forEach(function(p){ if(E.v[p] != null && isFinite(E.v[p])) v[p] = E.v[p]; });
  return kstShares(E.b, parts, E.m, v, E.p); }
// Eingabe je Person in der Einheit der Art: Beträge Cent, Prozent ×100, Anteile Zahl
function kstVIn(m, raw){ if(m==="b"){ var c = kstParse(raw); return isFinite(c) ? c : NaN; } var n = kstNum(raw); if(!isFinite(n) || n < 0) return NaN; return m==="p" ? Math.round(n * 100) : n; }
function kstVOut(m, v){ if(v == null || !isFinite(v)) return ""; if(m==="b") return (v / 100).toLocaleString("de-DE", {minimumFractionDigits:2, maximumFractionDigits:2}).replace(/\./g, ""); if(m==="p") return String(+(v / 100).toFixed(2)).replace(".", ","); return String(v).replace(".", ","); }
function kstUnit(m, w){ return m==="b" || m==="g" ? (KSTSYM[w] || w) : m==="p" ? "%" : "×"; }
function kstEdRender(){ if(!KST || !KSTED) return; var E = KSTED, el = buPop("kstEd", kstEdClose), kw = KST.cfg.kw || "EUR", ro = !kstCanEdit(E.k ? KST.L[E.k] : null);
  var ws = [kw].concat(Object.keys(KST.cfg.ku || {})).concat(KSTW).filter(function(w, i, a){ return a.indexOf(w)===i; });
  var r = kstRate(E.w), conv = E.w!==kw && isFinite(E.b) && E.b > 0 ? (r ? "≈ "+kstMoney(Math.round(E.b * r), kw)+" · Kurs "+String(r).replace(".", ",") : "Kurs für "+E.w+" fehlt – beim Speichern eintragen") : "";
  var dk = new Date(E.d), dv = dk.getFullYear()+"-"+String(dk.getMonth()+1).padStart(2, "0")+"-"+String(dk.getDate()).padStart(2, "0"), tg = kstTagOf(E.d);
  var h = "<div class=\"pop-card kst-card kst-edc\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+(E.k ? "Ausgabe" : "Ausgabe hinzufügen")+"\">"+buHead(E.k ? "Ausgabe" : "Ausgabe hinzufügen", "data-act=\"kstedx\"")+
    "<fieldset class=\"kst-fs\""+(ro ? " disabled" : "")+">"+
    "<div class=\"kst-amt\"><input id=\"kstAmt\" inputmode=\"decimal\" autocomplete=\"off\" placeholder=\"0,00\" aria-label=\"Betrag\" value=\""+esc(E.amt)+"\">"+
      "<label class=\"kst-w\"><select id=\"kstW\" aria-label=\"Währung\">"+ws.map(function(w){ return "<option"+(w===E.w ? " selected" : "")+">"+w+"</option>"; }).join("")+"</select><span>"+esc((KSTSYM[E.w] && KSTSYM[E.w]!==E.w ? KSTSYM[E.w]+" " : "")+E.w)+"</span>"+ic("chev")+"</label></div>"+
    "<p class=\"kst-conv\" id=\"kstConv\">"+(/[+-]/.test(E.amt.replace(/^-/, "")) && isFinite(E.b) ? "gerechnet aus "+esc(E.amt)+" = "+kstMoney(E.b, E.w)+(conv ? " · " : "") : "")+esc(conv)+"</p>"+
    "<input id=\"kstT\" class=\"kst-tt\" maxlength=\"120\" placeholder=\"Wofür? z. B. Abendessen\" aria-label=\"Wofür\" value=\""+esc(E.t)+"\">"+
    "<div class=\"kst-isl kst-form\">"+
      "<label class=\"kst-row\"><span class=\"kst-rt\"><b>Bezahlt von</b></span><select id=\"kstP\">"+kstPeople().map(function(p){ return "<option value=\""+esc(p)+"\""+(p===E.p ? " selected" : "")+">"+esc(kstName(p))+"</option>"; }).join("")+"</select>"+ic("chev")+"</label>"+
      "<label class=\"kst-row\"><span class=\"kst-rt\"><b>Datum</b></span>"+(tg ? "<i class=\"kst-tag\" style=\"background:var(--c"+(((tg-1)%7)+1)+")\">"+tg+"</i>" : "")+"<input id=\"kstD\" type=\"date\" value=\""+dv+"\"></label>"+
      "<div class=\"kst-row kst-two\"><label><span class=\"kst-ci\">"+kstCatIc(E.cat)+"</span><select id=\"kstC\" aria-label=\"Kategorie\"><option value=\"\">Kategorie</option>"+KSTCAT.map(function(c){ return "<option value=\""+c[0]+"\""+(c[0]===E.cat ? " selected" : "")+">"+c[1]+"</option>"; }).join("")+"</select></label>"+
        "<label class=\"kst-bel\"><span class=\"kst-ci\">"+ic("camera")+"</span><span>Beleg<small>"+(E.bel.length + E.neu.length ? (E.bel.length + E.neu.length)+" Foto"+(E.bel.length + E.neu.length===1 ? "" : "s") : "optional")+"</small></span><input id=\"kstB\" type=\"file\" accept=\"image/*\" hidden></label></div>"+
    "</div>"+
    (E.bel.length || E.neu.length ? "<div class=\"kst-bels\">"+E.bel.map(function(f, i){ return "<span><img src=\"st:trips/"+esc(KST.g)+"/belege/"+esc(f)+"\" alt=\"Beleg\">"+(ro ? "" : "<button type=\"button\" data-act=\"kstbelx\" data-i=\""+i+"\" aria-label=\"Beleg entfernen\">×</button>")+"</span>"; }).join("")+
      E.neu.map(function(d, i){ return "<span><img src=\""+imgQ(d)+"\" alt=\"Neuer Beleg\"><button type=\"button\" data-act=\"kstbelx\" data-n=\""+i+"\" aria-label=\"Beleg entfernen\">×</button></span>"; }).join("")+"</div>" : "")+
    "<div class=\"kst-lbl\"><span>Aufteilung</span><em id=\"kstNP\">"+kstEdParts().length+" von "+kstPeople().length+(kstPeople().length===1 ? " Person" : " Personen")+"</em></div>"+
    "<div class=\"seg kst-seg\" role=\"tablist\">"+KSTMODE.map(function(m){ return "<button type=\"button\" role=\"tab\" data-act=\"kstmode\" data-v=\""+m[0]+"\" aria-pressed=\""+(E.m===m[0])+"\">"+m[1]+"</button>"; }).join("")+"</div>"+
    "<div class=\"kst-isl kst-pp\" id=\"kstPP\">"+kstPeople().map(function(p){ return kstPRow(p); }).join("")+"</div>"+
    "</fieldset>"+
    (E.k && !ro ? "<button type=\"button\" class=\"kst-del\" data-act=\"kstedel\">Ausgabe löschen</button>" : "")+
    (ro ? "<p class=\"kst-hint\">"+ic("lock")+(KST.cfg.zu ? "Die Abrechnung ist abgeschlossen." : "Ändern können nur, wer die Ausgabe eingetragen hat, Admins und der Besitzer der Reise.")+"</p>" : "")+
    (ro ? "" : "<div class=\"kst-foot\"><p class=\"kst-st\" id=\"kstSt\"></p><button type=\"button\" class=\"kst-go\" data-act=\"kstsave\" id=\"kstSave\">Speichern</button></div>")+"</div>";
  var was = el.hidden, sc = el.querySelector(".pop-card"), st = sc && !was ? sc.scrollTop : 0, fid = document.activeElement && document.activeElement.id, pos = fid && document.activeElement.selectionStart;
  buShow(el, h); sc = el.querySelector(".pop-card"); if(sc) sc.scrollTop = st;
  if(fid && el.querySelector("#"+fid)){ var f = el.querySelector("#"+fid); try { f.focus({preventScroll:true}); if(pos != null && f.setSelectionRange) f.setSelectionRange(pos, pos); } catch(err){} }
  if(!el.__kst){ el.__kst = 1; el.addEventListener("input", kstEdInput); el.addEventListener("change", kstEdChange); }
  kstEdPaint(); }
function kstPRow(p){ var E = KSTED, on = !!E.on[p], fx = E.m!=="g" && E.m!=="a" && E.v[p] != null && isFinite(E.v[p]), sub = !on ? "nimmt nicht teil" : E.m==="g" ? "gleich" : E.m==="a" ? "Anteile" : fx ? "fixiert" : "automatisch";
  var val = E.m==="a" ? kstVOut("a", E.v[p] != null ? E.v[p] : 1) : fx ? kstVOut(E.m, E.v[p]) : "";
  return "<div class=\"kst-row kst-p"+(on ? "" : " off")+(fx ? " fx" : "")+"\" data-p=\""+esc(p)+"\">"+kstAv(p)+"<span class=\"kst-rt\"><b>"+esc(kstName(p))+"</b><small>"+sub+"</small></span>"+
    (on ? "<label class=\"kst-in\">"+(fx ? ic("lock") : "")+"<input data-p=\""+esc(p)+"\" inputmode=\"decimal\" autocomplete=\"off\" aria-label=\"Anteil "+esc(kstName(p))+"\" value=\""+esc(val)+"\""+(E.m==="g" ? " readonly tabindex=\"-1\"" : "")+"><span>"+kstUnit(E.m, E.w)+"</span></label>" : "<span class=\"kst-in off\">–</span>")+
    "<button type=\"button\" class=\"kst-ck"+(on ? " on" : "")+"\" data-act=\"kstpon\" data-p=\""+esc(p)+"\" role=\"checkbox\" aria-checked=\""+on+"\" aria-label=\""+esc(kstName(p))+" nimmt teil\">"+(on ? ic("ok") : "")+"</button></div>"; }
// Nur Zahlen, Platzhalter und Fußzeile auffrischen (Feld behält den Fokus)
function kstEdPaint(){ var el = $("kstEd"); if(!el || !KSTED) return; var E = KSTED, R = kstEdCalc(), ok = isFinite(E.b) && E.b > 0;
  el.querySelectorAll(".kst-p").forEach(function(row){ var p = row.getAttribute("data-p"), inp = row.querySelector("input"); if(!inp || !E.on[p]) return;
    var c = R.s[p] || 0, auto = kstVOut(E.m==="p" ? "p" : "b", E.m==="p" ? (E.b > 0 ? Math.round(c * 10000 / E.b) : 0) : c);
    if(E.m==="g" || (E.m!=="a" && !(E.v[p] != null && isFinite(E.v[p])))){ if(document.activeElement!==inp) inp.value = ""; inp.placeholder = ok ? auto : "0"; }
    var sm = row.querySelector("small"); if(sm && ok) sm.textContent = (E.m==="g" ? "gleich" : E.m==="a" ? "Anteile" : (E.v[p] != null ? "fixiert" : "automatisch"))+(E.m==="b" ? "" : " · "+kstMoney(c, E.w)); });
  var stEl = $("kstSt"), sv = $("kstSave"), off = R.offen, t = (($("kstT") || {}).value || "").trim(), np = kstEdParts().length, good = ok && np > 0 && off===0 && Object.keys(R.s).length > 0;
  if(stEl) stEl.innerHTML = !ok ? "Betrag eingeben" : !np ? "<span class=\"neg\">Niemand nimmt teil</span>" : off > 0 ? "<span class=\"neg\">Noch "+kstMoney(off, E.w)+" offen</span> · <button type=\"button\" data-act=\"kstrest\">Rest verteilen</button>" :
    off < 0 ? "<span class=\"neg\">"+kstMoney(-off, E.w)+" zu viel</span> · <button type=\"button\" data-act=\"kstrest\">Angleichen</button>" : "Verteilt <b>"+kstMoney(E.b, E.w).replace(/\s\S+$/, "")+"</b> von <b>"+kstMoney(E.b, E.w)+"</b> "+ic("ok");
  if(sv){ sv.disabled = !good || !t; sv.title = !t ? "Wofür? eintragen" : ""; } }
function kstEdInput(ev){ var E = KSTED, f = ev.target; if(!E || !f) return;
  if(f.id==="kstAmt"){ E.amt = f.value; E.b = kstParse(f.value); var r = kstRate(E.w), kw = KST.cfg.kw || "EUR", cv = $("kstConv");
    if(cv) cv.textContent = (/[+-]/.test(E.amt.replace(/^-/, "")) && isFinite(E.b) ? "gerechnet aus "+E.amt+" = "+kstMoney(E.b, E.w)+" · " : "")+(E.w!==kw && E.b > 0 ? (r ? "≈ "+kstMoney(Math.round(E.b * r), kw)+" · Kurs "+String(r).replace(".", ",") : "Kurs für "+E.w+" fehlt – beim Speichern eintragen") : "");
    kstEdPaint(); return; }
  if(f.id==="kstT"){ E.t = f.value; kstEdPaint(); return; }
  var p = f.getAttribute("data-p"); if(p && E.m!=="g"){ var raw = f.value.trim();
    if(raw===""){ delete E.v[p]; } else { var v = kstVIn(E.m, raw); if(isFinite(v)) E.v[p] = v; else return; }
    var row = f.closest(".kst-p"), fx = E.m!=="a" && E.v[p] != null; if(row){ row.classList.toggle("fx", fx); var lab = row.querySelector(".kst-in"); if(lab){ var lk = lab.querySelector("svg"); if(fx && !lk) lab.insertAdjacentHTML("afterbegin", ic("lock")); if(!fx && lk) lk.remove(); } }
    kstEdPaint(); } }
function kstEdChange(ev){ var E = KSTED, f = ev.target; if(!E || !f) return;
  if(f.id==="kstW"){ E.w = f.value; kstEdRender(); return; }
  if(f.id==="kstP"){ E.p = f.value; if(!E.on[E.p]) E.on[E.p] = true; kstEdRender(); return; }
  if(f.id==="kstD"){ var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(f.value); if(m){ E.d = new Date(+m[1], +m[2]-1, +m[3], 12).getTime(); kstEdRender(); } return; }
  if(f.id==="kstC"){ E.cat = f.value; kstEdRender(); return; }
  if(f.id==="kstB" && f.files && f.files[0]){ if(E.bel.length + E.neu.length >= 5){ toast("Höchstens 5 Belege", false); return; }
    shrink(f.files[0]).then(function(d){ if(KSTED===E){ E.neu.push(d); kstEdRender(); } }, function(){ toast("Bild konnte nicht gelesen werden", false); }); f.value = ""; } }
function kstEdMode(m){ var E = KSTED; if(!E || E.m===m) return;
  // Werte der neuen Art aus dem bisherigen Ergebnis übernehmen? Nein – fixiert wird erst durch Eintippen (sonst wären alle gesperrt).
  E.m = m; E.v = {}; kstEdRender(); }
function kstEdRest(){ var E = KSTED, R = kstEdCalc(); if(!R.offen) return; var fx = kstEdParts().filter(function(p){ return E.v[p] != null; }); if(!fx.length) return;
  var p = fx[fx.length - 1]; if(E.m==="b") E.v[p] = Math.max(0, E.v[p] + R.offen); else if(E.m==="p"){ delete E.v[p]; } kstEdRender(); }
function kstEdSave(){ var E = KSTED; if(!E || !KST) return; var R = kstEdCalc(), t = (($("kstT") || {}).value || "").trim(); if(!(E.b > 0) || R.offen || !t) return;
  if(!kstRate(E.w)){ kstAskRate(E.w, function(){ kstEdSave(); }); return; }
  var kid = E.k || kstNewId(), me = kstMe(), d = {art:"a", t:t.slice(0, 120), b:E.b, w:E.w, p:E.p, s:R.s, m:E.m, d:E.d, cr:E.k ? E.cr : me, at:E.k ? E.at : Date.now()};
  if(E.m!=="g"){ var v = {}; kstEdParts().forEach(function(p){ if(E.v[p] != null) v[p] = E.v[p]; }); if(E.m==="a") Object.keys(R.s).forEach(function(p){ v[p] = E.v[p] != null ? E.v[p] : 1; }); if(Object.keys(v).length) d.v = v; }
  var tg = kstTagOf(E.d); if(tg) d.tag = tg; if(E.cat) d.cat = E.cat; if(E.k){ d.ed = Date.now(); d.edBy = me; }
  var old = E.k && KST.L[E.k] ? (KST.L[E.k].bel || []) : [], gone = old.filter(function(f){ return E.bel.indexOf(f) < 0; }), g = KST.g;
  var up = E.neu.map(function(src, i){ var name = kid+"_"+(Date.now().toString(36))+i; return (typeof spOn==="function" && spOn() ? spPut("trips/"+g+"/belege/"+name, d2blob(src), {contentType:"image/jpeg", customMetadata:{by:me}}) : Promise.resolve()).then(function(){ return name; }); });
  if(E.neu.length && !navigator.onLine){ toast("Belegfotos brauchen Internet. Ohne Foto kannst du jetzt schon speichern.", false); return; }
  var sv = $("kstSave"); if(sv){ sv.disabled = true; sv.textContent = "Speichert …"; }
  Promise.all(up).then(function(names){ var bel = E.bel.concat(names); if(bel.length) d.bel = bel.slice(0, 5);
    return kstSet(kid, d).then(function(){ gone.forEach(function(f){ if(typeof spDel==="function" && spOn()) spDel("trips/"+g+"/belege/"+f).catch(function(){}); }); kstEdClose(); kstRender(); toast(kstSpaeter(E.k ? "Ausgabe geändert" : "Ausgabe eingetragen")); }); })
    .catch(function(){ if(sv){ sv.disabled = false; sv.textContent = "Speichern"; } toast("Beleg konnte nicht hochgeladen werden", false); }); }
function kstEdDel(){ var E = KSTED; if(!E || !E.k) return; var k = E.k, bel = (KST.L[k] && KST.L[k].bel) || [], g = KST.g;
  askConfirm("Ausgabe löschen?", "„"+(E.t || "Ausgabe")+"“ verschwindet für alle Mitreisenden aus der Abrechnung.", "Löschen", function(){ kstDelDoc(k).then(function(){ bel.forEach(function(f){ if(typeof spOn==="function" && spOn()) spDel("trips/"+g+"/belege/"+f).catch(function(){}); }); }); kstEdClose(); kstRender(); toast("Ausgabe gelöscht"); }); }
// Fester Kurs je Reise: beim ersten Eintrag in einer Fremdwährung fragen
function kstAskRate(w, then){ var kw = KST.cfg.kw || "EUR";
  var d = cfShow("Kurs für "+w, "Fester Kurs für die ganze Reise: 1 "+w+" = ? "+kw+". Ändern kannst du ihn später unter „Währung, Kurse, Gäste“.",
    "<input class=\"kst-rate\" inputmode=\"decimal\" placeholder=\"z. B. 0,92\" aria-label=\"Kurs\"><div class=\"cf-row\"><button type=\"button\" class=\"cf-ok\">Kurs speichern</button></div>", "Abbrechen", "", cfIc("Kurs"));
  d.el.onclick = function(ev){ ev.stopPropagation(); if(ev.target===d.el || ev.target.closest(".cf-no")) d.close(); else if(ev.target.closest(".cf-ok")){ var r = kstNum(d.el.querySelector(".kst-rate").value); if(!(r > 0)){ d.el.querySelector(".kst-rate").focus(); return; }
      d.close(); var ku = Object.assign({}, KST.cfg.ku || {}); ku[w] = r; kstCfgPatch({ku:ku}).then(function(){ if(then) then(); }); } }; }

/* ---------- Begleichen ---------- */
function kstBgOpen(){ if(!KST) return; KSTBG = {sel:{}}; var L = kstSettle(kstBal().B), me = kstMe(); L.forEach(function(x, i){ if(x.p===me || x.an===me){ if(!Object.keys(KSTBG.sel).length) KSTBG.sel[kstZk(x)] = true; } }); kstBgRender(); }
function kstZk(x){ return x.p+"|"+x.an+"|"+x.b; }
function kstBgClose(){ KSTBG = null; var el = $("kstBg"); if(el) el.hidden = true; }
function kstBgRender(){ if(!KST || !KSTBG) return; var el = buPop("kstBg", kstBgClose), kw = KST.cfg.kw || "EUR", L = kstSettle(kstBal().B), me = kstMe(), pp = KST.cfg.pp || {};
  KSTBG.L = L; var sel = L.filter(function(x){ return KSTBG.sel[kstZk(x)]; }), zu = !!KST.cfg.zu;
  var h = "<div class=\"pop-card kst-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Begleichen\"><div class=\"pop-head\"><h4>Begleichen<small>"+(L.length ? L.length+(L.length===1 ? " Zahlung gleicht alles aus" : " Zahlungen gleichen alles aus") : "Alles ausgeglichen")+"</small></h4><button type=\"button\" class=\"x\" data-act=\"kstbgx\" aria-label=\"Schließen\">×</button></div>";
  if(L.length){ h += "<div class=\"kst-lbl\"><span>Wer zahlt wem</span><em>so wenige Zahlungen wie möglich</em></div><div class=\"kst-isl\">"+L.map(function(x, i){ var on = !!KSTBG.sel[kstZk(x)];
      return "<button type=\"button\" class=\"kst-row kst-z\" data-act=\"kstbgsel\" data-i=\""+i+"\" role=\"checkbox\" aria-checked=\""+on+"\"><span class=\"kst-pair\">"+kstAv(x.p)+"<i>→</i>"+kstAv(x.an)+"</span><span class=\"kst-rt\"><b>"+esc(kstName(x.p))+" → "+esc(kstName(x.an))+"</b><small>"+(x.an===me ? "zahlt an dich" : x.p===me ? "du zahlst" : "betrifft dich nicht")+"</small></span><span class=\"kst-rv\"><b>"+kstMoney(x.b, kw)+"</b></span><span class=\"kst-ck"+(on ? " on" : "")+"\">"+(on ? ic("ok") : "")+"</span></button>"; }).join("")+"</div>";
    var payTo = sel.filter(function(x){ return x.p===me && pp[x.an]; });
    h += "<div class=\"kst-lbl\"><span>Außerhalb der App bezahlen</span></div><div class=\"kst-isl\">"+
      (payTo.length ? payTo.map(function(x){ return "<a class=\"kst-row\" href=\"https://www.paypal.me/"+encodeURIComponent(pp[x.an])+"/"+(x.b / 100).toFixed(2)+(kw==="EUR" ? "EUR" : kw)+"\" target=\"_blank\" rel=\"noopener noreferrer\"><span class=\"kst-ci\">"+ic("ext")+"</span><span class=\"kst-rt\"><b>Mit PayPal an "+esc(kstName(x.an))+"</b><small>"+kstMoney(x.b, kw)+" · paypal.me/"+esc(pp[x.an])+"</small></span><em class=\"chev\">›</em></a>"; }).join("") :
        "<div class=\"kst-row\"><span class=\"kst-ci\">"+ic("ext")+"</span><span class=\"kst-rt\"><b>PayPal</b><small>"+(sel.some(function(x){ return x.p===me; }) ? "Für diese Person ist kein PayPal.me-Name hinterlegt." : "Wähle eine Zahlung von dir, um PayPal zu öffnen.")+"</small></span></div>")+
      "<button type=\"button\" class=\"kst-row\" data-act=\"kstsetopen\"><span class=\"kst-ci\">"+ic("user")+"</span><span class=\"kst-rt\"><b>Dein PayPal.me-Name</b><small>"+(pp[me] ? "paypal.me/"+esc(pp[me]) : "Nicht hinterlegt – andere können dir dann direkt zahlen")+"</small></span><em class=\"chev\">›</em></button></div>";
    h += "<p class=\"kst-hint\">"+ic("info")+"Die App bewegt kein Geld. Markiere eine Zahlung, sobald sie überwiesen oder bar übergeben wurde.</p>";
    if(!zu) h += "<div class=\"kst-foot\"><p class=\"kst-st\">"+(sel.length ? "Gewählt: "+sel.map(function(x){ return esc(kstName(x.p))+" an "+esc(kstName(x.an)===("Du") ? "dich" : kstName(x.an))+" · "+kstMoney(x.b, kw); }).join(", ") : "Zahlung auswählen")+"</p><button type=\"button\" class=\"kst-go\" data-act=\"kstpaid\""+(sel.length ? "" : " disabled")+">Als bezahlt markieren</button></div>";
  } else {
    h += "<div class=\"kst-done\">"+ic("ok")+"<b>Alles ausgeglichen</b><small>Niemand schuldet jemandem etwas.</small></div>";
    if(kstAdmin() && kstEntries().length) h += zu ? "<div class=\"kst-foot\"><button type=\"button\" class=\"kst-go\" data-act=\"kstreopen\">Abrechnung wieder öffnen</button></div>" : "<div class=\"kst-foot\"><p class=\"kst-st\">Danach kann niemand mehr etwas ändern, bis ein Admin wieder öffnet.</p><button type=\"button\" class=\"kst-go\" data-act=\"kstclose\">Abrechnung abschließen</button></div>";
  }
  buShow(el, h+"</div>"); }
function kstPaid(){ if(!KSTBG || !KST || KST.cfg.zu) return; var kw = KST.cfg.kw || "EUR", me = kstMe(), now = Date.now(), L = (KSTBG.L || []).filter(function(x){ return KSTBG.sel[kstZk(x)]; });
  if(!L.length) return; KSTBG.sel = {};   // sofort leeren: ein zweiter Tipp darf nicht die nächste Zahlung abhaken
  Promise.all(L.map(function(x, i){ return kstSet(kstNewId()+i, {art:"z", b:x.b, w:kw, p:x.p, an:x.an, d:kstToday(), cr:me, at:now}); })).then(function(){ toast(kstSpaeter(L.length===1 ? "Zahlung abgehakt" : L.length+" Zahlungen abgehakt")); kstRenderAll(); }); }

/* ---------- Einstellungen: Reisewährung, feste Kurse, Gäste, eigener PayPal.me-Name ---------- */
function kstSetOpen(){ if(!KST) return; kstSetRender(); }
function kstSetClose(){ var el = $("kstSet"); if(el) el.hidden = true; }
function kstSetRender(){ if(!KST) return; var el = buPop("kstSet", kstSetClose), c = KST.cfg, kw = c.kw || "EUR", ro = !!c.zu, me = kstMe(), ku = c.ku || {}, used = {};
  kstEntries().forEach(function(e){ if(e.w!==kw) used[e.w] = 1; }); Object.keys(ku).forEach(function(w){ used[w] = 1; });
  var hasE = kstEntries().length > 0;
  var h = "<div class=\"pop-card kst-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Währung, Kurse, Gäste\">"+buHead("Währung, Kurse, Gäste", "data-act=\"kstsetx\"")+
    "<fieldset class=\"kst-fs\""+(ro ? " disabled" : "")+"><div class=\"kst-lbl\"><span>Reisewährung</span></div><div class=\"kst-isl\"><label class=\"kst-row\"><span class=\"kst-rt\"><b>Salden in</b><small>"+(hasE ? "Fest, sobald Ausgaben eingetragen sind" : "Alle Beträge werden darin verrechnet")+"</small></span><select id=\"kstKW\""+(hasE ? " disabled" : "")+">"+KSTW.map(function(w){ return "<option"+(w===kw ? " selected" : "")+">"+w+"</option>"; }).join("")+"</select>"+ic("chev")+"</label></div>"+
    "<div class=\"kst-lbl\"><span>Feste Kurse für diese Reise</span></div><div class=\"kst-isl\">"+Object.keys(used).sort().map(function(w){ return "<label class=\"kst-row\"><span class=\"kst-rt\"><b>1 "+esc(w)+"</b><small>in "+esc(kw)+"</small></span><span class=\"kst-in\"><input data-ku=\""+esc(w)+"\" inputmode=\"decimal\" value=\""+(ku[w] ? String(ku[w]).replace(".", ",") : "")+"\" placeholder=\"fehlt\" aria-label=\"Kurs "+esc(w)+"\"><span>"+esc(kw)+"</span></span></label>"; }).join("")+
      "<label class=\"kst-row\"><span class=\"kst-rt\"><b>Weitere Währung</b></span><select id=\"kstKUadd\"><option value=\"\">wählen</option>"+KSTW.filter(function(w){ return w!==kw && !used[w]; }).map(function(w){ return "<option>"+w+"</option>"; }).join("")+"</select>"+ic("chev")+"</label></div>"+
    "<div class=\"kst-lbl\"><span>Gäste ohne Konto</span></div><div class=\"kst-isl\">"+Object.keys(c.g || {}).sort().map(function(k){ return "<div class=\"kst-row\">"+kstAv(k)+"<span class=\"kst-rt\"><b>"+esc(c.g[k].n || "Gast")+"</b><small>Gast · sieht nichts</small></span></div>"; }).join("")+
      "<form class=\"kst-row kst-gadd\" data-kst=\"gast\"><span class=\"kst-ci\">"+ic("useradd")+"</span><input id=\"kstGN\" maxlength=\"40\" placeholder=\"Name des Gasts\" aria-label=\"Name des Gasts\"><button type=\"submit\">Hinzufügen</button></form></div></fieldset>"+
    "<div class=\"kst-lbl\"><span>Dein PayPal.me-Name</span></div><div class=\"kst-isl\"><label class=\"kst-row\"><span class=\"kst-ci\">"+ic("ext")+"</span><span class=\"kst-pp-pre\">paypal.me/</span><input id=\"kstPP\" maxlength=\"60\" autocomplete=\"off\" autocapitalize=\"off\" value=\""+esc((c.pp || {})[me] || "")+"\" placeholder=\"name\" aria-label=\"PayPal.me-Name\"></label></div>"+
    "<p class=\"kst-hint\">"+ic("info")+"Mit dem Namen öffnet sich für die anderen PayPal mit dem richtigen Betrag. Bezahlt wird dort, nicht in der App.</p></div>";
  var was = el.hidden; buShow(el, h);
  if(!el.__kst){ el.__kst = 1;
    el.addEventListener("change", function(ev){ var f = ev.target, C = KST && KST.cfg; if(!C) return;
      if(f.id==="kstKW"){ var k0 = C.kw || "EUR", ku0 = C.ku || {}, ku1 = {}, um = ku0[f.value];   // Kurse gelten je Reisewährung: umrechnen oder neu erfragen
        if(um > 0){ Object.keys(ku0).forEach(function(w1){ if(w1!==f.value) ku1[w1] = +(ku0[w1] / um).toPrecision(6); }); ku1[k0] = +(1 / um).toPrecision(6); }
        kstCfgPatch({kw:f.value, ku:ku1}); kstSetRender(); return; }
      if(f.id==="kstKUadd" && f.value){ kstAskRate(f.value, function(){ kstSetRender(); kstRender(); }); return; }
      if(f.id==="kstPP"){ var pp = Object.assign({}, C.pp || {}), v = f.value.trim().replace(/^.*paypal\.me\//i, "").replace(/[^A-Za-z0-9._-]/g, "").slice(0, 60); if(v) pp[kstMe()] = v; else delete pp[kstMe()]; kstCfgPatch({pp:pp}); return; }
      var w = f.getAttribute("data-ku"); if(w){ var r = kstNum(f.value), ku = Object.assign({}, C.ku || {}); if(r > 0) ku[w] = r; else delete ku[w]; kstCfgPatch({ku:ku}).then(function(){ kstRender(); }); } });
    el.addEventListener("submit", function(ev){ ev.preventDefault(); var f = ev.target; if(f.getAttribute("data-kst")!=="gast" || !KST) return; var n = (($("kstGN") || {}).value || "").trim().slice(0, 40); if(!n) return;
      var g = Object.assign({}, KST.cfg.g || {}); g["g_"+Math.random().toString(36).slice(2, 9)] = {n:n}; kstCfgPatch({g:g}).then(function(){ kstSetRender(); kstRender(); }); }); }
  void was; }

/* ---------- Abschließen ---------- */
function kstLock(on){ if(!KST || !kstAdmin()) return;
  var go = function(){ kstCfgPatch(on ? {zu:true, zuBy:kstMe(), zuAt:Date.now()} : {zu:false, zuBy:undefined, zuAt:undefined}).then(function(){ kstRenderAll(); toast(on ? "Abrechnung abgeschlossen" : "Abrechnung wieder offen"); }); };
  if(on) askConfirm("Abrechnung abschließen?", "Alles ist beglichen. Danach kann niemand mehr Ausgaben ändern, bis ein Admin wieder öffnet.", "Abschließen", go); else go(); }

/* ---------- Aktionen (aus 18-aktionen.js) ---------- */
function kstAct(a, t){
  if(a==="kstopen"){ kstOpen(t.getAttribute("data-trip")); return; }
  if(!KST) return;
  if(a==="kstx") kstClose();
  else if(a==="kstadd") kstEdOpen("");
  else if(a==="kstedit") kstEdOpen(t.getAttribute("data-k"));
  else if(a==="kstedx") kstEdClose();
  else if(a==="kstmode") kstEdMode(t.getAttribute("data-v"));
  else if(a==="kstpon"){ var p = t.getAttribute("data-p"); if(KSTED){ KSTED.on[p] = !KSTED.on[p]; if(!KSTED.on[p]) delete KSTED.v[p]; kstEdRender(); } }
  else if(a==="kstrest") kstEdRest();
  else if(a==="kstsave") kstEdSave();
  else if(a==="kstedel") kstEdDel();
  else if(a==="kstbelx" && KSTED){ var n = t.getAttribute("data-n"), i = t.getAttribute("data-i"); if(n != null) KSTED.neu.splice(+n, 1); else if(i != null) KSTED.bel.splice(+i, 1); kstEdRender(); }
  else if(a==="kstbg") kstBgOpen();
  else if(a==="kstbgx") kstBgClose();
  else if(a==="kstbgsel" && KSTBG){ var j = (KSTBG.L || [])[+t.getAttribute("data-i")]; if(j){ j = kstZk(j); KSTBG.sel[j] = !KSTBG.sel[j]; } kstBgRender(); }
  else if(a==="kstpaid") kstPaid();
  else if(a==="kstzdel"){ var k = t.getAttribute("data-k"), z = KST.L[k]; if(z && kstCanEdit(z)) askConfirm("Zahlung entfernen?", "Der Saldo zählt sie dann wieder als offen.", "Entfernen", function(){ kstDelDoc(k); }); }
  else if(a==="kstsetopen") kstSetOpen();
  else if(a==="kstsetx") kstSetClose();
  else if(a==="kstclose") kstLock(true);
  else if(a==="kstreopen") kstLock(false);
}
// Zeile auf der Reiseseite (09g): Saldo, sobald die Abrechnung einmal geladen war
function kstRowSub(id){ var g = acct.user ? gidFor(id) : id; if(KST && KST.g===g && KST.ok){ var b = kstBal().B[kstMe()] || 0, kw = KST.cfg.kw || "EUR"; return b > 0 ? "Du bekommst "+kstMoney(b, kw) : b < 0 ? "Du schuldest "+kstMoney(-b, kw) : KST.cfg.zu ? "Abgeschlossen" : "Ausgeglichen"; }
  return "Ausgaben teilen, Salden, begleichen"; }
