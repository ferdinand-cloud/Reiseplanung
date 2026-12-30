// Kontaktbogen aller gewählten Fotos zum Prüfen (nur Arbeitszweig): eine Zeile je Stadt, Schlüssel unter jedem Bild.
import { readFileSync, writeFileSync } from "node:fs";
import sharp from "sharp";
const UA = { "User-Agent": "YovamoEmpfehlungen/1.0 (https://github.com/ferdinand-cloud/Reiseplanung)" };
const D = JSON.parse(readFileSync(new URL("./daten.json", import.meta.url)));
const W = 200, H = 150, T = 18, staedte = [...new Set(D.map((z) => z.stadt))], spalten = Math.max(...staedte.map((s) => D.filter((z) => z.stadt === s).length));
const teile = [], esc = (t) => t.replace(/[<>&]/g, " ");
for (const [r, s] of staedte.entries()) for (const [c, z] of D.filter((z) => z.stadt === s).entries()) {
  let b = await sharp({ create: { width: W, height: H, channels: 3, background: "#ccc" } }).jpeg().toBuffer();
  if (z.url) for (let k = 0; k < 4; k++) { await new Promise((r) => setTimeout(r, k ? 5000 * k : 300)); const x = await fetch(z.url.replace(/\/1280px-/, "/330px-"), { headers: UA }); if (x.ok) { b = await sharp(Buffer.from(await x.arrayBuffer())).resize(W, H, { fit: "cover" }).toBuffer(); break; } }
  const t = Buffer.from(`<svg width="${W}" height="${T}"><rect width="100%" height="100%" fill="${z.fehler.length ? "#c33" : "#fff"}"/><text x="3" y="13" font-size="12" font-family="sans-serif">${esc(z.key)}</text></svg>`);
  teile.push({ input: b, left: c * W, top: r * (H + T) }, { input: await sharp(t).png().toBuffer(), left: c * W, top: r * (H + T) + H });
}
const bild = await sharp({ create: { width: spalten * W, height: staedte.length * (H + T), channels: 3, background: "#fff" } }).composite(teile).jpeg({ quality: 70 }).toBuffer();
writeFileSync(new URL("./uebersicht.jpg", import.meta.url), bild);
console.log("Übersicht", spalten * W, "x", staedte.length * (H + T));
