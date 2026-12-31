// node paar.mjs aus.png bild1 bild2 ...  → nebeneinander, 1x
import fs from "node:fs"; import { createRequire } from "node:module";
const require = createRequire(import.meta.url); const { chromium } = require("playwright");
const [out, ...files] = process.argv.slice(2); const w = +process.env.W || 390;
const b = await chromium.launch(); const p = await b.newPage({viewport:{width:files.length*(w+8)+8, height:600}});
fs.writeFileSync("/tmp/audit/_paar.html", `<body style="margin:0;background:#888;display:flex;gap:8px;padding:8px;align-items:flex-start">`+files.map(f => `<img src="file://${f.startsWith("/")?f:"/tmp/audit/"+f}" style="width:${w}px">`).join("")+`</body>`);
await p.goto("file:///tmp/audit/_paar.html"); await p.waitForLoadState("networkidle"); await p.screenshot({path:out, fullPage:true}); await b.close();
