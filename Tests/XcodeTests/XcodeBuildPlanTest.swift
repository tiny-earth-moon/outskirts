#if os(macOS)
    import Configuration
    import Foundation
    import Logger
    @testable import ProjectDrivers
    import Shared
    import SystemPackage
    import TestShared
    @testable import XcodeSupport
    import XCTest

    /// `--print-commands` on an Xcode project: the plan names the `xcodebuild` commands the driver's build runs, one
    /// per scheme and variant, and runs none of them.
    final class XcodeBuildPlanTest: XCTestCase {
        private final class RecordingShell: Shell, @unchecked Sendable {
            private(set) var commands: [[String]] = []

            var buildCommands: [[String]] {
                commands.filter { $0.contains("build-for-testing") }
            }

            func exec(_ args: [String]) throws -> String {
                commands.append(args)
                return args.contains("-showBuildSettings") ? "[]" : "Xcode 0.0"
            }
        }

        private final class ProjectStub: XcodeProjectlike {
            let path = FilePath("/tmp/Sample/Sample.xcodeproj")
            let targets: Set<XcodeTarget> = []
            let type = "project"
            let sourceRoot = FilePath("/tmp/Sample")

            func schemes(additionalArguments _: [String]) throws -> Set<String> {
                []
            }
        }

        private let logger = Logger(quiet: true, verbose: false, colorMode: .never)

        private func driver(_ configuration: Configuration, shell: RecordingShell) -> XcodeProjectDriver {
            XcodeProjectDriver(
                logger: logger,
                configuration: configuration,
                xcodebuild: Xcodebuild(shell: shell, logger: logger, cacheDirectory: TestCacheDirectory.path),
                project: ProjectStub(),
                schemes: ["SchemeA", "SchemeB"]
            )
        }

        private func planAndBuild(_ configuration: Configuration) throws -> (plan: BuildPlan, planShell: RecordingShell, built: [[String]]) {
            let planShell = RecordingShell()
            let plan = try driver(configuration, shell: planShell).buildPlan()
            let buildShell = RecordingShell()
            try driver(configuration, shell: buildShell).build()
            return (plan, planShell, buildShell.buildCommands)
        }

        func testBuildCommand_isTheCommandBuildRuns() throws {
            let shell = RecordingShell()
            let xcodebuild = Xcodebuild(shell: shell, logger: logger, cacheDirectory: TestCacheDirectory.path)

            let command = try xcodebuild.buildCommand(project: ProjectStub(), scheme: "SchemeA", allSchemes: ["SchemeA"], additionalArguments: ["-quiet"])
            XCTAssertEqual(shell.buildCommands, [])
            try xcodebuild.build(project: ProjectStub(), scheme: "SchemeA", allSchemes: ["SchemeA"], additionalArguments: ["-quiet"])

            XCTAssertEqual(shell.buildCommands, [command])
            XCTAssertEqual(Array(command.prefix(5)), ["xcodebuild", "-project", "/tmp/Sample/Sample.xcodeproj", "-scheme", "SchemeA"])
        }

        func testPlan_hasOneCommandPerScheme_andRunsNoBuild() throws {
            let configuration = Configuration()
            configuration.buildArguments = ["SWIFT_TREAT_WARNINGS_AS_ERRORS=NO"]

            let (plan, planShell, built) = try planAndBuild(configuration)

            XCTAssertEqual(plan.commands.count, 2)
            XCTAssertEqual(plan.commands, built)
            XCTAssertEqual(planShell.buildCommands, [])
            XCTAssertEqual(plan.indexStores.count, 1)
            XCTAssertTrue(plan.indexStores[0].hasSuffix("/Index.noindex/DataStore"))
        }

        func testPlan_everyVariant_hasOneCommandPerSchemeAndVariant() throws {
            let configuration = Configuration()
            configuration.everyVariant = true
            configuration.variantPlatforms = ["macOS", "iOS"]
            configuration.variantConfigurations = ["Debug"]

            let (plan, planShell, built) = try planAndBuild(configuration)

            XCTAssertEqual(plan.commands, built)
            XCTAssertEqual(planShell.buildCommands, [])
            XCTAssertEqual(plan.indexStores.count, Set(plan.indexStores).count)
            XCTAssertGreaterThan(plan.indexStores.count, 1)
        }

        func testPlan_skipBuild_hasNoCommand() throws {
            let configuration = Configuration()
            configuration.skipBuild = true

            let (plan, planShell, built) = try planAndBuild(configuration)

            XCTAssertEqual(plan.commands, [])
            XCTAssertEqual(built, [])
            XCTAssertEqual(planShell.buildCommands, [])
        }
    }
#endif
