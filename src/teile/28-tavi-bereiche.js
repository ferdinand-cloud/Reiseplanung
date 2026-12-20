/* ---------- Tavi in den Bereichen (Paket A2/A3, Mischform E „Knopf mit Hinweis“, Ferdinand 11.12.2026) ----------
   Entwurf: Projektdateien ki-einbindung/E-knopf-mit-hinweis.png. Nur Oberfläche – die KI ist noch nicht angebunden.
   - Tavi-Knopf im Kopf von Reiseseite, Zielseite (Gemerkt), Ortskarte, Gruppen-/Reisechat, fremdem Profil und „Tipps“ zur Ankündigung.
     Antippen → KI-Chat mit Kontext (Kopfzeile „Zu deiner Reise …“, passende Vorschläge mit Musterantworten, als Beispiel gekennzeichnet).
   - Anlass (leerer Tag, Reise gerade vorbei → Rückblick, viele gemerkte Orte → Reise, viele Tipps → bündeln): eine Glas-Sprechblase hängt
     etwa 6 s am Knopf (höchstens einmal am Tag je Anlass), danach bleibt ein Punkt am Knopf, bis man den Vorschlag angesehen hat. × schließt nur jetzt (Ferdinand 11.12.).
     Sprechblase antippen → Vorschlagsblatt zum Abhaken (Bereich von unten), Hauptaktion zeigt „Kommt bald“, „Mit Tavi anpassen“ → Chat.
   - Die Sprechblase schwebt über dem Inhalt (eigene Ebene im body), nichts verschiebt sich. Scrollen, Tipp daneben oder × schließt sie sofort.
   Neue Stelle: tvKn(k, v) in den Kopf setzen, Kontext in tvCtx, Anlass (falls einer) in tvAnlass. Test „Tavi in den Bereichen …“. */
