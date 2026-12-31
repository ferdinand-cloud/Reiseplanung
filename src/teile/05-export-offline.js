/* ---------- PDF-Export: Druckseite (A5 wie ein Buch, A4 wählbar) mit Titel, Übersicht, je Tag Stationen/Tagebuch/Fotos, Lieblingsorte.
   Gedruckt wird über den Druckdialog (iPhone: Drucken → Teilen → Als PDF sichern). Nur Besitzer und Mitreisende. ---------- */
var PDF = {fmt:"A5", many:false, priv:false, busy:false};
function pdfCan(){ return !!T() && !T().ziel && !isViewer(); }
function pdfAsk(){
  if(!pdfCan()){ toast("Nur Reisende können die Reise als PDF sichern", false); return; }
  var el = buPop("pdfPop"); // Bereich von unten (08.12.2026)
  var draw = function(){ var x = tripStats(T());
    buShow(el, "<div class=\"pop-card pdf-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reise als PDF\">"+buHead("Reise als PDF", "data-pdf=\"no\"")+"<p class=\"note pdf-sub\">"+esc(T().name||"Reise")+" · "+x.days+(x.days===1 ? " Tag" : " Tage")+" · "+x.photos+(x.photos===1 ? " Foto" : " Fotos")+"</p>"+
      "<div class=\"pdf-opt\"><label>Format</label><div class=\"seg2\"><button type=\"button\" data-pdf=\"A5\" aria-pressed=\""+(PDF.fmt==="A5")+"\">A5 wie ein Buch</button><button type=\"button\" data-pdf=\"A4\" aria-pressed=\""+(PDF.fmt==="A4")+"\">A4</button></div>"+
      "<label>Fotos je Tag</label><div class=\"seg2\"><button type=\"button\" data-pdf=\"few\" aria-pressed=\""+!PDF.many+"\">Wenige (bis 2)</button><button type=\"button\" data-pdf=\"many\" aria-pressed=\""+PDF.many+"\">Viele (bis 6)</button></div>"+
      "<button type=\"button\" class=\"ck\" data-pdf=\"priv\" style=\"border:0;background:none;padding:4px 0;cursor:pointer\"><em class=\"sw-mini"+(PDF.priv ? " on" : "")+"\" aria-hidden=\"true\"></em>Private Notizen und Fotos mitnehmen</button></div>"+
      "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-pdf=\"ok\">PDF erstellen</button></div></div>"); };
  draw();
  el.onclick = function(e){ var b = e.target.closest("[data-pdf]"); if(!b){ if(e.target===el){ el.hidden = true; el.innerHTML = ""; el.onclick = null; } return; } var a = b.getAttribute("data-pdf");
    if(a==="A5" || a==="A4") PDF.fmt = a; else if(a==="few") PDF.many = false; else if(a==="many") PDF.many = true; else if(a==="priv") PDF.priv = !PDF.priv;
    else { el.hidden = true; el.innerHTML = ""; el.onclick = null; if(a==="ok") pdfMake(); return; }
    draw(); };
}
/* Route als SVG (druckt scharf, braucht keine Kartenkacheln) */
function pdfRoute(pts, W, H){
  if(pts.length < 2) return "";
  var la0 = Math.min.apply(null, pts.map(function(p){ return p.la; })), la1 = Math.max.apply(null, pts.map(function(p){ return p.la; })), lo0 = Math.min.apply(null, pts.map(function(p){ return p.lo; })), lo1 = Math.max.apply(null, pts.map(function(p){ return p.lo; }));
  var kx = Math.cos((la0 + la1)/2*Math.PI/180), w = Math.max(1e-4, (lo1 - lo0)*kx), h = Math.max(1e-4, la1 - la0), sc = Math.min((W - 24)/w, (H - 24)/h);
  var X = function(p){ return (W/2 + (p.lo - (lo0 + lo1)/2)*kx*sc).toFixed(1); }, Y = function(p){ return (H/2 - (p.la - (la0 + la1)/2)*sc).toFixed(1); };
  var g = {}; pts.forEach(function(p){ (g[p.k] = g[p.k] || {c:p.c, p:[]}).p.push(p); });
  var o = "<svg viewBox=\"0 0 "+W+" "+H+"\" xmlns=\"http://www.w3.org/2000/svg\">";
  Object.keys(g).forEach(function(k){ var x = g[k]; if(x.p.length > 1) o += "<polyline points=\""+x.p.map(function(p){ return X(p)+","+Y(p); }).join(" ")+"\" fill=\"none\" stroke=\""+x.c+"\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"; });
  pts.forEach(function(p){ o += "<circle cx=\""+X(p)+"\" cy=\""+Y(p)+"\" r=\"3.6\" fill=\""+p.c+"\" stroke=\"#fff\" stroke-width=\"1.2\"/>"; });
  return o+"</svg>";
}
function pdfHTML(){
  var t = T(), x = tripStats(t), ds = days(), mates = trcMates(S.cur), favs = trcFavs(), hero = trcHero(), priv = PDF.priv && !isRO(), n = PDF.many ? 6 : 2;
  var okPh = function(ph, pid){ return priv || !isPrivPh(ph, pid); }, okP = function(id){ return priv || !isPrivP(id); };
  var all = [];
  var h = "<section class=\"pg\"><div class=\"cv\">"+(hero && okPh(hero) ? "<img data-ph=\""+hero+"\" alt=\"\">" : "")+"<div><h1>"+esc(t.name||"Reise")+"</h1><p>"+esc(trcRange(t))+"</p>"+(mates.length ? "<p>mit "+esc(mates.join(", "))+"</p>" : "")+"</div></div></section>";
  ds.forEach(function(D){ rcStops(D.key).list.forEach(function(id){ var p = P(id); if(p && t.done[id] && hasLoc(p) && okP(id)) all.push({la:+p.la, lo:+p.lo, k:D.key, c:rcColor(D)}); }); });
  var g = function(b, l){ return "<div><b>"+b+"</b><span>"+l+"</span></div>"; };
  h += "<section class=\"pg\"><h2>Übersicht</h2><p class=\"sub\">"+esc(trcRange(t))+"</p>"+(all.length > 1 ? "<div class=\"map\">"+pdfRoute(all, 400, 300)+"</div>" : "")+
    "<div class=\"nums\">"+g(x.days, x.days===1 ? "Tag" : "Tage")+g(x.places, "besuchte Orte")+g(x.km ? "≈ "+fmtN(x.km) : "–", "km unterwegs")+g(x.photos, "Fotos")+(x.flights ? g(x.flights, x.flights===1 ? "Flug" : "Flüge") : g(x.cities, x.cities===1 ? "Ziel" : "Ziele"))+g(x.favs, "Lieblingsorte")+"</div>"+
    ((t.flights||[]).length ? "<p>"+(t.flights||[]).filter(function(f){ return f && f.a && f.b; }).map(function(f){ return "Flug "+esc(f.a.c||"")+" → "+esc(f.b.c||"")+(f.no ? " ("+esc(f.no)+")" : "")+(f.dd ? ", "+esc(shortD(f.dd)) : ""); }).join("<br>")+"</p>" : "")+"</section>";
  ds.forEach(function(D){
    var s = rcStops(D.key), list = s.pre ? [] : s.list.filter(okP), J = (t.journal||{})[D.key] || {}, ph = trsDayPhotos(D, n + 4).filter(function(q){ return okPh(q.ph, q.id); }).slice(0, n);
    if(!list.length && !J.text && !ph.length) return;
    var pts = list.map(P).filter(hasLoc).map(function(p){ return {la:+p.la, lo:+p.lo, k:D.key, c:rcColor(D)}; });
    h += "<section class=\"pg\"><h2>Tag "+D.n+"</h2><p class=\"sub\">"+esc(D.title||"")+(D.ort && D.ort.n ? " · "+esc(D.ort.n) : "")+(J.hl ? " · ★ "+esc(J.hl) : "")+"</p>"+(pts.length > 1 ? "<div class=\"map\">"+pdfRoute(pts, 400, 180)+"</div>" : "")+
      list.map(function(id, i){ var p = P(id), r = rateDef(rateOf(id)), nt = noteOf(id), tm = timeOf(id), showN = nt && (priv || !((t.privN||{})[rootOf(id)]));
        return "<div class=\"st\"><span class=\"no\" style=\"background:"+rcColor(D)+"\">"+(i+1)+"</span><div><b>"+esc(p.n)+"</b>"+(r ? "<span class=\"rt\" style=\"background:"+r[2]+"\">"+esc(r[1])+"</span>" : "")+"<br><small>"+esc([tm, CATNAME[p.c]||""].filter(Boolean).join(" · "))+"</small>"+(showN ? "<p>"+esc(nt)+"</p>" : "")+"</div></div>"; }).join("")+
      (J.text ? "<div class=\"jr\">"+esc(J.text)+"</div>" : "")+
      (ph.length ? "<div class=\"gr\" style=\"--gc:"+(ph.length===1 ? 1 : 2)+"\">"+ph.map(function(q){ return "<img data-ph=\""+q.ph+"\" alt=\"\">"; }).join("")+"</div>" : "")+"</section>";
  });
  var fv = favs.filter(okP);
  if(fv.length) h += "<section class=\"pg\"><h2>Lieblingsorte</h2><p class=\"sub\">Mit Outstanding oder Must Have bewertet</p>"+fv.map(function(id){ var p = P(id), r = rateDef(rateOf(id)), q = photosAll(id).filter(function(z){ return okPh(z, id); })[0], D = dayByKey(dayOf(id));
    return "<div class=\"fav\">"+(q ? "<img data-ph=\""+q+"\" alt=\"\">" : "")+"<div><b>"+esc(p.n)+"</b>"+(r ? " <span style=\"color:"+r[2]+";font-weight:700;font-size:8.5pt\">"+esc(r[1])+"</span>" : "")+"<br><small style=\"color:#777\">"+esc([CATNAME[p.c]||"", D ? "Tag "+D.n : ""].filter(Boolean).join(" · "))+"</small></div></div>"; }).join("")+
    "<p class=\"ft\">Erstellt mit Yovamo</p></section>";
  return h;
}
function pdfMake(){
  if(PDF.busy) return; PDF.busy = true;
  var old = $("pdfp"); if(old) old.remove();
  var el = document.createElement("div"); el.id = "pdfp"; var A5 = PDF.fmt==="A5";
  el.style.setProperty("--ph", A5 ? "186mm" : "273mm");
  el.innerHTML = "<style>@page{size:"+(A5 ? "A5" : "A4")+";margin:"+(A5 ? "12mm" : "12mm 14mm")+"}</style>"+pdfHTML();
  document.body.appendChild(el);
  var ims = [].slice.call(el.querySelectorAll("img[data-ph]")); toast("PDF wird vorbereitet …", false);
  // Fotos nacheinander laden (Speicher am iPhone), dann drucken
  var i = 0, next = function(){ if(i >= ims.length) return Promise.resolve(); var im = ims[i++];
    return phGet(im.getAttribute("data-ph")).then(function(d){ if(d) im.src = d; else im.remove(); }, function(){ im.remove(); }).then(next); };
  next().then(function(){ return Promise.all(ims.filter(function(im){ return im.src && !im.complete; }).map(function(im){ return new Promise(function(r){ im.onload = im.onerror = r; }); })); }).then(function(){
    PDF.busy = false; document.body.classList.add("pdfing");
    var done = function(){ document.body.classList.remove("pdfing"); var e = $("pdfp"); if(e) e.remove(); window.removeEventListener("afterprint", done); };
    window.addEventListener("afterprint", done);
    if(window.__pdfNoPrint) return; // Tests: nicht wirklich drucken
    try { window.print(); } catch(e){ done(); toast("Drucken geht hier nicht", false); }
    if(!("onafterprint" in window)) setTimeout(done, 1500);
  });
}
var accView = "main";
var tripsTab = "priv";
function isShared(id){ var mm = META[id]; return !!(mm && ((mm.members||[]).length > 1 || (mm.invites||[]).length > 0)); }
function tripsPageHTML(){
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Reisen\"><button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button><h3 class=\"ag-title\">Reisen</h3>";
  var segs = [["priv","Privat"],["shared","Gemeinsam"],["req","Anfragen"+(INVITES.length?" ("+INVITES.length+")":"")],["arch","Archiv"]];
  h += "<div class=\"tseg\" role=\"tablist\">"+segs.map(function(x){ return "<button type=\"button\" role=\"tab\" data-act=\"tripstab\" data-v=\""+x[0]+"\" aria-selected=\""+(tripsTab===x[0])+"\">"+x[1]+"</button>"; }).join("")+"</div>";
  if(tripsTab==="req"){
    if(!acct.user) return h+"<p class=\"note\">Melde dich an, um Einladungen zu erhalten.</p></div>";
    if(!INVITES.length) return h+"<p class=\"note\">Keine offenen Einladungen. Wenn dich jemand zu einer Reise einlädt, erscheint sie hier.</p></div>";
    h += "<div class=\"ag-grp\">"+INVITES.map(function(v){ return "<div class=\"ag-row inv\"><span><b>"+esc(v.name)+"</b><small>"+(v.range?esc(v.range)+" · ":"")+(v.nach && !v.viewer ? "Warst du dabei? Frage von "+esc(v.fromName ? atn(v.fromName) : (v.from||"jemandem")) : "Einladung von "+esc(v.fromName ? atn(v.fromName) : (v.from||"jemandem"))+(v.ziel ? "" : " · als "+(v.viewer?"Beobachter":"Mitreisende/r")))+"</small></span><span class=\"invb\"><button type=\"button\" class=\"btn s\" data-act=\"invacc\" data-trip=\""+v.id+"\">"+(v.nach && !v.viewer ? "Ja, dabei" : "Annehmen")+"</button><button type=\"button\" class=\"btn g s\" data-act=\"invdec\" data-trip=\""+v.id+"\">Ablehnen</button></span></div>"; }).join("")+"</div>";
    return h+"</div>";
  }
  if(tripsTab==="arch"){
    var al = archIds();
    if(!al.length) return h+"<p class=\"note\">Keine gelöschten Reisen. Gelöschte Reisen landen hier und können wiederhergestellt werden.</p></div>";
    h += "<div class=\"ag-grp\">"+al.map(function(id){ var x = S.trips[id], own = canDelTrip(id);
      return "<div class=\"ag-row inv\"><span><b>"+esc(x.name)+"</b><small>"+esc(rangeLabel(x.start,x.end))+" · gelöscht am "+new Date(x.arch).toLocaleDateString("de-DE")+"</small></span><span class=\"invb\">"+
        (own ? "<button type=\"button\" class=\"btn s\" data-act=\"triprestore\" data-trip=\""+id+"\">Wiederherstellen</button><button type=\"button\" class=\"btn g s warn\" data-act=\"trippurge\" data-trip=\""+id+"\">Endgültig löschen</button>" : "")+"</span></div>"; }).join("")+"</div>";
    return h+"<p class=\"note\">Wiederhergestellte Reisen erscheinen wieder in deiner Reiseliste – bei gemeinsamen Reisen auch für alle Mitreisenden.</p></div>";
  }
  var sh = tripsTab==="shared";
  var list = liveIds().map(function(k){ return S.trips[k]; }).filter(function(x){ return !(x.starter && x.seed) && isShared(x.id)===sh; }).sort(tripCmp);
  if(list.length){
    h += "<div class=\"ag-grp\">";
    list.forEach(function(x){
      var mm = META[x.id], nm2 = mm ? (mm.members||[]).length : 1, curT = x.id===S.cur;
      h += "<button type=\"button\" class=\"ag-row\" data-act=\""+(curT?"tripdetails":"trip")+"\" data-trip=\""+x.id+"\"><span><b>"+esc(x.name)+(curT?" <em class=\"curtag\">Aktiv</em>":"")+"</b><small>"+tstatHTML(x)+esc(x.opt ? "" : " · "+rangeLabel(x.start,x.end))+(nm2>1?" · mit "+(nm2-1)+(nm2===2?" Person":" Personen"):"")+(isViewerOf(x.id) ? " · du beobachtest" : "")+(mm && (mm.invites||[]).length ? " · "+mm.invites.length+(mm.invites.length===1?" Einladung offen":" Einladungen offen"):"")+(curT?" · Details ansehen":"")+"</small></span><em class=\"chev\">›</em></button>";
    });
    h += "</div>";
  } else h += "<p class=\"note\">"+(sh ? "Noch keine gemeinsamen Reisen. Öffne eine Reise und lade unter „Mitreisende“ Freunde ein." : (liveIds().length ? "Keine privaten Reisen." : "Noch keine eigene Reise erstellt."))+"</p>";
  if(!sh) h += "<div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"tripnew\"><span><b>+ Neue Reise</b></span></button></div>";
  return h+"</div>";
}
var frTab = "fol", frMain = "fol", FRRMICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"7\" r=\"3\"/><path d=\"M2.5 16.5c.6-3 2.8-4.5 5.5-4.5s4.9 1.5 5.5 4.5M12.5 8.5h5\"/></svg>";
function friendsPageHTML(){
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Freunde und Abos\" data-fr=\"1\"><div class=\"fr-head\">";
  var x = "<button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button>";
  if(!acct.user) return h+"<div class=\"fr-top\"><h3 class=\"ag-title\">Freunde</h3>"+x+"</div></div><p class=\"note\">Melde dich an, um Freunde zu finden.</p></div>";
  var gr = frMain==="grp";
  // Kopf im Design „Helles Glas“ (Ferdinand 09.12.2026): Hinzufügen links, Umschalter Freunde | Gruppen mittig als Kapsel, × rechts
  h += "<div class=\"fr-top\">"+(gr ? (FR.friends.length ? "<button type=\"button\" class=\"fr-add\" data-act=\"fgnew\" aria-label=\"Neue Gruppe\" title=\"Neue Gruppe\">"+ic("plus")+"</button>" : "<span class=\"fr-add fr-nil\" aria-hidden=\"true\"></span>")
        : "<button type=\"button\" class=\"fr-add\" data-act=\"accview\" data-v=\"search\" aria-label=\"Leute hinzufügen\" title=\"Leute hinzufügen\">"+ic("useradd")+"</button>")+
    "<div class=\"fr-tt\" role=\"tablist\"><button type=\"button\" role=\"tab\" class=\"ag-title\" data-act=\"frmain\" data-v=\"fol\" aria-selected=\""+!gr+"\">Freunde</button><button type=\"button\" role=\"tab\" class=\"ag-title\" data-act=\"frmain\" data-v=\"grp\" aria-selected=\""+gr+"\">Gruppen</button></div>"+x+"</div>";
  if(gr) return h+"</div>"+fgListHTML(1)+"<p class=\"note\">Gruppen sind nur für dich sichtbar.</p></div>";
  return h+frTilesHTML()+frFiltHTML()+"</div>"+friendsHTML()+"</div>";
}
// Profilbild bzw. Buchstabe im gedämpften Farbton je Person (wie „Neue Gruppe“), nur aus schon geladenen Profilen
function frAv(f){ var p = typeof CHPROF!=="undefined" && CHPROF[f.uid], c = String(f.name || "?")[0].toUpperCase();
  return p && p.photo ? "<img class=\"mav fr-av\" src=\""+esc(p.photo)+"\" alt=\"\">" : "<span class=\"mav fr-av init\" style=\"--avh:"+(typeof chHue==="function" ? chHue(f.uid) : 212)+"\">"+esc(c)+"</span>"; }
