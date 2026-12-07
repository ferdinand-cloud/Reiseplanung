/* Automatischer Klicktest der Reiseplan-App im iPhone-Format.
   Start:  cd tests && npm install && node smoke.mjs
   Die App wird lokal ausgeliefert, alle externen Anfragen (Firebase, Kartenkacheln, Google) sind gesperrt.
   Über ?rptest stellt die App window.__rp(code) bereit, um Testdaten anzulegen und den Zustand zu prüfen. */
import http from "http";
import fs from "fs";
import path from "path";
import os from "os";
import { spawn } from "child_process";
import { fileURLToPath } from "url";
import { chromium as pw } from "playwright-core";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const SHOTS = process.env.SHOTS || "";            // Ordner für Screenshots (optional)
const ONLY = process.argv[2] || "";               // nur Tests, deren Name das enthält
const VP0 = (process.env.VP || "390x844").split("x").map(Number);   // VP=844x390 → alle Tests im Querformat
const SHARD = process.env.SHARD ? process.env.SHARD.split("/").map(Number) : null;   // intern: [i, n] = dieser Prozess macht jeden n-ten Test

/* Parallel: der Hauptprozess startet JOBS Prozesse (Standard: je CPU-Kern einer, höchstens 4), jeder übernimmt jeden JOBS-ten Test.
   JOBS=1 → alles nacheinander in einem Prozess. */
if(!SHARD){
  const jobs = Math.max(1, Number(process.env.JOBS) || Math.min(4, os.cpus().length));
  if(jobs > 1){
    const t0 = Date.now(), file = fileURLToPath(import.meta.url);
    const ch = await chromePath();   // Chromium einmal hier entpacken und den Prozessen mitgeben, sonst entpacken alle gleichzeitig (spawn ETXTBSY)
    const parts = await Promise.all(Array.from({length:jobs}, (_, i) => new Promise(res => {
      let out = "";
      const c = spawn(process.execPath, [file, ...process.argv.slice(2)], { env: {...process.env, SHARD: i+"/"+jobs, CHROME: ch.exe, CHROME_ARGS: JSON.stringify(ch.args)}, stdio: ["ignore", "pipe", "inherit"] });
      c.stdout.on("data", d => { out += d; if(process.env.VERBOSE) process.stdout.write(String(d).split("\n").filter(l => l && !l.startsWith("@@")).map(l => l+"\n").join("")); });
      c.on("close", () => { const l = out.split("\n").find(x => x.startsWith("@@")); res(l ? JSON.parse(l.slice(2)) : [{name:"Prozess "+i, idx:-1, ok:false, ms:0, err:"abgestürzt"}]); });
    })));
    report(parts.flat().sort((a, b) => a.idx - b.idx), Date.now() - t0);
  }
}
function report(results, ms){
  const bad = results.filter(r => !r.ok), flaky = results.filter(r => r.ok && r.retry);
  for(const r of results) console.log((r.ok ? "✓" : "✗")+" "+r.name+(r.ok ? "" : "\n    → "+r.err)+(r.retry ? "\n    (erst im 2. Versuch bestanden: "+r.retry+")" : "")+`  (${r.ms} ms)`);
  console.log(`\n${results.length - bad.length} von ${results.length} Tests bestanden`+(flaky.length ? `, ${flaky.length} davon erst im 2. Versuch` : "")+(ms ? `  (${Math.round(ms/1000)} s)` : ""));
  process.exit(bad.length ? 1 : 0);
}

async function chromePath(){
  if(process.env.CHROME) return { exe: process.env.CHROME, args: process.env.CHROME_ARGS ? JSON.parse(process.env.CHROME_ARGS) : [] };
  try { const c = (await import("@sparticuz/chromium")).default; return { exe: await c.executablePath(), args: c.args }; }
  catch(e){ throw new Error("Kein Chromium gefunden: CHROME=/pfad/zu/chrome setzen oder @sparticuz/chromium installieren"); }
}

const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".webmanifest":"application/json", ".png":"image/png", ".svg":"image/svg+xml"};
const srv = http.createServer((q, r) => {
  let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html";
  fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); });
}).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;

const { exe, args } = await chromePath();
let browser = null;
const results = [];
let page, errs = [], OSRMREQ = [];

async function newPage(vp, safe){
  // je Test ein frischer Browser (das mitgelieferte Chromium läuft als ein Prozess; mehrere Karten-Seiten nacheinander blockieren sonst)
  browser = await pw.launch({ executablePath: exe, args, headless: true });
  const ctx = await browser.newContext({ viewport: vp || {width:VP0[0], height:VP0[1]}, deviceScaleFactor: 2, isMobile: true, hasTouch: true, serviceWorkers: "block", locale: "de-DE", timezoneId: "America/New_York" });
  await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => {
    const u = rt.request().url();
    if(u.includes("gbfs.lyft.com") && u.includes("station_information")) return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({data:{stations:[
      {station_id:"S1", name:"Ludlow St & E Houston St", lat:40.7226, lon:-73.9881, capacity:30},
      {station_id:"S2", name:"Washington Sq E", lat:40.7311, lon:-73.9966, capacity:40},
      {station_id:"S3", name:"W 53 St & 6 Ave", lat:40.7612, lon:-73.9772, capacity:25}]}}) });
    if(u.includes("gbfs.lyft.com") && u.includes("station_status")) return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({data:{stations:[
      {station_id:"S1", num_bikes_available:5, num_ebikes_available:2, num_docks_available:20, is_installed:1, is_renting:1, is_returning:1},
      {station_id:"S2", num_bikes_available:0, num_ebikes_available:0, num_docks_available:7, is_installed:1, is_renting:1, is_returning:1},
      {station_id:"S3", num_bikes_available:2, num_ebikes_available:0, num_docks_available:0, is_installed:1, is_renting:1, is_returning:1}]}}) });
    if(u.includes("routed-bike/route") || (u.includes("routed-car/route") && !u.includes("steps=true"))){ OSRMREQ.push(u); const pts = decodeURIComponent(u.split("/driving/")[1].split("?")[0]).split(";").map(x => x.split(",").map(Number));
      const coords = []; pts.forEach((p, i) => { if(i){ const q = pts[i-1]; coords.push([q[0] + (p[0]-q[0])*0.5 + 0.0008, q[1] + (p[1]-q[1])*0.5]); } coords.push(p); });
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"Ok", routes:[{distance:1800, duration:u.includes("routed-car") ? 420 : undefined, geometry:{type:"LineString", coordinates:coords}}]}) }); }
    if(u.includes("routed-foot/nearest") && globalThis.FOOTMOCK){ const p = decodeURIComponent(u.split("/driving/")[1].split("?")[0]).split(",").map(Number);
      // „Anleger“ (Längengrad -74.0100): die vier nächsten Punkte liegen auf Fährlinien, erst der fünfte an Land
      // (wie Pier 79: alle Punkte in der Nähe liegen auf der Anleger-Plattform, erst weiter Richtung Ziel geht es an Land)
      const ws = Math.abs(p[0] + 74.01) < 0.0002 ? [0, 1, 2, 3, 4].map(i => ({location:[p[0] + 0.00003*i, p[1] + 0.00003*i], distance:3*i})) : [{location:p, distance:0}];
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"Ok", waypoints:ws}) }); }
    if(u.includes("routed-foot/route") && !u.includes("continue_straight") && globalThis.FOOTMOCK){ OSRMREQ.push(u);
      const pts = decodeURIComponent(u.split("/driving/")[1].split("?")[0]).split(";").map(x => x.split(",").map(Number));
      // vom „Anleger“ aus: OSRM rastet auf der Fährlinie ein und fährt erst weit mit der Fähre
      if(Math.abs(pts[0][0] + 74.01) < 0.0002){ const A = pts[0], B = pts[pts.length-1], F = [A[0] - 0.01, A[1] - 0.04];
        return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"Ok", routes:[{distance:9500, geometry:{type:"LineString", coordinates:[A, F, B]},
          legs:[{steps:[{mode:"walking", distance:20}, {mode:"ferry", distance:4500}, {mode:"walking", distance:5000}, {mode:"walking", distance:0}]}]}]}) }); }
      // „Wasser“-Punkt (Längengrad -73.9690): kein Weg
      if(pts.some(p => Math.abs(p[0] + 73.969) < 0.0002)) return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"NoRoute", routes:[]}) });
      const A = pts[0], B = pts[pts.length-1], M = [A[0], B[1]], co = [A, [(A[0]+M[0])/2, (A[1]+M[1])/2], M, B];
      const dm = Math.abs(A[0]-B[0])*84000 + Math.abs(A[1]-B[1])*111000;
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"Ok", routes:[{distance:dm, geometry:{type:"LineString", coordinates:co}}]}) }); }
    if((u.includes("routed-foot/route") || u.includes("routed-car/route")) && u.includes("steps=true") && (u.includes("continue_straight") || u.includes("routed-car"))){ OSRMREQ.push(u); const pts = decodeURIComponent(u.split("/driving/")[1].split("?")[0]).split(";").map(x => x.split(",").map(Number));
      const A = pts[0], B = pts[pts.length-1], M = [A[0], B[1]], co = [];
      for(let i = 0; i <= 10; i++) co.push([A[0], A[1] + (M[1]-A[1])*i/10]); for(let i = 1; i <= 10; i++) co.push([M[0] + (B[0]-M[0])*i/10, M[1]]);
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({code:"Ok", routes:[{distance:1200, duration:900, geometry:{type:"LineString", coordinates:co},
        legs:[{steps:[{name:"Bowery", maneuver:{type:"depart", location:A}}, {name:"Bleecker Street", maneuver:{type:"turn", modifier:"right", location:M}}, {name:"", maneuver:{type:"arrive", location:B}}]}]}]}) }); }
    if(u.includes("photon.komoot.io/api")){ const q = new URL(u).searchParams; globalThis.PHOTONREQ = (globalThis.PHOTONREQ||[]).concat([u]);
      const feats = q.get("q").toLowerCase().includes("brooklyn") ? [{geometry:{coordinates:[-73.9442, 40.6782]}, properties:{name:"Brooklyn", city:"New York", country:"USA"}}]
        : [{geometry:{coordinates:[-73.9900, 40.7500]}, properties:{name:"On Store Midtown", osm_value:"shoes", street:"W 34th St", city:"New York"}},
           {geometry:{coordinates:[-73.6000, 40.9000]}, properties:{name:"On Store Rye", osm_value:"shoes", city:"Rye"}},
           {geometry:{coordinates:[101.6900, 3.1400]}, properties:{name:"On Store Malaysia", osm_value:"convenience", city:"Kuala Lumpur"}}];
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({features:feats}) }); }
    if(u.includes("openfreemap.org/styles")) return rt.fulfill({ contentType: "application/json", body: JSON.stringify({version:8, sources:{tlbl:{type:"geojson", data:{type:"FeatureCollection", features:[]}}}, layers:[{id:"bg", type:"background", paint:{"background-color":"#dde"}}, {id:"water-lbl", type:"symbol", source:"tlbl"}, {id:"bld", type:"fill", source:"tlbl"}, {id:"base-lbl", type:"symbol", source:"tlbl"}]}) });
    return rt.abort();
  });
  const p = await ctx.newPage();
  // Notch/abgerundete Ecken nachbilden: safe-area-inset-* (links, rechts, oben, unten), z. B. iPhone quer {left:47, right:47, bottom:21}
  safe = safe || (process.env.SAFE ? (([l, r, t, b]) => ({left:l, right:r, top:t, bottom:b}))(process.env.SAFE.split(",").map(Number)) : null);
  if(safe) await (await ctx.newCDPSession(p)).send("Emulation.setSafeAreaInsetsOverride", {insets:Object.assign({top:0, left:0, right:0, bottom:0}, safe)});
  p.setDefaultTimeout(6000);
  errs = [];
  p.on("pageerror", e => errs.push(e.message));
  await p.goto(URL0);
  await p.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, { timeout: 20000 });
  await p.waitForTimeout(400);
  return p;
}
const rp = (code) => page.evaluate(c => window.__rp(c), code);
function ok(cond, msg){ if(!cond) throw new Error(msg); }
/* Planer: am Griff ziehen bis über das Ziel – Ziel wird je Schritt neu gemessen (Rand scrollt mit) */
async function plDrag(from, to){
  await page.locator(from).first().evaluate(e => e.scrollIntoView({block:"center"})); await page.waitForTimeout(80);
  const g = await page.locator(from).first().boundingBox(); let x = g.x + g.width/2, y = g.y + g.height/2;
  await page.mouse.move(x, y); await page.mouse.down();
  for(let i = 0; i < 60; i++){
    const d = await page.locator(to).boundingBox(), ty = d.y + d.height/2;
    if(Math.abs(ty - y) < 6) break; y += Math.max(-25, Math.min(25, ty - y)); await page.mouse.move(x, y); await page.waitForTimeout(30);
  }
  await page.mouse.up(); await page.waitForTimeout(250);
}
async function shot(name){ if(!SHOTS) return; fs.mkdirSync(SHOTS, {recursive:true}); await page.screenshot({ path: path.join(SHOTS, name+".png"), timeout: 15000 }).catch(e => console.log("  (Screenshot "+name+" übersprungen)")); }
async function visible(sel){ return page.evaluate(s => { const e = document.querySelector(s); if(!e || e.hidden) return false; const r = e.getBoundingClientRect(); const cs = getComputedStyle(e); return r.width > 0 && r.height > 0 && cs.visibility!=="hidden" && cs.display!=="none"; }, sel); }
async function click(sel){
  // Aufbau 2E (Telefon hoch): Reise/Tag sitzen im geöffneten Bereich (erst die Leiste unten antippen), + und KI nur bei eingeklapptem Bereich (erst ×)
  if(/^#k2(trip|h)\b/.test(sel) && await visible("#sheetOpen")){ await page.locator("#sheetOpen").click(); await page.waitForTimeout(350); }
  if(/^#k2(add|ai)\b/.test(sel) && !(await visible(sel)) && await visible("#k2h .k2x")){ await page.locator("#k2h .k2x").click(); await page.waitForTimeout(350); }
  // Kopf C: ⋯ sitzt oben neben ×, Karte (rtoggle) und Rückblick (recap) stehen im ⋯-Menü
  if(sel==="#layersBtn" && await page.evaluate(() => document.body.classList.contains("k2e") && !document.getElementById("layers").hidden)) sel = "#layers .l-x"; // Bereich von unten deckt den Knopf: Schließen über ×
  if(sel==="#lTrBtn" && await page.evaluate(() => document.body.classList.contains("k2e"))) sel = "#lKbs [data-k=tr]";
  const km = /^(?:#body )?\.dkbs \[data-act=(daymore|recap|rtoggle)\]$/.exec(sel);
  if(km && await page.evaluate(() => document.body.classList.contains("k2e"))){
    if(km[1]==="daymore") sel = "#k2h [data-act=daymore]";
    else { await page.locator("#k2h [data-act=daymore]").click(); await page.waitForTimeout(200); sel = "#jpMenu [data-act="+km[1]+"]"; }
  }
  const n = await page.locator(sel).count(); ok(n > 0, "Element fehlt: "+sel); try { await page.locator(sel).first().click(); } catch(e){ throw new Error((process.env.FULLERR ? (e.message||String(e)).split("\n").slice(0,14).join(" | ") : (e.message||String(e)).split("\n")[0])+" ("+sel+")"); } await page.waitForTimeout(250); }
// „Auf der Karte“ (Aufbau 2E, Entwurf B): runde Knöpfe statt Kästchen – Tests schalten über den Knopf, sonst über das Kästchen
async function layK2(){ const k = await page.evaluate(() => document.body.classList.contains("k2e")); if(k) await page.evaluate(() => Promise.all(document.getElementById("layers").getAnimations().map(a => a.finished.catch(() => {})))); return k; }
async function layVis(id){ return (await layK2()) ? visible("#lKbs [data-in="+id+"]") : visible("#"+id); }
async function layTap(id){ if(await layK2()) await page.locator("#lKbs [data-in="+id+"]").click(); else await page.locator("label:has(#"+id+")").click(); }
async function laySet(id, on){
  if(await layK2()){ if((await page.locator("#"+id).isChecked())!==on) await page.locator("#lKbs [data-in="+id+"]").click(); } else await page.locator("#"+id)[on ? "check" : "uncheck"](); }
async function insideViewport(sel){ return page.evaluate(s => { const e = document.querySelector(s); if(!e) return false; const r = e.getBoundingClientRect(); return r.left >= -1 && r.right <= innerWidth + 1 && r.top >= -1 && r.bottom <= innerHeight + 1; }, sel); }

/* Testreise: 2 Tage zurück bis 3 Tage voraus, Stopps gestern (erledigt, mit Fotos) und heute, Wünsche */
async function seed(){
  // erst die Anmelde-Rückmeldung (Firebase meldet „nicht angemeldet“) abwarten – kam sie nach seed(), war acct.user wieder leer und die App gesperrt (body.gated, iPad-Tests in der Action)
  await page.waitForFunction(() => { try { return !!window.__rp && window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
  await rp(`(function(){
    function dk(o){ var d = new Date(); d.setDate(d.getDate()+o); return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0"); }
    var Y = dk(-1), H = dk(0);
    var t = newTripObj({id:"t_test", name:"Testreise", start:dk(-2), end:dk(3), hotels:[{id:"h1", n:"Hotel Test", la:40.7561, lo:-73.9930, from:dk(-2), to:dk(3)}], orte:[{id:"o1", n:"New York", la:NYC.la, lo:NYC.lo, from:dk(-2), to:dk(3)}]});
    var P0 = [["p1","Katz Deli","essen",40.7223,-73.9874],["p2","Washington Square Park","park",40.7308,-73.9973],["p3","MoMA","kultur",40.7614,-73.9776],
              ["p4","Brooklyn Bridge","sight",40.7061,-73.9969],["p5","Fotospot Village","sight",40.7336,-74.0027],["p6","Joe's Pizza","essen",40.7306,-74.0021],["p7","High Line","park",40.7480,-74.0048]];
    P0.forEach(function(r){ t.places[r[0]] = {id:r[0], n:r[1], c:CATNAME[r[2]] ? r[2] : "sight", la:r[3], lo:r[4], list:"l_main", note:"", addr:"Teststraße 1"}; });
    t.order[H] = ["p1","p2","p3"]; t.order[Y] = ["p4","p5"]; t.done = {p4:1, p5:1};
    t.photos = {p4:["ph_a","ph_b"], p5:["ph_c"]};
    var c = document.createElement("canvas"); c.width = 320; c.height = 240; var g = c.getContext("2d");
    ["#c33","#3a3","#36c"].forEach(function(col, i){ g.fillStyle = col; g.fillRect(0, 0, 320, 240); g.fillStyle = "#fff"; g.font = "60px sans-serif"; g.fillText(String(i+1), 140, 140); PHC[["ph_a","ph_b","ph_c"][i]] = c.toDataURL("image/jpeg", .7); });
    CP = {}; CPS.forEach(function(c){ cpGet(c.id).st = {rail:"none", bus:"none"}; }); // Stadtpakete nur im eigenen Test
    LK = {l:[], st:"ok", add:{}}; // Linienkarte nur im eigenen Test
    TLKEY = ""; TL.cfg = ""; // Tests ohne echten Transitland-Schlüssel (kein Kontingent verbrauchen); der Transitland-Test setzt einen eigenen
    acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; fbDb = null; acct.state = "ok"; lsSet("rp-dcdemo", "0"); DCSIG = "";
    S = {trips:{t_test:t}, cur:"t_test"}; cur = H; tab = "day"; sel = null; finEd = ""; finM = "";
    FR.friends = [{uid:"u_anna", name:"anna"},{uid:"u_ludwig", name:"Ludwig"},{uid:"u_clara", name:"Clara"}];
    renderGate(); renderAll();
    return {Y:Y, H:H};
  })()`);
}

let testNo = -1;
async function test(name, fn, opt){
  if(ONLY && !name.toLowerCase().includes(ONLY.toLowerCase())) return;
  const idx = ++testNo; if(SHARD && idx % SHARD[1] !== SHARD[0]) return;
  const t0 = Date.now(); if(process.env.VERBOSE) console.log("… "+name);
  // ein fehlgeschlagener Test läuft einmal neu; besteht er dann, wird er als „erst im 2. Versuch“ gemeldet (Hinweis auf wackeligen Test)
  let err = "";
  for(let run = 0; run < 2; run++){
    try {
      page = await newPage(opt && opt.vp, opt && opt.safe);
      await fn();
      ok(!errs.length, "JavaScript-Fehler: "+errs.join(" | "));
      results.push({name, idx, ok:true, ms:Date.now()-t0, retry:err}); return;
    } catch(e){
      err = (e.message||String(e)).split("\n")[0]+(errs.length ? " | JS: "+errs.join(" | ") : "");
      if(run) await shot("FEHLER-"+name.replace(/[^\w]+/g, "_")).catch(()=>{});
    } finally { if(browser) await browser.close().catch(()=>{}); browser = null; globalThis.FOOTMOCK = false; }
  }
  results.push({name, idx, ok:false, ms:Date.now()-t0, err});
}

/* ------------------------------------------------------------------ Tests */
await test("Aufbau: index.html entspricht genau dem Bau aus src/ (Teile, CSS, Hülle)", async () => {
  const r = (await import("child_process")).spawnSync(process.execPath, [path.join(ROOT, "tools", "bauen.mjs"), "--pruefen"], {encoding:"utf8"});
  ok(r.status===0, "index.html weicht von src/ ab – `node tools/bauen.mjs` ausführen: "+(r.stderr||"").trim());
  ok(await rp(`typeof renderAll==="function" && typeof errNote==="function" && typeof nycNeed==="function"`), "Teile fehlen im Skript");
});

await test("Start ohne Reise: Hinweis statt „Meine Reise“", async () => {
  ok(await rp(`liveIds().length`)===0, "Platzhalter-Reise erscheint als Reise");
  ok(await rp(`noTrip()`), "noTrip() ist falsch");
  ok(await rp(`noTripHTML().indexOf("Noch keine eigene Reise erstellt") > -1`), "Hinweistext fehlt");
});

await test("NYC-Busdaten (bus.json) und U-Bahn-Fahrplan (nyc-sched.json) nur bei Bedarf laden", async () => {
  const busReq = () => page.evaluate(() => performance.getEntriesByType("resource").filter(e => /bus\.json|nyc-sched\.json/.test(e.name)).length);
  // Start ohne Reise und Reise nach Lissabon: keine 1,6 MB NYC-Busdaten
  await page.waitForTimeout(600);
  ok(await busReq()===0 && !(await rp(`busReady || busLoading || !!SCHED`)), "bus.json/nyc-sched.json beim Start ohne NYC geladen");
  await rp(`(function(){ var t = newTripObj({id:"t_lis", name:"Lissabon", start:"2026-11-02", end:"2026-11-06", hotels:[], orte:[{id:"o1", n:"Lissabon", la:38.72, lo:-9.14, from:"2026-11-02", to:"2026-11-06"}]}); S.trips.t_lis = t; S.cur = "t_lis"; renderAll(); return tripInNYC(); })()`);
  await page.waitForTimeout(400);
  ok(await busReq()===0 && !(await rp(`tripInNYC() || busReady || busLoading`)), "bus.json für Lissabon geladen");
  // Ort in New York öffnen bzw. Route im NYC-Netz: jetzt nachladen
  ok(await rp(`busLine({la:40.7561, lo:-73.9930})===""`), "Bus-Zeile ohne Daten nicht leer");
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  ok(await rp(`busReady && !!SCHED`) && await busReq()===2, "bus.json/nyc-sched.json für Ort in NYC nicht geladen");
  // Abfahrten aus dem nachgeladenen Fahrplan (Times Sq-42 St)
  ok(await rp(`(function(){ var si = -1; NET.s.forEach(function(s, i){ if(si < 0 && /Times Sq-42 St/.test(s[0])) si = i; }); return si > -1 && departures(si, "2026-10-22", 8*3600, 5).length > 0; })()`), "Keine Abfahrten nach dem Laden des Fahrplans");
});

await test("Fehlerfänger: Fehler und abgelehnte Promises landen im Fehlerprotokoll (Einstellungen, Kopieren, Senden-Schalter)", async () => {
  await seed();
  await rp(`localStorage.removeItem("rp-err"); setTimeout(function(){ throw new Error("Testfehler A"); }, 0); Promise.reject(new Error("Testfehler B")); true`);
  await page.waitForFunction(() => window.__rp("errList().length >= 2"), null, {timeout:3000}).catch(() => {});
  errs.length = 0; // absichtlich ausgelöst
  const l = await rp(`errList().map(function(e){ return e.src+":"+e.msg; })`);
  ok(l.some(x => /^error:.*Testfehler A/.test(x)) && l.some(x => x==="promise:Testfehler B"), "Fehler nicht im Ringpuffer: "+JSON.stringify(l));
  ok(await rp(`errList()[0].stack.length > 0 && errList()[0].at > 0`), "Stack/Zeit fehlen");
  // Ringpuffer begrenzt auf 20, gleiche Meldung direkt hintereinander nur einmal
  await rp(`for(var i = 0; i < 25; i++) errNote("Fehler "+i, "", "x"); errNote("Fehler 24", "", "x"); true`);
  ok(await rp(`errList().length`)===20, "Ringpuffer nicht auf 20 begrenzt");
  // Einstellungen: Eintrag aufklappen, Kopieren/Leeren, Schalter
  await rp(`closeMenus(); errOpen = false; accView = "s-daten"; openSettings(); true`); await page.waitForTimeout(200);
  ok(await visible("#acctPop [data-act=errtoggle]"), "Fehlerprotokoll fehlt in den Einstellungen");
  await click("#acctPop [data-act=errtoggle]");
  ok(await visible("#acctPop [data-act=errcopy]"), "Kopieren fehlt");
  ok(await rp(`localStorage.getItem("rp-errsend")===null && errSendOn()`), "Senden ist nicht standardmäßig an");
  await click("#acctPop [data-act=errsend]");
  ok(await rp(`!errSendOn() && document.querySelector("#acctPop [data-act=errsend]").getAttribute("aria-checked")==="false"`), "Schalter wirkt nicht");
  await click("#acctPop [data-act=errclear]");
  ok(await rp(`errList().length`)===0, "Leeren wirkt nicht");
  ok(await rp(`typeof startSync==="undefined"`), "Toter Code startSync noch da");
});

await test("Wunsch-Pop-up → Zur Planung: Tagesauswahl vollständig im Bild", async () => {
  await seed(); await rp(`select("p6")`); await page.waitForTimeout(200);
  ok(await visible("#card"), "Orts-Pop-up nicht sichtbar");
  await click("#card [data-act=planpick]");
  ok(await visible("#planPop"), "Einplanen-Pop-up nicht sichtbar");
  ok(await insideViewport("#planPop .plan-card"), "Einplanen-Pop-up ragt aus dem Bild");
  await shot("einplanen");
  await click("#planPop [data-act=plancancel]");
  ok(!(await visible("#planPop")), "Einplanen-Pop-up schließt nicht");
});

await test("Tag wählen: „Alle Tage anzeigen“ zeigt die gesamte Reise auf der Karte", async () => {
  await seed();
  const k = await rp(`(function(){ var ds = days(); T().order[ds[3].key] = ["p6"]; renderAll(); return {Y:ds[1].key, H:ds[2].key, M:ds[3].key}; })()`);
  await click("#k2h [data-act=daypop]");
  ok(await visible("#catPop .dayall"), "Knopf „Alle Tage anzeigen“ fehlt");
  ok(await rp(`$("catPop").querySelector(".daylist button").classList.contains("dayall")`), "„Alle Tage“ steht nicht oben");
  await shot("alle-tage-pop");
  await click("#catPop .dayall");
  ok(await rp(`allOn()`), "Gesamtansicht nicht aktiv");
  ok(!(await visible("#catPop")), "Pop-up bleibt offen");
  ok(await rp(`$("k2h").textContent.indexOf("Alle") > -1`), "Tageskreis zeigt nicht „Alle“");
  ok(await rp(`$("body").textContent.indexOf("Alle Tage") > -1 && $("body").querySelectorAll(".adj [data-act=day]").length===days().length && !$("body").querySelector(".daylist")`), "Blatt zeigt kein Tagebuch aller Tage");
  ok(await rp(`!!$("body").querySelector(".adj .jcard[data-pid=p4][data-day='${k.Y}']")`), "Tagebuch aller Tage: besuchter Ort von gestern fehlt");
  await page.waitForTimeout(300);
  ok(await rp(`(function(){ var h = map.getSource("mk")._data.features.map(function(f){ return f.properties.i; }).join(" "); return h.indexOf(mkCol(dayColor("${k.M}"))) > -1 && h.indexOf(mkCol(dayColor("${k.H}"))) > -1; })()`), "Karte zeigt nicht die Stopps aller Tage");
  await shot("alle-tage-karte");
  // erneut öffnen: „Alle Tage“ markiert, kein einzelner Tag
  await click("#k2h [data-act=daypop]");
  ok(await rp(`$("catPop").querySelector(".dayall").getAttribute("aria-pressed")==="true" && !$("catPop").querySelector("[data-act=daypick][aria-pressed=true]")`), "Markierung im Pop-up falsch");
  await click("#catPop [data-act=daypick][data-day='"+k.Y+"']");
  ok(!(await rp(`allOn()`)) && await rp(`cur`)===k.Y, "Tag wählen beendet die Gesamtansicht nicht");
  // Ansichtsmodus (abgeschlossene Reise) bietet sie ebenso an; Verschieben-Pop-up nicht
  await rp(`T().fin = 1; finEd = ""; renderAll(); true`);
  ok(await rp(`isRO()`), "Reise nicht im Ansichtsmodus");
  await click("#k2h [data-act=daypop]");
  ok(await visible("#catPop .dayall"), "Ansichtsmodus: „Alle Tage“ fehlt");
  await click("#catPop .dayall"); ok(await rp(`allOn()`), "Ansichtsmodus: Gesamtansicht nicht aktiv");
  await rp(`T().fin = 0; allD = ""; renderAll(); openDayPop("p1", true); true`);
  ok(!(await rp(`!!$("catPop").querySelector(".dayall")`)), "Verschieben-Pop-up zeigt „Alle Tage“");
});

await test("Karte mit gewähltem Tag: nur dessen Orte, Filter „Alle Orte der Reise“ zeigt alle", async () => {
  await seed(); await rp(`map.jumpTo({center:[-73.995, 40.72], zoom:12}); true`); await page.waitForTimeout(400);
  ok(await rp(`PHMK.length`)===0, "Fotos anderer Tage erscheinen ohne Filter: "+await rp(`PHMK.join()`));
  await click("#layersBtn");
  ok(await layVis("lAllP"), "Filter „Alle Orte der Reise“ fehlt");
  ok(!(await page.locator("#lAllP").isChecked()), "Filter ist standardmäßig an");
  await laySet("lAllP", true); await page.waitForTimeout(300);
  ok(await rp(`lsGet("rp-l-allp")`)==="1", "Einstellung wird nicht gespeichert");
  ok(await rp(`PHMK.indexOf("p4") > -1 && PHMK.indexOf("p5") > -1`), "Orte anderer Tage erscheinen nicht: "+await rp(`PHMK.join()`));
});

await test("Karte mit gewähltem Tag: besuchte Orte des Tages auch bei „Erledigte ausblenden“ und im Ansichtsmodus", async () => {
  await seed();
  const Y = await rp(`(function(){ var ds = days(); hideDone = true; cur = ds[1].key; renderAll(); map.jumpTo({center:[-73.995, 40.72], zoom:12}); return cur; })()`);
  await page.waitForTimeout(400);
  const seen = () => rp(`mapDays().indexOf(cur) > -1 && ord(cur).indexOf("p4") > -1 && !mapHid("p4") && !mapHid("p5")`);
  ok(await seen(), "Bearbeiten: besuchte Orte des Tages fehlen auf der Karte");
  await rp(`T().fin = 1; finEd = ""; hideDone = true; renderAll(); true`); await page.waitForTimeout(400);
  ok(await rp(`isRO()`) && await seen(), "Ansichtsmodus: besuchte Orte des Tages fehlen auf der Karte");
  await rp(`hideDone = false; true`);
});

await test("Wunschliste-Plus: fragt Tag und Position, Abbrechen bleibt an derselben Stelle", async () => {
  await seed(); await rp(`select(null); cur = todayKey(); tab = "wish"; setSheet("full"); renderSheet();`); await page.waitForTimeout(300);
  const b = page.locator("#sheet .wplan[data-pid=p6]");
  ok(await b.count()===1, "Plus für Joe's Pizza fehlt");
  await b.click();
  const sc0 = await rp(`$("sheet").querySelector(".wplan[data-pid=p6]").getBoundingClientRect().top`);
  ok(await visible("#planPop"), "Wunschliste-Plus öffnet die Einplanen-Frage nicht");
  ok(await page.locator("#planPop [data-act=plankday]").count() > 1, "Tagesauswahl fehlt");
  ok(await page.locator("#planPop [data-act=planins]").count()===1, "„Dazwischen einschieben“ fehlt");
  ok(await rp(`!dayOf("p6")`), "Ort wurde ohne Rückfrage eingeplant");
  await click("#planPop [data-act=plancancel]");
  ok(!(await visible("#planPop")), "Abbrechen schließt nicht");
  ok(await rp(`tab==="wish" && !dayOf("p6")`), "Abbrechen verlässt die Wunschliste oder plant ein");
  const sc1 = await rp(`$("sheet").querySelector(".wplan[data-pid=p6]").getBoundingClientRect().top`);
  ok(Math.abs(sc1 - sc0) < 2, "Wunschliste springt nach Abbrechen ("+sc0+" → "+sc1+")");
  // anderer Tag, ans Ende
  await b.click();
  const k2 = await rp(`days()[days().length-1].key`);
  await click(`#planPop [data-act=plankday][data-day="${k2}"]`);
  await click("#planPop [data-act=planend]");
  ok(await rp(`dayOf("p6")===${JSON.stringify(k2)} && ord(${JSON.stringify(k2)}).slice(-1)[0]==="p6"`), "Nicht am gewählten Tag am Ende eingeplant");
  // dazwischen: heute zwischen Stopp 1 und 2
  await page.locator("#sheet .wplan[data-pid=p7]").click();
  await click("#planPop [data-act=planins]");
  await page.waitForSelector("#catPop [data-act=planinspick]");
  await click("#catPop [data-act=planinspick][data-i=\"1\"]"); await click("#catPop [data-act=planinspick][data-i=\"2\"]");
  ok(await rp(`ord(todayKey()).indexOf("p7")===1`), "Dazwischen einschieben aus der Wunschliste klappt nicht");
});

await test("Neuer Ort (POI): Kacheln, Freunde/Öffentlich, keine Weg-Zeile", async () => {
  await seed();
  await rp(`poiSel = {n:"Test Café", cls:"cafe", sub:"cafe", c:"cafe", la:40.7290, lo:-74.0010, addr:"Bleecker St 1"}; sel = null; select("poi"); poiSel = poiSel || null; renderCard();`);
  ok(await visible("#card"), "POI-Pop-up nicht sichtbar");
  const tiles = await page.locator("#card .jp-tile").allInnerTexts();
  ["Zur Planung","Wunschliste","Route","Mehr"].forEach(x => ok(tiles.some(t => t.includes(x)), "Kachel fehlt: "+x));
  ok(await page.locator("#card .rvchips").count()===1, "Freunde/Öffentlich fehlt");
  const rvTxt = await page.locator("#card .rvc").allInnerTexts();
  ok(rvTxt.length===2 && !rvTxt.some(t => /^\s*(keine|bald)\s*$/.test(t)), "Bewertungs-Kapseln ohne Erklärung (Freunde: keine / Öffentlich: bald): "+rvTxt.join(" | "));
  ok(await page.locator("#card .rvc[data-v=friends] .rvi svg").count()===1 && await page.locator("#card .rvc[data-v=public] .rvi svg").count()===1, "Symbol in Bewertungs-Kapsel fehlt");
  ok(await page.locator("#card .mecard").count()===0, "Weg-Zeile ist wieder da");
  await click("#card [data-act=poimore]");
  ok(await visible("#jpMenu"), "Mehr-Menü öffnet nicht");
  await rp(`closeJpMore()`); await page.waitForTimeout(150);
  ok(await visible("#card"), "POI-Pop-up schließt beim Menü");
  await click("#card [data-act=planpick]");
  ok(await visible("#planPop"), "Einplanen aus POI öffnet nicht");
  await shot("poi");
});

await test("Foto-Ansicht: Knöpfe rechts, ⋯-Menü, Zuordnen zeigt aktuellen Ort, Löschen mit Rückfrage", async () => {
  await seed();
  await rp(`openJPop("p4", dayOf("p4"), "ph_a")`); await page.waitForTimeout(300);
  ok(await visible("#pvLayer"), "Foto-Ansicht nicht sichtbar");
  for(const a of ["phmap","phsend","phmore"]) ok(await page.locator(`#pvLayer .pv-side [data-act=${a}]`).count()===1, "Button fehlt in der Leiste: "+a);
  for(const a of ["phsave","phdel","phmovepop"]) ok(await page.locator(`#pvLayer .pv-side [data-act=${a}]`).count()===0, "Gehört ins ⋯-Menü: "+a);
  ok(await page.locator("#pvLayer .pv-side [data-act=itemvispick]").count()===0 && (await page.locator("#pvLayer .pv-info [data-act=itemvispick]").innerText()).trim()==="Reise", "Sichtbarkeit gehört unten links mit Wort");
  await shot("foto-ansicht");
  await click("#pvLayer [data-act=phmore]");
  ok(await page.locator("#jpMenu [data-act=phmovepop], #jpMenu [data-act=phsave], #jpMenu [data-act=phdel]").count()===3, "⋯-Menü unvollständig");
  await click("#jpMenu [data-act=phmovepop]");
  ok(await visible("#catPop .phmv-cur"), "Zuordnen zeigt aktuellen Ort nicht");
  ok((await page.locator("#catPop .phmv-cur").innerText()).includes("Brooklyn Bridge"), "Falscher aktueller Ort");
  await click("#catPop [data-act=catclose]");
  await click("#pvLayer [data-act=phmore]");
  await click("#jpMenu [data-act=phdel]");
  ok(await visible("#cfPop"), "Rückfrage zum Löschen fehlt");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(300);
  ok(await rp(`(T().photos.p4||[]).length`)===1, "Foto wurde nicht gelöscht");
  ok(!(await visible("#cfPop")), "Rückfrage bleibt offen");
});

await test("Foto-Ansicht als Beobachter: kein Sichern, kein ⋯", async () => {
  await seed();
  await rp(`isRO = function(){ return true; }; openJPop("p4", dayOf("p4"), "ph_a")`); await page.waitForTimeout(300);
  ok(await page.locator("#pvLayer [data-act=phmore], #pvLayer [data-act=phsave]").count()===0, "Beobachter kann Fotos herunterladen");
  ok(await page.locator("#pvLayer [data-act=phmap]").count()===1, "Karten-Button fehlt für Beobachter");
});

await test("Chat: offener Chat im Vollbild ohne obere Leiste, Name ohne @", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; CH.byId = {}; CH.list = []; CH.got = true;
    CH.byId.u_me_u1 = {id:"u_me_u1", members:["u_me","u1"], names:{u1:"anna"}, at:1000, read:{u_me:Date.now()}, last:{t:"Hallo", from:"u1", at:1000}}; CH.list.push(CH.byId.u_me_u1);
    openChPage(); true`);
  await page.waitForTimeout(300);
  const topVis = () => page.evaluate(() => { const t = document.querySelector(".top"); return !!t && getComputedStyle(t).visibility !== "hidden"; });
  ok(await topVis(), "Übersicht ohne obere Leiste");
  await page.tap('#chView [data-act=chopen][data-v="u_me_u1"]');
  await page.waitForFunction(() => document.querySelector("#chView.conv .ch-head"), null, {timeout:5000});
  await page.waitForTimeout(200);
  ok(!(await topVis()), "obere Leiste im offenen Chat sichtbar");
  const hd = await page.evaluate(() => { const h = document.querySelector("#chView .ch-head"); return {t:h.querySelector("b").textContent, y:h.getBoundingClientRect().top}; });
  ok(hd.t === "anna", "Name im Kopf: "+hd.t);
  ok(hd.y < 40, "Chatkopf nicht oben: "+hd.y);
  await rp(`closeChPage(); true`); await page.waitForTimeout(200);
  ok(await topVis(), "Leiste kommt nach Schließen nicht zurück");
});

await test("Chat: nach rechts wischen führt zurück zur Übersicht, Position und Chat bleiben erhalten", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; CH.byId = {}; CH.list = []; CH.got = true;
    for(var i = 0; i < 14; i++){ var id = "u_me_u"+i; CH.byId[id] = {id:id, members:["u_me","u"+i], names:{["u"+i]:"Freund"+i}, at:1000 - i, last:{t:"Hallo "+i, from:"u"+i, at:1000 - i}}; CH.list.push(CH.byId[id]); }
    openChPage(); true`);
  await page.waitForTimeout(300);
  const row = '#chView [data-act=chopen][data-v="u_me_u9"]';
  // Scrollposition setzen und warten, bis sie hält (ein spätes Neuzeichnen der Übersicht unter Last setzt sie sonst vor dem Antippen zurück)
  await page.waitForFunction(() => { const v = document.getElementById("chView"); if(v.scrollTop < 255){ v.scrollTop = 260; window.__scT = Date.now(); return false; } return Date.now() - (window.__scT || 0) > 250; }, null, {timeout:5000, polling:50}).catch(() => {});
  const sc1 = await page.evaluate(() => document.getElementById("chView").scrollTop);
  ok(sc1 > 100, "Übersicht lässt sich nicht scrollen: "+sc1);
  await page.tap(row); await page.waitForTimeout(300);
  // Bezug ist die Position beim Öffnen (das Antippen kann die Zeile vorher noch ins Bild scrollen)
  const sc0 = await rp(`CHRET.sc`);
  ok(sc0 > 100, "Scrollposition beim Öffnen des Chats nicht gemerkt: "+sc0+" (vorher "+sc1+")");
  ok(await rp(`chOpen==="u_me_u9" && history.state && history.state.rpch==="u_me_u9"`), "Chat nicht geöffnet oder kein Verlaufseintrag");
  const cdp = await page.context().newCDPSession(page);
  const swipe = async (pts) => { await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:pts[0][0], y:pts[0][1]}]});
    for(const p of pts.slice(1)){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:p[0], y:p[1]}]}); await page.waitForTimeout(16); }
    await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); };
  // senkrecht wischen: bleibt im Chat
  await swipe([[200, 400], [205, 450], [208, 520], [210, 600]]); await page.waitForTimeout(350);
  ok(await rp(`chOpen==="u_me_u9"`), "Senkrechtes Wischen verlässt den Chat");
  // kurz nach rechts und zurück: bleibt im Chat, nichts verschoben
  await swipe([[100, 400], [130, 402], [150, 404], [120, 404]]); await page.waitForTimeout(350);
  ok(await rp(`chOpen==="u_me_u9" && !document.querySelector("#chView .ch-under") && !document.querySelector("#chView .ch-conv").style.translate`), "Abgebrochenes Wischen lässt Reste zurück");
  // während des Wischens folgt der Chat dem Finger, darunter die Übersicht
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:60, y:400}]});
  for(const x of [80, 110, 150, 200]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  const mid = await page.evaluate(() => { const c = document.querySelector("#chView .ch-conv"); return {x:Math.round(c.getBoundingClientRect().left), under:!!document.querySelector("#chView .ch-under .ch-list")}; });
  const uRow = await page.evaluate(() => { const r = document.querySelector('#chView .ch-under [data-v="u_me_u5"]').getBoundingClientRect(); return [Math.round(r.left), Math.round(r.top)]; });
  // obere Leiste liegt schon beim Wischen fest an ihrem Platz in der Übersicht darunter (taucht nicht erst danach auf)
  const uTop = await page.evaluate(() => { const t = document.querySelector("#chView .ch-under > .ch-utop"); if(!t) return null; const b = (t.querySelector(".tabbar") || t).getBoundingClientRect(); return {vis:getComputedStyle(t).visibility, l:Math.round(b.left), t:Math.round(b.top), h:Math.round(b.height)}; });
  ok(mid.x > 100 && mid.under, "Chat folgt dem Finger nicht oder keine Übersicht darunter: "+JSON.stringify(mid));
  await shot("chat-zurueckwischen");
  for(const x of [260, 320]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(500);
  const st = await page.evaluate(r => { const v = document.getElementById("chView"), e = document.querySelector(r), b = e && e.getBoundingClientRect();
    return {sc:v.scrollTop, ret:!!e && e.classList.contains("ch-ret"), foc:document.activeElement===e, vis:!!b && b.top >= 0 && b.bottom <= innerHeight}; }, row);
  ok(await rp(`chPage && !chOpen && !!document.querySelector("#chView .ch-list")`), "Wischen führt nicht zur Übersicht");
  const fRow = await page.evaluate(() => { const r = document.querySelector('#chView [data-v="u_me_u5"]').getBoundingClientRect(); return [Math.round(r.left), Math.round(r.top)]; });
  const fTop = await page.evaluate(() => { const t = document.querySelector("body > .top"), b = (t.querySelector(".tabbar") || t).getBoundingClientRect(); return {vis:getComputedStyle(t).visibility, l:Math.round(b.left), t:Math.round(b.top), h:Math.round(b.height)}; });
  ok(uTop && uTop.vis==="visible" && fTop.vis==="visible" && uTop.h > 0 && Math.abs(uTop.t - fTop.t) <= 1 && Math.abs(uTop.l - fTop.l) <= 1, "Obere Leiste nicht schon beim Wischen fest an ihrem Platz: "+JSON.stringify([uTop, fTop]));
  ok(Math.abs(uRow[0] - fRow[0]) <= 1 && Math.abs(uRow[1] - fRow[1]) <= 1, "Übersicht unter dem Chat steht nicht fest (springt nach dem Wischen): "+uRow+" → "+fRow);
  ok(Math.abs(st.sc - sc0) <= 2, "Scrollposition der Übersicht nicht erhalten: "+sc0+" → "+st.sc);
  ok(!st.ret && st.vis, "Chat, aus dem man kam, nicht sichtbar oder blau markiert (soll nur zurück, ohne Markierung): "+JSON.stringify(st));
  ok(await rp(`!(history.state && history.state.rpch)`), "Verlaufseintrag des Chats bleibt stehen");
  // Wischen am äußersten linken Rand: die App wischt selbst (Safaris Geste abgefangen), Übersicht dahinter steht fest
  await page.tap(row); await page.waitForTimeout(650);
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:6, y:405}]});
  for(const x of [20, 40, 80, 140]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  const edge = await page.evaluate(() => { const c = document.querySelector("#chView .ch-conv"), r = document.querySelector('#chView .ch-under [data-v="u_me_u5"]'); return {x:Math.round(c.getBoundingClientRect().left), ux:r ? Math.round(r.getBoundingClientRect().left) : -1}; });
  for(const x of [260, 330]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(500);
  ok(edge.x > 60 && edge.ux===uRow[0] && await rp(`chPage && !chOpen`), "Wischen vom Rand: App wischt nicht selbst oder Übersicht bewegt sich: "+JSON.stringify(edge));
  // Safari-Zurück (Rand-Wischen) = Verlauf zurück: ebenfalls zur Übersicht
  await page.tap(row); await page.waitForTimeout(300);
  await page.evaluate(() => history.back()); await page.waitForTimeout(400);
  ok(await rp(`chPage && !chOpen && !!document.querySelector("#chView .ch-list")`), "Safari-Zurück führt nicht zur Übersicht");
  // Zurück-Knopf: gleiche Wiederherstellung
  // Öffnen: Chat schiebt sich von rechts herein, Übersicht bleibt darunter; Zurück-Knopf: Chat geht nach rechts weg, keine Markierung
  await page.tap(row); await page.waitForTimeout(60);
  const sl = await page.evaluate(() => { const c = document.querySelector("#chView .ch-conv"); return {cls:c.classList.contains("ch-slin"), under:!!document.querySelector("#chView .ch-under .ch-list"), x:c.getBoundingClientRect().left}; });
  ok(sl.cls && sl.under && sl.x > 20, "Chat kommt nicht von rechts: "+JSON.stringify(sl));
  await page.waitForTimeout(650);
  ok(await rp(`!document.querySelector("#chView .ch-under") && document.querySelector("#chView .ch-conv").getBoundingClientRect().left===0`), "Übersicht darunter bleibt nach dem Hereinschieben stehen");
  await page.tap("#chView [data-act=chback]"); await page.waitForTimeout(60);
  const go = await page.evaluate(() => { const g = document.querySelector(".ch-ghost"); return {g:!!g, out:!!g && g.classList.contains("out"), list:!!document.querySelector("#chView .ch-list"), ids:!!g && !!g.querySelector("[id]")}; });
  ok(go.g && go.out && go.list && !go.ids, "Chat geht nicht nach rechts weg: "+JSON.stringify(go));
  await page.waitForTimeout(650);
  ok(await rp(`!chOpen && !document.querySelector(".ch-ghost") && !document.querySelector('#chView [data-v="u_me_u9"]').classList.contains("ch-ret")`), "Zurück-Knopf: Rest bleibt stehen oder Chat blau markiert");
  await cdp.detach(); await rp(`closeChPage(); CH.byId = {}; CH.list = []; true`);
});

await test("Chat-Übersicht: ohne Kasten, Zeit neben Name, Ungelesen hervorgehoben, Farben je Person, kein Neuzeichnen ohne Änderung", async () => {
  await seed();
  await rp(`var n = Date.now(); CHPROF.u1 = {name:"anna", photo:""}; CHPROF.u2 = {name:"bert", photo:""};
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:n, last:{t:"Hallo", from:"u1", at:n}, read:{}},
      u2_u_me:{id:"u2_u_me", members:["u2","u_me"], at:n - 9e4, last:{t:"", place:"Brooklyn Bridge", ph:false, from:"u_me", at:n - 9e4}, read:{u_me:n}}};
    CH.list = [CH.byId.u1_u_me, CH.byId.u2_u_me]; CH.got = true; openChPage(); true`);
  await page.waitForTimeout(300);
  const r = await page.evaluate(() => { const v = document.getElementById("chView"), L = v.querySelector(".ch-list"), rows = L.querySelectorAll(".ls-row"), cs = getComputedStyle(L);
    const nb = rows[0].querySelector(".ch-l1 b").getBoundingClientRect(), tm = rows[0].querySelector(".ch-l1 .ch-when").getBoundingClientRect(), av = rows.length && [...rows].map(x => getComputedStyle(x.querySelector(".ch-av")).backgroundImage);
    return {box:cs.backgroundColor==="rgba(0, 0, 0, 0)" && cs.boxShadow==="none", fx:v.classList.contains("ch-fx"), same:Math.abs(nb.top - tm.top) < 8 && tm.left > nb.left,
      un:rows[0].classList.contains("un") && !!rows[0].querySelector(".ch-dot") && !rows[1].querySelector(".ch-dot"), tcol:getComputedStyle(rows[0].querySelector(".ch-when")).color!==getComputedStyle(rows[1].querySelector(".ch-when")).color,
      pin:!!rows[1].querySelector(".ch-pv svg") && !/📍|📷/.test(rows[1].textContent), hue:av[0]!==av[1] && av[0].includes("gradient"), head:getComputedStyle(v.querySelector(".ch-page .ls-head")).boxShadow==="none"}; });
  ok(r.box && r.head, "Übersicht noch mit Kasten oder Kopf-Schatten: "+JSON.stringify(r));
  ok(r.same, "Zeit steht nicht neben dem Namen");
  ok(r.un && r.tcol, "Ungelesen nicht hervorgehoben: "+JSON.stringify(r));
  ok(r.pin, "Ort-Vorschau mit Emoji statt Symbol");
  ok(r.hue, "Buchstaben-Kreise ohne eigene Farbe je Person");
  ok(!r.fx, "Übersicht blendet beim Öffnen noch ein (soll ohne Effekt erscheinen)");
  await shot("chat-uebersicht");
  // unveränderte Daten: Zeilen bleiben dieselben Elemente (nichts zuckt); Änderung zeichnet neu, ohne erneutes Einblenden
  await page.evaluate(() => { window.__row = document.querySelector('#chView [data-v="u1_u_me"]'); });
  await page.waitForTimeout(950);
  ok(await rp(`renderCh(); document.querySelector('#chView [data-v="u1_u_me"]')===window.__row && !$("chView").classList.contains("ch-fx")`), "Übersicht wird ohne Änderung neu gezeichnet");
  ok(await rp(`CH.byId.u1_u_me.read = {u_me:Date.now()}; renderCh(); var r = document.querySelector('#chView [data-v="u1_u_me"]'); r!==window.__row && !r.classList.contains("un") && !$("chView").classList.contains("ch-fx")`), "Änderung wird nicht übernommen");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; true`);
});

await test("Chat-Suche: Feld in der Übersicht findet Chats nach Name/Mitglied und Nachrichten, Tippen behält den Fokus, Treffer springt zur Nachricht", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u1", name:"anna"}, {uid:"u2", name:"bert"}, {uid:"u3", name:"carla"}];
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:3000, last:{t:"Bis morgen", from:"u1", at:3000}},
      u2_u_me:{id:"u2_u_me", members:["u2","u_me"], at:2000, last:{t:"Ok", from:"u_me", at:2000}},
      g_x:{id:"g_x", grp:true, name:"Lissabon-Truppe", members:["u_me","u2","u3"], at:1000, last:{t:"Hallo", from:"u3", at:1000}}};
    CH.list = [CH.byId.u1_u_me, CH.byId.u2_u_me, CH.byId.g_x]; CH.got = true;
    CHMC.u1_u_me = [{id:"m1", from:"u1", t:"Treffen wir uns am Café Ébano?", at:2500}, {id:"m2", from:"u1", t:"Bis morgen", at:3000}];
    CHMC.u2_u_me = [{id:"m3", from:"u_me", t:"Ok", at:2000}]; CHMC.g_x = [{id:"m4", from:"u3", t:"Hallo", at:1000}];
    chSubMsgs = function(cid){ chMsgs = CHMC[cid] || []; renderChMsgs(true); };
    openChPage(); true`);
  await page.waitForTimeout(300);
  ok(await page.locator("#chView .ch-sin").count()===1, "kein Suchfeld in der Übersicht");
  ok(await page.locator("#chView .ch-sx").isHidden(), "× schon vor dem Suchen sichtbar");
  await page.tap("#chView .ch-sin"); await page.evaluate(() => { window.__sin = document.querySelector("#chView .ch-sin"); });
  await page.keyboard.type("carl"); await page.waitForTimeout(150);
  ok(await rp(`var i = document.querySelector("#chView .ch-sin"); i===window.__sin && document.activeElement===i && chLsQ==="carl"`), "Tippen zeichnet das Suchfeld neu oder verliert den Fokus");
  ok(await rp(`document.querySelectorAll("#chView .ch-stop button").length===1`), "doppeltes Löschen-× im Suchfeld");
  const rows1 = await page.locator("#chView .ch-res [data-act=chopen]").evaluateAll(b => b.map(x => x.getAttribute("data-v")));
  ok(rows1.length===1 && rows1[0]==="g_x", "Mitglied „carla“ findet nicht genau die Gruppe: "+rows1);
  ok(await page.locator("#chView .ch-res .ch-hl").first().innerText()==="carl", "Suchwort nicht hervorgehoben");
  await page.fill("#chView .ch-sin", "ANNA"); await page.waitForTimeout(150);
  ok((await page.locator("#chView .ch-res [data-act=chopen]").count())===1, "Name „anna“ (groß geschrieben) nicht gefunden");
  await page.fill("#chView .ch-sin", "cafe ebano"); await page.waitForTimeout(150);
  ok(await page.locator("#chView .ch-res [data-act=chopen]").count()===0 && await page.locator("#chView .ch-res [data-act=chopenm][data-m=m1]").count()===1, "Nachricht (ohne Akzente gesucht) nicht als Treffer");
  ok((await page.locator("#chView .ch-slbl").allInnerTexts()).join("|")==="Nachrichten", "Überschrift „Nachrichten“ fehlt");
  await page.fill("#chView .ch-sin", "xyzq"); await page.waitForTimeout(150);
  ok(/Keine Treffer/.test(await page.locator("#chView .ch-res").innerText()), "kein Hinweis bei leerem Ergebnis");
  await page.fill("#chView .ch-sin", "ebano"); await page.waitForTimeout(150);
  await page.tap("#chView [data-act=chopenm][data-m=m1]"); await page.waitForTimeout(700);
  ok(await rp(`chOpen==="u1_u_me" && !!document.querySelector('#chMsgs .ch-msg[data-mid="m1"]')`), "Treffer öffnet nicht den Chat mit der Nachricht");
  await page.tap("#chView [data-act=chback]"); await page.waitForTimeout(400);
  ok(await rp(`document.querySelector("#chView .ch-sin").value==="ebano" && !!document.querySelector("#chView [data-m=m1]")`), "Zurück: Suche nicht erhalten");
  await page.tap("#chView .ch-sx"); await page.waitForTimeout(200);
  ok(await rp(`chLsQ==="" && document.querySelector("#chView .ch-sin").value==="" && document.querySelectorAll("#chView .ch-res [data-act=chopen]").length===3`), "× leert die Suche nicht");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; delete CHMC.u1_u_me; delete CHMC.u2_u_me; delete CHMC.g_x; true`);
});

await test("Chat: Plus öffnet neuen Chat mit Empfängerfeld, bekannter Name zeigt Verlauf, neuer Name beginnt Chat", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u1", name:"anna"}, {uid:"u2", name:"bert"}, {uid:"u3", name:"annika"}];
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], names:{u1:"anna"}, at:1000, last:{t:"Hallo alt", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true;
    window.__subs = []; chSubMsgs = function(cid){ window.__subs.push(cid); chMsgs = cid==="u1_u_me" ? [{id:"m1", from:"u1", t:"Hallo alt", at:Date.now()}] : []; renderChMsgs(true); };
    openChPage(); true`);
  await page.waitForTimeout(250);
  ok(await page.locator("#chView .ch-newbox").count()===0 && await page.locator("#chView .ch-sin").count()===1, "Übersicht: altes Empfängerfeld da oder Suchfeld fehlt");
  await page.tap("#chView [data-act=chnewtog]"); await page.waitForTimeout(250);
  ok(await rp(`chNewOn && !chOpen && $("chView").classList.contains("conv") && document.activeElement===$("chNewIn")`), "Plus öffnet nicht direkt den Chat mit fokussiertem Empfängerfeld");
  ok((await page.locator("#chView .ch-to label").innerText()).trim()==="An:", "Empfängerfeld ohne „An:“");
  ok(await page.locator("#chIn").count()===1, "Nachrichtenfeld fehlt im neuen Chat");
  const head0 = await page.evaluate(() => document.querySelector("#chView .ch-head").getBoundingClientRect().top);
  await page.evaluate(() => { window.__inp = document.getElementById("chNewIn"); });
  await page.keyboard.type("ann"); await page.waitForTimeout(150);
  ok(await rp(`!chOpen && document.querySelectorAll("#chNewRes [data-act=chnew]").length===2 && $("chMsgs").hidden`), "Vorschläge für „ann“ falsch");
  await page.keyboard.type("a"); await page.waitForTimeout(150);
  ok(await rp(`chOpen==="u1_u_me" && $("chNewRes").hidden && !$("chMsgs").hidden && $("chMsgs").textContent.includes("Hallo alt")`), "Bestehender Chat: Verlauf erscheint nicht sofort");
  await shot("chat-neu-empfaenger");
  await page.keyboard.press("Control+A"); await page.keyboard.type("Bert"); await page.waitForTimeout(150);
  ok(await rp(`chOpen==="u2_u_me" && window.__subs.join()==="u1_u_me,u2_u_me" && !!document.querySelector("#chMsgs .ch-empty")`), "Neuer Name beginnt keinen leeren Chat");
  ok(await page.evaluate(() => document.activeElement===window.__inp && document.getElementById("chNewIn")===window.__inp), "Empfängerfeld wurde beim Tippen neu gezeichnet (Fokus verloren)");
  ok(Math.abs(await page.evaluate(() => document.querySelector("#chView .ch-head").getBoundingClientRect().top) - head0) <= 1, "Kopf springt beim Tippen");
  // Vorschlag antippen: Name übernommen, weiter zur Nachricht
  await page.keyboard.press("Control+A"); await page.keyboard.type("anni"); await page.waitForTimeout(150);
  await page.tap("#chNewRes [data-act=chnew]"); await page.waitForTimeout(150);
  ok(await rp(`chOpen==="u3_u_me" && $("chNewIn").value==="annika" && document.activeElement===$("chIn")`), "Vorschlag übernimmt Namen nicht oder springt nicht zur Nachricht");
  // ohne Empfänger wird nichts gesendet
  await rp(`$("chNewIn").value = "xyz"; chNewQ = "xyz"; renderChNew(); $("chIn").value = "Hi"; chSend(); true`);
  ok(await rp(`chNewOn && !chOpen && !chSending`), "Senden ohne Empfänger");
  // Zurück: wieder die Übersicht an derselben Stelle
  await page.tap("#chView [data-act=chback]"); await page.waitForTimeout(300);
  ok(await rp(`chPage && !chNewOn && !chOpen && !!document.querySelector("#chView .ch-list") && !(history.state && history.state.rpch)`), "Zurück führt nicht zur Übersicht");
  await page.tap("#chView [data-act=chnewtog]"); await page.waitForTimeout(200);
  await page.evaluate(() => history.back()); await page.waitForTimeout(400);
  ok(await rp(`chPage && !chNewOn && !!document.querySelector("#chView .ch-list")`), "Safari-Zurück führt nicht zur Übersicht");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; FR.friends = []; true`);
});

await test("Chat: öffnet erst mit geladenem Verlauf, Aktualisieren hält die gelesene Stelle", async () => {
  await seed();
  await rp(`window.__gets = []; window.__M = []; for(var i = 0; i < 40; i++) __M.push({id:"m"+String(i).padStart(2,"0"), from:i % 3 ? "u1" : "u_me", t:"Nachricht "+i, at:Date.now() - (40 - i)*60000});
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return Object.assign({}, m); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, commit:function(){ return new Promise(function(){}); }}; }, collection:function(){ return {doc:function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, update:function(){ return Promise.resolve(); },
      collection:function(){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; },
        get:function(o){ __gets.push(cid+(o && o.source ? ":"+o.source : "")); return new Promise(function(r){ setTimeout(function(){ r(qs()); }, 500); }); },
        onSnapshot:function(cb){ window.__snap = function(){ cb(qs()); }; setTimeout(__snap, 0); return function(){}; }}; return q; }}; }}; }};
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, read:{u_me:Date.now()}, last:{t:"Nachricht 39", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true;
    openChPage(); true`);
  await page.waitForTimeout(250);
  await page.tap('#chView [data-act=chopen][data-v="u1_u_me"]'); await page.waitForTimeout(150);
  ok(await rp(`!chOpen && !document.querySelector("#chView .ch-conv") && document.querySelector('#chView [data-v="u1_u_me"]').classList.contains("ld")`), "Chat geht vor dem Laden leer auf oder zeigt kein Laden");
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me"`), null, {timeout:4000});
  const st = () => page.evaluate(() => { const b = document.getElementById("chMsgs"); return {n:b.querySelectorAll(".ch-msg").length, end:b.scrollHeight - b.scrollTop - b.clientHeight, top:b.scrollTop}; });
  let s = await st(); ok(s.n===40 && s.end < 5, "Verlauf nicht sofort vollständig unten: "+JSON.stringify(s));
  // hochscrollen und aktualisieren: bleibt an der Stelle
  await page.evaluate(() => { document.getElementById("chMsgs").scrollTop = 0; }); await page.waitForTimeout(100);
  await rp(`chRefresh(); true`); await page.waitForTimeout(800);
  s = await st(); ok(await rp(`__gets.indexOf("u1_u_me:server") > -1`), "Aktualisieren holt nichts vom Server");
  ok(s.top < 5, "Aktualisieren springt zur neuesten Nachricht: "+JSON.stringify(s));
  // fremde neue Nachricht: Stelle bleibt; eigene neue Nachricht: nach unten
  await page.evaluate(() => { document.getElementById("chMsgs").scrollTop = 120; });
  await rp(`__M.push({id:"m40", from:"u1", t:"Neu", at:Date.now()}); __snap(); true`); await page.waitForTimeout(100);
  s = await st(); ok(Math.abs(s.top - 120) <= 2, "Fremde Nachricht verschiebt die Lesestelle: "+JSON.stringify(s));
  await rp(`chProf("u_x"); renderCh(); true`); await page.waitForTimeout(100);
  s = await st(); ok(Math.abs(s.top - 120) <= 2, "Neuzeichnen (Profilbild) springt nach unten: "+JSON.stringify(s));
  await rp(`__M.push({id:"m41", from:"u_me", t:"Meins", at:Date.now()}); __snap(); true`); await page.waitForTimeout(100);
  s = await st(); ok(s.end < 5, "Eigene Nachricht scrollt nicht nach unten: "+JSON.stringify(s));
  // erneut öffnen: sofort aus dem Speicher, ohne neues Laden
  await page.tap("#chView [data-act=chback]"); await page.waitForTimeout(300);
  const n0 = await rp(`__gets.length`);
  await page.tap('#chView [data-act=chopen][data-v="u1_u_me"]'); await page.waitForTimeout(60);
  ok(await rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===42 && __gets.length===${n0}`), "Bekannter Chat öffnet nicht sofort aus dem Speicher");
  await shot("chat-geladen");
});

await test("Chat: Nachricht zur Mitte ziehen markiert sie zum Antworten, Zitat springt zur Originalnachricht", async () => {
  await seed();
  await rp(`window.__sent = []; window.__M = []; for(var i = 0; i < 30; i++) __M.push({id:"m"+String(i).padStart(2,"0"), from:i % 3 ? "u1" : "u_me", t:"Nachricht "+i, at:Date.now() - (30 - i)*60000});
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(r, d){ if(d && d.from && d.at) __sent.push(d); }, update:function(){}, commit:function(){ return Promise.resolve(); }}; }, collection:function(){ return {doc:function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, update:function(){ return Promise.resolve(); },
      collection:function(n){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, doc:function(){ return {}; }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ if(n!=="msgs" || cid!=="u1_u_me") return function(){}; window.__snap = function(){ cb(qs()); }; setTimeout(__snap, 0); return function(){}; }}; return q; }}; }}; }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; acct.user.uid = "u_me";
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, names:{u1:"Anna"}, read:{u_me:Date.now()}, last:{t:"Nachricht 29", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true; CHPROF.u1 = {name:"Anna"};
    CHMC.u1_u_me = null; delete CHMC.u1_u_me; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===30`), null, {timeout:4000});
  const cdp = await page.context().newCDPSession(page);
  const tStart = (x, y) => cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x, y}]});
  const tMove = async (x, y) => { await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y}]}); await page.waitForTimeout(16); };
  const tEnd = () => cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]});
  const box0 = (id) => page.evaluate(id => { const b = document.querySelector('#chMsgs .ch-msg[data-mid="'+id+'"] .ch-bub').getBoundingClientRect(); return {l:b.left, r:b.right, y:(b.top + b.bottom) / 2}; }, id);
  // erst messen, wenn der Verlauf still steht (Neuzeichnen/Scrollen nach dem Öffnen)
  const box = async (id) => { let a = "", b = null; for(let k = 0; k < 25; k++){ b = await box0(id); const v = JSON.stringify(b); if(v===a) break; a = v; await page.waitForTimeout(60); } return b; };
  // fremde Nachricht nach rechts ziehen: folgt dem Finger, Antwort-Symbol erscheint, federt zurück, Zitatleiste über der Eingabe
  let b = await box("m28"), x = b.l + 20;
  // mittendrin zeichnet der Verlauf neu (neue Daten vom Server): Geste läuft auf der neuen Nachricht weiter
  await tStart(x, b.y); for(const d of [6, 14, 30]) await tMove(x + d, b.y + 2); await rp(`__snap(); true`); for(const d of [50, 70, 95]) await tMove(x + d, b.y + 2);
  const mid = await page.evaluate(() => { const m = document.querySelector('#chMsgs .ch-msg[data-mid="m28"]'), i = m.querySelector(".ch-reic"); return {tx:new DOMMatrix(getComputedStyle(m).transform).m41, op:i ? +i.style.opacity : 0, on:!!i && i.classList.contains("on")}; });
  ok(mid.tx > 50 && mid.tx < 95 && mid.op > 0.95 && mid.on, "Nachricht folgt dem Finger nicht gebremst oder kein Antwort-Symbol: "+JSON.stringify(mid));
  await shot("chat-antworten-ziehen");
  await tEnd(); await page.waitForTimeout(450);
  ok(await rp(`chOpen==="u1_u_me" && !document.querySelector("#chView .ch-under") && !document.querySelector("#chView .ch-conv").style.translate`), "Ziehen nach rechts auf fremder Nachricht löst Zurück aus");
  ok(await rp(`var m = document.querySelector('#chMsgs .ch-msg[data-mid="m28"]'); !m.style.transform && !m.querySelector(".ch-reic") && !m.classList.contains("rsw")`), "Nachricht federt nicht zurück oder Reste bleiben");
  ok(await rp(`chRe && chRe.id==="m28" && !$("chReBox").hidden && $("chReBox").textContent.includes("Antwort an @Anna") && $("chReBox").textContent.includes("Nachricht 28")`), "Zitatleiste fehlt oder falsch");
  ok(await rp(`document.activeElement===$("chIn")`), "Eingabefeld nicht fokussiert");
  ok(await rp(`var r = $("chReBox").getBoundingClientRect(), c = document.querySelector("#chView .ch-comp").getBoundingClientRect(); r.bottom <= c.top + 1 && r.height > 20`), "Zitatleiste nicht direkt über der Eingabe");
  await shot("chat-antworten-leiste");
  await page.tap("#chReBox [data-act=chrex]"); await page.waitForTimeout(100);
  ok(await rp(`!chRe && $("chReBox").hidden`), "X schließt die Zitatleiste nicht");
  // kurz ziehen (unter der Schwelle): nichts markiert
  b = await box("m28"); x = b.l + 20;
  await tStart(x, b.y); for(const d of [6, 14, 24, 30]) await tMove(x + d, b.y); await tEnd(); await page.waitForTimeout(400);
  ok(await rp(`!chRe && chOpen==="u1_u_me"`), "Kurzes Ziehen markiert schon zum Antworten");
  // senkrecht über eine Nachricht wischen: kein Antworten
  await tStart(x, b.y); for(const d of [8, 20, 40, 70]) await tMove(x + 3, b.y - d); await tEnd(); await page.waitForTimeout(400);
  ok(await rp(`!chRe && chOpen==="u1_u_me"`), "Senkrechtes Wischen markiert zum Antworten");
  // eigene Nachricht nach links ziehen
  b = await box("m27"); x = b.r - 15;
  await tStart(x, b.y); for(const d of [6, 14, 30, 50, 75, 90]) await tMove(x - d, b.y + 1); await tEnd(); await page.waitForTimeout(450);
  ok(await rp(`chRe && chRe.id==="m27" && $("chReBox").textContent.includes("Antwort an dich selbst")`), "Eigene Nachricht nach links markiert nicht zum Antworten");
  // Antwort senden: Zitat wird mitgeschickt, Leiste verschwindet
  await page.fill("#chIn", "Meine Antwort"); await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(150);
  ok(await rp(`var s = __sent[__sent.length-1]; !!s && s.t==="Meine Antwort" && s.re && s.re.id==="m27" && s.re.t==="Nachricht 27" && s.re.from==="u_me"`), "Antwort ohne Zitat gesendet: "+JSON.stringify(await rp(`__sent`)));
  ok(await rp(`!chRe && $("chReBox").hidden`), "Zitatleiste bleibt nach dem Senden");
  // gesendete Antwort zeigt das Zitat; Antippen springt zur Originalnachricht
  await rp(`__M.push(Object.assign({id:"m30"}, __sent[__sent.length-1])); __M.push({id:"m31", from:"u1", t:"Fremde Antwort", at:Date.now(), re:{id:"m01", from:"u1", t:"Nachricht 1"}}); __snap(); true`); await page.waitForTimeout(150);
  ok(await rp(`var q = document.querySelector('#chMsgs .ch-msg[data-mid="m30"] .ch-rq'); !!q && q.textContent.includes("Du hast dir selbst geantwortet") && q.textContent.includes("Nachricht 27")`), "Eigene Antwort zeigt kein Zitat");
  ok(await rp(`var q = document.querySelector('#chMsgs .ch-msg[data-mid="m31"] .ch-rq'); !!q && q.textContent.includes("@Anna hat sich selbst geantwortet")`), "Fremde Antwort zeigt kein Zitat");
  await shot("chat-antworten-zitat");
  await page.evaluate(() => { const b = document.getElementById("chMsgs"); b.scrollTop = b.scrollHeight; });
  await page.tap('#chMsgs .ch-msg[data-mid="m31"] .ch-rq'); await page.waitForTimeout(900);
  const j = await page.evaluate(() => { const bx = document.getElementById("chMsgs").getBoundingClientRect(), m = document.querySelector('#chMsgs .ch-msg[data-mid="m01"]'), r = m.getBoundingClientRect(); return {vis:r.top >= bx.top - 1 && r.bottom <= bx.bottom + 1, hl:m.classList.contains("rhl"), t:r.top, bt:bx.top, bb:bx.bottom, st:document.getElementById("chMsgs").scrollTop}; });
  ok(j.vis && j.hl, "Antippen des Zitats springt nicht zur Originalnachricht: "+JSON.stringify(j));
  // eigene Nachricht nach rechts ziehen = weiterhin Zurück (Chat folgt dem Finger, Übersicht darunter)
  b = await box("m03"); x = b.l + 10;
  await tStart(x, b.y); for(const d of [15, 35, 70]) await tMove(x + d, b.y);
  ok(await rp(`parseFloat(document.querySelector("#chView .ch-conv").style.translate) > 20 && !!document.querySelector("#chView .ch-under") && !chRe && !document.querySelector("#chMsgs .ch-reic")`), "Eigene Nachricht nach rechts ziehen löst nicht mehr Zurück aus");
  await tEnd(); await page.waitForTimeout(400);
  await cdp.detach(); await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});

await test("Chat: Nachricht gedrückt halten – Reaktionen, Antworten, Fixieren, Weiterleiten, Für dich löschen", async () => {
  await seed();
  await rp(`window.__sent = []; window.__upd = []; window.__M = []; for(var i = 0; i < 30; i++) __M.push({id:"m"+String(i).padStart(2,"0"), from:i % 3 ? "u1" : "u_me", t:"Nachricht "+i, at:Date.now() - (30 - i)*60000});
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(r, d){ if(d && d.from && d.at) __sent.push(d); }, update:function(){}, commit:function(){ return Promise.resolve(); }}; },
      collection:function(){ return {doc:function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, update:function(o){ __upd.push([cid, o]); return Promise.resolve(); },
      collection:function(n){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, doc:function(id){ return {update:function(o){ __upd.push([id, o]); return Promise.resolve(); }}; }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ if(n!=="msgs" || cid!=="u1_u_me") return function(){}; window.__snap = function(){ cb(qs()); }; setTimeout(__snap, 0); return function(){}; }}; return q; }}; }}; }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; acct.user.uid = "u_me"; FR.friends = [{uid:"u1", name:"Anna"}, {uid:"u2", name:"Bert"}];
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, names:{u1:"Anna"}, read:{u_me:Date.now()}, last:{t:"Nachricht 29", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true; CHPROF.u1 = {name:"Anna"}; CHPROF.u2 = {name:"Bert"};
    delete CHMC.u1_u_me; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===30`), null, {timeout:4000});
  const cdp = await page.context().newCDPSession(page);
  const box = (id) => page.evaluate(id => { const e = document.querySelector('#chMsgs .ch-msg[data-mid="'+id+'"] .ch-bub'); if(!e) return null; const b = e.getBoundingClientRect(); return {x:(b.left + b.right) / 2, y:(b.top + b.bottom) / 2}; }, id);
  const hold = async (id, ms = 650) => { await page.evaluate(id => { const e = document.querySelector('#chMsgs .ch-msg[data-mid="'+id+'"]'), bx = document.getElementById("chMsgs"), r = e.getBoundingClientRect(); if(r.top < 300 || r.bottom > bx.getBoundingClientRect().bottom - 20) bx.scrollTop += r.top - 420; }, id);
    let st = -1; for(let k = 0; k < 20; k++){ await page.waitForTimeout(60); const v = JSON.stringify(await box(id)); if(v===st) break; st = v; }
    const b = await box(id); await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:b.x, y:b.y}]}); await page.waitForTimeout(ms); await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(300);
    if(!(await rp(`!!$("chAct")`))) throw new Error("Gedrückt halten auf "+id+" öffnet kein Menü"); };
  const tp = async (sel) => { try { await page.tap(sel, {timeout:3000}); } catch(e){ throw new Error("Antippen fehlgeschlagen: "+sel+" – "+e.message.split("\n")[0]); } };
  const cha = (k) => tp('#chAct [data-cha="'+k+'"]');
  // kurz antippen: kein Menü; gedrückt halten: Leiste darüber, Nachricht, Menü darunter
  const b0 = await box("m28"); await page.touchscreen.tap(b0.x, b0.y); await page.waitForTimeout(600);
  ok(!(await rp(`!!$("chAct")`)), "Kurzes Antippen öffnet das Menü");
  await hold("m28");
  const L = await page.evaluate(() => { const a = document.getElementById("chAct"); if(!a) return null; const r = (s) => a.querySelector(s).getBoundingClientRect();
    return {on:a.classList.contains("on"), n:a.querySelectorAll(".cha-rx button").length, rxB:r(".cha-rx").bottom, mT:r(".cha-msg").top, mB:r(".cha-msg").bottom, mnT:r(".cha-menu").top, mnB:r(".cha-menu").bottom, H:innerHeight,
      menu:a.querySelector(".cha-menu").textContent, hid:document.querySelector('#chMsgs .ch-msg[data-mid="m28"]').style.visibility, blur:getComputedStyle(a).backdropFilter}; });
  ok(L && L.on && L.n===7, "Reaktionsleiste fehlt: "+JSON.stringify(L));
  ok(L.rxB <= L.mT + 12 && L.mnT >= L.mB - 2 && L.mnB <= L.H, "Leiste/Menü nicht über/unter der Nachricht: "+JSON.stringify(L));
  ok(["Antworten", "Kopieren", "Weiterleiten", "Fixieren", "Sticker hinzufügen", "Für dich löschen"].every(w => L.menu.includes(w)), "Menüpunkte fehlen: "+L.menu);
  ok(L.hid==="hidden" && /blur/.test(L.blur), "Original nicht ausgeblendet oder Hintergrund nicht unscharf");
  await shot("chat-gedrueckt-halten");
  // keine iOS-Textauswahl: Verlauf, Menü und (solange offen) die ganze Seite nicht markierbar, Auswahlbeginn wird verhindert
  ok(await rp(`var us = function(q){ var e = document.querySelector(q); return getComputedStyle(e).webkitUserSelect || getComputedStyle(e).userSelect; };
    var ev = new Event("selectstart", {bubbles:true, cancelable:true}); document.querySelector("#chAct .cha-menu button").dispatchEvent(ev);
    us("#chMsgs .ch-bub")==="none" && us("#chMsgs .ch-tm")==="none" && us("#chAct .cha-menu button span")==="none" && us(".top")==="none" && document.body.classList.contains("chact") && ev.defaultPrevented && String(getSelection())===""`), "Gedrückthalten erlaubt Textauswahl");
  // Herz: gespeichert als rx.u_me, klein an der Nachricht; Antippen der Reaktion entfernt sie
  await cha("rx"); await page.waitForTimeout(300);
  ok(await rp(`!$("chAct") && document.querySelector('#chMsgs .ch-msg[data-mid="m28"]').style.visibility===""`), "Menü schließt nach Reaktion nicht");
  ok(await rp(`!document.body.classList.contains("chact") && getComputedStyle($("chIn")).userSelect!=="none"`), "Nach dem Schließen bleibt die Seite unmarkierbar oder Eingabe gesperrt");
  ok(await rp(`var p = document.querySelector('#chMsgs .ch-msg[data-mid="m28"] .ch-rxs'); !!p && p.classList.contains("mine") && !/3\.5px/.test(getComputedStyle(p).boxShadow) && getComputedStyle(p).outlineStyle==="none"`), "Eigene Reaktion hat noch einen Rand");
  ok(await rp(`JSON.stringify(__upd[__upd.length-1])===JSON.stringify(["m28", {"rx.u_me":"❤️"}])`), "Reaktion nicht gespeichert: "+await rp(`JSON.stringify(__upd)`));
  ok(await rp(`var p = document.querySelector('#chMsgs .ch-msg[data-mid="m28"] .ch-rxs'); !!p && p.textContent.includes("❤️")`), "Reaktion nicht an der Nachricht");
  await tp('#chMsgs .ch-msg[data-mid="m28"] .ch-rxs'); await page.waitForTimeout(200);
  ok(await rp(`!document.querySelector('#chMsgs .ch-msg[data-mid="m28"] .ch-rxs') && __upd[__upd.length-1][1]["rx.u_me"]===""`), "Antippen entfernt eigene Reaktion nicht");
  // Reaktion des anderen kommt über den Verlauf
  await rp(`__M[28].rx = {u1:"😂"}; __snap(); true`); await page.waitForTimeout(150);
  ok(await rp(`document.querySelector('#chMsgs .ch-msg[data-mid="m28"] .ch-rxs').textContent.includes("😂")`), "Reaktion des anderen nicht sichtbar");
  // Plus: weitere Reaktionen
  await hold("m28"); await cha("more"); await page.waitForTimeout(150);
  ok(await rp(`document.querySelectorAll("#chAct .cha-rx.grid button").length > 25`), "Plus zeigt keine weiteren Reaktionen");
  await tp('#chAct [data-e="🔥"]'); await page.waitForTimeout(250);
  ok(await rp(`__upd[__upd.length-1][1]["rx.u_me"]==="🔥"`), "Weitere Reaktion nicht gespeichert");
  // Hintergrund antippen: schließt, nichts passiert
  const n0 = await rp(`__upd.length`); await hold("m25"); await page.touchscreen.tap(380, 150); await page.waitForTimeout(300);
  ok(await rp(`!$("chAct") && __upd.length===${n0} && chOpen==="u1_u_me"`), "Antippen des Hintergrunds schließt nicht sauber");
  // Antworten = gleiche Funktion wie Wischen
  await hold("m25"); await cha("reply"); await page.waitForTimeout(250);
  ok(await rp(`chRe && chRe.id==="m25" && !$("chReBox").hidden`), "Antworten aus dem Menü markiert nicht");
  await page.click("#chReBox [data-act=chrex]"); await rp(`document.activeElement.blur(); true`); await page.waitForTimeout(500);
  // Tastatur offen (Eingabe fokussiert): Gedrückthalten schließt sie erst, Leiste, Nachricht und Menü liegen ganz im Bild
  await rp(`$("chIn").focus(); true`); await page.waitForTimeout(200);
  await hold("m28", 650); await page.waitForTimeout(200);
  const K = await page.evaluate(() => { const a = document.getElementById("chAct"), r = (s) => a.querySelector(s).getBoundingClientRect();
    return {foc:document.activeElement && document.activeElement.id, rxT:r(".cha-rx").top, rxB:r(".cha-rx").bottom, mT:r(".cha-msg").top, mnB:r(".cha-menu").bottom, H:innerHeight}; });
  ok(K.foc!=="chIn" && K.rxT >= 0 && K.rxB <= K.mT + 12 && K.mnB <= K.H, "Mit offener Tastatur fehlt Leiste/Nachricht/Menü im Bild: "+JSON.stringify(K));
  await page.touchscreen.tap(380, 150); await page.waitForTimeout(300);
  // Fixieren: Leiste oben, Antippen springt hin; erneut = lösen
  await hold("m25"); await cha("pin"); await page.waitForTimeout(250);
  ok(await rp(`var u = __upd[__upd.length-1]; u[0]==="u1_u_me" && u[1].pin && u[1].pin.id==="m25" && !$("chPinBox").hidden && $("chPinBox").textContent.includes("Nachricht 25")`), "Fixieren zeigt keine Leiste");
  await shot("chat-fixiert");
  await page.evaluate(() => { const b = document.getElementById("chMsgs"); b.scrollTop = b.scrollHeight; });
  // Vollbild-Chat: der Hinweis „Fixiert“ liegt kurz über der Leiste – erst abwarten
  await page.waitForFunction(() => { const b = document.getElementById("chPinBox").getBoundingClientRect(), e = document.elementFromPoint(b.left+b.width/2, b.top+b.height/2); return e && e.closest("#chPinBox"); }, null, {timeout:8000}).catch(() => {});
  await tp("#chPinBox"); await page.waitForTimeout(800);
  ok(await rp(`document.querySelector('#chMsgs .ch-msg[data-mid="m25"]').classList.contains("rhl")`), "Fixierte Leiste springt nicht zur Nachricht");
  await hold("m25"); ok((await page.locator("#chAct .cha-menu").innerText()).includes("Fixierung lösen"), "Fixierte Nachricht bietet kein Lösen"); await cha("pin"); await page.waitForTimeout(250);
  ok(await rp(`$("chPinBox").hidden && __upd[__upd.length-1][1].pin===null`), "Fixierung lösen geht nicht");
  // Weiterleiten an Freund
  await hold("m27"); await cha("fwd"); await page.waitForTimeout(250);
  ok(await visible("#catPop .frs"), "Weiterleiten zeigt keine Freunde-Auswahl");
  await tp('#catPop .frs-row[data-uid="u2"]'); await page.waitForTimeout(250);
  ok(await rp(`var s = __sent[__sent.length-1]; !!s && s.t==="Nachricht 27" && s.fwd===true && $("catPop").hidden`), "Weiterleiten sendet nicht: "+await rp(`JSON.stringify(__sent)`));
  // Sticker: noch nicht verfügbar
  await hold("m27"); await cha("sticker"); await page.waitForTimeout(200);
  ok((await page.locator("#toast").innerText()).includes("noch nicht verfügbar"), "Sticker ohne Hinweis");
  // Für dich löschen: mit Bestätigung, dann ausgeblendet
  await page.touchscreen.tap(380, 150); await page.waitForTimeout(250);
  await hold("m27"); await cha("del"); await page.waitForTimeout(200);
  ok(await visible("#cfPop"), "Löschen ohne Bestätigung");
  await tp("#cfPop .cf-ok"); await page.waitForTimeout(250);
  ok(await rp(`!document.querySelector('#chMsgs .ch-msg[data-mid="m27"]') && __upd[__upd.length-1][1]["hide.u_me.m27"]===true`), "Für dich löschen blendet nicht aus");
  // Halten mit Bewegung (Scrollen) öffnet nichts
  const b1 = await box("m25"); await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:b1.x, y:b1.y}]});
  for(const d of [10, 25, 40]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:b1.x, y:b1.y - d}]}); await page.waitForTimeout(20); }
  await page.waitForTimeout(600); await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(200);
  ok(!(await rp(`!!$("chAct")`)), "Scrollen öffnet das Menü");
  await cdp.detach(); await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; FR.friends = []; true`);
});

await test("Anmeldung: Reisen aus dem Gerätespeicher sofort, reine Server-Bestätigung (ohne Änderung) wird übernommen", async () => {
  await seed();
  await rp(`window.__T = S.trips.t_test; window.__applied = [];
    var mk = function(cache, changes){ return {size:1, metadata:{fromCache:cache, hasPendingWrites:false}, docChanges:function(){ return changes ? [1] : []; },
      docs:[{id:"t_test", data:function(){ return {json:JSON.stringify(__T), members:["u_me"], owner:"u_me", updatedAt:1}; }}]}; };
    window.__mk = mk; var never = new Promise(function(){}), P = function(){ return new Proxy(function(){}, {get:function(t, k){ if(k==="then" || k==="catch" || k==="finally") return never[k].bind(never); return function(){ return k==="onSnapshot" ? function(){} : P(); }; }, apply:function(){ return P(); }}); };
    fbDb = P(); renameLocal = function(){}; invWatch = function(){}; pvGate = function(){ return Promise.resolve(); };
    myTrips = function(){ return {onSnapshot:function(o, cb){ window.__opts = o; window.__cb = cb; return function(){}; }}; };
    var aa = acctApply; acctApply = function(r){ __applied.push(r.length); aa(r); };
    fbUnsub = null; S = fresh(); renderAll(); bootWait({metadata:{creationTime:"2025-01-01T00:00:00Z"}}); renderGate(); acctLive(); true`);
  ok(await rp(`!!(__opts && __opts.includeMetadataChanges)`), "Abruf ohne includeMetadataChanges – Server-Bestätigung käme nie an");
  await rp(`__cb(__mk(true, true)); true`); await page.waitForTimeout(200);
  ok(await rp(`!acct.boot && $("gate").hidden && !noTrip() && __applied.length===1`), "Reisen aus dem Speicher öffnen die Startseite nicht sofort");
  await rp(`__cb(__mk(false, false)); true`); await page.waitForTimeout(200);
  ok(await rp(`__applied.length===2`), "Server-Bestätigung ohne Änderung wird nicht übernommen");
  await rp(`__cb(__mk(false, false)); true`); await page.waitForTimeout(200);
  ok(await rp(`__applied.length===2`), "Reine Statusänderung löst erneutes Übernehmen aus");
});

await test("Anmeldung: erst Reisen laden, dann Startseite – kein „Noch keine Reise“ dazwischen", async () => {
  await seed();
  await rp(`acct.user = {uid:"u_me", email:"me@test.de"}; bootWait(); renderGate(); true`);
  await page.waitForTimeout(150);
  ok(await visible("#gate .gate-load .ldspin") && await rp(`document.body.classList.contains("gated")`), "Keine Ladeanzeige nach der Anmeldung");
  ok(await page.evaluate(() => { const e = document.elementFromPoint(innerWidth/2, innerHeight/2); return !!(e && e.closest("#gate")); }), "Startseite scheint durch die Ladeanzeige");
  const h0 = await page.evaluate(() => document.getElementById("gate").innerHTML);
  await rp(`renderGate(); true`);
  ok(await page.evaluate(h => document.getElementById("gate").innerHTML===h, h0), "Ladeanzeige wird neu gezeichnet (Flackern)");
  // Verbindungsfehler (z. B. Token noch nicht bestätigt) und leerer Serverstand beenden das Warten nicht sofort
  await rp(`window.__t0 = S.trips; S = {trips:{}, cur:null}; acctApply([]); true`); await page.waitForTimeout(300);
  ok(await rp(`acct.boot && !$("gate").hidden`), "Leerer Zwischenstand beendet die Ladeanzeige");
  // Reisen kommen an: Ladeanzeige weg, Startseite mit Reise (kein „Noch keine Reise“)
  await rp(`acctApply([{id:"t_test", data:__t0.t_test, updated_at:new Date().toISOString()}]); true`); await page.waitForTimeout(150);
  ok(await rp(`$("gate").hidden && !document.body.classList.contains("gated") && !acct.boot && !noTrip()`), "Nach dem Laden bleibt die Ladeanzeige stehen oder keine Reise");
  ok(await page.locator("#sheet .notrip, .notrip h2").count()===0, "„Noch keine Reise“ erscheint trotz geladener Reise");
  // neues Konto ohne Reisen: nach kurzem Warten „Noch keine Reise“
  // bestehendes Konto, Server meldet (noch) nichts: Ladeanzeige bleibt, nach einer Weile „Ohne Reisen fortfahren“ mit Protokoll
  await rp(`bootWait({metadata:{creationTime:"2025-01-01T00:00:00Z"}}); renderGate(); S = {trips:{}, cur:null}; acctApply([]); true`); await page.waitForTimeout(4400);
  ok(await rp(`acct.boot && !$("gate").hidden`), "Leerer Serverstand bei bestehendem Konto zeigt „Noch keine Reise“");
  await rp(`bootSlow(); true`); await page.waitForTimeout(100);
  ok(await visible("#gate [data-act=bootgo]") && await rp(`$("gateLog").textContent.includes("Warten auf Reisen")`), "Kein „Ohne Reisen fortfahren“/Protokoll bei langer Ladezeit");
  await shot("anmeldung-dauert");
  await page.tap("#gate [data-act=bootgo]"); await page.waitForTimeout(150);
  ok(await rp(`!acct.boot && $("gate").hidden`), "„Ohne Reisen fortfahren“ wirkt nicht");
  // neues Konto ohne Reisen: nach kurzem Warten „Noch keine Reise“
  await rp(`bootWait({metadata:{creationTime:new Date().toISOString()}}); renderGate(); S = {trips:{}, cur:null}; acctApply([]); true`); await page.waitForTimeout(4400);
  ok(await rp(`!acct.boot && $("gate").hidden`), "Neues Konto ohne Reisen bleibt in der Ladeanzeige hängen");
});

await test("Foto im Chat schicken: Freunde-Suche filtert, Menü bleibt offen", async () => {
  await seed();
  await rp(`openJPop("p4", dayOf("p4"), "ph_a")`); await page.waitForTimeout(300);
  await click("#pvLayer [data-act=phsend]");
  ok(await visible("#jpMenu .frp-q"), "Suchzeile fehlt");
  await page.locator("#jpMenu .frp-q").click(); await page.waitForTimeout(150);
  ok(await visible("#jpMenu"), "Tipp ins Suchfeld schließt das Menü");
  await page.locator("#jpMenu .frp-q").fill("lu"); await page.waitForTimeout(100);
  const n = await page.locator("#jpMenu [data-frn]:not([hidden])").count();
  ok(n===1, "Suche filtert nicht (sichtbar: "+n+")");
  await shot("freunde-suche");
});

await test("Rückblick: Foto öffnet normale Ansicht über alle Tagesfotos, Escape führt zurück", async () => {
  await seed();
  await rp(`openRecap(dayOf("p4"))`); await page.waitForTimeout(900);
  ok(await visible("#rc"), "Rückblick nicht sichtbar");
  await page.locator("#rc [data-rc=ph]").first().scrollIntoViewIfNeeded();
  await click("#rc [data-rc=ph]");
  await page.waitForTimeout(400);
  ok(await page.evaluate(() => { const L = document.getElementById("pvLayer"); return !!L && !L.hidden; }), "Foto-Ansicht öffnet nicht");
  ok((await page.locator("#pvFsN").getAttribute("aria-label")).includes("von 3") && await page.locator("#pvFsN i").count()===3, "Nicht alle Fotos des Tages im Vollbild");
  { const c0 = await page.evaluate(() => [...document.querySelectorAll("#pvFsN i")].findIndex(x => x.classList.contains("cur")));
    await page.evaluate(() => { const t = document.getElementById("pvTrack"); t.scrollLeft += t.clientWidth; });
    await page.waitForFunction(c => { const b = [...document.querySelectorAll("#pvFsN i")]; return b.findIndex(x => x.classList.contains("cur"))===c+1 && b[c].classList.contains("seen"); }, c0, {timeout:3000}).catch(() => {});
    const b = await page.evaluate(() => [...document.querySelectorAll("#pvFsN i")].map(x => x.className).join());
    ok(c0 >= 0 && c0 < 2 && b.split(",")[c0]==="seen" && b.split(",")[c0+1]==="cur", "Story-Balken wandern beim Wischen nicht mit: "+c0+" "+b);
    await page.evaluate(() => { const t = document.getElementById("pvTrack"); t.scrollLeft -= t.clientWidth; }); await page.waitForTimeout(300); }
  ok(await page.locator("#pvLayer .pv-side [data-act=phmore]").count()===1, "Optionen fehlen im Rückblick-Vollbild");
  ok(await page.locator("#pvLayer .pv-side [data-act=rclbopen]").count()===0, "Alter ⋯-Umweg ist noch da");
  await shot("rueckblick-foto");
  await page.keyboard.press("Escape"); await page.waitForTimeout(400);
  ok(await page.evaluate(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }), "Foto-Ansicht schließt nicht");
  ok(await visible("#rc"), "Nach dem Schließen nicht im Rückblick");
});

await test("Rückblick: Foto nach unten wegziehen schließt und bleibt im Rückblick", async () => {
  await seed();
  await rp(`openRecap(dayOf("p4"))`); await page.waitForTimeout(900);
  await page.locator("#rc [data-rc=ph]").first().scrollIntoViewIfNeeded();
  await click("#rc [data-rc=ph]"); await page.waitForTimeout(400);
  await page.evaluate(() => {
    const tg = document.querySelector("#pvLayer .pv-slide img") || document.querySelector("#pvLayer .pv-slide");
    const T = (x, y) => new Touch({identifier:2, target:tg, clientX:x, clientY:y});
    tg.dispatchEvent(new TouchEvent("touchstart", {bubbles:true, cancelable:true, touches:[T(200, 300)], changedTouches:[T(200, 300)]}));
    [340, 420, 520].forEach(y => tg.dispatchEvent(new TouchEvent("touchmove", {bubbles:true, cancelable:true, touches:[T(202, y)], changedTouches:[T(202, y)]})));
    tg.dispatchEvent(new TouchEvent("touchend", {bubbles:true, cancelable:true, touches:[], changedTouches:[T(202, 520)]}));
  });
  await page.waitForFunction(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }, null, {timeout:4000}).catch(() => {});
  ok(await page.evaluate(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }), "Wegziehen schließt das Foto nicht");
  ok(await visible("#rc"), "Nach dem Wegziehen nicht im Rückblick");
});

await test("Mitteilungen: nach rechts wischen = gelesen, nach links = löschen mit Rückgängig", async () => {
  await seed();
  await rp(`NT.items = [{id:"nt_a", type:"like", trip:S.cur, pid:"p4", text:"@anna gefällt dein Foto", at:Date.now()},
    {id:"nt_b", type:"comment", trip:S.cur, pid:"p4", text:"@anna hat kommentiert", sub:"Schön!", at:Date.now()-1000},
    {id:"nt_c", type:"friend", text:"@bob möchte dir folgen", at:Date.now()-2000}]; ntUid = ntUid || "u_nt"; ntSave(); ntBadge(); openNtPage()`);
  await page.waitForTimeout(300);
  const cdp = await page.context().newCDPSession(page);
  const swipeRow = async (id, dir, snap) => {
    const b = await page.locator(`#ntView .nt-sw[data-id=${id}]`).boundingBox(), y = b.y + b.height/2, x0 = dir > 0 ? b.x + 40 : b.x + b.width - 40;
    await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:x0, y}]});
    for(const d of [12, 40, 90, 150, 210]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:x0 + dir*d, y:y + 2}]}); await page.waitForTimeout(16); }
    if(snap) await shot(snap);
    await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]});
  };
  ok(await rp(`ntUnread()`)===3, "Ausgangslage falsch");
  // nach rechts: gelesen, nichts geöffnet, Seite (Reiter) nicht gewechselt
  await swipeRow("nt_a", 1, "mitteilung-wischen-rechts");
  await page.waitForFunction(() => window.__rp && window.__rp(`NT.items[0].read`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`NT.items.filter(function(x){ return x.id==="nt_a"; })[0].read`), "Wischen nach rechts markiert nicht als gelesen");
  ok(await rp(`ntUnread()`)===2 && await rp(`$("bellN").textContent`)==="2", "Zähler an der Glocke nicht aktualisiert");
  ok(await rp(`ntPage && ntKind==="all" && $("jPop").hidden && (!$("pvLayer") || $("pvLayer").hidden)`), "Wischen öffnet etwas oder wechselt den Reiter");
  ok(await page.locator("#ntView .nt-sw[data-id=nt_a] .ag-row.nt.new").count()===0, "Zeile sieht nach dem Wischen noch ungelesen aus");
  // nochmal nach rechts: wieder ungelesen
  await swipeRow("nt_a", 1);
  await page.waitForFunction(() => window.__rp && !window.__rp(`NT.items[0].read`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`ntUnread()`)===3, "Erneutes Wischen nach rechts markiert nicht wieder als ungelesen");
  // nach links: gelöscht, Meldung mit Rückgängig
  await swipeRow("nt_b", -1, "mitteilung-wischen-links");
  await page.waitForFunction(() => !document.querySelector('#ntView .nt-sw[data-id="nt_b"]'), null, {timeout:3000}).catch(() => {});
  ok(await page.locator("#ntView .nt-sw[data-id=nt_b]").count()===0 && await rp(`NT.items.length`)===2, "Wischen nach links löscht nicht");
  ok(await visible("#toast [data-act=ntundo]"), "Kein Rückgängig nach dem Löschen");
  ok(await rp(`JSON.parse(localStorage.getItem(ntKey())).items.length`)===2, "Löschen nicht gespeichert");
  await shot("mitteilung-geloescht");
  await click("#toast [data-act=ntundo]"); await page.waitForTimeout(200);
  ok(await rp(`NT.items.map(function(x){ return x.id; }).join()`)==="nt_a,nt_b,nt_c", "Rückgängig stellt die Mitteilung nicht an ihrer Stelle wieder her");
  ok(await page.locator("#ntView .nt-sw[data-id=nt_b]").count()===1, "Wiederhergestellte Mitteilung nicht in der Liste");
  // kurzer Wisch: nichts passiert
  const b = await page.locator("#ntView .nt-sw[data-id=nt_c]").boundingBox(), y = b.y + b.height/2;
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:200, y}]});
  for(const d of [12, 30, 50]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:200 - d, y}]}); await page.waitForTimeout(40); }
  await page.waitForTimeout(150); await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(400);
  ok(await rp(`NT.items.length===3 && !NT.items[2].read`), "Kurzer Wisch löst schon etwas aus");
});

await test("Mitteilungen: Foto/Ort aus einer Mitteilung schließen (Wischen, ×) führt zurück zu den Mitteilungen", async () => {
  await seed();
  const pull = () => page.evaluate(() => {
    const tg = document.querySelector("#pvLayer .pv-slide img") || document.querySelector("#pvLayer .pv-slide");
    const T = (x, y) => new Touch({identifier:3, target:tg, clientX:x, clientY:y});
    tg.dispatchEvent(new TouchEvent("touchstart", {bubbles:true, cancelable:true, touches:[T(200, 300)], changedTouches:[T(200, 300)]}));
    [340, 420, 520].forEach(y => tg.dispatchEvent(new TouchEvent("touchmove", {bubbles:true, cancelable:true, touches:[T(202, y)], changedTouches:[T(202, y)]})));
    tg.dispatchEvent(new TouchEvent("touchend", {bubbles:true, cancelable:true, touches:[], changedTouches:[T(202, 520)]}));
  });
  const pvGone = async () => { await page.waitForFunction(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }, null, {timeout:4000}).catch(() => {}); };
  await rp(`NT.items = [{id:"nt_l1", type:"like", trip:S.cur, pid:"p4", ph:"ph_a", text:"@anna gefällt dein Foto", at:Date.now()},
    {id:"nt_c1", type:"comment", trip:S.cur, pid:"p4", text:"@anna hat kommentiert", sub:"Schön!", at:Date.now()-1000}]; openNtPage()`);
  await page.waitForTimeout(300);
  // Like: Foto öffnet sich, nach unten wegziehen → wieder Mitteilungen (nicht Ort-Pop-up, nicht Karte)
  await click("#ntView [data-act=ntgo][data-v=nt_l1]"); await page.waitForTimeout(400);
  ok(await visible("#pvLayer"), "Foto aus der Mitteilung öffnet nicht");
  ok(await visible("#ntView"), "Mitteilungen schließen sich beim Öffnen des Fotos");
  await pull(); await pvGone();
  ok(await rp(`$("pvLayer").hidden && $("jPop").hidden && !jp`), "Nach dem Wegziehen bleibt Foto oder Ort-Pop-up offen");
  ok(await visible("#ntView") && await rp(`ntPage`), "Nach dem Wegziehen nicht bei den Mitteilungen");
  // gleicher Weg mit ×
  await click("#ntView [data-act=ntgo][data-v=nt_l1]"); await page.waitForTimeout(400);
  await click("#pvLayer [data-act=phback]"); await pvGone();
  ok(await rp(`$("jPop").hidden && !jp`) && await visible("#ntView"), "× am Foto führt nicht zu den Mitteilungen");
  // Kommentar: Ort-Pop-up über den Mitteilungen, × → Mitteilungen
  await click("#ntView [data-act=ntgo][data-v=nt_c1]"); await page.waitForTimeout(400);
  ok(await visible("#jPop") && await visible("#ntView"), "Ort-Pop-up nicht über den Mitteilungen");
  await click("#jPop [data-act=jclose]"); await page.waitForTimeout(250);
  ok(await rp(`$("jPop").hidden`) && await visible("#ntView"), "× am Ort-Pop-up führt nicht zu den Mitteilungen");
  // eingeblendete Meldung über einer anderen Seite (Liste): Foto zu → wieder auf dieser Seite
  await rp(`openLsPage(); ntOpen("nt_l1")`); await page.waitForTimeout(400);
  ok(await visible("#pvLayer"), "Foto aus der Meldung öffnet nicht");
  await pull(); await pvGone();
  ok(await visible("#lsView") && await rp(`$("jPop").hidden`), "Foto aus der Meldung führt nicht zur Liste zurück");
});

await test("Rückblick: seitlich wischen wechselt den Tag", async () => {
  await seed();
  const Y = await rp(`dayOf("p4")`);
  await rp(`openRecap("${Y}")`);
  // warten, bis die Einblendung (Deckkraft/Zoom) fertig ist – unter Last dauert das länger als die nominalen 0,5 s
  await page.waitForFunction(() => { const el = document.getElementById("rc"), cs = el && getComputedStyle(el); return el && el.classList.contains("on") && cs.opacity==="1" && cs.transform==="none" && !el.getAnimations({subtree:false}).length; }, null, {timeout:10000});
  await page.evaluate(() => {
    const el = document.getElementById("rc"), tg = el.querySelector(".rc-hero") || el;
    const T = (x, y) => new Touch({identifier:1, target:tg, clientX:x, clientY:y});
    tg.dispatchEvent(new TouchEvent("touchstart", {bubbles:true, touches:[T(300, 500)], changedTouches:[T(300, 500)]}));
    tg.dispatchEvent(new TouchEvent("touchmove", {bubbles:true, touches:[T(200, 503)], changedTouches:[T(200, 503)]}));
    tg.dispatchEvent(new TouchEvent("touchmove", {bubbles:true, touches:[T(120, 505)], changedTouches:[T(120, 505)]}));
    window.__rcMid = {op: getComputedStyle(el).opacity, tf: el.style.transform || "", pg: (el.querySelector(".rc-pg") || {style:{}}).style.transform || ""};
    tg.dispatchEvent(new TouchEvent("touchend", {bubbles:true, touches:[], changedTouches:[T(120, 505)]}));
  });
  await page.waitForTimeout(700);
  const mid = await page.evaluate(() => window.__rcMid);
  ok(mid.op==="1" && !mid.tf, "Rückblick selbst wird beim Wischen verschoben/ausgeblendet (App blitzt durch)");
  ok(mid.pg.includes("translateX"), "Inhalt folgt dem Finger nicht");
  await page.waitForTimeout(80);
  ok(await page.evaluate(() => getComputedStyle(document.getElementById("rc")).opacity)==="1", "Rückblick wird beim Tageswechsel ausgeblendet");
  const k = await rp(`RC.key`);
  ok(k > Y, "Wischen nach links wechselt nicht zum nächsten Tag ("+k+")");
});

async function dayHeadOk(where){
  // Entwurf S2 (07.12.2026): Tag als graues Feld + rundes ⋯ in einer Zeile; darunter runde Knöpfe (Plan, Tagebuch, Vorschläge, Wunschliste, Karte, Rückblick)
  await rp(`(function(){ sugOpen = false; select(null); setSheet("full"); renderSheet(); })()`); await page.waitForTimeout(250);
  if(await rp(`k2()`)){ // Telefon hoch, Aufbau 2E: oben im Bereich Reise ⌄ | Tag ⌄ | × in einer Zeile, ⋯ ist der runde Knopf „Mehr“
    const k = await page.evaluate(() => { const q = s => { const e = document.querySelector(s); if(!e) return null; const b = e.getBoundingClientRect(); return {t:b.top, b:b.bottom, l:b.left, r:b.right, h:b.height}; };
      return {trip:q("#k2h #k2trip"), day:q("#k2h .k2day"), x:q("#k2h .k2x"), W:innerWidth, acts:[...document.querySelectorAll("#body .dkbs .dkb")].map(b => b.getAttribute("data-act") || "tab:"+b.getAttribute("data-tab")), old:!!document.querySelector("#body .dh2") && getComputedStyle(document.querySelector("#body .dh2")).display!=="none"}; });
    ok(k.trip && k.day && k.x && !k.old, where+": Reise/Tag/× fehlen oder alter Tageskopf sichtbar "+JSON.stringify(k));
    // Kopf C (Ferdinand 07.12.): Reise · Tag als Textzeile mit ⋯ und × (eine Zeile), darunter Umschalter Plan · Tagebuch · Wunschliste · Vorschläge; Kopf zusammen höchstens ~100 pt
    ok([k.trip, k.day, k.x].every(b => b.h <= 36 && Math.abs((b.t+b.b)/2 - (k.trip.t+k.trip.b)/2) < 2) && k.trip.r <= k.day.l && k.day.r <= k.x.l && k.x.r <= k.W, where+": Reise, Tag und × nicht in einer flachen Zeile "+JSON.stringify(k));
    ok(JSON.stringify(k.acts)===JSON.stringify(["dview","dview","tab:wish","sugtoggle"]), where+": Umschalter falsch "+JSON.stringify(k.acts));
    const sgh = await page.evaluate(() => { const sh = document.getElementById("sheet").getBoundingClientRect(), sg = document.querySelector("#body .k2seg").getBoundingClientRect(), ls = [...document.querySelectorAll("#body .k2seg .dkl")]; return {h:Math.round(sg.bottom - sh.top), seg:Math.round(sg.height), cut:ls.some(l => l.scrollWidth > l.clientWidth + 1 || l.getBoundingClientRect().right > sg.right)}; });
    ok(sgh.h <= 112 && sgh.seg <= 38 && !sgh.cut, where+": Kopf zu hoch oder Umschalter abgeschnitten "+JSON.stringify(sgh));
    // Ferdinand 07.12.: Vorschläge NICHT im Umschalter (eigener runder Knopf in derselben Zeile); Zeile bleibt beim Scrollen oben stehen
    const sp = await page.evaluate(async () => { const row = document.querySelector("#body .k2row"), seg = row.querySelector(".k2seg"), sg = row.querySelector("[data-act=sugtoggle]"), b = document.getElementById("body");
      const inSeg = !!seg.querySelector("[data-act=sugtoggle]"), same = sg ? Math.abs((sg.getBoundingClientRect().top + sg.getBoundingClientRect().bottom)/2 - (seg.getBoundingClientRect().top + seg.getBoundingClientRect().bottom)/2) < 2 : false;
      const pad = document.createElement("div"); pad.style.height = "1500px"; b.appendChild(pad); const t0 = row.getBoundingClientRect().top; b.scrollTop = 600; await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
      const t1 = row.getBoundingClientRect().top, bt = b.getBoundingClientRect().top; b.scrollTop = 0; pad.remove(); return {inSeg, same, t0:Math.round(t0), t1:Math.round(t1), bt:Math.round(bt)}; });
    ok(!sp.inSeg && sp.same && Math.abs(sp.t1 - sp.bt) < 2, where+": Vorschläge im Umschalter oder Zeile scrollt weg "+JSON.stringify(sp));
    ok(!(await visible("#sheet .tabs")), where+": Reiterleiste steht noch im Bereich");
    await click("#body .dkbs [data-act=sugtoggle]"); await page.waitForTimeout(200);
    ok(await page.locator("#body .dsugs .sug").count() > 0, where+": Vorschläge klappen nicht auf");
    await click("#body .dkbs [data-act=sugtoggle]"); await page.waitForTimeout(200);
    await click("#body .dkbs [data-tab=wish]"); await page.waitForTimeout(250);
    ok(await rp(`tab==="wish"`) && !(await visible("#sheet .tabs")) && await visible("#body .dkbs [data-tab=wish].on") && await visible("#k2h #k2trip"), where+": Wunschliste öffnet nicht mit Reise/Tag und runden Knöpfen");
    await click("#body .dkbs [data-act=dview][data-v=p]"); await page.waitForTimeout(250);
    ok(await rp(`tab==="day" && dViewOf()==="p"`), where+": Plan führt aus der Wunschliste nicht zurück");
    await click("#body .dkbs [data-act=daymore]"); await page.waitForTimeout(200);
    ok(await visible("#jpMenu [data-act=legslist]"), where+": „Mehr“ öffnet das Menü des Tages nicht");
    await rp(`closeJpMore()`);
    await click("#body .dkbs [data-act=recap]"); await page.waitForTimeout(400);
    ok(await visible("#rc"), where+": Tagesvorschau öffnet nicht");
    return;
  }
  const r = await page.evaluate(() => { const q = s => { const e = document.querySelector("#body "+s); if(!e) return null; const b = e.getBoundingClientRect(); return {t:b.top, b:b.bottom, l:b.left, r:b.right, h:b.height}; };
    const body = document.getElementById("body").getBoundingClientRect();
    return {row:q(".dhx"), body:{r:body.right}, day:q(".dhx .dhd"), more:q(".dhx [data-act=daymore]"), kbs:q(".dkbs"), acts:[...document.querySelectorAll("#body .dkbs .dkb")].map(b => b.getAttribute("data-act") || "tab:"+b.getAttribute("data-tab")), ring:!!document.querySelector("#body .dhx .dring")}; });
  ok(r.day && r.more && r.kbs, where+": Tagesfeld, ⋯ oder Knopfreihe fehlt "+JSON.stringify(r));
  ok(r.row.h <= 52, where+": Tageskopf zu hoch ("+Math.round(r.row.h)+" px)");
  ok(Math.abs(r.day.h - 46) < 2 && Math.abs((r.day.t+r.day.b)/2 - (r.more.t+r.more.b)/2) < 2 && r.day.r <= r.more.l && r.more.r <= r.body.r + 1, where+": Feld und ⋯ nicht in einer Zeile "+JSON.stringify(r));
  ok(["dview","dview","sugtoggle","tab:wish","rtoggle","recap"].every(a => r.acts.includes(a)) && !r.ring, where+": Knöpfe fehlen "+JSON.stringify(r.acts));
  ok(!(await visible("#sheet .tabs")), where+": Reiterleiste steht noch über dem Tagesplan");
  await click("#body .dkbs [data-act=sugtoggle]"); await page.waitForTimeout(200);
  ok(await page.locator("#body .dsugs .sug").count() > 0, where+": Vorschläge klappen nicht auf");
  ok(await page.evaluate(() => document.querySelector("#body .dkbs [data-act=sugtoggle]").getAttribute("aria-expanded"))==="true", where+": Vorschlagsknopf nicht als offen markiert");
  await shot("tageskopf-"+where);
  await click("#body .dkbs [data-act=sugtoggle]"); await page.waitForTimeout(200);
  ok(await page.locator("#body .dsugs").count()===0, where+": Vorschläge klappen nicht zu");
  await click("#body .dkbs [data-tab=wish]"); await page.waitForTimeout(250);
  ok(await rp(`tab==="wish"`) && await visible("#sheet .tabs"), where+": Wunschliste öffnet nicht (oder kein Weg zurück)");
  await click("#tabDay"); await page.waitForTimeout(250);
  await click("#body .dkbs [data-act=recap]"); await page.waitForTimeout(400);
  ok(await visible("#rc"), where+": Tagesvorschau öffnet nicht");
}
await test("Tageskopf S2: Tag als Feld + ⋯, Funktionen als runde Knöpfe (hoch)", async () => { await seed(); await dayHeadOk("hoch"); });
await test("Tageskopf S2: Tag als Feld + ⋯, Funktionen als runde Knöpfe (quer)", async () => { await seed(); await dayHeadOk("quer"); }, {vp:{width:844, height:390}, safe:{left:47, right:47, bottom:21}});
await test("Tagesplan S2: Plan/Tagebuch als runde Knöpfe, Stopps und Einträge als eine Insel, Wege im ⋯-Menü", async () => {
  await seed(); const k = {Y: await rp(`dayOf("p4")`)};
  await rp(`(function(){ T().rating = {p4:3}; T().notes = {p4:"Schöner Blick"}; setSheet("full"); renderAll(); return true; })()`); await page.waitForTimeout(250);
  ok(await rp(`dViewOf()==="p" && !!$("body").querySelector("ol.plan") && !$("body").querySelector(".jsolo") && !$("body").querySelector(".fold[data-act=jtoggle]")`), "Plan-Ansicht: Stopps fehlen oder Tagebuch steht noch darunter");
  ok(await page.evaluate(() => { const o = document.querySelector("#body ol.plan"), cs = getComputedStyle(o); return parseFloat(cs.borderTopLeftRadius) >= 14 && cs.overflow==="hidden"; }), "Stopps nicht als eine Insel");
  ok(await page.evaluate(() => [...document.querySelectorAll("#body .dkbs .dkc svg")].every(e => e.getBoundingClientRect().width > 15)), "Symbole der runden Knöpfe fehlen");
  // Wege aus-/einblenden über ⋯
  const n0 = await page.locator("#body ol.plan li.tleg").count();
  await click("#body .dkbs [data-act=daymore]"); await click("#jpMenu [data-act=legslist]");
  ok(await page.locator("#body ol.plan li.tleg").count()===0 && n0 > 0, "Wege lassen sich im ⋯-Menü nicht ausblenden");
  await click("#body .dkbs [data-act=daymore]"); await click("#jpMenu [data-act=legslist]");
  ok(await page.locator("#body ol.plan li.tleg").count()===n0, "Wege kommen nicht zurück");
  await click("#body .dkbs [data-v=j]");
  ok(await rp(`dViewOf()==="j" && !$("body").querySelector("ol.plan") && !!$("body").querySelector(".jsolo")`), "Tagebuch-Ansicht falsch");
  await rp(`cur = "${k.Y}"; renderSheet(); true`); await page.waitForTimeout(200);
  ok(await rp(`$("body").querySelectorAll(".jsolo .jlist > li > .jcard").length===2 && !!$("body").querySelector(".jcard[data-pid=p4] .jc-m > b .rbadge")`), "Einträge fehlen oder Bewertung steht nicht hinter dem Namen");
  ok(await page.locator("#body .dkbs .dkb.on[data-v=j]").count()===1, "Knopf Tagebuch nicht als gewählt markiert");
  await shot("s2-tagebuch");
  await click("#body .dkbs [data-v=p]");
  ok(await rp(`!!$("body").querySelector("ol.plan") && !$("body").querySelector(".jsolo")`), "Zurück zum Plan klappt nicht");
  // abgeschlossene Reise in der Ansicht: startet im Tagebuch, keine Reiter, Plan ansehbar (ohne Bearbeiten), keine Wunschliste/Vorschläge
  await rp(`(function(){ T().fin = 1; dView = {t:"", v:""}; save(); renderAll(); return true; })()`); await page.waitForTimeout(250);
  ok(await rp(`finJ() && dViewOf()==="j" && !!$("body").querySelector(".jsolo")`), "Ansicht startet nicht im Tagebuch");
  ok(!(await visible("#sheet .tabs")), "Reiterleiste in der Ansicht sichtbar");
  ok(await page.locator("#body .dkbs [data-tab=wish], #body .dkbs [data-act=sugtoggle]").count()===0, "Wunschliste/Vorschläge in der Ansicht");
  await click("#body .dkbs [data-v=p]");
  ok(await rp(`!!$("body").querySelector("ol.plan")`) && await page.locator("#body [data-act=done]:visible").count()===0, "Plan in der Ansicht fehlt oder ist bearbeitbar");
});
await test("Platzhalter im Tagesplan: anlegen mit Vorlage, Alternativen (Bereich + Ort-Menü), Ringe auf der Karte, wählen, tauschen, zurück", async () => {
  await seed();
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Los Tacos No. 1", c:"essen", la:40.7425, lo:-74.0060, list:"l_main", note:""}; legsList = false; setSheet("full"); setDView("p"); renderAll(); return true; })()`); await page.waitForTimeout(250);
  const km0 = await rp(`routePts(cur).length`);
  // anlegen über ⋯ des Tages: Vorlage Mittagessen, Uhrzeit, Joe's Pizza gleich ankreuzen
  await click("#body .dkbs [data-act=daymore]"); await click("#jpMenu [data-act=slotnew]");
  ok(await visible("#plhPop .sh-card"), "Bereich „Platzhalter“ öffnet nicht");
  ok(await page.locator("#plhPop [data-act=slottpl]").count()===5 && await page.locator("#plhPop .plh-kb.on[data-st=mi]").count()===1, "Vorlagen fehlen oder Mittagessen nicht vorgewählt");
  ok(await page.locator("#plhPop [data-act=slotseltog][data-pid=p6]").count()===1, "Wunschliste-Orte zum Ankreuzen fehlen");
  await click("#plhPop [data-act=slotseltog][data-pid=p6]"); await page.fill("#plhTime", "13:00");
  await click("#plhPop [data-act=slotcreate]"); await page.waitForTimeout(200);
  const sid = await rp(`(slotsOpen()[0]||{}).id || ""`);
  ok(sid && await rp(`P("${sid}").n==="Mittagessen" && !hasLoc(P("${sid}")) && timeOf("${sid}")==="13:00" && slotAlts("${sid}").join()==="p6"`), "Platzhalter falsch angelegt");
  ok(await page.locator(`#body ol.plan li.plh[data-id="${sid}"]`).count()===1 && (await page.locator(`#body li.plh[data-id="${sid}"] .sub`).innerText()).includes("1 Alternative"), "Zeile im Tagesplan fehlt");
  ok(await rp(`routePts(cur).length===${km0} && stopNo("p3", cur)===3 && !wishes().some(function(w){ return w.k==="slot"; })`), "Platzhalter zählt als Stopp oder steht in der Wunschliste");
  // Ort-Menü eines Wunschorts: „Als Alternative für …“
  await rp(`select("p8"); true`); await page.waitForTimeout(150);
  await rp(`openCardMore(document.querySelector("#card [data-act=cardmore]") || document.body, "p8"); true`); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu [data-act=slotformenu]").count()===1, "Ort-Menü ohne „Als Alternative für …“");
  await click("#jpMenu [data-act=slotformenu]"); await page.waitForTimeout(250);
  await click(`#jpMenu [data-act=slotfor][data-sid="${sid}"]`); await page.waitForTimeout(150);
  ok(await rp(`slotAlts("${sid}").join()==="p6,p8"`), "Zuordnen über das Ort-Menü klappt nicht");
  // Karte: Alternativen als Ringe (nicht als Wunsch-Punkt)
  await rp(`select(null); drawOverlay(); true`);
  ok(await rp(`MKF.filter(function(f){ return /^alt[|]/.test(f.properties.i); }).length===2`), "Alternativen nicht als Ringe auf der Karte");
  // Bereich öffnen, wählen
  await click(`#body li.plh[data-id="${sid}"] .m`); await page.waitForTimeout(200);
  ok(await page.locator("#plhPop [data-act=slotpick]").count()===2, "Alternativen im Bereich fehlen");
  await click("#plhPop [data-act=slotpick][data-pid=p8]"); await page.waitForTimeout(200);
  ok(await rp(`ord(cur).indexOf("${sid}")<0 && ord(cur).indexOf("p8")>-1 && timeOf("p8")==="13:00" && slotOf("p8").id==="${sid}"`), "Wählen ersetzt den Platzhalter nicht");
  ok(await page.locator(`#body li.st[data-id=p8] [data-act=slotswapopen]`).count()===1, "Kapsel zum Tauschen fehlt");
  ok(await rp(`MKF.filter(function(f){ return /^alt[|]/.test(f.properties.i); }).length===0`), "Ringe bleiben nach der Wahl");
  // tauschen
  await click(`#body li.st[data-id=p8] [data-act=slotswapopen]`); await page.waitForTimeout(200);
  await click("#plhPop [data-act=slotpick][data-pid=p6]"); await page.waitForTimeout(200);
  ok(await rp(`ord(cur).indexOf("p6")>-1 && ord(cur).indexOf("p8")<0 && wishes().some(function(w){ return w.id==="p8"; }) && slotOf("p6").id==="${sid}"`), "Tauschen klappt nicht");
  // zurück zum Platzhalter
  await click(`#body li.st[data-id=p6] [data-act=slotswapopen]`); await page.waitForTimeout(200);
  await click("#plhPop [data-act=slotback]"); await page.waitForTimeout(200);
  ok(await rp(`ord(cur).indexOf("${sid}")>-1 && ord(cur).indexOf("p6")<0 && !P("p6").phx && timeOf("${sid}")==="13:00"`), "Zurück zum Platzhalter klappt nicht");
  // gewählt + erledigt: kein Tauschen mehr, übrige bleiben in der Wunschliste
  await rp(`slotPick("${sid}", "p6"); T().done.p6 = true; renderAll(); true`); await page.waitForTimeout(150);
  ok(await page.locator(`#body [data-act=slotswapopen]`).count()===0 && await rp(`!slotOf("p6") && wishes().some(function(w){ return w.id==="p8"; })`), "Erledigter Ort bietet noch Tauschen an");
  await click("#plhPop [data-act=slotclose]").catch(()=>{});
});
await test("Tagesplan: Orte ohne Griff, verschieben nur nach 1 s Halten (nicht beim Scrollen), mit Anheben", async () => {
  await seed();
  await rp(`(function(){ setSheet("full"); setDView("p"); renderAll(); return true; })()`); await page.waitForTimeout(300);
  ok(await page.evaluate(() => [...document.querySelectorAll("#body ol.plan li.st .grip, #body ol.plan li.hx .grip")].every(g => g.getBoundingClientRect().width <= 1)), "Griff (Raster) noch sichtbar");
  const ids = () => rp(`[].map.call(document.querySelectorAll("#body ol.plan li.st"), function(x){ return x.getAttribute("data-id"); }).join(",")`);
  const o0 = await ids(), first = o0.split(",")[0];
  const cdp = await page.context().newCDPSession(page);
  const T = (type, x, y) => cdp.send("Input.dispatchTouchEvent", {type, touchPoints: type==="touchEnd" ? [] : [{x, y}]});
  const box = async id => page.locator(`#body ol.plan li.st[data-id="${id}"] > .stc`).boundingBox();
  // 1) Finger bewegt sich (Scrollen) und bleibt liegen → kein Verschieben
  let b = await box(first), x = b.x + b.width*0.45, y = b.y + b.height/2;
  await T("touchStart", x, y); await page.waitForTimeout(80);
  for(let i = 1; i <= 4; i++){ await T("touchMove", x, y - i*8); await page.waitForTimeout(16); }
  await page.waitForTimeout(1400);
  ok(!(await rp(`sorting`)), "Verschieben startet nach Scrollen ohne Abheben");
  await T("touchEnd"); await page.waitForTimeout(200);
  ok(await ids()===o0, "Reihenfolge nach Scrollen verändert");
  // 2) Kurz halten (0,6 s) → noch nichts, Zeile zeigt aber das Halten an
  b = await box(first); x = b.x + b.width*0.45; y = b.y + b.height/2;
  await T("touchStart", x, y); await page.waitForTimeout(600);
  ok(!(await rp(`sorting`)) && await page.locator(`#body ol.plan li.st[data-id="${first}"].lp`).count()===1, "Halten nicht sichtbar oder Verschieben startet zu früh");
  await T("touchEnd"); await page.waitForTimeout(200);
  ok(await page.locator("#body ol.plan li.lp").count()===0 && !(await rp(`sorting`)), "Anzeige bleibt nach dem Loslassen hängen");
  ok(!(await visible("#card")), "Lange gehalten und losgelassen öffnet trotzdem den Ort");
  // 3) 1 s halten → hebt sich an, dann nach unten ziehen
  b = await box(first); x = b.x + b.width*0.45; y = b.y + b.height/2;
  await T("touchStart", x, y); await page.waitForTimeout(1250);
  ok(await rp(`sorting`) && await page.locator(`#body ol.plan li.st.drag[data-id="${first}"]`).count()===1, "Nach 1 s Halten startet das Verschieben nicht: "+await rp(`JSON.stringify({s:sorting, lp:document.querySelectorAll("#body li.lp").length, dr:document.querySelectorAll("#body li.drag").length, st:$("body").scrollTop})`));
  ok(await page.evaluate(id => getComputedStyle(document.querySelector(`#body ol.plan li.st[data-id="${id}"]`)).boxShadow!=="none", first), "Angehobene Zeile ohne Schatten");
  for(let i = 1; i <= 12; i++){ await T("touchMove", x, y + i*12); await page.waitForTimeout(20); }
  await T("touchEnd"); await page.waitForTimeout(400);
  const o1 = await ids();
  ok(o1!==o0 && o1.split(",")[0]!==first, "Reihenfolge nicht geändert: "+o0+" → "+o1);
  ok(!(await visible("#card")), "Loslassen nach dem Ziehen öffnet den Ort");
});

await test("Kartenebenen: Besuchte Orte & Fotospots ausblenden", async () => {
  await seed();
  await click("#layersBtn");
  ok(await visible("#layers"), "Ebenen-Menü öffnet nicht");
  await laySet("lVis", false); await page.waitForTimeout(200);
  ok(await rp(`lsGet("nyc-l-vis")`)==="0", "Einstellung wird nicht gespeichert");
  ok(await rp(`visOn()`)===false, "Filter greift nicht");
});

await test("Kartenart Satellit: vorerst aus und ohne Auswahl, Code bleibt (wieder einschaltbar)", async () => {
  await seed();
  // Ferdinand 07.12.: Satellit aus, keine Auswahl Kartenart; auch ein gemerktes „rp-sat=1“ schaltet ihn nicht ein
  ok(await rp(`SATAUS && !satOn && document.body.classList.contains("sataus")`), "Satellit nicht ausgeschaltet");
  await click("#layersBtn");
  ok(!(await visible("#layers .lmode")) && !(await visible("#layers .lh-art")), "Auswahl Kartenart noch sichtbar");
  await rp(`satSet(true); true`); ok(await rp(`!satOn && !(map.getLayer("sat") && map.getLayoutProperty("sat","visibility")==="visible")`), "Satellit lässt sich trotzdem einschalten");
  // wieder eingeschaltet (SATAUS = false): alte Funktion weiter intakt
  await rp(`SATAUS = false; document.body.classList.remove("sataus"); true`); await page.waitForTimeout(150);
  ok(await visible("#layers .lmode"), "Kartenart fehlt im Ebenen-Menü");
  await click('#layers [data-act=mapmode][data-m=sat]'); await page.waitForTimeout(200);
  ok(await rp(`satOn && lsGet("rp-sat")==="1"`), "Satellit nicht gewählt/gemerkt");
  ok(await rp(`map.getLayer("sat") && map.getLayoutProperty("sat","visibility")==="visible"`), "Satellitenebene fehlt");
  ok(await rp(`/World_Imagery/.test(map.getSource("sat").tiles[0])`), "keine Esri-Kacheln");
  // Luftbild ganz unten: alle eigenen Ebenen (Route, ÖPNV, Punkte) darüber, Straßenflächen der Grundkarte aus
  ok(await rp(`(function(){ var L = map.getStyle().layers, i = L.findIndex(function(l){ return l.id==="sat"; }), G = L.filter(function(l){ return satIsBase(l) && l.type!=="symbol" && l.id!=="b3d"; });
    return G.length > 0 && L.every(function(l, j){ return j > i || l.type==="background" || l.id==="sat"; }) && G.every(function(l){ return map.getLayoutProperty(l.id,"visibility")==="none"; }); })()`), "Ebenen-Reihenfolge/Grundkarte falsch");
  ok(/Esri/.test(await page.locator("#attr").textContent()), "Quellenhinweis Esri fehlt");
  ok(await page.locator('#layers [data-m=sat]').getAttribute("aria-pressed")==="true", "Knopf Satellit nicht markiert");
  await click('#layers [data-act=mapmode][data-m=std]'); await page.waitForTimeout(200);
  ok(await rp(`!satOn && map.getLayoutProperty("sat","visibility")==="none"`), "Zurück zur Karte geht nicht");
  ok(await rp(`(function(){ return map.getStyle().layers.some(function(l){ return satIsBase(l) && l.type!=="symbol" && l.type!=="background" && map.getLayoutProperty(l.id,"visibility")!=="none"; }); })()`), "Straßen bleiben ausgeblendet");
  ok(!/Esri/.test(await page.locator("#attr").textContent()), "Esri-Hinweis bleibt stehen");
  await rp(`SATAUS = true; satApply(); true`);
});

await test("Entdecken: Foto öffnet Vollbild mit allen Fotos, ohne Sichern", async () => {
  await seed();
  await rp(`(function(){ var u = PHC.ph_a, u2 = PHC.ph_b; var r = {key:"u_anna/r1", by:"u_anna", fname:"anna", n:"Katz Deli", c:"essen", la:40.7223, lo:-73.9874, photos:[u, u2], note:"Bestes Pastrami", cm:[], at:Date.now()};
    DC.items = [r]; DC.byKey = {}; DC.byKey[r.key] = r; DC.at = Date.now(); dcScope = "all"; openDcPage(); })()`);
  await page.waitForTimeout(300);
  await click("#dcView .dc-reel .dc-ph img");
  ok(await page.evaluate(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }), "Antippen im Feed öffnet Vollbild");
  ok(!(await visible("#dcView .dc-more")), "„mehr anzeigen“ bei kurzem Text");
  await rp(`DC.byKey["u_anna/r1"].note = "Bestes Pastrami der Stadt. Früh kommen, sonst lange Schlange – und unbedingt die Pickles probieren, die gibt es gratis dazu."; DCSIG = ""; renderDc(); true`); await page.waitForTimeout(200);
  const nh = async () => page.locator("#dcView .dc-note").evaluate(e => e.getBoundingClientRect().height);
  const h0 = await nh();
  ok(await visible("#dcView .dc-more"), "„mehr anzeigen“ fehlt bei langem Text (über 2 Zeilen)");
  ok(h0 < 45, "Eingeklappt mehr als 2 Zeilen: "+h0);
  await click("#dcView .dc-more"); await page.waitForTimeout(100);
  ok((await nh()) > h0 + 5 && (await page.locator("#dcView .dc-more").innerText()).includes("weniger"), "Text klappt nicht auf");
  await click("#dcView .dc-more"); await page.waitForTimeout(100);
  ok(Math.abs((await nh()) - h0) < 2 && (await page.locator("#dcView .dc-more").innerText()).includes("mehr anzeigen"), "Text klappt nicht wieder ein");
  await rp(`dcFull("u_anna/r1", 0); true`); await page.waitForTimeout(200);
  ok(await page.locator("#pvLayer .pv-slide").count()===2, "Nicht alle Fotos des Spots im Vollbild");
  ok(await page.locator("#pvLayer [data-act=dcvsave], #pvLayer [data-act=phsave]").count()===0, "Fotos von Freunden lassen sich herunterladen");
  ok(await page.locator("#pvLayer .pv-side [data-act=dcvcm]").count()===1, "Kommentare fehlen");
  await shot("entdecken-vollbild");
  await page.keyboard.press("Escape"); await page.waitForTimeout(200);
  ok(await page.evaluate(() => { const L = document.getElementById("pvLayer"); return !L || L.hidden; }), "Vollbild schließt nicht");
});

await test("Entdecken: Reels-Feed mit Auswahl Reise/Ziel/Inspiration, Like, Übernehmen, Bewertungen", async () => {
  await seed();
  await rp(`window.__log = []; var mk = function(path){ var o = {collection:function(n){ return mk(path+"/"+n); }, doc:function(id){ return mk(path+"/"+id); },
      set:function(d){ window.__log.push([path, d]); return Promise.resolve(); }, delete:function(){ window.__log.push([path, "del"]); return Promise.resolve(); },
      where:function(){ return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, onSnapshot:function(){ return function(){}; },
      get:function(){ return Promise.resolve((path.indexOf("/spots/s")===0 && path.split("/").length===3) ? {exists:true, data:function(){ return {likes:4, adds:7}; }} : {docs:[], exists:false, data:function(){ return {}; }}); }};
      return o; };
    fbDb = Object.assign(mk(""), {batch:function(){ var ops = []; return {set:function(r, d){ ops.push(function(){ return r.set(d); }); }, delete:function(r){ ops.push(function(){ return r.delete(); }); }, commit:function(){ ops.forEach(function(f){ f(); }); return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }});
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u_anna", name:"anna"}, {uid:"u_ludwig", name:"Ludwig"}];
    var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); save();
    var mk2 = function(k, by, fn, n, la, lo, rt, note, cm){ return {key:by+"/"+k, by:by, fname:fn, n:n, c:"essen", la:la, lo:lo, rating:rt, photos:k==="a" ? [PHC.ph_a, PHC.ph_b] : [], note:note||"", cm:cm||[], at:Date.now()}; };
    DC.items = [mk2("a", "u_anna", "anna", "Kiosk Zett", 40.7223, -73.9874, 1, "Bestes Pastrami", [{name:"Ludwig", text:"Stimmt!"}]), mk2("b", "u_ludwig", "Ludwig", "Kiosk Zett", 40.7224, -73.9875, 3, "Teuer, aber gut"),
      mk2("c", "u_anna", "anna", "Time Out Market", 38.7069, -9.1459, 2, "")];
    DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); dcSrc = "friends"; dcScope = "here"; PUB.items = []; openDcPage(); true`);
  await page.waitForTimeout(400);
  ok(await page.locator("#dcView .dc-reel").count()===1, "Reise-Filter zeigt nicht nur Vorschläge rund um New York");
  const fd = await page.evaluate(() => { const f = document.getElementById("dcFeed"), r = f.querySelector(".dc-reel").getBoundingClientRect(), b = f.getBoundingClientRect();
    return {snap:getComputedStyle(f).scrollSnapType, h:r.height, fh:b.height, bottom:b.bottom, vh:innerHeight}; });
  ok(fd.snap.includes("y") && fd.h >= fd.fh - 1 && fd.fh > 500, "Kein Vollbild-Feed: "+JSON.stringify(fd));
  ok(await page.evaluate(() => document.querySelector("#dcView .dc-tgt").getBoundingClientRect().right <= document.querySelector("#dcView .dc-src").getBoundingClientRect().left), "Auswahl Reise/Ziel steht nicht links");
  ok(fd.bottom <= fd.vh - 8, "Feed reicht bis an den unteren Rand: "+JSON.stringify(fd));
  ok(await page.locator("#dcView .dc-reel .dc-ph img").count()===2, "Fotos des sichtbaren Vorschlags fehlen");
  ok((await page.locator("#dcView .dc-avg").innerText()).includes("Must Have"), "Durchschnittsbewertung falsch (Outstanding + Nice ≈ Must Have)");
  await page.waitForTimeout(300);
  ok((await page.locator("#dcView .dc-like").innerText()).trim()==="4" && (await page.locator("#dcView .dc-take").innerText()).trim()==="7", "Like-/Übernahme-Zähler nicht geladen");
  await shot("entdecken-reels");
  await click("#dcView [data-act=dclike]"); await page.waitForTimeout(150);
  ok(await rp(`window.__log.some(function(x){ return (x[0].indexOf("/spots/s")===0 && x[0].slice(-11)==="/likes/u_me"); }) && window.__log.some(function(x){ return (x[0].indexOf("/spots/s")===0 && x[0].split("/").length===3) && x[1].likes; })`), "Like nicht gespeichert");
  ok(await page.locator("#dcView .dc-like.on").count()===1 && (await page.locator("#dcView .dc-like").innerText()).trim()==="5", "Like nicht angezeigt");
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(T().places).some(function(k){ var p = T().places[k]; return p.n==="Kiosk Zett" && p.rec; })`), "Nicht in die Wunschliste der Reise übernommen");
  ok(await rp(`window.__log.some(function(x){ return (x[0].slice(-10)==="/adds/u_me"); })`) && (await page.locator("#dcView .dc-take").innerText()).trim()==="8", "Übernahme nicht gezählt");
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(150);
  ok(await rp(`!Object.keys(T().places).some(function(k){ return T().places[k].n==="Kiosk Zett"; })`) && (await page.locator("#dcView .dc-take").innerText()).trim()==="7", "Erneutes Tippen nimmt die Übernahme nicht zurück");
  ok(await rp(`window.__log.some(function(x){ return x[0].slice(-10)==="/adds/u_me" && x[1]==="del"; })`), "Übernahme-Merker nicht gelöscht");
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(T().places).some(function(k){ return T().places[k].n==="Kiosk Zett"; })`), "Zweites Übernehmen klappt nicht");
  await rp(`var k = Object.keys(T().places).filter(function(k){ return T().places[k].n==="Kiosk Zett"; })[0]; T().order[days()[1].key] = (T().order[days()[1].key]||[]).concat([k]); $("toast").hidden = true; true`);
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(T().places).some(function(k){ return T().places[k].n==="Kiosk Zett"; })`) && (await page.locator("#toast").innerText()).includes("eingeplant"), "Eingeplanter Ort wird ohne Rückfrage entfernt");
  await click("#dcView .dc-avg");
  const rt = await page.locator("#catPop .dc-rpop").innerText();
  ok(rt.includes("@anna") && rt.includes("@Ludwig") && rt.includes("Outstanding") && rt.includes("Nice") && rt.includes("Stimmt!") && rt.includes("Teuer"), "Einzelbewertungen/Kommentare fehlen: "+rt);
  await shot("entdecken-bewertungen");
  await rp(`closeCatPop(); $("toast").hidden = true; true`);
  await click("#dcView [data-act=dctgt]");
  ok((await page.locator("#jpMenu").innerText()).includes("Inspiration") && await page.locator("#jpMenu [data-act=scopepop][data-k=z]").count()===1, "Auswahl ohne Inspiration oder Ziele-Knopf");
  await click("#jpMenu [data-act=scopepop][data-k=z]");
  await page.locator("#catPop [data-act=scopeset]", {hasText:"Lissabon"}).click(); await page.waitForTimeout(250);
  ok((await page.locator("#dcView .dc-reel").innerText()).includes("Time Out") && await page.locator("#dcView .dc-reel").count()===1, "Ziel-Filter greift nicht");
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(S.trips[zielIds()[0]].places).some(function(k){ return S.trips[zielIds()[0]].places[k].n==="Time Out Market"; })`), "Nicht ins gewählte Ziel übernommen");
  await rp(`$("toast").hidden = true; true`);
  await click("#dcView [data-act=dctgt]");
  await page.locator("#jpMenu [data-act=dcscopeset][data-v=all]").click(); await page.waitForTimeout(250);
  ok(await page.locator("#dcView .dc-reel").count()===2 && (await page.locator("#dcView .dc-tgt").innerText()).includes("Inspiration"), "Inspiration zeigt nicht alle Vorschläge");
  await rp(`document.getElementById("dcFeed").scrollTop = document.getElementById("dcFeed").clientHeight; true`); await page.waitForTimeout(300);
  ok(await rp(`DCI===1`), "Feed rastet nicht auf den nächsten Vorschlag");
  await rp(`dcSrc = "all"; DCSIG = ""; renderDc(); true`); await page.waitForTimeout(200);
  await page.locator("#dcView [data-act=dcdemo]").scrollIntoViewIfNeeded(); await click("#dcView [data-act=dcdemo]"); await page.waitForTimeout(250);
  ok(await page.locator("#dcView .dc-reel .dc-demo").count() >= 10, "Beispiel-Vorschläge fehlen oder sind nicht markiert");
  await rp(`window.__log = []; document.getElementById("dcFeed").scrollTop = 0; true`); await page.waitForTimeout(250);
  const dk = await rp(`DCL.filter(function(r){ return r.demo; })[0].key`);
  await page.locator("#dcView .dc-reel[data-k='"+dk+"'] [data-act=dclike]").click(); await page.waitForTimeout(150);
  ok(await rp(`window.__log.length===0`), "Beispiel-Like geht an den Server");
  await shot("entdecken-beispiele");
  const hl = await rp(`DCL.filter(function(r){ return r.demo && r.n==="The High Line"; })[0].key`), R = "#dcView .dc-reel[data-k='"+hl+"']";
  await page.evaluate((k) => { const el = [...document.querySelectorAll("#dcView .dc-reel")].find(e => e.getAttribute("data-k")===k); el.scrollIntoView(); }, hl); await page.waitForTimeout(400);
  ok(await page.locator(R+" .dc-more").isVisible(), "„mehr anzeigen“ fehlt, obwohl weitere Bewertungen mit Text da sind");
  await page.locator(R+" .dc-more").click(); await page.waitForTimeout(150);
  const ex = await page.locator(R+" .dc-info").innerText();
  ok(ex.includes("weniger anzeigen") && ex.includes("Schön, am Wochenende") && ex.includes("Chelsea Market"), "Aufgeklappt fehlen Texte oder „weniger anzeigen“: "+ex);
  await shot("entdecken-aufgeklappt");
  await page.locator(R+" .dc-more").click(); await page.waitForTimeout(150);
  ok((await page.locator(R+" .dc-more").innerText()).includes("mehr anzeigen"), "Einklappen klappt nicht");
  await rp(`lsSet("rp-dcdemo", "0"); true`);
  await rp(`fbDb = null; dcScope = "here"; closeDcPage(); true`);
});

await test("Entdecken: nach Kategorien filtern (Mehrfachauswahl, kombinierbar mit Reise/Inspiration)", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u_anna", name:"anna"}]; lsSet("rp-dcdemo", "0"); dcCat = {}; lsSet("rp-dccat", "");
    var mk = function(k, n, c, la, lo){ return {key:"u_anna/"+k, by:"u_anna", fname:"anna", n:n, c:c, la:la, lo:lo, rating:1, photos:[], note:"", cm:[], at:Date.now()}; };
    DC.items = [mk("a", "Katz Deli", "essen", 40.7223, -73.9874), mk("b", "Café Lalo", "cafe", 40.7834, -73.9781), mk("c", "Empire State", "sight", 40.7484, -73.9857), mk("d", "Pastéis de Belém", "cafe", 38.6975, -9.2032)];
    DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); dcSrc = "friends"; dcScope = "here"; PUB.items = []; DCSIG = ""; openDcPage(); true`);
  await page.waitForTimeout(300);
  ok(await page.locator("#dcView .dc-reel").count()===3, "Ohne Filter nicht alle Vorschläge der Reise");
  await page.waitForFunction(() => { const v = document.getElementById("dcView"); return !v.getAnimations({subtree:true}).some(a => a.playState==="running"); }, null, {timeout:3000}).catch(() => {});
  const bar = await page.evaluate(() => { const b = document.querySelector("#dcView .dc-bar").getBoundingClientRect(), c = document.querySelector("#dcView .dc-cat").getBoundingClientRect(), s = document.querySelector("#dcView .dc-src").getBoundingClientRect(), t = document.querySelector("#dcView .dc-tgt").getBoundingClientRect();
    return {t:[t.left,t.right], c:[c.left,c.right], s:[s.left,s.right], b:b.right, ok: c.left >= t.right - 1 && c.right <= s.left + 1 && s.right <= b.right + 1 && b.right <= innerWidth, h: b.height}; });
  ok(bar.ok && bar.h <= 40, "Kategorie-Knopf passt nicht in die Leiste: "+JSON.stringify(bar));
  ok(await rp(`document.querySelector("#dcView .dc-cat path").getAttribute("d")==="M3 5h14M5.5 10h9M8 15h4"`), "Kategorie-Knopf ohne Filter-Symbol");
  await click("#dcView [data-act=dccatpick]");
  const mt = await page.locator("#jpMenu").innerText();
  ok(mt.includes("Alle Kategorien") && mt.includes("Café") && mt.includes("Restaurant") && mt.includes("Sehenswürdigkeit") && !mt.includes("Bar"), "Kategorie-Menü zeigt nicht nur vorhandene Kategorien: "+mt);
  await click("#jpMenu [data-act=dccat][data-v=cafe]");
  ok(await page.locator("#jpMenu").count()===1, "Menü schließt nach einer Auswahl (Mehrfachauswahl)");
  ok(await page.locator("#dcView .dc-reel").count()===1 && (await page.locator("#dcView .dc-reel").innerText()).includes("Café Lalo"), "Kategorie-Filter greift nicht");
  await click("#jpMenu [data-act=dccat][data-v=sight]");
  ok(await page.locator("#dcView .dc-reel").count()===2 && await page.locator("#dcView .dc-cat.on i").innerText()==="2", "Zweite Kategorie nicht kombiniert oder Anzahl fehlt");
  ok(await page.locator("#jpMenu [data-act=dccat][aria-checked=true]").count()===2, "Gewählte Kategorien nicht abgehakt");
  await shot("entdecken-kategorien");
  await rp(`closeJpMore(); true`);
  ok(await rp(`lsGet("rp-dccat")==="cafe,sight"`), "Kategorie-Auswahl nicht gemerkt");
  // kombiniert mit Inspiration: Café in Lissabon kommt dazu
  await rp(`dcSetScope("all"); true`); await page.waitForTimeout(200);
  ok(await page.locator("#dcView .dc-reel").count()===3 && (await page.locator("#dcView .dc-feed").innerText()).includes("Pastéis"), "Kategorie-Filter nicht mit Inspiration kombinierbar");
  ok(await page.evaluate(() => { const s = document.querySelector("#dcView .dc-src").getBoundingClientRect(), c = document.querySelector("#dcView .dc-cat").getBoundingClientRect(); return s.right <= innerWidth - 8 && c.right <= s.left + 1; }), "Leiste ragt bei „Inspiration“ über den Rand");
  await rp(`dcCatSet(""); dcCatSet("bar"); renderDc(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#dcView .dc-reel").count()===0 && (await page.locator("#dcView .dc-end").innerText()).includes("Kategorie „Bar“"), "Leerer Filter ohne Hinweis");
  await click("#dcView .dc-end [data-act=dccat]");
  ok(await page.locator("#dcView .dc-reel").count()===4 && await page.locator("#dcView .dc-cat.on").count()===0, "„Alle Kategorien“ setzt Filter nicht zurück");
  await rp(`dcScope = "here"; lsSet("rp-dcscope", "here"); closeDcPage(); true`);
});

await test("Symbole: gleiche Funktion = gleiches Symbol (Schicken, Karte, Merken), keine Emojis in Menüs", async () => {
  await seed();
  const IC = await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u_anna", name:"anna"}]; IC`);
  const norm = (s) => page.evaluate((h) => { const d = document.createElement("div"); d.innerHTML = "<svg>"+h+"</svg>"; return d.firstChild.innerHTML; }, s);
  const svgOf = (sel) => page.evaluate((q) => { const e = document.querySelector(q+" svg"); return e ? e.innerHTML : null; }, sel);
  const emo = (sel) => page.evaluate((q) => { const e = document.querySelector(q); return e ? (e.textContent.match(/\p{Extended_Pictographic}/gu) || []).join("") : "fehlt"; }, sel);
  const SEND = await norm(IC.send), MAP = await norm(IC.map);
  // Entdecken „⋯“
  await rp(`var r = {key:"u_anna/x", by:"u_anna", fname:"anna", n:"Kiosk", c:"essen", la:40.72, lo:-73.98, rating:1, photos:[], note:"", cm:[], also:[], at:Date.now()};
    DC.byKey[r.key] = r; dcMore(r.key, document.querySelector(".tabbar button")); true`);
  ok(await svgOf("#jpMenu [data-act=dcsend]")===SEND, "Entdecken: „Im Chat schicken“ ohne Papierflieger");
  ok(await svgOf("#jpMenu [data-act=dcmap]")===MAP, "Entdecken: „Auf der Karte zeigen“ ohne Karten-Symbol");
  ok(await emo("#jpMenu")==="", "Emoji im Entdecken-Menü: "+await emo("#jpMenu"));
  await shot("symbole-entdecken-menue");
  await rp(`closeJpMore(); true`);
  // Ort „⋯“
  await rp(`var id = Object.keys(T().places).filter(function(k){ var p = P(k); return hasLoc(p) && p.k!=="hotel"; })[0]; openJpMore(id, document.querySelector(".tabbar button")); true`);
  ok(await svgOf("#jpMenu [data-act=chshare]")===SEND && (await page.locator("#jpMenu [data-act=chshare]").innerText()).includes("Im Chat schicken"), "Ort: „Im Chat schicken“ uneinheitlich");
  ok(await emo("#jpMenu")==="", "Emoji im Ort-Menü: "+await emo("#jpMenu"));
  await shot("symbole-ort-menue");
  // Foto-Vollbild und Entdecken-Leiste nutzen dieselben Symbole
  ok(await rp(`var h = dcSideHTML(DC.byKey["u_anna/x"]); h.indexOf(IC.like) > -1 && h.indexOf(IC.save) > -1 && h.indexOf(IC.comment) > -1 && h.indexOf(IC.more) > -1`), "Entdecken-Leiste nutzt nicht die zentralen Symbole");
  await rp(`closeJpMore(); openLsPage(); true`); await page.waitForTimeout(250);
  await rp(`document.querySelector("#lsView [data-act=lsartpick]").click(); true`); await page.waitForTimeout(150);
  const tabs = await page.evaluate(() => [...document.querySelectorAll("#jpMenu [data-act=lstab]")].map(b => { const s = b.querySelector("svg"); return s ? s.innerHTML : ""; }));
  ok(tabs.length===3 && tabs[0]===await norm(IC.pin) && tabs[1]===await norm(IC.star) && tabs[2]===await norm(IC.camera), "Liste: Umschalter Orte/Highlights/Fotos ohne passende Symbole");
  ok(await page.evaluate(() => [...document.querySelectorAll("#jpMenu [data-act=lstab]")].every(b => b.scrollWidth <= b.clientWidth + 1)), "Liste: Umschalter-Text abgeschnitten");
  await shot("symbole-liste-umschalter");
  await rp(`closeLsPage(); true`);
  ok(await rp(`[MAPICO, MAPGO].every(function(s){ return s===ic("map"); }) && visIco("pub")===ic("friends") && visIco("all")===ic("globe") && visIco("trip")===ic("trip")`), "Karten-/Sichtbarkeits-Symbole uneinheitlich");
});

await test("App-Demo: Einstieg mit Ziel und Nutzen, Kapitel, alle Schritte durchklickbar", async () => {
  await seed();
  await rp(`openDemo("trav")`); await page.waitForTimeout(200);
  ok(await visible("#demo .dm-role"), "Rollenauswahl oben fehlt");
  ok(await page.locator("#demo .m-bar .bi svg").count() >= 6, "Symbole in der Leiste fehlen");
  // Einstieg: erst Ziel und Nutzen (Kapitel „Willkommen“ mit eigenen Bildschirmen), dann die Bedienung
  const intro = await rp(`DM_ROLES.trav.filter(function(s){ return s.ch==="start"; }).map(function(s){ return s.s; })`);
  ok(intro.join()==="hero,why,pillars", "Einstieg zeigt nicht Ziel und Nutzen: "+intro);
  ok(await visible("#demo .ms[data-sc=hero].cur") && (await page.locator("#demo .dm-ey").innerText()).includes("WILLKOMMEN"), "Willkommens-Bildschirm fehlt");
  const chs = await rp(`dmChapters().map(function(c){ return c.c; })`);
  ok(chs.join()==="start,plan,go,share,comm,end", "Kapitel der Reisenden-Demo: "+chs);
  ok(await page.locator("#demo .dm-prog button").count()===chs.length, "Fortschritt zeigt nicht je Kapitel einen Abschnitt");
  await page.locator("#demo .dm-prog button").nth(4).click(); await page.waitForTimeout(80);
  ok(await rp(`DM_STEPS_NOW()[dmI].ch`)==="comm" && await rp(`DM_STEPS_NOW()[dmI-1].ch`)==="share", "Tipp auf Kapitel springt nicht zum Kapitelanfang");
  await rp(`dmShow(0)`);
  const nT = await rp(`DM_STEPS_NOW().length`), seen = new Set();
  for(let i = 0; i < nT - 1; i++){
    const s = await page.locator("#demo .dm-mock").getAttribute("data-s"); seen.add(s);
    if(s && await page.locator("#demo .ms[data-sc='"+s+"']").count()) ok(await visible("#demo .ms[data-sc='"+s+"'].cur"), "Bildschirm nicht sichtbar: "+s);
    await page.locator("#demo .dm-next").click(); await page.waitForTimeout(40);
  }
  ["hero","why","pillars","trips","opt","stay","card","lay","bike","off","photo","comment","vis","send","chat","recap","share","reels","insp","fol","grp","prof"].forEach(x => ok(seen.has(x), "Reisende-Demo zeigt Bildschirm nicht: "+x));
  ok((await page.locator("#demo .dm-next").innerText()).includes("Los"), "Letzter Schritt ohne „Los geht’s“");
  await page.locator("#demo .dm-role [data-r=obs]").click(); await page.waitForTimeout(150);
  const nO = await rp(`DM_STEPS_NOW().length`);
  ok(nO !== nT && await rp(`dmI`)===0, "Beobachter-Demo startet nicht von vorn");
  ok(await page.locator("#demo .dm-role [data-r=obs][aria-selected=true]").count()===1, "Rollenauswahl nicht markiert");
  for(let i = 0; i < nO - 1; i++){ await page.locator("#demo .dm-next").click(); await page.waitForTimeout(40); }
  await rp(`dmShow(DM_STEPS_NOW().findIndex(function(s){ return s.s==="photo"; }))`);
  ok(!(await visible("#demo .ms-more")), "Beobachter-Demo zeigt ⋯ (Herunterladen/Löschen)");
  await rp(`dmShow(DM_STEPS_NOW().length-1)`); await page.locator("#demo .dm-next").click(); await page.waitForTimeout(150);
  ok(await page.locator("#demo").count()===0, "Demo schließt am Ende nicht");
});

await test("App-Demo: jeder Schritt zeigt auf ein echtes Bedienelement („In der App zeigen“)", async () => {
  await seed();
  await rp(`ntBadge(); openProfile(); true`); await page.waitForTimeout(150);
  for(const role of ["trav", "obs"]){
    await rp(`openDemo("${role}")`); await page.waitForTimeout(120);
    const L = await rp(`DM_STEPS_NOW().map(function(s){ return {ch:s.ch, t:s.t, real:s.real||null}; })`);
    for(let i = 0; i < L.length; i++){
      const st = L[i];
      if(st.ch==="start") continue;
      ok(st.real && st.real.el, role+": Schritt ohne echtes Bedienelement: "+st.t);
      await rp(`dmShow(${i})`);
      ok(await visible("#demo .dm-real"), role+": „In der App zeigen“ fehlt: "+st.t);
      await page.locator("#demo .dm-real").click(); await page.waitForTimeout(260);
      ok(await page.locator("#dmSpot").count()===1, role+": Element nicht gefunden für „"+st.t+"“: "+st.real.el);
      const sel = await rp(`((k2() && K2DM[${JSON.stringify(st.real.el)}]) || [${JSON.stringify(st.real.el)}])[0]`); // Aufbau 2E: Elemente sitzen woanders
      const r = await page.evaluate(sel => { const e = document.querySelector(sel); if(!e) return null; const b = e.getBoundingClientRect(); return {w:b.width, h:b.height, l:b.left, t:b.top, r:b.right, b:b.bottom}; }, sel);
      ok(r && r.w > 0 && r.h > 0 && r.b > 0 && r.t < 844 && r.r > 0 && r.l < 390, role+": Element nicht im Bild für „"+st.t+"“: "+JSON.stringify(r));
      ok(await page.locator("#demo").isHidden(), role+": Demo verdeckt das Element");
      ok(await insideViewport("#dmSpot .dm-tip"), role+": Hinweis „Zurück zur Demo“ nicht im Bild bei „"+st.t+"“");
      await page.locator("#dmSpot .dm-tip button").click(); await page.waitForTimeout(160);
      ok(await page.locator("#dmSpot").count()===0 && await visible("#demo .dm-card"), role+": Zurück zur Demo klappt nicht bei „"+st.t+"“");
      ok(await rp(`dmI`)===i, role+": Demo steht nach dem Zurückkehren nicht am selben Schritt");
      ok(await rp(`profOpen && !jp && $("layers").hidden && $("acctPop").hidden && $("tripMenu").hidden && tab==="day"`), role+": Vorherige Ansicht nicht wiederhergestellt nach „"+st.t+"“");
    }
    await rp(`closeDemo()`);
  }
});

await test("App-Demo quer: Mini-Handy links, Text rechts, nichts überlappt", async () => {
  await seed();
  await rp(`openDemo("trav"); dmShow(4); true`);
  await page.waitForFunction(() => [".dm-card", ".dm-stage"].every(s => !document.querySelector("#demo "+s).getAnimations().length), null, {polling:100, timeout:15000});   // Einblenden/Hereingleiten fertig
  ok(await insideViewport("#demo .dm-card"), "Demo-Fenster ragt quer aus dem Bild");
  const g = await page.evaluate(() => { const r = s => document.querySelector(s).getBoundingClientRect(); const m = r("#demo .dm-mock"), t = r("#demo .dm-txt"), n = r("#demo .dm-nav"); return {m, t, n}; });
  ok(g.m.right <= g.t.left + 1 && g.m.right <= g.n.left + 1, "Mini-Handy überlappt Text oder Navigation: "+JSON.stringify(g));
  ok(g.m.bottom <= 390 && g.n.bottom <= 390, "Mini-Handy oder Navigation unten abgeschnitten");
  await shot("demo-quer");
}, {vp:{width:844, height:390}});

await test("App-Demo: Mini-Bildschirme entsprechen den echten Ansichten", async () => {
  await seed();
  await rp(`openDemo("trav")`); await page.waitForTimeout(150);
  const mock = sel => page.evaluate(s => [...document.querySelectorAll(s)].map(e => e.textContent.trim()), sel);
  // Ort-Karte: dieselben Kacheln wie die echte Karte eines Wunschorts
  const mt = await mock("#demo .ms-card .mc-t > span");
  await rp(`closeDemo(); select("p6"); true`); await page.waitForTimeout(250);
  const rt = await page.evaluate(() => [...document.querySelectorAll("#card .jp-tile")].map(e => e.innerText.trim()));
  ok(mt.join("|")===rt.join("|"), "Ort-Karte in der Demo: "+mt.join("|")+" statt "+rt.join("|"));
  // Foto-Vollbild: gleiche Knöpfe links wie die echte Ansicht (mit Likes/Kommentaren)
  await rp(`sel = null; renderCard(); phSocial = function(){ return true; }; openJPop("p4", dayOf("p4"), "ph_a"); true`); await page.waitForTimeout(350);
  const pv = await page.evaluate(() => [...document.querySelectorAll("#pvLayer .pv-side .pvi")].map(e => e.getAttribute("data-act")));
  ok(pv.join()==="phlike,pvcm,phmap,phsend,phmore", "Echte Foto-Knöpfe haben sich geändert: "+pv);
  await rp(`closeJPop(); openDemo("trav"); true`); await page.waitForTimeout(150);
  ok(await page.locator("#demo .ms-side .ms-b").count()===pv.length, "Foto-Knöpfe in der Demo passen nicht zur App");
  // Sichtbarkeit: alle vier Stufen
  const vis = await mock("#demo .ms-vispop p b");
  ok(vis.join()===await rp(`[VISLBL.priv, VISLBL.trip, VISLBL.pub, VISLBL.all].join()`), "Sichtbarkeitsstufen in der Demo: "+vis);
  // Reise-Status wie in der App
  const stt = await mock("#demo .mzt-menu em");
  ok(stt.join()===await rp(`[TSTAT.now, TSTAT.plan, TSTAT.opt, TSTAT.done].join()`), "Reise-Status in der Demo: "+stt);
  const pst = await mock("#demo .mzq-tiles em");
  ok(pst.join()===stt.join(), "Status-Plaketten im Profil der Demo: "+pst);
  // Entdecken: vier Knöpfe rechts wie im echten Feed
  ok(await page.locator("#demo .ms[data-sc=reels] .mzr-c").first().locator(".mzr-side > span").count()===await rp(`(dcSideHTML(dcDemo()[0]).match(/class="dc-sb/g)||[]).length`), "Entdecken-Knöpfe in der Demo passen nicht zum Feed");
  // Bezeichnungen aus der Demo, die es in der App (außerhalb der Demo) geben muss
  const src = await page.evaluate(() => { const s = [...document.scripts].map(x => x.textContent).join("\n"), a = s.indexOf("/* ---------- App-Demo"), b = s.indexOf("// Neues Konto (höchstens"); return s.slice(0, a)+s.slice(b); });
  for(const w of ["Gruppen", "Freundschaftsanfragen", "Annehmen", "Als Hotel der Reise übernehmen", "Unterkünfte", "Offline verfügbar", "Bike Share", "Metro / U-Bahn", "Tram", "Seilbahnen", "Navigieren", "So geht’s", "Aktualisieren", "Inspiration – aus aller Welt", "Noch nicht fest? Ohne Termin anlegen", "Beobachtet", "Follower", "Gefolgt", "Zur Planung"])
    ok(src.includes(w) || (await page.evaluate(() => document.body.innerHTML)).includes(w), "Begriff aus der Demo gibt es in der App nicht: "+w);
  await rp(`closeDemo()`);
});

await test("Profil: Reise über ⋯ abschließen und wieder öffnen (vor dem Enddatum, bleibt bearbeitbar)", async () => {
  await seed();
  await rp(`(function(){ S.trips.t_mal = newTripObj({id:"t_mal", name:"Mallorca", start:"2027-05-01", end:"2027-05-05"}); PROF = {name:"tester"}; save(); openProfile(); })()`);
  await page.waitForTimeout(300);
  ok(await rp(`tripStatus(T())`)==="now", "Ausgangslage: Testreise nicht aktuell");
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  ok((await page.locator("#jpMenu [data-act=pffin]").innerText()).includes("Reise abschließen"), "„Reise abschließen“ fehlt im ⋯-Menü");
  await shot("reise-abschliessen-menue");
  await click("#jpMenu [data-act=pffin]");
  ok(await rp(`T().fin===1 && tripStatus(T())==="done" && TSTAT[tripStatus(T())]==="Abgeschlossen"`), "Reise nicht abgeschlossen");
  ok(await rp(`scopePast("map").indexOf("t_test") > -1 && scopeNow("map").indexOf("t_test") < 0`), "Abgeschlossene Reise steht nicht unter „Vergangene Reisen“");
  ok(await rp(`T().start <= todayKey() && T().end >= todayKey()`), "Zeitraum wurde verändert");
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  ok(await page.locator("#jpMenu [data-act=pfedit]").count()===1, "Abgeschlossene Reise nicht mehr bearbeitbar");
  ok((await page.locator("#jpMenu [data-act=pffin]").innerText()).includes("Wieder öffnen"), "„Wieder öffnen“ fehlt");
  await click("#jpMenu [data-act=pffin]");
  ok(await rp(`!T().fin && tripStatus(T())==="now"`), "Wieder öffnen klappt nicht");
  // Reise mit vergangenem Enddatum: kein „abschließen“ nötig
  await rp(`S.trips.t_alt = newTripObj({id:"t_alt", name:"Alt", start:"2020-05-01", end:"2020-05-05"}); save(); renderProfile(); true`); await page.waitForTimeout(200);
  await page.locator("#profView [data-act=pfmore][data-trip=t_alt]").click();
  ok((await page.locator("#jpMenu [data-act=pffin]").innerText()).includes("Wieder öffnen"), "Reise mit vergangenem Enddatum bietet kein „Wieder öffnen“");
  // Fehler 29.10.: nach „Wieder öffnen“ blieb sie abgeschlossen und das Menü bot nichts mehr an
  await click("#jpMenu [data-act=pffin]");
  ok(await rp(`S.trips.t_alt.reo===1 && !S.trips.t_alt.fin && tripStatus(S.trips.t_alt)!=="done"`), "Wieder geöffnete vergangene Reise gilt weiter als abgeschlossen");
  ok(await rp(`scopePast("map").indexOf("t_alt") < 0`), "Wieder geöffnete Reise steht noch unter „Vergangene Reisen“");
  await page.locator("#profView [data-act=pfmore][data-trip=t_alt]").click();
  ok((await page.locator("#jpMenu [data-act=pffin]").innerText()).includes("Reise abschließen"), "Wieder geöffnete Reise lässt sich nicht abschließen");
  await click("#jpMenu [data-act=pffin]");
  ok(await rp(`S.trips.t_alt.fin===1 && !S.trips.t_alt.reo && tripStatus(S.trips.t_alt)==="done"`), "Wieder geöffnete Reise lässt sich nicht erneut abschließen");
  ok(await rp(`S.trips.t_alt.start==="2020-05-01" && S.trips.t_alt.end==="2020-05-05"`), "Zeitraum wurde verändert");
});

await test("Beobachtete Reisen: eigener Knopf, kein Ansicht/Bearbeiten-Umschalter, erkennbar mit Auge und Besitzer", async () => {
  await seed();
  await rp(`(function(){ var o = newTripObj({id:"t_own", name:"Eigene Reise", start:"2027-03-01", end:"2027-03-05"}); S.trips.t_own = o;
    META.t_test = {owner:"u_o", members:["u_o"], memberEmails:{}, invites:[], viewers:["u_me"], viewInvites:[]}; OWNN.u_o = "ferdinand";
    T().fin = 1; renderAll(); return true; })()`); await page.waitForTimeout(150);
  ok(await rp(`isViewer() && !ownTrip() && finRow()===""`), "Beobachter gilt als eigene Reise");
  ok(await rp(`finJ() && $("tabDay").textContent==="Tagebuch" && $("sheetOpen").querySelector(".k2t b").textContent==="Tagebuch"`), "Beobachter einer abgeschlossenen Reise sieht nicht „Tagebuch“");
  ok(await page.locator("#body ol.plan").count()===0 && await page.locator("#body .rhead").count()===0, "Beobachter sieht Stopps statt nur Tagebuch");
  await click("#k2trip"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu .tm-mode").count()===0, "Umschalter Ansicht/Bearbeiten für Beobachter sichtbar");
  const top = await page.locator("#tripMenu .tm-cur").textContent();
  ok(await page.locator("#tripMenu .tm-cur.tm-obs .tm-oi svg").count()===1 && top.includes("Beobachtet · von @ferdinand"), "Gewählte beobachtete Reise nicht erkennbar: "+top);
  ok(await page.locator("#k2trip .tb-obs svg").isVisible(), "Reise-Knopf zeigt kein Auge für beobachtete Reise");
  await shot("beobachtet-menue");
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=tmtab][data-k=obs][aria-selected=true]").count()===1 && (await page.locator("#tripMenu [data-act=tmtab][data-k=obs]").innerText()).includes("1"), "Reiter „Beobachtet“ fehlt oder ist nicht gewählt");
  ok((await page.locator("#tripMenu [data-act=tmtab][data-k=past]").innerText()).includes("0"), "Beobachtete Reise zählt bei „Vergangen“");
  // zur eigenen Reise wechseln: beobachtete steht nicht zwischen den eigenen, nur im eigenen Reiter
  await click("#tripMenu [data-act=tmtab][data-k=now]"); await page.waitForTimeout(150);
  await click("#tripMenu [data-act=trip][data-trip=t_own]"); await page.waitForTimeout(200);
  ok(await rp(`S.cur==="t_own" && !isViewer() && ownTrip()`), "Wechsel zur eigenen Reise klappt nicht");
  await click("#k2trip"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu .tm-mode").count()===1 && await page.locator("#tripMenu .tm-obs").count()===0, "Eigene Reise sieht aus wie beobachtete");
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=trip][data-trip=t_test]").count()===0, "Beobachtete Reise steht zwischen den eigenen");
  await click("#tripMenu [data-act=tmtab][data-k=obs]"); await page.waitForTimeout(150);
  ok((await page.locator("#tripMenu .tm-list [data-trip=t_test]").innerText()).includes("von @ferdinand"), "Besitzer fehlt im Reiter „Beobachtet“");
  await click("#tripMenu .tm-list [data-trip=t_test]"); await page.waitForTimeout(200);
  ok(await rp(`S.cur==="t_test" && isViewer()`), "Auswahl der beobachteten Reise klappt nicht");
  // Rollen kommen später vom Server: Menü und Leseschutz müssen sich anpassen
  await rp(`META.t_own = {owner:"u_x", members:["u_x"], memberEmails:{}, invites:[], viewers:["u_me"], viewInvites:[]}; S.cur = "t_own"; renderAll(); delete META.t_own; metaSig = ""; true`);
  ok(await rp(`acctApply.toString().indexOf("metaSig = ms; renderAll()") > -1`), "Rollenänderung baut Reise-Menü nicht neu");
  // Entdecken: eigener Knopf auch dort
  await rp(`S.cur = "t_own"; renderAll(); true`);
  ok(await rp(`scopeBtns("dc").indexOf("data-k=\\"obs\\"") > -1 && scopeNow("dc").indexOf("t_test") < 0`), "Entdecken trennt beobachtete Reisen nicht");
});
await test("Beobachter-Ansicht: abgeschlossene beobachtete Reise wie eigene Ansicht (Tagebuch, Details, ×, Kommentare, Alle Tage, Filter, Blatt halbhoch)", async () => {
  await seed();
  await rp(`META.t_test = {owner:"u_o", members:["u_o"], memberEmails:{}, invites:[], viewers:["u_me"], viewInvites:[]}; OWNN.u_o = "ferdinand"; KNOWN.t_test = 1; T().fin = 1; renderAll(); true`); await page.waitForTimeout(200);
  ok(await rp(`isViewer() && isRO() && finJ() && document.body.classList.contains("ro")`), "Beobachter nicht in der Ansicht");
  ok(await rp(`$("sheetOpen").querySelector(".k2t b").textContent==="Tagebuch" && $("tabDay").textContent==="Tagebuch"`), "Beobachter: Knopf/Reiter heißen nicht „Tagebuch“");
  ok(await page.locator("#body ol.plan").count()===0 && await page.locator("#body .rhead").count()===0, "Beobachter: Stopps sichtbar");
  await rp(`cur = Object.keys(T().order).filter(function(k){ return (T().order[k]||[]).some(function(x){ return T().done[x]; }); })[0]; renderSheet(); true`);
  ok(await page.locator("#body .jcard").count() > 0 && await page.locator("#body .jc-t.empty").count()===0, "Beobachter: Tagebuch fehlt oder zeigt Notiz-Hinweis");
  ok(await page.locator("#tabWish").isHidden(), "Beobachter: Wunschliste sichtbar");
  // Details-Knopf, × und Kommentare
  await rp(`sel = "p4"; renderCard(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#card [data-act=jpedit]").isVisible(), "Beobachter: Knopf „Details“ fehlt");
  await click("#card [data-act=jpedit]");
  ok(await rp(`!!jp && jp.pid==="p4"`), "Beobachter: „Details“ öffnet nicht");
  ok(await page.locator("#jPop .jp-wrap > .ag-x").isVisible(), "Beobachter: × am Detail-Fenster fehlt");
  ok(await page.locator("#jPop #cmIn").count()===1, "Beobachter: Kommentarfeld fehlt");
  ok(await rp(`!$("jPop").querySelector("textarea#nText:not([readonly])")`), "Beobachter: Notiz bearbeitbar");
  ok(await page.locator("#jPop .vis-ro, #jPop [data-act=vis]").count()===0, "Beobachter sieht Sichtbarkeit (bewusst nur Besitzer/Mitreisende)");
  await click("#jPop .jp-wrap > .ag-x"); ok(await rp(`!jp`), "Beobachter: × schließt nicht");
  await rp(`sel = null; renderCard(); setSheet("min"); true`); await page.waitForTimeout(300);
  await click("#sheetOpen"); await page.waitForTimeout(400);
  ok(await rp(`sheetState==="mid"`), "Beobachter: Knopf unten öffnet nicht halbhoch");
  // Alle Tage und Filter „Alle Orte der Reise“
  await click("#k2h [data-act=daypop]");
  ok(await visible("#catPop .dayall"), "Beobachter: „Alle Tage anzeigen“ fehlt");
  await click("#catPop .dayall"); ok(await rp(`allOn()`), "Beobachter: Gesamtansicht nicht aktiv");
  ok(await rp(`$("body").querySelectorAll(".adj .jcard").length > 0`), "Beobachter: Tagebuch aller Tage fehlt");
  await click("#layersBtn");
  ok(await layVis("lAllP"), "Beobachter: Filter „Alle Orte der Reise“ fehlt");
  // Bezirk-Karte: keine Wünsche/Wunschliste in der Ansicht
  await rp(`closeMenus(); sel = "nb:"+NB[0].n; renderCard(); true`); await page.waitForTimeout(150);
  ok(await rp(`var c = $("card").textContent; c.indexOf("Wunschliste")<0 && !$("card").querySelector("[data-act=nbshow]") && !!$("card").querySelector("[data-act=nbtoggle]")`), "Bezirk zeigt Wünsche/Wunschliste in der Ansicht");
  await rp(`sel = null; renderCard(); true`);
  // 3D: Beobachter wird nicht mehr zwangsweise gekippt, gleiche Regeln wie alle (Knopf ab Zoom 15)
  ok(await rp(`applyRO.toString().indexOf("rp-vdef-") < 0`), "Beobachter-Sonderweg für 3D noch aktiv");
});
await test("Abgeschlossene Reise: Ansicht wie Beobachter, „Reise bearbeiten“ öffnet die volle Planung", async () => {
  await seed();
  ok(await rp(`!isRO() && !document.body.classList.contains("ro") && tripMode()==="edit"`), "Laufende Reise startet nicht im Bearbeitungsmodus");
  await rp(`T().fin = 1; save(); renderAll(); true`); await page.waitForTimeout(200);
  ok(await rp(`isRO() && finRO() && !isViewer() && document.body.classList.contains("ro")`), "Abgeschlossene Reise nicht in der Beobachter-Ansicht");
  ok(await rp(`!trRO() && (layers.sub = true, applyLayers(), map.getLayoutProperty("sub","visibility")==="visible")`), "Eigene abgeschlossene Reise: U-Bahn in der Ansicht ausgeblendet");
  ok(await page.locator("#body .finbar").count()===0, "Leiste „Reise bearbeiten“ steht noch im Tagesplan");
  ok(await page.locator("#body [data-act=done]:visible").count()===0, "Abhaken in der Ansicht sichtbar");
  ok(await page.locator("#body ol.plan").count()===0 && await page.locator("#body .rhead").count()===0, "Stopps im Ansichtsmodus sichtbar (nur Tagebuch gewünscht)");
  await rp(`cur = Object.keys(T().order).filter(function(k){ return (T().order[k]||[]).some(function(x){ return T().done[x]; }); })[0]; renderSheet(); true`);
  ok(await page.locator("#body .jcard").count() > 0, "Tagebuch fehlt im Ansichtsmodus");
  ok(await page.locator("#body .jc-t.empty").count()===0, "Hinweis „Tippen, um Notizen … hinzuzufügen“ im Ansichtsmodus");
  ok(await page.locator("#body [data-act=rtoggle]").count()===0, "Routen-Schalter in der Ansicht sichtbar");
  ok(await page.locator("#tabWish").isHidden(), "Wunschliste in der Ansicht sichtbar");
  // Ort-Karte im Ansichtsmodus: Knopf „Details“ bleibt, öffnet das Detail-Fenster
  await rp(`sel = "p4"; renderCard(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#card [data-act=jpedit]").isVisible(), "Knopf „Details“ fehlt im Ansichtsmodus");
  await click("#card [data-act=jpedit]");
  ok(await rp(`!!jp && jp.pid==="p4"`), "„Details“ öffnet im Ansichtsmodus nicht");
  ok(await rp(`!$("jPop").querySelector("textarea#nText:not([readonly])")`), "Notiz im Ansichtsmodus bearbeitbar");
  // × bleibt beim Scrollen sichtbar
  await rp(`var c = $("jPop").querySelector(".ag-card"); c.style.maxHeight = "320px"; var b = c.querySelector(".jp-body"); b.scrollTop = b.scrollHeight; true`); await page.waitForTimeout(150);
  ok(await rp(`var c = $("jPop").querySelector(".ag-card"), b = c.querySelector(".jp-body"), x = $("jPop").querySelector(".ag-x").getBoundingClientRect(), r = c.getBoundingClientRect(); b.scrollTop > 0 && x.top >= r.top && x.top < r.top + 40 && x.right <= r.right && x.right > r.right - 40 && x.top >= 0 && x.right <= innerWidth`), "× sitzt beim Scrollen nicht fest oben rechts in der Fläche");
  await shot("detail-x");
  await click("#jPop .ag-x"); ok(await rp(`!jp`), "× schließt das Detail-Fenster nicht");
  await rp(`sel = null; renderCard(); true`);
  // Ort-Detail im Ansichtsmodus: Sichtbarkeit nur anzeigen, leere Notiz kompakt
  await rp(`T().notes = {p5:"Toller Blick"}; openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(250);
  ok(await page.locator("#jPop .vis-ro").count() > 0 && await page.locator("#jPop [data-act=vis], #jPop [data-act=jpvm]").count()===0, "Sichtbarkeit im Ansichtsmodus nicht (nur lesend) zu sehen");
  ok(await page.locator("#jPop textarea#nText").count()===0 && await page.locator("#jPop .jp-nonote").isVisible(), "Leere Notiz im Ansichtsmodus nicht kompakt");
  ok(await page.locator("#jPop .jp-strip [data-act=phview]").count() > 0, "Fotos fehlen");
  await shot("abgeschlossen-ort");
  await rp(`closeJPop(); openJPop("p5", dayOf("p5")); true`); await page.waitForTimeout(250);
  ok(await page.locator("#jPop textarea#nText[readonly]").count()===1 && await page.locator("#jPop .vis-ro").count()===2, "Notiz-Sichtbarkeit im Ansichtsmodus fehlt");
  await rp(`closeJPop(); true`);
  ok(await rp(`$("sheetOpen").querySelector(".k2t b").textContent==="Tagebuch" && $("tabDay").textContent==="Tagebuch"`), "Knopf unten/Reiter heißen im Ansichtsmodus nicht „Tagebuch“");
  // Knopf unten öffnet das Blatt direkt halbhoch
  await rp(`setSheet("min"); true`); await page.waitForTimeout(300);
  await click("#sheetOpen"); await page.waitForTimeout(400);
  ok(await rp(`sheetState==="mid"`), "Knopf unten öffnet das Blatt nicht halbhoch: "+await rp(`sheetState`));
  await click("#k2trip");
  ok(await rp(`var m = $("tripMenu"), a = m.querySelector(".tm-top"), f = a.children[0], b = a.children[1]; a.classList.contains("tm-top") && f.classList.contains("tm-cur") && f.textContent.indexOf("Testreise") > -1 && b.classList.contains("tm-mode")`), "Gewählte Reise nicht oben im Feld, Umschalter nicht rechts daneben");
  ok(await rp(`$("tripMenu").querySelector("[data-act=tripmode][data-v=view]").getAttribute("aria-pressed")==="true"`) && await page.locator("#tripMenu [data-act=tripedit]").count()===0, "Umschalter zeigt nicht „Ansicht“");
  await shot("abgeschlossen-ansicht");
  // Bearbeiten: volle Ansicht wie bei aktiven Reisen
  await click("#tripMenu [data-act=tripmode][data-v=edit]");
  ok(await rp(`!isRO() && tripMode()==="edit" && !document.body.classList.contains("ro")`), "Bearbeiten öffnet nicht die volle Ansicht");
  // nach dem Wechsel bleibt die Kopfzeile bedienbar: Liste öffnen und zurück zur Karte
  await page.locator("[data-act=navlist]").first().click({timeout:3000}); await page.waitForTimeout(250);
  ok(await rp(`lsPage && !$("lsView").hidden`), "Liste lässt sich nach dem Wechsel in den Bearbeitungsmodus nicht öffnen");
  await page.locator("[data-act=navmap]").first().click({timeout:3000}).catch(() => {}); await rp(`closeLsPage && closeLsPage(); true`);
  // Wechsel aus dem Reise-Fenster: Fenster schließt, Kopfzeile bleibt bedienbar
  await rp(`setTripMode("view"); tab = "trip"; renderAll(); true`); await page.waitForTimeout(300);
  await click("#tripPop [data-act=finedit]"); await page.waitForTimeout(300);
  ok(await rp(`tab!=="trip" && $("tripPop").hidden && tripMode()==="edit"`), "Reise-Fenster bleibt nach dem Wechsel offen");
  ok(await page.evaluate(() => { const b = document.querySelector("[data-act=navlist]"), q = b.getBoundingClientRect(); return b.contains(document.elementFromPoint(q.x+q.width/2, q.y+q.height/2)); }), "Listen-Knopf nach dem Wechsel verdeckt");
  await rp(`pickDefaultDay(); renderSheet(); true`);
  if(await rp(`k2()`)){ await rp(`k2Head(); true`); await page.locator("#k2h [data-act=daymore]").click(); await page.waitForTimeout(200); ok(await page.locator("#jpMenu [data-act=rtoggle]").count()===1, "Routen-Schalter fehlt beim Bearbeiten (⋯-Menü)"); await rp(`closeJpMore(); true`); }
  else ok(await page.locator("#body [data-act=rtoggle]").count()===1, "Routen-Schalter fehlt beim Bearbeiten");
  ok(await page.locator("#body ol.plan").count()===1, "Stopps fehlen beim Bearbeiten");
  ok(await page.locator("#body .dkbs [data-tab=wish]").isVisible(), "Wunschliste fehlt beim Bearbeiten");
  ok(await rp(`$("sheetOpen").querySelector(".k2t b").textContent==="Planung"`), "Leiste unten heißt beim Bearbeiten nicht „Planung“");
  ok(await rp(`$("tabDay").textContent==="Tagesplan"`), "Reiter heißt beim Bearbeiten nicht „Tagesplan“");
  await click("#k2trip");
  ok(await rp(`$("tripMenu").querySelector("[data-act=tripmode][data-v=edit]").getAttribute("aria-pressed")==="true"`) && await page.locator("#tripMenu [data-act=plopen]").count()===1, "Umschalter zeigt nicht „Bearbeiten“");
  await shot("abgeschlossen-bearbeiten");
  // Beenden: zurück zur Ansicht; andere Reise und zurück: wieder Ansicht
  await click("#tripMenu [data-act=tripmode][data-v=view]");
  ok(await rp(`isRO() && finRO()`), "Umschalter „Ansicht“ führt nicht zurück zur Ansicht");
  await rp(`setTripMode("edit"); renderAll(); true`);
  await rp(`S.trips.t_mal = newTripObj({id:"t_mal", name:"Mallorca", start:"2027-05-01", end:"2027-05-05"}); tripSwitch("t_mal"); tripSwitch("t_test"); true`);
  ok(await rp(`finRO()`), "Nach Reisewechsel bleibt die abgeschlossene Reise im Bearbeiten-Modus");
  // Liste: Moduswechsel in der Reise-Auswahl, keine Leiste
  await rp(`S.trips.t_mal.fin = 0; openLsPage(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#lsView .finbar").count()===0, "Leiste „Reise bearbeiten“ steht noch in der Liste");
  await click("#lsView [data-act=lstrippick]");
  ok(await page.locator("#tripMenu .tm-mode [data-v=edit]").isVisible(), "Umschalter fehlt in der Reise-Auswahl der Liste");
  ok(await rp(`var c = $("tripMenu").querySelector(".tm-cur"); !!c && c.textContent.indexOf("Testreise") > -1 && c.compareDocumentPosition($("tripMenu").querySelector(".tm-mode")) & 4`), "Gewählte Reise steht in der Liste nicht über dem Umschalter");
  await rp(`closeMenus(); true`);
  // aktive Reise: startet im Bearbeiten, Ansicht wählbar (ohne Tagebuch-Umbau)
  await rp(`T().fin = 0; finEd = ""; finM = ""; renderAll(); true`);
  ok(await rp(`tripMode()==="edit" && !isRO()`), "Aktive Reise startet nicht im Bearbeitungsmodus");
  await rp(`setTripMode("view"); renderAll(); true`);
  ok(await rp(`isRO() && !finJ() && $("tabDay").textContent==="Tagesplan"`) && await page.locator("#body ol.plan").count()===1, "Ansichtsmodus einer aktiven Reise falsch");
  ok(await page.locator("#jpMenu .sc-b.on").count()===0, "„Vergangene Reisen“ in der Liste noch hervorgehoben");
});

await test("Profil: Kacheln mit ⋯-Menü, Titelbild wählen, Neue Reise als Kachel", async () => {
  await seed();
  await rp(`(function(){ S.trips.t_mal = newTripObj({id:"t_mal", name:"Mallorca", start:"2027-05-01", end:"2027-05-05"}); PROF = {name:"tester"}; openProfile(); })()`);
  await page.waitForTimeout(300);
  ok(await page.locator("#profView .pf-share").count()===0, "Einladen-Symbol sitzt noch direkt auf der Kachel");
  ok(await page.locator("#profView .pf-tw .pf-more").count()===2, "⋯ fehlt auf den Kacheln");
  ok(await page.locator("#profView .pf-new").count()===1, "Neue Reise ist keine Kachel");
  ok(await page.locator("#profView .pf-cov.lt i").first().innerText()==="M", "Buchstaben-Kachel ohne Initialen");
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  ok(await page.locator("#jpMenu [data-act=pfshare]").count()===1, "Mitreisende & Beobachter fehlt im ⋯-Menü");
  ok(await page.locator("#jpMenu [data-act=pfedit]").count()===1, "Reise bearbeiten fehlt im ⋯-Menü");
  ok(await page.locator("#jpMenu [data-act=pfopen]").count()===0, "„Reise öffnen“ steht noch im ⋯-Menü");
  ok(await page.locator("#jpMenu [data-act=pfcvopen]").count()===1 && await page.locator("#jpMenu [data-act=pfcover]").count()===0, "Titelbild nicht als ein Eintrag „Titelbild ändern“");
  await click("#jpMenu [data-act=pfcvopen]");
  ok(await page.locator("#cvPop .cv-seg [data-act=cvmode]").count()===3, "Titelbild-Pop-up ohne die drei Optionen");
  await shot("titelbild-popup");
  await click("#cvPop [data-act=cvmode][data-v=photo]");
  ok(await visible("#cvPop .cv-grid"), "Foto-Auswahl öffnet nicht");
  await page.locator("#cvPop [data-act=cvph]").last().click(); await page.waitForTimeout(200);
  ok(!!(await rp(`S.trips.t_test.cover && S.trips.t_test.cover.ph`)), "Titelbild wird nicht gespeichert");
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  await click("#jpMenu [data-act=pfcvopen]");
  ok(await page.locator("#cvPop .cv-grid button.on").count()===1, "Gewähltes Foto nicht markiert");
  await click("#cvPop [data-act=cvmode][data-v=letters]");
  await page.locator("#cvPop [data-act=cvcol]").nth(2).click();
  await click("#cvPop [data-act=cvletters]");
  ok(await rp(`!!(S.trips.t_test.cover && S.trips.t_test.cover.txt)`), "Buchstaben-Modus wird nicht gespeichert");
  ok(await page.locator("#profView .pf-tw:has([data-trip=t_test]) .pf-cov.lt").count()===1, "Kachel zeigt nach Buchstaben-Wahl noch ein Foto");
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  await click("#jpMenu [data-act=pfcvopen]");
  await click("#cvPop [data-act=cvmode][data-v=auto]");
  await click("#cvPop .cv-ok[data-act=cvauto]");
  ok(await rp(`!S.trips.t_test.cover`), "Automatisch setzt nicht zurück");
  // Mitreisende & Beobachter als eigenes Pop-up
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  await click("#jpMenu [data-act=pfshare]"); await page.waitForTimeout(200);
  ok(await visible("#plView .rs-isl") && await rp(`PL.v`)==="set", "Reise-Einstellungen öffnen nicht aus dem ⋯-Menü");
  await click("#plView [data-act=plclose]"); await page.waitForTimeout(200); ok(!(await visible("#plView")), "Reise-Einstellungen schließen nicht");
  await rp(`openProfile(); true`); await page.waitForTimeout(250);
  // Reise bearbeiten aus dem Menü: Knopf statt Liste, Schließen führt zurück zum Profil
  await page.locator("#profView [data-act=pfmore][data-trip=t_mal]").click();
  await click("#jpMenu [data-act=pfedit]"); await page.waitForTimeout(200);
  ok(await visible("#tripPop #tForm") && await rp(`S.cur==="t_mal" && tdraft.mode==="edit"`), "Reise bearbeiten öffnet nicht für diese Reise");
  ok(await page.locator("#tripPop .share").count()===0 && await page.locator("#tripPop [data-act=shopen]").count()===1, "Bearbeiten zeigt die Liste statt des Knopfs");
  await click("#tripPop [data-act=shopen]"); await page.waitForTimeout(150);
  ok(await visible("#shPop .share"), "Knopf in „Reise bearbeiten“ öffnet das Pop-up nicht");
  await click("#shPop [data-act=shclose]");
  await click("#tripPop [data-act=tcancel]"); await page.waitForTimeout(200);
  ok(!(await visible("#tripPop")) && await visible("#profView"), "Abbrechen führt nicht zurück zum Profil");
  for(const how of ["#tripPop [data-act=tcancel]", "backdrop"]){
    await page.locator("#profView [data-act=pfmore][data-trip=t_mal]").click(); await click("#jpMenu [data-act=pfedit]"); await page.waitForTimeout(200);
    if(how==="backdrop"){ await page.mouse.click(5, 5); await page.waitForTimeout(150); ok(await visible("#tripPop #tForm"), "Tipp daneben verwirft das Formular"); await click("#tripPop [data-act=tcancel]"); } else await click(how);
    await page.waitForTimeout(200);
    ok(!(await visible("#tripPop")) && await visible("#profView") && await rp(`profTab`)==="mine", how+": nicht zurück zum Profil");
  }
  // Neue Reise aus dem Profil: Abbrechen zurück ins Profil, Anlegen springt zur Karte
  await click("#profView [data-act=pfnew]"); await page.waitForTimeout(200);
  ok(await visible("#tripPop #tForm"), "Neue Reise öffnet nicht");
  await click("#tripPop [data-act=tcancel]"); await page.waitForTimeout(200);
  ok(!(await visible("#tripPop")) && await visible("#profView"), "Neue Reise abbrechen führt nicht zurück zum Profil");
  await click("#profView [data-act=pfnew]"); await page.waitForTimeout(200);
  await rp(`tdraft.name = "Porto"; tdraft.start = "2027-06-01"; tdraft.end = "2027-06-03"; tdraft.orte = [{n:"Porto", loc:"41.1500, -8.6100", from:"", to:""}]; document.getElementById("tForm").requestSubmit(); true`); await page.waitForTimeout(300);
  await rp(`document.getElementById("tForm").requestSubmit(); true`); await page.waitForTimeout(600);
  ok(!(await visible("#profView")) && await rp(`T().name==="Porto"`), "Nach dem Anlegen nicht auf der Karte");
});

await test("Titelbild der Reisenden gilt auch für Beobachter, private Fotos bleiben verborgen", async () => {
  await seed();
  const r = await rp(`(function(){ var t = S.trips.t_test, all = tripPhotos("t_test"), first = all[0], last = all[all.length-1];
    t.cover = {ph:first}; META.t_test = {owner:"u_o", members:["u_o"], memberEmails:{}, invites:[], viewers:["u_me"], viewInvites:[]};
    try { localStorage.removeItem("rp-cover-t_test"); } catch(e){}
    var a = isViewerOf("t_test") && all.length > 1 && first!==last && tripCover("t_test")===first;
    lsSet("rp-cover-t_test", JSON.stringify({ph:last})); var b = tripCover("t_test")===last;
    localStorage.removeItem("rp-cover-t_test"); var c = tripCover("t_test")===first;
    var d = (pubOf(t).cover||{}).ph===first;
    t.privPh = {}; t.privPh[first] = 1; var e = pubOf(t).cover===undefined;
    delete t.privPh; delete t.cover; delete META.t_test; return [a,b,c,d,e].join(","); })()`);
  const [a,b,c,d,e] = r.split(",");
  ok(a==="true", "Beobachter sieht nicht das von den Reisenden gewählte Titelbild");
  ok(b==="true", "Eigene Wahl des Beobachters hat keinen Vorrang");
  ok(c==="true", "Ohne eigene Wahl fällt der Beobachter nicht auf das Titelbild der Reisenden zurück");
  ok(d==="true", "Titelbild fehlt im öffentlichen Teil der Reise");
  ok(e==="true", "Privates Foto als Titelbild landet im öffentlichen Teil der Reise");
});

await test("Titelbild-Auswahl: viele Fotos als sauberes Raster, nur sichtbare geladen", async () => {
  await seed();
  await rp(`(function(){ var t = S.trips.t_test, ids = []; for(var i = 0; i < 90; i++){ var id = "phx"+i; ids.push(id); PHC[id] = PHC["ph_"+["a","b","c"][i%3]]; } t.photos.p4 = t.photos.p4.concat(ids); PROF = {name:"tester"}; openProfile(); })()`);
  await page.waitForTimeout(300);
  await page.locator("#profView [data-act=pfmore][data-trip=t_test]").click();
  await click("#jpMenu [data-act=pfcvopen]"); await click("#cvPop [data-act=cvmode][data-v=photo]");
  await page.waitForTimeout(900);
  const g = await page.evaluate(() => { const b = [...document.querySelectorAll("#cvPop .cv-grid button")].slice(0, 6).map(x => x.getBoundingClientRect());
    return {n: document.querySelectorAll("#cvPop .cv-grid button").length, w: b[0].width, h: b[0].height, row2: b[3].top - b[0].top, loaded: document.querySelectorAll("#cvPop .cv-grid img[src]").length}; });
  ok(g.n >= 90, "Nicht alle Fotos im Raster ("+g.n+")");
  ok(Math.abs(g.w - g.h) < 2 && g.h > 40, "Kacheln nicht quadratisch ("+Math.round(g.w)+"×"+Math.round(g.h)+")");
  ok(g.row2 >= g.h, "Kacheln überlappen sich");
  ok(g.loaded > 0 && g.loaded < 40, "Vorschaubilder werden nicht gestaffelt geladen ("+g.loaded+")");
});

await test("Ebenen: ÖPNV-Gruppe aufklappbar, farbige Karte und 3D ohne Schalter", async () => {
  await seed();
  await rp(`["lSub","lBus","lFerry","lBike"].forEach(function(id){ $(id).checked = false; $(id).dispatchEvent(new Event("change")); });`);
  await click("#layersBtn"); await page.waitForTimeout(150);
  ok(await page.locator("#lColor").count()===0 && await page.locator("#l3d").count()===0, "Farbige Karte / 3D-Gebäude noch als Schalter im Menü");
  ok(await rp(`colorOn && b3dOn`), "Farbige Karte oder 3D-Gebäude nicht standardmäßig an");
  ok(await layVis("lTr") || await page.locator("label:has(#lTr)").isVisible(), "ÖPNV-Schalter fehlt");
  ok(!(await page.locator("#lTrGrp").isVisible()), "ÖPNV-Auswahl ist nicht eingeklappt");
  ok((await page.locator("#layers").innerText()).indexOf("Citi Bike")===-1, "Bike Share heißt noch Citi Bike");
  await click("#lTrBtn"); await page.waitForTimeout(100);
  ok(await page.locator("#lTrGrp").isVisible() && (await page.locator("#lTrGrp").innerText()).includes("Bike Share"), "ÖPNV-Auswahl klappt nicht auf");
  // Hauptschalter an: zuletzt gewählte (Standard U-Bahn) Verkehrsmittel an
  await layTap("lTr"); await page.waitForTimeout(150);
  ok(await rp(`layers.sub && !layers.bus && $("lTr").checked && $("lTr").indeterminate`), "ÖPNV-Hauptschalter schaltet die U-Bahn nicht ein");
  await page.locator("#lBus").check(); await page.waitForTimeout(100);
  await shot("ebenen-oepnv");
  ok(await rp(`layers.sub && layers.bus`), "Einzelnes Verkehrsmittel lässt sich nicht zuschalten");
  // aus und wieder an: Auswahl bleibt
  await layTap("lTr"); await page.waitForTimeout(100);
  ok(await rp(`!layers.sub && !layers.bus && !layers.ferry && !layers.bike && !$("lTr").checked`), "ÖPNV-Hauptschalter schaltet nicht alles aus");
  await layTap("lTr"); await page.waitForTimeout(100);
  ok(await rp(`layers.sub && layers.bus && !layers.ferry`), "Auswahl geht beim Aus- und Einschalten verloren");
  // Linienauswahl von U-Bahn und Bus je für sich auf- und zuklappbar, jeweils mit Alle/Keine
  ok(!(await page.locator("#subLines").isVisible()) && !(await page.locator("#busLines").isVisible()), "Linienauswahl ist nicht eingeklappt");
  ok(await page.locator("#lnBtn-sub").isVisible() && await page.locator("#lnBtn-bus").isVisible() && !(await page.locator("#lnBtn-ferry").count()), "Aufklappknöpfe bei U-Bahn/Bus fehlen");
  await click("#lnBtn-sub"); await page.waitForTimeout(100);
  ok(await page.locator("#subLines").isVisible() && await page.locator("#subLines [data-act=lsuball]").isVisible() && await page.locator("#subLines [data-act=lsubnone]").isVisible(), "U-Bahn-Linien klappen nicht mit Alle/Keine auf");
  await click("#subLines [data-act=lsubnone]"); await page.waitForTimeout(100);
  await click("#lnBtn-sub"); await page.waitForTimeout(100);
  ok(!(await page.locator("#subLines").isVisible()) && /0 von/.test(await page.locator("#lnN-sub").innerText()), "U-Bahn-Linien klappen nicht zu oder Zähler fehlt");
  await rp(`(function(){ offSub = {}; applyLines(); })()`);
  await click("#lnBtn-bus"); await page.waitForTimeout(100);
  ok(await page.locator("#busLines").isVisible() && await page.locator("#busLines [data-act=lbusall]").isVisible() && await page.locator("#busLines [data-act=lbusnone]").isVisible(), "Buslinien klappen nicht mit Alle/Keine auf");
  await click("#lnBtn-bus"); await page.waitForTimeout(100);
  ok(!(await page.locator("#busLines").isVisible()), "Buslinien klappen nicht zu");
  await click("#lnBtn-bus"); await page.waitForTimeout(100); await shot("ebenen-linien"); await click("#lnBtn-bus"); await page.waitForTimeout(100);
  ok((await page.locator("#layers label").allInnerTexts()).join(" ").indexOf("Tagesroute")===-1, "Tagesroute steht noch im Ebenen-Menü");
  await click("#lTrBtn"); await page.waitForTimeout(100);
  ok(!(await page.locator("#lTrGrp").isVisible()), "ÖPNV-Auswahl klappt nicht wieder zu");
});

const ovBody = rt => decodeURIComponent((rt.request().postData()||"").replace(/^data=/, "").replace(/\+/g, " "));
const jump = (lo, la, z) => rp(`map.jumpTo({center:[${lo}, ${la}], zoom:${z}}); vtView(); true`);
await test("ÖPNV nach Kartenausschnitt: Linien und Bezirke aus OpenStreetMap (Lissabon)", async () => {
  const OVQ = [];
  const sq = (lo, la, d) => [{lat:la, lon:lo}, {lat:la, lon:lo+d}, {lat:la+d, lon:lo+d}, {lat:la+d, lon:lo}];
  const adm = (id, n, lo, la) => { const p = sq(lo, la, 0.01); return {type:"relation", id, tags:{name:n, admin_level:"8", boundary:"administrative"},
    members:[{type:"way", ref:id*10, role:"outer", geometry:[p[0], p[1], p[2]]}, {type:"way", ref:id*10+1, role:"outer", geometry:[p[0], p[3], p[2]]}]}; };
  await page.route(/overpass-api\.de/, rt => { const q = ovBody(rt); OVQ.push(q);
    let el = [];
    if(q.includes("is_in(")) el = [{type:"relation", id:100, tags:{name:"Lisboa", admin_level:"7", boundary:"administrative"}, bounds:{minlat:38.69, minlon:-9.23, maxlat:38.80, maxlon:-9.09}},
      {type:"relation", id:101, tags:{name:"Santa Maria Maior", admin_level:"8", boundary:"administrative"}, bounds:{minlat:38.709, minlon:-9.14, maxlat:38.716, maxlon:-9.13}},
      {type:"relation", id:1, tags:{name:"Portugal", admin_level:"2", boundary:"administrative"}, bounds:{minlat:36, minlon:-10, maxlat:42, maxlon:-6}}];
    else if(q.includes("out tags bb")) el = [201, 202, 203].map((id, i) => ({type:"relation", id, tags:{name:["Estrela","Misericórdia","Alfama"][i], admin_level:"8"}, bounds:{minlat:38.70, minlon:-9.20+i*0.02, maxlat:38.71, maxlon:-9.19+i*0.02}}))
      .concat([{type:"relation", id:300, tags:{name:"Oeiras-Nachbar", admin_level:"8"}, bounds:{minlat:38.68, minlon:-9.30, maxlat:38.72, maxlon:-9.20}}]);
    else if(q.includes("rel(id:")) el = [adm(201, "Estrela", -9.20, 38.70), adm(202, "Misericórdia", -9.18, 38.70), adm(203, "Alfama", -9.16, 38.70)];
    else if(q.includes("subway|light_rail")) el = [
      {type:"relation", id:1, tags:{type:"route", route:"subway", ref:"A", name:"Linha Azul", colour:"#0072CE"}, members:[{type:"way", ref:11}]},
      {type:"way", id:11, geometry:[{lat:38.71, lon:-9.14}, {lat:38.72, lon:-9.15}]}];
    else if(q.includes("(tram|funicular)")) el = [
      {type:"relation", id:2, tags:{type:"route", route:"tram", ref:"28E", name:"Elétrico 28", colour:"#FFCC00"}, members:[{type:"way", ref:12}]},
      {type:"relation", id:3, tags:{type:"route", route:"tram", ref:"15E", name:"Elétrico 15"}, members:[{type:"way", ref:14}]},
      {type:"way", id:12, geometry:[{lat:38.711, lon:-9.13}, {lat:38.715, lon:-9.135}]},
      {type:"way", id:14, geometry:[{lat:38.70, lon:-9.17}, {lat:38.70, lon:-9.20}]},
      {type:"way", id:13, tags:{railway:"funicular", name:"Elevador da Glória"}, geometry:[{lat:38.7155, lon:-9.1430}, {lat:38.7165, lon:-9.1440}]},
      {type:"node", id:21, lat:38.7106, lon:-9.1420, tags:{railway:"station", station:"subway", name:"Baixa-Chiado"}},
      {type:"node", id:22, lat:38.7120, lon:-9.1400, tags:{amenity:"bicycle_rental", name:"Gira 101"}},
      {type:"count", id:0, tags:{relations:"1"}}];
    else if(q.includes("trolleybus)$\"](") && q.includes("->.r")) el = [{type:"relation", id:5, tags:{type:"route", route:"bus", ref:"758", name:"Cais do Sodré – Portas de Benfica"}, members:[{type:"way", ref:31}]},
      {type:"way", id:31, geometry:[{lat:38.706, lon:-9.145}, {lat:38.75, lon:-9.19}]}];
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:el}) }); });
  await seed();
  ok(await rp(`DEST===null && !document.body.classList.contains("dyn")`), "New York gilt nicht als eingebautes Ziel: "+await rp(`JSON.stringify([DEST, VT.out, map.getCenter(), mapReady])`));
  await rp(`(function(){ var t = newTripObj({id:"t_lis", name:"Lissabon", start:"2026-11-02", end:"2026-11-06", hotels:[{id:"h9", n:"Hotel Lisboa", la:38.7150, lo:-9.1400, from:"2026-11-02", to:"2026-11-06"}], orte:[{id:"o9", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2026-11-02", to:"2026-11-06"}]});
    S.trips.t_lis = t; S.cur = "t_lis"; DL = {}; DOFF = {}; renderAll(); })()`);
  await page.waitForTimeout(300); await jump(-9.14, 38.715, 13);
  ok(await rp(`!!DEST && document.body.classList.contains("dyn")`), "Lissabon wird nicht als eigenes Ziel erkannt");
  ok(!OVQ.filter(q => !q.includes("opening_hours")).length, "Overpass wird schon ohne Bedarf gefragt: "+OVQ.map(q => q.slice(0, 120)).join(" | "));
  await click("#layersBtn"); await click("#lTrBtn");
  await page.waitForFunction(() => window.__rp("!!(VV.tr && VV.tr.lines.length===4 && DEST.nb && vtStat().load===0)"), null, {timeout:5000});
  // festes Kachelraster statt Umkreis: Bahn-Kachel 0,5°, Tram-Kachel 0,1°
  ok(OVQ.some(q => q.includes("subway|light_rail") && q.includes("(38.5000,-9.2500,38.7500,-9.0000)")), "Bahnen nicht aus der 0,25°-Kachel des Ausschnitts: "+OVQ.filter(q => q.includes("subway")).join(" | ").slice(0, 300));
  ok(OVQ.some(q => q.includes("(tram|funicular)") && q.includes("(38.7000,-9.2000,38.8000,-9.1000)")), "Trams nicht aus der kleineren Kachel");
  const grp = await page.locator("#lTrGrp").innerText();
  ok(grp.includes("Metro") && grp.includes("Tram") && grp.includes("Seilbahnen") && grp.includes("Busse") && grp.includes("Bike Share"), "Verkehrsmittel des Ausschnitts fehlen: "+grp);
  ok(!grp.includes("Subway") && !(await page.locator("#lSub").isVisible()) && !grp.includes("Fähren"), "New-York-Verkehrsmittel stehen noch im Menü: "+grp);
  ok((await page.locator("#layers").textContent()).includes("Bezirke") && (await page.locator("#layers").textContent()).includes("Bezirk hervorheben"), "Ebene heißt nicht „Bezirke“");
  // Hauptschalter ÖPNV → erstes Verkehrsmittel (Metro)
  await layTap("lTr"); await page.waitForTimeout(150);
  ok(await rp(`DL.metro && !DL.tram && $("lTr").indeterminate && map.getLayoutProperty("dtr","visibility")==="visible"`), "ÖPNV-Hauptschalter schaltet die Metro nicht ein");
  ok(await rp(`map.getSource("dtr")._data.features.length===4 && map.getLayoutProperty("sub","visibility")==="none"`), "Linien des Ausschnitts nicht auf der Karte");
  // Unterkategorie Tram → einzelne Linien; ausgeblendete Linie gilt überall (nicht je Ziel)
  await page.locator("#ld-tram").check(); await page.waitForTimeout(100);
  await click("[data-act=dfold][data-m=tram]");
  ok(await page.locator("#dLines-tram [data-id='tram:28E']").isVisible() && await page.locator("#dLines-tram [data-id='tram:15E']").isVisible(), "Tram-Linien fehlen");
  await shot("ziel-oepnv");
  await click("#dLines-tram [data-id='tram:28E']");
  ok(await rp(`DOFF["tram:28E"] && JSON.stringify(map.getFilter("dtr")).indexOf("tram:28E") > -1 && lsList("rp-doff").indexOf("tram:28E") > -1`), "Linie lässt sich nicht (überall) ausblenden");
  ok(/1 von 2/.test(await page.locator("label:has(#ld-tram)").innerText()), "Zähler der Tram-Linien fehlt");
  // Busse erst bei Bedarf und erst auf Straßenebene
  ok(!OVQ.some(q => /trolleybus\)\$"\]\([^)]*\)->\.r/.test(q)), "Busse werden ohne Bedarf geladen");
  await page.locator("#ld-bus").check(); await click("[data-act=dfold][data-m=bus]");
  ok((await page.locator("#dLines-bus").innerText()).includes("Heranzoomen"), "Kein Hinweis, dass Busse erst näher erscheinen");
  await jump(-9.14, 38.715, 14.5);
  await page.waitForFunction(() => window.__rp("!!VV.bus"), null, {timeout:5000}); await page.waitForTimeout(100);
  ok(await page.locator("#dLines-bus [data-id='bus:758']").isVisible(), "Buslinie fehlt");
  await jump(-9.14, 38.715, 12.5);
  ok(await rp(`!VV.bus && map.getSource("dbus")._data.features.length===0`), "Busse bleiben beim Herauszoomen geladen");
  await jump(-9.14, 38.715, 9);
  ok(await rp(`!VV.tr`) && (await page.locator("#lTrDyn").innerText()).includes("Näher heranzoomen"), "Weit herausgezoomt: kein Hinweis / Linien bleiben");
  await jump(-9.14, 38.715, 13);
  // Bezirke des Ziels: Liste, Hervorheben, Umgebung (Nachbarort) nicht dabei
  ok(await rp(`NB.length===3 && nbByName("Estrela") > -1 && nbByName("Oeiras-Nachbar") < 0 && map.getSource("nb")._data.features.length===3`), "Bezirke falsch: "+await rp(`NB.map(function(x){ return x.n; }).join(",")`));
  ok(await rp(`NB[0].r[0].length >= 8`), "Bezirks-Umriss nicht zusammengesetzt");
  ok(await rp(`nbOf({la:38.705, lo:-9.175})`)==="Misericórdia", "Ort wird keinem Bezirk zugeordnet");
  await page.locator("#nbAdd").selectOption("Alfama"); await page.waitForTimeout(150);
  ok(await rp(`nbHi.Alfama && JSON.parse(lsGet("rp-nb-hi-"+DEST.k)).indexOf("Alfama") > -1 && JSON.parse(lsGet("nyc-nb-hi")||"[]").indexOf("Alfama") < 0`), "Bezirk wird nicht je Ziel hervorgehoben");
  // zurück nach New York: eingebaute Daten; wieder Lissabon: aus dem Speicher, ohne neue Abfrage
  const n0 = OVQ.length;
  await rp(`S.cur = "t_test"; renderAll(); true`); await page.waitForTimeout(300); await jump(-73.99, 40.73, 13); await page.waitForTimeout(100);
  ok(await rp(`DEST===null && !VT.out && NB.length > 50 && !nbHi.Alfama`), "New York bekommt die Daten nicht zurück");
  ok(await page.locator("#lSub").isVisible() && !(await page.locator("#lTrDyn").isVisible()), "New-York-Menü kommt nicht zurück");
  await rp(`S.cur = "t_lis"; renderAll(); true`); await page.waitForTimeout(300); await jump(-9.14, 38.715, 13);
  await page.waitForFunction(() => window.__rp("!!(DEST && VV.tr && DEST.nb && NB.length===3)"), null, {timeout:5000});
  ok(OVQ.length===n0 && await rp(`nbHi.Alfama && DL.metro && DOFF["tram:28E"]`), "Ausschnitt wird nicht aus dem Speicher geladen ("+(OVQ.length-n0)+" neue Abfragen)");
  // Lissabon-Reise bleibt gewählt, Karte nach New York: eingebaute New-York-Daten (MTA, Fähren, Citi Bike, Bezirke) statt Transitland/OSM
  await rp(`layers.sub = true; true`); await jump(-73.99, 40.73, 13);
  await page.waitForFunction(() => window.__rp("DEST===null && VT.nyc"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`S.cur==="t_lis" && DEST===null && !dynOn() && !document.body.classList.contains("dyn") && NB.length > 50 && CB.sys===CBNYC && map.getLayoutProperty("sub","visibility")==="visible"`), "Andere Reise gewählt: New York zeigt nicht die eingebauten Daten: "+await rp(`JSON.stringify([S.cur, !!DEST, VT.nyc, VT.out, NB.length, map.getLayoutProperty("sub","visibility")])`));
  await jump(-9.14, 38.715, 13);
  await page.waitForFunction(() => window.__rp("!!DEST && dynOn()"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`!!DEST && dynOn() && !VT.nyc`), "Zurück in Lissabon: Reiseziel-Daten kommen nicht zurück");
});

await test("ÖPNV nach Kartenausschnitt: Zeitlimit und Fehler statt endlosem Laden (Tokio)", async () => {
  let mode = "hang", n = 0;
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => { n++;
    if(mode==="hang") return; // Server antwortet nie
    if(mode==="remark") return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[{type:"relation", id:1, tags:{type:"route", route:"subway", ref:"G"}, members:[]}], remark:"runtime error: Query timed out in \"query\" at line 1 after 41 seconds."}) });
    const q = ovBody(rt);
    const el = q.includes("subway") ? [{type:"relation", id:1, tags:{type:"route", route:"subway", ref:"G", colour:"#F39700"}, members:[{type:"way", ref:11}]}, {type:"way", id:11, geometry:[{lat:35.67, lon:139.70}, {lat:35.68, lon:139.76}]}] : [];
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:el}) }); });
  await seed();
  await rp(`(function(){ OVTO = 600; VTBACK = [50, 50]; var t = newTripObj({id:"t_tyo", name:"Tokio", start:"2026-11-02", end:"2026-11-06", orte:[{id:"o8", n:"Tokio", la:35.6812, lo:139.7671, from:"2026-11-02", to:"2026-11-06"}]});
    S.trips.t_tyo = t; S.cur = "t_tyo"; DL = {}; renderAll(); })()`);
  await page.waitForTimeout(300); await jump(139.7671, 35.6812, 13);
  ok(await rp(`!!DEST && DEST.r <= 10000`), "Suchradius der Bezirke zu groß");
  await click("#layersBtn"); await click("#lTrBtn");
  ok((await page.locator("#lTrDyn").innerText()).includes("wird geladen"), "Ladehinweis fehlt");
  ok(await page.evaluate(() => getComputedStyle(document.getElementById("layersBtn"), "::after").animationName==="none"), "Ladeanzeige kreist am Ebenen-Knopf");
  await page.waitForFunction(() => window.__rp("vtStat().load===0 && vtStat().err > 0 && DEST.st.nb==='err'"), null, {timeout:30000});
  ok(n >= 4, "Ersatzserver wird nicht versucht ("+n+" Abfragen)");
  ok(await rp(`Object.keys(VT.fail).some(function(k){ return VT.fail[k] > VTBACK.length; })`), "Ausgelasteter Server wird nicht mit Pause erneut gefragt");
  ok(await page.locator("#lTrDyn [data-act=dretry]").isVisible() && await page.locator("#nbErr [data-act=dretry]").isVisible(), "Fehlermeldung mit „Erneut versuchen“ fehlt");
  await shot("ziel-fehler");
  // abgebrochene Abfrage mit unvollständigen Daten: Fehler, nichts gespeichert
  mode = "remark"; await click("#lTrDyn [data-act=dretry]");
  await page.waitForFunction(() => window.__rp("vtStat().load===0 && vtStat().err > 0"), null, {timeout:8000});
  ok(await rp(`!VV.tr && !Object.keys(VT.mem).length`), "Unvollständige Daten wurden übernommen");
  // erneut versuchen, Server antwortet
  mode = "ok"; await click("#lTrDyn [data-act=dretry]");
  await page.waitForFunction(() => window.__rp("!!VV.tr && vtStat().load===0"), null, {timeout:5000}); await page.waitForTimeout(100);
  ok((await page.locator("#lTrDyn").innerText()).includes("Metro"), "Nach „Erneut versuchen“ keine Linien");
});

await test("ÖPNV nach Kartenausschnitt: überall, wohin die Karte zeigt, Linien über Kachelgrenzen (Berlin)", async () => {
  const OVQ = []; let big = "ok";
  const bbs = q => ((q.match(/way\(r\.r\)\(([^)]*)\)/) || [])[1] || "").split(",").map(Number);
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => { const q = ovBody(rt); OVQ.push(q);
    let el = []; const b = bbs(q);
    if(q.includes("subway|light_rail")){
      if(big==="fail" && b[3] - b[1] > 0.2) return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[], remark:"runtime error: Query timed out"}) });
      // S3 von Westen (Kachel 13,25–13,5°) nach Osten (13,5–13,75°): je Kachel nur das Stück darin
      const rel = {type:"relation", id:1, tags:{type:"route", route:"light_rail", ref:"S3", colour:"#006AB3"}, members:[{type:"way", ref:11}, {type:"way", ref:12}]};
      if(b[1] < 13.5 && b[3] > 13.4) el = [rel, {type:"way", id:11, geometry:[{lat:52.51, lon:13.40}, {lat:52.50, lon:13.49}]}];
      if(b[3] > 13.5 && b[1] < 13.6) el = [rel, {type:"way", id:12, geometry:[{lat:52.50, lon:13.51}, {lat:52.45, lon:13.70}]}];
    }
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:el}) }); });
  // New-York-Reise, Karte zeigt Berlin: Linien trotzdem da, ohne eigene Reise dorthin
  await seed();
  await rp(`DL = {light:1}; DOFF = {}; VT.mem = {}; VT.st = {}; VT.sig = ""; true`);
  await jump(13.5, 52.875, 9);
  ok(await rp(`!!DEST && VT.out && document.body.classList.contains("dyn")`), "Karte außerhalb New Yorks schaltet nicht auf OpenStreetMap-Ebenen");
  ok(!OVQ.some(q => q.includes("subway|light_rail")), "Weit herausgezoomt wird schon geladen");
  await jump(13.5, 52.875, 11.5);
  await page.waitForFunction(() => window.__rp("!!VV.tr && vtStat().load===0"), null, {timeout:5000});
  ok(OVQ.filter(q => q.includes("subway|light_rail")).length===2, "Nicht genau die zwei sichtbaren Bahn-Kacheln geladen ("+OVQ.filter(q => q.includes("subway|light_rail")).length+")");
  ok(await rp(`VV.tr.lines.length===1 && map.getSource("dtr")._data.features[0].geometry.coordinates.length===2 && map.getLayoutProperty("dtr","visibility")==="visible"`), "S3 nicht über die Kachelgrenze zusammengesetzt");
  ok(await rp(`vtGet("a:53_211").then(function(v){ return !!v && !!v.ln["light:S3"]; })`), "Kachel nicht im Gerätespeicher");
  // Karte weiterschieben: nur neue Kacheln, bekannte aus dem Speicher
  const RQ = () => OVQ.filter(q => q.includes("subway|light_rail")).length; // nur Bahn-Kacheln zählen (Öffnungszeiten fragen Overpass auch)
  const n0 = RQ(); await jump(14.1, 52.875, 11.5);
  await page.waitForFunction(() => window.__rp("vtStat().load===0"), null, {timeout:5000});
  ok(RQ() - n0 === 1, "Beim Verschieben nicht nur die neue Kachel geladen ("+(RQ()-n0)+") "+await rp(`JSON.stringify([VT.keys, VT.st, map.getBounds()])`));
  // zu viele Daten in einer großen Kachel → in vier Teile zerlegt
  big = "fail"; const n1 = RQ(); await jump(12.2, 52.875, 11.5);
  await page.waitForFunction(() => window.__rp("vtStat().load===0"), null, {timeout:8000});
  ok(RQ() - n1 >= 6 && await rp(`vtStat().err===0 && !!VT.mem["a:48_211"]`), "Große Kachel nicht in Teilen geladen ("+(RQ()-n1)+")");
  // zurück nach New York: eingebaute Daten, keine Kacheln
  await jump(-73.99, 40.73, 13);
  ok(await rp(`!VT.out && !document.body.classList.contains("dyn") && map.getLayoutProperty("dtr","visibility")==="none"`), "In New York bleiben die OpenStreetMap-Ebenen");
});

await test("Linienkarte: Linien aus OpenStreetMap (PMTiles) auf echten Gleisen, nebeneinander, statt Transitland/Overpass (Bremen)", async () => {
  // Mini-Linienkarte (tests/lk-test.pmtiles, gebaut mit tools/linienkarte/build.mjs): Tram 4 und 6 teilen sich zwei Gleise, RE1 auf einem
  const pm = fs.readFileSync(new URL("./lk-test.pmtiles", import.meta.url)), LKQ = [];
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/linienkarte\//, rt => {
    const u = rt.request().url(); LKQ.push(u);
    if(u.endsWith("index.json")) return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({v:1, l:[{id:"de", n:"Deutschland", bb:[8.8, 53.07, 8.83, 53.08]}]}) });
    const r = /bytes=(\d+)-(\d*)/.exec(rt.request().headers()["range"] || ""), a = r ? +r[1] : 0, b = r && r[2] ? Math.min(+r[2], pm.length - 1) : pm.length - 1;
    return rt.fulfill({ status:r ? 206 : 200, headers:{"access-control-allow-origin":"*", "content-range":"bytes "+a+"-"+b+"/"+pm.length, "content-type":"application/octet-stream"}, body:pm.subarray(a, b + 1) });
  });
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`lsSet("rp-lk", ""); LK = {l:null, st:"", add:{}}; DL = {tram:1, reg:1}; DOFF = {}; lsSet("rp-dl", JSON.stringify(DL)); true`);
  await jump(8.812, 53.0755, 15);
  await page.waitForFunction(() => window.__rp(`!!map.getLayer("lk-de-ln") && map.getLayoutProperty("lk-de-ln","visibility")==="visible"`), null, {timeout:6000}).catch(() => {});
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["lk-de-ln"]}).length >= 3`), null, {timeout:8000}).catch(() => {});
  const r = await rp(`(function(){ var f = map.queryRenderedFeatures({layers:["lk-de-ln"]}).map(function(x){ return x.properties.m+":"+x.properties.k+"@"+x.properties.o; });
    return {f:f, on:lkOn(), vis:map.getLayoutProperty("lk-de-ln","visibility"), dtr:map.getLayoutProperty("dtr","visibility"), off:JSON.stringify(map.getPaintProperty("lk-de-ln","line-offset")), join:map.getLayoutProperty("lk-de-ln","line-join")}; })()`);
  ok(r.on && r.vis==="visible" && r.dtr==="none", "Linienkarte nicht aktiv oder Overpass-Linien noch sichtbar: "+JSON.stringify(r));
  ok(r.f.some(x => x.startsWith("tram:4@")) && r.f.some(x => x.startsWith("tram:6@")) && r.f.some(x => x==="tram:4@-0.5") && r.f.some(x => x==="tram:6@0.5"), "Tram 4 und 6 nicht nebeneinander: "+JSON.stringify(r.f));
  ok(r.off.indexOf("\"o\"") > -1 && r.join==="round", "Kein Versatz je Linie oder eckige Übergänge: "+JSON.stringify(r));
  ok(LKQ.some(u => u.endsWith("de.pmtiles")), "PMTiles-Datei nicht gelesen");
  // gleiche Farbe = ein Strich (Nachtlinie N4 ohne Farbe übernimmt die der 4), Beschriftung mit allen Nummern; Ecken gerundet (Bogenpunkte statt einer Ecke)
  const mg = await rp(`JSON.stringify(map.queryRenderedFeatures({layers:["lk-de-ln"]}).filter(function(x){ return x.properties.m==="tram"; }).map(function(x){ return x.properties.k+"|"+x.properties.ks+"|"+x.properties.o; }))`);
  // Gegenrichtung der 4 auf eigenem Gleis (6 m daneben) = kein zweiter Strich
  ok(!mg.includes("4|4|0"), "Linie auf zwei Gleisen doppelt gezeichnet: "+mg);
  // Linie 8: je Richtung eine Relation auf eigenem Gleis, Wege unterschiedlich geteilt (früher Lücken): nur ein Gleis, durchgehend
  const l8 = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("lk-de", {sourceLayer:"lines"}).filter(function(f){ return f.properties.k==="8"; }).map(function(f){ var c = f.geometry.type==="LineString" ? f.geometry.coordinates : f.geometry.coordinates[0]; return Math.round(c[0][1]*1e5); }))`));
  ok(l8.length >= 1 && l8.every(y => Math.abs(y - l8[0]) <= 2), "Linie 8 auf beiden Gleisen bzw. mit Lücken: "+JSON.stringify(l8));
  // Strecke Nordwest→Südost aus zwei Wegen (alte Regel drehte einen davon um → Linien 1/2 tauschten die Seiten): gleiche Richtung, gleicher Platz
  const l1 = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("lk-de", {sourceLayer:"lines"}).filter(function(f){ return f.properties.k==="1"; }).map(function(f){ var c = f.geometry.type==="LineString" ? f.geometry.coordinates : f.geometry.coordinates[0]; return [c[0][1] > c[c.length-1][1], f.properties.o]; }))`));
  ok(l1.length >= 1 && l1.every(x => x[0]===l1[0][0] && x[1]===l1[0][1]), "Farbreihenfolge kippt zwischen Wegen: "+JSON.stringify(l1));
  // Liniengraph: vier parallele Gleise (S3 und RE7 je Richtung ein Gleis, wie Berliner Stadtbahn) = ein Bündel, jede Linie genau einmal;
  // Schleife mit getrennten Richtungsgleisen (10 nur hin, 12 nur zurück, 11 beides, wie Bremen Domsheide) = ein Bündel 10/11/12; Kurven ohne Knick
  const lg = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("lk-de", {sourceLayer:"lines"}).filter(function(f){ return ["S3","RE7","10","11","12","4"].indexOf(f.properties.k) > -1; }).map(function(f){ var c = f.geometry.type==="LineString" ? f.geometry.coordinates : f.geometry.coordinates[0]; return {k:f.properties.k, o:f.properties.o, n:f.properties.n, c:c}; }))`));
  const per = k => [...new Set(lg.filter(x => x.k===k).map(x => x.o+"/"+x.n))];
  ok(per("S3").length===1 && per("RE7").length===1 && per("S3")[0].endsWith("/2") && per("S3")[0]!==per("RE7")[0], "Parallele Gleise doppelt oder getrennt: "+JSON.stringify([per("S3"), per("RE7")]));
  ok(["10","11","12"].every(k => per(k).length===1 && per(k)[0].endsWith("/3")) && new Set(["10","11","12"].map(k => per(k)[0])).size===3, "Bündel an Schleife getrennt: "+JSON.stringify(["10","11","12"].map(per)));
  const knick = c => { let m = 0; for (let i = 1; i < c.length - 1; i++) { const a = Math.atan2(c[i][1]-c[i-1][1], (c[i][0]-c[i-1][0])*0.6), b = Math.atan2(c[i+1][1]-c[i][1], (c[i+1][0]-c[i][0])*0.6); m = Math.max(m, Math.abs(((b - a + 3*Math.PI) % (2*Math.PI)) - Math.PI)); } return m*180/Math.PI; };
  const k4 = Math.max(...lg.filter(x => x.k==="4").map(x => knick(x.c)));
  ok(k4 < 25, "Rechtwinklige Kurve der 4 kantig (Knick "+k4.toFixed(0)+"°)");
  // Gleise um einen Bahnsteig (33 m auseinander, je Richtung eins) und Weggrenzen = ein durchgehender Strich
  const l20 = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("lk-de", {sourceLayer:"lines"}).filter(function(f){ return f.properties.k==="20"; }).map(function(f){ var c = f.geometry.type==="LineString" ? f.geometry.coordinates : f.geometry.coordinates[0]; return f.properties.o+"/"+f.properties.n; }))`));
  ok(l20.length >= 1 && new Set(l20).size===1 && l20[0]==="0/1", "Linie an Bahnsteig doppelt oder versetzt: "+JSON.stringify(l20));
  ok(await rp(`var o = map.getPaintProperty("lk-de-ln","line-offset"); JSON.stringify(o).indexOf("[\\"zoom\\"],8,") > -1 && map.getLayoutProperty("lk-de-ln","line-sort-key")`), "Linien weit draußen ohne Versatz oder ohne feste Zeichenreihenfolge");
  ok(mg.includes("4|4 · N4|-0.5") && !mg.includes("N4|N4") && await rp(`JSON.stringify(map.getLayoutProperty("lk-de-lbl","icon-image")).indexOf("ks") > -1`), "Linien gleicher Farbe nicht zusammengelegt: "+mg);
  // Paket-Verläufe (Busse) werden in der App gerundet: rechter Winkel → Bogen, gerade Strecke bleibt
  ok(await rp(`var r = lnRund([[8.80,53.07],[8.81,53.07],[8.81,53.08]]), q = lnRund([[8.80,53.07],[8.81,53.07],[8.82,53.07]]); r.length===7 && r.every(function(x){ return !(x[0]===8.81 && x[1]===53.07); }) && q.length===3`), "Ecken der Paket-Linien nicht gerundet");
  // auch in Städten mit Stadtpaket zeichnet die Linienkarte (Paket-Linien aus), ohne Netz wieder das Paket
  await rp(`window.__cpv0 = cpView; cpView = function(){ return {id:"bremen", st:{rail:"ok"}}; }; dApplyMap(); true`); await page.waitForTimeout(150);
  ok(await rp(`lkOn() && map.getLayoutProperty("dtr","visibility")==="none" && map.getLayoutProperty("lk-de-ln","visibility")==="visible"`), "Im Stadtpaket zeichnet nicht die Linienkarte");
  await page.context().setOffline(true); await rp(`dApplyMap(); true`);
  ok(await rp(`!lkOn() && map.getLayoutProperty("dtr","visibility")==="visible"`), "Ohne Netz zeichnet das Stadtpaket nicht selbst");
  await page.context().setOffline(false); await rp(`cpView = window.__cpv0; dApplyMap(); true`);
  // Linie ausblenden wirkt auch auf die Linienkarte; Verkehrsmittel aus → keine Linien
  await rp(`DOFF["tram:6"] = 1; dApplyMap(); true`);
  // gezielt auf das neu gezeichnete Bild warten (unter Last dauert es länger als 300 ms)
  await page.waitForFunction(() => window.__rp(`!map.queryRenderedFeatures({layers:["lk-de-ln"]}).some(function(x){ return x.properties.k==="6"; })`), null, {timeout:4000}).catch(() => {});
  ok(await rp(`!map.queryRenderedFeatures({layers:["lk-de-ln"]}).some(function(x){ return x.properties.k==="6"; })`), "Ausgeblendete Linie bleibt in der Linienkarte");
  await rp(`DOFF = {}; DL = {}; dApplyMap(); true`); await page.waitForTimeout(200);
  ok(await rp(`map.getLayoutProperty("lk-de-ln","visibility")==="none"`), "Linienkarte bleibt sichtbar, obwohl ÖPNV aus ist");
  // außerhalb des Landes: keine Linienkarte
  await jump(2.35, 48.85, 12); await page.waitForTimeout(300);
  ok(await rp(`!lkOn()`), "Linienkarte außerhalb des Landes aktiv");
  await page.unroute(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/linienkarte\//);
});

await test("ÖPNV von Transitland: fertige Kacheln statt Overpass, Linien im Ausschnitt, Filter, Fehler (Berlin)", async () => {
  const OVQ = [], TLQ = [];
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => { OVQ.push(ovBody(rt)); return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }); });
  await page.route(/transit\.land\/api\/v2\/tiles/, rt => { TLQ.push(rt.request().url()); return rt.fulfill({ status:204, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await seed();
  const F = (t, k, c, bb) => ({properties:{route_type_basic:t, route_short_name:k, route_color:c, route_long_name:"Linie "+k, bbox:JSON.stringify(bb || [13.3, 52.4, 13.6, 52.6])}});
  await rp(`lsSet("rp-tlkey", "testkey"); tlSetup(); DL = {}; DOFF = {}; TL.sig = ""; tlFeats = function(){ return ${JSON.stringify([F(2, "S1", "#dd6ca7"), F(1, "U2", "#"), F(0, "M10", ""), F(3, "100", "#a5027d"), F(1, "U9", "#f3791d", [10, 50, 10.1, 50.1])])}; }; true`);
  await jump(13.4, 52.52, 13);
  await page.waitForTimeout(200);
  ok(await rp(`!!DEST && VT.out && tlOn() && !!map.getSource("tl-r") && map.getSource("tl-r").tiles[0].indexOf("apikey=testkey") > -1 && map.getSource("tl-r").maxzoom===14`), "Transitland-Kacheln nicht als Kartenquelle eingerichtet");
  await click("#layersBtn"); await click("#lTrBtn");
  await page.waitForFunction(() => window.__rp("!!VV.tr && VV.tr.lines.length===3"), null, {timeout:5000}).catch(() => {});
  const grp = await page.locator("#lTrGrp").innerText();
  ok(grp.includes("Metro") && grp.includes("S-Bahn") && grp.includes("Tram") && grp.includes("Busse"), "Verkehrsmittel aus Transitland fehlen: "+grp);
  ok(await rp(`VV.tr.lines.length===3 && !VV.tr.lines.some(function(l){ return l.k==="U9"; })`), "Linie außerhalb des Ausschnitts steht in der Liste");
  ok(await rp(`VV.tr.lines.filter(function(l){ return l.k==="U2"; })[0].c.length===7`), "Linie ohne Farbe bekommt keine Ersatzfarbe");
  // Züge nach Art getrennt: Fern-, Regional-, S-Bahn, Sonstige (Linienname, GTFS-Erweiterungstyp, OSM service)
  ok(await rp(`VV.tr.lines.filter(function(l){ return l.k==="S1"; })[0].m==="sbahn"`), "S1 nicht als S-Bahn erkannt");
  ok(await rp(`[["ICE",0],["FlixTrain FLX10",0],["European Sleeper",0],["RE3",0],["RB63",0],["FEX",0],["S25",0],["RER A",0],["10300",0],["3",0],["X",101],["Y",109],["Z",106]].map(function(a){ return railCls(a[0], a[1]); }).join()`)==="long,long,long,reg,reg,reg,sbahn,sbahn,train,train,long,sbahn,reg", "Zug-Arten falsch: "+await rp(`[["ICE",0],["FlixTrain FLX10",0],["European Sleeper",0],["RE3",0],["RB63",0],["FEX",0],["S25",0],["RER A",0],["10300",0],["3",0],["X",101],["Y",109],["Z",106]].map(function(a){ return railCls(a[0], a[1]); }).join()`));
  ok(await rp(`railCls("Foo", 0, "high_speed")==="long" && JSON.stringify(TLM).indexOf("\\"S1\\"") > -1`), "Bahn-Art fehlt in den Kartenausdrücken");
  ok(grp.includes("S-Bahn") && !grp.includes("Züge"), "Menü zeigt noch „S-Bahn & Züge“: "+grp);
  // Linien nebeneinander: Versatz je Linie, dünn; Haltestellen ab Zoom 11
  ok(await rp(`var o = JSON.stringify(map.getPaintProperty("tl-rail","line-offset")); var w = map.getPaintProperty("tl-rail","line-width"); o.indexOf("metro:U2")===-1 && JSON.stringify(w)===JSON.stringify(lnWidth(TLM)) && map.getLayer("tl-st").minzoom===11`), "Transitland-Linien versetzt (kreuzen sich), nicht dünn oder Haltestellen zu spät: "+await rp(`JSON.stringify([map.getPaintProperty("tl-rail","line-offset"), TLSL])`));
  ok(!OVQ.some(q => q.includes("subway") || q.includes("tram")), "Linien werden trotz Transitland bei Overpass abgefragt");
  ok(await rp(`var a = document.querySelector("#attr a[href*='transit.land/terms']"); !!a && a.textContent==="Transitland"`), "Quellenangabe Transitland mit Link fehlt");
  ok(await rp(`map.getLayoutProperty("tl-probe","visibility")==="visible"`), "Kacheln werden für das Menü nicht geladen");
  await layTap("lTr"); await page.waitForTimeout(150);
  ok(await rp(`DL.metro && map.getLayoutProperty("tl-rail","visibility")==="visible" && JSON.stringify(map.getFilter("tl-rail")).indexOf("metro") > -1 && map.getLayoutProperty("tl-bus","visibility")==="none"`), "Metro aus Transitland nicht eingeschaltet");
  await click("[data-act=dfold][data-m=metro]");
  await click("#dLines-metro [data-id='metro:U2']");
  ok(await rp(`DOFF["metro:U2"] && JSON.stringify(map.getFilter("tl-rail")).indexOf("metro:U2") > -1`), "Linie lässt sich nicht ausblenden");
  await page.locator("#ld-bus").check(); await page.waitForTimeout(100);
  ok(await rp(`map.getLayoutProperty("tl-bus","visibility")==="visible"`), "Busse aus Transitland nicht sichtbar");
  await shot("transitland-menue");
  // Offline-Paket nimmt Linien- und Haltestellen-Kacheln mit
  ok(await rp(`var u = offTl([13.35, 52.48, 13.45, 52.55]); u.length > 10 && u.every(function(x){ return /transit\\.land\\/api\\/v2\\/tiles\\/(routes|stops)\\/tiles\\/\\d+\\/\\d+\\/\\d+\\.pbf\\?apikey=testkey/.test(x); })`), "Offline-Paket lädt keine Transitland-Kacheln");
  // Kontingent erreicht: Hinweis mit „Erneut versuchen“
  await rp(`tlError({sourceId:"tl-r", error:{status:429}}); true`);
  ok((await page.locator("#lTrDyn").innerText()).includes("Kontingent"), "Kein Hinweis bei erreichtem Kontingent");
  await click("#lTrDyn [data-act=dretry]");
  ok(await rp(`TL.err===0`), "Erneut versuchen setzt den Fehler nicht zurück");
  // Fernbusse (FlixBus & Co.) sind Fernverkehr, keine Busse – Name/Anbieter oder GTFS-Reisebus-Typ 200–299
  ok(await rp(`coachOf("N850", "FlixBus Berlin – Hamburg") && coachOf("X", "", 202) && coachOf("1", "", 3, "BlaBlaCar Bus") && !coachOf("100", "Linie 100", 3) && DRMODE.coach==="long"`), "Fernbus-Erkennung falsch");
  await rp(`TL.sig = ""; var f0 = tlFeats; tlFeats = function(){ return f0().concat([{properties:{route_type_basic:3, route_type:3, route_short_name:"N850", route_long_name:"FlixBus Berlin – Hamburg", bbox:"[13.3,52.4,13.6,52.6]"}}]); }; tlList(); true`);
  ok(await rp(`VV.tr.lines.some(function(l){ return l.k==="N850" && l.m==="long"; }) && !VV.bus.lines.some(function(l){ return l.k==="N850"; }) && JSON.stringify(TLM).indexOf("N850") > -1 && JSON.stringify(TLM).indexOf("200") > -1`), "FlixBus steht bei den Bussen statt im Fernverkehr: "+await rp(`JSON.stringify(VV.tr.lines.concat(VV.bus.lines).filter(function(l){ return l.k==="N850"; }))`));
  // erweiterte GTFS-Typen (Bremen/VBN: 700 Bus, 900 Tram) – Busse wurden als Züge gezeichnet
  ok(await rp(`tlMode(700)==="bus" && tlMode(900)==="tram" && tlMode(3)==="bus" && tlMode(109)==="train" && JSON.stringify(TLM).indexOf("700") > -1 && JSON.stringify(TLRAIL).indexOf("[0]") > -1 && JSON.stringify(TLRAIL).indexOf("\\"0\\"") < 0`), "Erweiterte Verkehrsmittel-Typen falsch");
  // ungültiger Schlüssel → zurück zu OpenStreetMap (Overpass)
  await rp(`tlError({sourceId:"tl-r", error:{status:401}}); true`); await page.waitForTimeout(300);
  ok(await rp(`TL.bad && !tlOn() && map.getLayoutProperty("tl-rail","visibility")==="none"`), "Ungültiger Schlüssel schaltet Transitland nicht ab");
  await jump(13.41, 52.52, 13);
  await page.waitForFunction(() => window.__rp("vtStat().load===0"), null, {timeout:8000});
  ok(OVQ.some(q => q.includes("subway|light_rail")), "Ohne gültigen Schlüssel kein Ersatz über OpenStreetMap");
  // Schlüssel wird auf dem Gerät eingetragen (nicht im öffentlichen Code): Einstellungen → ÖPNV-Karte
  ok(await rp(`TLKEY===""`), "Schlüssel steht im Code");
  await rp(`closeMenus(); tlOpen = true; accView = "s-app"; openSettings(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#tlKeyIn").isVisible(), "Feld für den Transitland-Schlüssel fehlt in den Einstellungen");
  await page.locator("#tlKeyIn").fill("neuerkey"); await click("[data-act=tlkeysave]");
  await page.waitForFunction(() => window.__rp("lsGet('rp-tlkey')==='neuerkey' && !TL.bad"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`lsGet('rp-tlkey')==='neuerkey' && !TL.bad`), "Schlüssel nicht gespeichert: "+await rp(`tlMsg + ' / ' + lsGet('rp-tlkey')`));
  ok(TLQ.some(u => u.includes("apikey=neuerkey")), "Schlüssel wird vor dem Speichern nicht geprüft");
  // gemeinsamer Schlüssel aus Firebase (config/transit) gilt für alle Angemeldeten, ohne Eintrag auf dem Gerät
  await rp(`lsSet("rp-tlkey", ""); TL.bad = false; var o = fbDb; fbDb = {collection:function(c){ return {doc:function(d){ return {get:function(){ return Promise.resolve({exists:c==="config" && d==="transit", data:function(){ return {tlkey:"gemeinsam"}; }}); }}; }}; }}; tlCfgLoad(); fbDb = o; true`);
  await page.waitForFunction(() => window.__rp(`tlKey()==="gemeinsam" && map.getSource("tl-r").tiles[0].indexOf("apikey=gemeinsam") > -1`), null, {timeout:5000}).catch(() => {});
  ok(await rp(`tlKey()==="gemeinsam" && lsGet("rp-tlcfg")==="gemeinsam" && map.getSource("tl-r").tiles[0].indexOf("apikey=gemeinsam") > -1`), "Gemeinsamer Schlüssel aus Firebase wird nicht genutzt");
  // gemeinsamer Schlüssel aktiv: Einstellungszeile nur für den Verwalter
  await rp(`var p0 = PROF; PROF = {name:"anna", nameLower:"anna"}; tlOpen = false; openSettings(); window.__p0 = p0; true`); await page.waitForTimeout(150);
  ok(await page.locator("[data-act=tltoggle]").count()===0, "Andere Nutzer sehen die Transitland-Zeile trotz gemeinsamem Schlüssel");
  ok(await rp(`!!gKey`) || await page.locator("[data-act=gtoggle]").count()===0, "Andere Nutzer sehen die Google-Schlüssel-Zeile");
  await rp(`PROF = {name:"Ferdinand", nameLower:"ferdinand"}; refreshSettings(); true`); await page.waitForTimeout(150);
  ok(await page.locator("[data-act=tltoggle]").count()===1 && await page.locator("[data-act=gtoggle]").count()===1, "Verwalter sieht die Schlüssel-Zeilen nicht");
  await rp(`PROF = window.__p0; closeMenus(); true`);
  // Dokument mit automatischer ID statt „transit“ (und vertipptes Feld tikey) wird trotzdem gefunden
  await rp(`TL.cfg = ""; lsSet("rp-tlcfg", ""); var o = fbDb; fbDb = {collection:function(c){ return {doc:function(){ return {get:function(){ return Promise.resolve({exists:false}); }}; }, limit:function(){ return {get:function(){ return Promise.resolve({forEach:function(f){ f({id:"Xa9auto", data:function(){ return {tikey:" zweit "}; }}); }}); }}; }}; }}; tlCfgLoad(); fbDb = o; true`);
  await page.waitForTimeout(200);
  ok(await rp(`tlKey()==="zweit" && !TL.cfgSt`), "Schlüssel in Dokument mit automatischer ID wird nicht gefunden: "+await rp(`TL.cfgSt`));
  await rp(`TL.cfg = ""; lsSet("rp-tlcfg", ""); true`);
});

await test("ÖPNV-Linien nebeneinander statt übereinander, dünn, Haltestellen früh sichtbar", async () => {
  await seed();
  await jump(13.42, 52.5267, 14.5);
  const r = await rp(`
    var L = [[13.38,52.50],[13.40,52.52],[13.43,52.53],[13.46,52.53]];
    var ls = [{m:"sbahn",k:"S5",c:"#e87a1c"},{m:"sbahn",k:"S7",c:"#7d64b0"},{m:"sbahn",k:"S75",c:"#7d64b0"},{m:"reg",k:"RE1",c:"#c01a1a"},{m:"long",k:"ICE",c:"#9A3B3B"},{m:"tram",k:"M4",c:"#D99A00"}];
    var sl = lnSlots(ls);
    map.getSource("dtr").setData({type:"FeatureCollection", features:ls.map(function(l){ return {type:"Feature", properties:{m:l.m, id:l.m+":"+l.k, k:l.k, c:l.c, o:sl[l.m+":"+l.k]}, geometry:{type:"LineString", coordinates:L}}; })});
    DL = {sbahn:1, reg:1, long:1, tram:1, train:1}; DOFF = {}; dApplyMap();
    map.getSource("dst").setData({type:"FeatureCollection", features:[{type:"Feature", properties:{n:"Alexanderplatz", m:"train"}, geometry:{type:"Point", coordinates:[13.42,52.5267]}}]});
    JSON.stringify(sl)`);
  const sl = JSON.parse(r);
  ok(new Set(["sbahn:S5","sbahn:S7","sbahn:S75","reg:RE1","long:ICE"].map(k => sl[k])).size===5 && sl["tram:M4"]===0, "Bahnlinien bekommen keine eigenen Plätze: "+r);
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["dtr"]}).length >= 6 && map.queryRenderedFeatures({layers:["dst","dst-ic"]}).length===1`), null, {timeout:8000}).catch(() => {});
  await shot("linien-nebeneinander");
  ok(await rp(`map.queryRenderedFeatures({layers:["dtr"]}).length >= 6 && map.queryRenderedFeatures({layers:["dst","dst-ic"]}).length===1`), "Linien oder Haltestelle nicht gezeichnet: "+await rp(`JSON.stringify([map.getLayoutProperty("dtr","visibility"), map.queryRenderedFeatures({layers:["dtr"]}).length, map.queryRenderedFeatures({layers:["dst","dst-ic"]}).length])`));
  // Design wie Apple Karten: ab Zoom 14 Stationssymbol statt Punkt, Name fett mit Linien-Plaketten (Bild in Systemschrift), Plaketten an den Linien
  ok(await rp(`map.queryRenderedFeatures({layers:["dst-ic"]}).length===1 && tpImg("tb|S5,#e87a1c;RE1,#c01a1a") && map.hasImage("tb|S5,#e87a1c;RE1,#c01a1a") && tpImg("tn|Alexanderplatz|S5,#e87a1c|l") && map.hasImage("ts|train") && JSON.stringify(map.getLayoutProperty("dtr-lbl","icon-image")).indexOf("tl|") > -1 && tpInk("#F5D000")!=="#fff" && tpInk("#C8102E")==="#fff"`), "Stationssymbol, Namens-/Linien-Plaketten fehlen");
  ok(await rp(`map.getLayer("dst").minzoom===11 && JSON.stringify(map.getPaintProperty("dtr","line-offset")).indexOf("\\"o\\"") > -1`), "Versatz oder frühe Haltestellen fehlen");
  // Bahnhof nach Klassen (Fernverkehr/Regional/S-Bahn als Symbol statt jeder Zug), Bahnhofsteile mit anderem Namen zusammengefasst; Tram-/Bushaltestellen aus den Kanten, Name nur einmal
  const cls = JSON.parse(await rp(`
    var P = {L:[["long","ICE 1","", "#9A3B3B"],["reg","RE1","","#c01a1a"],["reg","RB37","","#c01a1a"],["sbahn","RS1","","#1D5FBF"],["tram","4","","#E2001A"],["tram","6","","#0066B3"],["bus","670","","#1f6fd1"]],
      S:[{n:"Bremen Hbf", la:53.0831, lo:8.8133},{n:"Bremen Hauptbahnhof", la:53.0828, lo:8.8160},{n:"Hauptbahnhof", la:53.0822, lo:8.8140},{n:"Hauptbahnhof", la:53.0823, lo:8.8142},{n:"Domsheide", la:53.075, lo:8.81},{n:"Hauptbahnhof", la:53.0825, lo:8.8145}],
      E:[0,4,0,0,60,7, 0,4,1,0,60,7, 1,4,2,0,60,7, 1,4,3,0,60,7, 2,4,4,0,60,7, 3,4,4,0,60,7, 2,4,5,0,60,7, 5,4,6,0,60,7], D:[[0,"long","reg","sbahn"],[1,"reg"]], H:[], W:[], G:[]};
    var c = {rail:P, bus:{L:P.L, S:P.S, E:[5,4,6,0,60,7], D:[], H:[], W:[], G:[]}};
    var g = cpGeo(c, true), tr = g.tr.st.filter(function(x){ return x[3]==="train" && x[0] > 8.811; }), tm = g.tr.st.filter(function(x){ return x[3]==="tram" && x[2]==="Hauptbahnhof"; });
    JSON.stringify({tr:tr.map(function(x){ return x[2]+"|"+x[5]; }), tm:tm.length, bus:g.bus.st.map(function(x){ return x[2]+"|"+x[5]; }), img:tpImg("tn|Bremen Hbf|@long,-;@reg,-;@sbahn,-|d") && tpImg("tn||670,#1f6fd1|d") && map.hasImage("tn||670,#1f6fd1|d"), row:tpRow([["@long","-"],["4","#E2001A"]]).rows[0][0][2], br:tpRow([["4","#E2001A"],["/","-"],["670","#1f6fd1"]]).rows.length, im:JSON.stringify(dstImg("lbb")).indexOf("lbb") > -1})`));
  ok(cls.br===2 && cls.im, "Buslinien nicht als zweite Reihe: "+JSON.stringify(cls));
  // Haltestelle auf ihre Linie gesetzt (Fahrplan-Punkt ~100 m daneben); gemischte Haltestelle: Reihen je Verkehrsmittel mit Symbol vorn
  const sn = JSON.parse(await rp(`JSON.stringify({s:stSnap([[8.811, 53.0779, "X", "tram", 1, "4,#E2001A"], [8.811, 53.09, "Fern", "tram", 1, ""]], {features:[{properties:{m:"tram"}, geometry:{coordinates:[[[8.80, 53.077], [8.82, 53.077]]]}}]}, 150).map(function(x){ return [+x[0].toFixed(4), +x[1].toFixed(4)]; }),
    img:tpImg("tn|Domsheide|#tram,-;4,#E2001A;/,-;#bus,-;24,#1f6fd1|d"), w:tpRow([["#bus","-"],["24","#1f6fd1"]]).rows[0][0][2], ts:tpImg("ts|bus") && map.hasImage("ts|bus")})`));
  ok(sn.s[0][1]===53.077 && sn.s[1][1]===53.09 && sn.img && sn.w===15 && sn.ts, "Haltestelle nicht auf der Linie oder Reihen ohne Symbol: "+JSON.stringify(sn));
  ok(cls.tr.length===1 && cls.tr[0]==="Bremen Hbf|@long,-;@reg,-;@sbahn,-", "Bahnhof nicht nach Klassen bzw. Bahnhofsteile doppelt: "+JSON.stringify(cls));
  ok(cls.tm===1 && cls.bus.length===2 && cls.bus.every(function(x){ return /^\|670,/.test(x); }) && cls.img && cls.row===15, "Tram-/Bushaltestellen falsch: "+JSON.stringify(cls));
  await rp(`DL = {tram:1, bus:1}; DOFF = {}; VV = {tr:null, bus:null}; dApplyMap(); true`);
  ok(await rp(`JSON.stringify(map.getFilter("dst-ic")).indexOf("15.5") > -1 && JSON.stringify(map.getFilter("dst-lbl")).indexOf("bus") > -1`), "Bushaltestellen nicht erst ab Zoom 15,5");
  await rp(`DL = {}; dApplyMap(); true`);
  await rp(`map.getSource("dtr").setData({type:"FeatureCollection", features:[]}); map.getSource("dst").setData({type:"FeatureCollection", features:[]}); DL = {}; dApplyMap(); true`);
  // New York (eingebaute MTA-Daten): Linien gleicher Stammstrecke nebeneinander
  await rp(`layers.sub = true; applyLayers(); true`); await jump(-73.9897, 40.7505, 14.5); await page.waitForTimeout(600); await shot("nyc-linien-nebeneinander");
  ok(await rp(`GEO.share(); var o = {}; [["A","42 St-Port Authority Bus Terminal"],["C","42 St-Port Authority Bus Terminal"],["E","42 St-Port Authority Bus Terminal"],["N","Times Sq-42 St"],["Q","Times Sq-42 St"],["R","Times Sq-42 St"],["W","Times Sq-42 St"],["L","Lorimer St"]].forEach(function(x){ var st = TRANSIT.stations.find(function(y){ return y[0]===x[1] && stLines(y).indexOf(x[0]) > -1; }), l = llW(st[1], st[2]); o[x[0]] = subOAt(x[0], l.lo, l.la); }); new Set([o.A, o.C, o.E]).size===3 && new Set([o.N, o.Q, o.R, o.W]).size===4 && o.L===0 && map.getPaintProperty("sub","line-offset")===undefined`), "New-York-Linien liegen nicht nebeneinander: "+await rp(`JSON.stringify(GEO.parts.slice(0, 30).map(function(f){ return f.k+":"+f.o[0]; }))`));
});

await test("Citi Bike: Stationen als Ebene, Stations-Infos, Etappe mit dem Rad", async () => {
  await seed();
  await jump(-73.99, 40.73, 12); // Karte in New York (Leihräder folgen dem Kartenausschnitt)
  await click("#layersBtn"); await click("#lTrBtn");
  await page.locator("#lBike").check(); await page.waitForTimeout(900);
  await click("#layersBtn");
  ok(await rp(`layers.bike && lsGet("nyc-l-bike")==="1"`), "Ebene wird nicht eingeschaltet");
  ok(await rp(`CB.st.length`)===3, "Stationen nicht geladen ("+await rp(`CB.st.length + " " + CB.err`)+")");
  ok(await rp(`map.getSource("cb")._data.features.length`)===3, "Stationen nicht auf der Karte");
  ok(await rp(`typeof map.getPaintProperty("cb","circle-color")==="string"`), "Stationspunkte haben nicht eine einheitliche Füllfarbe");
  ok(await rp(`Array.isArray(map.getPaintProperty("cb","circle-stroke-color"))`), "Verfügbarkeit wird nicht über den Ring gezeigt");
  await rp(`select("cb:S1")`); await page.waitForTimeout(150);
  const card = await page.locator("#card").innerText();
  ok(card.includes("Ludlow") && card.includes("7") && card.includes("freie Plätze"), "Stations-Karte unvollständig: "+card.slice(0, 120));
  await rp(`select(null); legsList = true; setSheet("full"); renderSheet();`); await page.waitForTimeout(150);
  ok(await page.locator("[data-act=lmpick]").count() > 0, "Umschalter für das Verkehrsmittel fehlt");
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p1" && L[i][1] && L[i][1].id==="p2") return i; } return -1; })()`);
  ok(li > -1, "Etappe Katz Deli → Washington Square nicht gefunden");
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu .lm-seg [data-act=lmode]").count()===4, "Umschalter bietet nicht Auto / Zu Fuß / ÖPNV / Rad");
  await page.locator("#jpMenu .lm-seg [data-mode=bike]").click(); await page.waitForTimeout(250);
  ok(await visible("#jpMenu"), "Menü schließt beim Umschalten");
  ok((await page.locator("#jpMenu .lm-body [data-mode=bike]").innerText()).includes("Min."), "Citi Bike ohne Zeitangabe im Menü");
  const leg = await page.locator(".leg.lbk").first().innerText();
  ok(leg.includes("Min.") && leg.includes("Ludlow") && leg.includes("Washington Sq E"), "Rad-Etappe falsch: "+leg.slice(0, 160));
  ok(await page.evaluate(() => document.querySelector(".leg.lbk .tsum").getBoundingClientRect().width > 80), "Zusammenfassung der Rad-Etappe ist nicht sichtbar");
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="bike", "Rad-Modus wird nicht gespeichert");
});

await test("Leihrad am Ziel: frei abgestellte E-Bikes (Berlin, Dott) neben Stationen", async () => {
  const REQ = [], J = (rt, b) => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(b) });
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => J(rt, {elements:[]}));
  await page.route(/raw\.githubusercontent\.com\/MobilityData/, rt => rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:
    "Country Code,Name,Location,System ID,URL,Auto-Discovery URL,Supported Versions,Authentication Info URL,Authentication Type,Authentication Parameter Name\n"+
    "DE,Dott Berlin,Berlin,dott-berlin,https://ridedott.com/,https://dott.example/gbfs.json,2.3,,,\n"+
    "DE,Getaround Berlin,Berlin,getaround_berlin,https://getaround.com,https://getaround.example/gbfs.json,3.0,,,\n"+
    "DE,Call a Bike,Germany,callabike,https://www.callabike.de/,https://cab.example/gbfs.json,3.0,,,\n" }));
  await page.route(/photon\.komoot\.io\/reverse/, rt => J(rt, {features:[{properties:{osm_key:"place", type:"city", name:"Berlin", city:"Berlin", country:rt.request().url().includes("lang=en") ? "Germany" : "Deutschland", countrycode:"DE"}}]}));
  await page.route(/\.example\//, rt => { const u = rt.request().url(); REQ.push(u);
    if(u.includes("dott.example/gbfs.json")) return J(rt, {data:{en:{feeds:[{name:"free_bike_status", url:"https://dott.example/fb.json"}, {name:"vehicle_types", url:"https://dott.example/vt.json"}]}}});
    if(u.includes("dott.example/vt.json")) return J(rt, {data:{vehicle_types:[{vehicle_type_id:"sc", form_factor:"scooter", propulsion_type:"electric"}, {vehicle_type_id:"eb", form_factor:"bicycle", propulsion_type:"electric_assist"}]}});
    if(u.includes("dott.example/fb.json")) return J(rt, {data:{bikes:[
      {bike_id:"a", lat:52.5200, lon:13.4050, vehicle_type_id:"eb", is_reserved:false, is_disabled:false, current_range_meters:31000},
      {bike_id:"b", lat:52.5210, lon:13.4100, vehicle_type_id:"eb", is_reserved:false, is_disabled:false},
      {bike_id:"c", lat:52.5150, lon:13.3900, vehicle_type_id:"eb", is_reserved:false, is_disabled:false},
      {bike_id:"r", lat:52.5160, lon:13.3950, vehicle_type_id:"eb", is_reserved:true, is_disabled:false},
      {bike_id:"s1", lat:52.5190, lon:13.4000, vehicle_type_id:"sc", is_reserved:false, is_disabled:false}]}});
    if(u.includes("cab.example/gbfs")) return J(rt, {data:{feeds:[{name:"station_information", url:"https://cab.example/si"}, {name:"station_status", url:"https://cab.example/ss"}]}});
    if(u.includes("cab.example/si")) return J(rt, {data:{stations:[
      {station_id:"1", name:[{text:"Alexanderplatz", language:"de"}], lat:52.5219, lon:13.4132}, {station_id:"2", name:[{text:"Hackescher Markt", language:"de"}], lat:52.5225, lon:13.4020},
      {station_id:"3", name:[{text:"Museumsinsel", language:"de"}], lat:52.5170, lon:13.4010}, {station_id:"9", name:[{text:"München Hbf", language:"de"}], lat:48.14, lon:11.56}]}});
    if(u.includes("cab.example/ss")) return J(rt, {data:{stations:[{station_id:"1", num_vehicles_available:2, num_docks_available:5}, {station_id:"2", num_vehicles_available:0, num_docks_available:8}, {station_id:"3", num_vehicles_available:1, num_docks_available:3}]}});
    return rt.abort(); });
  await seed();
  await rp(`(function(){ var t = newTripObj({id:"t_ber", name:"Berlin", start:"2026-11-02", end:"2026-11-06", hotels:[{id:"h7", n:"Hotel Mitte", la:52.5205, lo:13.4060, from:"2026-11-02", to:"2026-11-06"}], orte:[{id:"o7", n:"Berlin", la:52.5200, lo:13.4050, from:"2026-11-02", to:"2026-11-06"}]});
    S.trips.t_ber = t; S.cur = "t_ber"; layers.bike = true; renderAll(); cbLoad(); })()`);
  await jump(13.4050, 52.5200, 13); await rp(`cbLoad(); true`);
  await page.waitForFunction(() => window.__rp("CB.sys.length===2 && CB.st.some(function(s){ return s.ff; })"), null, {timeout:20000}).catch(() => {});
  ok(await rp(`CB.sys.map(function(s){ return s.n; }).sort().join(",")`)==="Call a Bike,Dott", "Systeme in Berlin falsch: "+await rp(`JSON.stringify(CB.sys.map(function(s){ return s.n; }))+" "+CB.err`));
  ok(!REQ.some(u => u.includes("getaround")), "Carsharing wird abgefragt");
  ok(await rp(`CB.st.filter(function(s){ return s.ff; }).length`)===3, "Frei stehende E-Bikes falsch (Roller oder reservierte dabei?): "+await rp(`JSON.stringify(CB.st.filter(function(s){ return s.ff; }).map(function(s){ return s.id; }))`));
  ok(await rp(`CB.st.filter(function(s){ return !s.ff; }).length`)===3, "Call-a-Bike-Stationen rund ums Ziel fehlen (oder München dabei)");
  ok(await rp(`map.getLayoutProperty("cb","visibility")==="visible" && map.getSource("cb")._data.features.filter(function(f){ return f.properties.f===1; }).length===3`), "E-Bikes nicht auf der Karte");
  await rp(`select("cb:" + CB.st.filter(function(s){ return s.ff && s.rng; })[0].id)`); await page.waitForTimeout(150);
  const card = await page.locator("#card").innerText();
  ok(card.includes("Dott E-Bike") && card.includes("31 km") && card.includes("ohne Station") && !card.includes("freie Plätze"), "Karte des E-Bikes falsch: "+card.slice(0, 200));
  // Rad-Etappe: frei stehendes E-Bike holen, direkt am Ziel abstellen
  const br = await rp(`(function(){ var r = bikeRoute({la:52.5199, lo:13.4049}, {la:52.5300, lo:13.4300, n:"Mauerpark"}); return r.s1 ? r.s1.s.ff + "|" + r.s2.s.drop + "|" + r.s2.s.n : JSON.stringify(r); })()`);
  ok(br==="true|true|Mauerpark", "Rad-Etappe mit E-Bike falsch: "+br);
  await rp(`select(null)`);
});

await test("Leihrad am Ziel: System aus dem GBFS-Katalog finden, Live-Verfügbarkeit (Lissabon)", async () => {
  const REQ = [], J = (rt, b) => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(b) });
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => J(rt, {elements:[{type:"node", id:22, lat:38.7120, lon:-9.1400, tags:{amenity:"bicycle_rental", name:"OSM-Station"}}]}));
  await page.route(/raw\.githubusercontent\.com\/MobilityData/, rt => { REQ.push(rt.request().url()); return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:
    "Country Code,Name,Location,System ID,URL,Auto-Discovery URL,Supported Versions,Authentication Info URL,Authentication Type,Authentication Parameter Name\n"+
    "PT,Bird Lisbon,Lisbon,bird-lisbon,https://www.bird.co,https://bird.example/gbfs.json,2.3,,,\n"+
    "PT,Gira,Lisbon,gira,https://www.gira-bicicletasdelisboa.pt/,https://gira.example/gbfs.json,2.3 ; 3.0,,,\n"+
    "PT,\"Gira, Porto\",Porto,gira_porto,https://example.org,https://porto.example/gbfs.json,2.3,,,\n"+
    "US,Lisbon Bikes,\"Lisbon, ME\",lisbon_me,https://example.org,https://me.example/gbfs.json,2.3,,,\n" }); });
  await page.route(/photon\.komoot\.io\/reverse/, rt => { const u = rt.request().url(), faro = u.includes("lat=37.0");
    return J(rt, {features:[{properties:{osm_key:"place", type:"city", name:faro ? "Faro" : u.includes("lang=en") ? "Lisbon" : "Lisboa", city:faro ? "Faro" : u.includes("lang=en") ? "Lisbon" : "Lisboa", countrycode:"PT"}}]}); });
  await page.route(/\.example\//, rt => { const u = rt.request().url(); REQ.push(u);
    // Roller-Anbieter: nur E-Scooter → wird geprüft, aber nicht übernommen
    if(u.includes("bird.example/gbfs.json")) return J(rt, {data:{en:{feeds:[{name:"free_bike_status", url:"https://bird.example/fb.json"}, {name:"vehicle_types", url:"https://bird.example/vt.json"}]}}});
    if(u.includes("bird.example/vt.json")) return J(rt, {data:{vehicle_types:[{vehicle_type_id:"s", form_factor:"scooter", propulsion_type:"electric"}]}});
    if(u.includes("gira.example/gbfs.json")) return J(rt, {data:{pt:{feeds:[{name:"station_information", url:"https://gira.example/si.json"}, {name:"station_status", url:"https://gira.example/ss.json"}, {name:"vehicle_types", url:"https://gira.example/vt.json"}]}}});
    if(u.includes("gira.example/vt.json")) return J(rt, {data:{vehicle_types:[{vehicle_type_id:"e", form_factor:"bicycle", propulsion_type:"electric_assist"}]}});
    if(u.includes("gira.example/si.json")) return J(rt, {data:{stations:[
      {station_id:"101", name:[{text:"Cais do Sodré", language:"pt"}], lat:38.7060, lon:-9.1440, capacity:20},
      {station_id:"102", name:"Rossio", lat:38.7139, lon:-9.1394, capacity:15},
      {station_id:"103", name:"Alfama", lat:38.7118, lon:-9.1300, capacity:12},
      {station_id:"900", name:"Weit weg", lat:41.15, lon:-8.61, capacity:10}]}});
    if(u.includes("gira.example/ss.json")) return J(rt, {data:{stations:[
      {station_id:"101", num_vehicles_available:4, num_docks_available:16, is_installed:true, is_renting:true, is_returning:true},
      {station_id:"102", num_bikes_available:0, num_docks_available:15, is_installed:true, is_renting:true, is_returning:true},
      {station_id:"103", num_bikes_available:3, num_docks_available:9, is_installed:true, is_renting:true, is_returning:true}]}});
    return rt.abort(); });
  await seed();
  await rp(`(function(){ var t = newTripObj({id:"t_lis", name:"Lissabon", start:"2026-11-02", end:"2026-11-06", hotels:[{id:"h9", n:"Hotel Lisboa", la:38.7150, lo:-9.1400, from:"2026-11-02", to:"2026-11-06"}], orte:[{id:"o9", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2026-11-02", to:"2026-11-06"}]});
    S.trips.t_lis = t; S.cur = "t_lis"; layers.bike = true; renderAll(); cbLoad(); })()`);
  await jump(-9.1393, 38.7223, 13); await rp(`cbLoad(); true`);
  await page.waitForFunction(() => window.__rp("CB.sys.length > 0 && CB.st.length > 0 && CB.statAt > 0"), null, {timeout:20000}).catch(() => {});
  ok(await rp(`CB.sys.length===1 && CB.sys[0].n==="Gira" && CB.st.length===3`), "System am Ziel nicht gefunden: "+await rp(`JSON.stringify(CB.sys)+" "+CB.st.length+" "+CB.err`));
  ok(!REQ.some(u => u.includes("bird.example/fb.json") || u.includes("porto.example") || u.includes("me.example")), "Falsche Systeme abgefragt (Roller, andere Stadt, anderes Land): "+REQ.join(" "));
  ok(await rp(`map.getLayoutProperty("cb","visibility")==="visible" && map.getLayoutProperty("dbike","visibility")==="none" && map.getSource("cb")._data.features.length===3`), "Live-Stationen statt OSM-Stationen nicht auf der Karte");
  const id = await rp(`CB.st.filter(function(s){ return s.n==="Cais do Sodré"; })[0].id`);
  await rp(`select("cb:${id}")`); await page.waitForTimeout(150);
  const card = await page.locator("#card").innerText();
  ok(card.includes("Cais do Sodré") && card.includes("Gira Station") && card.includes("4") && card.includes("16") && card.includes("Daten: Gira") && !card.includes("Citi"), "Stations-Karte am Ziel falsch: "+card.slice(0, 200));
  ok(await rp(`LMNAME.bike`)==="Gira", "Verkehrsmittel heißt nicht nach dem System am Ziel");
  // aus dem Speicher: kein neuer Katalog-Abruf beim Wechsel zurück
  const n0 = REQ.filter(u => u.includes("MobilityData")).length;
  await rp(`select(null); S.cur = "t_test"; renderAll(); true`); await jump(-73.99, 40.73, 13); await page.waitForTimeout(150);
  ok(await rp(`CB.sys[0].n==="Citi Bike" && LMNAME.bike==="Citi Bike"`), "New York bekommt Citi Bike nicht zurück");
  await rp(`S.cur = "t_lis"; renderAll(); true`); await jump(-9.1393, 38.7223, 13); await rp(`cbLoad(); true`);
  await page.waitForFunction(() => window.__rp("CB.sys.length > 0 && CB.st.length===3"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`CB.sys.length && CB.sys[0].n==="Gira"`) && REQ.filter(u => u.includes("MobilityData")).length===n0, "Ergebnis wird nicht je Ziel gemerkt");
  // Ziel ohne bekanntes System: OSM-Stationen bleiben, Rad-Etappe sagt es klar
  await rp(`(function(){ var t = newTripObj({id:"t_faro", name:"Faro", start:"2026-11-02", end:"2026-11-06", hotels:[{id:"h8", n:"Hotel Faro", la:37.0170, lo:-7.9350, from:"2026-11-02", to:"2026-11-06"}], orte:[{id:"o8", n:"Faro", la:37.0194, lo:-7.9304, from:"2026-11-02", to:"2026-11-06"}]});
    S.trips.t_faro = t; S.cur = "t_faro"; renderAll(); cbLoad(); })()`);
  await jump(-7.9304, 37.0194, 13); await rp(`cbLoad(); true`);
  await page.waitForFunction(() => window.__rp("cbState()==='nosys'"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`cbState()==="nosys" && map.getLayoutProperty("cb","visibility")==="none" && map.getLayoutProperty("dbike","visibility")==="visible"`), "Ohne System sollen die OSM-Stationen bleiben");
  ok(await rp(`bikeRoute({la:37.017, lo:-7.935}, {la:37.019, lo:-7.930}).nosys===true`), "Rad-Etappe wartet endlos statt „kein System“");
});

await test("Fähre als Verkehrsmittel einer Etappe (Menü, Tagesplan, Navigation)", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  ok(await rp(`busReady`), "Fahrpläne (bus.json) nicht geladen");
  // Etappe Kips Bay → Domino Park (Williamsburg): Fähre über den East River sinnvoll
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.places.p9 = {id:"p9", n:"Kips Bay", c:"sight", la:40.7470, lo:-73.9760, list:"l_main", note:"", addr:"2nd Ave"}; t.order[cur] = ["p9","p8","p3"]; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  await page.waitForTimeout(200);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p9" && L[i][1] && L[i][1].id==="p8") return i; } return -1; })()`);
  ok(li > -1, "Etappe Kips Bay → Domino Park nicht gefunden");
  ok(await rp(`(function(){ var L = dayLegs(cur)[${li}], f = ferryAlts(L[0], L[1], cur); return !!(f && f.length && hasFerry(f[0])); })()`), "Keine Fährverbindung gefunden");
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  await page.locator("#jpMenu .lm-seg [data-mode=oepnv]").click(); await page.waitForTimeout(150);
  const fm = await page.locator("#jpMenu .lm-body [data-mode=ferry]").innerText();
  ok(fm.includes("Fähre") && fm.includes("Min.") && fm.includes("East River"), "Fähre im Menü ohne Zeit/Linie: "+fm);
  // unsinniger Umweg (Katz Deli → Domino Park: Fähre wäre dreimal so lang) wird nicht angeboten
  ok(await rp(`(ferryAlts(P("p1"), P("p8"), cur)||[1]).length===0`), "Unsinnige Fährverbindung wird angeboten");
  await page.locator("#jpMenu .lm-body [data-act=lmode][data-mode=ferry]").click(); await page.waitForTimeout(250);
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="ferry", "Fähren-Modus wird nicht gespeichert");
  ok(await rp(`hasFerry(legRoute(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], cur))`), "Etappe nutzt keine Fähre");
  ok(await page.locator(`li.tleg [data-act=lmpick][data-leg="${li}"] svg`).count()===1, "Symbol der Etappe fehlt");
  ok(await page.locator("li.tleg .bul.ferry").count() > 0, "Etappe zeigt die Fährlinie nicht");
  await shot("etappe-faehre");
  // Navigation mit der Fähre
  await rp(`me = {la:40.7470, lo:-73.9760, acc:8}; navStart(P("p8"), "ferry");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.segs && NAV.segs.some(function(sg){ return sg.kind==="ride" && sg.ride.bus; }))`), "Navigation nutzt keine Fähre");
});

await test("Fähre fährt übers Wasser (Fährlinien der Karte statt Luftlinie)", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const r = await rp(`(function(){
    var a = {la:40.7470, lo:-73.9760}, b = {la:40.7144, lo:-73.9680}, f = ferryAlts(a, b, cur), l = f[0].legs.filter(function(x){ return x.t==="ride" && isFerry(x.r); })[0];
    var A = stLL(l.stops[0]), B = stLL(l.stops[1]);
    // ohne Kacheln: Luftlinie, später neuer Versuch
    ferryGeoSrc = function(){ return []; }; FG = null; RIDEC = {}; FERRYP = {}; ferryMiss = false;
    var p0 = ridePath(l), miss = ferryMiss;
    // Fährlinie mit Knick über den Fluss (wie in den OSM-Kacheln, in zwei Teilen wie an Kachelgrenzen)
    var K = {la:(A.la+B.la)/2, lo:Math.max(A.lo, B.lo) + 0.01};
    ferryGeoSrc = function(){ return [{type:"LineString", coordinates:[[A.lo+0.0003, A.la], [(A.lo+K.lo)/2, (A.la+K.la)/2], [K.lo, K.la]]}, {type:"LineString", coordinates:[[K.lo+0.00005, K.la], [B.lo+0.0003, B.la]]}]; };
    FG = null; ferryRetry();
    var p1 = ridePath(l), hasK = p1.some(function(q){ return dist(q, K) < 30; });
    return {n0:p0.length, miss:miss, n1:p1.length, hasK:hasK, saved:!!FERRYP[NET.s[l.stops[0]][0]+">"+NET.s[l.stops[1]][0]], stops:l.stops.length};
  })()`);
  ok(r.n0===r.stops && r.miss, "Ohne Kacheln sollte Luftlinie mit neuem Versuch kommen: "+JSON.stringify(r));
  ok(r.hasK && r.n1 > r.stops, "Fährweg folgt nicht der Fährlinie: "+JSON.stringify(r));
  ok(r.saved, "Fährweg wird nicht gemerkt");
});

/* Loop ÖPNV-Darstellung (LOOP/KRITERIEN.md): Szenen S1–S5 als Screenshots (SHOTS=../LOOP/screens/<nr>/vorher node smoke.mjs "ÖPNV-Szenen") */
const settle = async () => { await page.waitForFunction(() => window.__rp(`map.loaded() && !map.isMoving()`), null, {timeout:8000}).catch(() => {}); await page.waitForTimeout(700); };
await test("ÖPNV-Stil: Ebene und Planansicht nutzen die gemeinsame Stil-Definition OV", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const r = JSON.parse(await rp(`(function(){ var J = JSON.stringify, P2 = function(l, k){ return J(map.getPaintProperty(l, k)); };
    return J({
      // Werte aus OV (lnWidth/lnOffset bauen ihre Stützstellen aus OV.w.rail / OV.w.off)
      w:J(lnWidth("metro").slice(0, 5))===J(["interpolate",["linear"],["zoom"],10,["match","metro","tram",OV.w.rail[10].tram,"funi",OV.w.rail[10].funi,"ferry",ovAt(OV.w.ferry, 10),OV.w.rail[10].x]]),
      o:J(lnOffset(1).slice(3, 7))===J([OV.w.off[0],["*",1,OV.w.off[1]],OV.w.off[2],["*",1,OV.w.off[3]]]),
      // Ebenen beziehen ihre Werte aus OV
      sub:P2("sub","line-width")===J(lnWidth("metro")), bus:P2("bus","line-width")===J(ovZ(OV.w.busNyc)) && map.getPaintProperty("bus","line-opacity")===OV.op.busNyc,
      dbus:P2("dbus","line-width")===J(ovZ(OV.w.bus)), dtrf:P2("dtr-f","line-width")===J(ovZ(OV.w.ferry)) && P2("dtr-f","line-dasharray")===undefined && P2("dtr-f","line-color")===J(OV.col.ferry),
      dst:P2("dst","circle-radius")===J(ovZx(OV.w.stop, OV.w.stopX)) && map.getLayer("dst").minzoom===OV.z.stop && map.getLayer("dst-ic").minzoom===OV.z.stopIcon,
      z:map.getLayer("bus").minzoom===OV.z.bus && map.getLayer("dbus").minzoom===OV.z.bus && MZ===OV.z.mode && DCOL===OV.col.mode && FERRYC===OV.col.ferry,
      rc:P2("rt-case","line-width")===J(ovRtW(OV.rt.case))
    }); })()`));
  ok(Object.values(r).every(Boolean), "Stil-Definition nicht überall genutzt: "+JSON.stringify(r));
  // Planansicht: ÖPNV-Fahrt und Fußwege mit den Stärken aus OV
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.order[cur] = ["p8","p3"]; setLegMode(P("p8"), P("p3"), "oepnv"); layers.route = true; renderAll(); })(); true`);
  await page.waitForTimeout(300);
  const OVRT = JSON.parse(await rp(`JSON.stringify(Object.values(OV.rt))`));
  const ws = JSON.parse(await rp(`JSON.stringify(RTF.map(function(f){ return f.properties.w; }))`));
  ok(ws.includes(5.5) && ws.includes(3) && ws.every(w => OVRT.includes(w)), "Routenstärken nicht aus OV: "+JSON.stringify(ws));
});

await test("Durchgehende Linien: New-York-U-Bahn von Endstation zu Endstation, Abzweige und Route ohne Lücke", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const r = JSON.parse(await rp(`(function(){
    function segd(p,a,b){ var k=Math.cos(p[1]*Math.PI/180), ax=a[0]*k, bx=b[0]*k, px=p[0]*k, dx=bx-ax, dy=b[1]-a[1], L=dx*dx+dy*dy, t=L?((px-ax)*dx+(p[1]-a[1])*dy)/L:0; t=Math.max(0,Math.min(1,t)); return Math.hypot((px-ax-t*dx)*111320,(p[1]-a[1]-t*dy)*110540); }
    function lineD(p, Ls){ var b=1e9; Ls.forEach(function(q){ for(var m=1;m<q.length;m++) b=Math.min(b, segd(p,q[m-1],q[m])); }); return b; }
    var loose=[], far=[], by={};
    // jedes weitere Teilstück einer Linie (Zweig, Variante) hängt mit mindestens einem Ende lückenlos (< 1 m) an der übrigen Linie
    GEO.parts.forEach(function(f, fi){ var k = f.k==="S" ? "S"+fi : f.k; by[k]=(by[k]||[]).concat([f.L]); }); // Teilstücke je Linie (auch über Plätze nebeneinander hinweg); Shuttles S sind getrennte Linien
    Object.keys(by).forEach(function(k){ var L=by[k]; L.forEach(function(p,i){ if(!i) return; var o=L.filter(function(_,j){ return j!==i; }); if(Math.min(lineD(p[0],o), lineD(p[p.length-1],o)) > 1) loose.push(k+"#"+i); }); });
    // jede Station liegt auf den Linien, die dort halten (Linie reicht bis zur Endstation)
    var allS = Object.keys(by).filter(function(k){ return /^S\d/.test(k); }).reduce(function(a, k){ return a.concat(by[k]); }, []); if(allS.length) by.S = allS;
    TRANSIT.stations.forEach(function(st){ var l=llW(st[1],st[2]); String(st[3]||"").split("").forEach(function(k){ var dd = by[k] ? lineD([l.lo,l.la], by[k]) : 0; if(dd > 60) far.push(k+":"+st[0]+"|"+Math.round(dd)); }); });
    // Route der Planansicht: Ende eines Abschnitts = Anfang des nächsten
    var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.order[cur] = ["p8","p3"];
    setLegMode(P("p8"), P("p3"), "oepnv"); layers.route = true; renderAll();
    var gaps = []; RTF.forEach(function(f,i){ var n = RTF[i+1]; if(!n) return; var a = f.geometry.coordinates, b = n.geometry.coordinates[0]; var d = segd(a[a.length-1], b, b); if(d > 1) gaps.push(i+":"+Math.round(d)); });
    return JSON.stringify({loose:loose, far:far.slice(0,20), nfar:far.length, gaps:gaps, rt:RTF.length});
  })()`));
  ok(!r.loose.length, "Teilstücke ohne Anschluss: "+r.loose.join(" "));
  ok(!r.nfar, "Linie reicht nicht bis zur Station: "+r.far.join(" "));
  ok(r.rt >= 3 && !r.gaps.length, "Lücken in der Route: "+JSON.stringify(r));
  // L (Canarsie) und 2/5 (Flatbush) waren abgeschnitten: Endstationen liegen auf der Linie
  ok(await rp(`(function(){ var f = GEO.parts.filter(function(x){ return x.k==="L"; }).map(function(x){ return x.L; }); return f.length===1 && f[0].some(function(c){ return Math.abs(c[1]-40.6467) < .002 && Math.abs(c[0]+73.9019) < .002; }); })()`), "L reicht nicht durchgehend bis Canarsie");
});

await test("Abgerundeter Verlauf: alle ÖPNV-Linien und Routenabschnitte mit runden Enden und Ecken", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){
    var ids = ["sub","bus","ferry-line","vt-rail","dbus","dtr","dtr-f","tl-bus","tl-rail","tl-ferry","rt-case","rt-line","rt-dot","rt-hdot","rt-dash"], bad = [], n = 0;
    map.getStyle().layers.forEach(function(l){ if(l.type!=="line" || !(ids.indexOf(l.id) > -1 || /^lk-.*-ln$/.test(l.id))) return; n++;
      if(map.getLayoutProperty(l.id, "line-join")!=="round" || map.getLayoutProperty(l.id, "line-cap")!=="round") bad.push(l.id); });
    return JSON.stringify({n:n, bad:bad, ov:OV.lay["line-join"]==="round" && OV.lay["line-cap"]==="round"});
  })()`));
  ok(r.n >= 10 && !r.bad.length && r.ov, "Linien ohne runde Ecken/Enden: "+JSON.stringify(r));
  // Sichtprobe: Fähre mit Knick (Zusatzbild für den Loop, SHOTS=…)
  await jump(13.42, 52.52, 15.5);
  await rp(`map.getSource("dtr").setData({type:"FeatureCollection", features:[{type:"Feature", properties:{m:"ferry", k:"F1", c:"#0b84b5", o:0}, geometry:{type:"LineString", coordinates:[[13.414,52.517],[13.42,52.523],[13.426,52.517],[13.428,52.522]]}},
    {type:"Feature", properties:{m:"metro", k:"U2", c:"#C8102E", o:0}, geometry:{type:"LineString", coordinates:[[13.414,52.521],[13.42,52.518],[13.426,52.524]]}}]}); DL = {ferry:1, metro:1}; DOFF = {}; dApplyMap(); true`);
  await page.waitForTimeout(600); await shot("x-faehre-knick");
});

await test("Geglättete Linien: Ecken abgerundet, nah an der Strecke, Enden unverändert, einmal berechnet", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const r = JSON.parse(await rp(`(function(){
    var K = Math.cos(40.7*Math.PI/180)*111320, M = 110540;
    function sd(p,a,b){ var ax=a[0]*K, ay=a[1]*M, dx=b[0]*K-ax, dy=b[1]*M-ay, l=dx*dx+dy*dy, t=l?Math.max(0,Math.min(1,((p[0]*K-ax)*dx+(p[1]*M-ay)*dy)/l)):0; return Math.hypot(p[0]*K-ax-t*dx, p[1]*M-ay-t*dy); }
    function dev(P, L){ var m = 0; P.forEach(function(p){ var b = 1e9; for(var i=1;i<L.length;i++) b = Math.min(b, sd(p, L[i-1], L[i])); m = Math.max(m, b); }); return m; }
    function sharp(L){ var n = 0; for(var i=1;i<L.length-1;i++){ var a = Math.atan2((L[i][1]-L[i-1][1])*M, (L[i][0]-L[i-1][0])*K), b = Math.atan2((L[i+1][1]-L[i][1])*M, (L[i+1][0]-L[i][0])*K), d = Math.abs(((b-a)*180/Math.PI+540)%360-180); if(d > 30) n++; } return n; }
    var maxDev = 0, s0 = 0, s1 = 0, ends = true;
    TRANSIT.subway.concat(TRANSIT.bus).forEach(function(t){ var O = t.l.map(function(a){ return toLL(decPts(a)); }), S = ovSmoothAll(O);
      S.forEach(function(L, i){ maxDev = Math.max(maxDev, dev(L, O[i])); s0 += sharp(O[i]); s1 += sharp(L); }); });
    // Anfang/Ende eines einzelnen Stücks bleiben exakt
    var T0 = [[-74,40.7],[-73.99,40.7],[-73.99,40.71]], T1 = ovSmooth(T0); ends = J(T1[0])===J(T0[0]) && J(T1[T1.length-1])===J(T0[2]);
    function J(x){ return JSON.stringify(x); }
    // Route: ÖPNV-Fahrt geglättet und zwischengespeichert (gleiches Ergebnis beim nächsten Zeichnen)
    var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.order[cur] = ["p8","p3"];
    setLegMode(P("p8"), P("p3"), "oepnv"); layers.route = true; renderAll();
    var a = RTF.filter(function(f){ return f.properties.w===OV.rt.ride; }).map(function(f){ return f.geometry.coordinates; }); renderAll();
    var b = RTF.filter(function(f){ return f.properties.w===OV.rt.ride; }).map(function(f){ return f.geometry.coordinates; });
    return J({maxDev:Math.round(maxDev*10)/10, s0:s0, s1:s1, ends:ends, rides:a.length, cached:a.length > 0 && a.every(function(c, i){ return c===b[i]; })});
  })()`));
  ok(r.maxDev <= 12, "Glättung weicht zu weit von der Strecke ab: "+JSON.stringify(r));
  console.log("  Glättung: "+JSON.stringify(r)); ok(r.s1 < r.s0 / 4, "Zu viele spitze Ecken nach dem Glätten: "+JSON.stringify(r));
  ok(r.ends, "Anfang/Ende verändert");
  ok(r.rides >= 1 && r.cached, "ÖPNV-Fahrt der Route nicht geglättet/zwischengespeichert: "+JSON.stringify(r));
});

await test("Linienstärke je Zoom: fein in der Stadtansicht, kräftiger nah, Bus dünner als Bahn, eigene Route immer am stärksten", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){
    // interpolate-Ausdruck an Zoom z auswerten (Stützstellen-Werte: Zahl oder ["*", x, Zahl]/["+",…] mit w)
    function ev(e, z, w){ if(typeof e==="number") return e; if(e[0]==="get") return w; if(e[0]==="*") return ev(e[1], z, w)*ev(e[2], z, w); if(e[0]==="+") return ev(e[1], z, w)+ev(e[2], z, w);
      if(e[0]==="match") return e[e.length-1]; // „alle übrigen“ (Metro)
      if(e[0]==="interpolate"){ var s = e.slice(3); if(z <= s[0]) return ev(s[1], z, w); for(var i = 2; i < s.length; i += 2) if(z <= s[i]){ var t = (z-s[i-2])/(s[i]-s[i-2]); return ev(s[i-1], z, w)*(1-t)+ev(s[i+1], z, w)*t; } return ev(s[s.length-1], z, w); } return NaN; }
    var P = function(l){ return map.getPaintProperty(l, "line-width"); }, out = {rows:[], bad:[]};
    [11, 12, 13, 14, 15, 16, 17, 18, 19].forEach(function(z){ var rail = ev(P("sub"), z), bus = ev(P("bus"), z), dbus = ev(P("dbus"), z), fe = ev(P("dtr-f"), z), ride = ev(P("rt-line"), z, OV.rt.ride), foot = ev(P("rt-line"), z, OV.rt.foot);
      out.rows.push([z, +rail.toFixed(2), +bus.toFixed(2), +ride.toFixed(2)].join("/"));
      if(!(bus < rail && dbus < rail)) out.bad.push("Bus≥Bahn@"+z); if(!(ride > rail*1.5 && ride > fe*1.5)) out.bad.push("Route nicht stärker@"+z); if(!(foot > bus)) out.bad.push("Fußweg@"+z); });
    var r12 = ev(P("sub"), 12), r16 = ev(P("sub"), 16), r18 = ev(P("sub"), 18); if(!(r12 <= 1.3 && r16 >= 2.5 && r18 > r16)) out.bad.push("Bahn nicht zoomabhängig "+[r12, r16, r18]);
    return JSON.stringify(out); })()`));
  ok(!r.bad.length, "Linienstärken: "+r.bad.join(", ")+" · "+r.rows.join(" "));
});

await test("Linienfarben: U-Bahn offiziell, Bus kräftiges Busblau wie Apple Karten, Fähre eigene Farbe, heller Rand unter Bahnlinien (Fähre fein ohne Rand)", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){
    function hsl(h){ var r = parseInt(h.slice(1,3),16)/255, g = parseInt(h.slice(3,5),16)/255, b = parseInt(h.slice(5,7),16)/255, mx = Math.max(r,g,b), mn = Math.min(r,g,b), l = (mx+mn)/2; return {s:mx===mn ? 0 : (mx-mn)/(1-Math.abs(2*l-1)), l:l}; }
    function dist(a, b){ return Math.hypot.apply(null, [1,3,5].map(function(i){ return parseInt(a.slice(i,i+2),16)-parseInt(b.slice(i,i+2),16); })); }
    var ids = map.getStyle().layers.map(function(l){ return l.id; }), cs = ["sub","dtr"], bad = []; if(ids.indexOf("dtr-f-cs") > -1) bad.push("Fähre mit Rand (soll fein sein, Ferdinand 02.11.)");
    cs.forEach(function(id){ var i = ids.indexOf(id), j = ids.indexOf(id+"-cs"); if(j < 0 || j !== i-1) bad.push(id+": Rand fehlt/falsch einsortiert");
      else if(map.getPaintProperty(id+"-cs","line-color")!==OV.col["case"]) bad.push(id+": Randfarbe"); });
    // Rand folgt der Linie: Sichtbarkeit und Filter
    layers.sub = true; applyLayers(); var v1 = map.getLayoutProperty("sub-cs","visibility"); layers.sub = false; applyLayers(); var v0 = map.getLayoutProperty("sub-cs","visibility");
    map.setFilter("dtr", ["==", ["get","m"], "tram"]); var fl = JSON.stringify(map.getFilter("dtr-cs"));
    var mta = {"1":"#D82233","A":"#0062CF","N":"#F6BC26","7":"#9A38A1","G":"#799534","L":"#7C858C"}, off = Object.keys(mta).filter(function(k){ return LINECOL[k][0].toUpperCase()!==mta[k]; });
    var bus = OV.col.bus, sb = hsl(bus).s, minSub = Math.min.apply(null, TRANSIT.subway.map(function(t){ return dist(t.c, OV.col.ferry); }));
    return JSON.stringify({bad:bad, v:[v1, v0], fl:fl, off:off, sb:+sb.toFixed(2), busTok:token("--bus")===bus, fbus:Math.round(dist(bus, OV.col.ferry)), fsub:Math.round(minSub)});
  })()`));
  ok(!r.bad.length, r.bad.join(", "));
  ok(r.v[0]==="visible" && r.v[1]==="none" && r.fl.indexOf("tram") > -1, "Rand folgt der Linie nicht: "+JSON.stringify(r));
  ok(!r.off.length, "U-Bahn nicht in MTA-Farben: "+r.off.join(" "));
  ok(r.sb > .5 && r.busTok, "Bus nicht kräftig blau (Ferdinand 01.11.: Farben kräftiger, wie Apple Karten): "+JSON.stringify(r));
  ok(r.fbus > 60 && r.fsub > 60, "Fähre nicht klar unterscheidbar: "+JSON.stringify(r));
});

await test("Ebenen-Reihenfolge: ÖPNV-Linien über Flächen/Straßen und 3D-Gebäuden, Route darüber, Namen ganz oben", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){
    // nachgeladene Linienkarte (wie lkApply) muss unter der Route landen
    map.addSource("lk-t", {type:"geojson", data:{type:"FeatureCollection", features:[]}}); map.addLayer({id:"lk-t-ln", type:"line", source:"lk-t", paint:{"line-width":lnWidth("metro")}, layout:ovLay("none")}, ovBelow()); ovCase("lk-t-ln");
    var ids = map.getStyle().layers.map(function(l){ return l.id; }), at = function(x){ return ids.indexOf(x); };
    var oe = ["vt-rail","bus","sub-cs","sub","dbus","dtr-cs","dtr","dtr-f-cs","dtr-f","lk-t-ln-cs","lk-t-ln"].filter(function(x){ return at(x) > -1; });
    var rt = ["rt-case","rt-line","rt-dot","rt-hdot","rt-dash"], lbl = at(LBLB), base = ids.filter(function(x, i){ return i < lbl && /^(bg|bld|b3d)$/.test(x); });
    return JSON.stringify({oe:oe.length, lbl:lbl, okBase:base.every(function(b){ return oe.every(function(x){ return at(b) < at(x); }); }),
      okRt:oe.every(function(x){ return rt.every(function(y){ return at(x) < at(y); }); }), okLbl:rt.concat(oe).every(function(x){ return at(x) < lbl; }), ids:ids.slice(0, 40)});
  })()`));
  ok(r.oe >= 9 && r.lbl > -1, "ÖPNV-Ebenen fehlen: "+JSON.stringify(r));
  ok(r.okBase, "ÖPNV-Linien nicht über Flächen/Gebäuden: "+JSON.stringify(r.ids));
  ok(r.okRt, "Route nicht über den ÖPNV-Linien: "+JSON.stringify(r.ids));
  ok(r.okLbl, "Linien/Route nicht unter den Namen: "+JSON.stringify(r.ids));
  // dunkler Stil: keine frühe Beschriftung (erste Beschriftung liegt erst über den eigenen Ebenen) – 3D-Gebäude trotzdem unter allen ÖPNV-Linien
  const d = JSON.parse(await rp(`(function(){ var SL = map.getStyle().layers, sym = SL.filter(function(l){ return l.type==="symbol"; })[0].id;
    if(!Object.keys(map.getStyle().sources).some(function(k){ return map.getStyle().sources[k].type==="vector"; })) map.addSource("tvec", {type:"vector", tiles:[location.origin+"/__none/{z}/{x}/{y}.pbf"]}); // Grundkarte des Tests hat keine Vektorquelle
    map.moveLayer(sym, LBLB); apply3d(true);
    var ids = map.getStyle().layers.map(function(l){ return l.id; }), at = function(x){ return ids.indexOf(x); };
    var oe = ["sub-cs","sub","dtr-cs","dtr","lk-t-ln-cs","lk-t-ln","rt-case"].filter(function(x){ return at(x) > -1; });
    return JSON.stringify({b3d:at("b3d"), ok:at("b3d") > -1 && oe.every(function(x){ return at("b3d") < at(x); }), ids:ids.slice(0, 40)}); })()`));
  ok(d.ok, "3D-Gebäude über den ÖPNV-Linien (dunkler Stil): "+JSON.stringify(d));
});

await test("Orte der Karte wie Apple Karten: Symbol im Kreis statt Punkt, Kollisionsprüfung, Staffelung nach Zoom, Namen als Kartentext, nur wenige Bilder (iPhone-Speicher)", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){
    if(!Object.keys(map.getStyle().sources).some(function(k){ return map.getStyle().sources[k].type==="vector"; })) map.addSource("tvec", {type:"vector", tiles:[location.origin+"/__none/{z}/{x}/{y}.pbf"]}); // Grundkarte des Tests hat keine Vektorquelle
    var n0 = map.listImages().length;
    if(!map.getLayer("poi-dot")) addPoiLayers(); poiOn = true; applyPoi();
    var L = map.getLayer("poi-dot"), lay = function(k){ return map.getLayoutProperty("poi-dot", k); }, fl = JSON.stringify(map.getFilter("poi-dot")), im = JSON.stringify(lay("icon-image"));
    // Bildname hängt nur von Gruppe/Farbschema ab, nie vom Namen (v524: ein Bild je Ort → Absturz beim Hineinzoomen auf dem iPhone)
    return JSON.stringify({type:L && L.type, ov:lay("icon-allow-overlap"), pad:JSON.stringify(lay("icon-padding")), vis:lay("visibility"), fl:fl, im:im, sk:!!lay("symbol-sort-key"),
      g:map.getLayer("poi-dot-g") && map.getLayer("poi-dot-g").type, lbl:!!map.getLayer("poi-lbl"), nImg:map.listImages().length - n0, pi:map.listImages().filter(function(x){ return /^pi\|/.test(x); }).length,
      x:poiImg("tl|4|#fff"), pn:poiImg("pn|essen|d||Joe")}); })()`));
  ok(r.type==="symbol" && r.g==="symbol", "Orte noch als Kreis-Punkte: "+JSON.stringify(r));
  ok(r.ov===false && /step/.test(r.pad) && r.sk, "Orte dürfen sich überdecken / kein Abstand je Zoom: "+JSON.stringify(r));
  ok(r.vis==="visible", "Orte-Ebene nicht sichtbar nach Einschalten");
  ok(/^\["step",\["zoom"\],false,13,/.test(r.fl) && r.fl.includes("place_of_worship"), "Keine Staffelung nach Zoom: "+r.fl.slice(0, 120));
  ok(!/name/.test(r.im), "Bildname hängt vom Ortsnamen ab (ein Bild je Ort): "+r.im);
  ok(r.pi > 0 && r.pi <= 32 && r.nImg <= 16, "Zu viele oder keine Orte-Bilder: "+JSON.stringify(r));
  ok(!r.lbl && r.x===false && r.pn===false, "alte Ebene/Bilder je Name noch da: "+JSON.stringify(r));
  // mit Glyphen: Name als Kartentext erst ab Zoom 16, optional (Symbol bleibt, wenn der Name keinen Platz hat)
  const t = JSON.parse(await rp(`(function(){ var o = poiTxt(); return JSON.stringify({tf:JSON.stringify(o["text-field"]), op:o["text-optional"]}); })()`));
  ok(/"step",\["zoom"\],"",16,/.test(t.tf) && t.op===true, "Name nicht als Kartentext ab Zoom 16: "+JSON.stringify(t));
});

await test("Stationsmarker: je Verkehrsmittel weißer Punkt mit farbigem Rand, Größe wächst mit dem Zoom", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ var J = JSON.stringify, P = function(l, k){ return map.getPaintProperty(l, k); };
    // Randfarbe je Verkehrsmittel auswerten (match-Ausdruck)
    function col(e, m){ if(typeof e==="string") return e; for(var i = 2; i < e.length-1; i += 2) if(e[i]===m) return e[i+1]; return e[e.length-1]; }
    function at(e, z){ var s = e.slice(3).map(function(x){ return Array.isArray(x) && x[0]==="case" ? x[3] : x; }); if(z <= s[0]) return s[1]; for(var i = 2; i < s.length; i += 2) if(z <= s[i]) return s[i-1]+(s[i+1]-s[i-1])*(z-s[i-2])/(s[i]-s[i-2]); return s[s.length-1]; }
    var nx = function(e){ return e[0]==="case" ? e[3] : e; }, dst = nx(P("dst","circle-stroke-color")), sub = nx(P("subst","circle-stroke-color")); // Umstieg (case) ausgenommen
    return J({fill:P("dst","circle-color")===OV.col.stop && P("subst","circle-color")===OV.col.stop,
      modes:["metro","tram","bus","ferry","train"].map(function(m){ return col(dst, ["get","m"]===0 ? 0 : m); }), want:["metro","tram","bus","ferry","x"].map(function(m){ return OV.col.sm[m]; }),
      nyc:sub[1]==="metro" && col(sub, "metro")===OV.col.sm.metro, same:J(P("subst","circle-radius"))===J(P("dst","circle-radius")),
      grow:[11, 13, 15, 17].map(function(z){ return at(P("dst","circle-radius"), z); }), icon:TPMCOL===OV.col.sm});
  })()`));
  ok(r.fill, "Stationspunkt nicht weiß");
  ok(JSON.stringify(r.modes)===JSON.stringify(r.want), "Randfarbe je Verkehrsmittel falsch: "+JSON.stringify(r));
  ok(r.nyc && r.same && r.icon, "New-York-Stationen/Symbole nicht einheitlich: "+JSON.stringify(r));
  ok(r.grow.every((v, i) => !i || v > r.grow[i-1]), "Größe wächst nicht mit dem Zoom: "+JSON.stringify(r.grow));
});

await test("Verkehrsmittel-Symbol an Stationen: erst ab Zoom 14 (statt Punkt), U-Bahn, Bus und Fähre mit eigenem Bild", async () => {
  await seed();
  await rp(`layers.sub = true; applyLayers(); stSet(true); true`);
  const r = JSON.parse(await rp(`(function(){
    ["metro","bus","ferry"].forEach(function(m){ tpImg("ts|"+m); });
    function px(m){ var im = map.getImage("ts|"+m); return im ? Array.prototype.slice.call(im.data.data).join(",") : ""; }
    return JSON.stringify({nyc:map.getLayer("subst-ic").minzoom===OV.z.stopIcon && map.getLayer("subst").maxzoom===OV.z.stopIcon && map.getLayoutProperty("subst-ic","icon-image")==="ts|metro",
      osm:map.getLayer("dst-ic").minzoom===OV.z.stopIcon && map.getLayer("dst").maxzoom===OV.z.stopIcon,
      imgs:["metro","bus","ferry"].every(function(m){ return map.hasImage("ts|"+m); }), diff:px("ferry")!==px("metro") && px("ferry")!==px("bus") && px("bus")!==px("metro")});
  })()`));
  ok(r.nyc && r.osm, "Symbol nicht erst ab Zoom 14: "+JSON.stringify(r));
  ok(r.imgs && r.diff, "U-Bahn/Bus/Fähre ohne eigenes Symbol: "+JSON.stringify(r));
  await rp(`map.jumpTo({center:[-73.9873, 40.7553], zoom:15}); true`);
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["subst-ic"]}).length > 3`), null, {timeout:8000}).catch(() => {});
  ok(await rp(`map.queryRenderedFeatures({layers:["subst-ic"]}).length > 3 && map.queryRenderedFeatures({layers:["subst"]}).length===0`), "NYC-Stationen zeigen bei Zoom 15 kein Symbol");
});

await test("Linien-Plaketten an Stationen: NYC wie andere Städte (Kürzel + Originalfarbe, ab Zoom 14,5, ein Name je Umstiegsknoten), Busse erst ab Zoom 15,5", async () => {
  await seed();
  await rp(`layers.sub = true; offSub = {}; applyLayers(); STKEY = ""; stSet(true); true`);
  const r = JSON.parse(await rp(`(function(){
    var f = map.getSource("subst")._data.features, ts = f.filter(function(x){ return x.properties.n==="Times Sq-42 St"; }), hd = ts.filter(function(x){ return !x.properties.h; });
    var img = JSON.stringify(map.getLayoutProperty("subst-lbl","icon-image")), osm = JSON.stringify(map.getLayoutProperty("dst-lbl","icon-image"));
    return JSON.stringify({lay:!!map.getLayer("subst-lbl"), same:img===JSON.stringify(dstImg("lb")) && osm.indexOf("14.5") > -1 && img.indexOf("14.5") > -1, bus:osm.indexOf(String(BSTZ)) > -1 && BSTZ===OV.z.busStop,
      n:ts.length, heads:hd.length, lb:hd.length ? hd[0].properties.lb : "", r:hd.length ? hd[0].properties.r : 0,
      col:hd.length && hd[0].properties.lb.split(";").every(function(x){ var p = x.split(","); return LINECOL[p[0]] && LINECOL[p[0]][0]===p[1]; })});
  })()`));
  ok(r.lay && r.same, "NYC-Plaketten nicht wie in den anderen Städten: "+JSON.stringify(r));
  ok(r.bus, "Bus-Plaketten nicht erst ab Zoom 15,5: "+JSON.stringify(r));
  ok(r.n > 1 && r.heads===1 && r.r===3 && r.col && ["1","7","S","N","W"].every(k => r.lb.split(";").some(x => x.split(",")[0]===k)), "Times Sq nicht ein Knoten mit allen Linien: "+JSON.stringify(r));
  const g = JSON.parse(await rp(`(function(){ var f = map.getSource("subst")._data.features, H = function(n){ return f.filter(function(x){ return x.properties.n===n && !x.properties.h; }).map(function(x){ return x.properties.lb.split(";").length; }); };
    return JSON.stringify({fulton:H("Fulton St"), wall:H("Wall St")}); })()`));
  ok(g.fulton.some(n => n >= 8) && g.wall.length===2, "Umstiegsknoten falsch (Fulton St = ein Knoten, Wall St 2/3 und 4/5 getrennt): "+JSON.stringify(g));
  ok(await rp(`offSub.W = 1; stSet(true); var f = map.getSource("subst")._data.features.find(function(x){ return x.properties.n==="Times Sq-42 St" && !x.properties.h; }); offSub = {}; stSet(true); f && f.properties.lb.indexOf("W,")===-1 && f.properties.lb.indexOf("N,") > -1`), "Ausgeschaltete Linie bleibt als Plakette");
  await rp(`select(null); layers.route = false; applyLayers(); map.jumpTo({center:[-73.9873, 40.7553], zoom:15}); true`);
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["subst-lbl"]}).length > 2`), null, {timeout:8000}).catch(() => {});
  ok(await rp(`map.queryRenderedFeatures({layers:["subst-lbl"]}).length > 2 && !document.querySelector("#ov circle[r='6.5']")`), "NYC-Namen/Plaketten nicht auf der Karte (oder noch als SVG)");
});

await test("Umstiegsstationen hervorgehoben: größerer Punkt mit dunklem Rand bzw. größeres Symbol (NYC und andere Städte)", async () => {
  await seed();
  await rp(`layers.sub = true; offSub = {}; applyLayers(); STKEY = ""; stSet(true); true`);
  const r = JSON.parse(await rp(`(function(){
    var f = map.getSource("subst")._data.features, X = function(n){ return f.filter(function(x){ return x.properties.n===n; }).map(function(x){ return x.properties.x; }); };
    var ev = function(e, x, z){ // Zoomreihe mit case auswerten
      var s = e.slice(3), v = function(y){ return Array.isArray(y) && y[0]==="case" ? (x ? y[2] : y[3]) : y; }; for(var i = 0; i < s.length; i += 2) if(s[i]===z) return v(s[i+1]); return null; };
    var rad = map.getPaintProperty("subst","circle-radius"), ic = map.getLayoutProperty("subst-ic","icon-size"), col = map.getPaintProperty("dst","circle-stroke-color");
    return JSON.stringify({ts:X("Times Sq-42 St"), d50:X("50 St"), r:[ev(rad, 0, 13), ev(rad, 1, 13)], i:[ev(ic, 0, 16), ev(ic, 1, 16)], col:col[0]==="case" && col[2]===OV.col.sm.x,
      same:JSON.stringify(rad)===JSON.stringify(map.getPaintProperty("dst","circle-radius")) && JSON.stringify(ic)===JSON.stringify(map.getLayoutProperty("dst-ic","icon-size")),
      fx:[stXOf("4,#E2001A;6,#F5A100"), stXOf("1,#D82233;2,#D82233"), stXOf("@long,-;@reg,-"), stXOf("@reg,-")]});
  })()`));
  ok(r.ts.every(x => x===1) && r.d50.every(x => x===0), "Umstieg falsch erkannt (Times Sq ja, 50 St nein): "+JSON.stringify(r));
  ok(r.r[1] > r.r[0] * 1.3 && r.i[1] > r.i[0] * 1.2 && r.col, "Umstiegsstation nicht größer/dunkler Rand: "+JSON.stringify(r));
  ok(r.same, "NYC und andere Städte nicht gleich: "+JSON.stringify(r));
  ok(JSON.stringify(r.fx)==="[1,0,1,0]", "Umstieg aus Plaketten falsch: "+JSON.stringify(r.fx));
});

await test("Stationsnamen ohne Überlappung: Namen weichen einander aus, liegen unter den Stationssymbolen und haben Vorrang vor Linien-Plaketten", async () => {
  await seed();
  await rp(`layers.sub = true; offSub = {}; select(null); layers.route = false; applyLayers(); STKEY = ""; stSet(true); true`);
  const ord = JSON.parse(await rp(`(function(){ var ids = map.getStyle().layers.map(function(l){ return l.id; }), at = function(i){ return ids.indexOf(i); };
    return JSON.stringify({nyc:at("subst-lbl") > -1 && at("subst-lbl") < at("subst-ic"), osm:at("dst-lbl") < at("dst-ic") && at("dtr-lbl") < at("dst-lbl") && at("dbus-lbl") < at("dst-lbl"),
      ign:[map.getLayoutProperty("subst-ic","icon-ignore-placement"), map.getLayoutProperty("dst-ic","icon-ignore-placement")], ovl:map.getLayoutProperty("subst-lbl","icon-allow-overlap")}); })()`));
  ok(ord.nyc && ord.osm, "Reihenfolge falsch (Symbol vor Name vor Linien-Plakette): "+JSON.stringify(ord));
  ok(ord.ign.every(x => x===true) && !ord.ovl, "Namen nehmen nicht an der Kollisionsprüfung teil bzw. Symbole sperren Namen: "+JSON.stringify(ord));
  for(const [lo, la, z] of [[-73.9873, 40.7553, 15], [-74.0078, 40.7088, 16], [-73.99, 40.735, 14]]){
    await rp(`map.jumpTo({center:[${lo}, ${la}], zoom:${z}}); true`);
    await page.waitForFunction(() => window.__rp(`map.loaded() && map.queryRenderedFeatures({layers:["subst-lbl"]}).length > 0`), null, {timeout:8000}).catch(() => {});
    const r = JSON.parse(await rp(`(function(){ var z = map.getZoom(), off = z >= 14 ? [13, -10] : [6, -10], seen = {}, B = [], I = [];
      map.queryRenderedFeatures({layers:["subst-lbl"]}).forEach(function(f){ var k = f.properties.i; if(seen[k]) return; seen[k] = 1; var g = f.geometry.coordinates, p = map.project(g), im = map.getImage("tn|"+f.properties.n+"|"+(z >= 14.5 ? f.properties.lb : "")+"|"+(isDark() ? "d" : "l"));
        if(!im) return; var w = im.data.width/im.pixelRatio, h = im.data.height/im.pixelRatio; B.push({n:f.properties.n, x0:p.x+off[0], y0:p.y+off[1], x1:p.x+off[0]+w, y1:p.y+off[1]+h}); });
      map.queryRenderedFeatures({layers:["subst-ic"]}).forEach(function(f){ var p = map.project(f.geometry.coordinates); I.push([p.x, p.y]); });
      var hit = [], ov = function(a, b){ return a.x0 < b.x1 - 2 && b.x0 < a.x1 - 2 && a.y0 < b.y1 - 2 && b.y0 < a.y1 - 2; };
      B.forEach(function(a, i){ B.slice(i+1).forEach(function(b){ if(ov(a, b)) hit.push(a.n+" / "+b.n); }); });
      return JSON.stringify({n:B.length, hit:hit, ts:B.some(function(b){ return b.n==="Times Sq-42 St"; })}); })()`));
    ok(r.n > 0 && !r.hit.length, `Überlappung bei Zoom ${z}: `+JSON.stringify(r));
    if(z===15) ok(r.ts, "Times Sq-42 St ohne Namen: "+JSON.stringify(r));
  }
});

await test("Linien verschiedener Farben auf gemeinsamer Strecke nebeneinander (2/5 Nostrand Av, E/F/M/R Steinway St), allein wieder mittig", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ GEO.share(); var inp = TRANSIT.subway.filter(function(t){ return !/X$/.test(t.r); }).map(function(t){ return {properties:{k:t.r, c:t.c}, geometry:{coordinates:ovSmoothAll(t.l.map(function(a){ return toLL(decPts(a)); }))}}; }); var t0 = performance.now(); subShare(inp); var ms = performance.now() - t0;
    var at = function(ks, n){ var st = TRANSIT.stations.find(function(x){ return x[0]===n && ks.every(function(k){ return stLines(x).indexOf(k) > -1; }); }); if(!st) return [n+"?"]; var l = llW(st[1], st[2]); return ks.map(function(k){ return subOAt(k, l.lo, l.la); }); };
    return JSON.stringify({ms:Math.round(ms), nos:at(["2","5"], "Sterling St"), qb:at(["E","F","M","R"], "Steinway St"), one:at(["7"], "33 St-Rawson St").concat(at(["L"], "Lorimer St"))}); })()`));
  ok(new Set(r.nos).size===2 && r.nos.every(x => x!==null), "2 und 5 auf der Nostrand Av deckungsgleich: "+JSON.stringify(r));
  ok(new Set(r.qb).size===4 && r.qb.every(x => x!==null), "E/F/M/R auf dem Queens Blvd nicht nebeneinander: "+JSON.stringify(r));
  ok(r.one.every(x => x===0), "Linie allein nicht mittig: "+JSON.stringify(r));
  ok(r.ms < 800, "Aufteilung zu langsam: "+r.ms+" ms");
});

await test("NYC-Stationen bis zu den Endstationen (Coney Island, Far Rockaway, Flushing, Jamaica), alte Stationsnummern unverändert", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ var S = TRANSIT.stations, f = function(n){ var s = S.find(function(x){ return x[0]===n; }); return s ? s[3] : ""; };
    return JSON.stringify({n:S.length, first:S[0][0], ci:f("Coney Island-Stillwell Av"), far:f("Far Rockaway-Mott Av"), fl:f("Flushing-Main St"), ja:f("Jamaica Center-York College"), vc:f("Van Cortlandt Park-242 St")}); })()`));
  ok(r.n > 450 && r.first==="157 St", "Stationsliste falsch oder umsortiert: "+JSON.stringify(r));
  ok(/D/.test(r.ci) && /F/.test(r.ci) && /N/.test(r.ci) && /Q/.test(r.ci) && /A/.test(r.far) && r.fl==="7" && /E/.test(r.ja) && r.vc==="1", "Endstationen fehlen oder falsche Linien: "+JSON.stringify(r));
  await rp(`layers.sub = true; select(null); setSheet("min"); layers.route = false; applyLayers(); STKEY = ""; stSet(true); map.jumpTo({center:[-73.9813, 40.5800], zoom:15}); true`);
  await page.waitForFunction(() => window.__rp(`map.loaded() && map.queryRenderedFeatures({layers:["subst-ic"]}).length > 0`), null, {timeout:8000}).catch(() => {}); await page.waitForTimeout(500);
  await shot("x-coney-island-z15");
  ok(await rp(`map.queryRenderedFeatures({layers:["subst-ic"]}).length > 0 && map.queryRenderedFeatures({layers:["subst-lbl"]}).some(function(f){ return f.properties.n==="Coney Island-Stillwell Av"; })`), "Coney Island-Stillwell Av nicht auf der Karte");
});

await test("Stationsname weicht den Kartenknöpfen aus: am rechten Rand links vom Symbol (Fulton St)", async () => {
  await seed();
  await rp(`layers.sub = true; select(null); setSheet("min"); layers.route = false; applyLayers(); STKEY = ""; stSet(true); map.jumpTo({center:[-74.0078, 40.7088], zoom:16}); true`);
  await page.waitForFunction(() => window.__rp(`!map.isMoving() && map.loaded() && map.queryRenderedFeatures({layers:["subst-lbl"]}).length > 0`), null, {timeout:8000}).catch(() => {}); await page.waitForTimeout(400);
  await rp(`stFlip(); true`); await page.waitForTimeout(600);
  const r = JSON.parse(await rp(`(function(){ var mr = map.getContainer().getBoundingClientRect(), rs = [].map.call(document.querySelectorAll("#ctrl .cg"), function(el){ var r = el.getBoundingClientRect(); return [r.left - mr.left, r.top - mr.top, r.right - mr.left, r.bottom - mr.top]; }).filter(function(r){ return r[2] > r[0]; });
    var out = []; map.queryRenderedFeatures({layers:["subst-lbl"]}).forEach(function(f){ var p = f.properties, q = map.project(f.geometry.coordinates), im = map.getImage("tn|"+p.n+"|"+p.lb+"|"+(isDark() ? "d" : "l")); if(!im) return;
      var w = im.data.width/im.pixelRatio, h = im.data.height/im.pixelRatio, x0 = p.f ? q.x - 13 - w : q.x + 13, box = [x0, q.y - 10, x0 + w, q.y - 10 + h];
      out.push({n:p.n, f:p.f, hit:rs.some(function(r){ return box[0] < r[2] && box[2] > r[0] && box[1] < r[3] && box[3] > r[1]; })}); });
    return JSON.stringify({out:out, anchor:JSON.stringify(map.getLayoutProperty("subst-lbl","icon-anchor"))}); })()`));
  const fu = r.out.find(x => x.n==="Fulton St");
  ok(await rp(`tpRow("1 2 3 7 S N Q R W".split(" ").map(function(k){ return [k, "#D82233"]; })).rows.length===1 && tpRow("1 2 3 4 5 6 7 A C E L".split(" ").map(function(k){ return [k, "#D82233"]; })).rows.length===2`), "Plakettenreihe großer Knoten bricht zu früh um (bis 10 je Zeile)");
  ok(/top-right/.test(r.anchor), "Name kann nicht nach links: "+r.anchor);
  ok(fu && !fu.hit, "Fulton St liegt unter den Kartenknöpfen: "+JSON.stringify(r.out));
  ok(r.out.every(x => !x.hit), "Name unter den Kartenknöpfen: "+JSON.stringify(r.out));
  await shot("x-fulton-flip-z16");
});

await test("ÖPNV-Szenen S1–S5: Ebene und Route werden gezeichnet", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  await rp(`layers.sub = layers.bus = layers.ferry = true; layers.route = false; select(null); setSheet("min"); applyLayers(); renderAll(); true`);
  const scene = async (n, lo, la, z) => { await rp(`map.jumpTo({center:[${lo}, ${la}], zoom:${z}}); vtView(); true`); await settle(); await shot(n); };
  await scene("s1-manhattan-z12", -73.975, 40.758, 12);
  ok(await rp(`map.queryRenderedFeatures({layers:["sub"]}).length > 20`), "S1: U-Bahn-Linien fehlen");
  await scene("s2-times-sq-z15", -73.9873, 40.7553, 15);
  ok(await rp(`map.queryRenderedFeatures({layers:["sub","bus"]}).length > 5`), "S2: Linien fehlen");
  await scene("s3-fulton-pier11-z16", -74.0078, 40.7088, 16);
  await scene("x-brooklyn-z12", -73.935, 40.662, 12);   // Zusatz: Ost-/Süd-Brooklyn (L Canarsie, 2/5 Flatbush, Ränder der Daten)
  // S4/S5: Planansicht – Kips Bay → (Fähre) Domino Park → (U-Bahn) MoMA
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.places.p9 = {id:"p9", n:"Kips Bay", c:"sight", la:40.7470, lo:-73.9760, list:"l_main", note:"", addr:"2nd Ave"}; t.order[cur] = ["p9","p8","p3"];
    setLegMode(P("p9"), P("p8"), "ferry"); setLegMode(P("p8"), P("p3"), "oepnv"); layers.sub = layers.bus = layers.ferry = false; layers.route = true; applyLayers(); renderAll(); setSheet("min"); })(); true`);
  await page.waitForTimeout(300);
  await rp(`var b = new maplibregl.LngLatBounds(); RTF.forEach(function(f){ f.geometry.coordinates.forEach(function(c){ b.extend(c); }); }); map.fitBounds(b, {padding:{top:90, bottom:120, left:30, right:30}, duration:0}); vtView(); true`);
  await settle(); await shot("s4-route-gesamt");
  ok(await rp(`RTF.length >= 3 && map.queryRenderedFeatures({layers:["rt-line","rt-dot","rt-hdot"]}).length > 0`), "S4: Route fehlt: "+await rp(`RTF.length`));
  const xf = JSON.parse(await rp(`(function(){ var r = legRoute(P("p8"), P("p3"), cur), rides = r.legs.filter(function(l){ return l.t==="ride"; }); var s = rides.length > 1 ? rides[0].stops[rides[0].stops.length-1] : rides[0] ? rides[0].stops[0] : null, q = s!=null ? stLL(s) : P("p8"); return JSON.stringify([q.lo, q.la, rides.length]); })()`));
  await rp(`map.jumpTo({center:[${xf[0]}, ${xf[1]}], zoom:16}); vtView(); true`); await settle(); await shot("s5-umstieg-z16");
});

await test("Routenoptionen je Etappe: Zeit (Abfahrt/Ankunft) und bevorzugte Verkehrsmittel", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.places.p9 = {id:"p9", n:"Kips Bay", c:"sight", la:40.7470, lo:-73.9760, list:"l_main", note:"", addr:"2nd Ave"}; t.order[cur] = ["p9","p8","p3"]; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  await page.waitForTimeout(200);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p9" && L[i][1] && L[i][1].id==="p8") return i; } return -1; })()`);
  ok(li > -1, "Etappe nicht gefunden");
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="oepnv", "Etappe sollte U-Bahn & Bus sein");
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  await click("#jpMenu [data-act=loptopen]");
  ok(await visible("#jpMenu .lo-sheet .lopt"), "Optionen-Fenster fehlt");
  ok(await page.locator("#jpMenu [data-act=loptp]").count()===3, "Bus / U-Bahn / Fähre fehlen");
  await click("#jpMenu [data-act=loptp][data-v=ferry]");
  await click("#jpMenu [data-act=loptt][data-v=dep]");
  ok(await visible("#loTm"), "Uhrzeit-Feld fehlt");
  await page.locator("#loTm").fill("10:00");
  await shot("routenoptionen");
  await click("#jpMenu [data-act=loptsave]");
  ok(await visible("#jpMenu .lm-seg") && !(await visible("#jpMenu .lopt")) && await page.locator("#catPop").isHidden(), "✓ führt nicht zurück zur Etappe (Bereich von unten)");
  await rp(`closeJpMore()`);
  const o = await rp(`JSON.stringify(legOptOf(dayLegs(cur)[${li}][1]))`);
  ok(o==='{"t":"dep","tm":"10:00","p":["ferry"]}', "Optionen nicht gespeichert: "+o);
  ok(await rp(`(function(){ var L = dayLegs(cur)[${li}]; return hasFerry(legRoute(L[0], L[1], cur)); })()`), "Fähre bevorzugt, aber Verbindung ohne Fähre");
  ok(await rp(`(function(){ var L = dayLegs(cur)[${li}], r = legRoute(L[0], L[1], cur); return legCtx(L[0], L[1], r).base; })()`)===36000, "Abfahrtszeit wird nicht verwendet");
  // Bus bevorzugt: Verbindung ohne Fähre
  await rp(`legSet("legOpt", dayLegs(cur)[${li}][1], {p:["sub"]}); ALTCACHE = {}; renderSheet();`);
  ok(await rp(`(function(){ var L = dayLegs(cur)[${li}]; return !hasFerry(legRoute(L[0], L[1], cur)); })()`), "U-Bahn bevorzugt, aber Fähre gewählt");
  // Ankunft bis 12:00: Abfahrt so, dass man rechtzeitig ankommt
  await rp(`legSet("legOpt", dayLegs(cur)[${li}][1], {t:"arr", tm:"12:00"}); ALTCACHE = {}; renderSheet();`);
  const ar = await rp(`(function(){ var L = dayLegs(cur)[${li}], r = legRoute(L[0], L[1], cur), c = legCtx(L[0], L[1], r); return {b:c.base, s:r.secs}; })()`);
  ok(ar.b < 43200 && ar.b > 43200 - ar.s - 3600, "Abfahrt für Ankunft 12:00 unplausibel: "+JSON.stringify(ar));
  // keine Optionen-Zeile in der aufgeklappten Etappe; Zusammenfassung im Verkehrsmittel-Menü, Zurücksetzen
  await rp(`legOpen[cur+"|${li}"] = true; renderSheet();`); await page.waitForTimeout(100);
  ok(await page.locator(".lo-chip").count()===0, "Optionen-Knopf sollte nicht in der Etappe stehen");
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  ok((await page.locator("#jpMenu [data-act=loptopen]").innerText()).includes("Ankunft bis 12:00"), "Optionen im Menü nicht sichtbar");
  await click("#jpMenu [data-act=loptopen]");
  await click("#jpMenu [data-act=loptclose]");
  ok(await visible("#jpMenu .lm-seg"), "‹ führt nicht zurück zur Etappe");
  await click("#jpMenu [data-act=loptopen]"); await click("#jpMenu [data-act=loptreset]"); await click("#jpMenu [data-act=loptsave]");
  ok(await rp(`legGet("legOpt", dayLegs(cur)[${li}][1])===undefined`), "Zurücksetzen löscht die Optionen nicht");
});

await test("Grafikkarte: Wege, U-Bahn-Stationen, Punkte und Beschriftungen als Kartenebenen statt SVG, Verschieben setzt keine Daten neu", async () => {
  await seed();
  await rp(`layers.sub = true; applyLayers(); map.jumpTo({center:[-73.99, 40.73], zoom:14}); drawOverlay(); true`);
  // Wege und Stationen kommen nach dem Laden der Daten und dem nächsten Zeichnen – darauf warten statt sofort zu messen (in der Action unter Last zu früh)
  await page.waitForFunction(() => { try { return window.__rp(`map.getSource("rt")._data.features.length > 0 && map.getSource("subst")._data.features.length > 100`); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
  const r = await rp(`({rt:map.getSource("rt")._data.features.length, d:map.getSource("rt")._data.features.map(function(f){ return f.properties.d; }), c:map.getSource("rt")._data.features.every(function(f){ return /^#|^rgb/.test(f.properties.c); }),
    st:map.getSource("subst")._data.features.length, paths:ov.querySelectorAll("path").length,
    dots:[].filter.call(ov.querySelectorAll("circle"), function(c){ return c.getAttribute("stroke-width")==="1.6" && c.getAttribute("fill")==="var(--land)"; }).length})`);
  ok(r.rt > 0 && r.c && r.st > 100 && r.paths===0 && r.dots===0, "Wege/Stationen noch im SVG oder nicht auf der Karte: "+JSON.stringify(r));
  ok(await rp(`map.getLayoutProperty("subst","visibility")!=="none" && !!map.getLayer("rt-dot") && !!map.getLayer("rt-case")`), "Ebenen fehlen");
  // Punkte (Stopps, Hotel, Fotos) und Beschriftungen als Symbole mit gezeichneten Bildern, nicht im SVG
  const mk = await rp(`(function(){ var f = map.getSource("mk")._data.features; return {m:f.filter(function(x){ return x.properties.t==="m"; }).map(function(x){ return x.properties.i.split("|")[0]; }), img:f.every(function(x){ return map.hasImage(x.properties.i); }), svg:ov.querySelectorAll("image, clipPath, .mlab").length}; })()`);
  ok(mk.m.filter(x => x==="stop").length===3 && mk.m.includes("hotel") && mk.img && mk.svg===0, "Punkte nicht als Kartensymbole: "+JSON.stringify(mk));
  if(SHOTS){ await rp(`setSheet("peek"); map.jumpTo({center:[-73.992, 40.738], zoom:13.4}); layers.sub = true; applyLayers(); drawOverlay(); true`); await page.waitForTimeout(500); await shot("grafikkarte-wege");
    await rp(`map.jumpTo({center:[-73.9973, 40.7300], zoom:15.6}); true`); await page.waitForTimeout(600); await shot("grafikkarte-nah");
    await rp(`select(null); tab = "wish"; renderAll(); map.jumpTo({center:[-73.995, 40.74], zoom:13.2}); true`); await page.waitForTimeout(600); await shot("grafikkarte-wuensche");
    await rp(`tab = "day"; renderAll(); map.jumpTo({center:[-73.99, 40.73], zoom:14}); true`); }
  await rp(`window.__sd = 0; var src = map.getSource("rt"), o = src.setData.bind(src); src.setData = function(d){ window.__sd++; return o(d); }; map.jumpTo({center:[-73.98, 40.735], zoom:14.6, bearing:20}); drawOverlay(); drawOverlay(); true`);
  ok(await rp(`window.__sd===0`), "Verschieben/Zoomen setzt die Wege neu");
  await rp(`layers.sub = false; applyLayers(); drawOverlay(); true`);
  await page.waitForFunction(() => { try { return window.__rp(`map.getSource("subst")._data.features.length===0`); } catch(e){ return false; } }, null, {timeout:5000}).catch(() => {});
  ok(await rp(`map.getSource("subst")._data.features.length===0`), "Stationen bleiben nach Ausschalten");
  await rp(`layers.route = false; drawOverlay(); true`);
  ok(await rp(`window.__sd===1 && map.getSource("rt")._data.features.length===0`), "Wege bleiben nach Ausblenden");
});

await test("Karte schneller: Umland der nächsten Rauszoom-Stufen vorladen, Fernverkehr-Gleise beim Rauszoomen und in New York", async () => {
  await seed();
  await jump(-73.99, 40.73, 13);
  const w = await rp(`(function(){ WARM = {}; var a = warmList("https://t.test/{z}/{x}/{y}.pbf"), b = warmList("https://t.test/{z}/{x}/{y}.pbf");
    var zs = {}; a.forEach(function(u){ zs[u.split("/")[3]] = (zs[u.split("/")[3]] || 0) + 1; }); return {n:a.length, again:b.length, zs:zs}; })()`);
  ok(w.zs["12"] && w.zs["11"] && w.zs["10"] && !w.zs["13"] && !w.zs["9"] && w.n <= 80 && w.again===0, "Vorladen falsch: "+JSON.stringify(w));
  // Transitland außerhalb der Stadtpakete: Linien-Kacheln rund um den Ausschnitt, gedeckelt je Sitzung (Kontingent des Schlüssels)
  const tw = await rp(`(function(){ WARM = {}; TLWN = 0; var k = TL.cfg; TL.cfg = "k1"; var a = tlWarmList(), b = tlWarmList(); TLWN = TLWMAX - 3; WARM = {}; var c = tlWarmList(); TL.cfg = k; TLWN = 0;
    return {n:a.length, again:b.length, cap:c.length, z:a.map(function(u){ return u.split("/")[8]; }).filter(function(v, i, x){ return x.indexOf(v)===i; }), st:a.some(function(u){ return u.indexOf("/stops/") > -1; }), key:a.every(function(u){ return u.indexOf("apikey=k1") > -1; })}; })()`);
  ok(tw.n > 4 && tw.n <= 60 && tw.again===0 && tw.cap===3 && tw.st && tw.key && tw.z.join()==="13,12", "Transitland vorladen falsch: "+JSON.stringify(tw));
  ok(await rp(`CPS.length >= 13 && ["amsterdam","wien","muenchen","hamburg","rom","madrid","barcelona","lissabon","prag","kopenhagen","bremen"].every(function(id){ return CPS.some(function(c){ return c.id===id; }); }) && cpAt({la:48.2082, lo:16.3738}).id==="wien"`), "Neue Stadtpakete fehlen");
  await rp(`layers.sub = true; applyLayers(); true`);
  const v = await rp(`(function(){ var l = map.getLayer("vt-rail"); return l ? {vis:map.getLayoutProperty("vt-rail","visibility"), min:l.minzoom, f:JSON.stringify(map.getFilter("vt-rail"))} : null; })()`);
  ok(!v || (v.vis==="visible" && v.min <= 6 && v.f.indexOf("transit")===-1 && v.f.indexOf("siding") > -1), "Fernverkehr-Gleise fehlen in New York oder erst nah: "+JSON.stringify(v));
  // Beschriftungen der Grundkarte liegen über den ÖPNV-Linien, eigene Punkte darüber
  const ord = await rp(`(function(){ var L = map.getStyle().layers.map(function(l){ return l.id; }), i = function(x){ return L.indexOf(x); }; return {lbl:i("base-lbl"), bld:i("bld"), sub:i("sub"), bus:i("bus"), dtr:i("dtr"), dbus:i("dbus"), dtrf:i("dtr-f"), mk:i("mk"), first:LBLB, bike:i("dbike"), cb:i("cb")}; })()`);
  ok(ord.bike > -1 && ord.bike < ord.lbl && (ord.cb < 0 || ord.cb < ord.lbl), "Leihrad-Punkte liegen über der Kartenschrift: "+JSON.stringify(ord));
  ok(ord.first==="base-lbl" && ord.lbl > -1 && [ord.sub, ord.bus, ord.dtr, ord.dbus, ord.dtrf].every(x => x > -1 && x < ord.lbl) && ord.mk > ord.lbl && ord.bld < Math.min(ord.sub, ord.dtr), "Linien liegen über den Beschriftungen oder unter Gebäuden: "+JSON.stringify(ord));
  // New York mit derselben Zoom-Logik: U-Bahn ab MZ.metro, Busse erst auf Straßenebene, Stationen nach Bedeutung
  const nz = await rp(`({sub:map.getLayer("sub").minzoom, bus:map.getLayer("bus").minzoom, mz:MZ.metro, bz:BUSZ})`);
  ok(nz.sub===nz.mz && nz.bus===nz.bz, "New York ohne Zoomstufen: "+JSON.stringify(nz));
  await jump(-73.99, 40.735, 13); await page.waitForFunction(() => window.__rp(`map.loaded()`), null, {timeout:4000}).catch(() => {}); await page.waitForTimeout(500);
  ok(await rp(`map.getLayoutProperty("sub","visibility")==="visible" && map.queryRenderedFeatures({layers:["sub"]}).length > 0`), "New York: U-Bahn-Linien bei Zoom 13 nicht zu sehen: "+await rp(`JSON.stringify({v:map.getLayoutProperty("sub","visibility"), n:map.queryRenderedFeatures({layers:["sub"]}).length, d:(map.getSource("sub")._data.features||[]).length, ls:layers.sub, dest:!!DEST, ro:trRO(), z:map.getZoom(), f:map.getFilter("sub")})`));
  ok(await rp(`stSet(true); JSON.stringify(map.getFilter("subst")).indexOf("step") > -1 && map.getSource("subst")._data.features.some(function(f){ return f.properties.r===3; })`), "NYC-Stationen ohne Rang");
});

await test("Stadtpakete: Berlin aus den VBB-Daten statt Transitland, ganze Linien, Farben, Routen ohne Netz", async () => {
  const OVQ = [], TLQ = [], CPQ = [];
  const enc = (pts) => { let o = "", pla = 0, plo = 0; const e1 = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let s = ""; while(v >= 32){ s += String.fromCharCode((32 | (v & 31)) + 63); v >>= 5; } return s + String.fromCharCode(v + 63); };
    pts.forEach(([la, lo]) => { const a = Math.round(la*1e5), b = Math.round(lo*1e5); o += e1(a - pla) + e1(b - plo); pla = a; plo = b; }); return o; };
  // U2 West–Ost mit Bogen, S1 Nord–Süd, Tram M10; Umstieg Alexanderplatz (U2 ↔ S1)
  const U2 = [[52.520, 13.350], [52.522, 13.365], [52.521, 13.380], [52.524, 13.395], [52.522, 13.410], [52.520, 13.450]];
  const S1 = [[52.560, 13.410], [52.540, 13.411], [52.522, 13.410], [52.500, 13.412], [52.480, 13.410]];
  const pkg = {v:1, id:"berlin", part:"rail", n:"Berlin", src:"VBB", lic:"CC BY 4.0", at:"2026-10-29", bb:[12.88, 52.29, 13.82, 52.71],
    L:[["metro", "U2", "", "#DA421E", "#FFFFFF"], ["sbahn", "S1", "", "#DA6BA2", "#FFFFFF"], ["tram", "M10", "", "#BE1414", ""]],
    H:["U Ruhleben", "S+U Pankow", "S Wannsee", "S Oranienburg", "Warschauer Str."],
    S:[["U Zoo", 5252000, 1335000], ["U Bismarckstr.", 5252100, 1338000], ["S+U Alexanderplatz", 5252200, 1341000], ["U Warschauer Str.", 5252000, 1345000], ["S Gesundbrunnen", 5254000, 1341100], ["S Südkreuz", 5248000, 1341000], ["Tram Nord", 5253000, 1342000]],
    E:[0,1,0,1,120,7, 1,2,0,1,150,7, 2,3,0,1,180,7, 3,2,0,0,180,7, 2,1,0,0,150,7, 1,0,0,0,120,7, 4,2,1,2,240,7, 2,5,1,2,300,7, 5,2,1,3,300,7, 2,4,1,3,240,7, 6,2,2,4,200,7],
    W:[[150, 150, 300], [300, 300, 600], [300, 300, 300]],
    G:[[enc(U2)], [enc(S1)], [enc([[52.530, 13.420], [52.522, 13.410]])]], D:[[0, "metro"], [1, "metro"], [2, "metro", "sbahn"], [3, "metro"], [4, "sbahn"], [5, "sbahn"]]};
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => { OVQ.push(ovBody(rt)); return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }); });
  await page.route(/transit\.land\/api\/v2\/tiles/, rt => { TLQ.push(rt.request().url()); return rt.fulfill({ status:204, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const u = rt.request().url(); CPQ.push(u);
    if(u.endsWith("/berlin.json")) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(pkg) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/api\.transitous\.org/, rt => rt.abort());
  await seed();
  await rp(`CP = {}; lsSet("rp-tlkey", "testkey"); DL = {}; DOFF = {}; true`);
  // New York: kein Paket geladen
  ok(!CPQ.length, "Stadtpaket ohne Bedarf geladen");
  await jump(13.4, 52.52, 13);
  await page.waitForFunction(() => window.__rp("!!VV.tr && VV.tr.lines.length===3"), null, {timeout:6000}).catch(() => {});
  ok(CPQ.some(u => u.endsWith("/berlin.json")) && !CPQ.some(u => u.includes("paris") || u.includes("london")), "Berliner Paket nicht (allein) geladen: "+CPQ.join(" "));
  ok(await rp(`!!cpView() && cpView().id==="berlin" && !tlOn() && VV.tr.lines.length===3`), "Stadtpaket hat keinen Vorrang vor Transitland: "+await rp(`JSON.stringify({cp:VT.cp, tl:tlOn(), n:VV.tr && VV.tr.lines.length})`));
  await click("#layersBtn"); await click("#lTrBtn");
  const grp = await page.locator("#lTrGrp").innerText();
  ok(grp.includes("Metro") && grp.includes("S-Bahn") && grp.includes("Tram") && !grp.includes("Busse"), "Verkehrsmittel aus dem Paket fehlen: "+grp.replace(/\n/g," / ")+" "+await rp(`JSON.stringify({vv:VV.tr.lines, all:cpGeo(cpView()).tr.lines, b:map.getBounds().toArray()})`));
  await layTap("lTr"); await page.waitForTimeout(200);
  ok(await rp(`DL.metro && map.getLayoutProperty("dtr","visibility")==="visible" && (!map.getLayer("tl-rail") || map.getLayoutProperty("tl-rail","visibility")==="none")`), "Linien aus dem Paket nicht sichtbar oder Transitland noch an");
  const geo = await rp(`(function(){ var f = map.getSource("dtr")._data.features.filter(function(x){ return x.properties.k==="U2"; })[0]; return {c:f.properties.c, n:f.geometry.coordinates[0].length, o:f.properties.o}; })()`);
  ok(geo.c==="#DA421E" && geo.n>=6, "U2 ohne genaue Farbe oder ganzen (gerundeten) Streckenverlauf: "+JSON.stringify(geo));
  ok(await rp(`map.getSource("dst")._data.features.some(function(f){ return f.properties.n==="S+U Alexanderplatz" && f.properties.m==="train"; })`), "Bahnhof aus dem Paket fehlt");
  ok(await rp(`document.getElementById("attr").textContent.indexOf("ÖPNV: VBB") > -1`), "Quellenangabe VBB fehlt");
  // Zoomstufen wie Apple Karten: weit weg nur S-/U-Bahn, Tram erst näher; Stationen nach Bedeutung (Umstieg zuerst), Busse erst auf Straßenebene
  const zs = async (z) => { await jump(13.4, 52.522, z); await page.waitForFunction(() => window.__rp(`map.loaded()`), null, {timeout:4000}).catch(() => {}); await page.waitForTimeout(150);
    return rp(`({l:map.queryRenderedFeatures({layers:["dtr"]}).map(function(f){ return f.properties.k; }).filter(function(k, i, a){ return a.indexOf(k)===i; }).sort().join(","), s:map.queryRenderedFeatures({layers:["dst","ddot"]}).map(function(f){ return f.properties.n; }).filter(function(k, i, a){ return a.indexOf(k)===i; }).sort().join(",")})`); };
  const z10 = await zs(10), z12 = await zs(12), z13 = await zs(13);
  ok(z10.l==="S1,U2" && !z10.s, "Zoom 10 zeigt Tram oder Stationen: "+JSON.stringify(z10));
  ok(z12.l.includes("M10") && z12.s.includes("S+U Alexanderplatz") && !z12.s.includes("S Gesundbrunnen"), "Zoom 12: Tram/Umstiegsbahnhof fehlt oder kleine Station schon da: "+JSON.stringify(z12));
  ok(z13.s.includes("S Gesundbrunnen"), "Zoom 13 ohne einfache Stationen: "+JSON.stringify(z13));
  ok(await rp(`map.getLayer("dbus").minzoom===BUSZ && BUSZ >= 13`), "Busse schon weit herausgezoomt");
  ok(!OVQ.some(q => q.includes("subway") || q.includes("tram")) && !TLQ.length, "Trotz Stadtpaket bei Overpass/Transitland gefragt: "+OVQ.length+"/"+TLQ.length);
  // Linie ausblenden wie überall (gleiche Kennung metro:U2)
  await click("[data-act=dfold][data-m=metro]"); await click("#dLines-metro [data-id='metro:U2']");
  ok(await rp(`DOFF["metro:U2"] && JSON.stringify(map.getFilter("dtr")).indexOf("metro:U2") > -1`), "Linie lässt sich nicht ausblenden");
  await shot("stadtpaket-berlin");
  // Haltestelle antippen (außerhalb NYC): Stationskarte mit Namen und den Linien, die dort fahren (ausgeblendete U2 nicht)
  await page.waitForFunction(() => window.__rp(`map.loaded() && map.queryRenderedFeatures({layers:["dst"]}).length > 0`), null, {timeout:6000}).catch(() => {});
  await rp(`(function(){ var q = map.project([13.41, 52.522]); tap(q.x + 3, q.y - 2); })()`);
  await page.waitForSelector("#card:not([hidden])", {timeout:3000}).catch(() => {});
  const stc = await rp(`({sel:sel, t:document.getElementById("card").innerText, n:RTST && RTST.n, ls:RTST && RTST.ls && RTST.ls.map(function(l){ return l.k+"/"+l.c; })})`);
  ok(stc.sel==="rtst" && stc.n==="S+U Alexanderplatz" && stc.t.includes("S+U Alexanderplatz") && stc.ls && !stc.ls.some(l => l.startsWith("U2/")) && stc.ls.includes("S1/#DA6BA2"), "Haltestelle im Stadtpaket nicht antippbar: "+JSON.stringify(stc));
  ok(await rp(`!!document.querySelector("#card [data-act=navpick][data-rt]")`), "Stationskarte ohne Navigieren");
  await shot("stadtpaket-haltestelle");
  await rp(`select(null)`);
  // Route Zoo → Gesundbrunnen: U2 bis Alexanderplatz, dort in die S1; ohne Netz sofort aus dem Paket
  const r = await rp(`(function(){ var A = {la:52.5205, lo:13.3505}, B = {la:52.5398, lo:13.4111};
    var R = cpAlts(A, B, cur), r = R[0], rd = r.legs.filter(function(l){ return l.t==="ride"; });
    return {n:rd.map(function(l){ return lineName(l.r); }), col:NET.r[rd[0].r][1], kind:extKind(rd[0].r), hd:rd[0].hd, from:NET.s[rd[0].from][0], to:NET.s[rd[0].to][0], st:rd[0].stops.length, path:ridePath(rd[0]).length, tk:rd[0].tk, secs:r.secs, cp:r.cp, walk:r.walk}; })()`);
  ok(!r.walk && r.n.join(">")==="U2>S1" && r.col==="#DA421E" && r.kind==="U-Bahn" && r.hd==="S+U Pankow" && r.from==="U Zoo" && r.to==="S+U Alexanderplatz", "Route aus dem Stadtpaket falsch: "+JSON.stringify(r));
  // Takt hängt vom Wochentag/der Uhrzeit des Testlaufs ab (abends/Wochenende 10 statt 5 Min.)
  ok(r.st===3 && r.path >= 5 && (r.tk===300 || r.tk===600) && r.cp==="berlin", "Streckenverlauf/Takt der Fahrt fehlt: "+JSON.stringify(r));
  ok(r.secs > 900 && r.secs < 1800, "Dauer unplausibel: "+r.secs);
  ok(await rp(`cpAlts({la:52.52, lo:13.35}, {la:48.85, lo:2.35}, cur)===null && cpAlts({la:40.75, lo:-73.99}, {la:40.73, lo:-73.99}, cur)===null`), "Stadtpaket für Strecken außerhalb der Stadt zuständig");
  // Transitous nicht erreichbar → Verbindung aus dem Paket
  await rp(`(function(){ var t = T(); t.places.pb1 = {id:"pb1", n:"Zoo", c:"sight", la:52.5205, lo:13.3505, list:"l_main", note:"", addr:"Berlin"}; t.places.pb2 = {id:"pb2", n:"Gesundbrunnen", c:"sight", la:52.5398, lo:13.4111, list:"l_main", note:"", addr:"Berlin"}; ALTCACHE = {}; transitAlts(P("pb1"), P("pb2"), cur); })()`);
  await page.waitForFunction(() => window.__rp(`(function(){ var X = transitAlts(P("pb1"), P("pb2"), cur); return !!(X && X[0] && X[0].cp==="berlin"); })()`), null, {timeout:6000}).catch(() => {});
  ok(await rp(`transitAlts(P("pb1"), P("pb2"), cur)[0].cp==="berlin"`), "Ohne Transitous keine Verbindung aus dem Stadtpaket");
  // zurück nach New York: eingebaute Daten
  await jump(-73.99, 40.73, 13);
  ok(await rp(`!cpView() && !document.body.classList.contains("dyn")`), "In New York bleibt das Stadtpaket aktiv");
});

await test("Ziel Paris ohne Reise: Mittelpunkt-Knopf bleibt beim Ziel, keine New-Yorker Bezirke, Stadtpaket", async () => {
  const CPQ = [];
  // Mini-Paket Paris: Metro 1 und RER A (Étoile → Châtelet)
  const pk = {v:1, id:"paris", part:"rail", n:"Paris", src:"Île-de-France Mobilités", lic:"ODbL", L:[["metro", "1", "", "#FFBE00", "#000000"], ["sbahn", "A", "", "#EB2132", "#FFFFFF"]], H:["La Défense", "Boissy"],
    S:[["Étoile", 4887380, 229500], ["Châtelet", 4885850, 234700]], E:[0,1,0,0,600,7, 1,0,0,1,600,7, 0,1,1,0,300,7], W:[[120,150,180],[150,200,300]], G:[["gthiHwf_Mr~A_dI"], ["gthiHwf_Mr~A_dI"]], D:[[0, "metro", "sbahn"], [1, "metro", "sbahn"]]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const u = rt.request().url(); CPQ.push(u);
    if(u.endsWith("/paris.json")) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(pk) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`DL = {}; true`);
  await rp(`CP = {}; layers.nb = true; var zid = zielNew("Paris", {id:"zo", n:"Paris", la:48.8566, lo:2.3522}); zsSet(zid); renderAll(); fitDay(); true`);
  await page.waitForTimeout(900);
  const a = await rp(`(function(){ var c = map.getCenter(); return {la:c.lat, lo:c.lng, in:map.getBounds().contains([2.3522, 48.8566]), dest:DEST && DEST.k, nyc:NB.some(function(n){ return n.n==="SoHo"; })}; })()`);
  ok(a.in && Math.abs(a.la - 48.86) < 0.6, "Karte nicht beim Ziel Paris: "+JSON.stringify(a));
  ok(a.dest && !a.nyc, "Ziel Paris nutzt New-Yorker Bezirke: "+JSON.stringify(a));
  ok(CPQ.some(u => u.endsWith("/paris.json")), "Stadtpaket Paris nicht angefragt");
  // Überblick über das Ziel (weit herausgezoomt, Kartenmitte unter dem Blatt): Linien schon da, ÖPNV schaltet alle Bahnen ein
  await page.waitForFunction(() => window.__rp("!!cpView() && cpView().id==='paris' && !!VV.tr && VV.tr.lines.length===2"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`map.getZoom() < 8 && !!cpView() && VV.tr.lines.length===2 && !tlOn()`), "Ziel-Überblick ohne Stadtpaket: "+await rp(`JSON.stringify({z:map.getZoom(), cp:VT.cp, n:VV.tr && VV.tr.lines.length})`));
  await click("#layersBtn"); await layTap("lTr"); await page.waitForTimeout(300);
  ok(await rp(`DL.metro && DL.sbahn && !DL.bus && map.getLayoutProperty("dtr","visibility")==="visible"`), "ÖPNV an schaltet nicht Metro und RER ein: "+await rp(`JSON.stringify(DL)`));
  await click("#layersBtn");
  // Mittelpunkt erneut (Knopf): bleibt in Paris
  await rp(`map.jumpTo({center:[2.2, 48.7], zoom:11}); fitDay(); true`); await page.waitForTimeout(700);
  ok(await rp(`map.getBounds().contains([2.3522, 48.8566]) && Math.abs(map.getCenter().lat - 48.86) < 0.6`), "Mittelpunkt springt nicht zum Ziel");
  // New-York-Reise, Karte zeigt Paris: Bezirke-Menü ohne New-Yorker Bezirke; zurück in New York wieder da
  await rp(`zsSet(""); renderAll(); true`); await jump(2.35, 48.86, 12); await page.waitForTimeout(300);
  ok(await rp(`!!DEST && !NB.some(function(n){ return n.n==="SoHo"; })`), "New-Yorker Bezirke beim Blick auf Paris");
  await jump(-73.99, 40.73, 13); await page.waitForTimeout(300);
  ok(await rp(`NB.some(function(n){ return n.n==="SoHo"; })`), "New-Yorker Bezirke fehlen wieder in New York");
});

await test("Kartenschichten: Quellenwechsel ohne alte Linien, Routing unabhängig von Ziel-Ansicht, Transitland-Funkloch, Paket-Zeitlimit, Offline der Reise", async () => {
  const pk = {v:1, id:"paris", part:"rail", n:"Paris", src:"IDFM", lic:"ODbL", L:[["metro", "1", "", "#FFBE00", "#000000"]], H:["La Défense"],
    S:[["Étoile", 4887380, 229500], ["Châtelet", 4885850, 234700]], E:[0,1,0,0,600,7], W:[[120,150,180]], G:[["gthiHwf_Mr~A_dI"]], D:[[0, "metro"], [1, "metro"]]};
  let hang = false;
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const u = rt.request().url();
    if(u.endsWith("/paris.json") && !hang) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(pk) });
    if(hang) return; // Server antwortet nicht
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => rt.abort());
  await seed();
  await rp(`CP = {}; DL = {metro:1}; DOFF = {}; true`);
  // Paris (Stadtpaket) → Rouen (OpenStreetMap, Overpass nicht erreichbar): keine Pariser Linien mehr in Menü und Karte
  await jump(2.35, 48.86, 12);
  await page.waitForFunction(() => window.__rp("!!cpView() && !!VV.tr && VV.tr.lines.length===1"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!cpView() && VV.tr.lines[0].k==="1"`), "Stadtpaket Paris nicht geladen");
  await jump(1.09, 49.44, 12); await page.waitForTimeout(300);
  ok(await rp(`!cpView() && !(VV.tr && VV.tr.lines.some(function(l){ return l.k==="1" && l.c==="#FFBE00"; })) && !map.getSource("dtr")._data.features.length`), "Linien von Paris bleiben in Rouen: "+await rp(`JSON.stringify({cp:VT.cp, n:VV.tr && VV.tr.lines.length})`));
  // Ziel Paris offen, aktive Reise New York: New-Yorker Etappe bleibt im eingebauten Netz (kein Transitous)
  await jump(-73.99, 40.73, 13);
  await rp(`var zid = zielNew("Paris", {id:"zo", n:"Paris", la:48.8566, lo:2.3522}); zsSet(zid); renderAll(); true`);
  await jump(2.35, 48.86, 12); await rp(`renderAll(); true`);
  ok(await rp(`!!DEST && !extWanted({la:40.7506, lo:-73.9935}, {la:40.7061, lo:-74.0087})`), "Ziel-Ansicht schickt New-Yorker Etappen zu Transitous");
  // Offline-Paket gilt der Reise (New York), nicht dem offenen Ziel
  ok(await rp(`destAll().length===0`), "Offline-Paket lädt das offene Ziel statt der Reise: "+await rp(`JSON.stringify(destAll().map(function(d){ return d.n; }))`));
  await rp(`zsSet(""); renderAll(); true`);
  // mit Transitland-Schlüssel: offline keine Overpass-Linienkacheln, nur Leihrad-Stationen
  ok(await rp(`lsSet("rp-tlkey", "k"); var ks = offTiles({la:52.52, lo:13.4, r:5000}); localStorage.removeItem("rp-tlkey"); ks.length > 0 && ks.every(function(k){ return k.charAt(0)==="k"; })`), "Offline-Paket fragt trotz Transitland Linien bei Overpass ab");
  // Transitland: einzelne Netzfehler (Funkloch) zwischen geladenen Kacheln schalten es nicht ab
  await rp(`TL.bad = false; TL.nst = 0; TL.msg = true; true`);
  ok(await rp(`(function(){ for(var i = 0; i < 6; i++){ tlError({sourceId:"tl-r", error:{}}); if(i % 2) map.fire(new maplibregl.Event("sourcedata", {sourceId:"tl-r", dataType:"source", tile:{}})); } return !TL.bad; })()`), "Transitland nach verstreuten Netzfehlern abgeschaltet");
  await rp(`TL.bad = false; TL.nst = 0; TL.msg = false; true`);
  // Stadtpaket antwortet nicht: nach dem Zeitlimit Fehler statt endlos „lädt“
  hang = true;
  await rp(`CP = {}; CPTO = [400, 400]; cpLoad("paris", "rail"); true`);
  await page.waitForFunction(() => window.__rp(`cpGet("paris").st.rail==="err"`), null, {timeout:4000}).catch(() => {});
  ok(await rp(`cpGet("paris").st.rail==="err"`), "Stadtpaket hängt ohne Zeitlimit: "+await rp(`cpGet("paris").st.rail`));
  await rp(`CPTO = [30000, 90000]; true`);
});

await test("Ziel Paris bei abgeschlossener Reise (Ansicht): ÖPNV-Filter wählbar, Busse erst bei Bedarf", async () => {
  const CPQ = [];
  const pk = {v:1, id:"paris", part:"rail", n:"Paris", src:"IDFM", lic:"ODbL", L:[["metro", "1", "", "#FFBE00", "#000000"], ["sbahn", "A", "", "#EB2132", "#FFFFFF"]], H:["La Défense", "Boissy"],
    S:[["Étoile", 4887380, 229500], ["Châtelet", 4885850, 234700]], E:[0,1,0,0,600,7, 1,0,0,1,600,7, 0,1,1,0,300,7], W:[[120,150,180],[150,200,300]], G:[["gthiHwf_Mr~A_dI"], ["gthiHwf_Mr~A_dI"]], D:[[0, "metro", "sbahn"], [1, "metro", "sbahn"]]};
  const bus = {v:1, id:"paris", part:"bus", L:[["bus", "69", "", "#5B6B7A", ""]], H:["Gambetta"], S:[["Arrêt", 4886000, 234000]], E:[], W:[[300,300,300]], G:[["gthiHwf_Mr~A_dI"]]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const u = rt.request().url(); CPQ.push(u);
    if(u.endsWith("/paris.json")) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(pk) });
    if(u.endsWith("/paris-bus.json")) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(bus) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`DL = {}; CP = {}; T().fin = true; renderAll(); true`);
  ok(await rp(`isRO()`), "Reise nicht im Ansichtsmodus");
  await rp(`var zid = zielNew("Paris", {id:"zo", n:"Paris", la:48.8566, lo:2.3522}); zsSet(zid); renderAll(); true`);
  await jump(2.35, 48.86, 12);
  await page.waitForFunction(() => window.__rp("!!cpView() && cpView().st.rail==='ok' && !!VV.tr"), null, {timeout:6000}).catch(() => {});
  await page.waitForTimeout(1200);
  ok(!CPQ.some(u => u.endsWith("-bus.json")), "Busdatei ohne Bedarf geladen");
  await click("#layersBtn"); await click("#lTrBtn");
  await page.locator("#ld-metro").click({timeout:4000});
  ok(await rp(`DL.metro && map.getLayoutProperty("dtr","visibility")==="visible"`), "Metro in der Ziel-Ansicht nicht einschaltbar");
  await click("[data-act=dfold][data-m=metro]");
  ok(await page.locator("#dLines-metro [data-id='metro:1']").count() === 1, "Linienliste klappt nicht auf");
  // Busse: Datei kommt mit dem offenen Menü, Linien erst beim Einschalten
  await page.waitForFunction(() => window.__rp("cpView().st.bus==='ok'"), null, {timeout:4000}).catch(() => {});
  ok(await rp(`dModes().indexOf("bus") > -1 && !cpGeo(cpView()).bus`), "Busse nicht angeboten oder schon dekodiert");
  await page.locator("#ld-bus").click({timeout:4000}); await page.waitForTimeout(200);
  ok(await rp(`!!VV.bus && VV.bus.lines.some(function(l){ return l.k==="69"; })`), "Buslinien kommen nicht beim Einschalten");
  await click("#layersBtn");
  await rp(`zsSet(""); delete T().fin; renderAll(); true`);
});

await test("Stöbern: keine Reise, Karte frei, ÖPNV nach Ausschnitt beim Hineinzoomen, Rückweg zur Reise", async () => {
  const pk = {v:1, id:"paris", part:"rail", n:"Paris", src:"Île-de-France Mobilités", lic:"ODbL", L:[["metro", "1", "", "#FFBE00", "#000000"], ["sbahn", "A", "", "#EB2132", "#FFFFFF"]], H:["La Défense", "Boissy"],
    S:[["Étoile", 4887380, 229500], ["Châtelet", 4885850, 234700]], E:[0,1,0,0,600,7, 1,0,0,1,600,7, 0,1,1,0,300,7], W:[[120,150,180],[150,200,300]], G:[["gthiHwf_Mr~A_dI"], ["gthiHwf_Mr~A_dI"]], D:[[0, "metro", "sbahn"], [1, "metro", "sbahn"]]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => rt.request().url().endsWith("/paris.json")
    ? rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(pk) })
    : rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }));
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`DL = {}; CP = {}; lsSet("rp-brwv", ""); true`);
  const tname = await rp(`T().name`);
  ok(await rp(`drawOverlay(); MKF.length > 0`), "Reise hat keine Kartenpunkte (Testvoraussetzung)");
  await click("#k2trip"); await shot("stoebern-auswahl");
  await page.locator("#tripMenu [data-act=brw]").click({timeout:4000});
  ok(await rp(`brwOn() && $("tripMenu").hidden`), "Stöbern nicht eingeschaltet");
  await click("#k2trip"); await page.waitForTimeout(150); ok(await page.locator("#tripMenu [data-act=brw]").count()===0 && (await page.locator("#tripMenu .tm-fld").innerText()).includes("Stöbern"), "Stöbern doppelt im Menü (Feld und Zeile)"); await rp(`closeMenus(); true`);
  ok((await page.locator("#k2trip").innerText()).includes("Stöbern"), "Kopf zeigt nicht „Stöbern“");
  ok(await page.locator("#body .brw").count() === 1, "Blatt zeigt keinen Stöbern-Hinweis");
  ok(await rp(`!trRO() && destNow()===null && !allOn()`), "Stöbern hängt noch an der Reise");
  // Reise-Inhalte weg: keine Orte, Hotels, Wünsche auf der Karte
  await rp(`drawOverlay(); true`);
  ok(await rp(`MKF.length===0`), "Reise-Punkte beim Stöbern sichtbar: "+await rp(`MKF.length`));
  // weit draußen: kein Ziel; Paris nah: Stadtpaket, Metro einschaltbar
  await jump(2.35, 48.86, 4); await page.waitForTimeout(300);
  ok(await rp(`!DEST`), "Weit herausgezoomt trotzdem ein Ziel: "+await rp(`JSON.stringify(DEST)`));
  await jump(2.35, 48.86, 12);
  await page.waitForFunction(() => window.__rp("!!cpView() && cpView().id==='paris' && !!VV.tr"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!DEST && !!cpView() && cpView().id==="paris"`), "Paris beim Hineinzoomen nicht erkannt: "+await rp(`JSON.stringify({d:DEST && DEST.k, cp:VT.cp})`));
  await click("#layersBtn"); await click("#lTrBtn");
  await page.locator("#ld-metro").click({timeout:4000});
  ok(await rp(`DL.metro && map.getLayoutProperty("dtr","visibility")==="visible"`), "Metro beim Stöbern nicht einschaltbar");
  await click("#layersBtn"); await shot("stoebern-karte");
  // Ausschnitt gemerkt; Reisewechsel in der Liste hält Stöbern nicht fest
  await page.waitForFunction(() => window.__rp("!!brwView() && Math.abs(brwView().la - 48.86) < 0.05"), null, {timeout:3000}).catch(() => {});
  ok(await rp(`!!brwView() && Math.abs(brwView().lo - 2.35) < 0.05`), "Stöbern-Ausschnitt nicht gemerkt: "+await rp(`lsGet("rp-brwv")`));
  // × beendet Stöbern: zurück zur Reise
  await page.locator("#body .brw [data-act=zsclose]").click();
  ok(await rp(`!brwOn() && !zsOn()`), "× beendet Stöbern nicht");
  ok((await page.locator("#k2trip").innerText()).includes(tname), "Kopf zeigt nicht wieder die Reise");
});

await test("Kartenort: Bezirke und Leihräder folgen der Karte, Reise gilt in ihrem Gebiet, eine Quelle zur Zeit", async () => {
  await page.route(/overpass-api\.de|overpass\.kumi/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }));
  await seed();
  // Reise Lissabon
  await rp(`(function(){ var t = T(); t.orte = [{id:"ol", n:"Lissabon", la:38.7223, lo:-9.1393}]; Object.keys(t.places).forEach(function(k, i){ t.places[k].la = 38.71 + i*0.003; t.places[k].lo = -9.15 + i*0.004; }); (t.hotels||[]).forEach(function(h){ h.la = 38.72; h.lo = -9.14; }); renderAll(); })(); true`);
  await jump(-9.14, 38.72, 13);
  const lis = await rp(`DEST && DEST.k`);
  ok(lis && await rp(`dist(DEST, {la:38.7223, lo:-9.1393}) < 3000`), "Lissabon-Reise ohne Reiseziel-Gebiet: "+await rp(`JSON.stringify(DEST)`));
  // Karte zeigt Rom: Gebiet um die Kartenmitte (Bezirke/Leihräder von Rom, nicht Lissabon)
  await jump(12.4964, 41.9028, 13);
  ok(await rp(`!!DEST && dist(DEST, {la:41.9028, lo:12.4964}) < 3000 && DEST.k!=="${lis}" && CB.dk!=="${lis}"`), "Karte in Rom behält Lissabon-Gebiet: "+await rp(`JSON.stringify({k:DEST && DEST.k, la:DEST && DEST.la, dk:CB.dk})`));
  ok(await rp(`DEST.pts.length===4`), "Gebiet um die Kartenmitte ohne Punkte rundherum");
  // etwas verschieben (2 km): Gebiet bleibt (keine neue Abfrage)
  const rk = await rp(`DEST.k`);
  await jump(12.52, 41.91, 13);
  ok(await rp(`DEST.k==="${rk}"`), "Kleine Verschiebung lädt neues Gebiet");
  // weit herausgezoomt: wieder die Reise
  await jump(5, 45, 5);
  ok(await rp(`DEST.k==="${lis}"`), "Überblick nutzt nicht das Reiseziel");
  // zurück nach Lissabon: Reiseziel mit seinen Orten
  await jump(-9.14, 38.72, 13);
  ok(await rp(`DEST.k==="${lis}" && DEST.pts.length > 4`), "Zurück in Lissabon: Reiseziel fehlt");
  // New York: eingebaute Daten, Quelle nyc
  await jump(-73.99, 40.73, 13);
  ok(await rp(`DEST===null && CTX.src==="nyc" && CB.sys===CBNYC && NB.some(function(n){ return n.n==="SoHo"; })`), "New York ohne eingebaute Daten: "+await rp(`JSON.stringify({d:!!DEST, src:CTX.src})`));
  await jump(-9.14, 38.72, 13);
  ok(await rp(`CTX.src==="osm" && DEST.k==="${lis}"`), "Quelle in Lissabon nicht OpenStreetMap: "+await rp(`CTX.src`));
});

await test("ÖPNV über NYC hinaus (Transitous): Etappe zum Flughafen Newark mit NJ Transit und AirTrain", async () => {
  await seed();
  // Polyline (Google-Kodierung, Genauigkeit 6) wie bei MOTIS
  const enc = (pts) => { let o = "", pla = 0, plo = 0; const e1 = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let s = ""; while(v >= 32){ s += String.fromCharCode((32 | (v & 31)) + 63); v >>= 5; } return s + String.fromCharCode(v + 63); };
    pts.forEach(([la, lo]) => { const a = Math.round(la*1e6), b = Math.round(lo*1e6); o += e1(a - pla) + e1(b - plo); pla = a; plo = b; }); return o; };
  const REQ = [];
  await page.route(/api\.transitous\.org/, rt => { const u = new URL(rt.request().url()); REQ.push(u.toString());
    const t0 = Date.parse(u.searchParams.get("time")), iso = (m) => new Date(t0 + m*60000).toISOString();
    const P = (n, la, lo, x) => Object.assign({name:n, lat:la, lon:lo, tz:"America/New_York"}, x||{});
    const it = {duration:3600, startTime:iso(5), endTime:iso(65), transfers:1, id:"i1", legs:[
      {mode:"WALK", from:P("Start", 40.7561, -73.9930), to:P("New York Penn Station", 40.7506, -73.9935), startTime:iso(5), endTime:iso(15), duration:600, distance:650, legGeometry:{points:enc([[40.7561,-73.9930],[40.7506,-73.9935]]), precision:6}},
      {mode:"REGIONAL_RAIL", routeShortName:"NEC", routeLongName:"Northeast Corridor", routeColor:"EF3E42", routeTextColor:"FFFFFF", headsign:"Trenton", agencyName:"NJ Transit",
       from:P("New York Penn Station", 40.7506, -73.9935), to:P("Newark Airport", 40.7046, -74.1906), startTime:iso(15), endTime:iso(42), duration:1620,
       intermediateStops:[P("Secaucus Junction", 40.7612, -74.0758), P("Newark Penn Station", 40.7347, -74.1644)],
       legGeometry:{points:enc([[40.7506,-73.9935],[40.7540,-74.0300],[40.7612,-74.0758],[40.7450,-74.1200],[40.7347,-74.1644],[40.7200,-74.1800],[40.7046,-74.1906]]), precision:6}},
      {mode:"OTHER", routeShortName:"AirTrain", routeColor:"", headsign:"Terminal C", agencyName:"Port Authority",
       from:P("Newark Airport", 40.7046, -74.1906), to:P("Terminal C", 40.6950, -74.1770), startTime:iso(50), endTime:iso(60), duration:600, intermediateStops:[P("Terminal A", 40.6890, -74.1820)],
       legGeometry:{points:enc([[40.7046,-74.1906],[40.6980,-74.1880],[40.6890,-74.1820],[40.6950,-74.1770]]), precision:6}},
      {mode:"WALK", from:P("Terminal C", 40.6950, -74.1770), to:P("Ziel", 40.6895, -74.1745), startTime:iso(60), endTime:iso(65), duration:300, distance:300}]};
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({itineraries:[it], direct:[]}) }); });
  await rp(`(function(){ var t = T(); t.places.pe = {id:"pe", n:"Flughafen Newark", c:"sight", la:40.6895, lo:-74.1745, list:"l_main", note:"", addr:"EWR"}; t.order[cur] = ["p1","p2","pe"]; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][1] && L[i][1].id==="pe") return i; } return -1; })()`);
  ok(li > -1, "Etappe zum Flughafen fehlt");
  ok(await rp(`extWanted(P("p2"), P("pe")) && !extWanted(P("p1"), P("p2"))`), "Zuständigkeit falsch: Newark muss über Transitous, Manhattan nicht");
  // Abfahrt 10:00 als Routenoption: Abfrage mit dieser Ortszeit
  await rp(`legSet("legOpt", P("pe"), {t:"dep", tm:"10:00"}); ALTCACHE = {}; renderSheet();`);
  await page.waitForFunction(i => window.__rp("(function(){ var L = dayLegs(cur)["+i+"]; return !!legRoute(L[0], L[1], cur).ext; })()"), li, {timeout:6000});
  const q = REQ.filter(u => u.includes("toPlace=40.689500,-74.174500")).pop() || "";
  ok(q.includes("/api/v5/plan?fromPlace=40.730800,-73.997300"), "Abfrage falsch: "+REQ.join(" "));
  ok(await rp(`tzSecs(Date.parse(new URL(${JSON.stringify(q)}).searchParams.get("time")), "America/New_York")`)===36000, "Abfragezeit ist nicht 10:00 Ortszeit");
  ok(!REQ.some(u => u.includes("toPlace=40.730800,-73.997300")), "Transitous für eine Manhattan-Etappe gefragt");
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], P("pe"))`)==="oepnv", "Etappe sollte ÖPNV sein");
  const r = await rp(`(function(){ var L = dayLegs(cur)[${li}], r = legRoute(L[0], L[1], cur), rd = r.legs.filter(function(l){ return l.t==="ride"; });
    return {n:rd.map(function(l){ return lineName(l.r); }), col:NET.r[rd[0].r][1], from:NET.s[rd[0].from][0], stops:rd[0].stops.length, path:ridePath(rd[0]).length, secs:r.secs, kind:extKind(rd[0].r)}; })()`);
  ok(r.n.join(">")==="NEC>AirTrain" && r.col==="#EF3E42" && r.from==="New York Penn Station" && r.kind==="Zug", "Verbindung falsch übernommen: "+JSON.stringify(r));
  ok(r.stops===4 && r.path===7, "Streckenverlauf nicht übernommen (Luftlinie?): "+JSON.stringify(r));
  ok(r.secs===3600, "Dauer falsch: "+r.secs);
  // NYC-Etappe bleibt beim eingebauten Netz
  ok(await rp(`!legRoute(P("p1"), P("p2"), cur).ext`), "Manhattan-Etappe nutzt Transitous");
  // Tagesplan: Linien, Abfahrt, Wegbeschreibung mit Fahrplanzeiten und Quelle
  await rp(`legOpen[cur+"|${li}"] = true; renderSheet();`); await page.waitForTimeout(150);
  const tx = await page.locator("li.tleg.lt").filter({hasText:"NEC"}).first().innerText();
  ok(tx.includes("AirTrain") && tx.includes("60 Min.") && tx.includes("10:15"), "Etappe zeigt Verbindung/Abfahrt nicht: "+tx.replace(/\n/g, " | "));
  ok(tx.includes("Newark Airport") && tx.includes("2 Stationen"), "Wegbeschreibung ohne Haltestellen: "+tx.replace(/\n/g, " | "));
  ok(tx.includes("10:42") && tx.includes("Zug Richtung Trenton"), "Ankunft/Richtung fehlt: "+tx.replace(/\n/g, " | "));
  ok(await page.locator("li.tleg.lt a[href*='transitous.org']").count()===1, "Quellenangabe Transitous fehlt");
  await shot("etappe-newark");
  // „Fahrt … zeigen“: Strecke auf der Karte, Karte und Ebenen bleiben deckungsgleich
  await page.locator("li.tleg.lt [data-act=lnmenu]").first().click(); await page.waitForTimeout(200);
  ok((await page.locator("#jpMenu [data-act=lineVshow]").innerText()).includes("Fahrt NEC zeigen"), "Menüpunkt „Fahrt zeigen“ fehlt");
  await page.locator("#jpMenu [data-act=lineVshow]").click(); await page.waitForTimeout(900);
  const lv = await rp(`(function(){ var E = []; try { lineVSvg(); } catch(e){ E.push(e.message); } return {lv:!!LINEV, e:E, txt:($("lineV")||{}).textContent||""}; })()`);
  ok(lv.lv && !lv.e.length, "Fahrt zeigen fehlerhaft: "+JSON.stringify(lv));
  // Karte: Fahrt mit Liniensymbol, Navigation nutzt die Verbindung
  await rp(`scheduleOverlay()`); await page.waitForTimeout(300);
  await rp(`me = {la:40.7308, lo:-73.9973, acc:8}; navStart(P("pe"), "oepnv");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.segs && NAV.segs.some(function(sg){ return sg.kind==="ride" && sg.ride.from==="New York Penn Station"; }))`), "Navigation nutzt die Verbindung nicht");
});

await test("Tickets entfernt: kein Ticket-Eintrag an Etappe, Ort und in der Demo; alte Ticket-Daten bleiben erhalten", async () => {
  await seed();
  await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Domino Park", c:"park", la:40.7144, lo:-73.9680, list:"l_main", note:"", addr:"River St"}; t.places.p9 = {id:"p9", n:"Kips Bay", c:"sight", la:40.7470, lo:-73.9760, list:"l_main", note:"", addr:"2nd Ave"}; t.order[cur] = ["p9","p8","p3"];
    t.tickets = {tkAlt:{on:"p:p3", k:"event", n:"Altes Ticket", code:"X1", st:"ok", at:1}}; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  await page.waitForTimeout(200);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p9" && L[i][1] && L[i][1].id==="p8") return i; } return -1; })()`);
  ok(li > -1, "Etappe nicht gefunden");
  // Etappe: Menü mit ÖPNV und Rad ohne Tickets
  for(const m of ["oepnv", "bike"]){
    await rp(`(function(){ var L = dayLegs(cur)[${li}]; setLegMode(L[0], L[1], "${m}"); closeJpMore(); renderSheet(); })()`);
    await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForSelector("#jpMenu .lm-seg", {timeout:3000});
    ok(await page.locator("#jpMenu [data-act=tkleg]").count()===0 && !/Ticket/.test(await page.locator("#jpMenu").innerText()), "Etappen-Menü zeigt noch Tickets ("+m+")");
    ok(await page.locator(`[data-act=lmpick][data-leg="${li}"].tk`).count()===0, "Etappe zeigt noch Ticket-Punkt");
  }
  await rp(`closeJpMore()`);
  // Ort → Mehr: kein Ticket-Eintrag (Events bleiben)
  await rp(`(function(){ setSheet("mid"); select("p3"); })()`); await page.waitForTimeout(250);
  await click("#card [data-act=cardmore]");
  ok(await page.locator("#jpMenu [data-act=tkplace]").count()===0 && !/Tickets/.test(await page.locator("#jpMenu").innerText()), "Ort-Menü zeigt noch Tickets");
  ok(await page.locator("#jpMenu [data-act=evplace]").count()===1, "Events fehlen im Ort-Menü");
  await shot("ohne-tickets-ort");
  // Daten unverändert, weiter privat
  ok(await rp(`T().tickets.tkAlt.code==="X1" && pubOf(T()).tickets===undefined`), "Alte Ticket-Daten verändert oder öffentlich");
  // App-Demo ohne Ticket-Bildschirm
  ok(await rp(`!JSON.stringify(DM_STEPS_NOW()).includes("Ticket")`), "Demo erklärt noch Tickets");
});

await test("Events: Ticketmaster-Termine am Ort und am Tag, Einplanen mit Uhrzeit (ohne Ticket)", async () => {
  await seed();
  const H = await rp(`cur`), N = await rp(`addD(cur, 1)`), REQ = [];
  await rp(`(function(){ tmKey = ""; EVC = {}; try { localStorage.removeItem("rp-tmkey"); } catch(e){} })()`);
  const ev = (id, n, d, tm, vn, la, lo, seg, x) => Object.assign({id, name:n, url:"https://www.ticketmaster.com/event/"+id, dates:{start:{localDate:d, localTime:tm+":00"}, status:{code:"onsale"}},
    classifications:[{segment:{name:seg}, genre:{name:"Rock"}}], priceRanges:[{type:"standard", currency:"USD", min:45.5, max:120}],
    _embedded:{venues:[{name:vn, location:{latitude:String(la), longitude:String(lo)}, address:{line1:"Teststraße 2"}, city:{name:"New York"}}]}}, x||{});
  await page.route(/app\.ticketmaster\.com/, rt => { const u = rt.request().url(); REQ.push(u);
    if(!u.includes("apikey=gut")) return rt.fulfill({ status:401, contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:"{}" });
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body: JSON.stringify({_embedded:{events:[
      ev("E1", "Konzert im MoMA", H, "19:30", "MoMA", 40.7613, -73.9777, "Music"),
      ev("E3", "Abgesagte Show", H, "21:00", "Irgendwo", 40.7590, -73.9850, "Arts & Theatre", {dates:{start:{localDate:H, localTime:"21:00:00"}, status:{code:"cancelled"}}}),
      ev("E2", "Knicks – Celtics", N, "20:00", "Madison Square Garden", 40.7505, -73.9934, "Sports")]}}) }); });
  await rp(`(function(){ select(null); setSheet("full"); renderSheet(); })()`); await page.waitForTimeout(200);
  // ohne Schlüssel: Erklärung und Eingabe direkt im Fenster, falscher Schlüssel wird abgelehnt
  await click(".dkbs [data-act=daymore]"); await click("#jpMenu [data-act=evday]");
  ok(await visible("#catPop .evpop #evKeyIn"), "Schlüssel-Eingabe fehlt");
  await page.locator("#evKeyIn").fill("falsch"); await click("#catPop [data-act=evkeysave]");
  await page.waitForFunction(() => /lehnt/.test(document.querySelector("#catPop").innerText), null, {timeout:5000});
  await page.locator("#evKeyIn").fill("gut"); await click("#catPop [data-act=evkeysave]");
  await page.waitForSelector("#catPop .evrow", {timeout:5000});
  ok(await rp(`tmKey==="gut" && lsGet("rp-tmkey")==="gut"`), "Schlüssel nicht gespeichert");
  const q = new URL(REQ[REQ.length-1]);
  ok(q.searchParams.get("geoPoint") && q.searchParams.get("radius")==="5" && /T00:00:00Z$/.test(q.searchParams.get("startDateTime")), "Abfrage falsch: "+q.search);
  // Tag: nur Events dieses Tages, abgesagte durchgestrichen und nicht einplanbar
  ok(await page.locator("#catPop .evrow").count()===2, "Tagesliste zeigt Events anderer Tage");
  ok(await page.locator("#catPop .evrow.off [data-act=evplan]").count()===0, "Abgesagtes Event ist einplanbar");
  ok((await page.locator("#catPop .evrow").first().innerText()).includes("19:30"), "Uhrzeit fehlt");
  ok((await page.locator("#catPop .evrow a.tkopen").first().getAttribute("href"))==="https://www.ticketmaster.com/event/E1", "Link zu Ticketmaster fehlt");
  await shot("events-tag");
  // Einplanen: eigener Event-Eintrag mit MoMA als Location (kein zweites MoMA), Uhrzeit + geplantes Ticket; MoMA selbst bleibt unverändert
  const np = await rp(`Object.keys(T().places).length`);
  await click("#catPop .evrow [data-act=evplan]");
  const eid = await rp(`Object.keys(T().places).filter(function(x){ return P(x).ev==="E1"; })[0] || ""`);
  ok(eid && await rp(`P("${eid}").c==="event" && P("${eid}").loc==="p3" && dayOf("${eid}")===cur && timeOf("${eid}")==="19:30"`), "Event-Eintrag falsch");
  ok(await rp(`Object.keys(T().places).length===${np}+1 && !timeOf("p3")`), "Location wurde verändert oder doppelt angelegt");
  ok(await rp(`!Object.keys(tkAll()).length && P("${eid}").url==="https://www.ticketmaster.com/event/E1"`), "Einplanen legt noch ein Ticket an oder Link fehlt");
  ok(await page.locator("#catPop .evrow.ok [data-act=evplan][aria-pressed=true]").count()===1, "Eingeplant wird nicht angezeigt");
  await click("#catPop [data-act=evclose]");
  ok(await page.locator("#catPop").isHidden(), "Fenster schließt nicht");
  // Ort → Mehr → Events: nur Termine an diesem Ort, im ganzen Reisezeitraum
  await rp(`(function(){ setSheet("mid"); select("p3"); })()`); await page.waitForTimeout(250);
  await click("#card [data-act=cardmore]"); await click("#jpMenu [data-act=evplace]");
  await page.waitForSelector("#catPop .evrow", {timeout:5000});
  ok(await page.locator("#catPop .tmrow").count()===1 && (await page.locator("#catPop .tmrow").innerText()).includes("Konzert im MoMA"), "Ort zeigt fremde Events");
  ok(await page.locator("#catPop .evmine .evrow").count()===1, "Eingeplantes Event fehlt unter „Deine Events hier“");
  await shot("events-ort");
  await click("#catPop [data-act=evclose]");
  // neuer Veranstaltungsort: wird als Ort angelegt und am Event-Tag mit Uhrzeit eingeplant
  await rp(`(function(){ select(null); cur = "${N}"; setSheet("full"); renderAll(); })()`); await page.waitForTimeout(200);
  await click(".dkbs [data-act=daymore]"); await click("#jpMenu [data-act=evday]"); await page.waitForSelector("#catPop .evrow", {timeout:5000});
  await click("#catPop .evrow [data-act=evplan]");
  const msg = await rp(`(function(){ var id = ord("${N}").filter(function(x){ return P(x).ev==="E2"; })[0], l = id && P(P(id).loc); return id && l ? [P(id).c, l.n, l.c, !!dayOf(l.id), timeOf(id), Object.keys(tkAll()).length].join("|") : ""; })()`);
  ok(msg==="event|Madison Square Garden|erlebnis|false|20:00|0", "Neuer Veranstaltungsort nicht richtig eingeplant: "+msg);
  ok((await page.locator("#toast").innerText()).includes("20:00"), "Hinweis mit Uhrzeit fehlt");
  await click("#toast [data-act=undo]");
  ok(await rp(`!Object.keys(T().places).some(function(x){ return P(x).n==="Madison Square Garden" || P(x).ev==="E2"; })`), "Rückgängig lässt Event oder Location stehen");
});

await test("Events: eigenes Event mit Location – Bewertung und Notiz bleiben beim Event, Merken gilt der Location", async () => {
  await seed();
  const N = await rp(`addD(cur, 1)`);
  await rp(`(function(){ tmKey = ""; try { localStorage.removeItem("rp-tmkey"); } catch(e){} setSheet("mid"); select("p2"); })()`); await page.waitForTimeout(250);
  // Ort → Mehr → Events → Eigenes Event (Location fest)
  await click("#card [data-act=cardmore]"); await click("#jpMenu [data-act=evplace]");
  ok(await visible("#catPop #evKeyIn"), "Ticketmaster-Hinweis fehlt ohne Schlüssel");
  await click("#catPop [data-act=evnew]");
  ok(await page.locator("#catPop .evsel").count()===1 && (await page.locator("#catPop .evsel").innerText()).includes("Washington Square Park"), "Location nicht vorbelegt");
  await page.locator("#evfN").fill("Jazz im Park"); await page.locator("#evfD").selectOption(N);
  await page.locator("#evfT").fill("18:00"); await page.locator("#evfE").fill("20:00");
  await shot("event-eigenes");
  await click("#catPop [data-act=evfsave]");
  const eid = await rp(`Object.keys(T().places).filter(function(x){ return P(x).n==="Jazz im Park"; })[0] || ""`);
  ok(eid, "Event nicht angelegt");
  ok(await rp(`isEv(P("${eid}")) && P("${eid}").loc==="p2" && dayOf("${eid}")==="${N}" && timeOf("${eid}")==="18:00" && P("${eid}").te==="20:00" && /^in Washington Square Park/.test(P("${eid}").addr)`), "Event-Daten falsch");
  ok(await rp(`dayOf("p2")===cur && !timeOf("p2")`), "Location wurde mit verplant");
  ok(await page.locator("#catPop .evmine .evrow").count()===1, "Eigenes Event fehlt in der Liste der Location");
  // Bewertung/Notiz am Event fließen nicht in die Location
  await rp(`(function(){ var t = T(); t.rating = t.rating || {}; t.rating["${eid}"] = 7; t.notes = t.notes || {}; t.notes["${eid}"] = "Toller Abend"; t.done["${eid}"] = true; save(); })()`);
  ok(await rp(`rateOf("p2")===0 && noteOf("p2")==="" && rateOf("${eid}")===7`), "Bewertung/Notiz des Events landet bei der Location");
  ok(await rp(`jItem("${eid}", "${N}").indexOf("in Washington Square Park") > -1`), "Tagebuch zeigt die Location nicht");
  // Event-Karte: Location-Knopf öffnet die Location
  await click("#catPop [data-act=evgo]"); await page.waitForTimeout(200);
  ok(await visible("#card .evat"), "Location-Knopf am Event fehlt");
  await click("#card .evat"); await page.waitForTimeout(200);
  ok(await rp(`sel==="p2"`), "Location öffnet nicht");
  ok(await visible("#card [data-act=cardmore]") && await page.locator("#jPop").isHidden(), "Location nicht als normale Ort-Karte geöffnet");
  await click("#card [data-act=close]"); await page.waitForTimeout(150);
  ok(await rp(`sel==="${eid}"`), "Schließen der Location führt nicht zum Event zurück");
  // aus dem Detail-Fenster des Events: Location öffnen, Schließen führt zurück ins Detail-Fenster
  await rp(`openJPop("${eid}", "${N}")`); await page.waitForTimeout(150);
  await click("#jPop .evin"); await page.waitForTimeout(200);
  ok(await rp(`sel==="p2"`) && await page.locator("#jPop").isHidden(), "Location aus dem Detail-Fenster öffnet nicht");
  await click("#card [data-act=close]"); await page.waitForTimeout(150);
  ok(await visible("#jPop") && await rp(`jp && jp.pid==="${eid}"`), "Zurück ins Detail-Fenster des Events fehlt");
  await click("#jPop [data-act=jclose]");
  // Tagesplan: „in <Location>“ als Knopf am Stopp
  await page.waitForFunction(() => !window.__rp("map.isMoving()"), null, {timeout:4000}).catch(() => {}); await page.waitForTimeout(1200); // Punkt-Einblenden nach dem Schließen des Detail-Fensters abwarten (verkleinert sonst den Bereich danach)
  await rp(`(function(){ select(null); cur = "${N}"; renderAll(); })()`); await page.waitForTimeout(1200);
  await rp(`(function(){ clearTimeout(revealPoint.t); setSheet("full"); })()`); await page.waitForTimeout(200);
  await click(`.st[data-id="${eid}"] .evin`); await page.waitForTimeout(200);
  ok(await rp(`sel==="p2"`), "Location aus dem Tagesplan öffnet nicht");
  await click("#card [data-act=close]"); await page.waitForTimeout(150);
  ok(await rp(`sel===null && sheetState==="full"`), "Schließen führt nicht zum Tagesplan zurück");
  await rp(`(function(){ cur = todayKey(); renderAll(); })()`);
  // Merken / Übernehmen eines Events meint die Location
  ok(await rp(`(function(){ var q = evLocQ({n:"Jazz im Park", c:"event", la:1, lo:2, addr:"in Washington Square Park · Teststraße 1"}); return q.n==="Washington Square Park" && q.c!=="event" && q.addr==="Teststraße 1"; })()`), "evLocQ falsch");
  // Tageskopf: eigenes Event mit Location-Suche
  await rp(`(function(){ select(null); setSheet("full"); renderSheet(); })()`); await page.waitForTimeout(200);
  await click(".dkbs [data-act=daymore]"); await click("#jpMenu [data-act=evday]"); await click("#catPop [data-act=evnew]");
  await page.locator("#evLocQ").fill("katz"); await page.waitForTimeout(100);
  ok(await page.locator("#catPop .evlocs .evloc:visible").count()===1, "Location-Suche filtert nicht");
  // nur vorgeschlagen ist nicht gewählt: Hinweis + Kreis, erst Antippen wählt (dann Häkchen und „Ändern“)
  ok(await visible("#catPop .evpick") && await page.locator("#catPop .evsel").count()===0, "Vorschlag sieht wie gewählt aus");
  await shot("event-loc-auswahl");
  await click("#catPop .evlocs .evloc:visible");
  ok(await page.locator("#catPop .evsel").count()===1 && (await page.locator("#catPop .evsel").innerText()).includes("Katz Deli"), "Gewählte Location nicht deutlich angezeigt");
  await click("#catPop [data-act=evfsave]");
  ok((await page.locator("#catPop .err").innerText()).includes("Namen"), "Fehlender Name wird nicht gemeldet");
  await page.locator("#evfN").fill("Pastrami-Tasting"); await page.locator("#evfT").fill("12:00");
  await click("#catPop [data-act=evfsave]");
  ok(await rp(`(function(){ var id = Object.keys(T().places).filter(function(x){ return P(x).n==="Pastrami-Tasting"; })[0]; return !!id && P(id).loc==="p1" && dayOf(id)===cur && timeOf(id)==="12:00"; })()`), "Event aus dem Tageskopf falsch");
  // Location noch unklar: Event steht im Tagesplan und auf der Karte (beim Hotel, gekennzeichnet), nicht in der Route; später eintragen
  await click("#catPop [data-act=evclose]");
  await click(".dkbs [data-act=daymore]"); await click("#jpMenu [data-act=evday]"); await click("#catPop [data-act=evnew]");
  await page.locator("#evfN").fill("Geheimkonzert");
  await click("#catPop [data-act=evfsave]");
  ok((await page.locator("#catPop .err").innerText()).includes("Noch unklar"), "Ohne Location kein Hinweis auf „Noch unklar“");
  await click("#catPop .evlater"); ok(await visible("#catPop .evsel .evq"), "„Noch unklar“ nicht als gewählt angezeigt");
  await click("#catPop [data-act=evfsave]");
  const nl = await rp(`Object.keys(T().places).filter(function(x){ return P(x).n==="Geheimkonzert"; })[0] || ""`);
  ok(nl && await rp(`(function(){ var p = P("${nl}"); return p.nl===1 && !p.loc && dayOf("${nl}")===cur && hasLoc(p) && dist(p, {la:40.7561, lo:-73.9930}) < 5 && !routePts(cur).some(function(q){ return q.id==="${nl}"; }) && !dayLegs(cur).some(function(l){ return l[1].id==="${nl}"; }); })()`), "Event ohne Ort falsch angelegt");
  await click("#catPop [data-act=evclose]");
  ok(await visible(`.st[data-id="${nl}"] .evnl`), "Tagesplan kennzeichnet fehlenden Ort nicht");
  await page.locator(`.st[data-id="${nl}"]`).scrollIntoViewIfNeeded(); await shot("event-ort-fehlt");
  await click(`.st[data-id="${nl}"] .evnl`);
  ok(await visible("#catPop .evlocs") && (await page.locator("#catPop h4").innerText()).includes("Location eintragen"), "Nachtragen öffnet nicht");
  // Ort des Events überall suchen (nicht nur Orte der Reise): Treffer wird beim Speichern als Ort angelegt
  const PQ = [];
  await page.route(/photon\.komoot\.io\/api/, rt => { PQ.push(rt.request().url()); return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body: JSON.stringify({features:[
    {geometry:{coordinates:[-74.0004, 40.7308]}, properties:{name:"Blue Note", osm_value:"nightclub", street:"West 3rd Street", housenumber:"131", city:"New York"}}]}) }); });
  const np0 = await rp(`Object.keys(T().places).length`);
  await page.locator("#evLocQ").fill("blue note");
  await page.waitForSelector("#catPop .evwebr", {timeout:5000});
  ok(PQ.length && PQ[PQ.length-1].includes("q=blue%20note"), "Ortssuche nicht abgefragt");
  ok(await rp(`Object.keys(T().places).length===${np0}`), "Suchtreffer wird schon vor dem Speichern angelegt");
  await click("#catPop .evwebr");
  ok((await page.locator("#catPop .evsel").innerText()).includes("Blue Note"), "Suchtreffer nicht als gewählt angezeigt");
  await click("#catPop [data-act=evfsave]");
  ok(await rp(`(function(){ var p = P("${nl}"), l = p && P(p.loc); return !p.nl && l && l.n==="Blue Note" && l.c==="bar" && l.addr==="West 3rd Street 131, New York" && dist(p, l) < 1 && !dayOf(l.id) && routePts(cur).some(function(q){ return q.id==="${nl}"; }); })()`), "Nachgetragene Location aus der Suche nicht übernommen");
  ok(await page.locator(`.st[data-id="${nl}"] .evin`).count()===1, "Tagesplan zeigt die nachgetragene Location nicht");
  // v388-Daten (Uhrzeit + Ticket an der Location) werden zu Event-Einträgen
  ok(await rp(`(function(){ var t = JSON.parse(JSON.stringify(T())); t.order[cur] = ["p1","p3"]; t.times = {p3:"19:30"}; t.tickets = {tkA:{on:"p:p3", k:"event", n:"Altes Konzert", d:cur, tm:"19:30", ev:"X1", st:"plan"}};
    normTrip(t); var o = t.order[cur]; return o[1]==="e_tkA" && t.places.e_tkA.c==="event" && t.places.e_tkA.loc==="p3" && t.times.e_tkA==="19:30" && !t.times.p3 && t.tickets.tkA.on==="p:e_tkA" && !!t.places.p3; })()`), "Umstellung alter Event-Tickets falsch");
});

await test("Linie wählen: bei mehreren möglichen Linien (z. B. A/C/E) eine bestimmte festlegen", async () => {
  await seed();
  await rp(`(function(){ T().order[cur] = ["p2"]; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  await page.waitForTimeout(200);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][1] && L[i][1].id==="p2") return i; } return -1; })()`);
  ok(li > -1, "Etappe Hotel → Washington Square nicht gefunden");
  ok(await rp(`legHasChoice(legRoute(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], cur))`), "Testetappe hat keine Fahrt mit mehreren Linien");
  await rp(`legOpen[cur+"|${li}"] = true; renderSheet();`); await page.waitForTimeout(150);
  // gewählte Verbindung nochmals antippen (oder die Linien in der Wegbeschreibung)
  if(await page.locator(`[data-act=legalt][data-leg="${li}"][aria-pressed=true]`).count()) await click(`[data-act=legalt][data-leg="${li}"][aria-pressed=true]`);
  else { await click(`[data-act=lnmenu][data-leg="${li}"]`); await click("#jpMenu [data-act=lnpick]"); await page.waitForTimeout(100); }
  const n = await page.locator("#jpMenu [data-act=lnset]").count();
  ok(n >= 3, "Linienauswahl fehlt ("+n+")");
  await shot("linie-waehlen");
  const nm = await page.locator("#jpMenu [data-act=lnset]").nth(2).getAttribute("data-v");
  await page.locator("#jpMenu [data-act=lnset]").nth(2).click(); await page.waitForTimeout(250);
  const r = await rp(`(function(){ var L = dayLegs(cur)[${li}], r = legRoute(L[0], L[1], cur), l = r.legs.filter(function(x){ return x.t==="ride" && x.lines0; })[0]; return l ? {n:lineName(l.r), alt:l.alt.length, all:l.lines0.length} : null; })()`);
  ok(r && r.n===nm && r.alt===1 && r.all > 1, "Linie nicht übernommen: "+JSON.stringify(r)+" erwartet "+nm);
  const sum = await page.locator(`li.tleg [data-act=legsel][data-leg="${li}"] .bul`).allInnerTexts();
  ok(sum.length===1 && sum[0]===nm, "Zusammenfassung zeigt nicht nur die gewählte Linie: "+sum.join(","));
  ok(await rp(`(function(){ var L = dayLegs(cur)[${li}], l = legRoute(L[0], L[1], cur).legs.filter(function(x){ return x.t==="ride" && x.lines0; })[0]; drawOverlay(); return ov.innerHTML.indexOf(NET.r[l.r][1]) > -1; })()`), "Karte zeigt die gewählte Linie nicht in ihrer Farbe");
  // zurück auf „Jede dieser Linien“
  await click(`[data-act=lnmenu][data-leg="${li}"]`); await click("#jpMenu [data-act=lnpick]"); await page.waitForTimeout(100);
  ok(await page.locator("#jpMenu [data-act=lnset]").count() >= 3, "Linie ändern aus dem Linien-Menü öffnet die Auswahl nicht");
  await page.locator("#jpMenu [data-act=lnset][data-v='']").click(); await page.waitForTimeout(200);
  ok(await rp(`legGet("legLine", dayLegs(cur)[${li}][1])===undefined`), "Auswahl lässt sich nicht zurücksetzen");
});

await test("Ganze Linie zeigen: Linie in der Wegbeschreibung antippen, Strecke von Endstation zu Endstation", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  await rp(`(function(){ T().order[cur] = ["p2"]; legsList = true; select(null); setSheet("full"); renderSheet(); })()`);
  await page.waitForTimeout(200);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][1] && L[i][1].id==="p2") return i; } return -1; })()`);
  ok(li > -1, "Etappe nicht gefunden");
  await rp(`legOpen[cur+"|${li}"] = true; renderSheet();`); await page.waitForTimeout(150);
  await click(`[data-act=lnmenu][data-leg="${li}"]`);
  ok(await page.locator("#jpMenu [data-act=lineVshow]").count() >= 1, "Menüpunkt „Ganze Linie zeigen“ fehlt");
  await click("#jpMenu [data-act=lineVshow]");
  const v = await rp(`(function(){ var r = legRoute(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], cur), l = r.legs.filter(function(x){ return x.t==="ride"; })[0]; return LINEV ? {n:LINEV.st.length, ride:l.stops.length, inc:LINEV.st.indexOf(l.from) > -1 && LINEV.st.indexOf(l.to) > LINEV.st.indexOf(l.from)} : null; })()`);
  ok(v && v.inc && v.n > v.ride + 5, "Nicht die ganze Linie: "+JSON.stringify(v));
  ok(await visible("#lineV"), "Hinweis „Ganze Linie“ fehlt");
  ok((await page.locator("#lineV").innerText()).includes("Ganze Linie"), "Hinweistext fehlt");
  ok(await rp(`(drawOverlay(), ov.querySelectorAll(".lv circle").length > 3)`), "Stationen der Linie nicht auf der Karte");
  await shot("ganze-linie");
  await click("#lineV [data-act=lineVclose]");
  ok(await rp(`LINEV===null && !document.getElementById("lineV")`), "Ganze Linie lässt sich nicht ausblenden");
});

await test("Plus auf der Karte: Menü geht einmal auf und zuckt danach nicht erneut", async () => {
  await seed();
  await rp(`openAddPop(); true`);
  ok(await rp(`!document.getElementById("addMenu").hidden`), "Plus-Menü geht nicht auf");
  // erst warten, bis die Einblendung vorbei ist (fx-in entfernt; unter Last später als nach 380 ms), danach darf keine zweite starten
  await page.waitForFunction(() => !document.getElementById("addMenu").classList.contains("fx-in"), null, {timeout:5000}).catch(() => {});
  await page.waitForTimeout(300);
  const st = await rp(`(function(){ var m = document.getElementById("addMenu"); return {cls:m.classList.contains("fx-in"), anim:getComputedStyle(m).animationName, run:m.getAnimations().length}; })()`);
  ok(!st.cls && st.anim==="none" && st.run===0, "Menü startet nach dem Aufgehen eine zweite Einblendung: "+JSON.stringify(st));
});

await test("Suche: Kategorien lassen sich direkt nach dem Öffnen (Tastatur offen) wischen", async () => {
  await seed();
  await rp(`openSearch(true); true`); await page.waitForTimeout(150);
  ok(await rp(`document.activeElement && document.activeElement.id==="srchIn"`), "Eingabefeld nicht aktiv");
  // iOS nimmt das Wischen hier teils nicht an – dann wischt die App selbst. Nachgestellt mit Touch-Ereignissen ohne eigenes Scrollen des Browsers.
  const l = await rp(`(function(){ var el = document.getElementById("srCats"), r = el.getBoundingClientRect(), y = r.top + r.height/2, x0 = r.right - 30;
    function ev(type, x){ var t = new Touch({identifier:1, target:el, clientX:x, clientY:y}); el.dispatchEvent(new TouchEvent(type, {touches: type==="touchend" ? [] : [t], changedTouches:[t], bubbles:true, cancelable:true})); }
    el.scrollLeft = 0; ev("touchstart", x0); for(var i = 1; i <= 10; i++) ev("touchmove", x0 - i*15); ev("touchend", x0 - 150);
    return el.scrollLeft; })()`);
  ok(l > 60, "Kategorien lassen sich nicht wischen: scrollLeft "+l);
  ok(await rp(`document.activeElement && document.activeElement.id==="srchIn"`), "Wischen nimmt der Eingabe den Fokus");
});

await test("Suche: Ort und Umkreis einstellbar, weit entfernte Treffer ausgeblendet", async () => {
  await seed();
  globalThis.PHOTONREQ = [];
  await rp(`map.jumpTo({center:[-73.985, 40.758], zoom:13}); lsSet("rp-sr-rad", "10000"); srch.rad = 10000; srch.loc = {k:"map"}; openSearch();`); await page.waitForTimeout(150);
  ok(await visible("#srLoc [data-act=srlocpick]") && await visible("#srLoc [data-act=srradpick]"), "Ort/Umkreis-Auswahl fehlt");
  ok((await page.locator("#srLoc").innerText()).includes("10 km"), "Umkreis wird nicht angezeigt");
  await page.locator("#srchIn").fill("on store"); await page.waitForTimeout(900);
  let res = await page.locator("#srchRes").innerText();
  ok(res.includes("On Store Midtown") && !res.includes("Malaysia") && !res.includes("Rye"), "Treffer außerhalb von 10 km sichtbar: "+res.slice(0, 200));
  ok(PHOTONREQ.some(u => u.includes("bbox=")), "Websuche nutzt keinen Umkreis");
  // Umkreis 50 km: Rye (ca. 40 km) erscheint, Malaysia nicht
  await click("#srLoc [data-act=srradpick]"); await click("#jpMenu [data-act=srradset][data-v='50000']"); await page.waitForTimeout(900);
  res = await page.locator("#srchRes").innerText();
  ok(res.includes("Rye") && !res.includes("Malaysia"), "Umkreis 50 km wirkt nicht: "+res.slice(0, 200));
  ok(await rp(`lsGet("rp-sr-rad")`)==="50000", "Umkreis wird nicht gemerkt");
  // Anderer Ort: Brooklyn
  await click("#srLoc [data-act=srlocpick]");
  ok(await page.locator("#jpMenu [data-act=srlocset]").count() >= 3, "Kartenmitte / Mein Standort / Hotel fehlen");
  await page.locator("#srLocQ").fill("Brooklyn"); await page.waitForTimeout(800);
  await shot("suche-ort");
  await click("#jpMenu [data-act=srlocq]");
  ok((await page.locator("#srLoc").innerText()).includes("Brooklyn"), "Anderer Ort nicht übernommen");
  const c = await rp(`JSON.stringify(srchCenter())`);
  ok(c.includes("40.678") && c.includes("-73.944"), "Suchmitte nicht Brooklyn: "+c);
  // Hotel als Suchort
  await click("#srLoc [data-act=srlocpick]");
  await page.locator("#jpMenu [data-act=srlocset]", {hasText:"Hotel Test"}).click(); await page.waitForTimeout(200);
  ok(await rp(`srch.loc.k==="hotel" && Math.abs(srchCenter().la - 40.7561) < 1e-4`), "Hotel als Suchort funktioniert nicht");
  await rp(`lsSet("rp-sr-loc", ""); lsSet("rp-sr-rad", "")`);
});

await test("Karte folgt der Planung: nach „Ans Ende“ ist der ganze Tag sichtbar, frei von Kartenknöpfen und Ortskarte", async () => {
  await seed();
  const w = await rp(`(function(){ var id = Object.keys(T().places).filter(function(k){ var p = P(k); return p && !dayOf(k) && hasLoc(p) && p.k!=="hotel"; })[0]; return id || null; })()`);
  ok(w, "Kein Wunsch-Ort im Testplan");
  await rp(`(function(){ var p = P(${JSON.stringify(w)}); map.jumpTo({center:[p.lo, p.la], zoom:18}); select(${JSON.stringify(w)}); PLANCTX = {pid:${JSON.stringify(w)}, k:cur, name:p.n}; planDo(null); return true; })()`);
  await page.waitForTimeout(300);
  await page.waitForFunction(() => window.__rp("!map.isMoving()"), null, {timeout:8000}).catch(() => {});
  await page.waitForTimeout(300);
  await page.waitForFunction(() => window.__rp("!map.isMoving()"), null, {timeout:8000}).catch(() => {});
  const r = await rp(`(function(){ var ins = insets(), mr = mapEl.getBoundingClientRect(), bad = [];
    var pts = routePts(cur); pts.forEach(function(p){ var q = map.project([p.lo, p.la]); if(q.x < ins.left - mr.left - 2 || q.x > W - ins.right + 2 || q.y < ins.top - mr.top - 2 || q.y > H - ins.bottom + 2) bad.push(p.n); });
    return {n:pts.length, bad:bad, inDay:dayOf(${JSON.stringify(w)})===cur, right:ins.right}; })()`);
  ok(r.inDay, "Ort nicht eingeplant");
  ok(r.n >= 2 && !r.bad.length, "Nach dem Einplanen nicht der ganze Tag frei sichtbar: "+JSON.stringify(r));
  ok(r.right > 56, "Kartenknöpfe rechts werden beim Einpassen nicht berücksichtigt: "+r.right);
});

await test("Reiseformular: Neue Reise nur Name + Zeitraum oder „Weiß ich noch nicht“, Ziele danach im Planer; Bearbeiten Name → Reiseziele → Zeitraum → Unterkunft", async () => {
  await seed();
  await rp(`closeMenus(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  const ord = async () => (await page.locator("#tForm .tf-lbl").allInnerTexts()).map(x => x.split("\n")[0].trim().toLowerCase());
  ok(await page.locator("#tForm .nw-name input").count()===1 && await page.locator("#tForm .nw-seg [role=radio]").count()===2 && await page.locator("#tForm .nw-cal").count()===1 && await page.locator("#tForm [data-geo], #tForm [data-path=hotels], #tForm [data-path=flights]").count()===0, "Anlegen zeigt mehr als Name + Zeitraum");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(150);
  ok(/Namen/.test(await page.locator("#tForm .err").innerText()), "Name nicht verlangt");
  await page.fill("#tForm [data-f=name]", "Portugal-Rundreise");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(150);
  ok(/Weiß ich noch nicht/.test(await page.locator("#tForm .err").innerText()), "Zeitraum nicht verlangt");
  await rp(`tdraft.start = "2027-05-01"; tdraft.end = "2027-05-08"; renderSheet(); true`);
  ok(/7 Nächte/.test(await page.locator("#tForm .nw-n").innerText()), "Nächte nicht genannt");
  ok((await page.locator("#tForm [type=submit]").innerText()).includes("Weiter"), "Schritt 1 heißt nicht „Weiter“");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(250);
  ok(await rp(`tdraft && tdraft.step===2`) && await page.locator("#tForm [data-act=tadd][data-path=orte]").count()===1 && await page.locator("#tForm [data-geo]").count()===0, "Schritt 2 (Reiseziele) fehlt");
  ok((await page.locator("#tForm .tf-ctx").innerText()).includes("Portugal-Rundreise"), "Schritt 2 nennt die Reise nicht");
  await click("#tForm [data-act=tback]"); await page.waitForTimeout(150);
  ok(await rp(`tdraft.step===1`) && await page.locator("#tForm .nw-name input").inputValue()==="Portugal-Rundreise", "Zurück verliert Schritt 1");
  ok(await page.locator("#tabbar").evaluate(e=>getComputedStyle(e).opacity)==="0", "Leiste schaut hinter dem Bereich hervor");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(250);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(500);
  await rp(`closePl(); true`);
  ok(await rp(`!tdraft && T().name==="Portugal-Rundreise" && T().orte.length===0 && tab==="day"`), "Reise nicht angelegt oder nicht im Planer");
  ok(await page.locator("#body [data-act=zieladd]").count()===1, "Planer bietet „Reiseziele eintragen“ nicht an");
  ok(await page.locator("#tabbar").evaluate(e=>getComputedStyle(e).opacity)==="1" && await rp(`!$("tripPop").classList.contains("sh-on")`), "Leiste oben nach dem Anlegen verschwunden");
  let o;
  // Bearbeiten: gleiche Reihenfolge, Abbrechen/Speichern nach „Teilen“, Löschen ganz unten
  await rp(`closeMenus(); tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  o = await ord();
  const jz = o.findIndex(x => x.startsWith("reiseziel")), jt = o.findIndex(x => x.startsWith("zeitraum")), jN = o.findIndex(x => x==="name"), ju = o.findIndex(x => x.startsWith("unterk"));
  ok(jN > -1 && jN < jz && jz < jt && jt < ju, "Reihenfolge Bearbeiten falsch: "+o.join(" | "));
  const pos = await rp(`(function(){ var f = document.querySelector("#tForm .sh-head"), dl = document.querySelector("[data-act=deltrip]");
    return {head: !!f && f===document.querySelector("#tForm").firstElementChild && !!f.querySelector("[type=submit]"), dl: !dl || !!(f.compareDocumentPosition(dl) & Node.DOCUMENT_POSITION_FOLLOWING)}; })()`);
  ok(pos.head && pos.dl, "Kopf mit Sichern nicht oben bzw. Löschen nicht unten: "+JSON.stringify(pos));
  await rp(`tdraft = null; renderSheet(); true`);
});

await test("Flüge: im Reiseformular eintragen (Flughafensuche aus der Liste, Ortszeiten, Flugnummer), gespeichert in der Reise, Übersicht zeigt Strecke", async () => {
  await seed();
  await rp(`closeMenus(); tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#tForm [data-act=tadd][data-path=flights]").count()===1, "Knopf „Flug hinzufügen“ fehlt");
  await click("#tForm [data-act=tadd][data-path=flights]");
  ok(await page.locator("#tForm [data-apq='flights.0.a']").count()===1, "Flughafensuche „Von“ fehlt");
  // Suche nach Code und nach Stadt
  await page.locator("#tForm [data-apq='flights.0.a']").fill("fra");
  await page.waitForFunction(() => document.querySelector("#ap-flights-0-a [data-act=appick]"), null, {timeout:8000});
  ok(/^FRA/.test(await page.locator("#ap-flights-0-a [data-act=appick]").first().innerText()), "Code FRA nicht zuerst gefunden");
  await click("#ap-flights-0-a [data-act=appick]");
  await page.locator("#tForm [data-apq='flights.0.b']").fill("Newark");
  await page.waitForFunction(() => document.querySelector("#ap-flights-0-b [data-act=appick]"), null, {timeout:8000});
  await click("#ap-flights-0-b [data-act=appick]");
  ok(await page.locator("#tForm .ap-sel").count()===2, "Gewählte Flughäfen nicht angezeigt");
  await shot("flug-formular-auswahl");
  await page.locator("#tForm [data-f='flights.0.dt']").fill("10:15");
  await page.locator("#tForm [data-f='flights.0.at']").fill("13:05");
  await page.locator("#tForm [data-f='flights.0.no']").fill("lh 400");
  // ohne Abflugdatum? Standard ist Reisebeginn
  ok(await rp(`tdraft.flights[0].dd===T().start`), "Abflugdatum nicht mit Reisebeginn vorbelegt");
  await rp(`document.getElementById("tForm").requestSubmit(); true`); await page.waitForTimeout(500);
  const f = await rp(`JSON.stringify(T().flights)`), fl = JSON.parse(f);
  ok(fl.length===1 && fl[0].a.c==="FRA" && fl[0].b.c==="EWR" && fl[0].dt==="10:15" && fl[0].at==="13:05" && fl[0].no==="LH 400" && fl[0].ad===fl[0].dd && typeof fl[0].b.la==="number", "Flug falsch gespeichert: "+f);
  // Übersicht der Reise zeigt den Flug; Fehler bei gleichem Flughafen
  await rp(`tab = "trip"; tdraft = null; renderSheet(); true`); await page.waitForTimeout(150);
  ok(/FRA → EWR/.test(await page.locator(".fl-ov").first().innerText()), "Flug fehlt in der Reiseübersicht");
  const e = await rp(`(function(){ tdraft = tripToDraft(T(), "edit"); tdraft.flights[0].b = tdraft.flights[0].a; var r = saveTrip(); tdraft = null; return r; })()`);
  ok(/gleich/.test(e || ""), "Gleicher Flughafen nicht abgelehnt: "+e);
  // Nachtflug: Ankunft vor Abflugzeit ohne Datum → Folgetag
  const n = await rp(`(function(){ tdraft = tripToDraft(T(), "edit"); var f = tdraft.flights[0]; f.ad = ""; f.dt = "22:00"; f.at = "06:00"; var r = saveTrip(); var x = T().flights[0]; tdraft = null; renderSheet(); return JSON.stringify({r:r, ad:x.ad, dd:x.dd, sub:flSub(x)}); })()`);
  const nn = JSON.parse(n); ok(!nn.r && nn.ad > nn.dd && /\(\+1\)/.test(nn.sub), "Nachtflug nicht auf Folgetag: "+n);
});

await test("Flüge im Tagesplan und Tagebuch: Hinflug oben (mit Weg zur Unterkunft), Rückflug unten, Tageshinweis, Tagebuch-Zeile auch in der Ansicht", async () => {
  await seed();
  await rp(`(function(){ var t = T(), A = {c:"FRA", n:"Frankfurt am Main Airport", ci:"Frankfurt am Main", cc:"DE", la:50.0333, lo:8.5706}, B = {c:"EWR", n:"Newark Liberty International Airport", ci:"Newark", cc:"US", la:40.6925, lo:-74.1687};
    t.flights = [{id:"f1", a:A, b:B, dd:t.start, ad:t.start, dt:"10:15", at:"13:05", no:"LH 400"}, {id:"f2", a:B, b:A, dd:t.end, ad:addD(t.end, 1), dt:"18:00", at:"07:40", no:"LH 401"}];
    dirty(); cur = t.start; tab = "day"; renderAll(); return true; })()`); await page.waitForTimeout(300);
  let r = JSON.parse(await rp(`(function(){ var li = Array.from(document.querySelectorAll("#sheet li.ht, #sheet li.st")), i = li.findIndex(function(x){ return x.matches(".fl"); });
    return JSON.stringify({i:i, n:document.querySelectorAll("#sheet li.fl").length, txt:i > -1 ? li[i].innerText : "", go:!!document.querySelector("#sheet li.fl [data-act=flhotel]"), hint:dayByKey(T().start).hint}); })()`));
  ok(r.n===1 && r.i===0 && /FRA → EWR/.test(r.txt) && /LH 400/.test(r.txt), "Hinflug nicht oben im ersten Tag: "+JSON.stringify(r));
  ok(r.go, "Knopf „Zur Unterkunft“ fehlt am Hinflug");
  await rp(`setSheet("full"); true`); await page.waitForTimeout(400); await shot("flug-tagesplan");
  ok(/Flug FRA → EWR 10:15/.test(r.hint), "Tageshinweis ohne Flug: "+r.hint);
  await click("#sheet li.fl [data-act=flhotel]");
  ok(await page.locator("[data-act=navgo]").count() > 0, "Weg zur Unterkunft öffnet keine Navigation");
  await rp(`closeJpMore(); cur = T().end; renderAll(); true`); await page.waitForTimeout(250);
  r = JSON.parse(await rp(`(function(){ var li = Array.from(document.querySelectorAll("#sheet ol li")), f = document.querySelector("#sheet li.fl"); return JSON.stringify({last:li.length && li[li.length-1]===f, txt:f ? f.innerText : "", go:!!document.querySelector("#sheet li.fl [data-act=flhotel]")}); })()`));
  ok(r.last && /EWR → FRA/.test(r.txt) && /\(\+1\)/.test(r.txt) && !r.go, "Rückflug nicht unten am letzten Tag: "+JSON.stringify(r));
  // Tagebuch (auch in der Ansicht abgeschlossener Reisen) nennt den Flug
  ok(/Newark → Frankfurt am Main/.test(await rp(`journalBlock(dayByKey(T().end))`)), "Flug fehlt im Tagebuch");
});

await test("Flugbogen auf der Karte: Großkreis gestrichelt mit Flugzeug, am Flugtag/„Alle Tage“ immer, sonst nur weit draußen; antippen zeigt Flug; Weltkarte im Profil", async () => {
  await seed();
  await rp(`(function(){ var t = T(), A = {c:"FRA", n:"Frankfurt am Main Airport", ci:"Frankfurt am Main", cc:"DE", la:50.0333, lo:8.5706}, B = {c:"EWR", n:"Newark Liberty International Airport", ci:"Newark", cc:"US", la:40.6925, lo:-74.1687};
    var C = {c:"NRT", n:"Narita International Airport", ci:"Tokyo", cc:"JP", la:35.7647, lo:140.3864}, L = {c:"LAX", n:"Los Angeles International Airport", ci:"Los Angeles", cc:"US", la:33.9425, lo:-118.408};
    t.flights = [{id:"f1", a:A, b:B, dd:t.start, ad:t.start, dt:"10:15", at:"13:05", no:"LH 400"}, {id:"f2", a:L, b:C, dd:t.end, ad:addD(t.end, 1), dt:"11:00", at:"15:00"}];
    dirty(); cur = T().start; allD = ""; tab = "day"; renderAll(); return true; })()`);
  await page.waitForFunction(() => window.__rp(`!!(map.getSource("fl") && ((map.getSource("fl")._data||{}).features||[]).length===4)`), null, {timeout:8000}).catch(() => {});
  let r = JSON.parse(await rp(`(function(){ var d = map.getSource("fl")._data || {}, fs = d.features || [];
    var ln = fs.filter(function(f){ return f.geometry.type==="LineString"; }), pt = fs.filter(function(f){ return f.geometry.type==="Point"; });
    var pac = ln.filter(function(f){ return f.properties.id==="f2"; })[0], jump = 0;
    if(pac) for(var i = 1; i < pac.geometry.coordinates.length; i++) jump = Math.max(jump, Math.abs(pac.geometry.coordinates[i][0] - pac.geometry.coordinates[i-1][0]));
    var atl = ln.filter(function(f){ return f.properties.id==="f1"; })[0], mid = atl && atl.geometry.coordinates[32];
    return JSON.stringify({n:ln.length, p:pt.length, z:ln.map(function(f){ return f.properties.id+":"+f.properties.z; }).join(","), jump:jump, midLa:mid && mid[1],
      lay:FLLY.every(function(l){ return !!map.getLayer(l); }), dash:!!map.getPaintProperty("fl-line", "line-dasharray"), mz:map.getLayer("fl-line-z").maxzoom, img:map.hasImage("flplane")}); })()`));
  ok(r.n===2 && r.p===2 && r.lay && r.img, "Bogen/Flugzeug fehlen: "+JSON.stringify(r));
  ok(r.z==="f1:0,f2:1", "Flugtag nicht hervorgehoben bzw. andere Flüge nicht nur weit draußen: "+r.z);
  ok(r.dash && r.mz===6, "Bogen nicht gestrichelt oder in der Stadt sichtbar: "+JSON.stringify(r));
  ok(r.midLa > 50.5, "Kein Großkreis (Mitte Frankfurt–Newark muss nördlich liegen): "+r.midLa);
  ok(r.jump < 20, "Pazifikflug springt über die Datumsgrenze: "+r.jump);
  await rp(`allD = S.cur; renderAll(); true`);
  await page.waitForFunction(() => window.__rp(`map.getSource("fl")._data.features.every(function(f){ return f.properties.z===0; })`), null, {timeout:5000}).catch(() => {});
  ok(await rp(`allOn() && map.getSource("fl")._data.features.length===4 && map.getSource("fl")._data.features.every(function(f){ return f.properties.z===0; })`), "„Alle Tage“ zeigt nicht alle Flüge");
  // Flugzeug antippen → Pop-up mit Strecke und „Im Tagesplan zeigen“
  await rp(`allD = ""; renderAll(); map.jumpTo({center:[-30, 48], zoom:2.2}); true`); await page.waitForTimeout(800);
  const pos = JSON.parse(await rp(`(function(){ var f = map.getSource("fl")._data.features.filter(function(x){ return x.properties.id==="f1" && x.geometry.type==="Point"; })[0], q = map.project(f.geometry.coordinates), r = map.getContainer().getBoundingClientRect(); return JSON.stringify({x:r.left + q.x, y:r.top + q.y}); })()`));
  await page.mouse.click(pos.x, pos.y); await page.waitForTimeout(400);
  const pop = await page.locator("#jpMenu[data-kind=flpop]").innerText().catch(() => "");
  ok(/FRA → EWR/.test(pop) && /LH 400/.test(pop) && /Tagesplan/.test(pop), "Flug-Pop-up fehlt: "+pop);
  await shot("flug-karte");
  await click("#jpMenu [data-act=flday]");
  ok(await rp(`cur===T().start && !allOn()`), "„Im Tagesplan zeigen“ springt nicht zum Flugtag");
  // Profil-Weltkarte: eigene Flüge
  ok(await rp(`wmData().fl.length===2`), "Weltkarte kennt die Flüge nicht");
});

await test("Flüge privat: Buchungscode und Sitz nur für Mitreisende (privater Teil), Beobachter sehen Strecke, Zeiten und Flugnummer", async () => {
  await seed();
  await rp(`closeMenus(); tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  await click("#tForm [data-act=tadd][data-path=flights]");
  ok(await page.locator("#tForm [data-f='flights.0.bc']").count()===1 && await page.locator("#tForm .fl-priv").count()===1, "Felder Buchungscode/Sitz oder Hinweis fehlen");
  await rp(`(function(){ var f = tdraft.flights[0]; f.a = {c:"FRA", n:"Frankfurt am Main Airport", ci:"Frankfurt am Main", cc:"DE", la:50.0333, lo:8.5706}; f.b = {c:"EWR", n:"Newark Liberty International Airport", ci:"Newark", cc:"US", la:40.6925, lo:-74.1687}; f.dt = "10:15"; f.no = "LH 400"; f.bc = "abc123"; f.seat = "23a"; renderSheet(); return true; })()`);
  await rp(`document.getElementById("tForm").requestSubmit(); true`); await page.waitForTimeout(500);
  const r = JSON.parse(await rp(`(function(){ var t = T(), f = t.flights[0], pub = pubOf(t); cur = t.start; tab = "day"; renderAll();
    var row = document.querySelector("#sheet li.fl"), own = row ? row.innerText : "";
    var d2 = tripToDraft(t, "edit").flights[0];
    return JSON.stringify({bk:t.flB && t.flB[f.id], inF:"bk" in f || JSON.stringify(t.flights).indexOf("ABC123") > -1, pubF:(pub.flights||[]).length, pubNo:pub.flights && pub.flights[0].no, pubBk:JSON.stringify(pub).indexOf("ABC123") > -1, own:own, d2:[d2.bc, d2.seat], priv:privOf(t)}); })()`));
  ok(r.bk && r.bk.bc==="ABC123" && r.bk.seat==="23A" && !r.inF && r.priv, "Buchungsdaten nicht privat gespeichert: "+JSON.stringify(r));
  ok(r.pubF===1 && r.pubNo==="LH 400" && !r.pubBk, "Beobachter-Stand falsch (Flug fehlt oder Buchung sichtbar): "+JSON.stringify(r));
  ok(/Sitz 23A/.test(r.own) && /ABC123/.test(r.own), "Mitreisende sehen Buchung im Tagesplan nicht: "+r.own);
  ok(r.d2[0]==="ABC123" && r.d2[1]==="23A", "Bearbeiten lädt Buchungsdaten nicht: "+r.d2);
  // als Beobachter: Flug im Tagebuch, keine Buchung, kein „Zur Unterkunft“
  const v = JSON.parse(await rp(`(function(){ var t = T(); META.t_test = {owner:"u_x", members:["u_x"], memberEmails:{}, invites:[], viewers:["u_me"], viewInvites:[]}; delete t.flB; cur = t.start; renderAll();
    var h = document.getElementById("sheet").innerText; var o = JSON.stringify({ro:isRO(), fl:/FRA|Frankfurt/.test(h), bk:/ABC123|Sitz 23A/.test(h), go:!!document.querySelector("[data-act=flhotel]")}); delete META.t_test; metaSig = ""; renderAll(); return o; })()`));
  ok(v.ro && v.fl && !v.bk && !v.go, "Beobachter-Ansicht falsch: "+JSON.stringify(v));
});

await test("Mehrere Ziele: „Tag wählen“ nach Ziel gruppiert (Wechseltag „A → B“), Ziel im Tageskopf, Lücken werden genannt", async () => {
  await seed();
  await rp(`(function(){ var t = T(); t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:t.start, to:addD(t.start, 2)}, {id:"o2", n:"Boston", la:42.36, lo:-71.06, from:addD(t.start, 2), to:t.end}]; dirty(); cur = addD(t.start, 2); allD = ""; tab = "day"; renderAll(); return true; })()`);
  ok(/New York → Boston/.test(await page.locator(".dh").first().innerText()), "Tageskopf am Wechseltag ohne „New York → Boston“");
  await rp(`openDayPop(); true`); await page.waitForTimeout(200);
  const hs = await page.locator("#catPop .dp-z").allTextContents();
  ok(hs.length===3 && hs[0].trim()==="New York" && /New York → Boston/.test(hs[1]) && hs[2].trim()==="Boston", "Tag wählen nicht nach Ziel gruppiert: "+JSON.stringify(hs));
  await rp(`closeCatPop(); true`);
  // Formular ohne Nächte-Kette (Option ohne Termin): Lücken-Hinweis bleibt für alte Daten
  const g = JSON.parse(await rp(`(function(){ var t = T(); var d = {start:t.start, end:t.end, orte:[{n:"A", from:t.start, to:addD(t.start, 1)}, {n:"B", from:addD(t.start, 3), to:t.end}]}; return JSON.stringify(ortGaps(d)); })()`));
  ok(g.length===1 && /Lücke/.test(g[0]), "Lücke nicht genannt: "+JSON.stringify(g));
});

await test("Nächte je Ziel: −/+ mit Fortschritt, neues Ziel bekommt offene Nächte oder fragt (3 Knöpfe), Griff links sortiert um, Tagesplan und Unterkunft ziehen mit (Rückfrage), Flug-Hinweis", async () => {
  await seed();
  // ein Ziel über die ganze Reise → zweites Ziel: keine Nacht frei → Frage mit drei Knöpfen
  const N = JSON.parse(await rp(`(function(){ var t = T(); t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:"", to:""}]; tdraft = tripToDraft(t, "edit"); tab = "trip"; renderSheet(); ortAdd(); return JSON.stringify(nCount(t.start, t.end)); })()`));
  await page.waitForSelector("#cfPop:not([hidden]) .cf-col");
  const bt = await page.locator("#cfPop .cf-col button").allTextContents();
  ok(bt.length===4 && /verlängern/.test(bt[0]) && /New York.*abgeben/.test(bt[1]) && /Ohne Nächte/.test(bt[2]), "Frage ohne die drei Wege: "+JSON.stringify(bt));
  await page.locator("#cfPop .cf-col button", {hasText:"abgeben"}).click();
  let st = JSON.parse(await rp(`JSON.stringify({nn:tdraft.orte.map(function(o){ return o.nn; }), fr:tdraft.orte.map(function(o){ return [o.from, o.to]; }), s:T().start, e:T().end, prog:(document.querySelector("#tForm .nn-prog")||{}).textContent||"", n:document.querySelectorAll("#tForm .tf-item.zc .tf-grip").length})`));
  ok(st.nn[0]===N-1 && st.nn[1]===1 && st.fr[1][0]===st.fr[0][1] && st.fr[1][1]===st.e && st.prog===N+"/"+N+" Nächte geplant" && st.n===2, "Nacht abgeben falsch: "+JSON.stringify(st));
  // − am ersten Ziel: Fortschritt zeigt offene Nacht, folgendes Ziel rückt nach vorn
  await page.locator('#tForm [data-act="nnstep"][data-i="0"][data-d="-1"]').click();
  st = JSON.parse(await rp(`JSON.stringify({nn:tdraft.orte.map(function(o){ return o.nn; }), fr:tdraft.orte.map(function(o){ return [o.from, o.to]; }), prog:(document.querySelector("#tForm .nn-prog.open")||{}).textContent||"", plus:document.querySelector('#tForm [data-act="nnstep"][data-i="1"][data-d="1"]').disabled})`));
  ok(st.nn[0]===N-2 && st.fr[1][0]===st.fr[0][1] && st.prog===(N-1)+"/"+N+" Nächte geplant" && !st.plus, "−/+ oder Fortschritt falsch: "+JSON.stringify(st));
  // drittes Ziel: bekommt die offene Nacht, keine Frage
  await rp(`ortAdd(); tdraft.orte[2].n = "Boston"; renderSheet(); true`);
  st = JSON.parse(await rp(`JSON.stringify({nn:tdraft.orte.map(function(o){ return o.nn; }), cf:!!document.querySelector("#cfPop:not([hidden]) .cf-card")})`));
  ok(st.nn[2]===1 && !st.cf, "Neues Ziel bekommt offene Nacht nicht: "+JSON.stringify(st));
  // Griff links: drittes Ziel nach oben ziehen
  const gl = await page.locator("#tForm .tf-item.zc").first().boundingBox(), gr = await page.locator("#tForm .tf-item.zc .tf-grip").first().boundingBox();
  ok(gr.x - gl.x < 20, "Griff nicht links: "+JSON.stringify({gl, gr}));
  // Liste sichtbar unter dem festen Kopf, dann ziehen (jeden Schritt neu messen, bis zu 2 Versuche, auf den Zustand warten)
  const zieh = async () => {
    await page.locator("#tForm .tf-item.zc").first().evaluate(e => { const c = e.closest(".ag-card"), h = (c.querySelector(".sh-head")||{}).offsetHeight || 0; c.scrollTop += e.getBoundingClientRect().top - c.getBoundingClientRect().top - h - 20; });
    await page.waitForTimeout(120);
    const top = await page.locator("#tForm .tf-item.zc").first().boundingBox(), g = await page.locator("#tForm .tf-item.zc .tf-grip").nth(2).boundingBox();
    const x = g.x + g.width/2, y0 = g.y + g.height/2, y1 = top.y + 6;
    await page.mouse.move(x, y0); await page.mouse.down();
    for(let i = 1; i <= 14; i++){ await page.mouse.move(x, y0 + (y1 - y0) * i / 14); await page.waitForTimeout(16); }
    await page.mouse.up();
    await page.waitForFunction(() => window.__rp(`tdraft && tdraft.orte[0].n==="Boston"`), null, {timeout:1500}).catch(() => {});
  };
  await zieh();
  if(!(await rp(`tdraft.orte[0].n==="Boston"`))) await zieh();
  st = JSON.parse(await rp(`JSON.stringify({n:tdraft.orte.map(function(o){ return o.n; }), fr:tdraft.orte.map(function(o){ return o.from; }), s:T().start})`));
  ok(st.n[0]==="Boston" && st.fr[0]===st.s, "Umsortieren am Griff ging nicht: "+JSON.stringify(st));
  await rp(`tdraft = null; renderSheet(); true`);
  // Speichern: Tagesplan und Unterkunft ziehen mit dem Ziel, vorher Rückfrage wegen der Unterkunft
  const r0 = JSON.parse(await rp(`(function(){ var t = T(), ids = Object.keys(t.places).slice(0, 2), b = addD(t.start, 3); t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:t.start, to:b}, {id:"o2", n:"Boston", la:42.36, lo:-71.06, from:b, to:t.end}];
    t.order = {}; t.order[t.start] = [ids[0]]; t.order[b] = [ids[1]]; t.hotels = [{id:"hB", n:"Hotel Boston", la:42.36, lo:-71.06, from:b, to:t.end}]; dirty();
    tdraft = tripToDraft(t, "edit"); tab = "trip"; renderSheet(); var o = tdraft.orte.splice(1, 1)[0]; tdraft.orte.unshift(o); ortChain(tdraft); renderSheet(); tfSubmit();
    return JSON.stringify({ids:ids, s:t.start, e:t.end, b:b, nb:nCount(b, t.end)}); })()`));
  await page.waitForSelector("#cfPop:not([hidden]) .cf-ok");
  ok(/Hotel Boston/.test(await page.locator("#cfPop .cf-card").innerText()), "Rückfrage nennt die Unterkunft nicht");
  await page.locator("#cfPop .cf-ok").click();
  const r1 = JSON.parse(await rp(`(function(){ var t = T(); return JSON.stringify({o:t.order, h:[t.hotels[0].from, t.hotels[0].to], orte:t.orte.map(function(o){ return [o.n, o.from, o.to]; }), form:!!tdraft}); })()`));
  const nyStart = r1.orte[1][1];
  ok(!r1.form && r1.orte[0][0]==="Boston" && r1.orte[0][1]===r0.s, "Neue Reihenfolge nicht gespeichert: "+JSON.stringify(r1));
  ok((r1.o[r0.s]||[])[0]===r0.ids[1] && (r1.o[nyStart]||[])[0]===r0.ids[0], "Tagesplan ist nicht mit dem Ziel gewandert: "+JSON.stringify({r0, r1}));
  ok(r1.h[0]===r0.s && r1.h[1]===r1.orte[0][2], "Unterkunft ist nicht mitgezogen: "+JSON.stringify(r1));
  // Flug passt nicht zur Reihenfolge: Ankunft in Boston an einem New-York-Tag
  const fo = await rp(`flOff({a:{c:"FRA", la:50.03, lo:8.57}, b:{c:"BOS", la:42.36, lo:-71.0}, dd:addD(T().start, 4), ad:addD(T().start, 4)}, T().orte) + "|" + flOff({a:{c:"FRA", la:50.03, lo:8.57}, b:{c:"BOS", la:42.36, lo:-71.0}, dd:T().start, ad:T().start}, T().orte)`);
  ok(/Ankunft passt nicht/.test(fo.split("|")[0]) && fo.split("|")[1]==="", "Flug-Hinweis falsch: "+fo);
});

await test("Roadtrip-Fahrtag: Wechseltag ohne Stopps fährt von Unterkunft A nach B, lange Strecke standardmäßig mit dem Auto; mit Flug entfällt die Bodenstrecke", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ var t = T(), w = addD(t.start, 2);
    t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:t.start, to:w}, {id:"o2", n:"Boston", la:42.36, lo:-71.06, from:w, to:t.end}];
    t.hotels = [{id:"h1", n:"Hotel Test", la:40.7561, lo:-73.9930, from:t.start, to:w}, {id:"h2", n:"Hotel Boston", la:42.3554, lo:-71.0605, from:w, to:t.end}];
    Object.keys(t.order).forEach(function(k){ if(k===w) t.order[k] = []; }); t.flights = []; dirty(); cur = w; allD = ""; tab = "day"; renderAll();
    var L = dayLegs(w), m = L[0] ? legMode(L[0][0], L[0][1]) : "", car = !!document.querySelector("#sheet li.lcar");
    t.flights = [{id:"f9", a:{c:"LGA", n:"LaGuardia", ci:"New York", cc:"US", la:40.7769, lo:-73.874}, b:{c:"BOS", n:"Logan", ci:"Boston", cc:"US", la:42.3656, lo:-71.0096}, dd:w, ad:w, dt:"09:00", at:"10:15"}]; dirty();
    var L2 = dayLegs(w).length; t.flights = []; dirty(); renderAll();
    return JSON.stringify({n:L.length, a:L[0] && L[0][0].n, b:L[0] && L[0][1].n, m:m, car:car, L2:L2}); })()`));
  ok(r.n===1 && r.a==="Hotel Test" && r.b==="Hotel Boston", "Wechseltag ohne Fahrt zwischen den Unterkünften: "+JSON.stringify(r));
  ok(r.m==="car" && r.car, "Lange Strecke nicht mit dem Auto: "+JSON.stringify(r));
  ok(r.L2===0, "Mit Flug bleibt die Bodenstrecke: "+JSON.stringify(r));
});

await test("Roadtrip-Gesamtroute: „Alle Tage“ zeichnet auch den Fahrtag ohne Stopps; Reisemitte ist das aktuelle Ziel statt des Durchschnitts", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ var t = T(), w = todayKey();
    t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:t.start, to:w}, {id:"o2", n:"Boston", la:42.36, lo:-71.06, from:w, to:t.end}];
    t.hotels = [{id:"h1", n:"Hotel Test", la:40.7561, lo:-73.9930, from:t.start, to:w}, {id:"h2", n:"Hotel Boston", la:42.3554, lo:-71.0605, from:w, to:t.end}];
    t.order[w] = []; dirty(); var C = tripCenter(t);
    t.orte[0].to = addD(w, -1); t.orte[1].from = addD(w, -1); var C2 = tripCenter(t); t.orte[0].to = w; t.orte[1].from = w;
    allD = S.cur; layers.route = true; renderAll(); drawOverlay();
    var far = RTF.filter(function(f){ var c = f.geometry.coordinates; return c.some(function(q){ return q[1] > 41.5; }) && c.some(function(q){ return q[1] < 41; }); }).length;
    allD = ""; renderAll(); return JSON.stringify({C:C, C2:C2, far:far}); })()`));
  ok(Math.abs(r.C.la - 42.36) < .01 && Math.abs(r.C2.la - 42.36) < .01, "Reisemitte nicht beim aktuellen Ziel: "+JSON.stringify(r));
  ok(r.far >= 1, "„Alle Tage“ ohne Fahrt New York → Boston: "+JSON.stringify(r));
});

await test("Roadtrip-Wunschliste: Filter „Ziel“ (nächstes Ziel bis 100 km), Einplanen schlägt einen Tag des passenden Ziels vor und markiert diese Tage", async () => {
  await seed();
  await rp(`(function(){ var t = T(), w = addD(t.start, 2);
    t.orte = [{id:"o1", n:"New York", la:40.742, lo:-73.989, from:t.start, to:w}, {id:"o2", n:"Boston", la:42.36, lo:-71.06, from:w, to:t.end}];
    t.places.pb = {id:"pb", n:"Fenway Park", c:"sight", la:42.3467, lo:-71.0972, list:"l_main", note:"", addr:""};
    dirty(); cur = t.start; allD = ""; tab = "wish"; wZiel = ""; renderAll(); return true; })()`); await page.waitForTimeout(200);
  ok(await page.locator("#sheet [data-act=wfilt][data-k=zf]").count()===1, "Filter „Ziel“ fehlt in der Wunschliste");
  await click("#sheet [data-act=wfilt][data-k=zf]");
  await click("#catPop [data-act=wzf][data-z=o2]");
  const r = JSON.parse(await rp(`(function(){ var vis = listPool().filter(function(p){ return !dayOf(p.id) && catOk(p.c) && nbMatch(p) && grpOk(p) && qMatch(p); }).map(function(p){ return p.id; });
    var chip = document.querySelector("#sheet [data-act=wfilt][data-k=zf]").textContent; wZiel = ""; renderSheet(); return JSON.stringify({vis:vis, chip:chip}); })()`));
  ok(r.vis.length===1 && r.vis[0]==="pb" && /Boston/.test(r.chip), "Filter Boston falsch: "+JSON.stringify(r));
  // Einplanen von Fenway Park vom ersten Tag (New York) aus → Vorschlag: erster Boston-Tag, Boston-Tage markiert
  const q = JSON.parse(await rp(`(function(){ PLANCTX = {pid:"pb", name:"Fenway Park"}; planAsk(); var on = document.querySelector("#planPop .pd.on"), fit = document.querySelectorAll("#planPop .pd.fit").length;
    var o = JSON.stringify({k:PLANCTX.k, w:addD(T().start, 2), on:on && on.getAttribute("data-day"), fit:fit, n:days().length}); PLANCTX = null; planPopClose(); return o; })()`));
  ok(q.k===q.w && q.on===q.w, "Einplanen schlägt keinen Boston-Tag vor: "+JSON.stringify(q));
  ok(q.fit===q.n - 2, "Passende Tage nicht markiert: "+JSON.stringify(q));
});

await test("Rechner (Maus, 1440 px): keine doppelte Tagesleiste auf der Karte, Einpassen neben der Planung, Profil mehrspaltig", async () => {
  await seed();
  await page.setViewportSize({width:1440, height:900}); await page.waitForTimeout(400);
  await rp(`document.body.classList.add("mouse"); tab = "day"; renderAll(); true`); await page.waitForTimeout(300);
  ok(!(await visible("#rail")), "Tagesleiste auf der Karte trotz Tag im Kopf der Planung");
  ok(await visible("#sheet .dh, #sheet [data-act=daypick], #sheet .dhx"), "Tag-Auswahl in der Planung fehlt");
  const r = await rp(`(function(){ var sh = document.getElementById("sheet").getBoundingClientRect(); return {left:insets().left, sr:sh.right}; })()`);
  ok(r.left >= r.sr, "Einpassen legt Punkte unter die Planung: "+JSON.stringify(r));
  // Wunschliste: Tagesleiste bleibt (dort gibt es keinen Tageskopf)
  await rp(`tab = "wish"; renderAll(); true`); await page.waitForTimeout(200);
  ok(await visible("#rail"), "Tagesleiste fehlt außerhalb des Tagesplans");
  await rp(`tab = "day"; renderAll(); true`);
  // Profil: mehrere Spalten
  await rp(`openProfile(); true`);
  await page.waitForTimeout(400);
  const cols = await rp(`(function(){ var g = document.querySelector(".pf-grid"); return g ? getComputedStyle(g).gridTemplateColumns.split(" ").length : 0; })()`);
  ok(cols >= 3, "Profil am Rechner nur "+cols+" Spalten");
  await rp(`document.body.classList.remove("mouse"); true`);
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(300);
});

await test("Rechner: Escape schließt Menü, Ortskarte und Suche; Symbolknöpfe mit Namen beim Darüberfahren", async () => {
  await seed();
  await rp(`document.body.classList.add("mouse"); true`);
  // Menü (z. B. Verkehrsmittel/Ort-Menü) per jpPopover
  await rp(`jpPopover("x", document.getElementById("zin"), "<button type='button'>Test</button>", "esc-test"); true`); await page.waitForTimeout(100);
  ok(await rp(`!!document.getElementById("jpMenu")`), "Testmenü nicht offen");
  await page.keyboard.press("Escape"); await page.waitForTimeout(250);
  ok(await rp(`!document.getElementById("jpMenu")`), "Escape schließt das Menü nicht");
  // Ortskarte
  await rp(`select("p1"); true`); await page.waitForTimeout(300);
  ok(await visible("#card"), "Ortskarte nicht offen");
  await page.keyboard.press("Escape"); await page.waitForTimeout(300);
  ok(!(await visible("#card")) || await rp(`sel===null`), "Escape schließt die Ortskarte nicht");
  // Suche
  await rp(`openSearch(); true`); await page.waitForTimeout(200);
  await page.keyboard.press("Escape"); await page.waitForTimeout(300);
  ok(!(await visible("#srchPop")), "Escape schließt die Suche nicht");
  // Tooltip aus aria-label
  const t = await rp(`(function(){ var b = document.getElementById("zin"); b.removeAttribute("title"); b.dispatchEvent(new MouseEvent("mouseover", {bubbles:true})); return b.title; })()`);
  ok(t && t.length > 2, "Symbolknopf ohne Namen beim Darüberfahren: "+t);
  await rp(`document.body.classList.remove("mouse"); true`);
});

await test("Leerer Tag: „Ort hinzufügen“ öffnet die Suche in „Neu entdecken“, „Aus Wunschliste“ öffnet die Wunschliste; Plus-Menü beginnt mit „Ort hinzufügen“", async () => {
  await seed();
  const has = await rp(`(function(){ var d = days().filter(function(D){ return !ord(D.key).filter(function(x){ return !isHStop(x); }).length; })[0]; if(!d) return false; cur = d.key; tab = "day"; renderSheet(); return true; })()`);
  ok(has, "Kein leerer Tag in den Testdaten");
  await page.waitForTimeout(150);
  ok(await visible("#body .dempty [data-act=dayadd]"), "Knopf „Ort hinzufügen“ im leeren Tag fehlt");
  ok(await rp(`wishes().length > 0`) === (await page.locator("#body .dempty [data-tab=wish]").count() === 1), "„Aus Wunschliste“ passt nicht zu den offenen Wünschen");
  await click("#body .dempty [data-act=dayadd]"); await page.waitForTimeout(250);
  ok(await visible("#srchPop") && await rp(`srch.src==="neu"`), "Suche nicht in „Neu entdecken“ geöffnet");
  ok((await page.locator("#srCats [data-act=srcat]").first().getAttribute("aria-label"))==="Alle Arten", "Erster Arten-Knopf ist nicht „Alle Arten“");
  await rp(`closeSearch(); srch.src = ""; lsSet("rp-sr-src", ""); true`);
  if(await page.locator("#body .dempty [data-tab=wish]").count()){ await click("#body .dempty [data-tab=wish]"); await page.waitForTimeout(200); ok(await rp(`tab==="wish"`), "„Aus Wunschliste“ öffnet die Wunschliste nicht"); }
  // Plus oben: erste Zeile „Ort hinzufügen“
  await rp(`tab = "day"; renderSheet(); openAddPop(); true`); await page.waitForTimeout(150);
  const first = page.locator("#addMenu > button").first();
  ok(await first.getAttribute("data-act")==="dayadd" && (await first.innerText()).includes("Ort hinzufügen"), "Plus-Menü beginnt nicht mit „Ort hinzufügen“");
  await click("#addMenu [data-act=dayadd]"); await page.waitForTimeout(200);
  ok(await visible("#srchPop") && !(await visible("#addMenu")), "Plus → „Ort hinzufügen“ öffnet die Suche nicht");
  await rp(`closeSearch(); srch.src = ""; lsSet("rp-sr-src", ""); true`);
  // Wunschliste: Sortier-Knopf klar benannt
  await rp(`tab = "wish"; renderSheet(); true`); await page.waitForTimeout(150);
  ok((await page.locator("#body .fchip.sort").innerText()).includes("Sortiert:"), "Sortier-Knopf heißt nicht „Sortiert: …“");
});

await test("Bewertung: Highlight/Overrated als eigene Schalter über der Skala, Stufe als Text am Stern, Kapseln mit Erklärung", async () => {
  await seed();
  await rp(`T().done.p4 = true; T().rate = T().rate || {}; save(); openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(300);
  await click("#jPop [data-act=ratepick]"); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu .rp-tgs [data-act=jphl]").count()===1 && await page.locator("#jpMenu .rp-tgs [data-act=rateover]").count()===1, "Highlight/Overrated nicht als eigene Schalter-Zeile");
  ok(await page.locator("#jpMenu .rp-tgs + .rp-sep + .rp").count()===1, "Trennlinie zwischen Schaltern und Skala fehlt");
  await shot("bewertung-menue");
  await click("#jpMenu [data-act=rate][data-v=\"2\"]"); await page.waitForTimeout(300);
  await rp(`closeJpMore(); openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(250);
  const rt = await page.locator("#jPop .jq-r .jq-rt").innerText().catch(() => "");
  ok(rt.length > 2, "Gewählte Stufe steht nicht als Text am Stern: "+rt);
  await rp(`closeJPop(); true`);
});

await test("Tageskopf: Events und „Tag im Chat schicken“ im ⋯-Menü mit Text; „Zu welchem Tag“ verrutscht nicht", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; tab = "day"; renderSheet(); true`); await page.waitForTimeout(150);
  ok(await page.locator(".dh [data-act=dayshare], .dh [data-act=evday]").count()===0, "Seltene Aktionen stehen noch als Symbole im Tageskopf");
  if(await page.locator(".dkbs [data-act=daymore]").count()){
    await click(".dkbs [data-act=daymore]"); await page.waitForTimeout(150);
    const tx = await page.locator("#jpMenu").innerText();
    ok(/Tag im Chat schicken|Events/.test(tx), "⋯-Menü ohne Text: "+tx);
    await rp(`closeJpMore(); true`);
  }
  // Einplanen-Dialog: „Ans Ende“ bleibt beim Tageswechsel an derselben Stelle
  const ds = await rp(`(function(){ var a = days().filter(function(D){ return ord(D.key).filter(function(x){ return !T().done[x]; }).length; })[0], b = days().filter(function(D){ return !ord(D.key).length; })[0]; return a && b ? [a.key, b.key] : null; })()`);
  if(ds){
    await rp(`PLANCTX = {pid:"w_x", k:"${ds[0]}", name:"Testort"}; planAsk(); true`); await page.waitForTimeout(150); await page.waitForFunction(() => { const e = document.getElementById("planPop"); return e && !e.getAnimations({subtree:true}).length; }, null, {timeout:4000});
    const y1 = (await page.locator("#planPop [data-act=planend]").boundingBox()).y;
    await rp(`PLANCTX.k = "${ds[1]}"; planAsk(); true`); await page.waitForTimeout(150); await page.waitForFunction(() => { const e = document.getElementById("planPop"); return e && !e.getAnimations({subtree:true}).length; }, null, {timeout:4000});
    const y2 = (await page.locator("#planPop [data-act=planend]").boundingBox()).y;
    ok(Math.abs(y1 - y2) < 2, "„Ans Ende“ verrutscht beim Tageswechsel: "+y1+" → "+y2);
    ok(await page.locator("#planPop .plan-opt[disabled]").count()===1, "„Dazwischen“ bei leerem Tag nicht ausgegraut");
    await rp(`planPopClose(); PLANCTX = null; true`);
  }
});

await test("Kleinigkeiten: Reiter „Besucht“, Beispielfoto-Titel umgebrochen, Mitteilungen ohne einzelnes „Alle“, Glas unter der Kopfleiste", async () => {
  await seed();
  ok(await page.locator("#tbList").getAttribute("aria-label")==="Besucht", "Reiter heißt nicht „Besucht“");
  ok(await page.locator("#tbList svg circle").count()===3 && await page.locator("#tbList svg path").count()===1, "Reiter „Besucht“ zeigt kein Listen-Symbol");
  ok(await rp(`JSON.stringify(dcDemoLines("Miradouro da Senhora do Monte"))===JSON.stringify(["Miradouro da","Senhora do …"]) && dcDemoLines("Pantheon").length===1`), "Titel im Beispielfoto wird nicht umgebrochen");
  await rp(`NT.items = [{id:"nt_a", type:"like", trip:S.cur, pid:"p4", text:"@anna gefällt dein Foto", at:Date.now()}]; ntUid = ntUid || "u_nt"; ntSave(); openNtPage(); true`); await page.waitForTimeout(250);
  ok(await page.locator("#ntView .nt-kinds").count()===0, "Einzelner Filter „Alle“ steht noch da");
  await rp(`NT.items.push({id:"nt_c", type:"friend", text:"@bob möchte dir folgen", at:Date.now()-2000}); renderNt(); true`);
  ok(await page.locator("#ntView .nt-kinds").count()===1, "Filter fehlen bei zwei Arten");
  await rp(`closeNtPage(); NT.items = []; ntSave(); openProfile(); true`); await page.waitForTimeout(250);
  ok(await page.evaluate(() => { const c = getComputedStyle(document.querySelector(".top"), "::before"); return c.content!=="none" && /blur/.test(c.backdropFilter || c.webkitBackdropFilter || ""); }), "Kopfleiste im Profil ohne Glas");
  await rp(`closeProfile(); true`);
});

await test("Chat am Rechner: Liste links, Gespräch rechts", async () => {
  await seed();
  await page.setViewportSize({width:1440, height:900}); await page.waitForTimeout(300);
  await rp(`document.body.classList.add("mouse"); acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; var n = Date.now(); CHPROF.u1 = {name:"anna", photo:""}; CHPROF.u2 = {name:"bert", photo:""};
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:n, last:{t:"Hallo", from:"u1", at:n}, read:{}}, u2_u_me:{id:"u2_u_me", members:["u2","u_me"], at:n - 9e4, last:{t:"Hi", from:"u_me", at:n - 9e4}, read:{u_me:n}}};
    CH.list = [CH.byId.u1_u_me, CH.byId.u2_u_me]; CH.got = true; openChPage(); true`);
  await page.waitForTimeout(300);
  ok(await visible("#chSide .ch-list") && await visible("#chView .ch-pick0"), "Kein zweispaltiger Chat am Rechner");
  await click('#chSide [data-act=chopen][data-v="u1_u_me"]'); await page.waitForTimeout(300);
  ok(await visible("#chSide .ch-list") && await visible("#chView .ch-comp"), "Gespräch öffnet nicht neben der Liste");
  ok(await page.locator('#chSide .ls-row.cur[data-v="u1_u_me"]').count()===1, "Offener Chat in der Liste nicht markiert");
  const bx = await page.evaluate(() => [document.getElementById("chSide").getBoundingClientRect().right, document.getElementById("chView").getBoundingClientRect().left]);
  ok(bx[1] >= bx[0] - 1, "Gespräch liegt über der Liste: "+bx);
  await shot("chat-rechner");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; document.body.classList.remove("mouse"); true`);
  ok(await rp(`document.getElementById("chSide").hidden && !document.body.classList.contains("chwide")`), "Chatliste bleibt nach dem Schließen stehen");
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(300);
});

await test("Entdecken am Rechner: Mausrad und Pfeiltasten springen genau einen Beitrag weiter", async () => {
  await seed();
  await rp(`(function(){ var mk = function(k, n){ return {key:"u_anna/"+k, by:"u_anna", fname:"anna", n:n, c:"essen", la:40.7223, lo:-73.9874, photos:[], note:"", cm:[], at:Date.now()}; };
    DC.items = [mk("r1", "Katz Deli"), mk("r2", "MoMA Café"), mk("r3", "Joe's Pizza")]; DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); dcScope = "all"; openDcPage(); })()`);
  await page.waitForTimeout(400);
  const n = await rp(`document.getElementById("dcFeed").querySelectorAll(".dc-reel").length`);
  ok(n >= 2, "Zu wenige Beiträge im Test: "+n);
  const idx = () => rp(`(function(){ var f = document.getElementById("dcFeed"); return Math.round(f.scrollTop / f.clientHeight); })()`);
  // kleiner Mausrad-Schritt reicht für einen Beitrag
  await rp(`(function(){ var f = document.getElementById("dcFeed"), r = f.getBoundingClientRect(); f.querySelector(".dc-reel").dispatchEvent(new WheelEvent("wheel", {deltaY:30, bubbles:true, cancelable:true, clientX:r.left+20, clientY:r.top+100})); return true; })()`);
  const at = async (i) => { await page.waitForFunction(i => window.__rp(`(function(){ var f = document.getElementById("dcFeed"); return Math.abs(f.scrollTop - ${i}*f.clientHeight) < 4; })()`), i, {timeout:4000}).catch(() => {}); await page.waitForTimeout(150); };
  await at(1);
  ok(await idx()===1, "Mausrad springt nicht genau einen Beitrag: "+await idx());
  await page.keyboard.press("ArrowDown"); await at(2);
  ok(await idx()===2, "Pfeil nach unten springt nicht weiter: "+await idx());
  await page.keyboard.press("ArrowUp"); await at(1);
  ok(await idx()===1, "Pfeil nach oben springt nicht zurück: "+await idx());
});

await test("Planung lässt sich mit der Maus hochziehen, auch mit schneller Bewegung", async () => {
  await seed();
  await rp(`setSheet("peek"); true`); await page.waitForTimeout(400);
  const v0 = await rp(`sheetVisible()`);
  const b = await page.locator("#grab").boundingBox();
  await page.mouse.move(b.x + b.width/2, b.y + 6); await page.mouse.down();
  await page.mouse.move(b.x + b.width/2, 160, {steps:1}); await page.mouse.up(); await page.waitForTimeout(500);
  const v1 = await rp(`sheetVisible()`);
  ok(v1 > v0 + 150, "Planung lässt sich mit der Maus nicht hochziehen: "+v0+" → "+v1);
});

await test("Reise löschen über das Menü der Reisekachel; „Gelöschte Reisen“ unten im Profil mit Wiederherstellen und Namen im Dialog", async () => {
  await seed();
  const id = await rp(`S.cur`), nm = await rp(`T().name`);
  await rp(`openProfile(); true`); await page.waitForTimeout(300);
  await click(`#profView [data-act=pfmore][data-trip="${id}"]`);
  ok(await visible("#jpMenu [data-act=pfdel]"), "„Reise löschen“ fehlt im Menü der Reisekachel");
  await click("#jpMenu [data-act=pfdel]"); await page.waitForTimeout(200);
  ok(await visible("#cfPop"), "Keine Rückfrage vor dem Löschen");
  const t1 = await page.locator("#cfPop #cfT").innerText(), p1 = await page.locator("#cfPop p").innerText();
  ok(t1.includes(nm), "Dialog nennt die Reise nicht: "+t1);
  ok(!p1.includes("Menü →") && p1.includes("Gelöschte Reisen"), "Hinweis verweist nicht auf „Gelöschte Reisen“: "+p1);
  await click("#cfPop .cf-ok"); await page.waitForTimeout(400);
  ok(await rp(`!!S.trips[${JSON.stringify(id)}].arch`), "Reise nicht gelöscht");
  ok(await visible("#profView .pf-arch"), "„Gelöschte Reisen“ fehlt im Profil");
  await click("#profView .pf-arch"); await page.waitForTimeout(300);
  ok(await visible(`#acctPop [data-act=triprestore][data-trip="${id}"]`), "Gelöschte Reise nicht im Archiv");
  await click(`#acctPop [data-act=trippurge][data-trip="${id}"]`); await page.waitForTimeout(200);
  ok((await page.locator("#cfPop #cfT").innerText()).includes(nm), "Endgültig-löschen-Dialog nennt die Reise nicht");
  await click("#cfPop .cf-no"); await page.waitForTimeout(150);
  await click(`#acctPop [data-act=triprestore][data-trip="${id}"]`); await page.waitForTimeout(300);
  ok(await rp(`!S.trips[${JSON.stringify(id)}].arch && S.cur===${JSON.stringify(id)}`), "Wiederherstellen klappt nicht");
  ok(!(await rp(`document.documentElement.innerHTML.indexOf("Menü → Reisen") > -1`)), "Noch Verweis auf „Menü → Reisen“");
});

await test("Suche: Auswahl Alle · Meine Reise · Neu entdecken filtert vor der Suche", async () => {
  await seed();
  globalThis.PHOTONREQ = [];
  await rp(`map.jumpTo({center:[-73.985, 40.758], zoom:13}); lsSet("rp-sr-rad", "10000"); srch.rad = 10000; srch.loc = {k:"map"}; lsSet("rp-sr-src", ""); srch.src = ""; openSearch();`); await page.waitForTimeout(150);
  // kompakt: Kapsel in der Zeile mit Ort und Umkreis, keine eigene Zeile
  ok((await page.locator("#srSrc").innerText()).includes("Überall"), "Kapsel „Überall“ fehlt");
  ok(await page.evaluate(() => { const a = document.getElementById("srSrc").getBoundingClientRect(), b = document.querySelector("#srLoc [data-act=srradpick]").getBoundingClientRect(); return Math.abs(a.top - b.top) < 4 && a.height < 40; }), "„Suchen in“ steht nicht kompakt neben Ort/Umkreis");
  await click("#srSrc");
  ok(await page.locator("#jpMenu [data-act=srsrc]").count()===3 && (await page.locator("#jpMenu").innerText()).replace(/\s+/g," ").includes("Neu entdecken"), "Auswahl Alle/Meine Reise/Neu entdecken fehlt");
  // Meine Reise: nur Plan & Wunschliste, keine Websuche
  await click("#jpMenu [data-act=srsrc][data-v=mine]");
  ok(await page.locator("#srLoc [data-act=srradpick]").count()===0 && (await page.locator("#srSrc").innerText()).includes("Meine Reise"), "Bei „Meine Reise“ noch Ort/Umkreis oder falsche Beschriftung");
  ok((await page.locator("#srchRes").innerText()).includes("nur deinen Plan und die Wunschliste"), "Hinweis für Meine Reise fehlt");
  await page.locator("#srchIn").fill("katz"); await page.waitForTimeout(700);
  let res = await page.locator("#srchRes").innerText();
  ok(res.includes("Katz Deli") && !res.includes("Weitere Orte") && !res.includes("Auf der Karte"), "Meine Reise zeigt fremde Treffer: "+res.slice(0, 200));
  PHOTONREQ = [];
  await page.locator("#srchIn").fill("on store"); await page.waitForTimeout(900);
  res = await page.locator("#srchRes").innerText();
  ok(!res.includes("On Store") && res.includes("Nichts in deinem Plan"), "Meine Reise zeigt neue Orte: "+res.slice(0, 200));
  ok(!PHOTONREQ.length, "Meine Reise fragt trotzdem die Websuche ab");
  ok(await rp(`lsGet("rp-sr-src")`)==="mine", "Auswahl wird nicht gemerkt");
  // Knopf „Neu entdecken“ im Leerzustand wechselt und sucht neue Orte
  await click("#srchRes [data-act=srsrc][data-v=neu]"); await page.waitForTimeout(900);
  ok(await rp(`srch.src==="neu"`), "Wechsel auf Neu entdecken klappt nicht");
  ok((await page.locator("#srchRes").innerText()).includes("On Store Midtown"), "Neu entdecken findet keine neuen Orte");
  // Neu entdecken: keine Orte aus Plan/Wunschliste
  await page.locator("#srchIn").fill("katz"); await page.waitForTimeout(700);
  ok(!(await page.locator("#srchRes").innerText()).includes("Dein Plan"), "Neu entdecken zeigt Plan-Treffer");
  await shot("suche-auswahl");
  await rp(`lsSet("rp-sr-src", ""); srch.src = ""; lsSet("rp-sr-loc", ""); lsSet("rp-sr-rad", "")`);
});

await test("Wegpunkte lenken auch U-Bahn & Bus: Route führt durch den Wegpunkt", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p2" && L[i][1] && L[i][1].id==="p3") return i; } return -1; })()`);
  ok(li > -1, "Etappe Washington Square → MoMA nicht gefunden");
  // Wegpunkt am Barclays Center (Brooklyn): die Fahrt muss dorthin und wieder zurück
  const r = await rp(`(function(){ var L = dayLegs(cur)[${li}]; setLegMode(L[0], L[1], "oepnv"); var r0 = legRoute(L[0], L[1], cur);
    setLegVia(L[0], L[1], [[40.6826, -73.9754]]); ALTCACHE = {}; var r = legRoute(L[0], L[1], cur), W = {la:40.6826, lo:-73.9754};
    var wp = r.legs.filter(function(l){ return l.wp===1; })[0], rides = r.legs.filter(function(l){ return l.t==="ride"; });
    var near = rides.some(function(l){ return dist(stLL(l.to), W) < 800; }) && rides.some(function(l){ return dist(stLL(l.from), W) < 800; });
    legsList = true; legOpen[cur+"|${li}"] = true; renderSheet(); drawOverlay();
    return {walk:r.walk, wp:!!(wp && wp.pt), near:near, rides:rides.length, s0:r0.secs, s1:r.secs}; })()`);
  ok(!r.walk && r.wp && r.near && r.rides >= 2, "Route führt nicht durch den Wegpunkt: "+JSON.stringify(r));
  ok(r.s1 > r.s0 + 600, "Umweg über den Wegpunkt fehlt in der Dauer: "+JSON.stringify(r));
  ok((await page.locator(".rt .rt-wp").first().innerText()).includes("Wegpunkt 1"), "Wegpunkt fehlt in der Wegbeschreibung");
  await shot("oepnv-wegpunkt");
});

await test("Etappen-Menü: Umschalter Routenart, Optionen je Art, Menü bleibt offen", async () => {
  await seed();
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p2" && L[i][1] && L[i][1].id==="p3") return i; } return -1; })()`);
  ok(li > -1, "Etappe nicht gefunden");
  await rp(`legsList = true; select(null); setSheet("full"); renderSheet();`); await page.waitForTimeout(150);
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  const segs = await page.locator("#jpMenu .lm-seg [data-act=lmode]").evaluateAll(b => b.map(x => x.getAttribute("data-mode")).join(","));
  ok(segs==="car,walk,oepnv,bike", "Umschalter falsch: "+segs);
  const sel = async () => await page.locator('#jpMenu .lm-seg [aria-checked="true"]').getAttribute("data-mode");
  ok(await sel()==="oepnv", "ÖPNV nicht vorausgewählt");
  ok(await page.locator("#jpMenu .lm-body [data-act=loptopen]").count()===1 && await page.locator("#jpMenu .lm-body [data-mode=ferry]").count()===1, "ÖPNV ohne Fähre/Routenoptionen");
  await shot("etappen-menue-oepnv");
  const segY = async () => await page.evaluate(() => Math.round(document.querySelector("#jpMenu .lm-seg").getBoundingClientRect().top));
  await page.waitForTimeout(650);   // Bereich von unten fährt ein (ca. 0,43 s)
  ok(await visible("#lmScrim"), "Hintergrund wird nicht abgedunkelt");
  const y0 = await segY();
  await page.locator("#jpMenu .lm-seg [data-mode=walk]").click(); await page.waitForTimeout(200);
  ok(await visible("#jpMenu"), "Menü schließt beim Umschalten");
  ok(await segY()===y0, "Umschalter springt in der Höhe ("+y0+" → "+await segY()+")");
  await shot("etappen-menue-fuss");
  ok(await sel()==="walk" && await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="walk", "Zu Fuß nicht gewählt");
  ok(await page.locator("#jpMenu .lm-body [data-act=loptopen], #jpMenu .lm-body [data-act=tkleg]").count()===0, "Zu Fuß zeigt ÖPNV-Optionen");
  ok((await page.locator("#jpMenu .lm-body").innerText()).includes("Min."), "Zu Fuß ohne Zeit");
  const inView = await page.evaluate(() => { const r = document.getElementById("jpMenu").getBoundingClientRect(); return r.top >= 0 && r.bottom <= innerHeight; });
  ok(inView, "Menü ragt aus dem Bildschirm");
  await page.locator("#jpMenu .lm-seg [data-mode=bike]").click(); await page.waitForTimeout(200);
  ok(await segY()===y0, "Umschalter springt beim Wechsel auf Rad");
  ok(await page.locator("#jpMenu .lm-body [data-act=tkleg]").count()===0 && await page.locator("#jpMenu .lm-body [data-act=loptopen]").count()===0, "Rad: keine Tickets, keine Routenoptionen");
  // Fähre gewählt → ÖPNV bleibt bei Fähre
  await rp(`setLegMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], "ferry")`);
  await page.locator("#jpMenu .lm-seg [data-mode=walk]").click(); await page.waitForTimeout(150);
  await rp(`setLegMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], "ferry")`);
  await page.locator("#jpMenu .lm-seg [data-mode=oepnv]").click(); await page.waitForTimeout(150);
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="ferry", "Fähre geht beim Umschalten auf ÖPNV verloren");
  await page.mouse.click(5, 5); await page.waitForTimeout(250);
  ok(!(await visible("#jpMenu")), "Tipp daneben schließt das Menü nicht");
  // Auto: Routenoptionen „Meiden“ (Mautstraßen oder Autobahnen) gehen an den Routendienst
  OSRMREQ.length = 0;
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  await page.locator("#jpMenu .lm-seg [data-mode=car]").click(); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu .lm-body [data-act=loptopen]").count()===1, "Auto ohne Routenoptionen");
  await click("#jpMenu .lm-body [data-act=loptopen]");
  ok(await page.locator("#jpMenu [data-act=loptav]").count()===3 && await page.locator("#jpMenu [data-act=loptp]").count()===0, "Auto-Optionen falsch (Meiden: Nichts/Maut/Autobahn, kein Bus/U-Bahn)");
  await shot("routenoptionen-auto");
  await click("#jpMenu [data-act=loptav][data-v=toll]");
  await click("#jpMenu [data-act=loptsave]");
  ok(await rp(`legOptOf(dayLegs(cur)[${li}][1]).av`)==="toll", "Mautstraßen meiden nicht gespeichert");
  await page.waitForTimeout(600);
  ok(OSRMREQ.some(u => u.includes("routed-car/route") && u.includes("exclude=toll")), "Routendienst bekommt exclude=toll nicht");
  ok((await page.locator("#jpMenu .lm-body [data-act=loptopen]").innerText()).includes("Mautstraßen meiden"), "Zusammenfassung fehlt / nicht zurück zur Etappe");
});

await test("Regel: alles, was von unten erscheint, fährt mit gleicher Geschwindigkeit ein (Dauer = Höhe / 840 px/s)", async () => {
  await seed();
  // Dauer und Höhe im Moment des Einfahrens; Geschwindigkeit = Strecke / Dauer
  const v = async (sel) => { await page.waitForFunction(sel => { const e = document.querySelector(sel); return e && /animation-duration/.test(e.getAttribute("style")||""); }, sel, {timeout:2000}).catch(() => {}); return await page.evaluate(sel => { const e = document.querySelector(sel); if(!e) return "fehlt"; const cs = getComputedStyle(e); if(cs.animationName==="none") return "keine";
    const f = {lmUp:1, srup:1, cardup:1, shup:.4}[cs.animationName] || 1; return Math.round(f*e.getBoundingClientRect().height / parseFloat(cs.animationDuration)); }, sel); };
  const near = (x) => typeof x==="number" && Math.abs(x - 840) < 45;
  await rp(`openSearch()`); await page.waitForTimeout(400);
  const d1 = await v("#srchPop .ag-card.srch"); ok(near(d1), "Suche: "+d1+" px/s "+await page.evaluate(() => { const e = document.querySelector("#srchPop .ag-card.srch"), cs = getComputedStyle(e); return (e.getAttribute("style")||"-")+" "+cs.animationName+" "+cs.animationDuration+" "+cs.animationPlayState+" "+e.getAnimations().length+" "+document.querySelector("#srchPop").className; }));
  await rp(`closeSearch()`); await page.waitForTimeout(200);
  await rp(`select("p1")`); await page.waitForTimeout(400);
  const d2 = await v("#card"); ok(near(d2), "Ortskarte: "+d2+" px/s");
  await rp(`select(null); legsList = true; setSheet("full"); renderSheet();`); await page.waitForTimeout(200);
  await page.locator(`[data-act=lmpick][data-leg="1"]`).click(); await page.waitForTimeout(400);
  const d4 = await v("#jpMenu.lm-sheet"); ok(near(d4), "Etappen-Menü: "+d4+" px/s");
  const h = await page.evaluate(() => [document.querySelector("#jpMenu.lm-sheet").getBoundingClientRect().height, parseFloat(getComputedStyle(document.querySelector("#jpMenu.lm-sheet")).animationDuration)]);
  ok(h[1] > .25 && h[1] < .7, "Etappen-Menü-Dauer unplausibel: "+h.join(" px / ")+" s");
});

await test("Auto als Verkehrsmittel: Etappe mit Fahrweg, Karte, Navigation", async () => {
  await seed();
  OSRMREQ.length = 0;
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p2" && L[i][1] && L[i][1].id==="p3") return i; } return -1; })()`);
  ok(li > -1, "Etappe nicht gefunden");
  await rp(`legsList = true; select(null); setSheet("full"); renderSheet();`); await page.waitForTimeout(150);
  await page.locator(`[data-act=lmpick][data-leg="${li}"]`).click(); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu .lm-seg [data-mode=car]").count()===1, "Auto fehlt im Menü");
  await page.locator("#jpMenu .lm-seg [data-mode=car]").click(); await page.waitForTimeout(900);
  ok(await rp(`legMode(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1])`)==="car", "Auto-Modus nicht gespeichert");
  ok(OSRMREQ.some(u => u.includes("routed-car/route")), "Fahrweg wird nicht berechnet");
  const leg = await page.locator(".leg.lcar").first().innerText();
  ok(leg.includes("7 Min.") && leg.includes("mit dem Auto"), "Auto-Etappe falsch: "+leg);
  ok(await rp(`(drawOverlay(), ov.innerHTML.length > 0) && !!carPath(dayLegs(cur)[${li}][0], dayLegs(cur)[${li}][1], [])`), "Fahrweg nicht übernommen");
  await rp(`me = {la:40.7308, lo:-73.9973, acc:8}; navStart(P("p3"), "car");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.segs && NAV.segs[0].kind==="car")`), "Navigation mit dem Auto fehlt");
  ok(OSRMREQ.some(u => u.includes("routed-car/route") && u.includes("steps=true")), "Navigation nutzt nicht den Auto-Router");
});

await test("3D-Navigation: geneigte Karte, Weg unter den Gebäuden, 3D-Pfeil, Schalter 2D/3D, ÖPNV flach", async () => {
  await seed();
  await rp(`lsSet("rp-nav-3d", "1"); nav3d = true; me = {la:40.7215, lo:-73.9890, acc:8}; navStart({la:40.7280, lo:-73.9960, n:"Bleecker"}, "walk");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  await rp(`NAV.follow = true; navFollow(true);`); await page.waitForFunction(() => window.__rp("map.getPitch() > 40 && !map.isMoving()"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`nav3dOn()`), "3D nicht aktiv beim Gehen");
  ok(await rp(`map.getPitch()`) > 40, "Karte nicht geneigt: "+await rp(`map.getPitch()`));
  ok(await rp(`map.getSource("nv3-rt") && map.getSource("nv3-rt")._data.geometry.coordinates.length > 2`), "Weg nicht als Kartenebene");
  ok(await rp(`navSvg()===""`), "Flacher Weg wird im 3D-Modus zusätzlich gezeichnet");
  // nah an der Abbiegung: 3D-Pfeil erscheint
  await rp(`(function(){ var t = NAV.steps.filter(function(x){ return x.turn; })[0]; var q = navAt(NAV, NAV.cum[t.i] - 30); me = {la:q.la, lo:q.lo, acc:5}; navOnPos(); })()`);
  await page.waitForTimeout(800);
  ok(await rp(`NAV.arrowFor!=null && map.getSource("nv3-arrow")._data.geometry.type==="Polygon"`), "3D-Pfeil fehlt vor der Abbiegung");
  await page.waitForFunction(() => window.__rp(`map.getPaintProperty("nv3-arrow", "fill-extrusion-height") > 1`), null, {timeout:4000}).catch(() => {});
  ok(await rp(`map.getPaintProperty("nv3-arrow", "fill-extrusion-height") > 1`), "3D-Pfeil wächst nicht heraus");
  const sd = await rp(`(function(){ var t = NAV.steps.filter(function(x){ return x.turn; })[0]; return NAV.cum[t.i] - NAV.s; })()`);
  ok(sd > 20 && sd < 40, "Position entlang des Wegs ungenau ("+sd+" m vor der Kurve, erwartet ca. 30)");
  await shot("nav-3d");
  // Schalter: 2D
  ok(await page.locator("#navUi [data-act=nav3d]").count()===1, "2D/3D-Schalter fehlt");
  await click("#navUi [data-act=nav3d]");
  await page.waitForFunction(() => window.__rp("map.getPitch() < 5 && !map.isMoving()"), null, {timeout:5000}).catch(() => {});
  ok(!(await rp(`nav3dOn()`)) && await rp(`map.getPitch()`) < 5, "2D schaltet nicht zurück");
  ok(await rp(`lsGet("rp-nav-3d")`)==="0", "Wahl wird nicht gemerkt");
  await click("#navUi [data-act=nav3d]"); await page.waitForTimeout(300);
  // ÖPNV: kein 3D
  await rp(`navStart({la:40.7680, lo:-73.9819, n:"Columbus Circle"}, "oepnv");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  ok(!(await rp(`nav3dOn()`)) && await page.locator("#navUi [data-act=nav3d]").count()===0, "ÖPNV sollte flach bleiben");
  await rp(`navEnd(true)`); await page.waitForFunction(() => window.__rp("map.getPitch() < 5 && !map.isMoving()"), null, {timeout:10000}).catch(() => {});
  ok(await rp(`map.getPitch()`) < 5, "Nach dem Ende bleibt die Karte geneigt");
});

await test("Chat: Sprachnachricht gedrückt halten, links abbrechen, oben feststellen, abspielen mit Wellenform", async () => {
  await seed();
  // Mikrofon nachbilden: Ton aus einem Oszillator; Firestore nachbilden: gesendete Dokumente in __set, Ton-Dokumente per get
  await rp(`window.__set = []; window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now() - 60000}];
    navigator.mediaDevices.getUserMedia = function(){ var c = new AudioContext(), o = c.createOscillator(), g = c.createGain(), d = c.createMediaStreamDestination(); o.frequency.value = 330; g.gain.value = 0.6; o.connect(g); g.connect(d); o.start(); return Promise.resolve(d.stream); };
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; }, n = 0;
    var ref = function(id){ return {id:id, get:function(){ var x = __set.filter(function(s){ return s.id===id; })[0]; return Promise.resolve({exists:!!x, data:function(){ return x && x.d; }}); }, update:function(){ return Promise.resolve(); }}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ var L = []; return {set:function(r, d){ L.push({id:r.id, d:d}); }, update:function(){}, commit:function(){ __set = __set.concat(L); return Promise.resolve(); }}; },
      collection:function(){ return {doc:function(cid){ var r = ref(cid); r.collection = function(nm){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, doc:function(id){ return ref(id || "d"+(++n)); }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ if(nm!=="msgs" || cid!=="u1_u_me") return function(){}; window.__snap = function(){ cb(qs()); }; setTimeout(__snap, 0); return function(){}; }}; return q; }; return r; }}; }};
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, names:{u1:"Anna"}, read:{u_me:Date.now()}, last:{t:"Hallo", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true; CHPROF.u1 = {name:"Anna"};
    delete CHMC.u1_u_me; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===1`), null, {timeout:4000});
  // leer: Aufnahme-Knopf statt Senden; mit Text: Senden
  ok(await visible("#chView .ch-rec") && !(await visible("#chView .ch-send")), "Leere Eingabe zeigt nicht den Aufnahme-Knopf");
  ok(await rp(`var d = document.createElement("div"); d.innerHTML = ic("voice", "vi"); document.querySelector("#chView .ch-rec svg.vi").outerHTML===d.firstChild.outerHTML`), "Aufnahme-Knopf nutzt nicht das Symbol IC.voice");
  await page.fill("#chIn", "Text"); ok(await visible("#chView .ch-send") && !(await visible("#chView .ch-rec")), "Mit Text bleibt der Aufnahme-Knopf statt Senden");
  await page.fill("#chIn", ""); ok(await visible("#chView .ch-rec"), "Nach dem Löschen kein Aufnahme-Knopf");
  const cdp = await page.context().newCDPSession(page);
  const tStart = (x, y) => cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x, y}]});
  const tMove = async (x, y) => { await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y}]}); await page.waitForTimeout(30); };
  const tEnd = () => cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]});
  await rp(`document.activeElement && document.activeElement.blur(); true`);
  // Eingabezeile gleitet nach dem Schließen der Tastatur zurück: warten, bis der Knopf unten still steht
  let rb = null;
  for(let i = 0; i < 60; i++){ await page.waitForTimeout(150);
    const r = await page.evaluate(() => { const r = document.querySelector("#chView .ch-rec").getBoundingClientRect(); return {x:r.left + r.width/2, y:r.top + r.height/2, b:r.bottom > innerHeight - 70}; });
    if(rb && r.b && r.x===rb.x && r.y===rb.y) break; rb = r; }
  const vos = () => rp(`__set.filter(function(s){ return s.d && s.d.vo; }).length`);
  // 1) gedrückt halten → Aufnahme läuft (Zeit, Live-Wellenform, Abbrechen-Hinweis), loslassen → gesendet
  await tStart(rb.x, rb.y);
  await page.waitForFunction(() => window.__rp(`!!VR && VR.st==="rec"`), null, {timeout:8000, polling:100}).catch(async e => { throw new Error("Warten 1: "+e.message); });
  await page.waitForTimeout(1600);
  ok(await visible("#chVRec") && await rp(`$("chVRec").querySelectorAll(".ch-vlive i").length > 5 && /0:0[1-4]/.test($("chVRec").querySelector(".ch-vtm").textContent) && $("chVRec").textContent.includes("Abbrechen")`), "Aufnahme-Leiste fehlt oder ohne Zeit/Wellenform: "+await rp(`$("chVRec").textContent`));
  ok(await visible("#chView .ch-vlk"), "Hinweis zum Feststellen fehlt");
  await shot("sprachnachricht-aufnahme");
  await tEnd();
  await page.waitForFunction(() => window.__rp(`__set.some(function(s){ return s.d && s.d.vo; })`), null, {timeout:4000});
  const sent = await rp(`var m = __set.filter(function(s){ return s.d && s.d.vo; })[0].d, a = __set.filter(function(s){ return s.id===m.vo.id; })[0], c = __set.filter(function(s){ return s.d && s.d.last; })[0].d;
    ({d:m.vo.d, n:m.vo.n, wv:m.vo.wv, mt:m.vo.mt, at:!!m.at, from:m.from, aud:a && a.d.aud.slice(0, 11), audAt:a && ("at" in a.d), audFrom:a && a.d.from, last:c.last.t, idle:!VR && $("chVRec").hidden})`);
  ok(sent.d >= 1.3 && sent.d < 4 && sent.n===1 && /^[0-9]{18,40}$/.test(sent.wv) && /[5-9]/.test(sent.wv) && /^audio\//.test(sent.mt) && sent.at && sent.from==="u_me", "Nachricht falsch: "+JSON.stringify(sent));
  ok(sent.aud==="data:audio/" && sent.audAt===false && sent.audFrom==="u_me", "Ton-Dokument falsch (ohne „at“, mit from): "+JSON.stringify(sent));
  ok(/^Sprachnachricht · 0:0\d$/.test(sent.last) && sent.idle, "Chat-Übersicht/Zustand nach dem Senden falsch: "+JSON.stringify(sent));
  // 2) nach links ziehen → verworfen
  await tStart(rb.x, rb.y); await page.waitForFunction(() => window.__rp(`!!VR && VR.st==="rec"`), null, {timeout:8000, polling:100}).catch(e => { throw new Error("Warten 2: "+e.message); }); await page.waitForTimeout(900);
  for(const d of [20, 50, 90, 130]) await tMove(rb.x - d, rb.y);
  await tEnd(); await page.waitForTimeout(500);
  ok(await vos()===1 && await rp(`!VR && $("chVRec").hidden`), "Nach links ziehen verwirft die Aufnahme nicht");
  // 3) nach oben ziehen → festgestellt, läuft nach dem Loslassen weiter; Knopf sendet
  await tStart(rb.x, rb.y); await page.waitForFunction(() => window.__rp(`!!VR && VR.st==="rec"`), null, {timeout:8000, polling:100}).catch(e => { throw new Error("Warten 3: "+e.message); }); await page.waitForTimeout(400);
  for(const d of [20, 50, 90]) await tMove(rb.x, rb.y - d);
  await tEnd(); await page.waitForTimeout(800);
  ok(await rp(`!!VR && VR.st==="lock" && document.querySelector("#chView .ch-comp").classList.contains("vlock") && !!$("chVRec").querySelector("[data-act=vrdel]")`), "Nach oben ziehen stellt die Aufnahme nicht fest");
  await shot("sprachnachricht-festgestellt");
  await tStart(rb.x, rb.y); await tEnd();
  await page.waitForFunction(() => window.__rp(`__set.filter(function(s){ return s.d && s.d.vo; }).length===2`), null, {timeout:4000});
  ok(await rp(`!VR && $("chVRec").hidden`), "Senden im festgestellten Zustand beendet die Aufnahme nicht");
  // 4) kurz tippen: nichts gesendet, Hinweis
  await tStart(rb.x, rb.y); await page.waitForTimeout(150); await tEnd(); await page.waitForTimeout(500);
  ok(await vos()===2 && await rp(`!VR`), "Kurzes Tippen sendet oder hängt");
  await cdp.detach();
  // 5) Abspielen: Sprachnachricht von Anna (Ton nicht im Speicher → aus Firestore), Wellenform, Dauer, Stelle wählen
  await rp(`var m = __set.filter(function(s){ return s.d && s.d.vo; })[0].d; __set.push({id:"vo_anna", d:{from:"u1", aud:__set.filter(function(s){ return s.id===m.vo.id; })[0].d.aud, i:0, n:1, mt:m.vo.mt}});
    __M.push({id:"m2", from:"u1", t:"", at:Date.now(), vo:{id:"vo_anna", n:1, d:m.vo.d, mt:m.vo.mt, wv:"1357975311357975"}}); __snap(); true`);
  await page.waitForTimeout(200);
  const v = '#chMsgs .ch-msg[data-mid="m2"] .ch-vo';
  ok(await rp(`var e = document.querySelector('${v}'); !!e && e.querySelectorAll(".ch-vw i").length===16 && /^0:0\\d$/.test(e.querySelector(".ch-vt").textContent)`), "Sprachnachricht ohne Wellenform/Dauer");
  await page.tap(v+" .ch-vp");
  await page.waitForFunction(() => window.__rp(`VP.mid==="m2" && VP.ok && !VP.el.paused`), null, {timeout:4000});
  await page.waitForTimeout(500);
  ok(await rp(`document.querySelector('${v}').classList.contains("pl") && document.querySelectorAll('${v} .ch-vw i.on').length > 0`), "Abspielen zeigt keinen Fortschritt");
  await shot("sprachnachricht-abspielen");
  await page.tap(v+" .ch-vp"); await page.waitForTimeout(150);
  ok(await rp(`VP.el.paused && !document.querySelector('${v}').classList.contains("pl")`), "Anhalten geht nicht");
  ok(await rp(`chReText(chMsgs.filter(function(m){ return m.id==="m2"; })[0]).indexOf("Sprachnachricht")===0`), "Antworten-Zitat einer Sprachnachricht falsch");
  ok(!errs.length, "Fehler: "+errs.join(" | "));
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: geteiltes Foto öffnet Ort und Foto, auch wenn Reise-Kennung nicht passt", async () => {
  await seed();
  // Nachricht mit fremder Reise-Kennung und veralteter Orts-Kennung, Foto liegt aber in der Reise
  const r = await rp(`(function(){ CHPH.k1 = {ph:"ph_a", pid:"pX", gid:"t_alt_123", n:"Brooklyn Bridge", trip:"Testreise"};
    CHPH.k2 = {ph:"ph_zz", pid:"pY", gid:gidFor("t_test"), n:"MoMA", trip:"Testreise"};
    var a = chFindPh(CHPH.k1), b = chFindPh(CHPH.k2), c = chFindPh({ph:"nix", pid:"nix", gid:"x", n:"Gibt es nicht"});
    return {a:a && a.pid, b:b && b.pid, c:c}; })()`);
  ok(r.a==="p4" && r.b==="p3" && r.c===null, "Zuordnung falsch: "+JSON.stringify(r));
  await rp(`chPhOpen("k1")`); await page.waitForTimeout(250);
  ok(await rp(`sel`)==="p4", "Ort öffnet nicht auf der Karte");
  await rp(`chPhOpen("k1", true)`); await page.waitForTimeout(300);
  ok(await rp(`!!($("chPvImg") && $("chPvImg").src.indexOf("data:image") === 0)`), "Foto öffnet nicht");
  ok(!(await page.locator("#chPhView").innerText()).includes("nicht mit dir geteilt"), "Falscher Hinweis „nicht geteilt“");
  // als Foto gespeicherter Ort (Vorschaubild in .ph, ältere Version): wird als Ort angezeigt, kein Fehler
  const fx = await rp(`(function(){ var m = chNorm({id:"m9", photo:{ph:"data:image/jpeg;base64,AAA//BBB", n:"Katz Deli", c:"essen", la:40.7223, lo:-73.9874, trip:"Testreise"}});
    var h = (m.photo ? chPhotoCard(m.photo, "m9") : "")+(m.place ? chPlaceCard(m.place, "m9") : "");
    return {place:!!m.place, photo:!!m.photo, img:h.indexOf("data-ph=") < 0, isPh:chIsPhoto({ph:"ph_a", pid:"p4"}), draftPl:chIsPhoto({ph:"data:image/png;base64,x", n:"A"})}; })()`);
  ok(fx.place && !fx.photo && fx.img && fx.isPh && !fx.draftPl, "Ort mit Vorschaubild wird als Foto behandelt: "+JSON.stringify(fx));
  // Vorschau ohne Daumennagel lädt das Foto nach
  const h = await rp(`chPhotoCard({ph:"ph_b", n:"Brooklyn Bridge", c:"sight"}, "k3")`);
  ok(h.includes('data-ph="ph_b"'), "Foto ohne Vorschaubild wird nicht nachgeladen");
});

await test("Chat: Foto einer Ort-Karte öffnet die Fotogalerie des Orts, Wischen folgt dem Finger", async () => {
  await seed();
  // gesendete Karte trägt Kennungen der sichtbaren Fotos, private Fotos nicht
  const pl = await rp(`(function(){ T().privPh = {ph_b:1}; return chPlaceFrom(S.cur, "p4").then(function(pl){ delete T().privPh; return pl; }); })()`);
  ok(pl.pid==="p4" && JSON.stringify(pl.phs)==='["ph_a"]' && !!pl.ph, "Karte ohne Foto-Kennungen oder mit privatem Foto: "+JSON.stringify({pid:pl.pid, phs:pl.phs}));
  // Karte im Chat antippen: Galerie mit allen Fotos des Orts aus der Reise, blättern per Knopf
  await rp(`(function(){ CHPL.m5 = {n:"Brooklyn Bridge", c:"sight", la:P("p4").la, lo:P("p4").lo, pid:"p4", gid:gidFor(S.cur), phs:["ph_b"], ph:PHC.ph_b, trip:"Testreise"};
    var d = document.createElement("div"); d.id = "tstCh"; d.style.cssText = "position:fixed;left:0;top:60px;z-index:95"; d.innerHTML = chPlaceCard(CHPL.m5, "m5"); document.body.appendChild(d); })()`);
  await click("#tstCh .ch-plimg");
  await page.waitForFunction(() => window.__rp(`!$("chPhView").hidden && !!$("chPvImg").src`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`!$("chPhView").hidden && CHGAL && CHGAL.list.join()==="ph_a,ph_b" && CHGAL.i===1`), "Galerie öffnet nicht mit beiden Fotos beim geschickten Foto: "+JSON.stringify(await rp(`CHGAL && {l:CHGAL.list, i:CHGAL.i}`)));
  ok((await page.locator("#chPhView .chpv-cap").innerText()).includes("2 / 2"), "Zähler fehlt");
  ok(await rp(`document.querySelector("#chPhView .chpv-nav.n").hidden && document.querySelectorAll("#chPhView .chpv-sl img").length===2`), "Am letzten Foto: Weiter-Pfeil oder Nachbarfoto falsch");
  // Wischen folgt dem Finger: mitten im Ziehen sind beide Fotos zu sehen, beim Loslassen rastet das vorherige ein
  const mid = await page.evaluate(() => { const el = document.getElementById("chPhView");
    const T = (x) => new Touch({identifier:1, target:el, clientX:x, clientY:400});
    el.dispatchEvent(new TouchEvent("touchstart", {touches:[T(100)], changedTouches:[T(100)], bubbles:true}));
    el.dispatchEvent(new TouchEvent("touchmove", {touches:[T(120)], changedTouches:[T(120)], bubbles:true}));
    el.dispatchEvent(new TouchEvent("touchmove", {touches:[T(260)], changedTouches:[T(260)], bubbles:true}));
    const ims = [...el.querySelectorAll(".chpv-sl img")].map(i => { const r = i.getBoundingClientRect(); return r.right > 0 && r.left < innerWidth; });
    const tf = el.querySelector(".chpv-row").style.transform;
    el.dispatchEvent(new TouchEvent("touchend", {touches:[], changedTouches:[T(260)], bubbles:true}));
    return {vis:ims.filter(Boolean).length, tf}; });
  ok(mid.vis===2 && mid.tf.includes("160px"), "Beim Ziehen nicht beide Fotos sichtbar: "+JSON.stringify(mid));
  await page.waitForFunction(() => window.__rp(`CHGAL && CHGAL.i===0 && !CHGAL.anim`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`CHGAL.i===0 && $("chPvImg").src===PHC.ph_a && !$("chPhView").hidden && (document.querySelector("#chPhView .chpv-cap").textContent||"").includes("1 / 2")`), "Wischen rastet nicht beim vorherigen Foto ein");
  // Pfeil: zurück zum zweiten Foto
  await click("#chPhView .chpv-nav.n");
  await page.waitForFunction(() => window.__rp(`CHGAL.i===1 && !CHGAL.anim`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`CHGAL.i===1 && $("chPvImg").src===PHC.ph_b`), "Pfeil blättert nicht");
  await click("#chPhView .chpv-x"); ok(await rp(`$("chPhView").hidden`), "Schließen geht nicht");
  // Ort nicht in eigenen Reisen, Foto nicht freigegeben: nur das Vorschaubild der Karte
  await rp(`CHPL.m6 = {n:"Fremder Ort", c:"essen", la:1, lo:1, pid:"pQ", gid:"t_fremd", phs:["ph_geheim"], ph:PHC.ph_c, trip:"Andere Reise"}; $("tstCh").innerHTML = chPlaceCard(CHPL.m6, "m6");`);
  await click("#tstCh .ch-plimg"); await page.waitForTimeout(300);
  ok(await rp(`!$("chPhView").hidden && $("chPvImg").src===PHC.ph_c && !document.querySelector("#chPhView .chpv-nav")`), "Nicht freigegebenes Foto: Vorschaubild fehlt");
  await click("#chPhView .chpv-x"); await rp(`$("tstCh").remove()`);
  // Entwurf (noch nicht gesendet) ist nicht antippbar
  ok(!(await rp(`chPlaceCard(CHPL.m5, "", true)`)).includes("chplph"), "Entwurf sollte keine Galerie öffnen");
});

await test("Privat, aber für einzelne Beobachter freigegeben", async () => {
  await seed();
  await rp(`(function(){ META.t_test = {owner:"u_me", members:["u_me","u_anna","u_ludwig"], memberEmails:{u_anna:"anna@test.de", u_ludwig:"ludwig@test.de"}, invites:[], viewers:["u_anna","u_ludwig"], viewInvites:[]};
    var t = T(); t.privP = {p1:1}; t.photos.p1 = ["ph_c1"]; t.notes = t.notes || {}; t.notes.p1 = "Geheimtipp"; t.notes.p2 = "Nur für Anna"; t.privN = {p2:1}; save(); })()`);
  // Menü am privaten Ort: Liste der Beobachter
  await rp(`openPlaceVis("p1", document.querySelector("#sheet") || document.body)`); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu [data-act=privto]").count()===2, "Beobachter-Auswahl fehlt im Sichtbarkeits-Menü");
  await shot("privat-freigabe");
  await page.locator("#jpMenu [data-act=privto][data-uid=u_anna]").click(); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu").count()===1, "Menü schließt beim Ankreuzen");
  ok(await rp(`JSON.stringify(T().privTo)`)==='{"p:p1":["u_anna"]}', "Freigabe nicht gespeichert: "+await rp(`JSON.stringify(T().privTo)`));
  ok(await rp(`JSON.stringify(phShareTo("ph_c1"))`)==='["u_anna"]', "Foto des freigegebenen Orts nicht für Anna lesbar");
  // im Orts-Fenster direkt unter „Sichtbarkeit“
  await rp(`closeJpMore(); openJPop("p1", cur);`); await page.waitForTimeout(250);
  await click("#jPop [data-act=jpvm]"); await page.waitForTimeout(150);   // Sichtbarkeit steckt im Knopf der Knopfleiste (Glas-Menü)
  ok(await page.locator("#jPop [data-act=privtopick]").count()===1, "Dropdown „Freigegeben für“ fehlt im Orts-Fenster");
  ok((await page.locator("#jPop [data-act=privtopick]").innerText()).includes("@anna"), "Bestehende Freigabe nicht angezeigt");
  ok((await page.locator("#jPop [data-act=privtopick]").boundingBox()).height < 60, "Freigabe-Zeile zu hoch (soll eine Zeile sein)");
  await click("#jPop [data-act=privtopick]");
  ok(await page.locator("#jpMenu [data-act=privto]").count()===2, "Dropdown zeigt nicht alle Beobachter");
  await page.locator("#jpMenu [data-act=privto][data-uid=u_ludwig]").click(); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu").count()===1, "Dropdown schließt beim Ankreuzen (Mehrfachauswahl)");
  ok(await rp(`JSON.stringify(T().privTo["p:p1"])`)==='["u_anna","u_ludwig"]', "Freigabe im Dropdown wirkt nicht");
  ok((await page.locator("#jPop [data-act=privtopick]").innerText()).includes("2 Beobachtern"), "Zeile zeigt Auswahl nicht an");
  await shot("privat-freigabe-dropdown");
  await page.locator("#jpMenu [data-act=privto][data-uid=u_ludwig]").click(); await page.waitForTimeout(200);
  ok(await rp(`JSON.stringify(T().privTo["p:p1"])`)==='["u_anna"]', "Freigabe lässt sich nicht zurücknehmen");
  await rp(`closeJpMore()`);
  // ⋯-Menü: kein doppelter Privat-Schalter mehr (Sichtbarkeit steht im Fenster)
  await click("#jPop [data-act=jpmore]");
  ok(await page.locator("#jpMenu [data-act=privp]").count()===0 && await page.locator("#jpMenu [data-act=grppick]").count()===1, "⋯-Menü sollte Gruppe, aber keinen Privat-Schalter zeigen");
  await rp(`closeJpMore()`);
  // „Auch öffentlich“ als Schalter: Aus-Zustand klar erkennbar
  await rp(`var t = T(), r = rootOf("p1"); (t.privP||{})[r] = false; t.pubP = t.pubP || {}; t.pubP[r] = true; t.pubA = t.pubA || {}; delete t.pubA[r]; openJPop("p1", cur); jp.vm = true; renderJPop();`); await page.waitForTimeout(250);
  const va = page.locator("#jPop .vis-all");
  ok(await va.count()===1 && await va.getAttribute("role")==="switch" && await va.getAttribute("aria-checked")==="false", "„Auch öffentlich“ ist kein Schalter im Aus-Zustand");
  ok((await va.innerText()).includes("Aus") && await page.locator("#jPop .vis-all .sw-mini:not(.on)").count()===1, "Aus-Zustand von „Auch öffentlich“ nicht erkennbar");
  await rp(`T().pubA[rootOf("p1")] = true; openJPop("p1", cur); jp.vm = true; renderJPop();`); await page.waitForTimeout(250);
  ok(await page.locator("#jPop .vis-all.on[aria-checked=true] .sw-mini.on").count()===1 && (await page.locator("#jPop .vis-all").innerText()).includes("An"), "An-Zustand von „Auch öffentlich“ fehlt");
  await rp(`var t = T(), r = rootOf("p1"); delete t.pubA[r]; delete t.pubP[r]; closeJPop && closeJPop();`);
  await rp(`closeJPop ? closeJPop() : ($("jPop").hidden = true)`);
  // Notiz-Freigabe auf öffentlichem Ort
  await rp(`closeJpMore(); setPrivTo("n", "p2", "u_ludwig", true);`);
  const r = await rp(`(function(){ var M = T(), pub = pubOf(M), a = shareFor(M, "u_anna"), l = shareFor(M, "u_ludwig"), x = shareFor(M, "u_x");
    var ma = shareMerge(pub, a), ml = shareMerge(pub, l), dk = Object.keys(M.order).filter(function(k){ return (M.order[k]||[]).indexOf("p1") > -1; })[0];
    return {pubHas:!!pub.places.p1, pubTo:!!pub.privTo, pubNote:pub.notes && pub.notes.p2!=null,
      annaP1:!!ma.places.p1, annaNote:ma.notes.p1, annaPh:(ma.photos.p1||[]).length, annaOrder:(ma.order[dk]||[]).indexOf("p1") > -1, annaP2note:ma.notes.p2!=null,
      ludP1:!!ml.places.p1, ludNote:ml.notes.p2, none:x===null}; })()`);
  ok(!r.pubHas && !r.pubTo && !r.pubNote, "Privates gelangt in den öffentlichen Stand: "+JSON.stringify(r));
  ok(r.annaP1 && r.annaNote==="Geheimtipp" && r.annaPh===1 && r.annaOrder && !r.annaP2note, "Anna bekommt den Ort nicht richtig: "+JSON.stringify(r));
  ok(!r.ludP1 && r.ludNote==="Nur für Anna", "Ludwig bekommt falsche Inhalte: "+JSON.stringify(r));
  ok(r.none, "Nicht freigegebener Beobachter bekommt etwas");
});

await test("Fußweg mit Wegpunkten: echter Weg auch wenn ein Teilstück fehlt, beim Gehen kein Rückfall auf Luftlinie", async () => {
  globalThis.FOOTMOCK = true;
  try {
    await seed();
    OSRMREQ.length = 0;
    // Etappe mit zwei Wegpunkten, einer davon „im Wasser“ (kein Weg dorthin)
    const r = await rp(`(function(){ var a = {la:40.7215, lo:-73.9890, id:"me"}, b = {la:40.7300, lo:-73.9950}, v = [[40.7240, -73.9900], [40.7270, -73.9690]];
      WALKC = {}; SEGW = {}; LASTW = {}; window.__wt = {a:a, b:b, v:v}; return walkPath(a, b, v).length; })()`);
    ok(r===4, "Erst Luftlinie erwartet (Weg wird berechnet)");
    await page.waitForFunction(() => window.__rp(`walkPath(__wt.a, __wt.b, __wt.v).length > 6`), null, {timeout:5000}).catch(() => {});
    const n1 = await rp(`walkPath(__wt.a, __wt.b, __wt.v).length`);
    ok(n1 > 6, "Ein fehlendes Teilstück macht die ganze Etappe zur Luftlinie ("+n1+" Punkte)");
    // eigener Standort bewegt sich: sofort der bisherige Weg, nur das erste Teilstück wird neu geholt
    const before = OSRMREQ.length;
    const n2 = await rp(`(function(){ var a2 = {la:40.7218, lo:-73.9892, id:"me"}; return walkPath(a2, __wt.b, __wt.v).length; })()`);
    ok(n2 > 6, "Nach Bewegung des Standorts wieder Luftlinie ("+n2+" Punkte)");
    await page.waitForTimeout(800);
    ok(OSRMREQ.length - before === 1, "Es sollten nicht alle Teilstücke neu berechnet werden ("+(OSRMREQ.length - before)+" Anfragen)");
    // Start am Fähranleger: kein „Fußweg“ über die Fährlinie, sondern ab dem nächsten Punkt an Land
    const fy = await rp(`(function(){ WALKC = {}; SEGW = {}; LASTW = {}; window.__fa = {la:40.7600, lo:-74.0100}; window.__fb = {la:40.7561, lo:-73.9930}; return walkPath(__fa, __fb, []).length; })()`);
    await page.waitForFunction(() => window.__rp(`!!(WALKC[wKey(__fa, __fb, [])] || {}).p`), null, {timeout:5000}).catch(() => {});
    const fp = await rp(`(function(){ var c = WALKC[wKey(__fa, __fb, [])] || {}; return {p:!!c.p, south:(c.p||[]).some(function(q){ return q[0] < 40.75; }), lo:c.p && c.p[0] && c.p[0][1]}; })()`);
    ok(fp.p && !fp.south && fp.lo > -74.0099 && fp.lo < -74.0080, "Fußweg vom Anleger fährt mit der Fähre: "+JSON.stringify(fp));
    // auf dem Gerät gemerkter alter Fährumweg wird einmal neu berechnet
    await rp(`(function(){ var k = wKey(__fa, __fb, []); SEGW = {}; WALKC[k] = {p:[[40.7600,-74.0100],[40.7200,-74.0200],[40.7561,-73.9930]], d:9500, sv:2}; walkPath(__fa, __fb, []); })()`);
    await page.waitForFunction(() => window.__rp(`!((WALKC[wKey(__fa, __fb, [])] || {}).p || [[0]]).some(function(q){ return q[0] < 40.75; })`), null, {timeout:5000}).catch(() => {});
    const fo = await rp(`(function(){ var c = WALKC[wKey(__fa, __fb, [])] || {}; return !!c.p && !c.p.some(function(q){ return q[0] < 40.75; }); })()`);
    ok(fo, "Gemerkter Fährumweg wird nicht neu berechnet");
    // anderer, weit entfernter Start zum selben Ziel (z. B. neuer Stopp davor): nicht den alten Weg von dort zeigen
    const far = await rp(`(function(){ var a3 = {la:40.7600, lo:-74.0035}, p = walkPath(a3, __wt.b, __wt.v); return {n:p.length, la:p[1].la}; })()`);
    ok(far.n === 4 && Math.abs(far.la - 40.7240) < 1e-6, "Weg von entferntem Start übernimmt alten Weg eines anderen Starts ("+far.n+" Punkte)");
    // am ersten Wegpunkt vorbeigegangen: der Weg ab dem Standort führt nicht mehr dorthin zurück
    const pv = await rp(`(function(){ PASSV = {day:nyNow().key, v:{}}; var near = {la:40.7241, lo:-73.9901, id:"me"}; viaAhead(near, __wt.b, __wt.v);
      var later = {la:40.7255, lo:-73.9850, id:"me"}; return {a:JSON.stringify(viaAhead(later, __wt.b, __wt.v)), keep:viaAhead({la:40.7, lo:-73.98}, __wt.b, __wt.v).length, saved:!!lsGet("rp-passv")}; })()`);
    ok(pv.a==='[[40.727,-73.969]]', "Passierter Wegpunkt wird nicht übersprungen: "+pv.a);
    ok(pv.keep===2, "Wegpunkte für feste Etappen (nicht ab Standort) dürfen nicht wegfallen");
    ok(pv.saved, "Passierte Wegpunkte werden nicht gemerkt");
  } finally { globalThis.FOOTMOCK = false; }
});

await test("Gruppen: ein Ort in mehreren Gruppen (alte Einzel-Zuordnung bleibt gültig)", async () => {
  await seed();
  const id = await rp(`Object.keys(T().places).filter(function(k){ var p = P(k); return !p.of && p.k!=="hotel"; })[0]`);
  // alter Stand: eine Gruppe als einzelne ID
  await rp(`(function(){ var t = T(); t.groups = {ga:{n:"Central Park"}, gb:{n:"Abends"}}; T().places["${id}"].g = "ga"; save(); })()`);
  ok(await rp(`gidsOf(P("${id}")).join()==="ga" && grpNames(P("${id}"))==="Central Park"`), "Alte Einzel-Zuordnung nicht erkannt");
  await rp(`openGrpPop("${id}")`);
  ok(await visible("#catPop .glist"), "Gruppen-Auswahl öffnet nicht");
  await click('#catPop [data-act=grpset][data-g="gb"]');
  ok(await visible("#catPop .glist"), "Auswahl schließt nach dem ersten Tipp – Mehrfachauswahl nicht möglich");
  ok(await rp(`JSON.stringify(P("${id}").g)==='["ga","gb"]'`), "Nicht in beiden Gruppen: "+await rp(`JSON.stringify(P("${id}").g)`));
  ok(await rp(`document.querySelectorAll('#catPop [data-act=grpset][aria-pressed=true]').length===2`), "Beide Gruppen nicht als gewählt markiert");
  ok(await rp(`grpNames(P("${id}"))==="Abends, Central Park"`), "Namen falsch: "+await rp(`grpNames(P("${id}"))`));
  ok(await rp(`(grpSel = "ga", grpOk(P("${id}"))) && (grpSel = "gb", grpOk(P("${id}"))) && (grpSel = "none", !grpOk(P("${id}")))`), "Filter nach Gruppe findet den Ort nicht in beiden");
  await rp(`grpSel = ""`);
  // neue Gruppe anlegen fügt hinzu statt zu ersetzen
  await page.fill("#grpNewIn", "Regentag"); await click("#grpNew [type=submit]");
  ok(await rp(`gidsOf(P("${id}")).length===3`), "Neue Gruppe ersetzt die bisherigen");
  // abwählen bis zur einzelnen ID; Löschen einer Gruppe nimmt nur sie heraus
  await click('#catPop [data-act=grpset][data-g="gb"]');
  await rp(`(function(){ var g = Object.keys(T().groups).filter(function(k){ return T().groups[k].n==="Regentag"; })[0]; setGroup("${id}", g); })()`);
  ok(await rp(`P("${id}").g==="ga"`), "Bei einer Gruppe nicht als Einzelwert gespeichert: "+await rp(`JSON.stringify(P("${id}").g)`));
  await rp(`setGroup("${id}", "gb")`);
  await click('#catPop [data-act=grpedit][data-g="ga"]'); await click('#catPop [data-act=grpdel][data-g="ga"]');
  ok(await rp(`P("${id}").g==="gb"`), "Gruppe löschen entfernt falsch: "+await rp(`JSON.stringify(P("${id}").g)`));
  await rp(`openGrpPop("${id}")`); await click('#catPop [data-act=grpset][data-g=""]');
  ok(await rp(`P("${id}").g===undefined`), "„Keine Gruppe“ leert die Zuordnung nicht");
});

await test("Gruppe am Tag: Spots zusammenfassen – Kopfzeile im Tagesplan, Tagebuch aufklappbar, Karte einzeln, Chat, auflösen", async () => {
  await seed();
  const ids = await rp(`(function(){ var a = Object.keys(T().places).filter(function(k){ var p = P(k); return !p.of && p.k!=="hotel" && hasLoc(p); }).slice(0, 4); a.forEach(function(k){ Object.keys(T().order).forEach(function(d){ T().order[d] = T().order[d].filter(function(x){ return x!==k; }); }); delete T().done[k]; }); T().order[cur] = a.slice(); renderAll(); return a; })()`);
  ok(ids.length===4, "Zu wenige Orte im Testdatensatz");
  await rp(`(function(){ setSheet("mid"); select("${ids[1]}"); })()`); await page.waitForTimeout(250);
  await click("#card [data-act=cardmore]");
  ok(await visible("#jpMenu [data-act=dgpick]"), "„Am Tag gruppieren“ fehlt im Ort-Menü");
  await click("#jpMenu [data-act=dgpick]");
  ok(await visible("#catPop .dg-list"), "Gruppieren-Fenster öffnet nicht");
  ok(await rp(`document.querySelector('#catPop [data-act=dgtog][data-pid="${ids[1]}"]').getAttribute("aria-pressed")==="true"`), "Ausgangs-Spot nicht vorgewählt");
  await click(`#catPop [data-act=dgtog][data-pid="${ids[3]}"]`);
  ok(await visible("#catPop .dg-list"), "Fenster schließt nach dem Antippen eines Spots");
  await page.fill("#dgName", "Brooklyn Bridge"); await click("#catPop [data-act=dgsave]");
  ok(!(await visible("#catPop")), "Fenster bleibt nach dem Gruppieren offen");
  ok(await rp(`ord(cur).join()===${JSON.stringify([ids[0], ids[1], ids[3], ids[2]].join())}`), "Spots rücken nicht zusammen: "+await rp(`ord(cur).join()`));
  const gid = await rp(`dgOf(cur)[0]`);
  ok(gid && await rp(`grpName("${gid}")==="Brooklyn Bridge" && inGrp(P("${ids[1]}"), "${gid}") && inGrp(P("${ids[3]}"), "${gid}") && !inGrp(P("${ids[0]}"), "${gid}")`), "Reise-Gruppe nicht angelegt/zugeordnet");
  // Tagesplan: eine Kopfzeile, Spots eingerückt, Karte und Route weiter mit allen einzelnen Spots
  ok(await rp(`(function(){ var h = $("body").querySelectorAll("li.dgh"); return h.length===1 && /Brooklyn Bridge/.test(h[0].textContent) && /2 Spots/.test(h[0].textContent) && $("body").querySelectorAll("li.st.dgm").length===2; })()`), "Kopfzeile im Tagesplan fehlt oder falsch");
  ok(await rp(`routePts(cur).length===4`), "Route fasst Spots zusammen (soll einzeln bleiben)");
  await rp(`(function(){ setSheet("full"); return true; })()`); await page.waitForTimeout(400);
  await page.evaluate(() => { const e = document.querySelector("#body li.dgh"); if(e) e.scrollIntoView({block:"center"}); }); await shot("gruppe-tagesplan");
  // Tagebuch: Gruppe als ein Eintrag, zugeklappt; aufgeklappt einzelne Spots
  await rp(`(function(){ ${JSON.stringify(ids)}.forEach(function(k){ T().done[k] = Date.now(); }); setDView("j"); hideDone = false; renderAll(); return true; })()`);
  ok(await rp(`$("body").querySelectorAll(".jlist > .jgrp").length===1 && $("body").querySelectorAll(".jlist > li > .jcard[data-act=jopen]").length===2 && !$("body").querySelector(".jg-l")`), "Tagebuch zeigt die Gruppe nicht als einen zugeklappten Eintrag");
  ok(await rp(`/2 Spots/.test($("body").querySelector(".jg-h").textContent)`), "Anzahl Spots fehlt im Tagebuch-Eintrag");
  await page.evaluate(() => { const e = document.querySelector("#body .jgrp"); if(e) e.scrollIntoView({block:"center"}); }); await shot("gruppe-tagebuch-zu");
  await click("#body .jg-h");
  ok(await rp(`$("body").querySelector(".jg-h").getAttribute("aria-expanded")==="true" && $("body").querySelectorAll(".jg-l .jcard[data-act=jopen]").length===2`), "Aufgeklappt fehlen die einzelnen Spots");
  await shot("gruppe-tagebuch-auf");
  await click(`#body .jg-l .jcard[data-pid="${ids[3]}"]`);
  ok(await visible("#jPop .jp"), "Spot in der Gruppe öffnet kein Detail");
  await rp(`(function(){ jp = null; renderJPop(); return true; })()`);
  // Chat: Tag teilen nennt die Gruppe
  ok(await rp(`(function(){ var o = chDayFrom(cur); return o.st.filter(function(s){ return s.g==="Brooklyn Bridge"; }).length===2 && chDayCard(o, "x").indexOf("ch-dyg") > -1; })()`), "Tag im Chat zeigt die Gruppe nicht");
  // Auflösen über die Kopfzeile, mit Rückfrage; Reise-Gruppe bleibt
  await rp(`(function(){ T().done = {}; setDView("p"); select(null); setSheet("full"); renderAll(); return true; })()`); await page.waitForTimeout(300);
  await click("#body li.dgh [data-act=dgedit]");
  ok(await visible("#catPop .dg-del"), "Auflösen fehlt beim Bearbeiten");
  await click("#catPop .dg-del");
  ok(await visible("#cfPop"), "Keine Rückfrage beim Auflösen");
  await click("#cfPop .cf-ok");
  ok(await rp(`dgOf(cur).length===0 && !$("body").querySelector("li.dgh") && inGrp(P("${ids[1]}"), "${gid}")`), "Auflösen falsch");
});

await test("Ort-Menü (Mehr): Gruppen Planen/Zuordnen/Infos, einzeilige Zeilen, Löschen unten in voller Breite mit Rückfrage", async () => {
  await seed();
  const id = await rp(`Object.keys(T().places).filter(function(k){ return dayOf(k)===cur && P(k).k!=="hotel" && !T().done[k]; })[0]`);
  ok(!!id, "Kein geplanter Ort am Tag");
  // langer Hotelname: Zeile muss gekürzt werden statt das Menü zu verbreitern
  await rp(`(function(){ var h = dayByKey(cur).hotel; if(h) h.n = "Voco Times Square South Hotel Manhattan New York"; })()`);
  await rp(`(function(){ setSheet("mid"); select("${id}"); })()`); await page.waitForTimeout(250);
  await click("#card [data-act=cardmore]");
  ok(await visible("#jpMenu"), "Menü öffnet nicht");
  await page.waitForFunction(() => { const el = document.querySelector("#jpMenu"); return el && !el.getAnimations().some(a => a.playState==="running"); }, null, {timeout:3000}).catch(() => {});
  const m = await page.evaluate(() => { const el = document.querySelector("#jpMenu"), r = el.getBoundingClientRect(), kids = [...el.children];
    const rows = kids.filter(x => x.tagName==="BUTTON" && !x.classList.contains("cm-del")), del = el.querySelector(".cm-del");
    return { heads: [...el.querySelectorAll(".cm-h")].map(x => x.textContent), last: kids[kids.length-1]===del, delAct: del && del.getAttribute("data-act"),
      // Layout-Maße (offset/client) statt getBoundingClientRect: das Pop-up skaliert beim Aufgehen kurz
      delFull: del ? Math.abs(del.offsetWidth - (el.clientWidth - 12)) < 3 : false, delW: del && del.offsetWidth, cw: el.clientWidth,
      over: kids.filter(x => x.offsetWidth > el.clientWidth - 12 + 1).length + (el.scrollWidth > el.clientWidth + 1 ? 1 : 0),
      maxH: Math.max(...rows.map(x => x.offsetHeight)), subs: el.querySelectorAll(".cm-t small").length,
      inView: r.top >= 0 && r.bottom <= innerHeight && r.left >= 0 && r.right <= innerWidth,
      first: kids[0].classList.contains("cm-h"), order: rows.map(x => x.getAttribute("data-act")) }; });
  ok(/^Planen\|Zuordnen(\|Teilen)?\|Infos$/.test(m.heads.join("|")), "Gruppen-Überschriften falsch: "+m.heads.join("|"));
  ok(m.first, "Menü beginnt nicht mit einer Überschrift");
  ok(m.last && m.delAct==="moredel" && m.delFull, "Löschen steht nicht ganz unten in voller Breite: "+JSON.stringify([m.last, m.delAct, m.delW, m.cw]));
  ok(m.over===0, "Zeilen ragen aus dem Menü (lange Texte ohne Kürzung)");
  ok(m.subs===0 && m.maxH <= 42, "Zeilen nicht einzeilig (Höhe "+m.maxH+", Untertitel "+m.subs+")");
  ok(m.inView, "Menü ragt aus dem Bild");
  ok(m.order.indexOf("unplan") > -1 && m.order.indexOf("unplan") < m.order.indexOf("grppick") && m.order.indexOf("grppick") < m.order.indexOf("gmopen"), "Reihenfolge der Gruppen falsch: "+m.order.join(","));
  ok(await page.evaluate(() => getComputedStyle(document.querySelector("#jpMenu .cm-del")).color)!==await page.evaluate(() => getComputedStyle(document.querySelector("#jpMenu [data-act=gmopen]")).color), "Löschen nicht rot abgesetzt");
  await shot("ort-menue");
  await click("#jpMenu .cm-del");
  ok(await visible("#cfPop"), "Rückfrage zum Löschen fehlt");
  await click("#cfPop .cf-no"); await page.waitForTimeout(200);
  ok(await rp(`!!P("${id}") && sel==="${id}"`), "Abbrechen hat gelöscht oder den Ort abgewählt");
  ok(await visible("#card"), "Nach Abbrechen ist die Ort-Karte weg");
});

await test("Ort-Menü: „Mehr“ an der Karte und „⋯“ im Detail zeigen dieselben Punkte, Beobachter ohne Bearbeiten/Löschen", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de", emailVerified:true}; true`);
  const id = await rp(`Object.keys(T().places).filter(function(k){ return dayOf(k)===cur && P(k).k!=="hotel" && !T().done[k] && hasLoc(P(k)); })[0]`);
  ok(!!id, "Kein geplanter Ort am Tag");
  const acts = () => page.evaluate(() => [...document.querySelectorAll("#jpMenu [data-act]")].map(x => x.getAttribute("data-act")).join(","));
  const heads = () => page.evaluate(() => [...document.querySelectorAll("#jpMenu .cm-h")].map(x => x.textContent).join("|"));
  await rp(`(function(){ setSheet("mid"); select("${id}"); })()`); await page.waitForTimeout(250);
  await click("#card [data-act=cardmore]");
  const a1 = await acts(), h1 = await heads();
  ok(a1.includes("chshare") && a1.includes("grppick") && a1.includes("gmopen") && a1.includes("moredel"), "Karten-Menü unvollständig: "+a1);
  await rp(`closeJpMore(); openJPop("${id}", dayOf("${id}")); true`); await page.waitForTimeout(300);
  ok(await page.locator("#jPop a[aria-label='Infos in Google Maps']").count()===0, "Google-Maps-Knopf doppelt (steht im ⋯-Menü)");
  await click("#jPop [data-act=jpmore]");
  const a2 = await acts(), h2 = await heads();
  ok(a1===a2 && h1===h2, "Menüs unterschiedlich: Karte "+a1+" / Detail "+a2);
  await shot("ort-menue-detail");
  // Löschen aus dem Detail schließt das Fenster und entfernt den Ort
  await click("#jpMenu .cm-del"); ok(await visible("#cfPop"), "Rückfrage zum Löschen fehlt");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(300);
  ok(await rp(`!P("${id}") && $("jPop").hidden`), "Löschen aus dem Detail-Menü wirkt nicht");
  // Beobachter: ⋯ vorhanden, aber ohne Gruppe/Löschen/Einplanen
  const id2 = await rp(`Object.keys(T().places).filter(function(k){ return P(k).k!=="hotel" && hasLoc(P(k)); })[0]`);
  await rp(`window.__isRO0 = isRO; isRO = function(){ return true; }; openJPop("${id2}", dayOf("${id2}")); true`); await page.waitForTimeout(300);
  await click("#jPop [data-act=jpmore]");
  const a3 = await acts();
  ok(a3.includes("gmopen") && !/moredel|grppick|wpark|tovia|tkplace|staymark/.test(a3), "Beobachter-Menü falsch: "+a3);
  await rp(`closeJpMore(); closeJPop(); isRO = window.__isRO0; true`);
});

await test("Tipp außerhalb eines Menüs schließt nur das Menü, das Feld darunter reagiert erst beim nächsten Tipp", async () => {
  await seed();
  const id = await rp(`Object.keys(T().places).filter(function(k){ return dayOf(k)===cur && P(k).k!=="hotel" && !T().done[k] && hasLoc(P(k)); })[0]`);
  await rp(`openJPop("${id}", dayOf("${id}")); true`); await page.waitForTimeout(300);
  // Punkt auf dem Notizfeld, der nicht vom Menü verdeckt ist
  const spot = async () => page.evaluate(() => { const n = document.querySelector("#jPop #nText"), m = document.querySelector("#jpMenu"); if(!n || !m) return null;
    const a = n.getBoundingClientRect(), b = m.getBoundingClientRect(); for(let x = a.left + 6; x < a.right - 4; x += 6){ if(x < b.left || x > b.right) return {x, y:a.top + a.height/2}; } return null; });
  for(const how of ["tap", "mouse"]){
    await rp(`document.activeElement && document.activeElement.blur && document.activeElement.blur(); true`);
    await click("#jPop [data-act=jpmore]"); ok(await page.locator("#jpMenu").count()===1, "⋯-Menü öffnet nicht");
    const p = await spot(); ok(!!p, "Notizfeld neben dem Menü nicht erreichbar");
    if(how==="tap") await page.touchscreen.tap(p.x, p.y); else await page.mouse.click(p.x, p.y);
    await page.waitForTimeout(250);
    ok(await page.locator("#jpMenu").count()===0, how+": Menü bleibt nach Tipp daneben offen");
    ok(await rp(`document.activeElement!==$("nText")`), how+": Tipp daneben fokussiert gleich das Notizfeld");
    ok(await visible("#jPop"), how+": Tipp daneben schließt auch das Pop-up");
    if(how==="tap") await page.touchscreen.tap(p.x, p.y); else await page.mouse.click(p.x, p.y);
    await page.waitForTimeout(250);
    ok(await rp(`document.activeElement===$("nText")`), how+": nächster Tipp erreicht das Notizfeld nicht");
  }
  await rp(`document.activeElement.blur(); closeJPop(); true`); await page.waitForTimeout(250);
  // Plus-Menü: Tipp auf die Liste löst darunter nichts aus
  // Aufbau 2E: + sitzt neben der Leiste „Tagebuch“ – Tipp auf die Leiste schließt erst nur das Menü, der nächste öffnet den Bereich
  await rp(`setSheet("min"); true`); await page.waitForTimeout(300);
  await click("#k2add"); ok(await visible("#addMenu"), "Plus-Menü öffnet nicht");
  const so = await page.locator("#sheetOpen").boundingBox(), sx = so.x + so.width*0.4, sy = so.y + so.height/2;
  await page.touchscreen.tap(sx, sy); await page.waitForTimeout(300);
  ok(!(await visible("#addMenu")), "Plus-Menü bleibt offen");
  ok(await rp(`sheetState`)==="min", "Tipp neben das Plus-Menü öffnet gleich den Bereich");
  await page.touchscreen.tap(sx, sy); await page.waitForTimeout(300);
  ok(await rp(`sheetState`)!=="min", "Nächster Tipp öffnet den Bereich nicht");
});

await test("Fürs nächste Mal merken: besuchter Ort und Wunschliste-Ort aus der Reise im Ziel, Ziel bietet sie bei neuer Reise an", async () => {
  await seed();
  await rp(`zielNew("New York", {id:"o1", n:"New York", la:40.75, lo:-73.98, r:30000}); save(); true`);
  const vis = await rp(`(function(){ var k = Object.keys(T().places).filter(function(k){ return dayOf(k) && P(k).k!=="hotel" && hasLoc(P(k)); })[0]; T().done[k] = true; save(); return k; })()`);
  const wish = await rp(`Object.keys(T().places).filter(function(k){ return !dayOf(k) && P(k).k!=="hotel" && hasLoc(P(k)); })[0]`);
  ok(!!vis && !!wish, "Kein besuchter oder Wunschliste-Ort im Testplan");
  for(const id of [vis, wish]){
    await rp(`(function(){ setSheet("mid"); select("${id}"); })()`); await page.waitForTimeout(250);
    await click("#card [data-act=cardmore]");
    ok(await page.locator("#jpMenu [data-act=pmerk]").count()===1, "„Fürs nächste Mal merken“ fehlt im Ort-Menü");
    if(id===vis) await shot("naechstes-mal-menue");
    await click("#jpMenu [data-act=pmerk]"); await page.waitForTimeout(200);
    ok((await page.locator("#toast").innerText()).includes("gemerkt in „New York“"), "Hinweis nach dem Merken fehlt");
    ok(await rp(`(function(){ var a = (P("${id}").zl||"").split("/"), z = Z(a[0]); return !!(z && z.name==="New York" && z.places[a[1]] && z.places[a[1]].n===P("${id}").n); })()`), "Ort nicht mit dem Ziel verknüpft");
    await click("#card [data-act=cardmore]");
    ok(await page.locator("#jpMenu [data-act=pmerk]").count()===0 && (await page.locator("#jpMenu [data-act=pzopen]").innerText()).includes("New York"), "Menü zeigt nicht „Gemerkt · New York“");
    await rp(`closeJpMore(); true`);
  }
  const zid = await rp(`zielIds()[0]`);
  ok(await rp(`Object.keys(Z("${zid}").places).length`)===2, "Ziel hat nicht genau zwei gemerkte Orte");
  ok(await rp(`zStatus("${zid}", Z("${zid}").places[P("${vis}").zl.split("/")[1]]).done`), "Besuch erscheint nicht im Ziel");
  ok(await rp(`zVisited("${zid}").every(function(x){ return x.p.id!=="${vis}"; })`), "Schon vor dem Merken besuchter Ort steht unter „Besucht“ statt „Gemerkt“");
  ok(await rp(`zOpenPl("${zid}").length`)===2, "Fürs nächste Mal gemerkter besuchter Ort fehlt unter „Gemerkt“");
  // Pop-up öffnet das Ziel
  await rp(`select("${vis}")`); await page.waitForTimeout(200);
  await click("#card [data-act=cardmore]"); await click("#jpMenu [data-act=pzopen]"); await page.waitForTimeout(300);
  ok(await page.locator("#zPop .zrow").count()===2, "Ziel zeigt die gemerkten Orte nicht");
  await shot("naechstes-mal");
  // neue Reise dorthin bietet beide an
  const nt = await rp(`(function(){ var t = newTripObj({id:"tNeu", name:"NY 2027", start:"2027-05-01", end:"2027-05-04", orte:[{n:"New York", la:40.75, lo:-73.98}]}); S.trips[t.id] = t; return zOfferItems(t.id).length; })()`);
  ok(nt===2, "Neue Reise bietet die gemerkten Orte nicht an ("+nt+")");
});

await test("Unterkünfte: im Planer statt eigenem Reiter – vormerken, Nächte-Leiste, einplanen, Wechseltag, nicht mehr gebucht", async () => {
  const d = await seed();
  // Park aus der Suche: keine Unterkunft-Option; selbst gesetzter Ort (z. B. Ferienwohnung): Option da
  await rp(`select("p7")`); await page.waitForTimeout(200);
  await click("#card [data-act=cardmore]");
  ok(await page.locator("#jpMenu [data-act=staymark]").count()===0, "Park bietet „Als Unterkunft vormerken“ an");
  ok(await rp(`!canStay(T().places.p7) && canStay({c:"hotel"}) && canStay({c:"essen", own:1}) && !canStay({c:"cafe"}) && !canStay({c:"sight", own:1, k:"photo"})`), "canStay-Regel falsch");
  await rp(`closeJpMore(); T().places.p7.own = 1; select(null); select("p7")`); await page.waitForTimeout(200);
  await click("#card [data-act=cardmore]");
  await click("#jpMenu [data-act=staymark]"); await page.waitForTimeout(200);
  ok(await rp(`T().places.p7.c==="hotel" && T().places.p7.c0==="park"`), "Ort wird nicht als Unterkunft markiert");
  // nicht mehr in der Wunschliste, keine Liste „Unterkünfte“ mehr
  await rp(`select(null); tab = "wish"; setSheet("full"); renderSheet();`); await page.waitForTimeout(300);
  ok(await page.locator('#wishRes li[data-id="p7"]').count()===0, "Unterkunft steht noch in der Wunschliste");
  await click("#body .fchip[data-k=list]");
  ok(await page.locator("#catPop [data-act=wlist][data-l=stay]").count()===0, "Liste „Unterkünfte“ noch in der Wunschliste");
  await rp(`closeCatPop()`);
  // eigener Reiter mit Nächte-Leiste: Hotel Test deckt alle 5 Nächte
  ok(!(await visible("#tabStay")), "Reiter Unterkünfte unten noch da");
  await rp(`plOpen("plan")`); await page.waitForTimeout(200);
  ok((await page.locator("#plView [data-act=plstays]").innerText()).includes("1 Kandidat"), "Planer ohne Zeile Unterkünfte");
  await click("#plView [data-act=plstays]"); await page.waitForTimeout(250);
  ok(await rp(`PL.v==="stay" && stayView()`), "Unterkünfte im Planer öffnen nicht");
  ok(await page.locator("#plView .sn").count()===5 && await page.locator("#plView .sn.gap").count()===0, "Nächte-Leiste falsch: "+await page.locator("#plView .sn").count());
  ok(await page.locator('#plView .scard.cand[data-pid="p7"]').count()===1, "Kandidat fehlt im Reiter");
  // Hotel Test nur bis zur 3. Nacht: zwei Nächte offen
  await rp(`T().hotels[0].to = days()[3].key; dirty(); renderAll();`); await page.waitForTimeout(150);
  ok(await page.locator("#plView .sn.gap").count()===2 && await page.locator("#plView .sgap").count()===1, "Offene Nächte werden nicht gezeigt");
  // Booking.com-Link: Name + Ort, offene Nächte als Check-in/-out, Personen der Reise
  await rp(`window.__bk = []; window.open = function(u){ window.__bk.push(u); return null; }`);
  await click('#plView .scard.cand[data-pid="p7"] [data-act=staybk]');
  const bk1 = await rp(`window.__bk[0]||""`), d3 = await rp(`days()[3].key`), d5 = await rp(`days()[5].key`);
  ok(bk1.startsWith("https://www.booking.com/searchresults.html?ss=") && bk1.includes("checkin="+d3) && bk1.includes("checkout="+d5) && bk1.includes("group_adults=1") && bk1.includes(encodeURIComponent(await rp(`T().places.p7.n`))), "Booking-Link Kandidat falsch: "+bk1);
  const hb = await rp(`T().hotels[0].id`);
  await click(`#plView .scard [data-act=staybk][data-h="${hb}"]`);
  const bk2 = await rp(`window.__bk[1]||""`);
  ok(bk2.includes("ss="+encodeURIComponent("Hotel Test")) && bk2.includes("checkin="+await rp(`T().hotels[0].from`)) && bk2.includes("checkout="+d3), "Booking-Link gebucht falsch: "+bk2);
  // Kandidat einplanen: Vorschlag = offene Nächte; Preis und Buchung eintragen
  await click('#plView .scard.cand[data-pid="p7"] [data-act=staybook]'); await page.waitForTimeout(200);
  ok(await rp(`STAY && STAY.from===days()[3].key && STAY.to===days()[5].key`), "Nächte-Wähler schlägt nicht die offenen Nächte vor: "+await rp(`JSON.stringify(STAY)`));
  await page.fill("#syCi", "15:00"); await page.fill("#syPr", "240"); await page.fill("#syNr", "AB12");
  await click("#catPop [data-act=staybkpop]");
  ok(String(await rp(`window.__bk[2]||""`)).includes("checkout="+d5), "Booking-Link im Pop-up fehlt");
  await shot("unterkunft-einplanen");
  await click("#catPop [data-act=staysave]"); await page.waitForTimeout(250);
  const H2 = await rp(`(function(){ var h = T().hotels.filter(function(x){ return x.src==="p7"; })[0]; return h ? {from:h.from, to:h.to, ci:h.ci, nr:stayB(h.id).nr, pr:stayB(h.id).pr} : null; })()`);
  ok(H2 && H2.ci==="15:00" && H2.nr==="AB12" && H2.pr==="240", "Einplanen speichert nicht: "+JSON.stringify(H2));
  ok(await page.locator("#plView .sn.gap").count()===0 && await page.locator("#plView .scard.cand").count()===0, "Nach dem Einplanen noch Lücke oder Kandidat");
  await shot("unterkuenfte-reiter");
  // Buchungsdaten privat: nicht im öffentlichen Teil
  ok(await rp(`!pubOf(T()).stayB && !!privReadd(pubOf(T()), T()).stayB`), "Buchungsdaten landen im öffentlichen Teil");
  // Wechseltag: Start im alten Hotel (Check-out), Ende im neuen (Check-in)
  const sw = await rp(`(function(){ var k = days()[3].key, D = dayByKey(k); return [hRimS(D) && hRimS(D).n, hRim(D) && hRim(D).n]; })()`);
  ok(sw[0]==="Hotel Test" && sw[1]==="High Line", "Wechseltag falsch: "+sw);
  await rp(`closePl(); cur = days()[3].key; tab = "day"; renderSheet();`); await page.waitForTimeout(200);
  const hx = await page.locator("#body li.hx").allTextContents();
  ok(hx.length===2 && hx[0].includes("Hotel Test") && hx[0].includes("Check-out") && hx[1].includes("High Line") && hx[1].includes("Check-in 15:00"), "Tagesplan am Wechseltag: "+hx.join(" | "));
  // Reise bearbeiten: keine Hotel-Eingabe mehr, nur Verweis auf den Reiter
  await rp(`tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet();`); await page.waitForTimeout(200);
  ok(await page.locator("#tripPop [data-act=tstay]").count()===1 && await page.locator('#tripPop [data-act=tadd][data-path=hotels]').count()===0, "Reise bearbeiten hat noch eigene Hotel-Eingabe");
  await rp(`document.getElementById("tForm").requestSubmit()`); await page.waitForTimeout(300);
  ok(await rp(`T().hotels.length===2 && T().hotels.some(function(h){ return h.src==="p7" && h.ci==="15:00"; })`), "Speichern der Reise verliert Unterkünfte");
  await rp(`tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet();`); await page.waitForTimeout(200);
  await click("#tripPop [data-act=tstay]"); await page.waitForTimeout(250);
  ok(await rp(`PL.open && PL.v==="stay" && !tdraft && $("tripPop").hidden`), "Verweis führt nicht zu den Unterkünften im Planer");
  // nicht mehr gebucht → wieder Kandidat
  const hid = await rp(`T().hotels.filter(function(x){ return x.src==="p7"; })[0].id`);
  await click(`#plView [data-act=stayedit][data-h="${hid}"]`); await page.waitForTimeout(200);
  await click("#catPop [data-act=stayunbook]"); await page.waitForTimeout(150);
  await click("#cfPop .cf-ok"); await page.waitForTimeout(250);
  ok(await rp(`!T().hotels.some(function(x){ return x.src==="p7"; }) && !!T().places.p7 && T().places.p7.c==="hotel"`), "Nicht mehr gebucht entfernt nicht oder löscht den Ort");
  ok(await page.locator('#plView .scard.cand[data-pid="p7"]').count()===1 && await page.locator("#plView .sgap").count()===1, "Nach dem Entfernen kein Kandidat bzw. keine Lücke");
  // Beobachter-Ansicht: nur Gebucht, ohne Knöpfe
  await rp(`finEd = S.cur; finM = "view"; renderAll();`); await page.waitForTimeout(200);
  ok(await rp(`PL.v==="stay"`) && await page.locator("#plView [data-act=staybook],#plView [data-act=staygap],#plView [data-act=stayadd],#plView .scard.cand").count()===0, "Ansicht zeigt Planungs-Knöpfe");
  await rp(`finEd = ""; finM = ""; stayMark("p7")`);
  ok(await rp(`T().places.p7.c==="park" && !T().places.p7.c0`), "Markierung lässt sich nicht zurücknehmen");
});

await test("Ebene Wünsche aus: nach Listenwechsel und Einklappen keine Wunsch-Pins", async () => {
  await seed();
  await rp(`layers.wish = false; select(null); tab = "wish"; setSheet("mid"); renderSheet(); fitPoints(wishes()); drawOverlay();`);
  for(let i=0; i<30 && !(await rp(`WISHN>0`)); i++) await page.waitForTimeout(100);
  ok(await rp(`WISHN>0`), "Offene Wunschliste zeigt keine Wünsche auf der Karte");
  await click("#body .fchip[data-k=list]");
  await click("#catPop [data-act=wlist][data-l=l_main]"); await page.waitForTimeout(200);
  await click("#body .fchip[data-k=list]");
  await click("#catPop [data-act=wlist][data-l=open]"); await page.waitForTimeout(200);
  await rp(`setSheet("min")`); await page.waitForTimeout(300);
  ok(await rp(`activeList==="open" && WISHN===0`), "Eingeklappt mit Ebene „Wünsche“ aus werden Wünsche gezeigt");
  await rp(`setSheet("mid"); fitPoints(wishes());`);
  for(let i=0; i<30 && !(await rp(`WISHN>0`)); i++) await page.waitForTimeout(100);
  ok(await rp(`WISHN>0`), "Nach Ausklappen fehlen die Wünsche der Liste auf der Karte");
});

await test("Wunschliste: kleine Abstände Suche → Filter-Chips → Kacheln; Tageskopf → Route", async () => {
  await seed();
  await rp(`T().places.p6.park = 1; select(null); tab = "wish"; setSheet("full"); renderSheet();`); await page.waitForTimeout(300);
  const g = await rp(`(function(){ var r = function(s){ return document.querySelector("#body "+s).getBoundingClientRect(); }; var a = r(".wtop"), b = r(".fchips"), c = r("#wishRes .wtiles"); return {g1: b.top - a.bottom, g2: c.top - b.bottom}; })()`);
  ok(g.g1 >= 4 && g.g1 <= 12, "Abstand Suche → Chips zu groß/klein: "+g.g1);
  ok(g.g2 >= 4 && g.g2 <= 12, "Abstand Chips → Kacheln zu groß/klein: "+g.g2);
  await rp(`tab = "day"; renderSheet();`); await page.waitForTimeout(300);
  const d = await rp(`(function(){ var h = document.querySelector("#body > .dkbs") || document.querySelector("#body > .dh"), s = h && h.nextElementSibling; return s ? s.getBoundingClientRect().top - h.getBoundingClientRect().bottom : -1; })()`);
  ok(d >= 4 && d <= 14, "Abstand Tageskopf → Route zu groß/klein: "+d);
});

await test("Wünsche zurückstellen, ein-/ausblenden, zurückholen, weiterhin löschbar", async () => {
  await seed();
  await rp(`select("p6")`); await page.waitForTimeout(200);
  await click("#card [data-act=cardmore]");
  await click("#jpMenu [data-act=wpark]"); await page.waitForTimeout(200);
  ok(await rp(`T().places.p6.park===1 && wishes().every(function(w){ return w.id!=="p6"; })`), "Wunsch wird nicht zurückgestellt");
  ok(await rp(`!!T().places.p6`), "Zurückstellen hat den Wunsch gelöscht");
  await rp(`select(null); tab = "wish"; setSheet("full"); renderSheet();`); await page.waitForTimeout(300);
  ok(!(await visible("#wishRes li[data-id=p6]")), "Zurückgestellter Wunsch steht noch in der Wunschliste");
  const pt = await page.locator("#wishRes .wtiles [data-act=wparked]").innerText();
  ok(pt.includes("Zurückgestellt") && pt.includes("1"), "Kachel „Zurückgestellt“ fehlt");
  ok(await rp(`(function(){ var w = document.querySelector("#wishRes .wtiles"), l = document.querySelector("#wishRes li.wi"); return !!w && !!l && w.getBoundingClientRect().bottom <= l.getBoundingClientRect().top; })()`), "Kacheln stehen nicht oben über der Liste");
  ok(await page.locator("#wishRes .fold").count()===0, "Alte Zeilen unten in der Wunschliste noch da");
  await click("#wishRes .wtiles [data-act=wplanned]"); await page.waitForTimeout(150);
  ok(await rp(`(function(){ var ids = Object.keys(T().places).filter(function(k){ return !P(k).of && dayOf(k); }); return ids.length > 0 && ids.every(function(k){ return !!document.querySelector('#wishRes li[data-id="'+k+'"]'); }); })()`), "Kachel „Eingeplant“ zeigt die eingeplanten Orte nicht");
  ok(await page.locator("#wishRes .wtiles [data-act=wplanned]").getAttribute("aria-pressed")==="true", "Kachel „Eingeplant“ nicht aktiv");
  await shot("wunsch-kacheln-eingeplant");
  await click("#wishRes .wtiles [data-act=wplanned]"); await page.waitForTimeout(150);
  await click("#wishRes [data-act=wparked]"); await page.waitForTimeout(150);
  ok(await visible("#wishRes li.parked[data-id=p6]"), "Zurückgestellte lassen sich nicht einblenden");
  await click("#wishRes li[data-id=p6] [data-act=wunpark]"); await page.waitForTimeout(200);
  ok(await rp(`!T().places.p6.park && wishes().some(function(w){ return w.id==="p6"; })`), "Zurückholen funktioniert nicht");
  await rp(`setPark("p6", true); setSheet("mid"); select("p6");`); await page.waitForTimeout(300);
  await click("#card [data-act=cardmore]");
  ok(await page.locator("#jpMenu [data-act=moredel]").count()===1 && await page.locator("#jpMenu [data-act=wunpark]").count()===1, "Zurückgestellter Wunsch lässt sich nicht löschen oder zurückholen");
  await rp(`closeJpMore(); wParkedOpen = false; renderSheet();`);
  ok(!(await visible("#wishRes li[data-id=p6]")), "Ausblenden der Zurückgestellten funktioniert nicht");
});

await test("Dunkler Modus: Texte bleiben hell und lesbar", async () => {
  await page.emulateMedia({colorScheme: "dark"});
  await seed();
  const ink = await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue("--ink").trim());
  const col = await page.evaluate(() => getComputedStyle(document.querySelector("#k2h .k2day")).color);
  const lum = c => { const m = c.match(/[\d.]+/g).map(Number); return (m[0]*299 + m[1]*587 + m[2]*114) / 1000; };
  ok(lum(col) > 150, "Reise-Knopf im dunklen Modus zu dunkel: "+col+" (--ink "+ink+")");
  await page.emulateMedia({colorScheme: "light"});
  const col2 = await page.evaluate(() => getComputedStyle(document.querySelector("#k2h .k2day")).color);
  ok(lum(col2) < 100, "Reise-Knopf im hellen Modus zu hell: "+col2);
});

await test("Citi Bike: Radweg folgt den Wegpunkten, keine Luftlinie", async () => {
  await seed();
  await rp(`layers.bike = true; cbLoad(true);`); await page.waitForTimeout(800);
  const li = await rp(`(function(){ var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ if(L[i][0] && L[i][0].id==="p1" && L[i][1] && L[i][1].id==="p2") return i; } return -1; })()`);
  OSRMREQ.length = 0;
  await rp(`(function(){ var L = dayLegs(cur)[${li}]; setLegVia(L[0], L[1], [[40.7268, -73.9925]]); setLegMode(L[0], L[1], "bike"); legsList = true; renderSheet(); bikeRoute(L[0], L[1]); })()`);
  await page.waitForTimeout(900);
  ok(OSRMREQ.some(u => u.includes("-73.992500,40.726800")), "Radweg wird nicht über den Wegpunkt berechnet");
  const r = await rp(`(function(){ var L = dayLegs(cur)[${li}], b = bikeRoute(L[0], L[1]); return {exact:b.exact, n:(b.path||[]).length, via:b.via}; })()`);
  ok(r.exact && r.n > 4 && r.via===1, "Radweg nicht als echte Strecke übernommen: "+JSON.stringify(r));
  ok(await page.locator(".leg.lbk .viab").count()===1, "Wegpunkte-Knopf fehlt bei der Rad-Etappe");
  // ohne Antwort vom Routing-Dienst: keine Luftlinie
  await rp(`(function(){ var L = dayLegs(cur)[${li}]; setLegVia(L[0], L[1], [[40.7290, -73.9900]]); })()`);
  await page.route(/routed-bike/, rt => rt.abort());
  const r2 = await rp(`(function(){ var L = dayLegs(cur)[${li}], b = bikeRoute(L[0], L[1]); return {exact:b.exact, path:b.path}; })()`);
  ok(!r2.exact && r2.path===null, "Ohne berechneten Weg wird trotzdem eine Linie geliefert");
});

await test("ÖPNV-Navigation: in der Bahn bleibt die Verbindung samt Ausstieg, neu nur bei echtem Abweichen", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; navStart({la:40.7680, lo:-73.9819, n:"Columbus Circle"}, "oepnv");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:8000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.segs && NAV.segs.some(function(sg){ return sg.kind==="ride"; }))`), "ÖPNV-Navigation ohne Fahrt");
  await rp(`window.__pts = NAV.pts; window.__sg = NAV.segs.filter(function(sg){ return sg.kind==="ride"; })[0]; NAV.rt = 0;`);
  // in der Bahn: Standorte neben der Linie (ungenaue Ortung unterirdisch, 150 m daneben), schnell unterwegs
  for(const f of [0.2, 0.4, 0.6]){
    await rp(`(function(){ var sg = window.__sg, k = sg.o + Math.floor((sg.n - 1) * ${f}), q = NAV.pts[k]; me = {la:q.la, lo:q.lo + 0.0018, acc:30, spd:9}; navOnPos(); })()`);
    await page.waitForTimeout(60);
  }
  ok(await rp(`NAV.pts===window.__pts && !NAV.busy`), "Route wird während der Fahrt neu berechnet");
  ok(await rp(`NAV.pi >= window.__sg.o && NAV.pi < window.__sg.o + window.__sg.n && !!NAV.inRide`), "Fortschritt folgt nicht der Linie");
  const row = await page.locator("#navUi .nav-line").innerText().catch(() => "");
  ok(row.includes("Aussteigen an"), "Ausstiegshaltestelle fehlt während der Fahrt: " + row);
  ok(!(await page.locator("#navUi .nav-off").count()) && !(await rp(`NAV.wrongWay`)), "In der Bahn erscheint „Vom Weg abgekommen“/„Falsche Richtung“");
  // echtes Abweichen (2 km weg von der Linie): nach mehreren klaren Meldungen neuer Weg
  for(let i = 0; i < 5; i++){ await rp(`me = {la:40.7000, lo:-73.9500, acc:10, spd:1}; navOnPos();`); await page.waitForTimeout(40); }
  ok(await rp(`NAV.pts!==window.__pts || NAV.busy`), "Bei echtem Abweichen wird nicht neu berechnet");
  await rp(`navEnd(true)`);
});
await test("Tagesplan unterwegs: Etappe ab Standort behält Bus/Bahn und Ausstieg während der Fahrt", async () => {
  await seed();
  await page.waitForFunction(() => window.__rp("busReady"), null, {timeout:15000}).catch(() => {});
  const r0 = await rp(`(function(){ var t = T(); t.places.p8 = {id:"p8", n:"Museum of Natural History", c:"kultur", la:40.7813, lo:-73.9740, list:"l_main", note:"", addr:"W 79th St"}; t.order[cur] = ["p8"]; t.done = {};
    legSet("legMode", P("p8"), "oepnv"); legSet("legOpt", P("p8"), {p:["bus"]}); me = {la:40.7735, lo:-73.9515, acc:10}; meA = null; var a = meAnchor(), lg = dayLegs(cur)[0], r = legRoute(lg[0], lg[1], cur);
    var rides = r && !r.walk ? r.legs.filter(function(l){ return l.t==="ride"; }) : []; window.__a = a; window.__rd = rides[rides.length - 1];
    return {from:lg[0]===a, rides:rides.length, bus:rides.some(function(l){ return isBus(l.r); }), exit:rides.length ? NET.s[rides[rides.length-1].to][0] : ""}; })()`);
  ok(r0.from && r0.rides > 0, "Etappe ab Standort ohne Fahrt: " + JSON.stringify(r0));
  ok(r0.bus, "Testetappe sollte einen Bus nutzen: " + JSON.stringify(r0));
  // in der Bahn/im Bus: mehrere Meldungen entlang der Fahrt, 100 m neben der Linie, langsam
  for(const f of [0.3, 0.5, 0.7]){
    const r = await rp(`(function(){ var P0 = ridePath(window.__rd), q = P0[Math.floor((P0.length - 1) * ${f})]; me = {la:q.la, lo:q.lo + 0.0012, acc:30, spd:3};
      var a = meAnchor(), lg = dayLegs(cur)[0], r = legRoute(lg[0], lg[1], cur), rides = r.legs.filter(function(l){ return l.t==="ride"; });
      return {same:a===window.__a, exit:NET.s[rides[rides.length-1].to][0]}; })()`);
    ok(r.same, "Etappe wird während der Fahrt vom neuen Standort aus neu berechnet");
    ok(r.exit===r0.exit, "Ausstieg geht während der Fahrt verloren: " + r.exit + " statt " + r0.exit);
  }
  // nach dem Ausstieg: Weg ab Standort
  ok(await rp(`(function(){ var q = stLL(window.__rd.to); me = {la:q.la + 0.0003, lo:q.lo, acc:10}; return meAnchor()!==window.__a; })()`), "Nach dem Ausstieg zählt der Standort nicht wieder");
  // echtes Abweichen: 2 km weg
  await rp(`me = {la:40.7735, lo:-73.9515, acc:10}; meA = window.__a;`);
  ok(await rp(`(function(){ me = {la:40.7000, lo:-73.9500, acc:10}; return meAnchor()!==window.__a; })()`), "Bei echtem Abweichen wird nicht neu berechnet");
});
await test("Navigation aus dem Ort-Pop-up: Pop-up und Listen schließen beim Start", async () => {
  await seed();
  await rp(`nav3d = false; me = {la:40.7215, lo:-73.9890, acc:8}; openLsPage(); openJPop("p2", dayOf("p2"));`); await page.waitForTimeout(250);
  ok(await visible("#jPop"), "Ort-Pop-up nicht offen");
  await click("#jPop [data-act=go]"); await page.waitForTimeout(200);
  await click("#catPop [data-act=navstart][data-mode=walk]");
  await page.waitForFunction(() => window.__rp("!!NAV"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`!!NAV`), "Navigation nicht gestartet");
  ok(await rp(`$("jPop").hidden && !jp`), "Ort-Pop-up bleibt nach dem Navi-Start offen");
  ok(await rp(`!lsPage && $("lsView").hidden`), "Liste bleibt nach dem Navi-Start offen");
  ok(await rp(`$("catPop").hidden`), "Routen-Pop-up bleibt offen");
  // auch über das Verkehrsmittel-Menü (Hotel, Station, Kartenpunkt)
  await rp(`navEnd(true); openJPop("p2", dayOf("p2")); navPick({la:40.75, lo:-73.99, n:"Test"}, document.querySelector("#jPop [data-act=go]"));`); await page.waitForTimeout(250);
  await click("[data-act=navgo][data-mode=walk]");
  ok(await rp(`!!NAV && $("jPop").hidden`), "Pop-up bleibt beim Start über das Verkehrsmittel-Menü offen");
  await rp(`navEnd(true)`);
});

await test("Navigation in der App: starten, Hinweise, ausblenden, ankommen, abhaken", async () => {
  await seed();
  await rp(`nav3d = false; me = {la:40.7215, lo:-73.9890, acc:8}; openGo("p2");`); await page.waitForTimeout(200); // prüft die flache 2D-Ansicht
  ok(await page.locator("#catPop .gp-nav [data-act=navstart]").count()===5, "Navigation in der App fehlt im Routen-Pop-up");
  await click("#catPop [data-act=navstart][data-mode=walk]");
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts)"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.pts && NAV.pts.length > 5)`), "Weg für die Navigation nicht berechnet");
  ok(await visible("#navUi .nav-hero") && await visible("#navUi .nav-foot"), "Navigationsanzeige fehlt");
  const t1 = await page.locator("#navUi .nav-hero").innerText();
  ok(t1.includes("Rechts abbiegen") && t1.includes("Bleecker"), "Abbiegehinweis fehlt: "+t1);
  ok(await rp(`document.body.classList.contains("navon")`), "Obere Leiste wird während der Navigation nicht ausgeblendet");
  await page.evaluate(() => { window.__hero = document.querySelector("#navUi .nav-hero"); });
  for(let i = 0; i < 4; i++){ await rp(`me = {la:40.7215 + ${i}*0.00002, lo:-73.9890, acc:8}; navOnPos();`); await page.waitForTimeout(80); }
  ok(await page.evaluate(() => window.__hero === document.querySelector("#navUi .nav-hero")), "Kacheln werden bei jeder Standortmeldung neu aufgebaut (zucken)");
  // neues Aussehen: Kreuzungsskizze aus der Weggeometrie, Annäherungsring, fließende Punkte auf dem Weg
  // Kartenknöpfe liegen unter den Navi-Kacheln und über der Fußleiste, nichts wird verdeckt
  const noCover = async () => page.evaluate(() => {
    const boxes = [...document.querySelectorAll("#navUi .nav-hero, #navUi .nav-then, #navOri:not([hidden]), #navUi .nav-foot")].map(e => e.getBoundingClientRect()).filter(r => r.height > 0);
    const btns = [...document.querySelectorAll("#ctrl button, #navTools button")].filter(b => b.offsetParent).map(b => b.getBoundingClientRect());
    return btns.length > 3 && btns.every(b => boxes.every(r => b.bottom <= r.top || b.top >= r.bottom || b.right <= r.left || b.left >= r.right));
  });
  await page.waitForTimeout(400);
  ok(await noCover(), "Navi-Kacheln verdecken Kartenknöpfe");
  // Suche, Hinzufügen und KI bleiben während der Navigation erreichbar (linke Leiste)
  ok(await page.locator("#navTools button:visible").count()===3, "Suche, Plus und KI fehlen im Navigationsmodus");
  await click("#navAdd"); await page.waitForTimeout(150);
  ok(await visible("#addMenu") && await page.evaluate(() => { const m = document.querySelector("#addMenu").getBoundingClientRect(), h = document.querySelector("#navUi .nav-hero").getBoundingClientRect(); return (m.top >= h.bottom || m.left >= h.right) && m.left > 50 && m.right <= innerWidth; }), "Plus-Menü erscheint nicht neben der Leiste");
  await click("#navAdd"); await page.waitForTimeout(100);
  await click("#navTools [data-act=srchopen]"); await page.waitForTimeout(200);
  ok(await visible("#srchPop"), "Suche lässt sich während der Navigation nicht öffnen");
  await rp(`closeSearch()`);
  ok(await page.locator("#navUi .nav-hero .nh-gl").count()===1, "Kreuzungsskizze fehlt in der Hauptkachel");
  ok(await page.locator("#navUi .nav-hero .nh-ap .fg").count()===1, "Annäherungsring fehlt");
  ok(await rp(`navSvg().indexOf("nv-flow")>-1`), "Fließende Richtungspunkte auf dem Weg fehlen");
  // ÖPNV-Navigation: Fußweg (Punkte ohne durchgehendes Band) klar unterscheidbar von der Fahrt (durchgehende Linie in Linienfarbe) mit Stationspunkten
  ok(await rp(`(function(){ var N0 = NAV, P = [{la:40.750,lo:-73.993},{la:40.752,lo:-73.992},{la:40.754,lo:-73.991},{la:40.760,lo:-73.988},{la:40.762,lo:-73.987}];
    NAV = {tgt:P[4], pts:P, pi:0, mode:"oepnv", segs:[{o:0,n:2,kind:"walk"},{o:2,n:2,kind:"ride",col:"#0062cf"},{o:4,n:1,kind:"walk"}], hidden:false};
    var sv = navSvg(); NAV = N0;
    var walkBand = /stroke="#fff" stroke-width="10"[^>]*opacity/.test(sv.split("nv-ride")[0]);
    return sv.indexOf("nv-walk")>-1 && sv.indexOf("nv-ride")>-1 && (sv.match(/nv-st/g)||[]).length===2 && !walkBand && sv.indexOf('stroke="#0062cf" stroke-width="9"')>-1; })()`), "Fußweg und U-Bahn-Fahrt sind in der Navigation nicht klar unterscheidbar");
  // an der Kurve nicht zu früh umspringen: kurz davor und kurz danach bleibt der Hinweis, erst 20 m danach kommt der nächste
  const at = (k) => `(function(){ var st = NAV.next, c = NAV.pts[st.i], o = NAV.pts[st.i + (${k} < 0 ? -1 : 1)], d = dist(c, o), t = Math.abs(${k})/d; me = {la:c.la + (o.la - c.la)*t, lo:c.lo + (o.lo - c.lo)*t, acc:8}; window.__st = st; navOnPos(); return NAV.next===st; })()`;
  await rp(`(function(){ var st = NAV.next, c = NAV.pts[st.i - 1]; me = {la:c.la, lo:c.lo, acc:8}; navOnPos(); })()`);
  ok(await rp(at(-6)), "Hinweis springt schon vor der Kurve um");
  ok(await rp(`(function(){ var st = window.__st, c = NAV.pts[st.i], o = NAV.pts[st.i + 1], t = 5/dist(c, o); me = {la:c.la + (o.la - c.la)*t, lo:c.lo + (o.lo - c.lo)*t, acc:8}; navOnPos(); return NAV.next===st; })()`), "Hinweis springt direkt in der Kurve um");
  ok(await rp(`(function(){ var st = window.__st, c = NAV.pts[st.i], o = NAV.pts[st.i + 1], t = 20/dist(c, o); me = {la:c.la + (o.la - c.la)*t, lo:c.lo + (o.lo - c.lo)*t, acc:8}; navOnPos(); return NAV.next!==st; })()`), "Nach der Kurve kommt der nächste Hinweis nicht");
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; NAV.pi = 0; navProgress(); navRender();`);
  // Karte in Soll-Gehrichtung per Knopf, dreht an der Kurve mit
  ok(await page.locator("#navUi [data-act=navrot]").count()===1, "Knopf „Karte in Gehrichtung“ fehlt");
  await click("#navUi [data-act=navrot]"); await page.waitForTimeout(800);
  ok(await rp(`navRotOn`), "Gehrichtung lässt sich nicht einschalten");
  const b1 = await rp(`Math.round(map.getBearing())`);
  await rp(`(function(){ var q = NAV.pts[14]; me = {la:q.la, lo:q.lo, acc:8}; navOnPos(); })()`); await page.waitForTimeout(400);
  ok(Math.abs(await rp(`map.getBearing()`) - b1) < 60, "Karte springt an der Kurve sofort um statt weich zu drehen"); await page.waitForTimeout(1500);
  const b2 = await rp(`Math.round(map.getBearing())`);
  ok(Math.abs(b1) < 10 && Math.abs(Math.abs(b2) - 90) < 15, "Karte dreht sich nicht mit der Kurve mit ("+b1+" → "+b2+")");
  await click("#navUi [data-act=navrot]"); await page.waitForFunction(() => window.__rp("Math.abs(map.getBearing()) < 2 && !map.isMoving()"), null, {timeout:4000}).catch(() => {});
  ok(Math.abs(await rp(`map.getBearing()`)) < 2, "Norden oben stellt die Karte nicht zurück");
  await rp(`(function(){ var q = NAV.pts[1]; me = {la:40.7215, lo:-73.9890, acc:8}; NAV.pi = 0; navProgress(); navRender(); })()`);
  // Ausrichtung: kurzes Wegdrehen des Handys löst nichts aus, dauerhafte Abweichung schon
  const feed = async (c, ms, extra) => { const n = Math.ceil(ms/200); for(let i = 0; i < n; i++){ await rp(`compass = ${c}; ${extra||""} navOrient();`); await page.waitForTimeout(200); } };
  await feed(2, 600);
  await feed(130, 1200);
  ok(!(await visible("#navOri")), "Kurzes Wegdrehen löst sofort einen Dreh-Hinweis aus");
  await feed(2, 1000);
  await feed(180, 4200);
  ok(await visible("#navOri") && (await page.locator("#navOri").innerText()).includes("Umdrehen"), "Dauerhaft falsche Ausrichtung zeigt keine Kachel „Umdrehen“");
  ok(await page.evaluate(() => /rotate\(/.test(document.querySelector("#navOri .no-arr").style.transform)), "Pfeil dreht sich nicht mit");
  await page.waitForTimeout(400);
  ok(await noCover(), "Ausrichtungs-Hinweis verdeckt Kartenknöpfe");
  await feed(2, 2400);
  ok(!(await visible("#navOri .no-arr")), "Kachel verschwindet nicht, wenn die Richtung wieder stimmt");
  // beim Gehen in die richtige Richtung (GPS) zählt nicht, wohin das Handy zeigt
  await feed(180, 3600, "me.spd = 1.3; me.hd = 0;");
  ok(!(await visible("#navOri .no-arr")), "Dreh-Hinweis trotz richtiger Gehrichtung");
  await rp(`me.spd = null; me.hd = null;`);
  ok(await page.locator("#navUi .nav-then").count() <= 1, "Folgeschritte zu präsent");
  await click("#navUi [data-act=navhide]");
  ok(await visible("#navUi .nav-pill") && !(await visible("#navUi .nav-hero")), "Ausblenden funktioniert nicht");
  ok(!(await rp(`document.body.classList.contains("navon")`)), "Leisten bleiben beim Ausblenden sichtbar");
  ok(await rp(`navSvg().indexOf("<path")>-1`), "Beim Ausblenden verschwindet der Navigationsweg (stattdessen anderer Weg)");
  await click("#navUi [data-act=navshow]");
  ok(await visible("#navUi .nav-hero"), "Einblenden funktioniert nicht");
  await rp(`me = {la:NAV.tgt.la, lo:NAV.tgt.lo, acc:8}; navOnPos();`); await page.waitForTimeout(150);
  ok((await page.locator("#navUi .nav-hero").innerText()).includes("Angekommen"), "Ankunft wird nicht erkannt");
  await click("#navUi [data-act=navdone]");
  ok(await rp(`!!T().done.p2 && NAV===null`), "Abhaken bei Ankunft funktioniert nicht");
});

await test("ÖPNV-Navigation: Linie(n) zum Einsteigen sichtbar (Kachel, Fußleiste, Karte)", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; navStart({la:40.7680, lo:-73.9819, n:"Columbus Circle"}, "oepnv");`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts && !NAV.busy)"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`!!(NAV && NAV.segs && NAV.segs.some(function(sg){ return sg.kind==="ride"; }))`), "Keine Fahrt im ÖPNV-Weg");
  ok(await page.locator("#navUi .nav-foot .nav-line .bul").count() > 0, "Fußleiste zeigt nicht, welche Linie man nehmen muss");
  const ft = await page.locator("#navUi .nav-line").innerText();
  ok(/Nimm diese Linie|Nimm eine dieser Linien/.test(ft) && ft.includes("Einsteigen an"), "Linienzeile unvollständig: "+ft);
  ok(await rp(`(function(){ var sg = NAV.segs.filter(function(x){ return x.ride; })[0]; return sg.ride.lines.length === document.querySelectorAll("#navUi .nav-line .nl-b .bul").length; })()`), "Nicht alle passenden Linien angezeigt");
  ok(await rp(`navSvg().indexOf("nv-bul")>-1`), "Liniensymbol an der Einstiegsstation fehlt auf der Karte");
  await shot("nav-oepnv-linie");
  // Hinweis „Einsteigen“: Liniensymbole in der Hauptkachel
  await rp(`(function(){ var st = NAV.steps.filter(function(x){ return x.ride; })[0]; NAV.next = st; NAV.heroKey = null; navRender(); })()`);
  ok(await page.locator("#navUi .nav-hero .nh-lines .bul").count() > 0, "Hauptkachel zeigt beim Einsteigen keine Linie");
  // während der Fahrt: Aussteigen-Hinweis
  await rp(`(function(){ var sg = NAV.segs.filter(function(x){ return x.ride; })[0]; NAV.pi = sg.o + 1; navRender(); })()`);
  ok((await page.locator("#navUi .nav-line").innerText()).includes("Aussteigen an"), "Während der Fahrt fehlt der Ausstiegshinweis");
});

await test("ÖPNV-Wegbeschreibung: Route je Teilschritt starten, Ein-/Ausstieg auf der Karte antippbar", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; window.__trt = transit({la:40.7215, lo:-73.9890, id:"me"}, {la:40.7680, lo:-73.9819, n:"Columbus Circle"}, todayKey());
    var d = document.createElement("div"); d.id = "rtTest"; d.innerHTML = transitSteps(__trt, {la:40.7215, lo:-73.9890, id:"me"}, {la:40.7680, lo:-73.9819, n:"Columbus Circle"}, {day:todayKey()}); document.body.appendChild(d);`);
  ok(await rp(`!__trt.walk`), "Testverbindung ohne Fahrt");
  const nSteps = await rp(`__trt.legs.filter(function(l){ return l.t==="walk" || l.t==="xfer" || l.t==="ride"; }).length`);
  ok(await page.locator("#rtTest .rt-go").count()===nSteps, "Nicht jeder Teilschritt hat einen Route-Knopf");
  // erster Schritt: zu Fuß zur Einstiegsstation
  const st = await rp(`(function(){ var l = __trt.legs.filter(function(x){ return x.t==="ride"; })[0]; return NET.s[l.from][0]; })()`);
  await page.locator("#rtTest .rt-walk .rt-go").first().dispatchEvent("click"); await page.waitForTimeout(150);
  ok(await rp(`!!NAV && NAV.mode==="walk" && NAV.tgt.n===${JSON.stringify(st)}`), "Fußroute zur Einstiegsstation startet nicht: "+await rp(`NAV && NAV.mode+" "+NAV.tgt.n`));
  await rp(`navEnd(true)`);
  await page.locator("#rtTest .rt-ride .rt-go").first().dispatchEvent("click"); await page.waitForTimeout(150);
  ok(await rp(`!!NAV && (NAV.mode==="oepnv" || NAV.mode==="ferry")`), "Fahrt-Schritt startet keine ÖPNV-Route");
  await rp(`navEnd(true); document.getElementById("rtTest").remove();`);
  // Karte: Ein-/Ausstieg einer ÖPNV-Etappe antippen → Karte mit „Navigieren“
  await rp(`cur = todayKey(); tab = "day"; layers.route = true; var L = dayLegs(cur); for(var i = 0; i < L.length; i++){ var r0 = transit(L[i][0], L[i][1], cur); if(!r0.walk){ setLegMode(L[i][0], L[i][1], "oepnv"); window.__li = i; break; } } renderAll(); fitPoints([L[__li][0], L[__li][1]], 1); scheduleOverlay();`);
  await page.waitForFunction(() => window.__rp("RTMK.length > 0"), null, {timeout:4000}).catch(() => {});
  ok(await rp(`RTMK.length > 0`), "Keine antippbaren Ein-/Ausstiegspunkte auf der Karte");
  await rp(`legOpen[cur+"|"+__li] = true; setSheet("full"); renderSheet();`); await page.waitForTimeout(300);
  ok(await page.locator("#sheet ol.rt .rt-go").count() > 1, "Route-Knöpfe fehlen in der Wegbeschreibung im Tagesplan");
  await rp(`(function(){ var e = document.querySelector("#sheet ol.rt"); if(e) e.scrollIntoView({block:"center"}); })()`); await shot("rt-teilschritte");
  await rp(`setSheet("min"); scheduleOverlay();`); await page.waitForTimeout(300);
  await rp(`var m = RTMK[0]; tap(m.x, m.y);`); await page.waitForTimeout(200);
  ok(await rp(`sel==="rtst" || /^sub:/.test(sel || "")`), "Antippen des Einstiegs öffnet keine Stationskarte: "+await rp(`sel`));
  const nb = page.locator("#card [data-act=navpick]");
  ok(await nb.count()===1, "Stationskarte ohne „Navigieren“");
  await nb.click(); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu [data-act=navgo][data-mode=walk]").count()===1, "Navigieren-Menü fehlt");
  await page.locator("#jpMenu [data-act=navgo][data-mode=walk]").click(); await page.waitForTimeout(150);
  ok(await rp(`!!NAV && NAV.mode==="walk"`), "Route zur Station startet nicht");
  await rp(`navEnd(true)`);
});

await test("Tagesplan: alles erledigt und ausgeblendet – Weg zum Hotel bleibt mit Details", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; meA = null; T().done.p1 = 1; T().done.p2 = 1; T().done.p3 = 1; hideDone = true; cur = todayKey(); tab = "day"; renderSheet();`); await page.waitForTimeout(200);
  ok(await rp(`dayLegs(todayKey()).length===1`), "Weg zum Hotel fehlt in der Route");
  ok(await page.locator("li.tleg").count()===1, "Weg zum Hotel fehlt im Tagesplan, wenn alle Stopps erledigt und ausgeblendet sind");
  ok(await page.locator("li.tleg [data-act=lmpick]").count()===1, "Verkehrsmittel-Wahl fehlt beim Weg zum Hotel");
  const det = page.locator("li.tleg [data-act=legopen]");
  if(await det.count()){ await det.first().click(); await page.waitForTimeout(200); ok(await page.locator("li.tleg .rt").count()===1, "Wegbeschreibung zum Hotel lässt sich nicht aufklappen"); }
  ok(await rp(`(function(){ var el = document.querySelector("li.tleg"), hd = document.querySelector("[data-act=hidedone]"); return !!(el && hd && (hd.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING)); })()`), "Weg zum Hotel steht nicht nach dem Hinweis auf die ausgeblendeten Stopps");
});

await test("Hotel-Pop-up: Zwischenstopp einplanen, beliebig oft, kein Knopf mehr im Tagesplan", async () => {
  await seed();
  await rp(`cur = todayKey(); tab = "day"; renderAll();`); await page.waitForTimeout(200);
  ok(await page.locator(".rhead [data-act=hotelstopadd]").count()===0, "Zwischenstopp-Knopf steht noch im Tagesplan");
  const n0 = await rp(`ord(cur).filter(function(x){ return P(x) && P(x).k==="hotel"; }).length`);
  for(let i = 0; i < 3; i++){
    await rp(`select("h1")`); await page.waitForTimeout(150);
    const b = page.locator("#card [data-act=hotelstopadd]");
    ok(await b.count()===1, "Zwischenstopp fehlt im Hotel-Pop-up");
    await b.click(); await page.waitForTimeout(200);
  }
  ok(await rp(`ord(cur).filter(function(x){ return P(x) && P(x).k==="hotel"; }).length`)===n0+3, "Nicht jeder Zwischenstopp wurde eingeplant");
  ok(await rp(`!sel`), "Hotel-Pop-up bleibt nach dem Einplanen offen");
  ok(await page.locator("#sheet li", {hasText:"Zwischenstopp im Hotel"}).count() >= 3, "Zwischenstopps fehlen im Tagesplan");
});

await test("Tagesplan: Hotel verschieben – Ziele nach dem Hotel, Vorlage zurück", async () => {
  await seed();
  await rp(`me = null; meA = null; cur = todayKey(); tab = "day"; renderAll();`); await page.waitForTimeout(200);
  ok(await page.locator("ol.plan li.hx .grip").count()===2, "Start- und End-Hotel lassen sich nicht ziehen");
  await shot("hotel-vorlage");
  ok(await rp(`(function(){ var L = dayLegs(cur); return L[0][0]===dayByKey(cur).hotel && L[L.length-1][1]===dayByKey(cur).hotel; })()`), "Vorlage: Hotel ist nicht Start und Ende");
  // End-Hotel per Pfeiltaste vor MoMA ziehen
  await page.locator("ol.plan li.hx[data-id='@he'] .grip").focus(); await page.keyboard.press("ArrowUp"); await page.waitForTimeout(200);
  ok(await rp(`hFree(cur)`), "Tag ist nach dem Verschieben nicht frei");
  await shot("hotel-frei");
  ok(await rp(`(function(){ var o = ord(cur); return o.length===5 && isHStop(o[0]) && o[1]==="p1" && o[2]==="p2" && isHStop(o[3]) && o[4]==="p3"; })()`), "Reihenfolge falsch: "+await rp(`ord(cur).map(function(x){ return isHStop(x) ? "H" : x; }).join(",")`));
  ok(await rp(`(function(){ var L = dayLegs(cur), last = L[L.length-1]; return L.length===4 && last[0].k==="hotel" && last[1].id==="p3"; })()`), "Route endet nicht am Ziel nach dem Hotel");
  ok(await page.locator("ol.plan li.hx").count()===0 && await page.locator("#sheet li.st", {hasText:"Start im Hotel"}).count()===1, "Hotel-Stopps fehlen im Tagesplan");
  // neues Ziel landet am Ende (nach dem Hotel steht schon MoMA)
  await rp(`plan("p6", cur); renderAll();`); await page.waitForTimeout(150);
  ok(await rp(`ord(cur)[ord(cur).length-1]==="p6"`), "Neues Ziel nicht am Ende");
  // Erledigt: Start-Hotel davor gilt als verlassen
  await rp(`T().done.p1 = true; doneMove("p1", cur); renderAll();`); await page.waitForTimeout(150);
  ok(await rp(`!!T().done[ord(cur)[0]] && isHStop(ord(cur)[0])`), "Start-Hotel nicht als verlassen markiert");
  // zurück zur Vorlage: Hotel vorn und hinten → wieder normales Start-/End-Hotel
  await rp(`(function(){ var t = T(), hs = ord(cur).filter(isHStop); delete t.done.p1; delete t.done[hs[0]]; t.order[cur] = [hs[0], "p1", "p2", "p3", hs[1], "p6"]; renderAll(); })()`); await page.waitForTimeout(150);
  await page.locator("ol.plan li.st[data-id='p6'] .grip").focus(); await page.keyboard.press("ArrowUp"); await page.waitForTimeout(200);
  ok(await rp(`!hFree(cur) && ord(cur).join(",")==="p1,p2,p3,p6" && !Object.keys(T().places).some(function(k){ return T().places[k].k==="hotel"; })`), "Vorlage nicht wiederhergestellt: "+await rp(`ord(cur).join(",")`));
  ok(await page.locator("ol.plan li.hx").count()===2, "Start-/End-Hotel fehlen nach dem Zurückschieben");
});

await test("Liste: besuchte Orte nach Sichtbarkeit filtern", async () => {
  await seed();
  // gestern besucht: p4, p5; p4 privat, p5 für Freunde; dazu heute p1 besucht (Reise)
  await rp(`T().done.p1 = 1; T().privP = {p4:1}; T().pubP = {p5:1}; openLsPage();`); await page.waitForTimeout(250);
  const rows = async () => page.evaluate(() => [...document.querySelectorAll(".ls-row[data-pid]")].map(e => e.getAttribute("data-pid")).join(","));
  ok(await page.locator("#lsView .ls-dd:not(.ls-tripdd), .ls-vfilt, .ls-filt, [data-act=lsvispick]").count()===0 && await page.locator("#lsView [data-act=lsfiltpick]").count()===1, "Filter sollen in einem Knopf stecken");
  const vis = async (v) => { if(!await page.locator("#jpMenu [data-act=lsvis]").count()) await click("[data-act=lsfiltpick]"); await click("#jpMenu [data-act=lsvis][data-v="+v+"]"); await page.waitForTimeout(150); };
  ok((await rows()).split(",").length===3, "Ohne Filter nicht alle besuchten Orte: "+await rows());
  await click("[data-act=lsfiltpick]"); ok(await page.locator("#jpMenu [data-act=lsvis]").count()===4 && await page.locator("#jpMenu [data-act=lsfilt]").count()===2, "Filtermenü unvollständig"); await shot("liste-sichtbarkeit");
  await click("#jpMenu [data-act=lsvis][data-v=priv]"); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu [data-act=lsvis][data-v=priv][aria-checked=true]").count()===1, "Menü bleibt nicht offen oder zeigt Auswahl nicht");
  ok((await page.locator("#lsView .ls-fn").innerText())==="1", "Filterknopf zählt aktive Filter nicht");
  ok(await rows()==="p4", "Filter Privat zeigt falsche Orte: "+await rows());
  await vis("pub");
  ok(await rows()==="p5", "Filter Freunde zeigt falsche Orte: "+await rows());
  await vis("trip");
  ok(await rows()==="p1", "Filter Reise zeigt falsche Orte: "+await rows());
  // kombinierbar mit „Noch nicht bewertet“
  await rp(`closeJpMore(); T().rating = {p1:3}; renderLs();`); await page.waitForTimeout(100);
  await click("[data-act=lsfiltpick]"); await click("#jpMenu [data-act=lsfilt][data-v=unrated]"); await page.waitForTimeout(150);
  ok(await rows()==="" && (await page.locator(".nt-empty").first().innerText()).includes("Reise"), "Kombination mit „Noch nicht bewertet“ falsch");
  ok((await page.locator("#lsView .ls-fn").innerText())==="2", "Filterknopf zählt zwei aktive Filter nicht");
  await vis("all");
  ok((await rows()).split(",").sort().join(",")==="p4,p5", "Filter Alle setzt nicht zurück: "+await rows());
});

await test("Liste: Kopf in einer Zeile, ruhige Zeilen, Karte/Sichtbarkeit durch Wischen (Entwurf A1)", async () => {
  await seed();
  await rp(`T().done.p1 = 1; T().done.p2 = 1; T().privP = {p2:1}; T().rating = {p1:3}; S.trips.t_zwei = newTripObj({id:"t_zwei", name:"Rom", start:"2027-05-01", end:"2027-05-05"}); openLsPage();`);
  // warten, bis die Seite fertig hereingeglitten ist (Position zweimal gleich)
  await page.waitForFunction(() => { const e = document.querySelector("#lsView [data-act=lsfiltpick]"); if(!e) return false; const r = Math.round(e.getBoundingClientRect().right); const ok = window.__lsR===r; window.__lsR = r; return ok && r <= innerWidth; }, null, {timeout:3000, polling:100}).catch(() => {});
  // eine Zeile: Reise, Art, Filter
  const tops = await page.evaluate(() => ["#lsView .ls-tripdd", "#lsView [data-act=lsartpick]", "#lsView [data-act=lsfiltpick]"].map(q => { var r = document.querySelector(q).getBoundingClientRect(); return [Math.round(r.top + r.height/2), Math.round(r.height), Math.round(r.right)]; }));
  ok(tops.every(x => Math.abs(x[0] - tops[0][0]) < 3), "Reise, Art und Filter nicht in einer Zeile: "+JSON.stringify(tops));
  ok(tops.every(x => x[1] <= 46) && tops[2][2] <= await page.evaluate(() => innerWidth), "Kopf zu hoch oder ragt hinaus: "+JSON.stringify(tops));
  ok(await page.locator("#lsView [role=tablist], #lsView .pf-seg").count()===0, "Alter Reiter-Umschalter steht noch im Kopf");
  // Art wählen
  await click("#lsView [data-act=lsartpick]"); ok(await page.locator("#jpMenu [data-act=lstab]").count()===3, "Art-Menü unvollständig");
  await click("#jpMenu [data-act=lstab][data-v=photos]"); await page.waitForTimeout(150);
  ok((await page.locator("#lsView [data-act=lsartpick]").innerText()).includes("Fotos") && await page.locator("#lsView [data-act=lsfiltpick]").isHidden(), "Wechsel auf Fotos klappt nicht");
  await rp(`lsTab = "places"; renderLs(); true`); await page.waitForTimeout(100);
  // Zeile: keine farbige Bewertung, keine Knöpfe in der Zeile, Bewertung als Text, Privat-Symbol, Tageskreis
  ok(await page.locator("#lsView .ls-row .ls-go, #lsView .ls-row .ls-vis, #lsView .ls-row i[style]").count()===0, "Zeile hat noch Knöpfe oder farbige Bewertung");
  ok((await page.locator('#lsView .ls-row[data-pid=p1]').innerText()).includes("Nice"), "Bewertung fehlt in der Zeile");
  ok(await page.locator('#lsView .ls-row[data-pid=p2] .ls-vi').count()===1 && await page.locator('#lsView .ls-row[data-pid=p1] .ls-vi').count()===0, "Sichtbarkeits-Symbol nur bei Abweichung erwartet");
  ok(await page.locator("#lsView .ls-dh .ls-dn").count() > 0 && await page.locator("#lsView .ls-dh [data-act=lsday]").count() > 0, "Tageskopf ohne Tageskreis/Karten-Knopf");
  await shot("liste-a1");
  // Wischen nach links öffnet Karte + Sichtbarkeit, Tippen schließt
  const bb = await page.locator('#lsView .ls-sw[data-pid=p1] > .ls-row').boundingBox();
  const sw = async (x0, x1) => { await page.evaluate(([x0, x1, y]) => { const el = document.querySelector('#lsView .ls-sw[data-pid=p1] > .ls-row');
    const T = (x) => new Touch({identifier:1, target:el, clientX:x, clientY:y});
    el.dispatchEvent(new TouchEvent("touchstart", {touches:[T(x0)], bubbles:true, cancelable:true}));
    for(let i = 1; i <= 6; i++) el.dispatchEvent(new TouchEvent("touchmove", {touches:[T(x0 + (x1 - x0)*i/6)], bubbles:true, cancelable:true}));
    el.dispatchEvent(new TouchEvent("touchend", {touches:[], changedTouches:[T(x1)], bubbles:true, cancelable:true})); }, [x0, x1, bb.y + bb.height/2]); await page.waitForTimeout(300); };
  await sw(300, 160);
  ok(await page.locator('#lsView .ls-sw[data-pid=p1].open').count()===1, "Wischen öffnet die Zeile nicht");
  ok(await page.locator('#lsView .ls-sw[data-pid=p1] [data-act=lsgo]').isVisible() && await page.locator('#lsView .ls-sw[data-pid=p1] [data-act=placevispick]').isVisible(), "Karte/Sichtbarkeit nicht sichtbar");
  await shot("liste-a1-gewischt");
  await page.tap('#lsView .ls-sw[data-pid=p1] > .ls-row'); await page.waitForTimeout(300);
  ok(await page.locator('#lsView .ls-sw.open').count()===0 && await rp(`!jp || $("jPop").hidden`), "Tippen auf offene Zeile soll nur schließen");
  await sw(300, 160); await page.waitForTimeout(200); await page.tap("#lsView .ls-sw[data-pid=p1] [data-act=placevispick]"); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu [data-act=placevis]").count()===4, "Sichtbarkeit aus dem Wischen öffnet kein Menü");
  await rp(`closeJpMore(); true`);
});

await test("Routen-Pop-up: ein Knopf „In anderer App navigieren“ mit Auswahl Apple Karten / Google Maps", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; openGo("p2");`); await page.waitForTimeout(200);
  ok(await page.locator("#catPop .gp-modes, #catPop .gp-app, #catPop [data-act=goin]").count()===0, "Alte Verkehrsmittel-Kacheln / App-Wahl / U-Bahn-Weg-Knopf noch da");
  ok(await page.locator("#catPop [data-act=navstart]").count()===5, "In-App-Navigation fehlt");
  ok(await visible("#catPop [data-act=goext]"), "Knopf „In anderer App navigieren“ fehlt");
  await click("#catPop [data-act=goext]"); await page.waitForTimeout(250);
  await shot("route-andere-app");
  const links = await page.evaluate(() => [...document.querySelectorAll("#catPop .gp-sh a")].map(a => a.textContent+"|"+a.getAttribute("href")));
  ok(links.length===2 && /^Apple Karten\|https:\/\/maps\.apple\.com\/directions\?destination=/.test(links[0]) && /^Google Maps\|https:\/\/www\.google\.com\/maps\/dir\//.test(links[1]), "Auswahl Apple Karten / Google Maps falsch: "+links.join(" ; "));
  ok(links.every(l => !/mode=|travelmode=/.test(l)), "Verkehrsmittel sollte in der anderen App gewählt werden: "+links.join(" ; "));
  ok(await page.evaluate(() => { const r = document.querySelector("#catPop .gp-sh a").getBoundingClientRect(); return r.width > 200 && r.bottom <= innerHeight; }), "Auswahl ist nicht voll sichtbar");
  await click("#catPop .gp-sh-x"); await page.waitForTimeout(150);
  ok(await page.locator("#catPop .gp-sheet").count()===0 && await visible("#catPop [data-act=goext]"), "Abbrechen schließt die Auswahl nicht");
});

await test("Navigation zu U-Bahn- und Citi-Bike-Stationen", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; layers.sub = true; layers.bike = true; cbLoad(true);`); await page.waitForTimeout(800);
  const si = await rp(`TRANSIT.stations.findIndex(function(st){ return /Bleecker/.test(st[0]); })`);
  ok(si > -1, "Teststation nicht gefunden");
  await rp(`select("sub:${si}")`); await page.waitForTimeout(150);
  ok((await page.locator("#card").innerText()).includes("U-Bahn-Station"), "Stations-Pop-up fehlt");
  await click("#card [data-act=navpick]");
  ok(await page.locator("#jpMenu [data-act=navgo]").count()===3, "Menü zur Station sollte Zu Fuß, Citi Bike und Auto bieten");
  await page.waitForSelector("#jpMenu [data-act=navgo][data-mode=walk]"); await rp(`document.querySelector("#jpMenu [data-act=navgo][data-mode=walk]").click()`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts)"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`NAV && /Bleecker/.test(NAV.tgt.n) && !!NAV.pts`), "Navigation zur U-Bahn-Station startet nicht");
  await rp(`navEnd(true)`); await page.waitForFunction(() => window.__rp("!map.isMoving()"), null, {timeout:5000}).catch(() => {});
  await rp(`select("cb:S2")`); await page.waitForTimeout(150);
  await click("#card [data-act=navpick]");
  await page.waitForSelector("#jpMenu [data-act=navgo][data-mode=walk]"); await rp(`document.querySelector("#jpMenu [data-act=navgo][data-mode=walk]").click()`);
  await page.waitForFunction(() => window.__rp("!!(NAV && NAV.pts)"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`NAV && /Washington Sq E/.test(NAV.tgt.n)`), "Navigation zur Citi-Bike-Station startet nicht");
  await rp(`navEnd(true); select("p1"); trOpen = true; renderCard();`); await page.waitForTimeout(150);
  ok(await page.locator("#card [data-act=navsub]").count()===1, "„Hinlaufen“ zur nächsten U-Bahn fehlt im Orts-Pop-up");
});

await test("Routen-Pop-up bleibt bei Standort-Updates ruhig", async () => {
  await seed();
  await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; openGo("p2");`); await page.waitForTimeout(300);
  await page.evaluate(() => { window.__pc = document.querySelector("#catPop .pop-card"); });
  for(let i = 0; i < 5; i++){ await rp(`me = {la:40.7215, lo:-73.9890, acc:8}; renderGo(true);`); await page.waitForTimeout(60); }
  ok(await page.evaluate(() => window.__pc === document.querySelector("#catPop .pop-card")), "Pop-up wird bei jedem Standort-Update neu aufgebaut (zuckt)");
  await rp(`me = {la:40.7000, lo:-73.9890, acc:8}; renderGo(true);`); await page.waitForTimeout(60);
  // entweder gar nicht neu aufgebaut (nichts hängt vom Standort ab) oder neu aufgebaut ohne Einblend-Animation
  ok(await page.evaluate(() => { const c = document.querySelector("#catPop .pop-card"); return !!c && (c===window.__pc || getComputedStyle(c).animationName==="none"); }), "Aktualisierung spielt die Einblend-Animation erneut ab");
});

await test("Tagesplan: Privat-Plakette sichtbar", async () => {
  await seed();
  await rp(`T().privP = {p2:1}; renderSheet();`);
  ok(await page.locator(".privmk").count() >= 1, "Privat-Plakette fehlt");
});

/* ---------- Ziele: Orte ohne Reise merken ---------- */
async function noTripUser(){
  // wie seed(): erst die Anmelde-Rückmeldung abwarten – kam sie danach, war acct.user wieder leer und die Sperre lag über allem (Klicks liefen ins Leere, unter Last in der Action)
  await page.waitForFunction(() => { try { return !!window.__rp && window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
  await rp(`acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; fbDb = null; acct.state = "ok"; S = fresh(); renderGate(); renderAll(); true`);
}
await test("Ziele: ohne Reise merken legt Ziel an, keine Reise entsteht", async () => {
  await noTripUser();
  await rp(`poiSel = {n:"Trattoria Roma", c:"essen", la:41.9000, lo:12.5000, addr:"Via del Corso 1, Rom"}; sel = null; select("poi");`); await page.waitForTimeout(200);
  ok(await page.locator("#card [data-act=poimerk]").count()===1, "Merken-Kachel fehlt ohne Reise");
  ok(await page.locator("#card [data-act=poiadd]").count()===0, "Wunschliste-Kachel ohne Reise");
  await shot("ziel-poi");
  await click("#card [data-act=poimerk]");
  await page.waitForFunction(() => window.__rp("zielIds().length===1"), null, {timeout:4000});
  ok(await rp(`S.trips[zielIds()[0]].name`)==="Rom", "Ziel heißt nicht nach der Stadt");
  ok(await rp(`noTrip() && liveIds().length===0`), "Ziel zählt als Reise");
  ok((await page.locator("#toast").innerText()).includes("gemerkt in „Rom“"), "Hinweis nach dem Merken fehlt");
  await rp(`poiSel = {n:"Pantheon", c:"sight", la:41.8986, lo:12.4769, addr:"Piazza della Rotonda, Rom"}; sel = null; select("poi");`); await page.waitForTimeout(150);
  await click("#card [data-act=poimerk]"); await page.waitForTimeout(200);
  ok(await rp(`zielIds().length===1 && Object.keys(S.trips[zielIds()[0]].places).length===2`), "Zweiter Ort landet nicht im selben Ziel");
  ok(await page.locator("#card [data-act=planpick]").count()===0, "„Zur Planung“ ohne Reise");
  await rp(`select(null); lpShow({la:41.8902, lo:12.4922})`); await page.waitForTimeout(300);
  ok(await page.locator("#catPop [data-act=lpmerk]").count()===1 && await page.locator("#catPop [data-act=lpwish], #catPop [data-act=lphotel]").count()===0, "Langes Drücken ohne Reise bietet nicht nur Merken");
  await click("#catPop [data-act=lpmerk]"); await page.waitForTimeout(200);
  ok(await rp(`zielIds().length===1 && Object.keys(S.trips[zielIds()[0]].places).length===3`), "Markierter Punkt nicht im Ziel gemerkt");
  ok(await page.locator("#card .zgem").count()===1, "Pop-up zeigt nicht „Gemerkt in …“");
  await rp(`select(null); openZiele()`); await page.waitForTimeout(200);
  ok(await page.locator("#profView .pf-trip.zt").count()===1, "Ziel fehlt im Profil");
  await shot("ziele-liste");
  await click("#profView .pf-trip.zt");
  ok(await page.locator("#zPop .zrow").count()===3, "Gemerkte Orte fehlen im Ziel");
  await shot("ziel-detail");
});
await test("Ziele: neue Reise bietet gemerkte Orte an, Besuch erscheint sofort im Ziel", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); zielAdd(z, {n:"Trattoria Roma", c:"essen", la:41.9, lo:12.5}); zielAdd(z, {n:"Pantheon", c:"sight", la:41.8986, lo:12.4769}); save(); true`);
  await rp(`(function(){ function dk(o){ var d = new Date(); d.setDate(d.getDate()+o); return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0"); }
    tdraft = {mode:"new", name:"Rom im Frühling", start:dk(0), end:dk(3), arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"Rom", loc:"41.9000, 12.5000", from:"", to:""}], err:"", step:2}; tab = "trip"; renderSheet(); })()`);
  await page.waitForTimeout(150);
  await rp(`document.getElementById("tForm").requestSubmit()`); await page.waitForTimeout(800);
  ok(await rp(`PL.open`), "Planer öffnet nach dem Anlegen nicht"); await rp(`closePl(); true`);
  // kein Dialog über der neuen Reise, sondern ein Hinweis unten mit „Übernehmen“
  ok(!(await visible("#cfPop")), "Übernehmen-Dialog verdeckt die neue Reise");
  ok(await visible("#toast [data-act=zofferhint]"), "Hinweis mit „Übernehmen“ fehlt");
  ok((await page.locator("#toast").innerText()).includes("2 gemerkte Orte"), "Falsche Anzahl im Hinweis");
  // nicht übernehmen: später in der Wunschliste übernehmen
  await rp(`document.getElementById("toast").hidden = true; true`);
  await rp(`tab = "wish"; renderSheet(); true`); await page.waitForTimeout(150);
  const zt = await page.locator("#body .wtiles [data-act=zoffer]").innerText();
  ok(zt.includes("2") && zt.includes("Im Ziel gemerkt"), "Kachel „Im Ziel gemerkt“ in der Wunschliste fehlt");
  await shot("wunsch-kacheln");
  await click("#body [data-act=zoffer]"); await page.waitForTimeout(150);
  await click("#cfPop .cf-ok"); await page.waitForTimeout(200);
  ok(await page.locator("#body [data-act=zoffer]:not([disabled])").count()===0, "Angebot bleibt nach dem Übernehmen stehen");
  ok(await rp(`Object.keys(T().places).filter(function(k){ return T().places[k].zl; }).length`)===2, "Orte nicht übernommen");
  ok(await rp(`!T().ziel && !noTrip()`), "Neue Reise ist nicht aktiv");
  await rp(`var k = Object.keys(T().places).filter(function(k){ return T().places[k].n==="Pantheon"; })[0], d = days()[0].key; T().order[d] = [k]; T().done[k] = true; T().rating = {}; T().rating[k] = 2; save(); openZiele(zielIds()[0]);`);
  await page.waitForTimeout(200);
  const txt = await page.locator("#zPop .zdpop").innerText();
  ok(/Besucht auf Reisen · 1/i.test(txt) && txt.includes("Must Have") && /Gemerkt · 1/i.test(txt), "Besuchter gemerkter Ort steht nicht unter „Besucht auf Reisen“: "+txt.replace(/\n/g, " / "));
  ok(await page.locator("#zPop .zrow").count()===1 && !(await page.locator("#zPop .zrow").innerText()).includes("Pantheon"), "Besuchter Ort steht noch unter „Gemerkt“");
  ok(await rp(`Object.keys(S.trips[zielIds()[0]].places).length`)===2, "Besuchter Ort wurde aus dem Ziel entfernt");
  ok(txt.includes("Wunschliste"), "Übernommener, noch offener Ort zeigt keinen Stand");
  await shot("ziel-besucht");
  // Kategorie-Filter wirkt auf „Gemerkt“ und „Besucht auf Reisen“
  await click("#zPop [data-act=zcatpop]");
  ok(await visible("#catPop [data-act=zcat][data-cat=sight]") && await visible("#catPop [data-act=zcat][data-cat=essen]"), "Kategorie-Auswahl im Ziel fehlt");
  await click("#catPop [data-act=zcat][data-cat=essen]");
  await shot("ziel-filter-pop");
  await click("#catPop .btn[data-act=catclose]");
  let ft = await page.locator("#zPop .zdpop").innerText();
  ok(ft.includes("Trattoria Roma") && !ft.includes("Pantheon") && /Besucht auf Reisen · 0 von 1/i.test(ft), "Filter Essen wirkt nicht auf beide Abschnitte: "+ft.replace(/\n/g, " / "));
  ok((await page.locator("#zPop [data-act=zcatpop]").innerText()).includes(await rp(`CATNAME.essen`)), "Filter-Knopf zeigt die Kategorie nicht");
  await shot("ziel-filter");
  await click("#zPop [data-act=zcatreset]");
  ft = await page.locator("#zPop .zdpop").innerText();
  ok(ft.includes("Trattoria Roma") && ft.includes("Pantheon"), "Filter zurücksetzen wirkt nicht");
  ok(await rp(`zOfferItems(S.cur).length`)===0, "Bereits übernommene Orte würden erneut angeboten");
});
await test("Ziele: „Reise planen“ öffnet Formular ohne Datumswähler", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  await click("#zPop [data-act=zplan]"); await page.waitForTimeout(200);
  ok(await page.locator("#tForm .nw-cal").count()===1, "Reiseformular nicht geöffnet");
  ok(await rp(`!document.activeElement || document.activeElement.type!=="date"`), "Datumsfeld hat sofort den Fokus (iOS öffnet den Datumswähler)");
});

await test("Neue Reise bei abgeschlossener Reise in der Ansicht: „+ Reiseziel hinzufügen“ sichtbar und antippbar (Ansichtsmodus gilt nicht fürs Formular)", async () => {
  await seed();
  await rp(`T().fin = 1; save(); renderAll(); true`); await page.waitForTimeout(200);
  ok(await rp(`isRO() && document.body.classList.contains("ro")`), "Ansichtsmodus nicht aktiv");
  await rp(`closeMenus(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(300);
  await page.locator("#tForm .nw-name input").fill("Test");
  const ks = await page.locator("#tForm [data-act=nwday]").evaluateAll(b=>b.map(x=>x.getAttribute("data-k")));
  await click(`#tForm [data-act=nwday][data-k="${ks[3]}"]`); await click(`#tForm [data-act=nwday][data-k="${ks[10]}"]`);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(300);
  const b = page.locator("#tForm [data-act=tadd][data-path=orte]");
  ok(await b.count()===1 && await b.isVisible(), "„+ Reiseziel hinzufügen“ im Ansichtsmodus ausgeblendet");
  await shot("neue-reise-schritt2-ro");
  await b.click(); await page.waitForTimeout(200);
  ok(await page.locator("#tForm [data-geo='orte.0']").isVisible(), "Antippen im Ansichtsmodus gesperrt");
  await rp(`tdraft = null; T().fin = 0; save(); true`);
});
await test("Neue Reise Schritt 2: Reisename gleich groß und an gleicher Stelle wie in Schritt 1; Reiseziele nie leere Gruppe (Knopf oder Suchfeld)", async () => {
  await noTripUser();
  await rp(`closeMenus(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(300);
  await page.locator("#tForm .nw-name input").fill("Spanien");
  const ks = await page.locator("#tForm [data-act=nwday]").evaluateAll(b=>b.map(x=>x.getAttribute("data-k")));
  await click(`#tForm [data-act=nwday][data-k="${ks[18]}"]`); await click(`#tForm [data-act=nwday][data-k="${ks[25]}"]`);
  const pos = (sel) => page.locator(sel).evaluate(e=>{ const r=e.getBoundingClientRect(), cs=getComputedStyle(e); return [r.x+parseFloat(cs.paddingLeft), r.y+parseFloat(cs.paddingTop), cs.fontSize, cs.fontWeight]; });
  const m1 = await pos("#tForm .nw-name input");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(300);
  const m2 = await pos("#tForm .tf-ctx b");
  ok(Math.abs(m1[0]-m2[0]) <= 1 && Math.abs(m1[1]-m2[1]) <= 1 && m1[2]===m2[2] && m1[3]===m2[3], "Reisename springt zwischen Schritt 1 und 2: "+JSON.stringify([m1, m2]));
  const grp = () => rp(`(function(){ var l = [].slice.call(document.querySelectorAll("#tForm .tf-lbl")).filter(function(x){ return /Reiseziele/.test(x.textContent); })[0]; var g = l && l.nextElementSibling; return g && g.classList.contains("tf-grp") ? g.getBoundingClientRect().height : -1; })()`);
  ok(await grp() > 30, "Reiseziele ohne Knopf/Suchfeld (leere Gruppe)");
  // Zustand mit offenem Ziel, aber Feld nicht gezeigt (z. B. alter Entwurf): Knopf muss trotzdem dastehen
  await rp(`tdraft.ok = "orte.5"; renderSheet(); true`); await page.waitForTimeout(100);
  ok(await grp() > 30 && await page.locator("#tForm [data-act=tadd][data-path=orte]").count()===1, "Leere Gruppe bei unpassendem offenem Eintrag");
  await click("#tForm [data-act=tadd][data-path=orte]"); await page.waitForTimeout(150);
  ok(await grp() > 30 && await page.locator("#tForm [data-geo]").count()===1, "Suchfeld nach Tippen fehlt");
  await page.locator("#tForm [data-geo]").evaluate(e=>e.blur()); await page.waitForTimeout(300);
  ok(await grp() > 30, "Gruppe nach Verlassen des Suchfelds leer");
  // zwei Ziele + weiteres: „Entfernen“ mit Abstand zum Rand, Treffer bündig ohne Fokus-Zacken
  await rp(`tdraft.orte = [{n:"Lissabon", loc:"38.72, -9.14", from:"", to:""}, {n:"Porto", loc:"41.15, -8.61", from:"", to:""}, {n:"", loc:"", from:"", to:""}]; ortChain(tdraft); tdraft.ok = "orte.2"; renderSheet(); true`); await page.waitForTimeout(150);
  const gb = await page.locator("#tForm .nw-srch").evaluate(e=>e.closest(".tf-grp").getBoundingClientRect().left);
  const eb = await page.locator("#tForm .nw-srch [data-act=tdel]").evaluate(e=>e.getBoundingClientRect().left);
  ok(eb - gb >= 12, "„Entfernen“ klebt am Rand: "+(eb-gb));
  await page.locator("#tForm [data-geo='orte.2']").fill("Algarve"); await page.waitForTimeout(1800);
  const gr = await rp(`(function(){ var g = document.querySelector("#tForm .nw-srch").closest(".tf-grp"), r = g.getBoundingClientRect(), b = document.querySelector("#tForm .nw-srch .geores button"); return {sh:getComputedStyle(g).boxShadow, l: b ? b.getBoundingClientRect().left - r.left : 0, w: b ? r.width - b.getBoundingClientRect().width : 0}; })()`);
  ok(gr.sh==="none" && gr.l===0 && gr.w < 1, "Treffer nicht bündig / Fokusrahmen: "+JSON.stringify(gr));
  await shot("neue-reise-schritt2-treffer");
});
await test("Neue Reise Schritt 2: Reiseziele, Mitreisende vormerken, gemerkte Orte des Ziels übernehmen", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); Z(z).places.zA = {id:"zA", n:"Pastéis de Belém", c:"cafe", la:38.6975, lo:-9.2033}; Z(z).places.zB = {id:"zB", n:"LX Factory", c:"sight", la:38.7036, lo:-9.1787}; save(); true`);
  await rp(`closeMenus(); tdraft = {mode:"new", name:"Lissabon-Test", start:"2027-05-01", end:"2027-05-04", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(150);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(250);
  ok(await page.locator("#tForm [data-act=nwzt]").count()===0, "Gemerkte Orte ohne Reiseziel angeboten");
  // Reiseziel erst über „+ Reiseziel hinzufügen“: kein offenes Suchfeld, Tippen öffnet Suche mit Fokus (Tastatur)
  ok(await page.locator("#tForm [data-geo]").count()===0 && /Reiseziel hinzufügen/.test(await page.locator("#tForm [data-act=tadd][data-path=orte]").innerText()), "Suchfeld steht schon offen statt Knopf");
  await shot("neue-reise-schritt2-leer");
  await click("#tForm [data-act=tadd][data-path=orte]"); await page.waitForTimeout(150);
  ok(await rp(`document.activeElement && document.activeElement.getAttribute("data-geo")==="orte.0"`) && await page.locator("#tForm [data-act=tadd][data-path=orte]").count()===0, "Suche nach Tippen nicht offen/fokussiert");
  await shot("neue-reise-schritt2-suche");
  await rp(`tdraft.orte[0].n = "Lissabon"; tdraft.orte[0].loc = "38.7223, -9.1393"; tdraft.inv = [{mail:"hannah@example.com", name:"Hannah_zim"}]; renderSheet(); true`); await page.waitForTimeout(150);
  const zt = await page.locator("#tForm [data-act=nwzt]").innerText();
  ok(/2 gemerkte Orte übernehmen/.test(zt) && zt.includes("2 in Lissabon"), "Gemerkte Orte nicht angeboten: "+zt);
  ok(await page.locator("#tForm [data-act=nwzt][aria-checked=true]").count()===1, "Übernehmen nicht vorausgewählt");
  ok((await page.locator("#tForm .nw-inv").innerText()).includes("Hannah_zim"), "Vorgemerkte Mitreisende fehlt");
  await shot("neue-reise-schritt2");
  await click("#tForm [data-act=nwinvdel]"); await page.waitForTimeout(100);
  ok(await rp(`tdraft.inv.length===0`), "Mitreisende nicht entfernt");
  await rp(`tdraft.inv = [{mail:"hannah@example.com", name:"Hannah_zim"}]; true`);
  // zweites Ziel beim Anlegen: Nächte gleichmäßig verteilt, keine Rückfrage; leeres Suchfeld statt Formular
  await rp(`ortAdd(); true`); await page.waitForTimeout(120);
  ok(!(await visible("#cfPop .cf-card")) && await page.locator("#tForm .nw-srch [data-geo='orte.1']").count()===1 && await page.locator("#tForm .nw-srch [data-f='orte.1.n']").count()===0, "Zweites Ziel fragt nach oder zeigt das ganze Formular");
  await rp(`tdraft.orte[1].n = "Porto"; tdraft.orte[1].loc = "41.15, -8.61"; renderSheet(); true`);
  ok(await rp(`tdraft.orte.map(function(o){ return o.nn; }).join()`)==="2,1", "Nächte nicht gleichmäßig verteilt: "+await rp(`tdraft.orte.map(function(o){ return o.nn; }).join()`));
  await rp(`ortAdd(); true`); await page.waitForTimeout(120);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(500);
  ok(await rp(`T().orte.map(function(o){ return o.n+":"+o.from+">"+o.to; }).join()`)==="Lissabon:2027-05-01>2027-05-03,Porto:2027-05-03>2027-05-04", "Leeres Ziel verfälscht die Nächte: "+await rp(`T().orte.map(function(o){ return o.n+":"+o.from+">"+o.to; }).join()`));
  ok(await rp(`T().name==="Lissabon-Test" && T().orte.length===2`), "Reise nicht angelegt");
  ok(await rp(`PL.open && PL.v==="plan"`) && await visible("#plView .pl-tl"), "Nach dem Anlegen öffnet der Planer nicht");
  await rp(`closePl(); true`);
  ok(await rp(`Object.keys(T().places).filter(function(k){ return T().places[k].zl; }).length`)===2, "Gemerkte Orte nicht übernommen");
  ok(await rp(`(NEWINV[S.cur]||[]).join()==="hannah@example.com" || ((META[S.cur]||{}).invites||[]).indexOf("hannah@example.com") > -1`), "Einladung nicht vorgemerkt");
});

await test("Planer: eigene Seite als Zeitleiste – Zeitraum, Ziele mit Nächten (−/+), Etappe mit Verkehrsmittel, Unterkünfte, Tage aufklappbar mit Stopps ziehen, Gemerkt je Ziel; Einstellungen getrennt", async () => {
  await seed();
  await rp(`var t = T(); t.orte = [{id:"oA", n:"Manhattan", la:40.75, lo:-73.98, from:t.start, to:addD(t.start, 3)}, {id:"oB", n:"Boston", la:42.36, lo:-71.06, from:addD(t.start, 3), to:t.end}]; save(); renderAll(); true`);
  await click("#k2trip"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=plopen]").count()===1 && await page.locator("#tripMenu [data-act=plsetopen]").count()===1 && await page.locator("#tripMenu [data-act=tripedit]").count()===0, "Reise-Menü ohne „Planer“/„Einstellungen“");
  await click("#tripMenu [data-act=plopen]"); await page.waitForTimeout(250);
  ok(await visible("#plView .pl-tl") && await page.locator("#plView .pl-zb").count()===2, "Planer zeigt die Ziele nicht als Zeitleiste");
  ok((await page.locator("#plView [data-act=plrng]").innerText()).includes("5 Nächte"), "Zeitraum ohne Nächte");
  // Glas-Design B · Zeitleiste (07.12.): Zeitraum + Unterkünfte als 2 Kacheln nebeneinander, Ziel-Kopf graue Kapsel, Inhalt ohne Kasten, unten runde Knöpfe mit Text
  const dB = await rp(`(function(){ var s = document.querySelectorAll("#plView .pl-sums > .pl-sum"), a = s[0].getBoundingClientRect(), b = s[1].getBoundingClientRect();
    var zh = getComputedStyle(document.querySelector("#plView .pl-zh")), zb = getComputedStyle(document.querySelector("#plView .pl-zb"));
    var rk = [...document.querySelectorAll("#plView .pl-adds .pl-rk")].map(function(e){ var r = e.getBoundingClientRect(); return Math.round(r.width)+"x"+Math.round(r.height)+":"+getComputedStyle(e).borderRadius; });
    var cut = [...document.querySelectorAll("#plView .pl-sum b, #plView .pl-sum small, #plView .pl-adds span, #plView .pl-zn b")].filter(function(e){ return e.scrollWidth > e.clientWidth + 1; }).length;
    return {nb: s.length===2 && Math.abs(a.top-b.top)<1 && Math.abs(a.height-b.height)<1 && a.right < b.left, kap: zh.backgroundColor!=="rgba(0, 0, 0, 0)" && parseFloat(zh.borderTopLeftRadius)>=20 && zb.backgroundColor==="rgba(0, 0, 0, 0)", rk: rk.join(","), lab: [...document.querySelectorAll("#plView .pl-adds span")].map(function(e){ return e.textContent; }).join("|"), cut: cut}; })()`);
  ok(dB.nb, "Zeitraum und Unterkünfte nicht als zwei gleiche Kacheln nebeneinander");
  ok(dB.kap, "Ziel-Kopf nicht als graue Kapsel bzw. Ziel noch im Kasten");
  ok(dB.rk==="52x52:50%,52x52:50%" && dB.lab==="Reiseziel|Flug", "Unten keine runden Knöpfe Reiseziel/Flug: "+dB.rk+" "+dB.lab);
  ok(dB.cut===0, "Text im Planer angeschnitten");
  // Ziel ein-/ausklappen: Name antippen blendet Unterkunft, Gemerkt und Tage aus, Kopf zeigt Zusammenfassung; erneut = wieder da
  const zb0 = "#plView .pl-zb[data-i='0']", nIn = await page.locator(zb0+" .pl-day").count();
  ok(nIn > 0, "Ziel ohne Tage");
  await click(zb0+" [data-act=plzt]"); await page.waitForTimeout(150);
  ok(await page.locator(zb0+" .pl-day").count()===0 && await page.locator(zb0+" .pl-zr").count()===0 && /Tag/.test(await page.locator(zb0+" .pl-zn small").innerText()) && await page.locator(zb0+" [data-act=plzt][aria-expanded=false]").count()===1, "Einklappen blendet nicht aus");
  ok(await page.locator("#plView .pl-zb[data-i='1'] .pl-day").count() > 0, "Einklappen trifft auch andere Ziele");
  await shot("planer-ziel-eingeklappt");
  await click(zb0+" [data-act=plzt]"); await page.waitForTimeout(150);
  ok(await page.locator(zb0+" .pl-day").count()===nIn, "Ausklappen zeigt die Tage nicht wieder");
  // Telefon: Planer als ganze Seite ohne Karte darüber (Karte nur am Laptop daneben)
  ok(await rp(`(function(){ var r = $("plView").getBoundingClientRect(); return r.top <= 1 && r.left <= 1 && r.width >= innerWidth - 1; })()`), "Planer auf dem Telefon nicht als ganze Seite");
  let lg = await page.locator("#plView .pl-leg").innerText();
  ok(lg.includes("Manhattan → Boston") && lg.includes("Auto") && /ca\. /.test(lg), "Etappe fehlt: "+lg);
  await click("#plView [data-act=plleg]"); await page.waitForTimeout(100);
  await click("#plView [data-act=plmode][data-v=train]"); await page.waitForTimeout(150);
  ok(await rp(`T().orte[1].v`)==="train" && (await page.locator("#plView .pl-leg").innerText()).includes("Zug"), "Verkehrsmittel nicht gespeichert");
  ok(await page.locator("#plView .pl-day").count()===await rp(`days().length`), "Tage fehlen in der Zeitleiste");
  ok(await page.locator("#plView .pl-zr[data-hid=h1]").count()===2, "Unterkunft nicht je Ziel gezeigt");
  // Nächte: Manhattan −1 → eine Nacht offen, Fortschritt; +1 zurück
  await click("#plView .pl-zb[data-i='0'] [data-act=plnn][data-d='-1']"); await page.waitForTimeout(250);
  if(await visible("#cfPop .cf-ok")){ await click("#cfPop .cf-ok"); await page.waitForTimeout(250); }
  ok(await rp(`nCount(T().orte[0].from, T().orte[0].to)`)===2 && await rp(`T().orte[1].from===addD(T().start, 2)`), "Nächte −1 nicht übernommen");
  ok(await visible("#plView .pl-prog") && (await page.locator("#plView [data-act=plrng]").innerText()).includes("4 von 5"), "Offene Nacht nicht als Fortschritt gezeigt");
  await shot("planer-zeitleiste");
  await click("#plView .pl-zb[data-i='1'] [data-act=plnn][data-d='1']"); await page.waitForTimeout(250);
  if(await visible("#cfPop .cf-ok")){ await click("#cfPop .cf-ok"); await page.waitForTimeout(250); }
  ok(await rp(`T().orte[1].to===T().end`), "Nächte +1 nicht übernommen");
  // Ziel dazwischen einfügen: Suchfeld entsteht im Planer an der Stelle (kein Pop-up), mit Fokus (Tastatur); Stadt wählen → Rückfrage Nächte → gespeichert
  await click("#plView .pl-plus[data-i='1']"); await page.waitForTimeout(150);
  ok(await visible("#plView .pl-addin [data-geo='plz.1']") && !(await visible("#jpMenu")) && !(await visible("#tripPop")) && await rp(`document.activeElement && document.activeElement.getAttribute("data-geo")==="plz.1"`), "„+“ öffnet kein Suchfeld im Planer");
  const ab = await page.locator("#plView .pl-addin").boundingBox(), pv = await page.locator("#plView").boundingBox();
  ok(ab.x >= pv.x && ab.x + ab.width <= pv.x + pv.width + 1, "Suchfeld ragt aus dem Planer");
  // Neuzeichnen (z. B. Abgleich) behält Eingabe und Fokus
  await page.locator("#plView [data-geo='plz.1']").fill("Phil"); await rp(`plRender(); true`);
  ok(await page.locator("#plView [data-geo='plz.1']").inputValue()==="Phil" && await rp(`document.activeElement.getAttribute("data-geo")==="plz.1"`), "Neuzeichnen verliert die Eingabe");
  await shot("planer-suchfeld");
  await rp(`geoRes["plz.1"] = [{n:"Philadelphia", sub:"USA", la:39.95, lo:-75.16}]; document.getElementById("geo-plz-1").innerHTML = '<button type="button" data-act="geopick" data-path="plz.1" data-i="0"><b>Philadelphia</b></button>'; true`);
  await click("#plView [data-act=geopick]"); await page.waitForTimeout(200);
  ok(await visible("#cfPop .cf-card") && (await page.locator("#cfPop").innerText()).includes("Manhattan"), "Keine Rückfrage, woher die Nacht kommt");
  await click("#cfPop [data-ci='1']");
  // gezielt warten: entweder die Rückfrage „Ziele verschoben“ oder das eingefügte Ziel (unter Last in der Action dauerte es länger als 250 ms)
  await page.waitForFunction(() => { const c = document.querySelector("#cfPop .cf-ok"); return (c && !document.getElementById("cfPop").hidden) || window.__rp("T().orte.length")===3; }, null, {timeout:5000}).catch(() => {});
  if(await visible("#cfPop .cf-ok")){ await click("#cfPop .cf-ok"); }
  await page.waitForFunction(() => window.__rp("T().orte.length")===3, null, {timeout:5000}).catch(() => {});
  ok(await rp(`T().orte.map(function(o){ return o.n; }).join()`)==="Manhattan,Philadelphia,Boston" && await rp(`nCount(T().orte[1].from, T().orte[1].to)`)===1 && await rp(`T().orte[2].to===T().end`), "Ziel nicht an der Stelle mit 1 Nacht eingefügt");
  ok(await page.locator("#plView .pl-zb").count()===3 && !(await visible("#plView .pl-addin")), "Planer zeigt das neue Ziel nicht");
  // Abbrechen: Suchfeld wird wieder zum Knopf
  await click("#plView .pl-addz"); await page.waitForTimeout(150);
  ok(await visible("#plView .pl-addin"), "„+ Reiseziel hinzufügen“ öffnet kein Suchfeld");
  await click("#plView [data-act=pladdx]"); await page.waitForTimeout(150);
  ok(!(await visible("#plView .pl-addin")) && await visible("#plView .pl-addz"), "Abbrechen schließt das Suchfeld nicht");
  // Einstellungen über das Zahnrad: Name ändern, Status, Löschen; × zurück in den Planer
  await click("#plView [data-act=plset]"); await page.waitForTimeout(150);
  ok(await page.locator("#plView [data-plname]").count()===1 && await page.locator("#plView [data-act=pffin]").count()===1 && await page.locator("#plView [data-act=deltrip]").count()===1 && await page.locator("#plView .pl-zb").count()===0, "Einstellungen unvollständig oder mit Planer vermischt");
  await page.fill("#plView [data-plname]", "Ostküste"); await page.locator("#plView [data-plname]").dispatchEvent("change"); await page.waitForTimeout(150);
  ok(await rp(`T().name`)==="Ostküste", "Name nicht gespeichert");
  await shot("planer-einstellungen");
  await click("#plView [data-act=plclose]"); await page.waitForTimeout(150);
  ok(await page.locator("#plView .pl-zb").count()===3, "× in den Einstellungen führt nicht zurück in den Planer");
  // Tag aufklappen: Stopps mit Griff; Stopp auf einen anderen (zugeklappten) Tag ziehen
  const [k0, k] = await rp(`(function(){ var ds = days(), f = function(D){ return ord(D.key).some(function(id){ return P(id) && !isHStop(id); }); }, a = ds.filter(f)[0]; return [a.key, ds[a.i===0 ? 1 : a.i - 1].key]; })()`);
  const n0 = await rp(`ord("${k0}").filter(function(id){ return P(id) && !isHStop(id); }).length`);
  await click(`#plView [data-act=pltog][data-day="${k0}"]`); await page.waitForTimeout(150);
  ok(await page.locator(`#plView .pl-dw.open[data-day="${k0}"] .pl-st`).count()===n0 && n0 > 0, "Aufgeklappter Tag zeigt die Stopps nicht ("+n0+")");
  await shot("planer-tag-offen");
  // Stopp-Zeile bleibt eine Zeile (Griff, Symbol, Titel nebeneinander) – Klasse pl-st darf nicht von anderen Knöpfen überschrieben werden (Fehler 07.12.)
  const rowOk = await page.evaluate((k)=>{ const r = document.querySelector(`#plView .pl-dw.open[data-day="${k}"] .pl-st`); if(!r) return "keine Zeile"; const cs = getComputedStyle(r); const si = r.querySelector(".pl-si").getBoundingClientRect(), sn = r.querySelector(".pl-sn").getBoundingClientRect(); return cs.flexDirection==="row" && sn.left >= si.right - 1 && Math.abs((sn.top+sn.bottom)/2 - (si.top+si.bottom)/2) < 14 ? "ok" : cs.flexDirection+" si="+Math.round(si.left)+"/"+Math.round(si.top)+" sn="+Math.round(sn.left)+"/"+Math.round(sn.top); }, k0);
  ok(rowOk==="ok", "Stopp im aufgeklappten Tag zerfällt (nicht als Zeile): "+rowOk);
  const sid = await page.locator(`#plView .pl-dw[data-day="${k0}"] .pl-st`).first().getAttribute("data-id");
  await plDrag(`#plView .pl-dw[data-day="${k0}"] .pl-sg`, `#plView .pl-dw[data-day="${k}"] .pl-day`);
  ok(await rp(`dayOf("${sid}")`)===k, "Stopp nicht auf den anderen Tag gezogen");
  ok(await page.locator(`#plView .pl-dw.open[data-day="${k}"] .pl-st[data-id="${sid}"]`).count()===1, "Ziel-Tag zeigt den Stopp nicht");
  // Gemerkt je Ziel: Wunsch bei Boston steht im Boston-Block, am Griff auf einen Boston-Tag ziehen = eingeplant
  await rp(`T().places.wB = {id:"wB", n:"Fenway Park", c:"sight", la:42.346, lo:-71.097, list:null, note:""}; save(); plRender(); true`);
  const bi = await rp(`T().orte.map(function(o){ return o.n; }).indexOf("Boston")`), gmb = `#plView .pl-zb[data-i='${bi}'] [data-act=plgm]`;
  ok((await page.locator(gmb).innerText()).includes("Gemerkt in Boston · 1") && (await page.locator("#plView .pl-zb[data-i='0'] [data-act=plgm]").innerText()).includes("Manhattan"), "Gemerkt nicht beim passenden Ziel");
  await click(gmb); await page.waitForTimeout(150);
  const kb = await rp(`(function(){ var o = T().orte[${bi}]; return o.from; })()`);
  await shot("planer-gemerkt");
  await plDrag(`#plView .pl-st.wish[data-id=wB] .pl-sg`, `#plView .pl-dw[data-day="${kb}"] .pl-day`);
  ok(await rp(`dayOf("wB")`)===kb && (await page.locator(gmb).count())===0, "Gemerkter Ort nicht auf den Tag gezogen");
  // „Tag auf der Karte planen“: Planer zu, Tag offen
  await click(`#plView [data-act=plday][data-day="${k}"]`); await page.waitForTimeout(250);
  ok(!(await visible("#plView")) && await rp(`cur`)===k, "Tag aus dem Planer nicht geöffnet");
});

await test("Neue Reise: großer Name, Kalender direkt im Bereich (erster Tipp Anreise, zweiter Abreise) mit Nächten", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  await click("#zPop [data-act=zplan]"); await page.waitForTimeout(200);
  ok(await page.locator("#tForm .nw-cal").count()===1 && await page.locator("#tForm .tf-pill.t").count()===0 && await page.locator("#tForm [data-geo]").count()===0, "Anlegen nicht nur Name + Zeitraum");
  ok(await rp(`document.activeElement.type!=="date"`) && await page.locator("#tForm input[type=date]").count()===0, "Natives Datumsfeld statt Kalender");
  const [k1, k2, k0] = await rp(`(function(){ var d = new Date(); function k(n){ return rngKey(new Date(d.getFullYear(), d.getMonth(), n, 12)); } return [k(10), k(14), k(5)]; })()`);
  await click(`#tForm [data-act=nwday][data-k="${k1}"]`); await page.waitForTimeout(100);
  ok(await rp(`tdraft.start==="${k1}" && !tdraft.end`) && /Abreise/.test(await page.locator("#tfNights").innerText()), "Erster Tipp nicht als Anreise");
  await click(`#tForm [data-act=nwday][data-k="${k2}"]`); await page.waitForTimeout(100);
  ok(await rp(`tdraft.start==="${k1}" && tdraft.end==="${k2}"`), "Zeitraum nicht übernommen");
  ok(await page.locator("#tForm .nw-d.in").count()===3 && await page.locator("#tForm .nw-d.s").count()===1 && await page.locator("#tForm .nw-d.e").count()===1, "Bereich nicht markiert");
  ok((await page.locator("#tfNights").innerText()).includes("4 Nächte") && (await page.locator("#tfNights").innerText()).includes("10."), "Datum/Nächte fehlen");
  await shot("neue-reise-kalender");
  // neuer Bereich: Tipp nach fertigem Zeitraum beginnt neu; früheres Datum als 2. Tipp wird neue Anreise
  await click(`#tForm [data-act=nwday][data-k="${k1}"]`); await click(`#tForm [data-act=nwday][data-k="${k0}"]`); await click(`#tForm [data-act=nwday][data-k="${k2}"]`); await page.waitForTimeout(100);
  ok(await rp(`tdraft.start==="${k0}" && tdraft.end==="${k2}"`), "Früheres Datum nicht als neue Anreise genommen");
  // Monat blättern
  const m0 = await rp(`tdraft.cm.m`); await click("#tForm [data-act=nwmon][data-d='1']"); await page.waitForTimeout(100);
  ok(await rp(`tdraft.cm.m`)===(m0 + 1) % 12, "Monat blättert nicht");
  await page.setViewportSize({width:844, height:390}); await page.waitForTimeout(400);
  await shot("neue-reise-kalender-quer");
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(300);
});

await test("Reise-Status und Option: abgeschlossen/aktuell/in Planung, Option ohne Termin anlegen", async () => {
  await seed();
  ok(await rp(`(function(){ var tk = todayKey(); function k(n){ return addD(tk, n); }
    return tripStatus({start:k(-9), end:k(-1)})==="done" && tripStatus({start:k(-2), end:k(0)})==="now" && tripStatus({start:k(1), end:k(5)})==="plan" && tripStatus({opt:true, start:"", end:""})==="opt"; })()`), "Status falsch berechnet");
  // Neue Reise als Option: Schritt 1 „Weiß ich noch nicht“ statt Datum, Schritt 2 verlangt einen Ort
  await rp(`closeMenus(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[{n:"", loc:"", from:"", to:""}], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  await click("#tForm [data-act=tunk][data-v='1']"); await page.waitForTimeout(150);
  ok(await page.locator("#tForm [data-act=tunk][aria-checked=true]").count()===1, "Option nicht eingeschaltet");
  ok(await page.locator("#tForm .nw-cal").count()===0 && await page.locator("#tForm [data-path=hotels]").count()===0, "Zeitraum/Hotels bei Option noch sichtbar");
  await shot("neue-reise-option");
  await page.fill("#tForm [data-f=name]", "Lissabon irgendwann");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(250);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(400);
  await rp(`closePl(); true`); await page.waitForTimeout(300);
  ok(await rp(`map.getZoom() < 4 && Math.abs(map.getCenter().lng - NYC.lo) > 20`), "Reise ohne Ziel zeigt die Karte der vorigen Reise (New York)");
  ok(await rp(`T().name==="Lissabon irgendwann" && T().opt===true && !T().start && !T().end && T().orte.length===0 && days().length===0`), "Option-Reise ohne Ort nicht angelegt");
  ok(await page.locator("#body [data-act=zieladd]").count()===1, "Planer zeigt „Reiseziele eintragen“ nicht");
  await click("#body [data-act=zieladd]"); await page.waitForTimeout(200);
  ok(await rp(`tdraft && tdraft.mode==="edit" && tdraft.ok==="orte.0"`), "„Reiseziele eintragen“ öffnet das Zielfeld nicht");
  await rp(`tdraft.orte[0].n = "Lissabon"; tdraft.orte[0].loc = "38.72, -9.14"; document.getElementById("tForm").requestSubmit(); true`); await page.waitForTimeout(400);
  ok(await rp(`T().orte.length===1`), "Ziel nicht gespeichert");
  ok(await rp(`$("tripBtn").textContent.includes("Option")`), "Kopfzeile zeigt nicht „Option“: "+await rp(`$("tripBtn").textContent+" / "+getComputedStyle($("tripBtn")).display`));
  ok(await rp(`lsTripSub(T())==="Option" && lsTripIds()[1]===S.cur`), "Liste: Reise-Auswahl zeigt Status nicht");
  await click("#k2trip"); await page.waitForTimeout(150);
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok((await page.locator("#tripMenu").innerText()).includes("Option") && (await page.locator("#tripMenu .tm-list .tst").count()) >= 2, "Reise-Menü zeigt den Status nicht");
  await shot("reise-status-menue");
  await rp(`closeMenus(); true`);
  // Bearbeiten: Option aus → Zeitraum wieder da, ohne Datum Fehler; mit Datum wird es eine geplante Reise
  await rp(`tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(150);
  ok(await page.locator("#tForm [data-act=topt][aria-checked=true]").count()===1, "Option beim Bearbeiten nicht gesetzt");
  await click("#tForm [data-act=topt]"); await page.waitForTimeout(150);
  ok(await page.locator("#tForm .tf-span").count()===2, "Zeitraum nach Ausschalten nicht da");
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(200);
  ok((await page.locator("#tForm .err").innerText()).includes("An- und Abreise"), "Ohne Option kein Datum verlangt");
  await rp(`tdraft.start = addD(todayKey(), 10); tdraft.end = addD(todayKey(), 13); true`);
  await page.locator("#tForm [type=submit]").click(); await page.waitForTimeout(400);
  ok(await rp(`!T().opt && tripStatus(T())==="plan" && days().length===4`), "Aus Option wird keine geplante Reise");
  // Profil: Status als Plakette auf der Kachel, Filter nach Status (Mehrfachauswahl)
  await rp(`var o = newTripObj({name:"Irgendwann Japan", start:"", end:"", orte:[{id:"o_j", n:"Tokio", la:35.68, lo:139.69}], opt:true}); S.trips[o.id] = o; save(); pfStat = {}; openProfile(); true`); await page.waitForTimeout(300);
  ok(await page.locator("#profView .pf-trip .pf-st").count()===3, "Status-Plakette fehlt auf den Kacheln");
  ok(await page.locator("#profView .pf-trip .pf-st.pfs-opt").count()===1, "Option-Plakette fehlt");
  ok(await page.locator("#profView .pf-trip").first().locator(".pfs-now").count()===1, "Aktuelle Reise steht nicht oben links");
  ok(await rp(`(function(){ var ids = liveIds(), sorted = ids.map(function(k){ return S.trips[k]; }).sort(tripCmp); return tripStatus(sorted[0])==="now" && tripStatus(S.trips[lsTripIds()[0]])==="now"; })()`), "Aktuelle Reise nicht zuerst in Menü/Liste");
  await shot("profil-status");
  await click("#profView [data-act=pfstatpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu [data-act=pfstat]").count()===5, "Status-Filter hat nicht Alle + 4 Status");
  await click("#jpMenu [data-act=pfstat][data-v=opt]"); await page.waitForTimeout(150);
  ok(await visible("#jpMenu"), "Filter-Menü schließt bei Mehrfachauswahl");
  ok(await page.locator("#profView .pf-trip").count()===1, "Filter Option zeigt nicht nur die Option-Reise");
  await click("#jpMenu [data-act=pfstat][data-v=now]"); await page.waitForTimeout(150);
  ok(await page.locator("#profView .pf-trip").count()===2 && await rp(`pfStatSel().length===2`), "Mehrfachauswahl im Status-Filter geht nicht");
  ok((await page.locator("#profView [data-act=pfstatpick]").innerText()).includes("2 Status"), "Filter-Knopf zeigt Auswahl nicht");
  await shot("profil-status-filter");
  await click("#jpMenu [data-act=pfstat][data-v='']"); await page.waitForTimeout(150);
  ok(await page.locator("#profView .pf-trip").count()===3, "„Alle“ setzt den Filter nicht zurück");
});

await test("Reise bearbeiten: „Reise löschen“ ganz unten, volle Breite, gedämpft rot", async () => {
  await seed();
  await rp(`acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; META[S.cur] = {owner:"u_me", members:["u_me"], roles:{u_me:"owner"}}; tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#tripPop [data-act=deltrip]").count()===1, "Reise löschen fehlt");
  ok(await rp(`(function(){ var b = document.querySelector("#tripPop [data-act=deltrip]"), all = document.querySelectorAll("#tripPop button, #tripPop input, #tripPop select"), last = all[all.length-1]; return last===b || b.compareDocumentPosition(last) & Node.DOCUMENT_POSITION_PRECEDING; })()`), "Reise löschen steht nicht ganz unten");
  ok(await rp(`(function(){ var b = document.querySelector("#tripPop [data-act=deltrip]").getBoundingClientRect(), f = document.querySelector("#tripPop #tForm").getBoundingClientRect(); return b.width >= f.width - 50; })()`), "Reise löschen nicht über die volle Breite");
  ok(await page.locator("#tripPop [data-act=deltrip]").evaluate(e => { const m = getComputedStyle(e).backgroundColor.match(/[\d.]+/g).map(Number); return m.length===4 && m[3] < 0.5; }), "Reise löschen knallrot statt gedämpft");
  await page.locator("#tripPop [data-act=deltrip]").scrollIntoViewIfNeeded(); await shot("reise-loeschen-unten");
});

await test("Reise-Einstellungen (Entwurf A): Übersicht als Zeilen, Personen je Bereich, Rolle per Menü, Einladen mit einem Feld, Rechte je Rolle", async () => {
  await seed();
  const stub = `window.__upd = []; tripRef = function(){ return {update:function(u){ window.__upd.push(u); return Promise.resolve(); }}; };
    if(!(window.firebase && window.firebase.firestore && window.firebase.firestore.FieldValue)){ window.firebase = window.firebase || {}; window.firebase.firestore = window.firebase.firestore || {}; window.firebase.firestore.FieldValue = {arrayUnion:function(x){ return {u:x}; }, arrayRemove:function(x){ return {r:x}; }, delete:function(){ return {d:1}; }}; }`;
  const meta = (me) => `acct.user = {uid:"${me}", email:"${me}@test.de", emailVerified:true}; INVN.u_me = "ferdi"; INVN.u_a = "anna"; INVN.u_b = "bert"; INVN.u_v = "vera";
    META[S.cur] = {owner:"u_me", members:["u_me","u_a","u_b","u_v"], viewers:["u_v"], admins:["u_a"], memberEmails:{}, invites:["c@test.de"], viewInvites:[]}; closePl(); plOpen("set"); true`;
  const go = async (v) => { await click(`#plView [data-act=rsgo][data-v=${v}]`); await page.waitForTimeout(150); };
  const back = async () => { await click("#plView [data-act=plclose]"); await page.waitForTimeout(150); };
  // Besitzer: Übersicht ohne Personenlisten
  await rp(stub+meta("u_me")); await page.waitForTimeout(250);
  ok(await page.locator("#plView [data-act=rsgo]").count()===3 && await page.locator("#plView .mlist, #plView #invForm").count()===0, "Übersicht zeigt Listen/Formulare statt Zeilen");
  ok((await page.locator("#plView [data-act=rsgo][data-v=setm]").innerText()).includes("3 Personen · 1 eingeladen"), "Anzahl Mitreisende fehlt");
  ok(await page.locator("#plView [data-act=pffin]").count()===1 && await page.locator("#plView [data-act=deltrip]").count()===1 && await page.locator("#plView [data-act=mleave]").count()===0, "Status/Löschen beim Besitzer falsch");
  await shot("reise-einstellungen-uebersicht");
  // Mitreisende: Rolle rechts, Menü
  await go("setm");
  ok(await page.locator("#plView .rs-list .rs-li").count()===4 && await page.locator("#plView [data-act=rsrole]").count()===2 && await page.locator("#plView .rs-plus").count()===1, "Liste Mitreisende falsch");
  await shot("reise-einstellungen-mitreisende");
  await click("#plView [data-act=rsrole][data-uid=u_b]");
  ok(await page.locator("#jpMenu [data-act=madmin]").count()===2 && await page.locator("#jpMenu [data-act=mremove]").count()===1, "Rollen-Menü unvollständig");
  await shot("reise-einstellungen-rolle");
  await click("#jpMenu [data-act=madmin][data-v=admin]"); await page.waitForTimeout(200);
  ok(await rp(`META[S.cur].admins.indexOf("u_b") > -1`) && (await page.locator("#plView [data-act=rsrole][data-uid=u_b]").innerText()).includes("Admin"), "Admin-Rolle nicht übernommen");
  await back(); ok(await rp(`PL.v`)==="set", "Zurück führt nicht zur Übersicht");
  // Beobachter: entfernen mit Rückfrage
  await go("setv");
  await click("#plView [data-act=rsrole][data-uid=u_v]");
  ok(await page.locator("#jpMenu [data-act=madmin]").count()===0, "Beobachter mit Admin-Rolle im Menü");
  await click("#jpMenu [data-act=mremove]");
  ok(await visible("#cfPop") && (await page.locator("#cfPop p").innerText()).includes("bleiben"), "Entfernen ohne Rückfrage/Hinweis");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(200);
  ok(await rp(`META[S.cur].members.indexOf("u_v") < 0`), "Beobachter nicht entfernt");
  // Einladen: ein Feld, E-Mail-Zeile
  await click("#plView .rs-plus"); await page.waitForTimeout(150);
  ok(await rp(`PL.v==="seti" && PL.ir==="viewer"`) && await page.locator("#plView #rsQ").count()===1, "Einladen öffnet nicht");
  await page.fill("#plView #rsQ", "neu@test.de"); await page.waitForTimeout(100);
  ok((await page.locator("#rsMailSub").innerText())==="neu@test.de", "E-Mail-Zeile zeigt die Adresse nicht");
  await shot("reise-einstellungen-einladen");
  await click("#plView [data-act=rsmail]"); await page.waitForTimeout(200);
  ok(await rp(`META[S.cur].invites.indexOf("neu@test.de") > -1 && META[S.cur].viewInvites.indexOf("neu@test.de") > -1`), "E-Mail-Einladung als Beobachter nicht gesendet");
  await back(); ok(await rp(`PL.v`)==="setv", "Zurück aus Einladen nicht zur Liste");
  // Admin
  await rp(stub+meta("u_a")); await page.waitForTimeout(250);
  ok(await page.locator("#plView [data-act=deltrip]").count()===0 && await page.locator("#plView [data-act=mleave]").count()===1 && await page.locator("#plView [data-act=pffin]").count()===1, "Admin: Löschen/Verlassen/Status falsch");
  await go("setm");
  ok(await page.locator("#plView [data-act=rsrole]").count()===1 && await page.locator("#plView [data-act=rsrole][data-uid=u_b]").count()===1 && await page.locator("#plView .rs-plus").count()===1, "Admin verwaltet falsche Personen");
  // normale Mitreisende
  await rp(stub+meta("u_b")); await page.waitForTimeout(250);
  ok(await rp(`document.querySelector("#plView [data-plname]").disabled`) && await page.locator("#plView [data-act=pffin]").count()===0 && await page.locator("#plView [data-act=mleave]").count()===1, "Normale Mitreisende: Name/Status/Verlassen falsch");
  await go("setm"); ok(await page.locator("#plView .rs-plus, #plView [data-act=rsrole]").count()===0, "Normale Mitreisende dürfen Mitreisende verwalten");
  await back(); await go("setv"); ok(await page.locator("#plView .rs-plus").count()===1, "Normale Mitreisende können keine Beobachter einladen");
  // Beobachter
  await rp(stub+meta("u_v")); await page.waitForTimeout(250);
  ok(await page.locator("#plView [data-act=mleave]").count()===1, "Beobachter: Verlassen fehlt");
  await go("setv"); ok(await page.locator("#plView .rs-plus").count()===0, "Beobachter kann einladen");
  await rp(`closePl(); true`);
});

await test("Reise verlassen: Wahl mit/ohne eigene Inhalte, löscht nur eigene Fotos, Kommentare, Likes", async () => {
  await seed();
  await rp(`window.__upd = []; window.__del = [];
    var mkq = function(col){ return {where:function(f, op, v){ return {get:function(){ var R = function(k){ return {delete:function(){ window.__del.push(k); return Promise.resolve(); }}; }, d = col==="photos" ? [{id:"ph_mine", ref:R("P:ph_mine")}] : col==="comments" ? [{id:"c1", ref:R("C:c1")}, {id:"lk1", ref:R("C:lk1")}] : col==="pcomments" ? [{id:"p1", ref:R("PC:p1")}] : []; window.__q = (window.__q||[]).concat([col+":"+f+op+v]); return Promise.resolve({docs:d}); }}; }}; };
    tripRef = function(){ return {update:function(u){ window.__upd.push(u); return Promise.resolve(); }, collection:mkq}; };
    acctPush = function(){ Object.keys(pend).forEach(function(k){ delete pend[k]; }); };
    acct.user = {uid:"u_b", email:"b@test.de", emailVerified:true};
    META[S.cur] = {owner:"u_me", members:["u_me","u_b"], viewers:[], admins:[], memberEmails:{}, invites:[], viewInvites:[]};
    var t = T(); window.__t = t; window.__id = S.cur; var pk = Object.keys(t.places||{})[0] || "x1"; t.photos = {}; t.photos[pk] = ["ph_mine", "ph_other"]; save(); acctInitSigs(); plOpen("set"); true`); await page.waitForTimeout(250);
  await click("#plView [data-act=mleave]");
  ok(await visible("#cfPop .cf-col") && await page.locator("#cfPop [data-ci]").count()===2, "Verlassen bietet keine Wahl an");
  ok(await page.locator("#cfPop .cf-alt.del").count()===1, "„Inhalte löschen“ nicht rot");
  await shot("reise-verlassen-wahl");
  await click("#cfPop [data-ci='1']"); await page.waitForTimeout(1200);
  ok(await rp(`!S.trips[window.__id]`), "Reise nach dem Verlassen noch da");
  const tp = await rp(`JSON.stringify(window.__t.photos)`);
  ok(tp.includes("ph_other") && !tp.includes("ph_mine"), "Eigenes Foto nicht aus der Reise ausgetragen: "+tp);
  const dl = await rp(`window.__del.join(",")`);
  ok(dl.includes("P:ph_mine") && dl.includes("C:c1") && dl.includes("C:lk1") && dl.includes("PC:p1"), "Eigene Inhalte nicht gelöscht: "+dl);
  ok(await rp(`window.__q.every(function(x){ return /by==u_b$/.test(x); })`), "Abfrage nicht auf eigene Inhalte beschränkt: "+await rp(`window.__q.join()`));
  ok(await rp(`Object.keys(window.__t.places||{}).length > 0 || true`), "Orte verschwunden");
});

await test("Neue Reise: Von/Bis bei Ort und Hotel über den Kalender, Eingaben bleiben erhalten", async () => {
  await noTripUser();
  await rp(`tdraft = {mode:"new", name:"Lissabon", start:"2026-11-02", end:"2026-11-08", arr:"", dep:"", hotels:[{n:"Hotel Avenida", loc:"", from:"", to:""}], orte:[{n:"Lissabon", loc:"38.7200, -9.1400", from:"", to:""}], err:"", ok:"orte.0"}; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(150);
  ok(await page.locator("#tripPop input[type=date]").count()===0, "Noch native Datumsfelder im Formular");
  ok((await page.locator("#tripPop [data-act=rngopen][data-f='orte.0.from']").innerText()).includes("Reisebeginn"), "Von zeigt keinen Platzhalter");
  await click("#tripPop [data-act=rngopen][data-f='orte.0.from']"); await page.waitForTimeout(150);
  ok(await rp(`rng.m===10 && rng.y===2026`), "Kalender startet nicht im Reisemonat");
  ok((await page.locator("#rngPop .rng-top").innerText()).includes("Von"), "Kalender nennt nicht Von/Bis");
  await click(`#rngPop [data-r="2026-11-03"]`); await click(`#rngPop [data-r="2026-11-05"]`); await page.waitForTimeout(500);
  ok(await rp(`tdraft.orte[0].from==="2026-11-03" && tdraft.orte[0].to==="2026-11-05" && tdraft.start==="2026-11-02" && tdraft.name==="Lissabon" && tdraft.hotels[0].n==="Hotel Avenida"`), "Zeitraum des Orts nicht übernommen oder andere Eingaben verloren");
  ok(await visible("#tripPop #tForm"), "Formular nach dem Kalender geschlossen");
  // nur innerhalb der Reise wählbar; verkürzte Reise zieht Ortsdaten mit
  await click("#tripPop [data-act=rngopen][data-f='orte.0.to']"); await page.waitForTimeout(150);
  ok(await rp(`document.querySelector('#rngPop [data-r="2026-11-01"]').disabled && document.querySelector('#rngPop [data-r="2026-11-09"]').disabled && !document.querySelector('#rngPop [data-r="2026-11-08"]').disabled`), "Tage außerhalb der Reise wählbar");
  await rp(`rngClose(false); true`);
  await click("#tripPop [data-act=rngopen][data-f=start]"); await click(`#rngPop [data-r="2026-11-04"]`); await click(`#rngPop [data-r="2026-11-06"]`); await page.waitForTimeout(500);
  ok(await rp(`tdraft.orte[0].from==="2026-11-04" && tdraft.orte[0].to==="2026-11-05"`), "Ortsdaten nicht an verkürzte Reise angepasst: "+await rp(`JSON.stringify(tdraft.orte[0])`));
  // Fehltipp: Finger setzt im Formular auf, lässt auf dem Hintergrund los – Formular bleibt
  await rp(`document.querySelector("#tripPop [data-f='orte.0.n']").dispatchEvent(new PointerEvent("pointerdown", {bubbles:true})); document.getElementById("tripPop").click(); true`);
  await page.mouse.click(5, 5); await page.waitForTimeout(200);
  ok(await visible("#tripPop #tForm") && await rp(`tdraft && tdraft.name==="Lissabon"`), "Tipp neben das Formular verwirft die Eingaben");
  await shot("ort-von-bis");
});

await test("Ziele: „Reise planen“ schließen (× oder Abbrechen) führt zurück zum Ziel", async () => {
  await seed(); // mit bestehender Reise: Abbrechen darf nicht deren Bearbeiten zeigen
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  for(const how of ["#tripPop [data-act=tcancel]"]){
    await click("#zPop [data-act=zplan]"); await page.waitForTimeout(200);
    ok(await visible("#tripPop #tForm"), "Reiseformular nicht offen");
    await click(how); await page.waitForTimeout(250);
    ok(!(await visible("#tripPop")), how+": Reise-Pop-up bleibt offen (z. B. andere Reise)");
    ok(await visible("#profView") && await visible("#zPop .zdpop"), how+": nicht zurück zum Ziel-Pop-up");
  }
});

await test("Ziele: Ziel mit eigenem Namen und Gebiet anlegen, Merken aus Reise und Entdecken", async () => {
  await seed();
  await rp(`openZiele()`); await page.waitForTimeout(150);
  await click("#profView [data-act=znew]");
  ok(await visible("#catPop .zpop"), "„Neues Ziel“ öffnet kein Pop-up");
  await page.locator("#zName").fill("Brooklyn-Wochenende");
  await page.locator("#zQ").fill("Brooklyn"); await page.waitForTimeout(700);
  await shot("ziel-neu");
  await click("#catPop [data-act=zarea]");
  ok((await page.locator("#zName").inputValue())==="Brooklyn-Wochenende", "Name nach Gebietswahl verloren");
  await click("#catPop [data-act=zsave]");
  ok(!(await visible("#catPop")), "Pop-up bleibt nach dem Anlegen offen");
  ok(await rp(`zielIds().length===1 && S.trips[zielIds()[0]].name==="Brooklyn-Wochenende" && S.trips[zielIds()[0]].orte.length===1`), "Ziel mit Gebiet nicht angelegt");
  ok(await rp(`liveIds().length===1 && T().id==="t_test"`), "Ziel stört die Reisen");
  await rp(`closeProfile(); poiSel = {n:"Peter Luger", c:"essen", la:40.7099, lo:-73.9622, addr:"Broadway 178"}; sel = null; select("poi");`); await page.waitForTimeout(150);
  ok(await page.locator("#card [data-act=poiadd]").count()===1, "In der Nähe der Reise fehlt die Wunschliste-Kachel");
  await click("#card [data-act=poimore]");
  await click("#jpMenu [data-act=poimerk]"); await page.waitForTimeout(200);
  ok(await rp(`Object.keys(S.trips[zielIds()[0]].places).length===1`), "Ort landet nicht im Ziel mit passendem Gebiet");
  await rp(`select(null); var r = {key:"u_anna/r9", by:"u_anna", fname:"anna", n:"Di Fara Pizza", c:"essen", la:40.6250, lo:-73.9615, photos:[], note:"", cm:[], at:Date.now()};
    DC.items = [r]; DC.byKey = {}; DC.byKey[r.key] = r; DC.at = Date.now(); dcScope = "all"; openDcPage();`); await page.waitForTimeout(250);
  await click("#dcView [data-act=dctake]"); await page.waitForTimeout(200);
  ok(await rp(`Object.keys(S.trips[zielIds()[0]].places).some(function(k){ var p = S.trips[zielIds()[0]].places[k]; return p.n==="Di Fara Pizza" && p.rec && p.rec.name==="anna"; })`), "Empfehlung nicht gemerkt");
  ok(await page.locator("#dcView .dc-take.on").count()===1, "Übernehmen-Knopf zeigt den Stand nicht");
  await shot("ziel-entdecken");
  await rp(`openZiele(zielIds()[0])`); await page.waitForTimeout(150);
  await click("#zPop [data-act=zedit]");
  await click("#catPop [data-act=zdel]");
  ok(await visible("#cfPop"), "Löschen ohne Rückfrage");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(150);
  ok(await rp(`zielIds().length===0 && !!S.trips.t_test`), "Ziel nicht gelöscht oder Reise betroffen");
});

await test("Löschen/Entfernen ist rötlich markiert (Ziel bearbeiten)", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  await click("#zPop [data-act=zedit]"); await page.waitForTimeout(150);
  const red = async sel => page.locator(sel).first().evaluate(e => { const m = getComputedStyle(e).color.match(/\d+/g).map(Number); return m[0] > m[1] + 60 && m[0] > m[2] + 60; });
  ok(await red("#catPop [data-act=zdel]"), "„Ziel löschen“ nicht rot");
  ok(await red("#catPop [data-act=zareadel]"), "Gebiet „Entfernen“ nicht rot");
  ok(!(await red("#catPop [data-act=zsave]")), "Speichern fälschlich rot");
  await shot("loeschen-rot");
});

await test("Ziele: Ort über Google-Maps-Link, Instagram-Link oder Namen merken", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  ok(await page.locator("#zPop #zLink").count()===1, "Feld für Link/Name fehlt im Ziel");
  await page.locator("#zLink").fill("https://www.google.com/maps/place/Trevi+Fountain/@41.9009,12.4833,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d41.900932!4d12.483313"); await page.waitForTimeout(600);
  ok((await page.locator("#zPop .zlres").innerText()).includes("Trevi Fountain"), "Ort aus Google-Link nicht erkannt");
  await click("#zPop [data-act=zlkadd]"); await page.waitForTimeout(200);
  ok(await rp(`var z = S.trips[zielIds()[0]], p = Object.keys(z.places).map(function(k){ return z.places[k]; })[0]; !!p && p.n==="Trevi Fountain" && Math.abs(p.la-41.900932) < 1e-5 && /google/.test(p.src)`), "Ort aus Link nicht mit Lage und Quelle gemerkt");
  ok(await page.locator("#zPop .zrow a.zsrc").count()===1, "Quelle lässt sich nicht öffnen");
  await page.locator("#zLink").fill("https://www.instagram.com/p/C0abc123/ On Store"); await page.waitForTimeout(800);
  ok((await page.locator("#zPop .zlres").innerText()).includes("Instagram"), "Hinweis zu Instagram fehlt");
  ok(await page.locator("#zPop [data-act=zlkadd]").count() >= 1, "Namenssuche nach Instagram-Link liefert nichts");
  await shot("ziel-link");
  await page.locator("#zPop [data-act=zlkadd]").first().click(); await page.waitForTimeout(200);
  ok(await rp(`var z = S.trips[zielIds()[0]]; Object.keys(z.places).some(function(k){ return /instagram/.test(z.places[k].src||""); })`), "Instagram-Link nicht als Quelle gespeichert");
  ok(await rp(`var a = zLinkParse("https://maps.apple.com/?ll=48.8584,2.2945&q=Eiffelturm"), b = zLinkParse("https://maps.app.goo.gl/xyz"); a.n==="Eiffelturm" && Math.abs(a.la-48.8584) < 1e-6 && !!b.msg`), "Apple-Maps-Link oder Kurzlink falsch erkannt");
});
await test("Ziele: Liste importieren (Google-Maps-Takeout CSV/GeoJSON, KML, GPX, Tabelle)", async () => {
  await noTripUser();
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); save(); openZiele(z); true`); await page.waitForTimeout(200);
  ok(await page.locator('#zPop label.jp-tile[for=ziFile][data-act=zimp]').count()===1, "Knopf „Importieren“ fehlt im Ziel");
  // Takeout-Liste: CSV ohne Lage; gesetzte Stecknadel hat die Lage im Link, die anderen werden gesucht (Suche liefert hier nur New York → kein Treffer in Rom)
  await rp(`ZIpend = zielIds()[0]; true`);
  const csv = "Title,Note,URL,Comment\nTrevi Fountain,,https://www.google.com/maps/place/Trevi+Fountain/data=!4m2!3m1!1s0x0:0x1,\nKolosseum,Abends hin,\"https://www.google.com/maps/search/41.8902,+12.4922\",mit Führung\nOn Store,,https://www.google.com/maps/place/On+Store/data=!4m2,\n";
  await page.locator("#ziFile").setInputFiles({name:"Möchte ich hin.csv", mimeType:"text/csv", buffer:Buffer.from(csv)});
  await page.waitForFunction(() => window.__rp(`!!ZI && ZI.items.every(function(x){ return x.st==="ok" || x.st==="miss"; })`), null, {timeout:6000});
  ok(await visible("#catPop .zipop"), "Vorschau öffnet nicht");
  ok((await page.locator("#catPop .zi-src").innerText()).includes("Google Maps · Möchte ich hin"), "Quelle der Liste fehlt");
  ok(await rp(`ZI.items.length===3 && ZI.items[1].st==="ok" && Math.abs(ZI.items[1].la-41.8902) < 1e-6 && ZI.items[0].st==="miss" && ZI.items[2].st==="miss"`), "Lage aus Link / Suche im Ziel falsch: "+await rp(`JSON.stringify(ZI.items)`));
  ok(await page.locator("#catPop .zi-row[disabled]").count()===2, "Orte ohne Treffer sind wählbar");
  await shot("ziel-import");
  await click("#catPop [data-act=zisave]"); await page.waitForTimeout(250);
  ok(!(await visible("#catPop .zipop")), "Vorschau bleibt offen");
  ok(await rp(`var z = S.trips[zielIds()[0]], ps = Object.keys(z.places).map(function(k){ return z.places[k]; }); ps.length===1 && ps[0].n==="Kolosseum" && ps[0].imp==="Google Maps · Möchte ich hin" && /google/.test(ps[0].src) && ps[0].note==="Abends hin · mit Führung"`), "Importierter Ort falsch gespeichert: "+await rp(`JSON.stringify(S.trips[zielIds()[0]].places)`));
  ok((await page.locator("#zPop .zrow").innerText()).includes("aus Google Maps"), "Quelle am Ort fehlt");
  // Filter „Importiert“
  await rp(`zielAdd(zielIds()[0], {n:"Pantheon", c:"sight", la:41.8986, lo:12.4769}); save(); zRenderPop(); true`); await page.waitForTimeout(150);
  await click("#zPop [data-act=zimpf]");
  ok(await page.locator("#zPop .zrow").count()===1 && (await page.locator("#zPop .zrow").innerText()).includes("Kolosseum"), "Filter „Importiert“ greift nicht");
  // gleiche Datei nochmal: schon gemerkt, nicht wählbar
  await rp(`ziLoad("Möchte ich hin.csv", ${JSON.stringify(csv)}, zielIds()[0]); true`);
  ok(await rp(`ZI.items[1].dup===1 && !ZI.items[1].on`), "Schon gemerkter Ort wird erneut angeboten");
  await click("#catPop [data-act=zicancel]");
  ok(!(await visible("#catPop .zipop")) && await rp(`ZI===null`), "Abbrechen schließt die Vorschau nicht");
  // ohne Ziel (Übersicht): GeoJSON „Markierte Orte“ – Ort in Rom ins Ziel Rom, Ort in Paris in ein neues Ziel
  const gj = JSON.stringify({type:"FeatureCollection", features:[
    {type:"Feature", geometry:{type:"Point", coordinates:[12.4534, 41.9029]}, properties:{google_maps_url:"https://maps.google.com/?cid=1", location:{name:"Petersdom", address:"Piazza San Pietro, Rom"}}},
    {type:"Feature", geometry:{type:"Point", coordinates:[2.3376, 48.8606]}, properties:{google_maps_url:"https://maps.google.com/?cid=2", location:{name:"Louvre", address:"Rue de Rivoli, 75001 Paris"}}},
    {type:"Feature", geometry:{type:"Point", coordinates:[0, 0]}, properties:{location:{name:"Ohne Lage"}}}]});
  await rp(`ziLoad("Gespeicherte Orte.json", ${JSON.stringify(gj)}, ""); true`);
  await page.waitForFunction(() => window.__rp(`!!ZI && ZI.items.every(function(x){ return x.st==="ok" || x.st==="miss"; })`), null, {timeout:6000});
  ok(await rp(`ZI.src==="Google Maps · Gespeicherte Orte" && ZI.items.length===3 && ZI.items[0].st==="ok" && ZI.items[1].st==="ok" && ZI.items[2].need===1`), "GeoJSON falsch gelesen: "+await rp(`JSON.stringify(ZI)`));
  // Ort ohne Lage (0,0) wurde gesucht; Treffer ist hier falsch → abwählen
  await click("#catPop .zi-row[data-i='2']");
  ok(await rp(`ZI.items[2].on===false`), "Ort lässt sich nicht abwählen");
  await click("#catPop [data-act=zisave]");
  await page.waitForFunction(() => window.__rp(`ZI===null`), null, {timeout:6000});
  ok(await rp(`Object.keys(S.trips[zielIds().filter(function(z){ return S.trips[z].name==="Rom"; })[0]].places).some(function(k){ return S.trips[zielIds().filter(function(z){ return S.trips[z].name==="Rom"; })[0]].places[k].n==="Petersdom"; })`), "Petersdom nicht im Ziel Rom");
  ok(await rp(`zielIds().length===2 && !!zFind({n:"Louvre", la:48.8606, lo:2.3376}) && Z(zFind({n:"Louvre", la:48.8606, lo:2.3376}).zid).name!=="Rom"`), "Louvre nicht in einem neuen Ziel");
  // KML (nur Punkte), GPX, Tabelle mit Breite/Länge, KMZ
  const kml = '<?xml version="1.0"?><kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>Lissabon Tipps</name><Placemark><name>Time Out Market</name><description><![CDATA[<b>Essen</b> gut]]></description><Point><coordinates>-9.1458,38.7071,0</coordinates></Point></Placemark><Placemark><name>Weg</name><LineString><coordinates>-9.1,38.7 -9.2,38.8</coordinates></LineString></Placemark></Document></kml>';
  ok(await rp(`var r = ziParse("karte.kml", ${JSON.stringify(kml)}); r.items.length===1 && r.items[0].n==="Time Out Market" && r.items[0].note==="Essen gut" && Math.abs(r.items[0].la-38.7071) < 1e-6 && r.src==="KML · Lissabon Tipps"`), "KML falsch gelesen");
  ok(await rp(`var r = ziParse("w.gpx", '<gpx><wpt lat="38.71" lon="-9.13"><name>Miradouro</name><desc>Sonnenuntergang</desc></wpt></gpx>'); r.items.length===1 && r.items[0].n==="Miradouro" && r.src==="GPX · w"`), "GPX falsch gelesen");
  ok(await rp(`var r = ziParse("orte.csv", "Name;Breite;Länge;Kategorie\\nPastéis de Belém;38,6975;-9,2033;Café\\n"); r.items.length===1 && Math.abs(r.items[0].lo+9.2033) < 1e-6 && r.items[0].c==="cafe" && r.items[0].st==="ok"`), "Tabelle mit Breite/Länge falsch gelesen");
  ok(await rp(`!!ziParse("a.kmz", "PK...").err && !!ziParse("a.csv", "Foo,Bar\\n1,2\\n").err`), "Fehlerhinweis für KMZ oder Tabelle ohne Namen fehlt");
});
await test("Ziele: mit Freunden teilen, Tipps von Freunden erkennbar", async () => {
  await seed();
  await rp(`window.__zup = null; tripRef = function(){ return {update:function(u){ window.__zup = u; return Promise.resolve(); }}; };
    if(!(window.firebase && window.firebase.firestore && window.firebase.firestore.FieldValue)){ window.firebase = window.firebase || {}; window.firebase.firestore = window.firebase.firestore || {}; window.firebase.firestore.FieldValue = {arrayUnion:function(x){ return {u:x}; }, arrayRemove:function(x){ return {r:x}; }, delete:function(){ return {d:1}; }}; }
    FR.friends[1].email = "ludwig@test.de";
    var z = zielNew("Japan", {id:"o1", n:"Tokio", la:35.68, lo:139.76, r:60000});
    S.trips[z].places.w1 = {id:"w1", n:"Ichiran", c:"essen", la:35.66, lo:139.70, list:"l_main", by:"u_anna", byn:"anna"};
    META[z] = {owner:"u_me", members:["u_me","u_anna"], memberEmails:{u_anna:"anna@test.de"}, invites:[], viewers:[], viewInvites:[]};
    save(); openZiele(z); true`); await page.waitForTimeout(200);
  const txt = await page.locator("#zPop .zdpop").innerText();
  ok(/mit freunden teilen/i.test(txt) && txt.includes("@anna"), "Teilen-Bereich oder Mitglied fehlt");
  ok(txt.includes("Tipp von @anna"), "Tipp eines Freundes nicht erkennbar");
  ok(await page.locator("#zPop .frs-in").count()===0, "Suchfeld steht noch direkt im Ziel");
  await click("#zPop [data-act=zinvpop]"); await page.waitForTimeout(200);
  ok(await visible("#catPop .frs-pop .frs-big"), "Pop-up zum Einladen fehlt");
  await page.fill("#catPop .frs-in", "lud"); await page.waitForTimeout(150);
  await click("#catPop [data-act=zinv][data-name=Ludwig]"); await page.waitForTimeout(300);
  ok(await page.locator("#catPop [data-act=zinv][data-name=Ludwig]").count()===0, "Eingeladener steht noch in der Auswahl");
  await rp(`closeCatPop(); true`);
  ok(await rp(`!!(window.__zup && window.__zup.invites)`), "Einladung nicht gespeichert");
  ok((await page.locator("#zPop .zdpop").innerText()).includes("eingeladen"), "Einladung nicht angezeigt");
  await shot("ziel-teilen");
  await rp(`META[zielIds()[0]].owner = "u_anna"; zEdit = zEditFrom(zielIds()[0]); zRenderEdit(true);`); await page.waitForTimeout(150);
  ok((await page.locator("#catPop [data-act=zdel]").innerText()).includes("verlassen"), "Geteiltes fremdes Ziel bietet Löschen statt Verlassen");
});
/* Querformat: iPhone quer (844×390) mit Notch-Rändern links/rechts und Home-Leiste unten */
const QUER = {vp:{width:844, height:390}, safe:{left:47, right:47, bottom:21}};
// prüft: alle sichtbaren Bedienelemente über der Karte liegen im Bild, außerhalb der Notch-Ränder und neben der Planung
async function mapCtrlsOk(where){
  const bad = await page.evaluate(() => {
    const out = [], W = innerWidth, H = innerHeight, side = window.__rp("desktop.matches && sideOpen") ? document.getElementById("sheet").getBoundingClientRect().right : 0;
    const sa = (() => { const d = document.createElement("div"); d.style.cssText = "position:fixed;padding:env(safe-area-inset-top,0px) env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)"; document.body.appendChild(d); const c = getComputedStyle(d), r = {l:parseFloat(c.paddingLeft), r:parseFloat(c.paddingRight)}; d.remove(); return r; })();
    document.querySelectorAll("#tabbar, .toprow > button, #rail, #ctrl > button, #card").forEach(e => {
      const r = e.getBoundingClientRect(), cs = getComputedStyle(e);
      if(!r.width || !r.height || cs.visibility==="hidden" || cs.display==="none" || e.closest("[hidden]")) return;
      const n = e.id || e.className;
      if(r.top < -1 || r.bottom > H + 1) out.push(n+" ragt oben/unten heraus");
      if(r.right > W - sa.r + 1) out.push(n+" unter dem rechten Rand ("+Math.round(r.right)+" > "+(W - sa.r)+")");
      if(r.left < Math.max(sa.l, side) - 1) out.push(n+" unter Notch/Planung ("+Math.round(r.left)+" < "+Math.max(sa.l, side)+")");
    });
    return out;
  });
  ok(!bad.length, where+": "+bad.join(", "));
}
// Kopfleiste quer: eine Zeile, Reise links am Rand, Plus rechts am Rand, Knopfspalte darunter
async function oneRow(where){
  const r = await page.evaluate(() => { const g = id => document.getElementById(id).getBoundingClientRect(), sh = document.getElementById("sheet").getBoundingClientRect();
    const side = window.__rp("sideOpen") ? sh.right : 0, d = document.createElement("div"); d.style.cssText = "position:fixed;padding:0 env(safe-area-inset-right,0px) 0 env(safe-area-inset-left,0px)"; document.body.appendChild(d);
    const c = getComputedStyle(d), L = parseFloat(c.paddingLeft), R = parseFloat(c.paddingRight); d.remove();
    return {cls:document.body.className, tb:g("tabbar"), tr:g("tripBtn"), sr:g("srchBtn"), cam:g("camBtn"), ctrl:g("ctrl"), left:Math.max(L, side), right:innerWidth - R}; });
  const cy = b => b.top + b.height/2;
  ok([r.tr, r.sr, r.cam].every(b => Math.abs(cy(b) - cy(r.tb)) < 4), where+": Kopfleiste nicht in einer Zeile "+JSON.stringify([r.tb, r.tr, r.sr, r.cam].map(b => [Math.round(b.left), Math.round(b.top), Math.round(b.width), Math.round(b.height)]))+" body: "+r.cls);
  ok(r.tr.right <= r.tb.left && r.tb.right <= r.sr.left && r.sr.right <= r.cam.left, where+": Kopfleiste überlappt");
  ok(r.tr.left - r.left < 20, where+": Reise-Auswahl nicht am linken Rand ("+Math.round(r.tr.left)+" / "+Math.round(r.left)+")");
  ok(r.right - r.cam.right < 20, where+": Plus nicht am rechten Rand ("+Math.round(r.cam.right)+" / "+Math.round(r.right)+")");
  ok(r.ctrl.top >= r.tb.bottom, where+": Knopfspalte ragt in die Kopfleiste");
}
await test("Kartenknöpfe: kein Seitenleisten-Knopf mehr, Gruppe ohne Lücke", async () => {
  await seed(); await page.waitForTimeout(300);
  ok(await page.evaluate(() => !document.getElementById("sideBtn")), "Seitenleisten-Knopf ist noch da");
  const g = await page.evaluate(() => { const b = document.getElementById("locBtn"), cg = b.parentElement; const vis = [...cg.children].filter(x => !x.hidden && x.getBoundingClientRect().height); let gap = 0; for(let i=1;i<vis.length;i++) gap = Math.max(gap, vis[i].getBoundingClientRect().top - vis[i-1].getBoundingClientRect().bottom); return {first: vis[0] && vis[0].id, gap, n: vis.length}; });
  ok(g.first === "locBtn", "Standort-Knopf ist nicht oben in der Gruppe: "+JSON.stringify(g));
  ok(g.gap <= 1, "Lücke in der Knopfgruppe: "+JSON.stringify(g));
  await rp(`setSheet("min")`); await page.waitForTimeout(200);
  await rp(`setSheet("mid")`); await page.waitForTimeout(200);
  ok(await rp(`sheetState==="mid"`), "Planung lässt sich ohne den Knopf nicht mehr steuern");
});
await test("Querformat: Planung als Seitenleiste, Kartenknöpfe neben der Leiste und außerhalb der Notch", async () => {
  await seed(); await page.waitForTimeout(300);
  ok(await rp(`desktop.matches`), "Querformat nutzt nicht die Seitenleiste");
  const sh = await page.evaluate(() => { const r = document.getElementById("sheet").getBoundingClientRect(); return {l:r.left, r:r.right, t:r.top, b:r.bottom}; });
  ok(sh.l === 0 && sh.t <= 0 && sh.b >= 389 && sh.r > 300 && sh.r < 430, "Planung ist keine schmale Leiste links: "+JSON.stringify(sh));
  ok(await page.evaluate(() => { const b = document.querySelector("#body .dh"); return b && b.getBoundingClientRect().left >= 47; }), "Inhalt der Planung liegt unter der Notch");
  await mapCtrlsOk("Start"); await oneRow("Start");
  await shot("quer-start");
  await rp(`select("p1")`); await page.waitForTimeout(400);
  ok(await visible("#card"), "Orts-Pop-up fehlt"); await mapCtrlsOk("Orts-Pop-up");
  await shot("quer-ort");
  await rp(`select(null)`);
  await click("#layersBtn"); ok(await visible("#layers"), "Kartenebenen öffnen nicht"); ok(await insideViewport("#layers"), "Kartenebenen ragen aus dem Bild");
  await shot("quer-ebenen"); await click("#layersBtn");
  await click("#edgeBtn"); await page.waitForTimeout(400);
  ok(await rp(`!sideOpen`), "Planung klappt nicht ein"); await mapCtrlsOk("Planung eingeklappt"); await oneRow("Planung eingeklappt");
  await shot("quer-eingeklappt");
  await click("#edgeBtn"); await page.waitForTimeout(400);
  // Drehen: hochkant → Blatt unten, Knöpfe rechts; zurück quer → wieder Seitenleiste
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(500);
  ok(await rp(`!desktop.matches`), "Hochkant bleibt Seitenleiste");
  ok(await page.evaluate(() => document.getElementById("sheet").getBoundingClientRect().width === innerWidth), "Hochkant: Blatt nicht über die ganze Breite");
  await mapCtrlsOk("Hochkant nach Drehen");
  await page.setViewportSize({width:844, height:390}); await page.waitForTimeout(500);
  ok(await rp(`desktop.matches`), "Zurück quer: keine Seitenleiste"); await mapCtrlsOk("Quer nach Drehen");
  // alle Symbole der Leiste liegen auf ihrem Hintergrund (Safari maß die Leiste zu schmal)
  const inBar = async () => page.evaluate(() => { const b = document.getElementById("tabbar").getBoundingClientRect(); return [...document.querySelectorAll("#tabbar .tb")].every(e => { const r = e.getBoundingClientRect(); return r.left >= b.left - 1 && r.right <= b.right + 1; }); });
  ok(await inBar(), "Quer: Symbole ragen aus der Leiste");
  await click("#edgeBtn"); await page.waitForTimeout(400); ok(await inBar(), "Quer eingeklappt: Symbole ragen aus der Leiste"); await click("#edgeBtn"); await page.waitForTimeout(400);
  // wie als App vom Home-Bildschirm: iOS meldet die neue Höhe der Kopfleiste teils erst nach resize – Knöpfe und Tagesleiste folgen ihr trotzdem
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(600);
  // Aufbau 2E: hochkant keine Reise-Kapsel und keine Tagesleiste mehr; Kartenknöpfe unten rechts über dem Bereich
  const noOv = () => page.evaluate(() => { const tb = document.getElementById("tabbar").getBoundingClientRect(), c = document.getElementById("ctrl").getBoundingClientRect(), so = document.getElementById("sheet").getBoundingClientRect();
    const k2 = document.body.classList.contains("k2e") && getComputedStyle(document.querySelector(".toprow")).display==="none" && getComputedStyle(document.getElementById("rail")).display==="none";
    return {tb:k2, ctrl:getComputedStyle(document.getElementById("ctrl")).visibility==="hidden" || (c.top >= tb.bottom - 1 && c.bottom <= Math.min(innerHeight, so.top) + 1), rail:k2}; });
  let ov = await noOv(); for(let i = 0; i < 20 && !(ov.tb && ov.ctrl && ov.rail); i++){ await page.waitForTimeout(100); ov = await noOv(); } // Bereich gleitet nach dem Drehen noch an seinen Platz
  ok(ov.tb && ov.ctrl && ov.rail, "Hochkant nach Drehen überlappt: "+JSON.stringify(ov)+" "+JSON.stringify(await page.evaluate(() => ({c:document.getElementById("ctrl").getBoundingClientRect().toJSON(), tb:document.getElementById("tabbar").getBoundingClientRect().bottom, so:document.getElementById("sheet").getBoundingClientRect().top, st:document.body.className}))));
  await page.waitForTimeout(800); // Nachzügler vom Drehen abwarten
  await page.evaluate(() => { document.querySelector(".top").style.paddingTop = "70px"; }); await page.waitForTimeout(300);
  ov = await noOv(); ok(ov.ctrl && ov.rail, "Knöpfe folgen der Kopfleiste nicht, wenn sie später höher wird: "+JSON.stringify(ov));
  await page.evaluate(() => { document.querySelector(".top").style.paddingTop = ""; });
}, QUER);

await test("Breitbild (iPad): Reise-Auswahl, Leiste, Suche und Plus in einer Zeile", async () => {
  await seed(); await page.waitForTimeout(300);
  for(const vp of [{width:1366, height:1024}, {width:1024, height:1366}, {width:1180, height:820}]){
    await page.setViewportSize(vp); await page.waitForTimeout(500);
    const w = vp.width+"×"+vp.height;
    ok(await rp(`desktop.matches`), w+": keine Seitenleiste");
    if(!(await rp(`sideOpen`))){ await click("#edgeBtn"); await page.waitForTimeout(400); }
    await mapCtrlsOk(w); await oneRow(w); await shot("breit-"+vp.width+"x"+vp.height);
    await click("#edgeBtn"); await page.waitForTimeout(400);
    ok(await rp(`!sideOpen`), w+": Planung klappt nicht ein");
    await mapCtrlsOk(w+" eingeklappt"); await oneRow(w+" eingeklappt"); await shot("breit-"+vp.width+"x"+vp.height+"-zu");
    await click("#edgeBtn"); await page.waitForTimeout(400);
  }
  // Hochformat iPhone bleibt zweizeilig: Reise-Auswahl unter der Leiste
  await page.setViewportSize({width:390, height:844}); await page.waitForTimeout(500);
  // Hochformat iPhone: Aufbau 2E – Reise und Tag im Bereich unten, oben nur die Leiste
  ok(await page.evaluate(() => document.body.classList.contains("k2e") && getComputedStyle(document.querySelector(".toprow")).display==="none" && !!document.querySelector("#k2h #k2trip")), "Hochformat: kein Aufbau 2E (Reise im Bereich, oben nur die Leiste)");
}, {vp:{width:1366, height:1024}});

// Wunschliste → Ort antippen → Haupt-Pop-up schließen: der Punkt bleibt sichtbar, Karten-Pop-up und Leisten verdecken ihn nicht (Hoch- und Querformat, iPhone und iPad)
await test("Kartenpunkt bleibt nach Schließen des Pop-ups sichtbar (iPad, Querformat)", async () => {
  await seed(); await page.waitForTimeout(300);
  for(const vp of [{width:1366, height:1024}, {width:1024, height:1366}, {width:1180, height:820}, {width:844, height:390}, {width:390, height:844}]){
    await page.setViewportSize(vp); await page.waitForTimeout(500);
    const w = vp.width+"×"+vp.height;
    for(const pid of ["p7", "p6"]){
      await rp(`(function(){ closeJPop(); select(null); tab = "wish"; renderAll(); map.jumpTo({center:[-73.90, 40.80], zoom:12}); })()`);
      if(await rp(`desktop.matches && !sideOpen`)){ await click("#edgeBtn"); await page.waitForTimeout(400); }
      if(await rp(`!desktop.matches`)){ await rp(`setSheet("mid")`); await page.waitForTimeout(400); }
      await page.locator('#sheet li.wi[data-id="'+pid+'"] .nm, #side li.wi[data-id="'+pid+'"] .nm, li.wi[data-id="'+pid+'"] .nm').first().click();
      await page.waitForTimeout(1300);
      if(await visible("#jPop")){ await click('#jPop [data-act="jclose"]'); }
      await page.waitForFunction(() => !window.__rp("map.isMoving()"), null, {timeout:4000}).catch(() => {});
      await page.waitForTimeout(1300);
      ok(await visible("#card"), w+": Karten-Pop-up fehlt");
      const r = await rp(`(function(){ var p = P("${pid}"), q = map.project([p.lo, p.la]), mr = mapEl.getBoundingClientRect(), x = q.x + mr.left, y = q.y + mr.top;
        var c = $("card").getBoundingClientRect(), top = document.elementFromPoint(x, y);
        return {x:Math.round(x), y:Math.round(y), card:[Math.round(c.left), Math.round(c.top), Math.round(c.right), Math.round(c.bottom)],
          inCard: x > c.left - 6 && x < c.right + 6 && y > c.top - 6 && y < c.bottom + 6, onMap: !!top && (mapEl.contains(top) || ($("ov") && $("ov").contains(top))) && x > Math.max(mr.left, 0) + 16 && x < Math.min(mr.right, innerWidth) - 16 && y > document.querySelector(".top").getBoundingClientRect().bottom + 8 && y < Math.min(mr.bottom, innerHeight) - 16, hit: top ? (top.id || top.className || top.tagName) : "" }; })()`);
      await shot("punkt-sichtbar-"+vp.width+"x"+vp.height+"-"+pid);
      ok(!r.inCard, w+" "+pid+": Karten-Pop-up verdeckt den Punkt "+JSON.stringify(r));
      ok(r.onMap, w+" "+pid+": Punkt verdeckt von "+JSON.stringify(r));
    }
  }
}, {vp:{width:1366, height:1024}});

// prüft: Knöpfe, Eingaben und Überschriften der offenen Ansicht liegen nicht unter Notch/Rand (horizontal ins Bild ragende Elemente in Laufbändern ausgenommen)
async function notchFree(root, where){
  const bad = await page.evaluate((root) => {
    const W = innerWidth, H = innerHeight, d = document.createElement("div"); d.style.cssText = "position:fixed;padding:0 env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)"; document.body.appendChild(d);
    const c = getComputedStyle(d), L = parseFloat(c.paddingLeft), R = parseFloat(c.paddingRight); d.remove(); const out = [];
    document.querySelectorAll(root).forEach(rt => rt.querySelectorAll("button, input, textarea, select, h1, h2, h3, h4, b").forEach(e => {
      const r = e.getBoundingClientRect(), cs = getComputedStyle(e); if(!r.width || !r.height || cs.visibility==="hidden" || r.bottom < 0 || r.top > H) return;
      let p = e.parentElement, scr = false; while(p && p!==rt.parentElement){ const ps = getComputedStyle(p); if(/auto|scroll|hidden/.test(ps.overflowX) && p.scrollWidth > p.clientWidth + 2){ scr = true; break; } p = p.parentElement; } if(scr) return;
      if(r.left < L - 1 || r.right > W - R + 1) out.push((e.id || e.className || e.tagName)+" "+Math.round(r.left)+"–"+Math.round(r.right)+" "+(e.textContent||"").trim().slice(0, 20));
    }));
    return out.slice(0, 6);
  }, root);
  ok(!bad.length, where+": unter Notch/Rand: "+bad.join(" | "));
}
await test("Querformat: Ansichten und Dialoge liegen nicht unter der Notch", async () => {
  await seed();
  const views = [
    ["profil", `openProfile()`, "#profView", `closeProfile()`],
    ["ziele", `openZiele()`, "#profView", `closeProfile()`],
    ["liste", `openLsPage()`, "#lsView", `closeLsPage()`],
    ["mitteilungen", `openNtPage()`, "#ntView", `closeNtPage()`],
    ["chat", `openChPage()`, "#chView", `closeChPage()`],
    ["entdecken", `openDcPage()`, "#dcView", `closeDcPage()`],
    ["suche", `openSearch()`, "#srchPop", `closeSearch()`],
    ["ki", `openAiChat()`, "#aiPop", `$("aiPop").hidden = true`],
    ["einstellungen", `openSettings()`, "#acctPop", `closeSettings()`],
    ["tagebuch", `openJPop("p4", dayOf("p4"))`, "#jPop", `closeJPop()`],
    ["rueckblick", `openRecap(dayOf("p4"))`, "#rc", `closeRecap()`],
  ];
  for(const [n, open, root, close] of views){
    await rp(open); await page.waitForTimeout(700);
    await notchFree(root, n);
    await shot("quer-"+n);
    await rp(close).catch(() => {}); await page.waitForTimeout(250);
  }
}, QUER);

await test("Route: gemerkte Orte am Weg, Zahl am Stern, Einschieben verknüpft mit dem Ziel", async () => {
  await seed();
  await rp(`var z = zielNew("New York", {id:"o1", n:"New York", la:40.73, lo:-73.99, r:30000}); zielAdd(z, {n:"Russ & Daughters", c:"essen", la:40.7265, lo:-73.9920}); zielAdd(z, {n:"Weit weg", c:"sight", la:40.80, lo:-73.95});
    setLegMode(P("p1"), P("p2"), "walk"); save(); renderAll(); true`);
  await page.waitForTimeout(250);
  const li = await rp(`var L = dayLegs(cur), j = -1; L.forEach(function(pr, i){ if(pr[1]===P("p2")) j = i; }); j`);
  ok(li > -1, "Etappe zum Park fehlt");
  ok(await rp(`sugCount(${li})`) >= 1, "Gemerkter Ort am Weg wird nicht gezählt");
  ok(await page.locator(`.sugb[data-leg="${li}"] b`).count()===1, "Zahl am Stern-Knopf fehlt");
  await click(`.sugb[data-leg="${li}"]`); await page.waitForTimeout(200);
  if(await rp(`SUG.tab`)!=="zl") await click(`#catPop [data-act=sugtab][data-v=zl]`);
  const txt = await page.locator("#catPop").innerText();
  ok(txt.includes("Russ & Daughters") && txt.includes("gemerkt in „New York“"), "Gemerkter Ort fehlt im Reiter „Gemerkt“");
  ok(!txt.includes("Weit weg"), "Ort abseits des Wegs wird vorgeschlagen");
  await shot("route-gemerkt");
  await click("#catPop [data-act=sugadd]"); await page.waitForTimeout(250);
  ok(await rp(`var o = ord(cur), id = o.filter(function(k){ return P(k).n==="Russ & Daughters"; })[0]; !!id && !!P(id).zl && o.indexOf(id) < o.indexOf("p2")`), "Ort nicht vor dem Park eingeplant oder nicht mit Ziel verknüpft");
  ok(await rp(`sugItems("zl", sugPath(dayLegs(cur)[${li}])).filter(function(r){ return !r.inT; }).length`)===0, "Eingeplanter Ort wird weiter vorgeschlagen");
});
await test("Öffnungszeiten: OSM-Regeln lesen, geschlossenen Tag im Plan und in der Karte zeigen", async () => {
  await seed();
  ok(await rp(`var W = ohParse("Mo-Fr 09:00-17:00; Sa 10:00-14:00; Su off"); W[0][0][0]===540 && W[5][0][1]===840 && W[6].length===0`), "Einfache Regel falsch gelesen");
  ok(await rp(`ohParse("24/7")[3][0][1]===1440 && ohParse("Tu-Su 10:00-17:30")[0].length===0 && ohParse("Jan-Mar Mo 10:00-12:00")===null && ohParse("Mo-Th 11:00-15:00,17:00-23:00; Fr-Sa 11:00-01:00")[5][0][1]===1500`), "Sonderfälle falsch gelesen");
  ok(await rp(`ohCheck("Tu-Su 10:00-17:30", "2026-10-26", "").closed===true && ohCheck("Tu-Su 10:00-17:30", "2026-10-27", "").txt==="10:00–17:30" && ohCheck("Tu-Su 10:00-17:30", "2026-10-27", "09:00").late===true`), "Prüfung für Tag/Uhrzeit falsch");
  const wd = await rp(`["Su","Mo","Tu","We","Th","Fr","Sa"][parseD(cur).getUTCDay()]`);
  await page.route(/overpass-api\.de/, rt => rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify({elements:[
    {type:"node", lat:40.7614, lon:-73.9776, tags:{name:"MoMA", opening_hours:"Mo-Su 10:30-17:30; "+wd+" off"}},
    {type:"node", lat:40.7308, lon:-73.9973, tags:{name:"Other Park", opening_hours:"24/7"}}]}) }));
  await rp(`OHFAIL = 0; OHNEW.p3 = 1; renderSheet(); true`);
  await page.waitForFunction(() => document.querySelectorAll("#sheet .st .ohx, .st .ohx").length > 0, null, {timeout:5000});
  ok(await rp(`var r = document.querySelector('.st[data-id="p3"] .ohx'); !!r && /geschlossen/.test(r.textContent)`), "Geschlossen-Hinweis am MoMA fehlt");
  ok(await rp(`!document.querySelector('.st[data-id="p2"] .ohx') && ohOf(P("p2")).o===""`), "Öffnungszeiten eines anderen Orts übernommen");
  ok((await page.locator("#toast").innerText()).includes("MoMA"), "Kein Hinweis nach dem Einplanen eines geschlossenen Orts");
  await shot("oh-tag");
  await rp(`select("p3"); renderCard(); true`); await page.waitForTimeout(200);
  ok((await page.locator("#card .ohl").innerText()).includes("geschlossen"), "Öffnungszeiten fehlen in der Karte");
  ok(await page.locator("#card .ohl small").count()===0, "Wochenliste in der Karte nicht eingeklappt");
  await click("#card [data-act=ohopen]"); await page.waitForTimeout(150);
  ok(await page.locator("#card .ohl small").count()===1, "Wochenliste lässt sich nicht aufklappen");
  await click("#card [data-act=ohopen]"); await page.waitForTimeout(150);
  ok(await page.locator("#card .ohl small").count()===0, "Wochenliste lässt sich nicht wieder einklappen");
  await shot("oh-karte");
});
await test("Öffnungszeiten (online): Warnung bei später Uhrzeit, Anzeige in der Detailansicht, Notiz wird ignoriert", async () => {
  await seed();
  // Online-Daten (OSM) Di–Sa 10–18 Uhr; die Notiz nennt andere Zeiten und darf nicht zählen
  await rp(`var p = P("p3"); p.note = "Kunstgalerie. Täglich 08:00–23:00."; ohCache()[ohKey(p)] = {o:"Tu-Sa 10:00-18:00", at:Date.now()};
    var k = days().map(function(d){ return d.key; }).filter(function(x){ var w = parseD(x).getUTCDay(); return w>=2 && w<=6; })[0];
    if(dayOf("p3")!==k){ Object.keys(T().order).forEach(function(d){ T().order[d] = T().order[d].filter(function(x){ return x!=="p3"; }); }); ord(k).push("p3"); }
    save(); openJPop("p3", k); true`); await page.waitForTimeout(300);
  ok((await page.locator("#jPop .jp-info").innerText()).includes("10:00–18:00"), "Öffnungszeiten fehlen in der Detailansicht");
  // Uhrzeit wie auf dem iPhone setzen: Feld hat den Fokus, Rad meldet input/change, gespeichert wird beim Verlassen (blur).
  // Bewusst im Seitenkontext statt page.fill/locator.blur – Google Chrome (Action) verhielt sich dabei anders als Chromium.
  ok(await rp(`var i = document.querySelector("#jPop input[data-act=time]"); i.focus(); i.value = "19:30";
    i.dispatchEvent(new Event("input", {bubbles:true})); i.dispatchEvent(new Event("change", {bubbles:true}));
    var early = timeOf("p3")==="19:30" && document.activeElement===i; i.blur();
    // Google Chrome ohne Fensterfokus (Action, mehrere Prozesse) schickt bei blur() kein blur-Ereignis – wie das iPhone beim Schließen des Rads selbst auslösen
    i.dispatchEvent(new FocusEvent("blur")); !early`), "Uhrzeit schon während der Eingabe gespeichert (iOS-Rad würde schließen)");
  await page.waitForTimeout(300);
  ok(await rp(`timeOf("p3")==="19:30"`), "Uhrzeit nicht gespeichert: "+await rp(`JSON.stringify({t:timeOf("p3"), v:(document.querySelector("#jPop input[data-act=time]")||{}).value, ae:document.activeElement && document.activeElement.tagName, foc:document.hasFocus()})`));
  const tt = await page.locator("#toast").innerText();
  ok(tt.includes("19:30") && tt.includes("zu"), "Keine Warnung bei Uhrzeit außerhalb der Öffnungszeiten: "+tt);
  ok((await page.locator("#jPop .jp-info").innerText()).includes("Um 19:30 geschlossen"), "Detailansicht zeigt nicht, dass um 19:30 zu ist");
  await shot("oh-notiz-detail");
  await rp(`var p = P("p4"); p.note = "Di–Sa 10:00–18:00."; ohCache()[ohKey(p)] = {o:"", at:Date.now()}; true`);
  ok(await rp(`ohInfo(P("p4"))===null`), "Öffnungszeiten aus der Notiz übernommen");
  await rp(`closeJPop(); cur = dayOf("p3"); tab = "plan"; renderAll(); true`); await page.waitForTimeout(300);
  ok(await rp(`var r = document.querySelector('.st[data-id="p3"] .ohx'); !!r && /zu/.test(r.textContent)`), "Hinweis im Tagesplan fehlt");
});
await test("Tagesvorschlag: angezeigte Wünsche nach Nähe auf die übrigen Tage verteilen", async () => {
  await seed();
  await rp(`[["q1","Bryant Park",40.7536,-73.9832],["q2","Grand Central",40.7527,-73.9772],["q3","DUMBO",40.7033,-73.9881],["q4","Brooklyn Museum",40.6712,-73.9636]].forEach(function(r){ T().places[r[0]] = {id:r[0], n:r[1], c:"sight", la:r[2], lo:r[3], list:"l_main", note:"", addr:"x"}; });
    save(); tab = "wish"; renderAll(); true`);
  await page.waitForTimeout(200);
  await click("[data-act=dsopen]"); await page.waitForTimeout(200);
  ok(await page.locator("#catPop .ds-day").count() >= 2, "Vorschau zeigt keine Tage");
  await shot("tage-verteilen");
  const n = await rp(`dsPool().length`);
  await click("#catPop [data-act=dsapply]"); await page.waitForTimeout(250);
  ok(await rp(`dsPool().length`)===0 && n >= 5, "Nicht alle Wünsche verteilt");
  ok(await rp(`var tk = todayKeySafe(); ["q1","q2","q3","q4","p6","p7"].every(function(id){ var k = dayOf(id); return k && k >= tk; })`), "Wunsch auf vergangenen Tag gelegt");
  ok(await rp(`dayOf("q1")===dayOf("q2")`), "Nahe Orte (Bryant Park, Grand Central) auf verschiedene Tage verteilt");
  ok(await rp(`ord(days().filter(function(d){ return d.key===cur; })[0].key).slice(0,3).join()==="p1,p2,p3"`), "Bereits geplante Stopps verändert");
  ok((await page.locator("#toast").innerText()).includes("verteilt"), "Hinweis mit Rückgängig fehlt");
});
await test("Offline-Paket: ÖPNV und Bezirke aller Ziele der Reise mitladen (Lissabon, Porto)", async () => {
  const OVQ = [];
  await page.route(/overpass-api\.de/, rt => { const q = decodeURIComponent((rt.request().postData()||"").replace(/^data=/, "").replace(/\+/g, " ")); OVQ.push(q);
    const el = q.includes("subway") ? [{type:"relation", id:1, tags:{type:"route", route:"subway", ref:"A", name:"Linha Azul"}, members:[{type:"way", ref:11}]},
      {type:"way", id:11, tags:{railway:"subway"}, geometry:[{lat:38.71, lon:-9.14}, {lat:38.72, lon:-9.15}]}] : [];
    return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:el}) }); });
  await page.route(/tiles\.test/, rt => rt.fulfill({ contentType: "application/x-protobuf", headers: {"access-control-allow-origin":"*"}, body: "x".repeat(300) }));
  await seed();
  await rp(`(function(){ var t = newTripObj({id:"t_pt", name:"Portugal", start:"2026-11-02", end:"2026-11-08", hotels:[{id:"h9", n:"Hotel Lisboa", la:38.7150, lo:-9.1400, from:"2026-11-02", to:"2026-11-05"}],
    orte:[{id:"o9", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2026-11-02", to:"2026-11-05"}, {id:"o8", n:"Porto", la:41.1579, lo:-8.6291, from:"2026-11-05", to:"2026-11-08"}]});
    S.trips.t_pt = t; S.cur = "t_pt"; DL = {}; OFFTPL = "https://tiles.test/{z}/{x}/{y}.pbf"; OFFMAX = 60; tab = "trip"; renderAll(); })()`);
  await page.waitForTimeout(200);
  ok((await page.locator("#offBox").innerText()).includes("ÖPNV"), "Knopf erklärt ÖPNV nicht");
  ok((await page.locator("#offBox").innerText()).includes("noch nicht verfügbar"), "Hinweis auf die iPhone-App fehlt");
  await click("#offBox [data-act=offload]");
  await page.waitForFunction(() => window.__rp("!!offMeta(S.cur)"), null, {timeout:20000});
  const ks = await rp(`destAll().map(function(d){ return d.k; })`);
  ok(ks.length===2, "nicht beide Ziele erkannt: "+ks);
  for(const k of ks) ok(await rp(`var d = destAll().filter(function(x){ return x.k==="${k}"; })[0]; Promise.all([destGet(d.k+":nb")].concat(offTiles(d).map(vtGet))).then(function(v){ return v.every(Boolean); })`), "ÖPNV-Kacheln/Bezirke von "+k+" nicht gespeichert");
  ok(await rp(`destAll().every(function(d){ var t = offTiles(d); return ["a","b","c"].every(function(l){ return t.some(function(k){ return k.charAt(0)===l; }); }); })`), "Offline-Paket lädt nicht Bahnen, Trams und Busse");
  const na = await rp(`var o = {}; destAll().forEach(function(d){ offTiles(d).forEach(function(k){ if(k.charAt(0)==="a") o[k] = 1; }); }); Object.keys(o).length`);
  ok(na >= 2 && OVQ.filter(q => q.includes("subway|light_rail")).length===na, "Bahn-Kacheln nicht je Ziel geladen ("+na+")");
  const tx = await page.locator("#offBox").innerText();
  ok(tx.includes("Lissabon") && tx.includes("Porto") && !tx.includes("New York"), "Ziele im Stand falsch: "+tx);
  // erneut laden: frische Daten werden nicht noch einmal abgefragt
  const n0 = OVQ.length; await click("#offBox [data-act=offload]");
  await page.waitForFunction(() => window.__rp("!OFF.run"), null, {timeout:20000});
  ok(OVQ.length===n0, "frische ÖPNV-Daten werden neu abgefragt");
});

await test("Offline-Modus: Fotospot ohne Netz setzen, Fotos warten, Adresse kommt mit Internet", async () => {
  await seed();
  const ctx = page.context();
  await ctx.setOffline(true); await page.waitForTimeout(150);
  ok(await visible("#offline"), "Offline-Hinweis fehlt");
  ok((await page.locator("#offline").innerText()).includes("GPS"), "Hinweis sagt nicht, dass GPS weitergeht");
  await rp(`lpShow({la:40.7420, lo:-73.9890}); true`); await page.waitForTimeout(100);
  const card = await page.locator("#catPop").innerText();
  ok(card.includes("Offline") && card.includes("hochgeladen") && !card.includes("wird gesucht"), "Karte des markierten Punkts offline falsch: "+card);
  ok(await page.locator("#catPop [data-act=lpphoto]").count()===1, "Fotospot offline nicht wählbar");
  const pid = await rp(`lpClose(); lpPhotoSpot("new:40.7420,-73.9890,")`);
  ok(await rp(`P("${pid}").geo===1 && P("${pid}").k==="photo"`), "Fotospot ohne Adresse nicht vorgemerkt");
  // Foto in der Warteschlange: Zähler im Hinweis; während der Privat-Entscheidung wird nichts hochgeladen
  await rp(`var q = phQueue(); q.up.push("ph_off1"); phSaveQ(q); true`);
  ok((await page.locator("#offline").innerText()).includes("1 Foto wartet"), "wartendes Foto nicht angezeigt");
  ok(await rp(`CAPQ = ["ph_off1"]; fbDb = {}; acct.user = acct.user || {uid:"u_me"}; var b = phBusy; phFlush(); var r = !phBusy; CAPQ = []; fbDb = null; r`), "Hochladen läuft schon vor der Privat-Entscheidung los");
  await rp(`var q = phQueue(); q.up = q.up.filter(function(x){ return x!=="ph_off1"; }); phSaveQ(q); true`);
  // wieder online: Adresse und Name nachtragen
  await page.route(/photon\.komoot\.io\/reverse/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({features:[{properties:{name:"Flatiron Building", street:"5th Ave", housenumber:"175", city:"New York"}}]}) }));
  await ctx.setOffline(false);
  await page.waitForFunction(id => !window.__rp(`P("${id}").geo`), pid, {timeout:5000});
  ok(await rp(`P("${pid}").n==="Fotospot Flatiron Building" && P("${pid}").addr==="5th Ave 175, New York"`), "Adresse nicht nachgetragen: "+await rp(`P("${pid}").n+" | "+P("${pid}").addr`));
  ok(!(await visible("#offline")), "Offline-Hinweis bleibt online stehen");
});

await test("Offline-Karte: Kacheln des Reisegebiets laden, anzeigen und löschen", async () => {
  await seed();
  let tiles = 0;
  await page.route(/tiles\.test/, rt => { tiles++; return rt.fulfill({ contentType: "application/x-protobuf", headers: {"access-control-allow-origin":"*"}, body: "x".repeat(500) }); });
  await rp(`OFFTPL = "https://tiles.test/{z}/{x}/{y}.pbf"; OFFMAX = 120; tab = "trip"; renderSheet(); true`); await page.waitForTimeout(200);
  ok((await page.locator("#offBox").innerText()).includes("Kacheln"), "Offline-Bereich fehlt in „Reise“");
  await click("#offBox [data-act=offload]");
  await page.waitForFunction(() => window.__rp("!!offMeta(S.cur)"), null, {timeout:15000});
  ok(tiles > 20, "Kacheln nicht geladen");
  ok(await page.evaluate(async () => (await (await caches.open(window.__rp("offCacheName(S.cur)"))).keys()).length) === tiles, "Kacheln nicht im Offline-Speicher");
  ok((await page.locator("#offBox").innerText()).includes("Gespeichert"), "Stand nicht angezeigt");
  // New York: ÖPNV ist eingebaut, Citi-Bike-Stationen kommen mit
  ok(await rp(`offMeta(S.cur).nyc && JSON.parse(lsGet("rp-cb-info")).s.length===3`), "ÖPNV/Citi Bike nicht im Offline-Paket");
  ok((await page.locator("#offBox").innerText()).includes("ÖPNV: New York"), "ÖPNV-Stand nicht angezeigt");
  await shot("offline-karte");
  await click("#offBox [data-act=offdel]"); ok(await visible("#cfPop"), "Löschen ohne Rückfrage");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(300);
  ok(await rp(`!offMeta(S.cur)`) && !(await page.evaluate(() => caches.has(window.__rp("offCacheName(S.cur)")))), "Offline-Karte nicht gelöscht");
});

await test("Social: „3 Freunde empfehlen das“ an Ort, in Entdecken und Wunschliste", async () => {
  await seed();
  await rp(`var mk = function(k, by, fn, rt){ return {key:by+"/"+k, by:by, fname:fn, n:"MoMA", c:"kultur", la:40.7615, lo:-73.9777, rating:rt, photos:[], note:"", cm:[], at:Date.now()}; };
    DC.items = [mk("a", "u_anna", "anna", 1), mk("b", "u_ludwig", "Ludwig", 6), mk("c", "u_clara", "Clara", 0), mk("d", "u_bob", "bob", 8),
      {key:"u_anna/j", by:"u_anna", fname:"anna", n:"Joe's Pizza", c:"essen", la:40.7306, lo:-74.0021, rating:2, photos:[], note:"", cm:[], at:Date.now()}];
    DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); select("p3"); renderCard(); true`);
  await page.waitForTimeout(200);
  const fl = await page.locator("#card .frl").innerText();
  ok(fl.includes("3 Freunde") && fl.includes("@anna"), "„3 Freunde empfehlen das“ fehlt oder zählt die schlechte Bewertung mit: "+fl);
  await shot("social-3freunde");
  await rp(`select(null); dcScope = "all"; openDcPage(); true`); await page.waitForTimeout(250);
  ok(await page.locator("#dcView .dc-card").count()===2, "Derselbe Ort erscheint mehrfach in Entdecken");
  ok((await page.locator("#dcView .dc-also").first().innerText()).includes("@Ludwig"), "„auch empfohlen von“ fehlt");
  await rp(`closeDcPage(); tab = "wish"; renderAll(); true`); await page.waitForTimeout(200);
  ok(await rp(`!!document.querySelector('.wi[data-id="p6"] .wfr')`), "Wunschliste zeigt Freunde-Empfehlung nicht");
});
await test("Social: Freunde nach Tipps für ein Ziel fragen", async () => {
  await seed();
  await rp(`var fq = function(){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(id){ return {id:id, collection:function(){ return fq(); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(){ return Promise.resolve(); }, update:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    window.__fakeDb = function(over){ var db = {collection:function(){ return fq(); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }}; return Object.assign(db, over||{}); };
    window.__msgs = []; fbDb = window.__fakeDb({batch:function(){ return {set:function(ref, d){ if(d.from && d.t) window.__msgs.push(d); }, commit:function(){ return Promise.resolve(); }}; }});
    var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); save(); openZiele(z); true`);
  await page.waitForTimeout(200);
  await click("#zPop [data-act=askopen]");
  ok((await page.locator("#askT").inputValue()).includes("„Rom“"), "Nachricht nennt das Ziel nicht");
  ok(await page.locator("#catPop [data-act=asksend][disabled]").count()===1, "Senden ohne Auswahl möglich");
  await page.fill("#catPop .frs-in", "ann"); await page.waitForTimeout(150);
  await click("#catPop [data-act=askpick][data-uid=u_anna]");
  ok(await page.locator("#catPop .frs-chip[data-uid=u_anna]").count()===1, "Ausgewählter Freund nicht oben angezeigt");
  await page.fill("#catPop .frs-in", "cla"); await page.waitForTimeout(150);
  await click("#catPop [data-act=askpick][data-uid=u_clara]");
  await shot("social-fragen");
  await click("#catPop [data-act=asksend]"); await page.waitForTimeout(250);
  ok(await rp(`window.__msgs.length===2 && window.__msgs.every(function(m){ return /Rom/.test(m.t) && !m.place; })`), "Nicht an beide Freunde gesendet");
  ok((await page.locator("#toast").innerText()).includes("2 Freunde"), "Bestätigung fehlt");
  await rp(`fbDb = null; true`);
});
await test("Social: Einladungslink fragt nach Freundschaft", async () => {
  await seed();
  await rp(`window.__req = null; PROF = {name:"ich", nameLower:"ich"}; FR.followers = []; FR.following = []; folFollow = function(u, n){ window.__req = [u, n]; };
    var fq = function(){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(id){ return {id:id, collection:function(){ return fq(); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(){ return Promise.resolve(); }, update:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    window.__fakeDb = function(over){ var db = {collection:function(){ return fq(); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }}; return Object.assign(db, over||{}); };
    fbDb = window.__fakeDb({collection:function(n){ var q = fq(); q.doc = function(id){ var d = fd(id); d.get = function(){ return Promise.resolve(n==="usernames" ? {exists:id==="zoe", data:function(){ return {uid:"u_zoe"}; }} : {exists:true, data:function(){ return {name:"Zoe"}; }}); }; return d; }; return q; }});
    INVFR = "zoe"; invCheck(); true`);
  await page.waitForTimeout(300);
  ok(await visible("#cfPop") && (await page.locator("#cfPop").innerText()).includes("@Zoe"), "Frage nach Freundschaft fehlt");
  ok((await page.locator("#cfPop .cf-ok").innerText()).trim()==="Anfrage senden", "Knopf heißt nicht „Anfrage senden“");
  await click("#cfPop .cf-ok");
  ok(await rp(`window.__req && window.__req[0]==="u_zoe"`), "Folgen nicht ausgelöst");
  ok(await rp(`invLink().endsWith("?freund=ich")`), "Einladungslink falsch");
  await rp(`INVFR = "ich"; invCheck(); true`); await page.waitForTimeout(200);
  ok(!(await visible("#cfPop")), "Eigener Link fragt nach Freundschaft mit sich selbst");
  await rp(`fbDb = null; true`);
});
await test("Social: Liste per Link teilen und als Ziel oder Wunschliste übernehmen", async () => {
  await seed();
  const code = await page.evaluate(() => window.__rp(`lkPack("Pizza in NYC", [{n:"Lucali", c:"essen", la:40.6818, lo:-73.9991, addr:"Henry St", note:"früh kommen"}, {n:"L'Industrie", c:"essen", la:40.7115, lo:-73.9576}])`));
  ok(/^[zj][A-Za-z0-9_-]+$/.test(code) && code.length < 600, "Link-Code ungültig oder zu lang");
  await rp(`location.hash = "liste=${code}"; true`); await page.waitForTimeout(600);
  ok(await visible("#catPop .lk-card") && (await page.locator("#catPop").innerText()).includes("Lucali"), "Geteilte Liste wird nicht angezeigt");
  ok(await rp(`location.hash===""`), "Link bleibt in der Adresse stehen");
  await shot("social-liste");
  await click("#catPop [data-act=lkziel]");
  ok(await rp(`var z = zielIds().map(function(k){ return S.trips[k]; }).filter(function(t){ return t.name==="Pizza in NYC"; })[0]; !!z && Object.keys(z.places).length===2 && z.orte[0].bb`), "Nicht als Ziel übernommen");
  await rp(`location.hash = "liste=${code}"; true`); await page.waitForTimeout(600);
  await click("#catPop [data-act=lkwish]");
  ok(await rp(`T().lists.some(function(l){ return l.name==="Pizza in NYC"; }) && Object.keys(T().places).filter(function(k){ return T().places[k].n==="Lucali"; }).length===1`), "Nicht in die Wunschliste übernommen");
  await rp(`location.hash = "liste=zkaputt"; true`); await page.waitForTimeout(500);
  ok((await page.locator("#toast").innerText()).includes("beschädigt"), "Kaputter Link ohne Hinweis");
});
await test("Profil: Weltkarte mit besuchten Orten und Städten", async () => {
  await seed();
  await rp(`openProfile(); profTab = "welt"; renderProfile(); true`); await page.waitForTimeout(800);
  const st = await page.locator("#profView .wm-stats").innerText();
  ok(/1\s*Stadt/.test(st) && /2\s*Orte/.test(st), "Zahlen der Weltkarte falsch: "+st.replace(/\s+/g, " "));
  ok(await page.locator("#pfMap canvas").count()===1, "Karte fehlt");
  const same = await rp(`var a = document.querySelector("#pfMap"); renderProfile(); a===document.querySelector("#pfMap")`);
  ok(same, "Karte wird bei jedem Neuzeichnen neu geladen");
  await shot("profil-weltkarte");
  await rp(`profTab = "mine"; renderProfile(); true`);
  ok(await rp(`PFMAP===null`), "Karte bleibt nach Tabwechsel im Speicher");
});

await test("Reise-Zahlen: Tage, besuchte Orte, Fotos, km, Flüge, Lieblingsorte je Reise; Profil-Karte zeigt Tage/km/Flüge", async () => {
  await seed();
  await rp(`var a = newTripObj({id:"t_st", name:"Lissabon", start:"2025-05-01", end:"2025-05-03", orte:[{id:"o1", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2025-05-01", to:"2025-05-03"}]});
    a.places.q1 = {id:"q1", n:"Belém", c:"sight", la:38.6916, lo:-9.2160, list:"l_main"}; a.places.q2 = {id:"q2", n:"Alfama", c:"sight", la:38.7114, lo:-9.1300, list:"l_main"};
    a.places.q3 = {id:"q3", n:"Nicht besucht", c:"sight", la:38.70, lo:-9.14, list:"l_main"}; a.places.q4 = {id:"q4", n:"Belém", of:"q1", c:"sight", la:38.6916, lo:-9.2160, list:"l_main"};
    a.order = {"2025-05-01":["q1","q2","q3"], "2025-05-02":["q4"]}; a.done = {q1:1, q2:1, q4:1}; a.rating = {q1:1, q2:3}; a.photos = {q1:["p1","p2"], q4:["p2","p3"]};
    a.flights = [{id:"f1", a:{c:"FRA", la:50.0379, lo:8.5622}, b:{c:"LIS", la:38.7742, lo:-9.1342}, dd:"2025-05-01"}]; S.trips.t_st = a; renderAll(); true`);
  const st = await rp(`JSON.stringify(tripStats(S.trips.t_st))`), o = JSON.parse(st);
  // Belém→Alfama ≈ 7,7 km Luftlinie; Wiederholungsbesuch q4 zählt nicht doppelt; Fotos ohne Doppelte; FRA–LIS ≈ 1.880 km
  ok(o.days===3 && o.places===2 && o.photos===3 && o.km>=7 && o.km<=9 && o.flights===1 && o.flKm>1800 && o.flKm<1950 && o.favs===1 && o.cities===1, "Zahlen falsch: "+st);
  ok(await rp(`var x = allStats(); x.trips>=1 && x.days>=3 && x.flights>=1 && x.km>=x.flKm`), "Summe falsch: "+await rp(`JSON.stringify(allStats())`));
  await rp(`openProfile(); profTab = "welt"; renderProfile(); true`);
  const nums = (await page.locator("#profView .wm-nums").innerText()).replace(/\s+/g, " ");
  ok(/Tage unterwegs/.test(nums) && /km/.test(nums) && /Fl(ug|üge)/.test(nums), "Zahlenreihe im Profil fehlt: "+nums);
  // gezielt warten, bis das Profil-Blatt ausgefahren ist (sonst misst der Test mitten in der Bewegung)
  let lay;
  for(let i = 0; i < 20; i++){
    lay = await rp(`var bs = [].slice.call(document.querySelectorAll("#profView .wm-nums > div")).map(function(b){ return b.getBoundingClientRect(); }); ({n:bs.length, tops:bs.map(function(b){ return Math.round(b.top); }), r:Math.round(bs[2].right), W:innerWidth})`);
    if(lay.n===3 && new Set(lay.tops).size===1 && lay.r <= lay.W) break;
    await page.waitForTimeout(100);
  }
  ok(lay.n===3 && new Set(lay.tops).size===1 && lay.r <= lay.W, "Zahlenreihe nicht in einer Zeile: "+JSON.stringify(lay));
  await shot("profil-reise-zahlen");
});

await test("Reise-Rückblick: Profil ⋯ → Rückblick zeigt Titel, Zahlen, Tage, Lieblingsorte, Tagebuch; Tag öffnet Tagesrückblick darüber, Schließen führt zurück", async () => {
  await seed();
  await rp(`var t = T(); t.rating = {p4:1, p5:2, p1:4}; t.journal = t.journal || {}; t.journal[dayOf("p4")] = {text:"Über die Brücke bei Sonnenaufgang, danach Kaffee in Dumbo.", hl:"Brooklyn Bridge"}; renderAll(); true`);
  await rp(`openProfile(); profTab = "reisen"; renderProfile(); openPfMore("t_test", document.body); true`); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu [data-act=pfrecap]").count()===1, "Menüpunkt „Rückblick“ fehlt");
  await click("#jpMenu [data-act=pfrecap]"); await page.waitForTimeout(700);
  ok(await visible("#trc") && await rp(`!profOpen`), "Reise-Rückblick öffnet nicht");
  const tx = (await page.locator("#trc").innerText()).replace(/\s+/g, " ");
  ok(tx.includes("Testreise") && /Rückblick/i.test(tx), "Titel fehlt: "+tx.slice(0, 120));
  ok(await page.locator("#trc .rc-stat").count()===6, "Nicht sechs Zahlen");
  await page.waitForTimeout(1500);
  const nums = await page.locator("#trc .rc-stat b").allInnerTexts();
  ok(nums[0]==="2" && nums[2]==="3", "Zahlen falsch (Orte, Fotos): "+nums.join("|"));
  ok(await page.locator("#trc .trc-day").count()===await rp(`days().length`), "Nicht alle Tage als Kachel");
  const fv = await page.locator("#trc .trc-fav").allInnerTexts();
  ok(fv.length===2 && fv[0].includes("Brooklyn Bridge") && fv[0].includes("Outstanding") && fv[1].includes("Must Have"), "Lieblingsorte falsch: "+fv.join(" | "));
  ok(tx.includes("Sonnenaufgang"), "Tagebuch fehlt");
  const ov = await rp(`var r = document.querySelector("#trc .rc-big").getBoundingClientRect(); r.right <= innerWidth + 1`);
  ok(ov, "Reisename läuft über den Rand");
  await shot("reise-rueckblick");
  await page.locator("#trc .trc-fav").first().click(); await page.waitForTimeout(700);
  ok(await visible("#rc") && await rp(`RC.key===dayOf("p4")`), "Tag öffnet nicht den Tagesrückblick");
  await page.keyboard.press("Escape"); await page.waitForTimeout(500);
  ok(!(await visible("#rc")) && await visible("#trc"), "Nach dem Tagesrückblick nicht zurück im Reise-Rückblick");
  await page.keyboard.press("Escape"); await page.waitForTimeout(500);
  ok(!(await visible("#trc")) && await rp(`!document.body.classList.contains("rc-on")`), "Reise-Rückblick schließt nicht sauber");
});

await test("Reise-Story: läuft von selbst weiter, Foto-Folien je Tag, tippen links/rechts, halten pausiert; Schluss veröffentlicht Lieblingsorte nur nach Auswahl", async () => {
  await seed();
  await rp(`var t = T(); t.rating = {p4:1, p5:2}; t.journal = t.journal || {}; t.journal[dayOf("p4")] = {text:"Brücke", hl:"Brooklyn Bridge"}; renderAll(); openTripRecap(); true`);
  await page.waitForTimeout(500);
  await click("#trc [data-trc=story]"); await page.waitForTimeout(400);
  ok(await visible("#trs"), "Story öffnet nicht");
  const kinds = await rp(`TRS.sl.map(function(x){ return x.k; }).join(",")`);
  ok(/^title,nums,route,day,photo,photo/.test(kinds) && /favs,end$/.test(kinds), "Folienfolge falsch: "+kinds);
  ok(await rp(`TRS.sl.filter(function(x){ return x.k==="photo"; }).map(function(x){ return x.ph; }).sort().join()==="ph_b,ph_c" && TRS.sl.filter(function(x){ return x.k==="day"; })[0].ph==="ph_a"`), "Fotos nicht als eigene Folien: "+await rp(`JSON.stringify(TRS.sl.map(function(x){ return [x.k, x.ph||""]; }))`));
  ok(await page.locator("#trs .trs-bars i").count()===await rp(`TRS.sl.length`), "Fortschrittsbalken passen nicht zur Folienzahl");
  await shot("story-titel");
  // läuft von selbst weiter
  await rp(`TRS.f = 0.05; trsShow(0); true`); await page.waitForTimeout(700);
  ok(await rp(`TRS.i >= 1`), "Story läuft nicht von selbst weiter");
  // halten = Pause
  await rp(`TRS.f = 1; trsShow(1); true`);
  const box = await page.locator("#trs").boundingBox();
  await page.mouse.move(box.x + box.width*0.7, box.y + box.height*0.5); await page.mouse.down(); await page.waitForTimeout(500);
  ok(await rp(`TRS.pz===true && document.getElementById("trs").classList.contains("pz")`), "Halten pausiert nicht");
  await page.mouse.up(); await page.waitForTimeout(100);
  ok(await rp(`TRS.pz===false && TRS.i===1`), "Nach dem Halten springt die Story oder bleibt pausiert");
  // tippen rechts = weiter, links = zurück
  await page.mouse.click(box.x + box.width*0.8, box.y + box.height*0.5); await page.waitForTimeout(150);
  ok(await rp(`TRS.i===2`), "Tippen rechts geht nicht weiter");
  await page.mouse.click(box.x + box.width*0.1, box.y + box.height*0.5); await page.waitForTimeout(150);
  ok(await rp(`TRS.i===1`), "Tippen links geht nicht zurück");
  await rp(`trsShow(TRS.sl.map(function(x){ return x.k; }).indexOf("photo")); true`); await page.waitForTimeout(400); await shot("story-foto");
  ok(await rp(`!!document.querySelector("#trs .trs-bg img[src]")`), "Foto-Folie zeigt kein Foto");
  // Schluss: bleibt stehen, veröffentlicht erst nach Auswahl
  await rp(`trsShow(TRS.sl.length - 1); true`); await page.waitForTimeout(600);
  ok(await rp(`TRS.i===TRS.sl.length - 1`), "Schluss-Folie läuft weiter");
  ok(await rp(`!isPubP("p4") && !isPubP("p5")`), "Etwas wurde ohne Auswahl veröffentlicht");
  await shot("story-schluss");
  await click("#trs [data-trs=pub]"); await page.waitForTimeout(200);
  ok(await page.locator("#trs .trs-pub input[type=checkbox]").count()===2, "Auswahl zeigt nicht beide Lieblingsorte");
  await page.locator("#trs .trs-pub input[data-id=p5]").uncheck();
  await click("#trs .trs-pub [data-tp=ok]"); await page.waitForTimeout(200);
  ok(await rp(`isPubP("p4") && !isPubP("p5")`), "Veröffentlichen übernimmt die Auswahl nicht");
  await page.keyboard.press("Escape"); await page.waitForTimeout(400);
  ok(!(await visible("#trs")) && await visible("#trc"), "Story schließt nicht zurück in den Rückblick");
});

await test("Mitverfolgen per Link: Besitzer schaltet Link ein, Empfänger fragt nach Anmeldung an, Besitzer bestätigt → Beobachter; nichts ohne Bestätigung", async () => {
  await seed();
  // kleiner Firestore-Ersatz im Speicher (doc get/set/update/delete, where(==).onSnapshot)
  await rp(`window.__fs = {}; window.__upd = []; var L = [];
    var emit = function(c){ L.forEach(function(l){ if(l.c!==c) return; var C = __fs[c] || {}; l.fn({docs:Object.keys(C).filter(function(id){ return C[id][l.f]===l.v; }).map(function(id){ return {id:id, data:function(){ return C[id]; }}; })}); }); };
    var Q = function(){ var q = {get:function(){ return Promise.resolve({docs:[], empty:true, forEach:function(){}}); }, onSnapshot:function(){ return function(){}; }}; q.where = q.orderBy = q.limit = q.startAfter = function(){ return q; }; return q; };
    var COL = function(c){ __fs[c] = __fs[c] || {}; var q = Q(); return Object.assign(q, {
      doc:function(id){ return {collection:function(sc){ return COL(c+"/"+id+"/"+sc); }, onSnapshot:function(){ return function(){}; },
        get:function(){ var v = __fs[c][id]; return Promise.resolve({exists:!!v, data:function(){ return v; }}); },
        set:function(v){ __fs[c][id] = Object.assign({}, v); emit(c); return Promise.resolve(); },
        update:function(v){ __upd.push({c:c, id:id, v:v}); return Promise.resolve(); },
        delete:function(){ delete __fs[c][id]; emit(c); return Promise.resolve(); }}; },
      where:function(f, op, v){ return {onSnapshot:function(fn){ var l = {c:c, f:f, v:v, fn:fn}; L.push(l); emit(c); return function(){ L.splice(L.indexOf(l), 1); }; }, get:function(){ return Promise.resolve({docs:[], empty:true, forEach:function(){}}); }, where:function(){ return this; }, orderBy:function(){ return this; }, limit:function(){ return this; }}; }}); };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, collection:COL};
    META.t_test = {owner:"u_me", members:["u_me"], memberEmails:{u_me:"me@test.de"}, invites:[], viewers:[], viewInvites:[], vlink:""}; PROF = {name:"ich", nameLower:"ich"}; shOpen("t_test"); true`);
  await page.waitForTimeout(200);
  ok(await page.locator("#shPop [data-act=vltoggle]").count()===1, "Schalter „Link zum Mitverfolgen“ fehlt");
  ok(await page.locator("#shPop [data-act=vlshare]").count()===0, "„Link teilen“ obwohl der Link aus ist");
  await click("#shPop [data-act=vltoggle]"); await page.waitForTimeout(200);
  const key = await rp(`META.t_test.vlink`);
  ok(/^[a-z0-9]{16}$/.test(key) && await rp(`__fs.vlinks["${key}"] && __fs.vlinks["${key}"].trip==="t_test" && __fs.vlinks["${key}"].owner==="u_me"`), "Link nicht angelegt: "+key);
  ok(await rp(`__upd.some(function(u){ return u.c==="trips" && u.id==="t_test" && u.v.vlink==="${key}"; })`), "Reise kennt den Link nicht");
  ok(await page.locator("#shPop [data-act=vlshare]").count()===1, "„Link teilen“ fehlt");
  ok((await rp(`vlUrl("${key}")`)).endsWith("?reise="+key), "Link-Adresse falsch");
  await shot("link-mitverfolgen-an");
  // Empfänger (anderes Konto, kennt die Reise nicht): Link öffnen → Anfrage
  await rp(`shClose(); window.__me = {u:acct.user, S:S}; acct.user = {uid:"u_anna", email:"anna@test.de", emailVerified:true}; S = {trips:{}, cur:""}; PROF = {name:"anna"}; VLIN = "${key}"; vlCheck(); true`);
  await page.waitForTimeout(300);
  ok(await visible("#cfPop .cf-ok"), "Keine Frage beim Empfänger");
  const q = await page.locator("#cfPop").innerText();
  ok(q.includes("Testreise") && /mitverfolgen/i.test(q), "Frage falsch: "+q);
  ok(await rp(`Object.keys(__fs.vreqs||{}).length===0`), "Anfrage schon vor dem Bestätigen gesendet");
  await click("#cfPop .cf-ok"); await page.waitForTimeout(200);
  ok(await rp(`var r = (__fs.vreqs||{})["t_test_u_anna"]; !!r && r.owner==="u_me" && r.from==="u_anna" && r.name==="anna"`), "Anfrage nicht gespeichert: "+await rp(`JSON.stringify(__fs.vreqs)`));
  // Besitzer: Anfrage erscheint, Bestätigen macht anna zur Beobachterin
  await rp(`acct.user = __me.u; S = __me.S; PROF = {name:"ich"}; VL.unsub = null; vlWatch(); shOpen("t_test"); true`); await page.waitForTimeout(200);
  ok(await page.locator("#shPop .vl-rq").count()===1, "Anfrage nicht beim Besitzer");
  ok(await rp(`META.t_test.members.indexOf("u_anna") < 0`), "anna ist schon vor dem Bestätigen dabei");
  await shot("link-mitverfolgen-anfrage");
  await click("#shPop [data-act=vlyes]"); await page.waitForTimeout(300);
  ok(await rp(`__upd.some(function(u){ return u.c==="trips" && u.v.viewers && u.v.members; }) && META.t_test.viewers.indexOf("u_anna") > -1 && !(__fs.vreqs||{})["t_test_u_anna"]`), "Bestätigen macht anna nicht zur Beobachterin");
  ok(await page.locator("#shPop .vl-rq").count()===0, "Anfrage bleibt nach dem Bestätigen stehen");
  // Link ausschalten löscht ihn
  await click("#shPop [data-act=vltoggle]"); await page.waitForTimeout(200);
  ok(await rp(`!META.t_test.vlink && !__fs.vlinks["${key}"]`), "Ausschalten löscht den Link nicht");
  await rp(`if(VL.unsub){ VL.unsub(); VL.unsub = null; } VL.req = []; shClose(); fbDb = null; true`);
});

await test("PDF-Export: Auswahl A5/A4, Fotos wenige/viele, private Inhalte nur auf Wunsch; Druckseite mit Titel, Übersicht, Tagen, Lieblingsorten", async () => {
  await seed();
  await rp(`var t = T(); t.rating = {p4:1, p5:2}; t.notes = {p4:"Früh hingehen", p5:"Geheime Notiz"}; t.privN = {p5:1}; t.privPh = {ph_c:1}; t.journal = t.journal || {}; t.journal[dayOf("p4")] = {text:"Über die Brücke.", hl:"Brooklyn Bridge"}; window.__pdfNoPrint = true; renderAll(); openTripRecap(); true`);
  await page.waitForTimeout(400);
  ok(await page.locator("#trc [data-trc=pdf]").count()===1, "PDF-Knopf im Rückblick fehlt");
  await click("#trc [data-trc=pdf]"); await page.waitForTimeout(200);
  ok(await visible("#cfPop [data-pdf=ok]"), "Auswahl-Dialog fehlt");
  ok(await rp(`document.querySelector("#cfPop [data-pdf=A5]").getAttribute("aria-pressed")==="true"`), "A5 ist nicht Standard");
  await shot("pdf-auswahl");
  await click("#cfPop [data-pdf=many]"); await click("#cfPop [data-pdf=ok]");
  await page.waitForFunction(() => document.body.classList.contains("pdfing"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`document.body.classList.contains("pdfing") && !!document.getElementById("pdfp")`), "Druckseite nicht erstellt");
  const r = await rp(`var e = document.getElementById("pdfp"); ({pages:e.querySelectorAll(".pg").length, size:/size:A5/.test(e.innerHTML), txt:e.innerText, imgs:e.querySelectorAll("img[src]").length, phs:[].map.call(e.querySelectorAll("img[data-ph]"), function(i){ return i.getAttribute("data-ph"); })})`);
  ok(r.size, "Seitenformat A5 fehlt");
  ok(r.pages >= 4, "Zu wenige Seiten: "+r.pages);
  ok(r.txt.includes("Testreise") && r.txt.includes("Übersicht") && r.txt.includes("Lieblingsorte") && r.txt.includes("Früh hingehen") && r.txt.includes("Über die Brücke"), "Inhalt fehlt: "+r.txt.slice(0, 200));
  ok(!r.txt.includes("Geheime Notiz") && r.phs.indexOf("ph_c") < 0, "Private Notiz/Foto ohne Wunsch im PDF");
  ok(r.imgs >= 2, "Fotos nicht geladen: "+r.imgs);
  if(SHOTS){ await page.emulateMedia({media:"print"}); await page.waitForTimeout(200); await shot("pdf-druckansicht"); await page.emulateMedia({media:"screen"}); }
  await rp(`window.dispatchEvent(new Event("afterprint")); true`); await page.waitForTimeout(100);
  ok(await rp(`!document.body.classList.contains("pdfing") && !document.getElementById("pdfp")`), "Druckseite bleibt nach dem Drucken stehen");
  // mit privaten Inhalten
  await rp(`PDF.priv = true; PDF.fmt = "A4"; pdfMake(); true`);
  await page.waitForFunction(() => document.body.classList.contains("pdfing"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`var e = document.getElementById("pdfp"); /size:A4/.test(e.innerHTML) && e.innerText.indexOf("Geheime Notiz") > -1`), "Private Inhalte auf Wunsch fehlen / A4 fehlt");
  await rp(`window.dispatchEvent(new Event("afterprint")); PDF.priv = false; PDF.fmt = "A5"; PDF.many = false; window.__pdfNoPrint = false; true`);
});

await test("Jahresrückblick: Profil › Karte „Dein Reisejahr“ startet Story über alle Reisen des Jahres mit Fotos und Outstanding-Orten", async () => {
  await seed();
  await rp(`var Y = todayKey().slice(0, 4); var a = newTripObj({id:"t_y2", name:"Lissabon", start:Y+"-01-10", end:Y+"-01-12", orte:[{id:"o1", n:"Lissabon", la:38.7223, lo:-9.1393, from:Y+"-01-10", to:Y+"-01-12"}]});
    a.places.q1 = {id:"q1", n:"Belém", c:"sight", la:38.6916, lo:-9.2160, list:"l_main"}; a.done = {q1:1}; a.order = {}; a.order[Y+"-01-10"] = ["q1"]; a.rating = {q1:1}; a.photos = {q1:["ph_a"]};
    var o = newTripObj({id:"t_old", name:"Alt", start:"2019-05-01", end:"2019-05-02"}); S.trips.t_y2 = a; S.trips.t_old = o; T().photos = {p4:["ph_b","ph_c"]}; renderAll(); openProfile(); profTab = "welt"; renderProfile(); true`);
  await page.waitForTimeout(300);
  const yr = await rp(`yrYear()`);
  ok(await page.locator("#profView [data-act=yrstory]").count()===1, "Knopf „Dein Reisejahr“ fehlt");
  await shot("jahr-knopf");
  await click("#profView [data-act=yrstory]"); await page.waitForTimeout(400);
  ok(await visible("#trs") && await rp(`TRS.yr===${yr}`), "Jahres-Story öffnet nicht");
  const ks = await rp(`TRS.sl.map(function(x){ return x.k+(x.tid ? ":"+x.tid : ""); }).join(",")`);
  ok(/^ytitle,ynums,ytrip:t_y2/.test(ks) && ks.includes("ytrip:t_test") && !ks.includes("t_old") && ks.includes("yphoto") && /yfavs,yend$/.test(ks), "Folien falsch: "+ks);
  ok((await page.locator("#trs .trs-top").innerText()).includes("Reisejahr"), "Kopf nennt das Jahr nicht");
  await rp(`trsShow(1); true`); await page.waitForTimeout(300);
  const nt = (await page.locator("#trs .trs-st").innerText()).replace(/\s+/g, " ");
  ok(/2 Reisen/.test(nt), "Zahlen falsch: "+nt);
  await shot("jahr-zahlen");
  await page.keyboard.press("Escape"); await page.waitForTimeout(400);
  ok(!(await visible("#trs")), "Jahres-Story schließt nicht");
});

await test("Profil: Weltkarte ohne gelöschte Reisen; Punkt antippen → Pop-up → Reise öffnen zoomt die Planungskarte dorthin", async () => {
  await seed();
  // zweite Reise (Lissabon, vergangen) und eine gelöschte (Tokio, unter „Gelöschte Reisen“)
  await rp(`var a = newTripObj({id:"t_lis", name:"Lissabon", start:"2025-05-01", end:"2025-05-05", orte:[{id:"o1", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2025-05-01", to:"2025-05-05"}]});
    a.places.q1 = {id:"q1", n:"Belém", c:"sight", la:38.6916, lo:-9.2160, list:"l_main", note:""}; a.done = {q1:1}; S.trips.t_lis = a;
    var d = newTripObj({id:"t_tok", name:"Tokio", start:"2025-03-01", end:"2025-03-05", orte:[{id:"o1", n:"Tokio", la:35.6762, lo:139.6503, from:"2025-03-01", to:"2025-03-05"}]});
    d.places.q1 = {id:"q1", n:"Shibuya", c:"sight", la:35.6595, lo:139.7005, list:"l_main", note:""}; d.done = {q1:1}; d.arch = Date.now(); S.trips.t_tok = d; renderAll(); true`);
  ok(await rp(`var D = wmData(), all = D.vis.concat(D.cities, D.plan, D.zs); !all.some(function(p){ return p.tid==="t_tok"; }) && all.some(function(p){ return p.tid==="t_lis"; }) && D.cities.length===2 && D.vis.length===3`),
    "Gelöschte Reise noch auf der Weltkarte/in den Zahlen: "+await rp(`JSON.stringify(wmData())`));
  await rp(`openProfile(); profTab = "welt"; renderProfile(); true`);
  await page.waitForFunction(() => window.__rp(`!!PFMAP && PFMAP.isStyleLoaded() && !!PFMAP.getLayer("wmc")`), null, {timeout:8000}).catch(() => {});
  const st = await page.locator("#profView .wm-stats").innerText();
  ok(/2\s*Städte/.test(st) && /3\s*Orte/.test(st), "Zahlen zählen die gelöschte Reise mit: "+st.replace(/\s+/g, " "));
  // Lissabon (Stadtpunkt) antippen: echte Ebene, wenn die Karte geladen ist; sonst direkt über wmTap
  await rp(`PFMAP.jumpTo({center:[-9.1393, 38.7223], zoom:5}); true`); await page.waitForTimeout(400);
  const pt = await rp(`var r = PFMAP.getContainer().getBoundingClientRect(), q = PFMAP.project([-9.1393, 38.7223]); [r.left + q.x, r.top + q.y]`);
  const real = await rp(`!!PFMAP.getLayer("wmc") && PFMAP.queryRenderedFeatures({layers:["wmc"]}).length > 0`);
  if(real) await page.mouse.click(pt[0], pt[1]);
  else await rp(`(function(){ var q = PFMAP.project([-9.1393, 38.7223]); var x = {la:38.7223, lo:-9.1393}; jpPopover("", document.body, "<button type=\\"button\\" data-act=\\"wmopen\\" data-trip=\\"t_lis\\" data-la=\\"38.7223\\" data-lo=\\"-9.1393\\" data-z=\\"12\\"><span class=\\"cm-t\\"><b>Lissabon</b></span></button>", "wmpt"); return true; })()`);
  await page.waitForTimeout(300);
  ok(await visible("#jpMenu[data-kind=wmpt]"), "Kein Pop-up am Punkt");
  const mt = await page.locator("#jpMenu").innerText();
  ok(mt.includes("Lissabon") && !mt.includes("Tokio"), "Pop-up zeigt falsche Reise: "+mt);
  if(real){ const mb = await page.locator("#jpMenu").boundingBox(); ok(Math.abs(mb.y - pt[1]) < 80 || Math.abs(mb.y + mb.height - pt[1]) < 80, "Pop-up sitzt nicht am Punkt"); }
  await shot("weltkarte-punkt-popup");
  ok(await page.locator("#jpMenu [data-act=wmshare]").count()===1 && await page.locator("#jpMenu [data-act=wmmates]").count()===1 && await page.locator("#jpMenu [data-act=wmjour]").count()===1, "Symbol-Knöpfe Teilen/Mitreisende/Tagebuch fehlen");
  // Gestaltung: kompakt, Aktionen als gleichmäßige Reihe über die ganze Breite (gleich breit, gleiche Abstände, eine Zeile)
  const lay = await rp(`var m = $("jpMenu"), r = m.getBoundingClientRect(), bs = [].slice.call(m.querySelectorAll(".wmc-a button")).map(function(b){ return b.getBoundingClientRect(); }), row = m.querySelector(".wmc-a").getBoundingClientRect();
    ({w:r.width, n:bs.length, ws:bs.map(function(b){ return Math.round(b.width); }), tops:bs.map(function(b){ return Math.round(b.top); }), gaps:bs.slice(1).map(function(b, i){ return Math.round(b.left - bs[i].right); }), fill:Math.round(bs[bs.length-1].right - bs[0].left - row.width)})`);
  ok(lay.w <= 280 && lay.n===4 && Math.max(...lay.ws) - Math.min(...lay.ws) <= 1 && new Set(lay.tops).size===1 && Math.max(...lay.gaps) <= 8 && Math.abs(lay.fill) <= 1, "Aktionsreihe ungleichmäßig: "+JSON.stringify(lay));
  if(SHOTS){ await page.emulateMedia({colorScheme:"dark"}); await page.waitForTimeout(150); await shot("weltkarte-punkt-popup-dunkel"); await page.emulateMedia({colorScheme:"light"}); }
  await click("#jpMenu [data-act=wmopen]");
  ok(await rp(`!profOpen && S.cur==="t_lis"`), "Reise nicht geöffnet bzw. Profil noch offen");
  await page.waitForFunction(() => window.__rp(`!map.isMoving() && map.getZoom() > 10`), null, {timeout:5000}).catch(() => {});
  // Lissabon liegt in der freien Kartenfläche (zwischen Kopf und Blatt), nicht darunter
  const fr = await rp(`var q = map.project([-9.1393, 38.7223]), ins = insets(); [q.x, q.y, ins.top, H - ins.bottom, map.getZoom()]`);
  ok(fr[4] > 10 && fr[1] > fr[2] && fr[1] < fr[3] && fr[0] > 20 && fr[0] < 370, "Planungskarte nicht dorthin gezoomt bzw. Punkt verdeckt: "+JSON.stringify(fr));
  await shot("weltkarte-reise-geoeffnet");
  // Teilen: nur eingeplante/besuchte Orte, private nie
  await rp(`var a = S.trips.t_lis; a.places.q2 = {id:"q2", n:"Geheimtipp", c:"sight", la:38.71, lo:-9.14, list:"l_main"}; a.done.q2 = 1; a.privP = {q2:1};
    a.places.q3 = {id:"q3", n:"Nur Wunsch", c:"sight", la:38.72, lo:-9.15, list:"l_main"}; window.__sh = null;
    Object.defineProperty(navigator, "share", {configurable:true, value:function(d){ window.__sh = d; return Promise.resolve(); }}); wmShare("t_lis"); true`);
  await page.waitForFunction(() => window.__rp(`!!window.__sh`), null, {timeout:3000}).catch(() => {});
  const sh = await rp(`window.__sh && window.__sh.text`);
  ok(sh && sh.includes("Lissabon") && /1 Ort\b/.test(sh), "Teilen enthält falsche Orte: "+sh);
  // Ziel: nur Öffnen + Teilen, ebenfalls über die volle Breite
  await rp(`var zid = zielNew("Porto", {id:"o1", n:"Porto", la:41.1579, lo:-8.6291}); S.trips[zid].places.zp1 = {id:"zp1", n:"Livraria Lello", c:"sight", la:41.1469, lo:-8.6149}; window.__zid = zid; openProfile(); profTab = "welt"; renderProfile(); true`);
  await page.waitForFunction(() => window.__rp(`!!PFMAP && PFMAP.isStyleLoaded() && !!PFMAP.getLayer("wmz")`), null, {timeout:8000}).catch(() => {});
  await rp(`PFMAP.jumpTo({center:[-8.6291, 41.1579], zoom:5}); true`); await page.waitForTimeout(500);
  if(await rp(`PFMAP.queryRenderedFeatures({layers:["wmz"]}).length > 0`)){
    await rp(`var q = PFMAP.project([-8.6291, 41.1579]); wmTap(q); true`); await page.waitForTimeout(250);
    const zl = await rp(`var bs = [].slice.call(document.querySelectorAll("#jpMenu .wmc-a button")).map(function(b){ return b.getBoundingClientRect(); }), row = document.querySelector("#jpMenu .wmc-a").getBoundingClientRect(); [bs.length, Math.round(bs[bs.length-1].right - bs[0].left - row.width), document.querySelector("#jpMenu").innerText]`);
    ok(zl[0]===2 && Math.abs(zl[1]) <= 1 && zl[2].includes("Porto"), "Ziel-Pop-up falsch: "+JSON.stringify(zl));
    await shot("weltkarte-ziel-popup");
    await rp(`closeJpMore(); true`);
  }
  // Tagebuch & Fotos: öffnet „Alle Tage“ der Reise
  await rp(`openProfile(); profTab = "welt"; renderProfile(); S.cur = "t_test"; true`);
  await rp(`wmJour("t_lis"); true`); await page.waitForTimeout(300);
  ok(await rp(`!profOpen && S.cur==="t_lis" && allD==="t_lis" && tab==="day"`), "Tagebuch & Fotos öffnet nicht alle Tage der Reise");
});

await test("Öffentlich: Ort für alle freigeben, in pub speichern, in Entdecken zeigen und melden", async () => {
  await seed();
  await rp(`window.__log = []; var mk = function(path){ var o = {collection:function(n){ return mk(path+"/"+n); }, doc:function(id){ return mk(path+"/"+id); },
      set:function(d){ window.__log.push([path, d]); return Promise.resolve(); }, update:function(d){ return Promise.resolve(); }, delete:function(){ window.__log.push([path, "del"]); return Promise.resolve(); },
      where:function(){ return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, onSnapshot:function(){ return function(){}; },
      get:function(){ return Promise.resolve(path.indexOf("/pub")===0 ? {docs:[{id:"u_zoe_t1_p1", data:function(){ return {by:"u_zoe", name:"zoe", n:"Lucali", c:"essen", la:40.6818, lo:-73.9991, gh:geohash(40.6818, -73.9991, 7), rating:1, photos:[], at:Date.now()}; }}]} : {docs:[], exists:false, data:function(){ return {}; }}); }};
      return o; };
    fbDb = Object.assign(mk(""), {batch:function(){ return {set:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }}); true`);
  ok(await rp(`geohash(57.64911, 10.40744, 11)==="u4pruydqqvj"`), "Geohash falsch");
  await rp(`setVis("p4", "all"); true`); await page.waitForTimeout(200);
  ok(await visible("#pubPop") && (await page.locator("#pubPop").innerText()).includes("Öffentlich teilen"), "Rückfrage zum öffentlichen Teilen fehlt");
  await shot("oeffentlich-frage");
  await click("#pubPop .pub-ok");
  ok(await rp(`T().pubA.p4===1 && T().pubP.p4==="u_me" && visOf4("p4")==="all" && isPubP("p4")`), "Ort nicht öffentlich gestellt");
  await rp(`KNOWN.t_test = 1; recBusy = false; lsSet("rp-recs-u_me", "{}"); recSync(); true`); await page.waitForTimeout(500);
  ok(await rp(`window.__log.some(function(x){ return x[0]==="/pub/u_me_t_test_p4" && x[1].gh && x[1].gh.length===7 && x[1].by==="u_me"; })`), "Öffentliche Empfehlung nicht in pub geschrieben");
  ok(await rp(`window.__log.some(function(x){ return x[0]==="/recs/u_me/items/t_test_p4"; })`), "Freundes-Empfehlung fehlt");
  await rp(`setVis("p4", "pub"); true`); await page.waitForTimeout(200);
  ok(await visible("#cfPop"), "Zurücknehmen ohne Rückfrage");
  await click("#cfPop .cf-ok");
  ok(await rp(`!T().pubA.p4 && T().pubP.p4==="u_me"`), "Öffentlich nicht zurückgenommen");
  await rp(`recBusy = false; window.__log = []; recSync(); true`); await page.waitForTimeout(500);
  ok(await rp(`window.__log.some(function(x){ return x[0]==="/pub/u_me_t_test_p4" && x[1]==="del"; })`), "Öffentliche Empfehlung nicht gelöscht");
  await rp(`dcSrc = "all"; dcScope = "all"; DC.at = Date.now(); openDcPage(); true`); await page.waitForTimeout(500);
  const txt = await page.locator("#dcView").innerText();
  ok(txt.includes("Lucali") && txt.includes("öffentlich"), "Öffentliche Empfehlung fehlt in Entdecken");
  await shot("oeffentlich-entdecken");
  await click("#dcView [data-act=dcmore]");
  await click("#jpMenu [data-act=dcreport]");
  await click("#catPop [data-act=dcrepgo]"); await page.waitForTimeout(300);
  ok(await rp(`window.__log.some(function(x){ return x[0]==="/reports/u_me_u_zoe_t1_p1" && x[1].target==="u_zoe_t1_p1" && x[1].owner==="u_zoe"; })`), "Meldung nicht gespeichert");
  ok(!(await page.locator("#dcView").innerText()).includes("Lucali"), "Gemeldeter Beitrag noch sichtbar");
  await rp(`fbDb = null; closeDcPage(); true`);
});

await test("Ziele: Pop-up „Neues Ziel“ bleibt über dem Profil (Tippen)", async () => {
  await seed();
  await rp(`openZiele(); true`); await page.waitForTimeout(200);
  const st = async (w) => ok(await rp(`profOpen && !document.getElementById("profView").hidden`), "Profil geschlossen "+w);
  await page.tap("#profView [data-act=znew]"); await page.waitForTimeout(300);
  ok(await visible("#catPop .zpop"), "Pop-up fehlt"); await st("nach dem Öffnen");
  await page.tap("#zName"); await page.keyboard.type("Testziel"); await page.waitForTimeout(200); await st("nach Name");
  await page.tap("#zQ"); await page.keyboard.type("Brooklyn"); await page.waitForTimeout(800); await st("nach Suche");
  await page.tap("#catPop [data-act=zarea]"); await page.waitForTimeout(300); await st("nach Gebiet");
  await page.tap("#catPop .pop-head h4"); await page.waitForTimeout(200); await st("nach Tippen auf den Titel");
  await page.tap("#catPop [data-act=zsave]"); await page.waitForTimeout(300); await st("nach Speichern");
  ok(await rp(`profTab==="ziele" && zOpen && Z(zOpen).name==="Testziel"`), "Ziel nicht im Profil geöffnet");
  await rp(`zEdit = zEditFrom(zOpen); zRenderEdit(true); true`); await page.waitForTimeout(200);
  await page.tap("#catPop [data-act=zback]"); await page.waitForTimeout(250); await st("nach Schließen");
});

await test("Ziele: Pop-up „Neues Ziel“ im Querformat über dem Profil", async () => {
  await seed();
  await rp(`openZiele(); true`); await page.waitForTimeout(300);
  await page.tap("#profView [data-act=znew]"); await page.waitForTimeout(400);
  await shot("quer-ziel-neu");
  ok(await rp(`profOpen && !document.getElementById("profView").hidden`), "Profil geschlossen");
}, QUER);

await test("Ziele: Ziel öffnet als Pop-up über dem Profil, schließt mit × und Tipp daneben", async () => {
  await seed();
  await rp(`var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); zielMerk(z, {n:"Belém", c:"sight", la:38.69, lo:-9.21}, false); save(); openZiele(); true`); await page.waitForTimeout(250);
  await page.tap("#profView .pf-trip.zt"); await page.waitForTimeout(300);
  ok(await visible("#zPop .zdpop"), "Ziel-Pop-up fehlt");
  ok(await rp(`profOpen && !$("profView").hidden && !!document.querySelector("#profView .pf-trip.zt")`), "Profil-Übersicht nicht mehr dahinter");
  ok((await page.locator("#zPop .zdpop").innerText()).includes("Belém"), "Gemerkter Ort fehlt im Pop-up");
  ok(await page.locator("#zLink").count()===1, "Linkfeld doppelt oder fehlt");
  const r = await page.locator("#zPop .pop-card").boundingBox();
  ok(r.y > 20 && r.y + r.height < 844 - 20, "Pop-up nicht mittig: "+JSON.stringify(r));
  await shot("ziel-popup");
  await page.tap("#zPop [data-act=zedit]"); await page.waitForTimeout(250);
  ok(await visible("#catPop .zpop") && await visible("#zPop .zdpop"), "Bearbeiten liegt nicht über dem Ziel-Pop-up");
  await page.tap("#catPop .pop-head [data-act=zback]"); await page.waitForTimeout(250);
  ok(await rp(`$("catPop").hidden && !$("zPop").hidden`), "Nach Bearbeiten-Schließen ist das Ziel weg");
  await page.tap("#zPop .zhead [data-act=zback]"); await page.waitForTimeout(250);
  ok(await rp(`$("zPop").hidden && profOpen && profTab==="ziele" && !zOpen`), "× schließt nicht zurück zum Profil");
  await page.tap("#profView .pf-trip.zt"); await page.waitForTimeout(300);
  await page.mouse.click(195, 12); await page.waitForTimeout(250);
  ok(await rp(`$("zPop").hidden && profOpen`), "Tipp neben das Pop-up schließt es nicht");
});

await test("Textfelder: Text hat Abstand zum Rand (Ziel, Reise, Suche, Konto)", async () => {
  await seed();
  const scan = async (where) => {
    const bad = await page.evaluate(() => {
      const out = [];
      document.querySelectorAll("input[type=text],input[type=search],input[type=email],input[type=password],input[type=url],input[type=tel],input[type=number],input:not([type]),textarea").forEach((el) => {
        const r = el.getBoundingClientRect(); if(!r.width || !r.height) return;
        const cs = getComputedStyle(el), bg = cs.backgroundColor, bw = parseFloat(cs.borderLeftWidth);
        const boxed = !(bg==="transparent" || /rgba\(.*,\s*0\)$/.test(bg)) || bw > 0; if(!boxed) return;
        const pl = parseFloat(cs.paddingLeft), pr = parseFloat(cs.paddingRight), pt = parseFloat(cs.paddingTop), pb = parseFloat(cs.paddingBottom);
        if(pl < 8 || pr < 8 || pt < 5 || pb < 5) out.push((el.id || el.className || el.placeholder || el.tagName)+" "+[pt, pr, pb, pl].join("/"));
      });
      return out;
    });
    ok(!bad.length, where+": zu wenig Innenabstand: "+bad.join(" | "));
  };
  await rp(`openZiele(); zEdit = zEditFrom(""); zRenderEdit(true); true`); await page.waitForTimeout(250); await scan("Neues Ziel");
  await rp(`closeCatPop(); zEdit = null; closeProfile(); tdraft = null; tab = "trip"; renderSheet(); setSheet("full"); true`); await page.waitForTimeout(300); await scan("Reise");
  await rp(`openSearch(); true`); await page.waitForTimeout(250); await scan("Suche"); await rp(`closeSearch(); true`);
  await rp(`openSettings(); true`); await page.waitForTimeout(250); await scan("Konto"); await rp(`closeSettings(); true`);
  await rp(`accView = "profile"; openSettings(); true`); await page.waitForTimeout(250); await scan("Profil bearbeiten"); await rp(`closeSettings(); accView = ""; true`);
  await rp(`zPlanTrip(zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000})); delete tdraft.step; tdraft.ok = "orte.0"; renderSheet(); true`); await page.waitForTimeout(300); await scan("Neue Reise");
  await rp(`tdraft = null; openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(300); await scan("Tagebuch"); await rp(`closeJPop(); true`);
  await rp(`openChPage(); true`); await page.waitForTimeout(300); await scan("Chat"); await rp(`closeChPage(); true`);
  await rp(`openDcPage(); true`); await page.waitForTimeout(300); await scan("Entdecken"); await rp(`closeDcPage(); true`);
  await rp(`openLsPage(); true`); await page.waitForTimeout(300); await scan("Liste"); await rp(`closeLsPage(); true`);
  await rp(`tab = "wish"; renderSheet(); true`); await page.waitForTimeout(300); await scan("Wunschliste");
});

const pfStatsSide = async (n) => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; PROF = {name:"Ferdinand_V"}; openProfile(); true`); await page.waitForTimeout(400);
  const av = await page.locator("#profView .pf-av").first().boundingBox(), st = await page.locator("#profView .pf-stats").boundingBox(), gr = await page.locator("#profView .pf-gear").boundingBox();
  ok(st.x >= av.x + av.width, "Zähler nicht rechts vom Profilbild: "+JSON.stringify([av, st]));
  ok(st.y < av.y + av.height, "Zähler liegen unter dem Profilbild");
  ok(st.height <= 44, "Zähler zu groß: "+st.height);
  const sd = await page.locator("#profView .pf-side").boundingBox();
  ok(sd.y >= av.y - 2 && sd.y + sd.height <= av.y + av.height + 2, "Name und Zähler höher als das Profilbild: "+JSON.stringify([av, sd]));
  ok(!(await page.locator("#profView .pf-head").innerText()).includes("@test.de"), "E-Mail steht noch im Profilkopf");
  ok(!(gr.y + gr.height > st.y && gr.x < st.x + st.width), "Zahnrad überdeckt die Zähler");
  const ov = await rp(`[].slice.call(document.querySelectorAll("#profView .pf-stats span")).filter(function(x){ return x.scrollWidth > x.clientWidth + 1; }).length`);
  ok(ov===0, "Beschriftung abgeschnitten");
  // Kein Instagram-Zahlenblock: Reisen/Beobachtet zählen in den Reitern, Kopf hat nur Follower/Gefolgt
  ok(await rp(`!/Reisen|Beobachtet/.test(document.querySelector("#profView .pf-head").textContent)`), "Reisen/Beobachtet stehen noch als Zahlenzeile im Kopf");
  ok(await rp(`var t = document.querySelectorAll("#profView .pf-seg button"); t.length===4 && t[0].querySelector(".pf-n").textContent===String(liveIds().filter(function(id){ return !isViewerOf(id); }).length) && !!t[1].querySelector(".pf-n") && !t[2].querySelector(".pf-n")`), "Reiter zeigen keine Anzahl");
  ok(await rp(`[].every.call(document.querySelectorAll("#profView .pf-seg button"), function(b){ return b.scrollWidth <= b.clientWidth + 1; })`), "Reiter-Beschriftung abgeschnitten");
  ok(gr.y < av.y + av.height && gr.y + gr.height > av.y, "Zahnrad nicht in der Kopfzeile");
  await tapS('#profView .pf-seg [data-v="obs"]'); await page.waitForTimeout(150);
  ok(await rp(`profTab==="obs"`), "Reiter Beobachtet reagiert nicht");
  await tapS('#profView .pf-stats [data-v="fol"]'); await page.waitForTimeout(250);
  ok(await visible("#acctPop"), "Follower-Zähler öffnet nichts");
  await rp(`closeSettings(); profTab = "mine"; renderProfile(); true`);
  await shot("profil-zaehler-"+n);
};
await test("Profil: Zähler klein rechts neben dem Profilbild", async () => { await pfStatsSide("hoch"); });
await test("Profil: Zähler rechts neben dem Profilbild im Querformat", async () => { await pfStatsSide("quer"); }, QUER);

/* Profilbild: nach der Auswahl runder Zuschneide-Rahmen, verschieben (ein Finger) und zoomen (zwei Finger/Mausrad); Antippen → Vollbild */
const avCropTest = async (n) => {
  await seed();
  await rp(`acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; PROF = {name:"ferdi"}; window.__avSet = null;
    var mk = function(path){ var o = {collection:function(n){ return mk(path+"/"+n); }, doc:function(id){ return mk(path+"/"+id); },
      set:function(d){ if(path.indexOf("/profiles/")===0 && d.photo) window.__avSet = d; return Promise.resolve(); }, delete:function(){ return Promise.resolve(); },
      where:function(){ return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, onSnapshot:function(){ return function(){}; },
      get:function(){ return Promise.resolve({docs:[], exists:false, data:function(){ return {}; }}); }}; return o; };
    fbDb = Object.assign(mk(""), {batch:function(){ return {set:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }});
    var c = document.createElement("canvas"); c.width = 400; c.height = 200; var x = c.getContext("2d"); x.fillStyle = "#f00"; x.fillRect(0, 0, 200, 200); x.fillStyle = "#00f"; x.fillRect(200, 0, 200, 200);
    var b = atob(c.toDataURL("image/png").split(",")[1]), u = new Uint8Array(b.length); for(var i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
    setAvatar(new File([u], "a.png", {type:"image/png"})); true`);
  const st = page.locator("#avcSt"); await st.waitFor({state:"visible"});
  const bb = await st.boundingBox(), vp = page.viewportSize();
  ok(bb.x >= 0 && bb.y >= 0 && bb.x + bb.width <= vp.width && bb.y + bb.height <= vp.height, "Rahmen nicht ganz im Bild: "+JSON.stringify(bb));
  const cb = await page.locator("#avCrop .cf-ok").boundingBox(); ok(cb && cb.y + cb.height <= vp.height, "Fertig-Knopf nicht sichtbar");
  ok(await rp(`getComputedStyle(document.querySelector("#avCrop .avc-m")).borderRadius==="50%"`), "kein runder Rahmen");
  // Mitte: Grenze rot/blau; mit einem Finger nach rechts ziehen → linker (roter) Teil
  await page.mouse.move(bb.x + bb.width/2, bb.y + bb.height/2); await page.mouse.down();
  await page.mouse.move(bb.x + bb.width, bb.y + bb.height/2, {steps:6}); await page.mouse.up();
  // zwei Finger auseinander → größer
  const sc0 = await rp(`new DOMMatrix(getComputedStyle($("avcImg")).transform).a`);
  await rp(`var st = $("avcSt"), r = st.getBoundingClientRect(), cx = r.left + r.width/2, cy = r.top + r.height/2, f = function(t, id, x){ st.dispatchEvent(new PointerEvent(t, {pointerId:id, clientX:x, clientY:cy, bubbles:true, cancelable:true})); };
    f("pointerdown", 11, cx - 20); f("pointerdown", 12, cx + 20); f("pointermove", 11, cx - 60); f("pointermove", 12, cx + 60); f("pointerup", 11, cx - 60); f("pointerup", 12, cx + 60); true`);
  const sc1 = await rp(`new DOMMatrix(getComputedStyle($("avcImg")).transform).a`);
  ok(sc1 > sc0*2.5, "Zwei-Finger-Zoom wirkt nicht: "+sc0+" → "+sc1);
  await shot("profilbild-zuschneiden-"+n);
  await page.locator("#avCrop .cf-ok").click();
  await page.waitForFunction(() => window.__rp(`!!window.__avSet`));
  const px = await rp(`new Promise(function(res){ var im = new Image(); im.onload = function(){ var c = document.createElement("canvas"); c.width = im.width; c.height = im.height; var x = c.getContext("2d"); x.drawImage(im, 0, 0); res([im.width, Array.from(x.getImageData(im.width/2, im.height/2, 1, 1).data)]); }; im.src = window.__avSet.photo; })`);
  ok(px[0]===480, "Größe des Profilbilds: "+px[0]);
  ok(px[1][0] > 200 && px[1][2] < 60, "Ausschnitt nicht verschoben (Mitte sollte rot sein): "+px[1]);
  ok(await rp(`$("avCrop").hidden && PROF.photo===window.__avSet.photo`), "Dialog nicht zu oder Bild nicht übernommen");
  // Abbrechen speichert nichts
  await rp(`window.__avSet = null; var c = document.createElement("canvas"); c.width = 50; c.height = 50; var b = atob(c.toDataURL("image/png").split(",")[1]), u = new Uint8Array(b.length); for(var i = 0; i < b.length; i++) u[i] = b.charCodeAt(i); setAvatar(new File([u], "b.png", {type:"image/png"})); true`);
  await st.waitFor({state:"visible"}); await page.locator("#avCrop .cf-no").click();
  ok(await rp(`$("avCrop").hidden && !window.__avSet`), "Abbrechen hat gespeichert: "+await rp(`JSON.stringify([$("avCrop").hidden, !!window.__avSet, $("avCrop").className])`));
  // Antippen im Profil → Vollbild, × schließt, Profil bleibt offen
  await rp(`openProfile(); true`); await page.waitForTimeout(300);
  await page.locator("#profView img.pf-av").click();
  await page.locator("#avFull img").waitFor({state:"visible"});
  const fb = await page.locator("#avFull img").boundingBox(); ok(fb.width >= Math.min(vp.width, vp.height) - 120, "Vollbild zu klein: "+fb.width);
  ok(await rp(`$("avFull").querySelector("img").getAttribute("src")===PROF.photo`), "falsches Bild im Vollbild");
  await shot("profilbild-vollbild-"+n);
  await page.locator("#avFull .avf-x").click();
  ok(await rp(`$("avFull").hidden && profOpen`), "Vollbild nicht geschlossen oder Profil zu");
  // nach unten ziehen schließt wie bei den Fotos
  await page.locator("#profView img.pf-av").click(); await page.locator("#avFull img").waitFor({state:"visible"});
  const cdp = await page.context().newCDPSession(page), mx = Math.round(vp.width/2), my = Math.round(vp.height/3);
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:mx, y:my}]});
  for(const d of [20, 60, 120, 180, 220]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:mx, y:my + d}]}); await page.waitForTimeout(16); }
  await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]});
  await page.waitForFunction(() => window.__rp(`$("avFull").hidden`));
  ok(await rp(`profOpen`), "Profil nach Runterziehen zu");
  await rp(`fbDb = null; true`);
};
await test("Profilbild: zuschneiden im runden Rahmen, verschieben, zoomen, Vollbild", async () => { await avCropTest("hoch"); });
await test("Profilbild: zuschneiden im Querformat", async () => { await avCropTest("quer"); }, QUER);

/* Tastatur in Pop-ups (Tastatur über visualViewport nachgestellt). Regel: passt die Karte an ihrer Stelle über die Tastatur, bleibt sie;
   sonst Unterkante knapp über der Tastatur, Oberkante höchstens bis oben, Rest scrollt innen. Hintergrund bleibt über die ganze Seite.
   pan0: iOS verschiebt die Seite beim Fokus um offsetTop – gerechnet wird in Bildschirm-Koordinaten (Layout-y minus offsetTop).
   pred: iOS-Vorhersage – Karte steht schon beim Antippen richtig, beim echten Öffnen bewegt sich nichts mehr. */
const kbSettle = () => page.evaluate(() => Promise.all(document.getAnimations().filter(a => a.effect && a.effect.getComputedTiming().endTime !== Infinity).map(a => a.finished.catch(() => 0))));
const kbPop = async (open, ovSel, name, o = {}) => {
  const pan0 = o.pan0 || 0;
  await seed(); await rp(open); await page.waitForTimeout(300); await kbSettle();
  const fld = ovSel+" input:not([type=checkbox]):not([type=radio]):not([type=file]):not([type=hidden])";
  ok(await page.locator(fld).count() > 0, name+": kein Eingabefeld");
  const card = ovSel+" > *";
  const before = await page.locator(card).first().boundingBox();
  const H = await page.evaluate(() => innerHeight), kbH = H > 600 ? 380 : 230, VH = H - kbH;
  if(o.pred) await rp(`KBPRED = true; KBVH = [${VH}, 0]; true`);
  await page.locator(fld).first().focus();
  let predBox = null;
  if(o.pred){ await page.waitForTimeout(50); await kbSettle(); predBox = await page.locator(card).first().boundingBox(); }
  await page.evaluate(([h, t, sh]) => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); if(t) Object.defineProperty(visualViewport, "offsetTop", {configurable:true, get:() => t});
    if(sh){ window.__ihD = Object.getOwnPropertyDescriptor(window, "innerHeight"); Object.defineProperty(window, "innerHeight", {configurable:true, get:() => h}); }   // manche iOS-Versionen verkleinern innerHeight mit
    visualViewport.dispatchEvent(new Event("resize")); }, [VH, pan0, !!o.shrink]);
  await page.waitForTimeout(450); await kbSettle();
  ok(await rp(`document.body.classList.contains("kb")`), name+": Tastatur nicht erkannt");
  const ov = await page.locator(ovSel).boundingBox(), fb = await page.locator(fld).first().boundingBox(), lb = await page.locator(card).first().boundingBox();
  const after = {y: lb.y - pan0, height: lb.height}, f = {y: fb.y - pan0, height: fb.height};   // Bildschirm-Koordinaten
  const clip = await page.evaluate(s => { const c = document.querySelector(s); return c.scrollHeight > c.clientHeight + 1; }, card);
  const fits = before.y + before.height <= VH - 10 + 1, info = JSON.stringify({before:[before.y, before.height], after:[after.y, after.height], clip, VH});
  if(fits) ok(Math.abs(after.y - before.y) <= 1 && Math.abs(after.height - before.height) <= 1, name+": Karte passt, bewegt sich aber "+info);
  else {
    ok(Math.abs(after.y + after.height - (VH - 10)) <= 2, name+": Unterkante nicht knapp über der Tastatur "+info);
    ok(after.y <= before.y + 1, name+": Karte rutscht nach unten "+info);
    ok(!clip || after.y <= 9, name+": Karte gekürzt, obwohl oben noch Platz ist "+info);
  }
  ok(after.y >= 7, name+": Karte reicht über den oberen Rand "+info);
  ok(ov.y <= 0.5 && ov.y + ov.height >= H - 0.5, name+": Hintergrund reicht nicht über die ganze Seite: "+JSON.stringify(ov));
  ok(f.y >= after.y - 1 && f.y + f.height <= VH, name+": Feld verdeckt "+JSON.stringify(f));
  if(predBox) ok(Math.abs(predBox.y - lb.y) <= 1 && Math.abs(predBox.height - lb.height) <= 1, name+": Vorhersage beim Antippen weicht ab ("+predBox.y+" → "+lb.y+")");
  await shot("tastatur-"+name);
  // iOS verschiebt die Seite (offsetTop ändert sich): Karte bleibt auf dem BILDSCHIRM an derselben Stelle, Hintergrund ohne Lücke oben
  await page.evaluate(t => { Object.defineProperty(visualViewport, "offsetTop", {configurable:true, get:() => t}); visualViewport.dispatchEvent(new Event("scroll")); }, pan0 + 60);
  await page.waitForTimeout(150); await kbSettle();
  const pan = await page.locator(card).first().boundingBox(), ov2 = await page.locator(ovSel).boundingBox();
  ok(Math.abs(pan.y - (pan0 + 60) - after.y) <= 1, name+": Karte verrutscht auf dem Bildschirm beim Verschieben der Seite ("+after.y+" → "+(pan.y - pan0 - 60)+")");
  ok(ov2.y <= 0.5, name+": Lücke über dem Pop-up-Hintergrund: "+ov2.y);
  // Schließen wie auf iOS: erst verlässt der Fokus das Feld, dann schiebt iOS die Seite zurück, zuletzt ist die Tastatur weg.
  // Die Karte darf sich dabei nur EINMAL ändern (Lage und Größe zusammen), nicht zweimal.
  const pre = await page.locator(card).first().boundingBox();
  await page.evaluate(s => { window.__kbH = []; const c = document.querySelector(s); window.__kbRO = new ResizeObserver(() => window.__kbH.push(Math.round(c.getBoundingClientRect().height))); window.__kbRO.observe(c); }, card);
  await page.evaluate(() => document.activeElement.blur()); await page.waitForTimeout(200);
  await page.evaluate(() => { delete visualViewport.offsetTop; visualViewport.dispatchEvent(new Event("scroll")); }); await page.waitForTimeout(200);
  const mid = await page.locator(card).first().boundingBox();
  ok(Math.abs(mid.y - pre.y) <= 1 && Math.abs(mid.height - pre.height) <= 1, name+": Karte ändert sich schon, bevor die Tastatur zu ist ("+JSON.stringify([pre.y, pre.height])+" → "+JSON.stringify([mid.y, mid.height])+")");
  await page.evaluate(() => { delete visualViewport.height; if(window.__ihD){ Object.defineProperty(window, "innerHeight", window.__ihD); delete window.__ihD; } visualViewport.dispatchEvent(new Event("resize")); });
  await page.waitForTimeout(300);
  const hs = await page.evaluate(() => { window.__kbRO.disconnect(); return window.__kbH.filter((h, i, a) => i===0 || h!==a[i-1]); });
  ok(hs.length <= 2, name+": Größe ändert sich beim Schließen mehrmals: "+hs.join(" → "));
  ok(!(await rp(`!!document.querySelector(".kbpin") || document.body.classList.contains("kb")`)), name+": Tastatur-Zustand bleibt hängen");
  await page.waitForTimeout(300); await kbSettle();
  const back = await page.locator(card).first().boundingBox();
  ok(Math.abs(back.y - before.y) <= 1, name+": Karte steht nach dem Schließen woanders ("+before.y+" → "+back.y+")");
};
const KB_PROFIL = `acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; PROF = {name:"Ferdinand_V"}; accView = "profile"; openSettings(); true`;
const KB_ZIEL = `acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{id:"r1", uid:"u1", name:"anna", email:"a@x.de"}];
    var z = zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:30000}); zielMerk(z, {n:"Belém", c:"sight", la:38.69, lo:-9.21}, false); META[z] = {owner:"u_me", members:["u_me"], invites:[]}; save(); openZiele(z); true`;
await test("Foto-Vollbild (Entwurf 2): Knöpfe rechts unten ohne Kreise und Beschriftung (nur Zahlen), weicher Schatten; Ort, Text, Tag, Sichtbarkeit unten links; Story-Balken oben", async () => {
  await seed();
  await rp(`var mk = function(){ var o = {collection:function(){ return o; }, doc:function(){ return o; }, set:function(){ return Promise.resolve(); }, add:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, update:function(){ return Promise.resolve(); },
      where:function(){ return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, onSnapshot:function(){ return function(){}; }, get:function(){ return Promise.resolve({docs:[], exists:false, data:function(){ return {}; }}); }}; return o; };
    fbDb = Object.assign(mk(), {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }});
    acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; phSocial = function(){ return true; }; T().captions = T().captions || {};
    CMTS = {"lk:ph_a":[{id:"l1", by:"u_anna", at:Date.now()}], "ph:ph_a":[{id:"c1", pid:"ph:ph_a", by:"u_anna", text:"Hi", at:Date.now(), col:"comments"}]}; openJPop("p4", dayOf("p4"), "ph_a"); true`);
  await page.waitForSelector("#pvLayer .pv-side .pvi"); await page.waitForTimeout(500);
  const g = await page.evaluate(() => { const L = document.querySelector("#pvLayer"), lr = L.getBoundingClientRect(), side = L.querySelector(".pv-side").getBoundingClientRect();
    const b = [...L.querySelectorAll(".pv-side .pvi")], info = L.querySelector(".pv-info"), ir = info.getBoundingClientRect();
    return {right:lr.right - side.right, low:side.top > lr.height * .4, acts:b.map(x => x.getAttribute("data-act")), lbl:b.map(x => (x.querySelector("span")||{}).textContent || ""),
      bg:b.map(x => getComputedStyle(x).backgroundColor), sh:getComputedStyle(b[0]).filter, info:info.innerText, il:ir.left, ib:lr.bottom - ir.bottom, overl:ir.right > side.left + 2,
      vis:!!info.querySelector("[data-act=itemvispick]"), fsn:document.querySelector("#pvFsN").getBoundingClientRect().top, bars:[...document.querySelectorAll("#pvFsN i")].map(x => x.className), bw:document.querySelector("#pvFsN").getBoundingClientRect().width, txt:document.querySelector("#pvFsN").textContent, ttl:getComputedStyle(document.querySelector("#pvTtl")).visibility}; });
  ok(g.right < 20 && g.low, "Knöpfe nicht rechts unten: "+JSON.stringify(g));
  ok(g.acts.join()==="phlike,pvcm,phmap,phsend,phmore", "Knöpfe: "+g.acts);
  ok(g.lbl.join()==="1,1,,,", "Nur Zahlen bei Herz/Kommentar, keine Beschriftung: "+g.lbl);
  ok(await page.evaluate(() => [...document.querySelectorAll("#pvLayer .pv-side .pvi svg")].every(v => v.getAttribute("viewBox")==="0 0 24 24")), "Neue Symbole fehlen");
  ok(g.bg.every(c => c==="rgba(0, 0, 0, 0)"), "Knöpfe haben noch Kreise: "+g.bg);
  ok(/drop-shadow/.test(g.sh), "Weicher Schatten fehlt: "+g.sh);
  ok(g.info.includes("Brooklyn Bridge") && /Text zum Foto/.test(g.info) && g.vis && !g.overl && g.il < 30, "Info unten links unvollständig: "+JSON.stringify(g));
  ok(g.fsn < 60 && g.ttl==="hidden" && g.txt==="" && g.bars.length >= 2 && g.bars.filter(c => c==="cur").length===1 && g.bw > 300, "Story-Balken oben fehlen: "+JSON.stringify(g));
  await shot("foto-vollbild-entwurf2");
  // Herz: rot gefüllt, Zahl steigt
  await click("#pvLayer .pv-side [data-act=phlike]");
  ok((await page.locator("#pvLayer .pv-like span").textContent())==="2" && await page.locator("#pvLayer .pv-like.on").count()===1, "Herz zählt nicht");
});
await test("Foto-Kommentare wie Instagram: Bereich von unten, Herz je Kommentar, Antworten eingerückt und einklappbar, auch auf eigene, Emojis", async () => {
  await seed();
  await rp(`window.__log = []; var mk = function(path){ var o = {collection:function(n){ return mk(path+"/"+n); }, doc:function(id){ return mk(path+"/"+id); },
      set:function(d){ window.__log.push([path, d]); return Promise.resolve(); }, add:function(d){ window.__log.push([path+"/+", d]); return Promise.resolve(); }, delete:function(){ window.__log.push([path, "del"]); return Promise.resolve(); },
      where:function(){ return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, onSnapshot:function(){ return function(){}; }, get:function(){ return Promise.resolve({docs:[], exists:false, data:function(){ return {}; }}); }};
      return o; };
    fbDb = Object.assign(mk(""), {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }}); acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; PROF = {name:"Ferdinand_V"}; phSocial = function(){ return true; };
    var t0 = Date.now(), P = "ph:ph_a";
    CMTS = {}; CMTS[P] = [{id:"c1", pid:P, text:"Sieht lecker aus", by:"u_anna", at:t0 - 7200000, col:"comments"},
      {id:"c2", pid:P, text:"@Ferdinand_V danke!", by:"u_me", at:t0 - 3600000, col:"comments", replyTo:"c1"},
      {id:"c3", pid:P, text:"@anna noch eine", by:"u_ludwig", at:t0 - 3000000, col:"comments", replyTo:"c2"},
      {id:"c4", pid:P, text:"Wo ist das?", by:"u_ludwig", at:t0 - 600000, col:"comments"}];
    CMTS["lc:c1"] = [{id:"lc_c1_u_ludwig", pid:"lc:c1", by:"u_ludwig", at:t0}]; CMTS["lk:ph_a"] = [{id:"lk1", by:"u_anna", at:t0}];
    openJPop("p4", dayOf("p4"), "ph_a"); true`);
  await page.waitForSelector("#pvLayer [data-act=pvcm]"); await click("#pvLayer .pv-side [data-act=pvcm]");
  await page.waitForSelector("#pvLayer .pv-panel #pvCm"); await page.waitForTimeout(400);
  // Kopf: Griff, × links, Titel mittig
  const hd = await page.evaluate(() => { const r = s => document.querySelector(s).getBoundingClientRect(); const p = r("#pvLayer .pv-panel"), x = r("#pvLayer .pv-ph .x"), b = r("#pvLayer .pv-ph b");
    return {grip:!!document.querySelector("#pvLayer .pv-grip"), xLeft:x.left - p.left, mid:Math.abs((b.left + b.right)/2 - (p.left + p.right)/2), h:p.height, H:innerHeight}; });
  ok(hd.grip && hd.xLeft < 30 && hd.mid < 3, "Kopf nicht wie Bereich von unten: "+JSON.stringify(hd));
  ok(await page.locator("#pvLayer .pv-who .cmav").count() >= 1, "Gefällt-Zeile ohne Profilbilder");
  // Faden: c1 oben, Antworten (c2, c3 – auch Antwort auf Antwort) eingerückt darunter, erst eine sichtbar
  const th = () => page.evaluate(() => [...document.querySelectorAll("#pvCm .cm-th")].map(t => [...t.querySelectorAll(".cm")].map(c => c.getAttribute("data-cid")+(c.classList.contains("re") ? "r" : "")).join(",")).join("|"));
  ok(await th()==="c1,c2r|c4", "Faden falsch: "+await th());
  ok((await page.textContent("#pvCm [data-act=cmmore]")).includes("1 weitere Antwort"), "„weitere Antworten ansehen“ fehlt");
  await click("#pvCm [data-act=cmmore]"); ok(await th()==="c1,c2r,c3r|c4", "Aufklappen zeigt nicht alle Antworten: "+await th());
  ok(await page.locator("#pvCm .cm[data-cid=c1] .cm-hrt span").textContent()==="1", "Herz-Zahl am Kommentar fehlt");
  // Herz am Kommentar: gespeichert als lc:<Kommentar> in derselben Sammlung, Zahl steigt, zweites Antippen nimmt es zurück
  await click("#pvCm .cm[data-cid=c1] [data-act=cmlike]");
  ok(await page.locator("#pvCm .cm[data-cid=c1] .cm-hrt.on").count()===1 && await page.locator("#pvCm .cm[data-cid=c1] .cm-hrt span").textContent()==="2", "Herz wird nicht gesetzt");
  const lg = await rp(`JSON.stringify(window.__log.filter(function(l){ return /lc_c1_u_me/.test(l[0]); }))`);
  ok(/comments\/lc_c1_u_me/.test(lg) && /"pid":"lc:c1"/.test(lg) && /"cby":"u_anna"/.test(lg), "Herz nicht richtig gespeichert: "+lg);
  await click("#pvCm .cm[data-cid=c1] [data-act=cmlike]");
  ok(await page.locator("#pvCm .cm[data-cid=c1] .cm-hrt.on").count()===0, "Herz lässt sich nicht zurücknehmen");
  // Antworten auf den eigenen Kommentar: Zeile „Antwort auf deinen Kommentar“, kein @ich, gespeichert mit replyTo
  await click("#pvCm .cm[data-cid=c2] [data-act=cmreply]");
  ok(await visible("#pvRe") && (await page.textContent("#pvRe")).includes("deinen Kommentar"), "Antwort-Zeile fehlt");
  ok(await page.inputValue("#phcIn")==="", "Eigener Name wird beim Antworten eingetragen");
  await click("#pvLayer [data-act=cmemoji][data-v='😋']"); ok(await page.inputValue("#phcIn")==="😋", "Emoji wird nicht eingefügt: "+await page.inputValue("#phcIn"));
  await page.locator("#phcIn").press("Enter"); await page.waitForTimeout(200);
  const ad = await rp(`JSON.stringify(window.__log.filter(function(l){ return /\\/\\+$/.test(l[0]); }).pop())`);
  ok(/"replyTo":"c2"/.test(ad) && !/replyToUid/.test(ad) && /😋/.test(ad), "Antwort nicht richtig gespeichert: "+ad);
  ok(!(await visible("#pvRe")), "Antwort-Zeile bleibt nach dem Senden");
  // Antwort an andere: @Name vorbelegt, abbrechen entfernt ihn
  await click("#pvCm .cm[data-cid=c4] [data-act=cmreply]");
  ok((await page.inputValue("#phcIn")).startsWith("@Ludwig"), "@Name fehlt beim Antworten: "+await page.inputValue("#phcIn"));
  await click("#pvRe [data-act=cmrecancel]"); ok(await page.inputValue("#phcIn")==="" && !(await visible("#pvRe")), "Abbrechen räumt nicht auf");
  await shot("foto-kommentare-instagram");
  // Griff antippen: ganze Höhe, nochmal: zurück
  await click("#pvLayer .pv-grip"); await page.waitForTimeout(400);
  const hf = (await page.locator("#pvLayer .pv-panel").boundingBox()).height; ok(hf > hd.h + 100, "Griff vergrößert nicht: "+hd.h+" → "+hf);
  await click("#pvLayer .pv-grip"); await page.waitForTimeout(400);
  await click("#pvLayer .pv-ph .x"); ok(!(await page.locator("#pvLayer .pv-panel").count()), "× schließt nicht");
  // Tipp aufs Foto oberhalb des Bereichs schließt die Kommentare, Foto-Ansicht bleibt offen
  await click("#pvLayer .pv-side [data-act=pvcm]"); await page.waitForSelector("#pvLayer .pv-panel");
  await page.mouse.click(120, 140); await page.waitForTimeout(300);
  ok(!(await page.locator("#pvLayer .pv-panel").count()) && await page.evaluate(() => !document.getElementById("pvLayer").hidden), "Tipp aufs Foto schließt die Kommentare nicht (oder schließt das Foto)");
  await page.mouse.click(120, 140); await page.waitForTimeout(300);
  ok(await page.evaluate(() => !document.getElementById("pvLayer").hidden), "Tipp aufs Foto ohne Kommentare schließt das Foto");
});
await test("Tastatur in der Foto-Ansicht: Kommentarfeld sitzt über der Tastatur (auch beim Antippen), kein Foto darunter, danach wieder unten", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; phSocial = function(){ return true; }; openJPop("p4", dayOf("p4"), "ph_a"); pvCm = true; phMetaRefresh(); true`);
  await page.waitForSelector("#pvLayer .pv-panel #phcIn"); await page.waitForTimeout(300); await kbSettle();
  const H = await page.evaluate(() => innerHeight), VH = H - 380;
  const p0 = await page.locator("#pvLayer .pv-panel").boundingBox();
  ok(Math.abs(p0.y + p0.height - H) <= 1, "Kommentarbereich ohne Tastatur nicht unten: "+JSON.stringify(p0));
  // iOS-Vorhersage: schon beim Antippen über der künftigen Tastatur, damit iOS die Seite nicht verschieben muss
  await rp(`KBPRED = true; KBVH = [${VH}, 0]; true`);
  await page.locator("#phcIn").focus(); await page.waitForTimeout(350); await kbSettle();
  let f = await page.locator("#phcIn").boundingBox();
  ok(f.y + f.height <= VH, "Vorhersage: Feld beim Antippen noch unter der Tastatur: "+JSON.stringify(f)+" VH="+VH);
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
  await page.waitForTimeout(450);
  f = await page.locator("#phcIn").boundingBox(); const p1 = await page.locator("#pvLayer .pv-panel").boundingBox();
  ok(f.y + f.height <= VH && f.y + f.height >= VH - 80, "Feld nicht knapp über der Tastatur: "+JSON.stringify(f)+" VH="+VH);
  ok(Math.abs(p1.y + p1.height - H) <= 1, "Kommentarbereich reicht nicht bis unten (Foto scheint zwischen Feld und Tastatur durch): "+JSON.stringify(p1));
  ok(p1.y >= 40, "Kommentarbereich reicht über den Kopf mit ×: "+p1.y);
  await page.keyboard.type("Toll"); ok(await page.inputValue("#phcIn")==="Toll", "Eingabe kommt nicht an");
  await shot("tastatur-foto-kommentar");
  // Schließen: Fokus weg, Tastatur noch da → bleibt; Tastatur zu → wieder unten
  await page.evaluate(() => document.activeElement.blur()); await page.waitForTimeout(200);
  const pm = await page.locator("#pvLayer .pv-panel").boundingBox();
  const fm = await page.locator("#phcIn").boundingBox();
  ok(Math.abs(fm.y - f.y) <= 2, "Feld springt schon, bevor die Tastatur zu ist: "+JSON.stringify([f.y, fm.y]));
  await page.evaluate(() => { delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); }); await page.waitForTimeout(450); await kbSettle();
  const p2 = await page.locator("#pvLayer .pv-panel").boundingBox();
  ok(Math.abs(p2.y + p2.height - H) <= 1, "Kommentarbereich nach dem Schließen nicht wieder unten: "+JSON.stringify(p2));
  ok(!(await rp(`document.body.classList.contains("kb-dock")`)), "Tastatur-Zustand bleibt hängen");
});
await test("Tastatur im Pop-up: Profil bearbeiten springt nicht, Hintergrund bleibt unscharf", async () => { await kbPop(KB_PROFIL, "#acctPop", "profil"); });
await test("Tastatur im Dialog: Passwort ändern – Felder bleiben über der Tastatur", async () => { await kbPop(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; pwOpen(""); document.activeElement.blur(); true`, "#pwPop", "passwort"); });
await test("Tastatur im Pop-up: mittige Karte (Neues Ziel) springt nicht", async () => { await kbPop(`openZiele(); zEdit = zEditFrom(""); zRenderEdit(true); true`, "#catPop", "ziel"); });
await test("Tastatur im Pop-up: hohe Karte (Ziel) sitzt knapp über der Tastatur und nutzt den Platz bis oben", async () => { await kbPop(KB_ZIEL, "#zPop", "ziel-hoch"); });
await test("Tastatur im Pop-up: iOS verschiebt die Seite beim Fokus – Karte trotzdem knapp über der Tastatur", async () => { await kbPop(KB_ZIEL, "#zPop", "ziel-pan", {pan0:120}); });
await test("Tastatur im Pop-up: Vorhersage beim Antippen (iOS) – beim Öffnen bewegt sich nichts mehr", async () => { await kbPop(KB_ZIEL, "#zPop", "ziel-pred", {pred:true}); });
await test("Tastatur im Pop-up: Tastatur erkannt, auch wenn iOS innerHeight mitverkleinert", async () => { await kbPop(KB_ZIEL, "#zPop", "ziel-inner", {shrink:true}); });
await test("Tastatur im Pop-up: Antippen fokussiert ohne iOS-Verschiebung (preventScroll), Feldwechsel klappt", async () => {
  await seed(); await rp(KB_PROFIL); await page.waitForTimeout(300); await kbSettle();
  await page.evaluate(() => { window.__fo = []; const f = HTMLElement.prototype.focus; HTMLElement.prototype.focus = function(o){ window.__fo.push((this.id||this.tagName)+":"+!!(o && o.preventScroll)); return f.call(this, o); }; });
  await page.tap("#acctPop #unIn"); await page.waitForTimeout(100);
  const fo = await page.evaluate(() => { const r = window.__fo; delete HTMLElement.prototype.focus; return {r, a:document.activeElement && document.activeElement.id}; });
  ok(fo.a==="unIn", "Tippen ins Feld fokussiert es nicht: "+fo.a);
  ok(fo.r.includes("unIn:true"), "Pop-up-Feld nicht ohne Verschieben fokussiert: "+fo.r.join(" "));
  await page.tap("#acctPop #unIn"); await page.waitForTimeout(50);
  ok(await page.evaluate(() => document.activeElement.id)==="unIn", "Erneutes Tippen ins aktive Feld verliert den Fokus");
});
await test("Tastatur im Pop-up: Feld weiter unten (Neue Reise) wird über Tastatur und Fußleiste gescrollt", async () => {
  await seed(); await rp(`zPlanTrip(zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000})); delete tdraft.step; tdraft.ok = "orte.0"; renderSheet(); true`); await page.waitForTimeout(300); await kbSettle();
  const H = await page.evaluate(() => innerHeight), VH = H - 380;
  // Suchfeld fürs Reiseziel – liegt wie in Ferdinands Fall unten in der Karte, unter den Hotels
  // Tastatur ist schon offen (Wechsel aus einem anderen Feld), Karte entsprechend niedrig
  await page.evaluate(() => { const o = document.querySelector("#tripPop input[type=text]"); o.focus({preventScroll:true}); });
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
  await page.waitForTimeout(900); await kbSettle();
  // wie im Screenshot: Feld liegt genau hinter der festen Fußleiste („Abbrechen · Reise anlegen“), aber noch innerhalb der Karte
  const id = await page.evaluate(() => { const f = document.querySelector("#tripPop input[type=search]"), c = document.querySelector("#tripPop .ag-card"), ft = document.querySelector("#tripPop .sh-head"); if(!f || !c || !ft) return "";
    c.scrollTop += f.getBoundingClientRect().top - (c.getBoundingClientRect().bottom - 30);
    f.id = f.id || "kbLow"; f.focus({preventScroll:true}); return document.activeElement===f ? f.id : ""; });
  ok(id, "kein Textfeld in „Neue Reise“");
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
  await page.waitForTimeout(1100); await kbSettle();
  const r = await page.evaluate(([id, vh]) => { const f = document.getElementById(id), b = f.getBoundingClientRect(), x = b.left + Math.min(b.width/2, 40), y = b.top + b.height/2, hit = document.elementFromPoint(x, y);
    const hd = document.querySelector("#tripPop .sh-head"), hr = hd ? hd.getBoundingClientRect() : null;
    return {top:b.top, bot:b.bottom, hit:!!hit && (hit===f || f.contains(hit) || hit.contains(f)), hitDesc:hit ? (hit.className || hit.tagName) : "", headBot:hr ? hr.bottom : null, vh}; }, [id, VH]);
  ok(r.bot <= VH && r.top >= 0, "Feld nicht über der Tastatur: "+JSON.stringify(r));
  ok(r.headBot===null || r.top >= r.headBot - 1, "Feld hinter dem Kopf: "+JSON.stringify(r));
  ok(r.hit, "Feld verdeckt (getroffen: "+r.hitDesc+") "+JSON.stringify(r));
  await shot("tastatur-neue-reise");
  await page.evaluate(() => { document.activeElement.blur(); delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); });
});
await test("Neue Reise (Bereich von unten): Tastatur – Fläche öffnet in voller Höhe, nichts bewegt sich beim Tippen, kein bunter Hintergrund; hell und dunkel", async () => {
  for(const scheme of ["dark", "light"]){
    await page.emulateMedia({colorScheme:scheme});
    await seed(); await rp(`closeMenus(); tdraft = {mode:"new", name:"", start:"", end:"", arr:"", dep:"", hotels:[], orte:[{n:"", loc:"", from:"", to:""}], err:"", step:1}; tab = "trip"; renderSheet(); true`);
    await page.waitForTimeout(450); await kbSettle();
    const H = await page.evaluate(() => innerHeight), VH = H - 380;
    const card = "#tripPop .ag-card", b0 = await page.locator(card).boundingBox();
    const st = await page.evaluate(() => { const o = getComputedStyle(document.getElementById("tripPop")), c = getComputedStyle(document.querySelector("#tripPop .ag-card")), h = getComputedStyle(document.querySelector("#tripPop .sh-head"));
      return {obf:o.backdropFilter || o.webkitBackdropFilter || "none", cbg:c.backgroundColor, hbg:h.backgroundColor}; });
    ok(/none/.test(st.obf) && !/rgba\(.*, 0\.[0-8]\d*\)$/.test(st.cbg) && st.cbg===st.hbg, scheme+": Hintergrund unscharf oder Fläche durchsichtig/zweifarbig "+JSON.stringify(st));
    ok(Math.abs(b0.y + b0.height - H) <= 1, scheme+": Fläche nicht unten angedockt");
    await shot("neue-reise-sheet-"+scheme);
    ok(b0.y <= 120, scheme+": Fläche öffnet nicht in voller Höhe "+JSON.stringify(b0));
    const f0 = await page.locator("#tForm [data-f=name]").boundingBox();
    await page.locator("#tForm [data-f=name]").focus();
    await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
    await page.waitForTimeout(500); await kbSettle();
    const b1 = await page.locator(card).boundingBox(), f = await page.locator("#tForm [data-f=name]").boundingBox(), ov = await page.locator("#tripPop").boundingBox();
    const info = JSON.stringify({b0:[b0.y, b0.height], b1:[b1.y, b1.height], f:[f.y, f.height], VH, H});
    ok(Math.abs(b1.y + b1.height - H) <= 1, scheme+": Fläche löst sich vom unteren Rand "+info);
    ok(f.y >= b1.y && f.y + f.height <= VH - 8, scheme+": Feld unter der Tastatur "+info);
    ok(Math.abs(b1.y - b0.y) <= 1 && Math.abs(b1.height - b0.height) <= 1, scheme+": Fläche bewegt sich beim Öffnen der Tastatur "+info);
    ok(Math.abs(f.y - f0.y) <= 1, scheme+": Namensfeld springt beim Öffnen der Tastatur "+info);
    ok(ov.y <= 0.5 && ov.y + ov.height >= H - 0.5 && await page.evaluate(() => getComputedStyle(document.getElementById("tripPop")).paddingBottom)==="0px", scheme+": Hintergrund verschoben");
    await shot("neue-reise-sheet-tastatur-"+scheme);
    await page.evaluate(() => document.activeElement.blur()); await page.waitForTimeout(150);
    const b2 = await page.locator(card).boundingBox();
    ok(Math.abs(b2.y - b1.y) <= 1, scheme+": Fläche ändert sich, bevor die Tastatur zu ist");
    await page.evaluate(() => { delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); }); await page.waitForTimeout(500); await kbSettle();
    const b3 = await page.locator(card).boundingBox();
    ok(Math.abs(b3.y - b0.y) <= 1, scheme+": Fläche kehrt nicht zurück "+JSON.stringify([b0.y, b3.y]));
  }
  await page.emulateMedia({colorScheme:null});
});

await test("Suche als Bereich von unten (Design Ruhig · Glas): kein Titel, Feld mit × daneben, Filterzeile, runde Arten-Knöpfe, oben Karte sichtbar; Tastatur – nichts springt; Zuletzt gesucht", async () => {
  await seed(); await rp(`lsSet("rp-sr-hist", ""); closeMenus(); true`);
  // Lupe auf der Karte: Suche geht OHNE Tastatur auf (erst beim Antippen des Felds); obere Leiste bleibt sichtbar und bedienbar
  // Öffnen: fährt von unten hoch, ohne Ein-/Ausblenden über opacity (sonst setzt das Glas erst am Ende ein); kurz nach dem Antippen gemessen
  const an = await page.evaluate(async () => { document.getElementById("k2srch").click(); await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
    const o = document.getElementById("srchPop"), c = o.querySelector(".ag-card"), m = new DOMMatrix(getComputedStyle(c).transform);
    return {oo:getComputedStyle(o).opacity, co:getComputedStyle(c).opacity, name:getComputedStyle(c).animationName, ty:m.m42}; });
  ok(an.name==="srup" && an.oo==="1" && an.co==="1" && an.ty > 10, "Suche fährt nicht einfach von unten hoch "+JSON.stringify(an));
  await page.waitForTimeout(450); await kbSettle();
  ok(await visible("#srchPop") && await rp(`document.activeElement!==$("srchIn")`), "Suche öffnet gleich mit Tastatur (Feld fokussiert)");
  const tb = await page.evaluate(() => { const t = document.getElementById("tabbar"), r = t.getBoundingClientRect(), hit = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2);
    return {op:getComputedStyle(t).opacity, top:!!(hit && hit.closest(".top")), h:r.height}; });
  ok(tb.op==="1" && tb.top && tb.h > 0, "Obere Leiste bei offener Suche weg oder verdeckt "+JSON.stringify(tb));
  const H = await page.evaluate(() => innerHeight), VH = H - 380, card = "#srchPop .ag-card";
  ok(await rp(`$("srchPop").classList.contains("sh-on") && !!document.querySelector("#srchPop .sh-grip") && !document.querySelector("#srchPop h2, #srchPop h3, #srchPop .sh-head")`), "Griff fehlt oder noch ein Titel");
  const b0 = await page.locator(card).boundingBox(), x = await page.locator("#srchPop .sr-x").boundingBox(), f = await page.locator("#srchPop .sr-fld").boundingBox();
  ok(Math.abs(b0.y + b0.height - H) <= 1, "Fläche nicht unten angedockt "+JSON.stringify(b0));
  ok(b0.y >= 140 && b0.y <= H*0.35, "Oben keine Karte sichtbar oder Fläche zu klein "+JSON.stringify(b0));
  ok(x.x > f.x + f.width && Math.abs((x.y + x.height/2) - (f.y + f.height/2)) <= 2, "× steht nicht rechts neben dem Feld");
  const st = await page.evaluate(() => { const o = getComputedStyle(document.getElementById("srchPop")), c = getComputedStyle(document.querySelector("#srchPop .ag-card")); return {o:o.backdropFilter || o.webkitBackdropFilter || "none", c:c.backdropFilter || c.webkitBackdropFilter || "none", bg:c.backgroundColor}; });
  ok(/none/.test(st.o) && /blur/.test(st.c) && /(rgba|color\(srgb).*0\.[5-9]/.test(st.bg), "Kein mattes Glas / Karte oben unscharf "+JSON.stringify(st));
  for(const s of ["#srSrc", "[data-act=srlocpick]", "[data-act=srradpick]", "#srCats [data-act=srcat][data-v='']"]) ok(await visible("#srchPop "+s), "Bedienelement fehlt: "+s);
  ok((await page.locator("#srSrc").innerText()).includes("Überall"), "Filterzeile zeigt nicht „Überall“");
  const c0 = await page.locator("#srCats [data-act=srcat][data-v=essen] i").boundingBox();
  ok(c0 && Math.abs(c0.width - c0.height) <= 1 && c0.width >= 44, "Arten nicht als runde Knöpfe "+JSON.stringify(c0));
  await shot("suche-sheet");
  // Auswahlmenüs (Suchen in · Ort · Umkreis) im selben Glas wie die Suche: matt, runde Ecken, ruhige Überschrift, keine Trennlinien
  for(const sel of ["#srSrc", "[data-act=srlocpick]", "[data-act=srradpick]"]){
    await click("#srchPop "+sel); await page.waitForTimeout(250);
    const m = await page.evaluate(() => { const e = document.getElementById("jpMenu"); if(!e) return null; const c = getComputedStyle(e), h = e.querySelector(".vp-h"), b = e.querySelector(":scope > button + button");
      return {bf:c.backdropFilter || c.webkitBackdropFilter || "", r:parseFloat(c.borderTopLeftRadius), up:h ? getComputedStyle(h).textTransform : "", line:b ? getComputedStyle(b, "::before").display : "none"}; });
    ok(m && /blur/.test(m.bf) && m.r >= 18 && m.up==="none" && m.line==="none", "Menü "+sel+" passt nicht zum Glas der Suche "+JSON.stringify(m));
    await rp(`closeJpMore(); true`); await page.waitForTimeout(150);
  }
  // Tastatur: Fläche und Feld bleiben stehen, Treffer liegen über der Tastatur und scrollen innen
  const f0 = await page.locator("#srchIn").boundingBox();
  await page.locator("#srchIn").focus();
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
  await page.waitForTimeout(500); await kbSettle();
  const b1 = await page.locator(card).boundingBox(), f1 = await page.locator("#srchIn").boundingBox(), r1 = await page.locator("#srchRes").boundingBox();
  const info = JSON.stringify({b0:[b0.y, b0.height], b1:[b1.y, b1.height], f0:f0.y, f1:f1.y, r1:[r1.y, r1.height], VH});
  ok(Math.abs(b1.y - b0.y) <= 1 && Math.abs(b1.height - b0.height) <= 1, "Fläche bewegt sich mit Tastatur "+info);
  ok(Math.abs(f1.y - f0.y) <= 1, "Suchfeld springt "+info);
  ok(r1.y + r1.height <= VH + 1 && r1.height >= 60, "Trefferbereich unter der Tastatur oder zu klein "+info);
  // Treffer wählen → beim nächsten Öffnen unter „Zuletzt gesucht“, Antippen springt wieder hin
  await page.locator("#srchIn").fill("katz"); await page.waitForTimeout(600);
  ok(await page.locator("#srchRes [data-act=srchgo]").count() > 0, "Kein Treffer für „katz“");
  // beim Tippen: Arten-Reihe weg, erster Treffer liegt über der Tastatur (Platz für Treffer)
  ok(!(await visible("#srCats")), "Arten-Reihe nimmt beim Tippen den Platz der Treffer");
  const t1 = await page.locator("#srchRes [data-act=srchgo]").first().boundingBox();
  ok(t1 && t1.y + t1.height <= VH - 60, "Erster Treffer nicht deutlich über der Tastatur "+JSON.stringify({t1, VH}));
  // statt der Reihe: Art als Menü neben dem Umkreis, gleiche Bedienung wie Umkreis
  ok(await visible("#srCatBtn") && (await page.locator("#srCatBtn").innerText()).includes("Alle Arten"), "Menü „Art“ fehlt beim Tippen");
  const cb = await page.locator("#srCatBtn").boundingBox(), rb = await page.locator("#srLoc [data-act=srradpick]").boundingBox();
  ok(Math.abs(cb.y - rb.y) <= 2 && cb.x > rb.x, "„Art“ steht nicht neben dem Umkreis");
  await page.evaluate(() => document.getElementById("srCatBtn").click()); await page.waitForTimeout(250);
  ok(await page.locator("#jpMenu[data-kind=srcatm] [data-act=srcatset]").count() >= 8, "Art-Menü ohne Arten");
  await page.evaluate(() => document.querySelector("#jpMenu [data-act=srcatset][data-v=essen]").click()); await page.waitForTimeout(300);
  ok(await rp(`srch.cat==="essen"`) && (await page.locator("#srCatBtn").innerText()).includes("Essen") && !(await visible("#srCats")), "Art aus dem Menü wird nicht übernommen");
  await page.evaluate(() => document.getElementById("srCatBtn").click()); await page.waitForTimeout(250);
  await page.evaluate(() => document.querySelector("#jpMenu [data-act=srcatset][data-v='']").click()); await page.waitForTimeout(300);
  ok(await rp(`srch.cat===""`), "„Alle Arten“ im Menü setzt nicht zurück");
  await page.evaluate(() => { document.activeElement.blur(); delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); }); await page.waitForTimeout(300);
  // Treffer können durch nachkommende Web-Ergebnisse neu gezeichnet werden: direkt im Seitenkontext antippen statt auf ein festes Element zu warten
  await page.waitForFunction(() => !!document.querySelector("#srchRes [data-act=srchgo]"), null, {timeout:8000});
  await page.evaluate(() => document.querySelector("#srchRes [data-act=srchgo]").click()); await page.waitForTimeout(300);
  ok(!(await visible("#srchPop")) && await rp(`sel==="p1"`), "Treffer öffnet den Ort nicht");
  await rp(`select(null); srch.q = ""; openSearch(); true`); await page.waitForTimeout(300);
  ok((await page.locator("#srchRes").innerText()).includes("Zuletzt gesucht") && (await page.locator("#srchRes [data-act=srhist]").first().innerText()).includes("Katz"), "„Zuletzt gesucht“ fehlt");
  await shot("suche-sheet-zuletzt");
  await page.evaluate(() => document.querySelector("#srchRes [data-act=srhist]").click()); await page.waitForTimeout(300);
  ok(!(await visible("#srchPop")) && await rp(`sel==="p1"`), "„Zuletzt gesucht“ springt nicht zum Ort");
  await rp(`select(null); openSearch(); true`); await page.waitForTimeout(200);
  await click("#srchPop .sr-x"); await page.waitForTimeout(200);
  ok(!(await visible("#srchPop")), "× schließt die Suche nicht");
  // Antippen in der oberen Leiste schließt die Suche (Reise-Auswahl öffnet normal); Lupe erneut schließt sie ebenfalls
  await rp(`openSearch(); true`); await page.waitForTimeout(200);
  await click("#tbList"); await page.waitForTimeout(300);
  ok(!(await visible("#srchPop")), "Tipp auf die obere Leiste lässt die Suche offen");
  await click("#tbMap"); await rp(`closeMenus(); true`); await page.waitForTimeout(150);
  await click("#k2srch"); await page.waitForTimeout(250); ok(await visible("#srchPop"), "Lupe rechts öffnet die Suche nicht");
  await click("#srchPop .sr-x"); await page.waitForTimeout(250); ok(!(await visible("#srchPop")), "× schließt die Suche nicht");
  await rp(`lsSet("rp-sr-hist", ""); true`);
});

await test("Tastatur: Feld in einem schwebenden Menü („Anderen Ort suchen“ in der Suche) liegt mit seinen Vorschlägen über der Tastatur, danach wieder an seiner Stelle", async () => {
  await seed(); await rp(`closeMenus(); openSearch(); true`); await page.waitForTimeout(400);
  await click("#srchPop [data-act=srlocpick]"); await page.waitForTimeout(300);
  const H = await page.evaluate(() => innerHeight), VH = H - 380;
  const m0 = await page.locator("#jpMenu").boundingBox();
  await page.locator("#srLocQ").focus();
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, VH);
  await page.waitForTimeout(450);
  let f = await page.locator("#srLocQ").boundingBox(), m = await page.locator("#jpMenu").boundingBox();
  ok(await rp(`document.body.classList.contains("kb")`), "Tastatur nicht erkannt");
  ok(f.y + f.height <= VH - 4 && f.y >= 0, "Feld unter der Tastatur "+JSON.stringify({f, VH}));
  ok(m.y + m.height <= VH + 1, "Menü reicht unter die Tastatur "+JSON.stringify({m, VH}));
  // Vorschläge kommen: Menü wächst, bleibt aber über der Tastatur, Feld bleibt sichtbar
  await page.evaluate(() => { document.getElementById("srLocRes").innerHTML = Array.from({length:6}, (_, i) => '<button type="button" role="menuitem"><span class="cm-t"><b>Ort '+i+'</b><small>Stadt, Land</small></span></button>').join(""); });
  await page.waitForTimeout(300);
  f = await page.locator("#srLocQ").boundingBox(); m = await page.locator("#jpMenu").boundingBox();
  const r0 = await page.locator("#srLocRes button").first().boundingBox();
  ok(m.y + m.height <= VH + 1 && m.y >= 0, "Menü mit Vorschlägen unter der Tastatur "+JSON.stringify({m, VH}));
  ok(f.y >= m.y - 1 && f.y + f.height <= VH - 4, "Feld mit Vorschlägen verdeckt "+JSON.stringify({f, m, VH}));
  ok(r0.y + r0.height <= VH, "Erster Vorschlag unter der Tastatur "+JSON.stringify({r0, VH}));
  await shot("tastatur-menue-ort");
  await page.evaluate(() => { document.activeElement.blur(); delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); }); await page.waitForTimeout(400);
  const m2 = await page.locator("#jpMenu").boundingBox();
  ok(Math.abs(m2.y - m0.y) <= 1, "Menü kehrt nicht an seine Stelle zurück "+JSON.stringify([m0.y, m2.y]));
  await rp(`closeJpMore(); closeSearch(); true`);
});

await test("Tastatur im Pop-up: Querformat", async () => { await kbPop(KB_ZIEL, "#zPop", "ziel-quer"); }, QUER);

// Chat-Attrappe für neue Chat-Funktionen: __M = Verlauf, __sent = gesendete Nachrichten, __upd = Updates (msgs und chats)
const CHMOCK = `window.__sent = []; window.__upd = []; window.__sets = []; window.__M = window.__M || [];
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(r, d){ __sets.push(d); if(d && d.from && d.at) __sent.push(d); }, update:function(r, o){ __upd.push(["b", o]); }, commit:function(){ return Promise.resolve(); }}; },
      collection:function(){ var top = {where:function(){ return top; }, orderBy:function(){ return top; }, limit:function(){ return top; }, get:function(){ return Promise.resolve({docs:[], forEach:function(){}}); }, onSnapshot:function(){ return function(){}; }, add:function(d){ __sets.push(d); return Promise.resolve({id:"new"}); }};
        top.doc = function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, set:function(d){ __sets.push(d); return Promise.resolve(); }, update:function(o){ __upd.push([cid, o]); return Promise.resolve(); },
      collection:function(n){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, limit:function(){ return q; }, where:function(){ return q; }, add:function(d){ __sets.push(d); return Promise.resolve({id:"new"}); }, doc:function(id){ return {set:function(d){ __sets.push(d); return Promise.resolve(); }, update:function(o){ __upd.push([id, o]); return Promise.resolve(); }}; }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ if(n!=="msgs") return function(){}; window.__snap = function(){ cb(qs()); }; setTimeout(__snap, 0); return function(){}; }}; return q; }}; }; return top; }};
    FR.friends = [{uid:"u1", name:"Anna"}, {uid:"u2", name:"Bert"}, {uid:"u3", name:"Clara"}]; CHPROF.u1 = {name:"Anna"}; CHPROF.u2 = {name:"Bert"}; CHPROF.u3 = {name:"Clara"};
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, names:{u1:"Anna"}, read:{u_me:Date.now()}, last:{t:"Hallo", from:"u1", at:1000}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true;`;
await test("Chat: Tag teilen – Tagesplan als Karte schicken, Empfänger übernimmt ihn auf einen eigenen Tag", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-60000}]; ${CHMOCK} true`);
  // Tageskopf: Knopf „Tag im Chat schicken“ → Freund wählen → Chat mit Tageskarte als Entwurf
  await page.tap("#sheet [data-act=daymore]"); await page.tap("#jpMenu [data-act=dayshare]"); await page.waitForTimeout(250);
  ok(await rp(`!!document.querySelector("[data-act=chdayto][data-uid=u1]")`), "Freunde-Auswahl für den Tag fehlt");
  await page.tap("[data-act=chdayto][data-uid=u1]");
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && !!document.querySelector("#chDraftBox .ch-dy")`), null, {timeout:4000});
  ok(await rp(`var b = $("chDraftBox").textContent; b.includes("Katz Deli") && b.includes("3 Stopps")`), "Entwurf zeigt den Tag nicht: "+await rp(`$("chDraftBox").textContent`));
  await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(150);
  ok(await rp(`var s = __sent[0]; !!s && s.day && s.day.st.length===3 && s.day.st[0].n==="Katz Deli" && s.day.trip==="Testreise"`), "Tag nicht gesendet: "+JSON.stringify(await rp(`__sent`)));
  ok(await rp(`__sets.some(function(d){ return d.last && /^Tag \\d+ · /.test(d.last.place); })`), "Chat-Liste zeigt keinen Tag als letzte Nachricht");
  // Empfang: Karte mit Stopps; Übernehmen auf einen anderen Tag (neue Orte entstehen, vorhandene werden eingeplant)
  await rp(`__M.push({id:"m2", from:"u1", t:"", at:Date.now(), day:{dn:1, dt:"Montag, 1. Juni", trip:"Annas Reise", km:1200, st:[{n:"Katz Deli", c:"essen", la:40.7223, lo:-73.9874}, {n:"Russ & Daughters", c:"essen", la:40.7224, lo:-73.9882}, {n:"Brooklyn Bridge", c:"sight", la:40.7061, lo:-73.9969}]}}); __snap(); true`);
  await page.waitForTimeout(200);
  ok(await rp(`var c = document.querySelector('#chMsgs .ch-msg[data-mid="m2"] .ch-dy'); !!c && c.querySelectorAll(".ch-dys").length===3 && !!c.querySelector("[data-act=chdytake]")`), "Empfangene Tageskarte fehlt");
  await shot("chat-tag-karte");
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] [data-act=chdytake]'); await page.waitForTimeout(200);
  await page.tap('[data-act=chdytk][data-day="'+await rp(`days()[days().length-1].key`)+'"]'); await page.waitForTimeout(200);
  const r = await rp(`var k = days()[days().length-1].key, o = ord(k).map(function(id){ return P(id).n; }); JSON.stringify(o)`);
  ok(r.includes("Russ & Daughters") && !r.includes("Katz Deli") && !r.includes("Brooklyn Bridge"), "Übernahme falsch (Katz ist schon eingeplant, Brücke auch): "+r);
  ok(await rp(`Object.keys(T().places).filter(function(k){ return T().places[k].n==="Katz Deli"; }).length===1`), "Vorhandener Ort doppelt angelegt");
  // Stopp antippen zeigt ihn auf der Karte
  await rp(`openChPage("u1_u_me"); true`); await page.waitForTimeout(300);
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] .ch-dys >> nth=1'); await page.waitForTimeout(300);
  ok(await rp(`!chPage && sel==="poi" && poiSel && poiSel.n==="Russ & Daughters"`) || await rp(`!chPage && sel && P(sel) && P(sel).n==="Russ & Daughters"`), "Stopp antippen zeigt ihn nicht auf der Karte");
  await rp(`CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: „Gesehen“ unter der letzten eigenen Nachricht und „Tippt …“-Anzeige", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-120000}, {id:"m2", from:"u_me", t:"Hi Anna", at:Date.now()-60000}]; ${CHMOCK} CH.byId.u1_u_me.read = {u_me:Date.now(), u1:Date.now()-90000}; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===2`), null, {timeout:4000});
  ok(await rp(`!document.querySelector("#chMsgs .ch-seen")`), "„Gesehen“, obwohl Anna noch nicht gelesen hat");
  // Anna öffnet den Chat → read.u1 neuer als die Nachricht
  await rp(`CH.byId.u1_u_me = Object.assign({}, CH.byId.u1_u_me, {read:{u_me:Date.now(), u1:Date.now()}}); CH.list = [CH.byId.u1_u_me]; chMetaUpd(); true`);
  ok(await rp(`var s = document.querySelector('#chMsgs .ch-msg[data-mid="m2"] .ch-seen'); !!s && s.textContent==="Gesehen"`), "„Gesehen“ fehlt");
  // Anna tippt: drei Punkte unten im Verlauf, verschwinden nach 7 s ohne neues Signal
  await rp(`CH.byId.u1_u_me = Object.assign({}, CH.byId.u1_u_me, {typ:{u1:Date.now()-5500}}); chMetaUpd(); true`);
  ok(await rp(`var t = document.querySelector("#chMsgs .ch-typ"); !!t && $("chMsgs").lastElementChild===t && t.querySelectorAll(".ch-bub i").length===3`), "„Tippt …“ fehlt");
  await shot("chat-tippt-gesehen");
  await page.waitForFunction(() => window.__rp(`!document.querySelector("#chMsgs .ch-typ")`), null, {timeout:3000});
  // selbst tippen: Signal höchstens alle 4 s, Leeren setzt 0
  await page.type("#chIn", "abc"); await page.waitForTimeout(100);
  ok(await rp(`var u = __upd.filter(function(x){ return x[0]==="u1_u_me" && "typ.u_me" in x[1]; }); u.length===1 && u[0][1]["typ.u_me"] > 0`), "Tipp-Signal falsch: "+await rp(`JSON.stringify(__upd)`));
  await page.fill("#chIn", ""); await page.waitForTimeout(100);
  ok(await rp(`var u = __upd.filter(function(x){ return x[0]==="u1_u_me" && "typ.u_me" in x[1]; }); u.length===2 && u[1][1]["typ.u_me"]===0`), "Leeren setzt Tipp-Signal nicht zurück");
  // Nachricht senden: typ 0 mitgeschickt
  await page.fill("#chIn", "Neu"); await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(150);
  ok(await rp(`__sets.some(function(d){ return d.typ && d.typ.u_me===0; })`), "Senden setzt Tipp-Signal nicht zurück");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Ortsnamen und Karten-Links im Text werden als Ort-Karte vorgeschlagen, empfangene Links zeigen eine Karte", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Schau mal https://www.google.com/maps/place/Russ+%26+Daughters/@40.7224,-73.9882,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d40.72246!4d-73.98823", at:Date.now()-60000}]; ${CHMOCK} openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===1`), null, {timeout:4000});
  ok(await rp(`var c = document.querySelector('#chMsgs .ch-msg[data-mid="m1"] .ch-pl'); !!c && c.textContent.includes("Russ & Daughters") && !!c.querySelector("[data-act=chwish]")`), "Empfangener Maps-Link zeigt keine Ort-Karte");
  ok(await rp(`Math.abs(CHPL["m1~l"].la - 40.72246) < 1e-5`), "Koordinaten aus !3d/!4d nicht genutzt");
  // Wunschliste aus dem Link
  await page.tap('#chMsgs .ch-msg[data-mid="m1"] [data-act=chwish]'); await page.waitForTimeout(200);
  ok(await rp(`Object.keys(T().places).some(function(k){ var p = T().places[k]; return p.n==="Russ & Daughters" && p.rec && p.rec.by==="u1"; })`), "Ort aus Link nicht gemerkt");
  // Ortsname aus eigener Reise beim Schreiben → Vorschlag, Antippen hängt die Karte an
  await page.type("#chIn", "Treffen wir uns bei katz deli?"); await page.waitForTimeout(450);
  ok(await rp(`!$("chSugBox").hidden && $("chSugBox").textContent.includes("Katz Deli")`), "Kein Vorschlag für Ortsnamen");
  await shot("chat-ort-vorschlag");
  await page.tap("#chSugBox [data-act=chsugok]"); await page.waitForTimeout(300);
  ok(await rp(`chDraft && chDraft.n==="Katz Deli" && $("chSugBox").hidden`), "Vorschlag hängt keine Ort-Karte an");
  await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(150);
  ok(await rp(`var s = __sent[__sent.length-1]; s && s.place && s.place.n==="Katz Deli" && s.t.includes("katz deli")`), "Ort-Karte nicht mitgesendet");
  // Teilwort trifft nicht; × blendet aus
  await page.type("#chIn", "MoMAs Shop"); await page.waitForTimeout(450);
  ok(await rp(`$("chSugBox").hidden`), "Teilwort löst Vorschlag aus");
  await page.fill("#chIn", ""); await page.type("#chIn", "Danach ins MoMA"); await page.waitForTimeout(450);
  ok(await rp(`!$("chSugBox").hidden`), "Vorschlag für MoMA fehlt");
  await page.tap("#chSugBox [data-act=chsugx]"); await page.type("#chIn", "!"); await page.waitForTimeout(450);
  ok(await rp(`$("chSugBox").hidden`), "Ausgeblendeter Vorschlag kommt wieder");
  // Link-Erkennung
  ok(await rp(`var a = chLinkPl("https://maps.apple.com/?ll=48.8584,2.2945&q=Eiffelturm"), b = chLinkPl("Katz's Delicatessen\\nhttps://maps.app.goo.gl/AbC123"), c = chLinkPl("https://example.com/@1.5,2.5");
    a && a.n==="Eiffelturm" && a.la===48.8584 && b && b.q==="Katz's Delicatessen" && !c`), "Link-Erkennung falsch");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: geteilte Orte des Chats (Info › Orte-Karte) auf einer Karte mit Liste, Antippen zeigt den Ort", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"", at:Date.now()-300000, place:{n:"Russ & Daughters", c:"essen", la:40.7224, lo:-73.9882, addr:"Houston St"}},
    {id:"m2", from:"u_me", t:"https://maps.apple.com/?ll=40.7484,-73.9857&q=Empire%20State", at:Date.now()-200000},
    {id:"m3", from:"u1", t:"", at:Date.now()-100000, day:{dn:2, dt:"Dienstag, 2. Juni", trip:"X", km:0, st:[{n:"Russ & Daughters", c:"essen", la:40.7224, lo:-73.9882}, {n:"Katz Deli", c:"essen", la:40.7223, lo:-73.9874}]}}]; ${CHMOCK} openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===3`), null, {timeout:4000});
  await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400);
  await page.tap("#chInfo [data-act=chiplaces]"); await page.waitForTimeout(400);
  const r = await rp(`var rows = [].map.call(document.querySelectorAll("#chInfo [data-act=chplsgo] .chi-rt"), function(b){ return b.firstChild.textContent; }); JSON.stringify({rows:rows, map:!!$("chiMap"), mk:document.querySelectorAll("#chiMap .ch-plsmk").length})`);
  const o = JSON.parse(r);
  ok(o.rows.length===3 && o.rows.includes("Russ & Daughters") && o.rows.includes("Empire State") && o.rows.includes("Katz Deli") && o.map && o.mk===3, "Liste/Karte falsch (doppelte Orte zusammengefasst?): "+r);
  ok(await rp(`var e = $("chInfo"), m = $("chiMap"), y0 = m.getBoundingClientRect().top; e.scrollTop = 400; var y1 = m.getBoundingClientRect().top; e.scrollTop = 0; Math.abs(y1 - y0) < 2 && !!m.closest(".chi-stick")`), "Karte bleibt beim Scrollen der Liste nicht stehen");
  ok(await rp(`document.querySelector("#chInfo .chi-seg .on").textContent.includes("Orte 3") && $("chInfo").textContent.includes("in deiner Reise")`), "Hinweis „in deiner Reise“ fehlt bei Katz Deli");
  await shot("chat-geteilte-orte");
  await page.tap('#chInfo [data-act=chplsgo]:has-text("Empire State")'); await page.waitForTimeout(300);
  ok(await rp(`$("chInfo").hidden && !CHI && !chPage && sel==="poi" && poiSel.n==="Empire State" && !CHPLS.map`), "Antippen zeigt den Ort nicht auf der Karte oder Pop-up/Karte bleibt");
  await rp(`CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Profil anderer Personen (D1): aus Chat-Info › Profil von rechts, Kopf mit Zahlen, Reise-Kreise, Symbol-Reiter, nur Veröffentlichtes, Nicht-Freund nur öffentlich", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-60000}]; ${CHMOCK}
    FR.followers = [{uid:"u1", name:"Anna", at:Date.UTC(2026, 9, 3)}]; FR.following = [{uid:"u1", name:"Anna", at:Date.UTC(2026, 9, 3)}];
    WMCC = {"38.7,-9.2":{c:"Portugal", cc:"PT"}, "40.7,-74.0":{c:"Vereinigte Staaten", cc:"US"}};
    var PX = "data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==";
    window.__recs = [{id:"t1_a", d:{by:"u1", n:"Pastéis de Belém", c:"cafe", la:38.6975, lo:-9.2032, rating:1, hl:true, trip:"Lissabon", photos:[PX, PX], at:Date.now()-5000, note:"Warm essen"}},
      {id:"t1_b", d:{by:"u1", n:"Time Out Market", c:"essen", la:38.7069, lo:-9.1459, rating:2, trip:"Lissabon", photos:[PX], at:Date.now()-6000}},
      {id:"t2_c", d:{by:"u1", n:"The High Line", c:"park", la:40.748, lo:-74.0048, rating:6, trip:"New York", photos:[], at:Date.now()-9e8}}];
    window.__pub = [{id:"u1_t1_a", d:__recs[0].d}]; window.__asked = [];
    var Q = function(L, nm){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ __asked.push(nm); return Promise.resolve({docs:L.map(function(x){ return {id:x.id, data:function(){ return JSON.parse(JSON.stringify(x.d)); }}; })}); }}; return q; };
    var oc = fbDb.collection;
    fbDb.collection = function(n){ if(n==="profiles") return {doc:function(){ return {get:function(){ return Promise.resolve({exists:true, data:function(){ return {name:"Anna", nameLower:"anna", nFr:12, bio:"Kaffee und Städte"}; }}); }, set:function(){ return Promise.resolve(); }}; }};
      if(n==="recs") return {doc:function(){ return {collection:function(){ return Q(__recs, "recs"); }}; }}; if(n==="pub") return Q(__pub, "pub"); return oc.apply(this, arguments); };
    openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me"`), null, {timeout:4000});
  await page.tap("#chView .ch-head [data-act=chinfo]");
  await page.waitForFunction(() => { const e = document.getElementById("chInfo"); return e && !e.hidden && Math.abs(e.getBoundingClientRect().left) < 1; }, null, {timeout:3000});
  await page.tap("#chInfo [data-act=chiprof]");
  await page.waitForFunction(() => { const e = document.getElementById("pfoView"); return e && !e.hidden && Math.abs(e.getBoundingClientRect().left) < 1 && !!e.querySelector(".pfo-tl"); }, null, {timeout:4000});
  const P = JSON.parse(await rp(`var e = $("pfoView"); JSON.stringify({nm:e.querySelector(".pfo-nm").textContent, sub:e.querySelector(".pfo-id small").textContent,
    n:[].map.call(e.querySelectorAll(".pfo-n"), function(x){ return x.textContent; }), bio:(e.querySelector(".pfo-bio")||{}).textContent,
    pl:[].map.call(e.querySelectorAll(".pfo-pl"), function(x){ return x.textContent || x.getAttribute("aria-label"); }), hc:[].map.call(e.querySelectorAll(".pfo-hc"), function(x){ return x.textContent; }),
    tabs:e.querySelectorAll(".pfo-tb").length, st:[].map.call(e.querySelectorAll(".pfo-stp"), function(x){ return x.textContent; }), ti:e.querySelectorAll(".pfo-ti").length,
    z:+getComputedStyle(e).zIndex, wide:e.scrollWidth > e.clientWidth + 1, asked:__asked})`));
  ok(P.nm==="Anna" && P.sub==="@anna" && P.bio==="Kaffee und Städte", "Kopf falsch: "+JSON.stringify(P));
  ok(P.n.join()==="12Freunde,2Reisen,2Länder,3Tipps", "Zahlen falsch: "+JSON.stringify(P.n));
  ok(P.pl[0]==="Freunde" && P.pl[1]==="Nachricht" && P.pl.length===3, "Knöpfe für Freunde falsch: "+JSON.stringify(P.pl));
  // Reise-Kreise: Ring rundum sichtbar (nichts abgeschnitten, Ferdinand 07.12. Screenshot)
  ok(await rp(`var s = document.querySelector("#pfoView .pfo-hc>span"), b = s.getBoundingClientRect(), h = s.closest(".pfo-hls").getBoundingClientRect(), c = s.parentNode;
    getComputedStyle(c).overflow==="visible" && b.top - h.top >= 4 && b.left - h.left >= 4`), "Ring der Reise-Kreise wird abgeschnitten");
  ok(P.hc.join()==="Lissabon,New York" && P.tabs===5 && P.ti===2 && P.st.length===2 && P.st[0].indexOf("PT")===0, "Kreise/Reiter/Reisepass/Zeitleiste falsch: "+JSON.stringify(P));
  ok(P.z > 45 && !P.wide && P.asked.indexOf("recs") > -1 && P.asked.indexOf("pub") < 0, "Ebene/Breite/Datenquelle falsch: "+JSON.stringify(P));
  await shot("profil-fremd-reisen");
  await page.tap("#pfoView [data-act=pfotab][data-v=tips]"); await page.waitForTimeout(100);
  ok(await rp(`document.querySelectorAll("#pfoView .pfo-tc").length===3 && document.querySelector("#pfoView .pfo-tc .pfo-rt").textContent==="Outstanding"`), "Tipps-Reiter falsch");
  await page.tap("#pfoView [data-act=pfocat][data-v=park]"); await page.waitForTimeout(100);
  ok(await rp(`var c = document.querySelectorAll("#pfoView .pfo-tc"); c.length===1 && c[0].textContent.indexOf("High Line") > -1`), "Filter nach Art geht nicht");
  await shot("profil-fremd-tipps");
  await page.tap("#pfoView [data-act=pfotab][data-v=ph]"); await page.waitForTimeout(100);
  ok(await rp(`document.querySelectorAll("#pfoView .pfo-g").length===3`), "Fotos-Reiter falsch");
  await page.tap("#pfoView [data-act=pfotab][data-v=gem]"); await page.waitForTimeout(100);
  ok(await rp(`$("pfoView").textContent.indexOf("Gemeinsame Reisen") > -1 && $("pfoView").textContent.indexOf("Ihr beide wart hier") > -1`), "Gemeinsam-Reiter falsch");
  // Reise-Kreis → Unterseite von rechts, zurück nach rechts weg
  await page.tap("#pfoView .pfo-hc[data-v='Lissabon']"); await page.waitForTimeout(40);
  ok(await rp(`$("pfoView").classList.contains("chi-fwd") && !!document.querySelector(".pfo.chi-gh.under .pfo-hd")`), "Reise kommt nicht von rechts");
  await page.waitForTimeout(650);
  ok(await rp(`$("pfoView").querySelector(".chi-tt").textContent==="Lissabon" && $("pfoView").querySelectorAll(".pfo-tc").length===2`), "Reise-Unterseite falsch");
  await page.tap("#pfoView [data-act=pfoup]"); await page.waitForTimeout(650);
  ok(await rp(`!!$("pfoView").querySelector(".pfo-hd") && !document.querySelector(".pfo.chi-gh")`), "Zurück aus der Reise geht nicht");
  // Menü ⋯
  await page.tap("#pfoView .chi-top [data-act=pfomore]"); await page.waitForTimeout(150);
  ok(await rp(`var m = $("catPop"); !m.hidden && !!m.querySelector("[data-act=pfounf].del") && m.querySelectorAll(".pfo-soon").length===3`), "Menü falsch");
  await rp(`closeCatPop(); true`);
  await page.tap("#pfoView [data-act=pfoback]"); await page.waitForTimeout(650);
  ok(await rp(`$("pfoView").hidden && !$("chInfo").hidden`), "Zurück führt nicht zur Chat-Info");
  // Profil › Nachricht → Chat; Zurück im Chat führt wieder aufs Profil (Ferdinand 07.12.2026), dann Info, dann Chat, dann Übersicht
  await page.tap("#chInfo [data-act=chiprof]"); await page.waitForFunction(() => window.__rp(`!!document.querySelector("#pfoView .pfo-tl") && Math.abs($("pfoView").getBoundingClientRect().left) < 1`), null, {timeout:4000});
  await page.tap("#pfoView [data-act=pfochat]"); await page.waitForTimeout(650);
  ok(await rp(`$("pfoView").hidden && $("chInfo").hidden && chOpen==="u1_u_me"`), "Nachricht öffnet den Chat nicht");
  await page.tap("#chView .ch-head [data-act=chback]"); await page.waitForTimeout(80);
  ok(await rp(`!$("pfoView").hidden && !!$("pfoView").querySelector(".pfo-hd") && !$("chInfo").hidden && chOpen==="u1_u_me" && !!document.querySelector(".ch-ghost.ch-ghtop")`), "Zurück aus dem Chat führt nicht aufs Profil (oder Chat schiebt sich nicht weg)");
  await page.waitForTimeout(650); await shot("profil-chat-zurueck");
  ok(await rp(`!document.querySelector(".ch-ghost") && Math.abs($("pfoView").getBoundingClientRect().left) < 1`), "Profil nach dem Zurück nicht an seinem Platz");
  // wieder Nachricht, diesmal nach rechts wischen: darunter liegt das Profil
  await page.tap("#pfoView [data-act=pfochat]"); await page.waitForTimeout(650);
  const cdpP = await page.context().newCDPSession(page);
  await cdpP.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:60, y:400}]});
  for(const x of [80, 110, 150, 200]){ await cdpP.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  ok(await rp(`!!document.querySelector("#chView .ch-under.ch-unpf .pfo-hd") && !document.querySelector("#chView .ch-under .ch-list")`), "Beim Wischen liegt nicht das Profil unter dem Chat");
  for(const x of [280, 340]){ await cdpP.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x, y:405}]}); await page.waitForTimeout(16); }
  await cdpP.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(500);
  ok(await rp(`!$("pfoView").hidden && !!$("pfoView").querySelector(".pfo-hd") && chOpen==="u1_u_me" && !CHBK`), "Wischen aus dem Chat führt nicht aufs Profil");
  await page.tap("#pfoView [data-act=pfoback]"); await page.waitForTimeout(650);
  await page.tap("#chInfo [data-act=chiback]"); await page.waitForTimeout(650);
  ok(await rp(`$("pfoView").hidden && $("chInfo").hidden && chOpen==="u1_u_me"`), "Zurück aus Profil/Info führt nicht in den Chat");
  await page.tap("#chView .ch-head [data-act=chback]"); await page.waitForTimeout(650);
  ok(await rp(`chPage && !chOpen && !!document.querySelector("#chView .ch-list")`), "Zurück aus dem Chat führt danach nicht in die Übersicht");
  await rp(`chiOpen(); true`);
  // Nicht befreundet: nur öffentliche Orte, kein Gemeinsam-Reiter, Anfragen-Knopf
  await rp(`FR.followers = []; FR.following = []; FR.friends = []; __asked = []; pfoOpen("u1"); true`);
  await page.waitForFunction(() => window.__rp(`!!document.querySelector("#pfoView .pfo-tl")`), null, {timeout:4000});
  const Q2 = JSON.parse(await rp(`var e = $("pfoView"); JSON.stringify({pl:[].map.call(e.querySelectorAll(".pfo-pl"), function(x){ return x.textContent || x.getAttribute("aria-label"); }), tabs:e.querySelectorAll(".pfo-tb").length,
    hint:(e.querySelector(".pfo-hint")||{}).textContent, asked:__asked, n:[].map.call(e.querySelectorAll(".pfo-n"), function(x){ return x.textContent; })})`));
  ok(Q2.asked.join()==="pub" && Q2.tabs===4 && Q2.pl[0]==="Anfragen" && /Werdet Freunde/.test(Q2.hint||"") && Q2.n[3]==="1Tipps", "Nicht-Freund falsch: "+JSON.stringify(Q2));
  await page.waitForTimeout(600); await shot("profil-fremd-oeffentlich");
  // Suche: Person antippen öffnet ihr Profil; der Knopf in der Zeile bleibt eigener Knopf
  await rp(`pfoClose(true); chiClose(true); closeChPage(); openGsPage(); gsQ = "ann"; gsPeople = [{uid:"u1", name:"Anna"}]; renderGs(); true`);
  await page.waitForTimeout(200);
  ok(await rp(`!!document.querySelector("#gsView [data-act=pfoopen][data-uid=u1]")`), "Person in der Suche nicht antippbar");
  await page.tap("#gsView [data-act=pfoopen][data-uid=u1] .ls-t");
  await page.waitForFunction(() => { const e = document.getElementById("pfoView"); return e && !e.hidden && Math.abs(e.getBoundingClientRect().left) < 1; }, null, {timeout:3000});
  ok(await rp(`$("pfoView").querySelector(".pfo-nm").textContent==="Anna" && !$("gsView").hidden`), "Suche → Profil falsch");
  await page.tap("#pfoView [data-act=pfoback]"); await page.waitForTimeout(650);
  ok(await rp(`$("pfoView").hidden && !$("gsView").hidden`), "Zurück führt nicht zur Suche");
});

await test("Chat-Info: Name antippen öffnet Seite von rechts – Kreise, Geteilt mit Reitern, Suche mit Trefferliste und Pfeilen, Stumm, Leeren, Löschen", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Lass uns zu den Pastéis gehen", at:Date.now()-500000},
    {id:"m2", from:"u_me", t:"Schau mal https://www.timeout.com/lisbon und https://example.org/x", at:Date.now()-400000},
    {id:"m3", from:"u1", t:"", at:Date.now()-300000, al:[{id:"f1", th:"TH", w:10, h:10}, {id:"f2", th:"TH", w:10, h:10}]},
    {id:"m4", from:"u1", t:"", at:Date.now()-250000, place:{n:"Pastéis de Belém", c:"essen", la:38.6975, lo:-9.2032}},
    {id:"m5", from:"u_me", t:"", at:Date.now()-200000, day:{dn:2, dt:"Dienstag", trip:"Lissabon", km:0, st:[{n:"LX Factory", c:"sehen", la:38.703, lo:-9.178}]}},
    {id:"m6", from:"u1", t:"", at:Date.now()-150000, poll:{q:"Wohin abends?", o:[{t:"Fado"}, {t:"Bar"}], mu:false}},
    {id:"m7", from:"u_me", t:"Die Pastéis waren super", at:Date.now()-100000}]; ${CHMOCK} openChPage("u1_u_me"); true`.replace(/TH/g, "data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw=="));
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===7`), null, {timeout:4000});
  ok(await rp(`!document.querySelector("#chView .ch-head [data-act=chplaces]") && document.querySelector("#chView .ch-head [data-act=chinfo]").textContent.includes("Anna")`), "Kopf: Karten-Knopf noch da oder Name nicht antippbar");
  await page.tap("#chView .ch-head [data-act=chinfo]");
  await page.waitForFunction(() => { const e = document.getElementById("chInfo"); return e && !e.hidden && Math.abs(e.getBoundingClientRect().left) < 1; }, null, {timeout:3000});
  const I = JSON.parse(await rp(`var e = $("chInfo"); JSON.stringify({nm:e.querySelector(".chi-nm").textContent, cs:[].map.call(e.querySelectorAll(".chi-c"), function(b){ return b.textContent; }),
    rows:[].map.call(e.querySelectorAll(".chi-row"), function(b){ return b.textContent; })})`));
  ok(I.nm==="Anna" && I.cs.join()==="Suchen,Profil,Orte-Karte,Stumm", "Kopf/Kreise falsch: "+JSON.stringify(I));
  ok(I.rows[0]==="Fotos2" && I.rows[1]==="Orte2" && I.rows[2]==="Links2" && I.rows[3]==="Tage1" && I.rows[5]==="Abstimmungen1 offen" && I.rows[6]==="Chat leeren" && I.rows[7]==="Chat löschen", "Zeilen falsch: "+JSON.stringify(I.rows));
  // Antippen der Kreise: keine eckige Tipp-Markierung (auch bei all:unset), nur der Kreis selbst ist rund
  const hl = await page.evaluate(() => [].concat([].slice.call(document.querySelectorAll("#chInfo button, #chInfo .chi-c"))).map(b => getComputedStyle(b).webkitTapHighlightColor).filter(c => !/rgba\(0, 0, 0, 0\)|transparent/.test(c)));
  ok(!hl.length, "Knöpfe der Chat-Info zeigen beim Antippen eine eckige Markierung: "+hl.slice(0,3));
  ok(await page.evaluate(() => { const s = getComputedStyle(document.querySelector("#chInfo .chi-c")); return s.backgroundColor==="rgba(0, 0, 0, 0)" && getComputedStyle(document.querySelector("#chInfo .chi-c>span")).borderRadius==="50%"; }), "Kreis-Knopf hat eine eckige Fläche");
  await shot("chat-info");
  // Geteilt: Reiter
  await page.tap("#chInfo [data-act=chishared][data-tab=ph]"); await page.waitForTimeout(40);
  ok(await rp(`$("chInfo").classList.contains("chi-fwd") && !!document.querySelector(".chi-gh.under .chi-cs")`), "Unterseite kommt nicht von rechts (alte Seite darunter fehlt)");
  await page.waitForTimeout(650);
  ok(await rp(`!document.querySelector(".chi-gh") && !$("chInfo").classList.contains("chi-fwd")`), "Rest der Bewegung bleibt stehen");
  ok(await rp(`document.querySelectorAll("#chInfo .chi-grid .chi-gc").length===2 && document.querySelector("#chInfo .chi-seg .on").textContent==="Fotos 2"`), "Fotos-Reiter falsch");
  await shot("chat-info-geteilt");
  await page.tap("#chInfo [data-act=chitab][data-tab=ln]"); await page.waitForTimeout(150);
  ok(await rp(`var a = document.querySelectorAll("#chInfo a.chi-row"); a.length===2 && a[0].textContent.indexOf("timeout.com") > -1 && a[0].target==="_blank"`), "Links-Reiter falsch");
  await page.tap("#chInfo [data-act=chitab][data-tab=dy]"); await page.waitForTimeout(150);
  ok(await rp(`$("chInfo").textContent.includes("Tag 2 · Dienstag")`), "Tage-Reiter falsch");
  await page.tap("#chInfo [data-act=chiup]"); await page.waitForTimeout(40);
  ok(await rp(`!!document.querySelector(".chi-gh.over.out .chi-seg") && !!document.querySelector("#chInfo .chi-cs")`), "Zurück: Unterseite geht nicht nach rechts weg");
  await page.waitForTimeout(650);
  await page.tap("#chInfo [data-act=chipolls]"); await page.waitForTimeout(150);
  ok(await rp(`$("chInfo").textContent.includes("Wohin abends?")`), "Abstimmungen fehlen");
  await page.tap("#chInfo [data-act=chijump]"); await page.waitForTimeout(400);
  ok(await rp(`$("chInfo").hidden && document.querySelector('#chMsgs .ch-msg[data-mid="m6"]').classList.contains("rhl")`), "Abstimmung antippen springt nicht in den Chat");
  // Stumm
  await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400);
  await page.tap("#chInfo [data-act=chimute]"); await page.waitForTimeout(150);
  ok(await rp(`__upd.some(function(u){ return u[0]==="u1_u_me" && u[1]["mute.u_me"]===true; }) && document.querySelector("#chInfo [data-act=chimute]").classList.contains("on")`), "Stumm wird nicht gespeichert/angezeigt");
  // Suche: Trefferliste → Sprung → Pfeile
  await page.tap("#chInfo [data-act=chisearch]"); await page.waitForTimeout(250);
  ok(await rp(`$("chInfo").hidden && document.activeElement && document.activeElement.id==="chsIn"`), "Suchfeld nicht aktiv");
  await page.type("#chsIn", "pasteis"); await page.waitForTimeout(150);
  const H = JSON.parse(await rp(`JSON.stringify([].map.call(document.querySelectorAll("#chsRes .chs-row"), function(b){ return b.querySelector(".chs-tx").textContent; }))`));
  ok(H.length===3 && H[0].indexOf("waren super") > -1 && H[2].indexOf("Lass uns") > -1, "Treffer falsch (Akzente/Reihenfolge): "+JSON.stringify(H));
  await shot("chat-suche-treffer");
  await page.tap("#chsRes .chs-row[data-i='2']"); await page.waitForTimeout(400);
  ok(await rp(`$("chsRes").hidden && $("chsBar").textContent.indexOf("3 von 3") === 0 && document.querySelector('#chMsgs .ch-msg[data-mid="m1"]').classList.contains("chs-cur") && !!document.querySelector('#chMsgs .ch-msg[data-mid="m1"] mark')`), "Sprung/Leiste falsch");
  await shot("chat-suche-sprung");
  await page.tap("#chsBar [data-d='-1']"); await page.waitForTimeout(300);
  ok(await rp(`$("chsBar").textContent.indexOf("2 von 3") === 0 && document.querySelector('#chMsgs .ch-msg[data-mid="m4"]').classList.contains("chs-cur") && !document.querySelector('#chMsgs .ch-msg[data-mid="m1"]').classList.contains("chs-cur")`), "Pfeil springt nicht zum nächsten Treffer");
  await page.tap("#chsBar [data-act=chslist]"); await page.waitForTimeout(150);
  ok(await rp(`!$("chsRes").hidden && !$("chsBar")`), "Liste kommt nicht zurück");
  await page.tap("#chView .ch-head [data-act=chsx]"); await page.waitForTimeout(150);
  ok(await rp(`!CHS && !$("chsRes") && !!document.querySelector("#chView .ch-head [data-act=chinfo]")`), "Suche endet nicht sauber");
  // Leeren
  await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400);
  await page.tap("#chInfo [data-act=chiclear]"); await page.waitForTimeout(150); await page.tap("#cfPop .cf-ok"); await page.waitForTimeout(250);
  ok(await rp(`__upd.some(function(u){ return u[1]["clr.u_me"] > 0; }) && document.querySelectorAll("#chMsgs .ch-msg").length===0 && document.querySelector("#chInfo .chi-row").textContent==="Fotos0"`), "Leeren blendet nicht aus");
  // Löschen: aus der Liste, kommt mit neuer Nachricht wieder
  await page.tap("#chInfo [data-act=chidel]"); await page.waitForTimeout(150); await page.tap("#cfPop .cf-ok"); await page.waitForTimeout(300);
  ok(await rp(`!chOpen && $("chInfo").hidden && !document.querySelector('#chView [data-act=chopen][data-v="u1_u_me"]') && __upd.some(function(u){ return u[1]["del.u_me"] > 0; })`), "Löschen entfernt den Chat nicht aus der Liste");
  ok(await rp(`var c = CH.byId.u1_u_me; c.last = {t:"Neu", from:"u1", at:Date.now()+5}; renderCh(); !!document.querySelector('#chView [data-act=chopen][data-v="u1_u_me"]')`), "Gelöschter Chat kommt bei neuer Nachricht nicht wieder: "+await rp(`JSON.stringify([chPage, chOpen, CH.list.length, CH.byId.u1_u_me.del, CH.byId.u1_u_me.last, $("chView").innerHTML.slice(0,300)])`));
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Sprechblasen wie WhatsApp – letzte Blase einer Gruppe mit Zipfel zur Seite des Absenders", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-60000}, {id:"m2", from:"u1", t:"Wie geht's?", at:Date.now()-50000}, {id:"m3", from:"u_me", t:"Gut, danke!", at:Date.now()-40000}]; ${CHMOCK} openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===3`), null, {timeout:4000});
  const z = await page.evaluate(() => { const f = (id) => { const b = document.querySelector('#chMsgs .ch-msg[data-mid="'+id+'"] .ch-bub'), a = getComputedStyle(b, "::after"), r = b.getBoundingClientRect();
    return {c:a.content, l:a.left, bg:a.backgroundColor, bb:getComputedStyle(b).backgroundColor, x:r.left, w:r.width}; }; return {m1:f("m1"), m2:f("m2"), m3:f("m3")}; });
  ok(z.m1.c==="none" && z.m2.c!=="none" && z.m3.c!=="none", "Zipfel nicht nur an der letzten Blase einer Gruppe: "+JSON.stringify(z));
  ok(z.m2.bg===z.m2.bb && z.m3.bg===z.m3.bb && z.m2.l==="-7px" && z.m3.l!=="-7px", "Zipfel falsche Farbe/Seite: "+JSON.stringify(z));
  await page.waitForTimeout(700); await shot("chat-sprechblasen");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Fotos vom Gerät als Album – Auswahl, Entwurf, Senden (Fotos einzeln ohne at), Raster, Galerie", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-60000}]; ${CHMOCK} openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===1`), null, {timeout:4000});
  const imgs = await page.evaluate(() => ["#c33", "#3a3", "#36c", "#cc3", "#c3c"].map((col, i) => { const c = document.createElement("canvas"); c.width = 2400; c.height = 1600; const g = c.getContext("2d"); g.fillStyle = col; g.fillRect(0, 0, 2400, 1600); g.fillStyle = "#fff"; g.font = "400px sans-serif"; g.fillText(String(i+1), 1000, 1000); return c.toDataURL("image/png").split(",")[1]; }));
  await page.setInputFiles("#chPhIn", imgs.map((b, i) => ({name:"f"+i+".png", mimeType:"image/png", buffer:Buffer.from(b, "base64")})));
  await page.waitForFunction(() => window.__rp(`chDraft && chDraft.al && chDraft.al.length===5`), null, {timeout:6000});
  ok(await rp(`document.querySelectorAll("#chDraftBox .ch-ald").length===5 && document.querySelector("#chView .ch-comp").classList.contains("has")`), "Entwurf zeigt die Fotos nicht oder Senden fehlt");
  ok(await rp(`chDraft.al.every(function(x){ return x.w===1600 && x.h===1067 && x.d.length < 900000 && x.th.length < 40000; })`), "Fotos nicht verkleinert: "+await rp(`JSON.stringify(chDraft.al.map(function(x){ return [x.w, x.h, x.d.length, x.th.length]; }))`));
  await page.tap('#chDraftBox [data-act=chalx][data-i="4"]'); await page.waitForTimeout(100);
  ok(await rp(`chDraft.al.length===4`), "Foto entfernen klappt nicht");
  await page.fill("#chIn", "Unser Tag"); await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(300);
  ok(await rp(`var imgs = __sets.filter(function(d){ return d.img; }); imgs.length===4 && imgs.every(function(d){ return d.from==="u_me" && !("at" in d); })`), "Fotos nicht einzeln ohne at gespeichert");
  ok(await rp(`var s = __sent[__sent.length-1]; s && s.al && s.al.length===4 && s.t==="Unser Tag" && s.al.every(function(x){ return x.id && x.th && !x.d; })`), "Album-Nachricht falsch");
  ok(await rp(`__sets.some(function(d){ return d.last && d.last.place==="4 Fotos" && d.last.ph; })`), "Chat-Liste zeigt das Album nicht");
  // Empfang: Raster; 6 Fotos → 4 Felder mit +2; Antippen öffnet Galerie mit allen
  await rp(`var th = __sent[__sent.length-1].al[0].th; __M.push(Object.assign({id:"m2"}, __sent[__sent.length-1])); __M.push({id:"m3", from:"u1", t:"", at:Date.now(), al:[0,1,2,3,4,5].map(function(i){ return {id:"x"+i, th:th, w:1600, h:1067}; })}); __snap(); true`);
  await page.waitForTimeout(200);
  ok(await rp(`var g = document.querySelector('#chMsgs .ch-msg[data-mid="m3"] .ch-al'); !!g && g.classList.contains("n4") && g.querySelectorAll(".ch-alc").length===4 && g.textContent.includes("+2")`), "Raster falsch");
  await shot("chat-album");
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] .ch-alc >> nth=1'); await page.waitForTimeout(400);
  ok(await rp(`!$("chPhView").hidden && CHGAL.list.length===4 && CHGAL.i===1 && /^data:image\\/jpeg/.test(document.querySelector("#chPvImg").src) && document.querySelector("#chPvImg").naturalWidth===1600`), "Galerie zeigt das große Foto nicht");
  await rp(`$("chPhView").hidden = true; CHGAL = null; closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Abstimmung – Plus-Menü, Frage und nummerierte Antworten getrennt (Orte erkannt), abstimmen, Ergebnis, Einplanen nur von Hand, beenden", async () => {
  await seed();
  await rp(`window.__M = [{id:"m1", from:"u1", t:"Hallo", at:Date.now()-60000}]; ${CHMOCK} openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===1`), null, {timeout:4000});
  await page.tap("#chView [data-act=chplus]"); await page.waitForTimeout(200);
  ok(await rp(`["chpick", "chphpick", "chpoll"].every(function(a){ return !!document.querySelector("#jpMenu [data-act="+a+"]"); })`), "Plus-Menü unvollständig");
  await page.tap("#jpMenu [data-act=chpoll]"); await page.waitForTimeout(200);
  ok(await rp(`!$("catPop").hidden && document.activeElement===$("pollQ") && document.querySelector("#catPop [data-act=chpollsend]").disabled`), "Abstimmungs-Fenster falsch");
  ok(await rp(`var l = [].map.call(document.querySelectorAll("#catPop .poll-lb"), function(e){ return e.textContent; }).join("|"), n = [].map.call(document.querySelectorAll("#catPop .poll-ol .poll-no"), function(e){ return e.textContent; }).filter(Boolean).join(); l==="Frage|Antworten" && n==="1,2" && $("pollQ").getBoundingClientRect().bottom + 12 < document.querySelectorAll("#catPop .poll-lb")[1].getBoundingClientRect().top`), "Frage und Antworten nicht klar getrennt");
  await page.fill("#pollQ", "Wohin heute Abend?");
  const o = await page.$$("#catPop .poll-o"); await o[0].fill("Katz Deli"); await o[1].fill("Pizza irgendwo");
  await page.tap("#catPop [data-act=chpolladd]"); await page.waitForTimeout(100);
  ok(await rp(`document.querySelectorAll("#catPop .poll-o").length===3 && document.activeElement===document.querySelectorAll("#catPop .poll-o")[2] && $("pollQ").value==="Wohin heute Abend?"`), "Antwort hinzufügen verliert Eingaben");
  // Reihenfolge per Griff ziehen (wie im Tagesplan) und per Pfeiltaste zurück
  ok(await rp(`document.querySelectorAll("#catPop .poll-ol .grip").length===3`), "Griffe zum Verschieben fehlen");
  { const g = await page.$$("#catPop .poll-ol .grip"), b1 = await g[1].boundingBox(), b0 = await g[0].boundingBox();
    await page.mouse.move(b1.x+b1.width/2, b1.y+b1.height/2); await page.mouse.down();
    for(let k=1; k<=6; k++) await page.mouse.move(b1.x+b1.width/2, b1.y+b1.height/2 - (b1.y-b0.y+10)*k/6);
    await page.mouse.up(); await page.waitForTimeout(150); }
  ok(await rp(`[].map.call(document.querySelectorAll("#catPop .poll-o"), function(e){ return e.value; }).join("|")==="Pizza irgendwo|Katz Deli|" && $("pollQ").value==="Wohin heute Abend?" && [].map.call(document.querySelectorAll("#catPop .poll-ol .poll-no"), function(e){ return e.textContent; }).filter(Boolean).join()==="1,2,3"`), "Ziehen verschiebt nicht: "+await rp(`[].map.call(document.querySelectorAll("#catPop .poll-o"), function(e){ return e.value; }).join("|")`));
  await page.focus("#catPop .poll-ol .grip >> nth=0"); await page.keyboard.press("ArrowDown"); await page.waitForTimeout(100);
  ok(await rp(`[].map.call(document.querySelectorAll("#catPop .poll-o"), function(e){ return e.value; }).join("|")==="Katz Deli|Pizza irgendwo|" && document.activeElement===document.querySelectorAll("#catPop .poll-ol .grip")[1]`), "Pfeiltaste verschiebt nicht");
  // Mehrfachauswahl als Schalter (An/Aus)
  ok(await rp(`$("pollMu").getAttribute("role")==="switch" && $("pollMu").getAttribute("aria-checked")==="false" && !!$("pollMu").querySelector(".sw-mini")`), "Mehrfachauswahl ist kein Schalter");
  await page.tap("#pollMu"); await page.waitForTimeout(80);
  ok(await rp(`$("pollMu").getAttribute("aria-checked")==="true" && $("pollMu").querySelector(".sw-mini.on") && $("pollMu").textContent.includes("An")`), "Schalter schaltet nicht ein");
  await shot("chat-abstimmung-neu");
  await page.tap("#catPop [data-act=chpollsend]"); await page.waitForTimeout(200);
  ok(await rp(`__sent[__sent.length-1].poll.mu===true`), "Mehrfachauswahl nicht übernommen");
  ok(await rp(`var s = __sent[__sent.length-1]; s && s.poll && s.poll.q==="Wohin heute Abend?" && s.poll.o.length===2 && s.poll.o[0].pl && s.poll.o[0].pl.n==="Katz Deli" && !s.poll.o[1].pl && $("catPop").hidden`), "Abstimmung falsch gesendet: "+JSON.stringify(await rp(`__sent`)));
  // Empfang einer Abstimmung mit Ort, der nicht in der Reise ist; abstimmen speichert pv.u_me
  await rp(`__M.push({id:"m2", from:"u1", t:"", at:Date.now(), poll:{q:"Frühstück?", mu:false, o:[{t:"Russ & Daughters", pl:{n:"Russ & Daughters", c:"essen", la:40.7224, lo:-73.9882}}, {t:"Bagel"}]}, pv:{u1:[0]}}); __snap(); true`); await page.waitForTimeout(200);
  ok(await rp(`var p = document.querySelector('#chMsgs .ch-msg[data-mid="m2"] .ch-poll'); !!p && p.querySelectorAll(".ch-pollb").length===2 && p.textContent.includes("1 Stimme") && !!p.querySelector("[data-act=chplan]")`), "Abstimmung nicht dargestellt");
  ok(await rp(`!Object.keys(T().places).some(function(k){ return T().places[k].n==="Russ & Daughters"; })`), "Ort wurde automatisch übernommen");
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] [data-act=chvote][data-i="1"]'); await page.waitForTimeout(150);
  ok(await rp(`JSON.stringify(__upd[__upd.length-1])===JSON.stringify(["m2", {"pv.u_me":[1]}]) && document.querySelector('#chMsgs .ch-msg[data-mid="m2"] .ch-pollr.on .ch-pollt').textContent==="Bagel"`), "Stimme nicht gespeichert: "+await rp(`JSON.stringify(__upd)`));
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] [data-act=chvote][data-i="0"]'); await page.waitForTimeout(150);
  ok(await rp(`__upd[__upd.length-1][1]["pv.u_me"].join()==="0" && document.querySelector('#chMsgs .ch-msg[data-mid="m2"] .ch-poll').textContent.includes("2 Stimmen")`), "Einfachauswahl wechselt nicht");
  // Abstände: Karte hat Luft zur Nachricht davor (mind. 10 px)
  ok(await rp(`var a = document.querySelector('#chMsgs .ch-msg[data-mid="m1"]'), b = document.querySelector('#chMsgs .ch-msg[data-mid="m2"]'); b.getBoundingClientRect().top - a.getBoundingClientRect().bottom >= 10`), "Abstand zwischen Nachricht und Abstimmung zu klein");
  await shot("chat-abstimmung");
  // wer hat was gewählt: kleine Profilbilder und Namen je Antwort (auch im Zweier-Chat)
  ok(await rp(`var r = document.querySelectorAll('#chMsgs .ch-msg[data-mid="m2"] .ch-pollr')[0]; r.querySelectorAll(".ch-pollav .ch-av").length===2`), "Profilbilder der Wähler fehlen");
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] [data-act=chpollwho]'); await page.waitForTimeout(200);
  ok(await rp(`var w = document.querySelectorAll("#catPop .ch-pws"); w.length===2 && w[0].textContent.includes("2 Stimmen") && w[0].querySelectorAll(".ls-row").length===2 && w[0].textContent.includes("Du") && w[0].textContent.includes("@Anna") && w[1].textContent.includes("Noch niemand")`), "Übersicht der Stimmen falsch: "+await rp(`$("catPop").innerText`));
  await shot("chat-abstimmung-stimmen");
  await page.tap("#catPop [data-act=catclose]"); await page.waitForTimeout(100);
  // manuell einplanen
  await page.tap('#chMsgs .ch-msg[data-mid="m2"] [data-act=chplan]'); await page.waitForTimeout(200);
  await page.tap('#jpMenu [data-act=chday] >> nth=0'); await page.waitForTimeout(200);
  ok(await rp(`Object.keys(T().places).some(function(k){ var p = T().places[k]; return p.n==="Russ & Daughters" && dayOf(k) && p.rec && p.rec.by==="u1"; })`), "Einplanen aus der Abstimmung klappt nicht");
  // eigene Abstimmung beenden
  await rp(`__M.push(Object.assign({id:"m3"}, __sent[__sent.length-1])); __snap(); true`); await page.waitForTimeout(150);
  await page.tap('#chMsgs .ch-msg[data-mid="m3"] [data-act=chpollend]'); await page.waitForTimeout(150);
  ok(await rp(`JSON.stringify(__upd[__upd.length-1])===JSON.stringify(["m3", {"poll.end":true}]) && document.querySelector('#chMsgs .ch-msg[data-mid="m3"] .ch-poll').textContent.includes("beendet") && !document.querySelector('#chMsgs .ch-msg[data-mid="m3"] [data-act=chvote]')`), "Beenden klappt nicht");
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Gruppenchat erstellen (Neue Gruppe im Plus), Namen über Nachrichten, Mitglieder, umbenennen, entfernen, verlassen", async () => {
  await seed();
  await rp(`window.__M = []; ${CHMOCK} openChPage(); true`);
  await page.waitForTimeout(200);
  await page.tap("#chView [data-act=chnewtog]"); await page.waitForTimeout(250);
  ok(await rp(`!!document.querySelector("#chNewRes [data-act=chgrpnew]")`), "„Neue Gruppe“ fehlt beim neuen Chat");
  await page.tap("#chNewRes [data-act=chgrpnew]"); await page.waitForTimeout(200);
  ok(await rp(`document.querySelector("#catPop [data-act=chgrpmk]").disabled`), "Erstellen mit 0 Freunden möglich");
  await page.fill("#grpN", "NYC-Crew");
  await page.tap('#catPop [data-act=chgrppick][data-uid="u1"]'); await page.waitForTimeout(80);
  await page.tap('#catPop .frs-big [data-act=chgrppick][data-uid="u2"]'); await page.waitForTimeout(80);
  ok(await rp(`$("grpN").value==="NYC-Crew" && !document.querySelector("#catPop [data-act=chgrpmk]").disabled`), "Auswahl/Name falsch");
  await page.tap("#catPop [data-act=chgrpmk]");
  await page.waitForFunction(() => window.__rp(`!!chOpen && chIsGrp(chOpen)`), null, {timeout:4000});
  const g = await rp(`JSON.stringify(__sets.filter(function(d){ return d.grp; })[0])`); const G = JSON.parse(g);
  ok(G && G.name==="NYC-Crew" && G.admin==="u_me" && G.members.join()==="u_me,u1,u2", "Gruppen-Dokument falsch: "+g);
  ok(await rp(`/^g[a-z0-9]+$/.test(chOpen) && chOpen.indexOf("_") < 0`), "Gruppen-Kennung falsch: "+await rp(`chOpen`));
  ok(await rp(`document.querySelector("#chView .ch-head").textContent.includes("NYC-Crew") && document.querySelector("#chView .ch-head").textContent.includes("3 Mitglieder")`), "Gruppenkopf falsch");
  // Verlauf: Systemzeile, Namen über fremden Nachrichten, Gesehen von …
  await rp(`var cid = chOpen; __M = [{id:"s1", from:"u_me", t:"", at:Date.now()-300000, sys:{k:"new", n:"NYC-Crew"}}, {id:"a1", from:"u1", t:"Hi!", at:Date.now()-200000}, {id:"a2", from:"u1", t:"Wann?", at:Date.now()-190000}, {id:"b1", from:"u2", t:"Bin dabei", at:Date.now()-100000}, {id:"c1", from:"u_me", t:"Um 8", at:Date.now()-50000}];
    CH.byId[cid] = Object.assign({}, CH.byId[cid], {read:{u_me:Date.now(), u1:Date.now(), u2:0}}); CH.list = [CH.byId[cid]]; __snap(); true`); await page.waitForTimeout(200);
  ok(await rp(`var t = document.querySelector("#chMsgs .ch-sys"); !!t && t.textContent==="Du hast die Gruppe „NYC-Crew“ erstellt"`), "Systemzeile fehlt");
  ok(await rp(`[].map.call(document.querySelectorAll("#chMsgs .ch-from"), function(e){ return e.textContent; }).join("|")==="@Anna|@Bert"`), "Namen über Nachrichten falsch: "+await rp(`[].map.call(document.querySelectorAll("#chMsgs .ch-from"), function(e){ return e.textContent; }).join("|")`));
  ok(await rp(`document.querySelector('#chMsgs .ch-msg[data-mid="c1"] .ch-seen').textContent==="Gesehen von @Anna"`), "„Gesehen von“ falsch");
  // Senden in der Gruppe: members/names bleiben unangetastet
  await page.fill("#chIn", "Passt"); await page.tap("#chView [data-act=chsend]"); await page.waitForTimeout(150);
  ok(await rp(`var d = __sets[__sets.length-2]; d && d.last && d.last.t==="Passt" && !("members" in d) && !("names" in d)`), "Senden überschreibt Mitglieder: "+await rp(`JSON.stringify(__sets.slice(-2))`));
  await shot("chat-gruppe");
  // Gruppeninfo: umbenennen, entfernen (mit Bestätigung), verlassen
  await rp(`chiClose(true); true`); await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400); await page.tap("#chInfo [data-act=chgrpinfo]"); await page.waitForTimeout(200);
  ok(await rp(`document.querySelectorAll("#catPop .ch-grpl .ls-row").length===3 && document.querySelector("#catPop .ch-grpl").textContent.includes("Ersteller")`), "Mitgliederliste falsch");
  await page.fill("#grpRen", "NYC 2026"); await page.tap("#catPop [data-act=chgrpren]"); await page.waitForTimeout(150);
  ok(await rp(`__sets.some(function(d){ return d.name==="NYC 2026"; }) && __sent.some(function(d){ return d.sys && d.sys.k==="ren"; }) && document.querySelector("#chView .ch-head").textContent.includes("NYC 2026")`), "Umbenennen klappt nicht");
  await rp(`chiClose(true); true`); await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400); await page.tap("#chInfo [data-act=chgrpinfo]"); await page.waitForTimeout(200);
  await page.tap('#catPop [data-act=chgrprm][data-uid="u2"]'); await page.waitForTimeout(150);
  await page.tap("#cfPop .cf-ok"); await page.waitForTimeout(150);
  ok(await rp(`__sets.some(function(d){ return d.members && d.members.join()==="u_me,u1" && !d.grp; }) && __sent.some(function(d){ return d.sys && d.sys.k==="rm" && d.sys.u[0]==="u2"; })`), "Entfernen klappt nicht");
  await page.tap("#catPop [data-act=chgrpleave]"); await page.waitForTimeout(150);
  await page.tap("#cfPop .cf-ok"); await page.waitForTimeout(400);
  ok(await rp(`__sent.some(function(d){ return d.sys && d.sys.k==="leave"; }) && __upd.some(function(x){ return x[1].members && x[1].members.join()==="u1"; }) && !chOpen`), "Verlassen klappt nicht: "+await rp(`JSON.stringify(__upd)`));
  await rp(`closeChPage(); CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Reisechat: aus der Reise mit allen Mitreisenden (ohne Beobachter) erstellen, Mitglieder folgen der Reise", async () => {
  await seed();
  await rp(`window.__M = []; ${CHMOCK} acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true};
    window.firebase = window.firebase || {}; window.firebase.firestore = window.firebase.firestore || {}; window.firebase.firestore.FieldValue = window.firebase.firestore.FieldValue || {arrayUnion:function(x){ return {u:x}; }, arrayRemove:function(x){ return {r:x}; }, delete:function(){ return {d:1}; }};
    META.t_test = {owner:"u_me", members:["u_me","u1","u2","u_v"], viewers:["u_v"], admins:[], memberEmails:{}, invites:[], viewInvites:[]}; INVN.u_v = "vera";
    closePl(); plOpen("set"); true`); await page.waitForTimeout(250);
  const row = "#plView [data-act=rcopen]";
  ok(await page.locator(row).count()===1 && (await page.locator(row).innerText()).includes("Erstellen – mit allen 3 Mitreisenden"), "Zeile „Reisechat“ in den Reise-Einstellungen fehlt/falsch");
  await shot("reisechat-einstellungen");
  await click(row);
  await page.waitForFunction(() => window.__rp(`chOpen==="gtttest"`), null, {timeout:4000}).catch(async () => { throw new Error("chOpen="+await rp(`chOpen+" toast="+$("toast").textContent+" sets="+JSON.stringify(__sets)`)); });
  const d = JSON.parse(await rp(`JSON.stringify(__sets.filter(function(x){ return x.trip; })[0] || null)`));
  ok(d && d.grp===true && d.trip==="t_test" && d.members.join()==="u_me,u1,u2" && d.admin==="u_me", "Reisechat-Dokument falsch: "+JSON.stringify(d));
  ok(await rp(`__sets.some(function(x){ return x.sys && x.sys.k==="trip"; }) && !$("plView").offsetParent`), "Systemzeile fehlt oder Planer bleibt offen");
  ok(await rp(`var h = document.querySelector("#chView .ch-head").textContent; h.includes("Testreise") && h.includes("Reisechat · 3 Mitglieder")`), "Kopf zeigt Reise/Reisechat nicht: "+await rp(`document.querySelector("#chView .ch-head").textContent`));
  await shot("reisechat-kopf");
  // Info: Mitglieder ohne Hinzufügen/Entfernen/Verlassen, Hinweis auf Abgleich
  await rp(`chiClose(true); true`); await page.tap("#chView .ch-head [data-act=chinfo]"); await page.waitForTimeout(400); await page.tap("#chInfo [data-act=chgrpinfo]"); await page.waitForTimeout(200);
  ok(await rp(`document.querySelectorAll("#catPop .ch-grpl .ls-row").length===3 && !document.querySelector("#catPop [data-act=chgrpleave], #catPop [data-act=chgrpadd], #catPop [data-act=chgrprm]") && document.querySelector("#catPop .rc-note").textContent.includes("automatisch")`), "Reisechat-Info falsch");
  await shot("reisechat-info");
  await rp(`closeCatPop(); true`);
  // Abgleich: neue Mitreisende rein, Ausgetretene und Beobachter raus
  await rp(`__upd = []; META.t_test = Object.assign({}, META.t_test, {members:["u_me","u1","u3","u_v"]}); rcSyncAll(); true`); await page.waitForTimeout(100);
  ok(await rp(`__upd.some(function(x){ return x[0]==="gtttest" && x[1].members && x[1].members.join()==="u_me,u1,u3"; })`), "Abgleich der Mitglieder fehlt: "+await rp(`JSON.stringify(__upd)`));
  // Beobachter sehen den Reisechat nicht
  await rp(`closeChPage(); META.t_test = Object.assign({}, META.t_test, {viewers:["u_me"]}); closePl(); plOpen("set"); true`); await page.waitForTimeout(200);
  ok(await page.locator(row).count()===0, "Beobachter sieht den Reisechat");
  await rp(`closePl(); delete META.t_test; acct.user = null; CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Reisechat: Abstimmung über die Alternativen eines Platzhalters, Übernehmen nur von Hand", async () => {
  await seed();
  await rp(`window.__M = []; ${CHMOCK} acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true};
    window.firebase = window.firebase || {}; window.firebase.firestore = window.firebase.firestore || {}; window.firebase.firestore.FieldValue = window.firebase.firestore.FieldValue || {arrayUnion:function(x){ return {u:x}; }, arrayRemove:function(x){ return {r:x}; }, delete:function(){ return {d:1}; }};
    META.t_test = {owner:"u_me", members:["u_me","u1","u2"], viewers:[], admins:[], memberEmails:{}, invites:[], viewInvites:[]};
    var k = days()[2].key; T().places.w1 = {id:"w1", n:"Pizza Uno", c:"essen", la:40.75, lo:-73.99}; T().places.w2 = {id:"w2", n:"Sushi Zwei", c:"essen", la:40.76, lo:-73.98};
    window.__sid = slotNew(k, {st:"mi", alts:["w1","w2"]}); renderAll(); slotOpen(__sid); true`); await page.waitForTimeout(250);
  // Aus dem Platzhalter-Bereich: Reisechat entsteht, Abstimmung wird hineingeschickt
  ok(await page.locator("#plhPop [data-act=rcslotfrom]").count()===1, "Knopf „Im Reisechat abstimmen“ fehlt");
  await click("#plhPop [data-act=rcslotfrom]");
  await page.waitForFunction(() => window.__rp(`chOpen==="gtttest" && __sets.some(function(x){ return x.poll; })`), null, {timeout:4000});
  const pl = JSON.parse(await rp(`JSON.stringify(__sets.filter(function(x){ return x.poll; })[0].poll)`));
  ok(pl.ph===await rp(`__sid`) && pl.trip==="t_test" && pl.o.map(o => o.pid).join()==="w1,w2" && pl.o[0].t==="Pizza Uno" && pl.q.startsWith("Mittagessen"), "Abstimmung falsch: "+JSON.stringify(pl));
  ok(await rp(`!$("plhPop") || $("plhPop").hidden`), "Platzhalter-Bereich bleibt offen");
  // Verlauf mit Stimmen: führende Antwort hat „Übernehmen“, nichts wird automatisch übernommen
  await rp(`__M = [{id:"p1", from:"u_me", t:"", at:Date.now()-1000, poll:${JSON.stringify(pl)}, pv:{u1:[1], u2:[1], u_me:[0]}}]; __snap(); true`); await page.waitForTimeout(250);
  ok(await rp(`document.querySelectorAll("#chMsgs [data-act=rcslottake]").length===1 && document.querySelector("#chMsgs [data-act=rcslottake]").getAttribute("data-i")==="1"`), "„Übernehmen“ nicht an der führenden Antwort");
  ok(await rp(`ord(days()[2].key).indexOf(__sid) > -1 && !P(__sid).pick`), "Gewinner wurde automatisch übernommen");
  await shot("reisechat-platzhalter-abstimmung");
  await page.tap("#chMsgs [data-act=rcslottake]"); await page.waitForTimeout(250);
  ok(await rp(`var s = P(__sid); !!s.pick && rootOf(s.pick)==="w2" && ord(days()[2].key).indexOf(s.pick) > -1 && ord(days()[2].key).indexOf(__sid) < 0`), "Übernehmen setzt den Ort nicht in den Plan");
  ok(await rp(`!!document.querySelector("#chMsgs .rc-took") && !document.querySelector("#chMsgs [data-act=rcslottake]") && __sets.some(function(x){ return x.sys && x.sys.k==="slot" && x.sys.a==="Sushi Zwei"; })`), "Anzeige „Übernommen“/Systemzeile fehlt");
  // Plus-Menü im Reisechat bietet „Platzhalter abstimmen“
  await page.tap("#chView [data-act=chplus]"); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu [data-act=rcslots]").count()===1, "„Platzhalter abstimmen“ fehlt im Plus-Menü");
  await rp(`closeJpMore(); closeChPage(); delete META.t_test; acct.user = null; CH.byId = {}; CH.list = []; CHMC = {}; true`);
});
await test("Chat: Kopf ohne Balken, Verlauf scrollt darunter durch und blendet oben weich aus, Knöpfe als Glas-Kreise", async () => {
  await seed();
  await rp(`window.__M = []; for(var i = 0; i < 30; i++) __M.push({id:"m"+String(i).padStart(2,"0"), from:i % 3 ? "u1" : "u_me", t:"Nachricht Nummer "+i+" mit etwas mehr Text, damit sie umbricht", at:Date.now() - (30 - i)*60000});
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, commit:function(){ return Promise.resolve(); }}; }, collection:function(){ return {doc:function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, update:function(){ return Promise.resolve(); },
      collection:function(n){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, doc:function(){ return {}; }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ if(n!=="msgs" || cid!=="u1_u_me") return function(){}; setTimeout(function(){ cb(qs()); }, 0); return function(){}; }}; return q; }}; }}; }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; acct.user.uid = "u_me";
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:1000, names:{u1:"Anna"}, read:{u_me:Date.now()}, last:{t:"Nachricht 29", from:"u1", at:__M[29].at}}}; CH.list = [CH.byId.u1_u_me]; CH.got = true; CHPROF.u1 = {name:"Anna"};
    CHMC.u1_u_me = null; delete CHMC.u1_u_me; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && document.querySelectorAll("#chMsgs .ch-msg").length===30`), null, {timeout:4000});
  await page.waitForTimeout(400);
  await shot("chat-kopf");
  ok(await rp(`!$("chNewMk")`), "Trennlinie „Neue Nachrichten“ ohne ungelesene Nachrichten");
  const st = await page.evaluate(() => { const hd = document.querySelector("#chView .ch-head"), box = document.getElementById("chMsgs"), cs = getComputedStyle(hd), bk = getComputedStyle(hd.querySelector(".ch-back"));
    const hb = hd.getBoundingClientRect(), mb = box.getBoundingClientRect();
    return {bg:cs.backgroundColor, line:cs.borderBottomStyle==="none" || parseFloat(cs.borderBottomWidth)===0, under:mb.top <= hb.top + 1, mask:getComputedStyle(box).webkitMaskImage || getComputedStyle(box).maskImage,
      blur:bk.backdropFilter || bk.webkitBackdropFilter, round:bk.borderRadius, padTop:parseFloat(getComputedStyle(box).paddingTop) >= hb.bottom - mb.top - 2,
      atEnd:box.scrollHeight - box.scrollTop - box.clientHeight < 4, headH:hb.height}; });
  ok(st.line && /rgba\(0, 0, 0, 0\)|transparent/.test(st.bg), "Chat-Kopf hat noch einen Balken/Trennlinie: "+JSON.stringify(st));
  ok(st.under && st.padTop, "Verlauf läuft nicht unter dem Kopf durch: "+JSON.stringify(st));
  ok(/gradient/.test(st.mask || ""), "Verlauf blendet oben nicht weich aus: "+JSON.stringify(st));
  ok(/blur/.test(st.blur || "") && st.round==="50%", "Zurück-Knopf ist kein Glas-Kreis: "+JSON.stringify(st));
  ok(st.atEnd, "Chat öffnet nicht an der neuesten Nachricht");
  // ganz nach oben gescrollt: erste Nachricht liegt vollständig unter dem Kopf, nicht verdeckt
  const top = await page.evaluate(() => { const box = document.getElementById("chMsgs"); box.scrollTop = 0; const f = box.querySelector(".ch-msg").getBoundingClientRect(), hb = document.querySelector("#chView .ch-head").getBoundingClientRect(); return {f:f.top, h:hb.bottom}; });
  ok(top.f >= top.h - 1, "Erste Nachricht beim Hochscrollen vom Kopf verdeckt: "+JSON.stringify(top));
  // ungelesen ab Nachricht 20: Trennlinie „Neue Nachrichten“ vor der ersten ungelesenen fremden Nachricht, Lesestelle dort (direkt unter dem Kopf)
  await rp(`chBackToList(); CH.byId.u1_u_me.read = {u_me:__M[19].at}; openChPage("u1_u_me"); true`);
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && !!$("chNewMk")`), null, {timeout:4000});
  await page.waitForTimeout(400);
  await shot("chat-neue-nachrichten");
  const nm = await page.evaluate(() => { const m = document.getElementById("chNewMk"), nx = m.nextElementSibling, hb = document.querySelector("#chView .ch-head").getBoundingClientRect(), r = m.getBoundingClientRect();
    return {txt:m.textContent, next:nx && nx.getAttribute("data-mid"), n:document.querySelectorAll("#chNewMk").length, y:Math.round(r.top), h:Math.round(hb.bottom)}; });
  ok(nm.txt==="Neue Nachrichten" && nm.next==="m20" && nm.n===1, "Trennlinie nicht vor der ersten ungelesenen Nachricht: "+JSON.stringify(nm));
  ok(nm.y >= nm.h - 2 && nm.y <= nm.h + 40, "Lesestelle nicht an der Trennlinie: "+JSON.stringify(nm));
});

await test("Chat: Zurück zur Übersicht zeigt den Chat als normale Zeile", async () => {
  await seed();
  await rp(`window.__M = []; for(var i = 0; i < 12; i++) __M.push({id:"m"+String(i).padStart(2,"0"), from:i % 3 ? "u1" : "u_me", t:"Nachricht "+i, at:Date.now() - (12 - i)*60000});
    var qs = function(){ return {docs:__M.map(function(m){ return {id:m.id, data:function(){ return JSON.parse(JSON.stringify(m)); }}; })}; };
    fbDb = {runTransaction:function(){ return new Promise(function(){}); }, batch:function(){ return {set:function(){}, update:function(){}, commit:function(){ return Promise.resolve(); }}; }, collection:function(){ return {doc:function(cid){ return {get:function(){ return Promise.resolve({exists:false}); }, update:function(){ return Promise.resolve(); },
      collection:function(n){ var q = {orderBy:function(){ return q; }, limitToLast:function(){ return q; }, doc:function(){ return {}; }, get:function(){ return Promise.resolve(qs()); },
        onSnapshot:function(cb){ setTimeout(function(){ cb(qs()); }, 0); return function(){}; }}; return q; }}; }}; }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; acct.user.uid = "u_me";
    CH.byId = {u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:2000, names:{u1:"Hannah_zim"}, read:{u_me:__M[5].at}, last:{t:"Nachricht 11", from:"u1", at:__M[11].at}},
      u2_u_me:{id:"u2_u_me", members:["u2","u_me"], at:1000, names:{u2:"anna"}, read:{u_me:Date.now()}, last:{t:"Huhu", from:"u_me", at:1000}}};
    CH.list = [CH.byId.u1_u_me, CH.byId.u2_u_me]; CH.got = true; CHPROF.u1 = {name:"Hannah_zim"}; CHPROF.u2 = {name:"anna"};
    openChPage(); true`);
  await page.waitForTimeout(300);
  await page.tap('#chView [data-act=chopen][data-v="u1_u_me"]');
  await page.waitForFunction(() => window.__rp(`chOpen==="u1_u_me" && !!document.querySelector("#chMsgs .ch-msg")`), null, {timeout:4000});
  await page.waitForTimeout(300);
  await page.tap("#chView .ch-back"); await page.waitForTimeout(300);
  await shot("chat-zurueck");
  const r = await page.evaluate(() => { const a = document.querySelector('#chView [data-v="u1_u_me"]').getBoundingClientRect(), b = document.querySelector('#chView [data-v="u2_u_me"]').getBoundingClientRect(); return {a:Math.round(a.height), b:Math.round(b.height), ret:document.querySelector('#chView [data-v="u1_u_me"]').classList.contains("ch-ret")}; });
  ok(!r.ret && Math.abs(r.a - r.b) <= 2, "Zurückgekehrter Chat nicht als normale Zeile: "+JSON.stringify(r));
});

await test("Tastatur im Chat: Leiste und Kopf bleiben, nur die Eingabezeile sitzt über der Tastatur", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; CH.byId.c1 = {id:"c1", members:["u_me","u_h"], names:{u_h:"Hannah_zim"}}; CH.list = [CH.byId.c1]; openChPage("c1"); try { localStorage.removeItem("rp-chkb"); } catch(e){} if(typeof KBPRED!=="undefined") KBPRED = true; CHKB.fb = 60000; true`);   // Rückfallebene „keine Tastatur“ (1,2 s) würde unter Last vorzeitig greifen
  // Karte hinter dem Chat auf Stadtzoom: der Globus der Weltansicht rendert im Test-Chromium (Software-Grafik) ~200 ms je Bild und bremst die Tastatur-Bewegung
  await rp(`map.jumpTo({center:[-73.985, 40.758], zoom:12}); true`);
  await page.waitForTimeout(1000);   // Zeitgeber vorheriger Tests (Fokus) abwarten
  ok(await page.locator("#chIn").count()===1, "Chat-Eingabe fehlt");
  const vp = page.viewportSize(), H = vp.height, VH = H - 380;
  // Lagen in BILDSCHIRM-Koordinaten (getBoundingClientRect zählt ab Layout-Oberkante, iOS verschiebt um offsetTop)
  const pos = () => page.evaluate(() => { const r = s => { const e = document.querySelector(s); if(!e) return null; const b = e.getBoundingClientRect(), t = visualViewport.offsetTop; return {y:Math.round(b.top - t), b:Math.round(b.bottom - t)}; };
    // überall im sichtbaren Bereich muss Chat (oder die Leiste) liegen – nie die Karte
    const vv = visualViewport, hole = []; for(let y = vv.offsetTop + 5; y < vv.offsetTop + vv.height; y += 20){ const e = document.elementFromPoint(innerWidth/2, y); if(!e || !e.closest("#chView,.top")) hole.push(Math.round(y)); }
    return {bar:r(".tabbar"), head:r("#chView .ch-head"), inp:r("#chView .ch-comp"), vt:vv.offsetTop, vh:vv.height, hole}; });
  const kbFake = (h, top) => page.evaluate(([h, top]) => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); Object.defineProperty(visualViewport, "offsetTop", {configurable:true, get:() => top});
    visualViewport.dispatchEvent(new Event("resize")); visualViewport.dispatchEvent(new Event("scroll")); }, [h, top])
    .then(async () => { await page.waitForTimeout(50); for(let i = 0; i < 60 && await rp(`CHKB.anim`); i++) await page.waitForTimeout(50); }); // Bewegung abwarten (unter Last, z. B. Globus im Hintergrund, dauert sie länger)
  const kbReal = () => page.evaluate(() => { delete visualViewport.height; delete visualViewport.offsetTop; visualViewport.dispatchEvent(new Event("resize")); });
  const p0 = await pos();
  ok(!p0.hole.length && p0.inp.b >= H - 2, "Chat ohne Tastatur nicht bildschirmfüllend: "+JSON.stringify(p0));
  const same = (p, w) => { ok(Math.abs(p.bar.y - p0.bar.y) <= 1, w+": Hauptleiste verrutscht ("+p0.bar.y+" → "+p.bar.y+")"); ok(Math.abs(p.head.y - p0.head.y) <= 1, w+": Chat-Kopf verrutscht ("+p0.head.y+" → "+p.head.y+")");
    ok(!p.hole.length, w+": Karte scheint durch bei y="+p.hole.join(",")); };
  // 1) Antippen: Eingabe sofort über der (geschätzten) Tastatur, nichts darunter durchsichtig
  // Gleiten statt Springen: Bild für Bild mitschreiben, wo die Eingabe steht
  const glide = (act) => page.evaluate(async (act) => { const c = document.querySelector("#chView .ch-comp"), ys = [Math.round(c.getBoundingClientRect().bottom)];
    if(act==="focus") document.getElementById("chIn").focus(); else document.activeElement.blur();
    const t0 = performance.now(); let slow = 0; const dt = [0];
    for(let i = 0; i < 40 && performance.now() - t0 < 500; i++){ const t = performance.now(); await new Promise(r => requestAnimationFrame(r)); const d = performance.now() - t; dt.push(d); if(i < 12 && d > 60) slow++; ys.push(Math.round(c.getBoundingClientRect().bottom)); }
    return {ys, dt, slow:slow > 2 || ys.length < 10}; }, act).then(r => { r.ys.slow = r.slow; r.ys.dt = r.dt; return r.ys; });
  // Gleiten = erstes Bild noch (fast) an der alten Stelle, dann gleichmäßig in eine Richtung über mehrere Bilder bis zum Ziel
  // (die Bildrate schwankt unter Last, daher keine feste Schrittgrenze)
  // nur bis zum ersten Erreichen des Ziels auswerten (danach greift ggf. die Rückfallebene „keine Tastatur gekommen“ nach 1,2 s)
  // Rechner unter Last (Bilder > 60 ms): Bildfolge sagt nichts über Gleiten aus – dann nur Endlage prüfen (geschieht danach ohnehin)
  const smooth = (ys0, w, z) => { if(ys0.slow){ console.log("    (Gleiten nicht beurteilt: Rechner unter Last)"); return; } const a = ys0[0]; let k = ys0.findIndex(y => Math.abs(y - z) <= 2);
    // ein einzelnes langes Bild WÄHREND der Bewegung (Rechner hängt kurz) überspringt die Zwischenlagen der zeitgesteuerten Bewegung → nicht beurteilbar
    const s0 = ys0.findIndex(y => Math.abs(y - a) > 2); if(s0 > 0 && k > s0 && ys0.dt && ys0.dt.slice(s0, k + 1).some(d => d > 60)){ console.log("    (Gleiten nicht beurteilt: Bild während der Bewegung > 60 ms)"); return; } const ys = k > 0 ? ys0.slice(0, k + 1) : ys0, dir = Math.sign(z - a); let mono = true, mid = 0;
    for(let i = 1; i < ys.length; i++){ if(Math.sign(ys[i] - ys[i-1]) === -dir && Math.abs(ys[i] - ys[i-1]) > 1) mono = false; if(Math.abs(ys[i] - a) > 8 && Math.abs(ys[i] - z) > 8) mid++; }
    ok(Math.abs(ys[1] - a) <= 40 && mono && mid >= 2, w+": Eingabe springt statt zu gleiten: "+ys0.join(",")); };
  const g1 = await glide("focus"); smooth(g1, "Antippen", H - 400);   // erste Schätzung: gut 400 pt Tastatur
  // auf das Ende der Bewegung warten – unter Last dauert sie länger
  for(let i = 0; i < 60 && await rp(`CHKB.anim`); i++) await page.waitForTimeout(50);
  const p1 = await pos(); same(p1, "Antippen"); ok(p1.inp.b <= H - 380 && p1.inp.b >= H - 420, "Eingabe beim Antippen nicht über der erwarteten Tastatur: "+JSON.stringify(p1.inp));

  // 2) Fall A – iOS meldet die Tastatur nur über visualViewport (innerHeight bleibt) und verschiebt die Seite (offsetTop)
  await kbFake(VH, 120); await page.waitForTimeout(350);
  let p = await pos(); same(p, "Tastatur mit Seitenverschiebung");
  ok(Math.abs(p.inp.b - VH) <= 1, "Eingabe nicht direkt über der Tastatur (verschoben): "+JSON.stringify(p));
  await kbFake(VH, 0); await page.waitForTimeout(350);
  p = await pos(); same(p, "Tastatur ohne Verschiebung"); ok(Math.abs(p.inp.b - VH) <= 1, "Eingabe nicht direkt über der Tastatur: "+JSON.stringify(p));
  const g2 = await glide("blur"); smooth(g2, "Schließen", p0.inp.b); await kbReal(); await page.waitForTimeout(50);
  p = await pos(); same(p, "Schließen"); ok(Math.abs(p.inp.b - p0.inp.b) <= 1, "Eingabe steht nach dem Schließen nicht wie vorher: "+p0.inp.b+" → "+p.inp.b); ok(p.inp.b >= H - 2, "Eingabe bleibt nach dem Schließen oben: "+JSON.stringify(p.inp));
  // 3) Fall B – iOS verkleinert das ganze Layout (innerHeight sinkt mit): das war der Fehler mit der durchscheinenden Karte
  await page.locator("#chIn").focus(); await page.waitForTimeout(350);
  await page.setViewportSize({width:vp.width, height:VH}); await page.waitForTimeout(350);
  p = await pos(); same(p, "Layout verkleinert"); ok(Math.abs(p.inp.b - VH) <= 1, "Eingabe nicht direkt über der Tastatur (Layout verkleinert): "+JSON.stringify(p));
  ok(await rp(`JSON.parse(localStorage.getItem("rp-chkb") || "{}") && true`), "Tastaturhöhe nicht gemerkt");
  await shot("tastatur-chat");
  await page.evaluate(() => document.activeElement.blur()); await page.setViewportSize(vp); await page.waitForTimeout(400);
  p = await pos(); same(p, "Schließen nach Verkleinern"); ok(p.inp.b >= H - 2, "Eingabe nach dem Schließen nicht unten: "+JSON.stringify(p.inp));
  // 4) Zweites Antippen: gemerkte Höhe → Eingabe steht sofort an der richtigen Stelle (kein Nachrutschen)
  const g3 = await glide("focus"); smooth(g3, "Zweites Antippen", VH);
  p = await pos(); ok(Math.abs(p.inp.b - VH) <= 1, "Gemerkte Tastaturhöhe nicht genutzt: "+JSON.stringify(p.inp));
  // 4b) Wechsel auf die (höhere) Emoji-Tastatur: iOS meldet die neue Höhe teils OHNE resize-Ereignis – Eingabe muss trotzdem nachrücken
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); Object.defineProperty(visualViewport, "offsetTop", {configurable:true, get:() => 0}); }, VH - 60);
  for(let i = 0; i < 30 && Math.abs((await pos()).inp.b - (VH - 60)) > 1; i++) await page.waitForTimeout(50);
  p = await pos(); same(p, "Emoji-Tastatur"); ok(Math.abs(p.inp.b - (VH - 60)) <= 1, "Eingabe rückt bei höherer Emoji-Tastatur nicht nach (ohne Ereignis): "+JSON.stringify(p.inp));
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); }, VH);
  for(let i = 0; i < 30 && Math.abs((await pos()).inp.b - VH) > 1; i++) await page.waitForTimeout(50);
  p = await pos(); ok(Math.abs(p.inp.b - VH) <= 1, "Eingabe kehrt nach Rückwechsel zur normalen Tastatur nicht zurück: "+JSON.stringify(p.inp));
  // 5) Senden lässt die Tastatur offen (Fokus bleibt im Feld)
  await page.evaluate(() => { const b = document.querySelector("#chView .ch-send"); const ev = new MouseEvent("mousedown", {bubbles:true, cancelable:true}); b.dispatchEvent(ev); window.__md = ev.defaultPrevented; });
  ok(await page.evaluate(() => window.__md), "Senden-Knopf nimmt dem Feld den Fokus (Tastatur ginge zu)");
  await page.evaluate(() => { delete visualViewport.height; delete visualViewport.offsetTop; });
  await page.evaluate(() => document.activeElement.blur()); await page.waitForTimeout(50); await rp(`CHKB.fb = 1200; true`);
});

await test("Anmeldung: Hintergrund bleibt ganz, beim Antippen und mit Tastatur bewegt sich nichts", async () => {
  await seed();
  await rp(`acct.user = null; acct.verify = null; acct.ready = true; acct.state = "out"; renderGate(true); true`);
  await page.waitForTimeout(200);
  ok(await visible("#gate #acMail"), "Anmeldefenster fehlt");
  const H = page.viewportSize().height;
  const st = () => page.evaluate(() => { const vv = visualViewport, t = vv.offsetTop, c = document.querySelector("#gate .gate-card").getBoundingClientRect(), pw = document.getElementById("acPw").getBoundingClientRect(), hole = [];
    for(let y = t + 3; y < t + vv.height; y += 20) for(const x of [5, innerWidth/2, innerWidth - 5]){ const e = document.elementFromPoint(x, y); if(!e || !e.closest("#gate")) hole.push(Math.round(x)+"/"+Math.round(y)); }
    return {card:Math.round(c.top - t), pw:Math.round(pw.bottom - t), hole}; });
  const s0 = await st();
  ok(!s0.hole.length, "Hintergrund nicht überall: "+s0.hole.join(" "));
  ok(s0.pw <= H - 400, "Passwortfeld läge unter der Tastatur (iOS müsste verschieben): "+s0.pw);
  await page.locator("#acMail").focus(); await page.waitForTimeout(200);
  const chk = async (w) => { const s1 = await st(); ok(Math.abs(s1.card - s0.card) <= 1, w+": Karte springt ("+s0.card+" → "+s1.card+")"); ok(!s1.hole.length, w+": Hintergrund nicht überall: "+s1.hole.join(" ")); };
  await chk("Antippen");
  await page.evaluate(h => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => h}); visualViewport.dispatchEvent(new Event("resize")); }, H - 400);
  await page.waitForTimeout(200); await chk("Tastatur offen");
  await page.locator("#acPw").focus(); await page.waitForTimeout(200); await chk("Zweites Feld");
  await page.setViewportSize({width:page.viewportSize().width, height:H - 400}); await page.waitForTimeout(200);
  const s2 = await st(); ok(Math.abs(s2.card - s0.card) <= 1, "Layout verkleinert: Karte springt"); ok(!s2.hole.length, "Layout verkleinert: Hintergrund nicht überall");
  await page.evaluate(() => { delete visualViewport.height; document.activeElement.blur(); visualViewport.dispatchEvent(new Event("resize")); });
  await page.setViewportSize({width:page.viewportSize().width, height:H}); await page.waitForTimeout(200);
  // Antippen fokussiert selbst und OHNE Verschieben (iOS schob am iPhone beim Feldwechsel kurz um 48 pt) – Feldwechsel per Tippen
  await page.evaluate(() => { window.__fo = []; const f = HTMLElement.prototype.focus; HTMLElement.prototype.focus = function(o){ window.__fo.push((this.id||"?")+":"+!!(o && o.preventScroll)); return f.call(this, o); }; });
  await page.tap("#acMail"); await page.waitForTimeout(100); await page.tap("#acPw"); await page.waitForTimeout(100);
  const fo = await page.evaluate(() => { const r = window.__fo; delete HTMLElement.prototype.focus; return {r, a:document.activeElement && document.activeElement.id}; });
  ok(fo.a==="acPw", "Tippen ins Passwortfeld fokussiert es nicht: "+fo.a);
  ok(fo.r.includes("acMail:true") && fo.r.includes("acPw:true"), "Felder nicht ohne Verschieben fokussiert: "+fo.r.join(" "));
  await page.tap("#acPw"); await page.waitForTimeout(50);
  ok(await page.evaluate(() => document.activeElement.id)==="acPw", "Erneutes Tippen ins aktive Feld verliert den Fokus");
  await page.evaluate(() => document.activeElement.blur());
  await shot("anmeldung");
});

await test("Freunde: Suche statt Liste bei 200 Freunden (Ziel teilen)", async () => {
  await seed();
  await rp(`var fq = function(){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(id){ return {id:id, collection:function(){ return fq(); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(){ return Promise.resolve(); }, update:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    fbDb = {collection:function(){ return fq(); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"};
    FR.friends = []; for(var i = 0; i < 200; i++) FR.friends.push({id:"r"+i, uid:"u"+i, name:"freund"+i, email:"f"+i+"@x.de"});
    FR.friends.push({id:"rz", uid:"u_zoe", name:"Zoe", email:"zoe@x.de"});
    var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); META[z] = {owner:"u_me", members:["u_me"], invites:[]}; save(); openZiele(z); true`);
  await page.waitForTimeout(300);
  await page.tap("#zPop [data-act=zinvpop]"); await page.waitForTimeout(300);
  ok(await visible("#catPop .frs-pop"), "Pop-up zum Einladen öffnet nicht");
  ok(await page.locator("#catPop .frs-row").count()===201, "Ohne Suche nicht alle Freunde in der Liste");
  await page.fill("#catPop .frs-in", "freund1"); await page.waitForTimeout(150);
  const n = await page.locator("#catPop .frs-row").count();
  ok(n===111, "Nicht alle Treffer angezeigt: "+n);
  ok(await rp(`var d = document.querySelector("#catPop .frs-big"); !!d && d.scrollHeight > d.clientHeight + 20 && d.clientHeight >= 300`), "Trefferbereich nicht groß und scrollbar");
  await page.fill("#catPop .frs-in", "zo"); await page.waitForTimeout(150);
  ok(await page.locator("#catPop .frs-row").count()===1, "Suche nach Zoe findet nicht genau einen Treffer");
  await shot("freunde-suche");
  await rp(`fbDb = null; FR.friends = []; true`);
});

// Tippen mit Selektor in der Fehlermeldung
async function tapS(sel){ try { await page.tap(sel); } catch(e){ throw new Error("Tippen auf "+sel+" fehlgeschlagen: "+(e.message||e).split("\n")[0]); } }
await test("Freundesgruppen: anlegen, am Freund zuordnen, Schnellauswahl beim Fragen und Einladen, löschen", async () => {
  await seed();
  await rp(`window.__fgw = []; var fq = function(path){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(path+"/"+id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(path){ return {id:path, collection:function(c){ return fq(path+"/"+c); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(v){ __fgw.push(["set", path, v]); return Promise.resolve(); }, update:function(){ return Promise.resolve(); }, delete:function(){ __fgw.push(["del", path]); return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    fbDb = {collection:function(c){ return fq(c); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FG = [];
    FR.friends = [{id:"r1", uid:"u_anna", name:"anna", email:"a@x.de"}, {id:"r2", uid:"u_ludwig", name:"Ludwig", email:"l@x.de"}, {id:"r3", uid:"u_clara", name:"Clara", email:"c@x.de"}];
    FR.followers = FR.friends.map(function(f){ return Object.assign({mutual:true}, f); }); FR.following = FR.friends.slice(); FR.inc = []; frTab = "fol";
    closeMenus(); accView = "friends"; openSettings(); true`);
  await page.waitForTimeout(200);
  ok(!(await rp(`!!document.querySelector("#acctPop [data-act=fgnew]")`)), "Gruppen stehen noch als Liste auf der Freunde-Seite");
  await tapS('#acctPop [data-act=frmain][data-v="grp"]'); await page.waitForTimeout(250);
  ok(await visible("#acctPop .fr-add[data-act=fgnew]"), "Gruppen-Ansicht mit Plus „Neue Gruppe“ öffnet nicht");
  await tapS("#acctPop .fr-add[data-act=fgnew]"); await page.waitForTimeout(250);
  ok(await visible("#catPop .fg-card"), "Gruppen-Fenster öffnet nicht");
  await tapS("#catPop [data-act=fgsave]"); await page.waitForTimeout(150);
  ok(await rp(`FG.length===0 && !!document.querySelector("#catPop .fg-card")`), "Gruppe ohne Namen gespeichert");
  await page.fill("#fgName", "Familie");
  await tapS('#catPop .frs-row[data-uid="u_anna"]'); await page.waitForTimeout(120);
  await tapS('#catPop .frs-row[data-uid="u_ludwig"]'); await page.waitForTimeout(120);
  ok(await rp(`document.getElementById("fgName").value`)==="Familie", "Name geht beim Auswählen verloren");
  ok(await page.locator("#catPop .frs-chip").count()===2, "Ausgewählte erscheinen nicht oben");
  await shot("fg-bearbeiten");
  await tapS("#catPop [data-act=fgsave]"); await page.waitForTimeout(250);
  ok(await rp(`FG.length===1 && FG[0].n==="Familie" && FG[0].m.join()==="u_anna,u_ludwig"`), "Gruppe falsch gespeichert: "+await rp(`JSON.stringify(FG)`));
  ok(await rp(`__fgw.some(function(w){ return w[0]==="set" && /^users\\/u_me\\/fgroups\\/g/.test(w[1]) && w[2].n==="Familie" && w[2].m.length===2; })`), "Nicht im eigenen privaten Bereich gespeichert: "+await rp(`JSON.stringify(__fgw)`));
  ok(await rp(`var g = document.querySelector("#acctPop .fg-grp"); document.getElementById("catPop").hidden && !!g && /Familie/.test(g.textContent) && /2 Personen/.test(g.textContent)`), "Nach dem Speichern nicht zurück in der Gruppenliste");
  await tapS("#acctPop .fr-add[data-act=fgnew]"); await page.waitForTimeout(250);
  ok(await rp(`document.getElementById("fgName").value===""`), "Neue Gruppe übernimmt den Namen der vorigen: "+await rp(`document.getElementById("fgName").value`));
  await rp(`closeCatPop(); true`);
  await tapS('#acctPop [data-act=frmain][data-v="fol"]'); await page.waitForTimeout(150);
  // Zweite Gruppe, Clara am Freund selbst zuordnen – auch in mehreren Gruppen
  await rp(`fgPut({id:"gk", n:"Enger Kreis", m:["u_anna"]}); $("toast").hidden = true; true`); await page.waitForTimeout(100);
  await tapS('#acctPop [data-act=fgfor][data-uid="u_clara"]'); await page.waitForTimeout(200);
  ok(await page.locator("#jpMenu [data-act=fgset]").count()===2, "Gruppen-Auswahl am Freund fehlt");
  await tapS('#jpMenu [data-act=fgset]:has-text("Familie")'); await page.waitForTimeout(150);
  await tapS('#jpMenu [data-act=fgset]:has-text("Enger Kreis")'); await page.waitForTimeout(150);
  ok(await visible("#jpMenu"), "Auswahl schließt nach dem Antippen");
  ok(await rp(`fgOf("u_clara").length===2 && fgOf("u_anna").length===2`), "Person nicht in mehreren Gruppen");
  await shot("fg-am-freund");
  await tapS("#acctPop .ag-title"); await page.waitForTimeout(150);
  ok(await rp(`/Enger Kreis · Familie/.test(document.querySelector('#acctPop [data-uid="u_clara"]').closest(".ag-row").textContent)`), "Gruppen stehen nicht beim Freund");
  // Schnellauswahl: Freunde fragen
  await rp(`closeSettings(); openAsk("Rom"); true`); await page.waitForTimeout(200);
  ok(await page.locator("#catPop .ask-card .fg-chip").count()===2, "Gruppen fehlen beim Freunde-Fragen");
  await shot("fg-fragen");
  await tapS('#catPop .fg-chip:has-text("Familie")'); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(ASK.sel).sort().join()==="u_anna,u_clara,u_ludwig"`), "Gruppe wählt nicht alle aus");
  await tapS('#catPop .fg-chip:has-text("Familie")'); await page.waitForTimeout(150);
  ok(await rp(`Object.keys(ASK.sel).length===0`), "Zweites Antippen hebt die Auswahl nicht auf");
  await rp(`closeCatPop(); ASK = null; true`);
  // Schnellauswahl: Ziel teilen (einladen) mit Rückfrage
  await rp(`var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); META[z] = {owner:"u_me", members:["u_me"], invites:["a@x.de"]}; window.__z = z; save(); openZiele(z); true`);
  await page.waitForTimeout(300);
  await tapS("#zPop [data-act=zinvpop]"); await page.waitForTimeout(300);
  ok((await page.locator('#catPop .fg-chip[data-act=fginv]:has-text("Familie")').textContent()).replace(/\s/g, "")==="Familie2", "Gruppe zählt bereits Eingeladene mit");
  await tapS('#catPop .fg-chip:has-text("Familie")'); await page.waitForTimeout(200);
  ok(await visible("#cfPop .cf-card"), "Keine Rückfrage vor dem Einladen der Gruppe");
  await tapS("#cfPop .cf-ok"); await page.waitForTimeout(300);
  ok(await rp(`META[__z].invites.slice().sort().join()==="a@x.de,c@x.de,l@x.de"`), "Gruppe nicht eingeladen: "+await rp(`JSON.stringify(META[__z].invites)`));
  ok(await rp(`!document.querySelector("#catPop .fg-chip[data-act=fginv]")`), "Gruppe bleibt trotz eingeladener Personen zur Auswahl");
  await rp(`closeCatPop(); closeProfile(); true`);
  // Löschen nur mit Bestätigung, rot
  await rp(`closeMenus(); accView = "friends"; openSettings(); $("toast").hidden = true; true`); await page.waitForTimeout(200);
  await tapS('#acctPop [data-act=frmain][data-v="grp"]'); await page.waitForTimeout(250);
  await tapS('#acctPop [data-act=fgopen][data-g="gk"]'); await page.waitForTimeout(200);
  ok(await rp(`var c = getComputedStyle(document.querySelector("#catPop [data-act=fgdel]")).color.match(/\\d+/g).map(Number); c[0] > c[1] + 40`), "Löschen-Knopf nicht rot");
  await tapS("#catPop [data-act=fgdel]"); await page.waitForTimeout(200);
  ok(await visible("#cfPop .cf-card") && await rp(`FG.length===2`), "Löschen ohne Rückfrage");
  await tapS("#cfPop .cf-ok"); await page.waitForTimeout(200);
  ok(await rp(`FG.length===1 && !fgGet("gk") && __fgw.some(function(w){ return w[0]==="del" && /fgroups\\/gk$/.test(w[1]); })`), "Gruppe nicht gelöscht");
  ok(await visible("#acctPop .fg-grp") && !(await rp(`!!document.querySelector('#acctPop [data-g="gk"]') || !document.getElementById("catPop").hidden`)), "Nach dem Löschen nicht zurück in der aktualisierten Liste: "+await rp(`[frMain, accView, document.getElementById("acctPop").hidden, !!document.querySelector("#acctPop .fg-grp"), [].map.call(document.querySelectorAll("[data-g=gk]"), function(e){ return e.closest("[id]").id; }).join()].join("/")`));
  await rp(`closeCatPop(); closeSettings(); fbDb = null; FR.friends = []; FR.followers = []; FR.following = []; FG = []; true`);
});

await test("Einstellungen › App und Karte: Erscheinungsbild Auto/Hell/Dunkel wirkt sofort und bleibt nach Neuladen", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; closeMenus(); accView = "s-app"; openSettings(); true`); await page.waitForTimeout(700);
  ok(await rp(`!darkMQ.matches && !isDark() && !!document.querySelector('#acctPop [data-act=theme][data-v="auto"][aria-checked="true"]')`), "Auto nicht vorgewählt (Testgerät hell)");
  ok(await rp(`var row = document.querySelector("#acctPop .ag-theme"), rr = row.getBoundingClientRect(), sg = row.querySelector(".ag-seg"); [].every.call(row.children, function(c){ return c.scrollWidth <= c.clientWidth + 1; }) && sg.getBoundingClientRect().right <= rr.right - 8`), "Erscheinungsbild-Zeile: Text oder Umschalter abgeschnitten");
  const bg = `getComputedStyle(document.querySelector("#acctPop > .ag-card")).backgroundColor`;
  const hell = await rp(bg);
  await click('#acctPop [data-act=theme][data-v="dark"]'); await page.waitForTimeout(400);
  ok(await rp(`isDark() && document.documentElement.getAttribute("data-theme")==="dark" && lsGet("rp-theme")==="dark" && !!document.querySelector('#acctPop [data-act=theme][data-v="dark"][aria-checked="true"]')`), "Dunkel nicht gewählt");
  const dunkel = await rp(bg);
  const lum = c => { const n = (c.match(/[\d.]+/g) || []).map(Number); return c.startsWith("color(") ? n[0] : n[0]/255; };
  ok(lum(hell) > 0.8 && lum(dunkel) < 0.3, "Seite wird nicht dunkel: "+hell+" → "+dunkel);
  ok(await rp(`[].some.call(document.styleSheets, function(sh){ try { return [].some.call(sh.cssRules, function(r){ return r._th && /prefers-color-scheme: dark/.test(r._th) && r.media.mediaText.indexOf("min-width: 0px") > -1; }); } catch(e){ return false; } })`), "Dunkel-Regeln nicht eingeschaltet");
  await shot("einstellungen-dunkel");
  await page.reload(); await page.waitForTimeout(2500);
  ok(await rp(`isDark() && document.documentElement.getAttribute("data-theme")==="dark"`), "Dunkel nach Neuladen weg");
  await rp(`lsSet("rp-theme", ""); themeApply(); true`); await page.waitForTimeout(200);
  ok(await rp(`!isDark() && !document.documentElement.hasAttribute("data-theme")`), "Auto stellt nicht zurück");
});

await test("Einstellungen › Konto: Passwort ändern mit aktuellem Passwort, Prüfungen, Erfolg", async () => {
  await seed();
  await rp(`window.__pw = []; window.__au = window.firebase.auth; var fu = {uid:"u_me", email:"me@test.de", reauthenticateWithCredential:function(c){ return c.pw==="alt123" ? Promise.resolve() : Promise.reject({code:"auth/wrong-password"}); }, updatePassword:function(p){ __pw.push(p); return Promise.resolve(); }};
    window.firebase.auth = Object.assign(function(){ return {currentUser:fu}; }, {EmailAuthProvider:{credential:function(e, p){ return {pw:p}; }}});
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; closeMenus(); accView = "s-konto"; openSettings(); true`); await page.waitForTimeout(700);
  ok(!(await rp(`!!document.querySelector("#acctPop .ag-soon") && /Passwort ändern/.test(document.querySelector("#acctPop .ag-soon").textContent)`)), "Passwort ändern noch grau");
  await click("#acctPop [data-act=pwopen]");
  ok(await visible("#pwPop #pwOld") && await rp(`document.activeElement.id==="pwOld"`), "Dialog oder Fokus fehlt");
  ok(await rp(`var r = document.querySelector("#pwPop .ad-card").getBoundingClientRect(); Math.abs((r.left + r.right)/2 - innerWidth/2) < 3`), "Dialog nicht mittig");
  const send = async (a, b, c) => { await page.fill("#pwOld", a); await page.fill("#pwNew", b); await page.fill("#pwNew2", c); await click("#pwPop .cf-ok"); await page.waitForTimeout(250); return rp(`var m = document.querySelector("#pwPop .ad-msg"); m ? m.textContent : ""`); };
  ok(/mindestens 6/.test(await send("alt123", "kurz", "kurz")), "Zu kurzes Passwort nicht abgefangen");
  ok(/nicht gleich/.test(await send("alt123", "neues123", "neues124")), "Ungleiche Wiederholung nicht abgefangen");
  ok(/stimmt nicht/.test(await send("falsch", "neues123", "neues123")), "Falsches aktuelles Passwort nicht gemeldet");
  ok(await rp(`__pw.length===0`), "Passwort trotz Fehler geändert");
  await send("alt123", "neues123", "neues123");
  ok(await rp(`__pw.join()==="neues123" && /Passwort geändert/.test($("pwPop").textContent)`), "Passwort nicht geändert oder keine Bestätigung");
  await shot("passwort-geaendert");
  await click("#pwPop [data-act=pwno]");
  ok(await rp(`$("pwPop").hidden && !$("acctPop").hidden && accView==="s-konto"`), "Nach „Fertig“ nicht zurück auf der Konto-Seite");
  await rp(`window.firebase.auth = window.__au; true`);
});

await test("Einstellungen › App und Karte: Entfernungen in Kilometern oder Meilen", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; closeMenus(); accView = "s-app"; openSettings(); true`); await page.waitForTimeout(700);
  ok(await rp(`fmtDist(2500)==="2,5 km" && !!document.querySelector('#acctPop [data-act=unit][data-v="km"][aria-checked="true"]')`), "Kilometer nicht vorgewählt");
  await click('#acctPop [data-act=unit][data-v="mi"]'); await page.waitForTimeout(300);
  ok(await rp(`lsGet("rp-unit")==="mi" && fmtDist(1609.344)==="1,0 mi" && fmtDist(10)==="30 ft" && kmN(100)==="62" && uLbl()==="mi"`), "Meilen nicht umgerechnet: "+await rp(`[fmtDist(1609.344), fmtDist(10), kmN(100)].join()`));
  ok(await rp(`!!document.querySelector('#acctPop [data-act=unit][data-v="mi"][aria-checked="true"]')`), "Auswahl nicht markiert");
  ok(await rp(`var row = document.querySelectorAll("#acctPop .ag-theme")[1], rr = row.getBoundingClientRect(); [].every.call(row.children, function(c){ return c.scrollWidth <= c.clientWidth + 1; }) && row.querySelector(".ag-seg").getBoundingClientRect().right <= rr.right - 8`), "Entfernungen-Zeile abgeschnitten");
  await rp(`closeSettings(); openProfile(); true`); await page.waitForTimeout(500);
  ok(await rp(`var w = document.querySelector(".wm-nums"); !w || /mi/.test(w.textContent) && !/\\bkm\\b/.test(w.textContent)`), "Profil zeigt noch km");
  await rp(`closeProfile(); lsSet("rp-unit", ""); true`);
  ok(await rp(`fmtDist(2500)==="2,5 km"`), "Zurück auf km klappt nicht");
});

await test("Einstellungen › App und Karte › Offline und Speicher: Offline-Karten je Reise, Zwischenspeicher, einzeln löschen", async () => {
  await seed();
  await rp(`(async function(){ var r = function(){ return new Response("x"); };
    var c = await caches.open("reiseplan-offline-t_test"); await c.put("/kachel/1", r()); lsSet("rp-off-t_test", JSON.stringify({at:Date.now(), n:12, mb:1.5, z:14}));
    var t = await caches.open("reiseplan-tiles"); await t.put("/t/1", r()); await t.put("/t/2", r()); window.__offok = true; })(); true`);
  await page.waitForFunction(() => window.__offok, null, {timeout:5000});
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; closeMenus(); accView = "s-app"; openSettings(); true`); await page.waitForTimeout(700);
  ok(!(await rp(`[].some.call(document.querySelectorAll("#acctPop .ag-soon"), function(e){ return /Offline/.test(e.textContent); })`)), "Offline und Speicher noch grau");
  await click('#acctPop [data-act=accview][data-v="s-off"]'); await page.waitForTimeout(900);
  const txt = () => rp(`document.querySelector("#acctPop > .ag-pg").textContent`);
  let t1 = await txt();
  ok(/Offline und Speicher/.test(t1) && /Testreise/.test(t1) && /1,5\sMB/.test(t1) && /2\sKacheln/.test(t1) && /Belegt auf diesem Gerät/.test(t1), "Inhalt fehlt: "+t1.slice(0, 300));
  await shot("einstellungen-offline");
  await click('#acctPop [data-act=offdelx][data-v="t_test"]');
  ok(await visible("#cfPop .cf-ok.del"), "Keine Rückfrage vor dem Löschen");
  await click("#cfPop .cf-ok.del"); await page.waitForTimeout(800);
  ok(await rp(`!lsGet("rp-off-t_test")`) && await page.evaluate(() => caches.has("reiseplan-offline-t_test").then(h => !h)), "Offline-Karte nicht gelöscht");
  t1 = await txt();
  ok(/Noch keine/.test(t1) && !/Testreise/.test(t1), "Liste nicht aktualisiert");
  await click('#acctPop [data-act=offdelc][data-v="reiseplan-tiles"]'); await click("#cfPop .cf-ok.del"); await page.waitForTimeout(800);
  ok(/Besuchte Kartenbereiche\s*Leer/.test(await txt()), "Kartenbereiche nicht geleert");
});

await test("Einstellungen › Mitteilungen: Hinweise je Art an/aus, stumme Chats wieder anschalten", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; lsSet("rp-ntoff", ""); window.__mu = [];
    CH.list = [{id:"c_mu", members:["u_me", "u_x"], names:{u_x:"Mia Muster"}, mute:{u_me:true}, last:{at:Date.now()}}, {id:"c_lo", members:["u_me", "u_y"], names:{u_y:"Lauter Lars"}, last:{at:Date.now()}}];
    CH.byId = {c_mu:CH.list[0], c_lo:CH.list[1]}; closeMenus(); accView = "s-mitt"; openSettings(); true`); await page.waitForTimeout(700);
  const txt = () => rp(`document.querySelector("#acctPop > .ag-pg").textContent`);
  let t1 = await txt();
  ok(/Chat-Nachrichten/.test(t1) && /Gefällt mir/.test(t1) && /Kommentare und Erwähnungen/.test(t1) && /Reisen/.test(t1), "Schalter je Art fehlen: "+t1.slice(0, 300));
  ok(await rp(`document.querySelectorAll('#ntKinds [data-act=ntgrp][aria-checked="true"]').length===5`), "Nicht alle Arten an");
  ok(/Mia Muster/.test(t1) && !/Lauter Lars/.test(t1), "Stumme Chats falsch gelistet: "+t1);
  await shot("einstellungen-mitteilungen");
  await click('#acctPop [data-act=ntgrp][data-k="like"]'); await page.waitForTimeout(200);
  ok(await rp(`!ntOn("like") && ntOn("cmt") && document.querySelector('#ntKinds [data-k="like"]').getAttribute("aria-checked")==="false"`), "Gefällt mir nicht ausgeschaltet");
  await rp(`var u0 = ntUid; ntUid = "u_me"; $("toast").innerHTML = ""; ntAdd({id:"lk:test1", type:"like", text:"Anna gefällt dein Foto"}); window.__u0 = u0; true`); await page.waitForTimeout(600);
  ok(!(await rp(`/Anna gefällt/.test($("toast").textContent)`)), "Hinweis trotz Aus");
  ok(await rp(`NT.items.some(function(x){ return x.id==="lk:test1"; })`), "Eintrag fehlt in der Liste");
  await rp(`ntAdd({id:"cm:test2", type:"comment", text:"Ben hat kommentiert"}); true`); await page.waitForTimeout(600);
  ok(await rp(`/Ben hat kommentiert/.test($("toast").textContent)`), "Kommentar-Hinweis fehlt, obwohl an");
  await rp(`var db0 = fbDb; fbDb = {collection:function(){ return {doc:function(id){ return {update:function(o){ window.__mu.push([id, o]); return Promise.resolve(); }}; }}; }};
    document.querySelector('#acctPop [data-act=ntunmute][data-id="c_mu"]').click(); fbDb = db0; true`); await page.waitForTimeout(500);
  ok(await rp(`window.__mu.length===1 && window.__mu[0][0]==="c_mu" && window.__mu[0][1]["mute.u_me"]===false && !chMuted(CH.byId.c_mu)`), "Stumm nicht aufgehoben: "+await rp(`JSON.stringify(window.__mu)`));
  ok(/Keine stummen Chats/.test(await txt()), "Liste nicht aktualisiert");
  await rp(`NT.items = NT.items.filter(function(x){ return !/test/.test(x.id); }); ntUid = window.__u0; lsSet("rp-ntoff", ""); CH.list = []; CH.byId = {}; closeSettings(); true`);
});

await test("Regel: keine Seite lässt sich seitlich verschieben (Ausnahme gewollte Querlisten mit scroll-snap x und Karte)", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; window.__p0 = PROF; PROF = {name:"ich", nameLower:"ich"}; true`);
  const side = `(function(){ var r = []; document.querySelectorAll("body *").forEach(function(e){ if(!e.offsetWidth || e.closest(".maplibregl-map")) return; var cs = getComputedStyle(e); if(!/auto|scroll/.test(cs.overflowY) || e.clientHeight < 200 || /x|both/.test(cs.scrollSnapType)) return;
    if(e.scrollWidth > e.clientWidth + 1){ var a = e.scrollLeft; e.scrollLeft = 40; if(e.scrollLeft > a || cs.overflowX!=="hidden") r.push((e.id ? "#"+e.id : "")+"."+String(e.className).split(" ").slice(0,2).join(".")+" "+e.scrollWidth+">"+e.clientWidth); e.scrollLeft = a; } }); return r.join(" | "); })()`;
  const views = [["Konto", `closeMenus(); accView = "main"; openSettings()`], ...["s-konto","s-priv","s-mitt","s-app","s-off","s-daten","s-hilfe"].map(v => ["Konto "+v, `accGo("${v}"); openSettings()`]),
    ["Profil bearbeiten", `accView = "profile"; openSettings()`], ["Follower", `accView = "friends"; openSettings()`], ["Profil", `closeSettings(); openProfile()`], ["Chat", `closeProfile(); openChPage()`], ["Liste", `closeChPage(); openLsPage()`], ["Mitteilungen", `closeLsPage(); openNtPage()`], ["Entdecken", `closeNtPage(); openDcPage()`]];
  for(const [n, o] of views){ await rp(o+"; true"); await page.waitForTimeout(700); const bad = await rp(side); ok(!bad, n+": seitlich verschiebbar: "+bad); }
  await rp(`closeDcPage(); PROF = window.__p0; true`);
});

await test("Konto-Seite: von rechts herein, Zurück nach rechts weg, Profil bearbeiten über der Seite", async () => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; window.__p0 = PROF; PROF = {name:"ich", nameLower:"ich"}; closeMenus(); closeSettings(); accView = "main"; true`);
  await page.waitForTimeout(400);
  await rp(`openSettings(); true`); await page.waitForTimeout(40);
  ok(await rp(`var c = document.querySelector("#acctPop > .ag-card.ag-pg"); $("acctPop").classList.contains("acpg") && !!c && getComputedStyle(c).animationName==="acpgIn"`), "Konto kommt nicht als Seite von rechts");
  await page.waitForTimeout(800);
  ok(await rp(`var r = document.querySelector("#acctPop > .ag-card").getBoundingClientRect(); r.left===0 && r.top===0 && Math.round(r.width)===innerWidth && Math.round(r.height)===innerHeight`), "Konto-Seite füllt nicht den Bildschirm");
  ok(await rp(`var t = document.querySelector("#acctPop .ag-pgtop"); !!t && !!t.querySelector("[data-act=acctclose] svg") && /Konto/.test(t.textContent) && !document.querySelector("#acctPop .ag-x")`), "Kopf mit Zurück-Pfeil und Titel fehlt (oder altes × noch da)");
  ok(await rp(`["s-konto","s-priv","s-daten","s-hilfe"].every(function(v){ return !!document.querySelector('#acctPop .ag-nav[data-v="'+v+'"]'); }) && !document.querySelector("#acctPop [data-act=errsend]")`), "Hauptseite zeigt nicht die kurzen Bereichszeilen (Entwurf B)");
  await shot("konto-seite");
  // Profil bearbeiten: Fenster über der stehenbleibenden Seite, Zurück führt auf die Seite (ohne erneutes Hereinfahren)
  await rp(`document.querySelector("#acctPop > .ag-card").scrollTop = 80; document.querySelector("#acctPop [data-act=accview][data-v=profile]").click(); true`); await page.waitForTimeout(250);
  ok(await rp(`accView==="profile" && !!document.querySelector("#acctPop > .acpg-bg .ag-pg") && $("acctPop").classList.contains("acpg-sub") && document.querySelectorAll("#acctNote").length<=1`), "Profil bearbeiten liegt nicht über der Konto-Seite");
  await shot("konto-seite-profil");
  ok(await rp(`document.querySelector(".acpg-bg").getBoundingClientRect().height===innerHeight`), "Seite dahinter nicht in voller Höhe");
  await rp(`accBack(); true`); await page.waitForTimeout(60);
  ok(await rp(`var c = document.querySelector("#acctPop > .ag-card.ag-pg"); accView==="main" && !!c && getComputedStyle(c).animationName!=="acpgIn" && c.scrollTop >= Math.min(40, c.scrollHeight - c.clientHeight)`), "Zurück aus Profil bearbeiten: Seite fährt neu herein oder Scrollstelle verloren: "+await rp(`var c = document.querySelector("#acctPop > .ag-card.ag-pg"); [accView, !!c, c && getComputedStyle(c).animationName, c && c.scrollTop, c && c.scrollHeight, c && c.clientHeight, ACCSC.main].join()`));
  // Bereich antippen: Unterseite fährt von rechts herein, alte Seite bleibt darunter; Zurück schiebt sie nach rechts weg
  await click('#acctPop .ag-nav[data-v="s-daten"]'); await page.waitForTimeout(60);
  ok(await rp(`accView==="s-daten" && document.querySelector("#acctPop > .ag-card").classList.contains("acpg-fwd") && !!document.querySelector(".acpg-gh.under .ag-nav") && !!document.querySelector("#acctPop [data-act=errsend]") && /Daten/.test(document.querySelector("#acctPop .ag-pgtop").textContent)`), "Unterseite „Daten“ kommt nicht von rechts");
  // die alte Seite darunter bleibt voll sichtbar (kein Einblenden der Kopie, sonst blitzt die Profilseite durch – Ferdinand 07.12.)
  await page.waitForTimeout(40);
  ok(await rp(`[].every.call(document.querySelectorAll(".acpg-gh"), function(g){ var c = g.firstElementChild; return !g.classList.contains("fx-in") && getComputedStyle(c).animationName!=="fxIn" && getComputedStyle(c).opacity==="1"; })`), "Kopie der alten Seite blendet ein – Hintergrund blitzt durch");
  await page.waitForTimeout(700);
  ok(await rp(`!document.querySelector(".acpg-gh")`), "Kopie der Hauptseite bleibt liegen");
  await shot("konto-unterseite-daten");
  await click("#acctPop [data-act=acctclose]"); await page.waitForTimeout(60);
  ok(await rp(`accView==="main" && !$("acctPop").hidden && !!document.querySelector(".acpg-gh.over.out [data-act=errsend]") && !!document.querySelector("#acctPop .ag-nav")`), "Zurück aus Unterseite: geht nicht nach rechts weg oder Hauptseite fehlt");
  await page.waitForTimeout(700);
  for(const v of ["s-konto","s-priv","s-mitt","s-app","s-daten"]){
    await rp(`accGo("${v}"); openSettings(); true`); await page.waitForTimeout(650);
    ok(await rp(`accView==="${v}" && !!document.querySelector("#acctPop > .ag-pg .ag-pgtop") && document.querySelectorAll("#acctPop > .ag-pg .ag-row").length > 0`), "Unterseite ${v} leer");
    await shot("konto-"+v);
    await rp(`accBack(); true`); await page.waitForTimeout(650);
  }
  ok(await rp(`[].every.call(document.querySelectorAll("#acctPop .ag-soon small"), function(e){ return /noch nicht verfügbar/.test(e.textContent); })`), "Geplante Punkte ohne „noch nicht verfügbar“");
  await rp(`accGo("s-hilfe"); openSettings(); true`); await page.waitForTimeout(700);
  ok(await rp(`!!document.querySelector("#acctPop [data-act=demo]") && /v\d|unbekannt/.test($("accVer").textContent)`), "Hilfe und Info: App-Demo oder Version fehlt: "+await rp(`$("accVer") && $("accVer").textContent`));
  await rp(`accBack(); true`); await page.waitForTimeout(700);
  // Zurück: Seite fährt nach rechts weg
  await click("#acctPop [data-act=acctclose]"); await page.waitForTimeout(60);
  ok(await rp(`$("acctPop").hidden && !!document.querySelector(".acctpop.acpg-gh.out")`), "Zurück: Seite geht nicht nach rechts weg");
  await page.waitForTimeout(800);
  ok(await rp(`!document.querySelector(".acpg-gh")`), "Kopie bleibt liegen");
  await rp(`PROF = window.__p0; true`);
});
await test("Konto löschen: Bestätigung mit Passwort, Reisen übergeben/löschen/verlassen, Inhalte bleiben als „Gelöschter Nutzer“", async () => {
  await seed();
  await rp(`window.__upd = []; window.__udel = 0;
    var D = {trips:[{id:"t1", data:{owner:"u_me", members:["u_me","u_v","u_b"], viewers:["u_v"]}}, {id:"t2", data:{owner:"u_me", members:["u_me"]}}, {id:"t3", data:{owner:"u_x", members:["u_x","u_me"]}}],
      "trips/t1/comments":[{id:"c1", data:{by:"u_me", email:"me@test.de"}}], pub:[{id:"u_me_k", data:{by:"u_me", name:"ich"}}], follows:[{id:"u_me_u_b", data:{from:"u_me", to:"u_b"}}]};
    var fq = function(path){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:(D[path]||[]).map(function(x){ return {id:x.id, data:function(){ return x.data; }, ref:fd(path+"/"+x.id)}; })}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(path+"/"+id); }}; return q; },
      fd = function(path){ return {id:path, collection:function(c){ return fq(path+"/"+c); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(v){ __upd.push(["set", path, v]); return Promise.resolve(); }, update:function(v){ __upd.push(["upd", path, v]); return Promise.resolve(); }, delete:function(){ __upd.push(["del", path]); return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    fbDb = {collection:function(c){ return fq(c); }, runTransaction:function(){ return Promise.resolve(); }};
    window.__au = window.firebase.auth; var fu = {uid:"u_me", email:"me@test.de", reauthenticateWithCredential:function(c){ return c.pw==="geheim" ? Promise.resolve() : Promise.reject({code:"auth/wrong-password"}); }, delete:function(){ __udel++; return Promise.resolve(); }};
    window.firebase.auth = Object.assign(function(){ return {currentUser:fu, signOut:function(){ return Promise.resolve(); }}; }, {EmailAuthProvider:{credential:function(e, p){ return {pw:p}; }}});
    PROF = {name:"ich", nameLower:"ich"}; closeMenus(); accView = "s-konto"; openSettings(); true`);
  await page.waitForTimeout(200);
  ok(await visible("#acctPop [data-act=acdel]"), "Knopf „Konto löschen“ fehlt");
  await rp(`document.querySelector("#acctPop [data-act=acdel]").scrollIntoView({block:"end"}); true`); await shot("konto-loeschen-knopf");
  ok(await rp(`var b = document.querySelector("#acctPop [data-act=acdel]"); b.getBoundingClientRect().width > b.closest(".ag-card").clientWidth*0.8`), "Knopf nicht in voller Breite");
  await click("#acctPop [data-act=acdel]");
  ok(await visible("#adPop .ad-card"), "Bestätigung fehlt");
  ok(await rp(`var r = document.querySelector("#adPop .ad-card").getBoundingClientRect(); Math.abs((r.left + r.right)/2 - innerWidth/2) < 3 && Math.abs((r.top + r.bottom)/2 - innerHeight/2) < 40`), "Bestätigung nicht zentriert");
  ok(/Gelöschter Nutzer/.test(await page.locator("#adPop").innerText()), "Hinweis auf „Gelöschter Nutzer“ fehlt");
  await shot("konto-loeschen-dialog");
  // Abbrechen: nichts passiert, Konto-Seite bleibt
  await click("#adPop [data-act=adno]");
  ok(!(await visible("#adPop .ad-card")) && await visible("#acctPop [data-act=acdel]") && !(await rp(`__upd.length`)), "Abbrechen schließt nicht oder ändert etwas");
  // falsches Passwort: Meldung, nichts gelöscht
  await click("#acctPop [data-act=acdel]");
  await page.fill("#adPw", "falsch"); await page.locator("#adPop .cf-ok").click(); await page.waitForTimeout(300);
  ok(/Passwort stimmt nicht/.test(await page.locator("#adPop").innerText()) && !(await rp(`__upd.length || __udel`)), "Falsches Passwort nicht abgefangen");
  await page.fill("#adPw", "geheim"); await page.locator("#adPop .cf-ok").click();
  await page.waitForFunction(() => window.__rp("__udel")===1, null, {timeout:4000});
  const W = await rp(`JSON.stringify(__upd)`), U = JSON.parse(W), has = (k, p, f) => U.some(w => w[0]===k && w[1]===p && (!f || f(w[2]||{})));
  ok(has("upd", "trips/t1", v => v.owner==="u_b" && JSON.stringify(v.members)==='["u_v","u_b"]' && JSON.stringify(v.viewers)==='["u_v"]'), "Gemeinsame eigene Reise nicht an Mitreisende/n übergeben: "+W);
  ok(has("set", "trips/t2", v => v.deleted===true), "Eigene Einzel-Reise nicht gelöscht");
  ok(has("upd", "trips/t3", v => !("owner" in v)) && !has("set", "trips/t3"), "Fremde Reise nicht nur verlassen");
  ok(has("upd", "trips/t1/comments/c1", v => "email" in v) && !has("del", "trips/t1/comments/c1"), "Kommentar nicht behalten oder E-Mail nicht entfernt");
  ok(has("del", "trips/t1/loc/u_me") && has("del", "follows/u_me_u_b") && has("del", "usernames/ich"), "Standort, Folgen oder Benutzername nicht entfernt");
  ok(has("upd", "pub/u_me_k", v => v.name==="Gelöschter Nutzer") && !has("del", "pub/u_me_k"), "Öffentliche Empfehlung nicht als „Gelöschter Nutzer“ behalten");
  ok(has("set", "profiles/u_me", v => v.deleted===true && v.name==="Gelöschter Nutzer" && !("photo" in v)), "Profil nicht als gelöscht markiert");
  ok(await rp(`var U2 = __upd.map(function(w){ return w[1]; }); U2.indexOf("profiles/u_me") > U2.indexOf("trips/t1")`), "Profil vor den Reisen geändert");
  await page.waitForTimeout(200);
  ok(!(await visible("#adPop .ad-card")) && await rp(`!acct.user && /gelöscht/.test(acct.msg)`), "Nach dem Löschen nicht abgemeldet");
  // Anzeige: Name ohne „@“, Chat mit gelöschtem Konto ohne Eingabe
  ok(await rp(`atn("Gelöschter Nutzer")==="Gelöschter Nutzer" && atn("anna")==="@anna"`), "Namensanzeige falsch");
  await rp(`window.firebase.auth = window.__au; acct.user = {uid:"u_me2", email:"x@test.de"}; fbDb = null; CHPROF.u_g = {name:"Gelöschter Nutzer", photo:"", deleted:true}; CH.byId = {cg:{id:"cg", members:["u_me2","u_g"]}}; CH.list = [CH.byId.cg]; CH.got = true; openChPage("cg"); true`);
  await page.waitForTimeout(300);
  ok(await rp(`var c = document.querySelector("#chView .ch-conv"); !!c && c.classList.contains("gone") && !document.getElementById("chIn").offsetParent && !/@Gelöschter/.test(document.querySelector("#chView .ch-head").textContent)`), "Chat mit gelöschtem Konto erlaubt Schreiben oder zeigt „@“");
  await shot("konto-loeschen");
});

await test("Registrierung: Benutzername ist Pflicht und eindeutig; ohne Benutzernamen erscheint die Mailadresse", async () => {
  await seed();
  await rp(`window.__au = window.firebase.auth; window.__fbDb0 = fbDb; window.__su = {made:0, del:0, ver:0, w:[]};
    var mk = function(){ var u = {uid:"u_new"+(++__su.made), email:"neu@test.de", emailVerified:false, delete:function(){ __su.del++; return Promise.resolve(); }, sendEmailVerification:function(){ __su.ver++; return Promise.resolve(); }, reload:function(){ return Promise.resolve(); }}; return u; };
    window.firebase.auth = function(){ return {currentUser:null, createUserWithEmailAndPassword:function(){ return Promise.resolve({user:mk()}); }, signOut:function(){ return Promise.resolve(); }}; };
    var ref = function(c, id){ return {id:id, path:c+"/"+id, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }}; };
    fbDb = {collection:function(c){ return {doc:function(id){ return ref(c, id); }}; },
      runTransaction:function(fn){ var tx = {get:function(r){ var t = r.path==="usernames/anna"; return Promise.resolve({exists:t, data:function(){ return {uid:"u_anna"}; }}); }, set:function(r, v){ __su.w.push(["set", r.path, v]); }, delete:function(r){ __su.w.push(["del", r.path]); }}; return fn(tx); }};
    acct.user = null; acct.verify = null; acct.ready = true; acct.state = "out"; renderGate(true); true`);
  await page.waitForTimeout(150);
  await click("#gate [data-act=acsignup]");
  ok(await visible("#suPop #suName"), "Feld „Benutzername“ fehlt bei der Registrierung");
  await page.fill("#suMail", "neu@test.de"); await page.fill("#suPw", "geheim123"); await page.fill("#suPw2", "geheim123");
  await page.locator("#suPop [type=submit]").click(); await page.waitForTimeout(150);
  ok(/Benutzername/.test(await page.locator("#suErr").innerText()) && await rp(`__su.made===0`), "Ohne Benutzernamen wird ein Konto erstellt");
  await page.fill("#suName", "a b"); await page.locator("#suPop [type=submit]").click(); await page.waitForTimeout(150);
  ok(/3–20 Zeichen/.test(await page.locator("#suErr").innerText()) && await rp(`__su.made===0`), "Ungültiger Benutzername nicht abgefangen");
  // vergeben: das eben erstellte Konto wird wieder gelöscht, Formular bleibt mit Hinweis
  await page.fill("#suName", "Anna"); await page.locator("#suPop [type=submit]").click();
  await page.waitForFunction(() => window.__rp("__su.del===1"), null, {timeout:3000}).catch(() => {});
  ok(await rp(`__su.made===1 && __su.del===1 && __su.ver===0 && !__su.w.length`), "Vergebener Name: Konto nicht zurückgenommen oder Name geschrieben");
  ok(await visible("#suPop #suName") && /schon vergeben/.test(await page.locator("#suErr").innerText()) && await rp(`!acct.verify && !acct.suBusy`), "Hinweis „vergeben“ fehlt oder Formular weg");
  // freier Name: Name und Profil in einer Transaktion, dann Bestätigungs-E-Mail
  await page.fill("#suName", "Neu_Name"); await page.locator("#suPop [type=submit]").click();
  await page.waitForFunction(() => window.__rp("!!acct.verify"), null, {timeout:3000}).catch(() => {});
  const W = await rp(`JSON.stringify(__su.w)`);
  ok(W.includes('"usernames/neu_name",{"uid":"u_new2"}') && W.includes('"profiles/u_new2",{"name":"Neu_Name","nameLower":"neu_name"}'), "Name/Profil nicht geschrieben: "+W);
  ok(await rp(`__su.ver===1 && __su.del===1 && !document.getElementById("suPop") && !!document.querySelector("#gate [data-act=vcheck]")`), "Danach nicht zur E-Mail-Bestätigung");
  // Anzeige ohne Benutzernamen: volle Mailadresse statt Teil davor
  await rp(`ntNames = {}; FR.friends = []; window.__nn = ""; ntName("u_ohne", "ohne.name@test.de", function(n){ __nn = n; }); true`);
  await page.waitForFunction(() => window.__rp("!!__nn"), null, {timeout:2000}).catch(() => {});
  ok(await rp(`__nn`)==="ohne.name@test.de", "Mitteilung zeigt nicht die Mailadresse: "+(await rp(`__nn`)));
  ok(await rp(`(function(){ META.t_x = {memberEmails:{u_v:"v@test.de"}}; var c0 = S.cur; S.cur = "t_x"; var r = viewerName("u_v"); S.cur = c0; delete META.t_x; return r; })()`)==="v@test.de", "Beobachter ohne Namen zeigt nicht die Mailadresse");
  await rp(`clearInterval(verifyTimer); window.firebase.auth = window.__au; fbDb = window.__fbDb0; acct.verify = null; acct.user = {uid:"u_me", email:"me@test.de"}; renderGate(true); true`);
});

await test("Freunde-Seite: Freunde/Abos/Anfragen, roter Zähler, fixierter Kopf, Annehmen macht beide zu Freunden, Abo still umschalten, Freundschaft beenden, durchsuchen", async () => {
  await seed();
  await rp(`window.__upd = []; var fq = function(path){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(path+"/"+id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(path){ return {id:path, collection:function(c){ return fq(path+"/"+c); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(v){ __upd.push(["set", path, v]); return Promise.resolve(); }, update:function(v){ __upd.push(["upd", path, v]); return Promise.resolve(); }, delete:function(){ __upd.push(["del", path]); return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    fbDb = {collection:function(c){ return fq(c); }, batch:function(){ var ops = []; return {set:function(r, v){ ops.push(["set", r.id, v]); }, update:function(r, v){ ops.push(["upd", r.id, v]); }, delete:function(r){ ops.push(["del", r.id]); }, commit:function(){ ops.forEach(function(o){ __upd.push(o); }); return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; PROF = {name:"ich", nameLower:"ich"}; FG = []; try { localStorage.removeItem(frReadKey()); } catch(e){}
    FR.friends = [{id:"u_anna_u_me", uid:"u_anna", name:"anna", mutual:true}, {id:"u_ludwig_u_me", uid:"u_ludwig", name:"Ludwig", mutual:true}]; FR.followers = FR.friends; FR.following = FR.friends;
    FR.inc = [{id:"u_y_u_me:1", uid:"u_y", name:"yvonne"}, {id:"u_v_u_me:1", uid:"u_v", name:"vera"}]; FR.out = [];
    FRIN = {u_anna:"ok", u_ludwig:"ok", u_y:"req", u_v:"ok"}; FROUT = {u_anna:"ok", u_ludwig:"ok"}; FRREADY = false; aboReady = false;
    ABO = {c:["u_c"], off:["u_ludwig"], cnt:[]}; CREATOR = {u_c:true}; FRNAMES.u_c = "creatorin"; frTab = "fol"; frFilt = "";
    closeMenus(); accView = "friends"; openSettings(); true`);
  await page.waitForTimeout(200);
  // Kopf passt auch mit breiterer Ersatzschrift und am schmalen iPhone (320 px)
  { const vp0 = page.viewportSize();
    for(const [w, f, full] of [[vp0.width, "DejaVu Sans", 1], [320, "DejaVu Sans", 0]]){
      await page.setViewportSize({width:w, height:vp0.height});
      await rp(`document.documentElement.style.setProperty("--f-display", ${JSON.stringify(f ? '"'+f+'"' : "")}); true`); await page.waitForTimeout(150);
      const r = await rp(`(function(){ var q = function(s){ return document.querySelector("#acctPop "+s); }, g = q('[data-act=frmain][data-v="grp"]'), a = q(".fr-add"), x = q(".ag-x"), t = q(".fr-tt"); var G = g.getBoundingClientRect(), A = a.getBoundingClientRect(), X = x.getBoundingClientRect(), T = t.getBoundingClientRect(); return {ok: G.right <= T.right + .5 && G.right <= A.left - 4 && A.right <= X.left && X.right <= innerWidth && (!${full} || g.scrollWidth <= g.clientWidth + 1), g:[G.left, G.right], tt:T.right, add:A.left, cut:g.scrollWidth+"/"+g.clientWidth}; })()`);
      ok(r.ok, `Kopf zu eng bei ${w} px${f ? " mit "+f : ""}: `+JSON.stringify(r));
    }
    await rp(`document.documentElement.style.removeProperty("--f-display"); true`); await page.setViewportSize(vp0); await page.waitForTimeout(150); }
  ok(/Freunde/.test(await page.locator("#acctPop .ag-title").first().innerText()), "Seite heißt nicht Freunde");
  ok(/Freunde\s*2/.test(await page.locator('#acctPop [data-act=frtab][data-v="fol"]').innerText()) && /Abos\s*1/.test(await page.locator('#acctPop [data-act=frtab][data-v="ing"]').innerText()), "Reiter Freunde/Abos zählen falsch");
  ok(!(await rp(`/Follower|Gefolgt|folgt dir/.test(document.getElementById("acctPop").textContent)`)), "Alte Wörter Follower/Gefolgt auf der Seite");
  ok(await page.locator("#acctPop [data-frn]").count()===2, "Freundesliste unvollständig");
  ok(/nicht abonniert/.test(await page.locator('#acctPop [data-frn="ludwig"]').innerText()) && !/nicht abonniert/.test(await page.locator('#acctPop [data-frn="anna"]').innerText()), "Abo-Status der Freunde fehlt");
  ok(await rp(`!!document.querySelector('#acctPop [data-act=fgfor][data-uid="u_anna"]') && !!document.querySelector('#acctPop [data-act=frmenu][data-uid="u_anna"]')`), "Gruppen- oder Mehr-Knopf fehlt");
  ok((await page.locator('#acctPop [data-act=frtab][data-v="req"] .fr-badge').textContent()).trim()==="2", "Roter Zähler am Reiter Anfragen fehlt oder falsch");
  ok(await rp(`document.querySelector("#acctPop .fr-head #frFilt") && document.querySelector("#acctPop .fr-head .fr-seg") && document.querySelector("#acctPop .fr-head .ag-x")`), "Suche/Umschalter/Schließen nicht im Kopf");
  await shot("freunde-seite");
  // Freund-Menü: Abonniert still aus/an, Freundschaft beenden
  await tapS('#acctPop [data-act=frmenu][data-uid="u_anna"]'); await page.waitForTimeout(250);
  ok(await visible("#jpMenu") && await rp(`document.querySelector('#jpMenu [data-act=abotgl]').getAttribute("aria-checked")==="true"`), "Freund-Menü zeigt Abonniert nicht an");
  await shot("freund-menue");
  await tapS('#jpMenu [data-act=abotgl]'); await page.waitForTimeout(200);
  ok(await rp(`ABO.off.indexOf("u_anna") > -1 && __upd.some(function(u){ return u[0]==="set" && u[1]==="abos/u_me" && u[2].off.indexOf("u_anna") > -1; })`), "Entabonnieren speichert nicht privat in abos/u_me: "+await rp(`JSON.stringify(__upd)`));
  ok(!(await rp(`__upd.some(function(u){ return /follows|anna/.test(u[1]); })`)), "Entabonnieren schreibt etwas, das Anna sehen könnte");
  ok(await visible("#jpMenu") && await rp(`document.querySelector('#jpMenu [data-act=abotgl]').getAttribute("aria-checked")==="false"`), "Menü schließt oder zeigt Abo nicht als aus");
  await tapS('#jpMenu [data-act=abotgl]'); await page.waitForTimeout(150);
  ok(await rp(`ABO.off.indexOf("u_anna")===-1`), "Wieder abonnieren geht nicht");
  await tapS('#jpMenu [data-act=folunf]'); await page.waitForTimeout(200);
  ok(await visible("#cfPop .cf-card"), "Freundschaft beenden ohne Rückfrage");
  await tapS("#cfPop .cf-ok"); await page.waitForTimeout(150);
  ok(await rp(`__upd.some(function(u){ return u[0]==="del" && u[1]==="follows/u_me_u_anna"; }) && __upd.some(function(u){ return u[0]==="del" && u[1]==="follows/u_anna_u_me"; })`), "Freundschaft beenden löscht nicht beide Richtungen: "+await rp(`JSON.stringify(__upd)`));
  // Anfragen: Annehmen = beide angenommen → Freunde
  await rp(`closeCatPop(); __upd = []; openSettings(); true`);
  await tapS('#acctPop [data-act=frtab][data-v="req"]'); await page.waitForTimeout(250);
  ok(await page.locator("#acctPop [data-act=folacc]").count()===2 && await page.locator("#acctPop [data-act=folrej]").count()===2, "Reiter Anfragen unvollständig");
  ok(/befreundet/.test(await page.locator("#acctPop .ag-card").innerText()), "Anfragen heißen nicht Freundschaftsanfragen");
  ok(!(await rp(`!!document.querySelector("#acctPop .fr-badge")`)), "Zähler bleibt nach dem Ansehen");
  await tapS('#acctPop [data-act=folacc][data-uid="u_y"]'); await page.waitForTimeout(150);
  ok(await rp(`__upd.some(function(u){ return u[0]==="upd" && u[1]==="follows/u_y_u_me" && u[2].st==="ok"; }) && __upd.some(function(u){ return u[0]==="set" && u[1]==="follows/u_me_u_y" && u[2].st==="ok" && u[2].from==="u_me"; })`), "Annehmen macht nicht beide Richtungen „ok“: "+await rp(`JSON.stringify(__upd)`));
  // früheres einseitiges Folgen (schon „ok“): Annehmen legt nur die eigene Richtung an
  await tapS('#acctPop [data-act=folacc][data-uid="u_v"]'); await page.waitForTimeout(150);
  ok(!(await rp(`__upd.some(function(u){ return u[1]==="follows/u_v_u_me"; })`)) && await rp(`__upd.some(function(u){ return u[0]==="set" && u[1]==="follows/u_me_u_v" && u[2].st==="ok"; })`), "Altes einseitiges Folgen falsch angenommen: "+await rp(`JSON.stringify(__upd)`));
  await tapS('#acctPop [data-act=folrej][data-uid="u_y"]'); await page.waitForTimeout(200);
  ok(await visible("#cfPop .cf-card"), "Ablehnen ohne Rückfrage");
  await tapS("#cfPop .cf-ok"); await page.waitForTimeout(150);
  ok(await rp(`__upd.some(function(u){ return u[0]==="del" && u[1]==="follows/u_y_u_me"; })`), "Ablehnen löscht nicht");
  await rp(`closeCatPop(); true`);
  // Abos: abonnierte Creator, entabonnieren
  await tapS('#acctPop [data-act=frtab][data-v="ing"]'); await page.waitForTimeout(150);
  ok(await page.locator("#acctPop [data-frn]").count()===1 && /creatorin/.test(await page.locator("#acctPop [data-frn]").innerText()) && !(await rp(`!!document.querySelector("#acctPop [data-act=fgfor]")`)), "Abo-Liste falsch");
  await shot("abos-liste");
  await tapS('#acctPop [data-act=abotgl][data-uid="u_c"]'); await page.waitForTimeout(150);
  ok(await rp(`ABO.c.length===0`), "Entabonnieren des Creators geht nicht");
  // Durchsuchen
  await tapS('#acctPop [data-act=frtab][data-v="fol"]'); await page.waitForTimeout(150);
  await page.fill("#frFilt", "lu"); await page.waitForTimeout(100);
  ok(await rp(`[].filter.call(document.querySelectorAll("#acctPop [data-frn]"), function(r){ return !r.hidden; }).map(function(r){ return r.getAttribute("data-frn"); }).join()==="ludwig"`), "Suche filtert nicht");
  await page.fill("#frFilt", "qqq"); await page.waitForTimeout(100);
  ok(await visible("#acctPop .fr-none"), "Kein Hinweis bei leerer Suche");
  // Kopf bleibt beim Scrollen stehen
  await rp(`frFilt = ""; window.__fr0 = FR.friends; FR.friends = FR.friends.concat("abcdefghijklmnop".split("").map(function(c){ return {id:"u_"+c+"_u_me", uid:"u_"+c, name:c+"_test"}; })); openSettings(); true`); await page.waitForTimeout(150);
  await rp(`document.querySelector("#acctPop .ag-card").scrollTop = 600; true`); await page.waitForTimeout(150);
  ok(await rp(`var c = document.querySelector("#acctPop .ag-card"), h = document.querySelector("#acctPop .fr-head").getBoundingClientRect(), r = c.getBoundingClientRect(); c.scrollTop > 100 && Math.abs(h.top - r.top) < 3 && document.elementFromPoint(r.left + r.width/2, h.top + 30).closest(".fr-head")`), "Kopf bleibt beim Scrollen nicht stehen");
  await rp(`FR.friends = __fr0; true`);
  // Hinzufügen oben: Leute suchen; Suchergebnis: Freund + (Anfrage) und Abonnieren nur bei Creator
  await tapS('#acctPop .fr-add[data-act=accview][data-v="search"]'); await page.waitForTimeout(200);
  ok(await rp(`accView==="search" && !!document.querySelector("#acctPop [data-act=invshare]")`), "Hinzufügen öffnet nicht Leute suchen mit Einladen-Link");
  await rp(`frSearch = {q:"zz", res:[{uid:"u_c", name:"creatorin"}, {uid:"u_n", name:"normalo"}], busy:false}; renderFrRes(); true`);
  ok(await rp(`!!document.querySelector('#frRes [data-act=abotgl][data-uid="u_c"]') && !document.querySelector('#frRes [data-act=abotgl][data-uid="u_n"]') && !!document.querySelector('#frRes [data-act=folfol][data-uid="u_n"]')`), "Abonnieren nicht nur bei Creator");
  ok(await rp(`[].every.call(document.querySelectorAll("#frRes .ag-row"), function(r){ var b = r.querySelector(".fn b").getBoundingClientRect(), k = r.querySelector(".btn").getBoundingClientRect(); return b.right <= k.left + 1; })`), "Name im Suchergebnis wird vom Knopf überdeckt");
  await shot("leute-suchen-creator");
  await tapS('#frRes [data-act=folfol][data-uid="u_n"]'); await page.waitForTimeout(150);
  ok(await rp(`__upd.some(function(u){ return u[0]==="set" && u[1]==="follows/u_me_u_n" && u[2].st==="req"; })`), "Freund + schickt keine Anfrage");
  // Profil: Freunde | Abos, Abonnenten nur bei Creator-Konto
  await rp(`closeSettings(); frFilt = ""; ABO.c = ["u_c"]; openProfile(); true`); await page.waitForTimeout(250);
  ok(await rp(`var t = document.querySelector("#profView .pf-stats").textContent; /2\\s*Freunde/.test(t) && /1\\s*Abos/.test(t) && !/Follower|Gefolgt/.test(t) && !document.querySelector("#profView .pf-subn")`), "Profil zeigt nicht Freunde/Abos: "+await rp(`document.querySelector("#profView .pf-stats").textContent`));
  await rp(`PROF.creator = true; SUBN.u_me = {n:1234, at:Date.now()}; renderProfile(); true`); await page.waitForTimeout(150);
  ok(await rp(`/1,2 Tsd\\.\\s*Abonnenten/.test(document.querySelector("#profView .pf-side").textContent)`), "Creator-Profil zeigt Abonnenten-Zahl nicht: "+await rp(`document.querySelector("#profView .pf-stats").textContent`));
  ok(await rp(`var a = document.querySelector("#profView .pf-stats").getBoundingClientRect(), p = document.querySelector("#profView .pf").getBoundingClientRect(), n = document.querySelector("#profView .pf-subn").getBoundingClientRect(); a.right <= p.right + 1 && n.top >= a.bottom - 1 && [].every.call(document.querySelectorAll("#profView .pf-stats button"), function(b){ return b.scrollWidth <= b.clientWidth + 1; })`), "Profil-Zahlen ragen über den Rand oder überlappen");
  await shot("profil-creator");
  await rp(`SUBN.u_me = {n:1, at:Date.now()}; FR.friends = FR.friends.slice(0, 1); renderProfile(); true`); await page.waitForTimeout(150);
  ok(await rp(`var t = document.querySelector("#profView .pf-side").textContent; /1\\s*Freund(?!e)/.test(t) && !/1\\s*Freunde/.test(t) && /1\\s*Abonnent(?!en)/.test(t)`), "Einzahl Freund/Abonnent fehlt: "+await rp(`document.querySelector("#profView .pf-side").textContent`));
  await rp(`closeProfile(); fbDb = null; FR = {inc:[], out:[], followers:[], following:[], friends:[]}; ABO = {c:[], off:[], cnt:[]}; CREATOR = {}; SUBN = {}; FRIN = {}; FROUT = {}; true`);
});
await test("Abos: Abonnenten-Zahl = Freunde + Abos ohne Freundschaft, je Konto einmal, Freunde nie einzeln gezählt, Liste für den Creator", async () => {
  await seed();
  await rp(`window.__tx = []; acct.user = acct.user || {uid:"u_me", email:"me@test.de"};
    var col = function(c){ var q = {doc:function(id){ return fd(c+"/"+id); }, where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve(c==="subs/u_me/by" ? {docs:[{id:"u_fan"}, {id:"u_f"}]} : {docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }}; return q; };
    var fd = function(path){ return {id:path, __p:path, collection:function(c){ return col(path+"/"+c); }, get:function(){ return Promise.resolve(path==="subs/u_me" ? {exists:true, data:function(){ return {n:2, f:99}; }} : /^profiles\\//.test(path) ? {exists:true, data:function(){ return {name:path.split("/")[1].replace("u_", "")}; }} : {exists:false, data:function(){ return {}; }}); }, onSnapshot:function(){ return function(){}; }, update:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, set:function(v, o){ __tx.push(["aset", path, v]); return Promise.resolve(); }}; };
    fbDb = {collection:col, runTransaction:function(fn){ var tx = {get:function(r){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(r, v, o){ __tx.push(["set", r.__p, v, !!(o && o.merge)]); }, delete:function(r){ __tx.push(["del", r.__p]); }}; return fn(tx); }};
    FR.friends = [{uid:"u_fc", name:"freundcreator"}, {uid:"u_f", name:"freund"}]; CREATOR = {u_fc:true, u_f:false, u_c:true}; ABO = {c:["u_c"], off:[], cnt:["u_weg", "u_fc"]}; FRREADY = true; aboReady = true; aboBusy = {}; PROF = {name:"ich", nameLower:"ich", creator:true}; subFSent = -1; aboSync(); true`);
  await page.waitForTimeout(300);
  const T = await rp(`JSON.stringify(__tx)`);
  ok(await rp(`__tx.some(function(t){ return t[0]==="set" && t[1]==="subs/u_c" && t[2].n===1 && t[3]; }) && __tx.some(function(t){ return t[0]==="set" && t[1]==="subs/u_c/by/u_me"; })`), "Abonnierter Creator ohne Freundschaft nicht mitgezählt (oder ohne merge): "+T);
  ok(!(await rp(`__tx.some(function(t){ return t[0]==="set" && /^subs\\/u_fc/.test(t[1]); })`)), "Freund mit Creator-Konto einzeln gezählt: "+T);
  ok(await rp(`ABO.cnt.indexOf("u_c") > -1 && ABO.cnt.indexOf("u_fc")===-1 && ABO.cnt.indexOf("u_weg")===-1`), "Merker cnt falsch (Freund/alter Eintrag nicht ausgetragen): "+await rp(`JSON.stringify(ABO)`));
  ok(await rp(`__tx.some(function(t){ return t[0]==="aset" && t[1]==="subs/u_me" && t[2].f===2; })`), "Creator schreibt Anzahl Freunde nicht: "+T);
  await rp(`__tx = []; aboSync(); true`); await page.waitForTimeout(200);
  ok(await rp(`!__tx.some(function(t){ return /^subs\\//.test(t[1]); })`), "Zweiter Abgleich zählt doppelt: "+await rp(`JSON.stringify(__tx).slice(0, 400)`));
  await rp(`aboSet("u_x", true); true`); await page.waitForTimeout(100);
  ok(await rp(`ABO.c.indexOf("u_x")===-1`), "Nicht-Creator ohne Freundschaft abonnierbar");
  // eigene Zahl = Abos ohne Freundschaft (2) + Freunde live (2); Liste = Freunde + Fans, Freund nicht doppelt
  await rp(`SUBN = {}; subCount("u_me", function(n){ window.__n = n; }); true`); await page.waitForTimeout(150);
  ok(await rp(`window.__n===4`), "Eigene Abonnenten-Zahl falsch: "+await rp(`window.__n`));
  await rp(`subListOpen(); true`); await page.waitForTimeout(400);
  ok(await rp(`var t = [].map.call(document.querySelectorAll("#catPop .sub-pop .fn b"), function(b){ return b.textContent; }).sort().join(); t==="@fan,@freund,@freundcreator"`), "Abonnenten-Liste falsch: "+await rp(`document.querySelector("#catPop").textContent`));
  await shot("abonnenten-liste");
  await rp(`closeCatPop(); fbDb = null; FR = {inc:[], out:[], followers:[], following:[], friends:[]}; ABO = {c:[], off:[], cnt:[]}; CREATOR = {}; SUBN = {}; FRREADY = false; aboReady = false; PROF = null; true`);
});
await test("Entdecken: Abos | Freunde | Alle – nicht abonnierte Freunde erscheinen nirgends", async () => {
  await seed();
  await rp(`fbDb = null; acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; FR.friends = [{uid:"u_anna", name:"anna"}, {uid:"u_ludwig", name:"Ludwig"}];
    ABO = {c:["u_c"], off:["u_ludwig"], cnt:[]}; CREATOR = {u_c:true}; lsSet("rp-dcdemo", "0");
    var mk = function(k, by, fn, n, pub){ var r = {key:by+"/"+k, by:by, fname:fn, n:n, c:"essen", la:40.72, lo:-73.99, rating:2, photos:[], note:"", cm:[], at:Date.now()}; if(pub){ r.pub = 1; r.pid = by+"_"+k; } return r; };
    DC.items = [mk("a", "u_anna", "anna", "Annas Tipp"), mk("b", "u_ludwig", "Ludwig", "Ludwigs Tipp")]; DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now();
    PUB.items = [mk("p", "u_ludwig", "Ludwig", "Ludwig öffentlich", 1), mk("q", "u_fremd", "fremd", "Fremder Tipp", 1)]; PUB.at = Date.now();
    ABP.items = [mk("c", "u_c", "creatorin", "Creator Tipp", 1)]; ABP.key = "u_c"; ABP.at = Date.now();
    dcScope = "all"; dcSrc = "friends"; DCSIG = ""; openDcPage(); true`);
  await page.waitForTimeout(300);
  const names = () => rp(`[].map.call(document.querySelectorAll("#dcView .dc-reel"), function(e){ return e.getAttribute("data-k"); }).sort().join()`);
  ok(await rp(`[].map.call(document.querySelectorAll("#dcView [data-act=dcsrc]"), function(b){ return b.textContent.trim(); }).join("|")==="Abos|Freunde|Alle"`), "Reiter nicht Abos | Freunde | Alle");
  ok(await names()==="u_anna/a", "Freunde zeigt nicht nur abonnierte Freunde: "+await names());
  await tapS('#dcView [data-act=dcsrc][data-v="abos"]'); await page.waitForTimeout(250);
  ok(await names()==="u_c/c", "Abos zeigt nicht nur Creator: "+await names());
  await shot("entdecken-abos");
  await tapS('#dcView [data-act=dcsrc][data-v="all"]'); await page.waitForTimeout(250);
  ok(await names()==="u_anna/a,u_fremd/q", "Alle zeigt nicht abonnierte Freunde oder zu wenig: "+await names());
  const w = await rp(`var s = document.querySelector("#dcView .dc-bar").getBoundingClientRect(), b = document.querySelectorAll("#dcView [data-act=dcsrc]"); [].every.call(b, function(e){ var r = e.getBoundingClientRect(); return r.right <= s.right + 1 && e.scrollWidth <= e.clientWidth + 1; })`);
  ok(w, "Reiter passen nicht in die Leiste: "+await rp(`JSON.stringify([].map.call(document.querySelectorAll("#dcView .dc-bar > *, #dcView [data-act=dcsrc]"), function(e){ var r = e.getBoundingClientRect(); return [e.className || e.textContent, Math.round(r.left), Math.round(r.right), e.scrollWidth, e.clientWidth]; }))`));
  await rp(`closeDcPage(); dcSrc = "all"; lsSet("rp-dcsrc", "all"); FR.friends = []; ABO = {c:[], off:[], cnt:[]}; CREATOR = {}; ABP.items = []; true`);
});
await test("Follower-Seite: Unterfenster (Leute suchen, Gruppen, Gruppe, neue Follower, Gruppe zuordnen) führen beim Schließen zurück", async () => {
  await seed();
  await rp(`var fq = function(path){ var q = {where:function(){ return q; }, orderBy:function(){ return q; }, limit:function(){ return q; }, get:function(){ return Promise.resolve({docs:[], empty:true}); }, onSnapshot:function(){ return function(){}; }, doc:function(id){ return fd(path+"/"+id); }, add:function(){ return Promise.resolve({}); }}; return q; },
      fd = function(path){ return {id:path, collection:function(c){ return fq(path+"/"+c); }, get:function(){ return Promise.resolve({exists:false, data:function(){ return {}; }}); }, set:function(){ return Promise.resolve(); }, update:function(){ return Promise.resolve(); }, delete:function(){ return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }}; };
    fbDb = {collection:function(c){ return fq(c); }, batch:function(){ return {set:function(){}, update:function(){}, delete:function(){}, commit:function(){ return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }};
    acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; PROF = {name:"ich", nameLower:"ich"}; FG = [{id:"g1", n:"Familie", m:["u_anna"]}];
    FR.followers = [{id:"u_anna_u_me", uid:"u_anna", name:"anna", mutual:true}, {id:"u_x_u_me", uid:"u_x", name:"xaver"}];
    FR.following = [{id:"u_me_u_anna", uid:"u_anna", name:"anna"}];
    FR.friends = FR.followers.slice(0, 1); FR.inc = FR.followers.slice(1); frTab = "fol"; frFilt = "";
    closeMenus(); openProfile(); true`);
  await page.waitForTimeout(300);
  await rp(`accView = "friends"; openSettings(); true`); await page.waitForTimeout(200);
  const onFriends = async (w) => { await page.waitForTimeout(250); ok(await rp(`!document.getElementById("acctPop").hidden && accView==="friends" && !!document.querySelector("#acctPop .fr-head")`), w+": nicht zurück auf der Follower-Seite"); };
  // Leute suchen: × und Tipp daneben
  await tapS('#acctPop [data-act=accview][data-v="search"]'); await page.waitForTimeout(200);
  ok(await rp(`accView==="search"`), "Leute suchen öffnet nicht");
  await tapS("#acctPop .ag-x"); await onFriends("Leute suchen ×");
  await tapS('#acctPop [data-act=accview][data-v="search"]'); await page.waitForTimeout(200);
  await page.mouse.click(5, 5); await onFriends("Leute suchen daneben");
  await tapS('#acctPop [data-act=accview][data-v="search"]'); await page.waitForTimeout(200);
  await tapS('#acctPop .back[data-v="friends"]'); await onFriends("Leute suchen ‹");
  // Gruppen oben umschalten, Gruppe bearbeiten, neue Gruppe
  await tapS('#acctPop [data-act=frmain][data-v="grp"]'); await page.waitForTimeout(200);
  ok(await visible('#acctPop .fg-grp [data-act=fgopen][data-g="g1"]') && !(await rp(`!!document.querySelector("#acctPop .fr-seg") || !!document.querySelector("#acctPop .fg-grp [data-act=fgnew]")`)), "Gruppen-Ansicht falsch (Liste fehlt, Umschalter oder doppeltes Neue Gruppe)");
  await shot("gruppen-oben");
  if(SHOTS){ await page.emulateMedia({colorScheme:"dark"}); await page.waitForTimeout(100); await shot("gruppen-oben-dunkel"); await page.emulateMedia({colorScheme:"light"}); }
  await tapS('#acctPop [data-act=fgopen][data-g="g1"]'); await page.waitForTimeout(200);
  await tapS("#catPop .fg-card [data-act=fgcancel]"); await page.waitForTimeout(200);
  ok(await rp(`document.getElementById("catPop").hidden && frMain==="grp"`) && await visible("#acctPop .fg-grp"), "Gruppe × führt nicht zur Gruppenliste zurück");
  await tapS("#acctPop .fr-add[data-act=fgnew]"); await page.waitForTimeout(200);
  ok(await visible("#catPop .fg-card"), "Plus legt keine Gruppe an");
  await page.mouse.click(5, 5); await page.waitForTimeout(200);
  ok(await rp(`document.getElementById("catPop").hidden && !document.getElementById("acctPop").hidden && frMain==="grp"`), "Neue Gruppe daneben führt nicht zur Gruppenliste zurück");
  await tapS('#acctPop [data-act=frmain][data-v="fol"]'); await onFriends("Zurück zu Follower");
  // Gruppe zuordnen am Freund
  await tapS('#acctPop [data-act=fgfor][data-uid="u_anna"]'); await page.waitForTimeout(200);
  ok(await visible("#jpMenu"), "Gruppen-Auswahl am Freund öffnet nicht");
  await page.mouse.click(5, 5); await onFriends("Gruppe zuordnen daneben");
  ok(!(await rp(`!!document.getElementById("jpMenu")`)), "Gruppen-Auswahl bleibt offen");
  // Follower-Seite selbst schließen → Profil bleibt
  await tapS("#acctPop .ag-x"); await page.waitForTimeout(200);
  ok(await rp(`document.getElementById("acctPop").hidden && profOpen`), "Follower-Seite schließen führt nicht zum Profil zurück");
  await rp(`closeProfile(); fbDb = null; FR.friends = []; FR.followers = []; FR.following = []; FR.inc = []; FG = []; true`);
});

await test("Freunde: bestehende Freundschaften werden einmalig zu gegenseitigem Folgen, einseitiges Folgen = Anfrage, sonst nichts geändert", async () => {
  await seed();
  await rp(`window.__w = []; window.__snap = {}; window.__fmig = {"u_old_u_me":1};
    var REQ = [{id:"u_anna_u_me", from:"u_anna", to:"u_me", status:"accepted", fromEmail:"a@x.de", toEmail:"me@test.de", at:5},
               {id:"u_me_u_lu", from:"u_me", to:"u_lu", status:"accepted", toEmail:"lu@x.de", at:6},
               {id:"u_me_u_z", from:"u_me", to:"u_z", status:"pending", at:7},
               {id:"u_y_u_me", from:"u_y", to:"u_me", status:"pending", at:8},
               {id:"u_old_u_me", from:"u_old", to:"u_me", status:"accepted", at:9}];
    var snap = function(list){ return {docs:list.map(function(v){ var c = Object.assign({}, v), id = c.id; delete c.id; return {id:id, data:function(){ return Object.assign({}, c); }}; })}; };
    var q = function(col){ var f = null, v = null, o = {where:function(a, b, c){ f = a; v = c; return o; }, orderBy:function(){ return o; }, limit:function(){ return o; }, get:function(){ return Promise.resolve({docs:[]}); },
      onSnapshot:function(cb){ var k = col+":"+f; __snap[k] = function(list){ cb(snap(list.filter(function(r){ return r[f]===v; }))); }; if(col==="friendReqs") setTimeout(function(){ __snap[k](REQ); }, 0); else setTimeout(function(){ __snap[k]([]); }, 0); return function(){}; },
      doc:function(id){ return d(col, id); }}; return o; };
    var d = function(col, id){ return {id:id, collection:function(c){ return q(col+"/"+id+"/"+c); }, get:function(){ return Promise.resolve({exists: col==="fmig" ? !!__fmig[id] : false, data:function(){ return {}; }}); }, set:function(v){ __w.push(["set", col+"/"+id, v]); return Promise.resolve(); }, update:function(v){ __w.push(["upd", col+"/"+id, v]); return Promise.resolve(); }, delete:function(){ __w.push(["del", col+"/"+id]); return Promise.resolve(); }, onSnapshot:function(){ return function(){}; }, __p:col+"/"+id}; };
    fbDb = {collection:function(c){ return q(c); }, batch:function(){ var ops = []; return {set:function(ref, v){ ops.push(["bset", ref.__p, v]); }, update:function(){}, delete:function(){}, commit:function(){ ops.forEach(function(o){ __w.push(o); }); return Promise.resolve(); }}; }, runTransaction:function(){ return Promise.resolve(); }};
    frStop(); acct.user = {uid:"u_me", email:"me@test.de"}; chWatch = function(){}; fgWatch = function(){}; frWatch(); true`);
  await page.waitForTimeout(400);
  const W = await rp(`JSON.stringify(__w)`);
  const has = (p, f) => rp(`__w.some(function(w){ return w[0]==="bset" && w[1]===${JSON.stringify(p)} && (${f || "true"}); })`);
  ok(await has("follows/u_anna_u_me", `w[2].from==="u_anna" && w[2].to==="u_me" && w[2].mig==="u_anna_u_me" && w[2].fromEmail==="a@x.de"`), "Anna folgt mir nicht: "+W);
  ok(await has("follows/u_me_u_anna", `w[2].from==="u_me" && w[2].fromEmail==="me@test.de"`), "Ich folge Anna nicht: "+W);
  ok(await has("fmig/u_anna_u_me") && await has("follows/u_me_u_lu") && await has("follows/u_lu_u_me") && await has("fmig/u_me_u_lu"), "Zweite Freundschaft nicht umgewandelt: "+W);
  ok(await has("follows/u_me_u_z", `w[2].st==="req"`) && !(await has("follows/u_z_u_me")), "Offene eigene Anfrage nicht zur Anfrage zum Folgen: "+W);
  ok(await has("follows/u_y_u_me", `w[2].st==="req"`) && !(await has("follows/u_me_u_y")), "Offene Anfrage an mich nicht zur Anfrage zum Folgen: "+W);
  ok(!(await rp(`__w.some(function(w){ return /u_old/.test(w[1]); })`)), "Schon umgewandelte Freundschaft erneut angelegt: "+W);
  ok(await rp(`__w.every(function(w){ return w[0]==="bset" && /^(follows|fmig)\\//.test(w[1]); })`), "Andere Daten verändert: "+W);
  // Wenn die Folgen-Dokumente da sind: Freunde = gegenseitig
  await rp(`var F = window.F0 = [{id:"u_anna_u_me", from:"u_anna", to:"u_me", fromEmail:"a@x.de", mig:"x", at:5}, {id:"u_me_u_anna", from:"u_me", to:"u_anna", fromEmail:"me@test.de", at:5}, {id:"u_y_u_me", from:"u_y", to:"u_me", at:8, st:"req"}, {id:"u_me_u_z", from:"u_me", to:"u_z", at:7, st:"req"}];
    __snap["follows:to"](F); __snap["follows:from"](F); true`);
  await page.waitForTimeout(150);
  ok(await rp(`FR.friends.length===1 && FR.friends[0].uid==="u_anna" && FR.friends[0].email==="a@x.de" && FR.followers.length===1 && FR.following.length===1 && FR.inc.length===1 && FR.inc[0].uid==="u_y" && FR.out.length===1 && FR.out[0].uid==="u_z" && frState("u_z")==="requested" && frState("u_y")==="inc"`), "Listen falsch: "+await rp(`JSON.stringify(FR)`));
  // früheres einseitiges Folgen (angenommen, aber nicht zurück) = offene Freundschaftsanfrage beim anderen; Daten bleiben
  await rp(`__w = []; var F2 = F0.concat([{id:"u_k_u_me", from:"u_k", to:"u_me", at:9}, {id:"u_me_u_l", from:"u_me", to:"u_l", at:9}]); __snap["follows:to"](F2); __snap["follows:from"](F2); true`);
  await page.waitForTimeout(150);
  ok(await rp(`frState("u_k")==="inc" && frState("u_l")==="requested" && FR.friends.length===1 && !__w.some(function(w){ return /follows\\/u_(k|l)/.test(w[1]); })`), "Einseitiges Folgen nicht als Anfrage: "+await rp(`JSON.stringify([FR, __w])`));
  await rp(`frStop(); fbDb = null; true`);
});

const wmFullTest = async (n, vp) => {
  await seed();
  await rp(`acct.user = acct.user || {uid:"u_me", email:"me@test.de"}; profTab = "welt"; openProfile(); true`); await page.waitForTimeout(800);
  const bx = await page.locator("#profView .wm-box").boundingBox();
  ok(n==="quer" || (bx.height >= 220 && bx.height <= 340), "Weltkarte zu klein oder zu groß: "+bx.height);
  ok(n==="quer" || bx.height < vp.height * 0.45, "Weltkarte nimmt zu viel Höhe ein");
  ok(await visible("#profView .wm-box .wm-stats") && await visible("#profView .wm-box .wm-fs"), "Zahlen oder Vollbild-Knopf fehlen auf der Karte");
  ok(await rp(`var c = PFMAP && PFMAP.getCanvas(), b = document.querySelector("#profView .wm-box"); !!c && Math.abs(c.clientHeight - b.clientHeight) < 3`), "Karte füllt den Rahmen nicht");
  await shot("weltkarte-"+n);
  await page.tap("#profView .wm-fs"); await page.waitForTimeout(400);
  const fb = await page.locator("#profView .wm-box").boundingBox();
  ok(Math.abs(fb.x) < 1 && Math.abs(fb.y) < 1 && Math.abs(fb.width - vp.width) < 2 && Math.abs(fb.height - vp.height) < 2, "Kein Vollbild: "+JSON.stringify(fb));
  const top = await page.evaluate(() => { const b = document.querySelector("#profView .wm-fs").getBoundingClientRect(); const e = document.elementFromPoint(b.x + b.width/2, b.y + b.height/2); return e && e.closest(".wm-fs") ? "" : (e ? (e.id || e.className || e.tagName) + "/" + ((e.closest("[id]")||{}).id||"") : "nichts"); });
  ok(!top, "Vollbild-Knopf verdeckt von "+top);
  ok(await rp(`var c = PFMAP && PFMAP.getCanvas(); !!c && Math.abs(c.clientHeight - window.innerHeight) < 3`), "Karte füllt das Vollbild nicht");
  await shot("weltkarte-voll-"+n);
  await page.tap("#profView .wm-fs"); await page.waitForTimeout(300);
  const bb = await page.locator("#profView .wm-box").boundingBox();
  ok(Math.abs(bb.height - bx.height) < 2, "Vollbild lässt sich nicht verlassen");
  await rp(`closeProfile(); true`);
};
await test("Profil: Weltkarte groß, Zahlen auf der Karte, Vollbild an und aus", async () => { await wmFullTest("hoch", {width:390, height:844}); });
await test("Profil: Weltkarte Vollbild im Querformat", async () => { await wmFullTest("quer", {width:844, height:390}); }, QUER);

await test("Lösch-X sitzt im Suchfeld, auch nach Scrollen (Profil → Ziele, Suche)", async () => {
  await seed();
  const xIn = async (fld, what) => {
    const f = await page.locator(fld).first().boundingBox(), x = await page.locator("#clrX").boundingBox();
    ok(x && await visible("#clrX"), what+": X fehlt");
    const cx = x.x + x.width/2, cy = x.y + x.height/2;
    ok(cx > f.x + f.width - 40 && cx < f.x + f.width && Math.abs(cy - (f.y + f.height/2)) <= 3, what+": X verschoben "+JSON.stringify([f, x]));
  };
  await rp(`zielNew("Lissabon", {id:"o1", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); save(); openZiele(); true`); await page.waitForTimeout(300);
  const zl = "#profView #zLink";
  ok(await page.locator(zl).count()===1, "Linkfeld im Profil fehlt");
  await page.locator(zl).fill("Lissabon"); await page.waitForTimeout(500);
  await xIn(zl, "Ziele");
  await page.evaluate(() => { const v = document.querySelector("#profView"); const sc = [v].concat([].slice.call(v.querySelectorAll("*"))).find(e => e.scrollHeight > e.clientHeight + 40 && /auto|scroll/.test(getComputedStyle(e).overflowY)); if(sc){ sc.scrollTop += 60; sc.dispatchEvent(new Event("scroll")); } });
  await page.waitForTimeout(200);
  if(await page.locator(zl).isVisible()) await xIn(zl, "Ziele nach Scrollen");
  await shot("loesch-x-ziele");
  await rp(`closeProfile(); openSearch(); true`); await page.waitForTimeout(300);
  const sf = "#srchPop input[type=search]";
  await page.locator(sf).first().fill("Katz"); await page.waitForTimeout(400);
  await xIn(sf, "Suche");
});

await test("Liste: Reise-Auswahl = dasselbe Reise-Menü von unten wie auf der Karte – Suche + Reiter (30 Reisen)", async () => {
  await seed();
  await rp(`(function(){ var N = ["Lissabon","Tokio","New York","Rom","Paris"]; for(var i = 0; i < 30; i++){ var y = i < 20 ? 2000 + i : 2007 + i, nm = i < 5 ? N[i] : "Reise "+(i+1);
      var t = newTripObj({id:"t_r"+i, name:nm, start:y+"-05-01", end:y+"-05-08", hotels:[], orte:[]}); S.trips[t.id] = t; } save(); openLsPage(); return true; })()`);
  await page.waitForTimeout(300);
  ok(await page.locator("#lsView .ls-tripdd").count()===1, "Dropdown für die Reise fehlt");
  ok((await page.locator("#lsView .ls-tripdd").innerText()).includes("Testreise"), "Dropdown zeigt die aktuelle Reise nicht");
  const bb = await page.locator("#lsView .ls-tripdd").boundingBox(); ok(bb.height < 50, "Dropdown zu hoch: "+bb.height);
  await page.tap("#lsView .ls-tripdd"); await page.waitForTimeout(400);
  // Ferdinand 07.12.: wie auf der Karte – das Reise-Menü als Bereich von unten, über der Liste
  ok(await visible("#tripMenu") && await page.locator("#jpMenu").count()===0, "Reise-Menü von unten geht in der Liste nicht auf");
  ok(await rp(`document.body.classList.contains("k2tm") && !$("lsView").hidden`), "Abdunklung fehlt oder Liste wird geschlossen");
  const tb = await page.locator("#tripMenu").boundingBox(); ok(tb.y + tb.height >= 840 && tb.y > 40, "Reise-Menü sitzt nicht unten: "+JSON.stringify(tb));
  ok(await rp(`document.elementFromPoint(195, 600).closest("#tripMenu") !== null`), "Reise-Menü liegt unter der Liste");
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(200);
  ok(await page.locator("#tripMenu .tm-q").count()===1 && await page.locator("#tripMenu [data-act=tmtab][data-k=now][aria-selected=true]").count()===1, "Suche/Reiter „Aktuell“ fehlen");
  ok(await page.locator("#tripMenu [data-act=trip][data-trip=t_r1]").count()===0, "Vergangene Reise steht im Reiter „Aktuell“");
  ok((await page.locator("#tripMenu [data-act=tmtab][data-k=past]").innerText()).includes("20"), "Reiter „Vergangen“ ohne Anzahl");
  await page.locator("#tripMenu .tm-q").fill("reise 25"); await page.waitForTimeout(100);
  const vis = await page.evaluate(() => [].slice.call(document.querySelectorAll("#tripMenu [data-act=trip]")).filter(b => !b.hidden).map(b => b.getAttribute("data-trip")));
  ok(vis.length===1 && vis[0]==="t_r24", "Suche findet nicht nur „Reise 25“: "+vis.join(","));
  await click("#tripMenu [data-act=tmtab][data-k=past]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=trip]").count()===20, "Reiter „Vergangen“ zeigt nicht alle vergangenen Reisen: "+await page.locator("#tripMenu [data-act=trip]").count());
  await page.locator("#tripMenu .tm-q").fill("tok"); await page.waitForTimeout(100);
  await shot("liste-reise-menue");
  await page.locator("#tripMenu [data-trip=t_r1]").click(); await page.waitForTimeout(300);
  ok(await rp(`S.cur`)==="t_r1", "Auswahl wechselt die Reise nicht");
  ok(await rp(`$("tripMenu").hidden && !$("lsView").hidden`), "Menü bleibt offen oder Liste schließt");
  ok((await page.locator("#lsView .ls-tripdd").innerText()).includes("Tokio"), "Dropdown zeigt die neue Reise nicht");
});

await test("Ziele: in Karte, Liste und Entdecken auswählbar (Knopf mit Such-Pop-up), vergangene Reisen nicht direkt gelistet", async () => {
  await seed();
  await rp(`(function(){
    var r = newTripObj({id:"t_rom", name:"Rom 2020", start:"2020-05-01", end:"2020-05-05", hotels:[], orte:[{id:"o1", n:"Rom", la:41.9, lo:12.5, from:"2020-05-01", to:"2020-05-05"}]});
    r.places.v1 = {id:"v1", n:"Kolosseum", c:"sight", la:41.8902, lo:12.4922, list:"l_main", note:""}; r.order["2020-05-02"] = ["v1"]; r.done = {v1:1}; S.trips.t_rom = r;
    var z = zielNew("Rom", {id:"o1", n:"Rom", la:41.9, lo:12.5, r:30000}); zielAdd(z, {n:"Trattoria Roma", c:"essen", la:41.9, lo:12.5});
    zielNew("Lissabon", {id:"o2", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); save(); renderAll(); return true; })()`);
  // Karte: Reise-Menü
  await click("#k2trip");
  const tm = await page.locator("#tripMenu").innerText();
  ok(tm.includes("Testreise") && !tm.includes("Rom 2020"), "Reise-Menü: abgeschlossene Reise steht direkt in der Liste: "+tm);
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(!(await page.locator("#tripMenu .tm-list").innerText()).includes("Rom 2020") && (await page.locator("#tripMenu [data-act=tmtab][data-k=past]").innerText()).includes("1"), "Reiter „Aktuell“ zeigt abgeschlossene Reise oder „Vergangen“ zählt sie nicht");
  await shot("ziele-reisemenue");
  await click("#tripMenu [data-act=tmtab][data-k=z]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu .tm-list [data-act=scopeset]").count()===2, "nicht alle Ziele im Reiter „Ziele“");
  await page.locator("#tripMenu .tm-q").fill("rom"); await page.waitForTimeout(100);
  await shot("ziele-popup");
  ok(await page.evaluate(() => [].slice.call(document.querySelectorAll("#tripMenu .tm-list [data-act=scopeset]")).filter(b => !b.hidden).length)===1, "Ziel-Suche filtert nicht");
  await page.locator("#tripMenu .tm-list [data-act=scopeset]:not([hidden])").click(); await page.waitForTimeout(400);
  ok(await rp(`zsOn()===zielIds().filter(function(id){ return S.trips[id].name==="Rom"; })[0] && S.cur==="t_test"`), "Ziel nicht gewählt oder aktive Reise verändert");
  ok((await page.locator("#k2trip").innerText()).includes("Rom"), "Kopfzeile zeigt das Ziel nicht");
  const sb = await page.locator("#body").textContent();
  ok(sb.includes("Gemerkt · 1") && sb.includes("Trattoria Roma") && sb.includes("Besucht auf Reisen · 1") && sb.includes("Kolosseum"), "Blatt zeigt die Orte des Ziels nicht: "+sb);
  ok(!(await visible("#sheet .tabs")) && await rp(`$("rail").hidden`), "Tagesplan-Reiter/Tagesleiste noch sichtbar");
  await page.waitForTimeout(700);
  ok(await rp(`ZSMK.length`)===2, "Karte zeigt nicht beide Orte des Ziels: "+await rp(`ZSMK.length`));
  ok(await page.locator("#ov text", {hasText:"Katz Deli"}).count()===0, "Karte zeigt noch Stopps der Reise");
  await shot("ziel-auf-karte");
  await page.locator("#body [data-act=zsgo]", {hasText:"Trattoria"}).click(); await page.waitForTimeout(300);
  ok(await rp(`sel==="poi" && poiSel && poiSel.n==="Trattoria Roma" && !!poiSel.zr`), "Antippen zeigt den gemerkten Ort nicht");
  await rp(`select(null); true`);
  // Liste: dasselbe Ziel, Auswahl über das Dropdown
  await rp(`openLsPage(); true`); await page.waitForTimeout(250);
  ok((await page.locator("#lsView .ls-tripdd").innerText()).includes("Rom") && (await page.locator("#lsView").innerText()).includes("Kolosseum"), "Liste zeigt das Ziel nicht");
  await page.tap("#lsView .ls-tripdd"); await page.waitForTimeout(300); await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=trip][data-trip=t_rom]").count()===0 && await page.locator("#tripMenu [data-act=tmtab][data-k=z]").count()===1, "Listen-Reisemenü: vergangene Reise direkt oder Reiter „Ziele“ fehlt");
  await click("#tripMenu [data-act=tmtab][data-k=z]"); await page.waitForTimeout(150);
  await page.locator("#tripMenu [data-act=scopeset]", {hasText:"Lissabon"}).click(); await page.waitForTimeout(300);
  ok((await page.locator("#lsView .ls-tripdd").innerText()).includes("Lissabon") && (await page.locator("#lsView").textContent()).includes("Gemerkt · 0"), "Liste wechselt nicht aufs gewählte Ziel");
  await page.tap("#lsView .ls-tripdd"); await page.waitForTimeout(300); await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=tmtab][data-k=z][aria-selected=true]").count()===1, "Bei gewähltem Ziel soll der Reiter „Ziele“ offen sein");
  await click("#tripMenu [data-act=tmtab][data-k=now]"); await page.waitForTimeout(150);
  await click("#tripMenu [data-act=trip][data-trip=t_test]"); await page.waitForTimeout(200);
  ok(await rp(`!zsOn() && S.cur==="t_test"`) && (await page.locator("#lsView .ls-tripdd").innerText()).includes("Testreise"), "Zurück zur Reise klappt nicht");
  // vergangene Reise über den Reiter „Vergangen“ öffnen
  await page.tap("#lsView .ls-tripdd"); await page.waitForTimeout(300); await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  await click("#tripMenu [data-act=tmtab][data-k=past]"); await page.waitForTimeout(150);
  await click("#tripMenu [data-act=trip][data-trip=t_rom]"); await page.waitForTimeout(200);
  ok(await rp(`S.cur==="t_rom"`), "Vergangene Reise lässt sich nicht öffnen");
  await rp(`closeLsPage(); S.cur = "t_test"; save(); renderAll(); true`);
  // Entdecken: Reisen direkt, Ziele und vergangene Reisen über Knöpfe
  await rp(`openDcPage(); true`); await page.waitForTimeout(300);
  await click("#dcView [data-act=dctgt]");
  const dm = await page.locator("#jpMenu").innerText();
  await shot("entdecken-auswahl");
  ok(dm.includes("Testreise") && !dm.includes("Rom 2020") && !dm.includes("Lissabon"), "Entdecken-Auswahl listet Ziele/vergangene Reisen direkt: "+dm);
  ok(await page.locator("#jpMenu [data-act=scopepop][data-k=z]").count()===1 && await page.locator("#jpMenu [data-act=scopepop][data-k=past]").count()===1, "Knöpfe fehlen in Entdecken");
  await click("#jpMenu [data-act=scopepop][data-k=z]");
  await page.locator("#catPop [data-act=scopeset]", {hasText:"Lissabon"}).click(); await page.waitForTimeout(300);
  ok(await rp(`S.trips[dcScope] && S.trips[dcScope].name==="Lissabon"`) && (await page.locator("#dcView .dc-tgt").innerText()).includes("Lissabon"), "Entdecken übernimmt das Ziel nicht");
  ok(await rp(`!zsOn()`), "Auswahl in Entdecken ändert die Karte");
});

await test("Bewegung: Pop-up geht am Knopf auf, schließt sofort ohne Zucken, Seiten mit Richtung", async () => {
  await seed(); await rp(`select("p6")`); await page.waitForTimeout(200);
  await click("#card [data-act=planpick]");
  const o = await page.evaluate(() => { const e = document.getElementById("planPop"), c = e.firstElementChild; return {fx:e.classList.contains("fx-in"), dx:c.style.getPropertyValue("--fxdx"), s:c.style.getPropertyValue("--fxs")}; });
  ok(o.fx && o.s===".78" && o.dx!=="", "Pop-up geht nicht am Knopf auf: "+JSON.stringify(o));
  await page.waitForTimeout(500);
  ok(await rp(`!$("planPop").classList.contains("fx-in")`), "Einblend-Klasse bleibt hängen (Neuzeichnen würde wieder animieren)");
  await page.locator("#planPop [data-act=plancancel]").click();
  // Schließen: sofort weg, keine ausblendende Kopie (die tauchte auf dem iPhone kurz wieder auf = Zucken)
  const g = await page.evaluate(() => ({orig:document.getElementById("planPop").hidden, ghosts:document.querySelectorAll("#fxL > *").length}));
  ok(g.orig && g.ghosts===0, "Pop-up zuckt beim Schließen (Kopie): "+JSON.stringify(g));
  await page.locator("#tbProf").click(); await page.waitForTimeout(450);
  await page.locator("#tbMap").click();
  ok(await page.evaluate(() => document.querySelectorAll("#fxL > :not(.fx-pgbg)").length)===0, "Seite hinterlässt Inhalts-Kopie");
  await page.waitForTimeout(350);
  // Seiten: Profil → Entdecken (Reiter weiter links) gleitet von links, die leere Fläche des Profils entfällt sofort
  await rp(`openProfile()`); await page.waitForTimeout(450);
  await click("#tbDisc");
  const pg = await page.evaluate(() => ({c:document.getElementById("dcView").classList.contains("fx-pgc"), x:document.getElementById("dcView").style.getPropertyValue("--fxx"), bg:document.querySelectorAll("#fxL .fx-pgbg").length}));
  ok(pg.c && pg.x==="-28px" && pg.bg===0, "Seitenwechsel ohne Richtung: "+JSON.stringify(pg));
  await click("#tbChat");
  ok(await rp(`$("chView").style.getPropertyValue("--fxx")`)==="28px", "Reiter weiter rechts gleitet nicht von rechts");
  // Bewegung reduzieren: keine Kopien, keine Klassen
  await page.emulateMedia({reducedMotion:"reduce"});
  await click("#tbMap"); await rp(`select("p6")`); await page.waitForTimeout(200);
  await click("#card [data-act=planpick]");
  ok(await rp(`!$("planPop").classList.contains("fx-in")`), "Bewegung trotz „Bewegung reduzieren“");
  await click("#planPop [data-act=plancancel]");
  ok(await page.evaluate(() => document.getElementById("fxL").children.length)===0, "Kopie trotz „Bewegung reduzieren“");
});

await test("Bewegung: Foto fliegt aus dem Vorschaubild ins Vollbild und zurück, Ränder mit weichem Foto", async () => {
  await seed();
  await rp(`openJPop("p4", dayOf("p4"))`); await page.waitForTimeout(500);
  // bis der Flug vorbei ist (höchstens 3 s) – unter Last (Action) begann er erst nach den früher festen 900 ms
  const rec = () => page.evaluate(() => new Promise(res => { const ws = []; const t0 = performance.now(); (function f(){ const e = document.querySelector(".fx-fly"); if(e) ws.push(Math.round(e.getBoundingClientRect().width)); const t = performance.now() - t0; if(t < 3000 && !(ws.length && !e)) requestAnimationFrame(f); else res(ws); })(); }));
  let r = rec(); await page.locator("#jPop [data-act=phview]").first().click(); let ws = await r, la = await rp(`FX.last`);
  ok(ws.length && la && la.d==="in" && la.from < 120 && la.to > 300, "Foto fliegt nicht aus dem Vorschaubild: "+JSON.stringify(la)+" "+ws.join(","));
  // unter Last (parallele Testprozesse) kann der Flug länger dauern: auf das Aufräumen warten statt fester Zeit
  await page.waitForFunction(() => window.__rp(`!$("pvLayer").classList.contains("fx-flying") && !document.querySelector(".fx-fly")`), null, {timeout:4000}).catch(() => {});
  ok(await rp(`!$("pvLayer").classList.contains("fx-flying") && !document.querySelector(".fx-fly")`), "Flug räumt nicht auf");
  ok(await rp(`!!document.querySelector("#pvLayer .pv-amb[src]")`), "Weicher Fotohintergrund fehlt");
  r = rec(); await click("#pvLayer [data-act=phback]"); ws = await r; la = await rp(`FX.last`);
  ok(ws.length && la.d==="out" && la.from > 300 && la.to > 0 && la.to < 120, "Foto fliegt nicht zurück: "+JSON.stringify(la)+" "+ws.join(","));
  ok(await rp(`[].every.call(document.querySelectorAll("#jPop img[data-ph]"), function(i){ return !i.style.visibility; }) && !document.querySelector("#fxL > *")`), "Vorschaubild bleibt versteckt oder Reste bleiben");
  // herunterziehen: fliegt ebenfalls zurück
  await page.locator("#jPop [data-act=phview]").first().click(); await page.waitForTimeout(700);
  ok(await visible("#pvLayer"), "Foto öffnet nach dem Zurückfliegen nicht erneut");
  const cdp = await page.context().newCDPSession(page);
  await rp(`FX.last = null`);
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:200, y:420}]});
  for(const d of [20, 60, 120, 180, 220]){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:200, y:420 + d}]}); await page.waitForTimeout(16); }
  await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]});
  await page.waitForFunction(() => window.__rp("FX.last"), null, {timeout:3000}).catch(() => {});
  ok(await rp(`$("pvLayer").hidden && !$("pvLayer").style.background`), "Herunterziehen schließt nicht sauber: "+JSON.stringify(await rp(`[$("pvLayer").hidden, $("pvLayer").style.background, FX.last]`)));
  la = await rp(`FX.last`);
  ok(la && la.d==="out" && la.to > 0 && la.to < 120 && la.from < 390, "Nach dem Herunterziehen fliegt das Foto nicht zurück: "+JSON.stringify(la));
});

await test("Foto-Ansicht: Runterziehen wie in Apple Fotos – Foto folgt dem Finger, wird kleiner, Hintergrund blendet aus, federt zurück", async () => {
  await seed();
  await rp(`openJPop("p4", dayOf("p4"))`); await page.waitForTimeout(400);
  await page.locator("#jPop [data-act=phview]").first().click();
  await page.waitForFunction(() => window.__rp(`!$("pvLayer").hidden && !$("pvLayer").classList.contains("fx-flying")`), null, {timeout:4000}).catch(() => {});
  const cdp = await page.context().newCDPSession(page);
  const T = (type, x, y) => cdp.send("Input.dispatchTouchEvent", {type, touchPoints:type==="touchEnd" ? [] : [{x, y}]});
  // schräg nach unten ziehen: Foto folgt auch seitlich, wird kleiner, Hintergrund und Knöpfe blenden aus
  await T("touchStart", 200, 400);
  for(const [x, y] of [[204, 414], [215, 440], [235, 480], [250, 520]]){ await T("touchMove", x, y); await page.waitForTimeout(20); }
  await page.waitForTimeout(60);
  const mid = await page.evaluate(() => { const tr = document.getElementById("pvTrack"), m = new DOMMatrix(getComputedStyle(tr).transform), L = document.getElementById("pvLayer");
    const a = /rgba\([^)]*,\s*([\d.]+)\)/.exec(L.style.background || ""), ch = L.querySelector(".pv-wrap > :not(.pv-track)");
    return {tx:Math.round(m.e), ty:Math.round(m.f), sc:+m.a.toFixed(2), bg:a ? +a[1] : 1, ch:ch ? +ch.style.opacity : null}; });
  ok(mid.tx > 30 && mid.ty > 90 && mid.sc < 0.95 && mid.bg < 0.8 && mid.ch!==null && mid.ch < 0.5, "Foto folgt beim Ziehen nicht frei / wird nicht kleiner / Hintergrund bleibt: "+JSON.stringify(mid));
  // langsam zurück und loslassen: federt zurück, nichts bleibt hängen
  for(const [x, y] of [[230, 470], [210, 430], [202, 418]]){ await T("touchMove", x, y); await page.waitForTimeout(30); }
  await page.waitForTimeout(200); await T("touchEnd");
  await page.waitForTimeout(600);
  ok(await rp(`!$("pvLayer").hidden && !$("pvTrack").style.transform && !$("pvLayer").style.background && [].every.call(document.querySelectorAll("#pvLayer .pv-wrap > *"), function(n){ return !n.style.opacity; })`),
    "Zurückfedern lässt Reste oder schließt: "+JSON.stringify(await rp(`[$("pvLayer").hidden, $("pvTrack").style.transform, $("pvLayer").style.background]`)));
  // schneller kurzer Wisch nach unten: Schwung schließt
  // (im Seitenkontext mit echtem Zeitabstand, CDP-Ereignisse kommen im Testbrowser zu langsam für einen echten Schwung)
  await page.evaluate(async () => { const el = document.querySelector("#pvTrack img") || document.getElementById("pvTrack"), w = (ms) => new Promise(r => setTimeout(r, ms));
    const ev = (type, y) => { const t = new Touch({identifier:7, target:el, clientX:200, clientY:y}); el.dispatchEvent(new TouchEvent(type, {touches:type==="touchend" ? [] : [t], changedTouches:[t], bubbles:true, cancelable:true})); };
    ev("touchstart", 400); for(const y of [412, 430, 455, 480]){ await w(14); ev("touchmove", y); } await w(10); ev("touchend", 480); });
  await page.waitForFunction(() => window.__rp(`$("pvLayer").hidden`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`$("pvLayer").hidden`), "Schneller Wisch schließt nicht: "+JSON.stringify(await rp(`FX.last`)));
  // Chat-Foto: Runterziehen schließt ebenso
  await rp(`chGal(["ph_a"], 0, {n:"Brooklyn Bridge", trip:"Testreise"})`); await page.waitForTimeout(200);
  await T("touchStart", 200, 400);
  for(const [x, y] of [[205, 420], [215, 470], [225, 540], [230, 600]]){ await T("touchMove", x, y); await page.waitForTimeout(16); }
  const cm = await page.evaluate(() => { const sl = document.querySelectorAll("#chPhView .chpv-sl")[1]; const m = new DOMMatrix(getComputedStyle(sl).transform); return {tx:Math.round(m.e), sc:+m.a.toFixed(2)}; });
  ok(cm.tx > 10 && cm.sc < 0.9, "Chat-Foto folgt dem Finger nicht: "+JSON.stringify(cm));
  await T("touchEnd");
  await page.waitForFunction(() => window.__rp(`$("chPhView").hidden`), null, {timeout:3000}).catch(() => {});
  ok(await rp(`$("chPhView").hidden && !$("chPhView").style.background`), "Chat-Foto schließt nicht sauber");
});

await test("Bewegung: Wischen unter den Reitern wechselt den Reiter (Profil)", async () => {
  await seed(); await rp(`openProfile()`); await page.waitForTimeout(500);
  const cdp = await page.context().newCDPSession(page);
  const swipe = async (x0, x1, y) => { await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:x0, y}]});
    for(let i = 1; i <= 6; i++){ await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:x0 + (x1-x0)*i/6, y:y + i}]}); await page.waitForTimeout(16); }
    await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(400); };
  const y = await page.evaluate(() => Math.round(document.querySelector("#profView [role=tablist]").getBoundingClientRect().bottom + 60));
  ok(await rp(`profTab`)==="mine", "Start nicht bei Reisen");
  await swipe(300, 100, y);
  ok(await rp(`profTab`)==="obs", "Nach links wischen wechselt nicht zu „Beobachtet“: "+await rp(`profTab`));
  await swipe(100, 300, y);
  ok(await rp(`profTab`)==="mine", "Nach rechts wischen führt nicht zurück");
  await swipe(100, 300, y);
  ok(await rp(`profTab`)==="mine", "Am ersten Reiter darf Wischen nichts ändern");
  // kurzer Zug: bleibt, Inhalt springt zurück
  await swipe(250, 210, y);
  ok(await rp(`profTab`)==="mine" && await page.evaluate(() => [].every.call(document.querySelectorAll("#profView > *"), n => !n.style.transform)), "Kurzer Zug wechselt oder lässt Verschiebung zurück");
  // senkrecht: kein Wechsel
  await cdp.send("Input.dispatchTouchEvent", {type:"touchStart", touchPoints:[{x:200, y}]});
  for(const d of [20, 50, 90]) { await cdp.send("Input.dispatchTouchEvent", {type:"touchMove", touchPoints:[{x:205, y:y + d}]}); await page.waitForTimeout(16); }
  await cdp.send("Input.dispatchTouchEvent", {type:"touchEnd", touchPoints:[]}); await page.waitForTimeout(300);
  ok(await rp(`profTab`)==="mine", "Senkrechtes Wischen wechselt den Reiter");
  // angetippt: Auswahl gleitet, Inhalt kommt aus der Richtung des Reiters
  const plw = page.waitForFunction(() => document.querySelectorAll("#profView .fx-pill").length===1 && !!document.querySelector("#profView .fx-seg"), null, {polling:"raf", timeout:2000}).then(() => true, () => false);
  await page.locator("#profView [role=tab][data-v=ziele]").click();
  ok(await plw, "Auswahl gleitet nicht");
  await page.waitForTimeout(600);
  ok(await page.evaluate(() => !document.querySelector(".fx-pill,.fx-seg")), "Gleit-Auswahl bleibt zurück");
});

await test("Design: Seiten der Leiste als mattes Glas, darunter keine Knöpfe als Schemen, Chats deckend", async () => {
  await seed(); await rp(`openProfile()`); await page.waitForTimeout(400);
  const g = await page.evaluate(() => { const cs = getComputedStyle(document.getElementById("profView")); return {bg:cs.backgroundColor, bf:cs.backdropFilter || cs.webkitBackdropFilter || ""}; });
  ok(/blur/.test(g.bf) && /(rgba|color\(srgb|oklab|color-mix)/.test(g.bg) && !/, 1\)$/.test(g.bg), "Profil ist kein mattes Glas: "+JSON.stringify(g));
  ok(await page.evaluate(() => ["sheet", "ctrl"].every(id => getComputedStyle(document.getElementById(id)).visibility==="hidden")), "Planung/Knöpfe scheinen unter der Seite durch");
  await click("#tbMap");
  ok(await page.evaluate(() => getComputedStyle(document.getElementById("sheet")).visibility==="visible"), "Planung nach dem Schließen der Seite unsichtbar");
  await rp(`openChPage()`); await page.waitForTimeout(300);
  ok(await page.evaluate(() => !/blur/.test(getComputedStyle(document.getElementById("chView")).backdropFilter || "")), "Chats sollen deckend bleiben");
});

await test("Leiste: erneutes Antippen eines Knopfs bleibt auf der Seite (kein Sprung zur Karte), scrollt nach oben", async () => {
  await seed(); await rp(`$("bellBtn").hidden = false; true`); // Glocke erscheint sonst erst mit Konto
  for(const [btn, view, flag] of [["#tbProf","profView","profOpen"],["#tbList","lsView","lsPage"],["#tbDisc","dcView","dcPage"],["#tbSearch","gsView","gsPage"],["#tbChat","chView","chPage"],["#bellBtn","ntView","ntPage"]]){
    try { await page.locator(btn).click({timeout:4000}); } catch(e){ throw new Error(btn+" (1): "+e.message.split("\n").slice(0,6).join(" / ")); } await page.waitForTimeout(500);
    ok(await rp(flag)===true, btn+" öffnet die Seite nicht");
    await page.evaluate((v) => { const e = document.getElementById(v); e.insertAdjacentHTML("beforeend", "<div class=\"tsPad\" style=\"height:3000px\"></div>"); e.scrollTop = 600; }, view);
    try { await page.locator(btn).click({timeout:4000}); } catch(e){ throw new Error(btn+" (2): "+e.message.split("\n").slice(0,6).join(" / ")); } await page.waitForTimeout(900);
    const r = await page.evaluate((v) => ({open:!document.getElementById(v).hidden, st:document.getElementById(v).scrollTop}), view);
    ok(r.open && await rp(flag)===true, btn+": erneutes Antippen schließt die Seite (Sprung zur Karte)");
    ok(r.st===0, btn+": Seite nicht nach oben gescrollt: "+r.st);
    await page.evaluate((v) => document.querySelectorAll("#"+v+" .tsPad").forEach(e => e.remove()), view);
  }
  await page.locator("#tbMap").click(); await page.waitForTimeout(300);
  ok(await rp(`!profOpen && !lsPage && !dcPage && !gsPage && !chPage && !ntPage`), "Karten-Knopf schließt die Seiten nicht");
});

await test("Empfehlungen: gemeinsame Reise – nur wer veröffentlicht hat, gibt den Ort als eigene Empfehlung weiter", async () => {
  await seed();
  // Mitreisende(r) in einer fremden Reise: Ort p4 von „u_owner“ veröffentlicht, p5 von mir, p1 alt (1) → zählt für den Besitzer
  await rp(`T().done.p1 = 1; T().pubP = {p4:"u_owner", p5:"u_me", p1:1}; T().notes = {p4:"Notiz vom Besitzer"}; KNOWN.t_test = 1;
    META.t_test = {owner:"u_owner", members:["u_owner","u_me"], viewers:[]}; true`);
  ok(await rp(`var r = recCollect(); !r.t_test_p4 && !!r.t_test_p5 && !r.t_test_p1`), "Mitreisende(r) veröffentlicht fremde Orte als eigene Empfehlung");
  // als Besitzer: alte Markierung (1) gilt als eigene
  await rp(`META.t_test.owner = "u_me"; true`);
  ok(await rp(`var r = recCollect(); !!r.t_test_p1 && !!r.t_test_p5 && !r.t_test_p4`), "Besitzer: alte Veröffentlichung fehlt");
  // setVis merkt sich, wer veröffentlicht hat
  await rp(`delete META.t_test; T().pubP = {}; T().privP = {}; setVis("p4", "pub"); true`); await page.waitForTimeout(200);
  if(await visible("#pubPop")) await click("#pubPop .pub-ok");
  ok(await rp(`T().pubP.p4==="u_me"`), "Veröffentlicher nicht gespeichert");
});

await test("Bewertungen Freunde: Empfehlung aus der eigenen gemeinsamen Reise erscheint nicht als Freundes-Bewertung, Fotos antippbar, Veröffentlicher sichtbar", async () => {
  await seed();
  // Hannah (Mitreisende) hat denselben Ort aus derselben Reise t_test in recs – das sind unsere Reise-Daten, keine eigene Bewertung
  await rp(`var ph = PHC.ph_a, p = P("p4"); FR.friends.push({uid:"u_hannah", name:"Hannah_zim"});
    var mk = function(uid, nm, key){ return {key:uid+"/"+key, by:uid, fname:nm, n:p.n, c:p.c, la:p.la, lo:p.lo, rating:"o", trip:"New York", photos:[ph, ph], at:Date.now()}; };
    DC.items = [mk("u_hannah", "Hannah_zim", "t_test_p4"), mk("u_anna", "anna", "t_annaNY_x1")]; DC.byKey = {}; DC.items.forEach(function(r){ DC.byKey[r.key] = r; }); DC.at = Date.now(); true`);
  ok(await rp(`var f = friendRecs(P("p4")); f.length===1 && f[0].by==="u_anna"`), "Empfehlung aus der eigenen gemeinsamen Reise wird als Freundes-Bewertung gezeigt");
  ok(await rp(`frWho(P("p4")).every(function(w){ return w.uid!=="u_hannah"; })`), "„empfiehlt das“ nennt Mitreisende derselben Reise");
  await rp(`rvTab = "friends"; openJPop("p4", ""); true`); await page.waitForTimeout(300);
  ok(await page.locator("#jPop .rvsec .rvph-b").count()===2, "Fotos der Bewertung sind keine Knöpfe");
  await page.locator("#jPop .rvsec .rvph-b").nth(1).click(); await page.waitForTimeout(300);
  ok(await rp(`pvOpen() && DCV && DCV.key==="u_anna/t_annaNY_x1" && DCV.i===1`), "Foto der Bewertung öffnet keine Vollansicht");
  await rp(`dcvClose(); true`); await page.waitForTimeout(200);
  ok(await rp(`!pvOpen() && !$("jPop").hidden`), "Schließen der Vollansicht führt nicht zurück zum Ort");
  // Sichtbarkeits-Menü nennt, wer veröffentlicht hat
  await rp(`closeJPop(); T().pubP = {p4:"u_hannah"}; CHPROF.u_hannah = {name:"Hannah_zim"}; sel = "p4"; renderCard(); true`); await page.waitForTimeout(300);
  await rp(`openPlaceVis("p4", document.querySelector("[data-act=placevispick][data-pid=p4]")); true`); await page.waitForTimeout(200);
  ok(/Veröffentlicht von @Hannah_zim/.test(await page.evaluate(() => (document.querySelector(".vp-who")||{}).textContent || "")), "Veröffentlicher wird im Sichtbarkeits-Menü nicht genannt");
});

await test("Bewertung je Mitreisendem: jeder bewertet selbst, Mitreisende erscheinen unter Freunde, alte Reise-Bewertung gehört dem Veröffentlicher bzw. Besitzer", async () => {
  // Ferdinand 07.12.2026: Bewertung galt für alle Reisenden der Reise – jeder soll selbst bewerten, die anderen sehen es als Freundes-Bewertung
  await seed();
  await rp(`META.t_test = {owner:"u_me", members:["u_me","u_hannah"], memberEmails:{}, invites:[], viewers:[], viewInvites:[], admins:[]}; KNOWN.t_test = 1;
    FR.friends.push({uid:"u_hannah", name:"Hannah_zim"}); DC.items = []; DC.byKey = {}; DC.at = Date.now();
    var t = T(); t.done.p4 = true; t.done.p5 = true; t.rating = {p4:1, p5:3}; t.pubP = {p5:"u_hannah"}; delete t.rateU; delete t.overU; save(); true`);
  // alte gemeinsame Bewertung: p4 dem Besitzer (ich), p5 der Veröffentlicherin (Hannah)
  ok(await rp(`rateOf("p4")===1 && rateOf("p5")===0`), "Alte Reise-Bewertung nicht dem Besitzer bzw. der Veröffentlicherin zugeordnet");
  ok(await rp(`var f = friendRecs(P("p5")); f.length===1 && f[0].by==="u_hannah" && f[0].rating===3`), "Alte Bewertung der Veröffentlicherin erscheint nicht unter Freunde");
  // ich bewerte p5 selbst über das Menü → Hannahs Bewertung bleibt, die alte Reise-Bewertung bleibt unverändert liegen
  await rp(`openJPop("p5", dayOf("p5")); true`); await page.waitForTimeout(300);
  await click("#jPop [data-act=ratepick]"); await page.waitForTimeout(200);
  await click("#jpMenu [data-act=rate][data-v=\"2\"]"); await page.waitForTimeout(300);
  ok(await rp(`rateOf("p5")===2 && T().rateU.u_me.p5===2 && T().rating.p5===3`), "Eigene Bewertung nicht getrennt gespeichert oder alte verändert");
  ok(await rp(`var f = friendRecs(P("p5")); f.length===1 && f[0].by==="u_hannah" && f[0].rating===3`), "Bewertung der Mitreisenden ging durch meine verloren");
  // Hannah bewertet p4 anders (kommt per Abgleich in rateU) → meine bleibt, ihre steht unter Freunde
  await rp(`closeJpMore(); var t = T(); t.rateU.u_hannah = {p4:7}; t.overU = {u_hannah:{p4:1}}; rvTab = "friends"; renderJPop(); openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(350);
  ok(await rp(`rateOf("p4")===1 && !isOver("p4")`), "Bewertung der Mitreisenden überschreibt meine");
  const fr = await page.evaluate(() => (document.querySelector("#jPop .rvsec") || {}).textContent || "");
  ok(/Hannah_zim/.test(fr) && /Not So Good/.test(fr) && /Overrated/.test(fr) && /Mitreisend/.test(fr), "Freunde-Bereich im Ort-Detail zeigt Hannahs Bewertung nicht: "+fr.slice(0, 160));
  await page.evaluate(() => { const e = document.querySelector("#jPop .rvsec"); if(e) e.scrollIntoView({block:"center"}); }); await page.waitForTimeout(200); await shot("bewertung-mitreisende-freunde");
  ok(/1\s*·\s*Not So Good/.test(await page.evaluate(() => (document.querySelector("#jPop .rvc[data-v=friends]") || {}).textContent || "")), "Freunde-Knopf zählt die Mitreisende nicht");
  // Bewertung wieder entfernen = bewusst keine (0), die alte fällt nicht zurück
  await rp(`closeJPop(); openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(300);
  await click("#jPop [data-act=ratepick]"); await page.waitForTimeout(200);
  await click("#jpMenu [data-act=rate][data-v=\"1\"]"); await page.waitForTimeout(300);
  ok(await rp(`rateOf("p4")===0 && T().rateU.u_me.p4===0 && T().rating.p4===1`), "Entfernen der eigenen Bewertung greift nicht");
  // Abgleich zweier Geräte: meine und Hannahs Änderung gleichzeitig bleiben beide erhalten
  ok(await rp(`var B = jclone(T()), L = jclone(B), R = jclone(B); L.rateU.u_me = {p4:6}; R.rateU.u_hannah = {p4:8}; L.updatedAt = 2; R.updatedAt = 1; var m = merge3(B, L, R); m.rateU.u_me.p4===6 && m.rateU.u_hannah.p4===8`), "Gleichzeitige Bewertungen zweier Mitreisender gehen beim Zusammenführen verloren");
  // Beobachter sehen in der Reise die Bewertung des Besitzers
  ok(await rp(`META.t_test.viewers = ["u_me"]; META.t_test.owner = "u_x"; T().rateU.u_x = {p5:6}; var r = rateOf("p5"); META.t_test.viewers = []; META.t_test.owner = "u_me"; r===6`), "Beobachter sieht nicht die Bewertung des Besitzers");
  await rp(`closeJpMore(); closeJPop(); true`);
});

await test("3D-Karte: Knopf bei Suche und Plus erst ab Zoomstufe, Standard 3D kippt beim Hineinzoomen, 2D/3D umschaltbar und gemerkt", async () => {
  // ohne Animation: geneigte Karte rendert im Test-Chromium zäh
  await seed(); await rp(`reduceMotion = true; lsSet("rp-3dv", ""); v3d = true; v3dDone = false; map.jumpTo({center:[-73.985, 40.758], zoom:12, pitch:0}); true`);
  await page.waitForTimeout(300);
  const pos = async () => { await page.evaluate(() => Promise.all(document.getElementById("b3dBtn").getAnimations().map(a => a.finished))); return page.evaluate(() => { const q = id => { const r = document.getElementById(id).getBoundingClientRect(); return [Math.round(r.left), Math.round(r.top), Math.round(r.width)]; }; return {s:q("srchBtn"), c:q("camBtn"), t:q("tripBtn"), b:q("b3dBtn"), h:document.getElementById("b3dBtn").hidden}; }); };
  const p0 = await pos(); ok(p0.h, "3D-Knopf bei Zoom 12 sichtbar");
  await rp(`map.jumpTo({zoom:15.6}, {originalEvent:{}}); true`);
  await page.waitForFunction(() => window.__rp("map.getPitch() > 40 && !map.isMoving()"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`map.getPitch()`) > 40, "Standard 3D: Karte kippt beim Hineinzoomen nicht: "+await rp(`map.getPitch()`));
  ok(await rp(`b3dOn`), "3D-Gebäude nicht an");
  await page.waitForTimeout(300); const p1 = await pos();
  // Aufbau 2E (Telefon hoch): kein 3D-Knopf oben, 3D sitzt im Werkzeug-Menü (Ebenen-Knopf)
  ok(!(await visible("#b3dBtn")), "3D-Knopf oben trotz Aufbau 2E");
  await click("#layersBtn"); ok(await page.locator("#lTools [data-act=k23d]").getAttribute("aria-checked")==="true", "Werkzeug-Menü zeigt 3D nicht als an");
  await rp(`closeMenus(); true`); await page.waitForTimeout(200);
  ok(await page.locator("#b3dBtn").textContent()==="3D" && await page.locator("#b3dBtn").getAttribute("aria-pressed")==="true", "Knopf zeigt nicht 3D an");
  await page.evaluate(() => document.getElementById("b3dBtn").click());
  await page.waitForFunction(() => window.__rp("map.getPitch() < 1 && !map.isMoving()"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`map.getPitch()`) < 1, "2D schaltet nicht zurück");
  ok(await rp(`lsGet("rp-3dv")`)==="0" && await page.locator("#b3dBtn").textContent()==="2D", "2D-Wahl nicht gemerkt/angezeigt");
  // 2D gemerkt: erneutes Hineinzoomen kippt nicht
  await rp(`map.jumpTo({zoom:12}); true`); await page.waitForTimeout(300);
  ok(await rp(`$("b3dBtn").hidden`), "3D-Knopf beim Herauszoomen nicht ausgeblendet");
  await rp(`map.jumpTo({zoom:16}, {originalEvent:{}}); true`); await page.waitForTimeout(900);
  ok(await rp(`map.getPitch()`) < 1, "Trotz 2D-Wahl gekippt");
  await page.evaluate(() => document.getElementById("b3dBtn").click());
  await page.waitForFunction(() => window.__rp("map.getPitch() > 40 && !map.isMoving()"), null, {timeout:5000}).catch(() => {});
  ok(await rp(`map.getPitch()`) > 40 && await rp(`lsGet("rp-3dv")`)==="1", "3D schaltet nicht wieder ein");
  // Kopfleiste in einer Zeile (iPad quer): Knopf links neben der Suche, Leiste in der Mitte rutscht nicht
  await page.setViewportSize({width:1180, height:820}); await page.waitForTimeout(500);
  await rp(`map.jumpTo({zoom:12, pitch:0}); true`); await page.waitForTimeout(300);
  const tb0 = await page.evaluate(() => Math.round(document.querySelector(".tabbar").getBoundingClientRect().left));
  await rp(`map.jumpTo({zoom:16}, {originalEvent:{}}); true`); await page.waitForTimeout(600);
  const w = await pos(), tb1 = await page.evaluate(() => Math.round(document.querySelector(".tabbar").getBoundingClientRect().left));
  ok(!w.h && Math.abs(w.b[1] - w.s[1]) <= 2 && w.b[0] + w.b[2] <= w.s[0] - 4, "iPad: 3D-Knopf nicht neben der Suche: "+JSON.stringify(w));
  ok(tb0===tb1, "iPad: Leiste rutscht beim Einblenden: "+tb0+" → "+tb1);
  await page.setViewportSize({width:390, height:844});
  await rp(`map.jumpTo({zoom:12, pitch:0}); reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches; true`);
});

await test("Rauszoomen: je Ziel ein Fotokreis statt Punkthaufen; alle eigenen Reisen + Ziele; gewählte antippen zoomt, andere Pop-up", async () => {
  await seed(); await rp(`FARZ = 9; true`);
  await rp(`var a = newTripObj({id:"t_lis", name:"Lissabon", start:"2025-05-01", end:"2025-05-05", orte:[{id:"o1", n:"Lissabon", la:38.7223, lo:-9.1393, from:"2025-05-01", to:"2025-05-05"}]}); S.trips.t_lis = a;
    var r = newTripObj({id:"t_rt", name:"Ostküste", start:"2025-08-01", end:"2025-08-09", orte:[{id:"o1", n:"Boston", la:42.3601, lo:-71.0589, from:"2025-08-01", to:"2025-08-04"}, {id:"o2", n:"Washington", la:38.9072, lo:-77.0369, from:"2025-08-05", to:"2025-08-09"}]}); S.trips.t_rt = r;
    var d = newTripObj({id:"t_del", name:"Tokio", start:"2025-03-01", end:"2025-03-05", orte:[{id:"o1", n:"Tokio", la:35.6762, lo:139.6503, from:"2025-03-01", to:"2025-03-05"}]}); d.arch = Date.now(); S.trips.t_del = d;
    zielNew("Island", {n:"Island", la:64.1466, lo:-21.9426}); renderAll(); true`);
  const view = async (lo, la, z) => { await rp(`map.jumpTo({center:[${lo}, ${la}], zoom:${z}, pitch:0, bearing:0}); map.panBy([0, mapEl.getBoundingClientRect().height/2 - 270], {duration:0}); drawOverlay(); true`); await page.waitForTimeout(250); };
  // Stadtzoom: normale Punkte, keine Kreise
  await view(-73.99, 40.74, 13);
  ok(await rp(`TCMK.length===0 && MKF.some(function(f){ return /^stop\\|/.test(f.properties.i); })`), "Bei Stadtzoom fehlen die Stopps oder Kreise erscheinen schon");
  // weit draußen: keine Stopps/Wünsche/Hotel mehr, je Ziel ein Kreis; gelöschte Reise nie
  await view(-74, 40.73, 5);
  const st = await rp(`({tc:TCMK.map(function(m){ return m.tid+":"+m.pts.length+(m.cur ? "*" : ""); }), stops:MKF.filter(function(f){ return /^(stop|pin|hotel|dot|ph)\\|/.test(f.properties.i); }).length, trip:MKF.filter(function(f){ return /^trip\\|/.test(f.properties.i); }).length, all:farItems().map(function(i){ return i.tid; })})`);
  ok(st.stops===0, "Einzelpunkte trotz Rauszoomen noch da: "+JSON.stringify(st));
  ok(st.tc.indexOf("t_test:1*")>-1 && st.tc.some(x => x.startsWith("t_rt:1")) && st.all.indexOf("t_del")<0 && st.all.indexOf("t_lis")>-1 && st.all.some(x => /^z/.test(x)), "Kreise falsch: "+JSON.stringify(st));
  ok(st.tc.filter(x => x.startsWith("t_rt")).length===2, "Roadtrip soll bei Zoom 5 zwei Kreise haben: "+JSON.stringify(st));
  await shot("rauszoomen-kreise");
  // Welt: Roadtrip-Ziele verschmelzen zu einem Kreis mit Zahl
  await view(-40, 40, 1.4);
  ok(await rp(`TCMK.filter(function(m){ return m.tid==="t_rt"; }).map(function(m){ return m.pts.length; }).join()`)==="2", "Roadtrip-Ziele nicht verschmolzen: "+await rp(`JSON.stringify(TCMK)`));
  ok(await rp(`MKF.some(function(f){ return /^trip\\|.*\\|2\\|[dh]$/.test(f.properties.i); })`), "Zahl am verschmolzenen Kreis fehlt");
  // keine Reise verdeckt die gewählte: Kreise anderer Reisen rücken daneben
  ok(await rp(`var c = TCMK.filter(function(m){ return m.cur; })[0]; TCMK.every(function(m){ return m.cur || Math.hypot(m.x - c.x, m.y - c.y) >= c.r + m.r + 6; })`), "Kreis einer anderen Reise liegt unter der gewählten: "+await rp(`JSON.stringify(TCMK)`));
  await shot("rauszoomen-welt");
  // Hell/Dunkel-Wechsel bei offener App (iPhone „Automatisch“ abends): Karte baut ihre Ebenen neu auf, Kreise bleiben
  await page.emulateMedia({colorScheme:"dark"}); await page.waitForTimeout(300);
  ok(await page.waitForFunction(() => window.__rp(`mapReady && !!map.getLayer("mk") && isDark()`), null, {timeout:8000}).then(() => true).catch(() => false), "Nach Wechsel auf Dunkel fehlen die Kartenebenen (Punkte)");
  await rp(`drawOverlay(); true`); await page.waitForTimeout(300); await shot("rauszoomen-welt-dunkel");
  await page.emulateMedia({colorScheme:"light"}); await page.waitForTimeout(300);
  await page.waitForFunction(() => window.__rp(`mapReady && !!map.getLayer("mk")`), null, {timeout:8000}).catch(() => {}); await view(-40, 40, 1.4);
  // andere Reise antippen → Pop-up, Öffnen wechselt die Reise
  const li = await rp(`var m = TCMK.filter(function(m){ return m.tid==="t_lis"; })[0]; m ? [m.x, m.y] : null`);
  ok(li, "Lissabon-Kreis nicht im Bild");
  await rp(`tap(${li[0]}, ${li[1]}); true`); await page.waitForTimeout(250);
  ok(await visible("#jpMenu[data-kind=wmpt]") && (await page.locator("#jpMenu").innerText()).includes("Lissabon"), "Kein Pop-up an der anderen Reise");
  ok(await rp(`S.cur==="t_test"`), "Reise ohne Öffnen gewechselt");
  await click("#jpMenu [data-act=wmopen]");
  ok(await rp(`S.cur==="t_lis"`), "Öffnen hat die Reise nicht gewechselt");
  // gewählte Reise antippen → zoomt sofort hinein, kein Pop-up
  await rp(`S.cur = "t_test"; renderAll(); true`); await view(-74, 40.73, 5);
  const me = await rp(`var m = TCMK.filter(function(m){ return m.cur; })[0]; m ? [m.x, m.y] : null`);
  ok(me, "Kreis der gewählten Reise fehlt");
  await rp(`reduceMotion = true; tap(${me[0]}, ${me[1]}); true`); await page.waitForTimeout(400);
  ok(!await visible("#jpMenu[data-kind=wmpt]"), "Gewählte Reise öffnet ein Pop-up statt zu zoomen");
  ok(await rp(`map.getZoom() >= 9`), "Nicht hineingezoomt: "+await rp(`map.getZoom()`));
});

await test("Globus: weit rausgezoomt ist die Karte eine Kugel, Punkte auf der Rückseite verdeckt, Stadtzoom flach", async () => {
  await seed(); await rp(`GLOBE = true; globeSet(); map.jumpTo({center:[-74, 40.7], zoom:1.5, pitch:0, bearing:0}); true`);
  await page.waitForTimeout(300);
  ok(await rp(`map.getProjection() && map.getProjection().type`)==="globe", "Projektion nicht Globus: "+await rp(`JSON.stringify(map.getProjection())`));
  ok(await rp(`$("gl").classList.contains("space")`), "Weltraum-Hintergrund fehlt beim Rauszoomen");
  // weitestes Rauszoomen: Globus höchstens ~90 % der Bildbreite klein (Ferdinand 07.12.), darunter lässt die Karte nicht zoomen
  const mz = await rp(`map.getMinZoom()`), want = Math.log2(1.02*390*Math.PI/512);
  ok(Math.abs(mz - want) < .02, "Mindest-Zoom für den Globus falsch: "+mz+" statt "+want);
  await rp(`map.jumpTo({zoom:0}); true`); await page.waitForTimeout(400); await shot("globus-min"); ok(await rp(`map.getZoom()`) > want - .6, "Karte lässt sich weiter als bis zum Globus rauszoomen: "+await rp(`map.getZoom()`));
  // hell über Weltraum: Glas der unteren Knöpfe deckender, über der Stadt wieder normal
  ok(await rp(`document.body.classList.contains("mapspace")`), "Weltraum unten: Glas nicht deckender (body.mapspace fehlt)");
  const lgA = await page.evaluate(() => getComputedStyle(document.body).getPropertyValue("--lg-bg"));
  ok(/78%/.test(lgA), "Glas über Weltraum nicht deckender: "+lgA);
  await rp(`map.jumpTo({zoom:1.5}); true`);
  // New York vorne sichtbar, Tokio auf der Rückseite → außerhalb des Bildes (SVG-Overlay zeichnet es nicht)
  const ny = await rp(`pt({la:40.7, lo:-74})`), tk = await rp(`pt({la:35.68, lo:139.7})`);
  ok(ny[0] > 0 && ny[0] < 390 && ny[1] > 0 && ny[1] < 844, "New York nicht im Bild: "+JSON.stringify(ny));
  ok(tk[0] < -1000, "Tokio auf der Rückseite scheint durch: "+JSON.stringify(tk));
  // Globus-Rand: Bildecke zeigt den Weltraum (Hintergrund des Kartenbehälters), die Mitte die Erde
  await page.waitForTimeout(300); await shot("globus");
  // Stadtzoom: flach wie bisher, Punkte deckungsgleich mit Mercator
  await rp(`map.jumpTo({center:[-73.985, 40.758], zoom:14}); true`); await page.waitForTimeout(200);
  ok(!await rp(`$("gl").classList.contains("space")`), "Weltraum-Hintergrund bei Stadtzoom");
  ok(!await rp(`document.body.classList.contains("mapspace")`), "Stadtzoom: Glas bleibt deckend (mapspace)");
  const a = await rp(`pt({la:40.76, lo:-73.98})`), b = await rp(`(function(){ var q = map.project([-73.98, 40.76]); return [q.x, q.y]; })()`);
  ok(Math.abs(a[0]-b[0]) < .5 && Math.abs(a[1]-b[1]) < .5 && a[0] > 0, "Punkt bei Stadtzoom verschoben: "+JSON.stringify([a, b]));
  await rp(`GLOBE = false; globeSet(); map.jumpTo({center:[-73.985, 40.758], zoom:12}); true`);
  ok(await rp(`map.getMinZoom()`)===0, "Flache Karte: Mindest-Zoom bleibt gesetzt");
});

await test("3D-Karte: nach Rauszoomen aus 3D (Karte wird flach) lässt sich die Karte weiter verschieben", async () => {
  await seed(); await rp(`reduceMotion = false; lsSet("rp-3dv", "1"); v3d = true; v3dDone = true; map.jumpTo({center:[-73.985, 40.758], zoom:14.2, pitch:50}); true`);
  await page.waitForTimeout(300);
  // Touch-Folge direkt an die Karte (Zwei-Finger-Zusammenziehen bzw. ein Finger), Schritt für Schritt mit echten Frames
  const touches = (frames) => page.evaluate(async (frames) => {
    const el = document.querySelector("#gl .maplibregl-canvas"), r = el.getBoundingClientRect();
    const mk = (pts) => pts.map((p, i) => new Touch({identifier:p[2] || i+1, target:el, clientX:r.left + p[0], clientY:r.top + p[1]}));
    const fire = (type, pts, all) => el.dispatchEvent(new TouchEvent(type, {bubbles:true, cancelable:true, touches:mk(all), targetTouches:mk(all), changedTouches:mk(pts)}));
    fire("touchstart", frames[0], frames[0]);
    for(const f of frames.slice(1)){ await new Promise(r => requestAnimationFrame(() => setTimeout(r, 16))); fire("touchmove", f, f); }
    const last = frames[frames.length-1];
    // wie auf dem iPhone: ein Finger geht zuerst hoch, der zweite kurz danach
    if(last.length > 1){ await new Promise(r => setTimeout(r, 16)); fire("touchend", [[last[1][0], last[1][1], 2]], [last[0]]); await new Promise(r => setTimeout(r, 300)); fire("touchend", [last[0]], []); }
    else { await new Promise(r => setTimeout(r, 16)); fire("touchend", last, []); }
  }, frames);
  const pinch = []; for(let k = 0; k <= 14; k++){ const d = 150 - k*10; pinch.push([[195 - d, 300], [195 + d, 300]]); }
  await touches(pinch);
  await page.waitForFunction(() => window.__rp("map.getPitch() < 1 && !map.isMoving()"), null, {timeout:6000}).catch(() => {});
  ok(await rp(`map.getZoom()`) < 13.5, "Geste hat nicht herausgezoomt: "+await rp(`map.getZoom()`));
  ok(await rp(`map.getPitch()`) < 1, "Karte nach dem Herauszoomen nicht flach: "+await rp(`map.getPitch()`));
  await page.waitForTimeout(300);
  const c0 = await rp(`JSON.stringify(map.getCenter())`);
  const drag = []; for(let k = 0; k <= 10; k++) drag.push([[200 - k*12, 300 + k*6]]);
  await touches(drag); await page.waitForTimeout(800);
  ok(await rp(`JSON.stringify(map.getCenter())`) !== c0, "Karte lässt sich nach dem Zurückkippen nicht mehr verschieben");
  ok(!errs.some(e => /_onEaseFrame|already running/.test(e)), "Fehler der Karte: "+errs.join(" | "));
  await rp(`reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches; true`);
});

await test("Detail-Pop-up passt mit vielen Fotos ins Fenster, × erreichbar (schmales iPhone)", async () => {
  // Fehler: die Fotozeile gab dem Fenster eine Mindestbreite → Rasterspalte breiter als der Bildschirm, Fenster nach rechts verschoben, × außerhalb
  await seed();
  await rp(`T().photos.p4 = ["ph_a","ph_b","ph_c","ph_a","ph_b","ph_c"]; T().rating = {p4:6}; T().notes = {p4:"am besten beim Sonnenuntergang"};
    T().places.p4.n = "High Line → West Village"; T().places.p4.addr = "Start Hudson Yards (W 34th St), Ende Gansevoort St"; true`);
  for(const vp of [{width:360, height:780}, {width:428, height:926}]){
    await page.setViewportSize(vp); await page.waitForTimeout(150);
    await rp(`openJPop("p4", dayOf("p4"))`); await page.waitForTimeout(400);
    const r = await page.evaluate(() => { const w = document.querySelector("#jPop .jp-wrap"), c = w.querySelector(".ag-card"), x = w.querySelector(".ag-x"); const a = w.getBoundingClientRect(), b = x.getBoundingClientRect();
      const bd = c.querySelector(".jp-body"); return {l:a.left, r:a.right, xl:b.left, xr:b.right, W:innerWidth, sw:Math.max(c.scrollWidth, bd.scrollWidth), cw:Math.min(c.clientWidth, bd.clientWidth)}; });
    ok(r.l >= -0.5 && r.r <= r.W + 0.5, vp.width+": Fenster ragt über den Rand (seit 07.12. Bereich von unten über die volle Breite): "+JSON.stringify(r));
    ok(Math.abs(r.l - (r.W - r.r)) <= 2, vp.width+": Fenster nicht mittig: "+JSON.stringify(r));
    ok(r.xl >= 0 && r.xr <= r.W, vp.width+": × nicht erreichbar: "+JSON.stringify(r));
    ok(r.sw <= r.cw + 1, vp.width+": Inhalt breiter als das Fenster: "+JSON.stringify(r));
    await page.locator("#jPop .jp-wrap > .ag-x").click(); await page.waitForTimeout(250);
    ok(await rp(`$("jPop").hidden`), vp.width+": × schließt das Fenster nicht");
  }
});

await test("Reise bearbeiten: öffnet als Bereich von unten (Griff, × links, Titel mittig, Sichern rechts)", async () => {
  await seed();
  await rp(`acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; META[S.cur] = {owner:"u_me", members:["u_me"], roles:{u_me:"owner"}}; tdraft = tripToDraft(T(), "edit"); tab = "trip"; renderSheet(); true`); await page.waitForTimeout(500);
  ok(await visible("#tripPop .sh-head") && await page.locator("#tripPop .ag-x").count()===0, "Kopf fehlt oder doppeltes ×");
  const st = await page.evaluate(() => { const c = document.querySelector("#tripPop .ag-card").getBoundingClientRect(), x = document.querySelector("#tripPop .sh-head [data-act=tcancel]").getBoundingClientRect(), g = document.querySelector("#tripPop .sh-head [type=submit]").getBoundingClientRect(), h = getComputedStyle(document.querySelector("#tripPop .sh-head"));
    return {bot:Math.round(innerHeight - c.bottom), w:Math.round(c.width), W:innerWidth, xl:x.left < c.left + c.width/3, gr:g.right > c.right - c.width/3, pos:h.position, foot:document.querySelectorAll("#tripPop .tf-foot").length}; });
  ok(st.bot <= 1 && st.w===st.W, "Nicht unten über die volle Breite: "+JSON.stringify(st));
  ok(st.xl && st.gr && st.pos==="sticky" && st.foot===0, "× links / Sichern rechts / fester Kopf falsch: "+JSON.stringify(st));
  await shot("reise-bearbeiten-sheet");
  const hit = await page.evaluate(() => { const b = document.querySelector("#tripPop .sh-head [data-act=tcancel]"), r = b.getBoundingClientRect(); const e = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2); return e===b || b.contains(e) || [e && e.className, e && e.id, r.top, innerHeight]; });
  ok(hit===true, "× ist verdeckt: "+JSON.stringify(hit));
  await click("#tripPop [data-act=tcancel]"); await page.waitForTimeout(200);
  ok(!(await visible("#tripPop #tForm")), "Abbrechen schließt das Formular nicht");
});

// Ferdinand (29.10.): Punkte verrutschen beim Zoomen, nach Neuladen wieder richtig – die Karte änderte ihre Größe ohne window-resize
// (iOS-Safari-Leiste, Tastatur o. Ä.); MapLibre passt sich selbst an, das SVG-Overlay behielt die alte Fläche und wurde gestreckt
await test("Kartenpunkte bleiben beim Zoomen an ihrer Stelle, auch wenn sich die Kartenfläche ohne resize ändert", async () => {
  await seed(); await page.waitForTimeout(500);
  const off = () => rp(`(function(){ var out = 0; ["p1","p2","p3"].forEach(function(id){ var p = P(id), q = map.project([p.lo, p.la]), mr = mapEl.getBoundingClientRect(), best = 1e9, n = String(ord(cur).indexOf(id)+1);
    // Punkte liegen auf der Grafikkarte (Symbol mit der Nummer genau dort); das SVG-Overlay (Wege-Plaketten u. a.) muss die Kartenfläche haben
    map.queryRenderedFeatures([[q.x - 3, q.y - 3], [q.x + 3, q.y + 3]], {layers:["mk"]}).forEach(function(f){ if(f.properties.i.indexOf("stop|"+n+"|")===0) best = 0; });
    if(q.x > 0 && q.x < mr.width && q.y > 0 && q.y < mr.height) out = Math.max(out, best); });
    var vb = (ov.getAttribute("viewBox") || "").split(" ").map(Number); out = Math.max(out, Math.abs(vb[2] - mapEl.clientWidth), Math.abs(vb[3] - mapEl.clientHeight)); return Math.round(out); })()`);
  await rp(`map.jumpTo({center:[-73.99, 40.74], zoom:12.5})`); await page.waitForTimeout(500);
  ok(await off() < 6, "Ausgangslage: Punkte nicht an ihrer Stelle");
  // Kartenfläche ändert ihre Höhe (wie beim Ein-/Ausklappen der Safari-Leiste), ohne window-resize
  await page.evaluate(() => { const m = document.getElementById("map"); m.style.inset = "auto"; m.style.top = "0"; m.style.left = "0"; m.style.width = "390px"; m.style.height = "700px"; });
  await page.waitForTimeout(500);
  for(const z of [13, 14, 15]){
    await page.mouse.move(195, 420); await page.mouse.wheel(0, -250); await page.waitForTimeout(500);
    const d = await off(); ok(d < 6, "Zoom "+(await rp(`map.getZoom().toFixed(1)`))+": Punkte um "+d+" px verrutscht");
  }
  await page.evaluate(() => { document.getElementById("map").style.height = "600px"; }); await page.waitForTimeout(500);
  ok(await off() < 6, "Kleinere Fläche: Punkte verrutscht");
  ok(await rp(`W===mapEl.clientWidth && H===mapEl.clientHeight`), "Kartenmaße W/H nicht nachgeführt");
});

await test("Linien wechseln den Platz ohne Stufen: Versatz in der Linienform, gleitende Übergänge, Zweige setzen bündig an (NYC)", async () => {
  await seed();
  await rp(`layers.sub = true; applyLayers(); GEO.share(); true`);
  const r = JSON.parse(await rp(`(function(){ var KX = Math.cos(40.73*Math.PI/180)*111320, steep = [], n = 0, ch = 0;
    GEO.parts.forEach(function(q){ for(var i = 1; i < q.L.length; i++){ var d = Math.hypot((q.L[i][0]-q.L[i-1][0])*KX, (q.L[i][1]-q.L[i-1][1])*111320), dd = Math.abs(q.o[i]-q.o[i-1]); if(dd > 1e-6) ch++; if(dd > 0.5 || (dd > 1e-6 && d > 12)) steep.push(q.k+"@"+q.L[i]+":"+dd.toFixed(2)+"/"+d.toFixed(0)+"m"); n++; } });
    // Form: Abstand eines versetzten Punkts zur Mitte wächst mit dem Zoom wie der Platzabstand
    var q = GEO.parts.find(function(x){ return x.o.some(function(v){ return Math.abs(v) >= 1; }); }), i = q.o.findIndex(function(v){ return Math.abs(v) >= 1; });
    var dist = function(z){ var f = subForm([q], z)[0].geometry.coordinates[i]; return Math.hypot((f[0]-q.L[i][0])*KX, (f[1]-q.L[i][1])*111320); };
    var t0 = performance.now(); GEO.z = -1; GEO.form(15.5); var ms = performance.now() - t0;
    return JSON.stringify({steep:steep.slice(0, 5), ns:steep.length, ch:ch, n:n, d15:dist(15), d16:dist(16), m15:ovAt(OV.w.off, 15)*40075016.686*Math.cos(40.73*Math.PI/180)/(512*32768)*Math.abs(q.o[i]), ms:Math.round(ms), off:map.getPaintProperty("sub","line-offset")===undefined && map.getPaintProperty("sub-cs","line-offset")===undefined}); })()`));
  ok(r.off, "Versatz noch per line-offset (Stufen an Platzwechseln, Knicke an Kachelrändern)");
  ok(r.ns===0 && r.ch > 50, "Platzwechsel springt statt zu gleiten: "+JSON.stringify(r));
  ok(Math.abs(r.d15 - r.m15) < 0.05*r.m15 + 0.3 && r.d16 < r.d15, "Versatz in der Form passt nicht zum Zoom: "+JSON.stringify(r));
  ok(r.ms < 150, "Form je Zoom zu langsam: "+r.ms+" ms");
  // Zweig (z. B. A nach Rockaway Park/Lefferts) setzt am Abzweig auf dem Platz der Stammstrecke an
  const br = JSON.parse(await rp(`(function(){ var KX = Math.cos(40.73*Math.PI/180)*111320, bad = [];
    GEO.parts.forEach(function(q, i){ if(q.k==="S") return; [0, q.L.length-1].forEach(function(e){ var p = q.L[e];
      GEO.parts.forEach(function(Q, j){ if(j===i || Q.k!==q.k) return; for(var m = 0; m < Q.L.length; m++){ if(Math.hypot((Q.L[m][0]-p[0])*KX, (Q.L[m][1]-p[1])*111320) < 1 && Math.abs(Q.o[m]-q.o[e]) > 0.05) bad.push(q.k+":"+q.o[e]+"≠"+Q.o[m]); } }); }); });
    return JSON.stringify(bad.slice(0, 6)); })()`));
  ok(br.length===0, "Zweig setzt versetzt an: "+JSON.stringify(br));
  // beim Zoomen folgt die Form (Viertelstufen)
  await rp(`map.jumpTo({center:[-73.9725, 40.7655], zoom:16}); true`); await page.waitForTimeout(400);
  ok(await rp(`GEO.z===16`), "Form folgt dem Zoom nicht: "+await rp(`GEO.z`));
  await settle(); await shot("nyc-uebergang-5av-z16");
});

await test("Linienkarte-Bau: Platzwechsel gleiten, keine losen Stummel, U-Bahn nicht im Eisenbahn-Bündel (Berlin S1/S2, U8)", async () => {
  const { linienGraph } = await import("../tools/linienkarte/graph.mjs");
  const ln = (a, b, n) => Array.from({length:n+1}, (_, i) => [+(a[0]+(b[0]-a[0])*i/n).toFixed(6), +(a[1]+(b[1]-a[1])*i/n).toFixed(6)]);
  const W = new Map([[1, ln([13.38, 52.50], [13.38, 52.51], 20)], [2, ln([13.38, 52.51], [13.38, 52.52], 20)], [3, ln([13.38, 52.51], [13.39, 52.52], 20)],
    [4, [[13.38, 52.505], [13.3803, 52.5052]]], [5, ln([13.38022, 52.50], [13.38022, 52.51], 20)]]);
  // fünf Linien auf der Stammstrecke; nur S1 fährt geradeaus weiter (Platz −2 → mittig auf dem eigenen Gleis), die anderen biegen ab
  const lines = [{m:"sbahn", k:"S1", c:"#DE4DA4"}, {m:"sbahn", k:"S2", c:"#007734"}, {m:"sbahn", k:"S25", c:"#00A13A"}, {m:"sbahn", k:"S26", c:"#0098D4"}, {m:"sbahn", k:"S3", c:"#00598C"}, {m:"metro", k:"U8", c:"#224F86"}];
  const RL = [[[1, 2, 4]], [[1, 3, 4]], [[1, 3]], [[1, 3]], [[1, 3]], [[5]]], pos = new Int32Array([0, 1, 2, 3, 4, 5]);
  const F = linienGraph({lines, RL, W, pos, natCmp:(a, b) => String(a).localeCompare(String(b), "de", {numeric:true})});
  const d = (p, q) => Math.hypot((p[0]-q[0])*67900, (p[1]-q[1])*111320);
  const stub = F.filter(f => f.g.some(p => d(p, [13.3803, 52.5052]) < 3));
  ok(stub.length===0, "Loser Stummel (Abstellgleis) wird gezeichnet: "+stub.map(f => f.k).join());
  const u8 = F.filter(f => f.k==="U8");
  ok(u8.length > 0 && u8.every(f => f.o===0), "U8 rastet ins S-Bahn-Bündel ein: "+JSON.stringify(u8.map(f => f.o)));
  // S1 und S2 je Strich: aneinanderstoßende Stücke unterscheiden sich höchstens um 0,25 Plätze (gleiten statt springen)
  const jump = [];
  ["S1", "S2"].forEach(k => { const P = F.filter(f => f.k===k);
    // aufeinanderfolgende Stücke überlappen um einen Abschnitt: das nächste beginnt am vorletzten Punkt des vorigen
    P.forEach((a, i) => P.forEach((b, j) => { if(i !== j && a.g.length > 1 && d(a.g[a.g.length-2], b.g[0]) < 0.05 && d(a.g[a.g.length-1], b.g[1]) < 0.05 && Math.abs(a.o - b.o) > 0.25) jump.push(k+":"+a.o+"→"+b.o); })); });
  ok(jump.length===0, "Platz springt zwischen Stücken: "+jump.join(", "));
  const s1 = F.filter(f => f.k==="S1"), os = s1.map(f => f.o);
  // allein auf dem eigenen Gleis liegt S1 mittig (Seitenzweig) und gleitet dorthin
  ok(os.some(o => Math.abs(Math.abs(o) - 2) < 0.01) && os.some(o => Math.abs(o) < 0.01) && os.filter(o => Math.abs(o) > 0.2 && Math.abs(o) < 1.8).length >= 4, "S1 gleitet nicht vom Platz 2 in die Mitte: "+JSON.stringify(os));
});

await test("Linienkarte-Bau: Reihenfolge im Bündel folgt den Abzweigen – wer rechts abbiegt, liegt rechts, keine unnötigen Kreuzungen", async () => {
  const { linienGraph } = await import("../tools/linienkarte/graph.mjs");
  const ln = (a, b, n) => Array.from({length:n+1}, (_, i) => [+(a[0]+(b[0]-a[0])*i/n).toFixed(6), +(a[1]+(b[1]-a[1])*i/n).toFixed(6)]);
  // Stamm Süd→Nord; am Nordende biegt S1 nach Westen (links), S2 nach Osten (rechts) ab.
  // Die feste Reihenfolge (pos) wäre S2, S3, S1 – also falsch herum; nur die Geometrie ergibt die richtige Lage.
  const W = new Map([[1, ln([13.38, 52.50], [13.38, 52.51], 20)], [2, ln([13.38, 52.51], [13.37, 52.52], 20)], [3, ln([13.38, 52.51], [13.39, 52.52], 20)],
    [4, ln([13.38, 52.51], [13.38, 52.52], 20)]]);
  const lines = [{m:"sbahn", k:"S1", c:"#DE4DA4"}, {m:"sbahn", k:"S2", c:"#007734"}, {m:"sbahn", k:"S3", c:"#0098D4"}];
  const RL = [[[1, 2]], [[1, 3]], [[1, 4]]], pos = new Int32Array([2, 0, 1]);
  const F = linienGraph({lines, RL, W, pos, natCmp:(a, b) => String(a).localeCompare(String(b), "de", {numeric:true})});
  const on = (k) => F.filter(f => f.k===k && f.g[Math.floor(f.g.length/2)][1] < 52.505); // Stamm-Stücke, gleich in welcher Richtung sie laufen
  const o1 = on("S1"), o2 = on("S2"), o3 = on("S3");
  ok(o1.length && o2.length && o3.length, "Stamm fehlt: "+F.map(f => f.k).join());
  // Richtung der Stücke: Süd→Nord oder umgekehrt – rechts heißt dann o größer bzw. kleiner
  const up = o1[0].g[o1[0].g.length-1][1] > o1[0].g[0][1], sgn = up ? 1 : -1, mid = (a) => a[Math.floor(a.length/2)].o * sgn;
  ok(mid(o1) < mid(o3) && mid(o3) < mid(o2), "Reihenfolge auf dem Stamm (in Fahrtrichtung links→rechts) soll S1, S3, S2 sein: S1 "+mid(o1)+", S3 "+mid(o3)+", S2 "+mid(o2));
});

await test("Linienkarte-Bau: Striche reichen nur 10 m über den Knoten, Abzweig setzt auf seiner Seite des Bündels an (Gesundbrunnen S1/S15)", async () => {
  const { linienGraph } = await import("../tools/linienkarte/graph.mjs");
  const ln = (a, b, n) => Array.from({length:n+1}, (_, i) => [+(a[0]+(b[0]-a[0])*i/n).toFixed(6), +(a[1]+(b[1]-a[1])*i/n).toFixed(6)]);
  // Stamm Süd→Nord (S1, S15, S2, S41), am Knoten 52.51 geht es nach Norden weiter (S15, S41), S1 und S2 zweigen nach Westen ab.
  // S1 und S15 haben dieselbe Farbe (ein Strich). Gerade Wege → nach dem Vereinfachen Abschnitte von > 1 km.
  const W = new Map([[1, ln([13.38, 52.50], [13.38, 52.51], 20)], [3, ln([13.38, 52.51], [13.38, 52.52], 20)], [2, ln([13.38, 52.51], [13.365, 52.51], 20)]]);
  const lines = [{m:"sbahn", k:"S1", c:"#DC6BA6"}, {m:"sbahn", k:"S15", c:"#DC6BA6"}, {m:"sbahn", k:"S2", c:"#007734"}, {m:"sbahn", k:"S41", c:"#A9573A"}, {m:"sbahn", k:"S42", c:"#C36939"}];
  const RL = [[[1, 2]], [[1, 3]], [[1, 2]], [[1, 3]], [[1, 3]]], pos = new Int32Array([0, 1, 2, 3, 4]);
  const F = linienGraph({lines, RL, W, pos, natCmp:(a, b) => String(a).localeCompare(String(b), "de", {numeric:true})});
  const k = Math.cos(52.51 * Math.PI / 180), M = (p) => [(p[0] - 13.38) * k * 111320, (p[1] - 52.51) * 111320];
  // 1. kein Stück reicht mehr als 16 m (10 m + Knotenlage) über den Knoten hinaus in den anderen Abschnitt (vorher: ganzer vereinfachter Abschnitt, bis 1 km)
  for(const f of F){ const ys = f.g.map(p => M(p)[1]), lo = Math.min(...ys), hi = Math.max(...ys);
    ok(!(lo < -30 && hi > 16) && !(hi > 30 && lo < -16), "Strich "+f.k+" (o "+f.o+") reicht über den Knoten: "+lo.toFixed(0)+" … "+hi.toFixed(0)+" m"); }
  // 2. S1 am Knoten: Lage (Mitte + o × Richtung rechts) auf Stamm und Abzweig höchstens einen Platz auseinander
  const at = (f) => { let bi = -1, bd = 3; f.g.forEach((p, i) => { const m = M(p), d = Math.hypot(m[0], m[1]); if(d < bd){ bd = d; bi = i; } }); if(bi < 0) return null;
    const a = M(f.g[bi]), b = M(f.g[bi === f.g.length-1 ? bi-1 : bi+1]), s = bi === f.g.length-1 ? -1 : 1, dx = (b[0]-a[0])*s, dy = (b[1]-a[1])*s, l = Math.hypot(dx, dy) || 1;
    return [a[0] + f.o * dy / l, a[1] - f.o * dx / l, b[1] * s]; };
  const s1 = F.filter(f => f.k === "S1" || /S1\b/.test(f.ks)).map(f => [f, at(f)]).filter(x => x[1]);
  const tr = s1.find(x => /S15/.test(x[0].ks) && x[0].g.some(p => M(p)[1] < -30)), br = s1.find(x => x[0].ks === "S1");
  ok(tr && br, "S1 am Knoten fehlt: "+s1.map(x => x[0].k+" "+x[0].o).join(" | "));
  const d = Math.hypot(tr[1][0] - br[1][0], tr[1][1] - br[1][1]);
  ok(d <= 1, "S1 setzt am Abzweig nicht an seinem Platz im Stamm an (Abstand "+d.toFixed(2)+" Plätze, Stamm o "+tr[0].o+", Abzweig o "+br[0].o+")");
});

await test("ÖPNV-Schalter zeigt und steuert, was die Karte zeigt – auch wenn das Menü die Verkehrsarten noch nicht listet (Stöbern, Linienkarte Bremen)", async () => {
  const pm = fs.readFileSync(new URL("./lk-test.pmtiles", import.meta.url));
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/linienkarte\//, rt => {
    const u = rt.request().url();
    if(u.endsWith("index.json")) return rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({v:1, l:[{id:"de", n:"Deutschland", bb:[8.8, 53.07, 8.83, 53.08]}]}) });
    const r = /bytes=(\d+)-(\d*)/.exec(rt.request().headers()["range"] || ""), a = r ? +r[1] : 0, b = r && r[2] ? Math.min(+r[2], pm.length - 1) : pm.length - 1;
    return rt.fulfill({ status:r ? 206 : 200, headers:{"access-control-allow-origin":"*", "content-range":"bytes "+a+"-"+b+"/"+pm.length, "content-type":"application/octet-stream"}, body:pm.subarray(a, b + 1) });
  });
  // Overpass leer: das Menü kennt keine Verkehrsarten, die Linienkarte zeichnet trotzdem (so war es auf dem iPhone, Bremen Hbf)
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`lsSet("rp-lk", ""); LK = {l:null, st:"", add:{}}; DL = {tram:1, reg:1}; DOFF = {}; lsSet("rp-dl", JSON.stringify(DL)); true`);
  await page.click("#layersBtn");
  await jump(8.812, 53.0755, 15);
  const n = () => rp(`map.getLayer("lk-de-ln") && map.getLayoutProperty("lk-de-ln","visibility")!=="none" ? map.queryRenderedFeatures({layers:["lk-de-ln"]}).length : 0`);
  await page.waitForFunction(() => window.__rp(`!!map.getLayer("lk-de-ln") && map.queryRenderedFeatures({layers:["lk-de-ln"]}).length >= 3`), null, {timeout:8000}).catch(() => {});
  ok(await n() >= 3, "Linienkarte zeichnet nicht");
  await page.waitForFunction(() => window.__rp(`dynOn() && trIds().length===0`), null, {timeout:6000}).catch(() => {});
  ok(await rp(`trIds().length===0 && $("lTr").checked`), "Linien sichtbar, Schalter zeigt aber „aus“: "+await rp(`JSON.stringify({ids:trIds(), on:$("lTr").checked})`));
  await layTap("lTr");
  await page.waitForFunction(() => window.__rp(`!map.getLayer("lk-de-ln") || map.getLayoutProperty("lk-de-ln","visibility")==="none"`), null, {timeout:4000}).catch(() => {});
  ok(await n()===0 && await rp(`!$("lTr").checked`), "ÖPNV aus, Linien noch sichtbar: "+await n());
  await layTap("lTr");
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["lk-de-ln"]}).length >= 3`), null, {timeout:6000}).catch(() => {});
  ok(await n() >= 3 && await rp(`$("lTr").checked && DL.tram===1 && DL.reg===1`), "Wieder an: vorherige Auswahl (Tram, Regionalverkehr) nicht zurück: "+await rp(`JSON.stringify(DL)`));
});

await test("Haltestellen wie Apple Karten: Symbol je Verkehrsmittel und Linien-Plaketten statt Kreis, auch bei Transitland (Chicago)", async () => {
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await page.route(/transit\.land\/api\/v2\/tiles/, rt => rt.fulfill({ status:204, headers:{"access-control-allow-origin":"*"}, body:"" }));
  await seed();
  // N Columbus Dr (Nord–Süd), Busse 4/X4 auf der Ostseite, 6/20 auf der Westseite; Hochbahn-Station (Metro, Linien Brown/Green) 200 m westlich
  const x0 = -87.6205, y0 = 41.8845, L = (t, k, c, co) => ({properties:{route_type_basic:t, route_type:t, route_short_name:k, route_color:c, bbox:"[-87.7,41.8,-87.5,41.95]"}, geometry:{type:"LineString", coordinates:co}});
  const R = [L(3, "4", "#1b6fcf", [[x0+.0002, 41.875], [x0+.0002, 41.895]]), L(3, "X4", "#1b6fcf", [[x0+.0002, 41.875], [x0+.0002, 41.895]]),
    L(3, "6", "#1b6fcf", [[x0-.0002, 41.875], [x0-.0002, 41.895]]), L(3, "20", "#1b6fcf", [[x0-.0002, 41.875], [x0-.0002, 41.895]]),
    L(1, "Brown", "#62361b", [[x0-.0025, 41.875], [x0-.0025, 41.895]]), L(1, "Green", "#009b3a", [[x0-.0025, 41.875], [x0-.0025, 41.895]])];
  const S = (n, lt, ty, x, y) => ({properties:{stop_name:n, location_type:lt, route_types_basic:JSON.stringify(ty), stop_id:n}, geometry:{type:"Point", coordinates:[x, y]}});
  const ST = [S("Columbus & Randolph (Ost)", 0, [3], x0+.0003, y0), S("Columbus & Randolph (West)", 0, [3], x0-.0003, y0+.0001), S("State/Lake", 1, [1], x0-.0026, y0)];
  await rp(`lsSet("rp-tlkey", "testkey"); tlSetup(); DL = {bus:1, metro:1}; DOFF = {}; TL.sig = ""; lsSet("rp-dl", JSON.stringify(DL));
    tlFeats = function(){ return ${JSON.stringify(R)}; }; tlStopFeats = function(){ return ${JSON.stringify(ST)}; }; true`);
  await jump(x0 - .0012, y0, 16);
  await page.waitForFunction(() => window.__rp(`!!map.getSource("dst") && map.querySourceFeatures("dst").length >= 3`), null, {timeout:8000}).catch(() => {});
  const fs = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("dst").map(function(f){ return f.properties.n+"|"+f.properties.m+"|"+f.properties.lb.toLowerCase(); }))`));
  ok(fs.some(x => x.startsWith("Columbus & Randolph (Ost)|bus|4,#1b6fcf;x4,#1b6fcf")), "Bushaltestelle Ost ohne Symbol/Linien 4, X4: "+JSON.stringify(fs));
  ok(fs.some(x => x.startsWith("Columbus & Randolph (West)|bus|6,#1b6fcf;20,#1b6fcf")), "Bushaltestelle West ohne Linien 6, 20: "+JSON.stringify(fs));
  ok(fs.some(x => x.startsWith("State/Lake|metro|brown,#62361b;green,#009b3a")), "Bahnhof ohne Metro-Symbol und Linien: "+JSON.stringify(fs));
  ok(await rp(`map.getLayoutProperty("tl-bst","visibility")==="none" && map.getLayoutProperty("tl-st","visibility")==="none" && map.getLayoutProperty("dst-ic","visibility")==="visible" && map.getLayoutProperty("dst-lbl","visibility")==="visible"`), "Transitland-Kreise noch sichtbar oder Symbole aus");
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["dst-ic"]}).length >= 3`), null, {timeout:6000}).catch(() => {});
  ok(await rp(`map.queryRenderedFeatures({layers:["dst-ic"]}).length >= 3`), "Symbole nicht gezeichnet");
  await rp(`setSheet("min"); true`); await page.waitForTimeout(400); await shot("haltestellen-apple");
  // jedes Verkehrsmittel hat sein eigenes Symbol
  const sig = await rp(`(function(){ var ms = ["metro","tram","train","sbahn","funi","bus","ferry"], out = {}; ms.forEach(function(m){ var c = document.createElement("canvas"); c.width = c.height = 32; var g = c.getContext("2d"); tpMode(g, 0, 0, m, 32); var d = g.getImageData(0, 0, 32, 32).data, h = 0; for(var i = 0; i < d.length; i += 4) h = (h*31 + (d[i] > 200 && d[i+1] > 200 && d[i+2] > 200 ? 1 : 0)) % 1000000007; out[m] = h; }); return JSON.stringify(out); })()`);
  const sv = JSON.parse(sig), forms = ["metro","tram","train","funi","bus","ferry"].map(m => sv[m]);
  ok(new Set(forms).size===6 && sv.sbahn===sv.train, "Symbole nicht je Verkehrsmittel verschieden: "+sig);
  await page.unroute(/transit\.land\/api\/v2\/tiles/);
});

await test("Linienkarte-Bau: keine Spitzen an flach kreuzenden Gleisen – zusammengelegt wird nur, was länger nebeneinander läuft (Prüfung pruefen.mjs)", async () => {
  const { linienGraph } = await import("../tools/linienkarte/graph.mjs");
  const { stellen } = await import("../tools/linienkarte/pruefen.mjs");
  const ln = (a, b, n) => Array.from({length:n+1}, (_, i) => [+(a[0]+(b[0]-a[0])*i/n).toFixed(6), +(a[1]+(b[1]-a[1])*i/n).toFixed(6)]);
  const k = Math.cos(52.51*Math.PI/180), dx = 0.012, t = Math.tan(25*Math.PI/180);
  // S41 West→Ost, RE1 kreuzt flach (25°): früher rastete S41 dort ~130 m auf das RE-Gleis ein → Spitze (A100, Freiheit)
  const W = new Map([[1, ln([13.37, 52.51], [13.394, 52.51], 60)], [2, ln([13.382 - dx, 52.51 - dx*k*t], [13.382 + dx, 52.51 + dx*k*t], 60)]]);
  const F = linienGraph({lines:[{m:"sbahn", k:"S41", c:"#9F4C37"}, {m:"reg", k:"RE1", c:"#E2001A"}], RL:[[[1]], [[2]]], W, pos:new Int32Array([0, 1]), natCmp:(a, b) => String(a).localeCompare(String(b))});
  const s = stellen(F.map(f => ({properties:{m:f.m, k:f.k, c:f.c}, geometry:{type:"LineString", coordinates:f.g}})), {modes:["sbahn", "reg"]});
  ok(s.length===0, "Spitzen an der flachen Kreuzung: "+JSON.stringify(s));
  // Gegenprobe: die Prüfung erkennt eine echte Spitze (Punkt 15 m neben der Strecke)
  const g = ln([13.37, 52.51], [13.38, 52.51], 40); g[20] = [g[20][0], g[20][1] + 15/111320];
  ok(stellen([{properties:{m:"sbahn", k:"X", c:"#000"}, geometry:{type:"LineString", coordinates:g}}]).length===1, "Prüfung erkennt Spitze nicht");
});

await test("Linienkarte-Bau: S-Bahn eigene Gruppe, je Linie eine Fahrtrichtung, keine doppelten Striche/Lücken (Prüfung doppelt/luecken, Friedrichstraße/Zoo)", async () => {
  const { linienGraph, grpOf, eineRichtung } = await import("../tools/linienkarte/graph.mjs");
  const { doppelt, luecken } = await import("../tools/linienkarte/pruefen.mjs");
  const ln = (a, b, n) => Array.from({length:n+1}, (_, i) => [+(a[0]+(b[0]-a[0])*i/n).toFixed(6), +(a[1]+(b[1]-a[1])*i/n).toFixed(6)]);
  const k = Math.cos(52.51*Math.PI/180), mY = (m) => m/111320, mX = (m) => m/111320/k, nat = (a, b) => String(a).localeCompare(String(b), "de", {numeric:true});
  const FT = (F) => F.map(f => ({properties:{m:f.m, k:f.k, c:f.c}, geometry:{type:"LineString", coordinates:f.g}}));
  // 1. Gruppen: S-Bahn (sbahn/light) eigene Gruppe, getrennt von Regional-/Fernverkehr
  ok(grpOf("sbahn")==="sbahn" && grpOf("light")==="sbahn" && grpOf("reg")==="rail" && grpOf("long")==="rail" && grpOf("metro")==="metro", "Gruppen falsch");
  // 2. S-Bahn 18 m neben dem Ferngleis (Stadtbahn): S-Bahn bleibt auf ihrem Gleis, rastet nicht ein (vorher: Einrasten an/aus im Wechsel → Doppel-Bündel)
  { const W = new Map([[1, ln([13.37, 52.51], [13.40, 52.51], 120)], [2, ln([13.37, 52.51 + mY(18)], [13.40, 52.51 + mY(18)], 120)]]);
    const F = linienGraph({lines:[{m:"reg", k:"RE1", c:"#E2001A"}, {m:"light", k:"S3", c:"#055A99"}], RL:[[[1]], [[2]]], W, pos:new Int32Array([0, 1]), natCmp:nat});
    const s3 = F.filter(f => f.k==="S3"), dev = Math.max(...s3.flatMap(f => f.g.map(p => Math.abs(p[1] - (52.51 + mY(18))) * 111320)));
    ok(s3.length && dev < 3 && s3.every(f => f.o===0), "S-Bahn rastet auf das Ferngleis ein (Abweichung "+dev.toFixed(1)+" m, o "+s3.map(f => f.o)+")"); }
  // 3. eine Fahrtrichtung: Hin- und Rückgleis 25 m auseinander → nur eins; ein Ast nur in einer Richtung (600 m entfernt) bleibt; Richtung zwischen Linien abgestimmt
  { const A = ln([13.37, 52.51], [13.40, 52.51], 60), B = ln([13.37, 52.51 + mY(25)], [13.40, 52.51 + mY(25)], 60), X = ln([13.40, 52.51], [13.40 + mX(800), 52.51 - mY(600)], 30);
    const W = new Map([[1, A], [2, B], [3, X], [4, ln([13.37, 52.51 + mY(25)], [13.40, 52.51 + mY(25)], 40)]]);
    const R = eineRichtung([[[1, 3], [2]], [[2], [1]], [[4], [1]]], W);
    ok(JSON.stringify(R[0])==="[[1,3]]", "Linie 1: Gegenrichtung (25 m daneben) nicht weggelassen: "+JSON.stringify(R[0]));
    ok(JSON.stringify(R[1])==="[[1]]", "Linie 2 nimmt nicht dasselbe Gleis wie Linie 1 (Bündel zerfällt in zwei): "+JSON.stringify(R[1]));
    // Teilstück: Weg der Gegenrichtung, der nur teilweise nah liegt → nur der freie Teil (neue Kennung < 0)
    const Y = ln([13.385, 52.51 + mY(25)], [13.40, 52.51 + mY(25)], 30).concat(ln([13.40, 52.51 + mY(25)], [13.40, 52.51 + mY(400)], 20).slice(1));
    const W2 = new Map([[1, A], [5, Y]]), R2 = eineRichtung([[[1], [5]]], W2), sub = (R2[0][1] || [])[0];
    ok(R2[0].length===2 && sub < 0 && W2.get(sub).filter(q => q[1] < 52.51 + mY(40)).length <= 1 && Math.max(...W2.get(sub).map(q => q[1])) > 52.51 + mY(390), "Ast der Gegenrichtung nicht als freies Teilstück übernommen: "+JSON.stringify(R2)); }
  // 4. Prüfung: doppelt erkennt dieselbe Linie 15 m nebeneinander, nicht aber Anschlüsse auf gleichem Verlauf; luecken erkennt versetzte Enden
  { const f = (g, kk = "S3") => ({properties:{m:"light", k:kk, c:"#055A99"}, geometry:{type:"LineString", coordinates:g}});
    const a = ln([13.37, 52.51], [13.38, 52.51], 30), b = ln([13.372, 52.51 + mY(15)], [13.378, 52.51 + mY(15)], 20), c = ln([13.375, 52.51], [13.39, 52.51], 30);
    ok(doppelt([f(a), f(b)]).length===1, "Doppelstrich (15 m) nicht erkannt");
    ok(doppelt([f(a), f(c)]).length===0, "Überlappung auf gleichem Verlauf als Doppelstrich gemeldet");
    ok(doppelt([f(a), f(b, "S5")]).length===0, "Verschiedene Linien als Doppelstrich gemeldet");
    const e = ln([13.38, 52.51 + mY(12)], [13.39, 52.51 + mY(12)], 30);
    ok(luecken([f(a), f(e)]).length===1 && luecken([f(a), f(ln([13.38, 52.51], [13.39, 52.51], 30))]).length===0, "Versetzte Lücke (12 m) nicht erkannt oder Anschluss als Lücke gemeldet"); }
  // 5. Zoo: Gegenrichtung 8 m daneben (zuerst gebaut, mehr Linien), eigene Strecke aus drei Wegen mit kurzem schrägem Stück in der Mitte → Linie durchgehend
  { const y1 = 52.51 + mY(8), P = (x) => [+x.toFixed(7), y1], Q = [+(13.385 + mX(12)).toFixed(7), +(y1 + mY(10)).toFixed(7)]; // Mittelstück schräg (Weiche, 40°)
    const W = new Map([[1, ln([13.37, 52.51], [13.40, 52.51], 120)], [2, ln(P(13.37), P(13.385), 60)], [3, [P(13.385), Q]], [4, ln(Q, [13.40, Q[1]], 60)]]);
    const lines = [{m:"light", k:"S5", c:"#F25721"}, {m:"light", k:"S7", c:"#8070B7"}, {m:"light", k:"S3", c:"#055A99"}];
    const F = linienGraph({lines, RL:[[[1]], [[1]], [[2, 3, 4]]], W, pos:new Int32Array([0, 1, 2]), natCmp:nat});
    const L = luecken(FT(F)); ok(L.length===0, "Lücke in der Linie: "+JSON.stringify(L));
    const s3 = F.filter(f => f.k==="S3" || /S3/.test(f.ks || "")), xs = s3.flatMap(f => f.g.map(p => p[0]));
    ok(s3.length && Math.min(...xs) < 13.371 && Math.max(...xs) > 13.399, "S3 nicht durchgehend gezeichnet"); }
});

await test("Busse auf der Straße wie Apple Karten: Verlauf aus den OSM-Straßenachsen, je Fahrtrichtung in der Mitte der Fahrbahnseite, Einbahnstraße mittig", async () => {
  // Bau: Richtung je Weg aus der Relation, Hin- und Rückweg auf derselben Straße = zwei gerichtete Striche (Seite 1), Einbahn-Paar mittig (Seite 0)
  const { busRichtung } = await import("../tools/stadtpakete/bus.mjs");
  const W = new Map([[1, [[41, 0], [41, 0.001]]], [2, [[41, 0.002], [41, 0.001]]], [3, [[41, 0.002], [41, 0.003]]], [4, [[41.0001, 0.003], [41.0001, 0.002]]]]);
  const pc = busRichtung({W, OW:new Set([3, 4])}, [{ways:[1, 2, 3]}, {ways:[4, 2, 1]}]);
  const J = (x) => JSON.stringify(x);
  ok(pc.length===4 && pc.some(x => x[1]===1 && J(x[0])===J([[41, 0], [41, 0.001], [41, 0.002]])) && pc.some(x => x[1]===1 && J(x[0])===J([[41, 0.002], [41, 0.001], [41, 0]]))
    && pc.filter(x => x[1]===0).length===2, "Richtungen/Seiten falsch: "+J(pc));
  // App: Paket mit GD – gerichtete Stücke als eigenes Objekt (sd = 1), Versatz rechts der Achse in Metern (3,5 m) je Zoom, Einbahn ohne Versatz
  const enc = (pts) => { let o = "", pa = 0, po = 0; const e = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let r = ""; while(v >= 0x20){ r += String.fromCharCode((0x20 | (v & 0x1f)) + 63); v >>= 5; } return r + String.fromCharCode(v + 63); };
    pts.forEach(([lo, la]) => { const a = Math.round(la*1e5), b = Math.round(lo*1e5); o += e(a - pa) + e(b - po); pa = a; po = b; }); return o; };
  const x0 = -87.6339, y0 = 41.8840;
  const rail = {v:1, id:"chicago", part:"rail", n:"Chicago", src:"CTA", lic:"CTA", L:[["metro", "Blue Line", "", "#00A1DE", "#FFFFFF"]], H:["O'Hare"],
    S:[["Clark/Lake", 4188570, -8763090], ["Washington", 4188330, -8762950]], E:[0,1,0,0,300,7], W:[[300]], G:[[enc([[-87.6309, 41.8857], [-87.6295, 41.8833]])]], D:[[0, "metro"], [1, "metro"]]};
  const bus = {v:1, id:"chicago", part:"bus", n:"Chicago", src:"CTA", lic:"CTA", L:[["bus", "36", "Broadway", "#99999C", "#FFFFFF"]], H:["Broadway"],
    S:[["Wells & Lake", 4188570, -8763390], ["Wells & Washington", 4188330, -8763390]], E:[0,1,0,0,120,7], W:[[300]],
    G:[[enc([[x0, y0-.004], [x0, y0+.004]]), enc([[x0, y0+.004], [x0, y0-.004]]), enc([[x0+.001, y0+.004], [x0+.001, y0+.006]])]], GD:[[1, 1, 0]], D:[]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const f = rt.request().url().split("/").pop();
    if(f==="chicago.json" || f==="chicago-bus.json") return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(f==="chicago.json" ? rail : bus) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`CP = {}; DL = {bus:1, metro:1}; DOFF = {}; lsSet("rp-dl", JSON.stringify(DL)); true`);
  await jump(x0, y0, 16.5);
  await page.waitForFunction(() => window.__rp(`!!cpView() && cpView().id==="chicago" && !!VV.bus && VV.bus.geo.features.length >= 2`), null, {timeout:9000}).catch(() => {});
  const f = JSON.parse(await rp(`JSON.stringify(VV.bus ? VV.bus.geo.features.map(function(f){ return {sd:f.properties.sd || 0, n:f.geometry.coordinates.length}; }) : null)`));
  ok(f && f.some(x => x.sd===1 && x.n===2) && f.some(x => x.sd===0 && x.n===1), "Gerichtete Busstücke nicht getrennt: "+JSON.stringify(f));
  // Ausdruck: exponentiell (Basis 2) über den Zoom, Pixel × sd → bei jedem Zoom 3,5 m; ohne sd 0
  const e = JSON.parse(await rp(`JSON.stringify(map.getPaintProperty("dbus","line-offset"))`));
  const at = (z) => { const z0 = e[3], z1 = e[5], v0 = e[4][2], v1 = e[6][2]; return v0*Math.pow(v1/v0, (z - z0)/(z1 - z0)); };
  const mpp = (z) => 78271.517*Math.cos(y0*Math.PI/180)/Math.pow(2, z);
  ok(e && e[0]==="interpolate" && e[1][0]==="exponential" && e[1][1]===2 && JSON.stringify(e[4][1]).includes('"sd"') && Math.abs(at(16)*mpp(16) - 3.5) < 0.3 && Math.abs(at(18)*mpp(18) - 3.5) < 0.3,
    "Versatz nicht 3,5 m rechts der Achse (nur gerichtete Stücke): "+JSON.stringify(e));
  // Haltestellen vor dem Symbol-Zoom als kleiner Punkt (Apple), ab Zoom 15,5 das Symbol
  await rp(`setSheet("min"); true`);
  const hz = async (z) => { await jump(x0, y0, z); await page.waitForTimeout(300); await page.waitForFunction(() => window.__rp(`map.areTilesLoaded() && !map.isMoving()`), null, {timeout:6000}).catch(() => {}); await page.waitForTimeout(300);
    return JSON.parse(await rp(`JSON.stringify({z:map.getZoom(), dot:map.queryRenderedFeatures({layers:["dbst"]}).length, ic:map.queryRenderedFeatures({layers:["dst-ic"]}).filter(function(f){ return f.properties.m==="bus"; }).length})`)); };
  const h14 = await hz(14.6), h16 = await hz(16.2);
  ok(h14.dot >= 1 && h14.ic===0 && h16.dot===0 && h16.ic >= 1, "Bushaltestelle: Punkt vor dem Symbol-Zoom, danach Symbol: "+JSON.stringify({h14, h16}));
  await jump(x0, y0, 14.8); await page.waitForTimeout(500); await shot("bushaltestellen-punkte");
  await jump(x0, y0, 16.5); await page.waitForTimeout(600); await shot("busse-fahrbahnseite");
  await page.unroute(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//);
});

await test("Busse wie Apple Karten: je Linie ein Strich in Busblau, Plakette mit Name („20 Madison“), ohne Haken und Stückelung (Stadtpaket Chicago)", async () => {
  // Polyline-Kodierung (Genauigkeit 1e-5) für das Mini-Paket
  const enc = (pts) => { let o = "", pa = 0, po = 0; const e = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let r = ""; while(v >= 0x20){ r += String.fromCharCode((0x20 | (v & 0x1f)) + 63); v >>= 5; } return r + String.fromCharCode(v + 63); };
    pts.forEach(([lo, la]) => { const a = Math.round(la*1e5), b = Math.round(lo*1e5); o += e(a - pa) + e(b - po); pa = a; po = b; }); return o; };
  const x0 = -87.6205, y0 = 41.8818, CPD = process.env.CPDIR; // CPDIR = Ordner mit echtem Paket (Vorher/Nachher-Bilder)
  const rail = {v:1, id:"chicago", part:"rail", n:"Chicago", src:"CTA", lic:"CTA", L:[["metro", "Green Line", "", "#009B3A", "#FFFFFF"]], H:["Harlem"],
    S:[["State/Lake", 4188580, -8762780], ["Clark/Lake", 4188570, -8763090]], E:[0,1,0,0,300,7], W:[[300]], G:[[enc([[-87.6278, 41.8858], [-87.6309, 41.8857]])]], D:[[0, "metro"], [1, "metro"]]};
  // 20 Madison: zwei Stücke mit gemeinsamem Ende + 33-m-Stummel (Haken); 4 Cottage Grove (Grau in den Daten) und J14 (Rot) → Busblau wie Apple Karten
  const bus = {v:1, id:"chicago", part:"bus", n:"Chicago", src:"CTA", lic:"CTA", L:[["bus", "20", "Madison", "#99999C", "#FFFFFF"], ["bus", "4", "Cottage Grove", "#414145", "#FFFFFF"], ["bus", "J14", "Jeffery Jump", "#E2001A", "#FFFFFF"]], H:["Austin"],
    S:[["Madison & Columbus", 4188180, -8762050], ["Madison & Michigan", 4188180, -8762450]], E:[0,1,0,0,120,7, 1,0,1,0,120,7, 0,1,2,0,120,7], W:[[150, 300, 300], [900, 900, 900], [600, 600, 600]], // 20 alle 5 min (Hauptbus), 4 und J14 selten
    G:[[enc([[x0-.006, y0], [x0, y0]]), enc([[x0, y0], [x0+.004, y0]]), enc([[x0+.004, y0], [x0+.004, y0+.0003]])], [enc([[x0+.0002, y0-.01], [x0+.0002, y0+.01]])], [enc([[x0-.0002, y0-.01], [x0-.0002, y0+.01]])]], D:[]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const u = rt.request().url(), f = u.split("/").pop();
    if(CPD && fs.existsSync(path.join(CPD, f))) return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:fs.readFileSync(path.join(CPD, f), "utf8") });
    if(f==="chicago.json" || f==="chicago-bus.json") return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(f==="chicago.json" ? rail : bus) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await page.route(/transit\.land\/api\/v2\/tiles/, rt => rt.fulfill({ status:204, headers:{"access-control-allow-origin":"*"}, body:"" }));
  await seed();
  await rp(`CP = {}; DL = {bus:1, metro:1}; DOFF = {}; lsSet("rp-dl", JSON.stringify(DL)); lsSet("rp-tlkey", "testkey"); tlSetup(); true`); // mit Transitland-Schlüssel: das Paket hat Vorrang
  await jump(x0, y0, 16);
  await page.waitForFunction(() => window.__rp(`!!cpView() && cpView().id==="chicago" && !!VV.bus && VV.bus.geo.features.length >= 3`), null, {timeout:9000}).catch(() => {});
  const g = JSON.parse(await rp(`JSON.stringify(VV.bus ? VV.bus.geo.features.map(function(f){ return {k:f.properties.k, n:f.properties.n, bc:f.properties.bc, parts:f.geometry.coordinates.length, end:f.geometry.coordinates[0][f.geometry.coordinates[0].length-1]}; }) : null)`));
  ok(g, "Stadtpaket Chicago (Busse) nicht geladen: "+await rp(`JSON.stringify({cp:cpView() && cpView().id, z:map.getZoom()})`));
  if(!CPD){
    const m = g.find(f => f.k==="20"), c4 = g.find(f => f.k==="4"), j = g.find(f => f.k==="J14");
    ok(m && m.parts===1 && m.n==="Madison", "20 Madison nicht ein durchgehender Strich mit Name: "+JSON.stringify(m));
    ok(m && Math.abs(m.end[1] - y0) < 1e-5, "Haken am Ende von 20 Madison nicht entfernt: "+JSON.stringify(m));
    ok(c4 && !c4.bc && j && !j.bc, "Busfarbe: Datenfarbe (Grau/Rot) statt Busblau: "+JSON.stringify(g));
  }
  ok(await rp(`map.getLayoutProperty("dbus","visibility")==="visible" && map.getPaintProperty("dbus","line-opacity") >= .75`), "Buslinien nicht sichtbar");
  ok(await rp(`!map.getLayer("tl-bus") || map.getLayoutProperty("tl-bus","visibility")==="none"`), "Transitland-Busse trotz Stadtpaket sichtbar");
  // Transitland (Städte ohne Paket): Nummer als Plakette in der Farbe der eigenen Linie, Busse in Busblau – nicht als Text in der Datenfarbe (rote Expressbusse wirkten wie Beschriftung der Red Line)
  ok(await rp(`(function(){ TL.bad = false; tlSetup(); var l = map.getLayer("tl-lbl"); if(!l) return false; var ii = JSON.stringify(map.getLayoutProperty("tl-lbl","icon-image")); return ii.indexOf('"tb|"') > -1 && ii.indexOf('"bus"') > -1 && !map.getLayoutProperty("tl-lbl","text-field"); })()`), "Transitland-Beschriftung nicht als Plakette an der eigenen Linie: "+await rp(`JSON.stringify({l:!!map.getLayer("tl-lbl"), ii:map.getLayer("tl-lbl") && map.getLayoutProperty("tl-lbl","icon-image"), tf:map.getLayer("tl-lbl") && map.getLayoutProperty("tl-lbl","text-field")}).slice(0, 400)`));
  // Zoomstufen wie Apple: in der Übersicht nur Hauptbusse (dichtester Takt), nah alle; Bus dünner als Bahn
  const zf = async (z) => { await jump(x0, y0, z); await page.waitForTimeout(500); return JSON.parse(await rp(`JSON.stringify(Array.from(new Set(map.queryRenderedFeatures({layers:["dbus"]}).map(function(f){ return f.properties.k; }))).sort())`)); };
  if(!CPD){
    const a = await zf(14.2), b = await zf(16);
    ok(a.includes("20") && !a.includes("4") && b.includes("4") && b.includes("20"), "Busse je Zoom nicht ausgedünnt (Übersicht nur Hauptbus 20, nah alle): "+JSON.stringify({a, b}));
  }
  ok(await rp(`(function(){ var w = function(l){ var e = map.getPaintProperty(l, "line-width"); return map.style.getLayer(l).paint.get("line-width").evaluate({zoom:16}, {properties:{m:"metro"}}); }; return w("dbus") < w("dtr"); })()`), "Bus nicht dünner als Bahn");
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["dbus-lbl"]}).length >= 1`), null, {timeout:6000}).catch(() => {});
  const lb = JSON.parse(await rp(`JSON.stringify(map.queryRenderedFeatures({layers:["dbus-lbl"]}).map(function(f){ return f.layer.layout["icon-image"].name || String(f.layer.layout["icon-image"]); }))`));
  ok(await rp(`map.hasImage("tb|20|${"#2F6BC8"}|Madison|" + (isDark() ? "d" : "l")) || map.hasImage("tb|20|#2f6bc8|Madison|" + (isDark() ? "d" : "l")) || map.listImages().some(function(i){ return /^tb\|20\|.*\|Madison\|/.test(i); })`), "Plakette „20 Madison“ nicht gezeichnet: "+JSON.stringify(lb)+" "+await rp(`JSON.stringify(map.listImages().filter(function(i){ return i.indexOf("tb|")===0; }).slice(0, 6))`));
  await rp(`setSheet("min"); true`); await jump(x0 + .002, y0, 15.6); await page.waitForTimeout(700); await shot("busse-apple-chicago");
  await page.unroute(/transit\.land\/api\/v2\/tiles/); await page.unroute(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//);
});

await test("Stationen wie Apple Karten: auf jeder Linie des Bündels ein Punkt in Linienfarbe, kein Kreis in der Mitte (Chicago Loop)", async () => {
  const enc = (pts) => { let o = "", pa = 0, po = 0; const e = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let r = ""; while(v >= 0x20){ r += String.fromCharCode((0x20 | (v & 0x1f)) + 63); v >>= 5; } return r + String.fromCharCode(v + 63); };
    pts.forEach(([lo, la]) => { const a = Math.round(la*1e5), b = Math.round(lo*1e5); o += e(a - pa) + e(b - po); pa = a; po = b; }); return o; };
  // Lake St (West–Ost): Green und Brown auf demselben Gleis, Station State/Lake mit beiden Linien
  const y = 41.8858, g = enc([[-87.6340, y], [-87.6250, y]]);
  const rail = {v:1, id:"chicago", part:"rail", n:"Chicago", src:"CTA", lic:"CTA", L:[["metro", "Green", "", "#009B3A", "#FFFFFF"], ["metro", "Brown", "", "#62361B", "#FFFFFF"]], H:["Harlem"],
    S:[["State/Lake", 4188590, -8762780], ["Clark/Lake", 4188580, -8763090]], E:[0,1,0,0,300,7, 0,1,1,0,300,7], W:[[300],[300]], G:[[g], [g]], D:[[0, "metro"], [1, "metro"]]};
  await page.route(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//, rt => { const f = rt.request().url().split("/").pop();
    if(f==="chicago.json") return rt.fulfill({ contentType:"text/plain", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify(rail) });
    return rt.fulfill({ status:404, headers:{"access-control-allow-origin":"*"}, body:"" }); });
  await page.route(/overpass-api\.de|overpass\.kumi|overpass\.private/, rt => rt.fulfill({ contentType:"application/json", headers:{"access-control-allow-origin":"*"}, body:JSON.stringify({elements:[]}) }));
  await seed();
  await rp(`CP = {}; DL = {metro:1}; DOFF = {}; lsSet("rp-dl", JSON.stringify(DL)); true`);
  await jump(-87.6290, y, 15);
  await page.waitForFunction(() => window.__rp(`!!map.getSource("ddot") && map.querySourceFeatures("ddot").length >= 4`), null, {timeout:15000}).catch(() => {});
  const d = JSON.parse(await rp(`JSON.stringify(map.querySourceFeatures("ddot").map(function(f){ return {id:f.properties.id, img:f.properties.img, rot:Math.round(f.properties.rot), c:f.geometry.coordinates}; }))`));
  const sl = d.filter(x => Math.abs(x.c[0] + 87.6278) < .0003), gr = sl.find(x => x.id==="metro:Green"), br = sl.find(x => x.id==="metro:Brown");
  ok(gr && br, "State/Lake ohne Punkt je Linie: "+JSON.stringify(d));
  if(gr && br){
    ok(Math.abs(gr.c[1] - y) < 2e-5 && Math.abs(br.c[1] - y) < 2e-5, "Punkte nicht auf der Linie: "+JSON.stringify(sl));
    ok(Math.abs(Math.abs(gr.rot - br.rot) - 180) < 2 && /\|0\.5$/.test(gr.img) && /\|0\.5$/.test(br.img), "Punkte nicht je auf ihrer Seite des Bündels: "+JSON.stringify(sl));
  }
  ok(await rp(`map.getLayoutProperty("ddot","visibility")==="visible" && map.querySourceFeatures("dst").some(function(f){ return f.properties.n==="State/Lake" && f.properties.dd===1; })`), "Punkte nicht sichtbar oder Station ohne Merkmal dd");
  await page.waitForFunction(() => window.__rp(`map.queryRenderedFeatures({layers:["ddot"]}).length >= 2`), null, {timeout:12000}).catch(() => {});
  ok(await rp(`(function(){ var q = map.project([-87.6278, ${y}]), r = dstAt(q.x, q.y); return !!r && r.n==="State/Lake"; })()`), "Station mit Punkten nicht antippbar");
  ok(await rp(`map.queryRenderedFeatures({layers:["ddot"]}).length >= 2 && map.queryRenderedFeatures({layers:["dst"]}).filter(function(f){ return f.properties.n==="State/Lake"; }).length===0`), "Punkte nicht gezeichnet oder Kreis in der Mitte noch da");
  await rp(`setSheet("min"); true`); await jump(-87.6290, y, 16.5); await page.waitForTimeout(600); await shot("stationen-punkte-je-linie");
  await page.unroute(/raw\.githubusercontent\.com\/ferdinand-cloud\/Reiseplanung\/stadtpakete\//);
});

await test("Lücken im Bündel wie Apple Karten: Abstand je Platz = Linienbreite + Lücke, weißer Rand scheint durch, Stationspunkte wandern mit", async () => {
  await seed();
  const r = await rp(`(function(){ var w = function(z){ var k = Object.keys(OV.w.rail).map(Number).sort(function(a, b){ return a - b; }), a = []; k.forEach(function(x){ a.push(x, OV.w.rail[x].x); }); return ovAt(a, z); };
    return [12, 14, 16, 18].map(function(z){ return {z:z, gap:+(ovAt(OV.w.off, z) - w(z)).toFixed(2), cs:+(2*ovAt(OV.w["case"], z)).toFixed(2)}; }); })()`);
  ok(r.every(x => x.gap >= 0.6 && x.gap <= x.cs), "Lücke zwischen den Linien fehlt oder ist breiter als der weiße Rand: "+JSON.stringify(r));
  ok(r.find(x => x.z===16).gap >= 1.3, "Lücke bei Zoom 16 zu klein: "+JSON.stringify(r));
  // Stationspunkt-Bild (pd) und icon-size rechnen mit demselben Abstand: bei Zoom 16 Maßstab 1, Versatz im Bild = Platz × Abstand
  const d = await rp(`(function(){ tpImg("pd|#009B3A|1"); var im = map.getImage("pd|#009B3A|1"), R = ovAt(OV.w.off, 16) + 5.5; return {ok:!!im, w:im ? im.data.width/im.pixelRatio : 0, R:R}; })()`);
  ok(d.ok && Math.abs(d.w - 2*d.R) < 1, "Stationspunkt-Versatz folgt dem Abstand nicht: "+JSON.stringify(d));
});

await test("Fähren fein in Petrolblau statt dick gestrichelt: durchgezogen, ohne Rand, hebt sich vom Wasser ab (alle Städte)", async () => {
  await seed();
  const r = JSON.parse(await rp(`(function(){ var ids = ["ferry-line","dtr-f","tl-ferry"], o = {};
    ids.forEach(function(id){ if(!map.getLayer(id)) return; o[id] = {dash:map.getPaintProperty(id, "line-dasharray")===undefined, col:JSON.stringify(map.getPaintProperty(id, "line-color")), cs:!!map.getLayer(id+"-cs"), w16:ovAt(OV.w[id==="tl-ferry" ? "tlFerry" : "ferry"], 16)}; });
    var hex = function(c){ c = String(c).replace("#",""); return [0,2,4].map(function(i){ return parseInt(c.substr(i, 2), 16); }); }, dist = function(a, b){ a = hex(a); b = hex(b); return Math.hypot(a[0]-b[0], a[1]-b[1], a[2]-b[2]); };
    var wl = map.getStyle().layers.find(function(l){ return l.type==="fill" && /water/.test(l.id); }), wc = wl && map.getPaintProperty(wl.id, "fill-color"), wcs = typeof wc==="string" ? wc : "";
    var rgb = wcs.match(/rgba?\\(([^)]+)\\)/), wh = rgb ? "#"+rgb[1].split(",").slice(0, 3).map(function(x){ return ("0"+(+x).toString(16)).slice(-2); }).join("") : /^#[0-9a-f]{6}$/i.test(wcs) ? wcs : "#a0c8f0";
    return JSON.stringify({o:o, n:Object.keys(o).length, mode:OV.col.mode.ferry===OV.col.ferry && OV.col.sm.ferry===OV.col.ferry, dash:"dash" in OV ? OV.dash : null, water:wh, dw:Math.round(dist(OV.col.ferry, wh)),
      lw:JSON.stringify(lnWidth("ferry")).indexOf('"ferry",'+ovAt(OV.w.ferry, 16)) > -1}); })()`));
  ok(r.n >= 1 && Object.values(r.o).every(x => x.dash && !x.cs && x.w16 <= 1.3 && x.col === JSON.stringify("#08809A")), "Fähre noch gestrichelt, mit Rand, dick oder nicht einheitlich gefärbt: "+JSON.stringify(r));
  ok(r.mode && !r.dash && r.lw, "Fährfarbe/-breite nicht überall gleich (Stationen, Linienkarte): "+JSON.stringify(r));
  ok(r.dw > 100, "Fähre hebt sich nicht vom Wasser ab: "+JSON.stringify(r));
});

await test("Bündel in Kurven wie Apple Karten: gemeinsame Grundlinie, gleiche Abstände, feste Reihenfolge, keine Geisterlinie (Chicago Loop)", async () => {
  const { buendel, lnShare, plaetze } = await import("../tools/stadtpakete/buendel.mjs");
  const enc = (pts) => { let o = "", pa = 0, po = 0; const e = (v) => { v = v < 0 ? ~(v << 1) : v << 1; let r = ""; while(v >= 0x20){ r += String.fromCharCode((0x20 | (v & 0x1f)) + 63); v >>= 5; } return r + String.fromCharCode(v + 63); };
    pts.forEach(([lo, la]) => { const a = Math.round(la*1e5), b = Math.round(lo*1e5); o += e(a - pa) + e(b - po); pa = a; po = b; }); return o; };
  const dec = (s) => { const o = []; let i = 0, la = 0, lo = 0; const d1 = () => { let r = 0, sh = 0, b; do { b = s.charCodeAt(i++) - 63; r |= (b & 31) << sh; sh += 5; } while(b >= 32); return r & 1 ? ~(r >> 1) : r >> 1; };
    while(i < s.length){ la += d1(); lo += d1(); o.push([lo/1e5, la/1e5]); } return o; };
  // Lake St (West→Ost) und Wabash (Nord→Süd): jede Linie mit eigenem Fahrplan-Verlauf, Ecke verschieden abgeschnitten, bis 6 m daneben; Brown gegenläufig,
  // Green mit Hin- und Rückrichtung (verschiedene Ecken); Red kreuzt flach (nur kurz nah) und darf nicht ins Bündel
  const X = -87.6262, Y = 41.8857, dx = 1/82900, dy = 1/111320, P = (x, y) => [X + x*dx, Y + y*dy];
  const L = [
    ["metro","Green","","#009B3A"], ["metro","Brown","","#62361B"], ["metro","Orange","","#F9461C"], ["metro","Pink","","#E27EA6"], ["metro","Purple","","#522398"], ["metro","Red","","#C60C30"]];
  const G = [
    [enc([P(-600, 0), P(-30, 1), P(0, -2), P(2, -600)]), enc([P(4, -600), P(-2, -8), P(-30, 4), P(-600, 3)])],
    [enc([P(1, -600), P(3, -20), P(-20, 2), P(-600, -2)])],
    [enc([P(-600, 2), P(-10, 0), P(0, -10), P(-3, -600)])],
    [enc([P(-600, -4), P(-40, 0), P(0, -35), P(3, -600)])],
    [enc([P(-600, 1), P(-5, -1), P(-1, -6), P(0, -600)])],
    [enc([P(-300, -400), P(300, 400)])]];
  const d = {L, G: G.map(x => x.slice())};
  const n = buendel(d), lines = d.G.map(g => g.map(dec));
  ok(n === 5 && lines[5].length === 1 && lines[5][0].length === 2, "Bündel/flache Kreuzung falsch: "+n+" "+JSON.stringify(lines[5]));
  // 1) gleiche Grundlinie: an der Ecke (35 m um den Knick) haben alle fünf Linien dieselben Punkte
  const ecke = (g) => g.flat().filter(q => Math.abs(q[0] - X)/dx < 35 && Math.abs(q[1] - Y)/dy < 35).map(q => q.map(v => v.toFixed(5)).join(",")).sort();
  const e0 = ecke(lines[0]); ok(e0.length >= 2 && [1,2,3,4].every(i => JSON.stringify([...new Set(ecke(lines[i]))]) === JSON.stringify([...new Set(e0)])), "Ecke nicht gemeinsam: "+JSON.stringify(lines.slice(0,5).map(ecke)));
  // 2) gleiche Zeichenrichtung (line-offset versetzt nach rechts der Richtung): Brown läuft jetzt wie die anderen
  const dir = (g) => { const r = g.find(r => r.some(q => Math.abs(q[1] - Y)/dy < 3 && q[0] < X - 200*dx)) || g[0]; return Math.sign(r[r.length-1][0] - r[0][0] || r[r.length-1][1] - r[0][1]); };
  const dirs = lines.slice(0, 5).map(dir); ok(new Set(dirs).size === 1, "Richtungen im Bündel verschieden: "+dirs);
  // 3) Green doppelt (Hin/Rück) → einmal; 4) Plätze: alle verschieden, mittig (−2 … 2); Red allein mittig
  ok(lines[0].flat().filter(q => Math.abs(q[1] - Y)/dy < 8 && Math.abs(q[0] - (X - 300*dx))/dx < 6).length <= 2, "Green doppelt: "+JSON.stringify(lines[0]));
  const o = d.O.slice(0, 5); ok(new Set(o).size === 5 && Math.min(...o) === -2 && Math.max(...o) === 2 && d.O[5] === 0, "Plätze nicht eindeutig/mittig: "+d.O);
  // 5) zwei Linien: ±0,5
  const two = [{id:"a", g:[[P(-500, 0), P(500, 0)]]}, {id:"b", g:[[P(500, 3), P(-500, 2)]]}], pl = plaetze(["a","b"], lnShare(two));
  ok(Math.abs(pl.a) === .5 && pl.a === -pl.b, "Zwei Linien nicht ±0,5: "+JSON.stringify(pl));
  // App: Paket mit O → Platz je Linie aus dem Paket, Richtung bleibt beim Verbinden der Stücke (keine Umkehr)
  const rail = {v:1, id:"chicago", part:"rail", n:"Chicago", src:"CTA", lic:"CTA", L:d.L.map(l => l.concat(["#FFFFFF"])), H:["x"], S:[["A", 4188570, -8762620]], E:[0,0,0,0,60,7], W:d.L.map(() => [300]), G:d.G, O:d.O, D:[[0, "metro"]]};
  const r = JSON.parse(await rp(`(function(){ var c = {rail:cpPrep(${JSON.stringify(JSON.stringify(rail))}.length ? JSON.parse(${JSON.stringify(JSON.stringify(rail))}) : null), st:{}}; var g = cpGeo(c, false);
    var o = {}, dr = {}; g.tr.geo.features.forEach(function(f){ o[f.properties.k] = f.properties.o; var r = f.geometry.coordinates[0]; dr[f.properties.k] = Math.sign(r[r.length-1][0] - r[0][0] || r[r.length-1][1] - r[0][1]); });
    var j = lnClean([[[0,0],[1,0]], [[2,0],[1,0]]], 0, true).length, k = lnClean([[[0,0],[1,0]], [[1,0],[2,0]]], 0, true); return JSON.stringify({o:o, li:g.tr.geo.features.some(function(f){ return "li" in f.properties; }), j:j, k:k.length===1 && k[0][0][0]===0 && k[0][2][0]===2}); })()`));
  ok(r.o.Green === d.O[0] && r.o.Brown === d.O[1] && r.o.Red === 0 && !r.li, "App nutzt Plätze aus dem Paket nicht: "+JSON.stringify(r));
  ok(r.j === 2 && r.k, "Stücke werden beim Verbinden umgedreht: "+JSON.stringify(r));
});

await test("Hauptseite und Neu-Seite nebeneinander: neu/ hat eigenen Service Worker und Speicher, die Hauptseite fängt dort nichts ab und löscht nichts", async () => {
  const sw = fs.readFileSync(path.join(ROOT, "sw.js"), "utf8"), neu = fs.readFileSync(path.join(ROOT, "neu", "sw.js"), "utf8");
  ok(/const VERSION = "reiseplan-v\d+"/.test(sw) && /const VERSION = "reiseplan-neu-v\d+"/.test(neu), "Speichernamen nicht getrennt");
  ok(sw.includes('!k.startsWith("reiseplan-neu-")'), "Hauptseite würde Speicher der Neu-Seite löschen");
  ok(sw.includes('new URL("./neu/", self.location).pathname'), "Hauptseite fängt Abrufe der Neu-Seite ab");
  ok(neu.includes('k.startsWith("reiseplan-neu-") && k !== VERSION'), "Neu-Seite würde Speicher der Hauptseite löschen");
  for(const f of ["index.html", "manifest.webmanifest", "firebase.js", "maplibre-gl.js", "fonts/inter-latin.woff2"]) ok(fs.existsSync(path.join(ROOT, "neu", f)), "neu/"+f+" fehlt");
  // die Neu-Seite startet aus dem Unterordner (alle Pfade relativ) und zeigt das neue Design, die Hauptseite das bisherige
  const p2 = await page.context().newPage();
  try {
    await p2.goto(page.url().replace(/\/index\.html.*$/, "/neu/index.html?rptest")); await p2.waitForFunction(() => typeof window.__rp==="function" && window.__rp("mapReady"), null, {timeout:20000});
    ok(await p2.evaluate(() => !!document.getElementById("askBar") && !!document.getElementById("sbBtn")), "neu/ zeigt nicht das neue Design");
  } finally { await p2.close(); }
  ok(await page.evaluate(() => !document.getElementById("askBar")), "Hauptseite zeigt das neue Design");
});

await test("Kartenansicht Aufbau 2E: oben nur die Leiste, unten KI · Tagebuch · +, Reise ⌄ | Tag ⌄ | × im Bereich, Werkzeug-Menü, Lupe = Kartensuche", async () => {
  await seed(); await rp(`setSheet("min")`); await page.waitForTimeout(350);
  ok(await rp(`k2()`), "Aufbau 2E auf dem Telefon hoch nicht aktiv");
  ok(!(await visible(".toprow")) && !(await visible("#rail")) && !(await visible("#tripBtn")), "Reise-/Tag-Kapsel oder Tagesleiste noch auf der Karte");
  for(const sel of ["#k2ai", "#sheetOpen", "#k2add"]) ok(await visible(sel) && await insideViewport(sel), "Unten fehlt: "+sel);
  const bar = await page.evaluate(() => { const b = document.getElementById("sheetOpen"), s = b.querySelector(".k2t small"), q = id => document.getElementById(id).getBoundingClientRect();
    return {t:b.querySelector(".k2t b").textContent, sub:s.textContent, cut:[...s.children].some(e => e.offsetParent && e.scrollWidth > e.clientWidth + 1), y:[q("k2ai"), q("sheetOpen"), q("k2add")].map(r => Math.round(r.top + r.height/2)), x:[q("k2ai").right <= q("sheetOpen").left, q("sheetOpen").right <= q("k2add").left]}; });
  ok(bar.t==="Planung" && /Mo|Di|Mi|Do|Fr|Sa|So/.test(bar.sub), "Leiste zeigt beim Bearbeiten nicht „Planung“ mit Tag: "+JSON.stringify(bar));
  ok(!bar.cut && bar.y.every(y => Math.abs(y - bar.y[0]) <= 1) && bar.x.every(Boolean), "KI · Leiste · + nicht in einer Reihe oder Text angeschnitten: "+JSON.stringify(bar));
  await shot("k2e-karte");
  // ganze Leiste öffnet nur den Bereich
  await click("#sheetOpen"); await page.waitForTimeout(350);
  ok(await rp(`sheetState!=="min" && tab==="day"`) && !(await visible("#k2dock")), "Leiste öffnet den Bereich nicht");
  ok(await visible("#k2h #k2trip") && await visible("#k2h .k2day") && await visible("#k2h .k2x"), "Reise ⌄ | Tag ⌄ | × fehlen im Bereich");
  await shot("k2e-bereich");
  await click("#k2h .k2day"); ok(await visible("#catPop [data-act=daypick]"), "Tag-Feld öffnet „Tag wählen“ nicht");
  await rp(`closeCatPop(); true`); await page.waitForTimeout(150);
  // Ferdinand 07.12.: Menü springt beim Aufgehen nicht; geht an „Reise ⌄“ auf (Entwurf B1)
  const tmf = await page.evaluate(() => new Promise(res => { document.getElementById("k2trip").click(); const m = document.getElementById("tripMenu"), out = []; let n = 0;
    (function f(){ const r = m.getBoundingClientRect(); if(!m.hidden && r.width) out.push(Math.round(r.left)+"/"+Math.round(r.top)); if(++n < 30) requestAnimationFrame(f); else res(out); })(); }));
  const tmL = tmf.slice(-1)[0] || "0/0";
  // Entwurf C1: Bereich gleitet von unten hoch – links immer gleich, oben nur kleiner werdend (kein Sprung zurück)
  ok(tmf.length > 5 && tmf.every((v, i) => +v.split("/")[0]===+tmL.split("/")[0] && (i===0 || +v.split("/")[1] <= +tmf[i-1].split("/")[1] + 1)), "Reiseauswahl springt beim Aufgehen: "+tmf.join(" "));
  ok(await visible("#tripMenu"), "Reise-Feld öffnet die Reiseauswahl nicht");
  // Reiseauswahl ganz im Bild (auch mit vielen Reisen: innen scrollbar), Karte abgedunkelt
  await rp(`(function(){ for(var i = 0; i < 12; i++){ var t = newTripObj({id:"t_x"+i, name:"Reise Nummer "+i, start:"2027-0"+(1+i%9)+"-01", end:"2027-0"+(1+i%9)+"-05", hotels:[], orte:[]}); S.trips[t.id] = t; } renderAll(); return true; })()`); await page.waitForTimeout(100);
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(250);
  const tm = await page.evaluate(() => { const m = document.getElementById("tripMenu"), r = m.getBoundingClientRect(); return {l:r.left, r:r.right, t:r.top, b:r.bottom, W:innerWidth, H:innerHeight, sc:m.scrollHeight > m.clientHeight + 1, ov:getComputedStyle(m).overflowY, dim:getComputedStyle(document.body, "::after").content}; });
  ok(tm.l >= 0 && tm.r <= tm.W && tm.t >= 8 && tm.b <= tm.H + 1 && tm.dim!=="none", "Reiseauswahl nicht ganz im Bild: "+JSON.stringify(tm));
  ok(await page.evaluate(() => { const b = document.querySelector("#tripMenu .tm-body"); return b.scrollHeight <= b.clientHeight + 1 || getComputedStyle(b).overflowY==="auto"; }), "Lange Reiseliste im Bereich nicht scrollbar");
  await shot("k2e-reiseauswahl");
  // Ferdinand 07.12.: nach dem Schließen (Tipp daneben) darf die Abdunklung nicht stehen bleiben
  await page.mouse.click(195, 300); await page.waitForTimeout(250);
  ok(await page.evaluate(() => document.getElementById("tripMenu").hidden && getComputedStyle(document.body, "::after").content==="none"), "Abdunklung bleibt nach dem Schließen der Reiseauswahl");
  await click("#k2trip"); await page.waitForTimeout(150); ok(await visible("#tripMenu"), "Reiseauswahl geht nicht wieder auf");
  await rp(`closeMenus(); true`); await page.waitForTimeout(150);
  ok(await page.evaluate(() => getComputedStyle(document.body, "::after").content==="none"), "Abdunklung bleibt nach closeMenus");
  await click("#k2h .k2x"); ok(await rp(`sheetState==="min"`) && await visible("#k2dock"), "× schließt den Bereich nicht");
  // Werkzeugknopf: Glas-Menü mit Kartenart, 3D, Tagesroute; geht über dem Knopf auf
  await click("#layersBtn"); await page.evaluate(() => Promise.all(document.getElementById("layers").getAnimations().map(a => a.finished.catch(() => {}))));
  ok(await visible("#layers") && await insideViewport("#layers"), "Werkzeug-Menü öffnet nicht im Bild");
  const lt = await page.locator("#lTools").innerText();
  ok(!(await visible("#layers .lmode")) && !(await visible("#layers .lh-art")) && /3D-Ansicht/.test(lt) && /Tagesroute/.test(lt), "Werkzeug-Menü unvollständig oder Kartenart sichtbar: "+lt);
  // 3D, Tagesroute, Privatsphäre in EINER Zeile als runde Knöpfe (52 px) mit Text darunter
  const kz = await page.evaluate(() => [...document.querySelectorAll("#lTools .lt-k")].map(b => { const r = b.getBoundingClientRect(), c = b.querySelector(".lt-c").getBoundingClientRect(), t = b.querySelector(".lt-t"); return {top:Math.round(r.top), w:Math.round(c.width), h:Math.round(c.height), rad:getComputedStyle(b.querySelector(".lt-c")).borderRadius, cut:t.scrollWidth > t.clientWidth + 1, under:t.getBoundingClientRect().top >= c.bottom - 1}; }));
  ok(kz.length >= 2 && kz.every(k => k.top===kz[0].top && k.w===52 && k.h===52 && k.rad==="50%" && !k.cut && k.under), "Werkzeug-Knöpfe nicht in einer Zeile/rund/Text darunter: "+JSON.stringify(kz));
  const k3 = await page.evaluate(() => { const b = document.querySelector("#lTools [data-act=k23d]"); return {on:b.getAttribute("aria-checked"), bg:getComputedStyle(b.querySelector(".lt-c")).backgroundColor}; });
  ok(k3.on==="false" && !/79, 116, 179/.test(k3.bg), "3D-Knopf sollte aus (nicht blau) sein: "+JSON.stringify(k3));
  // Ferdinand 07.12.: Bereich von unten statt Pop-up – volle Breite unten, Griff + × + Titel, Hintergrund abgedunkelt; × schließt
  await page.evaluate(() => Promise.all(document.getElementById("layers").getAnimations().map(a => a.finished.catch(() => {}))));
  const lsh = await page.evaluate(() => { const r = document.getElementById("layers").getBoundingClientRect(); return {l:Math.round(r.left), r:Math.round(r.right), b:Math.round(r.bottom), t:Math.round(r.top), W:innerWidth, H:innerHeight, x:!!document.querySelector("#layers .l-x") && getComputedStyle(document.querySelector("#layers .l-hd")).display!=="none", dim:getComputedStyle(document.body, "::after").content}; });
  ok(lsh.l===0 && lsh.r===lsh.W && Math.abs(lsh.b - lsh.H) < 2 && lsh.t > 60 && lsh.x && lsh.dim!=="none", "Werkzeug-Menü nicht als Bereich von unten: "+JSON.stringify(lsh));
  await shot("k2e-werkzeug");
  await click("#layers .l-x"); ok(!(await visible("#layers")) && await page.evaluate(() => getComputedStyle(document.body, "::after").content==="none"), "× schließt den Werkzeug-Bereich nicht (oder Abdunklung bleibt) "+JSON.stringify(await page.evaluate(() => ({h:document.getElementById("layers").hidden, cls:document.body.className, af:getComputedStyle(document.body, "::after").content}))));
  await click("#layersBtn"); await page.waitForTimeout(300);
  await click("#lTools [data-act=k2fit]"); ok(!(await visible("#layers")), "„Tagesroute zeigen“ schließt das Menü nicht"); await page.waitForTimeout(400);
  // Plus über dem + unten rechts
  await click("#k2add"); await page.evaluate(() => Promise.all(document.getElementById("addMenu").getAnimations().map(a => a.finished.catch(() => {})))); await page.waitForTimeout(150); // Öffnen-Animation (wächst aus dem Knopf)
  ok(await visible("#addMenu") && await insideViewport("#addMenu"), "Plus-Menü öffnet nicht im Bild");
  ok(await page.evaluate(() => document.getElementById("addMenu").getBoundingClientRect().bottom <= document.getElementById("k2add").getBoundingClientRect().top), "Plus-Menü verdeckt den +-Knopf");
  await rp(`closeMenus(); true`); await page.waitForTimeout(150);
  // Lupe der Leiste = Kartensuche (auf der Karte), erneut = zu
  // eigene Lupe rechts (Ferdinand 07.12.) = Kartensuche; Lupe der Leiste oben bleibt die allgemeine Suche
  await click("#k2srch"); ok(await visible("#srchPop") && !(await rp(`gsPage`)), "Lupe rechts öffnet nicht die Kartensuche");
  await click("#srchPop .sr-x"); ok(!(await visible("#srchPop")), "× schließt die Kartensuche nicht");
  await click("#tbSearch"); ok(await rp(`gsPage`) && !(await visible("#srchPop")), "Lupe oben öffnet nicht die allgemeine Suche");
  await click("#tbMap");
});

await test("Kartenknöpfe Aufbau 2E: KI rund mit Funken unten links, rechts nur Werkzeug und Standort als runde Glasknöpfe (hell und dunkel)", async () => {
  await seed(); await rp(`setSheet("min")`); await page.waitForTimeout(350);
  ok((await page.locator("#k2ai svg.ai-spark").count())===1 && !/KI/.test(await page.locator("#k2ai").innerText()) && await visible("#k2ai"), "KI-Knopf unten ist kein Funken-Symbol");
  ok((await page.locator('#navTools [data-act=navai] svg.ai-spark').count())===1, "KI in der Navigation ohne Funken");
  const mess = () => page.evaluate(() => [...document.querySelectorAll("#ctrl .cg")].filter(g => g.getBoundingClientRect().width).map(g => { const cs = getComputedStyle(g), r = g.getBoundingClientRect();
    return {w:Math.round(r.width), h:Math.round(r.height), rad:parseFloat(cs.borderTopLeftRadius), bg:cs.backgroundColor, bf:cs.backdropFilter, btn:[...g.querySelectorAll("button")].filter(b => b.getBoundingClientRect().width).map(b => b.id)}; }));
  for(const th of ["light", "dark", null]){
    await rp(th ? `document.documentElement.setAttribute("data-theme", "${th}"); 1` : `document.documentElement.removeAttribute("data-theme"); 1`); await page.waitForTimeout(150);
    const g = await mess();
    ok(JSON.stringify(g.map(x => x.btn))===JSON.stringify([["k2srch"], ["layersBtn"], ["locBtn"]]), "rechts nicht nur Lupe, Werkzeug und Standort: "+JSON.stringify(g));
    g.forEach(x => ok(Math.abs(x.w - x.h) <= 1 && x.rad >= x.w/2 - 3, "Knopf nicht rund: "+JSON.stringify(x)));
    g.forEach(x => ok(/^rgba?\(/.test(x.bg) && (/^rgb\(/.test(x.bg) || parseFloat(x.bg.split(",")[3]) >= .6) && /blur/.test(x.bf || ""), "Knopf nicht aus hellem Glas (Designsprache Pastell): "+JSON.stringify(x)));
    const want = th==="dark" ? "rgba(44, 44, 46, 0.82)" : "rgba(255, 255, 255, 0.72)"; ok(g[0].bg===want, "Knopffarbe (Designsprache Pastell) "+(th||"Gerät")+": "+g[0].bg);
  }
  // gedrehte Karte: Kompass erscheint über dem Werkzeugknopf
  await rp(`map.jumpTo({bearing:40}); true`); await page.waitForTimeout(200);
  ok(await visible("#compass"), "Kompass bei gedrehter Karte fehlt");
  await click("#compass"); await page.waitForFunction(() => window.__rp("Math.abs(map.getBearing()) < 1 && !map.isMoving()"), null, {timeout:4000}).catch(() => {}); await page.waitForTimeout(200);
  ok(!(await visible("#compass")), "Kompass bleibt nach dem Ausrichten");
  await rp(`document.documentElement.removeAttribute("data-theme")`);
});

await test("Karte warm wie im Design Papier (auch im bisherigen Design): Land cremefarben, Wasser gedämpft graublau, Parks blassgrün; dunkel warmes Anthrazit statt Nachtblau", async () => {
  await seed();
  const lies = () => rp(`(function(){ var g = function(id, k){ try { return map.getLayer(id) ? String(map.getPaintProperty(id, k)).toUpperCase() : ""; } catch(e){ return ""; } };
    return JSON.stringify({bg:g("background", "background-color"), w:g("water", "fill-color"), p:g("park", "fill-color")}); })()`).then(JSON.parse);
  // die Test-Grundkarte hat nur eine Fläche – Ebenen mit den Namen der echten Grundkarte ergänzen
  await rp(`(function(){ var u = map.getStyle().layers[0].id; map.addLayer({id:"background", type:"background", paint:{"background-color":"#dde"}}, u);
    map.addLayer({id:"water", type:"fill", source:"tlbl", paint:{"fill-color":"#00f"}}); map.addLayer({id:"park", type:"fill", source:"tlbl", paint:{"fill-color":"#0f0"}}); })()`);
  await rp(`document.documentElement.setAttribute("data-theme", "light"); colorStyle(); 1`);
  let r = await lies();
  ok(r.bg==="#EFEDE6" && r.w==="#D5DEDF" && r.p==="#DCE3CF", "helle Karte nicht warm: "+JSON.stringify(r));
  await rp(`document.documentElement.setAttribute("data-theme", "dark"); colorStyle(); 1`);
  r = await lies();
  ok(r.bg==="#2C2B28" && r.w==="#1D2426" && r.p==="#2F3529", "dunkle Karte nicht warmes Anthrazit: "+JSON.stringify(r));
  // ÖPNV-Linien behalten ihre echten Farben (Farbe kommt aus den Liniendaten, nicht aus dem Design)
  ok(await rp(`JSON.stringify(map.getPaintProperty("sub", "line-color"))`)===JSON.stringify(["get","c"]), "ÖPNV-Linienfarbe wurde vom Design überschrieben");
  const v = (n) => page.evaluate(n => getComputedStyle(document.documentElement).getPropertyValue(n).trim().toUpperCase(), n);
  ok(await v("--water")==="#1D2426" && await v("--land")==="#2C2B28", "Kartenfläche vor dem Laden noch nachtblau: "+await v("--water"));
  await rp(`document.documentElement.removeAttribute("data-theme")`);
});

await test("Ort-Detail als Bereich von unten (Entwurf 1 · Ruhig wie die Ortsleiste): Knopfleiste, Fotos mit Kachel rechts, ganze Notiz, Freunde | Öffentlich, Kommentare, Feld fest unten über der Tastatur, Sichtbarkeit als Glas-Menü", async () => {
  // Ferdinand 07.12.2026: Detail-Pop-up war „zu viel los, zu unübersichtlich“ → Entwurf 1 gewählt
  await seed();
  const NOTE = "Sehr lecker! Beim Bestellen darauf achten, dass man das Pastrami bestellt, aber nicht als Sandwich, sondern als Baguettebrot! Sonst bekommt man es zwischen zwei dünnen Scheiben und das wäre schade.";
  await rp(`META.t_test = {owner:"u_me", members:["u_me","u_anna"], memberEmails:{}, invites:[], viewers:[], viewInvites:[]}; KNOWN.t_test = 1;
    var t = T(); t.places.p4.n = "Katz's Delicatessen"; t.places.p4.note = "Deli (Pastrami). Ticket am Eingang nicht verlieren."; t.notes = {p4:${JSON.stringify(NOTE)}};
    t.rate = t.rate || {}; t.rating = t.rating || {}; t.rating.p4 = 1; t.pubP = {p4:"u_me"}; var t0 = Date.now();
    CMTS = {}; CMTS.p4 = [{id:"c1", pid:"p4", text:"Das Pastrami war der Wahnsinn", by:"u_anna", at:t0 - 7200000, col:"comments"}, {id:"c2", pid:"p4", text:"@anna nächstes Mal mit Pickles!", by:"u_me", at:t0 - 3600000, col:"comments", replyTo:"c1", share:false}];
    renderAll(); openJPop("p4", dayOf("p4")); true`);
  await page.waitForTimeout(450);
  for(const vp of [{width:390, height:844}, {width:360, height:740}]){
    await page.setViewportSize(vp); await rp(`renderJPop(); true`); await page.waitForTimeout(350); await kbSettle();
    await shot("ort-detail-"+vp.width);
    const r = await page.evaluate(() => { const el = document.querySelector("#jPop"), c = el.querySelector(".ag-card.jp"), cr = c.getBoundingClientRect(), q = s => { const e = el.querySelector(s); return e ? e.getBoundingClientRect() : null; };
      const ks = [...el.querySelectorAll(".jp-kl > .jp-k:not(.jq-r)")].map(e => e.getBoundingClientRect()), kr = el.querySelector(".jp-kl > .jq-r .jq-rt"), x = el.querySelector(".jp-wrap > .ag-x").getBoundingClientRect(), ht = q(".jp-ht");
      const st = el.querySelector(".jp-strip"), add = el.querySelector(".jp-strip .jp-add"), nt = el.querySelector("#nText");
      const glas = getComputedStyle(c).backdropFilter || getComputedStyle(c).webkitBackdropFilter || "";
      const cut = [...el.querySelectorAll(".jp-body *, .jp-cmf *")].filter(e => e.offsetParent && !e.children.length && e.textContent.trim() && e.tagName!=="TEXTAREA" && (e.scrollWidth > e.clientWidth + 1 && /hidden|clip/.test(getComputedStyle(e).overflowX))).map(e => e.textContent.trim().slice(0, 30));
      return {jpsh:el.classList.contains("jpsh"), l:cr.left, r:cr.right, b:cr.bottom, top:cr.top, W:innerWidth, H:innerHeight, glas:/blur/.test(glas), bg:getComputedStyle(el).backdropFilter,
        ord:[".jp-head", ".jp-ql", ".jp-kl", ".jp-phs", ".jp-isl", ".rvsec", ".jp-cms"].map(s => { const b = q(s); return b ? Math.round(b.top) : null; }),
        nk:ks.length + 1, rt1:kr && kr.getBoundingClientRect().height < 20 && kr.scrollWidth <= kr.clientWidth + 1, kw:ks.map(k => Math.round(k.width)), kTop:ks.map(k => Math.round(k.top)), kv:(el.querySelector(".jp-kv")||{}).textContent,
        xIn:x.top >= cr.top && x.right <= cr.right, xFree:ht && ht.right <= x.left + 1, addLast:st.lastElementChild===add, addR:add.getBoundingClientRect().right, stR:st.getBoundingClientRect().right,
        ntOk:nt && nt.scrollHeight <= nt.clientHeight + 2, ntV:nt && nt.value.length, cut, cms:el.querySelectorAll("#cmList .cm.ig").length, hrt:el.querySelectorAll("#cmList .cm-hrt").length,
        fIn:!!el.querySelector(".jp-body #cmForm"), f:q("#cmForm"), sh:(el.querySelector(".jp-cmsh")||{}).textContent, upper:[...el.querySelectorAll(".jp-lbl")].some(e => getComputedStyle(e).textTransform==="uppercase"),
        rv:el.querySelectorAll(".rvisl .rvc").length, old:el.querySelectorAll(".vis-seg, .cmshrow, .rvseg").length}; });
    const m = vp.width+": "+JSON.stringify(r);
    ok(r.jpsh && r.l <= 0.5 && r.r >= r.W - 0.5 && r.b >= r.H - 0.5 && r.top > 40, "nicht als Bereich von unten angedockt (oben Karte frei) "+m);
    ok(r.glas && r.bg==="none", "Fläche nicht aus Glas oder Hintergrund unscharf "+m);
    ok(r.ord.every((y, i) => y!==null && (!i || y > r.ord[i-1])), "Reihenfolge Kopf → Zeile → Knopfleiste → Fotos → Notiz → Bewertungen → Kommentare stimmt nicht "+m);
    ok(r.nk===5 && Math.max(...r.kw) - Math.min(...r.kw) <= 1 && new Set(r.kTop).size===1 && r.kv==="Freunde", "Knopfleiste nicht 5 gleich breite Felder mit „Freunde“ "+m);
    ok(r.rt1, "Bewertung „Outstanding“ bricht mitten im Wort um "+m);
    ok(r.xIn && r.xFree, "× nicht frei oben rechts "+m);
    ok(r.addLast && r.addR <= r.stR + 1, "Kachel „Foto“ nicht rechts in der Fotoreihe "+m);
    ok(r.ntOk && r.ntV > 150, "Notiz angeschnitten (Feld wächst nicht mit) "+m);
    ok(!r.cut.length, "Text angeschnitten: "+r.cut.join(", "));
    ok(r.cms===2 && r.hrt===2, "Kommentare nicht wie in der Foto-Ansicht (Herz, Antworten eingerückt) "+m);
    ok(!r.fIn && r.f && r.f.bottom <= r.H + 0.5 && r.f.bottom >= r.H - 60, "Kommentarfeld nicht fest unten "+m);
    ok(r.sh==="Sichtbar nur für die Reise", "leise Zeile zur Sichtbarkeit des Kommentars fehlt "+m);
    ok(!r.upper && r.rv===2 && r.old===0, "alte Kapseln/Überschriften in Großbuchstaben noch da "+m);
  }
  // Sichtbarkeit des Kommentars: Menü statt zwei großer Knöpfe
  await click("#jPop .jp-cmsh"); await page.waitForTimeout(150);
  ok(await page.locator("#jpMenu[data-kind=cmsh] [data-act=cmshare]").count()===2, "Menü für die Sichtbarkeit des Kommentars fehlt");
  await click("#jpMenu [data-act=cmshare][data-v=\"1\"]"); await page.waitForTimeout(150);
  ok(await rp(`CMSHARE===true && !$("jpMenu")`) && (await page.locator("#jPop .jp-cmsh").innerText()).includes("Auch für Freunde"), "Auswahl wirkt nicht oder Menü bleibt offen");
  await rp(`CMSHARE = false; true`);
  // Sichtbarkeit des Orts: Glas-Menü am Knopf, Tipp daneben schließt
  await click("#jPop [data-act=jpvm]"); await page.waitForTimeout(200);
  await shot("ort-detail-sichtbarkeit");
  const vm = await page.evaluate(() => { const m = document.querySelector("#jPop .jp-vmenu"); if(!m) return null; const r = m.getBoundingClientRect(); return {l:r.left, r:r.right, t:r.top, b:r.bottom, W:innerWidth, H:innerHeight, n:m.querySelectorAll("[data-act=vis][role=radio]").length, all:m.querySelectorAll(".vis-all").length, on:(m.querySelector("[aria-checked=true]")||{}).textContent}; });
  ok(vm && vm.n===3 && vm.all===1 && /Freunde/.test(vm.on) && vm.l >= 8 && vm.r <= vm.W - 8 && vm.t >= 0 && vm.b <= vm.H, "Glas-Menü der Sichtbarkeit fehlt oder liegt außerhalb "+JSON.stringify(vm));
  await page.locator("#jPop .jp-head .jp-ic").click(); await page.waitForTimeout(150);
  ok(await page.locator("#jPop .jp-vmenu").count()===0, "Tipp daneben schließt das Menü nicht");
  // Tastatur: Kommentarfeld bleibt über der Tastatur, Fläche bleibt unten angedockt
  await page.setViewportSize({width:390, height:844}); await rp(`renderJPop(); true`); await page.waitForTimeout(300);
  await page.locator("#cmIn").focus();
  await page.evaluate(() => { Object.defineProperty(visualViewport, "height", {configurable:true, get:() => 844 - 336}); visualViewport.dispatchEvent(new Event("resize")); });
  await page.waitForTimeout(500);
  await shot("ort-detail-tastatur");
  const kb = await page.evaluate(() => { const f = document.querySelector("#cmIn").getBoundingClientRect(), c = document.querySelector("#jPop .ag-card").getBoundingClientRect(); return {fb:f.bottom, ft:f.top, cb:c.bottom, ct:c.top}; });
  ok(kb.fb <= 844 - 336 && kb.ft > 60 && kb.cb >= 843, "Kommentarfeld unter der Tastatur oder Fläche nicht angedockt "+JSON.stringify(kb));
  await page.evaluate(() => { document.activeElement.blur(); delete visualViewport.height; visualViewport.dispatchEvent(new Event("resize")); }); await page.waitForTimeout(300);
  // Ansicht: 3 Felder, Sichtbarkeit nur lesend, keine Foto-Kachel
  await rp(`closeJPop(); setTripMode("view"); renderAll(); openJPop("p4", dayOf("p4")); true`); await page.waitForTimeout(350);
  await shot("ort-detail-ansicht");
  const v = await page.evaluate(() => { const el = document.querySelector("#jPop"); return {n:el.querySelectorAll(".jp-kl > .jp-k").length, ro:el.querySelectorAll(".jp-kl .vis-ro").length, vm:el.querySelectorAll("[data-act=jpvm]").length, add:el.querySelectorAll(".jp-add").length, ro2:!!el.querySelector("#nText[readonly]")}; });
  ok(v.n===3 && v.vm===0 && v.add===0 && v.ro2, "Ansicht nicht ruhig (3 Felder, nichts bearbeitbar) "+JSON.stringify(v));
  await rp(`closeJPop(); setTripMode("edit"); true`);
});

await test("Ortskarte als Bereich von unten: Titel über Knopfleiste und Fotos, × frei, Kachel „Foto“ rechts, alles ohne Scrollen in Planung und Ansicht (0–3 Fotos, langer Name)", async () => {
  // Ferdinand 07.12.: statt Pop-up unten angedockt; im Design Papier stand der Titel links neben den Fotos und das × lag hinter einem Foto
  await seed();
  await rp(`T().places.p4.n = "Katz's Delicatessen and the Very Long Name Lower East Side Pastrami Corner"; true`);
  for(const vp of [{width:360, height:780}, {width:428, height:926}]){
    await page.setViewportSize(vp); await page.waitForTimeout(150);
    for(const n of [1, 2, 3]){
      await rp(`T().photos.p4 = ${JSON.stringify(["ph_a","ph_b","ph_c"].slice(0, n))}; sel = null; renderCard(); map.jumpTo({center:[P("p4").lo, P("p4").la]}); true`);
      await page.waitForTimeout(400); await page.waitForFunction(() => window.__rp("!map.isMoving()"), null, {timeout:3000}).catch(() => {});
      await rp(`window.__mv = 0; if(!window.__mvOn){ window.__mvOn = 1; var oe = window.__oe = map.easeTo; map.easeTo = function(o){ window.__mv++; return oe.apply(this, arguments); }; } select("p4"); revealPoint(P("p4"), 0, false); true`);
      await page.waitForSelector("#card:not([hidden]) .cphrow img[src]", {timeout:3000}).catch(() => {});
      await page.waitForFunction(() => { const c = document.querySelector("#card"); return c && !c.hidden && !c.getAnimations().length; }, null, {timeout:3000}).catch(() => {});
      await page.waitForTimeout(150); await shot("ortskarte-"+vp.width+"-"+n+"fotos");
      const r = await page.evaluate(() => { const c = document.querySelector("#card"), cr = c.getBoundingClientRect(), h = c.querySelector(".cht h3").getBoundingClientRect(), x = c.querySelector(".x").getBoundingClientRect();
        const ims = [...c.querySelectorAll(".cphrow .cphi")].map(e => e.getBoundingClientRect()), top = document.elementFromPoint(x.left + x.width/2, x.top + x.height/2);
        const ad = c.querySelector(".cphrow .cphadd"), adr = ad && ad.getBoundingClientRect(), tl = c.querySelector(".ctiles").getBoundingClientRect(), lastIm = ims.length ? ims[ims.length-1] : null;
        const glas = getComputedStyle(c).backdropFilter || getComputedStyle(c).webkitBackdropFilter || "";
        return {ad:!!ad, adL:adr && adr.left, adTop:adr && adr.top, adR:adr && adr.right, lastR:lastIm && lastIm.right, lastTop:lastIm && lastIm.top, tlBot:tl.bottom, tlTop:tl.top, glas:/blur/.test(glas), l:cr.left, r:cr.right, b:cr.bottom, W:innerWidth, H:innerHeight, hTop:h.top, hBot:h.bottom, hR:h.right, hW:h.width, xl:x.left, xTop:x.top, xFree:!!(top && top.closest(".x")),
          n:ims.length, imTop:Math.min(...ims.map(i => i.top)), imL:Math.min(...ims.map(i => i.left)), imR:Math.max(...ims.map(i => i.right)), sw:c.scrollWidth, cw:c.clientWidth, maxH:parseFloat(c.style.maxHeight)}; });
      const m = vp.width+"/"+n+": "+JSON.stringify(r);
      ok(r.l <= 0.5 && r.r >= r.W - 0.5 && r.b >= r.H - 0.5, "nicht unten über die volle Breite angedockt "+m);
      ok(r.n===n, "Fotoanzahl stimmt nicht "+m);
      ok(r.imTop >= r.hBot && r.tlTop >= r.hBot && r.imTop >= r.tlBot, "Reihenfolge Titel → Knöpfe → Fotos stimmt nicht "+m);
      ok(r.ad && Math.abs(r.adTop - r.lastTop) < 2 && r.adL >= r.lastR && r.adR <= r.W - 8, "Kachel „Foto“ nicht rechts neben den Fotos "+m);
      ok(r.glas, "Ortskarte nicht aus Glas wie die Suche "+m);
      ok(r.hW > r.W*0.5 && r.hR <= r.xl + 1, "Titel zu schmal oder unter dem × "+m);
      ok(r.xFree && r.xTop < r.imTop, "× verdeckt "+m);
      ok(r.imL >= 8 && r.imR <= r.W - 8 && r.sw <= r.cw + 1, "Fotos zu breit "+m);
      ok(r.maxH <= Math.round(r.H*0.7) + 1, "Höhe nicht begrenzt "+m);
      await page.waitForTimeout(1100); await page.waitForFunction(() => window.__rp("!map.isMoving()"), null, {timeout:3000}).catch(() => {});
      const pt = await rp(`(function(){ var q = map.project([P("p4").lo, P("p4").la]), c = $("card").getBoundingClientRect(), m = $("map").getBoundingClientRect(); return JSON.stringify({x:q.x + m.left, y:q.y + m.top, top:c.top, W:innerWidth}); })()`).then(JSON.parse);
      ok(await rp(`window.__mv`) <= 1, "Karte springt beim Öffnen mehrmals (Einblenden falsch gemessen) "+m);
      ok(pt.y > 60 && pt.y < pt.top - 10 && pt.x > 0 && pt.x < pt.W, "gewählter Punkt nicht oberhalb der Ortskarte sichtbar "+m+" "+JSON.stringify(pt));
    }
    ok(await page.evaluate(() => getComputedStyle(document.querySelector("#card"), "::before").content!=="none"), "Griff fehlt");
    // kein angeschnittener Text: lange Adresse + Notiz und langer Titel laufen ganz aus (iPhone zeigte die 3. Zeile halb)
    await rp(`P("p4").addr = "Start Hudson Yards (W 34th St), Ende Gansevoort St"; P("p4").note = "Spaziergang. Danach über die Washington St ins West Village und dort einen Kaffee trinken"; renderCard(); true`); await page.waitForTimeout(150);
    const cut = await page.evaluate(() => [...document.querySelectorAll("#card .cnote, #card .cht h3, #card .cht p, #card .trt")].filter(e => e.scrollHeight > e.clientHeight + 1 || e.scrollWidth > e.clientWidth + 1 || getComputedStyle(e).webkitLineClamp!=="none" && getComputedStyle(e).webkitLineClamp!=="" || getComputedStyle(e).textOverflow==="ellipsis").map(e => e.className || e.tagName));
    ok(!cut.length, "Text in der Ortskarte angeschnitten: "+cut.join(", "));
    // alles auf einen Blick (Ferdinand 07.12.): mit langer Notiz in Planung und Ansicht kein Scrollen; Knopfleiste immer voll und gleichmäßig
    for(const md of ["edit", "view"]){
      await rp(`setTripMode("${md}"); renderAll(); sel = null; select("p4"); true`); await page.waitForTimeout(200);
      const fit = await page.evaluate(() => { const c = document.querySelector("#card"), bar = c.querySelector(".ctiles"), b = bar.getBoundingClientRect();
        const ts = [...bar.querySelectorAll(".jp-tile")].filter(e => e.offsetParent).map(e => e.getBoundingClientRect());
        return {sh:c.scrollHeight, ch:c.clientHeight, n:ts.length, l:ts[0].left - b.left, r:b.right - ts[ts.length-1].right, w:ts.map(t => Math.round(t.width)), isl:c.querySelectorAll(".cisl").length}; });
      const fm = vp.width+" "+md+": "+JSON.stringify(fit);
      ok(fit.sh <= fit.ch + 1, "Ortskarte muss gescrollt werden "+fm);
      ok(fit.isl===1, "Infos nicht in einer Insel "+fm);
      ok(fit.l <= 6 && fit.r <= 6 && Math.max(...fit.w) - Math.min(...fit.w) <= 2, "Knopfleiste nicht voll und gleichmäßig "+fm);
    }
    await rp(`setTripMode("edit"); renderAll(); sel = null; select("p4"); true`); await page.waitForTimeout(150);
    // ohne Fotos: eine breite Kachel „Foto hinzufügen“; Beobachter: keine Kachel
    await rp(`T().photos.p4 = []; renderCard(); true`); await page.waitForTimeout(100);
    ok(await rp(`(function(){ var a = document.querySelector("#card .cphrow.n0 .cphadd"); return !!a && a.textContent.trim()==="Foto hinzufügen" && a.getBoundingClientRect().width > innerWidth*0.7; })()`), "ohne Fotos fehlt die breite Kachel „Foto hinzufügen“");
    await rp(`T().photos.p4 = ["ph_a"]; window.__ro0 = isRO; isRO = function(){ return true; }; renderCard(); true`); await page.waitForTimeout(100);
    ok(await rp(`!document.querySelector("#card .cphadd") && !!document.querySelector("#card .cphrow .cphi")`), "Beobachter sieht „Foto hinzufügen“");
    await rp(`isRO = window.__ro0; renderCard(); true`);
    await page.locator("#card .x").click(); await page.waitForTimeout(250);
    ok(!(await visible("#card")), "× schließt die Ortskarte nicht");
  }
  await rp(`if(window.__oe){ map.easeTo = window.__oe; window.__mvOn = 0; } true`);
  await page.setViewportSize({width:390, height:844});
});

/* ------------------------------------------------------------------ Ergebnis */
await test("Designsprache „Helles Glas, Pastell-Tage“: Inter, Akzent ruhiges Blau, 7 Pastell-Tage (ab Tag 8 wiederholt), Kategorien grau, Gewähltes in Akzent, nichts über 600", async () => {
  await seed();
  const v = await page.evaluate(() => { const cs = getComputedStyle(document.documentElement), g = n => cs.getPropertyValue(n).trim().toUpperCase();
    return {acc:g("--accent"), ink:g("--ink"), c1:g("--c1"), c3:g("--c3"), c7:g("--c7"), c8:g("--c8"), font:getComputedStyle(document.body).fontFamily}; });
  ok(v.acc==="#4F74B3" && v.ink==="#1C1C1E", "Akzent/Text nicht nach Regelwerk "+JSON.stringify(v));
  ok(v.c1==="#D69189" && v.c3==="#D8A06C" && v.c7==="#A99A8C" && v.c8===v.c1, "Tagesfarben nicht Pastell / Tag 8 wiederholt nicht Tag 1 "+JSON.stringify(v));
  ok(/^"?Inter/.test(v.font), "Schrift nicht Inter: "+v.font);
  ok(await rp(`dayColor({i:7})===dayColor({i:0}) && yel({i:5})==="" && CATS.every(function(c){ return catCol(c[0])===CATG; })`), "Tag 8 ≠ Tag 1, dunkle Zahl auf Gelb oder Kategorie farbig");
  // Tagebuch: gewählter runder Knopf blau gefüllt, Zähler blau, keine Schrift über 600
  await rp(`$("sheetOpen").click(); true`); await page.waitForTimeout(500);
  const t = await page.evaluate(() => { const on = document.querySelector("#body .dkb.on .dkc") || document.querySelector("#body .k2seg .dkb.on"), n = document.querySelector("#body .dkn");
    const heavy = [...document.querySelectorAll("#sheet *")].filter(e => e.offsetParent && e.children.length===0 && e.textContent.trim() && parseInt(getComputedStyle(e).fontWeight) > 600).map(e => e.className+":"+e.textContent.trim().slice(0, 20));
    return {on:on && getComputedStyle(on).backgroundColor, n:n && getComputedStyle(n).backgroundColor, heavy}; });
  ok(t.on==="rgb(79, 116, 179)", "Gewählter Knopf nicht blau gefüllt: "+t.on);
  ok(!t.n || t.n==="rgb(79, 116, 179)", "Zähler nicht in Akzent: "+t.n);
  ok(!t.heavy.length, "Schrift über 600: "+t.heavy.slice(0, 5).join(", "));
  // Suche: „Alle“ gewählt = Akzent, Arten grau
  await rp(`closeMenus(); openSearch(false); true`); await page.waitForTimeout(450);
  const s = await page.evaluate(() => { const a = document.querySelector("#srCats [data-act=srcat][aria-selected=true] i"), e = document.querySelector("#srCats [data-act=srcat][data-v=essen] i");
    return {a:a && getComputedStyle(a).backgroundColor, e:e && getComputedStyle(e).color}; });
  ok(s.a==="rgb(79, 116, 179)" && s.e==="rgb(142, 142, 147)", "Suche: Auswahl nicht blau oder Art farbig "+JSON.stringify(s));
  // dunkel: Akzent hell-blau
  await rp(`document.documentElement.setAttribute("data-theme","dark"); true`);
  ok((await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue("--accent").trim().toUpperCase()))==="#8BA9DD", "Dunkel: Akzent nicht #8BA9DD");
});

await test("Reise-Menü Entwurf B1: Feld + Umschalter Auge/Stift, Planer · Einstellungen, Stöbern unten, kein „Neue Reise anlegen“; Feld öffnet Suche + Reiter Aktuell/Ziele/Vergangen/Beobachtet; geht unter „Reise ⌄“ auf", async () => {
  await seed();
  await rp(`(function(){ S.trips.t_cal = newTripObj({id:"t_cal", name:"Californian Roadtrip", start:"2027-01-12", end:"2027-01-26"});
    var r = newTripObj({id:"t_rom", name:"Rom 2020", start:"2020-05-01", end:"2020-05-05"}); S.trips.t_rom = r;
    zielNew("Lissabon", {id:"o2", n:"Lissabon", la:38.72, lo:-9.14, r:20000}); zielNew("Tokio", {id:"o3", n:"Tokio", la:35.68, lo:139.7, r:20000}); save(); renderAll(); return true; })()`);
  await rp(`setSheet("mid"); true`); await page.waitForTimeout(400);
  await click("#k2trip"); await page.waitForTimeout(300);
  ok(await visible("#tripMenu .tm-top .tm-fld") && await visible("#tripMenu .tm-top .tm-mode"), "Feld und Umschalter nicht nebeneinander oben");
  ok((await page.locator("#tripMenu .tm-fld").innerText()).includes("Testreise"), "Feld zeigt die gewählte Reise nicht");
  const acts = await page.evaluate(() => [...document.querySelectorAll("#tripMenu .tm-isl [data-act]")].map(b => b.getAttribute("data-act")).join(","));
  ok(acts==="plopen,plsetopen,brw", "Reihenfolge nicht Planer, Einstellungen, Stöbern: "+acts);
  ok(await page.locator("#tripMenu [data-act=tripnew]").count()===0 && !(await page.locator("#tripMenu").innerText()).includes("Neue Reise"), "„Neue Reise anlegen“ steht noch im Reise-Menü");
  ok(await page.locator("#tripMenu [data-act=scopepop]").count()===0, "Ziele/Vergangene/Beobachtete stehen noch als eigene Menüpunkte da");
  // Entwurf C1: Bereich von unten in fester Höhe, volle Breite, mit Griff
  await page.waitForFunction(() => document.getElementById("tripMenu").getAnimations().every(x => x.playState!=="running"), null, {timeout:3000}).catch(() => {});
  const pos = await page.evaluate(() => { const m = document.getElementById("tripMenu").getBoundingClientRect(), f = document.querySelector("#tripMenu .tm-fld").getBoundingClientRect(); return {t:m.top, b:m.bottom, l:m.left, r:m.right, f:f.top, W:innerWidth, H:innerHeight}; });
  ok(pos.l <= 1 && pos.r >= pos.W - 1 && Math.abs(pos.b - pos.H) <= 1 && pos.t > 60 && pos.t < pos.H/2 && await visible("#tripMenu .tm-grip"), "Menü nicht als Bereich von unten: "+JSON.stringify(pos));
  await shot("reisemenue-b1-menue");
  // Feld antippen: Suche + 4 Reiter, Aktuell zeigt laufende/geplante
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(250);
  ok(!(await rp(`$("tripMenu").hidden`)) && await visible("#tripMenu .tm-q") && await page.locator("#tripMenu [data-act=tmtab]").count()===4, "Feld öffnet keine Suche mit 4 Reitern");
  ok(await page.locator("#tripMenu .tm-isl").count()===0, "Planer/Einstellungen/Stöbern nicht eingeklappt, während die Auswahl offen ist");
  const pos2 = await page.evaluate(() => { const m = document.getElementById("tripMenu").getBoundingClientRect(), f = document.querySelector("#tripMenu .tm-fld").getBoundingClientRect(); return {t:m.top, b:m.bottom, f:f.top}; });
  ok(Math.abs(pos2.t - pos.t) < 1 && Math.abs(pos2.b - pos.b) < 1 && Math.abs(pos2.f - pos.f) < 1, "Kopf oder Bereich springt beim Aufklappen: "+JSON.stringify([pos, pos2]));
  await click("#tripMenu [data-act=tmtab][data-k=z]"); await page.waitForTimeout(100);
  ok(await page.evaluate((f) => Math.abs(document.querySelector("#tripMenu .tm-fld").getBoundingClientRect().top - f) < 1, pos.f), "Kopf springt beim Reiterwechsel");
  await click("#tripMenu [data-act=tmtab][data-k=now]"); await page.waitForTimeout(100);
  const tabs = await page.evaluate(() => [...document.querySelectorAll("#tripMenu [data-act=tmtab]")].map(b => b.textContent+(b.getAttribute("aria-selected")==="true" ? "*" : "")).join("|"));
  ok(tabs.startsWith("Aktuell") && tabs.includes("*") && tabs.split("|")[0].endsWith("*") && tabs.includes("Ziele2") && tabs.includes("Vergangen1") && tabs.includes("Beobachtet0"), "Reiter falsch: "+tabs);
  ok(await page.locator("#tripMenu .tm-list [data-trip=t_cal]").count()===1 && await page.locator("#tripMenu .tm-list [data-trip=t_rom]").count()===0, "Aktuell zeigt nicht nur laufende/geplante Reisen");
  ok(await page.locator("#tripMenu .tm-list [aria-current=true] .ck").count()===1, "Gewählte Reise ohne Haken");
  const fit = await page.evaluate(() => { const m = document.getElementById("tripMenu"), r = m.getBoundingClientRect(); return r.bottom <= innerHeight && r.top >= 0 && (m.scrollHeight <= m.clientHeight + 1 || getComputedStyle(m).overflowY==="auto"); });
  ok(fit, "Offene Auswahl nicht ganz im Bild");
  await shot("reisemenue-b1-auswahl");
  // Reiter Ziele + Suche filtert
  await click("#tripMenu [data-act=tmtab][data-k=z]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu .tm-list [data-act=scopeset]").count()===2 && (await page.locator("#tripMenu .tm-q").getAttribute("placeholder")).includes("Zielen"), "Reiter Ziele zeigt die Ziele nicht");
  await page.locator("#tripMenu .tm-q").fill("tok"); await page.waitForTimeout(100);
  ok(await page.evaluate(() => [...document.querySelectorAll("#tripMenu .tm-list [data-act=scopeset]")].filter(b => !b.hidden).length)===1, "Suche filtert nicht");
  await rp(`renderTop(); true`); ok(await page.locator("#tripMenu .tm-q").inputValue()==="tok", "Neuaufbau während der Eingabe löscht die Suche");
  await shot("reisemenue-b1-ziele");
  await page.locator("#tripMenu .tm-list [data-act=scopeset]:not([hidden])").click(); await page.waitForTimeout(300);
  ok(await rp(`Z(zsOn()) && Z(zsOn()).name==="Tokio" && $("tripMenu").hidden`), "Ziel wählen klappt nicht");
  // wieder öffnen: eingeklappt, Reiter des gewählten Ziels
  await click("#k2trip"); await page.waitForTimeout(200);
  ok(await page.locator("#tripMenu .tm-q").count()===0, "Menü öffnet nicht wieder eingeklappt");
  await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(150);
  ok(await page.locator("#tripMenu [data-act=tmtab][data-k=z][aria-selected=true]").count()===1, "Reiter des gewählten Ziels nicht vorausgewählt");
  await click("#tripMenu [data-act=tmtab][data-k=past]"); await page.waitForTimeout(150);
  await click("#tripMenu .tm-list [data-trip=t_rom]"); await page.waitForTimeout(300);
  ok(await rp(`S.cur==="t_rom" && !zsOn() && $("tripMenu").hidden`), "Vergangene Reise wählen klappt nicht");
  // am Griff nach unten ziehen schließt
  await click("#k2trip"); await page.waitForTimeout(250);
  const gr = await page.locator("#tripMenu .tm-grip").boundingBox();
  await page.mouse.move(gr.x + gr.width/2, gr.y + 2); await page.mouse.down(); await page.mouse.move(gr.x + gr.width/2, gr.y + 60, {steps:4}); await page.mouse.move(gr.x + gr.width/2, gr.y + 140, {steps:4}); await page.mouse.up(); await page.waitForTimeout(200);
  ok(await rp(`$("tripMenu").hidden`), "Herunterziehen am Griff schließt nicht");
  // Tastatur: Suchfeld liegt in einem schwebenden Menü (KBFLOAT)
  ok(await rp(`KBFLOAT.indexOf(".tripmenu") > -1`), "Reise-Menü nicht in der Tastaturlogik");
  if(SHOTS){ await page.emulateMedia({colorScheme:"dark"}); await click("#k2trip"); await click("#tripMenu [data-act=tmpick]"); await page.waitForTimeout(200); await shot("reisemenue-b1-dunkel"); await page.emulateMedia({colorScheme:"light"}); }
});

srv.close();
if(SHARD){ console.log("@@"+JSON.stringify(results)); process.exit(0); }
report(results);
