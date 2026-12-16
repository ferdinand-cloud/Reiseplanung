// Bilder der Web-App (Profil, Einstellungen, Mitteilungen, Entdecken, Foto, fremdes Profil, Anmeldung) im iPhone-Format
// für den Vergleich mit den Simulator-Bildern der iPhone-App (Zweig iphone-bilder, vorschau/*.png). Gleiche Testreise wie smoke.mjs seed().
// Aufruf: node tests/vergleich/web-bilder-profil.mjs <zielordner>
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
const require = createRequire(path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../package.json"));
const { chromium } = require("playwright");
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const OUT = path.resolve(process.argv[2] || "/tmp/web-bilder-profil");
// DUNKEL=1 → Bilder im dunklen Erscheinungsbild (Vergleich mit den Vorschauen „…-dunkel“)
fs.mkdirSync(OUT, { recursive: true });
const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".png":"image/png", ".svg":"image/svg+xml", ".woff2":"font/woff2", ".jpg":"image/jpeg", ".webp":"image/webp"};
const srv = http.createServer((q, r) => {
  let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html";
  fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); });
}).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport:{width:390, height:844}, deviceScaleFactor:2, isMobile:true, hasTouch:true, serviceWorkers:"block", locale:"de-DE", timezoneId:"Europe/Berlin", colorScheme: process.env.DUNKEL ? "dark" : "light" });
await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => {
  const u = rt.request().url();
  if(u.includes("openfreemap.org/styles")) return rt.fulfill({ contentType:"application/json", body: JSON.stringify({version:8, sources:{tlbl:{type:"geojson", data:{type:"FeatureCollection", features:[]}}}, layers:[{id:"bg", type:"background", paint:{"background-color":"#e8e6e1"}}, {id:"water-lbl", type:"symbol", source:"tlbl"}, {id:"bld", type:"fill", source:"tlbl"}, {id:"base-lbl", type:"symbol", source:"tlbl"}]}) });
  return rt.abort();
});
const page = await ctx.newPage();
page.on("pageerror", e => console.log("JS-Fehler: " + e.message));
await page.goto(URL0);
await page.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, { timeout: 30000 });
const rp = c => page.evaluate(x => window.__rp(x), c);
await page.waitForFunction(() => { try { return !!window.__rp && window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
async function bild(name, code, warte = 900){
  try { await rp(code); } catch(e){ console.log("✗ " + name + ": " + e.message.split("\n")[0]); return; }
  await page.waitForTimeout(warte);
  await page.screenshot({ path: path.join(OUT, name + ".png") });
  console.log("✓ " + name);
}
// Anmeldeseite zuerst (vor dem Seed)
await bild("anmelden", `acct.user = null; acct.state = ""; document.body.classList.add("gated"); renderGate(); true`, 1200);
await bild("konto-erstellen", `openSignup(); true`, 1000);
await bild("passwort-vergessen", `var s = $("suPop"); if(s) s.remove(); fgOpen(); true`, 1000);
await rp(`var f = $("fgPop"); if(f) f.remove(); true`);
await rp(`(function(){
  function dk(o){ var d = new Date(); d.setDate(d.getDate()+o); return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0"); }
  var Y = dk(-1), H = dk(0);
  var t = newTripObj({id:"t_test", name:"Testreise", start:dk(-2), end:dk(3), hotels:[{id:"h1", n:"Hotel Test", la:40.7561, lo:-73.9930, from:dk(-2), to:dk(3)}], orte:[{id:"o1", n:"New York", la:NYC.la, lo:NYC.lo, from:dk(-2), to:dk(3)}]});
  var P0 = [["p1","Katz Deli","essen",40.7223,-73.9874],["p2","Washington Square Park","park",40.7308,-73.9973],["p3","MoMA","kultur",40.7614,-73.9776],
            ["p4","Brooklyn Bridge","sight",40.7061,-73.9969],["p5","Fotospot Village","sight",40.7336,-74.0027]];
  P0.forEach(function(r){ t.places[r[0]] = {id:r[0], n:r[1], c:CATNAME[r[2]] ? r[2] : "sight", la:r[3], lo:r[4], list:"l_main", note:"", addr:"Teststraße 1"}; });
  t.order[H] = ["p1","p2","p3"]; t.order[Y] = ["p4","p5"]; t.done = {p4:1, p5:1};
  t.photos = {p4:["ph_a","ph_b"], p5:["ph_c"]};
  var c = document.createElement("canvas"); c.width = 320; c.height = 240; var g = c.getContext("2d");
  ["#c33","#3a3","#36c"].forEach(function(col, i){ g.fillStyle = col; g.fillRect(0, 0, 320, 240); g.fillStyle = "#fff"; g.font = "60px sans-serif"; g.fillText(String(i+1), 140, 140); PHC[["ph_a","ph_b","ph_c"][i]] = c.toDataURL("image/jpeg", .7); });
  ST_ON = false;
  acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; fbDb = null; acct.state = "ok"; lsSet("rp-dcdemo", "0"); DCSIG = "";
  S = {trips:{t_test:t}, cur:"t_test"}; cur = H; tab = "day"; sel = null;
  FR.friends = [{uid:"u_anna", name:"anna"},{uid:"u_ludwig", name:"Ludwig"},{uid:"u_clara", name:"Clara"}];
  document.body.classList.remove("gated"); renderGate(); renderAll(); return true;
})()`);
await page.waitForTimeout(800);
await bild("profil", `openProfile(); true`, 1200);
await bild("profil-tipps", `profTab = "tips"; renderProfile(); true`);
await bild("profil-fotos", `profTab = "ph"; renderProfile(); true`);
await bild("profil-welt", `profTab = "welt"; renderProfile(); true`, 1500);
await bild("profil-mitmir", `profTab = "mitmir"; renderProfile(); true`);
await rp(`profTab = "mine"; renderProfile(); true`);
await bild("profil-einstellungen", `accView = "main"; openSettings(); true`, 1200);
for(const v of ["s-konto", "s-priv", "s-mitt", "s-app", "s-daten", "s-hilfe", "s-geraet", "s-off", "s-fbin", "s-uname", "s-blk", "friends", "trips", "notifs"]) await bild("einst-" + v, `accView = "${v}"; openSettings(); true`, 900);
await bild("profil-mitteilungen", `closeSettings && closeSettings(); NT.items = [{id:"nt_a", type:"like", trip:S.cur, pid:"p4", text:"@anna gefällt dein Foto", at:Date.now()},
    {id:"nt_b", type:"comment", trip:S.cur, pid:"p4", text:"@anna hat kommentiert", sub:"Schön!", at:Date.now()-1000},
    {id:"nt_c", type:"friend", text:"@bob möchte dir folgen", at:Date.now()-2000}]; ntUid = ntUid || "u_nt"; ntSave(); ntBadge(); openNtPage(); true`, 1000);
await bild("entdecken", `closeNtPage(); var mk2 = function(k, by, fn, n, la, lo, rt, note, cm){ return {key:by+"/"+k, by:by, fname:fn, n:n, c:"essen", la:la, lo:lo, rating:rt, photos:k==="a" ? [PHC.ph_a, PHC.ph_b] : [], note:note||"", cm:cm||[], at:Date.now()}; };
    DC.items = [mk2("a", "u_anna", "anna", "Katz Deli", 40.7223, -73.9874, 1, "Bestes Pastrami", [{name:"Ludwig", text:"Stimmt!"}]), mk2("b", "u_ludwig", "Ludwig", "Joe's Pizza", 40.7306, -74.0021, 3, "Teuer, aber gut")];
    DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); dcSrc = "friends"; dcScope = "here"; PUB.items = []; openDcPage(); true`, 1200);
await bild("foto", `closeDcPage(); openJPop("p4", dayOf("p4"), "ph_a"); true`, 1200);
await bild("foto-mehr", `document.querySelector("#pvLayer [data-act=phmore]").click(); true`, 700);
await bild("profil-fremd", `closeJpMore(); var L = $("pvLayer"); if(L) L.hidden = true; closeMenus(); pfoOpen("u_anna"); PFO.prof = {name:"anna", nFr:4}; PFO.busy = false;
  PFO.items = [{id:"t_test_p4", key:"pfo:u_anna/t_test_p4", n:"Brooklyn Bridge", c:"sight", la:40.7061, lo:-73.9969, trip:"Testreise", rating:1, at:Date.now(), photos:[], cm:[], src:"recs", fname:"anna"}]; PFO.src = "recs"; pfoRender(); true`, 1200);
// Startseite je nach Lage (19b-willkommen.js): Tag (Kapsel oben), Reise (Countdown), Welt (Reisekarten)
await bild("start-tag", `if(typeof pfoClose==="function") pfoClose(); closeMenus(); closeJpMore(); stsApply({mode:"tag", id:S.cur}); true`, 1200);
await bild("start-reise", `stsApply({mode:"reise", id:S.cur}); true`, 1200);
await bild("start-welt", `stsApply({mode:"welt"}); true`, 1500);
await rp(`stsOff(); true`);
// Standort mit Freunden (Karten-Menü › Freunde): Liste und zweite Seite „Mein Standort teilen“
await bild("standort-freunde", `if(typeof pfoClose==="function") pfoClose(); closeMenus(); FRL.got = true; lsSet("rp-frl-ok-u_me", "1"); watchId = -1;
  FR.friends = [{uid:"u_anna", name:"anna"}, {uid:"u_clara", name:"Clara"}, {uid:"u_ludwig", name:"Ludwig"}];
  CHPROF.u_anna = {name:"anna", photo:""}; CHPROF.u_clara = {name:"Clara", photo:""}; CHPROF.u_ludwig = {name:"Ludwig", photo:""};
  FRL.cfg = {on:true, dur:"1h", bis:Date.now() + 36e5, je:{u_anna:"e", u_clara:"c"}, show:true, hid:{}}; var n = Date.now();
  FRL.list = [{uid:"u_anna", la:40.7300, lo:-73.9950, g:"e", city:"New York, Manhattan", at:n - 4*60e3, ex:n + 864e5}, {uid:"u_clara", la:40.7303, lo:-73.9952, g:"c", city:"New York", at:n - 50*60e3, ex:n + 864e5},
    {uid:"u_ludwig", la:40.7600, lo:-73.9800, g:"e", city:"New York, Midtown", at:n - 2*3600e3, ex:n + 864e5}];
  lfOpen("frl"); frlUi(); true`, 1200);
await bild("standort-teilen", `document.querySelector("#lsB [data-act=frlpg]").click(); true`, 900);
await browser.close(); srv.close();
