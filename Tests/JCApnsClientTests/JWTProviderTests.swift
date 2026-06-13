import Testing
import Foundation
@testable import JCApnsClient

@Suite("JWTProvider DER-to-Raw", .serialized)
struct JWTProviderTests {

    private func makeDER(r: [UInt8], s: [UInt8]) -> Data {
        let rPart: [UInt8] = [0x02, UInt8(r.count)] + r
        let sPart: [UInt8] = [0x02, UInt8(s.count)] + s
        let totalLength = rPart.count + sPart.count
        return Data([0x30, UInt8(totalLength)] + rPart + sPart)
    }

    @Test("标准 32 字节 R/S 分量生成 64 字节 raw")
    func standardDER() throws {
        let r = [UInt8](repeating: 0x01, count: 32)
        let s = [UInt8](repeating: 0x02, count: 32)
        let der = makeDER(r: r, s: s)

        let raw = try JWTProvider.derToRaw(der)
        #expect(raw.count == 64)
        #expect(raw.prefix(32) == Data(r))
        #expect(raw.suffix(32) == Data(s))
    }

    @Test("带前导零的 33 字节 R 分量正确截取")
    func leadingZeroR() throws {
        var rBytes = [UInt8](repeating: 0xAB, count: 32)
        rBytes.insert(0x00, at: 0)
        let sBytes = [UInt8](repeating: 0xCD, count: 32)
        let der = makeDER(r: rBytes, s: sBytes)

        let raw = try JWTProvider.derToRaw(der)
        #expect(raw.count == 64)
        let firstByte = [UInt8](raw)[0]
        #expect(firstByte == 0xAB)
    }

    @Test("短 R 分量左填充零")
    func shortR() throws {
        let r: [UInt8] = [0x01, 0x02]
        let s = [UInt8](repeating: 0x03, count: 32)
        let der = makeDER(r: r, s: s)

        let raw = try JWTProvider.derToRaw(der)
        #expect(raw.count == 64)
        #expect(raw[29] == 0x00)
        #expect(raw[30] == 0x01)
        #expect(raw[31] == 0x02)
    }

    @Test("空数据抛出 invalidSignature")
    func emptyDataThrows() throws {
        #expect(throws: JWTError.self) {
            try JWTProvider.derToRaw(Data())
        }
    }

    @Test("非 0x30 开头抛出 invalidSignature")
    func badPrefixThrows() throws {
        #expect(throws: JWTError.self) {
            try JWTProvider.derToRaw(Data([0x31, 0x04, 0x02, 0x01, 0x00, 0x02, 0x01, 0x00]))
        }
    }

    @Test("多字节长度编码被拒绝")
    func multiByteRLengthRejected() throws {
        var der = makeDER(r: [UInt8](repeating: 0x01, count: 32), s: [UInt8](repeating: 0x02, count: 32))
        der[3] = 0x81
        #expect(throws: JWTError.self) {
            try JWTProvider.derToRaw(der)
        }
    }
}
