import SwiftUI
import YovamoKern

/// Tavi in den Bereichen (Web 28-tavi-bereiche.js, Mischform „Knopf mit Hinweis“, Ferdinand 11.12.2026).
/// Nur Oberfläche, die KI ist noch nicht angebunden.
/// - `TaviKnopf(kontext:)` in den Kopf einer Stelle setzen (Reiseseite, Zielseite, Ortskarte, Gruppen-/Reisechat,
///   fremdes Profil, Tipps zur Ankündigung). Antippen öffnet den KI-Chat mit Kontext.
/// - Gibt es einen Anlass (leerer Tag, Reise gerade vorbei, viele gemerkte Orte, viele Tipps), erscheint höchstens
///   einmal am Tag je Anlass eine Sprechblase am Knopf (~6 s), danach bleibt ein Punkt, bis der Vorschlag angesehen ist.
///   × schließt nur jetzt. Sprechblase antippen → Vorschlagsblatt zum Abhaken.
struct TaviKnopf: View {
    let kontext: TaviKontext
    /// Größe wie die runden Kopfknöpfe der Stelle
    var groesse: CGFloat = 36
    /// false = keine eigene Sprechblase (im Navigationskopf: Popover aus Toolbar-Knöpfen sitzt unter iOS 26 falsch und
    /// sperrt die Seite, die Stelle zeigt dann `TaviHinweisBlase` unter dem Kopf)
    var mitBlase = true

    @State private var chatOffen = false
    @State private var vorschlagOffen = false
    @State private var blase = false
    @State private var gesehen = false
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    private var anlass: TaviAnlass? { kontext.anlass }
    private var punkt: Bool { anlass.map { !gesehen && !TaviMerker.angesehen($0.schluessel) } ?? false }

    var body: some View {
        Button {
            blase = false
            chatOffen = true
        } label: {
            Image("tavi")
                .resizable()
                .scaledToFit()
                .padding(groesse * 0.14)
                .frame(width: groesse, height: groesse)
                .overlay(alignment: .topTrailing) {
                    if punkt {
                        AkzentGlas(form: Circle()).frame(width: 9, height: 9)
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .transition(.scale)
                    }
                }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(punkt ? "Tavi fragen – \(anlass?.kurz ?? "")" : "Tavi fragen")
        // Sprechblase: iOS-Popover am Knopf, schwebt über dem Inhalt; Tipp daneben schließt
        .popover(isPresented: $blase, arrowEdge: .top) {
            if let a = anlass { sprechblase(a).presentationCompactAdaptation(.popover) }
        }
        .sheet(isPresented: $chatOffen) {
            TaviBlatt(lage: .welt, kontext: kontext).presentationDetents([.large]).blattGrund()
        }
        .sheet(isPresented: $vorschlagOffen) {
            if let a = anlass {
                TaviVorschlagBlatt(anlass: a) { vorschlagOffen = false; chatOffen = true }
                    .presentationDetents([.medium, .large])
                    .blattGrund()
            }
        }
        .task(id: anlass?.schluessel) { if mitBlase { await hinweisZeigen() } }
    }

    private func sprechblase(_ a: TaviAnlass) -> some View {
        HStack(spacing: 6) {
            Button {
                blase = false
                ansehen(a)
                vorschlagOffen = true
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.kurz).font(.footnote).foregroundStyle(Farbe.leise)
                    Text(a.frage).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                }
                .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            Button { blase = false } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)) }
                .buttonStyle(.plain)
                .foregroundStyle(Farbe.leise)
                .frame(width: 28, height: 28)
                .accessibilityLabel("Hinweis schließen")
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: 260)
    }

    /// Einmal am Tag je Anlass, nach dem Einfahren der Seite (Web tvHintLater 750 ms), ~6 s sichtbar
    private func hinweisZeigen() async {
        guard let a = anlass, !TaviMerker.angesehen(a.schluessel), !TaviMerker.heuteGezeigt(a.schluessel) else { return }
        try? await Task.sleep(for: .milliseconds(750))
        guard !Task.isCancelled, !chatOffen, !vorschlagOffen else { return }
        TaviMerker.gezeigt(a.schluessel)
        blase = true
        try? await Task.sleep(for: .seconds(6))
        blase = false
    }

    private func ansehen(_ a: TaviAnlass) {
        TaviMerker.ansehen(a.schluessel)
        withAnimation(wenigBewegung ? nil : Bewegung.bereich) { gesehen = true }
    }
}