function frList(){ return frTab==="ing" ? aboCreators().map(function(u){ return {uid:u, name:FRNAMES[u] || ""}; }).sort(function(a, b){ return String(a.name).localeCompare(b.name, "de", {sensitivity:"base"}); }) : frTab==="req" ? FR.inc : FR.friends; }
function frFiltHTML(){
  var ing = frTab==="ing", rq = frTab==="req", ph = ing ? "Abos durchsuchen" : rq ? "Anfragen durchsuchen" : "Freunde durchsuchen";
  return frList().length > 1 ? "<label class=\"frs-q fr-filt\">"+FRSICO+"<input type=\"search\" id=\"frFilt\" value=\""+esc(frFilt)+"\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>" : "";
}
function friendsHTML(){
  var ing = frTab==="ing", list = frList(), q = norm(frFilt.trim().replace(/^@/, ""));
  var h = "";
  if(frTab==="req"){
    h += "<div class=\"ag-grp\">";
    if(!list.length) h += "<p class=\"note\">Keine offenen Anfragen. Wer mit dir befreundet sein möchte, erscheint hier.</p>";
    list.forEach(function(r){ var fn = norm(r.name||""); h += "<div class=\"ag-row fr-req\""+pfoA(r.uid)+" data-frn=\""+esc(fn)+"\""+(q && fn.indexOf(q) < 0 ? " hidden" : "")+">"+frAv(r)+"<span class=\"fn\"><b>"+esc(atn(r.name))+"</b><small>möchte mit dir befreundet sein</small></span><span class=\"fr-yn\"><button type=\"button\" class=\"fr-no\" data-act=\"folrej\" data-uid=\""+esc(r.uid)+"\" aria-label=\"Anfrage von "+esc(atn(r.name))+" ablehnen\" title=\"Ablehnen\">"+ic("close")+"</button><button type=\"button\" class=\"fr-ok\" data-act=\"folacc\" data-uid=\""+esc(r.uid)+"\" aria-label=\"Anfrage von "+esc(atn(r.name))+" annehmen\" title=\"Annehmen\">"+ic("ok")+"</button></span></div>"; });
    if(list.length > 1) h += "<p class=\"note fr-none\""+(q && !list.some(function(f){ return norm(f.name||"").indexOf(q) > -1; }) ? "" : " hidden")+">Niemand mit diesem Namen.</p>";
    return h+"</div>";
  }
  h += "<div class=\"ag-grp\">";
  if(!list.length) h += "<p class=\"note\">"+(ing ? "Du hast noch keine Creator abonniert. Creator findest du über die Suche – ihre öffentlichen Beiträge erscheinen dann in Entdecken." : "Noch keine Freunde. Such Leute über ihren Benutzernamen oder schick deinen Einladungslink.")+"</p>";
  list.forEach(function(f){ var gs = ing ? [] : fgOf(f.uid), fn = norm(f.name||""), off = !ing && !aboOn(f.uid);
    var sub = ing ? "Creator · abonniert" : ["Freund", off ? "nicht abonniert" : ""].filter(Boolean).join(" · ");   // keine Gruppen unter dem Namen (Ferdinand 11.12.2026, IMG_3431) – Gruppen zeigt der Knopf (blau = in einer Gruppe)
    h += "<div class=\"ag-row\""+pfoA(f.uid)+" data-frn=\""+esc(fn)+"\""+(q && fn.indexOf(q) < 0 ? " hidden" : "")+">"+frAv(f)+"<span class=\"fn\"><b>"+esc(atn(f.name||"…"))+"</b><small>"+esc(sub)+"</small></span>"+
      (ing ? aboBtn(f.uid) : "<button type=\"button\" class=\"fg-for"+(gs.length ? " on" : "")+"\" data-act=\"fgfor\" data-uid=\""+esc(f.uid)+"\" aria-label=\"Gruppen für "+esc(atn(f.name))+"\">"+FGICO+"</button>"+
        "<button type=\"button\" class=\"fg-for fr-more\" data-act=\"frmenu\" data-uid=\""+esc(f.uid)+"\" aria-haspopup=\"menu\" aria-label=\"Mehr zu "+esc(atn(f.name))+"\" title=\"Abonniert · Freundschaft beenden\">"+ic("more")+"</button>")+"</div>"; });
  if(list.length > 1) h += "<p class=\"note fr-none\""+(q && !list.some(function(f){ return norm(f.name||"").indexOf(q) > -1; }) ? "" : " hidden")+">Niemand mit diesem Namen.</p>";
  return h+"</div><p class=\"note\">"+(ing ? "Wen du abonniert hast, sieht nur du. Abonnierte siehst du in Entdecken, ihr könnt aber nicht zusammen Reisen planen oder chatten." : "Nur Freunde sehen Inhalte mit der Sichtbarkeit „Freunde“, können mit dir chatten und zu Reisen eingeladen werden. Abonnierte Freunde erscheinen in Entdecken – ob du jemanden abonniert hast, sieht nur du.")+"</p>";
}
function searchHTML(){
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Leute suchen\"><button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button>";
  h += "<button type=\"button\" class=\"back\" data-act=\"accview\" data-v=\"friends\">‹ Freunde</button><h3 class=\"ag-title\">Leute suchen</h3>";
  if(!PROF){
    h += "<div class=\"ag-lbl\">Schritt 1: Dein eigener Name</div><p class=\"note\">Bevor du suchen kannst, brauchst du selbst einen Benutzernamen. Unter ihm finden und sehen dich andere – trag hier also <b>deinen</b> Namen ein, nicht den der gesuchten Person.</p>";
    h += "<form class=\"gnew\" id=\"unForm\"><input type=\"text\" id=\"unIn\" aria-label=\"Benutzername\" maxlength=\"20\" placeholder=\"z. B. ferdinand\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"><button type=\"submit\" class=\"btn s\">Festlegen</button></form>";
    h += "<p class=\"note\" id=\"unMsg\">"+esc(unameMsg || "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich.")+"</p>";
    return h+"</div>";
  }
  h += "<input type=\"search\" id=\"frQ\" class=\"frq\" placeholder=\"Benutzername eingeben\" autocomplete=\"off\" autocapitalize=\"off\" value=\""+esc(frSearch.q)+"\"><div id=\"frRes\" class=\"ag-grp frres\">"+frResHTML()+"</div>";
  h += "<div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"invshare\"><span><b>Per Link einladen</b><small>Wer den Link öffnet, kann dir gleich eine Freundschaftsanfrage schicken</small></span><em class=\"chev\">›</em></button></div>";
  return h+"</div>";
}

