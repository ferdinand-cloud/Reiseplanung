import SwiftUI
import UIKit
import FirebaseAuth
import FirebaseFirestore

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
/// Hilfe und Feedback (Web: `fbFormHTML`/`fbSend`): Art Frage/Fehler/Idee, Text bis 3000 Zeichen, „Senden“ unten.
/// Firestore `feedback/{id}` `{by, name, kind, text, at, v, ua, st: "neu"}` – nur anlegen (Regeln (8), DATENMODELL).
/// „Eingegangenes Feedback“ sieht nur der Verwalter in der Web-App.
struct FeedbackSeite: View {
    @State private var art = "frage"
    @State private var text = ""
    @State private var sendet = false
    @State private var meldung: (text: String, ok: Bool)?
    @FocusState private var feld: Bool

    private static let arten = [("frage", "Frage"), ("fehler", "Fehler"), ("idee", "Idee")]

    var body: some View {
        List {
            Section("Worum geht’s?") {
                Picker("Art", selection: $art) {
                    ForEach(Self.arten, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                TextField(platzhalter, text: $text, axis: .vertical)
                    .lineLimit(6...12)
                    .focused($feld)
                    .onChange(of: text) { if text.count > 3000 { text = String(text.prefix(3000)) }; if !text.isEmpty { meldung = nil } } // leer = gerade gesendet: „Danke!“ stehen lassen
            }
            if let m = meldung {
                Text(m.text).font(.footnote).foregroundStyle(m.ok ? Color.green : Farbe.loeschen)
                    .listRowBackground(Color.clear)
            }
            Section {
            } footer: {
                Text("Mitgeschickt werden dein Benutzername, die App-Version und das Gerät – damit wir antworten und Fehler finden können.")
            }
        }
        .navigationTitle("Hilfe und Feedback")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: sendet ? "Wird gesendet …" : "Senden") { Task { await senden() } }
                .disabled(sendet)
                .padding(.horizontal, 16).padding(.bottom, 8)
        }
    }

    private var platzhalter: String {
        art == "fehler" ? "Was ist passiert? Wo in der App?" : art == "idee" ? "Was wünschst du dir?" : "Deine Frage"
    }

    private func senden() async {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard FirebaseStart.an, let uid = Auth.auth().currentUser?.uid else { meldung = ("Bitte erst anmelden.", false); return }
        guard t.count >= 3 else { meldung = ("Bitte schreib kurz, worum es geht.", false); return }
        feld = false
        sendet = true
        defer { sendet = false }
        let i = Bundle.main.infoDictionary
        let v = "iOS \(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
        let ua = "\(UIDevice.current.model); \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        let daten: [String: Any] = [
            "by": uid, "name": String(ProfilLader.shared.name(uid).prefix(99)), "kind": art,
            "text": String(t.prefix(3000)), "at": Date().timeIntervalSince1970 * 1000,
            "v": String(v.prefix(60)), "ua": String(ua.prefix(300)), "st": "neu",
        ]
        do {
            _ = try await Firestore.firestore().collection("feedback").addDocument(data: daten)
            text = ""
            meldung = ("Danke! Dein Feedback ist angekommen.", true)
        } catch {
            meldung = ("Senden fehlgeschlagen – bitte später nochmal.", false)
        }
    }
}
