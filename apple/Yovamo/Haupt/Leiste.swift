import SwiftUI

/// Leiste unten = Apples TabView (Ferdinand 13.12.2026 16:31: „wir bleiben bei 5 wie von Apple“).
/// Diese Hilfen bleiben, damit die Bereiche nicht von der Umsetzung abhängen:
extension View {
    /// Blendet die Leiste aus, solange diese Ansicht zu sehen ist (z. B. Chat-Gespräch).
    func ohneLeiste() -> some View { toolbar(.hidden, for: .tabBar) }

    /// Scrollen macht die Leiste klein – erledigt die TabView selbst (`tabBarMinimizeBehavior(.onScrollDown)`).
    func leisteScrollen() -> some View { self }
}
