/* ---------- Neuer Chat wie WhatsApp (Ferdinand 19.12.2026, IMG_3542/IMG_3543) ----------
   „+“ in der Chat-Übersicht öffnet „Neuer Chat“ als Bereich von unten fast im Vollbild (× rechts): Suche über die volle Breite
   (Freunde, abonnierte Creator, Gruppen-Chats, bisherige Chatpartner), Insel „Neue Gruppe“, „Neue Freunde“ (die 5 zuletzt
   hinzugefügten) und „Meine Freunde“ alphabetisch mit Buchstaben-Index rechts.
   „Neue Gruppe“ schiebt sich von rechts über den Bereich (gleiche Form und Höhe): × links (zurück), „Mitglieder hinzufügen“,
   „Weiter“ rechts; Suche, Gewählte als Bilder, „Zuletzt kontaktiert“, Freundesgruppen, alle Freunde von A bis Z mit Auswahlkreis.
   „Weiter“ → „Neue Gruppe“ (Name, Mitglieder, „Erstellen“), ebenfalls von rechts. Anlegen über chGrpCreate (08-chat.js).
   Flächen: #ncPop (Bereich von unten über buPop), #ncPop2/#ncPop3 (Seiten von rechts, deckend, Seite darunter weicht 30 % aus). */
var NC = null, NCX = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M5.5 5.5l9 9M14.5 5.5l-9 9\"/></svg>",
  NCBK = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M12.5 4.5L7 10l5.5 5.5\"/></svg>",
  NCABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZ#".split(""), NCNEU = 5, NCZUL = 8;
function ncFriends(){ var me = acct.user && acct.user.uid, seen = {};
  return FR.friends.filter(function(f){ if(!f.uid || f.uid===me || seen[f.uid] || isBlocked(f.uid)) return false; seen[f.uid] = 1; return true; }); }
function ncSort(us){ return us.slice().sort(function(a, b){ return norm(chName(a)).localeCompare(norm(chName(b)), "de"); }); }
function ncLetter(u){ var c = norm(chName(u)).replace(/^@/, "").charAt(0).toUpperCase(); return /[A-Z]/.test(c) ? c : "#"; }
function ncHit(u, q){ return norm(chName(u)).replace(/^@/, "").indexOf(q) > -1; }
function ncQ(s){ return norm(String(s||"").trim().replace(/^@/, "")); }
function ncSeit(at){ return at ? "Freund seit "+new Date(at).toLocaleDateString("de-DE", {day:"numeric", month:"short"}) : ""; }
function ncSearchHTML(id, val, ph){ return "<label class=\"nc-sf\" data-noclr>"+FRSICO+"<input type=\"search\" id=\""+id+"\" value=\""+esc(val)+"\" placeholder=\""+ph+"\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>"; }
function ncRow(u, sub, mode, on){ var a = mode==="pick" ? "data-nc=\"pick\"" : "data-nc=\"go\"";
  return "<button type=\"button\" class=\"nc-row"+(on ? " on" : "")+"\" "+a+" data-uid=\""+esc(u)+"\""+(mode==="pick" ? " aria-pressed=\""+!!on+"\"" : "")+">"+chAv(u, "nc-av")+
    "<span class=\"nc-t\"><b>"+esc(chName(u))+"</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</span>"+(mode==="pick" ? "<span class=\"nc-ck\">"+(on ? CHGCK : "")+"</span>" : "")+"</button>"; }
function ncIsl(rows){ return "<div class=\"nc-isl\">"+rows.join("")+"</div>"; }
function ncLbl(t, id){ return "<h5 class=\"nc-lbl\""+(id ? " data-ncl=\""+id+"\"" : "")+">"+t+"</h5>"; }
// alle Freunde nach Buchstaben, je Buchstabe Überschrift + Insel (wie WhatsApp); Index rechts springt hin
function ncAbc(us, mode){ var by = {}; ncSort(us).forEach(function(u){ var l = ncLetter(u); (by[l] = by[l] || []).push(u); });
  return NCABC.filter(function(l){ return by[l]; }).map(function(l){ return ncLbl(l, l)+ncIsl(by[l].map(function(u){ return mode==="pick" ? ncRow(u, "", "pick", NC && NC.sel[u]) : ncRow(u, "", "go"); })); }).join(""); }
