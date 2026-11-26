import Crypto
import Foundation
import OSC

/// A decoder written from the specifications alone, sharing no code with the
/// library: it is the oracle the properties compare the encoders against.
enum Decoder {
    /// Why a sequence is not well formed. Each case is a different defect.
    enum Malformed: Error, Equatable {
        case introducer
        case terminator
        case controlInBody
        case pair(String)
        case key(String)
        case value(String)
        case base64(String)
        case missing(String)
        case unexpected(String)
        case mac
        case macNotLast
    }

    /// `ESC ] number ;`, a body with no control characters, then ST or BEL.
    static func body(of sequence: String, number: Int) -> Result<String, Malformed> {
        let introducer = "\u{1B}]\(number);"
        guard sequence.hasPrefix(introducer) else { return .failure(.introducer) }
        var rest = sequence.dropFirst(introducer.count)
        if rest.hasSuffix("\u{1B}\\") {
            rest = rest.dropLast(2)
        } else if rest.hasSuffix("\u{07}") {
            rest = rest.dropLast()
        } else {
            return .failure(.terminator)
        }
        let isControl: (Unicode.Scalar) -> Bool = {
            $0.value < 0x20 || (0x7F...0x9F).contains($0.value)
        }
        guard !rest.unicodeScalars.contains(where: isControl) else {
            return .failure(.controlInBody)
        }
        return .success(String(rest))
    }

    /// `key=value` pairs joined by `:`, keys `[a-z]+`, in order.
    static func pairs(_ body: String, values: Set<Character>) -> Result<
        [(String, String)], Malformed
    > {
        var pairs: [(String, String)] = []
        for item in body.split(separator: ":", omittingEmptySubsequences: false) {
            guard let equals = item.firstIndex(of: "=") else {
                return .failure(.pair(String(item)))
            }
            let key = String(item[..<equals])
            let value = String(item[item.index(after: equals)...])
            guard !key.isEmpty, key.allSatisfy({ ("a"..."z").contains($0) }) else {
                return .failure(.key(key))
            }
            guard value.allSatisfy(values.contains) else { return .failure(.value(value)) }
            pairs.append((key, value))
        }
        return .success(pairs)
    }

    static func text(_ base64: String) -> Result<String, Malformed> {
        guard let data = Data(base64Encoded: base64),
            let text = String(data: data, encoding: .utf8)
        else { return .failure(.base64(base64)) }
        return .success(text)
    }

    static let alphanumerics = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
}

// MARK: - Program Status (OSC 7501)

extension Decoder {
    /// OSC 7501 values: names, ids, numbers, and base64.
    static let statusValues = alphanumerics.union("_.+-/=")

    /// The report a sequence carries, rebuilt from its pairs.
    static func status(_ sequence: String) -> Result<StatusReport, Malformed> {
        body(of: sequence, number: 7501)
            .flatMap { pairs($0, values: statusValues) }
            .flatMap(statusReport)
    }

    static func statusReport(_ pairs: [(String, String)]) -> Result<StatusReport, Malformed> {
        var fields: [String: String] = [:]
        for (key, value) in pairs {
            guard fields.updateValue(value, forKey: key) == nil else {
                return .failure(.unexpected("repeated \(key)"))
            }
        }
        guard let stateName = fields.removeValue(forKey: "state") else {
            return .failure(.missing("state"))
        }
        let kind = fields.removeValue(forKey: "kind")
        let progress = fields.removeValue(forKey: "progress")
        let id = fields.removeValue(forKey: "id")
        let app = fields.removeValue(forKey: "app")
        let title = fields.removeValue(forKey: "title")
        let message = fields.removeValue(forKey: "msg")
        guard fields.isEmpty else { return .failure(.unexpected(fields.keys.sorted().joined())) }

        let progressValue = progress.flatMap(Int.init)
        if progress != nil, progressValue == nil { return .failure(.value(progress!)) }
        let kindValue = kind.flatMap(StatusReport.BlockedKind.init(rawValue:))
        if kind != nil, kindValue == nil { return .failure(.value(kind!)) }

        let state: StatusReport.State
        switch stateName {
            case "idle": state = .idle
            case "working": state = .working(progress: progressValue)
            case "done": state = .done
            case "blocked": state = .blocked(kind: kindValue, progress: progressValue)
            case "error": state = .error
            case "clear": state = .clear
            default: return .failure(.value(stateName))
        }
        if kind != nil, stateName != "blocked" { return .failure(.unexpected("kind")) }
        if progress != nil, stateName != "working", stateName != "blocked" {
            return .failure(.unexpected("progress"))
        }

        return decodeOptional(title).flatMap { title in
            decodeOptional(message).map { message in
                StatusReport(state: state, id: id, app: app, title: title, message: message)
            }
        }
    }

