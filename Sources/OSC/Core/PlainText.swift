import Foundation

/// Rules for text carried inside a sequence, shared by every protocol.
enum PlainText {
    /// U+0000–U+001F, U+007F, and U+0080–U+009F, newline and tab included.
    /// A control character inside a value could end or corrupt the sequence.
    static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value < 0x20 || (0x7F...0x9F).contains(scalar.value)
    }

    static func containsControl(_ text: some StringProtocol) -> Bool {
        text.unicodeScalars.contains(where: isControl)
    }

    /// Standard base64 of the text's UTF-8, with padding.
    static func base64(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }
}