var TV_ANL = {gem:10, tips:5, rueck:14};   // Schwellen: gemerkte Orte zum Ziel, Tipps zur Ankündigung, Tage nach Reiseende
var TV_HINT_MS = 6000, TV_KEY = "rp-tavi";
var TV_ST = (function(){ try { var o = JSON.parse(localStorage.getItem(TV_KEY) || "{}"); return o && typeof o==="object" ? o : {}; } catch(e){ return {}; } })();
function tvSave(){ try { localStorage.setItem(TV_KEY, JSON.stringify(TV_ST)); } catch(e){} }
function tvS(key){ return TV_ST[key] || (TV_ST[key] = {}); }
function tvQ(q){ return [q, aiExFor(q)]; }   // Vorschlag aus dem allgemeinen KI-Chat (Musterantwort dort)
// Anlass je Stelle oder null: {key, sm, b, title, intro, rows:[[t, s]], go, note}
function tvAnlass(k, v){ try {
  var tk = todayKey();
  if(k==="reise"){ var t = S.trips[v]; if(!t || t.ziel || t.nach || t.arch || isViewerOf(v)) return null;
    var st = tripStatus(t);
    if(st==="done"){ if(!t.end || !t.start || t.start > tk || t.end < addD(tk, -TV_ANL.rueck)) return null;
      return {key:"rueck:"+v, sm:"„"+(t.name||"Reise")+"“ ist vorbei", b:"Rückblick-Entwurf erstellen?", title:"Rückblick-Entwurf", intro:"Aus deinen Fotos und Orten:",
        rows:[["Highlight", "Sonnenuntergang am Strand, 14 Fotos"], ["Lieblingsort", "Kleines Café am Markt, zweimal besucht"], ["Text-Entwurf", "„Vier Tage voller Sonne, viel zu Fuß, wenig Regen.“"]],
        go:"Entwurf bearbeiten", note:"Der Text ist ein Entwurf. Du kannst alles ändern."}; }
    if(st==="opt" || typeof rspDays!=="function") return null;
    var DS = rspDays(t), pl = function(d){ return ((t.order||{})[d.key]||[]).some(function(p){ return t.places && t.places[p] && t.places[p].k!=="hotel"; }); };
    var d = DS.filter(function(x){ return x.key >= tk && !pl(x); })[0]; if(!d) return null;
    return {key:"leer:"+v+":"+d.key, sm:"Tag "+d.n+" ist noch leer", b:"Plan vorschlagen?", title:"Vorschlag für Tag "+d.n, intro:"Ein ruhiger Tag in der Altstadt:",
      rows:[["Vormittag", "Altstadt zu Fuß, Kaffee am Markt"], ["Mittag", "Markthalle, von Jonas empfohlen"], ["Abend", "Aussichtspunkt zum Sonnenuntergang, Hannahs „Must Have“"]],
      go:"In Tag "+d.n+" übernehmen", note:"Du entscheidest, was in den Plan kommt."}; }
  if(k==="ziel"){ var z = S.trips[v]; if(!z || !z.ziel || typeof zOpenPl!=="function") return null; var n = zOpenPl(v).length; if(n < TV_ANL.gem) return null;
    if(zTripsIn(v).some(function(id){ var x = S.trips[id]; return x && (!x.end || x.end >= tk); })) return null;   // schon eine Reise dorthin geplant
    return {key:"gem:"+v, sm:n+" Orte in "+(z.name||"diesem Ziel")+" gemerkt", b:"Reise daraus machen?", title:"Reise aus Gemerktem",
      intro:"Wie lange und wie voll sollen die Tage sein? Für 3 entspannte Tage passen 12 von 30 Orten, zum Beispiel:",
      rows:[["Café am Markt", "von Hannah empfohlen"], ["Aussichtspunkt", "nah an deiner Unterkunft"], ["Altstadt-Viertel", "liegt auf dem Weg nach dem Museum"]],
      go:"Reise-Entwurf ansehen", note:"Der Rest bleibt in Gemerkt."}; }
  if(k==="tips"){ if(typeof anTipsOf!=="function" || !anGet(v)) return null; var L = anTipsOf(v).filter(function(x){ return x.st!=="h"; }); if(L.length < TV_ANL.tips) return null;
    var m = {}, nm; L.forEach(function(x){ m[x.from||"?"] = 1; }); nm = Object.keys(m).length;
    return {key:"tips:"+v, sm:L.length+" Tipps von "+nm+(nm===1 ? " Person" : " Personen"), b:"Tipps bündeln?", title:"Tipps gebündelt", intro:"Kurz gefasst:",
      rows:[["3 × genannt", "Bäckerei am Hafen (Hannah, Mira, Tom)"], ["Essen", "Markthalle vor 12 Uhr, kleines Lokal nur mit Reservierung"], ["Geheimtipp", "Kiosk am Aussichtspunkt, von Jonas"]],
      go:"6 Orte merken", note:"Soll ich die meistgenannten Orte merken?"}; }
  } catch(e){} return null; }
