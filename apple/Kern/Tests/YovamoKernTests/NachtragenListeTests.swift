import Testing
@testable import YovamoKern

@Suite("Mehrere Reisen auf einmal nachtragen (rnParse)")
struct NachtragenListeTests {
    @Test func zeilenLesen() {
        let z = Nachtragen.listeLesen("Lissabon 2015\n- Sommer 2018 Kroatien\n\nRoadtrip USA 2024\nPorto mit Anna, Mai 2019\nIrgendwas", jahrJetzt: 2026)
        #expect(z.count == 5)
        #expect(z[0].ort == "Lissabon" && z[0].jahr == 2015 && z[0].an)
        #expect(z[1].name == "Sommer 2018 Kroatien" && z[1].ort == "Kroatien" && z[1].jahreszeit == "so" && z[1].jahr == 2018)
        #expect(z[2].ort == nil && z[2].jahr == 2024)
        #expect(z[3].ort == "Porto" && z[3].monate == [5] && z[3].jahr == 2019)
        #expect(z[4].ort == "Irgendwas" && z[4].jahr == nil && !z[4].an)
    }

    @Test func zukunftZaehltNicht() {
        let z = Nachtragen.listeLesen("Rom 2030", jahrJetzt: 2026)
        #expect(z[0].jahr == nil && !z[0].an)
    }

    @Test func reiseAusZeile() throws {
        let z = Nachtragen.listeLesen("Lissabon 2015", jahrJetzt: 2026)[0]
        let r = Nachtragen.reise(id: "t1", zeile: z)
        #expect(r["name"]?.text == "Lissabon 2015")
        #expect(r["pz"]?["y"]?.zahl == 2015)
        #expect((r["orte"]?.liste ?? []).first?["n"]?.text == "Lissabon")
    }
}
