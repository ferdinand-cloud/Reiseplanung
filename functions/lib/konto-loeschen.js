/* Konto löschen auf dem Server (Ferdinand 13.12.2026: „Auf dem Server (Function)“, für iPhone-App und später Web-App).
   Gleiches Ergebnis wie acctWipe/acctDelete in src/teile/09-profil.js (Web-App seit v397):
   - Reisen: eigene Kommentare ohne E-Mail, eigener Standort weg; fremde Reise verlassen; eigene gemeinsame Reise geht an
     Mitreisende über (erst Admin, dann Mitreisende/r, sonst Beobachter/in); eigene Reise nur für mich wird als gelöscht markiert.
   - Einladungen an meine Adresse zurückgezogen, Freundschaften und Anfragen gelöscht, Entdecken-Beiträge als „Gelöschter Nutzer“.
   - Abos: aus den Abonnenten-Zahlen austragen, eigene Abo-Liste weg; Ankündigungen, Eingang, Tipps, Standort bei Freunden weg.
   - Push-Geräte und -Einstellungen weg. Zuletzt Benutzername frei, Profil = Platzhalter, Anmeldung löschen.
   Fremde Inhalte werden nie verändert: nur Einträge, die mir gehören oder mich betreffen.
   Der Server prüft vorher (index.js), dass die Anmeldung frisch ist (Passwort gerade eingegeben). */

export const DELN = "Gelöschter Nutzer";
/** So frisch muss die Anmeldung sein (App fragt vorher das Passwort ab) */
export const FRISCH_S = 5 * 60;

/** Darf gelöscht werden? auth = req.auth (uid, token.auth_time in Sekunden) */
export function pruefen(auth, jetztMs) {
  if (!auth || !auth.uid) return "unauthenticated";
  const t = Number(auth.token && auth.token.auth_time) || 0;
  if (!t || jetztMs / 1000 - t > FRISCH_S) return "failed-precondition";
  return "";
}

const liste = (x) => (Array.isArray(x) ? x.filter((u) => typeof u === "string") : []);

/** Was mit einer Reise geschieht, in der ich Mitglied bin (wie acctWipe). Liefert {art, felder} ohne FieldValue:
    art "verlassen" | "uebergeben" | "geloescht"; felder = neue Werte; memberEmails.{me} löscht der Aufrufer. */
export function reisePlan(v, me) {
  v = v || {};
  const admins = liste(v.admins), vw = liste(v.viewers);
  const mem = liste(v.members).filter((x) => x !== me);
  if (v.owner !== me) {
    const f = { members: mem, viewers: vw.filter((x) => x !== me) };
    if (admins.includes(me)) f.admins = admins.filter((x) => x !== me);
    return { art: "verlassen", felder: f };
  }
  if (!mem.length) return { art: "geloescht", felder: { json: "", deleted: true } };
  const next = mem.find((x) => !vw.includes(x) && admins.includes(x)) || mem.find((x) => !vw.includes(x)) || mem[0];
  const f = { owner: next, members: mem, viewers: vw.filter((x) => x !== me && x !== next) };
  if (admins.includes(next)) f.admins = admins.filter((x) => x !== next && x !== me);
  else if (admins.includes(me)) f.admins = admins.filter((x) => x !== me);
  return { art: "uebergeben", felder: f };
}

/** Freunde (beide Richtungen, bestätigt oder angefragt) aus follows-Dokumenten – für den Standort bei Freunden */
export function freundeAus(follows, me) {
  const s = new Set();
  for (const f of follows) {
    if (!f) continue;
    if (f.from === me && typeof f.to === "string") s.add(f.to);
    if (f.to === me && typeof f.from === "string") s.add(f.from);
  }
  s.delete(me);
  return [...s];
}

