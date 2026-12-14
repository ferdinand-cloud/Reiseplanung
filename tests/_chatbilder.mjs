/* Automatischer Klicktest der Reiseplan-App im iPhone-Format.
   Start:  cd tests && npm install && node smoke.mjs
   Die App wird lokal ausgeliefert, alle externen Anfragen (Firebase, Kartenkacheln, Google) sind gesperrt.
   Über ?rptest stellt die App window.__rp(code) bereit, um Testdaten anzulegen und den Zustand zu prüfen. */
import http from "http";
import { execFileSync } from "child_process";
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
const TEIL = process.env.TEIL ? process.env.TEIL.split("/").map(Number) : null;      // TEIL=1/4 → nur jeder 4. Test ab dem 2. (Aufteilung auf mehrere Rechner in der Action, Zählung ab 0)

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
// LIVE=1: dieselben Tests gegen die Live-Seite (GitHub Pages) – für die Prüfung „live im iPhone-Format“ vor dem Fertigmelden
const URL0 = process.env.LIVE ? "https://ferdinand-cloud.github.io/Reiseplanung/index.html?rptest" : `http://127.0.0.1:${srv.address().port}/index.html?rptest`;

const { exe, args } = await chromePath();
let browser = null;
const results = [];
let page, errs = [], OSRMREQ = [];

