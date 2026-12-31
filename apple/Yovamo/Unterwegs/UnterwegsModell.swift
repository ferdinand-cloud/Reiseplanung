import ActivityKit
import SwiftUI
import WidgetKit
import YovamoKern

// Zuständig: Thread „Live-Anzeige und Widget“ (Ferdinand 21.12.2026). Aussehen: apple/YovamoWidgets, gemeinsame Typen: apple/Geteilt.

/// Startet, ändert und beendet die Live-Anzeige „Nächster Stopp“ und füttert das Widget „Nächste Reise“.
/// Läuft eine eigene Reise und ist heute noch ein Stopp offen, erscheint die Anzeige beim Öffnen der App von selbst.
/// Sie ändert sich, wenn sich der Plan ändert, solange die App läuft (keine Ortung im Hintergrund, kein Push).
@MainActor
@Observable
final class UnterwegsModell {
    nonisolated static let anSchluessel = "unterwegs.liveAnzeige"
    private static let tagSchluessel = "unterwegs.zuletzt", zeitSchluessel = "unterwegs.gestartet"

    let reise = ReiseModell()
    /// heute läuft eine eigene Reise (sonst gilt der letzte Stand von `reise` nicht mehr)
    @ObservationIgnored private var laeuft = false
    @ObservationIgnored private var abgelegt: [WidgetReise]?
    @ObservationIgnored private var kette: Task<Void, Never>?

    /// Reise von heute: laufende eigene, sonst nichts
    func waehlen(_ reisen: [ReiseKopf], uid: String) {
        let heute = heuteSchluessel()
        guard let k = reisen.first(where: { !$0.istZiel && !$0.istBeobachter(uid) && $0.status(heute: heute) == .jetzt && $0.ende >= heute }) else {
            reise.stoppen(); laeuft = false; return
        }
        laeuft = true
        reise.starten(id: k.id, uid: uid, beobachter: false)
    }

    /// Anzeige an den Plan angleichen; Aufrufe laufen nacheinander
    func abgleichen(vorne: Bool) {
        let r = laeuft ? reise.reise : nil, laedt = laeuft && reise.laedt
        let vorher = kette
        kette = Task { await vorher?.value; await self.angleichen(r, laedt: laedt, vorne: vorne) }
    }

    #if DEBUG
    func vorschau(_ r: Reise) {
        UserDefaults.standard.removeObject(forKey: Self.tagSchluessel)
        Task { await angleichen(r, laedt: false, vorne: true) }
    }
    #endif

    private func angleichen(_ r: Reise?, laedt: Bool, vorne: Bool) async {
        let heute = heuteSchluessel()
        let an = UserDefaults.standard.object(forKey: Self.anSchluessel) as? Bool ?? true
        let laufend = LiveAnzeigen.laufend()
        if an && laedt && r == nil { return }   // Reise noch nicht gelesen: nichts beenden
        await LiveAnzeigen.abgelaufeneWegraeumen()
        guard an, let r, let t = r.tage.first(where: { $0.schluessel == heute }), let s = UnterwegsAnzeige.von(r, tag: heute) else {
            guard !laufend.isEmpty else { return }   // nichts zu beenden: ActivityKit gar nicht erst anfassen
            await LiveAnzeigen.beenden(laufend.map(\.id))
            // von uns beendet: kommt heute wieder ein Stopp dazu, darf sie neu erscheinen
            if !laufend.isEmpty { UserDefaults.standard.removeObject(forKey: Self.tagSchluessel) }
            return
        }
        let bis = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now))
        let passend = laufend.first { $0.reise == r.id && $0.tag == heute }
        await LiveAnzeigen.beenden(laufend.map(\.id).filter { $0 != passend?.id })
        if let passend, passend.stand != s { await LiveAnzeigen.aendern(passend.id, s, bis: bis) }
        let k = r.id + "|" + heute, d = UserDefaults.standard
        guard passend == nil, vorne, ActivityAuthorizationInfo().areActivitiesEnabled,
              UnterwegsAnzeige.darfStarten(schluessel: k, zuletzt: d.string(forKey: Self.tagSchluessel), gestartet: d.object(forKey: Self.zeitSchluessel) as? Double,
                                           jetzt: Date.now.timeIntervalSince1970) else { return }
        let a = UnterwegsAttribute(reise: r.id, name: r.name.isEmpty ? "Reise" : r.name, tag: heute, nummer: t.nummer)
        if (try? Activity.request(attributes: a, content: ActivityContent(state: s, staleDate: bis))) != nil {
            d.set(k, forKey: Self.tagSchluessel)
            d.set(Date.now.timeIntervalSince1970, forKey: Self.zeitSchluessel)
        }
    }

    /// Nächste Reisen samt Titelbild für das Widget ablegen (nur bei Änderung)
    func widgetAblegen(_ reisen: [ReiseKopf], uid: String) async {
        let l = WidgetReise.naechste(reisen, ich: uid, heute: heuteSchluessel())
        guard l != abgelegt, WidgetAblage.ordner != nil else { return }
        var fertig = true
        for w in l {
            guard let ziel = WidgetAblage.bild(w.id) else { continue }
            guard let f = w.titelbild else { try? FileManager.default.removeItem(at: ziel); continue }
            guard let b = await FotoLader.shared.bild(reise: w.id, foto: f, kante: 400) else { fertig = false; continue }
            let daten = await Task.detached { Self.klein(b).jpegData(compressionQuality: 0.85) }.value
            if Task.isCancelled { return }
            try? daten?.write(to: ziel, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        // abgebrochen (abgemeldet, neuere Liste): sonst lägen die Reisen des alten Kontos wieder im Widget
        guard !Task.isCancelled else { return }
        WidgetAblage.schreiben(l)
        WidgetAblage.aufraeumen(behalten: l.filter { $0.titelbild != nil }.map(\.id))
        if fertig { abgelegt = l }   // fehlt ein Foto (offline), beim nächsten Mal erneut
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetAblage.art)
    }

    /// Lange Seite höchstens 1000 px: iOS zeigt zu große Bilder in Widgets nicht an
    nonisolated static func klein(_ b: UIImage) -> UIImage {
        let w = b.size.width * b.scale, h = b.size.height * b.scale, f = min(1, 1000 / max(w, h, 1))
        let g = CGSize(width: (w * f).rounded(), height: (h * f).rounded())
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; fmt.opaque = true
        return UIGraphicsImageRenderer(size: g, format: fmt).image { _ in b.draw(in: CGRect(origin: .zero, size: g)) }
    }

    /// Abmelden: keine Reisedaten auf Sperr- und Home-Bildschirm lassen
    static func leeren() {
        Task { await LiveAnzeigen.abgelaufeneWegraeumen(); await LiveAnzeigen.beenden(LiveAnzeigen.laufend().map(\.id)) }
        WidgetAblage.schreiben([]); WidgetAblage.aufraeumen(behalten: [])
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetAblage.art)
    }
}

