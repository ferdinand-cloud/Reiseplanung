import { test } from "node:test";
import assert from "node:assert/strict";
import { generateKeyPairSync, createVerify } from "node:crypto";
import { geraet, jwt, schluessel, zugang, anfrage, zielVon, entfernen, mitTon, tonFuer } from "../lib/apns-logik.js";
import { nachricht, inhalt } from "../lib/push-logik.js";
import { artNachricht } from "../lib/mitteilung-logik.js";
import { reiseNachricht } from "../lib/beobachter-logik.js";

const BASIS = "https://ferdinand-cloud.github.io/Reiseplanung/";
const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const P8 = privateKey.export({ type: "pkcs8", format: "pem" });
const TOKEN = "a1b2c3d4".repeat(8);

test("geraet: nur Hex-Kennung mit Umgebung", () => {
  assert.deepEqual(geraet(TOKEN, { env: "dev", at: 1 }), { token: TOKEN, env: "dev", ton: "esel" });
  assert.deepEqual(geraet(TOKEN, { env: "prod" }), { token: TOKEN, env: "prod", ton: "esel" });
  assert.equal(geraet(TOKEN, { env: "x" }), null);
  assert.equal(geraet("abc", { env: "prod" }), null);
  assert.equal(geraet(TOKEN.toUpperCase(), { env: "prod" }), null);
});

test("jwt: ES256 mit kid/iss/iat, Signatur r||s prüfbar", () => {
  const t = jwt("TEAM123456", "KEY1234567", P8, 1800000000);
  const [k, i, s] = t.split(".");
  assert.deepEqual(JSON.parse(Buffer.from(k, "base64url")), { alg: "ES256", kid: "KEY1234567" });
  assert.deepEqual(JSON.parse(Buffer.from(i, "base64url")), { iss: "TEAM123456", iat: 1800000000 });
  const sig = Buffer.from(s, "base64url");
  assert.equal(sig.length, 64);
  const v = createVerify("SHA256"); v.update(k + "." + i);
  assert.ok(v.verify({ key: publicKey, dsaEncoding: "ieee-p1363" }, sig));
});

test("schluessel: .p8 auch ohne Zeilenumbrüche oder mit \\n lesbar", () => {
  const roh = P8.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  assert.ok(jwt("TEAM123456", "KEY1234567", roh));
  assert.ok(jwt("TEAM123456", "KEY1234567", P8.replace(/\n/g, "\\n")));
  assert.match(schluessel(roh), /^-----BEGIN PRIVATE KEY-----\n/);
});

test("zugang: ein Schlüssel für beide, eigener für Entwicklung möglich", () => {
  const cfg = { team: "TEAM123456", kid: "KEY1234567", p8: P8 };
  assert.equal(zugang(cfg, "dev").kid, "KEY1234567");
  assert.equal(zugang(cfg, "prod").bundle, "com.yovamo.app");
  assert.equal(zugang(Object.assign({ kidDev: "DEV1234567", p8Dev: P8 }, cfg), "dev").kid, "DEV1234567");
  assert.equal(zugang({ team: "x", kid: "KEY1234567", p8: P8 }, "prod"), null);
  assert.equal(zugang(null, "prod"), null);
});

test("anfrage: Chat-Nachricht → Stapel je Chat, Ton, Ziel ?chat=", () => {
  const chat = { members: ["a", "b"], names: { a: "Lena" } };
  const w = nachricht(inhalt(chat, { from: "a", t: "Hallo du" }, "c1"), BASIS);
  const a = anfrage(w, 1.8e12);
  const n = JSON.parse(a.nutzlast);
  assert.equal(n.aps.alert.title, "Lena");
  assert.equal(n.aps.alert.body, "Hallo du");
  assert.equal(n.aps["thread-id"], "chat-c1");
  assert.equal(n.aps.sound, "default");
  assert.equal(n.aps.category, "CHAT");
  assert.equal(n.aps["mutable-content"], 1);
  assert.equal(n.go, "?chat=c1");
  assert.equal(n.cid, "c1");
  assert.equal(a.kopf["apns-push-type"], "alert");
  assert.equal(a.kopf["apns-priority"], "10");
  assert.equal(a.kopf["apns-expiration"], String(1.8e9 + 86400));
});

test("anfrage: Gruppe trägt Gruppenname, Nur Name ohne Inhalt", () => {
  const chat = { members: ["a", "b"], names: { a: "Lena" }, grp: true, name: "Tokio 2027" };
  const n = JSON.parse(anfrage(nachricht(inhalt(chat, { from: "a", t: "Geheim" }, "g1", false), BASIS)).nutzlast);
  assert.equal(n.grp, 1);
  assert.equal(n.gname, "Tokio 2027");
  assert.equal(n.np, 1);
  assert.equal(n.aps.alert.body, "Neue Nachricht");
});

