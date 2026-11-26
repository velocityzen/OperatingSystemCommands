import Foundation

/// Limits from the specification. Terminals may accept more, but these are
/// what every terminal must accept, so a report within them is never lost.
enum ResumeLimits {
    /// The whole sequence, `ESC ] 7577 ;` and the terminator included.
    static let sequenceBytes = 2048
    static let arguments = 64
    static let tokenLength = 22...64
}

/// One check per value a report carries; each passes the value through or fails.
enum ResumeValidate {
    static func pid(_ pid: Int32) -> Result<Int32, ProgramResumeError> {
        pid > 0 ? .success(pid) : .failure(.invalidPID(pid))
    }

    /// Whole seconds since the Unix epoch, at least 1.
    static func time(_ time: Date) -> Result<Int, ProgramResumeError> {
        let seconds = time.timeIntervalSince1970.rounded(.down)
        guard seconds >= 1, let value = Int(exactly: seconds) else {
            return .failure(.invalidTime(time))
        }
        return .success(value)
    }

    static func arguments(_ arguments: [String]) -> Result<[String], ProgramResumeError> {
        guard let program = arguments.first else { return .failure(.noArguments) }
        guard arguments.count <= ResumeLimits.arguments else {
            return .failure(
                .tooManyArguments(count: arguments.count, limit: ResumeLimits.arguments)
            )
        }
        guard isProgram(program) else { return .failure(.invalidProgram(program)) }
        if let index = arguments.firstIndex(where: PlainText.containsControl) {
            return .failure(.controlCharacter(.argument(index)))
        }
        return .success(arguments)
    }

    static func directory(_ directory: String) -> Result<String, ProgramResumeError> {
        guard directory.hasPrefix("/") else { return .failure(.relativeDirectory(directory)) }
        guard !PlainText.containsControl(directory) else {
            return .failure(.controlCharacter(.directory))
        }
        return .success(directory)
    }

    static func length(_ sequence: String) -> Result<String, ProgramResumeError> {
        let bytes = sequence.utf8.count
        return bytes <= ResumeLimits.sequenceBytes
            ? .success(sequence)
            : .failure(.sequenceTooLong(bytes: bytes, limit: ResumeLimits.sequenceBytes))
    }
}

extension ResumeValidate {
    /// An absolute path, or a command name: not empty, no `/`, no leading `-`.
    static func isProgram(_ program: String) -> Bool {
        program.hasPrefix("/")
            || (!program.isEmpty && !program.hasPrefix("-") && !program.contains("/"))
    }

    /// 22 to 64 characters of `[A-Za-z0-9_-]`.
    static func isToken(_ token: String) -> Bool {
        ResumeLimits.tokenLength.contains(token.utf8.count)
            && token.unicodeScalars.allSatisfy(isTokenScalar)
    }

    static func isTokenScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
            case "A"..."Z", "a"..."z", "0"..."9", "_", "-": true
            default: false
        }
    }
}
