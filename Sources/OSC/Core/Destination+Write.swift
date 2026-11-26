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

/// The output failures every protocol's error type can express, so one
/// writer serves them all.
protocol WriteFailure: Error {
    static var noTerminal: Self { get }
    static func writeFailed(_ reason: String) -> Self
}

extension Destination {
    /// Writes the sequence. Fails with ``ProgramStatusError/noTerminal`` when
    /// there is no terminal to write to — a log file or a pipe never gets
    /// escape sequences.
    public func write(_ sequence: String) -> Result<Void, ProgramStatusError> {
        write(sequence, failingWith: ProgramStatusError.self)
    }

    /// ``write(_:)`` for any protocol's error type.
    func write<Failure: WriteFailure>(
        _ sequence: String,
        failingWith _: Failure.Type
    ) -> Result<Void, Failure> {
        switch self {
            case .terminal:
                Self.writeToTerminal(sequence)
            case .standardOutput:
                Self.writeIfTerminal(sequence, to: .standardOutput)
            case .standardError:
                Self.writeIfTerminal(sequence, to: .standardError)
            case .fileHandle(let handle):
                Self.write(sequence, to: handle)
        }
    }
}

extension Destination {
    /// Opens `/dev/tty` for one write and closes it afterwards. Opening fails
    /// when the process has no controlling terminal (CI, cron, daemons).
    static func writeToTerminal<Failure: WriteFailure>(
        _ sequence: String
    ) -> Result<Void, Failure> {
        guard let terminal = FileHandle(forWritingAtPath: "/dev/tty") else {
            return .failure(.noTerminal)
        }
        defer { try? terminal.close() }
        return write(sequence, to: terminal)
    }

    static func writeIfTerminal<Failure: WriteFailure>(
        _ sequence: String,
        to handle: FileHandle
    ) -> Result<Void, Failure> {
        isTerminal(handle) ? write(sequence, to: handle) : .failure(.noTerminal)
    }

    static func isTerminal(_ handle: FileHandle) -> Bool {
        isatty(handle.fileDescriptor) == 1
    }

    static func write<Failure: WriteFailure>(
        _ sequence: String,
        to handle: FileHandle
    ) -> Result<Void, Failure> {
        Result { try handle.write(contentsOf: Data(sequence.utf8)) }
            .mapError { .writeFailed($0.localizedDescription) }
    }
}