test("anfrage: Herz leise, Reise im Reisestapel, Rest Soziales", () => {
  const like = JSON.parse(anfrage(artNachricht({ art: "like", zu: ["story", "s1"], title: "Max gefällt deine Story", body: "x" }, BASIS)).nutzlast);
  assert.equal(like.aps["interruption-level"], "passive");
  assert.equal(like.aps.sound, undefined);
  assert.equal(like.aps["thread-id"], "sozial");
  assert.equal(like.art, "like");
  const r = anfrage(reiseNachricht({ tid: "t9", art: "los", title: "Anna ist losgereist", body: "Tokio" }, BASIS));
  assert.equal(JSON.parse(r.nutzlast).aps["thread-id"], "reise-t9");
  assert.equal(JSON.parse(r.nutzlast).go, "?reise=t9");
  assert.equal(anfrage("kaputt"), null);
});

test("anfrage: sehr langer Text bleibt unter 4 KB", () => {
  const chat = { members: ["a", "b"], names: { a: "Lena" } };
  const a = anfrage({ notification: { title: "x", body: "y".repeat(9000), navigate: BASIS, data: {} } });
  assert.ok(Buffer.byteLength(a.nutzlast) < 4096);
  assert.ok(anfrage(nachricht(inhalt(chat, { from: "a", t: "z".repeat(3000) }, "c1"), BASIS)));
});

test("zielVon und entfernen", () => {
  assert.equal(zielVon(BASIS + "?mitteilungen=1"), "?mitteilungen=1");
  assert.equal(zielVon("kein url"), "");
  assert.equal(entfernen(410, ""), true);
  assert.equal(entfernen(400, '{"reason":"BadDeviceToken"}'), true);
  assert.equal(entfernen(403, '{"reason":"InvalidProviderToken"}'), false);
  assert.equal(entfernen(429, ""), false);
});

test("Ton je Gerät: Standard Esel, std = iPhone-Ton, Herzen bleiben leise", () => {
  const chat = { members: ["a", "b"], names: { a: "Lena" } };
  const a = anfrage(nachricht(inhalt(chat, { from: "a", t: "Hallo" }, "c1"), BASIS));
  const tok = "ab".repeat(32);
  assert.equal(geraet(tok, { env: "prod" }).ton, "esel");
  assert.equal(geraet(tok, { env: "prod", ton: "std" }).ton, "std");
  assert.equal(geraet(tok, { env: "prod", ton: "../x" }).ton, "esel");
  assert.equal(JSON.parse(mitTon(a, "esel").nutzlast).aps.sound, "esel.caf");
  assert.equal(JSON.parse(mitTon(a, "std").nutzlast).aps.sound, "default");
  assert.equal(JSON.parse(mitTon(a, "toString").nutzlast).aps.sound, "esel.caf");
  assert.equal(JSON.parse(a.nutzlast).aps.sound, "default"); // Vorlage unverändert
  const like = anfrage(artNachricht({ art: "like", zu: ["story", "s1"], title: "x", body: "y" }, BASIS));
  assert.equal(JSON.parse(mitTon(like, "esel").nutzlast).aps.sound, undefined);
});

test("ungelesenChats: wie Web-Zahl, ohne stumme/archivierte/gelöschte, aktueller Chat zählt", async () => {
  const { ungelesenChats, mitZahl, anfrage: anf } = await import("../lib/apns-logik.js");
  const C = (id, at, from, read) => ({ id, d: { last: { at, from }, read } });
  const chats = [C("a", 100, "x"), C("b", 100, "ich"), C("c", 100, "x"), C("d", 100, "x"), C("e", 100, "x"), C("f", 50, "x", { ich: 60 }), C("g", 100, "x")];
  const n = ungelesenChats(chats, { c: 200 }, { d: { mute: true }, e: { arc: true }, g: { del: 100 } }, "ich", "neu");
  assert.equal(n, 2); // a + neu
  assert.equal(ungelesenChats([], {}, {}, "ich", "a"), 1);
  assert.equal(ungelesenChats([], {}, { a: { mute: true } }, "ich", "a"), 0);
  const a = anf({ notification: { title: "x", body: "y", navigate: "https://h/?chat=k", data: { cid: "k" } } });
  assert.equal(JSON.parse(mitZahl(a, 3).nutzlast).aps.badge, 3);
  assert.equal(JSON.parse(mitZahl(a, undefined).nutzlast).aps.badge, undefined);
});

test("Ton je Chat geht vor dem Gerät, neue Töne Wal/Drache/Biber", () => {
  assert.equal(tonFuer("wal", "esel"), "wal");
  assert.equal(tonFuer("", "drache"), "drache");
  assert.equal(tonFuer(undefined, undefined), "esel");
  assert.equal(tonFuer("quatsch", "std"), "std");
  const chat = { members: ["a", "b"], names: { a: "Lena" } };
  const a = anfrage(nachricht(inhalt(chat, { from: "a", t: "Hallo" }, "c1"), BASIS));
  for (const t of ["wal", "drache", "biber"]) assert.equal(JSON.parse(mitTon(a, t).nutzlast).aps.sound, t + ".caf");
});
