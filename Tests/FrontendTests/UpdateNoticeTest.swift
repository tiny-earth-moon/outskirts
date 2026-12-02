@testable import Frontend
import XCTest

final class UpdateNoticeTest: XCTestCase {
    func testReleasesURL_listsForkRepositoryReleases() {
        XCTAssertEqual(
            UpdateNotice.releasesURL.absoluteString,
            "https://api.github.com/repos/tiny-earth-moon/outskirts/releases?per_page=100"
        )
    }

    func testNotification_linksToForkAndHasNoSponsorText() {
        let lines = UpdateNotice.lines(latestVersion: "9.9.9", localVersion: "1.0.0") { text, _ in text }
        let text = lines.joined(separator: "\n")

        XCTAssertTrue(text.contains("https://github.com/tiny-earth-moon/outskirts/releases/tag/9.9.9"), text)
        XCTAssertFalse(text.lowercased().contains("sponsor"), text)
        XCTAssertFalse(text.contains("peripheryapp"), text)
    }
}
