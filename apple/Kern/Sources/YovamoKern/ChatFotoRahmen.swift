import Foundation

/// Fotos in der Chat-Blase ohne Rahmen wie WhatsApp (Ferdinand 19.12.2026, IMG_3507/3508)
public enum ChatFotoRahmen: Equatable, Sendable {
    /// kein Foto in der Blase
    case ohneFoto
    /// nur Foto(s): keine Blase drumherum, kein Zipfel
    case nurFoto
    /// Foto(s) mit Bildunterschrift: Foto bündig oben und an den Seiten, Text darunter in der Blase
    case buendig
    /// mit Zitat oder Sprachnachricht: 4 pt Rand um den Inhalt (wie bisher)
    case mitRand

    public static func art(fotos: Bool, zitat: Bool, sprache: Bool, text: Bool) -> ChatFotoRahmen {
        if zitat || sprache { return fotos ? .mitRand : .ohneFoto }
        guard fotos else { return .ohneFoto }
        return text ? .buendig : .nurFoto
    }
}
