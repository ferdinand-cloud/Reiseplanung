import SwiftUI
import UIKit
import YovamoKern

/// Lage des Verlaufs für den Tastatur-Anker: sichtbare Höhe (Fläche minus Ränder oben/unten) und Abstand bis zum Ende
struct VerlaufUnten: Equatable {
    var sichtbar: CGFloat
    var rest: CGFloat
}

/// Tastatur auf im Chat: Verlauf fährt mit, die neueste Nachricht bleibt über der Eingabe (Ferdinand 25.12.2026,
/// Regel in Kern `ChatTastaturAnker`). Wirkt direkt auf die UIScrollView hinter dem Verlauf (wie „Nach unten“,
/// `NachUntenGleiter`) mit Dauer und Kurve der Tastatur, damit Verlauf und Tastatur in EINER Bewegung hochfahren
/// (BEWEGUNG.md Block 5 Nr. 2). Klasse statt Zustandswert: kein Neuzeichnen je Scrollschritt.
///
/// Nachgestellt auf GitHub (iOS-26-Simulator, Lauf 51725287345): langer Verlauf, Tastatur auf → 548/549 hinter Feld und
/// Tastatur, „Nach unten“ erscheint; auf dem Mac (iOS 27) hielt iOS das Ende selbst. Je nach iOS-Version wird die sichtbare
/// Fläche über den unteren Rand ODER über die Größe der Fläche kleiner – darum zählt hier nur die sichtbare Höhe. Zusätzlich
/// prüft der Folger nach dem Ende der Tastaturbewegung noch einmal (`keyboardDidShow`): stand der Verlauf vorher unten und
/// steht jetzt nicht mehr dort (SwiftUI kann eine eigene Stelle nachträglich setzen), einmal kurz ans Ende.
@MainActor
final class TastaturFolger {
    private weak var svGemeldet: UIScrollView?
    /// Ablage der UIScrollView aus dem Verlauf (`RollFinder`): auch vor der ersten Geometrie-Meldung verfügbar
    var flaeche: RollFlaeche?
    private var sv: UIScrollView? { svGemeldet ?? flaeche?.scroll }
    private var aktiv = true
    /// Abstand zum Ende, zuletzt gemessen, als sich die sichtbare Höhe NICHT geändert hat (also vor der Tastatur)
    private var restRuhig: CGFloat = 0
    /// Abstand zum Ende, zuletzt gemeldet (für den Fall ohne gefundene UIScrollView)
    private var restJetzt: CGFloat = 0
    /// beim Öffnen der Tastatur unten gewesen → nach der Bewegung sicher ans Ende
    private var unten: Date?
    private var nachpruefen: Task<Void, Never>?
    /// bis hierhin unten festhalten: war der Verlauf beim Öffnen der Tastatur unten und wächst danach der Inhalt (Bild lädt
    /// nach, Höhe ändert sich), bleibt das Ende über dem Feld (Koordinator 25.12.2026, Punkt 1)
    private var festBis: Date?
    /// ans Ende über SwiftUI (`ScrollPosition.scrollTo(edge: .bottom)`): eine nur über UIKit gesetzte Stelle kann SwiftUI beim
    /// nächsten Layout durch seine eigene ersetzen (GitHub iOS 26: zweites Öffnen der Tastatur blieb stehen)
    var ansEnde: (() -> Void)?

    init() {
        TastaturTakt.shared.beimOeffnen.append { [weak self] in self?.tastaturKommt() }
        TastaturTakt.shared.nachOeffnen.append { [weak self] in self?.tastaturDa() }
        TastaturTakt.shared.beimSchliessen.append { [weak self] in self?.tastaturGeht() }
    }

