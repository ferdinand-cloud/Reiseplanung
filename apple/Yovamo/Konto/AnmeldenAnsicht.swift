import SwiftUI
import UIKit

/// Anmeldung. „Vergessen?“ und „Konto erstellen“ öffnen Bereiche von unten (Konto/KontoErstellen.swift,
/// Fotos-Thread, docs/funktionen/01 1.2–1.4). Aufbau wie #gate der Web-App, Bild aus dem Web gerendert (Assets anmelde-bild).
struct AnmeldenAnsicht: View {
    @Environment(KontoModell.self) private var konto
    @State private var email = ""
    @State private var passwort = ""
    @FocusState private var feld: Feld?
    @State private var vergessen = false
    @State private var neu = false

    enum Feld { case email, passwort }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Aufbau wie das Anmeldefenster der Web-App (#gate): Bild mit Kartenhintergrund, Logo, Name, Untertitel,
                // eine Insel mit beiden Feldern, Hauptaktion, „Konto erstellen“. Mit Tastatur weicht das Bild (giFit).
                // Wie .gi-bgd: das Bild läuft nach unten weich in den Grund aus (Maske), oben setzt sich seine Farbe
                // unter der Statusleiste fort (Hintergrund unten). Mit Tastatur bleibt es stehen und wird nur kleiner (gi-kb).
                Image("anmelde-bild")
                    .resizable()
                    .aspectRatio(contentMode: feld == nil ? .fit : .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: feld == nil ? nil : 120)
                    .clipped()
                    .mask {
                        // Wie .gi-bgd läuft nur der Hintergrund aus, die Karte „Café Lisboa“ bleibt deckend
                        // (sie liegt im Bild bei 15–86 % Breite, 82–99 % Höhe; Abgleich 16.12.: war halb durchsichtig)
                        GeometryReader { g in
                            ZStack(alignment: .topLeading) {
                                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                                       .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                                if feld == nil {
                                    RoundedRectangle(cornerRadius: g.size.width * 0.045, style: .continuous)
                                        .frame(width: g.size.width * 0.72, height: g.size.height * 0.175)
                                        .offset(x: g.size.width * 0.143, y: g.size.height * 0.815)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, -20)   // volle Breite trotz Rand der Spalte
                    .accessibilityHidden(true)
                // Logo + Name: ohne Tastatur untereinander, mit Tastatur als Zeile links (wie #gate.gi-kb)
                let kopf = feld == nil ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                kopf {
                    Image("logo-start")
                        .resizable()
                        .frame(width: feld == nil ? 68 : 44, height: feld == nil ? 68 : 44)
                        .clipShape(RoundedRectangle(cornerRadius: feld == nil ? 19 : 12, style: .continuous))
                        .shadow(color: Color(red: 79 / 255, green: 116 / 255, blue: 150 / 255).opacity(0.28), radius: 11, y: 8)
                    Text("Yovamo")
                        .font(.system(size: feld == nil ? 28 : 22, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                    if feld != nil { Spacer(minLength: 0) }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, feld == nil ? 8 : 12)
                if feld == nil {
                    Text("Planen, empfehlen, bewerten – mit Freunden.")
                        .font(.system(size: 14.5))
                        .foregroundStyle(Farbe.leise)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                        .transition(.opacity)
                }
                Color.clear.frame(height: feld == nil ? 20 : 14)

                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Image(systemName: "envelope").foregroundStyle(Farbe.leise).frame(width: 22)
                        TextField("E-Mail", text: $email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($feld, equals: .email)
                            .submitLabel(.next)
                            .onSubmit { feld = .passwort }
                    }
                    .frame(minHeight: 52)
                    Divider().padding(.leading, 34)
                    HStack(spacing: 12) {
                        Image(systemName: "lock").foregroundStyle(Farbe.leise).frame(width: 22)
                        SecureField("Passwort", text: $passwort)
                            .textContentType(.password)
                            .focused($feld, equals: .passwort)
                            .submitLabel(.go)
                            .onSubmit(absenden)
                        Button("Vergessen?") { feld = nil; vergessen = true }
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Farbe.akzent)
                    }
                    .frame(minHeight: 52)
                }
                .font(.system(size: 16))
                .padding(.horizontal, 14)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                if let f = konto.fehler {
                    Text(f)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                        .padding(.top, 10)
                }

                Button(action: absenden) {
                    Group {
                        if konto.arbeitet { ProgressView().tint(.white) } else { Text("Anmelden").fontWeight(.semibold) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.glassProminent)
                .tint(Farbe.akzent)   // wie die Web-App immer blau; leere Felder meldet das Absenden (acctCreds)
                .disabled(konto.arbeitet)
                .padding(.top, 16)

                HStack(spacing: 4) {
                    Text("Noch kein Konto?").foregroundStyle(Farbe.leise)
                    Button("Konto erstellen") { feld = nil; neu = true }
                        .fontWeight(.semibold)
                        .foregroundStyle(Farbe.akzent)
                }
                .font(.system(size: 14.5))
                .padding(.top, 14)
                // Rundgang vor der Anmeldung (Ferdinand 24.12.2026)
                Button { feld = nil; RundgangModell.shared.oeffnen() } label: {
                    Text("Was ist Yovamo?").font(.system(size: 14.5, weight: .semibold)).padding(.horizontal, 8)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .tint(Farbe.akzent)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 20)
            .animation(.smooth(duration: 0.35), value: feld == nil)
        }
        .scrollGrundAus()
        .scrollDismissesKeyboard(.interactively)
        .background(alignment: .top) {
            // Farbe der Bildoberkante unter der Statusleiste (Bild beginnt wie in der Web-App erst unter ihr)
            Self.bildOben.frame(height: 0).ignoresSafeArea(edges: .top)
        }
        .background(Color("StartGrund").ignoresSafeArea())
        // Rundgang endet mit „Erste Reise anlegen“: dafür braucht es ein Konto
        .onChange(of: RundgangModell.shared.danach, initial: true) { _, d in
            guard d == .neueReise else { return }
            RundgangModell.shared.danach = nil
            Task { try? await Task.sleep(for: .milliseconds(500)); neu = true }
        }
        .sheet(isPresented: $vergessen) {
            PasswortVergessenBereich(email: email.trimmingCharacters(in: .whitespaces)) { m in
                if email.trimmingCharacters(in: .whitespaces).isEmpty { email = m }
            }
        }
        .sheet(isPresented: $neu) {
            KontoErstellenBereich(email: email.trimmingCharacters(in: .whitespaces))
        }
    }

    /// Oberkante von anmelde-bild (hell/dunkel), links → rechts, ausgemessen aus den Assets
    static let bildOben = LinearGradient(colors: [
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 53 / 255, green: 68 / 255, blue: 73 / 255, alpha: 1) : UIColor(red: 200 / 255, green: 215 / 255, blue: 216 / 255, alpha: 1) }),
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 52 / 255, green: 63 / 255, blue: 82 / 255, alpha: 1) : UIColor(red: 199 / 255, green: 210 / 255, blue: 226 / 255, alpha: 1) }),
    ], startPoint: .leading, endPoint: .trailing)

    private func absenden() {
        guard !email.isEmpty, !passwort.isEmpty else {
            konto.fehler = "Bitte E-Mail und Passwort eingeben."   // wie die Web-App
            feld = email.isEmpty ? .email : .passwort
            return
        }
        feld = nil
        Task { await konto.anmelden(email: email, passwort: passwort) }
    }
}

/// Graue, ganz runde Kapsel (46 pt) wie die Felder der Web-App
struct Kapselfeld: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 15.5))
            .padding(.horizontal, 18)
            .frame(height: 46)
            .background(Farbe.feld, in: Capsule())
    }
}
