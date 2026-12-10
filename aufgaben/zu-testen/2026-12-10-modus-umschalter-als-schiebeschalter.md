# Umschalter als Schiebeschalter (Modus, Zeitleiste/Kacheln)

Eingang: 2026-12-10 · Quelle: Sprachchat · Thread: Profilkapseln und Schiebeschalter https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFEZszo9FrAbzXS4RGainAxC

Prüfen: Planen/Unterwegs oben rechts und Zeitleiste/Kacheln im Profil – jeder Tipp wechselt, der Knopf gleitet · v1064

## Auftrag

Oben rechts wechselt Ferdinand zwischen „Bearbeiten“ und dem Reise-/Ansichtsmodus. Heute muss er dafür jeweils auf das passende Zeichen tippen.

- Gewünscht: ein Schiebeschalter (Toggle), der bei jedem Tippen zwischen den beiden Modi hin- und herspringt, egal wo man ihn antippt.
- Vermutlich gemeint: der Umschalter Auge/Stift (`tm-mode`, `17-wunschliste-reise.js`). Falls unklar, Ferdinand kurz fragen, welcher Schalter gemeint ist.
- Gleiche Schiebeschalter-Logik auch für den Umschalter Zeitleiste/Kacheln im Profil (Wunsch 10.12.).
- `docs/BEWEGUNG.md` für die Schiebe-Bewegung beachten.
