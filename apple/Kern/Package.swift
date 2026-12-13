// swift-tools-version: 6.2
// YovamoKern: Datenmodelle und Logik der iPhone-App ohne Firebase und ohne Oberfläche.
// Grund: lässt sich mit `swift test` schnell und ohne Simulator prüfen.
import PackageDescription

let package = Package(
    name: "YovamoKern",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "YovamoKern", targets: ["YovamoKern"])
    ],
    targets: [
        .target(name: "YovamoKern"),
        .testTarget(name: "YovamoKernTests", dependencies: ["YovamoKern"])
    ]
)
