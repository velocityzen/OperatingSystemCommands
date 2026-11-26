import Foundation
import HegelTesting
import OSC

extension Gen where Value: Sendable {
    /// `valid` usually, `invalid` with probability `rate`, so a test case
    /// with several values isn't nearly always rejected for one of them.
    static func mostly(_ valid: Gen<Value>, else invalid: Gen<Value>, rate: Double = 0.1) -> Gen<
        Value
    > {
        Gen<Bool>.bool(probability: rate).flatMap { $0 ? invalid : valid }
    }
}

/// Text for values that end up base64-encoded: mostly ordinary, sometimes
/// any Unicode (control characters included), sometimes the separators the
/// sequences use, so an encoder that forgot to encode one is caught.
enum TextGen {
    static let printable: Alphabet = .init(excludedCategories: ["Cc", "Cs"])
    static let separators = Alphabet.characters(":;=,/ \u{1B}\u{07}")

    static let safeSeparators = Alphabet.characters(":;=,/ ")

    /// Any text, control characters included.
    static func text(count: ClosedRange<Int>) -> Gen<String> {
        .oneOf(
            .string(of: .ascii, count: count),
            .string(of: printable, count: count),
            .string(of: .unicode, count: count),
            .string(of: separators, count: count)
        )
    }

    /// Text without control characters, separators included.
    static func clean(count: ClosedRange<Int>) -> Gen<String> {
        .oneOf(
            .string(of: printable, count: count),
            .string(of: safeSeparators, count: count),
            .string(of: .characters("abcxyz"), count: count)
        )
    }

    /// Lengths around a UTF-8 byte limit: under, at, and over, in one- and
    /// two-byte characters, so an off-by-one or a count of characters
    /// instead of bytes shows.
    static func aroundLimit(_ limit: Int) -> Gen<String> {
        Gen<Int>.element(of: [-1, 0, 1]).flatMap { offset in
            Gen<Bool>.bool().map { wide in
                wide
                    ? String(repeating: "é", count: (limit + offset) / 2)
                        + String(repeating: "x", count: (limit + offset) % 2)
                    : String(repeating: "x", count: limit + offset)
            }
        }
    }
}

// MARK: - Program Status (OSC 7501)

enum StatusGen {
    static let nameCharacters = Alphabet.characters(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.+-"
    )

    /// A name: valid ones of every length up to the 32 limit and just over,
    /// and names with one character outside the set.
    static let name: Gen<String> = .mostly(
        .oneOf(
            .string(of: nameCharacters, count: 1...8),
            .string(of: nameCharacters, count: 31...32)
        ),
        else: .oneOf(
            .string(of: nameCharacters, count: 33...34),
            .just(""),
            Hegel.zip(
                .string(of: nameCharacters, count: 0...4),
                .element(of: [" ", "/", ":", "=", "é"])
            ).map { $0 + $1 }
        ),
        rate: 0.15
    )

    static let validSegment: Gen<String> = .oneOf(
        .string(of: nameCharacters, count: 1...8),
        .string(of: nameCharacters, count: 32...32)
    )

    /// `bytes` long, in four segments of at most 32.
    static func id(bytes: Int) -> String {
        let sizes = [32, 32, 32, bytes - 3 - 96]
        return sizes.map { String(repeating: "a", count: $0) }.joined(separator: "/")
    }

    /// An id: mostly valid, up to the 8-level and 128-byte limits; sometimes
    /// one level or byte over, or with an invalid segment.
    static let id: Gen<String> = .mostly(
        .oneOf(
            Gen.array(of: validSegment, count: 1...3).map { $0.joined(separator: "/") },
            Gen.array(of: .string(of: nameCharacters, count: 1...2), count: 8...8)
                .map { $0.joined(separator: "/") },
            .element(of: [id(bytes: 127), id(bytes: 128)])
        ),
        else: .oneOf(
            Gen.array(of: .string(of: nameCharacters, count: 1...2), count: 9...9)
                .map { $0.joined(separator: "/") },
            .just(id(bytes: 129)),
            Gen.array(of: name, count: 1...3).map { $0.joined(separator: "/") },
            .element(of: ["", "/a", "a/", "a//b"])
        ),
        rate: 0.15
    )

    static let progress: Gen<Int?> = .optional(
        .oneOf(.int(in: 0...100), .element(of: [-1, 0, 100, 101, .min, .max]))
    )

    static let state: Gen<StatusReport.State> = Hegel.zip(
        Gen<Int>.int(in: 0...5),
        progress,
        .optional(Gen<StatusReport.BlockedKind>.element(of: StatusReport.BlockedKind.allCases))
    ).map { which, progress, kind in
        switch which {
            case 0: .idle
            case 1: .working(progress: progress)
            case 2: .done
            case 3: .blocked(kind: kind, progress: progress)
            case 4: .error
            default: .clear
        }
    }

