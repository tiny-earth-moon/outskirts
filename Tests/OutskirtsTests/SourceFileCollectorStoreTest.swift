import Configuration
import Foundation
@testable import Indexer
import Shared
import SourceGraph
import SystemPackage
@testable import TestShared
import XCTest

/// `SourceFileCollector` over the index store of the fixtures package.
final class SourceFileCollectorStoreTest: FixtureSourceGraphTestCase {
    private func collect(
        excludeTargets: [String] = [],
        excludedModules: Set<String> = [],
        testModules: Set<String> = [],
        buildDirectories: Set<FilePath> = [],
        indexExclude: [String] = []
    ) throws -> (sourceFiles: [SourceFile: [IndexUnit]], unreadableUnits: [String]) {
        let configuration = Configuration()
        configuration.apply(\.$excludeTargets, excludeTargets)
        configuration.apply(\.$indexExclude, indexExclude)
        configuration.buildFilenameMatchers()
        return try SourceFileCollector(
            indexStorePaths: Self.plan.indexStorePaths,
            excludedModules: excludedModules,
            testModules: testModules,
            buildDirectories: buildDirectories,
            scanInputs: ScanInputs(sourceFiles: nil, resources: []),
            logger: Self.logger.contextualized(with: "test"),
            configuration: configuration
        ).collect()
    }

    private func files(ofModule module: String, in sourceFiles: [SourceFile: [IndexUnit]]) -> Set<FilePath> {
        Set(sourceFiles.keys.filter { $0.modules.contains(module) }.map(\.path))
    }

    func testCollectsEveryModuleWithoutExclusions() throws {
        let collected = try collect()

        XCTAssertFalse(files(ofModule: "UnusedImportFixtureA", in: collected.sourceFiles).isEmpty)
        XCTAssertFalse(files(ofModule: "UnusedImportFixtureB", in: collected.sourceFiles).isEmpty)
        XCTAssertEqual(collected.unreadableUnits, [])
    }

    func testExcludedTargetsAndExcludedModulesAreDropped() throws {
        let all = try collect().sourceFiles
        let collected = try collect(excludeTargets: ["UnusedImportFixtureA"], excludedModules: ["UnusedImportFixtureB"])

        XCTAssertEqual(files(ofModule: "UnusedImportFixtureA", in: collected.sourceFiles), [])
        XCTAssertEqual(files(ofModule: "UnusedImportFixtureB", in: collected.sourceFiles), [])
        XCTAssertEqual(files(ofModule: "UnusedImportFixtureC", in: collected.sourceFiles), files(ofModule: "UnusedImportFixtureC", in: all))
    }

    func testIndexExcludedFilesAreDroppedFromTheSourceFiles() throws {
        let all = try collect().sourceFiles
        let excluded = files(ofModule: "UnusedImportFixtureA", in: all)
        XCTAssertFalse(excluded.isEmpty)

        let collected = try collect(indexExclude: excluded.map(\.string))

        XCTAssertTrue(Set(collected.sourceFiles.keys.map(\.path)).isDisjoint(with: excluded))
        XCTAssertEqual(collected.sourceFiles.count, all.count - excluded.count)
    }

    /// A dependency checked out in a scratch path that the default `index_exclude` does not match, such as one outside
    /// the package, is not the package's own code.
    func testFilesInABuildDirectory_areDroppedFromTheSourceFiles() throws {
        let all = try collect().sourceFiles
        let excluded = files(ofModule: "UnusedImportFixtureA", in: all)
        let directory = try XCTUnwrap(excluded.first).removingLastComponent()
        XCTAssertFalse(excluded.isEmpty)

        let collected = try collect(buildDirectories: [directory])
        let collectedPaths = Set(collected.sourceFiles.keys.map(\.path))

        XCTAssertTrue(collectedPaths.allSatisfy { !$0.starts(with: directory) })
        XCTAssertEqual(collectedPaths, Set(all.keys.map(\.path)).filter { !$0.starts(with: directory) })
    }

    func testFilesOfTheTestModules_areMarkedAsTestFiles() throws {
        let collected = try collect(testModules: ["UnusedImportFixtureB"]).sourceFiles
        let testFiles = Set(collected.keys.filter(\.isTestFile).map(\.path))

        XCTAssertFalse(testFiles.isEmpty)
        XCTAssertEqual(testFiles, files(ofModule: "UnusedImportFixtureB", in: collected))
    }

    func testWithoutTestModules_noFileIsATestFile() throws {
        XCTAssertFalse(try collect().sourceFiles.keys.contains(where: \.isTestFile))
    }
}