    static func decodeOptional(_ base64: String?) -> Result<String?, Malformed> {
        guard let base64 else { return .success(nil) }
        return text(base64).map(Optional.some)
    }
}

// MARK: - Program Resume (OSC 7577)

extension Decoder {
    /// What a resume report says, as the terminal would read it.
    struct Resume: Equatable {
        var pid: Int32
        var seconds: Int
        var command: ResumeReport.Command
    }

    /// OSC 7577 values: `[A-Za-z0-9_.,+/=-]`.
    static let resumeValues = alphanumerics.union("_.,+/=-")

    /// Checks the format and the mac, then decodes every key.
    static func resume(_ sequence: String, token: String) -> Result<Resume, Malformed> {
        body(of: sequence, number: 7577).flatMap { body in
            verifyMAC(body, token: token)
                .flatMap { pairs($0, values: resumeValues) }
                .flatMap(resumeReport)
        }
    }

    /// The body before `:mac=`, when the mac is last and is SHA-256 of that
    /// body, `:`, and the token, in lowercase hex.
    static func verifyMAC(_ body: String, token: String) -> Result<String, Malformed> {
        guard let range = body.range(of: ":mac=", options: .backwards) else {
            return .failure(.missing("mac"))
        }
        let signed = String(body[..<range.lowerBound])
        let mac = String(body[range.upperBound...])
        guard !mac.contains(":") else { return .failure(.macNotLast) }
        let digest = SHA256.hash(data: Data("\(signed):\(token)".utf8))
        let expected = digest.map { String(format: "%02x", $0) }.joined()
        return mac == expected ? .success(signed) : .failure(.mac)
    }

    static func resumeReport(_ pairs: [(String, String)]) -> Result<Resume, Malformed> {
        var fields: [String: String] = [:]
        for (key, value) in pairs {
            guard fields.updateValue(value, forKey: key) == nil else {
                return .failure(.unexpected("repeated \(key)"))
            }
        }
        guard let pidText = fields.removeValue(forKey: "pid") else {
            return .failure(.missing("pid"))
        }
        guard let timeText = fields.removeValue(forKey: "time") else {
            return .failure(.missing("time"))
        }
        guard isPositiveDecimal(pidText), let pid = Int32(pidText) else {
            return .failure(.value(pidText))
        }
        guard isPositiveDecimal(timeText), let seconds = Int(timeText) else {
            return .failure(.value(timeText))
        }
        let argv = fields.removeValue(forKey: "argv")
        let clear = fields.removeValue(forKey: "clear")
        let cwd = fields.removeValue(forKey: "cwd")
        guard fields.isEmpty else { return .failure(.unexpected(fields.keys.sorted().joined())) }

        switch (argv, clear) {
            case (nil, "1"?):
                guard cwd == nil else { return .failure(.unexpected("cwd with clear")) }
                return .success(Resume(pid: pid, seconds: seconds, command: .clear))
            case (let argv?, nil):
                let elements = argv.split(separator: ",", omittingEmptySubsequences: false)
                var arguments: [String] = []
                for element in elements {
                    switch text(String(element)) {
                        case .success(let argument): arguments.append(argument)
                        case .failure(let error): return .failure(error)
                    }
                }
                return decodeOptional(cwd).map { directory in
                    Resume(
                        pid: pid,
                        seconds: seconds,
                        command: .resume(arguments: arguments, directory: directory)
                    )
                }
            default:
                return .failure(.unexpected("argv and clear: \(argv ?? "-"), \(clear ?? "-")"))
        }
    }

    /// `[1-9][0-9]*`
    static func isPositiveDecimal(_ text: String) -> Bool {
        guard let first = text.first, ("1"..."9").contains(first) else { return false }
        return text.allSatisfy { ("0"..."9").contains($0) }
    }
}
