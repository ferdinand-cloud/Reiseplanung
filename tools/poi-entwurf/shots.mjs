/* Entwurfs-Screenshots der Orte-Ebene (Cafés, Lokale, Sehenswertes) mit echter Grundkarte.
   Nur für die GitHub Action „POI-Entwurf“ (dort ist das Netz offen). Aufruf: node shots.mjs <App-Ordner> <Ausgabeordner> <Präfix> */
import http from "http"; import fs from "fs"; import path from "path";
import { chromium as pw } from "playwright-core";
const [ROOT, OUT, PFX] = process.argv.slice(2);
const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".png":"image/png", ".svg":"image/svg+xml"};
const srv = http.createServer((q, r) => { let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html";
  fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); }); }).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;
fs.mkdirSync(OUT, {recursive:true});
const browser = await pw.launch({ executablePath: process.env.CHROME, headless: true, args:["--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
const SPOTS = [["eastvillage", -73.9855, 40.7275], ["midtown", -73.9840, 40.7560]];
for(const scheme of (process.env.SCHEMES || "dark").split(",")){
  const ctx = await browser.newContext({ viewport:{width:390, height:844}, deviceScaleFactor:2, isMobile:true, hasTouch:true, serviceWorkers:"block", locale:"de-DE", colorScheme:scheme });
  await ctx.route(/firebase|googleapis|gstatic\.com\/firebasejs/, rt => rt.abort());
  const page = await ctx.newPage();
  page.on("pageerror", e => console.log("JS:", e.message));
  await page.goto(URL0);
  await page.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, { timeout: 60000 });
  await page.evaluate(() => window.__rp(`acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; acct.state = "ok"; renderGate(); renderAll(); setSheet && setSheet("min"); poiOn = true; poiOff = {shop:1}; applyPoi(); 1`));
  for(const [nm, lo, la] of SPOTS) for(const z of [14, 15, 16, 17, 18, 17, 16]){
    await page.evaluate(([lo, la, z]) => window.__rp(`map.jumpTo({center:[${lo}, ${la}], zoom:${z}, pitch:0, bearing:28}); 1`), [lo, la, z]);
    await page.waitForTimeout(800);
    await page.evaluate(() => new Promise(res => { const m = window.__rp("map"); if(m.loaded() && m.areTilesLoaded()) return setTimeout(res, 300); m.once("idle", () => setTimeout(res, 300)); setTimeout(res, 15000); }));
    const n = await page.evaluate(() => window.__rp(`map.queryRenderedFeatures({layers:["poi-dot","poi-lbl"].filter(function(l){ return map.getLayer(l); })}).length`));
    console.log(PFX, scheme, nm, z, "Orte sichtbar:", n, "Bilder:", await page.evaluate(() => window.__rp(`map.listImages().length`)), "MB Bilder ca.:", await page.evaluate(() => window.__rp(`Math.round(map.listImages().reduce(function(s, k){ var i = map.getImage(k); return s + (i && i.data ? i.data.width*i.data.height*4 : 0); }, 0)/1e6)`)));
    if(scheme==="dark" && z===15.5) console.log("RANG", await page.evaluate(() => window.__rp(`(function(){ var s = Object.keys(map.getStyle().sources).filter(function(k){ return map.getStyle().sources[k].type==="vector"; })[0]; var h = {}, ex = null, fl = map.getFilter("poi-dot"), nq = fl ? map.querySourceFeatures(s, {sourceLayer:"poi", filter:fl}).length : -1, tr = typeof (map.querySourceFeatures(s, {sourceLayer:"poi"})[0]||{properties:{}}).properties.rank; map.querySourceFeatures(s, {sourceLayer:"poi"}).forEach(function(f){ var r = f.properties.rank; ex = ex || f.properties; h[r] = (h[r]||0) + 1; }); return JSON.stringify({nq:nq, tr:tr, fl:fl, vis:fl && map.getLayoutProperty("poi-dot","visibility"), ex:ex}); })()`)));
    await page.screenshot({ path: path.join(OUT, `${PFX}-${scheme}-${nm}-z${z}.png`) });
  }
  await ctx.close();
}
await browser.close(); srv.close();
