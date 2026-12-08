import { test } from "node:test";
import assert from "node:assert/strict";
import { meldenswert, empfaenger, stumm, inhalt, abo, bremsStufe, rate, MAX_EMPF, MAX_PRO_MIN } from "../lib/push-logik.js";

const T = 1_800_000_000_000;
test("meldenswert: normale Nachricht ja, Teile/System/alt nein", () => {
  assert.equal(meldenswert({ from: "a", at: T, t: "Hi" }, T), true);
  assert.equal(meldenswert({ from: "a", img: "data:" }, T), false);       // Albumbild-Teil ohne at
  assert.equal(meldenswert({ from: "a", at: T, sys: { k: "new" } }, T), false);
  assert.equal(meldenswert({ from: "a", at: T - 11 * 60000, t: "x" }, T), false);
  assert.equal(meldenswert(null, T), false);
});
test("empfaenger: ohne Absender, ohne Doppelte, gedeckelt", () => {
  assert.deepEqual(empfaenger({ members: ["a", "b", "b", "c"] }, "a"), ["b", "c"]);
  const viele = Array.from({ length: 80 }, (_, i) => "u" + i);
  assert.equal(empfaenger({ members: viele }, "u0").length, MAX_EMPF);
  assert.deepEqual(empfaenger({ members: ["b", "c"] }, "a"), []); // Absender kein Mitglied → niemand
  assert.deepEqual(empfaenger({}, "a"), []);
});
test("stumm: Chat stumm oder Chat-Mitteilungen aus", () => {
  assert.equal(stumm({ mute: true }, null), true);
  assert.equal(stumm(null, { off: { chat: true } }), true);
  assert.equal(stumm({ mute: false }, { off: {} }), false);
});
test("inhalt: Einzelchat, Gruppe, Reisechat, Sprachnachricht", () => {
  const c = { members: ["a", "b"], names: { a: "Anna" } };
  assert.deepEqual(inhalt(c, { from: "a", t: "Hallo  du" }, "a_b"), { title: "Anna", body: "Hallo du", tag: "chat-a_b", cid: "a_b" });
  const g = { grp: true, name: "Lissabon", names: { a: "Anna" } };
  assert.equal(inhalt(g, { from: "a", t: "Wo seid ihr?" }, "g1").body, "Anna: Wo seid ihr?");
  assert.equal(inhalt(g, { from: "a", t: "x" }, "g1").title, "Lissabon");
  assert.equal(inhalt({ grp: true, trip: "t1", name: "" }, { from: "a", t: "x" }, "gt1").title, "Reisechat");
  assert.equal(inhalt(c, { from: "a", t: "", vo: { id: "v" } }, "a_b").body, "Sprachnachricht");
  assert.ok(inhalt(c, { from: "a", t: "x".repeat(500) }, "a_b").body.length <= 140);
});
test("abo: nur gültige https-Abos", () => {
  assert.deepEqual(abo({ ep: "https://web.push.apple.com/x", k: { p256dh: "p", auth: "s" } }), { endpoint: "https://web.push.apple.com/x", keys: { p256dh: "p", auth: "s" } });
  assert.equal(abo({ ep: "http://x", k: { p256dh: "p", auth: "s" } }), null);
  assert.equal(abo({ ep: "https://x" }), null);
});
test("inhalt ohne Vorschau: kein Text auf dem Sperrbildschirm", () => {
  const c = { members: ["a", "b"], names: { a: "Anna" } };
  assert.equal(inhalt(c, { from: "a", t: "Geheim" }, "a_b", false).body, "Neue Nachricht von Anna");
  const g = { grp: true, name: "Lissabon", names: { a: "Anna" } };
  assert.equal(inhalt(g, { from: "a", t: "Geheim" }, "g1", false).body, "Anna: Neue Nachricht");
});
test("bremsStufe: stufenweise", () => {
  assert.equal(bremsStufe({ costAmount: 4.5, budgetAmount: 5 }), 0);
  assert.equal(bremsStufe({ costAmount: 5, budgetAmount: 5 }), 1);
  assert.equal(bremsStufe({ costAmount: 14.9, budgetAmount: 5 }), 1);
  assert.equal(bremsStufe({ costAmount: 15, budgetAmount: 5 }), 2);
  assert.equal(bremsStufe({}), -1);
  assert.equal(bremsStufe({ costAmount: 1, budgetAmount: 0 }), -1);
});
test("rate: höchstens MAX_PRO_MIN je Minute", () => {
  let rl = null; const T0 = 60000 * 1000;
  for (let i = 0; i < MAX_PRO_MIN; i++) { const r = rate(rl, T0 + i); assert.equal(r.ok, true); rl = r.neu; }
  assert.equal(rate(rl, T0 + 500).ok, false);
  assert.equal(rate(rl, T0 + 60000).ok, true); // neue Minute
});
