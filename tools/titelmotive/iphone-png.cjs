// Motive für die iPhone-App als PNG (960×600) in apple/Yovamo/Assets.xcassets/titel-<motiv>.imageset rendern (nach erzeugen.mjs): node tools/titelmotive/iphone-png.cjs
const { chromium } = require('playwright'); const fs = require('fs'); const path=require('path');
const src = '/home/user/Reiseplanung/bilder/titel', dst = '/home/user/Reiseplanung/apple/Yovamo/Assets.xcassets';
(async () => { const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 960, height: 600 } });
for (const f of fs.readdirSync(src).filter(x => x.endsWith('.svg'))) { const k = f.slice(0, -4);
  const svg = fs.readFileSync(path.join(src, f), 'utf8').replace('width="640" height="400"', 'width="960" height="600"');
  await p.setContent(`<html><body style="margin:0">${svg}</body></html>`);
  const dir = path.join(dst, `titel-${k}.imageset`); fs.mkdirSync(dir, { recursive: true });
  await p.screenshot({ path: path.join(dir, `titel-${k}.png`), clip: { x: 0, y: 0, width: 960, height: 600 } });
  fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({ images: [{ filename: `titel-${k}.png`, idiom: 'universal' }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n'); }
await b.close(); })();