function ncIdx(){ return "<div class=\"nc-idxw\" data-nowisch><nav class=\"nc-idx\" aria-label=\"Alphabet\">"+NCABC.map(function(l){ return "<span data-ncj=\""+l+"\">"+l+"</span>"; }).join("")+"</nav></div>"; }
/* Seite 1: Neuer Chat */
function ncRes1(){ var q = ncQ(NC.q), fr = ncFriends(), me = acct.user && acct.user.uid, fu = fr.map(function(f){ return f.uid; });
  if(!fr.length && !q) return "<p class=\"nc-note\">Du hast noch keine Freunde. Chatten kannst du mit Freunden und mit Creatorn, die Nachrichten von allen erlauben.</p><div class=\"pf-acts\"><button type=\"button\" class=\"btn g\" data-act=\"openfriends\">Leute finden</button></div>";
  var gb = "<div class=\"nc-isl\"><button type=\"button\" class=\"nc-row nc-act\" data-nc=\"grp\"><span class=\"nc-ic\">"+ic("friends")+"</span><span class=\"nc-t\"><b>Neue Gruppe</b></span></button></div>";
  if(!q){ var neu = fr.slice().sort(function(a, b){ return (b.at||0) - (a.at||0); }).slice(0, NCNEU);
    return gb+ncLbl("Neue Freunde")+ncIsl(neu.map(function(f){ return ncRow(f.uid, ncSeit(f.at), "go"); }))+ncLbl("Meine Freunde")+ncAbc(fu, "go"); }
  var isF = {}; fu.forEach(function(u){ isF[u] = 1; });
  var hf = ncSort(fu.filter(function(u){ return ncHit(u, q); }));
  var ab = (typeof aboCreators==="function" ? aboCreators() : []).filter(function(u){ return u!==me && !isF[u] && !isBlocked(u) && ncHit(u, q); });
  var seen = {}; ab.forEach(function(u){ seen[u] = 1; });
  var ot = []; CH.list.forEach(function(c){ if(c.grp) return; var u = chOther(c); if(u && !isF[u] && !seen[u] && !isBlocked(u) && ncHit(u, q)){ seen[u] = 1; ot.push(u); } });
  var gs = CH.list.filter(function(c){ return c.grp && (norm(chGrpName(c)).indexOf(q) > -1 || (c.members||[]).some(function(u){ return u!==me && ncHit(u, q); })); }).slice(0, 20);
  var h = (hf.length ? ncLbl("Freunde")+ncIsl(hf.map(function(u){ return ncRow(u, "", "go"); })) : "")+
    (ab.length ? ncLbl("Abonniert")+ncIsl(ab.map(function(u){ return ncRow(u, "Creator", "go"); })) : "")+
    (gs.length ? ncLbl("Gruppen")+ncIsl(gs.map(function(c){ return "<button type=\"button\" class=\"nc-row\" data-nc=\"chat\" data-cid=\""+esc(c.id)+"\">"+chGrpAv(c, "ch-av sm nc-gpav")+"<span class=\"nc-t\"><b>"+esc(chGrpName(c))+"</b><small>"+esc((c.members||[]).filter(function(u){ return u!==me; }).map(function(u){ return chName(u); }).join(", "))+"</small></span></button>"; })) : "")+
    (ot.length ? ncLbl("Weitere Chats")+ncIsl(ot.map(function(u){ return ncRow(u, "", "go"); })) : "");
  return h || "<p class=\"nc-note\">Niemand mit diesem Namen gefunden.</p>"; }
function ncOpen(){ if(!acct.user) return; NC = {q:"", gq:"", sel:{}, n:""}; var el = buPop("ncPop", ncCloseAll);
  buShow(el, "<div class=\"pop-card nc-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Neuer Chat\">"+buHead("Neuer Chat", "data-nc=\"x\"")+
    "<div class=\"nc-top\">"+ncSearchHTML("ncQ", "", "Name oder @Benutzername")+"</div>"+ncIdx()+"<div class=\"nc-res\" id=\"ncRes\">"+ncRes1()+"</div></div>");
  ncIdxSync(el); }
/* Seite 2: Mitglieder hinzufügen */
function ncZuletzt(){ var isF = {}; ncFriends().forEach(function(f){ isF[f.uid] = 1; });
  return CH.list.filter(function(c){ return !c.grp && isF[chOther(c)]; }).sort(function(a, b){ return ((b.last||{}).at || b.at || 0) - ((a.last||{}).at || a.at || 0); }).slice(0, NCZUL).map(chOther); }
