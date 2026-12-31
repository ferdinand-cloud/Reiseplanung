// Yovamo – Service Worker: App offline verfügbar, besuchte Kartenbereiche zwischengespeichert
const VERSION = "reiseplan-v1261";
const SHELL = ["./", "./index.html", "./maplibre-gl.js", "./maplibre-gl.css", "./manifest.webmanifest", "./airports.json", "./laender.json", "./firebase.js", "./pmtiles.js",
  "./icons/icon-192.png", "./icons/icon-512.png", "./icons/apple-touch-icon.png", "./icons/tavi.png", "./icons/tavi-main.png", "./icons/tavi-listen.png", "./icons/tavi-think.png", "./icons/tavi-happy.png", "./fonts/inter-latin.woff2", "./fonts/inter-latin-ext.woff2", "./fonts/figtree-latin.woff2", "./fonts/figtree-latin-ext.woff2"];
const TILES = "reiseplan-tiles";
const MAX_TILES = 3000;
const CITY = "reiseplan-stadt"; // Stadtpakete (ÖPNV Berlin, Paris, London)
const BADGE = "reiseplan-badge"; // ungelesene Chats für die Zahl am App-Symbol (schickt die App, siehe pushBadge)

self.addEventListener("install", (e) => {
  // „no-cache“: beim Server nachfragen (unverändert = nur kurze Antwort) – sonst nimmt der Browser bis zu 10 Min. alte Dateien in die neue Version auf
  e.waitUntil(caches.open(VERSION).then((c) => c.addAll(SHELL.map((u) => new Request(u, { cache: "no-cache" })))).then(() => self.skipWaiting()));
});

self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((k) => k.startsWith("reiseplan-") && k !== VERSION && k !== TILES && k !== CITY && k !== BADGE && !k.startsWith("reiseplan-offline-")).map((k) => caches.delete(k))))
    .then(() => self.clients.claim()));
});

async function trimTiles() {
  const c = await caches.open(TILES);
  const keys = await c.keys();
  if (keys.length > MAX_TILES) await Promise.all(keys.slice(0, keys.length - MAX_TILES).map((k) => c.delete(k)));
}
// Aufräumen höchstens alle 30 s statt nach jeder Kachel: beim Rauszoomen kommen Dutzende Kacheln gleichzeitig,
// und jedes Auflisten von 3000 Einträgen hält den Service Worker (und damit alle Kacheln) auf
let trimT = 0;
function trimSoon() { if (!trimT) trimT = setTimeout(() => { trimT = 0; trimTiles(); }, 30000); }
// Vektorkacheln haben eine Version im Pfad und ändern sich nicht: aus dem Speicher ohne erneute Netzabfrage.
// Transitland-Kacheln nach 14 Tagen auffrischen; Stil, Schriften, TileJSON wie bisher im Hintergrund aktualisieren
const TILEAGE = 14 * 864e5;
async function stamp(res) { const b = await res.blob(); const h = new Headers(); h.set("content-type", res.headers.get("content-type") || "application/x-protobuf"); h.set("x-sw-at", String(Date.now())); return new Response(b, { status: 200, headers: h }); }
/* App-Seite: Netz zuerst, damit Updates sofort ankommen. Zwei Fälle führen zum Zwischenspeicher (31.12.2026):
   Der Server meldet einen Fehler (z. B. 503) → die Fehlerseite wird weder gezeigt noch gespeichert (vorher ersetzte sie die App, auch offline).
   Der Server antwortet nicht binnen SEITEMS (volles, aber totes Netz unterwegs) → gespeicherte App; die Antwort wird im Hintergrund noch gespeichert. */