/* ---------- Freundesgruppen: nur für dich sichtbar (users/{uid}/fgroups/{id}: n = Name, m = Konto-IDs) ---------- */
var FG = [], fgUnsub = null, FGED = null,
  FGICO = ic("friends");
function fgCol(){ return fbDb.collection("users").doc(acct.user.uid).collection("fgroups"); }
/* „Enge Freunde“ (Ferdinand 19.12.2026): feste Freundesgruppe mit der ID "enge" – hängt an der Person, gilt überall in der App,
   wird im Profil bzw. im Freund-Menü gesetzt, steht immer zuerst (auch leer, dann ohne Dokument). */
var FGENGE = "enge", FGENGE_N = "Enge Freunde";
IC.engef = "<circle cx=\"8\" cy=\"6.8\" r=\"2.8\"/><path d=\"M2.8 16.5c.5-3 2.6-4.6 5.2-4.6 1 0 1.9.2 2.7.7M15 16.8s-3.2-2-3.2-4.2a1.6 1.6 0 0 1 3.2-.8 1.6 1.6 0 0 1 3.2.8c0 2.2-3.2 4.2-3.2 4.2z\"/>";
function fgIsEnge(g){ return !!g && (g.id || g)===FGENGE; }
function fgSort(a, b){ return (fgIsEnge(b) - fgIsEnge(a)) || String(a.n).localeCompare(b.n, "de", {sensitivity:"base"}); }
// alle Gruppen inkl. „Enge Freunde“ (auch wenn noch niemand drin ist)
function fgAll(){ return fgGet(FGENGE) && FG.some(fgIsEnge) ? FG.slice() : [{id:FGENGE, n:FGENGE_N, m:[]}].concat(FG); }
function fgIco(g){ return fgIsEnge(g) ? ic("engef") : FGICO; }
function fgWatch(){
  if(fgUnsub || !fbDb || !acct.user) return; var k = "rp-fg-"+acct.user.uid;
  try { FG = JSON.parse(lsGet(k)||"[]") || []; } catch(e){ FG = []; }
  fgUnsub = fgCol().onSnapshot(function(qs){
    FG = qs.docs.map(function(d){ var v = d.data()||{}; return {id:d.id, n:String(v.n||""), m:Array.isArray(v.m) ? v.m : []}; }).sort(fgSort);
    lsSet(k, JSON.stringify(FG)); fgRefresh();
  }, function(){});
}
function fgStop(){ if(fgUnsub) fgUnsub(); fgUnsub = null; FG = []; FGED = null; }
function fgGet(id){ return FG.filter(function(g){ return g.id===id; })[0] || (id===FGENGE ? {id:FGENGE, n:FGENGE_N, m:[]} : undefined); }
function fgEngeHas(uid0){ var g = fgGet(FGENGE); return !!uid0 && g.m.indexOf(uid0) > -1; }
// Mitglieder, die (noch) Freunde sind
function fgMem(g){ var ok = {}; FR.friends.forEach(function(f){ if(f.uid) ok[f.uid] = 1; }); return g.m.filter(function(u){ return ok[u]; }); }
function fgOf(uid0){ return FG.filter(function(g){ return g.m.indexOf(uid0) > -1; }); }
function fgPut(g){
  if(fgIsEnge(g)) g.n = FGENGE_N;
  var i = FG.map(function(x){ return x.id; }).indexOf(g.id); if(i > -1) FG[i] = g; else FG.push(g); FG.sort(fgSort);
  if(acct.user) lsSet("rp-fg-"+acct.user.uid, JSON.stringify(FG));
  if(fbDb && acct.user) fgCol().doc(g.id).set({n:g.n, m:g.m, at:Date.now()}).catch(function(e){ toast("Gruppe nicht gespeichert: "+(e && e.message), false); });
  fgRefresh();
}
function fgDel(id){
  FG = FG.filter(function(g){ return g.id!==id; }); if(acct.user) lsSet("rp-fg-"+acct.user.uid, JSON.stringify(FG));
  if(fbDb && acct.user) fgCol().doc(id).delete().catch(function(){});
  var bk = FGED && FGED.back; FGED = null; fgBack(bk); fgRefresh(); toast("Gruppe gelöscht", false);
}
function fgRefresh(){
  refreshSettings();
  var cp = $("catPop"), ae = document.activeElement;
  if(!cp.hidden && FGED && cp.querySelector(".fg-card") && !(ae && ae.tagName==="INPUT" && cp.contains(ae))) renderFgEd();
  if(ASK && $("askPop") && !$("askPop").hidden) renderAsk();
  if(FRSP && !cp.hidden && cp.querySelector(".frs-pop")) frsPopRender();
  if(FRPOP==="grp") frPopRender();
}
/* Freunde-Seite: Knöpfe „Gruppen“ und „Anfragen“ (roter Zähler = noch nicht angesehene Anfragen), Suchfeld über der Liste */
var frFilt = "", FRPOP = "";
var FRREQICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"7\" r=\"3\"/><path d=\"M2.5 16.5c.6-3 2.8-4.5 5.5-4.5s4.9 1.5 5.5 4.5M15 6v5M12.5 8.5h5\"/></svg>";
function frReadKey(){ return "rp-frread-"+(acct.user ? acct.user.uid : ""); }
function frUnread(){ var rd = {}; try { rd = JSON.parse(lsGet(frReadKey())||"{}") || {}; } catch(e){} return FR.inc.filter(function(r){ return !rd[r.id]; }).length; }
/* Freunde-Seite direkt auf einem Reiter öffnen (Push oder Mitteilung „möchte mit dir befreundet sein“ → Anfragen).
   Fehler 11.12.2026: frTab/frMain blieben vom letzten Besuch (oft Freunde oder Gruppen) – die Anfrage war nicht zu sehen. */
