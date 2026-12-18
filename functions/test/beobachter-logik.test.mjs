import { test } from "node:test";
import assert from "node:assert/strict";
import { faellig, erinnerung, reisende, bilanz, versatz, lokal, beobachter, reiseAus, antwort, reiseNachricht, tagPlus, idZeit } from "../lib/beobachter-logik.js";

// New York: 5 Tage, Ortszeit UTC-5 (vom Gerät gemeldet)
const reise = (x = {}) => Object.assign({
  name: "New York", start: "2027-05-10", end: "2027-05-14", tzo: -300,
  orte: [{ n: "New York", la: 40.7, lo: -74, from: "2027-05-10", to: "2027-05-14" }],
  places: { p1: { n: "Brooklyn Bridge" }, p2: { n: "DUMBO" } }, photos: {}, akt: {}, journal: {},
}, x);
const um = (key, h, tzo = -300) => Date.parse(key + "T00:00:00Z") + (h * 60 - tzo) * 60000; // Ortszeit → Weltzeit
const phId = (at) => "ph" + at.toString(36) + "abcd";

test("lokal/versatz: Gerätewert, sonst Längengrad", () => {
  assert.equal(versatz(reise()), -300);
  assert.equal(versatz(reise({ tzo: undefined })), -300); // -74° → -5 h
  assert.deepEqual(lokal(um("2027-05-10", 21), -300), { key: "2027-05-10", h: 21 });
  assert.equal(tagPlus("2027-05-31", 1), "2027-06-01");
  assert.equal(idZeit(phId(1.8e12), "ph"), 1.8e12);
});

test("losgereist: am ersten Tag ab 9 Uhr Ortszeit, nur einmal", () => {
  assert.equal(faellig(reise(), um("2027-05-10", 8), {}, "lena").length, 0);
  const L = faellig(reise(), um("2027-05-10", 9), {}, "lena");
  assert.equal(L.length, 1);
  assert.equal(L[0].art, "beg");
  assert.equal(L[0].title, "lena ist losgereist");
  assert.equal(L[0].body, "New York · 5 Tage");
  assert.equal(faellig(reise(), um("2027-05-10", 10), { beg: "2027-05-10" }, "lena").length, 0);
});

test("Tageszusammenfassung: abends, nur mit Neuem, Fotos/Orte/Tagebuch dieses Tages (Ortszeit)", () => {
  const tag = "2027-05-11", heute = um(tag, 15), gestern = um("2027-05-10", 15);
  const t = reise({
    photos: { p1: [phId(heute), phId(heute + 1000), phId(gestern)], px: [phId(heute)] }, // px: Ort nicht sichtbar → zählt nicht
    akt: { vs_p1: { t: "vs", p: "p1", at: heute }, vs_p2: { t: "vs", p: "p2", at: gestern } },
    journal: { [tag]: { text: "Regen, dann Sonne" } },
  });
  assert.deepEqual(bilanz(t, tag, -300), { fotos: 2, orte: ["Brooklyn Bridge"], tagebuch: true, leer: false });
  assert.equal(faellig(t, um(tag, 19), {}, "lena").length, 0);
  const L = faellig(t, um(tag, 20), {}, "lena");
  assert.equal(L.length, 1);
  assert.equal(L[0].title, "lena · Tag 2 in New York");
  assert.equal(L[0].body, "2 Fotos · Brooklyn Bridge · Tagebuch");
  assert.equal(faellig(t, um(tag, 21), { tag }, "lena").length, 0);   // schon geschickt
  assert.equal(faellig(t, um(tag, 23), {}, "lena").length, 0);        // zu spät
  assert.equal(faellig(reise(), um(tag, 20), {}, "lena").length, 0);  // nichts Neues → keine Mitteilung
  assert.equal(faellig(Object.assign({}, t, { obsV: { sum: false } }), um(tag, 20), {}, "lena").length, 0); // Reisender hat sie abgeschaltet
});

test("wieder zurück: Tag nach der Reise ab 18 Uhr", () => {
  const t = reise({ photos: { p1: ["a", "b"], p2: ["c"] } });
  assert.equal(faellig(t, um("2027-05-15", 17), {}, "lena").length, 0);
  const L = faellig(t, um("2027-05-15", 18), {}, "lena");
  assert.equal(L.length, 1);
  assert.equal(L[0].art, "ret");
  assert.equal(L[0].body, "New York · 5 Tage · 3 Fotos – Rückblick ansehen");
  assert.equal(faellig(t, um("2027-05-15", 19), { ret: "2027-05-14" }, "lena").length, 0);
});

test("Empfänger: nur Beobachter, die auch Mitglied sind; Reise-Mitteilungen abschaltbar", () => {
  assert.deepEqual(beobachter({ members: ["o", "v", "w"], viewers: ["v", "x", "v"] }), ["v"]);
  assert.deepEqual(beobachter({}), []);
  assert.equal(reiseAus({ off: { reise: true } }), true);
  assert.equal(reiseAus({ off: { chat: true } }), false);
});

test("Antwort auf eigenen Kommentar: nur echte Antworten an Mitglieder, keine Herzen, nicht an sich selbst, nicht alt", () => {
  const doc = { members: ["a", "b"] }, T = 1.8e12;
  assert.deepEqual(antwort({ by: "b", replyTo: "c1", replyToUid: "a", text: "Ja, toll!", at: T, pid: "p1" }, doc, T), { an: "a", text: "Ja, toll!" });
  assert.equal(antwort({ by: "a", replyTo: "c1", replyToUid: "a", text: "x", at: T }, doc, T), null);
  assert.equal(antwort({ by: "b", replyTo: "c1", replyToUid: "z", text: "x", at: T }, doc, T), null);
  assert.equal(antwort({ by: "b", replyTo: "c1", replyToUid: "a", text: "", at: T, pid: "lc:c1" }, doc, T), null);
  assert.equal(antwort({ by: "b", replyTo: "c1", replyToUid: "a", text: "x", at: T - 11 * 60000 }, doc, T), null);
  assert.equal(antwort({ by: "b", text: "x", at: T }, doc, T), null);
});

