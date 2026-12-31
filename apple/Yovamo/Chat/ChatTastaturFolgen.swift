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
    /// Abstand zum Ende laut UIScrollView, zuletzt in Ruhe gemessen (SwiftUI-Ränder weichen davon ab: GitHub iOS 26 meldete
    /// 201 pt Rest, während die letzte Nachricht direkt über dem Feld stand)
    private var restUIKitRuhig: CGFloat = 0
    /// Stelle (contentOffset) in Ruhe: weiter oben im Verlauf fährt genau sie um die Tastaturhöhe mit
    private var yRuhig: CGFloat?
    /// erste ruhige Messung: Schrumpfen der Fläche gilt erst danach als Tastatur (beim Aufbau des Chats springen die Ränder)
    private var ruhigSeit: Date?
    /// Tastatur zuletzt aufgegangen (Meldung von iOS ODER schrumpfende Fläche – iOS 26 schickte beim zweiten Öffnen kein
    /// keyboardWillShow, GitHub-Protokoll 25.12.2026)
    private var offenSeit: Date?
    /// Verlauf stand beim letzten Öffnen unten und der Finger hat ihn seitdem nicht weggezogen: beim nächsten Öffnen wieder
    /// ans Ende, auch wenn das Schließen die Stelle ein Stück verschoben hat
    private var bleibtUnten = false
    private var nachpruefen: Task<Void, Never>?
    /// Chat dieses Verlaufs (für `NachrichtRahmen`)
    var cid = ""
    /// Oberkante der Eingabe: jetzt und zuletzt in Ruhe (vor der Tastatur)
    private var feld: CGFloat = 0
    private var feldRuhig: CGFloat = 0
    /// weiter oben im Verlauf: die Nachricht direkt über der Eingabe und ihr Abstand dazu, bevor die Tastatur kam
    private struct Halt { let id: String; let abstand: CGFloat; let seit: Date; var gefahren = false }
    private var halt: Halt?
    private var haltFrisch: Bool { halt.map { Date().timeIntervalSince($0.seit) < 1.5 } ?? false }
    /// bis hierhin unten festhalten: war der Verlauf beim Öffnen der Tastatur unten und wächst danach der Inhalt (Bild lädt
    /// nach, Höhe ändert sich), bleibt das Ende über dem Feld (Koordinator 25.12.2026, Punkt 1)
    private var festBis: Date?
    /// ans Ende über SwiftUI (`ScrollPosition.scrollTo(edge: .bottom)`), nur wenn die UIScrollView nicht gefunden ist –
    /// SwiftUI merkt sich „ganz unten“ und setzt es beim nächsten Öffnen mit doppeltem Tastaturrand neu (iOS 26.2)
    var ansEnde: (() -> Void)?

    init() {
        TastaturTakt.shared.beimOeffnen.append { [weak self] in self?.meldungKommt() }
        TastaturTakt.shared.nachOeffnen.append { [weak self] in self?.tastaturDa() }
        TastaturTakt.shared.beimSchliessen.append { [weak self] in self?.tastaturGeht() }
    }

    private func restUIKit(_ sv: UIScrollView) -> CGFloat { NachUntenGleiter.ende(sv) - sv.contentOffset.y }

    /// Oberkante der Eingabe (global). Nach unten = Tastatur zu, gleich die neue Ruhelage; nach oben erst, wenn der Verlauf ruhig ist
    func feldGemeldet(_ y: CGFloat) {
        feld = y
        if y > feldRuhig { feldRuhig = y }
    }

    /// Nachricht merken, deren Unterkante der Eingabe am nächsten steht
    private func haltMerken() {
        guard feldRuhig > 0 else { halt = nil; return }
        // schon verschobene Stelle herausrechnen: gemessen wird die Lage in Ruhe
        let versatz = sv.flatMap { s in yRuhig.map { s.contentOffset.y - $0 } } ?? 0
        let nah = NachrichtRahmen.im(cid).map { ($0.id, $0.rahmen.maxY + versatz - feldRuhig) }.min { abs($0.1) < abs($1.1) }
        halt = nah.map { Halt(id: $0.0, abstand: $0.1, seit: Date()) }
        TastaturProtokoll.neu("h \(halt?.id ?? "-") ab \(Int(halt?.abstand ?? 0)) feld \(Int(feldRuhig)) v \(Int(versatz))")
    }

    /// Tastatur steht: gemerkte Nachricht wieder auf ihren Abstand zur Eingabe bringen
    private func haltPruefen(_ wann: String) {
        guard aktiv, let h = halt, let sv else { return }
        guard !sv.isTracking, !sv.isDecelerating else { halt = nil; return }
        guard let r = NachrichtRahmen.im(cid).first(where: { $0.id == h.id }) else { TastaturProtokoll.neu("\(wann) Zeile fehlt"); return }
        let y = sv.contentOffset.y
        let d = ChatTastaturAnker.korrektur(unterkante: r.rahmen.maxY, eingabe: feld, abstand: h.abstand)
        TastaturProtokoll.neu("\(wann) y \(Int(y)) unten \(Int(r.rahmen.maxY)) feld \(Int(feld)) d \(d.map { String(Int($0)) } ?? "-")")
        guard let d else { return }
        gleiten(sv, nach: max(-sv.adjustedContentInset.top, min(NachUntenGleiter.ende(sv), y + CGFloat(d))), dauer: 0.2)
    }

    /// Geometrie des Verlaufs hat sich geändert (onScrollGeometryChange)
    func geaendert(_ alt: VerlaufUnten, _ neu: VerlaufUnten, sv: UIScrollView?, aktiv: Bool) {
        if let sv { svGemeldet = sv }
        self.aktiv = aktiv
        restJetzt = neu.rest
        let flaeche = sv ?? self.sv
        if let f = flaeche, f.isTracking, restUIKit(f) > ChatTastaturAnker.nahAmEnde { bleibtUnten = false }
        if let f = flaeche, f.isTracking { halt = nil }
        let kleiner = alt.sichtbar - neu.sichtbar
        if abs(kleiner) < 0.5 {
            restRuhig = neu.rest
            if halt == nil { feldRuhig = feld }
            if let f = flaeche { restUIKitRuhig = restUIKit(f); yRuhig = f.contentOffset.y; if ruhigSeit == nil { ruhigSeit = Date() } }
            festhalten(alt, neu)
            return
        }
        // Fläche wächst deutlich: Tastatur geht zu (auch ohne keyboardWillHide)
        if kleiner <= -ChatTastaturAnker.tastaturAb, !haltFrisch { offenSeit = nil; festBis = nil; nachpruefen?.cancel() }
        guard aktiv, let sv = flaeche, !sv.isTracking, kleiner > 0, alt.sichtbar > 0 else {
            TastaturProtokoll.neu("g \(Int(alt.sichtbar))→\(Int(neu.sichtbar)) rest \(Int(alt.rest))→\(Int(neu.rest)) übersprungen")
            return
        }
        // iOS 26 zählt die Tastatur teils doppelt (Fläche UND Rand, 31.12.2026: 478 → 177 → −124): weiter oben nur einmal mitfahren
        if haltFrisch, halt?.gefahren == true {
            TastaturProtokoll.neu("g \(Int(alt.sichtbar))→\(Int(neu.sichtbar)) schon gefahren")
            return
        }
        let y = sv.contentOffset.y, ende = NachUntenGleiter.ende(sv)
        let z = ChatTastaturAnker.ziel(y: y, ende: ende, restVorher: bleibtUnten && offenSeit != nil ? 0 : restUIKitRuhig, zuwachs: kleiner,
                                       yVorher: yRuhig.map { Double($0) })
        TastaturProtokoll.neu("g \(Int(alt.sichtbar))→\(Int(neu.sichtbar)) rest \(Int(alt.rest))→\(Int(neu.rest)) y \(Int(y)) ende \(Int(ende)) z \(z.map { String(Int($0)) } ?? "-") uk \(Int(restUIKitRuhig)) yr \(yRuhig.map { String(Int($0)) } ?? "-")")
        // Fläche schrumpft um Tastaturhöhe: als Öffnen werten, falls iOS keine Meldung schickt
        if kleiner >= ChatTastaturAnker.tastaturAb, neu.sichtbar > 0, let r = ruhigSeit, Date().timeIntervalSince(r) > 0.8 {
            kommt("g", rest: restUIKitRuhig)
        }
        if kleiner >= ChatTastaturAnker.tastaturAb { halt?.gefahren = true }
        if let z { gleiten(sv, nach: z, dauer: TastaturTakt.shared.dauer) }
    }

    /// keyboardWillShow: Abstand jetzt direkt an der UIScrollView messen, die Tastatur hat den Verlauf noch nicht verändert
    private func meldungKommt() {
        let jetzt = sv.map(restUIKit) ?? restRuhig
        kommt("k", rest: min(jetzt, restUIKitRuhig))
    }

    /// Tastatur geht auf (einmal je Öffnen, egal ob über die Meldung oder die Geometrie erkannt): stand der Verlauf unten,
    /// nach der Tastaturbewegung und kurz danach noch einmal ans Ende
    private func kommt(_ quelle: String, rest: CGFloat) {
        if let t = offenSeit, Date().timeIntervalSince(t) < 1.5 { return }
        offenSeit = Date()
        nachpruefen?.cancel()
        let unten = aktiv && (rest <= ChatTastaturAnker.nahAmEnde || bleibtUnten)
        TastaturProtokoll.neu("\(quelle)k rest \(Int(rest)) ruhig \(Int(restRuhig)) bleibt \(bleibtUnten) unten \(unten)")
        halt = nil
        guard unten else {
            bleibtUnten = false
            guard aktiv else { return }
            haltMerken()
            nachpruefen = Task { @MainActor [weak self] in
                for (i, warten) in [Int(TastaturTakt.shared.dauer * 1000) + 60, 300, 350].enumerated() {
                    try? await Task.sleep(for: .milliseconds(warten))
                    guard !Task.isCancelled, let self else { return }
                    self.haltPruefen("h\(i)")
                }
                guard let self else { return }
                self.halt = nil
                self.feldRuhig = self.feld
            }
            return
        }
        bleibtUnten = true
        festBis = Date().addingTimeInterval(3.5)
        let erst = Int(TastaturTakt.shared.dauer * 1000) + 60
        nachpruefen = Task { @MainActor [weak self] in
            // nach der Tastaturbewegung, 0,35 s und 0,8 s danach (SwiftUI setzt seine Stelle teils später)
            for (i, warten) in [erst, 350, 450].enumerated() {
                try? await Task.sleep(for: .milliseconds(warten))
                guard !Task.isCancelled, let self else { return }
                self.ansEndeFalls("d\(i)")
            }
        }
    }

    private func tastaturGeht() {
        nachpruefen?.cancel()
        offenSeit = nil
        festBis = nil
        halt = nil
    }

    /// Ende rückt nach der Tastatur weg (Inhalt wuchs, Fläche gleich), Verlauf stand unten und der Finger ist nicht dran → ans Ende
    private func festhalten(_ alt: VerlaufUnten, _ neu: VerlaufUnten) {
        guard let bis = festBis else { return }
        guard Date() < bis, aktiv else { festBis = nil; return }
        if let sv, sv.isTracking || sv.isDecelerating { festBis = nil; return }
        guard alt.rest <= 2, neu.rest > 2 else { return }
        TastaturProtokoll.neu("f rest \(Int(alt.rest))→\(Int(neu.rest))")
        if let sv { gleiten(sv, nach: NachUntenGleiter.ende(sv), dauer: 0.2) } else { ansEnde?() }
    }

    /// keyboardDidShow: Tastatur steht – stand der Verlauf beim Öffnen unten, gleich noch einmal prüfen
    private func tastaturDa() {
        guard let t = offenSeit, Date().timeIntervalSince(t) < 2, bleibtUnten else { return }
        ansEndeFalls("ds")
    }

    private func ansEndeFalls(_ wann: String) {
        guard aktiv else { return }
        // UIScrollView (noch) nicht gefunden, z. B. Chat gerade erst geöffnet: nach der gemeldeten Geometrie über SwiftUI ans Ende
        guard let sv else {
            TastaturProtokoll.neu("\(wann) ohne UIScrollView rest \(Int(restJetzt))")
            if restJetzt > 2 { ansEnde?() }
            return
        }
        guard !sv.isTracking, !sv.isDecelerating else { return }
        let ende = NachUntenGleiter.ende(sv), y = sv.contentOffset.y
        TastaturProtokoll.neu("\(wann) y \(Int(y)) ende \(Int(ende))")
        // auch ZURÜCK, wenn der Verlauf über das Ende hinaus steht: SwiftUI setzt eine gemerkte Stelle „ganz unten“
        // (`scrollTo(edge: .bottom)`, z. B. vom letzten Öffnen oder Senden) beim nächsten Öffnen selbst neu und rechnet
        // dabei den Tastaturrand doppelt (iOS 26.2: y 10409 bei Ende 10034). Darum über die UIScrollView, nicht über SwiftUI.
        guard abs(ende - y) > 2 else { return }
        gleiten(sv, nach: ende, dauer: 0.2)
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