function frShow(v){ closeMenus(); $("toast").hidden = true; accView = "friends"; unameMsg = ""; frMain = "fol"; frTab = v==="req" || v==="ing" ? v : "fol"; frFilt = ""; if(frTab==="req") frMarkRead(); openSettings(); }
function frMarkRead(){ var rd = {}; FR.inc.forEach(function(r){ rd[r.id] = 1; }); lsSet(frReadKey(), JSON.stringify(rd)); }
function frTilesHTML(){
  var u = frUnread(), ing = frTab==="ing", n = FR.inc.length;
  return "<div class=\"pf-seg fr-seg\" role=\"tablist\"><button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"fol\" aria-selected=\""+(frTab==="fol")+"\">Freunde <em>"+FR.friends.length+"</em></button><button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"ing\" aria-selected=\""+ing+"\">Abos <em>"+aboCreators().length+"</em></button>"+
    "<button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"req\" aria-selected=\""+(frTab==="req")+"\" aria-label=\"Anfragen"+(n ? " · "+n+" offen" : "")+"\">Anfragen "+(u ? "<i class=\"fr-badge\">"+u+"</i>" : n ? "<em>"+n+"</em>" : "")+"</button></div>";
}
function frReqHTML(){
  var h = "<div class=\"pop-card fr-pop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Freundschaftsanfragen\"><div class=\"pop-head\"><h4>Freundschaftsanfragen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  if(!FR.inc.length) return h+"<p class=\"note\">Keine offenen Anfragen.</p></div>";
  h += "<div class=\"ag-grp\">";
  FR.inc.forEach(function(r){ h += "<div class=\"ag-row inv\""+pfoA(r.uid)+">"+frAv(r)+"<span class=\"fn\"><b>"+esc(atn(r.name))+"</b><small>möchte mit dir befreundet sein</small></span><span class=\"invb\"><button type=\"button\" class=\"btn s\" data-act=\"folacc\" data-uid=\""+esc(r.uid)+"\">Annehmen</button><button type=\"button\" class=\"btn g s\" data-act=\"folrej\" data-uid=\""+esc(r.uid)+"\">Ablehnen</button></span></div>"; });
  return h+"</div></div>";
}
function frPopRender(first){
  var cp = $("catPop"); if(!FRPOP) return;
  if(!first && (cp.hidden || !cp.querySelector(".fr-pop"))){ FRPOP = ""; return; }
  if(FRPOP==="req") frMarkRead();
  var h = FRPOP==="req" ? frReqHTML() : "<div class=\"pop-card fr-pop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppen\"><div class=\"pop-head\"><h4>Gruppen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>"+fgListHTML()+"<p class=\"note\">Nur für dich sichtbar.</p></div>";
  if(first){ cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
}
document.addEventListener("scroll", function(e){ var c = e.target; if(c && c.classList && c.matches(".ag-card[data-fr]")) c.classList.toggle("fr-sc", c.scrollTop > 4); }, true);
document.addEventListener("input", function(e){ var q = e.target; if(q.id!=="frFilt") return; frFilt = q.value; var v = norm(frFilt.trim().replace(/^@/, "")), n = 0, card = q.closest(".ag-card"); if(!card) return;
  card.querySelectorAll("[data-frn]").forEach(function(r){ var on = !v || r.getAttribute("data-frn").indexOf(v) > -1; r.hidden = !on; if(on) n++; });
  var e0 = card.querySelector(".fr-none"); if(e0) e0.hidden = !!n; });
function fgListHTML(top){
  if(!FR.friends.length) return "<p class=\"note\">Gruppen gibt es für Freunde.</p>";
  var h = "<div class=\"ag-grp fg-grp\">";
  fgAll().forEach(function(g){ var n = fgMem(g).length;
    h += "<button type=\"button\" class=\"ag-row fg-row"+(fgIsEnge(g) ? " fg-enge" : "")+"\" data-act=\"fgopen\" data-g=\""+esc(g.id)+"\"><span class=\"fg-ic\">"+fgIco(g)+"</span><span class=\"fn\"><b>"+esc(g.n)+"</b><small>"+(n===1 ? "1 Person" : n ? n+" Personen" : fgIsEnge(g) ? "Noch niemand – im Profil hinzufügen" : "0 Personen")+"</small></span><em class=\"chev\">›</em></button>"; });
  if(top) return h+"</div>";
  h += "<button type=\"button\" class=\"ag-row fg-row\" data-act=\"fgnew\"><span class=\"fg-ic add\">"+FRSADD+"</span><span class=\"fn\"><b>Neue Gruppe</b>"+(FG.length ? "" : "<small>Nur für dich sichtbar – z. B. Familie, enger Freundeskreis</small>")+"</span></button>";
  return h+"</div>";
}
function openFgEd(id, uid0){
  var g = id && fgGet(id), cp = $("catPop"); FGED = {id:g ? g.id : "", enge:fgIsEnge(g), n:g ? g.n : "", sel:{}, back:!cp.hidden && !!cp.querySelector(".fr-pop")};   // back: aus der Gruppenliste geöffnet
  (g ? fgMem(g) : uid0 ? [uid0] : []).forEach(function(u){ FGED.sel[u] = 1; });
  frSearchDone("fg"); renderFgEd(true);
  if(!g) setTimeout(function(){ var i = $("fgName"); if(i) i.focus(); }, 60);
}
function fgCancel(){ var cp = $("catPop"); if(!FGED || cp.hidden || !cp.querySelector(".fg-card")) return false; var bk = FGED.back; FGED = null; fgBack(bk); return true; }
function fgBack(bk){ if(bk){ FRPOP = "grp"; frPopRender(true); } else { FRPOP = ""; closeCatPop(); } }
function fgKeep(){ var i = $("fgName"); if(i && FGED) FGED.n = i.value; }
/* „Gruppe bearbeiten“ Entwurf B „Mitglieder zuerst“ (Ferdinand 11.12.2026, Fable-Entwürfe gruppe-bearbeiten/entwuerfe/):
   Kopf mit überlappenden Profilbildern, Name als großes Feld mit Stift (direkt umbenennen), „n Personen · nur für dich sichtbar“;
   eine Insel: „Personen hinzufügen ›“ (eigener Bereich von unten darüber, gbAdd*) und nur die Mitglieder mit − zum Entfernen;
   „Gruppe löschen“ als eigene leise rote Insel mit Rückfrage; Hauptaktion „Fertig“ unten über die volle Breite.
   Jede Person steht nur an EINER Stelle (keine Kapseln mehr zusätzlich zur Liste). */
var GBMIN = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.25\" stroke-linecap=\"round\" aria-hidden=\"true\"><path d=\"M5.5 10h9\"/></svg>";
function gbMem(){ return Object.keys(FGED.sel).sort(function(a, b){ return String(chName(a)).localeCompare(String(chName(b)), "de", {sensitivity:"base"}); }); }
function renderFgEd(first){
  if(!FGED) return; if(!first) fgKeep();   // beim Öffnen nicht den Namen aus dem zuletzt offenen (nur versteckten) Fenster übernehmen
  var us = gbMem(), n = us.length, av = us.slice(0, 5);
  var h = "<div class=\"pop-card ask-card fg-card gb-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppe\"><div class=\"pop-head\"><h4>"+(FGED.id ? "Gruppe bearbeiten" : "Neue Gruppe")+"</h4><button type=\"button\" class=\"x\" data-act=\"fgcancel\" aria-label=\"Schließen\">×</button></div>"+
    "<div class=\"gb-top\"><div class=\"gb-stk\""+(av.length ? "" : " data-n=\"0\"")+" aria-hidden=\"true\">"+(av.length ? av.map(function(u){ return chAv(u, "gb-av"); }).join("") : "<span class=\"gb-av gb-av0\">"+(FGED.enge ? ic("engef") : FGICO)+"</span>")+"</div>"+
    "<label class=\"gb-nm\"><input type=\"text\" id=\"fgName\" maxlength=\"40\""+(FGED.enge ? " readonly" : "")+" value=\""+esc(FGED.n)+"\" placeholder=\"Name der Gruppe\" autocomplete=\"off\" enterkeyhint=\"done\" aria-label=\"Name der Gruppe\">"+(FGED.enge ? "" : "<span class=\"gb-pen\">"+ic("edit")+"</span>")+"</label>"+
    "<p class=\"gb-sub\">"+ic("lock")+"<span>"+(n ? n+(n===1 ? " Person" : " Personen") : "Noch niemand")+" · nur für dich sichtbar</span></p></div>"+
    "<div class=\"gb-isl\"><button type=\"button\" class=\"gb-row gb-add\" data-act=\"gbadd\"><span class=\"gb-ci\">"+ic("plus")+"</span><b>Personen hinzufügen</b>"+ic("chev", "gb-chev")+"</button>"+
      us.map(function(u){ var nm = atn(chName(u)); return "<div class=\"gb-row\">"+chAv(u, "gb-rav")+"<b>"+esc(nm)+"</b><button type=\"button\" class=\"gb-rm\" data-act=\"fgtog\" data-uid=\""+esc(u)+"\" aria-label=\""+esc(nm)+" entfernen\">"+GBMIN+"</button></div>"; }).join("")+"</div>"+
    (FGED.id && !FGED.enge ? "<div class=\"gb-isl gb-del\"><button type=\"button\" class=\"gb-row\" data-act=\"fgdel\" data-g=\""+esc(FGED.id)+"\">"+ic("del")+"<b>Gruppe löschen</b></button></div>" : "")+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-act=\"fgsave\">Fertig</button></div></div>";
  if(first){ var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
  gbNmFit($("fgName"));
}
// Namensfeld so breit wie der Text, damit der Stift direkt daneben steht (field-sizing kennt iOS-Safari nicht sicher)
var GBCV = null;
function gbNmFit(i){ if(!i || !i.closest(".gb-nm")) return; var cs = getComputedStyle(i); GBCV = GBCV || document.createElement("canvas"); var x = GBCV.getContext("2d");
  x.font = cs.fontWeight+" "+cs.fontSize+" "+cs.fontFamily; i.style.width = Math.ceil(x.measureText(i.value || i.placeholder || "").width + 6)+"px"; }
document.addEventListener("input", function(e){ if(e.target && e.target.id==="fgName") gbNmFit(e.target); });
/* „Personen hinzufügen“: Bereich von unten über „Gruppe bearbeiten“ (Bereich auf Bereich), Suche + Freunde, die noch nicht in der Gruppe sind,
   Auswahlkreis rechts; erst „n hinzufügen“ übernimmt sie in die Gruppe (gespeichert wird weiter mit „Fertig“). */
var GBADD = null;
function gbAddOpen(){ if(!FGED) return; fgKeep(); GBADD = {sel:{}}; frSearchDone("gba"); gbAddRender(true); }
function gbAddClose(){ GBADD = null; var el = $("gbAddPop"); if(el) el.hidden = true; }
function gbAddRender(first){
  if(!GBADD || !FGED) return; var el = buPop("gbAddPop", gbAddClose), n = Object.keys(GBADD.sel).length;
  var cand = FR.friends.filter(function(f){ return f.uid && !FGED.sel[f.uid]; }).map(function(f){ return {uid:f.uid, name:chName(f.uid), email:f.email}; });
  FRS.gba = FRS.gba || {q:""}; FRS.gba.ck = 1;
  var h = "<div class=\"pop-card gb-card gba-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Personen hinzufügen\">"+buHead("Personen hinzufügen", "data-act=\"gbaddx\"")+
    (cand.length ? frSearchHTML("gba", cand, "gbasel", "", GBADD.sel, true) : "<p class=\"note gb-none\">Alle deine Freunde sind schon in der Gruppe.</p>")+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-act=\"gbaddok\""+(n ? "" : " disabled")+">"+(n ? n+" hinzufügen" : "Hinzufügen")+"</button></div></div>";
  if(first || el.hidden) buShow(el, h);
  else { var r = el.querySelector(".frs-res"), st = r ? r.scrollTop : 0; el.innerHTML = h; var r2 = el.querySelector(".frs-res"); if(r2) r2.scrollTop = st; }
}
function gbAddTog(u){ if(!GBADD || !u) return; if(GBADD.sel[u]) delete GBADD.sel[u]; else GBADD.sel[u] = 1;
  var el = $("gbAddPop"); if(!el) return; var n = Object.keys(GBADD.sel).length;
  [].forEach.call(el.querySelectorAll(".frs-row[data-uid=\""+u+"\"]"), function(b){ var on = !!GBADD.sel[u]; b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); var c = b.querySelector(".chg-ck"); if(c) c.innerHTML = on ? CHGCK : ""; });
  var ok = el.querySelector("[data-act=gbaddok]"); if(ok){ ok.disabled = !n; ok.textContent = n ? n+" hinzufügen" : "Hinzufügen"; } }
function gbAddOk(){ if(!GBADD || !FGED) return; Object.keys(GBADD.sel).forEach(function(u){ FGED.sel[u] = 1; }); gbAddClose(); renderFgEd(); }
function fgSave(){
  fgKeep(); if(!FGED) return; var nm = FGED.n.trim().replace(/\s+/g, " ").slice(0, 40);
  if(!nm){ toast("Gib der Gruppe einen Namen", false); var i = $("fgName"); if(i) i.focus(); return; }
  var g = {id:FGED.id || "g"+Date.now().toString(36)+Math.random().toString(36).slice(2, 6), n:nm, m:Object.keys(FGED.sel).slice(0, 2000)};
  var old = FGED.id && fgGet(FGED.id); if(old) g.m = g.m.concat(old.m.filter(function(u){ return !fgMem(old).some(function(x){ return x===u; }); }));   // Ehemalige Freunde nicht stillschweigend verlieren
  var bk = FGED.back; FGED = null; fgBack(bk); fgPut(g); toast(old ? "Gruppe gespeichert" : "Gruppe „"+nm+"“ angelegt", false);
}
document.addEventListener("keydown", function(e){ if(e.target && e.target.id==="fgName" && e.key==="Enter" && !e.isComposing){ e.preventDefault(); e.target.blur(); } });
// Gruppen eines Freundes direkt am Freund umschalten (Pop-up am Knopf)
function fgForHTML(uid0){
  return "<div class=\"dc-dh\">Gruppen für "+esc(atn(chName(uid0)))+"</div>"+fgAll().map(function(g){ var on = g.m.indexOf(uid0) > -1;
    return "<button type=\"button\" class=\"fg-keep\" data-act=\"fgset\" data-g=\""+esc(g.id)+"\" data-uid=\""+esc(uid0)+"\" role=\"menuitemcheckbox\" aria-checked=\""+on+"\"><span class=\"ai"+(on ? " on" : "")+"\">"+(on ? "✓" : "")+"</span><span>"+esc(g.n)+"</span></button>"; }).join("")+
    "<button type=\"button\" data-act=\"fgnew\" data-uid=\""+esc(uid0)+"\" role=\"menuitem\"><span class=\"ai\">"+FRSADD+"</span><span>Neue Gruppe …</span></button>";
}
function fgSet(gid, uid0){
  var g = fgGet(gid); if(!g) return; var m = g.m.indexOf(uid0) > -1 ? g.m.filter(function(u){ return u!==uid0; }) : g.m.concat([uid0]);
  fgPut({id:g.id, n:g.n, m:m}); var mm = $("jpMenu"); if(mm && mm.getAttribute("data-kind")==="fgfor") mm.innerHTML = fgForHTML(uid0);
  if(mm && mm.getAttribute("data-kind")==="frmenu" && typeof frMenuHTML==="function") mm.innerHTML = frMenuHTML(uid0);
  if(fgIsEnge(g)){ toast(m.indexOf(uid0) > -1 ? atn(chName(uid0))+" ist jetzt enger Freund" : atn(chName(uid0))+" ist kein enger Freund mehr", false); if(typeof cfMirror==="function") cfMirror(uid0, m.indexOf(uid0) > -1); }
}
// Schnellauswahl in Freunde-Auswahlen: Gruppen, von denen mindestens eine Person zur Wahl steht
function fgQuickHTML(cand, act, sel){
  var ok = {}; cand.forEach(function(f){ if(f.uid) ok[f.uid] = 1; });
  var gs = FG.map(function(g){ return {g:g, u:g.m.filter(function(u){ return ok[u]; })}; }).filter(function(x){ return x.u.length; });
  if(!gs.length) return "";
  return "<div class=\"fg-q\" role=\"group\" aria-label=\"Gruppen\">"+gs.map(function(x){ var on = sel && x.u.every(function(u){ return sel[u]; });
    return "<button type=\"button\" class=\"fg-chip"+(on ? " on" : "")+"\" data-act=\""+act+"\" data-g=\""+esc(x.g.id)+"\" aria-pressed=\""+!!on+"\">"+FGICO+"<span>"+esc(x.g.n)+"</span><small>"+x.u.length+"</small></button>"; }).join("")+"</div>";
}
function askGrp(gid){
  // „Tipps holen“ › Gruppen: Gruppe an-/abwählen (Empfänger = alle Mitglieder der gewählten Gruppen)
  var g = fgGet(gid); if(!g || !ASK) return; if(ASK.grp[gid]) delete ASK.grp[gid]; else ASK.grp[gid] = 1; renderAsk();
}
// Ganze Gruppe einladen: dieselbe Aktion wie beim Antippen einzelner Freunde, nach einer Rückfrage
function fgInvite(gid){
  var g = fgGet(gid), b = FRSP && FRSP.build(); if(!g || !b) return;
  var c = b.cand.filter(function(f){ return f.uid && g.m.indexOf(f.uid) > -1; }); if(!c.length) return;
  askConfirm(c.length===1 ? "@"+c[0].name+" einladen?" : c.length+" Personen aus „"+g.n+"“ einladen?", c.map(function(f){ return "@"+f.name; }).join(", "), "Einladen", function(){
    var cp = $("catPop");
    c.forEach(function(f){ var w = document.createElement("div"); w.hidden = true;
      w.innerHTML = "<button type=\"button\" data-act=\""+b.act+"\" data-uid=\""+esc(f.uid)+"\" data-mail=\""+esc(f.email||"")+"\" data-name=\""+esc(f.name||"")+"\""+b.attrs+"></button>";
      cp.appendChild(w); w.firstChild.click(); w.remove(); });
    if(c.length > 1) setTimeout(function(){ toast(c.length+" Personen aus „"+g.n+"“ eingeladen", false); }, 400);
  });
}

/* ---------- Einladungen & Mitreisende ---------- */
var INVN = {};
function invBadge(){ var b = $("invBadge"); if(b){ b.hidden = !INVITES.length; b.textContent = INVITES.length; } setNavDot(INVITES.length > 0 || FR.inc.length > 0); }
function invWatch(){
  if(invUnsub || !myMail()) return;
  invUnsub = fbDb.collection("trips").where("invites", "array-contains", myMail()).onSnapshot(function(qs){
    INVITES = qs.docs.filter(function(d){ var v = d.data()||{}; return !v.deleted && (v.members||[]).indexOf(acct.user.uid) < 0 && invOk(v.owner); }).map(function(d){ var v = d.data(); var om = (v.memberEmails||{})[v.owner] || "", rg = "";
      var zl0 = false, nc0 = false; try { var tj = JSON.parse(v.json||"{}"); if(tj.start) rg = rangeLabel(tj.start, tj.end); zl0 = !!tj.ziel; nc0 = !!tj.nach; if(nc0 && !tj.start && typeof rnTripLbl==="function") rg = rnTripLbl(tj); } catch(e){}
      return {id:d.id, name:v.name || "Reise", from:om, owner:v.owner, fromName:INVN[v.owner]||"", range:zl0 ? "Ziel" : rg, ziel:zl0, viewer:(v.viewInvites||[]).indexOf(myMail()) > -1, nach:nc0}; });
    INVITES.forEach(function(x){ if(x.owner && !(x.owner in INVN)){ INVN[x.owner] = ""; fbDb.collection("profiles").doc(x.owner).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ INVN[x.owner] = pv.name; INVITES.forEach(function(y){ if(y.owner===x.owner) y.fromName = pv.name; }); refreshSettings(); } }, function(){ invUnsub = null; setTimeout(function(){ if(acct.user) invWatch(); }, 15000); }); } });
    invBadge();
    var SK = "rp-invseen-"+acct.user.uid, seen = {}; try { seen = JSON.parse(localStorage.getItem(SK)||"{}"); } catch(e){}
    var neu = INVITES.filter(function(x){ return !seen[x.id]; });
    neu.forEach(function(x){ seen[x.id] = 1; }); lsSet(SK, JSON.stringify(seen));
    neu.forEach(function(x, i){ setTimeout(function(){ var nm = INVN[x.owner]; ntAdd({id:"inv:"+x.id, type:"invite", trip:x.id, text:(nm ? atn(nm) : (x.from||"Jemand"))+(x.ziel ? " teilt das Ziel „"+x.name+"“ mit dir" : x.nach && !x.viewer ? " fragt: Warst du bei „"+x.name+"“ dabei?" : " lädt dich zur Reise „"+x.name+"“ ein")+(x.viewer?" (als Beobachter)":"")}); }, 800 + i*5200); });
    refreshSettings();
  }, function(){});
}
function invAccept(id){
  var FV = window.firebase.firestore.FieldValue, u = {members:FV.arrayUnion(acct.user.uid), invites:FV.arrayRemove(myMail())};
  var iv = INVITES.filter(function(x){ return x.id===id; })[0];
  if(iv && iv.viewer){ u.viewers = FV.arrayUnion(acct.user.uid); u.viewInvites = FV.arrayRemove(myMail()); }
  u["memberEmails."+acct.user.uid] = myMail();
  if(!(iv && iv.viewer)) akJoinMark(id); // Beitritt als Aktivität festhalten, sobald die Reise da ist
  tripRef(id).update(u).then(function(){ toast("Einladung angenommen", false); if(iv && iv.viewer) setTimeout(function(){ obsAsk(id); }, 1500); if(!(iv && iv.ziel)){ S.cur = id; lsSet(KEY, JSON.stringify(S)); } acctPull(); closeSettings(); if(iv && iv.ziel) setTimeout(function(){ openZiele(S.trips[id] ? id : ""); }, 600); }, function(e){ toast("Annehmen fehlgeschlagen: "+(e && e.message), false); });
}
function invDecline(id){ var FV = window.firebase.firestore.FieldValue, iv = INVITES.filter(function(x){ return x.id===id; })[0], u = {invites:FV.arrayRemove(myMail())}; if(iv && iv.viewer) u.viewInvites = FV.arrayRemove(myMail()); tripRef(id).update(u).then(function(){ toast("Einladung abgelehnt", false); }, function(){ toast("Ablehnen fehlgeschlagen", false); }); }
var invRole = "member";
function invLocal(mail){ var m = META[S.cur]; if(!m) return; if(m.invites.indexOf(mail)<0) m.invites.push(mail); m.viewInvites = (m.viewInvites||[]).filter(function(x){ return x!==mail; }); if(invRole==="viewer") m.viewInvites.push(mail); }
function invUpd(mail){ var FV = window.firebase.firestore.FieldValue, u = {invites:FV.arrayUnion(mail)}; u.viewInvites = invRole==="viewer" ? FV.arrayUnion(mail) : FV.arrayRemove(mail); return u; }
/* ---------- Offline-Karte: Kartenkacheln des Reisegebiets vorab laden (eigener Zwischenspeicher, den der Service Worker nutzt) ---------- */
var OFF = {run:null, done:0, all:0, err:0}, OFFTPL = null, OFFMAX = 1500;
function offKey(tid){ return "rp-off-"+tid; }
function offCacheName(tid){ return "reiseplan-offline-"+String(tid).replace(/[^A-Za-z0-9_-]/g, ""); }
function offMeta(tid){ try { return JSON.parse(lsGet(offKey(tid)) || "null"); } catch(e){ return null; } }
/* Gebiet: Hotels, Orte und alle Orte der Reise mit Adresse, etwas Rand */
function offBox(){
  var t = T(), pts = [];
  t.hotels.concat(t.orte).forEach(function(x){ if(hasLoc(x)) pts.push(x); });
  Object.keys(t.places).forEach(function(id){ var p = t.places[id]; if(p && hasLoc(p)) pts.push(p); });
  if(!pts.length) return null;
  var W = 180, S0 = 90, E = -180, N = -90;
  pts.forEach(function(p){ W = Math.min(W, +p.lo); E = Math.max(E, +p.lo); S0 = Math.min(S0, +p.la); N = Math.max(N, +p.la); });
  var pad = 0.012; return [W - pad, S0 - pad, E + pad, N + pad];
}
function offTx(lo, z){ return Math.floor((lo + 180)/360*Math.pow(2, z)); }
function offTy(la, z){ var r = la*Math.PI/180; return Math.floor((1 - Math.log(Math.tan(r) + 1/Math.cos(r))/Math.PI)/2*Math.pow(2, z)); }
function offRange(b, z){ var x0 = offTx(b[0], z), x1 = offTx(b[2], z), y0 = offTy(b[3], z), y1 = offTy(b[1], z); return {z:z, x0:x0, x1:x1, y0:y0, y1:y1, n:(x1 - x0 + 1)*(y1 - y0 + 1)}; }
/* Zoomstufen 10 bis höchstens 16, solange es unter OFFMAX Kacheln bleibt */
function offPlan(b){
  var rs = [], n = 0;
  for(var z = 10; z <= 16; z++){ var r = offRange(b, z); if(z > 12 && n + r.n > OFFMAX) break; rs.push(r); n += r.n; }
  return {rs:rs, n:n, zmax:rs.length ? rs[rs.length-1].z : 0};
}
function offTpl(){
  if(OFFTPL) return OFFTPL;
  try { var st = map && map.getStyle(), ids = st ? Object.keys(st.sources) : [];
    for(var i = 0; i < ids.length; i++){ var s = map.getSource(ids[i]); if(s && s.type==="vector" && s.tiles && s.tiles[0]) return s.tiles[0]; } } catch(e){}
  return null;
}
/* Umland vorladen (wie Apple Karten): steht die Karte still, holt die App die Kacheln der nächsten 3 Rauszoom-Stufen
   in den Speicher des Service Workers. Beim Rauszoomen ist die Umgebung dann sofort da statt Kachel für Kachel aus dem Netz.
   Je Stufe nur so viele Kacheln, wie der Bildschirm zeigt (~10), jede höchstens einmal je Sitzung; nicht im Datensparmodus/offline. */
