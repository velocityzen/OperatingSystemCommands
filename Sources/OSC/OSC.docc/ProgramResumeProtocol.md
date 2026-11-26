# Program Resume Protocol (OSC 7577)

Tell the terminal how to start a program again when it restores the session.

## Overview

The [Program Resume Protocol](https://www.superlogical.com/rex/docs/build/program-resume)
lets a program leave the terminal a command that brings it back, such as
`nvim -S session.vim`, so that a restored tab resumes what the user was
doing. This library encodes revision 0.5.

A report is `ESC ] 7577 ; pid=…:time=…:argv=…:mac=… ST`. Every argument is
base64 of UTF-8 and reaches the program as one argument, without a shell.
The `mac` authenticates the report with the token the terminal put in the
environment, so text that is merely printed — `cat`, logs, `ssh` output —
cannot create records.

```swift
import OSC

// No OSC7577_TOKEN means the terminal does not support the protocol.
guard let resume = ProgramResumeReporter() else { return }

// Children must not inherit the token.
ResumeToken.removeFromEnvironment()

resume.send(.resume(["nvim", "-S", sessionPath]))

// … and when the user quits the program:
resume.send(.clear())
```

Resuming is a hint: the terminal decides whether and when it happens.

### Feature detection

There is no query. A terminal that supports the protocol sets
`OSC7577_TOKEN` in the environment of the first process on each pty;
``ResumeToken/init(environment:)`` and
``ProgramResumeReporter/init(environment:destination:terminator:)`` return
`nil` without it. Pass the token to no one: call
``ResumeToken/removeFromEnvironment()`` after reading it, or start children
with ``ResumeToken/removing(from:)``. A ``ResumeToken`` prints as
`ResumeToken(redacted)`, so it does not leak into logs.

### Reports

``ResumeReport/resume(_:directory:pid:time:)`` records a command, and
``ResumeReport/clear(pid:time:)`` removes it. Both default to this process's
id and the current time. A wrapper can report for the program it starts by
passing that program's `pid`.

- The first argument is the program: a command name looked up on `PATH`
  where the terminal resumes, or an absolute path. Relative paths and names
  starting with `-` are refused.
- `directory`, when given, must be an absolute path. Without it the terminal
  uses the process's working directory.
- Send a new report whenever the resume command changes, and when control
  returns to the program, such as after `SIGCONT`.
- Send ``ResumeReport/clear(pid:time:)`` when the user ends the program, not
  on `SIGHUP`, `SIGTERM`, or a lost terminal: those are what resuming is for.

### Validation

``ResumeEncoder/encode(_:token:terminator:)`` checks every value against the
specification and fails with the first ``ProgramResumeError`` it finds. It
also keeps each report within what every terminal must accept: 64 arguments
and 2048 bytes for the whole sequence. A terminal ignores a report it cannot
hold and keeps the older command, so when a command cannot be reported —
too long, or an argument with a control character — send a clear instead.

Terminals also ignore reports whose `time` is more than about a minute off
their clock, so build each report right before sending it.

## Topics

### Reporting

- ``ProgramResumeReporter``
- ``ResumeReport``
- ``ResumeToken``

### Encoding

- ``ResumeEncoder``

### Errors

- ``ProgramResumeError``
