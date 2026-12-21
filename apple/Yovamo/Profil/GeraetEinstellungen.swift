import SwiftUI
import AVFoundation
import CoreLocation
import Photos

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
/// Einstellungen › App und Karte › Offline und Speicher (Web: `accOffHTML`): was auf dem Gerät liegt, einzeln löschen.
struct SpeicherEinstellungen: View {
    @State private var fotos: Int64?
    @State private var leeren = false

    var body: some View {
        List {
            Section {
                HStack {
                    EinstellungsZeile(titel: "Fotos im Zwischenspeicher", symbol: "photo.on.rectangle")
                    Spacer()
                    if let fotos { Text(Self.mb(fotos)).foregroundStyle(Farbe.leise) } else { ProgressView() }
                }
                Button("Zwischenspeicher leeren", role: .destructive) { leeren = true }
                    .foregroundStyle(Farbe.loeschen)
                    .disabled((fotos ?? 0) == 0)
            } footer: {
                Text("Fotos werden beim nächsten Ansehen wieder geladen. Deine Reisen und Fotos im Konto bleiben erhalten.")
            }
            // Reisefotos später hochladen (Speicherkonzept 17.12.2026, Fotos/HochladenWarteschlange.swift)
            HochladenEinstellungen()
            // Web accOffHTML „Offline-Karten je Reise“ (Haupt-Thread, Karte/OfflineKarten.swift)
            OfflineKartenListe()
            // Chats auf diesem iPhone: Text, Fotos, Sprache – löschen nur von Hand (Speicherkonzept 17.12.2026)
            ChatSpeicherAbschnitt()
        }
        .navigationTitle("Offline und Speicher")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .task { await messen() }
        .confirmationDialog("Zwischenspeicher leeren?", isPresented: $leeren, titleVisibility: .visible) {
            Button("Leeren", role: .destructive) {
                FotoLader.shared.geraetLeeren()
                // Chat-Fotos NICHT: die bleiben dauerhaft (Speicherkonzept, Ferdinand 17.12.2026), eigener Abschnitt unten
                Task { await messen() }
            }
        }
    }

    private func messen() async {
        fotos = await Task.detached { FotoLader.geraeteGroesse() }.value
    }

    /// wie `accMB`: „unter 1 MB“, „12 MB“, „1,2 GB“
    static func mb(_ b: Int64) -> String {
        if b >= 1_000_000_000 { return String(format: "%.1f GB", Double(b) / 1e9).replacingOccurrences(of: ".", with: ",") }
        if b < 1_000_000 { return "unter 1 MB" }
        return "\(Int((Double(b) / 1e6).rounded())) MB"
    }
}

/// Einstellungen › App und Karte › Gerätezugriff (Web: `accDevHTML`): Stand der Berechtigungen.
/// Entwurf A (Ferdinand 17.12.2026): EINE Liste, jede Zeile antippbar mit Pfeil – noch nie gefragt → Abfrage von iOS,
/// sonst direkt zu Yovamo in den iPhone-Einstellungen (iOS fragt je Berechtigung nur einmal). Bei Fotos ohne vollen
/// Zugriff steht in der Zeile „Voller Zugriff empfohlen“; keine weiteren Gruppen.
struct GeraeteZugriff: View {
    @State private var stand: [String: String] = [:]
    @State private var ortFrage = CLLocationManager()
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var oeffnen

    var body: some View {
        List {
            Section {
                zeile("mappin", "Standort", "Blauer Punkt, Navigation, „In der Nähe“", "geo")
                zeile("camera", "Kamera", "Fotos direkt aufnehmen", "cam")
                zeile("mic", "Mikrofon", "Sprachnachrichten, Diktieren", "mic")
                zeile("photo.on.rectangle", "Fotos", "Aufnahmeort und -zeit lesen, in Fotos sichern", "fotos",
                      hinweis: MediathekZugriff.moeglich && stand["fotos"] != "Erlaubt" ? "Voller Zugriff empfohlen" : nil)
                zeile("bell", "Mitteilungen", "Hinweise auf neue Nachrichten und Reisen", "push")
            } footer: {
                Text("Tippe auf eine Zeile, um den Zugriff in den iPhone-Einstellungen zu ändern. Mit vollem Fotozugriff liest Yovamo Aufnahmeort und -zeit; hochgeladen werden nur Fotos, die du auswählst.")
            }
        }
        .navigationTitle("Gerätezugriff")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .onAppear(perform: pruefen)
        .onChange(of: phase) { if phase == .active { pruefen() } }
        .task(id: phase) {
            await PushErlaubnis.shared.pruefen()
            stand["push"] = PushErlaubnis.shared.text
        }
    }

