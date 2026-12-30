@testable import TestShared
import XCTest

/// https://github.com/tiny-earth-moon/outskirts/issues/441
extension RetentionTest {
    func testRetainsCodableContainerOverloads() {
        analyze(retainPublic: true) {
            assertReferenced(.extensionStruct("KeyedDecodingContainer")) {
                self.assertReferenced(.functionMethodInstance("decode(_:forKey:)"))
                self.assertReferenced(.functionMethodInstance("decodeIfPresent(_:forKey:)"))
                self.assertReferenced(.functionMethodInstance("fixture441Fallback()"))
                self.assertNotReferenced(.functionMethodInstance("fixture441Unused()"))
            }
            assertReferenced(.extensionProtocol("KeyedDecodingContainerProtocol")) {
                self.assertReferenced(.functionMethodInstance("decode(_:forKey:)"))
            }
            assertReferenced(.extensionStruct("KeyedEncodingContainer")) {
                self.assertReferenced(.functionMethodInstance("encode(_:forKey:)"))
                self.assertReferenced(.functionMethodInstance("encodeIfPresent(_:forKey:)"))
            }
        }
    }

    func testCodableContainerOverloadsWithoutSynthesizedCode() {
        analyze(retainPublic: true) {
            assertReferenced(.extensionStruct("KeyedDecodingContainer")) {
                self.assertNotReferenced(.functionMethodInstance("decode(_:forKey:)"))
            }
            assertReferenced(.extensionStruct("KeyedEncodingContainer")) {
                self.assertNotReferenced(.functionMethodInstance("encode(_:forKey:)"))
            }
        }
    }

    func testCodableContainerOverloadsOfDecodableOnlyType() {
        analyze(retainPublic: true) {
            assertReferenced(.extensionStruct("KeyedDecodingContainer")) {
                self.assertReferenced(.functionMethodInstance("decode(_:forKey:)"))
            }
            assertReferenced(.extensionStruct("KeyedEncodingContainer")) {
                self.assertNotReferenced(.functionMethodInstance("encode(_:forKey:)"))
            }
        }
    }
}
