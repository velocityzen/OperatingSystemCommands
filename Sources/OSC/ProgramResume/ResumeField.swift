import Foundation

/// One `key=value` pair of a resume report, before validation. `mac` is not
/// one of them: it is computed over the others.
enum ResumeField {
    case pid(Int32)
    case time(Date)
    case argv([String])
    case clear
    case cwd(String)
}

extension ResumeField {
    /// The pairs a report carries, in the order the specification's examples use.
    static func fields(of report: ResumeReport) -> [ResumeField] {
        var fields: [ResumeField] = [.pid(report.pid), .time(report.time)]
        switch report.command {
            case .resume(let arguments, let directory):
                fields.append(.argv(arguments))
                if let directory { fields.append(.cwd(directory)) }
            case .clear:
                fields.append(.clear)
        }
        return fields
    }

    /// Validates the value and renders it as `key=value`.
    func encoded() -> Result<String, ProgramResumeError> {
        switch self {
            case .pid(let pid):
                ResumeValidate.pid(pid).map { Pairs.pair("pid", String($0)) }
            case .time(let time):
                ResumeValidate.time(time).map { Pairs.pair("time", String($0)) }
            case .argv(let arguments):
                ResumeValidate.arguments(arguments)
                    .map { $0.map(PlainText.base64).joined(separator: ",") }
                    .map { Pairs.pair("argv", $0) }
            case .clear:
                .success(Pairs.pair("clear", "1"))
            case .cwd(let directory):
                ResumeValidate.directory(directory)
                    .map(PlainText.base64)
                    .map { Pairs.pair("cwd", $0) }
        }
    }
}