function ncGroups(){ return typeof chGrpGroups==="function" ? chGrpGroups() : []; }
function ncRes2(){ var q = ncQ(NC.gq), fu = ncFriends().map(function(f){ return f.uid; });
  if(q){ var h = ncSort(fu.filter(function(u){ return ncHit(u, q); })); return h.length ? ncIsl(h.map(function(u){ return ncRow(u, "", "pick", NC.sel[u]); })) : "<p class=\"nc-note\">Kein Freund mit diesem Namen.</p>"; }
  var zl = ncZuletzt(), gs = ncGroups();
  return (zl.length ? ncLbl("Zuletzt kontaktiert")+ncIsl(zl.map(function(u){ return ncRow(u, "", "pick", NC.sel[u]); })) : "")+
    (gs.length ? ncLbl("Freundesgruppen")+"<div class=\"nc-isl\">"+gs.map(function(x){ var on = x.u.every(function(u){ return NC.sel[u]; });
      return "<button type=\"button\" class=\"nc-row"+(on ? " on" : "")+"\" data-nc=\"fg\" data-g=\""+esc(x.g.id)+"\" aria-pressed=\""+on+"\"><span class=\"nc-stk\">"+chAv(x.u[0], "nc-sav")+(x.u.length > 1 ? chAv(x.u[1], "nc-sav") : "")+"</span><span class=\"nc-t\"><b>"+esc(x.g.n)+"</b><small>"+esc(x.u.map(function(u){ return chName(u); }).join(", "))+"</small></span><span class=\"nc-ck\">"+(on ? CHGCK : "")+"</span></button>"; }).join("")+"</div>" : "")+
    ncAbc(fu, "pick"); }
function ncChips(){ var us = Object.keys(NC.sel); return us.length ? "<div class=\"nc-chips\">"+us.map(function(u){ return "<button type=\"button\" class=\"nc-chip\" data-nc=\"pick\" data-uid=\""+esc(u)+"\" aria-label=\""+esc(chName(u))+" entfernen\">"+chAv(u, "nc-cav")+"<i>"+CHGX+"</i><em>"+esc(chName(u))+"</em></button>"; }).join("")+"</div>" : ""; }
function ncHead2(){ var n = Object.keys(NC.sel).length, ok = n >= 2 && n < CHGMAX;
  return "<div class=\"pop-head nc-h2\"><button type=\"button\" class=\"x nc-l\" data-nc=\"back2\" aria-label=\"Schließen\">×</button><h4>Mitglieder hinzufügen<small>"+n+"/"+(CHGMAX - 1)+"</small></h4><button type=\"button\" class=\"nc-go\" data-nc=\"weiter\""+(ok ? "" : " disabled")+">Weiter</button></div>"; }
function ncGrp(){ if(!NC) return; if(ncFriends().length < 2){ toast("Für eine Gruppe brauchst du mindestens zwei Freunde", false); return; }
  NC.sel = {}; NC.gq = ""; var el = buPop("ncPop2", ncCloseAll); el.classList.add("nc-over");
  el.innerHTML = "<div class=\"pop-card nc-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Mitglieder hinzufügen\">"+ncHead2()+
    "<div class=\"nc-top\">"+ncSearchHTML("ncQ2", "", "Name oder @Benutzername")+"<div class=\"nc-chw\">"+ncChips()+"</div></div>"+ncIdx()+"<div class=\"nc-res\" id=\"ncRes2\">"+ncRes2()+"</div></div>";
  ncPush(el, $("ncPop")); ncIdxSync(el); }
function ncUpd2(){ var el = $("ncPop2"); if(!el || el.hidden) return; var c = el.querySelector(".nc-card");
  var hd = c.querySelector(".nc-h2"), n = Object.keys(NC.sel).length; hd.querySelector("small").textContent = n+"/"+(CHGMAX - 1); hd.querySelector(".nc-go").disabled = !(n >= 2 && n < CHGMAX);
  var cw = c.querySelector(".nc-chw"), y0 = cw.offsetHeight; cw.innerHTML = ncChips(); var dy = y0 - cw.offsetHeight;
  var r = $("ncRes2"), st = c.scrollTop; r.innerHTML = ncRes2(); c.scrollTop = st; ncIdxSync(el);
  var nw = cw.querySelector(".nc-chips"); if(nw && nw.lastElementChild) nw.scrollLeft = nw.scrollWidth;
  // Gewählte kommen dazu/gehen weg: Liste gleitet an die neue Stelle (0,3 s, Kurve Ruhig, nur transform) statt zu springen
  if(Math.abs(dy) > 1 && !reduceMotion) [r, c.querySelector(".nc-idxw")].forEach(function(x){ if(x) x.animate([{transform:"translate3d(0,"+dy+"px,0)"}, {transform:"none"}], {duration:300, easing:EASE.std}); }); }
