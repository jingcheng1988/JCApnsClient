import Testing
import Foundation
@testable import JCApnsClient

@Suite("Base64URL Encoding", .serialized)
struct Base64URLTests {

    @Test("标准 base64 字符替换正确")
    func base64urlReplacement() {
        let data = Data([0xfb, 0xff, 0xfe])
        let encoded = data.base64urlEncoded
        #expect(encoded == "-__-")
        #expect(!encoded.contains("+"))
        #expect(!encoded.contains("/"))
        #expect(!encoded.contains("="))
    }

    @Test("空数据编码为空字符串")
    func emptyData() {
        let data = Data()
        #expect(data.base64urlEncoded == "")
    }

    @Test("单字节编码无填充")
    func singleByte() {
        let data = Data([0xFF])
        let encoded = data.base64urlEncoded
        #expect(encoded == "_w")
        #expect(!encoded.contains("="))
    }

    @Test("两字节编码无填充")
    func twoBytes() {
        let data = Data([0x00, 0x01])
        let encoded = data.base64urlEncoded
        #expect(encoded == "AAE")
        #expect(!encoded.contains("="))
    }

    @Test("三字节编码无填充")
    func threeBytes() {
        let data = Data([0x48, 0x65, 0x6C])
        let encoded = data.base64urlEncoded
        #expect(encoded == "SGVs")
    }

    @Test("大数据块 roundtrip 验证")
    func largeDataRoundtrip() {
        var bytes = [UInt8](repeating: 0, count: 256)
        for i in 0..<256 { bytes[i] = UInt8(i) }
        let original = Data(bytes)
        let encoded = original.base64urlEncoded

        let standard = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let padded = standard.padding(toLength: ((standard.count + 3) / 4) * 4, withPad: "=", startingAt: 0)
        let decoded = Data(base64Encoded: padded)
        #expect(decoded == original)
    }
}
