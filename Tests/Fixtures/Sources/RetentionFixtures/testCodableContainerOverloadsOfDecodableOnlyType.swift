import Foundation

public struct Fixture443Value: Decodable {}

extension KeyedDecodingContainer {
    func decode(_: Fixture443Value.Type, forKey _: Key) throws -> Fixture443Value {
        Fixture443Value()
    }
}

extension KeyedEncodingContainer {
    mutating func encode(_: Fixture443Value, forKey _: Key) throws {}
}

public enum Fixture443Event: Decodable {
    case single(value: Fixture443Value)
}
