import Foundation

/// Chat › Plus: Fotos hochwischen wie WhatsApp (Ferdinand 19.12.2026, IMG_3546/IMG_3547, BEWEGUNG 2 Nr. 10).
/// Halbhoch stehen oben die Kacheln (Fotos, Kamera, …), darunter das Fotoraster. Wischt man im Raster nach oben,
/// wächst der Bereich mit dem Finger (Apples Blatt) – und das Raster rückt **im** Bereich zusätzlich nach oben,
/// von unter den Kacheln bis unter den Kopf. Auf dem Bildschirm steigt es also schneller als die Oberkante des Bereichs
/// und legt sich über die Kacheln. In der Restlücke zwischen Raster und Oberkante blendet der Kopf ein (× · Fotos|Alben · HD).
/// Alles hängt nur an der aktuellen Höhe des Bereichs: Ziehen, Loslassen und Antippen ergeben dieselben Bilder.
public enum ChatPlusAufzug {
    /// Wie weit der Bereich von halbhoch (0) nach hoch (1) gezogen ist
    public static func fortschritt(hoehe: Double, halb: Double, hoch: Double) -> Double {
        guard hoch > halb + 1 else { return hoehe >= hoch ? 1 : 0 }
        return min(1, max(0, (hoehe - halb) / (hoch - halb)))
    }

    /// Oberkante des Fotorasters im Bereich (von dessen Oberkante gemessen): halbhoch direkt unter den Kacheln,
    /// hoch direkt unter dem Kopf; dazwischen gleichmäßig mit dem Finger (kein Nachlaufen, kein Vorlaufen)
    public static func rasterOben(_ p: Double, kachelnUnten: Double, kopf: Double) -> Double {
        kachelnUnten + (kopf - kachelnUnten) * min(1, max(0, p))
    }

    /// Kopf (× · Fotos|Alben · HD) erst in der zweiten Hälfte: er erscheint in der Restlücke über dem Raster,
    /// sobald dort Platz für ihn ist, und steht ganz, bevor der Bereich oben ist
    public static func kopfDeckkraft(_ p: Double) -> Double {
        min(1, max(0, (p - 0.55) / 0.35))
    }

    /// Kacheln treten zurück, während das Raster sich darüberlegt (in der Lücke darüber sollen sie nicht stehen bleiben)
    public static func kachelDeckkraft(_ p: Double) -> Double {
        1 - min(1, max(0, (p - 0.15) / 0.5))
    }

    /// Steigung auf dem Bildschirm im Verhältnis zur Oberkante des Bereichs: > 1 = Raster schneller als die Oberkante
    public static func rasterTempo(halb: Double, hoch: Double, kachelnUnten: Double, kopf: Double) -> Double {
        let oberkante = hoch - halb
        guard oberkante > 0 else { return 1 }
        return (oberkante + (kachelnUnten - kopf)) / oberkante
    }

    /// Ein Sprung statt Fingerzug (Antippen „Fotos“, ×, Einrasten durch das System): dann gleitet der Inhalt mit der
    /// Feder hinterher, statt in einem Bild umzuspringen. Ein Fingerzug ändert die Höhe je Bild nur wenig.
    public static func istSprung(_ alt: Double, _ neu: Double) -> Bool { abs(neu - alt) > 0.15 }
}
