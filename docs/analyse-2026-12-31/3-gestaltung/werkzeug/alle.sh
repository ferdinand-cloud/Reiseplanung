#!/bin/bash
# alle.sh PROF [DARK]  → 4 Teile parallel
cd /tmp/audit
for t in 0 1 2 3; do TEIL=$t/4 PROF=$1 DARK=$2 node lauf.mjs > log-$1-${2:-0}-$t.txt 2>&1 & done; wait
node -e '
const fs=require("fs"),d="out/'$1'-"+("'$2'"?"dunkel":"hell");let a=[];for(const f of fs.readdirSync(d))if(/^ergebnis-\d\.json$/.test(f))a=a.concat(JSON.parse(fs.readFileSync(d+"/"+f)));a.sort((x,y)=>x.i-y.i);fs.writeFileSync(d+"/ergebnis.json",JSON.stringify(a));console.log(d,a.length,"Ansichten,",a.filter(x=>x.err).length,"Fehler,",a.filter(x=>x.js.length).length,"mit JS-Fehlern")'
