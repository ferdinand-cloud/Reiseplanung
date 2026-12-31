// node auswerten.mjs out/phone-hell [kategorie]
import fs from "node:fs";
const d = process.argv[2], kat = process.argv[3] || "";
const R = JSON.parse(fs.readFileSync(d+"/ergebnis.json"));
function grp(key, fmt, sig){ const m = new Map(); for(const r of R){ if(!r.m) continue; for(const x of (r.m[key]||[])){ const s = sig(x); if(!m.has(s)) m.set(s, {x, views:[]}); m.get(s).views.push(r.i); } } return [...m.values()].sort((a,b)=>b.views.length-a.views.length).map(o => fmt(o.x)+"  ["+o.views.length+"× z. B. "+o.views.slice(0,4).join(",")+"]"); }
const out = {};
out.tipp = grp("tipp", x => `${x.w}x${x.h} (sichtbar ${x.sicht}) ${x.el} „${x.txt}“`, x => x.el.split(" > ").slice(-2).join(">"));
out.ohneName = grp("ohneName", x => `${x.el} @${x.x},${x.y}`, x => x.el.split(" > ").slice(-2).join(">"));
out.kontrast = grp("kontrast", x => `${x.ra} (soll ${x.soll}) ${x.fs}px/${x.fw} ${x.fg}${x.op<1?" op"+x.op:""} auf ${x.bg}${x.u?" ?"+x.u:""}${x.ph?" Platzhalter":""}${x.dis?" aus":""} ${x.el} „${x.txt}“`, x => x.el.split(" > ").slice(-2).join(">")+x.fg+x.bg);
out.klein = grp("klein", x => `${x.fs}px ${x.el} „${x.txt}“`, x => x.el.split(" > ").slice(-2).join(">")+x.fs);
out.abgeschnitten = grp("abgeschnitten", x => `${x.el} „${x.txt}“ ${x.sw||""}>${x.cw||""} ${x.ell||x.zeilen}`, x => x.el.split(" > ").slice(-2).join(">"));
out.ueberRand = grp("ueberRand", x => `${x.el} ${x.l}..${x.r}`, x => x.el);
out.ueberlappt = grp("ueberlappt", x => `${x.a}  ×  ${x.b} (${x.w}x${x.h})`, x => x.a+x.b);
out.keinKnopf = (() => { const m = new Map(); for(const r of R) for(const k of (r.m&&r.m.keinKnopf||[])){ m.set(k, (m.get(k)||0)+1); } return [...m].sort((a,b)=>b[1]-a[1]).map(x=>x[0]+" ["+x[1]+"×]"); })();
out.felderOhneName = (() => { const m = new Map(); for(const r of R) for(const k of (r.m&&r.m.a11y.felderOhneName||[])){ m.set(k, (m.get(k)||0)+1); } return [...m].sort((a,b)=>b[1]-a[1]).map(x=>x[0]+" ["+x[1]+"×]"); })();
out.seitlich = R.filter(r => r.m && r.m.seiteScrolltSeitlich).map(r => r.n+" "+r.m.seiteScrolltSeitlich);
out.fett = grp("fett", x => x, x => x);
const sz = {}; for(const r of R) if(r.m) for(const k in r.m.groessen) sz[k] = (sz[k]||0)+r.m.groessen[k]; out.groessen = [Object.entries(sz).sort((a,b)=>a[0]-b[0]).map(x=>x.join("px:")).join("  ")];
out.fehler = R.filter(r => r.err || r.js.length).map(r => r.n+": "+(r.err||"")+" "+r.js.join("|"));
for(const k in out){ if(kat && k!==kat) continue; console.log("\n=== "+k+" ("+out[k].length+")"); for(const l of out[k].slice(0, +process.argv[4]||60)) console.log(l); }
