# Restliche Bilder in den Speicher umziehen

Eingang: 2026-12-13 · Quelle: Projektchat · Thread: [Restliche Bilder in den Speicher umziehen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFS1ji1X9xsrCZJth8SLMaWP)
Prüfen: Chat-Foto, Sprachnachricht, Story, Profilbild neu senden/setzen und beim anderen Konto ansehen; alte Bilder laden weiter · v1129
Entschieden: 2026-12-13 – Base64-Kopien bleiben in Firestore (kein Aufräumen)

## Auftrag

Stories, Chat-Bilder, Sprachnachrichten, pub/recs-Bilder und Profilbilder, die noch als Base64 in Firestore liegen, nach Firebase Storage umziehen (wie Reisefotos 09.12.): neue Uploads nach Storage, alte lesen beides, Umzug zählen/kopieren (alt bleibt), Aufräumen nur nach Extra-Freigabe.
