# Push-Mitteilungen in der iPhone-App bauen

Eingang: 2026-12-24 · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFDVLHwtiZ7dyKd7GUqLervr (Push-Mitteilungen in der iPhone-App bauen)

Echte Push-Mitteilungen über Apple (APNs) für die iPhone-App: Gerätekennung speichern, Server schickt neben Web-Push auch an iPhones, Tipp öffnet Chat bzw. Mitteilungen. Gestaltung nach docs/PUSH-DESIGN.md.

Prüfen: Push am iPhone (TestFlight-Build ab 1002 oder Xcode-Bau von main e57d61a0e) – App öffnen, Mitteilungen erlauben; dann von der Web-App oder einem anderen Konto eine Chat-Nachricht schicken, während die iPhone-App geschlossen ist → Mitteilung mit Name und Text, Tipp öffnet den Chat. Herz/Kommentar → Mitteilung, Tipp öffnet die Mitteilungen.
