/* Reine Logik für Push bei Kommentaren, Gefällt mir, Reisen sowie Reiseplänen und Tipps (ohne Firebase, testbar).
   Ferdinand 11.12.2026: „Alle vier ergänzen“ – bisher kamen diese Mitteilungen nur in der offenen App (onSnapshot),
   jetzt schickt der Server sie auch als Push. Abschaltbar je Art in push/{uid}.off: cmt · like · trip · plan (Regeln Stand 21).
   Empfänger kommen nur aus Daten, die die Regeln schützen (Mitgliederliste der Reise, Foto-Urheber, Pfad des Dokuments),
   nie aus frei beschreibbaren Feldern der auslösenden Person. */

export const MAX_EMPF = 50;
export const FRISCH_MS = 10 * 60000; // ältere Ereignisse (Wiederholung, Rückstau) nie melden
function kurz(s, n) { s = String(s || "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; }
const ID = /^[A-Za-z0-9_-]{1,80}$/;
const arr = (x) => (Array.isArray(x) ? x.filter((u) => typeof u === "string" && u) : []);

/** Art-Schalter aus push/{uid}: true = Push dieser Art aus. Antworten liefen bis 11.12. unter off.reise – nun unter off.cmt. */
export function artAus(pref, art) { return !!(pref && pref.off && pref.off[art]); }

/** Kommentar oder Herz (trips/{tid}/comments|pcomments/{cid}) → Liste {an, art: "cmt"|"like", k} je Person (höchstens eine je Person).
    k: men = erwähnt · re = Antwort · phc = Kommentar zu deinem Foto · cm = Kommentar in deiner Reise · lk = Herz an deinem Foto · lc = Herz an deinem Kommentar.
    doc = Reise (members, viewers), foto = Foto-Dokument bei ph:/lk: (by), priv = pcomments (nur Mitreisende, keine Beobachter). */
export function kommentarEmpf(c, doc, foto, priv, jetzt = Date.now()) {
  if (!c || typeof c !== "object" || typeof c.by !== "string" || !c.by) return [];
  if (typeof c.at !== "number" || jetzt - c.at > FRISCH_MS || c.at - jetzt > FRISCH_MS) return [];
  const m = arr(doc && doc.members), v = arr(doc && doc.viewers);
  if (!m.includes(c.by)) return [];
  const mates = m.filter((u) => !v.includes(u)), darf = priv ? mates : m;
  const pid = typeof c.pid === "string" ? c.pid : "";
  const out = new Map();
  const add = (u, art, k) => { if (typeof u === "string" && u && u !== c.by && darf.includes(u) && !out.has(u) && out.size < MAX_EMPF) out.set(u, { an: u, art, k }); };
  const fotoBy = foto && typeof foto.by === "string" ? foto.by : "";
  if (/^lc:/.test(pid)) { add(c.cby, "like", "lc"); return [...out.values()]; }
  if (/^lk:/.test(pid)) { add(fotoBy, "like", "lk"); return [...out.values()]; }
  arr(c.mentions).forEach((u) => add(u, "cmt", "men"));
  if (c.replyTo) add(c.replyToUid, "cmt", "re");
  if (/^ph:/.test(pid)) add(fotoBy, "cmt", "phc");
  mates.forEach((u) => add(u, "cmt", "cm"));
  return [...out.values()];
}
/** Text der Kommentar-Mitteilung; text = Kommentar (nur bei pv "text"), wo = Ortsname oder "" */
export function kommentarText(k, wer, reise, wo, text, mitText) {
  wer = kurz(wer || "Jemand", 40); reise = kurz(reise || "deiner Reise", 60);
  const T = {
    men: [wer + " hat dich erwähnt", "In „" + reise + "“"],
    re: [wer + " hat geantwortet", "Auf deinen Kommentar in „" + reise + "“"],
    phc: [wer + " hat dein Foto kommentiert", "In „" + reise + "“"],
    cm: [wer + " hat " + (wo ? "„" + kurz(wo, 50) + "“" : "etwas") + " kommentiert", "In „" + reise + "“"],
    lk: [wer + " gefällt dein Foto", "In „" + reise + "“"],
    lc: [wer + " gefällt dein Kommentar", "In „" + reise + "“"],
  }[k] || [wer, reise];
  const t = kurz(text, 140);
  return { title: T[0], body: mitText && t && k !== "lk" && k !== "lc" ? t : T[1] };
}

/** Reise-Dokument geändert (trips/{tid}): neue Mitreisende/Beobachter → Besitzer; neue Einladungen (E-Mails) → eingeladene Person.
    Gibt {beitritt:[{an, wer, beob}], einladung:[{mail, beob}]} zurück. */
export function reiseAenderung(vor, nach) {
  const leer = { beitritt: [], einladung: [] };
  if (!nach || typeof nach !== "object" || nach.deleted || typeof nach.owner !== "string" || !nach.owner) return leer;
  const m0 = arr(vor && vor.members), m1 = arr(nach.members), v1 = arr(nach.viewers);
  const beitritt = vor ? m1.filter((u) => !m0.includes(u) && u !== nach.owner).slice(0, 10).map((u) => ({ an: nach.owner, wer: u, beob: v1.includes(u) })) : [];
  const i0 = arr(vor && vor.invites), i1 = arr(nach.invites), vi = arr(nach.viewInvites);
  const einladung = i1.filter((e) => !i0.includes(e) && /^[^@\s]{1,64}@[^@\s]{1,190}$/.test(e)).slice(0, 10).map((e) => ({ mail: e.toLowerCase(), beob: vi.includes(e) }));
  return { beitritt, einladung };
}
export function reiseText(art, wer, reise, beob) {
  wer = kurz(wer || "Jemand", 40); reise = kurz(reise || "Reise", 60);
  if (art === "join") return { title: wer + " ist „" + reise + "“ beigetreten", body: beob ? "Als Beobachter" : "Als Mitreisende(r)" };
  if (art === "inv") return { title: wer + " lädt dich ein", body: (beob ? "Als Beobachter: „" : "Zur Reise „") + reise + "“" };
  if (art === "vreq") return { title: wer + " möchte mitverfolgen", body: "„" + reise + "“ als Beobachter" };
  return { title: wer, body: reise };
}
/** Beobachter-Anfrage vreqs/{tripId}_{uid}: Empfänger ist der Besitzer laut Reise-Dokument (nicht laut Anfrage) */
export function beobAnfrage(r, id, trip) {
  if (!r || typeof r !== "object" || typeof r.from !== "string" || !r.from || typeof r.trip !== "string" || id !== r.trip + "_" + r.from) return null;
  if (!trip || trip.deleted || typeof trip.owner !== "string" || !trip.owner || trip.owner === r.from) return null;
  if (typeof r.at === "number" && Date.now() - r.at > FRISCH_MS) return null;
  return { an: trip.owner, von: r.from, reise: typeof trip.name === "string" ? trip.name : "" };
}

/** Reise angekündigt (planIn/{an}/items/{id}) → an; Tipp bekommen (planTips/{an}/items/{id}) → an */
export function ankuendigung(v, an, jetzt = Date.now()) {
  if (!v || typeof v !== "object" || typeof v.by !== "string" || !v.by || v.by === an || v.nt === false) return null;
  if (typeof v.at !== "number" || jetzt - v.at > FRISCH_MS) return null;
  if (typeof v.until === "string" && v.until && v.until < new Date(jetzt).toISOString().slice(0, 10)) return null;
  return { an, von: v.by, titel: (wer) => kurz(wer || "Jemand", 40) + " fährt nach " + kurz(v.z || "…", 60), body: "Hast du Tipps?" };
}
export function tipp(v, an, jetzt = Date.now()) {
  if (!v || typeof v !== "object" || typeof v.from !== "string" || !v.from || v.from === an) return null;
  if (typeof v.at !== "number" || jetzt - v.at > FRISCH_MS) return null;
  const was = v.kind === "p" && v.n ? kurz(v.n, 60) : kurz(v.note, 120);
  return { an, von: v.from, titel: (wer) => kurz(wer || "Jemand", 40) + " hat dir einen Tipp geschickt", body: was || "Für deine Reise", zu: ID.test(String(v.pid || "")) ? ["tipp", v.pid] : null };
}

/** Declarative Web Push wie beim Chat; go = Ziel in der App (?reise=…&ort=… oder ?mitteilungen=1).
    Ferdinand 18.12.2026 „Tipp auf die Mitteilung öffnet den Inhalt“: o.zu = [Art, Kennung] öffnet direkt
    story (eigene Story) · markiert (Foto/Story mit dir, tagIn-Kennung) · ankuendigung (planIn-Kennung) · tipp (eigene Ankündigung)
    · anfrage (Reise mit Beobachter-Anfrage) · einladungen (1). Die App (08g-push.js ntZielUrl) wartet auf die Daten und fällt sonst auf die Mitteilungen zurück. */
export const MAX_NUTZLAST = 3000;
export const ZU_ARTEN = ["story", "markiert", "ankuendigung", "tipp", "anfrage", "einladungen"];
export function ziel(basis, o) {
  if (o && o.tid && ID.test(o.tid)) return basis + "?reise=" + encodeURIComponent(o.tid) + (o.pid && /^[A-Za-z0-9_:-]{1,80}$/.test(o.pid) ? "&ort=" + encodeURIComponent(o.pid) : "");
  const zu = o && Array.isArray(o.zu) ? o.zu : null;
  if (zu && ZU_ARTEN.includes(zu[0]) && ID.test(String(zu[1] || ""))) return basis + "?" + zu[0] + "=" + encodeURIComponent(zu[1]);
  return basis + "?mitteilungen=1";
}
export function artNachricht(o, basis) {
  const go = ziel(basis, o);
  const m = {
    web_push: 8030,
    mutable: true,
    notification: {
      title: o.title || "Yovamo", body: o.body || "", lang: "de", dir: "auto", navigate: go,
      tag: (o.art || "nt") + "-" + Date.now().toString(36) + Math.random().toString(36).slice(2, 5), silent: false, mutable: true, data: { go, art: o.art || "" },
    },
  };
  let j = JSON.stringify(m);
  if (Buffer.byteLength(j) > MAX_NUTZLAST) { m.notification.body = String(m.notification.body).slice(0, 100); j = JSON.stringify(m); }
  return j;
}

/** Herz an einer Story (stories/{besitzer}/items/{sid}/v/{vid}, Ferdinand 16.12.2026 „Push wie bei Foto-Likes“):
    nur wenn lk neu auf true wechselt (Ansehen allein schreibt v ohne lk), nie an sich selbst, nur frisch.
    Empfänger = Besitzer aus dem Pfad (nicht aus Feldern). → {an, von} oder null */
export function storyHerz(vorher, nachher, besitzer, vid, jetzt = Date.now()) {
  if (!nachher || nachher.lk !== true || (vorher && vorher.lk === true)) return null;
  if (!ID.test(String(besitzer || "")) || !ID.test(String(vid || "")) || besitzer === vid) return null;
  if (typeof nachher.at !== "number" || Math.abs(jetzt - nachher.at) > FRISCH_MS) return null;
  return { an: besitzer, von: vid };
}
export function storyHerzText(wer, mitText) {
  const w = kurz(wer || "Jemand", 40);
  return mitText ? { title: w + " gefällt deine Story", body: "Tippe, um deine Story zu sehen" } : { title: "Yovamo", body: "Neues Herz an deiner Story" };
}

