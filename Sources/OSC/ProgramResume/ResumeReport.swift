import Foundation

/// One report: how to resume a program, or that there is nothing to resume.
///
/// The terminal keeps the latest accepted report for each owner `pid` and
/// may run its command when the session is restored. Resuming is a hint; the
/// terminal decides whether it ever happens.
public struct ResumeReport: Sendable, Equatable {
    /// What the terminal should remember.
    public let command: Command
    /// The process that owns the record. A wrapper may report for the
    /// program it starts.
    public let pid: Int32
    /// When the report was made. Terminals ignore reports far from their
    /// clock, so build reports right before sending them.
    public let time: Date

    /// A report built field by field. ``resume(_:directory:pid:time:)`` and
    /// ``clear(pid:time:)`` read better at call sites.
    public init(
        command: Command,
        pid: Int32 = ProcessInfo.processInfo.processIdentifier,
        time: Date = Date()
    ) {
        self.command = command
        self.pid = pid
        self.time = time
    }
}

extension ResumeReport {
    /// The `argv` or `clear` of a report.
    public enum Command: Sendable, Equatable {
        /// Run `arguments` to resume, in `directory` when given.
        ///
        /// `arguments[0]` is the program: a command name looked up on `PATH`
        /// or an absolute path. Every element reaches the program as one
        /// argument; nothing is passed through a shell.
        case resume(arguments: [String], directory: String? = nil)
        /// Removes the record of `pid`. Send it when the user ends the
        /// program, not when it is killed or loses its terminal.
        case clear
    }
}

extension ResumeReport {
    /// Resume by running `arguments`, in `directory` when given.
    ///
    /// ```swift
    /// .resume(["nvim", "-S", "/home/user/.cache/nvim/session.vim"])
    /// ```
    public static func resume(
        _ arguments: [String],
        directory: String? = nil,
        pid: Int32 = ProcessInfo.processInfo.processIdentifier,
        time: Date = Date()
    ) -> ResumeReport {
        ResumeReport(
            command: .resume(arguments: arguments, directory: directory),
            pid: pid,
            time: time
        )
    }

    /// Nothing to resume: removes the record of `pid`.
    public static func clear(
        pid: Int32 = ProcessInfo.processInfo.processIdentifier,
        time: Date = Date()
    ) -> ResumeReport {
        ResumeReport(command: .clear, pid: pid, time: time)
    }
}