// Kontext für den Chat: Kopfzeile, wobei Tavi hier hilft, Vorschläge [Frage, Musterantwort]
function tvCtx(k, v){ var c = {k:k, v:v, sub:"KI-Assistent", what:"allem rund ums Reisen", sugg:AI_SUGG_L[aiLage()], extra:""};
  if(k==="reise"){ var t = S.trips[v] || {}, done = tripStatus(t)==="done"; c.sub = "Zu deiner Reise "+(t.name||""); c.what = "deiner Reise „"+esc(t.name||"Reise")+"“";
    c.sugg = done ? [tvQ("Erstell mir einen Rückblick meiner letzten Reise"),
      ["Welche Orte haben mir am besten gefallen?", aiEx("Nach deinen Bewertungen und Fotos:", ["<b>Café am Markt</b> – „Must Have“, zweimal besucht", "<b>Aussichtspunkt</b> – 14 Fotos, „Outstanding“", "<b>Markthalle</b> – „Very Good“"])],
      ["Was empfehle ich Freunden von dieser Reise?", aiEx("Ein Entwurf für deine Empfehlung:", ["<b>Unbedingt</b>: Sonnenuntergang am Aussichtspunkt", "<b>Essen</b>: Markthalle vor 12 Uhr", "<b>Lieber nicht</b>: Hafenrundfahrt am Wochenende, sehr voll"], "Du entscheidest, was du teilst.")]]
      : [tvQ("Schlag mir einen Tagesplan vor"), tvQ("Wer von meinen Freunden war schon dort?"), tvQ("Füll meine Platzhalter mit Tipps von Freunden")]; }
  else if(k==="ziel"){ var z = S.trips[v] || {}; c.sub = "Zu deinem Ziel "+(z.name||""); c.what = "deinen gemerkten Orten in „"+esc(z.name||"Ziel")+"“";
    c.sugg = [tvQ("Mach aus meinen gemerkten Orten eine Reise"),
      ["Welche gemerkten Orte liegen nah beieinander?", aiEx("Drei Gruppen, jeweils zu Fuß erreichbar:", ["<b>Altstadt</b>: 6 Orte, zusammen etwa 2 km", "<b>Am Hafen</b>: 4 Orte", "<b>Westlich vom Park</b>: 3 Orte"], "Daraus lassen sich gut drei halbe Tage machen.")],
      tvQ("Wer von meinen Freunden war schon dort?")]; }
  else if(k==="ort"){ var p = typeof P==="function" ? P(v) : null, pn = p && p.n || "diesem Ort"; c.sub = "Zu „"+pn+"“"; c.what = "„"+esc(pn)+"“";
    c.sugg = [["Was sagen Freunde dazu?", aiEx("Zwei deiner Freunde waren schon hier:", ["<b>Hannah</b> (Mai 2025): „Must Have“ – „Zum Sonnenuntergang kommen“", "<b>Jonas</b> (Okt. 2024): „Morgens fast leer, Kaffee am Kiosk“"])],
      ["Passt das in meine Reise?", aiEx("Gut möglich:", ["<b>Tag 3</b> ist noch frei und liegt in der Nähe", "<b>Zu Fuß</b> etwa 12 Min. von deiner Unterkunft", "<b>Beste Zeit</b>: abends"])],
      ["Was liegt in der Nähe?", aiEx("In der Nähe, von Freunden bewertet:", ["<b>Kleines Café</b> – 200 m, Hannah: „Very Good“", "<b>Buchladen</b> – 450 m, Jonas: „Nice“"])]]; }
  else if(k==="chat"){ var g = (CH.byId||{})[v], gn = g && chIsGrp(v) ? chGrpName(g) : v && chPartner(v) ? chName(chPartner(v)) : g ? chGrpName(g) : "Chat"; c.sub = "Zu „"+gn+"“, nur für dich"; c.what = "diesem Chat";
    c.extra = "Ich fasse nur zusammen, wenn du mich fragst, und nur für dich. Die anderen sehen davon nichts.";
    c.sugg = [["Was habe ich verpasst?", aiEx("Seit gestern Abend, 42 Nachrichten:", ["<b>Beschlossen</b>: Abflug Freitag 7:40, Treffen um 6:00 am Gate", "<b>Offen</b>: Hannah fragt, wer nach Sintra mitkommt", "<b>Idee</b>: Jonas schlägt einen Fado-Abend vor"], "Nur du siehst diese Zusammenfassung.")],
      ["Was ist noch offen?", aiEx("Noch nicht geklärt:", ["Wer bucht die Bootstour?", "Restaurant für Samstag – zwei Vorschläge, keine Mehrheit", "Hannah fragt nach einer SIM-Karte"])],
      ["Wann treffen wir uns?", aiEx("Zuletzt im Chat vereinbart:", ["<b>Freitag 6:00</b> am Gate", "<b>Samstag 9:30</b> am Hotel"])]]; }
  else if(k==="pfo"){ var nm = typeof chName==="function" ? chName(v) : "", cr = typeof pfoCreator==="function" && PFO && PFO.uid===v && pfoCreator(); c.sub = "Zu "+(nm||"diesem Profil"); c.what = "den Reisen und Tipps von "+esc(nm||"dieser Person");
    c.sugg = cr ? [["Mach aus den Tipps eine Liste", aiEx("Liste „Lissabon von Anna“ mit 9 Orten:", ["<b>4 × Essen und Trinken</b>: Bäckerei am Hafen, kleines Lokal in der Altstadt …", "<b>3 × Aussicht</b>: zwei Aussichtspunkte, ein Dachcafé", "<b>2 × Viertel</b>"], "3 davon hast du schon gemerkt.")],
        ["Was davon passt zu meiner Reise?", aiEx("Zu deiner nächsten Reise passen:", ["<b>5 Tipps</b> liegen in deinem Reiseziel", "<b>2</b> davon nah an deiner Unterkunft"])],
        ["Welche Tipps gibt es fürs Essen?", aiEx("Essen und Trinken aus den Tipps:", ["<b>Bäckerei am Hafen</b> – „Must Have“", "<b>Markthalle</b> – „Very Good“", "<b>Kleines Lokal</b> – „Nice“"])]]
      : [["Wo war "+(nm||"sie")+" schon überall?", aiEx("Bisher freigegeben:", ["<b>9 Reisen</b> in 6 Ländern", "<b>Zuletzt</b>: Kopenhagen, Okt. 2025", "<b>Am häufigsten</b>: Portugal"])],
        ["Was hat "+(nm||"sie")+" am besten bewertet?", aiEx("Mit „Outstanding“ und „Must Have“:", ["<b>Aussichtspunkt</b> in Lissabon", "<b>Rösterei</b> in Kopenhagen", "<b>Strandbar</b> an der Algarve"])],
        ["Welche Tipps passen zu meiner Reise?", aiEx("Zu deiner nächsten Reise passen:", ["<b>3 Orte</b>, die du noch nicht gemerkt hast", "<b>1 Café</b> nah an deiner Unterkunft"])]]; }
  else if(k==="tips"){ var x = typeof anGet==="function" && anGet(v) || {}; c.sub = "Zu deiner Ankündigung "+(x.z||""); c.what = "den Tipps zu deiner Ankündigung";
    c.sugg = [tvQ("Fass die Tipps zu meiner Ankündigung zusammen"),
      ["Welche Tipps nennen mehrere?", aiEx("Mehrfach genannt:", ["<b>Bäckerei am Hafen</b> – 3 ×", "<b>Markthalle</b> – 2 ×"])],
      ["Merk mir die besten Tipps", aiEx("Ich würde diese 6 Orte merken:", ["<b>3</b> mehrfach genannt", "<b>2</b> mit „Must Have“", "<b>1</b> Geheimtipp von Jonas"], "Du bestätigst, bevor etwas gemerkt wird.")]]; }
  c.an = tvAnlass(k, v); return c; }
