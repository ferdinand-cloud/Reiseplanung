import SwiftUI
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Einstiege für andere Bereiche (je eine Zeile dort, Kommentar „Teilen-Thread“):
// - `AnkuendigenKnopf(reise:)` auf der Reise-/Zielseite (Web: tmAnBtn, zAnTile): „Reise ankündigen“ bzw. „Tipps“ mit Zahl neuer Tipps
// - `AnkuendigungsKreise(uid:ich:)` im Profil neben den Highlights (anOwnCircles/anFriendCircles)
// - `FreundePlanenLeiste(ich:nurFreunde:)` oben im Entdecken (anDcHTML)
// - `.ankuendigungOeffnen($bereich)` für Mitteilungen (Art plan/tip)

struct AnkuendigenKnopf: View {
    let reise: ReiseKopf
    /// kurze Beschriftung „Ankündigen“ (Reise-Menü, fünf Knöpfe nebeneinander; Ferdinand 20.12.2026 Entwurf B)
    var kurz = false
    @State private var blatt = false
    @State private var tipps: StoryBereich?
    private var m: AnkuendigenModell { .shared }
    private var ich: String { Auth.auth().currentUser?.uid ?? "" }

    var body: some View {
        let k = m.knopf(quelle: reise.id)
        Group {
            if !ich.isEmpty && !reise.istBeobachter(ich) && !reise.geloescht {
                Button {
                    if k.laeuft || !k.id.isEmpty { tipps = .tipps(k.id) } else { blatt = true }
                } label: {
                    Label(k.laeuft ? (k.neu > 0 ? "Tipps · \(k.neu) neu" : "Tipps") : (k.id.isEmpty ? (kurz ? "Ankündigen" : reise.istZiel ? "Ziel ankündigen" : "Reise ankündigen") : "Tipps"),
                          systemImage: k.laeuft || !k.id.isEmpty ? "lightbulb" : "paperplane")
                }
            }
        }
        .task(id: ich) { m.starten(ich: ich) }
        .sheet(isPresented: $blatt) {
            AnkuendigenBlatt(reise: reise) { id in
                Task { try? await Task.sleep(for: .milliseconds(450)); tipps = .tipps(id) }
            }
        }
        .ankuendigungOeffnen($tipps)
    }
}

/// „Ziel ankündigen“ / „Tipps“ auf der Zielseite (Web zAnTile): lädt den Kopf des Ziels und zeigt `AnkuendigenKnopf`.
/// Einbau (Gemerkt-Bereich): `ZielAnkuendigenKnopf(zielId: z.id).labelStyle(RundBeschriftet())` neben „Teilen“.
struct ZielAnkuendigenKnopf: View {
    let zielId: String
    @State private var kopf: ReiseKopf?

    var body: some View {
        Group {
            if let kopf { AnkuendigenKnopf(reise: kopf) }
        }
        .task(id: zielId) {
            guard FirebaseStart.an, kopf == nil else { return }
            kopf = await TippsSeite.reiseKopf(zielId)
        }
    }
}

/// Kreise im Profil: eigene laufende Ankündigungen (Zahl neuer Tipps) bzw. Ankündigungen einer befreundeten Person an mich
struct AnkuendigungsKreise: View {
    let uid: String
    let ich: String
    @State private var bereich: StoryBereich?
    private var m: AnkuendigenModell { .shared }

    nonisolated struct Kreis: Identifiable { let id: String; let name: String; let neu: Int; let bereich: StoryBereich }

    /// true: nur die Kreise ohne eigene Zeile, eingebettet ganz links in die Highlights-Leiste wie Web
    /// (`anOwnCircles`/`anFriendCircles` in `.pfo-hls`; Ferdinand 16.12.: eine Zeile statt zwei)
    var inLeiste = false

    /// Gibt es Kreise? (Highlights-Leiste zeigt sich dann auch ohne Highlights)
    static func vorhanden(uid: String, ich: String) -> Bool { !AnkuendigungsKreise(uid: uid, ich: ich).eintraege.isEmpty }

    private var eintraege: [Kreis] {
        if uid == ich {
            return m.eigene.filter { $0.aktiv(heute: m.heute) }.sorted { $0.um > $1.um }
                .map { Kreis(id: $0.id, name: $0.kurzname, neu: m.neueTipps($0.id), bereich: .tipps($0.id)) }
        }
        return m.eingangListe().filter { $0.von == uid }
            .map { Kreis(id: $0.schluessel, name: $0.kurzname, neu: 0, bereich: .ansehen($0.schluessel)) }
    }

