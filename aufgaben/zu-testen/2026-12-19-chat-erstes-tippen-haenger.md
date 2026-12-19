# Hänger beim ersten Tippen im Chat beheben

Eingang: 2026-12-19 · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqF5zpRCJq6GvwzdbLmGCdCsp

Beim ersten Antippen der Chat-Eingabe fährt die Tastatur aus, aber das Tippen hängt stark, bis das Wort erscheint (iPhone-App, Web-App mitprüfen).

Ursache: Xcode-Debugger (Ferdinand 19.12.: hängt nur aus Xcode gestartet). Xcode startet die App jetzt ohne Debugger; zusätzlich baut sich die Chat-Übersicht beim Tippen nicht mehr neu auf. Neu: Tipp in den Verlauf schließt die Tastatur (iPhone und Web).
Prüfen: Nach `git pull` + `xcodegen generate` aus Xcode starten, Chat öffnen, erstes Tippen flüssig; mit offener Tastatur in den Verlauf tippen → Tastatur geht zu (iPhone-App und Web v1170)
