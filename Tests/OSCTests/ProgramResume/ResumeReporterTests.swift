import Foundation
import Testing

@testable import OSC

@Suite("ProgramResumeReporter")
struct ResumeReporterTests {
    static let token = ResumeToken("dummy-token-replace-me")!

    @Test("exists only when the terminal set a token")
    func fromEnvironment() {
        #expect(ProgramResumeReporter(environment: [:]) == nil)
        #expect(
            ProgramResumeReporter(environment: ["OSC7577_TOKEN": "dummy-token-replace-me"])
                != nil
        )
    }

    @Test("writes the signed report to its destination")
    func sendWrites() throws {
        let pipe = Pipe()
        let reporter = ProgramResumeReporter(
            token: Self.token,
            destination: .fileHandle(pipe.fileHandleForWriting)
        )

        let result = reporter.send(
            .clear(pid: 74877, time: Date(timeIntervalSince1970: 1_795_543_200))
        )
        try pipe.fileHandleForWriting.close()

        #expect(result.isSuccess)
        #expect(
            Self.text(of: pipe)
                == osc(
                    "pid=74877:time=1795543200:clear=1:mac=c30603369f98fef581a4098be889175b0c74f0641e49f8b25f4326cb38f97c93",
                    number: 7577
                )
        )
    }

    @Test("writes nothing when the report is invalid")
    func invalidWritesNothing() throws {
        let pipe = Pipe()
        let reporter = ProgramResumeReporter(
            token: Self.token,
            destination: .fileHandle(pipe.fileHandleForWriting)
        )

        let result = reporter.send(.resume(["./run.sh"]))
        try pipe.fileHandleForWriting.close()

        #expect(throws: ProgramResumeError.invalidProgram("./run.sh")) { try result.get() }
        #expect(Self.text(of: pipe).isEmpty)
    }

    @Test("a report defaults to this process and the current time")
    func defaults() {
        let report = ResumeReport.clear()
        #expect(report.pid == ProcessInfo.processInfo.processIdentifier)
        #expect(abs(report.time.timeIntervalSinceNow) < 5)
    }

    static func text(of pipe: Pipe) -> String {
        String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    }
}