function ncPick(u){ if(!NC || !u) return; if(NC.sel[u]) delete NC.sel[u]; else { if(Object.keys(NC.sel).length >= CHGMAX - 1){ toast("Höchstens "+(CHGMAX - 1)+" Mitglieder", false); return; } NC.sel[u] = 1; } ncUpd2(); }
/* Seite 3: Neue Gruppe (Name + Mitglieder) */
function ncWeiter(){ if(!NC) return; var us = Object.keys(NC.sel); if(us.length < 2) return; var el = buPop("ncPop3", ncCloseAll); el.classList.add("nc-over");
  el.innerHTML = "<div class=\"pop-card nc-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Neue Gruppe\"><div class=\"pop-head nc-h2\"><button type=\"button\" class=\"x nc-l\" data-nc=\"back3\" aria-label=\"Zurück\">"+NCBK+"</button><h4>Neue Gruppe</h4><button type=\"button\" class=\"nc-go\" data-nc=\"mk\">Erstellen</button></div>"+
    "<div class=\"nc-isl nc-name\"><input type=\"text\" id=\"grpN\" aria-label=\"Gruppenname\" maxlength=\"60\" placeholder=\"Gruppenname (optional)\" value=\""+esc(NC.n)+"\" autocomplete=\"off\" enterkeyhint=\"done\"></div>"+
    ncLbl("Mitglieder: "+us.length)+"<div class=\"nc-grid\">"+us.map(function(u){ return "<span class=\"nc-gm\">"+chAv(u, "nc-gav")+"<em>"+esc(chName(u))+"</em></span>"; }).join("")+"</div></div>";
  ncPush(el, $("ncPop2")); }
function ncMake(){ var i = $("grpN"); if(i) NC.n = i.value; var us = Object.keys(NC.sel); if(us.length < 2) return;
  CHGN = {n:NC.n, sel:Object.assign({}, NC.sel), tab:"f"}; ncCloseAll(); chGrpCreate(); }
/* Seite von rechts hinein/hinaus (Block 3 Nr. 1: 0,5 s Apple-Kurve, darunter 30 % nach links und 12 % dunkler) */
function ncPush(el, under){ var c = el.querySelector(".nc-card"); el.hidden = false; if(reduceMotion) return;
  c.animate([{transform:"translate3d(100%,0,0)"}, {transform:"none"}], {duration:500, easing:EASE.sheet});
  var uc = under && under.querySelector(".nc-card"); if(uc) underAnim(uc, false, 500); }
function ncPop(id, dx){ var el = $(id); if(!el || el.hidden) return; var c = el.querySelector(".nc-card"), under = $(id==="ncPop3" ? "ncPop2" : "ncPop"), uc = under && under.querySelector(".nc-card");
  var done = function(){ el.hidden = true; el.innerHTML = ""; }; if(reduceMotion || !c){ done(); return; }
  var w = c.offsetWidth || 1, f = dx ? Math.min(1, dx / w) : 0, ms = Math.max(160, Math.round(500 * (1 - f)));
  c.style.transform = ""; var a = c.animate([{transform:"translate3d("+(f * 100).toFixed(2)+"%,0,0)"}, {transform:"translate3d(100%,0,0)"}], {duration:ms, easing:EASE.sheet, fill:"forwards"}); a.onfinish = done;
  if(uc){ if(dx) uc.animate([{translate:(-UNDER_X * 100 * (1 - f)).toFixed(2)+"% 0"}, {translate:"0 0"}], {duration:ms, easing:EASE.sheet}); else underAnim(uc, true, 500); } }
