import { test } from "node:test";
import assert from "node:assert/strict";
import { art, meldenswert, empfaenger, stumm, erwaehnt, inhalt, abo, bremsStufe, rate, absender, ABSENDER, schonGelesen, nachricht, MAX_NUTZLAST, aktiv, MAX_EMPF, MAX_PRO_MIN, neueReaktion, reaktionInhalt } from "../lib/push-logik.js";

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
test("inhalt (Gestaltung A): Einzelchat, Gruppe „Max in …“, Reisechat, Arten", () => {
  const c = { members: ["a", "b"], names: { a: "Anna" } };
  assert.deepEqual(inhalt(c, { from: "a", t: "Hallo  du" }, "a_b"), { title: "Anna", body: "Hallo du", tag: "chat-a_b", cid: "a_b", wer: "Anna" });
  const g = { grp: true, name: "Tokio 2027", names: { a: "Max" } };
  const gi = inhalt(g, { from: "a", t: "Wo seid ihr?" }, "g1");
  assert.equal(gi.title, "Max in Tokio 2027");
  assert.equal(gi.body, "Wo seid ihr?");
  assert.equal(gi.grp, 1); assert.equal(gi.gname, "Tokio 2027");
  assert.equal(inhalt({ grp: true, trip: "t1", name: "", names: { a: "Max" } }, { from: "a", t: "x" }, "gt1").title, "Max in Reisechat");
  assert.equal(inhalt(c, { from: "a", t: "", vo: { id: "v", d: 14.2 } }, "a_b").body, "Sprachnachricht · 0:14");
  // Einmal-Foto: nur Text, nie Bild oder Vorschau (25.12.2026)
  assert.equal(inhalt(c, { from: "a", at: 1, eo: { id: "e1", w: 8, h: 6, st: 1 } }, "a_b").body, "Foto · Einmalansicht");
  assert.equal(inhalt(c, { from: "a", t: "", eta: { n: "MoMA", at: T, mode: "walk", st: "go" } }, "a_b").body, "Unterwegs · MoMA");
  assert.equal(inhalt(c, { from: "a", t: "", eta: { n: "MoMA", at: T, st: "arr" } }, "a_b").body, "Angekommen · MoMA");
  assert.equal(inhalt(c, { from: "a", t: "", photo: { n: "Senso-ji" } }, "a_b").body, "Foto · Senso-ji");
  assert.equal(inhalt(c, { from: "a", t: "", al: [{}, {}, {}] }, "a_b").body, "3 Fotos");
  assert.equal(inhalt(c, { from: "a", t: "", place: { n: "Shibuya Sky" } }, "a_b").body, "Ort · Shibuya Sky");
  assert.equal(inhalt(c, { from: "a", t: "", poll: { q: "Welches Restaurant?", o: [{}, {}, {}] } }, "a_b").body, "Abstimmung: Welches Restaurant? · 3 Optionen");
  assert.equal(inhalt(c, { from: "a", t: "Schau mal", photo: { n: "x" } }, "a_b").body, "Schau mal"); // Text geht vor
  assert.ok(inhalt(c, { from: "a", t: "x".repeat(500) }, "a_b").body.length <= 140);
});
test("abo: nur gültige https-Abos", () => {
  assert.deepEqual(abo({ ep: "https://web.push.apple.com/x", k: { p256dh: "p", auth: "s" } }), { endpoint: "https://web.push.apple.com/x", keys: { p256dh: "p", auth: "s" } });
  assert.equal(abo({ ep: "http://x", k: { p256dh: "p", auth: "s" } }), null);
  assert.equal(abo({ ep: "https://x" }), null);
  const k = { p256dh: "p", auth: "s" };
  for (const ep of ["https://fcm.googleapis.com/fcm/send/x", "https://updates.push.services.mozilla.com/wpush/v2/x", "https://db5.notify.windows.com/w/x"]) assert.ok(abo({ ep, k }), ep);
  for (const ep of ["https://boese.example/x", "http://web.push.apple.com/x", "https://push.apple.com.boese.example/", "https://boesegoogleapis.com/", "https://web.push.apple.com@boese.example/", "https://web.push.apple.com:8443/x", "https://169.254.169.254/", "x"]) assert.equal(abo({ ep, k }), null, ep);
});
test("inhalt ohne Vorschau: kein Text auf dem Sperrbildschirm", () => {
  const c = { members: ["a", "b"], names: { a: "Anna" } };
  assert.equal(inhalt(c, { from: "a", t: "Geheim" }, "a_b", false).body, "Neue Nachricht von Anna");
  const g = { grp: true, name: "Lissabon", names: { a: "Anna" } };
  const gn = inhalt(g, { from: "a", t: "Geheim" }, "g1", false);
  assert.equal(gn.body, "Neue Nachricht"); assert.equal(gn.title, "Anna in Lissabon"); assert.equal(gn.np, 1);
});
test("bremsStufe: stufenweise", () => {
  assert.equal(bremsStufe({ costAmount: 1.99, budgetAmount: 2 }), 0);
  assert.equal(bremsStufe({ costAmount: 2, budgetAmount: 2 }), 1);
  assert.equal(bremsStufe({ costAmount: 4.99, budgetAmount: 2 }), 1);
  assert.equal(bremsStufe({ costAmount: 5, budgetAmount: 2 }), 2);
  assert.equal(bremsStufe({}), -1);
});
test("rate: höchstens MAX_PRO_MIN je Minute", () => {
  let rl = null; const T0 = 60000 * 1000;
  for (let i = 0; i < MAX_PRO_MIN; i++) { const r = rate(rl, T0 + i); assert.equal(r.ok, true); rl = r.neu; }
  assert.equal(rate(rl, T0 + 500).ok, false);
  assert.equal(rate(rl, T0 + 60000).ok, true); // neue Minute
});
test("absender: Apple-taugliche Absenderangabe (Fehler 08.12.: .invalid → kein Push am iPhone)", () => {
  assert.equal(absender(undefined), ABSENDER);
  assert.equal(absender("push@reiseplan.invalid"), ABSENDER);
  assert.equal(absender("mailto:push@reiseplan.invalid"), ABSENDER);
  assert.equal(absender("mailto:a@localhost"), ABSENDER);
  assert.equal(absender("mailto:ich@beispiel.de"), "mailto:ich@beispiel.de");
  assert.ok(/^https:\/\/[a-z.-]+\.[a-z]{2,}\//.test(ABSENDER));
});
test("schonGelesen: gelesene Nachricht nicht mehr melden", () => {
  assert.equal(schonGelesen({ m: { c1: 2000 } }, "c1", { at: 1500 }), true);
  assert.equal(schonGelesen({ m: { c1: 1000 } }, "c1", { at: 1500 }), false);
  assert.equal(schonGelesen({ m: { c2: 9000 } }, "c1", { at: 1500 }), false);
  assert.equal(schonGelesen(null, "c1", { at: 1500 }), false);
});
test("nachricht: Declarative Web Push (Apple-Format), klein genug, Tipp öffnet Chat", () => {
  const j = nachricht({ title: "Max in Tokio", body: "Hallo", cid: "g1", wer: "Max", grp: 1, gname: "Tokio", tag: "chat-g1" });
  const m = JSON.parse(j);
  assert.equal(m.web_push, 8030);
  assert.equal(m.mutable, true); assert.equal(m.notification.mutable, true);
  assert.equal(m.notification.title, "Max in Tokio");
  assert.equal(m.notification.body, "Hallo");
  assert.equal(m.notification.navigate, "https://ferdinand-cloud.github.io/Reiseplanung/?chat=g1");
  assert.deepEqual(m.notification.data, { cid: "g1", wer: "Max", grp: 1, gname: "Tokio" });
  assert.equal(typeof m.notification.silent, "boolean");
  assert.ok(!("app_badge" in m.notification)); // nichts, was der strenge Parser ablehnen könnte
  assert.match(m.notification.tag, /^chat-g1-[a-z0-9]+$/); // zum Wegräumen (pushSweep) wiederfindbar
  const gross = nachricht({ title: "x", body: "y".repeat(5000), cid: "c", wer: "z" });
  assert.ok(Buffer.byteLength(gross) <= MAX_NUTZLAST);
});
test("aktiv: App offen → kein Push", () => {
  const T0 = 1_800_000_000_000;
  assert.equal(aktiv({ akt: T0 - 20000 }, T0), true);
  assert.equal(aktiv({ akt: T0 - 61000 }, T0), false);
  assert.equal(aktiv({ akt: 0 }, T0), false);
  assert.equal(aktiv({}, T0), false);
  assert.equal(aktiv(null, T0), false);
  assert.equal(aktiv({ akt: T0 + 3600e3 }, T0), false); // Uhr in der Zukunft zählt nicht
});

test("neueReaktion: nur neue/geänderte fremde Reaktion (Fehler 18.12.2026: Reaktion ohne Push)", () => {
  const m = { from: "a", at: T, t: "Gern, 9 Uhr?" };
  assert.deepEqual(neueReaktion({ ...m }, { ...m, rx: { b: "❤️" } }), { von: "b", e: "❤️" });
  assert.deepEqual(neueReaktion({ ...m, rx: { b: "❤️" } }, { ...m, rx: { b: "👍" } }), { von: "b", e: "👍" }); // geändert
  assert.equal(neueReaktion({ ...m, rx: { b: "❤️" } }, { ...m, rx: { b: "❤️" } }), null);   // unverändert (z. B. Stimme)
  assert.equal(neueReaktion({ ...m, rx: { b: "❤️" } }, { ...m, rx: { b: "" } }), null);     // entfernt
  assert.equal(neueReaktion({ ...m }, { ...m, rx: { a: "❤️" } }), null);                     // eigene Nachricht
  assert.equal(neueReaktion({ ...m }, { ...m, sys: { k: "new" }, rx: { b: "❤️" } }), null);
  assert.equal(neueReaktion({ ...m }, { ...m, rx: { b: "x".repeat(40) } }), null);           // kein Emoji
  assert.equal(neueReaktion(null, null), null);
});
test("reaktionInhalt: Titel wie Chat, Text wie Hinweis in der App, rx = 1", () => {
  const r = { von: "b", e: "❤️" };
  const o = reaktionInhalt({ members: ["a", "b"], names: { b: "Anna" } }, { from: "a", t: "Gern, 9 Uhr?" }, r, "a_b");
  assert.equal(o.title, "Anna"); assert.equal(o.body, "Hat mit ❤️ auf „Gern, 9 Uhr?“ reagiert"); assert.equal(o.rx, 1); assert.equal(o.cid, "a_b");
  const g = reaktionInhalt({ grp: true, name: "Rom", members: ["a", "b"], names: { b: "Anna" } }, { from: "a", photo: { n: "" } }, r, "g1");
  assert.equal(g.title, "Anna in Rom"); assert.equal(g.body, "Hat mit ❤️ auf „Foto“ reagiert");
  assert.equal(reaktionInhalt({ names: { b: "Anna" } }, { from: "a" }, r, "c").body, "Hat mit ❤️ auf „deine Nachricht“ reagiert");
  const np = reaktionInhalt({ names: { b: "Anna" } }, { from: "a", t: "geheim" }, r, "c", false);
  assert.equal(np.body, "Hat auf deine Nachricht reagiert"); assert.equal(np.np, 1);
  const j = JSON.parse(nachricht(o));
  assert.equal(j.notification.data.rx, 1); assert.match(j.notification.navigate, /\?chat=a_b$/);
});

test("Reise, Kontakt und PDF stehen mit Namen in der Mitteilung (25.12.2026)", () => {
  assert.equal(art({ t: "", trip: { n: "Rom" } }), "Reise · Rom");
  assert.equal(art({ t: "", ct: { u: "x", n: "Anna" } }), "Kontakt · Anna");
  assert.equal(art({ t: "", doc: { n: "Ticket.pdf" } }), "PDF · Ticket.pdf");
});

test("ohne Netz geschriebene Nachricht meldet sich nach dem Funkloch, alte und nachgeholte nicht (25.12.2026)", () => {
  const j = 1e12, min = 60000;
  assert.equal(meldenswert({ from: "a", at: j - 60 * min }, j, j - 1000), true);       // vor 1 h getippt, eben angekommen
  assert.equal(meldenswert({ from: "a", at: j - 60 * min }, j, j - 30 * min), false);  // Ereignis verspätet nachgeholt
  assert.equal(meldenswert({ from: "a", at: j - 60 * min }, j), false);
  assert.equal(meldenswert({ from: "a", at: j - 48 * 60 * min }, j, j - 1000), false); // älter als ein Tag
});

test("@-Erwähnung: kommt trotz stummer Gruppe, nie bei archivierten Chats oder ausgeschalteten Chat-Mitteilungen", () => {
  const g = { grp: true, name: "Rom", members: ["a", "b", "c"], names: { a: "Max" } };
  const m = { from: "a", at: 1, t: "Hey @Anna, kommst du?", mn: { b: "Anna" } };
  assert.equal(erwaehnt(g, m, "b"), true);
  assert.equal(erwaehnt(g, m, "c"), false);
  assert.equal(erwaehnt({ members: ["a", "b"] }, m, "b"), false); // Zweier-Chat
  assert.equal(erwaehnt(g, { ...m, t: "Hallo" }, "b"), false); // Name steht nicht im Text
  assert.equal(erwaehnt(g, { ...m, mn: { b: "" } }, "b"), false);
  assert.equal(erwaehnt(g, { ...m, mn: ["b"] }, "0"), false);
  assert.equal(erwaehnt(g, m, "toString"), false);
  assert.equal(stumm({ mute: true }, {}, true), false);
  assert.equal(stumm({ mute: true }, {}, false), true);
  assert.equal(stumm({ arc: true }, {}, false), true);
  assert.equal(stumm({ arc: true }, {}, true), true);
  assert.equal(stumm({}, { off: { chat: true } }, true), true);
  assert.equal(inhalt(g, m, "g1", true, true).body, "Hat dich erwähnt: Hey @Anna, kommst du?");
  assert.equal(inhalt(g, m, "g1", false, true).body, "Hat dich erwähnt");
  assert.equal(inhalt(g, m, "g1").body, "Hey @Anna, kommst du?");
});
