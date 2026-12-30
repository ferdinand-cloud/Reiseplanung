/* ---------- Fotos zur Einmalansicht (Ferdinand 25.12.2026, wie WhatsApp „Einmal ansehen“) ----------
   Senden und Öffnen nur in der iPhone-App: Dort liegt das Foto nur im Arbeitsspeicher, in einer Fläche, die iOS bei Bildschirmfotos
   und -aufnahmen schwarz lässt. Ein Browser kann Bildschirmfotos nicht verhindern – die Web-App lädt das Foto deshalb NIE
   (WhatsApp Web hatte genau dort 2024 die Lücke). Sie zeigt nur die Blase mit der „1“ und den Zustand; Antippen → Hinweis.
   Datenmodell: Nachricht {from, at, eo:{id,w,h,st}, ev:{uid: Zeitpunkt}}, Datei chats/{chat}/eo/{id} (docs/DATENMODELL.md › Chat). */
var CHEO_TXT = "Foto · Einmalansicht";
/* Zustand aus meiner Sicht: "auf" (Empfänger, ungeöffnet), "zu" (Empfänger, geöffnet), "ges" (Absender, niemand), "alle", "teil" (Gruppe) */
function chEoState(m){ var me = acct.user && acct.user.uid, ev = m.ev || {}, c = CH.byId[chOpen] || {};
  if(m.from!==me) return {k: ev[me] ? "zu" : "auf"};
  var andere = (c.members || String(chOpen || "").split("_")).filter(function(u){ return u && u!==m.from; }), n = andere.filter(function(u){ return ev[u]; }).length;
  if(!andere.length) return {k: Object.keys(ev).length ? "alle" : "ges"};
  return n===0 ? {k:"ges"} : n >= andere.length ? {k:"alle"} : {k:"teil", n:n, of:andere.length}; }
function chEoLbl(s){ return s.k==="zu" || s.k==="alle" ? "Geöffnet" : s.k==="teil" ? "Von "+s.n+" von "+s.of+" geöffnet" : "Foto"; }
function chEoCard(m, tm){ var s = chEoState(m), vorbei = s.k==="zu" || s.k==="alle";
  return "<button type=\"button\" class=\"ch-eo"+(vorbei ? " vorbei" : "")+(s.k==="auf" ? " auf" : "")+"\" data-act=\"cheo\" data-k=\""+esc(m.id)+"\" aria-label=\"Foto zur Einmalansicht, "+esc(chEoLbl(s))+"\">"+
    "<span class=\"ch-eo1\">1</span><span class=\"ch-eot\">"+esc(chEoLbl(s))+"</span>"+(tm || "")+"</button>"; }
function chEoTap(id){ var m = chMsgById(id), me = acct.user && acct.user.uid; if(!m || !m.eo) return;
  if(m.from===me){ toast("Dein Foto zur Einmalansicht kannst du selbst nicht öffnen", false); return; }
  if((m.ev || {})[me]){ toast("Dieses Foto wurde schon geöffnet", false); return; }
  toast("Fotos zur Einmalansicht lassen sich nur in der iPhone-App öffnen", false, "Dort sind Bildschirmfotos gesperrt"); }
