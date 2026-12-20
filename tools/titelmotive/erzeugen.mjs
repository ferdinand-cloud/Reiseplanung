// Titelbild-Motive (Postkarte, Pastellflächen) als SVG-Dateien in bilder/titel/ – Formen aus dem Entwurf 20.12.2026 (Projektdateien titelbild-neu/quelle/mk.mjs).
// Aufruf: node tools/titelmotive/erzeugen.mjs   Neues Motiv: Eintrag in M ergänzen, Schlüssel in TMO (src/teile/09-profil.js) eintragen.
import fs from "fs";
const circ = (x, y, r) => `M${x - r} ${y}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0z`;
const rect = (x, y, w, h) => `M${x} ${y}h${w}v${h}h${-w}z`;
const arch = (x, y, w = 3.4, h = 6) => `M${x} ${y + h}v${-(h - w / 2)}a${w / 2} ${w / 2} 0 0 1 ${w} 0v${h - w / 2}z`;
const rng = (a, b, st) => { const o = []; for (let v = a; v <= b + 1e-6; v += st) o.push(v); return o; };
const spire = (x, top, w) => `M${x - w} 80Q${x - w} ${top + 14} ${x} ${top}Q${x + w} ${top + 14} ${x + w} 80z`;
const pine = (x, y, h) => `M${x} ${y - h}l${h * .28} ${h * .45}h${-h * .12}l${h * .2} ${h * .4}H${x - h * .36}l${h * .2} ${-h * .4}h${-h * .12}z`;
const palm = (s, x, base, h, w = 1.1) => { const tx = x - 1.5, ty = base - h, k = h / 20;
  return s(`M${x} ${base}Q${x + 1.5} ${base - h / 2} ${tx} ${ty}`, w * 1.2) + [[-5, -4.5, -10, -.5], [-3, -7, -9, -6], [1.5, -6.5, 6, -7], [5.5, -4.5, 10.5, -.5], [4, -1, 7, 4.5], [-3.5, -.5, -6.5, 4.5]].map((q) => s(`M${tx} ${ty}q${q[0] * k} ${q[1] * k} ${q[2] * k} ${q[3] * k}`, w)).join(''); };

