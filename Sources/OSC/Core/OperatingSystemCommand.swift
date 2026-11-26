/// The framing every protocol in this package shares: `ESC ] number ; body ST`.
///
/// Each protocol owns one value of this type, such as
/// `OperatingSystemCommand(number: 7501)`, and builds its sequences with it.
struct OperatingSystemCommand: Sendable, Equatable {
    /// The OSC number, such as `7501`.
    let number: Int

    /// `ESC ] number ;`
    var introducer: String {
        "\u{1B}]\(number);"
    }

    /// The full sequence for `body`.
    func frame(_ body: String, terminator: Terminator) -> String {
        introducer + body + terminator.sequence
    }

    /// The body of the first of this command's sequences in `text`: what lies
    /// between the introducer and the first ST or BEL after it. Bytes around
    /// the sequence are skipped; an unterminated sequence has no body.
    func body(in text: String) -> Substring? {
        guard let start = text.firstRange(of: introducer)?.upperBound else { return nil }
        let rest = text[start...]
        // ST starts with ESC, so the first ESC or BEL ends the body.
        return rest.firstIndex { $0 == "\u{1B}" || $0 == "\u{07}" }.map { rest[..<$0] }
    }
}
