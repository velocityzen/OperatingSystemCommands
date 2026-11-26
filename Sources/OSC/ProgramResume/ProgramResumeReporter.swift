import Foundation

/// Sends resume reports for one program: signs them with the terminal's
/// token, encodes, and writes.
///
/// ```swift
/// guard let resume = ProgramResumeReporter() else { return }  // no OSC7577_TOKEN
/// ResumeToken.removeFromEnvironment()                          // keep it from children
///
/// resume.send(.resume(["nvim", "-S", sessionPath]))
/// // … and when the user quits:
/// resume.send(.clear())
/// ```
public struct ProgramResumeReporter: Sendable {
    /// Signs every report.
    public let token: ResumeToken
    /// Where encoded reports are written.
    public let destination: Destination
    /// What closes each sequence.
    public let terminator: Terminator

    /// A reporter that writes to the controlling terminal and ends each
    /// sequence with ST, unless told otherwise.
    public init(
        token: ResumeToken,
        destination: Destination = .terminal,
        terminator: Terminator = .st
    ) {
        self.token = token
        self.destination = destination
        self.terminator = terminator
    }

    /// A reporter with the token from `environment`, or `nil` when the
    /// terminal set none and so does not support the protocol.
    public init?(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        destination: Destination = .terminal,
        terminator: Terminator = .st
    ) {
        guard let token = ResumeToken(environment: environment) else { return nil }
        self.init(token: token, destination: destination, terminator: terminator)
    }

    /// Encodes and writes one report.
    ///
    /// Resuming is a hint, so the result is discardable; check it when a
    /// failure matters. On ``ProgramResumeError/sequenceTooLong(bytes:limit:)``
    /// or ``ProgramResumeError/controlCharacter(_:)``, send ``ResumeReport/clear(pid:time:)``
    /// so the terminal does not resume an older command.
    @discardableResult
    public func send(_ report: ResumeReport) -> Result<Void, ProgramResumeError> {
        ResumeEncoder.encode(report, token: token, terminator: terminator)
            .flatMap { destination.write($0, failingWith: ProgramResumeError.self) }
    }
}
