# Kommentare liken und beantworten

Eingang: 2026-12-07 · Quelle: Aufgaben-Board · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFCXxVRHVaWjQcM9bnVQt69S (Foto-Kommentare: Antworten und Tastatur; vorher …YQyHVXpCeW6tJZWUCqk1um)

Nicht ok: 2026-12-11 – Herz, Antworten als Faden und Emojis funktionieren. Ausblenden: Heute lassen sich Antworten erst ab der zweiten Einrückung ausblenden; die erste Antwortebene (eingerückte Antworten direkt auf einen Foto-Kommentar) nicht. Gewünscht: Der Foto-Kommentar selbst bleibt immer stehen, seine Antworten lassen sich schon ab der ersten Ebene ausblenden. Außerdem: Im Kommentarfeld springt das Feld beim Wechsel der Tastatur zwischen Emoji und Text (bekanntes Problem). Vorher beim Koordinator nachfragen, dort gibt es Regeln dazu (vgl. docs/BEWEGUNG.md Regel 5 Nr. 4, docs/FALLEN.md „Emoji-Wechsel“).

Entschieden: 2026-12-11 – Antworten zugeklappt wie Instagram, ausblenden ab der ersten Antwort

Nicht ok: 2026-12-11 (vor Test, Wunsch präzisiert) – Antworten grundsätzlich zugeklappt wie gebaut (v1067), ABER: Die erste Antwort bleibt sichtbar, wenn sie von der Person stammt, die das Foto gepostet hat. Stammt sie von jemand anderem, ist sie wie alle anderen verborgen.
Nicht ok: 2026-12-11 – Kommentarfeld unter einem Foto: Beim Wechsel zwischen Emoji- und Text-Tastatur hakelt und springt das Feld weiterhin (trotz v1067). Dasselbe Problem gab es im Chat, dort ist es gelöst (Chat: chSetH/CHKBT/chHdLoop in 08-chat.js; Regeln docs/BEWEGUNG.md Regel 5 Nr. 4, docs/FALLEN.md „Emoji-Wechsel“). Prüfen, ob die Chat-Lösung auf das Kommentarfeld übertragbar/kompatibel ist, und sie möglichst übernehmen.
