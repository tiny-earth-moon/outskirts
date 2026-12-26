import Configuration
import Foundation
import Logger
import Shared
import SourceGraph
import SystemPackage

/// The Interface Builder files and the Core Data models of the local Swift packages of an Xcode project. The Swift files
/// of a local package come from the index store of the Xcode build, but its resources belong to no target of the project.
///
/// The String Catalogs are left out: their unused keys would be new results.
struct LocalPackageResources: Equatable {
    private(set) var xibPaths: Set<FilePath> = []
    private(set) var xcDataModelPaths: Set<FilePath> = []
    private(set) var xcMappingModelPaths: Set<FilePath> = []

    /// Reads the packages at `packagePaths` and the local packages they depend on, directly or not, one level of
    /// dependencies after the other. A package that cannot be read is warned about, and the others are kept.
    static func collect(packagePaths: Set<FilePath>, configuration: Configuration, shell: Shell, logger: Logger) -> Self {
        var resources = Self()
        var level = packagePaths.mapSet { $0.lexicallyNormalized() }
        var visited = level

        while !level.isEmpty {
            let paths = level.sorted { $0.string < $1.string }
            var nextLevel: Set<FilePath> = []

            for (path, description) in zip(paths, descriptions(ofPackagesAt: paths, shell: shell, logger: logger)) {
                switch description {
                case let .success(description):
                    let package = SPM.Package(path: path, configuration: configuration, shell: shell, logger: logger)
                    let driver = SPMProjectDriver(pkg: package, configuration: configuration, logger: logger)
                    resources.xibPaths.formUnion(driver.projectFiles(of: .interfaceBuilder, from: description))
                    resources.xcDataModelPaths.formUnion(driver.projectFiles(of: .xcDataModel, from: description))
                    resources.xcMappingModelPaths.formUnion(driver.projectFiles(of: .xcMappingModel, from: description))
                    nextLevel.formUnion(description.localPackagePaths)
                case let .failure(error):
                    logger.warn("Cannot read the local package '\(path)', the code used only from its Interface Builder files and Core Data models may be reported as unused: \(error)")
                }
            }

            level = nextLevel.subtracting(visited)
            visited.formUnion(level)
        }

        return resources
    }

    /// The descriptions of the packages, in the same order. SwiftPM takes a fraction of a second for each, so they are
    /// read in parallel, each with a temporary scratch path.
    private static func descriptions(ofPackagesAt paths: [FilePath], shell: Shell, logger: Logger) -> [Result<PackageDescription, any Error>] {
        let scratchName = "outskirts-describe-\(UUID().uuidString)"
        let scratchRoot = FilePath(FileManager.default.temporaryDirectory.path).appending(scratchName)
        defer { removeTemporaryFiles(named: scratchName, logger: logger) }

        return JobPool(jobs: Array(paths.enumerated()))
            .flatMap { offset, path in
                [(offset: offset, description: Result { try SPM.Package.describe(packagePath: path, scratchPath: scratchRoot.appending("\(offset)"), shell: shell) })]
            }
            .sorted { $0.offset < $1.offset }
            .map(\.description)
    }

    /// Removes the scratch paths, and the lock files SwiftPM leaves beside them, whose names are made from those of the
    /// scratch paths.
    private static func removeTemporaryFiles(named name: String, logger: Logger) {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory
        do {
            for entry in try fileManager.contentsOfDirectory(atPath: directory.path) where entry.contains(name) {
                try fileManager.removeItem(at: directory.appendingPathComponent(entry))
            }
        } catch {
            logger.warn("Cannot remove the temporary files '\(name)' in '\(directory.path)': \(error.localizedDescription)")
        }
    }
}
