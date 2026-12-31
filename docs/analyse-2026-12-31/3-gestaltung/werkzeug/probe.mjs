// node probe.mjs <ausgabe.png> <schritt> <schritt> ...   Schritte wie in lauf.mjs; "js:" gibt das Ergebnis aus; "shot:name" Zwischenbild; "key:Tab"; "type:text"; "tapxy:x,y"
import http from "node:http"; import fs from "node:fs"; import path from "node:path"; import { createRequire } from "node:module";
const require = createRequire(import.meta.url); const { chromium } = require("playwright");
const ROOT = process.env.ROOT || "/home/user/Reiseplanung"; const PROF = process.env.PROF || "phone", DARK = !!process.env.DARK;
const P = { phone:{vp:{width:390,height:844},mob:true,safe:{top:47,bottom:34}}, quer:{vp:{width:844,height:390},mob:true,safe:{left:47,right:47,bottom:21}}, laptop:{vp:{width:1440,height:900},mob:false}, ipad:{vp:{width:820,height:1180},mob:true,safe:{top:24,bottom:20}}, klein:{vp:{width:320,height:568},mob:true,safe:{top:20}} }[PROF];
const TYPES = {".html":"text/html", ".js":"text/javascript", ".css":"text/css", ".json":"application/json", ".webmanifest":"application/json", ".png":"image/png", ".svg":"image/svg+xml", ".woff2":"font/woff2", ".jpg":"image/jpeg"};
const srv = http.createServer((q, r) => { let f = path.join(ROOT, decodeURIComponent(q.url.split("?")[0])); if(f.endsWith("/")) f += "index.html"; fs.readFile(f, (e, d) => { if(e){ r.writeHead(404); r.end(); return; } r.writeHead(200, {"content-type": TYPES[path.extname(f)] || "application/octet-stream"}); r.end(d); }); }).listen(0);
const URL0 = `http://127.0.0.1:${srv.address().port}/index.html?rptest`;
const SEED = fs.readFileSync("/tmp/audit/seed.js", "utf8"), MESSEN = fs.readFileSync("/tmp/audit/messen.js", "utf8");
const [out, ...steps] = process.argv.slice(2);
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport:P.vp, deviceScaleFactor:PROF==="laptop"?1:2, isMobile:P.mob, hasTouch:P.mob, serviceWorkers:"block", locale:"de-DE", timezoneId:"Europe/Berlin", colorScheme:DARK?"dark":"light", reducedMotion:process.env.RM?"reduce":"no-preference" });
await ctx.route(/^https?:\/\/(?!127\.0\.0\.1)/, rt => { const u = rt.request().url(); if(u.includes("openfreemap.org/styles")) return rt.fulfill({ contentType:"application/json", body: JSON.stringify({version:8, sources:{tlbl:{type:"geojson", data:{type:"FeatureCollection", features:[]}}}, layers:[{id:"bg", type:"background", paint:{"background-color":DARK?"#22262b":"#e8e6e1"}}, {id:"water-lbl", type:"symbol", source:"tlbl"}, {id:"bld", type:"fill", source:"tlbl"}, {id:"base-lbl", type:"symbol", source:"tlbl"}]}) }); return rt.abort(); });
const page = await ctx.newPage(); page.on("pageerror", e => console.log("JS-FEHLER", e.message.split("\n")[0]));
if(P.safe) await (await ctx.newCDPSession(page)).send("Emulation.setSafeAreaInsetsOverride", {insets:Object.assign({top:0,left:0,right:0,bottom:0}, P.safe)});
await page.goto(URL0); await page.waitForFunction(() => typeof window.__rp === "function" && window.__rp("mapReady"), null, {timeout:30000});
await page.waitForFunction(() => { try { return window.__rp("acct.ready || acct.state===\"unconf\""); } catch(e){ return false; } }, null, {timeout:15000}).catch(() => {});
if(!process.env.OHNESEED) await page.evaluate(s => window.__rp(s), SEED); await page.waitForTimeout(500);
await page.evaluate(m => { (0, eval)(m); }, MESSEN);
for(const st of steps){ try {
  if(/^\d+$/.test(st)){ await page.waitForTimeout(+st); continue; }
  if(st.startsWith("click:")){ const s = st.slice(6); const ok = await page.evaluate(s => { const e = [...document.querySelectorAll(s)].find(x => x.getBoundingClientRect().width > 0) || document.querySelector(s); if(!e) return false; e.click(); return true; }, s); if(!ok) console.log("fehlt", s); await page.waitForTimeout(700); continue; }
  if(st.startsWith("tap:")){ await page.locator(st.slice(4)).first().click({timeout:4000}); await page.waitForTimeout(700); continue; }
  if(st.startsWith("tapxy:")){ const [x, y] = st.slice(6).split(",").map(Number); if(P.mob) await page.touchscreen.tap(x, y); else await page.mouse.click(x, y); await page.waitForTimeout(700); continue; }
  if(st.startsWith("txt:")){ const [root, t] = st.slice(4).split("|"); const ok = await page.evaluate(([r, t]) => { const e = [...document.querySelectorAll(r+" button,"+r+" [data-act],"+r+" a")].find(x => x.textContent.trim().includes(t) && x.getBoundingClientRect().width > 0); if(!e) return false; e.click(); return true; }, [root, t]); if(!ok) console.log("Knopf fehlt:", t); await page.waitForTimeout(900); continue; }
  if(st.startsWith("key:")){ await page.keyboard.press(st.slice(4)); await page.waitForTimeout(150); continue; }
  if(st.startsWith("type:")){ await page.keyboard.type(st.slice(5)); await page.waitForTimeout(300); continue; }
  if(st.startsWith("shot:")){ await page.screenshot({path:st.slice(5)}); continue; }
  if(st.startsWith("js:")){ console.log(await page.evaluate(s => { try { const v = (0, eval)(s); return typeof v === "string" ? v : JSON.stringify(v); } catch(e){ return "ERR "+e.message; } }, st.slice(3))); continue; }
  if(st==="messen"){ console.log(JSON.stringify(await page.evaluate(() => window.__pruefen()))); continue; }
  const v = await page.evaluate(s => { try { return String(window.__rp(s)); } catch(e){ return "ERR "+e.message; } }, st); if(String(v).startsWith("ERR")) console.log(st.slice(0,60), "→", v); await page.waitForTimeout(700);
} catch(e){ console.log("Schritt-Fehler", st.slice(0,50), String(e.message).split("\n")[0]); } }
await page.waitForTimeout(600); if(out && out!=="-") await page.screenshot({path:out}); await browser.close(); srv.close();
