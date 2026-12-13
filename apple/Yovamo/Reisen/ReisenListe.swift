import SwiftUI
import YovamoKern

/// Liste der eigenen Reisen (nur lesen) als Inseln – vorerst Inhalt des Profils.
struct ReisenListe: View {
    let uid: String
    let modell: ReisenModell
    @Environment(KontoModell.self) private var konto

    var body: some View {
        NavigationStack {
            Group {
                if modell.laedt && modell.reisen.isEmpty {
                    ProgressView()
                } else if let f = modell.fehler {
                    ContentUnavailableView("Fehler", systemImage: "exclamationmark.triangle", description: Text(f))
                } else if modell.reisen.isEmpty {
                    ContentUnavailableView("Noch keine Reise", systemImage: "suitcase",
                                           description: Text("Lege deine erste Reise vorerst in der Web-App an."))
                } else {
                    List(modell.reisen) { reise in
                        NavigationLink(value: reise) {
                            ReiseZeile(reise: reise, uid: uid)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .navigationDestination(for: ReiseKopf.self) { kopf in
                        ReiseAnsicht(kopf: kopf, uid: uid)
                    }
                }
            }
            .navigationTitle("Profil")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let mail = konto.email { Text(mail) }
                        Button("Abmelden", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            konto.abmelden()
                        }
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                    .accessibilityLabel("Konto")
                }
            }
        }
    }
}

struct ReiseZeile: View {
    let reise: ReiseKopf
    let uid: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Farbe.leise)
                .frame(width: 34, height: 34)
                .background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(reise.name.isEmpty ? "Ohne Namen" : reise.name)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                Text(zweiteZeile)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Farbe.leise)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if reise.status(heute: heuteSchluessel()) == .jetzt {
                Text("Jetzt")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Farbe.akzent, in: Capsule())
            }
        }
        .padding(.vertical, 2)
    }

    private var symbol: String {
        reise.istBeobachter(uid) ? "eye" : "suitcase"
    }

    private var zweiteZeile: String {
        var teile: [String] = []
        if let z = Zeitraum.text(start: reise.start, ende: reise.ende) { teile.append(z) }
        else if let u = reise.ungefaehr { teile.append(u) }
        if reise.ziele.count > 1 { teile.append(reise.ziele.joined(separator: " · ")) }
        if reise.status(heute: heuteSchluessel()) == .option { teile.append("Option") }
        return teile.isEmpty ? "Kein Zeitraum" : teile.joined(separator: " · ")
    }
}

enum Zeitraum {
    private static let ein: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func text(start: String, ende: String) -> String? {
        guard let a = ein.date(from: start), let b = ein.date(from: ende) else { return nil }
        // wie `rangeLabel` der Web-App: „11.–16. Dez.“, über Monatsgrenzen „30.11.–2.12.“
        var k = Calendar(identifier: .gregorian); k.timeZone = ein.timeZone   // gleiche Zone wie beim Einlesen
        let x = k.dateComponents([.day, .month], from: a), y = k.dateComponents([.day, .month], from: b)
        let mon = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]
        if x.month == y.month { return "\(x.day ?? 0).–\(y.day ?? 0). \(mon[((y.month ?? 1) - 1)])." }
        return "\(x.day ?? 0).\(x.month ?? 0).–\(y.day ?? 0).\(y.month ?? 0)."
    }
}
