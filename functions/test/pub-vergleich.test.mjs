import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { pubOf, mitHeute } from "../lib/pub-logik.js";
import { vergleiche, kanon, tagAm, stichprobe } from "../lib/pub-vergleich.js";

test("pub-logik.js ist aus dem aktuellen App-Code erzeugt", () => {
  execFileSync("node", ["../tools/pub-logik/erzeugen.mjs", "--pruefen"], { stdio: "pipe" });
});

const reise = () => ({
  id: "t1", name: "Rom", start: "2027-05-10", end: "2027-05-12", updatedAt: 1000,
  places: { a: { n: "Kolosseum" }, b: { n: "Geheimtipp" }, c: { n: "Hotel", k: "hotel" } },
  order: { "2027-05-10": ["a", "b"] }, done: { a: true, b: true }, notes: { a: "toll", b: "privat" },
  photos: { a: ["ph1", "ph2"] }, privP: { b: 1 }, privPh: { ph2: 1 }, tickets: { x: 1 }, stayB: { c: { nr: "123" } },
  journal: { "2027-05-10": { text: "• Kolosseum: toll\n• Geheimtipp: privat", hl: "Geheimtipp" } }, obsV: { plan: "all" },
});

test("pubOf entfernt Privates (Ort, Notiz, Foto, Tickets, Buchungen, Tagebuchzeile)", () => {
  const p = pubOf(reise());
  assert.ok(!p.places.b && !p.notes.b && !p.privP && !p.tickets && !p.stayB);
  assert.deepEqual(p.photos.a, ["ph1"]);
  assert.equal(p.journal["2027-05-10"].text, "• Kolosseum: toll");
  assert.equal(p.journal["2027-05-10"].hl, undefined);
});

test("vergleiche: gleich, wenn die App richtig gefiltert hat", () => {
  const M = reise();
  const trip = { json: JSON.stringify(pubOf(M)), updatedAt: 1000 }, priv = { json: JSON.stringify(M), updatedAt: 1000 };
  assert.deepEqual(vergleiche(trip, priv), { art: "gleich" });
});

test("vergleiche: anders, wenn Privates im öffentlichen Teil steht – nur Schlüsselnamen im Ergebnis", () => {
  const M = reise();
  const trip = { json: JSON.stringify(Object.assign(pubOf(M), { tickets: { x: 1 } })), updatedAt: 1000 };
  const r = vergleiche(trip, { json: JSON.stringify(M), updatedAt: 1000 });
  assert.equal(r.art, "anders");
  assert.deepEqual(r.schluessel, ["tickets"]);
});

test("vergleiche: ohne priv/data muss der öffentliche Teil schon gefiltert sein", () => {
  const ok = { json: JSON.stringify({ id: "t", name: "x", places: { a: { n: "A" } }, obsV: { plan: "all" } }), updatedAt: 5 };
  assert.equal(vergleiche(ok, null).art, "gleich");
  const leck = { json: JSON.stringify({ id: "t", places: { a: { n: "A" } }, privP: { a: 1 }, obsV: { plan: "all" } }), updatedAt: 5 };
  assert.equal(vergleiche(leck, null).art, "anders");
});

test("vergleiche: verschiedene Stände und gelöschte Reisen werden übersprungen", () => {
  assert.equal(vergleiche({ json: "{}", updatedAt: 2 }, { json: "{}", updatedAt: 1 }).art, "uebersprungen");
  assert.equal(vergleiche({ deleted: true, json: "" }, null).art, "uebersprungen");
});

test("„Erlebtes und heute“: Tag der Reise in Ortszeit, Nachbartage zählen mit", () => {
  const M = Object.assign(reise(), { obsV: { plan: "today" }, done: {}, photos: {}, tzo: -300, privP: {}, privPh: {}, tickets: {}, stayB: {} });
  const at = Date.parse("2027-05-11T02:00:00Z"); // in New York (UTC-5) noch der 10.
  assert.equal(tagAm(at, -300), "2027-05-10");
  M.updatedAt = at;
  const pub = mitHeute("2027-05-10", () => pubOf(M));
  assert.ok(pub.places.a && pub.places.b, "Stopps von heute bleiben");
  assert.equal(vergleiche({ json: JSON.stringify(pub), updatedAt: at }, { json: JSON.stringify(M), updatedAt: at }).art, "gleich");
  assert.equal(kanon({ b: 1, a: [2, 1] }), '{"a":[2,1],"b":1}');
});

test("Stichprobe: etwa jede 20. Speicherung, gleiche Kennung immer gleich", () => {
  let n = 0; for(let i = 0; i < 20000; i++) if(stichprobe("a1b2-" + i * 7919)) n++;
  assert.ok(n > 700 && n < 1300, "Anteil " + n);
  assert.equal(stichprobe("x9"), stichprobe("x9"));
});