/// Sprechblase ohne Popover für Tavi-Knöpfe im Navigationskopf (`TaviKnopf(mitBlase: false)`): schwebt oben rechts unter
/// dem Kopf, blockiert nichts (Zurück bleibt bedienbar), gleiche Regeln wie am Knopf (einmal am Tag je Anlass, ~6 s).
/// Einbau: `.overlay(alignment: .topTrailing) { TaviHinweisBlase(kontext: …) }` an der Seite.
struct TaviHinweisBlase: View {
    let kontext: TaviKontext
    @State private var zeigen = false
    @State private var vorschlagOffen = false
    @State private var chatOffen = false
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    private var anlass: TaviAnlass? { kontext.anlass }

    var body: some View {
        Group {
            if zeigen, let a = anlass {
                HStack(spacing: 6) {
                    Button {
                        TaviMerker.ansehen(a.schluessel)
                        zeigen = false
                        vorschlagOffen = true
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.kurz).font(.footnote).foregroundStyle(Farbe.leise)
                            Text(a.frage).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                        }
                        .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    Button { withAnimation(.smooth(duration: 0.25)) { zeigen = false } } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Farbe.leise)
                    .frame(width: 28, height: 28)
                    .accessibilityLabel("Hinweis schließen")
                }
                .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 10)
                .frame(maxWidth: 260, alignment: .leading)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.trailing, 14)
                .padding(.top, 6)
                .transition(wenigBewegung ? .opacity : .scale(scale: 0.6, anchor: .topTrailing).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: zeigen)
        .sheet(isPresented: $vorschlagOffen) {
            if let a = anlass {
                TaviVorschlagBlatt(anlass: a) { vorschlagOffen = false; chatOffen = true }
                    .presentationDetents([.medium, .large])
                    .blattGrund()
            }
        }
        .sheet(isPresented: $chatOffen) {
            TaviBlatt(lage: .welt, kontext: kontext).presentationDetents([.large]).blattGrund()
        }
        .task(id: anlass?.schluessel) {
            guard let a = anlass, !TaviMerker.angesehen(a.schluessel), !TaviMerker.heuteGezeigt(a.schluessel) else { return }
            try? await Task.sleep(for: .milliseconds(750))
            guard !Task.isCancelled else { return }
            TaviMerker.gezeigt(a.schluessel)
            zeigen = true
            try? await Task.sleep(for: .seconds(6))
            zeigen = false
        }
    }
}

/// Vorschlagsblatt zum Abhaken (Web tvSheet): Zeilen mit Haken, Hauptaktion „Kommt bald“, „Mit Tavi anpassen“ → Chat
struct TaviVorschlagBlatt: View {
    let anlass: TaviAnlass
    let mitTavi: () -> Void
    @State private var aus: Set<Int> = []
    @State private var baldHinweis = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BereichKopf(titel: anlass.titel)
            HStack(alignment: .top, spacing: 10) {
                Image("tavi").resizable().scaledToFit().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Beispiel").font(.caption.weight(.semibold)).foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 8).padding(.vertical, 2).background(Farbe.feld, in: Capsule())
                    Text(anlass.einleitung).font(.subheadline).foregroundStyle(Farbe.text)
                }
            }
            VStack(spacing: 0) {
                ForEach(Array(anlass.zeilen.enumerated()), id: \.offset) { i, z in
                    Button {
                        if aus.contains(i) { aus.remove(i) } else { aus.insert(i) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: aus.contains(i) ? "circle" : "checkmark.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(aus.contains(i) ? Farbe.leise : Farbe.akzent)
                                .contentTransition(.symbolEffect(.replace))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(z.titel).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                                Text(z.text).font(.footnote).foregroundStyle(Farbe.leise)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: aus)
                    if i < anlass.zeilen.count - 1 { Divider() }
                }
            }
            Text(anlass.hinweis).font(.footnote).foregroundStyle(Farbe.leise)
            Text("So könnte es aussehen. Tavi kommt bald.").font(.footnote.italic()).foregroundStyle(Farbe.leise)
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Button { baldHinweis = true } label: {
                    HStack(spacing: 8) {
                        Text(anlass.los)
                        Text("Kommt bald").font(.caption.weight(.semibold))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(.white.opacity(0.25), in: Capsule())
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                Button("Mit Tavi anpassen", action: mitTavi)
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(20)
        .bereich()
        .alert("Kommt bald", isPresented: $baldHinweis) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Tavi kann das in dieser Version noch nicht übernehmen.")
        }
    }
}