const SEITEMS = 4000;
async function seite(e, url) {
  // ohne Browser-Zwischenspeicher nachfragen: GitHub Pages lässt die Seite sonst bis zu 10 Min. veraltet ausliefern
  const netz = fetch(new Request(url.href, { cache: "no-cache", credentials: "same-origin" })).then((res) => {
    if (res.ok) { const copy = res.clone(); e.waitUntil(caches.open(VERSION).then((c) => c.put("./index.html", copy)).catch(() => {})); }
    return res;
  });
  const erg = await Promise.race([netz.catch(() => null), new Promise((r) => setTimeout(() => r(null), SEITEMS))]);
  if (erg && erg.ok) return erg;
  e.waitUntil(netz.catch(() => {}));
  return (await caches.match("./index.html")) || erg || netz;
}
self.addEventListener("fetch", (e) => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);
  // Linienkarte (PMTiles): Teil-Abrufe per Range, nicht zwischenspeichern (Cache API kennt keine Teilantworten)
  if (req.headers.has("range") || url.pathname.endsWith(".pmtiles")) return;

  // Eigene Unterseiten (recht/nutzungsbedingungen.html usw.) normal laden – nie als App-Seite zwischenspeichern (sonst stünde offline die Unterseite statt der App)
  if (req.mode === "navigate" && url.origin === location.origin && !url.pathname.endsWith("/") && !url.pathname.endsWith("/index.html")) return;
  // App-Seite: zuerst Netz (für Updates), sonst Zwischenspeicher
  if (req.mode === "navigate" || (url.origin === location.origin && url.pathname.endsWith("/index.html"))) {
    e.respondWith(seite(e, url));
    return;
  }
  // NYC-Busse/Fähren (bus.json, 1,6 MB) und U-Bahn-Fahrplan (nyc-sched.json): nicht bei jedem Update vorab laden, sondern erst bei Bedarf;
  // dann wie Stadtpakete versionsunabhängig speichern (offline verfügbar); älter als 7 Tage → im Hintergrund auffrischen
  if (url.origin === location.origin && (url.pathname.endsWith("/bus.json") || url.pathname.endsWith("/nyc-sched.json"))) {
    e.respondWith(caches.open(CITY).then(async (c) => {
      const hit = await c.match(req, { ignoreSearch: true });
      const at = hit ? +hit.headers.get("x-sw-at") || 0 : 0;
      if (hit && Date.now() - at < 7 * 864e5) return hit;
      const net = fetch(req).then(async (res) => { if (res.ok) { const b = await res.clone().blob(); const h = new Headers({ "content-type": "application/json", "x-sw-at": String(Date.now()) }); await c.put(req, new Response(b, { status: 200, headers: h })); } return res; }).catch(() => hit || Response.error());
      return hit || net;
    }));
    return;
  }
  // Eigene Dateien: Zwischenspeicher zuerst
  if (url.origin === location.origin) {
    // was erst bei Bedarf kommt (Zeitzonen, PDF-Anzeige), bleibt danach offline verfügbar; sw.js selbst nie speichern
    const merken = /\/(tz-lookup\.js|pdfjs\/[^/]+)$/.test(url.pathname);
    e.respondWith(caches.match(req).then((hit) => hit || fetch(req).then((res) => {
      if (merken && res.ok) { const copy = res.clone(); e.waitUntil(caches.open(VERSION).then((c) => c.put(req, copy)).catch(() => {})); }
      return res;
    })));
    return;
  }
  // Stadtpakete: sofort aus dem Speicher (auch offline), im Hintergrund aktualisieren
  if (url.hostname === "raw.githubusercontent.com" && url.pathname.includes("/stadtpakete/")) {
    e.respondWith(caches.open(CITY).then(async (c) => {
      const hit = await c.match(req);
      const net = fetch(req).then((res) => { if (res.ok) c.put(req, res.clone()); return res; }).catch(() => hit || Response.error());
      return hit || net;
    }));
    return;
  }
  // Kartenkacheln, Schriften, Stil: Zwischenspeicher zuerst, im Hintergrund aktualisieren
  // dazu die ÖPNV-Kacheln von Transitland (Linien, Haltestellen)
  if (/openfreemap\.org$|fonts\.(googleapis|gstatic)\.com$/.test(url.hostname) || (url.hostname === "transit.land" && url.pathname.startsWith("/api/v2/tiles/"))) {
    const tile = /\.(pbf|mvt)(\?|$)/.test(url.pathname + url.search) || url.hostname === "transit.land";
    e.respondWith(caches.open(TILES).then(async (c) => {
      // zuerst die vorab geladene Offline-Karte einer Reise, dann besuchte Kacheln
      const hit = await caches.match(req);
      if (tile && hit) { const at = +hit.headers.get("x-sw-at") || 0; if (url.hostname !== "transit.land" || Date.now() - at < TILEAGE) return hit; }
      const net = fetch(req).then(async (res) => { if (res.ok && res.type !== "opaque") { const r = tile ? await stamp(res.clone()) : res.clone(); c.put(req, r); trimSoon(); } return res; }).catch(() => hit);
      return hit || net;
    }));
  }
});