    /// Geometrie des Verlaufs hat sich geändert (onScrollGeometryChange)
    func geaendert(_ alt: VerlaufUnten, _ neu: VerlaufUnten, sv: UIScrollView?, aktiv: Bool) {
        if let sv { svGemeldet = sv }
        self.aktiv = aktiv
        restJetzt = neu.rest
        let kleiner = alt.sichtbar - neu.sichtbar
        if abs(kleiner) < 0.5 {
            restRuhig = neu.rest
            festhalten(alt, neu)
            return
        }
        guard aktiv, let sv = sv ?? self.sv, !sv.isTracking, kleiner > 0, alt.sichtbar > 0 else {
            TastaturProtokoll.neu("g \(Int(alt.sichtbar))→\(Int(neu.sichtbar)) rest \(Int(alt.rest))→\(Int(neu.rest)) übersprungen")
            return
        }
        let y = sv.contentOffset.y, ende = NachUntenGleiter.ende(sv)
        let z = ChatTastaturAnker.ziel(y: y, ende: ende, restVorher: alt.rest, zuwachs: kleiner)
        TastaturProtokoll.neu("g \(Int(alt.sichtbar))→\(Int(neu.sichtbar)) rest \(Int(alt.rest))→\(Int(neu.rest)) y \(Int(y)) ende \(Int(ende)) z \(z.map { String(Int($0)) } ?? "-")")
        guard let z else { return }
        gleiten(sv, nach: z, dauer: TastaturTakt.shared.dauer)
    }

    private func tastaturKommt() {
        nachpruefen?.cancel()
        // Abstand zum Ende direkt an der UIScrollView messen: jetzt hat die Tastatur den Verlauf noch nicht verändert
        let rest = sv.map { NachUntenGleiter.ende($0) - $0.contentOffset.y } ?? restRuhig
        unten = aktiv && min(rest, restRuhig) <= ChatTastaturAnker.nahAmEnde ? Date() : nil
        TastaturProtokoll.neu("k rest \(Int(rest)) ruhig \(Int(restRuhig)) unten \(unten != nil)")
    }

    private func tastaturGeht() {
        nachpruefen?.cancel()
        unten = nil
        festBis = nil
    }

    /// Ende rückt nach der Tastatur weg (Inhalt wuchs, Fläche gleich), Verlauf stand unten und der Finger ist nicht dran → ans Ende
    private func festhalten(_ alt: VerlaufUnten, _ neu: VerlaufUnten) {
        guard let bis = festBis else { return }
        guard Date() < bis, aktiv else { festBis = nil; return }
        if let sv, sv.isTracking || sv.isDecelerating { festBis = nil; return }
        guard alt.rest <= 2, neu.rest > 2 else { return }
        TastaturProtokoll.neu("f rest \(Int(alt.rest))→\(Int(neu.rest))")
        ansEnde?()
    }

    /// Tastatur steht: stand der Verlauf vorher unten, jetzt und kurz danach (SwiftUI setzt seine Stelle teils später)
    /// noch einmal ans Ende
    private func tastaturDa() {
        guard let t = unten, Date().timeIntervalSince(t) < 2 else { return }
        unten = nil
        festBis = Date().addingTimeInterval(3)
        nachpruefen?.cancel()
        nachpruefen = Task { @MainActor [weak self] in
            // sofort, nach 0,35 s und nach 0,8 s
            for (i, warten) in [0, 350, 450].enumerated() {
                if warten > 0 { try? await Task.sleep(for: .milliseconds(warten)) }
                guard !Task.isCancelled, let self else { return }
                self.ansEndeFalls("d\(i)")
            }
        }
    }

    private func ansEndeFalls(_ wann: String) {
        guard aktiv else { return }
        // UIScrollView (noch) nicht gefunden, z. B. Chat gerade erst geöffnet: nach der gemeldeten Geometrie über SwiftUI ans Ende
        guard let sv else {
            TastaturProtokoll.neu("\(wann) ohne UIScrollView rest \(Int(restJetzt))")
            if restJetzt > 2 { ansEnde?() }
            return
        }
        guard !sv.isTracking else { return }
        let ende = NachUntenGleiter.ende(sv), y = sv.contentOffset.y
        TastaturProtokoll.neu("\(wann) y \(Int(y)) ende \(Int(ende))")
        guard ende - y > 2 else { return }
        if let ansEnde { ansEnde() } else { gleiten(sv, nach: ende, dauer: 0.2) }
    }

    private func gleiten(_ sv: UIScrollView, nach z: CGFloat, dauer: Double) {
        sv.stopScrollingAndZooming()
        UIView.animate(withDuration: dauer, delay: 0,
                       options: [UIView.AnimationOptions(rawValue: TastaturTakt.shared.kurve << 16), .beginFromCurrentState, .allowUserInteraction]) {
            sv.contentOffset.y = z
        }
    }
}

