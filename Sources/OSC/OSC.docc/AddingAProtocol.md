# Adding a Protocol

The layout every protocol in this package follows, and the core it builds on.

## Overview

Each protocol lives in its own folder and exposes the same few pieces, so a
user who knows one protocol knows how to use the next. Everything two
protocols would otherwise both write — framing, terminators, pairs, text
rules, hashing, output — lives in `Sources/OSC/Core` and is shared.

### The shared core

| File | What it gives a protocol |
| --- | --- |
| `OperatingSystemCommand.swift` | `OperatingSystemCommand(number:)`: the introducer `ESC ] n ;`, `frame(_:terminator:)`, and `body(in:)` for parsing replies |
| `Terminator.swift` | ``Terminator``: ST or BEL |
| `Pairs.swift` | `key=value` pairs joined by `:` |
| `PlainText.swift` | the C0, DEL, and C1 control-character rule, and base64 of UTF-8 |
| `Result+Collect.swift` | `collect()`: every value, or the first failure |
| `SHA256.swift` | a dependency-free SHA-256 for authenticated reports |
| `Destination.swift`, `Destination+Write.swift` | ``Destination`` and one writer that refuses pipes and files, generic over a protocol's error type |

### The layout of a protocol

For a protocol named *Example* with number `NNNN`:

```
Sources/OSC/Example/
    ExampleReport.swift        public: what one sequence says, with static constructors
    ExampleField.swift         internal: the report's key=value pairs, each validated and rendered
    ExampleValidation.swift    internal: Limits and Validate for the specification's rules
    ExampleEncoder.swift       public: encode(_:terminator:) -> Result<String, ExampleError>
    ExampleReporter.swift      public: holds a Destination and Terminator; send(_:) -> Result
    ExampleError.swift         public: LocalizedError, with noTerminal and writeFailed(_:)
Sources/OSC/OSC.docc/ExampleProtocol.md
Tests/OSCTests/Example/
```

1. Give the encoder `static let command = OperatingSystemCommand(number: NNNN)`
   and frame every sequence with it.
2. Model the report so invalid combinations cannot be built — keys that
   belong to one state live on that state — and leave the rest to
   validation.
3. Render each pair with `Pairs.pair(_:_:)`, free text with
   `PlainText.base64(_:)`, and refuse control characters with
   `PlainText.containsControl(_:)`. Join the pairs with `Pairs.join(_:)`.
   Encode by mapping fields to `Result`s and calling `collect()`, so the
   first invalid value fails the report.
4. Give the error type `noTerminal` and `writeFailed(String)` cases and
   conform it to `WriteFailure`; the reporter then writes with
   `destination.write(sequence, failingWith: ExampleError.self)`.
5. Write the protocol's article: what it is for, a short example, feature
   detection, validation, and a Topics section listing its public types.
   Add it to the table and the Protocols topic in the root page, `OSC.md`,
   and to the README.
6. Test against the specification's own examples byte for byte, then the
   invalid cases its grammar and limits rule out.
7. Add properties to `PropertyTests/`: extend its `Decoder` and `Model` from
   the specification, without the library's code, and check that the
   encoder accepts exactly what the model allows and that everything it
   accepts decodes back to the report. Give each property reach claims for
   the states it exists to test.

Keep the public API of existing protocols stable: shared code moves into the
core as internal helpers, and public types keep their names and signatures.
