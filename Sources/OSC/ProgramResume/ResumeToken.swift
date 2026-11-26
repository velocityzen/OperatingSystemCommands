import Foundation

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif canImport(Android)
    import Android
#endif

/// The secret a terminal hands the first process on a pty in `OSC7577_TOKEN`.
///
/// The token is how a program knows the terminal supports the protocol, and
/// it keys the `mac` that authenticates every report. It never appears in a
/// sequence, and its ``description`` is redacted so it does not end up in logs.
public struct ResumeToken: Sendable, Equatable, CustomStringConvertible,
    CustomDebugStringConvertible
{
    /// `OSC7577_TOKEN`.
    public static let environmentVariable = "OSC7577_TOKEN"

    let value: String

    /// A token of 22 to 64 characters of `[A-Za-z0-9_-]`, or `nil` for
    /// anything else.
    public init?(_ value: String) {
        guard ResumeValidate.isToken(value) else { return nil }
        self.value = value
    }

    /// The token the terminal set, or `nil` when there is none: the terminal
    /// does not support the protocol, and a program must not report.
    public init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let value = environment[Self.environmentVariable] else { return nil }
        self.init(value)
    }

    public var description: String { "ResumeToken(redacted)" }
    public var debugDescription: String { description }
}

extension ResumeToken {
    /// `environment` without the token, for a child process.
    ///
    /// Programs that report should not pass the token on to the programs they
    /// start.
    public static func removing(from environment: [String: String]) -> [String: String] {
        environment.filter { $0.key != environmentVariable }
    }

    /// Removes the token from this process's environment, so every child
    /// started afterwards runs without it. Read the token first.
    public static func removeFromEnvironment() {
        unsetenv(environmentVariable)
    }
}