var WARM = {}, WARMT = 0;
function warmSoon(){ clearTimeout(WARMT); WARMT = setTimeout(warmTiles, 1200); }
function warmTiles(){
  if(!mapReady || !navigator.onLine || (navigator.connection && navigator.connection.saveData) || !navigator.serviceWorker || !navigator.serviceWorker.controller) return;
  var tpl = offTpl(), urls = tpl ? warmList(tpl) : [];
  if(tlOn() && map.getZoom() >= TLZ) urls = urls.concat(tlWarmList());
  var i = 0, next = function(){ if(i >= urls.length) return; var u = urls[i++]; fetch(u).then(function(r){ return r.blob(); }).catch(function(){}).then(next); };
  next(); next(); // zwei gleichzeitig: die Kacheln, die die Karte gerade selbst braucht, gehen vor
}
/* Kacheln eines Zoom-Levels, als stünde die Karte auf diesem Zoom: doppelter Bildschirm-Ausschnitt plus pad Kacheln Rand (Kachel = 512 Pixel) */
function warmZ(tpl, z, pad){
  var c = map.getCenter(), cv = map.getCanvas(), w = cv.clientWidth, h = cv.clientHeight, out = [];
  var n = Math.pow(2, z), cx = (c.lng + 180)/360*n, r = c.lat*Math.PI/180, cy = (1 - Math.log(Math.tan(r) + 1/Math.cos(r))/Math.PI)/2*n, hx = w/512 + pad, hy = h/512 + pad;
  for(var x = Math.floor(cx - hx); x <= Math.floor(cx + hx); x++) for(var y = Math.max(0, Math.floor(cy - hy)); y <= Math.min(n - 1, Math.floor(cy + hy)); y++){
    var u = tpl.replace("{z}", z).replace("{x}", ((x % n) + n) % n).replace("{y}", y); if(!WARM[u]){ WARM[u] = 1; out.push(u); } }
  return out;
}
function warmList(tpl){
  var z0 = Math.floor(map.getZoom()), urls = [];
  for(var z = z0 - 1; z >= Math.max(4, z0 - 3); z--) urls = urls.concat(warmZ(tpl, z, .5));
  return urls;
}
/* ÖPNV außerhalb der Stadtpakete (Transitland): beim Stillstand die Linien-Kacheln rund um den Ausschnitt (eine Kachel Rand)
   (doppelter Ausschnitt) und die nächste Rauszoom-Stufe vorladen – beim Verschieben sind die Linien dann sofort da. Sparsam, weil jede Kachel
   das Kontingent des Schlüssels belastet: höchstens TLWMAX je Sitzung, Haltestellen erst ab Zoom 11, Busse gar nicht extra. */
var TLWMAX = 120, TLWN = 0;
function tlWarmList(){
  if(TLWN >= TLWMAX) return [];
  var z = Math.min(14, Math.floor(map.getZoom())), out = warmZ(tlUrl("routes"), z, .5).concat(z > TLZ ? warmZ(tlUrl("routes"), z - 1, .5) : []);
  if(z >= 11) out = out.concat(warmZ(tlUrl("stops"), z, .5));
  out = out.slice(0, TLWMAX - TLWN); TLWN += out.length;
  return out;
}
/* Schriften und Symbole des Kartenstils mitnehmen (sonst fehlen offline die Beschriftungen) */
function offExtras(){
  var out = [];
  try { var st = map.getStyle(), fonts = {};
    (st.layers||[]).forEach(function(l){ var f = l.layout && l.layout["text-font"]; if(Array.isArray(f) && f.every(function(x){ return typeof x==="string"; })) fonts[f.join(",")] = 1; });
    if(st.glyphs) Object.keys(fonts).forEach(function(f){ ["0-255", "256-511", "8192-8447"].forEach(function(r){ out.push(st.glyphs.replace("{fontstack}", encodeURIComponent(f)).replace("{range}", r)); }); });
    if(typeof st.sprite==="string") [".json", ".png", "@2x.json", "@2x.png"].forEach(function(x){ out.push(st.sprite+x); });
  } catch(e){}
  return out;
}
function offTiles(d){
  var box = function(r){ var la = r/111320, lo = r/(111320*Math.cos(d.la*Math.PI/180)); return [d.la-la, d.lo-lo, d.la+la, d.lo+lo]; }, out = [];
  var lv = tlKey() ? [["k", d.r]] : [["a", d.r], ["b", d.r], ["c", Math.min(d.r, 4000)]]; // mit Transitland (offTl) aus OpenStreetMap nur die Leihrad-Stationen
  lv.forEach(function(x){ var b = box(x[1]); out = out.concat(vtCover(x[0], b[0], b[1], b[2], b[3])); });
  return out;
}
/* ÖPNV fürs Offline-Paket: New York ist eingebaut (Fahrpläne, Busse, Fähren), dazu Citi-Bike-Stationen;
   andere Ziele der Reise: Bahnen, Busse und Bezirke aus OpenStreetMap in den Gerätespeicher */
