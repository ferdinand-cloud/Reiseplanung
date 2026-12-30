# Mitteilungstöne der iPhone-App – Quellen und Schnitt

Dateien: `apple/Yovamo/Toene/*.caf` (Mono, 44,1 kHz, 16 bit Linear PCM, Lautheit −14 LUFS, Spitze −1 dB; Apple: unter 30 s).
Nur Lizenz CC0 oder gemeinfrei, keine Namensnennung nötig (Angaben trotzdem hier). Rohaufnahmen: Zweig `toene-quellen` (`tools/toene/quellen/`).

| Ton | Quelle | Urheber | Seite | Lizenz | Schnitt |
|---|---|---|---|---|---|
| esel.caf | „A donkey is braying in his enclosure, in south of France“ | Felix Blume (Freesound 157763) | https://freesound.org/people/felix.blume/sounds/157763/ | CC0 1.0 | 3,5–8,5 s, Hochpass 90 Hz, Ein-/Ausblenden |
| wal.caf | Akhumphi1x (Buckelwal) | NOAA (Wikimedia Commons) | https://commons.wikimedia.org/wiki/File:Akhumphi1x.ogg | gemeinfrei (PD-US-NOAA) | 25,3–29,8 s |
| drache.caf | „Lion roaring.mp3“ + „fire-whoosh.wav“ | Bidone (Freesound 69572), hnhnh (Freesound 244926) | https://freesound.org/people/Bidone/sounds/69572/ · https://freesound.org/people/hnhnh/sounds/244926/ | CC0 1.0 | Gebrüll 21,2–24,2 s, Tonhöhe × 0,72 (tiefer), Feuer 0,1–2,1 s ab 3,2 s, leichtes Echo |
| biber.caf | „mousegnaw.wav“ + „WATER SLAP 3.wav“ | vumseplutten1709 (Freesound 215764), Bandslam33 (Freesound 545591) | https://freesound.org/people/vumseplutten1709/sounds/215764/ · https://freesound.org/people/Bandslam33/sounds/545591/ | CC0 1.0 | Nagen 0,2–1,8 s, Tonhöhe × 0,85, Klatscher 4,8–6,4 s ab 1,7 s |

Schnitt per ffmpeg (Muster): `-ss <start> -t <dauer> -i quelle … -af "asetrate=44100*<faktor>,aresample=44100,afade…,loudnorm=I=-14:TP=-1" -c:a pcm_s16be ton.caf`.
Verworfen (Ferdinand 25.12.2026): selbst erzeugte Fassungen aus `synth.py` für Drache und Biber; Varianten Tiger, Alligator, Hirsch, Bär, Schnattern.
