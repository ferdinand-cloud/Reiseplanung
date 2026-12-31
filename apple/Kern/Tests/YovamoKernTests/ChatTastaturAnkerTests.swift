import Foundation
import Testing
@testable import YovamoKern

/// Tastatur auf im Chat: neueste Nachricht bleibt über der Eingabe sichtbar (Ferdinand 25.12.2026)
@Suite("Chat: Tastatur – Verlauf bleibt an der Eingabe")
struct ChatTastaturAnkerTests {
    @Test func amEndeBleibtAmEnde() {
        // Ende vorher 1000, Tastatur +300 → neues Ende 1300, Stelle stand still bei 1000
        #expect(ChatTastaturAnker.ziel(y: 1000, ende: 1300, restVorher: 0, zuwachs: 300) == 1300)
    }

    @Test func knappUeberDemEndeGehtGanzAnsEnde() {
        // LazyVStack-Schätzung: ein paar Punkte über dem Ende → trotzdem neueste Nachricht zeigen
        #expect(ChatTastaturAnker.ziel(y: 990, ende: 1300, restVorher: 10, zuwachs: 300) == 1300)
        #expect(ChatTastaturAnker.ziel(y: 900, ende: 1300, restVorher: 100, zuwachs: 300) == 1300)
    }

    @Test func weiterObenFaehrtUmDenZuwachsMit() {
        // 500 pt über dem Ende (z. B. an „Neue Nachrichten“ geöffnet): dieselben Zeilen bleiben über der Eingabe
        #expect(ChatTastaturAnker.ziel(y: 500, ende: 1300, restVorher: 500, zuwachs: 300) == 800)
    }

    @Test func weiterObenZaehltDieStelleNichtDasGeschaetzteEnde() {
        // Ende beim Öffnen neu geschätzt: 1300 → 1270 bzw. 2000. Die Zeilen fahren trotzdem genau um die Tastatur mit
        #expect(ChatTastaturAnker.ziel(y: 500, ende: 1270, restVorher: 500, zuwachs: 300, yVorher: 500) == 800)
        #expect(ChatTastaturAnker.ziel(y: 500, ende: 2000, restVorher: 500, zuwachs: 300, yVorher: 500) == 800)
        // schon mitgefahren: nichts tun; nie über das Ende; ganz unten gilt weiter das Ende
        #expect(ChatTastaturAnker.ziel(y: 800, ende: 2000, restVorher: 500, zuwachs: 300, yVorher: 500) == nil)
        #expect(ChatTastaturAnker.ziel(y: 500, ende: 700, restVorher: 500, zuwachs: 300, yVorher: 500) == 700)
        #expect(ChatTastaturAnker.ziel(y: 990, ende: 1300, restVorher: 10, zuwachs: 300, yVorher: 990) == 1300)
    }

    @Test func nachrichtBehaeltDenAbstandZurEingabe() {
        // vorher: Unterkante 780, Eingabe 790 → Abstand −10. Tastatur: Eingabe bei 490
        #expect(ChatTastaturAnker.korrektur(unterkante: 855, eingabe: 490, abstand: -10) == 375)   // verdeckt → hoch
        #expect(ChatTastaturAnker.korrektur(unterkante: 300, eingabe: 490, abstand: -10) == -180)  // zu weit gefahren → zurück
        #expect(ChatTastaturAnker.korrektur(unterkante: 480.5, eingabe: 490, abstand: -10) == nil)
    }

    @Test func systemHatSchonAusgeglichen() {
        // defaultScrollAnchor hat das Ende schon gehalten: nichts tun
        #expect(ChatTastaturAnker.ziel(y: 1300, ende: 1300, restVorher: 0, zuwachs: 300) == nil)
        #expect(ChatTastaturAnker.ziel(y: 800, ende: 1300, restVorher: 500, zuwachs: 300) == nil)
    }

    @Test func kleinerZuwachsIstKeineTastatur() {
        // zweite Zeile im Eingabefeld
        #expect(ChatTastaturAnker.ziel(y: 1000, ende: 1020, restVorher: 0, zuwachs: 20) == nil)
    }

    @Test func nieUeberDasEndeUndNieZurueck() {
        // kurzer Verlauf: Ende liegt noch über der Stelle → nicht nach unten ziehen
        #expect(ChatTastaturAnker.ziel(y: 0, ende: -100, restVorher: -400, zuwachs: 300) == nil)
        #expect(ChatTastaturAnker.ziel(y: 1000, ende: 1050, restVorher: 0, zuwachs: 300)! <= 1050)
    }
}
