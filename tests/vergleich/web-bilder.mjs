// Bilder der Web-App im iPhone-Format für den Vergleich mit der iPhone-App (Ferdinand 13.12.2026: „1:1 angleichen“).
// Gleiche Beispielreise wie apple/Kern Beispielreise (Lissabon). Aufruf: node tests/vergleich/web-bilder.mjs <zielordner>
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const OUT = path.resolve(process.argv[2] || "/tmp/web-bilder");
fs.mkdirSync(OUT, { recursive: true });
const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".png":"image/png", ".svg":"image/svg+xml", ".woff2":"font/woff2"};
const srv = http.createServer((q, r) => {
  let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html";
  fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); });
}).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport:{width:390, height:844}, deviceScaleFactor:2, isMobile:true, hasTouch:true, serviceWorkers:"block", locale:"de-DE", timezoneId:"Europe/Berlin" });
await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => {
  const u = rt.request().url();
  if(u.includes("openfreemap.org/styles")) return rt.fulfill({ contentType:"application/json", body: JSON.stringify({version:8, sources:{tlbl:{type:"geojson", data:{type:"FeatureCollection", features:[]}}}, layers:[{id:"bg", type:"background", paint:{"background-color":"#e8e6e1"}}, {id:"water-lbl", type:"symbol", source:"tlbl"}, {id:"bld", type:"fill", source:"tlbl"}, {id:"base-lbl", type:"symbol", source:"tlbl"}]}) });
  return rt.abort();
});
const page = await ctx.newPage();
await page.goto(URL0);
await page.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, { timeout: 30000 });
const rp = c => page.evaluate(x => window.__rp(x), c);
await page.waitForFunction(() => { try { return !!window.__rp && window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
// Beispielreise: heute = Tag 3 von 6, zwei Ziele, Unterkünfte, Flug, Platzhalter
await rp(`(function(){
  var d0 = new Date(); d0.setHours(12,0,0,0); var dk = function(n){ var d = new Date(d0); d.setDate(d.getDate()+n); return d.toISOString().slice(0,10); };
  var t = newTripObj({id:"t_lis", name:"Lissabon und Porto", start:dk(-2), end:dk(3),
    orte:[{id:"o1", n:"Lissabon", la:38.7223, lo:-9.1393, from:dk(-2), to:dk(1)}, {id:"o2", n:"Porto", la:41.1579, lo:-8.6291, from:dk(1), to:dk(3)}],
    hotels:[{id:"h1", n:"Casa do Bairro", la:38.7131, lo:-9.1430, from:dk(-2), to:dk(1), ci:"15:00", co:"11:00"}]});
  t.flights = [{id:"f1", a:{c:"MUC", n:"Munich Airport", ci:"Munich", la:48.35, lo:11.79}, b:{c:"LIS", n:"Humberto Delgado Airport", ci:"Lisbon", la:38.78, lo:-9.14}, dd:dk(-2), ad:dk(-2), dt:"07:10", at:"09:25", no:"LH 1166"}];
  var P0 = [["p1","Castelo de São Jorge","sight",38.7139,-9.1335],["p2","Time Out Market","essen",38.7069,-9.1459],["p3","Miradouro da Graça","sight",38.7166,-9.1312],
            ["p4","Pastéis de Belém","cafe",38.6975,-9.2032],["p5","Mosteiro dos Jerónimos","kultur",38.6979,-9.2068],["p6","LX Factory","sight",38.7035,-9.1787],["p7","Cervejaria Ramiro","essen",38.7209,-9.1355],
            ["p8","Livraria Lello","kultur",41.1469,-8.6149],["h2","Porto Hostel","hotel",41.1496,-8.6109]];
  P0.forEach(function(r){ t.places[r[0]] = {id:r[0], n:r[1], c:r[2], la:r[3], lo:r[4], list:"l_main", note:"", addr:"Rua Exemplo 1, Lisboa"}; });
  t.places.s1 = {id:"s1", k:"slot", n:"Abendessen", st:"ab", c:"essen", alt:["p7","p2"]};
  t.order[dk(0)] = ["p1","p3","s1"]; t.order[dk(-1)] = ["p4","p5","p6"]; t.done = {p4:1, p5:1, p6:1}; t.times = {s1:"19:30", p1:"10:00"};
  acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; fbDb = null; acct.state = "ok"; lsSet("rp-dcdemo", "0"); DCSIG = "";
  S = {trips:{t_lis:t}, cur:"t_lis"}; cur = dk(0); tab = "day"; sel = null;
  document.body.classList.remove("gated"); renderGate(); renderAll(); return true;
})()`);
await page.waitForTimeout(800);
async function bild(name, code, warte = 900){
  await rp(code); await page.waitForTimeout(warte);
  await page.screenshot({ path: path.join(OUT, name + ".png") });
  console.log("✓ " + name);
}
await bild("01-karte-tagesplan", `setSheet("half"); true`);
await bild("02-tagesplan-hoch", `setSheet("full"); true`);
await bild("03-reiseseite", `setSheet("min"); rspOpen("t_lis"); true`, 1200);
await bild("04-planer", `rspClose(true); plOpen("plan"); true`, 1200);
await bild("05-einstellungen", `plOpen("set"); true`, 1000);
await bild("06-unterkuenfte", `plOpen("stay"); true`, 1000);
await bild("07-platzhalter", `closePl(); setSheet("half"); slotOpen("s1"); true`, 1200);
await bild("08-platzhalter-neu", `slotClose(); slotOpenNew(cur); true`, 1200);
await bild("09-etappe", `slotClose(); setSheet("full"); var b = document.querySelector("#body .tleg button"); openLegModes(1, b); true`, 1400);
await bild("10-ortskarte", `var M = $("jpMenu"); if(M) M.hidden = true; var s = $("lmScrim"); if(s) s.remove(); setSheet("min"); select("p1"); true`, 1400);
await browser.close(); srv.close();
