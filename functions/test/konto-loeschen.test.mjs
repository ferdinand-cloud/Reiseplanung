import { test } from "node:test";
import assert from "node:assert/strict";
import { pruefen, reisePlan, freundeAus, FRISCH_S } from "../lib/konto-loeschen.js";

const T = Date.parse("2026-12-13T13:00:00Z");

test("Konto löschen nur angemeldet und mit frischer Anmeldung", () => {
  assert.equal(pruefen(null, T), "unauthenticated");
  assert.equal(pruefen({ uid: "" }, T), "unauthenticated");
  assert.equal(pruefen({ uid: "me", token: {} }, T), "failed-precondition");
  assert.equal(pruefen({ uid: "me", token: { auth_time: T / 1000 - FRISCH_S - 1 } }, T), "failed-precondition");
  assert.equal(pruefen({ uid: "me", token: { auth_time: T / 1000 - 30 } }, T), "");
});

test("Fremde Reise: nur austreten (Mitglied, Beobachter, Admin), Besitzer bleibt", () => {
  const p = reisePlan({ owner: "a", members: ["a", "me", "b"], viewers: ["me"], admins: ["a", "me"] }, "me");
  assert.equal(p.art, "verlassen");
  assert.deepEqual(p.felder, { members: ["a", "b"], viewers: [], admins: ["a"] });
  assert.ok(!("owner" in p.felder));
  assert.ok(!("admins" in reisePlan({ owner: "a", members: ["a", "me"], admins: ["a"] }, "me").felder));
});

test("Eigene Reise nur für mich: als gelöscht markiert", () => {
  assert.deepEqual(reisePlan({ owner: "me", members: ["me"] }, "me"), { art: "geloescht", felder: { json: "", deleted: true } });
});

test("Eigene gemeinsame Reise: erst Admin, dann Mitreisende/r, zuletzt Beobachter/in wird Besitzer", () => {
  let p = reisePlan({ owner: "me", members: ["me", "b", "c", "v"], viewers: ["v"], admins: ["me", "c"] }, "me");
  assert.equal(p.art, "uebergeben");
  assert.deepEqual(p.felder, { owner: "c", members: ["b", "c", "v"], viewers: ["v"], admins: [] });
  p = reisePlan({ owner: "me", members: ["me", "v", "b"], viewers: ["v"], admins: ["me"] }, "me");
  assert.deepEqual(p.felder, { owner: "b", members: ["v", "b"], viewers: ["v"], admins: [] });
  p = reisePlan({ owner: "me", members: ["me", "v"], viewers: ["v"] }, "me");
  assert.deepEqual(p.felder, { owner: "v", members: ["v"], viewers: [] }, "Beobachter wird Besitzer und Mitreisende/r");
});

test("Kaputte Felder machen nichts kaputt", () => {
  assert.equal(reisePlan(null, "me").art, "verlassen");
  assert.deepEqual(reisePlan({ owner: "me", members: "x" }, "me").art, "geloescht");
});

test("Freunde aus follows in beide Richtungen, ohne mich selbst", () => {
  assert.deepEqual(freundeAus([{ from: "me", to: "a" }, { from: "b", to: "me" }, { from: "me", to: "a" }, { from: "me", to: "me" }, null], "me").sort(), ["a", "b"]);
});
