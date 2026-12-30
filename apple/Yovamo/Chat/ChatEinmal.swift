import SwiftUI
import UIKit
import FirebaseFirestore
import FirebaseStorage
import OSLog
import YovamoKern

// Fotos zur Einmalansicht wie WhatsApp „Einmal ansehen“ (Ferdinand 25.12.2026, Screenshot mit der „1“ im Kreis).
// - Senden: Schalter „1“ beim Entwurf (genau ein Foto). Datei chats/{cid}/eo/{Nachrichten-ID}, Nachricht nur {from, at, eo, re?}:
//   kein Vorschaubild, kein Blurhash, keine Bildunterschrift, nicht im Postausgang, nicht in der Fotoablage des Geräts.
// - Öffnen: nur Empfänger, genau einmal. Das Foto liegt nur im Arbeitsspeicher und steckt in der Schutzfläche eines Passwortfelds:
//   Bildschirmfotos, Bildschirmaufnahmen und Bildschirmsynchronisierung zeigen dort Schwarz (so machen es WhatsApp, Banking-Apps).
//   Beim Öffnen wird ev.{uid} gesetzt; danach verweigert die Storage-Regel (7) jeden weiteren Download.
// - Schließen: Bild verworfen; Zweier-Chat: Empfänger löscht die Datei, Gruppe: der Letzte, der es öffnet.
// GRENZEN (Recherche 25.12.2026, Apple-Forum 824922): Apple bietet keine offizielle Sperre für Bildschirmfotos. Die Schutzfläche ist
// eine Nebenwirkung von isSecureTextEntry und kann sich mit einem iOS-Update ändern. Findet die App die Fläche nicht, zeigt sie das
// Foto NICHT (lieber gar nicht als ungeschützt). Ein zweites Gerät (Kamera aufs Display) kann niemand verhindern.

nonisolated enum ChatEinmalLog {
    static let log = Logger(subsystem: "Yovamo", category: "ChatEinmal")
}

// MARK: - Senden

extension GespraechModell {
    /// Ein Foto zur Einmalansicht senden: erst die Datei (Kennung = Nachrichten-ID), dann die Nachricht; scheitert die Nachricht,
    /// wird die Datei wieder gelöscht. Ohne Postausgang: nichts vom Foto bleibt dauerhaft auf dem Gerät.
    func einmalSenden(_ f: EntwurfFoto, antwortAuf: ChatNachricht?, ich: String, meinName: String,
                      partner: String, partnerName: String) async -> Bool {
        guard !ich.isEmpty else { return false }
        if Beispielschutz.an { setzeText(Beispielschutz.text); return false }
        let id = msgs.document().documentID
        let pfad = ChatEinmal.pfad(cid: cid, id: id)
        do {
            try await Self.einmalHochladen(pfad, f.jpeg, ich: ich)
            let at = ChatLogik.jetztMs()
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                            at: at, letzteText: "", ort: EinmalFoto.kurztext, foto: true),
                      forDocument: chatRef, merge: true)
            b.setData(ChatEinmal.nachricht(von: ich, id: id, breite: f.breite, hoehe: f.hoehe, at: at, antwortAuf: antwortAuf),
                      forDocument: msgs.document(id))
            try await b.commit()
            setzeText(nil)
            return true
        } catch {
            try? await Storage.storage().reference(withPath: pfad).delete()
            ChatEinmalLog.log.error("Einmal-Foto nicht gesendet: \(error.localizedDescription)")
            setzeFehler(error, was: "Foto")
            return false
        }
    }

    nonisolated private static func einmalHochladen(_ pfad: String, _ daten: Data, ich: String) async throws {
        try Beispielschutz.pruefen()
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        m.customMetadata = ["by": ich]
        _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(daten, metadata: m)
    }

    /// Foto laden (nur Arbeitsspeicher, nie ChatBilder/Ablage). Danach sofort „geöffnet“ eintragen: ab dann lädt es niemand mehr.
    nonisolated static func einmalLaden(cid: String, id: String) async throws -> Data {
        try await Storage.storage().reference(withPath: ChatEinmal.pfad(cid: cid, id: id)).data(maxSize: 3 * 1024 * 1024)
    }

    func einmalGeoeffnet(_ m: ChatNachricht, ich: String) async {
        guard !ich.isEmpty, !Beispielschutz.an else { return }
        do { try await msgs.document(m.id).updateData(ChatEinmal.geoeffnetFeld(ich: ich, at: ChatLogik.jetztMs())) }
        catch { ChatEinmalLog.log.error("Geöffnet nicht gespeichert: \(error.localizedDescription)") }
    }

    /// Nach dem Ansehen: Datei löschen, wenn ich darf (Zweier-Chat immer, Gruppe nur als Letzter); Fehler still
    func einmalAufraeumen(_ m: ChatNachricht, ich: String, mitglieder: [String]) {
        guard let e = m.einmal, !Beispielschutz.an, FirebaseStart.an,
              ChatEinmal.darfLoeschen(e, von: m.von, ich: ich, mitglieder: mitglieder, gruppe: ChatKennung.istGruppe(cid)) else { return }
        Storage.storage().reference(withPath: ChatEinmal.pfad(cid: cid, id: e.id)).delete { _ in }
    }
}

