import Foundation

@propertyWrapper
public struct Fixture441Wrapper: Codable {
    public var wrappedValue: Int?

    public init(wrappedValue: Int?) {
        self.wrappedValue = wrappedValue
    }
}

public struct Fixture441Plain: Codable {
    public var value: Int
}

public struct Fixture441ViaProtocol: Codable {
    public var value: Int
}

extension KeyedDecodingContainer {
    func decode(_ type: Fixture441Wrapper.Type, forKey key: Key) throws -> Fixture441Wrapper {
        try decodeIfPresent(type, forKey: key) ?? Fixture441Wrapper(wrappedValue: fixture441Fallback())
    }

    func decodeIfPresent(_: Fixture441Plain.Type, forKey _: Key) throws -> Fixture441Plain? {
        nil
    }

    func fixture441Fallback() -> Int { 0 }

    func fixture441Unused() {}
}

extension KeyedDecodingContainerProtocol {
    func decode(_: Fixture441ViaProtocol.Type, forKey _: Key) throws -> Fixture441ViaProtocol {
        Fixture441ViaProtocol(value: 0)
    }
}

extension KeyedEncodingContainer {
    mutating func encode(_ value: Fixture441Wrapper, forKey key: Key) throws {
        try encode(value.wrappedValue ?? 0, forKey: key)
    }

    mutating func encodeIfPresent(_: Fixture441Plain?, forKey _: Key) throws {}
}

public struct Fixture441Event: Codable {
    @Fixture441Wrapper public var wrapped: Int?
    public var plain: Fixture441Plain?
    public var viaProtocol: Fixture441ViaProtocol
}
