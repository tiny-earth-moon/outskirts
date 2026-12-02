import Configuration
import Foundation
import Logger
import Shared
import Synchronization

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

final class UpdateChecker: Sendable {
    private let logger: Logger
    private let debugLogger: ContextualLogger
    /// Only the xcode format performs the update check, because it may interfere with parsing json and csv.
    private let isEnabled: Bool
    private let urlSession: URLSession
    private let releasesURL: URL
    private let semaphore: DispatchSemaphore
    /// Written on the URLSession callback queue, read on the caller's thread.
    private let state = Mutex<(latestVersion: String?, error: Error?)>((nil, nil))

    required init(logger: Logger, configuration: Configuration) {
        self.logger = logger
        debugLogger = logger.contextualized(with: "update-check")
        isEnabled = !configuration.disableUpdateCheck && configuration.outputFormat.supportsAuxiliaryOutput
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = Self.requestTimeout
        config.timeoutIntervalForResource = Self.requestTimeout
        urlSession = URLSession(configuration: config)
        releasesURL = UpdateNotice.releasesURL
        semaphore = DispatchSemaphore(value: 0)
    }

    deinit {
        urlSession.invalidateAndCancel()
    }

    func run() {
        guard isEnabled else { return }

        var urlRequest = URLRequest(url: releasesURL)
        urlRequest.setValue("application/vnd.github.v3+json", forHTTPHeaderField: "Accept")

        let task = urlSession.dataTask(with: urlRequest) { [weak self] data, _, error in
            guard let self else { return }

            if let error {
                debugLogger.debug("error: \(error.localizedDescription)")
                state.withLock { $0.error = error }
                semaphore.signal()
                return
            }

            switch Self.latestVersion(fromResponse: data, localVersion: PeripheryVersion) {
            case let .success(tagName):
                state.withLock { $0.latestVersion = tagName }
            case let .failure(error):
                debugLogger.debug(error.description)
                state.withLock { $0.error = error }
            }
            semaphore.signal()
        }

        task.resume()
    }

    static let requestTimeout: TimeInterval = 30
    static let maximumResponseSize = 8 * 1024 * 1024

    /// Picks the highest published release (no draft, no prerelease, plain version tag) whose major equals the local major.
    static func latestVersion(fromResponse data: Data?, localVersion: String) -> Result<String, PeripheryError> {
        guard let data else {
            return .failure(.updateCheckError(message: "Empty release list response."))
        }
        guard data.count <= maximumResponseSize else {
            return .failure(.updateCheckError(message: "Release list response is \(data.count) bytes, larger than the \(maximumResponseSize) bytes limit."))
        }

        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            return .failure(.updateCheckError(message: "Release list response is not valid JSON: \(error.localizedDescription)"))
        }

        guard let releases = jsonObject as? [Any] else {
            return .failure(.updateCheckError(message: "Release list response is not a list."))
        }

        let localMajor = major(of: localVersion)
        let candidates = releases.compactMap { element -> String? in
            guard let release = element as? [AnyHashable: Any],
                  release["draft"] as? Bool == false,
                  release["prerelease"] as? Bool == false,
                  let tagName = release["tag_name"] as? String,
                  isPlainVersion(tagName),
                  major(of: tagName) == localMajor
            else { return nil }

            return tagName
        }

        guard let highest = candidates.max(by: { $1.isVersion(greaterThan: $0) }) else {
            return .failure(.updateCheckError(message: "No published release found for major version \(localMajor)."))
        }

        return .success(highest)
    }

    private static func major(of version: String) -> Substring {
        version.prefix { $0 != "." }
    }

    static func isPlainVersion(_ value: String) -> Bool {
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        return components.count <= 4 && components.allSatisfy { component in
            !component.isEmpty && component.count <= 9 && component.allSatisfy { ("0" ... "9").contains($0) }
        }
    }

    func notifyIfAvailable() {
        guard let latestVersion = state.withLock({ $0.latestVersion }) else { return }

        debugLogger.debug("latest: \(latestVersion)")

        guard latestVersion.isVersion(greaterThan: PeripheryVersion) else { return }

        let lines = UpdateNotice.lines(latestVersion: latestVersion, localVersion: PeripheryVersion) { text, style in
            switch style {
            case .bold: logger.colorize(text, .bold)
            case .boldGreen: logger.colorize(text, .boldGreen)
            }
        }
        for line in lines {
            logger.info(line)
        }
    }

    func wait() -> Result<String, PeripheryError> {
        let waitResult = semaphore.wait(timeout: .now() + 60)
        let (latestVersion, error) = state.withLock { ($0.latestVersion, $0.error) }

        if let error {
            return .failure(.underlyingError(error))
        }

        if waitResult == .timedOut {
            return .failure(PeripheryError.updateCheckError(message: "Timed out while checking for update."))
        }

        if let latestVersion {
            return .success(latestVersion)
        }

        return .failure(PeripheryError.updateCheckError(message: "Failed to determine latest version."))
    }
}
