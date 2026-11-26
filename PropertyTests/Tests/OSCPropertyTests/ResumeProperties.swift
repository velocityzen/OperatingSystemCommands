import Foundation
import HegelTesting
import OSC
import Testing

@Suite("Program Resume properties", .hegel)
struct ResumeProperties {
    enum Reach {
        static let accepted = "accepted"
        static let acceptedResume = "accepted a resume command"
        static let acceptedClear = "accepted a clear"
        static let acceptedDirectory = "accepted a directory"
        static let acceptedEmptyArgument = "accepted an empty argument"
        static let acceptedManyArguments = "accepted 64 arguments"
        static let acceptedNearLimit = "accepted within 100 bytes of 2048"
        static let tooLong = "rejected: too long"
        static func rejected(_ error: ProgramResumeError) -> String {
            switch error {
                case .invalidPID: "rejected: pid"
                case .invalidTime: "rejected: time"
                case .noArguments: "rejected: no arguments"
                case .invalidProgram: "rejected: program"
                case .tooManyArguments: "rejected: too many arguments"
                case .relativeDirectory: "rejected: relative directory"
                case .controlCharacter(.argument): "rejected: control character in an argument"
                case .controlCharacter(.directory): "rejected: control character in the directory"
                case .sequenceTooLong: tooLong
                case .noTerminal, .writeFailed: "unexpected"
            }
        }
    }

    /// The encoder accepts a report exactly when the specification's rules
    /// do, and a sequence it accepts decodes, with a valid mac, to exactly
    /// the pid, time in whole seconds, and command that went in.
    @Test(.hegel(testCases: 1_000))
    func encodesExactlyWhatTheSpecAllows() throws {
        try property(
            reaching: [
                Reach.acceptedResume, Reach.acceptedClear, Reach.acceptedDirectory,
                Reach.acceptedEmptyArgument, Reach.tooLong,
                Reach.rejected(.invalidPID(0)), Reach.rejected(.invalidTime(Date())),
                Reach.rejected(.noArguments), Reach.rejected(.invalidProgram("")),
                Reach.rejected(.tooManyArguments(count: 0, limit: 0)),
                Reach.rejected(.relativeDirectory("")),
                Reach.rejected(.controlCharacter(.argument(0))),
                Reach.rejected(.controlCharacter(.directory)),
            ],
            reachingAfter: [Reach.acceptedNearLimit: 500, Reach.acceptedManyArguments: 500]
        ) { tc in
            let tokenText = try tc.draw(ResumeGen.validTokenText, named: "token")
            let token = try #require(ResumeToken(tokenText))
            let report = try tc.draw(ResumeGen.report, named: "report")
            let terminator = try tc.draw(.element(of: [Terminator.st, .bel]), named: "terminator")
            let result = ResumeEncoder.encode(report, token: token, terminator: terminator)

            if let error = Model.resumeValueError(report) {
                #expect(result == .failure(error))
                try tc.event(Reach.rejected(error))
                return
            }

            let bytes = Model.resumeSequenceBytes(report) - (terminator == .bel ? 1 : 0)
            guard bytes <= Model.maxSequenceBytes else {
                #expect(result == .failure(.sequenceTooLong(bytes: bytes, limit: 2048)))
                try tc.event(Reach.tooLong)
                return
            }

            let sequence = try #require(try? result.get(), "a valid report of \(bytes) bytes")
            #expect(sequence.utf8.count == bytes)
            let decoded = Decoder.resume(sequence, token: tokenText)
            let seconds = Int(report.time.timeIntervalSince1970.rounded(.down))
            #expect(
                decoded
                    == .success(.init(pid: report.pid, seconds: seconds, command: report.command))
            )

            try tc.event(Reach.accepted)
            if bytes > Model.maxSequenceBytes - 100 { try tc.event(Reach.acceptedNearLimit) }
            switch report.command {
                case .clear:
                    try tc.event(Reach.acceptedClear)
                case .resume(let arguments, let directory):
                    try tc.event(Reach.acceptedResume)
                    if directory != nil { try tc.event(Reach.acceptedDirectory) }
                    if arguments.contains("") { try tc.event(Reach.acceptedEmptyArgument) }
                    if arguments.count == Model.maxArguments {
                        try tc.event(Reach.acceptedManyArguments)
                    }
            }
        }
    }

    /// A report signed with one token never verifies with another: the mac
    /// depends on the token.
    @Test(.hegel(testCases: 200))
    func macDependsOnTheToken() throws {
        try property { tc in
            let first = try tc.draw(ResumeGen.validTokenText, named: "first")
            let second = try tc.draw(ResumeGen.validTokenText, named: "second")
            try tc.assume(first != second)
            let arguments = try tc.draw(
                .array(of: .string(of: TextGen.printable, count: 0...10), count: 0...3),
                named: "arguments"
            )
            let pid = try tc.draw(Gen<Int32>.integer(in: 1 ... .max), named: "pid")
            let report = ResumeReport.resume(
                ["vim"] + arguments,
                pid: pid,
                time: Date(timeIntervalSince1970: 1_795_543_200)
            )
            let sequence = try ResumeEncoder.encode(report, token: #require(ResumeToken(first)))
                .get()

            #expect(Decoder.resume(sequence, token: first).isSuccess)
            #expect(Decoder.resume(sequence, token: second) == .failure(.mac))
        }
    }

    /// `ResumeToken` accepts exactly 22 to 64 characters of `[A-Za-z0-9_-]`,
    /// from a string or from `OSC7577_TOKEN`, and never prints its value.
    @Test(.hegel(testCases: 500))
    func tokensFollowTheGrammar() throws {
        try property(reaching: ["valid token", "invalid token"]) { tc in
            let text = try tc.draw(ResumeGen.tokenText, named: "text")
            let token = ResumeToken(text)

            #expect((token != nil) == Model.isToken(text))
            #expect(ResumeToken(environment: ["OSC7577_TOKEN": text]) == token)
            if let token {
                #expect(!"\(token)".contains(text))
                #expect(!String(reflecting: token).contains(text))
            }
            try tc.event(token == nil ? "invalid token" : "valid token")
        }
    }
}

extension Result {
    var isSuccess: Bool {
        if case .success = self { true } else { false }
    }
}
