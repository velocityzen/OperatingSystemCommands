/// Renders reports as authenticated OSC 7577 sequences.
public enum ResumeEncoder {
    /// OSC 7577.
    static let command = OperatingSystemCommand(number: 7577)

    /// Encodes a report as one sequence ending in its `mac`, failing on the
    /// first invalid value or when the sequence is longer than every terminal
    /// must accept.
    public static func encode(
        _ report: ResumeReport,
        token: ResumeToken,
        terminator: Terminator = .st
    ) -> Result<String, ProgramResumeError> {
        ResumeField.fields(of: report)
            .map { $0.encoded() }
            .collect()
            .map { signed(Pairs.join($0), token: token) }
            .map { command.frame($0, terminator: terminator) }
            .flatMap(ResumeValidate.length)
    }

    /// The body with `:mac=` and the MAC appended.
    static func signed(_ body: String, token: ResumeToken) -> String {
        Pairs.join([body, Pairs.pair("mac", mac(body, token: token))])
    }

    /// SHA-256 of the body, `:`, and the token, in lowercase hex.
    static func mac(_ body: String, token: ResumeToken) -> String {
        SHA256.hex(Pairs.join([body, token.value]))
    }
}
