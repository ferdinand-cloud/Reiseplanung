import SwiftUI
import UIKit
import Darwin

// Zuständig: Thread „iPhone-App und Karte schneller machen“ (Ordner Leistung/).
// Messmodus wie in der Web-App (29-messen.js), hier für Oberflächentests und später am iPhone:
// Start mit `-messen` → unsichtbare Zeile „messwerte“ mit Rechenzeit, Speicher, Bildern; sonst hängt nichts davon in der App.

/// Messwerte der laufenden App (nur mit Startargument `-messen`)
@MainActor
@Observable
final class Messen {
    static let shared = Messen()
    nonisolated static let an = ProcessInfo.processInfo.arguments.contains("-messen")
    /// A/B-Vergleich: Kartenstil wie früher jedes Mal aus dem Netz
    nonisolated static let kartenStilAus = ProcessInfo.processInfo.arguments.contains("-kartenStilAus")

    private(set) var text = ""
    /// eigener Task-Port einmal geholt (mach_task_self_ ist eine globale C-Variable, in Swift 6 nicht erlaubt)
    nonisolated private static let selbst = task_self_trap()
    @ObservationIgnored private var start = Date()
    @ObservationIgnored private var kartenBilder = 0
    @ObservationIgnored private var kartenBilderVoll = 0
    @ObservationIgnored private var punkte: [String: Int] = [:]
    @ObservationIgnored private var inhaltZeit: Double = 0
    @ObservationIgnored private var inhaltZahl = 0
    @ObservationIgnored private var laeuft = false

    /// ein Bild der Karte gezeichnet (MapLibre mapViewDidFinishRenderingFrame)
    nonisolated static func kartenBild(voll: Bool) {
        guard an else { return }
        Task { @MainActor in shared.kartenBilder += 1; if voll { shared.kartenBilderVoll += 1 } }
    }

    /// Zeitpunkt seit Start in ms (z. B. „stil“ = Kartenstil geladen)
    static func punkt(_ name: String) {
        guard an, shared.punkte[name] == nil else { return }
        shared.punkte[name] = Int(Date().timeIntervalSince(shared.start) * 1000)
    }

    /// Rechenzeit einer Berechnung im Seitenaufbau (z. B. KarteSeite.inhalt)
    static func inhalt<T>(_ f: () -> T) -> T {
        guard an else { return f() }
        let t0 = CFAbsoluteTimeGetCurrent()
        let r = f()
        shared.inhaltZeit += (CFAbsoluteTimeGetCurrent() - t0) * 1000
        shared.inhaltZahl += 1
        return r
    }

    func starten() {
        guard Self.an, !laeuft else { return }
        laeuft = true
        Task {
            while true {
                aktualisieren()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    private func aktualisieren() {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        let cpu = Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1_000_000
        var info = task_vm_info_data_t()
        var zahl = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(zahl)) { task_info(Self.selbst, task_flavor_t(TASK_VM_INFO), $0, &zahl) }
        }
        let mb = ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
        let p = punkte.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
        text = String(format: "zeit=%.1f;cpu=%.3f;speicherMB=%.1f;kartenBilder=%d;kartenBilderVoll=%d;inhalt=%d/%.1fms;punkte=%@",
                      Date().timeIntervalSince(start), cpu, mb, kartenBilder, kartenBilderVoll, inhaltZahl, inhaltZeit, p as NSString)
    }
}

extension View {
    /// Messzeile (nur mit `-messen`): für Oberflächentests lesbar, für Menschen unsichtbar
    @ViewBuilder func messAnzeige() -> some View {
        if Messen.an {
            overlay(alignment: .topLeading) { MessZeile() }
        } else {
            self
        }
    }
}

private struct MessZeile: View {
    @State private var m = Messen.shared
    var body: some View {
        Text(m.text)
            .font(.system(size: 1))
            .opacity(0.01)
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityIdentifier("messwerte")
            .accessibilityLabel(m.text)
            .task { m.starten() }
    }
}
