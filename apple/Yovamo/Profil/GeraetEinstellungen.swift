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
            // Web accOffHTML „Offline-Karten je Reise“ (Haupt-Thread, Karte/OfflineKarten.swift)
            OfflineKartenListe()
        }
        .navigationTitle("Offline und Speicher")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .task { await messen() }
        .confirmationDialog("Zwischenspeicher leeren?", isPresented: $leeren, titleVisibility: .visible) {
            Button("Leeren", role: .destructive) {
                FotoLader.shared.geraetLeeren()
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

/// Einstellungen › App und Karte › Gerätezugriff (Web: `accDevHTML`): Stand der Berechtigungen, ändern nur in den iPhone-Einstellungen.
struct GeraeteZugriff: View {
    @State private var stand: [String: String] = [:]
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var oeffnen

    var body: some View {
        List {
            Section {
                zeile("mappin", "Standort", "Blauer Punkt, Navigation, „In der Nähe“", "geo")
                zeile("camera", "Kamera", "Fotos direkt aufnehmen", "cam")
                zeile("mic", "Mikrofon", "Sprachnachrichten, Diktieren", "mic")
                zeile("photo.on.rectangle", "Fotos", "Aufnahmeort und -zeit lesen, in Fotos sichern", "fotos")
                zeile("bell", "Mitteilungen", "Hinweise auf neue Nachrichten und Reisen", "push")
            } footer: {
                Text("Ändern kannst du das nur in den iPhone-Einstellungen.")
            }
            // Fotozugriff: noch nie gefragt → Abfrage von iOS; abgelehnt/eingeschränkt → iOS fragt nie wieder,
            // der Knopf führt dann zu Yovamo in den iPhone-Einstellungen (MediathekZugriff, Ferdinand 16.12.2026)
            if MediathekZugriff.moeglich, stand["fotos"] != "Erlaubt" {
                Section {
                    Button {
                        if MediathekZugriff.stand == .notDetermined { Task { await MediathekZugriff.beiBedarfFragen(); pruefen() } }
                        else if let u = URL(string: UIApplication.openSettingsURLString) { oeffnen(u) }
                    } label: {
                        EinstellungsZeile(titel: "Zugriff auf alle Fotos erlauben", symbol: "photo.badge.checkmark",
                                          unter: MediathekZugriff.stand == .notDetermined ? "iOS fragt dich einmal" : "In den iPhone-Einstellungen › Fotos › Voller Zugriff")
                    }
                    .foregroundStyle(Farbe.akzent)
                } footer: {
                    Text("Damit liest Yovamo Aufnahmeort und -zeit deiner Fotos. Hochgeladen werden nur Fotos, die du auswählst.")
                }
            }
            if let u = URL(string: UIApplication.openSettingsURLString) {
                Section {
                    Link("In den iPhone-Einstellungen ändern", destination: u)
                }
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

    private func zeile(_ symbol: String, _ titel: String, _ unter: String, _ k: String) -> some View {
        HStack {
            EinstellungsZeile(titel: titel, symbol: symbol, unter: unter)
            Spacer()
            Text(stand[k] ?? "…").font(.subheadline)
                .foregroundStyle(stand[k] == "Erlaubt" ? Color.green : stand[k] == "Nicht erlaubt" ? Farbe.loeschen : Farbe.leise)
        }
    }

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
