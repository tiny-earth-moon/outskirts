import Foundation
@testable import Frontend
import Shared
import XCTest

final class UpdateCheckResponseTest: XCTestCase {
    private func release(_ tag: Any, draft: Bool = false, prerelease: Bool = false) -> [String: Any] {
        ["tag_name": tag, "draft": draft, "prerelease": prerelease]
    }

    private var mixedReleases: Data {
        try! JSONSerialization.data(withJSONObject: [
            release("4.0.0"),
            release("3.34.0-rc1", prerelease: true),
            release("3.35.0", draft: true),
            release("3.33.1"),
            release("3.32.0"),
            release("3.9.0"),
        ])
    }

    func testOffersHighestReleaseOfLocalMajor() throws {
        XCTAssertEqual(try UpdateChecker.latestVersion(fromResponse: mixedReleases, localVersion: "3.32.0").get(), "3.33.1")
    }

    func testLatestOfLocalMajorIsNotNewer() throws {
        let latest = try UpdateChecker.latestVersion(fromResponse: mixedReleases, localVersion: "3.33.1").get()

        XCTAssertEqual(latest, "3.33.1")
        XCTAssertFalse(latest.isVersion(greaterThan: "3.33.1"))
    }

    func testNewMajorUserIsNeverOfferedAnOlderMajor() throws {
        XCTAssertEqual(try UpdateChecker.latestVersion(fromResponse: mixedReleases, localVersion: "4.0.0").get(), "4.0.0")
    }

    func testVersionsCompareNumerically() throws {
        let data = try JSONSerialization.data(withJSONObject: [release("3.9.0"), release("3.10.0"), release("3.2.0")])

        XCTAssertEqual(try UpdateChecker.latestVersion(fromResponse: data, localVersion: "3.9.0").get(), "3.10.0")
    }

    func testNoReleaseOfLocalMajorIsAFailure() throws {
        let data = try JSONSerialization.data(withJSONObject: [release("3.33.1")])

        XCTAssertThrowsError(try UpdateChecker.latestVersion(fromResponse: data, localVersion: "4.0.0").get())
    }

    func testTagThatIsNotAPlainVersionIsIgnored() throws {
        for tag in ["v3.40.0", "3.40.0-beta", "3..0", "", "3.40.0\u{1B}[2J", "\u{0661}.2", String(repeating: "9", count: 50)] {
            let data = try JSONSerialization.data(withJSONObject: [release(tag), release("3.22.0")])

            XCTAssertEqual(try UpdateChecker.latestVersion(fromResponse: data, localVersion: "3.0.0").get(), "3.22.0", tag)
        }
    }

    func testOversizedResponseIsRejected() {
        let padding = String(repeating: " ", count: UpdateChecker.maximumResponseSize)
        let data = Data(#"[{"tag_name": "3.22.0", "draft": false, "prerelease": false}]\#(padding)"#.utf8)

        XCTAssertThrowsError(try UpdateChecker.latestVersion(fromResponse: data, localVersion: "3.0.0").get()) { error in
            XCTAssertTrue("\(error)".contains("larger than the \(UpdateChecker.maximumResponseSize) bytes limit"), "\(error)")
        }
    }

    func testMissingOrInvalidBodyIsRejected() {
        for data in [nil, Data("not json".utf8), Data(#"{"tag_name": "3.22.0"}"#.utf8), Data(#"[{"tag_name": 3}]"#.utf8), Data(#"[{"tag_name": "3.22.0"}]"#.utf8)] {
            XCTAssertThrowsError(try UpdateChecker.latestVersion(fromResponse: data, localVersion: "3.0.0").get())
        }
    }
}