function offTransit(run){
  var t = T(), os = (t.orte||[]).filter(function(o){ return o && (hasLoc(o) || o.bb); });
  var cs = os.length > 1 ? os.map(function(o){ return destNow(o, true); }) : [destNow(null, true)], nyc = cs.some(function(C){ return C && inNYC(C); });
  var ds = destAll(), jobs = [], res = {nyc:nyc, n:[], err:0};
  if(nyc){
    jobs.push(function(){ return fetch("bus.json").then(function(r){ if(!r.ok) throw 0; }); });
    jobs.push(function(){ return fetch("nyc-sched.json").then(function(r){ if(!r.ok) throw 0; }); });
    jobs.push(function(){ return cbJSON(CB_BASE+"station_information.json").then(function(j){
      var st = ((j && j.data && j.data.stations) || []).filter(function(x){ return x && x.lat && x.lon; }).map(function(x){ return [String(x.station_id), String(x.name||"Station").slice(0, 60), +(+x.lat).toFixed(6), +(+x.lon).toFixed(6), x.capacity||0]; });
      if(!st.length) throw 0; lsSet("rp-cb-info", JSON.stringify({at:Date.now(), s:st})); }); });
  }
  ds.forEach(function(d){ var ok = true;
    jobs.push(function(){
      return destGet(d.k+":nb").then(function(v){
        if(v && Date.now() - v.at < 30*864e5) return;
        return nbFetch(d).then(function(v2){
          destPut(d.k+":nb", v2);
          if(DEST && DEST.k===d.k){ DEST.nb = v2; DEST.st.nb = ""; destApply("nb"); } });
      }).catch(function(e){ ok = false; throw e; });
    });
    // ÖPNV-Kacheln rund ums Ziel: Bahnen und Trams im Suchgebiet, Busse im Kern (bis 4 km)
    var tj = function(){ return offTiles(d).map(function(k){ return function(){
      return vtGet(k).then(function(v){
        if(v && Date.now() - v.at < 30*864e5) return;
        return vtFetch(k).then(function(v2){ vtPut(k, v2); VT.mem[k] = v2; VT.st[k] = ""; vtApply(); });
      }).catch(function(e){ ok = false; throw e; });
    }; }); };
    // Stadtpaket statt Kacheln aus OpenStreetMap; gibt es das Paket (noch) nicht, doch die Kacheln
    var cj = cpOffJobs(d, tj); cj.forEach(function(f){ jobs.push(function(){ return f().catch(function(e){ ok = false; throw e; }); }); });
    if(!cj.length) tj().forEach(function(f){ jobs.push(f); });
    jobs.push(function(){ if(ok) res.n.push(d.n || "Ziel"); return Promise.resolve(); });
  });
  OFF.all += jobs.length;
  // nacheinander, damit Overpass nicht überlastet wird
  return jobs.reduce(function(pr, f){ return pr.then(function(){ if(run.stop) return;
    return f().catch(function(){ res.err++; }).then(function(){ OFF.done++; offShow(); }); }); }, Promise.resolve()).then(function(){ return res; });
}
function offStart(){
  if(OFF.run || !window.caches) return;
  if(!navigator.onLine){ toast("Offline – der Download startet, sobald du Internet hast.", false); return; }
  var b = offBox(), tpl = offTpl(); if(!b){ toast("Die Reise hat noch keine Orte mit Adresse.", false); return; }
  if(!tpl){ toast("Die Karte ist noch nicht geladen – bitte kurz warten.", false); return; }
  var P0 = offPlan(b), urls = [];
  P0.rs.forEach(function(r){ for(var x = r.x0; x <= r.x1; x++) for(var y = r.y0; y <= r.y1; y++) urls.push(tpl.replace("{z}", r.z).replace("{x}", x).replace("{y}", y)); });
  urls = urls.concat(offExtras()).concat(offTl(b));
  var tid = S.cur, run = OFF.run = {tid:tid, stop:false}; OFF.done = 0; OFF.all = urls.length; OFF.err = 0; OFF.ph = "Karte"; var bytes = 0, i = 0, tr = null;
  offShow();
  caches.open(offCacheName(tid)).then(function(c){
    var next = function(){ if(run.stop || i >= urls.length) return Promise.resolve(); var u = urls[i++];
      return c.match(u).then(function(hit){ if(hit) return; return fetch(u).then(function(r){ if(!r.ok) throw 0; return r.clone().arrayBuffer().then(function(ab){ bytes += ab.byteLength; return c.put(u, r); }); }); })
        .catch(function(){ OFF.err++; }).then(function(){ OFF.done++; if(OFF.done % 25===0 || OFF.done===OFF.all) offShow(); return next(); }); };
    return Promise.all([0,1,2,3,4,5].map(next));
  }).then(function(){ if(run.stop) return; OFF.ph = "ÖPNV"; offShow(); return offTransit(run).then(function(r){ tr = r; }); }).then(function(){
    OFF.run = null; OFF.ph = "";
    if(run.stop){ offShow(); return; }
    var old = offMeta(tid) || {}, terr = tr ? tr.err : 0;
    lsSet(offKey(tid), JSON.stringify({at:Date.now(), n:urls.length - OFF.err, z:P0.zmax, mb:Math.round(bytes/1e5)/10 || old.mb || 0, nyc:!!(tr && tr.nyc), dst:tr ? tr.n : [], terr:terr}));
    offShow();
    toast(OFF.err > urls.length/2 ? "Offline-Karte: viele Kacheln konnten nicht geladen werden ("+OFF.err+")." : terr ? "Offline gespeichert – ÖPNV teilweise nicht geladen, bitte später aktualisieren." : "Karte und ÖPNV offline gespeichert"+(OFF.err ? " ("+OFF.err+" Kacheln fehlen)" : ""), false);
  }, function(){ OFF.run = null; OFF.ph = ""; offShow(); toast("Offline-Karte konnte nicht gespeichert werden (Speicher voll?).", false); });
}
function offStop(){ if(OFF.run) OFF.run.stop = true; }
function offDel(){
  var tid = S.cur; if(!window.caches) return;
  caches.delete(offCacheName(tid)).then(function(){ try { localStorage.removeItem(offKey(tid)); } catch(e){} offShow(); toast("Offline-Daten entfernt", false); });
}
/* Reise-Einstellungen › Offline: Schalter mit Rückfrage (Entwurf A, Ferdinand 20.12.2026). Der Schalter steht an, solange ein Paket gespeichert ist
   oder gerade lädt, und springt erst nach der Bestätigung um (Einschalten „Jetzt laden“, Ausschalten „Entfernen“). Fortschritt als Balken in der Zeile. */