// MARK: Daten

/// Kontext je Stelle (Web tvCtx): Untertitel, wobei Tavi hilft, Vorschläge mit Musterantwort, Anlass
nonisolated struct TaviKontext: Sendable {
    var untertitel: String
    var was: String
    var vorschlaege: [TaviText.Vorschlag]
    var zusatz: String?
    var anlass: TaviAnlass?

    /// Begrüßung wie Web tvWelcome
    var begruessung: String {
        "Hallo, ich bin Tavi! Bald helfe ich dir hier bei \(was), zum Beispiel:\n\n"
            + vorschlaege.map { "• „\($0.frage)“" }.joined(separator: "\n")
            + (zusatz.map { "\n\n" + $0 } ?? "")
            + (anlass.map { "\n\nMir ist aufgefallen: \($0.kurz). Ich habe dazu einen Vorschlag vorbereitet." } ?? "")
            + "\n\n_In der aktuellen Version bin ich noch nicht verfügbar. Tipp auf einen Vorschlag, um ein Beispiel zu sehen._"
    }

    private static func ex(_ e: String, _ p: [String], _ s: String? = nil) -> String {
        "_Beispiel_\n\n" + e + "\n\n" + p.map { "• " + $0 }.joined(separator: "\n") + (s.map { "\n\n" + $0 } ?? "")
            + "\n\n_So könnte die Antwort aussehen. Der KI-Assistent kommt bald._"
    }

    private static func aus(_ frage: String) -> TaviText.Vorschlag {
        .init(frage: frage, antwort: TaviText.antwort(auf: frage))
    }

    /// Reiseseite: vorbei → Rückblick-Vorschläge, sonst Planen; Anlass leerer Tag bzw. Rückblick
    static func reise(_ r: Reise, beobachter: Bool = false) -> TaviKontext {
        let heute = heuteSchluessel()
        let vorbei = !r.ende.isEmpty && r.ende < heute
        let v: [TaviText.Vorschlag] = vorbei ? [
            aus("Erstell mir einen Rückblick meiner letzten Reise"),
            .init(frage: "Welche Orte haben mir am besten gefallen?", antwort: ex("Nach deinen Bewertungen und Fotos:", ["**Café am Markt** – „Must Have“, zweimal besucht", "**Aussichtspunkt** – 14 Fotos, „Outstanding“", "**Markthalle** – „Very Good“"])),
            .init(frage: "Was empfehle ich Freunden von dieser Reise?", antwort: ex("Ein Entwurf für deine Empfehlung:", ["**Unbedingt**: Sonnenuntergang am Aussichtspunkt", "**Essen**: Markthalle vor 12 Uhr", "**Lieber nicht**: Hafenrundfahrt am Wochenende, sehr voll"], "Du entscheidest, was du teilst.")),
        ] : [aus("Schlag mir einen Tagesplan vor"), aus("Wer von meinen Freunden war schon dort?"), aus("Füll meine Platzhalter mit Tipps von Freunden")]
        let name = r.name.isEmpty ? "Reise" : r.name
        return .init(untertitel: "Zu deiner Reise \(r.name)", was: "deiner Reise „\(name)“", vorschlaege: v,
                     anlass: beobachter ? nil : TaviAnlass.reise(r, heute: heute))
    }

    /// Zielseite (Gemerkt): Anlass ab 10 gemerkten Orten ohne geplante Reise dorthin
    static func ziel(name: String, gemerkt: Int, reiseGeplant: Bool, id: String) -> TaviKontext {
        .init(untertitel: "Zu deinem Ziel \(name)", was: "deinen gemerkten Orten in „\(name)“",
              vorschlaege: [aus("Mach aus meinen gemerkten Orten eine Reise"),
                            .init(frage: "Welche gemerkten Orte liegen nah beieinander?", antwort: ex("Drei Gruppen, jeweils zu Fuß erreichbar:", ["**Altstadt**: 6 Orte, zusammen etwa 2 km", "**Am Hafen**: 4 Orte", "**Westlich vom Park**: 3 Orte"], "Daraus lassen sich gut drei halbe Tage machen.")),
                            aus("Wer von meinen Freunden war schon dort?")],
              anlass: gemerkt >= 10 && !reiseGeplant ? .init(
                schluessel: "gem:\(id)", kurz: "\(gemerkt) Orte in \(name) gemerkt", frage: "Reise daraus machen?", titel: "Reise aus Gemerktem",
                einleitung: "Wie lange und wie voll sollen die Tage sein? Für 3 entspannte Tage passen 12 von 30 Orten, zum Beispiel:",
                zeilen: [.init(titel: "Café am Markt", text: "von Hannah empfohlen"), .init(titel: "Aussichtspunkt", text: "nah an deiner Unterkunft"),
                         .init(titel: "Altstadt-Viertel", text: "liegt auf dem Weg nach dem Museum")],
                los: "Reise-Entwurf ansehen", hinweis: "Der Rest bleibt in Gemerkt.") : nil)
    }

    /// Ortskarte
    static func ort(_ name: String) -> TaviKontext {
        let n = name.isEmpty ? "diesem Ort" : name
        return .init(untertitel: "Zu „\(n)“", was: "„\(n)“", vorschlaege: [
            .init(frage: "Was sagen Freunde dazu?", antwort: ex("Zwei deiner Freunde waren schon hier:", ["**Hannah** (Mai 2025): „Must Have“ – „Zum Sonnenuntergang kommen“", "**Jonas** (Okt. 2024): „Morgens fast leer, Kaffee am Kiosk“"])),
            .init(frage: "Passt das in meine Reise?", antwort: ex("Gut möglich:", ["**Tag 3** ist noch frei und liegt in der Nähe", "**Zu Fuß** etwa 12 Min. von deiner Unterkunft", "**Beste Zeit**: abends"])),
            .init(frage: "Was liegt in der Nähe?", antwort: ex("In der Nähe, von Freunden bewertet:", ["**Kleines Café** – 200 m, Hannah: „Very Good“", "**Buchladen** – 450 m, Jonas: „Nice“"])),
        ])
    }

    /// Gruppen-/Reisechat: nur für mich
    static func chat(_ name: String) -> TaviKontext {
        .init(untertitel: "Zu „\(name)“, nur für dich", was: "diesem Chat", vorschlaege: [
            .init(frage: "Was habe ich verpasst?", antwort: ex("Seit gestern Abend, 42 Nachrichten:", ["**Beschlossen**: Abflug Freitag 7:40, Treffen um 6:00 am Gate", "**Offen**: Hannah fragt, wer nach Sintra mitkommt", "**Idee**: Jonas schlägt einen Fado-Abend vor"], "Nur du siehst diese Zusammenfassung.")),
            .init(frage: "Was ist noch offen?", antwort: ex("Noch nicht geklärt:", ["Wer bucht die Bootstour?", "Restaurant für Samstag – zwei Vorschläge, keine Mehrheit", "Hannah fragt nach einer SIM-Karte"])),
            .init(frage: "Wann treffen wir uns?", antwort: ex("Zuletzt im Chat vereinbart:", ["**Freitag 6:00** am Gate", "**Samstag 9:30** am Hotel"])),
        ], zusatz: "Ich fasse nur zusammen, wenn du mich fragst, und nur für dich. Die anderen sehen davon nichts.")
    }

    /// Fremdes Profil (Creator: Tipps als Liste)
    static func profil(_ name: String, creator: Bool) -> TaviKontext {
        let n = name.isEmpty ? "diesem Profil" : name, s = name.isEmpty ? "sie" : name
        let v: [TaviText.Vorschlag] = creator ? [
            .init(frage: "Mach aus den Tipps eine Liste", antwort: ex("Liste „Lissabon von Anna“ mit 9 Orten:", ["**4 × Essen und Trinken**: Bäckerei am Hafen, kleines Lokal in der Altstadt …", "**3 × Aussicht**: zwei Aussichtspunkte, ein Dachcafé", "**2 × Viertel**"], "3 davon hast du schon gemerkt.")),
            .init(frage: "Was davon passt zu meiner Reise?", antwort: ex("Zu deiner nächsten Reise passen:", ["**5 Tipps** liegen in deinem Reiseziel", "**2** davon nah an deiner Unterkunft"])),
            .init(frage: "Welche Tipps gibt es fürs Essen?", antwort: ex("Essen und Trinken aus den Tipps:", ["**Bäckerei am Hafen** – „Must Have“", "**Markthalle** – „Very Good“", "**Kleines Lokal** – „Nice“"])),
        ] : [
            .init(frage: "Wo war \(s) schon überall?", antwort: ex("Bisher freigegeben:", ["**9 Reisen** in 6 Ländern", "**Zuletzt**: Kopenhagen, Okt. 2025", "**Am häufigsten**: Portugal"])),
            .init(frage: "Was hat \(s) am besten bewertet?", antwort: ex("Mit „Outstanding“ und „Must Have“:", ["**Aussichtspunkt** in Lissabon", "**Rösterei** in Kopenhagen", "**Strandbar** an der Algarve"])),
            .init(frage: "Welche Tipps passen zu meiner Reise?", antwort: ex("Zu deiner nächsten Reise passen:", ["**3 Orte**, die du noch nicht gemerkt hast", "**1 Café** nah an deiner Unterkunft"])),
        ]
        return .init(untertitel: "Zu \(n)", was: "den Reisen und Tipps von \(n)", vorschlaege: v)
    }

    /// Tipps zur Ankündigung: Anlass ab 5 Tipps
    static func tipps(ziel: String, id: String, anzahl: Int, personen: Int) -> TaviKontext {
        .init(untertitel: "Zu deiner Ankündigung \(ziel)", was: "den Tipps zu deiner Ankündigung", vorschlaege: [
            aus("Fass die Tipps zu meiner Ankündigung zusammen"),
            .init(frage: "Welche Tipps nennen mehrere?", antwort: ex("Mehrfach genannt:", ["**Bäckerei am Hafen** – 3 ×", "**Markthalle** – 2 ×"])),
            .init(frage: "Merk mir die besten Tipps", antwort: ex("Ich würde diese 6 Orte merken:", ["**3** mehrfach genannt", "**2** mit „Must Have“", "**1** Geheimtipp von Jonas"], "Du bestätigst, bevor etwas gemerkt wird.")),
        ], anlass: anzahl >= 5 ? .init(
            schluessel: "tips:\(id)", kurz: "\(anzahl) Tipps von \(personen) \(personen == 1 ? "Person" : "Personen")", frage: "Tipps bündeln?",
            titel: "Tipps gebündelt", einleitung: "Kurz gefasst:",
            zeilen: [.init(titel: "3 × genannt", text: "Bäckerei am Hafen (Hannah, Mira, Tom)"),
                     .init(titel: "Essen", text: "Markthalle vor 12 Uhr, kleines Lokal nur mit Reservierung"),
                     .init(titel: "Geheimtipp", text: "Kiosk am Aussichtspunkt, von Jonas")],
            los: "6 Orte merken", hinweis: "Soll ich die meistgenannten Orte merken?") : nil)
    }

    /// Antwort auf einen Vorschlag dieser Stelle, sonst die allgemeine
    func antwort(auf frage: String) -> String {
        vorschlaege.first { $0.frage == frage }?.antwort ?? TaviText.antwort(auf: frage)
    }
}

