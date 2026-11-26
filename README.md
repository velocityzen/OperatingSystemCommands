# OperatingSystemCommands

[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fvelocityzen%2FOperatingSystemCommands%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fvelocityzen%2FOperatingSystemCommands%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands)
[![Documentation](https://img.shields.io/badge/documentation-DocC-purple)](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands/documentation/osc)
[![License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Swift encoding of terminal operating system commands (OSC), the `ESC ] number ; … ST` escape sequences that command-line programs send to their terminal:

| Protocol                                                                                       | Sequence | Revision | What it tells the terminal                                     |
| ---------------------------------------------------------------------------------------------- | -------- | -------- | -------------------------------------------------------------- |
| [Program Status](https://www.superlogical.com/rex/docs/build/program-status)                   | OSC 7501 | 0.4      | whether a program is idle, working, done, blocked, or failed   |
| [Program Resume](https://www.superlogical.com/rex/docs/build/program-resume)                   | OSC 7577 | 0.5      | how to start the program again when the session is restored    |

The package is a single library, `OperatingSystemCommands`, imported as `OSC`, with no dependencies.

```swift
.package(url: "https://github.com/velocityzen/OperatingSystemCommands", from: "0.5.0"),
// target dependency:
.product(name: "OperatingSystemCommands", package: "OperatingSystemCommands"),
```

## Program Status (OSC 7501)

```swift
import OSC

let status = ProgramStatusReporter(app: "photos")  // writes to /dev/tty by default

status.send(.working("Syncing photos", progress: 40))
status.send(.blocked("Password required", kind: .auth))
status.send(.done("Photos synced"))                // send done/error right before exiting
```

Every report replaces its record completely, so `ProgramStatusReporter` adds its `app` to each report that has none. Sending is best-effort: `send` returns a `Result<Void, ProgramStatusError>` you can ignore or check.

Several records at once:

```swift
status.send(.working("Deploying v2.4.1"))
status.send(.working("Pushing image", progress: 40, id: "us-east", title: "US East"))
status.send(.blocked("Approve deploy?", kind: .permission, id: "eu-west", title: "EU West"))
status.send(.clear(id: "us-east"))
```

Pure building blocks:

| Function                              | Returns                                                                                    |
| ------------------------------------- | ------------------------------------------------------------------------------------------ |
| `StatusEncoder.encode(_:terminator:)` | `Result<String, ProgramStatusError>` with the full sequence                                |
| `StatusEncoder.query(terminator:)`    | the feature detection query `OSC 7501 ; ? ST`                                              |
| `Capabilities.parse(_:)`              | the terminal's reply as `Result<Capabilities, ProgramStatusError>`                         |
| `StatusText.singleLine(_:)`           | text with control characters collapsed, for messages such as `error.localizedDescription`  |
| `Destination.write(_:)`               | writes a sequence to `.terminal`, `.standardOutput`, `.standardError` or `.fileHandle(_:)` |

`encode` checks every value against the spec (id grammar, `app` charset, progress 0–100, no control characters, byte limits) and fails on the first invalid one. `.standardOutput` and `.standardError` only write while they are a terminal, so pipes and log files never get escape sequences.

The library only builds the query and parses the reply; reading the reply from the terminal (raw mode, timeout) is up to you.

## Program Resume (OSC 7577)

```swift
import OSC

guard let resume = ProgramResumeReporter() else { return }  // no OSC7577_TOKEN: unsupported
ResumeToken.removeFromEnvironment()                          // children must not inherit it

resume.send(.resume(["nvim", "-S", sessionPath]))
resume.send(.resume(["lazygit"], directory: "/home/user/src/project"))
resume.send(.clear())                                        // when the user ends the program
```

Reports carry the process id and the current time, and are signed with the SHA-256 `mac` keyed by the terminal's `OSC7577_TOKEN`, so printed output cannot create records. Each argument reaches the program as one argument, without a shell.

| Function                                     | Returns                                                                  |
| -------------------------------------------- | ------------------------------------------------------------------------ |
| `ResumeEncoder.encode(_:token:terminator:)`  | `Result<String, ProgramResumeError>` with the full, signed sequence      |
| `ResumeToken(environment:)`                  | the terminal's token, or `nil` when the protocol is unsupported          |
| `ResumeToken.removing(from:)`                | an environment without the token, for child processes                    |

`encode` refuses relative programs and directories, control characters, and reports over 64 arguments or 2048 bytes, the most every terminal must accept. When a command cannot be reported, send `.clear()` so the terminal does not resume an older one. Do not send `.clear()` on `SIGHUP`, `SIGTERM`, or a lost terminal: that is when resuming matters.

Full API reference: [swiftpackageindex.com/velocityzen/OperatingSystemCommands/documentation/osc](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands/documentation/osc)

## Example: a command-line tool

The documentation has a complete [`program-status` command](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands/documentation/osc/commandlinetool) built on the library with Swift Argument Parser, for reporting status from shell scripts:

```bash
program-status working "Syncing photos" --app photos
program-status done "Photos synced" --app photos
```

## Property tests

`PropertyTests/` is a package of its own with [Hegel](https://github.com/velocityzen/hegel-swift) property tests. It is kept separate because Hegel needs macOS 26, and a test dependency in this package would raise the library's macOS 13 floor. The tests compare every encoder against a decoder and a model of the specification's rules written independently of the library. Each report's `mac` is checked with swift-crypto. CI runs them on every push, and with new inputs every night.

```bash
cd PropertyTests && swift test
```

## Adding a protocol

Each protocol lives in `Sources/OSC/<Protocol>/` with a report, encoder, reporter, and error, on the shared core in `Sources/OSC/Core/` (framing, terminators, pairs, text rules, SHA-256, output). Its article goes in `Sources/OSC/OSC.docc/`, its tests in `Tests/OSCTests/<Protocol>/`, and its properties in `PropertyTests/`. The [Adding a Protocol](https://swiftpackageindex.com/velocityzen/OperatingSystemCommands/documentation/osc/addingaprotocol) article walks through it.

## License

[MIT](LICENSE)
