/* Reine Logik für Mitteilungen an Beobachter einer Reise (ohne Firebase, damit sie sich ohne Server testen lässt).
   Entscheidung Ferdinand 10.12.2026 (F4, Projektdatei beobachter-start/bericht.md): Beobachter bekommen
   - „Hannah ist losgereist“ am ersten Reisetag (ab 9 Uhr Ortszeit der Reisenden),
   - eine Tageszusammenfassung abends (ab 20 Uhr Ortszeit), nur wenn es an dem Tag Neues gab, höchstens eine je Tag und Reise,
   - „Hannah ist wieder zurück“ am Tag nach der Reise (ab 18 Uhr),
   - eine Mitteilung bei Antworten auf eigene Kommentare (antwort()).
   Keine Einzelmeldung je Foto (nervt Gelegenheitsnutzer).
   Grundlage ist nur der ÖFFENTLICHE Teil der Reise (trips/{id}.json = pubOf in der App): Private Orte/Fotos und bei
   „Nur Erlebtes“ kommende Stopps sind dort schon entfernt.
   Ortszeit: t.tzo (Minuten zur Weltzeit, schreibt das Gerät eines Mitreisenden während der Reise), sonst aus dem Längengrad. */

export const BEGINN_AB = 9;      // Uhr Ortszeit
export const ABEND_AB = 20;      // Tageszusammenfassung frühestens
export const ABEND_BIS = 23;     // … und spätestens (danach nicht mehr für diesen Tag)
export const ZURUECK_AB = 18;    // Tag nach der Reise
export const ERINNERN_AB = 19;   // Erinnerung an den Reisenden (bis ABEND_AB, also vor der Tageszusammenfassung)
export const MAX_EMPF = 50;
export const SUCH_TAGE = 45;     // nur Reisen prüfen, die in den letzten 45 Tagen gespeichert wurden