// MARK: - Schalter „1“

/// Runder Knopf mit der „1“ wie WhatsApp: aus = Umriss gestrichelt, an = gefüllt im Akzent
struct EinmalSchalter: View {
    @Binding var an: Bool
    var groesse: CGFloat = 30

    var body: some View {
        Button { an.toggle() } label: {
            ZStack {
                if an {
                    Circle().fill(Farbe.akzent)
                } else {
                    Circle().stroke(style: StrokeStyle(lineWidth: 1.6, dash: [3.2, 2.4]))
                }
                Text("1").font(.system(size: groesse * 0.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
            }
            .foregroundStyle(Farbe.text)
            .frame(width: groesse, height: groesse)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: an)
        .accessibilityLabel("Einmalansicht")
        .accessibilityValue(an ? "An" : "Aus")
        .accessibilityHint("Das Foto lässt sich nur einmal öffnen, Bildschirmfotos sind gesperrt")
        .accessibilityIdentifier("chat-einmal-schalter")
    }
}

// MARK: - Blase im Verlauf

/// Blase eines Einmal-Fotos: Kreis mit „1“ (gestrichelt = geöffnet) und „Foto“ / „Geöffnet“, kein Bild
struct EinmalBlase: View {
    let zustand: ChatEinmal.Zustand
    let eigen: Bool
    let zeit: String
    let tippen: () -> Void
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.blasenFolge) private var folge

    private var offen: Bool { zustand == .oeffnen }
    private var vorbei: Bool { zustand == .geoeffnet || zustand == .vonAllenGeoeffnet }
    private var farbe: Color { eigen ? aussehen.aufEigen : (aussehen.hintergrund.dunkel ? .white : Farbe.text) }

    var body: some View {
        Button(action: tippen) {
            HStack(spacing: 10) {
                ZStack {
                    if vorbei {
                        Circle().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.4]))
                    } else {
                        Circle().stroke(lineWidth: 1.6)
                    }
                    Text("1").font(.system(size: 13, weight: .semibold, design: .rounded))
                }
                .frame(width: 26, height: 26)
                Text(ChatEinmal.blasenText(zustand))
                    .font(.body.weight(offen ? .semibold : .regular))
                    .italic(vorbei)
                Spacer(minLength: 12)
                ZeitMitHaken(zeit: zeit, farbe: farbe.opacity(vorbei ? 0.5 : 0.75), gelesen: aussehen.hakenGelesen).font(.caption2.monospacedDigit())
            }
            .foregroundStyle(farbe.opacity(vorbei ? 0.7 : 1))
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .frame(minWidth: 170)
            .background(eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld),
                        in: BlasenForm(eigen: eigen, folge: folge))
            .contentShape(BlasenForm(eigen: eigen, folge: folge))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(eigen ? "Foto zur Einmalansicht, \(ChatEinmal.blasenText(zustand))" : offen ? "Foto zur Einmalansicht öffnen" : "Foto zur Einmalansicht, geöffnet")
        .accessibilityIdentifier("chat-einmal-blase")
    }
}

// MARK: - Ansicht

