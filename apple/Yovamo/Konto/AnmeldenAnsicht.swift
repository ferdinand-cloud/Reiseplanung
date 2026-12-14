import SwiftUI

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
                if feld == nil {
                    Image("anmelde-bild")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, -20)   // volle Breite trotz Rand der Spalte
                        .accessibilityHidden(true)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Image("logo-start")
                    .resizable()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    .padding(.top, feld == nil ? 4 : 40)
                Text("Yovamo")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                    .padding(.top, 12)
                Text("Planen, empfehlen, bewerten – mit Freunden.")
                    .font(.system(size: 15))
                    .foregroundStyle(Farbe.leise)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                    .padding(.bottom, 22)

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
                .disabled(email.isEmpty || passwort.isEmpty || konto.arbeitet)
                .padding(.top, 16)

                HStack(spacing: 4) {
                    Text("Noch kein Konto?").foregroundStyle(Farbe.leise)
                    Button("Konto erstellen") { feld = nil; neu = true }
                        .fontWeight(.semibold)
                        .foregroundStyle(Farbe.akzent)
                }
                .font(.system(size: 14.5))
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 20)
            .animation(.smooth(duration: 0.35), value: feld == nil)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color("StartGrund").ignoresSafeArea())
        .sheet(isPresented: $vergessen) {
            PasswortVergessenBereich(email: email.trimmingCharacters(in: .whitespaces)) { m in
                if email.trimmingCharacters(in: .whitespaces).isEmpty { email = m }
            }
        }
        .sheet(isPresented: $neu) {
            KontoErstellenBereich(email: email.trimmingCharacters(in: .whitespaces))
        }
    }

    private func absenden() {
        guard !email.isEmpty, !passwort.isEmpty else { return }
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
