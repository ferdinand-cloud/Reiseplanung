import Foundation

/// Kategorien der Web-App (CATS in 03-kategorien-zustand.js) aus Apples POI-Kategorie.
/// `roh` ist der rawValue von MKPointOfInterestCategory, z. B. "MKPOICategoryRestaurant".
public enum OrtKategorie {
    static let tabelle: [String: String] = [
        "Restaurant": "essen", "FoodMarket": "essen",
        "Cafe": "cafe", "Bakery": "cafe",
        "Nightlife": "bar", "Brewery": "bar", "Winery": "bar", "Distillery": "bar",
        "Museum": "kultur", "Theater": "kultur", "Library": "kultur", "MovieTheater": "kultur",
        "MusicVenue": "kultur", "Planetarium": "kultur",
        "Park": "park", "NationalPark": "park", "Beach": "park", "Campground": "park", "Marina": "park",
        "Store": "shop",
        "Hotel": "hotel",
        "AmusementPark": "erlebnis", "Zoo": "erlebnis", "Aquarium": "erlebnis", "Stadium": "erlebnis",
        "Spa": "erlebnis", "Kayaking": "erlebnis", "Surfing": "erlebnis", "Hiking": "erlebnis",
        "Landmark": "sight", "Castle": "sight", "Fortress": "sight", "NationalMonument": "sight",
    ]

    /// Web-Kategorie oder "sight" als Rückfall (wie gesuchte Orte ohne Typ in der Web-App).
    public static func ausApple(_ roh: String?) -> String {
        guard let roh else { return "sight" }
        let kurz = roh.hasPrefix("MKPOICategory") ? String(roh.dropFirst("MKPOICategory".count)) : roh
        return tabelle[kurz] ?? "sight"
    }
}
