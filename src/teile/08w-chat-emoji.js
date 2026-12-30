/* ---------- Einzelne Emojis groß und bewegt (Ferdinand 25.12.2026, „wie bei WhatsApp“) ----------
   Eine Nachricht nur aus 1–3 Emojis (ohne Zitat, Foto, Karte) steht groß und ohne Blase im Verlauf, die Uhrzeit in einer kleinen Kapsel darunter.
   1 am größten, 2 und 3 kleiner, ab 4 oder mit Text bleibt die normale Blase. Die Bewegung läuft einmal, sobald das Emoji zu sehen ist
   (je Öffnen des Chats), und erneut beim Antippen. Nur transform auf dem Emoji des Geräts: nichts wird geladen, geht ohne Netz.
   Gleiche Regeln und Tabellen in der iPhone-App: Kern ChatGrossEmoji.swift */
var CHEMO1 = "(?:\\p{RI}\\p{RI}|[0-9#*]\\uFE0F?\\u20E3|(?:\\p{Emoji_Presentation}|\\p{Emoji}\\uFE0F|\\p{Emoji_Modifier_Base}(?=\\p{Emoji_Modifier}))\\p{Emoji_Modifier}?(?:[\\u{E0020}-\\u{E007F}]+)?(?:\\u200D\\p{Emoji}\\uFE0F?\\p{Emoji_Modifier}?)*)",
  CHEMOG = null, CHEMOA = null;
try { CHEMOG = new RegExp(CHEMO1, "gu"); CHEMOA = new RegExp("^(?:"+CHEMO1+"\\s*){1,3}$", "u"); } catch(e){}   // sehr alter Browser: normale Blase
function chEmoList(t){ t = String(t || "").trim(); if(!t || t.length > 120 || !CHEMOA || !CHEMOA.test(t)) return null; return t.match(CHEMOG); }
function chEmoOnly(m){ return m.re || m.al || m.vo || m.poll || m.photo || m.place || m.eta || m.day || m.trip || m.ct || m.doc || m.sr || m.eo ? null : chEmoList(m.t); }
function chEmoBub(m, L, tm){ return "<div class=\"ch-bub ch-emo n"+L.length+"\"><button type=\"button\" class=\"ch-emob\" data-act=\"chemo\" aria-label=\""+esc(L.join(" "))+"\">"+
  L.map(function(e){ return "<span aria-hidden=\"true\">"+esc(e)+"</span>"; }).join("")+"</button>"+tm+"</div>"; }
