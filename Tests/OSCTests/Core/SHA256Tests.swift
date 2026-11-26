import Testing

@testable import OSC

#if canImport(CryptoKit)
    import CryptoKit
#endif

@Suite("SHA256")
struct SHA256Tests {
    /// FIPS 180-4 test vectors.
    @Test(
        "matches the standard test vectors",
        arguments: [
            ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
            ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
            (
                "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
                "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
            ),
        ]
    )
    func vectors(text: String, digest: String) {
        #expect(OSC.SHA256.hex(text) == digest)
    }

    @Test("a million a's spans many blocks")
    func longMessage() {
        #expect(
            OSC.SHA256.hex(String(repeating: "a", count: 1_000_000))
                == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0"
        )
    }

    #if canImport(CryptoKit)
        @Test("agrees with CryptoKit around every padding boundary")
        func agreesWithCryptoKit() {
            for length in 0...200 {
                let bytes = (0..<length).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) }
                let expected = Array(CryptoKit.SHA256.hash(data: bytes))
                #expect(OSC.SHA256.hash(bytes) == expected, "length \(length)")
            }
        }
    #endif
}
