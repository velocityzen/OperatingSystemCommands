import Foundation

/// Everything that can go wrong while encoding or sending resume reports.
public enum ProgramResumeError: LocalizedError, Sendable, Equatable {
    /// A `pid` that is not a positive number.
    case invalidPID(Int32)
    /// A `time` before 1970-01-01 00:00:01 UTC or too far out to represent.
    case invalidTime(Date)
    /// A resume command with no program.
    case noArguments
    /// A program that is empty, starts with `-`, or is a relative path. Use a
    /// command name found on `PATH` or an absolute path.
    case invalidProgram(String)
    /// More arguments than every terminal must accept.
    case tooManyArguments(count: Int, limit: Int)
    /// A working directory that is not an absolute path.
    case relativeDirectory(String)
    /// An argument or the directory contains a control character, such as a
    /// newline. Such a command cannot be reported; send a clear instead.
    case controlCharacter(Value)
    /// The sequence is longer than every terminal must accept. Send a clear
    /// instead, so the terminal does not keep an older command.
    case sequenceTooLong(bytes: Int, limit: Int)
    /// No terminal to write to: the process has no controlling terminal, or
    /// standard output or standard error is not a TTY.
    case noTerminal
    /// The write itself failed; carries the underlying error's description.
    case writeFailed(String)

    /// The values that carry text.
    public enum Value: Sendable, Equatable {
        /// The argument at this index of `argv`.
        case argument(Int)
        /// The working directory, `cwd`.
        case directory
    }

    /// A message that says what was wrong and what the specification allows.
    public var errorDescription: String? {
        switch self {
            case .invalidPID(let pid):
                "Invalid pid \(pid): use the positive id of the process that owns the record."
            case .invalidTime(let time):
                "Invalid time \(time): use a time after the Unix epoch."
            case .noArguments:
                "A resume command needs at least the program to run."
            case .invalidProgram(let program):
                "Invalid program \"\(program)\": use a command name that does not start with - or an absolute path."
            case .tooManyArguments(let count, let limit):
                "The command has \(count) arguments; the limit is \(limit)."
            case .relativeDirectory(let directory):
                "Invalid directory \"\(directory)\": use an absolute path."
            case .controlCharacter(.argument(let index)):
                "Argument \(index) contains a control character, so the command cannot be reported."
            case .controlCharacter(.directory):
                "The directory contains a control character, so it cannot be reported."
            case .sequenceTooLong(let bytes, let limit):
                "The report is \(bytes) bytes; the limit is \(limit). Send a clear instead."
            case .noTerminal:
                "There is no terminal to report to."
            case .writeFailed(let reason):
                "Could not write the resume report: \(reason)"
        }
    }
}

extension ProgramResumeError: WriteFailure {}
