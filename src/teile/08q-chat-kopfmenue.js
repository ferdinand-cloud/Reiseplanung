/* ---------- Chatkopf wie WhatsApp mit ⋯-Menü (Ferdinand 20.12.2026, IMG_3549/IMG_3552, Entwurf C1) ----------
   Kopf: ‹ als Glaskreis, Profilbild + Name (+ „zuletzt online“) in EINER Glaskapsel, rechts runder ⋯-Knopf statt Video/Anruf.
   Aller Text liegt im Glas, darum darf die Kante darunter weich sein (Apple HIG „Scroll edge effects“: hart nur für Text außerhalb von Glas).
   Menü am ⋯: oben drei Kreise Suchen · Stumm · Profil (Gruppe: Info), darunter „Reise“: Zu Reise hinzufügen, Tavi fragen; dann Zu Favoriten,
   Nachrichten auswählen. Wächst aus dem Knopf (#jpMenu, BEWEGUNG Block 4 Nr. 1/9). */
IC.selc = "<circle cx=\"10\" cy=\"10\" r=\"7.25\"/><path d=\"m6.9 10.2 2.2 2.2 4-4.3\"/>";
var CHKMORE = "<button type=\"button\" class=\"ch-more\" data-act=\"chkmenu\" aria-label=\"Weitere Optionen\" aria-haspopup=\"menu\">"+
  "<svg viewBox=\"0 0 20 20\" fill=\"currentColor\" aria-hidden=\"true\"><circle cx=\"4.6\" cy=\"10\" r=\"1.55\"/><circle cx=\"10\" cy=\"10\" r=\"1.55\"/><circle cx=\"15.4\" cy=\"10\" r=\"1.55\"/></svg></button>";
function chkMenuHTML(){ var cid = chOpen, c = CH.byId[cid] || {id:cid, members:[]}, grp = chIsGrp(cid), mu = chMuted(c), fav = chFav(c);
  var cir = function(icn, label, act, on){ return "<button type=\"button\" class=\"chk-c"+(on ? " on" : "")+"\" role=\"menuitem\" data-act=\""+act+"\"><span>"+ic(icn)+"</span>"+esc(label)+"</button>"; };
  var row = function(act, t, sub, icn, extra){ return "<button type=\"button\" class=\"chk-r\" role=\"menuitem\" data-act=\""+act+"\""+(extra||"")+"><span class=\"chk-t\"><b>"+esc(t)+"</b>"+(sub ? "<small>"+esc(sub)+"</small>" : "")+"</span><i>"+icn+"</i></button>"; };
  var add = !c.trip;   // Reisechat: alle Mitreisenden sind schon dabei; ohne eigene Reise zeigt der Bereich einen Hinweis
  return "<div class=\"chk-cs\">"+cir("search", "Suchen", "chksearch")+cir(mu ? "mute" : "bell", "Stumm", "chkmute", mu)+(grp ? cir("info", "Info", "chkinfo") : cir("user", "Profil", "chkprof"))+"</div>"+
    "<div class=\"chk-h\">Reise</div>"+
    (add ? row("chkadd", "Zu Reise hinzufügen", grp ? "Alle hier als Mitreisende oder Beobachter" : "als Mitreisende oder Beobachter", ic("useradd")) : "")+
    row("tavikn", "Tavi fragen", grp ? "Was habe ich verpasst?" : "Ideen für eure nächste Reise", TAVI_IMG, " data-k=\"chat\" data-v=\""+esc(cid)+"\"")+
    "<div class=\"chk-sep\" role=\"separator\"></div>"+
    row("chkfav", fav ? "Aus Favoriten entfernen" : "Zu Favoriten", "", fav ? icf("star") : ic("star"))+
    row("chksel", "Nachrichten auswählen", "", ic("selc")); }
function chkMenu(btn){ if(!chOpen || chNewOn) return; var was = $("jpMenu"), same = was && was.getAttribute("data-kind")==="chkm";
  jpPopover(chOpen, btn, chkMenuHTML(), "chkm"); if(same) return;
  var m = $("jpMenu"); if(m) m.setAttribute("aria-label", "Optionen für diesen Chat"); }
function chkAct(a){ var cid = chOpen; if(!cid) return; var c = CH.byId[cid];
  if(a==="chksearch"){ chsStart(); return; }
  if(a==="chkmute"){ chMuteSet(c, null, function(){}); toast(chMuted(c) ? "Stumm geschaltet" : "Ton wieder an", false); return; }
  if(a==="chkprof"){ pfoOpen(chPartner(cid)); return; }
  if(a==="chkinfo"){ chiOpen(); return; }
  if(a==="chkfav"){ chFavSet(cid, !chFav(c || {})); return; }
  if(a==="chksel"){ chSelStart(null, "alle"); return; }
  if(a==="chkadd"){ chkAddOpen(); return; } }
/* „Zu Reise hinzufügen“: Bereich von unten mit den eigenen Reisen; Tipp → bekannter Bereich „Reise teilen“ (cxTripAsk) mit vorgewählter Einladung
   (Mitreisende, sonst Beobachter – gesperrte Rollen bleiben grau mit Grund wie dort) */
function chkAddOpen(){ var L = cxTrips(), el = buPop("chkAdd", chkAddClose);
  buShow(el, "<div class=\"pop-card chk-add\" role=\"dialog\" aria-modal=\"true\" aria-label=\"Zu Reise hinzufügen\">"+buHead("Zu Reise hinzufügen", "data-chka=\"x\"")+
    (L.length ? "<div class=\"cp-isl\">"+L.map(function(id){ var t = S.trips[id], cv = cxCoverPh(id);
      return "<button type=\"button\" class=\"cp-pl\" data-chka=\"go\" data-trip=\""+esc(id)+"\">"+(cv ? "<span class=\"cp-pt\"><img data-cvth=\""+esc(cv)+"\" alt=\"\" decoding=\"async\"></span>" : "<span class=\"cp-pt ico\">"+ic("trip")+"</span>")+
        "<span class=\"cp-plt\"><b>"+esc(t.name || "Reise")+"</b><small>"+esc(cxTripSub(t) || "Ohne Datum")+"</small></span><span class=\"chk-chev\">"+ic("chev")+"</span></button>"; }).join("")+"</div>"
      : "<p class=\"note cp-none\">Noch keine Reise, zu der du jemanden hinzufügen kannst.</p>")+"</div>");
  [].forEach.call(el.querySelectorAll("img[data-cvth]"), function(im){ if(typeof cxImg==="function") cxImg(im); });
  el.onclick = function(e){ var b = e.target.closest("[data-chka]"); if(!b) return; var a = b.getAttribute("data-chka");
    if(a==="x"){ chkAddClose(); return; }
    if(a==="go"){ var tid = b.getAttribute("data-trip"); chkAddClose(); cxTripAsk(tid); if(CXT){ CXT.sel = CXT.can[2] ? 2 : CXT.can[1] ? 1 : 0; cxTripDraw(); } } }; }
function chkAddClose(){ var el = $("chkAdd"); if(el){ el.hidden = true; el.innerHTML = ""; el.onclick = null; } }