const M = {
  paris: { n: 'Paris', sky: ['#F0CFC6', '#FCEFE4'], t: ['#E9C0B7', '#D69189', '#B56F6A'], band: '#C7827B', hi: '#F3D6CE', sun: [120, 29, 9], wasser: 1, L: [
    [0, (f) => f('M0 80Q28 61 66 80z') + f(rect(18, 60, 26, 12)) + f('M26.5 61Q26.5 47 31 42.5Q35.5 47 35.5 61z') + f('M19 61Q19 54 21.5 52Q24 54 24 61z') + f('M38 61Q38 54 40.5 52Q43 54 43 61z') + f('M45.5 72V50l2-5.500 2 5.500v22z')
      + f('M94 80V72h7v-3h7v3h26v-4h9v4h17v8z')],
    [1, (f, s, l) => f('M108 80V58h24v22h-7v-9a5 5 0 0 0-10 0v9z') + f(rect(107, 55.5, 26, 2.6)) + l(rect(110.5, 61.5, 19, 1)) + f(circ(97, 75.5, 4.8)) + f(circ(142, 75, 5.2)) + f(circ(151, 76.500, 4)) + f(circ(57, 76, 4.4)) + f(circ(8, 76, 4.6))],
    [2, (f, s, l) => s('M80 13V6', .7) + f('M78.800 12h2.400L82.500 34Q84 54 97 80h-7.500Q85 69.500 80 69.500T70.500 80H63Q76 54 77.500 34z') + f(rect(75.2, 33.5, 9.6, 2.2)) + f(rect(71.2, 51.5, 17.6, 2.8)) + l('M78.500 37.500h3l1.500 12.500h-6z')],
  ] },
  newyork: { n: 'New York', sky: ['#C3D1EE', '#F7ECE6'], t: ['#B9C7E5', '#8DA4D0', '#6880B2'], band: '#7890C0', hi: '#D6DFF2', sun: [136, 25, 8], wasser: 1, L: [
    [0, (f) => f('M28 80V60h7v-6h6v10h5V50h7v8h4V44h6v14h28V48h6v-6h5v14h5v-8h7v10h5v-6h6V80z')],
    [1, (f, s, l) => f('M49.500 80V36l3-9h4l3 9v44z') + s('M54.500 27V17', .7) + f('M106.500 80V44q0-13 5.500-22q5.500 9 5.500 22v36z') + s('M112 22V13', .7) + l('M109.500 36q2.500-5 5 0z') + l('M108.800 42q3.200-5 6.400 0z')],
    [2, (f, s, l) => f('M77 80V44h2.500V34h2V26h1.500v-6h.600V9h.800v11h.600v6H87v8h2v10h2.500v36z') + rng(79.5, 88, 2.1).map((x) => l(rect(x, 47, .8, 30))).join('')
      + f('M12.500 80v-5h2v-9h1.500v-3h8v3h1.500v9h2v5z') + f('M17.200 63L18.600 51.500Q20 49.500 21.400 51.500L22.800 63z') + f(circ(20, 49, 1.7)) + s('M21.300 52L23.600 43.500', 1.3) + f(circ(23.9, 42, 1.3)) + s('M18.300 47.700l-1-1.700M20 47v-2.200M21.700 47.700l1-1.700', .4)
      + f(rect(128, 54, 6, 26)) + f(rect(150, 54, 6, 26)) + l(arch(129.6, 61, 2.8, 9)) + l(arch(151.6, 61, 2.8, 9)) + s('M96 74Q118 72 131 55Q142 78 153 55Q158 68 164 72', .7) + s('M96 74.500h66', 1.4) + s('M110 71.500v3M117 67.500v7M123 62.500v12M137 63.500v11M142 66.500v8M147 63.500v11', .35)],
  ] },
  rom: { n: 'Rom', sky: ['#F4D6B4', '#FDF2E2'], t: ['#ECCAA3', '#D8A06C', '#B27847'], band: '#C58B58', hi: '#F5E1C8', sun: [102, 27, 9], L: [
    [0, (f) => f('M0 80V71Q30 63 60 69T120 67T160 71V80z') + f(rect(96.5, 47, 5, 33)) + f('M95.500 47l3.500-5.500 3.500 5.500z') + f('M2 72q0-9 8-10q8 1 8 10z')],
    [1, (f, s, l) => f('M113 61Q113 43 125 39Q137 43 137 61z') + f(rect(123.6, 33, 2.8, 6.5)) + s('M125 33V27.500M123.300 29.700h3.400', .6) + f(rect(111.5, 60, 27, 6.5)) + f(rect(102, 66, 46, 14)) + rng(105, 144, 3.9).map((x) => l(rect(x, 69, 1.3, 9))).join('') + rng(114.5, 134, 4.2).map((x) => l(rect(x, 61.6, 1.2, 3.4))).join('')],
    [2, (f, s, l) => f('M24 80V47h36l5 10h29v23z') + rng(27, 51, 6).map((x) => l(arch(x, 50.5))).join('') + rng(27, 87, 6).map((x) => l(arch(x, 61)) + l(arch(x, 71))).join('')
      + s('M150 80V59', 1.4) + f('M139 60q11-9 22 0q-11 2.800-22 0z') + s('M10 80V63', 1.2) + f('M1.500 64q8.500-7.500 17 0q-8.500 2.200-17 0z')],
  ] },
  london: { n: 'London', sky: ['#D1D0EC', '#F7EEEC'], t: ['#C4C3E3', '#9D9BCB', '#7775AB'], band: '#8A88BC', hi: '#DDDCF1', sun: [130, 25, 8], wasser: 1, L: [
    [0, (f, s) => s(circ(82, 47, 22), 1.1) + s(circ(82, 47, 19.2), .35) + rng(0, 11, 1).map((i) => { const a = i * Math.PI / 6; return s(`M82 47L${(82 + 22 * Math.cos(a)).toFixed(1)} ${(47 + 22 * Math.sin(a)).toFixed(1)}`, .3); }).join('')
      + rng(0, 15, 1).map((i) => { const a = (i + .5) * Math.PI / 8; return f(circ(+(82 + 23.2 * Math.cos(a)).toFixed(1), +(47 + 23.2 * Math.sin(a)).toFixed(1), 1.05)); }).join('') + s('M82 47L71.500 80M82 47L92.500 80', 1) + f(circ(82, 47, 1.9))
      + f('M103.500 80L108 23l4.500 57z') + f('M127 80Q124.500 56 130.500 45Q136.500 56 134 80z')],
    [1, (f, s, l) => f('M2 80V63h3v-6h2.500v6h8v-6H18v6h8v-6h2.500v6H36v17z') + rng(5.5, 32, 3.7).map((x) => l(rect(x, 68, 1.2, 7))).join('')],
    [2, (f, s, l) => f(rect(36, 31, 8, 49)) + f(rect(35, 28.5, 10, 2.5)) + f('M36.500 28.500L40 12.500l3.500 16z') + l(circ(40, 36.5, 2.8)) + [37.4, 39.55, 41.7].map((x) => l(rect(x, 43, .9, 34))).join('')
      + [120, 144].map((x) => f(`M${x - 4} 80V49h8v31z`) + f(`M${x - 5} 49L${x} 37l5 12z`) + l(rect(x - 1.1, 54, 2.2, 5.5)) + l(rect(x - 1.1, 62, 2.2, 5.5))).join('') + f(rect(124, 52.5, 16, 2.2)) + f(rect(98, 70.5, 62, 2.4)) + s('M116 50Q108 66 98 71', .8) + s('M148 50Q154 64 163 70', .8)],
  ] },
  barcelona: { n: 'Barcelona', sky: ['#DFD3F1', '#FCEEE3'], t: ['#CFC1E8', '#AC98D0', '#8671AE'], band: '#9985C1', hi: '#E5DCF4', sun: [34, 27, 8], wasser: 1, L: [
    [0, (f) => f(spire(80, 7, 5.5)) + f('M118 80V54Q118 40 124.500 37Q131 40 131 54V80z') + f('M0 80V72Q20 62 44 72l8 8z') + f('M141 80Q141 52 155 46V80z')],
    [1, (f, s, l) => [[66, 27], [73, 18], [87, 18], [94, 27]].map((p) => f(spire(p[0], p[1], 3.4)) + l(rect(p[0] - .5, p[1] + 10, 1, 14))).join('')],
    [2, (f, s, l) => f('M60 80V66l20-9 20 9v14z') + l(circ(80, 66.5, 2.6)) + [71, 78, 85].map((x) => l(arch(x, 74, 4, 6))).join('') + palm(s, 22, 80, 22) + palm(s, 37, 80, 15) + palm(s, 112, 80, 18)],
  ] },
  lissabon: { n: 'Lissabon', sky: ['#CBE3E4', '#FAF1E1'], t: ['#B8D6D8', '#7FB0B4', '#588C90'], band: '#6A9FA3', hi: '#D8EAEB', sun: [80, 31, 9], wasser: 1, L: [
    [0, (f, s) => [38, 106].map((x) => f(rect(x, 30, 3, 50)) + f(rect(x + 9, 30, 3, 50)) + f(rect(x, 34, 12, 1.6)) + f(rect(x, 46, 12, 1.6))).join('') + f(rect(0, 57, 160, 2.4)) + s('M-4 52Q20 52 44 31Q78 78 112 31Q136 52 164 52', .8)
      + s('M56 43.500v13.500M66 51v6M78 54.500v2.500M90 51v6M100 43.500v13.500M22 49v8M130 46.500v10.500', .3)
      + f(rect(141, 52, 4, 28)) + f(rect(139.5, 50.5, 7, 1.6)) + s('M143 50.500V42.500', 1.6) + s('M137.500 44.500h11', 1.2) + f(circ(143, 41.2, 1.1))],
    [1, (f, s, l) => f('M9 80V59h3v-2h2v2h9v-2h2v2h3v21z') + f(rect(14.5, 47, 8, 12)) + f('M13.500 47.500v-3h2v1.500h2v-1.500h2.500v1.500h2v-1.500h2v3z') + l(arch(17.2, 50, 2.6, 5)) + f(rect(28, 68, 9, 12)) + l(rect(12, 64, 1.4, 3)) + l(rect(17.8, 64, 1.4, 3)) + l(rect(23.6, 64, 1.4, 3))],
    [2, (f, s, l) => f('M52 80V72l6-4 6 4v-6l7-5 7 5v4l5-3 5 3v10z') + l(rect(56.5, 74, 2, 3)) + l(rect(69, 69, 2, 3)) + l(rect(73.5, 69, 2, 3)) + f('M100 80v-9.500q0-2 2-2h20q2 0 2 2V80z') + [103, 109, 115].map((x) => l(rect(x, 71, 4, 4))).join('') + s('M112 68.500V64.500M107 64.500h10', .5)],
  ] },
  strand: { n: 'Strand', sky: ['#CDE2EA', '#FBEFDD'], t: ['#A9CDD2', '#7FB0B4', '#5F9599'], band: '#93C0C5', by: 54, sun: [108, 30, 10], nc: '#B39A72', nx: 1, L: [
    ['#FFFFFF', (f, s) => s('M30 62h16M66 67h22M118 60h14M136 70h14M8 72h12', .7)],
    ['#F8F4EB', (f) => f('M78 53h14l-2.200 3h-9.600z') + f('M84.500 51.500V39l7.500 12.500z') + f('M83.500 51.500V42l-5 9.500z')],
    ['#EADBBF', (f) => f('M0 100V80Q46 68 100 80T160 78V100z')],
    ['#D69189', (f, s) => s('M114.500 66L112.500 87', 1) + f('M96 70Q112 50 132 66Q123 63.500 114.500 66Q105 64.500 96 70z')],
    ['#6FA08A', (f, s) => palm(s, 24, 94, 46, 1.9)],
  ] },
  stadt: { n: 'Stadt', sky: ['#D3DAE8', '#F6EFE8'], t: ['#C5CCDC', '#9EA9C0', '#7884A0'], band: '#8D98B2', hi: '#DFE4EE', sun: [28, 25, 8], L: [
    [0, (f) => f('M0 80V62h10v-8h8v12h6V48h10v14h6v-6h8V44h9v20h6V52h8v10h8V42h10v24h6v-8h8V48h9v14h6v-8h10v26z') + f(rect(146, 58, 14, 22))],
    [1, (f, s, l) => f(rect(79, 34, 2, 46)) + f(circ(80, 32, 3.3)) + s('M80 28.500V14', .6) + f(rect(100, 64, 24, 16)) + f('M104 64q0-9 8-10q8 1 8 10z') + s('M112 54v-4.500', .6) + rng(102.5, 120, 3.8).map((x) => l(rect(x, 67, 1.3, 9))).join('')
      + f(rect(44, 40, 12, 40)) + rng(46, 52, 3).map((x) => rng(43, 72, 4.2).map((y) => l(rect(x, y, 1.6, 2.2))).join('')).join('') + f(rect(128, 48, 10, 32)) + rng(130, 134, 3).map((x) => rng(51, 74, 4.2).map((y) => l(rect(x, y, 1.6, 2.2))).join('')).join('')],
    [2, (f, s, l) => f('M0 80V66l7-5 7 5v-3l6-4.500 6 4.500v17z') + l(rect(5.5, 70, 2.4, 3.4)) + l(rect(18.5, 68, 2.4, 3.4)) + f(rect(58, 61, 14, 19)) + rng(60.5, 68, 3.9).map((x) => rng(64, 74, 4.6).map((y) => l(rect(x, y, 1.8, 2.4))).join('')).join('')
      + f(circ(35, 73, 5.2)) + s('M35 80v-5', .9) + f(circ(91, 74.5, 4.4)) + s('M91 80v-4', .9) + f('M140 80V66l8-6 8 6v14z') + l(arch(146.3, 72, 3.4, 8))],
  ] },
  berge: { n: 'Berge', sky: ['#D1E5DA', '#F9F1E2'], t: ['#C2DBCB', '#9CC3AB', '#5E8D70'], band: '#86B496', by: 86, sun: [44, 28, 9], L: [
    [0, (f) => f('M0 86V58L22 40l14 12 18-22 20 24 16-14 22 22 16-12 32 26V86z')],
    ['#FFFFFF', (f) => f('M54 30l-6.600 8.100 4.100-1.700 2.500 3.200 2.800-3.800 3.600 1.900z') + f('M22 40l-5.400 4.400 3.600-.500 1.800 2.300 2.300-2.600 3 .900z') + f('M90 40l-5 4.400 3.400-.600 2 2.400 2.200-2.400 3.400.900z')],
    [1, (f) => f('M0 86V70l26-16 22 16 24-22 30 26 20-12 38 20V86z')],
    ['#7FAF93', (f) => f('M0 86V80Q40 68 80 80T160 76V86z')],
    [2, (f) => [[14, 84, 20], [26, 86, 14], [122, 82, 22], [136, 84, 16], [148, 83, 19], [100, 84, 11]].map((p) => f(pine(...p)) + f(rect(p[0] - .6, p[1] - 3, 1.2, 4))).join('')],
  ] },
  roadtrip: { n: 'Roadtrip', sky: ['#F2D3B6', '#FCF0DF'], t: ['#E6BD97', '#D8A06C', '#A8744A'], band: '#E4BC92', by: 60, sun: [80, 46, 11], L: [
    ['#D7A27A', (f) => f('M6 60V47h5v-4h12v6h5v11z') + f('M108 60V43h8v-7h12v5h6v8h10v11z') + f('M40 60v-4h9v4z')],
    ['#A9A9B0', (f) => f('M54 100L77.500 60h5L106 100z')],
    ['#FFFFFF', (f) => f('M79.700 63h.600l.200 3h-1z') + f('M79.400 70h1.200l.300 5h-1.800z') + f('M78.800 81h2.400l.500 8h-3.400z')],
    ['#7FB0B4', (f) => f('M69.500 92V78q0-3.500 3.500-3.500h14q3.500 0 3.500 3.500v14z')],
    ['#F6F1E7', (f, s) => f('M72.500 77.500q0-1 1-1h13q1 0 1 1v5.500h-15z') + s('M72.500 72.600h15', 1.5)],
    ['#6B6C76', (f) => f(rect(70.5, 92, 4, 2.6)) + f(rect(85.5, 92, 4, 2.6))],
    ['#7FA98C', (f, s) => s('M130 86V68M130 79h-4.500v-5M130 76h4.500v-4.500', 2.1) + s('M28 80V71M28 77h3.200v-3', 1.6)],
  ] },
  insel: { n: 'Insel', sky: ['#CCDDF0', '#FBF0E0'], t: ['#B4C8E6', '#8DA4D0', '#5F9279'], band: '#9DB6DA', by: 62, sun: [118, 27, 9], L: [
    ['#FFFFFF', (f, s) => s('M14 70h18M120 68h20M52 80h24M96 86h20M60 92h14', .7)],
    ['#EADBBF', (f) => f('M42 67Q78 52 118 67Q80 72.500 42 67z')],
    ['#86B496', (f) => f('M56 62.500Q79 47 104 62.500z')],
    ['#5F9279', (f, s) => palm(s, 74, 57, 24, 1.3) + palm(s, 88, 58, 17, 1.1)],
  ] },
  winter: { n: 'Winter', sky: ['#D5DEEC', '#F7F3EF'], t: ['#C5D0E0', '#A9B8CF', '#7C93A8'], band: '#F8FAFC', by: 84, sun: [118, 27, 8], nc: '#8FA0B8', L: [
    [0, (f) => f('M0 84V60L24 40l16 14 16-20 22 26 14-10 26 20 14-8 28 22V84z')],
    ['#FFFFFF', (f) => f('M56 34l-5.800 7.300 3.800-1.500 2.200 2.900 2.600-3.400 3.600 1.800z') + f('M24 40l-5.600 4.700 3.700-.600 1.900 2.400 2.300-2.700 3.300 1z')],
    [1, (f) => f('M0 84V72l30-14 28 14 26-10 34 14 42-12V84z')],
    ['#D8A06C', (f, s, l) => f(rect(60, 72, 20, 12)) + l(rect(64, 76, 3.4, 3.4)) + l(rect(72.5, 76, 3.6, 8))],
    ['#FFFFFF', (f) => f('M56.500 73.500L70 63l13.500 10.500z')],
    [2, (f) => [[20, 84, 22], [34, 85, 15], [104, 84, 20], [118, 85, 14], [140, 84, 24]].map((p) => f(pine(...p)) + f(rect(p[0] - .6, p[1] - 3, 1.2, 4))).join('')],
  ] },
};
let iid = 0;
// o.stil: 'fl' | 'li' · o.name: Ortsname zeigen · o.par: SVG-Ausschnitt
const ill = (k) => { const m = M[k], id = 'g', by = m.by || 80;
  let h = `<svg xmlns="http://www.w3.org/2000/svg" width="640" height="400" viewBox="0 0 160 100" preserveAspectRatio="xMidYMid slice">`;
  h += `<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${m.sky[0]}"/><stop offset=".8" stop-color="${m.sky[1]}"/></linearGradient></defs><rect width="160" height="100" fill="url(#${id})"/>`;
  h += `<circle cx="${m.sun[0]}" cy="${m.sun[1]}" r="${m.sun[2] + 5}" fill="#FFF8E6" fill-opacity=".35"/><circle cx="${m.sun[0]}" cy="${m.sun[1]}" r="${m.sun[2]}" fill="#FFF7E2" fill-opacity=".95"/>`;
  h += `<rect y="${by}" width="160" height="${100 - by}" fill="${m.band}"/>`;
  for (const [c, fn] of m.L) { const col = typeof c === 'number' ? m.t[c] : c, hi = m.hi || '#FFFFFF';
    h += fn((d) => `<path d="${d}" fill="${col}"/>`, (d, w) => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`, (d) => `<path d="${d}" fill="${hi}" fill-opacity=".8"/>`); }
  if (m.wasser) h += `<path d="M18 88h16M50 92h22M98 87h18M126 93h14" stroke="#fff" stroke-width=".8" stroke-linecap="round" stroke-opacity=".35"/>`;
  return h + '</svg>\n'; };
const OUT = new URL("../../bilder/titel/", import.meta.url);
fs.mkdirSync(OUT, { recursive: true });
for (const k of Object.keys(M)) fs.writeFileSync(new URL(k + ".svg", OUT), ill(k));
console.log(Object.keys(M).map((k) => k + " " + M[k].band).join("\n"));
