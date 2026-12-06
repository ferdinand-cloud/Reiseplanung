/* ---------- PDF-Export: Druckseite (A5 wie ein Buch, A4 wählbar) mit Titel, Übersicht, je Tag Stationen/Tagebuch/Fotos, Lieblingsorte.
   Gedruckt wird über den Druckdialog (iPhone: Drucken → Teilen → Als PDF sichern). Nur Besitzer und Mitreisende. ---------- */
var PDF = {fmt:"A5", many:false, priv:false, busy:false};
function pdfCan(){ return !!T() && !T().ziel && !isViewer(); }
function pdfAsk(){
  if(!pdfCan()){ toast("Nur Reisende können die Reise als PDF sichern", false); return; }
  var el = $("cfPop"); if(!el){ el = document.createElement("div"); el.id = "cfPop"; el.className = "cfpop"; document.body.appendChild(el); }
  var draw = function(){ var x = tripStats(T());
    el.innerHTML = "<div class=\"cf-card\" role=\"dialog\" aria-modal=\"true\" aria-labelledby=\"pdfT\"><b id=\"pdfT\">Reise als PDF</b><p>"+esc(T().name||"Reise")+" · "+x.days+(x.days===1 ? " Tag" : " Tage")+" · "+x.photos+(x.photos===1 ? " Foto" : " Fotos")+"</p>"+
      "<div class=\"pdf-opt\"><label>Format</label><div class=\"seg2\"><button type=\"button\" data-pdf=\"A5\" aria-pressed=\""+(PDF.fmt==="A5")+"\">A5 wie ein Buch</button><button type=\"button\" data-pdf=\"A4\" aria-pressed=\""+(PDF.fmt==="A4")+"\">A4</button></div>"+
      "<label>Fotos je Tag</label><div class=\"seg2\"><button type=\"button\" data-pdf=\"few\" aria-pressed=\""+!PDF.many+"\">Wenige (bis 2)</button><button type=\"button\" data-pdf=\"many\" aria-pressed=\""+PDF.many+"\">Viele (bis 6)</button></div>"+
      "<button type=\"button\" class=\"ck\" data-pdf=\"priv\" style=\"border:0;background:none;padding:4px 0;cursor:pointer\"><em class=\"sw-mini"+(PDF.priv ? " on" : "")+"\" aria-hidden=\"true\"></em>Private Notizen und Fotos mitnehmen</button></div>"+
      "<div class=\"cf-row\"><button type=\"button\" class=\"cf-no\" data-pdf=\"no\">Abbrechen</button><button type=\"button\" class=\"cf-ok\" data-pdf=\"ok\">PDF erstellen</button></div></div>"; };
  draw(); el.hidden = false;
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
    "<p class=\"ft\">Erstellt mit Reiseplan</p></section>";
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
    h += "<div class=\"ag-grp\">"+INVITES.map(function(v){ return "<div class=\"ag-row inv\"><span><b>"+esc(v.name)+"</b><small>"+(v.range?esc(v.range)+" · ":"")+"Einladung von "+esc(v.fromName ? atn(v.fromName) : (v.from||"jemandem"))+(v.ziel ? "" : " · als "+(v.viewer?"Beobachter":"Mitreisende/r"))+"</small></span><span class=\"invb\"><button type=\"button\" class=\"btn s\" data-act=\"invacc\" data-trip=\""+v.id+"\">Annehmen</button><button type=\"button\" class=\"btn g s\" data-act=\"invdec\" data-trip=\""+v.id+"\">Ablehnen</button></span></div>"; }).join("")+"</div>";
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
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Follower und Gefolgt\" data-fr=\"1\"><div class=\"fr-head\">";
  var x = "<button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button>";
  if(!acct.user) return h+"<div class=\"fr-top\"><h3 class=\"ag-title\">Follower</h3>"+x+"</div></div><p class=\"note\">Melde dich an, um anderen zu folgen.</p></div>";
  var gr = frMain==="grp";
  h += "<div class=\"fr-top\"><div class=\"fr-tt\" role=\"tablist\"><button type=\"button\" role=\"tab\" class=\"ag-title\" data-act=\"frmain\" data-v=\"fol\" aria-selected=\""+!gr+"\">Follower</button><button type=\"button\" role=\"tab\" class=\"ag-title\" data-act=\"frmain\" data-v=\"grp\" aria-selected=\""+gr+"\">Gruppen</button></div>"+
    (gr ? (FR.friends.length ? "<button type=\"button\" class=\"fr-add\" data-act=\"fgnew\" aria-label=\"Neue Gruppe\" title=\"Neue Gruppe\">"+ic("plus")+"</button>" : "")
        : "<button type=\"button\" class=\"fr-add\" data-act=\"accview\" data-v=\"search\" aria-label=\"Leute hinzufügen\" title=\"Leute hinzufügen\">"+ic("useradd")+"</button>")+x+"</div>";
  if(gr) return h+"</div>"+fgListHTML(1)+"<p class=\"note\">Gruppen sind nur für dich sichtbar.</p></div>";
  return h+frTilesHTML()+frFiltHTML()+"</div>"+friendsHTML()+"</div>";
}
function frList(){ return frTab==="ing" ? FR.following : frTab==="req" ? FR.inc : FR.followers; }
function frFiltHTML(){
  var ing = frTab==="ing", rq = frTab==="req", ph = ing ? "Gefolgt durchsuchen" : rq ? "Anfragen durchsuchen" : "Follower durchsuchen";
  return frList().length > 1 ? "<label class=\"frs-q fr-filt\">"+FRSICO+"<input type=\"search\" id=\"frFilt\" value=\""+esc(frFilt)+"\" placeholder=\""+ph+"\" aria-label=\""+ph+"\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"search\"></label>" : "";
}
function friendsHTML(){
  var ing = frTab==="ing", list = frList(), q = norm(frFilt.trim().replace(/^@/, ""));
  var h = "";
  if(frTab==="req"){
    h += "<div class=\"ag-grp\">";
    if(!list.length) h += "<p class=\"note\">Keine offenen Anfragen. Wer dir folgen möchte, erscheint hier.</p>";
    list.forEach(function(r){ var fn = norm(r.name||""); h += "<div class=\"ag-row fr-req\" data-frn=\""+esc(fn)+"\""+(q && fn.indexOf(q) < 0 ? " hidden" : "")+"><span class=\"mav\">"+esc((r.name||"?")[0].toUpperCase())+"</span><span class=\"fn\"><b>"+esc(atn(r.name))+"</b><small>möchte dir folgen</small></span><span class=\"fr-yn\"><button type=\"button\" class=\"fr-no\" data-act=\"folrej\" data-uid=\""+esc(r.uid)+"\" aria-label=\"Anfrage von "+esc(atn(r.name))+" ablehnen\" title=\"Ablehnen\">"+ic("close")+"</button><button type=\"button\" class=\"fr-ok\" data-act=\"folacc\" data-uid=\""+esc(r.uid)+"\" aria-label=\"Anfrage von "+esc(atn(r.name))+" annehmen\" title=\"Annehmen\">"+ic("ok")+"</button></span></div>"; });
    if(list.length > 1) h += "<p class=\"note fr-none\""+(q && !list.some(function(f){ return norm(f.name||"").indexOf(q) > -1; }) ? "" : " hidden")+">Niemand mit diesem Namen.</p>";
    return h+"</div>";
  }
  h += "<div class=\"ag-grp\">";
  if(!list.length) h += "<p class=\"note\">"+(ing ? "Du folgst noch niemandem. Such Leute über ihren Benutzernamen." : "Dir folgt noch niemand. Schick deinen Einladungslink.")+"</p>";
  list.forEach(function(f){ var mu = frState(f.uid)==="friend", gs = mu ? fgOf(f.uid) : [], fn = norm(f.name||"");
    var sub = gs.length ? gs.map(function(g){ return g.n; }).join(" · ") : mu ? "Freund · ihr folgt euch" : ing ? "folgt dir nicht" : "folgt dir";
    h += "<div class=\"ag-row\" data-frn=\""+esc(fn)+"\""+(q && fn.indexOf(q) < 0 ? " hidden" : "")+"><span class=\"mav\">"+esc((f.name||"?")[0].toUpperCase())+"</span><span class=\"fn\"><b>"+esc(atn(f.name))+"</b><small>"+esc(sub)+"</small></span>"+
      (mu && !ing ? "<button type=\"button\" class=\"fg-for"+(gs.length ? " on" : "")+"\" data-act=\"fgfor\" data-uid=\""+esc(f.uid)+"\" aria-label=\"Gruppen für "+esc(atn(f.name))+"\">"+FGICO+"</button>" : "")+
      (ing ? folBtn("following", f.uid, f.name) : (mu ? "" : folBtn(frState(f.uid)==="requested" ? "requested" : "follower", f.uid, f.name))+"<button type=\"button\" class=\"fg-for fr-rm\" data-act=\"folrm\" data-uid=\""+esc(f.uid)+"\" aria-label=\"Follower "+esc(atn(f.name))+" entfernen\" title=\"Follower entfernen\">"+FRRMICO+"</button>")+"</div>"; });
  if(list.length > 1) h += "<p class=\"note fr-none\""+(q && !list.some(function(f){ return norm(f.name||"").indexOf(q) > -1; }) ? "" : " hidden")+">Niemand mit diesem Namen.</p>";
  return h+"</div><p class=\"note\">Freunde = ihr folgt euch gegenseitig. Nur Freunde sehen Inhalte mit der Sichtbarkeit „Freunde“, können mit dir chatten und zu Reisen eingeladen werden.</p>";
}
function profileHTML(){
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Profil bearbeiten\"><button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button>";
  h += "<button type=\"button\" class=\"back\" data-act=\"accview\" data-v=\"main\">‹ Mein Konto</button><h3 class=\"ag-title\">Profil bearbeiten</h3>";
  h += "<div class=\"ag-lbl\">Profilbild</div><div class=\"pe-av\">"+avHTML("pe-img")+"<div class=\"pe-btns\"><button type=\"button\" class=\"btn s\" data-act=\"avpick\">"+(PROF && PROF.photo ? "Ändern" : "Bild wählen")+"</button>"+
       (PROF && PROF.photo ? "<button type=\"button\" class=\"btn g s\" data-act=\"avdel\">Entfernen</button>" : "")+"</div></div>"+
       (PROF && PROF.name ? "" : "<p class=\"note\">Zuerst einen Benutzernamen speichern, dann kannst du ein Profilbild hinzufügen.</p>");
  h += "<div class=\"ag-lbl\">Benutzername</div><form class=\"gnew\" id=\"unForm\"><input type=\"text\" id=\"unIn\" maxlength=\"20\" value=\""+esc(PROF ? PROF.name : "")+"\" placeholder=\"z. B. ferdinand\" autocomplete=\"off\" autocapitalize=\"off\"><button type=\"submit\" class=\"btn s\">Speichern</button></form>";
  h += "<p class=\"note\" id=\"unMsg\">"+esc(unameMsg || "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich. Unter diesem Namen finden dich andere.")+"</p>";
  h += "<div class=\"ag-lbl\">E-Mail</div><p class=\"note\">"+esc(myMail())+" – nur für dich und deine Freunde sichtbar.</p>";
  return h+"</div>";
}
function searchHTML(){
  var h = "<div class=\"ag-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Leute suchen\"><button type=\"button\" class=\"ag-x\" data-act=\"acctclose\" aria-label=\"Schließen\">×</button>";
  h += "<button type=\"button\" class=\"back\" data-act=\"accview\" data-v=\"friends\">‹ Follower</button><h3 class=\"ag-title\">Leute suchen</h3>";
  if(!PROF){
    h += "<div class=\"ag-lbl\">Schritt 1: Dein eigener Name</div><p class=\"note\">Bevor du suchen kannst, brauchst du selbst einen Benutzernamen. Unter ihm finden und sehen dich andere – trag hier also <b>deinen</b> Namen ein, nicht den der gesuchten Person.</p>";
    h += "<form class=\"gnew\" id=\"unForm\"><input type=\"text\" id=\"unIn\" maxlength=\"20\" placeholder=\"z. B. ferdinand\" autocomplete=\"off\" autocapitalize=\"off\" autocorrect=\"off\" spellcheck=\"false\"><button type=\"submit\" class=\"btn s\">Festlegen</button></form>";
    h += "<p class=\"note\" id=\"unMsg\">"+esc(unameMsg || "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich.")+"</p>";
    return h+"</div>";
  }
  h += "<input type=\"search\" id=\"frQ\" class=\"frq\" placeholder=\"Benutzername eingeben\" autocomplete=\"off\" autocapitalize=\"off\" value=\""+esc(frSearch.q)+"\"><div id=\"frRes\" class=\"ag-grp frres\">"+frResHTML()+"</div>";
  h += "<div class=\"ag-grp\"><button type=\"button\" class=\"ag-row\" data-act=\"invshare\"><span><b>Per Link einladen</b><small>Wer den Link öffnet, kann dir gleich eine Anfrage schicken</small></span><em class=\"chev\">›</em></button></div>";
  return h+"</div>";
}

