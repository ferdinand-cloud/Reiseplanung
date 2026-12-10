import { test } from "node:test";
import assert from "node:assert/strict";
import { mail, esc, adresse, anrede, ziel, rateMail, tagOk, kennung, ABSENDER, MAX_JE_STUNDE, MAX_JE_TAG, ARTEN, eigenerLink } from "../lib/mail-logik.js";

const T = 1_800_000_000_000;
test("Absender ist noreply@yovamo.com", () => { assert.deepEqual(ABSENDER, { name: "Yovamo", email: "noreply@yovamo.com" }); });
test("mail: beide Arten fertig, Link maskiert, keine Platzhalter, Name ohne HTML", () => {
  for (const art of ARTEN) {
    const m = mail(art, "https://reiseplan-849ef.firebaseapp.com/__/auth/action?mode=x&oobCode=abc", "Ferdi<b>nand</b>");
    assert.ok(m.betreff.includes("Yovamo"));
    assert.ok(!/%LINK%|%DISPLAY_NAME%/.test(m.html + m.text));
    assert.ok(m.html.includes("mode=x&amp;oobCode=abc"));
    assert.ok(m.text.includes("mode=x&oobCode=abc"));
    assert.ok(!/<b>/.test(m.html));
    assert.ok(m.html.includes("Hallo Ferdibnandb,"));
    assert.ok(m.html.includes("prefers-color-scheme: dark"));
    assert.ok(m.html.length < 102000); // Gmail kürzt ab ~102 KB
  }
  assert.ok(mail("bestaetigen", "https://x.y/z").html.includes("Hallo,"));
  assert.throws(() => mail("bestaetigen", "javascript:alert(1)"));
  assert.throws(() => mail("werbung", "https://x.y"));
});
test("esc / adresse / anrede / ziel", () => {
  assert.equal(esc(`<a href="x">'&`), "&lt;a href=&quot;x&quot;&gt;&#39;&amp;");
  assert.equal(adresse(" Max@Example.COM "), "max@example.com");
  for (const f of ["", "max", "a@b", "a b@c.de", "a@b.de,c@d.de", "<a@b.de>"]) assert.equal(adresse(f), "");
  assert.equal(anrede("  Kauf jetzt!!! http://spam.example  "), "Kauf jetzt httpspam.example");
  assert.equal(anrede("x".repeat(50)).length, 30);
  assert.equal(ziel("https://ferdinand-cloud.github.io/Reiseplanung/"), "https://ferdinand-cloud.github.io/Reiseplanung/");
  assert.equal(ziel("https://boese.example/"), "");
  assert.equal(ziel("https://ferdinand-cloud.github.io.boese.example/"), "");
});
test("Ratenbremse je Stunde und Tagesdeckel", () => {
  let d = null;
  for (let i = 0; i < MAX_JE_STUNDE; i++) { const r = rateMail(d, T + i); assert.ok(r.ok); d = r.neu; }
  assert.equal(rateMail(d, T + 10).ok, false);
  assert.equal(rateMail(d, T + 3600e3 + 10).ok, true);
  const tag = new Date(T).toISOString().slice(0, 10);
  assert.equal(tagOk({ tag, n: MAX_JE_TAG }, T).ok, false);
  assert.deepEqual(tagOk({ tag: "2000-01-01", n: 999 }, T).neu, { tag, n: 1 });
  assert.equal(kennung("m:a@b.de").length, 32);
  assert.notEqual(kennung("m:a@b.de"), kennung("m:a@b.com"));
});
test("Eigener Link: App statt firebaseapp.com, nur mode + oobCode", () => {
  const fb = "https://reiseplan-849ef.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=AbC_123-xyzXYZ&apiKey=K&continueUrl=https%3A%2F%2Fx&lang=de";
  assert.equal(eigenerLink(fb, "https://ferdinand-cloud.github.io/Reiseplanung/"), "https://ferdinand-cloud.github.io/Reiseplanung/?mode=resetPassword&oobCode=AbC_123-xyzXYZ");
  assert.equal(eigenerLink(fb, "https://boese.example/"), "https://ferdinand-cloud.github.io/Reiseplanung/?mode=resetPassword&oobCode=AbC_123-xyzXYZ");
  assert.equal(eigenerLink(fb.replace("resetPassword", "verifyEmail"), "https://ferdinand-cloud.github.io/Reiseplanung/?chat=1"), "https://ferdinand-cloud.github.io/Reiseplanung/?mode=verifyEmail&oobCode=AbC_123-xyzXYZ");
  assert.equal(eigenerLink(fb.replace("resetPassword", "recoverEmail"), ""), fb.replace("resetPassword", "recoverEmail"));
  assert.equal(eigenerLink(fb.replace("AbC_123-xyzXYZ", "a\"<b"), ""), fb.replace("AbC_123-xyzXYZ", "a\"<b"));
});
test("Spam-Merkmale (Outlook 10.12.2026): keine unsichtbaren Füllzeichen, sichtbare Adresse ist kein Link (sonst zeigt der Text eine andere Adresse als der umgeschriebene Link)", () => {
  const r = mail("passwort", "https://ferdinand-cloud.github.io/Reiseplanung/?mode=resetPassword&oobCode=AbC_123-xyzXYZ", "Max");
  assert.ok(!/&#847;|&zwnj;/.test(r.html), "Füllzeichen im Vorschautext");
  const a = r.html.match(/<a\b[^>]*>[\s\S]*?<\/a>/g) || [];
  assert.equal(a.length, 1, "genau ein Link (der Knopf)");
  assert.ok(!/https?:\/\//.test(a[0].replace(/href="[^"]*"/, "")), "Linktext enthält eine Adresse");
  assert.ok(r.html.includes("ferdinand-cloud.github.io/Reiseplanung/?mode=resetPassword"), "Adresse zum Kopieren fehlt");
});