async function newPage(vp, safe){
  // je Test ein frischer Browser (das mitgelieferte Chromium läuft als ein Prozess; mehrere Karten-Seiten nacheinander blockieren sonst)
  // Wischen nach rechts darf im Test nicht die Browser-Zurück-Geste auslösen (Seite → about:blank; iOS hat diese Geste mitten im Bild nicht)
  browser = await pw.launch({ executablePath: exe, args: [...args, "--overscroll-history-navigation=0"], headless: true, ...(process.env.LIVE && process.env.HTTPS_PROXY ? {proxy:{server:process.env.HTTPS_PROXY}} : {}) });
  const ctx = await browser.newContext({ viewport: vp || {width:VP0[0], height:VP0[1]}, deviceScaleFactor: 2, isMobile: true, hasTouch: true, serviceWorkers: "block", locale: "de-DE", timezoneId: "America/New_York", ...(process.env.LIVE ? {ignoreHTTPSErrors:true} : {}) });
  await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => {
    const u = rt.request().url();
    if(process.env.LIVE && u.startsWith("https://ferdinand-cloud.github.io/")) return rt.continue();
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
    // Valhalla (Navigation Stufe 5): nur wenn ein Test es einschaltet (VALMOCK), sonst nicht erreichbar → Rückfall auf OSRM
    if(u.includes("valhalla1.openstreetmap.de/route")){ if(!globalThis.VALMOCK) return rt.abort();
      const q = JSON.parse(new URL(u).searchParams.get("json")); (globalThis.VALREQ = globalThis.VALREQ || []).push(q);
      const enc = pts => { let la = 0, lo = 0, out = ""; const e1 = v => { v = v < 0 ? ~(v << 1) : v << 1; let o = ""; while(v >= 32){ o += String.fromCharCode((32 | (v & 31)) + 63); v >>= 5; } return o + String.fromCharCode(v + 63); };
        pts.forEach(p => { const a = Math.round(p[0]*1e6), b = Math.round(p[1]*1e6); out += e1(a - la) + e1(b - lo); la = a; lo = b; }); return out; };
      const A = [q.locations[0].lat, q.locations[0].lon], B = [q.locations[q.locations.length-1].lat, q.locations[q.locations.length-1].lon];
      const mk = (M, secs, km) => { const co = []; for(let i = 0; i <= 10; i++) co.push([A[0] + (M[0]-A[0])*i/10, A[1] + (M[1]-A[1])*i/10]); for(let i = 1; i <= 10; i++) co.push([M[0] + (B[0]-M[0])*i/10, M[1] + (B[1]-M[1])*i/10]);
        return {trip:{status:0, units:"kilometers", language:"de-DE", summary:{time:secs, length:km, has_toll:false}, legs:[{shape:enc(co), summary:{time:secs, length:km}, maneuvers:[
          {type:1, instruction:"Auf Bowery nach Norden gehen.", street_names:["Bowery"], begin_shape_index:0, end_shape_index:10, verbal_pre_transition_instruction:"Auf Bowery nach Norden gehen."},
          {type:10, instruction:"Rechts auf Bleecker Street abbiegen.", street_names:["Bleecker Street"], begin_shape_index:10, end_shape_index:20, verbal_transition_alert_instruction:"Rechts auf Bleecker Street abbiegen.", verbal_pre_transition_instruction:"Rechts auf Bleecker Street abbiegen. Dann haben Sie Ihr Ziel erreicht."},
          {type:4, instruction:"Sie haben Ihr Ziel erreicht.", begin_shape_index:20, end_shape_index:20}]}]}}; };
      const main = mk([B[0], A[1]], 840, 1.24), alt = mk([A[0], B[1]], 960, 1.05);
      return rt.fulfill({ contentType: "application/json", headers: {"access-control-allow-origin":"*"}, body: JSON.stringify(Object.assign(main, q.alternates ? {alternates:[alt]} : {})) }); }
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
// Navigationsleiste unten (Ferdinand 08.12.2026): Bereiche von unten enden auf dem Telefon hoch über der kleinen Kapsel – nbLift() px Abstand, 8 px Rand
const LIFT = () => rp(`typeof nbLift==="function" ? nbLift() : 0`);
function dockOk(b, w, iw, L, maxW){ const full = maxW ? Math.min(iw, maxW) : iw; return Math.abs(b - L) <= 1 && Math.abs(w - (L ? Math.min(full, iw - 16) : full)) <= 1; }
// Stories/Highlights immer lesbar (Ferdinand 08.12.2026, wie Foto-Vollbild): Text ohne Kasten, mit weichem Schatten; Symbole mit drop-shadow
const stLesbar = (root, sels) => rp(`(function(){ var bad = []; ${JSON.stringify(sels)}.forEach(function(q){ document.querySelectorAll("${root} "+q).forEach(function(n){
  var cs = getComputedStyle(n), m = /rgba?\\(([^)]+)\\)/.exec(cs.backgroundColor), a = m ? (m[1].split(",")[3]===undefined ? 1 : +m[1].split(",")[3]) : 0;
  var btn = n.tagName==="BUTTON"; if(btn ? cs.filter.indexOf("drop-shadow") < 0 : (a > .05 || cs.textShadow==="none" || (cs.textShadow.match(/rgba/g)||[]).length < 2)) bad.push(q+": bg "+cs.backgroundColor+" sh "+cs.textShadow+" f "+cs.filter); }); }); return bad.join(" | "); })()`);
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
/* Profil › Reise-Kachel › Reiseseite › Zahnrad = Reise-Einstellungen (Status, Titelbild, Löschen; ⋯ an der Kachel entfällt seit der Reiseseite) */
async function pfSet(trip){ await page.locator(`#profView .pf-trip[data-trip=${trip}]`).click(); await page.waitForTimeout(150); await click("#rspView .rsp-gear"); await page.waitForTimeout(250); }
/* Zielseite › Zahnrad = Ziel-Einstellungen (Name/Gebiet, Teilen, Löschen) */
async function zSet(){ if(await page.locator("#zsView .rsp-gear").count()){ await click("#zsView .rsp-gear"); await page.waitForTimeout(200); } }
async function pfSetClose(){ await click("#plView [data-act=plclose]"); await page.waitForTimeout(250); if(await visible("#rspView")){ await click("#rspView [data-act=rspclose]"); await page.waitForTimeout(600); } }
// Vorschau vor dem Start (seit v1024): optional Verkehrsmittel wählen, dann „Los“
async function pvLos(mode){ await page.waitForSelector("#jpMenu.npv [data-act=navlos]", {timeout:4000}); if(mode) await rp(`document.querySelector("#jpMenu [data-act=navpvm][data-mode=${mode}]").click()`); await rp(`document.querySelector("#jpMenu [data-act=navlos]").click()`); await page.waitForTimeout(150); }
async function shot(name){ if(!SHOTS) return; fs.mkdirSync(SHOTS, {recursive:true}); await page.screenshot({ path: path.join(SHOTS, name+".png"), timeout: 15000 }).catch(e => console.log("  (Screenshot "+name+" übersprungen)")); }
async function visible(sel){ return page.evaluate(s => { const e = document.querySelector(s); if(!e || e.hidden) return false; const cs = getComputedStyle(e), b = cs.display==="contents" && e.firstElementChild; if(b && b.offsetParent===null) return false; const r = (b || e).getBoundingClientRect(); /* display:contents (Suche im Bereich der Kartenansicht): Kasten des ersten Kinds */ return r.width > 0 && r.height > 0 && cs.visibility!=="hidden" && cs.display!=="none"; }, sel); }
// Wunschliste-Filter öffnen: Telefon (Gemerkt, Entwurf C2) über „Nach … ⌄“ → Filter, sonst Chip
async function wfOpen(k){
  if(await page.locator("#body .gm-so").count()){ await click("#body .gm-so"); await page.waitForTimeout(150); await click(`#jpMenu [data-act=wfilt][data-k=${k}]`); }
  else await click(`#body .fchip[data-k=${k}]`);
  await page.waitForTimeout(150);
}
async function click(sel){
  // Kartenansicht V1 (08.12.): Reise, Tag und Planen/Unterwegs sitzen in der Kopfleiste #kvTop statt im Kopf des Bereichs
  if(await page.evaluate(() => document.body.classList.contains("k2e") && !!document.getElementById("kvTop"))){
    const kvm = {"#k2trip":"#kvTrip", "#k2h [data-act=daypop]":"#kvTop .kv-day", "#k2h .k2day":"#kvTop .kv-day", "#k2h [data-act=roedit]":"#kvTop [data-act=tripmode][data-v=edit]", "#k2h .k2pen":"#kvTop [data-act=tripmode][data-v=edit]", "#k2h [data-act=roview]":"#kvTop [data-act=tripmode][data-v=view]"}[sel];
    if(kvm){ sel = kvm; if(!(await visible("#kvTop"))){ await rp(`setSheet("mid"); true`); await page.waitForTimeout(350); } }
    // Plan | Gemerkt steht nur noch ganz hoch im Bereich; sonst wählt die schwebende Auswahl (Wunschliste / Plan)
    const kvs = /\[data-tab=wish\]$/.test(sel) ? "w" : /\[data-act=dview\]\[data-v=p\]$/.test(sel) ? "d" : "";
    if(kvs && /k2seg|dkbs/.test(sel) && !(await visible(sel)) && await visible("#kvSel")) sel = "#kvSel [data-k="+kvs+"]";
    // Suche im Bereich (Neubau 09.12.): eigenes × der Suche entfällt, es schließt das × des Bereichs
    if(sel==="#srchPop .sr-x" && await page.evaluate(() => document.getElementById("srchPop").classList.contains("kvsr"))) sel = "#k2h .k2x";
  }
  // Aufbau 2E (Telefon hoch): Reise/Tag sitzen im geöffneten Bereich (erst die Leiste unten antippen), + und KI nur bei eingeklapptem Bereich (erst ×)
  if(/^#k2(trip|h)\b/.test(sel) && await visible("#sheetOpen")){ await page.locator("#sheetOpen").click(); await page.waitForTimeout(350); }
  if(/^#k2(add|ai)\b/.test(sel) && !(await visible(sel)) && await visible("#k2h .k2x")){ await page.locator("#k2h .k2x").click(); await page.waitForTimeout(350); }
  // Kopf C: ⋯ sitzt oben neben ×, Karte (rtoggle) und Rückblick (recap) stehen im ⋯-Menü
  if(sel==="#layersBtn" && await page.evaluate(() => document.body.classList.contains("k2e") && !document.getElementById("layers").hidden)) sel = "#layers .l-x"; // Bereich von unten deckt den Knopf: Schließen über ×
  if(sel==="#lTrBtn" && await page.evaluate(() => document.body.classList.contains("k2e"))) sel = "#lKbs [data-k=tr]";
  // Filter-Bereich (Ferdinand 08.12.): Linien sind eine eigene Seite – erneutes Antippen des Pfeils = ‹ zurück; × des Karten-Menüs schließt erst den Bereich darüber
  const lnm = /^#lnBtn-(sub|bus)$/.exec(sel), lpg = await page.evaluate(() => { const s = document.getElementById("laySub"); return s && !s.hidden ? (s.getAttribute("data-pg") || "-") : ""; });
  if(lnm && lpg && lpg!=="-"){ await page.locator("#laySub .ls-x").click(); await page.waitForTimeout(200); if(lpg===lnm[1]) return; }
  const dfm = /^\[data-act=dfold\]\[data-m=(\w+)\]$/.exec(sel);
  if(dfm && lpg && lpg!=="-"){ await page.locator("#laySub .ls-x").click(); await page.waitForTimeout(200); if(lpg==="d-"+dfm[1]) return; }
  if(sel==="#lKbs [data-k=tr]" && lpg){ for(let i = 0; i < 2 && await visible("#laySub"); i++){ await page.locator("#laySub .ls-x").click(); await page.waitForTimeout(200); } return; } // offener ÖPNV-Bereich: zuklappen = ×
    if(sel==="#layers .l-x" && lpg){ for(let i = 0; i < 2 && await visible("#laySub"); i++){ await page.locator("#laySub .ls-x").click(); await page.waitForTimeout(200); } }
  const km = /^(?:#body )?\.dkbs \[data-act=(daymore|recap|rtoggle)\]$/.exec(sel);
  if(km && await page.evaluate(() => document.body.classList.contains("k2e"))){
    // Planungsmodus „Reiter oben“ (08.12.): kein ⋯ mehr auf dem Telefon – Tests öffnen das (unsichtbare) Menü des Tages direkt; Rückblick sitzt in „Tag wählen“
    if(km[1]==="daymore"){ await rp(`openDayMore(cur, $("k2h").querySelector(".k2x")); true`); await page.waitForTimeout(150); return; }
    if(km[1]==="recap"){ await page.locator("#k2h .k2day").click(); await page.waitForTimeout(250); sel = "#catPop [data-act=recap]"; }
    else { await rp(`openDayMore(cur, $("k2h").querySelector(".k2x")); true`); await page.waitForTimeout(150); sel = "#jpMenu [data-act="+km[1]+"]"; }
  }
  const n = await page.locator(sel).count(); ok(n > 0, "Element fehlt: "+sel); try { await page.locator(sel).first().click(); } catch(e){ throw new Error((process.env.FULLERR ? (e.message||String(e)).split("\n").slice(0,14).join(" | ") : (e.message||String(e)).split("\n")[0])+" ("+sel+")"); } await page.waitForTimeout(250); }
// Filterbereich oben (Punkt 4, 09.12.2026): Liste/Entdecken haben oben nur den feinen Griff; Reise, Darstellung und Filter stehen im Bereich von oben
async function fbAuf(ctx){ if(!(await visible("#fbPanel"))) await click("#"+(ctx==="dc" ? "dcView" : "lsView")+" .fb-grip");
  await page.waitForFunction(() => { const p = document.getElementById("fbPanel"); return p && !p.hidden && Math.abs(p.getBoundingClientRect().top) < 1; }, null, {timeout:3000}); }
async function fbZu(){ if(await visible("#fbPanel")) await page.locator("#fbPanel [data-act=fbclose]").click(); await page.waitForFunction(() => { const p = document.getElementById("fbPanel"); return !p || p.hidden; }, null, {timeout:3000}); }
// „Auf der Karte“ (Aufbau 2E, Entwurf B): runde Knöpfe statt Kästchen – Tests schalten über den Knopf, sonst über das Kästchen
async function lfZurueck(){ if(await page.evaluate(() => { const l = document.getElementById("laySub"); return !!l && !l.hidden && l.hasAttribute("data-pg"); })){ await page.locator("#laySub .ls-x").click(); await page.waitForTimeout(200); } } // Filter-Bereich: von der Linien-Seite zurück zur Verkehrsmittel-Liste
async function layK2(){ const k = await page.evaluate(() => document.body.classList.contains("k2e")); if(k) await page.evaluate(() => Promise.all(document.getElementById("layers").getAnimations().map(a => a.finished.catch(() => {})))); return k; }
async function layVis(id){ return (await layK2()) ? visible("#lKbs [data-in="+id+"]") : visible("#"+id); }
// Filter-Bereich (#laySub) offen: das Karten-Menü dahinter schließt beim Antippen nur den Bereich – Tests schalten die Kachel dann direkt (wie ihr Knopf)
async function layKb(id){ if(await visible("#laySub")) await rp(`$("${id}").click(); k2LayKbs(); true`); else await page.locator("#lKbs [data-in="+id+"]").click(); }
async function layTap(id){ if(await layK2()) await layKb(id); else await page.locator("label:has(#"+id+")").click(); }
async function laySet(id, on){
  if(await layK2()){ if((await page.locator("#"+id).isChecked())!==on) await layKb(id); } else await page.locator("#"+id)[on ? "check" : "uncheck"](); }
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
    ST_ON = false; // Storage nur in den eigenen Tests (sonst hängt ein echter Upload ohne Netz, 13.12.2026)
    acct.user = {uid:"u_me", email:"me@test.de", emailVerified:true}; fbDb = null; acct.state = "ok"; lsSet("rp-dcdemo", "0"); DCSIG = "";
    S = {trips:{t_test:t}, cur:"t_test"}; cur = H; tab = "day"; sel = null; finEd = ""; finM = "";
    FR.friends = [{uid:"u_anna", name:"anna"},{uid:"u_ludwig", name:"Ludwig"},{uid:"u_clara", name:"Clara"}];
    renderGate(); renderAll();
    return {Y:Y, H:H};
  })()`);
}

let testNo = -1, teilNo = -1;
async function test(name, fn, opt){
  if(ONLY && !ONLY.toLowerCase().split("|").some(function(o){ return name.toLowerCase().includes(o); })) return; // mehrere Stichwörter mit | trennen
  const idx = ++testNo; if(TEIL && idx % TEIL[1] !== TEIL[0]) return;
  const ti = ++teilNo; if(SHARD && ti % SHARD[1] !== SHARD[0]) return;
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
      const em = e.message||String(e), wl = /waiting for (locator\(.*?\)|[^\n]*)\n/.exec(em);   // bei Zeitüberschreitung den Wähler mit ausgeben (sonst nur „locator.click: Timeout“)
      err = em.split("\n")[0]+(wl && /Timeout/.test(em.split("\n")[0]) ? " ("+wl[1].slice(0, 160)+" · "+em.trim().split("\n").pop().replace(/\x1b\[\d+m/g, "").trim().slice(0, 200)+")" : "")+(errs.length ? " | JS: "+errs.join(" | ") : "");
      if(run) await shot("FEHLER-"+name.replace(/[^\w]+/g, "_")).catch(()=>{});
    } finally { if(browser) await browser.close().catch(()=>{}); browser = null; globalThis.FOOTMOCK = false; }
  }
  results.push({name, idx, ok:false, ms:Date.now()-t0, err});
}

const OUT = process.env.OUT || "/tmp/chatbilder/web";
fs.mkdirSync(OUT, {recursive:true});
const snap = async n => { await page.waitForTimeout(700); await page.screenshot({path:path.join(OUT, n+".png")}); console.log("Bild", n); };
const DATEN = `acct.user = acct.user || {uid:"u_me", email:"me@test.de"};
  FR.friends = [{uid:"u1", name:"anna", email:"anna@x.de"}, {uid:"u2", name:"Ludwig", email:"l@x.de"}, {uid:"u3", name:"Clara", email:"c@x.de"}];
  CHPROF.u1 = {name:"anna", photo:""}; CHPROF.u2 = {name:"Ludwig", photo:""}; CHPROF.u3 = {name:"Clara", photo:""};
  var n = Date.now();
  CH.byId = {
    u1_u_me:{id:"u1_u_me", members:["u1","u_me"], at:n - 6e4, last:{t:"Bis morgen am Bahnhof!", from:"u1", at:n - 6e4}, read:{}},
    g_lissabon:{id:"g_lissabon", grp:true, name:"Lissabon 2027", members:["u_me","u1","u2","u3"], admin:["u_me"], at:n - 36e5, last:{t:"Abstimmung: Wohin am Samstag?", from:"u2", at:n - 36e5}, read:{u_me:n}},
    u2_u_me:{id:"u2_u_me", members:["u2","u_me"], at:n - 9e7, last:{t:"", place:"Brooklyn Bridge", from:"u_me", at:n - 9e7}, read:{u_me:n}},
    u3_u_me:{id:"u3_u_me", members:["u3","u_me"], at:n - 4e8, last:{t:"Danke für die Tipps 😊", from:"u3", at:n - 4e8}, read:{u_me:n}}};
  CH.list = [CH.byId.u1_u_me, CH.byId.g_lissabon, CH.byId.u2_u_me, CH.byId.u3_u_me]; CH.got = true;
  CHMC.u1_u_me = [
    {id:"m1", from:"u1", t:"Hey, wie war New York?", at:n - 864e5},
    {id:"m2", from:"u_me", t:"Großartig! Die High Line war das Beste.", at:n - 86e6, rx:{u1:"❤️"}},
    {id:"m3", from:"u_me", t:"", at:n - 85e6, place:{n:"Katz Deli", c:"essen", la:40.7223, lo:-73.9874, addr:"205 E Houston St"}},
    {id:"m4", from:"u1", t:"Da muss ich auch hin 😍", at:n - 84e6, re:{id:"m3", from:"u_me", t:"Katz Deli"}},
    {id:"m5", from:"u1", at:n - 7e6, poll:{q:"Wann treffen wir uns?", o:[{t:"Freitag"}, {t:"Samstag"}, {t:"Sonntag"}]}, pv:{u1:[1], u_me:[1]}},
    {id:"m6", from:"u_me", t:"Samstag passt perfekt", at:n - 65e5},
    {id:"m7", from:"u1", t:"Bis morgen am Bahnhof!", at:n - 6e4}];
  chSubMsgs = function(cid){ chMsgs = (CHMC[cid] || []).slice(); renderChMsgs(true); };`;
const start = async () => { await seed(); await rp(DATEN + " true"); };
await test("Bilder: Chat-Übersicht", async () => { await start(); await rp(`openChPage(); true`); await snap("01-uebersicht"); });
await test("Bilder: Verlauf", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("u1_u_me"); true`); await snap("02-verlauf");
  await rp(`cxOpen(); true`); await snap("03-plus-menue"); });
