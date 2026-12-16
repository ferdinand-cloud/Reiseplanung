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

/// Zeile einer Reise wie Web `tripsPageHTML`: Name, darunter Status („Aktuell“ in Akzent, sonst grau) · Zeitraum ·
/// „mit n Personen“ · „du beobachtest“ · offene Einladungen
struct ReiseZeile: View {
    let reise: ReiseKopf
    let uid: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(reise.name.isEmpty ? "Ohne Namen" : reise.name)
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(Farbe.text)
            (Text(statusText).fontWeight(.semibold).foregroundStyle(status == .jetzt ? Farbe.akzent : Farbe.leise) // Web `.tst` 600
             + Text(rest).foregroundStyle(Farbe.leise))
                .font(.system(size: 13.5))
                .lineLimit(1)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var status: ReiseKopf.Status { reise.status(heute: heuteSchluessel()) }

    /// Web `TSTAT`
    private var statusText: String {
        switch status {
        case .jetzt: "Aktuell"
        case .geplant: "In Planung"
        case .option: "Option"
        case .vorbei: "Abgeschlossen"
        }
    }

    private var rest: String {
        var teile: [String] = []
        if status != .option {
            if let z = Zeitraum.text(start: reise.start, ende: reise.ende) { teile.append(z) }
            else if let u = reise.ungefaehr { teile.append(u) }
        }
        let n = reise.mitglieder.count
        if n > 1 { teile.append("mit \(n - 1) " + (n == 2 ? "Person" : "Personen")) }
        if reise.istBeobachter(uid) { teile.append("du beobachtest") }
        let e = reise.einladungen.count
        if e > 0 { teile.append("\(e) " + (e == 1 ? "Einladung offen" : "Einladungen offen")) }
        return teile.map { " · " + $0 }.joined()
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