function ncCloseAll(){ ["ncPop3", "ncPop2", "ncPop"].forEach(function(id){ var el = $(id); if(el){ el.hidden = true; if(id!=="ncPop") el.innerHTML = ""; } }); NC = null; }
/* Personen, Gruppen: Chat öffnen (Freunde sofort; andere nur, wenn sie Nachrichten von allen erlauben – Server prüft dasselbe) */
function ncGo(u){ if(!u) return; var cid = chWith(u); if(!cid) return;
  var go = function(){ ncCloseAll(); openChPage(cid); };
  if(isFriendU(u) || CH.byId[cid]) { go(); return; }
  fbDb.collection("profiles").doc(u).get().then(function(d){ if(canMsg(u, d.exists ? d.data() : null)) go(); else toast("Chatten könnt ihr, sobald ihr befreundet seid.", false); }, function(){ toast("Profil nicht erreichbar", false); }); }
/* Buchstaben-Index: Tippen oder Ziehen springt zum Buchstaben (oder zum nächsten vorhandenen) */
function ncIdxSync(el){ var c = el && el.querySelector(".nc-card"); if(!c) return; var top = c.querySelector(".nc-top"), hd = c.querySelector(".pop-head");
  var off = (hd ? hd.offsetHeight + parseFloat(getComputedStyle(hd).marginBottom || 0) : 0) + (top ? top.offsetHeight : 0);
  c.style.setProperty("--nctop", (hd ? hd.offsetHeight : 0)+"px"); c.style.setProperty("--ncoff", off+"px");
  var w = c.querySelector(".nc-idxw"), q = c.querySelector("input[type=search]"); if(w) w.hidden = !c.querySelector(".nc-lbl[data-ncl]") || !!(q && q.value.trim()); }
function ncJump(c, l){ var hs = [].slice.call(c.querySelectorAll(".nc-lbl[data-ncl]")); if(!hs.length) return; var i = NCABC.indexOf(l), h = null;
  for(var k = i; k < NCABC.length && !h; k++) h = hs.filter(function(x){ return x.getAttribute("data-ncl")===NCABC[k]; })[0];
  if(!h) h = hs[hs.length - 1]; var off = parseFloat(c.style.getPropertyValue("--ncoff")) || 0;
  c.scrollTop = Math.max(0, h.getBoundingClientRect().top - c.getBoundingClientRect().top + c.scrollTop - off + 2); }
