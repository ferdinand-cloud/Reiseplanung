import SwiftUI
import AudioToolbox

// Zuständig: Thread „Eigenen Mitteilungston mit Esel-IA bauen“ (25.12.2026, Zweig iphone/push-ton).
// Eigener Ton für Push-Mitteilungen. iOS lässt Apps keinen Ton in den iPhone-Einstellungen wählen, nur an/aus.
// Deshalb bringt die App ihre Töne selbst mit (apple/Yovamo/Toene/, Apple: caf, Linear PCM/IMA4, unter 30 s) und der
// Server setzt aps.sound je Gerät (functions/lib/apns-logik.js › TOENE, Feld push/{uid}/ios/{kennung}.ton, Regeln (28)).
// Standard ist der Esel „I-A“ (Ferdinand 24.12.2026: „vorausgewählt als Standard“). Herzen kommen weiter ohne Ton.
// Quelle des Esels: Freesound 157763 „A donkey is braying in his enclosure, in south of France“ von Felix Blume, CC0.

nonisolated enum MitteilungsTon: String, CaseIterable, Identifiable {
    case esel
    case std

    var id: String { rawValue }
    static let standard: MitteilungsTon = .esel
    private static let schluessel = "rp-ton"

    var name: String {
        switch self {
        case .esel: "Esel „I-A“"
        case .std: "iPhone-Standard"
        }
    }

    var unter: String {
        switch self {
        case .esel: "Standard in Yovamo"
        case .std: "Der übliche Ton des iPhones"
        }
    }

    var symbol: String {
        switch self {
        case .esel: "music.note"
        case .std: "bell"
        }
    }

    /// Datei im App-Bundle (nil = Ton des Systems)
    var datei: String? { self == .esel ? "esel.caf" : nil }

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
