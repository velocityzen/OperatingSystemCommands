import Foundation
import Testing

@testable import OSC

@Suite("ResumeEncoder")
struct ResumeEncoderTests {
    /// The token the specification's examples are signed with.
    static let token = ResumeToken("dummy-token-replace-me")!
    /// The time the specification's examples use.
    static let time = Date(timeIntervalSince1970: 1_795_543_200)

    @Test("matches the specification's clear example")
    func clearExample() throws {
        let report = ResumeReport.clear(pid: 74877, time: Self.time)
        #expect(
            try ResumeEncoder.encode(report, token: Self.token).get()
                == osc(
                    "pid=74877:time=1795543200:clear=1:mac=c30603369f98fef581a4098be889175b0c74f0641e49f8b25f4326cb38f97c93",
                    number: 7577
                )
        )
    }

    @Test("matches the specification's wrapper example")
    func wrapperExample() throws {
        let report = ResumeReport.resume(
            ["resume-wrap", "ssh", "devbox"],
            pid: 90412,
            time: Self.time
        )
        #expect(
            try ResumeEncoder.encode(report, token: Self.token).get()
                == osc(
                    "pid=90412:time=1795543200:argv=cmVzdW1lLXdyYXA=,c3No,ZGV2Ym94:mac=e76149d0ba54a83570ffab0583867dacdfa23928ba9d18604f0badea88b62b65",
                    number: 7577
                )
        )
    }

    @Test("cwd follows argv, base64 like every argument")
    func directory() throws {
        let report = ResumeReport.resume(
            ["lazygit"],
            directory: "/home/user/src/project",
            pid: 1,
            time: Self.time
        )
        let body =
            "pid=1:time=1795543200:argv=bGF6eWdpdA==:cwd=L2hvbWUvdXNlci9zcmMvcHJvamVjdA=="
        let mac = OSC.SHA256.hex(body + ":dummy-token-replace-me")
        #expect(
            try ResumeEncoder.encode(report, token: Self.token).get()
                == osc("\(body):mac=\(mac)", number: 7577)
        )
    }

    @Test("an empty argument after the program is kept")
    func emptyArgument() throws {
        let report = ResumeReport.resume(["echo", ""], pid: 1, time: Self.time)
        let sequence = try ResumeEncoder.encode(report, token: Self.token, terminator: .bel).get()
        #expect(sequence.hasPrefix("\u{1B}]7577;pid=1:time=1795543200:argv=ZWNobw==,:mac="))
        #expect(sequence.hasSuffix("\u{07}"))
    }

    @Test("time is whole seconds, rounded down")
    func fractionalTime() throws {
        let report = ResumeReport.clear(pid: 1, time: Date(timeIntervalSince1970: 1_795_543_200.9))
        let sequence = try ResumeEncoder.encode(report, token: Self.token).get()
        #expect(sequence.contains(":time=1795543200:"))
    }

    static let early = Date(timeIntervalSince1970: 0.5)

    @Test(
        "rejects reports outside the specification",
        arguments: [
            (ResumeReport.clear(pid: 0, time: time), ProgramResumeError.invalidPID(0)),
            (.clear(pid: 1, time: early), .invalidTime(early)),
            (.resume([], pid: 1, time: time), .noArguments),
            (.resume(["./run.sh"], pid: 1, time: time), .invalidProgram("./run.sh")),
            (.resume(["bin/run"], pid: 1, time: time), .invalidProgram("bin/run")),
            (.resume(["-x"], pid: 1, time: time), .invalidProgram("-x")),
            (.resume([""], pid: 1, time: time), .invalidProgram("")),
            (.resume(["vim", "a\nb"], pid: 1, time: time), .controlCharacter(.argument(1))),
            (
                .resume(["vim"], directory: "project", pid: 1, time: time),
                .relativeDirectory("project")
            ),
            (
                .resume(["vim"], directory: "/tmp/\u{1B}", pid: 1, time: time),
                .controlCharacter(.directory)
            ),
            (
                .resume(Array(repeating: "x", count: 65), pid: 1, time: time),
                .tooManyArguments(count: 65, limit: 64)
            ),
        ]
    )
    func invalid(report: ResumeReport, error: ProgramResumeError) {
        #expect(ResumeEncoder.encode(report, token: Self.token) == .failure(error))
    }

    @Test(
        "absolute paths and command names are programs",
        arguments: ["/usr/bin/vim", "vim", "git-lfs", "/"]
    )
    func programs(program: String) {
        #expect(ResumeValidate.isProgram(program))
    }

    @Test("64 arguments are allowed, but the sequence must fit 2048 bytes")
    func limits() throws {
        let fits = ResumeReport.resume(Array(repeating: "x", count: 64), pid: 1, time: Self.time)
        #expect(try ResumeEncoder.encode(fits, token: Self.token).get().utf8.count <= 2048)

        let long = ResumeReport.resume(
            ["vim", String(repeating: "a", count: 1600)],
            pid: 1,
            time: Self.time
        )
        let result = ResumeEncoder.encode(long, token: Self.token)
        guard case .failure(.sequenceTooLong(let bytes, 2048)) = result else {
            Issue.record("expected sequenceTooLong, got \(result)")
            return
        }
        #expect(bytes > 2048)
    }
}
