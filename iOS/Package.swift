// swift-tools-version:5.9
//
// The parts of the app that need no Apple UI frameworks, as a package.
//
// The app itself is built from AphasiaTherapy.xcodeproj. This package only exists so
// that scoring, cues, exercises and planning can be tested in seconds with
// `swift test`, on Linux as well as on a Mac. The same tests also run in the app's
// own test target.

import PackageDescription

let package = Package(
    name: "AphasiaTherapy",
    targets: [
        .target(
            name: "AphasiaTherapy",
            path: "AphasiaTherapy",
            exclude: [
                "AphasiaTherapyApp.swift", "ContentView.swift", "Info.plist", "Resources", "Views"
            ],
            sources: [
                "Models",
                "Services/LocalContent.swift",
                "Services/Phonology.swift",
                "Services/PracticePlanner.swift",
                "Services/SessionEngine.swift",
                "Services/SessionPersistence.swift",
                "Services/TherapyEngine.swift",
                "Services/Translations.swift",
                "Services/WordBank.swift",
                "Utilities/Palette.swift",
                "Utilities/ToneSynthesizer.swift",
                "Utilities/UserDefaults+Codable.swift"
            ]
        ),
        .testTarget(
            name: "AphasiaTherapyTests",
            dependencies: ["AphasiaTherapy"],
            path: "AphasiaTherapyTests"
        )
    ]
)
