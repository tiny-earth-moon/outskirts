import Configuration
import Foundation
import Logger
@testable import ProjectDrivers
import Shared
import Synchronization
import SystemPackage
import TestShared
import XCTest

/// The Interface Builder files and Core Data models the Xcode driver reads in the local packages of a project.
final class LocalPackageResourcesTest: XCTestCase {
    /// Answers `swift package describe` with the description of the package named by `--package-path`.
    /// The packages are read in parallel.
    private final class DescribeShell: Shell {
        private let state = Mutex<(descriptions: [String: String], described: [String])>(([:], []))

        var described: [String] {
            state.withLock { $0.described }
        }

        func describe(_ path: FilePath, as description: String) {
            state.withLock { $0.descriptions[path.string] = description }
        }

        func exec(_ args: [String]) throws -> String {
            let path = args.firstIndex(of: "--package-path").map { args[$0 + 1] } ?? ""
            let description = state.withLock {
                $0.described.append(path)
                return $0.descriptions[path]
            }
            guard args.contains("describe"), let description else {
                throw PeripheryError.shellCommandFailed(cmd: args, status: 1, output: "error: invalid manifest")
            }

            return description
        }
    }

    /// Runs the real commands and keeps the scratch paths they were given.
    private final class ScratchPathShell: Shell {
        private let shell = ShellImpl(logger: Logger(quiet: true, verbose: false, colorMode: .never))
        private let state = Mutex<[FilePath]>([])

        var scratchPaths: [FilePath] {
            state.withLock { $0 }
        }

        func exec(_ args: [String]) throws -> String {
            if let index = args.firstIndex(of: "--scratch-path") {
                state.withLock { $0.append(FilePath(args[index + 1])) }
            }
            return try shell.exec(args)
        }
    }

    private let shell = DescribeShell()
    private var root: FilePath!

    override func setUpWithError() throws {
        root = try XCTUnwrap(FilePath(makeTemporaryDirectory("outskirts-package-resources").path).resolvingSymlinks())
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(atPath: root.string)
    }

    /// Writes the files of a package with one target of the same name, and its description.
    private func makePackage(_ name: String, files: [String], dependencies: [String] = []) throws -> FilePath {
        let path = root.appending(name)
        for file in files {
            let filePath = path.appending("Sources/\(name)").appending(file)
            try FileManager.default.createDirectory(atPath: filePath.removingLastComponent().string, withIntermediateDirectories: true)
            try Data().write(to: filePath.url)
        }
        let local = dependencies.map { #"{"identity": "\#($0.lowercased())", "path": "\#(root.appending($0))", "type": "fileSystem"}"# }
        let remote = #"{"identity": "remote", "type": "sourceControl", "url": "https://example.com/remote.git"}"#
        shell.describe(path, as: """
        {"name": "\(name)", "dependencies": [\((local + [remote]).joined(separator: ", "))],
         "targets": [{"name": "\(name)", "c99name": "\(name)", "type": "library", "path": "Sources/\(name)", "sources": ["A.swift"]}]}
        """)
        return path
    }

    private func collect(_ paths: Set<FilePath>) -> LocalPackageResources {
        LocalPackageResources.collect(packagePaths: paths, configuration: Configuration(), shell: shell, logger: Logger(quiet: true, verbose: false, colorMode: .never))
    }

    func testReadsInterfaceBuilderFilesAndModels_butNotStringCatalogs() throws {
        let kit = try makePackage("Kit", files: ["A.swift", "View.xib", "Nested/Main.storyboard", "Model.xcdatamodeld/M.xcdatamodel/contents", "Map.xcmappingmodel/xcmapping.xml", "Localizable.xcstrings"])
        let sources = kit.appending("Sources/Kit")

        let resources = collect([kit])

        XCTAssertEqual(resources.xibPaths, [sources.appending("View.xib"), sources.appending("Nested/Main.storyboard")])
        XCTAssertEqual(resources.xcDataModelPaths, [sources.appending("Model.xcdatamodeld")])
        XCTAssertEqual(resources.xcMappingModelPaths, [sources.appending("Map.xcmappingmodel")])
    }

    func testReadsTheLocalPackagesAPackageDependsOn_onceEach() throws {
        let app = try makePackage("App", files: ["App.xib"], dependencies: ["Kit", "Core"])
        let kit = try makePackage("Kit", files: ["Kit.xib"], dependencies: ["Core"])
        let core = try makePackage("Core", files: ["Core.xib"])

        let resources = collect([app])

        XCTAssertEqual(resources.xibPaths.compactMapSet(\.lastComponent?.string), ["App.xib", "Kit.xib", "Core.xib"])
        // Each level of dependencies after the previous one, in any order within a level.
        XCTAssertEqual(shell.described.count, 3)
        XCTAssertEqual(shell.described.first, app.string)
        XCTAssertEqual(Set(shell.described.dropFirst()), [kit.string, core.string])
    }

    func testDescribingAPackage_leavesNoFileBehind() throws {
        let kit = try makePackage("Kit", files: ["A.swift", "Kit.xib"])
        try """
        // swift-tools-version: 5.10
        import PackageDescription
        let package = Package(name: "Kit", targets: [.target(name: "Kit")])
        """.write(toFile: kit.appending("Package.swift").string, atomically: true, encoding: .utf8)
        let shell = ScratchPathShell()

        let resources = LocalPackageResources.collect(packagePaths: [kit], configuration: Configuration(), shell: shell, logger: Logger(quiet: true, verbose: false, colorMode: .never))

        XCTAssertEqual(resources.xibPaths, [kit.appending("Sources/Kit/Kit.xib")])
        XCTAssertFalse(kit.appending(".build").exists)
        let name = try XCTUnwrap(shell.scratchPaths.first?.removingLastComponent().lastComponent?.string)
        let temporaryFiles = try FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)
        XCTAssertEqual(temporaryFiles.filter { $0.contains(name) }, [])
    }

    func testUnreadablePackage_keepsTheOthers() throws {
        let kit = try makePackage("Kit", files: ["Kit.xib"], dependencies: ["Broken"])

        let resources = collect([kit, root.appending("Missing")])

        XCTAssertEqual(resources.xibPaths, [kit.appending("Sources/Kit/Kit.xib")])
        XCTAssertEqual(shell.described.count, 3)
    }
}
