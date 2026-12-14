import Foundation
import Testing
@testable import YovamoKern

@Suite("Suche in der Leiste wie renderGs")
struct AppSucheTests {
    let koepfe = [
        ReiseKopf(id: "t1", felder: ["json": #"{"name":"New York 2026","places":{"a":{"n":"Café Été","la":40.7,"lo":-74},"b":{"n":"MoMA","la":40.76,"lo":-73.97},"c":{"n":"Unterort","of":"a","la":1,"lo":1}}}"#]),
        ReiseKopf(id: "z1", felder: ["json": #"{"name":"New Orleans","ziel":true,"places":{"x":{"n":"Cafe Du Monde","la":29.9,"lo":-90}}}"#]),
    ]

    @Test func woerterOhneAkzente() {
        #expect(AppSuche.passt("Café Été", "cafe ete"))
        #expect(AppSuche.passt("New York 2026", "york new"))
        #expect(!AppSuche.passt("New York", "york paris"))
        #expect(!AppSuche.passt("New York", "  "))
    }

    @Test func reisenUndOrte() {
        #expect(AppSuche.reisen(koepfe, "new").map(\.id) == ["t1"])
        let o = AppSuche.orte(koepfe, "cafe")
        #expect(o.map(\.ort.id) == ["a"])
        #expect(o.first?.reiseName == "New York 2026")
        #expect(AppSuche.orte(koepfe, "o", hoechstens: 1).count == 1)
    }
}