function offHTML(){
  if(!window.caches) return "";
  var m = offMeta(S.cur), b = offBox(), P0 = b ? offPlan(b) : null, run = OFF.run && OFF.run.tid===S.cur, on = !!(m || run);
  var tl = m ? [m.nyc ? "New York (eingebaut)" : ""].concat(m.dst || []).filter(Boolean) : [];
  var pc = run ? Math.round(OFF.done*100/Math.max(1, OFF.all)) : 0;
  var sub = run ? (OFF.ph==="ÖPNV" ? "Lädt ÖPNV … " : "Lädt Karte … ")+pc+" % · "+OFF.done+" von "+OFF.all
    : m ? "Gespeichert am "+new Date(m.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"})+(m.mb ? " · "+String(m.mb).replace(".", ",")+"\u00a0MB" : " · "+m.n+" Kacheln")+(m.terr ? " · ÖPNV unvollständig" : "")
    : P0 ? "Karte und ÖPNV · ca. "+Math.max(1, Math.round(P0.n*0.05))+"\u00a0MB" : "Erst Orte mit Adresse anlegen";
  var dis = !on && !P0;
  var h = "<div class=\"rs-isl offm"+(run ? " run" : "")+"\" id=\"offBox\">"+
    "<button type=\"button\" class=\"rs-li off-sw\" data-act=\"offtgl\" role=\"switch\" aria-checked=\""+on+"\""+(dis ? " disabled" : "")+">"+rsIc("download")+
      "<span class=\"rs-tx\"><b>Offline verfügbar</b><small>"+esc(sub)+"</small></span><em class=\"sw-mini"+(on ? " on" : "")+"\" aria-hidden=\"true\"></em></button>";
  if(run) h += "<div class=\"off-run\"><span class=\"off-bar\"><i style=\"width:"+pc+"%\"></i></span><button type=\"button\" class=\"off-stop\" data-act=\"offstop\">Abbrechen</button></div>";
  else if(m && P0) h += rsLi("offload", "", rsIc("sync"), "Aktualisieren", esc(m.n+" Kacheln · bis Zoom "+m.z+(tl.length ? " · ÖPNV: "+tl.join(", ") : m.dst ? "" : " · ÖPNV noch nicht geladen")), "");
  return h+"</div><p class=\"note off-fn\">Plan, Orte und Fotos funktionieren immer ohne Netz. Mit dem Schalter kommen Karte und ÖPNV dazu. Laden im Hintergrund bei geschlossener App ist noch nicht verfügbar (erst in der iPhone-App).</p>";
}
/* Schalter: Ein- und Ausschalten nur nach Rückfrage (schwebende Glasinseln) */
function offToggle(){
  var tid = S.cur, m = offMeta(tid), run = OFF.run && OFF.run.tid===tid, t = S.trips[tid] || {}, nm = t.name ? " für "+t.name : "";
  if(m || run){
    askConfirm("Offline-Daten entfernen?", "Karte und ÖPNV"+nm+" werden von diesem Gerät gelöscht"+(m && m.mb ? ", "+String(m.mb).replace(".", ",")+"\u00a0MB werden frei" : "")+". Plan, Orte und Fotos bleiben.", "Entfernen", function(){ offStop(); offDel(); });
    return;
  }
  var b = offBox(), P0 = b ? offPlan(b) : null; if(!P0){ offStart(); return; }
  askConfirm("Offline verfügbar machen?", "Karte und ÖPNV"+nm+" werden auf diesem Gerät gespeichert: ca. "+P0.n+" Kacheln, etwa "+Math.max(1, Math.round(P0.n*0.05))+"\u00a0MB. WLAN empfohlen.", "Jetzt laden", offStart);
}
/* Reiseseite › Reise › „Offline-Karte“: dieselbe Schalter-Zeile wie in den Reise-Einstellungen (Ferdinand 20.12.2026), Tipp → offToggle mit Rückfrage */
function rspOffRow(id){
  var m = offMeta(id), run = OFF.run && OFF.run.tid===id, on = !!(m || run);
  var sub = run ? (OFF.ph==="ÖPNV" ? "Lädt ÖPNV … " : "Lädt Karte … ")+Math.round(OFF.done*100/Math.max(1, OFF.all))+" %"
    : m ? "Gespeichert am "+new Date(m.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"})+(m.mb ? " · "+String(m.mb).replace(".", ",")+"\u00a0MB" : "") : "Karte und ÖPNV ohne Netz";
  return "<button type=\"button\" class=\"rsp-row rsp-off\" id=\"rspOff\" data-act=\"rspoff\" data-trip=\""+esc(id)+"\" role=\"switch\" aria-checked=\""+on+"\"><span class=\"rsp-ri\">"+ic("download")+"</span>"+
    "<span class=\"rsp-rt\"><b>Offline-Karte</b><small>"+esc(sub)+"</small></span><em class=\"sw-mini"+(on ? " on" : "")+"\" aria-hidden=\"true\"></em></button>";
}
function offShow(){ var r = $("rspOff"); if(r) r.outerHTML = rspOffRow(r.getAttribute("data-trip"));
  var el = $("offBox"); if(!el) return; var d = document.createElement("div"); d.innerHTML = offHTML(); var n = d.querySelector("#offBox"); if(n) el.replaceWith(n); }   // nur die Insel ersetzen, die Fußnote bleibt
function shareBlock(){
  var id = S.cur, m = META[id];
  var h = "<div class=\"sec share\">";
  if(!acct.user){ return h+"<h4>Mitreisende &amp; Beobachter</h4><p class=\"note\">Melde dich an, um Reisen zu teilen.</p></div>"; }
  if(!m){ return h+"<h4>Mitreisende &amp; Beobachter</h4><p class=\"note\">Die Reise wird gerade ins Konto übertragen. Gleich kannst du andere einladen.</p></div>"; }
  var me = acct.user.uid, viewer = isViewerOf(id), man = canManage(id), vw = m.viewers||[], vi = m.viewInvites||[];
  var nameOf = function(uid0){ var f = FR.friends.filter(function(x){ return x.uid===uid0; })[0]; if(f && f.name) return atn(f.name); if(INVN[uid0]) return atn(INVN[uid0]);
    if(uid0 && !(uid0 in INVN) && fbDb){ INVN[uid0] = ""; fbDb.collection("profiles").doc(uid0).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ INVN[uid0] = pv.name; if(tab==="trip") renderSheet(); if(PL.open) plRender(); if(shIsOpen) shRender(); } }, function(){}); }
    return (m.memberEmails||{})[uid0] || "Unbekannt"; };
  var RL = {owner:"Besitzer", admin:"Admin", member:"Mitreisende/r", viewer:"Beobachter"};
  // eine Person: Name, Rolle; wer sie verwalten darf, sieht Admin/Mitreisend und Entfernen
  var row = function(uid0){ var nm = nameOf(uid0), r = roleOf(id, uid0), mg = canManageUid(id, uid0);
    return "<li data-uid=\""+esc(uid0)+"\"><span class=\"mav\">"+esc((nm.replace("@","")[0]||"?").toUpperCase())+"</span><span class=\"mn\"><b class=\"mnn\">"+esc(nm)+(uid0===me ? " <small>(du)</small>" : "")+"</b><small class=\"role\">"+RL[r]+"</small>"+
      (mg && r!=="viewer" ? adminSeg(r, uid0) : "")+"</span>"+
      (mg ? "<button type=\"button\" class=\"btn g s\" data-act=\"mremove\" data-uid=\""+esc(uid0)+"\">Entfernen</button>" : "")+"</li>"; };
  var invRow = function(em, asV){ var f = FR.friends.filter(function(x){ return x.email===em; })[0], can = asV ? !viewer : man;
    return "<li class=\"inv\"><span class=\"mav\">"+ic("mail", "ii")+"</span><span class=\"mn\">"+esc(f ? atn(f.name) : em)+"<small class=\"role\">eingeladen</small></span>"+(can ? "<button type=\"button\" class=\"btn g s\" data-act=\"minvdel\" data-mail=\""+esc(em)+"\">Zurückziehen</button>" : "")+"</li>"; };
  var ord = {owner:0, admin:1, member:2};
  var mates = (m.members||[]).filter(function(u){ return vw.indexOf(u) < 0; }).sort(function(a, b){ return ord[roleOf(id, a)] - ord[roleOf(id, b)]; });
  var obs = (m.members||[]).filter(function(u){ return vw.indexOf(u) > -1; });
  var invM = (m.invites||[]).filter(function(em){ return vi.indexOf(em) < 0; }), invV = (m.invites||[]).filter(function(em){ return vi.indexOf(em) > -1; });
  if(viewer) h += "<p class=\"note rolenote\">Du bist <b>Beobachter</b>: Du siehst Plan, Tagebuch und Fotos und kannst kommentieren, aber nichts ändern.</p>";
  var invUi = function(role, label){ return (FR.friends.length ? "<div class=\"ag-grp ls-list frs-wrap\">"+frsPopBtn(label, "invtrippop", " data-role=\""+role+"\"")+"</div>" : "")+
    "<form class=\"gnew inv-"+role+"\" id=\""+(role==="viewer" ? "invFormV" : "invForm")+"\"><input type=\"email\" aria-label=\"E-Mail-Adresse\" id=\""+(role==="viewer" ? "invMailV" : "invMail")+"\" inputmode=\"email\" placeholder=\""+(FR.friends.length ? "oder E-Mail der Person" : "E-Mail der Person")+"\" autocomplete=\"off\"><button type=\"submit\" class=\"btn s\">Einladen</button></form>"; };
  // Mitreisende
  h += "<div class=\"sh-sec sh-mates\"><h4>Mitreisende</h4><ul class=\"mlist\">"+mates.map(row).join("")+invM.map(function(em){ return invRow(em, false); }).join("")+"</ul>";
  if(man) h += invUi("member", "Mitreisende einladen")+"<p class=\"note\">Mitreisende planen mit: Stopps, Gemerkt, Tagebuch, Fotos und Kommentare. Admins verwalten zusätzlich Personen, Name und Status.</p>";
  h += "</div>";
  // Beobachter
  h += "<div class=\"sh-sec sh-obs\"><h4>Beobachter</h4>"+(obs.length || invV.length ? "<ul class=\"mlist\">"+obs.map(row).join("")+invV.map(function(em){ return invRow(em, true); }).join("")+"</ul>" : "<p class=\"note sh-none\">Noch keine Beobachter.</p>");
  if(!viewer) h += invUi("viewer", "Beobachter einladen")+"<p class=\"note\">Beobachter sehen die Reise und können kommentieren, aber nichts ändern.</p>";
  if(isOwnerOf(id)) h += vlBlock(id, m);
  h += "</div>";
  if(!viewer) h += "<p class=\"note\">Es wird keine E-Mail verschickt: Die Einladung erscheint in der App bei den Mitteilungen und oben im Profil.</p>";
  return h+"</div>";
}
function adminSeg(r, u){ return "<span class=\"rseg\">"+[["admin","Admin"],["member","Mitreisend"]].map(function(x){ return "<button type=\"button\" data-act=\"madmin\" data-uid=\""+esc(u)+"\" data-v=\""+x[0]+"\" aria-pressed=\""+(r===x[0])+"\">"+x[1]+"</button>"; }).join("")+"</span>"; }
function invSend(im){
  if(im===myMail()){ toast("Das bist du selbst", false); return; }
  var m = META[S.cur]; if(m && (m.invites||[]).indexOf(im) > -1){ toast("Schon eingeladen", false); return; }
  tripRef(S.cur).update(invUpd(im)).then(function(){ invLocal(im); PL.q = ""; toast("Einladung an "+im+" gesendet", false); shRefresh(); }, function(e2){ toast("Einladen fehlgeschlagen: "+(e2 && e2.message), false); });
}
function shRefresh(){ if(tab==="trip") renderSheet(); if(PL.open) plRender(); if(shIsOpen) shRender(); }
function shErr(what){ return function(e){ toast(what+" fehlgeschlagen"+(e && e.message ? ": "+e.message : ""), false); }; }
/* Person entfernen (Besitzer: alle; Admin: normale Mitreisende und Beobachter). Fotos und Kommentare der Person bleiben (Ferdinand 07.12.) */
function memberRemove(id, u){
  var m = META[id]; if(!m || !canManageUid(id, u)) return;
  var nm = (FR.friends.filter(function(x){ return x.uid===u; })[0] || {}).name || INVN[u] || (m.memberEmails||{})[u] || "Die Person";
  askConfirm(atn(nm)+" entfernen?", "Die Person verliert den Zugang zur Reise. Ihre Fotos und Kommentare bleiben in der Reise.", "Entfernen", function(){
    var FV = window.firebase.firestore.FieldValue, up = {members:FV.arrayRemove(u), viewers:FV.arrayRemove(u)}; up["memberEmails."+u] = FV.delete();
    if((m.admins||[]).indexOf(u) > -1) up.admins = FV.arrayRemove(u);
    if(m.owner===(acct.user && acct.user.uid)) locWeg(id, u); // letzter Standort der Person geht mit
    tripRef(id).update(up).then(function(){ var x = function(a){ return (a||[]).filter(function(v){ return v!==u; }); };
      m.members = x(m.members); m.viewers = x(m.viewers); m.admins = x(m.admins); toast(atn(nm)+" entfernt", false); shRefresh(); }, shErr("Entfernen"));
  });
}
/* Rolle unter Mitreisenden: Admin oder normal (Admins herabstufen nur der Besitzer) */
function memberAdmin(id, u, on){
  var m = META[id]; if(!m || !canManageUid(id, u) || (m.viewers||[]).indexOf(u) > -1) return;
  if(((m.admins||[]).indexOf(u) > -1)===on) return;
  var FV = window.firebase.firestore.FieldValue;
  tripRef(id).update({admins:on ? FV.arrayUnion(u) : FV.arrayRemove(u)}).then(function(){ m.admins = (m.admins||[]).filter(function(v){ return v!==u; }); if(on) m.admins.push(u);
    toast(on ? "Jetzt Admin" : "Jetzt Mitreisende/r ohne Admin-Rechte", false); shRefresh(); }, shErr("Ändern"));
}
/* Reise verlassen (Mitreisende und Beobachter): wahlweise eigene Fotos, Kommentare und Likes mitlöschen. Orte und Notizen bleiben. */
function leaveAsk(id){
  var t = S.trips[id], m = META[id]; if(!t || !acct.user || !m || isOwnerOf(id)) return;
  askChoice("Reise „"+(t.name||"Reise")+"“ verlassen?", "Du verlierst den Zugang zur Reise. Orte, die du hinzugefügt hast, bleiben für die anderen bestehen.", [
    {lbl:"Verlassen", sub:"Deine Fotos, Kommentare und Likes bleiben in der Reise", fn:function(){ leaveTrip(id, false); }},
    {lbl:"Verlassen und meine Inhalte löschen", sub:isViewerOf(id) ? "Deine Kommentare und Likes werden gelöscht" : "Deine Fotos, Kommentare und Likes werden gelöscht, auch an Orten", cls:"del", fn:function(){ leaveTrip(id, true); }}
  ]);
}
var LEAVING = null;
function leaveTrip(id, wipe){
  if(LEAVING) return; var t = S.trips[id]; if(!t) return; var nm = t.name || "Reise";
  var go = function(n){
    LEAVING = null; closePl(); shClose();
    delete S.trips[id];
    // einzige Reise: erst der leere Ausgangsplan, dann speichern. Zeigte S.cur noch auf die verlassene Reise, holte der Schutz für Beobachter in save()
    // sie sofort zurück, und das Verlassen kam nie auf dem Server an (31.12.2026)
    if(!Object.keys(S.trips).length){ S = fresh(); Object.keys(S.trips).forEach(function(k){ lastLocal[k] = tripSig(S.trips[k]); }); }
    else if(S.cur===id) S.cur = liveIds(true)[0] || Object.keys(S.trips)[0];
    save();
    tdraft = null; if(tab==="trip") tab = "day"; pickDefaultDay(); renderAll(); if(profOpen) renderProfile();
    toast("Reise „"+nm+"“ verlassen"+(n ? " – "+n+(n===1 ? " Beitrag" : " Beiträge")+" gelöscht" : ""), false);
  };
  if(!wipe){ go(0); return; }
  LEAVING = id; toast("Deine Inhalte werden gelöscht …", false);
  wipeMine(id).then(go, function(e){ LEAVING = null; toast("Löschen fehlgeschlagen"+(e && e.message ? ": "+e.message : "")+" – du bist noch in der Reise", false); });
}
/* eigene Fotos (Mitreisende), Kommentare und Likes einer Reise löschen; Fotos zuerst aus der Reise austragen und abgleichen */
function wipeMine(id){
  var me = acct.user.uid, ref = tripRef(id), ed = !isViewerOf(id), t = S.trips[id], n = 0;
  var del = function(docs){ return Promise.all(docs.map(function(d){ return d.ref.delete().then(function(){ n++; }); })); };
  return (ed ? ref.collection("photos").where("by", "==", me).get() : Promise.resolve(null)).then(function(qs){
    var docs = qs ? qs.docs : [], ids = docs.map(function(d){ return d.id; }), q = phQueue(), inTrip = {};
    Object.keys(t.photos||{}).forEach(function(k){ (t.photos[k]||[]).forEach(function(x){ inTrip[x] = 1; }); });
    q.up.forEach(function(x){ if(inTrip[x] && ids.indexOf(x) < 0){ ids.push(x); n++; } }); // noch nicht hochgeladen: gehören mir
    if(!ids.length) return docs;
    q.up = q.up.filter(function(x){ return ids.indexOf(x) < 0; }); phSaveQ(q);
    Object.keys(t.photos||{}).forEach(function(k){ t.photos[k] = t.photos[k].filter(function(x){ return ids.indexOf(x) < 0; }); if(!t.photos[k].length) delete t.photos[k]; });
    ids.forEach(function(x){ if(t.capt) delete t.capt[x]; phWeg(x); idbDo("readwrite", function(st){ st.delete(x); }).catch(function(){}); });
    if(t.cover && t.cover.ph && ids.indexOf(t.cover.ph) > -1) delete t.cover;
    save(); acctTrack(); return acctFlushTrip(id).then(function(){ return docs; });
  }).then(function(docs){ // Dateien in Storage mitlöschen (st-Fotos)
    return Promise.all(docs.map(function(d){ return d.data && (d.data()||{}).st ? fstDel(id, d.id).catch(function(){}) : null; })).then(function(){ return docs; });
  }).then(del).then(function(){
    return Promise.all((ed ? ["comments", "pcomments"] : ["comments"]).map(function(c){ return ref.collection(c).where("by", "==", me).get().then(function(qs){ return qs.docs; }); }));
  }).then(function(r){ return del([].concat.apply([], r)); }).then(function(){ return n; });
}
/* wartet, bis eine Reise hochgeladen ist (z. B. vor dem Verlassen) */
function acctFlushTrip(id){ return new Promise(function(res, rej){ var k = 0; (function tick(){ if(!pend[id] && !pushing) return res(); if(++k > 100) return rej(new Error("Abgleich dauert zu lange")); if(!pushing) acctPush(); setTimeout(tick, 200); })(); }); }
/* Besitzer: Reise löschen = Papierkorb für alle (Gelöschte Reisen, wiederherstellbar) */
function delTripNow(){
  if(!canDelTrip(S.cur)) return; closePl();
  undoSnap = snapshot(); var tn = T().name; T().arch = Date.now(); ensureLive();
  confirmKey = null; sel = null; tdraft = null; tab = "day"; save(); dirty(); pickDefaultDay(); toast("Reise „"+tn+"“ gelöscht", true); renderAll(); fitDay();
}

