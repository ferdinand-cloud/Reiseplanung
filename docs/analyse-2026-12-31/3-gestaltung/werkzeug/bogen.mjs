// Übersichtsbögen: node bogen.mjs <ordner> [spalten] [breite]
import fs from "node:fs"; import path from "node:path"; import { createRequire } from "node:module";
const require = createRequire(import.meta.url); const { chromium } = require("playwright");
const dir = path.resolve(process.argv[2]); const cols = +process.argv[3] || 6; const w = +process.argv[4] || 260; const per = +process.argv[5] || cols*3;
const files = fs.readdirSync(dir).filter(f => f.endsWith(".png") && !f.startsWith("bogen")).sort();
const b = await chromium.launch(); const p = await b.newPage({viewport:{width:cols*(w+10)+10, height:800}});
for(let i = 0, n = 0; i < files.length; i += per, n++){
  const html = `<body style="margin:0;background:#888;font:12px sans-serif"><div style="display:grid;grid-template-columns:repeat(${cols},${w}px);gap:10px;padding:10px">` + files.slice(i, i+per).map(f => `<div><div style="background:#fff;padding:2px 4px;white-space:nowrap;overflow:hidden">${f.replace(".png","")}</div><img src="file://${path.join(dir, f)}" style="width:${w}px;display:block"></div>`).join("") + `</div></body>`;
  fs.writeFileSync("/tmp/audit/_bogen.html", html); await p.goto("file:///tmp/audit/_bogen.html"); await p.waitForLoadState("networkidle"); await p.waitForTimeout(300);
  await p.screenshot({path:path.join(dir, `bogen-${String(n).padStart(2,"0")}.png`), fullPage:true});
}
await b.close(); console.log(files.length, "Bilder");