// ---------- Push-Mitteilungen (Server: functions/index.js pushChat) ----------
// Inhalt (siehe pushLesen) kommt verschlüsselt vom eigenen Server. iOS verlangt zu jedem Push eine sichtbare Mitteilung.
// Gestaltung B (Ferdinand 08.12.2026): je Chat EINE Mitteilung; weitere Nachrichten werden zusammengefasst („Tokio 2027 · 4 neue“, letzte 3 Zeilen).
// pushMerge ist rein (ohne Service-Worker-Teile), damit der Klicktest sie prüfen kann.
function pushMerge(prev, d) {
  const cl = (s, n) => String(s || "").replace(/\s+/g, " ").trim().slice(0, n);
  const wer = cl(d.wer, 40), body = cl(d.body || "Neue Nachricht", 200);
  const zeile = d.grp && !d.np ? (wer ? wer + ": " : "") + body : body;
  const p = prev && typeof prev === "object" ? prev : {};
  const n = (+p.n || 0) + 1, L = (Array.isArray(p.L) ? p.L : []).concat([zeile]).slice(-3);
  if (n < 2) return { title: cl(d.title || "Yovamo", 80), body, n, L };
  const kopf = cl(d.grp ? d.gname || d.title : wer || d.title, 60) + " · " + n + " neue";
  // ohne Vorschau: kein Text, nur die Anzahl
  return { title: kopf, body: d.np ? n + " neue Nachrichten" + (!d.grp && wer ? " von " + wer : "") : L.join("\n"), n, L };
}
// Zahl am App-Symbol = ungelesene Chats (Ferdinand 09.12.2026: „Wenn die Pushnachricht erscheint … geht die rote Eins am App-Icon weg“).
// Fehler bis v983: hier wurde aus getNotifications() neu gezählt – iOS liefert dort die gerade gezeigte Mitteilung oft nicht
// (leere Liste) → clearAppBadge löschte die Zahl, die die App kurz vorher gesetzt hatte. Jetzt: die App schickt ihre Liste
// ungelesener, nicht stummer Chats (Nachricht rpBadge, gespeichert in BADGE); ein Push zählt seinen Chat dazu. Hier wird nie gelöscht –
// kleiner wird die Zahl nur durch die App (Chat geöffnet = gelesen).
const BADGEKEY = "./__badge";
function badgeLesen() {
  return caches.open(BADGE).then((c) => c.match(BADGEKEY)).then((r) => (r ? r.json() : [])).then((L) => (Array.isArray(L) ? L : [])).catch(() => []);
}
function badgeSchreiben(L) {
  return caches.open(BADGE).then((c) => c.put(BADGEKEY, new Response(JSON.stringify(L), { headers: { "content-type": "application/json" } }))).catch(() => {});
}
function pushBadge(cid) {
  if (!self.navigator || !self.navigator.setAppBadge) return Promise.resolve();
  const kurz = new Promise((r) => setTimeout(() => r(null), 400));
  return Promise.race([badgeLesen(), kurz]).then((L) => {
    L = (L || []).filter((x) => typeof x === "string").slice(0, 500);
    const neu = !!cid && L.indexOf(cid) < 0;
    if (neu) L.push(cid);
    return (neu ? Promise.race([badgeSchreiben(L), kurz]) : Promise.resolve()).then(() => (L.length ? self.navigator.setAppBadge(L.length) : null));
  }).catch(() => {});
}
self.addEventListener("message", (e) => {
  const d = e.data;
  if (d && Array.isArray(d.rpBadge)) e.waitUntil(badgeSchreiben(d.rpBadge.filter((x) => typeof x === "string" && /^[A-Za-z0-9_-]{1,80}$/.test(x)).slice(0, 500)));
});
// Regeln für iOS (Recherche 08.12.2026, Bericht push-mitteilungen/ios-regeln.md in den Projektdateien):
// 1. JEDER Push muss sofort sichtbar werden – sonst zählt iOS einen „stillen Push“ und löscht nach dem 3. das Abo.
//    Darum: alles in e.waitUntil, nichts darf hängen (getNotifications höchstens 400 ms) oder werfen (Ersatz-Mitteilung).
// 2. Der Server schickt „Declarative Web Push“ ({web_push:8030, notification:{…, navigate, data}}); ab iOS 18.4 zeigt das
//    iPhone diese Mitteilung notfalls selbst. pushLesen versteht dieses Format und das alte ({title, body, cid, …}).
// 3. Jede Mitteilung eigener tag (iOS ersetzt/zeigt gleiche tags unzuverlässig); vorige desselben Chats danach schließen.
// 4. navigate (Safari 18.4+): Tipp öffnet den Chat direkt, auch wenn die App nicht läuft (notificationclick ist dann unzuverlässig).
function pushLesen(d) {
  d = d && typeof d === "object" ? d : {};
  const n = d.notification && typeof d.notification === "object" ? d.notification : null;
  if (!n) return d;
  const x = n.data && typeof n.data === "object" ? n.data : {};
  return { title: n.title, body: n.body, cid: x.cid, wer: x.wer, grp: x.grp, gname: x.gname, np: x.np, rx: x.rx, navigate: n.navigate, go: x.go };
}
function pushZiel(cid) { return new URL("./" + (cid ? "?chat=" + encodeURIComponent(cid) : ""), self.registration.scope).href; }
// Push-Protokoll (Fehler 10.12.2026: Push kam bei Apple an, Zahl am Symbol stieg, aber keine Mitteilung sichtbar):
// die letzten 20 push-Ereignisse mit Weg und Fehlern in BADGE/__pushlog; „/push“ im Chat zeigt sie (08g-push.js pushDiag).
const PUSHLOG = "./__pushlog";
function pushLog(o) {
  try { return caches.open(BADGE).then((c) => c.match(PUSHLOG).then((r) => (r ? r.json() : [])).catch(() => []).then((L) => {
    L = (Array.isArray(L) ? L : []).concat([o]).slice(-20);
    return c.put(PUSHLOG, new Response(JSON.stringify(L), { headers: { "content-type": "application/json" } }));
  })).catch(() => {}); } catch (err) { return Promise.resolve(); }
}
// Tipp-Erkennung (Fehler 10.12.2026: Tipp auf die Mitteilung öffnete den Chat nicht): Läuft die Home-Bildschirm-App schon im
// Hintergrund, holt iOS sie beim Tipp nur nach vorn – weder notificationclick noch navigate kommen an (bekannter iOS-Fehler,
// Progressier/Apple-Forum). Darum merkt sich der Service Worker jede gezeigte Mitteilung (tag, Chat, Ziel); die App vergleicht beim
// Zurückkommen mit getNotifications(): eine eben noch gezeigte, jetzt verschwundene Mitteilung wurde angetippt → Chat öffnen.
const PUSHOFFEN = "./__pushoffen";
function pushMerken(o) {
  try { return caches.open(BADGE).then((c) => c.match(PUSHOFFEN).then((r) => (r ? r.json() : [])).catch(() => []).then((L) => {
    L = (Array.isArray(L) ? L : []).filter((x) => x && Date.now() - x.t < 864e5).concat([o]).slice(-20);
    return c.put(PUSHOFFEN, new Response(JSON.stringify(L), { headers: { "content-type": "application/json" } }));
  })).catch(() => {}); } catch (err) { return Promise.resolve(); }
}
const fehler = (err) => String((err && (err.name + ": " + err.message)) || err).slice(0, 160);
self.addEventListener("push", (e) => {
  const reg = self.registration;
  const lg = { t: Date.now(), v: VERSION.replace("reiseplan-", ""), weg: [] };
  let d = {};
  // Declarative Web Push mit mutable (iOS 18.4+): e.data ist null, der vorgeschlagene Inhalt steckt in e.notification
  // (title, body, data, navigate). Fehler 09.12.2026: nur e.data gelesen → „Yovamo · Neue Nachricht“ ohne Name/Text.
  try {
    const pn = e.notification;
    lg.dn = pn ? 1 : 0; lg.dd = e.data ? 1 : 0;
    if (pn && (pn.title || pn.body)) d = pushLesen({ notification: { title: pn.title, body: pn.body, data: pn.data, navigate: pn.navigate } });
    else d = pushLesen(e.data ? e.data.json() : {});
  } catch (err) { d = { body: "Neue Nachricht" }; lg.weg.push("lesen " + fehler(err)); }
  const cid = /^[A-Za-z0-9_-]{1,80}$/.test(String(d.cid || "")) ? d.cid : "";
  lg.cid = cid.slice(0, 8);
  // Reise-Mitteilungen (Beobachter: losgereist, Tagesrückblick, zurück; Antworten): Ziel …/?reise=ID, nur innerhalb der App
  const go = !cid && typeof d.go === "string" && d.go.indexOf(self.registration.scope) === 0 ? d.go : "";
  let tagZ = "";
  const zeigen = (m) => reg.showNotification(m.title, {
    body: m.body,
    tag: (tagZ = (cid ? "chat-" + cid : go ? "reise" : "rp") + "-" + Date.now().toString(36)),
    icon: "./icons/icon-192.png",
    badge: "./icons/icon-192.png",
    lang: "de",
    navigate: go || pushZiel(cid),
    data: { cid, go, n: m.n || 1, L: m.L || [], rx: d.rx ? 1 : 0 },
  }).then(() => { lg.weg.push("gezeigt " + (Date.now() - lg.t) + "ms"); }, (err) => { lg.weg.push("zeigen " + fehler(err)); throw err; });
  const kurz = (w) => new Promise((r) => setTimeout(() => r(w), 400));
  const liste = reg.getNotifications ? Promise.race([reg.getNotifications().catch(() => []), kurz(null)]) : Promise.resolve([]);
  // iOS hält eine Declarative-Mitteilung zurück, bis das push-Ereignis fertig ist (WebKit/rexdotsh: „iOS holds a declarative
  // notification until the push event settles“). Fehler 10.12.2026 (seit v984): die Zahl am Symbol wurde im Ereignis abgewartet
  // (Cache + setAppBadge ohne Zeitgrenze) → Ereignis wurde nie fertig → iOS zeigte gar nichts. Darum: Zahl ohne Warten,
  // Protokoll mit Zeitgrenze, das ganze Ereignis spätestens nach 2,5 s fertig.
  const ablauf = liste.then((alle) => {
    if (alle === null) lg.weg.push("liste >400ms");
    alle = alle || [];
    lg.vor = alle.length;
    // Reaktion (rx, 18.12.2026): eigene Mitteilung, nie mit Nachrichten zusammengefasst, zählt den Chat nicht als ungelesen
    const alt = cid && !d.rx ? alle.filter((x) => x.data && x.data.cid === cid && !x.data.rx) : [];
    lg.alt = alt.length;
    let m;
    try { m = pushMerge(alt.length ? alt[alt.length - 1].data : null, d); } catch (err) { m = { title: d.title || "Yovamo", body: d.body || "Neue Nachricht" }; lg.weg.push("merge " + fehler(err)); }
    return zeigen(m).then(() => { alt.forEach((x) => { try { x.close(); } catch (err) {} }); });
  }).catch(() => zeigen({ title: "Yovamo", body: "Neue Nachricht" }).catch(() => {}))
    .then(() => { try { if (!d.rx) pushBadge(cid); } catch (err) {} })   // Zahl am Symbol: nie abwarten (iOS-Regel 7)
    .then(() => Promise.race([Promise.all([pushLog(lg), tagZ ? pushMerken({ tag: tagZ, cid, go, t: Date.now() }) : 0]), kurz()]));
  e.waitUntil(Promise.race([ablauf, new Promise((r) => setTimeout(r, 2500))]));
});
// Tipp auf die Mitteilung: offene App nach vorn holen und den Chat öffnen, sonst App mit ?chat=ID starten
self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const cid = e.notification.data && e.notification.data.cid;
  const go0 = e.notification.data && e.notification.data.go, go = typeof go0 === "string" && go0.indexOf(self.registration.scope) === 0 ? go0 : "";
  const ziel = go || pushZiel(cid);
  e.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((L) => {
    const c = L[0];
    if (c) { if (cid) c.postMessage({ rpPush: { cid } }); else if (go) c.postMessage({ rpPush: { go } }); return c.focus(); }
    return self.clients.openWindow(ziel);
  }));
});
