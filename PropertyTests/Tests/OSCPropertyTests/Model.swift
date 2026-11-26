import Foundation
import OSC

/// The specifications' rules, written out on their own: what each encoder must
/// do with a report, decided without the library's code.
enum Model {
    static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value < 0x20 || (0x7F...0x9F).contains(scalar.value)
    }

    static func hasControl(_ text: String) -> Bool {
        text.unicodeScalars.contains(where: isControl)
    }
}

// MARK: - Program Status (OSC 7501)

extension Model {
    /// `[A-Za-z0-9_.+-]{1,32}`
    static func isName(_ name: some StringProtocol) -> Bool {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.+-")
        return (1...32).contains(name.count) && name.allSatisfy(allowed.contains)
    }

    /// Up to 8 names joined by `/`, at most 128 bytes.
    static func isID(_ id: String) -> Bool {
        let segments = id.split(separator: "/", omittingEmptySubsequences: false)
        return id.utf8.count <= 128 && segments.count <= 8 && segments.allSatisfy(isName)
    }

    /// The first error the encoder must report, in the order the report's
    /// keys are written, or `nil` when the report is valid.
    static func statusError(_ report: StatusReport) -> ProgramStatusError? {
        if let id = report.id, !isID(id) { return .invalidID(id) }
        if let app = report.app, !isName(app) { return .invalidApp(app) }
        if let title = report.title, let error = textError(title, .title, limit: 192) {
            return error
        }
        if let progress = progress(of: report.state), !(0...100).contains(progress) {
            return .invalidProgress(progress)
        }
        if let message = report.message, let error = textError(message, .message, limit: 2048) {
            return error
        }
        return nil
    }

    static func textError(
        _ text: String,
        _ field: ProgramStatusError.TextField,
        limit: Int
    ) -> ProgramStatusError? {
        if hasControl(text) { return .controlCharacter(field) }
        let bytes = text.utf8.count
        return bytes > limit ? .textTooLong(field, bytes: bytes, limit: limit) : nil
    }

    static func progress(of state: StatusReport.State) -> Int? {
        switch state {
            case .working(let progress), .blocked(_, let progress): progress
            default: nil
        }
    }
}

// MARK: - Program Resume (OSC 7577)

extension Model {
    static let maxArguments = 64
    static let maxSequenceBytes = 2048

    /// The first error the encoder must report for anything but length, or
    /// `nil` when every value is valid.
    static func resumeValueError(_ report: ResumeReport) -> ProgramResumeError? {
        if report.pid <= 0 { return .invalidPID(report.pid) }
        let seconds = report.time.timeIntervalSince1970.rounded(.down)
        // At least 1, and below 2^63 so it fits an Int.
        if !(seconds >= 1 && seconds < 0x1p63) { return .invalidTime(report.time) }
        guard case .resume(let arguments, let directory) = report.command else { return nil }
        guard let program = arguments.first else { return .noArguments }
        if arguments.count > maxArguments {
            return .tooManyArguments(count: arguments.count, limit: maxArguments)
        }
        if !isProgram(program) { return .invalidProgram(program) }
        if let index = arguments.firstIndex(where: hasControl) {
            return .controlCharacter(.argument(index))
        }
        if let directory {
            if !directory.hasPrefix("/") { return .relativeDirectory(directory) }
            if hasControl(directory) { return .controlCharacter(.directory) }
        }
        return nil
    }

    /// A command name (not empty, no `/`, no leading `-`) or an absolute path.
    static func isProgram(_ program: String) -> Bool {
        if program.hasPrefix("/") { return true }
        return !program.isEmpty && !program.hasPrefix("-") && !program.contains("/")
    }

    /// The length of the sequence a valid report encodes to, counted from the
    /// specification's format: `ESC ] 7577 ;`, the pairs, `:mac=` and 64 hex
    /// digits, and ST.
    static func resumeSequenceBytes(_ report: ResumeReport) -> Int {
        let seconds = Int(report.time.timeIntervalSince1970.rounded(.down))
        var pairs = ["pid=\(report.pid)", "time=\(seconds)"]
        switch report.command {
            case .clear:
                pairs.append("clear=1")
            case .resume(let arguments, let directory):
                pairs.append("argv=" + arguments.map(base64).joined(separator: ","))
                if let directory { pairs.append("cwd=" + base64(directory)) }
        }
        let body = pairs.joined(separator: ":") + ":mac=" + String(repeating: "0", count: 64)
        return "\u{1B}]7577;".utf8.count + body.utf8.count + "\u{1B}\\".utf8.count
    }

    static func base64(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }

    /// 22 to 64 characters of `[A-Za-z0-9_-]`.
    static func isToken(_ token: String) -> Bool {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-")
        return (22...64).contains(token.count) && token.allSatisfy(allowed.contains)
    }
}
