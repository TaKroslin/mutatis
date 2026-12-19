// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mutatis",
    platforms: [.macOS("27.0")],
    products: [
        .executable(name: "Mutatis", targets: ["Mutatis"]),
        .library(name: "MutatisCore", targets: ["MutatisCore"]),
    ],
    targets: [
        .target(
            name: "MutatisCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Mutatis",
            dependencies: ["MutatisCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "MutatisCoreTests",
            dependencies: ["MutatisCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                // CLT 把 Testing 的宏插件放在 plugins/testing/ 子目录，SwiftPM 默认不加载
                .unsafeFlags([
                    "-load-plugin-library",
                    "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib",
                ]),
            ]
        ),
    ]
)
