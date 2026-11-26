import Foundation
import Testing

@testable import OSC

@Suite("ResumeToken")
struct ResumeTokenTests {
    @Test(
        "accepts 22 to 64 characters of [A-Za-z0-9_-]",
        arguments: [
            String(repeating: "a", count: 22),
            String(repeating: "Z", count: 64),
            "dummy-token-replace-me",
            "abc_DEF-0123456789xyzQ",
        ]
    )
    func valid(token: String) {
        #expect(ResumeToken(token) != nil)
    }

    @Test(
        "rejects other tokens",
        arguments: [
            "",
            String(repeating: "a", count: 21),
            String(repeating: "a", count: 65),
            "dummy token replace me",
            "dummy-token-replace-me=",
        ]
    )
    func invalid(token: String) {
        #expect(ResumeToken(token) == nil)
    }

    @Test("reads OSC7577_TOKEN; without it the protocol is unsupported")
    func environment() {
        #expect(
            ResumeToken(environment: ["OSC7577_TOKEN": "dummy-token-replace-me"])
                == ResumeToken("dummy-token-replace-me")
        )
        #expect(ResumeToken(environment: [:]) == nil)
        #expect(ResumeToken(environment: ["OSC7577_TOKEN": "short"]) == nil)
    }

    @Test("never prints its value")
    func redacted() throws {
        let token = try #require(ResumeToken("dummy-token-replace-me"))
        #expect(!"\(token)".contains("dummy"))
        #expect(!String(reflecting: token).contains("dummy"))
    }

    @Test("removing drops only the token")
    func removing() {
        let environment = ["OSC7577_TOKEN": "dummy-token-replace-me", "PATH": "/usr/bin"]
        #expect(ResumeToken.removing(from: environment) == ["PATH": "/usr/bin"])
    }
}
