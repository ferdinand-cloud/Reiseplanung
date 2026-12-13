#!/usr/bin/env python3
"""Ortsdaten aus Overture Maps (Thema places) für die Städte der App, als kleine Kacheln.

Ersatz für Google-Places-Inhalte in der Ortskarte (Entscheidung Ferdinand E5, 13.12.2026):
Webseite und Telefon offener Ortsdaten, kommerziell nutzbar (je Datensatz CDLA-Permissive-2.0,
Apache-2.0 oder CC0-1.0; andere Lizenzen werden verworfen).

Liest die neueste Overture-Ausgabe direkt aus dem öffentlichen S3-Speicher (anonym, nur die
Zeilengruppen im Stadtrechteck). Ausgabe: <out>/c/<ix>_<iy>.json je 0,01°-Kachel
(ix = floor(lo*100), iy = floor(la*100)) mit P = [[name, la, lo, kategorie, webseite, telefon], …],
dazu <out>/index.json und <out>/LIZENZ.md.

Aufruf: python3 -I tools/ortsdaten/build.py [stadt …] --out out   (ohne Stadt: alle)
Benötigt: pip install pyarrow
"""
import json, math, os, re, shutil, sys, time, urllib.request
import pyarrow.dataset as ds, pyarrow.fs as pafs, pyarrow.compute as pc

# gleiche Rechtecke wie CPS in src/teile/12-kartenebenen.js (Stadtpakete)
STAEDTE = {
    "berlin": [12.88, 52.29, 13.82, 52.71], "paris": [1.95, 48.62, 2.82, 49.08], "london": [-0.62, 51.28, 0.34, 51.72],
    "amsterdam": [4.72, 52.27, 5.08, 52.43], "wien": [16.18, 48.11, 16.58, 48.33], "muenchen": [11.36, 48.06, 11.72, 48.25],
    "hamburg": [9.73, 53.39, 10.33, 53.74], "rom": [12.35, 41.79, 12.62, 41.99], "madrid": [-3.83, 40.31, -3.52, 40.56],
    "barcelona": [2.05, 41.32, 2.25, 41.47], "lissabon": [-9.25, 38.68, -9.08, 38.80], "prag": [14.25, 49.98, 14.65, 50.15],
    "kopenhagen": [12.45, 55.60, 12.70, 55.75], "bremen": [8.65, 53.01, 8.99, 53.23], "chicago": [-87.94, 41.64, -87.52, 42.07],
    "newyork": [-74.26, 40.49, -73.70, 40.92],
}
LIZENZEN = {"CDLA-Permissive-2.0", "Apache-2.0", "CC0-1.0"}
MINCONF = 0.5
G = 100  # Kacheln je Grad (0,01° ≈ 1 km: eine Kachel bleibt auch im Zentrum klein)

def log(*a): print(*a, file=sys.stderr, flush=True)

def neueste():
    x = urllib.request.urlopen("https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com/?list-type=2&prefix=release/&delimiter=/", timeout=60).read().decode()
    rel = sorted(re.findall(r"<Prefix>release/([^<]+)/</Prefix>", x))
    if not rel: raise SystemExit("keine Overture-Ausgabe gefunden")
    return rel[-1]

def web(u):
    u = (u or "").strip()
    return u if re.match(r"^https?://[^\s\"<>]+$", u) and len(u) <= 200 else ""

def tel(t):
    t = re.sub(r"[^\d+]", "", t or "")
    return t if 6 <= len(t.lstrip("+")) <= 16 else ""

def stadt(d, bb):
    f = (pc.field("bbox", "xmin") >= bb[0]) & (pc.field("bbox", "xmin") <= bb[2]) & (pc.field("bbox", "ymin") >= bb[1]) & (pc.field("bbox", "ymin") <= bb[3])
    tb = d.to_table(filter=f, columns=["names", "basic_category", "websites", "phones", "confidence", "bbox", "operating_status", "sources"])
    out = []
    for r in tb.to_pylist():
        n = (r["names"] or {}).get("primary") or ""
        if not n or (r["confidence"] or 0) < MINCONF: continue
        if r["operating_status"] not in (None, "open"): continue
        lic = {s.get("license") for s in (r["sources"] or [])}
        if not lic or not lic <= LIZENZEN: continue
        w = web((r["websites"] or [""])[0]); t = tel((r["phones"] or [""])[0])
        if not w and not t: continue
        b = r["bbox"]; la = round((b["ymin"] + b["ymax"]) / 2, 5); lo = round((b["xmin"] + b["xmax"]) / 2, 5)
        out.append([n[:80], la, lo, r["basic_category"] or "", w, t])
    return out

def main():
    a = sys.argv[1:]; outd = "out"
    if "--out" in a: i = a.index("--out"); outd = a[i + 1]; del a[i:i + 2]
    if a == ["--list"]: print(json.dumps(list(STAEDTE))); return
    want = a or list(STAEDTE)
    rel = neueste(); log("Overture", rel)
    s3 = pafs.S3FileSystem(anonymous=True, region="us-west-2")
    d = ds.dataset(f"overturemaps-us-west-2/release/{rel}/theme=places/type=place/", filesystem=s3, format="parquet")
    zellen = {}
    if not a: shutil.rmtree(os.path.join(outd, "c"), ignore_errors=True)  # alle neu: alte Kacheln (verschwundene Orte) weg
    os.makedirs(os.path.join(outd, "c"), exist_ok=True)
    idx_p = os.path.join(outd, "index.json")
    idx = json.load(open(idx_p)) if os.path.exists(idx_p) else {"v": 1, "staedte": {}}
    for s in want:
        if s not in STAEDTE: log("unbekannte Stadt", s); continue
        t = time.time(); P = stadt(d, STAEDTE[s])
        for p in P: zellen.setdefault(f"{math.floor(p[2] * G)}_{math.floor(p[1] * G)}", []).append(p)
        idx["staedte"][s] = {"bb": STAEDTE[s], "n": len(P), "r": rel}
        log(s, len(P), "Orte", round(time.time() - t, 1), "s")
    for k, P in zellen.items():
        fn = os.path.join(outd, "c", k + ".json")
        json.dump({"v": 1, "r": rel, "P": sorted(P, key=lambda p: (p[1], p[2]))}, open(fn, "w"), ensure_ascii=False, separators=(",", ":"))
    idx["r"] = rel; idx["g"] = G
    json.dump(idx, open(idx_p, "w"), ensure_ascii=False, separators=(",", ":"))
    open(os.path.join(outd, "LIZENZ.md"), "w").write(
        "# Ortsdaten (Overture Maps Foundation, Thema places)\n\n"
        f"Ausgabe {rel}. Enthält nur Datensätze, deren Quellen unter CDLA-Permissive-2.0, Apache-2.0 oder CC0-1.0 stehen.\n\n"
        "- Lizenzen und Quellen: https://docs.overturemaps.org/attribution\n"
        "- CDLA-Permissive-2.0: https://cdla.dev/permissive-2-0/\n"
        "- Foursquare-Anteil (Apache-2.0), NOTICE: https://docs.overturemaps.org/attribution\n"
        "- Format: c/<ix>_<iy>.json, ix = floor(Länge·100), iy = floor(Breite·100); P = [Name, Breite, Länge, Kategorie, Webseite, Telefon]\n")
    log(len(zellen), "Kacheln")

if __name__ == "__main__":
    main()
