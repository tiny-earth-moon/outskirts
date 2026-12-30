import Foundation

public struct Fixture442Value {}

extension KeyedDecodingContainer {
    func decode(_: Fixture442Value.Type, forKey _: Key) throws -> Fixture442Value {
        Fixture442Value()
    }
}

extension KeyedEncodingContainer {
    mutating func encode(_: Fixture442Value, forKey _: Key) throws {}
}

public struct Fixture442Event {
    public var value: Int

    enum CodingKeys: CodingKey {
        case value
    }
}

extension Fixture442Event: Codable {
    public init(from decoder: Decoder) throws {
        value = try decoder.container(keyedBy: CodingKeys.self).decode(Int.self, forKey: .value)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(value, forKey: .value)
    }
}
