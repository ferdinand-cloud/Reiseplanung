import SwiftUI

// Zuständig: Thread „Chat in der iPhone-App bauen“. Einstieg aus Hauptseiten (Reiter „Chats“).
struct ChatSeite: View {
    let uid: String

    var body: some View {
        BaldSeite(titel: "Chats", symbol: "bubble.left", text: "Deine Chats. Bis dahin in der Web-App.")
    }
}
