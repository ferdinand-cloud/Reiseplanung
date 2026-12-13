import SwiftUI

/// Erste Fassung der Anmeldung. Registrieren und „Passwort vergessen“ folgen
/// (bis dahin in der Web-App). Gestaltung nach „Helles Glas, Pastell-Tage“.
struct AnmeldenAnsicht: View {
    @Environment(KontoModell.self) private var konto
    @State private var email = ""
    @State private var passwort = ""
    @FocusState private var feld: Feld?

    enum Feld { case email, passwort }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Farbe.akzent)
                    .padding(.top, 64)
                Text("Yovamo")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                    .padding(.bottom, 18)

                TextField("E-Mail", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($feld, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { feld = .passwort }
                    .modifier(Kapselfeld())

                SecureField("Passwort", text: $passwort)
                    .textContentType(.password)
                    .focused($feld, equals: .passwort)
                    .submitLabel(.go)
                    .onSubmit(absenden)
                    .modifier(Kapselfeld())

                if let f = konto.fehler {
                    Text(f)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                }

                Button(action: absenden) {
                    Group {
                        if konto.arbeitet { ProgressView().tint(.white) } else { Text("Anmelden") }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.glassProminent)
                .disabled(email.isEmpty || passwort.isEmpty || konto.arbeitet)
                .padding(.top, 6)

                Text("Neues Konto oder Passwort vergessen: vorerst in der Web-App.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Farbe.leise)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Farbe.grund.ignoresSafeArea())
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