/// Ablauf des Tastatur-Ankers: für die Oberflächentests (`-vorschau`, unsichtbar, Kennung „tastatur-protokoll“) und am echten
/// iPhone per „/kbdiag“ im Chat (Koordinator 25.12.2026, wie die Web-App): von Haus aus aus, nur auf dem Gerät, Knopf
/// „Kopieren“. Aufgezeichnet werden nur Maße, Zeiten, iOS-Version und Gerätemodell – keine Namen, keine Nachrichtentexte.
@MainActor @Observable
final class TastaturProtokoll {
    static let shared = TastaturProtokoll()
    static let vorschau = ProcessInfo.processInfo.arguments.contains("-vorschau")
    private static let schluessel = "rp-kbdiag"
    /// am Gerät eingeschaltet (/kbdiag)
    private(set) var geraet = UserDefaults.standard.bool(forKey: TastaturProtokoll.schluessel)
    var text = ""
    @ObservationIgnored private var start = Date()
    var sichtbar: Bool { Self.vorschau || geraet }
    static var an: Bool { vorschau || shared.geraet }

    static func umschalten() {
        shared.geraet.toggle()
        UserDefaults.standard.set(shared.geraet, forKey: schluessel)
        shared.text = ""
        if shared.geraet { shared.kopfzeile() }
    }

    private func kopfzeile() {
        start = Date()
        var u = utsname()
        uname(&u)
        let modell = withUnsafeBytes(of: &u.machine) { b in String(decoding: b.prefix { $0 != 0 }, as: UTF8.self) }
        text = "iOS \(UIDevice.current.systemVersion) · \(modell)"
    }

    static func neu(_ zeile: String) {
        guard an else { return }
        let s = shared
        if s.text.isEmpty && s.geraet { s.kopfzeile() }
        let ms = Int(Date().timeIntervalSince(s.start) * 1000)
        let z = s.text.split(separator: "|").map(String.init)
        // Kopfzeile bleibt, dahinter die letzten Zeilen
        let behalten = s.geraet ? 80 : 24
        let rest = z.dropFirst(s.geraet ? 1 : 0).suffix(behalten)
        s.text = ((s.geraet ? Array(z.prefix(1)) : []) + rest + ["\(ms) \(zeile)"]).joined(separator: "|")
    }
}

/// Protokoll-Anzeige: in der Vorschau unsichtbar (für die Tests), am Gerät (/kbdiag) eine kleine Kapsel mit „Kopieren“
struct TastaturProtokollText: View {
    @State private var p = TastaturProtokoll.shared
    @State private var kopiert = false
    var body: some View {
        if p.geraet && !TastaturProtokoll.vorschau {
            HStack(spacing: 8) {
                Text("Tastatur-Protokoll · \(p.text.split(separator: "|").count) Zeilen")
                    .font(.caption2)
                Button(kopiert ? "Kopiert" : "Kopieren") {
                    UIPasteboard.general.string = p.text.replacingOccurrences(of: "|", with: "\n")
                    kopiert = true
                }
                .font(.caption2.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .padding(.top, 60)
            .padding(.leading, 12)
        } else {
            Text(p.text.isEmpty ? "-" : p.text)
                .font(.system(size: 1))
                .foregroundStyle(.clear)
                .frame(width: 2, height: 2)
                .allowsHitTesting(false)
                .accessibilityIdentifier("tastatur-protokoll")
        }
    }
}
/// Tastatur-Meldungen von iOS für die ganze App: Dauer/Kurve (meist 0,25 s, Kurve 7 = Tastaturkurve) und Rückrufe
/// beim Öffnen (`keyboardWillShow`) und nach dem Öffnen (`keyboardDidShow`).
@MainActor
final class TastaturTakt {
    static let shared = TastaturTakt()
    private(set) var dauer: Double = 0.25
    private(set) var kurve: UInt = 7
    var beimOeffnen: [() -> Void] = []
    var nachOeffnen: [() -> Void] = []
    var beimSchliessen: [() -> Void] = []
    private var beobachter: [NSObjectProtocol] = []

    private init() {
        let nc = NotificationCenter.default
        beobachter.append(nc.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] n in
            let d = (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
            let k = (n.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.uintValue
            MainActor.assumeIsolated {
                if let d, d > 0 { self?.dauer = d }
                if let k { self?.kurve = k }
                self?.beimOeffnen.forEach { $0() }
            }
        })
        beobachter.append(nc.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.nachOeffnen.forEach { $0() } }
        })
        beobachter.append(nc.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.beimSchliessen.forEach { $0() } }
        })
    }
}