function tvWelcome(c){ var an = c.an;
  return "<p>Hallo, ich bin Tavi! Bald helfe ich dir hier bei "+c.what+", zum Beispiel:</p><ul>"+c.sugg.map(function(x){ return "<li>„"+esc(x[0])+"“</li>"; }).join("")+"</ul>"+
    (c.extra ? "<p>"+c.extra+"</p>" : "")+
    (an ? "<p>Mir ist aufgefallen: "+esc(an.sm)+". Ich habe dazu einen Vorschlag vorbereitet.</p><button type=\"button\" class=\"tv-card\" data-ai=\"tvsheet\">"+TAVI_IMG+"<span><b>"+esc(an.title)+"</b><small>Öffnet den Vorschlag zum Abhaken</small></span>"+ic("chev")+"</button>" : "")+
    "<p class=\"ai-na\">In der aktuellen Version bin ich noch nicht verfügbar. Tipp auf einen Vorschlag, um ein Beispiel zu sehen.</p>"; }
// Knopf im Kopf einer Stelle (Klasse wie die runden Kopfknöpfe dort)
function tvKn(k, v, cls){ var an = tvAnlass(k, v), s = an ? tvS(an.key) : null, dot = !!(an && !s.s), hint = dot && s.d!==todayKey();
  if(hint) tvHintLater();
  return "<button type=\"button\" class=\""+(cls||"chi-x")+" tavi-kn\" data-act=\"tavikn\" data-k=\""+k+"\" data-v=\""+esc(String(v||""))+"\" aria-label=\""+(dot ? "Tavi fragen – "+esc(an.sm) : "Tavi fragen")+"\" title=\"Tavi\""+(hint ? " data-hint=\"1\"" : "")+">"+TAVI_IMG+(dot ? "<i class=\"tavi-dot\" aria-hidden=\"true\"></i>" : "")+"</button>"; }