(function(){ var on = null, last = "";
  function at(x, y){ var e = document.elementFromPoint(x, y); return e && e.closest && e.closest("[data-ncj]"); }
  document.addEventListener("touchstart", function(e){ var n = e.target.closest && e.target.closest(".nc-idx"); if(!n) return; on = n.closest(".nc-card"); last = ""; var t = e.touches[0], s = at(t.clientX, t.clientY); if(s){ last = s.getAttribute("data-ncj"); ncJump(on, last); } e.preventDefault(); }, {passive:false});
  document.addEventListener("touchmove", function(e){ if(!on) return; var t = e.touches[0], s = at(on.querySelector(".nc-idx").getBoundingClientRect().left + 8, t.clientY); if(s && s.getAttribute("data-ncj")!==last){ last = s.getAttribute("data-ncj"); ncJump(on, last); } e.preventDefault(); }, {passive:false});
  document.addEventListener("touchend", function(){ on = null; }, true);
  document.addEventListener("touchcancel", function(){ on = null; }, true);
  document.addEventListener("click", function(e){ var s = e.target.closest && e.target.closest("[data-ncj]"); if(s){ ncJump(s.closest(".nc-card"), s.getAttribute("data-ncj")); return; }
    var b = e.target.closest && e.target.closest("[data-nc]"); if(!b || !NC) return; var a = b.getAttribute("data-nc");
    if(a==="x") ncCloseAll(); else if(a==="go") ncGo(b.getAttribute("data-uid")); else if(a==="chat"){ var cid = b.getAttribute("data-cid"); ncCloseAll(); openChPage(cid); }
    else if(a==="grp") ncGrp(); else if(a==="pick") ncPick(b.getAttribute("data-uid")); else if(a==="back2") ncPop("ncPop2"); else if(a==="back3"){ var i = $("grpN"); if(i) NC.n = i.value; ncPop("ncPop3"); }
    else if(a==="weiter") ncWeiter(); else if(a==="mk") ncMake();
    else if(a==="fg"){ var g = ncGroups().filter(function(x){ return x.g.id===b.getAttribute("data-g"); })[0]; if(g){ var all = g.u.every(function(u){ return NC.sel[u]; }); var voll = false; g.u.forEach(function(u){ if(all) delete NC.sel[u]; else if(!NC.sel[u]){ if(Object.keys(NC.sel).length >= CHGMAX - 1) voll = true; else NC.sel[u] = 1; } }); if(voll) toast("Höchstens "+(CHGMAX - 1)+" Mitglieder", false); ncUpd2(); } } });
  // Tippen ins Suchfeld zeichnet nur die Treffer neu (Feld behält Fokus und Tastatur)
  document.addEventListener("input", function(e){ var t = e.target; if(!NC || !t || (t.id!=="ncQ" && t.id!=="ncQ2")) return;
    if(t.id==="ncQ"){ NC.q = t.value; var r = $("ncRes"); kbHold(t, function(){ r.innerHTML = ncRes1(); }); var c = r.closest(".nc-card"); c.scrollTop = 0; ncIdxSync($("ncPop")); }
    else { NC.gq = t.value; var r2 = $("ncRes2"); kbHold(t, function(){ r2.innerHTML = ncRes2(); }); r2.closest(".nc-card").scrollTop = 0; ncIdxSync($("ncPop2")); } });
  // Auswahl antippen lässt die Tastatur offen (wie Neue Gruppe bisher)
  document.addEventListener("mousedown", function(e){ var b = e.target.closest && e.target.closest("#ncPop2 [data-nc=pick], #ncPop2 [data-nc=fg]"), ae = document.activeElement; if(b && ae && ae.id==="ncQ2") e.preventDefault(); }, true);
  // Zurückwischen auf den Seiten von rechts (Block 3 Nr. 2): obere Seite folgt dem Finger, die darunter kommt mit
  var G = null;
  document.addEventListener("touchstart", function(e){ var c = e.target.closest && e.target.closest("#ncPop2 > .nc-card, #ncPop3 > .nc-card"); G = null; if(!c || e.touches.length!==1 || e.target.closest("input,.nc-idx,.nc-chips")) return;
    var t = e.touches[0]; G = {c:c, id:c.parentNode.id, x0:t.clientX, y0:t.clientY, dx:0, on:false, pts:[[performance.now(), t.clientX]]}; }, {passive:true});
  document.addEventListener("touchmove", function(e){ if(!G) return; var t = e.touches[0], dx = t.clientX - G.x0, dy = t.clientY - G.y0;
    if(!G.on){ if(Math.abs(dy) > 10 && Math.abs(dy) > Math.abs(dx)){ G = null; return; } if(dx > 10 && dx > Math.abs(dy) * 1.5){ G.on = true; G.u = $(G.id==="ncPop3" ? "ncPop2" : "ncPop").querySelector(".nc-card"); } else return; }
    e.preventDefault(); G.dx = Math.max(0, dx); G.pts.push([performance.now(), t.clientX]); if(G.pts.length > 5) G.pts.shift();
    var w = G.c.offsetWidth; G.c.style.transform = "translate3d("+G.dx+"px,0,0)"; if(G.u) G.u.style.translate = (-UNDER_X * 100 * (1 - G.dx / w)).toFixed(2)+"% 0"; }, {passive:false});
  function end(){ if(!G || !G.on){ G = null; return; } var g = G; G = null; var p = g.pts, v = p.length > 1 ? (p[p.length-1][1] - p[0][1]) / Math.max(1, p[p.length-1][0] - p[0][0]) : 0, w = g.c.offsetWidth;
    if(g.u) g.u.style.translate = "";
    if(wischGo(g.dx, w, v)){ if(g.id==="ncPop3"){ var i = $("grpN"); if(i && NC) NC.n = i.value; } ncPop(g.id, g.dx); }
    else { var a = g.c.animate([{transform:"translate3d("+g.dx+"px,0,0)"}, {transform:"none"}], {duration:350, easing:EASE.sheet}); g.c.style.transform = ""; if(g.u) g.u.animate([{translate:(-UNDER_X * 100 * (1 - g.dx / w)).toFixed(2)+"% 0"}, {translate:(-UNDER_X * 100)+"% 0"}], {duration:350, easing:EASE.sheet}); } }
  document.addEventListener("touchend", end, true); document.addEventListener("touchcancel", end, true);
})();