    var body: some View {
        let l = eintraege
        Group {
            if inLeiste {
                // leer: Abstand der Leiste nicht doppelt
                HStack(alignment: .top, spacing: 14) { kreise(l) }.padding(.trailing, l.isEmpty ? -14 : 0)
            } else if !l.isEmpty {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 14) { kreise(l) }
                    .padding(.vertical, 2)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
            }
        }
        .task(id: ich) { m.starten(ich: ich) }
        .ankuendigungOeffnen($bereich)
    }

    @ViewBuilder private func kreise(_ l: [Kreis]) -> some View {
                        ForEach(l) { e in
                            Button { bereich = e.bereich } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: "airplane")
                                        .font(.system(size: 22, weight: .regular))
                                        .foregroundStyle(Farbe.akzent)
                                        .frame(width: 64, height: 64)
                                        .background(Circle().fill(Farbe.feld))
                                        .padding(3)
                                        .overlay(Circle().stroke(Farbe.akzent.opacity(0.6), lineWidth: 1.5))
                                        .overlay(alignment: .bottomTrailing) {
                                            Image(systemName: "calendar").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                                                .frame(width: 20, height: 20).akzentFlaeche(Circle())
                                        }
                                        .overlay(alignment: .topTrailing) {
                                            if e.neu > 0 {
                                                Text("\(e.neu)").font(.caption2.bold()).foregroundStyle(.white)
                                                    .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(Farbe.loeschen, in: Capsule())
                                            }
                                        }
                                    Text(e.name).font(.system(size: 11.5)).foregroundStyle(Farbe.text).lineLimit(1).frame(width: 72)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(uid == ich ? "Deine Ankündigung \(e.name)\(e.neu > 0 ? ", \(e.neu) neue Tipps" : "")" : "Ankündigung \(e.name)")
                        }
    }
}

/// „Freunde planen“ oben im Entdecken: aktive Ankündigungen an mich mit „Tipp schicken“
struct FreundePlanenLeiste: View {
    let ich: String
    /// true = nur Freunde („Freunde planen“), false = nur Abos („Geplant“), nil = alle
    var nurFreunde: Bool? = true
    @State private var bereich: StoryBereich?
    private var m: AnkuendigenModell { .shared }

    var body: some View {
        let l = m.eingangListe(nurFreunde: nurFreunde)
        Group {
            if !l.isEmpty {
                // Web anDcHTML: Überschrift klein und grau mit Anzahl rechts, Karten mit Bild oben, Ziel, Name · Zeitraum, „Tipp schicken“
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(nurFreunde == false ? "Geplant" : "Freunde planen").font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.leise)
                        Spacer()
                        Text("\(l.count)").font(.subheadline).foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 16)
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {
                            ForEach(l) { x in
                                VStack(alignment: .leading, spacing: 10) {
                                    Button { bereich = .ansehen(x.schluessel) } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ProfilBild(uid: x.von, groesse: 34)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(x.ziel).font(.headline).foregroundStyle(Farbe.text).lineLimit(1)
                                                Text((ProfilLader.shared.name(x.von).isEmpty ? x.name : ProfilLader.shared.name(x.von)) + " · " + Ankuendigen.wann(x.start, x.ende))
                                                    .font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(1)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    Button { bereich = .tippSchicken(x.schluessel) } label: {
                                        Label("Tipp schicken", systemImage: "lightbulb").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                }
                                .padding(12)
                                .frame(width: 176, alignment: .leading)
                                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollGrundAus()
                    .scrollIndicators(.hidden)
                }
            }
        }
        .task(id: ich) { m.starten(ich: ich) }
        .ankuendigungOeffnen($bereich)
    }
}

extension View {
    /// öffnet Tipps-Eingang bzw. „Tipp schicken“ als Bereich von unten
    func ankuendigungOeffnen(_ bereich: Binding<StoryBereich?>) -> some View {
        sheet(item: bereich) { b in
            switch b {
            case .tipps(let p): TippsSeite(pid: p)
            case .tippSchicken(let k): TippSchicken(schluessel: k, direkt: true)
            case .ansehen(let k): TippSchicken(schluessel: k)
            case .gesehen(let s): StoryGesehenListe(ich: Auth.auth().currentUser?.uid ?? "", sid: s)
            case .highlight(let s): ZuHighlightBereich(ich: Auth.auth().currentUser?.uid ?? "", sid: s)
            }
        }
    }
}
