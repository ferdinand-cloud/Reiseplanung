import SwiftUI
import AudioToolbox

// Zuständig: Thread „Eigenen Mitteilungston mit Esel-IA bauen“ (25.12.2026, Zweig iphone/push-ton).
// Eigener Ton für Push-Mitteilungen. iOS lässt Apps keinen Ton in den iPhone-Einstellungen wählen, nur an/aus.
// Deshalb bringt die App ihre Töne selbst mit (apple/Yovamo/Toene/, Apple: caf, Linear PCM/IMA4, unter 30 s) und der
// Server setzt aps.sound je Gerät (functions/lib/apns-logik.js › TOENE, Feld push/{uid}/ios/{kennung}.ton, Regeln (28)).
// Standard ist der Esel „I-A“ (Ferdinand 24.12.2026: „vorausgewählt als Standard“). Herzen kommen weiter ohne Ton.
// Je Chat: Chat-Info › Mitteilungston (ChatTonSeite, chcfg/{uid}/c/{chat}.ton) geht vor dem Ton des Geräts.
// Wal, Drache, Biber (Ferdinand 25.12.2026 02:09 per Karte): aus echten CC0-/gemeinfreien Aufnahmen geschnitten,
// Quellen und Schnitt in tools/toene/QUELLEN.md.
// Quelle des Esels: Freesound 157763 „A donkey is braying in his enclosure, in south of France“ von Felix Blume, CC0.

nonisolated enum MitteilungsTon: String, CaseIterable, Identifiable {
    case esel
    case wal
    case drache
    case biber
    case std

    var id: String { rawValue }
    static let standard: MitteilungsTon = .esel
    private static let schluessel = "rp-ton"

    var name: String {
        switch self {
        case .esel: "Esel „I-A“"
        case .wal: "Wal"
        case .drache: "Drache"
        case .biber: "Biber"
        case .std: "iPhone-Standard"
        }
    }

    var unter: String {
        switch self {
        case .esel: "Standard in Yovamo"
        case .wal: "Buckelwal-Gesang"
        case .drache: "Brüllen und Feuerstoß"
        case .biber: "Nagen und Platsch"
        case .std: "Der übliche Ton des iPhones"
        }
    }

    var symbol: String {
        switch self {
        case .esel, .wal, .drache, .biber: "music.note"
        case .std: "bell"
        }
    }

    /// Datei im App-Bundle (nil = Ton des Systems)
    var datei: String? { self == .std ? nil : rawValue + ".caf" }

    static var gewaehlt: MitteilungsTon {
        get { UserDefaults.standard.string(forKey: schluessel).flatMap(MitteilungsTon.init(rawValue:)) ?? standard }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: schluessel) }
    }
}

/// Probe beim Antippen (Systemton-Weg wie die Mitteilung selbst, folgt dem Stummschalter)
@MainActor
enum TonProbe {
    private static var ids: [String: SystemSoundID] = [:]

    static func spielen(_ t: MitteilungsTon) {
        guard let datei = t.datei else { AudioServicesPlayAlertSound(1007); return }   // 1007 = „Tri-tone“, iOS-Standard
        if let id = ids[datei] { AudioServicesPlayAlertSound(id); return }
        let teile = datei.split(separator: ".")
        guard teile.count == 2, let url = Bundle.main.url(forResource: String(teile[0]), withExtension: String(teile[1])) else { return }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return }
        ids[datei] = id
        AudioServicesPlayAlertSound(id)
    }
}

/// Chat-Info › Mitteilungston: eigener Ton für diesen Chat (chcfg/{uid}/c/{chat}.ton, geht vor dem Gerät; leer = wie eingestellt)
struct ChatTonSeite: View {
    let modell: ChatModell
    let cid: String

    var body: some View {
        let wahl = modell.chat(cid).map { modell.einstellung($0).ton } ?? ""
        List {
            Section {
                zeile(titel: "Wie in den Einstellungen", unter: MitteilungsTon.gewaehlt.name, symbol: "gearshape", gewaehlt: wahl.isEmpty, id: "chatton-standard") {
                    modell.einstellen(cid, ["ton": nil])
                    TonProbe.spielen(MitteilungsTon.gewaehlt)
                }
            }
            Section {
                ForEach(MitteilungsTon.allCases) { t in
                    zeile(titel: t.name, unter: t.unter, symbol: t.symbol, gewaehlt: wahl == t.rawValue, id: "chatton-" + t.rawValue) {
                        modell.einstellen(cid, ["ton": t.rawValue])
                        TonProbe.spielen(t)
                    }
                }
            } footer: {
                Text("Gilt für Push-Mitteilungen aus diesem Chat auf allen deinen iPhones. Antippen spielt den Ton.")
            }
        }
        .navigationTitle("Mitteilungston")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func zeile(titel: String, unter: String, symbol: String, gewaehlt: Bool, id: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 10) {
                EinstellungsZeile(titel: titel, symbol: symbol, unter: unter)
                Spacer(minLength: 4)
                if gewaehlt {
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.akzent)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(gewaehlt ? .isSelected : [])
    }
}

extension MitteilungsTon {
    /// Anzeige für die Chat-Info: eigener Ton des Chats oder „Standard“
    static func chatName(_ ton: String) -> String { MitteilungsTon(rawValue: ton)?.name ?? "Standard" }
}

/// Einstellungen › Mitteilungen › Ton: Auswahl mit Haken, Antippen spielt den Ton und speichert ihn fürs Gerät
struct MitteilungsTonZeilen: View {
    @State private var wahl = MitteilungsTon.gewaehlt

    var body: some View {
        ForEach(MitteilungsTon.allCases) { t in
            Button {
                wahl = t
                MitteilungsTon.gewaehlt = t
                TonProbe.spielen(t)
                PushGeraet.shared.tonGeaendert()
            } label: {
                HStack(spacing: 10) {
                    EinstellungsZeile(titel: t.name, symbol: t.symbol, unter: t.unter)
                    Spacer(minLength: 4)
                    if wahl == t {
                        Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.akzent)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ton-" + t.rawValue)
            .accessibilityAddTraits(wahl == t ? .isSelected : [])
        }
    }
}