/** Räumt alles ab. db = Admin-Firestore, FV = FieldValue. Fehler einzelner Schritte brechen nicht ab, werden aber gezählt. */
export async function abraeumen(db, FV, me, mail, jetzt = Date.now()) {
  const fehler = [];
  const still = (p, was) => Promise.resolve(p).catch((e) => { fehler.push(was + ": " + ((e && e.message) || e)); });
  const jede = async (q, fn, was) => still(q.get().then((qs) => Promise.all(qs.docs.map((d) => still(fn(d), was)))), was);
  const zahl = { reisen: 0, uebergeben: 0, geloescht: 0, verlassen: 0 };

  // 1) Push-Geräte und -Einstellungen
  await jede(db.collection(`push/${me}/subs`), (d) => d.ref.delete(), "push");
  await jede(db.collection(`push/${me}/ios`), (d) => d.ref.delete(), "push");   // iPhone-Gerätekennungen (24.12.2026)
  await still(db.doc(`push/${me}`).delete(), "push");
  await still(db.doc(`pres/${me}`).delete(), "online");   // „zuletzt online“ (Ferdinand 25.12.2026)

  // 2) Freunde merken (für den Standort), bevor die Freundschaften gelöscht werden
  const fol = [];
  for (const k of ["from", "to"]) {
    await still(db.collection("follows").where(k, "==", me).get().then((qs) => qs.docs.forEach((d) => fol.push({ ref: d.ref, ...d.data() }))), "follows");
  }
  const freunde = freundeAus(fol, me);

  // 3) Reisen
  const reisen = await db.collection("trips").where("members", "array-contains", me).get().catch((e) => { fehler.push("reisen: " + e.message); return { docs: [] }; });
  for (const d of reisen.docs) {
    zahl.reisen++;
    const ref = d.ref;
    for (const c of ["comments", "pcomments"]) await jede(ref.collection(c).where("by", "==", me), (x) => x.ref.update({ email: FV.delete() }), "kommentare");
    await still(ref.collection("loc").doc(me).delete(), "standort");
    await still(db.runTransaction(async (tx) => {
      const s = await tx.get(ref);
      if (!s.exists) return;
      const p = reisePlan(s.data(), me);
      const up = { ...p.felder };
      up["memberEmails." + me] = FV.delete();
      if (p.art === "geloescht") up.updatedAt = jetzt;
      tx.update(ref, up);
      zahl[p.art]++;
      if (p.art === "geloescht") tx.delete(ref.collection("priv").doc("data"));
    }), "reise");
  }

  // 4) Einladungen an meine Adresse zurückziehen
  if (mail) {
    await jede(db.collection("trips").where("invites", "array-contains", mail),
      (d) => d.ref.update({ invites: FV.arrayRemove(mail), viewInvites: FV.arrayRemove(mail) }), "einladungen");
  }

  // 5) Freundschaften, Anfragen, Standort bei Freunden
  await Promise.all(fol.map((f) => still(f.ref.delete(), "follows")));
  for (const k of ["from", "to"]) await jede(db.collection("friendReqs").where(k, "==", me), (d) => d.ref.delete(), "anfragen");
  await Promise.all(freunde.map((u) => still(db.doc(`fl/${u}/von/${me}`).delete(), "standort")));
  await still(db.doc(`flcfg/${me}`).delete(), "standort");

  // 6) Entdecken-Beiträge bleiben, aber als „Gelöschter Nutzer“
  await jede(db.collection("pub").where("by", "==", me), (d) => d.ref.update({ name: DELN }), "pub");

  // 7) Abos: Abonnentenzahl je Creator −1 (nur wenn ich wirklich eingetragen bin), dann eigene Liste weg
  const abo = await db.doc(`abos/${me}`).get().catch(() => null);
  for (const u of liste(abo && abo.exists ? abo.data().cnt : [])) {
    const s = db.doc(`subs/${u}`), m = s.collection("by").doc(me);
    await still(db.runTransaction(async (tx) => {
      const md = await tx.get(m); const sd = await tx.get(s);
      if (!md.exists) return;
      tx.set(s, { n: Math.max(0, (sd.exists ? sd.data().n || 0 : 0) - 1) }, { merge: true });
      tx.delete(m);
    }), "abos");
  }
  await still(db.doc(`abos/${me}`).delete(), "abos");

  // 8) Ankündigungen samt Kopien bei den Empfängern, eigener Eingang, erhaltene Tipps
  await jede(db.collection(`users/${me}/plans`), async (d) => {
    await Promise.all(liste((d.data() || {}).rcp).map((u) => still(db.doc(`planIn/${u}/items/${me}_${d.id}`).delete(), "ankuendigung")));
    await d.ref.delete();
  }, "ankuendigung");
  await jede(db.collection(`planIn/${me}/items`), (d) => d.ref.delete(), "ankuendigung");
  await jede(db.collection(`planTips/${me}/items`), (d) => d.ref.delete(), "tipps");

  // 9) Rein persönliche Daten, die sonst niemand braucht (31.12.2026): Lesestände und Chat-Einstellungen, „Fotos mit mir“, eigene Blockierliste,
  //    private Sammlung users/{ich}, Stories und Highlights, Verzeichnis der Weiterleitungen, offene Beobachter-Anfragen, Ratenbremse
  await still(db.doc(`chread/${me}`).delete(), "chat");
  await jede(db.collection(`chcfg/${me}/c`), (d) => d.ref.delete(), "chat");
  await jede(db.collection(`tagIn/${me}/items`), (d) => d.ref.delete(), "markierungen");
  await jede(db.collection("blocks").where("by", "==", me), (d) => d.ref.delete(), "blockiert");
  await jede(db.collection("vreqs").where("from", "==", me), (d) => d.ref.delete(), "beobachter-anfragen");
  await jede(db.collection(`planFw/${me}/items`), (d) => d.ref.delete(), "ankuendigung");
  await still(db.doc(`stidx/${me}`).delete(), "stories");
  for (const p of [`stories/${me}`, `hls/${me}`, `users/${me}`]) await still(db.recursiveDelete(db.doc(p)), p.split("/")[0]);
  await still(db.doc(`srv/rl_${me}`).delete(), "ratenbremse");

  // 10) Benutzername frei (nur wenn er mir gehört), Profil = Platzhalter ohne Foto, nicht mehr suchbar
  const prof = await db.doc(`profiles/${me}`).get().catch(() => null);
  const low = prof && prof.exists ? prof.data().nameLower : "";
  if (typeof low === "string" && low && !low.includes("/")) {
    const un = await db.doc(`usernames/${low}`).get().catch(() => null);
    if (un && un.exists && un.data().uid === me) await still(un.ref.delete(), "benutzername");
  }
  await db.doc(`profiles/${me}`).set({ name: DELN, nameLower: DELN.toLowerCase(), deleted: true, at: jetzt });
  return { zahl, fehler };
}
