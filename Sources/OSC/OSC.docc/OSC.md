# ``OSC``

Terminal operating system commands for command-line programs: tell the terminal what a program is doing and how to bring it back.

## Overview

OperatingSystemCommands encodes escape sequences of the form
`ESC ] number ; body ST` that programs send to the terminal they run in. Each
protocol has its own reporter, report type, encoder, and error, built on a
shared core that frames sequences, validates text, and writes to the
terminal.

| Protocol | Sequence | Reporter |
| --- | --- | --- |
| <doc:ProgramStatusProtocol> | OSC 7501 | ``ProgramStatusReporter`` |
| <doc:ProgramResumeProtocol> | OSC 7577 | ``ProgramResumeReporter`` |

```swift
import OSC

let status = ProgramStatusReporter(app: "photos")
status.send(.working("Syncing photos", progress: 40))

if let resume = ProgramResumeReporter() {
    resume.send(.resume(["photos", "sync", "--continue"]))
}
```

Every reporter writes to the controlling terminal, `/dev/tty`, by default, so
reports reach the user even when standard output is redirected, and every
send returns a `Result` you can ignore or check.

## Topics

### Protocols

- <doc:ProgramStatusProtocol>
- <doc:ProgramResumeProtocol>

### Examples

- <doc:CommandLineTool>

### Shared building blocks

- ``Destination``
- ``Terminator``

### Contributing

- <doc:AddingAProtocol>
