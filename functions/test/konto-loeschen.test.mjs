import { test } from "node:test";
import assert from "node:assert/strict";
import { pruefen, reisePlan, freundeAus, abraeumen, FRISCH_S } from "../lib/konto-loeschen.js";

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

/* kleines Firestore im Speicher, nur was abraeumen() benutzt */
function speicher(daten) {
  const D = new Map(Object.entries(daten)), snap = (p) => ({ id: p.split("/").pop(), ref: doc(p), exists: D.has(p), data: () => D.get(p) });
  const setzen = (p, v, m) => { D.set(p, m ? { ...(D.get(p) || {}), ...v } : v); };
  const doc = (p) => ({ path: p, get: async () => snap(p), delete: async () => { D.delete(p); }, set: async (v, o) => setzen(p, v, o && o.merge), update: async (v) => setzen(p, v, true), collection: (c) => col(p + "/" + c) });
  const col = (c, f = []) => ({ doc: (i) => doc(c + "/" + i), where: (k, op, v) => col(c, [...f, [k, op, v]]),
    get: async () => { const docs = [...D.keys()].filter((p) => p.startsWith(c + "/") && !p.slice(c.length + 1).includes("/") && f.every(([k, op, v]) => op === "==" ? D.get(p)[k] === v : (D.get(p)[k] || []).includes(v))).map(snap); return { docs, size: docs.length }; } });
  const tx = { get: (r) => r.get(), set: (r, v, o) => setzen(r.path, v, o && o.merge), update: (r, v) => setzen(r.path, v, true), delete: (r) => D.delete(r.path) };
  return { D, db: { doc, collection: (c) => col(c), runTransaction: (fn) => fn(tx), recursiveDelete: async (r) => { for (const k of [...D.keys()]) if (k === r.path || k.startsWith(r.path + "/")) D.delete(k); } } };
}
test("Abräumen: rein persönliche Daten sind weg, Fremdes und Chat-Nachrichten bleiben", async () => {
  const { D, db } = speicher({
    "profiles/me": { name: "Ich", nameLower: "ich" }, "usernames/ich": { uid: "me" },
    "chread/me": { m: {} }, "chread/a": { m: {} }, "chcfg/me/c/c1": { mute: true }, "chcfg/a/c/c1": {},
    "tagIn/me/items/1": { by: "a" }, "tagIn/a/items/1": { by: "me" }, "blocks/me_a": { by: "me" }, "blocks/a_me": { by: "a" },
    "vreqs/t_me": { from: "me" }, "vreqs/t_a": { from: "a" }, "stidx/me": {}, "stories/me/items/s": { by: "me" }, "stories/me/items/s/v/a": {}, "stories/a/items/s": {},
    "hls/me/items/h_a": {}, "users/me/hls/h": {}, "users/me/plans/p": { rcp: ["a"] }, "planIn/a/items/me_p": {}, "users/a/hls/h": {}, "planFw/me/items/x": {}, "srv/rl_me": {},
    "chats/a_me": { members: ["a", "me"] }, "chats/a_me/msgs/1": { from: "me", t: "Hallo" }, "pub/me_1": { by: "me", name: "Ich" },
  });
  const r = await abraeumen(db, { delete: () => undefined, arrayRemove: () => [] }, "me", "", T);
  assert.deepEqual(r.fehler, []);
  assert.deepEqual([...D.keys()].sort(), ["blocks/a_me", "chats/a_me", "chats/a_me/msgs/1", "chcfg/a/c/c1", "chread/a", "profiles/me", "pub/me_1", "stories/a/items/s", "tagIn/a/items/1", "users/a/hls/h", "vreqs/t_a"]);
  assert.equal(D.get("profiles/me").deleted, true); assert.equal(D.get("pub/me_1").name, "Gelöschter Nutzer");
});
