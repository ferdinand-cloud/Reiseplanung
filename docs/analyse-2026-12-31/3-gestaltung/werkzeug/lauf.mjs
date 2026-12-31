// Rundgang: öffnet jede Ansicht einzeln (frische Seite), macht ein Bild und misst.
// Aufruf: PROF=phone|quer|laptop|ipad DARK=1 OUT=/tmp/audit/out node lauf.mjs [Stichwort]   (TEIL=i/n verteilt)
import http from "node:http"; import fs from "node:fs"; import path from "node:path"; import { createRequire } from "node:module";
const require = createRequire(import.meta.url); const { chromium } = require("playwright");
const ROOT = process.env.ROOT || "/home/user/Reiseplanung";
const PROF = process.env.PROF || "phone", DARK = !!process.env.DARK, ONLY = process.argv[2] || "";
const TEIL = process.env.TEIL ? process.env.TEIL.split("/").map(Number) : null;
const P = { phone:{vp:{width:390,height:844},mob:true,safe:{top:47,bottom:34}}, quer:{vp:{width:844,height:390},mob:true,safe:{left:47,right:47,bottom:21}}, laptop:{vp:{width:1440,height:900},mob:false}, ipad:{vp:{width:820,height:1180},mob:true,safe:{top:24,bottom:20}}, klein:{vp:{width:320,height:568},mob:true,safe:{top:20}} }[PROF];
const NAME = PROF + (DARK ? "-dunkel" : "-hell");
const OUT = path.join(process.env.OUT || "/tmp/audit/out", NAME); fs.mkdirSync(OUT, {recursive:true});
const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".webmanifest":"application/json", ".png":"image/png", ".svg":"image/svg+xml", ".woff2":"font/woff2", ".jpg":"image/jpeg"};
const srv = http.createServer((q, r) => { let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html";
  fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); }); }).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;
const SEED = fs.readFileSync(new URL("./seed.js", import.meta.url), "utf8");
const MESSEN = fs.readFileSync(new URL("./messen.js", import.meta.url), "utf8");
const ITEMS = (await import("./ansichten.mjs")).default;
const browser = await chromium.launch();
const res = [];
let nr = -1;
for(const [i, it] of ITEMS.entries()){
  if(ONLY && !ONLY.split("|").some(o => it.n.toLowerCase().includes(o.toLowerCase()))) continue;
  if(it.nur && !it.nur.includes(PROF)) continue;
  nr++; if(TEIL && nr % TEIL[1] !== TEIL[0]) continue;
  const ctx = await browser.newContext({ viewport:P.vp, deviceScaleFactor:PROF==="laptop"?1:2, isMobile:P.mob, hasTouch:P.mob, serviceWorkers:"block", locale:"de-DE", timezoneId:"Europe/Berlin", colorScheme:DARK?"dark":"light" });
  await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => { const u = rt.request().url();
    if(u.includes("openfreemap.org/styles")) return rt.fulfill({ contentType:"application/json", body: JSON.stringify({version:8, sources:{tlbl:{type:"geojson", data:{type:"FeatureCollection", features:[]}}}, layers:[{id:"bg", type:"background", paint:{"background-color":DARK?"#22262b":"#e8e6e1"}}, {id:"water-lbl", type:"symbol", source:"tlbl"}, {id:"bld", type:"fill", source:"tlbl"}, {id:"base-lbl", type:"symbol", source:"tlbl"}]}) });
    return rt.abort(); });
  const page = await ctx.newPage(); const errs = []; page.on("pageerror", e => errs.push(e.message.split("\n")[0]));
  if(P.safe) await (await ctx.newCDPSession(page)).send("Emulation.setSafeAreaInsetsOverride", {insets:Object.assign({top:0,left:0,right:0,bottom:0}, P.safe)});
  const r = {n:it.n, i};
  const file = String(i).padStart(3,"0") + "-" + it.n.replace(/[^a-zA-Z0-9äöüÄÖÜß]+/g,"-").slice(0,44);
  try {
    await page.goto(URL0);
    await page.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, {timeout:30000});
    await page.waitForFunction(() => { try { return window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
    if(!it.ohneSeed) await page.evaluate(s => window.__rp(s), SEED);
    await page.waitForTimeout(500);
    await page.evaluate(m => { (0, eval)(m); }, MESSEN);
    for(const st of it.steps){
      if(typeof st === "number"){ await page.waitForTimeout(st); continue; }
      if(st.startsWith("click:")){ const s = st.slice(6); const ok = await page.evaluate(s => { const e = [...document.querySelectorAll(s)].find(x => x.getBoundingClientRect().width > 0) || document.querySelector(s); if(!e) return false; e.click(); return true; }, s); if(!ok) throw new Error("fehlt "+s); await page.waitForTimeout(700); continue; }
      if(st.startsWith("tap:")){ await page.locator(st.slice(4)).first().click({timeout:4000}); await page.waitForTimeout(700); continue; }
      if(st.startsWith("txt:")){ const [root, t] = st.slice(4).split("|"); const ok = await page.evaluate(([r, t]) => { const e = [...document.querySelectorAll(r+" button,"+r+" [data-act],"+r+" a")].find(x => x.textContent.trim().includes(t) && x.getBoundingClientRect().width > 0); if(!e) return false; e.click(); return true; }, [root, t]); if(!ok) throw new Error("Knopf fehlt: "+t); await page.waitForTimeout(900); continue; }
      const v = await page.evaluate(s => { try { return String(window.__rp(s)); } catch(e){ return "ERR "+e.message; } }, st); if(String(v).startsWith("ERR")) throw new Error(st.slice(0,70)+" → "+v); await page.waitForTimeout(700);
    }
    await page.waitForTimeout(it.wait || 1000);
    await page.screenshot({ path: path.join(OUT, file+".png") });
    r.m = await page.evaluate(() => window.__pruefen());
    r.bild = file+".png";
  } catch(e){ r.err = String(e.message).split("\n")[0]; await page.screenshot({ path: path.join(OUT, file+"-FEHLER.png") }).catch(() => {}); }
  r.js = errs.slice(0,4); res.push(r);
  console.log((r.err ? "✗ " : "✓ ") + it.n + (r.err ? "  → "+r.err : "") + (r.js.length ? "  JS: "+r.js.join(" | ") : ""));
  await ctx.close();
}
fs.writeFileSync(path.join(OUT, "ergebnis"+(TEIL ? "-"+TEIL[0] : "")+(ONLY ? "-"+ONLY.replace(/\W/g,"") : "")+".json"), JSON.stringify(res));
await browser.close(); srv.close();
