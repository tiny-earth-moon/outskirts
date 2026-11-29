import Foundation

public extension SourceGraph {
    func addUsedLocalizedStringKeys(_ keys: Set<String>) {
        usedLocalizedStringKeys.formUnion(keys)
    }

    func addHashableKeyedLocalizedStringKeys(_ keys: Set<String>) {
        hashableKeyedLocalizedStringKeys.formUnion(keys)
    }

    func addRuntimeLocalizedStringKeyPrefixes(_ prefixes: Set<String>, modules: Set<String>) {
        for module in modules {
            runtimeLocalizedStringKeyPrefixesByModule[module, default: []].formUnion(prefixes)
        }
    }

    func addRuntimeLocalizedStringKeyPrefixes(_ prefixes: Set<String>) {
        runtimeLocalizedStringKeyPrefixes.formUnion(prefixes)
    }

    /// With `report_test_only`, records the keys that a file outside the test targets uses.
    func addLocalizedStringKeysOutsideTestFiles(_ keys: Set<String>, hashableKeyedKeys: Set<String> = []) {
        localizedStringKeyUsesOutsideTestFiles.keys.formUnion(keys)
        localizedStringKeyUsesOutsideTestFiles.hashableKeyedKeys.formUnion(hashableKeyedKeys)
    }

    /// With `report_test_only`, records the prefixes of the keys that a file outside the test targets builds at runtime
    /// and looks up in the bundle of its modules.
    func addRuntimeLocalizedStringKeyPrefixesOutsideTestFiles(_ prefixes: Set<String>, modules: Set<String>) {
        for module in modules {
            localizedStringKeyUsesOutsideTestFiles.runtimePrefixesByModule[module, default: []].formUnion(prefixes)
        }
    }

    /// With `report_test_only`, records the prefixes of the keys that a file outside the test targets builds at runtime
    /// and looks up in an unknown bundle.
    func addRuntimeLocalizedStringKeyPrefixesOutsideTestFiles(_ prefixes: Set<String>) {
        localizedStringKeyUsesOutsideTestFiles.runtimePrefixes.formUnion(prefixes)
    }
}
