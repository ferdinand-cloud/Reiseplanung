import SwiftUI

/// Unterkunft auf der Karte (Web `mkiHotel`): dunkles, abgerundetes Quadrat mit weißem Rand und Bett;
/// Unterkünfte, die nicht zum gewählten Tag gehören, blasser (Deckkraft 0,6 wie im Web).
struct UnterkunftMarke: View {
    let an: Bool

    var body: some View {
        Image(systemName: "bed.double.fill")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 21, height: 21)
            .background(Color(hex: 0x17212C), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(2.5)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
            .opacity(an ? 1 : 0.6)
            .padding(6)
            .accessibilityLabel("Unterkunft")
    }
}
