import SwiftUI
import FirebaseFirestore

/// Nutzungsbedingungen wie die Web-App (09n-melden.js, tosCheck): Konten mit Profil,
/// aber ohne `profiles/{uid}.tos >= Version`, bestätigen einmal, bevor sie die App nutzen.
enum Recht {
    static let version = 1   // = TOSV der Web-App
    static let basis = "https://ferdinand-cloud.github.io/Reiseplanung/recht/"
    static func adresse(_ seite: String) -> URL { URL(string: basis + seite + ".html")! }
    static var nutzungsbedingungen: URL { adresse("nutzungsbedingungen") }
    static var datenschutz: URL { adresse("datenschutz") }
    static var impressum: URL { adresse("impressum") }

    /// Muss die Person noch zustimmen? Wie die Web-App nur bei Profil mit Namen.
    static func zustimmungNoetig(profil: [String: Any]?) -> Bool {
        guard let p = profil, let name = p["name"] as? String, !name.isEmpty else { return false }
        let tos = (p["tos"] as? NSNumber)?.intValue ?? 0
        return tos < version
    }
}

@Observable
final class NutzungsbedingungenModell {
    private(set) var noetig = false
    private(set) var speichert = false
    var fehler: String?
    @ObservationIgnored nonisolated(unsafe) private var lauscher: ListenerRegistration?
    @ObservationIgnored private var uid: String?

    func beobachten(uid: String) {
        guard self.uid != uid else { return }
        lauscher?.remove()
        self.uid = uid
        lauscher = Firestore.firestore().collection("profiles").document(uid)
            .addSnapshotListener { [weak self] schnapp, _ in
                guard let self else { return }
                self.noetig = Recht.zustimmungNoetig(profil: schnapp?.data())
            }
    }

    func zustimmen() async {
        guard !Beispielschutz.an else { return }
        guard let uid else { return }
        speichert = true
        defer { speichert = false }
        do {
            try await Firestore.firestore().collection("profiles").document(uid).setData(
                ["tos": Recht.version, "tosAt": Int64(Date().timeIntervalSince1970 * 1000)],
                merge: true)
            noetig = false
        } catch {
            fehler = "Speichern fehlgeschlagen. Bitte noch einmal versuchen."
        }
    }

    deinit { lauscher?.remove() }
}

struct NutzungsbedingungenAnsicht: View {
    @Bindable var modell: NutzungsbedingungenModell

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "hand.raised")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Farbe.akzent)
            Text("Nutzungsbedingungen")
                .font(.title2.weight(.semibold))
            Text("Damit sich alle wohlfühlen: Keine Beleidigungen, Belästigung, Hass, Gewalt oder anstößigen Inhalte – wer dagegen verstößt, wird entfernt. Inhalte kannst du melden, Personen blockieren.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Link("Bedingungen lesen", destination: Recht.nutzungsbedingungen)
            Spacer()
            if let f = modell.fehler {
                Text(f).font(.footnote).foregroundStyle(Farbe.loeschen)
            }
            Button {
                Task { await modell.zustimmen() }
            } label: {
                Text("Zustimmen").frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .disabled(modell.speichert)
        }
        .padding(24)
        .interactiveDismissDisabled()
    }
}
