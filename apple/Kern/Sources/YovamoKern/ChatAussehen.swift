import Foundation

/// Chat-Design je Chat (Web 08b-chat-info.js `CHLBG`, `CHLME`, `chLook`, `chLookName`): gilt nur für mich und nur diesen Chat.
/// Gespeichert in `chcfg/{uid}/c/{cid}.look = {bg, me, pat, big}`, eigenes Foto in `.bgph` (data-URL, höchstens ~420 KB).
public struct ChatAussehen: Sendable, Hashable {
    public struct Farbe: Sendable, Hashable, Identifiable {
        public let k: String
        public let n: String
        /// Hex `#RRGGBB`, leer = Standard
        public let hex: String
        public let dunkel: Bool
        public var id: String { k }
    }

    public var bg = ""
    public var me = ""
    public var muster = false
    public var gross = false

    public init(bg: String = "", me: String = "", muster: Bool = false, gross: Bool = false) {
        self.bg = bg; self.me = me; self.muster = muster; self.gross = gross
    }

    public init(felder d: Any?) {
        let o = ChatFeld.karte(d)
        bg = ChatFeld.text(o["bg"]); me = ChatFeld.text(o["me"])
        muster = ChatFeld.wahr(o["pat"]); gross = ChatFeld.wahr(o["big"])
    }

    public var istStandard: Bool { bg.isEmpty && me.isEmpty && !muster && !gross }

    /// Wert für `look` (nil = Feld löschen)
    public var felder: [String: Any]? {
        istStandard ? nil : ["bg": bg, "me": me, "pat": muster, "big": gross]
    }

    /// `chLookName`
    public var name: String {
        if istStandard { return "Standard" }
        return bg.isEmpty ? "Angepasst" : Self.finde(Self.hintergruende, bg).n
    }

    public var hintergrund: Farbe { Self.finde(Self.hintergruende, bg) }
    /// Hell oder dunkel richtet sich nach dem gewählten Hintergrund, nicht nach dem Dunkelmodus des iPhones
    /// (sonst weiße Schrift auf hellem Grund, wie Web v1242); nil = Standard-Hintergrund, es gilt das iPhone.
    public var schemaDunkel: Bool? { bg.isEmpty ? nil : hintergrund.dunkel }
    public var blase: Farbe { Self.finde(Self.blasen, me) }

    public static func finde(_ L: [Farbe], _ k: String) -> Farbe { L.first { $0.k == k } ?? L[0] }

    private static func f(_ k: String, _ n: String, _ hex: String = "", dunkel: Bool = false) -> Farbe { Farbe(k: k, n: n, hex: hex, dunkel: dunkel) }

    public static let hintergruende: [Farbe] = [
        f("", "Standard"), f("meer", "Meer", "#E6EEF7"), f("himmel", "Himmel", "#E1F0F6"), f("minze", "Minze", "#E0F1EC"), f("wald", "Wald", "#E5F0E8"),
        f("zitrone", "Zitrone", "#F5F1DA"), f("sand", "Sand", "#F3ECE2"), f("pfirsich", "Pfirsich", "#F8E6DB"), f("rose", "Rosé", "#F6E3E4"),
        f("abend", "Abend", "#F2E6EE"), f("lavendel", "Lavendel", "#EAE6F5"), f("stein", "Stein", "#ECEBE8"),
        f("nacht", "Nacht", "#2B2F38", dunkel: true), f("schiefer", "Schiefer", "#34404F", dunkel: true), f("tanne", "Tanne", "#25332D", dunkel: true),
        f("foto", "Eigenes Foto"),
    ]
    public static let blasen: [Farbe] = [
        f("", "Blau"), f("meer", "Taubenblau", "#4E78B3"), f("indigo", "Indigo", "#6470BE"), f("petrol", "Petrol", "#398185"), f("wald", "Salbei", "#557F6A"),
        f("oliv", "Oliv", "#707B45"), f("senf", "Senf", "#917131"), f("sand", "Terrakotta", "#9C6B49"), f("koralle", "Koralle", "#B15F51"),
        f("rose", "Rosé", "#A4637E"), f("abend", "Flieder", "#8F6899"), f("pflaume", "Pflaume", "#86557F"), f("grau", "Grau", "#73767E"), f("graphit", "Graphit", "#3A3B40"),
    ]
    /// Größe des eigenen Hintergrundfotos (`CHLKMAX`)
    public static let fotoMax = 420_000
}
