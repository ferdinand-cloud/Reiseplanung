# Tagesleiste auf der iPhone-Karte reparieren

Eingang: 2026-12-19 · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFAeh7hcWxSdWkDKzdggDCY7

Geöffnete Tagesleiste lässt sich nicht scrollen, beim Versuch wird eine Station blau; Verschieben wie im Web angleichen (IMG_3520/3521).

Prüfen: iPhone-App › Karte › Tageslinie antippen: Leiste scrollen (nichts wird blau), Stopp 0,3 s halten und ziehen (Karte schwebt über dem Finger, andere rücken beiseite), herausziehen = Entfernen-Menü, nach links wischen = rot „Entfernen“ · iphone/tagesleiste
Nicht ok: 2026-12-19 – gehaltener Ort schwebt höher als seine Zeile, Lücke an falscher Stelle (IMG_3530/3531) → behoben c5620bc
Prüfen: Stopp halten = Karte hebt genau an seiner Zeile ab, Platz bleibt leer, andere rücken nach · iphone/tagesleiste c5620bc
Nicht ok: 2026-12-19 – angehobener Stopp 7 zeigte „wird Stopp 8“ (Platzhalter mitgezählt, IMG_3540) → behoben Web v1168, iPhone 4ffc044
Prüfen: Stopp hinter einem Platzhalter halten → Karte zeigt seine eigene Nummer, erst beim Verschieben eine andere · Web v1168, iPhone 4ffc044
