// Inhalte der Demo-Konten für Entdecken (Ferdinand 20.12.2026: „echte Demo-Konten in Firestore“).
// Jede Person = Konto ohne Anmeldung (nur Firestore-Dokumente unter der festen uid), Creator, deutlich als Beispiel gekennzeichnet (profiles.demo).
// Bewertungscodes wie RATES: 1 Outstanding · 2 Must Have · 6 Very Good · 3 Nice · 4 Okay · 7 Not So Good · 8 Bad. over = Overrated.
// fotos: Dateinamen in fotos/ (Herkunft und Lizenz je Datei in fotos/quellen.json).
const T = (s) => Date.parse(s + "T12:00:00Z");

export const PERSONEN = [
  { uid: "demo_hannah", name: "hannah.beispiel", reise: "New York", hl: "New York", orte: [
    { k: "joes", n: "Joe's Pizza", c: "essen", la: 40.73058, lo: -74.00215, addr: "7 Carmine St, New York", rating: 2, hl: true, at: T("2026-10-04"),
      note: "Der beste Slice in Manhattan. Die Schlange sieht lang aus, geht aber schnell. Plain Cheese reicht völlig." },
    { k: "highline", n: "The High Line", c: "park", la: 40.74799, lo: -74.00476, addr: "Gansevoort St bis 34th St, New York", rating: 1, at: T("2026-10-05"),
      note: "Am besten früh morgens oder zum Sonnenuntergang. Unten am Chelsea Market lohnt sich ein Abstecher." },
    { k: "russ", n: "Russ & Daughters", c: "essen", la: 40.72265, lo: -73.98829, addr: "179 E Houston St, New York", rating: 6, at: T("2026-10-06"),
      note: "Bagel mit Lachs und Frischkäse, auf die Hand. Klassiker der Lower East Side." },
    { k: "bridge", n: "Brooklyn Bridge", c: "sight", la: 40.70608, lo: -73.99686, addr: "Brooklyn Bridge, New York", rating: 2, at: T("2026-10-07"),
      note: "Von Brooklyn nach Manhattan laufen, dann hat man die ganze Zeit die Skyline vor sich." },
    { k: "smorg", n: "Smorgasburg", c: "shop", la: 40.72150, lo: -73.96200, addr: "Marsha P. Johnson State Park, Brooklyn", rating: 4, at: T("2026-10-10"),
      note: "Viel Auswahl, aber teuer für Streetfood und am Samstag sehr voll. Hungrig hingehen." },
  ]},
  { uid: "demo_jonas", name: "jonas.beispiel", reise: "Lissabon", hl: "Lissabon", orte: [
    { k: "timeout", n: "Time Out Market", c: "essen", la: 38.70687, lo: -9.14592, addr: "Av. 24 de Julho 49, Lissabon", rating: 6, at: T("2026-09-12"),
      note: "Viele kleine Stände unter einem Dach, ideal zum Probieren. Mittags weniger los als abends." },
    { k: "senhora", n: "Miradouro da Senhora do Monte", c: "aussicht", la: 38.71917, lo: -9.13278, addr: "Graça, Lissabon", rating: 1, hl: true, at: T("2026-09-13"),
      note: "Der schönste Blick über Lissabon, zum Sonnenuntergang mit einem Getränk vom Kiosk." },
    { k: "tram28", n: "Tram 28", c: "erlebnis", la: 38.71400, lo: -9.13280, addr: "Martim Moniz, Lissabon", rating: 3, at: T("2026-09-14"),
      note: "Früh morgens an der Endstation Martim Moniz einsteigen, sonst steht man nur. Taschen gut festhalten." },
    { k: "belem", n: "Pastéis de Belém", c: "cafe", la: 38.69752, lo: -9.20314, addr: "R. de Belém 84–92, Lissabon", rating: 2, at: T("2026-09-15"),
      note: "Die Pastéis direkt warm essen, mit Zimt und Puderzucker. Drinnen gibt es mehr Platz als die Schlange vermuten lässt." },
    { k: "lxfactory", n: "LX Factory", c: "shop", la: 38.70326, lo: -9.17839, addr: "R. Rodrigues de Faria 103, Lissabon", rating: 3, at: T("2026-09-16"),
      note: "Alte Fabrik mit Läden, Cafés und der Buchhandlung Ler Devagar. Sonntags Markt." },
  ]},
  { uid: "demo_mira", name: "mira.beispiel", reise: "Kyoto", hl: "Kyoto", orte: [
    { k: "fushimi", n: "Fushimi Inari-taisha", c: "sight", la: 34.96714, lo: 135.77267, addr: "Fukakusa, Fushimi-ku, Kyoto", rating: 1, hl: true, at: T("2026-04-03"),
      note: "Ganz nach oben laufen, ab der Hälfte wird es leer und still. Morgens vor 8 Uhr kommen." },
    { k: "arashiyama", n: "Bambuswald Arashiyama", c: "park", la: 35.01704, lo: 135.67144, addr: "Sagaogurayama, Ukyō-ku, Kyoto", rating: 4, at: T("2026-04-04"),
      note: "Schön, aber kurz und sehr voll. Lieber weiter zum Garten des Tenryū-ji." },
    { k: "nishiki", n: "Nishiki-Markt", c: "shop", la: 35.00500, lo: 135.76470, addr: "Nakagyō-ku, Kyoto", rating: 6, at: T("2026-04-05"),
      note: "Kleine Häppchen probieren: Tamagoyaki, eingelegtes Gemüse, Matcha-Eis." },
    { k: "kiyomizu", n: "Kiyomizu-dera", c: "sight", la: 34.99485, lo: 135.78504, addr: "1-294 Kiyomizu, Higashiyama-ku, Kyoto", rating: 2, at: T("2026-04-06"),
      note: "Die Holzterrasse über dem Hang, besonders zur Kirschblüte. Abends danach durch Sannenzaka bummeln." },
  ]},
  { uid: "demo_tom", name: "tom.beispiel", reise: "Rom und Wien", hl: "Rom und Wien", orte: [
    { k: "trastevere", n: "Trastevere", c: "park", la: 41.88970, lo: 12.47070, addr: "Trastevere, Rom", rating: 2, hl: true, at: T("2026-06-06"),
      note: "Abends durch die Gassen, danach Supplì auf die Hand. Am besten ohne Plan treiben lassen." },
    { k: "pantheon", n: "Pantheon", c: "sight", la: 41.89861, lo: 12.47687, addr: "Piazza della Rotonda, Rom", rating: 1, at: T("2026-06-07"),
      note: "Wenn es regnet, durch die Öffnung in der Kuppel schauen. Ticket vorher online holen." },
    { k: "sacher", n: "Café Sacher", c: "cafe", la: 48.20386, lo: 16.36927, addr: "Philharmoniker Str. 4, Wien", rating: 4, at: T("2026-06-12"),
      note: "Torte gut, aber die Wartezeit lohnt sich kaum. Im Café Landtmann sitzt man schöner." },
    { k: "naschmarkt", n: "Naschmarkt", c: "shop", la: 48.19870, lo: 16.36210, addr: "Wienzeile, Wien", rating: 3, at: T("2026-06-13"),
      note: "Samstags mit Flohmarkt am Ende. Zum Frühstück in eines der Lokale setzen." },
    { k: "schoenbrunn", n: "Schloss Schönbrunn", c: "sight", la: 48.18486, lo: 16.31222, addr: "Schönbrunner Schloßstraße 47, Wien", rating: 6, at: T("2026-06-14"),
      note: "Der Park ist kostenlos. Hoch zur Gloriette laufen, von dort sieht man über ganz Wien." },
  ]},
];