/* ---------- Freundesgruppen: nur für dich sichtbar (users/{uid}/fgroups/{id}: n = Name, m = Konto-IDs) ---------- */
var FG = [], fgUnsub = null, FGED = null,
  FGICO = ic("friends");
function fgCol(){ return fbDb.collection("users").doc(acct.user.uid).collection("fgroups"); }
function fgSort(a, b){ return String(a.n).localeCompare(b.n, "de", {sensitivity:"base"}); }
function fgWatch(){
  if(fgUnsub || !fbDb || !acct.user) return; var k = "rp-fg-"+acct.user.uid;
  try { FG = JSON.parse(lsGet(k)||"[]") || []; } catch(e){ FG = []; }
  fgUnsub = fgCol().onSnapshot(function(qs){
    FG = qs.docs.map(function(d){ var v = d.data()||{}; return {id:d.id, n:String(v.n||""), m:Array.isArray(v.m) ? v.m : []}; }).sort(fgSort);
    lsSet(k, JSON.stringify(FG)); fgRefresh();
  }, function(){});
}
function fgStop(){ if(fgUnsub) fgUnsub(); fgUnsub = null; FG = []; FGED = null; }
function fgGet(id){ return FG.filter(function(g){ return g.id===id; })[0]; }
// Mitglieder, die (noch) Freunde sind
function fgMem(g){ var ok = {}; FR.friends.forEach(function(f){ if(f.uid) ok[f.uid] = 1; }); return g.m.filter(function(u){ return ok[u]; }); }
function fgOf(uid0){ return FG.filter(function(g){ return g.m.indexOf(uid0) > -1; }); }
function fgPut(g){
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
  if(ASK && !cp.hidden && cp.querySelector(".ask-card")) renderAsk();
  if(FRSP && !cp.hidden && cp.querySelector(".frs-pop")) frsPopRender();
  if(FRPOP==="grp") frPopRender();
}
/* Freunde-Seite: Knöpfe „Gruppen“ und „Anfragen“ (roter Zähler = noch nicht angesehene Anfragen), Suchfeld über der Liste */
var frFilt = "", FRPOP = "";
var FRREQICO = "<svg viewBox=\"0 0 20 20\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"7\" r=\"3\"/><path d=\"M2.5 16.5c.6-3 2.8-4.5 5.5-4.5s4.9 1.5 5.5 4.5M15 6v5M12.5 8.5h5\"/></svg>";
function frReadKey(){ return "rp-frread-"+(acct.user ? acct.user.uid : ""); }
function frUnread(){ var rd = {}; try { rd = JSON.parse(lsGet(frReadKey())||"{}") || {}; } catch(e){} return FR.inc.filter(function(r){ return !rd[r.id]; }).length; }
function frMarkRead(){ var rd = {}; FR.inc.forEach(function(r){ rd[r.id] = 1; }); lsSet(frReadKey(), JSON.stringify(rd)); }
function frTilesHTML(){
  var u = frUnread(), ing = frTab==="ing", n = FR.inc.length;
  return "<div class=\"pf-seg fr-seg\" role=\"tablist\"><button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"fol\" aria-selected=\""+(frTab==="fol")+"\">Follower <em>"+FR.followers.length+"</em></button><button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"ing\" aria-selected=\""+ing+"\">Gefolgt <em>"+FR.following.length+"</em></button>"+
    "<button type=\"button\" role=\"tab\" data-act=\"frtab\" data-v=\"req\" aria-selected=\""+(frTab==="req")+"\" aria-label=\"Anfragen"+(n ? " · "+n+" offen" : "")+"\">Anfragen "+(u ? "<i class=\"fr-badge\">"+u+"</i>" : n ? "<em>"+n+"</em>" : "")+"</button></div>";
}
function frReqHTML(){
  var h = "<div class=\"pop-card fr-pop\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Anfragen zum Folgen\"><div class=\"pop-head\"><h4>Anfragen zum Folgen</h4><button type=\"button\" class=\"x\" data-act=\"catclose\" aria-label=\"Schließen\">×</button></div>";
  if(!FR.inc.length) return h+"<p class=\"note\">Keine offenen Anfragen.</p></div>";
  h += "<div class=\"ag-grp\">";
  FR.inc.forEach(function(r){ h += "<div class=\"ag-row inv\"><span class=\"mav\">"+esc((r.name||"?")[0].toUpperCase())+"</span><span class=\"fn\"><b>"+esc(atn(r.name))+"</b><small>möchte dir folgen</small></span><span class=\"invb\"><button type=\"button\" class=\"btn s\" data-act=\"folacc\" data-uid=\""+esc(r.uid)+"\">Annehmen</button><button type=\"button\" class=\"btn g s\" data-act=\"folrej\" data-uid=\""+esc(r.uid)+"\">Ablehnen</button></span></div>"; });
  return h+"</div></div>";
}
function openFrPop(kind){ FRPOP = kind; if(kind==="req") frMarkRead(); frPopRender(true); refreshSettings(); }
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
  if(!FR.friends.length) return "<p class=\"note\">Gruppen gibt es für Freunde – Leute, denen du folgst und die dir folgen.</p>";
  var h = "<div class=\"ag-grp fg-grp\">";
  FG.forEach(function(g){ var n = fgMem(g).length;
    h += "<button type=\"button\" class=\"ag-row fg-row\" data-act=\"fgopen\" data-g=\""+esc(g.id)+"\"><span class=\"fg-ic\">"+FGICO+"</span><span class=\"fn\"><b>"+esc(g.n)+"</b><small>"+(n===1 ? "1 Person" : n+" Personen")+"</small></span><em class=\"chev\">›</em></button>"; });
  if(top) return FG.length ? h+"</div>" : "<p class=\"note\">Noch keine Gruppen. Mit + legst du eine an, z. B. Familie oder enger Freundeskreis.</p>";
  h += "<button type=\"button\" class=\"ag-row fg-row\" data-act=\"fgnew\"><span class=\"fg-ic add\">"+FRSADD+"</span><span class=\"fn\"><b>Neue Gruppe</b>"+(FG.length ? "" : "<small>Nur für dich sichtbar – z. B. Familie, enger Freundeskreis</small>")+"</span></button>";
  return h+"</div>";
}
function openFgEd(id, uid0){
  var g = id && fgGet(id), cp = $("catPop"); FGED = {id:g ? g.id : "", n:g ? g.n : "", sel:{}, back:!cp.hidden && !!cp.querySelector(".fr-pop")};   // back: aus der Gruppenliste geöffnet
  (g ? fgMem(g) : uid0 ? [uid0] : []).forEach(function(u){ FGED.sel[u] = 1; });
  frSearchDone("fg"); renderFgEd(true);
  if(!g) setTimeout(function(){ var i = $("fgName"); if(i) i.focus(); }, 60);
}
function fgCancel(){ var cp = $("catPop"); if(!FGED || cp.hidden || !cp.querySelector(".fg-card")) return false; var bk = FGED.back; FGED = null; fgBack(bk); return true; }
function fgBack(bk){ if(bk){ FRPOP = "grp"; frPopRender(true); } else { FRPOP = ""; closeCatPop(); } }
function fgKeep(){ var i = $("fgName"); if(i && FGED) FGED.n = i.value; }
function renderFgEd(first){
  if(!FGED) return; if(!first) fgKeep();   // beim Öffnen nicht den Namen aus dem zuletzt offenen (nur versteckten) Fenster übernehmen
  var us = Object.keys(FGED.sel), n = us.length;
  var h = "<div class=\"pop-card ask-card fg-card\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Gruppe\"><div class=\"pop-head\"><h4>"+(FGED.id ? "Gruppe bearbeiten" : "Neue Gruppe")+"</h4><button type=\"button\" class=\"x\" data-act=\"fgcancel\" aria-label=\"Schließen\">×</button></div>"+
    "<label class=\"fg-name\"><span class=\"fg-ic\">"+FGICO+"</span><input type=\"text\" id=\"fgName\" maxlength=\"40\" value=\""+esc(FGED.n)+"\" placeholder=\"Name, z. B. Familie\" autocomplete=\"off\" enterkeyhint=\"done\" aria-label=\"Name der Gruppe\"></label>"+
    "<div class=\"ask-h\"><span>"+(n ? n+(n===1 ? " Person" : " Personen") : "Noch niemand in der Gruppe")+"</span><span>nur für dich sichtbar</span></div>"+
    (n ? "<div class=\"frs-sel\">"+us.map(function(u){ return "<button type=\"button\" class=\"frs-chip\" data-act=\"fgtog\" data-uid=\""+esc(u)+"\" aria-label=\""+esc(atn(chName(u)))+" entfernen\">"+esc(atn(chName(u)))+"<i aria-hidden=\"true\">×</i></button>"; }).join("")+"</div>" : "")+
    frSearchHTML("fg", FR.friends.filter(function(f){ return f.uid; }).map(function(f){ return {uid:f.uid, name:chName(f.uid), email:f.email}; }), "fgtog", "", FGED.sel, true)+
    "<div class=\"pf-acts fg-acts\">"+(FGED.id ? "<button type=\"button\" class=\"btn g\" data-act=\"fgdel\" data-g=\""+esc(FGED.id)+"\">Löschen</button>" : "")+"<button type=\"button\" class=\"btn\" data-act=\"fgsave\">Fertig</button></div></div>";
  if(first){ var cp = $("catPop"); cp.innerHTML = h; cp.hidden = false; } else catKeep(h);
}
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
  return "<div class=\"dc-dh\">Gruppen für "+esc(atn(chName(uid0)))+"</div>"+FG.map(function(g){ var on = g.m.indexOf(uid0) > -1;
    return "<button type=\"button\" class=\"fg-keep\" data-act=\"fgset\" data-g=\""+esc(g.id)+"\" data-uid=\""+esc(uid0)+"\" role=\"menuitemcheckbox\" aria-checked=\""+on+"\"><span class=\"ai"+(on ? " on" : "")+"\">"+(on ? "✓" : "")+"</span><span>"+esc(g.n)+"</span></button>"; }).join("")+
    "<button type=\"button\" data-act=\"fgnew\" data-uid=\""+esc(uid0)+"\" role=\"menuitem\"><span class=\"ai\">"+FRSADD+"</span><span>Neue Gruppe …</span></button>";
}
function fgSet(gid, uid0){
  var g = fgGet(gid); if(!g) return; var m = g.m.indexOf(uid0) > -1 ? g.m.filter(function(u){ return u!==uid0; }) : g.m.concat([uid0]);
  fgPut({id:g.id, n:g.n, m:m}); var mm = $("jpMenu"); if(mm && mm.getAttribute("data-kind")==="fgfor") mm.innerHTML = fgForHTML(uid0);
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
  var g = fgGet(gid); if(!g || !ASK) return; var ok = {}; FR.friends.forEach(function(f){ if(f.uid) ok[f.uid] = 1; });
  var us = g.m.filter(function(u){ return ok[u]; }), all = us.length && us.every(function(u){ return ASK.sel[u]; });
  us.forEach(function(u){ if(all) delete ASK.sel[u]; else ASK.sel[u] = 1; }); renderAsk();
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
    INVITES = qs.docs.filter(function(d){ var v = d.data()||{}; return !v.deleted && (v.members||[]).indexOf(acct.user.uid) < 0; }).map(function(d){ var v = d.data(); var om = (v.memberEmails||{})[v.owner] || "", rg = "";
      var zl0 = false; try { var tj = JSON.parse(v.json||"{}"); if(tj.start) rg = rangeLabel(tj.start, tj.end); zl0 = !!tj.ziel; } catch(e){}
      return {id:d.id, name:v.name || "Reise", from:om, owner:v.owner, fromName:INVN[v.owner]||"", range:zl0 ? "Ziel" : rg, ziel:zl0, viewer:(v.viewInvites||[]).indexOf(myMail()) > -1}; });
    INVITES.forEach(function(x){ if(x.owner && !(x.owner in INVN)){ INVN[x.owner] = ""; fbDb.collection("profiles").doc(x.owner).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ INVN[x.owner] = pv.name; INVITES.forEach(function(y){ if(y.owner===x.owner) y.fromName = pv.name; }); refreshSettings(); } }, function(){ invUnsub = null; setTimeout(function(){ if(acct.user) invWatch(); }, 15000); }); } });
    invBadge();
    var SK = "rp-invseen-"+acct.user.uid, seen = {}; try { seen = JSON.parse(localStorage.getItem(SK)||"{}"); } catch(e){}
    var neu = INVITES.filter(function(x){ return !seen[x.id]; });
    neu.forEach(function(x){ seen[x.id] = 1; }); lsSet(SK, JSON.stringify(seen));
    neu.forEach(function(x, i){ setTimeout(function(){ var nm = INVN[x.owner]; ntAdd({id:"inv:"+x.id, type:"invite", trip:x.id, text:(nm ? atn(nm) : (x.from||"Jemand"))+(x.ziel ? " teilt das Ziel „"+x.name+"“ mit dir" : " lädt dich zur Reise „"+x.name+"“ ein")+(x.viewer?" (als Beobachter)":"")}); }, 800 + i*5200); });
    refreshSettings();
  }, function(){});
}
function invAccept(id){
  var FV = window.firebase.firestore.FieldValue, u = {members:FV.arrayUnion(acct.user.uid), invites:FV.arrayRemove(myMail())};
  var iv = INVITES.filter(function(x){ return x.id===id; })[0];
  if(iv && iv.viewer){ u.viewers = FV.arrayUnion(acct.user.uid); u.viewInvites = FV.arrayRemove(myMail()); }
  u["memberEmails."+acct.user.uid] = myMail();
  tripRef(id).update(u).then(function(){ toast("Einladung angenommen", false); if(!(iv && iv.ziel)){ S.cur = id; lsSet(KEY, JSON.stringify(S)); } acctPull(); closeSettings(); if(iv && iv.ziel) setTimeout(function(){ openZiele(S.trips[id] ? id : ""); }, 600); }, function(e){ toast("Annehmen fehlgeschlagen: "+(e && e.message), false); });
}
function invDecline(id){ var FV = window.firebase.firestore.FieldValue, iv = INVITES.filter(function(x){ return x.id===id; })[0], u = {invites:FV.arrayRemove(myMail())}; if(iv && iv.viewer) u.viewInvites = FV.arrayRemove(myMail()); tripRef(id).update(u).then(function(){ toast("Einladung abgelehnt", false); }, function(){}); }
var invRole = "member";
function invLocal(mail){ var m = META[S.cur]; if(!m) return; if(m.invites.indexOf(mail)<0) m.invites.push(mail); m.viewInvites = (m.viewInvites||[]).filter(function(x){ return x!==mail; }); if(invRole==="viewer") m.viewInvites.push(mail); }
function invUpd(mail){ var FV = window.firebase.firestore.FieldValue, u = {invites:FV.arrayUnion(mail)}; u.viewInvites = invRole==="viewer" ? FV.arrayUnion(mail) : FV.arrayRemove(mail); return u; }
function roleSeg(cur, act, extra){ return "<span class=\"rseg\">"+[["member","Mitreisende"],["viewer","Beobachter"]].map(function(r){ return "<button type=\"button\" data-act=\""+act+"\" data-v=\""+r[0]+"\""+(extra||"")+" aria-pressed=\""+(cur===r[0])+"\">"+r[1]+"</button>"; }).join("")+"</span>"; }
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
  caches.delete(offCacheName(tid)).then(function(){ try { localStorage.removeItem(offKey(tid)); } catch(e){} offShow(); toast("Offline-Karte gelöscht", false); });
}
function offHTML(){
  if(!window.caches) return "";
  var m = offMeta(S.cur), b = offBox(), P0 = b ? offPlan(b) : null, run = OFF.run && OFF.run.tid===S.cur;
  var tl = m ? [m.nyc ? "New York (eingebaut)" : ""].concat(m.dst || []).filter(Boolean) : [];
  var sub = run ? (OFF.ph==="ÖPNV" ? "Lädt ÖPNV … " : "Lädt Karte … ")+Math.round(OFF.done*100/Math.max(1, OFF.all))+" % ("+OFF.done+" von "+OFF.all+")"
    : m ? "Gespeichert am "+new Date(m.at).toLocaleDateString("de-DE", {day:"numeric", month:"short"})+" · "+m.n+" Kacheln"+(m.mb ? " · "+String(m.mb).replace(".", ",")+" MB" : "")+" · bis Zoom "+m.z+
      (tl.length ? " · ÖPNV: "+tl.join(", ") : m.dst ? "" : " · ÖPNV noch nicht geladen")+(m.terr ? " · ÖPNV unvollständig" : "")
    : P0 ? "Karte und ÖPNV des Reisegebiets ohne Netz nutzen · ca. "+P0.n+" Kacheln (~"+Math.max(1, Math.round(P0.n*0.05))+" MB)" : "Erst Orte mit Adresse anlegen";
  var btn = run ? "<button type=\"button\" class=\"btn g s\" data-act=\"offstop\">Abbrechen</button>"
    : (P0 ? "<button type=\"button\" class=\"btn s"+(m ? " g" : "")+"\" data-act=\"offload\">"+(m ? "Aktualisieren" : "Laden")+"</button>" : "")+(m ? "<button type=\"button\" class=\"btn g s\" data-act=\"offdel\">Löschen</button>" : "");
  return "<div class=\"sec offm\" id=\"offBox\"><h4>Offline verfügbar</h4><div class=\"offrow\"><p class=\"note\">"+esc(sub)+"</p><div class=\"offacts\">"+btn+"</div></div>"+
    "<p class=\"note offna\">Ohne Netz gehen Plan, GPS-Standort, Fotospots und Fotos weiter; Fotos werden hochgeladen, sobald wieder Internet da ist. Laden im Hintergrund bei geschlossener App ist noch nicht verfügbar (erst in der iPhone-App).</p></div>";
}
function offShow(){ var el = $("offBox"); if(el) el.outerHTML = offHTML(); }
function shareBlock(){
  var id = S.cur, m = META[id];
  var h = "<div class=\"sec share\"><h4>Mitreisende &amp; Beobachter</h4>";
  if(!acct.user){ return h+"<p class=\"note\">Melde dich an, um Reisen zu teilen.</p></div>"; }
  if(!m){ return h+"<p class=\"note\">Die Reise wird gerade ins Konto übertragen. Gleich kannst du andere einladen.</p></div>"; }
  var own = m.owner===acct.user.uid, viewer = isViewerOf(id), vw = m.viewers||[], vi = m.viewInvites||[];
  var nameOf = function(uid0){ var f = FR.friends.filter(function(x){ return x.uid===uid0; })[0]; if(f && f.name) return atn(f.name); if(INVN[uid0]) return atn(INVN[uid0]);
    if(uid0 && !(uid0 in INVN) && fbDb){ INVN[uid0] = ""; fbDb.collection("profiles").doc(uid0).get().then(function(d){ var pv = d.exists && d.data(); if(pv && pv.name){ INVN[uid0] = pv.name; if(tab==="trip") renderSheet(); } }, function(){}); }
    return (m.memberEmails||{})[uid0] || "Unbekannt"; };
  if(viewer) h += "<p class=\"note rolenote\">Du bist <b>Beobachter</b>: Du siehst Plan, Tagebuch und Fotos und kannst kommentieren, aber nichts ändern.</p>";
  var lst = "<ul class=\"mlist\">"+(m.members||[]).map(function(uid0){ var nm = nameOf(uid0), me0 = uid0===acct.user.uid, isO = uid0===m.owner, isV = vw.indexOf(uid0) > -1;
    return "<li><span class=\"mav\">"+esc((nm.replace("@","")[0]||"?").toUpperCase())+"</span><span class=\"mn\">"+esc(nm)+(me0?" <small>(du)</small>":"")+"<small class=\"role\">"+(isO?"Besitzer":isV?"Beobachter":"Mitreisende/r")+"</small>"+
      (own && !me0 ? roleSeg(isV?"viewer":"member", "mrole", " data-uid=\""+uid0+"\"") : "")+"</span>"+
      (own && !me0 ? "<button type=\"button\" class=\"btn g s\" data-act=\"mremove\" data-uid=\""+uid0+"\">Entfernen</button>" : "")+"</li>"; }).join("")+
    (m.invites||[]).map(function(em){ var f = FR.friends.filter(function(x){ return x.email===em; })[0];
      return "<li class=\"inv\"><span class=\"mav\">"+ic("mail", "ii")+"</span><span class=\"mn\">"+esc(f ? atn(f.name) : em)+"<small class=\"role\">eingeladen als "+(vi.indexOf(em)>-1?"Beobachter":"Mitreisende/r")+"</small></span>"+(viewer?"":"<button type=\"button\" class=\"btn g s\" data-act=\"minvdel\" data-mail=\""+esc(em)+"\">Zurückziehen</button>")+"</li>"; }).join("")+"</ul>";
  if(!viewer){
    h += "<div class=\"ag-lbl invlbl\">Einladen als</div>"+roleSeg(invRole, "invrole")+
      "<p class=\"note\">"+(invRole==="viewer" ? "Beobachter sehen alles und können kommentieren, aber nichts ändern." : "Mitreisende planen mit: Stopps, Wunschliste, Tagebuch, Fotos und Kommentare.")+"</p>";
    var cand = FR.friends.filter(function(f){ return f.email && (m.members||[]).indexOf(f.uid)<0 && (m.invites||[]).indexOf(f.email)<0; });
    if(FR.friends.length) h += "<div class=\"ag-grp ls-list frs-wrap\">"+frsPopBtn("Freunde einladen", "invtrippop", "")+"</div>";
    h += "<form class=\"gnew\" id=\"invForm\"><input type=\"email\" id=\"invMail\" inputmode=\"email\" placeholder=\"oder E-Mail der Person\" autocomplete=\"off\"><button type=\"submit\" class=\"btn s\">Einladen</button></form>";
    h += "<p class=\"note\">Es wird keine E-Mail verschickt: Die Einladung erscheint in der App bei den Mitteilungen und oben im Profil.</p>";
  }
  if(own && !viewer) h += vlBlock(id, m);
  // Einladen steht oben, die Personen darunter
  h += (viewer ? "" : "<div class=\"ag-lbl invlbl\">Dabei</div>")+lst;
  if(!own) h += "<div class=\"row\"><button type=\"button\" class=\"btn g s warn\" data-act=\"mleave\">Reise verlassen</button></div>";
  return h+"</div>";
}

