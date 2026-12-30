import Configuration
import Foundation
import Shared

/// Builds references from the types with a synthesized `init(from:)` or `encode(to:)` to the overloads that extensions
/// add to the keyed coding containers.
///
/// The synthesized code calls `decode(_:forKey:)`, `encode(_:forKey:)` and their `IfPresent` variants, and overload
/// resolution picks the most specific one, but the index store has no reference for these calls. Which overload each
/// property selects is unknown, so a type references them all.
final class CodableContainerOverloadReferenceBuilder: GraphOnlyMutator {
    private static let decodingContainers: Set = ["KeyedDecodingContainer", "KeyedDecodingContainerProtocol"]
    private static let decodingMethods: Set = ["decode(_:forKey:)", "decodeIfPresent(_:forKey:)"]
    private static let encodingContainers: Set = ["KeyedEncodingContainer", "KeyedEncodingContainerProtocol"]
    private static let encodingMethods: Set = ["encode(_:forKey:)", "encodeIfPresent(_:forKey:)"]

    private let graph: SourceGraph

    init(graph: SourceGraph) {
        self.graph = graph
    }

    func mutate() {
        let decodingOverloads = overloads(of: Self.decodingMethods, in: Self.decodingContainers)
        let encodingOverloads = overloads(of: Self.encodingMethods, in: Self.encodingContainers)

        guard !decodingOverloads.isEmpty || !encodingOverloads.isEmpty else { return }

        for type in graph.declarations(ofKinds: Declaration.Kind.discreteConformableKinds) {
            if !decodingOverloads.isEmpty, graph.supportsDecoding(type), !declares(type, .functionConstructor, "init(from:)") {
                addReferences(to: decodingOverloads, from: type)
            }

            if !encodingOverloads.isEmpty, graph.supportsEncoding(type), !declares(type, .functionMethodInstance, "encode(to:)") {
                addReferences(to: encodingOverloads, from: type)
            }
        }
    }

    // MARK: - Private

    /// The containers are external types, whose extensions `ExtensionReferenceBuilder` leaves in the graph.
    private func overloads(of methods: Set<String>, in containers: Set<String>) -> [Declaration] {
        graph.declarations(ofKinds: [.extensionStruct, .extensionProtocol])
            .filter { containers.contains($0.name) }
            .flatMap(\.declarations)
            .filter { $0.kind == .functionMethodInstance && methods.contains($0.name) }
    }

    private func declares(_ type: Declaration, _ kind: Declaration.Kind, _ name: String) -> Bool {
        type.declarations.contains { $0.kind == kind && $0.name == name && !$0.isImplicit }
    }

    private func addReferences(to overloads: [Declaration], from type: Declaration) {
        for overload in overloads {
            for usr in overload.usrs {
                let reference = Reference(
                    name: overload.name,
                    kind: .normal,
                    declarationKind: overload.kind,
                    usr: usr,
                    location: type.location
                )
                reference.parent = type
                graph.add(reference, from: type)
            }
        }
    }
}