test("Nachricht: Declarative Web Push mit Ziel ?reise=ID", () => {
  const m = JSON.parse(reiseNachricht({ tid: "t1", art: "tag", title: "lena · Tag 2", body: "3 Fotos" }, "https://x.example/app/"));
  assert.equal(m.web_push, 8030);
  assert.equal(m.notification.navigate, "https://x.example/app/?reise=t1");
  assert.equal(m.notification.data.go, "https://x.example/app/?reise=t1");
  assert.ok(m.notification.tag.startsWith("reise-t1-tag-"));
  const r = JSON.parse(reiseNachricht({ tid: "t1", pid: "ph:x", art: "re", title: "a", body: "b" }, "https://x.example/"));
  assert.equal(r.notification.navigate, "https://x.example/?reise=t1&ort=ph%3Ax");
  const lang = JSON.parse(reiseNachricht({ tid: "t", title: "x", body: "y".repeat(5000) }, "https://x.example/"));
  assert.ok(lang.notification.body.length <= 100);
});

test("markiert: Push an die markierte Person", async () => {
  const { markiert, markiertNachricht } = await import("../lib/beobachter-logik.js");
  assert.deepEqual(markiert({ k: "p", by: "a", pl: "Brooklyn Bridge Park" }, "b"), { an: "b", story: false, text: "auf einem Foto · Brooklyn Bridge Park" });
  assert.equal(markiert({ k: "s", by: "a" }, "b").text, "in einer Story");
  assert.equal(markiert({ k: "p", by: "a" }, "a"), null);
  assert.equal(markiert({ k: "x", by: "a" }, "b"), null);
  assert.equal(markiert(null, "b"), null);
  const j = JSON.parse(markiertNachricht({ title: "Hannah hat dich markiert", body: "Du bist auf einem Foto" }, "https://x.y/app/"));
  assert.equal(j.notification.navigate, "https://x.y/app/?mitmir=1");
  assert.equal(j.notification.data.art, "tag");
  const j2 = JSON.parse(markiertNachricht({ title: "T", body: "B", id: "p_t1_f1" }, "https://x.y/app/"));
  assert.equal(j2.notification.navigate, "https://x.y/app/?markiert=p_t1_f1");
  assert.equal(JSON.parse(markiertNachricht({ title: "T", id: "a/b" }, "https://x.y/app/")).notification.navigate, "https://x.y/app/?mitmir=1");
});

test("freund: Push bei Freundschaftsanfrage und Annahme", async () => {
  const { freund, freundNachricht } = await import("../lib/beobachter-logik.js");
  assert.deepEqual(freund(null, { from: "a", to: "b", st: "req" }), { an: "b", von: "a", art: "req" });
  assert.deepEqual(freund({ from: "a", to: "b", st: "req" }, { from: "a", to: "b", st: "ok" }), { an: "a", von: "b", art: "ok" });
  assert.equal(freund({ from: "a", to: "b", st: "req" }, { from: "a", to: "b", st: "req", at: 2 }), null);
  assert.equal(freund(null, { from: "a", to: "b", st: "ok" }), null);
  assert.equal(freund({ from: "a", to: "b", st: "req" }, null), null);
  assert.equal(freund(null, { from: "a", to: "a", st: "req" }), null);
  const j = JSON.parse(freundNachricht({ title: "Freundschaftsanfrage", body: "X möchte" }, "https://x.test/app/"));
  assert.equal(j.web_push, 8030); assert.equal(j.notification.navigate, "https://x.test/app/?freunde=1"); assert.equal(j.notification.data.go, "https://x.test/app/?freunde=1");
});

test("Abend-Erinnerung an Reisende (16.12.): 19 Uhr Ortszeit, nur mit Beobachtern, nur wenn heute nichts zu sehen, einmal je Tag, abschaltbar", () => {
  const tag = "2027-05-11";
  assert.equal(erinnerung(reise(), um(tag, 18), {}, 2), null);
  const E = erinnerung(reise(), um(tag, 19), {}, 2);
  assert.equal(E.art, "erin");
  assert.equal(E.key, tag);
  assert.equal(E.title, "Tag 2 in New York – noch nichts geteilt");
  assert.match(E.body, /^2 Personen verfolgen deine Reise\. Füge Fotos von heute hinzu oder schreib einen Satz ins Tagebuch\.$/);
  assert.match(erinnerung(reise(), um(tag, 19), {}, 1).body, /^1 Person verfolgt/);
  assert.equal(erinnerung(reise(), um(tag, 20), {}, 2), null);            // ab 20 Uhr Tageszusammenfassung
  assert.equal(erinnerung(reise(), um(tag, 19), {}, 0), null);            // keine Beobachter
  assert.equal(erinnerung(reise(), um(tag, 19), { erin: tag }, 2), null); // schon geschickt
  assert.equal(erinnerung(reise({ obsV: { erin: false } }), um(tag, 19), {}, 2), null);
  assert.equal(erinnerung(reise(), um("2027-05-15", 19), {}, 2), null);   // nach der Reise
  assert.equal(erinnerung(reise({ journal: { [tag]: { text: "Regen" } } }), um(tag, 19), {}, 2), null);
  assert.equal(erinnerung(reise({ photos: { p1: [phId(um(tag, 12))] } }), um(tag, 19), {}, 2), null);
  assert.deepEqual(reisende({ members: ["a", "b", "c", "b"], viewers: ["c"] }), ["a", "b"]);
});