/* Sprechblase am Knopf */
var tvHT = null, tvHB = null;
function tvHintLater(){ clearTimeout(tvHT); tvHT = setTimeout(tvHintRun, 750); }   // nach dem Einfahren der Seite (0,5 s) – Knopf steht dann still
function tvBlocked(){ return [$("aiPop"), $("taviPop"), $("cfPop")].some(function(e){ return e && !e.hidden; }); }
function tvHintRun(){ if(tvHB || tvBlocked()) return;
  var kn = [].filter.call(document.querySelectorAll(".tavi-kn[data-hint]"), function(b){ var r = b.getBoundingClientRect(); if(r.width < 10 || r.top < 0 || r.bottom > innerHeight || r.left < 0 || r.right > innerWidth) return false;
    var hit = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2); return !!(hit && b.contains(hit)); })[0];
  if(!kn) return; var k = kn.getAttribute("data-k"), v = kn.getAttribute("data-v"), an = tvAnlass(k, v); if(!an) return;
  var s = tvS(an.key); if(s.s || s.d===todayKey()) return; s.d = todayKey(); tvSave();
  [].forEach.call(document.querySelectorAll(".tavi-kn[data-hint]"), function(b){ b.removeAttribute("data-hint"); });
  var r = kn.getBoundingClientRect(), el = document.createElement("div"); el.className = "tavi-hint"; el.setAttribute("role", "status");
  el.innerHTML = "<button type=\"button\" class=\"tvh-go\" data-act=\"tavihint\" data-k=\""+esc(k)+"\" data-v=\""+esc(v)+"\"><small>"+esc(an.sm)+"</small><b>"+esc(an.b)+"</b></button>"+
    "<button type=\"button\" class=\"tvh-x\" data-act=\"tavihx\" data-k=\""+esc(k)+"\" data-v=\""+esc(v)+"\" aria-label=\"Hinweis schließen\">"+ic("close")+"</button>";
  el.style.top = Math.round(r.bottom + 8)+"px"; el.style.right = Math.max(8, Math.round(innerWidth - r.right - 2))+"px"; el.style.setProperty("--tvax", Math.round(r.width/2 - 7 + 2)+"px");
  document.body.appendChild(el); tvHB = {el:el, kn:kn, y:r.top, x:r.left};
  if(!reduceMotion && el.animate) el.animate([{transform:"scale(.6)", opacity:0}, {transform:"scale(1)", opacity:1}], {duration:300, easing:"cubic-bezier(.34,1.3,.64,1)"});   // wächst aus dem Knopf (Block 4 Nr. 1, Feder)
  tvHB.t = setTimeout(tvHintClose, TV_HINT_MS);
  tvHB.iv = setInterval(function(){ if(!tvHB) return;
    if(!tvHB.kn.isConnected){ var n = [].filter.call(document.querySelectorAll(".tavi-kn"), function(b){ return b.getAttribute("data-k")===k && b.getAttribute("data-v")===v; })[0]; if(n) tvHB.kn = n; }   // Seite neu gezeichnet: neuer Knopf an derselben Stelle
    var q = tvHB.kn.isConnected && tvHB.kn.getBoundingClientRect(); if(!q || q.width < 10 || Math.abs(q.top - tvHB.y) > 3 || Math.abs(q.left - tvHB.x) > 3 || tvBlocked()) tvHintClose(); }, 200); }
