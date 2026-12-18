import Foundation

/// Blurhash (woltapp/blurhash, MIT): ein unscharfes Vorschaubild in ~30 Zeichen.
/// Speicherkonzept 17.12.2026: jede neue Chat-Foto-Nachricht trägt `al[i].bh`. Nach 30 Tagen löscht der Server das
/// Foto; die Vorschau bleibt, und die Web-App zeigt Chat-Fotos nur so („In der App öffnen · 30 Tage verfügbar“).
public enum Blurhash {
    static let zeichen = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#$%*+,-.:;=?@[]^_{|}~")

    /// `rgba`: Pixel zeilenweise, je 4 Byte (Alpha wird ignoriert). Empfohlen: Bild vorher auf ~32 px verkleinern.
    public static func kodieren(rgba: [UInt8], breite w: Int, hoehe h: Int, x: Int = 4, y: Int = 3) -> String? {
        guard w > 0, h > 0, rgba.count >= w * h * 4, (1...9).contains(x), (1...9).contains(y) else { return nil }
        var linear = [Double](repeating: 0, count: w * h * 3)
        for i in 0..<(w * h) {
            linear[i * 3] = srgbZuLinear(rgba[i * 4])
            linear[i * 3 + 1] = srgbZuLinear(rgba[i * 4 + 1])
            linear[i * 3 + 2] = srgbZuLinear(rgba[i * 4 + 2])
        }
        var faktoren: [(Double, Double, Double)] = []
        for j in 0..<y {
            for i in 0..<x {
                let norm: Double = (i == 0 && j == 0) ? 1 : 2
                var r = 0.0, g = 0.0, b = 0.0
                for py in 0..<h {
                    let cy = cos(Double.pi * Double(j) * Double(py) / Double(h))
                    for px in 0..<w {
                        let basis = cos(Double.pi * Double(i) * Double(px) / Double(w)) * cy
                        let k = (py * w + px) * 3
                        r += basis * linear[k]; g += basis * linear[k + 1]; b += basis * linear[k + 2]
                    }
                }
                let s = norm / Double(w * h)
                faktoren.append((r * s, g * s, b * s))
            }
        }
        var hash = kodiere83((x - 1) + (y - 1) * 9, laenge: 1)
        let ac = faktoren.dropFirst()
        let hoechster: Double
        if ac.isEmpty {
            hash += kodiere83(0, laenge: 1)
            hoechster = 1
        } else {
            let m = ac.map { max(abs($0.0), abs($0.1), abs($0.2)) }.max() ?? 0
            let q = max(0, min(82, Int((m * 166 - 0.5).rounded(.down))))
            hoechster = Double(q + 1) / 166
            hash += kodiere83(q, laenge: 1)
        }
        let dc = faktoren[0]
        hash += kodiere83((linearZuSrgb(dc.0) << 16) + (linearZuSrgb(dc.1) << 8) + linearZuSrgb(dc.2), laenge: 4)
        for f in ac {
            func q(_ v: Double) -> Int { max(0, min(18, Int((vorzeichenPotenz(v / hoechster, 0.5) * 9 + 9.5).rounded(.down)))) }
            hash += kodiere83(q(f.0) * 19 * 19 + q(f.1) * 19 + q(f.2), laenge: 2)
        }
        return hash
    }

    /// Mittlere Farbe (DC-Anteil) als sRGB 0…255 – für Tests und als Hintergrund, bevor das Bild gezeichnet ist
    public static func mittelfarbe(_ hash: String) -> (Int, Int, Int)? {
        let z = Array(hash)
        guard z.count >= 6 else { return nil }
        var v = 0
        for c in z[2..<6] { guard let i = zeichen.firstIndex(of: c) else { return nil }; v = v * 83 + i }
        return (v >> 16, (v >> 8) & 255, v & 255)
    }

    static func kodiere83(_ wert: Int, laenge: Int) -> String {
        var s = ""
        for i in 1...laenge {
            var teiler = 1
            for _ in 0..<(laenge - i) { teiler *= 83 }
            s.append(zeichen[(wert / teiler) % 83])
        }
        return s
    }

    static func srgbZuLinear(_ b: UInt8) -> Double {
        let v = Double(b) / 255
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    static func linearZuSrgb(_ v: Double) -> Int {
        let c = max(0, min(1, v))
        return c <= 0.0031308 ? Int(c * 12.92 * 255 + 0.5) : Int((1.055 * pow(c, 1 / 2.4) - 0.055) * 255 + 0.5)
    }

    static func vorzeichenPotenz(_ v: Double, _ e: Double) -> Double { v < 0 ? -pow(-v, e) : pow(v, e) }
}
