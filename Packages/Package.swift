// swift-tools-version: 6.0
import PackageDescription

let modules = [
  "ChessCore", "PuzzleKit", "ProgressKit", "PersistenceKit", "SyncKit", "MateKit", "DesignSystem",
]
let package = Package(
  name: "TempoModules",
  platforms: [.macOS(.v15), .iOS(.v18), .watchOS(.v11)],
  products: modules.map { .library(name: $0, targets: [$0]) },
  targets: [
    .target(name: "ChessCore"),
    .target(name: "PuzzleKit", dependencies: ["ChessCore"], resources: [.process("Resources")]),
    .executableTarget(
      name: "PuzzleTool", dependencies: ["ChessCore", "PuzzleKit"], exclude: ["Studies.tsv"]),
    .target(name: "ProgressKit"),
    .target(name: "PersistenceKit", dependencies: ["ProgressKit"]),
    .target(name: "SyncKit", dependencies: ["ProgressKit", "PersistenceKit"]),
    .target(name: "MateKit", dependencies: ["ChessCore"]),
    .target(name: "DesignSystem", dependencies: ["ChessCore"]),
    .testTarget(name: "ChessCoreTests", dependencies: ["ChessCore"]),
    .testTarget(name: "SlowTests", dependencies: ["ChessCore"]),
    .testTarget(name: "PuzzleKitTests", dependencies: ["PuzzleKit", "ChessCore"]),
    .testTarget(name: "ProgressKitTests", dependencies: ["ProgressKit"]),
    .testTarget(name: "PersistenceKitTests", dependencies: ["PersistenceKit", "ProgressKit"]),
    .testTarget(name: "SyncKitTests", dependencies: ["SyncKit", "ProgressKit", "PersistenceKit"]),
    .testTarget(name: "MateKitTests", dependencies: ["MateKit", "PuzzleKit", "ChessCore"]),
  ],
  swiftLanguageModes: [.v6]
)
