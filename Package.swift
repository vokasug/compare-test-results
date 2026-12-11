// swift-tools-version: 6.0
import PackageDescription
import Foundation

// Some Command Line Tools installations ship TestingMacros in a nested
// directory that SwiftPM does not discover automatically.
var testSettings: [SwiftSetting] = [.swiftLanguageMode(.v5)]
let cltTestingMacros = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if FileManager.default.fileExists(atPath: cltTestingMacros) {
    testSettings.append(.unsafeFlags(["-load-plugin-library", cltTestingMacros]))
}

var appSettings: [SwiftSetting] = [.swiftLanguageMode(.v5)]
let xcodeSwiftUIMacros = "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib"
if FileManager.default.fileExists(atPath: xcodeSwiftUIMacros) {
    appSettings.append(.unsafeFlags(["-load-plugin-library", xcodeSwiftUIMacros]))
}

let package = Package(
    name: "CompareTestResults",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CompareTestResults", targets: ["CompareTestResults"])
    ],
    targets: [
        .executableTarget(
            name: "CompareTestResults",
            path: "Sources/CompareTestResults",
            swiftSettings: appSettings
        ),
        .testTarget(
            name: "CompareTestResultsTests",
            dependencies: ["CompareTestResults"],
            path: "Tests/CompareTestResultsTests",
            swiftSettings: testSettings
        )
    ]
)
