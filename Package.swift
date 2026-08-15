// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Winamp",
    platforms: [.macOS(.v14)],
    targets: [
        // Skin format: zip reading, BMP decoding, sprite atlas, .txt config parsers.
        // Deliberately free of AppKit so the command line tools can link it.
        .target(name: "WinampSkin"),

        // The application.
        .executableTarget(name: "Winamp", dependencies: ["WinampSkin"]),

        // Draws our own default skin art and writes it out as BMP sheets.
        .executableTarget(name: "GenBaseSkin", dependencies: ["WinampSkin"]),

        // Decodes a skin and writes every sprite as a PNG. The debugging tool
        // for anything that renders wrong.
        .executableTarget(name: "SkinDump", dependencies: ["WinampSkin"]),

        // Verification harness. Stands in for a test target: XCTest ships only
        // with Xcode, and the Command Line Tools' swift-testing builds but
        // discovers nothing. See Sources/WinampCheck/CheckRunner.swift.
        .executableTarget(name: "WinampCheck", dependencies: ["WinampSkin"]),
    ]
)