/// Zugriff auf `Activity` außerhalb des Haupt-Threads (nicht `Sendable`): hinein und heraus gehen nur Kennungen und Werte
nonisolated enum LiveAnzeigen {
    struct Laufend: Sendable { let id: String, reise: String, tag: String, stand: UnterwegsAnzeige }

    static func laufend() -> [Laufend] {
        Activity<UnterwegsAttribute>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
            .map { Laufend(id: $0.id, reise: $0.attributes.reise, tag: $0.attributes.tag, stand: $0.content.state) }
    }
    @concurrent static func beenden(_ ids: [String]) async {
        for a in Activity<UnterwegsAttribute>.activities where ids.contains(a.id) { await a.end(nil, dismissalPolicy: .immediate) }
    }
    /// Von iOS nach 8 Stunden beendete Anzeigen stehen noch bis zu 4 Stunden mit altem Stand auf dem Sperrbildschirm (ActivityKit), neben
    /// der neuen. Ist keine da, bleibt es beim Lesen der Liste
    @concurrent static func abgelaufeneWegraeumen() async {
        for a in Activity<UnterwegsAttribute>.activities where a.activityState == .ended { await a.end(nil, dismissalPolicy: .immediate) }
    }
    @concurrent static func aendern(_ id: String, _ s: UnterwegsAnzeige, bis: Date?) async {
        for a in Activity<UnterwegsAttribute>.activities where a.id == id { await a.update(ActivityContent(state: s, staleDate: bis)) }
    }
}

/// Eigene unsichtbare Ansicht: Änderungen der beobachteten Reise zeichnen nur sie neu, nicht die ganze App
/// (als Modifier direkt an Hauptseiten setzte jede Änderung z. B. das Wegscrollen des Suchfelds zurück, SucheAblaufTests)
private struct UnterwegsHintergrund: ViewModifier {
    let uid: String
    let reisen: ReisenModell

    func body(content: Content) -> some View {
        // Vorschauen/Oberflächentests (-vorschau …) lassen Sperrbildschirm und Widget in Ruhe; „unterwegs“ prüft das eigens
        if Vorschau.name != nil { content } else {
            content.background { UnterwegsBeobachter(uid: uid, reisen: reisen).accessibilityHidden(true) }
        }
    }
}

private struct UnterwegsBeobachter: View {
    let uid: String
    let reisen: ReisenModell
    @State private var modell = UnterwegsModell()
    @Environment(\.scenePhase) private var phase
    @AppStorage(UnterwegsModell.anSchluessel) private var an = true

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .task(id: reisen.reisen) {
                guard !reisen.laedt else { return }
                modell.waehlen(reisen.reisen, uid: uid)
                modell.abgleichen(vorne: phase == .active)
                await modell.widgetAblegen(reisen.reisen, uid: uid)
            }
            .onChange(of: modell.reise.reise) { modell.abgleichen(vorne: phase == .active) }
            .onChange(of: an) { modell.abgleichen(vorne: phase == .active) }
            .onChange(of: phase) { _, p in
                guard p == .active, !reisen.laedt else { return }
                modell.waehlen(reisen.reisen, uid: uid)   // neuer Tag
                modell.abgleichen(vorne: true)
            }
    }
}

extension View {
    /// Live-Anzeige und Widget mit den Reisen der angemeldeten Person versorgen
    func unterwegs(uid: String, reisen: ReisenModell) -> some View { modifier(UnterwegsHintergrund(uid: uid, reisen: reisen)) }
}
