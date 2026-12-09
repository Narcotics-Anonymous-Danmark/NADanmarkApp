// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "adapter_airplay",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "adapter-airplay", targets: ["adapter_airplay"])
    ],
    dependencies: [],
    targets: [
        .target(
            name: "adapter_airplay",
            dependencies: [],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