await test("Bilder: Nachricht halten", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("u1_u_me"); true`); await page.waitForTimeout(500);
  await rp(`chActOpen(document.querySelector('#chMsgs .ch-msg[data-mid="m6"] .ch-b') || document.querySelector('#chMsgs .ch-msg[data-mid="m6"]')); true`); await snap("04-halten"); });
await test("Bilder: Chat-Info", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("u1_u_me"); true`); await page.waitForTimeout(500); await rp(`chiOpen(); true`); await snap("05-info");
  await rp(`chOpenConv("g_lissabon"); true`); await page.waitForTimeout(600); await rp(`chiOpen(); true`); await snap("06-info-gruppe"); });
await test("Bilder: Gruppe", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("g_lissabon"); true`); await snap("07-gruppe"); });
await test("Bilder: Neuer Chat", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chNewStart(); true`); await snap("08-neu"); });
await test("Bilder: Abstimmung neu", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("u1_u_me"); true`); await page.waitForTimeout(500); await rp(`chPollNew(); true`); await snap("09-abstimmung-neu"); });
await test("Bilder: Reise teilen", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); await rp(`chOpenConv("u1_u_me"); true`); await page.waitForTimeout(500); await rp(`cxTripAsk("t_test"); true`); await snap("10-reise-teilen"); });
await test("Bilder: Suche", async () => { await start(); await rp(`openChPage(); true`); await page.waitForTimeout(300); const s = page.locator("#chView input[type=search], #chView .ch-q input").first(); if(await s.count()){ await s.focus(); await s.fill("an"); } await snap("11-suche"); });
for(const r of results) console.log(r.ok ? "ok " : "FEHLER ", r.name, r.err || "");
process.exit(0);
