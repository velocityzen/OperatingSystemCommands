import Testing

@testable import OSC

@Suite("OperatingSystemCommand")
struct OperatingSystemCommandTests {
    let command = OperatingSystemCommand(number: 1234)

    @Test("frames a body with either terminator")
    func frame() {
        #expect(command.frame("a=b", terminator: .st) == "\u{1B}]1234;a=b\u{1B}\\")
        #expect(command.frame("a=b", terminator: .bel) == "\u{1B}]1234;a=b\u{07}")
    }

    @Test("finds the body of its own sequence among other bytes")
    func body() {
        #expect(command.body(in: "x\u{1B}]1234;a=b\u{07}y") == "a=b")
        #expect(command.body(in: "\u{1B}]1234;a=b\u{1B}\\") == "a=b")
        #expect(command.body(in: "\u{1B}]1234;a=b") == nil)
        #expect(command.body(in: "\u{1B}]4321;a=b\u{07}") == nil)
    }

    @Test("collect keeps every success or returns the first failure")
    func collect() {
        let ok: [Result<Int, ProgramStatusError>] = [.success(1), .success(2)]
        let failing: [Result<Int, ProgramStatusError>] = [
            .success(1), .failure(.invalidProgress(-1)), .failure(.invalidApp("x y")),
        ]
        #expect(ok.collect() == .success([1, 2]))
        #expect(failing.collect() == .failure(.invalidProgress(-1)))
    }
}
