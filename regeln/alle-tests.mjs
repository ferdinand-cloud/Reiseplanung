// Führt alle Regeltests nacheinander aus (im Emulator, gestartet von „npm test“) und schlägt fehl, sobald ein ✗ auftaucht.
import { readdirSync } from "node:fs";
import { spawnSync } from "node:child_process";
const dir = new URL("./tests/", import.meta.url);
let fehler = 0, gesamt = 0;
for(const f of readdirSync(dir).filter(x => /^regeln-test-.*\.mjs$/.test(x)).sort()){
  const r = spawnSync(process.execPath, [new URL(f, dir).pathname], { encoding: "utf8" });
  const out = (r.stdout || "") + (r.stderr || "");
  const ok = (out.match(/✓/g) || []).length, bad = (out.match(/✗/g) || []).length;
  gesamt += ok + bad; fehler += bad + (r.status && !bad ? 1 : 0);
  console.log(`${bad || r.status ? "✗" : "✓"} ${f}: ${ok} bestanden, ${bad} Fehler`);
  if(bad || r.status) console.log(out.split("\n").filter(l => l.startsWith("✗") || /Error/.test(l)).slice(0, 10).join("\n"));
}
console.log(fehler ? `${fehler} FEHLER von ${gesamt}` : `Alle ${gesamt} Regeltests bestanden`);
process.exit(fehler ? 1 : 0);
