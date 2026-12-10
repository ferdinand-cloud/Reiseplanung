/* E-Mails von Yovamo (Bestätigen, Passwort) – reine Logik ohne Firebase, damit sie sich testen lässt.
   Gestaltung: Entwurf A „Ruhiges Glas“ (Ferdinand 09.12.2026, Projektdateien e-mails/vorschlag-A.png).
   Echtes E-Mail-HTML: Tabellen, Inline-Styles, max. 560 px, Dunkelmodus per prefers-color-scheme, ohne SVG/JS/Web-Fonts.
   Versand über Brevo (functions/index.js), Absender noreply@yovamo.com. */
import { createHash } from "node:crypto";

export const ABSENDER = { name: "Yovamo", email: "noreply@yovamo.com" };
export const MAX_JE_STUNDE = 3;     // je Konto bzw. je Adresse höchstens so viele Mails pro Stunde
export const MAX_JE_TAG = 250;      // alle Mails zusammen je Tag (Brevo kostenlos: 300)
// Rückkehr nach dem Bestätigen nur in die echte App (sonst ohne Rücksprung-Adresse)
export const ZIELE = ["https://ferdinand-cloud.github.io/Reiseplanung/", "https://yovamo.com/", "https://www.yovamo.com/"];
const FONT = `-apple-system, 'Inter', 'Segoe UI', Roboto, Helvetica, Arial, sans-serif`;
const LOGO = "https://ferdinand-cloud.github.io/Reiseplanung/icons/icon-192.png";

