#!/bin/sh
# Baut den Storage- und App-Check-Teil von firebase.js neu (Firebase 12.19.0, gleiche Version wie der Rest von firebase.js).
# firebase.js = firebase-app-compat + auth-compat + firestore-compat (unverändert) + dieser Teil hinter der Marke.
# Der Teil nutzt die modulare Storage-API (getBlob, uploadBytes …), weil die compat-API kein getBlob hat
# und getDownloadURL öffentliche Dauer-Links erzeugt. @firebase/app kommt aus firebase.INTERNAL.modularAPIs
# der bereits geladenen app-compat – derselbe Weg, den die offiziellen *-compat.js-Dateien gehen.
set -e
cd "$(dirname "$0")"
T=$(mktemp -d)
cp shim-app.js entry.js "$T"/
( cd "$T" && npm init -y >/dev/null && npm i --silent firebase@12.19.0 esbuild@0.25 \
  && npx esbuild entry.js --bundle --format=iife --minify --target=es2020 --alias:@firebase/app=./shim-app.js --legal-comments=none --outfile=teil.js )
F=../../firebase.js
MARKE="/*@@firebase-storage 12.19.0@@*/"
node -e '
const fs=require("fs"), f=process.argv[1], m=process.argv[2], teil=fs.readFileSync(process.argv[3],"utf8");
let s=fs.readFileSync(f,"utf8"); const i=s.indexOf("\n"+m); if(i>-1) s=s.slice(0,i);
fs.writeFileSync(f, s.replace(/\n*$/,"")+"\n"+m+"\n"+teil.trim()+"\n");' "$F" "$MARKE" "$T/teil.js"
rm -rf "$T"
echo "firebase.js: Storage-Teil eingesetzt"