/* Bewegungen: k = Bilder [Zeitpunkt 0–1, x, y (in % der Größe), Drehung °, Breite, Höhe], d = Dauer ms, o = Drehpunkt */
var CHEMOK = {
  herz:   {d:1500, o:"50% 55%", k:[[0,0,0,0,1,1],[.12,0,0,0,1.2,1.2],[.24,0,0,0,.96,.96],[.36,0,0,0,1.15,1.15],[.52,0,0,0,1,1],[.64,0,0,0,1.16,1.16],[.78,0,0,0,.98,.98],[1,0,0,0,1,1]]},
  lachen: {d:1500, o:"50% 70%", k:[[0,0,0,0,1,1],[.1,0,-5,-9,1.06,1.06],[.22,0,0,8,1.04,1],[.34,0,-5,-9,1.06,1.06],[.46,0,0,8,1.04,1],[.58,0,-4,-7,1.05,1.05],[.72,0,0,5,1.02,1],[.86,0,0,-2,1,1],[1,0,0,0,1,1]]},
  liebe:  {d:1700, o:"50% 80%", k:[[0,0,0,0,1,1],[.18,0,-3,-7,1.1,1.1],[.42,0,-3,7,1.12,1.12],[.66,0,-2,-5,1.07,1.07],[.84,0,0,2,1.02,1.02],[1,0,0,0,1,1]]},
  weinen: {d:1700, o:"50% 100%", k:[[0,0,0,0,1,1],[.2,0,0,0,1.05,.92],[.3,-2,0,-2,1.05,.92],[.4,2,0,2,1.05,.92],[.5,-2,0,-2,1.05,.92],[.6,2,0,2,1.05,.92],[.76,0,0,0,1.02,.97],[1,0,0,0,1,1]]},
  staunen:{d:1300, o:"50% 60%", k:[[0,0,0,0,1,1],[.12,0,2,0,.88,.88],[.34,0,-5,0,1.22,1.22],[.48,0,-4,-3,1.18,1.18],[.6,0,-4,3,1.18,1.18],[.78,0,0,0,1.04,1.04],[1,0,0,0,1,1]]},
  wut:    {d:1300, o:"50% 60%", k:[[0,0,0,0,1,1],[.2,0,1,0,1.1,1.06],[.28,-4,1,-3,1.1,1.06],[.36,4,1,3,1.1,1.06],[.44,-4,1,-3,1.1,1.06],[.52,4,1,3,1.1,1.06],[.6,-3,1,-2,1.08,1.05],[.7,2,0,1,1.04,1.03],[1,0,0,0,1,1]]},
  winken: {d:1500, o:"65% 90%", k:[[0,0,0,0,1,1],[.14,0,0,18,1.04,1.04],[.28,0,0,-12,1.04,1.04],[.42,0,0,18,1.04,1.04],[.56,0,0,-12,1.04,1.04],[.7,0,0,12,1.02,1.02],[.84,0,0,-4,1,1],[1,0,0,0,1,1]]},
  daumen: {d:1200, o:"40% 90%", k:[[0,0,0,0,1,1],[.18,0,3,16,.94,.94],[.42,0,-7,-14,1.18,1.18],[.6,0,-2,5,1.05,1.05],[.78,0,0,-2,1.01,1.01],[1,0,0,0,1,1]]},
  klatsch:{d:1300, o:"50% 70%", k:[[0,0,0,0,1,1],[.12,0,-3,-4,1.15,1.1],[.24,0,0,0,.95,1],[.38,0,-3,-4,1.15,1.1],[.5,0,0,0,.95,1],[.64,0,-3,-4,1.13,1.08],[.78,0,0,0,.98,1],[1,0,0,0,1,1]]},
  feuer:  {d:1500, o:"50% 100%", k:[[0,0,0,0,1,1],[.14,0,0,-3,.95,1.14],[.28,0,0,3,1.05,.95],[.42,0,0,-3,.94,1.17],[.56,0,0,3,1.04,.97],[.7,0,0,-2,.97,1.1],[.85,0,0,1,1.01,.99],[1,0,0,0,1,1]]},
  feier:  {d:1400, o:"30% 90%", k:[[0,0,0,0,1,1],[.14,0,2,12,.88,.88],[.32,0,-6,-14,1.2,1.2],[.48,0,-2,9,1.08,1.08],[.64,0,-3,-6,1.06,1.06],[.82,0,0,3,1.01,1.01],[1,0,0,0,1,1]]},
  hopp:   {d:1100, o:"50% 100%", k:[[0,0,0,0,1,1],[.14,0,0,0,1.1,.86],[.36,0,-16,0,.96,1.08],[.56,0,0,0,1.07,.92],[.74,0,-5,0,.99,1.02],[.88,0,0,0,1.02,.98],[1,0,0,0,1,1]]}
};
// Emoji (ohne Hautfarbe und U+FE0F) → Bewegung; alles andere hüpft
var CHEMOW = {herz:"❤ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 🩷 🩵 🩶 💕 💞 💓 💗 💖 💘 💝 💟 ❣ ❤‍🔥 ❤‍🩹 🫶", lachen:"😂 🤣 😆 😄 😃 😀 😁 😅 😹 😸 🙃 🤪 😜 😝 😛", liebe:"🥰 😍 😘 😗 😙 😚 😊 ☺ 😇 🤗 😻 😽 🤩 😌 🥹 🫠",
  weinen:"😢 😭 🥺 😿 😥 😞 😔 🥲 😩 😫 ☹ 🙁 💔 😰 😨", staunen:"😮 😯 😲 😱 🤯 😳 🙀 😵 👀 ❗ ❓ ‼ ⁉ 💥", wut:"😡 😠 🤬 👿 😤 😾 🥶 🥵", winken:"👋 🖐 ✋ 🤚 🫱 🫲 🙋 🙋‍♀ 🙋‍♂ 🔔 ☝ 🌴", daumen:"👍 👎 👌 💪 🤙 ✌ 🤞 🤘 🤟 👊 ✊ 🫡",
  klatsch:"👏 🙌 🙏 🤝 🤲", feuer:"🔥 🕯 ✨ ⭐ 🌟 ☀ 💯", feier:"🎉 🥳 🎊 🍾 🥂 🍻 🍺 🎁 🎂 🎄 🪅 💃 🕺"}, CHEMOI = null;
