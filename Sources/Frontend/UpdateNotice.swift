import Foundation

enum UpdateNotice {
    static let repository = "tiny-earth-moon/outskirts"

    /// The release list, not `/releases/latest`: once a new major ships, a user stays offered the newest release of their own major.
    static var releasesURL: URL {
        URL(string: "https://api.github.com/repos/\(repository)/releases?per_page=100")!
    }

    static func releaseNotesURL(tag: String) -> String {
        "https://github.com/\(repository)/releases/tag/\(tag)"
    }

    static func lines(
        latestVersion: String,
        localVersion: String,
        colorize: (String, Style) -> String
    ) -> [String] {
        [
            colorize("\nUpdate Available!", .boldGreen),
            "Version \(colorize(latestVersion, .bold)) is now available, you are using version \(colorize(localVersion, .bold)).",
            "Release notes: " + colorize(releaseNotesURL(tag: latestVersion), .bold),
            "To disable update checks pass the \(colorize("--disable-update-check", .bold)) option to the \(colorize("scan", .bold)) command.",
        ]
    }

    enum Style {
        case bold
        case boldGreen
    }
}