/// Vollbild zum einmaligen Ansehen. × oder Wischen nach unten schließt; danach ist das Foto weg.
struct EinmalFotoAnsicht: View {
    let nachricht: ChatNachricht
    let g: GespraechModell
    let ich: String
    let mitglieder: [String]
    let absender: String
    @Environment(\.dismiss) private var schliessen
    @State private var bild: UIImage?
    @State private var fehler: String?
    @State private var ohneSchutz = false
    @State private var zug: CGFloat = 0
    /// „geöffnet“ eintragen läuft unabhängig von der Ansicht weiter; Aufräumen wartet darauf (Regel verlangt ev vor dem Löschen)
    @State private var eintrag: Task<Void, Never>?
    /// im App-Umschalter/Hintergrund nichts zeigen (dessen Vorschaubild macht iOS selbst)
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let bild, !ohneSchutz, phase == .active {
                GeschuetztesBild(bild: bild)
                    .ignoresSafeArea()
                    .offset(y: max(0, zug))
                    .accessibilityLabel("Foto zur Einmalansicht")
            } else if bild != nil && !ohneSchutz {
                Color.black
            } else if ohneSchutz {
                hinweis("Dieses iPhone kann Bildschirmfotos gerade nicht sperren. Das Foto wird deshalb nicht gezeigt.")
            } else if let fehler {
                hinweis(fehler)
            } else {
                ProgressView().tint(.white)
            }
            // Gesten über dem Bild (die Schutzfläche selbst nimmt keine Berührungen an)
            Color.clear.contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 12)
                    .onChanged { zug = $0.translation.height }
                    .onEnded { w in
                        if w.translation.height > 120 || w.predictedEndTranslation.height > 260 { schliessen() }
                        else { withAnimation(.smooth(duration: 0.25)) { zug = 0 } }
                    })
        }
        .overlay(alignment: .top) { kopf }
        .overlay(alignment: .bottom) {
            Label("Einmalansicht · Bildschirmfotos gesperrt", systemImage: "eye.slash")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.7))
                .padding(.bottom, 18)
        }
        .statusBarHidden()
        .task { await laden() }
        .onDisappear {
            bild = nil
            guard let eintrag else { return }
            let g = g, m = nachricht, ich = ich, mitglieder = mitglieder
            Task { await eintrag.value; g.einmalAufraeumen(m, ich: ich, mitglieder: mitglieder) }
        }
    }

    private var kopf: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(absender).font(.headline)
                Text("Foto zur Einmalansicht").font(.caption).opacity(0.7)
            }
            .foregroundStyle(.white)
            Spacer()
            Button(role: .close) { schliessen() } label: {
                Image(systemName: "xmark").fein(17).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Schließen")
            .accessibilityIdentifier("chat-einmal-schliessen")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func hinweis(_ t: String) -> some View {
        Text(t).font(.callout).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.85)).padding(32)
    }

    private func laden() async {
        guard let e = nachricht.einmal else { return }
        // ohne Schutzfläche gar nicht erst laden (dann bleibt das Foto auch ungeöffnet)
        guard SchutzFlaeche.moeglich() else { ohneSchutz = true; return }
        guard FirebaseStart.an, !Beispielschutz.an else { fehler = "In der Beispielreise gibt es keine Einmal-Fotos."; return }
        do {
            let d = try await GespraechModell.einmalLaden(cid: g.cid, id: e.id)
            // vor dem Laden geschlossen (langsames Netz): nichts gezeigt, also auch nicht als geöffnet eintragen – sonst wäre das Foto
            // verloren, ohne dass es jemand gesehen hat (der Storage-Aufruf läuft trotz Abbruch der Ansicht zu Ende)
            guard !Task.isCancelled else { return }
            guard let b = UIImage(data: d) else { fehler = "Das Foto ließ sich nicht öffnen."; return }
            let fertig = b.preparingForDisplay() ?? b
            guard !Task.isCancelled else { return }
            bild = fertig
            // erst nach dem Laden als geöffnet eintragen (sonst wäre ein Netzfehler ein verlorenes Foto)
            let g = g, m = nachricht, ich = ich
            eintrag = Task { await g.einmalGeoeffnet(m, ich: ich) }
        } catch {
            let ns = error as NSError
            fehler = ns.domain == StorageErrorDomain && ns.code == StorageErrorCode.unauthorized.rawValue
                ? "Dieses Foto wurde schon geöffnet." : ns.domain == StorageErrorDomain && ns.code == StorageErrorCode.objectNotFound.rawValue
                ? "Dieses Foto ist nicht mehr verfügbar." : "Das Foto ließ sich nicht laden. Bitte später erneut versuchen."
        }
    }
}

// MARK: - Schutzfläche

/// Zeigt ein Bild in der Fläche eines Passwortfelds: iOS spart sie in Bildschirmfotos, Aufnahmen und Synchronisierung aus.
/// Ohne gefundene Fläche bleibt das Bild leer (die Ansicht prüft vorher `SchutzFlaeche.moeglich()`).
struct GeschuetztesBild: UIViewRepresentable {
    let bild: UIImage

    func makeUIView(context: Context) -> SchutzFlaeche { SchutzFlaeche() }

    func updateUIView(_ v: SchutzFlaeche, context: Context) { v.bild = bild }
}

final class SchutzFlaeche: UIView {
    private let feld = UITextField()
    private let bildAnsicht = UIImageView()
    private var traeger: UIView?
    var bereit: Bool { traeger != nil }
    /// Gibt es auf diesem iPhone die Schutzfläche? (vor dem Laden geprüft)
    static func moeglich() -> Bool { SchutzFlaeche().bereit }
    var bild: UIImage? {
        get { bildAnsicht.image }
        set { bildAnsicht.image = traeger == nil ? nil : newValue }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        feld.isSecureTextEntry = true
        feld.isUserInteractionEnabled = false
        feld.backgroundColor = .clear
        feld.textColor = .clear
        feld.tintColor = .clear
        addSubview(feld)
        feld.layoutIfNeeded()
        // interne Fläche des Passwortfelds (iOS 15+: _UITextLayoutCanvasView, davor _UITextFieldCanvasView)
        traeger = feld.subviews.first { String(describing: type(of: $0)).contains("Canvas") }
        bildAnsicht.contentMode = .scaleAspectFit
        bildAnsicht.clipsToBounds = true
        traeger?.addSubview(bildAnsicht)
        traeger?.isUserInteractionEnabled = false
        if traeger == nil { ChatEinmalLog.log.error("Schutzfläche nicht gefunden – Einmal-Foto wird nicht gezeigt") }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) nicht unterstützt") }

    override func layoutSubviews() {
        super.layoutSubviews()
        feld.frame = bounds
        traeger?.frame = feld.bounds
        bildAnsicht.frame = traeger?.bounds ?? .zero
    }
}