    private func zeile(_ symbol: String, _ titel: String, _ unter: String, _ k: String, hinweis: String? = nil) -> some View {
        Button { tippen(k) } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    EinstellungsZeile(titel: titel, symbol: symbol, unter: unter)
                    if let hinweis {
                        Text(hinweis).font(.footnote.weight(.medium)).foregroundStyle(Farbe.akzent).padding(.leading, 43)
                    }
                }
                Spacer(minLength: 4)
                // Stand höchstens 100 pt breit, darf zweizeilig werden: sonst quetscht er auf dem SE die Beschreibung
                // links in Silben („Sprachnach-richten“, Rundgang 21.12.2026)
                Text(stand[k] ?? "…").font(.subheadline).multilineTextAlignment(.trailing)
                    .frame(maxWidth: 100, alignment: .trailing)
                    .foregroundStyle(stand[k] == "Erlaubt" ? Color.green : stand[k] == "Nicht erlaubt" ? Farbe.loeschen : Farbe.leise)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(titel): \(stand[k] ?? "")")
    }

    /// noch nie gefragt → Abfrage von iOS, sonst zu Yovamo in den iPhone-Einstellungen
    private func tippen(_ k: String) {
        switch k {
        case "geo" where ortFrage.authorizationStatus == .notDetermined:
            ortFrage.requestWhenInUseAuthorization()
        case "cam" where AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined:
            Task { await Self.kameraFragen(); pruefen() }
        case "mic" where AVAudioApplication.shared.recordPermission == .undetermined:
            Task { await Self.mikrofonFragen(); pruefen() }
        case "fotos" where MediathekZugriff.moeglich && MediathekZugriff.stand == .notDetermined:
            Task { await MediathekZugriff.beiBedarfFragen(); pruefen() }
        case "push" where PushErlaubnis.shared.stand == .notDetermined:
            Task { await PushErlaubnis.shared.fragen(); stand["push"] = PushErlaubnis.shared.text }
        case "push":
            if let u = URL(string: UIApplication.openNotificationSettingsURLString) { oeffnen(u) }
        default:
            if let u = URL(string: UIApplication.openSettingsURLString) { oeffnen(u) }
        }
    }

    // außerhalb des MainActor (Swift-6-Absturzfalle: iOS antwortet im Hintergrund, siehe README)
    nonisolated private static func kameraFragen() async { _ = await AVCaptureDevice.requestAccess(for: .video) }
    nonisolated private static func mikrofonFragen() async { _ = await AVAudioApplication.requestRecordPermission() }

    private func pruefen() {
        let geo: String = switch CLLocationManager().authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: "Erlaubt"
        case .denied, .restricted: "Nicht erlaubt"
        default: "Noch nicht gefragt"
        }
        let cam: String = switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: "Erlaubt"
        case .denied, .restricted: "Nicht erlaubt"
        default: "Noch nicht gefragt"
        }
        let fotos: String = switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized: "Erlaubt"
        case .limited: "Ausgewählte"
        case .denied, .restricted: "Nicht erlaubt"
        default: "Privat, nur gewählte Fotos"
        }
        let mic: String = switch AVAudioApplication.shared.recordPermission {
        case .granted: "Erlaubt"
        case .denied: "Nicht erlaubt"
        default: "Noch nicht gefragt"
        }
        stand = ["geo": geo, "cam": cam, "fotos": fotos, "mic": mic, "push": stand["push"] ?? PushErlaubnis.shared.text]
    }
}