/// Anlass für Sprechblase und Vorschlagsblatt (Web tvAnlass)
nonisolated struct TaviAnlass: Sendable, Equatable {
    nonisolated struct Zeile: Sendable, Equatable { let titel: String; let text: String }
    let schluessel: String
    let kurz: String
    let frage: String
    let titel: String
    let einleitung: String
    let zeilen: [Zeile]
    let los: String
    let hinweis: String

    /// Reise vorbei (≤ 14 Tage) → Rückblick-Entwurf; sonst erster leerer Tag ab heute → Plan vorschlagen
    static func reise(_ r: Reise, heute: String) -> TaviAnlass? {
        guard !r.start.isEmpty, !r.ende.isEmpty else { return nil }
        if r.ende < heute {
            guard r.start <= heute, r.ende >= Self.tageVorher(heute, 14) else { return nil }
            return .init(schluessel: "rueck:\(r.id)", kurz: "„\(r.name.isEmpty ? "Reise" : r.name)“ ist vorbei", frage: "Rückblick-Entwurf erstellen?",
                         titel: "Rückblick-Entwurf", einleitung: "Aus deinen Fotos und Orten:",
                         zeilen: [.init(titel: "Highlight", text: "Sonnenuntergang am Strand, 14 Fotos"),
                                  .init(titel: "Lieblingsort", text: "Kleines Café am Markt, zweimal besucht"),
                                  .init(titel: "Text-Entwurf", text: "„Vier Tage voller Sonne, viel zu Fuß, wenig Regen.“")],
                         los: "Entwurf bearbeiten", hinweis: "Der Text ist ein Entwurf. Du kannst alles ändern.")
        }
        guard let d = r.tage.first(where: { t in t.schluessel >= heute && !r.stopps(t.schluessel).contains { $0.art != "hotel" } }) else { return nil }
        return .init(schluessel: "leer:\(r.id):\(d.schluessel)", kurz: "Tag \(d.nummer) ist noch leer", frage: "Plan vorschlagen?",
                     titel: "Vorschlag für Tag \(d.nummer)", einleitung: "Ein ruhiger Tag in der Altstadt:",
                     zeilen: [.init(titel: "Vormittag", text: "Altstadt zu Fuß, Kaffee am Markt"),
                              .init(titel: "Mittag", text: "Markthalle, von Jonas empfohlen"),
                              .init(titel: "Abend", text: "Aussichtspunkt zum Sonnenuntergang, Hannahs „Must Have“")],
                     los: "In Tag \(d.nummer) übernehmen", hinweis: "Du entscheidest, was in den Plan kommt.")
    }

    private static func tageVorher(_ tag: String, _ n: Int) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: tag), let v = Calendar(identifier: .gregorian).date(byAdding: .day, value: -n, to: d) else { return tag }
        return f.string(from: v)
    }
}

/// Je Anlass: angesehen (kein Punkt mehr) und Tag der letzten Sprechblase (Web localStorage „rp-tavi“)
nonisolated enum TaviMerker {
    private static let schluessel = "rp-tavi"

    private static var stand: [String: [String: String]] {
        get { UserDefaults.standard.dictionary(forKey: schluessel) as? [String: [String: String]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: schluessel) }
    }

    static func angesehen(_ k: String) -> Bool { stand[k]?["s"] == "1" }
    static func heuteGezeigt(_ k: String) -> Bool { stand[k]?["d"] == heuteSchluessel() }
    static func gezeigt(_ k: String) { var s = stand; s[k, default: [:]]["d"] = heuteSchluessel(); stand = s }
    static func ansehen(_ k: String) { var s = stand; s[k, default: [:]]["s"] = "1"; stand = s }
}
