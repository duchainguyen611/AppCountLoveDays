// swift-tools-version: 5.9
import PackageDescription

// Pure-Foundation business logic (dates, counters, milestones, recurrence, progress).
// No SwiftUI / Firebase imports so it can be tested with `swift test` on macOS or Linux.
let package = Package(
    name: "OurDaysCore",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "OurDaysCore", targets: ["OurDaysCore"])
    ],
    targets: [
        .target(name: "OurDaysCore"),
        .testTarget(name: "OurDaysCoreTests", dependencies: ["OurDaysCore"])
    ]
)
