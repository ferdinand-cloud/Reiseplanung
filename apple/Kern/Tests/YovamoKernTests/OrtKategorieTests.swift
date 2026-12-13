import Testing
@testable import YovamoKern

@Suite("Ort-Kategorie aus Apple")
struct OrtKategorieTests {
    @Test func bekannte() {
        #expect(OrtKategorie.ausApple("MKPOICategoryRestaurant") == "essen")
        #expect(OrtKategorie.ausApple("MKPOICategoryCafe") == "cafe")
        #expect(OrtKategorie.ausApple("MKPOICategoryMuseum") == "kultur")
        #expect(OrtKategorie.ausApple("MKPOICategoryHotel") == "hotel")
    }
    @Test func rueckfall() {
        #expect(OrtKategorie.ausApple(nil) == "sight")
        #expect(OrtKategorie.ausApple("MKPOICategoryGasStation") == "sight")
    }
}