    static let title: Gen<String?> = .optional(
        .oneOf(
            .mostly(TextGen.clean(count: 0...20), else: TextGen.text(count: 1...20), rate: 0.25),
            TextGen.aroundLimit(192)
        )
    )

    static let message: Gen<String?> = .optional(
        .oneOf(
            .mostly(TextGen.clean(count: 0...40), else: TextGen.text(count: 1...40), rate: 0.25),
            TextGen.aroundLimit(2048)
        )
    )

    static let report: Gen<StatusReport> = Hegel.zip(
        state,
        .optional(id),
        .optional(name),
        title,
        message
    ).map { StatusReport(state: $0, id: $1, app: $2, title: $3, message: $4) }
}

// MARK: - Program Resume (OSC 7577)

enum ResumeGen {
    static let pid: Gen<Int32> = .mostly(
        .oneOf(Gen<Int32>.integer(in: 1...99_999), .element(of: [1, .max])),
        else: .oneOf(.element(of: [0, -1, .min]), Gen<Int32>.integer(in: .min...0))
    )

    static let time: Gen<Date> = Gen<Double>.mostly(
        .oneOf(.double(in: 1...4_000_000_000), .element(of: [1, 1.5, 1_795_543_200, 0x1p62])),
        else: .element(of: [0, 0.5, 0.999, -1, 0x1p63, 1e300, -1e300])
    ).map { Date(timeIntervalSince1970: $0) }

    /// Programs a terminal can resolve, and every kind it must refuse.
    static let program: Gen<String> = .mostly(
        .oneOf(
            .element(of: ["vim", "git-lfs", "/usr/bin/vim", "/", "nvim"]),
            Gen<String>.string(of: StatusGen.nameCharacters, count: 1...8).filter {
                !$0.hasPrefix("-")
            },
            TextGen.clean(count: 0...8).map { "/" + $0 }
        ),
        else: .oneOf(
            .element(of: ["", "-x", "--flag", "./run.sh", "bin/run", "../x", "a/"]),
            TextGen.text(count: 0...8)
        ),
        rate: 0.15
    )

    /// One test case's arguments: how many, and how long, drawn as a shape
    /// so some cases are tiny, some sit at the 64-argument limit, some brush
    /// the 2048-byte limit, and some are far over it.
    struct Shape: Sendable {
        var count: ClosedRange<Int>
        var size: ClosedRange<Int>
    }

    static let shape: Gen<Shape> = .element(of: [
        Shape(count: 0...4, size: 0...12),
        Shape(count: 63...65, size: 0...8),
        // One argument whose base64 lands around the length limit.
        Shape(count: 2...2, size: 1_380...1_560),
        Shape(count: 0...70, size: 0...60),
    ])

    static let arguments: Gen<[String]> = Hegel.zip(
        program,
        shape,
        Gen<Bool>.bool(probability: 0.15)
    ).flatMap { program, shape, controls in
        Gen<Int>.int(in: shape.count).flatMap { count in
            let element =
                controls ? TextGen.text(count: shape.size) : TextGen.clean(count: shape.size)
            return Gen.array(of: element, count: max(count - 1, 0)...max(count - 1, 0))
                .map { count == 0 ? [] : [program] + $0 }
        }
    }

    static let directory: Gen<String?> = .optional(
        .mostly(
            .oneOf(
                TextGen.clean(count: 0...20).map { "/" + $0 },
                .element(of: ["/", "/home/user/src/project"])
            ),
            else: .oneOf(
                .element(of: ["project", "", "./src", "~/src"]),
                TextGen.text(count: 1...20).map { "/" + $0 }
            ),
            rate: 0.2
        )
    )

    static let command: Gen<ResumeReport.Command> = .oneOf(
        Hegel.zip(arguments, directory).map { .resume(arguments: $0, directory: $1) },
        .just(.clear)
    )

    static let report: Gen<ResumeReport> = Hegel.zip(command, pid, time)
        .map { ResumeReport(command: $0, pid: $1, time: $2) }

    static let tokenCharacters = Alphabet.characters(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
    )

    /// Valid tokens of every length, lengths just outside 22...64, and
    /// tokens with one character outside the set.
    static let tokenText: Gen<String> = .oneOf(
        .string(of: tokenCharacters, count: 22...64),
        Gen<Int>.element(of: [0, 1, 21, 22, 64, 65]).flatMap {
            .string(of: tokenCharacters, count: $0...$0)
        },
        Hegel.zip(
            .string(of: tokenCharacters, count: 21...63),
            .element(of: [" ", "=", "+", "/", ".", "é", "\n"])
        ).map { $0 + $1 }
    )

    static let validTokenText: Gen<String> = .string(of: tokenCharacters, count: 22...64)
}