/** HTML-sicher (Name kommt aus dem Profil, Link von Firebase) */
export function esc(s) {
  return String(s == null ? "" : s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}
/** E-Mail-Adresse prüfen und vereinheitlichen; ungültig → "" */
export function adresse(a) {
  const s = String(a == null ? "" : a).trim().toLowerCase();
  return s.length <= 254 && /^[^\s@<>",;]+@[^\s@<>",;]+\.[a-z0-9-]{2,}$/.test(s) ? s : "";
}
/** Schlüssel für die Ratenbremse ohne die Adresse selbst zu speichern */
export function kennung(s) { return createHash("sha256").update(String(s)).digest("hex").slice(0, 32); }
/** Anzeigename fürs Hallo: nur Buchstaben/Ziffern/._- und Leerzeichen, höchstens 30 Zeichen (gegen Missbrauch als Werbetext) */
export function anrede(n) {
  const s = String(n == null ? "" : n).replace(/[^\p{L}\p{N}._\- ]/gu, "").replace(/\s+/g, " ").trim().slice(0, 30);
  return s;
}
/** Rücksprung-Adresse nur, wenn sie zur App gehört */
export function ziel(u) {
  const s = String(u || "");
  return ZIELE.some((z) => s === z || s.startsWith(z)) && s.length < 300 ? s : "";
}
/** Eigener Link (Ferdinand 10.12.2026): statt der Firebase-Seite auf firebaseapp.com öffnet die App selbst
 *  (?mode=…&oobCode=…, Seite im Mail-Design, ein Passwortfeld). Nur mode + oobCode werden übernommen
 *  (kein apiKey/continueUrl); Ziel ist die App-Adresse ohne Suchteil. Fehlt etwas, bleibt der Firebase-Link. */
export function eigenerLink(link, z) {
  let u;
  try { u = new URL(String(link)); } catch (e) { return String(link); }
  const mode = u.searchParams.get("mode"), code = u.searchParams.get("oobCode");
  if (!/^(resetPassword|verifyEmail)$/.test(mode || "") || !/^[A-Za-z0-9_-]{10,400}$/.test(code || "")) return String(link);
  const basis = (ziel(z) || ZIELE[0]).replace(/[?#].*$/, "");
  return basis + "?mode=" + mode + "&oobCode=" + code;
}
/** Ratenbremse: d = {t: [Zeitstempel]} → {ok, neu} */
export function rateMail(d, jetzt = Date.now(), max = MAX_JE_STUNDE) {
  const t = (d && Array.isArray(d.t) ? d.t : []).filter((x) => typeof x === "number" && jetzt - x < 3600e3);
  if (t.length >= max) return { ok: false, neu: { t } };
  return { ok: true, neu: { t: [...t, jetzt] } };
}
/** Tagesdeckel: d = {tag:"2026-12-09", n} */
export function tagOk(d, jetzt = Date.now(), max = MAX_JE_TAG) {
  const tag = new Date(jetzt).toISOString().slice(0, 10);
  const n = d && d.tag === tag && typeof d.n === "number" ? d.n : 0;
  return n >= max ? { ok: false, neu: { tag, n } } : { ok: true, neu: { tag, n: n + 1 } };
}

function rahmen(m) {
  const absaetze = m.absaetze.map((t, i) =>
    `                <tr>
                  <td class="jv-text" style="padding:0 0 ${i === m.absaetze.length - 1 ? 26 : 12}px 0;font-family:${FONT};font-size:15.5px;line-height:24px;font-weight:400;color:#1C1C1E;text-align:left;">${t}</td>
                </tr>`).join('\n');
  return `<!DOCTYPE html>
<html lang="de" xmlns="http://www.w3.org/1999/xhtml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="format-detection" content="telephone=no, date=no, address=no, email=no">
<meta name="color-scheme" content="light dark">
<meta name="supported-color-schemes" content="light dark">
<title>${m.betreff}</title>
<!--[if mso]>
<xml><o:OfficeDocumentSettings><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml>
<style>table, td, a { font-family: 'Segoe UI', Arial, sans-serif !important; }</style>
<![endif]-->
<style>
  :root { color-scheme: light dark; supported-color-schemes: light dark; }
  body { margin:0; padding:0; -webkit-text-size-adjust:100%; -ms-text-size-adjust:100%; }
  table { border-collapse:separate; border-spacing:0; mso-table-lspace:0; mso-table-rspace:0; }
  img { border:0; outline:none; text-decoration:none; -ms-interpolation-mode:bicubic; }
  a { text-decoration:none; }
  @media only screen and (max-width:480px) {
    .jv-aussen { padding:20px 12px 28px 12px !important; }
    .jv-insel { padding:28px 22px 24px 22px !important; }
  }
  @media (prefers-color-scheme: dark) {
    body, .jv-seite { background:#1C1C1E !important; background-color:#1C1C1E !important; }
    .jv-insel { background:#2C2C2E !important; background-color:#2C2C2E !important; background-image:none !important; border-color:#3A3A3C !important; box-shadow:none !important; }
    .jv-titel, .jv-text { color:#F2F2F7 !important; }
    .jv-leise, .jv-leise a, .jv-fuss { color:#9A9CA5 !important; }
    .jv-linie { border-top-color:#3A3A3C !important; }
    .jv-feld { background:#1C1C1E !important; background-color:#1C1C1E !important; border-color:#3A3A3C !important; }
    .jv-link { color:#D6D6DC !important; }
    .jv-knopf { background:#8BA9DD !important; background-color:#8BA9DD !important; }
    .jv-knopf a { color:#10203A !important; }
  }
</style>
</head>
<body class="jv-seite" style="margin:0;padding:0;background-color:#F2F2F7;">
<div style="display:none;max-height:0;max-width:0;overflow:hidden;opacity:0;font-size:1px;line-height:1px;color:#F2F2F7;mso-hide:all;">${m.vorschau}${'&#847;&zwnj;&nbsp;'.repeat(60)}</div>
<table role="presentation" class="jv-seite" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#F2F2F7" style="width:100%;background-color:#F2F2F7;">
  <tr>
    <td class="jv-aussen" align="center" style="padding:32px 16px 40px 16px;">
      <!--[if mso]><table role="presentation" width="560" cellpadding="0" cellspacing="0" border="0" align="center"><tr><td><![endif]-->
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:560px;">
        <tr>
          <td class="jv-insel" bgcolor="#FFFFFF" style="padding:36px 36px 30px 36px;background-color:#FFFFFF;background-image:linear-gradient(180deg,#FFFFFF 0%,#FBFBFD 100%);border:1px solid #E6E6EB;border-radius:24px;box-shadow:0 10px 30px rgba(28,28,30,0.06);">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding:0 0 18px 0;">
                    <img src="${LOGO}" width="52" height="52" alt="Yovamo" style="display:block;width:52px;height:52px;border-radius:13px;font-family:${FONT};font-size:15px;font-weight:600;color:#1C1C1E;">
                  </td>
                </tr>
                <tr>
                  <td class="jv-titel" align="center" style="padding:0 0 22px 0;font-family:${FONT};font-size:22px;line-height:28px;font-weight:600;letter-spacing:-0.2px;color:#1C1C1E;text-align:center;">${m.titel}</td>
                </tr>
${absaetze}
                <tr>
                  <td style="padding:0 0 26px 0;">
                    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%;">
                      <tr>
                        <td class="jv-knopf" align="center" bgcolor="#4F74B3" style="background-color:#4F74B3;border-radius:14px;">
                          <a href="${m.href}" target="_blank" style="display:block;padding:15px 20px;font-family:${FONT};font-size:16px;line-height:22px;font-weight:600;color:#FFFFFF;text-decoration:none;border-radius:14px;">${m.knopf}</a>
                        </td>
                      </tr>
                    </table>
                  </td>
                </tr>
                <tr>
                  <td class="jv-linie" style="padding:0;border-top:1px solid #E3E3E8;font-size:0;line-height:0;height:1px;">&nbsp;</td>
                </tr>
                <tr>
                  <td class="jv-leise" style="padding:20px 0 8px 0;font-family:${FONT};font-size:13.5px;line-height:20px;font-weight:400;color:#7E8088;text-align:left;">Der Knopf funktioniert nicht? Dann kopiere diesen Link in deinen Browser:</td>
                </tr>
                <tr>
                  <td class="jv-feld" bgcolor="#F6F6F9" style="padding:11px 14px;background-color:#F6F6F9;border:1px solid #ECECF0;border-radius:12px;font-family:${FONT};font-size:13px;line-height:19px;word-break:break-all;overflow-wrap:anywhere;text-align:left;">
                    <a class="jv-link" href="${m.href}" target="_blank" style="color:#4A4B52;text-decoration:none;word-break:break-all;">${m.linkText}</a>
                  </td>
                </tr>
                <tr>
                  <td class="jv-leise" style="padding:18px 0 0 0;font-family:${FONT};font-size:13.5px;line-height:20px;font-weight:400;color:#7E8088;text-align:left;">${m.hinweis}</td>
                </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td class="jv-fuss" align="center" style="padding:22px 20px 0 20px;font-family:${FONT};font-size:12.5px;line-height:19px;font-weight:400;color:#7E8088;text-align:center;">
            Yovamo<br>Diese E-Mail wurde automatisch verschickt. Antworten werden nicht gelesen.
          </td>
        </tr>
      </table>
      <!--[if mso]></td></tr></table><![endif]-->
    </td>
  </tr>
</table>
</body>
</html>
`;
}


const TEXTE = {
  bestaetigen: {
    betreff: "Bestätige deine E-Mail-Adresse für Yovamo",
    vorschau: "Ein Schritt noch, dann kannst du deine erste Reise planen.",
    titel: "Willkommen bei Yovamo",
    absaetze: (name) => [
      name ? "Hallo " + esc(name) + "," : "Hallo,",
      "schön, dass du bei Yovamo bist. Bestätige bitte kurz deine E-Mail-Adresse, damit dein Konto sicher zu dir gehört.",
      "Danach kannst du Reisen planen, Tagespläne anlegen und Tipps und Momente mit deinen Freunden teilen."
    ],
    knopf: "E-Mail-Adresse bestätigen",
    hinweis: "Nicht von dir angefordert? Dann ignoriere diese E-Mail."
  },
  passwort: {
    betreff: "Neues Passwort für Yovamo festlegen",
    vorschau: "Über den Link in dieser E-Mail legst du ein neues Passwort fest.",
    titel: "Passwort zurücksetzen",
    absaetze: (name) => [
      name ? "Hallo " + esc(name) + "," : "Hallo,",
      "du möchtest ein neues Passwort für dein Yovamo-Konto festlegen. Über den Knopf geht das in einem Schritt. Bis dahin bleibt dein bisheriges Passwort gültig."
    ],
    knopf: "Neues Passwort festlegen",
    hinweis: "Nicht von dir angefordert? Dann ignoriere diese E-Mail. Dein Passwort bleibt unverändert."
  }
};
export const ARTEN = Object.keys(TEXTE);

/** Fertige Mail: {betreff, html, text} für art = "bestaetigen" | "passwort" */
export function mail(art, link, name = "") {
  const t = TEXTE[art];
  if (!t) throw new Error("unbekannte Mail-Art " + art);
  if (!/^https:\/\//.test(String(link))) throw new Error("Link fehlt");
  const n = anrede(name);
  const html = rahmen({ betreff: esc(t.betreff), vorschau: esc(t.vorschau), titel: esc(t.titel), absaetze: t.absaetze(n), knopf: esc(t.knopf), hinweis: esc(t.hinweis), href: esc(link), linkText: esc(link) });
  const text = [t.titel, "", t.absaetze(n).map((s) => s.replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'")).join("\n\n"), "", t.knopf + ":", link, "", t.hinweis, "", "Yovamo – diese E-Mail wurde automatisch verschickt. Antworten werden nicht gelesen."].join("\n");
  return { betreff: t.betreff, html, text };
}