const KEY = /^\d{4}-\d{2}-\d{2}$/;
function kurz(s, n) { s = String(s || "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; }
export function tagPlus(key, n) { const d = new Date(key + "T00:00:00Z"); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); }
function tageZwischen(a, b) { return Math.round((Date.parse(b + "T00:00:00Z") - Date.parse(a + "T00:00:00Z")) / 864e5); }

/** Ziel, in dem der Tag liegt (orte[].from/to), sonst das erste Ziel */
export function zielAm(t, key) {
  const zs = (Array.isArray(t && t.orte) ? t.orte : []).filter((o) => o && o.n);
  return zs.find((o) => o.from && o.to && o.from <= key && key <= o.to) || zs[0] || null;
}
/** Versatz der Ortszeit zur Weltzeit in Minuten */
export function versatz(t, jetzt = Date.now()) {
  if (t && typeof t.tzo === "number" && Math.abs(t.tzo) <= 14 * 60) return t.tzo;
  const z = zielAm(t || {}, new Date(jetzt).toISOString().slice(0, 10));
  return z && typeof z.lo === "number" && isFinite(z.lo) ? Math.round(z.lo / 15) * 60 : 60;
}
/** Datum und Stunde dort */
export function lokal(jetzt, vMin) { const d = new Date(jetzt + vMin * 60000); return { key: d.toISOString().slice(0, 10), h: d.getUTCHours() }; }
export function laeuft(t, key) { return !!(t && KEY.test(t.start || "") && KEY.test(t.end || "") && t.start <= key && key <= t.end); }

// Zeitpunkt aus einer Kennung (App: Präfix + Date.now() zur Basis 36 + 4 Zeichen)
export function idZeit(id, pre) { if (typeof id !== "string" || id.indexOf(pre) !== 0) return 0; const n = parseInt(id.slice(pre.length, -4), 36); return n > 1.6e12 ? n : 0; }

/** Was gab es an diesem Tag (Ortszeit) Neues? Nur Sichtbares aus dem öffentlichen Teil. */
export function bilanz(t, key, vMin) {
  const A = (t && t.akt) || {}, P = (t && t.places) || {}, amTag = (at) => at > 0 && lokal(at, vMin).key === key;
  let fotos = 0;
  Object.keys((t && t.photos) || {}).forEach((pid) => { if (!P[pid]) return; (t.photos[pid] || []).forEach((x) => { const e = A["ph_" + x]; if (amTag((e && e.at) || idZeit(x, "ph"))) fotos++; }); });
  const orte = [];
  Object.keys(A).forEach((k) => { const e = A[k]; if (e && e.t === "vs" && P[e.p] && P[e.p].n && amTag(e.at) && orte.indexOf(P[e.p].n) < 0) orte.push(P[e.p].n); });
  const J = ((t && t.journal) || {})[key];
  const tagebuch = !!(J && typeof J.text === "string" && J.text.trim());
  return { fotos, orte, tagebuch, leer: !fotos && !orte.length && !tagebuch };
}

function zahl(n, ein, mehr) { return n + " " + (n === 1 ? ein : mehr); }

/** Welche Mitteilungen sind jetzt fällig? stand = srv/obs_{reise} = {beg, tag, ret} (schon geschickt) */
export function faellig(t, jetzt, stand, wer) {
  const out = [];
  if (!t || !KEY.test(t.start || "") || !KEY.test(t.end || "")) return out;
  const v = versatz(t, jetzt), L = lokal(jetzt, v), st = stand || {}, w = kurz(wer || "Jemand", 40), name = kurz(t.name || "Reise", 50);
  const nT = tageZwischen(t.start, t.end) + 1, sum = !(t.obsV && t.obsV.sum === false);
  if (L.key === t.start && L.h >= BEGINN_AB && st.beg !== t.start) {
    const z = zielAm(t, L.key);
    out.push({ art: "beg", key: t.start, title: w + " ist losgereist", body: name + " · " + zahl(nT, "Tag", "Tage") + (z && z.n && name.indexOf(z.n) < 0 ? " · " + kurz(z.n, 40) : "") });
  }
  if (sum && laeuft(t, L.key) && L.h >= ABEND_AB && L.h < ABEND_BIS && st.tag !== L.key) {
    const b = bilanz(t, L.key, v);
    if (!b.leer) {
      const z = zielAm(t, L.key), n = tageZwischen(t.start, L.key) + 1, teile = [];
      if (b.fotos) teile.push(zahl(b.fotos, "Foto", "Fotos"));
      if (b.orte.length) teile.push(kurz(b.orte.slice(0, 3).join(", "), 90) + (b.orte.length > 3 ? " +" + (b.orte.length - 3) : ""));
      if (b.tagebuch) teile.push("Tagebuch");
      out.push({ art: "tag", key: L.key, title: kurz(w + " · Tag " + n + (z && z.n ? " in " + z.n : ""), 80), body: teile.join(" · ") });
    }
  }
  if (L.key === tagPlus(t.end, 1) && L.h >= ZURUECK_AB && st.ret !== t.end) {
    let fotos = 0; Object.keys(t.photos || {}).forEach((pid) => { if ((t.places || {})[pid]) fotos += (t.photos[pid] || []).length; });
    out.push({ art: "ret", key: t.end, title: w + " ist wieder zurück", body: name + " · " + zahl(nT, "Tag", "Tage") + (fotos ? " · " + zahl(fotos, "Foto", "Fotos") : "") + " – Rückblick ansehen" });
  }
  return out;
}

/** Abend-Erinnerung an die Reisenden (Ferdinand 16.12.2026, F5 im Thread „Reise mitverfolgen für Beobachter ausbauen“):
    Läuft die Reise, hat sie Beobachter und gibt es heute (Ortszeit) noch nichts, was Beobachter sehen (bilanz leer), kommt um 19 Uhr
    Ortszeit eine Mitteilung an Besitzer und Mitreisende: Fotos von heute hinzufügen oder einen Satz ins Tagebuch. Höchstens eine je Tag
    und Reise (stand.erin), aus mit t.obsV.erin = false (Reise-Einstellungen › Was Beobachter sehen › Abends erinnern). */
export function erinnerung(t, jetzt, stand, nBeob) {
  if (!t || !nBeob || (t.obsV && t.obsV.erin === false)) return null;
  const v = versatz(t, jetzt), L = lokal(jetzt, v), st = stand || {};
  if (!laeuft(t, L.key) || L.h < ERINNERN_AB || L.h >= ABEND_AB || st.erin === L.key) return null;
  if (!bilanz(t, L.key, v).leer) return null;
  const z = zielAm(t, L.key), n = tageZwischen(t.start, L.key) + 1;
  return {
    art: "erin", key: L.key,
    title: kurz("Tag " + n + (z && z.n ? " in " + z.n : "") + " – noch nichts geteilt", 80),
    body: (nBeob === 1 ? "1 Person verfolgt" : nBeob + " Personen verfolgen") + " deine Reise. Füge Fotos von heute hinzu oder schreib einen Satz ins Tagebuch.",
  };
}
/** Empfänger der Erinnerung: Mitglieder, die keine Beobachter sind (Besitzer und Mitreisende), gedeckelt */
export function reisende(doc) {
  const v = Array.isArray(doc && doc.viewers) ? doc.viewers : [], m = Array.isArray(doc && doc.members) ? doc.members : [];
  return [...new Set(m)].filter((u) => typeof u === "string" && u && !v.includes(u)).slice(0, 20);
}

/** Empfänger: Beobachter der Reise (Feld viewers im Reise-Dokument), gedeckelt */
export function beobachter(doc) {
  const v = Array.isArray(doc && doc.viewers) ? doc.viewers : [], m = Array.isArray(doc && doc.members) ? doc.members : [];
  return [...new Set(v)].filter((u) => typeof u === "string" && u && m.includes(u)).slice(0, MAX_EMPF);
}
/** Reise-Mitteilungen aus? push/{uid}.off.reise */
export function reiseAus(pref) { return !!(pref && pref.off && pref.off.reise); }

/** Antwort auf einen Kommentar → Mitteilung an die Person, deren Kommentar beantwortet wurde.
    c = trips/{id}/comments/{cid}; doc = Reise-Dokument (members). Gibt null zurück, wenn nicht meldenswert. */
export function antwort(c, doc, jetzt = Date.now()) {
  if (!c || typeof c !== "object" || typeof c.by !== "string" || !c.by) return null;
  const an = c.replyToUid;
  if (typeof an !== "string" || !an || an === c.by || !c.replyTo) return null;
  if (typeof c.pid === "string" && /^l[kc]:/.test(c.pid)) return null; // Herzen sind keine Antworten
  if (typeof c.at !== "number" || jetzt - c.at > 10 * 60000) return null;
  const m = Array.isArray(doc && doc.members) ? doc.members : [];
  if (!m.includes(an) || !m.includes(c.by)) return null;
  return { an, text: kurz(c.text, 140) };
}

/** Declarative Web Push wie beim Chat (push-logik.js nachricht), Ziel = Reise in der App (?reise=ID) */
export const MAX_NUTZLAST = 3000;
export function reiseNachricht(o, basis) {
  const ziel = basis + "?reise=" + encodeURIComponent(o.tid) + (o.pid ? "&ort=" + encodeURIComponent(o.pid) : "");
  const m = {
    web_push: 8030,
    mutable: true,
    notification: {
      title: o.title || "Yovamo",
      body: o.body || "",
      lang: "de",
      dir: "auto",
      navigate: ziel,
      tag: "reise-" + o.tid + "-" + (o.art || "x") + "-" + Date.now().toString(36),
      silent: false,
      mutable: true,
      data: { go: ziel, art: o.art || "" },
    },
  };
  let j = JSON.stringify(m);
  if (Buffer.byteLength(j) > MAX_NUTZLAST) { m.notification.body = String(m.notification.body).slice(0, 100); j = JSON.stringify(m); }
  return j;
}

/** (19) Personen auf Fotos markieren: tagIn/{an}/items/{id} angelegt → Mitteilung an die markierte Person.
    Gibt null zurück, wenn nicht meldenswert (sich selbst markiert, kaputter Eintrag). Ziel in der App: ?mitmir=1 (Profil › Mit mir). */
export function markiert(c, an) {
  if (!c || typeof c !== "object" || typeof c.by !== "string" || !c.by || typeof an !== "string" || !an || an === c.by) return null;
  if (c.k !== "p" && c.k !== "s") return null;
  const wo = typeof c.pl === "string" ? kurz(c.pl, 80) : "";
  return { an, story: c.k === "s", text: (c.k === "s" ? "in einer Story" : "auf einem Foto") + (wo ? " · " + wo : "") };
}
export function markiertNachricht(o, basis) {
  // mit Kennung des tagIn-Eintrags: Tipp öffnet genau dieses Foto/diese Story (18.12.2026), sonst Profil › Mit mir
  const ziel = basis + (o && /^[A-Za-z0-9_-]{1,120}$/.test(String(o.id || "")) ? "?markiert=" + encodeURIComponent(o.id) : "?mitmir=1");
  const m = {
    web_push: 8030,
    mutable: true,
    notification: {
      title: o.title || "Yovamo", body: o.body || "", lang: "de", dir: "auto", navigate: ziel,
      tag: "markiert-" + Date.now().toString(36), silent: false, mutable: true, data: { go: ziel, art: "tag" },
    },
  };
  let j = JSON.stringify(m);
  if (Buffer.byteLength(j) > MAX_NUTZLAST) { m.notification.body = String(m.notification.body).slice(0, 100); j = JSON.stringify(m); }
  return j;
}

/** Freundschaften (Ferdinand 10.12.2026: „keine Push-Benachrichtigung bei Freundschaftsanfrage“): follows/{von}_{an} geschrieben.
    Neu mit st "req" → Anfrage an „an“ (Absender „von“). st "req" → "ok" im Dokument der fragenden Person (setzt die annehmende Person)
    → „angenommen“ an die fragende Person. Alles andere (Folgen ohne Anfrage, Löschen, Zeit/E-Mail ändern) → null. Ziel: ?freunde=1. */
export function freund(vor, nach) {
  if (!nach || typeof nach !== "object" || typeof nach.from !== "string" || typeof nach.to !== "string" || !nach.from || !nach.to || nach.from === nach.to) return null;
  if (nach.st === "req" && (!vor || vor.st !== "req")) return { an: nach.to, von: nach.from, art: "req" };
  if (vor && vor.st === "req" && nach.st === "ok") return { an: nach.from, von: nach.to, art: "ok" };
  return null;
}
export function freundNachricht(o, basis) {
  const ziel = basis + "?freunde=1";
  return JSON.stringify({
    web_push: 8030,
    mutable: true,
    notification: {
      title: o.title || "Yovamo", body: o.body || "", lang: "de", dir: "auto", navigate: ziel,
      tag: "freund-" + Date.now().toString(36), silent: false, mutable: true, data: { go: ziel, art: "friend" },
    },
  });
}
