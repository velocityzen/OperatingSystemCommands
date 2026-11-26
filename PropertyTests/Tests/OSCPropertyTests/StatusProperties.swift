import HegelTesting
import OSC
import Testing

@Suite("Program Status properties", .hegel)
struct StatusProperties {
    enum Reach {
        static let accepted = "accepted"
        static let acceptedBlocked = "accepted blocked with kind and progress"
        static let acceptedFullID = "accepted an id of 8 levels"
        static let acceptedLongMessage = "accepted a message over 2000 bytes"
        static let acceptedEmptyText = "accepted an empty title or message"
        static func rejected(_ error: ProgramStatusError) -> String {
            switch error {
                case .invalidID: "rejected: id"
                case .invalidApp: "rejected: app"
                case .invalidProgress: "rejected: progress"
                case .controlCharacter(let field): "rejected: control character in \(field)"
                case .textTooLong(let field, _, _): "rejected: \(field) too long"
                case .noTerminal, .writeFailed, .invalidReply: "unexpected"
            }
        }
    }

    /// The encoder fails with the first error the specification's rules
    /// find, in key order, and otherwise produces a sequence of at most 4096
    /// bytes that decodes back to the same report.
    @Test(.hegel(testCases: 1_000))
    func encodesExactlyWhatTheSpecAllows() throws {
        try property(
            reaching: [
                Reach.accepted, Reach.acceptedBlocked, Reach.acceptedFullID,
                Reach.acceptedLongMessage, Reach.acceptedEmptyText,
                Reach.rejected(.invalidID("")), Reach.rejected(.invalidApp("")),
                Reach.rejected(.invalidProgress(0)),
                Reach.rejected(.controlCharacter(.title)),
                Reach.rejected(.controlCharacter(.message)),
                Reach.rejected(.textTooLong(.title, bytes: 0, limit: 0)),
                Reach.rejected(.textTooLong(.message, bytes: 0, limit: 0)),
            ]
        ) { tc in
            let report = try tc.draw(StatusGen.report, named: "report")
            let terminator = try tc.draw(.element(of: [Terminator.st, .bel]), named: "terminator")
            let result = StatusEncoder.encode(report, terminator: terminator)

            if let error = Model.statusError(report) {
                #expect(result == .failure(error))
                try tc.event(Reach.rejected(error))
                return
            }

            let sequence = try #require(try? result.get(), "a valid report")
            #expect(sequence.utf8.count <= 4096)
            #expect(Decoder.status(sequence) == .success(report))

            try tc.event(Reach.accepted)
            if case .blocked(.some, .some) = report.state { try tc.event(Reach.acceptedBlocked) }
            if report.id?.split(separator: "/").count == 8 { try tc.event(Reach.acceptedFullID) }
            if (report.message?.utf8.count ?? 0) > 2000 { try tc.event(Reach.acceptedLongMessage) }
            if report.title == "" || report.message == "" { try tc.event(Reach.acceptedEmptyText) }
        }
    }

    /// `singleLine` makes any text reportable: the result has no control
    /// characters, no leading or trailing spaces, and passes through
    /// `singleLine` unchanged.
    @Test(.hegel(testCases: 500))
    func singleLineMakesTextReportable() throws {
        try property(reaching: ["changed the text"]) { tc in
            let text = try tc.draw(
                .oneOf(
                    TextGen.text(count: 0...30),
                    .string(of: .characters(" \t\n\r\u{1B}\u{07}\u{85}ab"), count: 0...30)
                ),
                named: "text"
            )
            let line = StatusText.singleLine(text)

            #expect(!Model.hasControl(line))
            #expect(line.first != " " && line.last != " ")
            #expect(StatusText.singleLine(line) == line)
            #expect(Model.statusError(.error(line)) == nil)
            if line != text { try tc.event("changed the text") }
        }
    }
}