/* ---------- Datenmüll prüfen (Ferdinand 08.12.2026, Analyse Punkt 5): NUR LESEN, nichts wird gelöscht ----------
   Konto › Daten › „Datenmüll prüfen“ zählt Altbestand aus der Zeit, bevor Löschen alles mitnahm:
   (a) endgültig gelöschte eigene Reisen (Hülle deleted:true): verbliebene Fotos, Kommentare, private Kommentare, Live-Standorte;
   (b) bestehende Reisen (Besitzer/Mitreisende): Foto-Dokumente gelöschter Orte, Bewertungen/Notizen/Merker zu gelöschten Orten.
   Zählen über die Firestore-REST-Schnittstelle: Anzahl per runAggregationQuery (keine Fotodaten), Fotos per runQuery mit nur dem Feld „place“. */
var MUELL = null;
var MUELLF = ["done","times","photos","privP","rating","overrated","notes","privN"];
function muellOrphans(t){ // Einträge der Reise, die auf nicht mehr vorhandene Orte zeigen
  var pl = t.places || {}, n = {keys:0, ph:0, ids:{}}, add = function(id){ if(!pl[id]){ n.ids[id] = 1; return true; } return false; };
  MUELLF.forEach(function(k){ Object.keys(t[k]||{}).forEach(function(id){ if(add(id)){ n.keys++; if(k==="photos") n.ph += (t.photos[id]||[]).length; } }); });
  ["rateU","overU"].forEach(function(k){ Object.keys(t[k]||{}).forEach(function(u){ Object.keys(t[k][u]||{}).forEach(function(id){ if(add(id)) n.keys++; }); }); });
  return n;
}
function muellRest(path, body){
  var u = window.firebase && window.firebase.auth().currentUser; if(!u) return Promise.reject(new Error("nicht angemeldet"));
  var pid = window.firebase.app().options.projectId;
  return u.getIdToken().then(function(tok){ return acHdr({"Authorization":"Bearer "+tok, "Content-Type":"application/json"}); }).then(function(h){ return fetch("https://firestore.googleapis.com/v1/projects/"+pid+"/databases/(default)/documents/"+path, {method:"POST", headers:h, body:JSON.stringify(body)}); })
    .then(function(r){ return r.json().then(function(j){ if(!r.ok) throw new Error((j && j.error && j.error.status) || ("HTTP "+r.status)); return j; }); });
}
function muellCount(tid, col){
  return muellRest("trips/"+tid+":runAggregationQuery", {structuredAggregationQuery:{structuredQuery:{from:[{collectionId:col}]}, aggregations:[{alias:"n", count:{}}]}})
    .then(function(j){ var r = (j[0] && j[0].result && j[0].result.aggregateFields && j[0].result.aggregateFields.n) || {}; return +(r.integerValue || 0); }, function(){ return null; });
}
function muellPhotoPlaces(tid){
  return muellRest("trips/"+tid+":runQuery", {structuredQuery:{from:[{collectionId:"photos"}], select:{fields:[{fieldPath:"place"}]}}})
    .then(function(j){ return (j||[]).filter(function(x){ return x.document; }).map(function(x){ var f = x.document.fields || {}; return {id:x.document.name.split("/").pop(), place:(f.place && f.place.stringValue) || ""}; }); }, function(){ return null; });
}
function muellScan(){
  if(!fbDb || !acct.user) return; var me = acct.user.uid;
  MUELL = {busy:true, rows:[], err:""}; refreshSettings();
  myTrips().get().then(function(qs){
    return Promise.all(qs.docs.map(function(d){
      var v = d.data() || {}, id = d.id, own = v.owner===me, ed = (v.viewers||[]).indexOf(me) < 0, data = null;
      try { data = v.json ? JSON.parse(v.json) : null; } catch(e){}
      var name = v.name || (data && data.name) || (S.trips[id] && S.trips[id].name) || "Reise";
      if(v.deleted || !data){
        if(!own) return null;
        return Promise.all(["photos", "comments", "pcomments", "loc"].map(function(c){ return muellCount(id, c); })).then(function(n){
          return {id:id, name:name, del:true, ph:n[0], cm:n[1], pcm:n[2], loc:n[3]}; });
      }
      if(!ed) return null;
      var t = S.trips[id] && !S.trips[id].seed ? S.trips[id] : data, o = muellOrphans(t), refd = {};
      Object.keys(t.photos||{}).forEach(function(k){ (t.photos[k]||[]).forEach(function(x){ refd[x] = 1; }); });
      return muellPhotoPlaces(id).then(function(ps){
        var lost = ps ? ps.filter(function(p){ return p.place && !(t.places||{})[p.place] && !refd[p.id]; }).map(function(p){ return p.id; }) : null;
        return {id:id, name:name, del:false, phDoc:lost ? lost.length : null, lost:lost || [], keys:o.keys, places:Object.keys(o.ids).length, phRef:o.ph};
      });
    }));
  }).then(function(rows){
    MUELL = {busy:false, at:Date.now(), err:"", rows:rows.filter(function(r){ return r && (r.del ? (r.ph||0)+(r.cm||0)+(r.pcm||0)+(r.loc||0) > 0 || [r.ph, r.cm, r.pcm, r.loc].indexOf(null) > -1 : r.phDoc || r.keys || r.phDoc===null); })};
    refreshSettings();
  }, function(e){ MUELL = {busy:false, rows:[], err:(e && e.message) || "Prüfen fehlgeschlagen"}; refreshSettings(); });
}
function muellN(n, one, more){ return n===null ? "? "+more+" (nicht lesbar)" : n+" "+(n===1 ? one : more); }
function muellHTML(){
  var h = "<p class=\"ag-note\">Zählt Reste aus der Zeit, bevor Löschen alles mitnahm. Prüfen liest nur; gelöscht wird erst mit „Reste entfernen“.</p>";
  if(!acct.user || !fbDb) return h+"<p class=\"ag-note\">Nur angemeldet möglich.</p>";
  if(!MUELL || MUELL.busy){ if(!MUELL) setTimeout(muellScan, 0); return h+"<div class=\"ag-grp\"><div class=\"ag-row\"><span class=\"ag-wait\"></span><span><b>Wird geprüft …</b></span></div></div>"; }
  if(MUELL.err) return h+"<p class=\"ag-note\">"+esc(MUELL.err)+"</p><div class=\"ag-grp ag-mt\"><button type=\"button\" class=\"ag-row\" data-act=\"muellscan\"><span><b>Erneut prüfen</b></span></button></div>";
  var R = MUELL.rows, del = R.filter(function(r){ return r.del; }), live = R.filter(function(r){ return !r.del; });
  if(!R.length) h += "<div class=\"ag-grp\"><div class=\"ag-row\"><span><b>Kein Datenmüll gefunden</b></span></div></div>";
  if(del.length){
    h += "<div class=\"ag-lbl\">Endgültig gelöschte Reisen</div><div class=\"ag-grp muell-l\">";
    del.forEach(function(r){ h += "<div class=\"ag-row\" data-muell=\""+esc(r.id)+"\"><span><b>"+esc(r.name)+"</b><small>"+esc([muellN(r.ph, "Foto", "Fotos"), muellN(r.cm, "Kommentar", "Kommentare"), muellN(r.pcm, "privater Kommentar", "private Kommentare"), muellN(r.loc, "Standort", "Standorte")].join(" · "))+"</small></span></div>"; });
    h += "</div>";
  }
  if(live.length){
    h += "<div class=\"ag-lbl\">Bestehende Reisen: Reste gelöschter Orte</div><div class=\"ag-grp muell-l\">";
    live.forEach(function(r){ var x = []; if(r.phDoc || r.phDoc===null) x.push(muellN(r.phDoc, "Foto ohne Ort im Konto", "Fotos ohne Ort im Konto")); if(r.keys) x.push(r.keys+" Einträge (Bewertung, Notiz, Fotoliste …) zu "+r.places+(r.places===1 ? " gelöschtem Ort" : " gelöschten Orten"));
      h += "<div class=\"ag-row\" data-muell=\""+esc(r.id)+"\"><span><b>"+esc(r.name)+"</b><small>"+esc(x.join(" · "))+"</small></span></div>"; });
    h += "</div>";
  }
  h += "<div class=\"ag-grp ag-mt\"><button type=\"button\" class=\"ag-row\" data-act=\"muellscan\"><span><b>Erneut prüfen</b></span></button></div>";
  if(R.length) h += "<p class=\"ag-note\">„Reste entfernen“ löscht nur die oben gezählten Reste. Orte, Fotos an bestehenden Orten und alles andere bleiben.</p><button type=\"button\" class=\"btn deltrip ag-kill\" data-act=\"muellclean\""+(MUELL.cleaning ? " disabled" : "")+">"+ic("del")+(MUELL.cleaning ? "Wird entfernt …" : "Reste entfernen")+"</button>";
  return h;
}
/* Reste entfernen (Ferdinand 08.12.2026: erst nach seiner Freigabe, nur auf seinen Tipp): genau das, was muellScan gezählt hat */
function muellCleanTrip(t){ // verwaiste Einträge aus der Reise nehmen; gibt Foto-IDs zurück, die nur an gelöschten Orten hingen
  var pl = t.places || {}, keep = {}, gone = {};
  Object.keys(t.photos||{}).forEach(function(k){ (t.photos[k]||[]).forEach(function(x){ (pl[k] ? keep : gone)[x] = 1; }); });
  MUELLF.forEach(function(k){ Object.keys(t[k]||{}).forEach(function(id){ if(!pl[id]) delete t[k][id]; }); });
  ["rateU","overU"].forEach(function(k){ Object.keys(t[k]||{}).forEach(function(u){ Object.keys(t[k][u]||{}).forEach(function(id){ if(!pl[id]) delete t[k][u][id]; }); }); });
  var ph = Object.keys(gone).filter(function(x){ return !keep[x]; });
  ph.forEach(function(x){ if(t.capt) delete t.capt[x]; if(t.privPh) delete t.privPh[x]; });
  if(t.cover && t.cover.ph && ph.indexOf(t.cover.ph) > -1) delete t.cover;
  return ph;
}
function muellClean(){
  if(!MUELL || MUELL.busy || MUELL.cleaning || !fbDb || !acct.user) return;
  var rows = MUELL.rows.slice(), jobs = [];
  MUELL.cleaning = true; refreshSettings();
  rows.forEach(function(r){
    if(r.del){ if(isOwnerOf(r.id) || !META[r.id]) jobs.push(tripPurgeSubs(r.id)); return; }
    var t = S.trips[r.id]; if(isViewerOf(r.id)) return;
    var ph = (r.lost||[]).slice();
    if(t && r.keys) muellCleanTrip(t).forEach(function(x){ if(ph.indexOf(x) < 0) ph.push(x); });
    ph.forEach(function(x){ phWeg(x); idbDo("readwrite", function(st){ st.delete(x); }).catch(function(){}); jobs.push(phCol(r.id).doc(x).delete().then(function(){ return fstDel(r.id, x); }).catch(function(){})); });
  });
  save(); renderAll();
  Promise.all(jobs).then(function(){ setTimeout(function(){ MUELL = null; refreshSettings(); toast("Reste entfernt", false); }, 1500); });
}
