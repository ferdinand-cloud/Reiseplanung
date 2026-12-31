import { test } from "node:test";
import assert from "node:assert/strict";
import { kommentarEmpf, kommentarText, artAus, reiseAenderung, reiseText, beobAnfrage, ankuendigung, tipp, artNachricht, ziel, storyHerz, storyHerzText } from "../lib/mitteilung-logik.js";

const T = 1.8e12;
const doc = { members: ["a", "b", "c", "v"], viewers: ["v"], owner: "a", name: "Rom" };
const ks = (L) => L.map((e) => e.an + ":" + e.art + ":" + e.k).sort();

test("Kommentar: Erwähnung vor Antwort vor Foto vor Kommentar, eine Mitteilung je Person", () => {
  const c = { by: "b", at: T, pid: "ph:f1", text: "Schön!", mentions: ["c"], replyTo: "x", replyToUid: "a" };
  assert.deepEqual(ks(kommentarEmpf(c, doc, { by: "a" }, false, T)), ["a:cmt:re", "c:cmt:men"]);
  assert.deepEqual(ks(kommentarEmpf({ by: "b", at: T, pid: "p1", text: "x" }, doc, null, false, T)), ["a:cmt:cm", "c:cmt:cm"]);
  assert.deepEqual(ks(kommentarEmpf({ by: "b", at: T, pid: "ph:f1", text: "x" }, doc, { by: "c" }, false, T)), ["a:cmt:cm", "c:cmt:phc"]);
});
test("Kommentar: Beobachter nur bei Erwähnung/Antwort öffentlicher Kommentare, nie bei privaten", () => {
  const c = { by: "b", at: T, pid: "p1", mentions: ["v"] };
  assert.ok(ks(kommentarEmpf(c, doc, null, false, T)).includes("v:cmt:men"));
  assert.ok(!ks(kommentarEmpf(c, doc, null, true, T)).some((x) => x.startsWith("v:")));
  assert.ok(!ks(kommentarEmpf({ by: "b", at: T, pid: "p1" }, doc, null, false, T)).some((x) => x.startsWith("v:")));
});
test("Kommentar: nie an sich selbst, nicht an Fremde, nicht alt, Absender muss Mitglied sein", () => {
  assert.deepEqual(kommentarEmpf({ by: "b", at: T, pid: "p1", mentions: ["b", "zz"] }, { members: ["b"] }, null, false, T), []);
  assert.deepEqual(kommentarEmpf({ by: "b", at: T - 11 * 60000, pid: "p1" }, doc, null, false, T), []);
  assert.deepEqual(kommentarEmpf({ by: "zz", at: T, pid: "p1" }, doc, null, false, T), []);
});
test("Gefällt mir: nur an Urheber des Fotos bzw. Kommentars", () => {
  assert.deepEqual(ks(kommentarEmpf({ by: "b", at: T, pid: "lk:f1" }, doc, { by: "c" }, false, T)), ["c:like:lk"]);
  assert.deepEqual(ks(kommentarEmpf({ by: "b", at: T, pid: "lc:k1", cby: "a" }, doc, null, false, T)), ["a:like:lc"]);
  assert.deepEqual(kommentarEmpf({ by: "b", at: T, pid: "lk:f1" }, doc, { by: "b" }, false, T), []);
  assert.deepEqual(kommentarEmpf({ by: "b", at: T, pid: "lk:f1" }, doc, null, false, T), []);
});
test("Texte und Sperrbildschirm ohne Text", () => {
  assert.deepEqual(kommentarText("men", "Hannah", "Rom", "", "Hallo @Ferdinand", true), { title: "Hannah hat dich erwähnt", body: "Hallo @Ferdinand" });
  assert.deepEqual(kommentarText("men", "Hannah", "Rom", "", "Hallo", false), { title: "Hannah hat dich erwähnt", body: "In „Rom“" });
  assert.equal(kommentarText("cm", "Hannah", "Rom", "Kolosseum", "", true).title, "Hannah hat „Kolosseum“ kommentiert");
  assert.equal(kommentarText("lk", "Hannah", "Rom", "", "❤", true).body, "In „Rom“");
  assert.equal(artAus({ off: { cmt: true } }, "cmt"), true);
  assert.equal(artAus({ off: { reise: true } }, "cmt"), false);
});
test("Reise: Beitritt an Besitzer, neue Einladungen", () => {
  const r = reiseAenderung({ owner: "a", members: ["a"], invites: ["x@y.de"] }, { owner: "a", members: ["a", "b", "v"], viewers: ["v"], invites: ["x@y.de", "Neu@Y.de"], viewInvites: ["Neu@Y.de"] });
  assert.deepEqual(r.beitritt, [{ an: "a", wer: "b", beob: false }, { an: "a", wer: "v", beob: true }]);
  assert.deepEqual(r.einladung, [{ mail: "neu@y.de", beob: true }]);
  assert.deepEqual(reiseAenderung(null, { owner: "a", members: ["a", "b"] }).beitritt, []);
  assert.deepEqual(reiseAenderung({ owner: "a", members: ["a"] }, { owner: "a", members: ["a", "b"], deleted: true }).beitritt, []);
  assert.equal(reiseText("join", "Hannah", "Rom", false).title, "Hannah ist „Rom“ beigetreten");
});
test("Beobachter-Anfrage an Besitzer laut Reise", () => {
  assert.deepEqual(beobAnfrage({ from: "b", trip: "t1", owner: "zz", at: Date.now() }, "t1_b", { owner: "a", name: "Rom" }), { an: "a", von: "b", reise: "Rom" });
  assert.equal(beobAnfrage({ from: "b", trip: "t1" }, "t1_c", { owner: "a" }), null);
  assert.equal(beobAnfrage({ from: "a", trip: "t1" }, "t1_a", { owner: "a" }), null);
});
test("Ankündigung und Tipp", () => {
  assert.equal(ankuendigung({ by: "b", byn: "Gefälscht", z: "Lissabon", at: T }, "a", T).titel("Hannah"), "Hannah fährt nach Lissabon", "Name kommt aus dem Profil");
  assert.equal(ankuendigung({ by: "b", z: "L", at: T, nt: false }, "a", T), null);
  assert.equal(ankuendigung({ by: "b", z: "L", at: T, until: "2020-01-01" }, "a", T), null);
  assert.equal(ankuendigung({ by: "a", z: "L", at: T }, "a", T), null);
  const tp = tipp({ from: "b", fromN: "Gefälscht", kind: "p", n: "Café X", at: T }, "a", T);
  assert.equal(tp.titel("Hannah"), "Hannah hat dir einen Tipp geschickt"); assert.equal(tp.titel(""), "Jemand hat dir einen Tipp geschickt");
  delete tp.titel; assert.deepEqual(tp, { an: "a", von: "b", body: "Café X", zu: null });
  assert.deepEqual(tipp({ from: "b", fromN: "H", kind: "p", n: "Café X", pid: "an1", at: T }, "a", T).zu, ["tipp", "an1"]);
});
test("Nachricht: Declarative Web Push, Ziel Reise oder Mitteilungen", () => {
  assert.equal(ziel("https://x/", { tid: "t1", pid: "p1" }), "https://x/?reise=t1&ort=p1");
  assert.equal(ziel("https://x/", {}), "https://x/?mitteilungen=1");
  const m = JSON.parse(artNachricht({ art: "like", title: "A", body: "B" }, "https://x/"));
  assert.equal(m.web_push, 8030);
  assert.equal(m.notification.navigate, "https://x/?mitteilungen=1");
  assert.equal(m.notification.data.art, "like");
});
test("Ziel je Art: Tipp öffnet den Inhalt (Ferdinand 18.12.2026)", () => {
  assert.equal(ziel("https://x/", { zu: ["story", "s1"] }), "https://x/?story=s1");
  assert.equal(ziel("https://x/", { zu: ["markiert", "t_1"] }), "https://x/?markiert=t_1");
  assert.equal(ziel("https://x/", { zu: ["ankuendigung", "k1"] }), "https://x/?ankuendigung=k1");
  assert.equal(ziel("https://x/", { zu: ["tipp", "an1"] }), "https://x/?tipp=an1");
  assert.equal(ziel("https://x/", { zu: ["anfrage", "t1"] }), "https://x/?anfrage=t1");
  assert.equal(ziel("https://x/", { zu: ["einladungen", "1"] }), "https://x/?einladungen=1");
  assert.equal(ziel("https://x/", { tid: "t1", pid: "ph:f1" }), "https://x/?reise=t1&ort=ph%3Af1");
  // unbekannte Art oder Kennung mit Sonderzeichen → Mitteilungen
  assert.equal(ziel("https://x/", { zu: ["chat", "c1"] }), "https://x/?mitteilungen=1");
  assert.equal(ziel("https://x/", { zu: ["story", "a/b"] }), "https://x/?mitteilungen=1");
  assert.equal(ziel("https://x/", { zu: ["story", "x&y=1"] }), "https://x/?mitteilungen=1");
  const m = JSON.parse(artNachricht({ art: "like", zu: ["story", "s1"], title: "A", body: "B" }, "https://x/"));
  assert.equal(m.notification.navigate, "https://x/?story=s1");
  assert.equal(m.notification.data.go, "https://x/?story=s1");
  assert.ok(storyHerzText("Anna", true).body.includes("Story"));
});
test("Story-Herz: nur beim Wechsel auf lk true, Empfänger aus dem Pfad, nie an sich selbst, nur frisch", () => {
  assert.deepEqual(storyHerz(null, { lk: true, at: T }, "own", "fan", T), { an: "own", von: "fan" });
  assert.deepEqual(storyHerz({ at: T - 5000, name: "x" }, { lk: true, at: T }, "own", "fan", T), { an: "own", von: "fan" });
  assert.equal(storyHerz({ lk: true, at: T }, { lk: true, at: T + 1 }, "own", "fan", T), null);   // Ansehen nach dem Herz
  assert.equal(storyHerz(null, { at: T, name: "x" }, "own", "fan", T), null);                    // nur gesehen
  assert.equal(storyHerz(null, { lk: false, at: T }, "own", "fan", T), null);
  assert.equal(storyHerz(null, { lk: true, at: T }, "own", "own", T), null);
  assert.equal(storyHerz(null, { lk: true, at: T - 3600e3 }, "own", "fan", T), null);
  assert.equal(storyHerz(null, { lk: true, at: T }, "a/b", "fan", T), null);
  assert.equal(storyHerzText("Anna", true).title, "Anna gefällt deine Story");
  assert.ok(!storyHerzText("Anna", false).title.includes("Anna"));
});
