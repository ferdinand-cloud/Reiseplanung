"""Mitteilungstöne Wal, Drache, Biber für die iPhone-App – selbst erzeugt (Klangsynthese, keine fremden Aufnahmen).
25.12.2026, Thread „Eigenen Mitteilungston mit Esel-IA bauen“. Aufruf: python3 tools/toene/synth.py <zielordner>
Danach je Datei: ffmpeg -i <name>.wav -af loudnorm=I=-14:TP=-1 -ar 44100 -ac 1 -c:a pcm_s16be <name>.caf
Apple: Linear PCM in caf, unter 30 s (UNNotificationSound)."""
import numpy as np, wave, sys, os
SR = 44100
rng = np.random.default_rng(25122026)

def band(x, lo=0.0, hi=None, weich=0.15):
    """Bandpass per FFT mit weichen Flanken"""
    n = len(x); X = np.fft.rfft(x); f = np.fft.rfftfreq(n, 1 / SR); g = np.ones_like(f)
    if lo > 0: g *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4)
    if hi: g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, n)

def huell(n, a, r):
    e = np.ones(n); A = max(1, int(a * SR)); R = max(1, int(r * SR))
    e[:A] = np.sin(np.linspace(0, np.pi / 2, A)) ** 2; e[-R:] = np.cos(np.linspace(0, np.pi / 2, R)) ** 2; return e

def osz(f, harm, vib=0.0, vibf=5.0):
    i = np.arange(len(f)); ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * vibf * i / SR))) / SR
    return sum(a * np.sin((k + 1) * ph) for k, a in enumerate(harm))

def hall(x, laenge=1.2, nass=0.35, hell=4000):
    n = int(laenge * SR); ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * (6.9 / laenge))
    ir = band(ir, 120, hell); ir /= np.sqrt(np.sum(ir ** 2))
    y = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    out = np.zeros(len(x) + n); out[:len(x)] = x * (1 - nass); out += y * nass * 2.2
    return out

def norm(x, p=0.89): return x / np.max(np.abs(x)) * p

def ende(x, r=0.25):
    R = int(r * SR); x[-R:] *= np.cos(np.linspace(0, np.pi / 2, R)) ** 2; return x

def wal():
    teile = []
    for d, kurve in [(1.4, [(0, 170), (0.5, 430), (1, 330)]), (1.7, [(0, 380), (0.35, 300), (1, 120)])]:
        n = int(d * SR); x = np.linspace(0, 1, n)
        f = np.interp(x, [p for p, _ in kurve], [v for _, v in kurve])
        s = osz(f, [1, 0.5, 0.28, 0.14, 0.06], vib=0.01, vibf=5.5)
        s += 0.15 * band(rng.standard_normal(n), 150, 900) * huell(n, 0.05, 0.3)  # Atem/Rauheit
        teile += [s * huell(n, 0.3, 0.55), np.zeros(int(0.2 * SR))]
    s = band(np.concatenate(teile), 60, 2200)
    return ende(norm(hall(s, 2.0, 0.45, 1800)), 0.6)

def drache():
    n = int(1.8 * SR); x = np.linspace(0, 1, n); i = np.arange(n)
    f = 55 + 45 * np.sin(np.pi * x ** 0.8) + 4 * np.sin(2 * np.pi * 7 * i / SR)
    saege = sum(np.sin((k + 1) * 2 * np.pi * np.cumsum(f) / SR) / (k + 1) for k in range(24))
    rau = 1 + 0.5 * np.sign(np.sin(2 * np.pi * 23 * i / SR)) * (0.5 + 0.5 * np.sin(np.pi * x))
    stimme = saege * rau + 0.6 * band(rng.standard_normal(n), 80, 1200)
    stimme = np.tanh(1.8 * stimme / np.max(np.abs(stimme)) * 2.5)
    # Formanten wie ein großer Rachen (tief, offen)
    stimme = band(stimme, 50, 300) * 1.0 + band(stimme, 450, 750) * 0.6 + band(stimme, 1000, 1600) * 0.25
    stimme *= huell(n, 0.3, 0.45)
    m = int(1.4 * SR); y = np.linspace(0, 1, m)
    feuer = band(rng.standard_normal(m), 150, 2500) * np.sin(np.pi * y ** 0.6) ** 1.2
    knistern = band((rng.random(m) < 0.002) * rng.standard_normal(m) * 4, 1500, 6000) * np.sin(np.pi * y)
    feuer = feuer + knistern
    ueber = int(0.4 * SR); out = np.zeros(n + m - ueber)
    out[:n] += stimme / np.max(np.abs(stimme)); out[n - ueber:] += 0.75 * feuer / np.max(np.abs(feuer))
    return ende(norm(hall(out, 1.4, 0.3, 3000)), 0.4)

def biber():
    teile = []
    for k in range(6):
        n = int(0.06 * SR); tt = np.arange(n) / SR
        c = band(rng.standard_normal(n), 1800, 6000) * np.exp(-tt * 70)
        c += 0.35 * np.sin(2 * np.pi * (2300 + 250 * (k % 3)) * tt) * np.exp(-tt * 90)
        teile += [c * (0.7 + 0.3 * (k % 2)), np.zeros(int(0.05 * SR))]
    teile.append(np.zeros(int(0.22 * SR)))
    knabbern = np.concatenate(teile)
    n = int(1.1 * SR); tt = np.arange(n) / SR
    plumps = np.sin(2 * np.pi * np.cumsum(70 + 60 * np.exp(-tt * 18)) / SR) * np.exp(-tt * 11) * 1.3
    klatsch = band(rng.standard_normal(n), 300, 5000) * np.exp(-tt * 9) * 0.9
    tropfen = np.zeros(n)
    for _ in range(14):
        s = int(rng.uniform(0.08, 0.8) * SR); L = int(0.03 * SR); u = np.arange(L) / SR
        fr = rng.uniform(900, 2200)
        if s + L < n: tropfen[s:s + L] += np.sin(2 * np.pi * (fr + 1500 * u / 0.03) * u) * np.exp(-u * 160) * rng.uniform(0.1, 0.3)
    platsch = plumps + klatsch + tropfen
    platsch[:int(0.003 * SR)] *= np.linspace(0, 1, int(0.003 * SR))
    s = np.concatenate([knabbern / np.max(np.abs(knabbern)) * 0.7, platsch / np.max(np.abs(platsch))])
    return ende(norm(hall(s, 0.8, 0.22, 5000)), 0.3)

def speichern(pfad, x):
    d = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(pfad, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())

if __name__ == "__main__":
    ziel = sys.argv[1] if len(sys.argv) > 1 else "."
    for name, fn in [("wal", wal), ("drache", drache), ("biber", biber)]:
        x = fn(); speichern(os.path.join(ziel, name + ".wav"), x); print(name, round(len(x) / SR, 2), "s")
