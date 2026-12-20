import SwiftUI
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Bausteine des Entdecken-Reels wie die Web-App (06-kommentare-entdecken.js dcSideHTML/dcRatings).

/// Symbol der rechten Spalte im Reel (`.dc-sb`): weißes Liniensymbol, Zahl darunter
struct SeitenSymbol: View {
    let symbol: String
    let zahl: String?
    let an: Bool

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: 25, weight: .regular))
                .foregroundStyle(an ? Color(hex: 0xFF3B30) : .white)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: an)
                .frame(width: 44, height: 34)
            if let zahl, !zahl.isEmpty {
                Text(zahl).font(.system(size: 12.5, weight: .semibold)).monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 5, y: 1)
        .contentShape(.rect)
    }
}

/// Bewertungen und Kommentare zu einem Vorschlag wie `dcRatings`: Durchschnitt, Verteilung, Gefällt mir/gemerkt,
/// darunter jede Empfehlung mit Bewertung, Notiz und Kommentaren
struct BewertungenBlatt: View {
    let v: Vorschlag
    private var spots: SpotModell { .shared }

    var body: some View {
        let alle = [v.beitrag] + v.auch
        let schnitt = Bewertung.durchschnitt(alle.map(\.bewertung))
        let s = spots.stand(v.beitrag)
        VStack(spacing: 0) {
            BereichKopf(titel: v.beitrag.name.isEmpty ? "Bewertungen" : v.beitrag.name)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(alignment: .leading, spacing: 3) {
                            if let a = schnitt, let n = Bewertung.name(a.code) {
                                Text("Durchschnitt").font(.system(size: 12)).foregroundStyle(Farbe.leise)
                                Text("Ø \(n)").font(.system(size: 20, weight: .bold)).foregroundStyle(Color(hex: Bewertung.farbe(a.code) ?? 0))
                                Text(a.anzahl == 1 ? "1 Bewertung" : "\(a.anzahl) Bewertungen").font(.system(size: 12)).foregroundStyle(Farbe.leise)
                            } else {
                                Text("Noch keine Bewertung").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                            }
                        }
                        .frame(width: 120, alignment: .leading)
                        verteilung(alle, gesamt: schnitt?.anzahl ?? 0)
                    }
                    HStack(spacing: 14) {
                        Label("\(s.likes ?? 0)", systemImage: "heart")
                        Label("\(s.adds ?? 0)× gemerkt", systemImage: "bookmark")
                    }
                    .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    ForEach(alle, id: \.id) { b in eintrag(b) }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
            .weicheKante()
        }
    }

    private func verteilung(_ alle: [Beitrag], gesamt: Int) -> some View {
        VStack(spacing: 4) {
            ForEach(Bewertung.stufen, id: \.code) { st in
                let c = alle.filter { $0.bewertung == st.code }.count
                HStack(spacing: 6) {
                    Text(st.name).font(.system(size: 11)).foregroundStyle(Farbe.leise).frame(width: 74, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(Farbe.feld)
                            .overlay(alignment: .leading) {
                                Capsule().fill(Color(hex: Bewertung.farbe(st.code) ?? 0))
                                    .frame(width: gesamt > 0 ? g.size.width * CGFloat(c) / CGFloat(gesamt) : 0)
                            }
                    }
                    .frame(height: 6)
                    Text(c > 0 ? "\(c)" : "").font(.system(size: 11)).foregroundStyle(Farbe.leise).frame(width: 14)
                }
            }
        }
    }

    private func eintrag(_ b: Beitrag) -> some View {
        let name = ProfilLader.shared.name(b.von)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                    ProfilBild(uid: b.von, groesse: 28)
                    Text("@\(name.isEmpty ? "Freund" : name)").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Farbe.text)
                    if let r = Bewertung.name(b.bewertung) {
                        Text(r).font(.system(size: 13, weight: .medium)).foregroundStyle(Color(hex: Bewertung.farbe(b.bewertung) ?? 0))
                    } else {
                        Text("ohne Bewertung").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                    if b.highlight { Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Farbe.akzent) }
            }
            Text([b.roh["by"] != nil ? "öffentlich" : "Freund", b.reise, Self.monat(b.um)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.system(size: 12)).foregroundStyle(Farbe.leise)
            if let n = b.notiz { Text("„\(n)“").font(.system(size: 14.5)).foregroundStyle(Farbe.text) }
            ForEach(Array((b.roh["cm"]?.liste ?? []).enumerated()), id: \.offset) { _, c in
                let wer = c["name"]?.text ?? ""
                Text("\(Image(systemName: "bubble.left")) \(Text(wer.isEmpty ? "" : "@\(wer) ").bold())\(c["text"]?.text ?? "")")
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.text)
            }
        }
    }

    static func monat(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.month(.abbreviated).year().locale(Locale(identifier: "de_DE")))
    }
}