function chEmoArt(e){ if(!CHEMOI){ CHEMOI = {}; Object.keys(CHEMOW).forEach(function(k){ CHEMOW[k].split(" ").forEach(function(x){ CHEMOI[x] = k; }); }); }
  return CHEMOI[String(e).replace(/\uFE0F|\uD83C[\uDFFB-\uDFFF]/g, "")] || "hopp"; }
/* CHEMOS = je Nachricht der Start der letzten Bewegung (nur im offenen Chat): Der Verlauf wird oft neu aufgebaut (Haken, Reaktion),
   dann läuft die Bewegung an derselben Stelle weiter und startet nicht neu (BEWEGUNG.md Block 1 Nr. 6) */
var CHEMOS = {cid:null, at:{}, ab:0}, CHEMOIO = null;
function chEmoPlay(b, t0){ if(reduceMotion || !b.animate) return; b.getAnimations && [].forEach.call(b.children, function(s){ s.getAnimations().forEach(function(a){ a.cancel(); }); });
  var seit = performance.now() - t0;
  [].forEach.call(b.children, function(s, i){ var A = CHEMOK[chEmoArt(s.textContent)], w = i * 110; if(seit >= A.d + w) return; s.style.transformOrigin = A.o;
    var an = s.animate(A.k.map(function(f){ return {offset:f[0], transform:"translate("+f[1]+"%,"+f[2]+"%) rotate("+f[3]+"deg) scale("+f[4]+","+f[5]+")", easing:"ease-in-out"}; }), {duration:A.d, delay:w}); an.currentTime = seit; }); }
function chEmoTap(b, ab){ var e = b.closest(".ch-msg[data-mid]"), t = Math.max(performance.now(), ab || 0); if(!e) return; CHEMOS.at[e.getAttribute("data-mid")] = t; chEmoPlay(b, t); }
function chEmoLive(box){ if(CHEMOS.cid!==chOpen) CHEMOS = {cid:chOpen, at:{}, ab:performance.now() + 450};   // ab: erst wenn der Chat hereingefahren ist
  if(CHEMOIO){ CHEMOIO.disconnect(); CHEMOIO = null; } if(reduceMotion || !window.IntersectionObserver) return;
  box.querySelectorAll(".ch-emob").forEach(function(b){ var t = CHEMOS.at[b.closest(".ch-msg").getAttribute("data-mid")];
    if(t!==undefined){ chEmoPlay(b, t); return; }
    if(!CHEMOIO) CHEMOIO = new IntersectionObserver(function(E){ E.forEach(function(x){ if(!x.isIntersecting || !x.target.isConnected) return; if(CHEMOIO) CHEMOIO.unobserve(x.target); chEmoTap(x.target, CHEMOS.ab); }); }, {root:box, threshold:.9});
    CHEMOIO.observe(b); }); }
