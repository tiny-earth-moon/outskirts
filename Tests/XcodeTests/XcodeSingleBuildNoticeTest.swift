#if os(macOS)
    @testable import ProjectDrivers
    import XCTest

    /// Pins the 3.32.0 notice that 4.0 builds each platform of an Xcode project by default.
    final class XcodeSingleBuildNoticeTest: XCTestCase {
        func testSeveralPlatformsAreAnnounced() {
            let notice = XcodeProjectDriver.singleBuildNotice(sdks: ["iphoneos", "iphonesimulator", "macosx"])

            XCTAssertEqual(notice, "outskirts 4.0 will build each platform of this project (Debug) by default instead of a single build; pass '--no-every-variant' to keep the single build.")
        }

        func testSinglePlatformWithItsSimulatorIsNotAnnounced() {
            XCTAssertNil(XcodeProjectDriver.singleBuildNotice(sdks: ["iphoneos", "iphonesimulator"]))
        }

        func testUnknownSDKsAreNotAnnounced() {
            XCTAssertNil(XcodeProjectDriver.singleBuildNotice(sdks: ["macosx", "auto"]))
            XCTAssertNil(XcodeProjectDriver.singleBuildNotice(sdks: []))
        }
    }
#endif
