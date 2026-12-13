import { test } from "node:test";
import assert from "node:assert/strict";
import { pubOf, shareFor, mitHeute } from "../lib/pub-logik.js";
import { planen, freigabe, gleich, MAX_BEOB } from "../lib/pub-schreiben.js";

const voll = () => ({
  id: "t1", name: "Rom", start: "2027-05-10", end: "2027-05-12",
  places: { a: { n: "Kolosseum" }, b: { n: "Geheimtipp" } }, order: { "2027-05-10": ["a", "b"] },
  done: { a: true, b: true }, notes: { a: "toll", b: "geheim" }, photos: { a: ["ph1", "ph2"], b: ["ph3"] },
  privP: { b: 1 }, privPh: { ph2: 1 }, privTo: { "p:b": ["beo1"] }, tickets: { x: 1 }, stayB: { h: { nr: "1" } }, obsV: { plan: "all" },
});
const T = Date.parse("2027-05-10T12:00:00Z");

test("iPhone-App schrieb nur priv/data (neuer als die Reise) → Server schreibt gefilterte Fassung", () => {
  const M = voll();
  const p = planen({ json: "{}", updatedAt: 100, viewers: ["beo1", "beo2"] }, { json: JSON.stringify(M), updatedAt: 200 }, T);
  assert.equal(p.art, "schreiben");
  assert.equal(p.reise.updatedAt, 200);
  assert.equal(p.reise.name, "Rom");
  const pub = JSON.parse(p.reise.json);
  assert.deepEqual(pub, mitHeute("2027-05-10", () => pubOf(M)));
  assert.ok(!pub.places.b && !pub.notes.b && !pub.tickets && !pub.stayB && !pub.privP && !pub.privTo);
  assert.deepEqual(pub.photos.a, ["ph1"]);
  assert.ok(!p.reise.json.includes("Geheimtipp") && !p.reise.json.includes("geheim"), "nichts Privates im Text");
  assert.deepEqual(p.beob, ["beo1", "beo2"]);
});

test("Freigaben je Beobachter wie in der Web-App (shareFor), leer für nicht Freigegebene", () => {
  const M = voll();
  const f1 = freigabe(M, "beo1", "2027-05-10");
  assert.deepEqual(JSON.parse(f1), shareFor(M, "beo1"));
  assert.ok(JSON.parse(f1).places.b, "freigegebener privater Ort");
  assert.equal(freigabe(M, "beo2", "2027-05-10"), "");
});

test("Web-App schrieb Reise und priv/data gemeinsam (gleicher Stand) → Server ändert nichts", () => {
  const M = voll();
  assert.deepEqual(planen({ json: JSON.stringify(pubOf(M)), updatedAt: 200 }, { json: JSON.stringify(M), updatedAt: 200 }, T), { art: "nichts", grund: "schon aktuell" });
  assert.equal(planen({ json: "{}", updatedAt: 300 }, { json: JSON.stringify(M), updatedAt: 200 }, T).grund, "schon aktuell");
});

test("gelöschte, fehlende oder kaputte Reisen: nichts schreiben", () => {
  assert.equal(planen(null, { json: "{}", updatedAt: 2 }, T).grund, "keine Reise");
  assert.equal(planen({ deleted: true, json: "", updatedAt: 1 }, { json: "{}", updatedAt: 2 }, T).grund, "gelöscht");
  assert.equal(planen({ updatedAt: 1 }, { json: "{kaputt", updatedAt: 2 }, T).grund, "priv kaputt");
  assert.equal(planen({ updatedAt: 1 }, { json: "[1]", updatedAt: 2 }, T).grund, "priv kaputt");
  assert.equal(planen({ updatedAt: 1 }, null, T).grund, "kein priv");
});

test("„Nur Erlebtes“ (Standard): nicht Erlebtes fehlt in der öffentlichen Fassung", () => {
  const M = Object.assign(voll(), { obsV: undefined, privP: {}, privPh: {}, done: { a: true }, photos: {}, places: { a: { n: "A" }, c: { n: "Noch geplant" } } });
  const pub = JSON.parse(planen({ updatedAt: 1 }, { json: JSON.stringify(M), updatedAt: 2 }, T).reise.json);
  assert.ok(pub.places.a && !pub.places.c);
});

test("„Erlebtes und heute“: heute = Tag in Ortszeit der Reisenden (tzo)", () => {
  const M = Object.assign(voll(), { obsV: { plan: "today" }, done: {}, photos: {}, privP: {}, privPh: {}, tzo: -300, times: { a: "10:00" } });
  const spaet = Date.parse("2027-05-11T02:00:00Z"); // New York: noch der 10.
  const pub = JSON.parse(planen({ updatedAt: 1 }, { json: JSON.stringify(M), updatedAt: 2 }, spaet).reise.json);
  assert.ok(pub.places.a && pub.places.b, "Stopps von heute bleiben");
  assert.ok(!pub.times || !pub.times.a, "ohne Uhrzeit");
});

test("Kostenbremse: höchstens MAX_BEOB Beobachter, nur Texte", () => {
  const viewers = Array.from({ length: MAX_BEOB + 10 }, (_, i) => "u" + i).concat([null, 5]);
  assert.equal(planen({ updatedAt: 1, viewers }, { json: "{}", updatedAt: 2 }, T).beob.length, MAX_BEOB);
});

test("gleich: Schlüsselreihenfolge egal, leer = leer", () => {
  assert.ok(gleich('{"a":1,"b":2}', '{"b":2,"a":1}'));
  assert.ok(gleich("", undefined));
  assert.ok(!gleich("", "{}"));
});