function tvHintClose(){ var h = tvHB; if(!h) return; tvHB = null; clearTimeout(h.t); clearInterval(h.iv); if(h.el.parentNode) h.el.remove(); }   // Schließen sofort, ohne Ausblenden (Block 1 Nr. 4)
document.addEventListener("pointerdown", function(e){ if(tvHB && !tvHB.el.contains(e.target)) tvHintClose(); }, true);
document.addEventListener("scroll", function(){ if(tvHB) tvHintClose(); }, true);
/* Vorschlagsblatt zum Abhaken (Bereich von unten, Regel v789: .pop-card mit .pop-head) */
var TVSH = null;
function tvSheet(k, v){ var an = tvAnlass(k, v); if(!an) return; tvHintClose();
  tvDone(k, v);
  TVSH = {k:k, v:v}; var el = buPop("taviPop", tvSheetClose);
  buShow(el, "<div class=\"pop-card tv-sh\" role=\"dialog\" aria-modal=\"true\" aria-label=\""+esc(an.title)+"\">"+buHead(esc(an.title), "data-act=\"tvx\"")+
    "<div class=\"tv-hd\"><span class=\"ai-av\">"+TAVI_IMG+"</span><div><span class=\"ai-ex\">Beispiel</span><p>"+esc(an.intro)+"</p></div></div>"+
    "<div class=\"tv-list\">"+an.rows.map(function(r){ return "<button type=\"button\" class=\"tv-row\" data-act=\"tvchk\" aria-pressed=\"true\"><i class=\"tv-ck\" aria-hidden=\"true\">"+ic("ok")+"</i><span><b>"+esc(r[0])+"</b><small>"+esc(r[1])+"</small></span></button>"; }).join("")+"</div>"+
    "<p class=\"tv-note\">"+esc(an.note)+"</p><p class=\"ai-na tv-na\">So könnte es aussehen. Tavi kommt bald.</p>"+
    "<div class=\"pop-foot\"><button type=\"button\" class=\"pf-go\" data-act=\"tvgo\">"+esc(an.go)+"<em class=\"tv-soon\">Kommt bald</em></button><button type=\"button\" class=\"pf-alt tv-alt\" data-act=\"tvchat\">Mit Tavi anpassen</button></div></div>"); }
// Anlass erledigt (Vorschlag angesehen): keine Sprechblase und kein Punkt mehr für diesen Anlass
function tvDone(k, v){ var an = tvAnlass(k, v); if(!an) return; tvS(an.key).s = 1; tvSave();
  [].forEach.call(document.querySelectorAll(".tavi-kn"), function(b){ if(b.getAttribute("data-k")!==k || b.getAttribute("data-v")!==String(v)) return; var d = b.querySelector(".tavi-dot"); if(d) d.remove(); b.removeAttribute("data-hint"); b.setAttribute("aria-label", "Tavi fragen"); }); }
function tvSheetClose(){ var el = $("taviPop"); TVSH = null; if(el){ el.hidden = true; el.innerHTML = ""; } }
function tvAct(a, t){
  if(a==="tavikn"){ tvHintClose(); openAiChat(tvCtx(t.getAttribute("data-k"), t.getAttribute("data-v"))); return; }
  if(a==="tavihint"){ var k = t.getAttribute("data-k"), v = t.getAttribute("data-v"); tvHintClose(); tvSheet(k, v); return; }
  if(a==="tavihx"){ tvHintClose(); return; }   // × = nur jetzt schließen (Ferdinand 11.12.): Punkt bleibt, am nächsten Tag kommt die Sprechblase wieder
  if(a==="tvx"){ tvSheetClose(); return; }
  if(a==="tvchk"){ var on = t.getAttribute("aria-pressed")!=="true"; t.setAttribute("aria-pressed", String(on)); return; }
  if(a==="tvgo"){ tShow({msg:"Kommt bald", sub:"Tavi kann das in dieser Version noch nicht übernehmen.", btn:"", ms:3500}); return; }
  if(a==="tvchat"){ var c = TVSH; tvSheetClose(); if(c) openAiChat(tvCtx(c.k, c.v)); return; }
}
