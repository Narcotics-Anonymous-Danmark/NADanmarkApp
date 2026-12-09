// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "adapter_google_cast",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "adapter-google-cast", targets: ["adapter_google_cast"])
    ],
    dependencies: [
        .package(url: "https://github.com/googlecast/google-cast-ios-sdk", exact: "4.8.6")
    ],
    targets: [
        .target(
            name: "adapter_google_cast",
            dependencies: [
                .product(name: "GoogleCastDynamic", package: "google-cast-ios-sdk")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
